--!strict
-- Reusable Fantasy-Anime Medieval Architecture & Environment Kit (Season 1: Floors 1, 2 & 3)
-- Parameterized by ThemeMode ("Ruined" | "Living" | "BanditCamp") for unified visual language.
-- Zero-gap structural assembly, zero z-fighting (>= 0.04 stud seam offsets), performance budgeted.

local VillageArchKit = {}

export type ThemeMode = "Ruined" | "Living" | "BanditCamp"

export type TudorHouseOpts = {
	Name: string,
	CFrame: CFrame,
	Width: number,
	Height: number,
	Depth: number,
	Stories: number?,
	Mode: "Ruined" | "Living",
	RoofColor: Color3?,
	HasForgePorch: boolean?,
}

-- ============================================================================
-- CORE PRIMITIVE HELPERS
-- ============================================================================
local function mkPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	canCollide: boolean?,
	castShadow: boolean?,
	shape: Enum.PartType?,
	trans: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	if shape then p.Shape = shape end
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = trans or 0
	p.Anchored = true
	p.CanCollide = if canCollide ~= nil then canCollide else false
	p.CanQuery = p.CanCollide
	p.CanTouch = false
	p.CastShadow = if castShadow ~= nil then castShadow else false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function mkWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	canCollide: boolean?,
	castShadow: boolean?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.Color = color
	w.Material = mat or Enum.Material.SmoothPlastic
	w.Anchored = true
	w.CanCollide = if canCollide ~= nil then canCollide else false
	w.CanQuery = w.CanCollide
	w.CanTouch = false
	w.CastShadow = if castShadow ~= nil then castShadow else false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.CFrame = cf
	w.Parent = parent
	return w
end

local function addBeamBetween(
	parent: Instance,
	name: string,
	pA: Vector3,
	pB: Vector3,
	thick: number,
	depth: number,
	color: Color3,
	mat: Enum.Material?,
	castShadow: boolean?
): Part
	local delta = pB - pA
	local len = delta.Magnitude
	if len < 0.05 then len = 0.05 end
	local mid = (pA + pB) * 0.5
	local cf = CFrame.lookAt(mid, pB)
	return mkPart(parent, name, Vector3.new(thick, depth, len), cf, color, mat or Enum.Material.Wood, false, castShadow == true)
end

local function addFireVFX(parent: BasePart, scale: number, range: number, bright: number)
	local fl = Instance.new("ParticleEmitter")
	fl.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 238, 148)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 134, 34)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 38, 16)),
	})
	fl.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
	fl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.15 * scale), NumberSequenceKeypoint.new(1, 0.16 * scale) })
	fl.LightEmission = 0.85
	fl.Lifetime = NumberRange.new(0.45, 0.9)
	fl.Rate = 20
	fl.Speed = NumberRange.new(2.8, 5.2)
	fl.SpreadAngle = Vector2.new(15, 15)
	fl.Parent = parent

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 174, 82)
	pl.Brightness = bright
	pl.Range = range
	pl.Shadows = false
	pl.Parent = parent
end

local function addSmokeVFX(parent: BasePart, rate: number, scale: number)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(Color3.fromRGB(64, 58, 54), Color3.fromRGB(110, 104, 98))
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.48),
		NumberSequenceKeypoint.new(0.6, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3 * scale), NumberSequenceKeypoint.new(1, 4.8 * scale) })
	pe.Lifetime = NumberRange.new(2.8, 4.6)
	pe.Rate = rate
	pe.Speed = NumberRange.new(2.4, 4.2)
	pe.SpreadAngle = Vector2.new(14, 14)
	pe.Parent = parent
end

local function addHangingLantern(parent: Instance, bracketCF: CFrame, lit: boolean)
	local iron = Color3.fromRGB(40, 42, 48)
	mkPart(parent, "LanternArm", Vector3.new(0.18, 0.18, 1.35), bracketCF * CFrame.new(0, 0, 0.65), iron, Enum.Material.Metal)
	mkPart(parent, "LanternChain", Vector3.new(0.10, 0.55, 0.10), bracketCF * CFrame.new(0, -0.32, 1.18), iron, Enum.Material.Metal)
	mkPart(parent, "LanternCap", Vector3.new(0.76, 0.24, 0.76), bracketCF * CFrame.new(0, -0.68, 1.18), iron, Enum.Material.Metal)
	local glass = mkPart(
		parent,
		"LanternGlass",
		Vector3.new(0.56, 0.76, 0.56),
		bracketCF * CFrame.new(0, -1.12, 1.18),
		if lit then Color3.fromRGB(255, 198, 110) else Color3.fromRGB(78, 86, 98),
		if lit then Enum.Material.Neon else Enum.Material.Glass,
		false,
		false,
		nil,
		if lit then 0.08 else 0.35
	)
	mkPart(parent, "LanternBase", Vector3.new(0.66, 0.16, 0.66), bracketCF * CFrame.new(0, -1.56, 1.18), iron, Enum.Material.Metal)
	if lit then
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 186, 102)
		pl.Brightness = 1.05
		pl.Range = 14
		pl.Shadows = false
		pl.Parent = glass
	end
end

-- ============================================================================
-- 1. HANDCRAFTED HALF-TIMBERED TUDOR HOUSE (1- OR 2-STORY, ZERO ROOF GAPS!)
-- ============================================================================
local function buildMullionedWindow(
	parent: Instance,
	wallCF: CFrame, -- origin at window center on outer wall surface, +Z pointing OUTWARD
	w: number,
	h: number,
	woodCol: Color3,
	shutterCol: Color3,
	state: "Lit" | "Dark" | "Boarded",
	ruined: boolean,
	hasPlanter: boolean
)
	local frameT = 0.24
	local glassCol = if state == "Lit" then Color3.fromRGB(255, 196, 106) else Color3.fromRGB(34, 40, 52)
	local glassMat = if state == "Lit" then Enum.Material.Neon else Enum.Material.Glass
	local glassTrans = if state == "Lit" then 0.14 else 0.2

	-- Recessed glass pane (offset +0.05 outside plaster so zero z-fighting)
	mkPart(parent, "WinGlass", Vector3.new(w - 0.22, h - 0.22, 0.12), wallCF * CFrame.new(0, 0, 0.06), glassCol, glassMat, false, false, nil, glassTrans)

	-- Outer dark timber window frame + cross mullions
	mkPart(parent, "WinFrameTop", Vector3.new(w + 0.24, frameT, 0.28), wallCF * CFrame.new(0, h * 0.5, 0.14), woodCol, Enum.Material.Wood)
	mkPart(parent, "WinFrameBot", Vector3.new(w + 0.52, frameT + 0.08, 0.44), wallCF * CFrame.new(0, -h * 0.5 - 0.04, 0.22), woodCol, Enum.Material.Wood)
	mkPart(parent, "WinFrameL", Vector3.new(frameT, h, 0.26), wallCF * CFrame.new(-w * 0.5, 0, 0.14), woodCol, Enum.Material.Wood)
	mkPart(parent, "WinFrameR", Vector3.new(frameT, h, 0.26), wallCF * CFrame.new(w * 0.5, 0, 0.14), woodCol, Enum.Material.Wood)
	mkPart(parent, "WinMullionV", Vector3.new(0.14, h - 0.16, 0.18), wallCF * CFrame.new(0, 0, 0.16), woodCol, Enum.Material.Wood)
	mkPart(parent, "WinMullionH", Vector3.new(w - 0.16, 0.14, 0.18), wallCF * CFrame.new(0, 0.08, 0.16), woodCol, Enum.Material.Wood)

	-- Left & Right open shutters (1 shutter slightly crooked if ruined)
	local shW = w * 0.42
	local leftTilt = if ruined and state ~= "Lit" then math.rad(7) else 0
	mkPart(parent, "ShutterL", Vector3.new(shW, h - 0.08, 0.14), wallCF * CFrame.new(-(w * 0.5 + shW * 0.5 + 0.12), 0, 0.16) * CFrame.Angles(0, math.rad(-10), leftTilt), shutterCol, Enum.Material.WoodPlanks)
	mkPart(parent, "ShutterR", Vector3.new(shW, h - 0.08, 0.14), wallCF * CFrame.new(w * 0.5 + shW * 0.5 + 0.12, 0, 0.16) * CFrame.Angles(0, math.rad(10), 0), shutterCol, Enum.Material.WoodPlanks)

	-- Neatly boarded planks for battle-damaged windows
	if state == "Boarded" then
		mkPart(parent, "BoardA", Vector3.new(w + 0.45, 0.34, 0.14), wallCF * CFrame.new(0, 0.32, 0.28) * CFrame.Angles(0, 0, math.rad(9)), Color3.fromRGB(116, 86, 54), Enum.Material.WoodPlanks)
		mkPart(parent, "BoardB", Vector3.new(w + 0.45, 0.34, 0.14), wallCF * CFrame.new(0, -0.34, 0.30) * CFrame.Angles(0, 0, math.rad(-7)), Color3.fromRGB(104, 76, 48), Enum.Material.WoodPlanks)
	end

	-- Optional wooden planter box under intact windows
	if hasPlanter then
		mkPart(parent, "PlanterBox", Vector3.new(w + 0.3, 0.55, 0.58), wallCF * CFrame.new(0, -h * 0.5 - 0.42, 0.36), woodCol, Enum.Material.WoodPlanks)
		local folCol = if ruined then Color3.fromRGB(108, 102, 58) else Color3.fromRGB(64, 126, 54)
		local bloomCols = {
			Color3.fromRGB(238, 74, 72),
			Color3.fromRGB(252, 212, 74),
			Color3.fromRGB(246, 142, 186),
		}
		for bi = -1, 1 do
			mkPart(parent, "LeafPlanterTuft", Vector3.new(0.62, 0.46, 0.54), wallCF * CFrame.new(bi * (w * 0.28), -h * 0.5 - 0.08, 0.42), folCol, Enum.Material.Grass, false, false, Enum.PartType.Ball)
			if not ruined then
				mkPart(parent, "PetalPlanterBloom", Vector3.new(0.28, 0.24, 0.28), wallCF * CFrame.new(bi * (w * 0.28) + 0.08, -h * 0.5 + 0.14, 0.46), bloomCols[bi + 2], Enum.Material.SmoothPlastic, false, false, Enum.PartType.Ball)
			end
		end
	end
end

local function addTimberBayFraming(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	d: number,
	baseY: number,
	timberCol: Color3
)
	local postT = 0.72
	local beamT = 0.42
	local halfW = w * 0.5
	local halfD = d * 0.5
	local midY = baseY + h * 0.5
	local topY = baseY + h

	-- 4 Corner Posts
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mkPart(parent, "CornerPost", Vector3.new(postT, h + 0.12, postT), cf * CFrame.new(sx * (halfW + 0.04), midY, sz * (halfD + 0.04)), timberCol, Enum.Material.Wood, false, true)
		end
	end

	-- Horizontal sill, mid-girt, and top wall-plate beams on all 4 faces
	for _, bY in ipairs({ baseY + 0.20, baseY + h * 0.52, topY - 0.20 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mkPart(parent, "HBeamFB", Vector3.new(w + 0.56, beamT, 0.32), cf * CFrame.new(0, bY, sz * (halfD + 0.08)), timberCol, Enum.Material.Wood)
		end
		for _, sx in ipairs({ -1, 1 }) do
			mkPart(parent, "HBeamLR", Vector3.new(0.32, beamT, d + 0.56), cf * CFrame.new(sx * (halfW + 0.08), bY, 0), timberCol, Enum.Material.Wood)
		end
	end

	-- Intermediate vertical bay studs spaced every ~4.6 studs + neat small upper corner knee braces
	local xBays = math.max(2, math.floor(w / 4.8 + 0.5))
	for i = 1, xBays - 1 do
		local bx = -halfW + (i / xBays) * w
		for _, sz in ipairs({ -1, 1 }) do
			mkPart(parent, "StudFB", Vector3.new(0.36, h, 0.26), cf * CFrame.new(bx, midY, sz * (halfD + 0.06)), timberCol, Enum.Material.Wood)
		end
	end
	local zBays = math.max(2, math.floor(d / 4.8 + 0.5))
	for i = 1, zBays - 1 do
		local bz = -halfD + (i / zBays) * d
		for _, sx in ipairs({ -1, 1 }) do
			mkPart(parent, "StudLR", Vector3.new(0.26, h, 0.36), cf * CFrame.new(sx * (halfW + 0.06), midY, bz), timberCol, Enum.Material.Wood)
		end
	end

	-- Small neat diagonal knee braces in top bay corners ONLY (NO giant crude X across center!)
	local braceLen = 1.65
	for _, sz in ipairs({ -1, 1 }) do
		for _, sx in ipairs({ -1, 1 }) do
			local pTop = (cf * CFrame.new(sx * (halfW - 1.35), topY - 0.22, sz * (halfD + 0.08))).Position
			local pSide = (cf * CFrame.new(sx * (halfW - 0.12), topY - 1.45, sz * (halfD + 0.08))).Position
			addBeamBetween(parent, "KneeBrace", pTop, pSide, 0.22, 0.22, timberCol, Enum.Material.Wood)
		end
	end
	local _ = braceLen
end

function VillageArchKit.BuildTudorHouse(parent: Instance, opts: TudorHouseOpts): Model
	local m = Instance.new("Model")
	m.Name = opts.Name
	m.Parent = parent

	local cf = opts.CFrame
	local W = opts.Width
	local H = opts.Height
	local D = opts.Depth
	local stories = if (opts.Stories or 1) >= 2 then 2 else 1
	local ruined = (opts.Mode == "Ruined")

	-- Cohesive fantasy-anime palette
	local cobbleCol = Color3.fromRGB(108, 102, 94)
	local slateCol = Color3.fromRGB(86, 84, 82)
	local quoinCol = Color3.fromRGB(128, 122, 112)
	local plasterCol = if ruined then Color3.fromRGB(178, 165, 140) else Color3.fromRGB(218, 204, 178)
	local timberCol = if ruined then Color3.fromRGB(66, 44, 28) else Color3.fromRGB(78, 52, 32)
	local shutterCol = if ruined then Color3.fromRGB(74, 56, 42) else Color3.fromRGB(64, 92, 68)
	local roofCol = opts.RoofColor or (if ruined then Color3.fromRGB(116, 56, 38) else Color3.fromRGB(142, 68, 42))
	local roofRibCol = roofCol:Lerp(Color3.fromRGB(44, 24, 16), 0.30)
	local fasciaCol = timberCol:Lerp(Color3.fromRGB(36, 24, 16), 0.22)

	-- 1) 2-TIER STONE MASONRY FOUNDATION + CORNER QUOINS + 3-STEP PORCH STAIRCASE
	local fndLowH, fndUpH = 0.85, 1.15
	local fndTopY = fndLowH + fndUpH -- 2.00 studs
	mkPart(m, "FoundationLower", Vector3.new(W + 2.2, fndLowH, D + 2.2), cf * CFrame.new(0, fndLowH * 0.5, 0), cobbleCol, Enum.Material.Cobblestone, true, true)
	mkPart(m, "FoundationUpper", Vector3.new(W + 1.4, fndUpH, D + 1.4), cf * CFrame.new(0, fndLowH + fndUpH * 0.5, 0), slateCol, Enum.Material.Slate, true, true)

	-- Alternating protruding stone corner quoins on foundation corners
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mkPart(m, "CornerQuoinA", Vector3.new(1.15, 0.72, 1.15), cf * CFrame.new(sx * (W * 0.5 + 0.42), 0.60, sz * (D * 0.5 + 0.42)), quoinCol, Enum.Material.Cobblestone)
			mkPart(m, "CornerQuoinB", Vector3.new(0.95, 0.72, 0.95), cf * CFrame.new(sx * (W * 0.5 + 0.36), 1.48, sz * (D * 0.5 + 0.36)), quoinCol, Enum.Material.Cobblestone)
		end
	end

	-- 3-Step stone porch staircase in front of door (+Z center)
	local doorX = if W >= 16 then -W * 0.16 else 0
	for st = 1, 3 do
		local stepH = fndTopY * (st / 3)
		local stepZ = D * 0.5 + 0.75 + (3 - st) * 0.85
		mkPart(m, "PorchStep_" .. tostring(st), Vector3.new(4.2, stepH, 0.95), cf * CFrame.new(doorX, stepH * 0.5, stepZ), quoinCol, Enum.Material.Cobblestone, true, false)
	end

	-- 2) GROUND STORY HALF-TIMBERED WALLS
	local floor1H = if stories == 2 then H * 0.54 else H
	mkPart(m, "GroundWallBody", Vector3.new(W, floor1H, D), cf * CFrame.new(0, fndTopY + floor1H * 0.5, 0), plasterCol, Enum.Material.Plaster, true, true)
	addTimberBayFraming(m, cf, W, floor1H, D, fndTopY, timberCol)

	-- 3) OPTIONAL OVERHANGING SECOND STORY (WITH WOODEN CORBEL BRACKETS)
	local wallTopY = fndTopY + floor1H
	local upperW, upperD = W, D
	if stories == 2 then
		local floor2H = H * 0.46
		upperW = W + 1.2
		upperD = D + 1.2
		-- Overhang soffit & spaced wooden corbel brackets
		mkPart(m, "UpperOverhangTrim", Vector3.new(upperW + 0.3, 0.42, upperD + 0.3), cf * CFrame.new(0, wallTopY + 0.18, 0), timberCol, Enum.Material.Wood, false, true)
		local corbelCount = math.max(3, math.floor(W / 3.8))
		for ci = 0, corbelCount do
			local cx = -W * 0.44 + (ci / corbelCount) * (W * 0.88)
			for _, sz in ipairs({ -1, 1 }) do
				mkPart(m, "CorbelBracket", Vector3.new(0.38, 0.95, 0.72), cf * CFrame.new(cx, wallTopY - 0.35, sz * (D * 0.5 + 0.32)), timberCol, Enum.Material.Wood)
			end
		end
		mkPart(m, "UpperWallBody", Vector3.new(upperW, floor2H, upperD), cf * CFrame.new(0, wallTopY + floor2H * 0.5, 0), plasterCol:Lerp(Color3.new(1, 1, 1), 0.04), Enum.Material.Plaster, true, true)
		addTimberBayFraming(m, cf, upperW, floor2H, upperD, wallTopY, timberCol)
		wallTopY += floor2H
	end

	-- 4) RECESSED FRAMED FRONT DOOR + PITCHED PORCH AWNING + HANGING LANTERN
	local doorW, doorH = 3.0, math.min(5.2, floor1H - 0.8)
	local doorBaseY = fndTopY
	local doorCF = cf * CFrame.new(doorX, doorBaseY + doorH * 0.5, D * 0.5)
	mkPart(m, "DoorRecessPanel", Vector3.new(doorW, doorH, 0.24), doorCF * CFrame.new(0, 0, 0.06), Color3.fromRGB(92, 58, 34), Enum.Material.WoodPlanks)
	mkPart(m, "DoorJambL", Vector3.new(0.42, doorH + 0.2, 0.46), doorCF * CFrame.new(-doorW * 0.5 - 0.14, 0, 0.18), timberCol, Enum.Material.Wood)
	mkPart(m, "DoorJambR", Vector3.new(0.42, doorH + 0.2, 0.46), doorCF * CFrame.new(doorW * 0.5 + 0.14, 0, 0.18), timberCol, Enum.Material.Wood)
	mkPart(m, "DoorLintel", Vector3.new(doorW + 1.0, 0.52, 0.54), doorCF * CFrame.new(0, doorH * 0.5 + 0.20, 0.22), timberCol, Enum.Material.Wood)
	-- Wrought iron strap hinges & brass ring handle
	local ironCol = Color3.fromRGB(38, 40, 46)
	mkPart(m, "DoorHingeTop", Vector3.new(1.45, 0.18, 0.08), doorCF * CFrame.new(-doorW * 0.24, doorH * 0.28, 0.21), ironCol, Enum.Material.Metal)
	mkPart(m, "DoorHingeBot", Vector3.new(1.45, 0.18, 0.08), doorCF * CFrame.new(-doorW * 0.24, -doorH * 0.26, 0.21), ironCol, Enum.Material.Metal)
	mkPart(m, "DoorHandle", Vector3.new(0.28, 0.28, 0.16), doorCF * CFrame.new(doorW * 0.30, -0.15, 0.24), Color3.fromRGB(228, 184, 72), Enum.Material.Metal, false, false, Enum.PartType.Ball)

	-- Pitched porch awning over door + angled support struts + hanging lantern
	local awnY = doorBaseY + doorH + 0.72
	mkPart(m, "PorchAwningRoof", Vector3.new(doorW + 2.2, 0.32, 2.65), cf * CFrame.new(doorX, awnY, D * 0.5 + 1.15) * CFrame.Angles(math.rad(22), 0, 0), roofCol, Enum.Material.WoodPlanks, false, true)
	mkPart(m, "PorchAwningFascia", Vector3.new(doorW + 2.3, 0.36, 0.22), cf * CFrame.new(doorX, awnY - 0.46, D * 0.5 + 2.38), fasciaCol, Enum.Material.Wood)
	for _, sx in ipairs({ -1, 1 }) do
		local pWall = (cf * CFrame.new(doorX + sx * (doorW * 0.5 + 0.65), awnY - 1.55, D * 0.5 + 0.12)).Position
		local pTip = (cf * CFrame.new(doorX + sx * (doorW * 0.5 + 0.65), awnY - 0.35, D * 0.5 + 2.05)).Position
		addBeamBetween(m, "PorchStrut", pWall, pTip, 0.26, 0.26, timberCol, Enum.Material.Wood)
	end
	addHangingLantern(m, cf * CFrame.new(doorX + doorW * 0.5 + 1.05, doorBaseY + doorH - 0.45, D * 0.5 + 0.08), true)

	-- 5) MULTI-PANE MULLIONED WINDOWS WITH SHUTTERS (FRONT + SIDES + UPPER STORY)
	local winY1 = fndTopY + floor1H * 0.54
	local winStateFront: "Lit" | "Dark" | "Boarded" = if ruined then "Lit" else "Lit"
	local winXFront = if W >= 16 then W * 0.26 else W * 0.30
	if math.abs(winXFront - doorX) > 3.2 then
		buildMullionedWindow(m, cf * CFrame.new(winXFront, winY1, D * 0.5), 2.3, 2.3, timberCol, shutterCol, winStateFront, ruined, not ruined)
	end
	if W >= 14 and math.abs(-winXFront - doorX) > 3.2 then
		buildMullionedWindow(m, cf * CFrame.new(-winXFront, winY1, D * 0.5), 2.2, 2.2, timberCol, shutterCol, if ruined then "Boarded" else "Lit", ruined, false)
	end
	-- Left & Right Side Wall Windows
	buildMullionedWindow(m, cf * CFrame.new(W * 0.5, winY1, 0) * CFrame.Angles(0, math.rad(90), 0), 2.3, 2.2, timberCol, shutterCol, if ruined then "Dark" else "Lit", ruined, not ruined)
	buildMullionedWindow(m, cf * CFrame.new(-W * 0.5, winY1, 0) * CFrame.Angles(0, math.rad(-90), 0), 2.3, 2.2, timberCol, shutterCol, if ruined then "Boarded" else "Lit", ruined, false)

	-- Upper story windows (for 2-story houses)
	if stories == 2 then
		local winY2 = fndTopY + floor1H + (H * 0.46) * 0.52
		buildMullionedWindow(m, cf * CFrame.new(-upperW * 0.25, winY2, upperD * 0.5), 2.3, 2.2, timberCol, shutterCol, "Lit", ruined, true)
		buildMullionedWindow(m, cf * CFrame.new(upperW * 0.25, winY2, upperD * 0.5), 2.3, 2.2, timberCol, shutterCol, if ruined then "Dark" else "Lit", ruined, not ruined)
	end

	-- 6) FLUSH OVERHANGING SHINGLED GABLED ROOF + SOLID GABLE END TRIANGLES (ZERO GAPS!)
	local roofH = math.clamp(upperD * 0.44, 4.4, 7.2)
	local halfRun = upperD * 0.5
	local eaveOut = 1.9
	local gableOut = 1.75
	local roofT = 0.46

	-- Solid triangular attic prism (2 flush WedgeParts spanning full upperW -> ZERO gap possible!)
	mkWedge(m, "GableAtticFront", Vector3.new(upperW, roofH, halfRun), cf * CFrame.new(0, wallTopY + roofH * 0.5, halfRun * 0.5) * CFrame.Angles(0, math.rad(180), 0), plasterCol, Enum.Material.Plaster, true, true)
	mkWedge(m, "GableAtticBack", Vector3.new(upperW, roofH, halfRun), cf * CFrame.new(0, wallTopY + roofH * 0.5, -halfRun * 0.5), plasterCol, Enum.Material.Plaster, true, true)

	-- Gable end Tudor king-post & collar-tie framing on Left & Right faces
	for _, sx in ipairs({ -1, 1 }) do
		local gx = sx * (upperW * 0.5 + 0.08)
		mkPart(m, "GableKingPost", Vector3.new(0.24, roofH - 0.3, 0.36), cf * CFrame.new(gx, wallTopY + roofH * 0.5, 0), timberCol, Enum.Material.Wood)
		mkPart(m, "GableCollarTie", Vector3.new(0.24, 0.34, upperD * 0.52), cf * CFrame.new(gx, wallTopY + roofH * 0.44, 0), timberCol, Enum.Material.Wood)
	end

	-- Sloped overhanging front & back roof panels seated 100% FLUSH on gable prism
	local theta = math.atan2(roofH, halfRun)
	local totalHorizRun = halfRun + eaveOut
	local totalVertDrop = totalHorizRun * (roofH / halfRun)
	local slopeLen = math.sqrt(totalHorizRun * totalHorizRun + totalVertDrop * totalVertDrop)
	local roofSpanX = upperW + gableOut * 2
	local ridgeBase = Vector3.new(0, wallTopY + roofH, 0)

	for _, side in ipairs({ 1, -1 }) do
		-- side = 1 -> front (+Z), side = -1 -> back (-Z)
		local vDir = Vector3.new(0, -math.sin(theta), side * math.cos(theta))
		local vNorm = Vector3.new(0, math.cos(theta), side * math.sin(theta))
		local slopeRot = CFrame.Angles(side * theta, 0, 0)
		local slabMid = ridgeBase + vDir * (slopeLen * 0.5) + vNorm * (roofT * 0.5)
		mkPart(m, if side == 1 then "RoofSlopeFront" else "RoofSlopeBack", Vector3.new(roofSpanX, roofT, slopeLen), cf * CFrame.new(slabMid) * slopeRot, roofCol, Enum.Material.WoodPlanks, true, true)

		-- 4 Layered horizontal shingle-course trim ribs for rich anime-medieval roof silhouette
		for ci = 1, 4 do
			local frac = (ci - 0.12) / 4
			local ribPos = ridgeBase + vDir * (slopeLen * frac) + vNorm * (roofT + 0.06)
			mkPart(m, "ShingleCourse", Vector3.new(roofSpanX + 0.08, 0.14, 0.34), cf * CFrame.new(ribPos) * slopeRot, roofRibCol, Enum.Material.Slate)
		end

		-- Contrasting eave fascia trim board at the bottom edge of the roof
		local eaveTip = ridgeBase + vDir * slopeLen + vNorm * (roofT * 0.45)
		mkPart(m, "EaveFascia", Vector3.new(roofSpanX + 0.18, 0.56, 0.24), cf * CFrame.new(eaveTip), fasciaCol, Enum.Material.Wood)

		-- Exposed timber rafter tails protruding beneath eaves every ~2.8 studs
		local rafterCount = math.max(4, math.floor(roofSpanX / 2.9))
		for ri = 0, rafterCount do
			local rx = -(roofSpanX * 0.46) + (ri / rafterCount) * (roofSpanX * 0.92)
			local rPos = ridgeBase + Vector3.new(rx, 0, 0) + vDir * (slopeLen - 0.95) - vNorm * 0.18
			mkPart(m, "RafterTail", Vector3.new(0.28, 0.34, 2.05), cf * CFrame.new(rPos) * slopeRot, timberCol, Enum.Material.Wood)
		end

		-- Left & Right dark timber verge boards (bargeboards) framing the gable overhang
		for _, sx in ipairs({ -1, 1 }) do
			local vx = sx * (roofSpanX * 0.5 - 0.16)
			local vPos = ridgeBase + Vector3.new(vx, 0, 0) + vDir * (slopeLen * 0.5) + vNorm * (roofT * 0.35)
			mkPart(m, "VergeBoard", Vector3.new(0.34, 0.64, slopeLen + 0.15), cf * CFrame.new(vPos) * slopeRot, fasciaCol, Enum.Material.Wood)
		end
	end

	-- Horizontal ridge cap beam + decorative finial caps
	mkPart(m, "RidgeCapBeam", Vector3.new(roofSpanX + 0.45, 0.68, 0.78), cf * CFrame.new(0, wallTopY + roofH + roofT * 0.62, 0), fasciaCol, Enum.Material.Wood, false, true)
	for _, sx in ipairs({ -1, 1 }) do
		mkPart(m, "RidgeFinial", Vector3.new(0.54, 1.05, 0.54), cf * CFrame.new(sx * (roofSpanX * 0.5 + 0.1), wallTopY + roofH + roofT + 0.35, 0), timberCol, Enum.Material.Wood)
	end

	-- 7) MULTI-PART STONE BRICK CHIMNEY + RISING SMOKE
	local chimX = W * 0.28
	local chimZ = -halfRun * 0.38
	local chimBaseY = wallTopY + roofH * 0.35
	local chimH = roofH * 0.92 + 2.4
	mkPart(m, "ChimneyShaft", Vector3.new(2.2, chimH, 2.2), cf * CFrame.new(chimX, chimBaseY + chimH * 0.5, chimZ), cobbleCol, Enum.Material.Cobblestone, true, true)
	mkPart(m, "ChimneyCollar", Vector3.new(2.75, 0.48, 2.75), cf * CFrame.new(chimX, chimBaseY + chimH - 0.65, chimZ), slateCol, Enum.Material.Slate)
	mkPart(m, "ChimneyCap", Vector3.new(2.95, 0.44, 2.95), cf * CFrame.new(chimX, chimBaseY + chimH + 0.15, chimZ), quoinCol, Enum.Material.Cobblestone)
	local flue = mkPart(m, "ChimneyFlue", Vector3.new(1.5, 0.25, 1.5), cf * CFrame.new(chimX, chimBaseY + chimH + 0.34, chimZ), Color3.fromRGB(22, 20, 20), Enum.Material.Slate)
	addSmokeVFX(flue, if ruined then 7 else 4, if ruined then 1.05 else 0.75)

	-- Battle damage storytelling for "Ruined" mode (roof stays structurally seated!)
	if ruined then
		-- Dark charred roof patch + exposed broken rafter tips on front slope
		local vDirF = Vector3.new(0, -math.sin(theta), math.cos(theta))
		local vNormF = Vector3.new(0, math.cos(theta), math.sin(theta))
		local charPos = ridgeBase + Vector3.new(-W * 0.22, 0, 0) + vDirF * (slopeLen * 0.42) + vNormF * (roofT + 0.08)
		mkPart(m, "CharredRoofPatch", Vector3.new(3.6, 0.16, 2.8), cf * CFrame.new(charPos) * CFrame.Angles(theta, 0, 0), Color3.fromRGB(32, 28, 26), Enum.Material.Slate)
		for ri = -1, 1 do
			local bPos = charPos + Vector3.new(ri * 0.9, 0.12, 0)
			mkPart(m, "BrokenRafterTip", Vector3.new(0.24, 0.24, 1.8), cf * CFrame.new(bPos) * CFrame.Angles(theta + math.rad(14), math.rad(ri * 12), 0), Color3.fromRGB(48, 34, 24), Enum.Material.Wood)
		end
		-- Scattered fallen roof tiles & charred plank near house base
		for ti, off in ipairs({ Vector3.new(-W * 0.35, 0.12, D * 0.5 + 2.4), Vector3.new(-W * 0.18, 0.12, D * 0.5 + 3.1), Vector3.new(W * 0.36, 0.12, D * 0.5 + 2.2) }) do
			mkPart(m, "FallenTile_" .. tostring(ti), Vector3.new(1.2, 0.18, 0.85), cf * CFrame.new(off) * CFrame.Angles(0, math.rad(ti * 37), 0), roofCol, Enum.Material.Slate)
		end
	end

	-- 8) OPTIONAL BLACKSMITH FORGE LEAN-TO PORCH (HasForgePorch)
	if opts.HasForgePorch then
		local fx = W * 0.5 + 3.6
		local forgeW, forgeD, forgeH = 6.8, D * 0.76, 6.4
		-- Lean-to timber posts + angled shingled roof
		for _, sz in ipairs({ -1, 1 }) do
			mkPart(m, "ForgePost", Vector3.new(0.58, forgeH, 0.58), cf * CFrame.new(W * 0.5 + forgeW - 0.5, forgeH * 0.5, sz * (forgeD * 0.46)), timberCol, Enum.Material.Wood, true, true)
		end
		mkPart(m, "ForgeLeanToRoof", Vector3.new(forgeW + 1.4, 0.38, forgeD + 1.6), cf * CFrame.new(fx, forgeH + 0.85, 0) * CFrame.Angles(0, 0, math.rad(-18)), roofCol, Enum.Material.WoodPlanks, true, true)
		-- Glowing stone forge hearth
		mkPart(m, "ForgeHearthBase", Vector3.new(3.0, 2.4, 3.2), cf * CFrame.new(W * 0.5 + 1.6, 1.2, -1.6), cobbleCol, Enum.Material.Cobblestone, true, true)
		local coals = mkPart(m, "ForgeCoals", Vector3.new(2.0, 0.45, 2.0), cf * CFrame.new(W * 0.5 + 1.6, 2.45, -1.6), Color3.fromRGB(255, 118, 28), Enum.Material.Neon)
		addFireVFX(coals, 0.65, 18, 1.8)
		-- Tree stump + iron anvil
		mkPart(m, "AnvilStump", Vector3.new(1.5, 1.5, 1.5), cf * CFrame.new(fx + 0.6, 0.75, 1.2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(88, 60, 38), Enum.Material.Wood, true, false, Enum.PartType.Cylinder)
		mkPart(m, "AnvilBase", Vector3.new(1.3, 0.42, 0.85), cf * CFrame.new(fx + 0.6, 1.68, 1.2), ironCol, Enum.Material.Metal)
		mkPart(m, "AnvilTop", Vector3.new(2.05, 0.48, 0.92), cf * CFrame.new(fx + 0.6, 2.10, 1.2), Color3.fromRGB(58, 62, 70), Enum.Material.Metal)
		-- Water quench barrel
		mkPart(m, "QuenchBarrel", Vector3.new(2.1, 1.65, 1.65), cf * CFrame.new(fx + 1.5, 1.05, -2.0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(102, 68, 40), Enum.Material.WoodPlanks, true, false, Enum.PartType.Cylinder)
		mkPart(m, "QuenchWater", Vector3.new(0.12, 1.42, 1.42), cf * CFrame.new(fx + 1.5, 2.02, -2.0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 152, 206), Enum.Material.Glass, false, false, Enum.PartType.Cylinder, 0.2)
	end

	return m
end

-- ============================================================================
-- 2. ROOFED STONE & TIMBER VILLAGE GATEHOUSE
-- ============================================================================
function VillageArchKit.BuildVillageGatehouse(parent: Instance, cf: CFrame, mode: "Ruined" | "Living"): Model
	local m = Instance.new("Model")
	m.Name = "WestArchwayGate"
	m.Parent = parent

	local cobble = Color3.fromRGB(122, 114, 102)
	local slate = Color3.fromRGB(84, 82, 82)
	local timber = Color3.fromRGB(76, 50, 32)
	local woodPlank = Color3.fromRGB(108, 72, 42)
	local roofCol = if mode == "Ruined" then Color3.fromRGB(118, 56, 38) else Color3.fromRGB(148, 68, 42)
	local iron = Color3.fromRGB(42, 44, 50)
	local spanZ = 8.8 -- pier centers at Z = +-8.8 -> generous ~13-stud clear road width!

	-- Twin stepped cobblestone & timber guard piers
	for _, sz in ipairs({ -1, 1 }) do
		local pCF = cf * CFrame.new(0, 0, sz * spanZ)
		mkPart(m, "PierFoot", Vector3.new(5.2, 1.8, 5.2), pCF * CFrame.new(0, 0.9, 0), slate, Enum.Material.Slate, true, true)
		mkPart(m, "PierShaft", Vector3.new(4.2, 11.4, 4.2), pCF * CFrame.new(0, 1.8 + 5.7, 0), cobble, Enum.Material.Cobblestone, true, true)
		mkPart(m, "PierCap", Vector3.new(4.9, 1.3, 4.9), pCF * CFrame.new(0, 13.85, 0), slate, Enum.Material.Slate, true, true)
		-- Corner quoins & timber cap collars
		for _, qx in ipairs({ -1, 1 }) do
			for _, qz in ipairs({ -1, 1 }) do
				mkPart(m, "PierQuoin", Vector3.new(0.85, 11.4, 0.85), pCF * CFrame.new(qx * 1.95, 7.5, qz * 1.95), timber, Enum.Material.Wood)
			end
		end
		-- Corbel brackets supporting overhead lintel
		mkPart(m, "GateCorbel", Vector3.new(1.8, 2.4, 2.0), cf * CFrame.new(0, 12.6, sz * (spanZ - 2.4)) * CFrame.Angles(sz * math.rad(28), 0, 0), timber, Enum.Material.Wood)

		-- Swung-open iron-banded wooden gate leaf (swung inward +X so road is 100% walkable!)
		local leafCF = cf * CFrame.new(2.2, 5.2, sz * (spanZ - 2.35)) * CFrame.Angles(0, sz * math.rad(-14), 0)
		mkPart(m, "GateLeaf", Vector3.new(4.4, 9.2, 0.55), leafCF, woodPlank, Enum.Material.WoodPlanks, true, true)
		mkPart(m, "GateBandTop", Vector3.new(4.5, 0.36, 0.66), leafCF * CFrame.new(0, 2.6, 0), iron, Enum.Material.Metal)
		mkPart(m, "GateBandBot", Vector3.new(4.5, 0.36, 0.66), leafCF * CFrame.new(0, -2.6, 0), iron, Enum.Material.Metal)

		-- Hanging iron lantern on road-facing side of pier
		addHangingLantern(m, cf * CFrame.new(2.15, 10.6, sz * (spanZ - 1.2)) * CFrame.Angles(0, math.rad(90), 0), true)

		-- Weathered cloth pennant hanging off outer face
		local penCol = if mode == "Ruined" then Color3.fromRGB(154, 42, 36) else Color3.fromRGB(36, 112, 168)
		mkPart(m, "GatePennant", Vector3.new(0.16, 4.6, 1.8), cf * CFrame.new(2.3, 9.8, sz * spanZ), penCol, Enum.Material.Fabric)
		mkPart(m, "GatePennantTrim", Vector3.new(0.20, 0.32, 1.9), cf * CFrame.new(2.3, 12.0, sz * spanZ), Color3.fromRGB(224, 184, 72), Enum.Material.Metal)
	end

	-- Heavy timber crossbar lintel + pitched gabled shingled gatehouse roof
	local beamY = 14.8
	local totalZ = spanZ * 2 + 5.6
	mkPart(m, "GateLintelMain", Vector3.new(4.6, 2.2, totalZ), cf * CFrame.new(0, beamY, 0), timber, Enum.Material.Wood, true, true)
	mkPart(m, "GateCrestPlaque", Vector3.new(4.9, 1.5, 6.4), cf * CFrame.new(0, beamY + 0.1, 0), Color3.fromRGB(54, 38, 24), Enum.Material.WoodPlanks)
	mkPart(m, "GateCrestGold", Vector3.new(5.0, 0.22, 6.6), cf * CFrame.new(0, beamY + 0.85, 0), Color3.fromRGB(228, 184, 72), Enum.Material.Metal)

	-- Gatehouse Gabled Roof (ridge runs along Z, slopes fall toward +X and -X)
	local roofBaseY = beamY + 1.1
	local roofH = 3.6
	local halfX = 3.2
	local theta = math.atan2(roofH, halfX)
	local slopeLen = math.sqrt((halfX + 1.4)^2 + (roofH + 1.4 * roofH / halfX)^2)
	-- Solid gable end wedges (front/back along Z)
	mkWedge(m, "GateGableE", Vector3.new(totalZ - 0.6, roofH, halfX), cf * CFrame.new(halfX * 0.5, roofBaseY + roofH * 0.5, 0) * CFrame.Angles(0, math.rad(-90), 0), woodPlank, Enum.Material.WoodPlanks)
	mkWedge(m, "GateGableW", Vector3.new(totalZ - 0.6, roofH, halfX), cf * CFrame.new(-halfX * 0.5, roofBaseY + roofH * 0.5, 0) * CFrame.Angles(0, math.rad(90), 0), woodPlank, Enum.Material.WoodPlanks)

	for _, side in ipairs({ 1, -1 }) do
		local vDir = Vector3.new(side * math.cos(theta), -math.sin(theta), 0)
		local vNorm = Vector3.new(side * math.sin(theta), math.cos(theta), 0)
		local sPos = Vector3.new(0, roofBaseY + roofH, 0) + vDir * (slopeLen * 0.5) + vNorm * 0.24
		mkPart(m, "GateRoofSlope", Vector3.new(slopeLen, 0.44, totalZ + 2.2), cf * CFrame.new(sPos) * CFrame.Angles(0, 0, -side * theta), roofCol, Enum.Material.WoodPlanks, true, true)
	end
	mkPart(m, "GateRidgeBeam", Vector3.new(0.75, 0.72, totalZ + 2.8), cf * CFrame.new(0, roofBaseY + roofH + 0.34, 0), timber, Enum.Material.Wood, false, true)

	return m
end

-- ============================================================================
-- 3. FORTIFIED BANDIT WATCHTOWER (X-BRACING, LADDER, BATTLEMENT, SCALLOP BANNER)
-- ============================================================================
function VillageArchKit.BuildBanditWatchtower(parent: Instance, pos: Vector3, yawDeg: number, idx: number): Model
	local m = Instance.new("Model")
	m.Name = "BanditWatchtower_" .. tostring(idx)
	m.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local timber = Color3.fromRGB(84, 56, 34)
	local darkWood = Color3.fromRGB(58, 38, 24)
	local plank = Color3.fromRGB(114, 78, 46)
	local cobble = Color3.fromRGB(98, 94, 88)
	local roofCol = Color3.fromRGB(132, 34, 30)
	local deckY = 15.6
	local roofY = 22.8
	local postOff = 3.4

	-- 4 Stone footing piers + corner timber posts + defensive wooden spikes at base
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mkPart(m, "Footing", Vector3.new(1.8, 1.8, 1.8), cf * CFrame.new(sx * postOff, 0.9, sz * postOff), cobble, Enum.Material.Cobblestone, true, true)
			mkPart(m, "CornerPost", Vector3.new(0.92, roofY, 0.92), cf * CFrame.new(sx * postOff, roofY * 0.5, sz * postOff), timber, Enum.Material.Wood, true, true)
			-- Protruding outward wooden defense spike at base corner
			local spikeCF = cf * CFrame.new(sx * (postOff + 1.2), 1.5, sz * (postOff + 1.2)) * CFrame.Angles(sz * math.rad(40), 0, -sx * math.rad(40))
			mkPart(m, "DefenseSpike", Vector3.new(0.36, 3.2, 0.36), spikeCF, darkWood, Enum.Material.Wood)
		end
	end

	-- Full diagonal X-bracing beams on all 4 bays between base and deck
	local midY = deckY * 0.5
	for _, levelBase in ipairs({ 1.6, midY }) do
		local levelTop = levelBase + (midY - 1.6)
		for _, sz in ipairs({ -1, 1 }) do
			local a1 = (cf * CFrame.new(-postOff, levelBase, sz * postOff)).Position
			local b1 = (cf * CFrame.new(postOff, levelTop, sz * postOff)).Position
			local a2 = (cf * CFrame.new(postOff, levelBase, sz * postOff)).Position
			local b2 = (cf * CFrame.new(-postOff, levelTop, sz * postOff)).Position
			addBeamBetween(m, "XBraceFB1", a1, b1, 0.34, 0.34, darkWood, Enum.Material.Wood)
			addBeamBetween(m, "XBraceFB2", a2, b2, 0.34, 0.34, darkWood, Enum.Material.Wood)
		end
		for _, sx in ipairs({ -1, 1 }) do
			local a1 = (cf * CFrame.new(sx * postOff, levelBase, -postOff)).Position
			local b1 = (cf * CFrame.new(sx * postOff, levelTop, postOff)).Position
			local a2 = (cf * CFrame.new(sx * postOff, levelBase, postOff)).Position
			local b2 = (cf * CFrame.new(sx * postOff, levelTop, -postOff)).Position
			addBeamBetween(m, "XBraceLR1", a1, b1, 0.34, 0.34, darkWood, Enum.Material.Wood)
			addBeamBetween(m, "XBraceLR2", a2, b2, 0.34, 0.34, darkWood, Enum.Material.Wood)
		end
	end

	-- Observation plank deck + protective battlement parapet railings
	mkPart(m, "Deck", Vector3.new(9.2, 0.85, 9.2), cf * CFrame.new(0, deckY, 0), plank, Enum.Material.WoodPlanks, true, true)
	for _, s in ipairs({ -1, 1 }) do
		mkPart(m, "ParapetFB", Vector3.new(9.2, 2.3, 0.42), cf * CFrame.new(0, deckY + 1.55, s * 4.4), timber, Enum.Material.WoodPlanks, true, false)
		mkPart(m, "ParapetLR", Vector3.new(0.42, 2.3, 9.2), cf * CFrame.new(s * 4.4, deckY + 1.55, 0), timber, Enum.Material.WoodPlanks, true, false)
		-- Crenellation merlons on parapet top
		for _, mo in ipairs({ -3.0, 0, 3.0 }) do
			mkPart(m, "MerlonFB", Vector3.new(1.5, 0.75, 0.52), cf * CFrame.new(mo, deckY + 3.0, s * 4.4), darkWood, Enum.Material.Wood)
			mkPart(m, "MerlonLR", Vector3.new(0.52, 0.75, 1.5), cf * CFrame.new(s * 4.4, deckY + 3.0, mo), darkWood, Enum.Material.Wood)
		end
	end

	-- Slanted wooden ladder on the +Z side leading up to observation deck
	local ladLen = math.sqrt(deckY * deckY + 3.2 * 3.2)
	local ladTilt = math.atan2(3.2, deckY)
	for _, lx in ipairs({ -0.85, 0.85 }) do
		mkPart(m, "LadderRail", Vector3.new(0.24, ladLen, 0.24), cf * CFrame.new(lx, deckY * 0.5, postOff + 1.9) * CFrame.Angles(-ladTilt, 0, 0), darkWood, Enum.Material.Wood)
	end
	for ri = 1, 8 do
		local frac = ri / 9
		mkPart(m, "LadderRung", Vector3.new(1.85, 0.18, 0.22), cf * CFrame.new(0, deckY * frac, postOff + 3.4 - 3.0 * frac), plank, Enum.Material.Wood)
	end

	-- Peaked 4-slope shingled watchtower roof (4 flush WedgeParts meeting at center apex!)
	local rH = 4.2
	local rHalf = 5.4
	mkWedge(m, "TowerRoofN", Vector3.new(rHalf * 2, rH, rHalf), cf * CFrame.new(0, roofY + rH * 0.5, -rHalf * 0.5), roofCol, Enum.Material.WoodPlanks, true, true)
	mkWedge(m, "TowerRoofS", Vector3.new(rHalf * 2, rH, rHalf), cf * CFrame.new(0, roofY + rH * 0.5, rHalf * 0.5) * CFrame.Angles(0, math.rad(180), 0), roofCol, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "TowerRoofRidge", Vector3.new(rHalf * 2 + 0.5, 0.55, 0.65), cf * CFrame.new(0, roofY + rH + 0.15, 0), darkWood, Enum.Material.Wood)
	mkPart(m, "TowerRoofRim", Vector3.new(rHalf * 2 + 0.3, 0.45, rHalf * 2 + 0.3), cf * CFrame.new(0, roofY, 0), darkWood, Enum.Material.Wood)

	-- Multi-panel scalloped crimson bandit war banner with gold trim & emblem (facing -X toward arena)
	local banX = -4.68
	mkPart(m, "BannerPole", Vector3.new(0.32, 0.32, 5.8), cf * CFrame.new(banX, deckY - 0.1, 0), darkWood, Enum.Material.Wood)
	mkPart(m, "BannerMain", Vector3.new(0.18, 9.2, 4.4), cf * CFrame.new(banX, deckY - 4.9, 0), Color3.fromRGB(168, 26, 30), Enum.Material.Fabric)
	mkPart(m, "BannerTipL", Vector3.new(0.18, 2.2, 1.5), cf * CFrame.new(banX, deckY - 10.4, -1.35), Color3.fromRGB(148, 22, 26), Enum.Material.Fabric)
	mkPart(m, "BannerTipR", Vector3.new(0.18, 2.2, 1.5), cf * CFrame.new(banX, deckY - 10.4, 1.35), Color3.fromRGB(148, 22, 26), Enum.Material.Fabric)
	mkPart(m, "BannerGoldTrim", Vector3.new(0.22, 0.36, 4.5), cf * CFrame.new(banX, deckY - 0.55, 0), Color3.fromRGB(238, 192, 68), Enum.Material.Metal)
	mkPart(m, "BannerEmblem", Vector3.new(0.24, 2.1, 2.1), cf * CFrame.new(banX - 0.04, deckY - 4.6, 0) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(238, 192, 68), Enum.Material.Metal)

	-- Iron brazier cauldron on deck with fire emitters
	local bowl = mkPart(m, "BrazierCauldron", Vector3.new(1.4, 2.2, 2.2), cf * CFrame.new(0, deckY + 1.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(44, 46, 52), Enum.Material.Metal, true, false, Enum.PartType.Cylinder)
	local ember = mkPart(m, "BrazierEmber", Vector3.new(0.45, 1.8, 1.8), cf * CFrame.new(0, deckY + 1.85, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 178, 56), Enum.Material.Neon, false, false, Enum.PartType.Cylinder)
	addFireVFX(ember, 1.15, 26, 2.1)
	local _ = bowl

	return m
end

-- ============================================================================
-- 4. AAA SCULPTED ANIME TREES (PINE, OAK, BLOSSOM PLAINS, SCORCHED DEAD)
--    ALL trunks, root flares & lower limbs: CanCollide = true
--    High overhead foliage (Y > 7): CanCollide = false
-- ============================================================================
function VillageArchKit.BuildOrganicPineTree(parent: Instance, pos: Vector3, scale: number, seed: number): Model
	local m = Instance.new("Model")
	m.Name = "OrganicPine_" .. tostring(seed)
	m.Parent = parent

	local s = scale
	local barkCol = Color3.fromRGB(74, 50, 32) -- #4A3220 dark bark
	local rootCol = Color3.fromRGB(62, 42, 26)
	local twigCol = Color3.fromRGB(68, 46, 28)
	local mossCol = Color3.fromRGB(76, 98, 54)
	local baseYaw = math.rad((seed * 37) % 360)
	local cf = CFrame.new(pos) * CFrame.Angles(0, baseYaw, 0)

	-- 4-5 Flared dark-bark root buttresses hugging Y = 0 (CanCollide = true)
	local rootCount = 4 + (seed % 2)
	for ri = 1, rootCount do
		local a = math.rad((ri - 1) * (360 / rootCount) + ((seed * 19 + ri * 23) % 24) - 12)
		local rLen = (1.75 + ((seed + ri) % 3) * 0.28) * s
		local rH = (1.35 + (ri % 2) * 0.35) * s
		local rCF = cf * CFrame.Angles(0, a, 0) * CFrame.new(0, rH * 0.48, -rLen * 0.55)
		mkWedge(m, "RootFlare_" .. tostring(ri), Vector3.new(0.72 * s, rH, rLen), rCF, rootCol, Enum.Material.Wood, true, false)
	end

	-- 3-Segment tapered bark trunk (CanCollide = true)
	mkPart(m, "TrunkLower", Vector3.new(5.2 * s, 1.78 * s, 1.78 * s), cf * CFrame.new(0, 2.6 * s, 0) * CFrame.Angles(0, 0, math.rad(91.5)), barkCol, Enum.Material.Wood, true, true, Enum.PartType.Cylinder)
	mkPart(m, "TrunkMid", Vector3.new(5.6 * s, 1.24 * s, 1.24 * s), cf * CFrame.new(-0.08 * s, 7.6 * s, 0.06 * s) * CFrame.Angles(math.rad(1.2), 0, math.rad(89)), barkCol, Enum.Material.Wood, true, true, Enum.PartType.Cylinder)
	mkPart(m, "TrunkUpper", Vector3.new(5.4 * s, 0.72 * s, 0.72 * s), cf * CFrame.new(-0.04 * s, 12.6 * s, 0.04 * s) * CFrame.Angles(0, 0, math.rad(90)), barkCol, Enum.Material.Wood, true, false, Enum.PartType.Cylinder)

	-- Small lower deadwood twigs protruding below canopy (CanCollide = true)
	for ti = 1, 2 do
		local ta = math.rad(ti * 155 + (seed * 29) % 70)
		local ty = (2.6 + ti * 0.95) * s
		local pStart = (cf * CFrame.new(0, ty, 0)).Position
		local pEnd = (cf * CFrame.new(math.cos(ta) * 1.65 * s, ty + 0.42 * s, math.sin(ta) * 1.65 * s)).Position
		local twig = addBeamBetween(m, "DeadwoodTwig_" .. tostring(ti), pStart, pEnd, 0.24 * s, 0.24 * s, twigCol, Enum.Material.Wood, false)
		twig.CanCollide = true
		twig.CanQuery = true
	end

	-- Small ground moss stones nestled near root flares (CanCollide = true)
	for mi = 1, 2 do
		local ma = math.rad(mi * 170 + 42 + (seed * 13) % 40)
		local mPos = Vector3.new(math.cos(ma) * 1.55 * s, 0.32 * s, math.sin(ma) * 1.55 * s)
		mkPart(m, "MossStone_" .. tostring(mi), Vector3.new(1.05 * s, 0.68 * s, 0.88 * s), cf * CFrame.new(mPos) * CFrame.Angles(math.rad(6), ma, math.rad(-8)), if mi == 1 then Color3.fromRGB(92, 92, 86) else mossCol, if mi == 1 then Enum.Material.Rock else Enum.Material.Grass, true, false)
	end

	-- 6-7 staggered, asymmetric sweeping pine bough tiers with 4-stop color gradient:
	-- #1B3723 (deep under-spruce) -> #2D5832 (mid pine) -> #3C6E3B -> #4F8242 (sunlit sage-emerald tips)
	local pineStops = {
		Color3.fromRGB(27, 55, 35),
		Color3.fromRGB(45, 88, 50),
		Color3.fromRGB(60, 110, 59),
		Color3.fromRGB(79, 130, 66),
	}
	local tierCount = 6 + (seed % 2)
	for tier = 1, tierCount do
		local frac = (tier - 1) / math.max(1, tierCount - 1)
		local tierY = (5.0 + frac * 11.4) * s
		local baseRad = (4.8 - frac * 3.15) * s
		local tierH = (if tier == tierCount then 2.85 else (2.55 - frac * 0.55)) * s
		local fronds = if tier <= 2 then 5 elseif tier <= tierCount - 1 then 4 else 3
		local tierYaw = math.rad(((tier * 47) + (seed * 17)) % 360)

		-- Interpolate across 4-stop color gradient
		local scaledStop = frac * (#pineStops - 1) + 1
		local idxLo = math.clamp(math.floor(scaledStop), 1, #pineStops)
		local idxHi = math.clamp(idxLo + 1, 1, #pineStops)
		local tierCol = pineStops[idxLo]:Lerp(pineStops[idxHi], scaledStop - idxLo)

		for fi = 0, fronds - 1 do
			local jitterYaw = math.rad((((seed * 11 + tier * 23 + fi * 31) % 24) - 12))
			local a = tierYaw + math.rad((fi / fronds) * 360) + jitterYaw
			local asym = 0.88 + (((seed + tier * 3 + fi * 7) % 5) * 0.065)
			local frondRad = baseRad * asym
			local frondW = frondRad * (if fronds >= 5 then 1.18 else 1.32)
			local droop = math.rad(7 + (1 - frac) * 9 + (fi % 2) * 3)
			local roll = math.rad(((fi % 2 == 0) and 4 or -4))
			-- Alternate underside deep shadow tone & sunlit outer tip variation
			local fCol = if fi % 3 == 0 then tierCol:Lerp(pineStops[1], 0.22) elseif fi % 3 == 2 then tierCol:Lerp(pineStops[4], 0.24) else tierCol
			local fCF = cf * CFrame.new(0, tierY + ((fi % 2) * 0.22 * s), 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(droop, 0, roll) * CFrame.new(0, 0, -frondRad * 0.52)
			mkWedge(m, string.format("Bough_%d_%d", tier, fi), Vector3.new(frondW, tierH, frondRad), fCF, fCol, Enum.Material.Grass, false, tier <= 2)
		end
	end

	-- Sunlit crown apex spire (CanCollide = false)
	local apexY = (5.0 + 11.4 + 2.15) * s
	mkWedge(m, "FoliageSpireA", Vector3.new(1.55 * s, 2.9 * s, 1.55 * s), cf * CFrame.new(0, apexY, -0.35 * s), pineStops[4], Enum.Material.Grass, false, false)
	mkWedge(m, "FoliageSpireB", Vector3.new(1.55 * s, 2.9 * s, 1.55 * s), cf * CFrame.Angles(0, math.rad(180), 0) * CFrame.new(0, apexY, -0.35 * s), pineStops[3], Enum.Material.Grass, false, false)

	return m
end

function VillageArchKit.BuildVillageOakTree(parent: Instance, pos: Vector3, scale: number, seed: number): Model
	local m = Instance.new("Model")
	m.Name = "VillageOak_" .. tostring(seed)
	m.Parent = parent

	local s = scale
	local bark = Color3.fromRGB(84, 56, 36)
	local rootBark = Color3.fromRGB(68, 44, 28)
	local yaw = math.rad((seed * 53) % 360)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	-- 4 Gnarled flared root buttresses hugging Y = 0 (CanCollide = true)
	for ri = 1, 4 do
		local a = math.rad((ri - 1) * 90 + ((seed * 17 + ri * 29) % 28) - 14)
		local rLen = (2.05 + (ri % 2) * 0.4) * s
		local rH = (1.55 + ((seed + ri) % 2) * 0.35) * s
		mkWedge(m, "OakRoot_" .. tostring(ri), Vector3.new(0.88 * s, rH, rLen), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, rH * 0.48, -rLen * 0.56), rootBark, Enum.Material.Wood, true, false)
	end

	-- 2-Segment slightly curved sturdy trunk (CanCollide = true)
	mkPart(m, "OakTrunkA", Vector3.new(4.8 * s, 2.05 * s, 2.05 * s), cf * CFrame.new(0, 2.35 * s, 0) * CFrame.Angles(0, 0, math.rad(95)), bark, Enum.Material.Wood, true, true, Enum.PartType.Cylinder)
	mkPart(m, "OakTrunkB", Vector3.new(4.5 * s, 1.48 * s, 1.48 * s), cf * CFrame.new(-0.42 * s, 6.35 * s, 0.22 * s) * CFrame.Angles(math.rad(6), 0, math.rad(85)), bark, Enum.Material.Wood, true, true, Enum.PartType.Cylinder)

	-- 4 Visible angled timber limbs branching into asymmetric sub-crowns (CanCollide = true)
	local limbTargets = {
		Vector3.new(-3.8, 10.6, 1.9),
		Vector3.new(3.9, 10.9, -1.5),
		Vector3.new(1.1, 10.2, 3.6),
		Vector3.new(-1.8, 10.4, -3.5),
	}
	for li, tgt in ipairs(limbTargets) do
		local pStart = (cf * CFrame.new(-0.3 * s, (6.4 + (li % 2) * 0.6) * s, 0.12 * s)).Position
		local pEnd = (cf * CFrame.new(tgt * s)).Position
		local limb = addBeamBetween(m, "OakLimb_" .. tostring(li), pStart, pEnd, 0.72 * s, 0.72 * s, bark, Enum.Material.Wood, true)
		limb.CanCollide = true
		limb.CanQuery = true
	end

	-- 15 Varied-radius overlapping ellipsoids sculpted into asymmetric sub-crowns (NEVER 1 giant ball!)
	-- 3-tier tones: deep shade (#284D26) -> lush mid-canopy (#4A8036) -> sunlit golden-olive (#7CAE46)
	local shadeCol = Color3.fromRGB(40, 77, 38)
	local midCol = Color3.fromRGB(74, 128, 54)
	local midBrightCol = Color3.fromRGB(98, 152, 62)
	local sunlitCol = Color3.fromRGB(124, 174, 70)

	local lobes = {
		-- Deep shade under-crown lobes
		{ Vector3.new(-3.6, 9.5, 1.7), Vector3.new(4.9, 3.6, 4.6), shadeCol },
		{ Vector3.new(3.4, 9.6, -1.6), Vector3.new(5.1, 3.7, 4.7), shadeCol },
		{ Vector3.new(0.8, 9.2, 3.4), Vector3.new(4.6, 3.5, 4.4), shadeCol },
		{ Vector3.new(-1.9, 9.4, -3.2), Vector3.new(4.8, 3.5, 4.5), shadeCol },
		-- Lush billowing mid-canopy sub-crowns
		{ Vector3.new(-4.3, 11.1, 2.2), Vector3.new(5.2, 4.2, 4.9), midCol },
		{ Vector3.new(4.1, 11.4, -1.3), Vector3.new(5.4, 4.3, 5.0), midCol },
		{ Vector3.new(1.3, 10.9, 3.7), Vector3.new(4.8, 4.0, 4.6), midCol },
		{ Vector3.new(-2.2, 11.2, -3.3), Vector3.new(4.9, 4.1, 4.7), midCol },
		{ Vector3.new(0.0, 11.9, 0.2), Vector3.new(6.0, 4.6, 5.7), midCol },
		{ Vector3.new(2.8, 11.2, 2.6), Vector3.new(4.4, 3.7, 4.3), midBrightCol },
		{ Vector3.new(-3.4, 11.0, -1.4), Vector3.new(4.3, 3.6, 4.2), midBrightCol },
		-- Sunlit golden-olive top clusters catching warm sunlight
		{ Vector3.new(1.9, 13.4, 1.2), Vector3.new(4.5, 3.4, 4.3), sunlitCol },
		{ Vector3.new(-2.1, 13.2, -1.2), Vector3.new(4.3, 3.3, 4.1), sunlitCol },
		{ Vector3.new(-3.2, 12.6, 2.1), Vector3.new(3.6, 2.9, 3.5), sunlitCol },
		{ Vector3.new(3.4, 12.8, -1.7), Vector3.new(3.7, 2.9, 3.6), sunlitCol },
	}
	for ci, lb in ipairs(lobes) do
		local cPos = lb[1] :: Vector3
		local cSz = lb[2] :: Vector3
		local cCol = lb[3] :: Color3
		mkPart(m, "OakCanopy_" .. tostring(ci), cSz * s, cf * CFrame.new(cPos * s), cCol, Enum.Material.Grass, false, ci <= 4, Enum.PartType.Ball)
	end

	-- Root-side fern & wildflower tufts (CanCollide = false)
	local flowerCols = { Color3.fromRGB(246, 214, 78), Color3.fromRGB(244, 244, 238), Color3.fromRGB(234, 96, 86) }
	for fi = 1, 3 do
		local fa = math.rad(fi * 115 + (seed * 31) % 60)
		local fPos = Vector3.new(math.cos(fa) * 2.15 * s, 0.36 * s, math.sin(fa) * 2.15 * s)
		mkPart(m, "LeafFern_" .. tostring(fi), Vector3.new(1.35 * s, 0.72 * s, 1.15 * s), cf * CFrame.new(fPos), midCol, Enum.Material.Grass, false, false, Enum.PartType.Ball)
		if fi == 1 then
			mkPart(m, "PetalDot", Vector3.new(0.42 * s, 0.36 * s, 0.42 * s), cf * CFrame.new(fPos + Vector3.new(0.2 * s, 0.35 * s, 0)), flowerCols[(seed % #flowerCols) + 1], Enum.Material.SmoothPlastic, false, false, Enum.PartType.Ball)
		end
	end

	return m
end

function VillageArchKit.BuildBlossomPlainsTree(parent: Instance, pos: Vector3, scale: number, seed: number): Model
	local m = Instance.new("Model")
	m.Name = "BlossomPlains_" .. tostring(seed)
	m.Parent = parent

	local s = scale
	local warmBark = Color3.fromRGB(98, 66, 46)
	local rootBark = Color3.fromRGB(80, 52, 36)
	local yaw = math.rad((seed * 61) % 360)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	-- 4 Sweeping warm-bark root flares (CanCollide = true)
	for ri = 1, 4 do
		local a = math.rad((ri - 1) * 90 + ((seed * 23 + ri * 17) % 24) - 12)
		local rLen = (1.95 + (ri % 2) * 0.35) * s
		local rH = (1.40 + ((seed + ri) % 2) * 0.30) * s
		mkWedge(m, "SakuraRoot_" .. tostring(ri), Vector3.new(0.78 * s, rH, rLen), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, rH * 0.46, -rLen * 0.55), rootBark, Enum.Material.Wood, true, false)
	end

	-- Sweeping curved warm-bark trunk & 4 angled limbs (CanCollide = true)
	mkPart(m, "SakuraTrunkA", Vector3.new(4.9 * s, 1.85 * s, 1.85 * s), cf * CFrame.new(0, 2.4 * s, 0) * CFrame.Angles(0, 0, math.rad(97)), warmBark, Enum.Material.Wood, true, true, Enum.PartType.Cylinder)
	mkPart(m, "SakuraTrunkB", Vector3.new(4.6 * s, 1.32 * s, 1.32 * s), cf * CFrame.new(-0.55 * s, 6.5 * s, 0.25 * s) * CFrame.Angles(math.rad(7), 0, math.rad(83)), warmBark, Enum.Material.Wood, true, true, Enum.PartType.Cylinder)
	for li, tgt in ipairs({
		Vector3.new(-4.4, 10.6, 1.8),
		Vector3.new(4.2, 11.1, -1.6),
		Vector3.new(1.4, 10.3, 4.1),
		Vector3.new(-2.1, 10.7, -3.7),
	}) do
		local pStart = (cf * CFrame.new(-0.35 * s, (6.5 + (li % 2) * 0.55) * s, 0.14 * s)).Position
		local pEnd = (cf * CFrame.new(tgt * s)).Position
		local limb = addBeamBetween(m, "SakuraLimb_" .. tostring(li), pStart, pEnd, 0.62 * s, 0.62 * s, warmBark, Enum.Material.Wood, true)
		limb.CanCollide = true
		limb.CanQuery = true
	end

	-- 14 Luminous sakura-blush, cream-gold & meadow-green foliage lobes (CanCollide = false)
	local blushCol = Color3.fromRGB(248, 184, 206) -- #F8B8CE
	local palePink = Color3.fromRGB(255, 224, 235) -- #FFE0EB
	local creamGold = Color3.fromRGB(255, 217, 132) -- #FFD984
	local meadowGreen = Color3.fromRGB(108, 156, 74)

	local lobes = {
		-- Subtle meadow-green under-sprigs grounding the blossom crown
		{ Vector3.new(-3.2, 9.3, 1.4), Vector3.new(4.4, 3.0, 4.2), meadowGreen },
		{ Vector3.new(3.1, 9.5, -1.3), Vector3.new(4.5, 3.0, 4.3), meadowGreen },
		{ Vector3.new(0.6, 9.2, 3.2), Vector3.new(4.1, 2.9, 4.0), meadowGreen },
		-- Wide sweeping sakura-blush main canopy clouds
		{ Vector3.new(-4.8, 10.9, 2.1), Vector3.new(5.5, 3.8, 5.1), blushCol },
		{ Vector3.new(4.5, 11.4, -1.5), Vector3.new(5.6, 3.9, 5.2), blushCol },
		{ Vector3.new(1.5, 10.8, 4.1), Vector3.new(5.0, 3.6, 4.8), blushCol },
		{ Vector3.new(-2.4, 11.1, -3.7), Vector3.new(5.1, 3.7, 4.9), blushCol },
		{ Vector3.new(0.0, 12.1, 0.2), Vector3.new(6.2, 4.3, 5.9), blushCol },
		-- Pale luminous sakura-white mid-upper blossoms
		{ Vector3.new(3.2, 11.5, 2.7), Vector3.new(4.6, 3.4, 4.4), palePink },
		{ Vector3.new(-3.7, 11.4, -1.6), Vector3.new(4.5, 3.4, 4.3), palePink },
		{ Vector3.new(-1.8, 13.3, 1.4), Vector3.new(4.7, 3.2, 4.5), palePink },
		-- Sunlit cream-gold crown highlights
		{ Vector3.new(2.2, 13.5, -1.1), Vector3.new(4.5, 3.1, 4.3), creamGold },
		{ Vector3.new(-3.4, 12.6, 2.4), Vector3.new(3.8, 2.7, 3.6), creamGold },
		{ Vector3.new(4.1, 12.8, -2.0), Vector3.new(3.7, 2.6, 3.5), palePink },
	}
	for ci, lb in ipairs(lobes) do
		local cPos = lb[1] :: Vector3
		local cSz = lb[2] :: Vector3
		local cCol = lb[3] :: Color3
		mkPart(m, "BlossomCanopy_" .. tostring(ci), cSz * s, cf * CFrame.new(cPos * s), cCol, Enum.Material.SmoothPlastic, false, ci <= 3, Enum.PartType.Ball)
	end

	-- Gentle slow-drifting sakura petal emitter hosted on invisible upper-canopy anchor
	local emitterHost = mkPart(m, "PetalEmitterAnchor", Vector3.new(7.0 * s, 1.0, 7.0 * s), cf * CFrame.new(0, 10.6 * s, 0), blushCol, Enum.Material.SmoothPlastic, false, false, nil, 1)
	emitterHost.CanQuery = false
	local petals = Instance.new("ParticleEmitter")
	petals.Name = "BlossomPetalEmitter"
	petals.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, palePink),
		ColorSequenceKeypoint.new(0.55, blushCol),
		ColorSequenceKeypoint.new(1, creamGold),
	})
	petals.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.82, 0.22),
		NumberSequenceKeypoint.new(1, 0.04),
	})
	petals.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.82, 0.20),
		NumberSequenceKeypoint.new(1, 1),
	})
	petals.Rate = 3
	petals.Lifetime = NumberRange.new(3, 5)
	petals.Speed = NumberRange.new(0.8, 1.6)
	petals.SpreadAngle = Vector2.new(65, 65)
	petals.Acceleration = Vector3.new(0.85, -1.15, 0.35)
	petals.RotSpeed = NumberRange.new(-95, 95)
	petals.Rotation = NumberRange.new(0, 360)
	petals.LightEmission = 0.2
	petals.Parent = emitterHost

	-- Subtle fallen petal ground scatter near roots (CanCollide = false)
	for pi = 1, 2 do
		local pa = math.rad(pi * 165 + (seed * 41) % 70)
		mkPart(m, "BlossomPetalGround_" .. tostring(pi), Vector3.new(2.2 * s, 0.06, 1.8 * s), cf * CFrame.new(math.cos(pa) * 2.8 * s, 0.04, math.sin(pa) * 2.8 * s) * CFrame.Angles(0, pa, 0), if pi == 1 then blushCol else palePink, Enum.Material.SmoothPlastic, false, false, nil, 0.25)
	end

	return m
end

function VillageArchKit.BuildScorchedDeadTree(parent: Instance, pos: Vector3, scale: number, seed: number): Model
	local m = Instance.new("Model")
	m.Name = "ScorchedDead_" .. tostring(seed)
	m.Parent = parent

	local s = scale
	local charCol = Color3.fromRGB(40, 36, 36) -- #282424 charcoal-obsidian
	local ashCol = Color3.fromRGB(54, 48, 48)
	local emberCol = Color3.fromRGB(255, 102, 24)
	local yaw = math.rad((seed * 43) % 360)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	-- 4 Gnarled charred root claws hugging Y = 0 (CanCollide = true)
	for ri = 1, 4 do
		local a = math.rad((ri - 1) * 90 + ((seed * 19 + ri * 23) % 30) - 15)
		local rLen = (2.15 + (ri % 2) * 0.45) * s
		local rH = (1.55 + ((seed + ri) % 2) * 0.4) * s
		mkWedge(m, "DeadRoot_" .. tostring(ri), Vector3.new(0.76 * s, rH, rLen), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, rH * 0.46, -rLen * 0.56), charCol, Enum.Material.Basalt, true, false)
	end

	-- 3 Twisted charred charcoal-obsidian trunk segments (CanCollide = true)
	mkPart(m, "DeadTrunkA", Vector3.new(4.8 * s, 1.85 * s, 1.85 * s), cf * CFrame.new(0, 2.35 * s, 0) * CFrame.Angles(0, 0, math.rad(96)), charCol, Enum.Material.Basalt, true, true, Enum.PartType.Cylinder)
	mkPart(m, "DeadTrunkB", Vector3.new(4.6 * s, 1.32 * s, 1.32 * s), cf * CFrame.new(-0.52 * s, 6.4 * s, 0.24 * s) * CFrame.Angles(math.rad(8), 0, math.rad(82)), charCol, Enum.Material.Basalt, true, true, Enum.PartType.Cylinder)
	mkPart(m, "DeadTrunkC", Vector3.new(3.8 * s, 0.86 * s, 0.86 * s), cf * CFrame.new(0.08 * s, 10.1 * s, -0.18 * s) * CFrame.Angles(math.rad(-11), 0, math.rad(94)), ashCol, Enum.Material.Wood, true, false, Enum.PartType.Cylinder)

	-- 6 Jagged split skeletal branches & forks (CanCollide = true on structural limbs)
	local branchSpecs = {
		{ Vector3.new(-0.4, 6.4, 0.2), Vector3.new(-3.9, 9.8, 1.8), 0.56 },
		{ Vector3.new(-3.7, 9.6, 1.7), Vector3.new(-5.4, 12.6, 2.7), 0.28 },
		{ Vector3.new(-0.2, 7.6, 0.0), Vector3.new(3.8, 11.4, -1.6), 0.52 },
		{ Vector3.new(3.6, 11.2, -1.5), Vector3.new(5.2, 13.8, -0.4), 0.26 },
		{ Vector3.new(0.0, 9.4, -0.1), Vector3.new(1.6, 13.4, 3.1), 0.40 },
		{ Vector3.new(0.1, 10.8, -0.2), Vector3.new(-2.4, 14.2, -2.8), 0.34 },
	}
	for bi, bs in ipairs(branchSpecs) do
		local pA = (cf * CFrame.new((bs[1] :: Vector3) * s)).Position
		local pB = (cf * CFrame.new((bs[2] :: Vector3) * s)).Position
		local thick = (bs[3] :: number) * s
		local br = addBeamBetween(m, "DeadBranch_" .. tostring(bi), pA, pB, thick, thick, if bi % 2 == 0 then ashCol else charCol, Enum.Material.Basalt, bi <= 3)
		br.CanCollide = true
		br.CanQuery = true
	end

	-- Faint glowing ember seam crevices near the roots + low-range PointLight (Range = 8, Brightness = 1.2)
	local emberSpecs = {
		{ Pos = Vector3.new(0.68, 1.35, 0.58), Size = Vector3.new(0.14, 1.55, 0.18), Rot = Vector3.new(8, 22, -14) },
		{ Pos = Vector3.new(-0.76, 1.85, -0.42), Size = Vector3.new(0.14, 1.25, 0.16), Rot = Vector3.new(-10, -35, 16) },
		{ Pos = Vector3.new(0.15, 0.85, -0.88), Size = Vector3.new(0.16, 0.95, 0.14), Rot = Vector3.new(14, 10, 6) },
	}
	for ei, es in ipairs(emberSpecs) do
		local seam = mkPart(
			m,
			"EmberSeam_" .. tostring(ei),
			es.Size * s,
			cf * CFrame.new(es.Pos * s) * CFrame.Angles(math.rad(es.Rot.X), math.rad(es.Rot.Y), math.rad(es.Rot.Z)),
			emberCol,
			Enum.Material.Neon,
			false,
			false
		)
		if ei == 1 then
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 114, 36)
			pl.Range = 8
			pl.Brightness = 1.2
			pl.Shadows = false
			pl.Parent = seam
		end
	end

	return m
end

-- ============================================================================
-- 5. VILLAGE STORYTELLING PROPS
-- ============================================================================
function VillageArchKit.BuildWoodenFenceSegment(parent: Instance, pA: Vector3, pB: Vector3, damaged: boolean): Model
	local m = Instance.new("Model")
	m.Name = "WoodenFence"
	m.Parent = parent

	local wood = Color3.fromRGB(92, 64, 38)
	local darkWood = Color3.fromRGB(72, 48, 28)
	local delta = pB - pA
	local len = delta.Magnitude
	local posts = math.max(2, math.floor(len / 5.5) + 1)

	for i = 0, posts - 1 do
		local pos = pA:Lerp(pB, i / (posts - 1))
		local tilt = if damaged and i % 2 == 1 then math.rad(10) else 0
		mkPart(m, "FencePost", Vector3.new(0.46, 3.0, 0.46), CFrame.new(pos + Vector3.new(0, 1.45, 0)) * CFrame.Angles(tilt, 0, -tilt), darkWood, Enum.Material.Wood, true, false)
	end
	addBeamBetween(m, "RailTop", pA + Vector3.new(0, 2.35, 0), pB + Vector3.new(0, if damaged then 1.95 else 2.35, 0), 0.22, 0.30, wood, Enum.Material.WoodPlanks)
	addBeamBetween(m, "RailBot", pA + Vector3.new(0, 1.15, 0), pB + Vector3.new(0, 1.15, 0), 0.22, 0.30, wood, Enum.Material.WoodPlanks)

	return m
end

function VillageArchKit.BuildBarrelCrateCluster(parent: Instance, cf: CFrame, includeCart: boolean): Model
	local m = Instance.new("Model")
	m.Name = "BarrelCrateCluster"
	m.Parent = parent

	local barrelCol = Color3.fromRGB(112, 74, 42)
	local crateCol = Color3.fromRGB(128, 88, 50)
	local trimCol = Color3.fromRGB(78, 52, 30)
	local iron = Color3.fromRGB(46, 48, 54)

	-- 2 Hooped cylinder barrels
	for bi, off in ipairs({ Vector3.new(-1.3, 1.25, 0.6), Vector3.new(-0.2, 1.25, -0.9) }) do
		mkPart(m, "Barrel_" .. tostring(bi), Vector3.new(2.5, 1.85, 1.85), cf * CFrame.new(off) * CFrame.Angles(0, 0, math.rad(90)), barrelCol, Enum.Material.WoodPlanks, true, false, Enum.PartType.Cylinder)
		mkPart(m, "HoopTop_" .. tostring(bi), Vector3.new(0.18, 1.92, 1.92), cf * CFrame.new(off + Vector3.new(0, 0.65, 0)) * CFrame.Angles(0, 0, math.rad(90)), iron, Enum.Material.Metal, false, false, Enum.PartType.Cylinder)
		mkPart(m, "HoopBot_" .. tostring(bi), Vector3.new(0.18, 1.92, 1.92), cf * CFrame.new(off - Vector3.new(0, 0.65, 0)) * CFrame.Angles(0, 0, math.rad(90)), iron, Enum.Material.Metal, false, false, Enum.PartType.Cylinder)
	end

	-- Framed wooden crate with diagonal slat
	local cCF = cf * CFrame.new(1.5, 1.15, 0.3) * CFrame.Angles(0, math.rad(16), 0)
	mkPart(m, "CrateBody", Vector3.new(2.3, 2.3, 2.3), cCF, crateCol, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "CrateTrim", Vector3.new(2.42, 0.24, 2.42), cCF * CFrame.new(0, 1.05, 0), trimCol, Enum.Material.Wood)
	mkPart(m, "CrateSlat", Vector3.new(0.24, 2.75, 2.38), cCF * CFrame.Angles(0, 0, math.rad(45)), trimCol, Enum.Material.Wood)

	-- Optional broken wooden supply cart with spoked wheels
	if includeCart then
		local cartCF = cf * CFrame.new(0.5, 1.35, -3.4) * CFrame.Angles(math.rad(10), math.rad(-22), math.rad(6))
		mkPart(m, "CartBed", Vector3.new(5.2, 0.42, 3.2), cartCF, crateCol, Enum.Material.WoodPlanks, true, true)
		mkPart(m, "CartSideL", Vector3.new(5.2, 1.25, 0.26), cartCF * CFrame.new(0, 0.72, -1.52), trimCol, Enum.Material.WoodPlanks)
		mkPart(m, "CartSideR", Vector3.new(5.2, 1.25, 0.26), cartCF * CFrame.new(0, 0.72, 1.52), trimCol, Enum.Material.WoodPlanks)
		mkPart(m, "CartHandleA", Vector3.new(2.6, 0.24, 0.24), cartCF * CFrame.new(-3.6, -0.1, -0.9), trimCol, Enum.Material.Wood)
		mkPart(m, "CartHandleB", Vector3.new(2.6, 0.24, 0.24), cartCF * CFrame.new(-3.6, -0.1, 0.9), trimCol, Enum.Material.Wood)
		for _, wz in ipairs({ -1.8, 1.8 }) do
			mkPart(m, "CartWheel", Vector3.new(0.32, 2.4, 2.4), cartCF * CFrame.new(0.4, -0.4, wz) * CFrame.Angles(0, math.rad(90), 0), trimCol, Enum.Material.Wood, false, false, Enum.PartType.Cylinder)
			mkPart(m, "WheelHub", Vector3.new(0.44, 0.55, 0.55), cartCF * CFrame.new(0.4, -0.4, wz) * CFrame.Angles(0, math.rad(90), 0), iron, Enum.Material.Metal, false, false, Enum.PartType.Cylinder)
		end
	end

	return m
end

function VillageArchKit.BuildStoneWell(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "VillageStoneWell"
	m.Parent = parent

	local cf = CFrame.new(pos)
	local cobble = Color3.fromRGB(114, 108, 100)
	local slate = Color3.fromRGB(86, 84, 82)
	local timber = Color3.fromRGB(78, 52, 32)
	local roofCol = Color3.fromRGB(122, 58, 38)

	-- Circular stone base + curb + recessed water surface
	mkPart(m, "WellBase", Vector3.new(0.6, 6.8, 6.8), cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), slate, Enum.Material.Slate, true, true, Enum.PartType.Cylinder)
	mkPart(m, "WellCurb", Vector3.new(2.4, 5.2, 5.2), cf * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), cobble, Enum.Material.Cobblestone, true, true, Enum.PartType.Cylinder)
	mkPart(m, "WellRim", Vector3.new(0.45, 5.7, 5.7), cf * CFrame.new(0, 2.8, 0) * CFrame.Angles(0, 0, math.rad(90)), slate, Enum.Material.Slate, true, false, Enum.PartType.Cylinder)
	mkPart(m, "WellWater", Vector3.new(0.25, 4.1, 4.1), cf * CFrame.new(0, 2.68, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(34, 118, 178), Enum.Material.Glass, false, false, Enum.PartType.Cylinder, 0.18)

	-- Twin timber posts + windlass roller + rope + wooden bucket
	for _, sx in ipairs({ -2.4, 2.4 }) do
		mkPart(m, "WellPost", Vector3.new(0.52, 5.6, 0.52), cf * CFrame.new(sx, 5.2, 0), timber, Enum.Material.Wood, true, true)
	end
	mkPart(m, "Windlass", Vector3.new(5.2, 0.42, 0.42), cf * CFrame.new(0, 5.4, 0), Color3.fromRGB(108, 74, 42), Enum.Material.Wood, false, false, Enum.PartType.Cylinder)
	mkPart(m, "Rope", Vector3.new(0.10, 1.9, 0.10), cf * CFrame.new(0, 4.4, 0), Color3.fromRGB(178, 152, 108), Enum.Material.Fabric)
	mkPart(m, "Bucket", Vector3.new(1.1, 0.95, 0.95), cf * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(118, 82, 48), Enum.Material.WoodPlanks, false, false, Enum.PartType.Cylinder)

	-- Mini pitched shingled roof
	mkPart(m, "WellRoofF", Vector3.new(6.8, 0.34, 3.6), cf * CFrame.new(0, 8.45, 1.35) * CFrame.Angles(math.rad(30), 0, 0), roofCol, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "WellRoofB", Vector3.new(6.8, 0.34, 3.6), cf * CFrame.new(0, 8.45, -1.35) * CFrame.Angles(math.rad(-30), 0, 0), roofCol, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "WellRidge", Vector3.new(7.1, 0.46, 0.48), cf * CFrame.new(0, 9.45, 0), timber, Enum.Material.Wood)

	return m
end

function VillageArchKit.BuildStreetLantern(parent: Instance, pos: Vector3, yawDeg: number, lit: boolean): Model
	local m = Instance.new("Model")
	m.Name = "StreetLantern"
	m.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	mkPart(m, "LanternPedestal", Vector3.new(1.3, 1.35, 1.3), cf * CFrame.new(0, 0.68, 0), Color3.fromRGB(96, 92, 88), Enum.Material.Cobblestone, true, false)
	mkPart(m, "LanternPost", Vector3.new(0.46, 8.6, 0.46), cf * CFrame.new(0, 5.4, 0), Color3.fromRGB(64, 44, 28), Enum.Material.Wood, true, true)
	mkPart(m, "LanternFinial", Vector3.new(0.68, 0.42, 0.68), cf * CFrame.new(0, 9.85, 0), Color3.fromRGB(44, 46, 52), Enum.Material.Metal)
	addHangingLantern(m, cf * CFrame.new(0, 9.15, 0.15), lit)

	return m
end

function VillageArchKit.BuildStoneBrazier(parent: Instance, cf: CFrame, idx: number): Model
	local m = Instance.new("Model")
	m.Name = "StoneBrazier_" .. tostring(idx)
	m.Parent = parent

	local cobble = Color3.fromRGB(92, 86, 80)
	local slate = Color3.fromRGB(68, 66, 68)
	local iron = Color3.fromRGB(38, 40, 46)

	-- 3-Tier sculpted stone pedestal
	mkPart(m, "TierBase", Vector3.new(2.7, 0.65, 2.7), cf * CFrame.new(0, 0.32, 0), slate, Enum.Material.Slate, true, true)
	mkPart(m, "TierShaft", Vector3.new(1.85, 1.85, 1.85), cf * CFrame.new(0, 1.55, 0), cobble, Enum.Material.Cobblestone, true, true)
	mkPart(m, "TierCollar", Vector3.new(2.35, 0.45, 2.35), cf * CFrame.new(0, 2.68, 0), slate, Enum.Material.Slate, true, false)
	-- Iron fire bowl + corner ribs
	mkPart(m, "FireBowl", Vector3.new(0.75, 2.15, 2.15), cf * CFrame.new(0, 3.22, 0) * CFrame.Angles(0, 0, math.rad(90)), iron, Enum.Material.Metal, true, false, Enum.PartType.Cylinder)
	for _, ang in ipairs({ 0, 90 }) do
		mkPart(m, "BowlRim", Vector3.new(2.35, 0.24, 0.24), cf * CFrame.new(0, 3.55, 0) * CFrame.Angles(0, math.rad(ang), 0), iron, Enum.Material.Metal)
	end
	-- Recessed fiery ember bed + charred coal chunks inside dark iron bowl
	local ember = mkPart(m, "BrazierFire_" .. tostring(idx), Vector3.new(0.28, 1.58, 1.58), cf * CFrame.new(0, 3.46, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 104, 22), Enum.Material.Neon, false, false, Enum.PartType.Cylinder)
	mkPart(m, "CoalChunk1", Vector3.new(0.46, 0.34, 0.42), cf * CFrame.new(-0.32, 3.58, 0.24) * CFrame.Angles(math.rad(14), math.rad(28), 0), Color3.fromRGB(36, 30, 28), Enum.Material.Rock)
	mkPart(m, "CoalChunk2", Vector3.new(0.44, 0.36, 0.38), cf * CFrame.new(0.30, 3.56, -0.22) * CFrame.Angles(math.rad(-18), math.rad(55), 0), Color3.fromRGB(42, 32, 28), Enum.Material.Rock)
	mkPart(m, "CoalChunk3", Vector3.new(0.38, 0.30, 0.44), cf * CFrame.new(0.06, 3.60, 0.32) * CFrame.Angles(math.rad(10), math.rad(-25), 0), Color3.fromRGB(34, 28, 26), Enum.Material.Rock)
	addFireVFX(ember, 1.05, 22, 1.85)

	return m
end

function VillageArchKit.BuildRockAndBushCluster(parent: Instance, pos: Vector3, scale: number, seed: number): Model
	local m = Instance.new("Model")
	m.Name = "RockBushCluster_" .. tostring(seed)
	m.Parent = parent

	local s = scale
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad((seed * 47) % 360), 0)
	local rockA = Color3.fromRGB(102, 98, 92)
	local rockB = Color3.fromRGB(84, 82, 78)
	local bushA = Color3.fromRGB(56, 94, 44)
	local bushB = Color3.fromRGB(74, 110, 48)

	mkPart(m, "BoulderMain", Vector3.new(2.8 * s, 1.8 * s, 2.4 * s), cf * CFrame.new(0, 0.7 * s, 0) * CFrame.Angles(math.rad(8), math.rad(15), math.rad(-6)), rockA, Enum.Material.Rock, true, false)
	mkPart(m, "BoulderSide", Vector3.new(1.8 * s, 1.3 * s, 1.7 * s), cf * CFrame.new(1.5 * s, 0.5 * s, 0.6 * s) * CFrame.Angles(math.rad(-10), math.rad(42), math.rad(8)), rockB, Enum.Material.Slate, false, false)
	mkPart(m, "BushA", Vector3.new(2.4 * s, 1.8 * s, 2.2 * s), cf * CFrame.new(-1.3 * s, 0.8 * s, 0.7 * s), bushA, Enum.Material.Grass, false, false, Enum.PartType.Ball)
	mkPart(m, "BushB", Vector3.new(1.9 * s, 1.5 * s, 1.9 * s), cf * CFrame.new(-0.3 * s, 0.7 * s, -1.2 * s), bushB, Enum.Material.Grass, false, false, Enum.PartType.Ball)

	return m
end

-- ============================================================================
-- 6. LIVING VILLAGE & FLOOR 2 DEFENSE BUILDERS (COHESIVE WITH FLOOR 1 KIT)
-- ============================================================================
function VillageArchKit.BuildMarketStall(parent: Instance, cf: CFrame, canopyColor: Color3, accentColor: Color3): Model
	local m = Instance.new("Model")
	m.Name = "MarketStall"
	m.Parent = parent

	local timber = Color3.fromRGB(78, 52, 32)
	local plank = Color3.fromRGB(122, 86, 52)
	local crateCol = Color3.fromRGB(134, 96, 58)
	local w = 8.4
	local d = 3.6

	-- 4 Corner posts (back taller for pitched awning slope)
	for _, sx in ipairs({ -w * 0.46, w * 0.46 }) do
		mkPart(m, "PostFront", Vector3.new(0.42, 6.2, 0.42), cf * CFrame.new(sx, 3.1, d * 0.44), timber, Enum.Material.Wood, true, true)
		mkPart(m, "PostBack", Vector3.new(0.42, 7.3, 0.42), cf * CFrame.new(sx, 3.65, -d * 0.44), timber, Enum.Material.Wood, true, true)
	end
	mkPart(m, "HeaderFront", Vector3.new(w + 0.4, 0.36, 0.38), cf * CFrame.new(0, 6.1, d * 0.44), timber, Enum.Material.Wood)
	mkPart(m, "HeaderBack", Vector3.new(w + 0.4, 0.36, 0.38), cf * CFrame.new(0, 7.2, -d * 0.44), timber, Enum.Material.Wood)

	-- Counter table + plank front skirt
	mkPart(m, "CounterBase", Vector3.new(w - 0.5, 2.35, d * 0.72), cf * CFrame.new(0, 1.18, 0.15), plank, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "CounterTop", Vector3.new(w + 0.3, 0.32, d * 0.86), cf * CFrame.new(0, 2.52, 0.22), Color3.fromRGB(142, 102, 62), Enum.Material.WoodPlanks, true, false)

	-- Striped fabric pitched awning (5 alternating fabric stripes + front scalloped trim)
	local stripes = 5
	local stripeW = (w + 1.1) / stripes
	for si = 0, stripes - 1 do
		local sx = -(w + 1.1) * 0.5 + stripeW * (si + 0.5)
		local col = if si % 2 == 0 then canopyColor else accentColor
		mkPart(m, "AwningStripe_" .. tostring(si + 1), Vector3.new(stripeW + 0.02, 0.22, d + 1.55), cf * CFrame.new(sx, 6.72, 0.08) * CFrame.Angles(math.rad(16), 0, 0), col, Enum.Material.Fabric, false, true)
		mkPart(m, "AwningValance_" .. tostring(si + 1), Vector3.new(stripeW - 0.14, 0.72, 0.16), cf * CFrame.new(sx, 5.72, d * 0.5 + 0.62), col, Enum.Material.Fabric)
	end

	-- Goods on counter: fruit crates, bread loaves & woven baskets
	local goodColors = {
		Color3.fromRGB(224, 62, 48), -- apples
		Color3.fromRGB(242, 192, 66), -- bread/citrus
		Color3.fromRGB(84, 168, 62), -- greens
	}
	for gi, gx in ipairs({ -2.5, 0.1, 2.5 }) do
		mkPart(m, "GoodsCrate_" .. tostring(gi), Vector3.new(1.8, 0.82, 1.55), cf * CFrame.new(gx, 3.06, 0.2), crateCol, Enum.Material.WoodPlanks)
		for bi = -1, 1 do
			mkPart(m, "Produce_" .. tostring(gi) .. "_" .. tostring(bi), Vector3.new(0.54, 0.48, 0.54), cf * CFrame.new(gx + bi * 0.48, 3.56, 0.2 + (bi % 2) * 0.16), goodColors[gi], Enum.Material.SmoothPlastic, false, false, Enum.PartType.Ball)
		end
	end

	-- Hanging warm lantern on right front post
	addHangingLantern(m, cf * CFrame.new(w * 0.46, 5.55, d * 0.44 + 0.12), true)

	return m
end

function VillageArchKit.BuildVillagerNPC(parent: Instance, cf: CFrame, name: string, tunicColor: Color3, hairColor: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Villager_" .. name
	m.Parent = parent

	local skin = Color3.fromRGB(232, 188, 154)
	local pantsCol = Color3.fromRGB(64, 54, 46)
	local bootCol = Color3.fromRGB(48, 34, 24)
	local beltCol = Color3.fromRGB(88, 56, 30)

	local root = mkPart(m, "HumanoidRootPart", Vector3.new(1.6, 1.8, 1.0), cf * CFrame.new(0, 2.8, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true, false, nil, 1)
	m.PrimaryPart = root

	-- Legs & boots
	mkPart(m, "LegL", Vector3.new(0.68, 1.65, 0.72), cf * CFrame.new(-0.38, 1.05, 0), pantsCol, Enum.Material.Fabric)
	mkPart(m, "LegR", Vector3.new(0.68, 1.65, 0.72), cf * CFrame.new(0.38, 1.05, 0), pantsCol, Enum.Material.Fabric)
	mkPart(m, "BootL", Vector3.new(0.74, 0.48, 0.86), cf * CFrame.new(-0.38, 0.26, 0.05), bootCol, Enum.Material.SmoothPlastic)
	mkPart(m, "BootR", Vector3.new(0.74, 0.48, 0.86), cf * CFrame.new(0.38, 0.26, 0.05), bootCol, Enum.Material.SmoothPlastic)

	-- Torso tunic + belt + apron
	mkPart(m, "Torso", Vector3.new(1.65, 1.85, 0.92), cf * CFrame.new(0, 2.75, 0), tunicColor, Enum.Material.Fabric, false, true)
	mkPart(m, "Belt", Vector3.new(1.72, 0.28, 0.98), cf * CFrame.new(0, 2.02, 0), beltCol, Enum.Material.SmoothPlastic)
	mkPart(m, "Apron", Vector3.new(1.22, 1.25, 0.14), cf * CFrame.new(0, 2.15, 0.48), Color3.fromRGB(232, 224, 206), Enum.Material.Fabric)

	-- Arms (one arm raised cheerfully / guarding)
	mkPart(m, "ArmL", Vector3.new(0.58, 1.55, 0.58), cf * CFrame.new(-1.12, 2.72, 0.06) * CFrame.Angles(math.rad(-14), 0, math.rad(8)), tunicColor:Lerp(skin, 0.35), Enum.Material.Fabric)
	mkPart(m, "ArmR", Vector3.new(0.58, 1.55, 0.58), cf * CFrame.new(1.16, 3.15, 0.18) * CFrame.Angles(math.rad(-58), 0, math.rad(-16)), tunicColor:Lerp(skin, 0.35), Enum.Material.Fabric)

	-- Head, eyes & straw hat / hair
	mkPart(m, "Head", Vector3.new(1.06, 1.06, 1.06), cf * CFrame.new(0, 4.22, 0), skin, Enum.Material.SmoothPlastic, false, true)
	mkPart(m, "EyeL", Vector3.new(0.14, 0.14, 0.08), cf * CFrame.new(-0.22, 4.28, 0.53), Color3.fromRGB(24, 22, 28))
	mkPart(m, "EyeR", Vector3.new(0.14, 0.14, 0.08), cf * CFrame.new(0.22, 4.28, 0.53), Color3.fromRGB(24, 22, 28))
	mkPart(m, "Hair", Vector3.new(1.14, 0.42, 1.14), cf * CFrame.new(0, 4.62, -0.04), hairColor, Enum.Material.SmoothPlastic)
	if (string.byte(name, 1) or 0) % 2 == 0 then
		-- Woven village straw hat
		mkPart(m, "HatBrim", Vector3.new(0.16, 2.15, 2.15), cf * CFrame.new(0, 4.78, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(218, 184, 108), Enum.Material.Fabric, false, false, Enum.PartType.Cylinder)
		mkPart(m, "HatCrown", Vector3.new(0.55, 1.25, 1.25), cf * CFrame.new(0, 5.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(204, 168, 92), Enum.Material.Fabric, false, false, Enum.PartType.Cylinder)
	end

	return m
end

function VillageArchKit.BuildVillagePalisadeWall(parent: Instance, pA: Vector3, pB: Vector3, withBanners: boolean): Model
	local m = Instance.new("Model")
	m.Name = "VillagePalisadeWall"
	m.Parent = parent

	local delta = pB - pA
	local len = delta.Magnitude
	if len < 1 then return m end
	local mid = (pA + pB) * 0.5
	local dir = delta.Unit
	local right = dir:Cross(Vector3.new(0, 1, 0)).Unit
	local wallCF = CFrame.lookAt(mid, pB)

	local logA = Color3.fromRGB(98, 68, 42)
	local logB = Color3.fromRGB(84, 58, 36)
	local railCol = Color3.fromRGB(68, 46, 28)
	local logSpacing = 1.55
	local count = math.max(2, math.floor(len / logSpacing) + 1)

	-- Sharpened vertical palisade logs along the wall
	for i = 0, count - 1 do
		local t = i / (count - 1)
		local pos = pA:Lerp(pB, t)
		local h = 6.8 + ((i * 7) % 3) * 0.45
		local col = if i % 2 == 0 then logA else logB
		mkPart(m, "PalisadeLog_" .. tostring(i + 1), Vector3.new(h, 1.25, 1.25), CFrame.new(pos + Vector3.new(0, h * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Wood, i % 2 == 0, i % 3 == 0, Enum.PartType.Cylinder)
		mkWedge(m, "LogTip_" .. tostring(i + 1), Vector3.new(0.88, 1.15, 0.88), CFrame.new(pos + Vector3.new(0, h + 0.52, 0)) * CFrame.Angles(0, math.rad((i * 45) % 180), 0), Color3.fromRGB(142, 108, 72), Enum.Material.Wood)
	end

	-- Continuous horizontal timber tie beams & rear bracing struts
	addBeamBetween(m, "PalisadeRailLow", pA + Vector3.new(0, 2.0, 0) + right * 0.55, pB + Vector3.new(0, 2.0, 0) + right * 0.55, 0.36, 0.48, railCol, Enum.Material.Wood)
	addBeamBetween(m, "PalisadeRailHigh", pA + Vector3.new(0, 5.2, 0) + right * 0.55, pB + Vector3.new(0, 5.2, 0) + right * 0.55, 0.36, 0.48, railCol, Enum.Material.Wood)

	local braceCount = math.max(2, math.floor(len / 9))
	for bi = 1, braceCount do
		local t = bi / (braceCount + 1)
		local bPos = pA:Lerp(pB, t)
		addBeamBetween(m, "RearBrace_" .. tostring(bi), bPos + Vector3.new(0, 5.0, 0) - right * 0.4, bPos + Vector3.new(0, 0.2, 0) - right * 3.0, 0.42, 0.42, railCol, Enum.Material.Wood)
	end

	-- Royal Blue & Gold village defense banners
	if withBanners then
		local bannerCount = math.max(1, math.floor(len / 11))
		for bi = 1, bannerCount do
			local t = bi / (bannerCount + 1)
			local bPos = pA:Lerp(pB, t) + right * 0.82
			local bCF = CFrame.fromMatrix(bPos, right, Vector3.new(0, 1, 0), -dir)
			mkPart(m, "DefBannerPole", Vector3.new(0.24, 0.24, 2.8), bCF * CFrame.new(0, 5.8, 0), railCol, Enum.Material.Wood)
			mkPart(m, "DefBannerCloth", Vector3.new(0.14, 3.8, 2.1), bCF * CFrame.new(0.08, 3.85, 0), Color3.fromRGB(32, 92, 178), Enum.Material.Fabric)
			mkPart(m, "DefBannerGold", Vector3.new(0.18, 1.0, 1.0), bCF * CFrame.new(0.10, 4.1, 0) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(246, 202, 74), Enum.Material.Metal)
		end
	end
	local _ = wallCF

	return m
end

function VillageArchKit.BuildFestivalBunting(parent: Instance, pA: Vector3, pB: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "FestivalBunting"
	m.Parent = parent

	local len = (pB - pA).Magnitude
	if len < 2 then return m end
	local sag = math.min(2.6, len * 0.085)
	local segs = math.clamp(math.floor(len / 3.4), 5, 14)
	local flagCols = {
		Color3.fromRGB(248, 200, 68),
		Color3.fromRGB(56, 198, 242),
		Color3.fromRGB(224, 62, 68),
		Color3.fromRGB(248, 242, 224),
	}

	local prevPt = pA
	for i = 1, segs do
		local t = i / segs
		local drop = 4 * t * (1 - t) * sag
		local curPt = pA:Lerp(pB, t) - Vector3.new(0, drop, 0)
		addBeamBetween(m, "BuntingRope_" .. tostring(i), prevPt, curPt, 0.08, 0.08, Color3.fromRGB(82, 64, 44), Enum.Material.Fabric)
		if i < segs then
			local fMid = (prevPt + curPt) * 0.5
			local fCF = CFrame.lookAt(fMid, curPt)
			local col = flagCols[((i - 1) % #flagCols) + 1]
			mkWedge(m, "Pennant_" .. tostring(i), Vector3.new(0.10, 1.15, 1.10), fCF * CFrame.new(0, -0.62, 0) * CFrame.Angles(math.rad(180), 0, 0), col, Enum.Material.Fabric)
		end
		prevPt = curPt
	end

	return m
end

function VillageArchKit.BuildGridBarricade(parent: Instance, worldPos: Vector3, barricadeId: string, maxHP: number): (Model, Frame, TextLabel)
	local m = Instance.new("Model")
	m.Name = barricadeId
	m:SetAttribute("BarricadeId", barricadeId)
	m:SetAttribute("IsBarricade", true)
	m.Parent = parent

	-- Heroic Single Frontline Tank Bastion (~3.2 depth X x 3.8 height Y x 5.2 width Z, facing East +X!)
	local cf = CFrame.new(worldPos)
	local cobble = Color3.fromRGB(108, 102, 94)
	local slate = Color3.fromRGB(76, 74, 76)
	local bagCol = Color3.fromRGB(174, 154, 118)
	local bagColB = Color3.fromRGB(158, 138, 104)
	local oakLight = Color3.fromRGB(118, 78, 44)
	local oakDark = Color3.fromRGB(84, 54, 30)
	local darkTimber = Color3.fromRGB(62, 40, 24)
	local iron = Color3.fromRGB(44, 48, 56)
	local rivetSteel = Color3.fromRGB(132, 140, 152)
	local royalBlue = Color3.fromRGB(32, 92, 184)
	local crestGold = Color3.fromRGB(246, 202, 74)

	-- Primary anchor for raycast, collision & pivot (~3.2 x 3.8 x 5.2)
	local core = mkPart(m, "BarricadeCore", Vector3.new(3.2, 3.8, 5.2), cf * CFrame.new(0, 1.9, 0), oakLight, Enum.Material.WoodPlanks, true, false, nil, 1)
	core.CanQuery = true
	m.PrimaryPart = core

	-- Subtle smoke attachment (disabled initially for 3-stage wear controller!)
	local smokeHost = mkPart(m, "BarricadeSmokeAnchor", Vector3.new(2.2, 0.4, 3.6), cf * CFrame.new(0.15, 2.5, 0), darkTimber, Enum.Material.SmoothPlastic, false, false, nil, 1)
	smokeHost.CanQuery = false
	local smokeEmitter = Instance.new("ParticleEmitter")
	smokeEmitter.Name = "BarricadeSmokeEmitter"
	smokeEmitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(76, 68, 62)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(44, 40, 38)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 22, 22)),
	})
	smokeEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.6, 1.8),
		NumberSequenceKeypoint.new(1, 3.0),
	})
	smokeEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.36),
		NumberSequenceKeypoint.new(0.7, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	smokeEmitter.Lifetime = NumberRange.new(1.4, 2.5)
	smokeEmitter.Rate = 14
	smokeEmitter.Speed = NumberRange.new(1.8, 3.6)
	smokeEmitter.SpreadAngle = Vector2.new(24, 24)
	smokeEmitter.Enabled = false
	smokeEmitter.Parent = smokeHost

	-- Chunky cobblestone plinth & stacked sandbag footing (CanCollide = true)
	mkPart(m, "StoneFootingBase", Vector3.new(3.2, 0.72, 5.3), cf * CFrame.new(0, 0.36, 0), cobble, Enum.Material.Cobblestone, true, true)
	mkPart(m, "StoneFootingLip", Vector3.new(2.75, 0.36, 5.0), cf * CFrame.new(0.05, 0.84, 0), slate, Enum.Material.Slate, true, false)
	for si, sz in ipairs({ -1.75, -0.58, 0.58, 1.75 }) do
		mkPart(m, "SandbagLow_" .. tostring(si), Vector3.new(1.18, 0.64, 1.12), cf * CFrame.new(-0.88, 1.02, sz) * CFrame.Angles(0, math.rad((si % 2 == 0) and 6 or -6), 0), if si % 2 == 0 then bagCol else bagColB, Enum.Material.Fabric, true, false)
	end
	for si, sz in ipairs({ -1.18, 0, 1.18 }) do
		mkPart(m, "SandbagHigh_" .. tostring(si), Vector3.new(1.06, 0.58, 1.24), cf * CFrame.new(-0.82, 1.58, sz), if si == 2 then bagCol else bagColB, Enum.Material.Fabric, true, false)
	end

	-- Double-layer heavy oak timber fortress logs (BarricadeTimber = true for 3-stage wear shading!)
	local frontYs = { 1.32, 2.10, 2.88, 3.56 }
	for li, ly in ipairs(frontYs) do
		local frontLog = mkPart(m, "TimberFront_" .. tostring(li), Vector3.new(0.68, 0.74, 5.05), cf * CFrame.new(0.46, ly, 0), if li % 2 == 0 then oakDark else oakLight, Enum.Material.WoodPlanks, true, true)
		frontLog:SetAttribute("BarricadeTimber", true)
		if li <= 3 then
			local backLog = mkPart(m, "TimberBack_" .. tostring(li), Vector3.new(0.62, 0.72, 4.85), cf * CFrame.new(-0.22, ly + 0.12, 0), if li % 2 == 0 then oakLight else oakDark, Enum.Material.WoodPlanks, true, false)
			backLog:SetAttribute("BarricadeTimber", true)
		end
	end

	-- Heavy vertical bastion posts + top iron-capped crenelations
	for pi, sz in ipairs({ -2.28, -0.95, 0.95, 2.28 }) do
		local post = mkPart(m, "BastionPost_" .. tostring(pi), Vector3.new(0.68, 3.85, 0.62), cf * CFrame.new(0.10, 1.92, sz), darkTimber, Enum.Material.Wood, true, true)
		post:SetAttribute("BarricadeTimber", true)
		mkPart(m, "PostIronCap_" .. tostring(pi), Vector3.new(0.76, 0.24, 0.70), cf * CFrame.new(0.10, 3.90, sz), iron, Enum.Material.Metal, true, false)
	end

	-- Riveted dark-iron horizontal binding straps across East & West faces
	for si, sy in ipairs({ 1.66, 2.94 }) do
		mkPart(m, "IronStrapFront_" .. tostring(si), Vector3.new(0.18, 0.34, 5.18), cf * CFrame.new(0.84, sy, 0), iron, Enum.Material.Metal, false, false)
		mkPart(m, "IronStrapBack_" .. tostring(si), Vector3.new(0.16, 0.30, 4.96), cf * CFrame.new(-0.56, sy, 0), iron, Enum.Material.Metal, false, false)
		for ri, rz in ipairs({ -2.05, -1.05, 1.05, 2.05 }) do
			mkPart(m, string.format("IronRivet_%d_%d", si, ri), Vector3.new(0.10, 0.16, 0.16), cf * CFrame.new(0.94, sy, rz), rivetSteel, Enum.Material.Metal, false, false)
		end
	end

	-- 5 Angled iron-tipped defense stakes projecting East (+X toward incoming enemies!)
	for si, sz in ipairs({ -2.0, -1.0, 0.0, 1.0, 2.0 }) do
		local stakeY = if si == 3 then 1.38 else (1.76 + (si % 2) * 0.24)
		local stakeCF = cf * CFrame.new(1.36, stakeY, sz) * CFrame.Angles(0, 0, math.rad(-54))
		local stake = mkPart(m, "DefenseStake_" .. tostring(si), Vector3.new(0.32, 2.65, 0.32), stakeCF, darkTimber, Enum.Material.Wood, true, false)
		stake:SetAttribute("BarricadeTimber", true)
		mkPart(m, "StakeTip_" .. tostring(si), Vector3.new(0.28, 0.68, 0.28), stakeCF * CFrame.new(0, 1.48, 0), Color3.fromRGB(178, 186, 196), Enum.Material.Metal, false, false)
	end

	-- Centered Royal Blue-Gold Village Shield Crest on East bastion front (BarricadeCrest = true)
	local crestPlate = mkPart(m, "VillageCrestShield", Vector3.new(0.24, 1.68, 1.44), cf * CFrame.new(0.92, 2.52, 0), royalBlue, Enum.Material.Metal, false, false)
	crestPlate:SetAttribute("BarricadeCrest", true)
	local crestBorder = mkPart(m, "VillageCrestFrame", Vector3.new(0.18, 1.88, 1.64), cf * CFrame.new(0.88, 2.52, 0), crestGold, Enum.Material.Metal, false, false)
	crestBorder:SetAttribute("BarricadeCrest", true)
	local crestTip = mkWedge(m, "VillageCrestPoint", Vector3.new(0.22, 0.56, 1.42), cf * CFrame.new(0.92, 1.42, 0) * CFrame.Angles(math.rad(180), math.rad(90), 0), royalBlue, Enum.Material.Metal, false, false)
	crestTip:SetAttribute("BarricadeCrest", true)
	local crestEmblem = mkPart(m, "VillageCrestDiamond", Vector3.new(0.12, 0.68, 0.68), cf * CFrame.new(1.06, 2.56, 0) * CFrame.Angles(math.rad(45), 0, 0), crestGold, Enum.Material.Neon, false, false)
	crestEmblem:SetAttribute("BarricadeCrest", true)

	-- Crisp overhead BillboardGui HP bar ("🛡 RÀO TANK • maxHP/maxHP")
	local bb = Instance.new("BillboardGui")
	bb.Name = "BarricadeHUD"
	bb.Size = UDim2.fromScale(4.6, 1.05)
	bb.StudsOffset = Vector3.new(0, 4.9, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 95
	bb.Parent = core

	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	box.BackgroundTransparency = 0.16
	box.BorderSizePixel = 0
	box.Parent = bb
	local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 6); cr.Parent = box
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(246, 202, 74); st.Thickness = 1.4; st.Parent = box

	local hpLbl = Instance.new("TextLabel")
	hpLbl.Size = UDim2.new(1, -8, 0.48, 0)
	hpLbl.Position = UDim2.fromOffset(4, 1)
	hpLbl.BackgroundTransparency = 1
	hpLbl.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
	hpLbl.TextScaled = true
	hpLbl.TextColor3 = Color3.fromRGB(255, 228, 126)
	hpLbl.Text = "🛡 RÀO TANK • " .. tostring(maxHP) .. "/" .. tostring(maxHP)
	hpLbl.Parent = box

	local tr = Instance.new("Frame")
	tr.Position = UDim2.fromScale(0.05, 0.56)
	tr.Size = UDim2.fromScale(0.90, 0.32)
	tr.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
	tr.BorderSizePixel = 0
	tr.Parent = box
	local trC = Instance.new("UICorner"); trC.CornerRadius = UDim.new(0, 3); trC.Parent = tr

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(56, 212, 126)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = tr
	local hfC = Instance.new("UICorner"); hfC.CornerRadius = UDim.new(0, 3); hfC.Parent = hpFill

	return m, hpFill, hpLbl
end

function VillageArchKit.BuildBanditSiegeTent(parent: Instance, cf: CFrame, scale: number): Model
	local m = Instance.new("Model")
	m.Name = "BanditSiegeTent"
	m.Parent = parent

	local s = scale
	local w = 11.0 * s
	local d = 13.5 * s
	local h = 7.4 * s
	local crimson = Color3.fromRGB(142, 30, 34)
	local canvas = Color3.fromRGB(152, 134, 108)
	local timber = Color3.fromRGB(68, 46, 30)
	local darkInner = Color3.fromRGB(22, 18, 18)

	-- Sloped A-frame crimson & weathered canvas tent walls
	local halfW = w * 0.5
	local slopeLen = math.sqrt(halfW * halfW + h * h)
	local theta = math.atan2(h, halfW)
	for _, side in ipairs({ -1, 1 }) do
		local vDir = Vector3.new(side * math.cos(theta), -math.sin(theta), 0)
		local sPos = Vector3.new(0, h, 0) + vDir * (slopeLen * 0.5)
		mkPart(m, "TentSlope_" .. tostring(side), Vector3.new(slopeLen + 0.4, 0.34, d), cf * CFrame.new(sPos) * CFrame.Angles(0, 0, -side * theta), crimson, Enum.Material.Fabric, true, true)
		-- Weathered canvas side stripe
		mkPart(m, "TentStripe_" .. tostring(side), Vector3.new(slopeLen * 0.55, 0.38, d * 0.42), cf * CFrame.new(sPos) * CFrame.Angles(0, 0, -side * theta), canvas, Enum.Material.Fabric)
		-- Guy-rope & ground stake
		local eavePt = (cf * CFrame.new(side * halfW, 1.2 * s, 0)).Position
		local stakePt = (cf * CFrame.new(side * (halfW + 2.4 * s), 0.2, 0)).Position
		addBeamBetween(m, "GuyRope_" .. tostring(side), eavePt, stakePt, 0.08, 0.08, Color3.fromRGB(178, 152, 112), Enum.Material.Fabric)
		mkPart(m, "TentStake_" .. tostring(side), Vector3.new(0.24, 0.9, 0.24), cf * CFrame.new(side * (halfW + 2.4 * s), 0.45, 0), timber, Enum.Material.Wood)
	end

	-- Solid back gable + open dark shadowed front entrance
	mkWedge(m, "TentBackL", Vector3.new(0.32, h, halfW), cf * CFrame.new(-halfW * 0.5, h * 0.5, -d * 0.5 + 0.16) * CFrame.Angles(0, math.rad(90), 0), canvas, Enum.Material.Fabric)
	mkWedge(m, "TentBackR", Vector3.new(0.32, h, halfW), cf * CFrame.new(halfW * 0.5, h * 0.5, -d * 0.5 + 0.16) * CFrame.Angles(0, math.rad(-90), 0), canvas, Enum.Material.Fabric)
	mkPart(m, "TentShadowInner", Vector3.new(w * 0.52, h * 0.58, 0.3), cf * CFrame.new(0, h * 0.29, d * 0.42), darkInner, Enum.Material.SmoothPlastic)

	-- Crossed ridge timber poles + tall crimson bandit pennant
	mkPart(m, "RidgePole", Vector3.new(0.45 * s, 0.45 * s, d + 2.2 * s), cf * CFrame.new(0, h + 0.18, 0), timber, Enum.Material.Wood)
	for _, sz in ipairs({ -d * 0.5, d * 0.5 }) do
		mkPart(m, "CrossPoleL", Vector3.new(0.32 * s, h * 1.18, 0.32 * s), cf * CFrame.new(-0.3 * s, h * 0.58, sz) * CFrame.Angles(0, 0, math.rad(-14)), timber, Enum.Material.Wood)
		mkPart(m, "CrossPoleR", Vector3.new(0.32 * s, h * 1.18, 0.32 * s), cf * CFrame.new(0.3 * s, h * 0.58, sz) * CFrame.Angles(0, 0, math.rad(14)), timber, Enum.Material.Wood)
	end
	mkPart(m, "PennantPole", Vector3.new(0.28, 12.5 * s, 0.28), cf * CFrame.new(halfW + 1.1 * s, 6.2 * s, d * 0.35), timber, Enum.Material.Wood)
	mkPart(m, "PennantFlag", Vector3.new(0.14, 2.4 * s, 4.2 * s), cf * CFrame.new(halfW + 1.1 * s, 10.8 * s, d * 0.35 + 2.0 * s), Color3.fromRGB(168, 24, 28), Enum.Material.Fabric)
	mkPart(m, "PennantMark", Vector3.new(0.18, 1.1 * s, 1.1 * s), cf * CFrame.new(halfW + 1.1 * s, 10.8 * s, d * 0.35 + 1.7 * s) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(238, 198, 72), Enum.Material.Metal)

	-- Side wooden weapon rack
	local rCF = cf * CFrame.new(-halfW - 1.5 * s, 0, d * 0.15)
	mkPart(m, "RackRail", Vector3.new(0.26, 0.26, 4.4 * s), rCF * CFrame.new(0, 2.2, 0), timber, Enum.Material.Wood)
	for _, rz in ipairs({ -1.8 * s, 1.8 * s }) do
		mkPart(m, "RackLeg", Vector3.new(0.28, 2.5, 0.28), rCF * CFrame.new(0, 1.25, rz), timber, Enum.Material.Wood)
	end
	for wi = -1, 1 do
		mkPart(m, "SpearShaft", Vector3.new(0.16, 4.6, 0.16), rCF * CFrame.new(0.24, 2.3, wi * 1.1 * s) * CFrame.Angles(0, 0, math.rad(-10)), Color3.fromRGB(96, 66, 38), Enum.Material.Wood)
		mkPart(m, "SpearHead", Vector3.new(0.14, 0.72, 0.28), rCF * CFrame.new(0.65, 4.55, wi * 1.1 * s) * CFrame.Angles(0, 0, math.rad(-10)), Color3.fromRGB(178, 184, 192), Enum.Material.Metal)
	end

	return m
end

-- ============================================================================
-- 7. FLOOR 2 OPEN PLAINS BUILDERS (WINDMILL, WHEAT FIELDS, CATAPULT)
-- ============================================================================
function VillageArchKit.BuildPlainsWindmill(parent: Instance, pos: Vector3, yawDeg: number): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "PlainsWindmill"
	m.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local cobble = Color3.fromRGB(118, 114, 106)
	local slate = Color3.fromRGB(88, 86, 84)
	local plaster = Color3.fromRGB(228, 218, 196)
	local timber = Color3.fromRGB(78, 52, 32)
	local roofCol = Color3.fromRGB(146, 64, 40)
	local sailCanvas = Color3.fromRGB(246, 236, 208)

	-- Tiered cobblestone masonry base + front steps & arched wooden door
	mkPart(m, "MillBaseLower", Vector3.new(13.8, 2.2, 13.8), cf * CFrame.new(0, 1.1, 0), cobble, Enum.Material.Cobblestone, true, true)
	mkPart(m, "MillBaseUpper", Vector3.new(12.2, 3.6, 12.2), cf * CFrame.new(0, 4.0, 0), slate, Enum.Material.Cobblestone, true, true)
	mkPart(m, "MillDoor", Vector3.new(2.8, 4.4, 0.45), cf * CFrame.new(0, 2.5, 6.25), Color3.fromRGB(108, 70, 40), Enum.Material.WoodPlanks)
	mkPart(m, "MillDoorFrame", Vector3.new(3.3, 4.8, 0.32), cf * CFrame.new(0, 2.6, 6.18), timber, Enum.Material.Wood)
	mkPart(m, "MillStep", Vector3.new(4.2, 0.65, 2.2), cf * CFrame.new(0, 0.32, 7.6), cobble, Enum.Material.Cobblestone, true, false)
	addHangingLantern(m, cf * CFrame.new(2.1, 4.4, 6.35), true)
	-- Stacked burlap grain sacks & wooden flour barrel beside windmill door
	local sackColA = Color3.fromRGB(204, 182, 138)
	local sackColB = Color3.fromRGB(186, 162, 120)
	mkPart(m, "GrainSack_1", Vector3.new(1.55, 1.35, 1.25), cf * CFrame.new(-3.4, 0.68, 7.2) * CFrame.Angles(0, math.rad(16), 0), sackColA, Enum.Material.Fabric, true, false, Enum.PartType.Ball)
	mkPart(m, "GrainSack_2", Vector3.new(1.45, 1.25, 1.20), cf * CFrame.new(-2.4, 0.62, 7.6) * CFrame.Angles(0, math.rad(-14), 0), sackColB, Enum.Material.Fabric, true, false, Enum.PartType.Ball)
	mkPart(m, "GrainSack_3", Vector3.new(1.38, 1.15, 1.15), cf * CFrame.new(-2.9, 1.58, 7.35) * CFrame.Angles(math.rad(10), math.rad(8), 0), sackColA, Enum.Material.Fabric, true, false, Enum.PartType.Ball)
	mkPart(m, "FlourBarrel", Vector3.new(2.15, 1.65, 1.65), cf * CFrame.new(3.3, 1.08, 7.1) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(118, 82, 48), Enum.Material.WoodPlanks, true, false, Enum.PartType.Cylinder)

	-- Tapered 2-tier half-timbered white-plaster tower (Y = 5.8 .. 24.4)
	mkPart(m, "TowerMid", Vector3.new(10.6, 9.6, 10.6), cf * CFrame.new(0, 10.6, 0), plaster, Enum.Material.Concrete, true, true)
	mkPart(m, "TowerTop", Vector3.new(8.8, 9.2, 8.8), cf * CFrame.new(0, 19.8, 0), plaster, Enum.Material.Concrete, true, true)
	-- Structural dark oak corner posts & horizontal timber rings
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mkPart(m, "MidPost", Vector3.new(0.68, 9.8, 0.68), cf * CFrame.new(sx * 5.25, 10.6, sz * 5.25), timber, Enum.Material.Wood)
			mkPart(m, "TopPost", Vector3.new(0.62, 9.4, 0.62), cf * CFrame.new(sx * 4.35, 19.8, sz * 4.35), timber, Enum.Material.Wood)
		end
	end
	mkPart(m, "RingBeam1", Vector3.new(11.3, 0.65, 11.3), cf * CFrame.new(0, 15.4, 0), timber, Enum.Material.Wood)
	mkPart(m, "RingBeam2", Vector3.new(9.6, 0.62, 9.6), cf * CFrame.new(0, 24.2, 0), timber, Enum.Material.Wood)
	-- Small warm mullioned windows on front & sides
	buildMullionedWindow(m, cf * CFrame.new(0, 11.2, 5.32), 2.4, 2.6, timber, Color3.fromRGB(64, 96, 68), "Lit", false, true)
	buildMullionedWindow(m, cf * CFrame.new(5.32, 11.2, 0) * CFrame.Angles(0, math.rad(90), 0), 2.2, 2.4, timber, Color3.fromRGB(64, 96, 68), "Lit", false, false)

	-- Overhanging conical shingled cap roof (4 flush wedges meeting at Y = 30.6)
	local capY = 24.4
	local capH = 6.2
	local capRad = 5.6
	for bi = 0, 3 do
		local a = math.rad(bi * 90)
		local wcf = cf * CFrame.new(0, capY + capH * 0.5, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -capRad * 0.5)
		mkWedge(m, "CapRoof_" .. tostring(bi), Vector3.new(capRad * 1.98, capH, capRad), wcf, roofCol, Enum.Material.WoodPlanks, false, true)
	end
	mkPart(m, "CapFinial", Vector3.new(0.65, 2.2, 0.65), cf * CFrame.new(0, capY + capH + 0.8, 0), timber, Enum.Material.Wood)

	-- Rotating Sail Hub Axle (Anchored + tagged SpinWindmillHub = true; blades welded unanchored!)
	local hub = mkPart(m, "SailHub", Vector3.new(2.2, 2.2, 2.8), cf * CFrame.new(0, 21.8, 5.6), Color3.fromRGB(58, 56, 60), Enum.Material.Metal, false, true)
	hub:SetAttribute("SpinWindmillHub", true)

	local function weldSailPart(nm: string, sz: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = nm; p.Size = sz; p.Color = col; p.Material = mat
		p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = hub.CFrame * localCF
		p.Parent = m
		local w = Instance.new("WeldConstraint"); w.Part0 = hub; w.Part1 = p; w.Parent = p
	end

	-- 4 Large Lattice Wood-and-Cream-Canvas Windmill Sail Blades
	for bi = 0, 3 do
		local rotZ = math.rad(bi * 90 + 18)
		local armCF = CFrame.new(0, 0, 0.85) * CFrame.Angles(0, 0, rotZ)
		weldSailPart("SailSpar_" .. tostring(bi), Vector3.new(0.45, 13.8, 0.42), armCF * CFrame.new(0, 6.9, 0), timber, Enum.Material.Wood)
		weldSailPart("SailCanvas_" .. tostring(bi), Vector3.new(3.1, 10.6, 0.14), armCF * CFrame.new(1.75, 8.2, 0.08) * CFrame.Angles(0, math.rad(12), 0), sailCanvas, Enum.Material.Fabric)
		for ri = 1, 3 do
			weldSailPart("SailCross_" .. tostring(bi) .. "_" .. tostring(ri), Vector3.new(3.4, 0.22, 0.24), armCF * CFrame.new(1.7, 3.6 + ri * 2.8, 0), timber, Enum.Material.Wood)
		end
	end

	return m, hub
end

function VillageArchKit.BuildWheatFieldPlot(parent: Instance, cf: CFrame, width: number, depth: number, includeScarecrow: boolean): Model
	local m = Instance.new("Model")
	m.Name = "WheatFieldPlot"
	m.Parent = parent

	local soil = Color3.fromRGB(98, 72, 46)
	local wheatA = Color3.fromRGB(226, 184, 68)
	local wheatB = Color3.fromRGB(244, 206, 92)
	local hayCol = Color3.fromRGB(218, 178, 74)
	local wood = Color3.fromRGB(92, 64, 38)

	-- Tilled dark-earth furrow bed
	mkPart(m, "TilledSoil", Vector3.new(width, 0.24, depth), cf * CFrame.new(0, 0.10, 0), soil, Enum.Material.Ground, false, false)

	-- Dense staggered golden wheat stalk strips (lean part budget, lush visual fill!)
	local rows = math.clamp(math.floor(depth / 3.6), 3, 6)
	local cols = math.clamp(math.floor(width / 4.2), 3, 6)
	for ri = 1, rows do
		local rz = -depth * 0.44 + ((ri - 0.5) / rows) * (depth * 0.88)
		for ci = 1, cols do
			local rx = -width * 0.44 + ((ci - 0.5) / cols) * (width * 0.88)
			local h = 2.4 + ((ri * 3 + ci * 5) % 3) * 0.45
			local col = if (ri + ci) % 2 == 0 then wheatA else wheatB
			mkPart(m, "WheatCluster", Vector3.new((width / cols) * 0.88, h, (depth / rows) * 0.82), cf * CFrame.new(rx, h * 0.5 + 0.12, rz) * CFrame.Angles(0, math.rad(((ri * 17 + ci * 29) % 18) - 9), 0), col, Enum.Material.Grass, false, false)
		end
	end

	-- Low split-rail wooden border on 2 edges
	local hw, hd = width * 0.5 + 0.4, depth * 0.5 + 0.4
	addBeamBetween(m, "FarmRailN", (cf * CFrame.new(-hw, 1.4, -hd)).Position, (cf * CFrame.new(hw, 1.4, -hd)).Position, 0.22, 0.26, wood, Enum.Material.WoodPlanks)
	addBeamBetween(m, "FarmRailW", (cf * CFrame.new(-hw, 1.4, -hd)).Position, (cf * CFrame.new(-hw, 1.4, hd)).Position, 0.22, 0.26, wood, Enum.Material.WoodPlanks)
	for _, corner in ipairs({ Vector3.new(-hw, 1.1, -hd), Vector3.new(hw, 1.1, -hd), Vector3.new(-hw, 1.1, hd) }) do
		mkPart(m, "FarmPost", Vector3.new(0.42, 2.3, 0.42), cf * CFrame.new(corner), wood, Enum.Material.Wood)
	end

	-- Stacked golden cylindrical hay bales near front corner
	local hbCF = cf * CFrame.new(hw - 2.4, 0, hd - 2.0)
	mkPart(m, "HayBale1", Vector3.new(3.2, 2.2, 2.2), hbCF * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, math.rad(15), 0), hayCol, Enum.Material.Fabric, true, false, Enum.PartType.Cylinder)
	mkPart(m, "HayBale2", Vector3.new(3.2, 2.2, 2.2), hbCF * CFrame.new(0.4, 1.1, -2.4) * CFrame.Angles(0, math.rad(-10), 0), wheatA, Enum.Material.Fabric, true, false, Enum.PartType.Cylinder)
	mkPart(m, "HayBaleTop", Vector3.new(3.0, 2.1, 2.1), hbCF * CFrame.new(0.2, 2.95, -1.2) * CFrame.Angles(0, math.rad(8), 0), wheatB, Enum.Material.Fabric, false, false, Enum.PartType.Cylinder)

	-- Optional rustic wooden scarecrow with straw hat
	if includeScarecrow then
		local scCF = cf * CFrame.new(-width * 0.14, 0, depth * 0.08) * CFrame.Angles(0, math.rad(24), 0)
		mkPart(m, "ScarePost", Vector3.new(0.32, 6.2, 0.32), scCF * CFrame.new(0, 3.1, 0), wood, Enum.Material.Wood)
		mkPart(m, "ScareArms", Vector3.new(4.4, 0.26, 0.26), scCF * CFrame.new(0, 4.4, 0), wood, Enum.Material.Wood)
		mkPart(m, "ScareTunic", Vector3.new(1.5, 2.1, 0.72), scCF * CFrame.new(0, 3.8, 0), Color3.fromRGB(58, 102, 162), Enum.Material.Fabric)
		mkPart(m, "ScareHead", Vector3.new(1.05, 1.05, 1.05), scCF * CFrame.new(0, 5.4, 0), Color3.fromRGB(194, 164, 118), Enum.Material.Fabric, false, false, Enum.PartType.Ball)
		mkPart(m, "ScareHatBrim", Vector3.new(0.16, 2.5, 2.5), scCF * CFrame.new(0, 5.95, 0) * CFrame.Angles(0, 0, math.rad(90)), hayCol, Enum.Material.Fabric, false, false, Enum.PartType.Cylinder)
		mkPart(m, "ScareHatTop", Vector3.new(0.75, 1.35, 1.35), scCF * CFrame.new(0, 6.32, 0) * CFrame.Angles(0, 0, math.rad(90)), wheatA, Enum.Material.Fabric, false, false, Enum.PartType.Cylinder)
	end

	return m
end

function VillageArchKit.BuildBanditCatapult(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "BanditCatapult"
	m.Parent = parent

	local timber = Color3.fromRGB(78, 52, 32)
	local darkWood = Color3.fromRGB(52, 34, 22)
	local iron = Color3.fromRGB(48, 52, 58)

	-- Heavy wheeled timber chassis (+Z is firing direction!)
	for _, sx in ipairs({ -2.4, 2.4 }) do
		mkPart(m, "BaseBeam", Vector3.new(0.65, 0.75, 9.2), cf * CFrame.new(sx, 1.35, 0), timber, Enum.Material.Wood, true, true)
		mkPart(m, "UprightA", Vector3.new(0.62, 4.8, 0.65), cf * CFrame.new(sx, 3.6, 1.2) * CFrame.Angles(math.rad(-16), 0, 0), darkWood, Enum.Material.Wood)
		mkPart(m, "UprightB", Vector3.new(0.62, 4.8, 0.65), cf * CFrame.new(sx, 3.6, -0.6) * CFrame.Angles(math.rad(16), 0, 0), darkWood, Enum.Material.Wood)
		for _, sz in ipairs({ -3.1, 3.1 }) do
			mkPart(m, "Wheel", Vector3.new(0.55, 2.6, 2.6), cf * CFrame.new(sx + (if sx > 0 then 0.55 else -0.55), 1.3, sz), darkWood, Enum.Material.Wood, true, false, Enum.PartType.Cylinder)
			mkPart(m, "WheelHub", Vector3.new(0.72, 0.9, 0.9), cf * CFrame.new(sx + (if sx > 0 then 0.55 else -0.55), 1.3, sz), iron, Enum.Material.Metal, false, false, Enum.PartType.Cylinder)
		end
	end
	mkPart(m, "CrossbarTop", Vector3.new(5.8, 0.72, 0.72), cf * CFrame.new(0, 5.4, 0.3), timber, Enum.Material.Wood)
	mkPart(m, "TorsionRope", Vector3.new(5.2, 0.95, 0.95), cf * CFrame.new(0, 1.65, 2.2), Color3.fromRGB(168, 144, 102), Enum.Material.Fabric, false, false, Enum.PartType.Cylinder)
	-- Throwing arm + iron scoop + glowing fiery pitch boulder
	mkPart(m, "ThrowArm", Vector3.new(0.55, 0.55, 8.8), cf * CFrame.new(0, 3.4, -1.2) * CFrame.Angles(math.rad(34), 0, 0), timber, Enum.Material.Wood)
	mkPart(m, "Scoop", Vector3.new(2.2, 0.85, 2.2), cf * CFrame.new(0, 5.6, -4.4) * CFrame.Angles(math.rad(28), 0, 0), iron, Enum.Material.Metal)
	local boulder = mkPart(m, "FireBoulder", Vector3.new(1.85, 1.85, 1.85), cf * CFrame.new(0, 6.45, -4.2), Color3.fromRGB(255, 108, 26), Enum.Material.Neon, false, false, Enum.PartType.Ball)
	addFireVFX(boulder, 0.72, 16, 1.5)

	return m
end

-- ============================================================================
-- 8. FLOOR 3 BANDIT FORTRESS BUILDERS (PALISADE, WAR-GATE, COMMAND HALL, TENTS)
-- ============================================================================
function VillageArchKit.BuildFortressPalisadeWall(parent: Instance, pA: Vector3, pB: Vector3, height: number): Model
	local m = Instance.new("Model")
	m.Name = "FortressPalisadeWall"
	m.Parent = parent

	local delta = pB - pA
	local len = delta.Magnitude
	if len < 2 then return m end
	local dir = delta.Unit
	local right = dir:Cross(Vector3.new(0, 1, 0)).Unit
	local h = height or 16
	local logA = Color3.fromRGB(58, 42, 34)
	local logB = Color3.fromRGB(46, 34, 28)
	local iron = Color3.fromRGB(42, 44, 50)

	local count = math.max(3, math.floor(len / 2.25) + 1)
	for i = 0, count - 1 do
		local t = i / (count - 1)
		local pos = pA:Lerp(pB, t)
		local lh = h + ((i * 5) % 3) * 0.85
		mkPart(m, "FortLog", Vector3.new(lh, 2.15, 2.15), CFrame.new(pos + Vector3.new(0, lh * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), if i % 2 == 0 then logA else logB, Enum.Material.Wood, i % 2 == 0, false, Enum.PartType.Cylinder)
		mkWedge(m, "FortSpike", Vector3.new(1.5, 2.2, 1.5), CFrame.new(pos + Vector3.new(0, lh + 1.0, 0)) * CFrame.Angles(0, math.rad((i * 45) % 180), 0), Color3.fromRGB(84, 62, 46), Enum.Material.Wood)
	end

	-- Heavy iron-strapped horizontal tie beams + inner wooden walkway rampart
	addBeamBetween(m, "FortBandLow", pA + Vector3.new(0, 4.5, 0) + right * 0.95, pB + Vector3.new(0, 4.5, 0) + right * 0.95, 0.52, 0.72, iron, Enum.Material.Metal)
	addBeamBetween(m, "FortBandHigh", pA + Vector3.new(0, h - 4.2, 0) + right * 0.95, pB + Vector3.new(0, h - 4.2, 0) + right * 0.95, 0.52, 0.72, iron, Enum.Material.Metal)
	addBeamBetween(m, "RampartWalk", pA + Vector3.new(0, h - 5.2, 0) + right * 2.5, pB + Vector3.new(0, h - 5.2, 0) + right * 2.5, 3.2, 0.55, Color3.fromRGB(72, 50, 34), Enum.Material.WoodPlanks)

	-- Mounted blazing fortress wall torches
	local torches = math.max(1, math.floor(len / 18))
	for ti = 1, torches do
		local tPos = pA:Lerp(pB, ti / (torches + 1)) + right * 1.45 + Vector3.new(0, 9.5, 0)
		mkPart(m, "TorchBracket", Vector3.new(0.32, 2.2, 0.32), CFrame.new(tPos), iron, Enum.Material.Metal)
		local ember = mkPart(m, "WallTorchFire", Vector3.new(0.85, 0.85, 0.85), CFrame.new(tPos + Vector3.new(0, 1.25, 0)), Color3.fromRGB(255, 118, 28), Enum.Material.Neon, false, false, Enum.PartType.Ball)
		addFireVFX(ember, 0.82, 24, 1.9)
	end

	return m
end

function VillageArchKit.BuildBanditWarGate(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "BanditWarGate"
	m.Parent = parent

	local darkStone = Color3.fromRGB(64, 58, 56)
	local charredWood = Color3.fromRGB(54, 36, 26)
	local iron = Color3.fromRGB(40, 42, 48)
	local crimson = Color3.fromRGB(162, 22, 26)
	local roadHalf = 8.4

	-- Twin spiked dark-stone & charred-timber guard towers flanking West entrance road
	for _, side in ipairs({ -1, 1 }) do
		local pz = side * (roadHalf + 2.8)
		mkPart(m, "GateTowerBase", Vector3.new(6.4, 5.0, 6.4), cf * CFrame.new(0, 2.5, pz), darkStone, Enum.Material.Cobblestone, true, true)
		mkPart(m, "GateTowerShaft", Vector3.new(5.6, 14.5, 5.6), cf * CFrame.new(0, 12.0, pz), charredWood, Enum.Material.WoodPlanks, true, true)
		mkPart(m, "GateTowerCap", Vector3.new(6.8, 1.2, 6.8), cf * CFrame.new(0, 19.6, pz), iron, Enum.Material.Metal)
		-- Protruding corner spikes & crimson war banners
		mkPart(m, "GateBanner", Vector3.new(0.18, 8.8, 3.2), cf * CFrame.new(3.05, 11.5, pz), crimson, Enum.Material.Fabric)
		mkPart(m, "GateBannerSkull", Vector3.new(0.24, 1.6, 1.6), cf * CFrame.new(3.12, 12.4, pz) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(238, 214, 168), Enum.Material.SmoothPlastic)
		-- Blazing tower top brazier
		local ember = mkPart(m, "GateBrazier", Vector3.new(1.1, 2.4, 2.4), cf * CFrame.new(0, 20.6, pz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 112, 24), Enum.Material.Neon, false, false, Enum.PartType.Cylinder)
		addFireVFX(ember, 1.15, 32, 2.4)
	end

	-- Massive spiked overhead lintel + jagged iron portcullis teeth
	mkPart(m, "WarGateLintel", Vector3.new(4.8, 3.2, roadHalf * 2 + 6), cf * CFrame.new(0, 15.8, 0), charredWood, Enum.Material.Wood, true, true)
	mkPart(m, "WarGateCrown", Vector3.new(5.2, 1.0, roadHalf * 2 + 7), cf * CFrame.new(0, 17.6, 0), iron, Enum.Material.Metal)
	for ti = -3, 3 do
		mkWedge(m, "PortcullisTooth", Vector3.new(0.45, 2.6, 0.85), cf * CFrame.new(0, 13.0, ti * 2.1) * CFrame.Angles(math.rad(180), 0, 0), iron, Enum.Material.Metal)
	end

	return m
end

function VillageArchKit.BuildBanditCommandHall(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "BanditCommandHall"
	m.Parent = parent

	local darkSlate = Color3.fromRGB(58, 54, 56)
	local cobble = Color3.fromRGB(82, 74, 70)
	local charred = Color3.fromRGB(56, 38, 28)
	local roofCol = Color3.fromRGB(118, 24, 26)
	local gold = Color3.fromRGB(238, 188, 62)

	-- Stepped stone dais & throne stairs
	mkPart(m, "DaisLower", Vector3.new(20, 1.4, 26), cf * CFrame.new(0, 0.7, 0), darkSlate, Enum.Material.Slate, true, true)
	mkPart(m, "DaisUpper", Vector3.new(17.5, 1.6, 23), cf * CFrame.new(0.8, 2.2, 0), cobble, Enum.Material.Cobblestone, true, true)
	mkPart(m, "HallWallBack", Vector3.new(1.8, 12.5, 21), cf * CFrame.new(8.2, 9.2, 0), darkSlate, Enum.Material.Cobblestone, true, true)
	for _, sz in ipairs({ -10.2, 10.2 }) do
		mkPart(m, "HallWallSide", Vector3.new(15.5, 12.5, 1.6), cf * CFrame.new(1.0, 9.2, sz), charred, Enum.Material.WoodPlanks, true, true)
	end
	for _, sz in ipairs({ -8.2, -3.4, 3.4, 8.2 }) do
		mkPart(m, "HallPillar", Vector3.new(1.35, 12.8, 1.35), cf * CFrame.new(-6.6, 9.4, sz), charred, Enum.Material.Wood, true, true)
	end

	-- Imposing crimson spiked gabled fortress roof
	local roofY = 15.6
	local roofH = 6.2
	local halfX = 10.6
	local slopeLen = math.sqrt(halfX * halfX + roofH * roofH)
	local theta = math.atan2(roofH, halfX)
	for _, side in ipairs({ -1, 1 }) do
		local vDir = Vector3.new(side * math.cos(theta), -math.sin(theta), 0)
		local sPos = Vector3.new(1.0, roofY + roofH, 0) + vDir * (slopeLen * 0.5)
		mkPart(m, "HallRoofSlope", Vector3.new(slopeLen + 1.4, 0.65, 25.4), cf * CFrame.new(sPos) * CFrame.Angles(0, 0, -side * theta), roofCol, Enum.Material.WoodPlanks, true, true)
	end
	mkPart(m, "HallRidge", Vector3.new(1.2, 1.1, 27.6), cf * CFrame.new(1.0, roofY + roofH + 0.45, 0), charred, Enum.Material.Wood)
	mkWedge(m, "HallGableN", Vector3.new(0.9, roofH, halfX), cf * CFrame.new(1.0 - halfX * 0.5, roofY + roofH * 0.5, -11.5) * CFrame.Angles(0, math.rad(90), 0), charred, Enum.Material.WoodPlanks)
	mkWedge(m, "HallGableS", Vector3.new(0.9, roofH, halfX), cf * CFrame.new(1.0 - halfX * 0.5, roofY + roofH * 0.5, 11.5) * CFrame.Angles(0, math.rad(90), 0), charred, Enum.Material.WoodPlanks)

	-- Giant crimson war banners + throne + treasure chests + 2 roaring flanking bonfires
	for _, sz in ipairs({ -5.8, 5.8 }) do
		mkPart(m, "HallBanner", Vector3.new(0.20, 9.2, 3.6), cf * CFrame.new(-7.4, 10.6, sz), Color3.fromRGB(168, 22, 28), Enum.Material.Fabric)
		mkPart(m, "HallBannerEmblem", Vector3.new(0.24, 1.8, 1.8), cf * CFrame.new(-7.48, 11.4, sz) * CFrame.Angles(math.rad(45), 0, 0), gold, Enum.Material.Metal)
		-- Flanking roaring bonfire
		local bfCF = cf * CFrame.new(-11.2, 0, sz * 1.45)
		mkPart(m, "BonfireRing", Vector3.new(0.85, 4.6, 4.6), bfCF * CFrame.new(0, 0.42, 0) * CFrame.Angles(0, 0, math.rad(90)), darkSlate, Enum.Material.Cobblestone, true, false, Enum.PartType.Cylinder)
		local fireCore = mkPart(m, "BonfireCore", Vector3.new(1.2, 2.8, 2.8), bfCF * CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 104, 20), Enum.Material.Neon, false, false, Enum.PartType.Cylinder)
		addFireVFX(fireCore, 1.45, 36, 2.6)
	end
	-- Bandit King Throne & Loot Chest
	mkPart(m, "KingThroneSeat", Vector3.new(3.6, 2.2, 4.6), cf * CFrame.new(4.2, 4.1, 0), charred, Enum.Material.Wood)
	mkPart(m, "KingThroneBack", Vector3.new(1.2, 7.6, 4.8), cf * CFrame.new(5.6, 6.8, 0), Color3.fromRGB(132, 24, 28), Enum.Material.Fabric)
	mkPart(m, "LootChest", Vector3.new(2.6, 2.0, 3.8), cf * CFrame.new(2.2, 4.0, -5.8), Color3.fromRGB(118, 76, 36), Enum.Material.WoodPlanks)
	mkPart(m, "LootGold", Vector3.new(2.8, 0.45, 4.0), cf * CFrame.new(2.2, 4.8, -5.8), gold, Enum.Material.Metal)

	return m
end

function VillageArchKit.BuildBurnableBanditStructure(parent: Instance, id: string, displayName: string, pos: Vector3, yawDeg: number): Model
	local m = Instance.new("Model")
	m.Name = id
	m:SetAttribute("BurnStructureId", id)
	m:SetAttribute("BurnStructureName", displayName)
	m:SetAttribute("IsBurned", false)
	m.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local crimson = Color3.fromRGB(138, 28, 32)
	local canvas = Color3.fromRGB(128, 112, 92)
	local timber = Color3.fromRGB(64, 42, 28)
	local crateCol = Color3.fromRGB(116, 80, 44)

	local core = mkPart(m, "StructureCore", Vector3.new(6, 5, 6), cf * CFrame.new(0, 2.6, 0), timber, Enum.Material.Wood, false, false, nil, 1)
	core.CanQuery = true
	m.PrimaryPart = core

	-- Detailed pitched supply tent / depot (11.5 x 8.0 x 9.6)
	local w, d, h = 11.2, 9.6, 7.4
	local halfW = w * 0.5
	local slopeLen = math.sqrt(halfW * halfW + h * h)
	local theta = math.atan2(h, halfW)
	for _, side in ipairs({ -1, 1 }) do
		local vDir = Vector3.new(side * math.cos(theta), -math.sin(theta), 0)
		local sPos = Vector3.new(0, h, 0) + vDir * (slopeLen * 0.5)
		local roof = mkPart(m, "BurnCanvas_" .. tostring(side), Vector3.new(slopeLen + 0.4, 0.36, d), cf * CFrame.new(sPos) * CFrame.Angles(0, 0, -side * theta), crimson, Enum.Material.Fabric, true, true)
		roof:SetAttribute("BurnablePart", true)
		local trim = mkPart(m, "BurnTrim_" .. tostring(side), Vector3.new(slopeLen * 0.46, 0.40, d * 0.45), cf * CFrame.new(sPos) * CFrame.Angles(0, 0, -side * theta), canvas, Enum.Material.Fabric)
		trim:SetAttribute("BurnablePart", true)
	end
	mkPart(m, "RidgeBeam", Vector3.new(0.45, 0.45, d + 1.6), cf * CFrame.new(0, h + 0.2, 0), timber, Enum.Material.Wood)
	mkPart(m, "BackWall", Vector3.new(w * 0.88, h * 0.65, 0.4), cf * CFrame.new(0, h * 0.32, -d * 0.46), canvas, Enum.Material.Fabric, true, false):SetAttribute("BurnablePart", true)

	-- Supply crates & red-banded gunpowder barrels outside entrance
	mkPart(m, "SupplyCrateA", Vector3.new(2.4, 2.1, 2.4), cf * CFrame.new(-2.4, 1.05, d * 0.42), crateCol, Enum.Material.WoodPlanks, true, false):SetAttribute("BurnablePart", true)
	mkPart(m, "PowderBarrelA", Vector3.new(2.3, 1.65, 1.65), cf * CFrame.new(2.2, 1.15, d * 0.45) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(142, 42, 34), Enum.Material.WoodPlanks, true, false, Enum.PartType.Cylinder):SetAttribute("BurnablePart", true)
	mkPart(m, "WarFlagPole", Vector3.new(0.24, 11.2, 0.24), cf * CFrame.new(halfW + 0.6, 5.6, d * 0.25), timber, Enum.Material.Wood)
	mkPart(m, "WarFlag", Vector3.new(0.14, 2.2, 3.6), cf * CFrame.new(halfW + 0.6, 9.8, d * 0.25 + 1.7), Color3.fromRGB(176, 26, 30), Enum.Material.Fabric):SetAttribute("BurnablePart", true)

	-- Hidden Fire & Smoke VFX anchor (ignited during RaidBurn!)
	local fxAnchor = mkPart(m, "BurnFireAnchor", Vector3.new(5.6, 1.2, 5.6), cf * CFrame.new(0, 2.4, 0), Color3.fromRGB(255, 110, 20), Enum.Material.Neon, false, false, nil, 1)
	local fireE = Instance.new("ParticleEmitter")
	fireE.Name = "BurnFireEmitter"
	fireE.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 238, 128)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 118, 22)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 28, 14)),
	})
	fireE.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.2), NumberSequenceKeypoint.new(0.6, 4.4), NumberSequenceKeypoint.new(1, 0.8) })
	fireE.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 1) })
	fireE.LightEmission = 0.92; fireE.Lifetime = NumberRange.new(0.7, 1.35); fireE.Rate = 42; fireE.Speed = NumberRange.new(5.5, 10.5); fireE.SpreadAngle = Vector2.new(28, 28)
	fireE.Enabled = false; fireE.Parent = fxAnchor

	local smokeE = Instance.new("ParticleEmitter")
	smokeE.Name = "BurnSmokeEmitter"
	smokeE.Color = ColorSequence.new(Color3.fromRGB(48, 44, 42), Color3.fromRGB(18, 16, 16))
	smokeE.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 7.5) })
	smokeE.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smokeE.Lifetime = NumberRange.new(1.8, 3.2); smokeE.Rate = 18; smokeE.Speed = NumberRange.new(4.5, 8.5); smokeE.SpreadAngle = Vector2.new(20, 20)
	smokeE.Enabled = false; smokeE.Parent = fxAnchor

	local burnLight = Instance.new("PointLight")
	burnLight.Name = "BurnLight"; burnLight.Color = Color3.fromRGB(255, 124, 34); burnLight.Brightness = 3.2; burnLight.Range = 36; burnLight.Shadows = false; burnLight.Enabled = false; burnLight.Parent = fxAnchor

	-- Interactive ProximityPrompt (enabled ONLY during RaidBurn!)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BurnStructurePrompt"
	prompt.ActionText = "🔥 Đốt Căn Cứ Địch"
	prompt.ObjectText = displayName
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = core

	-- Overhead Status Sign (world-space Studs scale so it NEVER balloons over the arena!)
	local bb = Instance.new("BillboardGui")
	bb.Name = "StructureStatusHUD"; bb.Size = UDim2.fromScale(7.8, 1.35); bb.StudsOffset = Vector3.new(0, 6.4, 0); bb.MaxDistance = 88; bb.LightInfluence = 0; bb.AlwaysOnTop = false; bb.Parent = core
	local pill = Instance.new("Frame"); pill.Name = "StatusPill"; pill.Size = UDim2.fromScale(1, 1); pill.BackgroundColor3 = Color3.fromRGB(18, 14, 16); pill.BackgroundTransparency = 0.16; pill.BorderSizePixel = 0; pill.Parent = bb
	local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0.24, 0); cr.Parent = pill
	local st = Instance.new("UIStroke"); st.Name = "StatusStroke"; st.Color = Color3.fromRGB(255, 134, 42); st.Thickness = 1.6; st.Parent = pill
	local lbl = Instance.new("TextLabel"); lbl.Name = "StatusLabel"; lbl.Size = UDim2.fromScale(0.92, 0.78); lbl.Position = UDim2.fromScale(0.04, 0.11); lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.fromEnum(Enum.Font.GothamBlack); lbl.TextScaled = true; lbl.TextColor3 = Color3.fromRGB(255, 218, 128)
	lbl.Text = "🏕 " .. displayName; lbl.Parent = pill

	return m
end

-- ============================================================================
-- 9. 3-FLOOR ENVIRONMENTAL STORYTELLING PROPS (LEAN PART BUDGET)
-- ============================================================================
function VillageArchKit.BuildRuinedStoneLantern(parent: Instance, cf: CFrame, lit: boolean): Model
	local m = Instance.new("Model")
	m.Name = "RuinedStoneLantern"
	m.Parent = parent

	local cobble = Color3.fromRGB(112, 108, 100)
	local slate = Color3.fromRGB(84, 82, 80)
	local moss = Color3.fromRGB(76, 104, 52)
	local tilt = CFrame.Angles(math.rad(4), 0, math.rad(-3))

	mkPart(m, "LanternPlinth", Vector3.new(2.2, 0.75, 2.2), cf * CFrame.new(0, 0.38, 0), slate, Enum.Material.Cobblestone, true, true)
	mkPart(m, "LanternColumn", Vector3.new(1.15, 3.2, 1.15), cf * CFrame.new(0, 2.3, 0) * tilt, cobble, Enum.Material.Cobblestone, true, true)
	mkPart(m, "LanternTray", Vector3.new(1.85, 0.38, 1.85), cf * CFrame.new(0, 3.95, 0) * tilt, slate, Enum.Material.Slate, true, false)
	local core = mkPart(
		m,
		"LanternCore",
		Vector3.new(0.95, 1.15, 0.95),
		cf * CFrame.new(0, 4.68, 0) * tilt,
		if lit then Color3.fromRGB(255, 186, 92) else Color3.fromRGB(58, 60, 66),
		if lit then Enum.Material.Neon else Enum.Material.Glass,
		true,
		false,
		nil,
		if lit then 0.08 else 0.32
	)
	mkPart(m, "LanternRoof", Vector3.new(2.35, 0.55, 2.35), cf * CFrame.new(0, 5.45, 0) * tilt * CFrame.Angles(0, math.rad(45), 0), slate, Enum.Material.Slate, true, false)
	mkPart(m, "LanternFinial", Vector3.new(0.65, 0.55, 0.65), cf * CFrame.new(0, 5.92, 0) * tilt, cobble, Enum.Material.Cobblestone, true, false, Enum.PartType.Ball)
	mkPart(m, "LeafLanternMoss", Vector3.new(1.05, 0.28, 0.95), cf * CFrame.new(0.55, 0.84, 0.48), moss, Enum.Material.Grass, false, false, Enum.PartType.Ball)
	if lit then
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 178, 92)
		pl.Brightness = 1.35
		pl.Range = 16
		pl.Shadows = false
		pl.Parent = core
	end

	return m
end

function VillageArchKit.BuildBrokenSupplyWagon(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "BrokenSupplyWagon"
	m.Parent = parent

	local wood = Color3.fromRGB(108, 72, 42)
	local darkWood = Color3.fromRGB(70, 46, 28)
	local iron = Color3.fromRGB(44, 46, 52)
	local sackCol = Color3.fromRGB(186, 166, 128)
	local wagonCF = cf * CFrame.new(0, 1.25, 0) * CFrame.Angles(math.rad(-11), 0, math.rad(9))

	mkPart(m, "WagonBed", Vector3.new(7.4, 0.45, 4.0), wagonCF, wood, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "WagonSideL", Vector3.new(7.4, 1.55, 0.28), wagonCF * CFrame.new(0, 0.92, -1.86), darkWood, Enum.Material.WoodPlanks, true, false)
	mkPart(m, "WagonSideR", Vector3.new(6.2, 1.35, 0.28), wagonCF * CFrame.new(-0.4, 0.82, 1.86) * CFrame.Angles(math.rad(14), 0, 0), darkWood, Enum.Material.WoodPlanks, true, false)
	mkPart(m, "WagonTailgate", Vector3.new(0.28, 1.45, 3.8), wagonCF * CFrame.new(-3.65, 0.85, 0), darkWood, Enum.Material.WoodPlanks, true, false)
	-- Front hitch shafts resting in the dirt
	mkPart(m, "HitchShaftL", Vector3.new(3.6, 0.28, 0.28), wagonCF * CFrame.new(5.1, -0.35, -1.05) * CFrame.Angles(0, 0, math.rad(-14)), darkWood, Enum.Material.Wood, true, false)
	mkPart(m, "HitchShaftR", Vector3.new(3.6, 0.28, 0.28), wagonCF * CFrame.new(5.1, -0.35, 1.05) * CFrame.Angles(0, 0, math.rad(-14)), darkWood, Enum.Material.Wood, true, false)
	-- 3 attached wheels + 1 snapped wheel lying flat beside the wagon
	for _, wp in ipairs({ Vector3.new(-2.1, -0.35, -2.18), Vector3.new(2.0, -0.35, -2.18), Vector3.new(-2.1, -0.35, 2.18) }) do
		mkPart(m, "WagonWheel", Vector3.new(0.36, 2.75, 2.75), wagonCF * CFrame.new(wp) * CFrame.Angles(0, math.rad(90), 0), darkWood, Enum.Material.Wood, true, false, Enum.PartType.Cylinder)
		mkPart(m, "WheelRim", Vector3.new(0.42, 0.65, 0.65), wagonCF * CFrame.new(wp) * CFrame.Angles(0, math.rad(90), 0), iron, Enum.Material.Metal, false, false, Enum.PartType.Cylinder)
	end
	mkPart(m, "DetachedWheel", Vector3.new(0.36, 2.75, 2.75), cf * CFrame.new(2.2, 0.20, 3.35) * CFrame.Angles(math.rad(6), math.rad(24), math.rad(90)), darkWood, Enum.Material.Wood, true, false, Enum.PartType.Cylinder)
	-- Spilled cargo: tipped barrel, supply crate & grain sacks
	mkPart(m, "SpilledCrate", Vector3.new(2.0, 1.85, 2.0), wagonCF * CFrame.new(-1.4, 1.15, -0.4) * CFrame.Angles(0, math.rad(14), 0), Color3.fromRGB(126, 88, 50), Enum.Material.WoodPlanks, true, false)
	mkPart(m, "SpilledBarrel", Vector3.new(2.3, 1.65, 1.65), cf * CFrame.new(-0.8, 0.84, 3.0) * CFrame.Angles(0, math.rad(38), 0), wood, Enum.Material.WoodPlanks, true, false, Enum.PartType.Cylinder)
	mkPart(m, "SpilledSackA", Vector3.new(1.55, 1.05, 1.25), cf * CFrame.new(0.8, 0.54, 2.7) * CFrame.Angles(0, math.rad(-20), 0), sackCol, Enum.Material.Fabric, true, false, Enum.PartType.Ball)
	mkPart(m, "SpilledSackB", Vector3.new(1.45, 0.95, 1.20), wagonCF * CFrame.new(1.2, 0.72, 0.45), sackCol, Enum.Material.Fabric, true, false, Enum.PartType.Ball)

	return m
end

function VillageArchKit.BuildWildflowerCluster(parent: Instance, pos: Vector3, scale: number, seed: number): Model
	local m = Instance.new("Model")
	m.Name = "WildflowerCluster_" .. tostring(seed)
	m.Parent = parent

	local s = scale
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad((seed * 53) % 360), 0)
	local grassA = Color3.fromRGB(82, 134, 54)
	local grassB = Color3.fromRGB(102, 152, 64)
	-- Poppies (crimson), daisies (cream-white), golden buttercups, lavender (violet)
	local bloomPalette = {
		Color3.fromRGB(232, 62, 58),
		Color3.fromRGB(252, 248, 232),
		Color3.fromRGB(162, 112, 224),
		Color3.fromRGB(250, 206, 62),
	}

	mkPart(m, "LeafMeadowA", Vector3.new(2.6 * s, 0.52 * s, 2.2 * s), cf * CFrame.new(0, 0.24 * s, 0), grassA, Enum.Material.Grass, false, false, Enum.PartType.Ball)
	mkPart(m, "LeafMeadowB", Vector3.new(1.9 * s, 0.46 * s, 1.8 * s), cf * CFrame.new(1.15 * s, 0.22 * s, 0.72 * s), grassB, Enum.Material.Grass, false, false, Enum.PartType.Ball)

	local offsets = {
		Vector3.new(-0.75, 0.52, -0.45),
		Vector3.new(0.18, 0.58, 0.52),
		Vector3.new(0.95, 0.54, -0.35),
		Vector3.new(-0.35, 0.56, 0.78),
		Vector3.new(1.42, 0.48, 0.65),
		Vector3.new(-0.98, 0.46, 0.42),
	}
	for bi, off in ipairs(offsets) do
		local col = bloomPalette[((seed + bi) % #bloomPalette) + 1]
		mkPart(m, "PetalBloom_" .. tostring(bi), Vector3.new(0.46 * s, 0.36 * s, 0.46 * s), cf * CFrame.new(off * s), col, Enum.Material.SmoothPlastic, false, false, Enum.PartType.Ball)
	end

	return m
end

function VillageArchKit.BuildFarmHarvestCart(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "FarmHarvestCart"
	m.Parent = parent

	local wood = Color3.fromRGB(122, 84, 48)
	local darkWood = Color3.fromRGB(82, 56, 32)
	local hayCol = Color3.fromRGB(232, 192, 74)
	local sackCol = Color3.fromRGB(204, 182, 138)
	local iron = Color3.fromRGB(50, 52, 58)
	local bedCF = cf * CFrame.new(0, 1.4, 0)

	mkPart(m, "HarvestBed", Vector3.new(6.8, 0.42, 3.8), bedCF, wood, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "HarvestSideL", Vector3.new(6.8, 1.35, 0.24), bedCF * CFrame.new(0, 0.85, -1.8), darkWood, Enum.Material.WoodPlanks, true, false)
	mkPart(m, "HarvestSideR", Vector3.new(6.8, 1.35, 0.24), bedCF * CFrame.new(0, 0.85, 1.8), darkWood, Enum.Material.WoodPlanks, true, false)
	mkPart(m, "HarvestFront", Vector3.new(0.24, 1.35, 3.6), bedCF * CFrame.new(3.3, 0.85, 0), darkWood, Enum.Material.WoodPlanks, true, false)
	mkPart(m, "HarvestShaftL", Vector3.new(3.2, 0.24, 0.24), bedCF * CFrame.new(4.8, -0.35, -0.95) * CFrame.Angles(0, 0, math.rad(-14)), darkWood, Enum.Material.Wood, true, false)
	mkPart(m, "HarvestShaftR", Vector3.new(3.2, 0.24, 0.24), bedCF * CFrame.new(4.8, -0.35, 0.95) * CFrame.Angles(0, 0, math.rad(-14)), darkWood, Enum.Material.Wood, true, false)
	for _, wz in ipairs({ -2.05, 2.05 }) do
		mkPart(m, "HarvestWheel", Vector3.new(0.36, 2.75, 2.75), bedCF * CFrame.new(-0.4, -0.1, wz) * CFrame.Angles(0, math.rad(90), 0), darkWood, Enum.Material.Wood, true, false, Enum.PartType.Cylinder)
		mkPart(m, "HarvestHub", Vector3.new(0.44, 0.64, 0.64), bedCF * CFrame.new(-0.4, -0.1, wz) * CFrame.Angles(0, math.rad(90), 0), iron, Enum.Material.Metal, false, false, Enum.PartType.Cylinder)
	end
	-- Mound of golden harvested wheat & burlap grain sacks
	mkPart(m, "HarvestHayMound", Vector3.new(4.4, 2.2, 3.2), bedCF * CFrame.new(-0.8, 1.55, 0), hayCol, Enum.Material.Fabric, true, false, Enum.PartType.Ball)
	mkPart(m, "HarvestSackA", Vector3.new(1.55, 1.25, 1.25), bedCF * CFrame.new(1.9, 0.85, -0.6), sackCol, Enum.Material.Fabric, true, false, Enum.PartType.Ball)
	mkPart(m, "HarvestSackB", Vector3.new(1.45, 1.20, 1.20), bedCF * CFrame.new(1.8, 0.82, 0.72), sackCol, Enum.Material.Fabric, true, false, Enum.PartType.Ball)

	return m
end

function VillageArchKit.BuildBanditWeaponRack(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "BanditWeaponRack"
	m.Parent = parent

	local timber = Color3.fromRGB(64, 42, 28)
	local iron = Color3.fromRGB(52, 54, 62)
	local bladeSteel = Color3.fromRGB(168, 174, 184)
	local crimson = Color3.fromRGB(152, 28, 32)

	mkPart(m, "RackBase", Vector3.new(5.6, 0.45, 1.8), cf * CFrame.new(0, 0.22, 0), timber, Enum.Material.Wood, true, false)
	for _, sx in ipairs({ -2.4, 2.4 }) do
		mkPart(m, "RackUpright", Vector3.new(0.38, 4.2, 0.42), cf * CFrame.new(sx, 2.2, 0), timber, Enum.Material.Wood, true, false)
	end
	mkPart(m, "RackCrossbar", Vector3.new(5.4, 0.34, 0.36), cf * CFrame.new(0, 3.6, 0), iron, Enum.Material.Metal, true, false)
	for wi, wx in ipairs({ -1.5, -0.5, 0.5, 1.5 }) do
		mkPart(m, "WeaponShaft_" .. tostring(wi), Vector3.new(0.18, 5.2, 0.18), cf * CFrame.new(wx, 2.7, 0.28) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(88, 58, 36), Enum.Material.Wood, false, false)
		mkPart(m, "WeaponBlade_" .. tostring(wi), Vector3.new(if wi % 2 == 0 then 0.72 else 0.26, 1.05, 0.14), cf * CFrame.new(wx, 5.35, -0.18) * CFrame.Angles(math.rad(-10), 0, 0), bladeSteel, Enum.Material.Metal, false, false)
	end
	-- Round crimson-iron bandit buckler leaning against rack end
	mkPart(m, "BanditShield", Vector3.new(0.24, 2.1, 2.1), cf * CFrame.new(-2.85, 1.12, 0.35) * CFrame.Angles(math.rad(-16), math.rad(14), math.rad(90)), crimson, Enum.Material.Metal, true, false, Enum.PartType.Cylinder)

	return m
end

function VillageArchKit.BuildCagedLootWagon(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "CagedLootWagon"
	m.Parent = parent

	local darkWood = Color3.fromRGB(54, 36, 26)
	local iron = Color3.fromRGB(40, 42, 48)
	local gold = Color3.fromRGB(242, 194, 62)
	local bedCF = cf * CFrame.new(0, 1.45, 0)

	-- Heavy armored timber wagon bed & 4 iron-hub wheels
	mkPart(m, "CageFloor", Vector3.new(8.2, 0.55, 4.8), bedCF, darkWood, Enum.Material.WoodPlanks, true, true)
	mkPart(m, "CageRoof", Vector3.new(8.4, 0.48, 5.0), bedCF * CFrame.new(0, 4.9, 0), iron, Enum.Material.Metal, true, true)
	for _, sx in ipairs({ -2.8, 2.8 }) do
		for _, sz in ipairs({ -2.62, 2.62 }) do
			mkPart(m, "CageWheel", Vector3.new(0.45, 2.8, 2.8), bedCF * CFrame.new(sx, -0.1, sz) * CFrame.Angles(0, math.rad(90), 0), darkWood, Enum.Material.Wood, true, false, Enum.PartType.Cylinder)
		end
	end
	-- Heavy iron cage corner pillars & vertical bars
	for _, sx in ipairs({ -3.85, 3.85 }) do
		for _, sz in ipairs({ -2.18, 2.18 }) do
			mkPart(m, "CagePost", Vector3.new(0.42, 4.6, 0.42), bedCF * CFrame.new(sx, 2.5, sz), iron, Enum.Material.Metal, true, false)
		end
	end
	for _, bx in ipairs({ -2.2, -0.75, 0.75, 2.2 }) do
		for _, sz in ipairs({ -2.18, 2.18 }) do
			mkPart(m, "CageBar", Vector3.new(0.18, 4.5, 0.18), bedCF * CFrame.new(bx, 2.5, sz), iron, Enum.Material.Metal, true, false)
		end
	end
	-- Stolen village treasure chests & golden loot pile locked inside cage
	mkPart(m, "LockedChestA", Vector3.new(2.4, 1.85, 2.0), bedCF * CFrame.new(-1.5, 1.18, -0.4) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(116, 74, 36), Enum.Material.WoodPlanks, true, false)
	mkPart(m, "LockedGoldA", Vector3.new(2.5, 0.42, 2.1), bedCF * CFrame.new(-1.5, 2.02, -0.4) * CFrame.Angles(0, math.rad(12), 0), gold, Enum.Material.Metal, false, false)
	mkPart(m, "LockedChestB", Vector3.new(2.2, 1.65, 1.9), bedCF * CFrame.new(1.7, 1.08, 0.5) * CFrame.Angles(0, math.rad(-18), 0), Color3.fromRGB(104, 66, 32), Enum.Material.WoodPlanks, true, false)
	mkPart(m, "LootGlow", Vector3.new(1.4, 0.9, 1.4), bedCF * CFrame.new(0.2, 0.88, 0.1), gold, Enum.Material.Neon, false, false, Enum.PartType.Ball)

	return m
end

return VillageArchKit
