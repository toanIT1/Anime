--!strict

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local LobbyDetailEnhancer = {}
LobbyDetailEnhancer.DETAIL_VERSION = 3

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	opts: { Shape: Enum.PartType?, Trans: number?, Collide: boolean?, CastShadow: boolean? }?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = if opts and opts.Trans ~= nil then opts.Trans else 0
	p.CanCollide = if opts and opts.Collide ~= nil then opts.Collide else false
	p.CastShadow = if opts and opts.CastShadow ~= nil then opts.CastShadow else false
	if opts and opts.Shape then
		p.Shape = opts.Shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makePointLight(parent: Instance, color: Color3, brightness: number, range: number, shadows: boolean?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = shadows == true
	l.Parent = parent
	return l
end

-- Raycasts downward to hit solid walkable surfaces while skipping invisible ambient boxes, VFX, trees, & NPCs
local function sampleWalkableGroundY(lobby: Instance, x: number, z: number, fallbackY: number): number
	local includeList: { Instance } = {}
	local terrainFolder = lobby:FindFirstChild("Map_Terrain")
	if terrainFolder then
		for _, name in ipairs({ "HubV2_Terrain", "HubV2_PathsAndPlaza", "BridgeAndRiverbankSeal" }) do
			local node = terrainFolder:FindFirstChild(name)
			if node then
				table.insert(includeList, node)
			end
		end
	end
	local bldgFolder = lobby:FindFirstChild("Map_Buildings")
	if bldgFolder then
		for _, name in ipairs({ "Summoning_Altar", "Upgrade_Rotunda", "Tower_GrandStaircase", "Market_Square", "Blacksmith_Forge" }) do
			local node = bldgFolder:FindFirstChild(name)
			if node then
				table.insert(includeList, node)
			end
		end
	end

	local rp = RaycastParams.new()
	rp.FilterType = if #includeList > 0 then Enum.RaycastFilterType.Include else Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = includeList

	local origin = Vector3.new(x, 85, z)
	local currentIgnore: { Instance } = {}
	for _ = 1, 6 do
		local hit = Workspace:Raycast(origin, Vector3.new(0, -140, 0), rp)
		if not hit then
			break
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") and inst.CanCollide and inst.Transparency < 0.95 then
			return hit.Position.Y
		end
		-- Retry slightly below non-solid overlay volumes
		origin = Vector3.new(x, hit.Position.Y - 0.15, z)
		table.insert(currentIgnore, inst)
	end
	return fallbackY
end

local function addLandmarkBillboard(parent: Instance, pos: Vector3, title: string, subtitle: string, accent: Color3, maxDist: number?, studWidth: number?)
	local anchor = makePart(parent, "SignAnchor_" .. title, Vector3.new(0.5, 0.5, 0.5), CFrame.new(pos), accent, Enum.Material.SmoothPlastic, { Trans = 1 })
	local w = studWidth or 16
	local bb = Instance.new("BillboardGui")
	bb.Name = "LandmarkSign"
	-- World-stud scale so signs shrink naturally with camera distance instead of cluttering skyline
	bb.Size = UDim2.fromScale(w, w * 0.25)
	bb.AlwaysOnTop = false
	bb.MaxDistance = maxDist or 220
	bb.LightInfluence = 0
	bb.Adornee = anchor
	bb.Parent = anchor

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromHex("#090C16")
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.18, 0)
	c.Parent = card

	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = accent
	st.Thickness = 2.2
	st.Transparency = 0.12
	st.Parent = card

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.Size = UDim2.new(1, 0, 0.08, 0)
	bar.BackgroundColor3 = accent
	bar.BorderSizePixel = 0
	bar.Parent = card

	local tLbl = Instance.new("TextLabel")
	tLbl.Position = UDim2.fromScale(0.04, 0.08)
	tLbl.Size = UDim2.fromScale(0.92, 0.48)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.BuilderSansExtraBold
	tLbl.TextScaled = true
	tLbl.TextColor3 = Color3.new(1, 1, 1)
	tLbl.Text = title
	tLbl.Parent = card

	local sLbl = Instance.new("TextLabel")
	sLbl.Position = UDim2.fromScale(0.04, 0.56)
	sLbl.Size = UDim2.fromScale(0.92, 0.32)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.BuilderSansBold
	sLbl.TextScaled = true
	sLbl.TextColor3 = accent
	sLbl.Text = subtitle
	sLbl.Parent = card
end

local function createOrnateLanternPost(parent: Instance, lightsParent: Instance, pos: Vector3, yawDeg: number, flameColor: Color3, height: number?)
	local h = height or 11.5
	local baseCF = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)

	makePart(parent, "LampBase", Vector3.new(1.8, 1.2, 1.8), baseCF * CFrame.new(0, 0.6, 0), Color3.fromRGB(36, 40, 52), Enum.Material.Slate, { Collide = true, CastShadow = true })
	makePart(parent, "LampPlinth", Vector3.new(1.2, 0.5, 1.2), baseCF * CFrame.new(0, 1.45, 0), Color3.fromRGB(68, 72, 92), Enum.Material.Metal)
	makePart(parent, "LampShaft", Vector3.new(0.48, h, 0.48), baseCF * CFrame.new(0, 1.7 + h * 0.5, 0), Color3.fromRGB(28, 32, 44), Enum.Material.Metal, { CastShadow = true })
	makePart(parent, "LampArm", Vector3.new(0.36, 0.36, 2.5), baseCF * CFrame.new(0, 1.4 + h, -1.1), Color3.fromRGB(48, 52, 68), Enum.Material.Metal)
	makePart(parent, "LampFinial", Vector3.new(0.75, 0.75, 0.75), baseCF * CFrame.new(0, 1.9 + h, 0), Color3.fromRGB(232, 178, 72), Enum.Material.Metal)

	local hoodCF = baseCF * CFrame.new(0, 0.8 + h, -2.2)
	makePart(parent, "LanternCap", Vector3.new(1.4, 0.38, 1.4), hoodCF * CFrame.new(0, 0.65, 0), Color3.fromRGB(32, 36, 48), Enum.Material.Metal)
	local core = makePart(parent, "LanternCore", Vector3.new(0.88, 1.05, 0.88), hoodCF, flameColor, Enum.Material.Neon)

	local lNode = makePart(lightsParent, "LampLight", Vector3.new(0.4, 0.4, 0.4), hoodCF, flameColor, Enum.Material.SmoothPlastic, { Trans = 1 })
	makePointLight(lNode, flameColor, 2.0, 42, false)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "LanternMotes"
	sparks.Color = ColorSequence.new(flameColor, Color3.new(1, 1, 1))
	sparks.LightEmission = 0.85
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	sparks.Lifetime = NumberRange.new(1.2, 2.4)
	sparks.Rate = 4
	sparks.Speed = NumberRange.new(0.4, 1.2)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = core
end

local function createBlossomShrub(parent: Instance, pos: Vector3, blossomColor: Color3, scale: number)
	local m = scale
	-- Faceted stylized trunk + stone planter collar matching Blender low-poly aesthetic
	makePart(parent, "PlanterRing", Vector3.new(2.8 * m, 0.45 * m, 2.8 * m), CFrame.new(pos + Vector3.new(0, 0.2 * m, 0)) * CFrame.Angles(0, 0.4, 0), Color3.fromRGB(72, 80, 98), Enum.Material.Slate)
	makePart(parent, "ShrubTrunk", Vector3.new(0.65 * m, 2.1 * m, 0.65 * m), CFrame.new(pos + Vector3.new(0, 1.1 * m, 0)) * CFrame.Angles(0.06, 0.2, -0.05), Color3.fromRGB(78, 50, 38), Enum.Material.Wood)
	local puffs = {
		{ Offset = Vector3.new(0, 2.4 * m, 0),          Size = Vector3.new(3.4 * m, 1.5 * m, 3.2 * m), Rot = Vector3.new(0.1, 0.4, 0.05), Col = blossomColor },
		{ Offset = Vector3.new(1.15 * m, 1.85 * m, 0.55 * m), Size = Vector3.new(2.1 * m, 1.25 * m, 2.2 * m), Rot = Vector3.new(-0.15, 1.1, 0.12), Col = blossomColor:Lerp(Color3.new(1, 1, 1), 0.18) },
		{ Offset = Vector3.new(-1.05 * m, 1.9 * m, -0.45 * m), Size = Vector3.new(2.3 * m, 1.3 * m, 2.1 * m), Rot = Vector3.new(0.12, -0.8, -0.1), Col = blossomColor:Lerp(Color3.fromHex("#EC4899"), 0.16) },
		{ Offset = Vector3.new(-0.2 * m, 2.95 * m, 0.35 * m), Size = Vector3.new(1.9 * m, 1.1 * m, 1.8 * m), Rot = Vector3.new(0.08, 0.7, -0.14), Col = blossomColor:Lerp(Color3.new(1, 1, 1), 0.30) },
	}
	for i, pf in ipairs(puffs) do
		local foliage = makePart(parent, "BlossomCanopy_" .. tostring(i), pf.Size, CFrame.new(pos + pf.Offset) * CFrame.Angles(pf.Rot.X, pf.Rot.Y, pf.Rot.Z), pf.Col, Enum.Material.Grass)
		if i == 1 then
			local petals = Instance.new("ParticleEmitter")
			petals.Color = ColorSequence.new(blossomColor, Color3.fromHex("#FFF1F2"))
			petals.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.10) })
			petals.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			petals.Lifetime = NumberRange.new(2.5, 4.2)
			petals.Rate = 3
			petals.Speed = NumberRange.new(0.6, 1.5)
			petals.Acceleration = Vector3.new(0.8, -0.5, 0.4)
			petals.Parent = foliage
		end
	end
end

local function createBrazierPillar(parent: Instance, lightsParent: Instance, pos: Vector3, flameCol: Color3, scale: number)
	local s = scale
	makePart(parent, "BrazierBase", Vector3.new(3.0 * s, 1.6 * s, 3.0 * s), CFrame.new(pos + Vector3.new(0, 0.8 * s, 0)), Color3.fromRGB(30, 34, 48), Enum.Material.Basalt, { Collide = true })
	makePart(parent, "BrazierCol", Vector3.new(2.1 * s, 4.4 * s, 2.1 * s), CFrame.new(pos + Vector3.new(0, 3.8 * s, 0)), Color3.fromRGB(24, 28, 40), Enum.Material.Slate, { Collide = true })
	makePart(parent, "BrazierRim", Vector3.new(2.8 * s, 0.6 * s, 2.8 * s), CFrame.new(pos + Vector3.new(0, 6.2 * s, 0)), Color3.fromRGB(218, 168, 68), Enum.Material.Metal)
	local bowl = makePart(parent, "BrazierFlame", Vector3.new(1.8 * s, 0.9 * s, 1.8 * s), CFrame.new(pos + Vector3.new(0, 6.6 * s, 0)), flameCol, Enum.Material.Neon, { Shape = Enum.PartType.Ball })

	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(flameCol, Color3.new(1, 1, 1))
	pe.LightEmission = 0.95
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1 * s), NumberSequenceKeypoint.new(1, 0.1) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Rate = 18
	pe.Speed = NumberRange.new(2.8, 4.8)
	pe.SpreadAngle = Vector2.new(18, 18)
	pe.Parent = bowl

	local lHost = makePart(lightsParent, "BrazierLight", Vector3.new(0.4, 0.4, 0.4), CFrame.new(pos + Vector3.new(0, 7.6 * s, 0)), flameCol, Enum.Material.SmoothPlastic, { Trans = 1 })
	makePointLight(lHost, flameCol, 2.4, 48 * s, false)
end

local function createMarketPropsCluster(parent: Instance, lightsParent: Instance, pos: Vector3, yawDeg: number)
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart(parent, "CargoCrateA", Vector3.new(2.4, 2.2, 2.4), cf * CFrame.new(-1.4, 1.1, 0), Color3.fromRGB(132, 92, 54), Enum.Material.WoodPlanks, { Collide = true, CastShadow = true })
	makePart(parent, "CargoCrateB", Vector3.new(1.7, 1.6, 1.7), cf * CFrame.new(-1.3, 3.0, 0.1) * CFrame.Angles(0, 0.35, 0), Color3.fromRGB(148, 106, 64), Enum.Material.Wood, { Collide = true })
	makePart(parent, "MerchantBarrel", Vector3.new(1.9, 2.4, 1.9), cf * CFrame.new(1.4, 1.2, 0.4) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(110, 74, 44), Enum.Material.Wood, { Shape = Enum.PartType.Cylinder, Collide = true })
	-- Glowing Mana Potion & Gold Treasure Basket on top
	makePart(parent, "PotionCyan", Vector3.new(0.55, 0.9, 0.55), cf * CFrame.new(1.1, 2.7, 0.2), Color3.fromHex("#38BDF8"), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder })
	makePart(parent, "PotionGold", Vector3.new(0.55, 0.8, 0.55), cf * CFrame.new(1.8, 2.65, 0.5), Color3.fromHex("#FACC15"), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder })
	local lNode = makePart(lightsParent, "MarketClusterLight", Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(0, 4.2, 0), Color3.fromHex("#FDBA74"), Enum.Material.SmoothPlastic, { Trans = 1 })
	makePointLight(lNode, Color3.fromHex("#FDBA74"), 1.6, 36, false)
end

local function createRuneRing(parent: Instance, name: string, center: Vector3, radius: number, segments: number, segLen: number, segWidth: number, thickness: number, color: Color3, tiltXDeg: number?)
	local tilt = CFrame.Angles(math.rad(tiltXDeg or 0), 0, 0)
	for i = 1, segments do
		local angle = (i / segments) * math.pi * 2
		local offset = CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, radius)
		makePart(parent, name .. "_" .. tostring(i), Vector3.new(segLen, thickness, segWidth), CFrame.new(center) * tilt * offset, color, Enum.Material.Neon, { Trans = 0.14 })
	end
end

function LobbyDetailEnhancer.ApplyTwilightLighting()
	-- Single owner: MockWorldBuilder.setupDarkFantasyLighting(). This used to re-apply the old
	-- 17.62 dusk preset here and silently overwrote every tuned value at startup.
end

function LobbyDetailEnhancer.Enhance(lobby: Instance)
	if lobby:GetAttribute("LobbyDetailVersion") == LobbyDetailEnhancer.DETAIL_VERSION and lobby:FindFirstChild("LobbyEnhancementDetails") then
		LobbyDetailEnhancer.ApplyTwilightLighting()
		return
	end

	local existing = lobby:FindFirstChild("LobbyEnhancementDetails")
	if existing then
		existing:Destroy()
	end

	local mapLights = lobby:FindFirstChild("Map_Lights")
	if not mapLights then
		local f = Instance.new("Folder")
		f.Name = "Map_Lights"
		f.Parent = lobby
		mapLights = f
	else
		for _, ch in ipairs(mapLights:GetChildren()) do
			if string.sub(ch.Name, 1, 4) == "Enh_" then
				ch:Destroy()
			end
		end
	end

	local lightsSubFolder = Instance.new("Folder")
	lightsSubFolder.Name = "Enh_LobbyLights"
	lightsSubFolder.Parent = mapLights

	local detailRoot = Instance.new("Folder")
	detailRoot.Name = "LobbyEnhancementDetails"
	detailRoot.Parent = lobby

	LobbyDetailEnhancer.ApplyTwilightLighting()

	-- 1. GRAND SPAWN COMPASS MEDALLION (under SpawnLocation ~ (0, 2.7, 4))
	local spawnY = sampleWalkableGroundY(lobby, 0, 4, 2.65)
	local spawnCenter = Vector3.new(0, spawnY + 0.12, 4)
	createRuneRing(detailRoot, "SpawnOuterHalo", spawnCenter, 13.5, 24, 2.2, 0.42, 0.16, Color3.fromHex("#38BDF8"))
	createRuneRing(detailRoot, "SpawnInnerGold", spawnCenter, 9.2, 16, 1.8, 0.35, 0.16, Color3.fromHex("#FACC15"))
	for dirIdx = 0, 3 do
		local a = math.rad(dirIdx * 90)
		local spokeCF = CFrame.new(spawnCenter) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.04, 11.4)
		makePart(detailRoot, "SpawnCardinal_" .. tostring(dirIdx), Vector3.new(0.65, 0.18, 4.0), spokeCF, Color3.fromHex("#38BDF8"), Enum.Material.Neon, { Trans = 0.22 })
	end
	local spawnMoteAnchor = makePart(detailRoot, "SpawnMoteHost", Vector3.new(12, 0.2, 12), CFrame.new(spawnCenter + Vector3.new(0, 0.6, 0)), Color3.fromHex("#38BDF8"), Enum.Material.SmoothPlastic, { Trans = 1 })
	local spawnMotes = Instance.new("ParticleEmitter")
	spawnMotes.Color = ColorSequence.new(Color3.fromHex("#38BDF8"), Color3.fromHex("#FACC15"))
	spawnMotes.LightEmission = 0.9
	spawnMotes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) })
	spawnMotes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	spawnMotes.Lifetime = NumberRange.new(2.2, 3.8)
	spawnMotes.Rate = 10
	spawnMotes.Speed = NumberRange.new(0.6, 1.8)
	spawnMotes.Parent = spawnMoteAnchor

	local spawnLightHost = makePart(lightsSubFolder, "SpawnAmbientLight", Vector3.new(0.4, 0.4, 0.4), CFrame.new(spawnCenter + Vector3.new(0, 11, 0)), Color3.fromHex("#BAE6FD"), Enum.Material.SmoothPlastic, { Trans = 1 })
	makePointLight(spawnLightHost, Color3.fromHex("#7DD3FC"), 1.6, 54, false)

	-- 2. ORNATE ARCANE WAYFINDING STREETLAMPS along key lobby roads & bridges
	local lampSpecs = {
		{ X = -10, Z = -20, Yaw = 90,  Color = Color3.fromHex("#38BDF8"), FallbackY = 4.2 },
		{ X = 8,   Z = -20, Yaw = -90, Color = Color3.fromHex("#38BDF8"), FallbackY = 4.2 },
		{ X = -10, Z = -46, Yaw = 90,  Color = Color3.fromHex("#38BDF8"), FallbackY = 8.0 },
		{ X = 8,   Z = -46, Yaw = -90, Color = Color3.fromHex("#38BDF8"), FallbackY = 8.0 },
		{ X = 32,  Z = -2,  Yaw = 0,   Color = Color3.fromHex("#FBBF24"), FallbackY = 5.0 },
		{ X = 70,  Z = -9,  Yaw = 180, Color = Color3.fromHex("#A855F7"), FallbackY = 5.5 },
		{ X = 30,  Z = 68,  Yaw = 0,   Color = Color3.fromHex("#FBBF24"), FallbackY = 4.5 },
		{ X = 68,  Z = 68,  Yaw = 180, Color = Color3.fromHex("#4ADE80"), FallbackY = 4.5 },
		{ X = -34, Z = 22,  Yaw = 45,  Color = Color3.fromHex("#FDBA74"), FallbackY = 3.0 },
		{ X = -54, Z = 16,  Yaw = -45, Color = Color3.fromHex("#FDBA74"), FallbackY = 2.8 },
		{ X = -36, Z = -18, Yaw = 135, Color = Color3.fromHex("#FB923C"), FallbackY = 6.0 },
		{ X = -84, Z = 36,  Yaw = 0,   Color = Color3.fromHex("#FDBA74"), FallbackY = 3.0 },
	}
	for _, ls in ipairs(lampSpecs) do
		local gy = sampleWalkableGroundY(lobby, ls.X, ls.Z, ls.FallbackY)
		createOrnateLanternPost(detailRoot, lightsSubFolder, Vector3.new(ls.X, gy, ls.Z), ls.Yaw, ls.Color)
	end

	-- 3. CHALLENGE TOWER ENTRANCE BRAZIERS & SKYWARD HALO RING
	local towerBrazierCoords = {
		{ X = -14, Z = -56, Y = 11.2, Scale = 1.15 },
		{ X = 9,   Z = -56, Y = 11.2, Scale = 1.15 },
		{ X = -15, Z = -96, Y = 22.0, Scale = 1.25 },
		{ X = 10,  Z = -96, Y = 22.0, Scale = 1.25 },
	}
	for _, tb in ipairs(towerBrazierCoords) do
		local gy = sampleWalkableGroundY(lobby, tb.X, tb.Z, tb.Y)
		createBrazierPillar(detailRoot, lightsSubFolder, Vector3.new(tb.X, gy, tb.Z), Color3.fromHex("#38BDF8"), tb.Scale)
	end
	createRuneRing(detailRoot, "TowerSpireHalo", Vector3.new(-2.6, 86, -128), 38, 28, 5.2, 1.3, 0.85, Color3.fromHex("#38BDF8"), 6)
	addLandmarkBillboard(detailRoot, Vector3.new(-2.6, 62, -104), "CHALLENGE TOWER", "FLOORS 1 - 60 • BOSS RAIDS", Color3.fromHex("#38BDF8"), 280, 22)

	-- 4. SUMMONING SANCTUARY ETHEREAL PIT WISPS & PERIMETER TORCHES (no solid beam cylinder)
	local summonCenter = Vector3.new(109.5, 11.2, -72.8)
	local portalVortexHost = makePart(detailRoot, "SummonPortalVortexHost", Vector3.new(12, 0.2, 12), CFrame.new(summonCenter + Vector3.new(0, 0.4, 0)), Color3.fromHex("#A855F7"), Enum.Material.SmoothPlastic, { Trans = 1 })
	local beamEmitter = Instance.new("ParticleEmitter")
	beamEmitter.Color = ColorSequence.new(Color3.fromHex("#C084FC"), Color3.fromHex("#38BDF8"))
	beamEmitter.LightEmission = 0.9
	beamEmitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.36), NumberSequenceKeypoint.new(1, 0) })
	beamEmitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.30), NumberSequenceKeypoint.new(1, 1) })
	beamEmitter.Lifetime = NumberRange.new(1.8, 3.2)
	beamEmitter.Rate = 14
	beamEmitter.Speed = NumberRange.new(2.2, 4.5)
	beamEmitter.EmissionDirection = Enum.NormalId.Top
	beamEmitter.Parent = portalVortexHost

	createRuneRing(detailRoot, "SummonMagicRingA", summonCenter + Vector3.new(0, 1.4, 0), 11.5, 20, 2.2, 0.32, 0.16, Color3.fromHex("#C084FC"), 0)

	for _, sc in ipairs({ { X = 80, Z = -60 }, { X = 100, Z = -36 } }) do
		local gy = sampleWalkableGroundY(lobby, sc.X, sc.Z, 7.0)
		createBrazierPillar(detailRoot, lightsSubFolder, Vector3.new(sc.X, gy, sc.Z), Color3.fromHex("#C084FC"), 0.95)
	end
	local sumLightHost = makePart(lightsSubFolder, "SummonCoreLight", Vector3.new(0.4, 0.4, 0.4), CFrame.new(summonCenter + Vector3.new(0, 8, 0)), Color3.fromHex("#C084FC"), Enum.Material.SmoothPlastic, { Trans = 1 })
	makePointLight(sumLightHost, Color3.fromHex("#C084FC"), 2.4, 54, false)
	addLandmarkBillboard(detailRoot, Vector3.new(109.5, 34, -72.8), "SUMMON SANCTUARY", "HOURLY BANNER & MYTHICS", Color3.fromHex("#C084FC"), 240, 16)

	-- 5. UPGRADE ROTUNDA CONDUITS, CLOSE-RANGE SUB-STATION MARKERS & CHERRY BLOSSOMS
	local rotundaStations = {
		{ Pos = Vector3.new(107, 4.5, 72),     Col = Color3.fromHex("#38BDF8"), Name = "SOUL TOWER", Sub = "Global Base Level" },
		{ Pos = Vector3.new(119.25, 6.0, 72),  Col = Color3.fromHex("#FB7185"), Name = "EVOLUTION",  Sub = "Awaken S-Rank" },
		{ Pos = Vector3.new(106.65, 5.5, 86.7),Col = Color3.fromHex("#C084FC"), Name = "POTENTIAL",  Sub = "Rank & Traits" },
		{ Pos = Vector3.new(107, 5.5, 57.65),  Col = Color3.fromHex("#4ADE80"), Name = "CRAFT ALTAR",Sub = "Mythic & Secret" },
	}
	for idx, st in ipairs(rotundaStations) do
		createRuneRing(detailRoot, "RotundaStationHalo_" .. tostring(idx), Vector3.new(st.Pos.X, st.Pos.Y + 0.15, st.Pos.Z), 4.8, 12, 1.5, 0.30, 0.15, st.Col)
		local rLight = makePart(lightsSubFolder, "RotundaStationLight_" .. tostring(idx), Vector3.new(0.4, 0.4, 0.4), CFrame.new(st.Pos + Vector3.new(0, 6, 0)), st.Col, Enum.Material.SmoothPlastic, { Trans = 1 })
		makePointLight(rLight, st.Col, 1.9, 34, false)
		addLandmarkBillboard(detailRoot, st.Pos + Vector3.new(0, 9.5, 0), st.Name, st.Sub, st.Col, 45, 7.2)
	end
	addLandmarkBillboard(detailRoot, Vector3.new(108.4, 24, 72.5), "UPGRADE ROTUNDA", "SOUL TOWER • CRAFT • EVOLVE", Color3.fromHex("#4ADE80"), 250, 17)

	-- 6. MARKET SQUARE PROPS & BLACKSMITH FORGE SPARKS + OVERHEAD SIGNS
	local marketClusters = {
		{ X = -72, Z = 48, Yaw = 25, FallbackY = 2.4 },
		{ X = -58, Z = 38, Yaw = -35, FallbackY = 2.4 },
		{ X = -78, Z = 32, Yaw = 70, FallbackY = 2.5 },
	}
	for _, mc in ipairs(marketClusters) do
		local gy = sampleWalkableGroundY(lobby, mc.X, mc.Z, mc.FallbackY)
		createMarketPropsCluster(detailRoot, lightsSubFolder, Vector3.new(mc.X, gy, mc.Z), mc.Yaw)
	end
	addLandmarkBillboard(detailRoot, Vector3.new(-65, 22, 43), "MARKET SQUARE", "VILLAGE TRADE & MERCHANTS", Color3.fromHex("#FBBF24"), 210, 15)

	local forgeFrontY = sampleWalkableGroundY(lobby, -48, -32, 8.15)
	createBrazierPillar(detailRoot, lightsSubFolder, Vector3.new(-44, forgeFrontY, -28), Color3.fromHex("#FB923C"), 0.95)
	addLandmarkBillboard(detailRoot, Vector3.new(-54, 27, -38), "BLACKSMITH FORGE", "CRAFT & ENHANCE GEAR +7", Color3.fromHex("#FB923C"), 240, 16)

	-- 7. LUSH ANIME CHERRY BLOSSOMS, SAKURA SHRUBS & VILLAGE GARDEN ACCENTS
	local blossomSpots = {
		{ X = 85,  Z = 56, Col = Color3.fromHex("#F472B6"), Scale = 1.65, FallbackY = 4.5 },
		{ X = 84,  Z = 88, Col = Color3.fromHex("#FBCFE8"), Scale = 1.50, FallbackY = 4.5 },
		{ X = 128, Z = 52, Col = Color3.fromHex("#F472B6"), Scale = 1.60, FallbackY = 5.0 },
		{ X = 78,  Z = -42,Col = Color3.fromHex("#C084FC"), Scale = 1.45, FallbackY = 5.5 },
		{ X = 28,  Z = 18, Col = Color3.fromHex("#F472B6"), Scale = 1.35, FallbackY = 2.8 },
		{ X = -26, Z = 16, Col = Color3.fromHex("#F472B6"), Scale = 1.35, FallbackY = 2.8 },
		{ X = -42, Z = 44, Col = Color3.fromHex("#FACC15"), Scale = 1.25, FallbackY = 2.5 },
		{ X = -92, Z = 54, Col = Color3.fromHex("#F472B6"), Scale = 1.50, FallbackY = 3.5 },
		{ X = -24, Z = -34,Col = Color3.fromHex("#38BDF8"), Scale = 1.25, FallbackY = 7.0 },
		{ X = 22,  Z = -34,Col = Color3.fromHex("#38BDF8"), Scale = 1.25, FallbackY = 7.0 },
	}
	for _, bs in ipairs(blossomSpots) do
		local gy = sampleWalkableGroundY(lobby, bs.X, bs.Z, bs.FallbackY)
		createBlossomShrub(detailRoot, Vector3.new(bs.X, gy, bs.Z), bs.Col, bs.Scale)
	end

	-- 8. RIVER LILYPADS, LOTUS BLOOMS & WATERFALL MIST
	local riverLilies = {
		Vector3.new(52, -1.3, -42),
		Vector3.new(56, -1.3, -24),
		Vector3.new(50, -1.3, 18),
		Vector3.new(55, -1.3, 38),
		Vector3.new(47, -1.3, 56),
		Vector3.new(51, -1.3, 94),
	}
	for idx, lPos in ipairs(riverLilies) do
		makePart(detailRoot, "Lilypad_" .. tostring(idx), Vector3.new(0.18, 2.8, 2.8), CFrame.new(lPos) * CFrame.Angles(0, idx * 0.8, math.rad(90)), Color3.fromHex("#16A34A"), Enum.Material.Grass, { Shape = Enum.PartType.Cylinder })
		makePart(detailRoot, "LotusBloom_" .. tostring(idx), Vector3.new(0.85, 0.55, 0.85), CFrame.new(lPos + Vector3.new(0, 0.25, 0)), Color3.fromHex("#F9A8D4"), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	end

	local mistPad = makePart(detailRoot, "RiverWaterfallMistHost", Vector3.new(18, 1, 14), CFrame.new(55, 0.5, -126), Color3.fromHex("#BAE6FD"), Enum.Material.SmoothPlastic, { Trans = 1 })
	local mist = Instance.new("ParticleEmitter")
	mist.Color = ColorSequence.new(Color3.fromHex("#E0F2FE"), Color3.fromHex("#7DD3FC"))
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.8), NumberSequenceKeypoint.new(1, 5.5) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(1, 1) })
	mist.Lifetime = NumberRange.new(2.2, 3.6)
	mist.Rate = 8
	mist.Speed = NumberRange.new(1.2, 2.8)
	mist.Parent = mistPad

	lobby:SetAttribute("LobbyDetailVersion", LobbyDetailEnhancer.DETAIL_VERSION)
end

return LobbyDetailEnhancer
