--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

type EggConfig = {
	WorldId: Types.WorldId,
	DisplayName: string,
	GoldCost: number,
	Position: Vector3,
}

type RarityWeightEntry = {
	Rarity: Types.Rarity,
	Weight: number,
}

type RankWeightEntry = {
	Rank: Types.RankTier,
	Weight: number,
}

export type RollEggItemResult = {
	Unit: Types.UnitInstance,
	UnitId: string,
	UnitName: string,
	Rarity: Types.Rarity,
	WorldId: Types.WorldId,
	Potential: Types.RankTier,
	StatRanks: Types.StatRanks,
	Action: string,
	GrantedFuseEXP: number,
	IsNewDiscovery: boolean,
	WasPityTriggered: boolean,
}

export type RollEggResponse = {
	Success: boolean,
	Message: string,
	Results: { RollEggItemResult },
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
	WorldId: Types.WorldId,
	Count: number,
	IsRemoteUI: boolean,
}

local MAX_EGG_INTERACT_DISTANCE = 28
local BASE_AUTO_OPEN_INTERVAL_SEC = 1.4
local MIN_AUTO_OPEN_INTERVAL_SEC = 0.35
local MIN_COMMON_OR_UNCOMMON_WEIGHT = 5.0
local GAMEPASS_REMOTE_AND_MULTI = "GP_RemoteEggAndMulti"

local EGGS_BY_WORLD: { [string]: EggConfig? } = {
	DragonBall = GameConfig.Gacha.Eggs.DragonBall,
	OnePiece = GameConfig.Gacha.Eggs.OnePiece,
	JujutsuKaisen = GameConfig.Gacha.Eggs.JujutsuKaisen,
}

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
	Secret = true,
}

-- Mythical, Secret, Craft, and Potential == "S" are strictly immune from Auto-Delete/Auto-Fuse
local HARD_PROTECTED_RARITIES: { [Types.Rarity]: boolean } = {
	Mythical = true,
	Secret = true,
	Craft = true,
}

local WORLD_PRIORITY_ORDER: { Types.WorldId } = {
	"JujutsuKaisen",
	"OnePiece",
	"DragonBall",
}

local GachaService = {}

local servicesRef: Types.ServiceRegistry? = nil
local rng = Random.new()

local playerRollBusy: { [number]: boolean? } = {}
local autoOpenTokens: { [number]: number? } = {}
local autoOpenContexts: { [number]: AutoOpenContext? } = {}
local lastRollContexts: { [number]: AutoOpenContext? } = {}

-- Precompute base unit pools indexed by [WorldId][Rarity] for O(1) lookup
local unitPoolByWorldAndRarity: { [Types.WorldId]: { [Types.Rarity]: { Types.UnitDefinition }? }? } = {}
for _, unitDef in pairs(GameConfig.Units) do
	if unitDef.IsBaseIndexUnit and (not unitDef.IsEvolvedForm) and unitDef.Rarity ~= "Craft" then
		local worldPools = unitPoolByWorldAndRarity[unitDef.WorldId]
		if not worldPools then
			worldPools = {}
			unitPoolByWorldAndRarity[unitDef.WorldId] = worldPools
		end
		local safeWorldPools = worldPools :: { [Types.Rarity]: { Types.UnitDefinition }? }
		local rarityPool = safeWorldPools[unitDef.Rarity]
		if not rarityPool then
			rarityPool = {}
			safeWorldPools[unitDef.Rarity] = rarityPool
		end
		table.insert(rarityPool :: { Types.UnitDefinition }, unitDef)
	end
end

local function getServices(): Types.ServiceRegistry
	assert(servicesRef ~= nil, "[GachaService] Init(services) must be called before use")
	return servicesRef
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

local function isPlayerNearEgg(player: Player, eggPosition: Vector3): boolean
	local pos = getPlayerRootPosition(player)
	if not pos then
		return false
	end
	return (pos - eggPosition).Magnitude <= MAX_EGG_INTERACT_DISTANCE
end

local function findNearestUnlockedEggWorld(player: Player, profile: Types.PlayerProfileData): Types.WorldId?
	local pos = getPlayerRootPosition(player)
	if not pos then
		return nil
	end

	local bestWorld: Types.WorldId? = nil
	local bestDistance = MAX_EGG_INTERACT_DISTANCE
	for _, worldId in ipairs(WORLD_PRIORITY_ORDER) do
		if profile.UnlockedWorlds[worldId] then
			local eggCfg = EGGS_BY_WORLD[worldId]
			if eggCfg then
				local dist = (pos - eggCfg.Position).Magnitude
				if dist <= bestDistance then
					bestDistance = dist
					bestWorld = eggCfg.WorldId
				end
			end
		end
	end
	return bestWorld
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

	-- Shift added luck mass away from Common (then Uncommon if saturated) so Luck boosts stay proportional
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

local function pickBaseUnitDefinition(worldId: Types.WorldId, rarity: Types.Rarity): Types.UnitDefinition?
	local worldPools = unitPoolByWorldAndRarity[worldId]
	if not worldPools then
		return nil
	end
	local pool = worldPools[rarity]
	if not pool or #pool == 0 then
		return nil
	end
	local index = rng:NextInteger(1, #pool)
	return pool[index]
end

local function createSummonedUnitInstance(unitDef: Types.UnitDefinition): Types.UnitInstance
	return {
		GUID = HttpService:GenerateGUID(false),
		UnitId = unitDef.Id,
		Level = 1,
		EXP = 0,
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
			Armor = nil,
			Boots = nil,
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

local function applyFuseEXPToUnit(targetUnit: Types.UnitInstance, gainedExp: number): boolean
	local maxLevel = GameConfig.ServerLimits.MaxUnitLevel
	if targetUnit.Level >= maxLevel or gainedExp <= 0 then
		return false
	end

	local previousLevel = targetUnit.Level
	targetUnit.EXP += gainedExp
	while targetUnit.Level < maxLevel do
		local required = StatCalculator.GetRequiredEXP(targetUnit.Level)
		if targetUnit.EXP >= required then
			targetUnit.EXP -= required
			targetUnit.Level += 1
		else
			break
		end
	end

	if targetUnit.Level >= maxLevel then
		targetUnit.Level = maxLevel
		targetUnit.EXP = 0
	end

	return targetUnit.Level > previousLevel
end

local function isUnitInActiveSquad(data: Types.PlayerProfileData, unitGUID: string): boolean
	for _, guid in ipairs(data.ActiveSquad) do
		if guid == unitGUID then
			return true
		end
	end
	return false
end

local function sanitizeRarityToggleMap(rawMap: any): { [Types.Rarity]: boolean }
	local clean: { [Types.Rarity]: boolean } = {}
	if type(rawMap) ~= "table" then
		return clean
	end
	local typedMap = rawMap :: { [string]: any }
	for _, rarity in ipairs(AUTO_ELIGIBLE_RARITY_LIST) do
		if typedMap[rarity] == true then
			clean[rarity] = true
		end
	end
	return clean
end

local function copyAutoGachaConfig(config: Types.AutoGachaConfig): Types.AutoGachaConfig
	local deleteCopy: { [Types.Rarity]: boolean } = {}
	local fuseCopy: { [Types.Rarity]: boolean } = {}
	for _, rarity in ipairs(AUTO_ELIGIBLE_RARITY_LIST) do
		if config.AutoDeleteRarities[rarity] == true then
			deleteCopy[rarity] = true
		end
		if config.AutoFuseRarities[rarity] == true then
			fuseCopy[rarity] = true
		end
	end
	return {
		AutoOpenEnabled = config.AutoOpenEnabled,
		AutoDeleteRarities = deleteCopy,
		AutoFuseRarities = fuseCopy,
		TargetFuseUnitGUID = config.TargetFuseUnitGUID,
	}
end

local function getLuckMultiplier(player: Player, profile: Types.PlayerProfileData): number
	local services = getServices()
	local achBonuses = StatCalculator.GetAchievementBonuses(profile)
	local activeBuffs = services.CombatService.GetActiveBuffMultipliers(player)
	local luckBuff = 0
	if type(activeBuffs) == "table" then
		local rawBuff = activeBuffs["LuckBuff"]
		if type(rawBuff) == "number" and rawBuff == rawBuff then
			luckBuff = math.max(0, rawBuff)
		end
	end
	return 1 + math.max(0, achBonuses.LuckBonus) + luckBuff
end

local function executeEggRollInternal(
	player: Player,
	worldId: Types.WorldId,
	count: number,
	isRemoteUI: boolean
): RollEggResponse
	local services = getServices()
	local eggConfig = EGGS_BY_WORLD[worldId]
	if not eggConfig then
		return {
			Success = false,
			Message = "Invalid egg world",
			Results = {},
		}
	end

	if count ~= 1 and count ~= 3 then
		return {
			Success = false,
			Message = "Roll count must be 1 or 3",
			Results = {},
		}
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return {
			Success = false,
			Message = "Profile not loaded",
			Results = {},
		}
	end

	if profile.UnlockedWorlds[worldId] ~= true then
		return {
			Success = false,
			Message = "World is not unlocked",
			Results = {},
		}
	end

	local hasRemoteAndMultiPass = profile.OwnedGamepasses[GAMEPASS_REMOTE_AND_MULTI] == true
	local isNear = isPlayerNearEgg(player, eggConfig.Position)
	if (isRemoteUI or (not isNear) or count == 3) and (not hasRemoteAndMultiPass) then
		if count == 3 then
			return {
				Success = false,
				Message = "3x Egg Open requires the Remote Egg & Multi Gamepass",
				Results = {},
			}
		end
		return {
			Success = false,
			Message = "Move closer to the Egg or own the Remote Egg Gamepass",
			Results = {},
		}
	end

	if not services.InventoryService.CanAddUnits(player, count) then
		return {
			Success = false,
			Message = "Unit inventory is full",
			Results = {},
		}
	end

	local totalGoldCost = eggConfig.GoldCost * count
	if profile.Currencies.Gold < totalGoldCost then
		return {
			Success = false,
			Message = "Not enough Gold",
			Results = {},
		}
	end

	local luckMultiplier = getLuckMultiplier(player, profile)
	local legendaryThreshold = GameConfig.Gacha.PityThresholds.Legendary
	local mythicalThreshold = GameConfig.Gacha.PityThresholds.Mythical
	local maxLevel = GameConfig.ServerLimits.MaxUnitLevel

	local results: { RollEggItemResult } = {}
	local keptUnitsToGrant: { Types.UnitInstance } = {}
	local squadUnitLeveledUp = false
	local failureMessage = "Failed to roll egg"
	local finalPityLegendary = profile.PityCounters.Legendary
	local finalPityMythical = profile.PityCounters.Mythical
	local finalPityStage: Types.PityStage = if profile.PityCounters.ActiveStage == "Mythical" then "Mythical" else "Legendary"

	local mutated = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.UnlockedWorlds[worldId] ~= true then
			failureMessage = "World is not unlocked"
			return false
		end
		if data.Currencies.Gold < totalGoldCost then
			failureMessage = "Not enough Gold"
			return false
		end

		data.Currencies.Gold -= totalGoldCost

		local targetFuseGUID = data.AutoGacha.TargetFuseUnitGUID
		local autoDeleteMap = data.AutoGacha.AutoDeleteRarities
		local autoFuseMap = data.AutoGacha.AutoFuseRarities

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

			local unitDef = pickBaseUnitDefinition(worldId, rolledRarity)
			if not unitDef then
				-- Refund by aborting the atomic mutation if pool is unexpectedly empty
				failureMessage = "No summonable units found for world and rarity"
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
			local grantedFuseEXP = 0

			if not isHardProtectedUnit(unitInstance, unitDef) then
				local targetUnit: Types.UnitInstance? = if targetFuseGUID then data.Units[targetFuseGUID] else nil
				local canAutoFuse = (autoFuseMap[unitDef.Rarity] == true)
					and (targetUnit ~= nil)
					and (targetUnit.Level < maxLevel)

				if canAutoFuse and targetUnit then
					local expValue = StatCalculator.GetFeedEXPValue(unitInstance)
					local leveledUp = applyFuseEXPToUnit(targetUnit, expValue)
					if leveledUp and targetFuseGUID and isUnitInActiveSquad(data, targetFuseGUID) then
						squadUnitLeveledUp = true
					end
					action = "AutoFused"
					grantedFuseEXP = expValue
				elseif autoDeleteMap[unitDef.Rarity] == true then
					action = "AutoDeleted"
				end
			end

			if action == "Kept" then
				table.insert(keptUnitsToGrant, unitInstance)
			end

			table.insert(results, {
				Unit = unitInstance,
				UnitId = unitDef.Id,
				UnitName = unitDef.Name,
				Rarity = unitDef.Rarity,
				WorldId = unitDef.WorldId,
				Potential = unitInstance.Potential,
				StatRanks = unitInstance.StatRanks,
				Action = action,
				GrantedFuseEXP = grantedFuseEXP,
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
		return {
			Success = false,
			Message = failureMessage,
			Results = {},
		}
	end

	for _, unitInstance in ipairs(keptUnitsToGrant) do
		local granted = services.InventoryService.GrantUnit(player, unitInstance)
		if not granted then
			warn(string.format("[GachaService] GrantUnit returned false for %s (%s)", player.Name, unitInstance.UnitId))
		end
	end

	if squadUnitLeveledUp then
		services.InventoryService.RefreshActiveSquadStats(player)
	end

	services.AchievementService.IncrementProgress(player, "Eggs", count)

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

	lastRollContexts[player.UserId] = {
		WorldId = worldId,
		Count = count,
		IsRemoteUI = isRemoteUI,
	}

	return {
		Success = true,
		Message = string.format("Rolled %d egg(s)", count),
		Results = results,
		PityCounters = {
			Legendary = finalPityLegendary,
			Mythical = finalPityMythical,
			ActiveStage = finalPityStage,
		},
	}
end

local function executeEggRoll(
	player: Player,
	worldId: Types.WorldId,
	count: number,
	isRemoteUI: boolean
): (RollEggResponse, boolean)
	local userId = player.UserId
	if playerRollBusy[userId] then
		return {
			Success = false,
			Message = "Roll already in progress",
			Results = {},
		}, true
	end

	playerRollBusy[userId] = true
	local ok, response = pcall(executeEggRollInternal, player, worldId, count, isRemoteUI)
	playerRollBusy[userId] = nil

	if not ok then
		warn(string.format("[GachaService] Error rolling egg for %s: %s", player.Name, tostring(response)))
		return {
			Success = false,
			Message = "Internal server error while rolling egg",
			Results = {},
		}, false
	end

	return response :: RollEggResponse, false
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

local function computeAutoOpenDelay(player: Player): number
	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return BASE_AUTO_OPEN_INTERVAL_SEC
	end
	local achBonuses = StatCalculator.GetAchievementBonuses(profile)
	local speedFactor = 1 + math.max(0, achBonuses.EggSpeedBonus)
	return math.max(MIN_AUTO_OPEN_INTERVAL_SEC, BASE_AUTO_OPEN_INTERVAL_SEC / speedFactor)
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

			local response, wasBusy = executeEggRoll(player, activeCtx.WorldId, activeCtx.Count, activeCtx.IsRemoteUI)
			if (not response.Success) and (not wasBusy) then
				stopAutoOpenInProfile(player)
				break
			end

			local waitSeconds = computeAutoOpenDelay(player)
			task.wait(waitSeconds)
		end

		if autoOpenTokens[userId] == nextToken then
			autoOpenTokens[userId] = nil
		end
	end)
end

local function resolveAutoOpenWorld(
	player: Player,
	profile: Types.PlayerProfileData,
	requestedWorldId: any
): (Types.WorldId?, string?)
	if requestedWorldId ~= nil then
		if not Remotes.Validators.IsNonEmptyString(requestedWorldId, 32) then
			return nil, "Invalid WorldId"
		end
		local worldId = requestedWorldId :: Types.WorldId
		if not EGGS_BY_WORLD[worldId] then
			return nil, "No egg exists in specified world"
		end
		if profile.UnlockedWorlds[worldId] ~= true then
			return nil, "World is not unlocked"
		end
		return worldId, nil
	end

	local existingAutoCtx = autoOpenContexts[player.UserId]
	if existingAutoCtx and EGGS_BY_WORLD[existingAutoCtx.WorldId] and profile.UnlockedWorlds[existingAutoCtx.WorldId] == true then
		return existingAutoCtx.WorldId, nil
	end

	local nearbyWorld = findNearestUnlockedEggWorld(player, profile)
	if nearbyWorld then
		return nearbyWorld, nil
	end

	local lastCtx = lastRollContexts[player.UserId]
	if lastCtx and EGGS_BY_WORLD[lastCtx.WorldId] and profile.UnlockedWorlds[lastCtx.WorldId] == true then
		return lastCtx.WorldId, nil
	end

	if profile.UnlockedWorlds.DragonBall == true then
		return "DragonBall", nil
	end

	return nil, "No unlocked egg world found"
end

local function handleRollEgg(player: Player, rawPayload: any, ...: any): RollEggResponse
	if not Remotes.CheckRateLimit(player, "RollEgg", 10, 1.5) then
		return {
			Success = false,
			Message = "Rolling too fast, please wait a moment",
			Results = {},
		}
	end

	if not Remotes.Validators.IsTable(rawPayload) then
		return {
			Success = false,
			Message = "Invalid RollEgg payload",
			Results = {},
		}
	end

	local payload = rawPayload :: { [string]: any }
	if not Remotes.Validators.IsNonEmptyString(payload.WorldId, 32) then
		return {
			Success = false,
			Message = "Invalid WorldId",
			Results = {},
		}
	end

	if type(payload.Count) ~= "number" or (payload.Count ~= 1 and payload.Count ~= 3) then
		return {
			Success = false,
			Message = "Count must be 1 or 3",
			Results = {},
		}
	end

	if payload.IsRemoteUI ~= nil and type(payload.IsRemoteUI) ~= "boolean" then
		return {
			Success = false,
			Message = "IsRemoteUI must be a boolean",
			Results = {},
		}
	end

	local worldId = payload.WorldId :: Types.WorldId
	local count = payload.Count :: number
	local isRemoteUI = payload.IsRemoteUI == true

	local response = executeEggRoll(player, worldId, count, isRemoteUI)
	return response
end

local function handleSetAutoGachaConfig(player: Player, rawPayload: any, ...: any): AutoGachaResponse
	if not Remotes.CheckRateLimit(player, "SetAutoGachaConfig", 10, 2.0) then
		return {
			Success = false,
			Message = "Too many Auto-Gacha updates, please slow down",
		}
	end

	if not Remotes.Validators.IsTable(rawPayload) then
		return {
			Success = false,
			Message = "Invalid Auto-Gacha payload",
		}
	end

	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return {
			Success = false,
			Message = "Profile not loaded",
		}
	end

	local payload = rawPayload :: { [string]: any }
	if payload.AutoOpenEnabled ~= nil and type(payload.AutoOpenEnabled) ~= "boolean" then
		return {
			Success = false,
			Message = "AutoOpenEnabled must be a boolean",
		}
	end
	if payload.AutoDeleteRarities ~= nil and type(payload.AutoDeleteRarities) ~= "table" then
		return {
			Success = false,
			Message = "AutoDeleteRarities must be a table",
		}
	end
	if payload.AutoFuseRarities ~= nil and type(payload.AutoFuseRarities) ~= "table" then
		return {
			Success = false,
			Message = "AutoFuseRarities must be a table",
		}
	end
	if payload.IsRemoteUI ~= nil and type(payload.IsRemoteUI) ~= "boolean" then
		return {
			Success = false,
			Message = "IsRemoteUI must be a boolean",
		}
	end

	local nextAutoOpen = if payload.AutoOpenEnabled ~= nil
		then payload.AutoOpenEnabled :: boolean
		else profile.AutoGacha.AutoOpenEnabled

	local existingAutoCtx = autoOpenContexts[player.UserId]
	local requestedCount = if existingAutoCtx then existingAutoCtx.Count else 1
	if payload.Count ~= nil then
		if type(payload.Count) ~= "number" or (payload.Count ~= 1 and payload.Count ~= 3) then
			return {
				Success = false,
				Message = "Count must be 1 or 3",
			}
		end
		requestedCount = payload.Count :: number
	end

	local requestedRemoteUI = if payload.IsRemoteUI ~= nil
		then payload.IsRemoteUI == true
		elseif existingAutoCtx then existingAutoCtx.IsRemoteUI
		else false

	local targetFuseGUID: string? = profile.AutoGacha.TargetFuseUnitGUID
	if payload.ClearTargetFuse == true or payload.TargetFuseUnitGUID == false or payload.TargetFuseUnitGUID == "" then
		targetFuseGUID = nil
	elseif payload.TargetFuseUnitGUID ~= nil then
		if not Remotes.Validators.IsNonEmptyString(payload.TargetFuseUnitGUID, 64) then
			return {
				Success = false,
				Message = "Invalid TargetFuseUnitGUID",
			}
		end
		local candidateGUID = payload.TargetFuseUnitGUID :: string
		if profile.Units[candidateGUID] then
			targetFuseGUID = candidateGUID
		elseif nextAutoOpen == false then
			targetFuseGUID = nil
		else
			return {
				Success = false,
				Message = "Target fuse unit does not exist",
			}
		end
	elseif targetFuseGUID and not profile.Units[targetFuseGUID] then
		targetFuseGUID = nil
	end

	local hasDeleteUpdate = payload.AutoDeleteRarities ~= nil
	local hasFuseUpdate = payload.AutoFuseRarities ~= nil
	local nextAutoDelete = if hasDeleteUpdate
		then sanitizeRarityToggleMap(payload.AutoDeleteRarities)
		else sanitizeRarityToggleMap(profile.AutoGacha.AutoDeleteRarities)
	local nextAutoFuse = if hasFuseUpdate
		then sanitizeRarityToggleMap(payload.AutoFuseRarities)
		else sanitizeRarityToggleMap(profile.AutoGacha.AutoFuseRarities)

	-- Ensure a rarity is never enabled in both AutoDelete and AutoFuse at the same time
	for _, rarity in ipairs(AUTO_ELIGIBLE_RARITY_LIST) do
		if nextAutoDelete[rarity] and nextAutoFuse[rarity] then
			if hasFuseUpdate and not hasDeleteUpdate then
				nextAutoDelete[rarity] = nil
			elseif hasDeleteUpdate and not hasFuseUpdate then
				nextAutoFuse[rarity] = nil
			elseif targetFuseGUID ~= nil then
				nextAutoDelete[rarity] = nil
			else
				nextAutoFuse[rarity] = nil
			end
		end
	end

	local autoOpenContext: AutoOpenContext? = nil
	if nextAutoOpen then
		local resolvedWorld, worldErr = resolveAutoOpenWorld(player, profile, payload.WorldId)
		if not resolvedWorld then
			return {
				Success = false,
				Message = worldErr or "Unable to determine egg world for Auto-Open",
			}
		end

		local eggCfg = EGGS_BY_WORLD[resolvedWorld]
		if not eggCfg then
			return {
				Success = false,
				Message = "Invalid egg world",
			}
		end

		local hasPass = profile.OwnedGamepasses[GAMEPASS_REMOTE_AND_MULTI] == true
		local isNear = isPlayerNearEgg(player, eggCfg.Position)
		if (requestedRemoteUI or (not isNear) or requestedCount == 3) and (not hasPass) then
			return {
				Success = false,
				Message = if requestedCount == 3
					then "3x Auto-Open requires Remote Egg & Multi Gamepass"
					else "Move closer to the Egg or own Remote Egg Gamepass to Auto-Open",
			}
		end

		if not services.InventoryService.CanAddUnits(player, requestedCount) then
			return {
				Success = false,
				Message = "Unit inventory is full",
			}
		end

		if profile.Currencies.Gold < (eggCfg.GoldCost * requestedCount) then
			return {
				Success = false,
				Message = "Not enough Gold to start Auto-Open",
			}
		end

		autoOpenContext = {
			WorldId = resolvedWorld,
			Count = requestedCount,
			IsRemoteUI = requestedRemoteUI,
		}
	end

	local updatedConfigSnapshot: Types.AutoGachaConfig? = nil
	local mutated = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		data.AutoGacha.AutoOpenEnabled = nextAutoOpen
		data.AutoGacha.AutoDeleteRarities = nextAutoDelete
		data.AutoGacha.AutoFuseRarities = nextAutoFuse
		data.AutoGacha.TargetFuseUnitGUID = targetFuseGUID
		updatedConfigSnapshot = copyAutoGachaConfig(data.AutoGacha)
		return true
	end, "AutoGacha")

	if not mutated then
		return {
			Success = false,
			Message = "Failed to save Auto-Gacha configuration",
		}
	end

	if nextAutoOpen and autoOpenContext then
		startAutoOpenLoop(player, autoOpenContext)
	else
		autoOpenTokens[player.UserId] = nil
		autoOpenContexts[player.UserId] = nil
	end

	return {
		Success = true,
		Message = "Auto-Gacha configuration updated",
		Config = updatedConfigSnapshot,
	}
end

function GachaService.Init(services: Types.ServiceRegistry)
	servicesRef = services
end

function GachaService.Start()
	local rollEggFn = Remotes.GetFunction(Remotes.FunctionNames.RollEgg)
	rollEggFn.OnServerInvoke = handleRollEgg

	local setAutoFn = Remotes.GetFunction(Remotes.FunctionNames.SetAutoGachaConfig)
	setAutoFn.OnServerInvoke = handleSetAutoGachaConfig

	Players.PlayerRemoving:Connect(function(player: Player)
		local userId = player.UserId
		autoOpenTokens[userId] = nil
		autoOpenContexts[userId] = nil
		playerRollBusy[userId] = nil
		lastRollContexts[userId] = nil
	end)
end

return GachaService
