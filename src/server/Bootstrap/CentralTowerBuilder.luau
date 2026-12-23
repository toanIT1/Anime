--!strict

local CollectionService = game:GetService("CollectionService")

local Utils = require(script.Parent.VillageBuildUtils)
local P = Utils.Palette

local CentralTowerBuilder = {}

-- 5-variant geometric rune glyph mounted cleanly on Tower masonry or Halo rings
local function buildRuneGlyph(parent: Instance, name: string, cf: CFrame, scale: number, color: Color3, kind: number)
	local m = Instance.new("Model")
	m.Name = name
	local thick = 0.24 * scale
	local depth = 0.16 * scale
	local stroke = 1.45 * scale

	local function bar(x: number, y: number, w: number, h: number, rotDeg: number)
		Utils.CreatePart({
			Name = "Stroke",
			Size = Vector3.new(w * scale, h * scale, depth),
			CFrame = cf * CFrame.new(x * scale, y * scale, 0) * CFrame.Angles(0, 0, math.rad(rotDeg)),
			Color = color,
			Material = Enum.Material.Neon,
			Decor = true,
			Parent = m,
		})
	end

	local mod = kind % 5
	if mod == 0 then
		bar(0, 0, thick, stroke * 1.4, 0)
		bar(0.35, 0.35, stroke * 0.65, thick, 35)
		bar(-0.35, -0.2, stroke * 0.6, thick, -35)
	elseif mod == 1 then
		bar(-0.32, 0, thick, stroke * 1.35, 0)
		bar(0.32, 0, thick, stroke * 1.35, 0)
		bar(0, 0.45, stroke * 0.8, thick, 25)
		bar(0, -0.25, stroke * 0.8, thick, -25)
	elseif mod == 2 then
		bar(0, 0, thick, stroke * 1.45, 22)
		bar(0, 0, thick, stroke * 1.45, -22)
		bar(0, 0.65, stroke * 0.75, thick, 0)
	elseif mod == 3 then
		bar(-0.3, 0, thick, stroke * 1.35, 0)
		bar(0.15, 0.48, stroke * 0.85, thick, -18)
		bar(0.15, 0.05, stroke * 0.8, thick, 18)
		bar(0.35, -0.35, thick, stroke * 0.7, 0)
	else
		bar(0, 0.55, stroke * 0.9, thick, 0)
		bar(-0.28, 0, thick, stroke * 1.25, 10)
		bar(0.28, -0.1, thick, stroke * 1.15, -12)
		bar(0, -0.58, stroke * 0.85, thick, 0)
	end

	m.Parent = parent
end

-- Sculpted Royal Armored Tower Guard (obsidian-steel & antique gold plate, glowing cyan eye visor, cape, gilded cyan halberd)
local function buildKnightStatue(parent: Instance, name: string, baseCF: CFrame, scale: number, isRoyalEntrance: boolean?)
	local m = Instance.new("Model")
	m.Name = name
	local s = scale
	local royal = isRoyalEntrance ~= false
	local armorDark = if royal then Color3.fromRGB(30, 34, 46) else P.StoneDark
	local armorMid = if royal then Color3.fromRGB(50, 56, 74) else P.StoneMid
	local goldTrim = if royal then Color3.fromRGB(168, 126, 46) else P.StoneTrim
	local capeCol = if royal then Color3.fromRGB(22, 36, 74) else P.StoneDark
	local visorGlow = if royal then P.NeonCyan else Color3.fromRGB(16, 18, 24)

	-- Ornate Obsidian-Slate & Antique-Gold Pedestal
	Utils.CreatePart({ Name = "PlinthLow", Size = Vector3.new(7.4 * s, 1.3 * s, 7.4 * s), CFrame = baseCF * CFrame.new(0, 0.65 * s, 0), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = m })
	Utils.CreatePart({ Name = "PlinthMid", Size = Vector3.new(6.3 * s, 1.0 * s, 6.3 * s), CFrame = baseCF * CFrame.new(0, 1.8 * s, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "PlinthGoldCollar", Size = Vector3.new(6.6 * s, 0.42 * s, 6.6 * s), CFrame = baseCF * CFrame.new(0, 2.48 * s, 0), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
	if royal then
		Utils.CreatePart({ Name = "PedestalRune", Size = Vector3.new(3.6 * s, 0.35 * s, 0.25 * s), CFrame = baseCF * CFrame.new(0, 1.8 * s, -3.2 * s), Color = P.NeonCyan, Material = Enum.Material.Neon, Decor = true, Parent = m })
	end

	local fy = 2.7 * s
	-- Sabatons, Fluted Obsidian-Steel Greaves & Gold Knee Poleyns
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "Sabaton", Size = Vector3.new(1.55 * s, 0.95 * s, 2.2 * s), CFrame = baseCF * CFrame.new(side * 1.12 * s, fy + 0.48 * s, -0.22 * s), Color = armorDark, Material = Enum.Material.Metal, Parent = m })
		Utils.CreatePart({ Name = "Greave", Size = Vector3.new(1.42 * s, 3.65 * s, 1.52 * s), CFrame = baseCF * CFrame.new(side * 1.12 * s, fy + 2.58 * s, 0), Color = armorMid, Material = Enum.Material.Metal, Parent = m })
		Utils.CreatePart({ Name = "Poleyn", Size = Vector3.new(1.58 * s, 0.92 * s, 0.5 * s), CFrame = baseCF * CFrame.new(side * 1.12 * s, fy + 3.05 * s, -0.82 * s), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end

	-- Layered Armored Tassets, Gold Buckle & Royal Belt
	Utils.CreatePart({ Name = "TassetCore", Size = Vector3.new(4.1 * s, 2.25 * s, 2.4 * s), CFrame = baseCF * CFrame.new(0, fy + 4.95 * s, 0), Color = armorDark, Material = Enum.Material.Metal, Parent = m })
	for ti = -1, 1 do
		Utils.CreatePart({ Name = "TassetPlate", Size = Vector3.new(1.12 * s, 2.0 * s, 0.36 * s), CFrame = baseCF * CFrame.new(ti * 1.28 * s, fy + 4.75 * s, -1.24 * s) * CFrame.Angles(math.rad(-8), 0, 0), Color = if ti == 0 then goldTrim else armorMid, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end
	Utils.CreatePart({ Name = "WaistBelt", Size = Vector3.new(4.35 * s, 0.62 * s, 2.6 * s), CFrame = baseCF * CFrame.new(0, fy + 6.02 * s, 0), Color = armorDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "BeltBuckle", Size = Vector3.new(1.1 * s, 0.8 * s, 0.42 * s), CFrame = baseCF * CFrame.new(0, fy + 6.02 * s, -1.34 * s), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })

	-- Contoured Obsidian Cuirass, Gold Chest Crest, Gorget & Flowing Royal Navy-Gold Shoulder Cape
	Utils.CreatePart({ Name = "Cuirass", Size = Vector3.new(4.35 * s, 3.4 * s, 2.55 * s), CFrame = baseCF * CFrame.new(0, fy + 7.82 * s, 0), Color = armorMid, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "BreastPlate", Size = Vector3.new(3.55 * s, 2.3 * s, 0.5 * s), CFrame = baseCF * CFrame.new(0, fy + 8.0 * s, -1.3 * s) * CFrame.Angles(math.rad(-6), 0, 0), Color = armorDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "ChestGoldFiligree", Size = Vector3.new(2.6 * s, 0.45 * s, 0.56 * s), CFrame = baseCF * CFrame.new(0, fy + 8.35 * s, -1.36 * s), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "ChestCrestGem", Size = Vector3.new(0.65 * s, 0.95 * s, 0.6 * s), CFrame = baseCF * CFrame.new(0, fy + 8.35 * s, -1.38 * s), Color = if royal then P.NeonCyan else goldTrim, Material = if royal then Enum.Material.Neon else Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "Gorget", Size = Vector3.new(2.85 * s, 0.8 * s, 2.3 * s), CFrame = baseCF * CFrame.new(0, fy + 9.58 * s, 0), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })

	-- Flowing Royal Cloak + Gold Trim Hem
	Utils.CreatePart({ Name = "RoyalCloak", Size = Vector3.new(4.9 * s, 8.6 * s, 0.72 * s), CFrame = baseCF * CFrame.new(0, fy + 5.2 * s, 1.55 * s) * CFrame.Angles(math.rad(-7), 0, 0), Color = capeCol, Material = Enum.Material.Fabric, Parent = m })
	Utils.CreatePart({ Name = "CloakGoldHem", Size = Vector3.new(5.0 * s, 0.55 * s, 0.78 * s), CFrame = baseCF * CFrame.new(0, fy + 1.0 * s, 2.02 * s) * CFrame.Angles(math.rad(-7), 0, 0), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })

	-- 3-Plate Spiked Gold-Trimmed Pauldrons & Articulated Arms
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "PauldronTop", Size = Vector3.new(2.15 * s, 1.25 * s, 2.65 * s), CFrame = baseCF * CFrame.new(side * 2.75 * s, fy + 9.25 * s, 0) * CFrame.Angles(0, 0, math.rad(side * -16)), Color = armorDark, Material = Enum.Material.Metal, Parent = m })
		Utils.CreatePart({ Name = "PauldronRim", Size = Vector3.new(2.25 * s, 0.35 * s, 2.72 * s), CFrame = baseCF * CFrame.new(side * 2.8 * s, fy + 8.65 * s, 0) * CFrame.Angles(0, 0, math.rad(side * -20)), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "PauldronMid", Size = Vector3.new(1.9 * s, 0.75 * s, 2.4 * s), CFrame = baseCF * CFrame.new(side * 2.85 * s, fy + 8.15 * s, 0) * CFrame.Angles(0, 0, math.rad(side * -24)), Color = armorMid, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end

	-- Outer arm grips tall Halberd shaft; inner arm rests across chest / hilt guard
	Utils.CreatePart({ Name = "InnerUpperArm", Size = Vector3.new(1.28 * s, 2.4 * s, 1.32 * s), CFrame = baseCF * CFrame.new(-2.3 * s, fy + 7.2 * s, -0.3 * s) * CFrame.Angles(math.rad(24), 0, math.rad(-14)), Color = armorMid, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "InnerGauntlet", Size = Vector3.new(1.18 * s, 1.18 * s, 2.1 * s), CFrame = baseCF * CFrame.new(-1.3 * s, fy + 6.0 * s, -1.15 * s) * CFrame.Angles(0, math.rad(28), 0), Color = goldTrim, Material = Enum.Material.Metal, Parent = m })

	Utils.CreatePart({ Name = "OuterUpperArm", Size = Vector3.new(1.3 * s, 2.45 * s, 1.32 * s), CFrame = baseCF * CFrame.new(2.35 * s, fy + 7.35 * s, -0.55 * s) * CFrame.Angles(math.rad(38), 0, math.rad(14)), Color = armorMid, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "OuterGauntlet", Size = Vector3.new(1.22 * s, 1.22 * s, 1.85 * s), CFrame = baseCF * CFrame.new(2.55 * s, fy + 6.65 * s, -1.85 * s), Color = goldTrim, Material = Enum.Material.Metal, Parent = m })

	-- Crested Royal Greathelm + Glowing Cyan Eye Visor
	Utils.CreatePart({ Name = "Helm", Size = Vector3.new(2.3 * s, 2.7 * s, 2.4 * s), CFrame = baseCF * CFrame.new(0, fy + 10.95 * s, 0), Color = armorMid, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "HelmBrow", Size = Vector3.new(2.45 * s, 0.42 * s, 2.52 * s), CFrame = baseCF * CFrame.new(0, fy + 11.45 * s, 0), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
	local eyeBar = Utils.CreatePart({ Name = "VisorEyes", Size = Vector3.new(1.58 * s, 0.28 * s, 0.28 * s), CFrame = baseCF * CFrame.new(0, fy + 11.05 * s, -1.16 * s), Color = visorGlow, Material = if royal then Enum.Material.Neon else Enum.Material.Slate, Decor = true, Parent = m })
	if royal then
		Utils.AddPointLight(eyeBar, P.NeonCyan, 1.4, 16, false)
	end
	Utils.CreatePart({ Name = "VisorV", Size = Vector3.new(0.28 * s, 1.05 * s, 0.28 * s), CFrame = baseCF * CFrame.new(0, fy + 10.55 * s, -1.16 * s), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "HelmCrest", Size = Vector3.new(0.48 * s, 1.25 * s, 2.75 * s), CFrame = baseCF * CFrame.new(0, fy + 12.45 * s, 0.05 * s), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
	if royal then
		Utils.CreateWedge({ Name = "HelmPlume", Size = Vector3.new(0.36 * s, 1.35 * s, 2.4 * s), CFrame = baseCF * CFrame.new(0, fy + 12.95 * s, 0.8 * s), Color = capeCol, Material = Enum.Material.Fabric, Decor = true, Parent = m })
	end

	-- Towering Gilded Halberd / Rune Spear-Axe planted firmly beside pedestal
	local hx = 2.55 * s
	local hz = -1.9 * s
	Utils.CreateCylinder(m, "HalberdShaft", baseCF * CFrame.new(hx, fy + 6.4 * s, hz), 0.22 * s, 12.8 * s, armorDark, Enum.Material.Metal, false, 0, false)
	Utils.CreateCylinder(m, "HalberdCollar", baseCF * CFrame.new(hx, fy + 10.8 * s, hz), 0.34 * s, 0.7 * s, goldTrim, Enum.Material.Metal, false, 0, false)
	Utils.CreatePart({ Name = "HalberdAxeMain", Size = Vector3.new(0.2 * s, 2.8 * s, 1.85 * s), CFrame = baseCF * CFrame.new(hx, fy + 12.1 * s, hz - 0.8 * s), Color = armorMid, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "HalberdRuneEdge", Size = Vector3.new(0.12 * s, 2.55 * s, 0.32 * s), CFrame = baseCF * CFrame.new(hx, fy + 12.1 * s, hz - 1.78 * s), Color = if royal then P.NeonCyan else goldTrim, Material = if royal then Enum.Material.Neon else Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreatePart({ Name = "HalberdSpikeBack", Size = Vector3.new(0.18 * s, 0.7 * s, 1.25 * s), CFrame = baseCF * CFrame.new(hx, fy + 12.1 * s, hz + 0.68 * s), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })
	Utils.CreateWedge({ Name = "HalberdSpearTip", Size = Vector3.new(0.32 * s, 2.1 * s, 0.58 * s), CFrame = baseCF * CFrame.new(hx, fy + 13.95 * s, hz), Color = goldTrim, Material = Enum.Material.Metal, Decor = true, Parent = m })

	m.Parent = parent
end

local function buildTowerTierMasonry(
	parent: Instance,
	name: string,
	centerPos: Vector3,
	radius: number,
	height: number,
	buttressCount: number,
	skipSouthArc: boolean,
	hasArrowSlits: boolean
)
	local m = Instance.new("Model")
	m.Name = name

	-- Solid dark stone cylinder core
	Utils.CreateCylinder(m, "Core", CFrame.new(centerPos + Vector3.new(0, height * 0.5, 0)), radius, height, P.StoneDark, Enum.Material.Slate, true)

	-- Dense staggered hand-laid protruding ashlar stone courses
	local courses = math.max(4, math.floor(height / 3.1))
	local blocksPerRing = math.max(16, math.floor(radius * 1.1))
	local blockH = height / courses - 0.16
	local chord = (2 * math.pi * radius) / blocksPerRing

	for c = 1, courses do
		local y = centerPos.Y + (c - 0.5) * (height / courses)
		local phase = if c % 2 == 0 then (math.pi / blocksPerRing) else 0
		for b = 1, blocksPerRing do
			local theta = ((b - 1) / blocksPerRing) * (math.pi * 2) + phase
			if skipSouthArc and math.sin(theta) > 0.72 and (y - centerPos.Y) < 21 then
				continue
			end
			local protrude = ((b * 5 + c * 3) % 3) * 0.16
			local x = centerPos.X + math.cos(theta) * (radius + 0.12 + protrude)
			local z = centerPos.Z + math.sin(theta) * (radius + 0.12 + protrude)
			local blockCF = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(centerPos.X, y, centerPos.Z))
			local shade = if (b + c) % 3 == 0 then P.StoneMid elseif (b + c) % 3 == 1 then P.CobbleDark else P.StoneDark
			Utils.CreatePart({
				Name = string.format("Brick_%d_%d", c, b),
				Size = Vector3.new(chord * 0.94, blockH, 0.72 + protrude),
				CFrame = blockCF,
				Color = shade,
				Material = Enum.Material.Cobblestone,
				Decor = true,
				Parent = m,
			})
		end
	end

	-- Recessed Gothic Arrow-Slit Windows
	if hasArrowSlits then
		local slitCount = 6
		for i = 1, slitCount do
			local theta = ((i - 1) / slitCount) * (math.pi * 2) + math.rad(30)
			if skipSouthArc and math.sin(theta) > 0.75 then
				continue
			end
			local sx = centerPos.X + math.cos(theta) * (radius + 0.52)
			local sz = centerPos.Z + math.sin(theta) * (radius + 0.52)
			local slitCF = CFrame.lookAt(Vector3.new(sx, centerPos.Y + height * 0.52, sz), Vector3.new(centerPos.X, centerPos.Y + height * 0.52, centerPos.Z))
			Utils.CreatePart({ Name = "SlitFrame", Size = Vector3.new(1.5, 4.6, 0.45), CFrame = slitCF, Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = m })
			Utils.CreatePart({ Name = "SlitVoid", Size = Vector3.new(0.65, 3.8, 0.55), CFrame = slitCF * CFrame.new(0, 0, -0.05), Color = Color3.fromRGB(16, 18, 26), Material = Enum.Material.Slate, Decor = true, Parent = m })
		end
	end

	-- Fluted Stepped Vertical Stone Buttress Ribs
	if buttressCount > 0 then
		for i = 1, buttressCount do
			local theta = ((i - 1) / buttressCount) * (math.pi * 2) + math.rad(22.5)
			if skipSouthArc and math.sin(theta) > 0.85 then
				continue
			end
			local bx = centerPos.X + math.cos(theta) * (radius + 1.55)
			local bz = centerPos.Z + math.sin(theta) * (radius + 1.55)
			local bCF = CFrame.lookAt(Vector3.new(bx, centerPos.Y + height * 0.46, bz), Vector3.new(centerPos.X, centerPos.Y + height * 0.46, centerPos.Z))
			Utils.CreatePart({ Name = "Buttress_" .. tostring(i), Size = Vector3.new(2.9, height * 0.92, 3.8), CFrame = bCF * CFrame.Angles(math.rad(6), 0, 0), Color = P.StoneMid, Material = Enum.Material.Rock, Parent = m })
			Utils.CreatePart({ Name = "ButtressRib_" .. tostring(i), Size = Vector3.new(1.2, height * 0.84, 4.4), CFrame = bCF * CFrame.Angles(math.rad(6), 0, 0), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = m })
		end
	end

	-- Stepped Cornice Ring + Chipped Capstone Blocks crowning tier
	Utils.CreateCylinder(m, "CorniceLower", CFrame.new(centerPos + Vector3.new(0, height - 1.4, 0)), radius + 1.4, 1.8, P.StoneMid, Enum.Material.Cobblestone, true)
	Utils.CreateCylinder(m, "CorniceUpper", CFrame.new(centerPos + Vector3.new(0, height + 0.2, 0)), radius + 2.3, 1.6, P.StoneTrim, Enum.Material.Slate, true)
	local capCount = math.max(12, math.floor(radius * 0.85))
	local capW = (2 * math.pi * (radius + 2.4)) / capCount
	for i = 1, capCount do
		local ang = ((i - 1) / capCount) * (math.pi * 2)
		local p = Vector3.new(centerPos.X + math.cos(ang) * (radius + 2.35), centerPos.Y + height + 0.95, centerPos.Z + math.sin(ang) * (radius + 2.35))
		Utils.CreatePart({
			Name = "Capstone_" .. tostring(i),
			Size = Vector3.new(capW * 0.84, 0.72, 1.55),
			CFrame = CFrame.lookAt(p, Vector3.new(centerPos.X, p.Y, centerPos.Z)),
			Color = if i % 2 == 0 then P.StoneTrim else P.StoneMid,
			Material = Enum.Material.Cobblestone,
			Decor = true,
			Parent = m,
		})
	end

	m.Parent = parent
end

local function buildTowerVines(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "ClimbingVines"

	-- 4 helical thorny vines wrapping up Tiers 1..3
	local starts = { math.rad(135), math.rad(250), math.rad(15), math.rad(310) }
	for vineIdx, startAngle in ipairs(starts) do
		local steps = 32
		for i = 1, steps do
			local t = (i - 1) / (steps - 1)
			local y = 3.2 + t * 79
			local r = if y < 28 then 23.6 elseif y < 56 then 20.6 else 17.6
			local theta = startAngle + t * math.rad(235)
			local pos = Vector3.new(math.cos(theta) * r, y, math.sin(theta) * r)
			local tangent = Vector3.new(-math.sin(theta), 0.72, math.cos(theta)).Unit
			local vinePart = Utils.CreatePart({
				Name = string.format("Vine_%d_%d", vineIdx, i),
				Size = Vector3.new(1.35 - t * 0.45, 1.35 - t * 0.45, 3.8),
				CFrame = CFrame.lookAt(pos, pos + tangent),
				Color = if i % 2 == 0 then P.VineGreen else P.MossDark,
				Material = Enum.Material.Grass,
				Decor = true,
				Parent = m,
			})
			if i % 3 == 0 then
				Utils.CreateWedge({
					Name = "Thorn",
					Size = Vector3.new(0.65, 2.0, 1.25),
					CFrame = vinePart.CFrame * CFrame.new(0, 0.88, 0) * CFrame.Angles(math.rad(-25), 0, 0),
					Color = P.VineGreen,
					Material = Enum.Material.Grass,
					Decor = true,
					Parent = m,
				})
			end
			if i % 4 == 0 then
				Utils.CreatePart({
					Name = "VineLeaf",
					Size = Vector3.new(2.2, 0.45, 1.8),
					CFrame = vinePart.CFrame * CFrame.new((if i % 8 == 0 then 0.9 else -0.9), 0.3, 0) * CFrame.Angles(0, math.rad(i * 15), math.rad(22)),
					Color = P.MossDark,
					Material = Enum.Material.Grass,
					Decor = true,
					Parent = m,
				})
			end
		end
	end

	-- Tapered organic mossy leaf overhangs draping down over tier ledges
	local drapeAngles = { math.rad(68), math.rad(115), math.rad(210), math.rad(310), math.rad(45), math.rad(165) }
	for idx, ang in ipairs(drapeAngles) do
		local tierY = if idx % 2 == 0 then 56.8 else 28.8
		local rad = if idx % 2 == 0 then 21.6 else 24.6
		local dPos = Vector3.new(math.cos(ang) * rad, tierY, math.sin(ang) * rad)
		local cf = CFrame.lookAt(dPos, Vector3.new(0, tierY, 0))
		for s = -2, 2 do
			local dropLen = 2.6 + (3 - math.abs(s)) * 1.55 + ((s + idx) % 2) * 0.9
			Utils.CreatePart({
				Name = string.format("MossCap_%d_%d", idx, s),
				Size = Vector3.new(1.45, 0.75, 1.9),
				CFrame = cf * CFrame.new(s * 1.15, 0.25, -0.35),
				Color = if (s + idx) % 2 == 0 then P.VineGreen else P.MossDark,
				Material = Enum.Material.Grass,
				Decor = true,
				Parent = m,
			})
			Utils.CreateWedge({
				Name = string.format("MossStrand_%d_%d", idx, s),
				Size = Vector3.new(1.1, dropLen, 0.78),
				CFrame = cf * CFrame.new(s * 1.15, -dropLen * 0.5, -0.25) * CFrame.Angles(math.rad(180), 0, 0),
				Color = if s % 2 == 0 then P.MossDark else P.VineGreen,
				Material = Enum.Material.Grass,
				Decor = true,
				Parent = m,
			})
		end
	end

	m.Parent = parent
end

-- Dual-layer floating tilted Neon Cyan rune halo ring (outer frame + inner energy rail + 22 rune glyphs)
local function buildGlowingHaloRing(
	parent: Instance,
	name: string,
	centerPos: Vector3,
	radius: number,
	tiltEuler: Vector3,
	spinSpeed: number
)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("IsTowerHaloRing", true)
	m:SetAttribute("SpinSpeed", spinSpeed)
	CollectionService:AddTag(m, "TowerHaloRing")

	local hub = Utils.CreatePart({
		Name = "HaloPivot",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(centerPos) * CFrame.Angles(tiltEuler.X, tiltEuler.Y, tiltEuler.Z),
		Color = P.NeonCyan,
		Transparency = 1,
		Decor = true,
		Parent = m,
	})
	m.PrimaryPart = hub

	local baseCF = hub.CFrame
	local segs = 36
	local segLen = 2 * radius * math.sin(math.pi / segs) + 0.25
	local innerR = radius * 0.88
	local innerSegLen = 2 * innerR * math.sin(math.pi / segs) + 0.2

	for i = 1, segs do
		local ang = ((i - 1) / segs) * (math.pi * 2)
		local nextAng = ang + 0.1
		local worldPos = baseCF:PointToWorldSpace(Vector3.new(math.cos(ang) * radius, 0, math.sin(ang) * radius))
		local worldNext = baseCF:PointToWorldSpace(Vector3.new(math.cos(nextAng) * radius, 0, math.sin(nextAng) * radius))
		local upVec = baseCF.UpVector
		local ringCF = CFrame.lookAt(worldPos, worldNext, upVec)

		Utils.CreatePart({ Name = "Frame_" .. tostring(i), Size = Vector3.new(1.5, 0.72, segLen), CFrame = ringCF, Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "CyanBand_" .. tostring(i), Size = Vector3.new(0.8, 1.1, segLen), CFrame = ringCF, Color = P.NeonCyan, Material = Enum.Material.Neon, Decor = true, Parent = m })

		-- Inner glowing translucent cyan rail
		local inPos = baseCF:PointToWorldSpace(Vector3.new(math.cos(ang) * innerR, 0, math.sin(ang) * innerR))
		local inNext = baseCF:PointToWorldSpace(Vector3.new(math.cos(nextAng) * innerR, 0, math.sin(nextAng) * innerR))
		Utils.CreatePart({
			Name = "InnerOrbit_" .. tostring(i),
			Size = Vector3.new(0.32, 0.35, innerSegLen),
			CFrame = CFrame.lookAt(inPos, inNext, upVec),
			Color = Color3.fromRGB(168, 250, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.28,
			Decor = true,
			Parent = m,
		})

		-- 22+ floating rune glyphs arrayed cleanly around the halo perimeter
		if i % 3 ~= 0 then
			local faceOutCF = CFrame.lookAt(worldPos + (worldPos - centerPos).Unit * 0.92, worldPos + (worldPos - centerPos).Unit * 3, upVec)
			buildRuneGlyph(m, "HaloRune_" .. tostring(i), faceOutCF, 1.25, P.NeonCyan, i)
		end
	end

	m.Parent = parent
end

local function buildSouthSpawnGateAndRoad(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "SouthRoadAndGate"

	-- Straight hand-laid flagstone Main Avenue from South Gate (Z=154) straight to Plaza edge (Z=52)
	Utils.BuildCobblePath(m, "SouthMainAvenue", Vector3.new(0, 0, 52), Vector3.new(0, 0, 156), 22, 0.25, true)

	-- Bollard + sagging iron chain barriers flanking avenue entrance to Plaza
	Utils.BuildBollardChainRow(m, "AvenueChainL", Vector3.new(-12.2, 0.2, 56), Vector3.new(-12.2, 0.2, 86), 5)
	Utils.BuildBollardChainRow(m, "AvenueChainR", Vector3.new(12.2, 0.2, 56), Vector3.new(12.2, 0.2, 86), 5)

	-- Streetlamp pairs + mossy grass tufts along South Main Avenue curbs
	for idx, zPos in ipairs({ 64, 88, 112, 136 }) do
		Utils.BuildStreetlamp(m, "LampL_" .. tostring(idx), Vector3.new(-12.8, 0.25, zPos), Vector3.new(1, 0, 0), P.NeonAmber)
		Utils.BuildStreetlamp(m, "LampR_" .. tostring(idx), Vector3.new(12.8, 0.25, zPos), Vector3.new(-1, 0, 0), P.NeonAmber)
		Utils.BuildGrassTuftCluster(m, Vector3.new(-14.2, 0, zPos + 6), 1.0, idx * 17)
		Utils.BuildGrassTuftCluster(m, Vector3.new(14.2, 0, zPos + 6), 1.0, idx * 19 + 3)
	end

	-- Directional Village Signposts at Plaza Fork (South-West & South-East)
	Utils.BuildDirectionalSignpost(m, "Signpost_West", Vector3.new(-15.5, 0.2, 58), Vector3.new(0, 0.2, 95), {
		{ Yaw = -35, Height = 6.8, Col = P.WoodWarm },
		{ Yaw = 35, Height = 5.4, Col = P.CanvasBurgundy },
	})
	Utils.BuildDirectionalSignpost(m, "Signpost_East", Vector3.new(15.5, 0.2, 58), Vector3.new(0, 0.2, 95), {
		{ Yaw = 145, Height = 6.8, Col = P.WoodWarm },
		{ Yaw = -145, Height = 5.4, Col = P.CanvasTeal },
	})

	-- Grand Carved Dark-Stone South Spawn Gate at Z = 152
	for _, side in ipairs({ -1, 1 }) do
		local gx = side * 15.8
		Utils.CreatePart({ Name = "GateBase", Size = Vector3.new(10.5, 18, 12.5), Position = Vector3.new(gx, 9, 152), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = m })
		Utils.CreatePart({ Name = "GateUpper", Size = Vector3.new(8.8, 14, 10.8), Position = Vector3.new(gx, 25, 152), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
		Utils.CreatePart({ Name = "GateCornice", Size = Vector3.new(10.2, 1.8, 12.2), Position = Vector3.new(gx, 32.5, 152), Color = P.StoneTrim, Material = Enum.Material.Slate, Parent = m })
		-- Arrow slits on Gatehouse front
		Utils.CreatePart({ Name = "GateSlit", Size = Vector3.new(0.8, 4.2, 0.6), Position = Vector3.new(gx, 25, 146.4), Color = P.IronDark, Material = Enum.Material.Slate, Decor = true, Parent = m })
		for k = 0, 3 do
			local rot = CFrame.Angles(0, math.rad(k * 90), 0)
			Utils.CreateWedge({ Name = "GateTurret", Size = Vector3.new(6.8, 8.0, 5.0), CFrame = CFrame.new(gx, 37.4, 152) * rot * CFrame.new(0, 0, -2.5), Color = P.RoofSlate, Material = Enum.Material.Slate, Parent = m })
		end
		-- Gate Brazier Plinth + Flame Torch + Banner
		Utils.CreatePart({ Name = "BrazierPlinth", Size = Vector3.new(3.2, 3.2, 3.2), Position = Vector3.new(gx - side * 4.5, 1.6, 144.8), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
		Utils.BuildTorch(m, "GateTorch_" .. tostring(side), Vector3.new(gx - side * 4.5, 3.2, 144.8), 6.2, P.NeonFire, 34)
		Utils.BuildTatteredBanner(m, CFrame.lookAt(Vector3.new(gx - side * 5.2, 22.5, 146.8), Vector3.new(gx, 22.5, 120)), 3.2, 9.0, P.CanvasBurgundy)
	end

	-- Archway Bridge, Beveled Keystone Voussoirs & Raised Iron Portcullis
	Utils.CreatePart({ Name = "GateBridge", Size = Vector3.new(26, 6.8, 10.5), Position = Vector3.new(0, 22.2, 152), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "GateCrenel", Size = Vector3.new(28, 2.2, 11.4), Position = Vector3.new(0, 26.6, 152), Color = P.StoneTrim, Material = Enum.Material.Slate, Parent = m })
	-- Keystone & Arch Blocks across Gatehouse opening
	for g = -3, 3 do
		Utils.CreatePart({
			Name = "GateArchStone_" .. tostring(g),
			Size = Vector3.new(3.2, if g == 0 then 3.2 else 2.2, 11.0),
			Position = Vector3.new(g * 3.1, 18.6 + (if g == 0 then 0.6 else 0), 152),
			Color = if g == 0 then P.StoneTrim else P.StoneDark,
			Material = Enum.Material.Cobblestone,
			Decor = true,
			Parent = m,
		})
	end
	-- Portcullis Lattice Bars & Spikes (Grand South Gatehouse Tunnel)
	Utils.CreatePart({ Name = "PortcullisCross", Size = Vector3.new(21, 0.55, 0.55), Position = Vector3.new(0, 17.5, 151.5), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	for i = -5, 5 do
		Utils.CreatePart({ Name = "PortcullisSpike", Size = Vector3.new(0.45, 5.4, 0.45), Position = Vector3.new(i * 1.95, 16.4, 151.5), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = m })
	end

	-- Extended Fortified Barbican Tunnel & Sealed Outer Gate (no mountain chunks)
	Utils.CreatePart({ Name = "GateRoadExtend", Size = Vector3.new(24, 0.5, 22), Position = Vector3.new(0, 0.12, 165), Color = P.CobbleDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "OuterGateVault", Size = Vector3.new(28, 12, 18), Position = Vector3.new(0, 26, 164), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = m })
	Utils.CreatePart({ Name = "OuterGateCrown", Size = Vector3.new(30, 3.0, 19), Position = Vector3.new(0, 33.2, 164), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Parent = m })
	for bx = -12, 12, 6 do
		Utils.CreatePart({ Name = "GatehouseMerlon_" .. tostring(bx), Size = Vector3.new(3.2, 4.2, 2.4), Position = Vector3.new(bx, 36.8, 155.5), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
	end
	Utils.CreatePart({ Name = "OuterGateDoors", Size = Vector3.new(22, 20, 2.2), Position = Vector3.new(0, 10, 173), Color = P.IronDark, Material = Enum.Material.Metal, Parent = m })
	Utils.CreatePart({ Name = "GateArchSealLeft", Size = Vector3.new(4, 21, 18), Position = Vector3.new(-13, 10.5, 164), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "GateArchSealRight", Size = Vector3.new(4, 21, 18), Position = Vector3.new(13, 10.5, 164), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })

	m.Parent = parent
end

local function buildBastionWatchtower(parent: Instance, name: string, cf: CFrame, height: number, width: number, hasSlateRoof: boolean)
	local m = Instance.new("Model")
	m.Name = name
	local lowerH = height * 0.44
	local upperH = height - lowerH

	-- Wide Battered Foundation & Lower/Upper Keep Tiers
	Utils.CreatePart({ Name = "Foundation", Size = Vector3.new(width + 4.5, 7.0, width + 4.5), CFrame = cf * CFrame.new(0, 3.5, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "LowerKeep", Size = Vector3.new(width + 1.5, lowerH, width + 1.5), CFrame = cf * CFrame.new(0, lowerH * 0.5, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = m })
	Utils.CreatePart({ Name = "UpperKeep", Size = Vector3.new(width - 1.5, upperH, width - 1.5), CFrame = cf * CFrame.new(0, lowerH + upperH * 0.5, 0), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = m })
	Utils.CreatePart({ Name = "BeltCourse", Size = Vector3.new(width + 2.4, 1.4, width + 2.4), CFrame = cf * CFrame.new(0, lowerH, 0), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })

	-- Machicolation Corbelled Gallery Top
	Utils.CreatePart({ Name = "MachicolationDeck", Size = Vector3.new(width + 2.0, 3.2, width + 2.0), CFrame = cf * CFrame.new(0, height + 1.2, 0), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
	local uw = width - 1.5
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Utils.CreatePart({ Name = "CornerQuoin", Size = Vector3.new(2.2, height * 0.92, 2.2), CFrame = cf * CFrame.new(sx * (uw * 0.48), height * 0.48, sz * (uw * 0.48)), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = m })
			Utils.CreatePart({ Name = "CorbelBracket", Size = Vector3.new(2.2, 2.6, 2.2), CFrame = cf * CFrame.new(sx * (uw * 0.48), height - 1.2, sz * (uw * 0.48)), Color = P.StoneMid, Material = Enum.Material.Slate, Decor = true, Parent = m })
		end
	end

	-- Glowing Amber Arrow Slits on Inner Face (facing Plaza)
	for _, ay in ipairs({ lowerH * 0.65, lowerH + upperH * 0.52 }) do
		Utils.CreatePart({ Name = "SlitFrame", Size = Vector3.new(2.2, 5.2, 0.55), CFrame = cf * CFrame.new(0, ay, -((if ay > lowerH then uw else width + 1.5) * 0.5 + 0.15)), Color = P.IronDark, Material = Enum.Material.Slate, Decor = true, Parent = m })
		Utils.CreatePart({ Name = "SlitGlow", Size = Vector3.new(0.85, 3.8, 0.65), CFrame = cf * CFrame.new(0, ay, -((if ay > lowerH then uw else width + 1.5) * 0.5 + 0.18)), Color = P.NeonAmber, Material = Enum.Material.Neon, Decor = true, Parent = m })
	end

	-- Crenellated Crown Rim + Steep Dark-Slate Roof OR Crown Fire Beacon
	local rimSpan = (width + 1.6) * 0.46
	for k = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(k * 90), 0)
		for mx = -1, 1 do
			Utils.CreatePart({
				Name = string.format("Merlon_%d_%d", k, mx),
				Size = Vector3.new(3.4, 3.8, 2.2),
				CFrame = cf * CFrame.new(0, height + 4.4, 0) * rot * CFrame.new(mx * (rimSpan * 0.68), 0, -rimSpan),
				Color = P.StoneMid,
				Material = Enum.Material.Cobblestone,
				Decor = true,
				Parent = m,
			})
		end
	end

	if hasSlateRoof then
		local roofW = width + 2.4
		for k = 0, 3 do
			local rot = CFrame.Angles(0, math.rad(k * 90), 0)
			Utils.CreateWedge({
				Name = "RoofSlope_" .. tostring(k),
				Size = Vector3.new(roofW, 13.5, roofW * 0.5),
				CFrame = cf * CFrame.new(0, height + 9.4, 0) * rot * CFrame.new(0, 0, -roofW * 0.25),
				Color = P.RoofSlate,
				Material = Enum.Material.Slate,
				Decor = true,
				Parent = m,
			})
		end
		Utils.CreateCylinder(m, "RoofFinial", cf * CFrame.new(0, height + 17.5, 0), 0.55, 3.8, P.IronDark, Enum.Material.Metal, false, 0, false)
	else
		Utils.CreateCylinder(m, "BeaconBrazierCup", cf * CFrame.new(0, height + 3.8, 0), 2.8, 1.8, P.IronDark, Enum.Material.Metal, false, 0, false)
		local beaconFlame = Utils.CreatePart({ Name = "BeaconFlame", Size = Vector3.new(3.8, 4.4, 3.8), CFrame = cf * CFrame.new(0, height + 6.4, 0), Color = P.NeonFire, Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, Decor = true, Parent = m })
		Utils.AddPointLight(beaconFlame, P.NeonFire, 1.8, 46, false)
		Utils.AddFireFX(beaconFlame, P.NeonFire, P.NeonGold, 16, 2.0)
	end

	m.Parent = parent
end

-- Monumental 360° Ancient Fortified Castle City Wall replacing old perimeter cliffs
local function buildPerimeterFortressWall(parent: Instance)
	local fortress = Instance.new("Model")
	fortress.Name = "PerimeterFortressWall"

	local wallRadius = 166
	local segCount = 24
	local wallHeight = 45
	local wallThick = 14
	local halfStepAng = math.pi / segCount

	-- Compute all 24 polygon vertices starting asymmetrically at +/- 7.5° around +Z (90°) so South Gate spans index 24 -> 1 symmetrically
	local verts: { Vector3 } = {}
	for k = 1, segCount do
		local theta = math.pi * 0.5 + (k - 0.5) * (halfStepAng * 2)
		verts[k] = Vector3.new(math.cos(theta) * wallRadius, 0, math.sin(theta) * wallRadius)
	end

	-- 23 Continuous Joined Curtain Wall Segments + Twin Gatehouse Bastion Link
	for s = 1, segCount do
		local pA = verts[s]
		local pB = verts[(s % segCount) + 1]
		local mid = (pA + pB) * 0.5
		local thetaMid = math.atan2(mid.Z, mid.X)

		-- Skip Segment 24 right across South Road Opening (verts[24] (+21.7, 164.6) to verts[1] (-21.7, 164.6)), handled by SouthGatehouse
		if s == segCount then
			continue
		end

		local segLen = (pB - pA).Magnitude + 4.5
		local wallCF = CFrame.lookAt(mid, Vector3.new(0, 0, 0))

		local segModel = Instance.new("Model")
		segModel.Name = "CurtainWall_" .. tostring(s)

		-- Main Dark-Masonry Curtain Wall + Flared Battered Foundation Plinth
		Utils.CreatePart({ Name = "WallCore", Size = Vector3.new(segLen, wallHeight, wallThick), CFrame = wallCF * CFrame.new(0, wallHeight * 0.5, 0), Color = P.StoneDark, Material = Enum.Material.Cobblestone, Parent = segModel })
		Utils.CreatePart({ Name = "FoundationApron", Size = Vector3.new(segLen + 1.0, 7.5, wallThick + 3.6), CFrame = wallCF * CFrame.new(0, 3.75, 0), Color = P.CliffBasalt, Material = Enum.Material.Slate, Parent = segModel })
		Utils.CreatePart({ Name = "LowerStringCourse", Size = Vector3.new(segLen, 1.4, wallThick + 1.4), CFrame = wallCF * CFrame.new(0, 15.0, 0), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Decor = true, Parent = segModel })
		Utils.CreatePart({ Name = "UpperStringCourse", Size = Vector3.new(segLen, 1.5, wallThick + 1.8), CFrame = wallCF * CFrame.new(0, 32.0, 0), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = segModel })

		-- Overhanging Corbelled Battlement Parapet Walkway & Stone Crenellations (Merlons)
		Utils.CreatePart({ Name = "ParapetLip", Size = Vector3.new(segLen, 2.6, wallThick + 3.0), CFrame = wallCF * CFrame.new(0, wallHeight - 1.2, 0), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = segModel })
		Utils.CreatePart({ Name = "BackParapet", Size = Vector3.new(segLen, 3.6, 2.2), CFrame = wallCF * CFrame.new(0, wallHeight + 1.8, (wallThick + 1.2) * 0.5), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Decor = true, Parent = segModel })

		local merlonCount = 6
		local merlonStep = (segLen - 6) / merlonCount
		for mi = 1, merlonCount do
			local mx = -segLen * 0.5 + 3 + (mi - 0.5) * merlonStep
			Utils.CreatePart({ Name = "Merlon_" .. tostring(mi), Size = Vector3.new(3.6, 4.4, 2.4), CFrame = wallCF * CFrame.new(mx, wallHeight + 2.2, -(wallThick * 0.5 + 0.4)), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Decor = true, Parent = segModel })
			Utils.CreatePart({ Name = "MerlonCap_" .. tostring(mi), Size = Vector3.new(4.1, 0.65, 2.8), CFrame = wallCF * CFrame.new(mx, wallHeight + 4.7, -(wallThick * 0.5 + 0.4)), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = segModel })
		end

		-- Reinforced Stepped Vertical Interior Stone Buttresses + Recessed Relief Pilasters
		for _, bxOff in ipairs({ -segLen * 0.28, 0, segLen * 0.28 }) do
			Utils.CreatePart({ Name = "ButtressLower", Size = Vector3.new(3.4, 22, 3.2), CFrame = wallCF * CFrame.new(bxOff, 11, -(wallThick * 0.5 + 1.4)), Color = P.StoneMid, Material = Enum.Material.Rock, Decor = true, Parent = segModel })
			Utils.CreatePart({ Name = "ButtressUpper", Size = Vector3.new(2.6, 20, 2.0), CFrame = wallCF * CFrame.new(bxOff, 32, -(wallThick * 0.5 + 0.8)), Color = P.StoneTrim, Material = Enum.Material.Slate, Decor = true, Parent = segModel })
		end

		-- Iron Wall Sconce Braziers + Medieval Tattered War Banners along inner face
		if s % 2 == 1 then
			local sconcePos = (wallCF * CFrame.new(0, 11.5, -(wallThick * 0.5 + 2.4))).Position
			Utils.CreatePart({ Name = "SconceBracket", Size = Vector3.new(0.8, 0.8, 2.6), CFrame = wallCF * CFrame.new(0, 10.6, -(wallThick * 0.5 + 1.2)), Color = P.IronDark, Material = Enum.Material.Metal, Decor = true, Parent = segModel })
			local sconceOrb = Utils.CreatePart({ Name = "SconceFlame", Size = Vector3.new(1.4, 1.8, 1.4), Position = sconcePos, Color = P.NeonFire, Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, Decor = true, Parent = segModel })
			Utils.AddPointLight(sconceOrb, P.NeonFire, 1.6, 36, false)
		else
			local bannerCF = wallCF * CFrame.new(0, 26.5, -(wallThick * 0.5 + 0.9)) * CFrame.Angles(0, math.rad(180), 0)
			Utils.BuildTatteredBanner(segModel, bannerCF, 3.6, 11.5, if s % 4 == 0 then P.CanvasBurgundy else P.BannerTattered)
		end

		-- Interior Castle Wall Curb & Dark Grass Tufts along Foundation Toe
		local toePos = Vector3.new(math.cos(thetaMid) * 149.5, 0, math.sin(thetaMid) * 149.5)
		if s % 2 == 0 then
			Utils.BuildGrassTuftCluster(segModel, toePos, 1.1, s * 17 + 5)
		end

		segModel.Parent = fortress
	end

	-- 16 Towering Ancient Bastion Watchtowers evenly around the 360° perimeter (leaving Seg 19/20 junction cleanly open for SE Aqueduct)
	local watchtowerIndices: { [number]: boolean } = {
		[1] = true, -- West South-Gate Bastion
		[2] = true, [3] = true, [5] = true, [7] = true, [8] = true, [10] = true,
		[12] = true, [13] = true, [15] = true, [17] = true, [18] = true, [21] = true,
		[22] = true, [23] = true,
		[24] = true, -- East South-Gate Bastion
	}
	for k = 1, segCount do
		if watchtowerIndices[k] then
			local vPos = verts[k]
			local isGateFlank = (k == 1 or k == 24)
			local towerH = if isGateFlank then 74 elseif (k % 3 == 0) then 72 else 66
			local towerW = if isGateFlank then 18 else 16
			local towerCF = CFrame.lookAt(vPos, Vector3.new(0, 0, 0))
			buildBastionWatchtower(fortress, "BastionWatchtower_" .. tostring(k), towerCF, towerH, towerW, k % 2 == 0)
		end
	end

	-- Invisible smooth inner wall collision barrier at radius ~155
	local barrierSegs = 28
	for i = 1, barrierSegs do
		local theta = ((i - 1) / barrierSegs) * (math.pi * 2)
		local bx = math.cos(theta) * 155
		local bz = math.sin(theta) * 155
		Utils.CreatePart({
			Name = "Boundary_" .. tostring(i),
			Size = Vector3.new(44, 54, 2),
			CFrame = CFrame.lookAt(Vector3.new(bx, 27, bz), Vector3.new(0, 27, 0)),
			Color = P.CliffBasalt,
			Transparency = 1,
			CanCollide = true,
			CastShadow = false,
			Parent = fortress,
		})
	end

	fortress.Parent = parent
end

local function buildNorthEastNaturalOutcrops(parent: Instance)
	local ne = Instance.new("Model")
	ne.Name = "NorthEastGrove"

	local grassPatches = {
		{ Pos = Vector3.new(54, 0.08, -96), Size = Vector3.new(46, 0.22, 36) },
		{ Pos = Vector3.new(102, 0.08, -86), Size = Vector3.new(44, 0.22, 42) },
		{ Pos = Vector3.new(-26, 0.08, -118), Size = Vector3.new(48, 0.22, 30) },
	}
	for i, gp in ipairs(grassPatches) do
		Utils.CreatePart({ Name = "MossPatch_" .. tostring(i), Size = gp.Size, Position = gp.Pos, Color = P.GrassDark, Material = Enum.Material.Grass, Parent = ne })
	end

	local pineSpots = {
		{ Vector3.new(48, 0, -106), 1.3 },
		{ Vector3.new(66, 0, -118), 1.45 },
		{ Vector3.new(86, 0, -104), 1.25 },
		{ Vector3.new(112, 0, -94), 1.4 },
		{ Vector3.new(124, 0, -72), 1.2 },
		{ Vector3.new(-18, 0, -124), 1.35 },
		{ Vector3.new(-38, 0, -116), 1.2 },
		{ Vector3.new(22, 0, -126), 1.45 },
		{ Vector3.new(40, 0, -82), 1.15 },
		{ Vector3.new(76, 0, -90), 1.2 },
	}
	for i, ps in ipairs(pineSpots) do
		local position, scale = ps[1] :: Vector3, ps[2] :: number
		Utils.BuildDarkPineTree(ne, "NorthPine_" .. tostring(i), position, scale, i * 3)
		Utils.BuildGrassTuftCluster(ne, position + Vector3.new(2.5, 0.1, 2.0), 1.1, i * 29)
	end

	-- Ancient weathered broken stone ruin archway & pillars + cyan rune torches
	for i = 1, 5 do
		local x = 32 + i * 16
		local z = -88 - (i % 2) * 8
		local h = 9 + (i % 3) * 3.5
		Utils.CreatePart({ Name = "RuinPillar_" .. tostring(i), Size = Vector3.new(3.4, h, 3.4), Position = Vector3.new(x, h * 0.5, z), Color = P.StoneDark, Material = Enum.Material.Rock, Parent = ne })
		Utils.CreatePart({ Name = "RuinCap_" .. tostring(i), Size = Vector3.new(4.1, 0.9, 4.1), Position = Vector3.new(x, h + 0.4, z), Color = P.StoneTrim, Material = Enum.Material.Cobblestone, Decor = true, Parent = ne })
		if i % 2 == 1 then
			Utils.BuildTorch(ne, "RuinTorch_" .. tostring(i), Vector3.new(x, 0, z + 2.6), 6.2, P.NeonCyan, 22)
		end
	end
	Utils.BuildFlagstoneScatter(ne, CFrame.new(64, 0.05, -72), 68, 34, 24, 512)

	ne.Parent = parent
end

function CentralTowerBuilder.Build(lobbyRoot: Instance)
	-- 1. Expansive Circular Fortress Citadel Bowl Floor (Top surface Y = 0, zero square corner overhangs)
	local floorFolder = Instance.new("Folder")
	floorFolder.Name = "ValleyFloor"
	floorFolder.Parent = lobbyRoot

	Utils.CreateCylinder(floorFolder, "BaseBedrock", CFrame.new(0, -2.02, 0), 174, 4, P.ValleyFloorA, Enum.Material.Cobblestone, true)

	local slabStep = 28
	for ix = -5, 5 do
		for iz = -5, 5 do
			local x = ix * slabStep
			local z = iz * slabStep
			if math.sqrt(x * x + z * z) <= 156 then
				local col = if (ix + iz) % 2 == 0 then P.ValleyFloorA else P.ValleyFloorB
				Utils.CreatePart({
					Name = string.format("Slab_%d_%d", ix, iz),
					Size = Vector3.new(slabStep - 0.38, 0.14, slabStep - 0.38),
					Position = Vector3.new(x, -0.05, z),
					Color = col,
					Material = Enum.Material.Slate,
					Decor = true,
					Parent = floorFolder,
				})
			end
		end
	end
	-- Scattered raised flagstones across valley approaches so ground always feels textured
	Utils.BuildFlagstoneScatter(floorFolder, CFrame.new(-35, 0, 52), 45, 55, 22, 101)
	Utils.BuildFlagstoneScatter(floorFolder, CFrame.new(35, 0, 52), 45, 55, 22, 102)
	Utils.BuildFlagstoneScatter(floorFolder, CFrame.new(-38, 0, -52), 45, 45, 18, 103)
	Utils.BuildFlagstoneScatter(floorFolder, CFrame.new(44, 0, -52), 45, 45, 18, 104)

	-- 2. Central Stepped Circular Cobblestone Plaza at (0, 0, 0) with radial pavers
	local plaza = Instance.new("Model")
	plaza.Name = "CentralPlaza"
	Utils.CreateCylinder(plaza, "OuterPlaza", CFrame.new(0, 0.08, 0), 55, 0.24, P.CobbleDark, Enum.Material.Cobblestone, true)
	Utils.CreateCylinder(plaza, "MidPlaza", CFrame.new(0, 0.22, 0), 47, 0.24, P.CobbleMid, Enum.Material.Cobblestone, true)
	Utils.CreateCylinder(plaza, "InnerPlaza", CFrame.new(0, 0.38, 0), 38, 0.24, P.StoneDark, Enum.Material.Slate, true)
	Utils.CreateCylinder(plaza, "TowerPlinth", CFrame.new(0, 0.62, 0), 27.5, 0.52, P.StoneMid, Enum.Material.Cobblestone, true)

	-- Radial dark-stone trim pavers & outer stone rim capstones
	for rIdx, ringR in ipairs({ 32, 43, 51 }) do
		local cnt = 24 + rIdx * 4
		for i = 1, cnt do
			local ang = ((i - 1) / cnt) * (math.pi * 2)
			local pos = Vector3.new(math.cos(ang) * ringR, if ringR < 40 then 0.50 else 0.34, math.sin(ang) * ringR)
			Utils.CreatePart({
				Name = string.format("RadialTile_%d_%d", rIdx, i),
				Size = Vector3.new(4.2, 0.12, 3.2),
				CFrame = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0)),
				Color = if i % 2 == 0 then P.StoneMid else P.StoneTrim,
				Material = Enum.Material.Cobblestone,
				Decor = true,
				Parent = plaza,
			})
		end
	end

	-- Cyan rune ring inlay around inner plaza
	for i = 1, 24 do
		local ang = ((i - 1) / 24) * (math.pi * 2)
		local rp = Vector3.new(math.cos(ang) * 39, 0.45, math.sin(ang) * 39)
		Utils.CreatePart({
			Name = "PlazaRuneSeg_" .. tostring(i),
			Size = Vector3.new(0.45, 0.12, 8.8),
			CFrame = CFrame.lookAt(rp, rp + Vector3.new(-math.sin(ang), 0, math.cos(ang))),
			Color = P.NeonCyan,
			Material = Enum.Material.Neon,
			Transparency = 0.48,
			Decor = true,
			Parent = plaza,
		})
	end

	-- 8 Plaza Perimeter Stone Plinth Braziers + Grass Tufts
	for i = 1, 8 do
		local ang = ((i - 1) / 8) * (math.pi * 2) + math.rad(22.5)
		local tx = math.cos(ang) * 48.5
		local tz = math.sin(ang) * 48.5
		Utils.CreatePart({ Name = "TorchPlinth_" .. tostring(i), Size = Vector3.new(2.4, 1.4, 2.4), Position = Vector3.new(tx, 0.7, tz), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = plaza })
		Utils.BuildTorch(plaza, "PlazaTorch_" .. tostring(i), Vector3.new(tx, 1.4, tz), 7.2, P.NeonFire, 30)
		Utils.BuildGrassTuftCluster(plaza, Vector3.new(math.cos(ang) * 56.5, 0, math.sin(ang) * 56.5), 1.0, i * 37)
	end
	plaza.Parent = lobbyRoot

	-- 3. Hand-laid Cobblestone Spoke Roads to ALL 4 Districts
	local connectors = Instance.new("Model")
	connectors.Name = "SpokePathways"
	Utils.BuildCobblePath(connectors, "PathToAltarPlaza", Vector3.new(-36, 0, 34), Vector3.new(-80, 0, 68), 14, 0.22, true)
	Utils.BuildCobblePath(connectors, "PathToAltarRoad", Vector3.new(-10, 0, 74), Vector3.new(-74, 0, 74), 12, 0.22, false)
	Utils.BuildCobblePath(connectors, "PathToVillage", Vector3.new(-36, 0, -28), Vector3.new(-76, 0, -48), 15, 0.22, true)
	Utils.BuildCobblePath(connectors, "PathToForge", Vector3.new(44, 0, -4), Vector3.new(84, 0, -4), 16, 0.22, true)
	Utils.BuildCobblePath(connectors, "PathToMarketPlaza", Vector3.new(36, 0, 34), Vector3.new(82, 0, 76), 14, 0.22, true)
	Utils.BuildCobblePath(connectors, "PathToMarketRoad", Vector3.new(10, 0, 82), Vector3.new(96, 0, 82), 12, 0.22, false)
	connectors.Parent = lobbyRoot

	-- 4. South Main Avenue + Gate + 360° Ancient Fortress Wall + NE Grove
	buildSouthSpawnGateAndRoad(lobbyRoot)
	buildPerimeterFortressWall(lobbyRoot)
	buildNorthEastNaturalOutcrops(lobbyRoot)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Size = Vector3.new(12, 0.4, 12)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 0.42, 130), Vector3.new(0, 0.42, 0))
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Parent = lobbyRoot

	-- 5. Massive Central Ancient Stone Tower of God at (0, 0, 0) (Image 2)
	local tower = Instance.new("Model")
	tower.Name = "CentralTowerOfGod"

	buildTowerTierMasonry(tower, "Tier1_Base", Vector3.new(0, 0.85, 0), 22.5, 27.5, 8, true, true)
	buildTowerTierMasonry(tower, "Tier2_Lower", Vector3.new(0, 28.4, 0), 19.2, 28.0, 8, false, true)
	buildTowerTierMasonry(tower, "Tier3_Mid", Vector3.new(0, 56.4, 0), 16.4, 30.0, 6, false, true)
	buildTowerTierMasonry(tower, "Tier4_Upper", Vector3.new(0, 86.4, 0), 14.0, 32.0, 6, false, false)
	buildTowerTierMasonry(tower, "Tier5_Crown", Vector3.new(0, 118.4, 0), 11.8, 28.0, 0, false, false)

	-- Crown Crenellations & Glowing Sky Beacon
	for i = 1, 10 do
		local ang = ((i - 1) / 10) * (math.pi * 2)
		local cx = math.cos(ang) * 12.2
		local cz = math.sin(ang) * 12.2
		Utils.CreatePart({ Name = "Crenel_" .. tostring(i), Size = Vector3.new(3.2, 6.8, 2.5), CFrame = CFrame.lookAt(Vector3.new(cx, 149.4, cz), Vector3.new(0, 149.4, 0)), Color = P.StoneMid, Material = Enum.Material.Rock, Parent = tower })
	end
	local spireOrb = Utils.CreatePart({ Name = "TowerBeaconCore", Size = Vector3.new(7, 7, 7), Position = Vector3.new(0, 149, 0), Color = P.NeonCyan, Material = Enum.Material.Neon, Decor = true, Shape = Enum.PartType.Ball, Parent = tower })
	Utils.AddMagicMotes(spireOrb, P.NeonCyan, 24, 1.4, 7)

	-- Deep Gothic Cyan Portal Arch (Carved Voussoirs + Keystone + Recessed Inner Jambs)
	local archZ = 23.8
	for _, side in ipairs({ -1, 1 }) do
		Utils.CreatePart({ Name = "ArchPillar_" .. tostring(side), Size = Vector3.new(4.2, 16.0, 4.8), Position = Vector3.new(side * 7.8, 8.8, archZ), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = tower })
		Utils.CreatePart({ Name = "ArchInnerJamb_" .. tostring(side), Size = Vector3.new(1.4, 15.2, 3.6), Position = Vector3.new(side * 6.0, 8.4, archZ + 0.2), Color = P.StoneDark, Material = Enum.Material.Slate, Parent = tower })
	end
	for step = -6, 6 do
		local ang = (step / 6) * math.rad(78)
		local vx = math.sin(ang) * 8.0
		local vy = 15.0 + math.cos(ang) * 7.2
		local isKeystone = (step == 0)
		Utils.CreatePart({
			Name = "Voussoir_" .. tostring(step),
			Size = Vector3.new(if isKeystone then 3.2 else 2.5, if isKeystone then 4.2 else 3.3, if isKeystone then 5.4 else 4.9),
			CFrame = CFrame.new(vx, vy, archZ) * CFrame.Angles(0, 0, -ang),
			Color = if isKeystone or step % 2 == 0 then P.StoneTrim else P.StoneMid,
			Material = Enum.Material.Cobblestone,
			Parent = tower,
		})
	end

	Utils.CreatePart({ Name = "PortalThresholdFloor", Size = Vector3.new(12.2, 1.8, 5.2), Position = Vector3.new(0, 0.9, archZ - 1.2), Color = P.StoneMid, Material = Enum.Material.Cobblestone, Parent = tower })
	Utils.CreatePart({ Name = "PortalRecessBack", Size = Vector3.new(12.6, 17.5, 1.2), Position = Vector3.new(0, 9.6, archZ - 3.6), Color = P.IronDark, Material = Enum.Material.Slate, Parent = tower })
	local portalGlow = Utils.CreatePart({ Name = "CyanTowerPortal", Size = Vector3.new(11.6, 15.6, 0.8), Position = Vector3.new(0, 9.4, archZ - 0.8), Color = P.NeonCyan, Material = Enum.Material.Neon, Transparency = 0.14, Decor = true, Parent = tower })
	Utils.CreatePart({ Name = "PortalOuterAura", Size = Vector3.new(11.8, 15.4, 1.4), Position = Vector3.new(0, 9.2, archZ + 0.15), Color = Color3.fromRGB(115, 240, 255), Material = Enum.Material.Neon, Transparency = 0.72, Decor = true, Parent = tower })
	Utils.AddPointLight(portalGlow, P.NeonCyan, 2.8, 42, false)
	Utils.AddMagicMotes(portalGlow, P.NeonCyan, 36, 0.55, 4.0)

	Utils.BuildWalkableStairs(tower, "TowerFrontSteps", Vector3.new(0, 0.85, 30.2), Vector3.new(0, 1.8, 23.6), 14.5, P.StoneMid, Enum.Material.Cobblestone, false)

	-- Soft cool moonlight sconces bathing Tower upper masonry tiers
	for i, lAng in ipairs({ math.rad(45), math.rad(135), math.rad(225), math.rad(315) }) do
		local lNode = Utils.CreatePart({ Name = "TowerUplight_" .. tostring(i), Size = Vector3.new(0.8, 0.8, 0.8), Position = Vector3.new(math.cos(lAng) * 26, 64, math.sin(lAng) * 26), Color = P.NeonCyan, Transparency = 1, Decor = true, Parent = tower })
		Utils.AddPointLight(lNode, Color3.fromRGB(115, 165, 225), 0.72, 58, false)
	end

	-- 2 Imposing Royal Armored Tower Guards flanking the doorway (~15° inward) + 2 flank Guardians
	buildKnightStatue(tower, "RoyalTowerGuard_L", CFrame.lookAt(Vector3.new(-13.8, 0.88, 26.2), Vector3.new(-8.6, 0.88, 45.6)), 1.12, true)
	buildKnightStatue(tower, "RoyalTowerGuard_R", CFrame.lookAt(Vector3.new(13.8, 0.88, 26.2), Vector3.new(8.6, 0.88, 45.6)), 1.12, true)
	buildKnightStatue(tower, "GuardianWest", CFrame.lookAt(Vector3.new(-25.0, 0.88, 2), Vector3.new(-42, 0.88, 4)), 0.98, true)
	buildKnightStatue(tower, "GuardianEast", CFrame.lookAt(Vector3.new(25.0, 0.88, 2), Vector3.new(42, 0.88, 4)), 0.98, true)

	-- Embedded Runes on Tier 2 (Cyan), Tier 3 (Gold) + Cyan Banded Collar
	for i = 1, 12 do
		local ang = ((i - 1) / 12) * (math.pi * 2)
		local rCF = CFrame.lookAt(Vector3.new(math.cos(ang) * 19.7, 42, math.sin(ang) * 19.7), Vector3.new(math.cos(ang) * 28, 42, math.sin(ang) * 28))
		buildRuneGlyph(tower, "Tier2Rune_" .. tostring(i), rCF, 1.85, P.NeonCyan, i)
	end
	for i = 1, 10 do
		local ang = ((i - 1) / 10) * (math.pi * 2) + math.rad(18)
		local rCF = CFrame.lookAt(Vector3.new(math.cos(ang) * 16.9, 68, math.sin(ang) * 16.9), Vector3.new(math.cos(ang) * 26, 68, math.sin(ang) * 26))
		buildRuneGlyph(tower, "Tier3GoldRune_" .. tostring(i), rCF, 1.75, P.NeonAmber, i + 2)
	end
	for i = 1, 16 do
		local ang = ((i - 1) / 16) * (math.pi * 2)
		local p = Vector3.new(math.cos(ang) * 16.95, 80.5, math.sin(ang) * 16.95)
		Utils.CreatePart({ Name = "BeltRune_" .. tostring(i), Size = Vector3.new(4.0, 0.55, 0.25), CFrame = CFrame.lookAt(p, p + Vector3.new(math.cos(ang), 0, math.sin(ang))), Color = P.NeonCyan, Material = Enum.Material.Neon, Decor = true, Parent = tower })
	end

	-- X-Braced Timber Scaffolding & Ladders + Tattered Banners
	for _, sSpec in ipairs({
		{ Ang = math.rad(68), TierY = 28.5, Rad = 21.8, H = 18 },
		{ Ang = math.rad(118), TierY = 56.5, Rad = 18.8, H = 18 },
		{ Ang = math.rad(28), TierY = 56.5, Rad = 18.8, H = 16 },
	}) do
		local scPos = Vector3.new(math.cos(sSpec.Ang) * sSpec.Rad, sSpec.TierY, math.sin(sSpec.Ang) * sSpec.Rad)
		local scCF = CFrame.lookAt(scPos, Vector3.new(0, sSpec.TierY, 0))
		Utils.BuildLadder(tower, "ScaffoldLadder", scCF * CFrame.new(0, 0, -0.8), sSpec.H, 2.4)
		Utils.CreatePart({ Name = "ScaffoldDeck", Size = Vector3.new(7.2, 0.42, 3.8), CFrame = scCF * CFrame.new(0, sSpec.H * 0.55, -0.5), Color = P.WoodDark, Material = Enum.Material.WoodPlanks, Parent = tower })
		Utils.CreatePart({ Name = "ScaffoldPostL", Size = Vector3.new(0.4, sSpec.H, 0.4), CFrame = scCF * CFrame.new(-3.2, sSpec.H * 0.5, -2.1), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = tower })
		Utils.CreatePart({ Name = "ScaffoldPostR", Size = Vector3.new(0.4, sSpec.H, 0.4), CFrame = scCF * CFrame.new(3.2, sSpec.H * 0.5, -2.1), Color = P.WoodDark, Material = Enum.Material.Wood, Decor = true, Parent = tower })
		Utils.CreatePart({ Name = "ScaffBraceA", Size = Vector3.new(0.24, sSpec.H * 0.65, 0.24), CFrame = scCF * CFrame.new(0, sSpec.H * 0.28, -2.1) * CFrame.Angles(0, 0, math.rad(34)), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = tower })
		Utils.CreatePart({ Name = "ScaffBraceB", Size = Vector3.new(0.24, sSpec.H * 0.65, 0.24), CFrame = scCF * CFrame.new(0, sSpec.H * 0.28, -2.1) * CFrame.Angles(0, 0, math.rad(-34)), Color = P.WoodMid, Material = Enum.Material.Wood, Decor = true, Parent = tower })
	end

	for idx, bSpec in ipairs({
		{ Ang = math.rad(55), Y = 52, R = 19.6 },
		{ Ang = math.rad(132), Y = 54, R = 19.6 },
		{ Ang = math.rad(15), Y = 92, R = 14.2 },
		{ Ang = math.rad(165), Y = 94, R = 14.2 },
	}) do
		local bp = Vector3.new(math.cos(bSpec.Ang) * bSpec.R, bSpec.Y, math.sin(bSpec.Ang) * bSpec.R)
		local bCF = CFrame.lookAt(bp, bp + Vector3.new(math.cos(bSpec.Ang), 0, math.sin(bSpec.Ang)))
		Utils.BuildTatteredBanner(tower, bCF, 2.8, 7.6, if idx % 2 == 0 then P.BannerTattered else P.CanvasBurgundy)
	end

	buildTowerVines(tower)

	-- 3 Colossal Dual-Layer Tilted Neon Cyan Rune Halo Rings
	buildGlowingHaloRing(tower, "TowerHaloRing_1", Vector3.new(0, 92, 0), 26.8, Vector3.new(math.rad(18), math.rad(12), math.rad(-14)), 0.14)
	buildGlowingHaloRing(tower, "TowerHaloRing_2", Vector3.new(0, 114, 0), 23.2, Vector3.new(math.rad(-20), math.rad(-25), math.rad(16)), -0.18)
	buildGlowingHaloRing(tower, "TowerHaloRing_3", Vector3.new(0, 134, 0), 19.0, Vector3.new(math.rad(12), math.rad(40), math.rad(-10)), 0.22)

	tower.Parent = lobbyRoot

	-- 6. Unified Walk-In TOWER Portal Doorway Trigger (replaces old Trial & Raid floor rings)
	local portalModel = Instance.new("Model")
	portalModel.Name = "TrialPortal"
	local doorTrigger = Utils.CreatePart({
		Name = "RingTrigger",
		Size = Vector3.new(11.4, 8.5, 4.6),
		Position = Vector3.new(0, 4.4, archZ - 0.8),
		Color = P.NeonCyan,
		Transparency = 1,
		CanCollide = false,
		CanTouch = true,
		CanQuery = true,
		CastShadow = false,
		Parent = portalModel,
	})
	Utils.AttachFloatingLabel(doorTrigger, "TOWER", nil, P.NeonCyan, Vector3.new(0, 14.4, 2.6), 75)
	Utils.AttachInteractables(doorTrigger, "Enter Tower", "TOWER", {
		StationType = "Tower",
		TriggerRadius = 4.6,
	}, 32)
	portalModel.PrimaryPart = doorTrigger
	portalModel.Parent = lobbyRoot
end

return CentralTowerBuilder
