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

local COLOR_BACKDROP_BASE = Color3.fromHex("#05030A")
local COLOR_BACKDROP_MID = Color3.fromHex("#1E1038")
local COLOR_BACKDROP_LOW = Color3.fromHex("#080512")

local localPlayer = Players.LocalPlayer

local roomModel: Model? = nil
local roomLights: { Light } = {}
local roomMotesEmitter: ParticleEmitter? = nil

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

	-- Seamless single curved SmoothPlastic Cylinder backdrop (wide 160-stud span, rich royal violet)
	makeStudioPart(
		model,
		"StudioCurvedBackdrop",
		Vector3.new(120, 160, 160),
		CFrame.new(ROOM_ORIGIN + Vector3.new(0, 4, 92)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromHex("#3B2B76"),
		Enum.PartType.Cylinder,
		0,
		0
	)

	-- Studio Backdrop Wash Lights (Shadows = false) + 3-Point Hero Rig (Key + Fill + Dual Rim)
	local function makeLightAnchor(name: string, cf: CFrame): Part
		return makeStudioPart(
			model,
			name .. "_Anchor",
			Vector3.new(0.4, 0.4, 0.4),
			cf,
			Color3.new(1, 1, 1),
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
	backdropWash.Color = Color3.fromHex("#8B6CF6")
	backdropWash.Brightness = 1.15
	backdropWash.Range = 75
	backdropWash.Angle = 78
	backdropWash.Shadows = false
	backdropWash.Enabled = false
	backdropWash.Parent = backdropWashAnchor
	table.insert(roomLights, backdropWash)

	local backdropAmbientAnchor = makeLightAnchor("BackdropUpperAmbient", CFrame.new(ROOM_ORIGIN + Vector3.new(0, 12, 4)))
	local backdropAmbient = Instance.new("PointLight")
	backdropAmbient.Name = "BackdropUpperAmbient"
	backdropAmbient.Color = Color3.fromHex("#A78BFA")
	backdropAmbient.Brightness = 0.38
	backdropAmbient.Range = 65
	backdropAmbient.Shadows = false
	backdropAmbient.Enabled = false
	backdropAmbient.Parent = backdropAmbientAnchor
	table.insert(roomLights, backdropAmbient)

	local keyAnchor = makeLightAnchor("KeyLight", CFrame.new(ROOM_ORIGIN + Vector3.new(5.2, 6.4, -6.2)))
	local keyLight = Instance.new("PointLight")
	keyLight.Name = "KeyLight"
	keyLight.Color = Color3.fromRGB(255, 244, 232)
	keyLight.Brightness = 0.68
	keyLight.Range = 30
	keyLight.Shadows = true
	keyLight.Enabled = false
	keyLight.Parent = keyAnchor
	table.insert(roomLights, keyLight)

	local fillAnchor = makeLightAnchor("FillLight", CFrame.new(ROOM_ORIGIN + Vector3.new(-5.6, 4.2, -5.8)))
	local fillLight = Instance.new("PointLight")
	fillLight.Name = "FillLight"
	fillLight.Color = Color3.fromRGB(184, 198, 255)
	fillLight.Brightness = 0.32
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
	rimViolet.Color = Color3.fromHex("#C084FC")
	rimViolet.Brightness = 0.95
	rimViolet.Range = 28
	rimViolet.Angle = 56
	rimViolet.Shadows = true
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
	rimCyan.Color = Color3.fromHex("#60A5FA")
	rimCyan.Brightness = 0.48
	rimCyan.Range = 26
	rimCyan.Angle = 48
	rimCyan.Shadows = true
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
	emitter.Color = ColorSequence.new(Color3.fromRGB(224, 206, 255), Color3.fromRGB(165, 132, 255))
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
				ch.Intensity = 0.02
				ch.Threshold = 2.5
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
	else
		local prev = savedLightingState
		if prev then
			for _, b in ipairs(prev.SavedBlooms) do
				if b.Instance and b.Instance.Parent then
					b.Instance.Intensity = 0.02
					b.Instance.Threshold = 2.5
				end
			end
		end
	end

	Lighting.GlobalShadows = true
	Lighting.ClockTime = 21.5
	Lighting.Ambient = Color3.fromRGB(66, 64, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(52, 50, 70)
	Lighting.Brightness = 0.20
	Lighting.EnvironmentDiffuseScale = 0.22
	Lighting.EnvironmentSpecularScale = 0.20
	Lighting.ColorShift_Top = Color3.new(0, 0, 0)
	Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
	Lighting.FogColor = Color3.fromHex("#1B123A")
	Lighting.FogStart = 36
	Lighting.FogEnd = 105
	Lighting.ExposureCompensation = -0.18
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

local function startIdleLoop()
	if idleConn then
		return
	end
	idleConn = RunService.RenderStepped:Connect(function(dt: number)
		if not isStageActive then
			return
		end
		applyUnitPoseTransform(math.min(dt, 0.05))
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
	local auraColor = if unitDef then unitDef.PrimaryColor else Color3.fromRGB(168, 85, 247)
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
	emitter.Color = ColorSequence.new(auraColor:Lerp(Color3.new(1, 1, 1), 0.35), auraColor)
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

	if not isCameraControlled then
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

	if instant then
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
		tweenStudioCamera(false)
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

return UnitShowcaseRoom

