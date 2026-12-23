--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GridPathfinder = require(ReplicatedStorage.Shared.GridPathfinder)

type InternalEnemyData = {
	State: Types.EnemyRuntimeState,
	ArenaId: string?,
	SpawnPosition: Vector3,
	Damage: number,
	MoveSpeed: number,
	AttackCooldown: number,
	LastAttackClock: number,
	IsTrainingDummy: boolean?,
	LastDamagedClock: number?,
}

type ArenaContext = {
	Origin: Vector3,
	BlockedMap: { [string]: boolean },
	BattleActive: boolean,
}

local DUMMY_MAX_HP = 100000000
local DUMMY_REFILL_IDLE_SECONDS = 3.5
local LOBBY_DUMMY_SPAWNS: { { UID: string, Position: Vector3 } } = {
	{ UID = "Lobby_Dummy_Plaza_1", Position = Vector3.new(96, 9.0, 1) },
	{ UID = "Lobby_Dummy_Plaza_2", Position = Vector3.new(103, 9.0, 1) },
	{ UID = "Lobby_Dummy_Yard_1", Position = Vector3.new(96, 9.0, 8) },
	{ UID = "Lobby_Dummy_Yard_2", Position = Vector3.new(103, 9.0, 8) },
	{ UID = "Lobby_Dummy_Yard_3", Position = Vector3.new(109, 9.0, 4.5) },
}

local ATTACK_RANGE = 6.2
local AI_TICK_SECONDS = 0.2

local EnemyAIService = {}

local servicesRef: Types.ServiceRegistry? = nil
local activeEnemies: { [string]: InternalEnemyData } = {}
local arenaContexts: { [string]: ArenaContext } = {}
local nextEnemyNonce = 0
local aiLoopRunning = false

local function matchesScope(enemy: InternalEnemyData, worldOrArenaId: string): boolean
	if enemy.ArenaId ~= nil then
		return enemy.ArenaId == worldOrArenaId
	end
	return "Lobby" == worldOrArenaId
end

local function findNearestAliveSquadUnit(
	services: Types.ServiceRegistry,
	arenaId: string,
	enemyPos: Vector3
): (Player?, string?, Types.UnitCombatRuntimeState?, number)
	local bestPlayer: Player? = nil
	local bestGUID: string? = nil
	local bestState: Types.UnitCombatRuntimeState? = nil
	local bestDist = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		if services.CombatService.GetPlayerMode(player) == "Tower" and player:GetAttribute("ArenaId") == arenaId then
			local squadStates = services.CombatService.GetSquadRuntimeStates(player)
			for guid, unitState in pairs(squadStates) do
				if not unitState.IsKnockedOut and unitState.CurrentHP > 0 then
					local dist = (unitState.Position - enemyPos).Magnitude
					if dist < bestDist then
						bestDist = dist
						bestPlayer = player
						bestGUID = guid
						bestState = unitState
					end
				end
			end
		end
	end

	return bestPlayer, bestGUID, bestState, bestDist
end

local function stepEnemyAI(enemy: InternalEnemyData, now: number, dt: number)
	if enemy.IsTrainingDummy or enemy.State.IsTrainingDummy then
		if
			enemy.State.CurrentHP <= 1
			or (enemy.State.CurrentHP < enemy.State.MaxHP and (now - (enemy.LastDamagedClock or 0)) >= DUMMY_REFILL_IDLE_SECONDS)
		then
			enemy.State.CurrentHP = enemy.State.MaxHP
			table.clear(enemy.State.DamageContributors)
		end
		return
	end

	local services = servicesRef
	if not services or enemy.State.CurrentHP <= 0 then
		return
	end

	local arenaId = enemy.ArenaId
	if not arenaId then
		return
	end
	local ctx = arenaContexts[arenaId]
	if not ctx or not ctx.BattleActive then
		return
	end
	if now < enemy.State.StunUntilClock then
		return
	end

	local targetPlayer, targetGUID, targetState, targetDist = findNearestAliveSquadUnit(services, arenaId, enemy.State.Position)
	if not targetPlayer or not targetGUID or not targetState then
		return
	end

	local speedMult = if now < enemy.State.SlowUntilClock then 0.5 else 1.0
	local effectiveSpeed = enemy.MoveSpeed * speedMult

	if targetDist > ATTACK_RANGE then
		local waypoint = GridPathfinder.GetNextWaypoint(ctx.Origin, enemy.State.Position, targetState.Position, ctx.BlockedMap)
		if not GridPathfinder.HasLineOfSight(ctx.Origin, enemy.State.Position, waypoint, ctx.BlockedMap) then return end
		local delta = Vector3.new(waypoint.X - enemy.State.Position.X, 0, waypoint.Z - enemy.State.Position.Z)
		local planarDist = delta.Magnitude
		if planarDist > 0.05 then
			local step = math.min(planarDist, effectiveSpeed * dt)
			enemy.State.Position = enemy.State.Position + delta.Unit * step
			enemy.State.GridRow, enemy.State.GridCol = GridPathfinder.WorldToGrid(ctx.Origin, enemy.State.Position)
		end
	else
		if (now - enemy.LastAttackClock) >= enemy.AttackCooldown then
			enemy.LastAttackClock = now
			services.CombatService.EnemyAttack(targetPlayer, enemy.State.EnemyUID, targetGUID, enemy.Damage)
		end
	end
end

function EnemyAIService.Init(services: Types.ServiceRegistry)
	servicesRef = services
end

local function spawnTrainingDummy(uid: string, pos: Vector3)
	activeEnemies[uid] = {
		State = {
			EnemyUID = uid,
			EnemyId = "Lobby_TrainingDummy",
			Series = "DragonBall",
			IsBoss = false,
			IsTrainingDummy = true,
			CurrentHP = DUMMY_MAX_HP,
			MaxHP = DUMMY_MAX_HP,
			Position = pos,
			StunUntilClock = 0,
			SlowUntilClock = 0,
			DamageContributors = {},
		},
		ArenaId = nil,
		SpawnPosition = pos,
		Damage = 0,
		MoveSpeed = 0,
		AttackCooldown = 999,
		LastAttackClock = 0,
		IsTrainingDummy = true,
		LastDamagedClock = 0,
	}
end

function EnemyAIService.Start()
	table.clear(activeEnemies)

	for _, dummyCfg in ipairs(LOBBY_DUMMY_SPAWNS) do
		spawnTrainingDummy(dummyCfg.UID, dummyCfg.Position)
	end

	if aiLoopRunning then
		return
	end
	aiLoopRunning = true

	Players.PlayerRemoving:Connect(function(player: Player)
		for _, enemy in pairs(activeEnemies) do
			enemy.State.DamageContributors[player] = nil
		end
	end)

	task.spawn(function()
		while aiLoopRunning do
			local now = os.clock()
			for _, enemy in pairs(activeEnemies) do
				stepEnemyAI(enemy, now, AI_TICK_SECONDS)
			end
			task.wait(AI_TICK_SECONDS)
		end
	end)
end

function EnemyAIService.SetArenaObstacles(arenaId: string, origin: Vector3, obstacles: { Types.TowerObstacle })
	local ctx = arenaContexts[arenaId]
	if not ctx then
		ctx = {
			Origin = origin,
			BlockedMap = GridPathfinder.BuildBlockedMap(obstacles),
			BattleActive = false,
		}
		arenaContexts[arenaId] = ctx
	else
		ctx.Origin = origin
		ctx.BlockedMap = GridPathfinder.BuildBlockedMap(obstacles)
	end
end

function EnemyAIService.SetArenaBattleActive(arenaId: string, active: boolean)
	local ctx = arenaContexts[arenaId]
	if ctx then
		ctx.BattleActive = active
	else
		arenaContexts[arenaId] = {
			Origin = Vector3.zero,
			BlockedMap = {},
			BattleActive = active,
		}
	end
end

function EnemyAIService.GetEnemiesInRadius(worldOrArenaId: string, center: Vector3, radius: number): { Types.EnemyRuntimeState }
	local results: { Types.EnemyRuntimeState } = {}
	for _, enemy in pairs(activeEnemies) do
		if enemy.State.CurrentHP > 0 and matchesScope(enemy, worldOrArenaId) then
			if (enemy.State.Position - center).Magnitude <= radius then
				table.insert(results, enemy.State)
			end
		end
	end
	return results
end

function EnemyAIService.GetNearestAliveEnemy(worldOrArenaId: string, center: Vector3, maxRange: number): Types.EnemyRuntimeState?
	local bestEnemy: Types.EnemyRuntimeState? = nil
	local bestDist = maxRange
	for _, enemy in pairs(activeEnemies) do
		if enemy.State.CurrentHP > 0 and matchesScope(enemy, worldOrArenaId) then
			local dist = (enemy.State.Position - center).Magnitude
			if dist <= bestDist then
				bestDist = dist
				bestEnemy = enemy.State
			end
		end
	end
	return bestEnemy
end

function EnemyAIService.ApplyDamageToEnemy(attacker: Player, enemyUID: string, damage: number): boolean
	if damage <= 0 then
		return false
	end
	local enemy = activeEnemies[enemyUID]
	if not enemy or enemy.State.CurrentHP <= 0 then
		return false
	end

	if enemy.IsTrainingDummy or enemy.State.IsTrainingDummy then
		enemy.LastDamagedClock = os.clock()
		enemy.State.CurrentHP = math.max(1, enemy.State.CurrentHP - damage)
		return true
	end

	local dealt = math.min(enemy.State.CurrentHP, damage)
	enemy.State.DamageContributors[attacker] = (enemy.State.DamageContributors[attacker] or 0) + dealt
	enemy.State.CurrentHP = math.max(0, enemy.State.CurrentHP - damage)

	if enemy.State.CurrentHP <= 0 then
		activeEnemies[enemyUID] = nil
		if enemy.State.RewardEligible ~= false and servicesRef and servicesRef.AchievementService then
			servicesRef.AchievementService.IncrementProgress(attacker, "Kills", 1, false)
		end
	end

	return true
end

function EnemyAIService.SpawnCustomEnemy(
	arenaId: string,
	enemyId: string,
	position: Vector3,
	hpValue: number,
	dmgValue: number,
	series: Types.AnimeSeries?,
	isBoss: boolean?,
	speedOverride: number?,
	meta: Types.EnemySpawnMeta?
): string
	nextEnemyNonce += 1
	local uid = string.format("TowerEnemy_%d_%s", nextEnemyNonce, enemyId)
	local finalHP = math.max(10, math.floor(hpValue + 0.5))
	local finalDmg = math.max(1, math.floor(dmgValue + 0.5))

	local attackCooldown = if isBoss then 1.0 else 0.9
	local moveSpeed = speedOverride or (if isBoss then 13 else 15)
	if meta and meta.Archetype then
		if meta.Archetype == "ShieldTank" then
			moveSpeed = speedOverride or 11
			attackCooldown = 1.25
		elseif meta.Archetype == "RangedArcher" then
			moveSpeed = speedOverride or 16
			attackCooldown = 1.10
		elseif meta.Archetype == "DarkMage" then
			moveSpeed = speedOverride or 13
			attackCooldown = 1.35
		elseif meta.Archetype == "ShadowAssassin" then
			moveSpeed = speedOverride or 20
			attackCooldown = 0.85
		end
	end

	activeEnemies[uid] = {
		State = {
			EnemyUID = uid,
			EnemyId = enemyId,
			Series = series or "DragonBall",
			IsBoss = isBoss == true,
			IsTrainingDummy = false,
			Archetype = if meta then meta.Archetype else nil,
			BossFloor = if meta then meta.BossFloor else nil,
			SummonerUID = if meta then meta.SummonerUID else nil,
			RewardEligible = if meta then meta.RewardEligible else true,
			Armor = if meta then meta.Armor else 0,
			CurrentHP = finalHP,
			MaxHP = finalHP,
			Position = position,
			StunUntilClock = 0,
			SlowUntilClock = 0,
			DamageContributors = {},
		},
		ArenaId = arenaId,
		SpawnPosition = position,
		Damage = finalDmg,
		MoveSpeed = moveSpeed,
		AttackCooldown = attackCooldown,
		LastAttackClock = 0,
		IsTrainingDummy = false,
		LastDamagedClock = 0,
	}
	return uid
end

function EnemyAIService.RemoveEnemy(enemyUID: string)
	activeEnemies[enemyUID] = nil
end

function EnemyAIService.ClearArenaEnemies(arenaId: string)
	for uid, enemy in pairs(activeEnemies) do
		if enemy.ArenaId == arenaId then
			activeEnemies[uid] = nil
		end
	end
end

function EnemyAIService.StunEnemiesInRadius(worldOrArenaId: string, center: Vector3, radius: number, durationSec: number): number
	if durationSec <= 0 then
		return 0
	end
	local stunEnd = os.clock() + durationSec
	local stunnedCount = 0
	for _, enemy in pairs(activeEnemies) do
		if enemy.State.CurrentHP > 0 and matchesScope(enemy, worldOrArenaId) then
			if (enemy.State.Position - center).Magnitude <= radius then
				enemy.State.StunUntilClock = math.max(enemy.State.StunUntilClock, stunEnd)
				stunnedCount += 1
			end
		end
	end
	return stunnedCount
end

return EnemyAIService
