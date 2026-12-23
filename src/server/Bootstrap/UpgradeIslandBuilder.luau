--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Lobby = require(ReplicatedStorage.Shared.GameConfig).Lobby
local SummonSanctuaryBuilder = require(script.Parent.SummonSanctuaryBuilder)

local V = Vector3.new
local CF = CFrame.new
local LANDING = Lobby.UpgradePosition
local CENTER = LANDING + V(0, 0, 70)
-- ArcadiaStair rises six studs before the district's terrace scale is applied.
local TOWER_HEIGHT = 6 * 2.75
local WING_HEIGHT = 6 * 1.89
local GOLD = Color3.fromHex("FFD575")
local VIOLET = Color3.fromHex("C195FF")
local AMBER = Color3.fromHex("FFAB58")
local UpgradeIslandBuilder = {}

local function yaw(degrees: number): CFrame
	return CFrame.Angles(0, math.rad(degrees), 0)
end

local function solid(parent: Instance, at: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = "Collision"
	p.Size = size
	p.CFrame = at
	p.Anchored = true
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

-- Mirror the authored north shore, including its 96-section rim, paths and stair ramps.
-- Only static scenery comes across. Summon interactables stay on their own island.
local function terrain(island: Model, sanctuary: Instance)
	local origin = sanctuary:GetAttribute("Center")
	assert(typeof(origin) == "Vector3", "Missing Astral Reach center")
	island.WorldPivot = CF(origin)
	local highlands = sanctuary.Highlands:Clone()
	highlands.Parent = island
	sanctuary.Meadow:Clone().Parent = island
	sanctuary.FloatingIslets:Clone().Parent = island
	for _, item in sanctuary.District:GetChildren() do
		if item.Name == "StairTerrace" or item.Name == "Banks" or item.Name == "Cascade" or item.Name == "Spring" then
			item:Clone().Parent = island
		end
	end
	-- Remove lamps buried inside the three raised courts.
	for _, p in highlands:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if
			p.Name == "Lantern"
			or p.Name == "Light"
			or p.Name == "Grass"
			or (p.Name == "Collision" and p.Size.Y == 8)
		then
			local q = p.Position - origin
			if
				(math.abs(q.X) < 25 and q.Z < -100 and q.Z > -225)
				or (math.abs(q.Z) < 25 and math.abs(q.X) > 106 and math.abs(q.X) < 195)
			then
				p:Destroy()
			end
		end
	end
	island:PivotTo(CF(CENTER) * yaw(180))
	island.WorldPivot = CF(CENTER)
end

local function district(island: Model, kit: Instance)
	local patina = island.Highlands.SkyShelf:FindFirstChildOfClass("SurfaceAppearance")
	local function mesh(name: string, at: CFrame, scale: number | Vector3, tint: Color3?): MeshPart
		local source = kit:FindFirstChild(name)
		assert(source and source:IsA("MeshPart"), name)
		local p = source:Clone()
		local s = if typeof(scale) == "number" then V(scale, scale, scale) else scale
		p.Size = source.Size * s
		-- ReachPrototypes store the mesh center relative to the authored base.
		p.CFrame = CF(CENTER) * at * CF(source.Position * s)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = name ~= "Iris" and name ~= "Lotus" and name ~= "TravertineLane" and name ~= "Windrose"
		if patina then
			local surface = patina:Clone()
			surface.Color = tint or Color3.fromHex("FAE4D7")
			p.Color = surface.Color
			surface.Parent = p
		end
		p.Parent = island
		return p
	end

	local function block(at: CFrame, size: Vector3)
		solid(island, CF(CENTER) * at, size)
	end

	local function gem(name: string, at: CFrame, scale: number, color: Color3)
		local crystal = mesh(name, at, scale, color)
		crystal:SetAttribute("FloatSpeed", 1.35)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = 1.4
		light.Range = 24
		light.Parent = crystal
		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(color)
		sparks.LightEmission = 0.75
		sparks.Rate = 6
		sparks.Lifetime = NumberRange.new(1, 2)
		sparks.Speed = NumberRange.new(1, 3)
		sparks.Size = NumberSequence.new(0.45, 0)
		sparks.Parent = crystal
	end

	-- Five 64-stud spans meet the plaza at Z=290 and the island road at Z=610.
	local bridge = CF(0, 0.18, -391)
	for i = -2, 2 do
		mesh("Causeway", bridge * CF(0, 0, i * 64), 1)
	end
	block(bridge * CF(0, -1, 0), V(32, 2, 320.1))
	for _, side in { -1, 1 } do
		block(bridge * CF(side * 16, 2, 0), V(2.1, 4.6, 320))
		mesh("Standards", bridge * CF(0, 0, side * 111), 1)
	end
	mesh("Torii", bridge, 1.45)
	for _, gate in { { -199, 1.95 }, { -131, 1.55 }, { -39, 1.75 } } do
		local z, scale = gate[1], gate[2]
		mesh("Torii", CF(0, 0.12, z), scale)
		for _, side in { -1, 1 } do
			block(CF(side * 11 * scale, 8, z), V(2.25, 16, 2.25) * scale)
		end
	end

	-- Soul Tower. The central court is left open from the gate to the foot of the stairs.
	mesh("Windrose", CF(0, 0.2, 0), V(3.8, 1, 3.8))
	local throne = CF(0, TOWER_HEIGHT, 166)
	mesh("Pagoda", throne, V(2.9, 3.35, 2.6))
	mesh("Windrose", throne * CF(0, 0.22, 0), V(3.6, 1, 3.6))
	for _, x in { -14, -9, 0, 9, 14 } do
		for _, z in { -11, 11 } do
			block(throne * CF(x * 2.9, 21, z * 2.6), V(5, 42, 5))
		end
	end
	local crown = CF(0, 201, 166)
	mesh("Orbit0", crown, 2.1):SetAttribute("WheelSpeed", 0.12)
	mesh("Astrolabe", crown * CFrame.Angles(math.rad(19), 0, math.rad(-14)), 0.98):SetAttribute("OrbitSpeed", 0.19)
	gem("WishingStone", crown, 3.5, VIOLET)

	local function altar(at: CFrame, color: Color3)
		mesh("HeliosPlinth", at, 0.85)
		block(at * CF(0, 2, 0), V(8, 4, 8))
		local focus = at * CF(0, 12.5, 0)
		mesh("Orbit2", focus, 0.48):SetAttribute("WheelSpeed", 0.38)
		gem("Polaris", focus, 0.63, color)
	end
	altar(CF(0, TOWER_HEIGHT, 122), GOLD)

	local function grove(name: string, x: number, z: number, scale: number)
		local at = CF(x, -0.24, z) * yaw(x + z)
		mesh(name, at, scale)
		block(at * CF(0, 6, 0), V(2.6 * scale, 12, 2.6 * scale))
		mesh("Moss", at * CF(-5 * scale, 0, 0), 0.92)
		mesh("Lotus", at * CF(3, 0, 5 * scale), 1.18)
	end

	local function villa(name: string, at: CFrame)
		mesh("TravertineLane", at * CF(0, 0.02, -5), V(1.68, 1, 1.32))
		mesh(name, at, 1.45)
		block(at * CF(0, 13, 0), V(31, 26, 24))
		mesh("Lotus", at * CF(-12, 0, -17), 0.94)
		mesh("Bench", at * CF(13, 0, -18), 1.1)
	end

	for _, side in { -1, 1 } do
		-- Facing halls sit behind the two altars, leaving a clear landing at each stair head.
		local hall = CF(side * 160, WING_HEIGHT, -6) * yaw(side * 90)
		if side == 1 then
			mesh("Dojo", hall, 1.74)
			block(hall * CF(0, 1.24, 0), V(59, 2.48, 40))
			block(hall * CF(0, 0.7, -22), V(28, 1.4, 4))
			block(hall * CF(0, 13, 17), V(54, 26, 2))
			for _, s in { -1, 1 } do
				block(hall * CF(s * 26, 13, 0), V(2, 26, 35))
				block(hall * CF(s * 8.7, 13, -17.4), V(2.3, 26, 2.3))
			end
		else
			mesh("TeaHouse", hall, 2.16)
			block(hall * CF(0, 19, 0), V(52, 38, 37))
		end
		altar(CF(side * 123, WING_HEIGHT, -6) * yaw(side * 90), if side == 1 then VIOLET else AMBER)
		local pavilion = CF(side * 108, 10.02, -117) * yaw(side * 42)
		mesh("Rotunda", pavilion, 1.93)
		mesh("TempleBell", pavilion, 1.15)
		block(pavilion * CF(0, 8, 0), V(16, 16, 7))

		local tower = CF(side * 93, -0.2, 158)
		mesh("Belfry", tower, 2.35)
		block(tower * CF(0, 22, 0), V(37, 44, 37))
		mesh("RoyalPennon", throne * CF(side * 15, 29, 29), 0.86)
		mesh("Brazier", throne * CF(side * 29, 0, -42), 1.27)
		mesh("Iris", throne * CF(side * 39, 0, -34), 1.25)
		mesh("LanternLine", CF(side * 35, 0, -148) * yaw(90), 1.58)
		mesh("LanternLine", CF(side * 35, 0, -87) * yaw(90), 1.58)
		local bell = CF(side * 138, 0, 46) * yaw(side * 65)
		mesh("TempleBell", bell, 1.32)
		block(bell * CF(0, 9, 0), V(18, 18, 9))
		for _, z in { -25, 25 } do
			local base = CF(side * 53, 0, z)
			mesh("Petals", base, 1.03)
			gem("WishingStone", base * CF(0, 12, 0), 1, if side == 1 then VIOLET else AMBER)
			block(base * CF(0, 2, 0), V(8, 4, 8))
		end

		villa("PlumHouse", CF(side * 102, 0, -192) * yaw(side * 145))
		villa("BlueInn", CF(side * 187, 0, -90) * yaw(side * 117))
		villa("JadeVilla", CF(side * 186, 0, 88) * yaw(side * 56))
		grove("Cedars", side * 36, -231, 1.4)
		grove("Maple", side * 49, -188, 1.7)
		grove("Cherry", side * 135, -166, 1.58)
		grove("Sakura", side * 55, -121, 1.35)
		grove("Cherry", side * 46, -76, 1.95)
		grove("Sakura", side * 95, -51, 1.72)
		grove("Maple", side * 211, -46, 1.95)
		grove("Cedars", side * 229, -29, 1.36)
		grove("Cherry", side * 144, -64, 1.56)
		grove("Sakura", side * 211, 45, 1.79)
		grove("Maple", side * 46, 88, 1.46)
		grove("Cherry", side * 133, 77, 1.75)
		grove("Sakura", side * 81, 117, 1.36)
		grove("Cedars", side * 49, 229, 1.65)
		grove("Maple", side * 82, 202, 1.56)
		grove("Cedars", side * 121, 181, 1.82)
		for _, z in { -187, -141, -91, -59, 75 } do
			mesh("Iris", CF(side * 26, -0.2, z) * yaw(side * 25), 1.12)
		end
	end
end

function UpgradeIslandBuilder.Build(forceRebuild: boolean?)
	local old = Workspace:FindFirstChild("UpgradeIsland")
	if old and not forceRebuild then
		return
	end
	local island = Instance.new("Model")
	island.Name = "UpgradeIsland"
	island.WorldPivot = CF(CENTER)
	island:SetAttribute("Center", CENTER)

	local kit = ServerStorage:FindFirstChild("ReachPrototypes")
	local sanctuary = Workspace:FindFirstChild("SummonSanctuary")
	local raised = false
	if kit and sanctuary and sanctuary:GetAttribute("AstralReach") then
		terrain(island, sanctuary)
		district(island, kit)
		island:SetAttribute("AstralReach", true)
		raised = true
	else
		-- Keep stations reachable in Rojo-only test places without the authored lobby.
		local floor = solid(island, CF(CENTER - Vector3.yAxis * 2), V(4, 376, 376))
		floor.Shape = Enum.PartType.Cylinder
		floor.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		floor.Material = Enum.Material.Slate
		floor.Transparency = 0
	end

	local folder = Instance.new("Folder")
	folder.Name = "TeleportPads"
	folder.Parent = island
	local function createPad(name: string, pos: Vector3, destPos: Vector3, lookDir: Vector3, color: Color3)
		local pad = Instance.new("Part")
		pad.Name = name
		pad.Shape = Enum.PartType.Cylinder
		pad.Size = V(0.6, 9, 9)
		pad.CFrame = CF(pos) * CFrame.Angles(0, 0, math.pi / 2)
		pad.Anchored = true
		pad.CanCollide = false
		pad.Material = Enum.Material.Neon
		pad.Color = color
		pad.Transparency = 0.3
		pad.Parent = folder

		local att = Instance.new("Attachment")
		att.Name = name .. "Attachment"
		att.Position = V(0.3, 0, 0)
		att.Parent = pad
		local motes = Instance.new("ParticleEmitter")
		motes.Name = "TeleportMotes"
		motes.Color = ColorSequence.new(color)
		motes.LightEmission = 0.35
		motes.Rate = 4
		motes.Lifetime = NumberRange.new(1, 2)
		motes.Speed = NumberRange.new(0.3, 0.8)
		motes.Size = NumberSequence.new(0.4)
		motes.Parent = att

		pad.Touched:Connect(function(hit: BasePart)
			local character = hit.Parent
			if not character or not character:IsA("Model") then
				return
			end
			local player = Players:GetPlayerFromCharacter(character)
			if not player or player:GetAttribute("InFloor1Battle") == true then
				return
			end
			local now = os.clock()
			local last = player:GetAttribute("_IslandTpAt") :: number?
			if last and now - last < 1.5 then
				return
			end
			local hrp = character:FindFirstChild("HumanoidRootPart")
			if not hrp or not hrp:IsA("BasePart") or (hrp.Position - pos).Magnitude > 10 then
				return
			end
			player:SetAttribute("_IslandTpAt", now)
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			hrp.CFrame = CFrame.lookAt(destPos, destPos + lookDir)
		end)
	end
	createPad("PlazaToUpgradePad", V(360, 140.3, 108), LANDING + V(0, 4, 0), Vector3.zAxis, Color3.fromHex("38BDF8"))
	createPad("UpgradeToPlazaPad", LANDING + V(10, 0.3, -12), V(360, 144, 98), -Vector3.zAxis, GOLD)

	if old then
		old:Destroy()
	end
	island.Parent = Workspace
	local wingHeight = if raised then WING_HEIGHT else 0
	local towerHeight = if raised then TOWER_HEIGHT else 0
	local function prompt(name: string, kind: string, object: string, action: string, title: string, position: Vector3)
		local sign =
			SummonSanctuaryBuilder.EnsureStationPrompt(island.Name, name, kind, object, action, title, position)
		if sign and raised then
			sign.StudsOffsetWorldSpace = V(0, 15, 0)
			sign.Size = UDim2.fromScale(29, 4)
			sign.MaxDistance = 210
		end
	end
	prompt(
		"TraitAltarPrompt",
		"Traits",
		"Trait Altar",
		"Roll Unit Traits",
		"TRAIT ALTAR",
		CENTER + V(116, wingHeight + 3, -6)
	)
	prompt(
		"SoulTowerPrompt",
		"SoulTower",
		"Soul Tower",
		"Upgrade Soul Tower",
		"SOUL TOWER",
		CENTER + V(0, towerHeight + 3, 115)
	)
	prompt(
		"EvolutionPrompt",
		"Evolution",
		"Evolution Hall",
		"Evolve & Upgrade",
		"EVOLUTION & AWAKENING",
		CENTER + V(-116, wingHeight + 3, -6)
	)
	prompt(
		"StatRerollPrompt",
		"StatReroll",
		"Stat Potential",
		"Reroll Unit Stats",
		"STAT POTENTIAL",
		CENTER + V(53, 3, 25)
	)
end

function UpgradeIslandBuilder.BuildIfMissing()
	UpgradeIslandBuilder.Build(false)
end

return UpgradeIslandBuilder
