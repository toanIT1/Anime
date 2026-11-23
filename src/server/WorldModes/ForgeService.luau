--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

export type ForgeResult = {
	Success: boolean,
	Message: string,
	Equipment: Types.EquipmentInstance?,
}

export type EnhanceResult = {
	Success: boolean,
	Message: string,
	Outcome: Types.EnhanceOutcome?,
	NewLevel: number?,
	Equipment: Types.EquipmentInstance?,
	UpgradedRarity: boolean?,
	UpgradedFrom: Types.EquipmentRarity?,
	UpgradedTo: Types.EquipmentRarity?,
}

type EquipmentTemplateEntry = {
	EquipId: string,
	Name: string,
	BaseStat: number,
}

type EnhanceCostEntry = {
	Gold: number,
	OreId: string,
	OreCount: number,
}

type HammerEntry = {
	Id: string,
	Name: string,
	SuccessBonus: number,
	RankUpBonus: number?,
}

local VALID_SLOTS: { [string]: Types.EquipmentSlot } = {
	Weapon = "Weapon",
	Armor = "Armor",
	Boots = "Boots",
	Necklace = "Necklace",
}

local VALID_ENHANCE_HAMMERS: { [string]: boolean } = {
	IronHammer = true,
	MasterHammer = true,
}

local ForgeService = {}

local services: Types.ServiceRegistry? = nil
local started = false
local playerRemovingConn: RBXScriptConnection? = nil
local inFlightPlayers: { [Player]: boolean } = {}
local rng = Random.new()

local function isValidNumber(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

local function rollEquipmentRarity(): Types.EquipmentRarity
	local weights = GameConfig.Forge.RarityWeights
	local totalWeight = 0
	for _, entry in ipairs(weights) do
		if entry.Weight > 0 then
			totalWeight += entry.Weight
		end
	end

	if totalWeight <= 0 then
		return "Rare"
	end

	local roll = rng:NextNumber(0, totalWeight)
	local cumulative = 0
	local lastPositive: Types.EquipmentRarity = "Rare"
	for _, entry in ipairs(weights) do
		if entry.Weight > 0 then
			lastPositive = entry.Rarity
			cumulative += entry.Weight
			if roll < cumulative then
				return entry.Rarity
			end
		end
	end

	return lastPositive
end

local function rollEnhanceOutcome(odds: StatCalculator.EnhanceOdds): Types.EnhanceOutcome
	local entries: { { Outcome: Types.EnhanceOutcome, Weight: number } } = {
		{ Outcome = "RankUp" :: Types.EnhanceOutcome, Weight = odds.RankUp },
		{ Outcome = "Success" :: Types.EnhanceOutcome, Weight = odds.Success },
		{ Outcome = "Maintain" :: Types.EnhanceOutcome, Weight = odds.Maintain },
		{ Outcome = "MinusOne" :: Types.EnhanceOutcome, Weight = odds.MinusOne },
		{ Outcome = "Destroyed" :: Types.EnhanceOutcome, Weight = odds.Destroyed },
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

local function refundForgeCost(reg: Types.ServiceRegistry, player: Player)
	local forgeCost = GameConfig.Forge.ForgeCost
	local materialsCost = forgeCost.Materials :: { [string]: number }
	reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		data.Currencies.Gold += forgeCost.Gold
		for matId, amount in pairs(materialsCost) do
			data.Materials[matId] = (data.Materials[matId] or 0) + amount
		end
		return true
	end, "Equipments")
end

local function executeForgeEquipment(reg: Types.ServiceRegistry, player: Player, targetSlot: any): ForgeResult
	local chosenSlot: Types.EquipmentSlot
	if targetSlot == nil then
		local slots = GameConfig.Forge.Slots
		if #slots == 0 then
			return { Success = false, Message = "No equipment slots configured.", Equipment = nil }
		end
		chosenSlot = slots[rng:NextInteger(1, #slots)]
	elseif type(targetSlot) == "string" then
		local mappedSlot = VALID_SLOTS[targetSlot]
		if not mappedSlot then
			return { Success = false, Message = "Invalid equipment slot.", Equipment = nil }
		end
		chosenSlot = mappedSlot
	else
		return { Success = false, Message = "Invalid equipment slot.", Equipment = nil }
	end

	if not reg.ProfileManager.GetProfileData(player) then
		return { Success = false, Message = "Player profile is not loaded.", Equipment = nil }
	end

	if not reg.InventoryService.CanAddEquipments(player, 1) then
		return { Success = false, Message = "Equipment inventory is full.", Equipment = nil }
	end

	local maxEquipCap = reg.InventoryService.GetMaxEquipCapacity(player)
	local forgeCost = GameConfig.Forge.ForgeCost
	local materialsCost = forgeCost.Materials :: { [string]: number }
	local failMessage = "Player profile is not loaded."

	local deducted = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local equipCount = 0
		for _ in pairs(data.Equipments) do
			equipCount += 1
		end
		if equipCount >= maxEquipCap then
			failMessage = "Equipment inventory is full."
			return false
		end

		local currentGold = data.Currencies.Gold
		if type(currentGold) ~= "number" or not isValidNumber(currentGold) or currentGold < forgeCost.Gold then
			failMessage = string.format("Not enough Gold (requires %d).", forgeCost.Gold)
			return false
		end

		for matId, reqAmount in pairs(materialsCost) do
			local owned = data.Materials[matId]
			if type(owned) ~= "number" or not isValidNumber(owned) or owned < reqAmount then
				failMessage = string.format("Not enough %s (requires %d).", matId, reqAmount)
				return false
			end
		end

		data.Currencies.Gold = currentGold - forgeCost.Gold
		for matId, reqAmount in pairs(materialsCost) do
			data.Materials[matId] = (data.Materials[matId] or 0) - reqAmount
		end

		return true
	end, "Equipments")

	if not deducted then
		return { Success = false, Message = failMessage, Equipment = nil }
	end

	local chosenRarity = rollEquipmentRarity()
	local templatesBySlot = (GameConfig.Forge.EquipmentTemplates :: any) :: {
		[Types.EquipmentSlot]: { [Types.EquipmentRarity]: EquipmentTemplateEntry },
	}
	local slotTemplates = templatesBySlot[chosenSlot]
	local template = if slotTemplates then slotTemplates[chosenRarity] else nil
	if not template then
		refundForgeCost(reg, player)
		return { Success = false, Message = "Equipment template not found.", Equipment = nil }
	end

	local specialEffectId: string? = nil
	if chosenSlot == "Necklace" then
		local effects = GameConfig.Forge.NecklaceEffects
		if #effects > 0 then
			local chosenEffect = effects[rng:NextInteger(1, #effects)]
			specialEffectId = chosenEffect.Id
		end
	end

	local equipment: Types.EquipmentInstance = {
		GUID = HttpService:GenerateGUID(false),
		EquipId = template.EquipId,
		Slot = chosenSlot,
		Rarity = chosenRarity,
		EnhanceLevel = 0,
		BonusStatValue = template.BaseStat,
		SpecialEffectId = specialEffectId,
		IsLocked = false,
		EquippedByUnitGUID = nil,
	}

	local granted = reg.InventoryService.GrantEquipment(player, equipment)
	if not granted then
		refundForgeCost(reg, player)
		return { Success = false, Message = "Equipment inventory is full.", Equipment = nil }
	end

	return {
		Success = true,
		Message = string.format("Forged %s %s!", chosenRarity, template.Name),
		Equipment = equipment,
	}
end

local function executeEnhanceEquipment(reg: Types.ServiceRegistry, player: Player, payload: any): EnhanceResult
	if not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid enhance request payload.", Outcome = nil, NewLevel = nil }
	end

	local rawEquipGUID = payload.EquipGUID
	if not Remotes.Validators.IsNonEmptyString(rawEquipGUID, 128) then
		return { Success = false, Message = "Invalid equipment GUID.", Outcome = nil, NewLevel = nil }
	end
	local equipGUID = rawEquipGUID :: string

	local rawHammerId = payload.HammerId
	local hammerId: string? = nil
	local hammerBonus = 0
	local rankUpBonus = 0
	if rawHammerId ~= nil then
		if type(rawHammerId) ~= "string" or not VALID_ENHANCE_HAMMERS[rawHammerId] then
			return { Success = false, Message = "Invalid hammer ID.", Outcome = nil, NewLevel = nil }
		end
		local hammersMap = GameConfig.Forge.Hammers :: { [string]: HammerEntry }
		local hammerCfg = hammersMap[rawHammerId]
		if not hammerCfg then
			return { Success = false, Message = "Hammer configuration missing.", Outcome = nil, NewLevel = nil }
		end
		hammerId = rawHammerId
		hammerBonus = hammerCfg.SuccessBonus
		rankUpBonus = hammerCfg.RankUpBonus or (if rawHammerId == "MasterHammer" then 2 elseif rawHammerId == "IronHammer" then 1 else 0)
	end

	local rawUseProtection = payload.UseProtectionHammer
	if rawUseProtection ~= nil and not Remotes.Validators.IsBoolean(rawUseProtection) then
		return { Success = false, Message = "Invalid UseProtectionHammer flag.", Outcome = nil, NewLevel = nil }
	end
	local useProtection = (rawUseProtection == true)

	local maxEnhanceLevel = GameConfig.ServerLimits.MaxEnhanceLevel
	local failMessage = "Player profile is not loaded."
	local finalOutcome: Types.EnhanceOutcome = "Maintain"
	local finalNewLevel = 0
	local shouldDestroy = false
	local upgradedRarity = false
	local upgradedFrom: Types.EquipmentRarity? = nil
	local upgradedTo: Types.EquipmentRarity? = nil
	local itemDisplayName = "Equipment"
	local updatedEquipSnapshot: Types.EquipmentInstance? = nil

	local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local equip = data.Equipments[equipGUID]
		if not equip then
			failMessage = "Equipment not found."
			return false
		end

		local currentLevel = math.floor(equip.EnhanceLevel)
		if currentLevel < 0 or currentLevel >= maxEnhanceLevel then
			failMessage = string.format("Equipment is already at maximum level (+%d).", maxEnhanceLevel)
			return false
		end

		local enhanceCosts = GameConfig.Forge.EnhanceCosts :: { [number]: EnhanceCostEntry }
		local costInfo = enhanceCosts[currentLevel]
		if not costInfo then
			failMessage = "Enhance cost configuration missing."
			return false
		end

		local currentGold = data.Currencies.Gold
		if type(currentGold) ~= "number" or not isValidNumber(currentGold) or currentGold < costInfo.Gold then
			failMessage = string.format("Not enough Gold (requires %d).", costInfo.Gold)
			return false
		end

		local currentOre = data.Materials[costInfo.OreId]
		if type(currentOre) ~= "number" or not isValidNumber(currentOre) or currentOre < costInfo.OreCount then
			failMessage = string.format("Not enough %s (requires %d).", costInfo.OreId, costInfo.OreCount)
			return false
		end

		local ownedHammer = 0
		if hammerId ~= nil then
			local rawOwnedHammer = data.Materials[hammerId]
			if type(rawOwnedHammer) ~= "number" or not isValidNumber(rawOwnedHammer) or rawOwnedHammer < 1 then
				failMessage = string.format("Not enough %s (requires 1).", hammerId)
				return false
			end
			ownedHammer = rawOwnedHammer
		end

		local ownedProt = 0
		if useProtection then
			local rawOwnedProt = data.Materials["ProtectionHammer"]
			if type(rawOwnedProt) ~= "number" or not isValidNumber(rawOwnedProt) or rawOwnedProt < 1 then
				failMessage = "Not enough ProtectionHammer (requires 1)."
				return false
			end
			ownedProt = rawOwnedProt
		end

		-- Deduct Gold, Ore, Forge Hammer, and ProtectionHammer atomically
		data.Currencies.Gold = currentGold - costInfo.Gold
		data.Materials[costInfo.OreId] = currentOre - costInfo.OreCount
		if hammerId ~= nil then
			data.Materials[hammerId] = ownedHammer - 1
		end
		if useProtection then
			data.Materials["ProtectionHammer"] = ownedProt - 1
		end

		local odds = StatCalculator.GetEnhanceOddsWithCap(currentLevel, hammerBonus, rankUpBonus, useProtection)
		local outcome = rollEnhanceOutcome(odds)
		if useProtection and outcome == "Destroyed" then
			outcome = "Maintain"
		end

		finalOutcome = outcome
		local templatesBySlot = (GameConfig.Forge.EquipmentTemplates :: any) :: {
			[Types.EquipmentSlot]: { [Types.EquipmentRarity]: EquipmentTemplateEntry },
		}
		local slotTemplates = templatesBySlot[equip.Slot]
		local curTemplate = if slotTemplates then slotTemplates[equip.Rarity] else nil
		itemDisplayName = if curTemplate then curTemplate.Name else equip.Slot

		if outcome == "Destroyed" then
			shouldDestroy = true
			finalNewLevel = 0
			updatedEquipSnapshot = nil
		elseif outcome == "RankUp" then
			if equip.Rarity == "Rare" and slotTemplates and slotTemplates.Epic then
				upgradedRarity = true
				upgradedFrom = "Rare"
				upgradedTo = "Epic"
				equip.Rarity = "Epic"
				equip.EquipId = slotTemplates.Epic.EquipId
				equip.BonusStatValue = slotTemplates.Epic.BaseStat
				local newLevel = math.clamp(currentLevel + 1, 0, maxEnhanceLevel)
				equip.EnhanceLevel = newLevel
				finalNewLevel = newLevel
				itemDisplayName = slotTemplates.Epic.Name
			elseif equip.Rarity == "Epic" and slotTemplates and slotTemplates.Mythical then
				upgradedRarity = true
				upgradedFrom = "Epic"
				upgradedTo = "Mythical"
				equip.Rarity = "Mythical"
				equip.EquipId = slotTemplates.Mythical.EquipId
				equip.BonusStatValue = slotTemplates.Mythical.BaseStat
				local newLevel = math.clamp(currentLevel + 1, 0, maxEnhanceLevel)
				equip.EnhanceLevel = newLevel
				finalNewLevel = newLevel
				itemDisplayName = slotTemplates.Mythical.Name
			else
				-- Mythical receives Great Success (+2 EnhanceLevel, capped at +10)
				local newLevel = math.clamp(currentLevel + 2, 0, maxEnhanceLevel)
				equip.EnhanceLevel = newLevel
				finalNewLevel = newLevel
			end
			updatedEquipSnapshot = table.clone(equip)
		else
			local delta = 0
			if outcome == "Success" then
				delta = 1
			elseif outcome == "Maintain" then
				delta = 0
			elseif outcome == "MinusOne" then
				delta = -1
			end
			local newLevel = math.clamp(currentLevel + delta, 0, maxEnhanceLevel)
			equip.EnhanceLevel = newLevel
			finalNewLevel = newLevel
			updatedEquipSnapshot = table.clone(equip)
		end

		return true
	end, "Equipments")

	if not mutated then
		return { Success = false, Message = failMessage, Outcome = nil, NewLevel = nil }
	end

	if shouldDestroy then
		local destroyedOk = reg.InventoryService.DestroyEquipmentForce(player, equipGUID)
		if not destroyedOk then
			warn(string.format("[ForgeService] DestroyEquipmentForce returned false for %s (%s)", player.Name, equipGUID))
		end
	end

	reg.InventoryService.RefreshActiveSquadStats(player)

	local message: string
	if finalOutcome == "RankUp" then
		if upgradedRarity and upgradedFrom and upgradedTo then
			message = string.format("RANK UP! %s evolved to %s %s (+%d)!", upgradedFrom, upgradedTo, itemDisplayName, finalNewLevel)
		else
			message = string.format("GREAT SUCCESS! %s surged to +%d!", itemDisplayName, finalNewLevel)
		end
	elseif finalOutcome == "Success" then
		message = string.format("SUCCESS! %s is now +%d!", itemDisplayName, finalNewLevel)
	elseif finalOutcome == "Maintain" then
		if useProtection then
			message = string.format("PROTECTED! %s maintained at +%d.", itemDisplayName, finalNewLevel)
		else
			message = string.format("MAINTAINED! %s held at +%d.", itemDisplayName, finalNewLevel)
		end
	elseif finalOutcome == "MinusOne" then
		message = string.format("FAILED! %s dropped to +%d.", itemDisplayName, finalNewLevel)
	else
		message = string.format("SHATTERED! %s was destroyed!", itemDisplayName)
	end

	return {
		Success = true,
		Message = message,
		Outcome = finalOutcome,
		NewLevel = finalNewLevel,
		Equipment = updatedEquipSnapshot,
		UpgradedRarity = upgradedRarity,
		UpgradedFrom = upgradedFrom,
		UpgradedTo = upgradedTo,
	}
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

function ForgeService.ForgeEquipment(player: Player, targetSlot: any): ForgeResult
	local reg, lockErr = tryAcquirePlayerLock(player)
	if not reg then
		return { Success = false, Message = lockErr or "Forge unavailable.", Equipment = nil }
	end

	local ok, result = pcall(executeForgeEquipment, reg, player, targetSlot)
	inFlightPlayers[player] = nil

	if not ok then
		warn("[ForgeService] ForgeEquipment error:", result)
		return { Success = false, Message = "Internal forge error.", Equipment = nil }
	end
	return (result :: any) :: ForgeResult
end

function ForgeService.EnhanceEquipment(player: Player, payload: any): EnhanceResult
	local reg, lockErr = tryAcquirePlayerLock(player)
	if not reg then
		return { Success = false, Message = lockErr or "Enhance unavailable.", Outcome = nil, NewLevel = nil }
	end

	local ok, result = pcall(executeEnhanceEquipment, reg, player, payload)
	inFlightPlayers[player] = nil

	if not ok then
		warn("[ForgeService] EnhanceEquipment error:", result)
		return { Success = false, Message = "Internal enhance error.", Outcome = nil, NewLevel = nil }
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
	end)

	local forgeRemote = Remotes.GetFunction(Remotes.FunctionNames.ForgeEquipment)
	forgeRemote.OnServerInvoke = function(player: Player, targetSlot: any): ForgeResult
		return ForgeService.ForgeEquipment(player, targetSlot)
	end

	local enhanceRemote = Remotes.GetFunction(Remotes.FunctionNames.EnhanceEquipment)
	enhanceRemote.OnServerInvoke = function(player: Player, payload: any): EnhanceResult
		return ForgeService.EnhanceEquipment(player, payload)
	end
end

return ForgeService
