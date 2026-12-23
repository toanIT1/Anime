--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.EventNames = {
	ProfileFullSync = "ProfileFullSync",
	ProfileDeltaSync = "ProfileDeltaSync",
	ServerNotification = "ServerNotification",
	ToggleSprint = "ToggleSprint",
	CombatStateSync = "CombatStateSync",
	GlobalSummonAnnounce = "GlobalSummonAnnounce",
	MineStateSync = "MineStateSync",
	MineMeteorEvent = "MineMeteorEvent",
	TowerStateSync = "TowerStateSync",
	RaidStateSync = "RaidStateSync",
	RaidLobbySync = "RaidLobbySync",
	TraitGlobalAnnounce = "TraitGlobalAnnounce",
	PlayUnitSkill = "PlayUnitSkill",
	CombatEffectSync = "CombatEffectSync",
}

Remotes.FunctionNames = {
	LobbyTravel = "LobbyTravel",
	RequestProfileSync = "RequestProfileSync",
	InventoryAction = "InventoryAction",
	ClaimAchievement = "ClaimAchievement",
	GetLeaderboards = "GetLeaderboards",
	RollBanner = "RollBanner",
	GetBannerState = "GetBannerState",
	SetAutoGachaConfig = "SetAutoGachaConfig",
	UpgradeSoulTower = "UpgradeSoulTower",
	EvolveUnit = "EvolveUnit",
	TransferPotential = "TransferPotential",
	CraftMythicalUnit = "CraftMythicalUnit",
	ExchangeSecretUnit = "ExchangeSecretUnit",
	ClaimSeriesIndexReward = "ClaimSeriesIndexReward",
	MineAction = "MineAction",
	ForgeEquipment = "ForgeEquipment",
	EnhanceEquipment = "EnhanceEquipment",
	UseConsumable = "UseConsumable",
	TowerAction = "TowerAction",
	RaidAction = "RaidAction",
	TraitAction = "TraitAction",
	CraftItem = "CraftItem",
	RetentionAction = "RetentionAction",
}

local ROOT_FOLDER_NAME = "AutoBattlerRemotes"
local EVENTS_FOLDER_NAME = "Events"
local FUNCTIONS_FOLDER_NAME = "Functions"

local eventsCache: { [string]: RemoteEvent } = {}
local functionsCache: { [string]: RemoteFunction } = {}

local function isEditMode(): boolean
	return not RunService:IsRunning()
end

local function makeEventStub(): RemoteEvent
	local stub = {
		OnClientEvent = {
			Connect = function()
				return { Disconnect = function() end }
			end,
		},
		FireServer = function() end,
	}
	return stub :: any
end

local function makeFunctionStub(): RemoteFunction
	local stub = {
		InvokeServer = function()
			return nil
		end,
	}
	return stub :: any
end

local function ensureContainers(): (Folder?, Folder?)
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

		for _, eventName in Remotes.EventNames :: { [string]: string } do
			local ev = (eventsFolder :: Folder):FindFirstChild(eventName) :: RemoteEvent?
			if not ev then
				local createdEv = Instance.new("RemoteEvent")
				createdEv.Name = eventName
				createdEv.Parent = eventsFolder
				ev = createdEv
			end
			eventsCache[eventName] = ev :: RemoteEvent
		end

		for _, fnName in Remotes.FunctionNames :: { [string]: string } do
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
		if isEditMode() then
			return nil, nil
		end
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
	if isEditMode() then
		local stub = makeEventStub()
		eventsCache[name] = stub
		return stub
	end
	if RunService:IsServer() then
		error(string.format("[Remotes] Unknown RemoteEvent '%s' (not in Remotes.EventNames)", tostring(name)))
	end
	local container = eventsContainer
	if not container then
		error(string.format("[Remotes] RemoteEvent container unavailable for '%s'", tostring(name)))
	end
	local found = container:WaitForChild(name, 15) :: RemoteEvent?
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
	if isEditMode() then
		local stub = makeFunctionStub()
		functionsCache[name] = stub
		return stub
	end
	if RunService:IsServer() then
		error(string.format("[Remotes] Unknown RemoteFunction '%s' (not in Remotes.FunctionNames)", tostring(name)))
	end
	local container = functionsContainer
	if not container then
		error(string.format("[Remotes] RemoteFunction container unavailable for '%s'", tostring(name)))
	end
	local found = container:WaitForChild(name, 15) :: RemoteFunction?
	if not found then
		error(string.format("[Remotes] Client timed out waiting for RemoteFunction '%s'", tostring(name)))
	end
	functionsCache[name] = found
	return found
end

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

local bucketWindows: { [number]: { [string]: { number } } } = {}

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
		table.remove(history, clearIdx)
	end

	if #history >= maxCalls then
		return false
	end

	table.insert(history, now)
	return true
end

function Remotes.CleanupPlayer(player: Player)
	local userId = player.UserId
	bucketWindows[userId] = nil
end

return Remotes
