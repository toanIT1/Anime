--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local GameplayAnalytics = require(script.Parent.Parent.Data.GameplayAnalytics)

export type ForgeResult = {
	Success: boolean,
	Message: string,
	Equipment: Types.EquipmentInstance?,
	ForgeLevel: number?,
	ForgeXP: number?,
	SoulTowerWarning: string?,
}

export type EnhanceResult = {
	Success: boolean,
	Message: string,
	Outcome: Types.EnhanceOutcome?,
	NewLevel: number?,
	Equipment: Types.EquipmentInstance?,
	Protected: boolean?,
}

type HammerEntry = {
	Id: string,
	Name: string,
	SuccessBonus: number,
}

local VALID_SLOTS: { [string]: Types.EquipmentSlot } = {
	Weapon = "Weapon",
	Necklace = "Necklace",
	Relic = "Relic",
}

local VALID_ENHANCE_HAMMERS: { [string]: boolean } = {
	IronHammer = true,
	MasterHammer = true,
	AstralHammer = true,
}

type EnhanceIdemEntry = {
	Fingerprint: string,
	Result: EnhanceResult,
	StoredAt: number,
}
local enhanceIdemCache: { [Player]: { Entries: { EnhanceIdemEntry }, ById: { [string]: EnhanceIdemEntry? } } } = {}
local IDEM_MAX = 32
local IDEM_TTL = 120

local ForgeService = {}

local services: Types.ServiceRegistry? = nil
local started = false
local playerRemovingConn: RBXScriptConnection? = nil
local inFlightPlayers: { [Player]: boolean } = {}
local rng = Random.new()

local function isValidNumber(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

local function rollEnhanceOutcome(odds: StatCalculator.EnhanceOdds): Types.EnhanceOutcome
	local entries: { { Outcome: Types.EnhanceOutcome, Weight: number } } = {
		{ Outcome = "Success" :: Types.EnhanceOutcome, Weight = odds.Success },
		{ Outcome = "Maintain" :: Types.EnhanceOutcome, Weight = odds.Maintain },
		{ Outcome = "Fail" :: Types.EnhanceOutcome, Weight = odds.Fail },
	}

	local totalWeight = 0
	for _, entry in ipairs(entries) do
		if entry.Weight > 0 then
			totalWeight += entry.Weight
		end
	end
	if totalWeight <= 0 then
		return "Maintain"
	end

	local roll = rng:NextNumber(0, totalWeight)
	local cumulative = 0
	local lastPositive: Types.EnhanceOutcome = "Maintain"
	for _, entry in ipairs(entries) do
		if entry.Weight > 0 then
			lastPositive = entry.Outcome
			cumulative += entry.Weight
			if roll < cumulative then
				return entry.Outcome
			end
		end
	end
	return lastPositive
end

local function executeForgeEquipment(reg: Types.ServiceRegistry, player: Player, payload: any): ForgeResult
	local rawSlot: any = nil
	local rawTier: any = 1
	local rawEquipId: any = nil
	if type(payload) == "string" then
		rawSlot = payload
	elseif type(payload) == "table" then
		rawSlot = payload.Slot
		rawTier = payload.Tier or 1
		rawEquipId = payload.EquipId
	end

	local chosenSlot: Types.EquipmentSlot
	if rawSlot == nil then
		local slots = GameConfig.Forge.Slots
		chosenSlot = slots[rng:NextInteger(1, #slots)]
	elseif type(rawSlot) == "string" and VALID_SLOTS[rawSlot] then
		chosenSlot = VALID_SLOTS[rawSlot]
	else
		return { Success = false, Message = "Invalid equipment slot (must be Weapon, Necklace, or Relic).", Equipment = nil }
	end

	local tier = if type(rawTier) == "number" then math.floor(rawTier) else 1
	local tierCfg = GameConfig.Forge.MaterialTiers[tier]
	if not tierCfg then
		return { Success = false, Message = "Invalid material tier.", Equipment = nil }
	end

	local chosenTemplate: { EquipId: string, Name: string, BaseStat: number }
	if rawEquipId ~= nil then
		if type(rawEquipId) ~= "string" then
			return { Success = false, Message = "Invalid EquipId.", Equipment = nil }
		end
		local catItem = EquipmentCatalog.GetItem(rawEquipId)
		if not catItem or catItem.Tier ~= tier or catItem.Slot ~= chosenSlot then
			return { Success = false, Message = "EquipId does not match requested tier or slot.", Equipment = nil }
		end
		chosenTemplate = { EquipId = catItem.EquipId, Name = catItem.Name, BaseStat = catItem.BaseStat }
	else
		local fallback = tierCfg.Templates[chosenSlot]
		if not fallback then
			return { Success = false, Message = "Equipment template missing.", Equipment = nil }
		end
		chosenTemplate = fallback
	end
	local template = chosenTemplate

	local relicExtra = if chosenSlot == "Relic" then EquipmentCatalog.GetRelicExtraMaterial(tier) else nil

	if not reg.InventoryService.CanAddEquipments(player, 1) then
		return { Success = false, Message = "Equipment inventory is full.", Equipment = nil }
	end

	local failMessage = "Forge failed."
	local craftedEquip: Types.EquipmentInstance? = nil
	local nextForgeLevel = 1
	local nextForgeXP = 0
	local soulTowerWarning: string? = nil

	local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local equipCount = 0
		for _ in pairs(data.Equipments) do
			equipCount += 1
		end
		if equipCount >= reg.InventoryService.GetMaxEquipCapacity(player) then
			failMessage = "Equipment inventory is full."
			return false
		end

		local forgeLevel = math.max(1, math.floor(data.ForgeLevel or 1))
		if forgeLevel < tierCfg.RequiredForgeLevel then
			failMessage = string.format("Requires Forge Level %d to craft %s.", tierCfg.RequiredForgeLevel, tierCfg.Name)
			return false
		end
		if (data.HighestTowerFloor or 0) < (tierCfg.RequiredTowerFloor - 1) and tierCfg.RequiredTowerFloor > 1 then
			failMessage = string.format("Reach Tower Floor %d to unlock %s crafting.", tierCfg.RequiredTowerFloor - 1, tierCfg.Name)
			return false
		end

		if (data.Currencies.TowerCoin or 0) < tierCfg.TowerCoinCost then
			failMessage = string.format("Not enough TowerCoin (requires %d).", tierCfg.TowerCoinCost)
			return false
		end

		for matId, reqAmount in pairs(tierCfg.CraftMaterials) do
			local owned = data.Materials[matId] or 0
			if owned < reqAmount then
				failMessage = string.format("Not enough %s (requires %d).", matId, reqAmount)
				return false
			end
		end

		if relicExtra then
			local ownedExtra = data.Materials[relicExtra.MaterialId] or 0
			if ownedExtra < relicExtra.Count then
				failMessage = string.format("Not enough %s (requires %d).", relicExtra.MaterialId, relicExtra.Count)
				return false
			end
			-- Warn if spending a material needed for the next SoulTower milestone (15, 30, 45)
			local soulLv = data.SoulTowerLevel or 1
			for _, gate in { 15, 30, 45 } do
				if soulLv <= gate then
					local _, reqMat, reqAmt = GameConfig.SoulTower.GetUpgradeCost(gate)
					if reqMat ~= nil and reqMat == relicExtra.MaterialId and reqAmt and (ownedExtra - relicExtra.Count) < reqAmt then
						soulTowerWarning = string.format("Warning: %s is needed for SoulTower Lv.%d -> %d (%d required).", reqMat, gate, gate + 1, reqAmt)
					end
					break
				end
			end
		end

		data.Currencies.TowerCoin -= tierCfg.TowerCoinCost
		for matId, reqAmount in pairs(tierCfg.CraftMaterials) do
			data.Materials[matId] = (data.Materials[matId] or 0) - reqAmount
		end
		if relicExtra then
			data.Materials[relicExtra.MaterialId] = (data.Materials[relicExtra.MaterialId] or 0) - relicExtra.Count
		end

		local forgeMult = 1 + GameConfig.Forge.ForgeLevelStatBonusPerLevel * (forgeLevel - 1)
		local finalBaseStat = math.max(1, math.floor(template.BaseStat * forgeMult + 0.5))

		local specialEffectId: string? = nil
		if chosenSlot == "Necklace" then
			local effects = GameConfig.Forge.NecklaceEffects
			if #effects > 0 then
				specialEffectId = effects[rng:NextInteger(1, #effects)].Id
			end
		end

		local equipment: Types.EquipmentInstance = {
			GUID = HttpService:GenerateGUID(false),
			EquipId = template.EquipId,
			Slot = chosenSlot,
			Tier = tier,
			EnhanceLevel = 0,
			BonusStatValue = finalBaseStat,
			SpecialEffectId = specialEffectId,
			IsLocked = false,
			EquippedByUnitGUID = nil,
		}
		data.Equipments[equipment.GUID] = equipment
		craftedEquip = equipment

		-- Grant Forge XP -> Level Up ForgeLevel
		if forgeLevel < GameConfig.ServerLimits.MaxForgeLevel then
			local xp = (data.ForgeXP or 0) + tierCfg.ForgeXP
			while forgeLevel < GameConfig.ServerLimits.MaxForgeLevel do
				local reqXP = GameConfig.Forge.GetRequiredForgeXP(forgeLevel)
				if xp >= reqXP then
					xp -= reqXP
					forgeLevel += 1
				else
					break
				end
			end
			if forgeLevel >= GameConfig.ServerLimits.MaxForgeLevel then
				forgeLevel = GameConfig.ServerLimits.MaxForgeLevel
				xp = 0
			end
			data.ForgeLevel = forgeLevel
			data.ForgeXP = xp
		end

		nextForgeLevel = data.ForgeLevel
		nextForgeXP = data.ForgeXP
		return true
	end, nil)

	if not mutated or not craftedEquip then
		return { Success = false, Message = failMessage, Equipment = nil }
	end

	local postProfile = reg.ProfileManager.GetProfileData(player)
	GameplayAnalytics.ForgeResult(player, "Craft", tier, 0, "Success")
	if postProfile then
		GameplayAnalytics.EconomySink(player, "TowerCoin", tierCfg.TowerCoinCost, postProfile.Currencies.TowerCoin or 0, "ForgeCraft", chosenSlot)
	end

	return {
		Success = true,
		Message = string.format("Forged %s (Base +%d | Forge Lv.%d)!", template.Name, craftedEquip.BonusStatValue, nextForgeLevel),
		Equipment = craftedEquip,
		ForgeLevel = nextForgeLevel,
		ForgeXP = nextForgeXP,
		SoulTowerWarning = soulTowerWarning,
	}
end

local function executeEnhanceEquipment(reg: Types.ServiceRegistry, player: Player, payload: any): EnhanceResult
	if not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid enhance request payload." }
	end

	local rawEquipGUID = payload.EquipGUID
	if not Remotes.Validators.IsNonEmptyString(rawEquipGUID, 128) then
		return { Success = false, Message = "Invalid equipment GUID." }
	end
	local equipGUID = rawEquipGUID :: string

	local rawHammerId = payload.HammerId
	local hammerId: string? = nil
	local hammerBonus = 0
	if rawHammerId ~= nil then
		if type(rawHammerId) ~= "string" or not VALID_ENHANCE_HAMMERS[rawHammerId] then
			return { Success = false, Message = "Invalid hammer ID." }
		end
		local hammersMap = GameConfig.Forge.Hammers :: { [string]: HammerEntry }
		local hammerCfg = hammersMap[rawHammerId]
		if not hammerCfg then
			return { Success = false, Message = "Hammer configuration missing." }
		end
		hammerId = rawHammerId
		hammerBonus = hammerCfg.SuccessBonus
	end

	local rawUseProtection = payload.UseProtection
	local useProtection = rawUseProtection == true
	if rawUseProtection ~= nil and type(rawUseProtection) ~= "boolean" then
		return { Success = false, Message = "Invalid UseProtection flag." }
	end

	local rawRequestId = payload.RequestId
	local requestId: string? = nil
	local now = os.time()
	if rawRequestId ~= nil then
		if type(rawRequestId) ~= "string" or #rawRequestId == 0 or #rawRequestId > 64 then
			return { Success = false, Message = "Invalid RequestId." }
		end
		requestId = rawRequestId
		local fingerprint = requestId .. "|" .. equipGUID .. "|" .. (hammerId or "") .. "|" .. tostring(useProtection)
		local bucket = enhanceIdemCache[player]
		if bucket then
			local entry = bucket.ById[requestId]
			if entry and (now - entry.StoredAt) <= IDEM_TTL then
				if entry.Fingerprint ~= fingerprint then
					return { Success = false, Message = "RequestId already used with different parameters." }
				end
				return table.clone(entry.Result)
			end
		end
	end

	local maxEnhanceLevel = GameConfig.ServerLimits.MaxEnhanceLevel -- +7
	local failMessage = "Player profile is not loaded."
	local finalOutcome: Types.EnhanceOutcome = "Maintain"
	local finalNewLevel = 0
	local finalProtected = false
	local finalTier = 1
	local finalCostCoin = 0
	local itemDisplayName = "Equipment"
	local updatedEquipSnapshot: Types.EquipmentInstance? = nil

	local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local equip = data.Equipments[equipGUID]
		if not equip then
			failMessage = "Equipment not found."
			return false
		end

		local currentLevel = math.floor(equip.EnhanceLevel or 0)
		if currentLevel < 0 or currentLevel >= maxEnhanceLevel then
			failMessage = string.format("Equipment is already at maximum level (+%d).", maxEnhanceLevel)
			return false
		end

		local tier = math.clamp(math.floor(equip.Tier or 1), 1, 3)
		local costInfo = GameConfig.Forge.GetEnhanceCost(tier, currentLevel)
		if not costInfo then
			failMessage = "Enhance cost configuration missing."
			return false
		end

		local currentCoin = data.Currencies.TowerCoin or 0
		if not isValidNumber(currentCoin) or currentCoin < costInfo.TowerCoin then
			failMessage = string.format("Not enough TowerCoin (requires %d).", costInfo.TowerCoin)
			return false
		end

		local ownedPrimary = data.Materials[costInfo.PrimaryOreId] or 0
		if ownedPrimary < costInfo.PrimaryOreCount then
			failMessage = string.format("Not enough %s (requires %d).", costInfo.PrimaryOreId, costInfo.PrimaryOreCount)
			return false
		end

		local ownedSecondary = data.Materials[costInfo.SecondaryOreId] or 0
		if ownedSecondary < costInfo.SecondaryOreCount then
			failMessage = string.format("Not enough %s (requires %d).", costInfo.SecondaryOreId, costInfo.SecondaryOreCount)
			return false
		end

		local ownedHammer = 0
		if hammerId ~= nil then
			ownedHammer = data.Materials[hammerId] or 0
			if ownedHammer < 1 then
				failMessage = string.format("Not enough %s (requires 1).", hammerId)
				return false
			end
		end

		local ownedScroll = 0
		if useProtection then
			if currentLevel < 4 or currentLevel > 6 then
				failMessage = "Forge Protection Scroll can only be used on +4, +5, or +6 equipment."
				return false
			end
			ownedScroll = data.Materials.ForgeProtectionScroll or 0
			if ownedScroll < 1 then
				failMessage = "Not enough ForgeProtectionScroll (requires 1)."
				return false
			end
		end

		-- Deduct TowerCoin, item-tier Ores, optional Hammer, and optional Protection Scroll
		data.Currencies.TowerCoin = currentCoin - costInfo.TowerCoin
		data.Materials[costInfo.PrimaryOreId] = ownedPrimary - costInfo.PrimaryOreCount
		data.Materials[costInfo.SecondaryOreId] = ownedSecondary - costInfo.SecondaryOreCount
		if hammerId ~= nil then
			data.Materials[hammerId] = ownedHammer - 1
		end
		if useProtection then
			data.Materials.ForgeProtectionScroll = ownedScroll - 1
		end

		finalTier = tier
		finalCostCoin = costInfo.TowerCoin

		local odds = StatCalculator.GetEnhanceOdds(currentLevel, hammerBonus)
		local outcome = rollEnhanceOutcome(odds)
		if useProtection and outcome == "Fail" then
			outcome = "Maintain"
			finalProtected = true
		end
		finalOutcome = outcome

		local tierCfg = GameConfig.Forge.MaterialTiers[tier]
		local tpl = if tierCfg then tierCfg.Templates[equip.Slot] else nil
		itemDisplayName = if tpl then tpl.Name else equip.Slot

		local delta = if outcome == "Success" then 1 elseif outcome == "Fail" then -1 else 0
		local newLevel = math.clamp(currentLevel + delta, 0, maxEnhanceLevel)
		equip.EnhanceLevel = newLevel
		finalNewLevel = newLevel
		updatedEquipSnapshot = table.clone(equip)

		return true
	end, nil)

	if not mutated then
		return { Success = false, Message = failMessage }
	end

	reg.InventoryService.RefreshActiveSquadStats(player)

	local message: string
	if finalOutcome == "Success" then
		message = string.format("SUCCESS! %s enhanced to +%d!", itemDisplayName, finalNewLevel)
	elseif finalOutcome == "Maintain" then
		message = string.format("MAINTAINED! %s stayed at +%d.", itemDisplayName, finalNewLevel)
	else
		message = string.format("FAILED! %s dropped to +%d.", itemDisplayName, finalNewLevel)
	end

	local postProfile = reg.ProfileManager.GetProfileData(player)
	GameplayAnalytics.ForgeResult(player, "Enhance", finalTier, finalNewLevel, finalOutcome)
	if postProfile and finalCostCoin > 0 then
		GameplayAnalytics.EconomySink(player, "TowerCoin", finalCostCoin, postProfile.Currencies.TowerCoin or 0, "ForgeEnhance", "Equipment")
	end

	local result: EnhanceResult = {
		Success = true,
		Message = message,
		Outcome = finalOutcome,
		NewLevel = finalNewLevel,
		Equipment = updatedEquipSnapshot,
		Protected = finalProtected,
	}

	if requestId then
		local fingerprint = requestId .. "|" .. equipGUID .. "|" .. (hammerId or "") .. "|" .. tostring(useProtection)
		local bucket = enhanceIdemCache[player]
		if not bucket then
			bucket = { Entries = {}, ById = {} }
			enhanceIdemCache[player] = bucket
		end
		if #bucket.Entries >= IDEM_MAX then
			local oldest = table.remove(bucket.Entries, 1)
			if oldest ~= nil then
				local sep = string.find(oldest.Fingerprint, "|", 1, true)
				local oldId = if sep then string.sub(oldest.Fingerprint, 1, sep - 1) else oldest.Fingerprint
				bucket.ById[oldId] = nil
			end
		end
		local entry: EnhanceIdemEntry = { Fingerprint = fingerprint, Result = table.clone(result), StoredAt = now }
		table.insert(bucket.Entries, entry)
		bucket.ById[requestId] = entry
	end

	return result
end

local function tryAcquirePlayerLock(player: Player): (Types.ServiceRegistry?, string?)
	local reg = services
	if not reg then
		return nil, "ForgeService is not initialized."
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player:IsDescendantOf(Players) then
		return nil, "Invalid player."
	end
	if inFlightPlayers[player] then
		return nil, "Another forge operation is already in progress."
	end
	inFlightPlayers[player] = true
	return reg, nil
end

function ForgeService.ForgeEquipment(player: Player, payload: any): ForgeResult
	local reg, lockErr = tryAcquirePlayerLock(player)
	if not reg then
		return { Success = false, Message = lockErr or "Forge unavailable." }
	end

	local ok, result = pcall(executeForgeEquipment, reg, player, payload)
	inFlightPlayers[player] = nil

	if not ok then
		warn("[ForgeService] ForgeEquipment error:", result)
		return { Success = false, Message = "Internal forge error." }
	end
	return (result :: any) :: ForgeResult
end

function ForgeService.EnhanceEquipment(player: Player, payload: any): EnhanceResult
	local reg, lockErr = tryAcquirePlayerLock(player)
	if not reg then
		return { Success = false, Message = lockErr or "Enhance unavailable." }
	end

	local ok, result = pcall(executeEnhanceEquipment, reg, player, payload)
	inFlightPlayers[player] = nil

	if not ok then
		warn("[ForgeService] EnhanceEquipment error:", result)
		return { Success = false, Message = "Internal enhance error." }
	end
	return (result :: any) :: EnhanceResult
end

function ForgeService.Init(serviceRegistry: Types.ServiceRegistry)
	services = serviceRegistry
end

function ForgeService.Start()
	if started then
		return
	end
	if not services then
		error("[ForgeService] Start() called before Init(services)")
	end
	started = true

	if playerRemovingConn then
		playerRemovingConn:Disconnect()
	end
	playerRemovingConn = Players.PlayerRemoving:Connect(function(player: Player)
		inFlightPlayers[player] = nil
		enhanceIdemCache[player] = nil
	end)

	Remotes.GetFunction(Remotes.FunctionNames.ForgeEquipment).OnServerInvoke = function(player: Player, payload: any): ForgeResult
		return ForgeService.ForgeEquipment(player, payload)
	end

	Remotes.GetFunction(Remotes.FunctionNames.EnhanceEquipment).OnServerInvoke = function(player: Player, payload: any): EnhanceResult
		return ForgeService.EnhanceEquipment(player, payload)
	end
end

return ForgeService
