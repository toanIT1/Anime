--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local PortraitAndIconRenderer = require(script.Parent.Parent.PortraitAndIconRenderer)
local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local UITheme = require(script.Parent.Parent.UITheme)
local Palette = UITheme.Palette
local TowerTacticalController = require(script.Parent.Parent.Parent.Combat.TowerTacticalController)

type SavedCameraState = {
	CameraType: Enum.CameraType,
	CFrame: CFrame,
	CameraSubject: Instance?,
	FieldOfView: number,
}

type SavedLightingState = {
	ClockTime: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	Brightness: number,
	EnvironmentDiffuseScale: number,
	EnvironmentSpecularScale: number,
	ColorShift_Top: Color3,
	ColorShift_Bottom: Color3,
	FogColor: Color3,
	FogStart: number,
	FogEnd: number,
	ExposureCompensation: number,
	GlobalShadows: boolean,
	ParkedAtmospheres: { { Instance: Atmosphere, OriginalParent: Instance? } },
	SavedBlooms: { { Instance: BloomEffect, Enabled: boolean, Intensity: number, Threshold: number } },
}

type IdleMotorEntry = {
	JointName: string,
	Motor: Motor6D?,
	OrigC0: CFrame?,
	AnimConstraint: AnimationConstraint?,
}

local UnitShowcaseRoom = {}

local ROOM_ORIGIN = Vector3.new(0, 800, -12000)
local PEDESTAL_TOP_Y = ROOM_ORIGIN.Y + 0.08
local DEFAULT_YAW = math.rad(20)
local STUDIO_FOV = 40

local COLOR_BACKDROP_BASE = Palette.Scene.BackdropTop
local COLOR_BACKDROP_MID = Palette.Scene.BackdropMid
local COLOR_BACKDROP_LOW = Palette.Scene.BackdropLow

local localPlayer = Players.LocalPlayer

local roomModel: Model? = nil
local roomLights: { Light } = {}
local roomMotesEmitter: ParticleEmitter? = nil

-- Animated 3D outer-space showcase elements (updated inside idleConn RenderStepped)
type TwinkleStarEntry = {
	Core: Frame,
	RayH: Frame?,
	RayV: Frame?,
	BaseAlpha: number,
	Amp: number,
	Speed: number,
	Phase: number,
}
type FloatingAsteroidEntry = {
	Model: Model,
	BasePos: Vector3,
	RotAxis: Vector3,
	SpinSpeed: number,
	BobAmp: number,
	BobSpeed: number,
	Phase: number,
}
local orbitalPlanetPart: Part? = nil
local orbitalPlanetRingPart: Part? = nil
local orbitalPlanetOrigin = ROOM_ORIGIN + Vector3.new(8.2, 8.6, 28)
local orbitalPlanetTilt = CFrame.Angles(math.rad(16), 0, math.rad(-22))
local orbitalPlanetSpin = 0
local orbitalRingSpin = 0
local twinkleStars: { TwinkleStarEntry } = {}
local floatingAsteroids: { FloatingAsteroidEntry } = {}
local spaceAnimClock = 0

local activeRig: Model? = nil
local activeAuraFolder: Folder? = nil
local activeShownGUID: string? = nil
local activeShownUnitId: string? = nil
local activeShownPotential: string? = nil
local activeShownEvolved: boolean? = nil
local activeRigBasePos = Vector3.new(ROOM_ORIGIN.X, PEDESTAL_TOP_Y + 3, ROOM_ORIGIN.Z)
local activeRigHeight = 5.4
local activeRigWidth = 2.6
local activeIdleMotors: { IdleMotorEntry } = {}
local currentYaw = DEFAULT_YAW
local yawVelocity = 0
local isDragging = false

local isStageActive = false
local isCameraControlled = false
local isLightingControlled = false
local savedCamState: SavedCameraState? = nil
local savedLightingState: SavedLightingState? = nil
local activeCamTween: Tween? = nil
local idleConn: RBXScriptConnection? = nil
local activeFallbackParent: Frame? = nil
local safetyHooksBound = false

local function clearFallbackViewport(parentFrame: Frame?)
	if not parentFrame or not parentFrame.Parent then
		return
	end
	for _, child in ipairs(parentFrame:GetChildren()) do
		if child:IsA("ViewportFrame") then
			child:Destroy()
		end
	end
end

local function makeStudioPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	transparency: number?,
	reflectance: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Transparency = transparency or 0
	p.Reflectance = reflectance or 0
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function ensureRoom(): Model
	if roomModel and roomModel.Parent == Workspace then
		return roomModel
	end

	local existing = Workspace:FindFirstChild("InventoryStudioRoom")
	if existing and existing:IsA("Model") then
		existing:Destroy()
	end

	table.clear(roomLights)
	roomMotesEmitter = nil

	local model = Instance.new("Model")
	model.Name = "InventoryStudioRoom"
	model.Parent = Workspace
	roomModel = model

	-- Realistic Deep Outer Space Orbital Vista (planetary horizon + crescent ringed planet + starfield)
	local galaxyPanel = makeStudioPart(
		model,
		"StudioGalaxyBackdrop",
		Vector3.new(124, 70, 1),
		CFrame.new(ROOM_ORIGIN + Vector3.new(0, 5, 42)),
		Palette.Scene.Space,
		Enum.PartType.Block,
		0,
		0
	)
	galaxyPanel.Material = Enum.Material.SmoothPlastic

	local galaxyGui = Instance.new("SurfaceGui")
	galaxyGui.Name = "GalaxyBackdropGui"
	galaxyGui.Face = Enum.NormalId.Front
	galaxyGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	galaxyGui.PixelsPerStud = 12
	galaxyGui.LightInfluence = 0
	galaxyGui.Brightness = 1.0
	galaxyGui.ClipsDescendants = true
	galaxyGui.Parent = galaxyPanel

	local spaceCanvas = Instance.new("Frame")
	spaceCanvas.Name = "SpaceCanvas"
	spaceCanvas.Size = UDim2.fromScale(1, 1)
	spaceCanvas.BorderSizePixel = 0
	spaceCanvas.BackgroundColor3 = Palette.Scene.Space
	spaceCanvas.Parent = galaxyGui

	local spaceVista = Instance.new("ImageLabel")
	spaceVista.Name = "OuterSpaceVista"
	spaceVista.Size = UDim2.fromScale(1, 1)
	spaceVista.BackgroundTransparency = 1
	spaceVista.BorderSizePixel = 0
	spaceVista.Image = "rbxassetid://95191954346666"
	spaceVista.ScaleType = Enum.ScaleType.Crop
	spaceVista.ZIndex = 2
	spaceVista.Parent = spaceCanvas

	-- Real twinkling pinpoint stars overlay (organic independent shimmer in RenderStepped)
	table.clear(twinkleStars)
	local starRng = Random.new(90210)
	local realStarPalette = {
		Palette.Scene.StarCore,
		Palette.Scene.NebulaHigh,
		Palette.Scene.NebulaMid,
		Palette.Scene.NebulaWarm,
		Palette.Scene.NebulaEmber,
	}
	for i = 1, 48 do
		local sx = starRng:NextNumber(0.14, 0.86)
		local sy = starRng:NextNumber(0.06, 0.78)
		local isBright = i <= 10
		local sz = if isBright then starRng:NextNumber(3.0, 4.2) else starRng:NextNumber(1.8, 3.0)
		local col = realStarPalette[starRng:NextInteger(1, #realStarPalette)]

		local core = Instance.new("Frame")
		core.Name = "TwinkleStar_" .. tostring(i)
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.Position = UDim2.fromScale(sx, sy)
		core.Size = UDim2.fromOffset(sz, sz)
		core.BorderSizePixel = 0
		core.BackgroundColor3 = col
		core.BackgroundTransparency = 0.2
		core.ZIndex = 4
		core.Parent = spaceCanvas
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UITheme.Radii.Pill
		cc.Parent = core

		local rayH: Frame? = nil
		local rayV: Frame? = nil
		if isBright then
			local span = starRng:NextNumber(10, 16)
			local h = Instance.new("Frame")
			h.AnchorPoint = Vector2.new(0.5, 0.5)
			h.Position = UDim2.fromScale(sx, sy)
			h.Size = UDim2.fromOffset(span, 1)
			h.BorderSizePixel = 0
			h.BackgroundColor3 = col
			h.BackgroundTransparency = 0.55
			h.ZIndex = 3
			h.Parent = spaceCanvas
			rayH = h

			local v = Instance.new("Frame")
			v.AnchorPoint = Vector2.new(0.5, 0.5)
			v.Position = UDim2.fromScale(sx, sy)
			v.Size = UDim2.fromOffset(1, span)
			v.BorderSizePixel = 0
			v.BackgroundColor3 = col
			v.BackgroundTransparency = 0.55
			v.ZIndex = 3
			v.Parent = spaceCanvas
			rayV = v
		end

		table.insert(twinkleStars, {
			Core = core,
			RayH = rayH,
			RayV = rayV,
			BaseAlpha = if isBright then 0.14 else starRng:NextNumber(0.28, 0.55),
			Amp = if isBright then 0.26 else starRng:NextNumber(0.24, 0.40),
			Speed = starRng:NextNumber(1.4, 4.2),
			Phase = starRng:NextNumber(0, math.pi * 2),
		})
	end

	-- Real 3D Rotating Gas-Giant Planet with Tilted Icy Rings & Solar Crescent Lighting
	local planetCenter = orbitalPlanetOrigin
	local planetPart = makeStudioPart(
		model,
		"OrbitalGasGiant",
		Vector3.new(7.2, 7.2, 7.2),
		CFrame.new(planetCenter) * orbitalPlanetTilt,
		Palette.Scene.SkyDeep,
		Enum.PartType.Ball,
		0,
		0
	)
	planetPart.Material = Enum.Material.SmoothPlastic
	for _, face in ipairs({
		Enum.NormalId.Front,
		Enum.NormalId.Back,
		Enum.NormalId.Left,
		Enum.NormalId.Right,
		Enum.NormalId.Top,
		Enum.NormalId.Bottom,
	}) do
		local dec = Instance.new("Decal")
		dec.Face = face
		dec.Texture = "rbxassetid://96642737774346"
		dec.Parent = planetPart
	end
	orbitalPlanetPart = planetPart

	-- Subtle translucent atmospheric halo shell around the planet
	local atmoPart = makeStudioPart(
		model,
		"OrbitalPlanetAtmosphere",
		Vector3.new(7.65, 7.65, 7.65),
		CFrame.new(planetCenter),
		Palette.Scene.SkyGlow,
		Enum.PartType.Ball,
		0.86,
		0
	)
	atmoPart.Material = Enum.Material.SmoothPlastic

	-- Real 3D tilted Saturn-style icy planetary ring disc
	local ringPart = makeStudioPart(
		model,
		"OrbitalPlanetRings",
		Vector3.new(15.6, 0.06, 15.6),
		CFrame.new(planetCenter) * orbitalPlanetTilt,
		UITheme.Effects.Bevel.Color,
		Enum.PartType.Block,
		1,
		0
	)
	for _, face in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
		local dec = Instance.new("Decal")
		dec.Face = face
		dec.Texture = "rbxassetid://131044461672347"
		dec.Transparency = 0.08
		dec.Parent = ringPart
	end
	orbitalPlanetRingPart = ringPart

	-- Dedicated Solar Rim Light to give the 3D planet a realistic sunlit crescent + dark night side
	local planetSunAnchor = makeStudioPart(
		model,
		"PlanetSunLight_Anchor",
		Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(planetCenter + Vector3.new(6.8, 5.2, -5.2)),
		UITheme.Effects.Bevel.Color,
		Enum.PartType.Block,
		1,
		0
	)
	local planetSun = Instance.new("PointLight")
	planetSun.Name = "PlanetSunLight"
	planetSun.Color = Palette.Scene.Sun
	planetSun.Brightness = 1.35
	planetSun.Range = 20
	planetSun.Shadows = false
	planetSun.Enabled = false
	planetSun.Parent = planetSunAnchor
	table.insert(roomLights, planetSun)

	-- Real 3D floating meteorites in midground deep space (kept clear of planet silhouette)
	table.clear(floatingAsteroids)
	local spacePropsFolder = Instance.new("Folder")
	spacePropsFolder.Name = "FloatingSpaceAsteroids"
	spacePropsFolder.Parent = model

	local asteroidSpecs = {
		{ name = "Meteorite_01", offset = Vector3.new(-11.5, 3.8, 23), targetSize = 2.4, rot = Vector3.new(0.3, 0.8, 0.2), spin = 0.14, bob = 0.25 },
		{ name = "Meteorite_02", offset = Vector3.new(14.5, 2.2, 24),  targetSize = 2.2, rot = Vector3.new(-0.4, 0.6, 0.5), spin = 0.11, bob = 0.22 },
		{ name = "Meteorite_03", offset = Vector3.new(-13.8, 1.0, 25), targetSize = 1.8, rot = Vector3.new(0.5, -0.5, 0.3), spin = 0.17, bob = 0.18 },
		{ name = "Meteorite_04", offset = Vector3.new(-8.5, 9.8, 26),  targetSize = 1.6, rot = Vector3.new(-0.3, 0.9, -0.2), spin = 0.13, bob = 0.20 },
	}
	for idx, spec in ipairs(asteroidSpecs) do
		local srcModel = Workspace:FindFirstChild(spec.name)
		if srcModel and srcModel:IsA("Model") then
			local clone = srcModel:Clone()
			clone.Name = "Showcase_" .. spec.name
			for _, desc in ipairs(clone:GetDescendants()) do
				if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("ModuleScript") then
					desc:Destroy()
				elseif desc:IsA("BasePart") then
					desc.Anchored = true
					desc.CanCollide = false
					desc.CanTouch = false
					desc.CanQuery = false
					desc.CastShadow = false
				end
			end
			local _, boundsSize = clone:GetBoundingBox()
			local maxDim = math.max(boundsSize.X, boundsSize.Y, boundsSize.Z, 0.1)
			pcall(function()
				clone:ScaleTo(spec.targetSize / maxDim)
			end)
			local basePos = ROOM_ORIGIN + spec.offset
			clone:PivotTo(CFrame.new(basePos))
			clone.Parent = spacePropsFolder
			table.insert(floatingAsteroids, {
				Model = clone,
				BasePos = basePos,
				RotAxis = spec.rot.Unit,
				SpinSpeed = spec.spin,
				BobAmp = spec.bob,
				BobSpeed = 0.65 + idx * 0.18,
				Phase = idx * 1.4,
			})
		end
	end

	-- Studio Backdrop Wash Lights (Shadows = false) + 3-Point Hero Rig (Key + Fill + Dual Rim)
	local function makeLightAnchor(name: string, cf: CFrame): Part
		return makeStudioPart(
			model,
			name .. "_Anchor",
			Vector3.new(0.4, 0.4, 0.4),
			cf,
			UITheme.Effects.Bevel.Color,
			Enum.PartType.Block,
			1,
			0
		)
	end

	local backdropWashCF = CFrame.lookAt(
		ROOM_ORIGIN + Vector3.new(0, 5.0, 2.0),
		ROOM_ORIGIN + Vector3.new(0, 4.0, 14.0)
	)
	local backdropWashAnchor = makeLightAnchor("BackdropWashLight", backdropWashCF)
	local backdropWash = Instance.new("SpotLight")
	backdropWash.Name = "BackdropWashLight"
	backdropWash.Face = Enum.NormalId.Front
	backdropWash.Color = Palette.Scene.WashViolet
	backdropWash.Brightness = 0.25
	backdropWash.Range = 40
	backdropWash.Angle = 78
	backdropWash.Shadows = false
	backdropWash.Enabled = false
	backdropWash.Parent = backdropWashAnchor
	table.insert(roomLights, backdropWash)

	local backdropAmbientAnchor = makeLightAnchor("BackdropUpperAmbient", CFrame.new(ROOM_ORIGIN + Vector3.new(0, 12, 4)))
	local backdropAmbient = Instance.new("PointLight")
	backdropAmbient.Name = "BackdropUpperAmbient"
	backdropAmbient.Color = Palette.Scene.HaloViolet
	backdropAmbient.Brightness = 0.20
	backdropAmbient.Range = 35
	backdropAmbient.Shadows = false
	backdropAmbient.Enabled = false
	backdropAmbient.Parent = backdropAmbientAnchor
	table.insert(roomLights, backdropAmbient)

	local keyAnchor = makeLightAnchor("KeyLight", CFrame.new(ROOM_ORIGIN + Vector3.new(5.2, 6.4, -6.2)))
	local keyLight = Instance.new("PointLight")
	keyLight.Name = "KeyLight"
	keyLight.Color = Palette.Scene.KeyLight
	keyLight.Brightness = 0.85
	keyLight.Range = 30
	keyLight.Shadows = false
	keyLight.Enabled = false
	keyLight.Parent = keyAnchor
	table.insert(roomLights, keyLight)

	local fillAnchor = makeLightAnchor("FillLight", CFrame.new(ROOM_ORIGIN + Vector3.new(-5.6, 4.2, -5.8)))
	local fillLight = Instance.new("PointLight")
	fillLight.Name = "FillLight"
	fillLight.Color = Palette.Scene.FillLight
	fillLight.Brightness = 0.45
	fillLight.Range = 28
	fillLight.Shadows = false
	fillLight.Enabled = false
	fillLight.Parent = fillAnchor
	table.insert(roomLights, fillLight)

	local rimVioletCF = CFrame.lookAt(
		ROOM_ORIGIN + Vector3.new(-4.5, 6.4, 5.8),
		ROOM_ORIGIN + Vector3.new(0, 3.6, 0)
	)
	local rimVioletAnchor = makeLightAnchor("RimSpotViolet", rimVioletCF)
	local rimViolet = Instance.new("SpotLight")
	rimViolet.Name = "RimSpotViolet"
	rimViolet.Face = Enum.NormalId.Front
	rimViolet.Color = AnimeTheme.Colors.AccentViolet
	rimViolet.Brightness = 0.85
	rimViolet.Range = 26
	rimViolet.Angle = 56
	rimViolet.Shadows = false
	rimViolet.Enabled = false
	rimViolet.Parent = rimVioletAnchor
	table.insert(roomLights, rimViolet)

	local rimCyanCF = CFrame.lookAt(
		ROOM_ORIGIN + Vector3.new(4.5, 5.6, 5.6),
		ROOM_ORIGIN + Vector3.new(0, 3.6, 0)
	)
	local rimCyanAnchor = makeLightAnchor("RimSpotCyan", rimCyanCF)
	local rimCyan = Instance.new("SpotLight")
	rimCyan.Name = "RimSpotCyan"
	rimCyan.Face = Enum.NormalId.Front
	rimCyan.Color = Palette.Scene.SkyGlow
	rimCyan.Brightness = 0.65
	rimCyan.Range = 24
	rimCyan.Angle = 48
	rimCyan.Shadows = false
	rimCyan.Enabled = false
	rimCyan.Parent = rimCyanAnchor
	table.insert(roomLights, rimCyan)

	-- Subtle floating ambient light motes behind unit
	local moteHost = makeStudioPart(
		model,
		"AmbientMoteHost",
		Vector3.new(11, 7.5, 3.5),
		CFrame.new(ROOM_ORIGIN + Vector3.new(0, 4.6, 5.2)),
		COLOR_BACKDROP_MID,
		Enum.PartType.Block,
		1,
		0
	)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "StudioAmbientMotes"
	emitter.Enabled = false
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Rate = 5
	emitter.Lifetime = NumberRange.new(3.2, 5.2)
	emitter.Speed = NumberRange.new(0.25, 0.75)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Color = ColorSequence.new(Palette.Scene.EmitterWarm, Palette.Scene.EmitterCool)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.04),
		NumberSequenceKeypoint.new(0.5, 0.13),
		NumberSequenceKeypoint.new(1.0, 0.02),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.25, 0.35),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	emitter.Parent = moteHost
	roomMotesEmitter = emitter

	return model
end

local function setRoomEnvironmentActive(active: boolean)
	for _, light in ipairs(roomLights) do
		if light and light.Parent then
			light.Enabled = active
		end
	end
	if roomMotesEmitter and roomMotesEmitter.Parent then
		roomMotesEmitter.Enabled = active
	end
end

local function clearShowcaseRig()
	if activeAuraFolder then
		activeAuraFolder:Destroy()
		activeAuraFolder = nil
	end
	if activeRig then
		activeRig:Destroy()
		activeRig = nil
	end
	table.clear(activeIdleMotors)
end

local function ensureAccessoryWelds(model: Model)
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	for _, acc in ipairs(model:GetChildren()) do
		if acc:IsA("Accessory") and acc:FindFirstChildWhichIsA("WrapLayer", true) == nil then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local hasWeld = false
				for _, ch in ipairs(handle:GetChildren()) do
					if (ch:IsA("Weld") or ch:IsA("WeldConstraint") or ch:IsA("Motor6D")) and ch.Part0 and ch.Part1 then
						hasWeld = true
						break
					end
				end
				if not hasWeld then
					local targetPart: BasePart? = if head and head:IsA("BasePart")
						then head
						elseif torso and torso:IsA("BasePart") then torso
						else model.PrimaryPart
					if targetPart then
						local wc = Instance.new("WeldConstraint")
						wc.Name = "ShowcaseAccessoryWeld"
						wc.Part0 = targetPart
						wc.Part1 = handle
						wc.Parent = handle
					end
				end
			end
		end
	end
end

local function collectIdleJoints(model: Model)
	table.clear(activeIdleMotors)
	local targetJoints = {
		Waist = true,
		Neck = true,
		LeftShoulder = true,
		RightShoulder = true,
		["Left Shoulder"] = true,
		["Right Shoulder"] = true,
	}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Motor6D") and targetJoints[desc.Name] then
			local canonical = if desc.Name == "Left Shoulder"
				then "LeftShoulder"
				elseif desc.Name == "Right Shoulder" then "RightShoulder"
				else desc.Name
			table.insert(activeIdleMotors, {
				JointName = canonical,
				Motor = desc,
				OrigC0 = desc.C0,
				AnimConstraint = nil,
			})
		elseif desc:IsA("AnimationConstraint") and targetJoints[desc.Name] then
			desc.IsKinematic = true
			desc.Enabled = true
			table.insert(activeIdleMotors, {
				JointName = desc.Name,
				Motor = nil,
				OrigC0 = nil,
				AnimConstraint = desc,
			})
		end
	end
end

local function applyStudioLighting()
	if not isLightingControlled then
		local parked: { { Instance: Atmosphere, OriginalParent: Instance? } } = {}
		local savedBlooms: { { Instance: BloomEffect, Enabled: boolean, Intensity: number, Threshold: number } } = {}
		for _, ch in ipairs(Lighting:GetChildren()) do
			if ch:IsA("Atmosphere") then
				table.insert(parked, { Instance = ch, OriginalParent = ch.Parent })
				ch.Parent = nil
			elseif ch:IsA("BloomEffect") then
				table.insert(savedBlooms, {
					Instance = ch,
					Enabled = ch.Enabled,
					Intensity = ch.Intensity,
					Threshold = ch.Threshold,
				})
				ch.Intensity = math.min(ch.Intensity, 0.08)
				ch.Threshold = 2.0
			end
		end

		savedLightingState = {
			ClockTime = Lighting.ClockTime,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			Brightness = Lighting.Brightness,
			EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
			EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
			ColorShift_Top = Lighting.ColorShift_Top,
			ColorShift_Bottom = Lighting.ColorShift_Bottom,
			FogColor = Lighting.FogColor,
			FogStart = Lighting.FogStart,
			FogEnd = Lighting.FogEnd,
			ExposureCompensation = Lighting.ExposureCompensation,
			GlobalShadows = Lighting.GlobalShadows,
			ParkedAtmospheres = parked,
			SavedBlooms = savedBlooms,
		}
		isLightingControlled = true
	end

	-- Always suppress Bloom inside the space showcase (prevents intermittent white glare/blowout)
	local activePrev = savedLightingState
	if activePrev then
		for _, b in ipairs(activePrev.SavedBlooms) do
			if b.Instance and b.Instance.Parent then
				b.Instance.Enabled = false
			end
		end
	end

	-- Balanced night-space studio lighting (no midday sun clipping on skin/planet)
	Lighting.GlobalShadows = false
	Lighting.ClockTime = 0.5
	Lighting.Ambient = Palette.Scene.Ambient
	Lighting.OutdoorAmbient = Palette.Scene.OutdoorAmbient
	Lighting.Brightness = 0.25
	Lighting.EnvironmentDiffuseScale = 0.25
	Lighting.EnvironmentSpecularScale = 0.18
	Lighting.ColorShift_Top = UITheme.Palette.Surfaces.Scrim
	Lighting.ColorShift_Bottom = UITheme.Palette.Surfaces.Scrim
	Lighting.FogColor = Palette.Scene.Fog
	Lighting.FogStart = 140
	Lighting.FogEnd = 360
	Lighting.ExposureCompensation = -0.15
end

local function restoreStudioLighting()
	if not isLightingControlled then
		return
	end
	isLightingControlled = false

	local prev = savedLightingState
	savedLightingState = nil
	if not prev then
		return
	end

	Lighting.ClockTime = prev.ClockTime
	Lighting.Ambient = prev.Ambient
	Lighting.OutdoorAmbient = prev.OutdoorAmbient
	Lighting.Brightness = prev.Brightness
	Lighting.EnvironmentDiffuseScale = prev.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = prev.EnvironmentSpecularScale
	Lighting.ColorShift_Top = prev.ColorShift_Top
	Lighting.ColorShift_Bottom = prev.ColorShift_Bottom
	Lighting.FogColor = prev.FogColor
	Lighting.FogStart = prev.FogStart
	Lighting.FogEnd = prev.FogEnd
	Lighting.ExposureCompensation = prev.ExposureCompensation
	Lighting.GlobalShadows = prev.GlobalShadows

	for _, entry in ipairs(prev.ParkedAtmospheres) do
		if entry.Instance then
			entry.Instance.Parent = entry.OriginalParent or Lighting
		end
	end
	for _, b in ipairs(prev.SavedBlooms) do
		if b.Instance then
			b.Instance.Enabled = b.Enabled
			b.Instance.Intensity = b.Intensity
			b.Instance.Threshold = b.Threshold
		end
	end
end

local function computeFramingCameraCFrame(): CFrame
	local h = math.clamp(activeRigHeight, 3.2, 10.0)
	local w = math.clamp(activeRigWidth, 2.0, 6.8)
	local dist = math.clamp(math.max(h / 0.44, w / 0.36), 9.4, 21.0)
	local lookY = PEDESTAL_TOP_Y + h * 0.48
	local camY = PEDESTAL_TOP_Y + h * 0.50
	local camPos = Vector3.new(ROOM_ORIGIN.X, camY, ROOM_ORIGIN.Z - dist)
	local lookAt = Vector3.new(ROOM_ORIGIN.X, lookY, ROOM_ORIGIN.Z)
	return CFrame.lookAt(camPos, lookAt)
end

local function applyUnitPoseTransform(dt: number)
	local rig = activeRig
	if not rig or not rig.Parent then
		return
	end

	if not isDragging and math.abs(yawVelocity) > 0.0005 then
		currentYaw += yawVelocity * dt
		yawVelocity *= math.exp(-8 * dt)
	elseif not isDragging then
		yawVelocity = 0
	end

	local t = os.clock()
	if #activeIdleMotors > 0 then
		rig:PivotTo(CFrame.new(activeRigBasePos) * CFrame.Angles(0, currentYaw, 0))
		local breath = math.sin(t * 2.15)
		local sway = math.cos(t * 1.45)

		for _, entry in ipairs(activeIdleMotors) do
			local offset = CFrame.identity
			if entry.JointName == "Waist" then
				offset = CFrame.new(0, 0.02 * breath, 0) * CFrame.Angles(0.022 * breath, 0, 0.012 * sway)
			elseif entry.JointName == "Neck" then
				offset = CFrame.Angles(-0.018 * breath, 0.015 * sway, 0)
			elseif entry.JointName == "LeftShoulder" then
				offset = CFrame.Angles(0.025 * breath, 0, -0.04 + 0.016 * sway)
			elseif entry.JointName == "RightShoulder" then
				offset = CFrame.Angles(0.025 * breath, 0, 0.04 - 0.016 * sway)
			end

			if entry.Motor and entry.Motor.Parent and entry.OrigC0 then
				entry.Motor.Transform = CFrame.identity
				entry.Motor.C0 = entry.OrigC0 * offset
			elseif entry.AnimConstraint and entry.AnimConstraint.Parent then
				entry.AnimConstraint.Transform = offset
			end
		end
	else
		-- Safe fallback float/breathing sway for procedural rigs without Motor6D joints
		local floatY = math.sin(t * 2.2) * 0.045
		rig:PivotTo(CFrame.new(activeRigBasePos + Vector3.new(0, floatY, 0)) * CFrame.Angles(0, currentYaw, 0))
	end
end

local function updateOuterSpaceMotion(dt: number)
	spaceAnimClock += dt
	orbitalPlanetSpin = (orbitalPlanetSpin + dt * 0.22) % (math.pi * 2)
	orbitalRingSpin = (orbitalRingSpin + dt * 0.05) % (math.pi * 2)

	if orbitalPlanetPart and orbitalPlanetPart.Parent then
		orbitalPlanetPart.CFrame = CFrame.new(orbitalPlanetOrigin)
			* orbitalPlanetTilt
			* CFrame.Angles(0, orbitalPlanetSpin, 0)
	end
	if orbitalPlanetRingPart and orbitalPlanetRingPart.Parent then
		orbitalPlanetRingPart.CFrame = CFrame.new(orbitalPlanetOrigin)
			* orbitalPlanetTilt
			* CFrame.Angles(0, orbitalRingSpin, 0)
	end

	for _, s in ipairs(twinkleStars) do
		if s.Core.Parent then
			local wave = 0.5 + 0.5 * math.sin(spaceAnimClock * s.Speed + s.Phase)
			local alpha = math.clamp(s.BaseAlpha + s.Amp * (1.0 - wave), 0.02, 0.94)
			s.Core.BackgroundTransparency = alpha
			if s.RayH and s.RayV then
				local rayAlpha = math.clamp(0.45 + 0.45 * (1.0 - wave), 0.35, 0.95)
				s.RayH.BackgroundTransparency = rayAlpha
				s.RayV.BackgroundTransparency = rayAlpha
			end
		end
	end

	for _, ast in ipairs(floatingAsteroids) do
		if ast.Model.Parent then
			local bobY = math.sin(spaceAnimClock * ast.BobSpeed + ast.Phase) * ast.BobAmp
			local spinCF = CFrame.fromAxisAngle(ast.RotAxis, spaceAnimClock * ast.SpinSpeed + ast.Phase)
			ast.Model:PivotTo(CFrame.new(ast.BasePos + Vector3.new(0, bobY, 0)) * spinCF)
		end
	end
end

local function startIdleLoop()
	if idleConn then
		return
	end
	idleConn = RunService.RenderStepped:Connect(function(dt: number)
		if not isStageActive then
			return
		end
		local stepDt = math.min(dt, 0.05)
		applyUnitPoseTransform(stepDt)
		updateOuterSpaceMotion(stepDt)
	end)
end

local function stopIdleLoop()
	if idleConn then
		idleConn:Disconnect()
		idleConn = nil
	end
end

local function spawnGroundAura(unit: Types.UnitInstance, unitDef: Types.UnitDefinition?)
	local isSpecial = unit.IsEvolved == true or unit.Potential == "S" or (unitDef ~= nil and unitDef.IsEvolvedForm == true)
	if not isSpecial or not roomModel then
		return
	end

	-- Silhouette rim glow + upward subtle motes only (ZERO exposed circular discs or floor planes)
	local auraColor = if unitDef then unitDef.PrimaryColor else Palette.Scene.AuraFallback
	local folder = Instance.new("Folder")
	folder.Name = "ShowcaseUnitAura"
	folder.Parent = roomModel
	activeAuraFolder = folder

	local auraHost = makeStudioPart(
		folder,
		"AuraMoteHost",
		Vector3.new(2.8, 0.4, 2.8),
		CFrame.new(ROOM_ORIGIN.X, PEDESTAL_TOP_Y + 0.4, ROOM_ORIGIN.Z + 0.6),
		auraColor,
		Enum.PartType.Block,
		1,
		0
	)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "ShowcaseHeroAuraSparks"
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Rate = 8
	emitter.Lifetime = NumberRange.new(1.6, 2.8)
	emitter.Speed = NumberRange.new(0.8, 1.8)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Color = ColorSequence.new(auraColor:Lerp(UITheme.Effects.Bevel.Color, 0.35), auraColor)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.03),
		NumberSequenceKeypoint.new(0.4, 0.10),
		NumberSequenceKeypoint.new(1.0, 0.0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.25, 0.3),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	emitter.Parent = auraHost

	local auraLight = Instance.new("PointLight")
	auraLight.Color = auraColor
	auraLight.Brightness = 0.85
	auraLight.Range = 9
	auraLight.Shadows = false
	auraLight.Parent = auraHost
end

local function restorePriorCamera(yieldToTower: boolean)
	if activeCamTween then
		activeCamTween:Cancel()
		activeCamTween = nil
	end

	local prev = savedCamState
	savedCamState = nil
	isCameraControlled = false

	if yieldToTower or not UnitShowcaseRoom.IsCameraStageAvailable() then
		return
	end

	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	if prev then
		cam.FieldOfView = prev.FieldOfView
		cam.CameraType = prev.CameraType
		if prev.CameraSubject and prev.CameraSubject.Parent then
			cam.CameraSubject = prev.CameraSubject
		elseif localPlayer and localPlayer.Character then
			local hum = localPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				cam.CameraSubject = hum
			end
		end
		if prev.CameraType == Enum.CameraType.Scriptable then
			cam.CFrame = prev.CFrame
		end
	else
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		if localPlayer and localPlayer.Character then
			local hum = localPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				cam.CameraSubject = hum
			end
		end
	end
end

local function tweenStudioCamera(instant: boolean?)
	local cam = Workspace.CurrentCamera
	if not cam or not UnitShowcaseRoom.IsCameraStageAvailable() then
		return
	end

	local isFirstEnter = not isCameraControlled
	if isFirstEnter then
		savedCamState = {
			CameraType = cam.CameraType,
			CFrame = cam.CFrame,
			CameraSubject = cam.CameraSubject,
			FieldOfView = cam.FieldOfView,
		}
		isCameraControlled = true
	end

	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = STUDIO_FOV

	local targetCF = computeFramingCameraCFrame()
	if activeCamTween then
		activeCamTween:Cancel()
		activeCamTween = nil
	end

	if instant or isFirstEnter then
		cam.CFrame = targetCF
	else
		local tw = TweenService:Create(
			cam,
			TweenInfo.new(0.26, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ CFrame = targetCF }
		)
		activeCamTween = tw
		tw:Play()
	end
end

local function bindSafetyHooks()
	if safetyHooksBound then
		return
	end
	safetyHooksBound = true

	if localPlayer then
		localPlayer:GetAttributeChangedSignal("CombatMode"):Connect(function()
			if not UnitShowcaseRoom.IsCameraStageAvailable() then
				restoreStudioLighting()
				setRoomEnvironmentActive(false)
				if isCameraControlled then
					restorePriorCamera(true)
				end
			end
		end)
		localPlayer.CharacterRemoving:Connect(function()
			restoreStudioLighting()
			if isCameraControlled then
				restorePriorCamera(false)
			end
		end)
	end
end

function UnitShowcaseRoom.IsCameraStageAvailable(): boolean
	if localPlayer and localPlayer:GetAttribute("CombatMode") == "Tower" then
		return false
	end
	local state = TowerTacticalController.GetState()
	if state and state.InTower == true then
		return false
	end
	return true
end

function UnitShowcaseRoom.BeginDrag()
	isDragging = true
	yawVelocity = 0
end

function UnitShowcaseRoom.UpdateDrag(deltaX: number)
	if not isDragging or not activeRig then
		return
	end
	local deltaYaw = deltaX * 0.012
	currentYaw += deltaYaw
	yawVelocity = deltaYaw * 24
end

function UnitShowcaseRoom.EndDrag()
	isDragging = false
end

function UnitShowcaseRoom.ShowUnit(unit: Types.UnitInstance?)
	local sameInstance = (
		unit ~= nil
		and activeShownGUID == unit.GUID
		and activeShownUnitId == unit.UnitId
		and activeShownPotential == unit.Potential
		and activeShownEvolved == unit.IsEvolved
		and activeRig ~= nil
		and activeRig.Parent ~= nil
	)
	if sameInstance then
		return
	end

	if not unit or unit.GUID ~= activeShownGUID then
		currentYaw = DEFAULT_YAW
		yawVelocity = 0
	end

	activeShownGUID = if unit then unit.GUID else nil
	activeShownUnitId = if unit then unit.UnitId else nil
	activeShownPotential = if unit then unit.Potential else nil
	activeShownEvolved = if unit then unit.IsEvolved else nil

	-- Handle fallback viewport path when camera stage is unavailable (e.g. inside Tower battle)
	if not UnitShowcaseRoom.IsCameraStageAvailable() then
		restoreStudioLighting()
		clearShowcaseRig()
		if activeFallbackParent and activeFallbackParent.Parent then
			clearFallbackViewport(activeFallbackParent)
			if unit then
				local def = GameConfig.Units[unit.UnitId]
				local isEvo = unit.IsEvolved == true or (def ~= nil and def.IsEvolvedForm == true)
				pcall(PortraitAndIconRenderer.AttachFullBodyInspectorRig, activeFallbackParent, unit.UnitId, isEvo, unit.Potential)
			end
		end
		return
	end

	clearFallbackViewport(activeFallbackParent)
	clearShowcaseRig()

	if not unit then
		activeRigHeight = 5.4
		activeRigWidth = 2.6
		if isStageActive then
			tweenStudioCamera(false)
		end
		return
	end

	local room = ensureRoom()
	local rig, _isExternal = PortraitAndIconRenderer.CloneFullBodyDisplayRig(unit.UnitId)
	rig.Name = "ShowcaseUnit_" .. unit.UnitId

	for _, desc in ipairs(rig:GetDescendants()) do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("BillboardGui") or desc:IsA("SurfaceGui") or desc:IsA("Sound") then
			desc:Destroy()
		elseif desc:IsA("Animator") then
			desc:Destroy()
		elseif desc:IsA("Humanoid") then
			desc.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			desc.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			desc.AutoRotate = false
			desc.WalkSpeed = 0
			desc.JumpPower = 0
			desc.PlatformStand = false
			desc.EvaluateStateMachine = false
		elseif desc:IsA("BasePart") then
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = (desc.Transparency < 0.5 and desc.Name ~= "HumanoidRootPart")
		end
	end

	local root = rig.PrimaryPart
		or rig:FindFirstChild("HumanoidRootPart")
		or rig:FindFirstChild("UpperTorso")
		or rig:FindFirstChild("Torso")
		or rig:FindFirstChildWhichIsA("BasePart")
	if root and root:IsA("BasePart") then
		rig.PrimaryPart = root
		root.Anchored = true
		if root.Name == "HumanoidRootPart" then
			root.Transparency = 1
		end
	end

	ensureAccessoryWelds(rig)

	-- Reset upright at center stage first, parent to room, then ground feet cleanly onto pedestal via GetBoundingBox
	rig:PivotTo(CFrame.new(ROOM_ORIGIN.X, PEDESTAL_TOP_Y + 3.0, ROOM_ORIGIN.Z) * CFrame.Angles(0, currentYaw, 0))
	rig.Parent = room

	local bbCF, bbSize = rig:GetBoundingBox()
	local minY = bbCF.Position.Y - bbSize.Y * 0.5
	local centerDeltaX = ROOM_ORIGIN.X - bbCF.Position.X
	local centerDeltaZ = ROOM_ORIGIN.Z - bbCF.Position.Z
	local groundDeltaY = PEDESTAL_TOP_Y - minY
	local groundedPivot = rig:GetPivot() + Vector3.new(centerDeltaX, groundDeltaY, centerDeltaZ)
	rig:PivotTo(groundedPivot)

	activeRig = rig
	activeRigBasePos = groundedPivot.Position
	activeRigHeight = bbSize.Y
	activeRigWidth = math.max(bbSize.X, bbSize.Z)

	collectIdleJoints(rig)

	local def = GameConfig.Units[unit.UnitId]
	spawnGroundAura(unit, def)

	if isStageActive then
		startIdleLoop()
		tweenStudioCamera(false)
	end
end

function UnitShowcaseRoom.Enter(fallbackViewportParent: Frame?, unit: Types.UnitInstance?)
	bindSafetyHooks()
	activeFallbackParent = fallbackViewportParent
	isStageActive = true

	if UnitShowcaseRoom.IsCameraStageAvailable() then
		ensureRoom()
		applyStudioLighting()
		setRoomEnvironmentActive(true)
		clearFallbackViewport(fallbackViewportParent)
		activeShownGUID = nil
		activeShownUnitId = nil
		activeShownPotential = nil
		activeShownEvolved = nil
		UnitShowcaseRoom.ShowUnit(unit)
		startIdleLoop()
		tweenStudioCamera(true)
	else
		restoreStudioLighting()
		setRoomEnvironmentActive(false)
		clearShowcaseRig()
		stopIdleLoop()
		activeShownGUID = nil
		activeShownUnitId = nil
		activeShownPotential = nil
		activeShownEvolved = nil
		UnitShowcaseRoom.ShowUnit(unit)
	end
end

function UnitShowcaseRoom.Exit()
	isStageActive = false
	isDragging = false
	yawVelocity = 0
	stopIdleLoop()
	clearShowcaseRig()
	setRoomEnvironmentActive(false)
	restoreStudioLighting()
	clearFallbackViewport(activeFallbackParent)
	activeShownGUID = nil
	activeShownUnitId = nil
	activeShownPotential = nil
	activeShownEvolved = nil

	if isCameraControlled then
		restorePriorCamera(false)
	end
end

-- Pre-build showcase room & Galaxy backdrop so opening Inventory is instantaneous
task.defer(ensureRoom)

return UnitShowcaseRoom
