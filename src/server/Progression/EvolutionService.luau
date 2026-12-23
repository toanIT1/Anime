--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type SoulTowerResult = {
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

local MAX_GUID_LENGTH = 128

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

local function unequipUnitGearToInventory(profile: Types.PlayerProfileData, unitGUID: string, unit: Types.UnitInstance)
	local equips = profile.Equipments
	if not equips then
		return
	end

	local gear = unit.EquippedGear
	if gear then
		clearEquipmentOwner(equips, gear.Weapon)
		clearEquipmentOwner(equips, gear.Necklace)
		gear.Weapon = nil
		gear.Necklace = nil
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

-- Soul Tower: Global shared level-up across ALL owned Units using TowerCoin (+ Boss Materials at milestones)
function EvolutionService.UpgradeSoulTower(player: Player, requestedCount: any?): SoulTowerResult
	local services = serviceRegistry
	if not services then
		return { Success = false, Message = "EvolutionService not initialized." }
	end
	if not Remotes.CheckRateLimit(player, "UpgradeSoulTower", 10, 1) then
		return { Success = false, Message = "Upgrading too fast." }
	end

	local steps = 1
	if type(requestedCount) == "number" and requestedCount == requestedCount then
		steps = math.clamp(math.floor(requestedCount), 1, 10)
	end

	local errMsg = "Failed to upgrade Soul Tower."
	local newLevel = 1
	local upgradedCount = 0

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		local currentLevel = math.max(1, math.floor(profile.SoulTowerLevel or 1))
		if currentLevel >= GameConfig.ServerLimits.MaxSoulTowerLevel then
			errMsg = string.format("Soul Tower is already at maximum Level %d.", GameConfig.ServerLimits.MaxSoulTowerLevel)
			return false
		end

		for _ = 1, steps do
			if currentLevel >= GameConfig.ServerLimits.MaxSoulTowerLevel then
				break
			end
			local coinCost, matId, matCount = GameConfig.SoulTower.GetUpgradeCost(currentLevel)
			if (profile.Currencies.TowerCoin or 0) < coinCost then
				if upgradedCount == 0 then
					errMsg = string.format("Not enough TowerCoin (need %d).", coinCost)
					return false
				end
				break
			end
			if matId and matCount > 0 then
				if (profile.Materials[matId] or 0) < matCount then
					if upgradedCount == 0 then
						errMsg = string.format("Milestone requires %dx %s.", matCount, matId)
						return false
					end
					break
				end
			end

			profile.Currencies.TowerCoin -= coinCost
			if matId and matCount > 0 then
				profile.Materials[matId] = (profile.Materials[matId] or 0) - matCount
			end
			currentLevel += 1
			upgradedCount += 1
		end

		if upgradedCount <= 0 then
			return false
		end
		profile.SoulTowerLevel = currentLevel
		newLevel = currentLevel
		return true
	end, "SoulTower")

	if not ok then
		return { Success = false, Message = errMsg }
	end

	refreshSquadIfAvailable(services, player)
	return {
		Success = true,
		Message = string.format("Soul Tower reached Level %d (+%d)! All Units empowered.", newLevel, upgradedCount),
		NewLevel = newLevel,
	}
end

-- Evolves an S-Potential unit once SoulTowerLevel meets the evolution threshold (Lv 30 for Evo1, Lv 45 for Evo2)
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

		local reqSoulLevel = if unit.IsEvolved then 45 else 30
		if (profile.SoulTowerLevel or 1) < reqSoulLevel then
			errMsg = string.format("Requires Soul Tower Level %d to evolve.", reqSoulLevel)
			return false
		end

		local coinCost = def.EvolutionCoinCost or 0
		if (profile.Currencies.TowerCoin or 0) < coinCost then
			errMsg = string.format("Not enough TowerCoin (need %d).", coinCost)
			return false
		end

		local matId = def.EvolutionMaterial
		local matCount = def.EvolutionMaterialCount or 0
		if matId and matCount > 0 then
			if (profile.Materials[matId] or 0) < matCount then
				errMsg = string.format("Not enough %s (need %d).", matId, matCount)
				return false
			end
		end

		profile.Currencies.TowerCoin -= coinCost
		if matId and matCount > 0 then
			profile.Materials[matId] = (profile.Materials[matId] or 0) - matCount
		end

		unit.UnitId = nextUnitId
		unit.IsEvolved = true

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
		Message = "Unit evolved successfully!",
		NewUnitId = evolvedUnitId,
	}
end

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
		if services.InventoryService.IsUnitAssignedToMine(profile, sourceGUID) then
			errMsg = "Source unit cannot be assigned to the Mine."
			return false
		end

		local costInfo = GameConfig.Gacha.PotentialTransferCosts[sourceDef.Rarity]
		if not costInfo then
			errMsg = "Potential transfer cost not configured for rarity."
			return false
		end

		if (profile.Currencies.TowerCoin or 0) < costInfo.TowerCoin then
			errMsg = string.format("Not enough TowerCoin (need %d).", costInfo.TowerCoin)
			return false
		end
		if costInfo.MaterialCount > 0 then
			if (profile.Materials[costInfo.MaterialId] or 0) < costInfo.MaterialCount then
				errMsg = string.format("Not enough %s (need %d).", costInfo.MaterialId, costInfo.MaterialCount)
				return false
			end
		end

		unequipUnitGearToInventory(profile, sourceGUID, sourceUnit)
		profile.Currencies.TowerCoin -= costInfo.TowerCoin
		if costInfo.MaterialCount > 0 then
			profile.Materials[costInfo.MaterialId] = (profile.Materials[costInfo.MaterialId] or 0) - costInfo.MaterialCount
		end

		local transferred = sourceUnit.Potential
		targetUnit.Potential = transferred
		profile.Units[sourceGUID] = nil
		if profile.TowerFormation then
			profile.TowerFormation[sourceGUID] = nil
		end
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

function EvolutionService.Init(services: Types.ServiceRegistry)
	serviceRegistry = services
end

function EvolutionService.Start()
	if isStarted then
		return
	end
	isStarted = true

	Remotes.GetFunction(Remotes.FunctionNames.UpgradeSoulTower).OnServerInvoke = function(player: Player)
		return EvolutionService.UpgradeSoulTower(player)
	end

	Remotes.GetFunction(Remotes.FunctionNames.EvolveUnit).OnServerInvoke = function(player: Player, unitGUID: any)
		return EvolutionService.EvolveUnit(player, unitGUID)
	end

	Remotes.GetFunction(Remotes.FunctionNames.TransferPotential).OnServerInvoke = function(player: Player, payload: any)
		return EvolutionService.TransferPotential(player, payload)
	end
end

return EvolutionService
