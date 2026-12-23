--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

type RarityWeightEntry = {
	Rarity: Types.Rarity,
	Weight: number,
}

type RankWeightEntry = {
	Rank: Types.RankTier,
	Weight: number,
}

export type BannerFeaturedSlot = {
	Rarity: Types.Rarity,
	UnitId: string,
	Name: string,
	Series: Types.AnimeSeries,
	SkillName: string,
}

export type BannerStateResponse = {
	HourId: number,
	SecondsRemaining: number,
	FeaturedUnits: { BannerFeaturedSlot },
	GemCostSingle: number,
	GemCostMulti: number,
}

export type RollBannerItemResult = {
	Unit: Types.UnitInstance,
	UnitId: string,
	UnitName: string,
	Rarity: Types.Rarity,
	Series: Types.AnimeSeries,
	Potential: Types.RankTier,
	StatRanks: Types.StatRanks,
	Action: string,
	GrantedSalvageCoin: number,
	IsNewDiscovery: boolean,
	WasPityTriggered: boolean,
}

export type RollBannerResponse = {
	Success: boolean,
	Message: string,
	Results: { RollBannerItemResult },
	PityCounters: {
		Legendary: number,
		Mythical: number,
		ActiveStage: Types.PityStage,
	}?,
}

export type AutoGachaResponse = {
	Success: boolean,
	Message: string,
	Config: Types.AutoGachaConfig?,
}

type AutoOpenContext = {
	Count: number,
	IsRemoteUI: boolean,
}

local MAX_SUMMON_DISTANCE = 48
local BASE_AUTO_OPEN_INTERVAL_SEC = 1.4
local MIN_AUTO_OPEN_INTERVAL_SEC = 0.45
local MIN_COMMON_OR_UNCOMMON_WEIGHT = 5.0
local GAMEPASS_REMOTE_AND_MULTI = "GP_RemoteEggAndMulti"

local AUTO_ELIGIBLE_RARITY_LIST: { Types.Rarity } = {
	"Common",
	"Uncommon",
	"Rare",
	"Epic",
	"Legendary",
}

local AUTO_ELIGIBLE_RARITIES: { [Types.Rarity]: boolean } = {
	Common = true,
	Uncommon = true,
	Rare = true,
	Epic = true,
	Legendary = true,
}

local HIGH_LUCK_RARITIES: { [Types.Rarity]: boolean } = {
	Epic = true,
	Legendary = true,
	Mythical = true,
}

local HARD_PROTECTED_RARITIES: { [Types.Rarity]: boolean } = {
	Mythical = true,
	Secret = true,
	Craft = true,
}

local GachaService = {}

local servicesRef: Types.ServiceRegistry? = nil
local rng = Random.new()

local playerRollBusy: { [number]: boolean? } = {}
local autoOpenTokens: { [number]: number? } = {}
local autoOpenContexts: { [number]: AutoOpenContext? } = {}

-- Deterministic sorted pools by Rarity (Common..Mythical ONLY, never Secret/Craft)
local basePoolByRarity: { [Types.Rarity]: { Types.UnitDefinition } } = {}
do
	local seen: { [string]: boolean } = {}
	local allDefs: { Types.UnitDefinition } = {}
	for _, unitDef in pairs(GameConfig.Units) do
		if not seen[unitDef.Id] then
			seen[unitDef.Id] = true
			if unitDef.IsBaseIndexUnit and (not unitDef.IsEvolvedForm) and unitDef.Rarity ~= "Secret" and unitDef.Rarity ~= "Craft" then
				table.insert(allDefs, unitDef)
			end
		end
	end
	table.sort(allDefs, function(a, b)
		return a.Id < b.Id
	end)
	for _, unitDef in ipairs(allDefs) do
		local pool = basePoolByRarity[unitDef.Rarity]
		if not pool then
			pool = {}
			basePoolByRarity[unitDef.Rarity] = pool
		end
		table.insert(pool, unitDef)
	end
end

local function getServices(): Types.ServiceRegistry
	assert(servicesRef ~= nil, "[GachaService] Init(services) must be called before use")
	return servicesRef
end

local function getCurrentHourBanner(): BannerStateResponse
	local nowUnix = os.time()
	local hourDuration = GameConfig.ServerLimits.HourlyBannerSeconds or 3600
	local hourId = math.floor(nowUnix / hourDuration)
	local secondsRemaining = hourDuration - (nowUnix % hourDuration)

	local hourRng = Random.new(hourId * 7919 + 104729)
	local featured: { BannerFeaturedSlot } = {}

	for _, rarity in ipairs(GameConfig.Gacha.HourlyBannerRarities) do
		local pool = basePoolByRarity[rarity]
		if pool and #pool > 0 then
			local picked = pool[hourRng:NextInteger(1, #pool)]
			table.insert(featured, {
				Rarity = rarity,
				UnitId = picked.Id,
				Name = picked.Name,
				Series = picked.Series,
				SkillName = picked.SkillName,
			})
		end
	end

	return {
		HourId = hourId,
		SecondsRemaining = secondsRemaining,
		FeaturedUnits = featured,
		GemCostSingle = GameConfig.Gacha.GemCostSingle,
		GemCostMulti = GameConfig.Gacha.GemCostMulti,
	}
end

local function getPlayerRootPosition(player: Player): Vector3?
	local character = player.Character
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	if character.PrimaryPart then
		return character.PrimaryPart.Position
	end
	return nil
end

local function isNearSummonAltar(player: Player): boolean
	local pos = getPlayerRootPosition(player)
	if not pos then
		return false
	end
	return (pos - GameConfig.Lobby.BannerAltarPosition).Magnitude <= MAX_SUMMON_DISTANCE
end

local function rollRankFromWeights(weights: { RankWeightEntry }): Types.RankTier
	local totalWeight = 0
	for _, entry in ipairs(weights) do
		totalWeight += entry.Weight
	end
	if totalWeight <= 0 then
		return "D"
	end

	local cursor = rng:NextNumber(0, totalWeight)
	local cumulative = 0
	for _, entry in ipairs(weights) do
		cumulative += entry.Weight
		if cursor <= cumulative then
			return entry.Rank
		end
	end
	return weights[#weights].Rank
end

local function rollWeightedRarity(luckMultiplier: number): Types.Rarity
	local safeLuck = math.max(1.0, luckMultiplier)
	local baseWeights = GameConfig.Gacha.RarityWeights
	local adjustedWeights: { RarityWeightEntry } = table.create(#baseWeights)
	local commonIndex: number? = nil
	local uncommonIndex: number? = nil
	local addedHighWeight = 0

	for idx, entry in ipairs(baseWeights) do
		local weight = entry.Weight
		if HIGH_LUCK_RARITIES[entry.Rarity] then
			local boosted = weight * safeLuck
			addedHighWeight += (boosted - weight)
			weight = boosted
		end
		if entry.Rarity == "Common" then
			commonIndex = idx
		elseif entry.Rarity == "Uncommon" then
			uncommonIndex = idx
		end
		adjustedWeights[idx] = {
			Rarity = entry.Rarity,
			Weight = weight,
		}
	end

	local remainingShift = math.max(0, addedHighWeight)
	if remainingShift > 0 and commonIndex then
		local commonEntry = adjustedWeights[commonIndex]
		local reducible = math.max(0, commonEntry.Weight - MIN_COMMON_OR_UNCOMMON_WEIGHT)
		local take = math.min(reducible, remainingShift)
		commonEntry.Weight -= take
		remainingShift -= take
	end
	if remainingShift > 0 and uncommonIndex then
		local uncommonEntry = adjustedWeights[uncommonIndex]
		local reducible = math.max(0, uncommonEntry.Weight - MIN_COMMON_OR_UNCOMMON_WEIGHT)
		local take = math.min(reducible, remainingShift)
		uncommonEntry.Weight -= take
	end

	local totalWeight = 0
	for _, entry in ipairs(adjustedWeights) do
		totalWeight += entry.Weight
	end
	if totalWeight <= 0 then
		return "Common"
	end

	local cursor = rng:NextNumber(0, totalWeight)
	local cumulative = 0
	for _, entry in ipairs(adjustedWeights) do
		cumulative += entry.Weight
		if cursor <= cumulative then
			return entry.Rarity
		end
	end
	return adjustedWeights[#adjustedWeights].Rarity
end

local function createSummonedUnitInstance(unitDef: Types.UnitDefinition): Types.UnitInstance
	return {
		GUID = HttpService:GenerateGUID(false),
		UnitId = unitDef.Id,
		Potential = rollRankFromWeights(GameConfig.Gacha.PotentialWeights),
		StatRanks = {
			Damage = rollRankFromWeights(GameConfig.Gacha.StatRankWeights),
			HP = rollRankFromWeights(GameConfig.Gacha.StatRankWeights),
			Speed = rollRankFromWeights(GameConfig.Gacha.StatRankWeights),
		},
		IsEvolved = false,
		IsLocked = false,
		EquippedGear = {
			Weapon = nil,
			Necklace = nil,
		},
		ObtainedAt = os.time(),
	}
end

local function isHardProtectedUnit(unit: Types.UnitInstance, unitDef: Types.UnitDefinition): boolean
	if unit.Potential == "S" then
		return true
	end
	if HARD_PROTECTED_RARITIES[unitDef.Rarity] then
		return true
	end
	return not AUTO_ELIGIBLE_RARITIES[unitDef.Rarity]
end

local function executeBannerRollInternal(
	player: Player,
	count: number,
	isRemoteUI: boolean
): RollBannerResponse
	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Player profile not loaded", Results = {} }
	end

	local hasPass = profile.OwnedGamepasses[GAMEPASS_REMOTE_AND_MULTI] == true
	if isRemoteUI and not hasPass then
		return { Success = false, Message = "Remote Summon requires the Remote Summon & Multi Gamepass", Results = {} }
	end
	if (not isRemoteUI) and (not isNearSummonAltar(player)) then
		if not hasPass then
			return { Success = false, Message = "Move closer to the Summon Altar in Lobby or own Remote Summon", Results = {} }
		end
	end

	if not services.InventoryService.CanAddUnits(player, count) then
		return { Success = false, Message = "Unit inventory is full", Results = {} }
	end

	local banner = getCurrentHourBanner()
	local featuredByRarity: { [Types.Rarity]: Types.UnitDefinition } = {}
	for _, slot in ipairs(banner.FeaturedUnits) do
		local def = GameConfig.Units[slot.UnitId]
		if def then
			featuredByRarity[slot.Rarity] = def
		end
	end

	local totalGemCost = if count == 10
		then GameConfig.Gacha.GemCostMulti
		else (GameConfig.Gacha.GemCostSingle * count)

	if profile.Currencies.Gems < totalGemCost then
		return {
			Success = false,
			Message = string.format("Not enough Gems (Need %d)", totalGemCost),
			Results = {},
		}
	end

	local achBonuses = StatCalculator.GetAchievementBonuses(profile)
	local activeBuffs = services.CombatService.GetActiveBuffMultipliers(player)
	local freeLuckMult = 1.0
	local luckUntil = if profile.ActiveConsumableUntil then profile.ActiveConsumableUntil.LuckPotion_30m else nil
	if type(luckUntil) == "number" and luckUntil > os.time() then
		freeLuckMult = 1.20
	end
	local luckMultiplier = (1.0 + math.max(0, achBonuses.LuckBonus) + math.max(0, activeBuffs.LuckBuff or 0)) * freeLuckMult

	local results: { RollBannerItemResult } = {}
	local keptUnitsToGrant: { Types.UnitInstance } = {}
	local failureMessage = "Summon failed"
	local finalPityLegendary = 0
	local finalPityMythical = 0
	local finalPityStage: Types.PityStage = "Legendary"
	local legendaryThreshold = GameConfig.Gacha.PityThresholds.Legendary
	local mythicalThreshold = GameConfig.Gacha.PityThresholds.Mythical

	local mutated = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.Currencies.Gems < totalGemCost then
			failureMessage = "Not enough Gems"
			return false
		end

		data.Currencies.Gems -= totalGemCost
		local autoDeleteMap = data.AutoGacha.AutoDeleteRarities

		for _ = 1, count do
			local activeStage: Types.PityStage = if data.PityCounters.ActiveStage == "Mythical"
				then "Mythical"
				else "Legendary"

			local rolledRarity: Types.Rarity
			local wasPityTriggered = false
			local nextCounter = 0

			if activeStage == "Mythical" then
				nextCounter = math.min(mythicalThreshold, data.PityCounters.Mythical + 1)
				if nextCounter >= mythicalThreshold then
					rolledRarity = "Mythical"
					wasPityTriggered = true
				else
					rolledRarity = rollWeightedRarity(luckMultiplier)
				end
			else
				nextCounter = math.min(legendaryThreshold, data.PityCounters.Legendary + 1)
				if nextCounter >= legendaryThreshold then
					rolledRarity = "Legendary"
					wasPityTriggered = true
				else
					rolledRarity = rollWeightedRarity(luckMultiplier)
				end
			end

			local unitDef = featuredByRarity[rolledRarity]
			if not unitDef then
				local pool = basePoolByRarity[rolledRarity]
				if pool and #pool > 0 then
					unitDef = pool[rng:NextInteger(1, #pool)]
				end
			end
			if not unitDef then
				failureMessage = "Banner pool error"
				return false
			end

			if activeStage == "Mythical" then
				if rolledRarity == "Mythical" then
					data.PityCounters.Mythical = 0
					data.PityCounters.Legendary = 0
					data.PityCounters.ActiveStage = "Legendary"
				else
					data.PityCounters.Mythical = nextCounter
					data.PityCounters.Legendary = 0
					data.PityCounters.ActiveStage = "Mythical"
				end
			else
				if rolledRarity == "Legendary" then
					data.PityCounters.Legendary = 0
					data.PityCounters.Mythical = 0
					data.PityCounters.ActiveStage = "Mythical"
				else
					data.PityCounters.Legendary = nextCounter
					data.PityCounters.Mythical = 0
					data.PityCounters.ActiveStage = "Legendary"
				end
			end

			local unitInstance = createSummonedUnitInstance(unitDef)
			local isNewDiscovery = data.DiscoveredIndex[unitDef.Id] ~= true
			data.DiscoveredIndex[unitDef.Id] = true

			local action = "Kept"
			local grantedSalvageCoin = 0

			if (not isHardProtectedUnit(unitInstance, unitDef)) and autoDeleteMap[unitDef.Rarity] == true then
				action = "AutoSalvaged"
				local coinVal = GameConfig.Gacha.UnitSalvageValues[unitDef.Rarity] or 100
				data.Currencies.TowerCoin = (data.Currencies.TowerCoin or 0) + coinVal
				grantedSalvageCoin = coinVal
			end

			if action == "Kept" then
				table.insert(keptUnitsToGrant, unitInstance)
			end

			table.insert(results, {
				Unit = unitInstance,
				UnitId = unitDef.Id,
				UnitName = unitDef.Name,
				Rarity = unitDef.Rarity,
				Series = unitDef.Series,
				Potential = unitInstance.Potential,
				StatRanks = unitInstance.StatRanks,
				Action = action,
				GrantedSalvageCoin = grantedSalvageCoin,
				IsNewDiscovery = isNewDiscovery,
				WasPityTriggered = wasPityTriggered,
			})
		end

		finalPityLegendary = data.PityCounters.Legendary
		finalPityMythical = data.PityCounters.Mythical
		finalPityStage = if data.PityCounters.ActiveStage == "Mythical" then "Mythical" else "Legendary"
		return true
	end, nil)

	if not mutated then
		return { Success = false, Message = failureMessage, Results = {} }
	end

	for _, unitInstance in ipairs(keptUnitsToGrant) do
		services.InventoryService.GrantUnit(player, unitInstance)
	end

	services.AchievementService.IncrementProgress(player, "Summons", count)

	local announceEvent = Remotes.GetEvent(Remotes.EventNames.GlobalSummonAnnounce)
	for _, item in ipairs(results) do
		if item.Rarity == "Mythical" or item.Rarity == "Secret" or item.Potential == "S" then
			announceEvent:FireAllClients({
				PlayerName = player.Name,
				UnitId = item.UnitId,
				UnitName = item.UnitName,
				Rarity = item.Rarity,
				Potential = item.Potential,
			})
		end
	end

	return {
		Success = true,
		Message = string.format("Summoned %d hero(es)!", count),
		Results = results,
		PityCounters = {
			Legendary = finalPityLegendary,
			Mythical = finalPityMythical,
			ActiveStage = finalPityStage,
		},
	}
end

local function executeBannerRoll(
	player: Player,
	count: number,
	isRemoteUI: boolean
): (RollBannerResponse, boolean)
	local userId = player.UserId
	if playerRollBusy[userId] then
		return { Success = false, Message = "Summon already in progress", Results = {} }, true
	end

	playerRollBusy[userId] = true
	local ok, response = pcall(executeBannerRollInternal, player, count, isRemoteUI)
	playerRollBusy[userId] = nil

	if not ok then
		warn(string.format("[GachaService] Error rolling banner for %s: %s", player.Name, tostring(response)))
		return { Success = false, Message = "Internal summon error", Results = {} }, false
	end

	return response :: RollBannerResponse, false
end

local function stopAutoOpenInProfile(player: Player)
	local services = getServices()
	autoOpenTokens[player.UserId] = nil
	autoOpenContexts[player.UserId] = nil

	if player.Parent ~= Players then
		return
	end

	services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.AutoGacha.AutoOpenEnabled then
			return false
		end
		data.AutoGacha.AutoOpenEnabled = false
		return true
	end, "AutoGacha")
end

local function startAutoOpenLoop(player: Player, context: AutoOpenContext)
	local userId = player.UserId
	local nextToken = (autoOpenTokens[userId] or 0) + 1
	autoOpenTokens[userId] = nextToken
	autoOpenContexts[userId] = context

	task.spawn(function()
		task.wait(0.25)
		while autoOpenTokens[userId] == nextToken and player.Parent == Players do
			local services = getServices()
			local profile = services.ProfileManager.GetProfileData(player)
			if not profile or not profile.AutoGacha.AutoOpenEnabled then
				break
			end
			local activeCtx = autoOpenContexts[userId]
			if not activeCtx then
				break
			end

			local response, wasBusy = executeBannerRoll(player, activeCtx.Count, activeCtx.IsRemoteUI)
			if (not response.Success) and (not wasBusy) then
				stopAutoOpenInProfile(player)
				break
			end
			task.wait(math.max(MIN_AUTO_OPEN_INTERVAL_SEC, BASE_AUTO_OPEN_INTERVAL_SEC))
		end
		if autoOpenTokens[userId] == nextToken then
			autoOpenTokens[userId] = nil
		end
	end)
end

local function handleGetBannerState(_player: Player): BannerStateResponse
	return getCurrentHourBanner()
end

local function handleRollBanner(player: Player, payload: any): RollBannerResponse
	if not Remotes.CheckRateLimit(player, "RollBanner", 6, 1) then
		return { Success = false, Message = "Summoning too fast", Results = {} }
	end

	local count = 1
	local isRemoteUI = false
	if type(payload) == "table" then
		local rawCount = payload.Count
		if rawCount ~= nil then
			if rawCount ~= 1 and rawCount ~= 3 and rawCount ~= 10 then
				return { Success = false, Message = "Count must be 1, 3, or 10", Results = {} }
			end
			count = rawCount
		end
		if payload.IsRemoteUI ~= nil then
			if not Remotes.Validators.IsBoolean(payload.IsRemoteUI) then
				return { Success = false, Message = "Invalid IsRemoteUI flag", Results = {} }
			end
			isRemoteUI = payload.IsRemoteUI == true
		end
	end

	local response = executeBannerRoll(player, count, isRemoteUI)
	return response
end

local function sanitizeRarityToggleMap(rawMap: any): { [Types.Rarity]: boolean }
	local clean: { [Types.Rarity]: boolean } = {}
	if type(rawMap) ~= "table" then
		return clean
	end
	for _, rarity in ipairs(AUTO_ELIGIBLE_RARITY_LIST) do
		if rawMap[rarity] == true then
			clean[rarity] = true
		end
	end
	return clean
end

local function handleSetAutoGachaConfig(player: Player, payload: any): AutoGachaResponse
	if not Remotes.CheckRateLimit(player, "SetAutoGachaConfig", 8, 2) then
		return { Success = false, Message = "Too many Auto-Summon updates" }
	end
	if not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid payload" }
	end

	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile not loaded" }
	end

	local nextAutoOpen = if payload.AutoOpenEnabled ~= nil
		then payload.AutoOpenEnabled == true
		else profile.AutoGacha.AutoOpenEnabled
	local nextAutoDelete = if payload.AutoDeleteRarities ~= nil
		then sanitizeRarityToggleMap(payload.AutoDeleteRarities)
		else sanitizeRarityToggleMap(profile.AutoGacha.AutoDeleteRarities)

	local requestedCount = if payload.Count == 10 then 10 elseif payload.Count == 3 then 3 else 1
	local requestedRemote = payload.IsRemoteUI == true

	if nextAutoOpen then
		local hasPass = profile.OwnedGamepasses[GAMEPASS_REMOTE_AND_MULTI] == true
		if (requestedRemote or requestedCount > 1 or not isNearSummonAltar(player)) and not hasPass then
			return { Success = false, Message = "Auto-Summon remote/multi requires Remote Summon Gamepass" }
		end
		if not services.InventoryService.CanAddUnits(player, requestedCount) then
			return { Success = false, Message = "Unit inventory is full" }
		end
	end

	local updatedSnapshot: Types.AutoGachaConfig? = nil
	local mutated = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		data.AutoGacha.AutoOpenEnabled = nextAutoOpen
		data.AutoGacha.AutoDeleteRarities = nextAutoDelete
		data.AutoGacha.AutoFuseRarities = {}
		data.AutoGacha.TargetFuseUnitGUID = nil
		updatedSnapshot = {
			AutoOpenEnabled = data.AutoGacha.AutoOpenEnabled,
			AutoDeleteRarities = data.AutoGacha.AutoDeleteRarities,
			AutoFuseRarities = {},
			TargetFuseUnitGUID = nil,
		}
		return true
	end, "AutoGacha")

	if not mutated then
		return { Success = false, Message = "Failed to save Auto-Summon config" }
	end

	if nextAutoOpen then
		startAutoOpenLoop(player, { Count = requestedCount, IsRemoteUI = requestedRemote })
	else
		autoOpenTokens[player.UserId] = nil
		autoOpenContexts[player.UserId] = nil
	end

	return {
		Success = true,
		Message = "Auto-Summon configuration updated",
		Config = updatedSnapshot,
	}
end

function GachaService.Init(services: Types.ServiceRegistry)
	servicesRef = services
end

function GachaService.Start()
	Remotes.GetFunction(Remotes.FunctionNames.GetBannerState).OnServerInvoke = handleGetBannerState
	Remotes.GetFunction(Remotes.FunctionNames.RollBanner).OnServerInvoke = handleRollBanner
	Remotes.GetFunction(Remotes.FunctionNames.SetAutoGachaConfig).OnServerInvoke = handleSetAutoGachaConfig

	Players.PlayerRemoving:Connect(function(player: Player)
		local userId = player.UserId
		autoOpenTokens[userId] = nil
		autoOpenContexts[userId] = nil
		playerRollBusy[userId] = nil
	end)
end

return GachaService
