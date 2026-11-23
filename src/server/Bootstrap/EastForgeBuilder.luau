--!strict

local Utils = require(script.Parent.VillageBuildUtils)
local P = Utils.Palette

local EastForgeBuilder = {}

-- Sculpted horned iron anvil on iron-banded oak stump (Image 7)
local function buildAnvilOnStump(parent: Instance, name: string, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = name
	Utils.CreateCylinder(m, "OakStump", cf * CFrame.new(0, 1.3, 0), 1.48, 2.6, P.WoodDark, Enum.Material.Wood, true)
	Utils.CreateCylinder(m, "StumpBand", cf * CFrame.new(0, 2.2, 0), 1.54, 0.25, P.IronDark, Enum.Material.Metal, false, 0, false)
	Utils.CreatePart({ Name = "AnvilFoot", Size = Vector3.new(2.1, 0.55, 1.45), CFrame = cf * CFrame.new(0, 2.85, 0), Color = P.IronDark, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "AnvilWaist", Size = Vector3.new(1.3, 0.9, 1.0), CFrame = cf * CFrame.new(0, 3.5, 0), Color = P.IronDark, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "AnvilFace", Size = Vector3.new(2.65, 0.78, 1.4), CFrame = cf * CFrame.new(0.2, 4.2, 0), Color = P.SteelMid, Material = Enum.Material.Metal, Parent = m })
	Utils.CreateWedge({ Name = "AnvilHorn", Size = Vector3.new(1.1, 0.68, 1.35), CFrame = cf * CFrame.new(-1.68, 4.24, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), Color = P.SteelMid, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "HotBladeBlank", Size = Vector3.new(1.6, 0.16, 0.35), CFrame = cf * CFrame.new(0.3, 4.66, 0.1) * CFrame.Angles(0, math.rad(22), 0), Color = P.NeonFire, Material = Enum.Material.Neon, Decor = true, Parent = m })
	-- Forging hammer leaning on stump
	Utils.CreatePart({ Name = "AnvilHammer", Size = Vector3.new(0.18, 1.6, 0.18), CFrame = cf * CFrame.new(1.3, 1.8, 0.9) * CFrame.Angles(math.rad(-18), 0, math.rad(-16)), Color = P.WoodWarm, Material = Enum.Material.Wood, Decor = true, Parent = m })
	m.Parent = parent
end

-- Wooden Quenching Barrel filled with steaming dark water beside Hearths
local function buildQuenchingTub(parent: Instance, name: string, pos: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos)
	Utils.CreateCylinder(m, "TubWall", cf * CFrame.new(0, 1.15, 0), 1.45, 2.3, P.WoodDark, Enum.Material.WoodPlanks, true)
	Utils.CreateCylinder(m, "TubBand", cf * CFrame.new(0, 1.9, 0), 1.5, 0.24, P.IronDark, Enum.Material.Metal, false, 0, false)
	Utils.CreateCylinder(m, "WaterTop", cf * CFrame.new(0, 2.15, 0), 1.25, 0.16, Color3.fromRGB(48, 108, 148), Enum.Material.Glass, false, 0.2, false)
	m.Parent = parent
end

-- Hinged Wooden & Leather Blacksmith Bellows beside Left Hearth
local function buildBlacksmithBellows(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "BlacksmithBellows"
	Utils.CreatePart({ Name = "Stand", Size = Vector3.new(2.2, 2.2, 2.2), CFrame = cf * CFrame.new(0, 1.1, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
	Utils.CreateWedge({ Name = "LeatherBag", Size = Vector3.new(2.4, 1.4, 3.0), CFrame = cf * CFrame.new(0, 2.8, 0) * CFrame.Angles(math.rad(-12), 0, 0), Color = P.BannerTattered, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "TopPaddle", Size = Vector3.new(2.5, 0.24, 3.2), CFrame = cf * CFrame.new(0, 3.4, 0) * CFrame.Angles(math.rad(-18), 0, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
	Utils.CreateCylinder(m, "IronNozzle", cf * CFrame.new(0, 2.2, -2.0) * CFrame.Angles(math.rad(90), 0, 0), 0.28, 1.8, P.IronDark, Enum.Material.Metal, false, 0, false)
	m.Parent = parent
end

local function buildWorkbench(parent: Instance, name: string, cf: CFrame, w: number, d: number)
	local m = Instance.new("Model")
	m.Name = name
	Utils.CreatePart({ Name = "Top", Size = Vector3.new(w, 0.45, d), CFrame = cf * CFrame.new(0, 2.8, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "Leg", Size = Vector3.new(0.45, 2.7, 0.45), CFrame = cf * CFrame.new(sx * (w * 0.44), 1.35, sz * (d * 0.42)), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
		end
	end
	Utils.CreatePart({ Name = "Ingot1", Size = Vector3.new(1.0, 0.35, 0.5), CFrame = cf * CFrame.new(-w * 0.25, 3.2, 0.2) * CFrame.Angles(0, math.rad(15), 0), Color = P.SteelMid, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "Ingot2", Size = Vector3.new(1.0, 0.35, 0.5), CFrame = cf * CFrame.new(-w * 0.2, 3.55, 0.15) * CFrame.Angles(0, math.rad(-12), 0), Color = P.NeonGold, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "Ingot3", Size = Vector3.new(0.95, 0.32, 0.48), CFrame = cf * CFrame.new(-w * 0.08, 3.2, -0.35) * CFrame.Angles(0, math.rad(4), 0), Color = P.NeonCyan, Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "HammerHead", Size = Vector3.new(0.95, 0.5, 0.5), CFrame = cf * CFrame.new(w * 0.22, 3.25, -0.1) * CFrame.Angles(0, math.rad(35), 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "HammerHandle", Size = Vector3.new(0.2, 0.2, 1.5), CFrame = cf * CFrame.new(w * 0.28, 3.12, 0.45) * CFrame.Angles(0, math.rad(35), 0), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = m })
	m.Parent = parent
end

-- Large Detailed Master Blacksmith Forging Workbench & Grand Anvil Station at BLACKSMITH
local function buildMasterBlacksmithStation(parent: Instance, cf: CFrame): BasePart
	local m = Instance.new("Model")
	m.Name = "MasterBlacksmithStation"

	-- 1. Beveled Dark-Slate Stone Hearth Apron + Recessed Ember Floor Tray
	Utils.CreatePart({ Name = "StationApronBase", Size = Vector3.new(16.6, 0.42, 8.8), CFrame = cf * CFrame.new(0, 0.21, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "StationApronTrim", Size = Vector3.new(15.6, 0.22, 8.0), CFrame = cf * CFrame.new(0, 0.46, 0), Color = P.StoneMid, Material = Enum.Material.Slate, Decor = true, Parent = m })
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "EmberBorderStrip_" .. tostring(side), Size = Vector3.new(14.4, 0.12, 0.28), CFrame = cf * CFrame.new(0, 0.54, side * 3.85), Color = P.NeonFire, Material = Enum.Material.Neon, Transparency = 0.35, Decor = true, Parent = m })
	end

	-- 2. Heavy Dark-Oak & Iron-Strapped Forging Table (~10.4 studs wide, 4.6 deep, 3.35 tall)
	local tw, td, th = 10.4, 4.6, 3.35
	local topCenterY = 0.52 + th
	Utils.CreatePart({ Name = "TableTopMain", Size = Vector3.new(tw, 0.58, td), CFrame = cf * CFrame.new(0, topCenterY, 0.4), Color = P.WoodDark, Material = Enum.Material.WoodPlanks, Parent = m })
	Utils.CreatePart({ Name = "TableInlay", Size = Vector3.new(tw - 1.2, 0.14, td - 0.9), CFrame = cf * CFrame.new(0, topCenterY + 0.3, 0.4), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
	for _, sz in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "IronEdgeStrapZ_" .. tostring(sz), Size = Vector3.new(tw + 0.18, 0.64, 0.28), CFrame = cf * CFrame.new(0, topCenterY, 0.4 + sz * (td * 0.5)), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end
	for _, sx in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "IronEdgeStrapX_" .. tostring(sx), Size = Vector3.new(0.28, 0.64, td + 0.18), CFrame = cf * CFrame.new(sx * (tw * 0.5), topCenterY, 0.4), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "TablePost", Size = Vector3.new(0.68, th, 0.68), CFrame = cf * CFrame.new(sx * (tw * 0.44), 0.52 + th * 0.5, 0.4 + sz * (td * 0.4)), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = m })
			Utils.CreatePart({ Name = "PostIronFoot", Size = Vector3.new(0.82, 0.55, 0.82), CFrame = cf * CFrame.new(sx * (tw * 0.44), 0.78, 0.4 + sz * (td * 0.4)), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
		end
		for _, s in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "LegBrace_" .. tostring(sx) .. "_" .. tostring(s), Size = Vector3.new(0.26, 3.6, 0.26), CFrame = cf * CFrame.new(sx * (tw * 0.44), 0.52 + th * 0.5, 0.4) * CFrame.Angles(math.rad(s * 36), 0, 0), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = m })
		end
	end
	-- Lower shelf holding raw iron billets
	Utils.CreatePart({ Name = "LowerShelf", Size = Vector3.new(tw - 1.4, 0.28, td - 1.2), CFrame = cf * CFrame.new(0, 1.45, 0.4), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Decor = true, Parent = m })
	for bi = -1, 1 do
		Utils.CreatePart({ Name = "ShelfBillet_" .. tostring(bi), Size = Vector3.new(2.2, 0.45, 0.75), CFrame = cf * CFrame.new(bi * 2.5, 1.82, 0.35) * CFrame.Angles(0, math.rad(bi * 9), 0), Color = P.SteelMid, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end

	-- 3. Glowing White-Orange Half-Forged Greatsword + Hammer + Tongs + Ingots + Weapon Blueprint Scroll
	local benchY = topCenterY + 0.37
	-- Forging Work Cradle
	Utils.CreatePart({ Name = "SwordSaddleL", Size = Vector3.new(0.45, 0.32, 1.2), CFrame = cf * CFrame.new(-1.5, benchY + 0.16, 0.15), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "SwordSaddleR", Size = Vector3.new(0.45, 0.32, 1.2), CFrame = cf * CFrame.new(1.5, benchY + 0.16, -0.25), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	local bladeCF = cf * CFrame.new(0, benchY + 0.36, -0.05) * CFrame.Angles(0, math.rad(8), 0)
	local hotBlade = Utils.CreatePart({ Name = "HalfForgedBladeCore", Size = Vector3.new(4.4, 0.24, 0.92), CFrame = bladeCF * CFrame.new(-0.3, 0, 0), Color = P.NeonFire, Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "WhiteHotBladeTip", Size = Vector3.new(1.8, 0.26, 0.72), CFrame = bladeCF * CFrame.new(-2.45, 0.02, 0), Color = Color3.fromRGB(255, 226, 150), Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "BladeSteelSpine", Size = Vector3.new(4.0, 0.28, 0.24), CFrame = bladeCF * CFrame.new(-0.15, 0.02, 0), Color = P.SteelMid, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "GreatswordGuard", Size = Vector3.new(0.38, 0.34, 1.95), CFrame = bladeCF * CFrame.new(1.95, 0.02, 0), Color = P.NeonGold, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "GreatswordGrip", Size = Vector3.new(1.35, 0.26, 0.34), CFrame = bladeCF * CFrame.new(2.78, 0.02, 0), Color = P.BannerTattered, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	Utils.AddPointLight(hotBlade, P.NeonFire, 3.2, 26, false)
	Utils.AddMagicMotes(hotBlade, P.NeonGold, 10, 0.28, 2.5)

	-- Heavy Forging Hammer & Crossed Blacksmith Tongs
	Utils.CreatePart({ Name = "MasterHammerHead", Size = Vector3.new(1.15, 0.56, 0.56), CFrame = cf * CFrame.new(-2.2, benchY + 0.28, 1.35) * CFrame.Angles(0, math.rad(-26), 0), Color = P.SteelMid, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "MasterHammerHaft", Size = Vector3.new(0.24, 0.22, 1.85), CFrame = cf * CFrame.new(-1.55, benchY + 0.14, 1.85) * CFrame.Angles(0, math.rad(-26), 0), Color = P.WoodWarm, Material = Enum.Material.Wood, Decor = true, Parent = m })
	for _, sAng in ipairs({ -14, 14 }) do
		Utils.CreatePart({ Name = "IronTongs_" .. tostring(sAng), Size = Vector3.new(0.14, 0.12, 2.2), CFrame = cf * CFrame.new(2.6, benchY + 0.1, 1.35) * CFrame.Angles(0, math.rad(sAng + 18), 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end

	-- Stacked Metal Ingots & Unrolled Glowing Weapon Blueprint Scroll
	for row = 0, 2 do
		local stackCol = if row == 2 then P.NeonCyan else (if row == 1 then P.NeonGold else P.SteelMid)
		local stackMat = if row == 2 then Enum.Material.Neon else Enum.Material.Metal
		Utils.CreatePart({ Name = "BenchIngot_" .. tostring(row), Size = Vector3.new(1.15, 0.32, 0.54), CFrame = cf * CFrame.new(-3.8, benchY + 0.16 + row * 0.32, -1.05) * CFrame.Angles(0, math.rad(row * 16 - 10), 0), Color = stackCol, Material = stackMat, Decor = true, Parent = m })
	end
	Utils.CreatePart({ Name = "BlueprintParchment", Size = Vector3.new(2.4, 0.08, 1.7), CFrame = cf * CFrame.new(3.6, benchY + 0.04, 0.85) * CFrame.Angles(0, math.rad(-14), 0), Color = P.CanvasCream, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "BlueprintRune", Size = Vector3.new(1.5, 0.04, 0.45), CFrame = cf * CFrame.new(3.6, benchY + 0.09, 0.85) * CFrame.Angles(0, math.rad(-14), 0), Color = P.NeonCyan, Material = Enum.Material.Neon, Decor = true, Parent = m })
	Utils.CreateCylinder(m, "BlueprintRollL", cf * CFrame.new(2.45, benchY + 0.14, 1.15) * CFrame.Angles(math.rad(90), math.rad(-14), 0), 0.16, 1.8, P.WoodWarm, Enum.Material.Wood, false, 0, false)

	-- 4. Large Integrated Sculpted Horned Grand Anvil cleanly beside Right Table End
	local anvilCF = cf * CFrame.new(-6.6, 0.52, -0.3) * CFrame.Angles(0, math.rad(16), 0)
	Utils.CreateCylinder(m, "GrandAnvilStump", anvilCF * CFrame.new(0, 1.2, 0), 1.65, 2.4, P.WoodDark, Enum.Material.Wood, true)
	Utils.CreateCylinder(m, "GrandAnvilBand", anvilCF * CFrame.new(0, 2.1, 0), 1.72, 0.28, P.IronDark, Enum.Material.Metal, false, 0, false)
	Utils.CreatePart({ Name = "GrandAnvilFoot", Size = Vector3.new(2.6, 0.65, 1.8), CFrame = anvilCF * CFrame.new(0, 2.72, 0), Color = P.IronDark, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "GrandAnvilWaist", Size = Vector3.new(1.6, 1.05, 1.25), CFrame = anvilCF * CFrame.new(0, 3.5, 0), Color = P.IronDark, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "GrandAnvilFace", Size = Vector3.new(3.2, 0.9, 1.75), CFrame = anvilCF * CFrame.new(0.25, 4.35, 0), Color = P.SteelMid, Material = Enum.Material.Metal, Parent = m })
	Utils.CreateWedge({ Name = "GrandAnvilHorn", Size = Vector3.new(1.5, 0.82, 1.65), CFrame = anvilCF * CFrame.new(-2.05, 4.4, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), Color = P.SteelMid, Material = Enum.Material.Metal, Parent = m })

	-- 5. Steaming Water Quench Trough cleanly beside Left Table End
	local troughCF = cf * CFrame.new(6.8, 0.52, -0.3) * CFrame.Angles(0, math.rad(-14), 0)
	Utils.CreatePart({ Name = "TroughBody", Size = Vector3.new(2.5, 2.2, 3.4), CFrame = troughCF * CFrame.new(0, 1.1, 0), Color = P.WoodDark, Material = Enum.Material.WoodPlanks, Parent = m })
	Utils.CreatePart({ Name = "TroughStrap", Size = Vector3.new(2.65, 0.25, 3.55), CFrame = troughCF * CFrame.new(0, 1.9, 0), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	local water = Utils.CreatePart({ Name = "QuenchWater", Size = Vector3.new(2.05, 0.22, 2.9), CFrame = troughCF * CFrame.new(0, 2.15, 0), Color = Color3.fromRGB(58, 138, 188), Material = Enum.Material.Glass, Transparency = 0.2, Decor = true, Parent = m })
	Utils.AddSmokeFX(water, 5, 0.85)

	-- 6. Walk-Up Interactive Trigger Zone attached directly to the Forging Table + Clean Title "BLACKSMITH"
	local trigger = Utils.CreatePart({
		Name = "RingTrigger",
		Size = Vector3.new(13.8, 5.2, 10.6),
		CFrame = cf * CFrame.new(0, 2.6, -1.4),
		Color = P.NeonFire,
		Transparency = 1,
		CanCollide = false,
		CanTouch = true,
		CanQuery = true,
		CastShadow = false,
		Parent = m,
	})
	Utils.AttachFloatingLabel(trigger, "BLACKSMITH", nil, P.NeonFire, Vector3.new(0, 5.2, 1.4), 56)
	Utils.AttachInteractables(trigger, "Open Forge", "BLACKSMITH", {
		IsGroundRing = true,
		StationType = "Forge",
		TriggerRadius = 7.4,
	}, 30)

	m.PrimaryPart = trigger
	m.Parent = parent
	return trigger
end

local function buildOreAndCoalPile(parent: Instance, name: string, pos: Vector3, glowingCyan: boolean)
	local m = Instance.new("Model")
	m.Name = name
	for i = 1, 9 do
		local ang = ((i - 1) / 8) * (math.pi * 2)
		local r = if i == 9 then 0 else (if i % 2 == 0 then 1.65 else 1.2)
		local y = if i == 9 then 1.4 else 0.65
		local col = if glowingCyan and i % 2 == 0 then P.NeonCyan else (if i % 2 == 0 then P.StoneMid else P.IronDark)
		local mat = if glowingCyan and i % 2 == 0 then Enum.Material.Neon else Enum.Material.Rock
		Utils.CreatePart({
			Name = "Chunk_" .. tostring(i),
			Size = Vector3.new(1.65, 1.2, 1.5),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * r, y, math.sin(ang) * r)) * CFrame.Angles(math.rad(i * 19), ang, math.rad(i * 11)),
			Color = col,
			Material = mat,
			Decor = true,
			Parent = m,
		})
	end
	m.Parent = parent
end

function EastForgeBuilder.Build(lobbyRoot: Instance)
	local forge = Instance.new("Model")
	forge.Name = "EastMythicForge"

	-- 1. Finely Tiled Dark-Slate Forge Courtyard extending cleanly to East Castle Wall (75..158, Z=-46..36, top Y=0.35)
	Utils.CreatePart({ Name = "ForgeYardPad", Size = Vector3.new(84, 0.7, 86), Position = Vector3.new(117, 0, -5), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = forge })
	for ix = 0, 11 do
		for iz = 0, 13 do
			local tx = 79 + ix * 5.8
			local tz = -42 + iz * 5.8
			local mod = (ix + iz) % 3
			local col = if mod == 0 then P.CobbleDark elseif mod == 1 then P.StoneMid else P.StoneDark
			Utils.CreatePart({
				Name = string.format("Tile_%d_%d", ix, iz),
				Size = Vector3.new(5.45, 0.14 + (if mod == 0 then 0.03 else 0), 5.45),
				Position = Vector3.new(tx, 0.38, tz),
				Color = col,
				Material = Enum.Material.Slate,
				Decor = true,
				Parent = forge,
			})
		end
	end

	-- Stone Rear Hearth Retaining Apron backing against East Fortress Wall (no mountain cliffs)
	Utils.CreatePart({ Name = "ForgeBackRetainingCurb", Size = Vector3.new(6.5, 2.2, 82), Position = Vector3.new(146, 1.1, -5), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = forge })

	-- 2. LEFT HEARTH: Blazing Orange Brick Hearth, Glowing Coals, Logs, Bellows & Firewood (Z=-31)
	local leftCF = CFrame.lookAt(Vector3.new(134, 0.35, -31), Vector3.new(95, 0.35, -31))
	Utils.CreatePart({ Name = "LeftHearthBed", Size = Vector3.new(12.5, 1.8, 9.0), CFrame = leftCF * CFrame.new(0, 0.9, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = forge })
	Utils.CreatePart({ Name = "LeftFireboxBack", Size = Vector3.new(11.6, 11.5, 3.2), CFrame = leftCF * CFrame.new(0, 7.2, 2.8), Color = P.BrickAged, Material = Enum.Material.Brick, Parent = forge })
	Utils.CreatePart({ Name = "LeftSootThroat", Size = Vector3.new(7.4, 8.6, 1.2), CFrame = leftCF * CFrame.new(0, 6.2, 1.15), Color = Color3.fromRGB(24, 22, 26), Material = Enum.Material.Slate, Decor = true, Parent = forge })
	Utils.CreatePart({ Name = "LeftChimneyMid", Size = Vector3.new(9.2, 11, 6.2), CFrame = leftCF * CFrame.new(0, 18.2, 1.2), Color = P.BrickAged, Material = Enum.Material.Brick, Parent = forge })
	Utils.CreatePart({ Name = "LeftChimneyBand", Size = Vector3.new(9.8, 0.9, 6.8), CFrame = leftCF * CFrame.new(0, 23.6, 1.2), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = forge })
	Utils.CreatePart({ Name = "LeftChimneyTop", Size = Vector3.new(7.2, 12, 5.2), CFrame = leftCF * CFrame.new(0, 29.5, 1.6), Color = P.BrickAged, Material = Enum.Material.Brick, Parent = forge })
	Utils.CreatePart({ Name = "LeftChimneyCrown", Size = Vector3.new(8.2, 1.2, 6.0), CFrame = leftCF * CFrame.new(0, 35.8, 1.6), Color = P.StoneTrim, Material = Enum.Material.Slate, Parent = forge })
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "LeftCheek_" .. tostring(side), Size = Vector3.new(2.4, 10.5, 5.8), CFrame = leftCF * CFrame.new(side * 4.5, 6.8, -0.4), Color = P.BrickAged, Material = Enum.Material.Brick, Parent = forge })
	end
	Utils.CreatePart({ Name = "LeftHearthMantel", Size = Vector3.new(12.4, 2.4, 6.8), CFrame = leftCF * CFrame.new(0, 12.2, 0.2), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = forge })

	-- Burning Logs + 7-Tongue Roaring Orange Flames
	local orangeCoal = Utils.CreatePart({ Name = "OrangeCoalBed", Size = Vector3.new(6.8, 0.9, 4.0), CFrame = leftCF * CFrame.new(0, 2.0, -0.2), Color = P.NeonFire, Material = Enum.Material.Neon, Decor = true, Parent = forge })
	for li = -1, 1 do
		Utils.CreateCylinder(forge, "BurningLog", leftCF * CFrame.new(li * 1.4, 2.4, -0.4) * CFrame.Angles(math.rad(72), math.rad(li * 25), 0), 0.36, 3.6, P.IronDark, Enum.Material.Wood, false, 0, false)
	end
	for ti = -3, 3 do
		local flameH = 4.9 - math.abs(ti) * 0.55
		Utils.CreateWedge({
			Name = "OrangeTongue_" .. tostring(ti),
			Size = Vector3.new(1.1, flameH, 1.3),
			CFrame = leftCF * CFrame.new(ti * 0.85, 2.2 + flameH * 0.45, -0.3) * CFrame.Angles(0, math.rad(ti * 24), math.rad(ti * 8)),
			Color = if ti % 2 == 0 then P.NeonGold else P.NeonFire,
			Material = Enum.Material.Neon,
			Decor = true,
			Parent = forge,
		})
	end
	Utils.AddPointLight(orangeCoal, P.NeonFire, 3.4, 48, false)
	Utils.AddFireFX(orangeCoal, P.NeonFire, P.NeonGold, 30, 1.4)

	buildBlacksmithBellows(forge, leftCF * CFrame.new(-7.6, 0, -2.5) * CFrame.Angles(0, math.rad(28), 0))
	Utils.BuildFirewoodStack(forge, leftCF * CFrame.new(-9.6, 0, 1.5))

	local leftScaffCF = leftCF * CFrame.new(-11.5, 0, 1.2)
	Utils.CreatePart({ Name = "LeftScaffDeck", Size = Vector3.new(8.5, 0.55, 7.2), CFrame = leftScaffCF * CFrame.new(0, 7.2, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = forge })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "Post", Size = Vector3.new(0.55, 8.8, 0.55), CFrame = leftScaffCF * CFrame.new(sx * 3.8, 4.4, sz * 3.2), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = forge })
		end
	end
	Utils.BuildLadder(forge, "LeftScaffLadder", leftScaffCF * CFrame.new(0, 0, -3.7), 7.5, 2.2)

	-- 3. CENTER BLAST FURNACE: Protruding Stone Block Relief + Grate Hearth + Curved Riveted Flue Pipes + X-Braced Scaffolding (Z=-4)
	local midCF = CFrame.lookAt(Vector3.new(135, 0.35, -4), Vector3.new(95, 0.35, -4))
	Utils.CreatePart({ Name = "FurnaceTier1", Size = Vector3.new(15.5, 11, 13.5), CFrame = midCF * CFrame.new(0, 5.5, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = forge })
	Utils.CreatePart({ Name = "FurnaceTier2", Size = Vector3.new(13.0, 10, 11.2), CFrame = midCF * CFrame.new(0, 16, 0.4), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = forge })
	Utils.CreatePart({ Name = "FurnaceTier3", Size = Vector3.new(10.2, 9, 9.0), CFrame = midCF * CFrame.new(0, 25.5, 0.8), Color = P.StoneMid, Material = Enum.Material.Slate, Parent = forge })
	Utils.CreatePart({ Name = "FurnaceRim", Size = Vector3.new(11.4, 1.4, 10.0), CFrame = midCF * CFrame.new(0, 30.2, 0.8), Color = P.StoneTrim, Material = Enum.Material.Slate, Parent = forge })

	-- Staggered Ashlar Stone Corner Relief on Blast Furnace
	for row = 1, 7 do
		local tierW = if row <= 3 then 15.6 elseif row <= 5 then 13.1 else 10.3
		local tierD = if row <= 3 then 13.6 elseif row <= 5 then 11.3 else 9.1
		local tzOff = if row <= 3 then 0 elseif row <= 5 then 0.4 else 0.8
		local ry = 2.0 + (row - 1) * 4.0
		for _, sx in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "FurnaceQuoin", Size = Vector3.new(2.2, 1.8, 2.4), CFrame = midCF * CFrame.new(sx * (tierW * 0.5 - 0.6), ry, tzOff - tierD * 0.5 + 0.6), Color = if row % 2 == 0 then P.StoneTrim else P.CobbleDark, Material = Enum.Material.Cobblestone, Decor = true, Parent = forge })
		end
	end

	-- Recessed Hearth Arch + Vertical Iron Grate Bars
	Utils.CreatePart({ Name = "FurnaceMouthArch", Size = Vector3.new(7.4, 6.4, 1.4), CFrame = midCF * CFrame.new(0, 3.6, -6.55), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Parent = forge })
	Utils.CreatePart({ Name = "FurnaceRecess", Size = Vector3.new(5.4, 4.8, 0.7), CFrame = midCF * CFrame.new(0, 2.9, -6.95), Color = P.IronDark, Material = Enum.Material.Brick, Decor = true, Parent = forge })
	local furnaceGlow = Utils.CreatePart({ Name = "FurnaceEmberMouth", Size = Vector3.new(4.4, 3.8, 0.45), CFrame = midCF * CFrame.new(0, 2.6, -7.15), Color = P.NeonFire, Material = Enum.Material.Neon, Decor = true, Parent = forge })
	for gi = -2, 2 do
		Utils.CreatePart({ Name = "FurnaceGrate_" .. tostring(gi), Size = Vector3.new(0.24, 4.4, 0.3), CFrame = midCF * CFrame.new(gi * 0.95, 2.9, -7.32), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = forge })
	end
	Utils.AddPointLight(furnaceGlow, P.NeonFire, 2.6, 32, false)

	-- Curved Riveted Iron Exhaust Ducts with Bolted Collar Flanges
	Utils.CreateCylinder(forge, "PipeTopVert", midCF * CFrame.new(0, 33.5, 1.2), 2.8, 7, P.IronDark, Enum.Material.Metal, true)
	Utils.CreateCylinder(forge, "PipeTopCollar", midCF * CFrame.new(0, 36.2, 1.2), 3.15, 0.9, P.SteelMid, Enum.Material.Metal, false, 0, false)
	Utils.CreateCylinder(forge, "PipeTopAngled1", midCF * CFrame.new(0, 39.2, 3.2) * CFrame.Angles(math.rad(-32), 0, 0), 2.5, 8.5, P.IronDark, Enum.Material.Metal, true)
	Utils.CreateCylinder(forge, "PipeTopAngled2", midCF * CFrame.new(0, 44.8, 6.8) * CFrame.Angles(math.rad(-14), 0, 0), 2.4, 7.5, P.IronDark, Enum.Material.Metal, true)
	Utils.CreateCylinder(forge, "SidePipeCol", midCF * CFrame.new(7.8, 11.5, 0), 2.3, 23, P.IronDark, Enum.Material.Metal, true)
	Utils.CreateCylinder(forge, "SidePipeCollar1", midCF * CFrame.new(7.8, 6.0, 0), 2.65, 1.0, P.SteelMid, Enum.Material.Metal, false, 0, false)
	Utils.CreateCylinder(forge, "SidePipeCollar2", midCF * CFrame.new(7.8, 15.0, 0), 2.65, 1.0, P.SteelMid, Enum.Material.Metal, false, 0, false)
	Utils.CreateCylinder(forge, "SidePipeElbow", midCF * CFrame.new(6.0, 23.2, 0) * CFrame.Angles(0, 0, math.rad(45)), 2.2, 6.8, P.IronDark, Enum.Material.Metal, true)

	local midScaffCF = midCF * CFrame.new(-11.2, 0, -0.5)
	for _, levelY in ipairs({ 9.5, 19.0 }) do
		Utils.CreatePart({ Name = "FurnaceScaffDeck_" .. tostring(levelY), Size = Vector3.new(7.5, 0.5, 6.5), CFrame = midScaffCF * CFrame.new(0, levelY, 0), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = forge })
	end
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "Post", Size = Vector3.new(0.5, 22, 0.5), CFrame = midScaffCF * CFrame.new(sx * 3.4, 11, sz * 2.8), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = forge })
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "MidScaffX", Size = Vector3.new(0.24, 11, 0.24), CFrame = midScaffCF * CFrame.new(0, 14, -2.8) * CFrame.Angles(0, 0, math.rad(s * 34)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = forge })
	end
	Utils.BuildLadder(forge, "FurnaceLadder", midScaffCF * CFrame.new(-1.8, 0, -3.2), 19.5, 2.2)

	-- 4. RIGHT ARCANE BLUE-FLAME FORGE + OVERHEAD WEAPON DISPLAY LOFT (Z=+24)
	local rightCF = CFrame.lookAt(Vector3.new(134, 0.35, 24), Vector3.new(95, 0.35, 24))
	Utils.CreatePart({ Name = "BlueForgeHearth", Size = Vector3.new(13, 2.4, 9.5), CFrame = rightCF * CFrame.new(0, 1.2, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = forge })
	Utils.CreatePart({ Name = "BlueForgeBack", Size = Vector3.new(12, 8.5, 2.5), CFrame = rightCF * CFrame.new(0, 5.2, 3.6), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = forge })
	Utils.CreateCylinder(forge, "BlueExhaustDuct", rightCF * CFrame.new(0, 6.2, 3.8) * CFrame.Angles(math.rad(-28), 0, 0), 1.9, 6.5, P.IronDark, Enum.Material.Metal, true)

	local blueCoal = Utils.CreatePart({ Name = "BlueSoulCoalBed", Size = Vector3.new(6.8, 0.9, 4.2), CFrame = rightCF * CFrame.new(0, 2.2, -0.3), Color = P.NeonBlueFlame, Material = Enum.Material.Neon, Decor = true, Parent = forge })
	for ti = -3, 3 do
		local flameH = 5.2 - math.abs(ti) * 0.6
		Utils.CreateWedge({
			Name = "BlueFlameTongue_" .. tostring(ti),
			Size = Vector3.new(1.1, flameH, 1.3),
			CFrame = rightCF * CFrame.new(ti * 0.85, 2.4 + flameH * 0.45, -0.3) * CFrame.Angles(0, math.rad(ti * 22), math.rad(ti * -7)),
			Color = if math.abs(ti) <= 1 then P.NeonCyan else P.NeonBlueFlame,
			Material = Enum.Material.Neon,
			Decor = true,
			Parent = forge,
		})
	end
	Utils.AddPointLight(blueCoal, P.NeonBlueFlame, 3.5, 48, false)
	Utils.AddFireFX(blueCoal, P.NeonBlueFlame, P.NeonCyan, 30, 1.4)

	local loftDeckY = 12.0
	Utils.CreatePart({ Name = "WeaponLoftDeck", Size = Vector3.new(16.5, 0.65, 9.5), CFrame = rightCF * CFrame.new(1.0, loftDeckY, 0.5), Color = P.WoodMid, Material = Enum.Material.WoodPlanks, Parent = forge })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "LoftPost", Size = Vector3.new(0.75, loftDeckY + 2.8, 0.75), CFrame = rightCF * CFrame.new(1.0 + sx * 7.6, (loftDeckY + 2.8) * 0.5, 0.5 + sz * 4.2), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = forge })
		end
	end
	Utils.CreatePart({ Name = "LoftFrontBeam", Size = Vector3.new(16.2, 0.5, 0.5), CFrame = rightCF * CFrame.new(1.0, loftDeckY - 2.2, -3.7), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = forge })
	for xk = -6, 6, 3 do
		Utils.CreatePart({ Name = "TrussX_A", Size = Vector3.new(0.28, 3.0, 0.28), CFrame = rightCF * CFrame.new(1.0 + xk, loftDeckY - 1.1, -3.7) * CFrame.Angles(0, 0, math.rad(38)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = forge })
		Utils.CreatePart({ Name = "TrussX_B", Size = Vector3.new(0.28, 3.0, 0.28), CFrame = rightCF * CFrame.new(1.0 + xk, loftDeckY - 1.1, -3.7) * CFrame.Angles(0, 0, math.rad(-38)), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = forge })
	end
	Utils.BuildLadder(forge, "LoftSideLadder", rightCF * CFrame.new(8.2, 0, -4.3), loftDeckY + 0.5, 2.4)
	Utils.BuildWeaponRack(forge, rightCF * CFrame.new(0.5, loftDeckY + 0.35, -3.2), 9.5, 6, true)

	-- 5. Heavy Workshop Clutter: 3 Anvils, 2 Quenching Tubs, 2 Side Workbenches, 4 Weapon Racks, Ore/Coal Piles, Barrels, Crates
	buildAnvilOnStump(forge, "MasterAnvil_Left", CFrame.lookAt(Vector3.new(114, 0.35, -26), Vector3.new(126, 0.35, -28)))
	buildAnvilOnStump(forge, "MasterAnvil_Center", CFrame.lookAt(Vector3.new(109, 0.35, 0), Vector3.new(124, 0.35, -4)))
	buildAnvilOnStump(forge, "MasterAnvil_Right", CFrame.lookAt(Vector3.new(118, 0.35, 11), Vector3.new(126, 0.35, 24)))

	buildQuenchingTub(forge, "QuenchTub_Left", Vector3.new(122, 0.35, -24))
	buildQuenchingTub(forge, "QuenchTub_Right", Vector3.new(124, 0.35, 16))

	buildWorkbench(forge, "Bench_North", CFrame.lookAt(Vector3.new(96, 0.35, -34), Vector3.new(96, 0.35, -16)), 8.5, 4.2)
	buildWorkbench(forge, "Bench_South", CFrame.lookAt(Vector3.new(98, 0.35, 34), Vector3.new(98, 0.35, 14)), 8.5, 4.2)

	Utils.BuildWeaponRack(forge, CFrame.lookAt(Vector3.new(84, 0.35, -32), Vector3.new(104, 0.35, -22)), 7.5, 5, false)
	Utils.BuildWeaponRack(forge, CFrame.lookAt(Vector3.new(88, 0.35, 16), Vector3.new(106, 0.35, 14)), 7.5, 5, true)
	Utils.BuildWeaponRack(forge, CFrame.lookAt(Vector3.new(84, 0.35, 32), Vector3.new(102, 0.35, 24)), 6.8, 4, true)
	Utils.BuildWeaponRack(forge, CFrame.lookAt(Vector3.new(120, 0.35, -39), Vector3.new(112, 0.35, -26)), 6.5, 4, false)

	buildOreAndCoalPile(forge, "CoalPile", Vector3.new(118, 0.35, -14), false)
	buildOreAndCoalPile(forge, "ArcaneOrePile", Vector3.new(118, 0.35, 7), true)

	Utils.BuildBarrel(forge, Vector3.new(124, 0.35, 12), 1.05)
	Utils.BuildBarrel(forge, Vector3.new(84, 0.35, -37), 1.0)
	Utils.BuildCrate(forge, CFrame.new(84, 0.35, 26) * CFrame.Angles(0, math.rad(18), 0), 1.0)
	Utils.BuildWheelbarrow(forge, CFrame.lookAt(Vector3.new(90, 0.35, 3), Vector3.new(112, 0.35, -4)))

	-- Glowing Cyan Runic Stone Dais for Gojo (Endless) right behind UNIT CRAFT
	local gojoDaisPos = Vector3.new(111.5, 0.35, 22.5)
	local gojoCF = CFrame.lookAt(gojoDaisPos, Vector3.new(88, 0.35, 18))
	Utils.CreateCylinder(forge, "GojoDaisBase", CFrame.new(gojoDaisPos + Vector3.new(0, 0.5, 0)), 3.9, 1.0, P.StoneDark, Enum.Material.Cobblestone, true)
	Utils.CreateCylinder(forge, "GojoDaisTop", CFrame.new(gojoDaisPos + Vector3.new(0, 1.4, 0)), 3.1, 0.85, P.StoneMid, Enum.Material.Slate, true)
	for ri = 1, 8 do
		local ang = ((ri - 1) / 8) * (math.pi * 2)
		Utils.CreatePart({
			Name = "GojoDaisRune_" .. tostring(ri),
			Size = Vector3.new(1.2, 0.14, 0.28),
			CFrame = CFrame.new(gojoDaisPos + Vector3.new(math.cos(ang) * 3.15, 1.82, math.sin(ang) * 3.15)) * CFrame.Angles(0, -ang + math.rad(90), 0),
			Color = P.NeonCyan,
			Material = Enum.Material.Neon,
			Decor = true,
			Parent = forge,
		})
	end

	forge.Parent = lobbyRoot

	-- 6. Master BLACKSMITH Forging Table Station + UNIT CRAFT Station + Gojo (Endless) NPC
	buildMasterBlacksmithStation(lobbyRoot, CFrame.lookAt(Vector3.new(95, 0.35, -18), Vector3.new(75, 0.35, -14)))

	Utils.CreateGlowingGroundRing({
		Parent = lobbyRoot,
		Name = "CraftPedestal",
		Position = Vector3.new(102, 0.40, 20),
		Diameter = 9.8,
		RingColor = P.NeonCyan,
		Title = "UNIT CRAFT",
		ActionText = "Open Craft",
		StationType = "Craft",
		ExtraAttributes = { WorldId = "DragonBall" },
	})

	EastForgeBuilder.SpawnStationNPCs(lobbyRoot)
end

function EastForgeBuilder.SpawnStationNPCs(lobbyRoot: Instance)
	local gojoCF = CFrame.lookAt(Vector3.new(111.5, 0.35, 22.5), Vector3.new(88, 0.35, 18))
	Utils.SpawnStationHeroNPC(lobbyRoot, "NPC_Gojo_Endless", "JJK_Gojo_Evo2", gojoCF * CFrame.new(0, 1.82, 0), 1.22, P.NeonCyan)
end

return EastForgeBuilder
