--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local VFXToolkit = {}

export type R15SkillPose = {
	Root: CFrame,
	Waist: CFrame,
	Neck: CFrame,
	LeftShoulder: CFrame,
	RightShoulder: CFrame,
	LeftElbow: CFrame,
	RightElbow: CFrame,
	LeftWrist: CFrame,
	RightWrist: CFrame,
	LeftHip: CFrame,
	RightHip: CFrame,
	LeftKnee: CFrame,
	RightKnee: CFrame,
	LeftAnkle: CFrame,
	RightAnkle: CFrame,
}

export type PoseDegSpec = {
	RootPos: Vector3?,
	Root: Vector3?,
	Waist: Vector3?,
	Neck: Vector3?,
	LeftShoulderPos: Vector3?,
	LeftShoulder: Vector3?,
	RightShoulderPos: Vector3?,
	RightShoulder: Vector3?,
	LeftElbow: Vector3?,
	RightElbow: Vector3?,
	LeftWrist: Vector3?,
	RightWrist: Vector3?,
	LeftHip: Vector3?,
	RightHip: Vector3?,
	LeftKnee: Vector3?,
	RightKnee: Vector3?,
	LeftAnkle: Vector3?,
	RightAnkle: Vector3?,
}

export type PoseKeyframe = {
	Time: number,
	Pose: R15SkillPose,
	HoverY: number?,
	LungeZ: number?,
}

export type EnergyBeamHandle = {
	Root: Folder,
	Update: (self: EnergyBeamHandle, muzzlePos: Vector3, endPos: Vector3, elapsed: number, dt: number?) -> (),
	Destroy: (self: EnergyBeamHandle, fadeSec: number?) -> (),
}

export type SakugaCardOptions = {
	Name: string?,
	Color: Color3?,
	DeepRimColor: Color3?,
	CrossPlanes: boolean?,
	Brightness: number?,
	StartScale: number?,
	EndScale: number?,
	SpinDegPerSec: number?,
	TravelOffset: Vector3?,
	LifeSec: number?,
	StartTransparency: number?,
}

local MAX_POINT_LIGHT_BRIGHTNESS = 1.65
local MAX_LIGHT_EMISSION = 0.82
local DEFAULT_ENERGY_BRIGHTNESS = 3.5
local MIN_HIGHLIGHT_FILL_TRANSPARENCY = 0.86

local function applyMeshShellTexture(part: BasePart, texId: string?)
	if texId and part:IsA("MeshPart") then
		pcall(function()
			(part :: MeshPart).TextureID = texId
		end)
	end
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

function VFXToolkit.SmootherStep(t: number): number
	local c = clamp01(t)
	return c * c * c * (c * (c * 6 - 15) + 10)
end

function VFXToolkit.SubProgress(elapsed: number, tStart: number, tEnd: number): number
	if tEnd <= tStart then
		return if elapsed >= tEnd then 1 else 0
	end
	return clamp01((elapsed - tStart) / (tEnd - tStart))
end

local function radCF(deg: Vector3?): CFrame
	if not deg then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(deg.X), math.rad(deg.Y), math.rad(deg.Z))
end

local PROP_ANCESTOR_KEYWORDS = { "dummy", "trainingdummy", "npc", "enemy", "unit", "decor", "prop" }
local FLOOR_PART_KEYWORDS = {
	"floor",
	"ground",
	"terrain",
	"baseplate",
	"platform",
	"slab",
	"road",
	"path",
	"plaza",
	"tile",
	"courtyard",
	"yard",
	"stone",
	"rock",
	"cliff",
	"deck",
	"bridge",
	"step",
	"stair",
	"pedestal",
}
local EXCLUDE_CONTAINER_NAMES = {
	"ClientVFX",
	"ClientUnitVisuals",
	"ClientEnemyVisuals",
	"CombatVFX",
	"Units",
	"Enemies",
}

local floorRaycastParams = RaycastParams.new()
floorRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
floorRaycastParams.RespectCanCollide = true

local function matchesAnyKeyword(nameStr: string, keywords: { string }): boolean
	local lower = string.lower(nameStr)
	for _, kw in ipairs(keywords) do
		if string.find(lower, kw, 1, true) then
			return true
		end
	end
	return false
end

local function findPropAncestorModel(inst: Instance): Model?
	local cur: Instance? = inst.Parent
	while cur and cur ~= Workspace do
		if cur:IsA("Model") and matchesAnyKeyword(cur.Name, PROP_ANCESTOR_KEYWORDS) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function isValidFloorHit(hitInstance: Instance, hitNormal: Vector3): (boolean, Instance?)
	if hitInstance:IsA("Terrain") then
		return true, nil
	end
	if hitNormal.Y < 0.70 or not hitInstance:IsA("BasePart") then
		return false, hitInstance
	end
	local propModel = findPropAncestorModel(hitInstance)
	if propModel then
		return false, propModel
	end
	if matchesAnyKeyword(hitInstance.Name, FLOOR_PART_KEYWORDS) then
		return true, nil
	end
	if math.max(hitInstance.Size.X, hitInstance.Size.Z) >= 6.0 then
		return true, nil
	end
	return false, hitInstance
end

function VFXToolkit.ResolveFloorY(pos: Vector3, resolverFn: ((Vector3) -> number)?): number
	if resolverFn then
		return resolverFn(pos)
	end

	local filter: { Instance } = {}
	local localPlayer = Players.LocalPlayer
	if localPlayer and localPlayer.Character then
		table.insert(filter, localPlayer.Character)
	end
	for _, containerName in ipairs(EXCLUDE_CONTAINER_NAMES) do
		local container = Workspace:FindFirstChild(containerName)
		if container then
			table.insert(filter, container)
		end
	end
	floorRaycastParams.FilterDescendantsInstances = filter

	local curY = pos.Y + 4.0
	local bottomY = pos.Y - 60.0
	for _ = 1, 6 do
		local span = curY - bottomY
		if span <= 0.1 then
			break
		end
		local result = Workspace:Raycast(Vector3.new(pos.X, curY, pos.Z), Vector3.new(0, -span, 0), floorRaycastParams)
		if not result then
			break
		end
		local valid, rejectTarget = isValidFloorHit(result.Instance, result.Normal)
		if valid then
			return result.Position.Y
		end
		if rejectTarget then
			table.insert(filter, rejectTarget)
			floorRaycastParams.FilterDescendantsInstances = filter
		end
		curY = result.Position.Y - 0.15
	end

	local char = if localPlayer then localPlayer.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position.Y - 3.0
	end
	return pos.Y - 3.0
end

function VFXToolkit.NeutralPose(): R15SkillPose
	return {
		Root = CFrame.identity,
		Waist = CFrame.identity,
		Neck = CFrame.identity,
		LeftShoulder = CFrame.Angles(0, 0, math.rad(-6)),
		RightShoulder = CFrame.Angles(0, 0, math.rad(6)),
		LeftElbow = CFrame.Angles(math.rad(14), 0, 0),
		RightElbow = CFrame.Angles(math.rad(14), 0, 0),
		LeftWrist = CFrame.identity,
		RightWrist = CFrame.identity,
		LeftHip = CFrame.Angles(0, 0, math.rad(-2)),
		RightHip = CFrame.Angles(0, 0, math.rad(2)),
		LeftKnee = CFrame.Angles(math.rad(-3), 0, 0),
		RightKnee = CFrame.Angles(math.rad(-3), 0, 0),
		LeftAnkle = CFrame.identity,
		RightAnkle = CFrame.identity,
	}
end

function VFXToolkit.BuildPoseFromDeg(spec: PoseDegSpec): R15SkillPose
	local lShRot = spec.LeftShoulder or Vector3.new(0, 0, -6)
	local rShRot = spec.RightShoulder or Vector3.new(0, 0, 6)
	local lElRot = spec.LeftElbow or Vector3.new(14, 0, 0)
	local rElRot = spec.RightElbow or Vector3.new(14, 0, 0)
	local lHipRot = spec.LeftHip or Vector3.new(0, 0, -2)
	local rHipRot = spec.RightHip or Vector3.new(0, 0, 2)
	local lKneeRot = spec.LeftKnee or Vector3.new(-3, 0, 0)
	local rKneeRot = spec.RightKnee or Vector3.new(-3, 0, 0)

	local rootCF = radCF(spec.Root)
	if spec.RootPos then
		rootCF = CFrame.new(spec.RootPos) * rootCF
	end
	local lShCF = radCF(lShRot)
	if spec.LeftShoulderPos then
		lShCF = CFrame.new(spec.LeftShoulderPos) * lShCF
	end
	local rShCF = radCF(rShRot)
	if spec.RightShoulderPos then
		rShCF = CFrame.new(spec.RightShoulderPos) * rShCF
	end

	return {
		Root = rootCF,
		Waist = radCF(spec.Waist),
		Neck = radCF(spec.Neck),
		LeftShoulder = lShCF,
		RightShoulder = rShCF,
		LeftElbow = radCF(lElRot),
		RightElbow = radCF(rElRot),
		LeftWrist = radCF(spec.LeftWrist),
		RightWrist = radCF(spec.RightWrist),
		LeftHip = radCF(lHipRot),
		RightHip = radCF(rHipRot),
		LeftKnee = radCF(lKneeRot),
		RightKnee = radCF(rKneeRot),
		LeftAnkle = radCF(spec.LeftAnkle),
		RightAnkle = radCF(spec.RightAnkle),
	}
end

function VFXToolkit.LerpPose(poseA: R15SkillPose, poseB: R15SkillPose, alpha: number): R15SkillPose
	local a = clamp01(alpha)
	return {
		Root = poseA.Root:Lerp(poseB.Root, a),
		Waist = poseA.Waist:Lerp(poseB.Waist, a),
		Neck = poseA.Neck:Lerp(poseB.Neck, a),
		LeftShoulder = poseA.LeftShoulder:Lerp(poseB.LeftShoulder, a),
		RightShoulder = poseA.RightShoulder:Lerp(poseB.RightShoulder, a),
		LeftElbow = poseA.LeftElbow:Lerp(poseB.LeftElbow, a),
		RightElbow = poseA.RightElbow:Lerp(poseB.RightElbow, a),
		LeftWrist = poseA.LeftWrist:Lerp(poseB.LeftWrist, a),
		RightWrist = poseA.RightWrist:Lerp(poseB.RightWrist, a),
		LeftHip = poseA.LeftHip:Lerp(poseB.LeftHip, a),
		RightHip = poseA.RightHip:Lerp(poseB.RightHip, a),
		LeftKnee = poseA.LeftKnee:Lerp(poseB.LeftKnee, a),
		RightKnee = poseA.RightKnee:Lerp(poseB.RightKnee, a),
		LeftAnkle = poseA.LeftAnkle:Lerp(poseB.LeftAnkle, a),
		RightAnkle = poseA.RightAnkle:Lerp(poseB.RightAnkle, a),
	}
end

function VFXToolkit.EvaluatePoseTimeline(
	keyframes: { PoseKeyframe },
	elapsed: number,
	totalDur: number,
	rigScale: number?
): (R15SkillPose, number, number)
	local scale = rigScale or 1
	local neutral = VFXToolkit.NeutralPose()
	if #keyframes == 0 then
		return neutral, 0, 0
	end

	local t = math.clamp(elapsed, 0, totalDur)
	local pose = keyframes[1].Pose
	local hoverY = keyframes[1].HoverY or 0
	local lungeZ = keyframes[1].LungeZ or 0

	if #keyframes == 1 then
		pose = keyframes[1].Pose
	elseif t <= keyframes[1].Time then
		pose = keyframes[1].Pose
		hoverY = keyframes[1].HoverY or 0
		lungeZ = keyframes[1].LungeZ or 0
	elseif t >= keyframes[#keyframes].Time then
		local last = keyframes[#keyframes]
		pose = last.Pose
		hoverY = last.HoverY or 0
		lungeZ = last.LungeZ or 0
	else
		for i = 1, #keyframes - 1 do
			local kfA = keyframes[i]
			local kfB = keyframes[i + 1]
			if t >= kfA.Time and t <= kfB.Time then
				local segAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, kfA.Time, kfB.Time))
				pose = VFXToolkit.LerpPose(kfA.Pose, kfB.Pose, segAlpha)
				local hA = kfA.HoverY or 0
				local hB = kfB.HoverY or 0
				hoverY = hA + (hB - hA) * segAlpha
				local lA = kfA.LungeZ or 0
				local lB = kfB.LungeZ or 0
				lungeZ = lA + (lB - lA) * segAlpha
				break
			end
		end
	end

	-- Smooth 0.22s entry and 0.32s exit blending so R15 limbs never pop or hitch
	local entryWindow = math.min(0.22, totalDur * 0.25)
	if entryWindow > 0.01 and t < entryWindow then
		local entryAlpha = VFXToolkit.SmootherStep(t / entryWindow)
		pose = VFXToolkit.LerpPose(neutral, pose, entryAlpha)
		hoverY *= entryAlpha
		lungeZ *= entryAlpha
	end

	local exitStart = math.max(entryWindow, totalDur - math.min(0.32, totalDur * 0.28))
	if t > exitStart and totalDur > exitStart then
		local exitAlpha = VFXToolkit.SmootherStep((t - exitStart) / (totalDur - exitStart))
		pose = VFXToolkit.LerpPose(pose, neutral, exitAlpha)
		hoverY *= (1 - exitAlpha)
		lungeZ *= (1 - exitAlpha)
	end

	return pose, hoverY * scale, lungeZ * scale
end

function VFXToolkit.MakeSafePart(
	parent: Instance,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function makeSafeLight(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = math.clamp(range, 4, 45)
	pl.Brightness = math.min(brightness, MAX_POINT_LIGHT_BRIGHTNESS)
	pl.Shadows = false
	pl.Parent = parent
	return pl
end

function VFXToolkit.SpawnVFXMesh(
	parent: Instance,
	meshName: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	tweenDur: number?,
	tweenGoal: { [string]: any }?
): BasePart
	local mat = material or Enum.Material.SmoothPlastic
	local trans = transparency or 0.25
	local mesh = VFXAssets.CreateMeshPart(meshName, parent, size, cf, color, mat, trans, false)
	local part: BasePart
	if mesh then
		part = mesh
	else
		part = VFXToolkit.MakeSafePart(parent, meshName .. "_Fallback", Enum.PartType.Ball, size, cf, color, mat, trans)
	end

	if tweenDur and tweenDur > 0 and tweenGoal then
		TweenService:Create(part, TweenInfo.new(tweenDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), tweenGoal):Play()
		Debris:AddItem(part, tweenDur + 0.06)
	end

	return part
end

local function createSelfLitFaceImage(
	part: BasePart,
	face: Enum.NormalId,
	textureId: string,
	color: Color3,
	transparency: number,
	brightness: number
): ImageLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = false
	gui.Parent = part

	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = textureId
	img.ImageColor3 = color
	img.ImageTransparency = clamp01(transparency)
	img.Parent = gui
	return img
end

function VFXToolkit.SpawnDecalPlate(
	parent: Instance,
	name: string,
	textureId: string,
	centerPos: Vector3,
	diameter: number,
	color: Color3,
	transparency: number,
	lifeSec: number,
	rotDegY: number?
): Part
	local yaw = math.rad(rotDegY or 0)
	local plate = VFXToolkit.MakeSafePart(
		parent,
		name,
		Enum.PartType.Block,
		Vector3.new(diameter, 0.05, diameter),
		CFrame.new(centerPos) * CFrame.Angles(0, yaw, 0),
		color,
		Enum.Material.SmoothPlastic,
		1
	)

	local isEarthyMark = (
		textureId == VFXAssets.Textures.Ground_ScorchMark
		or textureId == VFXAssets.Textures.Ground_CraterCrack
	)
	local startTrans = clamp01(transparency)

	if isEarthyMark then
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Top
		decal.Texture = textureId
		decal.Color3 = color
		decal.Transparency = startTrans
		decal.Parent = plate

		if lifeSec > 0 then
			local fadeDur = math.min(0.35, lifeSec * 0.4)
			task.delay(math.max(0.02, lifeSec - fadeDur), function()
				if decal.Parent then
					TweenService:Create(decal, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end)
			Debris:AddItem(plate, lifeSec + 0.06)
		end
	else
		local img = createSelfLitFaceImage(plate, Enum.NormalId.Top, textureId, color, startTrans, 3.2)
		if lifeSec > 0 then
			local fadeDur = math.min(0.35, lifeSec * 0.4)
			task.delay(math.max(0.02, lifeSec - fadeDur), function()
				if img.Parent then
					TweenService:Create(img, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						ImageTransparency = 1,
					}):Play()
				end
			end)
			Debris:AddItem(plate, lifeSec + 0.06)
		end
	end

	return plate
end

function VFXToolkit.SpawnSakugaCard3D(
	parent: Instance,
	cf: CFrame,
	textureId: string,
	sizeX: number,
	sizeY: number,
	options: SakugaCardOptions?
): Model
	local opts = options or {} :: SakugaCardOptions
	local cardGroup = Instance.new("Model")
	cardGroup.Name = opts.Name or "SakugaCard3D"
	if not parent.Parent then
		return cardGroup
	end

	local color = opts.Color or Color3.new(1, 1, 1)
	local deepRimColor = opts.DeepRimColor
	local crossPlanes = opts.CrossPlanes == true
	local brightness = opts.Brightness or 3.6
	local startScale = opts.StartScale or 1.0
	local endScale = opts.EndScale or startScale
	local spinRadPerSec = math.rad(opts.SpinDegPerSec or 0)
	local travelOffset = opts.TravelOffset or Vector3.zero
	local lifeSec = math.max(0.08, opts.LifeSec or 0.85)
	local startTrans = clamp01(opts.StartTransparency or 0.02)

	type CardEntry = {
		Part: Part,
		RotOffset: CFrame,
		WidthScale: number,
		FrontImg: ImageLabel,
		BackImg: ImageLabel,
		BaseTrans: number,
	}
	local cards: { CardEntry } = {}
	local planeRots = if crossPlanes then { CFrame.identity, CFrame.Angles(0, math.pi * 0.5, 0) } else { CFrame.identity }

	for idx, planeRot in ipairs(planeRots) do
		local mainPart = VFXToolkit.MakeSafePart(
			cardGroup,
			"SakugaCardMain_" .. tostring(idx),
			Enum.PartType.Block,
			Vector3.new(sizeX * startScale, sizeY * startScale, 0.06),
			cf * planeRot,
			color,
			Enum.Material.SmoothPlastic,
			1
		)
		local frontImg = createSelfLitFaceImage(mainPart, Enum.NormalId.Front, textureId, color, startTrans, brightness)
		local backImg = createSelfLitFaceImage(mainPart, Enum.NormalId.Back, textureId, color, startTrans, brightness)
		table.insert(cards, {
			Part = mainPart,
			RotOffset = planeRot,
			WidthScale = 1.0,
			FrontImg = frontImg,
			BackImg = backImg,
			BaseTrans = startTrans,
		})
		if idx == 1 then
			cardGroup.PrimaryPart = mainPart
		end

		if deepRimColor then
			local rimTrans = math.min(0.92, startTrans + 0.08)
			local rimPart = VFXToolkit.MakeSafePart(
				cardGroup,
				"SakugaCardRim_" .. tostring(idx),
				Enum.PartType.Block,
				Vector3.new(sizeX * 1.06 * startScale, sizeY * 1.06 * startScale, 0.02),
				cf * planeRot,
				deepRimColor,
				Enum.Material.SmoothPlastic,
				1
			)
			local rimFront = createSelfLitFaceImage(rimPart, Enum.NormalId.Front, textureId, deepRimColor, rimTrans, 1.6)
			local rimBack = createSelfLitFaceImage(rimPart, Enum.NormalId.Back, textureId, deepRimColor, rimTrans, 1.6)
			table.insert(cards, {
				Part = rimPart,
				RotOffset = planeRot,
				WidthScale = 1.06,
				FrontImg = rimFront,
				BackImg = rimBack,
				BaseTrans = rimTrans,
			})
		end
	end

	cardGroup.Parent = parent

	local elapsed = 0
	local fadeStart = lifeSec * 0.62
	local connSig = if RunService:IsClient() then RunService.RenderStepped else RunService.Heartbeat
	local conn: RBXScriptConnection
	conn = connSig:Connect(function(dt: number)
		if not cardGroup.Parent or not parent.Parent then
			conn:Disconnect()
			return
		end
		elapsed += dt
		local alpha = clamp01(elapsed / lifeSec)
		local moveAlpha = VFXToolkit.SmootherStep(alpha)
		local curScale = startScale + (endScale - startScale) * moveAlpha
		local curOffset = travelOffset * moveAlpha
		local spinRot = if spinRadPerSec ~= 0
			then (if crossPlanes then CFrame.Angles(0, spinRadPerSec * elapsed, 0) else CFrame.Angles(0, 0, spinRadPerSec * elapsed))
			else CFrame.identity
		local baseCF = CFrame.new(cf.Position + curOffset) * cf.Rotation * spinRot
		local fadeAlpha = VFXToolkit.SubProgress(elapsed, fadeStart, lifeSec)

		for _, entry in ipairs(cards) do
			if entry.Part.Parent then
				entry.Part.Size = Vector3.new(
					sizeX * entry.WidthScale * curScale,
					sizeY * entry.WidthScale * curScale,
					entry.Part.Size.Z
				)
				entry.Part.CFrame = baseCF * entry.RotOffset
				local tVal = entry.BaseTrans + (1 - entry.BaseTrans) * fadeAlpha
				entry.FrontImg.ImageTransparency = tVal
				entry.BackImg.ImageTransparency = tVal
			end
		end

		if elapsed >= lifeSec then
			conn:Disconnect()
		end
	end)

	Debris:AddItem(cardGroup, lifeSec + 0.06)
	return cardGroup
end

function VFXToolkit.EmitSpriteBurst(
	parent: Instance,
	pos: Vector3,
	textureId: string,
	count: number,
	config: {
		Name: string?,
		Color: Color3 | ColorSequence?,
		Size: NumberSequence?,
		Speed: NumberRange?,
		Lifetime: NumberRange?,
		SpreadAngle: Vector2?,
		LightEmission: number?,
		Brightness: number?,
		Drag: number?,
		Acceleration: Vector3?,
		Orientation: Enum.ParticleOrientation?,
		RotSpeed: NumberRange?,
		Rotation: NumberRange?,
		ZOffset: number?,
		Squash: NumberSequence?,
		Transparency: NumberSequence?,
		EmitDelay: number?,
		AnchorCFrame: CFrame?,
		EmissionDirection: Enum.NormalId?,
	}
): (Part, ParticleEmitter)
	local anchor = VFXToolkit.MakeSafePart(
		parent,
		config.Name or "SpriteBurstAnchor",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		config.AnchorCFrame or CFrame.new(pos),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	local resolvedEmission = math.min(config.LightEmission or 0.50, MAX_LIGHT_EMISSION)
	local em = Instance.new("ParticleEmitter")
	em.Texture = textureId
	em.Enabled = false
	em.LightEmission = resolvedEmission
	em.Brightness = config.Brightness or (if resolvedEmission >= 0.40 then 3.2 else 1.25)
	em.LightInfluence = 0
	if config.EmissionDirection then
		em.EmissionDirection = config.EmissionDirection
	end
	if typeof(config.Color) == "Color3" then
		em.Color = ColorSequence.new(config.Color :: Color3)
	elseif config.Color then
		em.Color = config.Color :: ColorSequence
	else
		em.Color = ColorSequence.new(Color3.new(1, 1, 1))
	end
	em.Size = config.Size or NumberSequence.new(1.5, 0)
	em.Speed = config.Speed or NumberRange.new(10, 22)
	em.Lifetime = config.Lifetime or NumberRange.new(0.28, 0.50)
	em.SpreadAngle = config.SpreadAngle or Vector2.new(180, 180)
	em.Drag = config.Drag or 4
	em.Acceleration = config.Acceleration or Vector3.zero
	em.Orientation = config.Orientation or Enum.ParticleOrientation.FacingCamera
	em.RotSpeed = config.RotSpeed or NumberRange.new(-120, 120)
	em.Rotation = config.Rotation or NumberRange.new(0, 360)
	em.ZOffset = config.ZOffset or 0.5
	em.Squash = config.Squash or NumberSequence.new(0)
	em.Transparency = config.Transparency or NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(0.55, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.Parent = anchor

	local emitCount = math.max(1, math.floor(count))
	local delaySec = config.EmitDelay or 0
	if delaySec > 0 then
		task.delay(delaySec, function()
			if em.Parent then
				em:Emit(emitCount)
			end
		end)
	else
		em:Emit(emitCount)
	end

	Debris:AddItem(anchor, em.Lifetime.Max + delaySec + 0.15)
	return anchor, em
end

function VFXToolkit.SpawnLightningArcs(
	parent: Instance,
	startPos: Vector3,
	endPos: Vector3,
	options: {
		ArcCount: number?,
		Color: Color3?,
		CoreColor: Color3?,
		Width: number?,
		Jitter: number?,
		LifeSec: number?,
		Segments: number?,
		IsBlackCore: boolean?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local totalVec = endPos - startPos
	if totalVec.Magnitude < 0.08 then
		return
	end
	local arcCount = opts.ArcCount or 2
	local color = opts.Color or Color3.fromRGB(56, 189, 248)
	local coreColor = opts.CoreColor or color:Lerp(Color3.new(1, 1, 1), 0.45)
	local width = opts.Width or 0.95
	local jitter = opts.Jitter or 1.4
	local lifeSec = opts.LifeSec or 0.16
	local segs = opts.Segments or 10
	local isBlack = opts.IsBlackCore == true

	for i = 1, arcCount do
		local anchor = VFXToolkit.MakeSafePart(
			parent,
			"LightningArc_" .. tostring(i),
			Enum.PartType.Ball,
			Vector3.new(0.15, 0.15, 0.15),
			CFrame.new(startPos),
			color,
			Enum.Material.SmoothPlastic,
			1
		)
		local offA = if i == 1
			then Vector3.zero
			else Vector3.new((math.random() - 0.5) * jitter * 0.5, (math.random() - 0.5) * jitter * 0.5, (math.random() - 0.5) * jitter * 0.5)
		local offB = if i == 1
			then Vector3.zero
			else Vector3.new((math.random() - 0.5) * jitter * 0.8, (math.random() - 0.5) * jitter * 0.8, (math.random() - 0.5) * jitter * 0.8)

		local a0 = Instance.new("Attachment")
		a0.WorldPosition = startPos + offA
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.WorldPosition = endPos + offB
		a1.Parent = anchor

		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Texture = if isBlack then VFXAssets.Textures.Beam_BlackLightningCore else VFXAssets.Textures.Beam_LightningJagged
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.Segments = math.max(8, segs)
		beam.FaceCamera = true
		beam.CurveSize0 = (math.random() * 2 - 1) * jitter
		beam.CurveSize1 = (math.random() * 2 - 1) * jitter
		beam.LightEmission = if isBlack then 0 else math.min(0.82, MAX_LIGHT_EMISSION)
		beam.Brightness = if isBlack then 1 else DEFAULT_ENERGY_BRIGHTNESS + 0.5
		beam.LightInfluence = 0
		beam.Width0 = width
		beam.Width1 = width * 0.72
		beam.Color = ColorSequence.new(coreColor, color)
		beam.Transparency = NumberSequence.new(0.06)
		beam.Parent = anchor

		local nv = Instance.new("NumberValue")
		nv.Value = 0.06
		nv.Parent = anchor
		nv:GetPropertyChangedSignal("Value"):Connect(function()
			if beam.Parent then
				beam.Transparency = NumberSequence.new(nv.Value)
			end
		end)
		TweenService:Create(nv, TweenInfo.new(lifeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Value = 1,
		}):Play()
		Debris:AddItem(anchor, lifeSec + 0.05)
	end
end

function VFXToolkit.SpawnSlashWave3D(
	parent: Instance,
	originPos: Vector3,
	dir: Vector3,
	options: {
		WideWave: boolean?,
		Color: Color3?,
		RimColor: Color3?,
		Width: number?,
		Range: number?,
		RollDeg: number?,
		TravelSec: number?,
		TextureId: string?,
		WithSpaceTear: boolean?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local cleanDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	local color = opts.Color or Color3.fromRGB(220, 38, 38)
	local rimColor = opts.RimColor or color:Lerp(Color3.new(1, 1, 1), 0.45)
	local width = opts.Width or 9.0
	local range = opts.Range or 24.0
	local travelSec = math.max(opts.TravelSec or 0.42, 0.45)
	local rollRad = math.rad(opts.RollDeg or 0)

	local folder = Instance.new("Folder")
	folder.Name = "SlashWave3D"
	folder.Parent = parent

	local baseCF = CFrame.lookAt(originPos, originPos + cleanDir) * CFrame.Angles(0, 0, rollRad)
	local targetCF = baseCF * CFrame.new(0, 0, -range)
	local slashTex = opts.TextureId or VFXAssets.Textures.Ptc_CrescentSlash2D

	-- Razor-thin translucent ForceField crescent rim (no chunky Neon slab!)
	local outerMesh = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_SlashCrescent",
		Vector3.new(width, math.max(0.10, width * 0.02), width * 0.58),
		baseCF,
		color,
		Enum.Material.ForceField,
		0.42
	)

	-- Soft highlight rim (FillTransparency >= 0.86)
	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = color
	hl.FillTransparency = 0.90
	hl.OutlineColor = rimColor
	hl.OutlineTransparency = 0.20
	hl.Parent = outerMesh

	-- Two crisp self-lit 3D Sakuga slash texture cards lying flat along the slash plane
	local cardCF = baseCF * CFrame.Angles(math.rad(-90), 0, 0)
	VFXToolkit.SpawnSakugaCard3D(folder, cardCF, slashTex, width, width * 0.62, {
		Name = "SlashCardOuter",
		Color = color,
		DeepRimColor = rimColor,
		Brightness = 3.8,
		StartScale = 1.0,
		EndScale = 1.38,
		TravelOffset = cleanDir * range,
		LifeSec = travelSec,
		StartTransparency = 0.04,
	})
	VFXToolkit.SpawnSakugaCard3D(
		folder,
		(baseCF * CFrame.new(0, 0.05, -0.18)) * CFrame.Angles(math.rad(-90), 0, 0),
		VFXAssets.Textures.Ptc_CrescentSlash2D,
		width * 0.90,
		width * 0.52,
		{
			Name = "SlashCardCore",
			Color = rimColor,
			Brightness = 3.8,
			StartScale = 1.0,
			EndScale = 1.32,
			TravelOffset = cleanDir * range,
			LifeSec = travelSec * 0.92,
			StartTransparency = 0.10,
		}
	)

	-- Scrolling slash ribbon Beam trailing cleanly behind the razor crest
	local aL = Instance.new("Attachment")
	aL.Position = Vector3.new(-width * 0.48, 0, 0.25)
	aL.Parent = outerMesh
	local aR = Instance.new("Attachment")
	aR.Position = Vector3.new(width * 0.48, 0, 0.25)
	aR.Parent = outerMesh
	local ribbon = Instance.new("Beam")
	ribbon.Attachment0 = aL
	ribbon.Attachment1 = aR
	ribbon.Texture = opts.TextureId or VFXAssets.Textures.Beam_SlashRibbon
	ribbon.TextureMode = Enum.TextureMode.Stretch
	ribbon.LightEmission = math.min(0.80, MAX_LIGHT_EMISSION)
	ribbon.Brightness = 3.8
	ribbon.LightInfluence = 0
	ribbon.Width0 = width * 0.34
	ribbon.Width1 = width * 0.34
	ribbon.Color = ColorSequence.new(rimColor, color)
	ribbon.Transparency = NumberSequence.new(0.14)
	ribbon.Parent = outerMesh

	makeSafeLight(outerMesh, color, 16, 1.35)

	TweenService:Create(outerMesh, TweenInfo.new(travelSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = targetCF,
		Size = Vector3.new(width * 1.38, math.max(0.08, width * 0.016), width * 0.72),
		Transparency = 1,
	}):Play()
	TweenService:Create(hl, TweenInfo.new(travelSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		OutlineTransparency = 1,
	}):Play()

	VFXToolkit.EmitSpriteBurst(folder, originPos + cleanDir * 2.5, VFXAssets.Textures.Ptc_CrescentSlash2D, 6, {
		Color = ColorSequence.new(rimColor, color),
		Size = NumberSequence.new(width * 0.35, width * 0.55),
		Speed = NumberRange.new(range * 0.55, range * 0.95),
		Lifetime = NumberRange.new(0.20, 0.34),
		SpreadAngle = Vector2.new(25, 25),
		LightEmission = 0.78,
		Brightness = 3.6,
	})
	VFXToolkit.EmitSpriteBurst(folder, originPos + cleanDir * 1.5, VFXAssets.Textures.Ptc_SparkStreak, 6, {
		Color = ColorSequence.new(rimColor, color),
		Size = NumberSequence.new(width * 0.14, 0),
		Speed = NumberRange.new(range * 0.75, range * 1.25),
		Lifetime = NumberRange.new(0.16, 0.28),
		SpreadAngle = Vector2.new(22, 22),
		LightEmission = 0.80,
		Brightness = 3.8,
	})

	if opts.WithSpaceTear then
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_SpaceTear",
			Vector3.new(width * 0.85, 0.45, width * 0.25),
			baseCF * CFrame.new(0, 0, -range * 0.45),
			color,
			Enum.Material.Neon,
			0.35,
			travelSec * 1.1,
			{
				Size = Vector3.new(width * 1.25, 0.15, width * 0.12),
				Transparency = 1,
			}
		)
	end

	Debris:AddItem(folder, travelSec + 0.40)
end

local function spawnParabolicRockArc(
	parent: Instance,
	groundPos: Vector3,
	angle: number,
	dist: number,
	rockSize: Vector3,
	rockColor: Color3?
)
	if not parent.Parent then
		return
	end
	local gravity = 52
	local vy = 16 + math.random() * 14
	local minRestY = groundPos.Y + rockSize.Y * 0.35
	local startY = minRestY + 0.25
	-- Analytic flight time until y(t) returns to minRestY
	local totalT = (vy + math.sqrt(vy * vy + 2 * gravity * (startY - minRestY))) / gravity
	local horizSpeed = math.max(2, dist) / math.max(0.25, totalT)
	local dirX = math.cos(angle)
	local dirZ = math.sin(angle)
	local startX = groundPos.X + dirX * 1.15
	local startZ = groundPos.Z + dirZ * 1.15

	local baseRot = CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3)
	local spinRate = Vector3.new(
		(math.random() - 0.5) * 14,
		(math.random() - 0.5) * 14,
		(math.random() - 0.5) * 14
	)

	local rock = VFXToolkit.SpawnVFXMesh(
		parent,
		"Mesh_DebrisRock",
		rockSize,
		CFrame.new(startX, startY, startZ) * baseRot,
		rockColor or Color3.fromRGB(78, 72, 68),
		Enum.Material.Slate,
		0.05
	)

	local elapsed = 0
	local landed = false
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if not rock.Parent or not parent.Parent then
			conn:Disconnect()
			return
		end
		elapsed += dt
		local t = math.min(elapsed, totalT)
		local y = startY + vy * t - 0.5 * gravity * t * t
		local clampedY = math.max(minRestY, y)
		local x = startX + dirX * horizSpeed * t
		local z = startZ + dirZ * horizSpeed * t
		local spinCF = CFrame.Angles(spinRate.X * t, spinRate.Y * t, spinRate.Z * t)
		rock.CFrame = CFrame.new(x, clampedY, z) * baseRot * spinCF

		if elapsed >= totalT and not landed then
			landed = true
			conn:Disconnect()
			task.delay(0.22, function()
				if rock.Parent then
					TweenService:Create(rock, TweenInfo.new(0.40, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end)
		end
	end)
	Debris:AddItem(rock, totalT + 0.72)
end

function VFXToolkit.SpawnSakugaHitFlash(parent: Instance, pos: Vector3, color: Color3?, scale: number?)
	if not parent.Parent then
		return
	end
	local s = math.max(0.4, scale or 1.0)
	local col = color or Color3.fromRGB(165, 243, 252)
	local hot = col:Lerp(Color3.new(1, 1, 1), 0.55)
	local impactFlashTex = VFXAssets.Textures.Ptc_AnimeImpactFlash or VFXAssets.Textures.Ptc_ImpactStarBurst
	local muzzleFlareTex = VFXAssets.Textures.Ptc_MuzzleFlareSpikes or VFXAssets.Textures.Ptc_ImpactStarBurst
	local windRingTex = VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp

	VFXToolkit.EmitSpriteBurst(parent, pos, impactFlashTex, 1, {
		Name = "SakugaHitFlashCore",
		Color = ColorSequence.new(hot, col),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, s * 1.4),
			NumberSequenceKeypoint.new(0.45, s * 4.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(0, 1),
		Lifetime = NumberRange.new(0.14, 0.16),
		SpreadAngle = Vector2.zero,
		LightEmission = 0.78,
		Brightness = 3.8,
		RotSpeed = NumberRange.new(-180, 180),
	})

	VFXToolkit.EmitSpriteBurst(parent, pos, muzzleFlareTex, 2, {
		Name = "SakugaHitFlareSpikes",
		Color = ColorSequence.new(col, hot),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, s * 1.2),
			NumberSequenceKeypoint.new(0.5, s * 3.6),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(2, 6),
		Lifetime = NumberRange.new(0.13, 0.16),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.78,
		Brightness = 3.8,
		RotSpeed = NumberRange.new(-320, 320),
	})

	VFXToolkit.EmitSpriteBurst(parent, pos, windRingTex, 1, {
		Name = "SakugaHitPressureRing",
		Color = ColorSequence.new(hot, col),
		Size = NumberSequence.new(s * 0.9, s * 4.5),
		Speed = NumberRange.new(0, 1),
		Lifetime = NumberRange.new(0.15, 0.17),
		SpreadAngle = Vector2.zero,
		LightEmission = 0.76,
		Brightness = 3.4,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end

function VFXToolkit.SpawnCleanGroundImpact(
	parent: Instance,
	pos: Vector3,
	options: {
		Radius: number?,
		PrimaryColor: Color3?,
		SecondaryColor: Color3?,
		LifeSec: number?,
		RockCount: number?,
		WithCrater: boolean?,
		WithScorch: boolean?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local radius = opts.Radius or 10
	local primary = opts.PrimaryColor or Color3.fromRGB(56, 189, 248)
	local secondary = opts.SecondaryColor or primary:Lerp(Color3.new(1, 1, 1), 0.35)
	local lifeSec = opts.LifeSec or 1.45
	local rockCount = opts.RockCount or 7

	local folder = Instance.new("Folder")
	folder.Name = "CleanGroundImpact"
	folder.Parent = parent

	if opts.WithScorch ~= false then
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundScorchDecal",
			VFXAssets.Textures.Ground_ScorchMark,
			pos + Vector3.new(0, 0.04, 0),
			radius * 1.65,
			Color3.new(1, 1, 1),
			0.08,
			lifeSec + 0.35,
			math.random(0, 360)
		)
	end

	if opts.WithCrater ~= false then
		local crackYaw = math.random(0, 360)
		local fissureTex = VFXAssets.Textures.Ground_EnergyFissureGlow or VFXAssets.Textures.Ground_CraterCrack
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundCraterCrackDecal",
			VFXAssets.Textures.Ground_CraterCrack,
			pos + Vector3.new(0, 0.07, 0),
			radius * 1.95,
			Color3.new(1, 1, 1),
			0.05,
			lifeSec + 0.35,
			crackYaw
		)
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundEnergyFissureGlowDecal",
			fissureTex,
			pos + Vector3.new(0, 0.09, 0),
			radius * 1.95,
			primary,
			0.02,
			lifeSec,
			crackYaw
		)
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundEnergyFissureCoreDecal",
			fissureTex,
			pos + Vector3.new(0, 0.11, 0),
			radius * 1.60,
			secondary,
			0.18,
			lifeSec * 0.85,
			crackYaw
		)
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_CraterBowl",
			Vector3.new(radius * 1.5, radius * 0.22, radius * 1.5),
			CFrame.new(pos + Vector3.new(0, 0.14, 0)),
			Color3.fromRGB(55, 58, 66),
			Enum.Material.Slate,
			0.25,
			lifeSec + 0.2,
			{ Transparency = 1 }
		)
	end

	-- Ground shockwave ring + dust burst
	VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_ShockRing",
		Vector3.new(radius * 0.45, 0.35, radius * 0.45),
		CFrame.new(pos + Vector3.new(0, 0.22, 0)),
		primary,
		Enum.Material.Neon,
		0.14,
		0.42,
		{
			Size = Vector3.new(radius * 2.5, 0.16, radius * 2.5),
			Transparency = 1,
		}
	)

	VFXToolkit.EmitSpriteBurst(folder, pos + Vector3.new(0, 0.5, 0), VFXAssets.Textures.Ptc_ShockRingDust, 8, {
		Color = ColorSequence.new(secondary, Color3.fromRGB(205, 210, 220)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.4),
			NumberSequenceKeypoint.new(0.6, radius * 1.2),
			NumberSequenceKeypoint.new(1, radius * 1.65),
		}),
		Speed = NumberRange.new(6, 18),
		Lifetime = NumberRange.new(0.35, 0.62),
		SpreadAngle = Vector2.new(85, 85),
		LightEmission = 0.35,
	})

	VFXToolkit.EmitSpriteBurst(folder, pos + Vector3.new(0, 0.8, 0), VFXAssets.Textures.Ptc_ImpactStarBurst, 10, {
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.32, 0),
		Speed = NumberRange.new(14, 34),
		Lifetime = NumberRange.new(0.22, 0.42),
		SpreadAngle = Vector2.new(160, 160),
		LightEmission = 0.78,
		Brightness = 3.5,
	})

	-- Tumbling ground debris chunks flying in stepped parabolic gravity arcs
	for i = 1, rockCount do
		local ang = (i / math.max(1, rockCount)) * math.pi * 2 + (math.random() - 0.5) * 0.45
		local dist = radius * (0.45 + math.random() * 0.75)
		local rockSize = Vector3.new(0.75, 1.05, 0.65) * (0.55 + math.random() * 0.75)
		spawnParabolicRockArc(folder, pos, ang, dist, rockSize, Color3.fromRGB(78, 72, 68))
	end

	local lightCarrier = VFXToolkit.MakeSafePart(
		folder,
		"ImpactLightAnchor",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(pos + Vector3.new(0, 1.5, 0)),
		primary,
		Enum.Material.SmoothPlastic,
		1
	)
	local pl = makeSafeLight(lightCarrier, primary, math.clamp(radius * 2.4, 14, 38), 1.45)
	TweenService:Create(pl, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()

	Debris:AddItem(folder, math.max(lifeSec + 0.55, 2.15))
end

function VFXToolkit.SpawnAnimeDetonation(
	parent: Instance,
	groundPos: Vector3,
	options: {
		Radius: number?,
		PrimaryColor: Color3?,
		SecondaryColor: Color3?,
		LifeSec: number?,
		RockCount: number?,
		LightningCount: number?,
		PlumeHeight: number?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local radius = math.max(4, opts.Radius or 12)
	local primary = opts.PrimaryColor or Color3.fromRGB(56, 189, 248)
	local secondary = opts.SecondaryColor or primary:Lerp(Color3.new(1, 1, 1), 0.42)
	local lifeSec = opts.LifeSec or 1.65
	local rockCount = opts.RockCount or 8
	local lightningCount = opts.LightningCount or 6
	local plumeHeight = opts.PlumeHeight or (radius * 1.9)

	local folder = Instance.new("Folder")
	folder.Name = "AnimeDetonation"
	folder.Parent = parent

	-- 1. Dual Sculpted Pressure Domes (Mesh_HalfDome, flush bottom rim on groundPos)
	local innerH0 = radius * 0.22
	local innerH1 = radius * 1.05
	local innerDomeCol = primary:Lerp(secondary, 0.45)
	VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_HalfDome",
		Vector3.new(radius * 0.5, innerH0, radius * 0.5),
		CFrame.new(groundPos + Vector3.new(0, innerH0 * 0.5, 0)),
		innerDomeCol,
		Enum.Material.Neon,
		0.12,
		0.28,
		{
			Size = Vector3.new(radius * 2.3, innerH1, radius * 2.3),
			CFrame = CFrame.new(groundPos + Vector3.new(0, innerH1 * 0.5, 0)),
			Transparency = 1,
		}
	)

	local outerH0 = radius * 0.30
	local outerH1 = radius * 1.45
	local outerDome = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_HalfDome",
		Vector3.new(radius * 0.70, outerH0, radius * 0.70),
		CFrame.new(groundPos + Vector3.new(0, outerH0 * 0.5, 0)),
		primary,
		Enum.Material.ForceField,
		0.14
	)
	applyMeshShellTexture(outerDome, VFXAssets.Textures.FX_MeshEnergyShell)
	local domeHL = Instance.new("Highlight")
	domeHL.DepthMode = Enum.HighlightDepthMode.Occluded
	domeHL.FillColor = primary
	domeHL.FillTransparency = math.max(0.90, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	domeHL.OutlineColor = primary:Lerp(secondary, 0.5)
	domeHL.OutlineTransparency = 0.04
	domeHL.Parent = outerDome
	TweenService:Create(outerDome, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 3.1, outerH1, radius * 3.1),
		CFrame = CFrame.new(groundPos + Vector3.new(0, outerH1 * 0.5, 0)),
		Transparency = 1,
	}):Play()
	TweenService:Create(domeHL, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(outerDome, 0.34)

	-- 2. Rising Plasma-Smoke Plume (spinning Mesh_VortexTornado + dark-contrast base smoke + crown)
	local plumeW0 = radius * 0.65
	local plumeH0 = plumeHeight * 0.32
	local plume = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_VortexTornado",
		Vector3.new(plumeW0, plumeH0, plumeW0),
		CFrame.new(groundPos + Vector3.new(0, plumeH0 * 0.5, 0)),
		primary,
		Enum.Material.ForceField,
		0.16
	)
	applyMeshShellTexture(plume, VFXAssets.Textures.FX_MeshEnergyShell)
	local plumeHL = Instance.new("Highlight")
	plumeHL.DepthMode = Enum.HighlightDepthMode.Occluded
	plumeHL.FillColor = primary
	plumeHL.FillTransparency = math.max(0.90, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	plumeHL.OutlineColor = secondary
	plumeHL.OutlineTransparency = 0.08
	plumeHL.Parent = plume

	local plumeLife = math.min(0.85, lifeSec * 0.65)
	local plumeSpin = 0
	local plumeConn: RBXScriptConnection
	plumeConn = RunService.Heartbeat:Connect(function(dt: number)
		if not plume.Parent or not folder.Parent then
			plumeConn:Disconnect()
			return
		end
		plumeSpin += dt
		local pAlpha = clamp01(plumeSpin / plumeLife)
		local eAlpha = VFXToolkit.SmootherStep(pAlpha)
		local curH = plumeH0 + (plumeHeight - plumeH0) * eAlpha
		local curW = plumeW0 + (radius * 1.15 - plumeW0) * eAlpha
		plume.Size = Vector3.new(curW, curH, curW)
		plume.CFrame = CFrame.new(groundPos + Vector3.new(0, curH * 0.5, 0)) * CFrame.Angles(0, plumeSpin * 8.5, 0)
		plume.Transparency = 0.16 + 0.84 * eAlpha
		plumeHL.OutlineTransparency = 0.08 + 0.92 * eAlpha
		if pAlpha >= 1 then
			plumeConn:Disconnect()
		end
	end)
	Debris:AddItem(plume, plumeLife + 0.08)

	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.25, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 14, {
		Name = "DetonationDarkBaseContrastSmoke",
		Color = ColorSequence.new(Color3.fromRGB(34, 46, 72), Color3.fromRGB(20, 24, 34)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.55),
			NumberSequenceKeypoint.new(0.5, radius * 1.25),
			NumberSequenceKeypoint.new(1, radius * 1.70),
		}),
		Speed = NumberRange.new(10, 24),
		Lifetime = NumberRange.new(0.45, 0.85),
		SpreadAngle = Vector2.new(85, 85),
		LightEmission = 0.05,
		Brightness = 1.0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.65, 0.30),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, plumeHeight * 0.62, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 12, {
		Name = "DetonationPlumeCrown",
		Color = ColorSequence.new(secondary, Color3.fromRGB(145, 160, 185)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.45),
			NumberSequenceKeypoint.new(0.55, radius * 1.15),
			NumberSequenceKeypoint.new(1, radius * 1.45),
		}),
		Speed = NumberRange.new(8, 22),
		Lifetime = NumberRange.new(0.45, 0.85),
		SpreadAngle = Vector2.new(95, 95),
		LightEmission = 0.35,
	})

	-- 3. Triple Ground Shockwave Sweep
	for ringIdx = 1, 2 do
		local delaySec = (ringIdx - 1) * 0.09
		task.delay(delaySec, function()
			if not folder.Parent then
				return
			end
			local col = if ringIdx == 1 then secondary else primary
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(radius * 0.40, 0.28, radius * 0.40),
				CFrame.new(groundPos + Vector3.new(0, 0.08, 0)),
				col,
				Enum.Material.Neon,
				0.10,
				0.42,
				{
					Size = Vector3.new(radius * 2.4, 0.14, radius * 2.4),
					Transparency = 1,
				}
			)
		end)
	end
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, 0.12, 0), VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp, 3, {
		Name = "DetonationWindSweep",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.55, radius * 2.4),
		Speed = NumberRange.new(0, 2),
		Lifetime = NumberRange.new(0.28, 0.40),
		SpreadAngle = Vector2.new(10, 10),
		LightEmission = 0.78,
		Brightness = 3.6,
	})
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, 0.10, 0), VFXAssets.Textures.Ptc_HakiWaveRing, 2, {
		Name = "DetonationHakiSweep",
		Color = ColorSequence.new(primary, secondary),
		Size = NumberSequence.new(radius * 0.65, radius * 2.4),
		Speed = NumberRange.new(0, 1),
		Lifetime = NumberRange.new(0.32, 0.45),
		SpreadAngle = Vector2.new(8, 8),
		LightEmission = 0.76,
		Brightness = 3.4,
	})

	-- 4. Manga Impact Rays + Ground Lightning
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.25, 0), VFXAssets.Textures.Ptc_AnimeImpactFlash or VFXAssets.Textures.Ptc_ImpactStarBurst, 2, {
		Name = "DetonationImpactFlash",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.65, radius * 1.9),
		Speed = NumberRange.new(0, 2),
		Lifetime = NumberRange.new(0.18, 0.26),
		SpreadAngle = Vector2.zero,
		LightEmission = 0.78,
		Brightness = 4.0,
	})
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.28, 0), VFXAssets.Textures.Ptc_SpeedLines, 6, {
		Name = "DetonationSpeedRays",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.45, radius * 1.25),
		Speed = NumberRange.new(12, 28),
		Lifetime = NumberRange.new(0.20, 0.34),
		SpreadAngle = Vector2.new(140, 140),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 0.78,
		Brightness = 3.6,
	})
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.25, 0), VFXAssets.Textures.Ptc_SparkStreak, 14, {
		Name = "DetonationSparkRays",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.26, 0),
		Speed = NumberRange.new(26, 56),
		Lifetime = NumberRange.new(0.22, 0.42),
		SpreadAngle = Vector2.new(150, 150),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 0.78,
		Brightness = 3.8,
	})
	for boltIdx = 1, lightningCount do
		local ang = ((boltIdx - 1) / math.max(1, lightningCount)) * math.pi * 2 + (math.random() - 0.5) * 0.4
		local boltDist = radius * (0.9 + math.random() * 0.55)
		local bStart = groundPos + Vector3.new(math.cos(ang) * 1.2, 0.35, math.sin(ang) * 1.2)
		local bEnd = groundPos + Vector3.new(math.cos(ang) * boltDist, 0.25 + math.random() * 1.2, math.sin(ang) * boltDist)
		VFXToolkit.SpawnLightningArcs(folder, bStart, bEnd, {
			ArcCount = 1,
			Color = primary,
			CoreColor = secondary,
			Width = math.clamp(radius * 0.12, 0.55, 1.4),
			Jitter = radius * 0.16,
			LifeSec = 0.26,
			Segments = 8,
		})
	end

	-- 5. Deep Glowing Crater & Parabolic Boulders
	VFXToolkit.SpawnCleanGroundImpact(folder, groundPos, {
		Radius = radius,
		PrimaryColor = primary,
		SecondaryColor = secondary,
		LifeSec = lifeSec,
		RockCount = rockCount,
		WithCrater = true,
		WithScorch = true,
	})

	Debris:AddItem(folder, math.max(lifeSec + 0.65, 2.35))
end

function VFXToolkit.SpawnEnergyBeam3Layer(
	parent: Instance,
	muzzlePos: Vector3,
	endPos: Vector3,
	options: {
		CoreRadius: number?,
		JacketRadius: number?,
		CoreColor: Color3?,
		JacketColor: Color3?,
		FlowTexture: string?,
		SpiralTexture: string?,
		LightRange: number?,
		LightBrightness: number?,
		RingInterval: number?,
		ResolveFloorY: ((Vector3) -> number)?,
		HelixColor: Color3?,
		LightningColor: Color3?,
		WithGroundTrench: boolean?,
		WithImpactGrind: boolean?,
	}?
): EnergyBeamHandle
	local opts = options or {}
	local coreR = opts.CoreRadius or 1.45
	local jacketR = opts.JacketRadius or 2.55
	local coreColor = opts.CoreColor or Color3.fromRGB(150, 245, 255)
	local jacketColor = opts.JacketColor or Color3.fromRGB(0, 145, 255)
	local h, s, v = jacketColor:ToHSV()
	local deepRimColor = Color3.fromHSV(h, math.min(1, s * 1.15 + 0.12), math.clamp(v * 0.48, 0.18, 0.58))
	local helixColor = opts.HelixColor or coreColor
	local lightningColor = opts.LightningColor or jacketColor:Lerp(Color3.new(1, 1, 1), 0.35)
	local defaultCanonFlow = VFXAssets.Textures.Beam_KameCorePlasma or VFXAssets.Textures.Beam_EnergyFlow
	local explicitFlow = opts.FlowTexture
	local useDualCanonLayer = (explicitFlow == nil) or (explicitFlow == VFXAssets.Textures.Beam_EnergyFlow)
	local spiralTex = opts.SpiralTexture or VFXAssets.Textures.Beam_EnergySpiral
	local galaxyTex = VFXAssets.Textures.Beam_GalaxyStream or spiralTex
	local ringInterval = opts.RingInterval or 0.11
	local floorResolver = opts.ResolveFloorY
	local withGroundTrench = opts.WithGroundTrench ~= false
	local withImpactGrind = opts.WithImpactGrind ~= false

	local beamFolder = Instance.new("Folder")
	beamFolder.Name = "EnergyBeam6Layer"
	beamFolder.Parent = parent

	local function computeBeamFrame(mPos: Vector3, ePos: Vector3)
		local aim = ePos - mPos
		local totalLen = math.clamp(aim.Magnitude, 4, 120)
		local dir = if aim.Magnitude > 0.05 then aim.Unit else Vector3.new(0, 0, -1)
		local sEnd = mPos + dir * totalLen
		local tStart = mPos + dir * 0.50
		local cOffset = math.min(totalLen * 0.45, jacketR * 1.15 + 1.0)
		local cStart = mPos + dir * cOffset
		local cLen = math.max(1.5, (sEnd - cStart).Magnitude)
		local look = CFrame.lookAt(mPos, sEnd)
		return totalLen, dir, sEnd, tStart, cStart, cLen, look
	end

	local _, initDir, initEnd, initThroat, initCylStart, initCylLen, initLook = computeBeamFrame(muzzlePos, endPos)
	local cylMid = (initCylStart + initEnd) * 0.5
	local initCylCF = CFrame.lookAt(cylMid, initEnd)

	-- Tapered Palm-to-Beam Funnel (NO body-swallowing BeamMuzzleOrb!)
	local palmCoreDia = math.min(1.4, coreR * 0.95)
	local palmCore = VFXToolkit.MakeSafePart(
		beamFolder,
		"PalmSparkCore",
		Enum.PartType.Ball,
		Vector3.new(palmCoreDia, palmCoreDia, palmCoreDia),
		CFrame.new(initThroat),
		coreColor,
		Enum.Material.Neon,
		0.25
	)

	local flareEmitter = Instance.new("ParticleEmitter")
	flareEmitter.Name = "PalmMuzzleFlare"
	flareEmitter.Texture = VFXAssets.Textures.Ptc_MuzzleFlareSpikes or VFXAssets.Textures.Ptc_ImpactStarBurst
	flareEmitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, coreColor),
		ColorSequenceKeypoint.new(0.45, jacketColor),
		ColorSequenceKeypoint.new(1, deepRimColor),
	})
	flareEmitter.LightEmission = math.min(0.80, MAX_LIGHT_EMISSION)
	flareEmitter.Brightness = 3.8
	flareEmitter.LightInfluence = 0
	flareEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, math.max(1.6, coreR * 2.2)),
		NumberSequenceKeypoint.new(0.55, math.max(1.1, coreR * 1.4)),
		NumberSequenceKeypoint.new(1, 0),
	})
	flareEmitter.Speed = NumberRange.new(6, 16)
	flareEmitter.Lifetime = NumberRange.new(0.14, 0.24)
	flareEmitter.SpreadAngle = Vector2.new(25, 25)
	flareEmitter.RotSpeed = NumberRange.new(-360, 360)
	flareEmitter.Rotation = NumberRange.new(0, 360)
	flareEmitter.EmissionDirection = Enum.NormalId.Front
	flareEmitter.Rate = 24
	flareEmitter.Parent = palmCore
	flareEmitter:Emit(8)

	local throatMid = (initThroat + initCylStart) * 0.5
	local throatLen = math.max(0.8, (initCylStart - initThroat).Magnitude)
	local throatCone = VFXToolkit.SpawnVFXMesh(
		beamFolder,
		"Mesh_WindCone",
		Vector3.new(jacketR * 2.05, jacketR * 2.05, throatLen),
		CFrame.lookAt(throatMid, throatMid - initDir),
		jacketColor,
		Enum.Material.ForceField,
		0.14
	)
	local throatHL = Instance.new("Highlight")
	throatHL.DepthMode = Enum.HighlightDepthMode.Occluded
	throatHL.FillColor = jacketColor
	throatHL.FillTransparency = math.max(0.90, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	throatHL.OutlineColor = deepRimColor:Lerp(jacketColor, 0.5)
	throatHL.OutlineTransparency = 0.06
	throatHL.Parent = throatCone

	local recoilPos = muzzlePos + initDir * 0.90
	local recoilCone = VFXToolkit.SpawnVFXMesh(
		beamFolder,
		"Mesh_WindCone",
		Vector3.new(jacketR * 2.15, jacketR * 2.15, jacketR * 1.75),
		CFrame.lookAt(recoilPos, recoilPos + initDir),
		jacketColor,
		Enum.Material.ForceField,
		0.22
	)
	local shellTex = VFXAssets.Textures.FX_MeshEnergyShell
	applyMeshShellTexture(throatCone, shellTex)
	applyMeshShellTexture(recoilCone, shellTex)

	-- Layer 1: Slim Inner Hot Core (starts at cylinderStart -> safeEnd, NOT at muzzlePos)
	local slimCoreDia = coreR * 1.15
	local innerTube = VFXToolkit.SpawnVFXMesh(
		beamFolder,
		"Mesh_EnergyTube",
		Vector3.new(slimCoreDia, slimCoreDia, initCylLen),
		initCylCF,
		coreColor,
		Enum.Material.Neon,
		0.16
	)

	-- Layer 3: Translucent Sculpted Outer Sheath (ForceField Transparency 0.12 -> vivid Fresnel energy rim + FX_MeshEnergyShell)
	local outerTube = VFXToolkit.SpawnVFXMesh(
		beamFolder,
		"Mesh_EnergyTube",
		Vector3.new(jacketR * 2.0, jacketR * 2.0, initCylLen),
		initCylCF,
		jacketColor,
		Enum.Material.ForceField,
		0.12
	)
	applyMeshShellTexture(outerTube, shellTex)
	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = jacketColor
	hl.FillTransparency = math.max(0.92, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	hl.OutlineColor = deepRimColor:Lerp(jacketColor, 0.5)
	hl.OutlineTransparency = 0.04
	hl.Parent = outerTube

	-- Layer 2: 4-Plane High-Speed Scrolling Plasma Stream (0, 45, 90, 135 deg) from throatStart -> safeEnd
	local anchorStart = VFXToolkit.MakeSafePart(
		beamFolder,
		"BeamStreamStart",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.lookAt(initThroat, initEnd),
		jacketColor,
		Enum.Material.SmoothPlastic,
		1
	)
	local anchorEnd = VFXToolkit.MakeSafePart(
		beamFolder,
		"BeamStreamEnd",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.lookAt(initEnd, initEnd + initDir),
		jacketColor,
		Enum.Material.SmoothPlastic,
		1
	)

	local streamTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(0.85, 0.0),
		NumberSequenceKeypoint.new(1, 0.22),
	})
	local streamColorSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, coreColor),
		ColorSequenceKeypoint.new(0.35, jacketColor),
		ColorSequenceKeypoint.new(1, deepRimColor),
	})
	local flowBeams: { Beam } = {}
	for planeIdx, deg in ipairs({ 0, 45, 90, 135 }) do
		local rotCF = CFrame.Angles(0, 0, math.rad(deg))
		local a0 = Instance.new("Attachment")
		a0.CFrame = rotCF
		a0.Parent = anchorStart
		local a1 = Instance.new("Attachment")
		a1.CFrame = rotCF
		a1.Parent = anchorEnd

		local planeTex = if useDualCanonLayer
			then (if (planeIdx % 2 == 1) then defaultCanonFlow else VFXAssets.Textures.Beam_EnergyFlow)
			else (explicitFlow or defaultCanonFlow)

		local b = Instance.new("Beam")
		b.Name = "PlasmaStreamPlane_" .. tostring(planeIdx)
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Texture = planeTex
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = 10
		b.TextureSpeed = 6.8
		b.Width0 = coreR * 1.25
		b.Width1 = jacketR * 2.35
		b.Segments = 10
		b.Brightness = 3.8
		b.LightEmission = math.min(0.78, MAX_LIGHT_EMISSION)
		b.LightInfluence = 0
		b.Color = streamColorSeq
		b.Transparency = streamTrans
		b.Parent = anchorStart
		table.insert(flowBeams, b)
	end

	-- Layer 4: True 3D External Double-Helix Coils (Helix 1 bright electric + Helix 2 deep saturated contrast)
	local helixHolder = VFXToolkit.MakeSafePart(
		beamFolder,
		"HelixWorldHolder",
		Enum.PartType.Block,
		Vector3.new(0.1, 0.1, 0.1),
		CFrame.identity,
		helixColor,
		Enum.Material.SmoothPlastic,
		1
	)
	local HELIX_NODES = 8
	local helixRadius = jacketR * 1.48
	local helixChains: { { Nodes: { Attachment }, Beams: { Beam } } } = {}
	for hIdx = 1, 2 do
		local phase = (hIdx - 1) * math.pi
		local nodes: { Attachment } = {}
		local hBeams: { Beam } = {}
		for nIdx = 1, HELIX_NODES do
			local frac = (nIdx - 1) / (HELIX_NODES - 1)
			local ang = nIdx * 1.15 + phase
			local baseP = initCylStart:Lerp(initEnd, frac)
			local offset = (initLook.RightVector * math.cos(ang) + initLook.UpVector * math.sin(ang)) * helixRadius
			local att = Instance.new("Attachment")
			att.Name = string.format("Helix%d_Node%d", hIdx, nIdx)
			att.WorldPosition = baseP + offset
			att.Parent = helixHolder
			table.insert(nodes, att)
		end
		local isBrightHelix = (hIdx == 1)
		local helixWidth = jacketR * (if isBrightHelix then 0.62 else 0.58)
		local helixColSeq = if isBrightHelix
			then ColorSequence.new(helixColor, jacketColor)
			else ColorSequence.new(jacketColor, deepRimColor)
		for segIdx = 1, HELIX_NODES - 1 do
			local hb = Instance.new("Beam")
			hb.Name = string.format("Helix%d_Seg%d", hIdx, segIdx)
			hb.Attachment0 = nodes[segIdx]
			hb.Attachment1 = nodes[segIdx + 1]
			hb.Texture = if isBrightHelix then spiralTex else galaxyTex
			hb.TextureMode = Enum.TextureMode.Wrap
			hb.TextureLength = 6
			hb.TextureSpeed = 6.2
			hb.Width0 = helixWidth
			hb.Width1 = helixWidth
			hb.FaceCamera = true
			hb.Segments = 3
			hb.Brightness = if isBrightHelix then 3.8 else 2.6
			hb.LightEmission = if isBrightHelix then math.min(0.80, MAX_LIGHT_EMISSION) else 0.28
			hb.LightInfluence = 0
			hb.Color = helixColSeq
			hb.Transparency = NumberSequence.new(0.04)
			hb.Parent = helixHolder
			table.insert(hBeams, hb)
		end
		table.insert(helixChains, { Nodes = nodes, Beams = hBeams })
	end

	-- Layer 5: 3 Live 3D Jagged Beam Lightning Chains (5 segments / 6 nodes each)
	local LIGHTNING_NODES = 6
	local lightningChains: { { Nodes: { Attachment }, Beams: { Beam } } } = {}
	local function updateLightningChains(cStart: Vector3, sEnd: Vector3, rVec: Vector3, uVec: Vector3)
		for cIdx, chain in ipairs(lightningChains) do
			local basePhase = cIdx * 2.1 + math.random() * 1.8
			for nIdx = 1, LIGHTNING_NODES do
				local frac = (nIdx - 1) / (LIGHTNING_NODES - 1)
				local p = cStart:Lerp(sEnd, frac)
				local radScale = if nIdx == 1 or nIdx == LIGHTNING_NODES
					then jacketR * 1.15
					else jacketR * (1.25 + math.random() * 0.60)
				local a = basePhase + frac * 6.5 + (math.random() - 0.5) * 1.6
				chain.Nodes[nIdx].WorldPosition = p + (rVec * math.cos(a) + uVec * math.sin(a)) * radScale
			end
		end
	end
	for cIdx = 1, 3 do
		local nodes: { Attachment } = {}
		local lBeams: { Beam } = {}
		for nIdx = 1, LIGHTNING_NODES do
			local att = Instance.new("Attachment")
			att.Name = string.format("Bolt%d_Node%d", cIdx, nIdx)
			att.Parent = helixHolder
			table.insert(nodes, att)
		end
		for segIdx = 1, LIGHTNING_NODES - 1 do
			local lb = Instance.new("Beam")
			lb.Name = string.format("Bolt%d_Seg%d", cIdx, segIdx)
			lb.Attachment0 = nodes[segIdx]
			lb.Attachment1 = nodes[segIdx + 1]
			lb.Texture = VFXAssets.Textures.Beam_LightningJagged
			lb.TextureMode = Enum.TextureMode.Stretch
			lb.TextureLength = 1
			lb.Width0 = math.max(0.50, jacketR * 0.34)
			lb.Width1 = math.max(0.30, jacketR * 0.18)
			lb.FaceCamera = true
			lb.Segments = 4
			lb.Brightness = 4.0
			lb.LightEmission = math.min(0.82, MAX_LIGHT_EMISSION)
			lb.LightInfluence = 0
			lb.Color = ColorSequence.new(coreColor, lightningColor)
			lb.Transparency = NumberSequence.new(0.05)
			lb.Parent = helixHolder
			table.insert(lBeams, lb)
		end
		table.insert(lightningChains, { Nodes = nodes, Beams = lBeams })
	end
	updateLightningChains(initCylStart, initEnd, initLook.RightVector, initLook.UpVector)

	-- Layer 6: Impact Grind Zone at safeEnd
	local grindAnchor: Part? = nil
	local grindCone: BasePart? = nil
	local grindEmitters: { ParticleEmitter } = {}
	if withImpactGrind then
		local gAnchor = VFXToolkit.MakeSafePart(
			beamFolder,
			"ImpactGrindAnchor",
			Enum.PartType.Ball,
			Vector3.new(0.25, 0.25, 0.25),
			CFrame.lookAt(initEnd, initEnd - initDir),
			jacketColor,
			Enum.Material.SmoothPlastic,
			1
		)
		grindAnchor = gAnchor

		local gConePos = initEnd - initDir * (jacketR * 0.55)
		grindCone = VFXToolkit.SpawnVFXMesh(
			beamFolder,
			"Mesh_WindCone",
			Vector3.new(jacketR * 2.7, jacketR * 2.7, jacketR * 2.1),
			CFrame.lookAt(gConePos, gConePos - initDir),
			jacketColor,
			Enum.Material.ForceField,
			0.16
		)
		if grindCone then
			applyMeshShellTexture(grindCone, shellTex)
		end

		local sparkEm = Instance.new("ParticleEmitter")
		sparkEm.Name = "GrindSparkSpray"
		sparkEm.Texture = VFXAssets.Textures.Ptc_SparkStreak
		sparkEm.Color = ColorSequence.new(coreColor, jacketColor)
		sparkEm.LightEmission = math.min(0.78, MAX_LIGHT_EMISSION)
		sparkEm.Brightness = 3.8
		sparkEm.LightInfluence = 0
		sparkEm.Size = NumberSequence.new(jacketR * 0.45, 0)
		sparkEm.Speed = NumberRange.new(28, 56)
		sparkEm.Lifetime = NumberRange.new(0.18, 0.34)
		sparkEm.SpreadAngle = Vector2.new(85, 85)
		sparkEm.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparkEm.EmissionDirection = Enum.NormalId.Front
		sparkEm.Rate = 32
		sparkEm.Parent = gAnchor
		sparkEm:Emit(10)
		table.insert(grindEmitters, sparkEm)

		local smokeEm = Instance.new("ParticleEmitter")
		smokeEm.Name = "GrindSmokePlume"
		smokeEm.Texture = VFXAssets.Textures.Ptc_AnimeSmokeCloud
		smokeEm.Color = ColorSequence.new(deepRimColor:Lerp(Color3.fromRGB(60, 72, 95), 0.5), Color3.fromRGB(28, 32, 44))
		smokeEm.LightEmission = 0.08
		smokeEm.Brightness = 1.15
		smokeEm.LightInfluence = 0
		smokeEm.Size = NumberSequence.new(jacketR * 0.9, jacketR * 2.4)
		smokeEm.Speed = NumberRange.new(10, 22)
		smokeEm.Lifetime = NumberRange.new(0.32, 0.58)
		smokeEm.SpreadAngle = Vector2.new(95, 95)
		smokeEm.EmissionDirection = Enum.NormalId.Front
		smokeEm.Rate = 18
		smokeEm.Parent = gAnchor
		smokeEm:Emit(6)
		table.insert(grindEmitters, smokeEm)

		local flashEm = Instance.new("ParticleEmitter")
		flashEm.Name = "GrindImpactFlash"
		flashEm.Texture = VFXAssets.Textures.Ptc_ImpactStarBurst
		flashEm.Color = ColorSequence.new(coreColor, jacketColor)
		flashEm.LightEmission = math.min(0.78, MAX_LIGHT_EMISSION)
		flashEm.Brightness = 3.8
		flashEm.LightInfluence = 0
		flashEm.Size = NumberSequence.new(jacketR * 1.4, 0)
		flashEm.Speed = NumberRange.new(4, 14)
		flashEm.Lifetime = NumberRange.new(0.14, 0.24)
		flashEm.SpreadAngle = Vector2.new(180, 180)
		flashEm.Rate = 14
		flashEm.Parent = gAnchor
		flashEm:Emit(4)
		table.insert(grindEmitters, flashEm)
	end

	-- Gentle beam illumination (Brightness <= 1.65, Shadows = false)
	local lights: { PointLight } = {}
	for _, frac in ipairs({ 0.15, 0.5, 0.85 }) do
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 0, (frac - 0.5) * initCylLen)
		att.Parent = outerTube
		table.insert(lights, makeSafeLight(att, jacketColor, opts.LightRange or 22, opts.LightBrightness or 1.25))
	end

	local nextRingClock = 0
	local nextLightningClock = 0
	local nextTrenchClock = 0
	local ringColorToggle = false
	local destroyed = false

	local function spawnTravelShockRing(tPos: Vector3, ePos: Vector3, dirUnit: Vector3)
		local span = (ePos - tPos).Magnitude
		if not beamFolder.Parent or span < 3 then
			return
		end
		ringColorToggle = not ringColorToggle
		local ringCol = if ringColorToggle then jacketColor else deepRimColor
		local ringStart = CFrame.lookAt(tPos + dirUnit * 0.8, tPos + dirUnit * 8) * CFrame.Angles(math.rad(90), 0, 0)
		local ringEnd = CFrame.lookAt(ePos, ePos + dirUnit) * CFrame.Angles(math.rad(90), 0, 0)
		local startDia = jacketR * 1.5
		local endDia = jacketR * 3.1
		local tTime = math.max(0.07, span / 130)
		local rMesh = VFXToolkit.SpawnVFXMesh(
			beamFolder,
			"Mesh_ShockRing",
			Vector3.new(startDia, 0.14, startDia),
			ringStart,
			ringCol,
			Enum.Material.Neon,
			0.10
		)
		TweenService:Create(rMesh, TweenInfo.new(tTime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), {
			CFrame = ringEnd,
			Size = Vector3.new(endDia, 0.14, endDia),
			Transparency = 1,
		}):Play()
		Debris:AddItem(rMesh, tTime + 0.05)

		-- Forward-travelling WindPressureRing & recoil ring oriented strictly perpendicular to beam axis
		local ringOrigin = tPos + dirUnit * 1.2
		local pressureRingTex = VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp
		VFXToolkit.EmitSpriteBurst(beamFolder, ringOrigin, pressureRingTex, 1, {
			Name = "BeamTravelWindRing",
			Color = ColorSequence.new(coreColor, jacketColor),
			Size = NumberSequence.new(jacketR * 1.3, jacketR * 3.0),
			Speed = NumberRange.new(55, 72),
			Lifetime = NumberRange.new(math.min(0.28, tTime + 0.06), math.min(0.36, tTime + 0.10)),
			SpreadAngle = Vector2.new(3, 3),
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			LightEmission = 0.78,
			Brightness = 3.5,
			AnchorCFrame = CFrame.lookAt(ringOrigin, ringOrigin + dirUnit),
			EmissionDirection = Enum.NormalId.Front,
		})

		local recoilRingPos = tPos + dirUnit * 0.45
		VFXToolkit.EmitSpriteBurst(beamFolder, recoilRingPos, pressureRingTex, 1, {
			Name = "BeamRecoilWindRing",
			Color = ColorSequence.new(jacketColor, deepRimColor),
			Size = NumberSequence.new(jacketR * 1.1, jacketR * 3.6),
			Speed = NumberRange.new(10, 18),
			Lifetime = NumberRange.new(0.18, 0.25),
			SpreadAngle = Vector2.new(8, 8),
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			LightEmission = 0.76,
			Brightness = 3.4,
			AnchorCFrame = CFrame.lookAt(recoilRingPos, recoilRingPos - dirUnit),
			EmissionDirection = Enum.NormalId.Front,
		})
	end

	local function stampGroundTrenchSample(cStart: Vector3, sEnd: Vector3, dirUnit: Vector3)
		if not beamFolder.Parent then
			return
		end
		local frac = 0.22 + math.random() * 0.73
		local samplePos = cStart:Lerp(sEnd, frac)
		local floorY = VFXToolkit.ResolveFloorY(samplePos, floorResolver)
		local heightAbove = samplePos.Y - floorY
		if heightAbove < -2.0 or heightAbove > 14.0 then
			return
		end
		local groundP = Vector3.new(samplePos.X, floorY + 0.04, samplePos.Z)
		local beamYawDeg = math.deg(math.atan2(dirUnit.X, dirUnit.Z))
		local useTrench = math.random() < 0.65
		VFXToolkit.SpawnDecalPlate(
			beamFolder,
			if useTrench then "BeamGroundTrench" else "BeamGroundScorch",
			if useTrench then VFXAssets.Textures.Ground_LinearTrench else VFXAssets.Textures.Ground_ScorchMark,
			groundP,
			jacketR * 2.8,
			Color3.new(1, 1, 1),
			0.18,
			1.25,
			if useTrench then beamYawDeg else math.random(0, 360)
		)
		VFXToolkit.EmitSpriteBurst(beamFolder, groundP + Vector3.new(0, 0.35, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 3, {
			Name = "BeamTrenchDust",
			Color = ColorSequence.new(Color3.fromRGB(220, 224, 232), Color3.fromRGB(165, 170, 180)),
			Size = NumberSequence.new(jacketR * 0.55, jacketR * 1.45),
			Speed = NumberRange.new(8, 16),
			Lifetime = NumberRange.new(0.28, 0.48),
			SpreadAngle = Vector2.new(75, 75),
			LightEmission = 0.22,
		})
		local chunkCount = math.random(1, 2)
		for _ = 1, chunkCount do
			local sideSign = if math.random() < 0.5 then -1 else 1
			local perp = Vector3.new(-dirUnit.Z, 0, dirUnit.X)
			local kickDir = if perp.Magnitude > 0.05 then (perp.Unit * sideSign) else Vector3.new(1, 0, 0)
			local ang = math.atan2(kickDir.Z, kickDir.X) + (math.random() - 0.5) * 0.6
			local chunkSz = Vector3.new(0.55, 0.65, 0.50) * (0.65 + math.random() * 0.55)
			spawnParabolicRockArc(beamFolder, Vector3.new(samplePos.X, floorY, samplePos.Z), ang, jacketR * (1.4 + math.random() * 1.3), chunkSz, Color3.fromRGB(78, 72, 68))
		end
	end

	local handle: EnergyBeamHandle
	handle = {
		Root = beamFolder,
		Update = function(_self: EnergyBeamHandle, curMuzzle: Vector3, curEnd: Vector3, elapsed: number, _dt: number?)
			if destroyed or not beamFolder.Parent then
				return
			end
			local _, dUnit, sEnd, tStart, cStart, cLen, baseLook = computeBeamFrame(curMuzzle, curEnd)
			local cMid = (cStart + sEnd) * 0.5
			local cylCF = CFrame.lookAt(cMid, sEnd)
			local rVec = baseLook.RightVector
			local uVec = baseLook.UpVector

			local corePulse = 1 + math.sin(elapsed * 40) * 0.08
			local streamPulse = 1 + math.sin(elapsed * 44) * 0.09
			local jPulse = 1 + math.cos(elapsed * 32) * 0.07

			if palmCore.Parent then
				local pDia = palmCoreDia * corePulse
				palmCore.CFrame = CFrame.lookAt(tStart, sEnd)
				palmCore.Size = Vector3.new(pDia, pDia, pDia)
			end
			if throatCone.Parent then
				local tMid = (tStart + cStart) * 0.5
				local tLen = math.max(0.8, (cStart - tStart).Magnitude)
				throatCone.CFrame = CFrame.lookAt(tMid, tMid - dUnit) * CFrame.Angles(0, 0, elapsed * 14)
				throatCone.Size = Vector3.new(jacketR * 2.05 * jPulse, jacketR * 2.05 * jPulse, tLen)
			end
			if recoilCone.Parent then
				local rPos = curMuzzle + dUnit * 0.90
				local rScale = 1 + math.sin(elapsed * 26) * 0.12
				recoilCone.CFrame = CFrame.lookAt(rPos, rPos + dUnit) * CFrame.Angles(0, 0, -elapsed * 10)
				recoilCone.Size = Vector3.new(jacketR * 2.15 * rScale, jacketR * 2.15 * rScale, jacketR * 1.75)
			end
			if innerTube.Parent then
				local cDia = slimCoreDia * corePulse
				innerTube.CFrame = cylCF
				innerTube.Size = Vector3.new(cDia, cDia, cLen)
			end
			if outerTube.Parent then
				local jDia = jacketR * 2.0 * jPulse
				outerTube.CFrame = cylCF
				outerTube.Size = Vector3.new(jDia, jDia, cLen)
			end
			if anchorStart.Parent then
				anchorStart.CFrame = CFrame.lookAt(tStart, sEnd) * CFrame.Angles(0, 0, elapsed * 3.5)
			end
			if anchorEnd.Parent then
				anchorEnd.CFrame = CFrame.lookAt(sEnd, sEnd + dUnit) * CFrame.Angles(0, 0, -elapsed * 3.5)
			end
			for _, b in ipairs(flowBeams) do
				if b.Parent then
					b.Width0 = coreR * 1.25 * streamPulse
					b.Width1 = jacketR * 2.35 * streamPulse
				end
			end

			-- Layer 4: Orbit 2 external double-helix coils strictly outside jacket
			for hIdx, chain in ipairs(helixChains) do
				local phase = (hIdx - 1) * math.pi
				for nIdx, att in ipairs(chain.Nodes) do
					if att.Parent then
						local frac = (nIdx - 1) / (HELIX_NODES - 1)
						local ang = nIdx * 1.15 - elapsed * 18.0 + phase
						local baseP = cStart:Lerp(sEnd, frac)
						local off = (rVec * math.cos(ang) + uVec * math.sin(ang)) * helixRadius
						att.WorldPosition = baseP + off
					end
				end
			end

			-- Layer 5: Re-jitter 3D jagged lightning every 0.05s + launch pressure rings every RingInterval
			if elapsed >= nextLightningClock then
				nextLightningClock = elapsed + 0.05
				updateLightningChains(cStart, sEnd, rVec, uVec)
			end
			if elapsed >= nextRingClock then
				nextRingClock = elapsed + ringInterval
				spawnTravelShockRing(tStart, sEnd, dUnit)
			end

			-- Layer 6: Impact grind cone + continuous trench & parabolic debris
			if grindAnchor and grindAnchor.Parent then
				grindAnchor.CFrame = CFrame.lookAt(sEnd, sEnd - dUnit)
			end
			if grindCone and grindCone.Parent then
				local gPos = sEnd - dUnit * (jacketR * 0.55)
				grindCone.CFrame = CFrame.lookAt(gPos, gPos - dUnit) * CFrame.Angles(0, 0, -elapsed * 16)
				grindCone.Size = Vector3.new(jacketR * 2.7 * jPulse, jacketR * 2.7 * jPulse, jacketR * 2.1)
			end
			if withGroundTrench and elapsed >= nextTrenchClock then
				nextTrenchClock = elapsed + 0.15
				stampGroundTrenchSample(cStart, sEnd, dUnit)
			end
		end,
		Destroy = function(_self: EnergyBeamHandle, fadeSec: number?)
			if destroyed then
				return
			end
			destroyed = true
			local fDur = fadeSec or 0.24
			local ti = TweenInfo.new(fDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if flareEmitter.Parent then
				flareEmitter.Enabled = false
			end
			for _, em in ipairs(grindEmitters) do
				if em.Parent then
					em.Enabled = false
				end
			end
			if innerTube.Parent then
				TweenService:Create(innerTube, ti, {
					Size = Vector3.new(0.08, 0.08, innerTube.Size.Z),
					Transparency = 1,
				}):Play()
			end
			if outerTube.Parent then
				TweenService:Create(outerTube, ti, {
					Size = Vector3.new(0.10, 0.10, outerTube.Size.Z),
					Transparency = 1,
				}):Play()
			end
			if palmCore.Parent then
				TweenService:Create(palmCore, ti, {
					Size = Vector3.new(0.1, 0.1, 0.1),
					Transparency = 1,
				}):Play()
			end
			if throatCone.Parent then
				TweenService:Create(throatCone, ti, {
					Size = Vector3.new(0.2, 0.2, throatCone.Size.Z),
					Transparency = 1,
				}):Play()
			end
			if recoilCone.Parent then
				TweenService:Create(recoilCone, ti, {
					Size = Vector3.new(0.2, 0.2, 0.2),
					Transparency = 1,
				}):Play()
			end
			if grindCone and grindCone.Parent then
				TweenService:Create(grindCone, ti, {
					Size = Vector3.new(0.2, 0.2, 0.2),
					Transparency = 1,
				}):Play()
			end
			if hl.Parent then
				TweenService:Create(hl, ti, {
					FillTransparency = 1,
					OutlineTransparency = 1,
				}):Play()
			end
			if throatHL.Parent then
				TweenService:Create(throatHL, ti, {
					FillTransparency = 1,
					OutlineTransparency = 1,
				}):Play()
			end
			for _, pl in ipairs(lights) do
				if pl.Parent then
					TweenService:Create(pl, ti, { Brightness = 0 }):Play()
				end
			end
			for _, bm in ipairs(flowBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			for _, chain in ipairs(helixChains) do
				for _, hb in ipairs(chain.Beams) do
					if hb.Parent then
						hb.Enabled = false
					end
				end
			end
			for _, chain in ipairs(lightningChains) do
				for _, lb in ipairs(chain.Beams) do
					if lb.Parent then
						lb.Enabled = false
					end
				end
			end
			Debris:AddItem(beamFolder, fDur + 0.65)
		end,
	}

	return handle
end

return VFXToolkit
