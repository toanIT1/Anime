--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local GridPathfinder = require(ReplicatedStorage.Shared.GridPathfinder)

local ArenaThemeBuilder = {}

local GRID_ROWS = GameConfig.Tower.Grid.Rows
local GRID_COLS = GameConfig.Tower.Grid.Cols
local TILE_SIZE = GameConfig.Tower.Grid.TileSize
local boardW, boardD = GRID_COLS * TILE_SIZE, GRID_ROWS * TILE_SIZE
local X, Z = boardW / 2 + 8, boardD / 2 + 7
local ATELIER_FLOOR_PIVOT_Y_OFFSET = -1.61
local ATELIER_BALCONY_X_OFFSET = -51
local ATELIER_BALCONY_Y_OFFSET = 7.2
local FALLBACK_BALCONY_X_OFFSET = -(boardW / 2 + 10)
local FALLBACK_BALCONY_Y_OFFSET = 6.5
local ACTIVE_BLENDER_FOLDER_NAME = "ActiveBlenderArenas"

local V, R, M = Vector3.new, CFrame.Angles, Enum.Material
local neon = M.Neon
local sides = { -1, 1 }

type Kind =
	"CraterRuins"
	| "HarborDeck"
	| "ShibuyaNeon"
	| "FoundryMagma"
	| "GoldVault"
	| "StormGorge"
	| "SoulCrypt"
	| "CursedTorii"
	| "VoidSpire"
	| "AstralCitadel"
	| "EclipseRing"

local function theme(kind: Kind, floor: Enum.Material, border: Enum.Material, obstacle: Enum.Material, colors: string)
	local c = string.split(colors, " ")
	return {
		DecorKind = kind,
		FloorMaterial = floor,
		BorderMaterial = border,
		ObstacleMaterial = obstacle,
		FloorColor = Color3.fromHex(c[1]),
		SubFloorColor = Color3.fromHex(c[2]),
		BorderColor = Color3.fromHex(c[3]),
		AccentColor = Color3.fromHex(c[4]),
		SecondaryAccent = Color3.fromHex(c[5]),
		ObstacleColor = Color3.fromHex(c[6]),
	}
end

-- Floor, foundation, frame, light, contrast, obstacle
type Theme = typeof(theme("GoldVault", M.Marble, M.Metal, M.Marble, ""))

local THEMES: { [string]: Theme } = {
	Tower_Ch1_Wastes = theme(
		"CraterRuins",
		M.Sandstone,
		M.Rock,
		M.Sandstone,
		"c49060 59312a 894735 ffb540 62eaff a46344"
	),
	Tower_Ch2_Harbor = theme(
		"HarborDeck",
		M.WoodPlanks,
		M.Wood,
		M.WoodPlanks,
		"a27048 44302b 623723 189ab4 ffc861 875331"
	),
	Tower_Ch3_Shibuya = theme(
		"ShibuyaNeon",
		M.Asphalt,
		M.Metal,
		M.Concrete,
		"373950 17172d 595370 39edff ff389f 4d5267"
	),
	Raid_CopperFoundry = theme(
		"FoundryMagma",
		M.DiamondPlate,
		M.CorrodedMetal,
		M.Basalt,
		"59433e 241923 b46239 ff580c ffcd53 433841"
	),
	Raid_GoldenVault = theme("GoldVault", M.Marble, M.Metal, M.Marble, "ece0bd 453029 e9a630 ffe677 14fabb 376358"),
	Raid_SaiyanCrater = theme(
		"CraterRuins",
		M.CrackedLava,
		M.Basalt,
		M.Rock,
		"704139 270f24 442134 ff4314 ffe956 532a28"
	),
	Raid_MythrilGorge = theme("StormGorge", M.Slate, M.Metal, M.Ice, "385578 121f44 234396 41fffa 307aff 639cd8"),
	Raid_GrandLineArmada = theme(
		"HarborDeck",
		M.WoodPlanks,
		M.Metal,
		M.Metal,
		"563539 191d35 dba54b 1356a3 ffb239 394462"
	),
	Raid_SoulSanctuary = theme("SoulCrypt", M.Slate, M.Marble, M.Slate, "344c48 10252a 648678 49ffd2 c0ff92 275d56"),
	Raid_ShibuyaShrine = theme("CursedTorii", M.Asphalt, M.Wood, M.Slate, "312532 160e20 971733 ff215b ad53ff 611937"),
	Raid_VoidAbyssRift = theme("VoidSpire", M.Basalt, M.Glass, M.Glass, "271d40 100925 361964 b535ff f673ff 1d1033"),
	Raid_AstralRelicCitadel = theme(
		"AstralCitadel",
		M.Marble,
		M.Metal,
		M.Marble,
		"e1eafa 324574 eab754 74deff fff398 fff5dd"
	),
	Raid_EclipseNexus = theme("EclipseRing", M.Glass, M.Metal, M.Basalt, "211b30 090820 ed9978 ff7967 ffe5ae 392843"),
}

local function findBlenderContainer(): Instance?
	return ServerStorage:FindFirstChild("BlenderArenaTemplates")
		or ServerStorage:FindFirstChild("BlenderScenes")
		or ReplicatedStorage:FindFirstChild("BlenderScenes")
end

local function findBlenderTemplate(themeId: string): Folder?
	local container = findBlenderContainer()
	if not container then
		return nil
	end
	local direct = container:FindFirstChild(themeId)
	if direct and direct:IsA("Folder") then
		return direct
	end
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("Folder") and child:GetAttribute("Theme") == themeId then
			return child
		end
	end
	return nil
end

local function ensureActiveBlenderFolder(container: Instance): Folder
	local existing = ReplicatedStorage:FindFirstChild(ACTIVE_BLENDER_FOLDER_NAME)
	local folder: Folder
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = ACTIVE_BLENDER_FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	-- Replicate shared Grain & Patina textures once across the entire session
	for _, texName in ipairs({ "Grain", "Patina" }) do
		if not folder:FindFirstChild(texName) then
			local srcTex = container:FindFirstChild(texName)
			if srcTex and srcTex:IsA("StringValue") then
				srcTex:Clone().Parent = folder
			end
		end
	end
	return folder
end

local function cleanupActiveBlenderBundle(arenaId: string)
	local activeRoot = ReplicatedStorage:FindFirstChild(ACTIVE_BLENDER_FOLDER_NAME)
	if activeRoot then
		local bundle = activeRoot:FindFirstChild(arenaId)
		if bundle then
			bundle:Destroy()
		end
	end
end

local function findAtelierContainer(): Instance?
	return ServerStorage:FindFirstChild("ArenaTemplates")
		or ServerStorage:FindFirstChild("AnimeMultiverseSquad_13_Arenas_Atelier")
end

local function findAtelierTemplate(themeId: string): Model?
	local container = findAtelierContainer()
	if not container then
		return nil
	end
	local candidate = container:FindFirstChild(themeId)
	if candidate and candidate:IsA("Model") then
		return candidate
	end
	return nil
end

local function findPatinaSwatch(container: Instance): SurfaceAppearance?
	local direct = container:FindFirstChild("Patina")
	if direct and direct:IsA("SurfaceAppearance") then
		return direct
	end
	local reachDetails = container:FindFirstChild("ReachDetails")
	if reachDetails then
		local nested = reachDetails:FindFirstChild("Patina")
		if nested and nested:IsA("SurfaceAppearance") then
			return nested
		end
	end
	return nil
end

local function attachReachDetails(arena: Model, container: Instance)
	if arena:FindFirstChild("AstralDetails") then
		return
	end
	local markers = arena:FindFirstChild("09_Reach")
	if not markers or not markers:IsA("Folder") then
		return
	end
	local kit = ServerStorage:FindFirstChild("ReachPrototypes")
	local swatch = findPatinaSwatch(container)
	if not kit or not swatch then
		return
	end

	local originPivot = arena:GetPivot()
	local props = Instance.new("Folder")
	props.Name = "AstralDetails"
	local frescoId = swatch:GetAttribute("Fresco")

	for _, marker in ipairs(markers:GetChildren()) do
		if not marker:IsA("CFrameValue") then
			continue
		end
		local template = kit:FindFirstChild(marker.Name)
		if not template or not template:IsA("MeshPart") or not template.Archivable then
			continue
		end
		local dims = marker:GetAttribute("Dimensions")
		local tint = marker:GetAttribute("Tint")
		if typeof(dims) ~= "Vector3" or typeof(tint) ~= "Color3" then
			continue
		end
		local mesh = template:Clone()
		mesh:ClearAllChildren()
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.CanQuery = false
		mesh.CastShadow = marker:GetAttribute("Shadow") == true
		mesh.Size = dims
		mesh.CFrame = originPivot * marker.Value * CFrame.Angles(0, math.pi, 0)
		mesh.Color = tint
		if mesh.TextureID == swatch.ColorMap or (type(frescoId) == "string" and mesh.TextureID == frescoId) then
			local surface = swatch:Clone()
			surface.Color = mesh.Color
			surface.Parent = mesh
		end
		mesh.Parent = props
	end
	props.Parent = arena
end

local function makePart(
	parent: Instance,
	origin: Vector3,
	name: string,
	pos: Vector3,
	size: Vector3,
	color: Color3,
	mat: Enum.Material,
	rot: CFrame?,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = solid == true
	p.CanQuery = p.CanCollide
	p.CanTouch = p.CanCollide
	p.CastShadow = mat ~= neon and math.min(size.X, size.Y, size.Z) > 0.5
	p.Material = mat
	p.Color = color
	p.Size = size
	p.CFrame = CFrame.new(origin + pos) * (rot or CFrame.identity)
	p.Parent = parent
	return p
end

local function rebuildObstacles(model: Model, origin: Vector3, t: Theme, obstacles: { Types.TowerObstacle })
	local oldObs = model:FindFirstChild("__Obstacles")
	if oldObs then
		oldObs:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "__Obstacles"
	local w = TILE_SIZE * 0.8
	for _, obs in ipairs(obstacles) do
		local pos = GridPathfinder.GridToWorld(origin, obs.Row, obs.Col) - origin
		makePart(folder, origin, "Plinth", pos + V(0, 0.35, 0), V(w, 0.7, w), t.BorderColor, t.BorderMaterial, nil, true)
		makePart(
			folder,
			origin,
			"Column",
			pos + V(0, 2.5, 0),
			V(w * 0.78, 3.6, w * 0.78),
			t.ObstacleColor,
			t.ObstacleMaterial,
			nil,
			true
		)
		makePart(folder, origin, "Cap", pos + V(0, 4.45, 0), V(w * 0.85, 0.3, w * 0.85), t.AccentColor, neon, nil, true)
	end
	folder.Parent = model
end

function ArenaThemeBuilder.HasBlenderTemplates(): boolean
	return findBlenderTemplate("Tower_Ch1_Wastes") ~= nil
end

function ArenaThemeBuilder.HasAtelierTemplates(): boolean
	return ArenaThemeBuilder.HasBlenderTemplates() or findAtelierTemplate("Tower_Ch1_Wastes") ~= nil
end

function ArenaThemeBuilder.GetBalconySpawnPosition(origin: Vector3, zOffset: number?, isAtelier: boolean?): Vector3
	local useAtelier = if isAtelier ~= nil then isAtelier else ArenaThemeBuilder.HasAtelierTemplates()
	local zVal = zOffset or 0
	if useAtelier then
		return origin + Vector3.new(ATELIER_BALCONY_X_OFFSET, ATELIER_BALCONY_Y_OFFSET, zVal)
	end
	return origin + Vector3.new(FALLBACK_BALCONY_X_OFFSET, FALLBACK_BALCONY_Y_OFFSET, zVal)
end

function ArenaThemeBuilder.Cleanup(parentFolder: Folder, arenaId: string)
	local old = parentFolder:FindFirstChild(arenaId)
	if old and old:IsA("Model") and old:GetAttribute("ArenaTheme") then
		old:Destroy()
	end
	cleanupActiveBlenderBundle(arenaId)
end

function ArenaThemeBuilder.Build(
	parentFolder: Folder,
	arenaId: string,
	origin: Vector3,
	themeId: string,
	obstacles: { Types.TowerObstacle }
): Model
	local t = assert(THEMES[themeId], "Unknown arena theme " .. themeId)

	-- Fast path: same arena theme & origin already mounted (e.g. advancing floors inside the same Tower chapter)
	local existing = parentFolder:FindFirstChild(arenaId)
	if existing and existing:IsA("Model") and existing:GetAttribute("ArenaTheme") == themeId then
		local existingOrigin = existing:GetAttribute("ArenaOrigin")
		if typeof(existingOrigin) == "Vector3" and (existingOrigin - origin).Magnitude < 0.05 then
			rebuildObstacles(existing, origin, t, obstacles)
			return existing
		end
	end

	-- Priority 1: Sculpted Blender 13-Arena Pack (ServerStorage.BlenderArenaTemplates)
	-- Server mounts solid Floor/Balcony/60-Cell colliders + PointLights + ParticleEmitters + Signs,
	-- and replicates ONLY this active arena's compressed mesh bundle (~2-6 MB) to clients.
	local blenderContainer = findBlenderContainer()
	local blenderTemplate = if blenderContainer then findBlenderTemplate(themeId) else nil
	if blenderContainer and blenderTemplate then
		local model = Instance.new("Model")
		model.Name = arenaId
		if Workspace.StreamingEnabled then
			model.ModelStreamingMode = Enum.ModelStreamingMode.Default
		end
		model:SetAttribute("ArenaTheme", themeId)
		model:SetAttribute("ArenaOrigin", origin)
		model:SetAttribute("BlenderArena", true)
		model:SetAttribute("BlenderName", blenderTemplate:GetAttribute("Name") or themeId)
		model:SetAttribute("BlenderDay", blenderTemplate:GetAttribute("Day") == true)
		model:SetAttribute("BlenderHour", blenderTemplate:GetAttribute("Hour") or 14)
		model:SetAttribute("BlenderTone", blenderTemplate:GetAttribute("Tone") or t.FloorColor)
		local orderAttr = blenderTemplate:GetAttribute("Order") or tonumber(blenderTemplate.Name) or 1
		model:SetAttribute("BlenderOrder", orderAttr)

		local offsetCF = CFrame.new(origin)
		local atmospherics = blenderTemplate:FindFirstChild("Atmospherics")
		local floorPart: BasePart? = nil
		if atmospherics then
			local atmosClone = atmospherics:Clone()
			for _, desc in ipairs(atmosClone:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.CFrame = offsetCF * desc.CFrame
					if desc.Name == "Floor" and not floorPart then
						floorPart = desc
					end
				end
			end
			atmosClone.Parent = model
		end
		if not floorPart then
			floorPart = makePart(model, origin, "Floor", V(0, -1.6, 0), V(140, 3, 100), t.FloorColor, t.FloorMaterial, nil, true)
			;(floorPart :: Part).Transparency = 1
		end
		model.PrimaryPart = floorPart
		rebuildObstacles(model, origin, t, obstacles)

		-- Publish ONLY this active arena's compressed mesh chunks to ReplicatedStorage.ActiveBlenderArenas[arenaId]
		ArenaThemeBuilder.Cleanup(parentFolder, arenaId)
		local activeRoot = ensureActiveBlenderFolder(blenderContainer)
		local bundle = Instance.new("Folder")
		bundle.Name = arenaId
		bundle:SetAttribute("ArenaTheme", themeId)
		bundle:SetAttribute("ArenaOrigin", origin)
		local srcMeshes = blenderTemplate:FindFirstChild("Meshes")
		if srcMeshes then
			srcMeshes:Clone().Parent = bundle
		end
		bundle.Parent = activeRoot

		model.Parent = parentFolder
		return model
	end

	-- Priority 2: Atelier 3D Part-based arena from ServerStorage.ArenaTemplates (+ ReachPrototypes PBR props)
	local container = findAtelierContainer()
	local template = if container then findAtelierTemplate(themeId) else nil
	if container and template then
		local cloned = template:Clone()
		cloned.Name = arenaId
		for _, child in ipairs(cloned:GetChildren()) do
			if child:IsA("BaseScript") then
				child:Destroy()
			end
		end
		if Workspace.StreamingEnabled then
			cloned.ModelStreamingMode = Enum.ModelStreamingMode.Default
		end
		cloned:PivotTo(CFrame.new(origin + Vector3.new(0, ATELIER_FLOOR_PIVOT_Y_OFFSET, 0)))
		attachReachDetails(cloned, container)
		rebuildObstacles(cloned, origin, t, obstacles)
		cloned:SetAttribute("ArenaTheme", themeId)
		cloned:SetAttribute("ArenaOrigin", origin)
		cloned:SetAttribute("AtelierArena", true)
		ArenaThemeBuilder.Cleanup(parentFolder, arenaId)
		cloned.Parent = parentFolder
		return cloned
	end

	-- Priority 3: Fallback procedural blockout (used in Lobby local Playtest & automated tests)
	local k, b, a, s, d = t.DecorKind, t.BorderColor, t.AccentColor, t.SecondaryAccent, t.SubFloorColor
	local bm = t.BorderMaterial
	local model = Instance.new("Model")
	model.Name = arenaId
	if Workspace.StreamingEnabled then
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
	model:SetAttribute("ArenaTheme", themeId)
	model:SetAttribute("ArenaOrigin", origin)
	model:SetAttribute("AtelierArena", false)

	local function part(
		name: string,
		pos: Vector3,
		size: Vector3,
		color: Color3,
		mat: Enum.Material,
		rot: CFrame?,
		solid: boolean?
	): Part
		return makePart(model, origin, name, pos, size, color, mat, rot, solid)
	end
	local function light(p: Part)
		local l = Instance.new("PointLight")
		l.Color = p.Color
		l.Range = 12
		l.Brightness = 1.3
		l.Parent = p
	end
	local function ring(frame: CFrame, r: number, n: number, color: Color3, mat: Enum.Material)
		for i = 1, n do
			local cf = frame * R(0, i * 2 * math.pi / n, 0) * CFrame.new(0, 0, r)
			part("Ring", cf.Position, V(2 * r * math.tan(math.pi / n) + 0.06, 0.05, 0.32), color, mat, cf.Rotation)
		end
	end

	model.PrimaryPart =
		part("Floor", V(0, -1.5, 0), V(boardW + 24, 3, boardD + 20), t.FloorColor, t.FloorMaterial, nil, true)
	part("Foundation", V(0, -4, 0), V(boardW + 22, 2, boardD + 18), d, bm)
	local west = FALLBACK_BALCONY_X_OFFSET
	part("Balcony", V(west, 2, 0), V(12, 3, 22), b, bm, nil, true)
	for _, i in sides do
		part("Guard", V(west + i * 5.75, 4.5, 0), V(0.5, 2, 22), b, bm, nil, true)
		part("Guard", V(west, 4.5, i * 10.75), V(11, 2, 0.5), b, bm, nil, true)
		part("Rail", V(0, 0.25, i * (Z + 2)), V(2 * X + 8, 0.5, 1), b, bm)
		part("Edge", V(0, 0.52, i * (Z + 2)), V(2 * X, 0.06, 0.25), s, neon)
	end
	part("Divider", V(0, 0.04, 0), V(0.14, 0.05, boardD), a, neon).Transparency = 0.32
	rebuildObstacles(model, origin, t, obstacles)

	if k == "SoulCrypt" then
		ring(CFrame.new(0, 0.03, 0), 15, 16, a, neon)
		for i = 0, 7 do
			local cf = R(0, i * math.pi / 4, 0) * CFrame.new(0, 0.03, 13)
			part("Rune", cf.Position, V(1, 0.05, 1), s, neon, cf.Rotation * R(0, 0.78, 0))
		end
	elseif k == "HarborDeck" then
		part("Ocean", V(0, -5, 0), V(110, 0.2, 80), a, neon)
		for i = -6, 6 do
			part("DeckSeam", V(i * 6, 0.01, 0), V(0.09, 0.05, 2 * Z), d, M.Wood)
		end
	elseif k == "AstralCitadel" then
		ring(CFrame.new(0, 0.03, 0), 18, 16, b, bm)
		for _, i in sides do
			ring(CFrame.new(i * X, 24, 0) * R(0.35, 0, 0), 6, 10, s, neon)
		end
	elseif k == "EclipseRing" then
		local halo = CFrame.new(X + 5, 15, 0) * R(0.25, 0, 1.32)
		ring(halo, 13, 24, a, neon)
		part("Umbra", halo.Position, V(0.6, 24, 24), d, M.SmoothPlastic, halo.Rotation * R(0, 0, math.pi / 2)).Shape =
			Enum.PartType.Cylinder
	elseif k == "CraterRuins" then
		local impact = themeId == "Raid_SaiyanCrater"
		part("Impact", V(X, 0.06, 0), V(0.1, 8, 8), a, neon, R(0, 0, math.pi / 2)).Shape = Enum.PartType.Cylinder
		for j = 1, 8 do
			local cf = CFrame.new(X, 0, 0) * R(0, j * math.pi / 4, 0) * CFrame.new(0, 0, 4)
			part("Rim", cf.Position, V(3, if impact then 5 else 2, 1.6), b, bm, cf.Rotation * R(-0.4, 0, 0.15))
		end
	end

	for _, i in sides do
		local z = i * Z
		if k == "FoundryMagma" then
			light(part("Lava", V(0, 0.06, z), V(2 * X, 0.1, 3), a, neon))
		elseif k == "SoulCrypt" then
			for j = -1, 1 do
				local x = j * 34
				part("Obelisk", V(x, 3, z), V(2, 6, 2), b, bm)
				part("Lintel", V(x, 6, z), V(3, 0.5, 3), d, M.Slate)
				light(part("Spirit", V(x, 7, z), V(1.5, 1.5, 1.5), a, neon, R(0, 0.78, 0)))
				part("Roof", V(x, 8, z), V(3, 0.5, 3), b, bm)
			end
		elseif k == "CursedTorii" or k == "ShibuyaNeon" then
			local red = Color3.fromHex("cf2134")
			local h = if k == "CursedTorii" then 17 else 12
			for _, j in sides do
				part("Gate", V(i * X, h / 2, j * 14), V(1.6, h, 1.6), red, M.Wood)
				part("Beam", V(i * X, h + j * 1.3, 0), V(2, 1, 34 + j * 4), red, M.Wood)
				part("Veil", V(j * 17, 6, z), V(33, 1, 0.2), s, neon, R(0, 0, j * 0.14)).Transparency = 0.45
			end
			for j = -4, 4 do
				part("Crosswalk", V(j * 2, 0.02, z - i * 2), V(1, 0.05, 6), Color3.fromHex("dddada"), M.Concrete)
			end
		elseif k == "GoldVault" then
			for j = -6, 6 do
				part("Check", V(j * 6, 0.06, z), V(6, 0.1, 3), if j % 2 == 0 then d else t.FloorColor, M.Marble)
			end
		end
		for _, j in sides do
			local x = j * 34
			if k == "CraterRuins" then
				for n = 0, 2 do
					part("Mesa", V(x - j * n * 3, 1, z), V(3.4, 7 - n * 2, 4), b, bm, R(0.2, n * 0.2, 0.35))
					part("Supply", V(j * (12 + n * 3), 1.4, z), V(2.9, 2.8, 3), d, M.WoodPlanks)
				end
				part("Beacon", V(j * 24, 3, z), V(1, 6, 1), d, M.Metal)
				part("Signal", V(j * 24, 6, z), V(1.3, 2, 1.3), s, neon)
			elseif k == "HarborDeck" then
				part("Carriage", V(j * 20, 1, z), V(4, 2, 4), b, bm)
				part("Cannon", V(j * 20, 3, z), V(7, 2, 2), d, M.Metal, R(0, -i * 1.57, 0.2)).Shape =
					Enum.PartType.Cylinder
				local h = if themeId == "Raid_GrandLineArmada" then 16 else 10
				part("Mast", V(x, h / 2, z), V(1, h, 1), d, M.Wood)
				part("Banner", V(x - j * 4, h - 3, z), V(8, 5, 0.25), Color3.fromHex("bd1835"), M.Fabric)
			elseif k == "ShibuyaNeon" or k == "CursedTorii" then
				part("Barrier", V(x, 2, z), V(2, 4, 2), b, bm)
				part("Pulse", V(x, 4, z), V(2, 1, 2), a, neon)
			elseif k == "FoundryMagma" then
				for n = 0, 2 do
					local h = 10 - n * 2
					part("Stack", V(x - j * n * 4, h / 2, z), V(3, h, 3), d, M.Basalt)
					part("Vent", V(x - j * n * 4, h, z), V(3, 0.4, 3), a, neon)
				end
				part("Anvil", V(j * 14, 2, z), V(2, 4, 3), b, bm)
				part("Bowl", V(j * 14, 4, z), V(6, 1, 4), d, M.Metal)
				part("Ember", V(j * 14, 5, z), V(5, 1, 3), s, neon)
			elseif k == "GoldVault" then
				part("Pillar", V(x, 7, z), V(14, 4, 4), b, bm, R(0, 0, math.pi / 2)).Shape = Enum.PartType.Cylinder
				part("Capital", V(x, 14, z), V(6, 1, 6), b, bm)
				for n = -1, 1 do
					part("Bullion", V(j * 20 + n * 3, 1, z), V(2.9, 2 - math.abs(n), 2), b, bm)
				end
				part("Gem", V(j * 20, 3, z), V(1.6, 1.6, 1.6), s, neon, R(0.7, 0, 0.78))
			elseif k == "AstralCitadel" then
				for _, u in sides do
					part("Column", V(x + u * 4, 5, z), V(2, 10, 2), t.ObstacleColor, M.Marble)
					part("Arch", V(x + u * 2, 11, z), V(5, 1, 2), b, bm, R(0, 0, -u * 0.5))
				end
			elseif k == "StormGorge" or k == "VoidSpire" then
				local storm = k == "StormGorge"
				for n = 0, 2 do
					local px = x - j * n * 10
					part(
						"Spire",
						V(px, if storm then 3 else 7, z),
						V(2, 11 - n * 2, 2),
						if storm then a else d,
						if storm then neon else M.Glass,
						R(0.1, 0.6, j * (0.3 - n * 0.2))
					)
					part(
						"Shard",
						V(px + 3, 7 + n, z),
						V(2, 2, 2),
						if storm then b else s,
						if storm then M.Rock else neon,
						R(0.7, 0, 0.78)
					)
					part(
						"Fault",
						V(px - j * 5, 0.06, z),
						V(10.5, 0.1, 0.4),
						if storm then s else a,
						neon,
						R(0, (-1) ^ n * 0.24, 0)
					)
				end
			elseif k == "EclipseRing" then
				for n = 0, 2 do
					local px = x - j * n * 6
					part("Star", V(px, 8 - n, z), V(1, 8, 1), b, bm)
					part("Crown", V(px, 13 - n, z), V(1.5, 1.5, 1.5), s, neon, R(0.7, 0, 0.78))
				end
			end
		end
	end

	ArenaThemeBuilder.Cleanup(parentFolder, arenaId)
	model.Parent = parentFolder
	return model
end

return ArenaThemeBuilder
