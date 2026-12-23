--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local PlaceConfig = require(ReplicatedStorage.Shared.PlaceConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local GridPathfinder = require(ReplicatedStorage.Shared.GridPathfinder)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local TowerChapters = require(ReplicatedStorage.Shared.TowerChapters)
local ConsumableService = require(script.Parent.Parent.Data.ConsumableService)
local GameplayAnalytics = require(script.Parent.Parent.Data.GameplayAnalytics)
local BossPatterns = require(script.Parent.Parent.Combat.BossPatterns)
local ArenaThemeBuilder = require(script.Parent.ArenaThemeBuilder)
local MatchTeleportService = require(script.Parent.MatchTeleportService)

type TowerPhase = "Placement" | "Combat" | "EventChoice" | "RewardChest" | "Ended"

type EventOptionSpec = {
	OptionId: string,
	Label: string,
	Subtext: string?,
	TowerCoinCost: number?,
	GemCost: number?,
}

type TowerSession = {
	Player: Player,
	SlotIndex: number,
	ArenaId: string,
	ArenaOrigin: Vector3,
	Floor: number,
	RoomType: Types.TowerRoomType,
	Phase: TowerPhase,
	ObstacleLayoutId: string,
	Obstacles: { Types.TowerObstacle },
	Placements: { [string]: Types.TowerTileCoord }, -- [UnitGUID] = { Row, Col }
	RunBuffs: Types.TowerRunBuffs,
	ActiveEventId: string?,
	ActiveEventOptions: { EventOptionSpec }?,
	ActiveEventMeta: { [string]: any }?,
	EnemyUIDs: { string },
	EnemyMeta: { [string]: { EnemyId: string, Name: string, Series: Types.AnimeSeries } },
	BattleDeadlineClock: number?,
	BattleModifierKind: string?, -- "Normal" | "TreasureChallenge" | "Mimic" | "SuddenDeath" | "SpeedBlitz" | "MirrorDuel" | "LoneWolf"
	PendingRewardMultiplier: number,
	TotalCoinEarned: number,
	TotalGemsEarned: number,
	LastChestSummary: { [string]: any }?,
	LastChapterMechanicClock: number?,
	FloorSettled: boolean?,
	AttemptSeq: number?,
	Ended: boolean,
}

local MAX_FLOOR = GameConfig.Tower.MaxFloor
local STORY_MAX_FLOOR = TowerChapters.STORY_MAX_FLOOR
local BOSS_INTERVAL = GameConfig.Tower.BossInterval
local GRID_ROWS = GameConfig.Tower.Grid.Rows
local GRID_COLS = GameConfig.Tower.Grid.Cols
local PLAYER_MAX_COL = GameConfig.Tower.Grid.PlayerMaxCol
local SYNC_INTERVAL = 0.25

type EnemyPools = { [Types.AnimeSeries]: { string } }
local ENEMY_POOL_BY_SERIES = GameConfig.Tower.BuildEnemyPools()
local TowerService = {}

local function validReward(n: number): boolean
	return Remotes.Validators.IsNumber(n) and n >= 0 and n % 1 == 0
end

local function validBoss(floor: number, boss: Types.TowerBoss?): boolean
	if type(boss) ~= "table" then
		return false
	end
	local series = GameConfig.SeriesOrder[floor / BOSS_INTERVAL]
	local info = GameConfig.SeriesInfo[boss.Series]
	local drop = GameConfig.Units[boss.SecretDropUnitId]
	return info ~= nil and boss.Series == series
		and Remotes.Validators.IsNonEmptyString(boss.Name, 80)
		and boss.BossId == "Boss_" .. string.gsub(boss.Name, " ", "")
		and typeof(boss.Color) == "Color3" and boss.Color == info.Color
		and validReward(boss.BonusTowerCoin) and validReward(boss.BonusGems)
		and validReward(boss.EvoMaterialCount)
		and (boss.EvoMaterial == "SaiyanCore" or boss.EvoMaterial == "HakiCrystal" or boss.EvoMaterial == "CursedFinger")
		and drop ~= nil and drop.Id == boss.SecretDropUnitId and drop.Rarity == "Secret"
		and drop.IsBaseIndexUnit and not drop.IsEvolvedForm
		and Remotes.Validators.IsNumber(boss.SecretDropChance)
		and boss.SecretDropChance >= 0 and boss.SecretDropChance <= 1
end

local function validPool(series: Types.AnimeSeries, pool: { string }?): boolean
	if type(pool) ~= "table" or #pool == 0 then
		return false
	end
	for index = 1, #pool do
		local id = pool[index]
		local def = GameConfig.Units[id]
		if not def or def.Id ~= id or not def.IsBaseIndexUnit or def.IsEvolvedForm or def.Series ~= series
			or not Remotes.Validators.IsNonEmptyString(def.Name, 80) or (index > 1 and pool[index - 1] >= id) then
			return false
		end
	end
	return true
end

function TowerService.ValidateConfig(order: { Types.AnimeSeries }, pools: EnemyPools, bosses: { [number]: Types.TowerBoss }): boolean
	if #order ~= 4 or #GameConfig.Tower.Events == 0 or #GameConfig.Tower.ObstacleLayouts == 0 then
		return false
	end
	local seen: { [Types.AnimeSeries]: boolean } = {}
	for index = 1, #order do
		local series = order[index]
		local floor = index * BOSS_INTERVAL
		if seen[series] or not validPool(series, pools[series]) or not validBoss(floor, bosses[floor]) then
			return false
		end
		seen[series] = true
	end
	return true
end

local servicesRef: Types.ServiceRegistry? = nil
local towerSyncEvent: RemoteEvent? = nil
local activeSessions: { [Player]: TowerSession } = {}
local occupiedSlots: { [number]: Player } = {}
local rng = Random.new()

local function getServices(): Types.ServiceRegistry
	assert(servicesRef ~= nil, "[TowerService] Init(services) must be called")
	return servicesRef :: Types.ServiceRegistry
end

local function makeDefaultRunBuffs(): Types.TowerRunBuffs
	return {
		DamagePct = 0,
		SpeedPct = 0,
		CritRateBonus = 0,
		MaxHPPct = 0,
		CoinDropPct = 0,
		HyperchargeRemainingFloors = 0,
		SiegeBreakerRemainingFloors = 0,
		TempSoulLevels = 0,
		PhantomAllyUnitId = nil,
		PhantomAllyRemainingFloors = 0,
		CurseEnemyHPPct = 0,
		CurseBlockedTiles = 0,
		CurseRemainingFloors = 0,
		MaxPlacementOverride = nil,
		ArcaneTiles = nil,
	}
end

local function acquireArenaSlot(player: Player): number
	for idx = 1, 12 do
		if not occupiedSlots[idx] or occupiedSlots[idx] == player or occupiedSlots[idx].Parent ~= Players then
			occupiedSlots[idx] = player
			return idx
		end
	end
	return 1
end

local function releaseArenaSlot(player: Player, slotIndex: number)
	if occupiedSlots[slotIndex] == player then
		occupiedSlots[slotIndex] = nil
	end
end

local function getArenaOriginForSlot(slotIndex: number): Vector3
	if PlaceConfig.IsCombatServer() then
		return Vector3.new(0, 0, 0)
	end
	if ArenaThemeBuilder.HasAtelierTemplates() then
		return Vector3.new(-4000, 5, (slotIndex - 1) * PlaceConfig.ARENA_TEMPLATE_SPACING)
	end
	return Vector3.new(-1500, 5, (slotIndex - 1) * 160)
end

local function ensureArenaPlatformAndObstacles(session: TowerSession)
	local arenasFolder = Workspace:FindFirstChild("TowerArenas") :: Folder?
	if not arenasFolder then
		local f = Instance.new("Folder")
		f.Name = "TowerArenas"
		f.Parent = Workspace
		arenasFolder = f
	end
	local chapter = TowerChapters.GetChapterForFloor(session.Floor)
	ArenaThemeBuilder.Build(arenasFolder :: Folder, session.ArenaId, session.ArenaOrigin, chapter.ArenaThemeId, session.Obstacles)
end

local function cleanupArenaModel(arenaId: string)
	local folder = Workspace:FindFirstChild("TowerArenas")
	if folder then
		local m = folder:FindFirstChild(arenaId)
		if m then
			m:Destroy()
		end
	end
end

local function pivotPlayer(player: Player, pos: Vector3)
	local char = player.Character
	if char and char.PrimaryPart then
		char:PivotTo(CFrame.new(pos))
	elseif char then
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			hrp.CFrame = CFrame.new(pos)
		end
	end
end

local function isCellObstacle(obstacles: { Types.TowerObstacle }, row: number, col: number): boolean
	for _, obs in ipairs(obstacles) do
		if obs.Row == row and obs.Col == col then
			return true
		end
	end
	return false
end

local function findNearestOpenPlayerCell(
	obstacles: { Types.TowerObstacle },
	usedCells: { [string]: boolean },
	prefRow: number,
	prefCol: number
): (number?, number?)
	local pRow = math.clamp(prefRow, 1, GRID_ROWS)
	local pCol = math.clamp(prefCol, 1, PLAYER_MAX_COL)
	local prefKey = GridPathfinder.CellKey(pRow, pCol)
	if (not isCellObstacle(obstacles, pRow, pCol)) and (not usedCells[prefKey]) then
		return pRow, pCol
	end
	for col = PLAYER_MAX_COL, 1, -1 do
		for row = 1, GRID_ROWS do
			local k = GridPathfinder.CellKey(row, col)
			if (not isCellObstacle(obstacles, row, col)) and (not usedCells[k]) then
				return row, col
			end
		end
	end
	return nil, nil
end

local function getMaxPlaceableCount(player: Player, session: TowerSession): number
	local services = getServices()
	local baseMax = services.InventoryService.GetMaxSquadSlots(player)
	if session.RunBuffs.MaxPlacementOverride then
		return math.min(baseMax, session.RunBuffs.MaxPlacementOverride)
	end
	return baseMax
end

local function applySavedFormationToSession(player: Player, session: TowerSession)
	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return
	end

	local maxAllowed = getMaxPlaceableCount(player, session)
	local placements: { [string]: Types.TowerTileCoord } = {}
	local usedCells: { [string]: boolean } = {}
	local count = 0

	local defaultCoords = {
		{ Row = 2, Col = 4 },
		{ Row = 5, Col = 4 },
		{ Row = 3, Col = 2 },
		{ Row = 4, Col = 2 },
		{ Row = 3, Col = 4 },
	}

	for idx, unitGUID in ipairs(profile.ActiveSquad) do
		if count >= maxAllowed then
			break
		end
		if profile.Units[unitGUID] then
			local saved = if profile.TowerFormation then profile.TowerFormation[unitGUID] else nil
			local defCoord = defaultCoords[math.min(idx, #defaultCoords)]
			local r, c = findNearestOpenPlayerCell(
				session.Obstacles,
				usedCells,
				if saved then saved.Row else defCoord.Row,
				if saved then saved.Col else defCoord.Col
			)
			if r and c then
				placements[unitGUID] = { Row = r, Col = c }
				usedCells[GridPathfinder.CellKey(r, c)] = true
				count += 1
			end
		end
	end

	session.Placements = placements
end

local function buildCustomSquadAndPositions(
	player: Player,
	session: TowerSession
): ({ [string]: Vector3 }, { Types.UnitInstance }, { [string]: { DmgPct: number, HPPct: number } })
	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	local posMap: { [string]: Vector3 } = {}
	local units: { Types.UnitInstance } = {}
	local arcaneBonuses: { [string]: { DmgPct: number, HPPct: number } } = {}

	if not profile then
		return posMap, units, arcaneBonuses
	end

	local arcaneLookup: { [string]: string } = {}
	if session.RunBuffs.ArcaneTiles then
		for _, at in ipairs(session.RunBuffs.ArcaneTiles) do
			arcaneLookup[GridPathfinder.CellKey(at.Row, at.Col)] = at.BuffType
		end
	end

	for unitGUID, coord in pairs(session.Placements) do
		local unitInst = profile.Units[unitGUID]
		if unitInst then
			table.insert(units, unitInst)
			posMap[unitGUID] = GridPathfinder.GridToWorld(session.ArenaOrigin, coord.Row, coord.Col)
			local arcaneType = arcaneLookup[GridPathfinder.CellKey(coord.Row, coord.Col)]
			if arcaneType == "Damage" then
				arcaneBonuses[unitGUID] = { DmgPct = 0.60, HPPct = 0 }
			elseif arcaneType == "Vitality" then
				arcaneBonuses[unitGUID] = { DmgPct = 0, HPPct = 0.50 }
			end
		end
	end

	-- Phantom Ally temporary unit (+1 slot)
	if session.RunBuffs.PhantomAllyUnitId and session.RunBuffs.PhantomAllyRemainingFloors > 0 then
		local usedCells: { [string]: boolean } = {}
		for _, c in pairs(session.Placements) do
			usedCells[GridPathfinder.CellKey(c.Row, c.Col)] = true
		end
		local pr, pc = findNearestOpenPlayerCell(session.Obstacles, usedCells, 3, 4)
		if pr and pc then
			local phantomGUID = "Phantom_" .. session.RunBuffs.PhantomAllyUnitId
			local phantom: Types.UnitInstance = {
				GUID = phantomGUID,
				UnitId = session.RunBuffs.PhantomAllyUnitId,
				Potential = "S",
				StatRanks = { Damage = "A", HP = "A", Speed = "A" },
				IsEvolved = false,
				IsLocked = true,
				EquippedGear = {},
				ObtainedAt = os.time(),
			}
			table.insert(units, phantom)
			posMap[phantomGUID] = GridPathfinder.GridToWorld(session.ArenaOrigin, pr, pc)
		end
	end

	return posMap, units, arcaneBonuses
end

local function syncSquadPreviewToCombat(player: Player, session: TowerSession)
	local services = getServices()
	local posMap, units, arcaneBonuses = buildCustomSquadAndPositions(player, session)
	local extraDmg = session.RunBuffs.DamagePct + (if session.BattleModifierKind == "SuddenDeath" then 1.0 else 0)
	local attacksPerSkill = if session.RunBuffs.HyperchargeRemainingFloors > 0 then 4 else 8
	local ignoreObstacles = session.RunBuffs.SiegeBreakerRemainingFloors > 0
	local aoeMult = if session.RunBuffs.SiegeBreakerRemainingFloors > 0 then 1.25 else 1.0

	services.CombatService.SetTowerCombatModifiers(player, {
		RunDamagePct = extraDmg,
		RunHPPct = session.RunBuffs.MaxHPPct,
		RunSpeedPct = session.RunBuffs.SpeedPct,
		RunCritBonus = session.RunBuffs.CritRateBonus,
		TempSoulLevels = session.RunBuffs.TempSoulLevels,
		AttacksPerSkill = attacksPerSkill,
		IgnoreObstacles = ignoreObstacles,
		RunAoEMult = aoeMult,
		UnitArcaneBonuses = arcaneBonuses,
	})
	services.CombatService.RebuildSquadRuntime(
		player,
		posMap,
		units,
		session.Obstacles,
		session.ArenaOrigin,
		session.RunBuffs.TempSoulLevels
	)
end

type EnemyMeta = { EnemyId: string, Name: string, Series: Types.AnimeSeries }
type Encounter = {
	Floor: number,
	RoomType: Types.TowerRoomType,
	ArenaId: string,
	ArenaOrigin: Vector3,
	Obstacles: { Types.TowerObstacle },
}

function TowerService.SpawnEncounter(
	room: Encounter,
	customKind: string?,
	curseHP: number,
	mirrors: { string },
	pools: EnemyPools,
	spawnEnemy: typeof(getServices().EnemyAIService.SpawnCustomEnemy),
	clearEnemies: (string) -> ()
): ({ string }?, { [string]: EnemyMeta }?)
	local floor, roomType = room.Floor, room.RoomType
	local order = GameConfig.SeriesOrder
	if #order == 0 or not Remotes.Validators.IsPositiveInt(floor, MAX_FLOOR)
		or (floor % BOSS_INTERVAL == 0) ~= (roomType == "Boss") then
		return nil, nil
	end
	local series = order[math.floor((floor - 1) / 5) % #order + 1]
	local pool = pools[series]
	local boss = if roomType == "Boss" then GameConfig.Tower.Bosses[floor] else nil
	if not validPool(series, pool) or (roomType == "Boss" and (customKind ~= nil or not validBoss(floor, boss))) then
		return nil, nil
	end
	local hp, damage, count = GameConfig.Tower.GetFloorEnemyStats(floor, roomType)
	if curseHP > 0 then
		hp = math.floor(hp * (1 + curseHP))
	end
	local speed = if boss then 13 else 15
	local mirror = customKind == "MirrorDuel" and #mirrors > 0
	if mirror then
		hp, damage, count, speed = hp * 1.25, damage * 1.15, #mirrors, 17
	elseif customKind == "SuddenDeath" then
		damage = math.floor(damage * 2)
	elseif customKind == "SpeedBlitz" then
		hp, count, speed = math.floor(hp * 0.45), 6, 22
	elseif customKind == "Mimic" then
		hp, damage, count = math.floor(hp * 2.2), math.floor(damage * 1.45), 1
	end

	local blocked = GridPathfinder.BuildBlockedMap(room.Obstacles)
	local free: { Vector3 } = {}
	for row = 1, GRID_ROWS do
		for col = PLAYER_MAX_COL + 1, GRID_COLS do
			if not blocked[GridPathfinder.CellKey(row, col)] then
				local pos = GridPathfinder.GridToWorld(room.ArenaOrigin, row, col)
				if boss and row == 3 and col == 8 then
					table.insert(free, 1, pos)
				else
					table.insert(free, pos)
				end
			end
		end
	end
	if count < 1 or count > #free then
		return nil, nil
	end

	local ids: { string } = {}
	local meta: { [string]: EnemyMeta } = {}
	local archetypes = if not boss and not mirror and customKind ~= "Mimic" and customKind ~= "SpeedBlitz"
		then BossPatterns.BuildFloorArchetypes(floor, count, function() return rng:NextNumber() end)
		else nil
	for index = 1, count do
		local enemy: EnemyMeta
		local spawnHP = hp
		local spawnDmg = damage
		local spawnSpeed = speed
		local spawnMeta: Types.EnemySpawnMeta? = nil
		if boss then
			enemy = { EnemyId = boss.BossId, Name = boss.Name, Series = boss.Series }
			local bm: Types.EnemySpawnMeta = { BossFloor = floor, RewardEligible = true }
			spawnMeta = bm
		else
			local id = if mirror then mirrors[index] else pool[rng:NextInteger(1, #pool)]
			local def = GameConfig.Units[id]
			if not def or def.Id ~= id or not GameConfig.SeriesInfo[def.Series] then
				clearEnemies(room.ArenaId)
				return nil, nil
			end
			local name = if mirror then "Mirror " .. def.Name elseif customKind == "Mimic" then "Mimic Chest Guardian" else def.Name
			enemy = { EnemyId = id, Name = name, Series = def.Series }
			if archetypes and archetypes[index] then
				local archId = archetypes[index]
				local archCfg = BossPatterns.GetArchetypeConfig(archId)
				spawnHP = math.floor(hp * archCfg.HPMult + 0.5)
				spawnDmg = math.floor(damage * archCfg.DamageMult + 0.5)
				spawnSpeed = archCfg.MoveSpeed
				local am: Types.EnemySpawnMeta = { Archetype = archId, Armor = archCfg.Armor, RewardEligible = true }
				spawnMeta = am
			end
		end
		local cell = if boss then 1 else rng:NextInteger(1, #free)
		local position = free[cell]
		free[cell] = free[#free]
		table.remove(free)
		local ok, uid = pcall(spawnEnemy, room.ArenaId, enemy.EnemyId, position, spawnHP, spawnDmg, enemy.Series,
			boss ~= nil or customKind == "Mimic", spawnSpeed, spawnMeta)
		if not ok or type(uid) ~= "string" or uid == "" or meta[uid] then
			clearEnemies(room.ArenaId)
			return nil, nil
		end
		table.insert(ids, uid)
		meta[uid] = enemy
	end
	return ids, meta
end

local function spawnEnemiesForFloor(session: TowerSession, customKind: string?): boolean
	local services = getServices()
	local enemies = services.EnemyAIService
	enemies.ClearArenaEnemies(session.ArenaId)
	enemies.SetArenaObstacles(session.ArenaId, session.ArenaOrigin, session.Obstacles)
	enemies.SetArenaBattleActive(session.ArenaId, false)
	local mirrors: { string } = {}
	if customKind == "MirrorDuel" then
		local profile = services.ProfileManager.GetProfileData(session.Player)
		if profile then
			for _, guid in profile.ActiveSquad do
				local unit = profile.Units[guid]
				if unit then
					table.insert(mirrors, unit.UnitId)
				end
			end
		end
	end
	local buffs = session.RunBuffs
	local curseHP = if buffs.CurseRemainingFloors > 0 then buffs.CurseEnemyHPPct else 0

	-- Story Chapter Mini-Boss (F5/15/25) & Chapter Boss (F10/20/30) encounter spawner
	local storyBoss = if session.RoomType == "Boss" and customKind == nil
		then TowerChapters.GetBossSpecForFloor(session.Floor)
		else nil
	if storyBoss then
		local hp, damage = GameConfig.Tower.GetFloorEnemyStats(session.Floor, "Boss")
		if storyBoss.IsMiniBoss then
			hp = math.floor(hp * 0.72 + 0.5)
			damage = math.floor(damage * 0.85 + 0.5)
		end
		if curseHP > 0 then
			hp = math.floor(hp * (1 + curseHP))
		end
		local pos = GridPathfinder.GridToWorld(session.ArenaOrigin, 3, 8)
		local okSpawn, uid = pcall(
			enemies.SpawnCustomEnemy,
			session.ArenaId,
			storyBoss.EnemyModelId,
			pos,
			hp,
			damage,
			storyBoss.Series,
			true,
			13,
			{ BossFloor = storyBoss.PatternFloor, RewardEligible = true }
		)
		if not okSpawn or type(uid) ~= "string" or uid == "" then
			enemies.ClearArenaEnemies(session.ArenaId)
			return false
		end
		session.EnemyUIDs = { uid }
		session.EnemyMeta = {
			[uid] = { EnemyId = storyBoss.BossId, Name = storyBoss.Name, Series = storyBoss.Series },
		}
		session.BattleModifierKind = "Normal"
		return true
	end

	local ids, meta = TowerService.SpawnEncounter(session, customKind, curseHP, mirrors, ENEMY_POOL_BY_SERIES,
		enemies.SpawnCustomEnemy, enemies.ClearArenaEnemies)
	if not ids or not meta then
		return false
	end
	session.EnemyUIDs = ids
	session.EnemyMeta = meta
	session.BattleModifierKind = customKind or "Normal"
	return true
end

local function rollRandomRoomType(floor: number): Types.TowerRoomType
	if TowerChapters.GetBossSpecForFloor(floor) ~= nil or floor % BOSS_INTERVAL == 0 then
		return "Boss"
	end
	if floor == 1 or floor == 11 or floor == 21 then
		return "Monster"
	end
	local w = GameConfig.Tower.RoomWeights
	local total = w.Monster + w.Event + w.TreasureChallenge
	local roll = rng:NextNumber(0, total)
	if roll < w.Monster then
		return "Monster"
	elseif roll < (w.Monster + w.Event) then
		return "Event"
	else
		return "TreasureChallenge"
	end
end

local function pickRandomObstacleLayout(): (string, { Types.TowerObstacle })
	local layouts = GameConfig.Tower.ObstacleLayouts
	local picked = layouts[rng:NextInteger(1, #layouts)]
	local cells: { Types.TowerObstacle } = {}
	for _, cell in ipairs(picked.Cells) do
		table.insert(cells, { Row = cell.Row, Col = cell.Col, Kind = picked.Id })
	end
	return picked.Id, cells
end

local function setupEventEncounter(session: TowerSession)
	local events = GameConfig.Tower.Events
	local chapter = TowerChapters.GetChapterForFloor(session.Floor)
	local picked = events[rng:NextInteger(1, #events)]
	if chapter and #chapter.EventPool > 0 then
		local wantedId = chapter.EventPool[rng:NextInteger(1, #chapter.EventPool)]
		for _, ev in ipairs(events) do
			if ev.Id == wantedId then
				picked = ev
				break
			end
		end
	end
	session.ActiveEventId = picked.Id
	local eventMeta: { [string]: any } = {
		Name = picked.Name,
		Category = picked.Category,
		Description = picked.Description,
	}
	session.ActiveEventMeta = eventMeta

	local f = session.Floor
	local baseCoin = select(1, GameConfig.Tower.GetFloorClearRewards(f, "Monster"))
	local tier = if f >= 41 then 3 elseif f >= 21 then 2 else 1
	local tierCfg = GameConfig.Forge.MaterialTiers[tier]

	if picked.Id == "BlessingShrine" then
		session.ActiveEventOptions = {
			{ OptionId = "Dmg", Label = "+30% Squad Damage", Subtext = "Lasts entire Tower climb" },
			{ OptionId = "Spd", Label = "+25% Attack Speed", Subtext = "Lasts entire Tower climb" },
			{ OptionId = "Crit", Label = "+20% Crit Rate", Subtext = "Lasts entire Tower climb" },
		}
	elseif picked.Id == "ArcaneGridTiles" then
		session.ActiveEventOptions = {
			{ OptionId = "Accept", Label = "Imbue 2 Grid Tiles", Subtext = "+60% DMG & +50% HP runes on next floor" },
		}
	elseif picked.Id == "PhantomAlly" then
		local mythics = { "Goku", "Gojo", "Aizen", "Muzan" }
		local allyId = mythics[rng:NextInteger(1, #mythics)]
		eventMeta.AllyId = allyId
		local allyDef = GameConfig.Units[allyId]
		session.ActiveEventOptions = {
			{ OptionId = "Recruit", Label = "Recruit " .. (if allyDef then allyDef.Name else allyId), Subtext = "+1 Extra Squad Slot for 3 floors" },
		}
	elseif picked.Id == "HyperchargeSeal" then
		session.ActiveEventOptions = {
			{ OptionId = "Activate", Label = "Break Skill Seal", Subtext = "2x Faster Ultimates for 3 floors" },
		}
	elseif picked.Id == "SiegeBreaker" then
		session.ActiveEventOptions = {
			{ OptionId = "Activate", Label = "Claim Siege Breaker", Subtext = "Attack over obstacles & +25% AoE for 5 floors" },
		}
	elseif picked.Id == "WanderingMerchant" then
		local buffCost = math.floor(baseCoin * 1.4)
		local oreCost = math.floor(baseCoin * 1.6)
		local gemCost = math.floor(baseCoin * 2.4)
		session.ActiveEventOptions = {
			{ OptionId = "BuyBuff", Label = "Scroll of Fury (+35% DMG)", Subtext = string.format("Cost: %d TowerCoin", buffCost), TowerCoinCost = buffCost },
			{ OptionId = "BuyOres", Label = string.format("12x %s", tierCfg.PrimaryOre), Subtext = string.format("Cost: %d TowerCoin", oreCost), TowerCoinCost = oreCost },
			{ OptionId = "BuyGems", Label = "+45 Gems Pouch", Subtext = string.format("Cost: %d TowerCoin", gemCost), TowerCoinCost = gemCost },
			{ OptionId = "Leave", Label = "Leave Merchant", Subtext = "Proceed to next floor" },
		}
	elseif picked.Id == "HiddenCrystalVein" then
		session.ActiveEventOptions = {
			{ OptionId = "Harvest", Label = string.format("Harvest %s & %s", tierCfg.PrimaryOre, tierCfg.SecondaryOre), Subtext = "Free Ore + TowerCoin haul" },
		}
	elseif picked.Id == "MysteryVault" then
		session.ActiveEventOptions = {
			{ OptionId = "Copper", Label = "Copper Chest", Subtext = "Guaranteed safe TowerCoin" },
			{ OptionId = "Silver", Label = "Silver Chest", Subtext = "Mine Ores + Iron Hammer" },
			{ OptionId = "Gold", Label = "Gold Chest", Subtext = "High Gems chance (or Guardian trap!)" },
		}
	elseif picked.Id == "NomadBlacksmith" then
		session.ActiveEventOptions = {
			{ OptionId = "FreeEnhance", Label = "Free +1 Enhance (Up to +7)", Subtext = "100% success on equipped Weapon/Necklace" },
			{ OptionId = "TakeOres", Label = "Take Forging Ores", Subtext = string.format("10x %s + TowerCoin", tierCfg.PrimaryOre) },
		}
	elseif picked.Id == "CoinFountain" then
		local tossCost = math.floor(baseCoin * 1.2)
		session.ActiveEventOptions = {
			{ OptionId = "Toss", Label = "Toss TowerCoin", Subtext = string.format("Cost %d -> Win 2.5x Coin, Gems, or Buff", tossCost), TowerCoinCost = tossCost },
			{ OptionId = "Skip", Label = "Walk Past", Subtext = "Keep your coins" },
		}
	elseif picked.Id == "CursedAltar" then
		session.ActiveEventOptions = {
			{ OptionId = "AcceptCurse", Label = "Accept +35% Enemy HP (3 Floors)", Subtext = "Gain +65 Gems & +45% Run Damage" },
			{ OptionId = "Decline", Label = "Refuse Altar", Subtext = "Advance safely" },
		}
	elseif picked.Id == "MimicAmbush" then
		session.ActiveEventOptions = {
			{ OptionId = "FightMimic", Label = "Open Suspicious Chest!", Subtext = "Fight Mimic Guardian for 2x Treasure Loot" },
		}
	elseif picked.Id == "SuddenDeath" then
		session.ActiveEventOptions = {
			{ OptionId = "FightSudden", Label = "Enter 20s Sudden Death", Subtext = "Both sides +100% DMG — Win for huge Gems" },
			{ OptionId = "Decline", Label = "Decline Duel", Subtext = "Advance safely" },
		}
	elseif picked.Id == "WheelOfFate" then
		session.ActiveEventOptions = {
			{ OptionId = "Spin", Label = "Spin Wheel of Fate", Subtext = "Free spin: Gems, Coin, Ores, or Elite Duel" },
		}
	elseif picked.Id == "PactOfGreed" then
		session.ActiveEventOptions = {
			{ OptionId = "SignPact", Label = "Sign Pact (-25% HP for 3 Floors)", Subtext = "Gain +150% TowerCoin drops!" },
			{ OptionId = "Decline", Label = "Refuse Pact", Subtext = "Advance safely" },
		}
	elseif picked.Id == "RiftSummonGate" then
		local riftCost = math.floor(baseCoin * 2.0)
		session.ActiveEventOptions = {
			{ OptionId = "OpenCoin", Label = "Channel Rift (TowerCoin)", Subtext = string.format("Cost %d — Chance for Secret/Epic Unit!", riftCost), TowerCoinCost = riftCost },
			{ OptionId = "OpenGems", Label = "Channel Rift (40 Gems)", Subtext = "Higher chance at Mythical/Secret!", GemCost = 40 },
			{ OptionId = "Leave", Label = "Close Rift", Subtext = "Advance safely" },
		}
	elseif picked.Id == "MirrorDuel" then
		session.ActiveEventOptions = {
			{ OptionId = "FightMirror", Label = "Challenge Mirror Squad", Subtext = "Defeat your clones for Gems & Evo Core" },
			{ OptionId = "Skip", Label = "Avoid Mirror", Subtext = "Advance safely" },
		}
	elseif picked.Id == "SpeedBlitz" then
		session.ActiveEventOptions = {
			{ OptionId = "StartBlitz", Label = "Start 15s Speed Blitz", Subtext = "Clear 6 fast mobs in 15s for Gems + Coin" },
			{ OptionId = "Skip", Label = "Skip Blitz", Subtext = "Advance safely" },
		}
	elseif picked.Id == "SoulEcho" then
		session.ActiveEventOptions = {
			{ OptionId = "Absorb", Label = "Absorb Soul Echo", Subtext = "+10 Temporary Soul Tower Levels for this run!" },
		}
	elseif picked.Id == "LoneWolfTrial" then
		session.ActiveEventOptions = {
			{ OptionId = "AcceptLone", Label = "Accept Lone Wolf (Next Floor: Max 2 Units)", Subtext = "3x TowerCoin & Gems on next clear" },
			{ OptionId = "SafeCoin", Label = "Take Safe Tribute", Subtext = "Small TowerCoin reward & advance" },
		}
	end
end

local function pushTowerSync(session: TowerSession)
	if not towerSyncEvent or session.Player.Parent ~= Players then
		return
	end
	local chapter = TowerChapters.GetChapterForFloor(session.Floor)
	local storyBeat = TowerChapters.GetStoryBeatForFloor(session.Floor)
	local bossSpec = TowerChapters.GetBossSpecForFloor(session.Floor)
	local mechCd = chapter.Mechanic.CooldownSec
	local readyIn = if session.LastChapterMechanicClock
		then math.max(0, (session.LastChapterMechanicClock + mechCd) - os.clock())
		else 0
	local profile = getServices().ProfileManager.GetProfileData(session.Player)
	towerSyncEvent:FireClient(session.Player, {
		InTower = not session.Ended,
		Floor = session.Floor,
		MaxFloor = STORY_MAX_FLOOR,
		RoomType = session.RoomType,
		IsMiniBoss = if bossSpec then bossSpec.IsMiniBoss else false,
		Phase = session.Phase,
		ArenaId = session.ArenaId,
		ArenaOrigin = session.ArenaOrigin,
		ChapterIndex = chapter.ChapterIndex,
		ChapterName = chapter.Name,
		ChapterSubtitle = chapter.Subtitle,
		ChapterThemeId = chapter.ArenaThemeId,
		ChapterColor = chapter.PrimaryColor,
		StoryBeat = storyBeat,
		ChapterMechanic = {
			Id = chapter.Mechanic.Id,
			Name = chapter.Mechanic.Name,
			ActionLabel = chapter.Mechanic.ActionLabel,
			Description = chapter.Mechanic.Description,
			CooldownSec = mechCd,
			ReadyIn = readyIn,
			AccentColor = chapter.Mechanic.AccentColor,
		},
		BattleDropStock = if profile and profile.BattleDropStock then profile.BattleDropStock else {},
		Obstacles = session.Obstacles,
		Placements = session.Placements,
		MaxPlaceable = getMaxPlaceableCount(session.Player, session),
		RunBuffs = session.RunBuffs,
		ActiveEventId = session.ActiveEventId,
		ActiveEventOptions = session.ActiveEventOptions,
		ActiveEventMeta = session.ActiveEventMeta,
		EnemyMeta = session.EnemyMeta,
		BattleModifierKind = session.BattleModifierKind,
		BattleTimeRemaining = if session.BattleDeadlineClock then math.max(0, session.BattleDeadlineClock - os.clock()) else nil,
		TotalCoinEarned = session.TotalCoinEarned,
		TotalGemsEarned = session.TotalGemsEarned,
		LastChestSummary = session.LastChestSummary,
	})
end

local function loadFloor(session: TowerSession, floorNumber: number): boolean
	if not TowerService.ValidateConfig(GameConfig.SeriesOrder, ENEMY_POOL_BY_SERIES, GameConfig.Tower.Bosses) then
		return false
	end
	table.clear(session.EnemyUIDs)
	table.clear(session.EnemyMeta)
	local services = getServices()
	session.Floor = math.clamp(floorNumber, 1, STORY_MAX_FLOOR)
	session.RoomType = rollRandomRoomType(session.Floor)
	session.ActiveEventId = nil
	session.ActiveEventOptions = nil
	session.ActiveEventMeta = nil
	session.BattleDeadlineClock = nil
	session.LastChapterMechanicClock = nil
	session.LastChestSummary = nil
	session.FloorSettled = false
	session.AttemptSeq = (session.AttemptSeq or 0) + 1

	local layoutId, obs = pickRandomObstacleLayout()
	session.ObstacleLayoutId = layoutId
	session.Obstacles = obs
	ensureArenaPlatformAndObstacles(session)

	-- Reset battle lock
	services.CombatService.SetBattleActive(session.Player, false)
	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, false)

	if session.RoomType == "Event" then
		session.Phase = "EventChoice"
		services.EnemyAIService.ClearArenaEnemies(session.ArenaId)
		setupEventEncounter(session)
		applySavedFormationToSession(session.Player, session)
		syncSquadPreviewToCombat(session.Player, session)
	else
		session.Phase = "Placement"
		applySavedFormationToSession(session.Player, session)
		syncSquadPreviewToCombat(session.Player, session)
		if not spawnEnemiesForFloor(session, nil) then
			return false
		end
	end

	-- Reset LoneWolf override after it applies for 1 floor
	if session.RunBuffs.MaxPlacementOverride and session.RoomType ~= "Event" then
		session.PendingRewardMultiplier = 3.0
	else
		session.PendingRewardMultiplier = 1.0
	end

	pushTowerSync(session)
	return true
end

local function decrementFloorDurations(buffs: Types.TowerRunBuffs)
	if buffs.HyperchargeRemainingFloors > 0 then
		buffs.HyperchargeRemainingFloors -= 1
	end
	if buffs.SiegeBreakerRemainingFloors > 0 then
		buffs.SiegeBreakerRemainingFloors -= 1
	end
	if buffs.PhantomAllyRemainingFloors > 0 then
		buffs.PhantomAllyRemainingFloors -= 1
		if buffs.PhantomAllyRemainingFloors <= 0 then
			buffs.PhantomAllyUnitId = nil
		end
	end
	if buffs.CurseRemainingFloors > 0 then
		buffs.CurseRemainingFloors -= 1
		if buffs.CurseRemainingFloors <= 0 then
			buffs.CurseEnemyHPPct = 0
			buffs.CurseBlockedTiles = 0
		end
	end
	buffs.ArcaneTiles = nil
	buffs.MaxPlacementOverride = nil
end

local function endTowerSession(session: TowerSession, reason: string)
	if session.Ended then
		return
	end
	session.Ended = true
	session.Phase = "Ended"

	local services = getServices()
	local summary = services.CombatService.GetBattleSummary(session.Player)
	if reason == "Defeated" or reason == "TimedOut" or reason == "Retreated" then
		local attemptId = session.ArenaId .. ":" .. session.Floor .. ":" .. (session.AttemptSeq or 0)
		GameplayAnalytics.TowerFloorFail(session.Player, attemptId, session.Floor, session.RoomType, reason, if summary then summary.Duration else 0)
	end
	services.CombatService.SetBattleActive(session.Player, false)
	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, false)
	services.EnemyAIService.ClearArenaEnemies(session.ArenaId)
	services.CombatService.SetPlayerMode(session.Player, "Lobby", "Lobby")
	cleanupArenaModel(session.ArenaId)
	releaseArenaSlot(session.Player, session.SlotIndex)
	activeSessions[session.Player] = nil

	if session.Player.Parent == Players then
		if towerSyncEvent then
			towerSyncEvent:FireClient(session.Player, {
				InTower = false,
				EndedReason = reason,
				BattleSummary = summary,
				Floor = session.Floor,
				TotalCoinEarned = session.TotalCoinEarned,
				TotalGemsEarned = session.TotalGemsEarned,
			})
		end
		if PlaceConfig.ShouldTeleportBackToLobby() then
			MatchTeleportService.MarkCombatMatchFinished()
			if reason == "Retreated" or reason == "FloorUnavailable" then
				MatchTeleportService.ReturnPlayerToLobby(session.Player, "Returning to Lobby...")
			else
				local returningPlayer = session.Player
				task.delay(3.0, function()
					if returningPlayer.Parent == Players then
						MatchTeleportService.ReturnPlayerToLobby(returningPlayer, "Tower run ended — returning to Lobby...")
					end
				end)
			end
		else
			pivotPlayer(session.Player, GameConfig.Lobby.SpawnPosition)
			services.CombatService.RebuildSquadRuntime(session.Player)
		end
	end
end

local function abortFloor(session: TowerSession): { Success: boolean, Message: string }
	endTowerSession(session, "FloorUnavailable")
	return { Success = false, Message = "This Tower encounter is unavailable. Returned to the lobby." }
end

local function startEventEncounter(session: TowerSession, kind: string): boolean
	if not spawnEnemiesForFloor(session, kind) then
		return false
	end
	session.Phase = "Placement"
	session.ActiveEventId = nil
	pushTowerSync(session)
	return true
end

function TowerService.CanAwardEncounter(floor: number, roomType: Types.TowerRoomType,
	ids: { string }, meta: { [string]: EnemyMeta }): boolean
	local storyBoss = TowerChapters.GetBossSpecForFloor(floor)
	if #ids == 0 then
		return false
	end
	if roomType == "Boss" then
		if storyBoss == nil and floor % BOSS_INTERVAL ~= 0 then
			return false
		end
	elseif floor % BOSS_INTERVAL == 0 then
		return false
	end
	for _, uid in ids do
		if not meta[uid] then
			return false
		end
	end
	if roomType == "Boss" then
		if storyBoss and #ids == 1 and meta[ids[1]].EnemyId == storyBoss.BossId then
			return true
		end
		local boss = GameConfig.Tower.Bosses[floor]
		return #ids == 1 and validBoss(floor, boss) and meta[ids[1]].EnemyId == boss.BossId
	end
	return true
end

local function grantFloorVictoryChest(session: TowerSession)
	if session.FloorSettled or session.Phase ~= "Combat" or not TowerService.CanAwardEncounter(session.Floor, session.RoomType, session.EnemyUIDs, session.EnemyMeta) then
		if not session.FloorSettled then
			abortFloor(session)
		end
		return
	end
	session.FloorSettled = true
	local services = getServices()
	local player = session.Player
	local floor = session.Floor
	local roomType = session.RoomType
	local modKind = session.BattleModifierKind or "Normal"

	local baseCoin, baseGems = GameConfig.Tower.GetFloorClearRewards(floor, roomType)
	if modKind == "Mimic" then
		baseCoin *= 2
		baseGems = (baseGems * 2) + 25
	elseif modKind == "SuddenDeath" or modKind == "SpeedBlitz" or modKind == "MirrorDuel" then
		baseGems += 35 + math.floor(floor * 0.8)
	end

	local mult = session.PendingRewardMultiplier or 1.0
	local profile = services.ProfileManager.GetProfileData(player)
	local achCoinPct = if profile then StatCalculator.GetAchievementBonuses(profile).TowerCoinPct else 0
	local coinPotionBonus = if profile then ConsumableService.GetActiveCoinBonus(profile) else 0
	local rewardBonus = services.CombatService.GetFloorRewardModifier(player)
	local summary = services.CombatService.GetBattleSummary(player)

	local finalCoin = math.floor(baseCoin * mult * (1 + session.RunBuffs.CoinDropPct + achCoinPct + coinPotionBonus + rewardBonus) + 0.5)
	local finalGems = math.floor(baseGems * mult + 0.5)

	local droppedMatId: string? = nil
	local droppedMatCount = 0
	local droppedTraitShards = 0
	local droppedTraitDust = 0
	local firstClearSummary: { [string]: any }? = nil
	local droppedSecretId: string? = nil
	local unlockedCheckpoint: number? = nil
	local unlockedMineZone: number? = nil
	local consumableDrops: { { ItemId: string, Count: number } } = {}
	local relicGUID: string? = nil
	local relicEquipId: string? = nil
	local convertedMaterialCount = 0
	local completedTutorialNow = false
	local currentCoin = 0
	local currentGems = 0

	-- Precompute deterministic Boss consumable & Relic drop rolls outside mutator.
	local bossRelicRoll = rng:NextNumber()
	local bossRelicPick = rng:NextInteger(1, 2)
	local secretRoll = rng:NextNumber()
	local dustRoll = rng:NextInteger(1, 3)

	local committed = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		data.Currencies.TowerCoin = (data.Currencies.TowerCoin or 0) + finalCoin
		data.Currencies.Gems = (data.Currencies.Gems or 0) + finalGems

		if floor > (data.HighestTowerFloor or 0) then
			data.HighestTowerFloor = floor
		end
		if floor >= 1 and not data.CompletedTutorial then
			data.CompletedTutorial = true
			completedTutorialNow = true
		end

		local storyBoss = if roomType == "Boss" then TowerChapters.GetBossSpecForFloor(floor) else nil
		local legacyBoss = if roomType == "Boss" then GameConfig.Tower.Bosses[floor] else nil
		if roomType == "Boss" and (storyBoss or legacyBoss) then
			local bonusCoin = if storyBoss then storyBoss.BonusTowerCoin else (legacyBoss :: Types.TowerBoss).BonusTowerCoin
			local bonusGems = if storyBoss then storyBoss.BonusGems else (legacyBoss :: Types.TowerBoss).BonusGems
			local evoMat = if storyBoss then storyBoss.EvoMaterial else (legacyBoss :: Types.TowerBoss).EvoMaterial
			local evoCount = if storyBoss then storyBoss.EvoMaterialCount else (legacyBoss :: Types.TowerBoss).EvoMaterialCount
			local secretUnitId = if storyBoss then storyBoss.SecretDropUnitId else (legacyBoss :: Types.TowerBoss).SecretDropUnitId
			local secretChance = if storyBoss then storyBoss.SecretDropChance else (legacyBoss :: Types.TowerBoss).SecretDropChance
			local relicFloor = if storyBoss then storyBoss.PatternFloor else floor

			finalCoin += bonusCoin
			finalGems += bonusGems
			data.Currencies.TowerCoin += bonusCoin
			data.Currencies.Gems += bonusGems
			droppedMatId = evoMat
			droppedMatCount = evoCount
			data.Materials[evoMat] = (data.Materials[evoMat] or 0) + evoCount

			if storyBoss and storyBoss.TraitShardDrop > 0 then
				droppedTraitShards += storyBoss.TraitShardDrop
				data.Materials.TraitShard = (data.Materials.TraitShard or 0) + storyBoss.TraitShardDrop
			end
			droppedTraitDust = 2 + math.floor(floor / 10)
			data.Materials.TraitDust = (data.Materials.TraitDust or 0) + droppedTraitDust

			for _, drop in EquipmentCatalog.GetBossConsumableDrops(relicFloor) do
				data.Materials[drop.ItemId] = (data.Materials[drop.ItemId] or 0) + drop.Count
				table.insert(consumableDrops, { ItemId = drop.ItemId, Count = drop.Count })
			end

			local relicCfg = EquipmentCatalog.GetBossRelicDropConfig(relicFloor)
			if relicCfg and bossRelicRoll < relicCfg.Chance then
				local chosenRelicId = relicCfg.RelicIds[math.min(bossRelicPick, #relicCfg.RelicIds)]
				local tmpl = EquipmentCatalog.GetItem(chosenRelicId)
				local equipCount = 0
				for _ in pairs(data.Equipments) do
					equipCount += 1
				end
				if tmpl and equipCount < services.InventoryService.GetMaxEquipCapacity(player) then
					local newGUID = HttpService:GenerateGUID(false)
					data.Equipments[newGUID] = {
						GUID = newGUID,
						EquipId = tmpl.EquipId,
						Slot = "Relic",
						Tier = tmpl.Tier,
						EnhanceLevel = 0,
						BonusStatValue = tmpl.BaseStat,
						SpecialEffectId = nil,
						IsLocked = false,
						EquippedByUnitGUID = nil,
					}
					relicGUID = newGUID
					relicEquipId = tmpl.EquipId
				else
					data.Materials[evoMat] = (data.Materials[evoMat] or 0) + 1
					convertedMaterialCount += 1
				end
			end

			local unitCount = 0
			for _ in pairs(data.Units) do
				unitCount += 1
			end
			if secretRoll < secretChance and unitCount < services.InventoryService.GetMaxUnitCapacity(player) then
				local secretDef = GameConfig.Units[secretUnitId]
				if secretDef then
					local secretUnit: Types.UnitInstance = {
						GUID = HttpService:GenerateGUID(false),
						UnitId = secretDef.Id,
						Potential = "A",
						StatRanks = { Damage = "A", HP = "A", Speed = "A" },
						IsEvolved = false,
						IsLocked = true,
						EquippedGear = {},
						ObtainedAt = os.time(),
					}
					data.Units[secretUnit.GUID] = secretUnit
					data.DiscoveredIndex[secretDef.Id] = true
					droppedSecretId = secretDef.Name
				end
			end

			-- Unlock next Chapter checkpoint on Chapter Boss clear (F10 -> 11, F20 -> 21)
			if storyBoss and not storyBoss.IsMiniBoss then
				local ch = TowerChapters.GetChapterForFloor(floor)
				if not data.CompletedTowerChapters then
					data.CompletedTowerChapters = {}
				end
				(data.CompletedTowerChapters :: { [number]: boolean })[ch.ChapterIndex] = true
				local nextCP = floor + 1
				if nextCP <= STORY_MAX_FLOOR and not data.UnlockedCheckpoints[nextCP] then
					data.UnlockedCheckpoints[nextCP] = true
					unlockedCheckpoint = nextCP
				end
			end
		elseif roomType == "TreasureChallenge" or modKind == "MirrorDuel" then
			local tier = if floor >= 21 then 3 elseif floor >= 11 then 2 else 1
			local tierCfg = GameConfig.Forge.MaterialTiers[tier]
			droppedMatId = tierCfg.PrimaryOre
			droppedMatCount = 8 + math.floor(floor * 0.25)
			data.Materials[droppedMatId] = (data.Materials[droppedMatId] or 0) + droppedMatCount
			droppedTraitDust = dustRoll + 1
			data.Materials.TraitDust = (data.Materials.TraitDust or 0) + droppedTraitDust
		else
			droppedTraitDust = dustRoll
			data.Materials.TraitDust = (data.Materials.TraitDust or 0) + droppedTraitDust
		end

		-- First-Clear Milestone Chests (Mini-Boss F5/15/25 & Chapter Boss F10/20/30)
		local milestone = TowerChapters.GetMilestoneForFloor(floor)
		if milestone then
			if not data.ClaimedTowerMilestones then
				data.ClaimedTowerMilestones = {}
			end
			local claimedMap = data.ClaimedTowerMilestones :: { [number]: boolean }
			if not claimedMap[floor] then
				claimedMap[floor] = true
				data.Currencies.TowerCoin += milestone.TowerCoin
				data.Currencies.Gems += milestone.Gems
				data.Materials.TraitShard = (data.Materials.TraitShard or 0) + milestone.TraitShards
				for mId, mCount in pairs(milestone.Materials) do
					data.Materials[mId] = (data.Materials[mId] or 0) + mCount
				end
				finalCoin += milestone.TowerCoin
				finalGems += milestone.Gems
				droppedTraitShards += milestone.TraitShards
				firstClearSummary = {
					Floor = floor,
					Title = milestone.Title,
					TraitShards = milestone.TraitShards,
					Gems = milestone.Gems,
					TowerCoin = milestone.TowerCoin,
					Materials = milestone.Materials,
				}
			end
		end

		-- Auto-notify Mine Zone threshold (20 / 40)
		for z = 2, 3 do
			local reqFloor = (z - 1) * GameConfig.ServerLimits.MineZoneUnlockInterval
			if floor >= reqFloor and data.MineZones[z] and not data.MineZones[z].Unlocked then
				unlockedMineZone = z
			end
		end

		currentCoin = data.Currencies.TowerCoin
		currentGems = data.Currencies.Gems
		return true
	end, "Tower")

	if not committed then
		session.FloorSettled = false
		abortFloor(session)
		return
	end

	local attemptId = session.ArenaId .. ":" .. floor .. ":" .. (session.AttemptSeq or 0)
	GameplayAnalytics.TowerFloorClear(player, attemptId, floor, roomType, if summary then summary.Duration else 0)
	GameplayAnalytics.EconomySource(player, "TowerCoin", finalCoin, currentCoin, "TowerClear", roomType)
	if finalGems > 0 then
		GameplayAnalytics.EconomySource(player, "Gems", finalGems, currentGems, "TowerClear", roomType)
	end
	if completedTutorialNow then
		GameplayAnalytics.OnboardingStep(player, 5, "Clear Floor 1")
	end

	services.AchievementService.IncrementProgress(player, "TowerFloor", floor, true)
	if roomType == "Boss" then
		services.AchievementService.IncrementProgress(player, "TowerBosses", 1, false)
	end

	-- 100% HP auto-restored on every cleared floor
	services.CombatService.RestoreSquadFullHP(player)
	services.CombatService.SetBattleActive(player, false)
	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, false)

	session.TotalCoinEarned += finalCoin
	session.TotalGemsEarned += finalGems
	session.Phase = "RewardChest"
	session.LastChestSummary = {
		BattleSummary = summary,
		Floor = floor,
		RoomType = roomType,
		TowerCoin = finalCoin,
		Gems = finalGems,
		MaterialId = droppedMatId,
		MaterialCount = droppedMatCount,
		TraitShards = droppedTraitShards,
		TraitDust = droppedTraitDust,
		FirstClearMilestone = firstClearSummary,
		SecretUnitName = droppedSecretId,
		ConsumableDrops = consumableDrops,
		RelicGUID = relicGUID,
		RelicEquipId = relicEquipId,
		ConvertedMaterialCount = convertedMaterialCount,
		CurrentTowerCoin = currentCoin,
		CurrentGems = currentGems,
		UnlockedCheckpoint = unlockedCheckpoint,
		EligibleMineZone = unlockedMineZone,
		IsMaxFloorCleared = (floor >= STORY_MAX_FLOOR),
	}

	decrementFloorDurations(session.RunBuffs)
	pushTowerSync(session)
end

local function startLocalTowerSession(player: Player, startFloor: number): { Success: boolean, Message: string }
	local services = getServices()
	local slotIdx = acquireArenaSlot(player)
	local arenaId = "Tower_" .. tostring(player.UserId)
	local origin = getArenaOriginForSlot(slotIdx)

	local session: TowerSession = {
		Player = player,
		SlotIndex = slotIdx,
		ArenaId = arenaId,
		ArenaOrigin = origin,
		Floor = startFloor,
		RoomType = "Monster",
		Phase = "Placement",
		ObstacleLayoutId = "TwinPillars",
		Obstacles = {},
		Placements = {},
		RunBuffs = makeDefaultRunBuffs(),
		ActiveEventId = nil,
		ActiveEventOptions = nil,
		ActiveEventMeta = nil,
		EnemyUIDs = {},
		EnemyMeta = {},
		BattleDeadlineClock = nil,
		BattleModifierKind = "Normal",
		PendingRewardMultiplier = 1.0,
		TotalCoinEarned = 0,
		TotalGemsEarned = 0,
		LastChestSummary = nil,
		Ended = false,
	}
	activeSessions[player] = session

	services.CombatService.SetPlayerMode(player, "Tower", arenaId)
	if not loadFloor(session, startFloor) then
		return abortFloor(session)
	end
	pivotPlayer(player, ArenaThemeBuilder.GetBalconySpawnPosition(origin, 0))

	return { Success = true, Message = string.format("Entered Tower at Floor %d!", startFloor) }
end

local function handleEnterTower(player: Player, rawCheckpoint: any): { Success: boolean, Message: string }
	local validCP = rawCheckpoint == nil
		or (Remotes.Validators.IsPositiveInt(rawCheckpoint, STORY_MAX_FLOOR)
			and (table.find(TowerChapters.CHECKPOINTS, rawCheckpoint) ~= nil or table.find(GameConfig.Tower.Checkpoints, rawCheckpoint) ~= nil))
	if not validCP then
		return { Success = false, Message = "Invalid Tower checkpoint." }
	end
	local services = getServices()
	if MatchTeleportService.IsPlayerTeleporting(player) then
		return { Success = false, Message = "Already transferring to a Combat server." }
	end
	if activeSessions[player] or services.CombatService.GetPlayerMode(player) ~= "Lobby" or player:GetAttribute("InFloor1Battle") == true then
		return { Success = false, Message = "Return to the lobby first." }
	end
	local reqFloor = rawCheckpoint or 1

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile not loaded." }
	end
	if not TowerService.ValidateConfig(GameConfig.SeriesOrder, ENEMY_POOL_BY_SERIES, GameConfig.Tower.Bosses) then
		return { Success = false, Message = "Tower configuration unavailable." }
	end
	if not profile.ActiveSquad or #profile.ActiveSquad == 0 then
		return { Success = false, Message = "Equip at least 1 Unit in your Squad first." }
	end

	local startFloor = reqFloor
	if not profile.UnlockedCheckpoints[startFloor] then
		startFloor = 1
	end

	if PlaceConfig.ShouldUseCrossServerMatch() then
		local ticket = MatchTeleportService.CreateTicket("Tower", player, { player }, {
			Checkpoint = startFloor,
		})
		local ok, msg = MatchTeleportService.SendPlayersToMatch({ player }, ticket)
		return { Success = ok, Message = msg }
	end

	return startLocalTowerSession(player, startFloor)
end

function TowerService.LaunchTransferredTower(player: Player, requestedCheckpoint: number): (boolean, string)
	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return false, "Profile not loaded."
	end
	if not TowerService.ValidateConfig(GameConfig.SeriesOrder, ENEMY_POOL_BY_SERIES, GameConfig.Tower.Bosses) then
		return false, "Tower configuration unavailable."
	end
	if not profile.ActiveSquad or #profile.ActiveSquad == 0 then
		return false, "Equip at least 1 Unit in your Squad first."
	end
	local startFloor = math.clamp(math.floor(requestedCheckpoint), 1, STORY_MAX_FLOOR)
	if not profile.UnlockedCheckpoints[startFloor] then
		startFloor = 1
	end
	local res = startLocalTowerSession(player, startFloor)
	return res.Success, res.Message
end

local function handlePlaceOrSwapUnit(player: Player, payload: any): { Success: boolean, Message: string }
	local session = activeSessions[player]
	if not session or session.Ended then
		return { Success = false, Message = "Not inside the Tower." }
	end
	if session.Phase ~= "Placement" then
		return { Success = false, Message = "Formation can only be edited before starting the battle." }
	end

	local unitGUID = payload.UnitGUID
	local row = payload.Row
	local col = payload.Col
	if not Remotes.Validators.IsNonEmptyString(unitGUID, 64) then
		return { Success = false, Message = "Invalid UnitGUID." }
	end
	if not Remotes.Validators.IsPositiveInt(row, GRID_ROWS) or not Remotes.Validators.IsPositiveInt(col, PLAYER_MAX_COL) then
		return { Success = false, Message = string.format("Units must be placed in Columns 1-%d, Rows 1-%d.", PLAYER_MAX_COL, GRID_ROWS) }
	end
	if isCellObstacle(session.Obstacles, row, col) then
		return { Success = false, Message = "Tile is blocked by an obstacle!" }
	end

	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile or not profile.Units[unitGUID] then
		return { Success = false, Message = "Unit not found." }
	end

	-- Verify unit belongs to ActiveSquad
	local inSquad = false
	for _, g in ipairs(profile.ActiveSquad) do
		if g == unitGUID then
			inSquad = true
			break
		end
	end
	if not inSquad then
		return { Success = false, Message = "Unit must be in your Active Squad." }
	end

	-- Check if another unit occupies target cell -> swap cleanly
	local occupantGUID: string? = nil
	for g, coord in pairs(session.Placements) do
		if coord.Row == row and coord.Col == col then
			occupantGUID = g
			break
		end
	end

	local currentCount = 0
	for _ in pairs(session.Placements) do
		currentCount += 1
	end
	local maxPlace = getMaxPlaceableCount(player, session)
	if not session.Placements[unitGUID] and not occupantGUID and currentCount >= maxPlace then
		return { Success = false, Message = string.format("Max %d units allowed on this floor.", maxPlace) }
	end

	local prevCoord = session.Placements[unitGUID]
	if occupantGUID and occupantGUID ~= unitGUID then
		if prevCoord then
			session.Placements[occupantGUID] = prevCoord
		else
			session.Placements[occupantGUID] = nil
		end
	end
	session.Placements[unitGUID] = { Row = row, Col = col }

	services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.TowerFormation then
			data.TowerFormation = {}
		end
		data.TowerFormation[unitGUID] = { Row = row, Col = col }
		if occupantGUID and session.Placements[occupantGUID] then
			data.TowerFormation[occupantGUID] = session.Placements[occupantGUID]
		end
		return true
	end, "Tower")

	syncSquadPreviewToCombat(player, session)
	pushTowerSync(session)
	return { Success = true, Message = "Updated unit placement." }
end

local function handleRemovePlacedUnit(player: Player, payload: any): { Success: boolean, Message: string }
	local session = activeSessions[player]
	if not session or session.Phase ~= "Placement" then
		return { Success = false, Message = "Cannot edit formation right now." }
	end
	local unitGUID = payload.UnitGUID
	if not Remotes.Validators.IsNonEmptyString(unitGUID, 64) then
		return { Success = false, Message = "Invalid UnitGUID." }
	end

	local placedCount = 0
	for _ in pairs(session.Placements) do
		placedCount += 1
	end
	if placedCount <= 1 and session.Placements[unitGUID] then
		return { Success = false, Message = "At least 1 unit must remain on the grid." }
	end

	session.Placements[unitGUID] = nil
	syncSquadPreviewToCombat(player, session)
	pushTowerSync(session)
	return { Success = true, Message = "Unit removed from grid." }
end

local function handleStartFloorBattle(player: Player): { Success: boolean, Message: string }
	local session = activeSessions[player]
	if not session or session.Ended then
		return { Success = false, Message = "Not inside the Tower." }
	end
	if session.Phase ~= "Placement" then
		return { Success = false, Message = "Floor is not ready for combat start." }
	end
	if next(session.Placements) == nil then
		return { Success = false, Message = "Place at least 1 Unit on the grid first!" }
	end

	local services = getServices()
	local enemies = services.EnemyAIService.GetEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 500)
	if #enemies ~= #session.EnemyUIDs or not TowerService.CanAwardEncounter(session.Floor, session.RoomType, session.EnemyUIDs, session.EnemyMeta) then
		return abortFloor(session)
	end
	for _, enemy in enemies do
		local meta = session.EnemyMeta[enemy.EnemyUID]
		if not meta or meta.EnemyId ~= enemy.EnemyId then
			return abortFloor(session)
		end
	end
	session.Phase = "Combat"
	if session.BattleModifierKind == "SuddenDeath" then
		session.BattleDeadlineClock = os.clock() + 20
	elseif session.BattleModifierKind == "SpeedBlitz" then
		session.BattleDeadlineClock = os.clock() + 15
	else
		session.BattleDeadlineClock = nil
	end

	syncSquadPreviewToCombat(player, session)
	services.CombatService.SetBattleActive(player, true)
	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, true)
	pushTowerSync(session)
	return { Success = true, Message = "Battle Started!" }
end

local function grantDirectEventReward(session: TowerSession, addCoin: number, addGems: number, matId: string?, matAmt: number?, msg: string)
	local services = getServices()
	services.ProfileManager.MutateProfile(session.Player, function(data: Types.PlayerProfileData): boolean
		if addCoin > 0 then
			data.Currencies.TowerCoin = (data.Currencies.TowerCoin or 0) + addCoin
		end
		if addGems > 0 then
			data.Currencies.Gems = (data.Currencies.Gems or 0) + addGems
		end
		if matId and matAmt and matAmt > 0 then
			data.Materials[matId] = (data.Materials[matId] or 0) + matAmt
		end
		return true
	end, "Tower")

	session.TotalCoinEarned += addCoin
	session.TotalGemsEarned += addGems
	session.Phase = "RewardChest"
	session.LastChestSummary = {
		Floor = session.Floor,
		RoomType = "Event",
		EventMessage = msg,
		TowerCoin = addCoin,
		Gems = addGems,
		MaterialId = matId,
		MaterialCount = matAmt or 0,
	}
	decrementFloorDurations(session.RunBuffs)
	pushTowerSync(session)
end

local function handleResolveEventChoice(player: Player, payload: any): { Success: boolean, Message: string }
	local session = activeSessions[player]
	if not session or session.Ended or session.Phase ~= "EventChoice" then
		return { Success = false, Message = "No active Event choice." }
	end
	local optionId = payload.OptionId
	if not Remotes.Validators.IsNonEmptyString(optionId, 48) then
		return { Success = false, Message = "Invalid option." }
	end

	local chosenSpec: EventOptionSpec? = nil
	if session.ActiveEventOptions then
		for _, opt in ipairs(session.ActiveEventOptions) do
			if opt.OptionId == optionId then
				chosenSpec = opt
				break
			end
		end
	end
	if not chosenSpec then
		return { Success = false, Message = "Choice not valid for this Event." }
	end

	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile unavailable." }
	end

	if chosenSpec.TowerCoinCost and chosenSpec.TowerCoinCost > 0 then
		if not services.ProfileManager.TrySpendCurrency(player, "TowerCoin", chosenSpec.TowerCoinCost) then
			return { Success = false, Message = string.format("Need %d TowerCoin!", chosenSpec.TowerCoinCost) }
		end
	end
	if chosenSpec.GemCost and chosenSpec.GemCost > 0 then
		if not services.ProfileManager.TrySpendCurrency(player, "Gems", chosenSpec.GemCost) then
			return { Success = false, Message = string.format("Need %d Gems!", chosenSpec.GemCost) }
		end
	end

	local eid = session.ActiveEventId
	local f = session.Floor
	local baseCoin = select(1, GameConfig.Tower.GetFloorClearRewards(f, "Monster"))
	local tier = if f >= 41 then 3 elseif f >= 21 then 2 else 1
	local tierCfg = GameConfig.Forge.MaterialTiers[tier]

	if eid == "BlessingShrine" then
		if optionId == "Dmg" then
			session.RunBuffs.DamagePct += 0.30
		elseif optionId == "Spd" then
			session.RunBuffs.SpeedPct += 0.25
		elseif optionId == "Crit" then
			session.RunBuffs.CritRateBonus += 0.20
		end
		grantDirectEventReward(session, 0, 10, nil, 0, "Blessing applied: " .. chosenSpec.Label)
	elseif eid == "ArcaneGridTiles" then
		session.RunBuffs.ArcaneTiles = {
			{ Row = 2, Col = 4, BuffType = "Damage" },
			{ Row = 5, Col = 3, BuffType = "Vitality" },
		}
		grantDirectEventReward(session, 0, 0, nil, 0, "2 Arcane Grid Tiles prepared for the next floor!")
	elseif eid == "PhantomAlly" then
		local allyId = if session.ActiveEventMeta then session.ActiveEventMeta.AllyId else "Goku"
		session.RunBuffs.PhantomAllyUnitId = allyId
		session.RunBuffs.PhantomAllyRemainingFloors = 3
		grantDirectEventReward(session, 0, 0, nil, 0, "Phantom Ally joined your squad for 3 floors!")
	elseif eid == "HyperchargeSeal" then
		session.RunBuffs.HyperchargeRemainingFloors = 3
		grantDirectEventReward(session, 0, 0, nil, 0, "Ultimates trigger 2x faster for 3 floors!")
	elseif eid == "SiegeBreaker" then
		session.RunBuffs.SiegeBreakerRemainingFloors = 5
		grantDirectEventReward(session, 0, 0, nil, 0, "Siege Breaker active: shoot over obstacles & +25% AoE for 5 floors!")
	elseif eid == "WanderingMerchant" then
		if optionId == "BuyBuff" then
			session.RunBuffs.DamagePct += 0.35
			grantDirectEventReward(session, 0, 0, nil, 0, "Purchased +35% Run Damage Scroll!")
		elseif optionId == "BuyOres" then
			grantDirectEventReward(session, 0, 0, tierCfg.PrimaryOre, 12, "Purchased 12x " .. tierCfg.PrimaryOre)
		elseif optionId == "BuyGems" then
			grantDirectEventReward(session, 0, 45, nil, 0, "Purchased +45 Gems Pouch!")
		else
			grantDirectEventReward(session, 0, 0, nil, 0, "Left the Wandering Merchant.")
		end
	elseif eid == "HiddenCrystalVein" then
		grantDirectEventReward(session, math.floor(baseCoin * 0.8), 10, tierCfg.PrimaryOre, 16, "Harvested Hidden Crystal Vein!")
	elseif eid == "MysteryVault" then
		if optionId == "Copper" then
			grantDirectEventReward(session, math.floor(baseCoin * 1.5), 10, nil, 0, "Copper Chest opened!")
		elseif optionId == "Silver" then
			grantDirectEventReward(session, baseCoin, 15, "IronHammer", 1, "Silver Chest yielded +1 Iron Hammer!")
		else
			if rng:NextNumber() < 0.65 then
				grantDirectEventReward(session, math.floor(baseCoin * 2.0), 60, nil, 0, "Gold Chest Jackpot!")
			else
				if not startEventEncounter(session, "Mimic") then
					return abortFloor(session)
				end
				return { Success = true, Message = "It was a Mimic Trap! Place your squad to fight!" }
			end
		end
	elseif eid == "NomadBlacksmith" then
		if optionId == "FreeEnhance" then
			local upgradedName: string? = nil
			services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
				for _, g in ipairs(data.ActiveSquad) do
					local u = data.Units[g]
					if u and u.EquippedGear then
						for _, slot in ipairs(GameConfig.Forge.Slots) do
							local eqGuid = if slot == "Weapon" then u.EquippedGear.Weapon else u.EquippedGear.Necklace
							local eq = if eqGuid then data.Equipments[eqGuid] else nil
							if eq and eq.EnhanceLevel < GameConfig.ServerLimits.MaxEnhanceLevel then
								eq.EnhanceLevel += 1
								upgradedName = string.format("%s (+%d)", eq.Slot, eq.EnhanceLevel)
								return true
							end
						end
					end
				end
				return false
			end, "Equipments")
			if upgradedName then
				services.InventoryService.RefreshActiveSquadStats(player)
				grantDirectEventReward(session, 0, 0, nil, 0, "Nomad Blacksmith forged " .. upgradedName .. "!")
			else
				grantDirectEventReward(session, math.floor(baseCoin * 1.2), 0, tierCfg.PrimaryOre, 10, "All equipped gear maxed; Blacksmith gifted Ores!")
			end
		else
			grantDirectEventReward(session, math.floor(baseCoin * 0.8), 0, tierCfg.PrimaryOre, 10, "Received Forging Ores!")
		end
	elseif eid == "CoinFountain" then
		if optionId == "Toss" then
			local roll = rng:NextNumber()
			if roll < 0.45 then
				grantDirectEventReward(session, math.floor(baseCoin * 3.0), 15, nil, 0, "Fountain blessed you with 2.5x TowerCoin!")
			elseif roll < 0.80 then
				grantDirectEventReward(session, 0, 50, nil, 0, "Fountain surged with +50 Gems!")
			else
				session.RunBuffs.CritRateBonus += 0.15
				grantDirectEventReward(session, baseCoin, 20, nil, 0, "Fountain granted +15% Run Crit Rate!")
			end
		else
			grantDirectEventReward(session, 0, 0, nil, 0, "Passed the Fountain.")
		end
	elseif eid == "CursedAltar" then
		if optionId == "AcceptCurse" then
			session.RunBuffs.CurseEnemyHPPct += 0.35
			session.RunBuffs.CurseRemainingFloors = 3
			session.RunBuffs.DamagePct += 0.45
			grantDirectEventReward(session, baseCoin, 65, nil, 0, "Curse Accepted (+35% Enemy HP for 3 floors) -> +45% Damage & +65 Gems!")
		else
			grantDirectEventReward(session, 0, 0, nil, 0, "Refused the Cursed Altar.")
		end
	elseif eid == "MimicAmbush" then
		if not startEventEncounter(session, "Mimic") then
			return abortFloor(session)
		end
	elseif eid == "SuddenDeath" then
		if optionId == "FightSudden" then
			if not startEventEncounter(session, "SuddenDeath") then
				return abortFloor(session)
			end
		else
			grantDirectEventReward(session, 0, 0, nil, 0, "Declined Sudden Death.")
		end
	elseif eid == "WheelOfFate" then
		local r = rng:NextInteger(1, 4)
		if r == 1 then
			grantDirectEventReward(session, 0, 65, nil, 0, "Wheel landed on GEM JACKPOT (+65 Gems)!")
		elseif r == 2 then
			grantDirectEventReward(session, math.floor(baseCoin * 2.4), 0, nil, 0, "Wheel landed on COIN VAULT!")
		elseif r == 3 then
			session.RunBuffs.DamagePct += 0.25
			grantDirectEventReward(session, 0, 15, tierCfg.PrimaryOre, 12, "Wheel landed on BLESSING & ORES!")
		else
			if not startEventEncounter(session, "Mimic") then
				return abortFloor(session)
			end
		end
	elseif eid == "PactOfGreed" then
		if optionId == "SignPact" then
			session.RunBuffs.MaxHPPct -= 0.25
			session.RunBuffs.CoinDropPct += 1.50
			grantDirectEventReward(session, baseCoin, 0, nil, 0, "Signed Pact of Greed (+150% TowerCoin drops)!")
		else
			grantDirectEventReward(session, 0, 0, nil, 0, "Refused the Pact.")
		end
	elseif eid == "RiftSummonGate" then
		if optionId == "Leave" then
			grantDirectEventReward(session, 0, 0, nil, 0, "Closed the Rift Gate.")
		else
			local secretChance = if optionId == "OpenGems" then 0.08 else 0.03
			if rng:NextNumber() < secretChance and services.InventoryService.CanAddUnits(player, 1) then
				local secrets = { "Sukuna", "Saitama" }
				local secId = secrets[rng:NextInteger(1, #secrets)]
				local def = GameConfig.Units[secId]
				if def then
					services.InventoryService.GrantUnit(player, {
						GUID = HttpService:GenerateGUID(false),
						UnitId = def.Id,
						Potential = "A",
						StatRanks = { Damage = "A", HP = "A", Speed = "A" },
						IsEvolved = false,
						IsLocked = true,
						EquippedGear = {},
						ObtainedAt = os.time(),
					})
					grantDirectEventReward(session, 0, 0, nil, 0, "RIFT BREAKTHROUGH! Summoned SECRET " .. def.Name .. "!")
					return { Success = true, Message = "Secret Unit Obtained!" }
				end
			end
			local bossMats = { "SaiyanCore", "HakiCrystal", "CursedFinger" }
			local chosenMat = bossMats[rng:NextInteger(1, #bossMats)]
			grantDirectEventReward(session, baseCoin, 20, chosenMat, 2, "Rift stabilized: gained 2x " .. chosenMat .. " & +20 Gems!")
		end
	elseif eid == "MirrorDuel" then
		if optionId == "FightMirror" then
			if not startEventEncounter(session, "MirrorDuel") then
				return abortFloor(session)
			end
		else
			grantDirectEventReward(session, 0, 0, nil, 0, "Avoided Mirror Illusion.")
		end
	elseif eid == "SpeedBlitz" then
		if optionId == "StartBlitz" then
			if not startEventEncounter(session, "SpeedBlitz") then
				return abortFloor(session)
			end
		else
			grantDirectEventReward(session, 0, 0, nil, 0, "Skipped Speed Blitz.")
		end
	elseif eid == "SoulEcho" then
		session.RunBuffs.TempSoulLevels += 10
		grantDirectEventReward(session, 0, 15, nil, 0, "Absorbed Soul Echo (+10 Temporary Soul Tower Levels)!")
	elseif eid == "LoneWolfTrial" then
		if optionId == "AcceptLone" then
			session.RunBuffs.MaxPlacementOverride = 2
			grantDirectEventReward(session, 0, 0, nil, 0, "Lone Wolf accepted: Next floor max 2 Units for 3x rewards!")
		else
			grantDirectEventReward(session, math.floor(baseCoin * 0.7), 0, nil, 0, "Took safe tribute.")
		end
	end

	return { Success = true, Message = "Event resolved." }
end

local function handleTriggerChapterMechanic(player: Player): { Success: boolean, Message: string }
	local session = activeSessions[player]
	if not session or session.Ended or session.Phase ~= "Combat" then
		return { Success = false, Message = "Chapter mechanic is only available during active combat." }
	end
	local chapter = TowerChapters.GetChapterForFloor(session.Floor)
	local now = os.clock()
	if session.LastChapterMechanicClock and (now - session.LastChapterMechanicClock) < chapter.Mechanic.CooldownSec then
		local waitSec = math.ceil(chapter.Mechanic.CooldownSec - (now - session.LastChapterMechanicClock))
		return { Success = false, Message = string.format("%s recharging (%ds).", chapter.Mechanic.Name, waitSec) }
	end
	session.LastChapterMechanicClock = now

	local services = getServices()
	local enemies = services.EnemyAIService.GetEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 120)
	local mechId = chapter.Mechanic.Id
	local hitCount = 0

	if mechId == "SupplyDropStrike" then
		for i = 1, math.min(4, #enemies) do
			local e = enemies[i]
			local dmg = math.max(25, math.floor(e.MaxHP * (if e.IsBoss then 0.12 else 0.28)))
			services.EnemyAIService.ApplyDamageToEnemy(player, e.EnemyUID, dmg)
			services.CombatService.PushDamageNumber(player, e.Position, dmg, true, true, e.EnemyUID, false)
			hitCount += 1
		end
		services.EnemyAIService.StunEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 120, 1.2)
		services.CombatService.ApplySquadBuff(player, "DamageBuff", 0.20, 6)
	elseif mechId == "BroadsideCannonQTE" then
		for _, e in ipairs(enemies) do
			local dmg = math.max(35, math.floor(e.MaxHP * (if e.IsBoss then 0.14 else 0.32)))
			services.EnemyAIService.ApplyDamageToEnemy(player, e.EnemyUID, dmg)
			services.CombatService.PushDamageNumber(player, e.Position, dmg, true, true, e.EnemyUID, false)
			hitCount += 1
		end
		services.EnemyAIService.StunEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 120, 1.6)
	else
		-- BreakCursedSeal
		for _, e in ipairs(enemies) do
			local dmg = math.max(30, math.floor(e.MaxHP * (if e.IsBoss then 0.12 else 0.22)))
			services.EnemyAIService.ApplyDamageToEnemy(player, e.EnemyUID, dmg)
			services.CombatService.PushDamageNumber(player, e.Position, dmg, true, true, e.EnemyUID, false)
			hitCount += 1
		end
		services.CombatService.RestoreSquadFullHP(player)
		services.CombatService.ApplySquadBuff(player, "DamageBuff", 0.25, 6)
	end

	pushTowerSync(session)
	return { Success = true, Message = string.format("%s triggered (%d targets)!", chapter.Mechanic.Name, hitCount) }
end

local function handleUseBattleDrop(player: Player, rawDropId: any): { Success: boolean, Message: string }
	local session = activeSessions[player]
	if not session or session.Ended or session.Phase ~= "Combat" then
		return { Success = false, Message = "Battle Drops can only be used during combat." }
	end
	if not Remotes.Validators.IsNonEmptyString(rawDropId, 32) then
		return { Success = false, Message = "Invalid Drop ID." }
	end
	local dropId = rawDropId :: string
	if dropId ~= "FireBomb" and dropId ~= "FrostBomb" and dropId ~= "EnergyOrb" then
		return { Success = false, Message = "Unknown Battle Drop." }
	end

	local services = getServices()
	local consumed = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.BattleDropStock then
			return false
		end
		local have = math.floor(data.BattleDropStock[dropId] or 0)
		if have < 1 then
			return false
		end
		data.BattleDropStock[dropId] = have - 1
		return true
	end, "Tower")
	if not consumed then
		return { Success = false, Message = "No " .. dropId .. " charges remaining! Craft Drop Packs at Craft." }
	end

	local enemies = services.EnemyAIService.GetEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 120)
	if dropId == "FireBomb" then
		for _, e in ipairs(enemies) do
			local dmg = math.max(40, math.floor(e.MaxHP * (if e.IsBoss then 0.10 else 0.24)))
			services.EnemyAIService.ApplyDamageToEnemy(player, e.EnemyUID, dmg)
			services.CombatService.PushDamageNumber(player, e.Position, dmg, true, true, e.EnemyUID, false)
		end
	elseif dropId == "FrostBomb" then
		services.EnemyAIService.StunEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 120, 2.5)
		for _, e in ipairs(enemies) do
			local dmg = math.max(20, math.floor(e.MaxHP * (if e.IsBoss then 0.06 else 0.14)))
			services.EnemyAIService.ApplyDamageToEnemy(player, e.EnemyUID, dmg)
			services.CombatService.PushDamageNumber(player, e.Position, dmg, false, true, e.EnemyUID, false)
		end
	else
		services.CombatService.RestoreSquadFullHP(player)
		services.CombatService.ApplySquadBuff(player, "DamageBuff", 0.30, 8)
	end

	pushTowerSync(session)
	return { Success = true, Message = "Activated " .. dropId .. "!" }
end

local function handleClaimChestAndAdvance(player: Player): { Success: boolean, Message: string }
	local session = activeSessions[player]
	if not session or session.Ended or session.Phase ~= "RewardChest" then
		return { Success = false, Message = "No chest ready to claim." }
	end

	if session.Floor >= STORY_MAX_FLOOR then
		endTowerSession(session, "TowerCleared30")
		return { Success = true, Message = "Congratulations! You conquered all 30 Floors (3 Chapters)!" }
	end

	if not loadFloor(session, session.Floor + 1) then
		return abortFloor(session)
	end
	return { Success = true, Message = string.format("Advanced to Floor %d!", session.Floor) }
end

local function handleTowerAction(player: Player, rawPayload: any): { Success: boolean, Message: string }
	if not Remotes.CheckRateLimit(player, "TowerAction", 20, 1.0) then
		return { Success = false, Message = "Too many requests." }
	end
	if not Remotes.Validators.IsTable(rawPayload) then
		return { Success = false, Message = "Invalid payload." }
	end

	local action = rawPayload.Action
	if not Remotes.Validators.IsNonEmptyString(action, 32) then
		return { Success = false, Message = "Invalid action." }
	end

	if action == "EnterTower" then
		return handleEnterTower(player, rawPayload.Checkpoint)
	elseif action == "PlaceUnit" then
		return handlePlaceOrSwapUnit(player, rawPayload)
	elseif action == "RemoveUnit" then
		return handleRemovePlacedUnit(player, rawPayload)
	elseif action == "StartFloorBattle" then
		return handleStartFloorBattle(player)
	elseif action == "ResolveEventChoice" then
		return handleResolveEventChoice(player, rawPayload)
	elseif action == "TriggerChapterMechanic" then
		return handleTriggerChapterMechanic(player)
	elseif action == "UseBattleDrop" then
		return handleUseBattleDrop(player, rawPayload.DropId)
	elseif action == "ClaimChestAndAdvance" then
		return handleClaimChestAndAdvance(player)
	elseif action == "ExitTower" then
		local session = activeSessions[player]
		if session then
			endTowerSession(session, "Retreated")
		elseif PlaceConfig.ShouldTeleportBackToLobby() then
			MatchTeleportService.ReturnPlayerToLobby(player, "Returning to Lobby...")
		end
		return { Success = true, Message = "Returned to Lobby." }
	end

	return { Success = false, Message = "Unknown TowerAction." }
end

local function stepTowerSession(session: TowerSession, now: number)
	if session.Ended or session.Phase ~= "Combat" then
		return
	end

	local services = getServices()
	local player = session.Player
	if player.Parent ~= Players then
		endTowerSession(session, "Disconnected")
		return
	end

	if session.BattleDeadlineClock and now >= session.BattleDeadlineClock then
		endTowerSession(session, "TimedOut")
		return
	end

	local aliveEnemies = services.EnemyAIService.GetEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 500)
	if #session.EnemyUIDs == 0 then
		abortFloor(session)
		return
	end
	if #aliveEnemies == 0 then
		grantFloorVictoryChest(session)
		return
	end

	local squadStates = services.CombatService.GetSquadRuntimeStates(player)
	local aliveUnits = 0
	for _, st in pairs(squadStates) do
		if not st.IsKnockedOut and st.CurrentHP > 0 then
			aliveUnits += 1
		end
	end
	if aliveUnits == 0 then
		endTowerSession(session, "Defeated")
	end
end

function TowerService.Init(services: Types.ServiceRegistry)
	servicesRef = services
	towerSyncEvent = Remotes.GetEvent(Remotes.EventNames.TowerStateSync)
	Remotes.GetFunction(Remotes.FunctionNames.TowerAction).OnServerInvoke = handleTowerAction
end

function TowerService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		local session = activeSessions[player]
		if session then
			endTowerSession(session, "Disconnected")
		end
	end)

	local accum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < SYNC_INTERVAL then
			return
		end
		accum = 0
		local now = os.clock()
		for _, session in pairs(activeSessions) do
			stepTowerSession(session, now)
		end
	end)
end

return TowerService
