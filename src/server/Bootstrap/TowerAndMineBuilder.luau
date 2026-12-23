--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local VillageBuildUtils = require(script.Parent.VillageBuildUtils)

local TowerAndMineBuilder = {}

local RETURN_LOBBY_DIAMETER = (3.6 * 2) / 0.28 -- 3.6m radius = ~25.714 studs diameter
local PLAZA_CENTER_X = 204
local PLAZA_CENTER_Z = 1740
local PLAZA_RADIUS = 41

local function anchorModelParts(inst: Instance?)
	if not inst then
		return
	end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
end

local function raycastSurface(surfaceTargets: { Instance }, pos: Vector3, offsetY: number?): Vector3
	if #surfaceTargets == 0 then
		return pos
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = surfaceTargets
	local hit = Workspace:Raycast(Vector3.new(pos.X, 600, pos.Z), Vector3.new(0, -800, 0), params)
	if hit then
		return Vector3.new(pos.X, hit.Position.Y + (offsetY or 0), pos.Z)
	end
	return pos
end

local function buildMarsTeleportPlaza(parent: Instance, marsMap: Instance): (Model, number)
	local rc = RaycastParams.new()
	rc.FilterType = Enum.RaycastFilterType.Include
	rc.FilterDescendantsInstances = { marsMap }

	local minY, maxY = math.huge, -math.huge
	for dx = -44, 44, 4 do
		for dz = -44, 44, 4 do
			if dx * dx + dz * dz <= 44 * 44 then
				local h = Workspace:Raycast(Vector3.new(PLAZA_CENTER_X + dx, 600, PLAZA_CENTER_Z + dz), Vector3.new(0, -800, 0), rc)
				if h then
					minY = math.min(minY, h.Position.Y)
					maxY = math.max(maxY, h.Position.Y)
				end
			end
		end
	end
	if maxY == -math.huge then
		minY, maxY = 4, 8
	end

	local topY = maxY + 0.35
	local padThickness = (topY - minY) + 8.0
	local plaza = Instance.new("Model")
	plaza.Name = "MarsTeleportPlaza"

	-- Solid flat circular basalt landing pad sunk deeply into Mars ground (0 gap, no terrain poking through)
	VillageBuildUtils.CreatePart({
		Name = "MarsTeleportPlazaFloor",
		Size = Vector3.new(padThickness, PLAZA_RADIUS * 2, PLAZA_RADIUS * 2),
		CFrame = CFrame.new(PLAZA_CENTER_X, topY - padThickness * 0.5, PLAZA_CENTER_Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(92, 50, 35),
		Material = Enum.Material.Basalt,
		Shape = Enum.PartType.Cylinder,
		Parent = plaza,
	})

	-- Subtle stone ring border flush on the pad surface
	VillageBuildUtils.CreatePart({
		Name = "PlazaTrimFloor",
		Size = Vector3.new(1.0, (PLAZA_RADIUS - 1.2) * 2, (PLAZA_RADIUS - 1.2) * 2),
		CFrame = CFrame.new(PLAZA_CENTER_X, topY - 0.49, PLAZA_CENTER_Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 58, 39),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		Parent = plaza,
	})

	-- 360-degree sloped walkable skirt wedges seamlessly connecting flat top down into curved Mars terrain
	local skirtSegs = 28
	local apronRun = 10.0
	local apronBottom = minY - 3.0
	local apronDrop = topY - apronBottom
	local segWidth = (2 * math.pi * (PLAZA_RADIUS + apronRun * 0.5)) / skirtSegs + 3.0
	for i = 1, skirtSegs do
		local ang = (i - 1) * (2 * math.pi / skirtSegs)
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local midR = PLAZA_RADIUS + apronRun * 0.5 - 2.0
		local midPos = Vector3.new(PLAZA_CENTER_X, apronBottom + apronDrop * 0.5, PLAZA_CENTER_Z) + dir * midR
		-- WedgePart LookVector (-Z) is the thin sloped toe; +Z is the tall vertical back tucked inside the cylinder
		local cf = CFrame.lookAt(midPos, midPos + dir)
		VillageBuildUtils.CreateWedge({
			Name = "ApronSlope_" .. tostring(i),
			Size = Vector3.new(segWidth, apronDrop, apronRun + 2.0),
			CFrame = cf,
			Color = Color3.fromRGB(92, 50, 35),
			Material = Enum.Material.Basalt,
			Parent = plaza,
		})
	end

	-- Single 3.6m-radius (25.714 studs diameter) Return-to-Lobby Teleport Portal flush on the flat plaza
	local returnPos = Vector3.new(220, topY - 0.03, PLAZA_CENTER_Z)
	VillageBuildUtils.CreateGlowingGroundRing({
		Parent = plaza,
		Name = "ReturnLobbyRing",
		Position = returnPos,
		Diameter = RETURN_LOBBY_DIAMETER,
		RingColor = Color3.fromRGB(56, 189, 248),
		Title = "RETURN TO LOBBY",
		Subtitle = "3.6m Portal",
		ActionText = "Return to Lobby",
		StationType = "ReturnLobby",
	})

	plaza.Parent = parent
	return plaza, topY
end

local function buildSingleMineRoom(
	parent: Instance,
	zoneIndex: number,
	zoneCfg: any,
	marsMap: Instance?,
	surfaceTargets: { Instance },
	plazaTopY: number?
)
	local room = Instance.new("Model")
	room.Name = "MineZone_" .. tostring(zoneIndex)

	local spawnPos: Vector3 = zoneCfg.SpawnPosition
	local roomCenter = spawnPos + Vector3.new(0, 0, 24)
	local primaryOre = zoneCfg.Ores[1]
	local accentColor: Color3 = primaryOre.Color

	if not marsMap then
		VillageBuildUtils.CreatePart({
			Name = "CavernFloor",
			Size = Vector3.new(78, 3, 74),
			Position = roomCenter - Vector3.new(0, 2.5, 0),
			Color = Color3.fromRGB(28, 30, 42),
			Material = Enum.Material.Slate,
			Parent = room,
		})

		for _, wallSpec in ipairs({
			{ Name = "WallNorth", Pos = roomCenter + Vector3.new(0, 10, 36), Sz = Vector3.new(78, 22, 4) },
			{ Name = "WallSouth", Pos = roomCenter + Vector3.new(0, 10, -36), Sz = Vector3.new(78, 22, 4) },
			{ Name = "WallWest", Pos = roomCenter + Vector3.new(-38, 10, 0), Sz = Vector3.new(4, 22, 74) },
			{ Name = "WallEast", Pos = roomCenter + Vector3.new(38, 10, 0), Sz = Vector3.new(4, 22, 74) },
		}) do
			VillageBuildUtils.CreatePart({
				Name = wallSpec.Name,
				Size = wallSpec.Sz,
				Position = wallSpec.Pos,
				Color = Color3.fromRGB(36, 38, 52),
				Material = Enum.Material.Rock,
				Parent = room,
			})
		end
	end

	if marsMap and zoneIndex == 1 and plazaTopY then
		-- Torches & Manage ring placed flush on the flat MarsTeleportPlaza
		VillageBuildUtils.BuildTorch(room, "MineTorch_L", Vector3.new(176, plazaTopY - 0.1, 1752), 7.5, accentColor, 34)
		VillageBuildUtils.BuildTorch(room, "MineTorch_R", Vector3.new(202, plazaTopY - 0.1, 1712), 7.5, accentColor, 34)

		VillageBuildUtils.CreateGlowingGroundRing({
			Parent = room,
			Name = "MineManageRing",
			Position = Vector3.new(184, plazaTopY - 0.03, 1718),
			Diameter = 8.5,
			RingColor = accentColor,
			Title = "MINE PANEL",
			ActionText = "Manage Miners",
			StationType = "Mine",
		})
	else
		local torchLPos = if marsMap then raycastSurface(surfaceTargets, spawnPos + Vector3.new(-16, 0, 10), -0.8) else (spawnPos + Vector3.new(-16, -1, 4))
		local torchRPos = if marsMap then raycastSurface(surfaceTargets, spawnPos + Vector3.new(16, 0, 10), -0.8) else (spawnPos + Vector3.new(16, -1, 4))
		VillageBuildUtils.BuildTorch(room, "MineTorch_L", torchLPos, 7.5, accentColor, 34)
		VillageBuildUtils.BuildTorch(room, "MineTorch_R", torchRPos, 7.5, accentColor, 34)

		-- Legacy fallback ReturnLobbyRing only when Mars_Map_500m is not present
		if not marsMap then
			VillageBuildUtils.CreateGlowingGroundRing({
				Parent = room,
				Name = "ReturnLobbyRing",
				Position = spawnPos + Vector3.new(-20, -0.8, 0),
				Diameter = RETURN_LOBBY_DIAMETER,
				RingColor = Color3.fromRGB(56, 189, 248),
				Title = "RETURN TO LOBBY",
				Subtitle = "3.6m Portal",
				ActionText = "Return to Lobby",
				StationType = "ReturnLobby",
			})
		end

		local managePos = if marsMap
			then raycastSurface(surfaceTargets, spawnPos + Vector3.new(-18, 0, -18), 0.0)
			else (spawnPos + Vector3.new(16, -0.8, 0))
		local manageRing = VillageBuildUtils.CreateGlowingGroundRing({
			Parent = room,
			Name = "MineManageRing",
			Position = managePos,
			Diameter = 8.5,
			RingColor = accentColor,
			Title = "MINE PANEL",
			ActionText = "Manage Miners",
			StationType = "Mine",
		})
		if marsMap then
			VillageBuildUtils.CreatePart({
				Name = "PortalPlinth",
				Size = Vector3.new(3.2, 9.2, 9.2),
				CFrame = CFrame.new(managePos.X, managePos.Y - 1.55, managePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(36, 40, 52),
				Material = Enum.Material.Basalt,
				Shape = Enum.PartType.Cylinder,
				Parent = manageRing,
			})
		end
	end

	room.Parent = parent
end

local MINE_EVENT_ASSET_NAMES = { "Meteorite_01", "Meteorite_02", "Meteorite_03", "Meteorite_04", "Meteorite_05", "Moon_Roblox" }

local function storeMineEventAssets(workspace: Workspace)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local eventAssets = (assets :: Instance):FindFirstChild("MineEventAssets")
	if not eventAssets then
		eventAssets = Instance.new("Folder")
		eventAssets.Name = "MineEventAssets"
		eventAssets.Parent = assets
	end
	for _, propName in ipairs(MINE_EVENT_ASSET_NAMES) do
		local found = workspace:FindFirstChild(propName) or (eventAssets :: Instance):FindFirstChild(propName)
		if found then
			local firstMesh: BasePart? = nil
			for _, d in ipairs(found:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					if not firstMesh then
						firstMesh = d
					end
				end
			end
			if found:IsA("Model") and firstMesh then
				found.PrimaryPart = firstMesh
			end
			found.Parent = eventAssets
		end
	end
end

function TowerAndMineBuilder.GetPlazaInfo(): (Vector3, number)
	return Vector3.new(PLAZA_CENTER_X, 0, PLAZA_CENTER_Z), PLAZA_RADIUS
end

function TowerAndMineBuilder.BuildAll(workspace: Workspace)
	local marsMap = workspace:FindFirstChild("Mars_Map_500m")
	anchorModelParts(marsMap)
	storeMineEventAssets(workspace)

	local existing = workspace:FindFirstChild("MineZones")
	if existing then
		existing:Destroy()
	end

	local mineFolder = Instance.new("Folder")
	mineFolder.Name = "MineZones"
	mineFolder.Parent = workspace

	local surfaceTargets: { Instance } = {}
	local plazaTopY: number? = nil
	if marsMap then
		table.insert(surfaceTargets, marsMap)
		local plaza, topY = buildMarsTeleportPlaza(mineFolder, marsMap)
		table.insert(surfaceTargets, plaza)
		plazaTopY = topY
	end

	local mainZoneCfg = GameConfig.Mining.Zones[1]
	if mainZoneCfg then
		buildSingleMineRoom(mineFolder, 1, mainZoneCfg, marsMap, surfaceTargets, plazaTopY)
	end
end

return TowerAndMineBuilder
