--!strict

local VillageBuildUtils = {}

export type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame?,
	Position: Vector3?,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	CanTouch: boolean?,
	CanQuery: boolean?,
	CastShadow: boolean?,
	Decor: boolean?,
	Transparency: number?,
	Shape: Enum.PartType?,
	Parent: Instance,
}

export type GroundRingSpec = {
	Parent: Instance,
	Name: string,
	Position: Vector3,
	Diameter: number,
	RingColor: Color3,
	Title: string,
	Subtitle: string?,
	ActionText: string,
	StationType: string?,
	SkipInteractables: boolean?,
	ExtraAttributes: { [string]: any }?,
}

VillageBuildUtils.Palette = {
	ValleyFloorA = Color3.fromRGB(46, 51, 66),
	ValleyFloorB = Color3.fromRGB(56, 62, 78),
	CobbleDark = Color3.fromRGB(58, 64, 80),
	CobbleMid = Color3.fromRGB(78, 85, 102),
	CobbleLight = Color3.fromRGB(100, 108, 126),
	StoneDark = Color3.fromRGB(50, 55, 68),
	StoneMid = Color3.fromRGB(74, 80, 96),
	StoneTrim = Color3.fromRGB(102, 110, 128),
	CliffBasalt = Color3.fromRGB(46, 51, 62),
	CliffSlate = Color3.fromRGB(64, 70, 84),
	CliffHighlight = Color3.fromRGB(84, 91, 108),
	GrassDark = Color3.fromRGB(44, 68, 40),
	GrassMid = Color3.fromRGB(60, 90, 50),
	MossDark = Color3.fromRGB(46, 78, 42),
	VineGreen = Color3.fromRGB(56, 102, 48),
	PineDark = Color3.fromRGB(34, 60, 36),
	PineMid = Color3.fromRGB(46, 78, 46),
	WoodDark = Color3.fromRGB(66, 46, 34),
	WoodMid = Color3.fromRGB(96, 68, 46),
	WoodWarm = Color3.fromRGB(124, 88, 58),
	PlasterDark = Color3.fromRGB(114, 100, 86),
	PlasterWarm = Color3.fromRGB(138, 118, 98),
	BrickAged = Color3.fromRGB(112, 68, 56),
	RoofSlate = Color3.fromRGB(42, 48, 60),
	RoofTile = Color3.fromRGB(56, 64, 80),
	IronDark = Color3.fromRGB(36, 40, 50),
	SteelMid = Color3.fromRGB(116, 124, 140),
	RopeTan = Color3.fromRGB(154, 124, 88),
	CanvasOlive = Color3.fromRGB(96, 102, 72),
	CanvasBurgundy = Color3.fromRGB(140, 48, 56),
	CanvasCream = Color3.fromRGB(186, 168, 138),
	CanvasOchre = Color3.fromRGB(182, 128, 52),
	CanvasTeal = Color3.fromRGB(52, 114, 120),
	BannerTattered = Color3.fromRGB(68, 42, 48),
	NeonCyan = Color3.fromRGB(0, 238, 255),
	NeonBlueFlame = Color3.fromRGB(48, 178, 255),
	NeonPurple = Color3.fromRGB(182, 72, 255),
	NeonMagenta = Color3.fromRGB(238, 64, 210),
	NeonAmber = Color3.fromRGB(255, 178, 66),
	NeonGold = Color3.fromRGB(255, 214, 96),
	NeonFire = Color3.fromRGB(255, 118, 36),
	NeonEmerald = Color3.fromRGB(64, 238, 124),
	TextStroke = Color3.fromRGB(12, 14, 22),
}

local P = VillageBuildUtils.Palette

function VillageBuildUtils.CreatePart(props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Size = props.Size
	if props.CFrame then
		part.CFrame = props.CFrame
	elseif props.Position then
		part.Position = props.Position
	end
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.Slate
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = if props.Anchored ~= nil then props.Anchored else true

	if props.Decor then
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = if props.CastShadow ~= nil then props.CastShadow else false
	else
		local collide = if props.CanCollide ~= nil then props.CanCollide else true
		part.CanCollide = collide
		part.CanTouch = if props.CanTouch ~= nil then props.CanTouch else collide
		part.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
		part.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	end

	part.Transparency = props.Transparency or 0
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

function VillageBuildUtils.CreateWedge(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	CanCollide: boolean?,
	CanTouch: boolean?,
	CanQuery: boolean?,
	CastShadow: boolean?,
	Decor: boolean?,
	Transparency: number?,
	Parent: Instance,
}): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = props.Name or "Wedge"
	wedge.Size = props.Size
	wedge.CFrame = props.CFrame
	wedge.Color = props.Color
	wedge.Material = props.Material or Enum.Material.Slate
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Anchored = true

	if props.Decor then
		wedge.CanCollide = false
		wedge.CanTouch = false
		wedge.CanQuery = false
		wedge.CastShadow = if props.CastShadow ~= nil then props.CastShadow else false
	else
		local collide = if props.CanCollide ~= nil then props.CanCollide else true
		wedge.CanCollide = collide
		wedge.CanTouch = if props.CanTouch ~= nil then props.CanTouch else collide
		wedge.CanQuery = if props.CanQuery ~= nil then props.CanQuery else true
		wedge.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	end

	wedge.Transparency = props.Transparency or 0
	wedge.Parent = props.Parent
	return wedge
end

function VillageBuildUtils.CreateCylinder(
	parent: Instance,
	name: string,
	cf: CFrame,
	radius: number,
	height: number,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	transparency: number?,
	castShadow: boolean?
): Part
	local col = if canCollide ~= nil then canCollide else true
	return VillageBuildUtils.CreatePart({
		Name = name,
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material or Enum.Material.Slate,
		CanCollide = col,
		CanTouch = col,
		CanQuery = col,
		CastShadow = castShadow,
		Transparency = transparency,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
end

function VillageBuildUtils.AddPointLight(
	parent: BasePart,
	color: Color3,
	brightness: number,
	range: number,
	shadows: boolean?
): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = if shadows ~= nil then shadows else false
	light.Parent = parent
	return light
end

function VillageBuildUtils.AddFireFX(parent: BasePart, c1: Color3, c2: Color3, rate: number, sizeMax: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "FlameMotes"
	emitter.Color = ColorSequence.new(c1, c2)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeMax * 0.55),
		NumberSequenceKeypoint.new(0.45, sizeMax),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.6, 1.35)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(3.5, 7.5)
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.Acceleration = Vector3.new(0, 4, 0)
	emitter.Parent = parent

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "EmberSparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 240, 175), c1)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 0.02),
	})
	sparks.Lifetime = NumberRange.new(0.9, 1.9)
	sparks.Rate = math.max(4, math.floor(rate * 0.45))
	sparks.Speed = NumberRange.new(5, 11)
	sparks.SpreadAngle = Vector2.new(28, 28)
	sparks.Acceleration = Vector3.new(0, 3, 0)
	sparks.Parent = parent
end

function VillageBuildUtils.AddSmokeFX(parent: BasePart, rate: number, sizeStart: number)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "ChimneySmoke"
	smoke.Color = ColorSequence.new(Color3.fromRGB(115, 122, 136), Color3.fromRGB(64, 68, 78))
	smoke.LightInfluence = 0.65
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(0.5, sizeStart * 1.9),
		NumberSequenceKeypoint.new(1, sizeStart * 2.8),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.54),
		NumberSequenceKeypoint.new(0.6, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(2.8, 4.6)
	smoke.Rate = rate
	smoke.Speed = NumberRange.new(2.2, 4.0)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.Acceleration = Vector3.new(0.6, 1.2, -0.4)
	smoke.Parent = parent
end

function VillageBuildUtils.AddMagicMotes(parent: BasePart, color: Color3, rate: number, size: number, speed: number)
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "ArcaneMotes"
	motes.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), color)
	motes.LightEmission = 1
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(0.6, size * 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.Lifetime = NumberRange.new(1.2, 2.5)
	motes.Rate = rate
	motes.Speed = NumberRange.new(speed * 0.6, speed * 1.3)
	motes.SpreadAngle = Vector2.new(24, 24)
	motes.Acceleration = Vector3.new(0, 1.5, 0)
	motes.Parent = parent
end

function VillageBuildUtils.AttachFloatingLabel(
	adornee: BasePart,
	title: string,
	_subtitle: string?,
	titleColor: Color3,
	worldOffset: Vector3,
	maxDist: number?
): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "StationLabel"
	bb.Adornee = adornee
	bb.AlwaysOnTop = false
	bb.MaxDistance = maxDist or 54
	bb.Size = UDim2.fromOffset(210, 34)
	bb.StudsOffsetWorldSpace = worldOffset

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.fromScale(1, 1)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = titleColor
	titleLbl.Text = title
	titleLbl.Parent = bb

	local s1 = Instance.new("UIStroke")
	s1.Color = P.TextStroke
	s1.Thickness = 2.8
	s1.Parent = titleLbl

	bb.Parent = adornee
	return bb
end

function VillageBuildUtils.AttachInteractables(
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
		prompt.MaxActivationDistance = 15
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
	end

	if not part:FindFirstChildOfClass("ClickDetector") then
		local cd = Instance.new("ClickDetector")
		cd.MaxActivationDistance = maxClickDist or 28
		cd.Parent = part
	end
end

function VillageBuildUtils.CreateGlowingGroundRing(spec: GroundRingSpec): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = spec.Name

	local groundY = spec.Position.Y
	local cx = spec.Position.X
	local cz = spec.Position.Z
	local diameter = spec.Diameter
	local radius = diameter * 0.5

	local triggerDisc = VillageBuildUtils.CreatePart({
		Name = "RingTrigger",
		Size = Vector3.new(0.18, diameter, diameter),
		CFrame = CFrame.new(cx, groundY + 0.09, cz) * CFrame.Angles(0, 0, math.rad(90)),
		Color = spec.RingColor,
		Material = Enum.Material.Neon,
		Transparency = 0.72,
		CanCollide = false,
		CanTouch = true,
		CanQuery = true,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	local segCount = 20
	local segLen = 2 * radius * math.sin(math.pi / segCount) + 0.16
	for i = 1, segCount do
		local angle = (i - 1) * ((math.pi * 2) / segCount)
		local segPos = Vector3.new(cx + math.cos(angle) * radius, groundY + 0.14, cz + math.sin(angle) * radius)
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		VillageBuildUtils.CreatePart({
			Name = "Rim_" .. tostring(i),
			Size = Vector3.new(0.5, 0.24, segLen),
			CFrame = CFrame.lookAt(segPos, segPos + tangent),
			Color = spec.RingColor,
			Material = Enum.Material.Neon,
			Decor = true,
			Parent = model,
		})
	end

	local innerRadius = radius * 0.78
	local innerSegLen = 2 * innerRadius * math.sin(math.pi / segCount) + 0.12
	for i = 1, segCount do
		local angle = (i - 1) * ((math.pi * 2) / segCount)
		local segPos = Vector3.new(cx + math.cos(angle) * innerRadius, groundY + 0.11, cz + math.sin(angle) * innerRadius)
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		VillageBuildUtils.CreatePart({
			Name = "InnerRim_" .. tostring(i),
			Size = Vector3.new(0.22, 0.15, innerSegLen),
			CFrame = CFrame.lookAt(segPos, segPos + tangent),
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			Decor = true,
			Parent = model,
		})
	end

	local beamAnchor = VillageBuildUtils.CreatePart({
		Name = "AuraAnchor",
		Size = Vector3.new(0.25, 0.25, 0.25),
		Position = Vector3.new(cx, groundY + 0.18, cz),
		Color = spec.RingColor,
		Transparency = 1,
		Decor = true,
		Parent = model,
	})

	local att0 = Instance.new("Attachment")
	att0.Name = "AuraBottom"
	att0.Position = Vector3.new(0, 0, 0)
	att0.Parent = beamAnchor

	local att1 = Instance.new("Attachment")
	att1.Name = "AuraTop"
	att1.Position = Vector3.new(0, 3.4, 0)
	att1.Parent = beamAnchor

	local auraBeam = Instance.new("Beam")
	auraBeam.Name = "RingGlowAura"
	auraBeam.Attachment0 = att0
	auraBeam.Attachment1 = att1
	auraBeam.FaceCamera = true
	auraBeam.LightEmission = 1
	auraBeam.Width0 = diameter * 0.94
	auraBeam.Width1 = diameter * 1.04
	auraBeam.Color = ColorSequence.new(spec.RingColor)
	auraBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.85),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	auraBeam.Parent = beamAnchor

	VillageBuildUtils.AttachFloatingLabel(beamAnchor, spec.Title, spec.Subtitle, spec.RingColor, Vector3.new(0, 3.6, 0), 48)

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
		VillageBuildUtils.AttachInteractables(triggerDisc, spec.ActionText, spec.Title, attrs, 30)
	end

	model.PrimaryPart = triggerDisc
	model.Parent = spec.Parent
	return model, triggerDisc
end

-- Walkable staircase from bottomCenter to topCenter (smooth invisible ramp + carved stone/wood steps)
function VillageBuildUtils.BuildWalkableStairs(
	parent: Instance,
	name: string,
	bottomCenter: Vector3,
	topCenter: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material,
	addRailings: boolean?
): Model
	local m = Instance.new("Model")
	m.Name = name

	local dx = topCenter.X - bottomCenter.X
	local dz = topCenter.Z - bottomCenter.Z
	local rise = topCenter.Y - bottomCenter.Y
	local run = math.sqrt(dx * dx + dz * dz)
	if run < 0.5 or math.abs(rise) < 0.2 then
		return m
	end

	local dir = Vector3.new(dx, 0, dz).Unit
	local midFlat = Vector3.new((bottomCenter.X + topCenter.X) * 0.5, bottomCenter.Y + rise * 0.5, (bottomCenter.Z + topCenter.Z) * 0.5)
	local slopeCF = CFrame.lookAt(midFlat, midFlat - dir)

	VillageBuildUtils.CreateWedge({
		Name = "WalkRamp",
		Size = Vector3.new(width, rise, run),
		CFrame = slopeCF,
		Color = color,
		Material = material,
		CanCollide = true,
		CastShadow = false,
		Transparency = 1,
		Parent = m,
	})

	VillageBuildUtils.CreateWedge({
		Name = "StairCore",
		Size = Vector3.new(math.max(1, width - 0.6), math.max(0.4, rise - 0.25), run),
		CFrame = slopeCF * CFrame.new(0, -0.15, 0),
		Color = P.StoneDark,
		Material = Enum.Material.Slate,
		Decor = true,
		CastShadow = true,
		Parent = m,
	})

	local stepCount = math.max(5, math.ceil(rise / 0.78))
	local stepDepth = run / stepCount
	local stepHeight = rise / stepCount
	for i = 1, stepCount do
		local frac = (i - 0.5) / stepCount
		local topFrac = i / stepCount
		local stepY = bottomCenter.Y + topFrac * rise
		local h = stepHeight + 0.35
		local pos = Vector3.new(
			bottomCenter.X + dir.X * (frac * run),
			stepY - h * 0.5,
			bottomCenter.Z + dir.Z * (frac * run)
		)
		local tint = if i % 2 == 0 then color else Color3.new(math.clamp(color.R * 0.88, 0, 1), math.clamp(color.G * 0.88, 0, 1), math.clamp(color.B * 0.88, 0, 1))
		VillageBuildUtils.CreatePart({
			Name = "Step_" .. tostring(i),
			Size = Vector3.new(width, h, stepDepth + 0.16),
			CFrame = CFrame.lookAt(pos, pos + dir),
			Color = tint,
			Material = material,
			Decor = true,
			CastShadow = true,
			Parent = m,
		})
	end

	-- Side stepped cheek stone stringers & railings
	local slopeAngle = math.atan2(rise, run)
	local hyp = math.sqrt(run * run + rise * rise)
	for _, side in ipairs({ -1, 1 }) do
		local sideOffset = dir:Cross(Vector3.yAxis) * (side * (width * 0.5 + 0.36))
		local stringerPos = midFlat + sideOffset + Vector3.new(0, 0.2, 0)
		VillageBuildUtils.CreatePart({
			Name = "Stringer_" .. tostring(side),
			Size = Vector3.new(0.65, 1.15, hyp + 0.6),
			CFrame = CFrame.lookAt(stringerPos, stringerPos + dir) * CFrame.Angles(slopeAngle, 0, 0),
			Color = P.StoneMid,
			Material = Enum.Material.Cobblestone,
			CanCollide = true,
			Parent = m,
		})

		if addRailings then
			local railCenter = midFlat + sideOffset + Vector3.new(0, 2.55, 0)
			VillageBuildUtils.CreatePart({
				Name = if side < 0 then "RailL" else "RailR",
				Size = Vector3.new(0.36, 0.36, hyp + 0.8),
				CFrame = CFrame.lookAt(railCenter, railCenter + dir) * CFrame.Angles(slopeAngle, 0, 0),
				Color = P.WoodDark,
				Material = Enum.Material.Wood,
				CanCollide = true,
				Parent = m,
			})
			for _, pf in ipairs({ 0.04, 0.35, 0.66, 0.96 }) do
				local postPos = Vector3.new(
					bottomCenter.X + dir.X * (pf * run),
					bottomCenter.Y + pf * rise + 1.4,
					bottomCenter.Z + dir.Z * (pf * run)
				) + sideOffset
				VillageBuildUtils.CreatePart({
					Name = "Post",
					Size = Vector3.new(0.46, 3.0, 0.46),
					CFrame = CFrame.lookAt(postPos, postPos + dir),
					Color = P.WoodDark,
					Material = Enum.Material.Wood,
					CanCollide = true,
					Parent = m,
				})
			end
		end
	end

	m.Parent = parent
	return m
end

-- Hand-laid irregular raised flagstone pavement between p1 and p2
function VillageBuildUtils.BuildCobblePath(
	parent: Instance,
	name: string,
	p1: Vector3,
	p2: Vector3,
	width: number,
	surfaceY: number,
	withCurbs: boolean?
)
	local m = Instance.new("Model")
	m.Name = name

	local flat1 = Vector3.new(p1.X, surfaceY, p1.Z)
	local flat2 = Vector3.new(p2.X, surfaceY, p2.Z)
	local delta = flat2 - flat1
	local len = delta.Magnitude
	if len < 0.5 then
		return
	end

	local mid = (flat1 + flat2) * 0.5
	local cf = CFrame.lookAt(mid, flat2)

	-- Smooth walkable collision bed underneath raised individual flagstones
	VillageBuildUtils.CreatePart({
		Name = "CobbleBed",
		Size = Vector3.new(width, 0.45, len + 1.6),
		CFrame = cf * CFrame.new(0, -0.22, 0),
		Color = P.CobbleDark,
		Material = Enum.Material.Cobblestone,
		Parent = m,
	})

	-- Multi-lane staggered cut flagstones across the width & length
	local cols = math.max(2, math.floor(width / 4.2))
	local tileW = (width - 1.4) / cols
	local rows = math.max(2, math.floor(len / 3.8))
	local tileL = len / rows
	for r = 1, rows do
		local zOff = -len * 0.5 + (r - 0.5) * tileL
		local rowShift = if r % 2 == 0 then 0.3 else -0.3
		for c = 1, cols do
			local xOff = -(width - 1.4) * 0.5 + (c - 0.5) * tileW + rowShift * 0.45
			local hMod = ((r * 7 + c * 11) % 3)
			local shade = if hMod == 0 then P.CobbleMid elseif hMod == 1 then P.StoneMid else P.CobbleDark
			VillageBuildUtils.CreatePart({
				Name = string.format("Flagstone_%d_%d", r, c),
				Size = Vector3.new(tileW - 0.34, 0.14 + (hMod * 0.02), tileL - 0.34),
				CFrame = cf * CFrame.new(xOff, 0.02, zOff) * CFrame.Angles(0, math.rad(((r + c) % 5 - 2) * 1.4), 0),
				Color = shade,
				Material = if (r + c) % 4 == 0 then Enum.Material.Slate else Enum.Material.Cobblestone,
				Decor = true,
				Parent = m,
			})
		end
	end

	if withCurbs then
		local segs = math.max(3, math.floor(len / 8))
		local segL = len / segs
		for _, side in ipairs({ -1, 1 }) do
			for i = 1, segs do
				local zOff = -len * 0.5 + (i - 0.5) * segL
				VillageBuildUtils.CreatePart({
					Name = string.format("Curb_%d_%d", side, i),
					Size = Vector3.new(1.25, 0.68, segL - 0.2),
					CFrame = cf * CFrame.new(side * (width * 0.5 + 0.48), -0.02, zOff),
					Color = if i % 2 == 0 then P.StoneTrim else P.StoneMid,
					Material = Enum.Material.Slate,
					Parent = m,
				})
			end
		end
	end

	m.Parent = parent
end

-- Scatters irregular dark flagstones & pebbles over courtyards / trails
function VillageBuildUtils.BuildFlagstoneScatter(parent: Instance, areaCF: CFrame, width: number, depth: number, count: number, seed: number)
	local m = Instance.new("Model")
	m.Name = "Flagstones_" .. tostring(seed)
	local rng = Random.new(seed)
	for i = 1, count do
		local x = rng:NextNumber(-width * 0.45, width * 0.45)
		local z = rng:NextNumber(-depth * 0.45, depth * 0.45)
		local sw = rng:NextNumber(2.0, 4.4)
		local sd = rng:NextNumber(1.8, 3.8)
		local yaw = rng:NextNumber(-18, 18)
		local col = if i % 3 == 0 then P.CobbleMid elseif i % 3 == 1 then P.StoneMid else P.StoneDark
		VillageBuildUtils.CreatePart({
			Name = "Stone_" .. tostring(i),
			Size = Vector3.new(sw, 0.14, sd),
			CFrame = areaCF * CFrame.new(x, 0.04, z) * CFrame.Angles(0, math.rad(yaw), 0),
			Color = col,
			Material = if i % 2 == 0 then Enum.Material.Cobblestone else Enum.Material.Slate,
			Decor = true,
			Parent = m,
		})
	end
	m.Parent = parent
end

-- Multi-blade dark-fantasy grass tufts & mossy rock pebbles
function VillageBuildUtils.BuildGrassTuftCluster(parent: Instance, pos: Vector3, scale: number?, seed: number)
	local sc = scale or 1
	local m = Instance.new("Model")
	m.Name = "GrassTuft_" .. tostring(seed)
	local rng = Random.new(seed)
	for i = 1, 5 do
		local ang = math.rad(i * 72 + rng:NextNumber(-18, 18))
		local dist = rng:NextNumber(0.2, 1.35) * sc
		local bh = rng:NextNumber(1.0, 2.0) * sc
		VillageBuildUtils.CreateWedge({
			Name = "Blade_" .. tostring(i),
			Size = Vector3.new(0.45 * sc, bh, 0.75 * sc),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * dist, bh * 0.45, math.sin(ang) * dist)) * CFrame.Angles(math.rad(16), ang, 0),
			Color = if i % 2 == 0 then P.VineGreen else P.GrassMid,
			Material = Enum.Material.Grass,
			Decor = true,
			Parent = m,
		})
	end
	if seed % 2 == 0 then
		VillageBuildUtils.CreatePart({
			Name = "MossPebble",
			Size = Vector3.new(1.5 * sc, 0.85 * sc, 1.25 * sc),
			CFrame = CFrame.new(pos + Vector3.new(0.6 * sc, 0.35 * sc, -0.4 * sc)) * CFrame.Angles(0, math.rad(seed * 23), 0),
			Color = P.CliffHighlight,
			Material = Enum.Material.Rock,
			Decor = true,
			Parent = m,
		})
	end
	m.Parent = parent
end

-- Weathered stone bollards connected by sagging iron chains along avenues/plazas
function VillageBuildUtils.BuildBollardChainRow(parent: Instance, name: string, p1: Vector3, p2: Vector3, count: number)
	local m = Instance.new("Model")
	m.Name = name
	local delta = p2 - p1
	local span = delta.Magnitude
	if span < 2 or count < 2 then
		return
	end
	local pts: { Vector3 } = {}
	for i = 1, count do
		local t = (i - 1) / (count - 1)
		local p = p1:Lerp(p2, t)
		table.insert(pts, p)
		VillageBuildUtils.CreatePart({ Name = "Bollard_" .. tostring(i), Size = Vector3.new(1.05, 2.5, 1.05), Position = p + Vector3.new(0, 1.25, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
		VillageBuildUtils.CreatePart({ Name = "BollardCap_" .. tostring(i), Size = Vector3.new(1.25, 0.42, 1.25), Position = p + Vector3.new(0, 2.65, 0), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = m })
	end
	for i = 1, #pts - 1 do
		local a = pts[i] + Vector3.new(0, 2.0, 0)
		local b = pts[i + 1] + Vector3.new(0, 2.0, 0)
		local subSegs = 4
		local prev = a
		for s = 1, subSegs do
			local st = s / subSegs
			local cur = a:Lerp(b, st) - Vector3.new(0, math.sin(st * math.pi) * 0.52, 0)
			VillageBuildUtils.CreatePart({
				Name = string.format("Chain_%d_%d", i, s),
				Size = Vector3.new(0.18, 0.18, (cur - prev).Magnitude + 0.08),
				CFrame = CFrame.lookAt((prev + cur) * 0.5, cur),
				Color = P.IronDark,
				Material = Enum.Material.Metal,
				Decor = true,
				Parent = m,
			})
			prev = cur
		end
	end
	m.Parent = parent
end

-- Rustic directional village signpost with angled wooden arms
function VillageBuildUtils.BuildDirectionalSignpost(parent: Instance, name: string, pos: Vector3, lookAtPos: Vector3, arms: { { Yaw: number, Height: number, Col: Color3? } })
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.lookAt(pos, Vector3.new(lookAtPos.X, pos.Y, lookAtPos.Z))
	VillageBuildUtils.CreatePart({ Name = "PostBase", Size = Vector3.new(1.5, 0.8, 1.5), CFrame = cf * CFrame.new(0, 0.4, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	VillageBuildUtils.CreateCylinder(m, "TimberPost", cf * CFrame.new(0, 4.8, 0), 0.34, 8.8, P.WoodDark, Enum.Material.Wood, true)
	for i, arm in ipairs(arms) do
		local armCF = cf * CFrame.new(0, arm.Height, 0) * CFrame.Angles(0, math.rad(arm.Yaw), 0)
		VillageBuildUtils.CreatePart({
			Name = "Arm_" .. tostring(i),
			Size = Vector3.new(3.2, 0.72, 0.24),
			CFrame = armCF * CFrame.new(1.5, 0, 0),
			Color = arm.Col or P.WoodWarm,
			Material = Enum.Material.WoodPlanks,
			Decor = true,
			Parent = m,
		})
		VillageBuildUtils.CreateWedge({
			Name = "ArmTip_" .. tostring(i),
			Size = Vector3.new(0.24, 0.72, 0.65),
			CFrame = armCF * CFrame.new(3.38, 0, 0) * CFrame.Angles(0, math.rad(-90), 0),
			Color = arm.Col or P.WoodWarm,
			Material = Enum.Material.WoodPlanks,
			Decor = true,
			Parent = m,
		})
	end
	m.Parent = parent
end

function VillageBuildUtils.BuildWheelbarrow(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Wheelbarrow"
	VillageBuildUtils.CreatePart({ Name = "Tray", Size = Vector3.new(2.2, 0.95, 3.0), CFrame = cf * CFrame.new(0, 1.35, 0) * CFrame.Angles(math.rad(-8), 0, 0), Color = P.WoodWarm, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
	for _, side in ipairs({ -1, 1 }) do
		VillageBuildUtils.CreatePart({ Name = "Handle", Size = Vector3.new(0.24, 0.24, 4.6), CFrame = cf * CFrame.new(side * 0.85, 1.15, 0.5), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
		VillageBuildUtils.CreatePart({ Name = "Leg", Size = Vector3.new(0.24, 0.9, 0.24), CFrame = cf * CFrame.new(side * 0.85, 0.45, 1.35), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	VillageBuildUtils.CreatePart({ Name = "Wheel", Size = Vector3.new(0.32, 1.4, 1.4), CFrame = cf * CFrame.new(0, 0.7, -1.75), Color = P.IronDark, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Decor = true, Parent = m })
	VillageBuildUtils.BuildSack(m, cf * CFrame.new(0, 1.4, 0.2), P.CanvasCream)
	m.Parent = parent
end

function VillageBuildUtils.BuildFirewoodStack(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "FirewoodStack"
	for r = 0, 2 do
		for c = 0, 3 - r do
			VillageBuildUtils.CreateCylinder(
				m,
				"Log",
				cf * CFrame.new(-1.35 + c * 0.9 + r * 0.45, 0.42 + r * 0.72, 0) * CFrame.Angles(math.rad(90), 0, 0),
				0.4,
				3.0,
				if (r + c) % 2 == 0 then P.WoodWarm else P.WoodMid,
				Enum.Material.Wood,
				false,
				0,
				false
			)
		end
	end
	m.Parent = parent
end

function VillageBuildUtils.BuildArcheryTarget(parent: Instance, name: string, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = name
	for _, side in ipairs({ -1, 1 }) do
		VillageBuildUtils.CreatePart({ Name = "Leg", Size = Vector3.new(0.35, 5.2, 0.35), CFrame = cf * CFrame.new(side * 1.4, 2.5, 0.55) * CFrame.Angles(math.rad(-14), 0, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	VillageBuildUtils.CreatePart({ Name = "BackProp", Size = Vector3.new(0.35, 4.6, 0.35), CFrame = cf * CFrame.new(0, 2.2, 1.55) * CFrame.Angles(math.rad(24), 0, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	-- Circular straw target & red/white rings (local X = axis of cylinder -> rotate Z 90 or Y 90)
	VillageBuildUtils.CreatePart({ Name = "StrawDisc", Size = Vector3.new(0.45, 3.6, 3.6), CFrame = cf * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, math.rad(90), 0), Color = P.CanvasCream, Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "RedRing", Size = Vector3.new(0.48, 2.3, 2.3), CFrame = cf * CFrame.new(0, 3.4, -0.02) * CFrame.Angles(0, math.rad(90), 0), Color = P.CanvasBurgundy, Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "Bullseye", Size = Vector3.new(0.52, 1.0, 1.0), CFrame = cf * CFrame.new(0, 3.4, -0.04) * CFrame.Angles(0, math.rad(90), 0), Color = P.NeonGold, Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder, Decor = true, Parent = m })
	-- Embedded practice arrows
	for ai, off in ipairs({ Vector3.new(0.3, 3.6, -0.55), Vector3.new(-0.45, 3.1, -0.55) }) do
		VillageBuildUtils.CreatePart({ Name = "Arrow_" .. tostring(ai), Size = Vector3.new(0.1, 0.1, 1.4), CFrame = cf * CFrame.new(off) * CFrame.Angles(math.rad(-8), math.rad(ai * 7), 0), Color = P.WoodWarm, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	m.Parent = parent
end

function VillageBuildUtils.BuildLadder(parent: Instance, name: string, bottomCF: CFrame, height: number, width: number?)
	local w = width or 2.2
	local m = Instance.new("Model")
	m.Name = name
	for _, side in ipairs({ -1, 1 }) do
		VillageBuildUtils.CreatePart({ Name = "Rail", Size = Vector3.new(0.22, height, 0.24), CFrame = bottomCF * CFrame.new(side * (w * 0.5), height * 0.5, 0), Color = P.WoodDark, Material = Enum.Material.Wood, CanCollide = true, Parent = m })
	end
	local rungs = math.max(3, math.floor(height / 1.35))
	for i = 1, rungs do
		local ry = (i - 0.35) * (height / rungs)
		VillageBuildUtils.CreatePart({ Name = "Rung_" .. tostring(i), Size = Vector3.new(w, 0.18, 0.2), CFrame = bottomCF * CFrame.new(0, ry, 0), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildTorch(
	parent: Instance,
	name: string,
	basePos: Vector3,
	height: number,
	flameColor: Color3,
	lightRange: number?
)
	local m = Instance.new("Model")
	m.Name = name
	VillageBuildUtils.CreateCylinder(m, "Post", CFrame.new(basePos + Vector3.new(0, height * 0.5, 0)), 0.26, height, P.WoodDark, Enum.Material.Wood, true)
	VillageBuildUtils.CreatePart({ Name = "IronCollar", Size = Vector3.new(0.7, 0.4, 0.7), Position = basePos + Vector3.new(0, height - 0.3, 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "IronCup", Size = Vector3.new(1.05, 0.65, 1.05), Position = basePos + Vector3.new(0, height + 0.15, 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	local flame = VillageBuildUtils.CreatePart({
		Name = "FlameCore",
		Size = Vector3.new(0.75, 1.05, 0.75),
		Position = basePos + Vector3.new(0, height + 0.85, 0),
		Color = flameColor,
		Material = Enum.Material.Neon,
		Decor = true,
		Shape = Enum.PartType.Ball,
		Parent = m,
	})
	VillageBuildUtils.AddPointLight(flame, flameColor, 2.2, lightRange or 26, false)
	VillageBuildUtils.AddFireFX(flame, flameColor, Color3.fromRGB(255, 228, 130), 10, 0.55)
	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildStreetlamp(parent: Instance, name: string, basePos: Vector3, facingDir: Vector3, bulbColor: Color3?)
	local col = bulbColor or P.NeonAmber
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.lookAt(basePos, basePos + Vector3.new(facingDir.X, 0, facingDir.Z))

	VillageBuildUtils.CreatePart({ Name = "StonePlinth", Size = Vector3.new(1.9, 1.4, 1.9), CFrame = cf * CFrame.new(0, 0.7, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	VillageBuildUtils.CreateCylinder(m, "IronPole", cf * CFrame.new(0, 6.2, 0), 0.25, 10.2, P.IronDark, Enum.Material.Metal, true)
	VillageBuildUtils.CreatePart({ Name = "Arm", Size = Vector3.new(0.28, 0.28, 2.9), CFrame = cf * CFrame.new(0, 10.8, -1.15), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "ArmBrace", Size = Vector3.new(0.2, 0.22, 1.8), CFrame = cf * CFrame.new(0, 10.15, -0.65) * CFrame.Angles(math.rad(-42), 0, 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "LanternCap", Size = Vector3.new(1.35, 0.38, 1.35), CFrame = cf * CFrame.new(0, 10.2, -2.25), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "LanternBaseCap", Size = Vector3.new(1.05, 0.26, 1.05), CFrame = cf * CFrame.new(0, 8.85, -2.25), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	local bulb = VillageBuildUtils.CreatePart({
		Name = "LanternGlow",
		Size = Vector3.new(0.85, 1.15, 0.85),
		CFrame = cf * CFrame.new(0, 9.5, -2.25),
		Color = col,
		Material = Enum.Material.Neon,
		Decor = true,
		Parent = m,
	})
	VillageBuildUtils.AddPointLight(bulb, col, 2.2, 32, false)
	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildCrate(parent: Instance, cf: CFrame, sizeScale: number?)
	local s = (sizeScale or 1) * 2.4
	local m = Instance.new("Model")
	m.Name = "Crate"
	VillageBuildUtils.CreatePart({ Name = "Box", Size = Vector3.new(s, s, s), CFrame = cf * CFrame.new(0, s * 0.5, 0), Color = P.WoodWarm, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, y in ipairs({ s * 0.14, s * 0.86 }) do
		VillageBuildUtils.CreatePart({ Name = "Trim", Size = Vector3.new(s + 0.14, 0.22, s + 0.14), CFrame = cf * CFrame.new(0, y, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	VillageBuildUtils.CreatePart({ Name = "DiagBrace", Size = Vector3.new(0.22, s * 1.18, s + 0.12), CFrame = cf * CFrame.new(0, s * 0.5, 0) * CFrame.Angles(0, 0, math.rad(45)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildBarrel(parent: Instance, pos: Vector3, scale: number?)
	local sc = scale or 1
	local m = Instance.new("Model")
	m.Name = "Barrel"
	local cf = CFrame.new(pos)
	VillageBuildUtils.CreateCylinder(m, "Body", cf * CFrame.new(0, 1.45 * sc, 0), 1.05 * sc, 2.9 * sc, P.WoodWarm, Enum.Material.WoodPlanks, true)
	for _, h in ipairs({ 0.55, 2.35 }) do
		VillageBuildUtils.CreateCylinder(m, "Hoop", cf * CFrame.new(0, h * sc, 0), 1.1 * sc, 0.24 * sc, P.IronDark, Enum.Material.Metal, false, 0, false)
	end
	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildSack(parent: Instance, cf: CFrame, color: Color3?)
	local c = color or P.CanvasCream
	return VillageBuildUtils.CreatePart({
		Name = "GrainSack",
		Size = Vector3.new(2.0, 2.5, 1.7),
		CFrame = cf * CFrame.new(0, 1.2, 0),
		Color = c,
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Ball,
		Decor = true,
		Parent = parent,
	})
end

function VillageBuildUtils.BuildTatteredBanner(parent: Instance, cf: CFrame, width: number, height: number, color: Color3)
	local m = Instance.new("Model")
	m.Name = "Banner"
	VillageBuildUtils.CreatePart({ Name = "Pole", Size = Vector3.new(0.28, 0.28, 3.2), CFrame = cf * CFrame.new(0, 0, -1.6), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "CrossBar", Size = Vector3.new(width + 0.6, 0.24, 0.24), CFrame = cf * CFrame.new(0, 0, -3.0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "ClothMain", Size = Vector3.new(width, height, 0.14), CFrame = cf * CFrame.new(0, -height * 0.5, -3.0), Color = color, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	for _, tip in ipairs({ -1, 1 }) do
		VillageBuildUtils.CreateWedge({
			Name = "Tatter",
			Size = Vector3.new(0.14, 1.5, width * 0.45),
			CFrame = cf * CFrame.new(tip * width * 0.24, -height - 0.72, -3.0) * CFrame.Angles(0, math.rad(90), math.rad(180)),
			Color = color,
			Material = Enum.Material.Fabric,
			Decor = true,
			Parent = m,
		})
	end
	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildWeaponRack(parent: Instance, cf: CFrame, width: number?, count: number?, glowingBlue: boolean?)
	local w = width or 6.5
	local c = count or 4
	local m = Instance.new("Model")
	m.Name = "WeaponRack"

	for _, side in ipairs({ -1, 1 }) do
		VillageBuildUtils.CreatePart({ Name = "Post", Size = Vector3.new(0.45, 5.0, 0.45), CFrame = cf * CFrame.new(side * (w * 0.5), 2.5, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
		VillageBuildUtils.CreatePart({ Name = "Foot", Size = Vector3.new(0.65, 0.4, 2.2), CFrame = cf * CFrame.new(side * (w * 0.5), 0.2, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
	end
	VillageBuildUtils.CreatePart({ Name = "CrossTop", Size = Vector3.new(w + 0.6, 0.38, 0.4), CFrame = cf * CFrame.new(0, 4.3, 0), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "CrossLow", Size = Vector3.new(w + 0.6, 0.38, 0.5), CFrame = cf * CFrame.new(0, 1.3, 0), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = m })

	for i = 1, c do
		local xOff = -w * 0.36 + ((i - 1) / math.max(1, c - 1)) * (w * 0.72)
		local bladeCol = if glowingBlue and i % 2 == 0 then P.NeonCyan else P.SteelMid
		local bladeMat = if glowingBlue and i % 2 == 0 then Enum.Material.Neon else Enum.Material.Metal
		local bladeH = 3.2 + (i % 2) * 0.8
		VillageBuildUtils.CreatePart({ Name = "Blade_" .. tostring(i), Size = Vector3.new(0.28, bladeH, 0.1), CFrame = cf * CFrame.new(xOff, 1.2 + bladeH * 0.5, 0) * CFrame.Angles(math.rad(-8), 0, 0), Color = bladeCol, Material = bladeMat, Decor = true, Parent = m })
		VillageBuildUtils.CreatePart({ Name = "Guard", Size = Vector3.new(0.85, 0.16, 0.24), CFrame = cf * CFrame.new(xOff, 1.2 + bladeH, -0.15), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
		VillageBuildUtils.CreatePart({ Name = "Hilt", Size = Vector3.new(0.18, 0.75, 0.18), CFrame = cf * CFrame.new(xOff, 1.65 + bladeH, -0.18), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end

	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildDarkPineTree(parent: Instance, name: string, basePos: Vector3, scale: number, seed: number)
	local m = Instance.new("Model")
	m.Name = name
	local s = scale
	local yaw = math.rad((seed * 47) % 360)
	local cf = CFrame.new(basePos) * CFrame.Angles(0, yaw, 0)

	VillageBuildUtils.CreateCylinder(m, "Trunk", cf * CFrame.new(0, 4.5 * s, 0), 1.05 * s, 9 * s, P.WoodDark, Enum.Material.Wood, true)

	local tiers = 4
	for t = 1, tiers do
		local y = (6.5 + (t - 1) * 4.1) * s
		local r = (5.8 - (t - 1) * 1.15) * s
		local h = (5.4 - (t - 1) * 0.45) * s
		local foliageCol = if t % 2 == 0 then P.PineMid else P.PineDark
		for k = 0, 3 do
			local rot = CFrame.Angles(0, math.rad(k * 90 + t * 22), 0)
			VillageBuildUtils.CreateWedge({
				Name = string.format("Needle_%d_%d", t, k),
				Size = Vector3.new(r * 1.35, h, r),
				CFrame = cf * CFrame.new(0, y, 0) * rot * CFrame.new(0, 0, -r * 0.48),
				Color = foliageCol,
				Material = Enum.Material.Grass,
				Decor = true,
				CastShadow = true,
				Parent = m,
			})
		end
	end
	m.Parent = parent
	return m
end

function VillageBuildUtils.BuildCliffMass(
	parent: Instance,
	name: string,
	cf: CFrame,
	width: number,
	height: number,
	depth: number,
	seed: number
)
	local m = Instance.new("Model")
	m.Name = name

	local lowerH = height * 0.56
	local upperH = height * 0.48

	VillageBuildUtils.CreatePart({ Name = "LowerBasalt", Size = Vector3.new(width, lowerH, depth), CFrame = cf * CFrame.new(0, lowerH * 0.5 - 1, 0), Color = P.CliffBasalt, Material = Enum.Material.Rock, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "UpperSlate", Size = Vector3.new(width * 0.86, upperH, depth * 0.78), CFrame = cf * CFrame.new(((seed % 3) - 1) * 1.2, lowerH + upperH * 0.5 - 2, -depth * 0.08), Color = P.CliffSlate, Material = Enum.Material.Slate, Parent = m })
	-- Rugged protruding rock strata shelves & jagged crags
	VillageBuildUtils.CreateWedge({ Name = "FrontButtress", Size = Vector3.new(width * 0.65, height * 0.72, depth * 0.42), CFrame = cf * CFrame.new(((seed % 5) - 2) * 0.9, height * 0.34, depth * 0.42) * CFrame.Angles(0, math.rad(180), 0), Color = P.CliffHighlight, Material = Enum.Material.Rock, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "MidLedge", Size = Vector3.new(width * 0.76, 3.2, depth * 0.28), CFrame = cf * CFrame.new(0, lowerH - 1.2, depth * 0.44) * CFrame.Angles(0, 0, math.rad(((seed % 3) - 1) * 4)), Color = P.CliffHighlight, Material = Enum.Material.Rock, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "MossLedgePatch", Size = Vector3.new(width * 0.62, 0.8, depth * 0.22), CFrame = cf * CFrame.new(0, lowerH + 0.5, depth * 0.44), Color = P.MossDark, Material = Enum.Material.Grass, Decor = true, Parent = m })
	VillageBuildUtils.CreatePart({ Name = "CrownSlab", Size = Vector3.new(width * 0.52, height * 0.28, depth * 0.52), CFrame = cf * CFrame.new(0, height * 0.95, -depth * 0.12) * CFrame.Angles(math.rad(6), math.rad((seed % 7) * 5 - 15), 0), Color = P.CliffSlate, Material = Enum.Material.Basalt, Parent = m })

	m.Parent = parent
	return m
end

-- Medieval Dark Fantasy Noticeboard for Leaderboards (preserves LeaderboardGui -> List -> Row1..Row10)
function VillageBuildUtils.CreateMedievalLeaderboardStand(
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
	local boardCF = CFrame.lookAt(position, flatLook)

	local framePart = VillageBuildUtils.CreatePart({ Name = "BoardScreen", Size = Vector3.new(11.4, 8.6, 0.55), CFrame = boardCF, Color = Color3.fromRGB(22, 24, 32), Material = Enum.Material.WoodPlanks, Parent = model })
	framePart:SetAttribute("LeaderboardType", boardName)

	VillageBuildUtils.CreatePart({ Name = "TimberBack", Size = Vector3.new(12.4, 9.4, 0.5), CFrame = boardCF * CFrame.new(0, 0, 0.35), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = model })
	VillageBuildUtils.CreatePart({ Name = "RuneTrim", Size = Vector3.new(11.8, 9.0, 0.36), CFrame = boardCF * CFrame.new(0, 0, 0.12), Color = accentColor, Material = Enum.Material.Neon, Transparency = 0.25, Decor = true, Parent = model })
	VillageBuildUtils.CreatePart({ Name = "StoneBase", Size = Vector3.new(13.4, 1.4, 2.8), CFrame = boardCF * CFrame.new(0, -5.2, 0.2), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = model })

	for _, side in ipairs({ -1, 1 }) do
		VillageBuildUtils.CreatePart({ Name = "Post_" .. tostring(side), Size = Vector3.new(1.0, 10.6, 1.2), CFrame = boardCF * CFrame.new(side * 6.2, -0.4, 0.2), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = model })
	end

	for _, side in ipairs({ -1, 1 }) do
		VillageBuildUtils.CreateWedge({
			Name = "HoodRoof_" .. tostring(side),
			Size = Vector3.new(6.8, 1.8, 2.8),
			CFrame = boardCF * CFrame.new(side * 3.4, 5.4, 0.05) * CFrame.Angles(0, math.rad(side * -90), 0),
			Color = P.RoofSlate,
			Material = Enum.Material.Slate,
			Decor = true,
			Parent = model,
		})
	end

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
	container.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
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
	headerStroke.Color = P.TextStroke
	headerStroke.Thickness = 2.4
	headerStroke.Parent = header

	local listFrame = Instance.new("Frame")
	listFrame.Name = "List"
	listFrame.Size = UDim2.new(0.94, 0, 0.81, 0)
	listFrame.Position = UDim2.new(0.03, 0, 0.17, 0)
	listFrame.BackgroundTransparency = 1
	listFrame.ZIndex = 2
	listFrame.Parent = surfaceGui

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = listFrame

	for i = 1, 10 do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. tostring(i)
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0.088, 0)
		row.BackgroundColor3 = if i <= 3 then Color3.fromRGB(30, 34, 48) else Color3.fromRGB(22, 24, 34)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if i == 1 then Color3.fromRGB(255, 214, 96) else Color3.fromRGB(234, 240, 250)
		row.Text = string.format(" #%d  ---", i)
		row.Parent = listFrame
	end

	model.PrimaryPart = framePart
	model.Parent = parent
end

local NPC_DISABLED_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Dead,
}

local function resolveNpcAccessoryFallback(model: Model, acc: Accessory): (BasePart?, Attachment?)
	local aType = acc.AccessoryType
	local targetLimbName: string
	local preferredAttNames: { string }

	if
		aType == Enum.AccessoryType.Hair
		or aType == Enum.AccessoryType.Hat
		or aType == Enum.AccessoryType.Face
		or aType == Enum.AccessoryType.Eyebrow
		or aType == Enum.AccessoryType.Eyelash
	then
		targetLimbName = "Head"
		preferredAttNames = if aType == Enum.AccessoryType.Face
			then { "FaceFrontAttachment", "FaceCenterAttachment", "HatAttachment", "HairAttachment" }
			elseif aType == Enum.AccessoryType.Hair then { "HairAttachment", "HatAttachment" }
			else { "HatAttachment", "HairAttachment" }
	elseif aType == Enum.AccessoryType.Waist then
		targetLimbName = if model:FindFirstChild("LowerTorso") then "LowerTorso" else "Torso"
		preferredAttNames = { "WaistCenterAttachment", "WaistBackAttachment", "WaistFrontAttachment" }
	else
		targetLimbName = if model:FindFirstChild("UpperTorso") then "UpperTorso" else "Torso"
		preferredAttNames = { "BodyBackAttachment", "BodyFrontAttachment", "NeckAttachment", "LeftCollarAttachment" }
	end

	local limb = model:FindFirstChild(targetLimbName) or model:FindFirstChild("Head") or model.PrimaryPart
	if not limb or not limb:IsA("BasePart") then
		return nil, nil
	end
	for _, attName in ipairs(preferredAttNames) do
		local att = limb:FindFirstChild(attName)
		if att and att:IsA("Attachment") then
			return limb, att
		end
	end
	return limb, limb:FindFirstChildOfClass("Attachment")
end

local function ensureNpcAccessoryWelds(model: Model)
	for _, desc in ipairs(model:GetChildren()) do
		if desc:IsA("Accessory") and desc:FindFirstChildWhichIsA("WrapLayer", true) == nil then
			local handle = desc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				for _, subDesc in ipairs(desc:GetDescendants()) do
					if subDesc:IsA("BasePart") and subDesc ~= handle then
						local linked = false
						for _, jc in ipairs(subDesc:GetChildren()) do
							if (jc:IsA("Weld") or jc:IsA("WeldConstraint") or jc:IsA("Motor6D")) and (jc.Part0 == handle or jc.Part1 == handle) then
								linked = true
								break
							end
						end
						if not linked then
							local wc = Instance.new("WeldConstraint")
							wc.Name = "SubPartWeld"
							wc.Part0 = handle
							wc.Part1 = subDesc
							wc.Parent = handle
						end
					end
				end

				local hasWeld = false
				for _, child in ipairs(handle:GetChildren()) do
					if child:IsA("Weld") or child:IsA("Motor6D") or child:IsA("WeldConstraint") then
						local p0, p1 = child.Part0, child.Part1
						if p0 and p1 and ((p1:IsDescendantOf(model) and not p1:IsDescendantOf(desc))
							or (p0:IsDescendantOf(model) and not p0:IsDescendantOf(desc))) then
							hasWeld = true
							break
						end
					end
				end

				if not hasWeld then
					local accAtt: Attachment? = nil
					local targetPart: BasePart? = nil
					local targetAtt: Attachment? = nil
					for _, hDesc in ipairs(handle:GetDescendants()) do
						if hDesc:IsA("Attachment") then
							for _, mDesc in ipairs(model:GetDescendants()) do
								if mDesc:IsA("Attachment") and mDesc.Name == hDesc.Name and not mDesc:IsDescendantOf(desc) then
									local p = mDesc.Parent
									if p and p:IsA("BasePart") then
										accAtt = hDesc
										targetPart = p
										targetAtt = mDesc
										break
									end
								end
							end
							if targetPart then
								break
							end
						end
					end
					if not targetPart then
						targetPart, targetAtt = resolveNpcAccessoryFallback(model, desc)
						accAtt = handle:FindFirstChildOfClass("Attachment")
					end
					if targetPart and targetAtt and accAtt then
						handle.CFrame = targetPart.CFrame * targetAtt.CFrame * accAtt.CFrame:Inverse()
						local w = Instance.new("Weld")
						w.Name = "AccessoryWeld"
						w.Part0 = handle
						w.Part1 = targetPart
						w.C0 = accAtt.CFrame
						w.C1 = targetAtt.CFrame
						w.Parent = handle
					elseif targetPart and targetAtt then
						handle.CFrame = targetPart.CFrame * targetAtt.CFrame
						local w = Instance.new("Weld")
						w.Name = "AccessoryWeld"
						w.Part0 = handle
						w.Part1 = targetPart
						w.C1 = targetAtt.CFrame
						w.Parent = handle
					elseif targetPart then
						handle.CFrame = targetPart.CFrame
						local w = Instance.new("Weld")
						w.Name = "AccessoryWeld"
						w.Part0 = handle
						w.Part1 = targetPart
						w.Parent = handle
					end
				end
			end
		end
	end
end

local function measureNpcSoleOffsetY(model: Model, targetScale: number): number
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	local fallback = 3.0 * targetScale
	if not root or not root:IsA("BasePart") then
		return fallback
	end

	type JointEdge = { Target: BasePart, RelOffset: CFrame }
	local adj: { [BasePart]: { JointEdge } } = {}
	local function addEdge(p0: BasePart, p1: BasePart, p0ToP1: CFrame)
		local list0 = adj[p0]
		if not list0 then
			list0 = {}
			adj[p0] = list0
		end
		table.insert(list0, { Target = p1, RelOffset = p0ToP1 })
		local list1 = adj[p1]
		if not list1 then
			list1 = {}
			adj[p1] = list1
		end
		table.insert(list1, { Target = p0, RelOffset = p0ToP1:Inverse() })
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("JointInstance") then
			local p0, p1 = desc.Part0, desc.Part1
			if not p0 or not p1 or not p0:IsDescendantOf(model) or not p1:IsDescendantOf(model) then
				continue
			end
			local tf = if desc:IsA("Motor6D") then desc.Transform else CFrame.identity
			addEdge(p0, p1, desc.C0 * tf * desc.C1:Inverse())
		elseif desc:IsA("AnimationConstraint") and desc.Attachment0 and desc.Attachment1 then
			local a0 = desc.Attachment0
			local a1 = desc.Attachment1
			local a0p = a0.Parent
			local a1p = a1.Parent
			if a0p and a0p:IsA("BasePart") and a1p and a1p:IsA("BasePart") and a0p:IsDescendantOf(model) and a1p:IsDescendantOf(model) then
				addEdge(a0p, a1p, a0.CFrame * desc.Transform * a1.CFrame:Inverse())
			end
		end
	end

	local relCFByPart: { [BasePart]: CFrame } = { [root] = CFrame.identity }
	local queue: { BasePart } = { root }
	local qHead = 1
	while qHead <= #queue do
		local cur = queue[qHead]
		qHead += 1
		local curCF = relCFByPart[cur]
		local edges = adj[cur]
		if edges then
			for _, edge in ipairs(edges) do
				if not relCFByPart[edge.Target] then
					relCFByPart[edge.Target] = curCF * edge.RelOffset
					table.insert(queue, edge.Target)
				end
			end
		end
	end

	local minRelY = math.huge
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			local accAncestor = desc:FindFirstAncestorOfClass("Accessory")
			local isWrapPart = desc:FindFirstChildOfClass("WrapLayer") ~= nil
				or (accAncestor ~= nil and accAncestor:FindFirstChildWhichIsA("WrapLayer", true) ~= nil)
			local skip = (desc == root) or desc.Name == "HumanoidRootPart" or desc.Name == "ClickHitbox" or isWrapPart
			if not skip then
				local relCF = relCFByPart[desc] or root.CFrame:ToObjectSpace(desc.CFrame)
				local halfSize = desc.Size * 0.5
				local extY = math.abs(relCF.XVector.Y) * halfSize.X
					+ math.abs(relCF.YVector.Y) * halfSize.Y
					+ math.abs(relCF.ZVector.Y) * halfSize.Z
				minRelY = math.min(minRelY, relCF.Position.Y - extY)
			end
		end
	end

	if minRelY < 0 and minRelY > -20 then
		return -minRelY
	end
	return fallback
end

-- Spawns a full-detail Catalog R15 Hero NPC onto a station pedestal once UnitModelFactory finishes upgrading it
function VillageBuildUtils.SpawnStationHeroNPC(
	parent: Instance,
	npcName: string,
	unitId: string,
	standCF: CFrame,
	scale: number?,
	auraColor: Color3?
)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local targetScale = scale or 1.2

	local existingNpc = parent:FindFirstChild(npcName)
	if existingNpc and existingNpc:GetAttribute("IsArtistNPC") == true then
		return
	end

	local function instantiateFromTemplate(template: Model)
		if not parent or not parent.Parent then
			return
		end
		local prev = parent:FindFirstChild(npcName)
		if prev then
			prev:Destroy()
		end

		local cloned = template:Clone()
		cloned.Name = npcName
		cloned:SetAttribute("StationHeroUnitId", unitId)
		cloned:SetAttribute("IsStationHeroNPC", true)
		cloned:SetAttribute("IsArtistNPC", template:GetAttribute("IsArtistModel") == true)

		for _, desc in ipairs(cloned:GetDescendants()) do
			if desc:IsA("BillboardGui") or desc:IsA("SurfaceGui") or desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Sound") then
				desc:Destroy()
			end
		end

		local rootInst = cloned:FindFirstChild("HumanoidRootPart") or cloned.PrimaryPart or cloned:FindFirstChildWhichIsA("BasePart")
		local root: BasePart? = if rootInst and rootInst:IsA("BasePart") then rootInst else nil
		if root then
			cloned.PrimaryPart = root
			root.PivotOffset = CFrame.identity
			root.Anchored = true
			if root.Name == "HumanoidRootPart" then
				root.Transparency = 1
			end
		end

		cloned:PivotTo(standCF)
		cloned.Parent = parent

		-- Rebind WrapLayer clothing before ScaleTo, and ensure all classic accessories have valid AccessoryWeld
		local hum = cloned:FindFirstChildOfClass("Humanoid")
		local wrapAnchor = cloned:FindFirstChild("UpperTorso") or cloned:FindFirstChild("Torso") or root
		if hum and wrapAnchor and wrapAnchor:IsA("BasePart") then
			for _, ch in ipairs(cloned:GetChildren()) do
				if ch:IsA("Accessory") and ch:FindFirstChildWhichIsA("WrapLayer", true) ~= nil then
					local handle = ch:FindFirstChild("Handle")
					if handle and handle:IsA("BasePart") then
						handle.CFrame = wrapAnchor.CFrame
					end
					ch.Parent = nil
					hum:AddAccessory(ch)
				end
			end
		end
		ensureNpcAccessoryWelds(cloned)

		cloned:ScaleTo(targetScale)
		local soleOffsetY = measureNpcSoleOffsetY(cloned, targetScale)

		for _, desc in ipairs(cloned:GetDescendants()) do
			if desc:IsA("BasePart") then
				local isRoot = (desc == root)
				desc.Anchored = isRoot
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
				desc.Massless = not isRoot
				desc.CastShadow = true
			elseif desc:IsA("Motor6D") then
				desc.Transform = CFrame.identity
			end
		end

		local placedCF = standCF * CFrame.new(0, soleOffsetY, 0)
		if root then
			root.CFrame = placedCF
		else
			cloned:PivotTo(placedCF)
		end

		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			hum.AutoRotate = false
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			hum.PlatformStand = false
			for _, st in ipairs(NPC_DISABLED_STATES) do
				pcall(function()
					hum:SetStateEnabled(st, false)
				end)
			end

			local animator = hum:FindFirstChildOfClass("Animator")
			if not animator then
				animator = Instance.new("Animator")
				animator.Parent = hum
			end
			if RunService:IsRunning() and animator then
				local activeAnimator = animator
				task.spawn(function()
					task.wait(0.08)
					if not cloned.Parent or not activeAnimator.Parent then
						return
					end
					local animsFolder = cloned:FindFirstChild("R15Anims")
					local idleAnim = if animsFolder then animsFolder:FindFirstChild("Idle") else nil
					local animToLoad: Animation
					local createdTemp = false
					if idleAnim and idleAnim:IsA("Animation") and idleAnim.AnimationId ~= "" then
						animToLoad = idleAnim
					else
						animToLoad = Instance.new("Animation")
						animToLoad.Name = "DefaultStationIdle"
						animToLoad.AnimationId = "rbxassetid://507766388"
						animToLoad.Parent = cloned
						createdTemp = true
					end
					local okTrack, track = pcall(function()
						return activeAnimator:LoadAnimation(animToLoad)
					end)
					if okTrack and track then
						track.Priority = Enum.AnimationPriority.Idle
						track.Looped = true
						pcall(function()
							track:Play(0.15)
						end)
					elseif createdTemp and animToLoad.Parent then
						animToLoad:Destroy()
					end
				end)
			end
		end

		if auraColor and root then
			VillageBuildUtils.AddPointLight(root, auraColor, 0.55, 11, false)
		end
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local unitsFolder = if assets then assets:FindFirstChild("Units") else nil
	local immediate = if unitsFolder then unitsFolder:FindFirstChild(unitId) else nil
	if immediate and immediate:IsA("Model") and immediate:GetAttribute("IsArtistModel") == true then
		instantiateFromTemplate(immediate)
		return
	end

	task.spawn(function()
		local deadline = os.clock() + 45
		local fallbackAt = os.clock() + 5
		local spawnedFallback = false
		while os.clock() < deadline do
			if not parent or not parent.Parent then
				return
			end
			local a = ReplicatedStorage:FindFirstChild("Assets")
			local uf = if a then a:FindFirstChild("Units") else nil
			local candidate = if uf then uf:FindFirstChild(unitId) else nil
			if candidate and candidate:IsA("Model") then
				if candidate:GetAttribute("IsArtistModel") == true then
					instantiateFromTemplate(candidate)
					return
				elseif not spawnedFallback and os.clock() >= fallbackAt then
					spawnedFallback = true
					instantiateFromTemplate(candidate)
				end
			end
			task.wait(0.35)
		end
	end)
end

return VillageBuildUtils
