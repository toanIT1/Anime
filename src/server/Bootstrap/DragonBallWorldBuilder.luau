--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local DragonBallWorldBuilder = {}

local CENTER_X = 1700
local CENTER_Z = 0

local T1_Y = 2.0 -- Valley Floor (Spawn Y = 5)
local T2_Y = 14.0 -- Saiyan Battlefield Plateau (Player Y = 17)
local T3_Y = 28.0 -- Sacred Karin Terrace (Player Y = 31)
local T4_Y = 44.0 -- Tenkaichi Boss Summit (Boss Y = 47)
local CHASM_FLOOR_Y = -12.0

local COLOR_TEXT_STROKE = Color3.fromRGB(12, 15, 24)
local COLOR_SANDSTONE_TOP = Color3.fromRGB(238, 178, 86)
local COLOR_SANDSTONE_MID = Color3.fromRGB(214, 148, 66)
local COLOR_SANDSTONE_DARK = Color3.fromRGB(186, 122, 52)
local COLOR_SANDSTONE_DEEP = Color3.fromRGB(154, 96, 42)
local COLOR_COBBLE_PATH = Color3.fromRGB(224, 192, 134)
local COLOR_COBBLE_CURB = Color3.fromRGB(178, 122, 62)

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
	wedge.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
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
	gui.Size = UDim2.fromOffset(180, 52)
	gui.StudsOffsetWorldSpace = worldOffset
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDist or 85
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

	attachFloatingLabel(beamAnchor, spec.Title, spec.Subtitle, spec.RingColor, Vector3.new(0, 3.2, 0), 75)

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

local function buildCobblestonePath(parent: Instance, name: string, p1: Vector3, p2: Vector3, width: number, groundY: number)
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
		Name = name .. "_CobbleRoad",
		Size = Vector3.new(width, 0.14, length),
		CFrame = baseCF,
		Color = COLOR_COBBLE_PATH,
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		CastShadow = false,
		Parent = parent,
	})

	local curbOffset = width * 0.5 + 0.55
	for _, side in ipairs({ -1, 1 }) do
		local curbPos = mid + right * (side * curbOffset) + Vector3.new(0, 0.10, 0)
		createPart({
			Name = string.format("%s_Curb_%d", name, side),
			Size = Vector3.new(1.1, 0.22, length + 0.8),
			CFrame = CFrame.lookAt(curbPos, curbPos + dir),
			Color = COLOR_COBBLE_CURB,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function addDamageSmokeAndFire(targetPart: BasePart, scale: number, withFire: boolean)
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(28, 30, 36)
	smoke.Opacity = 0.48
	smoke.RiseVelocity = 11 * scale
	smoke.Size = 13 * scale
	smoke.Parent = targetPart

	if withFire then
		local fire = Instance.new("Fire")
		fire.Color = Color3.fromRGB(255, 138, 36)
		fire.SecondaryColor = Color3.fromRGB(255, 56, 24)
		fire.Heat = 15 * scale
		fire.Size = 16 * scale
		fire.Parent = targetPart
	end
end

-- ============================================================================
-- GRAND INTER-TIER STAIRWAYS & RAMPS (T1->T2, T2->T3, T3->T4 + 10 CHASM ESCAPES)
-- ============================================================================
local function buildTierTransitionStairway(
	parent: Instance,
	name: string,
	startX: number,
	endX: number,
	centerZ: number,
	lowY: number,
	highY: number,
	width: number,
	style: string
)
	local model = Instance.new("Model")
	model.Name = name

	local runLen = math.abs(endX - startX)
	local riseH = highY - lowY
	local midX = (startX + endX) * 0.5
	local midY = (lowY + highY) * 0.5

	-- Walkable ramp sloping UP toward +X (West -X tip at lowY, East +X back flush at highY):
	-- Looking West (-X -> forward = -Z points West!), +Z vertical face sits at +X (endX, highY)!
	local rampCF = CFrame.lookAt(Vector3.new(midX, midY, centerZ), Vector3.new(midX - 20, midY, centerZ))

	local slopeWedge = createWedge({
		Name = "MainWalkableRamp",
		Size = Vector3.new(width - 6, riseH + 0.2, runLen),
		CFrame = rampCF * CFrame.new(0, -0.1, 0),
		Color = if style == "Royal" then Color3.fromRGB(238, 224, 194) else COLOR_SANDSTONE_TOP,
		Material = if style == "Royal" then Enum.Material.Cobblestone else Enum.Material.Sandstone,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	-- Flanking Solid Stepped Stair Blocks on both sides of the smooth walkable center wedge
	local steps = 10
	local stepRun = runLen / steps
	for st = 1, steps do
		local frac = (st - 0.5) / steps
		local stepH = riseH * (st / steps)
		local zLocal = -runLen * 0.5 + frac * runLen
		local sCol = if style == "Royal"
			then (if st % 2 == 0 then Color3.fromRGB(232, 218, 186) else Color3.fromRGB(214, 198, 166))
			else (if st % 2 == 0 then COLOR_SANDSTONE_MID else COLOR_SANDSTONE_DARK)
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = string.format("GrandStairStep_%d_%d", st, side),
				Size = Vector3.new(4.2, stepH, stepRun + 0.8),
				CFrame = rampCF * CFrame.new(side * (width * 0.5 - 1.2), -riseH * 0.5 + stepH * 0.5, zLocal),
				Color = sCol,
				Material = Enum.Material.Cobblestone,
				CanCollide = true,
				CastShadow = true,
				Parent = model,
			})
		end
	end

	-- Parapet Railings & Decorative Tournament Pillars / Lamps along edges
	local railPostCount = 4
	for p = 1, railPostCount do
		local frac = (p - 0.5) / railPostCount
		local postX = startX + frac * runLen
		local postBaseY = lowY + frac * riseH
		for _, side in ipairs({ -1, 1 }) do
			local postZ = centerZ + side * (width * 0.5 + 1.4)
			createPart({
				Name = string.format("StairPillar_%d_%d", p, side),
				Size = Vector3.new(2.8, 7.5, 2.8),
				Position = Vector3.new(postX, postBaseY + 3.2, postZ),
				Color = if style == "Royal" then Color3.fromRGB(192, 48, 42) else COLOR_SANDSTONE_DEEP,
				Material = Enum.Material.Sandstone,
				CanCollide = true,
				Parent = model,
			})
			createPart({
				Name = string.format("StairLamp_%d_%d", p, side),
				Size = Vector3.new(1.8, 1.8, 1.8),
				Position = Vector3.new(postX, postBaseY + 7.6, postZ),
				Color = if style == "Royal" then Color3.fromRGB(255, 214, 64) else Color3.fromRGB(72, 224, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = model,
			})
			if style == "Royal" then
				-- Royal Flame Brazier & Tournament Flag Banners
				createPart({
					Name = string.format("RoyalFlagPole_%d_%d", p, side),
					Size = Vector3.new(0.6, 13.0, 0.6),
					Position = Vector3.new(postX, postBaseY + 12.0, postZ + side * 2.2),
					Color = Color3.fromRGB(72, 66, 58),
					Material = Enum.Material.Wood,
					CanCollide = true,
					Parent = model,
				})
				createPart({
					Name = string.format("RoyalFlagBanner_%d_%d", p, side),
					Size = Vector3.new(0.25, 5.2, 3.2),
					Position = Vector3.new(postX, postBaseY + 16.0, postZ + side * 2.2),
					Color = if (p + side) % 2 == 0 then Color3.fromRGB(235, 64, 52) else Color3.fromRGB(246, 198, 48),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					Parent = model,
				})
			end
		end
	end

	model.PrimaryPart = slopeWedge
	model.Parent = parent
end

local function buildStoneDragonPillar(parent: Instance, name: string, pos: Vector3)
	local model = Instance.new("Model")
	model.Name = name
	local pl = createPart({
		Name = "DragonPillarBase",
		Size = Vector3.new(7.5, 4.0, 7.5),
		Position = Vector3.new(pos.X, pos.Y + 2.0, pos.Z),
		Color = COLOR_SANDSTONE_DEEP,
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "DragonColumn",
		Size = Vector3.new(22.0, 4.8, 4.8),
		CFrame = CFrame.new(pos.X, pos.Y + 15.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(168, 162, 154),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	-- Carved Dragon Head Crest holding glowing Dragon Orb
	createPart({
		Name = "DragonHeadCrest",
		Size = Vector3.new(7.2, 4.2, 6.2),
		Position = Vector3.new(pos.X, pos.Y + 27.0, pos.Z),
		Color = Color3.fromRGB(72, 148, 86),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "DragonMouthOrb",
		Size = Vector3.new(3.8, 3.8, 3.8),
		Position = Vector3.new(pos.X - 3.6, pos.Y + 27.0, pos.Z),
		Color = Color3.fromRGB(255, 172, 42),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = model,
	})
	model.PrimaryPart = pl
	model.Parent = parent
end

local function buildAnchoredChasmEscapeRamp(
	parent: Instance,
	name: string,
	cliffEdgePos: Vector3,
	outDirXZ: Vector3,
	topY: number
)
	local model = Instance.new("Model")
	model.Name = name

	local riseH = topY - CHASM_FLOOR_Y
	local runLen = math.max(42, math.ceil(riseH * 2.15)) -- Slope ~ 24.9 deg (< 30 deg even from T4 Y=44!)
	local midY = (topY + CHASM_FLOOR_Y) * 0.5
	local dir = Vector3.new(outDirXZ.X, 0, outDirXZ.Z).Unit
	local midXZ = cliffEdgePos + dir * (runLen * 0.5)
	local midPos = Vector3.new(midXZ.X, midY, midXZ.Z)
	local rampCF = CFrame.lookAt(midPos, midPos + dir * 20)

	local rampWedge = createWedge({
		Name = "ChasmEscapeSlope",
		Size = Vector3.new(18, riseH + 0.2, runLen),
		CFrame = rampCF * CFrame.new(0, -0.1, 0),
		Color = COLOR_SANDSTONE_TOP,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	createPart({
		Name = "EscapeRampTopLanding",
		Size = Vector3.new(26, 1.4, 6),
		CFrame = rampCF * CFrame.new(0, riseH * 0.5 - 0.7, runLen * 0.5 + 2.8),
		Color = COLOR_SANDSTONE_TOP,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		Parent = model,
	})

	local stepCount = 10
	for st = 1, stepCount do
		local frac = (st - 0.5) / stepCount
		local zLocal = -runLen * 0.5 + frac * runLen
		local stepH = riseH * (st / stepCount)
		local sCol = if st % 2 == 0 then COLOR_SANDSTONE_MID else COLOR_SANDSTONE_DARK
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = string.format("EscapeStep_%d_%d", st, side),
				Size = Vector3.new(4.2, stepH, (runLen / stepCount) + 1.0),
				CFrame = rampCF * CFrame.new(side * 11.0, -riseH * 0.5 + stepH * 0.5, zLocal),
				Color = sCol,
				Material = Enum.Material.Sandstone,
				CanCollide = true,
				Parent = model,
			})
		end
	end

	for _, side in ipairs({ -1, 1 }) do
		local beaconBase = rampCF * CFrame.new(side * 13.8, -riseH * 0.5, -runLen * 0.5 - 1.5)
		createPart({
			Name = "EscapeBeaconStone_" .. tostring(side),
			Size = Vector3.new(3.4, 2.4, 3.4),
			CFrame = beaconBase * CFrame.new(0, 1.2, 0),
			Color = COLOR_SANDSTONE_DARK,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "EscapeBeaconCrystal_" .. tostring(side),
			Size = Vector3.new(1.8, 5.4, 1.8),
			CFrame = beaconBase * CFrame.new(0, 4.6, 0),
			Color = Color3.fromRGB(255, 204, 68),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
	end

	model.PrimaryPart = rampWedge
	model.Parent = parent
end

-- ============================================================================
-- SACRED KORIN TOWER (220+ STUDS), KAMI'S LOOKOUT & SEVEN DRAGON BALLS ALTAR
-- ============================================================================
local function buildToweringMesaSpire(parent: Instance, name: string, basePos: Vector3, baseWidth: number, height: number, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(basePos.X, basePos.Y, basePos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local tierSpecs = {
		{ ScaleW = 1.00, ScaleH = 0.20, YFrac = 0.10, Col = COLOR_SANDSTONE_DARK },
		{ ScaleW = 0.84, ScaleH = 0.19, YFrac = 0.29, Col = COLOR_SANDSTONE_MID },
		{ ScaleW = 0.68, ScaleH = 0.18, YFrac = 0.47, Col = COLOR_SANDSTONE_TOP },
		{ ScaleW = 0.52, ScaleH = 0.17, YFrac = 0.64, Col = COLOR_SANDSTONE_MID },
		{ ScaleW = 0.36, ScaleH = 0.16, YFrac = 0.80, Col = COLOR_SANDSTONE_TOP },
		{ ScaleW = 0.22, ScaleH = 0.14, YFrac = 0.94, Col = COLOR_SANDSTONE_DARK },
	}

	local primaryPart: BasePart? = nil
	for idx, tier in ipairs(tierSpecs) do
		local tW = baseWidth * tier.ScaleW
		local tH = height * tier.ScaleH
		local part = createPart({
			Name = "MesaTier_" .. tostring(idx),
			Size = Vector3.new(tW, tH, tW * 0.88),
			CFrame = cf * CFrame.new((idx % 2 - 0.5) * 2.5, height * tier.YFrac, ((idx + 1) % 2 - 0.5) * 2.0) * CFrame.Angles(0, math.rad(idx * 13), 0),
			Color = tier.Col,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
		if idx == 1 then
			primaryPart = part
		end
		createPart({
			Name = "MesaLedge_" .. tostring(idx),
			Size = Vector3.new(tW * 1.14, 1.8, tW * 0.98),
			CFrame = cf * CFrame.new(0, height * tier.YFrac + tH * 0.42, 0) * CFrame.Angles(0, math.rad(idx * 13), 0),
			Color = COLOR_SANDSTONE_DEEP,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = model,
		})
	end

	model.PrimaryPart = primaryPart
	model.Parent = parent
end

local function buildSandstoneMountainRidge(
	parent: Instance,
	name: string,
	ridgeSegments: { { Pos: Vector3, W: number, D: number, H: number, Yaw: number } }
)
	local model = Instance.new("Model")
	model.Name = name
	local firstPart: BasePart? = nil

	for idx, seg in ipairs(ridgeSegments) do
		local cf = CFrame.new(seg.Pos.X, seg.Pos.Y, seg.Pos.Z) * CFrame.Angles(0, math.rad(seg.Yaw), 0)
		local base = createPart({
			Name = "RidgeBaseCliff_" .. tostring(idx),
			Size = Vector3.new(seg.W, seg.H * 0.45, seg.D),
			CFrame = cf * CFrame.new(0, seg.H * 0.225, 0),
			Color = COLOR_SANDSTONE_DARK,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
		if not firstPart then
			firstPart = base
		end
		createPart({
			Name = "RidgeMidTier_" .. tostring(idx),
			Size = Vector3.new(seg.W * 0.78, seg.H * 0.34, seg.D * 0.78),
			CFrame = cf * CFrame.new(0, seg.H * 0.60, 0),
			Color = COLOR_SANDSTONE_MID,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "RidgePeakCrag_" .. tostring(idx),
			Size = Vector3.new(seg.W * 0.52, seg.H * 0.25, seg.D * 0.52),
			CFrame = cf * CFrame.new(0, seg.H * 0.88, 0),
			Color = COLOR_SANDSTONE_TOP,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
	end

	model.PrimaryPart = firstPart
	model.Parent = parent
end

local function buildKorinTower(parent: Instance, pos: Vector3)
	local model = Instance.new("Model")
	model.Name = "KorinSacredTower"

	local plinth = createPart({
		Name = "KorinPlinthBase",
		Size = Vector3.new(34, 4.0, 34),
		Position = Vector3.new(pos.X, pos.Y + 2.0, pos.Z),
		Color = Color3.fromRGB(214, 198, 168),
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "KorinPlinthStep",
		Size = Vector3.new(24, 5.0, 24),
		Position = Vector3.new(pos.X, pos.Y + 6.5, pos.Z),
		Color = Color3.fromRGB(232, 222, 202),
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		Parent = model,
	})

	-- Tall Ivory-White Shaft rising 200+ studs from T3 (Y=28 -> Y=230)
	createPart({
		Name = "KorinWhiteShaft",
		Size = Vector3.new(202.0, 12.0, 12.0),
		CFrame = CFrame.new(pos.X, pos.Y + 109.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 244, 238),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		CastShadow = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	for r = 1, 7 do
		local ringY = pos.Y + 28 + (r - 1) * 26
		createPart({
			Name = "KorinShaftBand_" .. tostring(r),
			Size = Vector3.new(2.2, 13.6, 13.6),
			CFrame = CFrame.new(pos.X, ringY, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if r % 2 == 0 then Color3.fromRGB(224, 158, 48) else Color3.fromRGB(185, 48, 42),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
	end

	local sanctuaryY = pos.Y + 206
	local deck = createPart({
		Name = "KorinObservationDeck",
		Size = Vector3.new(3.0, 38.0, 38.0),
		CFrame = CFrame.new(pos.X, sanctuaryY, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 244, 238),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		CastShadow = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	for p = 1, 8 do
		local ang = (p - 1) * ((math.pi * 2) / 8)
		local pPos = Vector3.new(pos.X + math.cos(ang) * 15.5, sanctuaryY + 8.0, pos.Z + math.sin(ang) * 15.5)
		createPart({
			Name = "KorinDeckPillar_" .. tostring(p),
			Size = Vector3.new(2.2, 13.0, 2.2),
			Position = pPos,
			Color = Color3.fromRGB(192, 52, 46),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
	end
	createPart({
		Name = "KorinCrownRoof",
		Size = Vector3.new(5.5, 40.0, 40.0),
		CFrame = CFrame.new(pos.X, sanctuaryY + 16.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(224, 158, 48),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	-- Power Pole Spire linking visually up toward Kami's Lookout!
	createPart({
		Name = "KorinPowerPoleLink",
		Size = Vector3.new(22.0, 1.8, 1.8),
		CFrame = CFrame.new(pos.X, sanctuaryY + 29.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(235, 48, 48),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	attachFloatingLabel(deck, "KORIN TOWER", "220 STUDS • SACRED SPIRE", Color3.fromRGB(255, 224, 118), Vector3.new(0, 16, 0), 160)

	model.PrimaryPart = plinth
	model.Parent = parent
end

local function buildKamisLookout(parent: Instance, centerPos: Vector3)
	local model = Instance.new("Model")
	model.Name = "KamisFloatingLookout"

	-- White & Gold Floating Sanctuary Bowl Base (92-stud diameter at Y ~ 270)
	local lowerCone = createPart({
		Name = "LookoutBowlBase",
		Size = Vector3.new(18.0, 56.0, 56.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y - 12.0, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 246, 250),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	local deck = createPart({
		Name = "LookoutMainDeck",
		Size = Vector3.new(4.0, 92.0, 92.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(248, 248, 252),
		Material = Enum.Material.Concrete,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	-- Golden Rim Border around Lookout Deck
	createPart({
		Name = "LookoutGoldTrim",
		Size = Vector3.new(2.2, 96.0, 96.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y - 0.6, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(238, 178, 56),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})

	-- 4 Signature Crimson-Gold Fin Wings projecting from the Floating Rim
	for f = 1, 4 do
		local fAng = (f - 1) * (math.pi * 0.5)
		local wingCF = CFrame.new(centerPos.X + math.cos(fAng) * 52, centerPos.Y - 2.0, centerPos.Z + math.sin(fAng) * 52)
			* CFrame.Angles(0, -fAng, 0)
		createPart({
			Name = "LookoutFinWing_" .. tostring(f),
			Size = Vector3.new(18, 5.0, 8.0),
			CFrame = wingCF,
			Color = Color3.fromRGB(214, 52, 48),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
	end

	-- Blue-White Sacred Courtyard Tile Inlay & Central Kami Palace Dome
	createPart({
		Name = "LookoutSacredTilePad",
		Size = Vector3.new(0.4, 62.0, 62.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y + 2.1, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(82, 168, 232),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "KamiPalaceBody",
		Size = Vector3.new(18.0, 26.0, 26.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y + 11.0, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(248, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "KamiPalaceRoof",
		Size = Vector3.new(28.0, 16.0, 28.0),
		Position = Vector3.new(centerPos.X, centerPos.Y + 21.0, centerPos.Z),
		Color = Color3.fromRGB(235, 198, 72),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = true,
		Parent = model,
	})
	-- Ornamental Topiary Trees around the Courtyard Rim
	for t = 1, 6 do
		local ang = (t - 1) * ((math.pi * 2) / 6)
		local tPos = Vector3.new(centerPos.X + math.cos(ang) * 35, centerPos.Y + 2.2, centerPos.Z + math.sin(ang) * 35)
		createPart({
			Name = "LookoutPlanter_" .. tostring(t),
			Size = Vector3.new(5.5, 2.2, 5.5),
			Position = tPos + Vector3.new(0, 1.1, 0),
			Color = Color3.fromRGB(218, 206, 184),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "LookoutTopiaryCanopy_" .. tostring(t),
			Size = Vector3.new(7.5, 7.5, 7.5),
			Position = tPos + Vector3.new(0, 5.5, 0),
			Color = Color3.fromRGB(62, 186, 82),
			Material = Enum.Material.LeafyGrass,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = model,
		})
	end
	attachFloatingLabel(deck, "KAMI'S LOOKOUT", "FLOATING SANCTUARY", Color3.fromRGB(255, 232, 128), Vector3.new(0, 28, 0), 220)

	model.PrimaryPart = lowerCone
	model.Parent = parent
end

local function buildGiantDragonBall(parent: Instance, name: string, pos: Vector3, diameter: number, starCount: number)
	local model = Instance.new("Model")
	model.Name = name

	local ped = createPart({
		Name = "DragonBallPedestal",
		Size = Vector3.new(diameter * 1.15, 2.8, diameter * 1.15),
		Position = Vector3.new(pos.X, pos.Y + 1.4, pos.Z),
		Color = COLOR_SANDSTONE_DARK,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "PedestalCushionRing",
		Size = Vector3.new(1.2, diameter * 0.86, diameter * 0.86),
		CFrame = CFrame.new(pos.X, pos.Y + 3.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 198, 72),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	local ballCenter = Vector3.new(pos.X, pos.Y + 3.0 + diameter * 0.48, pos.Z)

	createPart({
		Name = "DragonBallCore",
		Size = Vector3.new(diameter * 0.82, diameter * 0.82, diameter * 0.82),
		Position = ballCenter,
		Color = Color3.fromRGB(255, 148, 28),
		Material = Enum.Material.Neon,
		Transparency = 0.12,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Ball,
		Parent = model,
	})

	createPart({
		Name = "DragonBallShell",
		Size = Vector3.new(diameter, diameter, diameter),
		Position = ballCenter,
		Color = Color3.fromRGB(255, 168, 42),
		Material = Enum.Material.Glass,
		Transparency = 0.28,
		Reflectance = 0.35,
		CanCollide = true,
		CastShadow = true,
		Shape = Enum.PartType.Ball,
		Parent = model,
	})

	-- Embossed 3D Red Stars arranged across front hemisphere (1 to 7 stars!)
	local starColor = Color3.fromRGB(235, 38, 38)
	for sIdx = 1, starCount do
		local ringAng = (sIdx - 1) * ((math.pi * 2) / math.max(1, starCount))
		local starDist = if starCount == 1 then 0 else diameter * 0.22
		local offY = math.cos(ringAng) * starDist
		local offZ = math.sin(ringAng) * starDist
		if starCount >= 5 and sIdx == 1 then
			offY = 0
			offZ = 0
		end
		local starPos = ballCenter + Vector3.new(-diameter * 0.36, offY + diameter * 0.08, offZ)
		local starCF = CFrame.lookAt(starPos, starPos + Vector3.new(-1, 0.2, 0))
		local starSz = diameter * 0.13
		for p = 0, 1 do
			createPart({
				Name = string.format("Star_%d_%d", sIdx, p),
				Size = Vector3.new(starSz, starSz, starSz * 0.4),
				CFrame = starCF * CFrame.Angles(0, 0, math.rad(p * 45)),
				Color = starColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	end

	model.PrimaryPart = ped
	model.Parent = parent
end

local function buildSevenDragonBallsAltar(parent: Instance, centerPos: Vector3)
	local model = Instance.new("Model")
	model.Name = "SevenDragonBallsSacredAltar"

	-- Circular Stepped Ceremonial Stone Altar Platform
	local plinth = createPart({
		Name = "AltarOuterDeck",
		Size = Vector3.new(2.0, 62.0, 62.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y + 1.0, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(218, 206, 178),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "AltarInnerRing",
		Size = Vector3.new(2.4, 38.0, 38.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y + 1.4, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(238, 178, 86),
		Material = Enum.Material.Sandstone,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "AltarMysticRuneRing",
		Size = Vector3.new(0.3, 44.0, 44.0),
		CFrame = CFrame.new(centerPos.X, centerPos.Y + 2.05, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 204, 68),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})

	-- 7 Giant Glowing Dragon Balls (1-Star in center, 2..7 around the sacred ring!)
	buildGiantDragonBall(model, "AltarDragonBall_1Star", Vector3.new(centerPos.X, centerPos.Y + 2.4, centerPos.Z), 15, 1)
	for db = 2, 7 do
		local ang = (db - 2) * ((math.pi * 2) / 6)
		local bPos = Vector3.new(centerPos.X + math.cos(ang) * 23.0, centerPos.Y + 2.0, centerPos.Z + math.sin(ang) * 23.0)
		buildGiantDragonBall(model, string.format("AltarDragonBall_%dStar", db), bPos, 11.5, db)
	end
	attachFloatingLabel(plinth, "DRAGON BALL ALTAR", "ALL 7 SACRED ORBS", Color3.fromRGB(255, 196, 48), Vector3.new(0, 18, 0), 140)

	model.PrimaryPart = plinth
	model.Parent = parent
end

local function buildPalmTree(parent: Instance, name: string, basePos: Vector3, scale: number, leanDeg: number, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(basePos.X, basePos.Y, basePos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0) * CFrame.Angles(math.rad(leanDeg), 0, 0)

	local segH = 4.2 * scale
	local currCF = cf
	local trunkBase: BasePart? = nil
	for s = 1, 4 do
		local seg = createPart({
			Name = "PalmTrunkSeg_" .. tostring(s),
			Size = Vector3.new(1.8 * scale, segH, 1.8 * scale),
			CFrame = currCF * CFrame.new(0, segH * 0.5, 0),
			Color = Color3.fromRGB(142, 98, 64),
			Material = Enum.Material.Wood,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
		if s == 1 then
			trunkBase = seg
		end
		currCF = currCF * CFrame.new(0, segH, 0) * CFrame.Angles(math.rad(leanDeg * 0.25), 0, 0)
	end

	for f = 1, 6 do
		local fAng = (f - 1) * (math.pi * 2 / 6)
		local frondCF = currCF * CFrame.Angles(0, fAng, 0) * CFrame.Angles(math.rad(-28), 0, 0)
		createPart({
			Name = "PalmFrond_" .. tostring(f),
			Size = Vector3.new(2.4 * scale, 0.4 * scale, 8.5 * scale),
			CFrame = frondCF * CFrame.new(0, 0, 4.0 * scale),
			Color = Color3.fromRGB(72, 168, 52),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	model.PrimaryPart = trunkBase
	model.Parent = parent
end

local function buildKameHouseOasis(parent: Instance, lagoonCenter: Vector3)
	local model = Instance.new("Model")
	model.Name = "KameHouseOasisComplex"
	local floorY = lagoonCenter.Y

	createPart({
		Name = "OasisBeachOuter",
		Size = Vector3.new(98, 0.5, 92),
		Position = Vector3.new(lagoonCenter.X, floorY + 0.2, lagoonCenter.Z),
		Color = Color3.fromRGB(242, 222, 164),
		Material = Enum.Material.Sand,
		CanCollide = true,
		CastShadow = false,
		Parent = model,
	})
	createPart({
		Name = "OasisShallowSandBed",
		Size = Vector3.new(80, 0.4, 72),
		Position = Vector3.new(lagoonCenter.X, floorY + 0.5, lagoonCenter.Z),
		Color = Color3.fromRGB(218, 198, 146),
		Material = Enum.Material.Sand,
		CanCollide = true,
		CastShadow = false,
		Parent = model,
	})
	createPart({
		Name = "OasisWaterSurface",
		Size = Vector3.new(78, 0.5, 70),
		Position = Vector3.new(lagoonCenter.X, floorY + 0.95, lagoonCenter.Z),
		Color = Color3.fromRGB(36, 202, 226),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	local islandPos = lagoonCenter + Vector3.new(2, 0, 4)
	local island = createPart({
		Name = "KameIslandSand",
		Size = Vector3.new(38, 1.8, 36),
		Position = Vector3.new(islandPos.X, floorY + 1.1, islandPos.Z),
		Color = Color3.fromRGB(246, 226, 168),
		Material = Enum.Material.Sand,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	createPart({
		Name = "OasisWoodBridge",
		Size = Vector3.new(8.0, 0.6, 22.0),
		Position = Vector3.new(islandPos.X, floorY + 1.65, islandPos.Z - 26),
		Color = Color3.fromRGB(142, 102, 68),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	local houseCenter = islandPos + Vector3.new(0, 1.0, 2)
	createPart({
		Name = "KameHouseWalls",
		Size = Vector3.new(18, 9, 15),
		Position = houseCenter + Vector3.new(0, 5.5, 0),
		Color = Color3.fromRGB(248, 248, 250),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	createWedge({
		Name = "KameHouseRoof_N",
		Size = Vector3.new(19.2, 5.5, 8.2),
		CFrame = CFrame.new(houseCenter + Vector3.new(0, 12.5, -4)) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(235, 78, 92),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})
	createWedge({
		Name = "KameHouseRoof_S",
		Size = Vector3.new(19.2, 5.5, 8.2),
		CFrame = CFrame.new(houseCenter + Vector3.new(0, 12.5, 4)) * CFrame.Angles(0, math.rad(-90), 0),
		Color = Color3.fromRGB(235, 78, 92),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})
	local kameSign = createPart({
		Name = "KameSignboard",
		Size = Vector3.new(10.0, 2.4, 0.4),
		CFrame = CFrame.new(houseCenter + Vector3.new(0, 13.0, -7.8)) * CFrame.Angles(math.rad(-30), 0, 0),
		Color = Color3.fromRGB(248, 248, 250),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Parent = model,
	})
	attachFloatingLabel(kameSign, "KAME HOUSE", "MASTER ROSHI'S OASIS", Color3.fromRGB(235, 68, 88), Vector3.new(0, 1.5, 0), 85)

	createPart({
		Name = "KameHousePorch",
		Size = Vector3.new(10, 0.6, 5),
		Position = houseCenter + Vector3.new(0, 1.8, -9.5),
		Color = Color3.fromRGB(152, 108, 72),
		Material = Enum.Material.WoodPlanks,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "KameHouseDoor",
		Size = Vector3.new(3.2, 6.2, 0.4),
		Position = houseCenter + Vector3.new(0, 5.0, -7.6),
		Color = Color3.fromRGB(56, 142, 68),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "KameHouseChimney",
		Size = Vector3.new(1.8, 4.5, 1.8),
		Position = houseCenter + Vector3.new(5.5, 14.8, 2.5),
		Color = Color3.fromRGB(245, 245, 248),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})

	buildPalmTree(model, "KamePalm_1", islandPos + Vector3.new(-14, 1.8, -10), 1.30, 20, -35)
	buildPalmTree(model, "KamePalm_2", islandPos + Vector3.new(14, 1.8, -8), 1.40, 22, 42)
	buildPalmTree(model, "KamePalm_3", islandPos + Vector3.new(12, 1.8, 12), 1.25, 18, 115)
	buildPalmTree(model, "KamePalm_4", lagoonCenter + Vector3.new(-42, 0.4, -22), 1.35, 16, 20)

	model.PrimaryPart = island
	model.Parent = parent
end

local function buildMushroomRock(parent: Instance, name: string, pos: Vector3, scale: number)
	local model = Instance.new("Model")
	model.Name = name

	local stem = createPart({
		Name = "MushroomStem",
		Size = Vector3.new(14 * scale, 5.8 * scale, 5.8 * scale),
		CFrame = CFrame.new(pos.X, pos.Y + 7 * scale, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(192, 102, 62),
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		CastShadow = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	createPart({
		Name = "MushroomCap",
		Size = Vector3.new(14 * scale, 5.2 * scale, 14 * scale),
		Position = Vector3.new(pos.X, pos.Y + 14 * scale, pos.Z),
		Color = Color3.fromRGB(224, 132, 78),
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "MushroomCapCrown",
		Size = Vector3.new(10.5 * scale, 2.4 * scale, 10.5 * scale),
		Position = Vector3.new(pos.X, pos.Y + 17.5 * scale, pos.Z),
		Color = Color3.fromRGB(238, 154, 94),
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	model.PrimaryPart = stem
	model.Parent = parent
end

local function buildDesertCactusAndBush(parent: Instance, name: string, pos: Vector3, scale: number, seed: number)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(seed * 37), 0)

	local trunk = createPart({
		Name = "CactusMainTrunk",
		Size = Vector3.new(1.8 * scale, 7.5 * scale, 1.8 * scale),
		CFrame = cf * CFrame.new(0, 3.75 * scale, 0),
		Color = Color3.fromRGB(68, 148, 62),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "CactusArmHorizontal_" .. tostring(side),
			Size = Vector3.new(3.2 * scale, 1.3 * scale, 1.3 * scale),
			CFrame = cf * CFrame.new(side * 1.8 * scale, (3.8 + side * 0.6) * scale, 0),
			Color = Color3.fromRGB(68, 148, 62),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "CactusArmVertical_" .. tostring(side),
			Size = Vector3.new(1.3 * scale, 2.8 * scale, 1.3 * scale),
			CFrame = cf * CFrame.new(side * 2.8 * scale, (5.2 + side * 0.6) * scale, 0),
			Color = Color3.fromRGB(78, 162, 72),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
	end

	createPart({
		Name = "DesertStoneCluster",
		Size = Vector3.new(3.6 * scale, 2.0 * scale, 3.2 * scale),
		CFrame = cf * CFrame.new(3.2 * scale, 1.0 * scale, 2.0 * scale) * CFrame.Angles(0, 0.5, 0),
		Color = COLOR_SANDSTONE_DARK,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "DesertDryShrubLeaves",
		Size = Vector3.new(2.8 * scale, 1.6 * scale, 2.8 * scale),
		CFrame = cf * CFrame.new(-2.4 * scale, 0.8 * scale, 1.8 * scale),
		Color = Color3.fromRGB(118, 138, 62),
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		Parent = model,
	})

	model.PrimaryPart = trunk
	model.Parent = parent
end

local function buildSaiyanPodCrater(parent: Instance, idx: number, zonePos: Vector3, floorY: number)
	local podPos = zonePos + Vector3.new(18, 0, if idx % 2 == 0 then -16 else 16)
	local craterModel = Instance.new("Model")
	craterModel.Name = "SaiyanPodImpactCrater_" .. tostring(idx)

	for r = 1, 8 do
		local ang = (r - 1) * ((math.pi * 2) / 8)
		local rimPos = Vector3.new(podPos.X + math.cos(ang) * 7.8, floorY + 0.8, podPos.Z + math.sin(ang) * 7.8)
		createPart({
			Name = "CraterRimStone_" .. tostring(r),
			Size = Vector3.new(4.8, 2.4, 3.2),
			CFrame = CFrame.lookAt(rimPos, Vector3.new(podPos.X, floorY + 0.8, podPos.Z)) * CFrame.Angles(math.rad(-18), 0, 0),
			Color = if r % 2 == 0 then Color3.fromRGB(48, 42, 40) else COLOR_SANDSTONE_DEEP,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = true,
			Parent = craterModel,
		})
	end

	createPart({
		Name = "PodImpactGlow_" .. tostring(idx),
		Size = Vector3.new(14, 0.22, 14),
		Position = Vector3.new(podPos.X, floorY + 0.12, podPos.Z),
		Color = Color3.fromRGB(235, 92, 48),
		Material = Enum.Material.Neon,
		Transparency = 0.42,
		CanCollide = false,
		Parent = craterModel,
	})

	local podCF = CFrame.new(podPos.X, floorY + 2.2, podPos.Z) * CFrame.Angles(math.rad(28), math.rad(idx * 45), math.rad(15))
	local podSphere = createPart({
		Name = "CrashedSaiyanPod_" .. tostring(idx),
		Size = Vector3.new(7.4, 7.4, 7.4),
		CFrame = podCF,
		Color = Color3.fromRGB(242, 244, 250),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		CastShadow = true,
		Shape = Enum.PartType.Ball,
		Parent = craterModel,
	})
	createPart({
		Name = "SaiyanPodBlackCollar_" .. tostring(idx),
		Size = Vector3.new(4.2, 4.2, 1.2),
		CFrame = podCF * CFrame.new(0, 1.2, -3.2),
		Color = Color3.fromRGB(32, 34, 42),
		Material = Enum.Material.Metal,
		CanCollide = true,
		Parent = craterModel,
	})
	createPart({
		Name = "SaiyanPodRedWindow_" .. tostring(idx),
		Size = Vector3.new(2.8, 2.8, 0.8),
		CFrame = podCF * CFrame.new(0, 1.2, -3.5),
		Color = Color3.fromRGB(235, 42, 58),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = craterModel,
	})
	addDamageSmokeAndFire(podSphere, 0.72, false)

	craterModel.PrimaryPart = podSphere
	craterModel.Parent = parent
end

local function buildCapsuleDomeComplex(parent: Instance, name: string, pos: Vector3, radius: number, accentColor: Color3, isDamaged: boolean, hasRadar: boolean)
	local model = Instance.new("Model")
	model.Name = name
	local baseY = pos.Y

	local base = createPart({
		Name = "CapsuleFoundation",
		Size = Vector3.new(radius * 2.2, 1.2, radius * 2.2),
		Position = Vector3.new(pos.X, baseY + 0.6, pos.Z),
		Color = Color3.fromRGB(224, 230, 240),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "CapsuleBody",
		Size = Vector3.new(radius * 1.4, radius * 1.9, radius * 1.9),
		CFrame = CFrame.new(pos.X, baseY + 1.2 + radius * 0.55, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		CastShadow = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	createPart({
		Name = "CapsuleAccentBand",
		Size = Vector3.new(2.2, radius * 1.98, radius * 1.98),
		CFrame = CFrame.new(pos.X, baseY + 2.4, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = accentColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	createPart({
		Name = "CapsuleDomeCrown",
		Size = Vector3.new(radius * 1.88, radius * 1.35, radius * 1.88),
		Position = Vector3.new(pos.X, baseY + 1.2 + radius * 1.05, pos.Z),
		Color = Color3.fromRGB(242, 246, 252),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		CastShadow = true,
		Shape = Enum.PartType.Ball,
		Parent = model,
	})

	for w = 0, 3 do
		local ang = w * (math.pi * 0.5)
		local winPos = Vector3.new(pos.X + math.cos(ang) * (radius * 0.94), baseY + radius * 0.72, pos.Z + math.sin(ang) * (radius * 0.94))
		createPart({
			Name = "CapsulePortWindow_" .. tostring(w),
			Size = Vector3.new(0.8, 4.2, 4.2),
			CFrame = CFrame.lookAt(winPos, Vector3.new(pos.X, winPos.Y, pos.Z)) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(72, 214, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.2,
			CanCollide = true,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
	end

	if hasRadar then
		createPart({
			Name = "CapsuleRadarMast",
			Size = Vector3.new(1.8, 18.0, 1.8),
			Position = Vector3.new(pos.X, baseY + radius * 1.8 + 8.0, pos.Z),
			Color = Color3.fromRGB(168, 178, 198),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = model,
		})
		local dish = createPart({
			Name = "CapsuleRadarDish",
			Size = Vector3.new(10.0, 10.0, 2.2),
			CFrame = CFrame.new(pos.X, baseY + radius * 1.8 + 16.0, pos.Z) * CFrame.Angles(math.rad(35), math.rad(45), 0),
			Color = Color3.fromRGB(240, 244, 250),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		attachFloatingLabel(dish, "CAPSULE CORP HQ", "SCIENCE & TECH", Color3.fromRGB(72, 214, 255), Vector3.new(0, 7, 0), 95)
	end

	if isDamaged then
		local craterCenter = Vector3.new(pos.X + radius * 0.25, baseY + radius * 1.48, pos.Z - radius * 0.15)
		local crater = createPart({
			Name = "RoofBlastCrater",
			Size = Vector3.new(radius * 0.95, radius * 0.55, radius * 0.95),
			CFrame = CFrame.new(craterCenter) * CFrame.Angles(math.rad(16), math.rad(25), math.rad(-14)),
			Color = Color3.fromRGB(28, 26, 32),
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "CraterInnerEmber",
			Size = Vector3.new(radius * 0.55, 1.5, radius * 0.55),
			Position = craterCenter + Vector3.new(0, 0.3, 0),
			Color = Color3.fromRGB(255, 96, 32),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
		addDamageSmokeAndFire(crater, 1.15, true)
	end

	model.PrimaryPart = base
	model.Parent = parent
end

local function buildSkyEnergyBeam(parent: Instance, name: string, targetPos: Vector3, beamColor: Color3, beamRadius: number)
	local model = Instance.new("Model")
	model.Name = name
	local topY = 410.0
	local height = topY - targetPos.Y

	local core = createPart({
		Name = "EnergyBeamCore",
		Size = Vector3.new(height, beamRadius, beamRadius),
		CFrame = CFrame.new(targetPos.X, targetPos.Y + height * 0.5, targetPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.08,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	createPart({
		Name = "EnergyBeamAura",
		Size = Vector3.new(height, beamRadius * 2.1, beamRadius * 2.1),
		CFrame = CFrame.new(targetPos.X, targetPos.Y + height * 0.5, targetPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = beamColor,
		Material = Enum.Material.Neon,
		Transparency = 0.48,
		CanCollide = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	createPart({
		Name = "ImpactBurstSphere",
		Size = Vector3.new(beamRadius * 3.4, beamRadius * 2.4, beamRadius * 3.4),
		Position = targetPos + Vector3.new(0, 1.5, 0),
		Color = beamColor,
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		Shape = Enum.PartType.Ball,
		Parent = model,
	})
	createPart({
		Name = "ImpactShockwaveDisc",
		Size = Vector3.new(0.8, beamRadius * 6.0, beamRadius * 6.0),
		CFrame = CFrame.new(targetPos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = beamColor,
		Material = Enum.Material.Neon,
		Transparency = 0.52,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	model.PrimaryPart = core
	model.Parent = parent
end

local function buildTenkaichiCourtyard(
	parent: Instance,
	modelName: string,
	centerPos: Vector3,
	floorY: number,
	sizeStuds: number,
	isBossArena: boolean,
	bossCfg: any?
)
	local arenaModel = Instance.new("Model")
	arenaModel.Name = modelName

	local wallRed = Color3.fromRGB(192, 48, 42)
	local wallCream = Color3.fromRGB(242, 232, 212)
	local roofTileColor = Color3.fromRGB(224, 158, 48)

	createPart({
		Name = "CourtyardSubBase",
		Size = Vector3.new(sizeStuds + 10, 0.8, sizeStuds + 10),
		Position = Vector3.new(centerPos.X, floorY + 0.4, centerPos.Z),
		Color = Color3.fromRGB(196, 178, 144),
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		CastShadow = true,
		Parent = arenaModel,
	})
	createPart({
		Name = "CourtyardMidStep",
		Size = Vector3.new(sizeStuds + 5, 0.8, sizeStuds + 5),
		Position = Vector3.new(centerPos.X, floorY + 1.2, centerPos.Z),
		Color = Color3.fromRGB(218, 204, 176),
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
		CastShadow = true,
		Parent = arenaModel,
	})
	local mainPad = createPart({
		Name = if isBossArena then "BossPad" else "SecondaryArenaPad",
		Size = Vector3.new(sizeStuds, 0.8, sizeStuds),
		Position = Vector3.new(centerPos.X, floorY + 2.0, centerPos.Z),
		Color = wallCream,
		Material = Enum.Material.Concrete,
		CanCollide = true,
		CastShadow = true,
		Parent = arenaModel,
	})

	local gridStep = sizeStuds / 8
	for g = -3, 3 do
		createPart({
			Name = "TileGridX_" .. tostring(g),
			Size = Vector3.new(sizeStuds - 2, 0.1, 0.65),
			Position = Vector3.new(centerPos.X, floorY + 2.42, centerPos.Z + g * gridStep),
			Color = Color3.fromRGB(154, 146, 134),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = arenaModel,
		})
		createPart({
			Name = "TileGridZ_" .. tostring(g),
			Size = Vector3.new(0.65, 0.1, sizeStuds - 2),
			Position = Vector3.new(centerPos.X + g * gridStep, floorY + 2.42, centerPos.Z),
			Color = Color3.fromRGB(154, 146, 134),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = arenaModel,
		})
	end

	local crackCount = if isBossArena then 6 else 3
	for c = 1, crackCount do
		local ang = math.rad(c * 42 - 60)
		local offX = (c - 3.5) * (sizeStuds * 0.12)
		local offZ = ((c % 2) * 2 - 1) * (sizeStuds * 0.18)
		createPart({
			Name = "BattleCrack_" .. tostring(c),
			Size = Vector3.new(sizeStuds * 0.22, 0.12, 0.85),
			CFrame = CFrame.new(centerPos.X + offX, floorY + 2.43, centerPos.Z + offZ) * CFrame.Angles(0, ang, 0),
			Color = Color3.fromRGB(52, 46, 44),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = arenaModel,
		})
	end

	local halfS = sizeStuds * 0.5
	local segLen = (sizeStuds - 20) * 0.5
	local offsetSpan = (sizeStuds * 0.5) - (segLen * 0.5)
	local wallSegs = {
		{ Pos = Vector3.new(centerPos.X - offsetSpan, floorY + 3.4, centerPos.Z - halfS), Sz = Vector3.new(segLen, 2.2, 2.0) },
		{ Pos = Vector3.new(centerPos.X + offsetSpan, floorY + 3.4, centerPos.Z - halfS), Sz = Vector3.new(segLen, 2.2, 2.0) },
		{ Pos = Vector3.new(centerPos.X - offsetSpan, floorY + 3.4, centerPos.Z + halfS), Sz = Vector3.new(segLen, 2.2, 2.0) },
		{ Pos = Vector3.new(centerPos.X + offsetSpan, floorY + 3.4, centerPos.Z + halfS), Sz = Vector3.new(segLen, 2.2, 2.0) },
		{ Pos = Vector3.new(centerPos.X + halfS, floorY + 3.4, centerPos.Z - offsetSpan), Sz = Vector3.new(2.0, 2.2, segLen) },
		{ Pos = Vector3.new(centerPos.X + halfS, floorY + 3.4, centerPos.Z + offsetSpan), Sz = Vector3.new(2.0, 2.2, segLen) },
		{ Pos = Vector3.new(centerPos.X - halfS, floorY + 3.4, centerPos.Z - offsetSpan), Sz = Vector3.new(2.0, 2.2, segLen) },
		{ Pos = Vector3.new(centerPos.X - halfS, floorY + 3.4, centerPos.Z + offsetSpan), Sz = Vector3.new(2.0, 2.2, segLen) },
	}
	for wIdx, ws in ipairs(wallSegs) do
		createPart({
			Name = "CourtyardWallRed_" .. tostring(wIdx),
			Size = ws.Sz,
			Position = ws.Pos,
			Color = wallRed,
			Material = Enum.Material.Brick,
			CanCollide = true,
			Parent = arenaModel,
		})
		createPart({
			Name = "CourtyardWallCreamTrim_" .. tostring(wIdx),
			Size = Vector3.new(ws.Sz.X + 0.4, 0.55, ws.Sz.Z + 0.4),
			Position = ws.Pos + Vector3.new(0, 1.35, 0),
			Color = wallCream,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = arenaModel,
		})
		createPart({
			Name = "CourtyardTileTop_" .. tostring(wIdx),
			Size = Vector3.new(ws.Sz.X + 0.9, 0.5, ws.Sz.Z + 0.9),
			Position = ws.Pos + Vector3.new(0, 1.85, 0),
			Color = roofTileColor,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = arenaModel,
		})
	end

	-- Stepped Spectator Bleachers flanking Both Sides of Main Boss Arena!
	if isBossArena then
		for _, side in ipairs({ -1, 1 }) do
			local bleacherZ = centerPos.Z + side * (halfS + 14.0)
			for tier = 1, 4 do
				createPart({
					Name = string.format("SpectatorBleacher_%d_%d", side, tier),
					Size = Vector3.new(sizeStuds - 10, 3.0, 4.5),
					Position = Vector3.new(centerPos.X, floorY + 1.5 + (tier - 1) * 3.0, bleacherZ + side * (tier - 1) * 4.5),
					Color = if tier % 2 == 0 then wallCream else Color3.fromRGB(204, 192, 168),
					Material = Enum.Material.Concrete,
					CanCollide = true,
					Parent = arenaModel,
				})
			end
			createPart({
				Name = "BleacherRoofCanopy_" .. tostring(side),
				Size = Vector3.new(sizeStuds - 6, 1.6, 20.0),
				Position = Vector3.new(centerPos.X, floorY + 20.0, bleacherZ + side * 8.0),
				Color = wallRed,
				Material = Enum.Material.Slate,
				CanCollide = true,
				Parent = arenaModel,
			})
			for p = -1, 1 do
				createPart({
					Name = string.format("BleacherRoofPost_%d_%d", side, p),
					Size = Vector3.new(2.0, 14.0, 2.0),
					Position = Vector3.new(centerPos.X + p * (sizeStuds * 0.35), floorY + 12.0, bleacherZ + side * 14.0),
					Color = wallRed,
					Material = Enum.Material.SmoothPlastic,
					CanCollide = true,
					Parent = arenaModel,
				})
			end
		end
	end

	-- Grand Tam Quan Tournament Gate
	local gateCF = if isBossArena
		then CFrame.new(centerPos.X - halfS - 1.5, floorY, centerPos.Z)
		else CFrame.new(centerPos.X, floorY, centerPos.Z - halfS - 1.5) * CFrame.Angles(0, math.rad(90), 0)

	local pillarOffsets = { -12, -5.5, 5.5, 12 }
	for pIdx, pOff in ipairs(pillarOffsets) do
		local pH = if (pIdx == 2 or pIdx == 3) then 21.0 else 15.5
		createPart({
			Name = "TamQuanPillar_" .. tostring(pIdx),
			Size = Vector3.new(2.4, pH, 2.4),
			CFrame = gateCF * CFrame.new(0, pH * 0.5, pOff),
			Color = wallRed,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = arenaModel,
		})
	end
	createPart({
		Name = "TamQuanSideRoof_N",
		Size = Vector3.new(4.2, 1.6, 10.5),
		CFrame = gateCF * CFrame.new(0, 15.8, -9.2),
		Color = roofTileColor,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = arenaModel,
	})
	createPart({
		Name = "TamQuanSideRoof_S",
		Size = Vector3.new(4.2, 1.6, 10.5),
		CFrame = gateCF * CFrame.new(0, 15.8, 9.2),
		Color = roofTileColor,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = arenaModel,
	})
	local centerRoof = createPart({
		Name = "TamQuanMainRoof",
		Size = Vector3.new(5.2, 2.4, 18.5),
		CFrame = gateCF * CFrame.new(0, 21.8, 0),
		Color = roofTileColor,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = arenaModel,
	})
	attachFloatingLabel(
		centerRoof,
		if isBossArena then "TENKAICHI BUDOKAI" else "TRAINING COURTYARD",
		if isBossArena then "SUMMIT BOSS ARENA (84x84)" else "MARTIAL ARTS COURT",
		Color3.fromRGB(255, 218, 72),
		Vector3.new(0, 4.5, 0),
		140
	)

	if isBossArena and bossCfg and bossCfg.Boss then
		createPart({
			Name = "BossTrim",
			Size = Vector3.new(52, 0.3, 52),
			Position = Vector3.new(centerPos.X, floorY + 2.48, centerPos.Z),
			Color = bossCfg.Boss.Color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = arenaModel,
		})
		local bossRing = createPart({
			Name = "BossRing",
			Size = Vector3.new(0.18, 42, 42),
			CFrame = CFrame.new(centerPos.X, floorY + 2.66, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = bossCfg.Boss.Color,
			Material = Enum.Material.Neon,
			Transparency = 0.55,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = arenaModel,
		})
		attachFloatingLabel(bossRing, string.upper(bossCfg.Boss.Name), "WORLD BOSS", bossCfg.Boss.Color, Vector3.new(0, 8.5, 0), 150)
	end

	arenaModel.PrimaryPart = mainPad
	arenaModel.Parent = parent
end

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
		Size = Vector3.new(0.85, 5.4, 5.4),
		CFrame = CFrame.new(pos.X, floorY + 0.42, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLOR_SANDSTONE_DARK,
		Material = Enum.Material.Sandstone,
		CanCollide = true,
		Shape = Enum.PartType.Cylinder,
		Parent = eggModel,
	})
	createPart({
		Name = "PedestalTrim",
		Size = Vector3.new(0.32, 5.8, 5.8),
		CFrame = CFrame.new(pos.X, floorY + 0.85, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(64, 214, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = eggModel,
	})

	local podSphere = createPart({
		Name = "EggMesh",
		Size = Vector3.new(4.6, 4.6, 4.6),
		Position = Vector3.new(pos.X, pos.Y + 0.5, pos.Z),
		Color = Color3.fromRGB(246, 248, 252),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
		Shape = Enum.PartType.Ball,
		Parent = eggModel,
	})
	createPart({
		Name = "EggBand",
		Size = Vector3.new(2.4, 2.4, 0.5),
		Position = Vector3.new(pos.X, pos.Y + 0.7, pos.Z - 2.1),
		Color = Color3.fromRGB(235, 48, 64),
		Material = Enum.Material.Neon,
		CanCollide = true,
		Parent = eggModel,
	})
	createPart({
		Name = "EggTopCrest",
		Size = Vector3.new(1.3, 0.45, 1.3),
		Position = Vector3.new(pos.X, pos.Y + 2.85, pos.Z),
		Color = Color3.fromRGB(64, 214, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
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
-- OUTER RUINED METROPOLIS (1700 x 1700): BRIDGES, 3D SKYSCRAPERS, STREETS, VEHICLES & KAIJU
-- ============================================================================
local function buildBrokenOverpassBridge(parent: Instance, name: string, bridgePos: Vector3, yawDeg: number, hasVehicles: boolean)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(bridgePos.X, T1_Y, bridgePos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local deck = createPart({
		Name = "BridgeApproachDeck",
		Size = Vector3.new(26, 2.2, 46),
		CFrame = cf * CFrame.new(0, 4.0, 0) * CFrame.Angles(math.rad(-4), 0, 0),
		Color = Color3.fromRGB(54, 58, 64),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "BridgeRail_" .. tostring(side),
			Size = Vector3.new(1.5, 2.2, 46),
			CFrame = cf * CFrame.new(side * 12.2, 5.4, 0) * CFrame.Angles(math.rad(-4), 0, 0),
			Color = Color3.fromRGB(142, 148, 158),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
	end

	createPart({
		Name = "SnappedBridgeLip",
		Size = Vector3.new(24, 2.0, 26),
		CFrame = cf * CFrame.new(0, -1.0, -32) * CFrame.Angles(math.rad(30), 0, math.rad(7)),
		Color = Color3.fromRGB(48, 52, 58),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	for r = -2, 2 do
		createPart({
			Name = "ExposedBridgeRebar_" .. tostring(r),
			Size = Vector3.new(0.6, 0.6, 10.0),
			CFrame = cf * CFrame.new(r * 4.5, -4.5, -44) * CFrame.Angles(math.rad(36), 0, math.rad(r * 6)),
			Color = Color3.fromRGB(118, 64, 48),
			Material = Enum.Material.CorrodedMetal,
			CanCollide = true,
			Parent = model,
		})
	end

	createPart({
		Name = "BridgeSupportPier",
		Size = Vector3.new(14, 18, 5),
		CFrame = cf * CFrame.new(0, -7, -8),
		Color = Color3.fromRGB(108, 114, 124),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = model,
	})

	if hasVehicles then
		createPart({
			Name = "TeeteringTaxiBody",
			Size = Vector3.new(5.2, 2.2, 10.5),
			CFrame = cf * CFrame.new(-4, 1.2, -26) * CFrame.Angles(math.rad(30), math.rad(14), 0),
			Color = Color3.fromRGB(246, 198, 42),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "TeeteringTaxiCabin",
			Size = Vector3.new(4.6, 1.8, 5.5),
			CFrame = cf * CFrame.new(-4, 2.8, -26) * CFrame.Angles(math.rad(30), math.rad(14), 0),
			Color = Color3.fromRGB(246, 198, 42),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
	end

	model.PrimaryPart = deck
	model.Parent = parent
end

local function buildDetailedVehicle(parent: Instance, name: string, cf: CFrame, vehicleType: string, bodyColor: Color3, isBurning: boolean)
	local model = Instance.new("Model")
	model.Name = name

	if vehicleType == "Bus" or vehicleType == "Truck" then
		local main = createPart({
			Name = "VehicleMainBody",
			Size = Vector3.new(7.5, 6.2, 20.0),
			CFrame = cf * CFrame.new(0, 4.2, 0),
			Color = bodyColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "VehicleWindshield",
			Size = Vector3.new(6.8, 2.6, 0.4),
			CFrame = cf * CFrame.new(0, 5.0, -10.1),
			Color = Color3.fromRGB(48, 66, 92),
			Material = Enum.Material.Glass,
			CanCollide = true,
			Parent = model,
		})
		for _, wz in ipairs({ -6.5, 6.5 }) do
			for _, wx in ipairs({ -3.6, 3.6 }) do
				createPart({
					Name = "Wheel",
					Size = Vector3.new(1.2, 2.6, 2.6),
					CFrame = cf * CFrame.new(wx, 1.3, wz),
					Color = Color3.fromRGB(26, 28, 32),
					Material = Enum.Material.Rubber,
					Shape = Enum.PartType.Cylinder,
					CanCollide = true,
					Parent = model,
				})
			end
		end
		if isBurning then
			addDamageSmokeAndFire(main, 0.8, true)
		end
		model.PrimaryPart = main
	else
		local main = createPart({
			Name = "CarChassis",
			Size = Vector3.new(5.4, 2.2, 11.2),
			CFrame = cf * CFrame.new(0, 1.9, 0),
			Color = bodyColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
		createPart({
			Name = "CarCabin",
			Size = Vector3.new(4.8, 2.0, 6.0),
			CFrame = cf * CFrame.new(0, 3.6, 0.5),
			Color = bodyColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = model,
		})
		createPart({
			Name = "CarWindow",
			Size = Vector3.new(5.0, 1.5, 5.2),
			CFrame = cf * CFrame.new(0, 3.65, 0.5),
			Color = Color3.fromRGB(48, 66, 92),
			Material = Enum.Material.Glass,
			CanCollide = true,
			Parent = model,
		})
		if vehicleType == "Taxi" then
			createPart({
				Name = "TaxiSign",
				Size = Vector3.new(2.0, 0.8, 1.0),
				CFrame = cf * CFrame.new(0, 5.0, 0.5),
				Color = Color3.fromRGB(255, 245, 220),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = model,
			})
		end
		for _, wz in ipairs({ -3.6, 3.6 }) do
			for _, wx in ipairs({ -2.7, 2.7 }) do
				createPart({
					Name = "Wheel",
					Size = Vector3.new(0.8, 1.9, 1.9),
					CFrame = cf * CFrame.new(wx, 0.95, wz),
					Color = Color3.fromRGB(26, 28, 32),
					Material = Enum.Material.Rubber,
					Shape = Enum.PartType.Cylinder,
					CanCollide = true,
					Parent = model,
				})
			end
		end
		if isBurning then
			addDamageSmokeAndFire(main, 0.65, true)
		end
		model.PrimaryPart = main
	end

	model.Parent = parent
end

local function buildDetailed3DSkyscraperSection(
	parent: Instance,
	name: string,
	segCF: CFrame,
	width: number,
	segHeight: number,
	depth: number,
	bCol: Color3,
	gCol: Color3,
	hasLobbyBase: boolean,
	seed: number
): Part
	local lobbyH = if hasLobbyBase then math.min(16, segHeight * 0.35) else 0
	local core = createPart({
		Name = name .. "_Core",
		Size = Vector3.new(width - 2.6, segHeight, depth - 2.6),
		CFrame = segCF,
		Color = bCol,
		Material = Enum.Material.Concrete,
		CanCollide = true,
		CastShadow = true,
		Parent = parent,
	})

	if hasLobbyBase and lobbyH >= 10 then
		local lobbyY = -segHeight * 0.5 + lobbyH * 0.5
		createPart({
			Name = name .. "_LobbyGlassBox",
			Size = Vector3.new(width - 4.2, lobbyH - 1.5, depth - 4.2),
			CFrame = segCF * CFrame.new(0, lobbyY, 0),
			Color = Color3.fromRGB(116, 184, 240),
			Material = Enum.Material.Glass,
			Transparency = 0.25,
			Reflectance = 0.28,
			CanCollide = true,
			Parent = parent,
		})
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				createPart({
					Name = string.format("%s_LobbyPillar_%d_%d", name, sx, sz),
					Size = Vector3.new(3.6, lobbyH, 3.6),
					CFrame = segCF * CFrame.new(sx * (width * 0.5 - 1.8), lobbyY, sz * (depth * 0.5 - 1.8)),
					Color = Color3.fromRGB(188, 194, 206),
					Material = Enum.Material.Concrete,
					CanCollide = true,
					Parent = parent,
				})
			end
		end
		createPart({
			Name = name .. "_EntranceCanopy",
			Size = Vector3.new(width * 0.46, 1.4, 6.2),
			CFrame = segCF * CFrame.new(0, lobbyY + lobbyH * 0.32, -depth * 0.5 - 2.4),
			Color = Color3.fromRGB(64, 72, 86),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = parent,
		})
	end

	local upperStart = -segHeight * 0.5 + lobbyH
	local floorH = 14.0
	local floorsCount = math.max(1, math.floor((segHeight - lobbyH) / floorH))
	local baysPerFace = 3
	local bayW = (width - 5.2) / baysPerFace
	local bayD = (depth - 5.2) / baysPerFace

	local upperH = segHeight - lobbyH
	local upperMidY = upperStart + upperH * 0.5
	if upperH > 4 then
		for m = 0, baysPerFace do
			local mx = -width * 0.5 + 1.8 + m * ((width - 3.6) / baysPerFace)
			local mz = -depth * 0.5 + 1.8 + m * ((depth - 3.6) / baysPerFace)
			for _, side in ipairs({ -1, 1 }) do
				createPart({
					Name = string.format("%s_MullionZ_%d_%d", name, m, side),
					Size = Vector3.new(1.8, upperH, 1.4),
					CFrame = segCF * CFrame.new(mx, upperMidY, side * (depth * 0.5 - 0.5)),
					Color = bCol,
					Material = Enum.Material.Concrete,
					CanCollide = true,
					Parent = parent,
				})
				createPart({
					Name = string.format("%s_MullionX_%d_%d", name, m, side),
					Size = Vector3.new(1.4, upperH, 1.8),
					CFrame = segCF * CFrame.new(side * (width * 0.5 - 0.5), upperMidY, mz),
					Color = bCol,
					Material = Enum.Material.Concrete,
					CanCollide = true,
					Parent = parent,
				})
			end
		end
	end

	for fl = 1, floorsCount do
		local slabY = upperStart + fl * floorH
		if slabY <= segHeight * 0.5 + 0.5 then
			createPart({
				Name = string.format("%s_FloorSlab_%d", name, fl),
				Size = Vector3.new(width + 1.0, 1.6, depth + 1.0),
				CFrame = segCF * CFrame.new(0, slabY, 0),
				Color = Color3.fromRGB(168, 174, 186),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = parent,
			})

			local winCenterY = slabY - floorH * 0.5
			for b = 1, baysPerFace do
				local hash = (fl * 7 + b * 13 + seed) % 9
				local paneCol = gCol
				local paneMat = Enum.Material.Glass
				local paneTransp = 0.25
				local paneRefl = 0.28
				if hash == 0 or hash == 4 then
					paneCol = Color3.fromRGB(20, 22, 28)
					paneMat = Enum.Material.Slate
					paneTransp = 0
					paneRefl = 0
				elseif hash == 2 then
					paneCol = Color3.fromRGB(248, 218, 134)
					paneMat = Enum.Material.SmoothPlastic
					paneTransp = 0
					paneRefl = 0.08
				end

				local bx = -width * 0.5 + 1.8 + (b - 0.5) * ((width - 3.6) / baysPerFace)
				local bz = -depth * 0.5 + 1.8 + (b - 0.5) * ((depth - 3.6) / baysPerFace)
				for _, side in ipairs({ -1, 1 }) do
					createPart({
						Name = string.format("%s_WinPaneZ_%d_%d_%d", name, fl, b, side),
						Size = Vector3.new(bayW, floorH - 2.0, 0.5),
						CFrame = segCF * CFrame.new(bx, winCenterY, side * (depth * 0.5 - 1.0)),
						Color = paneCol,
						Material = paneMat,
						Transparency = paneTransp,
						Reflectance = paneRefl,
						CanCollide = true,
						CastShadow = false,
						Parent = parent,
					})
					createPart({
						Name = string.format("%s_WinPaneX_%d_%d_%d", name, fl, b, side),
						Size = Vector3.new(0.5, floorH - 2.0, bayD),
						CFrame = segCF * CFrame.new(side * (width * 0.5 - 1.0), winCenterY, bz),
						Color = paneCol,
						Material = paneMat,
						Transparency = paneTransp,
						Reflectance = paneRefl,
						CanCollide = true,
						CastShadow = false,
						Parent = parent,
					})
				end
			end
		end
	end

	return core
end

local function buildRooftopEquipment(parent: Instance, name: string, roofCF: CFrame, width: number, depth: number)
	for _, zSide in ipairs({ -1, 1 }) do
		createPart({
			Name = name .. "_ParapetZ_" .. tostring(zSide),
			Size = Vector3.new(width + 1.2, 3.2, 1.4),
			CFrame = roofCF * CFrame.new(0, 1.6, zSide * (depth * 0.5)),
			Color = Color3.fromRGB(184, 190, 202),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = parent,
		})
	end
	for _, xSide in ipairs({ -1, 1 }) do
		createPart({
			Name = name .. "_ParapetX_" .. tostring(xSide),
			Size = Vector3.new(1.4, 3.2, depth + 1.2),
			CFrame = roofCF * CFrame.new(xSide * (width * 0.5), 1.6, 0),
			Color = Color3.fromRGB(184, 190, 202),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = parent,
		})
	end
	for ac = 1, 2 do
		createPart({
			Name = name .. "_HVAC_" .. tostring(ac),
			Size = Vector3.new(width * 0.24, 4.5, depth * 0.22),
			CFrame = roofCF * CFrame.new((ac - 1.5) * width * 0.36, 2.25, depth * 0.16),
			Color = Color3.fromRGB(152, 160, 174),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = parent,
		})
	end
	createPart({
		Name = name .. "_WaterTank",
		Size = Vector3.new(7.5, 9.0, 9.0),
		CFrame = roofCF * CFrame.new(-width * 0.22, 4.5, -depth * 0.20) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(124, 134, 148),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = true,
		Parent = parent,
	})
	createPart({
		Name = name .. "_RadioMast",
		Size = Vector3.new(1.4, 22, 1.4),
		CFrame = roofCF * CFrame.new(width * 0.22, 11, -depth * 0.18),
		Color = Color3.fromRGB(156, 164, 178),
		Material = Enum.Material.Metal,
		CanCollide = true,
		Parent = parent,
	})
end

local function buildCitySkyscraper(
	parent: Instance,
	name: string,
	basePos: Vector3,
	width: number,
	depth: number,
	height: number,
	yawDeg: number,
	styleIndex: number,
	collapseMode: string
)
	local model = Instance.new("Model")
	model.Name = name

	local baseCF = CFrame.new(basePos.X, T1_Y, basePos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local bodyColors = {
		Color3.fromRGB(64, 108, 168),
		Color3.fromRGB(224, 228, 236),
		Color3.fromRGB(82, 96, 118),
		Color3.fromRGB(54, 88, 138),
	}
	local glassColors = {
		Color3.fromRGB(108, 178, 238),
		Color3.fromRGB(86, 138, 198),
		Color3.fromRGB(132, 198, 245),
		Color3.fromRGB(72, 118, 168),
	}
	local bCol = bodyColors[(styleIndex % #bodyColors) + 1]
	local gCol = glassColors[(styleIndex % #glassColors) + 1]

	local primaryPart: BasePart

	if collapseMode == "HeavyTilt" then
		local tiltDeg = 42 + (styleIndex % 4) * 6
		local tiltCF = baseCF * CFrame.Angles(math.rad(tiltDeg), 0, math.rad(((styleIndex % 3) - 1) * 14))
		local segH = height * 0.88
		primaryPart = buildDetailed3DSkyscraperSection(model, name .. "_Tilted", tiltCF * CFrame.new(0, segH * 0.5, 0), width, segH, depth, bCol, gCol, true, styleIndex)
		buildRooftopEquipment(model, name .. "_TiltedRoof", tiltCF * CFrame.new(0, segH, 0), width, depth)

		createPart({
			Name = "TornFoundationBase",
			Size = Vector3.new(width * 1.15, 6, depth * 1.15),
			CFrame = baseCF * CFrame.new(0, 3.0, 0),
			Color = Color3.fromRGB(48, 52, 60),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
		for c = 1, 4 do
			createPart({
				Name = "BentFoundationRebar_" .. tostring(c),
				Size = Vector3.new(1.8, 18, 1.8),
				CFrame = baseCF * CFrame.new((c - 2.5) * (width * 0.25), 9, 0) * CFrame.Angles(math.rad(35), 0, math.rad((c - 2) * 12)),
				Color = Color3.fromRGB(88, 54, 42),
				Material = Enum.Material.CorrodedMetal,
				CanCollide = true,
				Parent = model,
			})
		end
		addDamageSmokeAndFire(primaryPart, 2.2, true)
	elseif collapseMode == "ToppledAcrossRoad" then
		local fallDeg = 76 + (styleIndex % 3) * 3
		local dirToCenter = CFrame.lookAt(Vector3.new(basePos.X, T1_Y, basePos.Z), Vector3.new(CENTER_X, T1_Y, CENTER_Z))
		local fallCF = dirToCenter * CFrame.Angles(math.rad(-fallDeg), math.rad(((styleIndex % 3) - 1) * 18), 0)
		local segH = height * 0.85

		primaryPart = buildDetailed3DSkyscraperSection(model, name .. "_Toppled", fallCF * CFrame.new(0, segH * 0.5, 0), width, segH, depth, bCol, gCol, false, styleIndex)

		local stump = createPart({
			Name = "ShatteredStumpBase",
			Size = Vector3.new(width * 1.1, 14, depth * 1.1),
			Position = Vector3.new(basePos.X, T1_Y + 7.0, basePos.Z),
			Color = Color3.fromRGB(44, 48, 54),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
		for r = 1, 6 do
			local rAng = r * (math.pi / 3)
			createPart({
				Name = "ToppledImpactDebris_" .. tostring(r),
				Size = Vector3.new(10 + (r % 3) * 4, 4.5, 9 + (r % 2) * 5),
				CFrame = fallCF * CFrame.new(math.cos(rAng) * width * 0.55, segH, math.sin(rAng) * depth * 0.55) * CFrame.Angles(math.rad(r * 25), math.rad(r * 40), 0),
				Color = Color3.fromRGB(68, 74, 84),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				Parent = model,
			})
		end
		addDamageSmokeAndFire(stump, 1.9, true)
		addDamageSmokeAndFire(primaryPart, 2.2, true)
	elseif collapseMode == "SnappedInHalf" then
		local lowerH = height * 0.46
		local upperH = height * 0.50
		primaryPart = buildDetailed3DSkyscraperSection(model, name .. "_Lower", baseCF * CFrame.new(0, lowerH * 0.5, 0), width, lowerH, depth, bCol, gCol, true, styleIndex)

		for s = 1, 6 do
			local sx = ((s % 3) - 1) * (width * 0.34)
			local sz = if s <= 3 then -depth * 0.32 else depth * 0.32
			createPart({
				Name = "CorrodedSteelGirder_" .. tostring(s),
				Size = Vector3.new(1.8, 24, 1.8),
				CFrame = baseCF * CFrame.new(sx, lowerH + 10, sz) * CFrame.Angles(math.rad((s - 3) * 14), 0, math.rad((s - 3.5) * 18)),
				Color = Color3.fromRGB(88, 54, 42),
				Material = Enum.Material.CorrodedMetal,
				CanCollide = true,
				Parent = model,
			})
		end
		addDamageSmokeAndFire(primaryPart, 1.8, true)

		local dirToCenter = CFrame.lookAt(Vector3.new(basePos.X, T1_Y, basePos.Z), Vector3.new(CENTER_X, T1_Y, CENTER_Z))
		local crashBaseCF = dirToCenter * CFrame.new(0, 0, -52) * CFrame.Angles(math.rad(-82), math.rad(((styleIndex % 3) - 1) * 24), 0)
		local upperCrash = buildDetailed3DSkyscraperSection(model, name .. "_UpperCrash", crashBaseCF * CFrame.new(0, upperH * 0.5, 0), width * 0.94, upperH, depth * 0.94, bCol, gCol, false, styleIndex + 3)
		buildRooftopEquipment(model, name .. "_CrashedRoof", crashBaseCF * CFrame.new(0, upperH, 0), width * 0.94, depth * 0.94)
		addDamageSmokeAndFire(upperCrash, 2.0, true)

		buildDetailedVehicle(
			model,
			"CrushedTaxiBeneathRubble",
			dirToCenter * CFrame.new(width * 0.25, 0.2, -56) * CFrame.Angles(0, math.rad(42), math.rad(165)),
			if styleIndex % 2 == 0 then "Taxi" else "Truck",
			if styleIndex % 2 == 0 then Color3.fromRGB(246, 198, 42) else Color3.fromRGB(214, 58, 62),
			true
		)
	elseif collapseMode == "TopBlast" then
		local lowerH = height * 0.68
		primaryPart = buildDetailed3DSkyscraperSection(model, name .. "_Blasted", baseCF * CFrame.new(0, lowerH * 0.5, 0), width, lowerH, depth, bCol, gCol, true, styleIndex)
		local topRubble = createPart({
			Name = "ShatteredTopFloor",
			Size = Vector3.new(width * 0.84, height * 0.24, depth * 0.84),
			CFrame = baseCF * CFrame.new(width * 0.08, lowerH + height * 0.12, 0) * CFrame.Angles(math.rad(18), 0, math.rad(-22)),
			Color = Color3.fromRGB(48, 52, 60),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
		for c = 1, 4 do
			local cx = if c <= 2 then -width * 0.35 else width * 0.35
			local cz = if c % 2 == 1 then -depth * 0.35 else depth * 0.35
			createPart({
				Name = "ExposedSteelBeam_" .. tostring(c),
				Size = Vector3.new(1.6, 26, 1.6),
				CFrame = baseCF * CFrame.new(cx, lowerH + 14, cz) * CFrame.Angles(math.rad((c - 2) * 16), 0, math.rad((c - 3) * 14)),
				Color = Color3.fromRGB(92, 56, 44),
				Material = Enum.Material.CorrodedMetal,
				CanCollide = true,
				Parent = model,
			})
		end
		addDamageSmokeAndFire(topRubble, 2.1, true)
	else
		primaryPart = buildDetailed3DSkyscraperSection(model, name .. "_Intact", baseCF * CFrame.new(0, height * 0.5, 0), width, height, depth, bCol, gCol, true, styleIndex)
		buildRooftopEquipment(model, name .. "_Roof", baseCF * CFrame.new(0, height, 0), width, depth)
	end

	model.PrimaryPart = primaryPart
	model.Parent = parent
end

local function buildUrbanStreetFurniture(parent: Instance, segCF: CFrame, segLen: number, segIdx: number)
	createPart({
		Name = "MedianConcreteBarrier_" .. tostring(segIdx),
		Size = Vector3.new(1.6, 2.4, segLen * 0.72),
		CFrame = segCF * CFrame.new(0, 3.8, 0),
		Color = Color3.fromRGB(168, 174, 184),
		Material = Enum.Material.Concrete,
		CanCollide = true,
		Parent = parent,
	})

	if segIdx % 3 == 0 then
		for zBar = -3, 3 do
			createPart({
				Name = string.format("CrosswalkBar_%d_%d", segIdx, zBar),
				Size = Vector3.new(2.6, 0.08, 7.5),
				CFrame = segCF * CFrame.new(zBar * 4.0, 2.75, -segLen * 0.36),
				Color = Color3.fromRGB(246, 248, 252),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = parent,
			})
		end

		local poleCF = segCF * CFrame.new(-16.0, 3.2, -segLen * 0.36)
		createPart({
			Name = "TrafficLightMast_" .. tostring(segIdx),
			Size = Vector3.new(1.1, 16.0, 1.1),
			CFrame = poleCF * CFrame.new(0, 8.0, 0),
			Color = Color3.fromRGB(68, 74, 86),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = parent,
		})
		createPart({
			Name = "TrafficLightArm_" .. tostring(segIdx),
			Size = Vector3.new(11.0, 0.9, 0.9),
			CFrame = poleCF * CFrame.new(5.2, 15.0, 0),
			Color = Color3.fromRGB(68, 74, 86),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = parent,
		})
		local sigColors = { Color3.fromRGB(235, 48, 48), Color3.fromRGB(246, 204, 48), Color3.fromRGB(56, 224, 96) }
		for l = 1, 3 do
			createPart({
				Name = string.format("TrafficSignal_%d_%d", segIdx, l),
				Size = Vector3.new(1.0, 1.0, 0.6),
				CFrame = poleCF * CFrame.new(8.5, 16.5 - l * 1.1, -0.5),
				Color = sigColors[l],
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = parent,
			})
		end
	end

	if segIdx % 2 == 0 then
		local shelterCF = segCF * CFrame.new(17.5, 3.2, 6.0)
		createPart({
			Name = "BusShelterRoof_" .. tostring(segIdx),
			Size = Vector3.new(5.5, 0.6, 12.0),
			CFrame = shelterCF * CFrame.new(0, 6.8, 0),
			Color = Color3.fromRGB(72, 78, 92),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = parent,
		})
		createPart({
			Name = "BusShelterBackGlass_" .. tostring(segIdx),
			Size = Vector3.new(0.4, 6.2, 11.2),
			CFrame = shelterCF * CFrame.new(2.2, 3.1, 0),
			Color = Color3.fromRGB(108, 178, 238),
			Material = Enum.Material.Glass,
			Transparency = 0.45,
			CanCollide = true,
			Parent = parent,
		})
		createPart({
			Name = "BusShelterBench_" .. tostring(segIdx),
			Size = Vector3.new(1.8, 1.4, 7.5),
			CFrame = shelterCF * CFrame.new(0.6, 0.7, 0),
			Color = Color3.fromRGB(186, 118, 62),
			Material = Enum.Material.Wood,
			CanCollide = true,
			Parent = parent,
		})
		createPart({
			Name = "FireHydrant_" .. tostring(segIdx),
			Size = Vector3.new(1.4, 2.8, 1.4),
			CFrame = segCF * CFrame.new(-15.5, 4.6, 12.0),
			Color = Color3.fromRGB(224, 42, 42),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = parent,
		})
		createPart({
			Name = "StreetTrashBin_" .. tostring(segIdx),
			Size = Vector3.new(2.0, 3.2, 2.0),
			CFrame = segCF * CFrame.new(15.5, 4.8, -10.0),
			Color = Color3.fromRGB(48, 118, 72),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = parent,
		})
		createPart({
			Name = "LeaningStreetLamp_" .. tostring(segIdx),
			Size = Vector3.new(0.75, 16.0, 0.75),
			CFrame = segCF * CFrame.new(-16.2, 9.0, -4.0) * CFrame.Angles(math.rad(18), 0, math.rad(-26)),
			Color = Color3.fromRGB(96, 104, 118),
			Material = Enum.Material.Metal,
			CanCollide = true,
			Parent = parent,
		})
	end
end

local function buildStreetDevastationCluster(parent: Instance, name: string, centerCF: CFrame, idx: number)
	local model = Instance.new("Model")
	model.Name = name

	local crater = createPart({
		Name = "RoadBombCrater",
		Size = Vector3.new(20, 0.9, 20),
		CFrame = centerCF * CFrame.new(0, 2.4, 0),
		Color = Color3.fromRGB(38, 34, 32),
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})

	for r = 1, 5 do
		local ang = r * (math.pi * 0.4) + idx
		createPart({
			Name = "ConcreteRubble_" .. tostring(r),
			Size = Vector3.new(5.5 + (r % 3) * 2.5, 2.6 + (r % 2) * 1.5, 4.5 + (r % 3) * 2.0),
			CFrame = centerCF * CFrame.new(math.cos(ang) * 9, 3.2, math.sin(ang) * 9) * CFrame.Angles(math.rad(r * 22), ang, math.rad(r * 15)),
			Color = Color3.fromRGB(78, 82, 92),
			Material = Enum.Material.Concrete,
			CanCollide = true,
			Parent = model,
		})
		if r % 2 == 0 then
			createPart({
				Name = "BrokenGlassPane_" .. tostring(r),
				Size = Vector3.new(6.5, 0.25, 5.2),
				CFrame = centerCF * CFrame.new(-math.cos(ang) * 8, 2.85, math.sin(ang) * 8) * CFrame.Angles(0, r * 0.7, 0),
				Color = Color3.fromRGB(108, 178, 238),
				Material = Enum.Material.Glass,
				Transparency = 0.35,
				Reflectance = 0.3,
				CanCollide = true,
				Parent = model,
			})
		end
	end

	createPart({
		Name = "FoldedStreetlampPole",
		Size = Vector3.new(0.65, 16.0, 0.65),
		CFrame = centerCF * CFrame.new(12, 3.2, -4) * CFrame.Angles(math.rad(78), math.rad(idx * 25), math.rad(12)),
		Color = Color3.fromRGB(108, 116, 128),
		Material = Enum.Material.Metal,
		CanCollide = true,
		Parent = model,
	})

	buildDetailedVehicle(
		model,
		"CrushedOverturnedCar",
		centerCF * CFrame.new(-5, 2.6, 4) * CFrame.Angles(math.rad(18), math.rad(idx * 35), math.rad(172)),
		if idx % 3 == 0 then "Truck" elseif idx % 2 == 0 then "Taxi" else "Sedan",
		if idx % 3 == 0 then Color3.fromRGB(224, 228, 236) elseif idx % 2 == 0 then Color3.fromRGB(246, 198, 42) else Color3.fromRGB(58, 128, 224),
		idx % 2 == 1
	)

	model.PrimaryPart = crater
	model.Parent = parent
end

local function buildGiantMonsterSilhouette(
	parent: Instance,
	name: string,
	pos: Vector3,
	lookTarget: Vector3,
	scaleHeight: number,
	monsterKind: string
)
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.lookAt(Vector3.new(pos.X, T1_Y, pos.Z), Vector3.new(lookTarget.X, T1_Y, lookTarget.Z))
	local s = scaleHeight / 100.0

	local bodyColor = if monsterKind == "Oozaru"
		then Color3.fromRGB(68, 46, 36)
		elseif monsterKind == "KaijuFlame" then Color3.fromRGB(48, 56, 62)
		else Color3.fromRGB(58, 46, 74)
	local eyeColor = if monsterKind == "Oozaru"
		then Color3.fromRGB(255, 42, 42)
		elseif monsterKind == "KaijuFlame" then Color3.fromRGB(255, 132, 36)
		else Color3.fromRGB(218, 64, 255)
	local hornColor = if monsterKind == "Oozaru" then Color3.fromRGB(238, 228, 206) else Color3.fromRGB(255, 118, 42)

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "TitanLeg_" .. tostring(side),
			Size = Vector3.new(16 * s, 38 * s, 18 * s),
			CFrame = cf * CFrame.new(side * 14 * s, 19 * s, 0),
			Color = bodyColor,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
	end

	local torso = createPart({
		Name = "TitanTorso",
		Size = Vector3.new(44 * s, 46 * s, 28 * s),
		CFrame = cf * CFrame.new(0, 56 * s, 0) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = bodyColor,
		Material = Enum.Material.Slate,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "TitanArm_" .. tostring(side),
			Size = Vector3.new(14 * s, 44 * s, 14 * s),
			CFrame = cf * CFrame.new(side * 30 * s, 58 * s, -8 * s) * CFrame.Angles(math.rad(-35), 0, math.rad(side * -14)),
			Color = bodyColor,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = true,
			Parent = model,
		})
	end

	local headCF = cf * CFrame.new(0, 88 * s, -6 * s)
	createPart({
		Name = "TitanHead",
		Size = Vector3.new(26 * s, 24 * s, 26 * s),
		CFrame = headCF,
		Color = bodyColor,
		Material = Enum.Material.Slate,
		CanCollide = true,
		CastShadow = true,
		Parent = model,
	})
	createPart({
		Name = "TitanSnout",
		Size = Vector3.new(16 * s, 10 * s, 16 * s),
		CFrame = headCF * CFrame.new(0, -4 * s, -15 * s),
		Color = if monsterKind == "Oozaru" then Color3.fromRGB(168, 128, 106) else bodyColor,
		Material = Enum.Material.Slate,
		CanCollide = true,
		Parent = model,
	})

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "TitanEye_" .. tostring(side),
			Size = Vector3.new(4.2 * s, 2.5 * s, 1.5 * s),
			CFrame = headCF * CFrame.new(side * 6.5 * s, 3 * s, -13.2 * s),
			Color = eyeColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
	end

	if monsterKind == "Oozaru" then
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = "OozaruEar_" .. tostring(side),
				Size = Vector3.new(5 * s, 11 * s, 8 * s),
				CFrame = headCF * CFrame.new(side * 15 * s, 4 * s, 0) * CFrame.Angles(0, 0, math.rad(side * -22)),
				Color = Color3.fromRGB(168, 128, 106),
				Material = Enum.Material.Slate,
				CanCollide = true,
				Parent = model,
			})
			createPart({
				Name = "OozaruFang_" .. tostring(side),
				Size = Vector3.new(2.2 * s, 4.5 * s, 2.2 * s),
				CFrame = headCF * CFrame.new(side * 4.5 * s, -6 * s, -22 * s),
				Color = hornColor,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = model,
			})
		end
		createPart({
			Name = "OozaruTail",
			Size = Vector3.new(5 * s, 5 * s, 48 * s),
			CFrame = cf * CFrame.new(0, 26 * s, 28 * s) * CFrame.Angles(math.rad(25), math.rad(15), 0),
			Color = bodyColor,
			Material = Enum.Material.Slate,
			CanCollide = true,
			Parent = model,
		})
	else
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = "KaijuHorn_" .. tostring(side),
				Size = Vector3.new(4.5 * s, 22 * s, 4.5 * s),
				CFrame = headCF * CFrame.new(side * 11 * s, 14 * s, -4 * s) * CFrame.Angles(math.rad(-25), 0, math.rad(side * -22)),
				Color = hornColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = model,
			})
		end
		for sp = 1, 5 do
			createPart({
				Name = "KaijuDorsalSpine_" .. tostring(sp),
				Size = Vector3.new(5 * s, (12 - sp) * s, 9 * s),
				CFrame = cf * CFrame.new(0, (72 - sp * 9) * s, 16 * s) * CFrame.Angles(math.rad(35), 0, 0),
				Color = eyeColor,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = model,
			})
		end
	end

	model.PrimaryPart = torso
	model.Parent = parent
end

local function buildUrbanTree(parent: Instance, name: string, pos: Vector3)
	local model = Instance.new("Model")
	model.Name = name
	local trunk = createPart({
		Name = "Trunk",
		Size = Vector3.new(2.2, 8.0, 2.2),
		Position = Vector3.new(pos.X, T1_Y + 4.0, pos.Z),
		Color = Color3.fromRGB(112, 74, 46),
		Material = Enum.Material.Wood,
		CanCollide = true,
		Parent = model,
	})
	createPart({
		Name = "CanopyLower",
		Size = Vector3.new(9.5, 5.5, 9.5),
		Position = Vector3.new(pos.X, T1_Y + 9.2, pos.Z),
		Color = Color3.fromRGB(48, 168, 66),
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		Parent = model,
	})
	createPart({
		Name = "CanopyTop",
		Size = Vector3.new(6.8, 4.2, 6.8),
		Position = Vector3.new(pos.X, T1_Y + 13.0, pos.Z),
		Color = Color3.fromRGB(68, 198, 82),
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		Parent = model,
	})
	model.PrimaryPart = trunk
	model.Parent = parent
end

-- ============================================================================
-- PUBLIC ENTRY POINT: GRAND 1700x1700 4-TIER DRAGON BALL METROPOLIS
-- ============================================================================
function DragonBallWorldBuilder.Build(realWorld: Instance)
	local worldCfg = GameConfig.Worlds.DragonBall
	if not worldCfg then
		return
	end

	local bossPos: Vector3 = worldCfg.BossPosition

	-- ------------------------------------------------------------------------
	-- 1. 4-TIER TERRACED SANDSTONE PLATEAU, CHASM TRENCH & OUTER CITY (Ground Folder)
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("Ground") then
		local groundFolder = Instance.new("Folder")
		groundFolder.Name = "Ground"
		groundFolder.Parent = realWorld

		-- Tier 1 Foundation (Y = -12..2.0, X = 1240..1465, Z = -220..220 -> Top Y = 2.0)
		createPart({
			Name = "Tier1_CapsuleKameValleyFloor",
			Size = Vector3.new(225, 16.0, 440),
			Position = Vector3.new(1352.5, -6.0, 0),
			Color = COLOR_SANDSTONE_TOP,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = groundFolder,
		})

		-- Tier 2 Foundation (Y = -12..14.0, X = 1465..1700, Z = -260..260 -> Top Y = 14.0)
		createPart({
			Name = "Tier2_SaiyanBattlefieldFloor",
			Size = Vector3.new(235, 28.0, 520),
			Position = Vector3.new(1582.5, 0.0, 0),
			Color = COLOR_SANDSTONE_MID,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = groundFolder,
		})

		-- Tier 3 Foundation (Y = -12..28.0, X = 1700..1880, Z = -240..240 -> Top Y = 28.0)
		createPart({
			Name = "Tier3_KarinSacredTerraceFloor",
			Size = Vector3.new(180, 42.0, 480),
			Position = Vector3.new(1790.0, 7.0, 0),
			Color = COLOR_SANDSTONE_TOP,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = groundFolder,
		})

		-- Tier 4 Foundation (Y = -12..44.0, X = 1880..2110, Z = -180..180 -> Top Y = 44.0)
		createPart({
			Name = "Tier4_BossSummitFloor",
			Size = Vector3.new(230, 58.0, 360),
			Position = Vector3.new(1995.0, 15.0, 0),
			Color = COLOR_SANDSTONE_MID,
			Material = Enum.Material.Sandstone,
			CanCollide = true,
			CastShadow = true,
			Parent = groundFolder,
		})

		-- Stepped Sandstone Cliff Facades bordering Tier Risers outside staircase channels
		local cliffWallSpecs = {
			{ Name = "T1_T2_CliffCenter", Pos = Vector3.new(1465, 8.0, 0), Sz = Vector3.new(6, 12.0, 72) },
			{ Name = "T1_T2_CliffNorth", Pos = Vector3.new(1465, 8.0, -170), Sz = Vector3.new(6, 12.0, 175) },
			{ Name = "T1_T2_CliffSouth", Pos = Vector3.new(1465, 8.0, 170), Sz = Vector3.new(6, 12.0, 175) },
			{ Name = "T2_T3_CliffNorth", Pos = Vector3.new(1700, 21.0, -135), Sz = Vector3.new(6, 14.0, 225) },
			{ Name = "T2_T3_CliffSouth", Pos = Vector3.new(1700, 21.0, 135), Sz = Vector3.new(6, 14.0, 225) },
			{ Name = "T3_T4_CliffNorth", Pos = Vector3.new(1880, 36.0, -105), Sz = Vector3.new(6, 16.0, 160) },
			{ Name = "T3_T4_CliffSouth", Pos = Vector3.new(1880, 36.0, 105), Sz = Vector3.new(6, 16.0, 160) },
		}
		for _, cw in ipairs(cliffWallSpecs) do
			createPart({
				Name = cw.Name,
				Size = cw.Sz,
				Position = cw.Pos,
				Color = COLOR_SANDSTONE_DARK,
				Material = Enum.Material.Slate,
				CanCollide = true,
				Parent = groundFolder,
			})
		end

		-- Inter-Tier Grand Stairways (ZERO buried collision: slope ends flush at each higher slab boundary!)
		buildTierTransitionStairway(groundFolder, "Stairway_T1_to_T2_North", 1425, 1465, -60, T1_Y, T2_Y, 44, "Sandstone")
		buildTierTransitionStairway(groundFolder, "Stairway_T1_to_T2_South", 1425, 1465, 60, T1_Y, T2_Y, 44, "Sandstone")
		buildTierTransitionStairway(groundFolder, "Stairway_T2_to_T3_Ancient", 1658, 1700, 0, T2_Y, T3_Y, 42, "Sandstone")
		buildTierTransitionStairway(groundFolder, "Stairway_T3_to_T4_Royal", 1832, 1880, 0, T3_Y, T4_Y, 48, "Royal")

		-- Pair of Ancient Stone Dragon Pillars flanking T2->T3 Stairway Entrance
		buildStoneDragonPillar(groundFolder, "DragonPillar_North", Vector3.new(1656, T2_Y, -26))
		buildStoneDragonPillar(groundFolder, "DragonPillar_South", Vector3.new(1656, T2_Y, 26))

		-- 10 Wide Chasm Escape Ramps around all 4 Tiers (NEVER stuck if falling off any tier!)
		local escapeRamps = {
			{ Name = "Escape_T1_West", Pos = Vector3.new(1240, T1_Y, 0), Dir = Vector3.new(-1, 0, 0), Y = T1_Y },
			{ Name = "Escape_T1_SW", Pos = Vector3.new(1345, T1_Y, 220), Dir = Vector3.new(0, 0, 1), Y = T1_Y },
			{ Name = "Escape_T1_NW", Pos = Vector3.new(1345, T1_Y, -220), Dir = Vector3.new(0, 0, -1), Y = T1_Y },
			{ Name = "Escape_T2_South", Pos = Vector3.new(1585, T2_Y, 260), Dir = Vector3.new(0, 0, 1), Y = T2_Y },
			{ Name = "Escape_T2_North", Pos = Vector3.new(1585, T2_Y, -260), Dir = Vector3.new(0, 0, -1), Y = T2_Y },
			{ Name = "Escape_T3_South", Pos = Vector3.new(1790, T3_Y, 240), Dir = Vector3.new(0, 0, 1), Y = T3_Y },
			{ Name = "Escape_T3_North", Pos = Vector3.new(1790, T3_Y, -240), Dir = Vector3.new(0, 0, -1), Y = T3_Y },
			{ Name = "Escape_T4_South", Pos = Vector3.new(1995, T4_Y, 180), Dir = Vector3.new(0, 0, 1), Y = T4_Y },
			{ Name = "Escape_T4_North", Pos = Vector3.new(1995, T4_Y, -180), Dir = Vector3.new(0, 0, -1), Y = T4_Y },
			{ Name = "Escape_T4_East", Pos = Vector3.new(2110, T4_Y, 0), Dir = Vector3.new(1, 0, 0), Y = T4_Y },
		}
		for _, er in ipairs(escapeRamps) do
			buildAnchoredChasmEscapeRamp(groundFolder, er.Name, er.Pos, er.Dir, er.Y)
		end

		-- Ring 2 Deep Seismic Chasm Floor (Top Y = -12.0, Size = 1140x1140 covering X=1130..2270, Z=-570..570)
		createPart({
			Name = "SeismicChasmAbyssFloor",
			Size = Vector3.new(1140, 4.0, 1140),
			Position = Vector3.new(CENTER_X, CHASM_FLOOR_Y - 2.0, CENTER_Z),
			Color = Color3.fromRGB(34, 30, 40),
			Material = Enum.Material.Slate,
			CanCollide = true,
			CastShadow = false,
			Parent = groundFolder,
		})

		-- Ring 3 Outer Ruined Metropolis Ground Base (1700 x 1700: X=850..2550, Z=-850..850 leaving 1100x1100 Chasm cutout)
		local citySlabs = {
			{ Name = "CityAsphalt_North", Pos = Vector3.new(CENTER_X, 0.0, -700), Sz = Vector3.new(1700, 4.0, 300) },
			{ Name = "CityAsphalt_South", Pos = Vector3.new(CENTER_X, 0.0, 700), Sz = Vector3.new(1700, 4.0, 300) },
			{ Name = "CityAsphalt_West", Pos = Vector3.new(1000, 0.0, CENTER_Z), Sz = Vector3.new(300, 4.0, 1100) },
			{ Name = "CityAsphalt_East", Pos = Vector3.new(2400, 0.0, CENTER_Z), Sz = Vector3.new(300, 4.0, 1100) },
		}
		for _, slab in ipairs(citySlabs) do
			createPart({
				Name = slab.Name,
				Size = slab.Sz,
				Position = slab.Pos,
				Color = Color3.fromRGB(48, 52, 58),
				Material = Enum.Material.Concrete,
				CanCollide = true,
				CastShadow = false,
				Parent = groundFolder,
			})
		end

		-- Retaining Wall around the 1100x1100 Chasm Opening
		local outerWalls = {
			{ Pos = Vector3.new(CENTER_X, -5.0, -550), Sz = Vector3.new(1100, 14, 14) },
			{ Pos = Vector3.new(CENTER_X, -5.0, 550), Sz = Vector3.new(1100, 14, 14) },
			{ Pos = Vector3.new(1150, -5.0, CENTER_Z), Sz = Vector3.new(14, 14, 1100) },
			{ Pos = Vector3.new(2250, -5.0, CENTER_Z), Sz = Vector3.new(14, 14, 1100) },
		}
		for wIdx, ow in ipairs(outerWalls) do
			createPart({
				Name = "CityChasmRetainingWall_" .. tostring(wIdx),
				Size = ow.Sz,
				Position = ow.Pos,
				Color = Color3.fromRGB(64, 58, 54),
				Material = Enum.Material.Slate,
				CanCollide = true,
				Parent = groundFolder,
			})
		end

		-- Connected Cobblestone Trails across all 4 Tiers
		buildCobblestonePath(groundFolder, "Path_T1_PortalToRamps", Vector3.new(1278, T1_Y, 0), Vector3.new(1365, T1_Y, 0), 14, T1_Y)
		buildCobblestonePath(groundFolder, "Path_T1_NorthRamp", Vector3.new(1365, T1_Y, 0), Vector3.new(1425, T1_Y, -60), 11, T1_Y)
		buildCobblestonePath(groundFolder, "Path_T1_SouthRamp", Vector3.new(1365, T1_Y, 0), Vector3.new(1425, T1_Y, 60), 11, T1_Y)
		buildCobblestonePath(groundFolder, "Path_T1_Egg", Vector3.new(1352, T1_Y, 0), Vector3.new(1352, T1_Y, -44), 9, T1_Y)
		buildCobblestonePath(groundFolder, "Path_T1_Capsule", Vector3.new(1365, T1_Y, -44), Vector3.new(1365, T1_Y, -135), 9, T1_Y)
		buildCobblestonePath(groundFolder, "Path_T1_KameOasis", Vector3.new(1355, T1_Y, 0), Vector3.new(1355, T1_Y, 102), 9, T1_Y)

		buildCobblestonePath(groundFolder, "Path_T2_NorthToCenter", Vector3.new(1465, T2_Y, -60), Vector3.new(1658, T2_Y, 0), 12, T2_Y)
		buildCobblestonePath(groundFolder, "Path_T2_SouthToCenter", Vector3.new(1465, T2_Y, 60), Vector3.new(1658, T2_Y, 0), 12, T2_Y)
		buildCobblestonePath(groundFolder, "Path_T2_Mob1", Vector3.new(1525, T2_Y, 45), Vector3.new(1525, T2_Y, 135), 11, T2_Y)
		buildCobblestonePath(groundFolder, "Path_T2_Mob2", Vector3.new(1610, T2_Y, -25), Vector3.new(1610, T2_Y, -145), 11, T2_Y)

		buildCobblestonePath(groundFolder, "Path_T3_MainToRoyal", Vector3.new(1700, T3_Y, 0), Vector3.new(1832, T3_Y, 0), 14, T3_Y)
		buildCobblestonePath(groundFolder, "Path_T3_Altar", Vector3.new(1795, T3_Y, 0), Vector3.new(1795, T3_Y, -45), 11, T3_Y)
		buildCobblestonePath(groundFolder, "Path_T3_Korin", Vector3.new(1775, T3_Y, -45), Vector3.new(1775, T3_Y, -142), 10, T3_Y)
		buildCobblestonePath(groundFolder, "Path_T3_Mob3", Vector3.new(1765, T3_Y, 0), Vector3.new(1765, T3_Y, 95), 11, T3_Y)
		buildCobblestonePath(groundFolder, "Path_T3_Secondary", Vector3.new(1765, T3_Y, 95), Vector3.new(1765, T3_Y, 164), 10, T3_Y)

		buildCobblestonePath(groundFolder, "Path_T4_BossApproach", Vector3.new(1880, T4_Y, 0), Vector3.new(1923, T4_Y, 0), 16, T4_Y)

		-- Return to Lobby Portal on Tier 1 at Vector3.new(1278, 2, 0)
		createGlowingGroundRing({
			Parent = groundFolder,
			Name = "ReturnLobbyPortal",
			Position = Vector3.new(1278, T1_Y, 0),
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

	-- ------------------------------------------------------------------------
	-- 2. TIER-BASED LANDMARKS (Capsule HQ, Kame Oasis, Korin, Kami's Lookout, 7-DB Altar, Mountains, Sky Beams)
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("PlateauLandmarks") then
		local landmarksFolder = Instance.new("Folder")
		landmarksFolder.Name = "PlateauLandmarks"
		landmarksFolder.Parent = realWorld

		-- TIER 1 (Y = 2.0): Capsule Corp HQ Complex & Tropical Kame House Oasis
		buildCapsuleDomeComplex(landmarksFolder, "CapsuleCorp_MainHQ", Vector3.new(1365, T1_Y, -155), 20, Color3.fromRGB(52, 138, 245), false, true)
		buildCapsuleDomeComplex(landmarksFolder, "CapsuleDome_DamagedWest", Vector3.new(1312, T1_Y, -112), 13, Color3.fromRGB(238, 62, 68), true, false)
		buildCapsuleDomeComplex(landmarksFolder, "CapsuleDome_DamagedEast", Vector3.new(1418, T1_Y, -165), 14, Color3.fromRGB(246, 198, 56), true, false)
		buildKameHouseOasis(landmarksFolder, Vector3.new(1355, T1_Y, 145))

		-- TIER 2 (Y = 14.0): Mushroom Rocks & Desert Cacti around MobZones 1 & 2
		local t2Mushrooms = {
			Vector3.new(1495, T2_Y, 210), Vector3.new(1585, T2_Y, 200), Vector3.new(1655, T2_Y, 165),
			Vector3.new(1515, T2_Y, -195), Vector3.new(1645, T2_Y, -210), Vector3.new(1560, T2_Y, -55),
		}
		for mIdx, mp in ipairs(t2Mushrooms) do
			buildMushroomRock(landmarksFolder, "T2_MushroomRock_" .. tostring(mIdx), mp, 0.8 + (mIdx % 3) * 0.25)
		end
		for c = 1, 10 do
			local cx = 1485 + (c * 21) % 190
			local cz = if c % 2 == 0 then 65 + (c * 19) % 145 else -65 - (c * 17) % 145
			if (Vector3.new(cx, T2_Y, cz) - Vector3.new(1525, T2_Y, 135)).Magnitude > 30 and (Vector3.new(cx, T2_Y, cz) - Vector3.new(1610, T2_Y, -145)).Magnitude > 30 then
				buildDesertCactusAndBush(landmarksFolder, "T2_DesertCactus_" .. tostring(c), Vector3.new(cx, T2_Y, cz), 1.0, c)
			end
		end

		-- TIER 3 (Y = 28.0): 220+ Stud Korin Tower, Floating Kami's Lookout, 7-Dragon Balls Altar & Secondary Courtyard
		buildKorinTower(landmarksFolder, Vector3.new(1775, T3_Y, -165))
		buildKamisLookout(landmarksFolder, Vector3.new(1775, T3_Y + 236, -165))
		buildSevenDragonBallsAltar(landmarksFolder, Vector3.new(1795, T3_Y, -45))
		buildTenkaichiCourtyard(landmarksFolder, "TenkaichiSecondaryCourtyard", Vector3.new(1765, T3_Y, 185), 42, 42, false, nil)

		-- TIER 4 SUMMIT HORIZON (Y = 44.0): Colossal Sandstone Mountain Spires & Sweeping Ridges (160..250 studs tall!)
		buildToweringMesaSpire(landmarksFolder, "SummitMesa_EastCenterBackdrop", Vector3.new(2065, T4_Y, 0), 68, 250, 8)
		buildToweringMesaSpire(landmarksFolder, "SummitMesa_EastNorthPeak", Vector3.new(2035, T4_Y, -125), 58, 215, 22)
		buildToweringMesaSpire(landmarksFolder, "SummitMesa_EastSouthPeak", Vector3.new(2035, T4_Y, 125), 58, 210, -22)
		buildToweringMesaSpire(landmarksFolder, "PlateauMesa_T2NorthTower", Vector3.new(1520, T2_Y, -220), 48, 175, -14)
		buildToweringMesaSpire(landmarksFolder, "PlateauMesa_T2SouthTower", Vector3.new(1645, T2_Y, 215), 48, 168, 26)
		buildToweringMesaSpire(landmarksFolder, "PlateauMesa_T3NorthCrag", Vector3.new(1845, T3_Y, -195), 52, 188, -18)

		buildSandstoneMountainRidge(landmarksFolder, "SummitEastHorizonRidge", {
			{ Pos = Vector3.new(2040, T4_Y, -165), W = 60, D = 50, H = 185, Yaw = -28 },
			{ Pos = Vector3.new(2075, T4_Y, -95), W = 54, D = 56, H = 225, Yaw = -10 },
			{ Pos = Vector3.new(2075, T4_Y, 95), W = 54, D = 56, H = 220, Yaw = 10 },
			{ Pos = Vector3.new(2040, T4_Y, 165), W = 60, D = 50, H = 180, Yaw = 28 },
		})

		-- 4 Multicolor Sky Energy Beams hitting down across all 4 Tiers
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_CyanT1", Vector3.new(1315, T1_Y + 20, -115), Color3.fromRGB(64, 224, 255), 5.5)
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_GoldT2", Vector3.new(1520, T2_Y + 145, -220), Color3.fromRGB(255, 214, 52), 6.5)
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_GalickT3", Vector3.new(1845, T3_Y + 155, -195), Color3.fromRGB(178, 72, 255), 6.0)
		buildSkyEnergyBeam(landmarksFolder, "SkyBeam_EmeraldT4", Vector3.new(2035, T4_Y + 175, 125), Color3.fromRGB(72, 245, 128), 6.5)
	end

	-- ------------------------------------------------------------------------
	-- 3. TIER 4 MAIN BOSS ARENA: 84 x 84 GRAND TENKAICHI BUDOKAI AT (1965, 44, 0)
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("BossArena") then
		buildTenkaichiCourtyard(realWorld, "BossArena", bossPos, T4_Y, 84, true, worldCfg)
	end

	-- ------------------------------------------------------------------------
	-- 4. TIER 1 SAIYAN POD EGG PEDESTAL AT (1352, 5, -44)
	-- ------------------------------------------------------------------------
	local eggCfg = GameConfig.Gacha and GameConfig.Gacha.Eggs and (GameConfig.Gacha.Eggs :: any)["DragonBall"]
	if eggCfg and not realWorld:FindFirstChild("EggPedestal") then
		buildEggPedestal(realWorld, eggCfg, worldCfg.Boss.Color)
	end

	-- ------------------------------------------------------------------------
	-- 5. 3 MULTI-TIER MOB ZONES & CRASHED SAIYAN SPACE PODS (T2 Y=14, T3 Y=28)
	-- ------------------------------------------------------------------------
	if worldCfg.MobZones and not realWorld:FindFirstChild("MobZones") then
		local mzFolder = Instance.new("Folder")
		mzFolder.Name = "MobZones"
		mzFolder.Parent = realWorld
		for idx, zonePos in ipairs(worldCfg.MobZones) do
			local tierFloorY = if idx <= 2 then T2_Y else T3_Y
			createPart({
				Name = "MobZone_" .. tostring(idx),
				Size = Vector3.new(0.16, 36, 36),
				CFrame = CFrame.new(zonePos.X, tierFloorY + 0.08, zonePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = worldCfg.RegularEnemy.Color,
				Material = Enum.Material.Neon,
				Transparency = 0.72,
				CanCollide = false,
				CastShadow = false,
				Shape = Enum.PartType.Cylinder,
				Parent = mzFolder,
			})

			buildSaiyanPodCrater(mzFolder, idx, zonePos, tierFloorY)

			for b = 1, 3 do
				local bAng = (b - 1) * (math.pi * 2 / 3) + idx
				createPart({
					Name = string.format("ZoneBoulder_%d_%d", idx, b),
					Size = Vector3.new(7 + b, 4.5 + b, 6 + b),
					CFrame = CFrame.new(zonePos.X + math.cos(bAng) * 26, tierFloorY + 2.0, zonePos.Z + math.sin(bAng) * 26)
						* CFrame.Angles(0, math.rad(b * 35), math.rad(8)),
					Color = COLOR_SANDSTONE_DARK,
					Material = Enum.Material.Sandstone,
					CanCollide = true,
					Parent = mzFolder,
				})
			end
		end
	end

	-- ------------------------------------------------------------------------
	-- 6. OUTER 1700x1700 RUINED METROPOLIS: BRIDGES, HIGHWAYS (R=625), 32 SKYSCRAPERS & KAIJU
	-- ------------------------------------------------------------------------
	if not realWorld:FindFirstChild("ChasmAndRuinedMetropolis") then
		local outerFolder = Instance.new("Folder")
		outerFolder.Name = "ChasmAndRuinedMetropolis"
		outerFolder.Parent = realWorld

		-- 4 Snapped Bridges Overhanging Chasm Rim (X = 1150..2250, Z = -550..550)
		buildBrokenOverpassBridge(outerFolder, "BrokenBridge_West", Vector3.new(1152, T1_Y, -110), 90, true)
		buildBrokenOverpassBridge(outerFolder, "BrokenBridge_North", Vector3.new(1785, T1_Y, -548), 0, true)
		buildBrokenOverpassBridge(outerFolder, "BrokenBridge_South", Vector3.new(1615, T1_Y, 548), 180, true)
		buildBrokenOverpassBridge(outerFolder, "BrokenBridge_East", Vector3.new(2248, T1_Y, 120), -90, true)

		-- Curved Solid Highway Loop (Radius = 625 studs, 24 segments) + Street Furniture & 48+ Vehicles
		local roadSegs = 24
		local loopRadius = 625.0
		local vehicleColors = {
			Color3.fromRGB(246, 198, 42),
			Color3.fromRGB(58, 128, 224),
			Color3.fromRGB(234, 238, 244),
			Color3.fromRGB(214, 58, 62),
			Color3.fromRGB(86, 94, 108),
		}

		for s = 1, roadSegs do
			local a1 = (s - 1) * ((math.pi * 2) / roadSegs)
			local a2 = s * ((math.pi * 2) / roadSegs)
			local p1 = Vector3.new(CENTER_X + math.cos(a1) * loopRadius, T1_Y, CENTER_Z + math.sin(a1) * loopRadius)
			local p2 = Vector3.new(CENTER_X + math.cos(a2) * loopRadius, T1_Y, CENTER_Z + math.sin(a2) * loopRadius)
			local segCenter = (p1 + p2) * 0.5
			local segDelta = p2 - p1
			local segLen = segDelta.Magnitude
			local segCF = CFrame.lookAt(segCenter, p2)

			local isGap = (s == 1 or s == 13 or s == 7 or s == 19)
			if not isGap then
				createPart({
					Name = "HighwayLoopDeck_" .. tostring(s),
					Size = Vector3.new(32, 1.8, segLen + 4),
					CFrame = segCF * CFrame.new(0, 1.8, 0),
					Color = Color3.fromRGB(54, 58, 66),
					Material = Enum.Material.Concrete,
					CanCollide = true,
					CastShadow = true,
					Parent = outerFolder,
				})
				createPart({
					Name = "HighwayLaneDash_" .. tostring(s),
					Size = Vector3.new(0.8, 0.08, segLen * 0.55),
					CFrame = segCF * CFrame.new(7.5, 2.75, 0),
					Color = Color3.fromRGB(240, 242, 248),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					Parent = outerFolder,
				})
				createPart({
					Name = "HighwayLaneDashB_" .. tostring(s),
					Size = Vector3.new(0.8, 0.08, segLen * 0.55),
					CFrame = segCF * CFrame.new(-7.5, 2.75, 0),
					Color = Color3.fromRGB(240, 242, 248),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					Parent = outerFolder,
				})
				for _, side in ipairs({ -1, 1 }) do
					createPart({
						Name = string.format("HighwaySidewalk_%d_%d", s, side),
						Size = Vector3.new(5.0, 2.4, segLen + 4),
						CFrame = segCF * CFrame.new(side * 18.0, 2.1, 0),
						Color = Color3.fromRGB(168, 174, 184),
						Material = Enum.Material.Concrete,
						CanCollide = true,
						Parent = outerFolder,
					})
				end

				buildUrbanStreetFurniture(outerFolder, segCF, segLen, s)

				local vKind1 = if s % 4 == 0 then "Bus" elseif s % 2 == 0 then "Taxi" else "Sedan"
				local vKind2 = if s % 5 == 0 then "Truck" else "Taxi"
				local vColor1 = vehicleColors[(s % #vehicleColors) + 1]
				local vColor2 = vehicleColors[((s + 2) % #vehicleColors) + 1]
				buildDetailedVehicle(
					outerFolder,
					"TrafficVehicleA_" .. tostring(s),
					segCF * CFrame.new(-7.0, 2.7, -8.0) * CFrame.Angles(0, math.rad((s % 3 - 1) * 18), if s % 5 == 0 then math.rad(165) else 0),
					vKind1,
					vColor1,
					s % 4 == 0
				)
				buildDetailedVehicle(
					outerFolder,
					"TrafficVehicleB_" .. tostring(s),
					segCF * CFrame.new(7.5, 2.7, 10.0) * CFrame.Angles(0, math.rad((s % 4 - 1.5) * 22), 0),
					vKind2,
					vColor2,
					s % 6 == 0
				)

				if s % 2 == 1 then
					buildStreetDevastationCluster(outerFolder, "StreetDevastation_" .. tostring(s), segCF, s)
				end
			else
				createPart({
					Name = "HighwayBlastCrater_" .. tostring(s),
					Size = Vector3.new(44, 1.2, 44),
					Position = Vector3.new(segCenter.X, T1_Y + 0.6, segCenter.Z),
					Color = Color3.fromRGB(64, 54, 48),
					Material = Enum.Material.Slate,
					CanCollide = true,
					Parent = outerFolder,
				})
				buildStreetDevastationCluster(outerFolder, "GapDevastation_" .. tostring(s), segCF, s)
			end

			if s % 2 == 1 then
				buildUrbanTree(outerFolder, "UrbanTree_" .. tostring(s), (segCF * CFrame.new(25, 0, 0)).Position)
			end
		end

		-- 32 Detailed 3D Solid Skyscrapers Ringing the 1700 x 1700 City Perimeter (R = 685..795)
		local buildingRingSpecs = {
			-- North Skyline (Z = -715..-790)
			{ X = 1020, Z = -745, W = 54, D = 48, H = 142, Yaw = 12, Mode = "Intact" },
			{ X = 1205, Z = -760, W = 50, D = 46, H = 122, Yaw = -15, Mode = "ToppledAcrossRoad" },
			{ X = 1395, Z = -735, W = 56, D = 50, H = 152, Yaw = 18, Mode = "HeavyTilt" },
			{ X = 1595, Z = -770, W = 58, D = 52, H = 145, Yaw = -8, Mode = "SnappedInHalf" },
			{ X = 1790, Z = -740, W = 54, D = 48, H = 158, Yaw = 22, Mode = "HeavyTilt" },
			{ X = 1985, Z = -760, W = 52, D = 48, H = 128, Yaw = -20, Mode = "TopBlast" },
			{ X = 2175, Z = -735, W = 54, D = 50, H = 148, Yaw = 14, Mode = "ToppledAcrossRoad" },
			{ X = 2365, Z = -755, W = 52, D = 48, H = 136, Yaw = -16, Mode = "SnappedInHalf" },
			-- South Skyline (Z = 715..790)
			{ X = 1020, Z = 745, W = 54, D = 48, H = 138, Yaw = -15, Mode = "HeavyTilt" },
			{ X = 1210, Z = 760, W = 52, D = 48, H = 118, Yaw = 16, Mode = "SnappedInHalf" },
			{ X = 1405, Z = 735, W = 56, D = 50, H = 130, Yaw = -24, Mode = "ToppledAcrossRoad" },
			{ X = 1605, Z = 770, W = 56, D = 50, H = 155, Yaw = 8, Mode = "TopBlast" },
			{ X = 1800, Z = 740, W = 54, D = 48, H = 126, Yaw = 20, Mode = "HeavyTilt" },
			{ X = 1995, Z = 760, W = 54, D = 50, H = 145, Yaw = -12, Mode = "SnappedInHalf" },
			{ X = 2185, Z = 735, W = 52, D = 48, H = 132, Yaw = 26, Mode = "Intact" },
			{ X = 2365, Z = 755, W = 50, D = 46, H = 142, Yaw = -18, Mode = "HeavyTilt" },
			-- West Skyline (X = 890..965)
			{ X = 915, Z = -555, W = 50, D = 54, H = 135, Yaw = 8, Mode = "HeavyTilt" },
			{ X = 900, Z = -370, W = 48, D = 50, H = 118, Yaw = -14, Mode = "ToppledAcrossRoad" },
			{ X = 925, Z = -180, W = 50, D = 52, H = 140, Yaw = 12, Mode = "SnappedInHalf" },
			{ X = 910, Z = 10, W = 48, D = 50, H = 148, Yaw = -10, Mode = "HeavyTilt" },
			{ X = 895, Z = 200, W = 52, D = 54, H = 124, Yaw = 18, Mode = "TopBlast" },
			{ X = 925, Z = 385, W = 50, D = 48, H = 112, Yaw = -12, Mode = "Intact" },
			{ X = 905, Z = 570, W = 48, D = 48, H = 128, Yaw = 22, Mode = "SnappedInHalf" },
			{ X = 945, Z = -675, W = 48, D = 48, H = 122, Yaw = 30, Mode = "TopBlast" },
			-- East Skyline (X = 2435..2510)
			{ X = 2475, Z = -545, W = 52, D = 54, H = 158, Yaw = -10, Mode = "Intact" },
			{ X = 2495, Z = -355, W = 50, D = 52, H = 134, Yaw = 16, Mode = "SnappedInHalf" },
			{ X = 2465, Z = -165, W = 54, D = 58, H = 162, Yaw = 5, Mode = "HeavyTilt" },
			{ X = 2485, Z = 25, W = 50, D = 52, H = 142, Yaw = -18, Mode = "ToppledAcrossRoad" },
			{ X = 2475, Z = 215, W = 52, D = 56, H = 126, Yaw = 14, Mode = "HeavyTilt" },
			{ X = 2455, Z = 405, W = 50, D = 48, H = 130, Yaw = -22, Mode = "TopBlast" },
			{ X = 2485, Z = 580, W = 48, D = 50, H = 138, Yaw = 18, Mode = "SnappedInHalf" },
			{ X = 2445, Z = -675, W = 48, D = 48, H = 128, Yaw = -32, Mode = "SnappedInHalf" },
		}
		for bIdx, bs in ipairs(buildingRingSpecs) do
			buildCitySkyscraper(
				outerFolder,
				"CitySkyscraper_" .. tostring(bIdx),
				Vector3.new(bs.X, T1_Y, bs.Z),
				bs.W,
				bs.D,
				bs.H,
				bs.Yaw,
				bIdx,
				bs.Mode
			)
		end

		-- 3 Giant Kaiju & Great Ape Oozaru Titans at the 1700x1700 Perimeter Corners
		buildGiantMonsterSilhouette(
			outerFolder,
			"Titan_GreatApeOozaru",
			Vector3.new(2335, T1_Y, -625),
			Vector3.new(CENTER_X, T1_Y, CENTER_Z),
			130,
			"Oozaru"
		)
		buildGiantMonsterSilhouette(
			outerFolder,
			"Titan_HornedKaijuWest",
			Vector3.new(1055, T1_Y, -635),
			Vector3.new(CENTER_X, T1_Y, CENTER_Z),
			120,
			"KaijuFlame"
		)
		buildGiantMonsterSilhouette(
			outerFolder,
			"Titan_HornedKaijuSouthEast",
			Vector3.new(2320, T1_Y, 630),
			Vector3.new(CENTER_X, T1_Y, CENTER_Z),
			125,
			"KaijuVoid"
		)
	end
end

return DragonBallWorldBuilder
