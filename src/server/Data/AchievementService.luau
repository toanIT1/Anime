--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Workspace = game:GetService("Workspace")

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)
local StatCalculator = require(game:GetService("ReplicatedStorage").Shared.StatCalculator)

export type LeaderboardEntry = {
	Rank: number,
	UserId: number,
	Name: string,
	Value: number,
}

export type LeaderboardSnapshot = {
	TopTrial: { LeaderboardEntry },
	TopPower: { LeaderboardEntry },
	TopPlaytime: { LeaderboardEntry },
}

type LeaderboardKey = "TopTrial" | "TopPower" | "TopPlaytime"

local LEADERBOARD_KEYS: { LeaderboardKey } = { "TopTrial", "TopPower", "TopPlaytime" }
local ALL_BRANCHES: { Types.AchievementBranch } = { "Playtime", "Kills", "Trial", "Eggs", "Raids" }
local MAX_LEADERBOARD_ENTRIES = 10

local AchievementService = {}

local servicesRef: Types.ServiceRegistry? = nil
local isInitialized = false
local isStarted = false

local orderedStores: { [LeaderboardKey]: OrderedDataStore? } = {}
local ramFallbackScores: { [LeaderboardKey]: { [number]: { UserId: number, Name: string, Value: number } } } = {
	TopTrial = {},
	TopPower = {},
	TopPlaytime = {},
}
local cachedLeaderboards: LeaderboardSnapshot = {
	TopTrial = {},
	TopPower = {},
	TopPlaytime = {},
}
local playerNameCache: { [number]: string } = {}

local function getBranchProgress(
	achievements: typeof((({} :: any) :: Types.PlayerProfileData).Achievements),
	branch: Types.AchievementBranch
): number
	if branch == "Playtime" then
		return achievements.PlaytimeSeconds or 0
	elseif branch == "Kills" then
		return achievements.MonstersKilled or 0
	elseif branch == "Trial" then
		return achievements.HighestTrialWave or 0
	elseif branch == "Eggs" then
		return achievements.TotalEggsOpened or 0
	elseif branch == "Raids" then
		return achievements.TotalRaidsCleared or 0
	end
	return 0
end

local function setBranchProgress(
	achievements: typeof((({} :: any) :: Types.PlayerProfileData).Achievements),
	branch: Types.AchievementBranch,
	value: number
)
	if branch == "Playtime" then
		achievements.PlaytimeSeconds = value
	elseif branch == "Kills" then
		achievements.MonstersKilled = value
	elseif branch == "Trial" then
		achievements.HighestTrialWave = value
	elseif branch == "Eggs" then
		achievements.TotalEggsOpened = value
	elseif branch == "Raids" then
		achievements.TotalRaidsCleared = value
	end
end

local function isValidBranch(value: any): boolean
	if type(value) ~= "string" then
		return false
	end
	return (GameConfig.Achievements :: { [string]: any })[value] ~= nil
end

local function recalculateCommanderSkillLevels(data: Types.PlayerProfileData)
	local claimedTiers = data.Achievements.ClaimedTiers
	local totalClaimed = 0
	for _, branch in ipairs(ALL_BRANCHES) do
		totalClaimed += claimedTiers[branch] or 0
	end

	local skills = data.CommanderSkillLevels
	local healLevel = 1 + math.floor(totalClaimed / 3)
	skills.HealShield = math.max(skills.HealShield or 1, healLevel)

	if totalClaimed >= 2 then
		local rageLevel = 1 + math.floor((totalClaimed - 2) / 3)
		skills.RageBuff = math.max(skills.RageBuff or 0, rageLevel)
	else
		skills.RageBuff = skills.RageBuff or 0
	end

	if totalClaimed >= 4 then
		local shockwaveLevel = 1 + math.floor((totalClaimed - 4) / 3)
		skills.ShockwaveStun = math.max(skills.ShockwaveStun or 0, shockwaveLevel)
	else
		skills.ShockwaveStun = skills.ShockwaveStun or 0
	end
end

local function resolvePlayerName(userId: number): string
	if userId <= 0 then
		return "Unknown"
	end

	local onlinePlayer = Players:GetPlayerByUserId(userId)
	if onlinePlayer then
		playerNameCache[userId] = onlinePlayer.Name
		return onlinePlayer.Name
	end

	local cached = playerNameCache[userId]
	if cached then
		return cached
	end

	local ok, fetchedName = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(fetchedName) == "string" and #fetchedName > 0 then
		playerNameCache[userId] = fetchedName
		return fetchedName
	end

	return "Player_" .. tostring(userId)
end

local function formatLeaderboardValue(boardKey: LeaderboardKey, value: number): string
	if boardKey == "TopPlaytime" then
		local mins = math.floor(value / 60)
		local secs = value % 60
		if mins >= 60 then
			local hrs = math.floor(mins / 60)
			local remMins = mins % 60
			return string.format("%dh %dm", hrs, remMins)
		end
		return string.format("%dm %ds", mins, secs)
	elseif boardKey == "TopTrial" then
		return string.format("Wave %d", value)
	end
	return tostring(value)
end

local function updateSurfaceGuiBoard(boardKey: LeaderboardKey, entries: { LeaderboardEntry })
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		return
	end
	local leaderboardsFolder = lobby:FindFirstChild("Leaderboards")
	if not leaderboardsFolder then
		return
	end

	local boardModel = leaderboardsFolder:FindFirstChild(boardKey)
	if not boardModel then
		return
	end

	local surfaceGui: SurfaceGui? = nil
	if boardModel:IsA("SurfaceGui") then
		surfaceGui = boardModel
	else
		local foundGui = boardModel:FindFirstChildWhichIsA("SurfaceGui", true)
		if foundGui and foundGui:IsA("SurfaceGui") then
			surfaceGui = foundGui
		end
	end
	if not surfaceGui then
		return
	end

	local container: GuiObject? = nil
	local namedList = surfaceGui:FindFirstChild("List") or surfaceGui:FindFirstChild("Entries")
	if namedList and namedList:IsA("GuiObject") then
		container = namedList
	else
		local scroll = surfaceGui:FindFirstChildWhichIsA("ScrollingFrame", true)
		if scroll and scroll:IsA("GuiObject") then
			container = scroll
		else
			local frame = surfaceGui:FindFirstChildWhichIsA("Frame", true)
			if frame and frame:IsA("GuiObject") then
				container = frame
			end
		end
	end
	if not container then
		return
	end

	-- Support pre-built Row1..Row10 labels if present
	local hasPrebuiltRows = false
	for rank = 1, MAX_LEADERBOARD_ENTRIES do
		local rowObj = container:FindFirstChild("Row" .. tostring(rank))
		if rowObj and rowObj:IsA("TextLabel") then
			hasPrebuiltRows = true
			local entry = entries[rank]
			if entry then
				rowObj.Text = string.format("#%d  %s  -  %s", entry.Rank, entry.Name, formatLeaderboardValue(boardKey, entry.Value))
				rowObj.Visible = true
			else
				rowObj.Text = string.format("#%d  ---", rank)
				rowObj.Visible = true
			end
		end
	end
	if hasPrebuiltRows then
		return
	end

	-- Otherwise manage dynamic rows tagged with IsLeaderboardRow
	for _, child in ipairs(container:GetChildren()) do
		if child:GetAttribute("IsLeaderboardRow") == true then
			child:Destroy()
		end
	end

	for idx, entry in ipairs(entries) do
		local label = Instance.new("TextLabel")
		label.Name = string.format("Row_%02d", idx)
		label.Size = UDim2.new(1, -12, 0, 28)
		label.Position = UDim2.new(0, 6, 0, (idx - 1) * 30)
		label.BackgroundTransparency = 0.25
		label.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
		label.TextColor3 = Color3.fromRGB(240, 244, 255)
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = string.format(" #%d  %s — %s", entry.Rank, entry.Name, formatLeaderboardValue(boardKey, entry.Value))
		label:SetAttribute("IsLeaderboardRow", true)
		label.Parent = container
	end
end

local function buildRamSortedList(boardKey: LeaderboardKey): { LeaderboardEntry }
	local rawList: { { UserId: number, Name: string, Value: number } } = {}
	for _, item in pairs(ramFallbackScores[boardKey]) do
		table.insert(rawList, item)
	end

	table.sort(rawList, function(a, b)
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		return a.UserId < b.UserId
	end)

	local result: { LeaderboardEntry } = {}
	local limit = math.min(#rawList, MAX_LEADERBOARD_ENTRIES)
	for i = 1, limit do
		local item = rawList[i]
		table.insert(result, {
			Rank = i,
			UserId = item.UserId,
			Name = item.Name,
			Value = item.Value,
		})
	end
	return result
end

local function syncLeaderboards()
	local services = servicesRef
	if not services then
		return
	end

	-- 1. Push current online players' scores to OrderedDataStore & RAM fallback
	for _, player in ipairs(Players:GetPlayers()) do
		local profile = services.ProfileManager.GetProfileData(player)
		if profile then
			local userId = player.UserId
			playerNameCache[userId] = player.Name

			local scores: { [LeaderboardKey]: number } = {
				TopTrial = math.max(0, math.floor(profile.Achievements.HighestTrialWave or 0)),
				TopPower = math.max(0, math.floor(AchievementService.GetPlayerPowerScore(player))),
				TopPlaytime = math.max(0, math.floor(profile.Achievements.PlaytimeSeconds or 0)),
			}

			for _, boardKey in ipairs(LEADERBOARD_KEYS) do
				local score = scores[boardKey]
				ramFallbackScores[boardKey][userId] = {
					UserId = userId,
					Name = player.Name,
					Value = score,
				}

				local store = orderedStores[boardKey]
				if store and score > 0 then
					pcall(function()
						store:SetAsync(tostring(userId), score)
					end)
				end
			end
		end
	end

	-- 2. Pull sorted top entries from OrderedDataStore (fallback to RAM when offline)
	for _, boardKey in ipairs(LEADERBOARD_KEYS) do
		local entries: { LeaderboardEntry } = {}
		local fetchedFromDataStore = false

		local store = orderedStores[boardKey]
		if store then
			local ok, pagesOrErr = pcall(function()
				return store:GetSortedAsync(false, MAX_LEADERBOARD_ENTRIES)
			end)
			if ok and pagesOrErr then
				local pages = pagesOrErr :: DataStorePages
				local pageOk, pageItems = pcall(function()
					return pages:GetCurrentPage()
				end)
				if pageOk and type(pageItems) == "table" then
					fetchedFromDataStore = true
					for rank, item in ipairs(pageItems) do
						local uid = tonumber(item.key) or 0
						local val = tonumber(item.value) or 0
						table.insert(entries, {
							Rank = rank,
							UserId = uid,
							Name = resolvePlayerName(uid),
							Value = val,
						})
					end
				end
			end
		end

		if not fetchedFromDataStore or #entries == 0 then
			local ramEntries = buildRamSortedList(boardKey)
			if #ramEntries > 0 then
				entries = ramEntries
			end
		end

		if boardKey == "TopTrial" then
			cachedLeaderboards.TopTrial = entries
		elseif boardKey == "TopPower" then
			cachedLeaderboards.TopPower = entries
		elseif boardKey == "TopPlaytime" then
			cachedLeaderboards.TopPlaytime = entries
		end

		updateSurfaceGuiBoard(boardKey, entries)
	end
end

function AchievementService.IncrementProgress(
	player: Player,
	branch: Types.AchievementBranch,
	delta: number,
	isHighWaterMark: boolean?
)
	local services = servicesRef
	if not services then
		return
	end
	if not isValidBranch(branch) then
		return
	end
	if type(delta) ~= "number" or delta ~= delta or delta <= 0 then
		return
	end

	services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if not data.Achievements then
			return false
		end

		local current = getBranchProgress(data.Achievements, branch)
		local nextVal: number
		if isHighWaterMark == true then
			nextVal = math.max(current, delta)
		else
			nextVal = current + delta
		end

		if nextVal == current then
			return false
		end

		setBranchProgress(data.Achievements, branch, nextVal)
		return true
	end, "Achievements")
end

function AchievementService.GetPlayerPowerScore(player: Player): number
	local services = servicesRef
	if not services then
		return 0
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return 0
	end

	return StatCalculator.CalculateSquadTotalPower(profile)
end

local function handleClaimAchievement(player: Player, branchArg: any): { Success: boolean, Message: string }
	if not Remotes.CheckRateLimit(player, "ClaimAchievement", 5, 1) then
		return { Success = false, Message = "Too many requests. Please wait a moment." }
	end

	if not isValidBranch(branchArg) then
		return { Success = false, Message = "Invalid achievement branch." }
	end
	local branch = branchArg :: Types.AchievementBranch

	local services = servicesRef
	if not services then
		return { Success = false, Message = "AchievementService not initialized." }
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile not loaded." }
	end

	local branchConfig = (GameConfig.Achievements :: { [string]: any })[branch]
	if not branchConfig or not branchConfig.Tiers then
		return { Success = false, Message = "Achievement configuration not found." }
	end

	local claimedTier = profile.Achievements.ClaimedTiers[branch] or 0
	local nextTierIndex = claimedTier + 1
	local nextTier = branchConfig.Tiers[nextTierIndex]
	if not nextTier then
		return { Success = false, Message = "All tiers in this branch have already been claimed." }
	end

	local progress = getBranchProgress(profile.Achievements, branch)
	if progress < nextTier.Threshold then
		return {
			Success = false,
			Message = string.format("Requirement not met (%d / %d).", math.floor(progress), nextTier.Threshold),
		}
	end

	local claimedGems = 0
	local mutated = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local currClaimed = data.Achievements.ClaimedTiers[branch] or 0
		if currClaimed ~= claimedTier then
			return false
		end

		local currProgress = getBranchProgress(data.Achievements, branch)
		if currProgress < nextTier.Threshold then
			return false
		end

		data.Achievements.ClaimedTiers[branch] = nextTierIndex
		local gemsReward = nextTier.GemsReward or 0
		data.Currencies.Gems = (data.Currencies.Gems or 0) + gemsReward
		claimedGems = gemsReward

		recalculateCommanderSkillLevels(data)
		return true
	end, "Achievements")

	if not mutated then
		return { Success = false, Message = "Unable to claim achievement tier." }
	end

	services.ProfileManager.SyncProfile(player, "Currencies")
	services.ProfileManager.SyncProfile(player, "CommanderSkillLevels")
	services.InventoryService.RefreshActiveSquadStats(player)

	return {
		Success = true,
		Message = string.format("Claimed %s Tier %d (+%d Gems)!", branchConfig.Title, nextTierIndex, claimedGems),
	}
end

local function handleGetLeaderboards(_player: Player): LeaderboardSnapshot
	return {
		TopTrial = cachedLeaderboards.TopTrial,
		TopPower = cachedLeaderboards.TopPower,
		TopPlaytime = cachedLeaderboards.TopPlaytime,
	}
end

function AchievementService.Init(services: Types.ServiceRegistry)
	if isInitialized then
		return
	end
	isInitialized = true
	servicesRef = services

	for _, boardKey in ipairs(LEADERBOARD_KEYS) do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(boardKey)
		end)
		if ok and store then
			orderedStores[boardKey] = store
		else
			orderedStores[boardKey] = nil
		end
	end

	Remotes.GetFunction(Remotes.FunctionNames.ClaimAchievement).OnServerInvoke = handleClaimAchievement
	Remotes.GetFunction(Remotes.FunctionNames.GetLeaderboards).OnServerInvoke = handleGetLeaderboards
end

function AchievementService.Start()
	if isStarted then
		return
	end
	isStarted = true

	-- 1-second Playtime loop for all online players with a loaded profile
	task.spawn(function()
		while true do
			task.wait(1)
			local services = servicesRef
			if services then
				for _, player in ipairs(Players:GetPlayers()) do
					if services.ProfileManager.GetProfileData(player) ~= nil then
						AchievementService.IncrementProgress(player, "Playtime", 1, false)
					end
				end
			end
		end
	end)

	-- 90-second Global Leaderboard sync loop
	task.spawn(function()
		syncLeaderboards()
		local interval = GameConfig.ServerLimits.LeaderboardSyncIntervalSeconds or 90
		while true do
			task.wait(interval)
			syncLeaderboards()
		end
	end)
end

return AchievementService
