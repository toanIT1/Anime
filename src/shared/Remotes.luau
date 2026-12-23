--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.EventNames = {
	ProfileFullSync = "ProfileFullSync",
	ProfileDeltaSync = "ProfileDeltaSync",
	ServerNotification = "ServerNotification",
	PlayerClickAttack = "PlayerClickAttack",
	ToggleSprint = "ToggleSprint",
	CombatStateSync = "CombatStateSync",
	GlobalSummonAnnounce = "GlobalSummonAnnounce",
	MineStateSync = "MineStateSync",
	MineIdleSync = "MineIdleSync",
	DungeonStateSync = "DungeonStateSync",
	TowerStateSync = "TowerStateSync",
	PlayUnitSkill = "PlayUnitSkill",
}

Remotes.FunctionNames = {
	RequestProfileSync = "RequestProfileSync",
	InventoryAction = "InventoryAction",
	ClaimAchievement = "ClaimAchievement",
	GetLeaderboards = "GetLeaderboards",
	CastCommanderSkill = "CastCommanderSkill",
	SelectCommanderSkill = "SelectCommanderSkill",
	RollEgg = "RollEgg",
	SetAutoGachaConfig = "SetAutoGachaConfig",
	FeedUnitEXP = "FeedUnitEXP",
	EvolveUnit = "EvolveUnit",
	TransferPotential = "TransferPotential",
	RerollUnitPotential = "RerollUnitPotential",
	MergeUnitStars = "MergeUnitStars",
	CraftMythicalUnit = "CraftMythicalUnit",
	ClaimWorldIndexReward = "ClaimWorldIndexReward",
	UnlockWorld = "UnlockWorld",
	TeleportWorld = "TeleportWorld",
	MineOreNode = "MineOreNode",
	UnlockMineZone = "UnlockMineZone",
	UpgradePickaxe = "UpgradePickaxe",
	MineIdleAction = "MineIdleAction",
	ForgeEquipment = "ForgeEquipment",
	EnhanceEquipment = "EnhanceEquipment",
	DungeonAction = "DungeonAction",
	TowerAction = "TowerAction",
	ShopAndSellAction = "ShopAndSellAction",
	RetentionAction = "RetentionAction",
}

local ROOT_FOLDER_NAME = "AutoBattlerRemotes"
local EVENTS_FOLDER_NAME = "Events"
local FUNCTIONS_FOLDER_NAME = "Functions"

local eventsCache: { [string]: RemoteEvent } = {}
local functionsCache: { [string]: RemoteFunction } = {}

local function ensureContainers(): (Folder, Folder)
	if RunService:IsServer() then
		local root = ReplicatedStorage:FindFirstChild(ROOT_FOLDER_NAME) :: Folder?
		if not root then
			local createdRoot = Instance.new("Folder")
			createdRoot.Name = ROOT_FOLDER_NAME
			createdRoot.Parent = ReplicatedStorage
			root = createdRoot
		end
		local realRoot = root :: Folder

		local eventsFolder = realRoot:FindFirstChild(EVENTS_FOLDER_NAME) :: Folder?
		if not eventsFolder then
			local createdEvents = Instance.new("Folder")
			createdEvents.Name = EVENTS_FOLDER_NAME
			createdEvents.Parent = realRoot
			eventsFolder = createdEvents
		end

		local functionsFolder = realRoot:FindFirstChild(FUNCTIONS_FOLDER_NAME) :: Folder?
		if not functionsFolder then
			local createdFunctions = Instance.new("Folder")
			createdFunctions.Name = FUNCTIONS_FOLDER_NAME
			createdFunctions.Parent = realRoot
			functionsFolder = createdFunctions
		end

		for _, eventName in pairs(Remotes.EventNames) do
			local ev = (eventsFolder :: Folder):FindFirstChild(eventName) :: RemoteEvent?
			if not ev then
				local createdEv = Instance.new("RemoteEvent")
				createdEv.Name = eventName
				createdEv.Parent = eventsFolder
				ev = createdEv
			end
			eventsCache[eventName] = ev :: RemoteEvent
		end

		for _, fnName in pairs(Remotes.FunctionNames) do
			local fn = (functionsFolder :: Folder):FindFirstChild(fnName) :: RemoteFunction?
			if not fn then
				local createdFn = Instance.new("RemoteFunction")
				createdFn.Name = fnName
				createdFn.Parent = functionsFolder
				fn = createdFn
			end
			functionsCache[fnName] = fn :: RemoteFunction
		end

		return eventsFolder :: Folder, functionsFolder :: Folder
	else
		local root = ReplicatedStorage:WaitForChild(ROOT_FOLDER_NAME, 30) :: Folder
		local eventsFolder = root:WaitForChild(EVENTS_FOLDER_NAME, 30) :: Folder
		local functionsFolder = root:WaitForChild(FUNCTIONS_FOLDER_NAME, 30) :: Folder
		return eventsFolder, functionsFolder
	end
end

local eventsContainer, functionsContainer = ensureContainers()

function Remotes.GetEvent(name: string): RemoteEvent
	local cached = eventsCache[name]
	if cached then
		return cached
	end
	if RunService:IsServer() then
		error(string.format("[Remotes] Unknown RemoteEvent '%s' (not in Remotes.EventNames)", tostring(name)))
	end
	local found = eventsContainer:WaitForChild(name, 15) :: RemoteEvent?
	if not found then
		error(string.format("[Remotes] Client timed out waiting for RemoteEvent '%s'", tostring(name)))
	end
	eventsCache[name] = found
	return found
end

function Remotes.GetFunction(name: string): RemoteFunction
	local cached = functionsCache[name]
	if cached then
		return cached
	end
	if RunService:IsServer() then
		error(string.format("[Remotes] Unknown RemoteFunction '%s' (not in Remotes.FunctionNames)", tostring(name)))
	end
	local found = functionsContainer:WaitForChild(name, 15) :: RemoteFunction?
	if not found then
		error(string.format("[Remotes] Client timed out waiting for RemoteFunction '%s'", tostring(name)))
	end
	functionsCache[name] = found
	return found
end

-- Schema Type Guards
local Validators = {}

function Validators.IsString(v: any): boolean
	return type(v) == "string"
end

function Validators.IsNonEmptyString(v: any, maxLen: number?): boolean
	if type(v) ~= "string" then
		return false
	end
	local len = #v
	if len == 0 then
		return false
	end
	if maxLen and len > maxLen then
		return false
	end
	return true
end

function Validators.IsNumber(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

function Validators.IsPositiveInt(v: any, maxVal: number?): boolean
	if type(v) ~= "number" or v ~= v then
		return false
	end
	if v < 1 or math.floor(v) ~= v then
		return false
	end
	if maxVal and v > maxVal then
		return false
	end
	return true
end

function Validators.IsBoolean(v: any): boolean
	return type(v) == "boolean"
end

function Validators.IsTable(v: any): boolean
	return type(v) == "table"
end

function Validators.IsStringArray(v: any, maxItems: number?): boolean
	if type(v) ~= "table" then
		return false
	end
	local count = #v
	if maxItems and count > maxItems then
		return false
	end
	for i = 1, count do
		if type(v[i]) ~= "string" then
			return false
		end
	end
	return true
end

Remotes.Validators = Validators

-- Server Rate-Limiters (Sliding Window using os.clock())
local clickWindows: { [number]: { number } } = {}
local bucketWindows: { [number]: { [string]: { number } } } = {}

-- Strictly enforces <= 5 clicks per 1.0 second sliding window per player
function Remotes.CheckClickRateLimit(player: Player): boolean
	local userId = player.UserId
	local now = os.clock()
	local history = clickWindows[userId]
	if not history then
		history = {}
		clickWindows[userId] = history
	end

	local writeIdx = 1
	local total = #history
	for readIdx = 1, total do
		local ts = history[readIdx]
		if (now - ts) < 1.0 then
			history[writeIdx] = ts
			writeIdx += 1
		end
	end
	for clearIdx = total, writeIdx, -1 do
		history[clearIdx] = nil
	end

	if #history >= 5 then
		return false
	end

	table.insert(history, now)
	return true
end

function Remotes.CheckRateLimit(player: Player, bucket: string, maxCalls: number, windowSec: number): boolean
	local userId = player.UserId
	local now = os.clock()
	local playerBuckets = bucketWindows[userId]
	if not playerBuckets then
		playerBuckets = {}
		bucketWindows[userId] = playerBuckets
	end

	local history = playerBuckets[bucket]
	if not history then
		history = {}
		playerBuckets[bucket] = history
	end

	local writeIdx = 1
	local total = #history
	for readIdx = 1, total do
		local ts = history[readIdx]
		if (now - ts) < windowSec then
			history[writeIdx] = ts
			writeIdx += 1
		end
	end
	for clearIdx = total, writeIdx, -1 do
		history[clearIdx] = nil
	end

	if #history >= maxCalls then
		return false
	end

	table.insert(history, now)
	return true
end

function Remotes.CleanupPlayer(player: Player)
	local userId = player.UserId
	clickWindows[userId] = nil
	bucketWindows[userId] = nil
end

return Remotes
