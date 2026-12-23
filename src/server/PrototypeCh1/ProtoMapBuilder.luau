--!strict
-- Season 1 Multi-Floor Environment Builder:
--   Floor 1: "Ngôi Làng Bỏ Hoang" — Ruined Sunset Bandit Village Valley (360° Mountains, Waterfall, River, Footbridge)
--   Floor 2: "Làng Đồng Bằng — Phản Công & Bảo Vệ Làng" — Wide-Open Sunlit Golden Plains (Windmill, Wheat Fields, Living Village, East Siege Catapults)
--   Floor 3: "Đột Kích Doanh Trại Đạo Tặc" — Fiery Crimson Night Bandit Fortress (Palisade Walls, 4 Watchtowers, War-Gate, Command Hall, 4 Burnable Structures)
-- Preserves exact 64x52 Combat Arena & 8x6 GridTiles clearances on every floor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local ProtoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrototypeCh1"):WaitForChild("ProtoConfig"))
local VillageArchKit = require(script.Parent:WaitForChild("VillageArchKit"))

local ProtoMapBuilder = {}
local EDIT_MAPS_FOLDER_NAME = "Season1Maps"
local RUNTIME_TEMPLATES_FOLDER_NAME = "Season1MapTemplates"
local BAKE_Z_SPACING = 520

export type MapHandles = {
	Root: Folder, GridTilesFolder: Folder, DynamicFolder: Folder,
	SupplyTents: { [string]: Model }, TorchStand: Model, TileParts: { [string]: BasePart },
}

local function ensureRuntimeTemplates(): Folder?
	if not RunService:IsRunning() then
		return nil
	end
	local editMaps = Workspace:FindFirstChild(EDIT_MAPS_FOLDER_NAME)
	if editMaps then
		local stale = ServerStorage:FindFirstChild(RUNTIME_TEMPLATES_FOLDER_NAME)
		if stale then
			stale:Destroy()
		end
		editMaps.Name = RUNTIME_TEMPLATES_FOLDER_NAME
		editMaps.Parent = ServerStorage
	end
	local cached = ServerStorage:FindFirstChild(RUNTIME_TEMPLATES_FOLDER_NAME)
	if cached and cached:IsA("Folder") then
		return cached
	end
	return nil
end

local function makePart(props: { Name: string?, Size: Vector3, CFrame: CFrame?, Position: Vector3?, Color: Color3, Material: Enum.Material?, Transparency: number?, Reflectance: number?, CanCollide: boolean?, CastShadow: boolean?, Shape: Enum.PartType?, Parent: Instance? }): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"; p.Size = props.Size
	if props.Shape then p.Shape = props.Shape end
	p.Color = props.Color; p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0; p.Reflectance = props.Reflectance or 0; p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if props.CFrame then p.CFrame = props.CFrame elseif props.Position then p.Position = props.Position end
	if props.Parent then p.Parent = props.Parent end
	return p
end

local function makeWedge(props: { Name: string?, Size: Vector3, CFrame: CFrame, Color: Color3, Material: Enum.Material?, CanCollide: boolean?, CastShadow: boolean?, Parent: Instance? }): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = props.Name or "Wedge"; w.Size = props.Size; w.CFrame = props.CFrame
	w.Color = props.Color; w.Material = props.Material or Enum.Material.SmoothPlastic; w.Anchored = true
	w.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	w.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	w.TopSurface = Enum.SurfaceType.Smooth; w.BottomSurface = Enum.SurfaceType.Smooth
	if props.Parent then w.Parent = props.Parent end
	return w
end

local function buildMountainPeakCluster(parent: Instance, basePos: Vector3, height: number, radius: number, yawDeg: number, idx: number, style: ("Sunset" | "CrimsonNight")?)
	local m = Instance.new("Model"); m.Name = "MountainPeak_" .. tostring(idx); m.Parent = parent
	local cf = CFrame.new(basePos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local isCrimson = (style == "CrimsonNight")
	local mossCol = if isCrimson then Color3.fromRGB(48, 36, 36) else Color3.fromRGB(72, 94, 50)
	local graniteCol = if isCrimson then Color3.fromRGB(56, 44, 46) else Color3.fromRGB(96, 92, 86)
	local slateCol = if isCrimson then Color3.fromRGB(40, 32, 36) else Color3.fromRGB(78, 76, 74)
	local ridgeCol = if isCrimson then Color3.fromRGB(74, 54, 54) else Color3.fromRGB(130, 120, 108)
	local baseMat = if isCrimson then Enum.Material.Basalt else Enum.Material.Grass

	makePart({ Name = "FoothillBase", Size = Vector3.new(radius * 2.15, height * 0.28, radius * 1.95), CFrame = cf * CFrame.new(0, height * 0.12, 0), Color = mossCol, Material = baseMat, CanCollide = true, CastShadow = false, Parent = m })
	makePart({ Name = "GraniteMidA", Size = Vector3.new(radius * 1.55, height * 0.44, radius * 1.45), CFrame = cf * CFrame.new(-radius * 0.14, height * 0.36, radius * 0.1) * CFrame.Angles(math.rad(6), math.rad(28), math.rad(-5)), Color = graniteCol, Material = Enum.Material.Rock, CanCollide = true, CastShadow = false, Parent = m })
	makePart({ Name = "GraniteMidB", Size = Vector3.new(radius * 1.35, height * 0.42, radius * 1.3), CFrame = cf * CFrame.new(radius * 0.24, height * 0.34, -radius * 0.14) * CFrame.Angles(math.rad(-5), math.rad(-34), math.rad(7)), Color = slateCol, Material = Enum.Material.Slate, CanCollide = true, CastShadow = false, Parent = m })
	makePart({ Name = "RidgePeakMain", Size = Vector3.new(radius * 0.90, height * 0.48, radius * 0.86), CFrame = cf * CFrame.new(0, height * 0.66, 0) * CFrame.Angles(math.rad(8), math.rad(42), math.rad(-8)), Color = ridgeCol, Material = Enum.Material.Rock, CanCollide = true, CastShadow = false, Parent = m })
	makeWedge({ Name = "RidgeFacetA", Size = Vector3.new(radius * 0.85, height * 0.38, radius * 0.92), CFrame = cf * CFrame.new(-radius * 0.22, height * 0.78, 0) * CFrame.Angles(0, math.rad(18), 0), Color = ridgeCol, Material = Enum.Material.Rock, CanCollide = true, CastShadow = false, Parent = m })
	makeWedge({ Name = "RidgeFacetB", Size = Vector3.new(radius * 0.72, height * 0.32, radius * 0.78), CFrame = cf * CFrame.new(radius * 0.26, height * 0.62, radius * 0.18) * CFrame.Angles(0, math.rad(-124), 0), Color = graniteCol, Material = Enum.Material.Slate, CanCollide = true, CastShadow = false, Parent = m })
end

-- Gentle low sunlit rolling hills on the far horizon (Floor 2 Open Plains)
local function buildRollingPlainsHill(parent: Instance, basePos: Vector3, height: number, width: number, depth: number, yawDeg: number, idx: number)
	local m = Instance.new("Model"); m.Name = "RollingHill_" .. tostring(idx); m.Parent = parent
	local cf = CFrame.new(basePos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local hillColA = if idx % 2 == 0 then Color3.fromRGB(116, 158, 72) else Color3.fromRGB(104, 148, 66)
	local hillColB = Color3.fromRGB(132, 168, 78)
	makePart({ Name = "HillMoundMain", Shape = Enum.PartType.Ball, Size = Vector3.new(width, height * 1.45, depth), CFrame = cf * CFrame.new(0, -height * 0.18, 0), Color = hillColA, Material = Enum.Material.Grass, CanCollide = false, CastShadow = false, Parent = m })
	makePart({ Name = "HillShoulder", Shape = Enum.PartType.Ball, Size = Vector3.new(width * 0.76, height * 1.15, depth * 0.78), CFrame = cf * CFrame.new(width * 0.26, -height * 0.24, depth * 0.12), Color = hillColB, Material = Enum.Material.Grass, CanCollide = false, CastShadow = false, Parent = m })
end

local function buildInvisiblePerimeterWalls(parent: Instance, origin: Vector3)
	for i, ws in ipairs({
		{ Pos = Vector3.new(0, 18, -108), Size = Vector3.new(240, 40, 4) },
		{ Pos = Vector3.new(0, 18, 108), Size = Vector3.new(240, 40, 4) },
		{ Pos = Vector3.new(-116, 18, 0), Size = Vector3.new(4, 40, 224) },
		{ Pos = Vector3.new(116, 18, 0), Size = Vector3.new(4, 40, 224) },
	}) do
		makePart({ Name = "PerimeterWall_" .. tostring(i), Size = ws.Size, Position = origin + ws.Pos, Color = Color3.new(0, 0, 0), Transparency = 1, CanCollide = true, CastShadow = false, Parent = parent })
	end
end

local function buildRiverAndBridge(parent: Instance, origin: Vector3)
	local riverF = Instance.new("Folder"); riverF.Name = "ScenicRiverAndWaterfall"; riverF.Parent = parent
	local riverCenterX, riverLen, channelHalfW = -68, 228, 10
	makePart({ Name = "RiverChannelBed", Size = Vector3.new(channelHalfW * 2 + 12, 1.4, riverLen), Position = origin + Vector3.new(riverCenterX, -4.1, 0), Color = Color3.fromRGB(168, 152, 114), Material = Enum.Material.Sand, CanCollide = true, CastShadow = false, Parent = riverF })
	makeWedge({ Name = "RiverShoreRamp_West", Size = Vector3.new(riverLen, 3.25, 6.2), CFrame = CFrame.new(origin + Vector3.new(riverCenterX - channelHalfW + 2.9, -1.86, 0)) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(178, 160, 118), Material = Enum.Material.Sand, CanCollide = true, Parent = riverF })
	makeWedge({ Name = "RiverShoreRamp_East", Size = Vector3.new(riverLen, 3.25, 6.2), CFrame = CFrame.new(origin + Vector3.new(riverCenterX + channelHalfW - 2.9, -1.86, 0)) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(178, 160, 118), Material = Enum.Material.Sand, CanCollide = true, Parent = riverF })
	for _, side in ipairs({ -1, 1 }) do
		makePart({ Name = "ShoreGrassLip_" .. tostring(side), Size = Vector3.new(3.2, 0.45, riverLen), Position = origin + Vector3.new(riverCenterX + side * (channelHalfW + 0.6), -0.34, 0), Color = Color3.fromRGB(82, 104, 52), Material = Enum.Material.Grass, CanCollide = true, Parent = riverF })
	end
	makePart({ Name = "RiverDeepWaterTint", Size = Vector3.new(channelHalfW * 2 - 1.5, 1.4, riverLen), Position = origin + Vector3.new(riverCenterX, -1.6, 0), Color = Color3.fromRGB(28, 108, 184), Material = Enum.Material.SmoothPlastic, Transparency = 0.25, CanCollide = false, CastShadow = false, Parent = riverF })
	makePart({ Name = "RiverGlassWaterSurface", Size = Vector3.new(channelHalfW * 2 + 0.8, 0.5, riverLen), Position = origin + Vector3.new(riverCenterX, -0.60, 0), Color = Color3.fromRGB(46, 178, 224), Material = Enum.Material.Glass, Transparency = 0.22, Reflectance = 0.22, CanCollide = false, CastShadow = false, Parent = riverF })

	for idx, zOff in ipairs({ -74, -56, -38, -22, -12, 12, 24, 42, 60, 78 }) do
		for _, side in ipairs({ -1, 1 }) do
			local bx = riverCenterX + side * (channelHalfW - 0.5)
			makePart({ Name = "ShoreBoulder", Size = Vector3.new(2.8, 1.9, 2.6), CFrame = CFrame.new(origin + Vector3.new(bx, -0.35, zOff)) * CFrame.Angles(0, math.rad(idx * 41), 0), Color = Color3.fromRGB(104, 102, 96), Material = Enum.Material.Cobblestone, CanCollide = true, CastShadow = false, Parent = riverF })
			makePart({ Name = "ShoreFoam", Size = Vector3.new(0.85, 0.08, 4.6), Position = origin + Vector3.new(bx - side * 1.25, -0.33, zOff), Color = Color3.fromRGB(218, 244, 255), Transparency = 0.35, CanCollide = false, CastShadow = false, Parent = riverF })
		end
	end

	local wfModel = Instance.new("Model"); wfModel.Name = "CliffWaterfall"; wfModel.Parent = riverF
	local poolPos = origin + Vector3.new(riverCenterX, -0.35, -82); local wfOrigin = origin + Vector3.new(riverCenterX, 0, -104)
	local aqCF = CFrame.lookAt(wfOrigin, Vector3.new(poolPos.X, 0, poolPos.Z))
	local stoneDark = Color3.fromRGB(84, 82, 78); local stoneMid = Color3.fromRGB(106, 102, 96)
	for _, side in ipairs({ -1, 1 }) do
		makePart({ Name = "WaterfallPier", Size = Vector3.new(8.5, 42, 14), CFrame = aqCF * CFrame.new(side * 9.5, 20, 2.5), Color = stoneDark, Material = Enum.Material.Rock, CanCollide = true, Parent = wfModel })
	end
	makePart({ Name = "WaterfallCliffBack", Size = Vector3.new(18, 44, 6), CFrame = aqCF * CFrame.new(0, 21, 3.5), Color = Color3.fromRGB(36, 40, 46), Material = Enum.Material.Slate, CanCollide = true, Parent = wfModel })
	makePart({ Name = "SluiceLipHigh", Size = Vector3.new(11.0, 14, 7.5), CFrame = aqCF * CFrame.new(0, 22, -1.5), Color = stoneMid, Material = Enum.Material.Cobblestone, CanCollide = true, Parent = wfModel })
	makePart({ Name = "SluiceLipMid", Size = Vector3.new(12.0, 11, 7.5), CFrame = aqCF * CFrame.new(0, 12, -7.0), Color = stoneDark, Material = Enum.Material.Slate, CanCollide = true, Parent = wfModel })
	makePart({ Name = "SluiceLipLow", Size = Vector3.new(12.6, 6.5, 7.5), CFrame = aqCF * CFrame.new(0, 4.0, -12.6), Color = stoneMid, Material = Enum.Material.Cobblestone, CanCollide = true, Parent = wfModel })

	for idx, wd in ipairs({
		{ Pos = (aqCF * CFrame.new(0, 30.0, -4.6)).Position, Size = Vector3.new(9.2, 14.5, 1.4), Tilt = math.rad(-12) },
		{ Pos = (aqCF * CFrame.new(0, 19.2, -9.4)).Position, Size = Vector3.new(9.8, 13.5, 1.4), Tilt = math.rad(-13) },
		{ Pos = (aqCF * CFrame.new(0, 9.6, -14.8)).Position, Size = Vector3.new(10.4, 11.2, 1.4), Tilt = math.rad(-14) },
		{ Pos = (aqCF * CFrame.new(0, 3.6, -19.2)).Position, Size = Vector3.new(11.0, 8.0, 1.5), Tilt = math.rad(-14) },
	}) do
		local baseDropCF = CFrame.lookAt(wd.Pos, Vector3.new(poolPos.X, wd.Pos.Y, poolPos.Z))
		local sheet = makePart({ Name = "CascadeWater_" .. tostring(idx), Size = wd.Size, CFrame = baseDropCF * CFrame.Angles(wd.Tilt, 0, 0), Color = Color3.fromRGB(52, 152, 236), Material = Enum.Material.Glass, Transparency = 0.16, Reflectance = 0.18, CanCollide = false, CastShadow = false, Parent = wfModel })
		makePart({ Name = "FoamStreak_" .. tostring(idx), Size = Vector3.new(wd.Size.X * 0.42, wd.Size.Y * 0.94, 0.32), CFrame = sheet.CFrame * CFrame.new(0, 0, -0.52), Color = Color3.fromRGB(214, 242, 255), Transparency = 0.28, CanCollide = false, CastShadow = false, Parent = wfModel })
		makePart({ Name = "LipFoam_" .. tostring(idx), Size = Vector3.new(wd.Size.X + 0.5, 0.85, 1.4), CFrame = CFrame.lookAt(wd.Pos + Vector3.new(0, wd.Size.Y * 0.44, 0), Vector3.new(poolPos.X, wd.Pos.Y + wd.Size.Y * 0.44, poolPos.Z)), Color = Color3.fromRGB(224, 246, 255), Transparency = 0.20, CanCollide = false, CastShadow = false, Parent = wfModel })
		local mistPt = makePart({ Name = "SplashMist_" .. tostring(idx), Size = Vector3.new(wd.Size.X, 1.0, 2.4), CFrame = baseDropCF * CFrame.new(0, -wd.Size.Y * 0.45, -1.4), Color = Color3.fromRGB(230, 245, 255), Transparency = 1, CanCollide = false, CastShadow = false, Parent = wfModel })
		local mist = Instance.new("ParticleEmitter"); mist.Color = ColorSequence.new(Color3.fromRGB(220, 244, 255)); mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 3.8) }); mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }); mist.Lifetime = NumberRange.new(0.8, 1.6); mist.Rate = 18; mist.Speed = NumberRange.new(2, 5); mist.SpreadAngle = Vector2.new(40, 40); mist.Parent = mistPt
	end
	makePart({ Name = "SplashPoolRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 18.5, 18.5), CFrame = CFrame.new(poolPos + Vector3.new(0, -0.55, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = stoneMid, Material = Enum.Material.Cobblestone, CanCollide = true, Parent = wfModel })
	makePart({ Name = "SplashPoolWater", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.65, 16.0, 16.0), CFrame = CFrame.new(poolPos + Vector3.new(0, -0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(36, 122, 204), Material = Enum.Material.Glass, Transparency = 0.16, Reflectance = 0.20, CanCollide = false, CastShadow = false, Parent = wfModel })

	local br = Instance.new("Model"); br.Name = "WoodenFootbridge"; br.Parent = riverF
	local bOrigin = origin + Vector3.new(riverCenterX, 0, 0); local wood = Color3.fromRGB(108, 74, 44); local darkWood = Color3.fromRGB(74, 50, 32)
	for _, xSide in ipairs({ -1, 1 }) do
		makePart({ Name = "BridgeAbutment", Size = Vector3.new(3.8, 4.4, 12.6), Position = bOrigin + Vector3.new(xSide * 10.6, -1.2, 0), Color = stoneMid, Material = Enum.Material.Cobblestone, CanCollide = true, Parent = br })
		makePart({ Name = "BridgePier", Size = Vector3.new(2.2, 4.8, 11.4), Position = bOrigin + Vector3.new(xSide * 5.2, -1.6, 0), Color = stoneDark, Material = Enum.Material.Cobblestone, CanCollide = true, Parent = br })
		makePart({ Name = "PierFoam", Size = Vector3.new(3.0, 0.1, 12.4), Position = bOrigin + Vector3.new(xSide * 5.2, -0.32, 0), Color = Color3.fromRGB(218, 244, 255), Transparency = 0.35, CanCollide = false, CastShadow = false, Parent = br })
	end
	for pi = -5, 5 do
		local t = pi / 5; local archY = 1.65 - (t * t) * 1.15
		makePart({ Name = "BridgePlank", Size = Vector3.new(2.25, 0.48, 11.4), CFrame = CFrame.new(bOrigin + Vector3.new(pi * 2.1, archY, 0)) * CFrame.Angles(0, 0, math.rad(-t * 14)), Color = if pi % 2 == 0 then wood else Color3.fromRGB(98, 68, 40), Material = Enum.Material.WoodPlanks, CanCollide = true, Parent = br })
	end
	for _, zS in ipairs({ -1, 1 }) do
		for _, xO in ipairs({ -9.6, -4.8, 0, 4.8, 9.6 }) do
			local t = xO / 9.6; local py = 1.65 - (t * t) * 1.15
			makePart({ Name = "BridgePost", Size = Vector3.new(0.58, 3.3, 0.58), Position = bOrigin + Vector3.new(xO, py + 1.55, zS * 5.4), Color = darkWood, Material = Enum.Material.Wood, CanCollide = true, Parent = br })
		end
		makePart({ Name = "RailL", Size = Vector3.new(10.6, 0.38, 0.42), CFrame = CFrame.new(bOrigin + Vector3.new(-4.9, 3.55, zS * 5.4)) * CFrame.Angles(0, 0, math.rad(8)), Color = wood, Material = Enum.Material.Wood, CanCollide = true, Parent = br })
		makePart({ Name = "RailR", Size = Vector3.new(10.6, 0.38, 0.42), CFrame = CFrame.new(bOrigin + Vector3.new(4.9, 3.55, zS * 5.4)) * CFrame.Angles(0, 0, math.rad(-8)), Color = wood, Material = Enum.Material.Wood, CanCollide = true, Parent = br })
		-- Hanging warm wrought-iron bridge lanterns on bridge end posts
		for _, xEnd in ipairs({ -9.6, 9.6 }) do
			local postTop = bOrigin + Vector3.new(xEnd, 3.85, zS * 5.4)
			makePart({ Name = "BridgeLanternMast", Size = Vector3.new(0.28, 2.2, 0.28), Position = postTop + Vector3.new(0, 1.0, 0), Color = darkWood, Material = Enum.Material.Wood, CanCollide = true, CastShadow = false, Parent = br })
			makePart({ Name = "BridgeLanternArm", Size = Vector3.new(0.16, 0.16, 1.15), Position = postTop + Vector3.new(0, 1.95, -zS * 0.55), Color = Color3.fromRGB(40, 42, 48), Material = Enum.Material.Metal, CanCollide = true, CastShadow = false, Parent = br })
			local lGlass = makePart({ Name = "BridgeLanternGlow", Size = Vector3.new(0.54, 0.72, 0.54), Position = postTop + Vector3.new(0, 1.42, -zS * 1.02), Color = Color3.fromRGB(255, 198, 108), Material = Enum.Material.Neon, Transparency = 0.08, CanCollide = false, CastShadow = false, Parent = br })
			local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 186, 102); pl.Brightness = 1.25; pl.Range = 16; pl.Shadows = false; pl.Parent = lGlass
		end
	end
end

local function buildGridTiles(root: Folder): (Folder, { [string]: BasePart })
	local gf = Instance.new("Folder"); gf.Name = "GridTiles"; gf.Parent = root
	local tiles: { [string]: BasePart } = {}
	for col = 1, ProtoConfig.GRID_COLS do
		local zone = ProtoConfig.GetCellZone(col); local zCol = ProtoConfig.GetZoneColor(zone)
		for row = 1, ProtoConfig.GRID_ROWS do
			local cPos = ProtoConfig.CellToWorld(col, row)
			local t = makePart({ Name = string.format("Tile_%d_%d", col, row), Size = ProtoConfig.TILE_SIZE, Position = cPos - Vector3.new(0, 0.48, 0), Color = Color3.fromRGB(28, 24, 22), Material = Enum.Material.SmoothPlastic, Transparency = 0.72, CanCollide = false, CastShadow = false, Parent = gf })
			t:SetAttribute("GridCol", col); t:SetAttribute("GridRow", row); t:SetAttribute("Zone", zone)
			local sb = Instance.new("SelectionBox"); sb.Adornee = t; sb.Color3 = zCol; sb.LineThickness = 0.035; sb.SurfaceTransparency = 0.94; sb.SurfaceColor3 = zCol; sb.Parent = t
			tiles[ProtoConfig.CellKey(col, row)] = t
		end
	end
	return gf, tiles
end

local function buildArenaCurbs(parent: Instance, origin: Vector3, curbCol: Color3, material: Enum.Material, withIronSpikes: boolean)
	local hw, hd = ProtoConfig.ARENA_WIDTH * 0.5, ProtoConfig.ARENA_DEPTH * 0.5
	makePart({ Name = "ArenaCurbN", Size = Vector3.new(ProtoConfig.ARENA_WIDTH + 2.4, 0.24, 1.4), Position = origin + Vector3.new(0, -0.10, -hd - 0.5), Color = curbCol, Material = material, CanCollide = false, CastShadow = false, Parent = parent })
	makePart({ Name = "ArenaCurbS", Size = Vector3.new(ProtoConfig.ARENA_WIDTH + 2.4, 0.24, 1.4), Position = origin + Vector3.new(0, -0.10, hd + 0.5), Color = curbCol, Material = material, CanCollide = false, CastShadow = false, Parent = parent })
	makePart({ Name = "ArenaCurbW", Size = Vector3.new(1.4, 0.24, ProtoConfig.ARENA_DEPTH + 1.0), Position = origin + Vector3.new(-hw - 0.5, -0.10, 0), Color = curbCol, Material = material, CanCollide = false, CastShadow = false, Parent = parent })
	makePart({ Name = "ArenaCurbE", Size = Vector3.new(1.4, 0.24, ProtoConfig.ARENA_DEPTH + 1.0), Position = origin + Vector3.new(hw + 0.5, -0.10, 0), Color = curbCol, Material = material, CanCollide = false, CastShadow = false, Parent = parent })
	if withIronSpikes then
		local iron = Color3.fromRGB(48, 44, 48)
		for _, sx in ipairs({ -22, -10, 10, 22 }) do
			for _, sz in ipairs({ -hd - 0.8, hd + 0.8 }) do
				makePart({ Name = "CurbSpikeStud", Size = Vector3.new(0.45, 0.9, 0.45), CFrame = CFrame.new(origin + Vector3.new(sx, 0.35, sz)) * CFrame.Angles(0, math.rad(45), 0), Color = iron, Material = Enum.Material.Metal, CanCollide = true, CastShadow = false, Parent = parent })
			end
		end
		for _, sz in ipairs({ -16, 16 }) do
			for _, sx in ipairs({ -hw - 0.8, hw + 0.8 }) do
				makePart({ Name = "CurbSpikeStud", Size = Vector3.new(0.45, 0.9, 0.45), CFrame = CFrame.new(origin + Vector3.new(sx, 0.35, sz)) * CFrame.Angles(0, math.rad(45), 0), Color = iron, Material = Enum.Material.Metal, CanCollide = true, CastShadow = false, Parent = parent })
			end
		end
	end
end

local function addAmbientMotes(parent: Instance, origin: Vector3, mode: "SunsetDust" | "SunlitPollen" | "CrimsonEmbers")
	local zones = {
		{ Pos = Vector3.new(-28, 12, -18), Size = Vector3.new(56, 8, 44) },
		{ Pos = Vector3.new(26, 12, 16), Size = Vector3.new(56, 8, 44) },
		{ Pos = Vector3.new(0, 10, 0), Size = Vector3.new(64, 6, 52) },
	}
	for zi, z in ipairs(zones) do
		local host = makePart({
			Name = "AmbientMotes_" .. mode .. "_" .. tostring(zi),
			Size = z.Size,
			Position = origin + z.Pos,
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
		host.CanQuery = false
		host.CanTouch = false

		local pe = Instance.new("ParticleEmitter")
		pe.Name = "AmbientEmitter_" .. mode
		if mode == "SunsetDust" then
			pe.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 162)),
				ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 188, 96)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 152, 74)),
			})
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(0.5, 0.24), NumberSequenceKeypoint.new(1, 0.04) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.25, 0.25), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(5, 8)
			pe.Rate = 6
			pe.Speed = NumberRange.new(0.4, 1.0)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Acceleration = Vector3.new(0.45, -0.15, 0.2)
			pe.LightEmission = 0.65
		elseif mode == "SunlitPollen" then
			pe.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 186)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 212, 226)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 138)),
			})
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(0.6, 0.22), NumberSequenceKeypoint.new(1, 0.05) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.2, 0.18), NumberSequenceKeypoint.new(0.85, 0.28), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(5, 8)
			pe.Rate = 6
			pe.Speed = NumberRange.new(0.5, 1.2)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Acceleration = Vector3.new(0.75, -0.35, 0.25)
			pe.RotSpeed = NumberRange.new(-70, 70)
			pe.LightEmission = 0.45
		else
			pe.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 128)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 98, 28)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(186, 24, 24)),
			})
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(0.6, 0.18), NumberSequenceKeypoint.new(1, 0.04) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.2, 0.08), NumberSequenceKeypoint.new(0.8, 0.25), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(3.5, 6.0)
			pe.Rate = 11
			pe.Speed = NumberRange.new(1.4, 3.0)
			pe.SpreadAngle = Vector2.new(60, 60)
			pe.Acceleration = Vector3.new(0.75, 1.45, -0.35)
			pe.LightEmission = 0.95
		end
		pe.Parent = host
	end
end

local function isDescendantOfNamed(inst: Instance, stopRoot: Instance, targetName: string): boolean
	local cur: Instance? = inst.Parent
	while cur and cur ~= stopRoot do
		if cur.Name == targetName then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function hasPrefix(str: string, prefix: string): boolean
	return string.sub(str, 1, #prefix) == prefix
end

local function isSolidTreeStructureName(name: string): boolean
	return string.find(name, "Trunk", 1, true) ~= nil
		or string.find(name, "Root", 1, true) ~= nil
		or string.find(name, "Limb", 1, true) ~= nil
		or string.find(name, "Branch", 1, true) ~= nil
		or string.find(name, "Twig", 1, true) ~= nil
		or string.find(name, "MossStone", 1, true) ~= nil
end

local function isFoliagePartName(name: string): boolean
	if isSolidTreeStructureName(name) then
		return false
	end
	return hasPrefix(name, "Canopy")
		or hasPrefix(name, "Foliage")
		or hasPrefix(name, "Bough")
		or hasPrefix(name, "Leaf")
		or hasPrefix(name, "OakLeaf")
		or hasPrefix(name, "OakCanopy")
		or hasPrefix(name, "Blossom")
		or hasPrefix(name, "Petal")
end

local function enforceSolidWorldCollisions(root: Instance)
	local baseY = ProtoConfig.MAP_ORIGIN.Y
	for _, desc in ipairs(root:GetDescendants()) do
		if not desc:IsA("BasePart") then
			continue
		end

		local name = desc.Name
		-- Studio editability: unlock all map parts except MapOriginAnchor
		desc.Locked = (name == "MapOriginAnchor")

		-- Strict non-physical allowlist:
		local nonPhysical = false
		local keepQuery = false

		if isDescendantOfNamed(desc, root, "GridTiles")
			or isDescendantOfNamed(desc, root, "DynamicEntities")
		then
			nonPhysical = true
			keepQuery = true
		elseif name == "PlayerSpawnPad" or name == "MapOriginAnchor" then
			nonPhysical = true
		elseif name == "BurnStructurePrompt"
			or desc:FindFirstChild("BurnStructurePrompt") ~= nil
			or desc:FindFirstChildOfClass("ProximityPrompt") ~= nil
		then
			nonPhysical = true
			keepQuery = true
		elseif desc.Transparency >= 0.98 then
			if hasPrefix(name, "PerimeterWall_") then
				nonPhysical = false
			else
				nonPhysical = true
				keepQuery = desc.CanQuery
			end
		elseif desc:FindFirstChildOfClass("ParticleEmitter") ~= nil
			or desc:FindFirstChildOfClass("Fire") ~= nil
			or desc:FindFirstChildOfClass("Smoke") ~= nil
			or desc:FindFirstChildOfClass("Sparkles") ~= nil
		then
			nonPhysical = true
		elseif (desc.Material == Enum.Material.Glass and string.find(name, "Water", 1, true) ~= nil)
			or name == "RiverDeepWaterTint"
			or string.find(name, "Foam", 1, true) ~= nil
		then
			nonPhysical = true
		elseif hasPrefix(name, "SailSpar")
			or hasPrefix(name, "SailCanvas")
			or hasPrefix(name, "SailCross")
			or name == "SailHub"
		then
			nonPhysical = true
		elseif isDescendantOfNamed(desc, root, "FestivalBunting")
			or hasPrefix(name, "Pennant_")
			or hasPrefix(name, "BuntingRope_")
		then
			nonPhysical = true
		elseif isFoliagePartName(name) then
			nonPhysical = true
		elseif isDescendantOfNamed(desc, root, "OrganicForest")
			and not isSolidTreeStructureName(name)
			and (desc.Position.Y - baseY) > 7
		then
			nonPhysical = true
		end

		if nonPhysical then
			desc.CanCollide = false
			desc.CanQuery = keepQuery
		else
			desc.CanCollide = true
			desc.CanQuery = true
		end
	end
end

local function buildRaidTorchRack(parent: Instance, pos: Vector3)
	local rack = Instance.new("Model"); rack.Name = "RaidTorchRack"; rack.Parent = parent
	local darkWood = Color3.fromRGB(64, 44, 28); local iron = Color3.fromRGB(54, 52, 58)
	makePart({ Name = "RackBase", Size = Vector3.new(3.2, 0.7, 2.2), Position = pos + Vector3.new(0, 0.35, 0), Color = Color3.fromRGB(78, 72, 68), Material = Enum.Material.Cobblestone, CanCollide = true, Parent = rack })
	makePart({ Name = "RackPostL", Size = Vector3.new(0.42, 3.6, 0.42), Position = pos + Vector3.new(-1.1, 2.2, 0), Color = darkWood, Material = Enum.Material.Wood, CanCollide = false, Parent = rack })
	makePart({ Name = "RackPostR", Size = Vector3.new(0.42, 3.6, 0.42), Position = pos + Vector3.new(1.1, 2.2, 0), Color = darkWood, Material = Enum.Material.Wood, CanCollide = false, Parent = rack })
	makePart({ Name = "RackBar", Size = Vector3.new(2.8, 0.34, 0.34), Position = pos + Vector3.new(0, 3.1, 0), Color = iron, Material = Enum.Material.Metal, CanCollide = false, Parent = rack })
	for ti = -1, 1 do
		makePart({ Name = "TorchStick_" .. tostring(ti + 2), Size = Vector3.new(0.24, 2.4, 0.24), CFrame = CFrame.new(pos + Vector3.new(ti * 0.72, 2.8, 0)) * CFrame.Angles(math.rad(-14), 0, 0), Color = darkWood, Material = Enum.Material.Wood, CanCollide = false, Parent = rack })
		local tip = makePart({ Name = "TorchFlame_" .. tostring(ti + 2), Shape = Enum.PartType.Ball, Size = Vector3.new(0.65, 0.65, 0.65), Position = pos + Vector3.new(ti * 0.72, 4.15, -0.32), Color = Color3.fromRGB(255, 138, 36), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = rack })
		if ti == 0 then
			local f = Instance.new("Fire"); f.Size = 3.6; f.Heat = 6; f.Color = Color3.fromRGB(255, 152, 42); f.SecondaryColor = Color3.fromRGB(230, 48, 20); f.Parent = tip
			local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 146, 52); pl.Brightness = 2.4; pl.Range = 22; pl.Shadows = false; pl.Parent = tip
		end
	end
end

local function collectBurnableStructures(root: Instance): { [string]: Model }
	local supplyTents: { [string]: Model } = {}
	local validSpecIds: { [string]: boolean } = {}
	if type(ProtoConfig.FLOOR3_BURN_STRUCTURES) == "table" then
		for _, spec in ipairs(ProtoConfig.FLOOR3_BURN_STRUCTURES) do
			if type(spec.Id) == "string" then
				validSpecIds[spec.Id] = true
			end
		end
	end

	local function registerCandidate(inst: Instance)
		if not inst:IsA("Model") then return end
		local attrId = inst:GetAttribute("BurnStructureId")
		if type(attrId) == "string" and attrId ~= "" then
			supplyTents[attrId] = inst
			return
		end
		if validSpecIds[inst.Name] then
			supplyTents[inst.Name] = inst
			return
		end
		for specId in pairs(validSpecIds) do
			if inst.Name == ("BurnStructure_" .. specId) then
				supplyTents[specId] = inst
				return
			end
		end
	end

	local burnFolder = root:FindFirstChild("BurnableBanditStructures", true)
	if burnFolder then
		for _, child in ipairs(burnFolder:GetChildren()) do
			registerCandidate(child)
		end
	end
	for _, desc in ipairs(root:GetDescendants()) do
		registerCandidate(desc)
	end
	return supplyTents
end

function ProtoMapBuilder.BuildMap(floorNum: number?, forceProcedural: boolean?): MapHandles
	local floor = floorNum or 1
	local existing = Workspace:FindFirstChild(ProtoConfig.WORKSPACE_FOLDER)
	if existing then existing:Destroy() end

	if not forceProcedural and RunService:IsRunning() then
		local templates = ensureRuntimeTemplates()
		local tmpl = if templates then templates:FindFirstChild("Season1_Floor" .. tostring(floor)) else nil
		if tmpl and tmpl:IsA("Model") then
			local cloned = tmpl:Clone()
			if not cloned.PrimaryPart then
				local anchorPart = cloned:FindFirstChild("MapOriginAnchor")
				if anchorPart and anchorPart:IsA("BasePart") then
					cloned.PrimaryPart = anchorPart
				end
			end
			cloned:PivotTo(CFrame.new(ProtoConfig.MAP_ORIGIN))

			local root = Instance.new("Folder")
			root.Name = ProtoConfig.WORKSPACE_FOLDER
			root:SetAttribute("FloorNum", floor)
			root:SetAttribute("LoadedFromStudioTemplate", true)
			root.Parent = Workspace

			for _, removeName in ipairs({ "GridTiles", "DynamicEntities", "MapOriginAnchor" }) do
				local stale = cloned:FindFirstChild(removeName)
				if stale then stale:Destroy() end
			end
			for _, child in ipairs(cloned:GetChildren()) do
				child.Parent = root
			end
			cloned:Destroy()

			local gridFolder, tileParts = buildGridTiles(root)
			local dynamicFolder = Instance.new("Folder")
			dynamicFolder.Name = "DynamicEntities"
			dynamicFolder.Parent = root

			local foundTorch = root:FindFirstChild("TorchStand", true)
			local torchStand: Model
			if foundTorch and foundTorch:IsA("Model") then
				torchStand = foundTorch
			else
				torchStand = Instance.new("Model")
				torchStand.Name = "TorchStand"
				torchStand.Parent = root:FindFirstChild("VillageEnvironment") or root
			end

			local supplyTents = collectBurnableStructures(root)
			enforceSolidWorldCollisions(root)
			return {
				Root = root,
				GridTilesFolder = gridFolder,
				DynamicFolder = dynamicFolder,
				SupplyTents = supplyTents,
				TorchStand = torchStand,
				TileParts = tileParts,
			}
		end
	end

	local root = Instance.new("Folder"); root.Name = ProtoConfig.WORKSPACE_FOLDER; root:SetAttribute("FloorNum", floor); root.Parent = Workspace
	local origin = ProtoConfig.MAP_ORIGIN

	local groundFolder = Instance.new("Folder"); groundFolder.Name = "GroundAndRoad"; groundFolder.Parent = root
	local envF = Instance.new("Folder"); envF.Name = "VillageEnvironment"; envF.Parent = root
	local propsF = Instance.new("Folder"); propsF.Name = "VillageProps"; propsF.Parent = envF
	local forestF = Instance.new("Folder"); forestF.Name = "OrganicForest"; forestF.Parent = envF
	local supplyTents: { [string]: Model } = {}

	-- Always build exact 8x6 tactical grid & player spawn pad
	makePart({ Name = "PlayerSpawnPad", Size = Vector3.new(6.5, 0.12, 6.5), Position = origin + Vector3.new(-26, 0.02, 21), Color = if floor == 3 then Color3.fromRGB(255, 142, 54) else Color3.fromRGB(82, 214, 240), Material = Enum.Material.SmoothPlastic, Transparency = 0.25, CanCollide = false, CastShadow = false, Parent = groundFolder })
	local gridFolder, tileParts = buildGridTiles(root)
	local torchStand = Instance.new("Model"); torchStand.Name = "TorchStand"; torchStand.Parent = envF

	if floor == 2 then
		-- =====================================================================
		-- FLOOR 2: WIDE-OPEN SUNLIT GOLDEN PLAINS VILLAGE ("LÀNG ĐỒNG BẰNG")
		-- Zero mountain ring, zero waterfall — open sky, rolling hills, windmill & wheat!
		-- =====================================================================
		makePart({ Name = "PlainsMeadowGround", Size = Vector3.new(380, 4, 380), Position = origin + Vector3.new(0, -2.25, 0), Color = Color3.fromRGB(108, 152, 68), Material = Enum.Material.Grass, CanCollide = true, Parent = groundFolder })
		for pi, patch in ipairs({
			{ Pos = Vector3.new(-68, -0.22, -62), Size = Vector3.new(44, 0.08, 36), Col = Color3.fromRGB(132, 174, 78) },
			{ Pos = Vector3.new(64, -0.22, -58), Size = Vector3.new(42, 0.08, 34), Col = Color3.fromRGB(146, 180, 82) },
			{ Pos = Vector3.new(-74, -0.22, 56), Size = Vector3.new(40, 0.08, 38), Col = Color3.fromRGB(126, 168, 76) },
			{ Pos = Vector3.new(68, -0.22, 54), Size = Vector3.new(46, 0.08, 36), Col = Color3.fromRGB(138, 176, 80) },
			{ Pos = Vector3.new(0, -0.22, -88), Size = Vector3.new(58, 0.08, 30), Col = Color3.fromRGB(152, 184, 86) },
			{ Pos = Vector3.new(0, -0.22, 86), Size = Vector3.new(54, 0.08, 30), Col = Color3.fromRGB(128, 170, 76) },
		}) do
			makePart({ Name = "SunlitMeadowPatch_" .. tostring(pi), Size = patch.Size, Position = origin + patch.Pos, Color = patch.Col, Material = Enum.Material.Grass, CanCollide = false, CastShadow = false, Parent = groundFolder })
		end

		-- Far distant low gentle rolling green horizon hills (r = 170..215, height = 18..34)
		local hillsF = Instance.new("Folder"); hillsF.Name = "DistantRollingHills"; hillsF.Parent = groundFolder
		for i = 1, 18 do
			local ang = (i / 18) * math.pi * 2
			local r = 170 + (i % 4) * 14
			local h = 18 + ((i * 7) % 16)
			buildRollingPlainsHill(hillsF, origin + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r), h, 56 + (i % 3) * 14, 48 + (i % 2) * 12, i * 24, i)
		end
		buildInvisiblePerimeterWalls(hillsF, origin)

		-- Exact 64x52 Village Square Dirt Arena + Cobblestone Curbs + Sunlit Crossroads
		makePart({ Name = "ArenaCobbleDirtFloor", Size = Vector3.new(ProtoConfig.ARENA_WIDTH, 0.5, ProtoConfig.ARENA_DEPTH), Position = origin + Vector3.new(0, -0.25, 0), Color = Color3.fromRGB(142, 114, 80), Material = Enum.Material.Ground, CanCollide = true, CastShadow = false, Parent = groundFolder })
		buildArenaCurbs(groundFolder, origin, Color3.fromRGB(136, 130, 118), Enum.Material.Cobblestone, false)
		makePart({ Name = "WestPlainsRoad", Size = Vector3.new(66, 0.14, 10.5), Position = origin + Vector3.new(-66, -0.18, 0), Color = Color3.fromRGB(148, 124, 90), Material = Enum.Material.Ground, CanCollide = false, CastShadow = false, Parent = groundFolder })
		makePart({ Name = "EastPlainsRoad", Size = Vector3.new(54, 0.14, 10.5), Position = origin + Vector3.new(60, -0.18, 0), Color = Color3.fromRGB(138, 116, 84), Material = Enum.Material.Ground, CanCollide = false, CastShadow = false, Parent = groundFolder })
		makePart({ Name = "NorthVillageLane", Size = Vector3.new(9.0, 0.14, 34), Position = origin + Vector3.new(-22, -0.18, -44), Color = Color3.fromRGB(146, 122, 88), Material = Enum.Material.Ground, CanCollide = false, CastShadow = false, Parent = groundFolder })
		for si = 0, 14 do
			local sx = -62 + si * 2.2
			local sz = ((si % 3) - 1) * 1.8
			makePart({ Name = "RoadFlagstone_" .. tostring(si + 1), Size = Vector3.new(2.2, 0.10, 2.0), CFrame = CFrame.new(origin + Vector3.new(sx, -0.11, sz)) * CFrame.Angles(0, math.rad((si * 19) % 28 - 14), 0), Color = if si % 2 == 0 then Color3.fromRGB(146, 138, 124) else Color3.fromRGB(128, 122, 110), Material = Enum.Material.Cobblestone, CanCollide = false, CastShadow = false, Parent = groundFolder })
		end

		-- Iconic Rotating Wooden Village Windmill on a Sunlit Grassy Knoll NW (with grain sacks at door)
		makePart({ Name = "WindmillGrassKnoll", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 24, 24), CFrame = CFrame.new(origin + Vector3.new(-52, 0.4, -48)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(118, 160, 72), Material = Enum.Material.Grass, CanCollide = true, CastShadow = false, Parent = envF })
		VillageArchKit.BuildPlainsWindmill(envF, origin + Vector3.new(-52, 1.1, -48), 32)

		-- 4 Golden Wheat Field Plots (Hay Bales + Scarecrows) + Rustic Farm Harvest Cart
		VillageArchKit.BuildWheatFieldPlot(envF, CFrame.new(origin + Vector3.new(4, 0, -68)), 34, 18, true)
		VillageArchKit.BuildWheatFieldPlot(envF, CFrame.new(origin + Vector3.new(-58, 0, 56)) * CFrame.Angles(0, math.rad(8), 0), 28, 18, false)
		VillageArchKit.BuildWheatFieldPlot(envF, CFrame.new(origin + Vector3.new(-82, 0, -22)) * CFrame.Angles(0, math.rad(-6), 0), 24, 20, true)
		VillageArchKit.BuildWheatFieldPlot(envF, CFrame.new(origin + Vector3.new(42, 0, 62)) * CFrame.Angles(0, math.rad(-7), 0), 28, 18, false)
		VillageArchKit.BuildFarmHarvestCart(propsF, CFrame.new(origin + Vector3.new(-32, 0, -52)) * CFrame.Angles(0, math.rad(24), 0))

		-- 5 Intact Living Tudor Farmhouses / Inn / Bakery / Forge framing West, North & South
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "VillageHallNW",
			CFrame = CFrame.new(origin + Vector3.new(-40, 0, -34)) * CFrame.Angles(0, math.rad(16), 0),
			Width = 18.0, Height = 14.2, Depth = 13.0, Stories = 2,
			Mode = "Living", RoofColor = Color3.fromRGB(52, 82, 118),
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "ForgeSW",
			CFrame = CFrame.new(origin + Vector3.new(-35, 0, 39)) * CFrame.Angles(0, math.rad(166), 0),
			Width = 14.5, Height = 9.0, Depth = 11.5, Stories = 1,
			Mode = "Living", RoofColor = Color3.fromRGB(72, 74, 82), HasForgePorch = true,
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "BakeryN1",
			CFrame = CFrame.new(origin + Vector3.new(-8, 0, -44)) * CFrame.Angles(0, math.rad(5), 0),
			Width = 14.5, Height = 8.8, Depth = 11.2, Stories = 1,
			Mode = "Living", RoofColor = Color3.fromRGB(168, 82, 46),
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "FarmhouseN2",
			CFrame = CFrame.new(origin + Vector3.new(20, 0, -44)) * CFrame.Angles(0, math.rad(-10), 0),
			Width = 14.8, Height = 9.0, Depth = 11.4, Stories = 1,
			Mode = "Living", RoofColor = Color3.fromRGB(58, 90, 124),
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "CottageS1",
			CFrame = CFrame.new(origin + Vector3.new(4, 0, 44)) * CFrame.Angles(0, math.rad(176), 0),
			Width = 14.5, Height = 8.8, Depth = 11.2, Stories = 1,
			Mode = "Living", RoofColor = Color3.fromRGB(158, 76, 44),
		})

		-- Living Village Gatehouse + West Palisade Shield
		VillageArchKit.BuildVillageGatehouse(envF, CFrame.new(origin + Vector3.new(-42, 0, 0)), "Living")
		VillageArchKit.BuildVillagePalisadeWall(envF, origin + Vector3.new(-42, 0, -23), origin + Vector3.new(-42, 0, -10.5), true)
		VillageArchKit.BuildVillagePalisadeWall(envF, origin + Vector3.new(-42, 0, 10.5), origin + Vector3.new(-42, 0, 25), true)

		-- 3 Striped Market Stalls + Stone Well + Overhead Festival Bunting
		VillageArchKit.BuildMarketStall(propsF, CFrame.new(origin + Vector3.new(-24, 0, -33)) * CFrame.Angles(0, math.rad(14), 0), Color3.fromRGB(192, 44, 48), Color3.fromRGB(246, 236, 212))
		VillageArchKit.BuildMarketStall(propsF, CFrame.new(origin + Vector3.new(5, 0, -34)) * CFrame.Angles(0, math.rad(-4), 0), Color3.fromRGB(36, 134, 156), Color3.fromRGB(246, 236, 212))
		VillageArchKit.BuildMarketStall(propsF, CFrame.new(origin + Vector3.new(-16, 0, 34)) * CFrame.Angles(0, math.rad(172), 0), Color3.fromRGB(218, 152, 34), Color3.fromRGB(246, 236, 212))
		VillageArchKit.BuildStoneWell(propsF, origin + Vector3.new(-35, 0, -16))
		VillageArchKit.BuildFestivalBunting(propsF, origin + Vector3.new(-35, 9.5, -8.5), origin + Vector3.new(-35, 9.5, 8.5))
		VillageArchKit.BuildFestivalBunting(propsF, origin + Vector3.new(-33, 10.5, -28), origin + Vector3.new(-15, 9.8, -34))
		VillageArchKit.BuildFestivalBunting(propsF, origin + Vector3.new(-2, 9.8, -34), origin + Vector3.new(14, 9.8, -34))
		VillageArchKit.BuildFestivalBunting(propsF, origin + Vector3.new(-28, 9.6, 32), origin + Vector3.new(-6, 9.6, 34))

		-- 6 Villager NPCs
		for _, v in ipairs({
			{ Name = "Baker", Pos = Vector3.new(-23, 0, -29), Yaw = 20, Tunic = Color3.fromRGB(196, 146, 62), Hair = Color3.fromRGB(84, 52, 30) },
			{ Name = "Merchant", Pos = Vector3.new(5, 0, -30), Yaw = -10, Tunic = Color3.fromRGB(48, 128, 168), Hair = Color3.fromRGB(42, 34, 28) },
			{ Name = "Elder", Pos = Vector3.new(-35, 0, -11), Yaw = 75, Tunic = Color3.fromRGB(92, 68, 138), Hair = Color3.fromRGB(214, 214, 220) },
			{ Name = "Smith", Pos = Vector3.new(-28, 0, 32), Yaw = 135, Tunic = Color3.fromRGB(138, 52, 44), Hair = Color3.fromRGB(58, 38, 24) },
			{ Name = "GuardN", Pos = Vector3.new(-37, 0, -20), Yaw = 85, Tunic = Color3.fromRGB(44, 96, 168), Hair = Color3.fromRGB(72, 48, 28) },
			{ Name = "GuardS", Pos = Vector3.new(-37, 0, 14), Yaw = 95, Tunic = Color3.fromRGB(54, 126, 74), Hair = Color3.fromRGB(132, 82, 42) },
		}) do
			VillageArchKit.BuildVillagerNPC(propsF, CFrame.new(origin + v.Pos) * CFrame.Angles(0, math.rad(v.Yaw), 0), v.Name, v.Tunic, v.Hair)
		end

		-- Intact Fences, Supply Carts & Sunlit Street Lanterns
		for _, fSpec in ipairs({
			{ Vector3.new(1, 0, -39), Vector3.new(12, 0, -39) },
			{ Vector3.new(-10, 0, 39), Vector3.new(12, 0, 39) },
			{ Vector3.new(-54, 0, -18), Vector3.new(-54, 0, -9) },
			{ Vector3.new(-54, 0, 9), Vector3.new(-54, 0, 22) },
		}) do
			VillageArchKit.BuildWoodenFenceSegment(propsF, origin + fSpec[1], origin + fSpec[2], false)
		end
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(-30, 0, -25)) * CFrame.Angles(0, math.rad(18), 0), true)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(16, 0, 35)) * CFrame.Angles(0, math.rad(155), 0), false)
		for _, lan in ipairs({
			{ Pos = Vector3.new(-54, 0, -7.5), Yaw = 0 }, { Pos = Vector3.new(-54, 0, 7.5), Yaw = 180 },
			{ Pos = Vector3.new(-35, 0, -8.0), Yaw = 0 }, { Pos = Vector3.new(-35, 0, 8.0), Yaw = 180 },
			{ Pos = Vector3.new(-15, 0, -34), Yaw = 8 }, { Pos = Vector3.new(14, 0, -34), Yaw = -8 },
		}) do
			VillageArchKit.BuildStreetLantern(propsF, origin + lan.Pos, lan.Yaw, true)
		end

		-- EAST PLAINS PERIMETER: Invading Bandit Siege Tents + 2 Bandit Catapults!
		VillageArchKit.BuildBanditSiegeTent(envF, CFrame.new(origin + Vector3.new(54, 0, -12)) * CFrame.Angles(0, math.rad(-98), 0), 1.05)
		VillageArchKit.BuildBanditSiegeTent(envF, CFrame.new(origin + Vector3.new(54, 0, 12)) * CFrame.Angles(0, math.rad(-82), 0), 1.05)
		VillageArchKit.BuildBanditCatapult(envF, CFrame.new(origin + Vector3.new(47, 0, -26)) * CFrame.Angles(0, math.rad(12), 0))
		VillageArchKit.BuildBanditCatapult(envF, CFrame.new(origin + Vector3.new(47, 0, 26)) * CFrame.Angles(0, math.rad(-12), 0))
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(40, 0, -16)) * CFrame.Angles(0, math.rad(105), 0), true)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(40, 0, 16)) * CFrame.Angles(0, math.rad(75), 0), false)

		-- Open Sunlit Blossom & Oak Groves + Wildflower Meadow Clusters + Floating Pollen Motes
		for oi, op in ipairs({
			Vector3.new(-74, 0, -56), Vector3.new(-66, 0, -68), Vector3.new(-28, 0, -62),
			Vector3.new(36, 0, -60), Vector3.new(58, 0, -48), Vector3.new(74, 0, -30),
			Vector3.new(78, 0, 18), Vector3.new(64, 0, 44), Vector3.new(18, 0, 64),
			Vector3.new(-16, 0, 62), Vector3.new(-42, 0, 72), Vector3.new(-78, 0, 36),
			Vector3.new(-88, 0, 8), Vector3.new(-86, 0, -48), Vector3.new(72, 0, -58),
			Vector3.new(-64, 0, -14),
		}) do
			local sc = 0.92 + (oi % 3) * 0.16
			if oi % 2 == 1 then
				VillageArchKit.BuildBlossomPlainsTree(forestF, origin + op, sc, oi)
			else
				VillageArchKit.BuildVillageOakTree(forestF, origin + op, sc, oi)
			end
		end
		for ri, rPos in ipairs({
			Vector3.new(-58, 0, -24), Vector3.new(-58, 0, 24), Vector3.new(-20, 0, -54),
			Vector3.new(26, 0, -56), Vector3.new(54, 0, -42), Vector3.new(54, 0, 42),
			Vector3.new(-14, 0, 52), Vector3.new(24, 0, 52),
		}) do
			VillageArchKit.BuildRockAndBushCluster(propsF, origin + rPos, 0.95 + (ri % 3) * 0.18, ri)
		end
		for wi, wPos in ipairs({
			Vector3.new(-48, 0, -16), Vector3.new(-48, 0, 16), Vector3.new(-16, 0, -49),
			Vector3.new(14, 0, -52), Vector3.new(38, 0, -38), Vector3.new(38, 0, 38),
			Vector3.new(-24, 0, 48), Vector3.new(18, 0, 48), Vector3.new(-64, 0, -34),
			Vector3.new(-64, 0, 34),
		}) do
			VillageArchKit.BuildWildflowerCluster(propsF, origin + wPos, 0.95 + (wi % 3) * 0.2, wi)
		end
		addAmbientMotes(envF, origin, "SunlitPollen")

		for i, bp in ipairs({ Vector3.new(-29, 0, -22), Vector3.new(-29, 0, 22), Vector3.new(29, 0, -22), Vector3.new(29, 0, 22) }) do
			VillageArchKit.BuildStoneBrazier(torchStand, CFrame.new(origin + bp), i)
		end

	elseif floor == 3 then
		-- =====================================================================
		-- FLOOR 3: FIERY CRIMSON NIGHT BANDIT FORTRESS ("ĐỘT KÍCH DOANH TRẠI ĐẠO TẶC")
		-- Palisade Fortress Walls, 4 Watchtowers, War-Gate, Bandit King Command Hall & 4 Burnable Structures
		-- =====================================================================
		makePart({ Name = "ScorchedFortressGround", Size = Vector3.new(300, 4, 280), Position = origin + Vector3.new(0, -2.25, 0), Color = Color3.fromRGB(48, 38, 40), Material = Enum.Material.Basalt, CanCollide = true, Parent = groundFolder })
		for si, sp in ipairs({
			{ Pos = Vector3.new(-36, -0.22, -32), Size = Vector3.new(24, 0.08, 18), Col = Color3.fromRGB(44, 34, 32) },
			{ Pos = Vector3.new(34, -0.22, -30), Size = Vector3.new(26, 0.08, 18), Col = Color3.fromRGB(48, 36, 34) },
			{ Pos = Vector3.new(-34, -0.22, 32), Size = Vector3.new(22, 0.08, 18), Col = Color3.fromRGB(44, 34, 32) },
			{ Pos = Vector3.new(36, -0.22, 30), Size = Vector3.new(24, 0.08, 18), Col = Color3.fromRGB(50, 38, 34) },
		}) do
			makePart({ Name = "CharredEarthPatch_" .. tostring(si), Size = sp.Size, Position = origin + sp.Pos, Color = sp.Col, Material = Enum.Material.Ground, CanCollide = false, CastShadow = false, Parent = groundFolder })
		end

		-- Exact 64x52 Charred Dirt Combat Arena + Iron-Spiked Dark Stone Curbs
		makePart({ Name = "ArenaCharredDirtFloor", Size = Vector3.new(ProtoConfig.ARENA_WIDTH, 0.5, ProtoConfig.ARENA_DEPTH), Position = origin + Vector3.new(0, -0.25, 0), Color = Color3.fromRGB(72, 54, 46), Material = Enum.Material.Ground, CanCollide = true, CastShadow = false, Parent = groundFolder })
		buildArenaCurbs(groundFolder, origin, Color3.fromRGB(64, 58, 56), Enum.Material.Basalt, true)
		makePart({ Name = "FortressApproachRoad", Size = Vector3.new(54, 0.14, 12.0), Position = origin + Vector3.new(-58, -0.18, 0), Color = Color3.fromRGB(68, 56, 52), Material = Enum.Material.Cobblestone, CanCollide = false, CastShadow = false, Parent = groundFolder })

		-- Far Dark Volcanic Crag Mountain Ring (r = 128) + Invisible Perimeter Walls
		local mtnF = Instance.new("Folder"); mtnF.Name = "DarkCragRing"; mtnF.Parent = groundFolder
		for i = 1, 18 do
			local ang = (i / 18) * math.pi * 2
			buildMountainPeakCluster(mtnF, origin + Vector3.new(math.cos(ang) * 130, -1, math.sin(ang) * 118), 44 + ((i * 13) % 5) * 10, 22 + (i % 3) * 5, i * 31, i, "CrimsonNight")
		end
		buildInvisiblePerimeterWalls(mtnF, origin)

		-- Fortress Spiked Palisade Wall Perimeter
		VillageArchKit.BuildFortressPalisadeWall(envF, origin + Vector3.new(-54, 0, -52), origin + Vector3.new(58, 0, -52), 16)
		VillageArchKit.BuildFortressPalisadeWall(envF, origin + Vector3.new(58, 0, 52), origin + Vector3.new(-54, 0, 52), 16)
		VillageArchKit.BuildFortressPalisadeWall(envF, origin + Vector3.new(-54, 0, 52), origin + Vector3.new(-54, 0, 12), 16)
		VillageArchKit.BuildFortressPalisadeWall(envF, origin + Vector3.new(-54, 0, -12), origin + Vector3.new(-54, 0, -52), 16)
		VillageArchKit.BuildFortressPalisadeWall(envF, origin + Vector3.new(64, 0, -52), origin + Vector3.new(64, 0, -18), 16)
		VillageArchKit.BuildFortressPalisadeWall(envF, origin + Vector3.new(64, 0, 18), origin + Vector3.new(64, 0, 52), 16)

		-- 4 Corner Bandit Watchtowers
		VillageArchKit.BuildBanditWatchtower(envF, origin + Vector3.new(-48, 0, -46), 45, 1)
		VillageArchKit.BuildBanditWatchtower(envF, origin + Vector3.new(52, 0, -46), -45, 2)
		VillageArchKit.BuildBanditWatchtower(envF, origin + Vector3.new(-48, 0, 46), 135, 3)
		VillageArchKit.BuildBanditWatchtower(envF, origin + Vector3.new(52, 0, 46), -135, 4)

		-- West Bandit Skull War-Gate & East Elevated Bandit King Command Hall
		VillageArchKit.BuildBanditWarGate(envF, CFrame.new(origin + Vector3.new(-46, 0, 0)))
		VillageArchKit.BuildBanditCommandHall(envF, CFrame.new(origin + Vector3.new(56, 0, 0)))

		-- 4 Interactive Burnable Bandit Supply Structures (mapped by Id in SupplyTents!)
		local burnFolder = Instance.new("Folder"); burnFolder.Name = "BurnableBanditStructures"; burnFolder.Parent = envF
		for _, spec in ipairs(ProtoConfig.FLOOR3_BURN_STRUCTURES) do
			local stModel = VillageArchKit.BuildBurnableBanditStructure(burnFolder, spec.Id, spec.Name, spec.Position, spec.YawDeg)
			supplyTents[spec.Id] = stModel
		end

		-- Camp Props: Loot Crates, Weapon Racks, Caged Loot Wagons, Siege Catapults & Bonfires
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(-10, 0, -38)) * CFrame.Angles(0, math.rad(15), 0), true)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(10, 0, 38)) * CFrame.Angles(0, math.rad(165), 0), true)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(40, 0, -24)) * CFrame.Angles(0, math.rad(-40), 0), false)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(40, 0, 24)) * CFrame.Angles(0, math.rad(40), 0), false)
		VillageArchKit.BuildBanditWeaponRack(propsF, CFrame.new(origin + Vector3.new(-20, 0, -38)) * CFrame.Angles(0, math.rad(8), 0))
		VillageArchKit.BuildBanditWeaponRack(propsF, CFrame.new(origin + Vector3.new(12, 0, -38)) * CFrame.Angles(0, math.rad(-10), 0))
		VillageArchKit.BuildBanditWeaponRack(propsF, CFrame.new(origin + Vector3.new(-12, 0, 38)) * CFrame.Angles(0, math.rad(172), 0))
		VillageArchKit.BuildCagedLootWagon(propsF, CFrame.new(origin + Vector3.new(26, 0, -40)) * CFrame.Angles(0, math.rad(-18), 0))
		VillageArchKit.BuildCagedLootWagon(propsF, CFrame.new(origin + Vector3.new(-26, 0, 40)) * CFrame.Angles(0, math.rad(160), 0))
		VillageArchKit.BuildBanditCatapult(propsF, CFrame.new(origin + Vector3.new(-68, 0, -26)) * CFrame.Angles(0, math.rad(165), 0))
		VillageArchKit.BuildBanditCatapult(propsF, CFrame.new(origin + Vector3.new(-68, 0, 26)) * CFrame.Angles(0, math.rad(-165), 0))

		-- Roaring Camp Bonfires around courtyard perimeter (outside 64x52 arena)
		for bi, bp in ipairs({
			Vector3.new(0, 0, -36), Vector3.new(0, 0, 36),
			Vector3.new(-38, 0, -12), Vector3.new(-38, 0, 12),
			Vector3.new(38, 0, -12), Vector3.new(38, 0, 12),
		}) do
			VillageArchKit.BuildStoneBrazier(torchStand, CFrame.new(origin + bp), bi)
		end
		-- Prominent Raid Torch Rack right beside PLAYER_SPAWN_POS
		buildRaidTorchRack(torchStand, ProtoConfig.TORCH_STAND_POS)

		-- Dark Basalt Boulders & Scorched Dead Tree Silhouettes outside fortress walls
		for ri, rPos in ipairs({
			Vector3.new(-74, 0, -48), Vector3.new(-74, 0, 48), Vector3.new(-24, 0, -68),
			Vector3.new(26, 0, -68), Vector3.new(80, 0, -36), Vector3.new(80, 0, 36),
			Vector3.new(-20, 0, 68), Vector3.new(28, 0, 68),
		}) do
			makePart({ Name = "BasaltCrag_" .. tostring(ri), Size = Vector3.new(6.5, 4.4, 5.8), CFrame = CFrame.new(origin + rPos + Vector3.new(0, 1.8, 0)) * CFrame.Angles(math.rad(6), math.rad(ri * 37), math.rad(-5)), Color = Color3.fromRGB(54, 46, 48), Material = Enum.Material.Basalt, CanCollide = true, CastShadow = false, Parent = propsF })
		end
		for di, dPos in ipairs({
			Vector3.new(-82, 0, -36), Vector3.new(-84, 0, -18), Vector3.new(-84, 0, 18),
			Vector3.new(-80, 0, 38), Vector3.new(-58, 0, -72), Vector3.new(-10, 0, -78),
			Vector3.new(44, 0, -74), Vector3.new(82, 0, -54), Vector3.new(88, 0, -16),
			Vector3.new(88, 0, 18), Vector3.new(82, 0, 56), Vector3.new(42, 0, 74),
			Vector3.new(-8, 0, 78), Vector3.new(-56, 0, 72),
		}) do
			VillageArchKit.BuildScorchedDeadTree(forestF, origin + dPos, 0.92 + (di % 3) * 0.18, di)
		end
		addAmbientMotes(envF, origin, "CrimsonEmbers")

	else
		-- =====================================================================
		-- FLOOR 1: RUINED SUNSET VILLAGE VALLEY ("NGÔI LÀNG BỎ HOANG")
		-- =====================================================================
		local grassCol = Color3.fromRGB(84, 106, 52)
		makePart({ Name = "OuterVillageGrass_East", Size = Vector3.new(198, 4, 260), Position = origin + Vector3.new(41, -2.25, 0), Color = grassCol, Material = Enum.Material.Grass, CanCollide = true, Parent = groundFolder })
		makePart({ Name = "OuterVillageGrass_West", Size = Vector3.new(62, 4, 260), Position = origin + Vector3.new(-109, -2.25, 0), Color = grassCol, Material = Enum.Material.Grass, CanCollide = true, Parent = groundFolder })
		makePart({ Name = "ArenaDirtFloor", Size = Vector3.new(ProtoConfig.ARENA_WIDTH, 0.5, ProtoConfig.ARENA_DEPTH), Position = origin + Vector3.new(0, -0.25, 0), Color = Color3.fromRGB(116, 86, 56), Material = Enum.Material.Ground, CanCollide = true, CastShadow = false, Parent = groundFolder })
		buildArenaCurbs(groundFolder, origin, Color3.fromRGB(118, 112, 102), Enum.Material.Cobblestone, false)
		for i, mp in ipairs({ Vector3.new(-22, -0.22, 16), Vector3.new(20, -0.22, -16), Vector3.new(-42, -0.22, 6), Vector3.new(38, -0.22, 14) }) do
			makePart({ Name = "MudPatch_" .. tostring(i), Size = Vector3.new(14, 0.08, 11), Position = origin + mp, Color = Color3.fromRGB(84, 60, 40), Material = Enum.Material.Mud, CanCollide = false, CastShadow = false, Parent = groundFolder })
		end
		makePart({ Name = "WestVillageRoad", Size = Vector3.new(38, 0.14, 10.5), Position = origin + Vector3.new(-46, -0.18, 0), Color = Color3.fromRGB(122, 98, 70), Material = Enum.Material.Ground, CanCollide = false, CastShadow = false, Parent = groundFolder })
		for si = 0, 11 do
			local sx = -55 + si * 2.1
			local sz = ((si % 3) - 1) * 1.9
			local col = if si % 2 == 0 then Color3.fromRGB(132, 124, 112) else Color3.fromRGB(114, 108, 98)
			makePart({ Name = "RoadFlagstone_" .. tostring(si + 1), Size = Vector3.new(2.2 + (si % 2) * 0.4, 0.10, 2.0 + ((si + 1) % 2) * 0.5), CFrame = CFrame.new(origin + Vector3.new(sx, -0.12, sz)) * CFrame.Angles(0, math.rad((si * 23) % 35 - 17), 0), Color = col, Material = Enum.Material.Cobblestone, CanCollide = false, CastShadow = false, Parent = groundFolder })
			if si % 2 == 0 then
				makePart({ Name = "LeafRoadMoss_" .. tostring(si + 1), Size = Vector3.new(1.05, 0.08, 0.92), CFrame = CFrame.new(origin + Vector3.new(sx + 0.55, -0.07, sz + (if si % 4 == 0 then 0.88 else -0.88))) * CFrame.Angles(0, math.rad(si * 27), 0), Color = Color3.fromRGB(78, 104, 52), Material = Enum.Material.Grass, CanCollide = false, CastShadow = false, Parent = groundFolder })
			end
		end

		local mtnF = Instance.new("Folder"); mtnF.Name = "SolidMountainRing360"; mtnF.Parent = groundFolder
		for i = 1, 26 do
			local ang = (i / 26) * math.pi * 2
			buildMountainPeakCluster(mtnF, origin + Vector3.new(math.cos(ang) * 130, -1, math.sin(ang) * 118), 46 + ((i * 17) % 5) * 11, 24 + (i % 3) * 5, i * 29, i, "Sunset")
		end
		buildInvisiblePerimeterWalls(mtnF, origin)
		buildRiverAndBridge(root, origin)

		VillageArchKit.BuildTudorHouse(envF, {
			Name = "InnNW",
			CFrame = CFrame.new(origin + Vector3.new(-40, 0, -37)) * CFrame.Angles(0, math.rad(16), 0),
			Width = 18, Height = 14.5, Depth = 13.5, Stories = 2,
			Mode = "Ruined", RoofColor = Color3.fromRGB(118, 52, 36),
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "ForgeSW",
			CFrame = CFrame.new(origin + Vector3.new(-35, 0, 40)) * CFrame.Angles(0, math.rad(166), 0),
			Width = 14.5, Height = 9.0, Depth = 11.5, Stories = 1,
			Mode = "Living", RoofColor = Color3.fromRGB(82, 74, 72), HasForgePorch = true,
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "CottageN1",
			CFrame = CFrame.new(origin + Vector3.new(-6, 0, -44)) * CFrame.Angles(0, math.rad(5), 0),
			Width = 14.5, Height = 8.6, Depth = 11.0, Stories = 1,
			Mode = "Ruined", RoofColor = Color3.fromRGB(134, 64, 38),
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "CottageN2",
			CFrame = CFrame.new(origin + Vector3.new(24, 0, -45)) * CFrame.Angles(0, math.rad(-12), 0),
			Width = 15.0, Height = 9.0, Depth = 11.5, Stories = 1,
			Mode = "Ruined", RoofColor = Color3.fromRGB(108, 54, 42),
		})
		VillageArchKit.BuildTudorHouse(envF, {
			Name = "CottageS1",
			CFrame = CFrame.new(origin + Vector3.new(14, 0, 44)) * CFrame.Angles(0, math.rad(174), 0),
			Width = 14.5, Height = 8.8, Depth = 11.2, Stories = 1,
			Mode = "Living", RoofColor = Color3.fromRGB(142, 68, 40),
		})

		VillageArchKit.BuildVillageGatehouse(envF, CFrame.new(origin + Vector3.new(-42, 0, 0)), "Ruined")
		VillageArchKit.BuildBanditWatchtower(envF, origin + Vector3.new(44, 0, -26), -14, 1)
		VillageArchKit.BuildBanditWatchtower(envF, origin + Vector3.new(44, 0, 26), 14, 2)
		VillageArchKit.BuildStoneWell(propsF, origin + Vector3.new(-35, 0, -16))

		local fenceSegs: { { Vector3 | boolean } } = {
			{ Vector3.new(-22, 0, -38), Vector3.new(-15, 0, -38), true },
			{ Vector3.new(4, 0, -38), Vector3.new(14, 0, -38), false },
			{ Vector3.new(33, 0, -39), Vector3.new(41, 0, -35), true },
			{ Vector3.new(-18, 0, 38), Vector3.new(-2, 0, 39), false },
			{ Vector3.new(24, 0, 38), Vector3.new(35, 0, 35), true },
			{ Vector3.new(-52, 0, -24), Vector3.new(-49, 0, -12), true },
			{ Vector3.new(-52, 0, 12), Vector3.new(-49, 0, 24), false },
		}
		for _, fSpec in ipairs(fenceSegs) do
			VillageArchKit.BuildWoodenFenceSegment(propsF, origin + (fSpec[1] :: Vector3), origin + (fSpec[2] :: Vector3), fSpec[3] :: boolean)
		end

		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(-26, 0, -33)) * CFrame.Angles(0, math.rad(25), 0), true)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(8, 0, -35)) * CFrame.Angles(0, math.rad(-18), 0), false)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(36, 0, -14)) * CFrame.Angles(0, math.rad(110), 0), true)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(-20, 0, 34)) * CFrame.Angles(0, math.rad(-42), 0), false)
		VillageArchKit.BuildBarrelCrateCluster(propsF, CFrame.new(origin + Vector3.new(28, 0, 33)) * CFrame.Angles(0, math.rad(145), 0), false)

		for _, lan in ipairs({
			{ Pos = Vector3.new(-52, 0, -7.5), Yaw = 0, Lit = true },
			{ Pos = Vector3.new(-52, 0, 7.5), Yaw = 180, Lit = true },
			{ Pos = Vector3.new(-35, 0, -7.8), Yaw = 0, Lit = true },
			{ Pos = Vector3.new(-35, 0, 7.8), Yaw = 180, Lit = true },
			{ Pos = Vector3.new(-18, 0, -33), Yaw = 10, Lit = true },
			{ Pos = Vector3.new(12, 0, -34), Yaw = -10, Lit = false },
		}) do
			VillageArchKit.BuildStreetLantern(propsF, origin + lan.Pos, lan.Yaw, lan.Lit)
		end

		for ri, rPos in ipairs({
			Vector3.new(-55, 0, -28), Vector3.new(-54, 0, 24), Vector3.new(-55, 0, 50),
			Vector3.new(-24, 0, -56), Vector3.new(10, 0, -58), Vector3.new(44, 0, -46),
			Vector3.new(54, 0, -6), Vector3.new(54, 0, 10), Vector3.new(40, 0, 44),
			Vector3.new(-10, 0, 52),
		}) do
			VillageArchKit.BuildRockAndBushCluster(propsF, origin + rPos, 0.9 + (ri % 3) * 0.22, ri)
		end

		local houseFootprints = {
			{ X = -40, Z = -37, R = 16 }, { X = -35, Z = 40, R = 16 },
			{ X = -6, Z = -44, R = 13 }, { X = 24, Z = -45, R = 13 },
			{ X = 14, Z = 44, R = 13 }, { X = 44, Z = -26, R = 10 },
			{ X = 44, Z = 26, R = 10 }, { X = -42, Z = 0, R = 14 },
		}
		local function isClearForTree(tx: number, tz: number): boolean
			if math.abs(tx + 68) < 15 then return false end
			if math.abs(tx) < 42 and math.abs(tz) < 33 then return false end
			if math.abs(tz) < 11 and tx < -28 and tx > -64 then return false end
			for _, hf in ipairs(houseFootprints) do
				local dx, dz = tx - hf.X, tz - hf.Z
				if (dx * dx + dz * dz) < (hf.R * hf.R) then return false end
			end
			return true
		end
		for i = 1, 44 do
			local ang = (i / 44) * math.pi * 2
			local r = 60 + ((i * 19) % 32)
			local tx, tz = math.cos(ang) * r * 1.14, math.sin(ang) * r
			if isClearForTree(tx, tz) then
				local sc = 0.88 + (i % 3) * 0.22
				if i % 3 == 0 then
					VillageArchKit.BuildVillageOakTree(forestF, origin + Vector3.new(tx, 0, tz), sc, i)
				else
					VillageArchKit.BuildOrganicPineTree(forestF, origin + Vector3.new(tx, 0, tz), sc, i)
				end
			end
		end
		-- Broken supply wagon near WestVillageRoad + 4 corner ruined stone lanterns framing the 64x52 arena
		VillageArchKit.BuildBrokenSupplyWagon(propsF, CFrame.new(origin + Vector3.new(-42, 0, 18.5)) * CFrame.Angles(0, math.rad(28), 0))
		for li, lp in ipairs({
			{ Pos = Vector3.new(-35.5, 0, -28.5), Yaw = 45, Lit = true },
			{ Pos = Vector3.new(35.5, 0, -28.5), Yaw = -45, Lit = true },
			{ Pos = Vector3.new(-35.5, 0, 28.5), Yaw = 135, Lit = true },
			{ Pos = Vector3.new(35.5, 0, 28.5), Yaw = -135, Lit = false },
		}) do
			VillageArchKit.BuildRuinedStoneLantern(propsF, CFrame.new(origin + lp.Pos) * CFrame.Angles(0, math.rad(lp.Yaw), 0), lp.Lit)
			local _ = li
		end

		for i, bp in ipairs({ Vector3.new(-29, 0, -22), Vector3.new(-29, 0, 22), Vector3.new(29, 0, -22), Vector3.new(29, 0, 22) }) do
			VillageArchKit.BuildStoneBrazier(torchStand, CFrame.new(origin + bp), i)
		end
		addAmbientMotes(envF, origin, "SunsetDust")
	end

	local dynamicFolder = Instance.new("Folder"); dynamicFolder.Name = "DynamicEntities"; dynamicFolder.Parent = root
	enforceSolidWorldCollisions(root)
	return { Root = root, GridTilesFolder = gridFolder, DynamicFolder = dynamicFolder, SupplyTents = supplyTents, TorchStand = torchStand, TileParts = tileParts }
end

function ProtoMapBuilder.BakeEditableMapsToWorkspace(): Folder
	local oldMaps = Workspace:FindFirstChild(EDIT_MAPS_FOLDER_NAME)
	if oldMaps then oldMaps:Destroy() end
	local oldActive = Workspace:FindFirstChild(ProtoConfig.WORKSPACE_FOLDER)
	if oldActive then oldActive:Destroy() end

	local folder = Instance.new("Folder")
	folder.Name = EDIT_MAPS_FOLDER_NAME
	folder.Parent = Workspace

	local origin = ProtoConfig.MAP_ORIGIN
	for floor = 1, 3 do
		local targetOrigin = origin + Vector3.new(0, 0, (floor - 1) * BAKE_Z_SPACING)
		local handles = ProtoMapBuilder.BuildMap(floor, true)

		local model = Instance.new("Model")
		model.Name = "Season1_Floor" .. tostring(floor)
		model:SetAttribute("FloorNum", floor)

		local anchor = Instance.new("Part")
		anchor.Name = "MapOriginAnchor"
		anchor.Size = Vector3.new(2, 1, 2)
		anchor.CFrame = CFrame.new(origin)
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor.Locked = true
		anchor.Parent = model
		model.PrimaryPart = anchor

		for _, child in ipairs(handles.Root:GetChildren()) do
			child.Parent = model
		end
		handles.Root:Destroy()

		model.Parent = folder
		model:PivotTo(CFrame.new(targetOrigin))
	end

	return folder
end

return ProtoMapBuilder
