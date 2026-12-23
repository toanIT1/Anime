--!strict

local Utils = require(script.Parent.VillageBuildUtils)
local P = Utils.Palette

local AltarTrainingBuilder = {}

-- Multi-layered Radiant Purple/Magenta Arcane Summoning Circle (double ring + pentagram + inner hex + 12 outer rune marks)
local function buildArcaneSummoningCircle(parent: Instance, center: Vector3, radius: number)
	local m = Instance.new("Model")
	m.Name = "ArcanePurpleCircle"

	local y = center.Y + 0.12
	local function addRing(r: number, thick: number, col: Color3, segs: number, prefix: string)
		local segLen = 2 * r * math.sin(math.pi / segs) + 0.12
		for i = 1, segs do
			local ang = ((i - 1) / segs) * (math.pi * 2)
			local p = Vector3.new(center.X + math.cos(ang) * r, y, center.Z + math.sin(ang) * r)
			local t = Vector3.new(-math.sin(ang), 0, math.cos(ang))
			Utils.CreatePart({ Name = prefix .. "_" .. tostring(i), Size = Vector3.new(thick, 0.14, segLen), CFrame = CFrame.lookAt(p, p + t), Color = col, Material = Enum.Material.Neon, Decor = true, Parent = m })
		end
	end

	addRing(radius, 0.56, P.NeonPurple, 36, "OuterPurple")
	addRing(radius * 0.86, 0.30, Color3.fromRGB(248, 184, 255), 36, "InnerWhiteViolet")
	addRing(radius * 0.52, 0.24, P.NeonMagenta, 24, "MidHexRing")
	addRing(radius * 0.26, 0.30, Color3.fromRGB(255, 224, 255), 18, "CoreRing")

	-- Inscribed 5-point Pentagram Star lines
	local starR = radius * 0.85
	local pts: { Vector3 } = {}
	for i = 1, 5 do
		local ang = ((i - 1) / 5) * (math.pi * 2) - math.pi * 0.5
		pts[i] = Vector3.new(center.X + math.cos(ang) * starR, y + 0.02, center.Z + math.sin(ang) * starR)
	end
	for i = 1, 5 do
		local a = pts[i]
		local b = pts[((i + 1) % 5) + 1]
		Utils.CreatePart({ Name = "PentagramEdge_" .. tostring(i), Size = Vector3.new(0.38, 0.14, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) * 0.5, b), Color = Color3.fromRGB(236, 146, 255), Material = Enum.Material.Neon, Decor = true, Parent = m })
	end

	-- Inner Hexagon rotated geometric inlay
	local hexR = radius * 0.50
	for i = 1, 6 do
		local aAng = ((i - 1) / 6) * (math.pi * 2)
		local bAng = (i / 6) * (math.pi * 2)
		local ha = Vector3.new(center.X + math.cos(aAng) * hexR, y + 0.02, center.Z + math.sin(aAng) * hexR)
		local hb = Vector3.new(center.X + math.cos(bAng) * hexR, y + 0.02, center.Z + math.sin(bAng) * hexR)
		Utils.CreatePart({ Name = "HexEdge_" .. tostring(i), Size = Vector3.new(0.24, 0.13, (hb - ha).Magnitude), CFrame = CFrame.lookAt((ha + hb) * 0.5, hb), Color = Color3.fromRGB(248, 204, 255), Material = Enum.Material.Neon, Decor = true, Parent = m })
	end

	-- 12 Glowing Rim Glyph Marks
	for i = 1, 12 do
		local ang = ((i - 1) / 12) * (math.pi * 2)
		local p = Vector3.new(center.X + math.cos(ang) * (radius * 0.93), y + 0.03, center.Z + math.sin(ang) * (radius * 0.93))
		local faceCenter = CFrame.lookAt(p, Vector3.new(center.X, y + 0.03, center.Z))
		Utils.CreatePart({ Name = "RuneMain_" .. tostring(i), Size = Vector3.new(1.15, 0.14, 0.44), CFrame = faceCenter, Color = Color3.fromRGB(252, 214, 255), Material = Enum.Material.Neon, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "RuneCross_" .. tostring(i), Size = Vector3.new(0.32, 0.14, 0.95), CFrame = faceCenter * CFrame.Angles(0, math.rad(35), 0), Color = P.NeonPurple, Material = Enum.Material.Neon, Decor = true, Parent = m })
	end

	local lightHub = Utils.CreatePart({ Name = "CircleGlowHub", Size = Vector3.new(1.5, 0.5, 1.5), Position = center + Vector3.new(0, 0.5, 0), Color = P.NeonPurple, Transparency = 1, Decor = true, Parent = m })
	Utils.AddPointLight(lightHub, P.NeonPurple, 2.7, 36, false)
	Utils.AddMagicMotes(lightHub, P.NeonPurple, 32, 0.48, 3.2)

	m.Parent = parent
end

-- Multi-wedge jagged dark obsidian rock spire catching violet edge light
local function buildObsidianSpire(parent: Instance, name: string, cf: CFrame, width: number, height: number)
	local m = Instance.new("Model")
	m.Name = name
	Utils.CreatePart({ Name = "BaseRock", Size = Vector3.new(width, height * 0.52, width * 0.9), CFrame = cf * CFrame.new(0, height * 0.24, 0) * CFrame.Angles(math.rad(-4), 0, 0), Color = P.CliffBasalt, Material = Enum.Material.Rock, Parent = m })
	Utils.CreateWedge({ Name = "UpperSpire", Size = Vector3.new(width * 0.78, height * 0.64, width * 0.8), CFrame = cf * CFrame.new(0, height * 0.74, 0) * CFrame.Angles(math.rad(-6), 0, 0), Color = P.CliffSlate, Material = Enum.Material.Slate, Parent = m })
	Utils.CreateWedge({ Name = "SideShard", Size = Vector3.new(width * 0.42, height * 0.48, width * 0.45), CFrame = cf * CFrame.new(width * 0.42, height * 0.34, 0) * CFrame.Angles(0, math.rad(25), math.rad(-14)), Color = P.CliffHighlight, Material = Enum.Material.Rock, Decor = true, Parent = m })
	m.Parent = parent
end

-- Small gothic carved-stone lantern shrine flanking the Altar stair corners (Image 5)
local function buildStoneLanternShrine(parent: Instance, name: string, cf: CFrame, glowCol: Color3)
	local m = Instance.new("Model")
	m.Name = name
	Utils.CreatePart({ Name = "Base", Size = Vector3.new(3.2, 1.4, 3.2), CFrame = cf * CFrame.new(0, 0.7, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "NicheWalls", Size = Vector3.new(2.6, 3.0, 2.4), CFrame = cf * CFrame.new(0, 2.9, 0.2), Color = P.StoneMid, Material = Enum.Material.Slate, Parent = m })
	local core = Utils.CreatePart({ Name = "ShrineFlame", Size = Vector3.new(1.3, 1.8, 0.9), CFrame = cf * CFrame.new(0, 2.6, -0.7), Color = glowCol, Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.AddPointLight(core, glowCol, 1.8, 18, false)
	Utils.CreateWedge({ Name = "RoofL", Size = Vector3.new(3.0, 1.4, 1.8), CFrame = cf * CFrame.new(-0.9, 5.1, 0) * CFrame.Angles(0, math.rad(90), 0), Color = P.StoneTrim, Material = Enum.Material.Rock, Decor = true, Parent = m })
	Utils.CreateWedge({ Name = "RoofR", Size = Vector3.new(3.0, 1.4, 1.8), CFrame = cf * CFrame.new(0.9, 5.1, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = P.StoneTrim, Material = Enum.Material.Rock, Decor = true, Parent = m })
	m.Parent = parent
end

local function buildCampfire(parent: Instance, name: string, pos: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	for i = 1, 8 do
		local ang = ((i - 1) / 8) * (math.pi * 2)
		Utils.CreatePart({ Name = "RingStone_" .. tostring(i), Size = Vector3.new(1.05, 0.78, 0.92), CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 2.1, 0.35, math.sin(ang) * 2.1)) * CFrame.Angles(0, ang, 0), Color = P.StoneMid, Material = Enum.Material.Rock, Parent = m })
	end
	for i = 1, 4 do
		local ang = ((i - 1) / 4) * math.pi
		Utils.CreateCylinder(m, "Log_" .. tostring(i), CFrame.new(pos + Vector3.new(0, 0.45, 0)) * CFrame.Angles(math.rad(78), ang, 0), 0.35, 3.4, P.WoodDark, Enum.Material.Wood, false, 0, false)
	end
	local emberCore = Utils.CreatePart({ Name = "CampfireCore", Size = Vector3.new(1.85, 1.25, 1.85), Position = pos + Vector3.new(0, 0.75, 0), Color = P.NeonFire, Material = Enum.Material.Neon, Decor = true, Shape = Enum.PartType.Ball, Parent = m })
	Utils.AddPointLight(emberCore, P.NeonFire, 2.5, 30, false)
	Utils.AddFireFX(emberCore, P.NeonFire, P.NeonGold, 16, 0.85)
	m.Parent = parent
end

local function buildSplitRailFence(parent: Instance, p1: Vector3, p2: Vector3)
	local m = Instance.new("Model")
	m.Name = "WoodenFence"
	local delta = Vector3.new(p2.X - p1.X, 0, p2.Z - p1.Z)
	local len = delta.Magnitude
	if len < 2 then
		return
	end
	local cf = CFrame.lookAt(Vector3.new(p1.X, p1.Y, p1.Z), Vector3.new(p2.X, p1.Y, p2.Z))
	local posts = math.max(2, math.floor(len / 7.2) + 1)
	for i = 1, posts do
		local dist = ((i - 1) / (posts - 1)) * len
		Utils.CreatePart({ Name = "FencePost_" .. tostring(i), Size = Vector3.new(0.55, 3.4, 0.55), CFrame = cf * CFrame.new(0, 1.7, -dist), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
	end
	for _, railY in ipairs({ 1.2, 2.45 }) do
		Utils.CreatePart({ Name = "FenceRail", Size = Vector3.new(0.3, 0.35, len), CFrame = cf * CFrame.new(0, railY, -len * 0.5), Color = P.WoodMid, Material = Enum.Material.Wood, Parent = m })
	end
	m.Parent = parent
end

-- Detailed wooden R6 Training Dummy with optional practice shield or wooden helmet (Images 5 & 6)
local function buildTrainingDummy(parent: Instance, name: string, cf: CFrame, hasShield: boolean?, hasHelm: boolean?)
	local m = Instance.new("Model")
	m.Name = name
	Utils.CreateCylinder(m, "Post", cf * CFrame.new(0, 2.2, 0), 0.32, 4.4, P.WoodDark, Enum.Material.Wood, true)
	Utils.CreatePart({ Name = "BaseCross1", Size = Vector3.new(2.4, 0.32, 0.55), CFrame = cf * CFrame.new(0, 0.16, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "BaseCross2", Size = Vector3.new(0.55, 0.32, 2.4), CFrame = cf * CFrame.new(0, 0.16, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "CrossArms", Size = Vector3.new(3.7, 0.52, 0.52), CFrame = cf * CFrame.new(0, 3.85, 0), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "Torso", Size = Vector3.new(1.9, 2.15, 1.15), CFrame = cf * CFrame.new(0, 3.55, 0), Color = P.CanvasCream, Material = Enum.Material.Fabric, Parent = m })
	Utils.CreatePart({ Name = "BeltWrap", Size = Vector3.new(2.0, 0.45, 1.22), CFrame = cf * CFrame.new(0, 3.05, 0), Color = P.CanvasBurgundy, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "Head", Size = Vector3.new(1.3, 1.35, 1.3), CFrame = cf * CFrame.new(0, 5.25, 0), Color = P.CanvasCream, Material = Enum.Material.Fabric, Parent = m })

	if hasShield then
		Utils.CreatePart({ Name = "PracticeShield", Size = Vector3.new(0.3, 2.1, 1.65), CFrame = cf * CFrame.new(-1.65, 3.6, -0.35) * CFrame.Angles(0, math.rad(-25), 0), Color = P.WoodWarm, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "ShieldBoss", Size = Vector3.new(0.45, 0.65, 0.65), CFrame = cf * CFrame.new(-1.7, 3.6, -0.35) * CFrame.Angles(0, math.rad(-25), 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end
	if hasHelm then
		Utils.CreatePart({ Name = "PracticeHelm", Size = Vector3.new(1.48, 0.72, 1.48), CFrame = cf * CFrame.new(0, 5.85, 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end

	for _, desc in ipairs(m:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			desc.CanQuery = false
		end
	end

	m.Parent = parent
end

local function buildMilitaryTent(parent: Instance, name: string, cf: CFrame, width: number, depth: number, height: number)
	local m = Instance.new("Model")
	m.Name = name
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreateWedge({ Name = if side < 0 then "CanvasL" else "CanvasR", Size = Vector3.new(depth, height, width * 0.5), CFrame = cf * CFrame.new(side * width * 0.25, height * 0.5, 0) * CFrame.Angles(0, math.rad(side * -90), 0), Color = P.CanvasOlive, Material = Enum.Material.Fabric, Parent = m })
	end
	Utils.CreatePart({ Name = "RidgePole", Size = Vector3.new(0.42, 0.42, depth + 1.6), CFrame = cf * CFrame.new(0, height + 0.12, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	for _, sz in ipairs({ -depth * 0.5, depth * 0.5 }) do
		Utils.CreatePart({ Name = "EndPole", Size = Vector3.new(0.45, height + 0.45, 0.45), CFrame = cf * CFrame.new(0, height * 0.5, sz), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	-- Interior cot, crate & warm lantern glow peeking inside tent
	Utils.CreatePart({ Name = "TentCot", Size = Vector3.new(2.4, 0.8, 4.8), CFrame = cf * CFrame.new(-width * 0.16, 0.45, 0), Color = P.CanvasCream, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	local tentBulb = Utils.CreatePart({ Name = "TentLantern", Size = Vector3.new(0.6, 0.7, 0.6), CFrame = cf * CFrame.new(0, height - 1.2, -depth * 0.35), Color = P.NeonAmber, Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.AddPointLight(tentBulb, P.NeonAmber, 1.35, 18, false)
	-- Side guy ropes staked to ground
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -depth * 0.35, depth * 0.35 }) do
			Utils.CreatePart({ Name = "GuyStake", Size = Vector3.new(0.24, 0.9, 0.24), CFrame = cf * CFrame.new(sx * (width * 0.58), 0.35, sz) * CFrame.Angles(0, 0, math.rad(sx * -25)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
		end
	end
	Utils.BuildCrate(m, cf * CFrame.new(width * 0.38, 0, -depth * 0.55), 0.78)
	m.Parent = parent
end

function AltarTrainingBuilder.Build(lobbyRoot: Instance)
	local sw = Instance.new("Model")
	sw.Name = "SouthWestAltarAndTraining"

	-- 1. Cobblestone Sanctuary Plaza & Worn Sparring Lane
	Utils.CreateCylinder(sw, "AltarCircleCobble", CFrame.new(-82, 0.08, 68), 22.5, 0.25, P.CobbleMid, Enum.Material.Cobblestone, true)
	Utils.BuildCobblePath(sw, "TrainingYardLane", Vector3.new(-82, 0, 74), Vector3.new(-118, 0, 118), 11, 0.22, false)
	Utils.BuildFlagstoneScatter(sw, CFrame.new(-84, 0.22, 68), 32, 32, 18, 401)

	-- 2. Lush Grass Patches & Grass Tufts framing Yard & Altar Flanks (strictly inside circular citadel wall)
	for idx, g in ipairs({
		{ Pos = Vector3.new(-92, 0.05, 102), Size = Vector3.new(46, 0.2, 38) },
		{ Pos = Vector3.new(-106, 0.05, 80), Size = Vector3.new(36, 0.2, 34) },
		{ Pos = Vector3.new(-66, 0.05, 110), Size = Vector3.new(32, 0.2, 32) },
	}) do
		Utils.CreatePart({ Name = "YardGrass_" .. tostring(idx), Size = g.Size, Position = g.Pos, Color = P.GrassDark, Material = Enum.Material.Grass, Parent = sw })
	end

	-- 3. Intricate Purple Arcane Summoning Circle
	local circleCenter = Vector3.new(-82, 0.14, 68)
	buildArcaneSummoningCircle(sw, circleCenter, 13.8)

	Utils.CreateGlowingGroundRing({
		Parent = lobbyRoot,
		Name = "SummonAltarPortal",
		Position = Vector3.new(-82, 0.22, 68),
		Diameter = 15,
		RingColor = P.NeonPurple,
		Title = "BANNER SUMMON",
		ActionText = "Open Hourly Banner",
		StationType = "Banner",
	})

	Utils.CreateGlowingGroundRing({
		Parent = lobbyRoot,
		Name = "SoulTowerRing",
		Position = Vector3.new(-42, 0.24, 26),
		Diameter = 10.5,
		RingColor = P.NeonCyan,
		Title = "SOUL TOWER",
		ActionText = "Upgrade Squad Level",
		StationType = "SoulTower",
	})

	-- 4. Raised Stepped Dark Stone Summoning Dais (Y=6)
	local daisCenter = Vector3.new(-112, 0, 52)
	local daisCF = CFrame.lookAt(daisCenter, Vector3.new(circleCenter.X, 0, circleCenter.Z))
	Utils.CreatePart({ Name = "DaisTier1", Size = Vector3.new(32, 3.0, 26), CFrame = daisCF * CFrame.new(0, 1.5, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = sw })
	Utils.CreatePart({ Name = "DaisTier2", Size = Vector3.new(28, 3.0, 22), CFrame = daisCF * CFrame.new(0, 4.5, 0), Color = P.StoneMid, Material = Enum.Material.Slate, Parent = sw })
	Utils.CreatePart({ Name = "DaisTrimTop", Size = Vector3.new(29.2, 0.65, 23.2), CFrame = daisCF * CFrame.new(0, 5.75, 0), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Parent = sw })

	local stairBottom = (daisCF * CFrame.new(0, 0.18, -17.5)).Position
	local stairTop = (daisCF * CFrame.new(0, 6.0, -10.8)).Position
	Utils.BuildWalkableStairs(sw, "AltarDaisStairs", stairBottom, stairTop, 11.5, P.StoneTrim, Enum.Material.Cobblestone, false)

	-- 2 Carved Gothic Stone Lantern Shrines flanking front of Altar Staircase (Image 5!)
	buildStoneLanternShrine(sw, "StairShrine_L", daisCF * CFrame.new(-9.6, 0.15, -15.5), P.NeonFire)
	buildStoneLanternShrine(sw, "StairShrine_R", daisCF * CFrame.new(9.6, 0.15, -15.5), P.NeonFire)

	-- Rear Carved Stone Shrine Monument atop Dais
	Utils.CreatePart({ Name = "ShrineBase", Size = Vector3.new(9.2, 1.8, 5.4), CFrame = daisCF * CFrame.new(0, 6.9, 7.6), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = sw })
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "ShrineCol_" .. tostring(side), Size = Vector3.new(1.9, 6.8, 2.0), CFrame = daisCF * CFrame.new(side * 2.9, 10.2, 7.6), Color = P.StoneTrim, Material = Enum.Material.Rock, Parent = sw })
	end
	Utils.CreatePart({ Name = "ShrineArch", Size = Vector3.new(8.6, 2.2, 3.8), CFrame = daisCF * CFrame.new(0, 14.2, 7.6), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = sw })
	Utils.CreatePart({ Name = "ShrineCrest", Size = Vector3.new(5.4, 2.4, 3.0), CFrame = daisCF * CFrame.new(0, 16.4, 7.6), Color = P.StoneTrim, Material = Enum.Material.Slate, Parent = sw })
	Utils.CreatePart({ Name = "ShrineGem", Size = Vector3.new(2.4, 3.8, 0.6), CFrame = daisCF * CFrame.new(0, 10.2, 7.2), Color = P.NeonPurple, Material = Enum.Material.Neon, Decor = true, Parent = sw })

	-- Carved Golden-Cyan & Magenta-Purple Plinths for EVOLUTION & POTENTIAL TRANSFER Hero NPCs (unobstructed Dais corners)
	local evoNpcPlinthCF = daisCF * CFrame.new(-7.6, 6.08, 4.8)
	local potNpcPlinthCF = daisCF * CFrame.new(7.6, 6.08, 4.8)
	for _, pSpec in ipairs({
		{ Name = "EvoHeroPlinth", CF = evoNpcPlinthCF, Col = P.NeonGold },
		{ Name = "PotHeroPlinth", CF = potNpcPlinthCF, Col = P.NeonMagenta },
	}) do
		Utils.CreateCylinder(sw, pSpec.Name .. "_Base", pSpec.CF * CFrame.new(0, 0.45, 0), 2.75, 0.9, P.StoneDark, Enum.Material.Cobblestone, true)
		Utils.CreateCylinder(sw, pSpec.Name .. "_Cap", pSpec.CF * CFrame.new(0, 1.15, 0), 2.35, 0.55, P.StoneTrim, Enum.Material.Slate, true)
		for ri = 1, 6 do
			local ang = ((ri - 1) / 6) * (math.pi * 2)
			Utils.CreatePart({
				Name = pSpec.Name .. "_Rune_" .. tostring(ri),
				Size = Vector3.new(1.05, 0.14, 0.24),
				CFrame = pSpec.CF * CFrame.new(math.cos(ang) * 2.38, 1.42, math.sin(ang) * 2.38) * CFrame.Angles(0, -ang + math.rad(90), 0),
				Color = pSpec.Col,
				Material = Enum.Material.Neon,
				Decor = true,
				Parent = sw,
			})
		end
	end

	-- Evolution & Potential Transfer Rings + Catalog R15 Hero NPCs atop Dais (Single-Line Titles)
	Utils.CreateGlowingGroundRing({ Parent = lobbyRoot, Name = "EvolutionAltar", Position = (daisCF * CFrame.new(-7.2, 6.05, -2.0)).Position, Diameter = 6.2, RingColor = P.NeonGold, Title = "EVOLUTION", ActionText = "Evolve Unit", StationType = "Evolution" })
	Utils.CreateGlowingGroundRing({ Parent = lobbyRoot, Name = "PotentialTransferRing", Position = (daisCF * CFrame.new(7.2, 6.05, -2.0)).Position, Diameter = 6.2, RingColor = P.NeonMagenta, Title = "POTENTIAL TRANSFER", ActionText = "Transfer Potential", StationType = "PotentialTransfer" })

	AltarTrainingBuilder.SpawnStationNPCs(lobbyRoot)

	-- 10 Angled Obsidian Spires framing the Summoning Altar (Images 5 & 6)
	for i, sp in ipairs({
		{ Offset = Vector3.new(-16.5, 0, -5), W = 5.2, H = 22 },
		{ Offset = Vector3.new(-17.0, 0, 5), W = 6.0, H = 27 },
		{ Offset = Vector3.new(-10.5, 0, 14), W = 5.6, H = 24 },
		{ Offset = Vector3.new(10.5, 0, 14), W = 5.4, H = 25 },
		{ Offset = Vector3.new(17.0, 0, 5), W = 6.2, H = 28 },
		{ Offset = Vector3.new(16.5, 0, -5), W = 5.0, H = 21 },
		{ Offset = Vector3.new(-14.5, 0, -14), W = 4.6, H = 17 },
		{ Offset = Vector3.new(14.5, 0, -14), W = 4.8, H = 18 },
		{ Offset = Vector3.new(-4.5, 0, 15.5), W = 4.4, H = 20 },
		{ Offset = Vector3.new(4.5, 0, 15.5), W = 4.6, H = 21 },
	}) do
		local wp = (daisCF * CFrame.new(sp.Offset)).Position
		buildObsidianSpire(sw, "ObsidianSpire_" .. tostring(i), CFrame.lookAt(wp, Vector3.new(circleCenter.X, 0, circleCenter.Z)), sp.W, sp.H)
	end

	-- Magic Purple Torches & Crackling Stone Campfires
	Utils.BuildTorch(sw, "AltarTorch_DaisL", (daisCF * CFrame.new(-13.5, 6.0, 1.0)).Position, 6.2, P.NeonPurple, 24)
	Utils.BuildTorch(sw, "AltarTorch_DaisR", (daisCF * CFrame.new(13.5, 6.0, 1.0)).Position, 6.2, P.NeonPurple, 24)
	Utils.BuildTorch(sw, "AltarTorch_LowL", (daisCF * CFrame.new(-8.2, 0.1, -18.8)).Position, 6.8, P.NeonFire, 24)
	Utils.BuildTorch(sw, "AltarTorch_LowR", (daisCF * CFrame.new(8.2, 0.1, -18.8)).Position, 6.8, P.NeonFire, 24)
	buildCampfire(sw, "AltarCampfire_1", (daisCF * CFrame.new(-13.8, 0.1, -21.5)).Position)
	buildCampfire(sw, "AltarCampfire_2", (daisCF * CFrame.new(14.5, 0.1, -19.5)).Position)

	-- 5. Rustic Split-Rail Fences + Interior Sparring Fence Pen (strictly inside r <= 148 cliff toe)
	buildSplitRailFence(sw, Vector3.new(-62, 0.1, 48), Vector3.new(-62, 0.1, 92))
	buildSplitRailFence(sw, Vector3.new(-62, 0.1, 102), Vector3.new(-74, 0.1, 122))
	buildSplitRailFence(sw, Vector3.new(-74, 0.1, 122), Vector3.new(-108, 0.1, 98))
	buildSplitRailFence(sw, Vector3.new(-116, 0.1, 70), Vector3.new(-112, 0.1, 96))
	-- Sparring hurdle bar + fenced pit
	buildSplitRailFence(sw, Vector3.new(-74, 0.1, 102), Vector3.new(-86, 0.1, 102))

	-- 6. Dense Training Yard: 11 Training Dummies, 2 Archery Targets, 3 Military Tents, 2 Watchtowers, Racks & Benches
	local dummySpots = {
		{ Pos = Vector3.new(-82, 0.12, 95), Look = Vector3.new(-82, 0.12, 78), Sh = true, Hm = true },
		{ Pos = Vector3.new(-89, 0.12, 94), Look = Vector3.new(-89, 0.12, 78), Sh = false, Hm = false },
		{ Pos = Vector3.new(-96, 0.12, 97), Look = Vector3.new(-96, 0.12, 80), Sh = true, Hm = false },
		{ Pos = Vector3.new(-74, 0.12, 110), Look = Vector3.new(-66, 0.12, 100), Sh = false, Hm = true },
		{ Pos = Vector3.new(-81, 0.12, 110), Look = Vector3.new(-73, 0.12, 100), Sh = true, Hm = true },
		{ Pos = Vector3.new(-92, 0.12, 106), Look = Vector3.new(-84, 0.12, 96), Sh = false, Hm = false },
		{ Pos = Vector3.new(-98, 0.12, 102), Look = Vector3.new(-90, 0.12, 92), Sh = true, Hm = false },
		{ Pos = Vector3.new(-105, 0.12, 94), Look = Vector3.new(-96, 0.12, 84), Sh = false, Hm = true },
		{ Pos = Vector3.new(-84, 0.12, 114), Look = Vector3.new(-76, 0.12, 102), Sh = true, Hm = false },
		{ Pos = Vector3.new(-92, 0.12, 112), Look = Vector3.new(-84, 0.12, 100), Sh = false, Hm = true },
		{ Pos = Vector3.new(-104, 0.12, 88), Look = Vector3.new(-92, 0.12, 82), Sh = false, Hm = false },
	}
	for i, d in ipairs(dummySpots) do
		buildTrainingDummy(sw, "TrainingDummy_" .. tostring(i), CFrame.lookAt(d.Pos, d.Look), d.Sh, d.Hm)
	end

	-- 2 Archery Targets with embedded arrows + Wooden Benches
	Utils.BuildArcheryTarget(sw, "ArcheryTarget_1", CFrame.lookAt(Vector3.new(-106, 0.12, 92), Vector3.new(-88, 0.12, 92)))
	Utils.BuildArcheryTarget(sw, "ArcheryTarget_2", CFrame.lookAt(Vector3.new(-104, 0.12, 100), Vector3.new(-88, 0.12, 98)))
	for bIdx, bp in ipairs({ Vector3.new(-86, 0.12, 108), Vector3.new(-68, 0.12, 112) }) do
		Utils.CreatePart({ Name = "YardBench_" .. tostring(bIdx), Size = Vector3.new(5.2, 0.4, 1.5), Position = bp + Vector3.new(0, 1.2, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = sw })
		Utils.CreatePart({ Name = "BenchLegL", Size = Vector3.new(0.4, 1.1, 1.2), Position = bp + Vector3.new(-1.8, 0.55, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = sw })
		Utils.CreatePart({ Name = "BenchLegR", Size = Vector3.new(0.4, 1.1, 1.2), Position = bp + Vector3.new(1.8, 0.55, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = sw })
	end

	-- 3 Detailed Olive-Grey Military Tents (all cleanly inside r <= 145)
	buildMilitaryTent(sw, "MilitaryTent_1", CFrame.lookAt(Vector3.new(-114, 0.12, 84), Vector3.new(-92, 0.12, 86)), 10, 12, 7.8)
	buildMilitaryTent(sw, "MilitaryTent_2", CFrame.lookAt(Vector3.new(-98, 0.12, 106), Vector3.new(-82, 0.12, 98)), 9.5, 11.5, 7.6)
	buildMilitaryTent(sw, "MilitaryTent_3", CFrame.lookAt(Vector3.new(-66, 0.12, 118), Vector3.new(-84, 0.12, 102)), 9.5, 11.5, 7.4)

	Utils.BuildWeaponRack(sw, CFrame.lookAt(Vector3.new(-86, 0.12, 88), Vector3.new(-98, 0.12, 104)), 7, 5, false)
	Utils.BuildWeaponRack(sw, CFrame.lookAt(Vector3.new(-98, 0.12, 92), Vector3.new(-86, 0.12, 106)), 7, 5, false)
	buildCampfire(sw, "YardCampfire", Vector3.new(-88, 0.12, 100))
	Utils.BuildTorch(sw, "YardTorch_A", Vector3.new(-78, 0.12, 102), 6.5, P.NeonFire, 32)
	Utils.BuildTorch(sw, "YardTorch_B", Vector3.new(-106, 0.12, 88), 6.5, P.NeonFire, 32)
	Utils.BuildTorch(sw, "YardTorch_C", Vector3.new(-90, 0.12, 110), 6.5, P.NeonFire, 32)

	-- 2 Cross-Braced Timber Watchtowers cleanly inside Yard (r <= 144)
	for idx, wtPos in ipairs({ Vector3.new(-120, 0.12, 72), Vector3.new(-82, 0.12, 118) }) do
		local wtCF = CFrame.lookAt(wtPos, Vector3.new(-86, 0.12, 94))
		Utils.CreatePart({ Name = "TowerDeck_" .. tostring(idx), Size = Vector3.new(8.5, 0.6, 8.5), CFrame = wtCF * CFrame.new(0, 11, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = sw })
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				Utils.CreatePart({ Name = "Post", Size = Vector3.new(0.65, 14.5, 0.65), CFrame = wtCF * CFrame.new(sx * 3.8, 7.25, sz * 3.8), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = sw })
			end
		end
		for _, s in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "WatchBrace", Size = Vector3.new(0.28, 12.2, 0.28), CFrame = wtCF * CFrame.new(0, 5.5, 3.8) * CFrame.Angles(0, 0, math.rad(s * 35)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = sw })
		end
		Utils.CreatePart({ Name = "TowerRail", Size = Vector3.new(8.8, 0.35, 0.35), CFrame = wtCF * CFrame.new(0, 13.8, -3.8), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = sw })
		Utils.BuildLadder(sw, "TowerLadder_" .. tostring(idx), wtCF * CFrame.new(0, 0, -4.2), 11.2, 2.2)
		Utils.BuildTorch(sw, "TowerTorch_" .. tostring(idx), (wtCF * CFrame.new(3.6, 11.3, -3.6)).Position, 3.8, P.NeonFire, 26)
	end

	-- Dense Dark Pine Grove & Grass Tufts framing Training Yard cleanly inside cliffs (r <= 146)
	for i, pt in ipairs({
		{ Vector3.new(-118, 0, 78), 1.25 },
		{ Vector3.new(-110, 0, 94), 1.3 },
		{ Vector3.new(-98, 0, 108), 1.3 },
		{ Vector3.new(-74, 0, 124), 1.2 },
		{ Vector3.new(-56, 0, 126), 1.25 },
		{ Vector3.new(-126, 0, 44), 1.25 },
		{ Vector3.new(-130, 0, 60), 1.15 },
		{ Vector3.new(-124, 0, 72), 1.2 },
		{ Vector3.new(-88, 0, 116), 1.25 },
	}) do
		local position, scale = pt[1] :: Vector3, pt[2] :: number
		Utils.BuildDarkPineTree(sw, "YardPine_" .. tostring(i), position, scale, i * 5)
		Utils.BuildGrassTuftCluster(sw, position + Vector3.new(2.2, 0, 2.2), 1.1, i * 31)
	end

	sw.Parent = lobbyRoot
end

function AltarTrainingBuilder.SpawnStationNPCs(lobbyRoot: Instance)
	local circleCenter = Vector3.new(-82, 0.14, 68)
	local daisCenter = Vector3.new(-112, 0, 52)
	local daisCF = CFrame.lookAt(daisCenter, Vector3.new(circleCenter.X, 0, circleCenter.Z))
	local evoNpcPlinthCF = daisCF * CFrame.new(-7.6, 6.08, 4.8)
	local potNpcPlinthCF = daisCF * CFrame.new(7.6, 6.08, 4.8)
	local evoStandCF = CFrame.lookAt((evoNpcPlinthCF * CFrame.new(0, 1.42, 0)).Position, (daisCF * CFrame.new(-7.2, 7.5, -4.0)).Position)
	local potStandCF = CFrame.lookAt((potNpcPlinthCF * CFrame.new(0, 1.42, 0)).Position, (daisCF * CFrame.new(7.2, 7.5, -4.0)).Position)
	Utils.SpawnStationHeroNPC(lobbyRoot, "NPC_Goku_Hero", "Goku", evoStandCF, 1.22, P.NeonGold)
	Utils.SpawnStationHeroNPC(lobbyRoot, "NPC_Sukuna_Hero", "Sukuna", potStandCF, 1.15, P.NeonMagenta)
end

return AltarTrainingBuilder
