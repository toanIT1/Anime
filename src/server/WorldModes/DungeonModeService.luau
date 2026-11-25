--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

export type DungeonActionPayload = {
	Action: string,
	WorldId: Types.WorldId?,
	RoomId: string?,
	ShopItemId: string?,
	Amount: number?,
}

export type DungeonActionResponse = {
	Success: boolean,
	Message: string,
	Data: any?,
}

type TrialShopItemConfig = {
	Id: string,
	Name: string,
	CostTrialShards: number,
	Type: string,
	Key: string,
	Amount: number,
}

type RaidDifficultyConfig = {
	Name: string,
	HPMult: number,
	DamageMult: number,
	ShardMult: number,
	MaterialBonus: number,
}

type RaidBossConfig = {
	BossId: string,
	Name: string,
	BaseHP: number,
	BaseDamage: number,
	BaseRaidShards: number,
	EvoMaterial: string,
}

type TrialSession = {
	Player: Player,
	ArenaId: string,
	Wave: number,
	StartClock: number,
	EndClock: number,
	TotalShardsEarned: number,
	Ended: boolean,
	WaveTransitioning: boolean,
	WaveSpawnSucceeded: boolean,
}

type RaidRoomState = "Lobby" | "InProgress" | "Ended"

type RaidRoom = {
	RoomId: string,
	WorldId: Types.WorldId,
	Host: Player,
	Members: { Player },
	State: RaidRoomState,
	Starting: boolean,
	ArenaId: string,
	Difficulty: string?,
	BossUID: string,
	StartClock: number,
	EndClock: number,
}

local TRIAL_ENEMY_ID = "TrialEnemy"
local ARENA_ENEMY_SEARCH_RADIUS = 10000
local TRIAL_SPAWN_RING_RADIUS = 24
local RAID_BOSS_OFFSET = Vector3.new(0, 0, -24)
local SYNC_INTERVAL_SECONDS = 0.5
local LOGIC_TICK_SECONDS = 0.2

local NORMAL_IRON_HAMMER_CHANCE = 0.30
local NORMAL_MASTER_HAMMER_CHANCE = 0.10
local NIGHTMARE_IRON_HAMMER_CHANCE = 0.45
local NIGHTMARE_MASTER_HAMMER_CHANCE = 0.22

local trialShopMap = (GameConfig.Dungeon.TrialShop :: any) :: { [string]: TrialShopItemConfig }
local raidDifficulties = (GameConfig.Dungeon.Raid.Difficulties :: any) :: { [string]: RaidDifficultyConfig }
local raidWorldBosses = (GameConfig.Dungeon.Raid.WorldBosses :: any) :: { [string]: RaidBossConfig }

local rng = Random.new()

local DungeonModeService = {}

local services: Types.ServiceRegistry? = nil
local dungeonStateEvent: RemoteEvent? = nil
local heartbeatConnection: RBXScriptConnection? = nil
local playerAddedConnection: RBXScriptConnection? = nil
local playerRemovingConnection: RBXScriptConnection? = nil
local characterAddedConnections: { [Player]: RBXScriptConnection } = {}

local activeTrials: { [Player]: TrialSession } = {}
local raidRooms: { [string]: RaidRoom } = {}
local playerToRaidRoom: { [Player]: string } = {}
local playerActionBusy: { [Player]: boolean } = {}
local teleportNonces: { [Player]: number } = {}

local nextArenaNonce = 0
local nextRoomNonce = 0
local logicAccumulator = 0
local syncAccumulator = 0

local function getServices(): Types.ServiceRegistry
	assert(services ~= nil, "[DungeonModeService] Service not initialized via Init()")
	return services :: Types.ServiceRegistry
end

local function makeResponse(success: boolean, message: string, data: any?): DungeonActionResponse
	return {
		Success = success,
		Message = message,
		Data = data,
	}
end

local function ensureSafetyPad(padName: string, centerPos: Vector3)
	if Workspace:FindFirstChild("DungeonArenas") then
		return
	end
	local folder = Workspace:FindFirstChild("DungeonSafetyPads") :: Folder?
	if not folder then
		local created = Instance.new("Folder")
		created.Name = "DungeonSafetyPads"
		created.Parent = Workspace
		folder = created
	end
	local realFolder = folder :: Folder
	if realFolder:FindFirstChild(padName) then
		return
	end

	local pad = Instance.new("Part")
	pad.Name = padName
	pad.Size = Vector3.new(240, 2, 240)
	pad.Position = Vector3.new(centerPos.X, -2, centerPos.Z)
	pad.Anchored = true
	pad.CanCollide = true
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Transparency = 1
	pad.Parent = realFolder
end

local function applyCharacterPivot(character: Model, targetPos: Vector3): boolean
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Sit then
		humanoid.Sit = false
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(CFrame.new(targetPos))
	return true
end

local function teleportPlayerTo(player: Player, targetPos: Vector3)
	local nonce = (teleportNonces[player] or 0) + 1
	teleportNonces[player] = nonce

	local character = player.Character
	if character and applyCharacterPivot(character, targetPos) then
		return
	end

	task.spawn(function()
		local targetChar = player.Character
		if not targetChar then
			targetChar = player.CharacterAdded:Wait()
		end
		if not player:IsDescendantOf(Players) or teleportNonces[player] ~= nonce then
			return
		end
		local realChar = targetChar :: Model
		local hrp = realChar:WaitForChild("HumanoidRootPart", 5) :: BasePart?
		if hrp and player:IsDescendantOf(Players) and teleportNonces[player] == nonce then
			task.defer(function()
				if realChar.Parent and teleportNonces[player] == nonce then
					applyCharacterPivot(realChar, targetPos)
				end
			end)
		end
	end)
end

local function fireDungeonSync(player: Player, payload: { [string]: any })
	if not player:IsDescendantOf(Players) then
		return
	end
	local ev = dungeonStateEvent
	if ev then
		ev:FireClient(player, payload)
	end
end

local function inspectSquadKnockoutState(reg: Types.ServiceRegistry, player: Player): (boolean, number)
	local states = reg.CombatService.GetSquadRuntimeStates(player)
	local total = 0
	local knockedOut = 0
	local soonestRevive = math.huge
	local now = os.clock()

	for _, unitState in pairs(states) do
		total += 1
		if unitState.IsKnockedOut or unitState.CurrentHP <= 0 then
			knockedOut += 1
			if unitState.ReviveAtClock > now and unitState.ReviveAtClock < soonestRevive then
				soonestRevive = unitState.ReviveAtClock
			end
		end
	end

	local allKO = total > 0 and knockedOut == total
	local nextReviveSec = if soonestRevive < math.huge then math.max(0, math.ceil(soonestRevive - now)) else 0
	return allKO, nextReviveSec
end

local function countAliveEnemies(reg: Types.ServiceRegistry, arenaId: string, centerPos: Vector3): number
	local enemies = reg.EnemyAIService.GetEnemiesInRadius(arenaId, centerPos, ARENA_ENEMY_SEARCH_RADIUS)
	local aliveCount = 0
	for _, enemy in ipairs(enemies) do
		if enemy.CurrentHP > 0 then
			aliveCount += 1
		end
	end
	if aliveCount == 0 then
		local nearest = reg.EnemyAIService.GetNearestAliveEnemy(arenaId, centerPos, ARENA_ENEMY_SEARCH_RADIUS)
		if nearest and nearest.CurrentHP > 0 then
			aliveCount = 1
		end
	end
	return aliveCount
end

local function getTrialSyncPayload(reg: Types.ServiceRegistry, session: TrialSession, status: string, aliveCount: number): { [string]: any }
	local allKO, nextReviveSec = inspectSquadKnockoutState(reg, session.Player)
	local timeLeft = if status == "InProgress" then math.max(0, math.ceil(session.EndClock - os.clock())) else 0
	local mode: Types.ActiveMode = if status == "InProgress" then "Trial" else "OpenWorld"

	return {
		Mode = mode,
		Status = status,
		ArenaId = session.ArenaId,
		Wave = session.Wave,
		EnemiesRemaining = aliveCount,
		TimeLeft = timeLeft,
		DurationSeconds = GameConfig.Dungeon.Trial.DurationSeconds,
		TotalShardsEarned = session.TotalShardsEarned,
		AllUnitsKnockedOut = allKO,
		NextUnitReviveIn = nextReviveSec,
	}
end

local function spawnTrialWave(reg: Types.ServiceRegistry, session: TrialSession)
	local trialCfg = GameConfig.Dungeon.Trial
	local count = math.max(1, trialCfg.EnemiesPerWave)
	local scale = trialCfg.WaveGrowthFactor ^ (session.Wave - 1)
	local centerPos = GameConfig.DungeonArenas.Trial
	local spawnedCount = 0

	for i = 1, count do
		local angle = ((i - 1) / count) * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * TRIAL_SPAWN_RING_RADIUS, 0, math.sin(angle) * TRIAL_SPAWN_RING_RADIUS)
		local enemyUID = reg.EnemyAIService.SpawnCustomEnemy(session.ArenaId, TRIAL_ENEMY_ID, centerPos + offset, scale, scale)
		if type(enemyUID) == "string" and enemyUID ~= "" then
			spawnedCount += 1
		end
	end

	session.WaveSpawnSucceeded = spawnedCount > 0
end

local function endTrialSession(session: TrialSession, status: string, shouldTeleportLobby: boolean)
	if session.Ended then
		return
	end
	session.Ended = true
	activeTrials[session.Player] = nil

	local reg = getServices()
	reg.EnemyAIService.ClearArenaEnemies(session.ArenaId)

	if session.Player:IsDescendantOf(Players) then
		reg.CombatService.SetPlayerMode(session.Player, "OpenWorld", nil)
		reg.SkillAndReviveService.InstantReviveAllUnits(session.Player)
		if shouldTeleportLobby then
			teleportPlayerTo(session.Player, GameConfig.Worlds.Lobby.SpawnPosition)
		end
		fireDungeonSync(session.Player, getTrialSyncPayload(reg, session, status, 0))
	end
end

local function serializeRaidRoom(room: RaidRoom): { [string]: any }
	local bossCfg = raidWorldBosses[room.WorldId]
	local membersList = {}
	for _, member in ipairs(room.Members) do
		table.insert(membersList, {
			UserId = member.UserId,
			Name = member.Name,
			IsHost = (member == room.Host),
		})
	end

	return {
		RoomId = room.RoomId,
		WorldId = room.WorldId,
		BossId = if bossCfg then bossCfg.BossId else "",
		BossName = if bossCfg then bossCfg.Name else room.WorldId,
		HostUserId = room.Host.UserId,
		HostName = room.Host.Name,
		MemberCount = #room.Members,
		MaxMembers = GameConfig.ServerLimits.MaxPlayers,
		State = room.State,
		Difficulty = room.Difficulty,
		Members = membersList,
	}
end

local function syncRaidLobbyRoom(room: RaidRoom)
	local summary = serializeRaidRoom(room)
	for _, member in ipairs(room.Members) do
		fireDungeonSync(member, {
			Mode = "OpenWorld" :: Types.ActiveMode,
			Status = "Lobby",
			RoomId = room.RoomId,
			WorldId = room.WorldId,
			BossId = summary.BossId,
			BossName = summary.BossName,
			HostUserId = room.Host.UserId,
			HostName = room.Host.Name,
			MemberCount = summary.MemberCount,
			MaxMembers = summary.MaxMembers,
			Members = summary.Members,
		})
	end
end

local function findRaidBossRuntime(reg: Types.ServiceRegistry, room: RaidRoom): Types.EnemyRuntimeState?
	local centerPos = GameConfig.DungeonArenas.Raid
	local enemies = reg.EnemyAIService.GetEnemiesInRadius(room.ArenaId, centerPos, ARENA_ENEMY_SEARCH_RADIUS)
	for _, enemy in ipairs(enemies) do
		if enemy.CurrentHP > 0 and (enemy.EnemyUID == room.BossUID or enemy.IsBoss) then
			return enemy
		end
	end
	for _, enemy in ipairs(enemies) do
		if enemy.CurrentHP > 0 then
			return enemy
		end
	end
	local nearest = reg.EnemyAIService.GetNearestAliveEnemy(room.ArenaId, centerPos, ARENA_ENEMY_SEARCH_RADIUS)
	if nearest and nearest.CurrentHP > 0 then
		return nearest
	end
	return nil
end

local function syncActiveRaidRoom(reg: Types.ServiceRegistry, room: RaidRoom, bossRuntime: Types.EnemyRuntimeState?)
	local bossCfg = raidWorldBosses[room.WorldId]
	local bossHP = if bossRuntime then math.max(0, bossRuntime.CurrentHP) else 0
	local bossMaxHP = if bossRuntime then math.max(1, bossRuntime.MaxHP) else (if bossCfg then bossCfg.BaseHP else 1)
	local timeLeft = math.max(0, math.ceil(room.EndClock - os.clock()))

	for _, member in ipairs(room.Members) do
		local allKO, nextReviveSec = inspectSquadKnockoutState(reg, member)
		fireDungeonSync(member, {
			Mode = "Raid" :: Types.ActiveMode,
			Status = "InProgress",
			RoomId = room.RoomId,
			WorldId = room.WorldId,
			ArenaId = room.ArenaId,
			Difficulty = room.Difficulty,
			BossId = if bossCfg then bossCfg.BossId else "",
			BossName = if bossCfg then bossCfg.Name else room.WorldId,
			BossHP = bossHP,
			BossMaxHP = bossMaxHP,
			TimeLeft = timeLeft,
			DurationSeconds = GameConfig.Dungeon.Raid.DurationSeconds,
			MemberCount = #room.Members,
			HostUserId = room.Host.UserId,
			AllUnitsKnockedOut = allKO,
			NextUnitReviveIn = nextReviveSec,
		})
	end
end

local function rollRaidHammer(difficultyKey: string): string?
	local isNightmare = difficultyKey == "Nightmare"
	local masterChance = if isNightmare then NIGHTMARE_MASTER_HAMMER_CHANCE else NORMAL_MASTER_HAMMER_CHANCE
	local ironChance = if isNightmare then NIGHTMARE_IRON_HAMMER_CHANCE else NORMAL_IRON_HAMMER_CHANCE
	local roll = rng:NextNumber()

	if roll < masterChance then
		return "MasterHammer"
	elseif roll < (masterChance + ironChance) then
		return "IronHammer"
	end
	return nil
end

local function grantRaidVictoryRewards(reg: Types.ServiceRegistry, member: Player, room: RaidRoom): { [string]: any }
	local bossCfg = raidWorldBosses[room.WorldId]
	local diffKey = room.Difficulty or "Normal"
	local diffCfg = raidDifficulties[diffKey] or raidDifficulties.Normal

	local profile = reg.ProfileManager.GetProfileData(member)
	local shardBonusPct = 0
	if profile then
		shardBonusPct = StatCalculator.GetAchievementBonuses(profile).RaidShardBonusPct
	end

	local shardReward = math.max(1, math.floor(bossCfg.BaseRaidShards * diffCfg.ShardMult * (1 + shardBonusPct) + 0.5))
	local matReward = diffCfg.MaterialBonus
	local hammerId = rollRaidHammer(diffKey)

	reg.ProfileManager.MutateProfile(member, function(data: Types.PlayerProfileData): boolean
		data.Currencies.RaidShards += shardReward
		local currentMat = data.Materials[bossCfg.EvoMaterial] or 0
		data.Materials[bossCfg.EvoMaterial] = currentMat + matReward
		if hammerId then
			local currentHammer = data.Materials[hammerId] or 0
			data.Materials[hammerId] = currentHammer + 1
		end
		return true
	end, nil)

	reg.AchievementService.IncrementProgress(member, "Raids", 1, false)

	return {
		RaidShards = shardReward,
		EvoMaterialId = bossCfg.EvoMaterial,
		EvoMaterialAmount = matReward,
		HammerId = hammerId,
		HammerAmount = if hammerId then 1 else 0,
	}
end

local function finishRaidRoom(room: RaidRoom, status: string)
	if room.State == "Ended" then
		return
	end
	local previousState = room.State
	room.State = "Ended"
	raidRooms[room.RoomId] = nil

	local reg = getServices()
	if previousState == "InProgress" then
		reg.EnemyAIService.ClearArenaEnemies(room.ArenaId)
	end

	local membersCopy = table.clone(room.Members)
	table.clear(room.Members)

	for _, member in ipairs(membersCopy) do
		if playerToRaidRoom[member] == room.RoomId then
			playerToRaidRoom[member] = nil
		end
		if member:IsDescendantOf(Players) then
			local rewards: { [string]: any }? = nil
			if previousState == "InProgress" then
				if status == "Victory" then
					rewards = grantRaidVictoryRewards(reg, member, room)
				end
				reg.CombatService.SetPlayerMode(member, "OpenWorld", nil)
				reg.SkillAndReviveService.InstantReviveAllUnits(member)
				teleportPlayerTo(member, GameConfig.Worlds.Lobby.SpawnPosition)
			end
			fireDungeonSync(member, {
				Mode = "OpenWorld" :: Types.ActiveMode,
				Status = status,
				RoomId = room.RoomId,
				WorldId = room.WorldId,
				Difficulty = room.Difficulty,
				TimeLeft = 0,
				Rewards = rewards,
			})
		end
	end
end

local function removeMemberFromRaidRoom(player: Player, shouldNotifyAndTeleport: boolean)
	local roomId = playerToRaidRoom[player]
	if not roomId then
		return
	end
	playerToRaidRoom[player] = nil

	local room = raidRooms[roomId]
	if not room or room.State == "Ended" then
		return
	end

	for i, member in ipairs(room.Members) do
		if member == player then
			table.remove(room.Members, i)
			break
		end
	end

	local reg = getServices()
	if room.State == "InProgress" and player:IsDescendantOf(Players) then
		reg.CombatService.SetPlayerMode(player, "OpenWorld", nil)
		reg.SkillAndReviveService.InstantReviveAllUnits(player)
		if shouldNotifyAndTeleport then
			teleportPlayerTo(player, GameConfig.Worlds.Lobby.SpawnPosition)
		end
	end

	if shouldNotifyAndTeleport and player:IsDescendantOf(Players) then
		fireDungeonSync(player, {
			Mode = "OpenWorld" :: Types.ActiveMode,
			Status = "Left",
			RoomId = room.RoomId,
			WorldId = room.WorldId,
			TimeLeft = 0,
		})
	end

	if #room.Members == 0 then
		finishRaidRoom(room, "Abandoned")
		return
	end

	if room.Host == player then
		room.Host = room.Members[1]
	end

	if room.State == "Lobby" then
		syncRaidLobbyRoom(room)
	elseif room.State == "InProgress" then
		local bossRuntime = findRaidBossRuntime(reg, room)
		syncActiveRaidRoom(reg, room, bossRuntime)
	end
end

local function handleStartTrial(player: Player): DungeonActionResponse
	local reg = getServices()
	if activeTrials[player] then
		return makeResponse(false, "Already in an active Trial.")
	end
	if playerToRaidRoom[player] then
		return makeResponse(false, "Leave your current Raid room before starting Trial.")
	end
	if reg.CombatService.GetPlayerMode(player) ~= "OpenWorld" then
		return makeResponse(false, "Cannot start Trial while in another mode.")
	end

	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile then
		return makeResponse(false, "Profile data is not loaded yet.")
	end

	nextArenaNonce += 1
	local arenaId = string.format("Trial_%d_%d", player.UserId, nextArenaNonce)
	local now = os.clock()
	local duration = GameConfig.Dungeon.Trial.DurationSeconds

	local session: TrialSession = {
		Player = player,
		ArenaId = arenaId,
		Wave = 1,
		StartClock = now,
		EndClock = now + duration,
		TotalShardsEarned = 0,
		Ended = false,
		WaveTransitioning = false,
		WaveSpawnSucceeded = false,
	}
	activeTrials[player] = session
	spawnTrialWave(reg, session)
	if not session.WaveSpawnSucceeded then
		activeTrials[player] = nil
		return makeResponse(false, "All existing enemies have been removed and will be rebuilt later.")
	end

	ensureSafetyPad("TrialArenaSafetyPad", GameConfig.DungeonArenas.Trial)
	reg.CombatService.SetPlayerMode(player, "Trial", arenaId)
	reg.SkillAndReviveService.InstantReviveAllUnits(player)
	teleportPlayerTo(player, GameConfig.DungeonArenas.Trial)

	local aliveCount = countAliveEnemies(reg, arenaId, GameConfig.DungeonArenas.Trial)
	fireDungeonSync(player, getTrialSyncPayload(reg, session, "InProgress", aliveCount))

	return makeResponse(true, "Trial started.", {
		ArenaId = arenaId,
		Wave = 1,
		TimeLeft = duration,
	})
end

local function handleLeaveDungeon(player: Player): DungeonActionResponse
	local trialSession = activeTrials[player]
	if trialSession then
		endTrialSession(trialSession, "Left", true)
		return makeResponse(true, "Left Trial and returned to Lobby.")
	end

	if playerToRaidRoom[player] then
		removeMemberFromRaidRoom(player, true)
		return makeResponse(true, "Left Raid room.")
	end

	local reg = getServices()
	if reg.CombatService.GetPlayerMode(player) ~= "OpenWorld" then
		reg.CombatService.SetPlayerMode(player, "OpenWorld", nil)
		reg.SkillAndReviveService.InstantReviveAllUnits(player)
		teleportPlayerTo(player, GameConfig.Worlds.Lobby.SpawnPosition)
		fireDungeonSync(player, {
			Mode = "OpenWorld" :: Types.ActiveMode,
			Status = "Left",
			TimeLeft = 0,
		})
		return makeResponse(true, "Returned to Lobby.")
	end

	return makeResponse(false, "You are not in a Trial or Raid.")
end

local function handleBuyTrialShop(player: Player, payload: DungeonActionPayload): DungeonActionResponse
	if not Remotes.Validators.IsNonEmptyString(payload.ShopItemId, 64) then
		return makeResponse(false, "Invalid ShopItemId.")
	end
	local shopItemId = payload.ShopItemId :: string
	local itemConfig = trialShopMap[shopItemId]
	if not itemConfig then
		return makeResponse(false, "Unknown Trial Shop item.")
	end

	local amount = 1
	if payload.Amount ~= nil then
		if not Remotes.Validators.IsPositiveInt(payload.Amount, 100) then
			return makeResponse(false, "Amount must be a positive integer (max 100).")
		end
		amount = payload.Amount :: number
	end

	local totalCost = itemConfig.CostTrialShards * amount
	local totalGrant = itemConfig.Amount * amount

	local reg = getServices()
	local failureReason = "Failed to complete purchase."
	local purchased = reg.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		local shards = profile.Currencies.TrialShards
		if type(shards) ~= "number" or shards ~= shards or shards < totalCost then
			failureReason = "Not enough Trial Shards."
			return false
		end

		if itemConfig.Type == "Currency" then
			if itemConfig.Key == "RaidTickets" then
				profile.Currencies.TrialShards -= totalCost
				profile.Currencies.RaidTickets += totalGrant
				return true
			elseif itemConfig.Key == "ExpEssence" then
				profile.Currencies.TrialShards -= totalCost
				profile.Currencies.ExpEssence += totalGrant
				return true
			end
			failureReason = "Unsupported shop currency key."
			return false
		elseif itemConfig.Type == "Material" then
			profile.Currencies.TrialShards -= totalCost
			local current = profile.Materials[itemConfig.Key] or 0
			profile.Materials[itemConfig.Key] = current + totalGrant
			return true
		end

		failureReason = "Unsupported shop item type."
		return false
	end, nil)

	if not purchased then
		return makeResponse(false, failureReason)
	end

	return makeResponse(true, string.format("Purchased %dx %s.", amount, itemConfig.Name), {
		ShopItemId = shopItemId,
		Amount = amount,
		GrantedKey = itemConfig.Key,
		GrantedAmount = totalGrant,
		CostTrialShards = totalCost,
	})
end

local function handleCreateRaidRoom(player: Player, payload: DungeonActionPayload): DungeonActionResponse
	if not Remotes.Validators.IsNonEmptyString(payload.WorldId, 40) then
		return makeResponse(false, "Invalid WorldId.")
	end
	local worldId = payload.WorldId :: Types.WorldId
	if not raidWorldBosses[worldId] then
		return makeResponse(false, "This World does not have a Raid boss.")
	end

	if activeTrials[player] then
		return makeResponse(false, "Cannot create a Raid room while in Trial.")
	end
	if playerToRaidRoom[player] then
		return makeResponse(false, "You are already in a Raid room.")
	end

	local reg = getServices()
	if reg.CombatService.GetPlayerMode(player) ~= "OpenWorld" then
		return makeResponse(false, "You must be in OpenWorld to create a Raid room.")
	end

	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile then
		return makeResponse(false, "Profile data is not loaded yet.")
	end
	if not profile.UnlockedWorlds[worldId] then
		return makeResponse(false, "You must unlock this World before creating its Raid room.")
	end

	nextRoomNonce += 1
	local roomId = string.format("RAID_%d_%d", player.UserId, nextRoomNonce)
	local room: RaidRoom = {
		RoomId = roomId,
		WorldId = worldId,
		Host = player,
		Members = { player },
		State = "Lobby",
		Starting = false,
		ArenaId = "Raid_" .. roomId,
		Difficulty = nil,
		BossUID = "",
		StartClock = 0,
		EndClock = 0,
	}

	raidRooms[roomId] = room
	playerToRaidRoom[player] = roomId
	syncRaidLobbyRoom(room)

	return makeResponse(true, "Raid room created.", serializeRaidRoom(room))
end

local function handleJoinRaidRoom(player: Player, payload: DungeonActionPayload): DungeonActionResponse
	if not Remotes.Validators.IsNonEmptyString(payload.RoomId, 64) then
		return makeResponse(false, "Invalid RoomId.")
	end
	local roomId = payload.RoomId :: string

	if activeTrials[player] then
		return makeResponse(false, "Cannot join a Raid room while in Trial.")
	end
	if playerToRaidRoom[player] then
		return makeResponse(false, "You are already in a Raid room.")
	end

	local reg = getServices()
	if reg.CombatService.GetPlayerMode(player) ~= "OpenWorld" then
		return makeResponse(false, "You must be in OpenWorld to join a Raid room.")
	end
	if not reg.ProfileManager.GetProfileData(player) then
		return makeResponse(false, "Profile data is not loaded yet.")
	end

	local room = raidRooms[roomId]
	if not room or room.State ~= "Lobby" or room.Starting then
		return makeResponse(false, "Raid room not found or already started.")
	end
	if #room.Members >= GameConfig.ServerLimits.MaxPlayers then
		return makeResponse(false, "Raid room is full.")
	end

	table.insert(room.Members, player)
	playerToRaidRoom[player] = roomId
	syncRaidLobbyRoom(room)

	return makeResponse(true, "Joined Raid room.", serializeRaidRoom(room))
end

local function handleStartRaidRoom(player: Player, payload: DungeonActionPayload): DungeonActionResponse
	local requestedRoomId = if Remotes.Validators.IsNonEmptyString(payload.RoomId, 64)
		then payload.RoomId :: string
		else playerToRaidRoom[player]

	if not requestedRoomId then
		return makeResponse(false, "No Raid room specified.")
	end
	if playerToRaidRoom[player] ~= requestedRoomId then
		return makeResponse(false, "You are not in this Raid room.")
	end

	local room = raidRooms[requestedRoomId]
	if not room then
		return makeResponse(false, "Raid room not found.")
	end
	if room.Host ~= player then
		return makeResponse(false, "Only the room host can start the Raid.")
	end
	if room.State ~= "Lobby" or room.Starting then
		return makeResponse(false, "Raid room is already starting or in progress.")
	end

	local bossCfg = raidWorldBosses[room.WorldId]
	if not bossCfg then
		return makeResponse(false, "Invalid Raid world configuration.")
	end

	room.Starting = true
	local reg = getServices()
	local probeUID = reg.EnemyAIService.SpawnCustomEnemy("__raid_probe__", bossCfg.BossId, GameConfig.DungeonArenas.Raid, 1, 1)
	if probeUID == "" then
		room.Starting = false
		return makeResponse(false, "All existing enemies have been removed and will be rebuilt later.")
	end
	reg.EnemyAIService.ClearArenaEnemies("__raid_probe__")

	local ticketCost = GameConfig.Dungeon.Raid.TicketCost

	if not player:IsDescendantOf(Players) or reg.CombatService.GetPlayerMode(player) ~= "OpenWorld" then
		room.Starting = false
		return makeResponse(false, "Host must be in OpenWorld to start the Raid.")
	end
	if not reg.ProfileManager.TrySpendCurrency(player, "RaidTickets", ticketCost) then
		room.Starting = false
		return makeResponse(false, "Host requires 1 Raid Ticket to start.")
	end

	local validMembers: { Player } = { player }
	local removedMembers: { Player } = {}
	local totalMembers = #room.Members
	local maxAllowed = GameConfig.ServerLimits.MaxPlayers

	for i = 1, totalMembers do
		local member = room.Members[i]
		if member ~= player then
			local canJoin = #validMembers < maxAllowed
				and member:IsDescendantOf(Players)
				and activeTrials[member] == nil
				and reg.CombatService.GetPlayerMode(member) == "OpenWorld"
				and reg.ProfileManager.TrySpendCurrency(member, "RaidTickets", ticketCost)

			if canJoin then
				table.insert(validMembers, member)
			else
				table.insert(removedMembers, member)
			end
		end
	end

	for _, removed in ipairs(removedMembers) do
		if playerToRaidRoom[removed] == room.RoomId then
			playerToRaidRoom[removed] = nil
		end
		if removed:IsDescendantOf(Players) then
			fireDungeonSync(removed, {
				Mode = "OpenWorld" :: Types.ActiveMode,
				Status = "Removed",
				RoomId = room.RoomId,
				WorldId = room.WorldId,
				TimeLeft = 0,
				Reason = "Insufficient Raid Tickets or unavailable when Raid started.",
			})
		end
	end

	room.Members = validMembers

	local diffKey = if rng:NextInteger(1, 2) == 1 then "Normal" else "Nightmare"
	local diffCfg = raidDifficulties[diffKey] or raidDifficulties.Normal
	local now = os.clock()
	local duration = GameConfig.Dungeon.Raid.DurationSeconds

	room.State = "InProgress"
	room.Starting = false
	room.Difficulty = diffKey
	room.StartClock = now
	room.EndClock = now + duration

	local arenaCenter = GameConfig.DungeonArenas.Raid
	ensureSafetyPad("RaidArenaSafetyPad", arenaCenter)

	local memberCount = #room.Members
	for i, member in ipairs(room.Members) do
		reg.CombatService.SetPlayerMode(member, "Raid", room.ArenaId)
		reg.SkillAndReviveService.InstantReviveAllUnits(member)
		local angle = ((i - 1) / math.max(1, memberCount)) * math.pi * 2
		local spawnOffset = if memberCount > 1
			then Vector3.new(math.cos(angle) * 6, 0, math.sin(angle) * 6)
			else Vector3.zero
		teleportPlayerTo(member, arenaCenter + spawnOffset)
	end

	local bossUID = reg.EnemyAIService.SpawnCustomEnemy(
		room.ArenaId,
		bossCfg.BossId,
		arenaCenter + RAID_BOSS_OFFSET,
		diffCfg.HPMult,
		diffCfg.DamageMult
	)
	room.BossUID = bossUID

	local bossRuntime = findRaidBossRuntime(reg, room)
	syncActiveRaidRoom(reg, room, bossRuntime)

	return makeResponse(true, string.format("Raid started (%s).", diffKey), {
		RoomId = room.RoomId,
		WorldId = room.WorldId,
		Difficulty = diffKey,
		BossId = bossCfg.BossId,
		BossName = bossCfg.Name,
		TimeLeft = duration,
		MemberCount = memberCount,
	})
end

local function handleGetRaidRooms(): DungeonActionResponse
	local list: { { [string]: any } } = {}
	for _, room in pairs(raidRooms) do
		if room.State ~= "Ended" then
			table.insert(list, serializeRaidRoom(room))
		end
	end
	table.sort(list, function(a: { [string]: any }, b: { [string]: any }): boolean
		return tostring(a.RoomId) < tostring(b.RoomId)
	end)
	return makeResponse(true, "Raid rooms fetched.", { Rooms = list })
end

local function handleDungeonAction(player: Player, rawPayload: any): DungeonActionResponse
	if not player:IsDescendantOf(Players) then
		return makeResponse(false, "Player is no longer in server.")
	end
	if not Remotes.CheckRateLimit(player, "DungeonAction", 12, 2.0) then
		return makeResponse(false, "Too many requests. Please slow down.")
	end
	if not Remotes.Validators.IsTable(rawPayload) then
		return makeResponse(false, "Invalid request payload.")
	end

	local payload = rawPayload :: DungeonActionPayload
	if not Remotes.Validators.IsNonEmptyString(payload.Action, 40) then
		return makeResponse(false, "Missing or invalid Action.")
	end

	if payload.Action == "GetRaidRooms" then
		return handleGetRaidRooms()
	end

	if playerActionBusy[player] then
		return makeResponse(false, "Action already in progress.")
	end
	playerActionBusy[player] = true

	local ok, result = pcall(function(): DungeonActionResponse
		if payload.Action == "StartTrial" then
			return handleStartTrial(player)
		elseif payload.Action == "LeaveDungeon" then
			return handleLeaveDungeon(player)
		elseif payload.Action == "BuyTrialShop" then
			return handleBuyTrialShop(player, payload)
		elseif payload.Action == "CreateRaidRoom" then
			return handleCreateRaidRoom(player, payload)
		elseif payload.Action == "JoinRaidRoom" then
			return handleJoinRaidRoom(player, payload)
		elseif payload.Action == "StartRaidRoom" then
			return handleStartRaidRoom(player, payload)
		end
		return makeResponse(false, "Unknown DungeonAction: " .. tostring(payload.Action))
	end)

	playerActionBusy[player] = nil

	if not ok then
		warn("[DungeonModeService] DungeonAction failed:", result)
		return makeResponse(false, "Internal dungeon action error.")
	end
	return result
end

local function stepTrials(reg: Types.ServiceRegistry, now: number, shouldSync: boolean)
	local sessions = {}
	for _, session in pairs(activeTrials) do
		table.insert(sessions, session)
	end

	for _, session in ipairs(sessions) do
		if not session.Ended then
			local player = session.Player
			if not player:IsDescendantOf(Players) then
				endTrialSession(session, "Left", false)
			elseif now >= session.EndClock then
				endTrialSession(session, "Timeout", true)
			else
				local aliveCount = countAliveEnemies(reg, session.ArenaId, GameConfig.DungeonArenas.Trial)
				if aliveCount == 0 and session.WaveSpawnSucceeded and not session.WaveTransitioning then
					session.WaveTransitioning = true
					local clearedWave = session.Wave
					local shardsReward = GameConfig.Dungeon.Trial.ShardsPerWaveBase + (clearedWave - 1)
					reg.ProfileManager.AddCurrency(player, "TrialShards", shardsReward)
					session.TotalShardsEarned += shardsReward
					reg.AchievementService.IncrementProgress(player, "Trial", clearedWave, true)

					session.Wave += 1
					spawnTrialWave(reg, session)
					session.WaveTransitioning = false

					local newAliveCount = countAliveEnemies(reg, session.ArenaId, GameConfig.DungeonArenas.Trial)
					fireDungeonSync(player, getTrialSyncPayload(reg, session, "InProgress", newAliveCount))
				elseif shouldSync then
					fireDungeonSync(player, getTrialSyncPayload(reg, session, "InProgress", aliveCount))
				end
			end
		end
	end
end

local function stepRaids(reg: Types.ServiceRegistry, now: number, shouldSync: boolean)
	local activeRooms = {}
	for _, room in pairs(raidRooms) do
		if room.State == "InProgress" then
			table.insert(activeRooms, room)
		end
	end

	for _, room in ipairs(activeRooms) do
		if room.State == "InProgress" then
			if #room.Members == 0 then
				finishRaidRoom(room, "Abandoned")
			elseif now >= room.EndClock then
				finishRaidRoom(room, "Timeout")
			else
				local bossRuntime = findRaidBossRuntime(reg, room)
				if not bossRuntime and room.BossUID ~= "" then
					finishRaidRoom(room, "Victory")
				elseif shouldSync then
					syncActiveRaidRoom(reg, room, bossRuntime)
				end
			end
		end
	end
end

local function onHeartbeat(dt: number)
	local reg = services
	if not reg then
		return
	end

	logicAccumulator += dt
	syncAccumulator += dt

	if logicAccumulator < LOGIC_TICK_SECONDS and syncAccumulator < SYNC_INTERVAL_SECONDS then
		return
	end

	local shouldRunLogic = logicAccumulator >= LOGIC_TICK_SECONDS
	local shouldSync = syncAccumulator >= SYNC_INTERVAL_SECONDS

	if shouldRunLogic then
		logicAccumulator = 0
	end
	if shouldSync then
		syncAccumulator = 0
	end

	local now = os.clock()
	stepTrials(reg, now, shouldSync)
	stepRaids(reg, now, shouldSync)
end

local function bindPlayerEvents(player: Player)
	if characterAddedConnections[player] then
		characterAddedConnections[player]:Disconnect()
	end
	characterAddedConnections[player] = player.CharacterAdded:Connect(function(character: Model)
		task.defer(function()
			if not player:IsDescendantOf(Players) or not character.Parent then
				return
			end
			local trialSession = activeTrials[player]
			if trialSession and not trialSession.Ended then
				teleportPlayerTo(player, GameConfig.DungeonArenas.Trial)
				return
			end
			local roomId = playerToRaidRoom[player]
			if roomId then
				local room = raidRooms[roomId]
				if room and room.State == "InProgress" then
					teleportPlayerTo(player, GameConfig.DungeonArenas.Raid)
				end
			end
		end)
	end)
end

local function onPlayerRemoving(player: Player)
	local charConn = characterAddedConnections[player]
	if charConn then
		charConn:Disconnect()
		characterAddedConnections[player] = nil
	end

	playerActionBusy[player] = nil
	teleportNonces[player] = nil

	local trialSession = activeTrials[player]
	if trialSession then
		endTrialSession(trialSession, "Left", false)
	end

	if playerToRaidRoom[player] then
		removeMemberFromRaidRoom(player, false)
	end
end

--- Initializes DungeonModeService with the shared ServiceRegistry.
function DungeonModeService.Init(registry: Types.ServiceRegistry)
	services = registry
end

--- Connects DungeonAction RemoteFunction, player lifecycle listeners, and the arena simulation loop.
function DungeonModeService.Start()
	getServices()

	dungeonStateEvent = Remotes.GetEvent(Remotes.EventNames.DungeonStateSync)
	local dungeonActionFn = Remotes.GetFunction(Remotes.FunctionNames.DungeonAction)
	dungeonActionFn.OnServerInvoke = function(player: Player, ...: any): ...any
		local rawPayload: any = ...
		return handleDungeonAction(player, rawPayload)
	end

	for _, existingPlayer in ipairs(Players:GetPlayers()) do
		bindPlayerEvents(existingPlayer)
	end

	if not playerAddedConnection then
		playerAddedConnection = Players.PlayerAdded:Connect(bindPlayerEvents)
	end
	if not playerRemovingConnection then
		playerRemovingConnection = Players.PlayerRemoving:Connect(onPlayerRemoving)
	end
	if not heartbeatConnection then
		heartbeatConnection = RunService.Heartbeat:Connect(onHeartbeat)
	end
end

return DungeonModeService
