--!strict
-- Server-authoritative RaidService:
--   1. 10 Unlimited Normal Raids: Solo OR Co-op Rooms (2-4 players) + selectable Normal/Hard/Nightmare.
--   2. Rotating Daily Raid: Solo ONLY, hard cap 5 runs/day, rotates map/boss/difficulty every 2 hours.
--   3. Uses ArenaThemeBuilder for all 10 distinct Raid maps + GP_LuckyMiner fair 1.5x material boost.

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
local RaidCatalog = require(ReplicatedStorage.Shared.RaidCatalog)
local ConsumableService = require(script.Parent.Parent.Data.ConsumableService)
local BossPatterns = require(script.Parent.Parent.Combat.BossPatterns)
local ArenaThemeBuilder = require(script.Parent.ArenaThemeBuilder)
local MatchTeleportService = require(script.Parent.MatchTeleportService)

type RoomMember = {
	Player: Player,
	UserId: number,
	DisplayName: string,
	Power: number,
	Ready: boolean,
}

type CoopRoom = {
	RoomId: string,
	HostUserId: number,
	RaidId: string,
	Difficulty: Types.RaidDifficulty,
	Members: { RoomMember },
	CreatedAt: number,
	InProgress: boolean,
}

type ActiveRaidSession = {
	SessionId: string,
	HostUserId: number,
	RunSeq: number,
	SlotIndex: number,
	ArenaId: string,
	ArenaOrigin: Vector3,
	IsDaily: boolean,
	RaidId: string,
	RaidName: string,
	Difficulty: Types.RaidDifficulty,
	ArenaThemeId: string,
	Series: Types.AnimeSeries,
	BossName: string,
	BossModelId: string,
	BossPatternFloor: number,
	EnemyPool: { string },
	BaseFloor: number,
	EnemyHPMult: number,
	EnemyDmgMult: number,
	RewardMult: number,
	DailyPreset: RaidCatalog.DailyRotationDef?,
	NormalDef: RaidCatalog.NormalRaidDef?,
	Players: { Player },
	Obstacles: { Types.TowerObstacle },
	Wave: number,
	MaxWaves: number,
	Phase: "Combat" | "WaveTransition" | "Victory" | "Defeat" | "Ended",
	NextWaveAt: number?,
	DeadlineClock: number,
	StartedAt: number,
	Ended: boolean,
}

local RAID_TIME_LIMIT_SEC = 180
local POST_MATCH_WINDOW_SEC = 30
local TOTAL_WAVES = 3 -- Wave 1 Vanguard, Wave 2 Elite Guard, Wave 3 Raid Boss
local SYNC_INTERVAL = 0.35

local RaidService = {}

local servicesRef: Types.ServiceRegistry? = nil
local raidSyncEvent: RemoteEvent? = nil
local raidLobbyEvent: RemoteEvent? = nil
local notifyEvent: RemoteEvent? = nil

local roomsById: { [string]: CoopRoom } = {}
local playerRoomId: { [Player]: string } = {}
local activeSessionsById: { [string]: ActiveRaidSession } = {}
local playerActiveSession: { [Player]: ActiveRaidSession } = {}
local occupiedSlots: { [number]: string } = {}
local rng = Random.new()

local function getServices(): Types.ServiceRegistry
	assert(servicesRef ~= nil, "[RaidService] Init(services) must be called first.")
	return servicesRef :: Types.ServiceRegistry
end

local function acquireSlot(sessionId: string): number
	for i = 1, 12 do
		if not occupiedSlots[i] then
			occupiedSlots[i] = sessionId
			return i
		end
	end
	return 1
end

local function releaseSlot(slotIdx: number, sessionId: string)
	if occupiedSlots[slotIdx] == sessionId then
		occupiedSlots[slotIdx] = nil
	end
end

local function getRaidOrigin(slotIdx: number): Vector3
	if PlaceConfig.IsCombatServer() then
		return Vector3.new(0, 0, 0)
	end
	if ArenaThemeBuilder.HasAtelierTemplates() then
		return Vector3.new(-8000, 5, (slotIdx - 1) * PlaceConfig.ARENA_TEMPLATE_SPACING)
	end
	return Vector3.new(-2600, 5, (slotIdx - 1) * 180)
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

local function ensureRaidArenasFolder(): Folder
	local existing = Workspace:FindFirstChild("RaidArenas") :: Folder?
	if existing then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "RaidArenas"
	f.Parent = Workspace
	return f
end

local function serializeRooms(): { { [string]: any } }
	local out: { { [string]: any } } = {}
	for _, room in pairs(roomsById) do
		if not room.InProgress and #room.Members > 0 then
			local membersOut: { { [string]: any } } = {}
			for _, m in ipairs(room.Members) do
				table.insert(membersOut, {
					UserId = m.UserId,
					DisplayName = m.DisplayName,
					Power = m.Power,
					Ready = m.Ready,
				})
			end
			local raidDef = RaidCatalog.GetNormalRaid(room.RaidId)
			table.insert(out, {
				RoomId = room.RoomId,
				HostUserId = room.HostUserId,
				RaidId = room.RaidId,
				RaidName = if raidDef then raidDef.Name else room.RaidId,
				Difficulty = room.Difficulty,
				Members = membersOut,
				MaxMembers = RaidCatalog.MAX_COOP_PLAYERS,
			})
		end
	end
	table.sort(out, function(a, b)
		return tostring(a.RoomId) < tostring(b.RoomId)
	end)
	return out
end

local function broadcastLobbyRooms()
	if not raidLobbyEvent then
		return
	end
	raidLobbyEvent:FireAllClients({
		Rooms = serializeRooms(),
		Daily = RaidCatalog.GetCurrentDailyRotation(),
	})
end

local function pushRaidSync(session: ActiveRaidSession, summaryByUserId: { [number]: any }?)
	if not raidSyncEvent then
		return
	end
	local teamInfo: { { UserId: number, Name: string } } = {}
	for _, p in ipairs(session.Players) do
		if p.Parent == Players then
			table.insert(teamInfo, { UserId = p.UserId, Name = p.DisplayName })
		end
	end
	local timeLeft = math.max(0, session.DeadlineClock - os.clock())
	local services = getServices()
	for _, p in ipairs(session.Players) do
		if p.Parent == Players then
			local canReplay = false
			if session.Phase == "Victory" or session.Phase == "Defeat" then
				local isHostOrSolo = (#teamInfo <= 1) or (p.UserId == session.HostUserId)
				if isHostOrSolo then
					if session.IsDaily then
						local prof = services.ProfileManager.GetProfileData(p)
						local used = if prof and prof.DailyTracking then math.floor(prof.DailyTracking.DailyRaidRunsToday or 0) else RaidCatalog.DAILY_MAX_RUNS_PER_DAY
						canReplay = used < RaidCatalog.DAILY_MAX_RUNS_PER_DAY
					else
						canReplay = true
					end
				end
			end
			raidSyncEvent:FireClient(p, {
				InRaid = not session.Ended,
				SessionId = session.SessionId,
				IsDaily = session.IsDaily,
				RaidId = session.RaidId,
				RaidName = session.RaidName,
				Difficulty = session.Difficulty,
				ArenaId = session.ArenaId,
				ArenaThemeId = session.ArenaThemeId,
				ArenaOrigin = session.ArenaOrigin,
				Wave = session.Wave,
				MaxWaves = session.MaxWaves,
				Phase = session.Phase,
				BossName = session.BossName,
				TimeRemaining = timeLeft,
				Teammates = teamInfo,
				CanReplay = canReplay,
				IsHost = p.UserId == session.HostUserId,
				IsCombatServer = PlaceConfig.IsCombatServer(),
				AutoReturnSeconds = if session.Phase == "Victory" or session.Phase == "Defeat" then POST_MATCH_WINDOW_SEC else nil,
				RewardSummary = if summaryByUserId then summaryByUserId[p.UserId] else nil,
			})
		end
	end
end

local function removePlayerFromRoom(player: Player)
	local roomId = playerRoomId[player]
	if not roomId then
		return
	end
	playerRoomId[player] = nil
	local room = roomsById[roomId]
	if not room then
		return
	end
	for i = #room.Members, 1, -1 do
		if room.Members[i].Player == player then
			table.remove(room.Members, i)
		end
	end
	if #room.Members == 0 then
		roomsById[roomId] = nil
	elseif room.HostUserId == player.UserId then
		room.HostUserId = room.Members[1].UserId
		room.Members[1].Ready = true
	end
	broadcastLobbyRooms()
end

local function spawnRaidWave(session: ActiveRaidSession)
	local services = getServices()
	local enemies = services.EnemyAIService
	enemies.ClearArenaEnemies(session.ArenaId)
	enemies.SetArenaObstacles(session.ArenaId, session.ArenaOrigin, session.Obstacles)
	enemies.SetArenaBattleActive(session.ArenaId, false)

	local partyScale = 1 + 0.45 * math.max(0, #session.Players - 1)
	local isBossWave = session.Wave >= session.MaxWaves
	local baseRoom: Types.TowerRoomType = if isBossWave then "Boss" else "Monster"
	local baseHP, baseDmg, baseCount = GameConfig.Tower.GetFloorEnemyStats(session.BaseFloor, baseRoom)

	local hp = math.max(50, math.floor(baseHP * session.EnemyHPMult * partyScale + 0.5))
	local dmg = math.max(10, math.floor(baseDmg * session.EnemyDmgMult + 0.5))
	local blocked = GridPathfinder.BuildBlockedMap(session.Obstacles)
	local freeCells: { Vector3 } = {}
	for row = 1, GameConfig.Tower.Grid.Rows do
		for col = GameConfig.Tower.Grid.PlayerMaxCol + 1, GameConfig.Tower.Grid.Cols do
			if not blocked[GridPathfinder.CellKey(row, col)] then
				table.insert(freeCells, GridPathfinder.GridToWorld(session.ArenaOrigin, row, col))
			end
		end
	end

	if isBossWave then
		-- Spawn Raid Boss + 2 escort adds
		local bossPos = GridPathfinder.GridToWorld(session.ArenaOrigin, 3, 8)
		enemies.SpawnCustomEnemy(
			session.ArenaId,
			session.BossModelId,
			bossPos,
			math.floor(hp * 1.15 + 0.5),
			dmg,
			session.Series,
			true,
			13,
			{ BossFloor = session.BossPatternFloor, RewardEligible = true }
		)
		local addCount = math.min(2, #freeCells)
		for i = 1, addCount do
			local addId = session.EnemyPool[((i - 1) % #session.EnemyPool) + 1]
			local addPos = GridPathfinder.GridToWorld(session.ArenaOrigin, if i == 1 then 2 else 5, 7)
			enemies.SpawnCustomEnemy(
				session.ArenaId,
				addId,
				addPos,
				math.floor(hp * 0.24 + 0.5),
				math.floor(dmg * 0.72 + 0.5),
				session.Series,
				false,
				16,
				{ Archetype = "Bruiser", RewardEligible = true }
			)
		end
	else
		local count = math.clamp(baseCount + (session.Wave - 1), 3, math.min(6, #freeCells))
		local archetypes = BossPatterns.BuildFloorArchetypes(session.BaseFloor, count, function()
			return rng:NextNumber()
		end)
		local waveMult = if session.Wave == 1 then 0.85 else 1.05
		for i = 1, count do
			local idx = rng:NextInteger(1, #freeCells)
			local pos = freeCells[idx]
			freeCells[idx] = freeCells[#freeCells]
			table.remove(freeCells)
			local enemyId = session.EnemyPool[rng:NextInteger(1, #session.EnemyPool)]
			local archId = archetypes[i] or "Bruiser"
			local archCfg = BossPatterns.GetArchetypeConfig(archId)
			enemies.SpawnCustomEnemy(
				session.ArenaId,
				enemyId,
				pos,
				math.floor(hp * waveMult * archCfg.HPMult + 0.5),
				math.floor(dmg * archCfg.DamageMult + 0.5),
				session.Series,
				false,
				archCfg.MoveSpeed,
				{ Archetype = archId, Armor = archCfg.Armor, RewardEligible = true }
			)
		end
	end

	enemies.SetArenaBattleActive(session.ArenaId, true)
	for _, p in ipairs(session.Players) do
		if p.Parent == Players then
			services.CombatService.SetBattleActive(p, true)
		end
	end
end

local function deployPlayerSquadInRaid(player: Player, session: ActiveRaidSession, memberIndex: number)
	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return
	end
	local posMap: { [string]: Vector3 } = {}
	local units: { Types.UnitInstance } = {}
	local blocked = GridPathfinder.BuildBlockedMap(session.Obstacles)
	local maxSlots = services.InventoryService.GetMaxSquadSlots(player)

	-- Distribute Co-op players cleanly across Ally columns 1-5 & rows 1-6
	local colOffset = ((memberIndex - 1) % 2) * 2
	local rowShift = math.floor((memberIndex - 1) / 2) * 2
	local slotIdx = 0

	for _, unitGUID in ipairs(profile.ActiveSquad) do
		if slotIdx >= maxSlots then
			break
		end
		local u = profile.Units[unitGUID]
		if u then
			slotIdx += 1
			local targetRow = ((slotIdx + rowShift - 1) % GameConfig.Tower.Grid.Rows) + 1
			local targetCol = math.clamp(4 - colOffset - math.floor((slotIdx - 1) / 3), 1, GameConfig.Tower.Grid.PlayerMaxCol)
			if blocked[GridPathfinder.CellKey(targetRow, targetCol)] then
				targetCol = math.max(1, targetCol - 1)
			end
			table.insert(units, u)
			posMap[unitGUID] = GridPathfinder.GridToWorld(session.ArenaOrigin, targetRow, targetCol)
		end
	end

	local speedBonus = ConsumableService.GetActiveSpeedBonus(profile)
	local bossDmgBonus = ConsumableService.GetActiveBossDamageBonus(profile)
	services.CombatService.SetTowerCombatModifiers(player, {
		RunDamagePct = bossDmgBonus,
		RunHPPct = 0,
		RunSpeedPct = speedBonus,
		RunCritBonus = 0,
		TempSoulLevels = 0,
		AttacksPerSkill = 8,
		IgnoreObstacles = false,
		RunAoEMult = 1.0,
		UnitArcaneBonuses = {},
	})
	services.CombatService.RebuildSquadRuntime(player, posMap, units, session.Obstacles, session.ArenaOrigin, 0)
end

local function cleanupRaidSession(session: ActiveRaidSession, reason: string)
	if session.Ended then
		return
	end
	session.Ended = true
	session.Phase = "Ended"

	local services = getServices()
	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, false)
	services.EnemyAIService.ClearArenaEnemies(session.ArenaId)
	ArenaThemeBuilder.Cleanup(ensureRaidArenasFolder(), session.ArenaId)
	releaseSlot(session.SlotIndex, session.SessionId)
	activeSessionsById[session.SessionId] = nil

	local returnCrossServer = PlaceConfig.ShouldTeleportBackToLobby()
	if returnCrossServer then
		MatchTeleportService.MarkCombatMatchFinished()
	end

	for _, p in ipairs(session.Players) do
		if playerActiveSession[p] == session then
			playerActiveSession[p] = nil
		end
		if p.Parent == Players then
			services.CombatService.SetBattleActive(p, false)
			services.CombatService.SetPlayerMode(p, "Lobby", "Lobby")
			if raidSyncEvent then
				raidSyncEvent:FireClient(p, {
					InRaid = false,
					EndedReason = reason,
					RaidName = session.RaidName,
					Difficulty = session.Difficulty,
				})
			end
			if returnCrossServer then
				MatchTeleportService.ReturnPlayerToLobby(p, "Raid complete — returning to Lobby...")
			else
				pivotPlayer(p, GameConfig.Lobby.SpawnPosition)
				services.CombatService.RebuildSquadRuntime(p)
			end
		end
	end
end

local function grantRaidVictoryRewards(session: ActiveRaidSession)
	local services = getServices()
	local summaryByUserId: { [number]: any } = {}
	session.Phase = "Victory"

	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, false)
	for _, p in ipairs(session.Players) do
		if p.Parent == Players then
			services.CombatService.SetBattleActive(p, false)
			services.CombatService.RestoreSquadFullHP(p)
		end
	end

	for _, p in ipairs(session.Players) do
		if p.Parent ~= Players then
			continue
		end
		local grantedCoin = 0
		local grantedGems = 0
		local grantedMats: { [string]: number } = {}
		local dailyRemaining: number? = nil

		services.ProfileManager.MutateProfile(p, function(profile: Types.PlayerProfileData): boolean
			local luckyMult = if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_LuckyMiner == true
				then RaidCatalog.LUCKY_HARVESTER_MULT
				else 1.0
			local coinPotion = ConsumableService.GetActiveCoinBonus(profile)

			if session.IsDaily and session.DailyPreset then
				local used = math.floor(profile.DailyTracking.DailyRaidRunsToday or 0)
				if used >= RaidCatalog.DAILY_MAX_RUNS_PER_DAY then
					return false
				end
				profile.DailyTracking.DailyRaidRunsToday = used + 1
				dailyRemaining = math.max(0, RaidCatalog.DAILY_MAX_RUNS_PER_DAY - (used + 1))

				local preset = session.DailyPreset
				grantedCoin = math.floor(preset.RewardTowerCoin * (1 + coinPotion) + 0.5)
				grantedGems = preset.RewardGems
				profile.Currencies.TowerCoin += grantedCoin
				profile.Currencies.Gems += grantedGems

				local shards = preset.RewardTraitShards
				profile.Materials.TraitShard = (profile.Materials.TraitShard or 0) + shards
				grantedMats.TraitShard = shards

				for mId, baseCnt in pairs(preset.BonusMaterials) do
					local cnt = math.max(1, math.floor(baseCnt * luckyMult + 0.5))
					profile.Materials[mId] = (profile.Materials[mId] or 0) + cnt
					grantedMats[mId] = (grantedMats[mId] or 0) + cnt
				end
				return true
			elseif session.NormalDef then
				local def = session.NormalDef
				grantedCoin = math.floor(def.BaseTowerCoin * session.RewardMult * (1 + coinPotion) + 0.5)
				grantedGems = math.floor(def.BaseGems * session.RewardMult + 0.5)
				profile.Currencies.TowerCoin += grantedCoin
				profile.Currencies.Gems += grantedGems

				for _, drop in ipairs(def.Drops) do
					local effChance = math.min(1.0, drop.Chance * (if session.Difficulty == "Nightmare" then 1.25 elseif session.Difficulty == "Hard" then 1.1 else 1.0))
					if rng:NextNumber() <= effChance then
						local rawCnt = rng:NextInteger(drop.MinCount, drop.MaxCount)
						local scaled = math.max(1, math.floor(rawCnt * session.RewardMult * luckyMult + 0.5))
						profile.Materials[drop.ItemId] = (profile.Materials[drop.ItemId] or 0) + scaled
						grantedMats[drop.ItemId] = (grantedMats[drop.ItemId] or 0) + scaled
					end
				end
				return true
			end
			return false
		end, "Raid")

		summaryByUserId[p.UserId] = {
			Victory = true,
			RaidName = session.RaidName,
			Difficulty = session.Difficulty,
			IsDaily = session.IsDaily,
			TowerCoin = grantedCoin,
			Gems = grantedGems,
			Materials = grantedMats,
			DailyRemaining = dailyRemaining,
		}
	end

	pushRaidSync(session, summaryByUserId)
	local expectedRunSeq = session.RunSeq
	-- Auto-return after celebration window unless player exits earlier or clicks Play Again
	task.delay(POST_MATCH_WINDOW_SEC, function()
		if not session.Ended and session.RunSeq == expectedRunSeq then
			cleanupRaidSession(session, "VictoryComplete")
		end
	end)
end

local function handleRaidDefeat(session: ActiveRaidSession, reason: string)
	if session.Ended or session.Phase == "Defeat" or session.Phase == "Victory" then
		return
	end
	local services = getServices()
	session.Phase = "Defeat"
	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, false)
	services.EnemyAIService.ClearArenaEnemies(session.ArenaId)

	local summaryByUserId: { [number]: any } = {}
	for _, p in ipairs(session.Players) do
		if p.Parent == Players then
			services.CombatService.SetBattleActive(p, false)
			services.CombatService.RestoreSquadFullHP(p)
			local dailyRemaining: number? = nil
			if session.IsDaily then
				local prof = services.ProfileManager.GetProfileData(p)
				local used = if prof and prof.DailyTracking then math.floor(prof.DailyTracking.DailyRaidRunsToday or 0) else 0
				dailyRemaining = math.max(0, RaidCatalog.DAILY_MAX_RUNS_PER_DAY - used)
			end
			summaryByUserId[p.UserId] = {
				Victory = false,
				EndedReason = reason,
				RaidName = session.RaidName,
				Difficulty = session.Difficulty,
				IsDaily = session.IsDaily,
				TowerCoin = 0,
				Gems = 0,
				Materials = {},
				DailyRemaining = dailyRemaining,
			}
		end
	end

	pushRaidSync(session, summaryByUserId)
	local expectedRunSeq = session.RunSeq
	task.delay(POST_MATCH_WINDOW_SEC, function()
		if not session.Ended and session.RunSeq == expectedRunSeq then
			cleanupRaidSession(session, reason)
		end
	end)
end

local function launchRaidSession(
	playersList: { Player },
	isDaily: boolean,
	normalDef: RaidCatalog.NormalRaidDef?,
	difficulty: Types.RaidDifficulty,
	dailyPreset: RaidCatalog.DailyRotationDef?
): (boolean, string)
	local services = getServices()
	for _, p in ipairs(playersList) do
		if p.Parent ~= Players then
			return false, "A party member disconnected."
		end
		if playerActiveSession[p] or services.CombatService.GetPlayerMode(p) ~= "Lobby" then
			return false, p.DisplayName .. " is not in the Lobby."
		end
		local prof = services.ProfileManager.GetProfileData(p)
		if not prof or not prof.ActiveSquad or #prof.ActiveSquad == 0 then
			return false, p.DisplayName .. " needs at least 1 Unit in Active Squad."
		end
	end

	local sessionId = "Raid_" .. string.sub(HttpService:GenerateGUID(false), 1, 8)
	local slotIdx = acquireSlot(sessionId)
	local origin = getRaidOrigin(slotIdx)

	local diffCfg = RaidCatalog.GetDifficulty(difficulty) or RaidCatalog.Difficulties.Normal
	local obstacles: { Types.TowerObstacle } = {
		{ Row = 2, Col = 5, Kind = "RaidPillar" },
		{ Row = 5, Col = 5, Kind = "RaidPillar" },
	}

	local arenaThemeId = if isDaily and dailyPreset then dailyPreset.ArenaThemeId elseif normalDef then normalDef.ArenaThemeId else "Raid_CopperFoundry"
	local raidId = if isDaily and dailyPreset then dailyPreset.Id elseif normalDef then normalDef.Id else "CopperFoundry"
	local raidName = if isDaily and dailyPreset then dailyPreset.Name elseif normalDef then normalDef.Name else "Raid"
	local series: Types.AnimeSeries = if isDaily and dailyPreset then dailyPreset.Series elseif normalDef then normalDef.Series else "Multiverse"
	local bossName = if isDaily and dailyPreset then dailyPreset.BossName elseif normalDef then normalDef.BossName else "Raid Boss"
	local bossModel = if isDaily and dailyPreset then dailyPreset.BossModelId elseif normalDef then normalDef.BossModelId else "Goku"
	local patternFloor = if isDaily and dailyPreset then dailyPreset.BossPatternFloor elseif normalDef then normalDef.BossPatternFloor else 15
	local pool = if isDaily and dailyPreset then dailyPreset.EnemyPool elseif normalDef then normalDef.EnemyPool else { "Goku", "Luffy" }
	local baseFloor = if isDaily and dailyPreset then dailyPreset.BaseFloorEquivalent elseif normalDef then normalDef.BaseFloorEquivalent else 5
	local hpMult = if isDaily and dailyPreset then dailyPreset.EnemyHPMult else diffCfg.EnemyHPMult
	local dmgMult = if isDaily and dailyPreset then dailyPreset.EnemyDmgMult else diffCfg.EnemyDmgMult

	local hostUserId = if #playersList > 0 then playersList[1].UserId else 0
	local session: ActiveRaidSession = {
		SessionId = sessionId,
		HostUserId = hostUserId,
		RunSeq = 1,
		SlotIndex = slotIdx,
		ArenaId = sessionId,
		ArenaOrigin = origin,
		IsDaily = isDaily,
		RaidId = raidId,
		RaidName = raidName,
		Difficulty = difficulty,
		ArenaThemeId = arenaThemeId,
		Series = series,
		BossName = bossName,
		BossModelId = bossModel,
		BossPatternFloor = patternFloor,
		EnemyPool = pool,
		BaseFloor = baseFloor,
		EnemyHPMult = hpMult,
		EnemyDmgMult = dmgMult,
		RewardMult = diffCfg.RewardMult,
		DailyPreset = dailyPreset,
		NormalDef = normalDef,
		Players = table.clone(playersList),
		Obstacles = obstacles,
		Wave = 1,
		MaxWaves = TOTAL_WAVES,
		Phase = "Combat",
		NextWaveAt = nil,
		DeadlineClock = os.clock() + RAID_TIME_LIMIT_SEC,
		StartedAt = os.clock(),
		Ended = false,
	}

	activeSessionsById[sessionId] = session
	ArenaThemeBuilder.Build(ensureRaidArenasFolder(), session.ArenaId, origin, arenaThemeId, obstacles)

	for idx, p in ipairs(session.Players) do
		removePlayerFromRoom(p)
		playerActiveSession[p] = session
		services.CombatService.SetPlayerMode(p, "Raid", session.ArenaId)
		local zOff = (idx - (#session.Players + 1) * 0.5) * 4.5
		pivotPlayer(p, ArenaThemeBuilder.GetBalconySpawnPosition(origin, zOff))
		deployPlayerSquadInRaid(p, session, idx)
	end

	spawnRaidWave(session)
	pushRaidSync(session, nil)
	return true, string.format("Entered %s (%s)!", raidName, difficulty)
end

local function replayActiveRaidSession(player: Player, session: ActiveRaidSession): (boolean, string)
	if session.Ended then
		return false, "Raid session already ended."
	end
	if session.Phase ~= "Victory" and session.Phase ~= "Defeat" then
		return false, "Raid is still in progress."
	end
	local services = getServices()

	-- Prune disconnected players and promote host if needed
	local aliveMembers: { Player } = {}
	local hostPresent = false
	for _, p in ipairs(session.Players) do
		if p.Parent == Players and playerActiveSession[p] == session then
			table.insert(aliveMembers, p)
			if p.UserId == session.HostUserId then
				hostPresent = true
			end
		end
	end
	if #aliveMembers == 0 then
		cleanupRaidSession(session, "Disconnected")
		return false, "No active players remaining."
	end
	if not hostPresent then
		session.HostUserId = aliveMembers[1].UserId
	end
	if #aliveMembers > 1 and player.UserId ~= session.HostUserId then
		return false, "Only the party host can start Play Again."
	end
	session.Players = aliveMembers

	if session.IsDaily then
		local prof = services.ProfileManager.GetProfileData(player)
		if not prof then
			return false, "Profile not loaded."
		end
		local used = math.floor(prof.DailyTracking.DailyRaidRunsToday or 0)
		if used >= RaidCatalog.DAILY_MAX_RUNS_PER_DAY then
			return false, "Daily Raid limit reached (5/5 today)."
		end
		local rot = RaidCatalog.GetCurrentDailyRotation()
		local preset = rot.Preset
		session.DailyPreset = preset
		session.RaidId = preset.Id
		session.RaidName = preset.Name
		session.Difficulty = preset.Difficulty
		session.Series = preset.Series
		session.BossName = preset.BossName
		session.BossModelId = preset.BossModelId
		session.BossPatternFloor = preset.BossPatternFloor
		session.EnemyPool = preset.EnemyPool
		session.BaseFloor = preset.BaseFloorEquivalent
		session.EnemyHPMult = preset.EnemyHPMult
		session.EnemyDmgMult = preset.EnemyDmgMult
		if session.ArenaThemeId ~= preset.ArenaThemeId then
			session.ArenaThemeId = preset.ArenaThemeId
			ArenaThemeBuilder.Build(ensureRaidArenasFolder(), session.ArenaId, session.ArenaOrigin, session.ArenaThemeId, session.Obstacles)
		end
	end

	-- Increment RunSeq to invalidate any pending auto-return timer from the finished run
	session.RunSeq += 1
	session.Wave = 1
	session.Phase = "Combat"
	session.NextWaveAt = nil
	session.StartedAt = os.clock()
	session.DeadlineClock = os.clock() + RAID_TIME_LIMIT_SEC

	services.EnemyAIService.SetArenaBattleActive(session.ArenaId, false)
	services.EnemyAIService.ClearArenaEnemies(session.ArenaId)

	for idx, p in ipairs(session.Players) do
		local zOff = (idx - (#session.Players + 1) * 0.5) * 4.5
		pivotPlayer(p, ArenaThemeBuilder.GetBalconySpawnPosition(session.ArenaOrigin, zOff))
		deployPlayerSquadInRaid(p, session, idx)
	end

	spawnRaidWave(session)
	pushRaidSync(session, nil)
	return true, string.format("Replaying %s (%s)!", session.RaidName, session.Difficulty)
end

local function validatePartyForRaidStart(playersList: { Player }, isDaily: boolean): (boolean, string)
	local services = getServices()
	for _, p in ipairs(playersList) do
		if p.Parent ~= Players then
			return false, "A party member disconnected."
		end
		if MatchTeleportService.IsPlayerTeleporting(p) then
			return false, p.DisplayName .. " is already transferring to a Combat server."
		end
		if playerActiveSession[p] or services.CombatService.GetPlayerMode(p) ~= "Lobby" then
			return false, p.DisplayName .. " is not in the Lobby."
		end
		local prof = services.ProfileManager.GetProfileData(p)
		if not prof or not prof.ActiveSquad or #prof.ActiveSquad == 0 then
			return false, p.DisplayName .. " needs at least 1 Unit in Active Squad."
		end
		if isDaily then
			local used = math.floor(prof.DailyTracking.DailyRaidRunsToday or 0)
			if used >= RaidCatalog.DAILY_MAX_RUNS_PER_DAY then
				return false, "Daily Raid limit reached (5/5 today). Come back tomorrow!"
			end
		end
	end
	return true, "OK"
end

local function stepRaidSession(session: ActiveRaidSession, now: number)
	if session.Ended then
		return
	end
	local services = getServices()

	if session.Phase == "WaveTransition" then
		if session.NextWaveAt and now >= session.NextWaveAt then
			session.NextWaveAt = nil
			session.Phase = "Combat"
			for _, p in ipairs(session.Players) do
				if p.Parent == Players then
					services.CombatService.RestoreSquadFullHP(p)
				end
			end
			spawnRaidWave(session)
			pushRaidSync(session, nil)
		end
		return
	end

	if session.Phase ~= "Combat" then
		return
	end

	if now >= session.DeadlineClock then
		handleRaidDefeat(session, "TimedOut")
		return
	end

	local alivePlayers = 0
	local totalAliveUnits = 0
	for _, p in ipairs(session.Players) do
		if p.Parent == Players then
			alivePlayers += 1
			local states = services.CombatService.GetSquadRuntimeStates(p)
			for _, st in pairs(states) do
				if not st.IsKnockedOut and st.CurrentHP > 0 then
					totalAliveUnits += 1
				end
			end
		end
	end

	if alivePlayers == 0 then
		cleanupRaidSession(session, "Disconnected")
		return
	end
	if totalAliveUnits == 0 then
		handleRaidDefeat(session, "Defeated")
		return
	end

	local aliveEnemies = services.EnemyAIService.GetEnemiesInRadius(session.ArenaId, session.ArenaOrigin, 500)
	if #aliveEnemies == 0 then
		if session.Wave < session.MaxWaves then
			session.Wave += 1
			session.Phase = "WaveTransition"
			session.NextWaveAt = now + 1.5
			for _, p in ipairs(session.Players) do
				if p.Parent == Players then
					services.CombatService.SetBattleActive(p, false)
				end
			end
			pushRaidSync(session, nil)
		else
			grantRaidVictoryRewards(session)
		end
	end
end

local function handleRaidAction(player: Player, rawPayload: any): any
	if not Remotes.CheckRateLimit(player, "RaidAction", 20, 2) then
		return { Success = false, Message = "Too many Raid requests. Please wait." }
	end
	if not Remotes.Validators.IsTable(rawPayload) then
		return { Success = false, Message = "Invalid Raid payload." }
	end
	local action = rawPayload.Action
	if not Remotes.Validators.IsNonEmptyString(action, 32) then
		return { Success = false, Message = "Missing Action." }
	end

	local services = getServices()
	local profile = services.ProfileManager.GetProfileData(player)

	if action == "GetState" then
		local dailyUsed = if profile and profile.DailyTracking then math.floor(profile.DailyTracking.DailyRaidRunsToday or 0) else 0
		return {
			Success = true,
			Rooms = serializeRooms(),
			MyRoomId = playerRoomId[player],
			Daily = RaidCatalog.GetCurrentDailyRotation(),
			DailyUsed = dailyUsed,
			DailyMax = RaidCatalog.DAILY_MAX_RUNS_PER_DAY,
		}
	elseif action == "StartSolo" then
		local raidId = rawPayload.RaidId
		local diff = rawPayload.Difficulty or "Normal"
		local def = RaidCatalog.GetNormalRaid(raidId)
		if not def then
			return { Success = false, Message = "Unknown Raid." }
		end
		if table.find(RaidCatalog.NormalDifficulties, diff) == nil then
			return { Success = false, Message = "Invalid difficulty (Normal/Hard/Nightmare)." }
		end
		local validOk, validMsg = validatePartyForRaidStart({ player }, false)
		if not validOk then
			return { Success = false, Message = validMsg }
		end
		if PlaceConfig.ShouldUseCrossServerMatch() then
			removePlayerFromRoom(player)
			local ticket = MatchTeleportService.CreateTicket("Raid", player, { player }, {
				IsDaily = false,
				RaidId = def.Id,
				Difficulty = diff :: Types.RaidDifficulty,
			})
			local tpOk, tpMsg = MatchTeleportService.SendPlayersToMatch({ player }, ticket)
			return { Success = tpOk, Message = tpMsg }
		end
		local ok, msg = launchRaidSession({ player }, false, def, diff :: Types.RaidDifficulty, nil)
		return { Success = ok, Message = msg }
	elseif action == "CreateRoom" then
		if playerActiveSession[player] or services.CombatService.GetPlayerMode(player) ~= "Lobby" then
			return { Success = false, Message = "Must be in Lobby to create a Raid room." }
		end
		local raidId = rawPayload.RaidId
		local diff = rawPayload.Difficulty or "Normal"
		local def = RaidCatalog.GetNormalRaid(raidId)
		if not def then
			return { Success = false, Message = "Unknown Raid." }
		end
		if table.find(RaidCatalog.NormalDifficulties, diff) == nil then
			return { Success = false, Message = "Invalid difficulty." }
		end
		removePlayerFromRoom(player)
		local roomId = "RM_" .. string.sub(HttpService:GenerateGUID(false), 1, 6)
		local power = if profile then StatCalculator.CalculateSquadTotalPower(profile) else 0
		roomsById[roomId] = {
			RoomId = roomId,
			HostUserId = player.UserId,
			RaidId = def.Id,
			Difficulty = diff :: Types.RaidDifficulty,
			Members = {
				{
					Player = player,
					UserId = player.UserId,
					DisplayName = player.DisplayName,
					Power = power,
					Ready = true,
				},
			},
			CreatedAt = os.time(),
			InProgress = false,
		}
		playerRoomId[player] = roomId
		broadcastLobbyRooms()
		return { Success = true, Message = "Created Co-op Raid Room!", RoomId = roomId }
	elseif action == "JoinRoom" then
		if playerActiveSession[player] or services.CombatService.GetPlayerMode(player) ~= "Lobby" then
			return { Success = false, Message = "Must be in Lobby to join a room." }
		end
		local roomId = rawPayload.RoomId
		if not Remotes.Validators.IsNonEmptyString(roomId, 32) then
			return { Success = false, Message = "Invalid RoomId." }
		end
		local room = roomsById[roomId :: string]
		if not room or room.InProgress then
			return { Success = false, Message = "Room no longer available." }
		end
		if #room.Members >= RaidCatalog.MAX_COOP_PLAYERS then
			return { Success = false, Message = "Room is full (4/4)." }
		end
		removePlayerFromRoom(player)
		local power = if profile then StatCalculator.CalculateSquadTotalPower(profile) else 0
		table.insert(room.Members, {
			Player = player,
			UserId = player.UserId,
			DisplayName = player.DisplayName,
			Power = power,
			Ready = false,
		})
		playerRoomId[player] = room.RoomId
		broadcastLobbyRooms()
		return { Success = true, Message = "Joined Co-op Room!", RoomId = room.RoomId }
	elseif action == "LeaveRoom" then
		removePlayerFromRoom(player)
		return { Success = true, Message = "Left room." }
	elseif action == "ToggleReady" then
		local roomId = playerRoomId[player]
		local room = if roomId then roomsById[roomId] else nil
		if not room then
			return { Success = false, Message = "Not in a room." }
		end
		for _, m in ipairs(room.Members) do
			if m.Player == player then
				m.Ready = not m.Ready
				break
			end
		end
		broadcastLobbyRooms()
		return { Success = true, Message = "Updated ready status." }
	elseif action == "InviteAll" then
		local roomId = playerRoomId[player]
		local room = if roomId then roomsById[roomId] else nil
		if not room or room.HostUserId ~= player.UserId then
			return { Success = false, Message = "Only the room host can invite." }
		end
		local def = RaidCatalog.GetNormalRaid(room.RaidId)
		if notifyEvent then
			notifyEvent:FireAllClients({
				Type = "RaidInvite",
				Title = "Co-op Raid Invite",
				Message = string.format("%s invited players to %s (%s)!", player.DisplayName, if def then def.Name else room.RaidId, room.Difficulty),
				RoomId = room.RoomId,
			})
		end
		return { Success = true, Message = "Sent server-wide Co-op invite!" }
	elseif action == "StartRoom" then
		local roomId = playerRoomId[player]
		local room = if roomId then roomsById[roomId] else nil
		if not room then
			return { Success = false, Message = "Not in a room." }
		end
		if room.HostUserId ~= player.UserId then
			return { Success = false, Message = "Only the host can start the Raid." }
		end
		for _, m in ipairs(room.Members) do
			if not m.Ready and m.UserId ~= room.HostUserId then
				return { Success = false, Message = m.DisplayName .. " is not Ready yet." }
			end
		end
		local def = RaidCatalog.GetNormalRaid(room.RaidId)
		if not def then
			return { Success = false, Message = "Invalid Raid." }
		end
		local members: { Player } = {}
		for _, m in ipairs(room.Members) do
			table.insert(members, m.Player)
		end
		local validOk, validMsg = validatePartyForRaidStart(members, false)
		if not validOk then
			return { Success = false, Message = validMsg }
		end
		if PlaceConfig.ShouldUseCrossServerMatch() then
			room.InProgress = true
			roomsById[room.RoomId] = nil
			for _, m in ipairs(members) do
				playerRoomId[m] = nil
			end
			broadcastLobbyRooms()
			local ticket = MatchTeleportService.CreateTicket("Raid", player, members, {
				IsDaily = false,
				RaidId = def.Id,
				Difficulty = room.Difficulty,
			})
			local tpOk, tpMsg = MatchTeleportService.SendPlayersToMatch(members, ticket)
			if not tpOk then
				-- Restore Co-op room cleanly if teleport failed so host can retry
				room.InProgress = false
				roomsById[room.RoomId] = room
				for _, m in ipairs(members) do
					if m.Parent == Players then
						playerRoomId[m] = room.RoomId
					end
				end
				broadcastLobbyRooms()
			end
			return { Success = tpOk, Message = tpMsg }
		end
		room.InProgress = true
		roomsById[room.RoomId] = nil
		broadcastLobbyRooms()
		local ok, msg = launchRaidSession(members, false, def, room.Difficulty, nil)
		return { Success = ok, Message = msg }
	elseif action == "StartDaily" then
		-- Daily Raid: SOLO ONLY, NO Co-op, NO difficulty picker, strictly 5/day, 2-hour auto-rotation!
		if playerRoomId[player] then
			return { Success = false, Message = "Leave your Co-op room first — Daily Raid is Solo Only." }
		end
		local validOk, validMsg = validatePartyForRaidStart({ player }, true)
		if not validOk then
			return { Success = false, Message = validMsg }
		end
		local rot = RaidCatalog.GetCurrentDailyRotation()
		if PlaceConfig.ShouldUseCrossServerMatch() then
			local ticket = MatchTeleportService.CreateTicket("Raid", player, { player }, {
				IsDaily = true,
				RaidId = rot.Preset.Id,
				Difficulty = rot.Preset.Difficulty,
			})
			local tpOk, tpMsg = MatchTeleportService.SendPlayersToMatch({ player }, ticket)
			return { Success = tpOk, Message = tpMsg }
		end
		local ok, msg = launchRaidSession({ player }, true, nil, rot.Preset.Difficulty, rot.Preset)
		return { Success = ok, Message = msg }
	elseif action == "ReplayRaid" then
		if not Remotes.CheckRateLimit(player, "ReplayRaid", 3, 4) then
			return { Success = false, Message = "Please wait before replaying." }
		end
		local session = playerActiveSession[player]
		if not session then
			return { Success = false, Message = "Not currently in a Raid." }
		end
		local ok, msg = replayActiveRaidSession(player, session)
		return { Success = ok, Message = msg }
	elseif action == "LeaveRaid" then
		local session = playerActiveSession[player]
		if not session then
			if PlaceConfig.ShouldTeleportBackToLobby() then
				MatchTeleportService.ReturnPlayerToLobby(player, "Returning to Lobby...")
			end
			return { Success = true, Message = "Returned to Lobby." }
		end
		playerActiveSession[player] = nil
		for i = #session.Players, 1, -1 do
			if session.Players[i] == player then
				table.remove(session.Players, i)
			end
		end
		services.CombatService.SetBattleActive(player, false)
		services.CombatService.SetPlayerMode(player, "Lobby", "Lobby")
		if raidSyncEvent then
			raidSyncEvent:FireClient(player, { InRaid = false, EndedReason = "Retreated" })
		end
		if PlaceConfig.ShouldTeleportBackToLobby() then
			MatchTeleportService.ReturnPlayerToLobby(player, "Left Raid — returning to Lobby...")
		else
			pivotPlayer(player, GameConfig.Lobby.SpawnPosition)
			services.CombatService.RebuildSquadRuntime(player)
		end
		if #session.Players == 0 then
			cleanupRaidSession(session, "Retreated")
		elseif session.HostUserId == player.UserId then
			session.HostUserId = session.Players[1].UserId
		end
		return { Success = true, Message = "Left Raid and returned to Lobby." }
	end

	return { Success = false, Message = "Unknown RaidAction: " .. tostring(action) }
end

function RaidService.LaunchTransferredRaid(playersList: { Player }, ticket: Types.MatchTicket): (boolean, string)
	if #playersList == 0 then
		return false, "No arrived players."
	end
	local isDaily = ticket.IsDaily == true
	local validOk, validMsg = validatePartyForRaidStart(playersList, isDaily)
	if not validOk then
		return false, validMsg
	end
	if isDaily then
		local rot = RaidCatalog.GetCurrentDailyRotation()
		return launchRaidSession({ playersList[1] }, true, nil, rot.Preset.Difficulty, rot.Preset)
	end
	local def = RaidCatalog.GetNormalRaid(ticket.RaidId) or RaidCatalog.NormalRaids[1]
	local diff: Types.RaidDifficulty = ticket.Difficulty or "Normal"
	if table.find(RaidCatalog.NormalDifficulties, diff) == nil then
		diff = "Normal"
	end
	return launchRaidSession(playersList, false, def, diff, nil)
end

function RaidService.Init(services: Types.ServiceRegistry)
	servicesRef = services
	raidSyncEvent = Remotes.GetEvent(Remotes.EventNames.RaidStateSync)
	raidLobbyEvent = Remotes.GetEvent(Remotes.EventNames.RaidLobbySync)
	notifyEvent = Remotes.GetEvent(Remotes.EventNames.ServerNotification)
	Remotes.GetFunction(Remotes.FunctionNames.RaidAction).OnServerInvoke = handleRaidAction
end

function RaidService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		removePlayerFromRoom(player)
		local session = playerActiveSession[player]
		if session then
			playerActiveSession[player] = nil
			for i = #session.Players, 1, -1 do
				if session.Players[i] == player then
					table.remove(session.Players, i)
				end
			end
			if #session.Players == 0 then
				cleanupRaidSession(session, "Disconnected")
			end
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
		for _, session in pairs(activeSessionsById) do
			stepRaidSession(session, now)
		end
	end)
end

return RaidService
