--!strict
-- Automated test suite for Dual-Place Combat Server routing, MatchTicket sanitization,
-- and Atelier/Fallback ArenaThemeBuilder fast obstacle reuse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlaceConfig = require(ReplicatedStorage.Shared.PlaceConfig)
local RaidCatalog = require(ReplicatedStorage.Shared.RaidCatalog)
local TowerChapters = require(ReplicatedStorage.Shared.TowerChapters)
local ArenaThemeBuilder = require(script.Parent.Parent.WorldModes.ArenaThemeBuilder)
local MatchTeleportService = require(script.Parent.Parent.WorldModes.MatchTeleportService)

local MatchTeleportTests = {}

function MatchTeleportTests.Run(): number
	local checks = 0
	local function check(ok: boolean, msg: string)
		assert(ok, "MatchTeleportTests FAILED: " .. msg)
		checks += 1
	end

	-- 1. PlaceConfig invariants
	check(PlaceConfig.UNIVERSE_ID == 10779814279, "Unexpected UNIVERSE_ID")
	check(PlaceConfig.LOBBY_PLACE_ID == 134993137906040, "Unexpected LOBBY_PLACE_ID")
	check(PlaceConfig.GetLobbyPlaceId() == 134993137906040, "GetLobbyPlaceId default mismatch")
	check(PlaceConfig.GetServerRole() == "Lobby" or PlaceConfig.GetServerRole() == "Combat", "Invalid server role")

	-- 2. MatchTicket sanitization: Tower
	local towerTkt = MatchTeleportService._SanitizeTicket({
		TicketId = "MT_TEST_01",
		Mode = "Tower",
		HostUserId = 1001,
		ExpectedUserIds = { 1001, 1001 },
		Checkpoint = 11,
		CreatedAt = 1700000000,
	}, 1001)
	check(towerTkt ~= nil, "Valid Tower ticket rejected")
	if towerTkt then
		check(towerTkt.Mode == "Tower", "Tower mode mismatch")
		check(towerTkt.Checkpoint == 11, "Tower checkpoint mismatch")
		check(#towerTkt.ExpectedUserIds == 1, "Duplicate user IDs must deduplicate")
	end

	-- Out-of-bounds Tower checkpoint clamps safely to 1
	local badCpTkt = MatchTeleportService._SanitizeTicket({
		Mode = "Tower",
		HostUserId = 1001,
		Checkpoint = 999,
	}, 1001)
	check(badCpTkt ~= nil and badCpTkt.Checkpoint == 1, "Out-of-range checkpoint must clamp to 1")

	-- 3. MatchTicket sanitization: Co-op Raid + cap at 4 + invalid difficulty fallback
	local raidTkt = MatchTeleportService._SanitizeTicket({
		Mode = "Raid",
		HostUserId = 2001,
		ExpectedUserIds = { 2001, 2002, 2003, 2004, 2005, -5 },
		IsDaily = false,
		RaidId = "AstralRelicCitadel",
		Difficulty = "Extreme", -- Not valid for Normal Raids; must clamp to Normal
	}, 2001)
	check(raidTkt ~= nil, "Valid Raid ticket rejected")
	if raidTkt then
		check(raidTkt.Mode == "Raid", "Raid mode mismatch")
		check(raidTkt.RaidId == "AstralRelicCitadel", "RaidId mismatch")
		check(raidTkt.Difficulty == "Normal", "Invalid Normal Raid difficulty must fallback to Normal")
		check(#raidTkt.ExpectedUserIds == RaidCatalog.MAX_COOP_PLAYERS, "ExpectedUserIds must cap at MAX_COOP_PLAYERS (4)")
	end

	-- Daily Raid ticket resolves authoritative current rotation
	local dailyTkt = MatchTeleportService._SanitizeTicket({
		Mode = "Raid",
		HostUserId = 3001,
		IsDaily = true,
	}, 3001)
	check(dailyTkt ~= nil and dailyTkt.IsDaily == true, "Daily Raid ticket must keep IsDaily = true")

	-- Invalid mode rejected
	local badMode = MatchTeleportService._SanitizeTicket({ Mode = "InvalidMode", HostUserId = 1 }, 1)
	check(badMode == nil, "Invalid Mode must return nil")

	-- 4. ArenaThemeBuilder builds all 13 themes and reuses same-theme arena on floor advance
	local testFolder = Instance.new("Folder")
	testFolder.Name = "__MatchTeleportTestArenas"
	testFolder.Parent = Workspace

	local origin = Vector3.new(0, 500, 0)
	local obsA = { { Row = 2, Col = 4, Kind = "Pillar" } }
	local obsB = { { Row = 3, Col = 5, Kind = "Pillar" }, { Row = 4, Col = 6, Kind = "Pillar" } }

	local m1 = ArenaThemeBuilder.Build(testFolder, "TestTower", origin, "Tower_Ch1_Wastes", obsA)
	local m2 = ArenaThemeBuilder.Build(testFolder, "TestTower", origin, "Tower_Ch1_Wastes", obsB)
	check(m1 == m2, "Same theme + origin must reuse existing arena model and only swap obstacles")
	local obsFolder = m2:FindFirstChild("__Obstacles")
	check(obsFolder ~= nil and #obsFolder:GetChildren() == 6, "Rebuilt obstacles must have 2x3=6 parts")

	local m3 = ArenaThemeBuilder.Build(testFolder, "TestTower", origin, "Tower_Ch2_Harbor", obsA)
	check(m3 ~= m2 and m3:GetAttribute("ArenaTheme") == "Tower_Ch2_Harbor", "Chapter switch must replace arena model")

	-- Verify every Story Chapter & Raid theme ID is recognized
	for _, ch in pairs(TowerChapters.Chapters) do
		local m = ArenaThemeBuilder.Build(testFolder, "ChCheck", origin, ch.ArenaThemeId, obsA)
		check(m:GetAttribute("ArenaTheme") == ch.ArenaThemeId, "Missing chapter theme " .. ch.ArenaThemeId)
	end
	for _, raid in ipairs(RaidCatalog.NormalRaids) do
		local m = ArenaThemeBuilder.Build(testFolder, "RaidCheck", origin, raid.ArenaThemeId, obsA)
		check(m:GetAttribute("ArenaTheme") == raid.ArenaThemeId, "Missing raid theme " .. raid.ArenaThemeId)
	end

	local balconyAtelier = ArenaThemeBuilder.GetBalconySpawnPosition(origin, 0, true)
	local balconyFallback = ArenaThemeBuilder.GetBalconySpawnPosition(origin, 0, false)
	check(balconyAtelier.X < origin.X - 45 and balconyAtelier.Y > origin.Y + 5, "Atelier balcony spawn misaligned")
	check(balconyFallback.X < origin.X - 35 and balconyFallback.Y > origin.Y + 4, "Fallback balcony spawn misaligned")

	-- 5. Blender arena template streaming & cleanup path (mock ServerStorage.BlenderArenaTemplates)
	local ServerStorage = game:GetService("ServerStorage")
	local existingReal = ServerStorage:FindFirstChild("BlenderArenaTemplates")
	if not existingReal then
		local mockRoot = Instance.new("Folder")
		mockRoot.Name = "BlenderArenaTemplates"
		local g = Instance.new("StringValue")
		g.Name = "Grain"
		g.Value = ""
		g.Parent = mockRoot
		local p = Instance.new("StringValue")
		p.Name = "Patina"
		p.Value = ""
		p.Parent = mockRoot
		local mapFolder = Instance.new("Folder")
		mapFolder.Name = "Tower_Ch1_Wastes"
		mapFolder:SetAttribute("Theme", "Tower_Ch1_Wastes")
		mapFolder:SetAttribute("Day", true)
		mapFolder:SetAttribute("Hour", 16.5)
		mapFolder:SetAttribute("Tone", Color3.fromHex("f4b87d"))
		mapFolder:SetAttribute("Order", 1)
		local meshes = Instance.new("Folder")
		meshes.Name = "Meshes"
		meshes.Parent = mapFolder
		local atmos = Instance.new("Folder")
		atmos.Name = "Atmospherics"
		local fl = Instance.new("Part")
		fl.Name = "Floor"
		fl.Anchored = true
		fl.CanCollide = true
		fl.Transparency = 1
		fl.Size = Vector3.new(140, 3, 100)
		fl.CFrame = CFrame.new(0, -1.6, 0)
		fl.Parent = atmos
		atmos.Parent = mapFolder
		mapFolder.Parent = mockRoot
		mockRoot.Parent = ServerStorage

		local okMock, errMock = pcall(function()
			check(ArenaThemeBuilder.HasBlenderTemplates() == true, "HasBlenderTemplates must detect mock folder")
			local bm = ArenaThemeBuilder.Build(testFolder, "BlenderUnitTest", origin, "Tower_Ch1_Wastes", obsA)
			check(bm:GetAttribute("BlenderArena") == true, "Built arena must carry BlenderArena = true")
			local activeRoot = ReplicatedStorage:FindFirstChild("ActiveBlenderArenas")
			check(activeRoot ~= nil and activeRoot:FindFirstChild("BlenderUnitTest") ~= nil, "ActiveBlenderArenas must replicate only active arena bundle")
			ArenaThemeBuilder.Cleanup(testFolder, "BlenderUnitTest")
			check(activeRoot ~= nil and activeRoot:FindFirstChild("BlenderUnitTest") == nil, "Cleanup must remove replicated active arena bundle")
			if activeRoot then
				activeRoot:Destroy()
			end
		end)
		mockRoot:Destroy()
		assert(okMock, tostring(errMock))
	end

	testFolder:Destroy()
	return checks
end

return MatchTeleportTests
