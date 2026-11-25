--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local CombatVFXReplicator = require(script.Parent.CombatVFXReplicator)

local SkillAndReviveService = {}

local services: Types.ServiceRegistry
local started = false

local commanderCooldowns: { [number]: { [string]: number } } = {}
local shieldExpireTokens: { [number]: number } = {}

local COMBAT_WORLDS: { Types.WorldId } = { "DragonBall", "OnePiece", "JujutsuKaisen" }

local function getPlayerPosition(player: Player, fallbackPos: Vector3?): Vector3
	local character = player.Character
	if character then
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			return root.Position
		end
	end
	return fallbackPos or Vector3.zero
end

local function resolveWorldOrArenaId(player: Player, mode: Types.ActiveMode, fallbackPos: Vector3?): string
	if mode == "Trial" or mode == "Raid" then
		local arenaAttr = player:GetAttribute("ArenaId") or player:GetAttribute("CurrentArenaId")
		if type(arenaAttr) == "string" and arenaAttr ~= "" then
			return arenaAttr
		end
		return mode
	end

	local worldAttr = player:GetAttribute("CurrentWorld")
	if type(worldAttr) == "string" and (GameConfig.Worlds :: { [string]: any })[worldAttr] ~= nil then
		return worldAttr
	end

	local pos = getPlayerPosition(player, fallbackPos)
	local bestWorld = "DragonBall"
	local bestDist = math.huge
	for _, worldId in ipairs(COMBAT_WORLDS) do
		local worldCfg = GameConfig.Worlds[worldId]
		if worldCfg and worldCfg.SpawnPosition then
			local dist = (pos - worldCfg.SpawnPosition).Magnitude
			if dist < bestDist then
				bestDist = dist
				bestWorld = worldId
			end
		end
	end
	return bestWorld
end

local function reviveUnitState(state: Types.UnitCombatRuntimeState)
	state.IsKnockedOut = false
	state.CurrentHP = state.MaxHP
	state.ShieldHP = 0
	state.ReviveAtClock = 0
end

local function applyBleedOverTime(player: Player, enemyUID: string, tickDamage: number, durationSec: number)
	local ticks = math.max(1, math.floor(durationSec))
	task.spawn(function()
		for _ = 1, ticks do
			task.wait(1)
			if not player.Parent then
				return
			end
			local ok = services.EnemyAIService.ApplyDamageToEnemy(player, enemyUID, tickDamage)
			if not ok then
				return
			end
		end
	end)
end

local function triggerUnitSkill(
	player: Player,
	state: Types.UnitCombatRuntimeState,
	unitInst: Types.UnitInstance,
	def: Types.UnitDefinition,
	profile: Types.PlayerProfileData,
	squadStates: { [string]: Types.UnitCombatRuntimeState },
	cmdDamageBuff: number,
	mode: Types.ActiveMode,
	targetEnemyUID: string?,
	explicitTargetPos: Vector3?
)
	local finalStats = StatCalculator.CalculateUnitFinalStats(unitInst, profile, cmdDamageBuff)
	local rawSkillDmg = finalStats.Damage * def.SkillMultiplier
	local isCrit = math.random() < finalStats.CritRate
	local skillDamage = if isCrit then rawSkillDmg * finalStats.CritDamage else rawSkillDmg
	skillDamage = math.max(1, math.floor(skillDamage + 0.5))

	local worldOrArenaId = resolveWorldOrArenaId(player, mode, state.Position)
	local hitEnemyUIDs: { string } = {}
	local effectCenter = if explicitTargetPos then explicitTargetPos else state.Position

	if def.SkillTarget == "Single" then
		local hitDirect = false
		if targetEnemyUID and targetEnemyUID ~= "" then
			hitDirect = services.EnemyAIService.ApplyDamageToEnemy(player, targetEnemyUID, skillDamage)
			if hitDirect then
				table.insert(hitEnemyUIDs, targetEnemyUID)
				services.CombatService.PushDamageNumber(player, effectCenter, skillDamage, isCrit, true, targetEnemyUID, false)
			end
		end
		if not hitDirect then
			local nearest = services.EnemyAIService.GetNearestAliveEnemy(worldOrArenaId, state.Position, 120)
			if nearest then
				effectCenter = nearest.Position
				if services.EnemyAIService.ApplyDamageToEnemy(player, nearest.EnemyUID, skillDamage) then
					table.insert(hitEnemyUIDs, nearest.EnemyUID)
					services.CombatService.PushDamageNumber(player, nearest.Position, skillDamage, isCrit, true, nearest.EnemyUID, false)
				end
			end
		end
	else
		local radius = math.max(10, def.SkillAoERadius)
		if not explicitTargetPos then
			local nearest = services.EnemyAIService.GetNearestAliveEnemy(worldOrArenaId, state.Position, 120)
			if nearest then
				effectCenter = nearest.Position
			end
		end
		local enemies = services.EnemyAIService.GetEnemiesInRadius(worldOrArenaId, effectCenter, radius)
		for _, enemy in ipairs(enemies) do
			if enemy.CurrentHP > 0 then
				if services.EnemyAIService.ApplyDamageToEnemy(player, enemy.EnemyUID, skillDamage) then
					table.insert(hitEnemyUIDs, enemy.EnemyUID)
					services.CombatService.PushDamageNumber(player, enemy.Position, skillDamage, isCrit, true, enemy.EnemyUID, false)
				end
			end
		end
	end

	-- Squad heal (e.g. Chopper 8%, Yuta 4%/7%)
	if def.SkillHealPercent and def.SkillHealPercent > 0 then
		for _, allyState in pairs(squadStates) do
			if not allyState.IsKnockedOut and allyState.CurrentHP > 0 then
				local healAmount = math.max(1, math.floor(allyState.MaxHP * def.SkillHealPercent + 0.5))
				allyState.CurrentHP = math.min(allyState.MaxHP, allyState.CurrentHP + healAmount)
			end
		end
	end

	-- AoE Stun (e.g. Shanks, Roger)
	if def.SkillStunSec and def.SkillStunSec > 0 then
		local stunRadius = math.max(10, def.SkillAoERadius)
		services.EnemyAIService.StunEnemiesInRadius(worldOrArenaId, effectCenter, stunRadius, def.SkillStunSec)
	end

	-- Bleed DoT (e.g. Sukuna, Toji)
	if def.SkillBleedPercent and def.SkillBleedPercent > 0 and def.SkillBleedSec and def.SkillBleedSec > 0 then
		local bleedTickDamage = math.max(1, math.floor(finalStats.Damage * def.SkillBleedPercent + 0.5))
		for _, enemyUID in ipairs(hitEnemyUIDs) do
			applyBleedOverTime(player, enemyUID, bleedTickDamage, def.SkillBleedSec)
		end
	end

	-- Broadcast R15 Procedural Skill VFX event to nearby clients
	CombatVFXReplicator.BroadcastUnitSkill({
		OwnerUserId = player.UserId,
		CasterGUID = state.GUID,
		UnitId = def.Id,
		OriginPos = state.Position,
		TargetPos = effectCenter,
		SkillName = def.SkillName,
	})
end

function SkillAndReviveService.TriggerUnitUltimate(
	player: Player,
	unitGUID: string,
	targetEnemyUID: string?,
	targetPos: Vector3?
)
	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return
	end

	local squadStates = services.CombatService.GetSquadRuntimeStates(player)
	if not squadStates then
		return
	end

	local state = squadStates[unitGUID]
	if not state or state.IsKnockedOut or state.CurrentHP <= 0 then
		return
	end

	local unitInst = profile.Units[unitGUID]
	local def = GameConfig.Units[state.UnitId]
	if not unitInst or not def then
		return
	end

	local buffs = services.CombatService.GetActiveBuffMultipliers(player)
	local cmdDamageBuff = buffs.DamageBuff or 0
	local mode = services.CombatService.GetPlayerMode(player)
	triggerUnitSkill(player, state, unitInst, def, profile, squadStates, cmdDamageBuff, mode, targetEnemyUID, targetPos)
end

function SkillAndReviveService.KnockOutUnit(player: Player, unitGUID: string)
	local squadStates = services.CombatService.GetSquadRuntimeStates(player)
	if not squadStates then
		return
	end

	local state = squadStates[unitGUID]
	if not state or state.IsKnockedOut then
		return
	end

	local mode = services.CombatService.GetPlayerMode(player)
	local reviveSeconds = if mode == "OpenWorld"
		then GameConfig.ServerLimits.OpenWorldReviveSeconds
		else GameConfig.ServerLimits.DungeonReviveSeconds

	state.IsKnockedOut = true
	state.CurrentHP = 0
	state.ShieldHP = 0
	state.ClickCharge = 0
	state.ReviveAtClock = os.clock() + reviveSeconds
end

function SkillAndReviveService.InstantReviveAllUnits(player: Player)
	local squadStates = services.CombatService.GetSquadRuntimeStates(player)
	if not squadStates then
		return
	end

	for _, state in pairs(squadStates) do
		if state.IsKnockedOut or state.CurrentHP < state.MaxHP then
			reviveUnitState(state)
		end
	end
end

local function handleSelectCommanderSkill(player: Player, skillIdArg: any): { [string]: any }
	if not Remotes.CheckRateLimit(player, "SelectCommanderSkill", 5, 1) then
		return { Success = false, Message = "Rate limit exceeded" }
	end

	if not Remotes.Validators.IsNonEmptyString(skillIdArg, 32) then
		return { Success = false, Message = "Invalid skill id" }
	end

	local skillId = skillIdArg :: Types.CommanderSkillId
	if not (GameConfig.CommanderSkills :: { [string]: any })[skillId] then
		return { Success = false, Message = "Unknown commander skill" }
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile not loaded" }
	end

	local level = profile.CommanderSkillLevels[skillId] or 0
	if level < 1 then
		return { Success = false, Message = "Commander skill is locked" }
	end

	local ok = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if (data.CommanderSkillLevels[skillId] or 0) < 1 then
			return false
		end
		data.EquippedCommanderSkill = skillId
		return true
	end, "CommanderSkill")

	if not ok then
		return { Success = false, Message = "Failed to equip commander skill" }
	end

	local playerCooldowns = commanderCooldowns[player.UserId]
	local readyAt = if playerCooldowns then (playerCooldowns[skillId] or 0) else 0
	player:SetAttribute("CommanderCooldownEnd", readyAt)

	return {
		Success = true,
		EquippedCommanderSkill = skillId,
	}
end

local function handleCastCommanderSkill(player: Player, skillIdArg: any): { [string]: any }
	if not Remotes.CheckRateLimit(player, "CastCommanderSkill", 5, 1) then
		return { Success = false, Message = "Rate limit exceeded" }
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile not loaded" }
	end

	local skillId: Types.CommanderSkillId = profile.EquippedCommanderSkill
	if Remotes.Validators.IsNonEmptyString(skillIdArg, 32) and (GameConfig.CommanderSkills :: { [string]: any })[skillIdArg :: string] then
		skillId = skillIdArg :: Types.CommanderSkillId
	end

	local skillCfg = (GameConfig.CommanderSkills :: { [string]: any })[skillId]
	if not skillCfg then
		return { Success = false, Message = "Invalid commander skill" }
	end

	local unlockedLevel = profile.CommanderSkillLevels[skillId] or 0
	if unlockedLevel < 1 then
		return { Success = false, Message = "Commander skill is locked" }
	end

	local userId = player.UserId
	local playerCooldowns = commanderCooldowns[userId]
	if not playerCooldowns then
		playerCooldowns = {}
		commanderCooldowns[userId] = playerCooldowns
	end

	local now = os.clock()
	local readyAt = playerCooldowns[skillId] or 0
	if now < readyAt then
		return {
			Success = false,
			Message = "Skill on cooldown",
			RemainingSeconds = math.ceil(readyAt - now),
		}
	end

	playerCooldowns[skillId] = now + skillCfg.CooldownSeconds
	player:SetAttribute("CommanderCooldownEnd", playerCooldowns[skillId])

	if skillId == "HealShield" then
		local squadStates = services.CombatService.GetSquadRuntimeStates(player)
		if squadStates then
			for _, state in pairs(squadStates) do
				if not state.IsKnockedOut and state.CurrentHP > 0 then
					local healAmount = math.max(1, math.floor(state.MaxHP * skillCfg.HealPercent + 0.5))
					state.CurrentHP = math.min(state.MaxHP, state.CurrentHP + healAmount)
					local shieldAmount = math.max(1, math.floor(state.MaxHP * skillCfg.ShieldPercent + 0.5))
					state.ShieldHP = math.max(state.ShieldHP, shieldAmount)
				end
			end
		end

		local nextToken = (shieldExpireTokens[userId] or 0) + 1
		shieldExpireTokens[userId] = nextToken
		task.delay(skillCfg.DurationSeconds, function()
			if not player.Parent or shieldExpireTokens[userId] ~= nextToken then
				return
			end
			local currentStates = services.CombatService.GetSquadRuntimeStates(player)
			if currentStates then
				for _, state in pairs(currentStates) do
					state.ShieldHP = 0
				end
			end
		end)
	elseif skillId == "RageBuff" then
		services.CombatService.ApplySquadBuff(player, "DamageBuff", skillCfg.DamageBonus, skillCfg.DurationSeconds)
		services.CombatService.ApplySquadBuff(player, "SpeedBuff", skillCfg.SpeedBonus, skillCfg.DurationSeconds)
	elseif skillId == "ShockwaveStun" then
		local mode = services.CombatService.GetPlayerMode(player)
		local center = getPlayerPosition(player, nil)
		local worldOrArenaId = resolveWorldOrArenaId(player, mode, center)
		services.EnemyAIService.StunEnemiesInRadius(worldOrArenaId, center, skillCfg.Radius, skillCfg.StunSeconds)
	end

	return {
		Success = true,
		SkillId = skillId,
		CooldownSeconds = skillCfg.CooldownSeconds,
		CooldownUntil = now + skillCfg.CooldownSeconds,
	}
end

function SkillAndReviveService.Init(registry: Types.ServiceRegistry)
	services = registry
end

function SkillAndReviveService.Start()
	if started then
		return
	end
	started = true

	local selectFn = Remotes.GetFunction(Remotes.FunctionNames.SelectCommanderSkill)
	selectFn.OnServerInvoke = handleSelectCommanderSkill

	local castFn = Remotes.GetFunction(Remotes.FunctionNames.CastCommanderSkill)
	castFn.OnServerInvoke = handleCastCommanderSkill

	Players.PlayerRemoving:Connect(function(player: Player)
		local userId = player.UserId
		commanderCooldowns[userId] = nil
		shieldExpireTokens[userId] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local squadStates = services.CombatService.GetSquadRuntimeStates(player)
				if squadStates then
					for _, state in pairs(squadStates) do
						if state.IsKnockedOut and state.ReviveAtClock > 0 and now >= state.ReviveAtClock then
							reviveUnitState(state)
						end
					end
				end
			end
		end
	end)
end

return SkillAndReviveService
