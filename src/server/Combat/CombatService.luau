--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local PlaceConfig = require(ReplicatedStorage.Shared.PlaceConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local GridPathfinder = require(ReplicatedStorage.Shared.GridPathfinder)
local SynergyResolver = require(script.Parent.SynergyResolver)
local Battle = require(script.Parent.BattleAdapter)
local Resolver = require(script.Parent.CombatResolver)
local Status = require(script.Parent.StatusEffectSystem)
local UnitPassives = require(script.Parent.UnitPassives)
local ConsumableService = require(script.Parent.Parent.Data.ConsumableService)
local nextBattleId = 0

local BASE_WALK_SPEED = 16
local SPRINT_WALK_SPEED = 26
local UNIT_MELEE_RANGE = 6.2
local UNIT_RANGED_RANGE = 28.0
local ENEMY_SYNC_RADIUS = 300
local SYNC_INTERVAL_SECONDS = 0.15
local FORMATION_RADIUS = 8.0
local TELEPORT_SNAP_DISTANCE = 60
local IDLE_SEARCH_RETRY_SECONDS = 0.25
local MIN_UNIT_ATTACK_INTERVAL = 0.55
local MAX_UNIT_ATTACK_INTERVAL = 1.15
local BASE_SPEED_DIVISOR = 20
local DEFAULT_ATTACKS_PER_SKILL = 8
local MAX_DAMAGE_EVENTS_PER_SYNC = 40
local MAX_SKILL_EVENTS_PER_SYNC = 20

type BuffEntry = {
	BonusValue: number,
	ExpiresAt: number,
}

export type DamageNumberEvent = {
	Position: Vector3,
	Damage: number,
	Amount: number,
	IsCrit: boolean,
	IsSkill: boolean,
	IsBlackFlash: boolean?,
	ComboStep: number?,
	SourceType: string,
	AttackerUnitGUID: string?,
	TargetEnemyUID: string?,
	Timestamp: number,
}

export type SkillEventPayload = {
	CasterGUID: string,
	UnitOrSkillId: string,
	TargetPos: Vector3,
	TargetType: string,
	Timestamp: number,
}

type PlayerCombatSession = {
	Player: Player,
	Mode: Types.ActiveMode,
	ArenaId: string?,
	ArenaOrigin: Vector3?,
	BlockedMap: { [string]: boolean },
	BattleActive: boolean,
	BattleId: number?,
	Runtime: Battle.Runtime?,
	Synergy: Types.TeamSynergy?,
	ComboSteps: { [string]: number },
	TempSoulLevels: number,
	AttacksPerSkill: number,
	IgnoreObstacles: boolean,
	RunHPPct: number,
	RunSpeedPct: number,
	RunCritBonus: number,
	RunAoEMult: number,
	UnitArcaneBonuses: { [string]: { DmgPct: number, HPPct: number } },
	IsSprinting: boolean,
	SquadInitialized: boolean,
	SquadStates: { [string]: Types.UnitCombatRuntimeState },
	SquadOrder: { string },
	UnitTemplates: { [string]: Types.UnitInstance },
	UnitNextAttackClock: { [string]: number },
	UnitSkillEndClock: { [string]: number },
	Buffs: { [string]: BuffEntry },
	PendingDamageNumbers: { DamageNumberEvent },
	PendingSkillEvents: { SkillEventPayload },
	LastSyncClock: number,
	LastEnemyPatternClock: number?,
	CharacterConn: RBXScriptConnection?,
}

local CombatService = {}

local serviceRegistry: Types.ServiceRegistry? = nil
local sessions: { [Player]: PlayerCombatSession } = {}
local started = false
local rng = Random.new()

local combatStateSyncEvent: RemoteEvent? = nil

local function getCommanderParts(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = if root and root:IsA("BasePart") then root else nil
	return rootPart, humanoid
end

local function computeFormationPosition(cmdPos: Vector3, cmdLook: Vector3, index: number, total: number): Vector3
	local flatForward = Vector3.new(cmdLook.X, 0, cmdLook.Z)
	if flatForward.Magnitude < 0.01 then
		flatForward = Vector3.new(0, 0, -1)
	else
		flatForward = flatForward.Unit
	end
	local flatRight = Vector3.new(-flatForward.Z, 0, flatForward.X)

	local angle = 0
	if total > 1 then
		local halfSpread = math.rad(math.min(78, 26 * (total - 1)))
		local t = (index - 1) / (total - 1)
		angle = -halfSpread + (2 * halfSpread * t)
	end

	local radius = FORMATION_RADIUS + math.max(0, total - 2) * 0.85
	local offset = (-flatForward * math.cos(angle) + flatRight * math.sin(angle)) * radius
	return cmdPos + offset
end

local function isArenaCombatMode(mode: Types.ActiveMode): boolean
	return mode == "Tower" or mode == "Raid"
end

local function applyCommanderWalkSpeed(session: PlayerCombatSession)
	local _, humanoid = getCommanderParts(session.Player)
	if not humanoid then
		return
	end
	if isArenaCombatMode(session.Mode) then
		humanoid.WalkSpeed = 0
		return
	end
	humanoid.WalkSpeed = if session.IsSprinting then SPRINT_WALK_SPEED else BASE_WALK_SPEED
end

local function bindCharacter(session: PlayerCombatSession, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		local waited = character:WaitForChild("Humanoid", 5)
		if waited and waited:IsA("Humanoid") then
			humanoid = waited
		end
	end
	if not session.Player:IsDescendantOf(Players) or session.Player.Character ~= character then
		return
	end
	applyCommanderWalkSpeed(session)
end

local function getOrCreateSession(player: Player): PlayerCombatSession?
	local existing = sessions[player]
	if existing then
		return existing
	end
	if not player:IsDescendantOf(Players) then
		return nil
	end

	local session: PlayerCombatSession = {
		Player = player,
		Mode = "Lobby",
		ArenaId = "Lobby",
		ArenaOrigin = nil,
		BlockedMap = {},
		BattleActive = false,
		ComboSteps = {},
		TempSoulLevels = 0,
		AttacksPerSkill = DEFAULT_ATTACKS_PER_SKILL,
		IgnoreObstacles = false,
		RunHPPct = 0,
		RunSpeedPct = 0,
		RunCritBonus = 0,
		RunAoEMult = 1.0,
		UnitArcaneBonuses = {},
		IsSprinting = false,
		SquadInitialized = false,
		SquadStates = {},
		SquadOrder = {},
		UnitTemplates = {},
		UnitNextAttackClock = {},
		UnitSkillEndClock = {},
		Buffs = {},
		PendingDamageNumbers = {},
		PendingSkillEvents = {},
		LastSyncClock = os.clock() - (rng:NextNumber() * SYNC_INTERVAL_SECONDS),
		CharacterConn = nil,
	}
	sessions[player] = session

	player:SetAttribute("CombatMode", "Lobby")
	player:SetAttribute("ArenaId", "Lobby")
	player:SetAttribute("IsSprinting", false)
	player:SetAttribute("MineCutsceneActive", false)
	player:GetAttributeChangedSignal("MineCutsceneActive"):Connect(function()
		applyCommanderWalkSpeed(session)
	end)

	session.CharacterConn = player.CharacterAdded:Connect(function(character: Model)
		task.spawn(bindCharacter, session, character)
	end)
	if player.Character then
		task.spawn(bindCharacter, session, player.Character)
	end

	return session
end

local function clearBattle(session: PlayerCombatSession)
	local runtime = session.Runtime
	if runtime then
		Battle.Clear(runtime)
		session.Runtime = nil
	end
	session.BattleActive = false
	session.BattleId = nil
	session.Synergy = nil
	table.clear(session.ComboSteps)
end

local function cleanupPlayerSession(player: Player)
	local session = sessions[player]
	if session then
		clearBattle(session)
		if session.CharacterConn then
			session.CharacterConn:Disconnect()
			session.CharacterConn = nil
		end
		table.clear(session.SquadStates)
		table.clear(session.SquadOrder)
		table.clear(session.UnitTemplates)
		table.clear(session.UnitNextAttackClock)
		table.clear(session.UnitSkillEndClock)
		table.clear(session.Buffs)
		table.clear(session.PendingDamageNumbers)
		table.clear(session.PendingSkillEvents)
		sessions[player] = nil
	end
	Remotes.CleanupPlayer(player)
end

local function pushDamageNumberInternal(session: PlayerCombatSession, eventData: DamageNumberEvent)
	if #session.PendingDamageNumbers >= MAX_DAMAGE_EVENTS_PER_SYNC then
		table.remove(session.PendingDamageNumbers, 1)
	end
	table.insert(session.PendingDamageNumbers, eventData)
end

local function pushSkillEventInternal(session: PlayerCombatSession, eventData: SkillEventPayload)
	if #session.PendingSkillEvents >= MAX_SKILL_EVENTS_PER_SYNC then
		table.remove(session.PendingSkillEvents, 1)
	end
	table.insert(session.PendingSkillEvents, eventData)
end

function CombatService.GetPlayerMode(player: Player): Types.ActiveMode
	local session = sessions[player]
	if session then
		return session.Mode
	end
	return "Lobby"
end

function CombatService.SetPlayerMode(player: Player, mode: Types.ActiveMode, arenaId: string?)
	local session = getOrCreateSession(player)
	if not session then
		return
	end
	local destination = if arenaId and arenaId ~= "" then arenaId else mode
	if session.ArenaId ~= destination or not isArenaCombatMode(mode) then
		clearBattle(session)
	end
	session.Mode = mode
	session.ArenaId = destination
	if not isArenaCombatMode(mode) then
		session.ArenaOrigin = nil
		session.BlockedMap = {}
		session.TempSoulLevels = 0
		session.AttacksPerSkill = DEFAULT_ATTACKS_PER_SKILL
		session.IgnoreObstacles = false
		session.RunHPPct = 0
		session.RunSpeedPct = 0
		session.RunCritBonus = 0
		session.RunAoEMult = 1.0
		session.UnitArcaneBonuses = {}
	end
	player:SetAttribute("CombatMode", mode)
	player:SetAttribute("ArenaId", session.ArenaId)
	applyCommanderWalkSpeed(session)
end

function CombatService.SetBattleActive(player: Player, active: boolean)
	local session = sessions[player]
	if not session or session.BattleActive == active then
		return
	end
	if not active then
		clearBattle(session)
		return
	end
	local deployed: { SynergyResolver.Member } = {}
	for guid, state in session.SquadStates do
		local def = GameConfig.Units[state.UnitId]
		if def and session.UnitTemplates[guid] and not state.IsMining and not state.IsKnockedOut and state.CurrentHP > 0 then
			table.insert(deployed, { UnitId = state.UnitId, Series = def.Series, Role = def.Role })
		end
	end
	local synergy = SynergyResolver.Resolve(deployed)
	session.Synergy = synergy
	nextBattleId += 1
	session.BattleId = nextBattleId
	local runtime = Battle.Start(
		assert(serviceRegistry, "Missing combat services"), player, assert(session.ArenaId, "Missing arena"),
		assert(session.ArenaOrigin, "Missing arena origin"), nextBattleId, session.SquadStates, session.AttacksPerSkill,
		session.BlockedMap,
		if serviceRegistry then serviceRegistry.ProfileManager.GetProfileData(player) else nil
	)
	session.Runtime = runtime
	SynergyResolver.Install(runtime.State, synergy)
	Resolver.Open(runtime.State)
	session.BattleActive = true
end

function CombatService.GetBattleSummary(player: Player): Types.BattleSummary?
	local session = sessions[player]
	local runtime = if session then session.Runtime else nil
	return if runtime then Resolver.Snapshot(runtime.State, os.clock()) else nil
end

function CombatService.GetFloorRewardModifier(player: Player): number
	local session = sessions[player]
	local services = serviceRegistry
	if not session or not services or not session.Runtime then return 0 end
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then return 0 end
	local ownedIds: { string } = {}
	for guid, unit in session.UnitTemplates do
		if profile.Units[guid] and session.Runtime.State.Actors["U:" .. guid] then
			table.insert(ownedIds, unit.UnitId)
		end
	end
	return UnitPassives.GetOwnedBulmaBonus(ownedIds)
end

function CombatService.EnemyAttack(player: Player, enemyUID: string, guid: string, amount: number)
	local session = sessions[player]
	if not session or not session.Runtime then return end
	local runtime = session.Runtime
	if Battle.IsEnemyBusy(runtime, enemyUID) then return end
	local battle = runtime.State
	local target = session.SquadStates[guid]
	local key = "E:" .. enemyUID
	if not target or Resolver.Disabled(battle,key) then return end
	local result = Resolver.ApplyDamage(battle, Resolver.Request(key,"U:" .. guid,"Basic",amount,key .. ":" .. os.clock()))
	if result.Applied then
		Battle.OnEnemyBasicHit(runtime, enemyUID, guid)
	end
	if result.HPRemoved > 0 then
		CombatService.PushDamageNumber(player,target.Position,result.HPRemoved,false,false,guid,false)
	end
end

function CombatService.SetTowerCombatModifiers(
	player: Player,
	mods: {
		RunDamagePct: number?,
		RunHPPct: number?,
		RunSpeedPct: number?,
		RunCritBonus: number?,
		TempSoulLevels: number?,
		AttacksPerSkill: number?,
		IgnoreObstacles: boolean?,
		RunAoEMult: number?,
		UnitArcaneBonuses: { [string]: { DmgPct: number, HPPct: number } }?,
	}
)
	local session = getOrCreateSession(player)
	if not session then
		return
	end
	session.TempSoulLevels = mods.TempSoulLevels or 0
	session.AttacksPerSkill = mods.AttacksPerSkill or DEFAULT_ATTACKS_PER_SKILL
	session.IgnoreObstacles = mods.IgnoreObstacles == true
	session.RunHPPct = mods.RunHPPct or 0
	session.RunSpeedPct = mods.RunSpeedPct or 0
	session.RunCritBonus = mods.RunCritBonus or 0
	session.RunAoEMult = mods.RunAoEMult or 1.0
	session.UnitArcaneBonuses = mods.UnitArcaneBonuses or {}
	if mods.RunDamagePct and mods.RunDamagePct ~= 0 then
		CombatService.ApplySquadBuff(player, "TowerRunDamage", mods.RunDamagePct, 99999)
	else
		session.Buffs["TowerRunDamage"] = nil
	end
end

function CombatService.GetSquadRuntimeStates(player: Player): { [string]: Types.UnitCombatRuntimeState }
	local session = getOrCreateSession(player)
	if not session then
		return {}
	end
	return session.SquadStates
end

function CombatService.GetActiveBuffMultipliers(player: Player): { [string]: number }
	local session = sessions[player]
	if not session then
		return {}
	end
	local now = os.clock()
	local result: { [string]: number } = {}
	for key, entry in pairs(session.Buffs) do
		if entry.ExpiresAt > now and entry.BonusValue ~= 0 then
			result[key] = entry.BonusValue
		else
			session.Buffs[key] = nil
		end
	end
	return result
end

function CombatService.GetActiveBuffSnapshot(player: Player): ({ [string]: number }, { [string]: number })
	local session = sessions[player]
	if not session then
		return {}, {}
	end
	local now = os.clock()
	local multipliers: { [string]: number } = {}
	local durations: { [string]: number } = {}
	for key, entry in pairs(session.Buffs) do
		local remaining = entry.ExpiresAt - now
		if remaining > 0 and entry.BonusValue ~= 0 then
			multipliers[key] = entry.BonusValue
			durations[key] = remaining
		else
			session.Buffs[key] = nil
		end
	end
	return multipliers, durations
end

function CombatService.ApplySquadBuff(player: Player, buffKey: string, bonusValue: number, durationSec: number)
	if not Remotes.Validators.IsNonEmptyString(buffKey, 64) then
		return
	end
	if not Remotes.Validators.IsNumber(bonusValue) or not Remotes.Validators.IsNumber(durationSec) then
		return
	end
	local session = getOrCreateSession(player)
	if not session then
		return
	end
	if durationSec <= 0 then
		session.Buffs[buffKey] = nil
		return
	end
	session.Buffs[buffKey] = {
		BonusValue = bonusValue,
		ExpiresAt = os.clock() + durationSec,
	}
end

function CombatService.RestoreSquadFullHP(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	for _, state in pairs(session.SquadStates) do
		state.IsKnockedOut = false
		state.CurrentHP = state.MaxHP
		state.ShieldHP = 0
		state.AttackCounter = 0
	end
end

function CombatService.RebuildSquadRuntime(
	player: Player,
	customPlacements: { [string]: Vector3 }?,
	customSquadUnits: { Types.UnitInstance }?,
	customObstacles: { Types.TowerObstacle }?,
	arenaOrigin: Vector3?,
	tempSoulLevels: number?
)
	local services = serviceRegistry
	if not services then
		return
	end
	local session = getOrCreateSession(player)
	if not session or session.BattleActive then
		return
	end
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return
	end

	session.SquadInitialized = true
	if arenaOrigin then
		session.ArenaOrigin = arenaOrigin
	end
	if customObstacles then
		session.BlockedMap = GridPathfinder.BuildBlockedMap(customObstacles)
	end
	if tempSoulLevels ~= nil then
		session.TempSoulLevels = tempSoulLevels
	end

	local cmdRoot = getCommanderParts(player)
	local cmdPos = if cmdRoot then cmdRoot.Position else GameConfig.Lobby.SpawnPosition
	local cmdLook = if cmdRoot then cmdRoot.CFrame.LookVector else Vector3.new(0, 0, -1)

	local unitList: { Types.UnitInstance } = {}
	if customSquadUnits then
		unitList = customSquadUnits
	else
		local seen: { [string]: boolean } = {}
		for _, unitGUID in ipairs(profile.ActiveSquad) do
			if not seen[unitGUID] and profile.Units[unitGUID] then
				seen[unitGUID] = true
				table.insert(unitList, profile.Units[unitGUID])
			end
		end
	end

	local newStates: { [string]: Types.UnitCombatRuntimeState } = {}
	local newOrder: { string } = {}
	local newTemplates: { [string]: Types.UnitInstance } = {}
	local newAttackClocks: { [string]: number } = {}
	local newSkillEndClocks: { [string]: number } = {}
	local total = #unitList

	for idx, unit in ipairs(unitList) do
		local unitGUID = unit.GUID
		table.insert(newOrder, unitGUID)
		newTemplates[unitGUID] = unit

		local arcane = session.UnitArcaneBonuses[unitGUID]
		local arcaneHP = if arcane then arcane.HPPct else 0
		local stats = StatCalculator.CalculateUnitFinalStats(
			unit,
			profile,
			0,
			session.TempSoulLevels,
			session.RunHPPct + arcaneHP,
			session.RunSpeedPct,
			session.RunCritBonus
		)
		local placedPos = if customPlacements and customPlacements[unitGUID]
			then customPlacements[unitGUID]
			else computeFormationPosition(cmdPos, cmdLook, idx, total)

		local gridRow: number? = nil
		local gridCol: number? = nil
		if session.ArenaOrigin then
			local r, c = GridPathfinder.WorldToGrid(session.ArenaOrigin, placedPos)
			gridRow = r
			gridCol = c
		end

		newStates[unitGUID] = {
			GUID = unitGUID,
			UnitId = unit.UnitId,
			CurrentHP = stats.MaxHP,
			MaxHP = stats.MaxHP,
			ShieldHP = 0,
			AttackCounter = 0,
			IsKnockedOut = false,
			Position = placedPos,
			GridRow = gridRow,
			GridCol = gridCol,
		}
		newAttackClocks[unitGUID] = 0
		newSkillEndClocks[unitGUID] = 0
	end

	if session.Runtime then clearBattle(session) end
	session.SquadStates = newStates
	session.SquadOrder = newOrder
	session.UnitTemplates = newTemplates
	session.UnitNextAttackClock = newAttackClocks
	session.UnitSkillEndClock = newSkillEndClocks
	applyCommanderWalkSpeed(session)
end

function CombatService.PushDamageNumber(
	player: Player,
	position: Vector3,
	damage: number,
	isCrit: boolean?,
	isSkill: boolean?,
	targetEnemyUID: string?,
	isBlackFlash: boolean?
)
	local session = sessions[player]
	if not session then
		return
	end
	local roundedDamage = math.max(0, math.floor(damage + 0.5))
	pushDamageNumberInternal(session, {
		Position = position,
		Damage = roundedDamage,
		Amount = roundedDamage,
		IsCrit = isCrit == true,
		IsSkill = isSkill == true,
		IsBlackFlash = isBlackFlash == true,
		SourceType = if isSkill then "UnitSkill" else "UnitAttack",
		TargetEnemyUID = targetEnemyUID,
		Timestamp = workspace:GetServerTimeNow(),
	})
end

local function onToggleSprint(player: Player, payload: any)
	if not Remotes.CheckRateLimit(player, "ToggleSprint", 15, 1.0) then
		return
	end
	local session = getOrCreateSession(player)
	if not session then
		return
	end
	local nextSprint = if type(payload) == "boolean"
		then payload
		elseif type(payload) == "table" and type(payload.IsSprinting) == "boolean" then payload.IsSprinting
		else not session.IsSprinting
	session.IsSprinting = nextSprint
	player:SetAttribute("IsSprinting", nextSprint)
	applyCommanderWalkSpeed(session)
end

local function stepTowerCombat(session: PlayerCombatSession, profile: Types.PlayerProfileData, dt: number, now: number)
	local player = session.Player
	local origin = session.ArenaOrigin or Vector3.zero

	local runtime = session.Runtime
	if not session.BattleActive or not runtime then return end
	local battle = runtime.State
	local steps = 0
	while now - battle.Now >= 0.05 do
		if steps >= 20 or not Resolver.Step(battle,battle.Now + 0.05) then return end
		steps += 1
	end
	if (now - (session.LastEnemyPatternClock or 0)) >= 0.20 then
		session.LastEnemyPatternClock = now
		Battle.StepEnemyPatterns(runtime, now)
	end

	local activeBuffs = CombatService.GetActiveBuffMultipliers(player)
	local freeDmgBonus = ConsumableService.GetActiveDamageBonus(profile)
	local baseRunDmg = (activeBuffs.DamageBuff or 0) + (activeBuffs.TowerRunDamage or 0) + freeDmgBonus
	local speedBuff = activeBuffs.SpeedBuff or 0

	for _, unitGUID in ipairs(session.SquadOrder) do
		local state = session.SquadStates[unitGUID]
		local unitInst = session.UnitTemplates[unitGUID] or profile.Units[unitGUID]
		if state and unitInst and not state.IsKnockedOut and state.CurrentHP > 0 then
			local key = "U:" .. unitGUID
			local actor = battle.Actors[key]
			if not actor or battle.Casts[key] or Resolver.Disabled(battle, key) then continue end
			local def = GameConfig.Units[state.UnitId]
			local priority: Types.TargetPriority = def.TargetPriority or "Nearest"
			if priority == "LowestHPAlly" then priority = "Nearest" end
			local selected = Resolver.Select(battle, key, priority, actor.Focus, nil)
			local target = if selected then runtime.Enemies[selected.Key] else nil
			if target then
				local isRanged = if def.AttackRangeType then def.AttackRangeType ~= "Melee" else GameConfig.RANGED_STANDOFF_UNITS[state.UnitId] == true
				local attackRange = actor.RangeOverride or def.AttackRangeStuds or (if isRanged then UNIT_RANGED_RANGE else UNIT_MELEE_RANGE)
				local dist = math.sqrt((target.Position.X - state.Position.X)^2 + (target.Position.Z - state.Position.Z)^2)
				local hasLoS = session.IgnoreObstacles
					or (not isRanged)
					or GridPathfinder.HasLineOfSight(origin, state.Position, target.Position, session.BlockedMap)

				if dist > attackRange or (isRanged and not hasLoS) then
					local waypoint = GridPathfinder.GetNextWaypoint(origin, state.Position, target.Position, session.BlockedMap)
					if not GridPathfinder.HasLineOfSight(origin, state.Position, waypoint, session.BlockedMap) then
						if Status.Get(battle.Status, key, "Taunt") then Status.Remove(battle.Status, key, "Taunt", "Unreachable") end
						continue
					end
					local delta = Vector3.new(waypoint.X - state.Position.X, 0, waypoint.Z - state.Position.Z)
					if delta.Magnitude > 0.05 then
						local moveSpeed = 16 * (1 + session.RunSpeedPct) * (1 - Status.Value(battle.Status, key, "Slow", "Move"))
						local step = math.min(delta.Magnitude, moveSpeed * dt)
						state.Position = state.Position + delta.Unit * step
						local r, c = GridPathfinder.WorldToGrid(origin, state.Position)
						state.GridRow = r
						state.GridCol = c
					end
				else
					local nextAttack = session.UnitNextAttackClock[unitGUID] or 0
					if now >= nextAttack then
						local arcane = session.UnitArcaneBonuses[unitGUID]
						local arcaneDmg = if arcane then arcane.DmgPct else 0
						local arcaneHP = if arcane then arcane.HPPct else 0
						local stats = StatCalculator.CalculateUnitFinalStats(
							unitInst,
							profile,
							baseRunDmg + arcaneDmg,
							session.TempSoulLevels,
							session.RunHPPct + arcaneHP,
							session.RunSpeedPct,
							session.RunCritBonus
						)
						actor.Attack = stats.Damage
						actor.CritRate = stats.CritRate + (actor.CritBonus or 0)
						actor.CritDamage = stats.CritDamage
						local effectiveSpeed = math.max(1, stats.Speed * (1 + speedBuff + Status.Value(battle.Status,key,"Haste")) * (1 - Status.Value(battle.Status,key,"Slow","Attack")))
						local interval = math.clamp(BASE_SPEED_DIVISOR / effectiveSpeed, MIN_UNIT_ATTACK_INTERVAL, MAX_UNIT_ATTACK_INTERVAL)

						local actorThreshold = actor.Threshold or session.AttacksPerSkill
						if state.AttackCounter < actorThreshold then
							session.UnitNextAttackClock[unitGUID] = now + interval

							local isCrit = rng:NextNumber() < actor.CritRate
							local request = Resolver.Request(key, "E:" .. target.EnemyUID, "Basic", stats.Damage, key .. ":" .. now)
							request.IsCrit = isCrit
							request.IsRanged = isRanged
							local result = Resolver.ApplyDamage(battle, request)
							if result.Applied then
								local finalDamage = result.HPRemoved
								state.AttackCounter = math.min(actorThreshold, state.AttackCounter + 1)
								local comboStep = (session.ComboSteps[unitGUID] or 0) % 4 + 1
								session.ComboSteps[unitGUID] = comboStep
								pushDamageNumberInternal(session, {
									Position = target.Position,
									Damage = finalDamage,
									Amount = finalDamage,
									IsCrit = isCrit,
									IsSkill = false,
									IsBlackFlash = false,
									ComboStep = comboStep,
									SourceType = "UnitAttack",
									AttackerUnitGUID = unitGUID,
									TargetEnemyUID = target.EnemyUID,
									Timestamp = workspace:GetServerTimeNow(),
								})
							end
						else
							Battle.Cast(runtime, state, target, session.RunAoEMult, now)
						end
					end
				end
			end
		end
	end
end

function CombatService.CastUltimate(player: Player, guid: string, targetUID: string?): boolean
	local session = sessions[player]
	if not session or not session.Runtime or not targetUID then return false end
	local runtime = session.Runtime
	local target = runtime.Enemies["E:" .. targetUID]
	local unit = session.SquadStates[guid]
	if not target or not unit or not runtime.State.Actors["U:" .. guid] then return false end
	return Battle.Cast(runtime, unit, target, session.RunAoEMult, os.clock())
end

local function stepLobbyFormation(session: PlayerCombatSession, profile: Types.PlayerProfileData, dt: number, now: number)
	local services = serviceRegistry :: Types.ServiceRegistry
	local player = session.Player
	local cmdRoot = getCommanderParts(player)
	if not cmdRoot then
		return
	end

	local rootPos = cmdRoot.Position
	local rootLook = cmdRoot.CFrame.LookVector
	local total = #session.SquadOrder

	-- Allow sparring with Lobby Training Dummies when standing close (< 18 studs)
	local nearbyDummy = services.EnemyAIService.GetNearestAliveEnemy("Lobby", rootPos, 18)
	if nearbyDummy and not session.Runtime then
		nextBattleId += 1
		session.Runtime = Battle.Start(services, player, "Lobby", rootPos, nextBattleId, session.SquadStates, DEFAULT_ATTACKS_PER_SKILL)
	end
	local runtime = session.Runtime
	if runtime then
		if not Resolver.Step(runtime.State, now) then return end
		if not nearbyDummy and not next(runtime.State.Casts) and #runtime.State.Status.Active == 0 then
			clearBattle(session)
		end
	end

	for idx, unitGUID in ipairs(session.SquadOrder) do
		local state = session.SquadStates[unitGUID]
		if state then
			local isCastingSkill = (session.UnitSkillEndClock[unitGUID] or 0) > now
			local targetPos = if nearbyDummy
				then GameConfig.ComputeCombatEngagePos(nearbyDummy.Position, rootPos, idx, total, state.UnitId, isCastingSkill)
				else computeFormationPosition(rootPos, rootLook, idx, total)
			if (state.Position - targetPos).Magnitude > TELEPORT_SNAP_DISTANCE then
				state.Position = targetPos
			else
				state.Position = state.Position:Lerp(targetPos, math.min(1, dt * 10))
			end

			if nearbyDummy and runtime then
				local nextAttack = session.UnitNextAttackClock[unitGUID] or 0
				if now >= nextAttack then
					local unitInst = profile.Units[unitGUID]
					if unitInst then
						local buffs = CombatService.GetActiveBuffMultipliers(player)
						local stats = StatCalculator.CalculateUnitFinalStats(unitInst, profile, buffs.DamageBuff or 0)
						local key = "U:" .. unitGUID
						local actor = runtime.State.Actors[key]
						if not actor or runtime.State.Casts[key] then continue end
						actor.Attack = stats.Damage
						actor.CritRate = stats.CritRate
						actor.CritDamage = stats.CritDamage
						local interval = math.clamp(BASE_SPEED_DIVISOR / math.max(1, stats.Speed), MIN_UNIT_ATTACK_INTERVAL, MAX_UNIT_ATTACK_INTERVAL)
						if state.AttackCounter < DEFAULT_ATTACKS_PER_SKILL then
							session.UnitNextAttackClock[unitGUID] = now + interval
							local q = Resolver.Request(key, "E:" .. nearbyDummy.EnemyUID, "Basic", stats.Damage, key .. ":" .. now)
							local result = Resolver.ApplyDamage(runtime.State, q)
							if result.Applied then
								state.AttackCounter += 1
								local comboStep = (session.ComboSteps[unitGUID] or 0) % 4 + 1
								session.ComboSteps[unitGUID] = comboStep
								pushDamageNumberInternal(session, {
									Position = nearbyDummy.Position,
									Damage = result.HPRemoved,
									Amount = result.HPRemoved,
									IsCrit = false,
									IsSkill = false,
									ComboStep = comboStep,
									SourceType = "UnitAttack",
									AttackerUnitGUID = unitGUID,
									TargetEnemyUID = nearbyDummy.EnemyUID,
									Timestamp = workspace:GetServerTimeNow(),
								})
							end
						else
							local skillDur = GameConfig.GetUnitSkillDuration(state.UnitId)
							session.UnitSkillEndClock[unitGUID] = now + skillDur
							session.UnitNextAttackClock[unitGUID] = now + skillDur + 0.25
							services.SkillAndReviveService.TriggerUnitUltimate(player, unitGUID, nearbyDummy.EnemyUID, nearbyDummy.Position)
						end
					else
						session.UnitNextAttackClock[unitGUID] = now + IDLE_SEARCH_RETRY_SECONDS
					end
				end
			end
		end
	end
end

local function stepMineFormationAndMining(session: PlayerCombatSession, profile: Types.PlayerProfileData, dt: number, now: number)
	local services = serviceRegistry :: Types.ServiceRegistry
	local player = session.Player
	local cmdRoot = getCommanderParts(player)
	if not cmdRoot then
		return
	end

	local rootPos = cmdRoot.Position
	local rootLook = cmdRoot.CFrame.LookVector
	local total = #session.SquadOrder
	local mineSvc = services.MineService
	local zoneLocked = if mineSvc then mineSvc.IsSpawnZoneLocked() else false
	local targetMeteor = if mineSvc and not zoneLocked then mineSvc.GetNearestActiveMeteorite(rootPos, 46) else nil

	for idx, unitGUID in ipairs(session.SquadOrder) do
		local state = session.SquadStates[unitGUID]
		if state then
			if targetMeteor then
				state.IsMining = true
				local metCenter: Vector3 = targetMeteor.LandingPos
				local horizR: number = targetMeteor.HorizRadius or 18
				local toPlayer = Vector3.new(rootPos.X - metCenter.X, 0, rootPos.Z - metCenter.Z)
				local baseAng = if toPlayer.Magnitude > 0.1 then math.atan2(toPlayer.Z, toPlayer.X) else 0
				local spread = (idx - (total + 1) * 0.5) * 0.62
				local ang = baseAng + spread
				local isRanged = GameConfig.RANGED_STANDOFF_UNITS[state.UnitId] == true
				local standoff = if isRanged then 14.0 else 3.2
				local spotRadius = horizR + standoff
				local targetPos = Vector3.new(
					metCenter.X + math.cos(ang) * spotRadius,
					metCenter.Y,
					metCenter.Z + math.sin(ang) * spotRadius
				)
				if (state.Position - targetPos).Magnitude > TELEPORT_SNAP_DISTANCE then
					state.Position = targetPos
				else
					state.Position = state.Position:Lerp(targetPos, math.min(1, dt * 12))
				end

				local flatDist = Vector2.new(state.Position.X - targetPos.X, state.Position.Z - targetPos.Z).Magnitude
				if flatDist <= 6.0 then
					local nextAttack = session.UnitNextAttackClock[unitGUID] or 0
					if now >= nextAttack then
						local unitInst = profile.Units[unitGUID]
						if unitInst and mineSvc then
							local stats = StatCalculator.CalculateUnitFinalStats(unitInst, profile, 0)
							local interval = math.clamp(BASE_SPEED_DIVISOR / math.max(1, stats.Speed), MIN_UNIT_ATTACK_INTERVAL, MAX_UNIT_ATTACK_INTERVAL)
							state.AttackCounter = (state.AttackCounter % 4) + 1
							session.UnitNextAttackClock[unitGUID] = now + interval
							local applied, _, _ = mineSvc.ApplyMeteoriteMiningHit(player, targetMeteor.Id, stats.Damage)
							if applied then
								local surfaceHitPos = Vector3.new(
									metCenter.X + math.cos(ang) * math.max(2, horizR * 0.85),
									metCenter.Y + 2.5,
									metCenter.Z + math.sin(ang) * math.max(2, horizR * 0.85)
								)
								pushDamageNumberInternal(session, {
									Position = surfaceHitPos,
									Damage = stats.Damage,
									Amount = stats.Damage,
									IsCrit = false,
									IsSkill = false,
									ComboStep = state.AttackCounter,
									SourceType = "UnitAttack",
									AttackerUnitGUID = unitGUID,
									Timestamp = workspace:GetServerTimeNow(),
								})
							end
						else
							session.UnitNextAttackClock[unitGUID] = now + IDLE_SEARCH_RETRY_SECONDS
						end
					end
				end
			else
				state.IsMining = false
				local targetPos = computeFormationPosition(rootPos, rootLook, idx, total)
				if (state.Position - targetPos).Magnitude > TELEPORT_SNAP_DISTANCE then
					state.Position = targetPos
				else
					state.Position = state.Position:Lerp(targetPos, math.min(1, dt * 10))
				end
			end
		end
	end
end

local function stepPlayerCombat(session: PlayerCombatSession, dt: number, now: number)
	local player = session.Player
	if not player:IsDescendantOf(Players) then
		return
	end
	local services = serviceRegistry
	if not services then
		return
	end

	local profile = services.ProfileManager.GetProfileData(player)
	local isDedicatedCombat = PlaceConfig.IsCombatServer()
	if profile and not session.SquadInitialized and not (isDedicatedCombat and session.Mode == "Lobby") then
		CombatService.RebuildSquadRuntime(player)
	end

	local isOnMars = session.Mode == "MineView" or (services.MineService ~= nil and services.MineService.IsPlayerOnMars(player))

	if profile then
		if isArenaCombatMode(session.Mode) then
			stepTowerCombat(session, profile, dt, now)
		elseif isOnMars then
			stepMineFormationAndMining(session, profile, dt, now)
		elseif session.Mode == "Lobby" and not isDedicatedCombat then
			stepLobbyFormation(session, profile, dt, now)
		end
	end

	if (now - session.LastSyncClock) >= SYNC_INTERVAL_SECONDS then
		session.LastSyncClock = now
		local syncEvent = combatStateSyncEvent
		if syncEvent and player.Parent == Players then
			local scopeId = if isArenaCombatMode(session.Mode) and session.ArenaId
				then session.ArenaId
				elseif isOnMars then "MineView"
				else "Lobby"
			local centerPos = if isArenaCombatMode(session.Mode) and session.ArenaOrigin
				then session.ArenaOrigin
				else (function()
					local r = getCommanderParts(player)
					return if r then r.Position else GameConfig.Lobby.SpawnPosition
				end)()
			local enemies = services.EnemyAIService.GetEnemiesInRadius(scopeId, centerPos, ENEMY_SYNC_RADIUS)

			local wireTime = workspace:GetServerTimeNow()
			local offset = wireTime - now
			local statuses = {}
			local runtime = session.Runtime
			if runtime then
				for _, r in runtime.State.Status.Active do
					local item = table.clone(r)
					item.StartsAt += offset
					item.EndsAt += offset
					if item.NextTick then item.NextTick += offset end
					table.insert(statuses, item)
				end
			end
			local publicEnemies = {}
			for _, enemy in enemies do
				local copy = table.clone(enemy)
				copy.DamageContributors = {}
				if copy.StunUntilClock > 0 then copy.StunUntilClock += offset end
				if copy.SlowUntilClock > 0 then copy.SlowUntilClock += offset end
				table.insert(publicEnemies, copy)
			end
			local damageNumbers = session.PendingDamageNumbers
			if #damageNumbers > 0 then
				session.PendingDamageNumbers = {}
			end

			local skillEvents = session.PendingSkillEvents
			if #skillEvents > 0 then
				session.PendingSkillEvents = {}
			end

			local activeBuffs, activeBuffDurations = CombatService.GetActiveBuffSnapshot(player)
			local playerSquadsMap: { [string]: { [string]: Types.UnitCombatRuntimeState } } = {}
			if session.Mode == "Lobby" or isOnMars then
				for otherPlayer, otherSession in pairs(sessions) do
					if otherPlayer ~= player and otherPlayer.Parent == Players and (otherSession.Mode == session.Mode) then
						playerSquadsMap[tostring(otherPlayer.UserId)] = otherSession.SquadStates
					end
				end
			end

			local unitCharges: { [string]: number } = {}
			local unitThresholds: { [string]: number } = {}
			for guid, st in session.SquadStates do
				unitCharges[guid] = st.AttackCounter
				local a = if runtime then runtime.State.Actors["U:" .. guid] else nil
				unitThresholds[guid] = if a then a.Threshold else session.AttacksPerSkill
			end

			syncEvent:FireClient(player, {
				Mode = session.Mode,
				WorldOrArenaId = scopeId,
				BattleId = session.BattleId,
				Synergy = session.Synergy,
				Threshold = session.AttacksPerSkill,
				UnitCharges = unitCharges,
				UnitThresholds = unitThresholds,
				SquadStates = session.SquadStates,
				Units = session.SquadStates,
				PlayerSquads = playerSquadsMap,
				ActiveBuffs = activeBuffs,
				ActiveBuffDurations = activeBuffDurations,
				Enemies = publicEnemies,
				DamageNumbers = damageNumbers,
				DamageEvents = damageNumbers,
				SkillEvents = skillEvents,
				ServerClock = wireTime,
				Statuses = statuses,
			})
		end
	end
end

function CombatService.Init(services: Types.ServiceRegistry)
	serviceRegistry = services
end

function CombatService.Start()
	if started then
		return
	end
	started = true

	local toggleSprintEvent = Remotes.GetEvent(Remotes.EventNames.ToggleSprint)
	combatStateSyncEvent = Remotes.GetEvent(Remotes.EventNames.CombatStateSync)

	toggleSprintEvent.OnServerEvent:Connect(onToggleSprint)

	for _, player in ipairs(Players:GetPlayers()) do
		getOrCreateSession(player)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		getOrCreateSession(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		cleanupPlayerSession(player)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		for _, session in pairs(sessions) do
			stepPlayerCombat(session, dt, now)
		end
	end)
end

return CombatService
