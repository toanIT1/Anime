--!strict
-- Cross-server Match Teleport & Reserved-Server Bootstrap Service.
-- Lobby Place:
--   Validates party -> freezes & releases DataStore session locks -> reserves private Combat server ->
--   stores authoritative MatchTicket in MemoryStore (with TeleportData fallback) -> Teleports party.
-- Combat Sub-Place:
--   Resolves MatchTicket on player arrival -> waits for expected party profiles ->
--   launches isolated Tower or Raid session at Vector3.zero -> returns players cleanly to Lobby on exit.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local PlaceConfig = require(ReplicatedStorage.Shared.PlaceConfig)
local RaidCatalog = require(ReplicatedStorage.Shared.RaidCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TowerChapters = require(ReplicatedStorage.Shared.TowerChapters)
local Types = require(ReplicatedStorage.Shared.Types)

export type LaunchTowerCallback = (player: Player, checkpoint: number) -> (boolean, string)
export type LaunchRaidCallback = (playersList: { Player }, ticket: Types.MatchTicket) -> (boolean, string)

local MAX_TELEPORT_ATTEMPTS = 3
local RETRY_DELAYS = { 0.6, 1.4, 2.5 }

local MatchTeleportService = {}

local servicesRef: Types.ServiceRegistry? = nil
local notifyEvent: RemoteEvent? = nil
local ticketHashMap: MemoryStoreHashMap? = nil
local teleportingPlayers: { [Player]: boolean } = {}
local activeConnections: { RBXScriptConnection } = {}

-- Combat-server-only bootstrap state
local combatLaunchTower: LaunchTowerCallback? = nil
local combatLaunchRaid: LaunchRaidCallback? = nil
local resolvedTicket: Types.MatchTicket? = nil
local matchLaunched = false
local matchFinished = false
local arrivalStartedAt: number? = nil
local expectedSet: { [number]: boolean } = {}
local arrivedReadyPlayers: { [number]: Player } = {}
local launchInProgress = false

local function getServices(): Types.ServiceRegistry
	assert(servicesRef ~= nil, "[MatchTeleportService] Init(services) must be called first.")
	return servicesRef :: Types.ServiceRegistry
end

local function notifyPlayer(player: Player, title: string, message: string)
	if notifyEvent and player.Parent == Players then
		notifyEvent:FireClient(player, {
			Type = "MatchTeleport",
			Title = title,
			Message = message,
		})
	end
end

local function getTicketStore(): MemoryStoreHashMap?
	if ticketHashMap then
		return ticketHashMap
	end
	if RunService:IsStudio() then
		return nil
	end
	local ok, mapOrErr = pcall(function(): MemoryStoreHashMap
		return MemoryStoreService:GetHashMap(PlaceConfig.TICKET_MEMORY_STORE_NAME)
	end)
	if ok and mapOrErr then
		ticketHashMap = mapOrErr
		return mapOrErr
	end
	warn("[MatchTeleportService] MemoryStoreHashMap unavailable:", tostring(mapOrErr))
	return nil
end

local function sanitizeTicket(raw: unknown, fallbackUserId: number): Types.MatchTicket?
	if type(raw) ~= "table" then
		return nil
	end
	local tbl = raw :: { [string]: unknown }
	local modeRaw = tbl.Mode
	if modeRaw ~= "Tower" and modeRaw ~= "Raid" then
		return nil
	end
	local mode: "Tower" | "Raid" = if modeRaw == "Tower" then "Tower" else "Raid"

	local ticketId = if type(tbl.TicketId) == "string" and #tbl.TicketId > 0 and #tbl.TicketId <= 64
		then tbl.TicketId
		else ("TKT_" .. string.sub(HttpService:GenerateGUID(false), 1, 10))
	local hostUserId = if type(tbl.HostUserId) == "number" and tbl.HostUserId > 0
		then math.floor(tbl.HostUserId)
		else fallbackUserId

	local expectedIds: { number } = {}
	local seen: { [number]: boolean } = {}
	if type(tbl.ExpectedUserIds) == "table" then
		for _, uid in ipairs(tbl.ExpectedUserIds :: { unknown }) do
			if type(uid) == "number" and uid > 0 then
				local cleanUid = math.floor(uid)
				if not seen[cleanUid] and #expectedIds < RaidCatalog.MAX_COOP_PLAYERS then
					seen[cleanUid] = true
					table.insert(expectedIds, cleanUid)
				end
			end
		end
	end
	if not seen[hostUserId] then
		table.insert(expectedIds, 1, hostUserId)
		seen[hostUserId] = true
	end
	if not seen[fallbackUserId] and #expectedIds < RaidCatalog.MAX_COOP_PLAYERS then
		table.insert(expectedIds, fallbackUserId)
	end

	local checkpoint: number? = nil
	if mode == "Tower" then
		local cp = if type(tbl.Checkpoint) == "number" then math.floor(tbl.Checkpoint) else 1
		if cp < 1 or cp > TowerChapters.STORY_MAX_FLOOR then
			cp = 1
		end
		checkpoint = cp
	end

	local isDaily: boolean? = nil
	local raidId: string? = nil
	local difficulty: Types.RaidDifficulty? = nil
	if mode == "Raid" then
		local dailyFlag = tbl.IsDaily == true
		isDaily = dailyFlag
		if dailyFlag then
			local rot = RaidCatalog.GetCurrentDailyRotation()
			raidId = rot.Preset.Id
			difficulty = rot.Preset.Difficulty
		else
			local rawRaidId = if type(tbl.RaidId) == "string" then tbl.RaidId else "CopperFoundry"
			local def = RaidCatalog.GetNormalRaid(rawRaidId) or RaidCatalog.NormalRaids[1]
			raidId = def.Id
			local rawDiff = if type(tbl.Difficulty) == "string" then tbl.Difficulty else "Normal"
			if table.find(RaidCatalog.NormalDifficulties, rawDiff :: Types.RaidDifficulty) ~= nil then
				difficulty = rawDiff :: Types.RaidDifficulty
			else
				difficulty = "Normal"
			end
		end
	end

	local createdAt = if type(tbl.CreatedAt) == "number" then math.floor(tbl.CreatedAt) else os.time()

	return {
		TicketId = ticketId,
		Mode = mode,
		HostUserId = hostUserId,
		ExpectedUserIds = expectedIds,
		Checkpoint = checkpoint,
		IsDaily = isDaily,
		RaidId = raidId,
		Difficulty = difficulty,
		CreatedAt = createdAt,
	}
end

function MatchTeleportService.IsPlayerTeleporting(player: Player): boolean
	return teleportingPlayers[player] == true
end

function MatchTeleportService.CreateTicket(
	mode: "Tower" | "Raid",
	hostPlayer: Player,
	partyPlayers: { Player },
	details: {
		Checkpoint: number?,
		IsDaily: boolean?,
		RaidId: string?,
		Difficulty: Types.RaidDifficulty?,
	}
): Types.MatchTicket
	local expectedIds: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, p in ipairs(partyPlayers) do
		if not seen[p.UserId] then
			seen[p.UserId] = true
			table.insert(expectedIds, p.UserId)
		end
	end
	if not seen[hostPlayer.UserId] then
		table.insert(expectedIds, 1, hostPlayer.UserId)
	end

	return {
		TicketId = "MT_" .. string.sub(HttpService:GenerateGUID(false), 1, 12),
		Mode = mode,
		HostUserId = hostPlayer.UserId,
		ExpectedUserIds = expectedIds,
		Checkpoint = details.Checkpoint,
		IsDaily = details.IsDaily,
		RaidId = details.RaidId,
		Difficulty = details.Difficulty,
		CreatedAt = os.time(),
	}
end

local function teleportWithRetries(
	placeId: number,
	playersList: { Player },
	options: TeleportOptions?
): (boolean, string)
	local lastErr = "Teleport failed."
	for attempt = 1, MAX_TELEPORT_ATTEMPTS do
		local activeList: { Player } = {}
		for _, p in ipairs(playersList) do
			if p.Parent == Players then
				table.insert(activeList, p)
			end
		end
		if #activeList == 0 then
			return false, "No players remaining to teleport."
		end

		local ok, err = pcall(function()
			TeleportService:TeleportAsync(placeId, activeList, options)
		end)
		if ok then
			return true, "Teleport initiated."
		end
		lastErr = tostring(err)
		warn(string.format("[MatchTeleportService] TeleportAsync attempt %d/%d failed: %s", attempt, MAX_TELEPORT_ATTEMPTS, lastErr))
		if attempt < MAX_TELEPORT_ATTEMPTS then
			task.wait(RETRY_DELAYS[attempt] or 1.5)
		end
	end
	return false, lastErr
end

function MatchTeleportService.SendPlayersToMatch(
	playersList: { Player },
	ticket: Types.MatchTicket
): (boolean, string)
	if not PlaceConfig.ShouldUseCrossServerMatch() then
		return false, "Cross-server combat place is not configured for this environment."
	end
	if #playersList == 0 then
		return false, "No players in party."
	end

	local services = getServices()
	local combatPlaceId = PlaceConfig.GetCombatPlaceId()

	for _, p in ipairs(playersList) do
		if p.Parent ~= Players then
			return false, "A party member disconnected."
		end
		if teleportingPlayers[p] then
			return false, p.DisplayName .. " is already transferring to an arena."
		end
	end

	-- 1. Lock & flush every player's DataStore session before teleporting (zero item duping / lock wait)
	local frozen: { Player } = {}
	for _, p in ipairs(playersList) do
		teleportingPlayers[p] = true
		notifyPlayer(p, "MATCH SERVER", "Saving progress & reserving dedicated arena...")
		local saved = services.ProfileManager.FreezeAndReleaseForTeleport(p)
		if not saved then
			teleportingPlayers[p] = nil
			for _, prev in ipairs(frozen) do
				teleportingPlayers[prev] = nil
				services.ProfileManager.UnfreezeAfterTeleportFailed(prev)
				notifyPlayer(prev, "MATCH CANCELLED", "Could not save party data before teleport. Please retry.")
			end
			return false, "Could not save data for " .. p.DisplayName .. ". Please retry."
		end
		table.insert(frozen, p)
	end

	-- 2. Reserve isolated private Combat server
	local reserveOk, accessCodeOrErr = pcall(function(): string
		local code = TeleportService:ReserveServer(combatPlaceId)
		return code
	end)
	if not reserveOk or type(accessCodeOrErr) ~= "string" or accessCodeOrErr == "" then
		warn("[MatchTeleportService] ReserveServer failed:", tostring(accessCodeOrErr))
		for _, p in ipairs(frozen) do
			teleportingPlayers[p] = nil
			services.ProfileManager.UnfreezeAfterTeleportFailed(p)
			notifyPlayer(p, "SERVER BUSY", "Failed to reserve Combat server. Please try again.")
		end
		return false, "Failed to reserve Combat server. Please retry."
	end
	local accessCode = accessCodeOrErr

	-- 3. Persist authoritative ticket in MemoryStore (with TeleportData fallback)
	local store = getTicketStore()
	if store then
		local okSet, errSet = pcall(function()
			store:SetAsync(ticket.TicketId, ticket, PlaceConfig.TICKET_TTL_SECONDS)
		end)
		if not okSet then
			warn("[MatchTeleportService] Ticket MemoryStore write warning:", tostring(errSet))
		end
	end

	-- 4. Teleport party into reserved Combat server
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = accessCode
	options:SetTeleportData(ticket)

	local tpOk, tpErr = teleportWithRetries(combatPlaceId, frozen, options)
	if not tpOk then
		for _, p in ipairs(frozen) do
			teleportingPlayers[p] = nil
			services.ProfileManager.UnfreezeAfterTeleportFailed(p)
			notifyPlayer(p, "TELEPORT FAILED", "Could not transfer to Combat server. Returned to Lobby.")
		end
		return false, "Teleport failed: " .. tpErr
	end

	return true, "Transferring to dedicated Combat server..."
end

function MatchTeleportService.ReturnPlayerToLobby(player: Player, reason: string?): boolean
	if not PlaceConfig.ShouldTeleportBackToLobby() then
		return false
	end
	if player.Parent ~= Players or teleportingPlayers[player] then
		return false
	end

	local services = getServices()
	local lobbyPlaceId = PlaceConfig.GetLobbyPlaceId()
	teleportingPlayers[player] = true
	notifyPlayer(player, "RETURNING TO LOBBY", reason or "Saving rewards & returning to Hub...")

	task.spawn(function()
		local saved = services.ProfileManager.FreezeAndReleaseForTeleport(player)
		if not saved and player.Parent == Players then
			-- Retry once briefly to avoid losing combat rewards on transient DataStore hiccup
			task.wait(0.8)
			services.ProfileManager.FreezeAndReleaseForTeleport(player)
		end
		if player.Parent ~= Players then
			teleportingPlayers[player] = nil
			return
		end

		local tpOk = teleportWithRetries(lobbyPlaceId, { player }, nil)
		if not tpOk and player.Parent == Players then
			teleportingPlayers[player] = nil
			services.ProfileManager.UnfreezeAfterTeleportFailed(player)
			notifyPlayer(player, "TELEPORT RETRY", "Lobby return delayed — retrying shortly...")
			task.delay(2.5, function()
				if player.Parent == Players then
					MatchTeleportService.ReturnPlayerToLobby(player, reason)
				end
			end)
		end
	end)

	return true
end

function MatchTeleportService.ReturnPartyToLobby(playersList: { Player }, reason: string?): boolean
	if not PlaceConfig.ShouldTeleportBackToLobby() then
		return false
	end
	local triggered = false
	for _, p in ipairs(playersList) do
		if p.Parent == Players then
			if MatchTeleportService.ReturnPlayerToLobby(p, reason) then
				triggered = true
			end
		end
	end
	return triggered
end

function MatchTeleportService.MarkCombatMatchFinished()
	matchFinished = true
end

local function fetchAuthoritativeTicket(player: Player): Types.MatchTicket?
	local joinData = player:GetJoinData()
	local rawTeleportData = if type(joinData) == "table" then joinData.TeleportData else nil
	local fallbackTicket = sanitizeTicket(rawTeleportData, player.UserId)

	local ticketId: string? = if fallbackTicket then fallbackTicket.TicketId else nil
	local store = getTicketStore()
	if store and ticketId then
		local ok, stored = pcall(function(): unknown
			return store:GetAsync(ticketId)
		end)
		if ok and stored ~= nil then
			local authoritative = sanitizeTicket(stored, player.UserId)
			if authoritative then
				return authoritative
			end
		end
	end
	return fallbackTicket
end

local function tryLaunchCombatMatch()
	if matchLaunched or launchInProgress or not resolvedTicket then
		return
	end
	local ticket = resolvedTicket
	local expectedCount = #ticket.ExpectedUserIds
	local readyList: { Player } = {}
	for _, uid in ipairs(ticket.ExpectedUserIds) do
		local p = arrivedReadyPlayers[uid]
		if p and p.Parent == Players then
			table.insert(readyList, p)
		end
	end

	if #readyList == 0 then
		return
	end

	local waitElapsed = if arrivalStartedAt then (os.clock() - arrivalStartedAt) else 0
	if #readyList < expectedCount and waitElapsed < PlaceConfig.PARTY_ARRIVAL_WAIT_SECONDS then
		return
	end

	launchInProgress = true
	matchLaunched = true

	if ticket.Mode == "Tower" then
		local host = arrivedReadyPlayers[ticket.HostUserId] or readyList[1]
		if combatLaunchTower and host and host.Parent == Players then
			local ok, msg = combatLaunchTower(host, ticket.Checkpoint or 1)
			if not ok then
				warn("[MatchTeleportService] Combat Tower launch failed:", msg)
				MatchTeleportService.ReturnPlayerToLobby(host, msg)
			end
		end
	elseif ticket.Mode == "Raid" then
		if combatLaunchRaid then
			local ok, msg = combatLaunchRaid(readyList, ticket)
			if not ok then
				warn("[MatchTeleportService] Combat Raid launch failed:", msg)
				MatchTeleportService.ReturnPartyToLobby(readyList, msg)
			end
		end
	end
	launchInProgress = false
end

local function onCombatPlayerArrived(player: Player)
	local services = getServices()
	if not resolvedTicket then
		local ticket = fetchAuthoritativeTicket(player)
		if not ticket then
			if RunService:IsStudio() then
				-- Local Studio testing inside Combat Place without TeleportData: leave idle for manual testing
				return
			end
			notifyPlayer(player, "INVALID MATCH", "No match ticket found. Returning to Lobby...")
			task.delay(1.5, function()
				MatchTeleportService.ReturnPlayerToLobby(player, "Invalid match ticket.")
			end)
			return
		end
		resolvedTicket = ticket
		arrivalStartedAt = os.clock()
		table.clear(expectedSet)
		for _, uid in ipairs(ticket.ExpectedUserIds) do
			expectedSet[uid] = true
		end
	end

	if not expectedSet[player.UserId] and not RunService:IsStudio() then
		notifyPlayer(player, "PRIVATE MATCH", "This arena is reserved for another party. Returning to Lobby...")
		task.delay(1.5, function()
			MatchTeleportService.ReturnPlayerToLobby(player, "Reserved for another party.")
		end)
		return
	end

	local profile = services.ProfileManager.WaitForProfile(player, 15)
	if not profile or player.Parent ~= Players then
		if player.Parent == Players then
			MatchTeleportService.ReturnPlayerToLobby(player, "Could not load player profile.")
		end
		return
	end

	-- Ensure character is spawned before pivoting onto Command Balcony
	if not player.Character then
		local waited = 0
		while not player.Character and player.Parent == Players and waited < 8 do
			task.wait(0.1)
			waited += 0.1
		end
	end
	if player.Parent ~= Players then
		return
	end

	arrivedReadyPlayers[player.UserId] = player

	if matchLaunched then
		-- Late joiner after party wait timeout: send safely back to Lobby
		notifyPlayer(player, "MATCH ALREADY STARTED", "Your party already entered combat. Returning to Lobby...")
		task.delay(1.5, function()
			MatchTeleportService.ReturnPlayerToLobby(player, "Match already started.")
		end)
		return
	end

	tryLaunchCombatMatch()
end

function MatchTeleportService.StartCombatServerBootstrap(
	onLaunchTower: LaunchTowerCallback,
	onLaunchRaid: LaunchRaidCallback
)
	if not PlaceConfig.IsCombatServer() then
		return
	end
	combatLaunchTower = onLaunchTower
	combatLaunchRaid = onLaunchRaid

	table.insert(activeConnections, Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(onCombatPlayerArrived, player)
	end))
	for _, existing in ipairs(Players:GetPlayers()) do
		task.spawn(onCombatPlayerArrived, existing)
	end

	-- Party arrival deadline & idle safety watchdog
	task.spawn(function()
		local bootTime = os.clock()
		while not matchFinished do
			task.wait(0.5)
			if not matchLaunched and resolvedTicket then
				tryLaunchCombatMatch()
			end
			if not matchLaunched and not RunService:IsStudio() then
				local elapsed = os.clock() - (arrivalStartedAt or bootTime)
				if elapsed >= PlaceConfig.COMBAT_IDLE_SHUTDOWN_SECONDS then
					local remaining = Players:GetPlayers()
					if #remaining > 0 then
						MatchTeleportService.ReturnPartyToLobby(remaining, "Match timed out waiting for players.")
					end
					break
				end
			end
		end
	end)
end

function MatchTeleportService.Init(services: Types.ServiceRegistry)
	servicesRef = services
	notifyEvent = Remotes.GetEvent(Remotes.EventNames.ServerNotification)
end

function MatchTeleportService.Start()
	table.insert(activeConnections, TeleportService.TeleportInitFailed:Connect(function(
		player: Player,
		teleportResult: Enum.TeleportResult,
		errorMessage: string,
		_placeId: number,
		_teleportOptions: TeleportOptions
	)
		warn(string.format(
			"[MatchTeleportService] TeleportInitFailed for %s (%s): %s",
			player.Name,
			tostring(teleportResult),
			tostring(errorMessage)
		))
		teleportingPlayers[player] = nil
		local services = getServices()
		services.ProfileManager.UnfreezeAfterTeleportFailed(player)
		if PlaceConfig.IsCombatServer() then
			notifyPlayer(player, "TELEPORT RETRY", "Return to Lobby failed — retrying...")
			task.delay(2.5, function()
				if player.Parent == Players then
					MatchTeleportService.ReturnPlayerToLobby(player, "Retrying return to Lobby...")
				end
			end)
		else
			notifyPlayer(player, "TELEPORT FAILED", "Could not enter Combat server (" .. tostring(teleportResult.Name) .. "). Please try again.")
		end
	end))

	table.insert(activeConnections, Players.PlayerRemoving:Connect(function(player: Player)
		teleportingPlayers[player] = nil
		arrivedReadyPlayers[player.UserId] = nil
	end))
end

function MatchTeleportService.Destroy()
	for _, conn in ipairs(activeConnections) do
		conn:Disconnect()
	end
	table.clear(activeConnections)
	table.clear(teleportingPlayers)
	table.clear(arrivedReadyPlayers)
end

-- Exposed pure helper for automated unit tests
MatchTeleportService._SanitizeTicket = sanitizeTicket

return MatchTeleportService
