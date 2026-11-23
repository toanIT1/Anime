--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

type InternalEnemyData = {
	State: Types.EnemyRuntimeState,
	ArenaId: string?,
	SpawnPosition: Vector3,
	Damage: number,
	GoldReward: number,
	ExpReward: number,
	RespawnSeconds: number,
	MoveSpeed: number,
	AttackCooldown: number,
	LastAttackClock: number,
	DropMaterial: string?,
	DropChance: number?,
	DropMin: number?,
	DropMax: number?,
}

local OPEN_WORLD_IDS: { Types.WorldId } = { "DragonBall", "OnePiece", "JujutsuKaisen" }
local AGGRO_RANGE = 45
local ARENA_AGGRO_RANGE = 160
local ATTACK_RANGE = 4.5
local AI_TICK_SECONDS = 0.25
local DEFAULT_MOVE_SPEED = 14
local BOSS_MOVE_SPEED = 16
local DEFAULT_ATTACK_COOLDOWN = 1.5

local EnemyAIService = {}

local servicesRef: Types.ServiceRegistry? = nil
local activeEnemies: { [string]: InternalEnemyData } = {}
local aiLoopRunning = false

local function generateUID(): string
	return HttpService:GenerateGUID(false)
end

local function matchesScope(enemy: InternalEnemyData, worldOrArenaId: string): boolean
	if enemy.ArenaId ~= nil then
		return enemy.ArenaId == worldOrArenaId
	end
	return enemy.State.WorldId == worldOrArenaId
end

local function getPlayerPosition(player: Player): Vector3?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	return root.Position
end

local function resolveEnemyTemplate(enemyId: string): (Types.WorldId, boolean, number, number)
	for worldId, raidBoss in pairs(GameConfig.Dungeon.Raid.WorldBosses) do
		if raidBoss.BossId == enemyId then
			return worldId :: Types.WorldId, true, raidBoss.BaseHP, raidBoss.BaseDamage
		end
	end

	for _, worldId in ipairs(OPEN_WORLD_IDS) do
		local worldCfg = GameConfig.Worlds[worldId]
		if worldCfg then
			if worldCfg.Boss and worldCfg.Boss.EnemyId == enemyId then
				return worldId, true, worldCfg.Boss.MaxHP, worldCfg.Boss.Damage
			end
			if worldCfg.RegularEnemy and worldCfg.RegularEnemy.EnemyId == enemyId then
				return worldId, false, worldCfg.RegularEnemy.MaxHP, worldCfg.RegularEnemy.Damage
			end
		end
	end

	local isBoss = string.find(enemyId, "Boss") ~= nil or string.find(enemyId, "Raid") ~= nil
	return "DragonBall", isBoss, GameConfig.Dungeon.Trial.BaseWaveEnemyHP, GameConfig.Dungeon.Trial.BaseWaveEnemyDamage
end

local function spawnOpenWorldRegular(worldId: Types.WorldId, spawnPos: Vector3)
	local worldCfg = GameConfig.Worlds[worldId]
	if not worldCfg or not worldCfg.RegularEnemy then
		return
	end
	local cfg = worldCfg.RegularEnemy
	local uid = generateUID()
	activeEnemies[uid] = {
		State = {
			EnemyUID = uid,
			EnemyId = cfg.EnemyId,
			WorldId = worldId,
			IsBoss = false,
			CurrentHP = cfg.MaxHP,
			MaxHP = cfg.MaxHP,
			Position = spawnPos,
			StunUntilClock = 0,
			SlowUntilClock = 0,
			DamageContributors = {},
		},
		ArenaId = nil,
		SpawnPosition = spawnPos,
		Damage = cfg.Damage,
		GoldReward = cfg.GoldReward,
		ExpReward = cfg.ExpReward,
		RespawnSeconds = cfg.RespawnSeconds or 4,
		MoveSpeed = DEFAULT_MOVE_SPEED,
		AttackCooldown = DEFAULT_ATTACK_COOLDOWN,
		LastAttackClock = 0,
		DropMaterial = nil,
		DropChance = nil,
		DropMin = nil,
		DropMax = nil,
	}
end

local function spawnOpenWorldBoss(worldId: Types.WorldId)
	local worldCfg = GameConfig.Worlds[worldId]
	if not worldCfg or not worldCfg.Boss or not worldCfg.BossPosition then
		return
	end
	local cfg = worldCfg.Boss
	local uid = generateUID()
	activeEnemies[uid] = {
		State = {
			EnemyUID = uid,
			EnemyId = cfg.EnemyId,
			WorldId = worldId,
			IsBoss = true,
			CurrentHP = cfg.MaxHP,
			MaxHP = cfg.MaxHP,
			Position = worldCfg.BossPosition,
			StunUntilClock = 0,
			SlowUntilClock = 0,
			DamageContributors = {},
		},
		ArenaId = nil,
		SpawnPosition = worldCfg.BossPosition,
		Damage = cfg.Damage,
		GoldReward = cfg.GoldReward,
		ExpReward = cfg.ExpReward,
		RespawnSeconds = GameConfig.ServerLimits.BossRespawnSeconds,
		MoveSpeed = BOSS_MOVE_SPEED,
		AttackCooldown = DEFAULT_ATTACK_COOLDOWN,
		LastAttackClock = 0,
		DropMaterial = cfg.DropMaterial,
		DropChance = cfg.DropChance,
		DropMin = cfg.DropMin,
		DropMax = cfg.DropMax,
	}
end

local function isOpenWorldBuilt(worldId: Types.WorldId): boolean
	return Workspace:FindFirstChild(worldId) ~= nil
end

local function spawnInitialOpenWorldEnemies()
	for _, worldId in ipairs(OPEN_WORLD_IDS) do
		if not isOpenWorldBuilt(worldId) then
			continue
		end
		local worldCfg = GameConfig.Worlds[worldId]
		if worldCfg then
			if worldCfg.MobZones and worldCfg.RegularEnemy then
				local countPerZone = worldCfg.RegularEnemy.CountPerZone or 4
				for _, zoneCenter in ipairs(worldCfg.MobZones) do
					for i = 1, countPerZone do
						local angle = ((i - 1) / countPerZone) * math.pi * 2
						local offset = Vector3.new(math.cos(angle) * 7, 0, math.sin(angle) * 7)
						spawnOpenWorldRegular(worldId, zoneCenter + offset)
					end
				end
			end
			if worldCfg.Boss and worldCfg.BossPosition then
				spawnOpenWorldBoss(worldId)
			end
		end
	end
end

local function getNamiGoldBonusPct(profile: Types.PlayerProfileData): number
	local bonus = 0
	for _, unitGUID in ipairs(profile.ActiveSquad) do
		local unit = profile.Units[unitGUID]
		if unit then
			local def = GameConfig.Units[unit.UnitId]
			if def and def.PassiveType == "GoldPct" then
				bonus += def.PassiveValue
			end
		end
	end
	return bonus
end

local function grantSquadEXP(player: Player, expReward: number)
	local services = servicesRef
	if not services or expReward <= 0 then
		return
	end

	local leveledUp = false
	services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local changed = false
		for _, unitGUID in ipairs(data.ActiveSquad) do
			local unit = data.Units[unitGUID]
			if unit and unit.Level < GameConfig.ServerLimits.MaxUnitLevel then
				unit.EXP += expReward
				changed = true
				while unit.Level < GameConfig.ServerLimits.MaxUnitLevel do
					local req = StatCalculator.GetRequiredEXP(unit.Level)
					if unit.EXP >= req then
						unit.EXP -= req
						unit.Level += 1
						leveledUp = true
					else
						break
					end
				end
				if unit.Level >= GameConfig.ServerLimits.MaxUnitLevel then
					unit.Level = GameConfig.ServerLimits.MaxUnitLevel
					unit.EXP = 0
				end
			end
		end
		return changed
	end, "Units")

	if leveledUp then
		services.InventoryService.RefreshActiveSquadStats(player)
		services.CombatService.RebuildSquadRuntime(player)
	end
end

local function distributeKillRewards(enemy: InternalEnemyData)
	local services = servicesRef
	if not services then
		return
	end

	for player, dmg in pairs(enemy.State.DamageContributors) do
		if dmg > 0 and player.Parent == Players then
			local profile = services.ProfileManager.GetProfileData(player)
			if profile then
				if enemy.GoldReward > 0 then
					local goldMult = 1 + getNamiGoldBonusPct(profile)
					local finalGold = math.floor(enemy.GoldReward * goldMult + 0.5)
					if finalGold > 0 then
						services.ProfileManager.AddCurrency(player, "Gold", finalGold)
					end
				end

				if enemy.ExpReward > 0 then
					grantSquadEXP(player, enemy.ExpReward)
				end

				services.AchievementService.IncrementProgress(player, "Kills", 1, false)

				if enemy.State.IsBoss and enemy.DropMaterial and enemy.DropChance and enemy.DropMin and enemy.DropMax then
					if math.random() <= enemy.DropChance then
						local qty = math.random(enemy.DropMin, enemy.DropMax)
						if qty > 0 then
							services.ProfileManager.AddMaterial(player, enemy.DropMaterial, qty)
						end
					end
				end
			end
		end
	end
end

local function scheduleOpenWorldRespawn(enemy: InternalEnemyData)
	if enemy.ArenaId ~= nil then
		return
	end

	local worldId = enemy.State.WorldId
	if not isOpenWorldBuilt(worldId) then
		return
	end
	local isBoss = enemy.State.IsBoss
	local spawnPos = enemy.SpawnPosition
	local delaySec = if isBoss then GameConfig.ServerLimits.BossRespawnSeconds else enemy.RespawnSeconds

	task.delay(delaySec, function()
		if not isOpenWorldBuilt(worldId) then
			return
		end
		if isBoss then
			spawnOpenWorldBoss(worldId)
		else
			spawnOpenWorldRegular(worldId, spawnPos)
		end
	end)
end

local function attackPlayerSquad(enemy: InternalEnemyData, player: Player)
	local services = servicesRef
	if not services then
		return
	end

	local squadStates = services.CombatService.GetSquadRuntimeStates(player)
	local targetGUID: string? = nil
	local targetState: Types.UnitCombatRuntimeState? = nil

	for guid, unitState in pairs(squadStates) do
		if not unitState.IsKnockedOut and unitState.CurrentHP > 0 then
			targetGUID = guid
			targetState = unitState
			break
		end
	end

	if not targetGUID or not targetState then
		return
	end

	local remainingDamage = enemy.Damage
	if targetState.ShieldHP > 0 then
		local absorbed = math.min(targetState.ShieldHP, remainingDamage)
		targetState.ShieldHP -= absorbed
		remainingDamage -= absorbed
	end

	if remainingDamage > 0 then
		targetState.CurrentHP = math.max(0, targetState.CurrentHP - remainingDamage)
		if targetState.CurrentHP <= 0 then
			services.SkillAndReviveService.KnockOutUnit(player, targetGUID)
		end
	end
end

local function stepEnemyAI(enemy: InternalEnemyData, now: number, dt: number)
	local services = servicesRef
	if not services then
		return
	end
	if enemy.State.CurrentHP <= 0 then
		return
	end
	if now < enemy.State.StunUntilClock then
		return
	end

	local isArena = enemy.ArenaId ~= nil
	local maxAggro = if isArena then ARENA_AGGRO_RANGE else AGGRO_RANGE
	local nearestPlayer: Player? = nil
	local nearestPos: Vector3? = nil
	local nearestDist = maxAggro

	for _, player in ipairs(Players:GetPlayers()) do
		local mode = services.CombatService.GetPlayerMode(player)
		local modeValid = if isArena
			then ((mode == "Trial" or mode == "Raid") and player:GetAttribute("ArenaId") == enemy.ArenaId)
			else (mode == "OpenWorld")
		if modeValid then
			local pos = getPlayerPosition(player)
			if pos then
				local dist = (pos - enemy.State.Position).Magnitude
				if dist <= nearestDist then
					nearestDist = dist
					nearestPlayer = player
					nearestPos = pos
				end
			end
		end
	end

	local speedMult = if now < enemy.State.SlowUntilClock then 0.5 else 1.0
	local effectiveSpeed = enemy.MoveSpeed * speedMult

	if nearestPlayer and nearestPos then
		if nearestDist > ATTACK_RANGE then
			local delta = Vector3.new(nearestPos.X - enemy.State.Position.X, 0, nearestPos.Z - enemy.State.Position.Z)
			local planarDist = delta.Magnitude
			if planarDist > 0.01 then
				local step = math.min(planarDist, effectiveSpeed * dt)
				enemy.State.Position = enemy.State.Position + delta.Unit * step
			end
		else
			if (now - enemy.LastAttackClock) >= enemy.AttackCooldown then
				enemy.LastAttackClock = now
				attackPlayerSquad(enemy, nearestPlayer)
			end
		end
	elseif not isArena then
		local homeDelta = enemy.SpawnPosition - enemy.State.Position
		local homeDist = homeDelta.Magnitude
		if homeDist > 2 then
			local step = math.min(homeDist, effectiveSpeed * dt)
			enemy.State.Position = enemy.State.Position + homeDelta.Unit * step
		end
	end
end

function EnemyAIService.Init(services: Types.ServiceRegistry)
	servicesRef = services
end

function EnemyAIService.Start()
	spawnInitialOpenWorldEnemies()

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

	local dealt = math.min(enemy.State.CurrentHP, damage)
	enemy.State.DamageContributors[attacker] = (enemy.State.DamageContributors[attacker] or 0) + dealt
	enemy.State.CurrentHP = math.max(0, enemy.State.CurrentHP - damage)

	if enemy.State.CurrentHP <= 0 then
		activeEnemies[enemyUID] = nil
		distributeKillRewards(enemy)
		scheduleOpenWorldRespawn(enemy)
	end

	return true
end

function EnemyAIService.SpawnCustomEnemy(
	arenaId: string,
	enemyId: string,
	position: Vector3,
	hpMultiplier: number,
	dmgMultiplier: number
): string
	local worldId, isBoss, baseHP, baseDamage = resolveEnemyTemplate(enemyId)
	local scaledHP = math.max(1, math.floor(baseHP * math.max(0.01, hpMultiplier) + 0.5))
	local scaledDamage = math.max(1, math.floor(baseDamage * math.max(0.01, dmgMultiplier) + 0.5))
	local uid = generateUID()

	activeEnemies[uid] = {
		State = {
			EnemyUID = uid,
			EnemyId = enemyId,
			WorldId = worldId,
			IsBoss = isBoss,
			CurrentHP = scaledHP,
			MaxHP = scaledHP,
			Position = position,
			StunUntilClock = 0,
			SlowUntilClock = 0,
			DamageContributors = {},
		},
		ArenaId = arenaId,
		SpawnPosition = position,
		Damage = scaledDamage,
		GoldReward = 0,
		ExpReward = 0,
		RespawnSeconds = 0,
		MoveSpeed = if isBoss then BOSS_MOVE_SPEED else DEFAULT_MOVE_SPEED,
		AttackCooldown = DEFAULT_ATTACK_COOLDOWN,
		LastAttackClock = 0,
		DropMaterial = nil,
		DropChance = nil,
		DropMin = nil,
		DropMax = nil,
	}

	return uid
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

function EnemyAIService.GetAllActiveEnemiesSnapshot(): { [string]: any }
	local snapshot: { [string]: any } = {}
	for uid, enemy in pairs(activeEnemies) do
		if enemy.State.CurrentHP > 0 then
			snapshot[uid] = {
				EnemyUID = enemy.State.EnemyUID,
				EnemyId = enemy.State.EnemyId,
				WorldId = enemy.State.WorldId,
				ArenaId = enemy.ArenaId,
				IsBoss = enemy.State.IsBoss,
				CurrentHP = enemy.State.CurrentHP,
				MaxHP = enemy.State.MaxHP,
				Position = enemy.State.Position,
				StunUntilClock = enemy.State.StunUntilClock,
				SlowUntilClock = enemy.State.SlowUntilClock,
			}
		end
	end
	return snapshot
end

return EnemyAIService
