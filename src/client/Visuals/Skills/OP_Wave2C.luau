--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

type R15SkillPose = VFXToolkit.R15SkillPose
type PoseKeyframe = VFXToolkit.PoseKeyframe

export type SkillContext = {
	UnitId: string,
	UnitModel: Model?,
	VFXFolder: Folder,
	ResolveFloorY: ((Vector3) -> number)?,
	StartPos: Vector3,
	FacingYaw: number,
	TargetPos: Vector3?,
	EnemyPositions: { Vector3 }?,
	RigScale: number,
	SoleOffsetY: number,
	HeadTopOffsetY: number,
	IsLocal: boolean?,
	OnPlaySFX: ((string) -> ())?,
}

export type SkillModuleSpec = {
	UnitId: string,
	Duration: number,
	ComputePose: (unitId: string, elapsed: number, dur: number, rigScale: number) -> (R15SkillPose, number, number),
	PlayVFX: (ctx: any) -> (),
}

local MAX_LIGHT_BRIGHTNESS = 1.65
local MAX_LIGHT_EMISSION = 0.82
local MIN_HIGHLIGHT_FILL_TRANS = 0.86

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function lerpNum(a: number, b: number, alpha: number): number
	return a + (b - a) * clamp01(alpha)
end

local function easeOutCubic(t: number): number
	local inv = 1 - clamp01(t)
	return 1 - inv * inv * inv
end

local function safeUnit(vec: Vector3, fallback: Vector3): Vector3
	if vec.Magnitude > 0.001 then
		return vec.Unit
	end
	if fallback.Magnitude > 0.001 then
		return fallback.Unit
	end
	return Vector3.new(0, 0, -1)
end

local function safeLookAt(pos: Vector3, dir: Vector3, fallbackFwd: Vector3): CFrame
	local lookDir = safeUnit(dir, fallbackFwd)
	local horiz = Vector3.new(lookDir.X, 0, lookDir.Z)
	if horiz.Magnitude < 0.02 then
		local fbHoriz = Vector3.new(fallbackFwd.X, 0, fallbackFwd.Z)
		horiz = if fbHoriz.Magnitude > 0.02 then fbHoriz.Unit else Vector3.new(0, 0, -1)
	else
		horiz = horiz.Unit
	end
	local rightAxis = horiz:Cross(Vector3.yAxis)
	local safeUp = rightAxis:Cross(lookDir)
	if safeUp.Magnitude < 0.001 then
		safeUp = horiz
	else
		safeUp = safeUp.Unit
	end
	return CFrame.lookAt(pos, pos + lookDir, safeUp)
end

local function entryExitEnvelope(elapsed: number, totalDur: number): number
	local dur = math.max(0.1, totalDur)
	local t = math.clamp(elapsed, 0, dur)
	local entryWin = math.min(0.22, dur * 0.25)
	local exitWin = math.min(0.32, dur * 0.28)
	local enterAlpha = if entryWin > 0.01 then VFXToolkit.SmootherStep(t / entryWin) else 1
	local exitStart = math.max(entryWin, dur - exitWin)
	local exitAlpha = if dur > exitStart and t > exitStart
		then (1 - VFXToolkit.SmootherStep((t - exitStart) / (dur - exitStart)))
		else 1
	return clamp01(enterAlpha * exitAlpha)
end

local function evaluateScaledTimeline(
	keyframes: { PoseKeyframe },
	canonDur: number,
	elapsed: number,
	dur: number,
	rigScale: number
): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else canonDur
	local scale = math.max(0.25, rigScale)
	if math.abs(totalDur - canonDur) < 0.002 then
		return VFXToolkit.EvaluatePoseTimeline(keyframes, elapsed, totalDur, scale)
	end
	local ratio = totalDur / canonDur
	local scaledKFs: { PoseKeyframe } = table.create(#keyframes)
	for i, kf in ipairs(keyframes) do
		scaledKFs[i] = {
			Time = kf.Time * ratio,
			Pose = kf.Pose,
			HoverY = kf.HoverY,
			LungeZ = kf.LungeZ,
		}
	end
	return VFXToolkit.EvaluatePoseTimeline(scaledKFs, elapsed, totalDur, scale)
end

local function addOsc(
	pose: R15SkillPose,
	jointName: "Root" | "Waist" | "Neck" | "LeftShoulder" | "RightShoulder" | "LeftElbow" | "RightElbow",
	degX: number,
	degY: number,
	degZ: number
)
	local rot = CFrame.Angles(math.rad(degX), math.rad(degY), math.rad(degZ))
	if jointName == "Root" then
		pose.Root *= rot
	elseif jointName == "Waist" then
		pose.Waist *= rot
	elseif jointName == "Neck" then
		pose.Neck *= rot
	elseif jointName == "LeftShoulder" then
		pose.LeftShoulder *= rot
	elseif jointName == "RightShoulder" then
		pose.RightShoulder *= rot
	elseif jointName == "LeftElbow" then
		pose.LeftElbow *= rot
	elseif jointName == "RightElbow" then
		pose.RightElbow *= rot
	end
end

-- ============================================================================
-- Zero-Glare Constructors, Rig Samplers & Session Lifecycle
-- ============================================================================
local function makeSafePointLight(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = math.clamp(range, 4, 45)
	pl.Brightness = math.min(brightness, MAX_LIGHT_BRIGHTNESS)
	pl.Shadows = false
	pl.Parent = parent
	return pl
end

local function makeSafeHighlight(
	parent: Instance,
	fillColor: Color3,
	fillTrans: number,
	outlineColor: Color3,
	outlineTrans: number
): Highlight
	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = fillColor
	hl.FillTransparency = math.max(fillTrans, MIN_HIGHLIGHT_FILL_TRANS)
	hl.OutlineColor = outlineColor
	hl.OutlineTransparency = clamp01(outlineTrans)
	hl.Parent = parent
	return hl
end

local function fadeAndDestroyHighlight(hl: Highlight?, fadeDur: number)
	if not hl or not hl.Parent then
		return
	end
	local dur = math.max(0.05, fadeDur)
	TweenService:Create(hl, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	task.delay(dur + 0.03, function()
		if hl.Parent then
			hl:Destroy()
		end
	end)
end

local function makeSafeBeam(
	parent: Instance,
	att0: Attachment,
	att1: Attachment,
	textureId: string,
	colorSeq: ColorSequence,
	width0: number,
	width1: number,
	lightEmission: number,
	transparency: NumberSequence?,
	isBlackCore: boolean?,
	brightness: number?
): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Texture = textureId
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 8
	beam.TextureSpeed = 3.8
	beam.Segments = 16
	beam.FaceCamera = true
	beam.Width0 = width0
	beam.Width1 = width1
	if isBlackCore then
		beam.LightEmission = 0
		beam.Brightness = 1.0
		beam.Color = ColorSequence.new(Color3.new(1, 1, 1))
	else
		beam.LightEmission = math.min(lightEmission, MAX_LIGHT_EMISSION)
		beam.Brightness = brightness or 3.8
		beam.Color = colorSeq
	end
	beam.LightInfluence = 0
	beam.Transparency = transparency or NumberSequence.new(0.14)
	beam.Parent = parent
	return beam
end

local function makeContinuousEmitter(
	parent: Instance,
	textureId: string,
	colorSeq: ColorSequence,
	sizeSeq: NumberSequence,
	rate: number,
	speed: NumberRange,
	lifetime: NumberRange,
	lightEmission: number,
	spreadAngle: Vector2?,
	orientation: Enum.ParticleOrientation?,
	brightness: number?
): ParticleEmitter
	local isBlackBolt = (textureId == VFXAssets.Textures.Ptc_BlackFlashBolt)
	local em = Instance.new("ParticleEmitter")
	em.Texture = textureId
	em.Color = colorSeq
	em.Size = sizeSeq
	em.Rate = rate
	em.Speed = speed
	em.Lifetime = lifetime
	em.LightEmission = if isBlackBolt then 0.34 else math.min(lightEmission, MAX_LIGHT_EMISSION)
	em.Brightness = if isBlackBolt then 1.0 else (brightness or 3.8)
	em.LightInfluence = 0
	em.SpreadAngle = spreadAngle or Vector2.new(180, 180)
	em.Orientation = orientation or Enum.ParticleOrientation.FacingCamera
	em.Rotation = NumberRange.new(0, 360)
	em.RotSpeed = NumberRange.new(-140, 140)
	em.Drag = 3.0
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(0.60, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.Enabled = true
	em.Parent = parent
	return em
end

local function emitOrientedBurst(
	parent: Instance,
	pos: Vector3,
	dir: Vector3,
	fallbackFwd: Vector3,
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
	}
): (Part, ParticleEmitter)
	local burstCfg = table.clone(config) :: any
	if not burstCfg.EmitDelay or burstCfg.EmitDelay <= 0 then
		burstCfg.EmitDelay = 0.001
	end
	local anchor, em = VFXToolkit.EmitSpriteBurst(parent, pos, textureId, count, burstCfg)
	anchor.CFrame = safeLookAt(pos, dir, fallbackFwd) * CFrame.Angles(math.rad(-90), 0, 0)
	return anchor, em
end

type RigSample = {
	RootPos: Vector3,
	RootCF: CFrame,
	Yaw: number,
	FlatFwd: Vector3,
	FlatRight: Vector3,
}

local function sampleRigOrigin(ctx: SkillContext): RigSample
	local basePos = if typeof(ctx.StartPos) == "Vector3" then ctx.StartPos else Vector3.zero
	local yaw = if type(ctx.FacingYaw) == "number" then ctx.FacingYaw else 0
	local unitModel = ctx.UnitModel
	if unitModel and unitModel.Parent then
		local rp = unitModel:FindFirstChild("HumanoidRootPart") or unitModel.PrimaryPart
		if rp and rp:IsA("BasePart") then
			basePos = rp.Position
			local lv = rp.CFrame.LookVector
			if lv.X * lv.X + lv.Z * lv.Z > 0.0004 then
				yaw = math.atan2(-lv.X, -lv.Z)
			end
		end
	end
	local yawCF = CFrame.Angles(0, yaw, 0)
	local rawFwd = yawCF.LookVector
	local flatFwd = Vector3.new(rawFwd.X, 0, rawFwd.Z)
	if flatFwd.Magnitude < 0.01 then
		flatFwd = Vector3.new(0, 0, -1)
	else
		flatFwd = flatFwd.Unit
	end
	local flatRight = Vector3.new(-flatFwd.Z, 0, flatFwd.X)
	return {
		RootPos = basePos,
		RootCF = CFrame.new(basePos) * yawCF,
		Yaw = yaw,
		FlatFwd = flatFwd,
		FlatRight = flatRight,
	}
end

local FALLBACK_PART_OFFSETS: { [string]: Vector3 } = {
	HumanoidRootPart = Vector3.zero,
	LowerTorso = Vector3.new(0, -0.72, 0),
	UpperTorso = Vector3.new(0, 0.25, 0),
	Head = Vector3.new(0, 1.50, 0),
	RightHand = Vector3.new(1.15, 0.20, -0.55),
	LeftHand = Vector3.new(-1.15, 0.20, -0.55),
}

local function samplePartPos(ctx: SkillContext, partName: string, rig: RigSample, rigScale: number): Vector3
	local unitModel = ctx.UnitModel
	if unitModel and unitModel.Parent then
		local found = unitModel:FindFirstChild(partName)
		if found and found:IsA("BasePart") then
			return found.Position
		end
		if partName == "RightHand" then
			local alt = unitModel:FindFirstChild("Right Arm") or unitModel:FindFirstChild("RightLowerArm")
			if alt and alt:IsA("BasePart") then
				return alt.Position
			end
		elseif partName == "LeftHand" then
			local alt = unitModel:FindFirstChild("Left Arm") or unitModel:FindFirstChild("LeftLowerArm")
			if alt and alt:IsA("BasePart") then
				return alt.Position
			end
		elseif partName == "UpperTorso" then
			local alt = unitModel:FindFirstChild("Torso")
			if alt and alt:IsA("BasePart") then
				return alt.Position
			end
		end
	end
	local localOff = FALLBACK_PART_OFFSETS[partName] or Vector3.zero
	return (rig.RootCF * CFrame.new(localOff * rigScale)).Position
end

local function resolveFloor(ctx: SkillContext, pos: Vector3): number
	return VFXToolkit.ResolveFloorY(pos, ctx.ResolveFloorY)
end

local function getRawTargetPos(ctx: SkillContext): Vector3?
	if typeof(ctx.TargetPos) == "Vector3" then
		return ctx.TargetPos :: Vector3
	end
	if type(ctx.EnemyPositions) == "table" and typeof(ctx.EnemyPositions[1]) == "Vector3" then
		return ctx.EnemyPositions[1] :: Vector3
	end
	return nil
end

local function resolveTargetGround(
	ctx: SkillContext,
	originPos: Vector3,
	flatFwd: Vector3,
	defaultRange: number,
	maxRange: number
): (Vector3, Vector3)
	local rawTarget = getRawTargetPos(ctx)
	local targetXZ: Vector3
	local aimDir = flatFwd
	if rawTarget then
		local flatVec = Vector3.new(rawTarget.X - originPos.X, 0, rawTarget.Z - originPos.Z)
		local dist = flatVec.Magnitude
		if dist < 1.0 then
			targetXZ = originPos + flatFwd * defaultRange
		else
			aimDir = flatVec.Unit
			if dist > maxRange then
				targetXZ = originPos + aimDir * maxRange
			else
				targetXZ = Vector3.new(rawTarget.X, originPos.Y, rawTarget.Z)
			end
		end
	else
		targetXZ = originPos + flatFwd * defaultRange
	end
	local floorY = resolveFloor(ctx, targetXZ)
	return Vector3.new(targetXZ.X, floorY, targetXZ.Z), aimDir
end

local function createSkillSession(ctx: SkillContext, folderName: string, duration: number)
	if not ctx or not ctx.VFXFolder or not ctx.VFXFolder.Parent then
		return nil
	end

	local effectFolder = Instance.new("Folder")
	effectFolder.Name = folderName
	effectFolder.Parent = ctx.VFXFolder

	local conn: RBXScriptConnection? = nil
	local ancConn: RBXScriptConnection? = nil
	local trackedEmitters: { ParticleEmitter } = {}
	local trackedBeams: { Beam } = {}
	local trackedLights: { PointLight } = {}
	local trackedHighlights: { Highlight } = {}
	local extraCleanup: { Instance } = {}
	local cleaned = false

	local function teardown()
		if cleaned then
			return
		end
		cleaned = true
		if conn and conn.Connected then
			conn:Disconnect()
		end
		conn = nil
		if ancConn and ancConn.Connected then
			ancConn:Disconnect()
		end
		ancConn = nil

		for _, em in ipairs(trackedEmitters) do
			if em.Parent then
				em.Enabled = false
			end
		end
		table.clear(trackedEmitters)

		for _, bm in ipairs(trackedBeams) do
			if bm.Parent then
				bm.Enabled = false
			end
		end
		table.clear(trackedBeams)

		for _, pl in ipairs(trackedLights) do
			if pl.Parent then
				pl.Brightness = 0
			end
		end
		table.clear(trackedLights)

		for _, hl in ipairs(trackedHighlights) do
			if hl.Parent then
				hl:Destroy()
			end
		end
		table.clear(trackedHighlights)

		for _, inst in ipairs(extraCleanup) do
			if inst.Parent then
				inst:Destroy()
			end
		end
		table.clear(extraCleanup)

		if effectFolder.Parent then
			effectFolder:Destroy()
		end
	end

	ancConn = effectFolder.AncestryChanged:Connect(function()
		if not effectFolder.Parent then
			teardown()
		end
	end)

	if not effectFolder.Parent then
		teardown()
		return nil
	end

	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	task.delay(duration + 0.9, teardown)

	return {
		Folder = effectFolder,
		TrackEmitter = function(em: ParticleEmitter): ParticleEmitter
			table.insert(trackedEmitters, em)
			return em
		end,
		TrackBeam = function(bm: Beam): Beam
			table.insert(trackedBeams, bm)
			return bm
		end,
		TrackLight = function(pl: PointLight): PointLight
			table.insert(trackedLights, pl)
			return pl
		end,
		TrackHighlight = function(hl: Highlight): Highlight
			table.insert(trackedHighlights, hl)
			return hl
		end,
		TrackExternal = function(inst: Instance)
			table.insert(extraCleanup, inst)
		end,
		IsCleaned = function(): boolean
			return cleaned or effectFolder.Parent == nil
		end,
		Teardown = teardown,
		BindRenderStepped = function(stepFn: (elapsed: number, dt: number) -> ())
			local startClk = os.clock()
			local lastClk = startClk
			conn = RunService.RenderStepped:Connect(function()
				if cleaned or not effectFolder.Parent then
					teardown()
					return
				end
				local now = os.clock()
				local elapsed = now - startClk
				if elapsed >= duration + 0.85 then
					teardown()
					return
				end
				local dt = math.clamp(now - lastClk, 1 / 240, 0.05)
				lastClk = now
				stepFn(elapsed, dt)
			end)
		end,
	}
end

type OrbitBeamItem = {
	A0: Part,
	A1: Part,
	Beam: Beam,
	Phase: number,
	RadiusMult: number,
	HeightSpan: number,
	Jitter: number,
}

local function createOrbitArcs(
	folder: Instance,
	session: any,
	count: number,
	colorA: Color3,
	colorB: Color3,
	width: number,
	radius: number,
	heightSpan: number,
	blackInterval: number?
): { OrbitBeamItem }
	local list: { OrbitBeamItem } = {}
	for i = 1, count do
		local isBlack = blackInterval ~= nil and blackInterval > 0 and (i % blackInterval == 0)
		local p0 = VFXToolkit.MakeSafePart(
			folder,
			"OrbitArcStart_" .. tostring(i),
			Enum.PartType.Ball,
			Vector3.new(0.18, 0.18, 0.18),
			CFrame.identity,
			colorA,
			Enum.Material.SmoothPlastic,
			1
		)
		local p1 = VFXToolkit.MakeSafePart(
			folder,
			"OrbitArcEnd_" .. tostring(i),
			Enum.PartType.Ball,
			Vector3.new(0.18, 0.18, 0.18),
			CFrame.identity,
			colorB,
			Enum.Material.SmoothPlastic,
			1
		)
		local att0 = Instance.new("Attachment")
		att0.Parent = p0
		local att1 = Instance.new("Attachment")
		att1.Parent = p1

		local tex = if isBlack then VFXAssets.Textures.Beam_BlackLightningCore else VFXAssets.Textures.Beam_LightningJagged
		local bm = session.TrackBeam(makeSafeBeam(
			p0,
			att0,
			att1,
			tex,
			ColorSequence.new(colorA, colorB),
			width,
			width * 0.65,
			if isBlack then 0 else 0.64,
			NumberSequence.new(if isBlack then 0.08 else 0.14),
			isBlack
		))
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.TextureLength = 1
		bm.Segments = 12
		table.insert(list, {
			A0 = p0,
			A1 = p1,
			Beam = bm,
			Phase = (i / count) * math.pi * 2,
			RadiusMult = radius * (0.85 + 0.28 * ((i % 2) + 1) * 0.5),
			HeightSpan = heightSpan,
			Jitter = radius * 0.72,
		})
	end
	return list
end

local function updateOrbitArcs(
	arcs: { OrbitBeamItem },
	centerPos: Vector3,
	elapsed: number,
	speed: number,
	fallbackFwd: Vector3,
	enabled: boolean
)
	for idx, item in ipairs(arcs) do
		local ang0 = elapsed * speed + item.Phase
		local ang1 = ang0 + 1.55 + math.sin(elapsed * 9 + idx) * 0.35
		local y0 = math.sin(elapsed * 7 + item.Phase) * item.HeightSpan * 0.5
		local y1 = math.cos(elapsed * 8 + item.Phase * 1.3) * item.HeightSpan * 0.5
		local p0 = centerPos + Vector3.new(math.cos(ang0) * item.RadiusMult, y0, math.sin(ang0) * item.RadiusMult)
		local p1 = centerPos + Vector3.new(math.cos(ang1) * item.RadiusMult, y1, math.sin(ang1) * item.RadiusMult)
		local chordDir = safeUnit(p1 - p0, fallbackFwd)
		if item.A0.Parent then
			item.A0.CFrame = safeLookAt(p0, chordDir, fallbackFwd)
		end
		if item.A1.Parent then
			item.A1.CFrame = safeLookAt(p1, chordDir, fallbackFwd)
		end
		if item.Beam.Parent then
			item.Beam.Enabled = enabled
			if enabled then
				item.Beam.CurveSize0 = math.sin(elapsed * 22 + idx * 1.7) * item.Jitter
				item.Beam.CurveSize1 = -math.cos(elapsed * 20 + idx * 2.1) * item.Jitter
			end
		end
	end
end

local function spawnGroundedHalfDome(
	parent: Instance,
	centerXZ: Vector3,
	floorY: number,
	startDia: number,
	startHeight: number,
	endDia: number,
	endHeight: number,
	color: Color3,
	startTrans: number,
	tweenDur: number
)
	if not parent.Parent then
		return
	end
	local startCF = CFrame.new(centerXZ.X, floorY + startHeight * 0.5, centerXZ.Z)
	local endCF = CFrame.new(centerXZ.X, floorY + endHeight * 0.5, centerXZ.Z)
	local dome = VFXToolkit.SpawnVFXMesh(
		parent,
		"Mesh_HalfDome",
		Vector3.new(startDia, startHeight, startDia),
		startCF,
		color,
		Enum.Material.Neon,
		startTrans
	)
	TweenService:Create(dome, TweenInfo.new(tweenDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(endDia, endHeight, endDia),
		CFrame = endCF,
		Transparency = 1,
	}):Play()
	Debris:AddItem(dome, tweenDur + 0.08)
end

type SlashLayerSpec = {
	Width: number,
	Height: number,
	Depth: number,
	Color: Color3,
	Material: Enum.Material,
	StartTrans: number,
	ZOffset: number,
	ScaleEndMult: number,
}

local function spawnHorizontalSlashWave(
	folder: Instance,
	session: any,
	originPos: Vector3,
	horizDir: Vector3,
	scaleUnit: number,
	layers: { SlashLayerSpec },
	travelDist: number,
	travelSec: number,
	highlightFill: Color3,
	highlightOutline: Color3,
	ribbonCore: Color3,
	ribbonEdge: Color3
)
	if not folder.Parent then
		return
	end
	local flatDir = Vector3.new(horizDir.X, 0, horizDir.Z)
	local cleanDir = if flatDir.Magnitude > 0.02 then flatDir.Unit else Vector3.new(0, 0, -1)
	local baseCF = CFrame.lookAt(originPos, originPos + cleanDir, Vector3.yAxis)
	local endCF = baseCF * CFrame.new(0, 0, -travelDist)

	local primaryPart: BasePart? = nil
	local maxW = 10
	for idx, layer in ipairs(layers) do
		local startCF = baseCF * CFrame.new(0, 0, layer.ZOffset)
		local targetCF = endCF * CFrame.new(0, 0, layer.ZOffset)
		local part = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_SlashWaveWide",
			Vector3.new(layer.Width, layer.Height, layer.Depth),
			startCF,
			layer.Color,
			layer.Material,
			layer.StartTrans
		)
		if idx == 1 then
			primaryPart = part
		end
		maxW = math.max(maxW, layer.Width)
		TweenService:Create(part, TweenInfo.new(travelSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = targetCF,
			Size = Vector3.new(layer.Width * layer.ScaleEndMult, layer.Height * 0.85, layer.Depth * layer.ScaleEndMult),
			Transparency = 1,
		}):Play()
		Debris:AddItem(part, travelSec + 0.08)
	end

	if primaryPart and primaryPart.Parent then
		local hl = session.TrackHighlight(makeSafeHighlight(primaryPart, highlightFill, 0.88, highlightOutline, 0.22))
		fadeAndDestroyHighlight(hl, travelSec * 0.85)

		local aL = Instance.new("Attachment")
		aL.Position = Vector3.new(-maxW * 0.48, 0, 0.4 * scaleUnit)
		aL.Parent = primaryPart
		local aR = Instance.new("Attachment")
		aR.Position = Vector3.new(maxW * 0.48, 0, 0.4 * scaleUnit)
		aR.Parent = primaryPart

		local ribbon = session.TrackBeam(makeSafeBeam(
			primaryPart,
			aL,
			aR,
			VFXAssets.Textures.Beam_SlashRibbon,
			ColorSequence.new(ribbonCore, ribbonEdge),
			maxW * 0.24,
			maxW * 0.24,
			0.62,
			NumberSequence.new(0.18),
			false
		))
		ribbon.TextureMode = Enum.TextureMode.Stretch
		ribbon.TextureLength = 1

		local blackWake = session.TrackBeam(makeSafeBeam(
			primaryPart,
			aL,
			aR,
			VFXAssets.Textures.Beam_BlackLightningCore,
			ColorSequence.new(Color3.new(1, 1, 1)),
			maxW * 0.16,
			maxW * 0.16,
			0,
			NumberSequence.new(0.12),
			true
		))
		blackWake.TextureMode = Enum.TextureMode.Stretch
		blackWake.TextureLength = 1

		task.delay(travelSec * 0.82, function()
			if ribbon.Parent then
				ribbon.Enabled = false
			end
			if blackWake.Parent then
				blackWake.Enabled = false
			end
		end)
	end
end

local function triggerConquerorBolt(
	folder: Instance,
	startPos: Vector3,
	endPos: Vector3,
	accentColor: Color3,
	rimColor: Color3,
	scaleUnit: number,
	width: number,
	jitter: number,
	lifeSec: number
)
	if not folder.Parent then
		return
	end
	VFXToolkit.SpawnLightningArcs(folder, startPos, endPos, {
		ArcCount = 2,
		Color = Color3.new(1, 1, 1),
		CoreColor = Color3.new(1, 1, 1),
		Width = width,
		Jitter = jitter,
		LifeSec = lifeSec,
		Segments = 12,
		IsBlackCore = true,
	})
	VFXToolkit.SpawnLightningArcs(folder, startPos, endPos, {
		ArcCount = 1,
		Color = accentColor,
		CoreColor = rimColor,
		Width = width * 0.78,
		Jitter = jitter * 0.9,
		LifeSec = lifeSec,
		Segments = 12,
		IsBlackCore = false,
	})
	VFXToolkit.EmitSpriteBurst(folder, endPos + Vector3.new(0, 0.8 * scaleUnit, 0), VFXAssets.Textures.Ptc_BlackFlashBolt, 4, {
		Name = "ConquerorBlackFlash",
		Color = Color3.new(1, 1, 1),
		Size = NumberSequence.new(3.6 * scaleUnit, 0.4 * scaleUnit),
		Speed = NumberRange.new(4 * scaleUnit, 14 * scaleUnit),
		Lifetime = NumberRange.new(0.16, 0.28),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.34,
	})
end

-- ============================================================================
-- 1. OP_Kaido — Destroyer of Death: Thunder Bagua (Duration = 3.50s)
-- ============================================================================
local KAIDO_DURATION = 3.50

local KAIDO_COIL_START = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.26, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(-8, -36, 0),
	Neck = Vector3.new(12, 34, 0),
	LeftShoulder = Vector3.new(20, -34, 10),
	LeftElbow = Vector3.new(52, 0, -18),
	RightShoulder = Vector3.new(-18, 0, 28),
	RightElbow = Vector3.new(38, 0, -10),
	LeftHip = Vector3.new(26, 14, -18),
	LeftKnee = Vector3.new(-36, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 4),
	RightHip = Vector3.new(20, -16, 20),
	RightKnee = Vector3.new(-36, 0, 0),
	RightAnkle = Vector3.new(12, 0, -4),
})

local KAIDO_BRUTE_COIL_MID = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.32, 0),
	Root = Vector3.new(-5, 0, 0),
	Waist = Vector3.new(-9, -46, 0),
	Neck = Vector3.new(14, 43, 0),
	LeftShoulder = Vector3.new(24, -42, 15),
	LeftElbow = Vector3.new(58, 0, -21),
	LeftWrist = Vector3.new(6, 14, 0),
	RightShoulder = Vector3.new(-24, 0, 34),
	RightElbow = Vector3.new(42, 0, -12),
	RightWrist = Vector3.new(-10, -14, 0),
	LeftHip = Vector3.new(30, 15, -19),
	LeftKnee = Vector3.new(-40, 0, 0),
	LeftAnkle = Vector3.new(13, 0, 4),
	RightHip = Vector3.new(22, -17, 21),
	RightKnee = Vector3.new(-40, 0, 0),
	RightAnkle = Vector3.new(13, 0, -4),
})

local KAIDO_BRUTE_COIL = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.36, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-10, -52, 0),
	Neck = Vector3.new(16, 48, 0),
	LeftShoulder = Vector3.new(26, -48, 18),
	LeftElbow = Vector3.new(64, 0, -24),
	LeftWrist = Vector3.new(8, 18, 0),
	RightShoulder = Vector3.new(-28, 0, 38),
	RightElbow = Vector3.new(46, 0, -14),
	RightWrist = Vector3.new(-12, -16, 0),
	LeftHip = Vector3.new(32, 16, -20),
	LeftKnee = Vector3.new(-44, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 4),
	RightHip = Vector3.new(24, -18, 22),
	RightKnee = Vector3.new(-44, 0, 0),
	RightAnkle = Vector3.new(14, 0, -4),
})

local KAIDO_BLITZ_LAUNCH = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.34, 0),
	Root = Vector3.new(-16, 0, 0),
	Waist = Vector3.new(-12, -55, 0),
	Neck = Vector3.new(24, 51, 0),
	LeftShoulder = Vector3.new(25, -52, 22),
	LeftElbow = Vector3.new(68, 0, -24),
	RightShoulder = Vector3.new(-36, -10, 44),
	RightElbow = Vector3.new(48, 0, -14),
	LeftHip = Vector3.new(40, 10, -14),
	LeftKnee = Vector3.new(-48, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-30, -10, 14),
	RightKnee = Vector3.new(-24, 0, 0),
	RightAnkle = Vector3.new(16, 0, 0),
})

local KAIDO_BLITZ_APEX = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.32, 0),
	Root = Vector3.new(-12, 0, 0),
	Waist = Vector3.new(-14, -52, 0),
	Neck = Vector3.new(22, 48, 0),
	LeftShoulder = Vector3.new(28, -46, 18),
	LeftElbow = Vector3.new(62, 0, -20),
	RightShoulder = Vector3.new(-30, -4, 42),
	RightElbow = Vector3.new(44, 0, -12),
	LeftHip = Vector3.new(34, 12, -16),
	LeftKnee = Vector3.new(-44, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 2),
	RightHip = Vector3.new(-22, -12, 16),
	RightKnee = Vector3.new(-28, 0, 0),
	RightAnkle = Vector3.new(14, 0, -2),
})

local KAIDO_SWING_IMPACT = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.34, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-18, 62, 0),
	Neck = Vector3.new(16, -54, 0),
	LeftShoulder = Vector3.new(68, 22, -52),
	LeftElbow = Vector3.new(34, 0, 0),
	LeftWrist = Vector3.new(-12, 0, 0),
	RightShoulder = Vector3.new(76, 38, 42),
	RightElbow = Vector3.new(28, 0, 0),
	RightWrist = Vector3.new(-16, 0, 0),
	LeftHip = Vector3.new(30, 16, -18),
	LeftKnee = Vector3.new(-40, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 4),
	RightHip = Vector3.new(-18, -16, 18),
	RightKnee = Vector3.new(-32, 0, 0),
	RightAnkle = Vector3.new(14, 0, -4),
})

local KAIDO_FOLLOW_THROUGH = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.26, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(-10, 44, 0),
	Neck = Vector3.new(12, -38, 0),
	LeftShoulder = Vector3.new(52, 18, -58),
	LeftElbow = Vector3.new(38, 0, 0),
	RightShoulder = Vector3.new(64, 46, 26),
	RightElbow = Vector3.new(42, 0, 0),
	LeftHip = Vector3.new(24, 14, -16),
	LeftKnee = Vector3.new(-34, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-14, -14, 16),
	RightKnee = Vector3.new(-26, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local KAIDO_CLUB_SHOULDER = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.06, 0),
	Root = Vector3.new(2, -10, 0),
	Waist = Vector3.new(6, 12, 0),
	Neck = Vector3.new(-6, -8, 0),
	LeftShoulder = Vector3.new(-8, 0, -24),
	LeftElbow = Vector3.new(22, 0, 0),
	RightShoulder = Vector3.new(58, -10, 32),
	RightElbow = Vector3.new(108, 0, 0),
	RightWrist = Vector3.new(14, 0, -10),
	LeftHip = Vector3.new(12, 10, -10),
	LeftKnee = Vector3.new(-16, 0, 0),
	LeftAnkle = Vector3.new(4, 0, 0),
	RightHip = Vector3.new(-8, -10, 10),
	RightKnee = Vector3.new(-12, 0, 0),
	RightAnkle = Vector3.new(4, 0, 0),
})

local KAIDO_CLUB_RELAX = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.04, 0),
	Root = Vector3.new(1, -6, 0),
	Waist = Vector3.new(3, 6, 0),
	Neck = Vector3.new(-3, -4, 0),
	LeftShoulder = Vector3.new(-6, 0, -16),
	LeftElbow = Vector3.new(18, 0, 0),
	RightShoulder = Vector3.new(50, -6, 26),
	RightElbow = Vector3.new(96, 0, 0),
	RightWrist = Vector3.new(10, 0, -6),
	LeftHip = Vector3.new(8, 6, -6),
	LeftKnee = Vector3.new(-10, 0, 0),
	RightHip = Vector3.new(-6, -6, 6),
	RightKnee = Vector3.new(-8, 0, 0),
})

local KAIDO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = KAIDO_COIL_START, HoverY = 0, LungeZ = 0.40 },
	{ Time = 0.45, Pose = KAIDO_BRUTE_COIL_MID, HoverY = 0, LungeZ = 0.78 },
	{ Time = 1.02, Pose = KAIDO_BRUTE_COIL, HoverY = 0, LungeZ = 1.00 },
	{ Time = 1.20, Pose = KAIDO_BLITZ_LAUNCH, HoverY = 0.22, LungeZ = -2.10 },
	{ Time = 1.38, Pose = KAIDO_BLITZ_APEX, HoverY = 0, LungeZ = -5.20 },
	{ Time = 1.65, Pose = KAIDO_SWING_IMPACT, HoverY = 0, LungeZ = -5.40 },
	{ Time = 2.15, Pose = KAIDO_FOLLOW_THROUGH, HoverY = 0, LungeZ = -3.60 },
	{ Time = 2.55, Pose = KAIDO_CLUB_SHOULDER, HoverY = 0, LungeZ = -1.20 },
	{ Time = 3.12, Pose = KAIDO_CLUB_SHOULDER, HoverY = 0, LungeZ = 0 },
	{ Time = 3.50, Pose = KAIDO_CLUB_RELAX, HoverY = 0, LungeZ = 0 },
}

local function computeKaidoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local pose, hoverY, lungeZ = evaluateScaledTimeline(KAIDO_KEYFRAMES, KAIDO_DURATION, t, safeDur, rigScale)

	local liveW = entryExitEnvelope(t, safeDur)
	if liveW > 0.001 then
		local ratio = safeDur / KAIDO_DURATION
		local tc = t / ratio
		local hakiPulse = math.sin(t * 22) * (if tc < 1.05 then 1.6 else 0.7) * liveW
		local breath = math.sin(t * 5.2) * 1.4 * liveW
		addOsc(pose, "Waist", breath, hakiPulse * 0.45, 0)
		addOsc(pose, "Neck", -breath * 0.6, -hakiPulse * 0.3, 0)
		addOsc(pose, "RightShoulder", hakiPulse * 0.8, 0, breath * 0.9)
		addOsc(pose, "LeftShoulder", -hakiPulse * 0.6, 0, -breath * 0.8)
	end

	return pose, hoverY, lungeZ
end

local function playKaidoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "OP_Kaido_ThunderBaguaVFX", KAIDO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local impactGround, aimDir = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 18 * scaleUnit, 58)

	local hakiPurple = Color3.fromRGB(175, 38, 255)
	local hakiViolet = Color3.fromRGB(220, 145, 255)
	local hakiBlack = Color3.fromRGB(28, 6, 68)
	local hakiCrimson = Color3.fromRGB(240, 18, 42)

	-- Phase 1: Coiled club Haki charge + Purple Storm Aura + thundercloud (0.10-1.08s)
	local stormAuraSpawned = false
	local stormAuraCleaned = false
	local stormCloudMesh: BasePart? = nil
	local stormCloudHighlight: Highlight? = nil
	local stormAuraPlanes: { { Top: Part, Bot: Part, Beam: Beam, AngleRad: number } } = {}
	local chargeSpawned = false
	local chargeCleaned = false
	local clubAnchor: Part? = nil
	local clubLight: PointLight? = nil
	local clubFireEm: ParticleEmitter? = nil
	local clubSparkEm: ParticleEmitter? = nil
	local kaidoHighlight: Highlight? = nil
	local clubArcs: { OrbitBeamItem } = {}
	local nextChargeBolt = 0.22

	-- Phase 2: Hyper-speed blitz streak (1.04-1.42s)
	local blitzSpawned = false
	local blitzCleaned = false
	local blitzStartPos = initRig.RootPos
	local blitzDir = aimDir
	local blitzSpeedAnchor: Part? = nil
	local blitzSpeedEm: ParticleEmitter? = nil
	local blitzTrailStart: Part? = nil
	local blitzTrailEnd: Part? = nil
	local blitzPurpleBeam: Beam? = nil
	local blitzBlackBeam: Beam? = nil

	-- Phase 3: Colossal 42-stud Thunder Bagua slash & Conqueror lightning storm (1.44-2.55s)
	local impactSpawned = false
	local impactCleaned = false
	local slashTriggered = false
	local chainDetCardFired = false
	local impactLight: PointLight? = nil
	local boltIndex = 0
	local nextBoltClock = 1.46
	local slashOriginCenter = impactGround

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local stormFloor = resolveFloor(ctx, rig.RootPos)

		-- 0.10-1.08s: Vertical Detail_Kaido_PurpleStormAura cylinder + sculpted Mesh_ThunderCloud storm cap
		if elapsed >= 0.10 and elapsed <= 1.08 then
			if not stormAuraSpawned then
				stormAuraSpawned = true
				for _, deg in ipairs({ 0, 45, 90, 135 }) do
					local ang = math.rad(deg)
					local rotCF = CFrame.Angles(0, ang, 0)
					local botP = VFXToolkit.MakeSafePart(
						folder,
						"KaidoStormAuraBot_" .. tostring(deg),
						Enum.PartType.Block,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(rig.RootPos.X, stormFloor + 0.3 * scaleUnit, rig.RootPos.Z) * rotCF,
						hakiPurple,
						Enum.Material.SmoothPlastic,
						1
					)
					local topP = VFXToolkit.MakeSafePart(
						folder,
						"KaidoStormAuraTop_" .. tostring(deg),
						Enum.PartType.Block,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(rig.RootPos.X, stormFloor + 18 * scaleUnit, rig.RootPos.Z) * rotCF,
						hakiPurple,
						Enum.Material.SmoothPlastic,
						1
					)
					local a0 = Instance.new("Attachment")
					a0.Parent = botP
					local a1 = Instance.new("Attachment")
					a1.Parent = topP
					local bm = session.TrackBeam(makeSafeBeam(
						botP,
						a0,
						a1,
						VFXAssets.Textures.Detail_Kaido_PurpleStormAura,
						ColorSequence.new(hakiViolet, hakiPurple),
						15 * scaleUnit,
						11 * scaleUnit,
						0.78,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.14),
							NumberSequenceKeypoint.new(0.75, 0.22),
							NumberSequenceKeypoint.new(1, 0.92),
						}),
						false,
						4.0
					))
					bm.FaceCamera = false
					bm.TextureLength = 8
					bm.TextureSpeed = 4.6
					table.insert(stormAuraPlanes, {
						Top = topP,
						Bot = botP,
						Beam = bm,
						AngleRad = ang,
					})
				end

				local cloudMesh = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ThunderCloud",
					Vector3.new(11, 8.3, 17) * scaleUnit,
					CFrame.new(rig.RootPos.X, stormFloor + 14.5 * scaleUnit, rig.RootPos.Z),
					hakiBlack,
					Enum.Material.SmoothPlastic,
					0.08
				)
				stormCloudMesh = cloudMesh
				stormCloudHighlight = session.TrackHighlight(makeSafeHighlight(cloudMesh, hakiPurple, 0.88, hakiViolet, 0.22))
			end

			for _, item in ipairs(stormAuraPlanes) do
				local spinCF = CFrame.Angles(0, item.AngleRad + elapsed * 1.4, 0)
				if item.Bot.Parent then
					item.Bot.CFrame = CFrame.new(rig.RootPos.X, stormFloor + 0.3 * scaleUnit, rig.RootPos.Z) * spinCF
				end
				if item.Top.Parent then
					item.Top.CFrame = CFrame.new(rig.RootPos.X, stormFloor + 18 * scaleUnit, rig.RootPos.Z) * spinCF
				end
			end
			if stormCloudMesh and stormCloudMesh.Parent then
				stormCloudMesh.CFrame = CFrame.new(rig.RootPos.X, stormFloor + 14.5 * scaleUnit, rig.RootPos.Z)
					* CFrame.Angles(0, elapsed * 0.45, 0)
			end
		elseif stormAuraSpawned and not stormAuraCleaned then
			stormAuraCleaned = true
			for _, item in ipairs(stormAuraPlanes) do
				if item.Beam.Parent then
					item.Beam.Enabled = false
				end
			end
			fadeAndDestroyHighlight(stormCloudHighlight, 0.18)
			stormCloudHighlight = nil
			if stormCloudMesh and stormCloudMesh.Parent then
				TweenService:Create(stormCloudMesh, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 1,
				}):Play()
			end
		end

		-- 0.15-1.05s: Conqueror Haki club charge & dark violet Highlight
		if elapsed >= 0.15 and elapsed <= 1.05 then
			if not chargeSpawned then
				chargeSpawned = true
				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"KaidoClubChargeAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.25, 0.25, 0.25),
					CFrame.new(rHandPos),
					hakiPurple,
					Enum.Material.SmoothPlastic,
					1
				)
				clubAnchor = anchor
				clubLight = session.TrackLight(makeSafePointLight(anchor, hakiPurple, 18 * scaleUnit, 1.45))
				clubFireEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_CursedAuraFlame,
					ColorSequence.new(hakiViolet, hakiPurple),
					NumberSequence.new(2.0 * scaleUnit, 0.2 * scaleUnit),
					28,
					NumberRange.new(2 * scaleUnit, 6 * scaleUnit),
					NumberRange.new(0.22, 0.40),
					0.78,
					nil,
					nil,
					3.8
				))
				clubSparkEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(Color3.new(1, 1, 1)),
					NumberSequence.new(2.2 * scaleUnit, 0.3 * scaleUnit),
					14,
					NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
					NumberRange.new(0.14, 0.26),
					0.34
				))
				clubArcs = createOrbitArcs(folder, session, 6, hakiViolet, hakiPurple, 0.42 * scaleUnit, 2.4 * scaleUnit, 2.6 * scaleUnit, 2)

				local unitModel = ctx.UnitModel
				if unitModel and unitModel.Parent then
					kaidoHighlight = session.TrackHighlight(makeSafeHighlight(unitModel, hakiPurple, 0.88, hakiViolet, 0.24))
				end
			end

			if clubAnchor and clubAnchor.Parent then
				clubAnchor.CFrame = CFrame.new(rHandPos)
			end
			if clubLight then
				local ramp = VFXToolkit.SubProgress(elapsed, 0.15, 0.95)
				clubLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, (0.75 + 0.75 * ramp))
			end
			updateOrbitArcs(clubArcs, rHandPos, elapsed, 11.5, rig.FlatFwd, true)

			if elapsed >= nextChargeBolt then
				nextChargeBolt = elapsed + 0.19
				local off = Vector3.new((math.random() - 0.5) * 4.5, (math.random() - 0.5) * 3.5, (math.random() - 0.5) * 4.5) * scaleUnit
				triggerConquerorBolt(folder, rHandPos, rHandPos + off, hakiPurple, hakiViolet, scaleUnit, 0.52 * scaleUnit, 1.3 * scaleUnit, 0.18)
			end
		elseif chargeSpawned and not chargeCleaned then
			chargeCleaned = true
			if clubFireEm then
				clubFireEm.Enabled = false
			end
			if clubSparkEm then
				clubSparkEm.Enabled = false
			end
			if clubLight then
				clubLight.Brightness = 0
			end
			updateOrbitArcs(clubArcs, rHandPos, elapsed, 11.5, rig.FlatFwd, false)
			fadeAndDestroyHighlight(kaidoHighlight, 0.18)
			kaidoHighlight = nil
		end

		-- 1.04-1.42s: Hyper-speed blitz streak & jagged lightning trail
		if elapsed >= 1.04 and elapsed <= 1.42 then
			if not blitzSpawned then
				blitzSpawned = true
				blitzStartPos = rig.RootPos
				local flatDelta = Vector3.new(impactGround.X - rig.RootPos.X, 0, impactGround.Z - rig.RootPos.Z)
				blitzDir = if flatDelta.Magnitude > 0.5 and flatDelta.Unit:Dot(initRig.FlatFwd) > 0.1
					then flatDelta.Unit
					else initRig.FlatFwd

				local speedAnchor = VFXToolkit.MakeSafePart(
					folder,
					"KaidoBlitzSpeedLines",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					safeLookAt(rig.RootPos, -blitzDir, -blitzDir) * CFrame.Angles(math.rad(-90), 0, 0),
					hakiViolet,
					Enum.Material.SmoothPlastic,
					1
				)
				blitzSpeedAnchor = speedAnchor
				blitzSpeedEm = session.TrackEmitter(makeContinuousEmitter(
					speedAnchor,
					VFXAssets.Textures.Ptc_SpeedLines,
					ColorSequence.new(hakiViolet, hakiPurple),
					NumberSequence.new(2.8 * scaleUnit, 0.4 * scaleUnit),
					44,
					NumberRange.new(22 * scaleUnit, 42 * scaleUnit),
					NumberRange.new(0.14, 0.26),
					0.62,
					Vector2.new(22, 22),
					Enum.ParticleOrientation.VelocityParallel
				))

				local tStart = VFXToolkit.MakeSafePart(
					folder,
					"KaidoBlitzTrailStart",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					safeLookAt(blitzStartPos, blitzDir, blitzDir),
					hakiPurple,
					Enum.Material.SmoothPlastic,
					1
				)
				local tEnd = VFXToolkit.MakeSafePart(
					folder,
					"KaidoBlitzTrailEnd",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					safeLookAt(rig.RootPos, blitzDir, blitzDir),
					hakiPurple,
					Enum.Material.SmoothPlastic,
					1
				)
				blitzTrailStart = tStart
				blitzTrailEnd = tEnd
				local a0 = Instance.new("Attachment")
				a0.Parent = tStart
				local a1 = Instance.new("Attachment")
				a1.Parent = tEnd

				local pb = session.TrackBeam(makeSafeBeam(
					tStart,
					a0,
					a1,
					VFXAssets.Textures.Beam_LightningJagged,
					ColorSequence.new(hakiViolet, hakiPurple),
					2.4 * scaleUnit,
					3.6 * scaleUnit,
					0.64,
					NumberSequence.new(0.14),
					false
				))
				pb.TextureMode = Enum.TextureMode.Stretch
				pb.TextureLength = 1
				blitzPurpleBeam = pb

				local bb = session.TrackBeam(makeSafeBeam(
					tStart,
					a0,
					a1,
					VFXAssets.Textures.Beam_BlackLightningCore,
					ColorSequence.new(Color3.new(1, 1, 1)),
					1.6 * scaleUnit,
					2.4 * scaleUnit,
					0,
					NumberSequence.new(0.08),
					true
				))
				bb.TextureMode = Enum.TextureMode.Stretch
				bb.TextureLength = 1
				blitzBlackBeam = bb

				emitOrientedBurst(
					folder,
					blitzStartPos + Vector3.new(0, 0.8 * scaleUnit, 0),
					-blitzDir,
					blitzDir,
					VFXAssets.Textures.Ptc_SpeedLines,
					14,
					{
						Name = "KaidoBlitzLaunchBurst",
						Color = ColorSequence.new(hakiViolet, hakiPurple),
						Size = NumberSequence.new(3.2 * scaleUnit, 0.5 * scaleUnit),
						Speed = NumberRange.new(26 * scaleUnit, 48 * scaleUnit),
						Lifetime = NumberRange.new(0.18, 0.30),
						SpreadAngle = Vector2.new(28, 28),
						LightEmission = 0.80,
						Brightness = 4.0,
						Orientation = Enum.ParticleOrientation.VelocityParallel,
					}
				)
			end

			if blitzSpeedAnchor and blitzSpeedAnchor.Parent then
				blitzSpeedAnchor.CFrame = safeLookAt(rig.RootPos - blitzDir * (1.2 * scaleUnit), -blitzDir, -blitzDir)
					* CFrame.Angles(math.rad(-90), 0, 0)
			end
			if blitzTrailStart and blitzTrailStart.Parent then
				blitzTrailStart.CFrame = safeLookAt(blitzStartPos, blitzDir, blitzDir)
			end
			if blitzTrailEnd and blitzTrailEnd.Parent then
				blitzTrailEnd.CFrame = safeLookAt(rig.RootPos, blitzDir, blitzDir)
			end
			if blitzPurpleBeam and blitzPurpleBeam.Parent then
				blitzPurpleBeam.CurveSize0 = math.sin(elapsed * 26) * (1.8 * scaleUnit)
				blitzPurpleBeam.CurveSize1 = -blitzPurpleBeam.CurveSize0
			end
		elseif blitzSpawned and not blitzCleaned then
			blitzCleaned = true
			if blitzSpeedEm then
				blitzSpeedEm.Enabled = false
			end
			if blitzPurpleBeam then
				blitzPurpleBeam.Enabled = false
			end
			if blitzBlackBeam then
				blitzBlackBeam.Enabled = false
			end
		end

		-- 1.44-2.55s: Colossal 42-stud purple-black Mesh_SlashWaveWide + Haki shockwaves + 8 lightning strikes
		if elapsed >= 1.44 and elapsed <= 2.55 then
			if not impactSpawned then
				impactSpawned = true
			end

			if not slashTriggered then
				slashTriggered = true
				local liveFloor = resolveFloor(ctx, rig.RootPos)
				local sweepDir = blitzDir
				local slashPos = Vector3.new(rig.RootPos.X, liveFloor + 3.0 * scaleUnit, rig.RootPos.Z) + sweepDir * (2.2 * scaleUnit)
				slashOriginCenter = Vector3.new(slashPos.X, liveFloor, slashPos.Z) + sweepDir * (10 * scaleUnit)

				spawnHorizontalSlashWave(
					folder,
					session,
					slashPos,
					sweepDir,
					scaleUnit,
					{
						{
							Width = 42 * scaleUnit,
							Height = math.max(1.2, 2.3 * scaleUnit),
							Depth = 25 * scaleUnit,
							Color = hakiPurple,
							Material = Enum.Material.Neon,
							StartTrans = 0.16,
							ZOffset = 0,
							ScaleEndMult = 1.18,
						},
						{
							Width = 36 * scaleUnit,
							Height = math.max(0.9, 1.6 * scaleUnit),
							Depth = 21 * scaleUnit,
							Color = hakiBlack,
							Material = Enum.Material.SmoothPlastic,
							StartTrans = 0.08,
							ZOffset = 0.35 * scaleUnit,
							ScaleEndMult = 1.15,
						},
					},
					22 * scaleUnit,
					0.62,
					hakiPurple,
					hakiViolet,
					hakiViolet,
					hakiPurple
				)

				local lightPart = VFXToolkit.MakeSafePart(
					folder,
					"KaidoImpactLightCarrier",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(slashOriginCenter + Vector3.new(0, 2.4 * scaleUnit, 0)),
					hakiPurple,
					Enum.Material.SmoothPlastic,
					1
				)
				impactLight = session.TrackLight(makeSafePointLight(lightPart, hakiPurple, 32 * scaleUnit, 1.55))

				-- Expanding Ptc_HakiWaveRing shockwaves & Mesh_ShockRing
				for rIdx = 1, 3 do
					local ringDia = (12 + rIdx * 6) * scaleUnit
					VFXToolkit.SpawnVFXMesh(
						folder,
						"Mesh_ShockRing",
						Vector3.new(ringDia * 0.4, 0.35 * scaleUnit, ringDia * 0.4),
						CFrame.new(slashOriginCenter + Vector3.new(0, (0.4 + rIdx * 1.1) * scaleUnit, 0)),
						if rIdx == 2 then hakiViolet else hakiPurple,
						Enum.Material.Neon,
						0.22,
						0.52 + rIdx * 0.08,
						{
							Size = Vector3.new(ringDia * 2.2, 0.16 * scaleUnit, ringDia * 2.2),
							Transparency = 1,
						}
					)

					VFXToolkit.EmitSpriteBurst(folder, slashOriginCenter + Vector3.new(0, rIdx * 1.3 * scaleUnit, 0), VFXAssets.Textures.Ptc_HakiWaveRing, 5, {
						Name = "KaidoHakiWaveRing_" .. tostring(rIdx),
						Color = ColorSequence.new(hakiViolet, hakiPurple),
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 4 * scaleUnit),
							NumberSequenceKeypoint.new(0.6, (14 + rIdx * 5) * scaleUnit),
							NumberSequenceKeypoint.new(1, (22 + rIdx * 6) * scaleUnit),
						}),
						Speed = NumberRange.new(2 * scaleUnit, 7 * scaleUnit),
						Lifetime = NumberRange.new(0.32, 0.56),
						SpreadAngle = Vector2.new(180, 180),
						LightEmission = 0.78,
						Brightness = 3.8,
						EmitDelay = (rIdx - 1) * 0.06,
					})
				end

				VFXToolkit.SpawnSakugaHitFlash(folder, slashOriginCenter + Vector3.new(0, 3.2 * scaleUnit, 0), hakiViolet, 2.5 * scaleUnit)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					safeLookAt(slashPos + sweepDir * (5 * scaleUnit), sweepDir, aimDir) * CFrame.Angles(math.rad(-74), 0, 0),
					VFXAssets.Textures.Detail_Kaido_KanaboSwingArc,
					38 * scaleUnit,
					20 * scaleUnit,
					{
						Name = "KaidoKanaboSwingArcCard",
						Color = hakiPurple,
						DeepRimColor = hakiCrimson,
						Brightness = 4.2,
						StartScale = 0.72,
						EndScale = 1.24,
						TravelOffset = sweepDir * (14 * scaleUnit),
						LifeSec = 0.90,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnAnimeDetonation(folder, slashOriginCenter, {
					Radius = 19 * scaleUnit,
					PrimaryColor = hakiPurple,
					SecondaryColor = hakiCrimson,
					LifeSec = 1.35,
					RockCount = 11,
					LightningCount = 8,
					PlumeHeight = 36 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, slashOriginCenter + Vector3.new(0, 3.8 * scaleUnit, 0), VFXAssets.Textures.Canon_KaidoBaguaLightning, 6, {
					Name = "KaidoBaguaCanonBurst",
					Color = ColorSequence.new(hakiViolet, hakiPurple),
					Size = NumberSequence.new(9.5 * scaleUnit, 16.5 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.50),
					SpreadAngle = Vector2.new(140, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
				VFXToolkit.EmitSpriteBurst(folder, slashOriginCenter + Vector3.new(0, 3.2 * scaleUnit, 0), VFXAssets.Textures.Canon_ConquerorHakiCross, 5, {
					Name = "KaidoConquerorCrossBurst",
					Color = ColorSequence.new(hakiCrimson, hakiPurple),
					Size = NumberSequence.new(8.8 * scaleUnit, 15.0 * scaleUnit),
					Speed = NumberRange.new(3 * scaleUnit, 10 * scaleUnit),
					Lifetime = NumberRange.new(0.26, 0.46),
					SpreadAngle = Vector2.new(135, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
			end

			if not chainDetCardFired and elapsed >= 1.92 then
				chainDetCardFired = true
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.new(slashOriginCenter + Vector3.new(0, 14 * scaleUnit, 0)),
					VFXAssets.Textures.Detail_Kaido_ChainLightningDetonation,
					26 * scaleUnit,
					34 * scaleUnit,
					{
						Name = "KaidoChainLightningDetonationCard",
						Color = hakiViolet,
						DeepRimColor = hakiCrimson,
						CrossPlanes = true,
						Brightness = 4.2,
						StartScale = 0.76,
						EndScale = 1.20,
						SpinDegPerSec = 42,
						LifeSec = 1.10,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnAnimeDetonation(folder, slashOriginCenter, {
					Radius = 21 * scaleUnit,
					PrimaryColor = hakiPurple,
					SecondaryColor = hakiCrimson,
					LifeSec = 0.95,
					RockCount = 8,
					LightningCount = 6,
					PlumeHeight = 38 * scaleUnit,
				})
			end

			if boltIndex < 8 and elapsed >= nextBoltClock then
				boltIndex += 1
				nextBoltClock = elapsed + 0.085
				local ang = (boltIndex / 8) * math.pi * 2 + (math.random() - 0.5) * 0.4
				local rDist = (5 + math.random() * 14) * scaleUnit
				local groundHit = slashOriginCenter + Vector3.new(math.cos(ang) * rDist, 0, math.sin(ang) * rDist)
				local groundHitY = resolveFloor(ctx, groundHit)
				local endPt = Vector3.new(groundHit.X, groundHitY + 0.3 * scaleUnit, groundHit.Z)
				local startPt = endPt + Vector3.new((math.random() - 0.5) * 8 * scaleUnit, (18 + math.random() * 12) * scaleUnit, (math.random() - 0.5) * 8 * scaleUnit)
				local boltCoreCol = if boltIndex % 2 == 0 then hakiCrimson else hakiViolet
				triggerConquerorBolt(folder, startPt, endPt, hakiPurple, boltCoreCol, scaleUnit, 1.15 * scaleUnit, 2.2 * scaleUnit, 0.24)
			end

			if impactLight then
				local fadeU = VFXToolkit.SubProgress(elapsed, 1.55, 2.45)
				impactLight.Brightness = 1.55 * (1 - fadeU)
			end
		elseif impactSpawned and not impactCleaned then
			impactCleaned = true
			if impactLight then
				impactLight.Brightness = 0
			end
		end
	end)
end

-- ============================================================================
-- 2. OP_Kaido_Evo — Flame Dragon: Rising Bagua (Duration = 3.80s)
-- ============================================================================
local KAIDO_EVO_DURATION = 3.80

local KAIDO_EVO_CROUCH = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.30, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-10, 0, 0),
	Neck = Vector3.new(12, 0, 0),
	LeftShoulder = Vector3.new(16, 0, -28),
	LeftElbow = Vector3.new(38, 0, 0),
	RightShoulder = Vector3.new(16, 0, 28),
	RightElbow = Vector3.new(38, 0, 0),
	LeftHip = Vector3.new(26, 8, -14),
	LeftKnee = Vector3.new(-38, 0, 0),
	RightHip = Vector3.new(22, -8, 14),
	RightKnee = Vector3.new(-36, 0, 0),
})

local KAIDO_EVO_ASCEND_MID = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.08, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(12, 0, 0),
	Neck = Vector3.new(12, 0, 0),
	LeftShoulder = Vector3.new(10, 0, -58),
	LeftElbow = Vector3.new(26, 0, 0),
	RightShoulder = Vector3.new(10, 0, 58),
	RightElbow = Vector3.new(26, 0, 0),
	LeftHip = Vector3.new(-8, 6, -12),
	LeftKnee = Vector3.new(-18, 0, 0),
	RightHip = Vector3.new(-8, -6, 12),
	RightKnee = Vector3.new(-18, 0, 0),
})

local KAIDO_EVO_ASCEND_APEX = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0, 0),
	Root = Vector3.new(6, 0, 0),
	Waist = Vector3.new(22, 0, 0),
	Neck = Vector3.new(18, 0, 0),
	LeftShoulder = Vector3.new(12, 0, -84),
	LeftElbow = Vector3.new(22, 0, 0),
	RightShoulder = Vector3.new(12, 0, 84),
	RightElbow = Vector3.new(22, 0, 0),
	LeftHip = Vector3.new(-12, 8, -14),
	LeftKnee = Vector3.new(-16, 0, 0),
	RightHip = Vector3.new(-12, -8, 14),
	RightKnee = Vector3.new(-16, 0, 0),
})

local KAIDO_EVO_LOCKON_LEAN = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.14, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-22, 0, 0),
	Neck = Vector3.new(16, 0, 0),
	LeftShoulder = Vector3.new(-20, 0, -68),
	LeftElbow = Vector3.new(34, 0, 0),
	RightShoulder = Vector3.new(-20, 0, 68),
	RightElbow = Vector3.new(34, 0, 0),
	LeftHip = Vector3.new(28, 6, -10),
	LeftKnee = Vector3.new(-44, 0, 0),
	RightHip = Vector3.new(22, -6, 10),
	RightKnee = Vector3.new(-38, 0, 0),
})

local KAIDO_EVO_METEOR_DIVE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.18, 0),
	Root = Vector3.new(-20, 0, 0),
	Waist = Vector3.new(-18, -22, 0),
	Neck = Vector3.new(22, 18, 0),
	LeftShoulder = Vector3.new(-32, 16, -34),
	LeftElbow = Vector3.new(34, 0, 0),
	RightShoulder = Vector3.new(128, -12, 26),
	RightElbow = Vector3.new(22, 0, 0),
	LeftHip = Vector3.new(-16, 4, -8),
	LeftKnee = Vector3.new(-18, 0, 0),
	RightHip = Vector3.new(14, -4, 8),
	RightKnee = Vector3.new(-32, 0, 0),
})

local KAIDO_EVO_METEOR_STRIKE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.24, 0),
	Root = Vector3.new(-14, 0, 0),
	Waist = Vector3.new(-20, 8, 0),
	Neck = Vector3.new(20, -6, 0),
	LeftShoulder = Vector3.new(-24, 14, -42),
	LeftElbow = Vector3.new(38, 0, 0),
	RightShoulder = Vector3.new(96, 12, 24),
	RightElbow = Vector3.new(28, 0, 0),
	LeftHip = Vector3.new(24, 10, -14),
	LeftKnee = Vector3.new(-36, 0, 0),
	RightHip = Vector3.new(18, -10, 14),
	RightKnee = Vector3.new(-34, 0, 0),
})

local KAIDO_EVO_CRATER_SLAM = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.46, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-18, 22, 0),
	Neck = Vector3.new(20, -18, 0),
	LeftShoulder = Vector3.new(-18, 12, -52),
	LeftElbow = Vector3.new(42, 0, 0),
	RightShoulder = Vector3.new(58, 22, 26),
	RightElbow = Vector3.new(36, 0, 0),
	LeftHip = Vector3.new(38, 16, -20),
	LeftKnee = Vector3.new(-54, 0, 0),
	LeftAnkle = Vector3.new(16, 0, 0),
	RightHip = Vector3.new(28, -16, 20),
	RightKnee = Vector3.new(-50, 0, 0),
	RightAnkle = Vector3.new(16, 0, 0),
})

local KAIDO_EVO_RISE_STANCE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.10, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(6, -10, 0),
	Neck = Vector3.new(-4, 8, 0),
	LeftShoulder = Vector3.new(-6, 0, -32),
	LeftElbow = Vector3.new(26, 0, 0),
	RightShoulder = Vector3.new(24, -10, 32),
	RightElbow = Vector3.new(58, 0, 0),
	LeftHip = Vector3.new(12, 10, -12),
	LeftKnee = Vector3.new(-18, 0, 0),
	RightHip = Vector3.new(-8, -10, 12),
	RightKnee = Vector3.new(-14, 0, 0),
})

local KAIDO_EVO_SETTLE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.04, 0),
	Root = Vector3.new(1, 0, 0),
	Waist = Vector3.new(3, -4, 0),
	Neck = Vector3.new(-2, 4, 0),
	LeftShoulder = Vector3.new(-2, 0, -18),
	LeftElbow = Vector3.new(18, 0, 0),
	RightShoulder = Vector3.new(14, -6, 20),
	RightElbow = Vector3.new(34, 0, 0),
	LeftHip = Vector3.new(6, 6, -6),
	LeftKnee = Vector3.new(-10, 0, 0),
	RightHip = Vector3.new(-4, -6, 6),
	RightKnee = Vector3.new(-8, 0, 0),
})

local KAIDO_EVO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = KAIDO_EVO_CROUCH, HoverY = 0, LungeZ = 0.40 },
	{ Time = 0.42, Pose = KAIDO_EVO_ASCEND_MID, HoverY = 4.20, LungeZ = 1.35 },
	{ Time = 1.28, Pose = KAIDO_EVO_ASCEND_APEX, HoverY = 10.00, LungeZ = 2.40 },
	{ Time = 1.72, Pose = KAIDO_EVO_LOCKON_LEAN, HoverY = 10.00, LungeZ = 2.40 },
	{ Time = 2.12, Pose = KAIDO_EVO_METEOR_DIVE, HoverY = 5.20, LungeZ = -1.20 },
	{ Time = 2.52, Pose = KAIDO_EVO_METEOR_STRIKE, HoverY = 0.40, LungeZ = -4.60 },
	{ Time = 2.74, Pose = KAIDO_EVO_CRATER_SLAM, HoverY = 0, LungeZ = -4.20 },
	{ Time = 3.25, Pose = KAIDO_EVO_RISE_STANCE, HoverY = 0, LungeZ = -1.10 },
	{ Time = 3.80, Pose = KAIDO_EVO_SETTLE, HoverY = 0, LungeZ = 0 },
}

local function computeKaidoEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local pose, hoverY, lungeZ = evaluateScaledTimeline(KAIDO_EVO_KEYFRAMES, KAIDO_EVO_DURATION, t, safeDur, rigScale)

	local ratio = safeDur / KAIDO_EVO_DURATION
	local diveStart = 1.72 * ratio
	local diveEnd = 2.52 * ratio
	if t > diveStart and t < diveEnd then
		local spinAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, diveStart, diveEnd))
		local spinDeg = 360 * spinAlpha
		pose.Root = CFrame.Angles(0, math.rad(spinDeg), 0) * pose.Root
	end

	local liveW = entryExitEnvelope(t, safeDur)
	if liveW > 0.001 then
		local sway = math.sin(t * 5.8) * 1.8 * liveW
		local roarPulse = math.sin(t * 16.0) * 1.1 * liveW
		addOsc(pose, "Waist", sway * 0.7, roarPulse * 0.4, 0)
		addOsc(pose, "Neck", -sway * 0.4, -roarPulse * 0.3, 0)
		addOsc(pose, "LeftShoulder", roarPulse * 0.6, 0, -sway)
		addOsc(pose, "RightShoulder", roarPulse * 0.6, 0, sway)
	end

	return pose, hoverY, lungeZ
end

local function playKaidoEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "OP_KaidoEvo_FlameDragonVFX", KAIDO_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local impactGround, aimDir = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 19 * scaleUnit, 60)
	local startFloorY = resolveFloor(ctx, initRig.RootPos)

	local fireOrange = Color3.fromRGB(255, 95, 10)
	local lavaOrange = Color3.fromRGB(145, 18, 4)
	local fireGold = Color3.fromRGB(255, 215, 40)
	local jawGlow = Color3.fromRGB(255, 240, 165)
	local hakiPurpleInk = Color3.fromRGB(48, 12, 95)

	-- Phase 1: Molten orange-gold aura (0.15-2.55s)
	local auraSpawned = false
	local auraCleaned = false
	local auraAnchor: Part? = nil
	local auraLight: PointLight? = nil
	local auraFireEm: ParticleEmitter? = nil
	local auraHighlight: Highlight? = nil
	local auraBeams: { OrbitBeamItem } = {}

	-- Phase 2: Roaring Mesh_DragonHead (SmoothPlastic + Gold Highlight) + spiral dragon Beam + corkscrew ribbons (0.65-2.52s)
	local dragonSpawned = false
	local dragonCleaned = false
	local dragonHeadCardFired = false
	local dragonSpin = 0
	local dragonHead: BasePart? = nil
	local dragonHighlight: Highlight? = nil
	local dragonLight: PointLight? = nil
	local bodyOuter: BasePart? = nil
	local bodyInner: BasePart? = nil
	local dragonFireEm: ParticleEmitter? = nil
	local spiralBodyPlanes: { { Top: Part, Bot: Part, Beam: Beam, AngleRad: number } } = {}
	local corkscrewRibbons: { { Top: Part, Bot: Part, Beam: Beam, Phase: number, IsBlack: boolean } } = {}

	local apexDragonPos = Vector3.new(initRig.RootPos.X, startFloorY + 28 * scaleUnit, initRig.RootPos.Z) - aimDir * (3 * scaleUnit)
	local diveTargetPos = impactGround + Vector3.new(0, 1.5 * scaleUnit, 0)

	local function evalDragonPos(uDive: number): Vector3
		local basePt = apexDragonPos:Lerp(diveTargetPos, uDive)
		local spiralR = 3.2 * scaleUnit * math.sin(uDive * math.pi)
		local ang = uDive * math.pi * 2
		local flatRight = Vector3.new(-aimDir.Z, 0, aimDir.X)
		return basePt + flatRight * (math.cos(ang) * spiralR) + Vector3.new(0, math.sin(ang) * spiralR * 0.45, 0)
	end

	-- Phase 3: Cataclysmic lava detonation (2.48-3.60s)
	local detSpawned = false
	local detCleaned = false
	local eruptSpin = 0
	local eruptOuter: BasePart? = nil
	local eruptInner: BasePart? = nil
	local detLight: PointLight? = nil
	local detFireEm: ParticleEmitter? = nil
	local detSmokeEm: ParticleEmitter? = nil

	session.BindRenderStepped(function(elapsed: number, dt: number)
		local rig = sampleRigOrigin(ctx)
		local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)

		-- 0.15-2.55s: Molten orange-gold aura & Highlight
		if elapsed >= 0.15 and elapsed <= 2.55 then
			if not auraSpawned then
				auraSpawned = true
				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"KaidoEvoAuraAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.25, 0.25, 0.25),
					CFrame.new(torsoPos),
					fireOrange,
					Enum.Material.SmoothPlastic,
					1
				)
				auraAnchor = anchor
				auraLight = session.TrackLight(makeSafePointLight(anchor, fireOrange, 22 * scaleUnit, 1.45))
				auraFireEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_AnimeFireTongue,
					ColorSequence.new(fireGold, fireOrange),
					NumberSequence.new(2.2 * scaleUnit, 0.2 * scaleUnit),
					28,
					NumberRange.new(3 * scaleUnit, 8 * scaleUnit),
					NumberRange.new(0.22, 0.42),
					0.64
				))
				auraBeams = createOrbitArcs(folder, session, 6, fireGold, fireOrange, 0.65 * scaleUnit, 3.0 * scaleUnit, 4.0 * scaleUnit, nil)
				for _, bItem in ipairs(auraBeams) do
					bItem.Beam.Texture = VFXAssets.Textures.Beam_AnimeFlame
					bItem.Beam.TextureMode = Enum.TextureMode.Wrap
					bItem.Beam.TextureLength = 8
				end
				local unitModel = ctx.UnitModel
				if unitModel and unitModel.Parent then
					auraHighlight = session.TrackHighlight(makeSafeHighlight(unitModel, fireOrange, 0.88, fireGold, 0.24))
				end
			end

			if auraAnchor and auraAnchor.Parent then
				auraAnchor.CFrame = CFrame.new(torsoPos)
			end
			updateOrbitArcs(auraBeams, torsoPos, elapsed, 10.5, rig.FlatFwd, true)
			if auraLight then
				local pulse = 1.2 + 0.3 * math.sin(elapsed * 14)
				auraLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, pulse)
			end
		elseif auraSpawned and not auraCleaned then
			auraCleaned = true
			if auraFireEm then
				auraFireEm.Enabled = false
			end
			if auraLight then
				auraLight.Brightness = 0
			end
			updateOrbitArcs(auraBeams, torsoPos, elapsed, 10.5, rig.FlatFwd, false)
			fadeAndDestroyHighlight(auraHighlight, 0.20)
			auraHighlight = nil
		end

		-- 0.65-2.52s: Roaring SmoothPlastic Mesh_DragonHead (+180Y snout forward) + spiral dragon Beam + corkscrew ribbons
		if elapsed >= 0.65 and elapsed <= 2.52 then
			if not dragonSpawned then
				dragonSpawned = true
				local dHead = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_DragonHead",
					Vector3.new(11.5, 16.0, 14.5) * (0.25 * scaleUnit),
					safeLookAt(torsoPos, aimDir, aimDir) * CFrame.Angles(0, math.pi, 0),
					Color3.fromRGB(255, 95, 12),
					Enum.Material.SmoothPlastic,
					0.04
				)
				dragonHead = dHead
				dragonHighlight = session.TrackHighlight(makeSafeHighlight(dHead, fireOrange, 0.88, fireGold, 0.06))
				dragonLight = session.TrackLight(makeSafePointLight(dHead, fireOrange, 32 * scaleUnit, 1.55))
				dragonFireEm = session.TrackEmitter(makeContinuousEmitter(
					dHead,
					VFXAssets.Textures.Canon_DragonScaleFlame,
					ColorSequence.new(fireGold, lavaOrange),
					NumberSequence.new(4.8 * scaleUnit, 0.8 * scaleUnit),
					42,
					NumberRange.new(6 * scaleUnit, 16 * scaleUnit),
					NumberRange.new(0.22, 0.44),
					0.80,
					nil,
					nil,
					4.2
				))
				for _, deg in ipairs({ 0, 45, 90, 135 }) do
					local ang = math.rad(deg)
					local tailP = VFXToolkit.MakeSafePart(
						folder,
						"KaidoDragonBodyTail_" .. tostring(deg),
						Enum.PartType.Block,
						Vector3.new(0.2, 0.2, 0.2),
						safeLookAt(torsoPos, aimDir, aimDir) * CFrame.Angles(0, 0, ang),
						fireOrange,
						Enum.Material.SmoothPlastic,
						1
					)
					local headP = VFXToolkit.MakeSafePart(
						folder,
						"KaidoDragonBodyHead_" .. tostring(deg),
						Enum.PartType.Block,
						Vector3.new(0.2, 0.2, 0.2),
						safeLookAt(torsoPos + aimDir * (6 * scaleUnit), aimDir, aimDir) * CFrame.Angles(0, 0, ang),
						fireGold,
						Enum.Material.SmoothPlastic,
						1
					)
					local aT = Instance.new("Attachment")
					aT.Parent = tailP
					local aH = Instance.new("Attachment")
					aH.Parent = headP
					local bodyBm = session.TrackBeam(makeSafeBeam(
						tailP,
						aT,
						aH,
						VFXAssets.Textures.Detail_KaidoEvo_SpiralDragonBody,
						ColorSequence.new(fireGold, fireOrange),
						14 * scaleUnit,
						10 * scaleUnit,
						0.80,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.72),
							NumberSequenceKeypoint.new(0.25, 0.12),
							NumberSequenceKeypoint.new(1, 0.10),
						}),
						false,
						4.2
					))
					bodyBm.FaceCamera = false
					bodyBm.TextureLength = 10
					bodyBm.TextureSpeed = 7.5
					table.insert(spiralBodyPlanes, {
						Top = headP,
						Bot = tailP,
						Beam = bodyBm,
						AngleRad = ang,
					})
				end
				VFXToolkit.EmitSpriteBurst(folder, apexDragonPos, VFXAssets.Textures.Canon_NikaCloudRibbon, 5, {
					Name = "KaidoDragonCollarCloud",
					Color = ColorSequence.new(fireGold, fireOrange),
					Size = NumberSequence.new(9.0 * scaleUnit, 15.5 * scaleUnit),
					Speed = NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
					Lifetime = NumberRange.new(0.32, 0.56),
					SpreadAngle = Vector2.new(125, 65),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
				VFXToolkit.SpawnLightningArcs(folder, apexDragonPos + Vector3.new(-6 * scaleUnit, 0, 0), apexDragonPos + Vector3.new(6 * scaleUnit, 0, 0), {
					ArcCount = 3,
					Color = hakiPurpleInk,
					CoreColor = fireOrange,
					Width = 1.65 * scaleUnit,
					Jitter = 2.8 * scaleUnit,
					LifeSec = 0.36,
					IsBlackCore = true,
				})

				bodyOuter = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(11, 20, 11) * (0.25 * scaleUnit),
					safeLookAt(torsoPos, aimDir, aimDir) * CFrame.Angles(math.rad(-90), 0, 0),
					fireOrange,
					Enum.Material.Neon,
					0.26
				)
				bodyInner = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(7.4, 18.5, 7.4) * (0.25 * scaleUnit),
					safeLookAt(torsoPos, aimDir, aimDir) * CFrame.Angles(math.rad(-90), 0, 0),
					fireGold,
					Enum.Material.Neon,
					0.20
				)

				for rIdx = 1, 6 do
					local isBlack = rIdx > 4
					local topP = VFXToolkit.MakeSafePart(
						folder,
						"KaidoCorkscrewTop_" .. tostring(rIdx),
						Enum.PartType.Ball,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(apexDragonPos),
						fireOrange,
						Enum.Material.SmoothPlastic,
						1
					)
					local botP = VFXToolkit.MakeSafePart(
						folder,
						"KaidoCorkscrewBot_" .. tostring(rIdx),
						Enum.PartType.Ball,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(diveTargetPos),
						fireGold,
						Enum.Material.SmoothPlastic,
						1
					)
					local aT = Instance.new("Attachment")
					aT.Parent = topP
					local aB = Instance.new("Attachment")
					aB.Parent = botP
					local tex = if isBlack then VFXAssets.Textures.Beam_BlackLightningCore else VFXAssets.Textures.Beam_AnimeFlame
					local bm = session.TrackBeam(makeSafeBeam(
						topP,
						aT,
						aB,
						tex,
						ColorSequence.new(fireGold, fireOrange),
						if isBlack then 1.8 * scaleUnit else 2.6 * scaleUnit,
						if isBlack then 1.2 * scaleUnit else 1.8 * scaleUnit,
						if isBlack then 0 else 0.64,
						NumberSequence.new(if isBlack then 0.08 else 0.16),
						isBlack
					))
					if isBlack then
						bm.TextureMode = Enum.TextureMode.Stretch
						bm.TextureLength = 1
					end
					table.insert(corkscrewRibbons, {
						Top = topP,
						Bot = botP,
						Beam = bm,
						Phase = (rIdx / 6) * math.pi * 2,
						IsBlack = isBlack,
					})
				end
			end

			dragonSpin += dt * 13.5
			local growU = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.65, 1.15))
			local scaleMult = lerpNum(0.25, 1.0, growU) * scaleUnit

			local dragonPos: Vector3
			local diveDir: Vector3
			if elapsed < 1.72 then
				local ascendU = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.65, 1.38))
				local preStart = Vector3.new(initRig.RootPos.X, startFloorY + 6 * scaleUnit, initRig.RootPos.Z)
				local bobDamp = 1 - VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.48, 1.72))
				dragonPos = preStart:Lerp(apexDragonPos, ascendU) + Vector3.new(0, math.sin(elapsed * 4.5) * 0.6 * bobDamp * scaleUnit, 0)
				local leanU = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.25, 1.72))
				local roarUpDir = safeUnit(aimDir + Vector3.new(0, 0.25, 0), aimDir)
				local lockDownDir = safeUnit(diveTargetPos - dragonPos, aimDir)
				diveDir = safeUnit(roarUpDir:Lerp(lockDownDir, leanU), aimDir)
			else
				local uDive = VFXToolkit.SubProgress(elapsed, 1.72, 2.52)
				dragonPos = evalDragonPos(uDive)
				local pNext = evalDragonPos(math.min(1, uDive + 0.02))
				local pPrev = evalDragonPos(math.max(0, uDive - 0.02))
				diveDir = safeUnit(pNext - pPrev, diveTargetPos - apexDragonPos)
			end

			local dragonCF = safeLookAt(dragonPos, diveDir, aimDir) * CFrame.Angles(0, math.pi, 0)
			if dragonHead and dragonHead.Parent then
				dragonHead.Size = Vector3.new(11.5, 16.0, 14.5) * scaleMult
				dragonHead.CFrame = dragonCF
			end
			local spiralLen = 24 * scaleMult
			local spiralTailPos = dragonPos - diveDir * spiralLen
			local spiralHeadPos = dragonPos - diveDir * (2.5 * scaleMult)
			local alignCF = safeLookAt(dragonPos, diveDir, aimDir)
			for _, sb in ipairs(spiralBodyPlanes) do
				local planeRot = alignCF.Rotation * CFrame.Angles(0, 0, sb.AngleRad + dragonSpin * 0.25)
				if sb.Bot.Parent then
					sb.Bot.CFrame = CFrame.new(spiralTailPos) * planeRot
				end
				if sb.Top.Parent then
					sb.Top.CFrame = CFrame.new(spiralHeadPos) * planeRot
				end
				if sb.Beam.Parent then
					sb.Beam.Width0 = 14 * scaleMult
					sb.Beam.Width1 = 10 * scaleMult
				end
			end

			if not dragonHeadCardFired and elapsed >= 1.65 then
				dragonHeadCardFired = true
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					safeLookAt(apexDragonPos, diveTargetPos - apexDragonPos, aimDir),
					VFXAssets.Textures.Detail_KaidoEvo_FlameDragonHead,
					24 * scaleUnit,
					24 * scaleUnit,
					{
						Name = "KaidoEvoFlameDragonHeadCard",
						Color = fireOrange,
						DeepRimColor = fireGold,
						CrossPlanes = true,
						Brightness = 4.2,
						StartScale = 0.85,
						EndScale = 1.28,
						TravelOffset = diveTargetPos - apexDragonPos,
						LifeSec = 0.90,
						StartTransparency = 0.04,
					}
				)
			end

			local bodyLen = 20 * scaleMult
			local bodyPos = dragonPos - diveDir * (13.5 * scaleMult)
			local bodyCF = safeLookAt(bodyPos, diveDir, aimDir) * CFrame.Angles(math.rad(-90), 0, 0)
			if bodyOuter and bodyOuter.Parent then
				bodyOuter.Size = Vector3.new(11 * scaleMult, bodyLen, 11 * scaleMult)
				bodyOuter.CFrame = bodyCF * CFrame.Angles(0, dragonSpin, 0)
			end
			if bodyInner and bodyInner.Parent then
				bodyInner.Size = Vector3.new(7.4 * scaleMult, bodyLen * 0.92, 7.4 * scaleMult)
				bodyInner.CFrame = bodyCF * CFrame.Angles(0, -dragonSpin * 1.4, 0)
			end

			local diveSpan = VFXToolkit.SubProgress(elapsed, 1.65, 2.52)
			local topAnchorCenter = apexDragonPos:Lerp(dragonPos, clamp01(diveSpan * 0.45))
			for idx, rib in ipairs(corkscrewRibbons) do
				local topAng = dragonSpin * 0.55 + rib.Phase
				local botAng = dragonSpin * 0.55 + rib.Phase + math.pi * 1.35
				local topR = 9.5 * scaleUnit * (0.45 + 0.55 * growU)
				local botR = (11.0 * (1 - diveSpan * 0.72) + 2.2) * scaleUnit
				local tPos = topAnchorCenter + Vector3.new(math.cos(topAng) * topR, 0, math.sin(topAng) * topR)
				local bPos = diveTargetPos + Vector3.new(math.cos(botAng) * botR, 0, math.sin(botAng) * botR)
				local tanTop = Vector3.new(-math.sin(topAng), -0.6, math.cos(topAng))
				local tanBot = Vector3.new(-math.sin(botAng), -0.6, math.cos(botAng))
				if rib.Top.Parent then
					rib.Top.CFrame = safeLookAt(tPos, tanTop, aimDir)
				end
				if rib.Bot.Parent then
					rib.Bot.CFrame = safeLookAt(bPos, tanBot, aimDir)
				end
				if rib.Beam.Parent then
					local amp = (6.5 - diveSpan * 3.5) * scaleUnit
					rib.Beam.CurveSize0 = math.sin(elapsed * 8 + idx) * amp
					rib.Beam.CurveSize1 = -rib.Beam.CurveSize0
				end
			end
		elseif dragonSpawned and not dragonCleaned then
			dragonCleaned = true
			if dragonFireEm then
				dragonFireEm.Enabled = false
			end
			if dragonLight then
				dragonLight.Brightness = 0
			end
			for _, rib in ipairs(corkscrewRibbons) do
				if rib.Beam.Parent then
					rib.Beam.Enabled = false
				end
			end
			for _, sb in ipairs(spiralBodyPlanes) do
				if sb.Beam.Parent then
					sb.Beam.Enabled = false
				end
			end
			fadeAndDestroyHighlight(dragonHighlight, 0.14)
			dragonHighlight = nil
			for _, mesh in ipairs({ dragonHead, bodyOuter, bodyInner }) do
				if mesh and mesh.Parent then
					TweenService:Create(mesh, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end
		end

		-- 2.48-3.60s: Cataclysmic lava detonation (42-stud tornado + HalfDome + Scorch/Crater + CleanGroundImpact)
		if elapsed >= 2.48 and elapsed <= 3.60 then
			if not detSpawned then
				detSpawned = true
				local eOut = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(10, 12, 10) * scaleUnit,
					CFrame.new(impactGround.X, impactGround.Y + 6 * scaleUnit, impactGround.Z),
					lavaOrange,
					Enum.Material.Neon,
					0.22
				)
				local eIn = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(6.5, 10, 6.5) * scaleUnit,
					CFrame.new(impactGround.X, impactGround.Y + 5 * scaleUnit, impactGround.Z),
					fireGold,
					Enum.Material.Neon,
					0.16
				)
				eruptOuter = eOut
				eruptInner = eIn

				local lightPart = VFXToolkit.MakeSafePart(
					folder,
					"KaidoEvoDetLight",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(impactGround + Vector3.new(0, 4 * scaleUnit, 0)),
					fireOrange,
					Enum.Material.SmoothPlastic,
					1
				)
				detLight = session.TrackLight(makeSafePointLight(lightPart, fireOrange, 38 * scaleUnit, 1.62))

				detFireEm = session.TrackEmitter(makeContinuousEmitter(
					lightPart,
					VFXAssets.Textures.Ptc_AnimeFireTongue,
					ColorSequence.new(fireGold, lavaOrange),
					NumberSequence.new(5.5 * scaleUnit, 0.8 * scaleUnit),
					48,
					NumberRange.new(14 * scaleUnit, 34 * scaleUnit),
					NumberRange.new(0.32, 0.62),
					0.80,
					nil,
					nil,
					4.0
				))
				detSmokeEm = session.TrackEmitter(makeContinuousEmitter(
					lightPart,
					VFXAssets.Textures.Canon_NikaCloudRibbon,
					ColorSequence.new(fireOrange, hakiPurpleInk),
					NumberSequence.new(7.5 * scaleUnit, 13.5 * scaleUnit),
					24,
					NumberRange.new(10 * scaleUnit, 24 * scaleUnit),
					NumberRange.new(0.45, 0.82),
					0.74,
					nil,
					nil,
					3.8
				))

				VFXToolkit.SpawnSakugaHitFlash(folder, impactGround + Vector3.new(0, 4.5 * scaleUnit, 0), fireOrange, 3.0 * scaleUnit)
				VFXToolkit.SpawnDecalPlate(
					folder,
					"KaidoEvoMagmaCraterSeaPlate",
					VFXAssets.Textures.Detail_KaidoEvo_MagmaCraterSea,
					Vector3.new(impactGround.X, resolveFloor(ctx, impactGround) + 0.08, impactGround.Z),
					48 * scaleUnit,
					fireOrange,
					0.04,
					1.75,
					math.deg(math.atan2(-aimDir.X, -aimDir.Z))
				)
				VFXToolkit.SpawnAnimeDetonation(folder, impactGround, {
					Radius = 23 * scaleUnit,
					PrimaryColor = fireOrange,
					SecondaryColor = fireGold,
					LifeSec = 1.55,
					RockCount = 13,
					LightningCount = 10,
					PlumeHeight = 48 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, impactGround + Vector3.new(0, 4.2 * scaleUnit, 0), VFXAssets.Textures.Canon_DragonScaleFlame, 7, {
					Name = "KaidoEvoScaleCanon",
					Color = ColorSequence.new(fireGold, lavaOrange),
					Size = NumberSequence.new(10.5 * scaleUnit, 17.5 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 14 * scaleUnit),
					Lifetime = NumberRange.new(0.32, 0.56),
					SpreadAngle = Vector2.new(145, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
				VFXToolkit.EmitSpriteBurst(folder, impactGround + Vector3.new(0, 3.6 * scaleUnit, 0), VFXAssets.Textures.Canon_NikaCloudRibbon, 6, {
					Name = "KaidoEvoFlameCloudCanon",
					Color = ColorSequence.new(fireOrange, fireGold),
					Size = NumberSequence.new(10.0 * scaleUnit, 16.5 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
					Lifetime = NumberRange.new(0.32, 0.54),
					SpreadAngle = Vector2.new(145, 75),
					LightEmission = 0.78,
					Brightness = 4.2,
				})

				VFXToolkit.EmitSpriteBurst(folder, impactGround + Vector3.new(0, 1.5 * scaleUnit, 0), VFXAssets.Textures.Ptc_BlackFlashBolt, 8, {
					Name = "KaidoEvoConquerorBurst",
					Color = Color3.new(1, 1, 1),
					Size = NumberSequence.new(5.4 * scaleUnit, 0.6 * scaleUnit),
					Speed = NumberRange.new(8 * scaleUnit, 22 * scaleUnit),
					Lifetime = NumberRange.new(0.20, 0.36),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 0.34,
				})
			end

			eruptSpin += dt * 15.0
			local eU = VFXToolkit.SubProgress(elapsed, 2.48, 3.60)
			local riseA = easeOutCubic(VFXToolkit.SubProgress(eU, 0, 0.22))
			local fadeA = VFXToolkit.SubProgress(eU, 0.42, 1.0)
			local curH = 42 * scaleUnit * lerpNum(0.28, 1.0, riseA)
			local curW = 26 * scaleUnit * lerpNum(0.45, 1.12, riseA)

			if eruptOuter and eruptOuter.Parent then
				eruptOuter.Size = Vector3.new(curW, curH, curW)
				eruptOuter.CFrame = CFrame.new(impactGround.X, impactGround.Y + curH * 0.5, impactGround.Z)
					* CFrame.Angles(0, eruptSpin, 0)
				eruptOuter.Transparency = lerpNum(0.22, 1, fadeA)
			end
			if eruptInner and eruptInner.Parent then
				local inH = curH * 0.90
				local inW = curW * 0.62
				eruptInner.Size = Vector3.new(inW, inH, inW)
				eruptInner.CFrame = CFrame.new(impactGround.X, impactGround.Y + inH * 0.5, impactGround.Z)
					* CFrame.Angles(0, -eruptSpin * 1.35, 0)
				eruptInner.Transparency = lerpNum(0.16, 1, fadeA)
			end
			if detFireEm then
				detFireEm.Enabled = eU < 0.52
			end
			if detSmokeEm then
				detSmokeEm.Enabled = eU < 0.62
			end
			if detLight then
				detLight.Brightness = 1.62 * (1 - fadeA)
			end
		elseif detSpawned and not detCleaned then
			detCleaned = true
			if detFireEm then
				detFireEm.Enabled = false
			end
			if detSmokeEm then
				detSmokeEm.Enabled = false
			end
			if detLight then
				detLight.Brightness = 0
			end
			if eruptOuter and eruptOuter.Parent then
				eruptOuter.Transparency = 1
			end
			if eruptInner and eruptInner.Parent then
				eruptInner.Transparency = 1
			end
		end
	end)
end

-- ============================================================================
-- 3. OP_Roger_Craft — Pirate King: Supreme Kamusari (Duration = 3.80s)
-- ============================================================================
local ROGER_DURATION = 3.80

local ROGER_DRAW_STANCE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.14, 0),
	Root = Vector3.new(0, -8, 0),
	Waist = Vector3.new(-6, -24, 0),
	Neck = Vector3.new(8, 22, 0),
	LeftShoulder = Vector3.new(22, 10, -24),
	LeftElbow = Vector3.new(44, 0, 0),
	RightShoulder = Vector3.new(42, 24, 8),
	RightElbow = Vector3.new(70, 0, 0),
	LeftHip = Vector3.new(18, 10, -12),
	LeftKnee = Vector3.new(-24, 0, 0),
	RightHip = Vector3.new(-12, -10, 12),
	RightKnee = Vector3.new(-20, 0, 0),
})

local ROGER_CROWN_GATHER = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.18, 0),
	Root = Vector3.new(-2, -4, 0),
	Waist = Vector3.new(-8, -38, 0),
	Neck = Vector3.new(10, 36, 0),
	LeftShoulder = Vector3.new(34, -18, -20),
	LeftElbow = Vector3.new(66, 0, 0),
	RightShoulder = Vector3.new(50, 32, 4),
	RightElbow = Vector3.new(84, 0, 0),
	RightWrist = Vector3.new(6, -14, 0),
	LeftHip = Vector3.new(22, 12, -13),
	LeftKnee = Vector3.new(-28, 0, 0),
	RightHip = Vector3.new(-14, -12, 13),
	RightKnee = Vector3.new(-24, 0, 0),
})

local ROGER_CROWN_SURGE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.22, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(-10, -46, 0),
	Neck = Vector3.new(14, 44, 0),
	LeftShoulder = Vector3.new(42, -28, -18),
	LeftElbow = Vector3.new(78, 0, 0),
	RightShoulder = Vector3.new(54, 36, 0),
	RightElbow = Vector3.new(88, 0, 0),
	RightWrist = Vector3.new(8, -18, 0),
	LeftHip = Vector3.new(24, 14, -14),
	LeftKnee = Vector3.new(-30, 0, 0),
	LeftAnkle = Vector3.new(8, 0, 0),
	RightHip = Vector3.new(-16, -14, 14),
	RightKnee = Vector3.new(-26, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local ROGER_CROWN_LAUNCH_COIL = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.28, 0),
	Root = Vector3.new(-7, 0, 0),
	Waist = Vector3.new(-12, -48, 0),
	Neck = Vector3.new(16, 46, 0),
	LeftShoulder = Vector3.new(44, -26, -20),
	LeftElbow = Vector3.new(74, 0, 0),
	RightShoulder = Vector3.new(54, 36, 0),
	RightElbow = Vector3.new(88, 0, 0),
	RightWrist = Vector3.new(10, -20, 0),
	LeftHip = Vector3.new(30, 14, -14),
	LeftKnee = Vector3.new(-38, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-20, -14, 14),
	RightKnee = Vector3.new(-30, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local ROGER_LUNGE_MID = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.26, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-12, -46, 0),
	Neck = Vector3.new(18, 44, 0),
	LeftShoulder = Vector3.new(46, -24, -22),
	LeftElbow = Vector3.new(68, 0, 0),
	RightShoulder = Vector3.new(62, 42, -6),
	RightElbow = Vector3.new(76, 0, 0),
	LeftHip = Vector3.new(34, 12, -12),
	LeftKnee = Vector3.new(-42, 0, 0),
	RightHip = Vector3.new(-28, -12, 12),
	RightKnee = Vector3.new(-24, 0, 0),
})

local ROGER_LUNGE_STRIKE_READY = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.30, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-14, -46, 0),
	Neck = Vector3.new(18, 44, 0),
	LeftShoulder = Vector3.new(58, -18, -32),
	LeftElbow = Vector3.new(48, 0, 0),
	RightShoulder = Vector3.new(74, 42, -24),
	RightElbow = Vector3.new(52, 0, 0),
	LeftHip = Vector3.new(36, 14, -14),
	LeftKnee = Vector3.new(-44, 0, 0),
	RightHip = Vector3.new(-24, -14, 14),
	RightKnee = Vector3.new(-28, 0, 0),
})

local ROGER_CLEAVE_FOLLOW = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.34, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(-18, 58, 0),
	Neck = Vector3.new(16, -54, 0),
	LeftShoulder = Vector3.new(72, 0, -76),
	LeftElbow = Vector3.new(26, 0, 0),
	LeftWrist = Vector3.new(-10, 0, 0),
	RightShoulder = Vector3.new(84, 0, 78),
	RightElbow = Vector3.new(22, 0, 0),
	RightWrist = Vector3.new(-14, 0, 0),
	LeftHip = Vector3.new(32, 16, -16),
	LeftKnee = Vector3.new(-42, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-22, -16, 16),
	RightKnee = Vector3.new(-30, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local ROGER_HEROIC_HOLD = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.22, 0),
	Root = Vector3.new(-2, 0, 0),
	Waist = Vector3.new(-10, 34, 0),
	Neck = Vector3.new(12, -32, 0),
	LeftShoulder = Vector3.new(54, 0, -64),
	LeftElbow = Vector3.new(34, 0, 0),
	RightShoulder = Vector3.new(66, 0, 66),
	RightElbow = Vector3.new(30, 0, 0),
	LeftHip = Vector3.new(24, 14, -14),
	LeftKnee = Vector3.new(-32, 0, 0),
	RightHip = Vector3.new(-16, -14, 14),
	RightKnee = Vector3.new(-22, 0, 0),
})

local ROGER_SWORD_PLANT = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.08, 0),
	Root = Vector3.new(0, 6, 0),
	Waist = Vector3.new(4, -8, 0),
	Neck = Vector3.new(-4, 8, 0),
	LeftShoulder = Vector3.new(-10, 0, -34),
	LeftElbow = Vector3.new(38, 0, 46),
	RightShoulder = Vector3.new(36, -14, 18),
	RightElbow = Vector3.new(32, 0, 0),
	RightWrist = Vector3.new(-24, 0, 0),
	LeftHip = Vector3.new(12, 10, -10),
	LeftKnee = Vector3.new(-16, 0, 0),
	RightHip = Vector3.new(-8, -10, 10),
	RightKnee = Vector3.new(-12, 0, 0),
})

local ROGER_SWORD_REST = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.04, 0),
	Root = Vector3.new(0, 3, 0),
	Waist = Vector3.new(2, -4, 0),
	Neck = Vector3.new(-2, 4, 0),
	LeftShoulder = Vector3.new(-4, 0, -18),
	LeftElbow = Vector3.new(22, 0, 20),
	RightShoulder = Vector3.new(22, -6, 12),
	RightElbow = Vector3.new(22, 0, 0),
	RightWrist = Vector3.new(-12, 0, 0),
	LeftHip = Vector3.new(6, 5, -6),
	LeftKnee = Vector3.new(-8, 0, 0),
	RightHip = Vector3.new(-4, -5, 6),
	RightKnee = Vector3.new(-6, 0, 0),
})

local ROGER_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = ROGER_DRAW_STANCE, HoverY = 0, LungeZ = 0 },
	{ Time = 0.36, Pose = ROGER_CROWN_GATHER, HoverY = 0, LungeZ = 0.55 },
	{ Time = 0.86, Pose = ROGER_CROWN_SURGE, HoverY = 0, LungeZ = 0.45 },
	{ Time = 1.08, Pose = ROGER_CROWN_LAUNCH_COIL, HoverY = 0, LungeZ = 0 },
	{ Time = 1.26, Pose = ROGER_LUNGE_MID, HoverY = 0.55, LungeZ = -2.40 },
	{ Time = 1.48, Pose = ROGER_LUNGE_STRIKE_READY, HoverY = 0, LungeZ = -4.80 },
	{ Time = 1.78, Pose = ROGER_CLEAVE_FOLLOW, HoverY = 0, LungeZ = -5.00 },
	{ Time = 2.38, Pose = ROGER_HEROIC_HOLD, HoverY = 0, LungeZ = -3.10 },
	{ Time = 3.20, Pose = ROGER_SWORD_PLANT, HoverY = 0, LungeZ = 0 },
	{ Time = 3.80, Pose = ROGER_SWORD_REST, HoverY = 0, LungeZ = 0 },
}

local function computeRogerPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local pose, hoverY, lungeZ = evaluateScaledTimeline(ROGER_KEYFRAMES, ROGER_DURATION, t, safeDur, rigScale)

	local liveW = entryExitEnvelope(t, safeDur)
	if liveW > 0.001 then
		local ratio = safeDur / ROGER_DURATION
		local tc = t / ratio
		local surgeVib = math.sin(t * 20) * (if tc < 1.10 then 1.4 else 0.55) * liveW
		local breath = math.sin(t * 5.5) * 1.4 * liveW
		addOsc(pose, "Waist", breath, surgeVib * 0.4, 0)
		addOsc(pose, "Neck", -breath * 0.55, -surgeVib * 0.25, 0)
		addOsc(pose, "RightShoulder", surgeVib * 0.7, 0, breath * 0.8)
		addOsc(pose, "LeftShoulder", -surgeVib * 0.5, 0, -breath * 0.7)
	end

	return pose, hoverY, lungeZ
end

local function playRogerVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "OP_Roger_SupremeKamusariVFX", ROGER_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local impactGround, aimDir = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 20 * scaleUnit, 62)

	local royalGold = Color3.fromRGB(255, 205, 28)
	local goldBright = Color3.fromRGB(255, 240, 155)
	local crimsonRed = Color3.fromRGB(240, 18, 38)
	local conqBlack = Color3.fromRGB(10, 4, 12)

	-- Phase 1: Royal Haki crown surge (0.15-1.10s)
	local surgeSpawned = false
	local surgeCleaned = false
	local surgeAnchor: Part? = nil
	local surgeRootAnchor: Part? = nil
	local aceBladeFlowBeam: Beam? = nil
	local surgeLight: PointLight? = nil
	local rogerHighlight: Highlight? = nil
	local surgeArcs: { OrbitBeamItem } = {}
	local shockRings: { { Mesh: BasePart, BaseY: number, Phase: number } } = {}
	local nextRingBurst = 0.18
	local ringBurstCount = 0

	-- Phase 2: 50-stud 3-layer Kamusari + 40-stud trench + 10-bolt Royal Haki Storm (1.52-2.68s)
	local kamusariSpawned = false
	local kamusariCleaned = false
	local kamusariFired = false
	local crownShockFired = false
	local kamusariLight: PointLight? = nil
	local kamusariCenter = impactGround
	local stormBolts = 0
	local nextStormClock = 1.54

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local curFloor = resolveFloor(ctx, rig.RootPos)

		-- 0.15-1.10s: Royal Haki crown surge
		if elapsed >= 0.15 and elapsed <= 1.10 then
			if not surgeSpawned then
				surgeSpawned = true
				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"RogerCrownSurgeAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.25, 0.25, 0.25),
					CFrame.new(rig.RootPos),
					royalGold,
					Enum.Material.SmoothPlastic,
					1
				)
				surgeAnchor = anchor
				local rootAnchor = VFXToolkit.MakeSafePart(
					folder,
					"RogerAceFlowRootAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.25, 0.25, 0.25),
					CFrame.new(rig.RootPos),
					crimsonRed,
					Enum.Material.SmoothPlastic,
					1
				)
				surgeRootAnchor = rootAnchor
				local attHand = Instance.new("Attachment")
				attHand.Parent = anchor
				local attRoot = Instance.new("Attachment")
				attRoot.Parent = rootAnchor
				local aceBm = session.TrackBeam(makeSafeBeam(
					anchor,
					attHand,
					attRoot,
					VFXAssets.Textures.Detail_Roger_AceBladeConquerorFlow,
					ColorSequence.new(royalGold, crimsonRed),
					6.2 * scaleUnit,
					4.4 * scaleUnit,
					0.80,
					NumberSequence.new(0.08),
					false,
					4.2
				))
				aceBm.TextureLength = 7
				aceBm.TextureSpeed = 6.2
				aceBladeFlowBeam = aceBm
				surgeLight = session.TrackLight(makeSafePointLight(anchor, royalGold, 24 * scaleUnit, 1.50))
				surgeArcs = createOrbitArcs(folder, session, 6, goldBright, royalGold, 0.45 * scaleUnit, 3.2 * scaleUnit, 3.6 * scaleUnit, 2)

				for rIdx = 1, 3 do
					local hOff = (0.45 + (rIdx - 1) * 1.9) * scaleUnit
					local rCol = if rIdx == 2 then crimsonRed else royalGold
					local ring = VFXToolkit.SpawnVFXMesh(
						folder,
						"Mesh_ShockRing",
						Vector3.new(5 * scaleUnit, 0.35 * scaleUnit, 5 * scaleUnit),
						CFrame.new(rig.RootPos.X, curFloor + hOff, rig.RootPos.Z),
						rCol,
						Enum.Material.Neon,
						0.24
					)
					table.insert(shockRings, {
						Mesh = ring,
						BaseY = hOff,
						Phase = (rIdx - 1) * 0.95,
					})
				end

				local unitModel = ctx.UnitModel
				if unitModel and unitModel.Parent then
					rogerHighlight = session.TrackHighlight(makeSafeHighlight(unitModel, crimsonRed, 0.88, royalGold, 0.22))
				end
			end

			if surgeAnchor and surgeAnchor.Parent then
				surgeAnchor.CFrame = CFrame.new(rHandPos + Vector3.new(0, 1.2 * scaleUnit, 0))
			end
			if surgeRootAnchor and surgeRootAnchor.Parent then
				surgeRootAnchor.CFrame = CFrame.new(rig.RootPos + Vector3.new(0, -1.0 * scaleUnit, 0))
			end
			updateOrbitArcs(surgeArcs, rig.RootPos + Vector3.new(0, 1.0 * scaleUnit, 0), elapsed, 11.0, rig.FlatFwd, true)

			for idx, item in ipairs(shockRings) do
				if item.Mesh.Parent then
					local pulse = ((elapsed * 2.2 + item.Phase) % 1)
					local dia = lerpNum(4.5, 13.5, pulse) * scaleUnit
					item.Mesh.Size = Vector3.new(dia, (0.36 - pulse * 0.18) * scaleUnit, dia)
					item.Mesh.CFrame = CFrame.new(rig.RootPos.X, curFloor + item.BaseY, rig.RootPos.Z)
						* CFrame.Angles(0, elapsed * (4 + idx), 0)
					item.Mesh.Transparency = lerpNum(0.22, 0.92, pulse)
				end
			end

			if ringBurstCount < 3 and elapsed >= nextRingBurst then
				ringBurstCount += 1
				nextRingBurst = elapsed + 0.28
				for layer = 1, 3 do
					local hY = curFloor + (0.5 + (layer - 1) * 1.9) * scaleUnit
					VFXToolkit.EmitSpriteBurst(folder, Vector3.new(rig.RootPos.X, hY, rig.RootPos.Z), VFXAssets.Textures.Ptc_HakiWaveRing, 3, {
						Name = "RogerCrownHakiWave_" .. tostring(ringBurstCount) .. "_" .. tostring(layer),
						Color = ColorSequence.new(royalGold, crimsonRed),
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 3.2 * scaleUnit),
							NumberSequenceKeypoint.new(0.6, (10 + layer * 2.5) * scaleUnit),
							NumberSequenceKeypoint.new(1, (16 + layer * 3) * scaleUnit),
						}),
						Speed = NumberRange.new(1.5 * scaleUnit, 5 * scaleUnit),
						Lifetime = NumberRange.new(0.26, 0.44),
						SpreadAngle = Vector2.new(180, 180),
						LightEmission = 0.58,
					})
				end
				local boltOff = Vector3.new((math.random() - 0.5) * 6, (math.random() - 0.5) * 4, (math.random() - 0.5) * 6) * scaleUnit
				triggerConquerorBolt(folder, rHandPos, rig.RootPos + boltOff, royalGold, goldBright, scaleUnit, 0.62 * scaleUnit, 1.5 * scaleUnit, 0.20)
			end
		elseif surgeSpawned and not surgeCleaned then
			surgeCleaned = true
			if aceBladeFlowBeam and aceBladeFlowBeam.Parent then
				aceBladeFlowBeam.Enabled = false
			end
			if surgeLight then
				surgeLight.Brightness = 0
			end
			updateOrbitArcs(surgeArcs, rig.RootPos, elapsed, 11.0, rig.FlatFwd, false)
			for _, item in ipairs(shockRings) do
				if item.Mesh.Parent then
					TweenService:Create(item.Mesh, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end
			fadeAndDestroyHighlight(rogerHighlight, 0.18)
			rogerHighlight = nil
		end

		-- 1.52-2.68s: 50-stud 3-layer Kamusari + 40-stud trench + 10-bolt Royal Haki Lightning Storm
		if elapsed >= 1.52 and elapsed <= 2.68 then
			if not kamusariSpawned then
				kamusariSpawned = true
			end

			if not kamusariFired then
				kamusariFired = true
				local flatDelta = Vector3.new(impactGround.X - rig.RootPos.X, 0, impactGround.Z - rig.RootPos.Z)
				local sweepDir = if flatDelta.Magnitude > 0.5 and flatDelta.Unit:Dot(initRig.FlatFwd) > 0.1
					then flatDelta.Unit
					else initRig.FlatFwd

				local slashOrigin = Vector3.new(rig.RootPos.X, curFloor + 3.0 * scaleUnit, rig.RootPos.Z) + sweepDir * (2.5 * scaleUnit)
				kamusariCenter = Vector3.new(slashOrigin.X, curFloor, slashOrigin.Z) + sweepDir * (14 * scaleUnit)

				spawnHorizontalSlashWave(
					folder,
					session,
					slashOrigin,
					sweepDir,
					scaleUnit,
					{
						{
							Width = 40 * scaleUnit,
							Height = math.max(1.0, 2.0 * scaleUnit),
							Depth = 24 * scaleUnit,
							Color = royalGold,
							Material = Enum.Material.Neon,
							StartTrans = 0.14,
							ZOffset = -0.35 * scaleUnit,
							ScaleEndMult = 1.14,
						},
						{
							Width = 45 * scaleUnit,
							Height = math.max(1.2, 2.4 * scaleUnit),
							Depth = 27 * scaleUnit,
							Color = crimsonRed,
							Material = Enum.Material.Neon,
							StartTrans = 0.18,
							ZOffset = 0,
							ScaleEndMult = 1.16,
						},
						{
							Width = 50 * scaleUnit,
							Height = math.max(1.4, 2.8 * scaleUnit),
							Depth = 30 * scaleUnit,
							Color = conqBlack,
							Material = Enum.Material.SmoothPlastic,
							StartTrans = 0.08,
							ZOffset = 0.45 * scaleUnit,
							ScaleEndMult = 1.18,
						},
					},
					28 * scaleUnit,
					0.68,
					crimsonRed,
					royalGold,
					royalGold,
					crimsonRed
				)

				-- 40-stud tiled Ground_LinearTrench fissure + colossal 48-stud Ocean Split Twin Wave
				local plateYawDeg = math.deg(math.atan2(-sweepDir.X, -sweepDir.Z))
				VFXToolkit.SpawnDecalPlate(
					folder,
					"RogerOceanSplitTwinWavePlate",
					VFXAssets.Textures.Detail_Roger_OceanSplitTwinWave,
					Vector3.new(kamusariCenter.X, curFloor + 0.07, kamusariCenter.Z),
					48 * scaleUnit,
					royalGold,
					0.04,
					1.60,
					plateYawDeg
				)
				for idx = 0, 7 do
					local stepDist = (2.5 + idx * 5.0) * scaleUnit
					local tileXZ = Vector3.new(slashOrigin.X, curFloor, slashOrigin.Z) + sweepDir * stepDist
					local tileFloorY = resolveFloor(ctx, tileXZ)
					VFXToolkit.SpawnDecalPlate(
						folder,
						"RogerKamusariTrench_" .. tostring(idx + 1),
						VFXAssets.Textures.Ground_LinearTrench,
						Vector3.new(tileXZ.X, tileFloorY + 0.05, tileXZ.Z),
						9.0 * scaleUnit,
						if idx % 2 == 0 then crimsonRed else royalGold,
						0.08,
						1.18,
						plateYawDeg
					)
				end

				local lightPart = VFXToolkit.MakeSafePart(
					folder,
					"RogerKamusariLightCarrier",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(kamusariCenter + Vector3.new(0, 2.8 * scaleUnit, 0)),
					royalGold,
					Enum.Material.SmoothPlastic,
					1
				)
				kamusariLight = session.TrackLight(makeSafePointLight(lightPart, royalGold, 36 * scaleUnit, 1.60))

				VFXToolkit.SpawnSakugaHitFlash(folder, kamusariCenter + Vector3.new(0, 4.5 * scaleUnit, 0), royalGold, 3.0 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, kamusariCenter, {
					Radius = 23 * scaleUnit,
					PrimaryColor = crimsonRed,
					SecondaryColor = royalGold,
					LifeSec = 1.40,
					RockCount = 13,
					LightningCount = 12,
					PlumeHeight = 42 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, slashOrigin + sweepDir * (4.0 * scaleUnit), VFXAssets.Textures.Canon_RogerPirateKingWave, 6, {
					Name = "RogerPirateKingWaveCanon",
					Color = ColorSequence.new(goldBright, crimsonRed),
					Size = NumberSequence.new(10.5 * scaleUnit, 18.0 * scaleUnit),
					Speed = NumberRange.new(8 * scaleUnit, 22 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.50),
					SpreadAngle = Vector2.new(85, 45),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
				VFXToolkit.EmitSpriteBurst(folder, kamusariCenter + Vector3.new(0, 4.0 * scaleUnit, 0), VFXAssets.Textures.Canon_ConquerorHakiCross, 6, {
					Name = "RogerConquerorCrossCanon",
					Color = ColorSequence.new(crimsonRed, royalGold),
					Size = NumberSequence.new(10.5 * scaleUnit, 17.5 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.50),
					SpreadAngle = Vector2.new(145, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
			end

			if not crownShockFired and elapsed >= 1.98 then
				crownShockFired = true
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.new(kamusariCenter + Vector3.new(0, 14 * scaleUnit, 0)),
					VFXAssets.Textures.Detail_Roger_PirateKingCrownShock,
					32 * scaleUnit,
					32 * scaleUnit,
					{
						Name = "RogerPirateKingCrownShockCard",
						Color = royalGold,
						DeepRimColor = crimsonRed,
						CrossPlanes = true,
						Brightness = 4.4,
						StartScale = 1.0,
						EndScale = 1.375,
						SpinDegPerSec = 36,
						LifeSec = 1.15,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnAnimeDetonation(folder, kamusariCenter, {
					Radius = 25 * scaleUnit,
					PrimaryColor = crimsonRed,
					SecondaryColor = royalGold,
					LifeSec = 1.15,
					RockCount = 10,
					LightningCount = 8,
					PlumeHeight = 46 * scaleUnit,
				})
			end

			if stormBolts < 14 and elapsed >= nextStormClock then
				stormBolts += 1
				nextStormClock = elapsed + 0.055
				local ang = (stormBolts / 14) * math.pi * 2 + (math.random() - 0.5) * 0.35
				local rDist = (4 + math.random() * 17) * scaleUnit
				local hitXZ = kamusariCenter + Vector3.new(math.cos(ang) * rDist, 0, math.sin(ang) * rDist)
				local hitY = resolveFloor(ctx, hitXZ)
				local endPt = Vector3.new(hitXZ.X, hitY + 0.3 * scaleUnit, hitXZ.Z)
				local startPt = endPt + Vector3.new((math.random() - 0.5) * 10 * scaleUnit, (18 + math.random() * 14) * scaleUnit, (math.random() - 0.5) * 10 * scaleUnit)
				local boltAccent = if stormBolts % 2 == 0 then royalGold else crimsonRed
				triggerConquerorBolt(folder, startPt, endPt, boltAccent, goldBright, scaleUnit, 1.25 * scaleUnit, 2.4 * scaleUnit, 0.24)
			end

			if kamusariLight then
				local fadeU = VFXToolkit.SubProgress(elapsed, 1.68, 2.60)
				kamusariLight.Brightness = 1.60 * (1 - fadeU)
			end
		elseif kamusariSpawned and not kamusariCleaned then
			kamusariCleaned = true
			if kamusariLight then
				kamusariLight.Brightness = 0
			end
		end
	end)
end

-- ============================================================================
-- Exported One Piece Wave 2C Skill Specs (Yonko & Pirate King)
-- ============================================================================
local OP_Wave2C: { SkillModuleSpec } = {
	{
		UnitId = "OP_Kaido",
		Duration = KAIDO_DURATION,
		ComputePose = computeKaidoPose,
		PlayVFX = playKaidoVFX,
	},
	{
		UnitId = "OP_Kaido_Evo",
		Duration = KAIDO_EVO_DURATION,
		ComputePose = computeKaidoEvoPose,
		PlayVFX = playKaidoEvoVFX,
	},
	{
		UnitId = "OP_Roger_Craft",
		Duration = ROGER_DURATION,
		ComputePose = computeRogerPose,
		PlayVFX = playRogerVFX,
	},
}

return OP_Wave2C
