--!strict
-- Explicit Studio server entry point. Never initialize services or access a live profile here.
local Shared = game:GetService("ReplicatedStorage").Shared
local Server = script.Parent.Parent
local Config = require(Shared.GameConfig)
local Types = require(Shared.Types)
local Grid = require(Shared.GridPathfinder)
local Tower = require(Server.WorldModes.TowerService)
local Manager = require(Server.Data.ProfileManager)
local Migration = require(Server.Data.ProfileMigration)

local Phase1Contracts = {}
type Check = (boolean, string) -> ()

local expectedPools: { [Types.AnimeSeries]: string } = {
	DragonBall = "Bulma,Goku,MajinBuu,MrSatan,Vegeta",
	OnePiece = "Akainu,Chopper,Luffy,Sanji,Zoro",
	JujutsuKaisen = "Choso,Gojo,Sukuna",
	Multiverse = "Aizen,Dio,Garou,Genos,Gon,Ichigo,KanekiKen,Killua,Muzan,Neji,Saitama,Sakura,ZeroTwo",
}
local rarities: { [Types.Rarity]: string } = {
	Common = "Bulma Chopper MrSatan",
	Uncommon = "Sakura Neji Gon",
	Rare = "Sanji ZeroTwo Genos Choso",
	Epic = "Luffy Zoro Ichigo Killua KanekiKen",
	Legendary = "Dio Vegeta Akainu Garou MajinBuu",
	Mythical = "Gojo Goku Aizen Muzan",
	Secret = "Sukuna Saitama",
}
local bossRows: { [number]: string } = {
	[15] = "Boss_IronComet|Iron Comet|DragonBall|2500|15|SaiyanCore|2|Saitama|0.001",
	[30] = "Boss_TideMarshal|Tide Marshal|OnePiece|7500|30|HakiCrystal|3|Sukuna|0.002",
	[45] = "Boss_VeilKeeper|Veil Keeper|JujutsuKaisen|16000|45|CursedFinger|4|Sukuna|0.0035",
	[60] = "Boss_StarEater|Star Eater|Multiverse|32000|70|CursedFinger|5|Saitama|0.005",
}

local function size<K, V>(map: { [K]: V }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local function catalog(check: Check)
	local pools = Config.Tower.BuildEnemyPools()
	-- Units also indexes the same definitions by display name.
	local canonicalIds: { [string]: boolean } = {}
	for key, def in Config.Units do
		check(key == def.Id or key == def.Name, "unexpected catalog key")
		canonicalIds[def.Id] = true
	end
	check(size(canonicalIds) == 26 and #Config.UnitCatalogAppearances.Presets == 26, "catalog count")
	for rarity, list in rarities do
		for _, id in string.split(list, " ") do
			local unit = Config.Units[id]
			check(unit.Id == id and unit.Rarity == rarity and unit.IsBaseIndexUnit and not unit.IsEvolvedForm, id)
			check(Config.UnitCatalogAppearances.ByKey[id].UnitId == id, "appearance " .. id)
		end
	end
	check(size(pools) == 4 and #Config.Tower.Events == 20 and Config.Tower.MaxFloor == 60, "tower counts")
	check(table.concat(Config.SeriesOrder, ",") == "DragonBall,OnePiece,JujutsuKaisen,Multiverse", "series order")
	for series, list in expectedPools do
		check(table.concat(pools[series], ",") == list, series)
		for _, id in pools[series] do
			check(Config.Units[id].Series == series, "series " .. id)
		end
	end
	local bosses = Config.Tower.Bosses
	check(size(bosses) == 4 and Tower.ValidateConfig(Config.SeriesOrder, pools, bosses), "tower ready")
	for floor, row in bossRows do
		local b = bosses[floor]
		check(typeof(b.Color) == "Color3" and b.Color == Config.SeriesInfo[b.Series].Color, "boss color")
		check(table.concat({ b.BossId, b.Name, b.Series, tostring(b.BonusTowerCoin), tostring(b.BonusGems),
			b.EvoMaterial, tostring(b.EvoMaterialCount), b.SecretDropUnitId, tostring(b.SecretDropChance) }, "|") == row, "boss " .. floor)
	end
	check(not Tower.ValidateConfig({}, pools, bosses), "empty series")
	local broken = table.clone(bosses)
	broken[30] = nil
	check(not Tower.ValidateConfig(Config.SeriesOrder, pools, broken), "no substitute boss")
	local bad = table.clone(bosses[30])
	broken[30] = bad
	for _, chance in { -0.1, 1.1, math.huge, 0/0 } do
		bad.SecretDropChance = chance
		check(not Tower.ValidateConfig(Config.SeriesOrder, pools, broken), "invalid probability")
	end
	bad.SecretDropChance = 0
	bad.BonusGems = 0.5
	check(not Tower.ValidateConfig(Config.SeriesOrder, pools, broken), "fractional reward")
	bad.BonusGems = 10
	bad.SecretDropUnitId = "Goku"
	check(not Tower.ValidateConfig(Config.SeriesOrder, pools, broken), "non-secret drop")
	check(size(Config.Consumables) >= 6 and #Config.Forge.Slots == 3 and #Config.Forge.SavedSlots == 3, "item contracts")
	for _, item in Config.Consumables do
		check(if item.Target == "Self" then item.DurationSec == 1800 else item.DurationSec == nil, "potion duration")
	end
end

local function encounters(check: Check)
	local pools = Config.Tower.BuildEnemyPools()
	local obstacles: { Types.TowerObstacle } = { { Row = 3, Col = 8, Kind = "Blocked" } }
	local room = {
		ArenaId = "Fixture", ArenaOrigin = Vector3.zero, Obstacles = obstacles,
		RoomType = "Monster" :: Types.TowerRoomType, Floor = 1,
	}
	local occupied: { [string]: boolean } = {}
	local calls, clears = 0, 0
	local failAt = 0
	local lastHP, lastDamage, lastSpeed = 0, 0, 0
	local lastBoss = false
	local lastId = ""
	local lastMeta: Types.EnemySpawnMeta? = nil
	local function spawnEnemy(_: string, id: string, pos: Vector3, hp: number, damage: number, series: Types.AnimeSeries?,
		isBoss: boolean?, speed: number?, meta: Types.EnemySpawnMeta?): string
		calls += 1
		if calls == failAt then
			error("simulated spawn failure")
		end
		local row, col = Grid.WorldToGrid(Vector3.zero, pos)
		local key = Grid.CellKey(row, col)
		check(col >= 6 and col <= 10 and not occupied[key] and key ~= Grid.CellKey(3, 8), "free enemy cell")
		occupied[key] = true
		if room.RoomType == "Boss" then
			check(id == Config.Tower.Bosses[room.Floor].BossId, "intended boss")
			check(row == 1 and col == 6, "deterministic boss fallback")
		else
			check(Config.Units[id].Series == series, "enemy metadata")
		end
		lastHP, lastDamage, lastSpeed, lastBoss, lastId, lastMeta = hp, damage, speed or 0, isBoss == true, id, meta
		return "enemy" .. calls
	end
	local function clear(_: string)
		clears += 1
		table.clear(occupied)
	end
	local function run(kind: string?, mirrors: { string }?, expected: number)
		calls = 0
		table.clear(occupied)
		local ids, meta = Tower.SpawnEncounter(room, kind, 0, mirrors or {}, pools, spawnEnemy, clear)
		if expected == 0 then
			check(ids == nil and meta == nil and next(occupied) == nil, "failed encounter cleared")
			check(not Tower.CanAwardEncounter(room.Floor, room.RoomType, ids or {}, meta or {}), "no free chest")
		else
			check(ids ~= nil and meta ~= nil and #ids == expected and calls == expected, "spawn count " .. room.Floor)
			check(Tower.CanAwardEncounter(room.Floor, room.RoomType, ids or {}, meta or {}), "complete encounter")
		end
	end
	local BossPatterns = require(script.Parent.Parent.Combat.BossPatterns)
	for floor = 1, 60 do
		room.Floor = floor
		room.RoomType = if floor % 15 == 0 then "Boss" else "Monster"
		local hp, damage, count = Config.Tower.GetFloorEnemyStats(floor, room.RoomType)
		run(nil, nil, count)
		if lastBoss then
			check(lastHP == hp and lastDamage == damage and lastSpeed == 13, "boss stats/speed")
		else
			local archCfg = BossPatterns.GetArchetypeConfig((lastMeta and lastMeta.Archetype) or "Bruiser")
			check(lastHP == math.floor(hp * archCfg.HPMult + 0.5) and lastDamage == math.floor(damage * archCfg.DamageMult + 0.5), "archetype stats")
			check(lastSpeed == archCfg.MoveSpeed and Config.Units[lastId].Series == Config.SeriesOrder[math.floor((floor - 1) / 5) % 4 + 1], "rotation")
		end
	end
	room.Floor, room.RoomType = 1, "TreasureChallenge"
	run(nil, nil, 5)
	local tHP, tDmg = Config.Tower.GetFloorEnemyStats(1, "TreasureChallenge")
	local tArch = BossPatterns.GetArchetypeConfig((lastMeta and lastMeta.Archetype) or "Bruiser")
	check(lastHP == math.floor(tHP * tArch.HPMult + 0.5) and lastDamage == math.floor(tDmg * tArch.DamageMult + 0.5), "treasure")
	room.RoomType = "Event"
	run("MirrorDuel", { "Goku", "Zoro" }, 2)
	local mHP, mDmg = Config.Tower.GetFloorEnemyStats(1, "Event")
	check(lastId == "Zoro" and lastSpeed == 17 and lastHP == mHP * 1.25 and lastDamage == mDmg * 1.15, "mirror")
	run("MirrorDuel", {}, 2)
	local mfArch = BossPatterns.GetArchetypeConfig((lastMeta and lastMeta.Archetype) or "Bruiser")
	check(lastSpeed == mfArch.MoveSpeed and Config.Units[lastId].Series == "DragonBall", "mirror fallback")
	run("SpeedBlitz", nil, 6)
	check(lastHP == math.floor(mHP * 0.45) and lastSpeed == 22, "blitz")
	run("Mimic", nil, 1)
	check(lastBoss and lastHP == math.floor(mHP * 2.2) and lastDamage == math.floor(mDmg * 1.45) and lastSpeed == 15, "mimic")
	run("SuddenDeath", nil, 2)
	local sdArch = BossPatterns.GetArchetypeConfig((lastMeta and lastMeta.Archetype) or "Bruiser")
	check(lastDamage == math.floor(math.floor(mDmg * 2) * sdArch.DamageMult + 0.5) and not lastBoss, "sudden death")
	failAt = 2
	run("SpeedBlitz", nil, 0)
	check(clears == 1 and calls == 2, "partial arena cleanup")
	failAt = 0
	local original = pools.DragonBall
	pools.DragonBall = {}
	check(not Tower.ValidateConfig(Config.SeriesOrder, pools, Config.Tower.Bosses), "empty pool")
	run("Mimic", nil, 0)
	check(calls == 0, "no selection from empty pool")
	pools.DragonBall = { "Zoro" }
	run("SpeedBlitz", nil, 0)
	pools.DragonBall = original
	for row = 1, 6 do
		for col = 6, 10 do
			table.insert(obstacles, { Row = row, Col = col, Kind = "Blocked" })
		end
	end
	run("SuddenDeath", nil, 0)
	check(calls == 0, "capacity before spawn")
end

local function lobbyAndReceipt(check: Check)
	local stops: { [string]: Vector3 } = {
		Summon = Vector3.new(360, 140, -808), Forge = Vector3.new(-416, 140, 0),
		Trials = Vector3.new(1101, 140, 0), Tower = Vector3.new(360, 140, 84),
		Plaza = Vector3.new(360, 140, 96), Upgrade = Vector3.new(360, 140, 771),
	}
	for _, stop in Config.LobbyTravel do
		check(stops[stop.Id] == stop.Point, stop.Id)
		stops[stop.Id] = nil
	end
	local altar = Config.Lobby.BannerAltarPosition
	check(not next(stops) and Config.Lobby.SpawnPosition == Vector3.new(360, 145, 96), "spawn")
	check(Config.Lobby.TowerPortalPosition == Vector3.new(360, 140, 84), "tower portal")
	check(Config.Lobby.UpgradePosition == Vector3.new(360, 140, 771), "upgrade landing")
	check(altar == Vector3.new(360, 144, -841), "altar")
	for _, distance in { 47.99, 48, 48.01 } do
		local actual = (altar + Vector3.xAxis * distance - altar).Magnitude
		check((actual <= 48) == (distance <= 48) and (actual > 48) == (distance > 48), "altar cutoff")
	end
	local product = Config.Monetization.DevProducts.DP_ShopMythicUnit
	local receipts: { string } = {}
	local function mockReceipt(productId: number, purchaseId: string): string?
		if productId ~= product.ProductId or table.find(receipts, purchaseId) then
			return nil
		end
		local def = Config.Units[product.GrantUnitId]
		check(def.Rarity == "Mythical" and def.IsBaseIndexUnit and not def.IsEvolvedForm, "receipt lookup")
		table.insert(receipts, purchaseId)
		return def.Id
	end
	check(mockReceipt(200001, "test") == "Goku" and product.Robux == 799, "mythical product")
	check(mockReceipt(200001, "test") == nil and #receipts == 1, "duplicate receipt")
end

local function equal(a: unknown, b: unknown): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	local left, right = a :: { [unknown]: unknown }, b :: { [unknown]: unknown }
	for key, value in left do
		if not equal(value, right[key]) then
			return false
		end
	end
	return size(left) == size(right)
end

local function profiles(check: Check)
	local now = 2000000000
	local function roundTrip(data: Types.PlayerProfileData)
		local first = Manager.ReconcileProfileData(Manager.SerializeProfileForStore(data), now)
		local second = Manager.ReconcileProfileData(Manager.SerializeProfileForStore(first), now)
		check(equal(first, second), "stable v2 round trip")
		return second
	end
	local fresh = roundTrip(Manager.ReconcileProfileData(nil, now))
	check(size(fresh.Units) == 2 and #fresh.ActiveSquad == 2 and not next(fresh.ActiveConsumableUntil), "fresh starters")
	local function unit(guid: string, id: string, gear: Types.EquippedGearMap): Types.UnitInstance
		return {
			GUID = guid, UnitId = id, StatRanks = { HP = "S", Damage = "B", Speed = "A" },
			ObtainedAt = 1234, Potential = "S", IsLocked = true, IsEvolved = false, EquippedGear = gear,
		}
	end
	local function item(guid: string, slot: Types.EquipmentSlot, owner: string?): Types.EquipmentInstance
		return {
			GUID = guid, EquipId = "saved_" .. guid, Slot = slot, Tier = 3, EnhanceLevel = 7, BonusStatValue = 91,
			IsLocked = true, SpecialEffectId = "Neck_Vampiric", EquippedByUnitGUID = owner,
		}
	end
	fresh.Units = { a = unit("a", "DB_Goku", { Weapon = "w", Necklace = "n" }) }
	fresh.Equipments = { w = item("w", "Weapon", "a"), n = item("n", "Necklace", nil) }
	fresh.ActiveSquad = { "a" }
	local data = roundTrip(fresh)
	check(data.Units.a.UnitId == "Goku" and data.Equipments.n.EquippedByUnitGUID == "a", "two-slot repair")
	data.Units.b = unit("b", "Goku", { Weapon = "w", Relic = "r" })
	data.Units.c = unit("c", "JJK_Gojo", { Weapon = "missing", Necklace = "w", Relic = "r" })
	data.Units.retired = unit("retired", "DB_Goku_Evo", { Weapon = "old" })
	data.Units.retired.IsEvolved = true
	data.Equipments.w.EquippedByUnitGUID = "b"
	data.Equipments.r = item("r", "Relic", "absent")
	data.Equipments.old = item("old", "Weapon", "retired")
	data.Equipments.y = item("y", "Relic", "a")
	data.Equipments.z = item("z", "Relic", "a")
	data.Equipments.z.Tier = 9
	data.Equipments.z.EnhanceLevel = -1
	data.ActiveSquad = { "a", "retired" }
	data.TowerFormation.retired = { Row = 1, Col = 2 }
	data.SquadPresets[2] = { Name = "Mixed", PresetIndex = 2, UnitGUIDs = { "retired", "c" } }
	data.MineZones[1].AssignedUnitGUIDs = { "b", "retired" }
	data.MineZones[1].StoredOres = { IronOre = 3 }
	data.MineZones[1].LastTickUnix = now - 600
	data.PendingBPlusResetUnitGUID = "retired"
	data.AutoGacha.TargetFuseUnitGUID = "retired"
	data.DiscoveredIndex = { DB_Goku = true, Goku = false, Gojo = true, JJK_Gojo = false, DB_Goku_Evo = true }
	data.ProcessedReceipts = { "paid" }
	data.Materials = { LuckPotion_30m = 7 }
	data.Currencies = { Gems = 713, TowerCoin = 812 }
	data.PityCounters = { ActiveStage = "Mythical", Legendary = 0, Mythical = 71 }
	data.UnlockedCheckpoints[16] = true
	data.ActiveConsumableUntil = {
		LuckPotion_30m = now + 120, DamagePotion_30m = now, CoinPotion_30m = math.huge,
		Fake = now + 7, PotentialScroll = now + 15,
	}
	local normalized = Migration.Normalize(data, now)
	check(data.Units.retired ~= nil and data.Equipments.w.EquippedByUnitGUID == "b", "pure normalization")
	check(size(normalized.ActiveConsumableUntil) == 1 and normalized.ActiveConsumableUntil.LuckPotion_30m == now + 120, "deadlines")
	check(equal(normalized, Migration.Normalize(normalized, now)), "pure idempotence")
	local saved = roundTrip(data)
	check(size(saved.Units) == 3 and saved.Units.a.GUID == "a" and saved.Units.b.GUID == "b", "distinct copies")
	check(saved.Units.b.UnitId == "Goku" and saved.Units.c.UnitId == "Gojo", "known aliases")
	check(saved.Units.c.StatRanks.HP == "S" and saved.Units.c.ObtainedAt == 1234 and saved.Units.c.IsLocked, "instance fields")
	check(saved.DiscoveredIndex.Goku and saved.DiscoveredIndex.Gojo and not saved.DiscoveredIndex.DB_Goku, "discovery OR")
	check(saved.Units.a.EquippedGear.Weapon == nil and saved.Units.b.EquippedGear.Weapon == "w", "mutual first")
	check(saved.Units.b.EquippedGear.Relic == "r" and saved.Equipments.r.EquippedByUnitGUID == "b", "duplicate claims")
	check(saved.Units.a.EquippedGear.Relic == "y" and saved.Equipments.z.EquippedByUnitGUID == nil, "sorted owner repair")
	check(equal(saved.Units.c.EquippedGear, {}) and saved.Equipments.old.EquippedByUnitGUID == nil, "dangling links")
	check(saved.Equipments.z.Tier == 3 and saved.Equipments.z.EnhanceLevel == 0, "tier and enhancement bounds")
	check(saved.Equipments.n.BonusStatValue == 91 and saved.Equipments.n.SpecialEffectId == "Neck_Vampiric"
		and saved.Equipments.n.IsLocked and saved.Equipments.n.EnhanceLevel == 7, "locked necklace")
	check(saved.SquadPresets[2].UnitGUIDs[1] == "c" and #saved.ActiveSquad == 1 and saved.UnlockedCheckpoints[16], "numeric maps")
	check(#saved.MineZones[1].AssignedUnitGUIDs == 1 and saved.MineZones[1].AssignedUnitGUIDs[1] == "b"
		and saved.MineZones[1].StoredOres.IronOre > 3, "offline mining")
	check(saved.Currencies.Gems == 713 and saved.Currencies.TowerCoin == 812 and saved.PityCounters.Mythical == 71
		and saved.Materials.LuckPotion_30m == 7 and saved.ProcessedReceipts[1] == "paid", "balances and receipts")
	local recovery = assert(saved.Recovery, "missing recovery")
	check(size(recovery.Units) == 1 and recovery.Units.retired.UnitId == "DB_Goku_Evo" and recovery.DiscoveredIndex.DB_Goku_Evo, "unknown evolved")
	check(recovery.TowerFormation.retired.Col == 2 and size(recovery.References.retired) == 6, "retired references")
	check(not saved.TowerFormation.retired and not saved.PendingBPlusResetUnitGUID and not saved.AutoGacha.TargetFuseUnitGUID, "no stale targets")
	for _, category in { "Full", "Inventory", "Gacha", "Recovery", "Units", "UnknownCategory" } do
		local payload = Manager.BuildSyncPayload(saved, category)
		local snapshot = payload.FullProfile :: Migration.ServerProfile
		check(not snapshot.Recovery and not payload.Data.Recovery and not payload.Data.References and not payload.Data.retired, "private " .. category)
	end
	check(Manager.SerializeProfileForStore(saved).Recovery.Units.retired.UnitId == "DB_Goku_Evo", "save after sync")
	local retiredOnly = Manager.ReconcileProfileData({ Units = { retired = data.Units.retired } }, now)
	local restored = roundTrip(retiredOnly)
	check(size(restored.Units) == 2 and restored.Recovery ~= nil, "only one starter grant")
end

function Phase1Contracts.Run(): number
	local count = 0
	local function check(condition: boolean, label: string)
		assert(condition, "Phase 1: " .. label)
		count += 1
	end
	catalog(check)
	lobbyAndReceipt(check)
	encounters(check)
	profiles(check)
	return count
end

return Phase1Contracts
