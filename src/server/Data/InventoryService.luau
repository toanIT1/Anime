--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

export type InventoryActionPayload = {
	Action: string,
	UnitGUID: string?,
	EquipGUID: string?,
	GUIDs: { string }?,
	Slot: Types.EquipmentSlot?,
	PresetIndex: number?,
	PresetName: string?,
}

export type InventoryActionResult = {
	Success: boolean,
	Message: string,
}

local InventoryService = {}

local services: Types.ServiceRegistry? = nil
local isStarted = false

local ACTION_RATE_MAX_CALLS = 20
local ACTION_RATE_WINDOW_SEC = 1.0
local MAX_BATCH_DELETE_COUNT = 300
local MAX_PRESET_NAME_LENGTH = 24

local function countDictionary<V>(tbl: { [string]: V }?): number
	if not tbl then
		return 0
	end
	local count = 0
	for _ in pairs(tbl) do
		count += 1
	end
	return count
end

local function isValidNonNegativeCount(count: any): boolean
	return type(count) == "number" and count == count and count >= 0 and count < math.huge
end

local function getUnitCharacterKey(unitId: string): string?
	local def = GameConfig.Units[unitId]
	if def then
		return def.CharacterKey
	end
	return nil
end

local function getMaxUnitCapacityFromProfile(profile: Types.PlayerProfileData): number
	local ach = StatCalculator.GetAchievementBonuses(profile)
	return GameConfig.ServerLimits.DefaultUnitBagCapacity + ach.ExtraUnitBagSlots
end

local TowerConfig = require(ReplicatedStorage.Shared.TowerConfig)

local function getMaxSquadSlotsFromProfile(profile: Types.PlayerProfileData): number
	local cleared = if profile.TowerProgress then (profile.TowerProgress.HighestClearedFloor or 0) else 0
	local slots = GameConfig.ServerLimits.DefaultSquadSlots
	for _, tier in ipairs(TowerConfig.Rules.SquadSlotsByClearedFloor) do
		if cleared >= tier.MinClearedFloor then
			slots = math.max(slots, tier.Slots)
		end
	end
	return math.clamp(slots, TowerConfig.Rules.SoloMinSlots, TowerConfig.Rules.SoloMaxSlots)
end

local function isUnitInActiveSquad(profile: Types.PlayerProfileData, unitGUID: string): boolean
	if not profile.ActiveSquad then
		return false
	end
	for _, guid in ipairs(profile.ActiveSquad) do
		if guid == unitGUID then
			return true
		end
	end
	return false
end

local function parseSlot(rawSlot: any): Types.EquipmentSlot?
	if rawSlot == "Weapon" or rawSlot == "Armor" then
		return rawSlot :: Types.EquipmentSlot
	end
	return nil
end

local function getUnitGearInSlot(gear: Types.EquippedGearMap, slot: Types.EquipmentSlot): string?
	if slot == "Weapon" then
		return gear.Weapon
	elseif slot == "Armor" then
		return gear.Armor
	end
	return nil
end

local function setUnitGearInSlot(gear: Types.EquippedGearMap, slot: Types.EquipmentSlot, equipGUID: string?)
	if slot == "Weapon" then
		gear.Weapon = equipGUID
	elseif slot == "Armor" then
		gear.Armor = equipGUID
	end
end

local function unequipAllGearFromUnit(profile: Types.PlayerProfileData, unit: Types.UnitInstance): ()
	if not unit.EquippedGear then
		unit.EquippedGear = {} :: Types.EquippedGearMap
		return
	end

	for _, slot in ipairs(GameConfig.Forge.Slots) do
		local equipGUID = getUnitGearInSlot(unit.EquippedGear, slot)
		if equipGUID then
			setUnitGearInSlot(unit.EquippedGear, slot, nil)
			if profile.Equipments and profile.Equipments[equipGUID] then
				profile.Equipments[equipGUID].EquippedByUnitGUID = nil
			end
		end
	end
end

local function detachEquipFromAllUnits(profile: Types.PlayerProfileData, equipGUID: string): (boolean, boolean)
	local detached = false
	local touchedActiveSquad = false

	if profile.Units then
		for unitGUID, unit in pairs(profile.Units) do
			if unit.EquippedGear then
				for _, slot in ipairs(GameConfig.Forge.Slots) do
					if getUnitGearInSlot(unit.EquippedGear, slot) == equipGUID then
						setUnitGearInSlot(unit.EquippedGear, slot, nil)
						detached = true
						if isUnitInActiveSquad(profile, unitGUID) then
							touchedActiveSquad = true
						end
					end
				end
			end
		end
	end

	if profile.Equipments and profile.Equipments[equipGUID] then
		if profile.Equipments[equipGUID].EquippedByUnitGUID ~= nil then
			profile.Equipments[equipGUID].EquippedByUnitGUID = nil
			detached = true
		end
	end

	return detached, touchedActiveSquad
end

local function isEquipCurrentlyWorn(profile: Types.PlayerProfileData, equipGUID: string): boolean
	local equip = if profile.Equipments then profile.Equipments[equipGUID] else nil
	if equip and equip.EquippedByUnitGUID ~= nil then
		if profile.Units and profile.Units[equip.EquippedByUnitGUID] ~= nil then
			return true
		end
	end

	if profile.Units then
		for _, unit in pairs(profile.Units) do
			if unit.EquippedGear then
				for _, slot in ipairs(GameConfig.Forge.Slots) do
					if getUnitGearInSlot(unit.EquippedGear, slot) == equipGUID then
						return true
					end
				end
			end
		end
	end

	return false
end

local function getSalvageReturn(rarity: Types.EquipmentRarity): { Gold: number, MaterialId: string, MaterialCount: number }?
	if rarity == "Rare" then
		return GameConfig.Forge.SalvageReturns.Rare
	elseif rarity == "Epic" then
		return GameConfig.Forge.SalvageReturns.Epic
	elseif rarity == "Mythical" then
		return GameConfig.Forge.SalvageReturns.Mythical
	end
	return nil
end

local function filterValidSquadGUIDs(
	profile: Types.PlayerProfileData,
	sourceGUIDs: { string },
	maxSlots: number
): { string }
	local filtered: { string } = {}
	local seenGUIDs: { [string]: boolean } = {}
	local seenCharKeys: { [string]: boolean } = {}

	for _, guid in ipairs(sourceGUIDs) do
		if #filtered >= maxSlots then
			break
		end
		if type(guid) == "string" and guid ~= "" and not seenGUIDs[guid] then
			local unit = if profile.Units then profile.Units[guid] else nil
			if unit then
				local charKey = getUnitCharacterKey(unit.UnitId)
				if charKey and not seenCharKeys[charKey] then
					seenGUIDs[guid] = true
					seenCharKeys[charKey] = true
					table.insert(filtered, guid)
				end
			end
		end
	end

	return filtered
end

local function sanitizePresetName(rawName: any, presetIndex: number, existingName: string?): string
	if type(rawName) == "string" then
		local trimmed = string.match(rawName, "^%s*(.-)%s*$") or ""
		local cleaned = string.gsub(trimmed, "[%c]", "")
		local bounded = string.sub(cleaned, 1, MAX_PRESET_NAME_LENGTH)
		if #bounded > 0 then
			return bounded
		end
	end
	if existingName and #existingName > 0 then
		return existingName
	end
	return string.format("Squad %d", presetIndex)
end

local function extractUniqueGUIDs(rawGUIDs: any, fallbackGUID: any): ({ string }?, string?)
	local list: { string } = {}
	local seen: { [string]: boolean } = {}

	if rawGUIDs ~= nil then
		if not Remotes.Validators.IsStringArray(rawGUIDs, MAX_BATCH_DELETE_COUNT) then
			return nil, "Invalid GUID list."
		end
		for _, guid in ipairs(rawGUIDs :: { string }) do
			if guid == "" then
				return nil, "GUID list contains an empty entry."
			end
			if not seen[guid] then
				seen[guid] = true
				table.insert(list, guid)
			end
		end
	elseif Remotes.Validators.IsNonEmptyString(fallbackGUID, 64) then
		table.insert(list, fallbackGUID :: string)
	else
		return nil, "Missing GUID list."
	end

	if #list == 0 then
		return nil, "GUID list is empty."
	end

	return list, nil
end

function InventoryService.Init(registry: Types.ServiceRegistry)
	services = registry
end

function InventoryService.GetMaxUnitCapacity(player: Player): number
	local svc = services
	if not svc or not player or not player:IsA("Player") then
		return GameConfig.ServerLimits.DefaultUnitBagCapacity
	end
	local profile = svc.ProfileManager.GetProfileData(player)
	if not profile then
		return GameConfig.ServerLimits.DefaultUnitBagCapacity
	end
	return getMaxUnitCapacityFromProfile(profile)
end

function InventoryService.GetMaxEquipCapacity(_player: Player): number
	return GameConfig.ServerLimits.DefaultEquipBagCapacity
end

function InventoryService.GetMaxSquadSlots(player: Player): number
	local svc = services
	if not svc or not player or not player:IsA("Player") then
		return GameConfig.ServerLimits.DefaultSquadSlots
	end
	local profile = svc.ProfileManager.GetProfileData(player)
	if not profile then
		return GameConfig.ServerLimits.DefaultSquadSlots
	end
	return getMaxSquadSlotsFromProfile(profile)
end

function InventoryService.CanAddUnits(player: Player, count: number): boolean
	local svc = services
	if not svc or not player or not player:IsA("Player") or not isValidNonNegativeCount(count) then
		return false
	end
	local profile = svc.ProfileManager.GetProfileData(player)
	if not profile then
		return false
	end
	local needed = math.ceil(count)
	if needed == 0 then
		return true
	end
	local currentCount = countDictionary(profile.Units)
	local maxCapacity = getMaxUnitCapacityFromProfile(profile)
	return (currentCount + needed) <= maxCapacity
end

function InventoryService.CanAddEquipments(player: Player, count: number): boolean
	local svc = services
	if not svc or not player or not player:IsA("Player") or not isValidNonNegativeCount(count) then
		return false
	end
	local profile = svc.ProfileManager.GetProfileData(player)
	if not profile then
		return false
	end
	local needed = math.ceil(count)
	if needed == 0 then
		return true
	end
	local currentCount = countDictionary(profile.Equipments)
	return (currentCount + needed) <= GameConfig.ServerLimits.DefaultEquipBagCapacity
end

function InventoryService.GrantUnit(player: Player, unit: Types.UnitInstance): boolean
	local svc = services
	if not svc or not player or not player:IsA("Player") or type(unit) ~= "table" then
		return false
	end
	if not Remotes.Validators.IsNonEmptyString(unit.GUID, 64) then
		return false
	end
	if not Remotes.Validators.IsNonEmptyString(unit.UnitId, 64) or not GameConfig.Units[unit.UnitId] then
		return false
	end

	return svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Units then
			data.Units = {}
		end
		if not data.DiscoveredIndex then
			data.DiscoveredIndex = {}
		end
		if data.Units[unit.GUID] ~= nil then
			return false
		end
		if countDictionary(data.Units) + 1 > getMaxUnitCapacityFromProfile(data) then
			return false
		end

		if not unit.EquippedGear then
			unit.EquippedGear = {} :: Types.EquippedGearMap
		end
		data.Units[unit.GUID] = unit
		data.DiscoveredIndex[unit.UnitId] = true
		return true
	end, "Units")
end

function InventoryService.RemoveUnitUnlocked(player: Player, unitGUID: string): boolean
	local svc = services
	if not svc or not player or not player:IsA("Player") or not Remotes.Validators.IsNonEmptyString(unitGUID, 64) then
		return false
	end

	return svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local unit = if data.Units then data.Units[unitGUID] else nil
		if not unit then
			return false
		end
		if unit.IsLocked == true then
			return false
		end
		if isUnitInActiveSquad(data, unitGUID) then
			return false
		end

		unequipAllGearFromUnit(data, unit)
		data.Units[unitGUID] = nil
		return true
	end, "Inventory")
end

function InventoryService.GrantEquipment(player: Player, equip: Types.EquipmentInstance): boolean
	local svc = services
	if not svc or not player or not player:IsA("Player") or type(equip) ~= "table" then
		return false
	end
	if not Remotes.Validators.IsNonEmptyString(equip.GUID, 64) then
		return false
	end
	if not Remotes.Validators.IsNonEmptyString(equip.EquipId, 64) then
		return false
	end
	if not parseSlot(equip.Slot) then
		return false
	end

	return svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Equipments then
			data.Equipments = {}
		end
		if data.Equipments[equip.GUID] ~= nil then
			return false
		end
		if countDictionary(data.Equipments) + 1 > GameConfig.ServerLimits.DefaultEquipBagCapacity then
			return false
		end

		if equip.EquippedByUnitGUID ~= nil and (not data.Units or data.Units[equip.EquippedByUnitGUID] == nil) then
			equip.EquippedByUnitGUID = nil
		end
		data.Equipments[equip.GUID] = equip
		return true
	end, "Equipments")
end

function InventoryService.DestroyEquipmentForce(player: Player, equipGUID: string): boolean
	local svc = services
	if not svc or not player or not player:IsA("Player") or not Remotes.Validators.IsNonEmptyString(equipGUID, 64) then
		return false
	end

	local touchedActiveSquad = false
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Equipments or not data.Equipments[equipGUID] then
			return false
		end
		local _, hitSquad = detachEquipFromAllUnits(data, equipGUID)
		touchedActiveSquad = hitSquad
		data.Equipments[equipGUID] = nil
		return true
	end, "Inventory")

	if ok and touchedActiveSquad then
		InventoryService.RefreshActiveSquadStats(player)
	end
	return ok
end

function InventoryService.RefreshActiveSquadStats(player: Player)
	local svc = services
	if not svc or not player or not player:IsA("Player") then
		return
	end
	if svc.ProfileManager and svc.ProfileManager.GetProfileData(player) == nil then
		return
	end
	if svc.CombatService and svc.CombatService.RebuildSquadRuntime then
		svc.CombatService.RebuildSquadRuntime(player)
	end
end

local function handleEquipUnit(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsNonEmptyString(payload.UnitGUID, 64) then
		return { Success = false, Message = "Invalid or missing UnitGUID." }
	end
	local unitGUID = payload.UnitGUID :: string
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local unit = if data.Units then data.Units[unitGUID] else nil
		if not unit then
			failMessage = "Unit not found in inventory."
			return false
		end
		if unit.AssignedMineZone ~= nil then
			failMessage = "Recall this unit from the Mine before adding it to your Squad."
			return false
		end
		local charKey = getUnitCharacterKey(unit.UnitId)
		if not charKey then
			failMessage = "Invalid unit data."
			return false
		end
		if not data.ActiveSquad then
			data.ActiveSquad = {}
		end
		if isUnitInActiveSquad(data, unitGUID) then
			failMessage = "This unit is already in your Active Squad."
			return false
		end
		local maxSlots = getMaxSquadSlotsFromProfile(data)
		if #data.ActiveSquad >= maxSlots then
			failMessage = string.format("Squad is full (%d/%d slots).", #data.ActiveSquad, maxSlots)
			return false
		end
		for _, activeGUID in ipairs(data.ActiveSquad) do
			local activeUnit = data.Units[activeGUID]
			if activeUnit then
				local activeKey = getUnitCharacterKey(activeUnit.UnitId)
				if activeKey == charKey then
					failMessage = "Cannot equip two copies of the same character (including Evolved forms)."
					return false
				end
			end
		end

		table.insert(data.ActiveSquad, unitGUID)
		return true
	end, "Squad")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to equip unit." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Unit added to Active Squad." }
end

local function handleUnequipUnit(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsNonEmptyString(payload.UnitGUID, 64) then
		return { Success = false, Message = "Invalid or missing UnitGUID." }
	end
	local unitGUID = payload.UnitGUID :: string
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.ActiveSquad then
			failMessage = "Active Squad is currently empty."
			return false
		end
		for idx, activeGUID in ipairs(data.ActiveSquad) do
			if activeGUID == unitGUID then
				table.remove(data.ActiveSquad, idx)
				return true
			end
		end
		failMessage = "This unit is not in your Active Squad."
		return false
	end, "Squad")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to remove unit from Active Squad." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Unit removed from Active Squad." }
end

local function handleUnequipAllUnits(player: Player, svc: Types.ServiceRegistry): InventoryActionResult
	local wasAlreadyEmpty = false
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.ActiveSquad or #data.ActiveSquad == 0 then
			data.ActiveSquad = {}
			wasAlreadyEmpty = true
			return false
		end
		data.ActiveSquad = {}
		return true
	end, "Squad")

	if wasAlreadyEmpty then
		return { Success = true, Message = "Active Squad is already empty." }
	end
	if not ok then
		return { Success = false, Message = "Failed to unequip squad." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Unequipped all units." }
end

local function handleEquipBestUnits(player: Player, svc: Types.ServiceRegistry): InventoryActionResult
	local failMessage: string? = nil
	local equippedCount = 0

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Units or next(data.Units) == nil then
			failMessage = "No units found in inventory."
			return false
		end

		local maxSlots = getMaxSquadSlotsFromProfile(data)
		type Candidate = { GUID: string, CharKey: string, Power: number }
		local candidates: { Candidate } = {}
		for guid, unit in pairs(data.Units) do
			local charKey = getUnitCharacterKey(unit.UnitId)
			if charKey then
				local stats = StatCalculator.CalculateUnitFinalStats(unit, data, 0)
				local critFactor = 1 + stats.CritRate * (stats.CritDamage - 1)
				local power = (stats.Damage * critFactor * 4.0) + (stats.MaxHP * 0.45) + (stats.Speed * 8.0)
				table.insert(candidates, {
					GUID = guid,
					CharKey = charKey,
					Power = power,
				})
			end
		end

		if #candidates == 0 then
			failMessage = "No valid units available to equip."
			return false
		end

		table.sort(candidates, function(a, b)
			if math.abs(a.Power - b.Power) > 0.01 then
				return a.Power > b.Power
			end
			return a.GUID < b.GUID
		end)

		local bestGUIDs: { string } = {}
		local usedCharKeys: { [string]: boolean } = {}
		for _, cand in ipairs(candidates) do
			if #bestGUIDs >= maxSlots then
				break
			end
			if not usedCharKeys[cand.CharKey] then
				usedCharKeys[cand.CharKey] = true
				table.insert(bestGUIDs, cand.GUID)
			end
		end

		equippedCount = #bestGUIDs
		data.ActiveSquad = bestGUIDs
		return true
	end, "Squad")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to equip best squad." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = string.format("Equipped best squad (%d units)!", equippedCount) }
end

local function handleToggleLock(
	player: Player,
	svc: Types.ServiceRegistry,
	isUnit: boolean,
	rawGUID: any
): InventoryActionResult
	if not Remotes.Validators.IsNonEmptyString(rawGUID, 64) then
		return { Success = false, Message = "Invalid GUID." }
	end
	local guid = rawGUID :: string
	local newLockState = false
	local targetDisplayName = ""
	local failMessage: string? = nil
	local syncCategory = if isUnit then "Units" else "Equipments"

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if isUnit then
			local unit = if data.Units then data.Units[guid] else nil
			if not unit then
				failMessage = "Unit not found."
				return false
			end
			unit.IsLocked = not unit.IsLocked
			newLockState = unit.IsLocked
			local unitDef = GameConfig.Units[unit.UnitId]
			targetDisplayName = if unitDef then unitDef.Name else unit.UnitId
			return true
		end

		local equip = if data.Equipments then data.Equipments[guid] else nil
		if not equip then
			failMessage = "Equipment not found."
			return false
		end
		equip.IsLocked = not equip.IsLocked
		newLockState = equip.IsLocked
		return true
	end, syncCategory)

	if not ok then
		return { Success = false, Message = failMessage or "Failed to update lock state." }
	end

	if isUnit then
		return {
			Success = true,
			Message = if newLockState then ("Locked " .. targetDisplayName) else ("Unlocked " .. targetDisplayName),
		}
	end
	return { Success = true, Message = if newLockState then "Equipment locked." else "Equipment unlocked." }
end

local UNIT_SELL_BASE_GOLD: { [Types.Rarity]: number } = {
	Common = 60,
	Uncommon = 120,
	Rare = 300,
	Epic = 900,
	Legendary = 3500,
	Mythical = 15000,
	Secret = 50000,
	Craft = 75000,
}

local WORLD_SELL_MULT: { [string]: number } = {
	DragonBall = 1,
	OnePiece = 8,
	JujutsuKaisen = 45,
}

local function computeUnitSellGold(unit: Types.UnitInstance): number
	local def = GameConfig.Units[unit.UnitId]
	local rarity: Types.Rarity = if def then def.Rarity else "Common"
	local worldId: string = if def then def.WorldId else "DragonBall"
	local baseGold = UNIT_SELL_BASE_GOLD[rarity] or 60
	local worldMult = WORLD_SELL_MULT[worldId] or 1
	local level = math.max(1, unit.Level or 1)
	local levelMult = 1 + 0.08 * (level - 1)
	return math.max(10, math.floor(baseGold * worldMult * levelMult + 0.5))
end

local function handleDeleteUnits(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	local guids, errMsg = extractUniqueGUIDs(payload.GUIDs, payload.UnitGUID)
	if not guids then
		return { Success = false, Message = errMsg or "Invalid unit list." }
	end

	local failMessage: string? = nil
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Units then
			failMessage = "Unit inventory is empty."
			return false
		end

		for _, unitGUID in ipairs(guids) do
			local unit = data.Units[unitGUID]
			if not unit then
				failMessage = "One or more selected units do not exist."
				return false
			end
			if unit.IsLocked == true then
				failMessage = "Cannot delete: one or more selected units are locked."
				return false
			end
			if isUnitInActiveSquad(data, unitGUID) then
				failMessage = "Cannot delete a unit currently in your Active Squad."
				return false
			end
		end

		for _, unitGUID in ipairs(guids) do
			local unit = data.Units[unitGUID]
			if unit then
				unequipAllGearFromUnit(data, unit)
				data.Units[unitGUID] = nil
			end
		end
		return true
	end, "Inventory")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to delete units." }
	end

	return { Success = true, Message = string.format("Deleted %d unit(s) from inventory.", #guids) }
end

local function handleSellUnits(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	local guids, errMsg = extractUniqueGUIDs(payload.GUIDs, payload.UnitGUID)
	if not guids then
		return { Success = false, Message = errMsg or "Invalid unit list." }
	end

	local totalGold = 0
	local failMessage: string? = nil
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Units then
			failMessage = "Unit inventory is empty."
			return false
		end

		local pendingGold = 0
		for _, unitGUID in ipairs(guids) do
			local unit = data.Units[unitGUID]
			if not unit then
				failMessage = "One or more selected units do not exist."
				return false
			end
			if unit.IsLocked == true then
				failMessage = "Cannot sell: one or more selected units are locked."
				return false
			end
			if isUnitInActiveSquad(data, unitGUID) then
				failMessage = "Cannot sell a unit currently in your Active Squad."
				return false
			end
			pendingGold += computeUnitSellGold(unit)
		end

		for _, unitGUID in ipairs(guids) do
			local unit = data.Units[unitGUID]
			if unit then
				unequipAllGearFromUnit(data, unit)
				data.Units[unitGUID] = nil
			end
		end

		data.Currencies.Gold = (data.Currencies.Gold or 0) + pendingGold
		totalGold = pendingGold
		return true
	end, "Inventory")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to sell units." }
	end

	return {
		Success = true,
		Message = string.format("Sold %d Hero(es) (+%d Gold).", #guids, totalGold),
	}
end

local function handleSalvageEquips(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	local guids, errMsg = extractUniqueGUIDs(payload.GUIDs, payload.EquipGUID)
	if not guids then
		return { Success = false, Message = errMsg or "Invalid equipment list." }
	end

	local totalGold = 0
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Equipments then
			failMessage = "Equipment inventory is empty."
			return false
		end

		local pendingGold = 0
		local pendingMaterials: { [string]: number } = {}

		for _, equipGUID in ipairs(guids) do
			local equip = data.Equipments[equipGUID]
			if not equip then
				failMessage = "One or more selected equipment items do not exist."
				return false
			end
			if equip.IsLocked == true then
				failMessage = "Cannot salvage: one or more selected items are locked."
				return false
			end
			if isEquipCurrentlyWorn(data, equipGUID) then
				failMessage = "Cannot salvage equipped gear. Unequip it first."
				return false
			end

			local ret = getSalvageReturn(equip.Rarity)
			if not ret then
				failMessage = "Unknown salvage recipe for equipment rarity."
				return false
			end
			pendingGold += ret.Gold
			pendingMaterials[ret.MaterialId] = (pendingMaterials[ret.MaterialId] or 0) + ret.MaterialCount
		end

		for _, equipGUID in ipairs(guids) do
			data.Equipments[equipGUID] = nil
		end

		if not data.Materials then
			data.Materials = {}
		end
		data.Currencies.Gold = (data.Currencies.Gold or 0) + pendingGold
		for matId, amount in pairs(pendingMaterials) do
			data.Materials[matId] = (data.Materials[matId] or 0) + amount
		end

		totalGold = pendingGold
		return true
	end, "Inventory")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to salvage equipment." }
	end

	return {
		Success = true,
		Message = string.format("Salvaged %d equipment item(s) (+%d Gold).", #guids, totalGold),
	}
end

local function handleEquipGear(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsNonEmptyString(payload.UnitGUID, 64) then
		return { Success = false, Message = "Invalid or missing UnitGUID." }
	end
	if not Remotes.Validators.IsNonEmptyString(payload.EquipGUID, 64) then
		return { Success = false, Message = "Invalid or missing EquipGUID." }
	end

	local unitGUID = payload.UnitGUID :: string
	local equipGUID = payload.EquipGUID :: string
	local requestedSlot: Types.EquipmentSlot? = nil
	if payload.Slot ~= nil then
		requestedSlot = parseSlot(payload.Slot)
		if not requestedSlot then
			return { Success = false, Message = "Invalid equipment slot." }
		end
	end

	local failMessage: string? = nil
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local targetUnit = if data.Units then data.Units[unitGUID] else nil
		if not targetUnit then
			failMessage = "Target unit not found."
			return false
		end
		local equip = if data.Equipments then data.Equipments[equipGUID] else nil
		if not equip then
			failMessage = "Equipment not found."
			return false
		end
		local slot = parseSlot(equip.Slot)
		if not slot then
			failMessage = "Invalid equipment type."
			return false
		end
		if requestedSlot ~= nil and requestedSlot ~= slot then
			failMessage = "Equipment does not match the requested slot."
			return false
		end

		if not targetUnit.EquippedGear then
			targetUnit.EquippedGear = {} :: Types.EquippedGearMap
		end

		-- Detach from any other unit currently holding this EquipGUID (prevent duplicates across units)
		detachEquipFromAllUnits(data, equipGUID)

		-- If the target unit already wears another item in this slot, return the old item to inventory
		local currentInSlot = getUnitGearInSlot(targetUnit.EquippedGear, slot)
		if currentInSlot and currentInSlot ~= equipGUID then
			if data.Equipments[currentInSlot] then
				data.Equipments[currentInSlot].EquippedByUnitGUID = nil
			end
			setUnitGearInSlot(targetUnit.EquippedGear, slot, nil)
		end

		-- Bidirectional sync
		setUnitGearInSlot(targetUnit.EquippedGear, slot, equipGUID)
		equip.EquippedByUnitGUID = unitGUID
		return true
	end, "Inventory")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to equip gear." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Equipment equipped to unit." }
end

local function handleUnequipGear(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	local hasUnit = Remotes.Validators.IsNonEmptyString(payload.UnitGUID, 64)
	local hasEquip = Remotes.Validators.IsNonEmptyString(payload.EquipGUID, 64)
	local slot: Types.EquipmentSlot? = if payload.Slot ~= nil then parseSlot(payload.Slot) else nil

	if payload.Slot ~= nil and not slot then
		return { Success = false, Message = "Invalid equipment slot." }
	end
	if not hasUnit and not hasEquip then
		return { Success = false, Message = "Missing UnitGUID or EquipGUID to unequip gear." }
	end
	if hasUnit and not slot and not hasEquip then
		return { Success = false, Message = "Missing Slot or EquipGUID to unequip gear." }
	end

	local failMessage: string? = nil
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if hasUnit and slot then
			local unitGUID = payload.UnitGUID :: string
			local targetSlot = slot :: Types.EquipmentSlot
			local unit = if data.Units then data.Units[unitGUID] else nil
			if not unit then
				failMessage = "Unit not found."
				return false
			end
			if not unit.EquippedGear then
				failMessage = "This equipment slot is empty."
				return false
			end
			local wornEquipGUID = getUnitGearInSlot(unit.EquippedGear, targetSlot)
			if not wornEquipGUID then
				failMessage = "This equipment slot is empty."
				return false
			end
			if hasEquip and wornEquipGUID ~= (payload.EquipGUID :: string) then
				failMessage = "Specified equipment does not match the item in this slot."
				return false
			end

			setUnitGearInSlot(unit.EquippedGear, targetSlot, nil)
			if data.Equipments and data.Equipments[wornEquipGUID] then
				data.Equipments[wornEquipGUID].EquippedByUnitGUID = nil
			end
			detachEquipFromAllUnits(data, wornEquipGUID)
			return true
		end

		local equipGUID = payload.EquipGUID :: string
		local equip = if data.Equipments then data.Equipments[equipGUID] else nil
		if not equip then
			failMessage = "Equipment not found."
			return false
		end
		if hasUnit and equip.EquippedByUnitGUID ~= (payload.UnitGUID :: string) then
			failMessage = "This equipment is not equipped on the selected unit."
			return false
		end
		if not isEquipCurrentlyWorn(data, equipGUID) then
			failMessage = "This equipment is not currently equipped."
			return false
		end

		detachEquipFromAllUnits(data, equipGUID)
		return true
	end, "Inventory")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to unequip gear." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Equipment unequipped to inventory." }
end

local function handleSavePreset(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsPositiveInt(payload.PresetIndex, GameConfig.ServerLimits.MaxSquadPresets) then
		return {
			Success = false,
			Message = string.format("PresetIndex must be between 1 and %d.", GameConfig.ServerLimits.MaxSquadPresets),
		}
	end
	if payload.PresetName ~= nil and type(payload.PresetName) ~= "string" then
		return { Success = false, Message = "Preset name must be a string." }
	end

	local presetIndex = payload.PresetIndex :: number
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.SquadPresets then
			data.SquadPresets = {}
		end
		local existing = data.SquadPresets[presetIndex]
		local maxSlots = getMaxSquadSlotsFromProfile(data)
		local cleanGUIDs = filterValidSquadGUIDs(data, data.ActiveSquad or {}, maxSlots)
		local presetName = sanitizePresetName(payload.PresetName, presetIndex, if existing then existing.Name else nil)

		data.SquadPresets[presetIndex] = {
			PresetIndex = presetIndex,
			Name = presetName,
			UnitGUIDs = cleanGUIDs,
		}
		return true
	end, "Squad")

	if not ok then
		return { Success = false, Message = "Failed to save squad preset." }
	end

	return { Success = true, Message = string.format("Saved squad to Preset #%d.", presetIndex) }
end

local function handleLoadPreset(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsPositiveInt(payload.PresetIndex, GameConfig.ServerLimits.MaxSquadPresets) then
		return {
			Success = false,
			Message = string.format("PresetIndex must be between 1 and %d.", GameConfig.ServerLimits.MaxSquadPresets),
		}
	end

	local presetIndex = payload.PresetIndex :: number
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local preset = if data.SquadPresets then data.SquadPresets[presetIndex] else nil
		if not preset then
			failMessage = string.format("Preset #%d has not been saved yet.", presetIndex)
			return false
		end

		local maxSlots = getMaxSquadSlotsFromProfile(data)
		data.ActiveSquad = filterValidSquadGUIDs(data, preset.UnitGUIDs or {}, maxSlots)
		return true
	end, "Squad")

	if not ok then
		return { Success = false, Message = failMessage or "Failed to load squad preset." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = string.format("Loaded squad from Preset #%d.", presetIndex) }
end

local function handleInventoryAction(player: Player, ...: any): InventoryActionResult
	local rawPayload: any = ...
	local svc = services
	if not svc then
		return { Success = false, Message = "InventoryService is not initialized." }
	end
	if not Remotes.CheckRateLimit(player, "InventoryAction", ACTION_RATE_MAX_CALLS, ACTION_RATE_WINDOW_SEC) then
		return { Success = false, Message = "Too many requests. Please slow down." }
	end
	if not Remotes.Validators.IsTable(rawPayload) then
		return { Success = false, Message = "Invalid request payload." }
	end

	local payload = rawPayload :: InventoryActionPayload
	if not Remotes.Validators.IsNonEmptyString(payload.Action, 32) then
		return { Success = false, Message = "Invalid action." }
	end
	if not svc.ProfileManager.GetProfileData(player) then
		return { Success = false, Message = "Player profile is not ready yet." }
	end

	local action = payload.Action
	if action == "EquipUnit" then
		return handleEquipUnit(player, svc, payload)
	elseif action == "UnequipUnit" then
		return handleUnequipUnit(player, svc, payload)
	elseif action == "UnequipAllUnits" then
		return handleUnequipAllUnits(player, svc)
	elseif action == "EquipBestUnits" then
		return handleEquipBestUnits(player, svc)
	elseif action == "ToggleLockUnit" then
		return handleToggleLock(player, svc, true, payload.UnitGUID)
	elseif action == "ToggleLockEquip" then
		return handleToggleLock(player, svc, false, payload.EquipGUID)
	elseif action == "DeleteUnits" then
		return handleDeleteUnits(player, svc, payload)
	elseif action == "SellUnits" then
		return handleSellUnits(player, svc, payload)
	elseif action == "SalvageEquips" then
		return handleSalvageEquips(player, svc, payload)
	elseif action == "EquipGear" then
		return handleEquipGear(player, svc, payload)
	elseif action == "UnequipGear" then
		return handleUnequipGear(player, svc, payload)
	elseif action == "SavePreset" then
		return handleSavePreset(player, svc, payload)
	elseif action == "LoadPreset" then
		return handleLoadPreset(player, svc, payload)
	end

	return { Success = false, Message = "Unsupported InventoryAction." }
end

local function handleMergeUnitStars(player: Player, payload: any): { Success: boolean, Message: string, NewStars: number? }
	local svc = services
	if not svc then
		return { Success = false, Message = "InventoryService not initialized." }
	end
	if not Remotes.Validators.IsTable(payload) or not Remotes.Validators.IsNonEmptyString(payload.TargetGUID, 128) then
		return { Success = false, Message = "Invalid TargetGUID." }
	end
	local targetGUID = payload.TargetGUID :: string
	local failMsg = "Cannot merge stars."
	local newStars: number? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local target = data.Units[targetGUID]
		if not target then
			failMsg = "Target unit not found."
			return false
		end
		local curStars = math.clamp(math.floor(target.Stars or 1), 1, GameConfig.ServerLimits.MaxUnitStars or 5)
		if curStars >= (GameConfig.ServerLimits.MaxUnitStars or 5) then
			failMsg = "Unit is already at maximum 5 Stars."
			return false
		end
		local mergeCfg = GameConfig.IdleMine.StarMergeCosts[curStars]
		if not mergeCfg then
			failMsg = "Star merge configuration missing."
			return false
		end
		local coin = data.Currencies.TowerCoin or data.Currencies.Gold or 0
		if coin < mergeCfg.TowerCoinCost then
			failMsg = string.format("Requires %d TowerCoin.", mergeCfg.TowerCoinCost)
			return false
		end

		-- Collect eligible duplicate fodder units (same UnitId, not locked, not in squad, not in mine)
		local squadSet: { [string]: boolean } = {}
		for _, g in ipairs(data.ActiveSquad) do
			squadSet[g] = true
		end
		local dupes: { string } = {}
		for guid, u in pairs(data.Units) do
			if guid ~= targetGUID and u.UnitId == target.UnitId and not u.IsLocked and not squadSet[guid] and u.AssignedMineZone == nil then
				table.insert(dupes, guid)
				if #dupes >= mergeCfg.DupesRequired then
					break
				end
			end
		end
		if #dupes < mergeCfg.DupesRequired then
			failMsg = string.format("Requires %d unlocked duplicate(s) of the same unit (not in Squad or Mine).", mergeCfg.DupesRequired)
			return false
		end

		data.Currencies.TowerCoin = coin - mergeCfg.TowerCoinCost
		data.Currencies.Gold = data.Currencies.TowerCoin
		for _, dupeGUID in ipairs(dupes) do
			local dupeUnit = data.Units[dupeGUID]
			if dupeUnit then
				unequipAllGearFromUnit(data, dupeUnit)
				data.Units[dupeGUID] = nil
			end
		end
		target.Stars = curStars + 1
		newStars = target.Stars
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = failMsg }
	end
	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = string.format("Merged to %d★!", newStars or 2), NewStars = newStars }
end

function InventoryService.Start()
	if isStarted then
		return
	end
	isStarted = true

	local inventoryRemote = Remotes.GetFunction(Remotes.FunctionNames.InventoryAction)
	inventoryRemote.OnServerInvoke = handleInventoryAction

	local mergeRemote = Remotes.GetFunction(Remotes.FunctionNames.MergeUnitStars)
	mergeRemote.OnServerInvoke = handleMergeUnitStars
end

return InventoryService
