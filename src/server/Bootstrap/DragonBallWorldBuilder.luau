--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local DragonBallWorldBuilder = {}

-- ============================================================================
-- GRAND 2400 x 2400 OPEN-WORLD DRAGON BALL CONSTANTS (CORE: 1350 x 1350)
-- ============================================================================
local CENTER_X = 2200
local CENTER_Z = 0

local T1_Y = 2.0 -- Tier 1: Capsule Valley & Kame Cove (Player Y = 5)
local T2_Y = 18.0 -- Tier 2: Grassy Battlefields & Saiyan Crater (Player Y = 21)
local T3_Y = 36.0 -- Tier 3: Karin Sacred Plateau & 7-DB Altar (Player Y = 39)
local T4_Y = 58.0 -- Tier 4: Tenkaichi Boss Summit (Boss Y = 61)
local CHASM_FLOOR_Y = -12.0

-- Vibrant Open-World Dragon Ball Palette
local COLOR_TEXT_STROKE = Color3.fromRGB(12, 15, 24)
local COLOR_GRASS_BRIGHT = Color3.fromRGB(88, 192, 74)
local COLOR_GRASS_MID = Color3.fromRGB(70, 170, 64)
local COLOR_GRASS_DEEP = Color3.fromRGB(54, 144, 56)
local COLOR_SAND_PATH = Color3.fromRGB(232, 198, 126)
local COLOR_SAND_BEACH = Color3.fromRGB(240, 212, 142)
local COLOR_SAND_CURB = Color3.fromRGB(198, 162, 102)
local COLOR_SANDSTONE_WARM = Color3.fromRGB(218, 166, 94)
local COLOR_SANDSTONE_DEEP = Color3.fromRGB(184, 132, 68)
local COLOR_CLIFF_ROCK = Color3.fromRGB(118, 108, 96)
local COLOR_CLIFF_DARK = Color3.fromRGB(96, 88, 78)
local COLOR_CLIFF_LIGHT = Color3.fromRGB(138, 126, 112)
local COLOR_STONE_STEP = Color3.fromRGB(178, 172, 162)
local COLOR_WOOD_TRUNK = Color3.fromRGB(116, 78, 48)
local COLOR_WOOD_PIER = Color3.fromRGB(154, 106, 64)

-- ============================================================================
-- STRICT SOLID PHYSICS PART FACTORIES (NO SpecialMesh, >= 0.8 STUD SOLID WALLS)
-- ============================================================================
type PartProps = {
	Name: string,
	Size: Vector3,
	CFrame: CFrame?,
	Position: Vector3?,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Transparency: number?,
	Reflectance: number?,
	Shape: Enum.PartType?,
	Parent: Instance,
}

local function createPart(props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	if props.CFrame then
		part.CFrame = props.CFrame
	elseif props.Position then
		part.Position = props.Position
	end
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = if props.Anchored ~= nil then props.Anchored else true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.CanQuery = true
	part.CanTouch = true
	part.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	part.Transparency = props.Transparency or 0
	part.Reflectance = props.Reflectance or 0
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function createWedge(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Transparency: number?,
	Parent: Instance,
}): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = props.Name
	wedge.Size = props.Size
	wedge.CFrame = props.CFrame
	wedge.Color = props.Color
	wedge.Material = props.Material or Enum.Material.SmoothPlastic
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Anchored = if props.Anchored ~= nil then props.Anchored else true
	wedge.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	wedge.CanQuery = true
	wedge.CanTouch = true
	wedge.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	wedge.Transparency = props.Transparency or 0
	wedge.Parent = props.Parent
	return wedge
end

local function attachSurfaceSign(
	adornee: BasePart,
	face: Enum.NormalId,
	text: string,
	bgColor: Color3,
	textColor: Color3,
	subText: string?
)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FacadeSignGui_" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.LightInfluence = 0.25
	gui.Adornee = adornee
	gui.Parent = adornee

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = bgColor
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local label = Instance.new("TextLabel")
	label.Size = if subText and subText ~= "" then UDim2.new(0.94, 0, 0.62, 0) else UDim2.new(0.94, 0, 0.88, 0)
	label.Position = UDim2.new(0.03, 0, if subText and subText ~= "" then 0.04 else 0.06, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = textColor
	label.Text = text
	label.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR_TEXT_STROKE
	stroke.Thickness = 3.0
	stroke.Parent = label

	if subText and subText ~= "" then
		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(0.92, 0, 0.28, 0)
		sub.Position = UDim2.new(0.04, 0, 0.68, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.FredokaOne
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(246, 248, 255)
		sub.Text = subText
		sub.Parent = frame

		local subStroke = Instance.new("UIStroke")
		subStroke.Color = COLOR_TEXT_STROKE
		subStroke.Thickness = 2.0
		subStroke.Parent = sub
	end
end

local function attachSmokeAndFire(targetPart: BasePart, offset: Vector3, includeFire: boolean, scale: number)
	local att = Instance.new("Attachment")
	att.Name = "HazardFXAttachment"
	att.Position = offset
	att.Parent = targetPart

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "PlumeSmoke"
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 44, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(86, 84, 88)),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.2 * scale),
		NumberSequenceKeypoint.new(1, 11.5 * scale),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	smoke.Lifetime = NumberRange.new(3.0, 5.2)
	smoke.Rate = 6
	smoke.Speed = NumberRange.new(5.5 * scale, 11.0 * scale)
	smoke.SpreadAngle = Vector2.new(18, 18)
	smoke.Parent = att

	if includeFire then
		local fire = Instance.new("ParticleEmitter")
		fire.Name = "PlumeFire"
		fire.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 96)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 118, 28)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 32, 18)),
		})
		fire.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.6 * scale),
			NumberSequenceKeypoint.new(0.6, 4.2 * scale),
			NumberSequenceKeypoint.new(1, 0.6 * scale),
		})
		fire.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		fire.LightEmission = 1
		fire.Lifetime = NumberRange.new(0.9, 1.8)
		fire.Rate = 10
		fire.Speed = NumberRange.new(4.0 * scale, 8.5 * scale)
		fire.SpreadAngle = Vector2.new(14, 14)
		fire.Parent = att
	end
end

local function attachFloatingLabel(
	adornee: BasePart,
	title: string,
	subtitle: string?,
	titleColor: Color3,
	worldOffset: Vector3,
	maxDist: number?
): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "StationLabel"
	gui.Size = UDim2.fromOffset(195, 56)
	gui.StudsOffsetWorldSpace = worldOffset
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDist or 105
	gui.Adornee = adornee
	gui.Parent = adornee

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = if subtitle and subtitle ~= "" then UDim2.new(1, 0, 0.56, 0) else UDim2.fromScale(1, 1)
	titleLabel.Position = UDim2.fromScale(0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextScaled = true
	titleLabel.TextColor3 = titleColor
	titleLabel.Text = title
	titleLabel.Parent = gui

	local titleStroke = Instance.new("UIStroke")
	titleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	titleStroke.Color = COLOR_TEXT_STROKE
	titleStroke.Thickness = 2.4
	titleStroke.Parent = titleLabel

	if subtitle and subtitle ~= "" then
		local subLabel = Instance.new("TextLabel")
		subLabel.Name = "Subtitle"
		subLabel.Size = UDim2.new(1, 0, 0.34, 0)
		subLabel.Position = UDim2.new(0, 0, 0.60, 0)
		subLabel.BackgroundTransparency = 1
		subLabel.Font = Enum.Font.FredokaOne
		subLabel.TextScaled = true
		subLabel.TextColor3 = Color3.fromRGB(240, 244, 252)
		subLabel.Text = subtitle
		subLabel.Parent = gui

		local subStroke = Instance.new("UIStroke")
		subStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		subStroke.Color = COLOR_TEXT_STROKE
		subStroke.Thickness = 1.9
		subStroke.Parent = subLabel
	end

	return gui
end

local function attachInteractables(
	part: BasePart,
	actionText: string,
	objectText: string,
	attributes: { [string]: any }?,
	maxClickDist: number?
)
	if attributes then
		for k, v in pairs(attributes) do
			part:SetAttribute(k, v)
		end
	end

	if not part:FindFirstChildOfClass("ProximityPrompt") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = actionText
		prompt.ObjectText = objectText
		prompt.MaxActivationDistance = 14
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
	end

	if not part:FindFirstChildOfClass("ClickDetector") then
		local cd = Instance.new("ClickDetector")
		cd.MaxActivationDistance = maxClickDist or 26
		cd.Parent = part
	end
end

type GroundRingSpec = {
	Parent: Instance,
	Name: string,
	Position: Vector3,
	FloorY: number?,
	Diameter: number,
	RingColor: Color3,
	Title: string,
	Subtitle: string?,
	ActionText: string,
	StationType: string?,
	ExtraAttributes: { [string]: any }?,
	SkipInteractables: boolean?,
	ExistingModel: Model?,
}

local function createGlowingGroundRing(spec: GroundRingSpec): (Model, BasePart)
	local model = spec.ExistingModel or Instance.new("Model")
	if not spec.ExistingModel then
		model.Name = spec.Name
	end

	local groundY = spec.FloorY or T1_Y
	local cx = spec.Position.X
	local cz = spec.Position.Z
	local diameter = spec.Diameter
	local radius = diameter * 0.5

	local triggerDisc = createPart({
		Name = "RingTrigger",
		Size = Vector3.new(0.18, diameter, diameter),
		CFrame = CFrame.new(cx, groundY + 0.14, cz) * CFrame.Angles(0, 0, math.rad(90)),
		Color = spec.RingColor,
		Material = Enum.Material.Neon,
		Transparency = 0.72,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	local segCount = 18
	local segLen = 2 * radius * math.sin(math.pi / segCount) + 0.18
	for i = 1, segCount do
		local angle = (i - 1) * ((math.pi * 2) / segCount)
		local rx = cx + math.cos(angle) * radius
		local rz = cz + math.sin(angle) * radius
		local rimPos = Vector3.new(rx, groundY + 0.24, rz)
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		createPart({
			Name = "RingRim_" .. tostring(i),
			Size = Vector3.new(0.55, 0.22, segLen),
			CFrame = CFrame.lookAt(rimPos, rimPos + tangent),
			Color = spec.RingColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	if not spec.SkipInteractables then
		local attrs: { [string]: any } = {}
		if spec.StationType then
			attrs.StationType = spec.StationType
		end
		if spec.ExtraAttributes then
			for k, v in pairs(spec.ExtraAttributes) do
				attrs[k] = v
			end
		end
		attachInteractables(triggerDisc, spec.ActionText, spec.Title, attrs, 28)
	end

	attachFloatingLabel(triggerDisc, spec.Title, spec.Subtitle, spec.RingColor, Vector3.new(0, 5.2, 0), 95)

	if not model.PrimaryPart then
		model.PrimaryPart = triggerDisc
	end
	if not spec.ExistingModel then
		model.Parent = spec.Parent
	end
	return model, triggerDisc
end

-- ============================================================================
-- CENTRALIZED EXCLUSION ZONES & ZERO-CLIPPING PLACEMENT GUARD
-- ============================================================================
type ExclusionCircle = { X: number, Z: number, R: number }
type ExclusionBox = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }
type PathSegment2D = { AX: number, AZ: number, BX: number, BZ: number, HalfW: number }

local EXCLUSION_CIRCLES: { ExclusionCircle } = {
	-- Tier 1 Core Stations
	{ X = 1580, Z = 0, R = 40 }, -- Spawn Plaza
	{ X = 1542, Z = 0, R = 28 }, -- ReturnLobbyPortal
	{ X = 1625, Z = -52, R = 28 }, -- EggPedestal
	-- Tier 1 Capsule Corp Village & Town Houses (GENEROUS 26..42 stud radii — zero clipping!)
	{ X = 1625, Z = -198, R = 44 }, -- CapsuleCorp_MainHQ + side labs
	{ X = 1538, Z = -172, R = 28 }, -- CapsuleDome_Red
	{ X = 1712, Z = -188, R = 28 }, -- CapsuleDome_Gold
	{ X = 1672, Z = -252, R = 28 }, -- CapsuleObservationTower
	{ X = 1534, Z = -108, R = 28 }, -- WestCityHouse_1
	{ X = 1538, Z = -242, R = 28 }, -- WestCityHouse_2
	{ X = 1706, Z = -118, R = 30 }, -- WestCityHouse_3 (explicitly blocks (1712,-118)!)
	{ X = 1724, Z = -248, R = 28 }, -- WestCityHouse_4
	-- Tier 2 Mob Zones, Saiyan Pod Craters, Crags & Dragon Statues
	{ X = 1860, Z = 195, R = 54 }, -- MobZones[1] + Oasis + Pod Crater
	{ X = 1960, Z = -210, R = 50 }, -- MobZones[2] + Ruins + Pod Crater
	{ X = 2024, Z = -32, R = 24 }, -- StoneDragonStatue_North
	{ X = 2024, Z = 32, R = 24 }, -- StoneDragonStatue_South
	{ X = 1808, Z = -285, R = 34 }, -- T2 Crag 1
	{ X = 2025, Z = -295, R = 36 }, -- T2 Crag 2
	{ X = 1805, Z = 290, R = 34 }, -- T2 Crag 3
	{ X = 2015, Z = 285, R = 36 }, -- T2 Crag 4
	{ X = 1910, Z = -115, R = 26 }, -- T2 Crag 5
	{ X = 1960, Z = 130, R = 26 }, -- T2 Crag 6
	-- Tier 3 MobZone 3, Korin Tower, 7-Dragon Balls Altar & Horizon Peaks
	{ X = 2190, Z = 135, R = 50 }, -- MobZones[3] + Ruins + Pod Crater
	{ X = 2185, Z = -195, R = 42 }, -- Korin Tower Base
	{ X = 2215, Z = -72, R = 46 }, -- 7 Dragon Balls Altar
	{ X = 2290, Z = -265, R = 64 }, -- RidgePeak_T3North
	{ X = 2290, Z = 265, R = 64 }, -- RidgePeak_T3South
	-- Tier 4 Mountain Peaks
	{ X = 2645, Z = 0, R = 82 }, -- SummitPeak_EastCenter + Shenron
	{ X = 2615, Z = -155, R = 72 }, -- SummitPeak_EastNorth
	{ X = 2615, Z = 155, R = 72 }, -- SummitPeak_EastSouth
	{ X = 2520, Z = -215, R = 62 }, -- SummitPeak_FarNE
	{ X = 2520, Z = 215, R = 62 }, -- SummitPeak_FarSE
}

local EXCLUSION_BOXES: { ExclusionBox } = {
	-- Tier 1 Azure Lake, Beach, Pier, Kame House & Sailboat
	{ MinX = 1514, MaxX = 1748, MinZ = 98, MaxZ = 278 },
	-- Tier 4 Boss Arena, Bleachers & Tam Quan Gate
	{ MinX = 2406, MaxX = 2562, MinZ = -108, MaxZ = 108 },
	-- Inter-Tier Transition Ramps (generous safety envelopes)
	{ MinX = 1712, MaxX = 1784, MinZ = -114, MaxZ = -42 }, -- T1->T2 North
	{ MinX = 1712, MaxX = 1784, MinZ = 42, MaxZ = 114 }, -- T1->T2 South
	{ MinX = 2016, MaxX = 2092, MinZ = -38, MaxZ = 38 }, -- T2->T3 Sacred
	{ MinX = 2256, MaxX = 2344, MinZ = -40, MaxZ = 40 }, -- T3->T4 Royal
	-- Tier Cliff Riser Walls (keep props off exact cliff edges!)
	{ MinX = 1752, MaxX = 1784, MinZ = -295, MaxZ = 295 },
	{ MinX = 2062, MaxX = 2094, MinZ = -345, MaxZ = 345 },
	{ MinX = 2312, MaxX = 2346, MinZ = -305, MaxZ = 305 },
}

local PATH_SEGMENTS: { PathSegment2D } = {
	-- Tier 1 Sandy Dirt Paths (HalfW = RoadWidth/2 + 9 studs clearance)
	{ AX = 1538, AZ = 0, BX = 1655, BZ = 0, HalfW = 24 },
	{ AX = 1650, AZ = 0, BX = 1724, BZ = -78, HalfW = 25 },
	{ AX = 1650, AZ = 0, BX = 1724, BZ = 78, HalfW = 25 },
	{ AX = 1625, AZ = 0, BX = 1625, BZ = -165, HalfW = 22 },
	{ AX = 1624, AZ = 0, BX = 1624, BZ = 116, HalfW = 22 },
	-- Tier 2 Sandy Dirt Paths
	{ AX = 1770, AZ = -78, BX = 1930, BZ = -45, HalfW = 26 },
	{ AX = 1930, AZ = -45, BX = 2028, BZ = 0, HalfW = 26 },
	{ AX = 1770, AZ = 78, BX = 1930, BZ = 45, HalfW = 26 },
	{ AX = 1930, AZ = 45, BX = 2028, BZ = 0, HalfW = 26 },
	{ AX = 1860, AZ = 62, BX = 1860, BZ = 195, HalfW = 23 },
	{ AX = 1960, AZ = -40, BX = 1960, BZ = -210, HalfW = 23 },
	-- Tier 3 Sandy Dirt Paths
	{ AX = 2080, AZ = 0, BX = 2268, BZ = 0, HalfW = 28 },
	{ AX = 2215, AZ = 0, BX = 2215, BZ = -72, HalfW = 23 },
	{ AX = 2185, AZ = -72, BX = 2185, BZ = -172, HalfW = 22 },
	{ AX = 2190, AZ = 0, BX = 2190, BZ = 135, HalfW = 23 },
	-- Tier 4 Sandy Dirt Path
	{ AX = 2330, AZ = 0, BX = 2428, BZ = 0, HalfW = 28 },
}

local function pointToSegmentDist2D(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local dx = bx - ax
	local dz = bz - az
	local lenSq = dx * dx + dz * dz
	if lenSq < 0.0001 then
		return math.sqrt((px - ax) * (px - ax) + (pz - az) * (pz - az))
	end
	local t = math.clamp(((px - ax) * dx + (pz - az) * dz) / lenSq, 0, 1)
	local projX = ax + t * dx
	local projZ = az + t * dz
	return math.sqrt((px - projX) * (px - projX) + (pz - projZ) * (pz - projZ))
end

type PlacedProp = { X: number, Z: number, R: number }

local function isClearForTree(x: number, z: number, propRadius: number, placedProps: { PlacedProp }): boolean
	-- 1. Check all landmark/building exclusion circles
	for _, c in ipairs(EXCLUSION_CIRCLES) do
		local dx = x - c.X
		local dz = z - c.Z
		local minD = c.R + propRadius
		if dx * dx + dz * dz < minD * minD then
			return false
		end
	end
	-- 2. Check all rectangular exclusion zones (lake, boss arena, ramps, cliff borders)
	for _, b in ipairs(EXCLUSION_BOXES) do
		if x >= b.MinX - propRadius and x <= b.MaxX + propRadius and z >= b.MinZ - propRadius and z <= b.MaxZ + propRadius then
			return false
		end
	end
	-- 3. Check exact distance to all sandy dirt path corridors
	for _, seg in ipairs(PATH_SEGMENTS) do
		if pointToSegmentDist2D(x, z, seg.AX, seg.AZ, seg.BX, seg.BZ) < seg.HalfW + propRadius * 0.5 then
			return false
		end
	end
	-- 4. Check previously placed trees/rocks/arches so nothing ever clips into another prop!
	for _, p in ipairs(placedProps) do
		local dx = x - p.X
		local dz = z - p.Z
		local minD = p.R + propRadius
		if dx * dx + dz * dz < minD * minD then
			return false
		end
	end
	return true
end

-- ============================================================================
-- VIBRANT OPEN-WORLD TERRAIN HELPERS (GRASS-CAPPED CLIFFS, SANDY PATHS, RAMPS)
-- ============================================================================
local function buildGrassCappedCliffBlock(
	parent: Instance,
	name: string,
	centerX: number,
	centerZ: number,
	widthX: number,
	depthZ: number,
	bottomY: number,
	topY: number,
	grassColor: Color3?,
	rockColor: Color3?
): BasePart
	local capH = 2.5
	local rockH = math.max(1.2, (topY - bottomY) - capH)
	local rockCenterY = bottomY + rockH * 0.5
	local capCenterY = topY - capH * 0.5

	local rockBase = createPart({
		Name = name .. "_Rock",
		Size = Vector3.new(widthX, rockH, depthZ),
		Position = Vector3.new(centerX, rockCenterY, centerZ),
		Color = rockColor or COLOR_CLIFF_ROCK,
		Material = Enum.Material.Slate,
		CanCollide = true,
		CastShadow = true,
		Parent = parent,
	})

	createPart({
		Name = name .. "_GrassCap",
		Size = Vector3.new(widthX + 2.2, capH, depthZ + 2.2),
		Position = Vector3.new(centerX, capCenterY, centerZ),
		Color = grassColor or COLOR_GRASS_BRIGHT,
		Material = Enum.Material.LeafyGrass,
		CanCollide = true,
		CastShadow = true,
		Parent = parent,
	})

	return rockBase
end

local function buildRotatedGrassCappedCrag(
	parent: Instance,
	name: string,
	basePos: Vector3,
	widthX: number,
	height: number,
	depthZ: number,
	yawDeg: number,
	grassColor: Color3?
)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(basePos.X, basePos.Y, basePos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local capH = 2.5
	local rockH = math.max(2.0, height - capH)

	local rock = createPart({
		Name = "CragRock",
		Size = Vector3.new(widthX, rockH, depthZ),
		CFrame = cf * CFrame.new(0, rockH * 0.5, 0),
		Color = COLOR_CLIFF_ROCK,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "CragGrassCap",
		Size = Vector3.new(widthX + 2.0, capH, depthZ + 2.0),
		CFrame = cf * CFrame.new(0, rockH + capH * 0.5, 0),
		Color = grassColor or COLOR_GRASS_MID,
		Material = Enum.Material.LeafyGrass,
		CanCollide = true,
		Parent = model,
	})
	model.PrimaryPart = rock
	model.Parent = parent
end

local function buildSandyDirtPath(
	parent: Instance,
	name: string,
	startPos: Vector3,
	endPos: Vector3,
	width: number,
	floorY: number
)
	local pA = Vector3.new(startPos.X, floorY, startPos.Z)
	local pB = Vector3.new(endPos.X, floorY, endPos.Z)
	local delta = pB - pA
	local length = delta.Magnitude
	if length < 1.0 then
		return
	end
	local mid = (pA + pB) * 0.5
	local cf = CFrame.lookAt(mid, pB)

	createPart({
		Name = name,
		Size = Vector3.new(width, 0.9, length + width * 0.45),
		CFrame = cf * CFrame.new(0, -0.31, 0),
		Color = COLOR_SAND_PATH,
		Material = Enum.Material.Sand,
		CanCollide = true,
		CastShadow = false,
		Parent = parent,
	})

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = name .. "_Edge_" .. tostring(side),
			Size = Vector3.new(1.6, 0.85, length + width * 0.35),
			CFrame = cf * CFrame.new(side * (width * 0.5 + 0.5), -0.32, 0),
			Color = COLOR_SAND_CURB,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function buildSandyDirtPlaza(parent: Instance, name: string, centerX: number, centerZ: number, diameter: number, floorY: number)
	createPart({
		Name = name,
		Size = Vector3.new(0.95, diameter, diameter),
		CFrame = CFrame.new(centerX, floorY - 0.33, centerZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_SAND_PATH,
		Material = Enum.Material.Sand,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		CastShadow = false,
		Parent = parent,
	})
end

-- ============================================================================
-- INTER-TIER GRAND SANDY ROAD & STONE STAIRWAY RAMPS (ANGLE < 24 DEG, 100% SOLID)
-- ============================================================================
local function buildTierTransitionRamp(
	parent: Instance,
	name: string,
	xLow: number,
	xHigh: number,
	zCenter: number,
	yLow: number,
	yHigh: number,
	width: number,
	theme: string
)
	local model = Instance.new("Model")
	model.Name = name

	local runLen = xHigh - xLow
	local riseH = yHigh - yLow
	local midX = (xLow + xHigh) * 0.5
	local midY = (yLow + yHigh) * 0.5
	local rampCF = CFrame.lookAt(Vector3.new(midX, midY, zCenter), Vector3.new(xLow - 10, midY, zCenter))

	local roadColor = if theme == "Royal" then Color3.fromRGB(238, 224, 186) else COLOR_SAND_PATH
	local roadMat = if theme == "Royal" then Enum.Material.Marble else Enum.Material.Sand

	local mainSlope = createWedge({
		Name = "MainWalkSlope",
		Size = Vector3.new(width - 8.0, riseH, runLen),
		CFrame = rampCF,
		Color = roadColor,
		Material = roadMat,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	createPart({
		Name = "RampBaseFoundation",
		Size = Vector3.new(width + 4.0, 2.0, runLen + 2.0),
		CFrame = CFrame.new(midX, yLow - 1.0, zCenter),
		Color = COLOR_CLIFF_ROCK,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})

	local stepCount = math.max(10, math.floor(riseH * 0.7))
	local stepRun = runLen / stepCount
	local stepColorA = if theme == "Royal" then Color3.fromRGB(224, 212, 188) else COLOR_STONE_STEP
	local stepColorB = if theme == "Royal" then Color3.fromRGB(192, 48, 42) else Color3.fromRGB(154, 146, 136)

	for s = 1, stepCount do
		local frac = (s - 0.5) / stepCount
		local sx = xLow + frac * runLen
		local sTopY = yLow + riseH * (s / stepCount)
		local sH = math.max(1.2, sTopY - yLow)
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = string.format("SideStoneStep_%d_%d", s, side),
				Size = Vector3.new(stepRun + 0.8, sH, 4.4),
				Position = Vector3.new(sx, yLow + sH * 0.5, zCenter + side * (width * 0.5 - 2.0)),
				Color = if s % 2 == 0 then stepColorA else stepColorB,
				Material = Enum.Material.Cobblestone,
				CanCollide = true,
				Parent = model,
			})
		end
	end

	local pillarCount = 5
	for p = 0, pillarCount do
		local t = p / pillarCount
		local px = xLow + t * runLen
		local py = yLow + t * riseH
		for _, side in ipairs({ -1, 1 }) do
			local pz = zCenter + side * (width * 0.5 + 1.8)
			createPart({
				Name = string.format("RampPillarBase_%d_%d", p, side),
				Size = Vector3.new(3.8, (py - yLow) + 6.5, 3.8),
				Position = Vector3.new(px, yLow + ((py - yLow) + 6.5) * 0.5, pz),
				Color = if theme == "Royal" then Color3.fromRGB(238, 228, 204) else COLOR_CLIFF_LIGHT,
				Material = Enum.Material.Slate,
				CanCollide = true,
				Parent = model,
			})

			if theme == "Royal" then
				createPart({
					Name = string.format("RoyalPole_%d_%d", p, side),
					Size = Vector3.new(1.0, 14.0, 1.0),
					Position = Vector3.new(px, py + 13.0, pz),
					Color = Color3.fromRGB(232, 184, 52),
					Material = Enum.Material.Metal,
					CanCollide = true,
					Parent = model,
				})
				createPart({
					Name = string.format("RoyalBanner_%d_%d", p, side),
					Size = Vector3.new(4.2, 7.6, 0.85),
					Position = Vector3.new(px - 2.2, py + 15.6, pz),
					Color = if p % 2 == 0 then Color3.fromRGB(214, 42, 42) else Color3.fromRGB(246, 186, 42),
					Material = Enum.Material.Fabric,
					CanCollide = true,
					Parent = model,
				})
			else
				createPart({
					Name = string.format("RampLanternGlow_%d_%d", p, side),
					Size = Vector3.new(2.2, 2.4, 2.2),
					Position = Vector3.new(px, py + 7.7, pz),
					Color = if theme == "Sacred" then Color3.fromRGB(255, 204, 62) else Color3.fromRGB(92, 224, 255),
					Material = Enum.Material.Neon,
					CanCollide = true,
					Parent = model,
				})
				createPart({
					Name = string.format("RampLanternRoof_%d_%d", p, side),
					Size = Vector3.new(3.6, 1.0, 3.6),
					Position = Vector3.new(px, py + 9.4, pz),
					Color = Color3.fromRGB(196, 62, 48),
					Material = Enum.Material.Slate,
					CanCollide = true,
					Parent = model,
				})
			end
		end
	end

	if theme == "Royal" then
		createWedge({
			Name = "RoyalGoldCarpet",
			Size = Vector3.new(12.0, riseH, runLen),
			CFrame = rampCF * CFrame.new(0, 0.14, 0),
			Color = Color3.fromRGB(204, 42, 42),
			Material = Enum.Material.Fabric,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = mainSlope
	model.Parent = parent
end

local function buildStoneDragonStatue(parent: Instance, name: string, pos: Vector3, facingSign: number)
	local model = Instance.new("Model")
	model.Name = name
	local pl = createPart({
		Name = "DragonPlinth",
		Size = Vector3.new(9.0, 5.0, 9.0),
		Position = Vector3.new(pos.X, pos.Y + 2.5, pos.Z),
		Color = COLOR_CLIFF_DARK,
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "DragonPillarShaft",
		Size = Vector3.new(24.0, 5.4, 5.4),
		CFrame = CFrame.new(pos.X, pos.Y + 17.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_STONE_STEP,
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "DragonSculptedHead",
		Size = Vector3.new(8.5, 5.0, 7.2),
		Position = Vector3.new(pos.X - 1.5, pos.Y + 30.0, pos.Z),
		Color = Color3.fromRGB(64, 152, 84),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})
	for _, hSide in ipairs({ -1, 1 }) do
		createPart({
			Name = "DragonHorn_" .. tostring(hSide),
			Size = Vector3.new(1.4, 4.8, 1.4),
			CFrame = CFrame.new(pos.X + 1.5, pos.Y + 33.8, pos.Z + hSide * 2.4) * CFrame.Angles(math.rad(hSide * 18), 0, math.rad(-22)),
			Color = Color3.fromRGB(238, 224, 188),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
	end
	createPart({
		Name = "DragonPowerOrb",
		Size = Vector3.new(4.2, 4.2, 4.2),
		Position = Vector3.new(pos.X - 5.2, pos.Y + 30.0, pos.Z + facingSign * 0.2),
		Color = Color3.fromRGB(255, 178, 42),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	model.PrimaryPart = pl
	model.Parent = parent
end

-- ============================================================================
-- CHASM ESCAPE RAMPS + SHATTERED IMPACT DEBRIS + AUTOMATIC FALL TELEPORT
-- ============================================================================
local function buildChasmEscapeRamp(
	parent: Instance,
	name: string,
	cliffEdgePos: Vector3,
	outDirXZ: Vector3,
	topY: number
)
	local model = Instance.new("Model")
	model.Name = name

	local riseH = topY - CHASM_FLOOR_Y
	local runLen = math.max(40, math.ceil(riseH * 2.2))
	local midY = (topY + CHASM_FLOOR_Y) * 0.5
	local dir = Vector3.new(outDirXZ.X, 0, outDirXZ.Z).Unit
	local midXZ = cliffEdgePos + dir * (runLen * 0.5)
	local midPos = Vector3.new(midXZ.X, midY, midXZ.Z)
	local rampCF = CFrame.lookAt(midPos, midPos + dir * 20)

	local rampWedge = createWedge({
		Name = "EscapeDirtSlope",
		Size = Vector3.new(20.0, riseH, runLen),
		CFrame = rampCF,
		Color = COLOR_SAND_PATH,
		Material = Enum.Material.Sand,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	createPart({
		Name = "EscapeTopLanding",
		Size = Vector3.new(28.0, 1.6, 7.0),
		CFrame = rampCF * CFrame.new(0, riseH * 0.5 - 0.8, runLen * 0.5 + 3.0),
		Color = COLOR_SAND_PATH,
		Material = Enum.Material.Sand,
		CanCollide = true,
		Parent = model,
	})

	local stepCount = 10
	for st = 1, stepCount do
		local frac = (st - 0.5) / stepCount
		local zLocal = -runLen * 0.5 + frac * runLen
		local stepH = math.max(1.2, riseH * (st / stepCount))
		local sCol = if st % 2 == 0 then COLOR_CLIFF_ROCK else COLOR_CLIFF_LIGHT
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = string.format("EscapeRockStep_%d_%d", st, side),
				Size = Vector3.new(4.2, stepH, (runLen / stepCount) + 1.2),
				CFrame = rampCF * CFrame.new(side * 12.0, -riseH * 0.5 + stepH * 0.5, zLocal),
				Color = sCol,
				Material = Enum.Material.Slate,
				CanCollide = true,
				Parent = model,
			})
		end
	end

	for _, side in ipairs({ -1, 1 }) do
		local beaconBase = rampCF * CFrame.new(side * 14.5, -riseH * 0.5, -runLen * 0.5 - 2.0)
		createPart({
			Name = "EscapeBeaconBase_" .. tostring(side),
			Size = Vector3.new(3.6, 3.0, 3.6),
			CFrame = beaconBase * CFrame.new(0, 1.5, 0),
			Color = COLOR_CLIFF_DARK,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "EscapeBeaconOrb_" .. tostring(side),
			Size = Vector3.new(2.4, 3.6, 2.4),
			CFrame = beaconBase * CFrame.new(0, 4.8, 0),
			Color = Color3.fromRGB(82, 232, 255),
			Material = Enum.Material.Neon,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = rampWedge
	model.Parent = parent
end

local function buildChasmImpactDebrisField(parent: Instance)
	local debrisFolder = Instance.new("Folder")
	debrisFolder.Name = "ChasmShatteredDebris"
	debrisFolder.Parent = parent

	-- Scatter 90+ tilted concrete/asphalt road slabs, shattered rock splinters, rubble piles & glowing energy fissures across the chasm floor!
	local slots: { { X: number, Z: number } } = {}
	-- North Chasm Trench (Z = -655..-465, X = 1410..2810)
	for x = 1420, 2800, 95 do
		table.insert(slots, { X = x, Z = -595 + ((x % 3) - 1) * 32 })
		table.insert(slots, { X = x + 42, Z = -505 + ((x % 2) * 2 - 1) * 24 })
	end
	-- South Chasm Trench (Z = 465..655, X = 1410..2810)
	for x = 1420, 2800, 95 do
		table.insert(slots, { X = x + 22, Z = 595 + ((x % 3) - 1) * 32 })
		table.insert(slots, { X = x - 18, Z = 505 + ((x % 2) * 2 - 1) * 24 })
	end
	-- West Chasm Trench (X = 1385..1435, Z = -440..440)
	for z = -420, 420, 88 do
		if math.abs(z) > 45 and math.abs(z + 140) > 45 then
			table.insert(slots, { X = 1402 + (z % 17), Z = z })
		end
	end
	-- East Chasm Trench (X = 2785..2835, Z = -440..440)
	for z = -420, 420, 88 do
		if math.abs(z) > 55 and math.abs(z - 140) > 45 then
			table.insert(slots, { X = 2812 + (z % 15), Z = z })
		end
	end

	for i, sp in ipairs(slots) do
		-- Keep escape ramp lanes clear
		local clearRamp = true
		if math.abs(sp.X - 1610) < 34 or math.abs(sp.X - 1920) < 38 or math.abs(sp.X - 2205) < 42 or math.abs(sp.X - 2510) < 48 or math.abs(sp.X - 2080) < 34 then
			clearRamp = false
		end
		if clearRamp then
			local kind = i % 4
			local yaw = math.rad((i * 47) % 360)
			if kind == 0 then
				-- Fractured Asphalt & Concrete Slab jammed diagonally into the chasm floor!
				createPart({
					Name = "ChasmBrokenAsphalt_" .. tostring(i),
					Size = Vector3.new(18 + (i % 4) * 4, 2.2, 12 + (i % 3) * 3),
					CFrame = CFrame.new(sp.X, CHASM_FLOOR_Y + 2.8, sp.Z) * CFrame.Angles(math.rad(26 + (i % 3) * 11), yaw, math.rad(-18 + (i % 4) * 9)),
					Color = Color3.fromRGB(56, 60, 68),
					Material = Enum.Material.Concrete,
					CanCollide = true,
					Parent = debrisFolder,
				})
				createPart({
					Name = "ChasmRoadStripe_" .. tostring(i),
					Size = Vector3.new(10.0, 0.85, 1.0),
					CFrame = CFrame.new(sp.X, CHASM_FLOOR_Y + 3.9, sp.Z) * CFrame.Angles(math.rad(26 + (i % 3) * 11), yaw, math.rad(-18 + (i % 4) * 9)),
					Color = Color3.fromRGB(238, 198, 52),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = true,
					Parent = debrisFolder,
				})
			elseif kind == 1 then
				-- Uprooted Jagged Sandstone & Earth Splinter Cluster
				createPart({
					Name = "ChasmEarthSplinter_" .. tostring(i),
					Size = Vector3.new(11 + (i % 3) * 3, 12 + (i % 4) * 4, 9 + (i % 2) * 3),
					CFrame = CFrame.new(sp.X, CHASM_FLOOR_Y + 4.5, sp.Z) * CFrame.Angles(math.rad(-22 + (i % 3) * 14), yaw, math.rad(28)),
					Color = if i % 2 == 0 then COLOR_SANDSTONE_DEEP else COLOR_CLIFF_ROCK,
					Material = Enum.Material.Slate,
					CanCollide = true,
					Parent = debrisFolder,
				})
				createPart({
					Name = "ChasmRubbleBoulder_" .. tostring(i),
					Size = Vector3.new(7.5, 4.5, 6.5),
					CFrame = CFrame.new(sp.X + 9, CHASM_FLOOR_Y + 2.0, sp.Z - 6) * CFrame.Angles(math.rad(14), yaw, math.rad(-12)),
					Color = COLOR_CLIFF_DARK,
					Material = Enum.Material.Slate,
					CanCollide = true,
					Parent = debrisFolder,
				})
			elseif kind == 2 then
				-- Flickering Seismic Energy Rift Crack on the Chasm Floor + Ember Smoke
				local riftSlab = createPart({
					Name = "SeismicEnergyCrack_" .. tostring(i),
					Size = Vector3.new(26 + (i % 3) * 8, 1.1, 3.2),
					CFrame = CFrame.new(sp.X, CHASM_FLOOR_Y + 0.4, sp.Z) * CFrame.Angles(0, yaw, 0),
					Color = if i % 6 == 2 then Color3.fromRGB(72, 224, 255) else Color3.fromRGB(255, 146, 38),
					Material = Enum.Material.Neon,
					CanCollide = true,
					Parent = debrisFolder,
				})
				if i % 8 == 2 then
					attachSmokeAndFire(riftSlab, Vector3.new(0, 1.0, 0), true, 0.85)
				end
			else
				-- Shattered Concrete Pillar & Brick Rubble Mound
				createPart({
					Name = "ChasmRubbleMound_" .. tostring(i),
					Size = Vector3.new(15, 5.5, 13),
					CFrame = CFrame.new(sp.X, CHASM_FLOOR_Y + 2.2, sp.Z) * CFrame.Angles(0, yaw, 0),
					Color = Color3.fromRGB(82, 76, 72),
					Material = Enum.Material.Cobblestone,
					CanCollide = true,
					Parent = debrisFolder,
				})
				createPart({
					Name = "ChasmBrokenBeam_" .. tostring(i),
					Size = Vector3.new(16, 2.2, 2.2),
					CFrame = CFrame.new(sp.X + 3, CHASM_FLOOR_Y + 5.8, sp.Z) * CFrame.Angles(math.rad(18), yaw + 0.5, math.rad(-24)),
					Color = Color3.fromRGB(116, 120, 128),
					Material = Enum.Material.Concrete,
					CanCollide = true,
					Parent = debrisFolder,
				})
			end
		end
	end
end

-- Per-player debounce table for automatic chasm fall recovery
local lastChasmTeleportAt: { [number]: number } = {}
local chasmCleanupWired = false

local function wireChasmFallTeleport(realWorld: Instance)
	if not chasmCleanupWired then
		chasmCleanupWired = true
		Players.PlayerRemoving:Connect(function(plr: Player)
			lastChasmTeleportAt[plr.UserId] = nil
		end)
	end

	local groundFolder = realWorld:FindFirstChild("Ground")
	if not groundFolder then
		return
	end

	local function bindSensor(sensorPart: BasePart?)
		if not sensorPart or sensorPart:GetAttribute("ChasmTeleportWired") == true then
			return
		end
		sensorPart:SetAttribute("ChasmTeleportWired", true)

		sensorPart.Touched:Connect(function(hit: BasePart)
			if not hit or not hit.Parent then
				return
			end
			local character: Instance? = hit.Parent
			local player = if character then Players:GetPlayerFromCharacter(character) else nil
			if not player and character and character.Parent then
				character = character.Parent
				player = if character then Players:GetPlayerFromCharacter(character) else nil
			end
			if not player or not character or not character:IsA("Model") then
				return
			end

			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local hrp = character:FindFirstChild("HumanoidRootPart")
			if not humanoid or humanoid.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
				return
			end

			local now = os.clock()
			local lastTime = lastChasmTeleportAt[player.UserId]
			if lastTime and (now - lastTime) < 1.2 then
				return
			end
			lastChasmTeleportAt[player.UserId] = now

			local dbCfg = GameConfig.Worlds and GameConfig.Worlds.DragonBall
			local spawnPos = if dbCfg and dbCfg.SpawnPosition then dbCfg.SpawnPosition else Vector3.new(1580, 5, 0)

			-- Reset fall velocity and teleport cleanly to DragonBall SpawnPosition
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			character:PivotTo(CFrame.new(spawnPos + Vector3.new(0, 2.5, 0)))

			-- Brief glowing Ki warp ring flash on arrival (auto-cleaned after 0.55s, zero external asset IDs)
			local flash = Instance.new("Part")
			flash.Name = "ChasmRecoveryKiFlash"
			flash.Shape = Enum.PartType.Cylinder
			flash.Size = Vector3.new(0.4, 14.0, 14.0)
			flash.CFrame = CFrame.new(spawnPos.X, T1_Y + 0.4, spawnPos.Z) * CFrame.Angles(0, 0, math.rad(90))
			flash.Color = Color3.fromRGB(92, 224, 255)
			flash.Material = Enum.Material.Neon
			flash.Transparency = 0.35
			flash.Anchored = true
			flash.CanCollide = false
			flash.CastShadow = false
			flash.Parent = realWorld
			task.delay(0.55, function()
				if flash and flash.Parent then
					flash:Destroy()
				end
			end)
		end)
	end

	local trigger = groundFolder:FindFirstChild("ChasmFallTeleportTrigger")
	if trigger and trigger:IsA("BasePart") then
		bindSensor(trigger)
	end
	local abyssFloor = groundFolder:FindFirstChild("SeismicChasmAbyssFloor")
	if abyssFloor and abyssFloor:IsA("BasePart") then
		bindSensor(abyssFloor)
	end
end

-- ============================================================================
-- AUTHENTIC DRAGON BALL TREES, MUSHROOM ROCKS, ARCHES & MEADOW FLORA (100% SOLID CanCollide = true!)
-- ============================================================================
local DB_CANOPY_SHADES = {
	Color3.fromRGB(72, 188, 66),
	Color3.fromRGB(54, 166, 62),
	Color3.fromRGB(96, 206, 76),
	Color3.fromRGB(48, 148, 60),
}

local NAMEK_BULB_SHADES = {
	Color3.fromRGB(56, 178, 134),
	Color3.fromRGB(72, 198, 122),
	Color3.fromRGB(48, 164, 118),
}

-- Puffy Rounded Toriyama-Style Multi-Sphere Anime Tree (100% CanCollide = true, Canopy raised 11..13 studs!)
local function buildDragonBallRoundTree(parent: Instance, name: string, groundPos: Vector3, scale: number, yawDeg: number, tintIdx: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(groundPos.X, groundPos.Y, groundPos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local trunkH = math.max(11.0, 11.4 * scale)
	local trunkDiam = math.max(2.1, 2.5 * scale)

	local trunk = createPart({
		Name = "TreeTrunk",
		Size = Vector3.new(trunkH, trunkDiam, trunkDiam),
		CFrame = cf * CFrame.new(0, trunkH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_WOOD_TRUNK,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	-- Flared solid root base
	createPart({
		Name = "TreeRootBase",
		Size = Vector3.new(2.2, trunkDiam + 1.8, trunkDiam + 1.8),
		CFrame = cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(96, 62, 38),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	-- 2 Solid Angled Branches supporting the raised puffy crown
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "TreeBranch_" .. tostring(side),
			Size = Vector3.new(5.2 * scale, 1.2 * scale, 1.2 * scale),
			CFrame = cf * CFrame.new(side * 1.8 * scale, trunkH - 1.5, 0) * CFrame.Angles(0, 0, math.rad(side * 42)),
			Color = COLOR_WOOD_TRUNK,
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
	end

	local colA = DB_CANOPY_SHADES[(tintIdx % #DB_CANOPY_SHADES) + 1]
	local colB = DB_CANOPY_SHADES[((tintIdx + 1) % #DB_CANOPY_SHADES) + 1]
	local colC = DB_CANOPY_SHADES[((tintIdx + 2) % #DB_CANOPY_SHADES) + 1]

	-- 6 Soft Rounded Puffy Sphere Canopy Clusters (raised cleanly >= 10.5 studs off ground, CanCollide = true!)
	local crownBaseY = trunkH + 2.8 * scale
	local crownPuffs = {
		{ Off = Vector3.new(0, crownBaseY + 2.8 * scale, 0), Diam = 9.2 * scale, Col = colC },
		{ Off = Vector3.new(3.8 * scale, crownBaseY, 1.6 * scale), Diam = 7.4 * scale, Col = colA },
		{ Off = Vector3.new(-3.8 * scale, crownBaseY + 0.3 * scale, -1.4 * scale), Diam = 7.6 * scale, Col = colB },
		{ Off = Vector3.new(1.4 * scale, crownBaseY + 0.2 * scale, -3.8 * scale), Diam = 7.2 * scale, Col = colA },
		{ Off = Vector3.new(-1.6 * scale, crownBaseY - 0.1 * scale, 3.8 * scale), Diam = 7.0 * scale, Col = colB },
		{ Off = Vector3.new(0, crownBaseY + 5.6 * scale, 0), Diam = 6.2 * scale, Col = colC },
	}
	for pIdx, puff in ipairs(crownPuffs) do
		createPart({
			Name = "CanopyPuff_" .. tostring(pIdx),
			Size = Vector3.new(puff.Diam, puff.Diam * 0.88, puff.Diam),
			CFrame = cf * CFrame.new(puff.Off),
			Color = puff.Col,
			Material = Enum.Material.LeafyGrass,
			Shape = Enum.PartType.Ball,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
	end

	model.PrimaryPart = trunk
	model.Parent = parent
end

-- Iconic Dragon Ball / Namekian Curved Bulb-Topped Tree (100% Solid CanCollide = true, Canopy >= 12 studs!)
local function buildNamekianBulbTree(parent: Instance, name: string, groundPos: Vector3, scale: number, yawDeg: number, tintIdx: number)
	local model = Instance.new("Model")
	model.Name = name
	local baseCF = CFrame.new(groundPos.X, groundPos.Y, groundPos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local segH = 4.6 * scale
	local segD = math.max(1.8, 2.2 * scale)
	local curCF = baseCF
	local firstSeg: BasePart? = nil

	for s = 1, 3 do
		local tilt = math.rad(if s == 1 then 4 elseif s == 2 then 8 else -6)
		local seg = createPart({
			Name = "NamekTrunk_" .. tostring(s),
			Size = Vector3.new(segH + 0.5, segD - (s - 1) * 0.2, segD - (s - 1) * 0.2),
			CFrame = curCF * CFrame.new(0, segH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(168, 134, 92),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
		if not firstSeg then
			firstSeg = seg
		end
		curCF = curCF * CFrame.new(0, segH, 0) * CFrame.Angles(tilt, 0, 0)
	end

	local bulbColA = NAMEK_BULB_SHADES[(tintIdx % #NAMEK_BULB_SHADES) + 1]
	local bulbColB = NAMEK_BULB_SHADES[((tintIdx + 1) % #NAMEK_BULB_SHADES) + 1]

	-- Main Iconic Round Bulb Crown + 2 Side Shoots (all CanCollide = true!)
	local mainDiam = 8.4 * scale
	createPart({
		Name = "NamekBulbMain",
		Size = Vector3.new(mainDiam, mainDiam, mainDiam),
		CFrame = curCF * CFrame.new(0, mainDiam * 0.42, 0),
		Color = bulbColA,
		Material = Enum.Material.LeafyGrass,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	for _, side in ipairs({ -1, 1 }) do
		local subDiam = 5.4 * scale
		createPart({
			Name = "NamekSubStalk_" .. tostring(side),
			Size = Vector3.new(4.2 * scale, 1.1, 1.1),
			CFrame = curCF * CFrame.new(side * 2.2 * scale, 0.8 * scale, 0) * CFrame.Angles(0, 0, math.rad(side * 38)),
			Color = Color3.fromRGB(168, 134, 92),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "NamekBulbSide_" .. tostring(side),
			Size = Vector3.new(subDiam, subDiam, subDiam),
			CFrame = curCF * CFrame.new(side * 4.5 * scale, 2.2 * scale, 0),
			Color = bulbColB,
			Material = Enum.Material.LeafyGrass,
			Shape = Enum.PartType.Ball,
			CanCollide = true,
			Parent = model,
		})
	end

	if firstSeg then
		model.PrimaryPart = firstSeg
	end
	model.Parent = parent
end

-- Tropical Coconut Palm Tree (100% Solid CanCollide = true, Raised Fronds >= 15 studs high!)
local function buildTropicalPalmTree(parent: Instance, name: string, groundPos: Vector3, scale: number, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local baseCF = CFrame.new(groundPos.X, groundPos.Y, groundPos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local segH = 4.6 * scale
	local segW = math.max(1.6, 1.9 * scale)
	local curCF = baseCF
	local firstTrunk: BasePart? = nil

	for s = 1, 4 do
		local tilt = math.rad(4 + s * 2.2)
		local seg = createPart({
			Name = "PalmTrunk_" .. tostring(s),
			Size = Vector3.new(segW - (s - 1) * 0.12, segH + 0.35, segW - (s - 1) * 0.12),
			CFrame = curCF * CFrame.new(0, segH * 0.5, 0),
			Color = if s % 2 == 0 then Color3.fromRGB(142, 98, 62) else Color3.fromRGB(124, 84, 52),
			Material = Enum.Material.Wood,
			CanCollide = true,
			Parent = model,
		})
		if not firstTrunk then
			firstTrunk = seg
		end
		curCF = curCF * CFrame.new(0, segH, 0) * CFrame.Angles(tilt, 0, 0)
	end

	-- 6 Solid Arching Tropical Palm Fronds high overhead (CanCollide = true!)
	for f = 1, 6 do
		local fAng = (f - 1) * (math.pi / 3)
		local frondCF = curCF * CFrame.Angles(0, fAng, 0) * CFrame.new(0, 0.8, 4.8 * scale) * CFrame.Angles(math.rad(-20), 0, 0)
		createPart({
			Name = "PalmFrond_" .. tostring(f),
			Size = Vector3.new(2.5 * scale, 0.9, 9.6 * scale),
			CFrame = frondCF,
			Color = if f % 2 == 0 then Color3.fromRGB(74, 192, 72) else Color3.fromRGB(56, 168, 64),
			Material = Enum.Material.LeafyGrass,
			CanCollide = true,
			Parent = model,
		})
	end

	-- Solid Coconuts tucked under palm crown (CanCollide = true!)
	for c = 1, 3 do
		local cAng = c * (math.pi * 2 / 3)
		createPart({
			Name = "Coconut_" .. tostring(c),
			Size = Vector3.new(1.4 * scale, 1.4 * scale, 1.4 * scale),
			CFrame = curCF * CFrame.new(math.cos(cAng) * 1.15 * scale, -0.5 * scale, math.sin(cAng) * 1.15 * scale),
			Color = Color3.fromRGB(98, 62, 34),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Ball,
			CanCollide = true,
			Parent = model,
		})
	end

	if firstTrunk then
		model.PrimaryPart = firstTrunk
	end
	model.Parent = parent
end

-- Iconic Dragon Ball Sandstone Mushroom Rock Formation (100% Solid CanCollide = true!)
local function buildDragonBallMushroomRock(parent: Instance, name: string, pos: Vector3, scale: number, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local stemH = 14.0 * scale
	local stemD = 6.2 * scale
	local capD = 14.5 * scale

	local stem = createPart({
		Name = "MushroomStem",
		Size = Vector3.new(stemH, stemD, stemD),
		CFrame = cf * CFrame.new(0, stemH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_SANDSTONE_DEEP,
		Material = Enum.Material.Sandstone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "MushroomBaseCollar",
		Size = Vector3.new(3.2 * scale, stemD * 1.4, stemD * 1.4),
		CFrame = cf * CFrame.new(0, 1.6 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_CLIFF_ROCK,
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "MushroomCapLower",
		Size = Vector3.new(4.2 * scale, capD, capD),
		CFrame = cf * CFrame.new(0, stemH + 1.6 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_SANDSTONE_WARM,
		Material = Enum.Material.Sandstone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "MushroomCapTopGrass",
		Size = Vector3.new(2.2 * scale, capD * 0.88, capD * 0.88),
		CFrame = cf * CFrame.new(0, stemH + 4.4 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_GRASS_BRIGHT,
		Material = Enum.Material.LeafyGrass,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	model.PrimaryPart = stem
	model.Parent = parent
end

-- Iconic Dragon Ball Natural Sandstone Rock Arch (100% Solid CanCollide = true, tall clear span!)
local function buildDragonBallRockArch(parent: Instance, name: string, pos: Vector3, yawDeg: number, scale: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local span = 24.0 * scale
	local h = 19.0 * scale

	local leftPillar = createPart({
		Name = "ArchPillar_L",
		Size = Vector3.new(7.5 * scale, h, 8.2 * scale),
		CFrame = cf * CFrame.new(-span * 0.5, h * 0.5, 0) * CFrame.Angles(0, 0, math.rad(-10)),
		Color = COLOR_SANDSTONE_DEEP,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ArchPillar_R",
		Size = Vector3.new(7.5 * scale, h, 8.2 * scale),
		CFrame = cf * CFrame.new(span * 0.5, h * 0.5, 0) * CFrame.Angles(0, 0, math.rad(10)),
		Color = COLOR_SANDSTONE_DEEP,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ArchCrownSpan",
		Size = Vector3.new(span + 8.0 * scale, 5.2 * scale, 8.8 * scale),
		CFrame = cf * CFrame.new(0, h + 1.2 * scale, 0),
		Color = COLOR_SANDSTONE_WARM,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ArchGrassTuft",
		Size = Vector3.new(span + 5.0 * scale, 2.2 * scale, 7.6 * scale),
		CFrame = cf * CFrame.new(0, h + 4.4 * scale, 0),
		Color = COLOR_GRASS_BRIGHT,
		Material = Enum.Material.LeafyGrass,
		CanCollide = true,
		Parent = model,
	})

	model.PrimaryPart = leftPillar
	model.Parent = parent
end

-- Rounded Lush Bush, Moss Boulder & Wildflower Cluster (100% Solid CanCollide = true!)
local FLOWER_COLORS = {
	Color3.fromRGB(255, 224, 68),
	Color3.fromRGB(255, 118, 152),
	Color3.fromRGB(118, 212, 255),
	Color3.fromRGB(255, 162, 62),
}

local function buildMeadowBushAndFlowers(parent: Instance, name: string, pos: Vector3, seed: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad((seed * 53) % 360), 0)

	local mainBush = createPart({
		Name = "MeadowBushMain",
		Size = Vector3.new(5.2, 3.6, 5.2),
		CFrame = cf * CFrame.new(0, 1.4, 0),
		Color = DB_CANOPY_SHADES[(seed % #DB_CANOPY_SHADES) + 1],
		Material = Enum.Material.LeafyGrass,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "MeadowBushSide",
		Size = Vector3.new(3.8, 2.8, 3.8),
		CFrame = cf * CFrame.new(2.8, 1.1, 1.2),
		Color = DB_CANOPY_SHADES[((seed + 2) % #DB_CANOPY_SHADES) + 1],
		Material = Enum.Material.LeafyGrass,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "MossRock",
		Size = Vector3.new(4.4, 2.6, 3.8),
		CFrame = cf * CFrame.new(-2.8, 1.1, -1.4) * CFrame.Angles(0, math.rad(25), math.rad(8)),
		Color = COLOR_CLIFF_ROCK,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})

	-- Bright Anime Wildflower Blossoms perched on top of the solid bush
	local fCol = FLOWER_COLORS[(seed % #FLOWER_COLORS) + 1]
	for f = 1, 3 do
		local fAng = f * 2.1
		createPart({
			Name = "Wildflower_" .. tostring(f),
			Size = Vector3.new(1.0, 1.0, 1.0),
			CFrame = cf * CFrame.new(math.cos(fAng) * 1.7, 2.9, math.sin(fAng) * 1.7),
			Color = fCol,
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Ball,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = mainBush
	model.Parent = parent
end

-- ============================================================================
-- TIER 1 LANDMARKS: CAPSULE CORP HQ (WITH "C" LOGO & SIGN), OBSERVATION TOWER, TOWN HOUSES, KAME COVE & SAILBOAT
-- ============================================================================
local function buildCapsuleDomeHouse(
	parent: Instance,
	name: string,
	pos: Vector3,
	radius: number,
	accentColor: Color3,
	isMainHQ: boolean
)
	local model = Instance.new("Model")
	model.Name = name
	local floorY = pos.Y

	local basePlinth = createPart({
		Name = "CapsulePlinth",
		Size = Vector3.new(radius * 2.25, 2.2, radius * 2.25),
		Position = Vector3.new(pos.X, floorY + 1.1, pos.Z),
		Color = Color3.fromRGB(218, 224, 234),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "CapsuleMainDome",
		Size = Vector3.new(radius * 2.0, radius * 1.85, radius * 2.0),
		Position = Vector3.new(pos.X, floorY + radius * 0.65, pos.Z),
		Color = Color3.fromRGB(246, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "CapsuleAccentBand",
		Size = Vector3.new(3.2, radius * 2.08, radius * 2.08),
		CFrame = CFrame.new(pos.X, floorY + radius * 0.55, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = accentColor,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "CapsuleEntryHall",
		Size = Vector3.new(radius * 0.85, radius * 0.66, radius * 0.58),
		Position = Vector3.new(pos.X, floorY + radius * 0.34, pos.Z + radius * 0.92),
		Color = Color3.fromRGB(236, 240, 248),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "CapsuleEntryDoorGlass",
		Size = Vector3.new(radius * 0.46, radius * 0.46, 1.0),
		Position = Vector3.new(pos.X, floorY + radius * 0.28, pos.Z + radius * 1.18),
		Color = Color3.fromRGB(78, 198, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		CanCollide = true,
		Parent = model,
	})

	local capPart = createPart({
		Name = "CapsuleCrownCap",
		Size = Vector3.new(2.2, radius * 0.7, radius * 0.7),
		CFrame = CFrame.new(pos.X, floorY + radius * 1.56, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = accentColor,
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "CapsuleAntenna",
		Size = Vector3.new(1.1, 14.0, 1.1),
		Position = Vector3.new(pos.X, floorY + radius * 1.56 + 7.5, pos.Z),
		Color = Color3.fromRGB(212, 220, 232),
		Material = Enum.Material.Metal,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "CapsuleAntennaBeacon",
		Size = Vector3.new(2.2, 2.2, 2.2),
		Position = Vector3.new(pos.X, floorY + radius * 1.56 + 15.0, pos.Z),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})

	if isMainHQ then
		-- Iconic Front Facade "CAPSULE CORP" Signboard + Circular "C" Emblem!
		local facadeBanner = createPart({
			Name = "CapsuleCorpFacadeSign",
			Size = Vector3.new(24.0, 5.4, 1.4),
			Position = Vector3.new(pos.X, floorY + radius * 0.78, pos.Z + radius * 1.15),
			Color = Color3.fromRGB(24, 92, 198),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		attachSurfaceSign(facadeBanner, Enum.NormalId.Back, "CAPSULE CORP", Color3.fromRGB(24, 96, 206), Color3.fromRGB(255, 255, 255), "WEST CITY HQ")

		-- Iconic Circular "C" Logo Badge above the Banner
		local cBadge = createPart({
			Name = "CapsuleLogoC_Badge",
			Size = Vector3.new(1.6, 8.8, 8.8),
			CFrame = CFrame.new(pos.X, floorY + radius * 1.18, pos.Z + radius * 0.92) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(250, 252, 255),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
		local cPlaque = createPart({
			Name = "CapsuleLogoC_Face",
			Size = Vector3.new(6.8, 6.8, 1.0),
			Position = Vector3.new(pos.X, floorY + radius * 1.18, pos.Z + radius * 0.96),
			Color = Color3.fromRGB(24, 96, 206),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		attachSurfaceSign(cPlaque, Enum.NormalId.Back, "C", Color3.fromRGB(24, 96, 206), Color3.fromRGB(255, 232, 82), nil)
		local _ = cBadge

		-- Side Twin Laboratory Wings
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = "CapsuleLabWing_" .. tostring(side),
				Size = Vector3.new(radius * 1.15, radius * 1.05, radius * 1.15),
				Position = Vector3.new(pos.X + side * (radius * 1.25), floorY + radius * 0.42, pos.Z - 4),
				Color = Color3.fromRGB(242, 246, 252),
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				CanCollide = true,
				Parent = model,
			})
			createPart({
				Name = "CapsuleLabBand_" .. tostring(side),
				Size = Vector3.new(2.0, radius * 1.2, radius * 1.2),
				CFrame = CFrame.new(pos.X + side * (radius * 1.25), floorY + radius * 0.36, pos.Z - 4) * CFrame.Angles(0, 0, math.rad(90)),
				Color = if side == -1 then Color3.fromRGB(238, 66, 62) else Color3.fromRGB(248, 198, 48),
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Cylinder,
				CanCollide = true,
				Parent = model,
			})
		end
		attachFloatingLabel(capPart, "CAPSULE CORP", "WEST CITY HEADQUARTERS", Color3.fromRGB(82, 208, 255), Vector3.new(0, 12, 0), 175)
	end

	model.PrimaryPart = basePlinth
	model.Parent = parent
end

local function buildCapsuleObservationTower(parent: Instance, name: string, pos: Vector3)
	local model = Instance.new("Model")
	model.Name = name
	local y = pos.Y

	local base = createPart({
		Name = "ObsTowerBase",
		Size = Vector3.new(6.0, 26.0, 26.0),
		CFrame = CFrame.new(pos.X, y + 3.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(232, 238, 246),
		Material = Enum.Material.Concrete,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "ObsTowerShaft",
		Size = Vector3.new(82.0, 11.5, 11.5),
		CFrame = CFrame.new(pos.X, y + 46.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	for r = 1, 4 do
		createPart({
			Name = "ObsTowerRing_" .. tostring(r),
			Size = Vector3.new(2.2, 14.2, 14.2),
			CFrame = CFrame.new(pos.X, y + 18.0 + r * 16.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(48, 148, 245),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
	end

	createPart({
		Name = "ObsPodLower",
		Size = Vector3.new(5.5, 28.0, 28.0),
		CFrame = CFrame.new(pos.X, y + 86.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(244, 248, 254),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ObsPodGlassDeck",
		Size = Vector3.new(7.5, 25.5, 25.5),
		CFrame = CFrame.new(pos.X, y + 92.2, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(72, 204, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.22,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ObsPodRoofDome",
		Size = Vector3.new(26.0, 14.0, 26.0),
		Position = Vector3.new(pos.X, y + 97.5, pos.Z),
		Color = Color3.fromRGB(246, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ObsSpireMast",
		Size = Vector3.new(1.4, 20.0, 1.4),
		Position = Vector3.new(pos.X, y + 112.0, pos.Z),
		Color = Color3.fromRGB(218, 224, 234),
		Material = Enum.Material.Metal,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ObsSpireBeacon",
		Size = Vector3.new(3.2, 3.2, 3.2),
		Position = Vector3.new(pos.X, y + 123.0, pos.Z),
		Color = Color3.fromRGB(72, 224, 255),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})

	model.PrimaryPart = base
	model.Parent = parent
end

local function buildOrangeRoofTownHouse(parent: Instance, name: string, pos: Vector3, yawDeg: number, scale: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local w = 22 * scale
	local d = 18 * scale
	local h = 13 * scale

	local body = createPart({
		Name = "HouseWalls",
		Size = Vector3.new(w, h, d),
		CFrame = cf * CFrame.new(0, h * 0.5 + 1.0, 0),
		Color = Color3.fromRGB(246, 236, 214),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "HouseFoundation",
		Size = Vector3.new(w + 1.6, 2.0, d + 1.6),
		CFrame = cf * CFrame.new(0, 1.0, 0),
		Color = COLOR_CLIFF_LIGHT,
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		Parent = model,
	})

	local roofH = 7.5 * scale
	createWedge({
		Name = "RoofSlope_Front",
		Size = Vector3.new(w + 3.0, roofH, d * 0.5 + 2.0),
		CFrame = cf * CFrame.new(0, h + 1.0 + roofH * 0.5, d * 0.25 + 1.0) * CFrame.Angles(0, math.rad(180), 0),
		Color = Color3.fromRGB(236, 114, 46),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})
	createWedge({
		Name = "RoofSlope_Back",
		Size = Vector3.new(w + 3.0, roofH, d * 0.5 + 2.0),
		CFrame = cf * CFrame.new(0, h + 1.0 + roofH * 0.5, -(d * 0.25 + 1.0)),
		Color = Color3.fromRGB(224, 102, 38),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "RoofRidgeBeam",
		Size = Vector3.new(w + 3.4, 1.2, 1.6),
		CFrame = cf * CFrame.new(0, h + 1.0 + roofH + 0.2, 0),
		Color = Color3.fromRGB(196, 78, 32),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "HouseChimney",
		Size = Vector3.new(2.8, 7.5, 2.8),
		CFrame = cf * CFrame.new(w * 0.28, h + roofH + 0.5, -d * 0.16),
		Color = Color3.fromRGB(186, 86, 62),
		Material = Enum.Material.Brick,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "FrontDoor",
		Size = Vector3.new(3.8, 6.8, 1.0),
		CFrame = cf * CFrame.new(0, 5.2, d * 0.5 + 0.2),
		Color = Color3.fromRGB(134, 82, 46),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "FrontWindow_" .. tostring(side),
			Size = Vector3.new(3.8, 3.8, 1.0),
			CFrame = cf * CFrame.new(side * (w * 0.28), 7.8, d * 0.5 + 0.2),
			Color = Color3.fromRGB(118, 214, 255),
			Material = Enum.Material.Glass,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = body
	model.Parent = parent
end

local function buildAnimeSailboat(parent: Instance, name: string, waterCenter: Vector3, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(waterCenter.X, waterCenter.Y, waterCenter.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local hullMain = createPart({
		Name = "BoatHullMain",
		Size = Vector3.new(13.0, 5.2, 24.0),
		CFrame = cf * CFrame.new(0, 1.2, 0),
		Color = Color3.fromRGB(148, 92, 48),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = model,
	})
	createWedge({
		Name = "BoatBow_Bottom",
		Size = Vector3.new(11.6, 5.2, 11.0),
		CFrame = cf * CFrame.new(0, 1.2, -17.5) * CFrame.Angles(math.rad(180), 0, 0),
		Color = Color3.fromRGB(136, 82, 42),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatBowDeckCap",
		Size = Vector3.new(10.8, 1.2, 10.5),
		CFrame = cf * CFrame.new(0, 3.8, -16.5),
		Color = Color3.fromRGB(186, 134, 82),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatBowsprit",
		Size = Vector3.new(1.2, 1.2, 11.0),
		CFrame = cf * CFrame.new(0, 5.2, -23.5) * CFrame.Angles(math.rad(16), 0, 0),
		Color = Color3.fromRGB(168, 118, 68),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})

	createPart({
		Name = "BoatMainDeck",
		Size = Vector3.new(13.4, 1.1, 24.4),
		CFrame = cf * CFrame.new(0, 4.1, 0),
		Color = Color3.fromRGB(192, 142, 88),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatAftCabin",
		Size = Vector3.new(11.8, 5.2, 8.2),
		CFrame = cf * CFrame.new(0, 7.0, 8.2),
		Color = Color3.fromRGB(238, 228, 206),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatAftRoof",
		Size = Vector3.new(12.6, 1.2, 9.0),
		CFrame = cf * CFrame.new(0, 10.1, 8.2),
		Color = Color3.fromRGB(48, 132, 224),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = model,
	})

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "BoatGunwale_" .. tostring(side),
			Size = Vector3.new(1.1, 2.2, 24.0),
			CFrame = cf * CFrame.new(side * 6.2, 5.4, 0),
			Color = Color3.fromRGB(224, 182, 72),
			Material = Enum.Material.Wood,
			CanCollide = true,
			Parent = model,
		})
	end

	createPart({
		Name = "BoatMainMast",
		Size = Vector3.new(1.6, 34.0, 1.6),
		CFrame = cf * CFrame.new(0, 21.0, -2.5),
		Color = Color3.fromRGB(118, 76, 44),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatCrowsNest",
		Size = Vector3.new(4.2, 2.4, 4.2),
		CFrame = cf * CFrame.new(0, 32.5, -2.5),
		Color = Color3.fromRGB(152, 98, 54),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatMainYardarm",
		Size = Vector3.new(21.0, 1.2, 1.2),
		CFrame = cf * CFrame.new(0, 28.0, -3.5),
		Color = Color3.fromRGB(128, 82, 46),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatMainSailUpper",
		Size = Vector3.new(19.5, 9.5, 0.9),
		CFrame = cf * CFrame.new(0, 23.0, -4.8) * CFrame.Angles(math.rad(-14), 0, 0),
		Color = Color3.fromRGB(248, 246, 238),
		Material = Enum.Material.Fabric,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatMainSailLower",
		Size = Vector3.new(19.5, 9.5, 0.9),
		CFrame = cf * CFrame.new(0, 14.5, -4.8) * CFrame.Angles(math.rad(14), 0, 0),
		Color = Color3.fromRGB(242, 242, 236),
		Material = Enum.Material.Fabric,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatSailStripe",
		Size = Vector3.new(19.6, 3.0, 1.0),
		CFrame = cf * CFrame.new(0, 18.8, -5.8),
		Color = Color3.fromRGB(52, 152, 242),
		Material = Enum.Material.Fabric,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatForeMast",
		Size = Vector3.new(1.3, 24.0, 1.3),
		CFrame = cf * CFrame.new(0, 16.0, -13.5),
		Color = Color3.fromRGB(118, 76, 44),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatForeSail",
		Size = Vector3.new(13.5, 11.5, 0.9),
		CFrame = cf * CFrame.new(0, 17.5, -15.2) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = Color3.fromRGB(250, 248, 240),
		Material = Enum.Material.Fabric,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "BoatPennantFlag",
		Size = Vector3.new(0.85, 2.6, 8.2),
		CFrame = cf * CFrame.new(0, 36.8, 1.5) * CFrame.Angles(0, math.rad(14), 0),
		Color = Color3.fromRGB(236, 56, 52),
		Material = Enum.Material.Fabric,
		CanCollide = true,
		Parent = model,
	})

	model.PrimaryPart = hullMain
	model.Parent = parent
end

local function buildKameHouseAndAzureCove(parent: Instance)
	local coveModel = Instance.new("Model")
	coveModel.Name = "KameHouseAzureCove"

	local lakeCenterX = 1630
	local lakeCenterZ = 188
	local waterY = 1.45

	local lakeBed = createPart({
		Name = "AzureLakeBed",
		Size = Vector3.new(192, 2.4, 152),
		Position = Vector3.new(lakeCenterX, -3.6, lakeCenterZ),
		Color = Color3.fromRGB(196, 178, 128),
		Material = Enum.Material.Sand,
		CanCollide = true,
		CastShadow = false,
		Parent = coveModel,
	})

	createWedge({
		Name = "LakeShoreRamp_North",
		Size = Vector3.new(176, 4.4, 18),
		CFrame = CFrame.new(lakeCenterX, -0.2, 127) * CFrame.Angles(0, math.rad(180), 0),
		Color = COLOR_SAND_BEACH,
		Material = Enum.Material.Sand,
		CanCollide = true,
		Parent = coveModel,
	})
	createWedge({
		Name = "LakeShoreRamp_West",
		Size = Vector3.new(136, 4.4, 18),
		CFrame = CFrame.new(1549, -0.2, lakeCenterZ) * CFrame.Angles(0, math.rad(-90), 0),
		Color = COLOR_SAND_BEACH,
		Material = Enum.Material.Sand,
		CanCollide = true,
		Parent = coveModel,
	})

	createPart({
		Name = "AzureLakeWater",
		Size = Vector3.new(182, 0.9, 142),
		Position = Vector3.new(lakeCenterX, waterY - 0.45, lakeCenterZ),
		Color = Color3.fromRGB(42, 198, 228),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Reflectance = 0.22,
		CanCollide = false,
		CastShadow = false,
		Parent = coveModel,
	})

	local beachStrips = {
		{ Pos = Vector3.new(1630, 1.55, 112), Sz = Vector3.new(208, 1.2, 18) },
		{ Pos = Vector3.new(1630, 1.55, 264), Sz = Vector3.new(208, 1.2, 18) },
		{ Pos = Vector3.new(1532, 1.55, 188), Sz = Vector3.new(18, 1.2, 152) },
		{ Pos = Vector3.new(1728, 1.55, 188), Sz = Vector3.new(18, 1.2, 152) },
	}
	for bIdx, bs in ipairs(beachStrips) do
		createPart({
			Name = "GoldenSandBeach_" .. tostring(bIdx),
			Size = bs.Sz,
			Position = bs.Pos,
			Color = COLOR_SAND_BEACH,
			Material = Enum.Material.Sand,
			CanCollide = true,
			CastShadow = false,
			Parent = coveModel,
		})
	end

	createPart({
		Name = "KameWoodenPierDeck",
		Size = Vector3.new(12.0, 1.1, 48.0),
		Position = Vector3.new(1624, 2.35, 138),
		Color = COLOR_WOOD_PIER,
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = coveModel,
	})
	for pIdx = 0, 4 do
		local pz = 118 + pIdx * 10
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = string.format("PierPost_%d_%d", pIdx, side),
				Size = Vector3.new(1.4, 6.8, 1.4),
				Position = Vector3.new(1624 + side * 5.2, 0.2, pz),
				Color = Color3.fromRGB(108, 72, 42),
				Material = Enum.Material.Wood,
				CanCollide = true,
				Parent = coveModel,
			})
		end
	end

	local isletX = 1682
	local isletZ = 216
	createPart({
		Name = "KameSandIsletBase",
		Size = Vector3.new(6.0, 62.0, 62.0),
		CFrame = CFrame.new(isletX, -0.4, isletZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_SAND_BEACH,
		Material = Enum.Material.Sand,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = coveModel,
	})
	createPart({
		Name = "KameIsletBridge",
		Size = Vector3.new(44.0, 1.1, 8.5),
		CFrame = CFrame.lookAt(Vector3.new(1648, 2.55, 178), Vector3.new(isletX, 2.55, isletZ)) * CFrame.Angles(0, math.rad(90), 0),
		Color = COLOR_WOOD_PIER,
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = coveModel,
	})

	local khY = 2.6
	createPart({
		Name = "KameHousePorch",
		Size = Vector3.new(26.0, 1.6, 22.0),
		Position = Vector3.new(isletX, khY + 0.8, isletZ),
		Color = Color3.fromRGB(168, 114, 68),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = coveModel,
	})
	local khWalls = createPart({
		Name = "KameHouseBody",
		Size = Vector3.new(20.0, 12.5, 16.0),
		Position = Vector3.new(isletX, khY + 7.8, isletZ),
		Color = Color3.fromRGB(252, 232, 236),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = coveModel,
	})
	createWedge({
		Name = "KameRoof_North",
		Size = Vector3.new(23.0, 7.2, 10.5),
		CFrame = CFrame.new(isletX, khY + 17.6, isletZ - 5.25),
		Color = Color3.fromRGB(242, 86, 108),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = coveModel,
	})
	createWedge({
		Name = "KameRoof_South",
		Size = Vector3.new(23.0, 7.2, 10.5),
		CFrame = CFrame.new(isletX, khY + 17.6, isletZ + 5.25) * CFrame.Angles(0, math.rad(180), 0),
		Color = Color3.fromRGB(228, 74, 96),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = coveModel,
	})
	createPart({
		Name = "KameFrontDoor",
		Size = Vector3.new(3.8, 6.8, 1.0),
		Position = Vector3.new(isletX, khY + 5.0, isletZ - 8.1),
		Color = Color3.fromRGB(218, 48, 52),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = coveModel,
	})

	-- Iconic Bright Crimson & White "KAME HOUSE" Signboard above the Front Porch!
	local kameSign = createPart({
		Name = "KameHouseSignBoard",
		Size = Vector3.new(14.5, 3.8, 1.2),
		Position = Vector3.new(isletX, khY + 12.2, isletZ - 8.7),
		Color = Color3.fromRGB(224, 42, 54),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = coveModel,
	})
	attachSurfaceSign(kameSign, Enum.NormalId.Front, "KAME HOUSE", Color3.fromRGB(224, 42, 54), Color3.fromRGB(255, 248, 224), "MASTER ROSHI")
	attachFloatingLabel(khWalls, "KAME HOUSE", "MASTER ROSHI'S COVE", Color3.fromRGB(255, 132, 152), Vector3.new(0, 15.5, 0), 160)

	local palmSpots = {
		{ Pos = Vector3.new(isletX + 20, khY, isletZ - 14), Sc = 1.15, Yaw = 25 },
		{ Pos = Vector3.new(isletX + 22, khY, isletZ + 12), Sc = 1.25, Yaw = 130 },
		{ Pos = Vector3.new(isletX - 18, khY, isletZ + 18), Sc = 1.10, Yaw = 240 },
		{ Pos = Vector3.new(1532, T1_Y, 128), Sc = 1.2, Yaw = 45 },
		{ Pos = Vector3.new(1530, T1_Y, 195), Sc = 1.3, Yaw = 110 },
		{ Pos = Vector3.new(1534, T1_Y, 255), Sc = 1.15, Yaw = 310 },
		{ Pos = Vector3.new(1600, T1_Y, 266), Sc = 1.22, Yaw = 185 },
		{ Pos = Vector3.new(1690, T1_Y, 266), Sc = 1.18, Yaw = 75 },
		{ Pos = Vector3.new(1728, T1_Y, 155), Sc = 1.25, Yaw = 215 },
		{ Pos = Vector3.new(1726, T1_Y, 240), Sc = 1.12, Yaw = 35 },
	}
	for pIdx, ps in ipairs(palmSpots) do
		buildTropicalPalmTree(coveModel, "CovePalm_" .. tostring(pIdx), ps.Pos, ps.Sc, ps.Yaw)
	end

	buildAnimeSailboat(coveModel, "GrandAnimeSailboat", Vector3.new(1588, waterY, 186), 34)

	coveModel.PrimaryPart = lakeBed
	coveModel.Parent = parent
end

-- ============================================================================
-- TIER 2 & 3 LANDMARKS: SAIYAN POD CRATERS, KORIN TOWER, KAMI'S LOOKOUT, CRISP 7-DRAGON BALLS
-- ============================================================================
local function buildSaiyanPodCrater(parent: Instance, idx: number, zonePos: Vector3, floorY: number)
	local model = Instance.new("Model")
	model.Name = "SaiyanPodCrater_" .. tostring(idx)

	local podX = zonePos.X + (if idx == 1 then 24 else -24)
	local podZ = zonePos.Z + (if idx == 2 then -22 else 22)

	local craterFloor = createPart({
		Name = "CraterFloor",
		Size = Vector3.new(1.0, 22.0, 22.0),
		CFrame = CFrame.new(podX, floorY - 0.35, podZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(56, 52, 48),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	for r = 1, 8 do
		local ang = (r - 1) * (math.pi / 4)
		createPart({
			Name = "CraterRimRock_" .. tostring(r),
			Size = Vector3.new(5.2, 2.8 + (r % 2) * 1.2, 4.4),
			CFrame = CFrame.new(podX + math.cos(ang) * 10.5, floorY + 1.1, podZ + math.sin(ang) * 10.5)
				* CFrame.Angles(math.rad(16), -ang, math.rad(10)),
			Color = COLOR_CLIFF_DARK,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
	end

	local podBall = createPart({
		Name = "SaiyanSpacePod",
		Size = Vector3.new(8.6, 8.6, 8.6),
		CFrame = CFrame.new(podX, floorY + 3.2, podZ) * CFrame.Angles(math.rad(18), math.rad(idx * 55), math.rad(-14)),
		Color = Color3.fromRGB(238, 242, 248),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "SaiyanPodViewport",
		Size = Vector3.new(4.2, 4.2, 1.4),
		CFrame = podBall.CFrame * CFrame.new(0, 0.8, -3.8),
		Color = Color3.fromRGB(238, 42, 48),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = model,
	})

	attachSmokeAndFire(podBall, Vector3.new(0, 4.2, 0), true, 0.75)

	model.PrimaryPart = craterFloor
	model.Parent = parent
end

local function buildAncientRuinPillars(parent: Instance, name: string, centerPos: Vector3, floorY: number)
	local model = Instance.new("Model")
	model.Name = name
	local firstPillar: BasePart? = nil
	for i = 1, 5 do
		local ang = (i - 1) * (math.pi * 2 / 5) + 0.4
		local px = centerPos.X + math.cos(ang) * 34
		local pz = centerPos.Z + math.sin(ang) * 34
		local pH = 12 + (i % 3) * 6
		local col = createPart({
			Name = "RuinColumn_" .. tostring(i),
			Size = Vector3.new(pH, 4.4, 4.4),
			CFrame = CFrame.new(px, floorY + pH * 0.5, pz) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLOR_STONE_STEP,
			Material = Enum.Material.Cobblestone,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
		if not firstPillar then
			firstPillar = col
		end
		if i % 2 == 0 then
			createPart({
				Name = "FallenColumnPiece_" .. tostring(i),
				Size = Vector3.new(8.5, 3.8, 3.8),
				CFrame = CFrame.new(px + 5, floorY + 1.8, pz + 3) * CFrame.Angles(0, math.rad(i * 38), 0),
				Color = COLOR_CLIFF_LIGHT,
				Material = Enum.Material.Cobblestone,
				Shape = Enum.PartType.Cylinder,
				CanCollide = true,
				Parent = model,
			})
		end
	end
	if firstPillar then
		model.PrimaryPart = firstPillar
	end
	model.Parent = parent
end

local function buildKorinTowerAndKamisLookout(parent: Instance, basePos: Vector3)
	local model = Instance.new("Model")
	model.Name = "KorinTowerAndKamisLookout"
	local y = basePos.Y
	local towerH = 248.0

	local plinth = createPart({
		Name = "KorinBasePlinth",
		Size = Vector3.new(8.0, 32.0, 32.0),
		CFrame = CFrame.new(basePos.X, y + 4.0, basePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(218, 214, 206),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	local segs = 4
	local segH = towerH / segs
	for s = 1, segs do
		createPart({
			Name = "KorinPillarSeg_" .. tostring(s),
			Size = Vector3.new(segH + 0.5, 9.6, 9.6),
			CFrame = CFrame.new(basePos.X, y + (s - 0.5) * segH, basePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(246, 248, 252),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
	end

	local sanctuaryY = y + 195.0
	createPart({
		Name = "KorinSanctuarySphere",
		Size = Vector3.new(34.0, 22.0, 34.0),
		Position = Vector3.new(basePos.X, sanctuaryY, basePos.Z),
		Color = Color3.fromRGB(248, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "KorinSanctuaryGoldRing",
		Size = Vector3.new(3.0, 36.0, 36.0),
		CFrame = CFrame.new(basePos.X, sanctuaryY, basePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(242, 192, 62),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	local lookoutY = y + 252.0
	createPart({
		Name = "KamisLookoutLowerBowl",
		Size = Vector3.new(112.0, 38.0, 112.0),
		Position = Vector3.new(basePos.X, lookoutY - 14.0, basePos.Z),
		Color = Color3.fromRGB(240, 236, 226),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	local lookoutDeck = createPart({
		Name = "KamisLookoutDeck",
		Size = Vector3.new(5.0, 118.0, 118.0),
		CFrame = CFrame.new(basePos.X, lookoutY, basePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 244, 238),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "KamisLookoutGoldTrim",
		Size = Vector3.new(2.8, 121.0, 121.0),
		CFrame = CFrame.new(basePos.X, lookoutY + 1.2, basePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(242, 194, 58),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "TimeChamberPalace",
		Size = Vector3.new(34.0, 16.0, 24.0),
		Position = Vector3.new(basePos.X, lookoutY + 10.0, basePos.Z - 26.0),
		Color = Color3.fromRGB(248, 248, 252),
		Material = Enum.Material.Marble,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "TimeChamberRoofDome",
		Size = Vector3.new(28.0, 18.0, 22.0),
		Position = Vector3.new(basePos.X, lookoutY + 19.0, basePos.Z - 26.0),
		Color = Color3.fromRGB(238, 194, 62),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})

	for p = 1, 6 do
		local pAng = (p - 1) * (math.pi / 3)
		buildTropicalPalmTree(
			model,
			"LookoutPalm_" .. tostring(p),
			Vector3.new(basePos.X + math.cos(pAng) * 44, lookoutY + 2.5, basePos.Z + math.sin(pAng) * 44),
			1.25,
			p * 55
		)
	end

	attachFloatingLabel(lookoutDeck, "KAMI'S LOOKOUT", "KORIN SACRED SPIRE", Color3.fromRGB(255, 228, 112), Vector3.new(0, 26, 0), 380)

	model.PrimaryPart = plinth
	model.Parent = parent
end

-- Crisp Glowing Dragon Ball Builder with Bold 5-Pointed Crimson Stars (1..7 Stars)
local STAR_LAYOUTS: { [number]: { Vector2 } } = {
	[1] = { Vector2.new(0.5, 0.5) },
	[2] = { Vector2.new(0.32, 0.5), Vector2.new(0.68, 0.5) },
	[3] = { Vector2.new(0.5, 0.28), Vector2.new(0.30, 0.68), Vector2.new(0.70, 0.68) },
	[4] = { Vector2.new(0.32, 0.32), Vector2.new(0.68, 0.32), Vector2.new(0.32, 0.68), Vector2.new(0.68, 0.68) },
	[5] = { Vector2.new(0.28, 0.28), Vector2.new(0.72, 0.28), Vector2.new(0.5, 0.5), Vector2.new(0.28, 0.72), Vector2.new(0.72, 0.72) },
	[6] = { Vector2.new(0.28, 0.32), Vector2.new(0.5, 0.24), Vector2.new(0.72, 0.32), Vector2.new(0.28, 0.68), Vector2.new(0.5, 0.76), Vector2.new(0.72, 0.68) },
	[7] = { Vector2.new(0.5, 0.5), Vector2.new(0.5, 0.20), Vector2.new(0.76, 0.35), Vector2.new(0.76, 0.65), Vector2.new(0.5, 0.80), Vector2.new(0.24, 0.65), Vector2.new(0.24, 0.35) },
}

local function buildCrispDragonBall(parent: Instance, name: string, centerPos: Vector3, diam: number, starCount: number): Part
	local rad = diam * 0.5
	-- Golden Pedestal Cup underneath
	createPart({
		Name = name .. "_Cup",
		Size = Vector3.new(1.8, diam * 0.85, diam * 0.85),
		CFrame = CFrame.new(centerPos.X, centerPos.Y - rad - 0.5, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(224, 174, 52),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = parent,
	})
	-- Warm Glowing Translucent Amber-Orange Outer Dragon Ball Sphere
	local outerOrb = createPart({
		Name = name,
		Size = Vector3.new(diam, diam, diam),
		Position = centerPos,
		Color = Color3.fromRGB(255, 146, 20),
		Material = Enum.Material.Glass,
		Transparency = 0.16,
		Reflectance = 0.22,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = parent,
	})
	-- Soft Glowing Golden-Orange Inner Core
	createPart({
		Name = name .. "_Core",
		Size = Vector3.new(diam * 0.62, diam * 0.62, diam * 0.62),
		Position = centerPos,
		Color = Color3.fromRGB(255, 192, 48),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = parent,
	})

	-- Crisp 5-Pointed Crimson Stars displayed on West (-X), East (+X), North (-Z), South (+Z) and Top (+Y) faces via SurfaceGui!
	local pts = STAR_LAYOUTS[math.clamp(starCount, 1, 7)] or STAR_LAYOUTS[4]
	local starFaces = { Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Top }
	for _, face in ipairs(starFaces) do
		local sgui = Instance.new("SurfaceGui")
		sgui.Name = "Stars_" .. face.Name
		sgui.Face = face
		sgui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sgui.CanvasSize = Vector2.new(256, 256)
		sgui.LightInfluence = 0
		sgui.Adornee = outerOrb
		sgui.Parent = outerOrb

		for idx, pt in ipairs(pts) do
			local starLbl = Instance.new("TextLabel")
			starLbl.Name = "Star_" .. tostring(idx)
			starLbl.Size = UDim2.fromOffset(72, 72)
			starLbl.AnchorPoint = Vector2.new(0.5, 0.5)
			starLbl.Position = UDim2.fromScale(pt.X, pt.Y)
			starLbl.BackgroundTransparency = 1
			starLbl.Font = Enum.Font.FredokaOne
			starLbl.TextScaled = true
			starLbl.Text = "★"
			starLbl.TextColor3 = Color3.fromRGB(224, 18, 24)
			starLbl.Parent = sgui

			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(110, 8, 10)
			st.Thickness = 3
			st.Parent = starLbl
		end
	end

	return outerOrb
end

local function buildSevenDragonBallsAltar(parent: Instance, centerPos: Vector3)
	local model = Instance.new("Model")
	model.Name = "SevenDragonBallsAltar"
	local y = centerPos.Y

	local base = createPart({
		Name = "AltarStep1",
		Size = Vector3.new(1.8, 56.0, 56.0),
		CFrame = CFrame.new(centerPos.X, y + 0.9, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(194, 184, 166),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "AltarStep2",
		Size = Vector3.new(1.8, 44.0, 44.0),
		CFrame = CFrame.new(centerPos.X, y + 2.7, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(224, 214, 194),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "AltarCenterDais",
		Size = Vector3.new(1.6, 26.0, 26.0),
		CFrame = CFrame.new(centerPos.X, y + 4.4, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 232, 182),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	local dbOffsets = {
		{ Pos = Vector3.new(0, 8.6, 0), Stars = 4, Diam = 8.0 },
		{ Pos = Vector3.new(13.5, 7.2, 0), Stars = 1, Diam = 6.2 },
		{ Pos = Vector3.new(6.8, 7.2, 11.6), Stars = 2, Diam = 6.2 },
		{ Pos = Vector3.new(-6.8, 7.2, 11.6), Stars = 3, Diam = 6.2 },
		{ Pos = Vector3.new(-13.5, 7.2, 0), Stars = 5, Diam = 6.2 },
		{ Pos = Vector3.new(-6.8, 7.2, -11.6), Stars = 6, Diam = 6.2 },
		{ Pos = Vector3.new(6.8, 7.2, -11.6), Stars = 7, Diam = 6.2 },
	}

	for dIdx, db in ipairs(dbOffsets) do
		local bPos = Vector3.new(centerPos.X + db.Pos.X, y + db.Pos.Y, centerPos.Z + db.Pos.Z)
		local orb = buildCrispDragonBall(model, "DragonBall_" .. tostring(db.Stars) .. "Star", bPos, db.Diam, db.Stars)
		if dIdx == 1 then
			attachFloatingLabel(orb, "7 DRAGON BALLS ALTAR", "SHENRON SUMMONING SANCTUARY", Color3.fromRGB(255, 198, 42), Vector3.new(0, 9.5, 0), 175)
		end
	end

	for o = 1, 4 do
		local oAng = (o - 1) * (math.pi * 0.5) + math.pi * 0.25
		local ox = centerPos.X + math.cos(oAng) * 24
		local oz = centerPos.Z + math.sin(oAng) * 24
		createPart({
			Name = "AltarObelisk_" .. tostring(o),
			Size = Vector3.new(3.6, 16.0, 3.6),
			Position = Vector3.new(ox, y + 8.0, oz),
			Color = Color3.fromRGB(226, 218, 200),
			Material = Enum.Material.Marble,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "AltarObeliskCrystal_" .. tostring(o),
			Size = Vector3.new(2.4, 3.4, 2.4),
			Position = Vector3.new(ox, y + 17.8, oz),
			Color = Color3.fromRGB(255, 186, 42),
			Material = Enum.Material.Neon,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = base
	model.Parent = parent
end

-- ============================================================================
-- GIANT SHENRON DRAGON SCULPTURE COILING AROUND THE SUMMIT PEAK!
-- ============================================================================
local function buildGiantShenronSculpture(parent: Instance, peakCenter: Vector3)
	local model = Instance.new("Model")
	model.Name = "GiantShenronDragonSculpture"

	local emeraldGreen = Color3.fromRGB(34, 162, 68)
	local deepEmerald = Color3.fromRGB(24, 126, 54)
	local bellyGold = Color3.fromRGB(244, 206, 78)
	local spineCrimson = Color3.fromRGB(224, 72, 34)
	local hornIvory = Color3.fromRGB(244, 232, 196)

	local segCount = 34
	local prevPos: Vector3? = nil
	local firstSeg: BasePart? = nil
	local headPos = peakCenter + Vector3.new(-68, 255, 0)
	local headLook = Vector3.new(2480, 120, 0)

	for i = 1, segCount do
		local t = (i - 1) / (segCount - 1) -- 0 = lower tail, 1 = majestic head perched overlooking Boss Arena!
		local turns = t * math.pi * 3.15
		local coilRadius = 74.0 * (1.0 - t * 0.42)
		local sx = peakCenter.X + math.cos(turns) * coilRadius - (if t > 0.82 then (t - 0.82) * 190 else 0)
		local sy = peakCenter.Y + 42.0 + t * 218.0 + math.sin(t * math.pi * 4.0) * 6.0
		local sz = peakCenter.Z + math.sin(turns) * coilRadius
		local curPos = Vector3.new(sx, sy, sz)

		local segDiam = 14.5 - math.abs(t - 0.55) * 6.0
		local bodySphere = createPart({
			Name = "ShenronBody_" .. tostring(i),
			Size = Vector3.new(segDiam, segDiam, segDiam),
			Position = curPos,
			Color = if i % 2 == 0 then emeraldGreen else deepEmerald,
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Ball,
			CanCollide = true,
			Parent = model,
		})
		if not firstSeg then
			firstSeg = bodySphere
		end

		if prevPos then
			local mid = (prevPos + curPos) * 0.5
			local dist = (curPos - prevPos).Magnitude
			local segCF = CFrame.lookAt(mid, curPos)

			-- Smooth connecting emerald cylinder
			createPart({
				Name = "ShenronBridge_" .. tostring(i),
				Size = Vector3.new(dist + 2.5, segDiam * 0.92, segDiam * 0.92),
				CFrame = segCF * CFrame.Angles(0, math.rad(90), 0),
				Color = emeraldGreen,
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Cylinder,
				CanCollide = true,
				Parent = model,
			})
			-- Golden ribbed belly plate along underside
			createPart({
				Name = "ShenronBelly_" .. tostring(i),
				Size = Vector3.new(segDiam * 0.68, 2.2, dist * 0.85),
				CFrame = segCF * CFrame.new(0, -segDiam * 0.44, 0),
				Color = bellyGold,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = true,
				Parent = model,
			})
			-- Crimson-Gold Dorsal Spine Ridge along back
			createPart({
				Name = "ShenronSpine_" .. tostring(i),
				Size = Vector3.new(2.4, 5.2, dist * 0.72),
				CFrame = segCF * CFrame.new(0, segDiam * 0.52, 0),
				Color = if i % 3 == 0 then bellyGold else spineCrimson,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = true,
				Parent = model,
			})
		end

		-- 4 Dragon Claws gripping the mountain at t ~ 0.35 and t ~ 0.70
		if i == 12 or i == 24 then
			for _, side in ipairs({ -1, 1 }) do
				local armPos = curPos + Vector3.new(side * 12, -8, side * 8)
				createPart({
					Name = string.format("ShenronLimb_%d_%d", i, side),
					Size = Vector3.new(5.5, 14.0, 5.5),
					CFrame = CFrame.new(armPos) * CFrame.Angles(math.rad(25), 0, math.rad(side * -32)),
					Color = deepEmerald,
					Material = Enum.Material.SmoothPlastic,
					CanCollide = true,
					Parent = model,
				})
				createPart({
					Name = string.format("ShenronClaw_%d_%d", i, side),
					Size = Vector3.new(6.8, 3.2, 6.8),
					Position = armPos + Vector3.new(side * 4, -7.5, 0),
					Color = hornIvory,
					Material = Enum.Material.SmoothPlastic,
					CanCollide = true,
					Parent = model,
				})
			end
		end

		if i == segCount then
			headPos = curPos
		end
		prevPos = curPos
	end

	-- Majestic Sculpted Shenron Head facing West over the Tenkaichi Boss Arena!
	local headCF = CFrame.lookAt(headPos, headLook)
	createPart({
		Name = "ShenronCranium",
		Size = Vector3.new(18.0, 15.0, 22.0),
		CFrame = headCF,
		Color = emeraldGreen,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ShenronUpperSnout",
		Size = Vector3.new(13.5, 7.5, 18.0),
		CFrame = headCF * CFrame.new(0, 1.5, -18.0),
		Color = emeraldGreen,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ShenronLowerJaw",
		Size = Vector3.new(11.5, 4.5, 16.0),
		CFrame = headCF * CFrame.new(0, -6.2, -16.0) * CFrame.Angles(math.rad(14), 0, 0),
		Color = bellyGold,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})
	-- Glowing Crimson Eyes, Golden Antlers & Long Flowing Green Whiskers!
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "ShenronEye_" .. tostring(side),
			Size = Vector3.new(3.4, 2.8, 3.4),
			CFrame = headCF * CFrame.new(side * 7.8, 3.8, -8.5),
			Color = Color3.fromRGB(255, 36, 36),
			Material = Enum.Material.Neon,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "ShenronAntlerMain_" .. tostring(side),
			Size = Vector3.new(2.8, 22.0, 2.8),
			CFrame = headCF * CFrame.new(side * 7.5, 14.5, 5.0) * CFrame.Angles(math.rad(-26), 0, math.rad(side * -24)),
			Color = hornIvory,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "ShenronAntlerBranch_" .. tostring(side),
			Size = Vector3.new(2.0, 11.0, 2.0),
			CFrame = headCF * CFrame.new(side * 12.5, 19.0, 8.5) * CFrame.Angles(math.rad(-10), 0, math.rad(side * -48)),
			Color = hornIvory,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "ShenronWhisker_" .. tostring(side),
			Size = Vector3.new(28.0, 1.8, 1.8),
			CFrame = headCF * CFrame.new(side * 16.0, -1.5, -20.0) * CFrame.Angles(0, math.rad(side * -24), math.rad(side * 14)),
			Color = emeraldGreen,
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "ShenronFang_" .. tostring(side),
			Size = Vector3.new(1.6, 4.2, 1.6),
			CFrame = headCF * CFrame.new(side * 4.5, -2.5, -24.5),
			Color = Color3.fromRGB(255, 250, 236),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
	end

	-- Golden-Emerald Aura Halo floating around Shenron's Crest
	local auraHalo = createPart({
		Name = "ShenronAuraHalo",
		Size = Vector3.new(2.2, 34.0, 34.0),
		CFrame = headCF * CFrame.new(0, 6.0, 10.0) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 214, 58),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	attachFloatingLabel(auraHalo, "ETERNAL DRAGON SHENRON", "GUARDIAN OF DRAGON PLANET", Color3.fromRGB(118, 255, 128), Vector3.new(0, 24, 0), 420)

	if firstSeg then
		model.PrimaryPart = firstSeg
	end
	model.Parent = parent
end

-- ============================================================================
-- TIER 4 LANDMARKS: 100x100 GRAND TENKAICHI BOSS ARENA (WITH SIGNBOARD) & GRASS-CAPPED PEAKS
-- ============================================================================
local function buildTenkaichiBossArena(
	parent: Instance,
	modelName: string,
	centerPos: Vector3,
	floorY: number,
	sizeStuds: number,
	bossCfg: any
)
	local arenaModel = Instance.new("Model")
	arenaModel.Name = modelName

	local wallRed = Color3.fromRGB(196, 46, 42)
	local wallCream = Color3.fromRGB(244, 234, 214)
	local roofGold = Color3.fromRGB(228, 162, 46)

	createPart({
		Name = "CourtyardSubBase",
		Size = Vector3.new(sizeStuds + 14, 0.9, sizeStuds + 14),
		Position = Vector3.new(centerPos.X, floorY + 0.45, centerPos.Z),
		Color = Color3.fromRGB(186, 174, 152),
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		Parent = arenaModel,
	})
	createPart({
		Name = "CourtyardMidStep",
		Size = Vector3.new(sizeStuds + 7, 0.9, sizeStuds + 7),
		Position = Vector3.new(centerPos.X, floorY + 1.25, centerPos.Z),
		Color = Color3.fromRGB(218, 206, 182),
		Material = Enum.Material.Marble,
		CanCollide = true,
		Parent = arenaModel,
	})
	local mainPad = createPart({
		Name = "BossPad",
		Size = Vector3.new(sizeStuds, 1.0, sizeStuds),
		Position = Vector3.new(centerPos.X, floorY + 1.9, centerPos.Z),
		Color = wallCream,
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = arenaModel,
	})

	local gridStep = sizeStuds / 8
	for g = -3, 3 do
		createPart({
			Name = "TileGridX_" .. tostring(g),
			Size = Vector3.new(sizeStuds - 2, 0.85, 0.8),
			Position = Vector3.new(centerPos.X, floorY + 2.02, centerPos.Z + g * gridStep),
			Color = Color3.fromRGB(168, 158, 144),
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = arenaModel,
		})
		createPart({
			Name = "TileGridZ_" .. tostring(g),
			Size = Vector3.new(0.8, 0.85, sizeStuds - 2),
			Position = Vector3.new(centerPos.X + g * gridStep, floorY + 2.02, centerPos.Z),
			Color = Color3.fromRGB(168, 158, 144),
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = arenaModel,
		})
	end

	local halfS = sizeStuds * 0.5
	local segLen = (sizeStuds - 24) * 0.5
	local offsetSpan = halfS - (segLen * 0.5)
	local wallSegs = {
		{ Pos = Vector3.new(centerPos.X - offsetSpan, floorY + 3.6, centerPos.Z - halfS), Sz = Vector3.new(segLen, 2.4, 2.2) },
		{ Pos = Vector3.new(centerPos.X + offsetSpan, floorY + 3.6, centerPos.Z - halfS), Sz = Vector3.new(segLen, 2.4, 2.2) },
		{ Pos = Vector3.new(centerPos.X - offsetSpan, floorY + 3.6, centerPos.Z + halfS), Sz = Vector3.new(segLen, 2.4, 2.2) },
		{ Pos = Vector3.new(centerPos.X + offsetSpan, floorY + 3.6, centerPos.Z + halfS), Sz = Vector3.new(segLen, 2.4, 2.2) },
		{ Pos = Vector3.new(centerPos.X + halfS, floorY + 3.6, centerPos.Z - offsetSpan), Sz = Vector3.new(2.2, 2.4, segLen) },
		{ Pos = Vector3.new(centerPos.X + halfS, floorY + 3.6, centerPos.Z + offsetSpan), Sz = Vector3.new(2.2, 2.4, segLen) },
		{ Pos = Vector3.new(centerPos.X - halfS, floorY + 3.6, centerPos.Z - offsetSpan), Sz = Vector3.new(2.2, 2.4, segLen) },
		{ Pos = Vector3.new(centerPos.X - halfS, floorY + 3.6, centerPos.Z + offsetSpan), Sz = Vector3.new(2.2, 2.4, segLen) },
	}
	for wIdx, ws in ipairs(wallSegs) do
		createPart({
			Name = "ArenaWall_" .. tostring(wIdx),
			Size = ws.Sz,
			Position = ws.Pos,
			Color = wallRed,
			Material = Enum.Material.Brick,
			CanCollide = true,
			Parent = arenaModel,
		})
		createPart({
			Name = "ArenaWallRoofCap_" .. tostring(wIdx),
			Size = Vector3.new(ws.Sz.X + 0.9, 0.9, ws.Sz.Z + 0.9),
			Position = ws.Pos + Vector3.new(0, 1.6, 0),
			Color = roofGold,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = arenaModel,
		})
	end

	for _, side in ipairs({ -1, 1 }) do
		local bleacherZ = centerPos.Z + side * (halfS + 15.0)
		for tier = 1, 5 do
			createPart({
				Name = string.format("BleacherTier_%d_%d", side, tier),
				Size = Vector3.new(sizeStuds - 8, 3.2, 4.8),
				Position = Vector3.new(centerPos.X, floorY + 1.6 + (tier - 1) * 3.2, bleacherZ + side * (tier - 1) * 4.8),
				Color = if tier % 2 == 0 then wallCream else Color3.fromRGB(206, 194, 172),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = arenaModel,
			})
		end
		createPart({
			Name = "BleacherCanopy_" .. tostring(side),
			Size = Vector3.new(sizeStuds - 4, 1.8, 24.0),
			Position = Vector3.new(centerPos.X, floorY + 23.5, bleacherZ + side * 10.0),
			Color = wallRed,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = arenaModel,
		})
		for p = -1, 1 do
			createPart({
				Name = string.format("BleacherPost_%d_%d", side, p),
				Size = Vector3.new(2.2, 16.0, 2.2),
				Position = Vector3.new(centerPos.X + p * (sizeStuds * 0.36), floorY + 14.5, bleacherZ + side * 18.0),
				Color = wallRed,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = true,
				Parent = arenaModel,
			})
		end
	end

	local gateCF = CFrame.new(centerPos.X - halfS - 2.0, floorY, centerPos.Z)
	local pillarOffsets = { -15.0, -7.0, 7.0, 15.0 }
	for pIdx, pOff in ipairs(pillarOffsets) do
		local pH = if (pIdx == 2 or pIdx == 3) then 25.0 else 18.5
		createPart({
			Name = "TamQuanPillar_" .. tostring(pIdx),
			Size = Vector3.new(2.8, pH, 2.8),
			CFrame = gateCF * CFrame.new(0, pH * 0.5, pOff),
			Color = wallRed,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = arenaModel,
		})
	end
	createPart({
		Name = "TamQuanSideRoof_N",
		Size = Vector3.new(5.0, 2.0, 12.5),
		CFrame = gateCF * CFrame.new(0, 19.0, -11.4),
		Color = roofGold,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = arenaModel,
	})
	createPart({
		Name = "TamQuanSideRoof_S",
		Size = Vector3.new(5.0, 2.0, 12.5),
		CFrame = gateCF * CFrame.new(0, 19.0, 11.4),
		Color = roofGold,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = arenaModel,
	})
	local centerRoof = createPart({
		Name = "TamQuanMainRoof",
		Size = Vector3.new(6.2, 3.0, 22.0),
		CFrame = gateCF * CFrame.new(0, 26.2, 0),
		Color = roofGold,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = arenaModel,
	})

	-- Crisp 3D + SurfaceGui "TENKAICHI BUDOKAI" Plaque facing West toward approaching players!
	local gateSign = createPart({
		Name = "TenkaichiGatePlaque",
		Size = Vector3.new(1.4, 5.2, 18.0),
		CFrame = gateCF * CFrame.new(-3.2, 22.8, 0),
		Color = Color3.fromRGB(186, 32, 32),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = arenaModel,
	})
	attachSurfaceSign(gateSign, Enum.NormalId.Left, "TENKAICHI BUDOKAI", Color3.fromRGB(186, 32, 32), Color3.fromRGB(255, 224, 72), "WORLD TOURNAMENT ARENA")
	attachFloatingLabel(
		centerRoof,
		"TENKAICHI BUDOKAI",
		"SUMMIT GRAND ARENA (100x100)",
		Color3.fromRGB(255, 220, 72),
		Vector3.new(0, 5.5, 0),
		190
	)

	if bossCfg and bossCfg.Boss then
		createPart({
			Name = "BossTrim",
			Size = Vector3.new(60, 0.24, 60),
			Position = Vector3.new(centerPos.X, floorY + 2.52, centerPos.Z),
			Color = bossCfg.Boss.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.55,
			CanCollide = false,
			Parent = arenaModel,
		})
		local bossRing = createPart({
			Name = "BossRing",
			Size = Vector3.new(0.18, 48, 48),
			CFrame = CFrame.new(centerPos.X, floorY + 2.66, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = bossCfg.Boss.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.52,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = arenaModel,
		})
		attachFloatingLabel(bossRing, string.upper(bossCfg.Boss.Name), "WORLD BOSS", bossCfg.Boss.Color, Vector3.new(0, 9.5, 0), 185)
	end

	arenaModel.PrimaryPart = mainPad
	arenaModel.Parent = parent
end

local function buildGrassCappedMountainPeak(
	parent: Instance,
	name: string,
	basePos: Vector3,
	baseRadius: number,
	height: number,
	yawDeg: number
)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(basePos.X, basePos.Y, basePos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local tiers = 5
	local curY = 0
	local firstPart: BasePart? = nil

	for t = 1, tiers do
		local frac = (t - 1) / (tiers - 1)
		local tierW = baseRadius * (2.0 - frac * 1.48)
		local tierD = baseRadius * (1.85 - frac * 1.38)
		local tierH = (height / tiers) * (if t == tiers then 1.25 else 1.0)
		local rockCol = if t % 2 == 0 then COLOR_CLIFF_ROCK else COLOR_CLIFF_DARK
		local grassCol = if t <= 2 then COLOR_GRASS_BRIGHT elseif t == 3 then COLOR_GRASS_MID else Color3.fromRGB(232, 238, 246)

		local tierRock = createPart({
			Name = "PeakRockTier_" .. tostring(t),
			Size = Vector3.new(tierW, tierH, tierD),
			CFrame = cf * CFrame.new((if t % 2 == 0 then 4 else -3), curY + tierH * 0.5, (if t % 2 == 0 then -3 else 4))
				* CFrame.Angles(0, math.rad(t * 17), 0),
			Color = rockCol,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
		if not firstPart then
			firstPart = tierRock
		end

		createPart({
			Name = "PeakCapTier_" .. tostring(t),
			Size = Vector3.new(tierW + 2.4, 2.8, tierD + 2.4),
			CFrame = tierRock.CFrame * CFrame.new(0, tierH * 0.5 + 1.0, 0),
			Color = grassCol,
			Material = if t <= 3 then Enum.Material.LeafyGrass else Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})

		curY += tierH
	end

	createPart({
		Name = "SummitMistCollar",
		Size = Vector3.new(baseRadius * 1.5, 4.5, baseRadius * 1.5),
		CFrame = cf * CFrame.new(0, height * 0.72, 0),
		Color = Color3.fromRGB(242, 248, 255),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.58,
		CanCollide = true,
		CastShadow = false,
		Parent = model,
	})

	if firstPart then
		model.PrimaryPart = firstPart
	end
	model.Parent = parent
end

local function buildSkyEnergyBeam(parent: Instance, name: string, pos: Vector3, beamColor: Color3, diameter: number)
	createPart({
		Name = name,
		Size = Vector3.new(360, diameter, diameter),
		CFrame = CFrame.new(pos.X, pos.Y + 180, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = beamColor,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
end

-- ============================================================================
-- EGG PEDESTAL (PRESERVES EXACT GACHA INTERACTABLE CONTRACT)
-- ============================================================================
local function buildEggPedestal(parent: Instance, eggCfg: any, ringColor: Color3)
	local pos: Vector3 = eggCfg.Position
	local floorY = T1_Y
	local eggModel = Instance.new("Model")
	eggModel.Name = "EggPedestal"

	local _, triggerDisc = createGlowingGroundRing({
		Parent = eggModel,
		Name = "EggRing",
		Position = pos,
		FloorY = floorY,
		Diameter = 14,
		RingColor = ringColor,
		Title = string.upper(eggCfg.DisplayName),
		Subtitle = string.format("%d GOLD • SUMMON", eggCfg.GoldCost),
		ActionText = "Open Egg",
		StationType = "Egg",
		ExtraAttributes = { WorldId = "DragonBall" },
		ExistingModel = eggModel,
	})

	local base = createPart({
		Name = "PedestalBase",
		Size = Vector3.new(1.0, 5.6, 5.6),
		CFrame = CFrame.new(pos.X, floorY + 0.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_CLIFF_ROCK,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Shape = Enum.PartType.Cylinder,
		Parent = eggModel,
	})
	createPart({
		Name = "PedestalTrim",
		Size = Vector3.new(0.28, 6.0, 6.0),
		CFrame = CFrame.new(pos.X, floorY + 1.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(64, 214, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = eggModel,
	})

	local podSphere = createPart({
		Name = "EggMesh",
		Size = Vector3.new(4.8, 4.8, 4.8),
		Position = Vector3.new(pos.X, pos.Y + 0.6, pos.Z),
		Color = Color3.fromRGB(246, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Shape = Enum.PartType.Ball,
		Parent = eggModel,
	})
	createPart({
		Name = "EggBand",
		Size = Vector3.new(2.4, 2.4, 0.9),
		Position = Vector3.new(pos.X, pos.Y + 0.8, pos.Z - 2.1),
		Color = Color3.fromRGB(235, 48, 64),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = eggModel,
	})
	createPart({
		Name = "EggTopCrest",
		Size = Vector3.new(1.4, 0.9, 1.4),
		Position = Vector3.new(pos.X, pos.Y + 3.0, pos.Z),
		Color = Color3.fromRGB(64, 214, 255),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = eggModel,
	})

	local eggClick = Instance.new("ClickDetector")
	eggClick.MaxActivationDistance = 28
	eggClick.Parent = podSphere

	local existingLabel = eggModel:FindFirstChild("StationLabel", true)
	if existingLabel and existingLabel:IsA("BillboardGui") then
		existingLabel.StudsOffsetWorldSpace = Vector3.new(0, 7.6, 0)
	end

	eggModel.PrimaryPart = base
	eggModel.Parent = parent
	local _ = triggerDisc
end

-- ============================================================================
-- RING 3: DENSE 2400 x 2400 RUINED METROPOLIS (BLOCKS, PARKS, SHOPS, CONTAINERS, BARRICADES, 44 TOWERS & KAIJU)
-- ============================================================================
local function buildDetailedVehicle(parent: Instance, name: string, cf: CFrame, kind: string, bodyColor: Color3, isBurning: boolean)
	local model = Instance.new("Model")
	model.Name = name

	local len = if kind == "Bus" then 22.0 elseif kind == "Truck" then 17.5 else 11.5
	local wid = if kind == "Bus" then 6.4 elseif kind == "Truck" then 6.0 else 5.4
	local bodyH = if kind == "Bus" then 5.2 else 2.2

	local chassis = createPart({
		Name = "VehicleChassis",
		Size = Vector3.new(wid, bodyH, len),
		CFrame = cf * CFrame.new(0, bodyH * 0.5 + 1.0, 0),
		Color = bodyColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})

	if kind == "Sedan" or kind == "Taxi" then
		createPart({
			Name = "VehicleCabin",
			Size = Vector3.new(wid - 0.6, 2.0, len * 0.52),
			CFrame = cf * CFrame.new(0, bodyH + 1.9, 0.4),
			Color = Color3.fromRGB(58, 86, 114),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "VehicleRoof",
			Size = Vector3.new(wid - 0.8, 0.85, len * 0.44),
			CFrame = cf * CFrame.new(0, bodyH + 3.0, 0.4),
			Color = bodyColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		if kind == "Taxi" then
			createPart({
				Name = "TaxiSign",
				Size = Vector3.new(2.0, 0.85, 1.0),
				CFrame = cf * CFrame.new(0, bodyH + 3.8, 0.4),
				Color = Color3.fromRGB(255, 224, 62),
				Material = Enum.Material.Neon,
				CanCollide = true,
				Parent = model,
			})
		end
	elseif kind == "Truck" then
		createPart({
			Name = "TruckCab",
			Size = Vector3.new(wid - 0.2, 4.2, 5.2),
			CFrame = cf * CFrame.new(0, 4.2, -len * 0.5 + 2.8),
			Color = bodyColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "TruckCargoBox",
			Size = Vector3.new(wid + 0.2, 5.6, len - 5.8),
			CFrame = cf * CFrame.new(0, 5.2, 2.8),
			Color = Color3.fromRGB(228, 232, 238),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = model,
		})
	else
		createPart({
			Name = "BusWindows",
			Size = Vector3.new(wid + 0.15, 2.0, len - 2.4),
			CFrame = cf * CFrame.new(0, 4.2, 0),
			Color = Color3.fromRGB(64, 96, 128),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			CanCollide = true,
			Parent = model,
		})
	end

	local wheelZ = len * 0.34
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			createPart({
				Name = string.format("Wheel_%d_%d", sx, sz),
				Size = Vector3.new(1.1, 2.2, 2.2),
				CFrame = cf * CFrame.new(sx * (wid * 0.5 + 0.1), 1.1, sz * wheelZ),
				Color = Color3.fromRGB(28, 30, 34),
				Material = Enum.Material.Slate,
				Shape = Enum.PartType.Cylinder,
				CanCollide = true,
				Parent = model,
			})
		end
	end

	if isBurning then
		attachSmokeAndFire(chassis, Vector3.new(0, bodyH * 0.6, -len * 0.25), true, 0.65)
	end

	model.PrimaryPart = chassis
	model.Parent = parent
end

local function buildBrokenOverpassBridge(parent: Instance, name: string, bridgePos: Vector3, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(bridgePos.X, T1_Y, bridgePos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local deck = createPart({
		Name = "OverpassMainDeck",
		Size = Vector3.new(36.0, 2.6, 92.0),
		CFrame = cf * CFrame.new(0, 14.0, -32.0) * CFrame.Angles(math.rad(-7), 0, 0),
		Color = Color3.fromRGB(72, 76, 84),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "OverpassSnappedSpan",
		Size = Vector3.new(34.0, 2.4, 48.0),
		CFrame = cf * CFrame.new(0, 5.2, 34.0) * CFrame.Angles(math.rad(-26), 0, math.rad(5)),
		Color = Color3.fromRGB(64, 68, 76),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})
	for _, px in ipairs({ -12.0, 12.0 }) do
		for _, pz in ipairs({ -60.0, -14.0 }) do
			createPart({
				Name = string.format("OverpassPier_%d_%d", px, pz),
				Size = Vector3.new(4.2, 22.0, 4.2),
				CFrame = cf * CFrame.new(px, 4.0, pz),
				Color = Color3.fromRGB(132, 136, 144),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = model,
			})
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "OverpassRail_" .. tostring(side),
			Size = Vector3.new(1.2, 2.6, 90.0),
			CFrame = deck.CFrame * CFrame.new(side * 17.4, 2.4, 0),
			Color = Color3.fromRGB(168, 174, 184),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
	end
	for r = -3, 3 do
		createPart({
			Name = "OverpassRebar_" .. tostring(r),
			Size = Vector3.new(0.85, 0.85, 9.0),
			CFrame = cf * CFrame.new(r * 4.5, 10.6, 14.0) * CFrame.Angles(math.rad(-18 + r * 4), math.rad(r * 6), 0),
			Color = Color3.fromRGB(32, 30, 34),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = model,
		})
	end

	buildDetailedVehicle(model, "BridgeTaxi", deck.CFrame * CFrame.new(-7.5, 1.3, 18.0) * CFrame.Angles(0, math.rad(16), 0), "Taxi", Color3.fromRGB(246, 198, 42), true)
	buildDetailedVehicle(model, "BridgeBus", deck.CFrame * CFrame.new(8.0, 1.3, -18.0) * CFrame.Angles(0, math.rad(-8), 0), "Bus", Color3.fromRGB(58, 128, 224), false)

	model.PrimaryPart = deck
	model.Parent = parent
end

-- Ruined 1-2 Story City Shop / Convenience Store / Gas Station filling empty urban blocks!
local function buildRuinedCityShop(parent: Instance, name: string, pos: Vector3, yawDeg: number, kind: string, idx: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, T1_Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Bright concrete urban lot sidewalk base
	local lotPad = createPart({
		Name = "ShopLotPavement",
		Size = Vector3.new(58.0, 1.2, 46.0),
		CFrame = cf * CFrame.new(0, 0.6, 0),
		Color = Color3.fromRGB(146, 152, 162),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})

	if kind == "GasStation" then
		-- Collapsed Gas Station Canopy + Fuel Pumps + Convenience Kiosk
		createPart({
			Name = "GasCanopyRoof",
			Size = Vector3.new(34.0, 2.2, 20.0),
			CFrame = cf * CFrame.new(0, 11.5, 6.0) * CFrame.Angles(math.rad(if idx % 2 == 0 then 12 else -9), 0, math.rad(6)),
			Color = Color3.fromRGB(224, 58, 52),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = model,
		})
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = "GasCanopyPillar_" .. tostring(side),
				Size = Vector3.new(2.2, 12.0, 2.2),
				CFrame = cf * CFrame.new(side * 12.0, 6.4, 6.0),
				Color = Color3.fromRGB(232, 236, 244),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = model,
			})
			createPart({
				Name = "FuelPump_" .. tostring(side),
				Size = Vector3.new(2.6, 5.0, 2.0),
				CFrame = cf * CFrame.new(side * 6.0, 3.6, 6.0),
				Color = Color3.fromRGB(58, 128, 224),
				Material = Enum.Material.Metal,
				CanCollide = true,
				Parent = model,
			})
		end
		local kiosk = createPart({
			Name = "GasKiosk",
			Size = Vector3.new(26.0, 11.0, 12.0),
			CFrame = cf * CFrame.new(0, 6.4, -12.0),
			Color = Color3.fromRGB(228, 224, 214),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
		attachSurfaceSign(kiosk, Enum.NormalId.Back, "FUEL 24H", Color3.fromRGB(218, 48, 42), Color3.fromRGB(255, 228, 68), nil)
		if idx % 2 == 0 then
			attachSmokeAndFire(kiosk, Vector3.new(4, 5.5, 0), true, 0.9)
		end
	else
		-- 2-Story Shattered Urban Storefront with Colorful Awning & Broken Roof
		local storeH = if kind == "TwoStory" then 24.0 else 14.0
		local wallCol = if idx % 3 == 0 then Color3.fromRGB(216, 198, 174) elseif idx % 3 == 1 then Color3.fromRGB(182, 192, 206) else Color3.fromRGB(204, 152, 134)
		local awningCol = if idx % 3 == 0 then Color3.fromRGB(48, 148, 232) elseif idx % 3 == 1 then Color3.fromRGB(232, 82, 62) else Color3.fromRGB(64, 178, 96)

		local shopBody = createPart({
			Name = "ShopBuilding",
			Size = Vector3.new(40.0, storeH, 26.0),
			CFrame = cf * CFrame.new(0, storeH * 0.5 + 1.0, -4.0),
			Color = wallCol,
			Material = Enum.Material.Brick,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "ShopAwning",
			Size = Vector3.new(38.0, 1.8, 6.2),
			CFrame = cf * CFrame.new(0, 10.5, 11.5) * CFrame.Angles(math.rad(16), 0, 0),
			Color = awningCol,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "ShopShatteredGlass",
			Size = Vector3.new(28.0, 7.2, 1.0),
			CFrame = cf * CFrame.new(0, 5.2, 9.2),
			Color = Color3.fromRGB(28, 36, 48),
			Material = Enum.Material.Glass,
			CanCollide = true,
			Parent = model,
		})
		local signBoard = createPart({
			Name = "ShopSignBoard",
			Size = Vector3.new(24.0, 3.6, 1.2),
			CFrame = cf * CFrame.new(0, 13.5, 9.4),
			Color = awningCol,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		local labelText = if idx % 3 == 0 then "MART 24H" elseif idx % 3 == 1 then "CAFE" else "WEST PLAZA"
		attachSurfaceSign(signBoard, Enum.NormalId.Back, labelText, awningCol, Color3.fromRGB(255, 250, 236), nil)
		local _ = shopBody
	end

	-- Scattered Brick & Concrete Rubble at Shop Edge
	createPart({
		Name = "ShopRubble",
		Size = Vector3.new(10.0, 3.6, 8.0),
		CFrame = cf * CFrame.new(20.0, 2.4, 14.0) * CFrame.Angles(math.rad(14), math.rad(35), math.rad(-10)),
		Color = Color3.fromRGB(108, 104, 102),
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		Parent = model,
	})

	model.PrimaryPart = lotPad
	model.Parent = parent
end

-- Overgrown Shattered Urban Pocket Park (cracked pavement, vibrant grass, benches, solid trees bursting through asphalt!)
local function buildRuinedUrbanPark(parent: Instance, name: string, pos: Vector3, yawDeg: number, idx: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, T1_Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local curbPad = createPart({
		Name = "ParkCurbBase",
		Size = Vector3.new(76.0, 1.4, 58.0),
		CFrame = cf * CFrame.new(0, 0.7, 0),
		Color = Color3.fromRGB(168, 174, 184),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ParkGrassLawn",
		Size = Vector3.new(66.0, 1.2, 48.0),
		CFrame = cf * CFrame.new(0, 1.35, 0),
		Color = COLOR_GRASS_MID,
		Material = Enum.Material.LeafyGrass,
		CanCollide = true,
		Parent = model,
	})

	-- Shattered Stone Fountain in Park Center
	createPart({
		Name = "ParkBrokenFountain",
		Size = Vector3.new(3.2, 16.0, 16.0),
		CFrame = cf * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_STONE_STEP,
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	-- 2 Wooden Park Benches
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "ParkBench_" .. tostring(side),
			Size = Vector3.new(8.0, 1.8, 2.4),
			CFrame = cf * CFrame.new(side * 16.0, 2.8, 12.0) * CFrame.Angles(0, math.rad(side * 15), 0),
			Color = Color3.fromRGB(148, 96, 54),
			Material = Enum.Material.Wood,
			CanCollide = true,
			Parent = model,
		})
	end

	-- 3 Solid Rounded Anime Trees growing wild inside the Ruined Park!
	local treeOffsets = { Vector3.new(-22, 1.9, -12), Vector3.new(22, 1.9, -10), Vector3.new(-18, 1.9, 14) }
	for tIdx, off in ipairs(treeOffsets) do
		local worldPos = (cf * CFrame.new(off)).Position
		buildDragonBallRoundTree(model, "ParkTree_" .. tostring(tIdx), worldPos, 1.05, idx * 45 + tIdx * 35, idx + tIdx)
	end

	model.PrimaryPart = curbPad
	model.Parent = parent
end

-- Military Barricades, Shipping Containers, Multi-Car Pileups & Scorched Bomb Craters!
local function buildMilitaryAndContainerBlock(parent: Instance, name: string, pos: Vector3, yawDeg: number, idx: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, T1_Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local pad = createPart({
		Name = "DepotConcretePad",
		Size = Vector3.new(68.0, 1.2, 52.0),
		CFrame = cf * CFrame.new(0, 0.6, 0),
		Color = Color3.fromRGB(132, 138, 148),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})

	local containerCols = {
		Color3.fromRGB(196, 54, 48),
		Color3.fromRGB(48, 112, 198),
		Color3.fromRGB(224, 134, 42),
		Color3.fromRGB(56, 134, 78),
	}

	-- 2 Stacked / Tilted Corrugated Shipping Containers
	createPart({
		Name = "ShippingContainer_Bottom",
		Size = Vector3.new(11.0, 10.5, 28.0),
		CFrame = cf * CFrame.new(-14.0, 6.4, -4.0) * CFrame.Angles(0, math.rad(10), 0),
		Color = containerCols[(idx % #containerCols) + 1],
		Material = Enum.Material.DiamondPlate,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "ShippingContainer_Top",
		Size = Vector3.new(11.0, 10.5, 28.0),
		CFrame = cf * CFrame.new(-12.0, 16.5, -2.0) * CFrame.Angles(math.rad(6), math.rad(-14), math.rad(8)),
		Color = containerCols[((idx + 1) % #containerCols) + 1],
		Material = Enum.Material.DiamondPlate,
		CanCollide = true,
		Parent = model,
	})

	-- Military Jersey Barriers & Sandbag Line
	for b = -2, 2 do
		createPart({
			Name = "JerseyBarrier_" .. tostring(b),
			Size = Vector3.new(7.5, 3.6, 2.4),
			CFrame = cf * CFrame.new(b * 9.5, 2.8, 18.0) * CFrame.Angles(0, math.rad(if b == 0 then 22 else 0), 0),
			Color = Color3.fromRGB(178, 182, 188),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
	end

	-- Scorched Bomb Crater + Crashed Vehicles
	local crater = createPart({
		Name = "UrbanBombCrater",
		Size = Vector3.new(1.2, 22.0, 22.0),
		CFrame = cf * CFrame.new(14.0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(34, 32, 34),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	attachSmokeAndFire(crater, Vector3.new(0, 1.0, 0), true, 0.85)

	buildDetailedVehicle(
		model,
		"PileupCar_1",
		cf * CFrame.new(18.0, 1.2, -12.0) * CFrame.Angles(0, math.rad(35), math.rad(170)),
		"Taxi",
		Color3.fromRGB(246, 198, 42),
		false
	)
	buildDetailedVehicle(
		model,
		"PileupCar_2",
		cf * CFrame.new(8.0, 1.2, 10.0) * CFrame.Angles(0, math.rad(-42), 0),
		"Truck",
		Color3.fromRGB(78, 96, 72),
		true
	)

	model.PrimaryPart = pad
	model.Parent = parent
end

local function buildDetailedSkyscraper(
	parent: Instance,
	name: string,
	pos: Vector3,
	width: number,
	depth: number,
	height: number,
	yawDeg: number,
	idx: number,
	mode: string
)
	local model = Instance.new("Model")
	model.Name = name

	local facades = {
		Color3.fromRGB(96, 106, 122),
		Color3.fromRGB(118, 114, 108),
		Color3.fromRGB(78, 92, 112),
		Color3.fromRGB(132, 126, 118),
	}
	local facadeCol = facades[(idx % #facades) + 1]
	local trimCol = Color3.fromRGB(64, 70, 82)
	local baseCF = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local bodyCF = baseCF
	local effectiveH = height
	if mode == "HeavyTilt" then
		local tiltDeg = 42 + (idx % 4) * 8
		bodyCF = baseCF * CFrame.new(0, 6.0, 0) * CFrame.Angles(math.rad(tiltDeg), 0, math.rad(12))
	elseif mode == "ToppledAcrossRoad" then
		local tiltDeg = 68 + (idx % 3) * 3
		bodyCF = baseCF * CFrame.new(0, width * 0.45, 0) * CFrame.Angles(math.rad(tiltDeg), 0, math.rad(-8))
	elseif mode == "SnappedInHalf" then
		effectiveH = height * 0.54
	end

	-- Raised light concrete plaza apron under each tower (eliminates bare dark grey ground!)
	createPart({
		Name = "TowerPlazaApron",
		Size = Vector3.new(width + 26.0, 1.2, depth + 26.0),
		CFrame = baseCF * CFrame.new(0, 0.6, 0),
		Color = Color3.fromRGB(142, 148, 158),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})

	local lobby = createPart({
		Name = "SkyscraperLobby",
		Size = Vector3.new(width + 4.0, 14.0, depth + 4.0),
		CFrame = baseCF * CFrame.new(0, 7.0, 0),
		Color = trimCol,
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "LobbyAwning",
		Size = Vector3.new(width * 0.6, 1.4, 8.0),
		CFrame = baseCF * CFrame.new(0, 11.5, depth * 0.5 + 4.5),
		Color = Color3.fromRGB(52, 60, 74),
		Material = Enum.Material.Metal,
		CanCollide = true,
		Parent = model,
	})

	local towerCore = createPart({
		Name = "SkyscraperCore",
		Size = Vector3.new(width, effectiveH, depth),
		CFrame = bodyCF * CFrame.new(0, effectiveH * 0.5, 0),
		Color = facadeCol,
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})

	local floorStep = 14.0
	local floors = math.max(3, math.floor(effectiveH / floorStep))
	for fl = 1, floors - 1 do
		local fy = fl * floorStep
		createPart({
			Name = "FloorBand_" .. tostring(fl),
			Size = Vector3.new(width + 2.4, 1.6, depth + 2.4),
			CFrame = bodyCF * CFrame.new(0, fy, 0),
			Color = trimCol,
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})

		local cols = 4
		local paneW = (width - 8.0) / cols
		for c = 1, cols do
			local cx = -width * 0.5 + 4.0 + (c - 0.5) * paneW
			local isLit = ((fl + c + idx) % 4 == 0)
			local isBroken = ((fl * 3 + c + idx) % 5 == 0)
			local wCol = if isBroken
				then Color3.fromRGB(16, 18, 24)
				elseif isLit then Color3.fromRGB(255, 224, 138)
				else Color3.fromRGB(68, 102, 138)
			local wMat = if isLit then Enum.Material.Neon else Enum.Material.Glass
			for _, side in ipairs({ -1, 1 }) do
				createPart({
					Name = string.format("Window_%d_%d_%d", fl, c, side),
					Size = Vector3.new(paneW - 2.2, 7.6, 1.0),
					CFrame = bodyCF * CFrame.new(cx, fy + 6.4, side * (depth * 0.5 + 0.1)),
					Color = wCol,
					Material = wMat,
					CanCollide = true,
					Parent = model,
				})
			end
		end
	end

	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			createPart({
				Name = string.format("CornerPillar_%d_%d", sx, sz),
				Size = Vector3.new(3.2, effectiveH + 1.0, 3.2),
				CFrame = bodyCF * CFrame.new(sx * (width * 0.5), effectiveH * 0.5, sz * (depth * 0.5)),
				Color = trimCol,
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = model,
			})
		end
	end

	if mode == "SnappedInHalf" then
		for r = 1, 10 do
			local rx = ((r % 5) - 2) * (width * 0.18)
			local rz = (if r <= 5 then -1 else 1) * (depth * 0.28)
			createPart({
				Name = "ExposedRebar_" .. tostring(r),
				Size = Vector3.new(0.9, 13.0 + (r % 3) * 4.0, 0.9),
				CFrame = bodyCF * CFrame.new(rx, effectiveH + 5.0, rz) * CFrame.Angles(math.rad(16 - r * 5), 0, math.rad(-22 + r * 6)),
				Color = Color3.fromRGB(26, 26, 30),
				Material = Enum.Material.Metal,
				CanCollide = true,
				Parent = model,
			})
		end
		local upperH = height * 0.44
		createPart({
			Name = "FallenUpperHalf",
			Size = Vector3.new(width - 2.0, upperH, depth - 2.0),
			CFrame = baseCF * CFrame.new(width * 0.85, depth * 0.42, 16.0) * CFrame.Angles(math.rad(78), math.rad(22), math.rad(-14)),
			Color = facadeCol,
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
		attachSmokeAndFire(towerCore, Vector3.new(0, effectiveH * 0.5, 0), true, 1.35)
	elseif mode == "TopBlast" then
		attachSmokeAndFire(towerCore, Vector3.new(0, effectiveH * 0.5, 0), true, 1.45)
	else
		createPart({
			Name = "RoofParapet",
			Size = Vector3.new(width + 1.5, 3.0, depth + 1.5),
			CFrame = bodyCF * CFrame.new(0, effectiveH + 1.5, 0),
			Color = trimCol,
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "RoofHVAC_1",
			Size = Vector3.new(width * 0.34, 6.0, depth * 0.32),
			CFrame = bodyCF * CFrame.new(-width * 0.2, effectiveH + 4.5, -depth * 0.16),
			Color = Color3.fromRGB(142, 148, 158),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "RoofWaterTank",
			Size = Vector3.new(8.5, 7.5, 7.5),
			CFrame = bodyCF * CFrame.new(width * 0.22, effectiveH + 6.5, depth * 0.18) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(168, 134, 96),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			CanCollide = true,
			Parent = model,
		})
	end

	for rb = 1, 4 do
		local rAng = rb * (math.pi * 0.5) + idx
		createPart({
			Name = "BuildingRubble_" .. tostring(rb),
			Size = Vector3.new(7.5 + (rb % 2) * 3.0, 3.4 + (rb % 3) * 1.4, 6.5),
			CFrame = baseCF * CFrame.new(math.cos(rAng) * (width * 0.65), 1.8, math.sin(rAng) * (depth * 0.65))
				* CFrame.Angles(math.rad(rb * 16), rAng, math.rad(12)),
			Color = Color3.fromRGB(98, 102, 110),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = lobby
	model.Parent = parent
end

local function buildGiantKaijuTitan(
	parent: Instance,
	name: string,
	pos: Vector3,
	lookTarget: Vector3,
	scaleHeight: number,
	kind: string
)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.lookAt(Vector3.new(pos.X, T1_Y, pos.Z), Vector3.new(lookTarget.X, T1_Y, lookTarget.Z))
	local s = scaleHeight / 100.0

	local bodyCol = if kind == "Oozaru"
		then Color3.fromRGB(72, 48, 36)
		elseif kind == "KaijuFlame" then Color3.fromRGB(48, 56, 66)
		else Color3.fromRGB(58, 44, 78)
	local eyeCol = if kind == "Oozaru"
		then Color3.fromRGB(255, 42, 42)
		elseif kind == "KaijuFlame" then Color3.fromRGB(255, 136, 36)
		else Color3.fromRGB(216, 68, 255)
	local hornCol = if kind == "Oozaru" then Color3.fromRGB(238, 228, 206) else Color3.fromRGB(255, 124, 48)

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "TitanLeg_" .. tostring(side),
			Size = Vector3.new(16 * s, 38 * s, 18 * s),
			CFrame = cf * CFrame.new(side * 14 * s, 19 * s, 0),
			Color = bodyCol,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
	end

	local torso = createPart({
		Name = "TitanTorso",
		Size = Vector3.new(44 * s, 46 * s, 28 * s),
		CFrame = cf * CFrame.new(0, 56 * s, 0) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = bodyCol,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "TitanArm_" .. tostring(side),
			Size = Vector3.new(14 * s, 44 * s, 14 * s),
			CFrame = cf * CFrame.new(side * 30 * s, 58 * s, -8 * s) * CFrame.Angles(math.rad(-35), 0, math.rad(side * -14)),
			Color = bodyCol,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
	end

	local headCF = cf * CFrame.new(0, 88 * s, -6 * s)
	createPart({
		Name = "TitanHead",
		Size = Vector3.new(26 * s, 24 * s, 26 * s),
		CFrame = headCF,
		Color = bodyCol,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "TitanSnout",
		Size = Vector3.new(16 * s, 10 * s, 16 * s),
		CFrame = headCF * CFrame.new(0, -4 * s, -15 * s),
		Color = if kind == "Oozaru" then Color3.fromRGB(168, 126, 104) else bodyCol,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "TitanEye_" .. tostring(side),
			Size = Vector3.new(4.8 * s, 2.8 * s, 2.0 * s),
			CFrame = headCF * CFrame.new(side * 6.5 * s, 3.2 * s, -13.0 * s),
			Color = eyeCol,
			Material = Enum.Material.Neon,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "TitanHorn_" .. tostring(side),
			Size = Vector3.new(4.2 * s, 16.0 * s, 4.2 * s),
			CFrame = headCF * CFrame.new(side * 10.0 * s, 15.0 * s, 0) * CFrame.Angles(math.rad(-14), 0, math.rad(side * -22)),
			Color = hornCol,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
	end

	for sp = 1, 4 do
		createPart({
			Name = "TitanSpine_" .. tostring(sp),
			Size = Vector3.new(5.5 * s, 11.0 * s, 8.0 * s),
			CFrame = cf * CFrame.new(0, (34 + sp * 12) * s, 16 * s) * CFrame.Angles(math.rad(28), 0, 0),
			Color = eyeCol,
			Material = Enum.Material.Neon,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = torso
	model.Parent = parent
end

-- ============================================================================
-- PUBLIC ENTRY POINT: 2400 x 2400 DRAGON BALL OPEN WORLD + DENSE RUINED METROPOLIS
-- ============================================================================
function DragonBallWorldBuilder.Build(realWorld: Instance)
	local worldCfg = GameConfig.Worlds.DragonBall
	if not worldCfg then
		return
	end

	local bossPos: Vector3 = worldCfg.BossPosition

	-- ------------------------------------------------------------------------
	-- 1. 4-TIER VIBRANT GRASS-CAPPED OPEN-WORLD TERRAIN, CHASM & OUTER CITY (Ground Folder)
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("Ground") then
		local groundFolder = Instance.new("Folder")
		groundFolder.Name = "Ground"
		groundFolder.Parent = realWorld

		-- TIER 1 (Y = 2.0, X = 1480..1770, Z = -290..290) split cleanly around Azure Lake Cavity
		buildGrassCappedCliffBlock(groundFolder, "Tier1_MainMeadow", 1625.0, -86.0, 290.0, 408.0, CHASM_FLOOR_Y, T1_Y, COLOR_GRASS_BRIGHT, COLOR_CLIFF_ROCK)
		buildGrassCappedCliffBlock(groundFolder, "Tier1_LakeWestBank", 1510.0, 204.0, 60.0, 172.0, CHASM_FLOOR_Y, T1_Y, COLOR_GRASS_MID, COLOR_CLIFF_ROCK)
		buildGrassCappedCliffBlock(groundFolder, "Tier1_LakeEastBank", 1745.0, 204.0, 50.0, 172.0, CHASM_FLOOR_Y, T1_Y, COLOR_GRASS_MID, COLOR_CLIFF_ROCK)
		buildGrassCappedCliffBlock(groundFolder, "Tier1_LakeSouthBank", 1630.0, 274.0, 180.0, 32.0, CHASM_FLOOR_Y, T1_Y, COLOR_GRASS_BRIGHT, COLOR_CLIFF_ROCK)

		-- TIER 2 (Y = 18.0, X = 1770..2080, Z = -340..340)
		buildGrassCappedCliffBlock(groundFolder, "Tier2_SaiyanBattlefields", 1925.0, 0.0, 310.0, 680.0, CHASM_FLOOR_Y, T2_Y, COLOR_GRASS_MID, COLOR_CLIFF_ROCK)

		-- TIER 3 (Y = 36.0, X = 2080..2330, Z = -300..300)
		buildGrassCappedCliffBlock(groundFolder, "Tier3_KarinSacredPlateau", 2205.0, 0.0, 250.0, 600.0, CHASM_FLOOR_Y, T3_Y, COLOR_GRASS_BRIGHT, COLOR_CLIFF_ROCK)

		-- TIER 4 SUMMIT (Y = 58.0, X = 2330..2690, Z = -240..240)
		buildGrassCappedCliffBlock(groundFolder, "Tier4_TenkaichiSummit", 2510.0, 0.0, 360.0, 480.0, CHASM_FLOOR_Y, T4_Y, COLOR_GRASS_MID, COLOR_CLIFF_DARK)

		-- Organic Grass-Capped Outer Foothill Terraces & Cliff Buttresses
		local organicTerraces = {
			{ Name = "Foothill_T1_West", X = 1448, Z = -120, W = 68, D = 220, TopY = -1.5, Col = COLOR_GRASS_DEEP },
			{ Name = "Foothill_T1_SW", X = 1455, Z = 165, W = 58, D = 190, TopY = -1.5, Col = COLOR_GRASS_DEEP },
			{ Name = "Foothill_T1_North", X = 1625, Z = -335, W = 240, D = 95, TopY = 0.0, Col = COLOR_GRASS_MID },
			{ Name = "Foothill_T1_South", X = 1625, Z = 335, W = 240, D = 95, TopY = 0.0, Col = COLOR_GRASS_MID },
			{ Name = "Foothill_T2_North", X = 1925, Z = -395, W = 270, D = 115, TopY = 10.0, Col = COLOR_GRASS_DEEP },
			{ Name = "Foothill_T2_South", X = 1925, Z = 395, W = 270, D = 115, TopY = 10.0, Col = COLOR_GRASS_DEEP },
			{ Name = "Foothill_T3_North", X = 2205, Z = -355, W = 220, D = 115, TopY = 24.0, Col = COLOR_GRASS_MID },
			{ Name = "Foothill_T3_South", X = 2205, Z = 355, W = 220, D = 115, TopY = 24.0, Col = COLOR_GRASS_MID },
			{ Name = "Foothill_T4_North", X = 2510, Z = -295, W = 300, D = 115, TopY = 40.0, Col = COLOR_GRASS_DEEP },
			{ Name = "Foothill_T4_South", X = 2510, Z = 295, W = 300, D = 115, TopY = 40.0, Col = COLOR_GRASS_DEEP },
			{ Name = "Foothill_T4_East", X = 2732, Z = 0, W = 90, D = 380, TopY = 42.0, Col = COLOR_GRASS_DEEP },
		}
		for _, ot in ipairs(organicTerraces) do
			buildGrassCappedCliffBlock(groundFolder, ot.Name, ot.X, ot.Z, ot.W, ot.D, CHASM_FLOOR_Y, ot.TopY, ot.Col, COLOR_CLIFF_DARK)
		end

		local riserCrags = {
			{ Pos = Vector3.new(1766, T1_Y, 0), W = 16, H = 16.5, D = 76, Yaw = 3 },
			{ Pos = Vector3.new(1766, T1_Y, -185), W = 18, H = 17.0, D = 135, Yaw = -4 },
			{ Pos = Vector3.new(1766, T1_Y, 185), W = 18, H = 17.0, D = 135, Yaw = 4 },
			{ Pos = Vector3.new(2076, T2_Y, -165), W = 18, H = 18.5, D = 240, Yaw = -3 },
			{ Pos = Vector3.new(2076, T2_Y, 165), W = 18, H = 18.5, D = 240, Yaw = 3 },
			{ Pos = Vector3.new(2326, T3_Y, -135), W = 20, H = 22.5, D = 190, Yaw = -3 },
			{ Pos = Vector3.new(2326, T3_Y, 135), W = 20, H = 22.5, D = 190, Yaw = 3 },
		}
		for cIdx, rc in ipairs(riserCrags) do
			buildRotatedGrassCappedCrag(groundFolder, "TierRiserCliff_" .. tostring(cIdx), rc.Pos, rc.W, rc.H, rc.D, rc.Yaw, COLOR_GRASS_BRIGHT)
		end

		-- INTER-TIER WIDE SANDY ROAD & GRAND STONE STAIRWAY RAMPS
		buildTierTransitionRamp(groundFolder, "Ramp_T1_to_T2_North", 1724, 1770, -78, T1_Y, T2_Y, 54, "Meadow")
		buildTierTransitionRamp(groundFolder, "Ramp_T1_to_T2_South", 1724, 1770, 78, T1_Y, T2_Y, 54, "Meadow")
		buildTierTransitionRamp(groundFolder, "Ramp_T2_to_T3_Sacred", 2028, 2080, 0, T2_Y, T3_Y, 50, "Sacred")
		buildTierTransitionRamp(groundFolder, "Ramp_T3_to_T4_Royal", 2268, 2330, 0, T3_Y, T4_Y, 56, "Royal")

		buildStoneDragonStatue(groundFolder, "StoneDragonStatue_North", Vector3.new(2024, T2_Y, -32), -1)
		buildStoneDragonStatue(groundFolder, "StoneDragonStatue_South", Vector3.new(2024, T2_Y, 32), 1)

		-- WIDE WINDING SANDY DIRT PATHS
		buildSandyDirtPlaza(groundFolder, "T1_SpawnPlaza", 1580, 0, 72, T1_Y)
		buildSandyDirtPath(groundFolder, "Path_T1_PortalToSpawn", Vector3.new(1538, T1_Y, 0), Vector3.new(1655, T1_Y, 0), 30, T1_Y)
		buildSandyDirtPath(groundFolder, "Path_T1_ForkNorth", Vector3.new(1650, T1_Y, 0), Vector3.new(1724, T1_Y, -78), 32, T1_Y)
		buildSandyDirtPath(groundFolder, "Path_T1_ForkSouth", Vector3.new(1650, T1_Y, 0), Vector3.new(1724, T1_Y, 78), 32, T1_Y)
		buildSandyDirtPath(groundFolder, "Path_T1_ToEggAndVillage", Vector3.new(1625, T1_Y, 0), Vector3.new(1625, T1_Y, -160), 26, T1_Y)
		buildSandyDirtPath(groundFolder, "Path_T1_ToKamePier", Vector3.new(1624, T1_Y, 0), Vector3.new(1624, T1_Y, 114), 26, T1_Y)

		buildSandyDirtPath(groundFolder, "Path_T2_NorthAvenue", Vector3.new(1770, T2_Y, -78), Vector3.new(1930, T2_Y, -45), 34, T2_Y)
		buildSandyDirtPath(groundFolder, "Path_T2_NorthToT3", Vector3.new(1930, T2_Y, -45), Vector3.new(2028, T2_Y, 0), 34, T2_Y)
		buildSandyDirtPath(groundFolder, "Path_T2_SouthAvenue", Vector3.new(1770, T2_Y, 78), Vector3.new(1930, T2_Y, 45), 34, T2_Y)
		buildSandyDirtPath(groundFolder, "Path_T2_SouthToT3", Vector3.new(1930, T2_Y, 45), Vector3.new(2028, T2_Y, 0), 34, T2_Y)
		buildSandyDirtPath(groundFolder, "Path_T2_Mob1Spur", Vector3.new(1860, T2_Y, 62), Vector3.new(1860, T2_Y, 195), 28, T2_Y)
		buildSandyDirtPlaza(groundFolder, "T2_Mob1DesertClearing", 1860, 195, 96, T2_Y)
		buildSandyDirtPath(groundFolder, "Path_T2_Mob2Spur", Vector3.new(1960, T2_Y, -40), Vector3.new(1960, T2_Y, -210), 28, T2_Y)
		buildSandyDirtPlaza(groundFolder, "T2_Mob2CanyonClearing", 1960, -210, 88, T2_Y)

		buildSandyDirtPath(groundFolder, "Path_T3_MainRoyal", Vector3.new(2080, T3_Y, 0), Vector3.new(2268, T3_Y, 0), 38, T3_Y)
		buildSandyDirtPath(groundFolder, "Path_T3_ToAltar", Vector3.new(2215, T3_Y, 0), Vector3.new(2215, T3_Y, -72), 28, T3_Y)
		buildSandyDirtPath(groundFolder, "Path_T3_ToKorin", Vector3.new(2185, T3_Y, -72), Vector3.new(2185, T3_Y, -172), 26, T3_Y)
		buildSandyDirtPath(groundFolder, "Path_T3_ToMob3", Vector3.new(2190, T3_Y, 0), Vector3.new(2190, T3_Y, 135), 28, T3_Y)
		buildSandyDirtPlaza(groundFolder, "T3_Mob3Clearing", 2190, 135, 86, T3_Y)

		buildSandyDirtPath(groundFolder, "Path_T4_SummitApproach", Vector3.new(2330, T4_Y, 0), Vector3.new(2428, T4_Y, 0), 38, T4_Y)

		-- 10 WIDE ISLAND CHASM ESCAPE RAMPS + 4 CITY CHASM RAMPS
		local islandEscapeRamps = {
			{ Name = "Escape_T1_West", Pos = Vector3.new(1480, T1_Y, 0), Dir = Vector3.new(-1, 0, 0), Y = T1_Y },
			{ Name = "Escape_T1_NW", Pos = Vector3.new(1610, T1_Y, -290), Dir = Vector3.new(0, 0, -1), Y = T1_Y },
			{ Name = "Escape_T1_SW", Pos = Vector3.new(1610, T1_Y, 290), Dir = Vector3.new(0, 0, 1), Y = T1_Y },
			{ Name = "Escape_T2_North", Pos = Vector3.new(1920, T2_Y, -340), Dir = Vector3.new(0, 0, -1), Y = T2_Y },
			{ Name = "Escape_T2_South", Pos = Vector3.new(1920, T2_Y, 340), Dir = Vector3.new(0, 0, 1), Y = T2_Y },
			{ Name = "Escape_T3_North", Pos = Vector3.new(2205, T3_Y, -300), Dir = Vector3.new(0, 0, -1), Y = T3_Y },
			{ Name = "Escape_T3_South", Pos = Vector3.new(2205, T3_Y, 300), Dir = Vector3.new(0, 0, 1), Y = T3_Y },
			{ Name = "Escape_T4_North", Pos = Vector3.new(2510, T4_Y, -240), Dir = Vector3.new(0, 0, -1), Y = T4_Y },
			{ Name = "Escape_T4_South", Pos = Vector3.new(2510, T4_Y, 240), Dir = Vector3.new(0, 0, 1), Y = T4_Y },
			{ Name = "Escape_T4_East", Pos = Vector3.new(2690, T4_Y, 0), Dir = Vector3.new(1, 0, 0), Y = T4_Y },
		}
		for _, er in ipairs(islandEscapeRamps) do
			buildChasmEscapeRamp(groundFolder, er.Name, er.Pos, er.Dir, er.Y)
		end

		buildChasmEscapeRamp(groundFolder, "Escape_City_West", Vector3.new(1360, T1_Y, -140), Vector3.new(1, 0, 0), T1_Y)
		buildChasmEscapeRamp(groundFolder, "Escape_City_East", Vector3.new(2860, T1_Y, 140), Vector3.new(-1, 0, 0), T1_Y)
		buildChasmEscapeRamp(groundFolder, "Escape_City_North", Vector3.new(2080, T1_Y, -680), Vector3.new(0, 0, 1), T1_Y)
		buildChasmEscapeRamp(groundFolder, "Escape_City_South", Vector3.new(2080, T1_Y, 680), Vector3.new(0, 0, -1), T1_Y)

		-- RING 2: SEISMIC CHASM ABYSS FLOOR (Top Y = -12.0) + FULL-TRENCH AUTOMATIC FALL TELEPORT SENSOR
		createPart({
			Name = "SeismicChasmAbyssFloor",
			Size = Vector3.new(1540, 4.0, 1400),
			Position = Vector3.new(2110, CHASM_FLOOR_Y - 2.0, 0),
			Color = Color3.fromRGB(40, 36, 46),
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = groundFolder,
		})
		-- Invisible touch sensor hovering cleanly at Y = -9.5 across the chasm floor to instantly return fallen players to DragonBall Spawn!
		createPart({
			Name = "ChasmFallTeleportTrigger",
			Size = Vector3.new(1510, 4.0, 1370),
			Position = Vector3.new(2110, CHASM_FLOOR_Y + 2.5, 0),
			Color = Color3.fromRGB(72, 214, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 1,
			CanCollide = false,
			CastShadow = false,
			Parent = groundFolder,
		})

		-- Shattered concrete, uprooted earth & flickering energy fissures across the Chasm Floor!
		buildChasmImpactDebrisField(groundFolder)

		-- RING 3: 2400 x 2400 RUINED MODERN METROPOLIS BASE
		local cityDecks = {
			{ Name = "CityAsphalt_North", Pos = Vector3.new(CENTER_X, 0.0, -940), Sz = Vector3.new(2400, 4.0, 520) },
			{ Name = "CityAsphalt_South", Pos = Vector3.new(CENTER_X, 0.0, 940), Sz = Vector3.new(2400, 4.0, 520) },
			{ Name = "CityAsphalt_West", Pos = Vector3.new(1180, 0.0, 0), Sz = Vector3.new(360, 4.0, 1360) },
			{ Name = "CityAsphalt_East", Pos = Vector3.new(3130, 0.0, 0), Sz = Vector3.new(540, 4.0, 1360) },
		}
		for _, deck in ipairs(cityDecks) do
			createPart({
				Name = deck.Name,
				Size = deck.Sz,
				Position = deck.Pos,
				Color = Color3.fromRGB(48, 52, 60),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				CastShadow = false,
				Parent = groundFolder,
			})
		end

		local retainingWalls = {
			{ Pos = Vector3.new(2110, -5.0, -680), Sz = Vector3.new(1500, 14.0, 14.0) },
			{ Pos = Vector3.new(2110, -5.0, 680), Sz = Vector3.new(1500, 14.0, 14.0) },
			{ Pos = Vector3.new(1360, -5.0, 0), Sz = Vector3.new(14.0, 14.0, 1360) },
			{ Pos = Vector3.new(2860, -5.0, 0), Sz = Vector3.new(14.0, 14.0, 1360) },
		}
		for wIdx, rw in ipairs(retainingWalls) do
			createPart({
				Name = "CityChasmRetainingWall_" .. tostring(wIdx),
				Size = rw.Sz,
				Position = rw.Pos,
				Color = COLOR_CLIFF_DARK,
				Material = Enum.Material.Slate,
				CanCollide = true,
				Parent = groundFolder,
			})
		end

		createGlowingGroundRing({
			Parent = groundFolder,
			Name = "ReturnLobbyPortal",
			Position = Vector3.new(1542, T1_Y, 0),
			FloorY = T1_Y,
			Diameter = 12,
			RingColor = Color3.fromRGB(48, 198, 255),
			Title = "LOBBY",
			Subtitle = "RETURN HUB",
			ActionText = "Return to Lobby",
			StationType = "Teleport",
			ExtraAttributes = { WorldId = "Lobby", TargetWorldId = "Lobby" },
		})
	end

	-- Always ensure the automatic chasm fall-teleport handler is wired on server startup!
	wireChasmFallTeleport(realWorld)

	-- ------------------------------------------------------------------------
	-- 2. OPEN-WORLD DRAGON BALL LANDMARKS, SHENRON, MUSHROOM ROCKS, ARCHES & 100% SOLID TREES
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("PlateauLandmarks") then
		local landmarksFolder = Instance.new("Folder")
		landmarksFolder.Name = "PlateauLandmarks"
		landmarksFolder.Parent = realWorld

		-- TIER 1 NORTH: West City Village, Capsule Corp HQ (with "C" Logo & Banner), Observation Tower & Town Houses
		buildCapsuleDomeHouse(landmarksFolder, "CapsuleCorp_MainHQ", Vector3.new(1625, T1_Y, -198), 22, Color3.fromRGB(48, 142, 245), true)
		buildCapsuleDomeHouse(landmarksFolder, "CapsuleDome_Red", Vector3.new(1538, T1_Y, -172), 14, Color3.fromRGB(238, 62, 66), false)
		buildCapsuleDomeHouse(landmarksFolder, "CapsuleDome_Gold", Vector3.new(1712, T1_Y, -188), 14, Color3.fromRGB(246, 196, 52), false)
		buildCapsuleObservationTower(landmarksFolder, "CapsuleObservationTower", Vector3.new(1672, T1_Y, -252))

		buildOrangeRoofTownHouse(landmarksFolder, "WestCityHouse_1", Vector3.new(1534, T1_Y, -108), 16, 1.0)
		buildOrangeRoofTownHouse(landmarksFolder, "WestCityHouse_2", Vector3.new(1538, T1_Y, -242), -12, 0.95)
		buildOrangeRoofTownHouse(landmarksFolder, "WestCityHouse_3", Vector3.new(1706, T1_Y, -118), -22, 1.05)
		buildOrangeRoofTownHouse(landmarksFolder, "WestCityHouse_4", Vector3.new(1724, T1_Y, -248), 28, 0.92)

		-- TIER 1 SOUTH: Azure Lake, Golden Sand Cove, Wooden Pier, Kame House (with "KAME HOUSE" Sign) & Large Sailboat
		buildKameHouseAndAzureCove(landmarksFolder)

		-- TIER 2: Grass-Capped Rock Crags, Desert Oasis Palms & Ancient Stone Ruin Pillars
		buildAncientRuinPillars(landmarksFolder, "T2_NorthRuins", Vector3.new(1960, T2_Y, -210), T2_Y)
		buildAncientRuinPillars(landmarksFolder, "T2_SouthRuins", Vector3.new(1860, T2_Y, 195), T2_Y)

		local t2Crags = {
			{ Pos = Vector3.new(1808, T2_Y, -285), W = 38, H = 26, D = 34, Yaw = 18 },
			{ Pos = Vector3.new(2025, T2_Y, -295), W = 44, H = 34, D = 38, Yaw = -22 },
			{ Pos = Vector3.new(1805, T2_Y, 290), W = 36, H = 24, D = 32, Yaw = -14 },
			{ Pos = Vector3.new(2015, T2_Y, 285), W = 42, H = 30, D = 36, Yaw = 26 },
			{ Pos = Vector3.new(1910, T2_Y, -115), W = 22, H = 14, D = 20, Yaw = 35 },
			{ Pos = Vector3.new(1960, T2_Y, 130), W = 24, H = 15, D = 22, Yaw = -28 },
		}
		for idx, cr in ipairs(t2Crags) do
			buildRotatedGrassCappedCrag(landmarksFolder, "T2_GrassCliffCrag_" .. tostring(idx), cr.Pos, cr.W, cr.H, cr.D, cr.Yaw, COLOR_GRASS_BRIGHT)
		end

		for p = 1, 8 do
			local pAng = (p - 1) * (math.pi / 4) + 0.3
			buildTropicalPalmTree(
				landmarksFolder,
				"T2_OasisPalm_" .. tostring(p),
				Vector3.new(1860 + math.cos(pAng) * 52, T2_Y, 195 + math.sin(pAng) * 52),
				1.18 + (p % 3) * 0.12,
				p * 48
			)
		end

		-- TIER 3: 248-Stud Pure White Korin Tower -> Floating Kami's Lookout & Crisp 7-Dragon Balls Altar
		buildKorinTowerAndKamisLookout(landmarksFolder, Vector3.new(2185, T3_Y, -195))
		buildSevenDragonBallsAltar(landmarksFolder, Vector3.new(2215, T3_Y, -72))
		buildAncientRuinPillars(landmarksFolder, "T3_SouthSanctuaryRuins", Vector3.new(2190, T3_Y, 135), T3_Y)

		-- TIER 4 & HORIZON: Grass-Capped Mountain Peaks + GIANT COILING SHENRON DRAGON SCULPTURE!
		buildGrassCappedMountainPeak(landmarksFolder, "SummitPeak_EastCenter", Vector3.new(2645, T4_Y, 0), 74, 275, 12)
		buildGiantShenronSculpture(landmarksFolder, Vector3.new(2645, T4_Y, 0))

		buildGrassCappedMountainPeak(landmarksFolder, "SummitPeak_EastNorth", Vector3.new(2615, T4_Y, -155), 64, 235, 26)
		buildGrassCappedMountainPeak(landmarksFolder, "SummitPeak_EastSouth", Vector3.new(2615, T4_Y, 155), 64, 230, -24)
		buildGrassCappedMountainPeak(landmarksFolder, "SummitPeak_FarNE", Vector3.new(2520, T4_Y, -215), 54, 198, -18)
		buildGrassCappedMountainPeak(landmarksFolder, "SummitPeak_FarSE", Vector3.new(2520, T4_Y, 215), 54, 195, 18)
		buildGrassCappedMountainPeak(landmarksFolder, "RidgePeak_T3North", Vector3.new(2290, T3_Y, -265), 56, 212, -16)
		buildGrassCappedMountainPeak(landmarksFolder, "RidgePeak_T3South", Vector3.new(2290, T3_Y, 265), 56, 206, 20)

		-- 4 Vibrant Sky Energy Beams piercing across all 4 Tiers
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_CyanT1", Vector3.new(1538, T1_Y + 24, -172), Color3.fromRGB(64, 224, 255), 5.5)
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_GoldT2", Vector3.new(2025, T2_Y + 34, -295), Color3.fromRGB(255, 214, 52), 6.5)
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_GalickT3", Vector3.new(2290, T3_Y + 195, -265), Color3.fromRGB(178, 72, 255), 6.0)
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_EmeraldT4", Vector3.new(2615, T4_Y + 215, 155), Color3.fromRGB(72, 245, 128), 6.5)

		-- ZERO-CLIPPING REGISTRY FOR ALL OPEN-WORLD TREES, MUSHROOM ROCKS, ARCHES, BUSHES & SCENIC DRAGON BALLS!
		local placedProps: { PlacedProp } = {}
		local floraFolder = Instance.new("Folder")
		floraFolder.Name = "OpenWorldDragonBallFlora"
		floraFolder.Parent = landmarksFolder

		-- (A) Iconic Dragon Ball Natural Sandstone Arches across Meadows (all validated through isClearForTree!)
		local archSpecs = {
			{ Pos = Vector3.new(1522, T1_Y, 64), Yaw = 24, Sc = 1.0 },
			{ Pos = Vector3.new(1842, T2_Y, -162), Yaw = -18, Sc = 1.15 },
			{ Pos = Vector3.new(1975, T2_Y, 198), Yaw = 32, Sc = 1.1 },
			{ Pos = Vector3.new(2128, T3_Y, -135), Yaw = -26, Sc = 1.15 },
			{ Pos = Vector3.new(2385, T4_Y, -155), Yaw = 15, Sc = 1.1 },
			{ Pos = Vector3.new(2385, T4_Y, 155), Yaw = -15, Sc = 1.1 },
		}
		for aIdx, ar in ipairs(archSpecs) do
			if isClearForTree(ar.Pos.X, ar.Pos.Z, 18.0, placedProps) then
				table.insert(placedProps, { X = ar.Pos.X, Z = ar.Pos.Z, R = 18.0 })
				buildDragonBallRockArch(floraFolder, "DB_RockArch_" .. tostring(aIdx), ar.Pos, ar.Yaw, ar.Sc)
			end
		end

		-- (B) Iconic Toriyama Mushroom Rocks filling open meadows on all 4 Tiers
		local mushroomSpecs = {
			{ Pos = Vector3.new(1508, T1_Y, -54), Sc = 1.0, Yaw = 12 },
			{ Pos = Vector3.new(1692, T1_Y, 44), Sc = 1.05, Yaw = -24 },
			{ Pos = Vector3.new(1822, T2_Y, -212), Sc = 1.25, Yaw = 34 },
			{ Pos = Vector3.new(1878, T2_Y, -142), Sc = 1.05, Yaw = -18 },
			{ Pos = Vector3.new(1992, T2_Y, -115), Sc = 1.15, Yaw = 45 },
			{ Pos = Vector3.new(1802, T2_Y, 148), Sc = 1.12, Yaw = -32 },
			{ Pos = Vector3.new(1935, T2_Y, 248), Sc = 1.3, Yaw = 22 },
			{ Pos = Vector3.new(2028, T2_Y, 182), Sc = 1.1, Yaw = -40 },
			{ Pos = Vector3.new(2125, T3_Y, 215), Sc = 1.2, Yaw = 16 },
			{ Pos = Vector3.new(2265, T3_Y, 195), Sc = 1.15, Yaw = -28 },
			{ Pos = Vector3.new(2122, T3_Y, -238), Sc = 1.22, Yaw = 38 },
			{ Pos = Vector3.new(2375, T4_Y, -95), Sc = 1.05, Yaw = 18 },
			{ Pos = Vector3.new(2375, T4_Y, 95), Sc = 1.05, Yaw = -18 },
		}
		for mIdx, mr in ipairs(mushroomSpecs) do
			if isClearForTree(mr.Pos.X, mr.Pos.Z, 13.0, placedProps) then
				table.insert(placedProps, { X = mr.Pos.X, Z = mr.Pos.Z, R = 13.0 })
				buildDragonBallMushroomRock(floraFolder, "DB_MushroomRock_" .. tostring(mIdx), mr.Pos, mr.Sc, mr.Yaw)
			end
		end

		-- (C) Scenic Scattered Giant Dragon Ball Relics on Tier 2 & Tier 3 Overlooks
		local relicBalls = {
			{ Pos = Vector3.new(1885, T2_Y + 4.4, -172), Stars = 4 },
			{ Pos = Vector3.new(1935, T2_Y + 4.4, 152), Stars = 2 },
			{ Pos = Vector3.new(2132, T3_Y + 4.4, 72), Stars = 7 },
		}
		for rIdx, rb in ipairs(relicBalls) do
			if isClearForTree(rb.Pos.X, rb.Pos.Z, 8.0, placedProps) then
				table.insert(placedProps, { X = rb.Pos.X, Z = rb.Pos.Z, R = 8.0 })
				buildCrispDragonBall(floraFolder, "PlateauDragonBall_" .. tostring(rIdx), rb.Pos, 5.4, rb.Stars)
			end
		end

		-- (D) 180+ SOLID DRAGON BALL ROUND TREES, NAMEKIAN BULB TREES, PALMS & BUSH/FLOWER CLUSTERS (ZERO CLIPPING!)
		local treeCount = 0
		local bushCount = 0
		local tierZones = {
			{ XMin = 1495, XMax = 1748, ZMin = -275, ZMax = 275, Y = T1_Y, StepX = 32, StepZ = 34 },
			{ XMin = 1790, XMax = 2058, ZMin = -322, ZMax = 322, Y = T2_Y, StepX = 34, StepZ = 36 },
			{ XMin = 2100, XMax = 2308, ZMin = -282, ZMax = 282, Y = T3_Y, StepX = 34, StepZ = 36 },
			{ XMin = 2350, XMax = 2560, ZMin = -222, ZMax = 222, Y = T4_Y, StepX = 36, StepZ = 38 },
		}

		for tzIdx, tz in ipairs(tierZones) do
			local x = tz.XMin
			local rowIdx = 0
			while x <= tz.XMax do
				rowIdx += 1
				local z = tz.ZMin + (if rowIdx % 2 == 0 then tz.StepZ * 0.45 else 0)
				local colIdx = 0
				while z <= tz.ZMax do
					colIdx += 1
					local jitterX = (((rowIdx * 17 + colIdx * 31 + tzIdx * 13) % 15) - 7)
					local jitterZ = (((rowIdx * 23 + colIdx * 11 + tzIdx * 7) % 15) - 7)
					local tx = x + jitterX
					local tzPos = z + jitterZ
					local hash = (rowIdx * 7 + colIdx * 13 + tzIdx * 5) % 10

					if hash >= 3 and isClearForTree(tx, tzPos, 10.5, placedProps) then
						table.insert(placedProps, { X = tx, Z = tzPos, R = 10.5 })
						treeCount += 1
						local sc = 0.92 + ((treeCount * 17) % 45) * 0.01
						local yaw = (treeCount * 43) % 360
						if tzIdx == 1 and tzPos > 55 and (treeCount % 3 == 0) then
							buildTropicalPalmTree(floraFolder, "MeadowPalm_" .. tostring(treeCount), Vector3.new(tx, tz.Y, tzPos), sc, yaw)
						elseif (treeCount % 4 == 0) then
							buildNamekianBulbTree(floraFolder, "NamekBulbTree_" .. tostring(treeCount), Vector3.new(tx, tz.Y, tzPos), sc, yaw, treeCount)
						else
							buildDragonBallRoundTree(floraFolder, "DBRoundTree_" .. tostring(treeCount), Vector3.new(tx, tz.Y, tzPos), sc, yaw, treeCount)
						end
					elseif hash < 3 and isClearForTree(tx, tzPos, 6.0, placedProps) then
						-- Fill open glade pockets with colorful bushes, moss rocks & wildflowers!
						table.insert(placedProps, { X = tx, Z = tzPos, R = 6.0 })
						bushCount += 1
						buildMeadowBushAndFlowers(floraFolder, "MeadowFlora_" .. tostring(bushCount), Vector3.new(tx, tz.Y, tzPos), bushCount * 19 + tzIdx)
					end
					z += tz.StepZ
				end
				x += tz.StepX
			end
		end

		-- (E) Roadside Avenue Trees (EVERY SINGLE ONE strictly verified via isClearForTree — fixes WestCityHouse_3 bug permanently!)
		local avenueTreeSpots = {
			Vector3.new(1558, T1_Y, -34), Vector3.new(1558, T1_Y, 34),
			Vector3.new(1668, T1_Y, -38), Vector3.new(1668, T1_Y, 38),
			Vector3.new(1708, T1_Y, -34), Vector3.new(1708, T1_Y, 34),
			Vector3.new(1816, T2_Y, -118), Vector3.new(1816, T2_Y, -34),
			Vector3.new(1816, T2_Y, 34), Vector3.new(1816, T2_Y, 118),
			Vector3.new(1996, T2_Y, -48), Vector3.new(1996, T2_Y, 48),
			Vector3.new(2124, T3_Y, -38), Vector3.new(2124, T3_Y, 38),
			Vector3.new(2246, T3_Y, -40), Vector3.new(2246, T3_Y, 40),
			Vector3.new(2368, T4_Y, -40), Vector3.new(2368, T4_Y, 40),
		}
		for aIdx, aPos in ipairs(avenueTreeSpots) do
			if isClearForTree(aPos.X, aPos.Z, 10.5, placedProps) then
				table.insert(placedProps, { X = aPos.X, Z = aPos.Z, R = 10.5 })
				treeCount += 1
				buildDragonBallRoundTree(floraFolder, "AvenueTree_" .. tostring(aIdx), aPos, 1.12, aIdx * 37, aIdx)
			end
		end
	end

	-- ------------------------------------------------------------------------
	-- 3. TIER 4 GRAND TENKAICHI BOSS ARENA (100 x 100 STUDS AT (2480, 61, 0))
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("BossArena") then
		buildTenkaichiBossArena(realWorld, "BossArena", bossPos, T4_Y, 100, worldCfg)
	end

	-- ------------------------------------------------------------------------
	-- 4. TIER 1 SAIYAN POD EGG PEDESTAL AT (1625, 5, -52)
	-- ------------------------------------------------------------------------
	local eggCfg = GameConfig.Gacha and GameConfig.Gacha.Eggs and (GameConfig.Gacha.Eggs :: any)["DragonBall"]
	if eggCfg and not realWorld:FindFirstChild("EggPedestal") then
		buildEggPedestal(realWorld, eggCfg, worldCfg.Boss.Color)
	end

	-- ------------------------------------------------------------------------
	-- 5. 3 MULTI-TIER MOB ZONES & CRASHED SAIYAN SPACE PODS (T2 Y=18, T3 Y=36)
	-- ------------------------------------------------------------------------
	if worldCfg.MobZones and not realWorld:FindFirstChild("MobZones") then
		local mzFolder = Instance.new("Folder")
		mzFolder.Name = "MobZones"
		mzFolder.Parent = realWorld

		for idx, zonePos in ipairs(worldCfg.MobZones) do
			local tierFloorY = if idx <= 2 then T2_Y else T3_Y
			createPart({
				Name = "MobZone_" .. tostring(idx),
				Size = Vector3.new(0.18, 38, 38),
				CFrame = CFrame.new(zonePos.X, tierFloorY + 0.16, zonePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = worldCfg.RegularEnemy.Color,
				Material = Enum.Material.Neon,
				Transparency = 0.72,
				CanCollide = false,
				CastShadow = false,
				Shape = Enum.PartType.Cylinder,
				Parent = mzFolder,
			})

			buildSaiyanPodCrater(mzFolder, idx, zonePos, tierFloorY)

			for b = 1, 4 do
				local bAng = (b - 1) * (math.pi * 0.5) + idx * 0.6
				createPart({
					Name = string.format("ZoneBoulder_%d_%d", idx, b),
					Size = Vector3.new(7.5 + b, 4.8 + b * 0.7, 6.5 + b),
					CFrame = CFrame.new(zonePos.X + math.cos(bAng) * 32, tierFloorY + 2.2, zonePos.Z + math.sin(bAng) * 32)
						* CFrame.Angles(0, math.rad(b * 38), math.rad(8)),
					Color = COLOR_CLIFF_ROCK,
					Material = Enum.Material.Slate,
					CanCollide = true,
					Parent = mzFolder,
				})
			end
		end
	end

	-- ------------------------------------------------------------------------
	-- 6. OUTER 2400 x 2400 DENSE RUINED MODERN METROPOLIS (BLOCKS, CROSS-STREETS, PARKS, SHOPS, 44 TOWERS & 3 KAIJU)
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("ChasmAndRuinedMetropolis") then
		local outerFolder = Instance.new("Folder")
		outerFolder.Name = "ChasmAndRuinedMetropolis"
		outerFolder.Parent = realWorld

		-- 4 Snapped Concrete Overpass Bridges overhanging the Chasm Rim
		buildBrokenOverpassBridge(outerFolder, "BrokenOverpass_West", Vector3.new(1358, T1_Y, -90), 90)
		buildBrokenOverpassBridge(outerFolder, "BrokenOverpass_North", Vector3.new(2220, T1_Y, -678), 0)
		buildBrokenOverpassBridge(outerFolder, "BrokenOverpass_South", Vector3.new(1960, T1_Y, 678), 180)
		buildBrokenOverpassBridge(outerFolder, "BrokenOverpass_East", Vector3.new(2862, T1_Y, 95), -90)

		-- Multi-Lane Perimeter Highway Loop + 12 Cross-Avenues dividing the Metropolis into clear Urban Blocks!
		local highwaySpans = {
			-- North Multi-Lane Highway (Z = -815, X = 1200..3040)
			{ A = Vector3.new(1200, T1_Y, -815), B = Vector3.new(1660, T1_Y, -815) },
			{ A = Vector3.new(1660, T1_Y, -815), B = Vector3.new(2120, T1_Y, -815) },
			{ A = Vector3.new(2120, T1_Y, -815), B = Vector3.new(2580, T1_Y, -815) },
			{ A = Vector3.new(2580, T1_Y, -815), B = Vector3.new(3040, T1_Y, -815) },
			-- South Multi-Lane Highway (Z = 815, X = 1200..3040)
			{ A = Vector3.new(1200, T1_Y, 815), B = Vector3.new(1660, T1_Y, 815) },
			{ A = Vector3.new(1660, T1_Y, 815), B = Vector3.new(2120, T1_Y, 815) },
			{ A = Vector3.new(2120, T1_Y, 815), B = Vector3.new(2580, T1_Y, 815) },
			{ A = Vector3.new(2580, T1_Y, 815), B = Vector3.new(3040, T1_Y, 815) },
			-- West Multi-Lane Highway (X = 1200, Z = -815..815)
			{ A = Vector3.new(1200, T1_Y, -815), B = Vector3.new(1200, T1_Y, -270) },
			{ A = Vector3.new(1200, T1_Y, -270), B = Vector3.new(1200, T1_Y, 270) },
			{ A = Vector3.new(1200, T1_Y, 270), B = Vector3.new(1200, T1_Y, 815) },
			-- East Multi-Lane Highway (X = 3040, Z = -815..815)
			{ A = Vector3.new(3040, T1_Y, -815), B = Vector3.new(3040, T1_Y, -270) },
			{ A = Vector3.new(3040, T1_Y, -270), B = Vector3.new(3040, T1_Y, 270) },
			{ A = Vector3.new(3040, T1_Y, 270), B = Vector3.new(3040, T1_Y, 815) },
			-- 12 Radial Urban Cross-Avenues slicing up the North, South, West & East City Slabs!
			{ A = Vector3.new(1630, T1_Y, -815), B = Vector3.new(1630, T1_Y, -1180) },
			{ A = Vector3.new(2230, T1_Y, -815), B = Vector3.new(2230, T1_Y, -1180) },
			{ A = Vector3.new(2830, T1_Y, -815), B = Vector3.new(2830, T1_Y, -1180) },
			{ A = Vector3.new(1630, T1_Y, 815), B = Vector3.new(1630, T1_Y, 1180) },
			{ A = Vector3.new(2230, T1_Y, 815), B = Vector3.new(2230, T1_Y, 1180) },
			{ A = Vector3.new(2830, T1_Y, 815), B = Vector3.new(2830, T1_Y, 1180) },
			{ A = Vector3.new(1200, T1_Y, -540), B = Vector3.new(1010, T1_Y, -540) },
			{ A = Vector3.new(1200, T1_Y, 20), B = Vector3.new(1010, T1_Y, 20) },
			{ A = Vector3.new(1200, T1_Y, 580), B = Vector3.new(1010, T1_Y, 580) },
			{ A = Vector3.new(3040, T1_Y, -540), B = Vector3.new(3385, T1_Y, -540) },
			{ A = Vector3.new(3040, T1_Y, 20), B = Vector3.new(3385, T1_Y, 20) },
			{ A = Vector3.new(3040, T1_Y, 580), B = Vector3.new(3385, T1_Y, 580) },
		}

		local carColors = {
			Color3.fromRGB(246, 198, 42),
			Color3.fromRGB(58, 128, 224),
			Color3.fromRGB(234, 238, 244),
			Color3.fromRGB(214, 58, 62),
			Color3.fromRGB(86, 94, 108),
		}

		for hIdx, hs in ipairs(highwaySpans) do
			local mid = (hs.A + hs.B) * 0.5
			local len = (hs.B - hs.A).Magnitude
			local segCF = CFrame.lookAt(mid, hs.B)
			local isCross = hIdx > 14
			local roadW = if isCross then 28.0 else 38.0

			createPart({
				Name = "HighwayDeck_" .. tostring(hIdx),
				Size = Vector3.new(roadW, 1.8, len + 18.0),
				CFrame = segCF * CFrame.new(0, 0.9, 0),
				Color = Color3.fromRGB(54, 58, 66),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = outerFolder,
			})

			for _, side in ipairs({ -1, 1 }) do
				createPart({
					Name = string.format("HighwaySidewalk_%d_%d", hIdx, side),
					Size = Vector3.new(6.0, 2.4, len + 18.0),
					CFrame = segCF * CFrame.new(side * (roadW * 0.5 + 3.0), 1.2, 0),
					Color = Color3.fromRGB(168, 174, 184),
					Material = Enum.Material.Concrete,
					CanCollide = true,
					Parent = outerFolder,
				})
			end

			local dashCount = if isCross then 4 else 6
			local dashStep = len / dashCount
			for d = 1, dashCount do
				local dz = -len * 0.5 + (d - 0.5) * dashStep
				local lanes = if isCross then { 0.0 } else { -8.5, 0.0, 8.5 }
				for _, laneX in ipairs(lanes) do
					createPart({
						Name = string.format("LaneMark_%d_%d_%d", hIdx, d, laneX),
						Size = Vector3.new(0.85, 0.85, dashStep * 0.48),
						CFrame = segCF * CFrame.new(laneX, 1.43, dz),
						Color = if laneX == 0 then Color3.fromRGB(246, 198, 42) else Color3.fromRGB(238, 240, 246),
						Material = Enum.Material.SmoothPlastic,
						CanCollide = true,
						CastShadow = false,
						Parent = outerFolder,
					})
				end
			end

			if not isCross then
				for zStripe = -4, 4 do
					createPart({
						Name = string.format("Crosswalk_%d_%d", hIdx, zStripe),
						Size = Vector3.new(2.4, 0.85, 11.0),
						CFrame = segCF * CFrame.new(zStripe * 3.8, 1.44, 0),
						Color = Color3.fromRGB(242, 244, 248),
						Material = Enum.Material.SmoothPlastic,
						CanCollide = true,
						CastShadow = false,
						Parent = outerFolder,
					})
				end
			end

			local vehCount = if isCross then 2 else 4
			for v = 1, vehCount do
				local vz = -len * 0.34 + (v - 1) * (len * (0.68 / math.max(1, vehCount - 1)))
				local vx = if v % 2 == 0 then (roadW * 0.24) else -(roadW * 0.24)
				local vKind = if (hIdx + v) % 5 == 0
					then "Bus"
					elseif (hIdx + v) % 4 == 0 then "Truck"
					elseif (hIdx + v) % 2 == 0 then "Taxi"
					else "Sedan"
				local vCol = carColors[((hIdx + v) % #carColors) + 1]
				local flipped = ((hIdx * 3 + v) % 7 == 0)
				local burning = ((hIdx + v) % 5 == 0)
				local vCF = segCF
					* CFrame.new(vx, 1.8, vz)
					* CFrame.Angles(0, math.rad(((v % 3) - 1) * 22), if flipped then math.rad(168) else 0)
				buildDetailedVehicle(outerFolder, string.format("CityVehicle_%d_%d", hIdx, v), vCF, vKind, vCol, burning)
			end

			for lp = -1, 1 do
				createPart({
					Name = string.format("StreetLamp_%d_%d", hIdx, lp),
					Size = Vector3.new(0.9, 17.0, 0.9),
					CFrame = segCF * CFrame.new(-(roadW * 0.5 + 2.0), 10.0, lp * (len * 0.32)) * CFrame.Angles(math.rad(if lp == 0 then 18 else 0), 0, math.rad(if lp == 0 then -22 else 0)),
					Color = Color3.fromRGB(96, 104, 118),
					Material = Enum.Material.Metal,
					CanCollide = true,
					Parent = outerFolder,
				})
			end
		end

		-- INNER URBAN BAND & MID-BLOCK FILLERS (ELIMINATES ALL EMPTY GREY CONCRETE SPACES!)
		-- 14 Ruined 1-2 Story Shops, Convenience Stores & Gas Stations lining the Inner Ring (between Chasm Rim & Highway!)
		local shopSpecs = {
			-- North Inner Band (Z = -742)
			{ X = 1480, Z = -742, Yaw = 180, Kind = "TwoStory" },
			{ X = 1795, Z = -742, Yaw = 180, Kind = "GasStation" },
			{ X = 2480, Z = -742, Yaw = 180, Kind = "TwoStory" },
			{ X = 2760, Z = -742, Yaw = 180, Kind = "Shop" },
			-- South Inner Band (Z = 742)
			{ X = 1480, Z = 742, Yaw = 0, Kind = "GasStation" },
			{ X = 1745, Z = 742, Yaw = 0, Kind = "TwoStory" },
			{ X = 2380, Z = 742, Yaw = 0, Kind = "Shop" },
			{ X = 2740, Z = 742, Yaw = 0, Kind = "GasStation" },
			-- West Inner Band (X = 1292)
			{ X = 1292, Z = -480, Yaw = 90, Kind = "TwoStory" },
			{ X = 1292, Z = 220, Yaw = 90, Kind = "GasStation" },
			{ X = 1292, Z = 520, Yaw = 90, Kind = "Shop" },
			-- East Inner Band (X = 2940)
			{ X = 2940, Z = -460, Yaw = -90, Kind = "GasStation" },
			{ X = 2940, Z = -160, Yaw = -90, Kind = "TwoStory" },
			{ X = 2940, Z = 480, Yaw = -90, Kind = "TwoStory" },
		}
		for idx, sh in ipairs(shopSpecs) do
			buildRuinedCityShop(outerFolder, "RuinedCityShop_" .. tostring(idx), Vector3.new(sh.X, T1_Y, sh.Z), sh.Yaw, sh.Kind, idx)
		end

		-- 8 Overgrown Shattered Urban Pocket Parks (bringing vibrant broken-city greenery into the outer ring!)
		local parkSpecs = {
			{ X = 1640, Z = -742, Yaw = 0 },
			{ X = 2360, Z = -742, Yaw = 180 },
			{ X = 1615, Z = 742, Yaw = 0 },
			{ X = 2560, Z = 742, Yaw = 180 },
			{ X = 1292, Z = -310, Yaw = 90 },
			{ X = 1292, Z = 370, Yaw = 90 },
			{ X = 2940, Z = -310, Yaw = -90 },
			{ X = 2940, Z = 320, Yaw = -90 },
		}
		for idx, pk in ipairs(parkSpecs) do
			buildRuinedUrbanPark(outerFolder, "RuinedUrbanPark_" .. tostring(idx), Vector3.new(pk.X, T1_Y, pk.Z), pk.Yaw, idx)
		end

		-- 10 Military Barricades, Shipping Container Yards & Scorched Bomb Crater Pileups filling outer street corners!
		local depotSpecs = {
			{ X = 1940, Z = -742, Yaw = 0 },
			{ X = 2620, Z = -742, Yaw = 180 },
			{ X = 2215, Z = 742, Yaw = 0 },
			{ X = 1292, Z = 65, Yaw = 90 },
			{ X = 2940, Z = -15, Yaw = -90 },
			{ X = 1380, Z = -910, Yaw = 14 },
			{ X = 1920, Z = -910, Yaw = -12 },
			{ X = 2540, Z = 910, Yaw = 16 },
			{ X = 1920, Z = 910, Yaw = -8 },
			{ X = 3130, Z = 280, Yaw = 90 },
		}
		for idx, dp in ipairs(depotSpecs) do
			buildMilitaryAndContainerBlock(outerFolder, "MilitaryContainerBlock_" .. tostring(idx), Vector3.new(dp.X, T1_Y, dp.Z), dp.Yaw, idx)
		end

		-- 44 DETAILED 3D SOLID RUINED SKYSCRAPERS & MID-RISE TOWERS (28 Outer Perimeter + 16 Mid-Row Towers!)
		local skyscraperSpecs = {
			-- North Outer Skyline (Z = -1040..-1110)
			{ X = 1180, Z = -1050, W = 62, D = 56, H = 165, Yaw = 10, Mode = "HeavyTilt" },
			{ X = 1480, Z = -1070, W = 58, D = 54, H = 148, Yaw = -14, Mode = "SnappedInHalf" },
			{ X = 1780, Z = -1045, W = 64, D = 58, H = 178, Yaw = 16, Mode = "ToppledAcrossRoad" },
			{ X = 2080, Z = -1085, W = 66, D = 60, H = 185, Yaw = -8, Mode = "HeavyTilt" },
			{ X = 2380, Z = -1050, W = 60, D = 56, H = 162, Yaw = 18, Mode = "SnappedInHalf" },
			{ X = 2680, Z = -1075, W = 62, D = 58, H = 172, Yaw = -20, Mode = "TopBlast" },
			{ X = 2980, Z = -1055, W = 64, D = 56, H = 168, Yaw = 12, Mode = "Intact" },
			{ X = 3240, Z = -1065, W = 58, D = 54, H = 152, Yaw = -16, Mode = "HeavyTilt" },
			-- North Mid-Row Damaged Towers (Z = -910..-930)
			{ X = 1290, Z = -920, W = 50, D = 46, H = 108, Yaw = -8, Mode = "SnappedInHalf" },
			{ X = 1740, Z = -920, W = 52, D = 48, H = 96, Yaw = 12, Mode = "TopBlast" },
			{ X = 2360, Z = -920, W = 50, D = 46, H = 112, Yaw = -14, Mode = "HeavyTilt" },
			{ X = 2680, Z = -920, W = 52, D = 48, H = 102, Yaw = 8, Mode = "SnappedInHalf" },
			{ X = 2960, Z = -920, W = 48, D = 46, H = 92, Yaw = -18, Mode = "Intact" },
			-- South Outer Skyline (Z = 1040..1110)
			{ X = 1180, Z = 1050, W = 62, D = 56, H = 158, Yaw = -12, Mode = "SnappedInHalf" },
			{ X = 1480, Z = 1070, W = 60, D = 54, H = 170, Yaw = 18, Mode = "ToppledAcrossRoad" },
			{ X = 1780, Z = 1045, W = 64, D = 58, H = 154, Yaw = -16, Mode = "HeavyTilt" },
			{ X = 2080, Z = 1085, W = 66, D = 60, H = 182, Yaw = 8, Mode = "TopBlast" },
			{ X = 2380, Z = 1050, W = 60, D = 56, H = 166, Yaw = -14, Mode = "SnappedInHalf" },
			{ X = 2680, Z = 1075, W = 62, D = 58, H = 174, Yaw = 20, Mode = "HeavyTilt" },
			{ X = 2980, Z = 1055, W = 64, D = 56, H = 160, Yaw = -10, Mode = "Intact" },
			{ X = 3240, Z = 1065, W = 58, D = 54, H = 148, Yaw = 14, Mode = "ToppledAcrossRoad" },
			-- South Mid-Row Damaged Towers (Z = 910..930)
			{ X = 1320, Z = 920, W = 50, D = 46, H = 104, Yaw = 10, Mode = "HeavyTilt" },
			{ X = 1740, Z = 920, W = 52, D = 48, H = 98, Yaw = -12, Mode = "SnappedInHalf" },
			{ X = 2360, Z = 920, W = 50, D = 46, H = 116, Yaw = 15, Mode = "TopBlast" },
			{ X = 2680, Z = 920, W = 52, D = 48, H = 94, Yaw = -10, Mode = "Intact" },
			{ X = 2960, Z = 920, W = 48, D = 46, H = 108, Yaw = 16, Mode = "SnappedInHalf" },
			-- West Skyline (X = 1065..1110)
			{ X = 1080, Z = -680, W = 56, D = 58, H = 162, Yaw = 8, Mode = "HeavyTilt" },
			{ X = 1075, Z = -400, W = 54, D = 56, H = 148, Yaw = -12, Mode = "SnappedInHalf" },
			{ X = 1090, Z = -120, W = 58, D = 60, H = 172, Yaw = 14, Mode = "TopBlast" },
			{ X = 1080, Z = 160, W = 56, D = 58, H = 156, Yaw = -10, Mode = "HeavyTilt" },
			{ X = 1075, Z = 440, W = 54, D = 56, H = 164, Yaw = 16, Mode = "SnappedInHalf" },
			{ X = 1090, Z = 720, W = 58, D = 56, H = 146, Yaw = -18, Mode = "Intact" },
			-- East Outer Skyline (X = 3260..3320)
			{ X = 3275, Z = -680, W = 60, D = 60, H = 176, Yaw = -10, Mode = "Intact" },
			{ X = 3290, Z = -400, W = 58, D = 58, H = 158, Yaw = 14, Mode = "SnappedInHalf" },
			{ X = 3265, Z = -120, W = 62, D = 62, H = 184, Yaw = -8, Mode = "HeavyTilt" },
			{ X = 3285, Z = 160, W = 60, D = 58, H = 162, Yaw = 18, Mode = "ToppledAcrossRoad" },
			{ X = 3275, Z = 440, W = 58, D = 58, H = 170, Yaw = -14, Mode = "TopBlast" },
			{ X = 3295, Z = 720, W = 60, D = 56, H = 154, Yaw = 12, Mode = "SnappedInHalf" },
			-- East Mid-Row Damaged Towers (X = 3130..3155)
			{ X = 3135, Z = -680, W = 48, D = 48, H = 98, Yaw = 12, Mode = "SnappedInHalf" },
			{ X = 3145, Z = -390, W = 50, D = 50, H = 112, Yaw = -16, Mode = "HeavyTilt" },
			{ X = 3135, Z = -120, W = 48, D = 50, H = 94, Yaw = 8, Mode = "TopBlast" },
			{ X = 3145, Z = 145, W = 50, D = 48, H = 106, Yaw = -10, Mode = "SnappedInHalf" },
			{ X = 3135, Z = 435, W = 48, D = 50, H = 118, Yaw = 14, Mode = "HeavyTilt" },
			{ X = 3145, Z = 710, W = 50, D = 48, H = 96, Yaw = -12, Mode = "Intact" },
		}
		for sIdx, bs in ipairs(skyscraperSpecs) do
			buildDetailedSkyscraper(
				outerFolder,
				"RuinedSkyscraper_" .. tostring(sIdx),
				Vector3.new(bs.X, T1_Y, bs.Z),
				bs.W,
				bs.D,
				bs.H,
				bs.Yaw,
				sIdx,
				bs.Mode
			)
		end

		-- 3 COLOSSAL KAIJU & GREAT APE OOZARU TITANS LOOMING AT FAR CORNERS OF THE 2400 x 2400 METROPOLIS
		buildGiantKaijuTitan(
			outerFolder,
			"Titan_GreatApeOozaru",
			Vector3.new(3140, T1_Y, -910),
			Vector3.new(CENTER_X, T1_Y, CENTER_Z),
			168,
			"Oozaru"
		)
		buildGiantKaijuTitan(
			outerFolder,
			"Titan_HornedKaijuNW",
			Vector3.new(1120, T1_Y, -900),
			Vector3.new(CENTER_X, T1_Y, CENTER_Z),
			155,
			"KaijuFlame"
		)
		buildGiantKaijuTitan(
			outerFolder,
			"Titan_HornedKaijuSE",
			Vector3.new(3130, T1_Y, 920),
			Vector3.new(CENTER_X, T1_Y, CENTER_Z),
			162,
			"KaijuVoid"
		)
	end
end

return DragonBallWorldBuilder
