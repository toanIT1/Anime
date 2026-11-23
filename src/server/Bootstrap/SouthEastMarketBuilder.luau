--!strict

local Utils = require(script.Parent.VillageBuildUtils)
local P = Utils.Palette

local SouthEastMarketBuilder = {}

-- Overflowing market stall with striped awning, scalloped front valance, hanging shop sign, packed goods & crates (Image 8)
local function buildMarketStall(
	parent: Instance,
	name: string,
	cf: CFrame,
	colA: Color3,
	colB: Color3,
	lanternColor: Color3?
)
	local m = Instance.new("Model")
	m.Name = name
	local w = 9.4
	local d = 6.2
	local h = 7.4

	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local postH = if sz < 0 then h else (h - 1.2)
			Utils.CreatePart({ Name = "Post", Size = Vector3.new(0.48, postH, 0.48), CFrame = cf * CFrame.new(sx * (w * 0.46), postH * 0.5, sz * (d * 0.46)), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
		end
	end

	-- Display Counter + Shelf Skirt
	Utils.CreatePart({ Name = "CounterTop", Size = Vector3.new(w - 0.5, 0.42, 2.3), CFrame = cf * CFrame.new(0, 2.75, -d * 0.28), Color = P.WoodWarm, Material = Enum.Material.WoodPlanks, Parent = m })
	Utils.CreatePart({ Name = "CounterBase", Size = Vector3.new(w - 0.8, 2.5, 1.95), CFrame = cf * CFrame.new(0, 1.35, -d * 0.28), Color = P.WoodDark, Material = Enum.Material.WoodPlanks, Parent = m })

	-- Striped Sloped Canvas Canopy + Overhanging Front Valance Tabs
	local stripeCount = 5
	local stripeW = (w + 1.0) / stripeCount
	for i = 1, stripeCount do
		local xOff = -(w + 1.0) * 0.5 + (i - 0.5) * stripeW
		local c = if i % 2 == 1 then colA else colB
		Utils.CreatePart({
			Name = "AwningStripe_" .. tostring(i),
			Size = Vector3.new(stripeW + 0.04, 0.24, d + 1.6),
			CFrame = cf * CFrame.new(xOff, h - 0.45, 0) * CFrame.Angles(math.rad(-14), 0, 0),
			Color = c,
			Material = Enum.Material.Fabric,
			Decor = true,
			Parent = m,
		})
		Utils.CreatePart({
			Name = "Valance_" .. tostring(i),
			Size = Vector3.new(stripeW + 0.02, 0.72, 0.16),
			CFrame = cf * CFrame.new(xOff, h - 1.48, -d * 0.5 - 0.7),
			Color = c,
			Material = Enum.Material.Fabric,
			Decor = true,
			Parent = m,
		})
	end

	-- Hanging Wooden Shop Sign beside Left Post
	Utils.CreatePart({ Name = "SignArm", Size = Vector3.new(0.24, 0.24, 1.6), CFrame = cf * CFrame.new(-w * 0.46, h - 1.3, -d * 0.65), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "ShopSignBoard", Size = Vector3.new(0.18, 1.15, 1.55), CFrame = cf * CFrame.new(-w * 0.46, h - 2.15, -d * 0.72), Color = P.WoodWarm, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })

	-- Rich Assortment of Counter Goods: glowing potion bottles, spice crates, cloth bolts, bread loaves
	for i = 1, 6 do
		local gx = -w * 0.36 + (i - 1) * (w * 0.145)
		if i % 3 == 1 then
			-- Crate full of apples/produce
			Utils.CreatePart({ Name = "ProduceBox_" .. tostring(i), Size = Vector3.new(1.15, 0.48, 1.1), CFrame = cf * CFrame.new(gx, 3.22, -d * 0.28), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
			Utils.CreatePart({ Name = "Fruit_" .. tostring(i), Size = Vector3.new(0.75, 0.45, 0.75), CFrame = cf * CFrame.new(gx, 3.48, -d * 0.28), Color = if i == 1 then P.CanvasBurgundy else P.CanvasOchre, Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Ball, Decor = true, Parent = m })
		elseif i % 3 == 2 then
			-- Glowing Alchemy Potion Vials
			local pCol = if i == 2 then P.NeonEmerald else P.NeonAmber
			Utils.CreatePart({ Name = "PotionVial_" .. tostring(i), Size = Vector3.new(0.55, 0.85, 0.55), CFrame = cf * CFrame.new(gx, 3.38, -d * 0.24), Color = pCol, Material = Enum.Material.Glass, Decor = true, Parent = m })
			Utils.CreatePart({ Name = "VialCork_" .. tostring(i), Size = Vector3.new(0.28, 0.24, 0.28), CFrame = cf * CFrame.new(gx, 3.85, -d * 0.24), Color = P.WoodWarm, Material = Enum.Material.Wood, Decor = true, Parent = m })
		else
			-- Rolled Scroll / Cloth Bolt Stack
			Utils.CreateCylinder(m, "ClothBolt_" .. tostring(i), cf * CFrame.new(gx, 3.26, -d * 0.28) * CFrame.Angles(0, 0, math.rad(90)), 0.34, 1.1, colA, Enum.Material.Fabric, false, 0, false)
		end
	end

	-- Side Barrels, Crates & Burlap Grain Sacks
	Utils.BuildCrate(m, cf * CFrame.new(-w * 0.48, 0, -d * 0.62) * CFrame.Angles(0, math.rad(12), 0), 0.78)
	Utils.BuildBarrel(m, (cf * CFrame.new(w * 0.54, 0, -d * 0.45)).Position, 0.88)
	Utils.BuildSack(m, cf * CFrame.new(-w * 0.28, 0, -d * 0.65), P.CanvasCream)

	if lanternColor then
		local lBulb = Utils.CreatePart({ Name = "StallLantern", Size = Vector3.new(0.7, 0.95, 0.7), CFrame = cf * CFrame.new(w * 0.44, h - 1.5, -d * 0.48), Color = lanternColor, Material = Enum.Material.Neon, Decor = true, Parent = m })
		Utils.AddPointLight(lBulb, lanternColor, 1.5, 22, false)
	end

	m.Parent = parent
	return m
end

local function buildWoodenCart(parent: Instance, name: string, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = name
	Utils.CreatePart({ Name = "Bed", Size = Vector3.new(4.8, 0.5, 7.2), CFrame = cf * CFrame.new(0, 1.9, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "SideRail", Size = Vector3.new(0.35, 1.5, 7.2), CFrame = cf * CFrame.new(sx * 2.25, 2.8, 0), Color = P.WoodDark, Material = Enum.Material.WoodPlanks, Parent = m })
		Utils.CreatePart({ Name = "Shaft", Size = Vector3.new(0.32, 0.32, 4.2), CFrame = cf * CFrame.new(sx * 1.3, 1.4, -5.2) * CFrame.Angles(math.rad(12), 0, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
		Utils.CreatePart({ Name = "Wheel", Size = Vector3.new(0.45, 3.2, 3.2), CFrame = cf * CFrame.new(sx * 2.75, 1.6, 0.2), Color = P.WoodDark, Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Parent = m })
	end
	Utils.BuildSack(m, cf * CFrame.new(-0.8, 2.15, 1.2), P.CanvasCream)
	Utils.BuildSack(m, cf * CFrame.new(0.9, 2.15, 0.8), P.CanvasOlive)
	Utils.BuildCrate(m, cf * CFrame.new(0, 2.15, -1.3), 0.85)
	Utils.BuildBarrel(m, (cf * CFrame.new(1.0, 2.15, -1.6)).Position, 0.65)
	m.Parent = parent
end

local function buildFestiveLanternSpan(parent: Instance, name: string, p1: Vector3, p2: Vector3, count: number, seedOffset: number)
	local m = Instance.new("Model")
	m.Name = name
	local colors = { P.NeonAmber, P.NeonEmerald, P.NeonMagenta }
	local prevPt: Vector3? = nil
	for i = 1, count do
		local t = i / (count + 1)
		local sag = -math.sin(t * math.pi) * 2.4
		local pt = p1:Lerp(p2, t) + Vector3.new(0, sag, 0)
		local anchor = if i == 1 then p1 else prevPt
		if anchor then
			Utils.CreatePart({ Name = "Cord_" .. tostring(i), Size = Vector3.new(0.14, 0.14, (pt - anchor).Magnitude + 0.1), CFrame = CFrame.lookAt((anchor + pt) * 0.5, pt), Color = P.IronDark, Material = Enum.Material.Fabric, Decor = true, Parent = m })
		end
		prevPt = pt

		local lCol = colors[((i + seedOffset) % #colors) + 1]
		Utils.CreatePart({ Name = "LanternCap", Size = Vector3.new(1.15, 0.28, 1.15), Position = pt - Vector3.new(0, 0.35, 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "LanternFoot", Size = Vector3.new(0.95, 0.22, 0.95), Position = pt - Vector3.new(0, 1.9, 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
		local lantern = Utils.CreatePart({ Name = "Lantern_" .. tostring(i), Size = Vector3.new(0.95, 1.35, 0.95), Position = pt - Vector3.new(0, 1.15, 0), Color = lCol, Material = Enum.Material.Neon, Decor = true, Parent = m })
		Utils.AddPointLight(lantern, lCol, 1.5, 25, false)
	end
	if prevPt then
		Utils.CreatePart({ Name = "CordEnd", Size = Vector3.new(0.14, 0.14, (p2 - prevPt).Magnitude + 0.1), CFrame = CFrame.lookAt((prevPt + p2) * 0.5, p2), Color = P.IronDark, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	end
	m.Parent = parent
end

-- Seamless SE Fortress Wall Aqueduct & Arched Mossy Sluice Waterfall pouring out of the City Wall
local function buildCliffWaterfall(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "CliffWaterfall"

	-- Forward (-Z) points strictly West from Castle Wall inner face toward SplashPoolWater (122, 68)
	local aqCF = CFrame.lookAt(Vector3.new(146, 0, 64.5), Vector3.new(122, 0, 68))

	-- Ancient Arched Stone Aqueduct Tower & Recessed Dark Sluice Mouth anchored into the SE Fortress Wall face
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "AqueductPier_" .. tostring(side), Size = Vector3.new(4.8, 46, 14), CFrame = aqCF * CFrame.new(side * 6.4, 23, 2.5), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
		Utils.CreatePart({ Name = "AqueductPierTrim_" .. tostring(side), Size = Vector3.new(5.4, 2.2, 14.6), CFrame = aqCF * CFrame.new(side * 6.4, 36, 2.5), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "AqueductButtress_" .. tostring(side), Size = Vector3.new(3.8, 30, 5.2), CFrame = aqCF * CFrame.new(side * 6.4, 15, -5.5), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	end
	Utils.CreatePart({ Name = "AqueductSpillBack", Size = Vector3.new(14, 48, 6), CFrame = aqCF * CFrame.new(0, 24, 3.5), Color = Color3.fromRGB(22, 26, 36), Material = Enum.Material.Slate, Parent = m })
	Utils.CreatePart({ Name = "AqueductArchLintel", Size = Vector3.new(18, 8.5, 13), CFrame = aqCF * CFrame.new(0, 46.5, 2.0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "AqueductKeystone", Size = Vector3.new(4.4, 5.5, 14.0), CFrame = aqCF * CFrame.new(0, 43.0, 1.8), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "AqueductParapet", Size = Vector3.new(19, 3.2, 14), CFrame = aqCF * CFrame.new(0, 52.0, 2.0), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
	for gi = -2, 2 do
		Utils.CreatePart({ Name = "SluiceGrateBar_" .. tostring(gi), Size = Vector3.new(0.45, 7.5, 0.45), CFrame = aqCF * CFrame.new(gi * 1.9, 39.5, -1.6), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end

	-- Stepped Mossy Masonry Spillways projecting West (-Z) down to Splash Pool
	Utils.CreatePart({ Name = "SluiceLipHigh", Size = Vector3.new(10.5, 14, 8.5), CFrame = aqCF * CFrame.new(0, 24, -1.5), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "SluiceLipMid", Size = Vector3.new(11.5, 12, 8.5), CFrame = aqCF * CFrame.new(0, 13, -7.2), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = m })
	Utils.CreatePart({ Name = "SluiceLipLow", Size = Vector3.new(12.0, 7, 8.5), CFrame = aqCF * CFrame.new(0, 4.5, -13.0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })

	local waterDrops = {
		{ Pos = (aqCF * CFrame.new(0, 31.8, -4.9)).Position, Size = Vector3.new(8.6, 15.5, 1.5), Tilt = math.rad(-12) },
		{ Pos = (aqCF * CFrame.new(0, 20.5, -9.6)).Position, Size = Vector3.new(9.2, 14.5, 1.5), Tilt = math.rad(-13) },
		{ Pos = (aqCF * CFrame.new(0, 10.5, -15.2)).Position, Size = Vector3.new(9.8, 12.0, 1.5), Tilt = math.rad(-14) },
		{ Pos = (aqCF * CFrame.new(0, 4.4, -19.8)).Position, Size = Vector3.new(10.4, 8.2, 1.6), Tilt = math.rad(-14) },
	}
	for idx, wd in ipairs(waterDrops) do
		local baseDropCF = CFrame.lookAt(wd.Pos, Vector3.new(122, wd.Pos.Y, 68))
		local sheetCF = baseDropCF * CFrame.Angles(wd.Tilt, 0, 0)
		local sheet = Utils.CreatePart({ Name = "CascadeWater_" .. tostring(idx), Size = wd.Size, CFrame = sheetCF, Color = Color3.fromRGB(52, 152, 236), Material = Enum.Material.Glass, Transparency = 0.16, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "FoamStreak_" .. tostring(idx), Size = Vector3.new(wd.Size.X * 0.42, wd.Size.Y * 0.94, 0.32), CFrame = sheet.CFrame * CFrame.new(0, 0, -0.52), Color = Color3.fromRGB(214, 242, 255), Material = Enum.Material.SmoothPlastic, Transparency = 0.28, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "LipFoam_" .. tostring(idx), Size = Vector3.new(wd.Size.X + 0.5, 0.85, 1.4), CFrame = CFrame.lookAt(wd.Pos + Vector3.new(0, wd.Size.Y * 0.44, 0), Vector3.new(122, wd.Pos.Y + wd.Size.Y * 0.44, 68)), Color = Color3.fromRGB(224, 246, 255), Material = Enum.Material.SmoothPlastic, Transparency = 0.20, Decor = true, Parent = m })

		local mistPt = Utils.CreatePart({ Name = "SplashMist_" .. tostring(idx), Size = Vector3.new(wd.Size.X, 1.0, 2.4), CFrame = baseDropCF * CFrame.new(0, -wd.Size.Y * 0.45, -1.4), Color = Color3.fromRGB(230, 245, 255), Transparency = 1, Decor = true, Parent = m })
		local mist = Instance.new("ParticleEmitter")
		mist.Color = ColorSequence.new(Color3.fromRGB(220, 244, 255))
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 3.8) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		mist.Lifetime = NumberRange.new(0.8, 1.6)
		mist.Rate = 18
		mist.Speed = NumberRange.new(2, 5)
		mist.SpreadAngle = Vector2.new(40, 40)
		mist.Parent = mistPt
	end

	Utils.CreateCylinder(m, "SplashPoolRim", CFrame.new(122, 0.35, 68), 11.5, 0.9, P.StoneMid, Enum.Material.Cobblestone, true)
	Utils.CreateCylinder(m, "SplashPoolWater", CFrame.new(122, 0.54, 68), 9.8, 0.65, Color3.fromRGB(36, 122, 204), Enum.Material.Glass, false, 0.16, false)

	for i, lf in ipairs({
		(aqCF * CFrame.new(-6.4, 28, -2)).Position,
		(aqCF * CFrame.new(6.8, 22, -4)).Position,
		(aqCF * CFrame.new(-6.8, 12, -10)).Position,
		(aqCF * CFrame.new(6.6, 6.2, -14)).Position,
		(aqCF * CFrame.new(0, 38, -0.5)).Position,
	}) do
		Utils.CreatePart({ Name = "AqueductMoss_" .. tostring(i), Size = Vector3.new(3.8, 2.2, 3.8), CFrame = CFrame.new(lf) * CFrame.Angles(math.rad(16), math.rad(i * 35), math.rad(10)), Color = P.VineGreen, Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, Decor = true, Parent = m })
	end

	m.Parent = parent
end

-- Ornate Stepped Stone Relic Shrine Pavilion with Pagoda Finial, Fire Bowls & Offering Urns (Image 8 right)
local function buildRelicShrinePavilion(parent: Instance, centerPos: Vector3, lookAtPos: Vector3)
	local m = Instance.new("Model")
	m.Name = "RelicShrinePavilion"
	local cf = CFrame.lookAt(centerPos, Vector3.new(lookAtPos.X, centerPos.Y, lookAtPos.Z))

	Utils.CreatePart({ Name = "BaseTier1", Size = Vector3.new(18, 2.6, 18), CFrame = cf * CFrame.new(0, 1.3, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "BaseTier2", Size = Vector3.new(15.5, 2.4, 15.5), CFrame = cf * CFrame.new(0, 3.8, 0), Color = P.StoneMid, Material = Enum.Material.Slate, Parent = m })

	local sBot = (cf * CFrame.new(0, 0.2, -13.5)).Position
	local sTop = (cf * CFrame.new(0, 5.0, -7.8)).Position
	Utils.BuildWalkableStairs(m, "ShrineWoodStairs", sBot, sTop, 8.2, P.WoodMid, Enum.Material.WoodPlanks, true)

	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "ColPlinth", Size = Vector3.new(2.4, 1.2, 2.4), CFrame = cf * CFrame.new(sx * 5.2, 5.6, sz * 5.2), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Parent = m })
			Utils.CreatePart({ Name = "Column", Size = Vector3.new(1.5, 9.2, 1.5), CFrame = cf * CFrame.new(sx * 5.2, 10.8, sz * 5.2), Color = P.StoneMid, Material = Enum.Material.Rock, Parent = m })
			Utils.CreatePart({ Name = "ColCapital", Size = Vector3.new(2.3, 0.9, 2.3), CFrame = cf * CFrame.new(sx * 5.2, 15.2, sz * 5.2), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
		end
	end

	Utils.CreatePart({ Name = "Architrave", Size = Vector3.new(14.8, 1.8, 14.8), CFrame = cf * CFrame.new(0, 16.2, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "EaveBannerTrim", Size = Vector3.new(15.2, 0.9, 15.2), CFrame = cf * CFrame.new(0, 15.0, 0), Color = P.CanvasBurgundy, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "GoldTrimStrip", Size = Vector3.new(15.4, 0.28, 15.4), CFrame = cf * CFrame.new(0, 15.5, 0), Color = P.NeonGold, Material = Enum.Material.Metal, Decor = true, Parent = m })

	for k = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(k * 90), 0)
		Utils.CreateWedge({ Name = "PagodaLow_" .. tostring(k), Size = Vector3.new(17.2, 4.2, 8.6), CFrame = cf * CFrame.new(0, 19.0, 0) * rot * CFrame.new(0, 0, -4.3), Color = P.RoofSlate, Material = Enum.Material.Slate, Parent = m })
		Utils.CreateWedge({ Name = "PagodaHigh_" .. tostring(k), Size = Vector3.new(11.6, 3.9, 5.8), CFrame = cf * CFrame.new(0, 22.3, 0) * rot * CFrame.new(0, 0, -2.9), Color = P.RoofTile, Material = Enum.Material.Slate, Parent = m })
	end
	Utils.CreatePart({ Name = "RoofFinial", Size = Vector3.new(1.2, 3.8, 1.2), CFrame = cf * CFrame.new(0, 25.4, 0), Color = P.StoneTrim, Material = Enum.Material.Slate, Parent = m })

	Utils.CreatePart({ Name = "RelicTable", Size = Vector3.new(4.4, 2.2, 3.2), CFrame = cf * CFrame.new(0, 6.1, 0), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Parent = m })
	local relicCore = Utils.CreatePart({ Name = "RelicChest", Size = Vector3.new(2.9, 1.6, 2.1), CFrame = cf * CFrame.new(0, 7.9, 0), Color = Color3.fromRGB(192, 142, 46), Material = Enum.Material.Metal, Parent = m })
	Utils.AddPointLight(relicCore, P.NeonAmber, 1.15, 22, false)

	-- Ceramic Offering Urns & Glowing Corner Fire Bowls
	for _, side in ipairs({ -1, 1 }) do
		local bowlBase = cf * CFrame.new(side * 6.4, 5.0, -6.2)
		Utils.CreateCylinder(m, "FireBowlStand", bowlBase * CFrame.new(0, 0.5, 0), 1.4, 1.0, P.StoneTrim, Enum.Material.Rock, true)
		local bowlFlame = Utils.CreatePart({ Name = "FireBowlGlow", Size = Vector3.new(1.75, 0.95, 1.75), CFrame = bowlBase * CFrame.new(0, 1.15, 0), Color = P.NeonAmber, Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, Decor = true, Parent = m })
		Utils.AddPointLight(bowlFlame, P.NeonAmber, 2.4, 26, false)
		Utils.CreateCylinder(m, "OfferingUrn_" .. tostring(side), cf * CFrame.new(side * 6.6, 5.8, -3.5), 0.78, 1.6, P.BrickAged, Enum.Material.Slate, false, 0, false)
	end

	m.Parent = parent
end

function SouthEastMarketBuilder.Build(lobbyRoot: Instance)
	local se = Instance.new("Model")
	se.Name = "SouthEastMarketplace"

	-- 1. Lower Curved Flagstone Bazaar Street & Raised Timber Market Terraces
	Utils.CreatePart({ Name = "LowerBazaarPad", Size = Vector3.new(66, 0.5, 72), Position = Vector3.new(88, 0, 92), Color = P.CobbleDark, Material = Enum.Material.Cobblestone, Parent = se })
	Utils.BuildCobblePath(se, "CurvedBazaarLane_1", Vector3.new(72, 0, 66), Vector3.new(88, 0, 92), 14, 0.28, false)
	Utils.BuildCobblePath(se, "CurvedBazaarLane_2", Vector3.new(88, 0, 92), Vector3.new(96, 0, 128), 14, 0.28, false)
	Utils.BuildFlagstoneScatter(se, CFrame.new(88, 0.24, 92), 54, 60, 26, 701)

	-- Mid & High Timber Decks on Sturdy Wood Pilings (Image 8 left)
	Utils.CreatePart({ Name = "MarketTerraceMidRock", Size = Vector3.new(44, 6.4, 28), Position = Vector3.new(84, 3.2, 58), Color = P.CliffBasalt, Material = Enum.Material.Rock, Parent = se })
	Utils.CreatePart({ Name = "MarketTerraceMidDeck", Size = Vector3.new(46, 0.5, 30), Position = Vector3.new(84, 6.45, 58), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = se })
	Utils.CreatePart({ Name = "MarketTerraceHighRock", Size = Vector3.new(36, 5.5, 16), Position = Vector3.new(84, 9.2, 48), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = se })
	Utils.CreatePart({ Name = "MarketTerraceHighDeck", Size = Vector3.new(38, 0.5, 17), Position = Vector3.new(84, 12.05, 48), Color = P.WoodWarm, Material = Enum.Material.WoodPlanks, Parent = se })

	Utils.BuildWalkableStairs(se, "MarketStairs_LowToMid", Vector3.new(66, 0.25, 86), Vector3.new(66, 6.7, 72), 9.0, P.WoodMid, Enum.Material.WoodPlanks, true)
	Utils.BuildWalkableStairs(se, "MarketStairs_MidToHigh", Vector3.new(96, 6.7, 64), Vector3.new(96, 12.3, 55), 8.0, P.WoodWarm, Enum.Material.WoodPlanks, true)

	-- 2. 11 Overflowing Colorful Market Stalls across Lower Alley, Mid & Upper Decks (r <= 146, clear of rings)
	buildMarketStall(se, "Stall_Lower1", CFrame.lookAt(Vector3.new(66, 0.25, 108), Vector3.new(84, 0.25, 100)), P.CanvasCream, P.CanvasOlive, P.NeonAmber)
	buildMarketStall(se, "Stall_Lower2", CFrame.lookAt(Vector3.new(72, 0.25, 120), Vector3.new(90, 0.25, 114)), P.CanvasBurgundy, P.CanvasCream, P.NeonEmerald)
	buildMarketStall(se, "Stall_Lower3", CFrame.lookAt(Vector3.new(96, 0.25, 76), Vector3.new(82, 0.25, 86)), P.CanvasTeal, P.CanvasCream, P.NeonMagenta)
	buildMarketStall(se, "Stall_Lower4", CFrame.lookAt(Vector3.new(96, 0.25, 108), Vector3.new(82, 0.25, 102)), P.CanvasOchre, P.CanvasBurgundy, P.NeonAmber)
	buildMarketStall(se, "Stall_Lower5", CFrame.lookAt(Vector3.new(58, 0.25, 92), Vector3.new(76, 0.25, 92)), P.CanvasBurgundy, P.CanvasTeal, P.NeonEmerald)
	buildMarketStall(se, "Stall_Lower6", CFrame.lookAt(Vector3.new(104, 0.25, 98), Vector3.new(88, 0.25, 96)), P.CanvasOlive, P.CanvasCream, P.NeonAmber)
	buildMarketStall(se, "Stall_Lower7", CFrame.lookAt(Vector3.new(80, 0.25, 122), Vector3.new(82, 0.25, 104)), P.CanvasCream, P.CanvasBurgundy, P.NeonMagenta)

	buildMarketStall(se, "Stall_Mid1", CFrame.lookAt(Vector3.new(70, 6.7, 60), Vector3.new(70, 6.7, 78)), P.CanvasOchre, P.CanvasCream, P.NeonAmber)
	buildMarketStall(se, "Stall_Mid2", CFrame.lookAt(Vector3.new(86, 6.7, 63), Vector3.new(86, 6.7, 80)), P.CanvasBurgundy, P.CanvasTeal, P.NeonEmerald)

	buildMarketStall(se, "Stall_High1", CFrame.lookAt(Vector3.new(74, 12.3, 46), Vector3.new(74, 12.3, 66)), P.CanvasOlive, P.CanvasCream, P.NeonAmber)
	buildMarketStall(se, "Stall_High2", CFrame.lookAt(Vector3.new(92, 12.3, 46), Vector3.new(92, 12.3, 66)), P.CanvasBurgundy, P.CanvasOchre, P.NeonMagenta)

	-- 2 Wooden Two-Wheeled Carts + Extra Supply Barrels/Sacks/Wheelbarrow
	buildWoodenCart(se, "SupplyCart_1", CFrame.lookAt(Vector3.new(88, 0.25, 100), Vector3.new(78, 0.25, 86)))
	buildWoodenCart(se, "SupplyCart_2", CFrame.lookAt(Vector3.new(90, 0.25, 114), Vector3.new(80, 0.25, 104)))
	Utils.BuildWheelbarrow(se, CFrame.lookAt(Vector3.new(60, 0.25, 104), Vector3.new(76, 0.25, 96)))

	-- 3. 5 Festive Overhead Catenary String Lines hung with 26 Glowing Multi-Color Lanterns
	buildFestiveLanternSpan(se, "LanternString_1", Vector3.new(62, 14, 72), Vector3.new(104, 14, 72), 6, 0)
	buildFestiveLanternSpan(se, "LanternString_2", Vector3.new(66, 19, 52), Vector3.new(102, 19, 52), 5, 1)
	buildFestiveLanternSpan(se, "LanternString_3", Vector3.new(66, 12, 92), Vector3.new(104, 12, 86), 5, 2)
	buildFestiveLanternSpan(se, "LanternString_4", Vector3.new(72, 12, 116), Vector3.new(102, 12, 110), 5, 1)
	buildFestiveLanternSpan(se, "LanternString_5", Vector3.new(86, 13, 76), Vector3.new(112, 13, 96), 5, 0)

	-- 4. 4-Tier Waterfall + Stepped Stone Relic Shrine Pavilion + Ambient Market Torches
	buildCliffWaterfall(se)
	buildRelicShrinePavilion(se, Vector3.new(114, 0.25, 90), Vector3.new(86, 0.25, 90))
	Utils.BuildTorch(se, "MarketTorch_Stairs", Vector3.new(61, 0.25, 84), 7.2, P.NeonAmber, 32)
	Utils.BuildTorch(se, "MarketTorch_Pool", Vector3.new(116, 0.25, 76), 7.0, P.NeonAmber, 34)
	Utils.BuildTorch(se, "MarketTorch_Lane", Vector3.new(84, 0.25, 108), 7.2, P.NeonAmber, 32)
	local poolGlow = Utils.CreatePart({ Name = "WaterfallGlowLight", Size = Vector3.new(1, 1, 1), Position = Vector3.new(124, 14, 68), Color = Color3.fromRGB(168, 224, 255), Transparency = 1, Decor = true, Parent = se })
	Utils.AddPointLight(poolGlow, Color3.fromRGB(168, 224, 255), 2.4, 50, false)

	se.Parent = lobbyRoot

	-- 5. Cleanly Separated Interactive Store, Index & World Teleport Stations (Single-Line Titles)
	Utils.CreateGlowingGroundRing({ Parent = lobbyRoot, Name = "MarketShopRing", Position = Vector3.new(74, 0.32, 90), Diameter = 9.5, RingColor = P.NeonAmber, Title = "BAZAAR SHOP", ActionText = "Open Shop", StationType = "Store" })
	Utils.CreateGlowingGroundRing({ Parent = lobbyRoot, Name = "RelicShrineIndex", Position = Vector3.new(95, 0.32, 90), Diameter = 9.0, RingColor = P.NeonGold, Title = "RELIC INDEX", ActionText = "Open Index", StationType = "Index" })
	Utils.CreateGlowingGroundRing({ Parent = lobbyRoot, Name = "DragonBallPortal", Position = Vector3.new(54, 0.32, 108), Diameter = 9.5, RingColor = P.NeonEmerald, Title = "WAYSTONE", ActionText = "Open Teleport", StationType = "Teleport", ExtraAttributes = { WorldId = "Lobby", TargetWorldId = "Lobby" } })

	-- 6. Medieval Honor Leaderboards in Lobby.Leaderboards
	local lbFolder = lobbyRoot:FindFirstChild("Leaderboards")
	if not lbFolder then
		local f = Instance.new("Folder")
		f.Name = "Leaderboards"
		f.Parent = lobbyRoot
		lbFolder = f
	end
	local realLbFolder = lbFolder :: Instance

	Utils.CreateMedievalLeaderboardStand(realLbFolder, "TopPower", "TOP SQUAD POWER", Vector3.new(30, 5.8, -44), Vector3.new(0, 5.8, 0), P.NeonGold)
	Utils.CreateMedievalLeaderboardStand(realLbFolder, "TopPlaytime", "TOP PLAYTIME", Vector3.new(42, 5.8, -34), Vector3.new(0, 5.8, 0), P.NeonMagenta)
	Utils.CreateMedievalLeaderboardStand(realLbFolder, "TopTrial", "TOP TRIAL WAVES", Vector3.new(50, 5.8, -22), Vector3.new(0, 5.8, 0), P.NeonCyan)
end

return SouthEastMarketBuilder
