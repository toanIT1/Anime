--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local MineMoonEvent = require(script.Parent.MineMoonEvent)

local MineService = {}

local registry: Types.ServiceRegistry? = nil
local started = false
local mineSyncEvent: RemoteEvent? = nil
local playerViewingMineZone: { [Player]: number } = {}
local lastPortalTouchAt: { [Player]: number } = {}
local boundPortalTriggers: { [Instance]: boolean } = {}

local TICK_SECONDS = 5

local function getTotalStoredInZone(zoneState: Types.MineZoneSaveState): number
	local total = 0
	for _, amt in pairs(zoneState.StoredOres) do
		total += math.max(0, amt)
	end
	return total
end

local function accrueZoneProduction(profile: Types.PlayerProfileData, zoneIndex: number, nowUnix: number): boolean
	local zoneCfg = GameConfig.Mining.Zones[zoneIndex]
	local zoneState = profile.MineZones[zoneIndex]
	if not zoneCfg or not zoneState or not zoneState.Unlocked then
		return false
	end

	local lastTick = zoneState.LastTickUnix or nowUnix
	local elapsed = math.clamp(nowUnix - lastTick, 0, 86400)
	if elapsed < 1 then
		return false
	end

	-- Keep fractional remainder via step granularity
	if #zoneState.AssignedUnitGUIDs == 0 then
		zoneState.LastTickUnix = nowUnix
		return false
	end

	local luckyBonus = if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_LuckyMiner == true then 1.5 else 1.0
	local speedMult = GameConfig.Mining.GetSpeedMultiplier(zoneState.SpeedLevel) * luckyBonus
	local totalUnitMult = 0
	local validGUIDs: { string } = {}
	for _, guid in ipairs(zoneState.AssignedUnitGUIDs) do
		local unit = profile.Units[guid]
		if unit then
			table.insert(validGUIDs, guid)
			local def = GameConfig.Units[unit.UnitId]
			local rMult = if def then (GameConfig.Mining.RaritySpeedMultiplier[def.Rarity] or 1.0) else 1.0
			totalUnitMult += rMult
		end
	end
	zoneState.AssignedUnitGUIDs = validGUIDs

	if totalUnitMult <= 0 then
		zoneState.LastTickUnix = nowUnix
		return true
	end

	local cap = GameConfig.Mining.GetZoneStorageCap(zoneIndex, zoneState.StorageLevel)
	local currentTotal = getTotalStoredInZone(zoneState)
	local remainingCap = math.max(0, cap - currentTotal)
	if remainingCap <= 0 then
		zoneState.LastTickUnix = nowUnix
		return false
	end

	local minutes = elapsed / 60
	local changed = false
	for _, oreEntry in ipairs(zoneCfg.Ores) do
		if remainingCap <= 0 then
			break
		end
		local produced = math.floor(oreEntry.BasePerMinPerUnit * totalUnitMult * speedMult * minutes)
		if produced > 0 then
			local add = math.min(produced, remainingCap)
			zoneState.StoredOres[oreEntry.OreId] = (zoneState.StoredOres[oreEntry.OreId] or 0) + add
			remainingCap -= add
			changed = true
		end
	end

	if changed then
		zoneState.LastTickUnix = nowUnix
	end
	return changed
end

local function accrueAllZonesForPlayer(player: Player): boolean
	local reg = registry
	if not reg then
		return false
	end
	local nowUnix = os.time()
	return reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local anyChanged = false
		for z = 1, 3 do
			if accrueZoneProduction(data, z, nowUnix) then
				anyChanged = true
			end
		end
		return anyChanged
	end, "Mine")
end

local function buildMineSyncPayload(profile: Types.PlayerProfileData, viewingZone: number?): { [string]: any }
	local zonesOut: { [number]: any } = {}
	for z = 1, 3 do
		local st = profile.MineZones[z]
		if st then
			local workers: { { GUID: string, UnitId: string } } = {}
			for _, guid in ipairs(st.AssignedUnitGUIDs) do
				local u = profile.Units[guid]
				if u then
					table.insert(workers, { GUID = guid, UnitId = u.UnitId })
				end
			end
			zonesOut[z] = {
				ZoneIndex = z,
				Unlocked = st.Unlocked,
				Workers = workers,
				StoredOres = st.StoredOres,
				StorageCap = GameConfig.Mining.GetZoneStorageCap(z, st.StorageLevel),
				SlotCap = GameConfig.Mining.GetZoneSlotCap(st.SlotLevel),
				StorageLevel = st.StorageLevel,
				SpeedLevel = st.SpeedLevel,
				SlotLevel = st.SlotLevel,
			}
		end
	end
	return {
		Zones = zonesOut,
		ViewingZone = viewingZone,
	}
end

local function pushMineSync(player: Player)
	local reg = registry
	if not reg or not mineSyncEvent or player.Parent ~= Players then
		return
	end
	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile then
		return
	end
	mineSyncEvent:FireClient(player, buildMineSyncPayload(profile, playerViewingMineZone[player]))
end

local MINE_DECK_SPAWN = Vector3.new(-350, 10.5, 11920)
local MINE_TREE_LOOK_TARGET = Vector3.new(-390, 10.5, 11790)

local function teleportPlayerTo(player: Player, pos: Vector3, lookAtPos: Vector3?)
	local targetPos = pos
	local includeList: { Instance } = { game.Workspace.Terrain }
	local spawnPlaza = game.Workspace:FindFirstChild("SpawnPlaza")
	if spawnPlaza then
		table.insert(includeList, spawnPlaza)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = includeList
	local hit = game.Workspace:Raycast(Vector3.new(pos.X, pos.Y + 30, pos.Z), Vector3.new(0, -140, 0), params)
	if hit then
		targetPos = Vector3.new(pos.X, hit.Position.Y + 4.5, pos.Z)
	end
	local targetCF = if lookAtPos
		then CFrame.lookAt(targetPos, Vector3.new(lookAtPos.X, targetPos.Y, lookAtPos.Z))
		else CFrame.new(targetPos)
	local char = player.Character
	if char and char.PrimaryPart then
		char:PivotTo(targetCF)
	elseif char then
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			hrp.CFrame = targetCF
		end
	end
end

local function isUnitInActiveSquad(profile: Types.PlayerProfileData, unitGUID: string): boolean
	for _, guid in ipairs(profile.ActiveSquad) do
		if guid == unitGUID then
			return true
		end
	end
	return false
end

local function handleUnlockZone(player: Player, zoneIndex: number): { Success: boolean, Message: string }
	local reg = registry :: Types.ServiceRegistry
	local zoneCfg = GameConfig.Mining.Zones[zoneIndex]
	if not zoneCfg then
		return { Success = false, Message = "Invalid Mine Zone." }
	end

	local failMessage = "Failed to unlock Mine Zone."
	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local st = data.MineZones[zoneIndex]
		if not st then
			failMessage = "Mine Zone data missing."
			return false
		end
		if st.Unlocked then
			failMessage = "Mine Zone already unlocked."
			return false
		end
		local reqFloor = zoneCfg.UnlockFloor - 1
		if zoneCfg.UnlockFloor > 1 and (data.HighestTowerFloor or 0) < reqFloor then
			failMessage = string.format("Clear Tower Floor %d first!", reqFloor)
			return false
		end
		if (data.Currencies.TowerCoin or 0) < zoneCfg.UnlockTowerCoin then
			failMessage = string.format("Requires %d TowerCoin.", zoneCfg.UnlockTowerCoin)
			return false
		end

		data.Currencies.TowerCoin -= zoneCfg.UnlockTowerCoin
		st.Unlocked = true
		st.LastTickUnix = os.time()
		return true
	end, "Mine")

	if not ok then
		return { Success = false, Message = failMessage }
	end
	pushMineSync(player)
	return { Success = true, Message = string.format("Unlocked %s!", zoneCfg.Name) }
end

local function handleAssignMinerUnit(player: Player, zoneIndex: number, unitGUID: string): { Success: boolean, Message: string }
	local reg = registry :: Types.ServiceRegistry
	if not GameConfig.Mining.Zones[zoneIndex] then
		return { Success = false, Message = "Invalid Mine Zone." }
	end

	accrueAllZonesForPlayer(player)
	local failMessage = "Failed to assign unit."
	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local st = data.MineZones[zoneIndex]
		if not st or not st.Unlocked then
			failMessage = "Unlock this Mine Zone first."
			return false
		end
		local unit = data.Units[unitGUID]
		if not unit then
			failMessage = "Unit not found."
			return false
		end
		if isUnitInActiveSquad(data, unitGUID) then
			failMessage = "Cannot assign an Active Squad unit to the Mine."
			return false
		end
		if reg.InventoryService.IsUnitAssignedToMine(data, unitGUID) then
			failMessage = "This unit is already mining in a Mine Zone."
			return false
		end

		local slotCap = GameConfig.Mining.GetZoneSlotCap(st.SlotLevel)
		if #st.AssignedUnitGUIDs >= slotCap then
			failMessage = string.format("Mine Zone worker slots full (%d/%d).", #st.AssignedUnitGUIDs, slotCap)
			return false
		end

		table.insert(st.AssignedUnitGUIDs, unitGUID)
		st.LastTickUnix = os.time()
		return true
	end, "Mine")

	if not ok then
		return { Success = false, Message = failMessage }
	end
	pushMineSync(player)
	return { Success = true, Message = "Assigned unit to Mine!" }
end

local function handleRemoveMinerUnit(player: Player, zoneIndex: number, unitGUID: string): { Success: boolean, Message: string }
	local reg = registry :: Types.ServiceRegistry
	accrueAllZonesForPlayer(player)
	local failMessage = "Unit not assigned here."
	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local st = data.MineZones[zoneIndex]
		if not st then
			return false
		end
		for idx, g in ipairs(st.AssignedUnitGUIDs) do
			if g == unitGUID then
				table.remove(st.AssignedUnitGUIDs, idx)
				st.LastTickUnix = os.time()
				return true
			end
		end
		return false
	end, "Mine")

	if not ok then
		return { Success = false, Message = failMessage }
	end
	pushMineSync(player)
	return { Success = true, Message = "Removed unit from Mine." }
end

local function handleCollectMineOres(player: Player, zoneIndex: number?): { Success: boolean, Message: string, Collected: { [string]: number }? }
	local reg = registry :: Types.ServiceRegistry
	accrueAllZonesForPlayer(player)

	local collected: { [string]: number } = {}
	local totalCollected = 0
	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local startZ = if zoneIndex then zoneIndex else 1
		local endZ = if zoneIndex then zoneIndex else 3
		for z = startZ, endZ do
			local st = data.MineZones[z]
			if st and st.Unlocked then
				for oreId, amt in pairs(st.StoredOres) do
					local qty = math.floor(math.max(0, amt))
					if qty > 0 then
						data.Materials[oreId] = (data.Materials[oreId] or 0) + qty
						collected[oreId] = (collected[oreId] or 0) + qty
						totalCollected += qty
						st.StoredOres[oreId] = 0
					end
				end
			end
		end
		return totalCollected > 0
	end, "Mine")

	if not ok or totalCollected <= 0 then
		return { Success = false, Message = "No ores ready to collect yet." }
	end
	pushMineSync(player)
	return {
		Success = true,
		Message = string.format("Collected %d Ore(s)!", totalCollected),
		Collected = collected,
	}
end

local function handleUpgradeMineStat(player: Player, zoneIndex: number, statType: string): { Success: boolean, Message: string }
	local reg = registry :: Types.ServiceRegistry
	if not GameConfig.Mining.Zones[zoneIndex] then
		return { Success = false, Message = "Invalid Mine Zone." }
	end
	if statType ~= "StorageLevel" and statType ~= "SpeedLevel" and statType ~= "SlotLevel" then
		return { Success = false, Message = "Invalid upgrade stat." }
	end

	accrueAllZonesForPlayer(player)
	local failMessage = "Upgrade failed."
	local newLevel = 1

	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local st = data.MineZones[zoneIndex]
		if not st or not st.Unlocked then
			failMessage = "Unlock this Mine Zone first."
			return false
		end

		local maxLvl = if statType == "StorageLevel"
			then GameConfig.Mining.MaxStorageLevel
			elseif statType == "SpeedLevel" then GameConfig.Mining.MaxSpeedLevel
			else GameConfig.Mining.MaxSlotLevel

		local curLvl = if statType == "StorageLevel"
			then st.StorageLevel
			elseif statType == "SpeedLevel" then st.SpeedLevel
			else st.SlotLevel

		if curLvl >= maxLvl then
			failMessage = "Already at max upgrade level."
			return false
		end

		local cost = GameConfig.Mining.GetUpgradeCost(zoneIndex, statType, curLvl)
		if (data.Currencies.TowerCoin or 0) < cost then
			failMessage = string.format("Requires %d TowerCoin.", cost)
			return false
		end

		data.Currencies.TowerCoin -= cost
		newLevel = curLvl + 1
		if statType == "StorageLevel" then
			st.StorageLevel = newLevel
		elseif statType == "SpeedLevel" then
			st.SpeedLevel = newLevel
		else
			st.SlotLevel = newLevel
		end
		return true
	end, "Mine")

	if not ok then
		return { Success = false, Message = failMessage }
	end
	pushMineSync(player)
	return { Success = true, Message = string.format("Upgraded %s to Lv.%d!", statType, newLevel) }
end

local function handleEnterMineView(player: Player, zoneIndex: number): { Success: boolean, Message: string }
	local reg = registry :: Types.ServiceRegistry
	local zoneCfg = GameConfig.Mining.Zones[zoneIndex]
	if not zoneCfg then
		return { Success = false, Message = "Invalid Mine Zone." }
	end
	if reg.CombatService.GetPlayerMode(player) == "Tower" then
		return { Success = false, Message = "Exit the Tower before entering the Mine." }
	end
	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile or not profile.MineZones[zoneIndex] or not profile.MineZones[zoneIndex].Unlocked then
		return { Success = false, Message = "Unlock this Mine Zone first." }
	end

	accrueAllZonesForPlayer(player)
	playerViewingMineZone[player] = zoneIndex
	reg.CombatService.SetPlayerMode(player, "MineView", "MineZone" .. tostring(zoneIndex))
	teleportPlayerTo(player, MINE_DECK_SPAWN, MINE_TREE_LOOK_TARGET)
	pushMineSync(player)
	MineMoonEvent.NotifyPlayerEnteredMars(player)
	return { Success = true, Message = string.format("Entered %s (3D Mine View).", zoneCfg.Name) }
end

local function handleLeaveMineView(player: Player): { Success: boolean, Message: string }
	local reg = registry :: Types.ServiceRegistry
	playerViewingMineZone[player] = nil
	reg.CombatService.SetPlayerMode(player, "Lobby", "Lobby")
	teleportPlayerTo(player, GameConfig.Lobby.SpawnPosition, Vector3.new(360, 145, 0))
	pushMineSync(player)
	return { Success = true, Message = "Returned to Lobby." }
end

local function handleMineAction(player: Player, rawPayload: any): { [string]: any }
	if not Remotes.CheckRateLimit(player, "MineAction", 12, 1.0) then
		return { Success = false, Message = "Too many requests." }
	end
	if not Remotes.Validators.IsTable(rawPayload) then
		return { Success = false, Message = "Invalid payload." }
	end
	local action = rawPayload.Action
	if not Remotes.Validators.IsNonEmptyString(action, 32) then
		return { Success = false, Message = "Invalid MineAction." }
	end

	if action == "UnlockZone" then
		if not Remotes.Validators.IsPositiveInt(rawPayload.ZoneIndex, 3) then
			return { Success = false, Message = "Invalid ZoneIndex." }
		end
		return handleUnlockZone(player, rawPayload.ZoneIndex)
	elseif action == "AssignMinerUnit" then
		if not Remotes.Validators.IsPositiveInt(rawPayload.ZoneIndex, 3) or not Remotes.Validators.IsNonEmptyString(rawPayload.UnitGUID, 64) then
			return { Success = false, Message = "Invalid arguments." }
		end
		return handleAssignMinerUnit(player, rawPayload.ZoneIndex, rawPayload.UnitGUID)
	elseif action == "RemoveMinerUnit" then
		if not Remotes.Validators.IsPositiveInt(rawPayload.ZoneIndex, 3) or not Remotes.Validators.IsNonEmptyString(rawPayload.UnitGUID, 64) then
			return { Success = false, Message = "Invalid arguments." }
		end
		return handleRemoveMinerUnit(player, rawPayload.ZoneIndex, rawPayload.UnitGUID)
	elseif action == "CollectMineOres" then
		local z: number? = if Remotes.Validators.IsPositiveInt(rawPayload.ZoneIndex, 3) then rawPayload.ZoneIndex else nil
		return handleCollectMineOres(player, z)
	elseif action == "UpgradeMineStat" then
		if not Remotes.Validators.IsPositiveInt(rawPayload.ZoneIndex, 3) or not Remotes.Validators.IsNonEmptyString(rawPayload.StatType, 32) then
			return { Success = false, Message = "Invalid arguments." }
		end
		return handleUpgradeMineStat(player, rawPayload.ZoneIndex, rawPayload.StatType)
	elseif action == "EnterMineView" then
		if not Remotes.Validators.IsPositiveInt(rawPayload.ZoneIndex, 3) then
			return { Success = false, Message = "Invalid ZoneIndex." }
		end
		return handleEnterMineView(player, rawPayload.ZoneIndex)
	elseif action == "LeaveMineView" then
		return handleLeaveMineView(player)
	elseif action == "GetMineState" then
		accrueAllZonesForPlayer(player)
		pushMineSync(player)
		return { Success = true, Message = "Synced" }
	end

	return { Success = false, Message = "Unknown MineAction." }
end

-- The sink waterfall lives in the map; its emitters only run while at least
-- one player stands in the mine, no matter where that player is looking.
local sinkFxActive: boolean? = nil
local function refreshSinkWaterfall()
	local active = false
	for _, player in ipairs(Players:GetPlayers()) do
		if MineMoonEvent.IsPlayerOnMars(player) then
			active = true
			break
		end
	end
	local map = game.Workspace:FindFirstChild("Mine_Map_5x")
	if map then map:SetAttribute("MineActive", active) end
	local fxFolder = if map then map:FindFirstChild("FX") else nil
	local fx = if fxFolder then fxFolder:FindFirstChild("SinkWaterfall") else nil
	if not fx or active == sinkFxActive then
		return
	end
	sinkFxActive = active
	for _, d in ipairs(fx:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			d.Enabled = active
			if not active then
				d:Clear()
			end
		end
	end
	local structs = if map then map:FindFirstChild("Structures") else nil
	local tz = if structs then structs:FindFirstChild("TeleportZone") else nil
	local tree = if tz then tz:FindFirstChild("AncientUmbrellaTree") else nil
	local emitter = if tree then tree:FindFirstChild("CanopyLeafEmitter") else nil
	if emitter then
		for _, d in ipairs(emitter:GetDescendants()) do
			if d:IsA("ParticleEmitter") then
				d.Enabled = active
				if not active then
					d:Clear()
				end
			end
		end
	end
end

function MineService.IsPlayerOnMars(player: Player): boolean
	return MineMoonEvent.IsPlayerOnMars(player)
end

function MineService.IsSpawnZoneLocked(): boolean
	return MineMoonEvent.IsSpawnZoneLocked()
end

function MineService.GetNearestActiveMeteorite(pos: Vector3, maxSurfaceDistance: number): any
	return MineMoonEvent.GetNearestActiveMeteorite(pos, maxSurfaceDistance)
end

function MineService.ApplyMeteoriteMiningHit(player: Player, metId: string, damage: number): (boolean, Vector3, boolean)
	return MineMoonEvent.ApplyMeteoriteMiningHit(player, metId, damage)
end

local function tryTeleportFromPortal(player: Player)
	local now = os.clock()
	if (now - (lastPortalTouchAt[player] or 0)) < 1.8 then
		return
	end
	local reg = registry
	if not reg or reg.CombatService.GetPlayerMode(player) ~= "Lobby" then
		return
	end
	lastPortalTouchAt[player] = now
	handleEnterMineView(player, 1)
end

local function bindPortalInstance(portalRoot: Instance)
	for _, desc in ipairs(portalRoot:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and not boundPortalTriggers[desc] then
			boundPortalTriggers[desc] = true
			desc.Triggered:Connect(function(player: Player)
				tryTeleportFromPortal(player)
			end)
		elseif desc:IsA("ClickDetector") and not boundPortalTriggers[desc] then
			boundPortalTriggers[desc] = true
			desc.MouseClick:Connect(function(player: Player)
				tryTeleportFromPortal(player)
			end)
		elseif desc:IsA("BasePart") and desc.Name == "PortalTrigger" and not boundPortalTriggers[desc] then
			boundPortalTriggers[desc] = true
			desc.Touched:Connect(function(hit: BasePart)
				local char = hit.Parent
				if not char then
					return
				end
				local player = Players:GetPlayerFromCharacter(char)
				if player then
					tryTeleportFromPortal(player)
				end
			end)
		end
	end
end

function MineService.Init(services: Types.ServiceRegistry)
	registry = services
	mineSyncEvent = Remotes.GetEvent(Remotes.EventNames.MineStateSync)
	Remotes.GetFunction(Remotes.FunctionNames.MineAction).OnServerInvoke = handleMineAction
	MineMoonEvent.Init(services)
end

function MineService.Start()
	if started then
		return
	end
	started = true
	MineMoonEvent.Start()

	Players.PlayerAdded:Connect(function(player: Player)
		task.delay(1.5, function()
			if player.Parent == Players then
				pushMineSync(player)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		playerViewingMineZone[player] = nil
		lastPortalTouchAt[player] = nil
	end)

	for _, portal in ipairs(CollectionService:GetTagged("LobbyMinePortal")) do
		bindPortalInstance(portal)
	end
	CollectionService:GetInstanceAddedSignal("LobbyMinePortal"):Connect(bindPortalInstance)

	task.spawn(function()
		while started do
			refreshSinkWaterfall()
			task.wait(0.5)
		end
	end)

	task.spawn(function()
		while started do
			task.wait(TICK_SECONDS)
			for _, player in ipairs(Players:GetPlayers()) do
				if player.Parent == Players then
					if accrueAllZonesForPlayer(player) or playerViewingMineZone[player] ~= nil then
						pushMineSync(player)
					end
				end
			end
		end
	end)
end

return MineService
