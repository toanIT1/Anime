--!strict

local InsertService = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyAssetIds = require(ReplicatedStorage.Shared.LobbyAssetIds)

local SpawnPlazaBuilder = {}

local PLAZA_ORIGIN = Vector3.new(360, 140, 0)
local SCALE_FACTOR = 1 / 0.28
local spinnerConn: RBXScriptConnection? = nil

local function prepareModel(model: Model, key: string)
	model:ScaleTo(SCALE_FACTOR)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = not string.find(key, "Bush", 1, true)
			if key == "Spawn_Island_Base" and desc:IsA("MeshPart") then
				desc.Color = Color3.fromRGB(205, 202, 195)
				desc.DoubleSided = true
			end
			if string.find(desc.Name, "Crystal", 1, true) then
				desc.Material = Enum.Material.Neon
				if key == "Prop_StreetLamp" or key == "Archway_Bridge_Module" then
					desc.Color = Color3.fromRGB(255, 215, 145)
					local light = Instance.new("PointLight")
					light.Color = Color3.fromRGB(255, 215, 145)
					light.Brightness = 0.2
					light.Range = 22
					light.Shadows = false
					light.Parent = desc
				elseif key == "Prop_CrystalCluster" then
					desc.Color = Color3.fromRGB(115, 215, 255)
				else
					desc.Color = Color3.fromRGB(255, 215, 145)
				end
			elseif desc.Name == "Astral_Orrery_Core" then
				desc.Material = Enum.Material.Neon
				desc.Color = Color3.fromRGB(245, 198, 105)
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 205, 120)
				light.Brightness = 0.2
				light.Range = 45
				light.Shadows = false
				light.Parent = desc
			end
		end
	end
end

local function loadTemplate(cache: { [string]: Model }, key: string): Model?
	if cache[key] then
		return cache[key]
	end
	local entry = LobbyAssetIds[key]
	if not entry then
		warn("[SpawnPlazaBuilder] Missing LobbyAssetIds key:", key)
		return nil
	end
	local ok, container = pcall(function()
		return InsertService:LoadAsset(entry.NumericId)
	end)
	if not ok or not container then
		warn("[SpawnPlazaBuilder] LoadAsset failed for", key, entry.NumericId, container)
		return nil
	end
	local model = Instance.new("Model")
	model.Name = key
	for _, child in ipairs(container:GetChildren()) do
		child.Parent = model
	end
	container:Destroy()
	prepareModel(model, key)
	cache[key] = model
	return model
end

local function raycastIslandY(islandModel: Model, worldX: number, worldZ: number, fallbackY: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { islandModel }
	local hit = Workspace:Raycast(Vector3.new(worldX, fallbackY + 40, worldZ), Vector3.new(0, -100, 0), params)
	if hit then
		return hit.Position.Y
	end
	return fallbackY
end

local function snapModelToSurface(model: Model, targetPos: Vector3, lookAtPos: Vector3?, surfaceY: number)
	local cf: CFrame
	if lookAtPos then
		local flatTarget = Vector3.new(lookAtPos.X, targetPos.Y, lookAtPos.Z)
		cf = CFrame.lookAt(targetPos, flatTarget)
	else
		cf = CFrame.new(targetPos)
	end
	model:PivotTo(cf)
	local boxCf, boxSize = model:GetBoundingBox()
	local bottomY = boxCf.Position.Y - boxSize.Y * 0.5
	local dy = surfaceY - bottomY
	if math.abs(dy) > 0.001 then
		model:PivotTo(model:GetPivot() + Vector3.new(0, dy, 0))
	end
end

local HERO_LIGHT_BUILDINGS = {
	Grand_Guild_Hall = true,
	Celestial_Shop_Hall = true,
	Trade_Craft_Pavilion = true,
	Astral_Gazebo = true,
}

local function attachLight(parent: Instance, brightness: number, range: number)
	local existing = parent:FindFirstChildOfClass("PointLight")
	local light = existing or Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 215, 145)
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent
end

function SpawnPlazaBuilder.UpgradePlazaLights()
	local plaza = Workspace:FindFirstChild("SpawnPlaza")
	if not plaza then
		return
	end
	for _, child in ipairs(plaza:GetChildren()) do
		if child:IsA("Model") then
			if HERO_LIGHT_BUILDINGS[child.Name] then
				local boxCf, boxSize = child:GetBoundingBox()
				local body = child:FindFirstChild(child.Name .. "_Body", true) or child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart", true)
				if body and body:IsA("BasePart") then
					for _, tag in ipairs({ { "PlazaInteriorLight", Vector3.new(0, 2, 0) }, { "PlazaFacadeLight", Vector3.new(0, 2, -boxSize.Z * 0.45) } }) do
						local attName, localOff = tag[1], tag[2]
						local att = body:FindFirstChild(attName) :: Attachment?
						if not att then
							att = Instance.new("Attachment")
							att.Name = attName
							att.Parent = body
						end
						local worldPos = (child:GetPivot() * CFrame.new(localOff)).Position + Vector3.new(0, boxSize.Y * 0.15, 0)
						att.WorldPosition = Vector3.new(worldPos.X, boxCf.Position.Y, worldPos.Z)
						attachLight(att, 0.2, 28)
					end
				end
			elseif string.find(child.Name, "StreetLamp", 1, true) or string.find(child.Name, "Archway", 1, true) then
				for _, d in ipairs(child:GetDescendants()) do
					if d:IsA("BasePart") and string.find(d.Name, "Crystal", 1, true) then
						attachLight(d, 0.2, 22)
					end
				end
			end
		end
	end
end

function SpawnPlazaBuilder.ApplyLighting()
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") or child:IsA("Atmosphere") or child:IsA("BloomEffect") or child:IsA("ColorCorrectionEffect") then
			child:Destroy()
		end
	end

	pcall(function()
		Lighting.Technology = Enum.Technology.ShadowMap
	end)
	-- Bright Stylized Anime Day: high afternoon sun, airy blue haze, crisp
	-- shadows and a clean saturated grade for the stylized plaza palette.
	-- Ambients sit just above the previous values to offset the cloud deck's
	-- sky shading, so the plaza stays bright while PointLights run at 0.2.
	Lighting.ClockTime = 14
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 3
	Lighting.ExposureCompensation = 0.05
	Lighting.Ambient = Color3.fromRGB(155, 165, 185)
	Lighting.OutdoorAmbient = Color3.fromRGB(165, 177, 200)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 250, 238)
	Lighting.ColorShift_Bottom = Color3.fromRGB(205, 216, 235)
	Lighting.EnvironmentDiffuseScale = 0.85
	Lighting.EnvironmentSpecularScale = 0.7
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.2

	-- Clouds parent to Terrain (not Lighting); reconfigure any stale deck so
	-- repeated Build passes stay idempotent.
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Parent = Workspace.Terrain
	end
	clouds.Name = "SpawnPlazaClouds"
	clouds.Enabled = true
	clouds.Cover = 0.52
	clouds.Density = 0.68
	clouds.Color = Color3.fromRGB(255, 255, 255)

	-- Default Roblox day sky (sun + blue) carries the bright look; the sweep
	-- above clears any stale custom sky left from the previous night pass.
	local atmo = Instance.new("Atmosphere")
	atmo.Name = "SpawnPlazaAtmosphere"
	atmo.Density = 0.3
	atmo.Offset = 0.25
	atmo.Color = Color3.fromRGB(200, 220, 245)
	atmo.Decay = Color3.fromRGB(115, 150, 205)
	atmo.Glare = 0.2
	atmo.Haze = 1.8
	atmo.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SpawnPlazaBloom"
	bloom.Intensity = 0.4
	bloom.Size = 24
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "SpawnPlazaColorCorrection"
	cc.Brightness = 0.02
	cc.Contrast = 0.1
	cc.Saturation = 0.18
	cc.TintColor = Color3.fromRGB(255, 251, 242)
	cc.Parent = Lighting
end

function SpawnPlazaBuilder.Build(forceRebuild: boolean?)
	for _, staleName in ipairs({ "Baseplate", "LobbyHeroPreview" }) do
		local stale = Workspace:FindFirstChild(staleName)
		if stale then
			stale:Destroy()
		end
	end

	local existing = Workspace:FindFirstChild("SpawnPlaza")
	if existing then
		if not forceRebuild then
			SpawnPlazaBuilder.UpgradePlazaLights()
			SpawnPlazaBuilder.ApplyLighting()
			return
		end
		existing:Destroy()
	end

	local plazaFolder = Instance.new("Folder")
	plazaFolder.Name = "SpawnPlaza"
	plazaFolder.Parent = Workspace

	local cache: { [string]: Model } = {}

	-- 1. Floating Island Base
	local islandTmpl = loadTemplate(cache, "Spawn_Island_Base")
	assert(islandTmpl, "[SpawnPlazaBuilder] Failed to load Spawn_Island_Base")
	local island = islandTmpl:Clone()
	island.Name = "Spawn_Island_Base"
	island.Parent = plazaFolder
	island:PivotTo(CFrame.new(PLAZA_ORIGIN.X, PLAZA_ORIGIN.Y - 39.2, PLAZA_ORIGIN.Z))

	local centerY = raycastIslandY(island, PLAZA_ORIGIN.X, PLAZA_ORIGIN.Z, PLAZA_ORIGIN.Y)
	local centerPos = Vector3.new(PLAZA_ORIGIN.X, centerY, PLAZA_ORIGIN.Z)

	local function spawnProp(key: string, instanceName: string, offsetX: number, offsetZ: number, lookAt: Vector3?, extraYawDeg: number?)
		local tmpl = loadTemplate(cache, key)
		if not tmpl then
			return nil
		end
		local inst = tmpl:Clone()
		inst.Name = instanceName
		inst.Parent = plazaFolder
		local wx = PLAZA_ORIGIN.X + offsetX
		local wz = PLAZA_ORIGIN.Z + offsetZ
		local sy = raycastIslandY(island, wx, wz, centerY)
		snapModelToSurface(inst, Vector3.new(wx, sy, wz), lookAt, sy)
		if extraYawDeg and extraYawDeg ~= 0 then
			local p = inst:GetPivot()
			inst:PivotTo(p * CFrame.Angles(0, math.rad(extraYawDeg), 0))
		end
		return inst
	end

	-- 2. Center Hero: Astral_Orrery
	spawnProp("Astral_Orrery", "Astral_Orrery", 0, 0, Vector3.new(PLAZA_ORIGIN.X, centerY, PLAZA_ORIGIN.Z + 50), 0)

	-- 3. 4 Diagonal Hero Buildings facing inward toward center
	spawnProp("Grand_Guild_Hall", "Grand_Guild_Hall", 56, -56, centerPos, 0)
	-- Celestial_Shop_Hall: extra +180 yaw per plaza layout pass
	local shopHall = spawnProp("Celestial_Shop_Hall", "Celestial_Shop_Hall", -56, -56, centerPos, 180)
	-- Nudge the crystal window trims 0.08 studs forward (out toward the plaza,
	-- along the front facade normal) so they no longer sit coplanar with the
	-- 2nd floor window glass (Z-fighting fix).
	if shopHall then
		local toCenter = (centerPos - shopHall:GetPivot().Position) * Vector3.new(1, 0, 1)
		local outDir = if toCenter.Magnitude > 0.001 then toCenter.Unit else Vector3.new(0, 0, -1)
		for _, desc in ipairs(shopHall:GetDescendants()) do
			if desc:IsA("BasePart") and string.find(desc.Name, "Crystal", 1, true) then
				desc.CFrame = desc.CFrame + outDir * 0.08
			end
		end
	end
	spawnProp("Trade_Craft_Pavilion", "Trade_Craft_Pavilion", 56, 56, centerPos, 0)
	spawnProp("Astral_Gazebo", "Astral_Gazebo", -56, 56, centerPos, 0)

	-- 4. 4 Cardinal Archways
	spawnProp("Archway_Bridge_Module", "Archway_North", 0, -86, centerPos, 0)
	spawnProp("Archway_Bridge_Module", "Archway_South", 0, 86, centerPos, 0)
	spawnProp("Archway_Bridge_Module", "Archway_East", 86, 0, centerPos, 0)
	spawnProp("Archway_Bridge_Module", "Archway_West", -86, 0, centerPos, 0)

	-- 5. SpawnLocation on South pathway
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "PlazaSpawnLocation"
	spawnLoc.Size = Vector3.new(10, 1, 10)
	spawnLoc.Anchored = true
	spawnLoc.CanCollide = false
	spawnLoc.Transparency = 1
	spawnLoc.Duration = 0
	local spawnY = raycastIslandY(island, PLAZA_ORIGIN.X, PLAZA_ORIGIN.Z + 34, centerY)
	spawnLoc.CFrame = CFrame.lookAt(Vector3.new(PLAZA_ORIGIN.X, spawnY + 0.5, PLAZA_ORIGIN.Z + 34), Vector3.new(PLAZA_ORIGIN.X, spawnY + 0.5, PLAZA_ORIGIN.Z))
	spawnLoc.Parent = plazaFolder

	-- 6. Street Lamps (4 inner diagonal + 8 flanking cardinal paths)
	for i = 1, 4 do
		local ang = math.rad(45 + (i - 1) * 90)
		spawnProp("Prop_StreetLamp", "StreetLamp_Inner_" .. i, math.cos(ang) * 34, math.sin(ang) * 34, centerPos, 0)
	end
	local pathDirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	for idx, d in ipairs(pathDirs) do
		local dx, dz = d[1], d[2]
		local px, pz = -dz, dx
		spawnProp("Prop_StreetLamp", "StreetLamp_PathA_" .. idx, dx * 60 + px * 11, dz * 60 + pz * 11, centerPos, 0)
		spawnProp("Prop_StreetLamp", "StreetLamp_PathB_" .. idx, dx * 60 - px * 11, dz * 60 - pz * 11, centerPos, 0)
	end

	-- 7. Marble Benches around inner plaza
	for i = 1, 4 do
		local ang = math.rad(22.5 + (i - 1) * 90)
		spawnProp("Prop_MarbleBench", "MarbleBench_" .. i, math.cos(ang) * 40, math.sin(ang) * 40, centerPos, 0)
	end

	-- 8. Trees, Bushes, Crystal Clusters in outer grass quadrants
	local treeAngles = { 18, 32, 62, 74, 106, 118, 148, 162, 198, 212, 242, 254, 286, 298, 328, 342 }
	for i, deg in ipairs(treeAngles) do
		local ang = math.rad(deg)
		local r = if i % 2 == 0 then 103 else 95
		local treeKey = if i % 2 == 0 then "Stylized_Tree_A" else "Stylized_Tree_B"
		spawnProp(treeKey, treeKey .. "_" .. i, math.cos(ang) * r, math.sin(ang) * r, nil, deg * 3)
		if i % 2 == 1 then
			spawnProp("Foliage_Bush_Cluster", "Bush_" .. i, math.cos(ang + 0.06) * (r - 6), math.sin(ang + 0.06) * (r - 6), nil, deg)
		else
			spawnProp("Prop_CrystalCluster", "CrystalCluster_" .. i, math.cos(ang - 0.05) * (r - 7), math.sin(ang - 0.05) * (r - 7), nil, deg * 2)
		end
	end

	-- 9. Perimeter Island Railings (skip 4 cardinal archway openings; tangent along rim)
	local nRail = 36
	for i = 0, nRail - 1 do
		local deg = (360 / nRail) * i
		local mod90 = deg % 90
		if mod90 > 12 and mod90 < 78 then
			local ang = math.rad(deg)
			local rx, rz = math.cos(ang) * 115, math.sin(ang) * 115
			spawnProp("Prop_IslandRailing", "IslandRailing_" .. i, rx, rz, centerPos, 0)
		end
	end

	SpawnPlazaBuilder.UpgradePlazaLights()
	SpawnPlazaBuilder.ApplyLighting()
	print("[SpawnPlazaBuilder] Built SpawnPlaza at", PLAZA_ORIGIN)
end

function SpawnPlazaBuilder.StartOrrerySpinner()
	if spinnerConn then
		spinnerConn:Disconnect()
		spinnerConn = nil
	end
	local plaza = Workspace:FindFirstChild("SpawnPlaza")
	local orrery = if plaza then plaza:FindFirstChild("Astral_Orrery") else nil
	if not orrery then
		return
	end
	local ring1 = orrery:FindFirstChild("Astral_Orrery_Ring1", true) :: BasePart?
	local ring2 = orrery:FindFirstChild("Astral_Orrery_Ring2", true) :: BasePart?
	local ring3 = orrery:FindFirstChild("Astral_Orrery_Ring3", true) :: BasePart?

	spinnerConn = RunService.Heartbeat:Connect(function(dt: number)
		if ring1 then
			ring1.CFrame = ring1.CFrame * CFrame.Angles(0, dt * 0.35, dt * 0.08)
		end
		if ring2 then
			ring2.CFrame = ring2.CFrame * CFrame.Angles(dt * 0.25, -dt * 0.45, 0)
		end
		if ring3 then
			ring3.CFrame = ring3.CFrame * CFrame.Angles(-dt * 0.32, dt * 0.20, dt * 0.50)
		end
	end)
end

function SpawnPlazaBuilder.BuildIfMissing()
	SpawnPlazaBuilder.Build(false)
	SpawnPlazaBuilder.StartOrrerySpinner()
end

return SpawnPlazaBuilder
