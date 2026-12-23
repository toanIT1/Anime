--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

export type FeedResult = {
	Success: boolean,
	Message: string,
	NewLevel: number?,
}

export type EvolveResult = {
	Success: boolean,
	Message: string,
	NewUnitId: string?,
}

export type TransferResult = {
	Success: boolean,
	Message: string,
	NewPotential: Types.RankTier?,
}

local MAX_UNIT_LEVEL = GameConfig.ServerLimits.MaxUnitLevel
local MAX_GUID_LENGTH = 128
local MAX_FODDER_BATCH = 1000

local EvolutionService = {}
local serviceRegistry: Types.ServiceRegistry? = nil
local isStarted = false

local function clearEquipmentOwner(equips: { [string]: Types.EquipmentInstance }, equipGUID: string?)
	if equipGUID then
		local equip = equips[equipGUID]
		if equip then
			equip.EquippedByUnitGUID = nil
		end
	end
end

-- Returns all gear worn by a sacrificed/fodder unit back to inventory cleanly.
local function unequipUnitGearToInventory(profile: Types.PlayerProfileData, unitGUID: string, unit: Types.UnitInstance)
	local equips = profile.Equipments
	if not equips then
		return
	end

	local gear = unit.EquippedGear
	if gear then
		clearEquipmentOwner(equips, gear.Weapon)
		clearEquipmentOwner(equips, gear.Armor)
		gear.Weapon = nil
		gear.Armor = nil
	end

	for _, equip in pairs(equips) do
		if equip.EquippedByUnitGUID == unitGUID or equip.EquippedByUnitGUID == unit.GUID then
			equip.EquippedByUnitGUID = nil
		end
	end
end

local function buildActiveSquadSet(profile: Types.PlayerProfileData): { [string]: boolean }
	local squadSet: { [string]: boolean } = {}
	if profile.ActiveSquad then
		for _, guid in ipairs(profile.ActiveSquad) do
			squadSet[guid] = true
		end
	end
	return squadSet
end

local function refreshSquadIfAvailable(services: Types.ServiceRegistry, player: Player)
	if services.InventoryService then
		services.InventoryService.RefreshActiveSquadStats(player)
	end
end

-- Feeds fodder units and/or EXP Essence into a target unit inside a single atomic mutation.
function EvolutionService.FeedUnitEXP(player: Player, payload: any): FeedResult
	local services = serviceRegistry
	if not services then
		return { Success = false, Message = "EvolutionService not initialized." }
	end
	if not player or not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid request payload." }
	end

	local targetGUIDRaw = payload.TargetGUID
	if not Remotes.Validators.IsNonEmptyString(targetGUIDRaw, MAX_GUID_LENGTH) then
		return { Success = false, Message = "Invalid TargetGUID." }
	end
	local targetGUID = targetGUIDRaw :: string

	local uniqueFodders: { string } = {}
	if payload.FodderGUIDs ~= nil then
		if not Remotes.Validators.IsStringArray(payload.FodderGUIDs, MAX_FODDER_BATCH) then
			return { Success = false, Message = "Invalid FodderGUIDs list." }
		end
		local seen: { [string]: boolean } = {}
		for _, rawGUID in ipairs(payload.FodderGUIDs :: { string }) do
			if not Remotes.Validators.IsNonEmptyString(rawGUID, MAX_GUID_LENGTH) then
				return { Success = false, Message = "Invalid fodder GUID." }
			end
			if rawGUID == targetGUID then
				return { Success = false, Message = "Cannot feed a unit to itself." }
			end
			if not seen[rawGUID] then
				seen[rawGUID] = true
				table.insert(uniqueFodders, rawGUID)
			end
		end
	end

	local essenceAmount = 0
	if payload.EssenceAmount ~= nil then
		if not Remotes.Validators.IsNumber(payload.EssenceAmount) then
			return { Success = false, Message = "Invalid EssenceAmount." }
		end
		local num = payload.EssenceAmount :: number
		if num < 0 or math.floor(num) ~= num then
			return { Success = false, Message = "EssenceAmount must be a non-negative integer." }
		end
		essenceAmount = num
	end

	if #uniqueFodders == 0 and essenceAmount <= 0 then
		return { Success = false, Message = "No fodder units or EXP Essence provided." }
	end

	local errMsg = "Profile unavailable or failed to update."
	local newLevel: number? = nil

	-- Pass nil syncCategory so ProfileDeltaSync updates Units, Equipments, and Currencies together.
	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		local targetUnit = profile.Units[targetGUID]
		if not targetUnit then
			errMsg = "Target unit not found."
			return false
		end
		if targetUnit.Level >= MAX_UNIT_LEVEL then
			errMsg = "Target unit is already at max level."
			return false
		end

		local squadSet = buildActiveSquadSet(profile)
		local validatedFodders: { { GUID: string, Unit: Types.UnitInstance } } = {}
		for _, fodderGUID in ipairs(uniqueFodders) do
			if fodderGUID == targetGUID then
				errMsg = "Cannot feed a unit to itself."
				return false
			end
			local fodder = profile.Units[fodderGUID]
			if not fodder then
				errMsg = "Fodder unit not found."
				return false
			end
			if fodder.IsLocked then
				errMsg = "Cannot feed a locked unit."
				return false
			end
			if squadSet[fodderGUID] then
				errMsg = "Cannot feed an active squad unit."
				return false
			end
			table.insert(validatedFodders, { GUID = fodderGUID, Unit = fodder })
		end

		if essenceAmount > 0 then
			local ownedEssence = profile.Currencies.ExpEssence or 0
			if ownedEssence < essenceAmount then
				errMsg = "Not enough EXP Essence."
				return false
			end
		end

		-- All validations passed; apply deletions, essence deduction, and EXP gain atomically.
		local gainedEXP = 0
		for _, entry in ipairs(validatedFodders) do
			gainedEXP += StatCalculator.GetFeedEXPValue(entry.Unit)
			unequipUnitGearToInventory(profile, entry.GUID, entry.Unit)
			profile.Units[entry.GUID] = nil
		end

		if essenceAmount > 0 then
			profile.Currencies.ExpEssence = (profile.Currencies.ExpEssence or 0) - essenceAmount
			gainedEXP += essenceAmount * GameConfig.Gacha.FeedEssenceValue
		end

		local level = math.clamp(math.floor(targetUnit.Level), 1, MAX_UNIT_LEVEL)
		local exp = math.max(0, targetUnit.EXP) + gainedEXP

		while level < MAX_UNIT_LEVEL do
			local requiredEXP = StatCalculator.GetRequiredEXP(level)
			if exp >= requiredEXP then
				exp -= requiredEXP
				level += 1
			else
				break
			end
		end

		if level >= MAX_UNIT_LEVEL then
			level = MAX_UNIT_LEVEL
			exp = 0
		end

		targetUnit.Level = level
		targetUnit.EXP = exp
		newLevel = level
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = errMsg }
	end

	refreshSquadIfAvailable(services, player)
	return {
		Success = true,
		Message = "Unit EXP fed successfully.",
		NewLevel = newLevel,
	}
end

-- Evolves an S-Potential Level 50 base unit while preserving ranks, lock state, and equipped gear.
function EvolutionService.EvolveUnit(player: Player, unitGUIDRaw: any): EvolveResult
	local services = serviceRegistry
	if not services then
		return { Success = false, Message = "EvolutionService not initialized." }
	end
	if not player or not Remotes.Validators.IsNonEmptyString(unitGUIDRaw, MAX_GUID_LENGTH) then
		return { Success = false, Message = "Invalid unitGUID." }
	end
	local unitGUID = unitGUIDRaw :: string

	local errMsg = "Profile unavailable or failed to evolve."
	local evolvedUnitId: string? = nil

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		local unit = profile.Units[unitGUID]
		if not unit then
			errMsg = "Unit not found."
			return false
		end
		if unit.Potential ~= "S" then
			errMsg = "Unit must have S Potential to evolve."
			return false
		end
		if unit.Level ~= MAX_UNIT_LEVEL then
			errMsg = "Unit must be Level 50 to evolve."
			return false
		end

		local def = GameConfig.Units[unit.UnitId]
		if not def then
			errMsg = "This unit cannot evolve."
			return false
		end
		local nextUnitId = def.EvolvesTo
		if not nextUnitId or not GameConfig.Units[nextUnitId] then
			errMsg = if unit.IsEvolved then "Unit is already at its final form." else "This unit cannot evolve."
			return false
		end

		local goldCost = def.EvolutionGoldCost or 0
		if (profile.Currencies.Gold or 0) < goldCost then
			errMsg = "Not enough Gold for evolution."
			return false
		end

		local matId = def.EvolutionMaterial
		local matCount = def.EvolutionMaterialCount or 0
		if matId and matCount > 0 then
			if (profile.Materials[matId] or 0) < matCount then
				errMsg = "Not enough evolution materials."
				return false
			end
		end

		profile.Currencies.Gold = (profile.Currencies.Gold or 0) - goldCost
		if matId and matCount > 0 then
			profile.Materials[matId] = (profile.Materials[matId] or 0) - matCount
		end

		unit.UnitId = nextUnitId
		unit.IsEvolved = true
		unit.Level = 1
		unit.EXP = 0

		if not profile.DiscoveredIndex then
			profile.DiscoveredIndex = {}
		end
		profile.DiscoveredIndex[nextUnitId] = true

		evolvedUnitId = nextUnitId
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = errMsg }
	end

	refreshSquadIfAvailable(services, player)
	return {
		Success = true,
		Message = "Unit evolved successfully.",
		NewUnitId = evolvedUnitId,
	}
end

-- Transfers Potential from an unlocked, non-squad source unit to a same-rarity target and deletes source atomically.
function EvolutionService.TransferPotential(player: Player, payload: any): TransferResult
	local services = serviceRegistry
	if not services then
		return { Success = false, Message = "EvolutionService not initialized." }
	end
	if not player or not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid request payload." }
	end

	local sourceRaw = payload.SourceGUID
	local targetRaw = payload.TargetGUID
	if not Remotes.Validators.IsNonEmptyString(sourceRaw, MAX_GUID_LENGTH)
		or not Remotes.Validators.IsNonEmptyString(targetRaw, MAX_GUID_LENGTH)
	then
		return { Success = false, Message = "Invalid SourceGUID or TargetGUID." }
	end

	local sourceGUID = sourceRaw :: string
	local targetGUID = targetRaw :: string
	if sourceGUID == targetGUID then
		return { Success = false, Message = "SourceGUID and TargetGUID must be different." }
	end

	local errMsg = "Profile unavailable or failed to transfer potential."
	local newPotential: Types.RankTier? = nil

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		local sourceUnit = profile.Units[sourceGUID]
		local targetUnit = profile.Units[targetGUID]
		if not sourceUnit or not targetUnit then
			errMsg = "Source or target unit not found."
			return false
		end

		local sourceDef = GameConfig.Units[sourceUnit.UnitId]
		local targetDef = GameConfig.Units[targetUnit.UnitId]
		if not sourceDef or not targetDef then
			errMsg = "Invalid unit definition."
			return false
		end
		if sourceDef.Rarity ~= targetDef.Rarity then
			errMsg = "Source and target units must have the same rarity."
			return false
		end

		if sourceUnit.IsLocked then
			errMsg = "Cannot sacrifice a locked source unit."
			return false
		end

		local squadSet = buildActiveSquadSet(profile)
		if squadSet[sourceGUID] then
			errMsg = "Source unit cannot be in your active squad."
			return false
		end

		local costInfo = GameConfig.Gacha.PotentialTransferCosts[sourceDef.Rarity]
		if not costInfo then
			errMsg = "Potential transfer cost not configured for rarity."
			return false
		end

		if (profile.Currencies.Gold or 0) < costInfo.Gold then
			errMsg = "Not enough Gold for potential transfer."
			return false
		end
		if costInfo.MaterialCount > 0 then
			if (profile.Materials[costInfo.MaterialId] or 0) < costInfo.MaterialCount then
				errMsg = "Not enough materials for potential transfer."
				return false
			end
		end

		-- Unequip source gear, deduct costs, copy potential, and delete source in one atomic step.
		unequipUnitGearToInventory(profile, sourceGUID, sourceUnit)
		profile.Currencies.Gold = (profile.Currencies.Gold or 0) - costInfo.Gold
		if costInfo.MaterialCount > 0 then
			profile.Materials[costInfo.MaterialId] = (profile.Materials[costInfo.MaterialId] or 0) - costInfo.MaterialCount
		end

		local transferred = sourceUnit.Potential
		targetUnit.Potential = transferred
		profile.Units[sourceGUID] = nil
		newPotential = transferred
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = errMsg }
	end

	refreshSquadIfAvailable(services, player)
	return {
		Success = true,
		Message = "Potential transferred successfully.",
		NewPotential = newPotential,
	}
end

function EvolutionService.RerollUnitPotential(player: Player, unitGUID: any): TransferResult
	local services = serviceRegistry
	if not services then
		return { Success = false, Message = "EvolutionService not initialized." }
	end
	if not Remotes.Validators.IsNonEmptyString(unitGUID, MAX_GUID_LENGTH) then
		return { Success = false, Message = "Invalid UnitGUID." }
	end
	local guid = unitGUID :: string
	local errMsg = "Failed to reroll Potential."
	local rolled: Types.RankTier? = nil

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		local unit = profile.Units[guid]
		if not unit then
			errMsg = "Unit not found."
			return false
		end
		local stones = profile.Materials["PotentialStone"] or 0
		if stones < 1 then
			errMsg = "Requires 1 PotentialStone (buy in TowerCoin Shop or find in Treasure Chests)."
			return false
		end
		profile.Materials["PotentialStone"] = stones - 1

		-- Roll weighted Potential D..S
		local totalW = 0
		for _, w in ipairs(GameConfig.Gacha.PotentialWeights) do
			totalW += w.Weight
		end
		local r = math.random() * totalW
		local acc = 0
		local chosen: Types.RankTier = "C"
		for _, w in ipairs(GameConfig.Gacha.PotentialWeights) do
			acc += w.Weight
			if r <= acc then
				chosen = w.Rank
				break
			end
		end
		unit.Potential = chosen
		rolled = chosen
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = errMsg }
	end
	refreshSquadIfAvailable(services, player)
	return { Success = true, Message = string.format("Potential rerolled to Rank %s!", tostring(rolled)), NewPotential = rolled }
end

function EvolutionService.Init(services: Types.ServiceRegistry)
	serviceRegistry = services
end

function EvolutionService.Start()
	if isStarted then
		return
	end
	isStarted = true

	Remotes.GetFunction(Remotes.FunctionNames.FeedUnitEXP).OnServerInvoke = function(player: Player, payload: any)
		return EvolutionService.FeedUnitEXP(player, payload)
	end

	Remotes.GetFunction(Remotes.FunctionNames.EvolveUnit).OnServerInvoke = function(player: Player, unitGUID: any)
		return EvolutionService.EvolveUnit(player, unitGUID)
	end

	Remotes.GetFunction(Remotes.FunctionNames.TransferPotential).OnServerInvoke = function(player: Player, payload: any)
		return EvolutionService.TransferPotential(player, payload)
	end

	Remotes.GetFunction(Remotes.FunctionNames.RerollUnitPotential).OnServerInvoke = function(player: Player, unitGUID: any)
		return EvolutionService.RerollUnitPotential(player, unitGUID)
	end
end

return EvolutionService
