--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local BASE_WALK_SPEED = 16
local SPRINT_WALK_SPEED = 26
local COMMANDER_CLICK_RANGE = 75
local ENEMY_FOCUS_LEASH_RANGE = 95
local UNIT_ATTACK_RANGE = 75
local ENEMY_SYNC_RADIUS = 300
local SYNC_INTERVAL_SECONDS = 0.15
local FORMATION_RADIUS = 8.0
local TELEPORT_SNAP_DISTANCE = 60
local IDLE_SEARCH_RETRY_SECONDS = 0.25
local MIN_UNIT_ATTACK_INTERVAL = 0.62
local MAX_UNIT_ATTACK_INTERVAL = 1.15
local BASE_SPEED_DIVISOR = 20
local BASIC_ATTACKS_PER_SKILL = 8
local BLACK_FLASH_MULT = 1.35
local BLACK_FLASH_CHANCE = 0.10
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
	CurrentWorldOrArenaId: string,
	FocusedEnemyUID: string?,
	FocusedApproachOrigin: Vector3?,
	ManualDisengaged: boolean,
	AutoClickEnabled: boolean,
	IsSprinting: boolean,
	SquadInitialized: boolean,
	SquadStates: { [string]: Types.UnitCombatRuntimeState },
	SquadOrder: { string },
	UnitNextAttackClock: { [string]: number },
	UnitSkillEndClock: { [string]: number },
	Buffs: { [string]: BuffEntry },
	PendingDamageNumbers: { DamageNumberEvent },
	PendingSkillEvents: { SkillEventPayload },
	CommanderCooldownEnd: number,
	LastSyncClock: number,
	CharacterConn: RBXScriptConnection?,
}

type WorldAnchor = {
	WorldId: string,
	Points: { Vector3 },
}

local WORLD_ANCHORS: { WorldAnchor } = {}
do
	table.insert(WORLD_ANCHORS, {
		WorldId = "Lobby",
		Points = { GameConfig.Worlds.Lobby.SpawnPosition },
	})

	local dbPoints: { Vector3 } = { GameConfig.Worlds.DragonBall.SpawnPosition, GameConfig.Worlds.DragonBall.BossPosition }
	for _, z in ipairs(GameConfig.Worlds.DragonBall.MobZones) do
		table.insert(dbPoints, z)
	end
	table.insert(WORLD_ANCHORS, { WorldId = "DragonBall", Points = dbPoints })

	local opPoints: { Vector3 } = { GameConfig.Worlds.OnePiece.SpawnPosition, GameConfig.Worlds.OnePiece.BossPosition }
	for _, z in ipairs(GameConfig.Worlds.OnePiece.MobZones) do
		table.insert(opPoints, z)
	end
	table.insert(WORLD_ANCHORS, { WorldId = "OnePiece", Points = opPoints })

	local jjkPoints: { Vector3 } = { GameConfig.Worlds.JujutsuKaisen.SpawnPosition, GameConfig.Worlds.JujutsuKaisen.BossPosition }
	for _, z in ipairs(GameConfig.Worlds.JujutsuKaisen.MobZones) do
		table.insert(jjkPoints, z)
	end
	table.insert(WORLD_ANCHORS, { WorldId = "JujutsuKaisen", Points = jjkPoints })

	local minePoints: { Vector3 } = { GameConfig.Worlds.MiningZone.SpawnPosition }
	for _, zone in pairs(GameConfig.Mining.Zones) do
		table.insert(minePoints, zone.Center)
	end
	table.insert(WORLD_ANCHORS, { WorldId = "MiningZone", Points = minePoints })
end

local CombatService = {}

local serviceRegistry: Types.ServiceRegistry? = nil
local sessions: { [Player]: PlayerCombatSession } = {}
local rng = Random.new()
local started = false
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

local function snapSquadToFormation(session: PlayerCombatSession, cmdPos: Vector3, cmdLook: Vector3)
	local total = #session.SquadOrder
	for idx, unitGUID in ipairs(session.SquadOrder) do
		local state = session.SquadStates[unitGUID]
		if state then
			state.Position = computeFormationPosition(cmdPos, cmdLook, idx, total)
		end
	end
end

local function applyCommanderWalkSpeed(session: PlayerCombatSession)
	local _, humanoid = getCommanderParts(session.Player)
	if not humanoid then
		return
	end

	local baseSpeed = if session.IsSprinting then SPRINT_WALK_SPEED else BASE_WALK_SPEED
	local moveSpeedBonus = 0
	if serviceRegistry then
		local profile = serviceRegistry.ProfileManager.GetProfileData(session.Player)
		if profile then
			moveSpeedBonus = StatCalculator.GetAchievementBonuses(profile).MoveSpeedBonus
		end
	end

	humanoid.WalkSpeed = baseSpeed * (1 + math.max(0, moveSpeedBonus))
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

	local cmdRoot = getCommanderParts(session.Player)
	if cmdRoot then
		snapSquadToFormation(session, cmdRoot.Position, cmdRoot.CFrame.LookVector)
	end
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
		Mode = "OpenWorld",
		ArenaId = nil,
		CurrentWorldOrArenaId = "Lobby",
		FocusedEnemyUID = nil,
		FocusedApproachOrigin = nil,
		ManualDisengaged = false,
		AutoClickEnabled = false,
		IsSprinting = false,
		SquadInitialized = false,
		SquadStates = {},
		SquadOrder = {},
		UnitNextAttackClock = {},
		UnitSkillEndClock = {},
		Buffs = {},
		PendingDamageNumbers = {},
		PendingSkillEvents = {},
		CommanderCooldownEnd = 0,
		LastSyncClock = os.clock() - (rng:NextNumber() * SYNC_INTERVAL_SECONDS),
		CharacterConn = nil,
	}
	sessions[player] = session

	player:SetAttribute("CombatMode", "OpenWorld")
	player:SetAttribute("ArenaId", "")
	player:SetAttribute("IsSprinting", false)

	session.CharacterConn = player.CharacterAdded:Connect(function(character: Model)
		task.spawn(bindCharacter, session, character)
	end)

	if player.Character then
		task.spawn(bindCharacter, session, player.Character)
	end

	return session
end

local function cleanupPlayerSession(player: Player)
	local session = sessions[player]
	if session then
		if session.CharacterConn then
			session.CharacterConn:Disconnect()
			session.CharacterConn = nil
		end
		table.clear(session.SquadStates)
		table.clear(session.SquadOrder)
		table.clear(session.UnitNextAttackClock)
		table.clear(session.UnitSkillEndClock)
		table.clear(session.Buffs)
		table.clear(session.PendingDamageNumbers)
		table.clear(session.PendingSkillEvents)
		sessions[player] = nil
	end
	Remotes.CleanupPlayer(player)
end

local function getPlayerWorldOrArenaId(session: PlayerCombatSession, cmdPos: Vector3?): string
	if session.Mode ~= "OpenWorld" then
		if session.ArenaId and session.ArenaId ~= "" then
			return session.ArenaId
		end
		return session.Mode .. "_" .. tostring(session.Player.UserId)
	end

	if cmdPos then
		local bestWorld = "Lobby"
		local bestDist = math.huge
		for _, anchor in ipairs(WORLD_ANCHORS) do
			for _, pt in ipairs(anchor.Points) do
				local dist = (cmdPos - pt).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestWorld = anchor.WorldId
				end
			end
		end
		return bestWorld
	end

	if session.ArenaId and session.ArenaId ~= "" then
		return session.ArenaId
	end
	return "Lobby"
end

local function extractCombatBuffs(buffs: { [string]: number }): (number, number)
	local totalDamageBuff = 0
	local totalSpeedBuff = 0

	for key, val in pairs(buffs) do
		if type(val) == "number" and val > 0 then
			local lower = string.lower(key)
			if lower == "ragebuff" then
				totalDamageBuff += val
				totalSpeedBuff += val
			else
				if string.find(lower, "damage", 1, true) or string.find(lower, "dmg", 1, true) or string.find(lower, "atk", 1, true) then
					totalDamageBuff += val
				end
				if string.find(lower, "speed", 1, true) or string.find(lower, "spd", 1, true) or string.find(lower, "haste", 1, true) then
					totalSpeedBuff += val
				end
			end
		end
	end

	return totalDamageBuff, totalSpeedBuff
end

local function pushDamageNumberInternal(session: PlayerCombatSession, ev: DamageNumberEvent)
	if #session.PendingDamageNumbers < MAX_DAMAGE_EVENTS_PER_SYNC then
		table.insert(session.PendingDamageNumbers, ev)
	end
end

local function pushSkillEventInternal(session: PlayerCombatSession, ev: SkillEventPayload)
	if #session.PendingSkillEvents < MAX_SKILL_EVENTS_PER_SYNC then
		table.insert(session.PendingSkillEvents, ev)
	end
end

function CombatService.GetPlayerMode(player: Player): Types.ActiveMode
	local session = sessions[player]
	if session then
		return session.Mode
	end
	return "OpenWorld"
end

function CombatService.SetPlayerMode(player: Player, mode: Types.ActiveMode, arenaId: string?)
	if mode ~= "OpenWorld" and mode ~= "Trial" and mode ~= "Raid" then
		return
	end
	local session = getOrCreateSession(player)
	if not session then
		return
	end

	session.Mode = mode
	session.ArenaId = if arenaId and arenaId ~= "" then arenaId else nil
	player:SetAttribute("CombatMode", mode)
	player:SetAttribute("ArenaId", session.ArenaId or "")

	local cmdRoot = getCommanderParts(player)
	session.CurrentWorldOrArenaId = getPlayerWorldOrArenaId(session, if cmdRoot then cmdRoot.Position else nil)
	if cmdRoot then
		snapSquadToFormation(session, cmdRoot.Position, cmdRoot.CFrame.LookVector)
	end
end

function CombatService.GetSquadRuntimeStates(player: Player): { [string]: Types.UnitCombatRuntimeState }
	local session = getOrCreateSession(player)
	if not session then
		return {}
	end
	if not session.SquadInitialized and serviceRegistry then
		local profile = serviceRegistry.ProfileManager.GetProfileData(player)
		if profile then
			CombatService.RebuildSquadRuntime(player)
		end
	end
	return session.SquadStates
end

function CombatService.GetActiveBuffSnapshot(player: Player): ({ [string]: number }, { [string]: number })
	local session = sessions[player]
	if not session then
		return {}, {}
	end

	local now = os.clock()
	local result: { [string]: number } = {}
	local durations: { [string]: number } = {}
	local expiredKeys: { string }? = nil

	for key, entry in pairs(session.Buffs) do
		local rem = entry.ExpiresAt - now
		if rem > 0 then
			result[key] = entry.BonusValue
			durations[key] = rem
		else
			if not expiredKeys then
				expiredKeys = {}
			end
			table.insert(expiredKeys :: { string }, key)
		end
	end

	if expiredKeys then
		for _, key in ipairs(expiredKeys) do
			session.Buffs[key] = nil
		end
	end

	return result, durations
end

function CombatService.GetActiveBuffMultipliers(player: Player): { [string]: number }
	local mults = CombatService.GetActiveBuffSnapshot(player)
	return mults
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

	local now = os.clock()
	local expiresAt = now + durationSec
	local existing = session.Buffs[buffKey]

	if existing and existing.ExpiresAt > now then
		if existing.BonusValue > bonusValue then
			existing.ExpiresAt = math.max(existing.ExpiresAt, expiresAt)
		else
			existing.BonusValue = bonusValue
			existing.ExpiresAt = math.max(existing.ExpiresAt, expiresAt)
		end
	else
		session.Buffs[buffKey] = {
			BonusValue = bonusValue,
			ExpiresAt = expiresAt,
		}
	end
end

function CombatService.RebuildSquadRuntime(player: Player)
	local services = serviceRegistry
	if not services then
		return
	end

	local session = getOrCreateSession(player)
	if not session then
		return
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return
	end

	session.SquadInitialized = true

	local cmdRoot = getCommanderParts(player)
	local cmdPos = if cmdRoot then cmdRoot.Position else GameConfig.Worlds.Lobby.SpawnPosition
	local cmdLook = if cmdRoot then cmdRoot.CFrame.LookVector else Vector3.new(0, 0, -1)

	local validGUIDs: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, unitGUID in ipairs(profile.ActiveSquad) do
		if not seen[unitGUID] and profile.Units[unitGUID] then
			seen[unitGUID] = true
			table.insert(validGUIDs, unitGUID)
		end
	end

	local newStates: { [string]: Types.UnitCombatRuntimeState } = {}
	local newAttackClocks: { [string]: number } = {}
	local newSkillEndClocks: { [string]: number } = {}
	local total = #validGUIDs

	for idx, unitGUID in ipairs(validGUIDs) do
		local unit = profile.Units[unitGUID]
		local stats = StatCalculator.CalculateUnitFinalStats(unit, profile, 0)
		local oldState = session.SquadStates[unitGUID]

		if oldState then
			local nextHP = 0
			if not oldState.IsKnockedOut and oldState.CurrentHP > 0 then
				local oldMax = math.max(1, oldState.MaxHP)
				local ratio = math.clamp(oldState.CurrentHP / oldMax, 0, 1)
				nextHP = math.clamp(math.floor(ratio * stats.MaxHP + 0.5), 1, stats.MaxHP)
			end
			newStates[unitGUID] = {
				GUID = unitGUID,
				UnitId = unit.UnitId,
				CurrentHP = nextHP,
				MaxHP = stats.MaxHP,
				ShieldHP = if oldState.IsKnockedOut then 0 else math.max(0, oldState.ShieldHP),
				ClickCharge = oldState.ClickCharge,
				IsKnockedOut = oldState.IsKnockedOut,
				ReviveAtClock = oldState.ReviveAtClock,
				Position = oldState.Position,
			}
			newAttackClocks[unitGUID] = session.UnitNextAttackClock[unitGUID] or 0
			newSkillEndClocks[unitGUID] = session.UnitSkillEndClock[unitGUID] or 0
		else
			newStates[unitGUID] = {
				GUID = unitGUID,
				UnitId = unit.UnitId,
				CurrentHP = stats.MaxHP,
				MaxHP = stats.MaxHP,
				ShieldHP = 0,
				ClickCharge = 0,
				IsKnockedOut = false,
				ReviveAtClock = 0,
				Position = computeFormationPosition(cmdPos, cmdLook, idx, total),
			}
			newAttackClocks[unitGUID] = 0
			newSkillEndClocks[unitGUID] = 0
		end
	end

	session.SquadStates = newStates
	session.SquadOrder = validGUIDs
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
		Timestamp = os.clock(),
	})
end

function CombatService.PushSkillEvent(player: Player, casterGUID: string, unitOrSkillId: string, targetPos: Vector3, targetType: string)
	local session = sessions[player]
	if not session then
		return
	end
	pushSkillEventInternal(session, {
		CasterGUID = casterGUID,
		UnitOrSkillId = unitOrSkillId,
		TargetPos = targetPos,
		TargetType = targetType,
		Timestamp = os.clock(),
	})
end

function CombatService.SetCommanderCooldownEnd(player: Player, cooldownEndClock: number)
	local session = getOrCreateSession(player)
	if not session then
		return
	end
	session.CommanderCooldownEnd = cooldownEndClock
	player:SetAttribute("CommanderCooldownEnd", cooldownEndClock)
end

local function onPlayerClickAttack(player: Player, payload: any)
	local services = serviceRegistry
	if not services then
		return
	end

	local session = getOrCreateSession(player)
	if not session then
		return
	end

	local cmdRoot, humanoid = getCommanderParts(player)
	if not cmdRoot or not humanoid or humanoid.Health <= 0 then
		return
	end

	if not Remotes.CheckClickRateLimit(player) then
		return
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return
	end

	local requestedEnemyUID: string? = nil
	local clearIfEmpty = false
	local toggleOnly = false
	if type(payload) == "string" then
		if Remotes.Validators.IsNonEmptyString(payload, 64) then
			requestedEnemyUID = payload :: string
		end
	elseif type(payload) == "table" then
		local tbl = payload :: { [string]: any }
		if type(tbl.AutoClickEnabled) == "boolean" then
			local hasAutoPass = profile.OwnedGamepasses ~= nil and profile.OwnedGamepasses["GP_AutoClick"] == true
			session.AutoClickEnabled = hasAutoPass and (tbl.AutoClickEnabled == true)
			if session.AutoClickEnabled then
				session.ManualDisengaged = false
			end
		end
		toggleOnly = (tbl.ToggleOnly == true)
		clearIfEmpty = (tbl.ClearIfEmpty == true)
		local candidate = tbl.TargetEnemyUID or tbl.targetEnemyUID or tbl.EnemyUID or tbl.enemyUID
		if Remotes.Validators.IsNonEmptyString(candidate, 64) then
			requestedEnemyUID = candidate :: string
		end
	elseif payload == nil then
		clearIfEmpty = true
	end

	if toggleOnly then
		return
	end

	local cmdPos = cmdRoot.Position
	local worldOrArenaId = getPlayerWorldOrArenaId(session, cmdPos)

	local targetEnemy: Types.EnemyRuntimeState? = nil
	if requestedEnemyUID then
		local searchRadius = if requestedEnemyUID == session.FocusedEnemyUID then ENEMY_FOCUS_LEASH_RANGE else COMMANDER_CLICK_RANGE
		local nearby = services.EnemyAIService.GetEnemiesInRadius(worldOrArenaId, cmdPos, searchRadius)
		for _, enemy in ipairs(nearby) do
			if enemy.EnemyUID == requestedEnemyUID and enemy.CurrentHP > 0 then
				targetEnemy = enemy
				break
			end
		end
	end

	local prevFocused = session.FocusedEnemyUID
	if targetEnemy then
		if session.FocusedEnemyUID == targetEnemy.EnemyUID then
			-- Second click on the same target toggles attack OFF cleanly
			session.FocusedEnemyUID = nil
			session.FocusedApproachOrigin = nil
			session.ManualDisengaged = true
		else
			session.FocusedEnemyUID = targetEnemy.EnemyUID
			session.FocusedApproachOrigin = cmdPos
			session.ManualDisengaged = false
		end
	elseif clearIfEmpty then
		session.FocusedEnemyUID = nil
		session.FocusedApproachOrigin = nil
	end

	if session.FocusedEnemyUID ~= prevFocused then
		session.LastSyncClock = 0
	end
end

local function onToggleSprint(player: Player, payload: any)
	if not Remotes.CheckRateLimit(player, "ToggleSprint", 15, 1.0) then
		return
	end

	local session = getOrCreateSession(player)
	if not session then
		return
	end

	local nextSprint: boolean
	if type(payload) == "boolean" then
		nextSprint = payload
	elseif type(payload) == "table" then
		local tbl = payload :: { [string]: any }
		if type(tbl.IsSprinting) == "boolean" then
			nextSprint = tbl.IsSprinting
		elseif type(tbl.isSprinting) == "boolean" then
			nextSprint = tbl.isSprinting
		elseif type(tbl.Enabled) == "boolean" then
			nextSprint = tbl.Enabled
		else
			nextSprint = not session.IsSprinting
		end
	elseif payload == nil then
		nextSprint = not session.IsSprinting
	else
		return
	end

	session.IsSprinting = nextSprint
	player:SetAttribute("IsSprinting", nextSprint)
	applyCommanderWalkSpeed(session)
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
	if profile and not session.SquadInitialized then
		CombatService.RebuildSquadRuntime(player)
	end

	local cmdRoot, humanoid = getCommanderParts(player)
	local cmdPos: Vector3? = nil
	local prevWorld = session.CurrentWorldOrArenaId
	local worldOrArenaId = getPlayerWorldOrArenaId(session, if cmdRoot then cmdRoot.Position else nil)
	if worldOrArenaId ~= prevWorld then
		session.ManualDisengaged = false
		session.FocusedEnemyUID = nil
		session.FocusedApproachOrigin = nil
	end
	session.CurrentWorldOrArenaId = worldOrArenaId
	local cachedActiveBuffs: { [string]: number }? = nil

	if cmdRoot then
		local rootPos = cmdRoot.Position
		local rootLook = cmdRoot.CFrame.LookVector
		cmdPos = rootPos

		local focusedEnemy: Types.EnemyRuntimeState? = nil
		if session.FocusedEnemyUID then
			local inFocusRange = services.EnemyAIService.GetEnemiesInRadius(worldOrArenaId, rootPos, ENEMY_FOCUS_LEASH_RANGE)
			for _, enemy in ipairs(inFocusRange) do
				if enemy.EnemyUID == session.FocusedEnemyUID and enemy.CurrentHP > 0 then
					focusedEnemy = enemy
					break
				end
			end
			if not focusedEnemy then
				session.FocusedEnemyUID = nil
				session.FocusedApproachOrigin = nil
			end
		end

		local hasAutoClickPass = if profile and profile.OwnedGamepasses then (profile.OwnedGamepasses["GP_AutoClick"] == true) else false
		local autoAcquire = (not session.ManualDisengaged) and ((worldOrArenaId ~= "Lobby") or (session.AutoClickEnabled and hasAutoClickPass))
		local engageAnchorEnemy: Types.EnemyRuntimeState? = focusedEnemy
		if not engageAnchorEnemy and autoAcquire then
			engageAnchorEnemy = services.EnemyAIService.GetNearestAliveEnemy(worldOrArenaId, rootPos, UNIT_ATTACK_RANGE)
		end

		local total = #session.SquadOrder
		local engageApproach = session.FocusedApproachOrigin or rootPos
		for idx, unitGUID in ipairs(session.SquadOrder) do
			local state = session.SquadStates[unitGUID]
			if state then
				local isCastingSkill = (session.UnitSkillEndClock[unitGUID] or 0) > now
				local lerpAlpha = if isCastingSkill and GameConfig.RANGED_STANDOFF_UNITS[state.UnitId]
					then math.min(1, dt * 14)
					else math.min(1, dt * 10)
				local targetPos = if engageAnchorEnemy and not state.IsKnockedOut
					then GameConfig.ComputeCombatEngagePos(engageAnchorEnemy.Position, engageApproach, idx, total, state.UnitId, isCastingSkill)
					else computeFormationPosition(rootPos, rootLook, idx, total)
				if (state.Position - targetPos).Magnitude > TELEPORT_SNAP_DISTANCE then
					state.Position = targetPos
				else
					state.Position = state.Position:Lerp(targetPos, lerpAlpha)
				end
			end
		end

		if profile and humanoid and humanoid.Health > 0 and total > 0 then
			local activeBuffs = CombatService.GetActiveBuffMultipliers(player)
			cachedActiveBuffs = activeBuffs
			local cmdDmgBuff, speedBuff = extractCombatBuffs(activeBuffs)

			for _, unitGUID in ipairs(session.SquadOrder) do
				local state = session.SquadStates[unitGUID]
				if state and not state.IsKnockedOut and state.CurrentHP > 0 then
					local nextAttack = session.UnitNextAttackClock[unitGUID] or 0
					if now >= nextAttack then
						local unit = profile.Units[unitGUID]
						if unit then
							local target: Types.EnemyRuntimeState? = focusedEnemy
							if not target and autoAcquire then
								target = services.EnemyAIService.GetNearestAliveEnemy(worldOrArenaId, state.Position, UNIT_ATTACK_RANGE)
							end
							if target then
								local stats = StatCalculator.CalculateUnitFinalStats(unit, profile, cmdDmgBuff)
								local effectiveSpeed = math.max(1, stats.Speed * (1 + speedBuff))
								local interval = math.clamp(BASE_SPEED_DIVISOR / effectiveSpeed, MIN_UNIT_ATTACK_INTERVAL, MAX_UNIT_ATTACK_INTERVAL)

								if state.ClickCharge < BASIC_ATTACKS_PER_SKILL then
									state.ClickCharge += 1
									local comboStep = ((state.ClickCharge - 1) % 4) + 1
									session.UnitNextAttackClock[unitGUID] = now + interval

									local isJJK = string.sub(state.UnitId, 1, 4) == "JJK_"
									local isBlackFlash = isJJK and (rng:NextNumber() < BLACK_FLASH_CHANCE)
									local isCrit = isBlackFlash or (rng:NextNumber() < stats.CritRate)
									local rawDamage = if isBlackFlash
										then (stats.Damage * stats.CritDamage * BLACK_FLASH_MULT)
										elseif isCrit then (stats.Damage * stats.CritDamage)
										else stats.Damage
									local finalDamage = math.max(1, math.floor(rawDamage + 0.5))

									local applied = services.EnemyAIService.ApplyDamageToEnemy(player, target.EnemyUID, finalDamage)
									if applied then
										pushDamageNumberInternal(session, {
											Position = target.Position,
											Damage = finalDamage,
											Amount = finalDamage,
											IsCrit = isCrit,
											IsSkill = false,
											IsBlackFlash = isBlackFlash,
											ComboStep = comboStep,
											SourceType = "UnitAttack",
											AttackerUnitGUID = unitGUID,
											TargetEnemyUID = target.EnemyUID,
											Timestamp = now,
										})
									end
								else
									state.ClickCharge = 0
									local skillDur = GameConfig.GetUnitSkillDuration(state.UnitId)
									session.UnitSkillEndClock[unitGUID] = now + skillDur
									session.UnitNextAttackClock[unitGUID] = now + skillDur + 0.25
									services.SkillAndReviveService.TriggerUnitUltimate(player, unitGUID, target.EnemyUID, target.Position)
								end
							else
								session.UnitNextAttackClock[unitGUID] = now + IDLE_SEARCH_RETRY_SECONDS
							end
						else
							session.UnitNextAttackClock[unitGUID] = now + IDLE_SEARCH_RETRY_SECONDS
						end
					end
				end
			end
		end
	end

	if (now - session.LastSyncClock) >= SYNC_INTERVAL_SECONDS then
		session.LastSyncClock = now
		local syncEvent = combatStateSyncEvent
		if syncEvent and player.Parent == Players then
			local enemies: { Types.EnemyRuntimeState }
			if cmdPos then
				enemies = services.EnemyAIService.GetEnemiesInRadius(worldOrArenaId, cmdPos, ENEMY_SYNC_RADIUS)
			else
				enemies = {}
			end

			local damageNumbers = session.PendingDamageNumbers
			if #damageNumbers > 0 then
				session.PendingDamageNumbers = {}
			end

			local skillEvents = session.PendingSkillEvents
			if #skillEvents > 0 then
				session.PendingSkillEvents = {}
			end

			local attrCooldown = player:GetAttribute("CommanderCooldownEnd")
			local attrCooldownNum = if type(attrCooldown) == "number" then attrCooldown else 0
			local cooldownEnd = math.max(session.CommanderCooldownEnd, attrCooldownNum)
			local cooldownRemaining = 0
			if cooldownEnd > 1000000000 then
				cooldownRemaining = math.max(0, cooldownEnd - Workspace:GetServerTimeNow())
			elseif cooldownEnd > now then
				cooldownRemaining = cooldownEnd - now
			end

			local activeBuffs, activeBuffDurations = CombatService.GetActiveBuffSnapshot(player)
			local playerSquadsMap: { [string]: { [string]: Types.UnitCombatRuntimeState } } = {}
			for otherPlayer, otherSession in pairs(sessions) do
				if otherPlayer ~= player and otherPlayer.Parent == Players and otherSession.CurrentWorldOrArenaId == worldOrArenaId then
					playerSquadsMap[tostring(otherPlayer.UserId)] = otherSession.SquadStates
				end
			end

			syncEvent:FireClient(player, {
				Mode = session.Mode,
				WorldOrArenaId = worldOrArenaId,
				FocusedEnemyUID = session.FocusedEnemyUID,
				SquadStates = session.SquadStates,
				Units = session.SquadStates,
				PlayerSquads = playerSquadsMap,
				ActiveBuffs = activeBuffs,
				ActiveBuffDurations = activeBuffDurations,
				Enemies = enemies,
				DamageNumbers = damageNumbers,
				DamageEvents = damageNumbers,
				SkillEvents = skillEvents,
				CommanderCooldownEnd = cooldownEnd,
				CommanderCooldownRemaining = cooldownRemaining,
				ServerClock = now,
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

	local playerClickEvent = Remotes.GetEvent(Remotes.EventNames.PlayerClickAttack)
	local toggleSprintEvent = Remotes.GetEvent(Remotes.EventNames.ToggleSprint)
	combatStateSyncEvent = Remotes.GetEvent(Remotes.EventNames.CombatStateSync)

	playerClickEvent.OnServerEvent:Connect(onPlayerClickAttack)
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
