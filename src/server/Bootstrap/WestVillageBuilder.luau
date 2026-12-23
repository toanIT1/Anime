--!strict

local Utils = require(script.Parent.VillageBuildUtils)
local P = Utils.Palette

local WestVillageBuilder = {}

type HouseSpec = {
	Name: string,
	BaseCF: CFrame,
	Width: number,
	Depth: number,
	Floor1H: number,
	Floor2H: number,
	RoofH: number,
	HasBalcony: boolean?,
	HasSmoke: boolean?,
	HasDormer: boolean?,
	HasLadderToBalcony: boolean?,
	WindowColor: Color3?,
	PlasterColor: Color3?,
}

local function addLatticeWindow(parent: Instance, winCF: CFrame, w: number, h: number, glowColor: Color3, castLight: boolean, withShutters: boolean?)
	Utils.CreatePart({ Name = "WinGlow", Size = Vector3.new(w, h, 0.2), CFrame = winCF, Color = glowColor, Material = Enum.Material.Neon, Decor = true, Parent = parent })
	Utils.CreatePart({ Name = "WinBarT", Size = Vector3.new(w + 0.5, 0.28, 0.42), CFrame = winCF * CFrame.new(0, h * 0.5 + 0.08, -0.05), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = parent })
	Utils.CreatePart({ Name = "WinSill", Size = Vector3.new(w + 0.65, 0.34, 0.62), CFrame = winCF * CFrame.new(0, -h * 0.5 - 0.12, -0.14), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = parent })
	Utils.CreatePart({ Name = "MullionV", Size = Vector3.new(0.16, h, 0.32), CFrame = winCF * CFrame.new(0, 0, -0.05), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = parent })
	Utils.CreatePart({ Name = "MullionH", Size = Vector3.new(w, 0.16, 0.32), CFrame = winCF * CFrame.new(0, 0, -0.05), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = parent })

	if withShutters then
		for _, sx in ipairs({ -1, 1 }) do
			Utils.CreatePart({
				Name = "Shutter_" .. tostring(sx),
				Size = Vector3.new(w * 0.42, h, 0.18),
				CFrame = winCF * CFrame.new(sx * (w * 0.68), 0, -0.15) * CFrame.Angles(0, math.rad(sx * -22), 0),
				Color = P.WoodMid,
				Material = Enum.Material.WoodPlanks,
				Decor = true,
				Parent = parent,
			})
		end
	end

	if castLight then
		local l = Utils.CreatePart({ Name = "WinEmitter", Size = Vector3.new(0.3, 0.3, 0.3), CFrame = winCF * CFrame.new(0, 0, -1.2), Color = glowColor, Transparency = 1, Decor = true, Parent = parent })
		Utils.AddPointLight(l, glowColor, 1.4, 24, false)
	end
end

local function buildMedievalHouse(parent: Instance, spec: HouseSpec)
	local m = Instance.new("Model")
	m.Name = spec.Name

	local cf = spec.BaseCF
	local w = spec.Width
	local d = spec.Depth
	local f1 = spec.Floor1H
	local f2 = spec.Floor2H
	local rh = spec.RoofH
	local winCol = spec.WindowColor or Color3.fromRGB(255, 178, 76)
	local plasterCol = spec.PlasterColor or P.PlasterWarm

	-- 1. Beveled Stone Foundation + Aged Brick Lower Masonry
	Utils.CreatePart({ Name = "StoneFoundation", Size = Vector3.new(w + 0.9, 1.3, d + 0.9), CFrame = cf * CFrame.new(0, 0.65, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "LowerMasonry", Size = Vector3.new(w, f1, d), CFrame = cf * CFrame.new(0, 1.0 + f1 * 0.5, 0), Color = P.BrickAged, Material = Enum.Material.Brick, Parent = m })
	-- Stone Corner Quoins
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "CornerPost", Size = Vector3.new(0.75, f1 + f2 + 0.6, 0.75), CFrame = cf * CFrame.new(sx * (w * 0.5 + 0.08), 1.0 + (f1 + f2) * 0.5, sz * (d * 0.5 + 0.08)), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
			for q = 0, 2 do
				Utils.CreatePart({ Name = "Quoin", Size = Vector3.new(1.1, 1.0, 1.1), CFrame = cf * CFrame.new(sx * (w * 0.5), 1.8 + q * 2.2, sz * (d * 0.5)), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
			end
		end
	end

	-- Recessed Plank Front Door + Iron Hinges + Porch Roof Awning (-Z local front)
	Utils.CreatePart({ Name = "Door", Size = Vector3.new(3.2, 5.6, 0.42), CFrame = cf * CFrame.new(-w * 0.14, 3.8, -d * 0.5 - 0.12), Color = P.WoodDark, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, hy in ipairs({ 2.4, 5.1 }) do
		Utils.CreatePart({ Name = "DoorStrap", Size = Vector3.new(2.2, 0.25, 0.14), CFrame = cf * CFrame.new(-w * 0.14, hy, -d * 0.5 - 0.36), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end
	Utils.CreatePart({ Name = "DoorFrameT", Size = Vector3.new(4.0, 0.55, 0.65), CFrame = cf * CFrame.new(-w * 0.14, 6.75, -d * 0.5 - 0.18), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "DoorStoop", Size = Vector3.new(4.8, 0.7, 2.4), CFrame = cf * CFrame.new(-w * 0.14, 0.35, -d * 0.5 - 1.0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	local doorLantern = Utils.CreatePart({ Name = "DoorLantern", Size = Vector3.new(0.6, 0.85, 0.6), CFrame = cf * CFrame.new(-w * 0.14 + 2.3, 6.2, -d * 0.5 - 0.9), Color = P.NeonAmber, Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.AddPointLight(doorLantern, P.NeonAmber, 1.5, 22, false)

	-- 2. Overhanging Half-Timbered Upper Story with Jetty Beam Joists & X-Bracing
	local uw = w + 1.2
	local ud = d + 1.2
	local floor2Base = 1.0 + f1
	Utils.CreatePart({ Name = "UpperStory", Size = Vector3.new(uw, f2, ud), CFrame = cf * CFrame.new(0, floor2Base + f2 * 0.5, 0), Color = plasterCol, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, by in ipairs({ floor2Base + 0.25, floor2Base + f2 - 0.25 }) do
		Utils.CreatePart({ Name = "TimberBelt", Size = Vector3.new(uw + 0.45, 0.68, ud + 0.45), CFrame = cf * CFrame.new(0, by, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	-- Protruding floor-beam jetty ends under upper overhang
	for jx = -1, 1 do
		Utils.CreatePart({ Name = "JettyJoist", Size = Vector3.new(0.5, 0.5, ud + 1.0), CFrame = cf * CFrame.new(jx * (uw * 0.3), floor2Base - 0.1, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	for _, fz in ipairs({ -1, 1 }) do
		for _, sx in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "BraceF", Size = Vector3.new(0.45, f2 * 1.15, 0.3), CFrame = cf * CFrame.new(sx * uw * 0.24, floor2Base + f2 * 0.5, fz * (ud * 0.5 + 0.12)) * CFrame.Angles(0, 0, math.rad(sx * 28)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
		end
	end
	for _, fx in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "MidStudSide", Size = Vector3.new(0.3, f2, 0.5), CFrame = cf * CFrame.new(fx * (uw * 0.5 + 0.12), floor2Base + f2 * 0.5, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end

	-- Glowing Lattice Windows with Wooden Shutters
	addLatticeWindow(m, cf * CFrame.new(w * 0.26, 4.6, -d * 0.5 - 0.14), 2.1, 2.5, winCol, true, true)
	addLatticeWindow(m, cf * CFrame.new(0, floor2Base + f2 * 0.52, -ud * 0.5 - 0.16), 2.5, 2.8, winCol, true, true)
	addLatticeWindow(m, cf * CFrame.new(uw * 0.5 + 0.16, floor2Base + f2 * 0.52, 0) * CFrame.Angles(0, math.rad(-90), 0), 2.4, 2.6, winCol, false, false)
	addLatticeWindow(m, cf * CFrame.new(-uw * 0.5 - 0.16, floor2Base + f2 * 0.52, 0) * CFrame.Angles(0, math.rad(90), 0), 2.4, 2.6, winCol, false, false)

	-- 3. Layered Shingled Dark-Slate Gable Roof + Plaster Gable Ends + Bargeboards + Exposed Rafters + Dormer
	local roofBaseY = floor2Base + f2
	local roofW = uw + 2.5
	local roofD = ud + 2.3
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreateWedge({ Name = if side < 0 then "RoofSlopeL" else "RoofSlopeR", Size = Vector3.new(roofD, rh, roofW * 0.5), CFrame = cf * CFrame.new(side * roofW * 0.25, roofBaseY + rh * 0.5, 0) * CFrame.Angles(0, math.rad(side * -90), 0), Color = P.RoofSlate, Material = Enum.Material.Slate, Parent = m })
		Utils.CreateWedge({ Name = if side < 0 then "GableInfillL" else "GableInfillR", Size = Vector3.new(ud + 0.1, rh - 0.5, uw * 0.5), CFrame = cf * CFrame.new(side * uw * 0.25, roofBaseY + (rh - 0.5) * 0.5, 0) * CFrame.Angles(0, math.rad(side * -90), 0), Color = plasterCol, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
	end
	-- Layered shingle courses & protruding rafter tails under eaves
	for row = 1, 4 do
		local frac = row / 5
		local yOff = roofBaseY + frac * rh
		local xOff = (1 - frac) * (roofW * 0.5)
		for _, side in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = string.format("ShingleTrim_%d_%d", row, side), Size = Vector3.new(0.55, 0.36, roofD + 0.25), CFrame = cf * CFrame.new(side * xOff, yOff, 0), Color = if row % 2 == 0 then P.RoofTile else P.StoneDark, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
		end
	end
	for rz = -2, 2 do
		Utils.CreatePart({ Name = "RafterTail_" .. tostring(rz), Size = Vector3.new(roofW + 0.6, 0.35, 0.35), CFrame = cf * CFrame.new(0, roofBaseY - 0.15, rz * (roofD * 0.2)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end

	local rafterAngle = math.atan2(rh, roofW * 0.5)
	local rafterLen = math.sqrt(rh * rh + (roofW * 0.5) * (roofW * 0.5))
	for _, fz in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "GableKingPost", Size = Vector3.new(0.45, rh - 0.3, 0.35), CFrame = cf * CFrame.new(0, roofBaseY + (rh - 0.3) * 0.5, fz * (ud * 0.5 + 0.12)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
		for _, side in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "Bargeboard", Size = Vector3.new(rafterLen + 0.5, 0.48, 0.42), CFrame = cf * CFrame.new(side * roofW * 0.25, roofBaseY + rh * 0.5, fz * (roofD * 0.5)) * CFrame.Angles(0, 0, side * -rafterAngle), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
		end
	end
	Utils.CreatePart({ Name = "RidgeBeam", Size = Vector3.new(0.95, 0.95, roofD + 0.8), CFrame = cf * CFrame.new(0, roofBaseY + rh + 0.2, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })

	-- Optional Dormer Mini-Gable Window jutting from Roof slope
	if spec.HasDormer then
		local domCF = cf * CFrame.new(roofW * 0.22, roofBaseY + rh * 0.38, 0) * CFrame.Angles(0, math.rad(-90), 0)
		Utils.CreatePart({ Name = "DormerBox", Size = Vector3.new(3.4, 2.8, 3.6), CFrame = domCF, Color = plasterCol, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
		Utils.CreateWedge({ Name = "DormerRoofL", Size = Vector3.new(4.2, 1.6, 2.0), CFrame = domCF * CFrame.new(-1.0, 2.2, 0) * CFrame.Angles(0, math.rad(90), 0), Color = P.RoofSlate, Material = Enum.Material.Slate, Decor = true, Parent = m })
		Utils.CreateWedge({ Name = "DormerRoofR", Size = Vector3.new(4.2, 1.6, 2.0), CFrame = domCF * CFrame.new(1.0, 2.2, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = P.RoofSlate, Material = Enum.Material.Slate, Decor = true, Parent = m })
		addLatticeWindow(m, domCF * CFrame.new(0, 0.1, -1.85), 1.6, 1.7, winCol, false, false)
	end

	-- 4. Tapered Stone/Brick Chimney + Stepped Cap + Rising Smoke
	local chimX = -uw * 0.32
	local chimZ = ud * 0.25
	local chimTopY = roofBaseY + rh + 4.4
	Utils.CreatePart({ Name = "ChimneyShaft", Size = Vector3.new(2.1, chimTopY - 1, 2.1), CFrame = cf * CFrame.new(chimX, (chimTopY + 1) * 0.5, chimZ), Color = P.BrickAged, Material = Enum.Material.Brick, Parent = m })
	Utils.CreatePart({ Name = "ChimneyCollar", Size = Vector3.new(2.55, 0.55, 2.55), CFrame = cf * CFrame.new(chimX, chimTopY - 0.1, chimZ), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "ChimneyCap", Size = Vector3.new(2.85, 0.65, 2.85), CFrame = cf * CFrame.new(chimX, chimTopY + 0.45, chimZ), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = m })
	if spec.HasSmoke ~= false then
		local smokeE = Utils.CreatePart({ Name = "SmokeVent", Size = Vector3.new(1, 0.5, 1), CFrame = cf * CFrame.new(chimX, chimTopY + 1.0, chimZ), Color = P.StoneDark, Transparency = 1, Decor = true, Parent = m })
		Utils.AddSmokeFX(smokeE, 6, 1.35)
	end

	-- 5. Overhanging Wooden Balcony Deck + Railings + Ladder
	if spec.HasBalcony then
		local balD = 4.6
		local balZ = -ud * 0.5 - balD * 0.5
		Utils.CreatePart({ Name = "BalconyDeck", Size = Vector3.new(uw * 0.85, 0.55, balD), CFrame = cf * CFrame.new(0, floor2Base, balZ), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = m })
		for _, sx in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "BalconySupport", Size = Vector3.new(0.55, floor2Base, 0.55), CFrame = cf * CFrame.new(sx * (uw * 0.38), floor2Base * 0.5, -ud * 0.5 - balD + 0.4), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
		end
		Utils.CreatePart({ Name = "BalRailF", Size = Vector3.new(uw * 0.85, 0.32, 0.32), CFrame = cf * CFrame.new(0, floor2Base + 2.6, -ud * 0.5 - balD + 0.25), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
		for bi = -3, 3 do
			Utils.CreatePart({ Name = "BalPost", Size = Vector3.new(0.26, 2.5, 0.26), CFrame = cf * CFrame.new(bi * (uw * 0.11), floor2Base + 1.35, -ud * 0.5 - balD + 0.25), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
		end
		if spec.HasLadderToBalcony then
			Utils.BuildLadder(m, "BalconyLadder", cf * CFrame.new(-uw * 0.24, 0, -ud * 0.5 - balD - 0.15) * CFrame.Angles(math.rad(-10), 0, 0), floor2Base + 0.6, 2.0)
		end
	end

	-- Climbing ivy branch strip on masonry corner
	Utils.CreatePart({ Name = "WallIvy", Size = Vector3.new(2.2, f1 * 0.85, 0.42), CFrame = cf * CFrame.new(w * 0.3, f1 * 0.5 + 0.5, d * 0.5 + 0.18), Color = P.VineGreen, Material = Enum.Material.Grass, Decor = true, Parent = m })

	m.Parent = parent
	return m
end

-- Walkable suspended rope skybridge with hanging cloth rags & lantern (Images 3 & 4)
local function buildRopeSkybridge(parent: Instance, name: string, p1: Vector3, p2: Vector3, width: number)
	local m = Instance.new("Model")
	m.Name = name
	local delta = p2 - p1
	local span = delta.Magnitude
	if span < 2 then
		return
	end
	local dir = delta.Unit
	local right = dir:Cross(Vector3.yAxis).Unit
	local mid = (p1 + p2) * 0.5

	local bridgeCF = CFrame.lookAt(mid, p2)
	Utils.CreatePart({ Name = "BridgeCollisionDeck", Size = Vector3.new(width, 0.45, span), CFrame = bridgeCF, Color = P.WoodDark, Transparency = 1, CanCollide = true, CastShadow = false, Parent = m })

	local plankCount = math.max(9, math.floor(span / 1.75))
	local prevRopeL: Vector3? = nil
	local prevRopeR: Vector3? = nil
	for i = 1, plankCount do
		local t = (i - 0.5) / plankCount
		local sag = -math.sin(t * math.pi) * 1.15
		local pos = p1:Lerp(p2, t) + Vector3.new(0, sag, 0)
		local plankCF = CFrame.lookAt(pos, pos + Vector3.new(dir.X, 0, dir.Z))
		Utils.CreatePart({ Name = "Plank_" .. tostring(i), Size = Vector3.new(width, 0.34, 1.35), CFrame = plankCF, Color = if i % 2 == 0 then P.WoodMid else P.WoodWarm, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })

		local curL = pos - right * (width * 0.5 + 0.1) + Vector3.new(0, 2.55, 0)
		local curR = pos + right * (width * 0.5 + 0.1) + Vector3.new(0, 2.55, 0)
		if prevRopeL and prevRopeR then
			Utils.CreatePart({ Name = "RopeL", Size = Vector3.new(0.2, 0.2, (curL - prevRopeL).Magnitude + 0.1), CFrame = CFrame.lookAt((prevRopeL + curL) * 0.5, curL), Color = P.RopeTan, Material = Enum.Material.Fabric, Decor = true, Parent = m })
			Utils.CreatePart({ Name = "RopeR", Size = Vector3.new(0.2, 0.2, (curR - prevRopeR).Magnitude + 0.1), CFrame = CFrame.lookAt((prevRopeR + curR) * 0.5, curR), Color = P.RopeTan, Material = Enum.Material.Fabric, Decor = true, Parent = m })
		end
		if i % 2 == 1 then
			Utils.CreatePart({ Name = "VertRopeL", Size = Vector3.new(0.14, 2.55, 0.14), Position = curL - Vector3.new(0, 1.25, 0), Color = P.RopeTan, Material = Enum.Material.Fabric, Decor = true, Parent = m })
			Utils.CreatePart({ Name = "VertRopeR", Size = Vector3.new(0.14, 2.55, 0.14), Position = curR - Vector3.new(0, 1.25, 0), Color = P.RopeTan, Material = Enum.Material.Fabric, Decor = true, Parent = m })
		end
		prevRopeL = curL
		prevRopeR = curR
	end

	-- Mid-span hanging lantern underneath bridge
	local hangBulb = Utils.CreatePart({ Name = "BridgeLantern", Size = Vector3.new(0.75, 1.0, 0.75), Position = mid - Vector3.new(0, 2.1, 0), Color = P.NeonAmber, Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.AddPointLight(hangBulb, P.NeonAmber, 1.5, 24, false)

	m.Parent = parent
end

local function buildTimberScaffoldingDock(parent: Instance, name: string, cf: CFrame, width: number, depth: number, height: number)
	local m = Instance.new("Model")
	m.Name = name
	Utils.CreatePart({ Name = "Deck", Size = Vector3.new(width, 0.55, depth), CFrame = cf * CFrame.new(0, height, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "Post", Size = Vector3.new(0.6, height + 2.8, 0.6), CFrame = cf * CFrame.new(sx * (width * 0.45), (height + 2.8) * 0.5, sz * (depth * 0.45)), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
		end
	end
	-- Diagonal timber X-bracing on front face
	for _, s in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "XBrace", Size = Vector3.new(0.28, height * 1.15, 0.28), CFrame = cf * CFrame.new(0, height * 0.5, -depth * 0.45) * CFrame.Angles(0, 0, math.rad(s * 36)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	end
	Utils.CreatePart({ Name = "GuardF", Size = Vector3.new(width, 0.32, 0.32), CFrame = cf * CFrame.new(0, height + 2.6, -depth * 0.45), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
	Utils.BuildLadder(m, "DockLadder", cf * CFrame.new(width * 0.25, 0, -depth * 0.5 - 0.15), height + 0.5, 2.2)
	m.Parent = parent
end

function WestVillageBuilder.Build(lobbyRoot: Instance)
	local village = Instance.new("Model")
	village.Name = "NorthWestMedievalVillage"

	-- 1. 3 Terraced Rocky Cliff Elevations in West/NW (X = -62..-148, Z = -8..-122)
	Utils.CreatePart({ Name = "Terrace1Cobble", Size = Vector3.new(40, 0.5, 56), Position = Vector3.new(-80, 0, -44), Color = P.CobbleDark, Material = Enum.Material.Cobblestone, Parent = village })
	Utils.BuildFlagstoneScatter(village, CFrame.new(-78, 0.25, -44), 34, 48, 22, 301)

	Utils.CreatePart({ Name = "Terrace2Rock", Size = Vector3.new(52, 12, 78), Position = Vector3.new(-112, 6, -64), Color = P.CliffSlate, Material = Enum.Material.Rock, Parent = village })
	Utils.CreatePart({ Name = "Terrace2Cobble", Size = Vector3.new(46, 0.45, 72), Position = Vector3.new(-110, 12.12, -64), Color = P.CobbleMid, Material = Enum.Material.Cobblestone, Parent = village })
	Utils.BuildFlagstoneScatter(village, CFrame.new(-106, 12.35, -64), 38, 62, 24, 302)
	for iz = -94, -34, 14 do
		Utils.BuildCliffMass(village, "T2CliffFace_" .. tostring(iz), CFrame.lookAt(Vector3.new(-86, 0, iz), Vector3.new(-50, 0, iz)), 14, 13, 8, iz + 200)
	end

	Utils.CreatePart({ Name = "Terrace3Rock", Size = Vector3.new(42, 12, 64), Position = Vector3.new(-126, 18, -86), Color = P.CliffBasalt, Material = Enum.Material.Rock, Parent = village })
	Utils.CreatePart({ Name = "Terrace3Cobble", Size = Vector3.new(36, 0.45, 58), Position = Vector3.new(-125, 24.12, -86), Color = P.CobbleDark, Material = Enum.Material.Cobblestone, Parent = village })

	-- Walkable Cobblestone Stairways linking Terraces 1 -> 2 -> 3
	Utils.BuildWalkableStairs(village, "Stairs_T1_to_T2_South", Vector3.new(-74, 0.25, -40), Vector3.new(-92, 12.25, -40), 8.5, P.StoneMid, Enum.Material.Cobblestone, true)
	Utils.BuildWalkableStairs(village, "Stairs_T1_to_T2_North", Vector3.new(-74, 0.25, -72), Vector3.new(-92, 12.25, -72), 8.0, P.StoneMid, Enum.Material.Cobblestone, true)
	Utils.BuildWalkableStairs(village, "Stairs_T2_to_T3", Vector3.new(-94, 12.25, -86), Vector3.new(-110, 24.25, -86), 8.5, P.StoneMid, Enum.Material.Cobblestone, true)

	-- 2. 9 Dense Multi-Story Medieval Houses across all 3 Cliff Elevations (Images 3 & 4)
	buildMedievalHouse(village, { Name = "VillageHouse_LowerSouth", BaseCF = CFrame.lookAt(Vector3.new(-70, 0.2, -16), Vector3.new(-42, 0.2, -32)), Width = 15, Depth = 13, Floor1H = 7.5, Floor2H = 7.5, RoofH = 7.2, HasBalcony = true, HasLadderToBalcony = true, HasDormer = true, HasSmoke = true })
	buildMedievalHouse(village, { Name = "VillageHouse_LowerNorth", BaseCF = CFrame.lookAt(Vector3.new(-68, 0.2, -70), Vector3.new(-40, 0.2, -55)), Width = 14, Depth = 13, Floor1H = 7.2, Floor2H = 7.0, RoofH = 6.8, HasBalcony = true, HasSmoke = true, PlasterColor = P.PlasterDark })
	buildMedievalHouse(village, { Name = "VillageHouse_CourtyardGate", BaseCF = CFrame.lookAt(Vector3.new(-80, 0.2, -55), Vector3.new(-52, 0.2, -46)), Width = 13, Depth = 12, Floor1H = 7.0, Floor2H = 6.8, RoofH = 6.5, HasDormer = true, HasSmoke = true })
	buildMedievalHouse(village, { Name = "VillageHouse_EdgeInn", BaseCF = CFrame.lookAt(Vector3.new(-62, 0.2, -34), Vector3.new(-34, 0.2, -34)), Width = 12, Depth = 11, Floor1H = 6.8, Floor2H = 6.6, RoofH = 6.2, HasBalcony = false, HasSmoke = false, PlasterColor = P.PlasterDark })

	-- Terrace 2 Mid Cliff Houses
	buildMedievalHouse(village, { Name = "VillageHouse_MidSouth", BaseCF = CFrame.lookAt(Vector3.new(-106, 12.2, -34), Vector3.new(-72, 12.2, -38)), Width = 16, Depth = 14, Floor1H = 8.0, Floor2H = 7.8, RoofH = 7.5, HasBalcony = true, HasLadderToBalcony = true, HasDormer = true, HasSmoke = true })
	buildMedievalHouse(village, { Name = "VillageHouse_MidCenter", BaseCF = CFrame.lookAt(Vector3.new(-98, 12.2, -58), Vector3.new(-68, 12.2, -50)), Width = 15, Depth = 14, Floor1H = 7.8, Floor2H = 8.4, RoofH = 7.5, HasBalcony = true, HasSmoke = true, PlasterColor = P.PlasterDark })
	buildMedievalHouse(village, { Name = "VillageHouse_MidNorth", BaseCF = CFrame.lookAt(Vector3.new(-102, 12.2, -104), Vector3.new(-74, 12.2, -88)), Width = 15, Depth = 13, Floor1H = 7.6, Floor2H = 7.8, RoofH = 7.4, HasBalcony = true, HasLadderToBalcony = true, HasDormer = true, HasSmoke = true })

	-- Terrace 3 High Overlook Keeps
	buildMedievalHouse(village, { Name = "VillageManor_HighSouth", BaseCF = CFrame.lookAt(Vector3.new(-128, 24.2, -68), Vector3.new(-80, 24.2, -60)), Width = 17, Depth = 15, Floor1H = 8.5, Floor2H = 9.0, RoofH = 8.2, HasBalcony = true, HasDormer = true, HasSmoke = true })
	buildMedievalHouse(village, { Name = "VillageWatchKeep_HighNorth", BaseCF = CFrame.lookAt(Vector3.new(-126, 24.2, -104), Vector3.new(-80, 24.2, -86)), Width = 16, Depth = 15, Floor1H = 8.5, Floor2H = 9.5, RoofH = 8.5, HasBalcony = true, HasSmoke = true, PlasterColor = P.PlasterDark })

	-- 3. 2 Prominent Suspended Wooden Rope Skybridges spanning cleanly across mid & upper village alleys
	buildRopeSkybridge(village, "VillageSkybridge_Mid", Vector3.new(-95, 21.5, -52), Vector3.new(-103, 21.5, -39), 4.0)
	buildRopeSkybridge(village, "VillageSkybridge_High", Vector3.new(-120, 34.0, -75), Vector3.new(-119, 34.0, -96), 4.2)

	-- 4. Cliff Scaffolding Docks + Wheelbarrows, Firewood, Crates, Barrels, Streetlamps & Banners
	buildTimberScaffoldingDock(village, "VillageScaffDock_1", CFrame.lookAt(Vector3.new(-66, 0.2, -32), Vector3.new(-46, 0.2, -32)), 9, 6, 8)
	buildTimberScaffoldingDock(village, "VillageScaffDock_2", CFrame.lookAt(Vector3.new(-88, 12.2, -62), Vector3.new(-62, 12.2, -62)), 8, 5.5, 7)

	Utils.BuildWheelbarrow(village, CFrame.lookAt(Vector3.new(-66, 0.25, -48), Vector3.new(-52, 0.25, -44)))
	Utils.BuildFirewoodStack(village, CFrame.lookAt(Vector3.new(-74, 0.25, -22), Vector3.new(-54, 0.25, -22)))
	Utils.BuildFirewoodStack(village, CFrame.lookAt(Vector3.new(-92, 12.25, -48), Vector3.new(-72, 12.25, -48)))

	for idx, propPos in ipairs({
		Vector3.new(-74, 0.2, -26),
		Vector3.new(-76, 0.2, -60),
		Vector3.new(-64, 0.2, -45),
		Vector3.new(-95, 12.2, -46),
		Vector3.new(-97, 12.2, -92),
		Vector3.new(-116, 24.2, -84),
	}) do
		Utils.BuildCrate(village, CFrame.new(propPos) * CFrame.Angles(0, math.rad(idx * 25), 0), 0.95)
		Utils.BuildBarrel(village, propPos + Vector3.new(2.6, 0, 1.4), 0.95)
		Utils.BuildBarrel(village, propPos + Vector3.new(2.3, 0, -1.5), 0.85)
		Utils.BuildStreetlamp(village, "VillageLamp_" .. tostring(idx), propPos + Vector3.new(-1.8, 0, 2.2), Vector3.new(1, 0, 0), P.NeonAmber)
	end

	Utils.BuildTatteredBanner(village, CFrame.lookAt(Vector3.new(-90, 22, -58), Vector3.new(-60, 22, -58)), 3.0, 7.2, P.CanvasBurgundy)
	Utils.BuildTatteredBanner(village, CFrame.lookAt(Vector3.new(-118, 34, -104), Vector3.new(-82, 34, -92)), 3.2, 8.0, P.BannerTattered)

	for i, pt in ipairs({
		{ Vector3.new(-134, 0, -24), 1.25 },
		{ Vector3.new(-138, 0, -48), 1.35 },
		{ Vector3.new(-96, 0, -110), 1.25 },
		{ Vector3.new(-82, 0, -104), 1.35 },
	}) do
		local position, scale = pt[1] :: Vector3, pt[2] :: number
		Utils.BuildDarkPineTree(village, "VillagePine_" .. tostring(i), position, scale, i * 7)
		Utils.BuildGrassTuftCluster(village, position + Vector3.new(3, 0, 2), 1.1, i * 19)
	end

	village.Parent = lobbyRoot
end

return WestVillageBuilder
