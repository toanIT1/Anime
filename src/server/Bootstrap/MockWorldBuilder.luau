--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local MockWorldBuilder = {}

local isBuilt = false

-- Vibrant Simulator Palette (Matching Reference Screenshots)
local COLOR_GRASS_LIGHT = Color3.fromRGB(58, 201, 78)
local COLOR_GRASS_DARK = Color3.fromRGB(46, 184, 66)
local COLOR_PATH_STONE = Color3.fromRGB(148, 156, 172)
local COLOR_PATH_CURB = Color3.fromRGB(222, 228, 238)
local COLOR_PLAZA_INNER = Color3.fromRGB(164, 172, 188)
local COLOR_CLIFF_BROWN = Color3.fromRGB(122, 86, 62)
local COLOR_CLIFF_DARK = Color3.fromRGB(98, 68, 48)
local COLOR_TRUNK_BROWN = Color3.fromRGB(116, 76, 46)
local COLOR_LEAF_LIGHT = Color3.fromRGB(68, 214, 84)
local COLOR_LEAF_MID = Color3.fromRGB(48, 186, 66)
local COLOR_LEAF_DARK = Color3.fromRGB(36, 158, 54)
local COLOR_TEXT_STROKE = Color3.fromRGB(12, 15, 24)
local COLOR_SKIN = Color3.fromRGB(255, 224, 196)

local BUILDING_PALETTES = {
	BlueShop = {
		Wall = Color3.fromRGB(56, 152, 238),
		Trim = Color3.fromRGB(42, 114, 188),
		Roof = Color3.fromRGB(46, 56, 76),
		Window = Color3.fromRGB(34, 46, 68),
		Door = Color3.fromRGB(62, 48, 42),
	},
	RedShop = {
		Wall = Color3.fromRGB(212, 68, 72),
		Trim = Color3.fromRGB(164, 46, 52),
		Roof = Color3.fromRGB(54, 48, 62),
		Window = Color3.fromRGB(38, 44, 62),
		Door = Color3.fromRGB(72, 46, 38),
	},
	CreamShop = {
		Wall = Color3.fromRGB(248, 214, 108),
		Trim = Color3.fromRGB(214, 166, 68),
		Roof = Color3.fromRGB(148, 78, 56),
		Window = Color3.fromRGB(42, 52, 72),
		Door = Color3.fromRGB(96, 62, 42),
	},
	TealShop = {
		Wall = Color3.fromRGB(48, 188, 178),
		Trim = Color3.fromRGB(32, 142, 138),
		Roof = Color3.fromRGB(44, 58, 76),
		Window = Color3.fromRGB(32, 48, 66),
		Door = Color3.fromRGB(68, 52, 44),
	},
	VioletShop = {
		Wall = Color3.fromRGB(154, 96, 224),
		Trim = Color3.fromRGB(112, 64, 178),
		Roof = Color3.fromRGB(48, 44, 72),
		Window = Color3.fromRGB(34, 38, 62),
		Door = Color3.fromRGB(68, 48, 58),
	},
}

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
	part.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	part.Transparency = props.Transparency or 0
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
	wedge.Transparency = props.Transparency or 0
	wedge.Parent = props.Parent
	return wedge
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
	gui.Size = UDim2.fromOffset(220, 68)
	gui.StudsOffsetWorldSpace = worldOffset
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDist or 100
	gui.Adornee = adornee
	gui.Parent = adornee

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = if subtitle and subtitle ~= "" then UDim2.new(1, 0, 0.58, 0) else UDim2.fromScale(1, 1)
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
	titleStroke.Thickness = 2.8
	titleStroke.Parent = titleLabel

	if subtitle and subtitle ~= "" then
		local subLabel = Instance.new("TextLabel")
		subLabel.Name = "Subtitle"
		subLabel.Size = UDim2.new(1, 0, 0.36, 0)
		subLabel.Position = UDim2.new(0, 0, 0.60, 0)
		subLabel.BackgroundTransparency = 1
		subLabel.Font = Enum.Font.FredokaOne
		subLabel.TextScaled = true
		subLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		subLabel.Text = subtitle
		subLabel.Parent = gui

		local subStroke = Instance.new("UIStroke")
		subStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		subStroke.Color = COLOR_TEXT_STROKE
		subStroke.Thickness = 2.2
		subStroke.Parent = subLabel
	end

	return gui
end

local function attachInteractables(part: BasePart, actionText: string, objectText: string, attributes: { [string]: any }?, maxClickDist: number?)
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

-- ============================================================================
-- LIGHTING & SKY SETUP (BRIGHT SIMULATOR ATMOSPHERE)
-- ============================================================================
local function setupSimulatorLighting()
	Lighting.ClockTime = 13.5
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(138, 152, 175)
	Lighting.OutdoorAmbient = Color3.fromRGB(155, 175, 195)
	Lighting.ColorShift_Top = Color3.fromRGB(245, 250, 255)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.GlobalShadows = true

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		local newSky = Instance.new("Sky")
		newSky.Name = "SimulatorSky"
		newSky.CelestialBodiesShown = true
		newSky.SunAngularSize = 18
		newSky.StarCount = 0
		newSky.Parent = Lighting
	end

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		local newAtm = Instance.new("Atmosphere")
		newAtm.Name = "SimulatorAtmosphere"
		newAtm.Density = 0.16
		newAtm.Offset = 0.25
		newAtm.Color = Color3.fromRGB(185, 224, 255)
		newAtm.Decay = Color3.fromRGB(145, 200, 255)
		newAtm.Haze = 0.55
		newAtm.Glare = 0.1
		newAtm.Parent = Lighting
	end

	local cc = Lighting:FindFirstChild("SimulatorColorCorrection") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not cc or not cc:IsA("ColorCorrectionEffect") then
		local newCC = Instance.new("ColorCorrectionEffect")
		newCC.Name = "SimulatorColorCorrection"
		newCC.Parent = Lighting
		cc = newCC
	end

	local realCC = cc :: ColorCorrectionEffect
	realCC.Enabled = true
	realCC.Saturation = 0.22
	realCC.Contrast = 0.08
	realCC.Brightness = 0.03
	realCC.TintColor = Color3.fromRGB(255, 255, 255)
end

-- ============================================================================
-- LOW-POLY ENVIRONMENT BUILDERS (CHECKERED GRASS, ROADS, BUILDINGS, CLIFFS)
-- ============================================================================
local function buildCheckeredGrass(
	parent: Instance,
	centerX: number,
	centerZ: number,
	widthX: number,
	depthZ: number,
	tileSize: number,
	lightColor: Color3,
	darkColor: Color3
)
	local cols = math.max(1, math.round(widthX / tileSize))
	local rows = math.max(1, math.round(depthZ / tileSize))
	local startX = centerX - (cols * tileSize) * 0.5 + tileSize * 0.5
	local startZ = centerZ - (rows * tileSize) * 0.5 + tileSize * 0.5

	for ix = 0, cols - 1 do
		for iz = 0, rows - 1 do
			local isDark = ((ix + iz) % 2) == 1
			createPart({
				Name = string.format("GrassTile_%d_%d", ix, iz),
				Size = Vector3.new(tileSize, 4, tileSize),
				Position = Vector3.new(startX + ix * tileSize, 0, startZ + iz * tileSize),
				Color = if isDark then darkColor else lightColor,
				CastShadow = false,
				Parent = parent,
			})
		end
	end
end

local function buildPavedPathSegment(parent: Instance, name: string, p1: Vector3, p2: Vector3, width: number, groundY: number)
	local flat1 = Vector3.new(p1.X, groundY, p1.Z)
	local flat2 = Vector3.new(p2.X, groundY, p2.Z)
	local delta = flat2 - flat1
	local length = delta.Magnitude
	if length < 0.5 then
		return
	end

	local mid = (flat1 + flat2) * 0.5
	local dir = delta.Unit
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local baseCF = CFrame.lookAt(mid + Vector3.new(0, 0.06, 0), mid + dir + Vector3.new(0, 0.06, 0))

	createPart({
		Name = name .. "_Road",
		Size = Vector3.new(width, 0.14, length),
		CFrame = baseCF,
		Color = COLOR_PATH_STONE,
		CastShadow = false,
		Parent = parent,
	})

	local curbOffset = width * 0.5 + 0.55
	for _, side in ipairs({ -1, 1 }) do
		local curbPos = mid + right * (side * curbOffset) + Vector3.new(0, 0.11, 0)
		createPart({
			Name = string.format("%s_Curb_%d", name, side),
			Size = Vector3.new(1.1, 0.24, length + 0.8),
			CFrame = CFrame.lookAt(curbPos, curbPos + dir),
			Color = COLOR_PATH_CURB,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function buildLowPolyBuilding(
	parent: Instance,
	name: string,
	position: Vector3,
	size: Vector3,
	facingYawDeg: number,
	paletteKey: string
)
	local pal = (BUILDING_PALETTES :: any)[paletteKey] or BUILDING_PALETTES.BlueShop
	local model = Instance.new("Model")
	model.Name = name

	local rootCF = CFrame.new(position.X, 2 + size.Y * 0.5, position.Z) * CFrame.Angles(0, math.rad(facingYawDeg), 0)

	local body = createPart({
		Name = "Body",
		Size = size,
		CFrame = rootCF,
		Color = pal.Wall,
		Parent = model,
	})

	createPart({
		Name = "BasePlinth",
		Size = Vector3.new(size.X + 1.2, 1.4, size.Z + 1.2),
		CFrame = CFrame.new(position.X, 2.7, position.Z) * CFrame.Angles(0, math.rad(facingYawDeg), 0),
		Color = pal.Trim,
		Parent = model,
	})

	createPart({
		Name = "Roof",
		Size = Vector3.new(size.X + 2.2, 1.6, size.Z + 2.2),
		CFrame = rootCF * CFrame.new(0, size.Y * 0.5 + 0.8, 0),
		Color = pal.Roof,
		Parent = model,
	})

	createPart({
		Name = "Door",
		Size = Vector3.new(3.4, 5.2, 0.4),
		CFrame = rootCF * CFrame.new(0, -size.Y * 0.5 + 2.7, -size.Z * 0.5 - 0.1),
		Color = pal.Door,
		Parent = model,
	})

	local floors = math.max(1, math.floor(size.Y / 9))
	local cols = math.max(1, math.floor(size.X / 7))
	for fl = 1, floors do
		local wy = -size.Y * 0.5 + 4.5 + (fl - 1) * 7.2
		if wy + 2 < size.Y * 0.5 - 1 then
			for col = 1, cols do
				local wx = (col - (cols + 1) * 0.5) * 5.2
				if not (fl == 1 and math.abs(wx) < 2.8) then
					createPart({
						Name = string.format("Win_%d_%d", fl, col),
						Size = Vector3.new(2.8, 3.2, 0.35),
						CFrame = rootCF * CFrame.new(wx, wy, -size.Z * 0.5 - 0.08),
						Color = pal.Window,
						Parent = model,
					})
				end
			end
		end
	end

	model.PrimaryPart = body
	model.Parent = parent
end

local function buildTieredCliff(parent: Instance, name: string, center: Vector3, widthX: number, depthZ: number, height: number, yawDeg: number?)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(center.X, 2, center.Z) * CFrame.Angles(0, math.rad(yawDeg or 0), 0)

	local tier1H = height * 0.55
	local tier2H = height * 0.45
	local baseRock = createPart({
		Name = "CliffBase",
		Size = Vector3.new(widthX, tier1H, depthZ),
		CFrame = cf * CFrame.new(0, tier1H * 0.5, 0),
		Color = COLOR_CLIFF_DARK,
		Parent = model,
	})

	createPart({
		Name = "CliffUpper",
		Size = Vector3.new(widthX * 0.78, tier2H, depthZ * 0.78),
		CFrame = cf * CFrame.new(widthX * 0.04, tier1H + tier2H * 0.5, 0),
		Color = COLOR_CLIFF_BROWN,
		Parent = model,
	})

	createPart({
		Name = "GrassCapLower",
		Size = Vector3.new(widthX + 1.2, 1.4, depthZ + 1.2),
		CFrame = cf * CFrame.new(0, tier1H + 0.4, 0),
		Color = COLOR_GRASS_LIGHT,
		Parent = model,
	})

	createPart({
		Name = "GrassCapTop",
		Size = Vector3.new(widthX * 0.78 + 1.2, 1.6, depthZ * 0.78 + 1.2),
		CFrame = cf * CFrame.new(widthX * 0.04, height + 0.5, 0),
		Color = COLOR_GRASS_LIGHT,
		Parent = model,
	})

	model.PrimaryPart = baseRock
	model.Parent = parent
end

local function buildLowPolyTree(parent: Instance, name: string, position: Vector3, scale: number, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local baseCF = CFrame.new(position.X, 2, position.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local trunkH = 6.5 * scale
	local trunk = createPart({
		Name = "Trunk",
		Size = Vector3.new(2.0 * scale, trunkH, 2.0 * scale),
		CFrame = baseCF * CFrame.new(0, trunkH * 0.5, 0),
		Color = COLOR_TRUNK_BROWN,
		Parent = model,
	})

	createPart({
		Name = "CanopyBottom",
		Size = Vector3.new(7.2 * scale, 4.0 * scale, 7.2 * scale),
		CFrame = baseCF * CFrame.new(0, trunkH + 1.6 * scale, 0),
		Color = COLOR_LEAF_DARK,
		Parent = model,
	})

	createPart({
		Name = "CanopyMid",
		Size = Vector3.new(5.6 * scale, 3.6 * scale, 5.6 * scale),
		CFrame = baseCF * CFrame.new(0, trunkH + 4.4 * scale, 0) * CFrame.Angles(0, math.rad(22), 0),
		Color = COLOR_LEAF_MID,
		Parent = model,
	})

	createPart({
		Name = "CanopyTop",
		Size = Vector3.new(3.6 * scale, 2.6 * scale, 3.6 * scale),
		CFrame = baseCF * CFrame.new(0, trunkH + 6.6 * scale, 0) * CFrame.Angles(0, math.rad(-15), 0),
		Color = COLOR_LEAF_LIGHT,
		Parent = model,
	})

	model.PrimaryPart = trunk
	model.Parent = parent
end

-- ============================================================================
-- GLOWING NEON GROUND RINGS (REPLACES LEGACY BLACK BOXES)
-- ============================================================================
type GroundRingSpec = {
	Parent: Instance,
	Name: string,
	Position: Vector3,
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

	local groundY = 2.0
	local cx = spec.Position.X
	local cz = spec.Position.Z
	local diameter = spec.Diameter
	local radius = diameter * 0.5

	local triggerDisc = createPart({
		Name = "RingTrigger",
		Size = Vector3.new(0.16, diameter, diameter),
		CFrame = CFrame.new(cx, groundY + 0.10, cz) * CFrame.Angles(0, 0, math.rad(90)),
		Color = spec.RingColor,
		Material = Enum.Material.Neon,
		Transparency = 0.72,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	-- Segmented crisp Neon outer border ring
	local segCount = 18
	local segLen = 2 * radius * math.sin(math.pi / segCount) + 0.16
	for i = 1, segCount do
		local angle = (i - 1) * ((math.pi * 2) / segCount)
		local segPos = Vector3.new(cx + math.cos(angle) * radius, groundY + 0.14, cz + math.sin(angle) * radius)
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		createPart({
			Name = "Rim_" .. tostring(i),
			Size = Vector3.new(0.55, 0.24, segLen),
			CFrame = CFrame.lookAt(segPos, segPos + tangent),
			Color = spec.RingColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Inner glowing ring accent
	local innerRadius = radius * 0.78
	local innerSegLen = 2 * innerRadius * math.sin(math.pi / segCount) + 0.12
	for i = 1, segCount do
		local angle = (i - 1) * ((math.pi * 2) / segCount)
		local segPos = Vector3.new(cx + math.cos(angle) * innerRadius, groundY + 0.11, cz + math.sin(angle) * innerRadius)
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		createPart({
			Name = "InnerRim_" .. tostring(i),
			Size = Vector3.new(0.24, 0.16, innerSegLen),
			CFrame = CFrame.lookAt(segPos, segPos + tangent),
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Upright unrotated anchor for vertical light aura Beam & floating FredokaOne label
	local beamAnchor = createPart({
		Name = "AuraAnchor",
		Size = Vector3.new(0.25, 0.25, 0.25),
		Position = Vector3.new(cx, groundY + 0.15, cz),
		Color = spec.RingColor,
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	local att0 = Instance.new("Attachment")
	att0.Name = "AuraBottom"
	att0.Position = Vector3.new(0, 0, 0)
	att0.Parent = beamAnchor

	local att1 = Instance.new("Attachment")
	att1.Name = "AuraTop"
	att1.Position = Vector3.new(0, 3.0, 0)
	att1.Parent = beamAnchor

	local auraBeam = Instance.new("Beam")
	auraBeam.Name = "RingGlowAura"
	auraBeam.Attachment0 = att0
	auraBeam.Attachment1 = att1
	auraBeam.FaceCamera = true
	auraBeam.LightEmission = 1
	auraBeam.Width0 = diameter * 0.96
	auraBeam.Width1 = diameter * 1.05
	auraBeam.Color = ColorSequence.new(spec.RingColor)
	auraBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.84),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	auraBeam.Parent = beamAnchor

	attachFloatingLabel(beamAnchor, spec.Title, spec.Subtitle, spec.RingColor, Vector3.new(0, 3.6, 0), 105)

	if not spec.SkipInteractables and spec.StationType then
		local attrs: { [string]: any } = {
			IsGroundRing = true,
			StationType = spec.StationType,
			RingRadius = radius,
			TriggerRadius = radius,
		}
		if spec.ExtraAttributes then
			for k, v in pairs(spec.ExtraAttributes) do
				attrs[k] = v
			end
		end
		attachInteractables(triggerDisc, spec.ActionText, spec.Title, attrs, 28)
	end

	if not spec.ExistingModel then
		model.PrimaryPart = triggerDisc
		model.Parent = spec.Parent
	end
	return model, triggerDisc
end

-- ============================================================================
-- LEADERBOARD STANDS (STRICT SERVER SCHEMA: SurfaceGui -> List -> Row1..Row10)
-- ============================================================================
local function createLeaderboardStand(parent: Instance, boardName: string, titleText: string, position: Vector3, accentColor: Color3)
	if parent:FindFirstChild(boardName) then
		return
	end

	local model = Instance.new("Model")
	model.Name = boardName

	local framePart = createPart({
		Name = "BoardScreen",
		Size = Vector3.new(16, 12, 1.2),
		Position = position,
		Color = Color3.fromRGB(24, 30, 44),
		Parent = model,
	})
	framePart:SetAttribute("LeaderboardType", boardName)

	createPart({
		Name = "FrameBorder",
		Size = Vector3.new(17.2, 13.2, 0.8),
		Position = position + Vector3.new(0, 0, 0.25),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Parent = model,
	})

	createPart({
		Name = "StandLeft",
		Size = Vector3.new(1.6, 8, 1.6),
		Position = position + Vector3.new(-7, -6, 0),
		Color = accentColor,
		Parent = model,
	})
	createPart({
		Name = "StandRight",
		Size = Vector3.new(1.6, 8, 1.6),
		Position = position + Vector3.new(7, -6, 0),
		Color = accentColor,
		Parent = model,
	})

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "LeaderboardGui"
	surfaceGui.Face = Enum.NormalId.Front
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = 30
	surfaceGui.LightInfluence = 0
	surfaceGui.Parent = framePart

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	container.BorderSizePixel = 0
	container.Parent = surfaceGui

	local header = Instance.new("TextLabel")
	header.Name = "TitleLabel"
	header.Size = UDim2.new(1, 0, 0.15, 0)
	header.BackgroundColor3 = accentColor
	header.BorderSizePixel = 0
	header.Font = Enum.Font.FredokaOne
	header.TextScaled = true
	header.TextColor3 = Color3.fromRGB(255, 255, 255)
	header.Text = titleText
	header.Parent = container

	local headerStroke = Instance.new("UIStroke")
	headerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	headerStroke.Color = COLOR_TEXT_STROKE
	headerStroke.Thickness = 2.4
	headerStroke.Parent = header

	-- Direct child List (ZIndex = 2) required by AchievementService.updateSurfaceGuiBoard
	local listFrame = Instance.new("Frame")
	listFrame.Name = "List"
	listFrame.Size = UDim2.new(0.94, 0, 0.81, 0)
	listFrame.Position = UDim2.new(0.03, 0, 0.17, 0)
	listFrame.BackgroundTransparency = 1
	listFrame.ZIndex = 2
	listFrame.Parent = surfaceGui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = listFrame

	for i = 1, 10 do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. tostring(i)
		row.Size = UDim2.new(1, 0, 0.088, 0)
		row.BackgroundColor3 = if i <= 3 then Color3.fromRGB(38, 46, 70) else Color3.fromRGB(26, 32, 48)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if i == 1 then Color3.fromRGB(253, 224, 71) else Color3.fromRGB(240, 245, 255)
		row.Text = string.format(" #%d  ---", i)
		row.Parent = listFrame
	end

	model.PrimaryPart = framePart
	model.Parent = parent
end

-- ============================================================================
-- LOBBY BUILDER
-- ============================================================================
local function buildLobbyIfMissing()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		local folder = Instance.new("Folder")
		folder.Name = "Lobby"
		folder.Parent = Workspace
		lobby = folder
	end
	local realLobby = lobby :: Instance

	if not realLobby:FindFirstChild("Floor") then
		local floorFolder = Instance.new("Folder")
		floorFolder.Name = "Floor"
		floorFolder.Parent = realLobby

		buildCheckeredGrass(floorFolder, 0, 0, 192, 192, 16, COLOR_GRASS_LIGHT, COLOR_GRASS_DARK)

		-- Central Stone Plaza
		createPart({
			Name = "PlazaCurb",
			Size = Vector3.new(44, 0.22, 44),
			Position = Vector3.new(0, 2.09, 0),
			Color = COLOR_PATH_CURB,
			CastShadow = false,
			Parent = floorFolder,
		})
		createPart({
			Name = "CenterPlaza",
			Size = Vector3.new(41, 0.28, 41),
			Position = Vector3.new(0, 2.11, 0),
			Color = COLOR_PLAZA_INNER,
			CastShadow = false,
			Parent = floorFolder,
		})

		-- Clean Paved Stone Paths with White-Grey Curbs
		buildPavedPathSegment(floorFolder, "Path_North", Vector3.new(0, 2, -20), Vector3.new(0, 2, -56), 12, 2.0)
		buildPavedPathSegment(floorFolder, "Path_South", Vector3.new(0, 2, 20), Vector3.new(0, 2, 54), 12, 2.0)
		buildPavedPathSegment(floorFolder, "Path_West", Vector3.new(-20, 2, 0), Vector3.new(-58, 2, 0), 10, 2.0)
		buildPavedPathSegment(floorFolder, "Path_East", Vector3.new(20, 2, 0), Vector3.new(58, 2, 0), 10, 2.0)
		buildPavedPathSegment(floorFolder, "Path_NW", Vector3.new(-14, 2, -14), Vector3.new(-38, 2, -28), 8, 2.0)
		buildPavedPathSegment(floorFolder, "Path_NE", Vector3.new(14, 2, -14), Vector3.new(38, 2, -28), 8, 2.0)
		buildPavedPathSegment(floorFolder, "Path_SW", Vector3.new(-14, 2, 14), Vector3.new(-38, 2, 28), 8, 2.0)
		buildPavedPathSegment(floorFolder, "Path_SE", Vector3.new(14, 2, 14), Vector3.new(38, 2, 28), 8, 2.0)

		-- Vibrant Low-Poly Buildings Framing Lobby (Screenshot 1 & 4 aesthetic)
		local scenery = Instance.new("Folder")
		scenery.Name = "Scenery"
		scenery.Parent = floorFolder

		buildLowPolyBuilding(scenery, "BlueShop_NW", Vector3.new(-58, 2, -46), Vector3.new(18, 18, 16), 30, "BlueShop")
		buildLowPolyBuilding(scenery, "RedShop_NE", Vector3.new(58, 2, -46), Vector3.new(18, 20, 16), -30, "RedShop")
		buildLowPolyBuilding(scenery, "CreamShop_E", Vector3.new(74, 2, -22), Vector3.new(16, 16, 16), -70, "CreamShop")
		buildLowPolyBuilding(scenery, "TealShop_W", Vector3.new(-74, 2, 26), Vector3.new(16, 16, 16), 70, "TealShop")
		buildLowPolyBuilding(scenery, "CreamShop_SW", Vector3.new(-56, 2, 54), Vector3.new(18, 17, 16), 145, "CreamShop")
		buildLowPolyBuilding(scenery, "VioletShop_SE", Vector3.new(56, 2, 54), Vector3.new(18, 19, 16), -145, "VioletShop")

		-- Tiered Cliffs with Bright Green Grass Caps
		buildTieredCliff(scenery, "Cliff_NW", Vector3.new(-82, 2, -76), 28, 24, 18, 12)
		buildTieredCliff(scenery, "Cliff_NE", Vector3.new(82, 2, -76), 28, 24, 18, -12)
		buildTieredCliff(scenery, "Cliff_SW", Vector3.new(-84, 2, 76), 26, 22, 16, -15)
		buildTieredCliff(scenery, "Cliff_SE", Vector3.new(84, 2, 76), 26, 22, 16, 15)

		-- Lush Blocky Low-Poly Trees
		local treeSpots = {
			{ Pos = Vector3.new(-42, 2, -66), Scale = 1.25, Yaw = 15 },
			{ Pos = Vector3.new(42, 2, -66), Scale = 1.25, Yaw = -20 },
			{ Pos = Vector3.new(-78, 2, -18), Scale = 1.35, Yaw = 35 },
			{ Pos = Vector3.new(78, 2, 22), Scale = 1.35, Yaw = -30 },
			{ Pos = Vector3.new(-28, 2, 68), Scale = 1.2, Yaw = 10 },
			{ Pos = Vector3.new(28, 2, 68), Scale = 1.2, Yaw = 45 },
			{ Pos = Vector3.new(-68, 2, -60), Scale = 1.1, Yaw = 25 },
			{ Pos = Vector3.new(68, 2, -60), Scale = 1.1, Yaw = -12 },
		}
		for idx, t in ipairs(treeSpots) do
			buildLowPolyTree(scenery, "LobbyTree_" .. tostring(idx), t.Pos, t.Scale, t.Yaw)
		end
	end

	if not realLobby:FindFirstChild("SpawnLocation") then
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "SpawnLocation"
		spawn.Size = Vector3.new(10, 0.5, 10)
		spawn.Position = Vector3.new(0, 2.3, 0)
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Color = Color3.fromRGB(96, 208, 255)
		spawn.Material = Enum.Material.SmoothPlastic
		spawn.Parent = realLobby
	end

	-- Glowing Neon Ground Rings (Screenshot 1 Style)
	if not realLobby:FindFirstChild("SpawnRingBlue") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "SpawnRingBlue",
			Position = Vector3.new(-16, 2, -14),
			Diameter = 11,
			RingColor = Color3.fromRGB(48, 198, 255),
			Title = "SPAWN",
			Subtitle = "WORLD TELEPORT",
			ActionText = "Open Teleport",
			StationType = "Teleport",
			ExtraAttributes = { WorldId = "Lobby" },
		})
	end

	if not realLobby:FindFirstChild("SpawnRingYellow") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "SpawnRingYellow",
			Position = Vector3.new(16, 2, -14),
			Diameter = 11,
			RingColor = Color3.fromRGB(255, 214, 56),
			Title = "SPAWN",
			Subtitle = "DRAGON PLANET",
			ActionText = "Open Teleport",
			StationType = "Teleport",
			ExtraAttributes = { WorldId = "DragonBall", TargetWorldId = "DragonBall" },
		})
	end

	if not realLobby:FindFirstChild("EvolutionAltar") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "EvolutionAltar",
			Position = Vector3.new(-36, 2, -26),
			Diameter = 12,
			RingColor = Color3.fromRGB(255, 212, 72),
			Title = "EVOLVE ALTAR",
			Subtitle = "S-POTENTIAL LV.50",
			ActionText = "Open Evolution",
			StationType = "Evolution",
		})
	end

	local hasTransferStation = realLobby:FindFirstChild("PotentialTransferAltar") ~= nil
	if not hasTransferStation then
		for _, desc in ipairs(realLobby:GetDescendants()) do
			if desc:GetAttribute("StationType") == "PotentialTransfer" then
				hasTransferStation = true
				break
			end
		end
	end
	if not hasTransferStation then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "PotentialTransferAltar",
			Position = Vector3.new(-36, 2, -44),
			Diameter = 11,
			RingColor = Color3.fromRGB(192, 132, 252),
			Title = "POTENTIAL TRANSFER",
			Subtitle = "PASS STAT RANK TO TARGET",
			ActionText = "Open Transfer",
			StationType = "PotentialTransfer",
		})
	end

	if not realLobby:FindFirstChild("CraftTable") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "CraftTable",
			Position = Vector3.new(36, 2, -26),
			Diameter = 12,
			RingColor = Color3.fromRGB(78, 236, 152),
			Title = "CRAFT TABLE",
			Subtitle = "4 MYTHICS + SHARDS",
			ActionText = "Open Craft",
			StationType = "Craft",
		})
	end

	if not realLobby:FindFirstChild("ForgeAnvil") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "ForgeAnvil",
			Position = Vector3.new(-36, 2, 26),
			Diameter = 12,
			RingColor = Color3.fromRGB(255, 134, 54),
			Title = "FORGE +10",
			Subtitle = "CRAFT & ENHANCE GEAR",
			ActionText = "Open Forge",
			StationType = "Forge",
		})
	end

	if not realLobby:FindFirstChild("TrialPortal") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "TrialPortal",
			Position = Vector3.new(36, 2, 26),
			Diameter = 12,
			RingColor = Color3.fromRGB(68, 198, 255),
			Title = "TRIAL",
			Subtitle = "25M ENDLESS WAVES",
			ActionText = "Enter Trial",
			StationType = "Trial",
		})
	end

	if not realLobby:FindFirstChild("RaidPortal") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "RaidPortal",
			Position = Vector3.new(54, 2, 0),
			Diameter = 13,
			RingColor = Color3.fromRGB(248, 72, 92),
			Title = "RAID",
			Subtitle = "10M CO-OP BOSS",
			ActionText = "Enter Raid",
			StationType = "Raid",
		})
	end

	if not realLobby:FindFirstChild("MiningPortal") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "MiningPortal",
			Position = Vector3.new(-54, 2, 0),
			Diameter = 13,
			RingColor = Color3.fromRGB(112, 224, 255),
			Title = "MINE PORTAL",
			Subtitle = "4 CRYSTAL ORE ZONES",
			ActionText = "Teleport Mine",
			StationType = "Mine",
			ExtraAttributes = { WorldId = "MiningZone", TargetWorldId = "MiningZone" },
		})
	end

	-- Keep DragonBallPortal at exact (0, y, -46) matching WorldAndVFXController tutorial beam!
	if not realLobby:FindFirstChild("DragonBallPortal") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "DragonBallPortal",
			Position = Vector3.new(0, 2, -46),
			Diameter = 13,
			RingColor = Color3.fromRGB(72, 238, 128),
			Title = "DRAGON PLANET",
			Subtitle = "MAP 1 • UNLOCKED",
			ActionText = "Teleport Map 1",
			StationType = "Teleport",
			ExtraAttributes = { WorldId = "DragonBall", TargetWorldId = "DragonBall" },
		})
	end

	local lbFolder = realLobby:FindFirstChild("Leaderboards")
	if not lbFolder then
		local folder = Instance.new("Folder")
		folder.Name = "Leaderboards"
		folder.Parent = realLobby
		lbFolder = folder
	end
	local realLbFolder = lbFolder :: Instance

	createLeaderboardStand(realLbFolder, "TopPower", "TOP SQUAD POWER", Vector3.new(-24, 9, -66), Color3.fromRGB(255, 205, 72))
	createLeaderboardStand(realLbFolder, "TopPlaytime", "TOP PLAYTIME", Vector3.new(0, 9, -70), Color3.fromRGB(255, 108, 92))
	createLeaderboardStand(realLbFolder, "TopTrial", "TOP TRIAL WAVES", Vector3.new(24, 9, -66), Color3.fromRGB(96, 204, 255))
end

-- ============================================================================
-- ANIME WORLDS (DRAGON BALL, ONE PIECE, JUJUTSU KAISEN) + EGG PEDESTALS
-- ============================================================================
local function buildWorldEggPedestal(parent: Instance, worldId: Types.WorldId, eggCfg: any, ringColor: Color3)
	local pos: Vector3 = eggCfg.Position
	local eggModel = Instance.new("Model")
	eggModel.Name = "EggPedestal"

	local _, triggerDisc = createGlowingGroundRing({
		Parent = eggModel,
		Name = "EggRing",
		Position = pos,
		Diameter = 14,
		RingColor = ringColor,
		Title = string.upper(eggCfg.DisplayName),
		Subtitle = string.format("%d GOLD • SUMMON", eggCfg.GoldCost),
		ActionText = "Open Egg",
		StationType = "Egg",
		ExtraAttributes = { WorldId = worldId },
		ExistingModel = eggModel,
	})

	local base = createPart({
		Name = "PedestalBase",
		Size = Vector3.new(0.75, 4.4, 4.4),
		CFrame = CFrame.new(pos.X, 2.38, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(48, 56, 76),
		Shape = Enum.PartType.Cylinder,
		Parent = eggModel,
	})

	createPart({
		Name = "PedestalTrim",
		Size = Vector3.new(0.24, 4.8, 4.8),
		CFrame = CFrame.new(pos.X, 2.75, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = ringColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = eggModel,
	})

	local eggColor = Color3.fromRGB(255, 198, 62)
	local bandColor = Color3.fromRGB(238, 68, 68)
	if worldId == "OnePiece" then
		eggColor = Color3.fromRGB(168, 85, 247)
		bandColor = Color3.fromRGB(250, 204, 21)
	elseif worldId == "JujutsuKaisen" then
		eggColor = Color3.fromRGB(46, 52, 82)
		bandColor = Color3.fromRGB(192, 92, 255)
	end

	local eggMesh = createPart({
		Name = "EggMesh",
		Size = Vector3.new(4.2, 4.2, 4.2),
		Position = Vector3.new(pos.X, pos.Y + 0.35, pos.Z),
		Color = eggColor,
		CanCollide = false,
		Parent = eggModel,
	})
	local eggShape = Instance.new("SpecialMesh")
	eggShape.MeshType = Enum.MeshType.Sphere
	eggShape.Scale = Vector3.new(1, 1.32, 1)
	eggShape.Parent = eggMesh

	local eggBand = createPart({
		Name = "EggBand",
		Size = Vector3.new(4.45, 0.72, 4.45),
		Position = Vector3.new(pos.X, pos.Y + 0.35, pos.Z),
		Color = bandColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = eggModel,
	})
	local bandShape = Instance.new("SpecialMesh")
	bandShape.MeshType = Enum.MeshType.Sphere
	bandShape.Parent = eggBand

	createPart({
		Name = "EggTopCrest",
		Size = Vector3.new(1.25, 1.25, 1.25),
		CFrame = CFrame.new(pos.X, pos.Y + 3.25, pos.Z) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = bandColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = eggModel,
	})

	local eggClick = Instance.new("ClickDetector")
	eggClick.MaxActivationDistance = 28
	eggClick.Parent = eggMesh

	-- Keep only the elevated Egg label cleanly above EggTopCrest
	local existingLabel = eggModel:FindFirstChild("StationLabel", true)
	if existingLabel and existingLabel:IsA("BillboardGui") then
		existingLabel.StudsOffsetWorldSpace = Vector3.new(0, 7.2, 0)
	end

	eggModel.PrimaryPart = base
	eggModel.Parent = parent
	local _ = triggerDisc
end

local function buildAnimeWorldIfMissing(worldId: Types.WorldId)
	local worldCfg = (GameConfig.Worlds :: any)[worldId]
	if not worldCfg then
		return
	end

	local worldContainer = Workspace:FindFirstChild(worldId)
	if not worldContainer then
		local folder = Instance.new("Folder")
		folder.Name = worldId
		folder.Parent = Workspace
		worldContainer = folder
	end
	local realWorld = worldContainer :: Instance

	local spawnPos: Vector3 = worldCfg.SpawnPosition
	local bossPos: Vector3 = worldCfg.BossPosition
	local centerX = (spawnPos.X + bossPos.X) * 0.5

	if not realWorld:FindFirstChild("Ground") then
		local groundFolder = Instance.new("Folder")
		groundFolder.Name = "Ground"
		groundFolder.Parent = realWorld

		buildCheckeredGrass(groundFolder, centerX, 0, 240, 144, 16, COLOR_GRASS_LIGHT, COLOR_GRASS_DARK)

		-- Stone road leading from Spawn toward Boss Arena + branch to Egg
		buildPavedPathSegment(groundFolder, "WorldMainRoad", Vector3.new(spawnPos.X - 18, 2, 0), Vector3.new(bossPos.X - 24, 2, 0), 10, 2.0)
		local eggCfgForPath = (GameConfig.Gacha.Eggs :: any)[worldId]
		if eggCfgForPath then
			buildPavedPathSegment(
				groundFolder,
				"EggBranchRoad",
				Vector3.new(eggCfgForPath.Position.X, 2, 0),
				Vector3.new(eggCfgForPath.Position.X, 2, eggCfgForPath.Position.Z + 5),
				7,
				2.0
			)
		end

		if worldId == "OnePiece" then
			-- Tropical cyan ocean border surrounding Grand Seas island
			createPart({
				Name = "GrandSeasOcean",
				Size = Vector3.new(310, 1.2, 220),
				Position = Vector3.new(centerX, -1.2, 0),
				Color = Color3.fromRGB(48, 178, 244),
				Material = Enum.Material.SmoothPlastic,
				CastShadow = false,
				Parent = groundFolder,
			})
		end

		-- Colorful Low-Poly Buildings, Tiered Cliffs, and Blocky Trees along edges
		local palettes = { "BlueShop", "RedShop", "CreamShop", "TealShop", "VioletShop" }
		for i = -2, 2 do
			local px = centerX + i * 44
			local palN = palettes[((i + 2) % #palettes) + 1]
			local palS = palettes[((i + 4) % #palettes) + 1]
			if i % 2 == 0 then
				buildTieredCliff(groundFolder, "Cliff_N_" .. tostring(i + 3), Vector3.new(px, 2, -62), 24, 16, 15, 0)
				buildTieredCliff(groundFolder, "Cliff_S_" .. tostring(i + 3), Vector3.new(px, 2, 62), 24, 16, 15, 180)
			else
				buildLowPolyBuilding(groundFolder, "Shop_N_" .. tostring(i + 3), Vector3.new(px, 2, -58), Vector3.new(15, 15, 14), 0, palN)
				buildLowPolyBuilding(groundFolder, "Shop_S_" .. tostring(i + 3), Vector3.new(px, 2, 58), Vector3.new(15, 15, 14), 180, palS)
			end
			buildLowPolyTree(groundFolder, "Tree_N_" .. tostring(i + 3), Vector3.new(px + 18, 2, -56), 1.2, i * 25)
			buildLowPolyTree(groundFolder, "Tree_S_" .. tostring(i + 3), Vector3.new(px - 18, 2, 56), 1.2, -i * 25)
		end

		-- Return to Lobby glowing ground ring behind Spawn
		createGlowingGroundRing({
			Parent = groundFolder,
			Name = "ReturnLobbyPortal",
			Position = Vector3.new(spawnPos.X - 20, 2, 0),
			Diameter = 11,
			RingColor = Color3.fromRGB(48, 198, 255),
			Title = "LOBBY",
			Subtitle = "RETURN HUB",
			ActionText = "Return to Lobby",
			StationType = "Teleport",
			ExtraAttributes = { WorldId = "Lobby", TargetWorldId = "Lobby" },
		})
	end

	-- Egg Pedestal at exact GameConfig.Gacha.Eggs[worldId].Position
	local eggCfg = (GameConfig.Gacha.Eggs :: any)[worldId]
	if eggCfg and not realWorld:FindFirstChild("EggPedestal") then
		buildWorldEggPedestal(realWorld, worldId, eggCfg, worldCfg.Boss.Color)
	end

	-- Mob Zone Neon ground ring markers
	if worldCfg.MobZones and not realWorld:FindFirstChild("MobZones") then
		local mzFolder = Instance.new("Folder")
		mzFolder.Name = "MobZones"
		mzFolder.Parent = realWorld
		for idx, zonePos in ipairs(worldCfg.MobZones) do
			createPart({
				Name = "MobZone_" .. tostring(idx),
				Size = Vector3.new(0.14, 28, 28),
				CFrame = CFrame.new(zonePos.X, 2.08, zonePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = worldCfg.RegularEnemy.Color,
				Material = Enum.Material.Neon,
				Transparency = 0.72,
				CanCollide = false,
				CastShadow = false,
				Shape = Enum.PartType.Cylinder,
				Parent = mzFolder,
			})
		end
	end

	-- Boss Arena
	if not realWorld:FindFirstChild("BossArena") then
		local bossArena = Instance.new("Model")
		bossArena.Name = "BossArena"

		local pad = createPart({
			Name = "BossPad",
			Size = Vector3.new(44, 0.5, 44),
			Position = Vector3.new(bossPos.X, 2.25, bossPos.Z),
			Color = Color3.fromRGB(58, 52, 78),
			Parent = bossArena,
		})
		createPart({
			Name = "BossTrim",
			Size = Vector3.new(46, 0.3, 46),
			Position = Vector3.new(bossPos.X, 2.15, bossPos.Z),
			Color = worldCfg.Boss.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = bossArena,
		})
		local ring = createPart({
			Name = "BossRing",
			Size = Vector3.new(0.18, 36, 36),
			CFrame = CFrame.new(bossPos.X, 2.55, bossPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = worldCfg.Boss.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.55,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = bossArena,
		})
		attachFloatingLabel(ring, string.upper(worldCfg.Boss.Name), "WORLD BOSS", worldCfg.Boss.Color, Vector3.new(0, 8, 0), 130)

		bossArena.PrimaryPart = pad
		bossArena.Parent = realWorld
	end
end

-- ============================================================================
-- MINING ZONE & CRYSTAL ORE NODES (Z1_N1..Z4_N4)
-- ============================================================================
local function buildCrystalOreNode(parent: Instance, node: { NodeId: string, OreId: string, Position: Vector3 }, zoneIndex: number)
	local oreCfg = (GameConfig.Mining.Ores :: any)[node.OreId]
	local oreColor = if oreCfg then oreCfg.Color else Color3.fromRGB(180, 180, 180)
	local oreName = if oreCfg then oreCfg.Name else node.OreId

	local nodeModel = Instance.new("Model")
	nodeModel.Name = node.NodeId
	nodeModel:SetAttribute("NodeId", node.NodeId)
	nodeModel:SetAttribute("OreId", node.OreId)
	nodeModel:SetAttribute("ZoneIndex", zoneIndex)

	-- Note: WorldAndVFXController sets Transparency = 0 / 0.82 on ALL BaseParts in nodeModel,
	-- so every BasePart here is intentionally visible (Transparency = 0 when available).
	local rockBase = createPart({
		Name = "RockBase",
		Size = Vector3.new(5.6, 2.4, 5.6),
		Position = node.Position - Vector3.new(0, 0.8, 0),
		Color = Color3.fromRGB(98, 106, 122),
		Parent = nodeModel,
	})
	rockBase:SetAttribute("NodeId", node.NodeId)

	createPart({
		Name = "RockShoulder",
		Size = Vector3.new(4.0, 1.8, 4.2),
		CFrame = CFrame.new(node.Position - Vector3.new(0.4, 0.1, -0.3)) * CFrame.Angles(0, math.rad(28), math.rad(6)),
		Color = Color3.fromRGB(82, 90, 104),
		Parent = nodeModel,
	})

	local crystalMain = createPart({
		Name = "CrystalMain",
		Size = Vector3.new(2.1, 4.6, 2.1),
		CFrame = CFrame.new(node.Position + Vector3.new(0, 1.8, 0)) * CFrame.Angles(math.rad(10), math.rad(22), math.rad(-8)),
		Color = oreColor,
		Material = Enum.Material.Neon,
		Parent = nodeModel,
	})
	crystalMain:SetAttribute("NodeId", node.NodeId)

	-- Tapered tip & surrounding angled crystal spikes
	createWedge({
		Name = "CrystalTip",
		Size = Vector3.new(2.1, 1.5, 2.1),
		CFrame = crystalMain.CFrame * CFrame.new(0, 3.0, 0),
		Color = oreColor,
		Material = Enum.Material.Neon,
		Parent = nodeModel,
	})

	local spikeOffsets = {
		{ Pos = Vector3.new(1.5, 1.1, 0.9), Size = Vector3.new(1.3, 3.0, 1.3), Rot = Vector3.new(-20, 15, 24) },
		{ Pos = Vector3.new(-1.4, 1.0, -0.8), Size = Vector3.new(1.2, 2.8, 1.2), Rot = Vector3.new(18, -22, -26) },
		{ Pos = Vector3.new(-0.9, 0.9, 1.3), Size = Vector3.new(1.1, 2.4, 1.1), Rot = Vector3.new(24, 30, 12) },
		{ Pos = Vector3.new(1.1, 0.8, -1.2), Size = Vector3.new(1.0, 2.2, 1.0), Rot = Vector3.new(-24, -18, -18) },
	}
	for i, sp in ipairs(spikeOffsets) do
		createPart({
			Name = "CrystalShard_" .. tostring(i),
			Size = sp.Size,
			CFrame = CFrame.new(node.Position + sp.Pos) * CFrame.Angles(math.rad(sp.Rot.X), math.rad(sp.Rot.Y), math.rad(sp.Rot.Z)),
			Color = oreColor,
			Material = Enum.Material.Neon,
			Parent = nodeModel,
		})
	end

	local attrs = { NodeId = node.NodeId, OreId = node.OreId, ZoneIndex = zoneIndex }
	attachInteractables(rockBase, "Mine Ore", oreName, attrs, 32)
	if not crystalMain:FindFirstChildOfClass("ClickDetector") then
		local cd = Instance.new("ClickDetector")
		cd.MaxActivationDistance = 32
		cd.Parent = crystalMain
	end
	attachFloatingLabel(crystalMain, oreName, "Click to Mine", oreColor, Vector3.new(0, 3.8, 0), 85)

	nodeModel.PrimaryPart = rockBase
	nodeModel.Parent = parent
end

local function buildMiningZoneIfMissing()
	local mineContainer = Workspace:FindFirstChild("MiningZone")
	if not mineContainer then
		local folder = Instance.new("Folder")
		folder.Name = "MiningZone"
		folder.Parent = Workspace
		mineContainer = folder
	end
	local realMine = mineContainer :: Instance

	if not realMine:FindFirstChild("MineFloor") then
		local mineFloorGroup = Instance.new("Model")
		mineFloorGroup.Name = "MineFloor"

		local baseFloor = createPart({
			Name = "MineBaseFloor",
			Size = Vector3.new(136, 4, 256),
			Position = Vector3.new(0, 0, 555),
			Color = Color3.fromRGB(98, 108, 126),
			Parent = mineFloorGroup,
		})

		-- Side grass-capped canyon cliffs & glowing crystal lanterns
		for z = 445, 665, 44 do
			buildTieredCliff(mineFloorGroup, "MineCliff_W_" .. tostring(z), Vector3.new(-62, 2, z), 22, 34, 18, 6)
			buildTieredCliff(mineFloorGroup, "MineCliff_E_" .. tostring(z), Vector3.new(62, 2, z), 22, 34, 18, -6)
		end

		buildPavedPathSegment(mineFloorGroup, "MineCenterAvenue", Vector3.new(0, 2, 434), Vector3.new(0, 2, 665), 10, 2.0)

		createGlowingGroundRing({
			Parent = mineFloorGroup,
			Name = "ReturnLobbyPortal",
			Position = Vector3.new(0, 2, 434),
			Diameter = 11,
			RingColor = Color3.fromRGB(48, 198, 255),
			Title = "LOBBY",
			Subtitle = "RETURN HUB",
			ActionText = "Return to Lobby",
			StationType = "Teleport",
			ExtraAttributes = { WorldId = "Lobby", TargetWorldId = "Lobby" },
		})

		createGlowingGroundRing({
			Parent = mineFloorGroup,
			Name = "MineUpgradeStation",
			Position = Vector3.new(20, 2, 452),
			Diameter = 10,
			RingColor = Color3.fromRGB(255, 212, 72),
			Title = "MINE UPGRADES",
			Subtitle = "PICKAXE & ZONES",
			ActionText = "Open Mine Menu",
			StationType = "Mine",
			ExtraAttributes = { WorldId = "MiningZone" },
		})

		mineFloorGroup.PrimaryPart = baseFloor
		mineFloorGroup.Parent = realMine
	end

	local nodesFolder = realMine:FindFirstChild("OreNodes")
	if not nodesFolder then
		local folder = Instance.new("Folder")
		folder.Name = "OreNodes"
		folder.Parent = realMine
		nodesFolder = folder
	end
	local realNodes = nodesFolder :: Instance

	local zoneColors = {
		Color3.fromRGB(224, 142, 78),
		Color3.fromRGB(168, 188, 212),
		Color3.fromRGB(72, 214, 245),
		Color3.fromRGB(218, 122, 255),
	}

	for zoneIndex, zoneCfg in pairs(GameConfig.Mining.Zones) do
		local zonePadName = "ZonePad_" .. tostring(zoneIndex)
		if not realMine:FindFirstChild(zonePadName) then
			local accent = zoneColors[zoneIndex] or Color3.fromRGB(165, 225, 255)
			local pad = createPart({
				Name = zonePadName,
				Size = Vector3.new(68, 0.45, 42),
				Position = Vector3.new(zoneCfg.Center.X, 2.22, zoneCfg.Center.Z),
				Color = Color3.fromRGB(76, 82, 98),
				Parent = realMine,
			})
			createPart({
				Name = zonePadName .. "_Border",
				Size = Vector3.new(70, 0.25, 44),
				Position = Vector3.new(zoneCfg.Center.X, 2.12, zoneCfg.Center.Z),
				Color = accent,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = realMine,
			})
			attachFloatingLabel(
				pad,
				string.format("ZONE %d: %s", zoneIndex, string.upper(zoneCfg.Name)),
				string.format("Pickaxe Lv.%d+", zoneCfg.RequiredPickaxeLevel),
				accent,
				Vector3.new(0, 6.5, 0),
				95
			)
		end

		for _, node in ipairs(zoneCfg.Nodes) do
			if not realNodes:FindFirstChild(node.NodeId) then
				buildCrystalOreNode(realNodes, node, zoneIndex)
			end
		end
	end
end

-- ============================================================================
-- DUNGEON ARENAS (TRIAL & RAID)
-- ============================================================================
local function buildDungeonArenasIfMissing()
	local arenas = Workspace:FindFirstChild("DungeonArenas")
	if not arenas then
		local folder = Instance.new("Folder")
		folder.Name = "DungeonArenas"
		folder.Parent = Workspace
		arenas = folder
	end
	local realArenas = arenas :: Instance

	if not realArenas:FindFirstChild("Trial") then
		local trialModel = Instance.new("Model")
		trialModel.Name = "Trial"
		local pos = GameConfig.DungeonArenas.Trial
		local floor = createPart({
			Name = "TrialFloor",
			Size = Vector3.new(116, 4, 116),
			Position = pos - Vector3.new(0, 5, 0),
			Color = Color3.fromRGB(58, 76, 112),
			Parent = trialModel,
		})
		createPart({
			Name = "TrialRing",
			Size = Vector3.new(0.18, 86, 86),
			CFrame = CFrame.new(pos.X, pos.Y - 2.9, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(72, 198, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.65,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = trialModel,
		})
		for i = 1, 8 do
			local ang = (i - 1) * (math.pi * 2 / 8)
			local px = pos.X + math.cos(ang) * 52
			local pz = pos.Z + math.sin(ang) * 52
			createPart({
				Name = "TrialPillar_" .. tostring(i),
				Size = Vector3.new(4, 18, 4),
				Position = Vector3.new(px, pos.Y + 6, pz),
				Color = Color3.fromRGB(72, 198, 255),
				Material = Enum.Material.Neon,
				Parent = trialModel,
			})
		end
		trialModel.PrimaryPart = floor
		trialModel.Parent = realArenas
	end

	if not realArenas:FindFirstChild("Raid") then
		local raidModel = Instance.new("Model")
		raidModel.Name = "Raid"
		local pos = GameConfig.DungeonArenas.Raid
		local floor = createPart({
			Name = "RaidFloor",
			Size = Vector3.new(132, 4, 132),
			Position = pos - Vector3.new(0, 5, 0),
			Color = Color3.fromRGB(68, 42, 56),
			Parent = raidModel,
		})
		createPart({
			Name = "RaidRing",
			Size = Vector3.new(0.18, 96, 96),
			CFrame = CFrame.new(pos.X, pos.Y - 2.9, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(248, 72, 92),
			Material = Enum.Material.Neon,
			Transparency = 0.60,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = raidModel,
		})
		for i = 1, 8 do
			local ang = (i - 1) * (math.pi * 2 / 8)
			local px = pos.X + math.cos(ang) * 58
			local pz = pos.Z + math.sin(ang) * 58
			createPart({
				Name = "RaidPillar_" .. tostring(i),
				Size = Vector3.new(4.5, 20, 4.5),
				Position = Vector3.new(px, pos.Y + 7, pz),
				Color = Color3.fromRGB(248, 72, 92),
				Material = Enum.Material.Neon,
				Parent = raidModel,
			})
		end
		raidModel.PrimaryPart = floor
		raidModel.Parent = realArenas
	end
end

-- ============================================================================
-- 45 DETAILED BLOCKY R6 ANIME UNIT RIGS
-- ============================================================================
type UnitVisualStyle = {
	SkinColor: Color3?,
	TorsoColor: Color3?,
	LegColor: Color3?,
	ArmColor: Color3?,
	BeltColor: Color3?,
	HairColor: Color3,
	HairStyle: string, -- "SpikyGoku"|"TallVegeta"|"SweptBang"|"ShortCut"|"Bob"|"WavyLong"|"Bald"|"SpikyWild"|"StarSpiky"
	HairNeon: boolean?,
	Headgear: string?, -- "StrawHat"|"LawHat"|"ChopperHat"|"Turban"|"Blindfold"|"Glasses"|"PandaEars"|"PirateHat"|"Horns"|"Bandana"|"None"
	EyeStyle: string?, -- "Fierce"|"Crimson"|"Cyan"|"Gold"|"Purple"|"Glasses"|"Blindfold"|"Dots"|"ThirdEye"|"Scar"
	BackAccessory: string?, -- "BackSword"|"Cape"|"WhiteScarf"|"ShadowSpikes"|"RikaCrown"
	BackColor: Color3?,
	Weapon: string?, -- "SpiritSword"|"Katana"|"TripleKatana"|"Nodachi"|"Saber"|"Club"|"Staff"|"Hammer"|"Cleaver"|"Spear"|"Orb"|"Slingshot"|"IfritFlame"
	WeaponColor: Color3?,
	WeaponNeon: boolean?,
	Scale: number?,
}

local UNIT_STYLES: { [string]: UnitVisualStyle } = {
	-- Dragon Ball (15)
	DB_Krillin = {
		HairColor = Color3.fromRGB(255, 224, 196), HairStyle = "Bald", EyeStyle = "Dots",
		TorsoColor = Color3.fromRGB(238, 114, 38), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(238, 114, 38),
		BeltColor = Color3.fromRGB(36, 78, 178),
	},
	DB_Yamcha = {
		HairColor = Color3.fromRGB(28, 28, 36), HairStyle = "SweptBang", EyeStyle = "Scar",
		TorsoColor = Color3.fromRGB(232, 108, 44), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(232, 108, 44),
		BeltColor = Color3.fromRGB(48, 88, 184),
	},
	DB_Tien = {
		HairColor = COLOR_SKIN, HairStyle = "Bald", EyeStyle = "ThirdEye",
		TorsoColor = Color3.fromRGB(64, 152, 92), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(52, 128, 78),
		BeltColor = Color3.fromRGB(238, 206, 92),
	},
	DB_Piccolo = {
		SkinColor = Color3.fromRGB(92, 186, 98), HairColor = Color3.fromRGB(240, 242, 248), HairStyle = "Bald",
		Headgear = "Turban", EyeStyle = "Fierce", BackAccessory = "Cape", BackColor = Color3.fromRGB(238, 240, 248),
		TorsoColor = Color3.fromRGB(116, 62, 168), ArmColor = Color3.fromRGB(92, 186, 98), LegColor = Color3.fromRGB(116, 62, 168),
		BeltColor = Color3.fromRGB(214, 64, 72),
	},
	DB_Gohan = {
		HairColor = Color3.fromRGB(26, 28, 36), HairStyle = "SweptBang", EyeStyle = "Fierce",
		BackAccessory = "Cape", BackColor = Color3.fromRGB(238, 240, 248),
		TorsoColor = Color3.fromRGB(112, 66, 178), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(112, 66, 178),
		BeltColor = Color3.fromRGB(218, 62, 68),
	},
	DB_Gohan_Evo = {
		HairColor = Color3.fromRGB(232, 238, 248), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Crimson",
		TorsoColor = Color3.fromRGB(108, 62, 172), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(92, 52, 148),
		BeltColor = Color3.fromRGB(228, 56, 78), Weapon = "Orb", WeaponColor = Color3.fromRGB(235, 62, 96), WeaponNeon = true,
	},
	DB_Trunks = {
		HairColor = Color3.fromRGB(186, 152, 238), HairStyle = "SweptBang", EyeStyle = "Fierce",
		BackAccessory = "BackSword", BackColor = Color3.fromRGB(212, 56, 56),
		TorsoColor = Color3.fromRGB(68, 118, 212), ArmColor = Color3.fromRGB(68, 118, 212), LegColor = Color3.fromRGB(42, 46, 58),
		BeltColor = Color3.fromRGB(212, 176, 72),
	},
	DB_Trunks_Evo = {
		HairColor = Color3.fromRGB(255, 224, 72), HairStyle = "TallVegeta", HairNeon = true, EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(72, 132, 228), ArmColor = Color3.fromRGB(72, 132, 228), LegColor = Color3.fromRGB(42, 46, 58),
		BeltColor = Color3.fromRGB(255, 214, 72), Weapon = "SpiritSword", WeaponColor = Color3.fromRGB(72, 218, 255), WeaponNeon = true,
	},
	DB_Vegeta = {
		HairColor = Color3.fromRGB(24, 26, 34), HairStyle = "TallVegeta", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 242, 248), ArmColor = Color3.fromRGB(42, 78, 178), LegColor = Color3.fromRGB(42, 78, 178),
		BeltColor = Color3.fromRGB(245, 198, 62),
	},
	DB_Vegeta_Evo = {
		HairColor = Color3.fromRGB(158, 64, 224), HairStyle = "TallVegeta", HairNeon = true, EyeStyle = "Purple",
		TorsoColor = Color3.fromRGB(58, 52, 98), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(46, 42, 82),
		BeltColor = Color3.fromRGB(255, 198, 72), Weapon = "Orb", WeaponColor = Color3.fromRGB(178, 68, 245), WeaponNeon = true,
	},
	DB_Goku = {
		HairColor = Color3.fromRGB(24, 24, 30), HairStyle = "SpikyGoku", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 114, 38), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(238, 114, 38),
		BeltColor = Color3.fromRGB(32, 82, 198),
	},
	DB_Goku_Evo = {
		HairColor = Color3.fromRGB(224, 234, 248), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(242, 216, 188), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(36, 72, 168),
		BeltColor = Color3.fromRGB(108, 206, 255), Weapon = "Orb", WeaponColor = Color3.fromRGB(115, 206, 255), WeaponNeon = true,
	},
	DB_Broly = {
		HairColor = Color3.fromRGB(28, 36, 32), HairStyle = "SpikyWild", EyeStyle = "Fierce", Scale = 1.15,
		TorsoColor = Color3.fromRGB(245, 210, 178), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(122, 56, 152),
		BeltColor = Color3.fromRGB(68, 212, 92),
	},
	DB_Broly_Evo = {
		HairColor = Color3.fromRGB(108, 255, 86), HairStyle = "SpikyWild", HairNeon = true, EyeStyle = "Cyan", Scale = 1.2,
		TorsoColor = Color3.fromRGB(245, 210, 178), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(98, 42, 138),
		BeltColor = Color3.fromRGB(52, 238, 108), Weapon = "Orb", WeaponColor = Color3.fromRGB(92, 255, 112), WeaponNeon = true,
	},
	DB_Vegito_Craft = {
		HairColor = Color3.fromRGB(48, 188, 255), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Cyan", Scale = 1.15,
		TorsoColor = Color3.fromRGB(36, 86, 198), ArmColor = Color3.fromRGB(238, 114, 38), LegColor = Color3.fromRGB(36, 86, 198),
		BeltColor = Color3.fromRGB(255, 212, 68), Weapon = "SpiritSword", WeaponColor = Color3.fromRGB(64, 208, 255), WeaponNeon = true,
	},

	-- One Piece (15)
	OP_Usopp = {
		HairColor = Color3.fromRGB(28, 28, 34), HairStyle = "SpikyWild", Headgear = "Glasses", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(146, 118, 72), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(108, 86, 56),
		BeltColor = Color3.fromRGB(255, 168, 52), Weapon = "Slingshot", WeaponColor = Color3.fromRGB(132, 82, 42),
	},
	OP_Chopper = {
		SkinColor = Color3.fromRGB(218, 168, 118), HairColor = Color3.fromRGB(238, 124, 166), HairStyle = "Bald",
		Headgear = "ChopperHat", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(110, 198, 255), ArmColor = Color3.fromRGB(218, 168, 118), LegColor = Color3.fromRGB(162, 68, 78),
		BeltColor = Color3.fromRGB(240, 224, 120),
	},
	OP_Nami = {
		HairColor = Color3.fromRGB(245, 138, 56), HairStyle = "WavyLong", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(72, 168, 232), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(48, 82, 152),
		BeltColor = Color3.fromRGB(255, 216, 72), Weapon = "Staff", WeaponColor = Color3.fromRGB(92, 198, 255), WeaponNeon = true,
	},
	OP_Sanji = {
		HairColor = Color3.fromRGB(248, 218, 78), HairStyle = "SweptBang", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(34, 38, 52), ArmColor = Color3.fromRGB(34, 38, 52), LegColor = Color3.fromRGB(30, 34, 46),
		BeltColor = Color3.fromRGB(232, 192, 56), Weapon = "IfritFlame", WeaponColor = Color3.fromRGB(82, 198, 255), WeaponNeon = true,
	},
	OP_Law = {
		HairColor = Color3.fromRGB(28, 30, 38), HairStyle = "ShortCut", Headgear = "LawHat", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(228, 198, 64), ArmColor = Color3.fromRGB(36, 38, 48), LegColor = Color3.fromRGB(48, 62, 108),
		BeltColor = Color3.fromRGB(92, 224, 245), Weapon = "Nodachi", WeaponColor = Color3.fromRGB(212, 218, 232),
	},
	OP_Law_Evo = {
		HairColor = Color3.fromRGB(28, 30, 38), HairStyle = "ShortCut", Headgear = "LawHat", EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(240, 212, 72), ArmColor = Color3.fromRGB(32, 34, 44), LegColor = Color3.fromRGB(42, 54, 96),
		BeltColor = Color3.fromRGB(115, 245, 255), Weapon = "Nodachi", WeaponColor = Color3.fromRGB(115, 245, 255), WeaponNeon = true,
	},
	OP_Zoro = {
		HairColor = Color3.fromRGB(54, 178, 86), HairStyle = "ShortCut", EyeStyle = "Scar",
		TorsoColor = Color3.fromRGB(36, 98, 56), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(32, 36, 44),
		BeltColor = Color3.fromRGB(198, 52, 62), Weapon = "TripleKatana", WeaponColor = Color3.fromRGB(186, 128, 245),
	},
	OP_Zoro_Evo = {
		HairColor = Color3.fromRGB(48, 218, 98), HairStyle = "ShortCut", Headgear = "Bandana", EyeStyle = "Scar",
		TorsoColor = Color3.fromRGB(28, 72, 46), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(28, 30, 38),
		BeltColor = Color3.fromRGB(186, 82, 245), Weapon = "TripleKatana", WeaponColor = Color3.fromRGB(186, 82, 245), WeaponNeon = true,
	},
	OP_Shanks = {
		HairColor = Color3.fromRGB(204, 42, 52), HairStyle = "SweptBang", EyeStyle = "Scar",
		BackAccessory = "Cape", BackColor = Color3.fromRGB(32, 34, 44),
		TorsoColor = Color3.fromRGB(238, 240, 248), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(68, 56, 48),
		BeltColor = Color3.fromRGB(198, 46, 56), Weapon = "Saber", WeaponColor = Color3.fromRGB(232, 236, 245),
	},
	OP_Shanks_Evo = {
		HairColor = Color3.fromRGB(232, 38, 48), HairStyle = "SweptBang", EyeStyle = "Crimson",
		BackAccessory = "Cape", BackColor = Color3.fromRGB(128, 22, 34),
		TorsoColor = Color3.fromRGB(238, 240, 248), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(48, 38, 34),
		BeltColor = Color3.fromRGB(255, 86, 86), Weapon = "Saber", WeaponColor = Color3.fromRGB(255, 78, 86), WeaponNeon = true,
	},
	OP_Luffy = {
		HairColor = Color3.fromRGB(24, 24, 30), HairStyle = "ShortCut", Headgear = "StrawHat", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(224, 52, 56), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(52, 92, 178),
		BeltColor = Color3.fromRGB(248, 212, 72),
	},
	OP_Luffy_Evo = {
		HairColor = Color3.fromRGB(248, 248, 255), HairStyle = "SpikyWild", HairNeon = true, EyeStyle = "Crimson",
		BackAccessory = "WhiteScarf", BackColor = Color3.fromRGB(248, 248, 255),
		TorsoColor = Color3.fromRGB(242, 244, 252), ArmColor = Color3.fromRGB(248, 248, 255), LegColor = Color3.fromRGB(238, 240, 250),
		BeltColor = Color3.fromRGB(168, 86, 232),
	},
	OP_Kaido = {
		HairColor = Color3.fromRGB(24, 26, 36), HairStyle = "SpikyWild", Headgear = "Horns", EyeStyle = "Fierce", Scale = 1.2,
		BackAccessory = "Cape", BackColor = Color3.fromRGB(142, 86, 198),
		TorsoColor = Color3.fromRGB(236, 198, 172), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(48, 52, 78),
		BeltColor = Color3.fromRGB(240, 186, 72), Weapon = "Club", WeaponColor = Color3.fromRGB(78, 84, 98),
	},
	OP_Kaido_Evo = {
		HairColor = Color3.fromRGB(255, 112, 42), HairStyle = "SpikyWild", HairNeon = true, Headgear = "Horns", EyeStyle = "Gold", Scale = 1.24,
		BackAccessory = "Cape", BackColor = Color3.fromRGB(238, 78, 38),
		TorsoColor = Color3.fromRGB(255, 128, 56), ArmColor = Color3.fromRGB(255, 152, 76), LegColor = Color3.fromRGB(58, 38, 42),
		BeltColor = Color3.fromRGB(255, 216, 78), Weapon = "Club", WeaponColor = Color3.fromRGB(255, 118, 42), WeaponNeon = true,
	},
	OP_Roger_Craft = {
		HairColor = Color3.fromRGB(26, 28, 34), HairStyle = "ShortCut", Headgear = "PirateHat", EyeStyle = "Fierce", Scale = 1.15,
		BackAccessory = "Cape", BackColor = Color3.fromRGB(212, 46, 52),
		TorsoColor = Color3.fromRGB(204, 48, 54), ArmColor = Color3.fromRGB(212, 46, 52), LegColor = Color3.fromRGB(36, 38, 48),
		BeltColor = Color3.fromRGB(255, 206, 72), Weapon = "Saber", WeaponColor = Color3.fromRGB(255, 212, 82), WeaponNeon = true,
	},

	-- Jujutsu Kaisen (15)
	JJK_Miwa = {
		HairColor = Color3.fromRGB(118, 196, 245), HairStyle = "WavyLong", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(32, 44, 72), ArmColor = Color3.fromRGB(32, 44, 72), LegColor = Color3.fromRGB(28, 38, 62),
		BeltColor = Color3.fromRGB(214, 232, 255), Weapon = "Katana", WeaponColor = Color3.fromRGB(220, 232, 245),
	},
	JJK_Panda = {
		SkinColor = Color3.fromRGB(242, 242, 248), HairColor = Color3.fromRGB(32, 34, 42), HairStyle = "Bald",
		Headgear = "PandaEars", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 238, 244), ArmColor = Color3.fromRGB(32, 34, 42), LegColor = Color3.fromRGB(32, 34, 42),
		BeltColor = Color3.fromRGB(212, 62, 72),
	},
	JJK_Nobara = {
		HairColor = Color3.fromRGB(168, 92, 62), HairStyle = "Bob", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(34, 38, 62), ArmColor = Color3.fromRGB(34, 38, 62), LegColor = Color3.fromRGB(34, 38, 62),
		BeltColor = Color3.fromRGB(142, 92, 56), Weapon = "Hammer", WeaponColor = Color3.fromRGB(148, 92, 52),
	},
	JJK_Nanami = {
		HairColor = Color3.fromRGB(232, 206, 108), HairStyle = "SweptBang", Headgear = "Glasses", EyeStyle = "Glasses",
		TorsoColor = Color3.fromRGB(214, 192, 118), ArmColor = Color3.fromRGB(214, 192, 118), LegColor = Color3.fromRGB(186, 166, 102),
		BeltColor = Color3.fromRGB(68, 138, 212), Weapon = "Cleaver", WeaponColor = Color3.fromRGB(226, 228, 238),
	},
	JJK_Megumi = {
		HairColor = Color3.fromRGB(26, 30, 48), HairStyle = "StarSpiky", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(34, 40, 64), ArmColor = Color3.fromRGB(34, 40, 64), LegColor = Color3.fromRGB(28, 32, 52),
		BeltColor = Color3.fromRGB(98, 66, 178),
	},
	JJK_Megumi_Evo = {
		HairColor = Color3.fromRGB(22, 24, 42), HairStyle = "StarSpiky", EyeStyle = "Purple",
		BackAccessory = "ShadowSpikes", BackColor = Color3.fromRGB(132, 92, 232),
		TorsoColor = Color3.fromRGB(24, 28, 48), ArmColor = Color3.fromRGB(24, 28, 48), LegColor = Color3.fromRGB(20, 22, 38),
		BeltColor = Color3.fromRGB(132, 92, 232), Weapon = "Orb", WeaponColor = Color3.fromRGB(132, 92, 232), WeaponNeon = true,
	},
	JJK_Yuji = {
		HairColor = Color3.fromRGB(242, 132, 148), HairStyle = "SpikyGoku", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(32, 36, 52), ArmColor = Color3.fromRGB(32, 36, 52), LegColor = Color3.fromRGB(30, 32, 46),
		BeltColor = Color3.fromRGB(224, 68, 82), Weapon = "Orb", WeaponColor = Color3.fromRGB(224, 62, 86), WeaponNeon = true,
	},
	JJK_Yuji_Evo = {
		HairColor = Color3.fromRGB(248, 148, 168), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Crimson",
		TorsoColor = Color3.fromRGB(36, 28, 44), ArmColor = Color3.fromRGB(224, 62, 82), LegColor = Color3.fromRGB(28, 24, 38),
		BeltColor = Color3.fromRGB(255, 86, 118), Weapon = "Orb", WeaponColor = Color3.fromRGB(255, 62, 92), WeaponNeon = true,
	},
	JJK_Yuta = {
		HairColor = Color3.fromRGB(32, 36, 52), HairStyle = "SweptBang", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 240, 248), ArmColor = Color3.fromRGB(238, 240, 248), LegColor = Color3.fromRGB(28, 32, 46),
		BeltColor = Color3.fromRGB(168, 72, 232), Weapon = "Katana", WeaponColor = Color3.fromRGB(192, 118, 255), WeaponNeon = true,
	},
	JJK_Yuta_Evo = {
		HairColor = Color3.fromRGB(24, 28, 44), HairStyle = "SweptBang", EyeStyle = "Purple",
		BackAccessory = "RikaCrown", BackColor = Color3.fromRGB(198, 92, 255),
		TorsoColor = Color3.fromRGB(255, 255, 255), ArmColor = Color3.fromRGB(255, 255, 255), LegColor = Color3.fromRGB(28, 30, 44),
		BeltColor = Color3.fromRGB(198, 92, 255), Weapon = "Katana", WeaponColor = Color3.fromRGB(218, 112, 255), WeaponNeon = true,
	},
	JJK_Gojo = {
		HairColor = Color3.fromRGB(238, 244, 255), HairStyle = "TallVegeta", Headgear = "Blindfold", EyeStyle = "Blindfold",
		TorsoColor = Color3.fromRGB(26, 32, 48), ArmColor = Color3.fromRGB(26, 32, 48), LegColor = Color3.fromRGB(22, 26, 40),
		BeltColor = Color3.fromRGB(82, 182, 255), Weapon = "Orb", WeaponColor = Color3.fromRGB(86, 198, 255), WeaponNeon = true,
	},
	JJK_Gojo_Evo = {
		HairColor = Color3.fromRGB(245, 248, 255), HairStyle = "TallVegeta", HairNeon = true, EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(28, 36, 56), ArmColor = Color3.fromRGB(28, 36, 56), LegColor = Color3.fromRGB(24, 28, 44),
		BeltColor = Color3.fromRGB(192, 92, 255), Weapon = "Orb", WeaponColor = Color3.fromRGB(192, 82, 255), WeaponNeon = true,
	},
	JJK_Sukuna = {
		HairColor = Color3.fromRGB(238, 124, 142), HairStyle = "SpikyWild", EyeStyle = "Crimson",
		TorsoColor = Color3.fromRGB(238, 234, 236), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(32, 28, 38),
		BeltColor = Color3.fromRGB(188, 38, 52), Weapon = "Orb", WeaponColor = Color3.fromRGB(245, 56, 82), WeaponNeon = true,
	},
	JJK_Sukuna_Evo = {
		HairColor = Color3.fromRGB(245, 132, 152), HairStyle = "SpikyWild", EyeStyle = "Crimson", Scale = 1.2,
		BackAccessory = "ShadowSpikes", BackColor = Color3.fromRGB(224, 38, 58),
		TorsoColor = Color3.fromRGB(178, 32, 48), ArmColor = Color3.fromRGB(238, 206, 184), LegColor = Color3.fromRGB(28, 24, 32),
		BeltColor = Color3.fromRGB(255, 168, 68), Weapon = "SpiritSword", WeaponColor = Color3.fromRGB(255, 92, 62), WeaponNeon = true,
	},
	JJK_Toji_Craft = {
		HairColor = Color3.fromRGB(26, 28, 36), HairStyle = "SweptBang", EyeStyle = "Scar", Scale = 1.15,
		BackAccessory = "WhiteScarf", BackColor = Color3.fromRGB(142, 118, 168),
		TorsoColor = Color3.fromRGB(36, 38, 46), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(218, 220, 228),
		BeltColor = Color3.fromRGB(168, 224, 255), Weapon = "Spear", WeaponColor = Color3.fromRGB(186, 232, 255), WeaponNeon = true,
	},
}

local function weldPartToRoot(part: BasePart, root: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

local function addWeldedPart(
	parentInstance: Instance,
	root: BasePart,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = createPart({
		Name = name,
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
		Anchored = false,
		CanCollide = false,
		CastShadow = false,
		Shape = shape,
		Parent = parentInstance,
	})
	weldPartToRoot(p, root)
	return p
end

local function addFaceDetails(model: Model, headPart: BasePart, headCenter: CFrame, scale: number, eyeStyle: string)
	if eyeStyle == "Blindfold" then
		return
	end

	local faceFolder = Instance.new("Folder")
	faceFolder.Name = "FaceDetails"
	faceFolder.Parent = model

	local zFront = -0.71 * scale
	local eyeColor = Color3.fromRGB(20, 22, 30)
	local eyeMat = Enum.Material.SmoothPlastic
	if eyeStyle == "Crimson" then
		eyeColor = Color3.fromRGB(248, 52, 72)
		eyeMat = Enum.Material.Neon
	elseif eyeStyle == "Cyan" then
		eyeColor = Color3.fromRGB(72, 218, 255)
		eyeMat = Enum.Material.Neon
	elseif eyeStyle == "Gold" then
		eyeColor = Color3.fromRGB(255, 212, 56)
		eyeMat = Enum.Material.Neon
	elseif eyeStyle == "Purple" then
		eyeColor = Color3.fromRGB(186, 82, 255)
		eyeMat = Enum.Material.Neon
	end

	-- Crisp anime eyes + brows on -Z face welded to Head
	for _, side in ipairs({ -1, 1 }) do
		addWeldedPart(
			faceFolder,
			headPart,
			if side < 0 then "LeftEye" else "RightEye",
			Vector3.new(0.24, 0.18, 0.04) * scale,
			headCenter * CFrame.new(side * 0.28 * scale, 0.05 * scale, zFront),
			eyeColor,
			eyeMat
		)
		addWeldedPart(
			faceFolder,
			headPart,
			if side < 0 then "LeftBrow" else "RightBrow",
			Vector3.new(0.30, 0.07, 0.04) * scale,
			headCenter * CFrame.new(side * 0.28 * scale, 0.21 * scale, zFront) * CFrame.Angles(0, 0, math.rad(side * -12)),
			Color3.fromRGB(24, 26, 34)
		)
	end

	if eyeStyle == "Dots" then
		for row = 0, 2 do
			for _, side in ipairs({ -1, 1 }) do
				addWeldedPart(
					faceFolder,
					headPart,
					string.format("ForeheadDot_%d_%d", row, side),
					Vector3.new(0.08, 0.08, 0.04) * scale,
					headCenter * CFrame.new(side * 0.14 * scale, (0.30 + row * 0.13) * scale, zFront),
					Color3.fromRGB(128, 64, 42)
				)
			end
		end
	elseif eyeStyle == "ThirdEye" then
		addWeldedPart(
			faceFolder,
			headPart,
			"ThirdEye",
			Vector3.new(0.14, 0.24, 0.04) * scale,
			headCenter * CFrame.new(0, 0.36 * scale, zFront),
			Color3.fromRGB(36, 36, 44)
		)
	elseif eyeStyle == "Scar" then
		addWeldedPart(
			faceFolder,
			headPart,
			"EyeScar",
			Vector3.new(0.06, 0.42, 0.04) * scale,
			headCenter * CFrame.new(-0.28 * scale, 0.04 * scale, zFront - 0.01 * scale) * CFrame.Angles(0, 0, math.rad(12)),
			Color3.fromRGB(178, 48, 56)
		)
	end
end

local function addHairAndHeadgear(model: Model, headPart: BasePart, headCenter: CFrame, scale: number, style: UnitVisualStyle)
	local hairColor = style.HairColor
	local hairMat = if style.HairNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local hairStyle = style.HairStyle

	-- Required HairOrCrown base part welded to Head
	local crownSize = if hairStyle == "Bald" then Vector3.new(0.2, 0.1, 0.2) else Vector3.new(1.52, 0.52, 1.52)
	local crownPos = if hairStyle == "Bald" then Vector3.new(0, 0.68 * scale, 0) else Vector3.new(0, 0.68 * scale, 0.05 * scale)
	local crownColor = if hairStyle == "Bald" then (style.SkinColor or COLOR_SKIN) else hairColor
	addWeldedPart(model, headPart, "HairOrCrown", crownSize * scale, headCenter * CFrame.new(crownPos), crownColor, hairMat)

	if hairStyle == "SpikyGoku" or hairStyle == "SpikyWild" then
		local spikes = {
			{ Offset = Vector3.new(-0.72, 0.55, 0.05), Size = Vector3.new(0.95, 0.45, 0.72), Rot = Vector3.new(0, 0, 28) },
			{ Offset = Vector3.new(0.76, 0.45, 0.05), Size = Vector3.new(0.95, 0.45, 0.72), Rot = Vector3.new(0, 0, -24) },
			{ Offset = Vector3.new(-0.42, 0.92, 0.12), Size = Vector3.new(0.68, 0.78, 0.68), Rot = Vector3.new(-10, 0, 20) },
			{ Offset = Vector3.new(0.42, 0.96, 0.12), Size = Vector3.new(0.68, 0.85, 0.68), Rot = Vector3.new(-10, 0, -18) },
			{ Offset = Vector3.new(0.0, 1.05, 0.18), Size = Vector3.new(0.64, 0.95, 0.66), Rot = Vector3.new(-15, 0, 0) },
			{ Offset = Vector3.new(0, 0.25, 0.72), Size = Vector3.new(1.36, 0.95, 0.35), Rot = Vector3.new(0, 0, 0) },
		}
		for i, sp in ipairs(spikes) do
			addWeldedPart(
				model,
				headPart,
				"HairSpike_" .. tostring(i),
				sp.Size * scale,
				headCenter * CFrame.new(sp.Offset * scale) * CFrame.Angles(math.rad(sp.Rot.X), math.rad(sp.Rot.Y), math.rad(sp.Rot.Z)),
				hairColor,
				hairMat
			)
		end
	elseif hairStyle == "TallVegeta" or hairStyle == "StarSpiky" then
		local tallSpikes = {
			{ Offset = Vector3.new(0, 1.15, 0.08), Size = Vector3.new(0.85, 1.15, 0.85), Rot = Vector3.new(-8, 0, 0) },
			{ Offset = Vector3.new(-0.46, 0.96, 0.08), Size = Vector3.new(0.55, 0.9, 0.65), Rot = Vector3.new(0, 0, 22) },
			{ Offset = Vector3.new(0.46, 0.96, 0.08), Size = Vector3.new(0.55, 0.9, 0.65), Rot = Vector3.new(0, 0, -22) },
			{ Offset = Vector3.new(0, 0.30, 0.70), Size = Vector3.new(1.34, 0.9, 0.35), Rot = Vector3.new(0, 0, 0) },
		}
		for i, sp in ipairs(tallSpikes) do
			addWeldedPart(
				model,
				headPart,
				"TallSpike_" .. tostring(i),
				sp.Size * scale,
				headCenter * CFrame.new(sp.Offset * scale) * CFrame.Angles(math.rad(sp.Rot.X), math.rad(sp.Rot.Y), math.rad(sp.Rot.Z)),
				hairColor,
				hairMat
			)
		end
	elseif hairStyle == "SweptBang" or hairStyle == "Bob" or hairStyle == "WavyLong" then
		addWeldedPart(model, headPart, "HairBack", Vector3.new(1.48, if hairStyle == "WavyLong" then 1.85 else 1.2, 0.42) * scale, headCenter * CFrame.new(0, if hairStyle == "WavyLong" then -0.25 * scale else 0.1 * scale, 0.66 * scale), hairColor, hairMat)
		addWeldedPart(model, headPart, "HairBangL", Vector3.new(0.55, 0.55, 0.25) * scale, headCenter * CFrame.new(-0.42 * scale, 0.42 * scale, -0.68 * scale) * CFrame.Angles(0, 0, math.rad(16)), hairColor, hairMat)
		addWeldedPart(model, headPart, "HairBangR", Vector3.new(0.55, 0.55, 0.25) * scale, headCenter * CFrame.new(0.42 * scale, 0.42 * scale, -0.68 * scale) * CFrame.Angles(0, 0, math.rad(-16)), hairColor, hairMat)
	elseif hairStyle == "ShortCut" then
		addWeldedPart(model, headPart, "HairBackShort", Vector3.new(1.44, 0.9, 0.35) * scale, headCenter * CFrame.new(0, 0.2 * scale, 0.68 * scale), hairColor, hairMat)
	end

	-- Signature Headgear welded to Head
	local hg = style.Headgear
	if hg == "StrawHat" then
		addWeldedPart(model, headPart, "StrawBrim", Vector3.new(0.14, 2.55, 2.55) * scale, headCenter * CFrame.new(0, 0.56 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 212, 82), nil, Enum.PartType.Cylinder)
		addWeldedPart(model, headPart, "StrawBand", Vector3.new(0.24, 1.56, 1.56) * scale, headCenter * CFrame.new(0, 0.72 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(218, 42, 52), nil, Enum.PartType.Cylinder)
		addWeldedPart(model, headPart, "StrawDome", Vector3.new(0.52, 1.48, 1.48) * scale, headCenter * CFrame.new(0, 0.98 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 212, 82), nil, Enum.PartType.Cylinder)
	elseif hg == "LawHat" then
		addWeldedPart(model, headPart, "LawHatDome", Vector3.new(1.64, 0.95, 1.64) * scale, headCenter * CFrame.new(0, 0.72 * scale, 0), Color3.fromRGB(242, 244, 250))
		addWeldedPart(model, headPart, "LawHatRim", Vector3.new(1.74, 0.32, 1.74) * scale, headCenter * CFrame.new(0, 0.42 * scale, 0), Color3.fromRGB(32, 34, 42))
	elseif hg == "ChopperHat" then
		addWeldedPart(model, headPart, "ChopperHatBody", Vector3.new(1.62, 1.1, 1.62) * scale, headCenter * CFrame.new(0, 0.8 * scale, 0), Color3.fromRGB(238, 124, 166))
		addWeldedPart(model, headPart, "ChopperBrim", Vector3.new(1.9, 0.24, 1.9) * scale, headCenter * CFrame.new(0, 0.48 * scale, 0), Color3.fromRGB(110, 198, 255))
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "Antler_" .. tostring(side), Vector3.new(0.75, 0.22, 0.22) * scale, headCenter * CFrame.new(side * 1.05 * scale, 0.48 * scale, 0) * CFrame.Angles(0, 0, math.rad(side * 25)), Color3.fromRGB(112, 74, 46))
		end
	elseif hg == "Turban" then
		addWeldedPart(model, headPart, "NamekTurban", Vector3.new(1.68, 0.72, 1.68) * scale, headCenter * CFrame.new(0, 0.65 * scale, 0), Color3.fromRGB(242, 244, 250))
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "Antenna_" .. tostring(side), Vector3.new(0.14, 0.55, 0.14) * scale, headCenter * CFrame.new(side * 0.32 * scale, 0.45 * scale, -0.78 * scale) * CFrame.Angles(math.rad(-28), 0, math.rad(side * -14)), Color3.fromRGB(92, 186, 98))
		end
	elseif hg == "Blindfold" then
		addWeldedPart(model, headPart, "GojoBlindfold", Vector3.new(1.48, 0.44, 1.48) * scale, headCenter * CFrame.new(0, 0.1 * scale, 0), Color3.fromRGB(20, 22, 28))
	elseif hg == "Glasses" then
		addWeldedPart(model, headPart, "ShadeL", Vector3.new(0.45, 0.24, 0.08) * scale, headCenter * CFrame.new(-0.32 * scale, 0.08 * scale, -0.73 * scale), Color3.fromRGB(48, 138, 122))
		addWeldedPart(model, headPart, "ShadeR", Vector3.new(0.45, 0.24, 0.08) * scale, headCenter * CFrame.new(0.32 * scale, 0.08 * scale, -0.73 * scale), Color3.fromRGB(48, 138, 122))
	elseif hg == "PandaEars" then
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "PandaEar_" .. tostring(side), Vector3.new(0.46, 0.46, 0.28) * scale, headCenter * CFrame.new(side * 0.62 * scale, 0.75 * scale, 0), Color3.fromRGB(32, 34, 42))
		end
	elseif hg == "Horns" then
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "Horn_" .. tostring(side), Vector3.new(0.28, 1.1, 0.28) * scale, headCenter * CFrame.new(side * 0.68 * scale, 0.85 * scale, -0.1 * scale) * CFrame.Angles(math.rad(15), 0, math.rad(side * -28)), Color3.fromRGB(238, 228, 198))
		end
	elseif hg == "PirateHat" then
		addWeldedPart(model, headPart, "BicorneBase", Vector3.new(2.2, 0.85, 1.45) * scale, headCenter * CFrame.new(0, 0.75 * scale, 0), Color3.fromRGB(26, 28, 36))
		addWeldedPart(model, headPart, "BicorneGold", Vector3.new(2.26, 0.16, 0.2) * scale, headCenter * CFrame.new(0, 0.95 * scale, -0.68 * scale), Color3.fromRGB(255, 206, 72))
	elseif hg == "Bandana" then
		addWeldedPart(model, headPart, "ZoroBandana", Vector3.new(1.48, 0.45, 1.48) * scale, headCenter * CFrame.new(0, 0.46 * scale, 0), Color3.fromRGB(28, 32, 38))
	end
end

local function addBackAndWeapon(
	model: Model,
	torsoPart: BasePart,
	rightArmPart: BasePart,
	rightLegPart: BasePart,
	torsoCF: CFrame,
	rightArmCF: CFrame,
	rightLegCF: CFrame,
	scale: number,
	style: UnitVisualStyle
)
	local back = style.BackAccessory
	local backColor = style.BackColor or Color3.fromRGB(240, 240, 248)
	if back == "BackSword" then
		addWeldedPart(model, torsoPart, "BackSheath", Vector3.new(0.22, 3.2, 0.26) * scale, torsoCF * CFrame.new(0, 0.2 * scale, 0.66 * scale) * CFrame.Angles(0, 0, math.rad(-35)), backColor)
		addWeldedPart(model, torsoPart, "BackHilt", Vector3.new(0.65, 0.22, 0.28) * scale, torsoCF * CFrame.new(0.75 * scale, 1.25 * scale, 0.66 * scale) * CFrame.Angles(0, 0, math.rad(-35)), Color3.fromRGB(255, 206, 72))
	elseif back == "Cape" then
		addWeldedPart(model, torsoPart, "CapeBody", Vector3.new(2.2, 2.8, 0.2) * scale, torsoCF * CFrame.new(0, -0.2 * scale, 0.66 * scale) * CFrame.Angles(math.rad(8), 0, 0), backColor)
		addWeldedPart(model, torsoPart, "CapeShoulder", Vector3.new(2.7, 0.45, 1.15) * scale, torsoCF * CFrame.new(0, 0.95 * scale, 0.1 * scale), backColor)
	elseif back == "WhiteScarf" then
		addWeldedPart(model, torsoPart, "HagoromoScarf", Vector3.new(2.8, 0.55, 1.65) * scale, torsoCF * CFrame.new(0, 0.85 * scale, 0.35 * scale), backColor, Enum.Material.Neon)
	elseif back == "ShadowSpikes" or back == "RikaCrown" then
		for i = -1, 1 do
			addWeldedPart(model, torsoPart, "AuraSpike_" .. tostring(i + 2), Vector3.new(0.32, 2.2, 0.32) * scale, torsoCF * CFrame.new(i * 0.75 * scale, 0.7 * scale, 0.75 * scale) * CFrame.Angles(math.rad(-14), 0, math.rad(i * -22)), backColor, Enum.Material.Neon)
		end
	end

	local wep = style.Weapon
	if not wep then
		return
	end
	local wepColor = style.WeaponColor or Color3.fromRGB(220, 228, 240)
	local wepMat = if style.WeaponNeon then Enum.Material.Neon else Enum.Material.Metal

	if wep == "SpiritSword" or wep == "Katana" or wep == "Nodachi" or wep == "Saber" or wep == "TripleKatana" then
		local len = if wep == "Nodachi" then 4.2 elseif wep == "SpiritSword" then 3.6 else 3.0
		addWeldedPart(model, rightArmPart, "WeaponBlade", Vector3.new(0.16, 0.24, len) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -(len * 0.5 + 0.2) * scale), wepColor, wepMat)
		addWeldedPart(model, rightArmPart, "WeaponGuard", Vector3.new(0.45, 0.45, 0.14) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -0.35 * scale), Color3.fromRGB(255, 204, 62))
		if wep == "TripleKatana" then
			addWeldedPart(model, torsoPart, "HipKatana1", Vector3.new(0.16, 0.18, 2.8) * scale, torsoCF * CFrame.new(-1.05 * scale, -0.6 * scale, 0.1 * scale) * CFrame.Angles(math.rad(-16), 0, 0), wepColor, wepMat)
			addWeldedPart(model, torsoPart, "HipKatana2", Vector3.new(0.16, 0.18, 2.8) * scale, torsoCF * CFrame.new(-1.05 * scale, -0.85 * scale, 0.1 * scale) * CFrame.Angles(math.rad(-22), 0, 0), wepColor, wepMat)
		end
	elseif wep == "Club" then
		addWeldedPart(model, rightArmPart, "KanaboShaft", Vector3.new(0.55, 0.55, 4.4) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -2.0 * scale), wepColor, wepMat)
	elseif wep == "Staff" then
		addWeldedPart(model, rightArmPart, "ClimaStaff", Vector3.new(0.18, 3.8, 0.18) * scale, rightArmCF * CFrame.new(0, -0.4 * scale, -0.55 * scale), wepColor, wepMat)
	elseif wep == "Hammer" then
		addWeldedPart(model, rightArmPart, "HammerHandle", Vector3.new(0.16, 0.16, 1.8) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -0.8 * scale), wepColor)
		addWeldedPart(model, rightArmPart, "HammerHead", Vector3.new(0.62, 0.62, 0.95) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -1.65 * scale), Color3.fromRGB(186, 118, 68))
	elseif wep == "Cleaver" then
		addWeldedPart(model, rightArmPart, "CleaverBlade", Vector3.new(0.14, 0.58, 2.3) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -1.2 * scale), wepColor)
	elseif wep == "Spear" then
		addWeldedPart(model, rightArmPart, "InvertedSpear", Vector3.new(0.22, 0.45, 2.8) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -1.3 * scale), wepColor, wepMat)
	elseif wep == "Slingshot" then
		addWeldedPart(model, rightArmPart, "KabutoStaff", Vector3.new(0.18, 3.2, 0.18) * scale, rightArmCF * CFrame.new(0, -0.3 * scale, -0.55 * scale), wepColor)
		addWeldedPart(model, rightArmPart, "KabutoFork", Vector3.new(0.85, 0.75, 0.2) * scale, rightArmCF * CFrame.new(0, 1.35 * scale, -0.55 * scale), wepColor)
	elseif wep == "Orb" then
		addWeldedPart(model, rightArmPart, "EnergyOrb", Vector3.new(0.85, 0.85, 0.85) * scale, rightArmCF * CFrame.new(0, -1.25 * scale, -0.35 * scale), wepColor, Enum.Material.Neon, Enum.PartType.Ball)
	elseif wep == "IfritFlame" then
		addWeldedPart(model, rightLegPart, "IfritGlow", Vector3.new(1.15, 1.4, 1.15) * scale, rightLegCF * CFrame.new(0, -0.3 * scale, 0), wepColor, Enum.Material.Neon)
	end
end

local function buildBlockyUnitRig(unitDef: Types.UnitDefinition, parent: Instance): Model
	local style: UnitVisualStyle = UNIT_STYLES[unitDef.Id] or {
		HairColor = unitDef.AccentColor,
		HairStyle = "SpikyGoku",
		HairNeon = unitDef.IsEvolvedForm or unitDef.Rarity == "Craft",
		EyeStyle = "Fierce",
	}

	local scale = style.Scale or (if unitDef.Rarity == "Secret" or unitDef.Rarity == "Craft" then 1.15 else 1.0)

	local model = Instance.new("Model")
	model.Name = unitDef.Id
	model:SetAttribute("UnitId", unitDef.Id)
	model:SetAttribute("Rarity", unitDef.Rarity)
	model:SetAttribute("WorldId", unitDef.WorldId)
	model:SetAttribute("IsEvolvedForm", unitDef.IsEvolvedForm)

	local rootCF = CFrame.new(0, 3 * scale, 0)
	local root = createPart({
		Name = "HumanoidRootPart",
		Size = Vector3.new(2, 2, 1) * scale,
		CFrame = rootCF,
		Color = unitDef.PrimaryColor,
		Transparency = 1,
		Anchored = true,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	local torsoCF = CFrame.new(0, 3 * scale, 0)
	local torso = addWeldedPart(model, root, "Torso", Vector3.new(2, 2, 1) * scale, torsoCF, style.TorsoColor or unitDef.PrimaryColor)

	-- Belt / Sash detail inside OutfitDetails folder welded to Torso
	local outfitFolder = Instance.new("Folder")
	outfitFolder.Name = "OutfitDetails"
	outfitFolder.Parent = model
	addWeldedPart(outfitFolder, torso, "WaistSash", Vector3.new(2.08, 0.36, 1.08) * scale, CFrame.new(0, 2.22 * scale, 0), style.BeltColor or unitDef.AccentColor)

	local headCF = CFrame.new(0, 4.7 * scale, 0)
	local head = addWeldedPart(model, root, "Head", Vector3.new(1.4, 1.4, 1.4) * scale, headCF, style.SkinColor or COLOR_SKIN)

	local rightArmCF = CFrame.new(1.45 * scale, 3 * scale, 0)
	local rightLegCF = CFrame.new(0.5 * scale, 1.05 * scale, 0)

	local _leftArm = addWeldedPart(model, root, "LeftArm", Vector3.new(0.85, 1.9, 0.85) * scale, CFrame.new(-1.45 * scale, 3 * scale, 0), style.ArmColor or unitDef.AccentColor)
	local rightArm = addWeldedPart(model, root, "RightArm", Vector3.new(0.85, 1.9, 0.85) * scale, rightArmCF, style.ArmColor or unitDef.AccentColor)
	local _leftLeg = addWeldedPart(model, root, "LeftLeg", Vector3.new(0.9, 1.9, 0.9) * scale, CFrame.new(-0.5 * scale, 1.05 * scale, 0), style.LegColor or Color3.fromRGB(36, 40, 52))
	local rightLeg = addWeldedPart(model, root, "RightLeg", Vector3.new(0.9, 1.9, 0.9) * scale, rightLegCF, style.LegColor or Color3.fromRGB(36, 40, 52))

	addFaceDetails(model, head, headCF, scale, style.EyeStyle or "Fierce")
	addHairAndHeadgear(model, head, headCF, scale, style)
	addBackAndWeapon(model, torso, rightArm, rightLeg, torsoCF, rightArmCF, rightLegCF, scale, style)

	local headAttach = Instance.new("Attachment")
	headAttach.Name = "AuraAttachment"
	headAttach.Position = Vector3.new(0, 1.2 * scale, 0)
	headAttach.Parent = head

	model.PrimaryPart = root
	model.Parent = parent
	return model
end

local function buildAssetsIfMissing()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		local folder = Instance.new("Folder")
		folder.Name = "Assets"
		folder.Parent = ReplicatedStorage
		assets = folder
	end
	local realAssets = assets :: Instance

	local unitModels = realAssets:FindFirstChild("UnitModels")
	if not unitModels then
		local folder = Instance.new("Folder")
		folder.Name = "UnitModels"
		folder.Parent = realAssets
		unitModels = folder
	end
	local realUnitModels = unitModels :: Instance

	for unitId, unitDef in pairs(GameConfig.Units) do
		if not realUnitModels:FindFirstChild(unitId) then
			buildBlockyUnitRig(unitDef, realUnitModels)
		end
	end
end

-- ============================================================================
-- LIFECYCLE EXPORTS
-- ============================================================================
function MockWorldBuilder.BuildIfMissing()
	if isBuilt then
		return
	end
	isBuilt = true

	setupSimulatorLighting()

	buildLobbyIfMissing()
	buildAnimeWorldIfMissing("DragonBall")
	buildAnimeWorldIfMissing("OnePiece")
	buildAnimeWorldIfMissing("JujutsuKaisen")
	buildMiningZoneIfMissing()
	buildDungeonArenasIfMissing()
	buildAssetsIfMissing()
end

function MockWorldBuilder.Init(_services: any)
	MockWorldBuilder.BuildIfMissing()
end

function MockWorldBuilder.Start()
	MockWorldBuilder.BuildIfMissing()
end

return MockWorldBuilder
