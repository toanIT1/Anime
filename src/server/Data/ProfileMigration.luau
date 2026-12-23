--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Types = require(Shared.Types)

local ProfileMigration = {}

type Recovery = {
	Units: { [string]: Types.UnitInstance },
	DiscoveredIndex: { [string]: boolean },
	TowerFormation: { [string]: Types.TowerTileCoord },
	References: { [string]: { [string]: string } },
}

export type ServerProfile = Types.PlayerProfileData & { Recovery: Recovery? }

local aliases: { [string]: string } = {
	DB_Goku = "Goku", DB_Vegeta = "Vegeta",
	OP_Luffy = "Luffy", OP_Zoro = "Zoro", OP_Sanji = "Sanji", OP_Chopper = "Chopper",
	JJK_Gojo = "Gojo", JJK_Sukuna = "Sukuna",
}

local function canonical(id: string): string?
	local key = aliases[id] or id
	local def = GameConfig.Units[key]
	if def and (def.Id == key or def.Name == key) and def.IsBaseIndexUnit and not def.IsEvolvedForm then
		return def.Id
	end
	return nil
end

local function sortedKeys<T>(map: { [string]: T }): { string }
	local keys = {}
	for guid in map do
		table.insert(keys, guid)
	end
	table.sort(keys)
	return keys
end

local function gearAt(gear: Types.EquippedGearMap, slot: Types.EquipmentSlot): string?
	return if slot == "Weapon" then gear.Weapon elseif slot == "Necklace" then gear.Necklace else gear.Relic
end

local function bounded(value: number, low: number, high: number): number
	return if type(value) == "number" and math.abs(value) < math.huge then math.clamp(math.floor(value), low, high) else low
end

local function repairGear(data: ServerProfile, recovery: Recovery)
	local original: { [string]: Types.EquippedGearMap } = {}
	for guid, unit in data.Units do
		original[guid] = if type(unit.EquippedGear) == "table" then unit.EquippedGear else {}
		unit.EquippedGear = {}
	end
	local owners: { [string]: string } = {}
	for guid, item in data.Equipments do
		if type(item) ~= "table" or not table.find(GameConfig.Forge.SavedSlots, item.Slot) then
			data.Equipments[guid] = nil
			continue
		end
		local copy = table.clone(item)
		data.Equipments[guid] = copy
		copy.Tier = bounded(item.Tier, 1, 3)
		copy.EnhanceLevel = bounded(item.EnhanceLevel, 0, GameConfig.ServerLimits.MaxEnhanceLevel)
		copy.EquippedByUnitGUID = nil
		local owner = item.EquippedByUnitGUID
		if owner and data.Units[owner] then
			owners[guid] = owner
		elseif owner and recovery.Units[owner] then
			local refs = recovery.References[owner]
			refs["Equipments/" .. guid] = owner
		end
	end

	local function link(owner: string, guid: string, slot: Types.EquipmentSlot)
		local gear = data.Units[owner].EquippedGear
		local item = data.Equipments[guid]
		if not item or item.Slot ~= slot or item.EquippedByUnitGUID or gearAt(gear, slot) then
			return
		end
		if slot == "Weapon" then
			gear.Weapon = guid
		elseif slot == "Necklace" then
			gear.Necklace = guid
		else
			gear.Relic = guid
		end
		item.EquippedByUnitGUID = owner
	end

	-- Reserve mutual links first. Then settle competing claims by unit GUID, then item GUID.
	local unitKeys = sortedKeys(data.Units)
	local byOwner: { [string]: { string } } = {}
	for _, guid in sortedKeys(owners) do
		local owner = owners[guid]
		local slot = data.Equipments[guid].Slot
		if gearAt(original[owner], slot) == guid then
			link(owner, guid, slot)
		else
			byOwner[owner] = byOwner[owner] or {}
			table.insert(byOwner[owner], guid)
		end
	end
	for _, owner in unitKeys do
		for _, slot in GameConfig.Forge.SavedSlots do
			local guid = gearAt(original[owner], slot)
			if guid then
				link(owner, guid, slot)
			end
		end
		if byOwner[owner] then
			for _, guid in byOwner[owner] do
				link(owner, guid, data.Equipments[guid].Slot)
			end
		end
	end
end

-- Input is template-reconciled. Only copy the branches this migration changes.
function ProfileMigration.Normalize(input: Types.PlayerProfileData, now: number): ServerProfile
	local data = table.clone(input) :: ServerProfile
	local prior = data.Recovery
	local recovery: Recovery = {
		Units = if prior then table.clone(prior.Units) else {},
		DiscoveredIndex = if prior then table.clone(prior.DiscoveredIndex) else {},
		TowerFormation = if prior then table.clone(prior.TowerFormation) else {},
		References = {},
	}
	if prior then
		for guid, refs in prior.References do
			recovery.References[guid] = table.clone(refs)
		end
	end
	data.Units = {}
	data.TowerFormation = {}
	for guid, unit in input.Units do
		local id = if type(unit) == "table" then canonical(unit.UnitId) else nil
		if id then
			local copy = table.clone(unit)
			copy.UnitId = id
			data.Units[guid] = copy
			data.TowerFormation[guid] = input.TowerFormation[guid]
		else
			recovery.Units[guid] = unit
			recovery.References[guid] = recovery.References[guid] or {}
			recovery.TowerFormation[guid] = input.TowerFormation[guid] or recovery.TowerFormation[guid]
		end
	end
	data.DiscoveredIndex = {}
	for old, discovered in input.DiscoveredIndex do
		local key = canonical(old)
		local target = if key then data.DiscoveredIndex else recovery.DiscoveredIndex
		local id = key or old
		target[id] = target[id] == true or discovered == true
	end

	local function playable(guid: string, path: string): boolean
		if data.Units[guid] then
			return true
		end
		if recovery.Units[guid] then
			recovery.References[guid][path] = guid
		end
		return false
	end
	local function filter(list: { string }, path: string): { string }
		local result: { string } = {}
		if type(list) == "table" then
			for index, guid in ipairs(list) do
				if playable(guid, path .. "/" .. index) then
					table.insert(result, guid)
				end
			end
		end
		return result
	end
	data.ActiveSquad = filter(input.ActiveSquad, "ActiveSquad")
	data.SquadPresets = {}
	for index, preset in input.SquadPresets do
		if type(preset) == "table" then
			local copy = table.clone(preset)
			copy.UnitGUIDs = filter(preset.UnitGUIDs, "SquadPresets/" .. index)
			data.SquadPresets[index] = copy
		end
	end
	data.MineZones = {}
	for index, zone in input.MineZones do
		if type(zone) == "table" then
			local copy = table.clone(zone)
			copy.AssignedUnitGUIDs = filter(zone.AssignedUnitGUIDs, "MineZones/" .. index)
			data.MineZones[index] = copy
		end
	end
	data.AutoGacha = table.clone(input.AutoGacha)
	local fuse = data.AutoGacha.TargetFuseUnitGUID
	if fuse and not playable(fuse, "AutoGacha/TargetFuseUnitGUID") then
		data.AutoGacha.TargetFuseUnitGUID = nil
	end
	local pending = data.PendingBPlusResetUnitGUID
	if pending and not playable(pending, "PendingBPlusResetUnitGUID") then
		data.PendingBPlusResetUnitGUID = nil
	end
	data.Equipments = table.clone(input.Equipments)
	repairGear(data, recovery)
	if next(recovery.Units) or next(recovery.DiscoveredIndex) then
		data.Recovery = recovery
	end
	data.ActiveConsumableUntil = {}
	for id, info in GameConfig.Consumables do
		local deadline = input.ActiveConsumableUntil[id]
		if info.DurationSec and type(deadline) == "number" and deadline > now and deadline < math.huge then
			data.ActiveConsumableUntil[id] = deadline
		end
	end
	-- Reconcile tutorial completion safely for returning players who already cleared Floor 1.
	if (data.HighestTowerFloor or 0) >= 1 then
		data.CompletedTutorial = true
	end
	return data
end

function ProfileMigration.ClientSnapshot(profile: Types.PlayerProfileData): Types.PlayerProfileData
	local snapshot = table.clone(profile) :: ServerProfile
	snapshot.Recovery = nil
	return snapshot
end

return ProfileMigration
