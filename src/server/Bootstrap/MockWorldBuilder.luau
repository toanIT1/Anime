--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DragonBallWorldBuilder = require(script.Parent.DragonBallWorldBuilder)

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
	gui.Size = UDim2.fromOffset(172, 50)
	gui.StudsOffsetWorldSpace = worldOffset
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDist or 70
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
-- LIGHTING & SKY SETUP (ULTRA-CLEAR 1,500+ STUD VISIBILITY TO COMBAT WORLD ECLIPSE RIFT)
-- ============================================================================
local function setupSimulatorLighting()
	Lighting.ClockTime = 14.8
	Lighting.Brightness = 1.72
	Lighting.Ambient = Color3.fromRGB(104, 114, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(124, 136, 152)
	Lighting.ColorShift_Top = Color3.fromRGB(248, 250, 255)
	Lighting.EnvironmentDiffuseScale = 0.50
	Lighting.EnvironmentSpecularScale = 0.35
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.24

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		local newSky = Instance.new("Sky")
		newSky.Name = "SimulatorSky"
		newSky.CelestialBodiesShown = true
		newSky.SunAngularSize = 15
		newSky.StarCount = 0
		newSky.Parent = Lighting
	end

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		local newAtm = Instance.new("Atmosphere")
		newAtm.Name = "SimulatorAtmosphere"
		newAtm.Parent = Lighting
		atmosphere = newAtm
	end
	local realAtm = atmosphere :: Atmosphere
	realAtm.Density = 0.09
	realAtm.Offset = 0.12
	realAtm.Color = Color3.fromRGB(204, 224, 246)
	realAtm.Decay = Color3.fromRGB(164, 194, 228)
	realAtm.Haze = 0.08
	realAtm.Glare = 0.04

	local cc = Lighting:FindFirstChild("SimulatorColorCorrection") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not cc or not cc:IsA("ColorCorrectionEffect") then
		local newCC = Instance.new("ColorCorrectionEffect")
		newCC.Name = "SimulatorColorCorrection"
		newCC.Parent = Lighting
		cc = newCC
	end

	local realCC = cc :: ColorCorrectionEffect
	realCC.Enabled = true
	realCC.Saturation = 0.10
	realCC.Contrast = 0.07
	realCC.Brightness = -0.01
	realCC.TintColor = Color3.fromRGB(252, 250, 246)

	local bloom = Lighting:FindFirstChild("SimulatorBloom") or Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom or not bloom:IsA("BloomEffect") then
		local newBloom = Instance.new("BloomEffect")
		newBloom.Name = "SimulatorBloom"
		newBloom.Parent = Lighting
		bloom = newBloom
	end

	local realBloom = bloom :: BloomEffect
	realBloom.Enabled = true
	realBloom.Intensity = 0.20
	realBloom.Size = 18
	realBloom.Threshold = 0.92

	local dof = Lighting:FindFirstChild("SimulatorDOF") or Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if not dof or not dof:IsA("DepthOfFieldEffect") then
		local newDOF = Instance.new("DepthOfFieldEffect")
		newDOF.Name = "SimulatorDOF"
		newDOF.Parent = Lighting
		dof = newDOF
	end

	local realDOF = dof :: DepthOfFieldEffect
	realDOF.Enabled = false
	realDOF.FarIntensity = 0
	realDOF.FocusDistance = 200
	realDOF.InFocusRadius = 200
	realDOF.NearIntensity = 0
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

	attachFloatingLabel(beamAnchor, spec.Title, spec.Subtitle, spec.RingColor, Vector3.new(0, 3.2, 0), 70)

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
-- MODERN ANIME CITY HUB PALETTE (SHIBUYA / ANIME VANGUARDS / ZZZ INSPIRED)
-- ============================================================================
local COLOR_CITY_PAVEMENT_MAIN = Color3.fromRGB(118, 124, 134)
local COLOR_CITY_PAVEMENT_DARK = Color3.fromRGB(86, 92, 102)
local COLOR_CITY_GRANITE_LIGHT = Color3.fromRGB(152, 158, 168)
local COLOR_CITY_GRANITE_MID = Color3.fromRGB(112, 118, 128)
local COLOR_CITY_CURB_CONCRETE = Color3.fromRGB(168, 174, 184)
local COLOR_CITY_JOINT_LINE = Color3.fromRGB(58, 64, 74)
local COLOR_CITY_METAL_DARK = Color3.fromRGB(38, 42, 50)
local COLOR_CITY_METAL_SILVER = Color3.fromRGB(176, 184, 196)
local COLOR_CITY_WOOD_LOUVER = Color3.fromRGB(146, 98, 62)
local COLOR_CITY_WOOD_FLOOR = Color3.fromRGB(132, 88, 56)
local COLOR_CITY_CONCRETE_WARM = Color3.fromRGB(216, 214, 208)
local COLOR_CITY_CONCRETE_COOL = Color3.fromRGB(192, 198, 208)
local COLOR_CITY_CONCRETE_SLATE = Color3.fromRGB(92, 98, 110)
local COLOR_CITY_GLASS_TINT = Color3.fromRGB(148, 196, 224)
local COLOR_CITY_GRASS_BASE = Color3.fromRGB(64, 122, 58)
local COLOR_CITY_GRASS_MOUND = Color3.fromRGB(74, 134, 64)
local COLOR_CITY_GRASS_ROOT = Color3.fromRGB(46, 94, 46)
local COLOR_CITY_GRASS_MID = Color3.fromRGB(68, 128, 58)
local COLOR_CITY_GRASS_TIP = Color3.fromRGB(92, 154, 74)

-- ============================================================================
-- LEADERBOARD STANDS (MODERN DIGITAL HOLO-BOARDS - STRICT SCHEMA: SurfaceGui -> List -> Row1..Row10)
-- ============================================================================
local function createLeaderboardStand(
	parent: Instance,
	boardName: string,
	titleText: string,
	position: Vector3,
	lookTarget: Vector3,
	accentColor: Color3
)
	if parent:FindFirstChild(boardName) then
		return
	end

	local model = Instance.new("Model")
	model.Name = boardName

	local flatLook = Vector3.new(lookTarget.X, position.Y, lookTarget.Z)
	if (flatLook - position).Magnitude < 0.1 then
		flatLook = position + Vector3.new(0, 0, 1)
	end
	-- CFrame.lookAt points local -Z (Enum.NormalId.Front) directly toward flatLook (center plaza)
	local boardCF = CFrame.lookAt(position, flatLook)
	local groundOffset = position.Y - 2.0

	local framePart = createPart({
		Name = "BoardScreen",
		Size = Vector3.new(12.8, 9.8, 0.65),
		CFrame = boardCF,
		Color = Color3.fromRGB(18, 22, 32),
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	framePart:SetAttribute("LeaderboardType", boardName)

	-- Matte-black steel chassis & LED accent bezel placed strictly behind Front face (-Z)
	createPart({
		Name = "HoloChassisBack",
		Size = Vector3.new(14.0, 10.8, 0.55),
		CFrame = boardCF * CFrame.new(0, 0, 0.40),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "FrameBorder",
		Size = Vector3.new(13.3, 10.3, 0.42),
		CFrame = boardCF * CFrame.new(0, 0, 0.16),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Granite Pedestal & Twin Brushed-Steel Gantry Pylons
	createPart({
		Name = "GranitePedestal",
		Size = Vector3.new(15.2, 1.2, 3.2),
		CFrame = boardCF * CFrame.new(0, -groundOffset + 0.6, 0.2),
		Color = COLOR_CITY_GRANITE_MID,
		Material = Enum.Material.Granite,
		CastShadow = true,
		Parent = model,
	})

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = if side < 0 then "StandLeft" else "StandRight",
			Size = Vector3.new(1.1, groundOffset + 5.8, 1.4),
			CFrame = boardCF * CFrame.new(side * 6.9, (-groundOffset + 5.8) * 0.5, 0.28),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "PylonAccent_" .. tostring(side),
			Size = Vector3.new(0.25, groundOffset + 5.2, 1.5),
			CFrame = boardCF * CFrame.new(side * 6.9, (-groundOffset + 5.2) * 0.5, 0.28),
			Color = accentColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Modern Angled Steel Sun-Visor Hood over LED Screen
	createPart({
		Name = "VisorHood",
		Size = Vector3.new(14.8, 0.55, 2.6),
		CFrame = boardCF * CFrame.new(0, 5.65, -0.35) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "LeaderboardGui"
	surfaceGui.Face = Enum.NormalId.Front
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = 32
	surfaceGui.LightInfluence = 0
	surfaceGui.Parent = framePart

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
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
		row.BackgroundColor3 = if i <= 3 then Color3.fromRGB(32, 40, 58) else Color3.fromRGB(24, 28, 42)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if i == 1 then Color3.fromRGB(250, 214, 78) else Color3.fromRGB(234, 240, 250)
		row.Text = string.format(" #%d  ---", i)
		row.Parent = listFrame
	end

	model.PrimaryPart = framePart
	model.Parent = parent
end

-- ============================================================================
-- 3D WEDGE GRASS CLUSTERS, LAYERED POLYHEDRAL TREES & URBAN STREETSCAPE HELPERS
-- ============================================================================
local function buildDetailedGrassCluster(
	parent: Instance,
	name: string,
	position: Vector3,
	scale: number,
	seed: number
)
	local bladeCount = 6 + (seed % 4) -- 6 to 9 sharp WedgePart blades per cluster
	local clusterCF = CFrame.new(position)
	local shades = { COLOR_CITY_GRASS_ROOT, COLOR_CITY_GRASS_MID, COLOR_CITY_GRASS_TIP }

	for b = 1, bladeCount do
		local yaw = math.rad((b - 1) * (360 / bladeCount) + (seed * 19) % 28)
		local tilt = math.rad(14 + ((b * 7 + seed) % 18))
		local bladeH = (1.1 + ((b * 3 + seed) % 7) * 0.1) * scale
		local bladeW = (0.30 + (b % 2) * 0.06) * scale
		local radOff = (0.14 + (b % 3) * 0.12) * scale
		local shade = shades[((b + seed) % 3) + 1]

		local bladeCF = clusterCF
			* CFrame.Angles(0, yaw, 0)
			* CFrame.new(0, bladeH * 0.46, -radOff)
			* CFrame.Angles(-tilt, 0, 0)

		createWedge({
			Name = string.format("%s_Blade_%d", name, b),
			Size = Vector3.new(0.12 * scale, bladeH, bladeW),
			CFrame = bladeCF,
			Color = shade,
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = parent,
		})
	end
end

local function buildCanyonPineTree(
	parent: Instance,
	name: string,
	position: Vector3,
	scale: number,
	yawDeg: number
)
	local model = Instance.new("Model")
	model.Name = name
	local baseCF = CFrame.new(position.X, position.Y, position.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Exposed Root Buttresses & Tall Tapering Pine Trunk (Material = Wood, CastShadow = true, ZERO Ball shapes!)
	local trunkLower = createPart({
		Name = "PineTrunkLower",
		Size = Vector3.new(1.85 * scale, 7.5 * scale, 1.85 * scale),
		CFrame = baseCF * CFrame.new(0, 3.6 * scale, 0),
		Color = Color3.fromRGB(86, 58, 38),
		Material = Enum.Material.Wood,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "PineTrunkUpper",
		Size = Vector3.new(1.25 * scale, 9.5 * scale, 1.25 * scale),
		CFrame = baseCF * CFrame.new(0, 11.2 * scale, 0),
		Color = Color3.fromRGB(96, 66, 44),
		Material = Enum.Material.Wood,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	for r = 1, 4 do
		local rAng = math.rad((r - 1) * 90 + 25)
		createWedge({
			Name = "PineRoot_" .. tostring(r),
			Size = Vector3.new(0.65 * scale, 1.6 * scale, 2.1 * scale),
			CFrame = baseCF * CFrame.Angles(0, rAng, 0) * CFrame.new(0, 0.8 * scale, -1.2 * scale),
			Color = Color3.fromRGB(78, 52, 34),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = model,
		})
	end

	-- 5 Layered Conifer Needle Tiers (Angled LeafyGrass blocks + 4 directional WedgePart tips per tier)
	local pineColors = {
		Color3.fromRGB(32, 68, 38),
		Color3.fromRGB(40, 82, 44),
		Color3.fromRGB(48, 96, 50),
		Color3.fromRGB(58, 112, 56),
		Color3.fromRGB(72, 128, 64),
	}
	for tier = 1, 5 do
		local ty = (5.4 + (tier - 1) * 3.1) * scale
		local span = (8.8 - (tier - 1) * 1.45) * scale
		local th = (2.2 - (tier - 1) * 0.18) * scale
		local tCol = pineColors[tier]
		local tierCF = baseCF * CFrame.new(0, ty, 0) * CFrame.Angles(0, math.rad(tier * 27), 0)

		createPart({
			Name = "PineTierCore_" .. tostring(tier),
			Size = Vector3.new(span * 0.78, th, span * 0.78),
			CFrame = tierCF,
			Color = tCol,
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CastShadow = true,
			Parent = model,
		})
		for w = 1, 4 do
			local wAng = math.rad((w - 1) * 90)
			createWedge({
				Name = string.format("PineBoughWedge_%d_%d", tier, w),
				Size = Vector3.new(span * 0.56, th * 0.95, span * 0.36),
				CFrame = tierCF * CFrame.Angles(0, wAng, 0) * CFrame.new(0, 0, -span * 0.48),
				Color = tCol,
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				Parent = model,
			})
		end
	end

	-- Top Conifer Spire
	createWedge({
		Name = "PineCrownSpireA",
		Size = Vector3.new(2.2 * scale, 3.2 * scale, 2.2 * scale),
		CFrame = baseCF * CFrame.new(0, 19.8 * scale, 0),
		Color = pineColors[5],
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		Parent = model,
	})

	model.PrimaryPart = trunkLower
	model.Parent = parent
end

local function buildDetailedLayeredTree(
	parent: Instance,
	name: string,
	position: Vector3,
	scale: number,
	yawDeg: number,
	isAutumnGold: boolean?
)
	local model = Instance.new("Model")
	model.Name = name
	local baseCF = CFrame.new(position.X, position.Y, position.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Natural Forest Mossy Root Mound & 5 Exposed Root Buttresses
	local soilMound = createPart({
		Name = "ForestMossMound",
		Size = Vector3.new(5.8 * scale, 0.95 * scale, 5.8 * scale),
		CFrame = baseCF * CFrame.new(0, 0.38 * scale, 0),
		Color = COLOR_CITY_GRASS_ROOT,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		Parent = model,
	})
	for r = 1, 5 do
		local rAng = math.rad((r - 1) * 72 + 15)
		createWedge({
			Name = "RootButtress_" .. tostring(r),
			Size = Vector3.new(0.72 * scale, 1.55 * scale, 2.2 * scale),
			CFrame = baseCF * CFrame.Angles(0, rAng, 0) * CFrame.new(0, 0.85 * scale, -1.45 * scale),
			Color = Color3.fromRGB(92, 62, 42),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = model,
		})
	end

	-- 3 Tapering Slightly-Curved Ancient Trunk Segments (Material = Wood, CastShadow = true)
	local seg1CF = baseCF * CFrame.new(0, 2.5 * scale, 0) * CFrame.Angles(math.rad(4), 0, math.rad(-3))
	local seg2CF = seg1CF * CFrame.new(0, 3.4 * scale, 0) * CFrame.Angles(math.rad(5), math.rad(12), math.rad(4))
	local seg3CF = seg2CF * CFrame.new(0, 3.0 * scale, 0) * CFrame.Angles(math.rad(-6), math.rad(-10), math.rad(-3))

	local trunk1 = createPart({
		Name = "TrunkLower",
		Size = Vector3.new(2.2 * scale, 4.4 * scale, 2.2 * scale),
		CFrame = seg1CF,
		Color = Color3.fromRGB(94, 64, 44),
		Material = Enum.Material.Wood,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "TrunkMid",
		Size = Vector3.new(1.72 * scale, 3.9 * scale, 1.72 * scale),
		CFrame = seg2CF,
		Color = Color3.fromRGB(102, 70, 48),
		Material = Enum.Material.Wood,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "TrunkUpper",
		Size = Vector3.new(1.28 * scale, 3.2 * scale, 1.28 * scale),
		CFrame = seg3CF,
		Color = Color3.fromRGB(108, 76, 52),
		Material = Enum.Material.Wood,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})

	-- 6 Main Angled Boughs + Sub-Branches
	local boughSpecs = {
		{ Off = Vector3.new(2.4, 7.8, 1.2), Rot = Vector3.new(18, 12, -42), Len = 5.4 },
		{ Off = Vector3.new(-2.5, 8.0, -1.1), Rot = Vector3.new(-16, -18, 44), Len = 5.6 },
		{ Off = Vector3.new(1.0, 8.2, -2.5), Rot = Vector3.new(-40, 15, -14), Len = 5.2 },
		{ Off = Vector3.new(-1.1, 8.1, 2.4), Rot = Vector3.new(38, -14, 16), Len = 5.2 },
		{ Off = Vector3.new(2.0, 9.8, -1.8), Rot = Vector3.new(-28, 22, -32), Len = 4.4 },
		{ Off = Vector3.new(-2.1, 9.9, 1.7), Rot = Vector3.new(26, -24, 30), Len = 4.4 },
	}
	for i, b in ipairs(boughSpecs) do
		local bCF = baseCF
			* CFrame.new(b.Off * scale)
			* CFrame.Angles(math.rad(b.Rot.X), math.rad(b.Rot.Y), math.rad(b.Rot.Z))
		createPart({
			Name = "MainBough_" .. tostring(i),
			Size = Vector3.new(0.75 * scale, b.Len * scale, 0.75 * scale),
			CFrame = bCF,
			Color = Color3.fromRGB(94, 64, 44),
			Material = Enum.Material.Wood,
			CanCollide = false,
			CastShadow = true,
			Parent = model,
		})
	end

	-- 4-Tier, 4-Shade Polyhedral LeafyGrass Canopy (22 angled blocky & wedge segments, ZERO Ball shapes!)
	local tier1Col = if isAutumnGold then Color3.fromRGB(98, 86, 38) else Color3.fromRGB(34, 72, 38)
	local tier2Col = if isAutumnGold then Color3.fromRGB(128, 114, 46) else Color3.fromRGB(46, 98, 48)
	local tier3Col = if isAutumnGold then Color3.fromRGB(158, 138, 54) else Color3.fromRGB(64, 126, 58)
	local tier4Col = if isAutumnGold then Color3.fromRGB(186, 164, 68) else Color3.fromRGB(88, 152, 72)

	local canopyBlocks = {
		{ Off = Vector3.new(0, 9.2, 0), Sz = Vector3.new(7.4, 2.2, 7.2), Rot = Vector3.new(6, 15, -5), Col = tier1Col, Wedge = false },
		{ Off = Vector3.new(3.8, 8.8, 1.6), Sz = Vector3.new(5.4, 2.0, 5.2), Rot = Vector3.new(-8, 32, 10), Col = tier1Col, Wedge = false },
		{ Off = Vector3.new(-3.9, 8.9, -1.5), Sz = Vector3.new(5.6, 2.0, 5.2), Rot = Vector3.new(9, -28, -11), Col = tier1Col, Wedge = false },
		{ Off = Vector3.new(1.4, 9.0, -3.8), Sz = Vector3.new(5.2, 1.9, 5.0), Rot = Vector3.new(11, 48, 6), Col = tier1Col, Wedge = false },
		{ Off = Vector3.new(-1.5, 8.9, 3.7), Sz = Vector3.new(5.2, 1.9, 5.0), Rot = Vector3.new(-10, -42, -7), Col = tier1Col, Wedge = false },
		{ Off = Vector3.new(0, 10.6, 0), Sz = Vector3.new(9.2, 2.5, 8.8), Rot = Vector3.new(-5, 38, 7), Col = tier2Col, Wedge = false },
		{ Off = Vector3.new(4.6, 10.2, 2.2), Sz = Vector3.new(6.2, 2.3, 5.8), Rot = Vector3.new(12, 18, -14), Col = tier2Col, Wedge = false },
		{ Off = Vector3.new(-4.7, 10.3, -2.0), Sz = Vector3.new(6.2, 2.3, 5.8), Rot = Vector3.new(-11, -24, 15), Col = tier2Col, Wedge = false },
		{ Off = Vector3.new(2.0, 10.4, -4.5), Sz = Vector3.new(5.8, 2.2, 5.6), Rot = Vector3.new(-14, 62, 8), Col = tier2Col, Wedge = false },
		{ Off = Vector3.new(-2.1, 10.3, 4.4), Sz = Vector3.new(5.8, 2.2, 5.6), Rot = Vector3.new(13, -55, -9), Col = tier2Col, Wedge = false },
		{ Off = Vector3.new(5.4, 9.8, -1.8), Sz = Vector3.new(4.6, 2.1, 4.8), Rot = Vector3.new(8, -32, -18), Col = tier2Col, Wedge = true },
		{ Off = Vector3.new(-5.3, 9.9, 1.9), Sz = Vector3.new(4.6, 2.1, 4.8), Rot = Vector3.new(-8, 148, 18), Col = tier2Col, Wedge = true },
		{ Off = Vector3.new(0.4, 12.2, -0.3), Sz = Vector3.new(7.6, 2.4, 7.4), Rot = Vector3.new(8, -22, 6), Col = tier3Col, Wedge = false },
		{ Off = Vector3.new(3.2, 11.8, 2.0), Sz = Vector3.new(5.4, 2.2, 5.2), Rot = Vector3.new(-10, 44, -12), Col = tier3Col, Wedge = false },
		{ Off = Vector3.new(-3.3, 11.9, -1.8), Sz = Vector3.new(5.4, 2.2, 5.2), Rot = Vector3.new(11, -36, 12), Col = tier3Col, Wedge = false },
		{ Off = Vector3.new(-1.8, 12.0, 2.8), Sz = Vector3.new(4.8, 2.1, 4.8), Rot = Vector3.new(9, 28, -10), Col = tier3Col, Wedge = true },
		{ Off = Vector3.new(1.9, 12.0, -2.9), Sz = Vector3.new(4.8, 2.1, 4.8), Rot = Vector3.new(-9, -152, 10), Col = tier3Col, Wedge = true },
		{ Off = Vector3.new(0, 13.0, 0), Sz = Vector3.new(6.2, 2.1, 6.0), Rot = Vector3.new(-6, 52, -5), Col = tier3Col, Wedge = false },
		{ Off = Vector3.new(0.2, 14.1, 0.2), Sz = Vector3.new(4.8, 1.8, 4.6), Rot = Vector3.new(10, 16, -8), Col = tier4Col, Wedge = false },
		{ Off = Vector3.new(2.1, 13.5, 1.1), Sz = Vector3.new(3.8, 1.6, 3.8), Rot = Vector3.new(-12, 64, 10), Col = tier4Col, Wedge = true },
		{ Off = Vector3.new(-2.0, 13.6, -1.2), Sz = Vector3.new(3.8, 1.6, 3.8), Rot = Vector3.new(12, -116, -10), Col = tier4Col, Wedge = true },
		{ Off = Vector3.new(-0.4, 14.7, -0.2), Sz = Vector3.new(3.2, 1.4, 3.2), Rot = Vector3.new(-8, -35, 9), Col = tier4Col, Wedge = false },
	}

	for idx, cb in ipairs(canopyBlocks) do
		local cCF = baseCF
			* CFrame.new(cb.Off * scale)
			* CFrame.Angles(math.rad(cb.Rot.X), math.rad(cb.Rot.Y), math.rad(cb.Rot.Z))
		if cb.Wedge then
			createWedge({
				Name = "CanopyFacet_" .. tostring(idx),
				Size = cb.Sz * scale,
				CFrame = cCF,
				Color = cb.Col,
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				Parent = model,
			})
		else
			createPart({
				Name = "CanopyFacet_" .. tostring(idx),
				Size = cb.Sz * scale,
				CFrame = cCF,
				Color = cb.Col,
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				CastShadow = true,
				Parent = model,
			})
		end
	end

	local _ = soilMound
	model.PrimaryPart = trunk1
	model.Parent = parent
end

local function buildFernAndMossyLog(parent: Instance, name: string, cf: CFrame, scale: number)
	local model = Instance.new("Model")
	model.Name = name

	-- Fallen Moss-Covered Canyon Log
	local logPart = createPart({
		Name = "FallenForestLog",
		Size = Vector3.new(1.6 * scale, 7.8 * scale, 1.6 * scale),
		CFrame = cf * CFrame.new(0, 0.72 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(84, 56, 38),
		Material = Enum.Material.Wood,
		CanCollide = false,
		CastShadow = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	createPart({
		Name = "LogMossBlanket",
		Size = Vector3.new(6.8 * scale, 0.45 * scale, 1.45 * scale),
		CFrame = cf * CFrame.new(0, 1.38 * scale, 0),
		Color = COLOR_CITY_GRASS_MID,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})

	-- 7-Frond 3D Forest Fern Bush beside the log (WedgePart fronds, ZERO Ball shapes!)
	local fernOrigin = cf * CFrame.new(1.8 * scale, 0.2, 1.2 * scale)
	for f = 1, 7 do
		local fAng = math.rad((f - 1) * (360 / 7))
		createWedge({
			Name = "FernFrond_" .. tostring(f),
			Size = Vector3.new(0.55 * scale, 1.25 * scale, 2.4 * scale),
			CFrame = fernOrigin * CFrame.Angles(0, fAng, 0) * CFrame.new(0, 0.65 * scale, -1.1 * scale) * CFrame.Angles(math.rad(-26), 0, 0),
			Color = if f % 2 == 0 then Color3.fromRGB(54, 118, 52) else Color3.fromRGB(76, 144, 66),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			Parent = model,
		})
	end

	model.PrimaryPart = logPart
	model.Parent = parent
end

local function buildCanyonRockOutcrop(parent: Instance, name: string, position: Vector3, scale: number, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(position) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local coreRock = createPart({
		Name = "CanyonSlateCore",
		Size = Vector3.new(9.5 * scale, 4.8 * scale, 7.6 * scale),
		CFrame = cf * CFrame.new(0, 2.2 * scale, 0) * CFrame.Angles(math.rad(6), 0, math.rad(-5)),
		Color = Color3.fromRGB(78, 84, 94),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createWedge({
		Name = "CanyonBasaltSpireA",
		Size = Vector3.new(6.8 * scale, 6.4 * scale, 6.2 * scale),
		CFrame = cf * CFrame.new(-2.2 * scale, 3.0 * scale, 0.8 * scale) * CFrame.Angles(0, math.rad(28), math.rad(-8)),
		Color = Color3.fromRGB(62, 68, 78),
		Material = Enum.Material.Basalt,
		CanCollide = false,
		Parent = model,
	})
	createWedge({
		Name = "CanyonBasaltSpireB",
		Size = Vector3.new(5.6 * scale, 5.2 * scale, 5.4 * scale),
		CFrame = cf * CFrame.new(2.8 * scale, 2.5 * scale, -1.0 * scale) * CFrame.Angles(0, math.rad(-142), math.rad(7)),
		Color = COLOR_CITY_CONCRETE_SLATE,
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = model,
	})
	createPart({
		Name = "OutcropMossCap",
		Size = Vector3.new(7.2 * scale, 0.65 * scale, 5.4 * scale),
		CFrame = cf * CFrame.new(0, 4.55 * scale, 0),
		Color = COLOR_CITY_GRASS_BASE,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		Parent = model,
	})

	model.PrimaryPart = coreRock
	model.Parent = parent
end

local function buildMilitaryStreetlight(
	parent: Instance,
	name: string,
	position: Vector3,
	roadDirTarget: Vector3,
	bannerColor: Color3
)
	local model = Instance.new("Model")
	model.Name = name
	local postPos = Vector3.new(position.X, 2.0, position.Z)
	local flatLook = Vector3.new(roadDirTarget.X, 2.0, roadDirTarget.Z)
	if (flatLook - postPos).Magnitude < 0.1 then
		flatLook = postPos + Vector3.new(0, 0, 1)
	end
	local cf = CFrame.lookAt(postPos, flatLook)

	local base = createPart({
		Name = "ArmoredPedestal",
		Size = Vector3.new(1.7, 1.8, 1.7),
		CFrame = cf * CFrame.new(0, 0.9, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "HazardBand",
		Size = Vector3.new(1.8, 0.35, 1.8),
		CFrame = cf * CFrame.new(0, 1.45, 0),
		Color = Color3.fromRGB(242, 184, 48),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = model,
	})
	createPart({
		Name = "SteelPole",
		Size = Vector3.new(12.2, 0.72, 0.72),
		CFrame = cf * CFrame.new(0, 7.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "ArmRoad",
		Size = Vector3.new(0.38, 0.38, 4.0),
		CFrame = cf * CFrame.new(0, 13.0, -1.7) * CFrame.Angles(math.rad(12), 0, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	local ledRoad = createPart({
		Name = "LampFloodLED",
		Size = Vector3.new(1.1, 0.24, 1.8),
		CFrame = cf * CFrame.new(0, 13.2, -3.2),
		Color = Color3.fromRGB(255, 236, 198),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	local streetLight = Instance.new("PointLight")
	streetLight.Color = Color3.fromRGB(255, 232, 196)
	streetLight.Brightness = 0.78
	streetLight.Range = 24
	streetLight.Shadows = false
	streetLight.Parent = ledRoad

	-- Defense Corps Tactical Pennant Banner
	createPart({
		Name = "DefensePennant",
		Size = Vector3.new(0.14, 3.8, 1.35),
		CFrame = cf * CFrame.new(0, 8.6, -0.9),
		Color = bannerColor,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})

	model.PrimaryPart = base
	model.Parent = parent
end

local function buildTacticalOutpostRoad(
	parent: Instance,
	name: string,
	p1: Vector3,
	p2: Vector3,
	roadWidth: number,
	accentGuideColor: Color3
)
	local flat1 = Vector3.new(p1.X, 2.0, p1.Z)
	local flat2 = Vector3.new(p2.X, 2.0, p2.Z)
	local delta = flat2 - flat1
	local len = delta.Magnitude
	if len < 1 then
		return
	end

	local mid = (flat1 + flat2) * 0.5
	local baseCF = CFrame.lookAt(mid, flat2)

	-- Heavy Military Concrete & Slate Modular Road Plates
	createPart({
		Name = name .. "_MilitarySlate",
		Size = Vector3.new(roadWidth, 0.12, len),
		CFrame = baseCF * CFrame.new(0, 0.04, 0),
		Color = COLOR_CITY_PAVEMENT_DARK,
		Material = Enum.Material.Slate,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	createPart({
		Name = name .. "_CenterConcrete",
		Size = Vector3.new(roadWidth * 0.56, 0.14, len),
		CFrame = baseCF * CFrame.new(0, 0.05, 0),
		Color = COLOR_CITY_PAVEMENT_MAIN,
		Material = Enum.Material.Concrete,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})

	-- Recessed Floor Guide Lights & Tactical Lane Markings
	for _, sx in ipairs({ -1, 1 }) do
		createPart({
			Name = string.format("%s_GuideLine_%d", name, sx),
			Size = Vector3.new(0.32, 0.15, len - 2.0),
			CFrame = baseCF * CFrame.new(sx * (roadWidth * 0.26), 0.06, 0),
			Color = accentGuideColor,
			Material = Enum.Material.Neon,
			Transparency = 0.32,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- Metal Expansion Joints every 9 studs
	local jointCount = math.max(2, math.floor(len / 9.0))
	for j = 1, jointCount do
		local zOff = -len * 0.5 + j * (len / (jointCount + 1))
		createPart({
			Name = string.format("%s_ExpansionJoint_%d", name, j),
			Size = Vector3.new(roadWidth - 0.8, 0.15, 0.24),
			CFrame = baseCF * CFrame.new(0, 0.055, zOff),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	-- Armored Steel-Edged Curbs & Drainage Trench Grates
	local curbDist = roadWidth * 0.5 + 2.2
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = string.format("%s_CurbWalk_%d", name, side),
			Size = Vector3.new(4.4, 0.36, len),
			CFrame = baseCF * CFrame.new(side * curbDist, 0.18, 0),
			Color = COLOR_CITY_CURB_CONCRETE,
			Material = Enum.Material.Concrete,
			CanCollide = false,
			CastShadow = true,
			Parent = parent,
		})
		createWedge({
			Name = string.format("%s_CurbBevel_%d", name, side),
			Size = Vector3.new(len, 0.36, 0.48),
			CFrame = baseCF
				* CFrame.new(side * (roadWidth * 0.5 - 0.24), 0.18, 0)
				* CFrame.Angles(0, math.rad(side * 90), 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = parent,
		})
		createPart({
			Name = string.format("%s_DrainTrench_%d", name, side),
			Size = Vector3.new(1.1, 0.14, len - 3.0),
			CFrame = baseCF * CFrame.new(side * (roadWidth * 0.5 - 1.05), 0.055, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function buildCanyonForestQuadrant(
	parent: Instance,
	name: string,
	quadSignX: number,
	quadSignZ: number,
	hasLeaderboardCutout: boolean
)
	local model = Instance.new("Model")
	model.Name = name

	-- Canyon Forest Quadrant spanning Radius 52..175 in each corner of the Outpost Base
	local centerPos = Vector3.new(quadSignX * 82, 2.0, quadSignZ * 82)
	local forestW = 88
	local forestD = 88

	-- 1. Multi-Tiered Natural Forest Earth & LeafyGrass Terraces (Sloped with WedgePart banks, ZERO checkered plastic!)
	local lowerMound = createPart({
		Name = "ForestEarthTier1",
		Size = Vector3.new(forestW, 0.55, forestD),
		Position = centerPos + Vector3.new(0, 0.275, 0),
		Color = COLOR_CITY_GRASS_BASE,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "ForestEarthTier2",
		Size = Vector3.new(forestW - 18, 0.75, forestD - 18),
		Position = centerPos + Vector3.new(quadSignX * 6, 0.85, quadSignZ * 6),
		Color = COLOR_CITY_GRASS_MOUND,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "ForestEarthTier3",
		Size = Vector3.new(forestW - 38, 0.95, forestD - 38),
		Position = centerPos + Vector3.new(quadSignX * 14, 1.55, quadSignZ * 14),
		Color = COLOR_CITY_GRASS_TIP,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})

	-- 2. Clear Canyon Forest Stream & Tactical Steel Field Footbridge
	local streamCF = CFrame.new(centerPos + Vector3.new(-quadSignX * 8, 0.58, -quadSignZ * 4))
		* CFrame.Angles(0, math.rad(quadSignX * quadSignZ * 38), 0)
	createPart({
		Name = "CanyonStreamBed",
		Size = Vector3.new(7.8, 0.16, 46.0),
		CFrame = streamCF,
		Color = Color3.fromRGB(54, 68, 78),
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = model,
	})
	createPart({
		Name = "CanyonStreamWater",
		Size = Vector3.new(6.4, 0.22, 44.8),
		CFrame = streamCF * CFrame.new(0, 0.08, 0),
		Color = Color3.fromRGB(64, 182, 214),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	-- Tactical Steel Field Footbridge spanning the stream
	createPart({
		Name = "FieldBridgeDeck",
		Size = Vector3.new(10.5, 0.38, 5.6),
		CFrame = streamCF * CFrame.new(0, 0.42, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	for _, bz in ipairs({ -2.5, 2.5 }) do
		createPart({
			Name = "FieldBridgeRail_" .. tostring(bz),
			Size = Vector3.new(10.5, 1.45, 0.24),
			CFrame = streamCF * CFrame.new(0, 1.25, bz),
			Color = COLOR_CITY_METAL_SILVER,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
	end

	-- 3. Multi-layered Canyon Rock Outcrops, Fallen Mossy Logs & Fern Bushes
	buildCanyonRockOutcrop(
		model,
		"CanyonOutcrop_Inner",
		centerPos + Vector3.new(quadSignX * 22, 2.0, -quadSignZ * 18),
		1.15,
		quadSignX * 28
	)
	buildCanyonRockOutcrop(
		model,
		"CanyonOutcrop_Outer",
		centerPos + Vector3.new(-quadSignX * 18, 2.0, quadSignZ * 26),
		1.35,
		-quadSignZ * 42
	)
	buildCanyonRockOutcrop(
		model,
		"CanyonOutcrop_Deep",
		centerPos + Vector3.new(quadSignX * 34, 2.4, quadSignZ * 32),
		1.65,
		quadSignX * 55
	)

	buildFernAndMossyLog(
		model,
		"MossyLogAndFerns_A",
		CFrame.new(centerPos + Vector3.new(-quadSignX * 16, 2.55, quadSignZ * 8)) * CFrame.Angles(0, math.rad(34), 0),
		1.05
	)
	buildFernAndMossyLog(
		model,
		"MossyLogAndFerns_B",
		CFrame.new(centerPos + Vector3.new(quadSignX * 12, 2.85, -quadSignZ * 22)) * CFrame.Angles(0, math.rad(-52), 0),
		1.15
	)

	-- 4. Canyon Pine Trees & Multi-Branch Ancient Canyon Trees (7 trees per quadrant = 28 forest trees + promenade trees!)
	local treeSpots = {
		{ Off = Vector3.new(-quadSignX * 22, 0.55, -quadSignZ * 20), Scale = 1.05, Yaw = 18, Pine = false, Gold = false },
		{ Off = Vector3.new(quadSignX * 4, 0.95, -quadSignZ * 28), Scale = 1.18, Yaw = -32, Pine = true, Gold = false },
		{ Off = Vector3.new(-quadSignX * 28, 0.85, quadSignZ * 12), Scale = 1.15, Yaw = 44, Pine = true, Gold = false },
		{ Off = Vector3.new(quadSignX * 18, 1.65, quadSignZ * 14), Scale = 1.25, Yaw = -18, Pine = false, Gold = (quadSignX * quadSignZ < 0) },
		{ Off = Vector3.new(quadSignX * 34, 1.35, -quadSignZ * 8), Scale = 1.28, Yaw = 62, Pine = true, Gold = false },
		{ Off = Vector3.new(-quadSignX * 6, 1.35, quadSignZ * 34), Scale = 1.22, Yaw = -48, Pine = true, Gold = false },
		{ Off = Vector3.new(quadSignX * 36, 1.85, quadSignZ * 28), Scale = 1.32, Yaw = 25, Pine = false, Gold = true },
	}
	for tIdx, ts in ipairs(treeSpots) do
		if not (hasLeaderboardCutout and tIdx == 1) then
			local tPos = centerPos + ts.Off
			if ts.Pine then
				buildCanyonPineTree(model, "CanyonPine_" .. tostring(tIdx), tPos, ts.Scale, ts.Yaw)
			else
				buildDetailedLayeredTree(model, "AncientCanyonTree_" .. tostring(tIdx), tPos, ts.Scale, ts.Yaw, ts.Gold)
			end
		end
	end

	-- 5. Dense Scatter of 3D WedgePart Forest Grass Clusters (49 clusters per quadrant = 196 clusters total, ZERO Ball!)
	local gCount = 0
	for gx = -36, 36, 12 do
		for gz = -36, 36, 12 do
			if not (hasLeaderboardCutout and gx * quadSignX < -10 and gz * quadSignZ < -10) then
				gCount += 1
				local seed = math.abs(gx * 31 + gz * 53 + quadSignX * 17 + quadSignZ * 29)
				local jx = ((seed % 7) - 3) * 1.1
				local jz = (((seed * 3) % 7) - 3) * 1.1
				local wx = centerPos.X + gx + jx
				local wz = centerPos.Z + gz + jz
				buildDetailedGrassCluster(
					model,
					"ForestGrass_" .. tostring(gCount),
					Vector3.new(wx, 2.65, wz),
					0.98 + (seed % 3) * 0.16,
					seed
				)
			end
		end
	end

	model.PrimaryPart = lowerMound
	model.Parent = parent
end

local function attachArchitecturalSignBox(
	parent: Instance,
	name: string,
	boxCF: CFrame,
	size: Vector3,
	signText: string,
	bgColor: Color3,
	accentColor: Color3
)
	local signBox = createPart({
		Name = name,
		Size = size,
		CFrame = boxCF,
		Color = bgColor,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = parent,
	})
	createPart({
		Name = name .. "_Rim",
		Size = size + Vector3.new(0.45, 0.45, -0.12),
		CFrame = boxCF * CFrame.new(0, 0, 0.08),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.2,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})

	local sGui = Instance.new("SurfaceGui")
	sGui.Name = "SignSurfaceGui"
	sGui.Face = Enum.NormalId.Front
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 28
	sGui.LightInfluence = 0
	sGui.Parent = signBox

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.92, 0, 0.82, 0)
	lbl.Position = UDim2.fromScale(0.04, 0.09)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.Text = signText
	lbl.Parent = sGui

	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	st.Color = accentColor
	st.Thickness = 2.2
	st.Parent = lbl
end

-- ============================================================================
-- GRAND MODERN SKYSCRAPERS & URBAN BLOCKS (46..74 WIDE, 6..14 FLOORS / 75..175 STUDS TALL)
-- ============================================================================
local function buildAnimeVendingMachine(parent: Instance, name: string, machineCF: CFrame, accentColor: Color3)
	local model = Instance.new("Model")
	model.Name = name

	local body = createPart({
		Name = "VendingCabinet",
		Size = Vector3.new(3.4, 6.4, 1.8),
		CFrame = machineCF * CFrame.new(0, 3.2, 0),
		Color = accentColor,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "VendingDisplayWindow",
		Size = Vector3.new(2.6, 3.4, 0.2),
		CFrame = machineCF * CFrame.new(0, 3.8, -0.88),
		Color = Color3.fromRGB(218, 244, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	createPart({
		Name = "PickupSlot",
		Size = Vector3.new(2.2, 0.85, 0.25),
		CFrame = machineCF * CFrame.new(0, 1.1, -0.86),
		Color = Color3.fromRGB(22, 26, 34),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = model,
	})

	model.PrimaryPart = body
	model.Parent = parent
end

local function buildGrandModernSkyscraperAndBlock(
	parent: Instance,
	name: string,
	position: Vector3,
	footprint: Vector3,
	lookTarget: Vector3,
	floors: number,
	brandTitle: string,
	accentColor: Color3,
	styleVariant: number
)
	local model = Instance.new("Model")
	model.Name = name

	local flatPos = Vector3.new(position.X, 2.0, position.Z)
	local flatLook = Vector3.new(lookTarget.X, 2.0, lookTarget.Z)
	if (flatLook - flatPos).Magnitude < 0.1 then
		flatLook = flatPos + Vector3.new(0, 0, 1)
	end
	local groundCF = CFrame.lookAt(flatPos, flatLook)

	-- Grand Urban Footprint: 46..74 studs wide, 38..54 studs deep, 6..14 floors (75..175 studs tall!)
	local w = footprint.X
	local d = footprint.Z
	local numFloors = math.clamp(floors, 6, 14)
	local podiumH = 22.0 -- 2-Story Commercial Podium
	local towerFloors = numFloors - 2
	local floorH = 12.2
	local towerH = towerFloors * floorH
	local recessDepth = 4.5

	local podiumColor = if styleVariant % 2 == 0 then COLOR_CITY_CONCRETE_WARM else COLOR_CITY_CONCRETE_COOL
	local glassReflectColor = if styleVariant % 3 == 0
		then Color3.fromRGB(48, 72, 102)
		elseif styleVariant % 3 == 1 then Color3.fromRGB(42, 64, 92)
		else Color3.fromRGB(56, 82, 114)

	-- 1. Wide Granite Podium Plinth & Recessed 4.5-Stud Illuminated Ground-Floor Lobby Interior
	local basePlinth = createPart({
		Name = "GrandPodiumPlinth",
		Size = Vector3.new(w + 4.0, 0.55, d + 4.0),
		CFrame = groundCF * CFrame.new(0, 0.275, 0),
		Color = COLOR_CITY_GRANITE_MID,
		Material = Enum.Material.Granite,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "LobbyInteriorFloor",
		Size = Vector3.new(w - 2.4, 0.58, recessDepth + 1.5),
		CFrame = groundCF * CFrame.new(0, 0.29, -d * 0.5 + recessDepth * 0.5),
		Color = COLOR_CITY_WOOD_FLOOR,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})

	-- Podium 2-Story Core & Structural Side Piers
	createPart({
		Name = "PodiumBackCore",
		Size = Vector3.new(w, podiumH, d - recessDepth),
		CFrame = groundCF * CFrame.new(0, 0.55 + podiumH * 0.5, recessDepth * 0.5),
		Color = podiumColor,
		Material = Enum.Material.Concrete,
		CastShadow = true,
		Parent = model,
	})
	for _, sx in ipairs({ -1, 1 }) do
		createPart({
			Name = "PodiumCornerPier_" .. tostring(sx),
			Size = Vector3.new(3.2, podiumH, recessDepth),
			CFrame = groundCF * CFrame.new(sx * (w * 0.5 - 1.6), 0.55 + podiumH * 0.5, -d * 0.5 + recessDepth * 0.5),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
	end

	-- 3D Lobby Interior behind Glass (Reception Desk / Hologram Display / Lounge Seating & Warm Ceiling Lights)
	local interiorZ = -d * 0.5 + recessDepth * 0.5
	createPart({
		Name = "GrandReceptionCounter",
		Size = Vector3.new(w * 0.36, 3.4, 2.2),
		CFrame = groundCF * CFrame.new(-w * 0.14, 2.25, interiorZ + 0.4),
		Color = COLOR_CITY_WOOD_LOUVER,
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "LobbyHoloFeature",
		Size = Vector3.new(w * 0.24, 4.8, 1.2),
		CFrame = groundCF * CFrame.new(w * 0.18, 3.6, interiorZ + 0.3),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.28,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	local lobbyLightBar = createPart({
		Name = "PodiumInteriorLight",
		Size = Vector3.new(w - 8.0, 0.32, 1.4),
		CFrame = groundCF * CFrame.new(0, 10.6, interiorZ),
		Color = Color3.fromRGB(255, 234, 192),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	local lobbyPL = Instance.new("PointLight")
	lobbyPL.Color = Color3.fromRGB(255, 228, 182)
	lobbyPL.Brightness = 0.95
	lobbyPL.Range = 24
	lobbyPL.Shadows = false
	lobbyPL.Parent = lobbyLightBar

	-- Clear Podium Storefront Glass Curtain Wall + Mullions + Metal Canopy + Vending Machines
	createPart({
		Name = "PodiumStorefrontGlass",
		Size = Vector3.new(w - 6.4, 11.2, 0.26),
		CFrame = groundCF * CFrame.new(0, 6.2, -d * 0.5 + 0.25),
		Color = COLOR_CITY_GLASS_TINT,
		Material = Enum.Material.Glass,
		Transparency = 0.42,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	createPart({
		Name = "PodiumLevel2GlassBand",
		Size = Vector3.new(w - 4.0, 6.8, 0.35),
		CFrame = groundCF * CFrame.new(0, 16.8, -d * 0.5 - 0.12),
		Color = glassReflectColor,
		Material = Enum.Material.Glass,
		Transparency = 0.22,
		CanCollide = false,
		Parent = model,
	})
	createPart({
		Name = "PodiumEntryCanopy",
		Size = Vector3.new(w - 2.0, 0.65, 4.6),
		CFrame = groundCF * CFrame.new(0, 11.8, -d * 0.5 - 2.1),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "PodiumCrownLedge",
		Size = Vector3.new(w + 2.4, 1.4, d + 2.4),
		CFrame = groundCF * CFrame.new(0, 0.55 + podiumH, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	attachArchitecturalSignBox(
		model,
		"PodiumBrandSign",
		groundCF * CFrame.new(0, 13.8, -d * 0.5 - 0.6),
		Vector3.new(math.min(w * 0.58, 26.0), 3.2, 0.85),
		brandTitle,
		COLOR_CITY_METAL_DARK,
		accentColor
	)
	buildAnimeVendingMachine(
		model,
		"SidewalkVendingA",
		groundCF * CFrame.new(w * 0.5 - 3.6, 0.55, -d * 0.5 - 1.4),
		accentColor
	)

	-- 2. Stepped High-Rise Tower Shaft (Lower Tower Section + Upper Setback Section)
	local tw = w * 0.84
	local td = d * 0.84
	local lowerTowerFloors = math.max(3, math.floor(towerFloors * 0.6))
	local upperTowerFloors = math.max(1, towerFloors - lowerTowerFloors)
	local lowerTowerH = lowerTowerFloors * floorH
	local upperTowerH = upperTowerFloors * floorH
	local towerBaseY = 0.55 + podiumH

	-- Lower Tower Massing + Reflective Curtain Wall Glass
	local lowerTowerCF = groundCF * CFrame.new(0, towerBaseY + lowerTowerH * 0.5, 1.2)
	createPart({
		Name = "LowerTowerConcreteCore",
		Size = Vector3.new(tw, lowerTowerH, td),
		CFrame = lowerTowerCF,
		Color = podiumColor,
		Material = Enum.Material.Concrete,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "LowerTowerGlassCurtain",
		Size = Vector3.new(tw - 3.6, lowerTowerH - 2.0, td + 0.5),
		CFrame = lowerTowerCF,
		Color = glassReflectColor,
		Material = Enum.Material.Glass,
		Transparency = 0.18,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})

	-- Upper Setback Tower Massing + Reflective Curtain Wall Glass
	local uw = tw * 0.82
	local ud = td * 0.82
	local upperBaseY = towerBaseY + lowerTowerH
	local upperTowerCF = groundCF * CFrame.new(0, upperBaseY + upperTowerH * 0.5, 2.0)
	createPart({
		Name = "UpperTowerSetbackCore",
		Size = Vector3.new(uw, upperTowerH, ud),
		CFrame = upperTowerCF,
		Color = podiumColor,
		Material = Enum.Material.Concrete,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "UpperTowerGlassCurtain",
		Size = Vector3.new(uw - 3.2, upperTowerH - 1.8, ud + 0.5),
		CFrame = upperTowerCF,
		Color = glassReflectColor,
		Material = Enum.Material.Glass,
		Transparency = 0.18,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})

	-- Vertical Architectural Metal Mullions & Horizontal Floor Spandrel Bands + Planted Balconies + Side Fire Escape
	for m = -2, 2 do
		createPart({
			Name = "VerticalMullion_" .. tostring(m + 3),
			Size = Vector3.new(0.85, lowerTowerH, td + 1.2),
			CFrame = lowerTowerCF * CFrame.new(m * (tw * 0.19), 0, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = true,
			Parent = model,
		})
	end

	for fl = 1, towerFloors do
		local fy = towerBaseY + fl * floorH
		local isUpper = (fl > lowerTowerFloors)
		local curW = if isUpper then uw else tw
		local curD = if isUpper then ud else td
		local zShift = if isUpper then 2.0 else 1.2

		createPart({
			Name = "SpandrelBand_F" .. tostring(fl + 2),
			Size = Vector3.new(curW + 1.4, 1.15, curD + 1.4),
			CFrame = groundCF * CFrame.new(0, fy, zShift),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = true,
			Parent = model,
		})

		-- Stepped Planted Sky-Balcony every 2 floors
		if fl % 2 == 1 then
			local balSide = if fl % 4 == 1 then -1 else 1
			createPart({
				Name = "SkyBalconySlab_" .. tostring(fl),
				Size = Vector3.new(curW * 0.36, 0.65, 3.6),
				CFrame = groundCF * CFrame.new(balSide * (curW * 0.24), fy - floorH + 0.4, zShift - curD * 0.5 - 1.6),
				Color = COLOR_CITY_CURB_CONCRETE,
				Material = Enum.Material.Concrete,
				CanCollide = false,
				CastShadow = true,
				Parent = model,
			})
			createPart({
				Name = "SkyBalconyGreenery_" .. tostring(fl),
				Size = Vector3.new(curW * 0.30, 1.3, 1.2),
				CFrame = groundCF * CFrame.new(balSide * (curW * 0.24), fy - floorH + 1.2, zShift - curD * 0.5 - 2.4),
				Color = COLOR_CITY_GRASS_MID,
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				Parent = model,
			})
		end

		-- Side Fire-Escape Stair Flights (-X face)
		local stairDir = if fl % 2 == 0 then 1 else -1
		createPart({
			Name = "SideFireEscape_" .. tostring(fl),
			Size = Vector3.new(2.2, 0.32, 13.8),
			CFrame = groundCF
				* CFrame.new(-curW * 0.5 - 1.3, fy - floorH * 0.5, zShift)
				* CFrame.Angles(math.rad(stairDir * 40), 0, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = true,
			Parent = model,
		})
	end

	-- Setback Terrace Garden on top of Lower Tower
	createPart({
		Name = "SetbackTerraceGreenery",
		Size = Vector3.new(tw - 2.0, 1.1, (td - ud) * 0.8),
		CFrame = groundCF * CFrame.new(0, upperBaseY + 0.55, 1.2 - ud * 0.5 - 1.8),
		Color = COLOR_CITY_GRASS_BASE,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		Parent = model,
	})

	-- 3. Crown Architecture: High-Rise Neon Brand Fascia, Helipad ("H"), Industrial HVAC Chillers & Broadcast Mast with Red Beacon
	local roofY = towerBaseY + towerH
	createPart({
		Name = "TowerCrownParapet",
		Size = Vector3.new(uw + 2.4, 2.8, ud + 2.4),
		CFrame = groundCF * CFrame.new(0, roofY + 1.4, 2.0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	attachArchitecturalSignBox(
		model,
		"SkylineCrownSign",
		groundCF * CFrame.new(0, roofY - 3.2, 2.0 - ud * 0.5 - 0.8),
		Vector3.new(math.min(uw * 0.72, 28.0), 4.2, 0.9),
		brandTitle,
		COLOR_CITY_METAL_DARK,
		accentColor
	)

	-- Rooftop Helipad ("H" Marking)
	local helipadCF = groundCF * CFrame.new(0, roofY + 2.9, 2.0)
	createPart({
		Name = "HelipadDeck",
		Size = Vector3.new(1.2, 22.0, 22.0),
		CFrame = helipadCF * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(52, 58, 68),
		Material = Enum.Material.Concrete,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	for _, hx in ipairs({ -3.6, 3.6 }) do
		createPart({
			Name = "HelipadHLeg_" .. tostring(hx),
			Size = Vector3.new(1.4, 0.25, 10.0),
			CFrame = helipadCF * CFrame.new(hx, 0.65, 0),
			Color = Color3.fromRGB(248, 204, 56),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end
	createPart({
		Name = "HelipadHCross",
		Size = Vector3.new(7.2, 0.25, 1.4),
		CFrame = helipadCF * CFrame.new(0, 0.65, 0),
		Color = Color3.fromRGB(248, 204, 56),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Industrial HVAC Chiller Bank & Tall Broadcast Spire with Red Aircraft Warning Beacon
	createPart({
		Name = "IndustrialHVACBank",
		Size = Vector3.new(8.5, 4.4, 6.2),
		CFrame = groundCF * CFrame.new(uw * 0.28, roofY + 2.2, 2.0 + ud * 0.26),
		Color = COLOR_CITY_METAL_SILVER,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "BroadcastSpireMast",
		Size = Vector3.new(1.2, 24.0, 1.2),
		CFrame = groundCF * CFrame.new(-uw * 0.28, roofY + 12.0, 2.0 - ud * 0.24),
		Color = COLOR_CITY_METAL_SILVER,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "AircraftWarningBeacon",
		Size = Vector3.new(1.8, 1.8, 1.8),
		CFrame = groundCF * CFrame.new(-uw * 0.28, roofY + 24.5, 2.0 - ud * 0.24),
		Color = Color3.fromRGB(255, 48, 58),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	model.PrimaryPart = basePlinth
	model.Parent = parent
end

local function buildElevatedSkybridge(
	parent: Instance,
	name: string,
	p1: Vector3,
	p2: Vector3,
	heightY: number,
	accentColor: Color3
)
	local a = Vector3.new(p1.X, heightY, p1.Z)
	local b = Vector3.new(p2.X, heightY, p2.Z)
	local delta = b - a
	local span = delta.Magnitude
	if span < 8 then
		return
	end

	local model = Instance.new("Model")
	model.Name = name
	local bridgeCF = CFrame.lookAt((a + b) * 0.5, b)

	local deck = createPart({
		Name = "SkybridgeSteelDeck",
		Size = Vector3.new(10.5, 1.4, span),
		CFrame = bridgeCF,
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "SkybridgeGlassTunnel",
		Size = Vector3.new(9.6, 6.8, span - 4.0),
		CFrame = bridgeCF * CFrame.new(0, 4.1, 0),
		Color = COLOR_CITY_GLASS_TINT,
		Material = Enum.Material.Glass,
		Transparency = 0.42,
		CanCollide = false,
		Parent = model,
	})
	createPart({
		Name = "SkybridgeRoofBeam",
		Size = Vector3.new(10.8, 1.1, span),
		CFrame = bridgeCF * CFrame.new(0, 8.0, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	for _, sx in ipairs({ -5.3, 5.3 }) do
		createPart({
			Name = "SkybridgeNeonStrip_" .. tostring(sx),
			Size = Vector3.new(0.28, 0.45, span - 2.0),
			CFrame = bridgeCF * CFrame.new(sx, 0, 0),
			Color = accentColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	model.PrimaryPart = deck
	model.Parent = parent
end

-- ============================================================================
-- GRAND METROPOLIS BASTION WALL (±342 STUDS, 66 STUDS TALL) & PROTECTIVE DOME
-- ============================================================================
local function buildDefenseRailgunTurret(parent: Instance, name: string, turretCF: CFrame)
	local model = Instance.new("Model")
	model.Name = name

	local base = createPart({
		Name = "TurretSwivelBase",
		Size = Vector3.new(2.4, 8.4, 8.4),
		CFrame = turretCF * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	local housingCF = turretCF * CFrame.new(0, 4.0, 0) * CFrame.Angles(math.rad(14), 0, 0)
	createPart({
		Name = "TurretArmorHousing",
		Size = Vector3.new(7.4, 4.2, 9.0),
		CFrame = housingCF,
		Color = Color3.fromRGB(72, 80, 94),
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	for _, sx in ipairs({ -1.8, 1.8 }) do
		createPart({
			Name = "RailgunBarrel_" .. tostring(sx),
			Size = Vector3.new(1.05, 1.25, 15.0),
			CFrame = housingCF * CFrame.new(sx, 0.4, -9.8),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "RailgunPlasmaCoil_" .. tostring(sx),
			Size = Vector3.new(1.22, 0.42, 11.8),
			CFrame = housingCF * CFrame.new(sx, 0.4, -9.2),
			Color = Color3.fromRGB(56, 212, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	model.PrimaryPart = base
	model.Parent = parent
end

local function buildGrandMetropolisBastionWall(
	parent: Instance,
	name: string,
	p1: Vector3,
	p2: Vector3,
	outwardNormal: Vector3,
	sectorCode: string,
	hasEastVistaWindow: boolean
)
	local flat1 = Vector3.new(p1.X, 2.0, p1.Z)
	local flat2 = Vector3.new(p2.X, 2.0, p2.Z)
	local delta = flat2 - flat1
	local len = delta.Magnitude
	if len < 8 then
		return
	end

	local model = Instance.new("Model")
	model.Name = name
	local mid = (flat1 + flat2) * 0.5
	local along = delta.Unit
	local up = Vector3.new(0, 1, 0)
	local wallCF = CFrame.fromMatrix(mid, along, up, outwardNormal.Unit)
	local wallH = 66.0
	local wallThick = 18.0

	local primaryRef: BasePart
	if hasEastVistaWindow then
		-- East Wall Observation Bay (-72..72) with Clear Armored Glass so players can see out through the East Valley toward DragonBall & Cosmic Eclipse Rift!
		local gateW = 136.0
		local gateH = 44.0
		local sideW = math.max(20.0, (len - gateW) * 0.5)
		local leftWing = createPart({
			Name = "BastionWingLeft",
			Size = Vector3.new(sideW, wallH, wallThick),
			CFrame = wallCF * CFrame.new(-(gateW * 0.5 + sideW * 0.5), wallH * 0.5, 0),
			Color = COLOR_CITY_CONCRETE_SLATE,
			Material = Enum.Material.Concrete,
			CastShadow = true,
			Parent = model,
		})
		primaryRef = leftWing
		createPart({
			Name = "BastionWingRight",
			Size = Vector3.new(sideW, wallH, wallThick),
			CFrame = wallCF * CFrame.new(gateW * 0.5 + sideW * 0.5, wallH * 0.5, 0),
			Color = COLOR_CITY_CONCRETE_SLATE,
			Material = Enum.Material.Concrete,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "BastionOverheadHeader",
			Size = Vector3.new(gateW + 4.0, wallH - gateH, wallThick + 1.5),
			CFrame = wallCF * CFrame.new(0, gateH + (wallH - gateH) * 0.5, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "ObservationBayGlass",
			Size = Vector3.new(gateW - 2.0, gateH - 2.0, 1.2),
			CFrame = wallCF * CFrame.new(0, gateH * 0.5 + 1.0, 0),
			Color = Color3.fromRGB(168, 224, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.84,
			CanCollide = true,
			CastShadow = false,
			Parent = model,
		})
		for barX = -48, 48, 24 do
			createPart({
				Name = "HydraulicSteelPillar_" .. tostring(barX),
				Size = Vector3.new(2.0, gateH, 3.2),
				CFrame = wallCF * CFrame.new(barX, gateH * 0.5, 0),
				Color = COLOR_CITY_METAL_DARK,
				Material = Enum.Material.Metal,
				CastShadow = true,
				Parent = model,
			})
		end
	else
		local core = createPart({
			Name = "MetropolisBastionWallCore",
			Size = Vector3.new(len, wallH, wallThick),
			CFrame = wallCF * CFrame.new(0, wallH * 0.5, 0),
			Color = COLOR_CITY_CONCRETE_SLATE,
			Material = Enum.Material.Concrete,
			CastShadow = true,
			Parent = model,
		})
		primaryRef = core
	end

	createPart({
		Name = "UpperArmorCrown",
		Size = Vector3.new(len + 1.0, 7.5, wallThick + 2.6),
		CFrame = wallCF * CFrame.new(0, wallH - 3.75, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "LowerHazardBand",
		Size = Vector3.new(len + 0.6, 2.4, wallThick + 1.4),
		CFrame = wallCF * CFrame.new(0, 4.2, 0),
		Color = Color3.fromRGB(242, 182, 44),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = model,
	})

	-- Colossal Sloped Armored Buttresses along the Wall
	local buttressCount = math.max(5, math.floor(len / 75))
	for b = 1, buttressCount do
		local bx = -len * 0.5 + (b - 0.5) * (len / buttressCount)
		if not (hasEastVistaWindow and math.abs(bx) < 70) then
			createWedge({
				Name = "InnerArmoredButtress_" .. tostring(b),
				Size = Vector3.new(7.4, 48.0, 10.5),
				CFrame = wallCF * CFrame.new(bx, 24.0, -(wallThick * 0.5 + 5.25)),
				Color = COLOR_CITY_METAL_DARK,
				Material = Enum.Material.Metal,
				CastShadow = true,
				Parent = model,
			})
			createWedge({
				Name = "OuterArmoredButtress_" .. tostring(b),
				Size = Vector3.new(8.0, 50.0, 11.5),
				CFrame = wallCF * CFrame.new(bx, 25.0, wallThick * 0.5 + 5.75) * CFrame.Angles(0, math.pi, 0),
				Color = COLOR_CITY_METAL_DARK,
				Material = Enum.Material.Metal,
				CastShadow = true,
				Parent = model,
			})
		end
	end

	attachArchitecturalSignBox(
		model,
		"SectorHeaderSign",
		wallCF * CFrame.new(0, 54.0, -(wallThick * 0.5 + 0.7)),
		Vector3.new(32.0, 4.4, 0.9),
		sectorCode,
		COLOR_CITY_METAL_DARK,
		Color3.fromRGB(248, 184, 48)
	)

	-- Twin Defense Railgun Turrets on top of the Bastion Wall
	for _, tx in ipairs({ -len * 0.28, len * 0.28 }) do
		buildDefenseRailgunTurret(
			model,
			"BastionRailgun_" .. tostring(math.floor(tx)),
			wallCF * CFrame.new(tx, wallH, 1.4) * CFrame.Angles(0, math.pi, 0)
		)
	end

	model.PrimaryPart = primaryRef
	model.Parent = parent
end

local function buildGrandCornerCitadel(parent: Instance, name: string, position: Vector3, lookInwardTarget: Vector3)
	local model = Instance.new("Model")
	model.Name = name
	local flatPos = Vector3.new(position.X, 2.0, position.Z)
	local flatLook = Vector3.new(lookInwardTarget.X, 2.0, lookInwardTarget.Z)
	local cf = CFrame.lookAt(flatPos, flatLook)

	-- 95-Stud Tall Armored Corner Watchtower Citadel framing the 680x680 Metropolis
	local base = createPart({
		Name = "CitadelBaseBunker",
		Size = Vector3.new(38, 36, 38),
		CFrame = cf * CFrame.new(0, 18.0, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "CitadelUpperShaft",
		Size = Vector3.new(28, 42, 28),
		CFrame = cf * CFrame.new(0, 57.0, 0),
		Color = COLOR_CITY_CONCRETE_SLATE,
		Material = Enum.Material.Concrete,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "CitadelCommandBridge",
		Size = Vector3.new(32, 12, 32),
		CFrame = cf * CFrame.new(0, 84.0, 0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "CitadelBridgeGlass",
		Size = Vector3.new(32.6, 4.8, 32.6),
		CFrame = cf * CFrame.new(0, 84.5, 0),
		Color = Color3.fromRGB(72, 212, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	createPart({
		Name = "CitadelSpire",
		Size = Vector3.new(2.2, 16.0, 2.2),
		CFrame = cf * CFrame.new(0, 96.0, 0),
		Color = COLOR_CITY_METAL_SILVER,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = model,
	})

	model.PrimaryPart = base
	model.Parent = parent
end

local function buildGrandMetropolisShieldDome(parent: Instance)
	local domeFolder = Instance.new("Folder")
	domeFolder.Name = "ProtectiveMetropolisEnergyDome"
	domeFolder.Parent = parent

	-- 20 High-Voltage Shield Pylons at Radius = 355, Base Y = 60 -> Parabolic Apex Crown at Y = 280 (105+ studs above 175-stud skyscraper roofs)
	local pylonCount = 20
	local baseR = 355.0
	local baseY = 60.0
	local midR1 = 300.0
	local midY1 = 152.0
	local midR2 = 205.0
	local midY2 = 224.0
	local midR3 = 110.0
	local midY3 = 266.0
	local apexR = 42.0
	local apexY = 280.0
	local crownPos = Vector3.new(0, 283.0, 0)

	local ribColor = Color3.fromRGB(64, 214, 255)
	local panelColor = Color3.fromRGB(88, 224, 255)

	-- Central Apex Emitter Core
	createPart({
		Name = "DomeApexCoreEmitter",
		Size = Vector3.new(12.0, 6.0, 12.0),
		Position = crownPos,
		Color = Color3.fromRGB(120, 240, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(crownPos) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = domeFolder,
	})

	for i = 1, pylonCount do
		local a1 = (i - 1) * ((math.pi * 2) / pylonCount)
		local a2 = i * ((math.pi * 2) / pylonCount)

		local pBase1 = Vector3.new(math.cos(a1) * baseR, baseY, math.sin(a1) * baseR)
		local pTier1_1 = Vector3.new(math.cos(a1) * midR1, midY1, math.sin(a1) * midR1)
		local pTier2_1 = Vector3.new(math.cos(a1) * midR2, midY2, math.sin(a1) * midR2)
		local pTier3_1 = Vector3.new(math.cos(a1) * midR3, midY3, math.sin(a1) * midR3)
		local pApex1 = Vector3.new(math.cos(a1) * apexR, apexY, math.sin(a1) * apexR)

		local pBase2 = Vector3.new(math.cos(a2) * baseR, baseY, math.sin(a2) * baseR)
		local pTier1_2 = Vector3.new(math.cos(a2) * midR1, midY1, math.sin(a2) * midR1)
		local pTier2_2 = Vector3.new(math.cos(a2) * midR2, midY2, math.sin(a2) * midR2)
		local pTier3_2 = Vector3.new(math.cos(a2) * midR3, midY3, math.sin(a2) * midR3)
		local pApex2 = Vector3.new(math.cos(a2) * apexR, apexY, math.sin(a2) * apexR)

		-- Bastion Wall Mount Pylon
		local pylonCF = CFrame.lookAt(pBase1, Vector3.new(0, baseY, 0))
		createPart({
			Name = "DomeEmitterPylon_" .. tostring(i),
			Size = Vector3.new(4.2, 18.0, 4.2),
			CFrame = pylonCF * CFrame.new(0, 7.0, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = true,
			Parent = domeFolder,
		})

		-- Parabolic Meridian Rib Segments
		local function addRib(pA: Vector3, pB: Vector3, thick: number, ribName: string)
			local delta = pB - pA
			createPart({
				Name = ribName .. "_" .. tostring(i),
				Size = Vector3.new(thick, thick, delta.Magnitude + 0.8),
				CFrame = CFrame.lookAt((pA + pB) * 0.5, pB),
				Color = ribColor,
				Material = Enum.Material.Neon,
				Transparency = 0.22,
				CanCollide = false,
				CastShadow = false,
				Parent = domeFolder,
			})
		end

		addRib(pBase1, pTier1_1, 1.25, "DomeMeridian_Tier1")
		addRib(pTier1_1, pTier2_1, 1.15, "DomeMeridian_Tier2")
		addRib(pTier2_1, pTier3_1, 1.05, "DomeMeridian_Tier3")
		addRib(pTier3_1, pApex1, 0.95, "DomeMeridian_Tier4")
		addRib(pApex1, crownPos, 1.35, "DomeMeridian_Crown")

		-- Latitude Ring Struts
		local function addLatitude(pA: Vector3, pB: Vector3, thick: number, latName: string)
			local delta = pB - pA
			createPart({
				Name = latName .. "_" .. tostring(i),
				Size = Vector3.new(thick, thick, delta.Magnitude + 0.8),
				CFrame = CFrame.lookAt((pA + pB) * 0.5, pB),
				Color = ribColor,
				Material = Enum.Material.Neon,
				Transparency = 0.26,
				CanCollide = false,
				CastShadow = false,
				Parent = domeFolder,
			})
		end

		addLatitude(pTier1_1, pTier1_2, 1.0, "DomeLatitude_Tier1")
		addLatitude(pTier2_1, pTier2_2, 0.95, "DomeLatitude_Tier2")
		addLatitude(pTier3_1, pTier3_2, 0.90, "DomeLatitude_Tier3")
		addLatitude(pApex1, pApex2, 1.6, "DomeLatitude_ApexCollar")

		-- Ultra-Transparent Glass Shield Panels (Transparency = 0.90, CanCollide = false)
		local function addPanel(b1: Vector3, b2: Vector3, t1: Vector3, t2: Vector3, panelName: string)
			local bottomMid = (b1 + b2) * 0.5
			local topMid = (t1 + t2) * 0.5
			local center = (bottomMid + topMid) * 0.5
			local upVec = (topMid - bottomMid)
			local rightVec = (t2 - t1)
			createPart({
				Name = panelName .. "_" .. tostring(i),
				Size = Vector3.new(rightVec.Magnitude * 0.94, 0.2, upVec.Magnitude * 0.94),
				CFrame = CFrame.lookAt(center, topMid),
				Color = panelColor,
				Material = Enum.Material.Glass,
				Transparency = 0.90,
				CanCollide = false,
				CastShadow = false,
				Parent = domeFolder,
			})
		end

		addPanel(pBase1, pBase2, pTier1_1, pTier1_2, "DomePanel_Tier1")
		addPanel(pTier1_1, pTier1_2, pTier2_1, pTier2_2, "DomePanel_Tier2")
		addPanel(pTier2_1, pTier2_2, pTier3_1, pTier3_2, "DomePanel_Tier3")
		addPanel(pTier3_1, pTier3_2, pApex1, pApex2, "DomePanel_Tier4")
	end
end

-- ============================================================================
-- OUTER ROLLING HILLS, FORESTS, LAYERED MOUNTAINS & COSMIC ECLIPSE RIFT AT (1372, 245, 0)
-- ============================================================================
local function buildLayeredMountainPeak(
	parent: Instance,
	name: string,
	center: Vector3,
	baseRadius: number,
	height: number,
	yawDeg: number
)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(center.X, 2.0, center.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Multi-Tiered Angular Slate/Rock Mountain Peak (95..230 studs tall) with Green Foothills & Bright Grey Summit
	local foothill = createPart({
		Name = "MountainFoothillGrass",
		Size = Vector3.new(baseRadius * 1.65, height * 0.24, baseRadius * 1.55),
		CFrame = cf * CFrame.new(0, height * 0.12, 0),
		Color = COLOR_CITY_GRASS_BASE,
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "MountainMidSlateMass",
		Size = Vector3.new(baseRadius * 1.25, height * 0.52, baseRadius * 1.15),
		CFrame = cf * CFrame.new(0, height * 0.42, 0) * CFrame.Angles(0, math.rad(18), 0),
		Color = Color3.fromRGB(82, 90, 102),
		Material = Enum.Material.Slate,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	for w = 1, 4 do
		local wAng = math.rad((w - 1) * 90 + 25)
		createWedge({
			Name = "MountainRidgeWedge_" .. tostring(w),
			Size = Vector3.new(baseRadius * 0.85, height * 0.78, baseRadius * 0.72),
			CFrame = cf * CFrame.Angles(0, wAng, 0) * CFrame.new(0, height * 0.39, -baseRadius * 0.48),
			Color = Color3.fromRGB(96, 104, 118),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = model,
		})
	end
	createWedge({
		Name = "MountainSummitPeakA",
		Size = Vector3.new(baseRadius * 0.62, height * 0.42, baseRadius * 0.58),
		CFrame = cf * CFrame.new(0, height * 0.79, -baseRadius * 0.12),
		Color = Color3.fromRGB(142, 150, 164),
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = model,
	})
	createWedge({
		Name = "MountainSummitPeakB",
		Size = Vector3.new(baseRadius * 0.58, height * 0.38, baseRadius * 0.54),
		CFrame = cf * CFrame.new(0, height * 0.76, baseRadius * 0.14) * CFrame.Angles(0, math.pi, 0),
		Color = Color3.fromRGB(154, 162, 176),
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = model,
	})

	-- Clinging Pine Trees on Lower Mountain Slopes
	buildCanyonPineTree(
		model,
		"SlopePine_A",
		(cf * CFrame.new(baseRadius * 0.48, height * 0.22, -baseRadius * 0.32)).Position,
		1.55,
		yawDeg + 20
	)
	buildCanyonPineTree(
		model,
		"SlopePine_B",
		(cf * CFrame.new(-baseRadius * 0.45, height * 0.22, baseRadius * 0.35)).Position,
		1.45,
		yawDeg - 35
	)

	model.PrimaryPart = foothill
	model.Parent = parent
end

local function buildCosmicEclipseRift(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "CosmicEclipseSingularityRift"

	-- EXACT COORDINATE ABOVE DRAGON BALL COMBAT WORLD: Vector3.new(1372, 245, 0)
	-- Oriented facing West (-X) toward the Lobby and tilted downward ~14 degrees so both Lobby players (1,372 studs away)
	-- and DragonBall combat players right underneath see the full 3D Cosmic Eclipse & Accretion Gyro-Rings!
	local riftCenter = Vector3.new(1700, 275, 0)
	local riftCF = CFrame.lookAt(riftCenter, Vector3.new(0, -90, 0))

	-- 1. Absolute Void Black-Hole Sphere (Shape = Ball, Size = 145x145x145, Color = (4, 3, 10))
	local singularitySphere = createPart({
		Name = "EclipseSingularitySphere",
		Size = Vector3.new(145, 145, 145),
		CFrame = riftCF,
		Color = Color3.fromRGB(4, 3, 10),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Ball,
		Parent = model,
	})

	-- Crisp 36-Segment Eclipse Corona Halo tightly framing the 145-stud Black Hole Sphere (Diameter = 154 studs)
	local coronaSegs = 36
	local coronaRadius = 76.5
	local coronaSegLen = (2 * math.pi * coronaRadius) / coronaSegs + 1.2
	for i = 1, coronaSegs do
		local ang = (i - 1) * ((math.pi * 2) / coronaSegs)
		local posOff = Vector3.new(math.cos(ang) * coronaRadius, math.sin(ang) * coronaRadius, 0)
		local tangent = Vector3.new(-math.sin(ang), math.cos(ang), 0)
		local segWorldPos = (riftCF * CFrame.new(posOff)).Position
		local segLookPos = (riftCF * CFrame.new(posOff + tangent)).Position

		createPart({
			Name = "EclipseCoronaHalo_" .. tostring(i),
			Size = Vector3.new(3.8, 3.8, coronaSegLen),
			CFrame = CFrame.lookAt(segWorldPos, segLookPos),
			Color = if i % 2 == 0 then Color3.fromRGB(255, 232, 168) else Color3.fromRGB(118, 224, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- 2. 3 Intersecting 3D Accretion Gyro-Rings (Diameters: 230, 310, 390 studs; 40 tapered segments per ring!)
	local gyroRings = {
		{
			Diameter = 230.0,
			Segs = 40,
			Rot = CFrame.Angles(math.rad(22), math.rad(-16), math.rad(12)),
			ColA = Color3.fromRGB(255, 224, 142),
			ColB = Color3.fromRGB(82, 218, 255),
			Thick = Vector3.new(3.6, 1.4, 1),
		},
		{
			Diameter = 310.0,
			Segs = 40,
			Rot = CFrame.Angles(math.rad(-34), math.rad(24), math.rad(-28)),
			ColA = Color3.fromRGB(82, 218, 255),
			ColB = Color3.fromRGB(168, 86, 255),
			Thick = Vector3.new(4.4, 1.6, 1),
		},
		{
			Diameter = 390.0,
			Segs = 44,
			Rot = CFrame.Angles(math.rad(16), math.rad(32), math.rad(42)),
			ColA = Color3.fromRGB(178, 88, 255),
			ColB = Color3.fromRGB(255, 196, 118),
			Thick = Vector3.new(5.2, 1.8, 1),
		},
	}

	for rIdx, gr in ipairs(gyroRings) do
		local ringPlaneCF = riftCF * gr.Rot
		local radius = gr.Diameter * 0.5
		local segLen = (2 * math.pi * radius) / gr.Segs + 1.4
		for s = 1, gr.Segs do
			local ang = (s - 1) * ((math.pi * 2) / gr.Segs)
			local t = 0.5 + 0.5 * math.sin(ang * 2)
			local segColor = gr.ColA:Lerp(gr.ColB, t)
			local localPos = Vector3.new(math.cos(ang) * radius, math.sin(ang) * radius, 0)
			local localTan = Vector3.new(-math.sin(ang), math.cos(ang), 0)
			local wPos = (ringPlaneCF * CFrame.new(localPos)).Position
			local wLook = (ringPlaneCF * CFrame.new(localPos + localTan)).Position

			createPart({
				Name = string.format("AccretionGyroRing_%d_%d", rIdx, s),
				Size = Vector3.new(gr.Thick.X, gr.Thick.Y, segLen),
				CFrame = CFrame.lookAt(wPos, wLook),
				Color = segColor,
				Material = Enum.Material.Neon,
				Transparency = 0.08,
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	end

	-- 3. 6 Curved Cosmic Energy Silk Ribbons using Beams (CurveSize0/1 & smooth end fade)
	for b = 1, 6 do
		local bAng = (b - 1) * (math.pi / 3)
		local att0 = Instance.new("Attachment")
		att0.Name = "SilkStart_" .. tostring(b)
		att0.Position = Vector3.new(math.cos(bAng) * 195, math.sin(bAng) * 195, -25)
		att0.Orientation = Vector3.new(0, 45, b * 60)
		att0.Parent = singularitySphere

		local att1 = Instance.new("Attachment")
		att1.Name = "SilkEnd_" .. tostring(b)
		att1.Position = Vector3.new(math.cos(bAng + 2.1) * 74, math.sin(bAng + 2.1) * 74, 15)
		att1.Orientation = Vector3.new(0, -45, b * 60 + 90)
		att1.Parent = singularitySphere

		local silkBeam = Instance.new("Beam")
		silkBeam.Name = "CosmicSilkRibbon_" .. tostring(b)
		silkBeam.Attachment0 = att0
		silkBeam.Attachment1 = att1
		silkBeam.FaceCamera = true
		silkBeam.LightEmission = 1
		silkBeam.Segments = 28
		silkBeam.CurveSize0 = 95 * (if b % 2 == 0 then 1 else -1)
		silkBeam.CurveSize1 = -75 * (if b % 2 == 0 then 1 else -1)
		silkBeam.Width0 = 14.0
		silkBeam.Width1 = 5.0
		silkBeam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(168, 86, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(72, 220, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 228, 156)),
		})
		silkBeam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.25, 0.32),
			NumberSequenceKeypoint.new(0.75, 0.25),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		silkBeam.Parent = singularitySphere
	end

	-- 4. Orbiting Meteorite & Ancient Stone Fragments spiraling between the DragonBall World below and the Eclipse Singularity
	for m = 1, 22 do
		local t = (m - 1) / 21
		local orbitAng = t * math.pi * 4.0
		local orbitR = 55 + t * 135
		local mx = 1700 + math.cos(orbitAng) * (orbitR * 0.55)
		local my = 88 + t * 182
		local mz = math.sin(orbitAng) * orbitR
		local mSize = Vector3.new(7 + (m % 4) * 3, 5 + (m % 3) * 2.5, 6 + (m % 3) * 3)
		local mCF = CFrame.new(mx, my, mz) * CFrame.Angles(math.rad(m * 29), math.rad(m * 47), math.rad(m * 19))

		createPart({
			Name = "OrbitingMeteorFragment_" .. tostring(m),
			Size = mSize,
			CFrame = mCF,
			Color = if m % 2 == 0 then Color3.fromRGB(58, 64, 78) else Color3.fromRGB(44, 48, 62),
			Material = Enum.Material.Slate,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		if m % 3 == 0 then
			createPart({
				Name = "MeteorStarlightVein_" .. tostring(m),
				Size = Vector3.new(mSize.X + 0.5, 0.7, mSize.Z + 0.5),
				CFrame = mCF,
				Color = if m % 2 == 0 then Color3.fromRGB(82, 218, 255) else Color3.fromRGB(255, 218, 128),
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	end

	model.PrimaryPart = singularitySphere
	model.Parent = parent
end

local function buildEmeraldMoatAndRiverBasin(parent: Instance)
	local moatFolder = Instance.new("Folder")
	moatFolder.Name = "EmeraldMoatAndRiverBasin"
	moatFolder.Parent = parent

	local waterColor = Color3.fromRGB(36, 192, 218)
	local bedColor = Color3.fromRGB(56, 64, 74)
	local bankColor = Color3.fromRGB(82, 88, 98)

	-- 1. North, South, West, East Moat Channels (Width 42 studs, Water Y = 1.05, Bed Y = -4.0)
	local moatChannels = {
		{ Name = "NorthMoat", Pos = Vector3.new(0, 1.05, -368), Sz = Vector3.new(778, 0.6, 42), BedPos = Vector3.new(0, -3.8, -368), BedSz = Vector3.new(778, 2.0, 42) },
		{ Name = "SouthMoat", Pos = Vector3.new(0, 1.05, 368), Sz = Vector3.new(778, 0.6, 42), BedPos = Vector3.new(0, -3.8, 368), BedSz = Vector3.new(778, 2.0, 42) },
		{ Name = "WestMoat", Pos = Vector3.new(-368, 1.05, 0), Sz = Vector3.new(42, 0.6, 694), BedPos = Vector3.new(-368, -3.8, 0), BedSz = Vector3.new(42, 2.0, 694) },
		{ Name = "EastMoat_NorthHalf", Pos = Vector3.new(368, 1.05, -200), Sz = Vector3.new(42, 0.6, 294), BedPos = Vector3.new(368, -3.8, -200), BedSz = Vector3.new(42, 2.0, 294) },
		{ Name = "EastMoat_SouthHalf", Pos = Vector3.new(368, 1.05, 200), Sz = Vector3.new(42, 0.6, 294), BedPos = Vector3.new(368, -3.8, 200), BedSz = Vector3.new(42, 2.0, 294) },
	}

	for _, ch in ipairs(moatChannels) do
		createPart({
			Name = ch.Name .. "_Bed",
			Size = ch.BedSz,
			Position = ch.BedPos,
			Color = bedColor,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = moatFolder,
		})
		createPart({
			Name = ch.Name .. "_Water",
			Size = ch.Sz,
			Position = ch.Pos,
			Color = waterColor,
			Material = Enum.Material.Glass,
			Transparency = 0.20,
			CanCollide = false,
			CastShadow = false,
			Parent = moatFolder,
		})
	end

	-- Riverbanks along the moat edges (Inner edge at ~347, Outer edge at ~389)
	local banks = {
		{ Pos = Vector3.new(0, 1.2, -347), Sz = Vector3.new(740, 2.4, 2.4) },
		{ Pos = Vector3.new(0, 1.2, -389), Sz = Vector3.new(778, 2.4, 2.4) },
		{ Pos = Vector3.new(0, 1.2, 347), Sz = Vector3.new(740, 2.4, 2.4) },
		{ Pos = Vector3.new(0, 1.2, 389), Sz = Vector3.new(778, 2.4, 2.4) },
		{ Pos = Vector3.new(-347, 1.2, 0), Sz = Vector3.new(2.4, 2.4, 694) },
		{ Pos = Vector3.new(-389, 1.2, 0), Sz = Vector3.new(2.4, 2.4, 778) },
		{ Pos = Vector3.new(347, 1.2, -200), Sz = Vector3.new(2.4, 2.4, 294) },
		{ Pos = Vector3.new(389, 1.2, -200), Sz = Vector3.new(2.4, 2.4, 294) },
		{ Pos = Vector3.new(347, 1.2, 200), Sz = Vector3.new(2.4, 2.4, 294) },
		{ Pos = Vector3.new(389, 1.2, 200), Sz = Vector3.new(2.4, 2.4, 294) },
	}
	for bIdx, bk in ipairs(banks) do
		createPart({
			Name = "MoatBank_" .. tostring(bIdx),
			Size = bk.Sz,
			Position = bk.Pos,
			Color = bankColor,
			Material = Enum.Material.Cobblestone,
			CanCollide = true,
			CastShadow = true,
			Parent = moatFolder,
		})
	end

	-- 2. 4 Reinforced Concrete Viaduct Bridges (Width 24, Deck Y = 2.3) across the Moat
	local bridgeConfigs = {
		{ Name = "NorthCausewayBridge", Pos = Vector3.new(0, 2.3, -368), Sz = Vector3.new(24, 0.6, 50), Axis = "Z" },
		{ Name = "SouthCausewayBridge", Pos = Vector3.new(0, 2.3, 368), Sz = Vector3.new(24, 0.6, 50), Axis = "Z" },
		{ Name = "WestCausewayBridge", Pos = Vector3.new(-368, 2.3, 0), Sz = Vector3.new(50, 0.6, 24), Axis = "X" },
		{ Name = "EastCausewayBridge", Pos = Vector3.new(368, 2.3, 0), Sz = Vector3.new(50, 0.6, 26), Axis = "X" },
	}

	for _, br in ipairs(bridgeConfigs) do
		createPart({
			Name = br.Name .. "_Deck",
			Size = br.Sz,
			Position = br.Pos,
			Color = Color3.fromRGB(152, 158, 170),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			CastShadow = true,
			Parent = moatFolder,
		})
		createPart({
			Name = br.Name .. "_Road",
			Size = Vector3.new(
				if br.Axis == "Z" then br.Sz.X - 3 else br.Sz.X,
				0.12,
				if br.Axis == "Z" then br.Sz.Z else br.Sz.Z - 3
			),
			Position = br.Pos + Vector3.new(0, 0.35, 0),
			Color = COLOR_PATH_STONE,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = moatFolder,
		})
		if br.Axis == "Z" then
			for _, side in ipairs({ -1, 1 }) do
				createPart({
					Name = br.Name .. "_Parapet_" .. tostring(side),
					Size = Vector3.new(1.4, 3.2, br.Sz.Z),
					Position = br.Pos + Vector3.new(side * (br.Sz.X * 0.5 - 0.7), 1.6, 0),
					Color = COLOR_CITY_METAL_DARK,
					Material = Enum.Material.Metal,
					CanCollide = true,
					Parent = moatFolder,
				})
				createPart({
					Name = br.Name .. "_ParapetLight_" .. tostring(side),
					Size = Vector3.new(0.4, 0.4, br.Sz.Z - 2),
					Position = br.Pos + Vector3.new(side * (br.Sz.X * 0.5 - 0.7), 3.3, 0),
					Color = Color3.fromRGB(64, 218, 255),
					Material = Enum.Material.Neon,
					CanCollide = false,
					Parent = moatFolder,
				})
			end
		else
			for _, side in ipairs({ -1, 1 }) do
				createPart({
					Name = br.Name .. "_Parapet_" .. tostring(side),
					Size = Vector3.new(br.Sz.X, 3.2, 1.4),
					Position = br.Pos + Vector3.new(0, 1.6, side * (br.Sz.Z * 0.5 - 0.7)),
					Color = COLOR_CITY_METAL_DARK,
					Material = Enum.Material.Metal,
					CanCollide = true,
					Parent = moatFolder,
				})
				createPart({
					Name = br.Name .. "_ParapetLight_" .. tostring(side),
					Size = Vector3.new(br.Sz.X - 2, 0.4, 0.4),
					Position = br.Pos + Vector3.new(0, 3.3, side * (br.Sz.Z * 0.5 - 0.7)),
					Color = Color3.fromRGB(64, 218, 255),
					Material = Enum.Material.Neon,
					CanCollide = false,
					Parent = moatFolder,
				})
			end
		end
		for pierIdx = -1, 1, 2 do
			local pOffset = if br.Axis == "Z" then Vector3.new(0, -2.5, pierIdx * 15) else Vector3.new(pierIdx * 15, -2.5, 0)
			createPart({
				Name = br.Name .. "_Pier_" .. tostring(pierIdx),
				Size = if br.Axis == "Z" then Vector3.new(6, 6, 4) else Vector3.new(4, 6, 6),
				Position = br.Pos + pOffset,
				Color = Color3.fromRGB(116, 122, 134),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = moatFolder,
			})
		end
	end
end

local function buildOuterNaturalHillsForestsAndMountains(parent: Instance)
	local envFolder = Instance.new("Folder")
	envFolder.Name = "BastionWallsNaturalMountainsAndEclipseSky"
	envFolder.Parent = parent

	-- 1. 4 Grand Corner Watch-Citadels (95 studs tall) & 4 Colossal Bastion Walls (±342 studs, 66 studs tall)
	buildGrandCornerCitadel(envFolder, "CornerCitadel_NW", Vector3.new(-342, 2, -342), Vector3.new(0, 2, 0))
	buildGrandCornerCitadel(envFolder, "CornerCitadel_NE", Vector3.new(342, 2, -342), Vector3.new(0, 2, 0))
	buildGrandCornerCitadel(envFolder, "CornerCitadel_SW", Vector3.new(-342, 2, 342), Vector3.new(0, 2, 0))
	buildGrandCornerCitadel(envFolder, "CornerCitadel_SE", Vector3.new(342, 2, 342), Vector3.new(0, 2, 0))

	buildGrandMetropolisBastionWall(
		envFolder,
		"MetropolisBastionWall_North",
		Vector3.new(-322, 2, -342),
		Vector3.new(322, 2, -342),
		Vector3.new(0, 0, -1),
		"NORTHERN SECTOR // HIGHLAND WALL",
		false
	)
	buildGrandMetropolisBastionWall(
		envFolder,
		"MetropolisBastionWall_South",
		Vector3.new(322, 2, 342),
		Vector3.new(-322, 2, 342),
		Vector3.new(0, 0, 1),
		"SOUTHERN SECTOR // VALLEY WALL",
		false
	)
	buildGrandMetropolisBastionWall(
		envFolder,
		"MetropolisBastionWall_West",
		Vector3.new(-342, 2, 322),
		Vector3.new(-342, 2, -322),
		Vector3.new(-1, 0, 0),
		"WESTERN SECTOR // FOREST WALL",
		false
	)
	buildGrandMetropolisBastionWall(
		envFolder,
		"MetropolisBastionWall_East",
		Vector3.new(342, 2, -322),
		Vector3.new(342, 2, 322),
		Vector3.new(1, 0, 0),
		"EASTERN GATE // ECLIPSE RIFT VISTA",
		true
	)

	-- 2. Protective Transparent Energy Shield Dome (Radius 355 studs, Parabolic Apex Y = 280)
	buildGrandMetropolisShieldDome(envFolder)

	-- 3. Emerald Moat & River Basin encircling the walls with 4 Causeway Bridges
	buildEmeraldMoatAndRiverBasin(envFolder)

	-- 4. Natural Rolling Green Hills, Streams/Lakes & Dense Forest outside all 4 walls (±360..±820 studs)
	local meadowStrips = {
		{ Name = "OuterMeadow_North", Pos = Vector3.new(0, 0.2, -590), Sz = Vector3.new(1640, 3.2, 460) },
		{ Name = "OuterMeadow_South", Pos = Vector3.new(0, 0.2, 590), Sz = Vector3.new(1640, 3.2, 460) },
		{ Name = "OuterMeadow_West", Pos = Vector3.new(-590, 0.2, 0), Sz = Vector3.new(460, 3.2, 720) },
		{ Name = "OuterMeadow_East", Pos = Vector3.new(590, 0.2, 0), Sz = Vector3.new(460, 3.2, 720) },
	}
	for _, ms in ipairs(meadowStrips) do
		createPart({
			Name = ms.Name,
			Size = ms.Sz,
			Position = ms.Pos,
			Color = COLOR_CITY_GRASS_BASE,
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CastShadow = false,
			Parent = envFolder,
		})
	end

	-- Rolling Green Hills
	local hillSpecs = {
		{ Pos = Vector3.new(-220, 2, -455), Sz = Vector3.new(165, 18, 125) },
		{ Pos = Vector3.new(220, 2, -455), Sz = Vector3.new(165, 20, 125) },
		{ Pos = Vector3.new(0, 2, -485), Sz = Vector3.new(190, 22, 130) },
		{ Pos = Vector3.new(-220, 2, 455), Sz = Vector3.new(165, 18, 125) },
		{ Pos = Vector3.new(220, 2, 455), Sz = Vector3.new(165, 20, 125) },
		{ Pos = Vector3.new(0, 2, 485), Sz = Vector3.new(190, 22, 130) },
		{ Pos = Vector3.new(-465, 2, -190), Sz = Vector3.new(130, 20, 175) },
		{ Pos = Vector3.new(-465, 2, 190), Sz = Vector3.new(130, 18, 175) },
		{ Pos = Vector3.new(465, 2, -185), Sz = Vector3.new(135, 18, 155) },
		{ Pos = Vector3.new(465, 2, 185), Sz = Vector3.new(135, 18, 155) },
	}
	for idx, hs in ipairs(hillSpecs) do
		createPart({
			Name = "RollingGreenHill_" .. tostring(idx),
			Size = hs.Sz,
			Position = hs.Pos + Vector3.new(0, hs.Sz.Y * 0.42, 0),
			Color = if idx % 2 == 0 then COLOR_CITY_GRASS_MOUND else COLOR_CITY_GRASS_TIP,
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CastShadow = true,
			Parent = envFolder,
		})
	end

	-- 124+ Dense Forest Tree Clusters (Pines, Ancient Hardwoods & Forest Rocks) surrounding the entire perimeter
	local outerTreeOffsets: { Vector3 } = {}
	-- North Sector (33 clusters)
	for ix = -6, 6 do
		if ix ~= 0 then
			table.insert(outerTreeOffsets, Vector3.new(ix * 52 + (ix % 3) * 6, 2, -425 - math.abs(ix) * 14))
			table.insert(outerTreeOffsets, Vector3.new(ix * 48 - (ix % 2) * 8, 2, -535 - math.abs(ix) * 12))
		end
	end
	for ix = -4, 4 do
		table.insert(outerTreeOffsets, Vector3.new(ix * 64, 2, -635))
	end
	-- South Sector (33 clusters)
	for ix = -6, 6 do
		if ix ~= 0 then
			table.insert(outerTreeOffsets, Vector3.new(ix * 52 - (ix % 3) * 6, 2, 425 + math.abs(ix) * 14))
			table.insert(outerTreeOffsets, Vector3.new(ix * 48 + (ix % 2) * 8, 2, 535 + math.abs(ix) * 12))
		end
	end
	for ix = -4, 4 do
		table.insert(outerTreeOffsets, Vector3.new(ix * 64, 2, 635))
	end
	-- West Sector (33 clusters)
	for iz = -6, 6 do
		if iz ~= 0 then
			table.insert(outerTreeOffsets, Vector3.new(-425 - math.abs(iz) * 14, 2, iz * 52 + (iz % 3) * 6))
			table.insert(outerTreeOffsets, Vector3.new(-535 - math.abs(iz) * 12, 2, iz * 48 - (iz % 2) * 8))
		end
	end
	for iz = -4, 4 do
		table.insert(outerTreeOffsets, Vector3.new(-635, 2, iz * 64))
	end
	-- East Sector Flanks (28 clusters, leaving Z = -95..95 vista gap open toward DragonBall)
	for _, zSign in ipairs({ -1, 1 }) do
		for step = 1, 7 do
			local zPos = zSign * (115 + step * 42)
			table.insert(outerTreeOffsets, Vector3.new(435 + step * 18, 2, zPos))
			table.insert(outerTreeOffsets, Vector3.new(535 + step * 14, 2, zPos + zSign * 16))
		end
	end

	for tIdx, tPos in ipairs(outerTreeOffsets) do
		if tIdx % 2 == 0 then
			buildCanyonPineTree(
				envFolder,
				"DenseForestPine_" .. tostring(tIdx),
				tPos,
				1.45 + (tIdx % 4) * 0.1,
				tIdx * 37
			)
		else
			buildDetailedLayeredTree(
				envFolder,
				"DenseForestAncient_" .. tostring(tIdx),
				tPos,
				1.40 + (tIdx % 3) * 0.1,
				tIdx * 29,
				tIdx % 3 == 0
			)
		end
		if tIdx % 3 == 1 then
			createPart({
				Name = "ForestMossBoulder_" .. tostring(tIdx),
				Size = Vector3.new(8 + (tIdx % 4), 3.5, 7 + (tIdx % 3)),
				Position = tPos + Vector3.new(4, 1.5, -3),
				Color = Color3.fromRGB(72, 82, 70),
				Material = Enum.Material.Slate,
				CanCollide = false,
				CastShadow = true,
				Parent = envFolder,
			})
		end
	end

	-- Clear Natural River/Lake in the East Valley Vista Corridor (between Lobby East Wall and DragonBall)
	createPart({
		Name = "EastValleyLakeWater",
		Size = Vector3.new(260, 0.6, 118),
		Position = Vector3.new(515, 2.05, 0),
		Color = Color3.fromRGB(64, 184, 224),
		Material = Enum.Material.Glass,
		Transparency = 0.28,
		CanCollide = false,
		CastShadow = false,
		Parent = envFolder,
	})

	-- 5. Layered Mountain Ranges (95..230 studs tall) surrounding the horizon, with an East Valley Vista Gap (Z = -85..85)
	local mountainRange = {
		-- Northern Mountain Range
		{ Pos = Vector3.new(-520, 2, -680), R = 145, H = 195, Yaw = 15 },
		{ Pos = Vector3.new(-260, 2, -710), R = 155, H = 220, Yaw = -22 },
		{ Pos = Vector3.new(0, 2, -730), R = 165, H = 230, Yaw = 12 },
		{ Pos = Vector3.new(260, 2, -710), R = 155, H = 210, Yaw = 28 },
		{ Pos = Vector3.new(520, 2, -680), R = 145, H = 190, Yaw = -18 },
		-- Southern Mountain Range
		{ Pos = Vector3.new(-520, 2, 680), R = 145, H = 190, Yaw = -25 },
		{ Pos = Vector3.new(-260, 2, 710), R = 155, H = 215, Yaw = 18 },
		{ Pos = Vector3.new(0, 2, 730), R = 165, H = 225, Yaw = -14 },
		{ Pos = Vector3.new(260, 2, 710), R = 155, H = 205, Yaw = -32 },
		{ Pos = Vector3.new(520, 2, 680), R = 145, H = 185, Yaw = 22 },
		-- Western Mountain Range
		{ Pos = Vector3.new(-720, 2, -360), R = 150, H = 205, Yaw = 34 },
		{ Pos = Vector3.new(-740, 2, 0), R = 165, H = 228, Yaw = -16 },
		{ Pos = Vector3.new(-720, 2, 360), R = 150, H = 200, Yaw = 24 },
		-- Eastern Mountain Range framing the Valley Vista Gap (leaves Z = -110..110 open toward DragonBall & Cosmic Eclipse Rift!)
		{ Pos = Vector3.new(690, 2, -265), R = 145, H = 185, Yaw = -20 },
		{ Pos = Vector3.new(720, 2, -490), R = 155, H = 215, Yaw = 16 },
		{ Pos = Vector3.new(690, 2, 265), R = 145, H = 185, Yaw = 20 },
		{ Pos = Vector3.new(720, 2, 490), R = 155, H = 215, Yaw = -16 },
	}
	for mIdx, mp in ipairs(mountainRange) do
		buildLayeredMountainPeak(envFolder, "HorizonMountainPeak_" .. tostring(mIdx), mp.Pos, mp.R, mp.H, mp.Yaw)
	end

	-- 6. SINGLE COLOSSAL COSMIC ECLIPSE SINGULARITY RIFT directly above the DragonBall Combat World at (1372, 245, 0)!
	buildCosmicEclipseRift(envFolder)
end

-- ============================================================================
-- 4 GRAND METROPOLIS STATION LANDMARKS (N: (0,2,-46), E: (84,2,0), W: (-84,2,0), S: (0,2,84))
-- ============================================================================
local function buildTacticalRiftDeploymentGate(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "TacticalRiftDeploymentGate"

	-- Grand Multiverse Stargate Plaza behind DragonBallPortal (0, 2, -46) at Z = -58..-76
	local pad = createPart({
		Name = "DeploymentAlloyApron",
		Size = Vector3.new(46, 0.55, 16),
		Position = Vector3.new(0, 2.275, -64),
		Color = COLOR_CITY_GRANITE_MID,
		Material = Enum.Material.Granite,
		CastShadow = true,
		Parent = model,
	})

	for _, sx in ipairs({ -1, 1 }) do
		local wingCF = CFrame.new(sx * 16.5, 2.0, -64.0) * CFrame.Angles(0, math.rad(-sx * 16), 0)
		createPart({
			Name = "EmitterWingBase_" .. tostring(sx),
			Size = Vector3.new(7.4, 4.2, 8.2),
			CFrame = wingCF * CFrame.new(0, 2.1, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		createWedge({
			Name = "StabilizerClawArm_" .. tostring(sx),
			Size = Vector3.new(4.2, 18.0, 6.2),
			CFrame = wingCF * CFrame.new(0, 12.5, 0) * CFrame.Angles(0, 0, math.rad(-sx * 14)),
			Color = COLOR_CITY_METAL_SILVER,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		local coil = createPart({
			Name = "RiftProjectorCoil_" .. tostring(sx),
			Size = Vector3.new(1.4, 15.0, 2.8),
			CFrame = wingCF * CFrame.new(-sx * 1.6, 12.0, 0) * CFrame.Angles(0, 0, math.rad(-sx * 14)),
			Color = Color3.fromRGB(56, 212, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(72, 212, 255)
		pl.Brightness = 1.2
		pl.Range = 26
		pl.Shadows = false
		pl.Parent = coil

		-- Flanking Hologram Control Console
		local consoleCF = CFrame.new(sx * 13.5, 2.0, -56.0) * CFrame.Angles(0, math.rad(-sx * 24), 0)
		createPart({
			Name = "ConsolePedestal_" .. tostring(sx),
			Size = Vector3.new(3.0, 2.6, 2.2),
			CFrame = consoleCF * CFrame.new(0, 1.3, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "ConsoleHoloDisplay_" .. tostring(sx),
			Size = Vector3.new(2.8, 1.5, 0.16),
			CFrame = consoleCF * CFrame.new(0, 3.1, -0.3) * CFrame.Angles(math.rad(-26), 0, 0),
			Color = Color3.fromRGB(64, 218, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	attachArchitecturalSignBox(
		model,
		"RiftGateHeaderSign",
		CFrame.new(0, 22.8, -64.0),
		Vector3.new(24.0, 2.8, 0.85),
		"MULTIVERSE TELEPORT GATE",
		COLOR_CITY_METAL_DARK,
		Color3.fromRGB(56, 208, 255)
	)

	model.PrimaryPart = pad
	model.Parent = parent
end

local function buildOutpostHeavyArmoryForge(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "OutpostHeavyArmoryForge"

	-- Modern Aegis Tech-Forge Pavilion flanking ForgeAnvil (84, 2, 0) at X = 98..116, facing West (-X)
	-- Uses a sleek open twin-wing design so looking East (+X) up into the sky preserves a clear view of the Cosmic Eclipse Rift!
	local labCF = CFrame.lookAt(Vector3.new(105, 2.0, 0), Vector3.new(84, 2.0, 0))

	local deck = createPart({
		Name = "ArmoryFloorDeck",
		Size = Vector3.new(38, 0.7, 20),
		CFrame = labCF * CFrame.new(0, 0.35, 0),
		Color = COLOR_CITY_GRANITE_MID,
		Material = Enum.Material.Granite,
		CastShadow = true,
		Parent = model,
	})

	-- Twin Side Reactor & Weapon Showcase Wings (leaving the center sky vista open toward the Cosmic Eclipse Rift!)
	for _, sx in ipairs({ -1, 1 }) do
		createPart({
			Name = "ForgeWingPylon_" .. tostring(sx),
			Size = Vector3.new(8.5, 14.0, 9.0),
			CFrame = labCF * CFrame.new(sx * 14.0, 7.35, 2.0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		local plasmaCore = createPart({
			Name = "FusionFurnaceCore_" .. tostring(sx),
			Size = Vector3.new(8.2, 4.2, 4.2),
			CFrame = labCF * CFrame.new(sx * 14.0, 7.5, -3.2) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 136, 42),
			Material = Enum.Material.Neon,
			Transparency = 0.12,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		local forgeLight = Instance.new("PointLight")
		forgeLight.Color = Color3.fromRGB(255, 154, 68)
		forgeLight.Brightness = 1.2
		forgeLight.Range = 24
		forgeLight.Shadows = false
		forgeLight.Parent = plasmaCore
	end

	-- Hydraulic Alloy Power-Anvil + Mechanical Forging Arm in Center-Front
	createPart({
		Name = "HydraulicAnvilBase",
		Size = Vector3.new(6.2, 2.2, 4.2),
		CFrame = labCF * CFrame.new(0, 1.8, -2.5),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "HydraulicAnvilTop",
		Size = Vector3.new(6.8, 1.4, 2.8),
		CFrame = labCF * CFrame.new(0, 3.6, -2.5),
		Color = COLOR_CITY_METAL_SILVER,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "RoboticForgeArmBase",
		Size = Vector3.new(2.4, 5.0, 2.4),
		CFrame = labCF * CFrame.new(0, 3.2, 2.2),
		Color = Color3.fromRGB(242, 184, 48),
		Material = Enum.Material.Metal,
		CanCollide = false,
		CastShadow = true,
		Parent = model,
	})
	attachArchitecturalSignBox(
		model,
		"ForgeHeaderSign",
		labCF * CFrame.new(0, 12.6, 4.2),
		Vector3.new(22.0, 2.6, 0.8),
		"AEGIS TECH-FORGE LAB",
		COLOR_CITY_METAL_DARK,
		Color3.fromRGB(255, 138, 48)
	)

	model.PrimaryPart = deck
	model.Parent = parent
end

local function buildShieldCoreCrystalMineBunker(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "ShieldCoreCrystalMineBunker"

	-- Grand Subterranean Crystal Mine Transit Terminal behind MiningPortal (-84, 2, 0) at X = -98..-120
	local hubCF = CFrame.lookAt(Vector3.new(-106, 2.0, 0), Vector3.new(-84, 2.0, 0))

	local rockCore = createPart({
		Name = "CanyonMineCliffMass",
		Size = Vector3.new(44, 26, 20),
		CFrame = hubCF * CFrame.new(0, 13.0, 4.0),
		Color = COLOR_CITY_CONCRETE_SLATE,
		Material = Enum.Material.Slate,
		CastShadow = true,
		Parent = model,
	})
	for _, sx in ipairs({ -1, 1 }) do
		createWedge({
			Name = "CanyonMineCrag_" .. tostring(sx),
			Size = Vector3.new(16, 24, 18),
			CFrame = hubCF * CFrame.new(sx * 20.0, 12.0, 2.0) * CFrame.Angles(0, math.rad(sx * 22), 0),
			Color = Color3.fromRGB(64, 72, 84),
			Material = Enum.Material.Basalt,
			Parent = model,
		})
		createPart({
			Name = "BunkerConcretePylon_" .. tostring(sx),
			Size = Vector3.new(4.6, 17.5, 5.6),
			CFrame = hubCF * CFrame.new(sx * 9.6, 8.75, -5.0),
			Color = COLOR_CITY_CURB_CONCRETE,
			Material = Enum.Material.Concrete,
			CastShadow = true,
			Parent = model,
		})
	end

	createPart({
		Name = "BunkerHeaderBeam",
		Size = Vector3.new(26.0, 3.8, 6.0),
		CFrame = hubCF * CFrame.new(0, 18.0, -5.0),
		Color = COLOR_CITY_METAL_DARK,
		Material = Enum.Material.Metal,
		CastShadow = true,
		Parent = model,
	})
	attachArchitecturalSignBox(
		model,
		"MineHubSign",
		hubCF * CFrame.new(0, 18.1, -8.2),
		Vector3.new(22.0, 2.5, 0.7),
		"CRYSTAL MINE TRANSIT",
		COLOR_CITY_METAL_DARK,
		Color3.fromRGB(82, 224, 255)
	)

	local tunnelVoid = createPart({
		Name = "MineTunnelVoid",
		Size = Vector3.new(14.8, 15.0, 2.0),
		CFrame = hubCF * CFrame.new(0, 7.5, -4.2),
		Color = Color3.fromRGB(12, 16, 24),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	local tunnelPL = Instance.new("PointLight")
	tunnelPL.Color = Color3.fromRGB(92, 218, 255)
	tunnelPL.Brightness = 1.25
	tunnelPL.Range = 26
	tunnelPL.Shadows = false
	tunnelPL.Parent = tunnelVoid

	-- Steel Mine Rails & Armored Ore Cars loaded with Geo-Crystals
	for _, rx in ipairs({ -2.2, 2.2 }) do
		createPart({
			Name = "MineSteelRail_" .. tostring(rx),
			Size = Vector3.new(0.4, 0.3, 15.0),
			CFrame = hubCF * CFrame.new(rx, 0.2, -9.8),
			Color = COLOR_CITY_METAL_SILVER,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end
	local crystalCols = {
		Color3.fromRGB(72, 224, 255),
		Color3.fromRGB(168, 108, 255),
		Color3.fromRGB(82, 238, 188),
	}
	for idx, sx in ipairs({ -1, 1 }) do
		local carCF = hubCF * CFrame.new(sx * 13.5, 0, -8.0) * CFrame.Angles(0, math.rad(-sx * 16), 0)
		createPart({
			Name = "OreTransitCar_" .. tostring(idx),
			Size = Vector3.new(4.6, 2.8, 6.2),
			CFrame = carCF * CFrame.new(0, 1.7, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		for c = 1, 3 do
			local cCol = crystalCols[((idx + c) % #crystalCols) + 1]
			local shardCF = carCF
				* CFrame.new((c - 2) * 1.1, 3.4, (c % 2 - 0.5) * 1.2)
				* CFrame.Angles(math.rad(c * 12 - 18), math.rad(c * 28), math.rad((c - 2) * 15))
			createPart({
				Name = string.format("ShieldCrystalShard_%d_%d", idx, c),
				Size = Vector3.new(1.4, 3.2, 1.4),
				CFrame = shardCF,
				Color = cCol,
				Material = Enum.Material.Neon,
				Transparency = 0.12,
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	end

	model.PrimaryPart = rockCore
	model.Parent = parent
end

local function buildBastionCombatTrialGate(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "BastionCombatTrialGate"

	-- Grand Vanguard Trial Colosseum Stadium Gate behind TrialPortal (0, 2, 84) at Z = 98..118
	local arenaCF = CFrame.lookAt(Vector3.new(0, 2.0, 106), Vector3.new(0, 2.0, 84))

	local podium = createPart({
		Name = "TrialBunkerPodium",
		Size = Vector3.new(46, 1.6, 18),
		CFrame = arenaCF * CFrame.new(0, 0.8, 0),
		Color = COLOR_CITY_GRANITE_MID,
		Material = Enum.Material.Granite,
		CastShadow = true,
		Parent = model,
	})

	-- Twin Sweeping Armored Steel Arches + Header Sign
	local archRadius = 16.0
	local archCenter = arenaCF * CFrame.new(0, 13.0, 0)
	local segs = 9
	for i = 1, segs do
		local t = (i - 0.5) / segs
		local ang = math.pi * t
		local ax = -math.cos(ang) * archRadius
		local ay = math.sin(ang) * archRadius
		for _, zOff in ipairs({ -2.6, 2.6 }) do
			local segPos = (archCenter * CFrame.new(ax, ay, zOff)).Position
			local tangent = (archCenter * CFrame.Angles(0, 0, ang)).UpVector
			createPart({
				Name = string.format("TrialSteelArch_%d_%d", i, zOff),
				Size = Vector3.new(2.8, 5.8, 2.4),
				CFrame = CFrame.lookAt(segPos, segPos + tangent),
				Color = if zOff < 0 then Color3.fromRGB(232, 238, 246) else COLOR_CITY_METAL_DARK,
				Material = Enum.Material.Metal,
				CanCollide = false,
				CastShadow = true,
				Parent = model,
			})
		end
	end

	attachArchitecturalSignBox(
		model,
		"TrialGateHeader",
		arenaCF * CFrame.new(0, 21.5, -4.6),
		Vector3.new(25.0, 2.8, 0.9),
		"VANGUARD TRIAL COLOSSEUM",
		COLOR_CITY_METAL_DARK,
		Color3.fromRGB(68, 196, 255)
	)

	-- Twin Colossal Alloy Greatsword Monuments + Hunter Corps Banners
	for _, sx in ipairs({ -1, 1 }) do
		local pylonCF = arenaCF * CFrame.new(sx * 18.0, 0, -5.0)
		createPart({
			Name = "SwordMonumentBase_" .. tostring(sx),
			Size = Vector3.new(4.8, 3.6, 4.8),
			CFrame = pylonCF * CFrame.new(0, 1.8, 0),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "ColossalGreatswordBlade_" .. tostring(sx),
			Size = Vector3.new(2.4, 17.5, 0.95),
			CFrame = pylonCF * CFrame.new(0, 12.0, 0),
			Color = COLOR_CITY_METAL_SILVER,
			Material = Enum.Material.Metal,
			CastShadow = true,
			Parent = model,
		})
		createWedge({
			Name = "GreatswordTip_" .. tostring(sx),
			Size = Vector3.new(0.95, 4.0, 2.4),
			CFrame = pylonCF * CFrame.new(0, 22.8, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color = COLOR_CITY_METAL_SILVER,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
		createPart({
			Name = "GreatswordEnergyCore_" .. tostring(sx),
			Size = Vector3.new(0.65, 15.0, 1.1),
			CFrame = pylonCF * CFrame.new(0, 11.8, 0),
			Color = Color3.fromRGB(68, 196, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	local arenaVeil = createPart({
		Name = "TrialEnergyGate",
		Size = Vector3.new(19.0, 17.0, 0.45),
		CFrame = arenaCF * CFrame.new(0, 10.0, 0),
		Color = Color3.fromRGB(68, 196, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.46,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	local arenaLight = Instance.new("PointLight")
	arenaLight.Color = Color3.fromRGB(82, 204, 255)
	arenaLight.Brightness = 1.2
	arenaLight.Range = 28
	arenaLight.Shadows = false
	arenaLight.Parent = arenaVeil

	model.PrimaryPart = podium
	model.Parent = parent
end

-- ============================================================================
-- LOBBY BUILDER (GRAND 680x680 BASTION METROPOLIS, MOUNTAINS & ECLIPSE RIFT - THEME VERSION 6)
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

	-- Auto-purge all old Lobby children when LobbyThemeVersion ~= 7
	if realLobby:GetAttribute("LobbyThemeVersion") ~= 7 then
		for _, child in ipairs(realLobby:GetChildren()) do
			child:Destroy()
		end
		realLobby:SetAttribute("LobbyThemeVersion", 7)
	end

	-- Defensive cleanup of any deprecated legacy Lobby station rings
	local deprecatedStations = {
		"SpawnRingBlue",
		"SpawnRingYellow",
		"EvolutionAltar",
		"PotentialTransferAltar",
		"CraftTable",
		"RaidPortal",
	}
	for _, oldName in ipairs(deprecatedStations) do
		local oldInst = realLobby:FindFirstChild(oldName)
		if oldInst then
			oldInst:Destroy()
		end
	end

	if not realLobby:FindFirstChild("Floor") then
		local floorFolder = Instance.new("Folder")
		floorFolder.Name = "Floor"
		floorFolder.Parent = realLobby

		-- 1. 680x680 Grand Metropolis Urban Foundation (X = -340..340, Z = -340..340, top walkable surface at Y = 2.0)
		createPart({
			Name = "MetropolisSubFoundation",
			Size = Vector3.new(696, 3.6, 696),
			Position = Vector3.new(0, -0.1, 0),
			Color = COLOR_CITY_CONCRETE_SLATE,
			Material = Enum.Material.Concrete,
			CastShadow = false,
			Parent = floorFolder,
		})
		createPart({
			Name = "MetropolisMainPavementSlab",
			Size = Vector3.new(680, 4.0, 680),
			Position = Vector3.new(0, 0.0, 0),
			Color = COLOR_CITY_PAVEMENT_MAIN,
			Material = Enum.Material.Pavement,
			CastShadow = false,
			Parent = floorFolder,
		})

		-- 2. Grand Central Plaza (Radius 0..78) with Multi-Layered Granite & Brushed-Metal Emblem Medallion
		createPart({
			Name = "GrandPlazaOuterRing",
			Size = Vector3.new(0.18, 132, 132),
			CFrame = CFrame.new(0, 2.02, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLOR_CITY_GRANITE_MID,
			Material = Enum.Material.Granite,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = floorFolder,
		})
		createPart({
			Name = "GrandPlazaMainDeck",
			Size = Vector3.new(0.22, 102, 102),
			CFrame = CFrame.new(0, 2.04, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLOR_CITY_GRANITE_LIGHT,
			Material = Enum.Material.Granite,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = floorFolder,
		})
		createPart({
			Name = "GrandPlazaArmorRing",
			Size = Vector3.new(0.24, 54, 54),
			CFrame = CFrame.new(0, 2.06, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = floorFolder,
		})
		createPart({
			Name = "GrandPlazaInnerConcrete",
			Size = Vector3.new(0.26, 49.6, 49.6),
			CFrame = CFrame.new(0, 2.07, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLOR_CITY_PAVEMENT_MAIN,
			Material = Enum.Material.Pavement,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = floorFolder,
		})
		createPart({
			Name = "DefenseCorpsEmblemOuter",
			Size = Vector3.new(0.28, 20.0, 20.0),
			CFrame = CFrame.new(0, 2.09, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLOR_CITY_METAL_DARK,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = floorFolder,
		})
		createPart({
			Name = "DefenseCorpsEmblemCore",
			Size = Vector3.new(0.30, 15.2, 15.2),
			CFrame = CFrame.new(0, 2.10, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLOR_CITY_GRANITE_MID,
			Material = Enum.Material.Granite,
			CanCollide = false,
			CastShadow = false,
			Shape = Enum.PartType.Cylinder,
			Parent = floorFolder,
		})
		for r = 1, 4 do
			createPart({
				Name = "PlazaExpansionJoint_" .. tostring(r),
				Size = Vector3.new(0.30, 0.06, 98.0),
				CFrame = CFrame.new(0, 2.13, 0) * CFrame.Angles(0, math.rad((r - 1) * 45), 0),
				Color = COLOR_CITY_METAL_DARK,
				Material = Enum.Material.Metal,
				CanCollide = false,
				CastShadow = false,
				Parent = floorFolder,
			})
		end

		-- 3. 4 Grand 30-Stud Wide Urban Avenues with Beveled Curbs, Lane Markings & Metal Drain Grates
		buildTacticalOutpostRoad(
			floorFolder,
			"GrandAvenue_North",
			Vector3.new(0, 2, -32),
			Vector3.new(0, 2, -328),
			30,
			Color3.fromRGB(56, 208, 255)
		)
		buildTacticalOutpostRoad(
			floorFolder,
			"GrandAvenue_East",
			Vector3.new(32, 2, 0),
			Vector3.new(328, 2, 0),
			30,
			Color3.fromRGB(255, 138, 48)
		)
		buildTacticalOutpostRoad(
			floorFolder,
			"GrandAvenue_West",
			Vector3.new(-32, 2, 0),
			Vector3.new(-328, 2, 0),
			30,
			Color3.fromRGB(76, 214, 196)
		)
		buildTacticalOutpostRoad(
			floorFolder,
			"GrandAvenue_South",
			Vector3.new(0, 2, 32),
			Vector3.new(0, 2, 328),
			30,
			Color3.fromRGB(68, 186, 255)
		)

		local scenery = Instance.new("Folder")
		scenery.Name = "Scenery"
		scenery.Parent = floorFolder

		-- 4. 4 Quadrant Terraced Green Parks (Sloped LeafyGrass mounds, streams, steel bridges, 28 polyhedral trees & 196 3D Wedge grass clusters)
		buildCanyonForestQuadrant(scenery, "UrbanPark_NW", -1, -1, false)
		buildCanyonForestQuadrant(scenery, "UrbanPark_NE", 1, -1, true)
		buildCanyonForestQuadrant(scenery, "UrbanPark_SW", -1, 1, false)
		buildCanyonForestQuadrant(scenery, "UrbanPark_SE", 1, 1, false)

		-- 5. 4 Core Metropolis Station Landmarks
		buildTacticalRiftDeploymentGate(scenery)
		buildOutpostHeavyArmoryForge(scenery)
		buildShieldCoreCrystalMineBunker(scenery)
		buildBastionCombatTrialGate(scenery)

		-- 6. Tall Urban Streetlights & Sidewalk Trees along the 4 Grand 30-Stud Avenues
		local streetlights = {
			{ Pos = Vector3.new(-17.5, 2, -38), Look = Vector3.new(0, 2, -38), Col = Color3.fromRGB(56, 208, 255) },
			{ Pos = Vector3.new(17.5, 2, -38), Look = Vector3.new(0, 2, -38), Col = Color3.fromRGB(56, 208, 255) },
			{ Pos = Vector3.new(-17.5, 2, -128), Look = Vector3.new(0, 2, -128), Col = Color3.fromRGB(56, 208, 255) },
			{ Pos = Vector3.new(17.5, 2, -128), Look = Vector3.new(0, 2, -128), Col = Color3.fromRGB(56, 208, 255) },
			{ Pos = Vector3.new(-17.5, 2, -218), Look = Vector3.new(0, 2, -218), Col = Color3.fromRGB(56, 208, 255) },
			{ Pos = Vector3.new(17.5, 2, -218), Look = Vector3.new(0, 2, -218), Col = Color3.fromRGB(56, 208, 255) },
			{ Pos = Vector3.new(54, 2, -17.5), Look = Vector3.new(54, 2, 0), Col = Color3.fromRGB(255, 138, 48) },
			{ Pos = Vector3.new(54, 2, 17.5), Look = Vector3.new(54, 2, 0), Col = Color3.fromRGB(255, 138, 48) },
			{ Pos = Vector3.new(168, 2, -17.5), Look = Vector3.new(168, 2, 0), Col = Color3.fromRGB(255, 138, 48) },
			{ Pos = Vector3.new(168, 2, 17.5), Look = Vector3.new(168, 2, 0), Col = Color3.fromRGB(255, 138, 48) },
			{ Pos = Vector3.new(-54, 2, -17.5), Look = Vector3.new(-54, 2, 0), Col = Color3.fromRGB(76, 214, 196) },
			{ Pos = Vector3.new(-54, 2, 17.5), Look = Vector3.new(-54, 2, 0), Col = Color3.fromRGB(76, 214, 196) },
			{ Pos = Vector3.new(-17.5, 2, 54), Look = Vector3.new(0, 2, 54), Col = Color3.fromRGB(68, 186, 255) },
			{ Pos = Vector3.new(17.5, 2, 54), Look = Vector3.new(0, 2, 54), Col = Color3.fromRGB(68, 186, 255) },
		}
		for idx, sl in ipairs(streetlights) do
			buildMilitaryStreetlight(scenery, "UrbanStreetlight_" .. tostring(idx), sl.Pos, sl.Look, sl.Col)
		end

		-- 7. 20 COLOSSAL MODERN SKYSCRAPERS & URBAN BLOCKS (46..74 studs wide, 38..54 studs deep, 6..14 floors = 75..175 studs tall!)
		-- Layered in Inner Ring (Radius 150..195, 6..9 floors) & Outer Skyline Ring (Radius 225..295, 10..14 floors),
		-- keeping the East Vista Corridor (Z = -95..95, +X) open toward the DragonBall Cosmic Eclipse Singularity Rift!
		local grandSkyscrapers: {
			{
				Name: string,
				Pos: Vector3,
				Size: Vector3,
				Look: Vector3,
				Floors: number,
				Brand: string,
				Accent: Color3,
			}
		} = {
			-- Inner Ring Urban Blocks (6..9 floors, 48..58 studs wide)
			{
				Name = "AegisDefenseHQ_NW",
				Pos = Vector3.new(-165, 2, -165),
				Size = Vector3.new(56, 1, 44),
				Look = Vector3.new(0, 2, 0),
				Floors = 8,
				Brand = "AEGIS DEFENSE HQ",
				Accent = Color3.fromRGB(56, 188, 255),
			},
			{
				Name = "ShibuyaGrandPlaza_NE",
				Pos = Vector3.new(165, 2, -165),
				Size = Vector3.new(54, 1, 42),
				Look = Vector3.new(0, 2, 0),
				Floors = 7,
				Brand = "ICHIRAKU & CAFE",
				Accent = Color3.fromRGB(248, 118, 56),
			},
			{
				Name = "CapsuleBiotechComplex_SW",
				Pos = Vector3.new(-165, 2, 165),
				Size = Vector3.new(56, 1, 44),
				Look = Vector3.new(0, 2, 0),
				Floors = 8,
				Brand = "CAPSULE BIOTECH",
				Accent = Color3.fromRGB(64, 212, 182),
			},
			{
				Name = "AkihabaraCyberMall_SE",
				Pos = Vector3.new(165, 2, 165),
				Size = Vector3.new(54, 1, 42),
				Look = Vector3.new(0, 2, 0),
				Floors = 7,
				Brand = "CYBER ARCADE",
				Accent = Color3.fromRGB(232, 86, 168),
			},
			{
				Name = "VanguardTechBlock_NNW",
				Pos = Vector3.new(-78, 2, -182),
				Size = Vector3.new(48, 1, 38),
				Look = Vector3.new(0, 2, -120),
				Floors = 6,
				Brand = "VANGUARD TECH",
				Accent = Color3.fromRGB(82, 174, 255),
			},
			{
				Name = "ShonenMediaTower_NNE",
				Pos = Vector3.new(78, 2, -182),
				Size = Vector3.new(48, 1, 38),
				Look = Vector3.new(0, 2, -120),
				Floors = 7,
				Brand = "SHONEN MEDIA",
				Accent = Color3.fromRGB(248, 182, 58),
			},
			{
				Name = "HunterGuildPlaza_SSW",
				Pos = Vector3.new(-78, 2, 182),
				Size = Vector3.new(48, 1, 38),
				Look = Vector3.new(0, 2, 120),
				Floors = 7,
				Brand = "HUNTER ASSOCIATION",
				Accent = Color3.fromRGB(68, 196, 255),
			},
			{
				Name = "NeoTokyoDiningBlock_SSE",
				Pos = Vector3.new(78, 2, 182),
				Size = Vector3.new(48, 1, 38),
				Look = Vector3.new(0, 2, 120),
				Floors = 6,
				Brand = "RAMEN & BOBA",
				Accent = Color3.fromRGB(242, 92, 68),
			},
			-- Outer Skyline Ring Colossal Skyscrapers (10..14 floors = 124..175 studs tall, 58..74 studs wide!)
			{
				Name = "MillenniumSkyTower_NW1",
				Pos = Vector3.new(-265, 2, -265),
				Size = Vector3.new(72, 1, 52),
				Look = Vector3.new(0, 2, 0),
				Floors = 14,
				Brand = "MILLENNIUM TOWER",
				Accent = Color3.fromRGB(56, 208, 255),
			},
			{
				Name = "ApexHorizonTower_NE1",
				Pos = Vector3.new(265, 2, -265),
				Size = Vector3.new(70, 1, 50),
				Look = Vector3.new(0, 2, 0),
				Floors = 13,
				Brand = "APEX HORIZON",
				Accent = Color3.fromRGB(255, 148, 56),
			},
			{
				Name = "AtlasFinancialTower_SW1",
				Pos = Vector3.new(-265, 2, 265),
				Size = Vector3.new(70, 1, 52),
				Look = Vector3.new(0, 2, 0),
				Floors = 13,
				Brand = "ATLAS CORP",
				Accent = Color3.fromRGB(72, 224, 196),
			},
			{
				Name = "ZenithStarlightTower_SE1",
				Pos = Vector3.new(265, 2, 265),
				Size = Vector3.new(72, 1, 52),
				Look = Vector3.new(0, 2, 0),
				Floors = 14,
				Brand = "ZENITH GROUP",
				Accent = Color3.fromRGB(238, 92, 174),
			},
			{
				Name = "NorthGateTwinTower_West",
				Pos = Vector3.new(-155, 2, -278),
				Size = Vector3.new(64, 1, 48),
				Look = Vector3.new(-60, 2, 0),
				Floors = 12,
				Brand = "CHRONO NEXUS W",
				Accent = Color3.fromRGB(68, 196, 255),
			},
			{
				Name = "NorthGateTwinTower_East",
				Pos = Vector3.new(155, 2, -278),
				Size = Vector3.new(64, 1, 48),
				Look = Vector3.new(60, 2, 0),
				Floors = 12,
				Brand = "CHRONO NEXUS E",
				Accent = Color3.fromRGB(68, 196, 255),
			},
			{
				Name = "SouthGateTwinTower_West",
				Pos = Vector3.new(-155, 2, 278),
				Size = Vector3.new(64, 1, 48),
				Look = Vector3.new(-60, 2, 0),
				Floors = 11,
				Brand = "VALKYRIE TOWER W",
				Accent = Color3.fromRGB(168, 108, 255),
			},
			{
				Name = "SouthGateTwinTower_East",
				Pos = Vector3.new(155, 2, 278),
				Size = Vector3.new(64, 1, 48),
				Look = Vector3.new(60, 2, 0),
				Floors = 11,
				Brand = "VALKYRIE TOWER E",
				Accent = Color3.fromRGB(168, 108, 255),
			},
			{
				Name = "WestBastionSkyscraper_NW",
				Pos = Vector3.new(-276, 2, -142),
				Size = Vector3.new(62, 1, 46),
				Look = Vector3.new(0, 2, -80),
				Floors = 11,
				Brand = "GEO ENERGY CORP",
				Accent = Color3.fromRGB(72, 218, 224),
			},
			{
				Name = "WestBastionSkyscraper_SW",
				Pos = Vector3.new(-276, 2, 142),
				Size = Vector3.new(62, 1, 46),
				Look = Vector3.new(0, 2, 80),
				Floors = 11,
				Brand = "ASTRA TELECOM",
				Accent = Color3.fromRGB(92, 178, 255),
			},
			{
				Name = "EastVistaSkyscraper_NE",
				Pos = Vector3.new(274, 2, -148),
				Size = Vector3.new(60, 1, 46),
				Look = Vector3.new(0, 2, -80),
				Floors = 10,
				Brand = "SOLARIS ARMORY",
				Accent = Color3.fromRGB(255, 148, 52),
			},
			{
				Name = "EastVistaSkyscraper_SE",
				Pos = Vector3.new(274, 2, 148),
				Size = Vector3.new(60, 1, 46),
				Look = Vector3.new(0, 2, 80),
				Floors = 10,
				Brand = "ORION DYNAMICS",
				Accent = Color3.fromRGB(248, 192, 64),
			},
		}
		for idx, b in ipairs(grandSkyscrapers) do
			buildGrandModernSkyscraperAndBlock(
				scenery,
				b.Name,
				b.Pos,
				b.Size,
				b.Look,
				b.Floors,
				b.Brand,
				b.Accent,
				idx
			)
		end

		-- Elevated Glass-and-Steel Skybridges connecting Twin High-Rise Towers
		buildElevatedSkybridge(
			scenery,
			"Skybridge_NW_Sector",
			Vector3.new(-265, 68, -265),
			Vector3.new(-155, 68, -278),
			68,
			Color3.fromRGB(56, 208, 255)
		)
		buildElevatedSkybridge(
			scenery,
			"Skybridge_NE_Sector",
			Vector3.new(265, 68, -265),
			Vector3.new(155, 68, -278),
			68,
			Color3.fromRGB(255, 148, 56)
		)
		buildElevatedSkybridge(
			scenery,
			"Skybridge_SW_Sector",
			Vector3.new(-265, 68, 265),
			Vector3.new(-155, 68, 278),
			68,
			Color3.fromRGB(72, 224, 196)
		)
		buildElevatedSkybridge(
			scenery,
			"Skybridge_SE_Sector",
			Vector3.new(265, 68, 265),
			Vector3.new(155, 68, 278),
			68,
			Color3.fromRGB(238, 92, 174)
		)

		-- 8. Boulevard Trees lining the Grand Avenues & Outer Plazas
		local boulevardTrees = {
			{ Pos = Vector3.new(-26, 2, -165), Scale = 1.25, Yaw = 18, Gold = false },
			{ Pos = Vector3.new(26, 2, -165), Scale = 1.25, Yaw = -24, Gold = true },
			{ Pos = Vector3.new(-26, 2, -245), Scale = 1.32, Yaw = 35, Gold = true },
			{ Pos = Vector3.new(26, 2, -245), Scale = 1.32, Yaw = -28, Gold = false },
			{ Pos = Vector3.new(-26, 2, 165), Scale = 1.25, Yaw = 22, Gold = true },
			{ Pos = Vector3.new(26, 2, 165), Scale = 1.25, Yaw = -18, Gold = false },
			{ Pos = Vector3.new(-26, 2, 245), Scale = 1.32, Yaw = -32, Gold = false },
			{ Pos = Vector3.new(26, 2, 245), Scale = 1.32, Yaw = 28, Gold = true },
			{ Pos = Vector3.new(195, 2, -28), Scale = 1.28, Yaw = 16, Gold = false },
			{ Pos = Vector3.new(195, 2, 28), Scale = 1.28, Yaw = -22, Gold = true },
			{ Pos = Vector3.new(-195, 2, -28), Scale = 1.28, Yaw = 25, Gold = true },
			{ Pos = Vector3.new(-195, 2, 28), Scale = 1.28, Yaw = -19, Gold = false },
		}
		for idx, bt in ipairs(boulevardTrees) do
			buildDetailedLayeredTree(scenery, "BoulevardTree_" .. tostring(idx), bt.Pos, bt.Scale, bt.Yaw, bt.Gold)
		end

		-- 9. Grand Bastion Walls, Protective Dome, Natural Rolling Hills, Forests, Mountains & Cosmic Eclipse Singularity Rift at (1372, 245, 0)
		buildOuterNaturalHillsForestsAndMountains(scenery)
	end

	-- Keep SpawnLocation at exact (0, 2.3, 0), flush & invisible over the central Defense Corps Emblem
	if not realLobby:FindFirstChild("SpawnLocation") then
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "SpawnLocation"
		spawn.Size = Vector3.new(10, 0.5, 10)
		spawn.Position = Vector3.new(0, 2.3, 0)
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.CanCollide = false
		spawn.Transparency = 1
		spawn.Parent = realLobby
	end

	-- (A) NORTH: World Teleport Ring (MUST remain at exact (0, 2, -46) for Client Tutorial Beam!)
	if not realLobby:FindFirstChild("DragonBallPortal") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "DragonBallPortal",
			Position = Vector3.new(0, 2, -46),
			Diameter = 14,
			RingColor = Color3.fromRGB(56, 208, 255),
			Title = "WORLD TELEPORT",
			Subtitle = "TRAVEL TO ANIME MAPS",
			ActionText = "Open World Teleport",
			StationType = "Teleport",
			ExtraAttributes = { WorldId = "DragonBall", TargetWorldId = "DragonBall" },
		})
	end

	-- (B) EAST: Blacksmith Forge Ring at (84, 2, 0)
	if not realLobby:FindFirstChild("ForgeAnvil") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "ForgeAnvil",
			Position = Vector3.new(84, 2, 0),
			Diameter = 13,
			RingColor = Color3.fromRGB(255, 138, 48),
			Title = "BLACKSMITH FORGE",
			Subtitle = "CRAFT & ENHANCE +10",
			ActionText = "Open Forge",
			StationType = "Forge",
		})
	end

	-- (C) WEST: Crystal Mine Portal Ring at (-84, 2, 0)
	if not realLobby:FindFirstChild("MiningPortal") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "MiningPortal",
			Position = Vector3.new(-84, 2, 0),
			Diameter = 13,
			RingColor = Color3.fromRGB(76, 214, 196),
			Title = "CRYSTAL MINE",
			Subtitle = "TELEPORT TO ORE CAVERNS",
			ActionText = "Teleport Mine",
			StationType = "Mine",
			ExtraAttributes = { WorldId = "MiningZone", TargetWorldId = "MiningZone" },
		})
	end

	-- (D) SOUTH: Trial Colosseum Portal Ring at (0, 2, 84)
	if not realLobby:FindFirstChild("TrialPortal") then
		createGlowingGroundRing({
			Parent = realLobby,
			Name = "TrialPortal",
			Position = Vector3.new(0, 2, 84),
			Diameter = 13,
			RingColor = Color3.fromRGB(68, 186, 255),
			Title = "TRIAL COLOSSEUM",
			Subtitle = "25M ENDLESS TOWER",
			ActionText = "Enter Trial",
			StationType = "Trial",
		})
	end

	-- Hunter Honor Command Holo-Boards in NE Plaza Edge (Front faces oriented cleanly toward (0, Y, 0))
	local lbFolder = realLobby:FindFirstChild("Leaderboards")
	if not lbFolder then
		local folder = Instance.new("Folder")
		folder.Name = "Leaderboards"
		folder.Parent = realLobby
		lbFolder = folder
	end
	local realLbFolder = lbFolder :: Instance

	createLeaderboardStand(
		realLbFolder,
		"TopPower",
		"TOP SQUAD POWER",
		Vector3.new(26, 8.0, -48),
		Vector3.new(0, 8.0, 0),
		Color3.fromRGB(248, 188, 56)
	)
	createLeaderboardStand(
		realLbFolder,
		"TopPlaytime",
		"TOP PLAYTIME",
		Vector3.new(39, 8.4, -39),
		Vector3.new(0, 8.4, 0),
		Color3.fromRGB(238, 86, 112)
	)
	createLeaderboardStand(
		realLbFolder,
		"TopTrial",
		"TOP TRIAL WAVES",
		Vector3.new(48, 8.0, -26),
		Vector3.new(0, 8.0, 0),
		Color3.fromRGB(56, 196, 255)
	)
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

	if worldId == "DragonBall" then
		DragonBallWorldBuilder.Build(realWorld)
		return
	end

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
			Position = Vector3.new(0, 0, 1455),
			Color = Color3.fromRGB(98, 108, 126),
			Parent = mineFloorGroup,
		})

		-- Side grass-capped canyon cliffs & glowing crystal lanterns
		for z = 1345, 1565, 44 do
			buildTieredCliff(mineFloorGroup, "MineCliff_W_" .. tostring(z), Vector3.new(-62, 2, z), 22, 34, 18, 6)
			buildTieredCliff(mineFloorGroup, "MineCliff_E_" .. tostring(z), Vector3.new(62, 2, z), 22, 34, 18, -6)
		end

		buildPavedPathSegment(mineFloorGroup, "MineCenterAvenue", Vector3.new(0, 2, 1334), Vector3.new(0, 2, 1565), 10, 2.0)

		createGlowingGroundRing({
			Parent = mineFloorGroup,
			Name = "ReturnLobbyPortal",
			Position = Vector3.new(0, 2, 1334),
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
			Position = Vector3.new(20, 2, 1352),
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

	if Workspace:GetAttribute("WorldLayoutVersion") ~= 7 then
		for _, folderName in ipairs({ "Lobby", "DragonBall", "OnePiece", "JujutsuKaisen", "MiningZone", "DungeonArenas" }) do
			local oldFolder = Workspace:FindFirstChild(folderName)
			if oldFolder then
				oldFolder:Destroy()
			end
		end
		Workspace:SetAttribute("WorldLayoutVersion", 7)
	end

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
