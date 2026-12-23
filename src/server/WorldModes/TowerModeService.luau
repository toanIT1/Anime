--!strict

-- TowerModeService: Infinite Tower Orchestrator (Solo 3-5 units & Co-op 2P 2-3 units each)
-- Handles:
--   * Checkpoints every 10 floors (1, 11, 21, 31, 41) + Compensation Buff picks
--   * Floor room priority: %30 MegaBoss+SuperChest, %10 Boss, %15 Chest, else 58/22/12/8%
--   * Prep Phase (grid placement, Ready + 20s Co-op auto-start) -> 100% Auto Combat (x1/x2)
--   * Full 100% HP heal between floors
--   * Roguelike Buff pick (1 of 3) every 5 floors (max 8 slots, upgrade/replace, BuffRerollScroll)
--   * Mystery Events (Co-op vote, Host breaks ties)
--   * Gem First-Clear 100% / Repeat 1/20, Monster Drops, Mine Zone & Slot unlocks

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local TowerConfig = require(ReplicatedStorage.Shared.TowerConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local TowerArenaBuilder = require(script.Parent.Parent.Bootstrap.TowerArenaBuilder)
local TowerGridEngine = require(script.Parent.Parent.Combat.TowerGridEngine)

local TowerModeService = {}

type PlayerRunState = {
	Player: Player,
	Buffs: { [string]: number }, -- BuffId -> Level
	PendingBuffChoices: { string },
	RemainingBuffPicks: number,
	Placements: { [string]: { Col: number, Row: number } }, -- UnitGUID -> Grid cell
	Ready: boolean,
	EventVote: string?,
	DamagePotionActive: boolean,
	DropPotionActive: boolean,
}

type TowerSession = {
	SessionId: string,
	ArenaSlot: number,
	ArenaOrigin: Vector3,
	ArenaFolder: Folder?,
	IsCoop: boolean,
	Host: Player,
	Members: { PlayerRunState },
	Floor: number,
	RoomType: TowerConfig.TowerRoomType,
	Phase: "Lobby" | "BuffPick" | "Prep" | "Combat" | "MysteryEvent" | "Treasure" | "Victory" | "Defeat",
	GridTemplate: TowerConfig.GridTemplateDef,
	ActiveAffix: TowerConfig.FloorAffixDef?,
	CurrentEvent: TowerConfig.MysteryEventDef?,
	EventDebuffFloorsRemaining: number,
	PrepDeadlineClock: number,
	SpeedMult: number,
	BattleCtx: TowerGridEngine.BattleContext?,
	Ended: boolean,
}

local services: Types.ServiceRegistry? = nil
local started = false
local rng = Random.new()
local nextSessionNonce = 0
local activeSessions: { [string]: TowerSession } = {}
local playerToSession: { [Player]: TowerSession } = {}
local heartbeatConn: RBXScriptConnection? = nil
local simAccumulator = 0
local syncAccumulator = 0

local function getServices(): Types.ServiceRegistry
	assert(services ~= nil, "[TowerModeService] Not initialized")
	return services :: Types.ServiceRegistry
end

local function findMemberState(session: TowerSession, player: Player): PlayerRunState?
	for _, m in ipairs(session.Members) do
		if m.Player == player then
			return m
		end
	end
	return nil
end

local function getMaxDeployUnitsForMember(session: TowerSession, player: Player): number
	if session.IsCoop then
		return TowerConfig.Rules.CoopUnitsPerPlayer
	end
	return getServices().InventoryService.GetMaxSquadSlots(player)
end

local function roll3BuffChoices(member: PlayerRunState): { string }
	local pool: { string } = {}
	for _, b in ipairs(TowerConfig.RoguelikeBuffs) do
		local curLv = member.Buffs[b.Id] or 0
		if curLv < b.MaxLevel then
			table.insert(pool, b.Id)
		end
	end
	local picks: { string } = {}
	for _ = 1, 3 do
		if #pool == 0 then
			break
		end
		local idx = rng:NextInteger(1, #pool)
		table.insert(picks, pool[idx])
		table.remove(pool, idx)
	end
	return picks
end

local function countOwnedBuffSlots(buffs: { [string]: number }): number
	local n = 0
	for _, lv in pairs(buffs) do
		if lv > 0 then
			n += 1
		end
	end
	return n
end

local function buildSessionSnapshotForPlayer(session: TowerSession, member: PlayerRunState)
	local placementsOut: { { UnitGUID: string, OwnerUserId: number, Col: number, Row: number, UnitId: string, Role: string } } = {}
	local svc = getServices()
	for _, m in ipairs(session.Members) do
		local prof = svc.ProfileManager.GetProfileData(m.Player)
		for guid, pos in pairs(m.Placements) do
			local u = if prof then prof.Units[guid] else nil
			local def = if u then GameConfig.Units[u.UnitId] else nil
			table.insert(placementsOut, {
				UnitGUID = guid,
				OwnerUserId = m.Player.UserId,
				Col = pos.Col,
				Row = pos.Row,
				UnitId = if u then u.UnitId else "",
				Role = if def and def.CombatRole then def.CombatRole else "Fighter",
			})
		end
	end

	local timeLeft = 0
	if session.Phase == "Combat" and session.BattleCtx then
		timeLeft = math.max(0, math.ceil(session.BattleCtx.TimeLimitSec - session.BattleCtx.ElapsedSec))
	elseif session.Phase == "Prep" and session.IsCoop and session.PrepDeadlineClock > 0 then
		timeLeft = math.max(0, math.ceil(session.PrepDeadlineClock - os.clock()))
	end

	return {
		SessionId = session.SessionId,
		IsCoop = session.IsCoop,
		Floor = session.Floor,
		RoomType = session.RoomType,
		Phase = session.Phase,
		ArenaOrigin = session.ArenaOrigin,
		GridTemplateId = session.GridTemplate.Id,
		Walls = session.GridTemplate.Walls,
		ActiveAffix = session.ActiveAffix,
		SpeedMult = session.SpeedMult,
		TimeLeftSec = timeLeft,
		MaxDeployUnits = getMaxDeployUnitsForMember(session, member.Player),
		Placements = placementsOut,
		MyBuffs = member.Buffs,
		PendingBuffChoices = member.PendingBuffChoices,
		RemainingBuffPicks = member.RemainingBuffPicks,
		CurrentEvent = session.CurrentEvent,
		Ready = member.Ready,
	}
end

local function broadcastSessionState(session: TowerSession)
	local ev = Remotes.GetEvent(Remotes.EventNames.TowerStateSync)
	for _, m in ipairs(session.Members) do
		if m.Player.Parent == Players then
			ev:FireClient(m.Player, buildSessionSnapshotForPlayer(session, m))
		end
	end
end

local function autoPopulateDefaultPlacements(session: TowerSession)
	local svc = getServices()
	local wallSet: { [string]: boolean } = {}
	for _, w in ipairs(session.GridTemplate.Walls) do
		wallSet[string.format("%d_%d", w[1], w[2])] = true
	end
	local usedCells: { [string]: boolean } = {}

	for _, m in ipairs(session.Members) do
		m.Placements = {}
		local prof = svc.ProfileManager.GetProfileData(m.Player)
		if prof then
			local maxUnits = getMaxDeployUnitsForMember(session, m.Player)
			local placed = 0
			for _, guid in ipairs(prof.ActiveSquad) do
				if placed >= maxUnits then
					break
				end
				local u = prof.Units[guid]
				if u and u.AssignedMineZone == nil then
					local def = GameConfig.Units[u.UnitId]
					local preferredCol = if def and def.CombatRole == "Ranged" then 1 else 2
					local foundC: number? = nil
					local foundR: number? = nil
					for _, col in ipairs({ preferredCol, if preferredCol == 1 then 2 else 1 }) do
						for row = 1, TowerConfig.Grid.Rows do
							local k = string.format("%d_%d", col, row)
							if not wallSet[k] and not usedCells[k] then
								foundC = col
								foundR = row
								usedCells[k] = true
								break
							end
						end
						if foundC then
							break
						end
					end
					if foundC and foundR then
						m.Placements[guid] = { Col = foundC, Row = foundR }
						placed += 1
					end
				end
			end
		end
	end
end

local function setupFloor(session: TowerSession)
	if session.Floor > TowerConfig.VersionMaxFloor then
		session.Phase = "Victory"
		broadcastSessionState(session)
		return
	end

	local bracket = TowerConfig.GetBracketForFloor(session.Floor)
	session.RoomType = TowerConfig.ResolveRoomType(session.Floor, rng)
	session.GridTemplate = TowerConfig.GridTemplates[rng:NextInteger(1, #TowerConfig.GridTemplates)]
	session.ActiveAffix = if session.Floor >= 31
		then TowerConfig.FloorAffixes[((math.floor((session.Floor - 31) / 10)) % #TowerConfig.FloorAffixes) + 1]
		else nil
	session.CurrentEvent = nil
	session.BattleCtx = nil

	for _, m in ipairs(session.Members) do
		m.Ready = false
		m.EventVote = nil
	end

	session.ArenaFolder = TowerArenaBuilder.BuildArena(session.SessionId, session.ArenaOrigin, session.GridTemplate, bracket)

	-- Teleport players near arena vantage point
	for _, m in ipairs(session.Members) do
		local char = m.Player.Character
		if char then
			char:PivotTo(CFrame.new(session.ArenaOrigin + Vector3.new(0, 4, 28)))
		end
	end

	if session.RoomType == "MysteryEvent" then
		session.CurrentEvent = TowerConfig.MysteryEvents[rng:NextInteger(1, #TowerConfig.MysteryEvents)]
		session.Phase = "MysteryEvent"
		broadcastSessionState(session)
		return
	end

	if session.RoomType == "Treasure" then
		session.Phase = "Treasure"
		broadcastSessionState(session)
		return
	end

	-- Combat / Boss / MegaBoss / HiddenBoss -> Prep Phase
	autoPopulateDefaultPlacements(session)
	session.Phase = "Prep"
	session.PrepDeadlineClock = if session.IsCoop then os.clock() + TowerConfig.Rules.CoopPrepTimeoutSec else 0
	broadcastSessionState(session)
end

local function startCombatPhase(session: TowerSession, isBonusAmbush: boolean?)
	local svc = getServices()
	local bracket = TowerConfig.GetBracketForFloor(session.Floor)
	local arenaFolder = session.ArenaFolder
	if not arenaFolder then
		arenaFolder = TowerArenaBuilder.BuildArena(session.SessionId, session.ArenaOrigin, session.GridTemplate, bracket)
		session.ArenaFolder = arenaFolder
	end

	local wallSet: { [string]: boolean } = {}
	for _, w in ipairs(session.GridTemplate.Walls) do
		wallSet[string.format("%d_%d", w[1], w[2])] = true
	end

	local actors: { TowerGridEngine.GridActor } = {}
	local playersList: { Player } = {}
	local enemyCenter = TowerArenaBuilder.CellToWorld(session.ArenaOrigin, 7, 3)
	local allyCenter = TowerArenaBuilder.CellToWorld(session.ArenaOrigin, 2, 3)

	-- Spawn Ally Units (100% full HP every floor)
	for _, m in ipairs(session.Members) do
		table.insert(playersList, m.Player)
		local prof = svc.ProfileManager.GetProfileData(m.Player)
		if prof then
			-- Aggregate member's Roguelike Buffs
			local dmgPct = if m.DamagePotionActive then 0.20 else 0
			local hpPct = 0
			local spdPct = 0
			local critRateBonus = 0
			local critDmgBonus = 0
			local lifesteal = 0
			local startShieldPct = 0
			local energyGain = 1.0
			local rangedAmp = 0
			local tankThorns = 0
			local assassinExec = 0
			local bossSlayer = 0

			for buffId, lv in pairs(m.Buffs) do
				local bDef = TowerConfig.RoguelikeBuffsById[buffId]
				if bDef and lv > 0 then
					local val = bDef.ValuePerLevel * lv
					if bDef.StatKey == "DamagePct" then dmgPct += val
					elseif bDef.StatKey == "HPPct" then hpPct += val
					elseif bDef.StatKey == "SpeedPct" then spdPct += val
					elseif bDef.StatKey == "CritRate" then critRateBonus += val
					elseif bDef.StatKey == "CritDamage" then critDmgBonus += val
					elseif bDef.StatKey == "LifestealPct" then lifesteal += val
					elseif bDef.StatKey == "StartShieldPct" then startShieldPct += val
					elseif bDef.StatKey == "EnergyGainPct" then energyGain += val
					elseif bDef.StatKey == "RangedDamagePct" then rangedAmp += val
					elseif bDef.StatKey == "TankThornsPct" then tankThorns += val
					elseif bDef.StatKey == "AssassinExecPct" then assassinExec += val
					elseif bDef.StatKey == "BossDamagePct" then bossSlayer += val
					end
				end
			end

			for guid, pos in pairs(m.Placements) do
				local unit = prof.Units[guid]
				if unit then
					local def = GameConfig.Units[unit.UnitId]
					local stats = StatCalculator.CalculateUnitFinalStats(unit, prof, 0)
					local role: TowerConfig.CombatRole = if def and def.CombatRole then def.CombatRole else "Fighter"
					local totalDmgMult = 1 + dmgPct + (if role == "Ranged" then rangedAmp else 0)
					local maxHP = math.floor(stats.MaxHP * (1 + hpPct))
					local worldPos = TowerArenaBuilder.CellToWorld(session.ArenaOrigin, pos.Col, pos.Row)
					local model = TowerArenaBuilder.SpawnActorModel(
						arenaFolder :: Folder,
						guid,
						if def then def.Name else unit.UnitId,
						false,
						unit.UnitId,
						role,
						worldPos,
						enemyCenter
					)

					table.insert(actors, {
						ActorId = guid,
						OwnerUserId = m.Player.UserId,
						UnitOrMonsterId = unit.UnitId,
						Name = if def then def.Name else unit.UnitId,
						Team = "Ally",
						Role = role,
						IsBoss = false,
						Col = pos.Col,
						Row = pos.Row,
						MaxHP = maxHP,
						HP = maxHP,
						Shield = math.floor(maxHP * startShieldPct),
						Damage = math.floor(stats.Damage * totalDmgMult),
						CritRate = math.min(0.95, stats.CritRate + critRateBonus),
						CritDamage = stats.CritDamage + critDmgBonus,
						AttackInterval = math.max(0.45, 1.05 / (1 + spdPct)),
						MoveInterval = 0.55,
						RangeCells = if def and def.AttackRangeCells then def.AttackRangeCells else 1,
						SkillMultiplier = if def then def.SkillMultiplier else 2.2,
						SkillAoECells = if def and def.SkillTarget == "AoE" then 2 else 0,
						LifestealPct = lifesteal,
						ThornsPct = if role == "Tank" then tankThorns else 0,
						AssassinExecPct = if role == "Assassin" then assassinExec else 0,
						BossDamagePct = bossSlayer,
						EnergyGainMult = energyGain,
						Energy = 0,
						AttackTimer = 0,
						MoveTimer = 0,
						DidOpeningLeap = false,
						Model = model,
					})
				end
			end
		end
	end

	-- Spawn RPG Enemies for this floor
	local hpScale, dmgScale = TowerConfig.GetFloorScalingMultipliers(session.Floor)
	if session.IsCoop then
		hpScale *= TowerConfig.Rules.CoopEnemyHPMult
	end
	if session.EventDebuffFloorsRemaining > 0 then
		dmgScale *= 1.15
	end
	local affix = session.ActiveAffix
	local enemySpeedMult = if affix and affix.EnemySpeedMult then affix.EnemySpeedMult else 1.0
	local enemyDmgMult = if affix and affix.EnemyDamageMult then affix.EnemyDamageMult else 1.0
	local enemyShieldPct = if affix and affix.EnemyShieldPct then affix.EnemyShieldPct else 0

	local spawnList: { string } = {}
	if session.RoomType == "Boss" or session.RoomType == "MegaBoss" then
		table.insert(spawnList, bracket.BossMonsterId)
		-- Add 2 escorts from bracket
		for i = 1, 2 do
			table.insert(spawnList, bracket.RegularMonsters[((i - 1) % #bracket.RegularMonsters) + 1])
		end
	elseif session.RoomType == "HiddenBoss" or isBonusAmbush then
		table.insert(spawnList, bracket.BossMonsterId)
	else
		local mobCount = math.min(5, 3 + math.floor(session.Floor / 15))
		for _ = 1, mobCount do
			table.insert(spawnList, bracket.RegularMonsters[rng:NextInteger(1, #bracket.RegularMonsters)])
		end
	end

	local usedEnemyCells: { [string]: boolean } = {}
	for idx, monsterId in ipairs(spawnList) do
		local mDef = TowerConfig.Monsters[monsterId]
		if mDef then
			local spawnCol = 7
			local spawnRow = ((idx - 1) % TowerConfig.Grid.Rows) + 1
			for c = TowerConfig.Grid.EnemyMinSpawnCol, TowerConfig.Grid.Cols do
				local placed = false
				for r = 1, TowerConfig.Grid.Rows do
					local k = string.format("%d_%d", c, r)
					if not wallSet[k] and not usedEnemyCells[k] then
						spawnCol = c
						spawnRow = r
						usedEnemyCells[k] = true
						placed = true
						break
					end
				end
				if placed then
					break
				end
			end

			local finalHP = math.floor(mDef.BaseHP * hpScale * (if session.RoomType == "HiddenBoss" then 0.65 else 1.0))
			local finalDMG = math.floor(mDef.BaseDamage * dmgScale * enemyDmgMult)
			local worldPos = TowerArenaBuilder.CellToWorld(session.ArenaOrigin, spawnCol, spawnRow)
			local actorId = string.format("Enemy_%d_%s", idx, monsterId)
			local model = TowerArenaBuilder.SpawnActorModel(
				arenaFolder :: Folder,
				actorId,
				mDef.Name,
				true,
				monsterId,
				mDef.Role,
				worldPos,
				allyCenter
			)

			table.insert(actors, {
				ActorId = actorId,
				OwnerUserId = nil,
				UnitOrMonsterId = monsterId,
				Name = mDef.Name,
				Team = "Enemy",
				Role = mDef.Role,
				IsBoss = mDef.IsBoss,
				Col = spawnCol,
				Row = spawnRow,
				MaxHP = finalHP,
				HP = finalHP,
				Shield = math.floor(finalHP * enemyShieldPct),
				Damage = finalDMG,
				CritRate = 0.05,
				CritDamage = 1.4,
				AttackInterval = math.max(0.55, mDef.AttackInterval / enemySpeedMult),
				MoveInterval = math.max(0.35, 1.0 / math.max(0.8, mDef.MoveSpeedCells)),
				RangeCells = mDef.RangeCells,
				SkillMultiplier = if mDef.IsBoss then 2.2 else 1.5,
				SkillAoECells = if mDef.IsBoss then 2 else 0,
				LifestealPct = if mDef.Id == "RPG_VampireSpawn" or mDef.Id == "RPG_MegaBoss_VampireLord" then 0.15 else 0,
				ThornsPct = 0,
				AssassinExecPct = 0,
				BossDamagePct = 0,
				EnergyGainMult = 1.0,
				Energy = 0,
				AttackTimer = 0,
				MoveTimer = 0,
				DidOpeningLeap = false,
				Model = model,
			})
		end
	end

	local isBossRoom = (session.RoomType == "Boss" or session.RoomType == "MegaBoss" or session.RoomType == "HiddenBoss")
	session.BattleCtx = {
		ArenaId = session.SessionId,
		ArenaOrigin = session.ArenaOrigin,
		ArenaFolder = arenaFolder :: Folder,
		Cols = TowerConfig.Grid.Cols,
		Rows = TowerConfig.Grid.Rows,
		WallSet = wallSet,
		Actors = actors,
		TimeLimitSec = if isBossRoom then TowerConfig.Rules.BossFloorTimeLimitSec else TowerConfig.Rules.NormalFloorTimeLimitSec,
		ElapsedSec = 0,
		SpeedMult = session.SpeedMult,
		HealReductionPct = if affix and affix.HealReductionPct then affix.HealReductionPct else 0,
		Players = playersList,
	}
	session.Phase = "Combat"
	broadcastSessionState(session)
end

local function grantFloorClearRewards(session: TowerSession)
	local svc = getServices()
	local bracket = TowerConfig.GetBracketForFloor(session.Floor)
	local floor = session.Floor
	local isBossMilestone = (session.RoomType == "Boss" or session.RoomType == "MegaBoss")

	for _, m in ipairs(session.Members) do
		local dropMult = if m.DropPotionActive then 1.30 else 1.0
		svc.ProfileManager.MutateProfile(m.Player, function(data: Types.PlayerProfileData): boolean
			local tp = data.TowerProgress
			if not tp then
				tp = { HighestClearedFloor = 0, UnlockedCheckpoint = 1, FirstClearedBossFloors = {} }
				data.TowerProgress = tp
			end
			if floor > tp.HighestClearedFloor then
				tp.HighestClearedFloor = floor
			end
			-- Unlock Checkpoint every 10 floors (11, 21, 31, 41)
			if isBossMilestone and floor < TowerConfig.VersionMaxFloor then
				local nextCheckpoint = floor + 1
				if nextCheckpoint > tp.UnlockedCheckpoint then
					tp.UnlockedCheckpoint = nextCheckpoint
				end
			end

			-- Monster Drops & TowerCoins from defeated enemies
			if session.BattleCtx then
				for _, actor in ipairs(session.BattleCtx.Actors) do
					if actor.Team == "Enemy" then
						local mDef = TowerConfig.Monsters[actor.UnitOrMonsterId]
						if mDef then
							local coinGain = mDef.TowerCoinReward
							data.Currencies.TowerCoin = (data.Currencies.TowerCoin or data.Currencies.Gold or 0) + coinGain
							data.Currencies.Gold = data.Currencies.TowerCoin
							if mDef.ExpEssenceChance and rng:NextNumber() < (mDef.ExpEssenceChance * dropMult) then
								data.Currencies.ExpEssence = (data.Currencies.ExpEssence or 0) + 1
							end
							for _, d in ipairs(mDef.Drops) do
								if rng:NextNumber() <= math.min(1.0, d.Chance * dropMult) then
									local qty = rng:NextInteger(d.MinQty, d.MaxQty)
									data.Materials[d.ItemId] = (data.Materials[d.ItemId] or 0) + qty
								end
							end
						end
					end
				end
			end

			-- Gem Milestone Rewards (100% First Clear, 1/20 Repeat)
			if isBossMilestone then
				local baseGems = bracket.FirstClearBossGems
				local isFirstClear = tp.FirstClearedBossFloors[floor] ~= true
				local gemGain = if isFirstClear
					then baseGems
					else math.max(1, math.floor(baseGems * TowerConfig.Rules.RepeatBossGemRatio))
				tp.FirstClearedBossFloors[floor] = true
				data.Currencies.Gems = (data.Currencies.Gems or 0) + gemGain

				-- MegaBoss (Floor 30) grants Super Treasure bonus
				if session.RoomType == "MegaBoss" then
					data.Materials["PotentialStone"] = (data.Materials["PotentialStone"] or 0) + 2
					data.Materials["ProtectionHammer"] = (data.Materials["ProtectionHammer"] or 0) + 1
				end
			end
			return true
		end, nil)
	end
end

local function advanceAfterFloorClear(session: TowerSession)
	if session.EventDebuffFloorsRemaining > 0 then
		session.EventDebuffFloorsRemaining -= 1
	end

	-- Every 5 floors -> Roguelike Buff Pick (1 of 3)
	if session.Floor % TowerConfig.Rules.BuffPickEveryFloors == 0 and session.Floor < TowerConfig.VersionMaxFloor then
		for _, m in ipairs(session.Members) do
			m.RemainingBuffPicks = 1
			m.PendingBuffChoices = roll3BuffChoices(m)
		end
		session.Phase = "BuffPick"
		broadcastSessionState(session)
		return
	end

	session.Floor += 1
	setupFloor(session)
end

local function cleanupSession(session: TowerSession)
	session.Ended = true
	activeSessions[session.SessionId] = nil
	TowerArenaBuilder.DestroyArena(session.SessionId)
	for _, m in ipairs(session.Members) do
		if playerToSession[m.Player] == session then
			playerToSession[m.Player] = nil
		end
		if m.Player.Parent == Players then
			local char = m.Player.Character
			if char then
				char:PivotTo(CFrame.new(GameConfig.Worlds.Lobby.SpawnPosition))
			end
			Remotes.GetEvent(Remotes.EventNames.TowerStateSync):FireClient(m.Player, { Phase = "Exited" })
		end
	end
end

local function handleTowerAction(player: Player, payload: any)
	local svc = getServices()
	if not Remotes.Validators.IsTable(payload) or not Remotes.Validators.IsNonEmptyString(payload.Action, 32) then
		return { Success = false, Message = "Invalid TowerAction payload." }
	end
	local action = payload.Action :: string

	if action == "StartRun" then
		if playerToSession[player] then
			return { Success = false, Message = "You are already inside a Tower run." }
		end
		local profile = svc.ProfileManager.GetProfileData(player)
		if not profile then
			return { Success = false, Message = "Profile not ready." }
		end
		local requestedStart = math.max(1, math.floor(tonumber(payload.StartFloor) or 1))
		local unlockedCP = if profile.TowerProgress then profile.TowerProgress.UnlockedCheckpoint else 1
		if requestedStart > unlockedCP then
			requestedStart = unlockedCP
		end
		-- Snap to valid checkpoint (1, 11, 21, 31, 41)
		local startFloor = if requestedStart <= 1 then 1 else (math.floor((requestedStart - 1) / 10) * 10 + 1)
		local isCoop = payload.IsCoop == true

		-- Optional pre-run Consumables
		local useDmgPot = payload.UseDamagePotion == true
		local useDropPot = payload.UseDropPotion == true
		if useDmgPot or useDropPot then
			svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
				if useDmgPot and (data.Materials["DamagePotion"] or 0) >= 1 then
					data.Materials["DamagePotion"] -= 1
				else
					useDmgPot = false
				end
				if useDropPot and (data.Materials["DropPotion"] or 0) >= 1 then
					data.Materials["DropPotion"] -= 1
				else
					useDropPot = false
				end
				return true
			end, nil)
		end

		nextSessionNonce += 1
		local slot = ((nextSessionNonce - 1) % 8) + 1
		local sessionId = string.format("Tower_%d_%d", player.UserId, nextSessionNonce)
		local memberState: PlayerRunState = {
			Player = player,
			Buffs = {},
			PendingBuffChoices = {},
			RemainingBuffPicks = TowerConfig.Rules.CheckpointBuffPicks[startFloor] or 0,
			Placements = {},
			Ready = false,
			EventVote = nil,
			DamagePotionActive = useDmgPot,
			DropPotionActive = useDropPot,
		}

		local session: TowerSession = {
			SessionId = sessionId,
			ArenaSlot = slot,
			ArenaOrigin = TowerArenaBuilder.GetArenaOrigin(slot),
			ArenaFolder = nil,
			IsCoop = isCoop,
			Host = player,
			Members = { memberState },
			Floor = startFloor,
			RoomType = "Combat",
			Phase = if isCoop then "Lobby" else "Prep",
			GridTemplate = TowerConfig.GridTemplates[1],
			ActiveAffix = nil,
			CurrentEvent = nil,
			EventDebuffFloorsRemaining = 0,
			PrepDeadlineClock = 0,
			SpeedMult = 1,
			BattleCtx = nil,
			Ended = false,
		}
		activeSessions[sessionId] = session
		playerToSession[player] = session

		if isCoop then
			broadcastSessionState(session)
			return { Success = true, Message = "Co-op Tower Room created! Waiting for Partner or click Start.", SessionId = sessionId }
		end

		if memberState.RemainingBuffPicks > 0 then
			memberState.PendingBuffChoices = roll3BuffChoices(memberState)
			session.Phase = "BuffPick"
			broadcastSessionState(session)
		else
			setupFloor(session)
		end
		return { Success = true, Message = string.format("Entered Tower Floor %d!", startFloor), SessionId = sessionId }
	end

	if action == "JoinCoop" then
		if playerToSession[player] then
			return { Success = false, Message = "Leave your current Tower session first." }
		end
		-- Find any open Co-op Lobby session
		local targetSession: TowerSession? = nil
		for _, s in pairs(activeSessions) do
			if s.IsCoop and s.Phase == "Lobby" and #s.Members < TowerConfig.Rules.CoopMaxPlayers then
				targetSession = s
				break
			end
		end
		if not targetSession then
			return { Success = false, Message = "No open Co-op Tower rooms found." }
		end
		local s = targetSession :: TowerSession
		local memberState: PlayerRunState = {
			Player = player,
			Buffs = {},
			PendingBuffChoices = {},
			RemainingBuffPicks = TowerConfig.Rules.CheckpointBuffPicks[s.Floor] or 0,
			Placements = {},
			Ready = false,
			EventVote = nil,
			DamagePotionActive = false,
			DropPotionActive = false,
		}
		table.insert(s.Members, memberState)
		playerToSession[player] = s
		broadcastSessionState(s)
		return { Success = true, Message = "Joined Co-op Tower Room!", SessionId = s.SessionId }
	end

	local session = playerToSession[player]
	if not session then
		return { Success = false, Message = "You are not in an active Tower run." }
	end
	local member = findMemberState(session, player)
	if not member then
		return { Success = false, Message = "Session membership error." }
	end

	if action == "StartCoopNow" then
		if session.Host ~= player or session.Phase ~= "Lobby" then
			return { Success = false, Message = "Only the Host can start from Lobby." }
		end
		local needsBuff = false
		for _, m in ipairs(session.Members) do
			if m.RemainingBuffPicks > 0 then
				m.PendingBuffChoices = roll3BuffChoices(m)
				needsBuff = true
			end
		end
		if needsBuff then
			session.Phase = "BuffPick"
			broadcastSessionState(session)
		else
			setupFloor(session)
		end
		return { Success = true, Message = "Co-op Tower run started!" }
	end

	if action == "PlaceUnit" then
		if session.Phase ~= "Prep" then
			return { Success = false, Message = "Units can only be placed during Prep Phase." }
		end
		local guid = payload.UnitGUID
		local col = math.floor(tonumber(payload.Col) or 0)
		local row = math.floor(tonumber(payload.Row) or 0)
		if not Remotes.Validators.IsNonEmptyString(guid, 128) then
			return { Success = false, Message = "Invalid UnitGUID." }
		end
		if col < 1 or col > TowerConfig.Grid.PlayerMaxDeployCol or row < 1 or row > TowerConfig.Grid.Rows then
			return { Success = false, Message = "Place units in the blue deploy zone (Columns 1-2)." }
		end
		for _, w in ipairs(session.GridTemplate.Walls) do
			if w[1] == col and w[2] == row then
				return { Success = false, Message = "That tile is blocked by a wall." }
			end
		end
		local prof = svc.ProfileManager.GetProfileData(player)
		local u = if prof then prof.Units[guid :: string] else nil
		if not u or u.AssignedMineZone ~= nil then
			return { Success = false, Message = "Unit unavailable (or currently in Mine)." }
		end
		-- Enforce max deploy slots
		local count = 0
		for k in pairs(member.Placements) do
			if k ~= guid then
				count += 1
			end
		end
		local maxDeploy = getMaxDeployUnitsForMember(session, player)
		if count >= maxDeploy and member.Placements[guid :: string] == nil then
			return { Success = false, Message = string.format("Max %d units allowed on Grid.", maxDeploy) }
		end
		-- Ensure cell not taken by another unit
		for _, m in ipairs(session.Members) do
			for otherGuid, pos in pairs(m.Placements) do
				if otherGuid ~= guid and pos.Col == col and pos.Row == row then
					return { Success = false, Message = "Tile already occupied." }
				end
			end
		end
		member.Placements[guid :: string] = { Col = col, Row = row }
		broadcastSessionState(session)
		return { Success = true, Message = "Unit placed!" }
	end

	if action == "ReadyCombat" then
		if session.Phase ~= "Prep" then
			return { Success = false, Message = "Not in Prep Phase." }
		end
		member.Ready = true
		local allReady = true
		for _, m in ipairs(session.Members) do
			if not m.Ready then
				allReady = false
				break
			end
		end
		if allReady then
			startCombatPhase(session, false)
		else
			broadcastSessionState(session)
		end
		return { Success = true, Message = "Ready!" }
	end

	if action == "ToggleSpeed" then
		session.SpeedMult = if session.SpeedMult == 1 then 2 else 1
		if session.BattleCtx then
			session.BattleCtx.SpeedMult = session.SpeedMult
		end
		broadcastSessionState(session)
		return { Success = true, Message = string.format("Combat Speed: %dx", session.SpeedMult) }
	end

	if action == "PickBuff" then
		if session.Phase ~= "BuffPick" or member.RemainingBuffPicks <= 0 then
			return { Success = false, Message = "No pending Buff pick." }
		end
		local buffId = payload.BuffId
		local replaceBuffId = payload.ReplaceBuffId
		local valid = false
		for _, id in ipairs(member.PendingBuffChoices) do
			if id == buffId then
				valid = true
				break
			end
		end
		if not valid then
			return { Success = false, Message = "Invalid Buff choice." }
		end
		local curLv = member.Buffs[buffId :: string] or 0
		if curLv == 0 and countOwnedBuffSlots(member.Buffs) >= TowerConfig.Rules.MaxRoguelikeBuffSlots then
			if Remotes.Validators.IsNonEmptyString(replaceBuffId, 64) and member.Buffs[replaceBuffId :: string] then
				member.Buffs[replaceBuffId :: string] = nil
			else
				return { Success = false, Message = "Buff slots full (8/8). Choose a buff to replace or upgrade an existing one." }
			end
		end
		member.Buffs[buffId :: string] = curLv + 1
		member.RemainingBuffPicks -= 1
		if member.RemainingBuffPicks > 0 then
			member.PendingBuffChoices = roll3BuffChoices(member)
		else
			member.PendingBuffChoices = {}
		end

		local allDone = true
		for _, m in ipairs(session.Members) do
			if m.RemainingBuffPicks > 0 then
				allDone = false
				break
			end
		end
		if allDone then
			-- If this was a 5-floor milestone pick (not starting checkpoint compensation), advance floor
			if session.ArenaFolder ~= nil then
				session.Floor += 1
			end
			setupFloor(session)
		else
			broadcastSessionState(session)
		end
		return { Success = true, Message = "Roguelike Buff applied!" }
	end

	if action == "RerollBuffs" then
		if session.Phase ~= "BuffPick" or member.RemainingBuffPicks <= 0 then
			return { Success = false, Message = "No pending Buff pick." }
		end
		local spent = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			local scrolls = data.Materials["BuffRerollScroll"] or 0
			if scrolls < 1 then
				return false
			end
			data.Materials["BuffRerollScroll"] = scrolls - 1
			return true
		end, nil)
		if not spent then
			return { Success = false, Message = "Requires 1 Buff Reroll Scroll." }
		end
		member.PendingBuffChoices = roll3BuffChoices(member)
		broadcastSessionState(session)
		return { Success = true, Message = "Buff choices rerolled!" }
	end

	if action == "ClaimTreasure" then
		if session.Phase ~= "Treasure" then
			return { Success = false, Message = "Not in a Treasure Room." }
		end
		local gemGain = 25 + math.floor(session.Floor * 2.5)
		local coinGain = 150 + session.Floor * 25
		for _, m in ipairs(session.Members) do
			svc.ProfileManager.MutateProfile(m.Player, function(data: Types.PlayerProfileData): boolean
				data.Currencies.Gems = (data.Currencies.Gems or 0) + gemGain
				data.Currencies.TowerCoin = (data.Currencies.TowerCoin or data.Currencies.Gold or 0) + coinGain
				data.Currencies.Gold = data.Currencies.TowerCoin
				if rng:NextNumber() < 0.45 then
					data.Materials["PotentialStone"] = (data.Materials["PotentialStone"] or 0) + 1
				end
				return true
			end, nil)
		end
		advanceAfterFloorClear(session)
		return { Success = true, Message = string.format("Treasure opened! +%d Gems, +%d TowerCoin!", gemGain, coinGain) }
	end

	if action == "ResolveEvent" then
		if session.Phase ~= "MysteryEvent" or not session.CurrentEvent then
			return { Success = false, Message = "Not in a Mystery Event room." }
		end
		local choiceId = payload.ChoiceId
		if not Remotes.Validators.IsNonEmptyString(choiceId, 64) then
			return { Success = false, Message = "Invalid ChoiceId." }
		end
		member.EventVote = choiceId :: string

		-- Check if all voted (or Solo)
		local allVoted = true
		for _, m in ipairs(session.Members) do
			if m.EventVote == nil then
				allVoted = false
				break
			end
		end
		if not allVoted then
			broadcastSessionState(session)
			return { Success = true, Message = "Vote recorded! Waiting for partner." }
		end

		-- Resolve winning choice (Host breaks ties)
		local hostState = findMemberState(session, session.Host)
		local winningChoiceId = if hostState and hostState.EventVote then hostState.EventVote else member.EventVote
		local chosen: TowerConfig.MysteryEventChoice? = nil
		for _, c in ipairs(session.CurrentEvent.Choices) do
			if c.ChoiceId == winningChoiceId then
				chosen = c
				break
			end
		end
		if not chosen then
			chosen = session.CurrentEvent.Choices[1]
		end
		local ch = chosen :: TowerConfig.MysteryEventChoice

		if ch.OutcomeType == "BonusBattle" then
			autoPopulateDefaultPlacements(session)
			startCombatPhase(session, true)
			return { Success = true, Message = "Ambush Rescue Battle started!" }
		end

		for _, m in ipairs(session.Members) do
			svc.ProfileManager.MutateProfile(m.Player, function(data: Types.PlayerProfileData): boolean
				if ch.TowerCoinCost and ch.TowerCoinCost > 0 then
					local coin = data.Currencies.TowerCoin or data.Currencies.Gold or 0
					if coin < ch.TowerCoinCost then
						return false
					end
					data.Currencies.TowerCoin = coin - ch.TowerCoinCost
					data.Currencies.Gold = data.Currencies.TowerCoin
				end
				if ch.TowerCoinReward and ch.TowerCoinReward > 0 then
					data.Currencies.TowerCoin = (data.Currencies.TowerCoin or data.Currencies.Gold or 0) + ch.TowerCoinReward
					data.Currencies.Gold = data.Currencies.TowerCoin
				end
				if ch.GemReward and ch.GemReward > 0 then
					data.Currencies.Gems = (data.Currencies.Gems or 0) + ch.GemReward
				end
				if ch.ItemRewardId and ch.ItemRewardQty then
					data.Materials[ch.ItemRewardId] = (data.Materials[ch.ItemRewardId] or 0) + ch.ItemRewardQty
				end
				return true
			end, nil)

			if ch.GrantRandomBuff then
				local picks = roll3BuffChoices(m)
				if #picks > 0 then
					local bId = picks[1]
					m.Buffs[bId] = (m.Buffs[bId] or 0) + 1
				end
			end
		end

		if ch.DebuffFloors and ch.DebuffFloors > 0 then
			session.EventDebuffFloorsRemaining += ch.DebuffFloors
		end
		advanceAfterFloorClear(session)
		return { Success = true, Message = "Event resolved!" }
	end

	if action == "Leave" then
		cleanupSession(session)
		return { Success = true, Message = "Returned to Lobby." }
	end

	return { Success = false, Message = "Unsupported TowerAction." }
end

function TowerModeService.Init(serviceRegistry: Types.ServiceRegistry)
	services = serviceRegistry
end

function TowerModeService.Start()
	if started then
		return
	end
	started = true

	Remotes.GetFunction(Remotes.FunctionNames.TowerAction).OnServerInvoke = handleTowerAction

	Players.PlayerRemoving:Connect(function(player: Player)
		local s = playerToSession[player]
		if s then
			cleanupSession(s)
		end
	end)

	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		simAccumulator += dt
		syncAccumulator += dt

		if simAccumulator >= 0.1 then
			local stepDt = simAccumulator
			simAccumulator = 0
			local now = os.clock()

			for _, session in pairs(activeSessions) do
				if not session.Ended then
					if session.Phase == "Prep" and session.IsCoop and session.PrepDeadlineClock > 0 and now >= session.PrepDeadlineClock then
						startCombatPhase(session, false)
					elseif session.Phase == "Combat" and session.BattleCtx then
						local status = TowerGridEngine.Step(session.BattleCtx, stepDt)
						if status == "Victory" then
							grantFloorClearRewards(session)
							advanceAfterFloorClear(session)
						elseif status == "Defeat" then
							session.Phase = "Defeat"
							broadcastSessionState(session)
						end
					end
				end
			end
		end

		if syncAccumulator >= 0.5 then
			syncAccumulator = 0
			for _, session in pairs(activeSessions) do
				if not session.Ended and (session.Phase == "Combat" or session.Phase == "Prep") then
					broadcastSessionState(session)
				end
			end
		end
	end)
end

return TowerModeService
