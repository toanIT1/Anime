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

local function getMaxSquadSlotsFromProfile(profile: Types.PlayerProfileData): number
	local slots = GameConfig.ServerLimits.DefaultSquadSlots
	if profile.OwnedGamepasses and profile.OwnedGamepasses["GP_ExtraSquadSlots"] == true then
		slots += GameConfig.ServerLimits.GamepassExtraSquadSlots
	end
	local ach = StatCalculator.GetAchievementBonuses(profile)
	slots += ach.ExtraSquadSlots
	return slots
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
	if rawSlot == "Weapon" or rawSlot == "Armor" or rawSlot == "Boots" or rawSlot == "Necklace" then
		return rawSlot :: Types.EquipmentSlot
	end
	return nil
end

local function getUnitGearInSlot(gear: Types.EquippedGearMap, slot: Types.EquipmentSlot): string?
	if slot == "Weapon" then
		return gear.Weapon
	elseif slot == "Armor" then
		return gear.Armor
	elseif slot == "Boots" then
		return gear.Boots
	elseif slot == "Necklace" then
		return gear.Necklace
	end
	return nil
end

local function setUnitGearInSlot(gear: Types.EquippedGearMap, slot: Types.EquipmentSlot, equipGUID: string?)
	if slot == "Weapon" then
		gear.Weapon = equipGUID
	elseif slot == "Armor" then
		gear.Armor = equipGUID
	elseif slot == "Boots" then
		gear.Boots = equipGUID
	elseif slot == "Necklace" then
		gear.Necklace = equipGUID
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
			return nil, "Danh sách GUID không hợp lệ."
		end
		for _, guid in ipairs(rawGUIDs :: { string }) do
			if guid == "" then
				return nil, "Danh sách chứa GUID rỗng."
			end
			if not seen[guid] then
				seen[guid] = true
				table.insert(list, guid)
			end
		end
	elseif Remotes.Validators.IsNonEmptyString(fallbackGUID, 64) then
		table.insert(list, fallbackGUID :: string)
	else
		return nil, "Thiếu danh sách GUID."
	end

	if #list == 0 then
		return nil, "Danh sách GUID trống."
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
		return { Success = false, Message = "Thiếu UnitGUID hợp lệ." }
	end
	local unitGUID = payload.UnitGUID :: string
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local unit = if data.Units then data.Units[unitGUID] else nil
		if not unit then
			failMessage = "Không tìm thấy Unit trong kho."
			return false
		end
		local charKey = getUnitCharacterKey(unit.UnitId)
		if not charKey then
			failMessage = "Dữ liệu Unit không hợp lệ."
			return false
		end
		if not data.ActiveSquad then
			data.ActiveSquad = {}
		end
		if isUnitInActiveSquad(data, unitGUID) then
			failMessage = "Unit này đã nằm trong đội hình."
			return false
		end
		local maxSlots = getMaxSquadSlotsFromProfile(data)
		if #data.ActiveSquad >= maxSlots then
			failMessage = string.format("Đội hình đã đầy (%d/%d ô).", #data.ActiveSquad, maxSlots)
			return false
		end
		for _, activeGUID in ipairs(data.ActiveSquad) do
			local activeUnit = data.Units[activeGUID]
			if activeUnit then
				local activeKey = getUnitCharacterKey(activeUnit.UnitId)
				if activeKey == charKey then
					failMessage = "Không thể mang 2 Unit trùng CharacterKey (kể cả bản Tiến hóa)."
					return false
				end
			end
		end

		table.insert(data.ActiveSquad, unitGUID)
		return true
	end, "Squad")

	if not ok then
		return { Success = false, Message = failMessage or "Không thể trang bị Unit." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Đã đưa Unit vào đội hình." }
end

local function handleUnequipUnit(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsNonEmptyString(payload.UnitGUID, 64) then
		return { Success = false, Message = "Thiếu UnitGUID hợp lệ." }
	end
	local unitGUID = payload.UnitGUID :: string
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.ActiveSquad then
			failMessage = "Đội hình hiện đang trống."
			return false
		end
		for idx, activeGUID in ipairs(data.ActiveSquad) do
			if activeGUID == unitGUID then
				table.remove(data.ActiveSquad, idx)
				return true
			end
		end
		failMessage = "Unit này không nằm trong đội hình."
		return false
	end, "Squad")

	if not ok then
		return { Success = false, Message = failMessage or "Không thể tháo Unit khỏi đội hình." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Đã tháo Unit khỏi đội hình." }
end

local function handleToggleLock(
	player: Player,
	svc: Types.ServiceRegistry,
	isUnit: boolean,
	rawGUID: any
): InventoryActionResult
	if not Remotes.Validators.IsNonEmptyString(rawGUID, 64) then
		return { Success = false, Message = "GUID không hợp lệ." }
	end
	local guid = rawGUID :: string
	local newLockState = false
	local failMessage: string? = nil
	local syncCategory = if isUnit then "Units" else "Equipments"

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if isUnit then
			local unit = if data.Units then data.Units[guid] else nil
			if not unit then
				failMessage = "Không tìm thấy Unit."
				return false
			end
			unit.IsLocked = not unit.IsLocked
			newLockState = unit.IsLocked
			return true
		end

		local equip = if data.Equipments then data.Equipments[guid] else nil
		if not equip then
			failMessage = "Không tìm thấy trang bị."
			return false
		end
		equip.IsLocked = not equip.IsLocked
		newLockState = equip.IsLocked
		return true
	end, syncCategory)

	if not ok then
		return { Success = false, Message = failMessage or "Không thể đổi trạng thái khóa." }
	end

	if isUnit then
		return { Success = true, Message = if newLockState then "Đã khóa Unit." else "Đã mở khóa Unit." }
	end
	return { Success = true, Message = if newLockState then "Đã khóa trang bị." else "Đã mở khóa trang bị." }
end

local function handleDeleteUnits(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	local guids, errMsg = extractUniqueGUIDs(payload.GUIDs, payload.UnitGUID)
	if not guids then
		return { Success = false, Message = errMsg or "Danh sách Unit không hợp lệ." }
	end

	local failMessage: string? = nil
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Units then
			failMessage = "Kho Unit trống."
			return false
		end

		for _, unitGUID in ipairs(guids) do
			local unit = data.Units[unitGUID]
			if not unit then
				failMessage = "Có Unit không tồn tại trong kho."
				return false
			end
			if unit.IsLocked == true then
				failMessage = "Từ chối xóa: tồn tại Unit đang bị khóa (IsLocked)."
				return false
			end
			if isUnitInActiveSquad(data, unitGUID) then
				failMessage = "Không thể xóa Unit đang nằm trong đội hình ActiveSquad."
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
		return { Success = false, Message = failMessage or "Không thể xóa Unit." }
	end

	return { Success = true, Message = string.format("Đã xóa %d Unit khỏi kho.", #guids) }
end

local function handleSalvageEquips(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	local guids, errMsg = extractUniqueGUIDs(payload.GUIDs, payload.EquipGUID)
	if not guids then
		return { Success = false, Message = errMsg or "Danh sách trang bị không hợp lệ." }
	end

	local totalGold = 0
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Equipments then
			failMessage = "Kho trang bị trống."
			return false
		end

		local pendingGold = 0
		local pendingMaterials: { [string]: number } = {}

		for _, equipGUID in ipairs(guids) do
			local equip = data.Equipments[equipGUID]
			if not equip then
				failMessage = "Có trang bị không tồn tại trong kho."
				return false
			end
			if equip.IsLocked == true then
				failMessage = "Từ chối rã đồ: tồn tại trang bị đang bị khóa (IsLocked)."
				return false
			end
			if isEquipCurrentlyWorn(data, equipGUID) then
				failMessage = "Không thể rã trang bị đang được mặc, hãy tháo sạch trước."
				return false
			end

			local ret = getSalvageReturn(equip.Rarity)
			if not ret then
				failMessage = "Không xác định được công thức rã trang bị."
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
		return { Success = false, Message = failMessage or "Không thể rã trang bị." }
	end

	return {
		Success = true,
		Message = string.format("Đã rã %d trang bị (+%d Gold).", #guids, totalGold),
	}
end

local function handleEquipGear(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsNonEmptyString(payload.UnitGUID, 64) then
		return { Success = false, Message = "Thiếu UnitGUID hợp lệ." }
	end
	if not Remotes.Validators.IsNonEmptyString(payload.EquipGUID, 64) then
		return { Success = false, Message = "Thiếu EquipGUID hợp lệ." }
	end

	local unitGUID = payload.UnitGUID :: string
	local equipGUID = payload.EquipGUID :: string
	local requestedSlot: Types.EquipmentSlot? = nil
	if payload.Slot ~= nil then
		requestedSlot = parseSlot(payload.Slot)
		if not requestedSlot then
			return { Success = false, Message = "Slot trang bị không hợp lệ." }
		end
	end

	local failMessage: string? = nil
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local targetUnit = if data.Units then data.Units[unitGUID] else nil
		if not targetUnit then
			failMessage = "Không tìm thấy Unit đích."
			return false
		end
		local equip = if data.Equipments then data.Equipments[equipGUID] else nil
		if not equip then
			failMessage = "Không tìm thấy trang bị."
			return false
		end
		local slot = parseSlot(equip.Slot)
		if not slot then
			failMessage = "Loại trang bị không hợp lệ."
			return false
		end
		if requestedSlot ~= nil and requestedSlot ~= slot then
			failMessage = "Trang bị không khớp với ô slot yêu cầu."
			return false
		end

		if not targetUnit.EquippedGear then
			targetUnit.EquippedGear = {} :: Types.EquippedGearMap
		end

		-- Gỡ khỏi bất kỳ Unit khác nào đang giữ EquipGUID này (đảm bảo không trùng trên 2 Unit)
		detachEquipFromAllUnits(data, equipGUID)

		-- Nếu Unit đích đang mặc món khác ở cùng ô slot, gỡ trả món cũ về kho
		local currentInSlot = getUnitGearInSlot(targetUnit.EquippedGear, slot)
		if currentInSlot and currentInSlot ~= equipGUID then
			if data.Equipments[currentInSlot] then
				data.Equipments[currentInSlot].EquippedByUnitGUID = nil
			end
			setUnitGearInSlot(targetUnit.EquippedGear, slot, nil)
		end

		-- Đồng bộ 2 chiều
		setUnitGearInSlot(targetUnit.EquippedGear, slot, equipGUID)
		equip.EquippedByUnitGUID = unitGUID
		return true
	end, "Inventory")

	if not ok then
		return { Success = false, Message = failMessage or "Không thể lắp trang bị." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Đã lắp trang bị cho Unit." }
end

local function handleUnequipGear(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	local hasUnit = Remotes.Validators.IsNonEmptyString(payload.UnitGUID, 64)
	local hasEquip = Remotes.Validators.IsNonEmptyString(payload.EquipGUID, 64)
	local slot: Types.EquipmentSlot? = if payload.Slot ~= nil then parseSlot(payload.Slot) else nil

	if payload.Slot ~= nil and not slot then
		return { Success = false, Message = "Slot trang bị không hợp lệ." }
	end
	if not hasUnit and not hasEquip then
		return { Success = false, Message = "Thiếu UnitGUID hoặc EquipGUID để tháo trang bị." }
	end
	if hasUnit and not slot and not hasEquip then
		return { Success = false, Message = "Thiếu Slot hoặc EquipGUID để tháo trang bị." }
	end

	local failMessage: string? = nil
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if hasUnit and slot then
			local unitGUID = payload.UnitGUID :: string
			local targetSlot = slot :: Types.EquipmentSlot
			local unit = if data.Units then data.Units[unitGUID] else nil
			if not unit then
				failMessage = "Không tìm thấy Unit."
				return false
			end
			if not unit.EquippedGear then
				failMessage = "Ô trang bị này đang trống."
				return false
			end
			local wornEquipGUID = getUnitGearInSlot(unit.EquippedGear, targetSlot)
			if not wornEquipGUID then
				failMessage = "Ô trang bị này đang trống."
				return false
			end
			if hasEquip and wornEquipGUID ~= (payload.EquipGUID :: string) then
				failMessage = "Trang bị cần tháo không khớp với ô hiện tại."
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
			failMessage = "Không tìm thấy trang bị."
			return false
		end
		if hasUnit and equip.EquippedByUnitGUID ~= (payload.UnitGUID :: string) then
			failMessage = "Trang bị này không nằm trên Unit đã chọn."
			return false
		end
		if not isEquipCurrentlyWorn(data, equipGUID) then
			failMessage = "Trang bị này hiện chưa được mặc."
			return false
		end

		detachEquipFromAllUnits(data, equipGUID)
		return true
	end, "Inventory")

	if not ok then
		return { Success = false, Message = failMessage or "Không thể tháo trang bị." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = "Đã tháo trang bị về kho." }
end

local function handleSavePreset(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsPositiveInt(payload.PresetIndex, GameConfig.ServerLimits.MaxSquadPresets) then
		return {
			Success = false,
			Message = string.format("PresetIndex phải từ 1 đến %d.", GameConfig.ServerLimits.MaxSquadPresets),
		}
	end
	if payload.PresetName ~= nil and type(payload.PresetName) ~= "string" then
		return { Success = false, Message = "Tên preset phải là chuỗi ký tự." }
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
		return { Success = false, Message = "Không thể lưu bộ đội hình mẫu." }
	end

	return { Success = true, Message = string.format("Đã lưu đội hình vào Preset #%d.", presetIndex) }
end

local function handleLoadPreset(player: Player, svc: Types.ServiceRegistry, payload: InventoryActionPayload): InventoryActionResult
	if not Remotes.Validators.IsPositiveInt(payload.PresetIndex, GameConfig.ServerLimits.MaxSquadPresets) then
		return {
			Success = false,
			Message = string.format("PresetIndex phải từ 1 đến %d.", GameConfig.ServerLimits.MaxSquadPresets),
		}
	end

	local presetIndex = payload.PresetIndex :: number
	local failMessage: string? = nil

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local preset = if data.SquadPresets then data.SquadPresets[presetIndex] else nil
		if not preset then
			failMessage = string.format("Preset #%d chưa được lưu.", presetIndex)
			return false
		end

		local maxSlots = getMaxSquadSlotsFromProfile(data)
		data.ActiveSquad = filterValidSquadGUIDs(data, preset.UnitGUIDs or {}, maxSlots)
		return true
	end, "Squad")

	if not ok then
		return { Success = false, Message = failMessage or "Không thể nạp bộ đội hình mẫu." }
	end

	InventoryService.RefreshActiveSquadStats(player)
	return { Success = true, Message = string.format("Đã nạp đội hình từ Preset #%d.", presetIndex) }
end

local function handleInventoryAction(player: Player, ...: any): InventoryActionResult
	local rawPayload: any = ...
	local svc = services
	if not svc then
		return { Success = false, Message = "InventoryService chưa được khởi tạo." }
	end
	if not Remotes.CheckRateLimit(player, "InventoryAction", ACTION_RATE_MAX_CALLS, ACTION_RATE_WINDOW_SEC) then
		return { Success = false, Message = "Thao tác quá nhanh, vui lòng thử lại sau." }
	end
	if not Remotes.Validators.IsTable(rawPayload) then
		return { Success = false, Message = "Dữ liệu yêu cầu không hợp lệ." }
	end

	local payload = rawPayload :: InventoryActionPayload
	if not Remotes.Validators.IsNonEmptyString(payload.Action, 32) then
		return { Success = false, Message = "Action không hợp lệ." }
	end
	if not svc.ProfileManager.GetProfileData(player) then
		return { Success = false, Message = "Hồ sơ người chơi chưa sẵn sàng." }
	end

	local action = payload.Action
	if action == "EquipUnit" then
		return handleEquipUnit(player, svc, payload)
	elseif action == "UnequipUnit" then
		return handleUnequipUnit(player, svc, payload)
	elseif action == "ToggleLockUnit" then
		return handleToggleLock(player, svc, true, payload.UnitGUID)
	elseif action == "ToggleLockEquip" then
		return handleToggleLock(player, svc, false, payload.EquipGUID)
	elseif action == "DeleteUnits" then
		return handleDeleteUnits(player, svc, payload)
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

	return { Success = false, Message = "Hành động InventoryAction không được hỗ trợ." }
end

function InventoryService.Start()
	if isStarted then
		return
	end
	isStarted = true

	local inventoryRemote = Remotes.GetFunction(Remotes.FunctionNames.InventoryAction)
	inventoryRemote.OnServerInvoke = handleInventoryAction
end

return InventoryService
