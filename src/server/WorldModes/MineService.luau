--!strict

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)

local MineService = {}

type OreNodeEntry = {
	ZoneIndex: number,
	RequiredPickaxeLevel: number,
	NodeId: string,
	OreId: string,
	Position: Vector3,
}

local MAX_MINE_DISTANCE = 32
local MAX_PICKAXE_LEVEL = #GameConfig.Mining.Pickaxes

local registry: Types.ServiceRegistry? = nil
local rng = Random.new()

-- Per-player depleted node timers: [UserId][NodeId] = respawnAtClock
local playerDepletedNodes: { [number]: { [string]: number } } = {}
local nodeLookup: { [string]: OreNodeEntry } = {}

for zoneIndex, zoneData in pairs(GameConfig.Mining.Zones) do
	for _, nodeData in ipairs(zoneData.Nodes) do
		nodeLookup[nodeData.NodeId] = {
			ZoneIndex = zoneIndex,
			RequiredPickaxeLevel = zoneData.RequiredPickaxeLevel,
			NodeId = nodeData.NodeId,
			OreId = nodeData.OreId,
			Position = nodeData.Position,
		}
	end
end

local function buildDepletedSnapshot(userId: number, now: number): { [string]: number }
	local snapshot: { [string]: number } = {}
	local userNodes = playerDepletedNodes[userId]
	if not userNodes then
		return snapshot
	end

	for nodeId, respawnAt in pairs(userNodes) do
		if respawnAt > now then
			snapshot[nodeId] = respawnAt
		else
			userNodes[nodeId] = nil
		end
	end

	return snapshot
end

local function syncPlayerMineState(player: Player, now: number)
	if player.Parent == nil then
		return
	end
	local depleted = buildDepletedSnapshot(player.UserId, now)
	Remotes.GetEvent(Remotes.EventNames.MineStateSync):FireClient(player, {
		DepletedNodes = depleted,
	})
end

local function getCharacterRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return character.PrimaryPart
end

local function handleMineOreNode(player: Player, rawNodeId: any): { [string]: any }
	if not Remotes.CheckRateLimit(player, "MineOreNode", 3, 1.0) then
		return { Success = false, Message = "Mining too fast. Please slow down." }
	end

	if not Remotes.Validators.IsNonEmptyString(rawNodeId, 64) then
		return { Success = false, Message = "Invalid ore node ID." }
	end

	if not Workspace:FindFirstChild("MiningZone") then
		return { Success = false, Message = "Mining Zone is not active in this Village Hub." }
	end

	local services = registry
	if not services then
		return { Success = false, Message = "MineService is not initialized." }
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Player profile not loaded." }
	end

	local nodeId = rawNodeId :: string
	local entry = nodeLookup[nodeId]
	if not entry then
		return { Success = false, Message = "Unknown ore node." }
	end

	if profile.UnlockedMineZones[entry.ZoneIndex] ~= true then
		return { Success = false, Message = "Mine zone is locked." }
	end

	local pickaxeLevel = math.clamp(math.floor(profile.PickaxeLevel or 1), 1, MAX_PICKAXE_LEVEL)
	if pickaxeLevel < entry.RequiredPickaxeLevel then
		return {
			Success = false,
			Message = string.format("Requires Pickaxe Level %d.", entry.RequiredPickaxeLevel),
		}
	end

	local rootPart = getCharacterRoot(player)
	if not rootPart then
		return { Success = false, Message = "Character not found." }
	end

	local distance = (rootPart.Position - entry.Position).Magnitude
	if distance > MAX_MINE_DISTANCE then
		return { Success = false, Message = "Too far from ore node." }
	end

	local userId = player.UserId
	local now = os.clock()
	local userNodes = playerDepletedNodes[userId]
	if not userNodes then
		userNodes = {}
		playerDepletedNodes[userId] = userNodes
	end

	local existingRespawnAt = userNodes[nodeId]
	if existingRespawnAt and now < existingRespawnAt then
		return {
			Success = false,
			Message = "Ore node is still respawning.",
			RespawnSeconds = math.max(0, existingRespawnAt - now),
		}
	end

	local oreDef = GameConfig.Mining.Ores[entry.OreId]
	local pickaxeDef = GameConfig.Mining.Pickaxes[pickaxeLevel]
	if not oreDef or not pickaxeDef then
		return { Success = false, Message = "Mining configuration error." }
	end

	local amount = math.max(1, math.floor(oreDef.BaseYield * pickaxeDef.YieldMultiplier + 0.5))
	local goldBonus = oreDef.GoldBonus

	local rareChance = oreDef.RareChance + pickaxeDef.RareBonus
	if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_LuckyMiner == true then
		rareChance *= 2
	end
	rareChance = math.clamp(rareChance, 0, 1)

	local rareOreId: string? = nil
	local rareAmount = 0
	if rng:NextNumber() < rareChance then
		rareOreId = oreDef.RareDropOre
		rareAmount = 1
	end

	services.ProfileManager.AddMaterial(player, entry.OreId, amount)
	if rareOreId and rareAmount > 0 then
		services.ProfileManager.AddMaterial(player, rareOreId, rareAmount)
	end
	if goldBonus > 0 then
		services.ProfileManager.AddCurrency(player, "Gold", goldBonus)
	end

	local respawnSeconds = GameConfig.ServerLimits.OreRespawnSeconds
	local respawnAtClock = now + respawnSeconds
	userNodes[nodeId] = respawnAtClock

	syncPlayerMineState(player, now)

	task.delay(respawnSeconds, function()
		local currentNodes = playerDepletedNodes[userId]
		if not currentNodes then
			return
		end
		if currentNodes[nodeId] == respawnAtClock then
			currentNodes[nodeId] = nil
			syncPlayerMineState(player, os.clock())
		end
	end)

	return {
		Success = true,
		Message = "Mined ore successfully.",
		OreId = entry.OreId,
		Amount = amount,
		RareOreId = rareOreId,
		RareAmount = rareAmount,
		GoldBonus = goldBonus,
		RespawnSeconds = respawnSeconds,
	}
end

local function handleUnlockMineZone(player: Player, rawZoneIndex: any): { [string]: any }
	if not Remotes.CheckRateLimit(player, "UnlockMineZone", 4, 1.0) then
		return { Success = false, Message = "Too many requests." }
	end

	local maxZones = #GameConfig.Mining.Zones
	if not Remotes.Validators.IsPositiveInt(rawZoneIndex, maxZones) then
		return { Success = false, Message = "Invalid mine zone index." }
	end

	local services = registry
	if not services then
		return { Success = false, Message = "MineService is not initialized." }
	end

	local zoneIndex = rawZoneIndex :: number
	local zoneData = GameConfig.Mining.Zones[zoneIndex]
	if not zoneData then
		return { Success = false, Message = "Mine zone does not exist." }
	end

	local failReason = "Failed to unlock mine zone."
	local success = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.UnlockedMineZones[zoneIndex] == true then
			failReason = "Mine zone is already unlocked."
			return false
		end

		if zoneIndex > 1 and data.UnlockedMineZones[zoneIndex - 1] ~= true then
			failReason = string.format("Must unlock Mine Zone %d first.", zoneIndex - 1)
			return false
		end

		local unlockCost = zoneData.UnlockGold
		if data.Currencies.Gold < unlockCost then
			failReason = "Not enough Gold."
			return false
		end

		data.Currencies.Gold -= unlockCost
		data.UnlockedMineZones[zoneIndex] = true
		return true
	end, "Mining")

	if not success then
		return { Success = false, Message = failReason }
	end

	return {
		Success = true,
		Message = string.format("Unlocked %s!", zoneData.Name),
		ZoneIndex = zoneIndex,
	}
end

local function handleUpgradePickaxe(player: Player): { [string]: any }
	if not Remotes.CheckRateLimit(player, "UpgradePickaxe", 4, 1.0) then
		return { Success = false, Message = "Too many requests." }
	end

	local services = registry
	if not services then
		return { Success = false, Message = "MineService is not initialized." }
	end

	local failReason = "Failed to upgrade pickaxe."
	local newLevelResult = 1

	local success = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local currentLevel = math.max(1, math.floor(data.PickaxeLevel or 1))
		if currentLevel >= MAX_PICKAXE_LEVEL then
			failReason = "Pickaxe is already at maximum level."
			return false
		end

		local nextLevel = currentLevel + 1
		local nextPickaxe = GameConfig.Mining.Pickaxes[nextLevel]
		if not nextPickaxe then
			failReason = "Pickaxe tier not found."
			return false
		end

		if data.Currencies.Gold < nextPickaxe.UpgradeGold then
			failReason = "Not enough Gold."
			return false
		end

		data.Currencies.Gold -= nextPickaxe.UpgradeGold
		data.PickaxeLevel = nextLevel
		newLevelResult = nextLevel
		return true
	end, "Mining")

	if not success then
		return { Success = false, Message = failReason, NewLevel = newLevelResult }
	end

	return {
		Success = true,
		Message = string.format("Upgraded Pickaxe to Level %d!", newLevelResult),
		NewLevel = newLevelResult,
	}
end

function MineService.Init(services: Types.ServiceRegistry)
	registry = services

	Remotes.GetFunction(Remotes.FunctionNames.MineOreNode).OnServerInvoke = handleMineOreNode
	Remotes.GetFunction(Remotes.FunctionNames.UnlockMineZone).OnServerInvoke = handleUnlockMineZone
	Remotes.GetFunction(Remotes.FunctionNames.UpgradePickaxe).OnServerInvoke = handleUpgradePickaxe
end

function MineService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		if not playerDepletedNodes[player.UserId] then
			playerDepletedNodes[player.UserId] = {}
		end
	end

	Players.PlayerAdded:Connect(function(player: Player)
		playerDepletedNodes[player.UserId] = {}
		syncPlayerMineState(player, os.clock())
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		playerDepletedNodes[player.UserId] = nil
	end)
end

return MineService
