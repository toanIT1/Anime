--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

type R15SkillPose = VFXToolkit.R15SkillPose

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

-- ============================================================================
-- Math, Envelope, & Orientation Helpers
-- ============================================================================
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

local function easeInCubic(t: number): number
	local s = clamp01(t)
	return s * s * s
end

local function easeOutBack(t: number): number
	local s = clamp01(t) - 1
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * s * s * s + c1 * s * s
end

local function entryExitEnvelope(elapsed: number, totalDur: number): number
	local dur = math.max(0.1, totalDur)
	local t = math.clamp(elapsed, 0, dur)
	local entryWin = math.min(0.22, dur * 0.25)
	local exitWin = math.min(0.32, dur * 0.28)
	local entryAlpha = if entryWin > 0.01 and t < entryWin then VFXToolkit.SmootherStep(t / entryWin) else 1
	local exitStart = math.max(entryWin, dur - exitWin)
	local exitAlpha = if dur > exitStart and t > exitStart
		then (1 - VFXToolkit.SmootherStep((t - exitStart) / (dur - exitStart)))
		else 1
	return clamp01(entryAlpha * exitAlpha)
end

local function finalizePose(
	pose: R15SkillPose,
	hoverY: number,
	lungeZ: number,
	elapsed: number,
	totalDur: number,
	rigScale: number
): (R15SkillPose, number, number)
	local dur = math.max(0.1, totalDur)
	local t = math.clamp(elapsed, 0, dur)
	local scale = math.max(0.25, rigScale)
	local neutral = VFXToolkit.NeutralPose()

	local outPose = pose
	local outHover = hoverY
	local outLunge = lungeZ

	local entryWin = math.min(0.22, dur * 0.25)
	if entryWin > 0.01 and t < entryWin then
		local entryAlpha = VFXToolkit.SmootherStep(t / entryWin)
		outPose = VFXToolkit.LerpPose(neutral, outPose, entryAlpha)
		outHover *= entryAlpha
		outLunge *= entryAlpha
	end

	local exitWin = math.min(0.32, dur * 0.28)
	local exitStart = math.max(entryWin, dur - exitWin)
	if dur > exitStart and t > exitStart then
		local exitAlpha = VFXToolkit.SmootherStep((t - exitStart) / (dur - exitStart))
		outPose = VFXToolkit.LerpPose(outPose, neutral, exitAlpha)
		outHover *= (1 - exitAlpha)
		outLunge *= (1 - exitAlpha)
	end

	return outPose, outHover * scale, outLunge * scale
end

local function safeUp(dir: Vector3, fallback: Vector3?): Vector3
	local unitDir = if dir.Magnitude > 0.001 then dir.Unit else Vector3.new(0, 0, -1)
	if math.abs(unitDir:Dot(Vector3.new(0, 1, 0))) > 0.96 then
		local fb = fallback or Vector3.new(0, 0, -1)
		local cleanFb = if fb.Magnitude > 0.001 then fb.Unit else Vector3.new(0, 0, -1)
		if math.abs(unitDir:Dot(cleanFb)) > 0.96 then
			return Vector3.new(1, 0, 0)
		end
		return cleanFb
	end
	return Vector3.new(0, 1, 0)
end

local function safeLookCF(pos: Vector3, dir: Vector3, fallbackUp: Vector3?): CFrame
	local unitDir = if dir.Magnitude > 0.001 then dir.Unit else Vector3.new(0, 0, -1)
	return CFrame.lookAt(pos, pos + unitDir, safeUp(unitDir, fallbackUp))
end

local function fistLookCF(fistPos: Vector3, punchDir: Vector3, flatFwd: Vector3): CFrame
	local unitPunch = if punchDir.Magnitude > 0.001 then punchDir.Unit else flatFwd
	local upVec = if math.abs(unitPunch:Dot(flatFwd)) < 0.96 then flatFwd else Vector3.new(0, 1, 0)
	-- Mesh_GiantFist native +Y knuckles / -Y cuff; rotate -90 deg X so +Y strikes along unitPunch
	return CFrame.lookAt(fistPos, fistPos + unitPunch, upVec) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- ============================================================================
-- Live Rig Sampling & Target Resolution
-- ============================================================================
type RigSample = {
	RootPos: Vector3,
	RootCF: CFrame,
	Yaw: number,
	FlatFwd: Vector3,
	FlatRight: Vector3,
}

local FALLBACK_PART_OFFSETS: { [string]: Vector3 } = {
	HumanoidRootPart = Vector3.zero,
	LowerTorso = Vector3.new(0, -0.72, 0),
	UpperTorso = Vector3.new(0, 0.25, 0),
	Head = Vector3.new(0, 1.50, 0),
	RightHand = Vector3.new(1.15, 0.20, -0.55),
	LeftHand = Vector3.new(-1.15, 0.20, -0.55),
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
	flatFwd = if flatFwd.Magnitude > 0.01 then flatFwd.Unit else Vector3.new(0, 0, -1)
	local flatRight = Vector3.new(-flatFwd.Z, 0, flatFwd.X)
	return {
		RootPos = basePos,
		RootCF = CFrame.new(basePos) * yawCF,
		Yaw = yaw,
		FlatFwd = flatFwd,
		FlatRight = flatRight,
	}
end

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
): Vector3
	local rawTarget = getRawTargetPos(ctx)
	local targetXZ: Vector3
	if rawTarget then
		local flatVec = Vector3.new(rawTarget.X - originPos.X, 0, rawTarget.Z - originPos.Z)
		local dist = flatVec.Magnitude
		if dist < 1.0 then
			targetXZ = originPos + flatFwd * defaultRange
		elseif dist > maxRange then
			targetXZ = originPos + flatVec.Unit * maxRange
		else
			targetXZ = Vector3.new(rawTarget.X, originPos.Y, rawTarget.Z)
		end
	else
		targetXZ = originPos + flatFwd * defaultRange
	end
	local floorY = resolveFloor(ctx, targetXZ)
	return Vector3.new(targetXZ.X, floorY, targetXZ.Z)
end

local function resolveHorizDir(fromPos: Vector3, toPos: Vector3, fallbackFwd: Vector3): Vector3
	local flat = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	if flat.Magnitude > 0.05 and flat.Unit:Dot(fallbackFwd) > 0.15 then
		return flat.Unit
	end
	return fallbackFwd
end

-- ============================================================================
-- Zero-Glare VFX Constructors & Session Lifecycle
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

local function fadeAndDestroyHighlight(
	hl: Highlight?,
	startFill: number,
	startOutline: number,
	fadeAlpha: number
): Highlight?
	if not hl or not hl.Parent then
		return nil
	end
	local a = clamp01(fadeAlpha)
	hl.FillTransparency = lerpNum(math.max(startFill, MIN_HIGHLIGHT_FILL_TRANS), 1, a)
	hl.OutlineTransparency = lerpNum(startOutline, 1, a)
	if a >= 1 then
		hl:Destroy()
		return nil
	end
	return hl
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
	brightness: number?
): Beam
	local isBlackCore = (textureId == VFXAssets.Textures.Beam_BlackLightningCore)
	local beam = Instance.new("Beam")
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Texture = textureId
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 8
	beam.TextureSpeed = 3.6
	beam.Segments = 14
	beam.FaceCamera = true
	beam.Width0 = width0
	beam.Width1 = width1
	beam.LightEmission = if isBlackCore then 0 else math.min(lightEmission, MAX_LIGHT_EMISSION)
	beam.Brightness = if isBlackCore then 1.0 else (brightness or 3.8)
	beam.LightInfluence = 0
	beam.Color = if isBlackCore then ColorSequence.new(Color3.new(1, 1, 1)) else colorSeq
	beam.Transparency = transparency or NumberSequence.new(0.14)
	beam.Parent = parent
	return beam
end

local function emitDirectionalBurst(
	parent: Instance,
	pos: Vector3,
	dir: Vector3,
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
	local cleanDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	local cfg = table.clone(config) :: any
	cfg.EmitDelay = math.max(0.001, config.EmitDelay or 0.001)
	local anchor, em = VFXToolkit.EmitSpriteBurst(parent, pos, textureId, count, cfg)
	anchor.CFrame = CFrame.lookAt(pos, pos + cleanDir, safeUp(cleanDir)) * CFrame.Angles(math.rad(-90), 0, 0)
	return anchor, em
end

local function spawnShockRingPulse(
	parent: Instance,
	centerPos: Vector3,
	startDia: number,
	endDia: number,
	height: number,
	color: Color3,
	startTrans: number,
	tweenDur: number,
	tiltCF: CFrame?
)
	if not parent.Parent then
		return
	end
	local baseCF = CFrame.new(centerPos) * (tiltCF or CFrame.identity)
	VFXToolkit.SpawnVFXMesh(
		parent,
		"Mesh_ShockRing",
		Vector3.new(startDia, height, startDia),
		baseCF,
		color,
		Enum.Material.Neon,
		startTrans,
		tweenDur,
		{
			Size = Vector3.new(endDia, height * 0.45, endDia),
			Transparency = 1,
		}
	)
end

local function spawnGroundedHalfDome(
	parent: Instance,
	groundCenter: Vector3,
	startDia: number,
	startH: number,
	endDia: number,
	endH: number,
	color: Color3,
	startTrans: number,
	tweenDur: number
)
	if not parent.Parent then
		return
	end
	local startCF = CFrame.new(groundCenter.X, groundCenter.Y + startH * 0.5, groundCenter.Z)
	local endCF = CFrame.new(groundCenter.X, groundCenter.Y + endH * 0.5, groundCenter.Z)
	local dome = VFXToolkit.SpawnVFXMesh(
		parent,
		"Mesh_HalfDome",
		Vector3.new(startDia, startH, startDia),
		startCF,
		color,
		Enum.Material.Neon,
		startTrans
	)
	TweenService:Create(dome, TweenInfo.new(tweenDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(endDia, endH, endDia),
		CFrame = endCF,
		Transparency = 1,
	}):Play()
	Debris:AddItem(dome, tweenDur + 0.08)
end

type CurveBeamRig = {
	Anchor0: Part,
	Anchor1: Part,
	Beam: Beam,
}

local function createCurveBeamRig(
	parent: Instance,
	name: string,
	pos0: Vector3,
	pos1: Vector3,
	dir: Vector3,
	textureId: string,
	colorSeq: ColorSequence,
	width0: number,
	width1: number,
	lightEmission: number,
	transparency: NumberSequence?
): CurveBeamRig
	local cf0 = safeLookCF(pos0, dir)
	local cf1 = safeLookCF(pos1, dir)
	local p0 = VFXToolkit.MakeSafePart(
		parent,
		name .. "_A0",
		Enum.PartType.Ball,
		Vector3.new(0.15, 0.15, 0.15),
		cf0,
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	local p1 = VFXToolkit.MakeSafePart(
		parent,
		name .. "_A1",
		Enum.PartType.Ball,
		Vector3.new(0.15, 0.15, 0.15),
		cf1,
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	local a0 = Instance.new("Attachment")
	a0.Parent = p0
	local a1 = Instance.new("Attachment")
	a1.Parent = p1
	local bm = makeSafeBeam(p0, a0, a1, textureId, colorSeq, width0, width1, lightEmission, transparency)
	return {
		Anchor0 = p0,
		Anchor1 = p1,
		Beam = bm,
	}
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

-- ============================================================================
-- 5. OP_Shanks: Divine Departure / Kamusari (Duration = 3.40s)
-- ============================================================================
local SHANKS_DURATION = 3.40

local function computeShanksPose(
	_unitId: string,
	elapsed: number,
	dur: number,
	rigScale: number
): (R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local rawT = math.clamp(elapsed, 0, safeDur)
	local t = rawT * (SHANKS_DURATION / safeDur)
	local liveW = entryExitEnvelope(rawT, safeDur)

	local breath = math.sin(t * 5.8) * liveW
	local hakiQuiver = math.sin(t * 22.0) * 1.1 * liveW

	local poseComposedStep = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.06, 0),
		Root = Vector3.new(-3, 8, 0),
		Waist = Vector3.new(-6 + breath * 1.0, 28, 0),
		Neck = Vector3.new(8 - breath * 0.6, -26, 0),
		LeftShoulder = Vector3.new(8 + breath * 0.8, 6, -12),
		LeftElbow = Vector3.new(24, 0, 0),
		RightShoulder = Vector3.new(38 + hakiQuiver * 0.5, 46, 0),
		RightElbow = Vector3.new(102, 0, 0),
		RightWrist = Vector3.new(8, -14, -12),
		LeftHip = Vector3.new(18, 6, -6),
		LeftKnee = Vector3.new(-24, 0, 0),
		LeftAnkle = Vector3.new(6, 0, 0),
		RightHip = Vector3.new(-14, -6, 6),
		RightKnee = Vector3.new(-18, 0, 0),
		RightAnkle = Vector3.new(8, 0, 0),
	})

	local poseBlitzCoil = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.14, 0),
		Root = Vector3.new(-12, 10, 0),
		Waist = Vector3.new(-22 + hakiQuiver * 0.7, 45, 0),
		Neck = Vector3.new(24, -40, 0),
		LeftShoulder = Vector3.new(-22, 8, -18),
		LeftElbow = Vector3.new(38, 0, 0),
		RightShoulder = Vector3.new(44, 58, -10),
		RightElbow = Vector3.new(112, 0, 0),
		RightWrist = Vector3.new(12, -20, -16),
		LeftHip = Vector3.new(46, 8, -8),
		LeftKnee = Vector3.new(-56, 0, 0),
		LeftAnkle = Vector3.new(18, 0, 0),
		RightHip = Vector3.new(-36, -8, 8),
		RightKnee = Vector3.new(-32, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	local poseKamusariSlash = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.10, 0),
		Root = Vector3.new(-8, -12, 0),
		Waist = Vector3.new(-14, -55, 0),
		Neck = Vector3.new(18, 46, 0),
		LeftShoulder = Vector3.new(-16, -12, -18),
		LeftElbow = Vector3.new(32, 0, 0),
		RightShoulder = Vector3.new(86, -42, 54),
		RightElbow = Vector3.new(12, 0, 0),
		RightWrist = Vector3.new(0, -24, 18),
		LeftHip = Vector3.new(34, 10, -10),
		LeftKnee = Vector3.new(-42, 0, 0),
		LeftAnkle = Vector3.new(12, 0, 0),
		RightHip = Vector3.new(-26, -12, 10),
		RightKnee = Vector3.new(-20, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	local poseFollowThrough = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.08, 0),
		Root = Vector3.new(-4, -8, 0),
		Waist = Vector3.new(-8 + breath * 1.1, -44, 0),
		Neck = Vector3.new(11 - breath * 0.6, 38, 0),
		LeftShoulder = Vector3.new(-10 + breath * 0.8, -10, -15),
		LeftElbow = Vector3.new(26, 0, 0),
		RightShoulder = Vector3.new(74 + breath * 1.2, -52, 62),
		RightElbow = Vector3.new(14, 0, 0),
		RightWrist = Vector3.new(0, -20, 14),
		LeftHip = Vector3.new(24, 8, -8),
		LeftKnee = Vector3.new(-30, 0, 0),
		LeftAnkle = Vector3.new(8, 0, 0),
		RightHip = Vector3.new(-18, -8, 8),
		RightKnee = Vector3.new(-16, 0, 0),
		RightAnkle = Vector3.new(8, 0, 0),
	})

	local poseSheathe = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.04, 0),
		Root = Vector3.new(0, 4, 0),
		Waist = Vector3.new(-4 + breath * 0.8, 16, 0),
		Neck = Vector3.new(6, -14, 0),
		LeftShoulder = Vector3.new(4, 4, -10),
		LeftElbow = Vector3.new(18, 0, 0),
		RightShoulder = Vector3.new(34, 42, -4),
		RightElbow = Vector3.new(96, 0, 0),
		RightWrist = Vector3.new(6, -12, -10),
		LeftHip = Vector3.new(10, 4, -4),
		LeftKnee = Vector3.new(-12, 0, 0),
		RightHip = Vector3.new(-8, -4, 4),
		RightKnee = Vector3.new(-10, 0, 0),
	})

	local pose: R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.92 then
		local stepA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.00, 0.72))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseComposedStep, stepA)
		lungeZ = lerpNum(0, -1.0, stepA)
	elseif t <= 1.32 then
		local blitzA = easeInCubic(VFXToolkit.SubProgress(t, 0.92, 1.32))
		local coilA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.92, 1.24))
		pose = VFXToolkit.LerpPose(poseComposedStep, poseBlitzCoil, coilA)
		hoverY = math.sin(VFXToolkit.SubProgress(t, 0.92, 1.32) * math.pi) * 0.55
		lungeZ = lerpNum(-1.0, -4.6, blitzA)
	elseif t <= 1.56 then
		local slashA = easeOutCubic(VFXToolkit.SubProgress(t, 1.32, 1.56))
		pose = VFXToolkit.LerpPose(poseBlitzCoil, poseKamusariSlash, slashA)
		hoverY = 0
		lungeZ = lerpNum(-4.6, -5.0, slashA)
	elseif t <= 2.45 then
		local followA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.56, 2.45))
		pose = VFXToolkit.LerpPose(poseKamusariSlash, poseFollowThrough, followA)
		lungeZ = lerpNum(-5.0, -4.1, followA)
	else
		local sheatheA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.45, 2.98))
		local settleA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.98, SHANKS_DURATION))
		if t <= 2.98 then
			pose = VFXToolkit.LerpPose(poseFollowThrough, poseSheathe, sheatheA)
			lungeZ = lerpNum(-4.1, -1.4, sheatheA)
		else
			pose = VFXToolkit.LerpPose(poseSheathe, VFXToolkit.NeutralPose(), settleA)
			lungeZ = lerpNum(-1.4, 0, settleA)
		end
	end

	return finalizePose(pose, hoverY, lungeZ, rawT, safeDur, rigScale)
end

local function playShanksVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "OP_Shanks_KamusariVFX", SHANKS_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 12 * scaleUnit, 48)

	local crimson = Color3.fromRGB(240, 18, 36)
	local brightCrimson = Color3.fromRGB(255, 68, 72)
	local paleCrimson = Color3.fromRGB(255, 165, 170)
	local pitchBlack = Color3.fromRGB(10, 4, 8)
	local pureWhite = Color3.new(1, 1, 1)

	-- Window 1: Conqueror Haki floor pressure rings + black flash bolts (0.15-0.92s)
	local hakiSpawned = false
	local hakiCleaned = false
	local hakiFloorPlatesFired = false
	local gryphonDrawFired = false
	local boltPillarClocks = { 1.35, 1.65, 1.95 }
	local boltPillarsFired = { false, false, false }
	local hakiAnchor: Part? = nil
	local hakiFloorAnchor: Part? = nil
	local hakiRingEm: ParticleEmitter? = nil
	local hakiBoltEm: ParticleEmitter? = nil
	local hakiLight: PointLight? = nil
	local hakiPulseClocks = { 0.16, 0.42, 0.68 }
	local hakiPulsesFired = { false, false, false }

	-- Window 2: Hyper-speed blitz wind streaks & black lightning trail (0.94-1.34s)
	local blitzSpawned = false
	local blitzCleaned = false
	local blitzAnchor: Part? = nil
	local blitzSpeedEm: ParticleEmitter? = nil
	local blitzTrailRig: CurveBeamRig? = nil

	-- Window 3: Colossal 34-stud horizontal Kamusari slash wave (1.36-2.30s)
	local slashSpawned = false
	local slashCleaned = false
	local slashDir = resolveHorizDir(initRig.RootPos, targetGround, initRig.FlatFwd)
	local slashStartPos = initRig.RootPos
	local slashEndPos = targetGround
	local slashOuterMesh: BasePart? = nil
	local slashInnerMesh: BasePart? = nil
	local slashRibbonAttL: Attachment? = nil
	local slashRibbonAttR: Attachment? = nil
	local slashHighlight: Highlight? = nil
	local slashLight: PointLight? = nil
	local slashRibbonBeam: Beam? = nil
	local slashBlackTrailA: CurveBeamRig? = nil
	local slashBlackTrailB: CurveBeamRig? = nil
	local slashJaggedTrail: CurveBeamRig? = nil
	local slashBoltEm: ParticleEmitter? = nil
	local slashEruptTimes = { 1.44, 1.60, 1.78, 1.96 }
	local slashEruptFired = { false, false, false, false }
	local groundImpactFired = false

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local floorY = resolveFloor(ctx, rig.RootPos)

		-- 0.15-0.92s: Conqueror Haki floor pressure rings + Ptc_BlackFlashBolt + self-lit Detail_Shanks_HakiPressureFloor
		if not hakiFloorPlatesFired and elapsed >= 0.15 then
			hakiFloorPlatesFired = true
			VFXToolkit.SpawnDecalPlate(
				folder,
				"ShanksHakiPressureTarget",
				VFXAssets.Textures.Detail_Shanks_HakiPressureFloor,
				Vector3.new(targetGround.X, resolveFloor(ctx, targetGround) + 0.06, targetGround.Z),
				28 * scaleUnit,
				crimson,
				0.04,
				1.35,
				0
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"ShanksHakiPressureSelf",
				VFXAssets.Textures.Detail_Shanks_HakiPressureFloor,
				Vector3.new(rig.RootPos.X, floorY + 0.05, rig.RootPos.Z),
				20 * scaleUnit,
				crimson,
				0.06,
				1.10,
				25
			)
		end

		if elapsed >= 0.15 and elapsed <= 0.92 then
			if not hakiSpawned then
				hakiSpawned = true
				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"ShanksHakiHandAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rHandPos),
					crimson,
					Enum.Material.SmoothPlastic,
					1
				)
				local floorAnchor = VFXToolkit.MakeSafePart(
					folder,
					"ShanksHakiFloorAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rig.RootPos.X, floorY + 0.16, rig.RootPos.Z),
					crimson,
					Enum.Material.SmoothPlastic,
					1
				)
				hakiAnchor = anchor
				hakiFloorAnchor = floorAnchor
				hakiLight = session.TrackLight(makeSafePointLight(anchor, crimson, 20 * scaleUnit, 1.30))

				local ringEm = session.TrackEmitter(makeContinuousEmitter(
					floorAnchor,
					VFXAssets.Textures.Ptc_HakiWaveRing,
					ColorSequence.new({
						ColorSequenceKeypoint.new(0, crimson),
						ColorSequenceKeypoint.new(0.6, brightCrimson),
						ColorSequenceKeypoint.new(1, pitchBlack),
					}),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 2.2 * scaleUnit),
						NumberSequenceKeypoint.new(0.5, 11.5 * scaleUnit),
						NumberSequenceKeypoint.new(1, 18.0 * scaleUnit),
					}),
					8,
					NumberRange.new(0.2 * scaleUnit, 0.8 * scaleUnit),
					NumberRange.new(0.32, 0.46),
					0.42,
					Vector2.new(0, 0)
				))
				ringEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
				hakiRingEm = ringEm

				hakiBoltEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(pureWhite),
					NumberSequence.new(2.2 * scaleUnit, 0.4 * scaleUnit),
					16,
					NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					NumberRange.new(0.14, 0.24),
					0.34,
					Vector2.new(180, 180)
				))
			end

			if hakiAnchor and hakiAnchor.Parent then
				hakiAnchor.CFrame = CFrame.new(rHandPos)
			end
			if hakiFloorAnchor and hakiFloorAnchor.Parent then
				hakiFloorAnchor.CFrame = CFrame.new(rig.RootPos.X, floorY + 0.16, rig.RootPos.Z)
			end
			for i, pTime in ipairs(hakiPulseClocks) do
				if elapsed >= pTime and not hakiPulsesFired[i] then
					hakiPulsesFired[i] = true
					local fCenter = Vector3.new(rig.RootPos.X, floorY + 0.14, rig.RootPos.Z)
					spawnShockRingPulse(
						folder,
						fCenter,
						3.0 * scaleUnit,
						(14 + i * 3) * scaleUnit,
						0.28 * scaleUnit,
						crimson,
						0.18,
						0.36
					)
					spawnShockRingPulse(
						folder,
						fCenter + Vector3.new(0, 0.06, 0),
						2.2 * scaleUnit,
						(11 + i * 2.5) * scaleUnit,
						0.22 * scaleUnit,
						pitchBlack,
						0.12,
						0.32
					)
					VFXToolkit.SpawnLightningArcs(folder, rig.RootPos + Vector3.new(0, 1.5 * scaleUnit, 0), fCenter + rig.FlatRight * ((i % 2 == 0 and 1 or -1) * 5 * scaleUnit), {
						ArcCount = 2,
						Color = pureWhite,
						CoreColor = pureWhite,
						Width = 0.85 * scaleUnit,
						Jitter = 1.6 * scaleUnit,
						LifeSec = 0.22,
						IsBlackCore = true,
					})
				end
			end
		elseif hakiSpawned and not hakiCleaned then
			hakiCleaned = true
			if hakiRingEm then
				hakiRingEm.Enabled = false
			end
			if hakiBoltEm then
				hakiBoltEm.Enabled = false
			end
			if hakiLight then
				hakiLight.Brightness = 0
			end
		end

		-- 0.94-1.34s: Hyper-speed blitz wind streaks + Black Haki trailing arc
		if elapsed >= 0.94 and elapsed <= 1.34 then
			if not blitzSpawned then
				blitzSpawned = true
				local bDir = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
				local bAnchor = VFXToolkit.MakeSafePart(
					folder,
					"ShanksBlitzSpeedAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					safeLookCF(rig.RootPos, -bDir) * CFrame.Angles(math.rad(-90), 0, 0),
					crimson,
					Enum.Material.SmoothPlastic,
					1
				)
				blitzAnchor = bAnchor
				local spEm = session.TrackEmitter(makeContinuousEmitter(
					bAnchor,
					VFXAssets.Textures.Ptc_SpeedLines,
					ColorSequence.new(crimson, pitchBlack),
					NumberSequence.new(2.0 * scaleUnit, 0.3 * scaleUnit),
					26,
					NumberRange.new(18 * scaleUnit, 32 * scaleUnit),
					NumberRange.new(0.14, 0.22),
					0.52,
					Vector2.new(22, 22)
				))
				spEm.Orientation = Enum.ParticleOrientation.VelocityParallel
				blitzSpeedEm = spEm

				local trail = createCurveBeamRig(
					folder,
					"ShanksBlitzBlackTrail",
					rHandPos,
					rHandPos - bDir * (5 * scaleUnit),
					bDir,
					VFXAssets.Textures.Beam_BlackLightningCore,
					ColorSequence.new(pureWhite),
					1.8 * scaleUnit,
					0.5 * scaleUnit,
					0
				)
				session.TrackBeam(trail.Beam)
				blitzTrailRig = trail
			end
			local bDir = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
			if blitzAnchor and blitzAnchor.Parent then
				blitzAnchor.CFrame = safeLookCF(rig.RootPos - bDir * (1.2 * scaleUnit), -bDir) * CFrame.Angles(math.rad(-90), 0, 0)
			end
			if blitzTrailRig and blitzTrailRig.Anchor0.Parent and blitzTrailRig.Anchor1.Parent then
				blitzTrailRig.Anchor0.CFrame = safeLookCF(rHandPos, bDir)
				blitzTrailRig.Anchor1.CFrame = safeLookCF(rHandPos - bDir * (6.5 * scaleUnit) + Vector3.new(0, 0.4 * scaleUnit, 0), bDir)
				blitzTrailRig.Beam.CurveSize0 = math.sin(elapsed * 28) * 1.4 * scaleUnit
				blitzTrailRig.Beam.CurveSize1 = -blitzTrailRig.Beam.CurveSize0
			end
		elseif blitzSpawned and not blitzCleaned then
			blitzCleaned = true
			if blitzSpeedEm then
				blitzSpeedEm.Enabled = false
			end
			if blitzTrailRig and blitzTrailRig.Beam.Parent then
				blitzTrailRig.Beam.Enabled = false
			end
		end

		-- 1.05-2.10s: Colossal sweeping Detail_Shanks_GryphonDrawArc + 3 staggered Detail_Shanks_BlackRedBoltPillar cards
		if not gryphonDrawFired and elapsed >= 1.05 then
			gryphonDrawFired = true
			local dDir = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
			local arcStart = rig.RootPos + dDir * (2.0 * scaleUnit) + Vector3.new(0, 2.2 * scaleUnit, 0)
			local arcEnd = Vector3.new(targetGround.X, resolveFloor(ctx, targetGround) + 2.4 * scaleUnit, targetGround.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(arcStart, arcStart + dDir, Vector3.yAxis) * CFrame.Angles(math.rad(-68), 0, 0),
				VFXAssets.Textures.Detail_Shanks_GryphonDrawArc,
				32 * scaleUnit,
				16 * scaleUnit,
				{
					Name = "ShanksGryphonDrawArcCard",
					Color = Color3.fromRGB(240, 18, 36),
					DeepRimColor = Color3.fromRGB(14, 4, 8),
					Brightness = 4.2,
					StartScale = 0.85,
					EndScale = 1.15,
					TravelOffset = arcEnd - arcStart,
					LifeSec = 0.95,
					StartTransparency = 0.02,
				}
			)
		end

		for pIdx, pClock in ipairs(boltPillarClocks) do
			if not boltPillarsFired[pIdx] and elapsed >= pClock then
				boltPillarsFired[pIdx] = true
				local pFrac = (pIdx - 1) / 2
				local baseXZ = initRig.RootPos:Lerp(targetGround, 0.35 + pFrac * 0.65)
				local pFloor = resolveFloor(ctx, baseXZ)
				local pPos = Vector3.new(baseXZ.X, pFloor + 13 * scaleUnit, baseXZ.Z)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(pPos, pPos + rig.FlatFwd, Vector3.yAxis),
					VFXAssets.Textures.Detail_Shanks_BlackRedBoltPillar,
					9 * scaleUnit,
					26 * scaleUnit,
					{
						Name = "ShanksBlackRedBoltPillar_" .. tostring(pIdx),
						CrossPlanes = true,
						Color = crimson,
						DeepRimColor = Color3.fromRGB(14, 4, 8),
						Brightness = 4.2,
						StartScale = 0.88,
						EndScale = 1.08,
						LifeSec = 0.85,
						StartTransparency = 0.02,
					}
				)
			end
		end

		-- 1.36-2.30s: Colossal 34-stud horizontal crimson-black Mesh_SlashWaveWide + Black Haki lightning path
		if elapsed >= 1.36 and elapsed <= 2.30 then
			if not slashSpawned then
				slashSpawned = true
				slashDir = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
				local slashY = math.max(floorY + 2.2 * scaleUnit, rig.RootPos.Y + 0.35 * scaleUnit)
				slashStartPos = Vector3.new(rig.RootPos.X, slashY, rig.RootPos.Z) + slashDir * (2.5 * scaleUnit)
				local travelDist = math.max(
					22 * scaleUnit,
					Vector3.new(targetGround.X - slashStartPos.X, 0, targetGround.Z - slashStartPos.Z).Magnitude + 10 * scaleUnit
				)
				slashEndPos = slashStartPos + slashDir * travelDist

				local startCF = CFrame.lookAt(slashStartPos, slashStartPos + slashDir, Vector3.new(0, 1, 0))
				local outerMesh = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SlashWaveWide",
					Vector3.new(20 * scaleUnit, 0.85 * scaleUnit, 12 * scaleUnit),
					startCF,
					crimson,
					Enum.Material.Neon,
					0.16
				)
				local innerMesh = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SlashWaveWide",
					Vector3.new(17.5 * scaleUnit, 0.56 * scaleUnit, 10.2 * scaleUnit),
					startCF * CFrame.new(0, 0.04 * scaleUnit, 0.65 * scaleUnit),
					pitchBlack,
					Enum.Material.SmoothPlastic,
					0.08
				)
				slashOuterMesh = outerMesh
				slashInnerMesh = innerMesh
				slashHighlight = session.TrackHighlight(makeSafeHighlight(outerMesh, crimson, 0.88, paleCrimson, 0.16))
				slashLight = session.TrackLight(makeSafePointLight(outerMesh, crimson, 32 * scaleUnit, 1.55))

				-- Slash ribbon beam anchored behind crest
				local aL = Instance.new("Attachment")
				aL.Position = Vector3.new(-9.6 * scaleUnit, 0, 1.2 * scaleUnit)
				aL.Parent = outerMesh
				local aR = Instance.new("Attachment")
				aR.Position = Vector3.new(9.6 * scaleUnit, 0, 1.2 * scaleUnit)
				aR.Parent = outerMesh
				slashRibbonAttL = aL
				slashRibbonAttR = aR
				local rBeam = session.TrackBeam(makeSafeBeam(
					outerMesh,
					aL,
					aR,
					VFXAssets.Textures.Beam_SlashRibbon,
					ColorSequence.new(crimson, pitchBlack),
					8.5 * scaleUnit,
					8.5 * scaleUnit,
					0.58,
					NumberSequence.new(0.16)
				))
				rBeam.TextureMode = Enum.TextureMode.Stretch
				slashRibbonBeam = rBeam

				-- Ferocious trailing Black Lightning Core + Crimson Lightning Jagged ribbons
				local trailLeft = createCurveBeamRig(
					folder,
					"KamusariBlackLightningL",
					slashStartPos,
					slashStartPos,
					slashDir,
					VFXAssets.Textures.Beam_BlackLightningCore,
					ColorSequence.new(pureWhite),
					3.4 * scaleUnit,
					1.2 * scaleUnit,
					0
				)
				local trailRight = createCurveBeamRig(
					folder,
					"KamusariBlackLightningR",
					slashStartPos,
					slashStartPos,
					slashDir,
					VFXAssets.Textures.Beam_BlackLightningCore,
					ColorSequence.new(pureWhite),
					3.4 * scaleUnit,
					1.2 * scaleUnit,
					0
				)
				local trailJagged = createCurveBeamRig(
					folder,
					"KamusariCrimsonJagged",
					slashStartPos,
					slashStartPos,
					slashDir,
					VFXAssets.Textures.Beam_LightningJagged,
					ColorSequence.new(paleCrimson, crimson),
					2.4 * scaleUnit,
					0.9 * scaleUnit,
					0.65
				)
				session.TrackBeam(trailLeft.Beam)
				session.TrackBeam(trailRight.Beam)
				session.TrackBeam(trailJagged.Beam)
				slashBlackTrailA = trailLeft
				slashBlackTrailB = trailRight
				slashJaggedTrail = trailJagged

				slashBoltEm = session.TrackEmitter(makeContinuousEmitter(
					outerMesh,
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(pureWhite),
					NumberSequence.new(3.6 * scaleUnit, 0.5 * scaleUnit),
					32,
					NumberRange.new(8 * scaleUnit, 22 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.34,
					Vector2.new(180, 45)
				))

				emitDirectionalBurst(folder, slashStartPos, slashDir, VFXAssets.Textures.Ptc_CrescentSlash2D, 8, {
					Name = "KamusariLaunchCrescent",
					Color = ColorSequence.new(crimson, pitchBlack),
					Size = NumberSequence.new(9 * scaleUnit, 14 * scaleUnit),
					Speed = NumberRange.new(24 * scaleUnit, 42 * scaleUnit),
					Lifetime = NumberRange.new(0.20, 0.34),
					SpreadAngle = Vector2.new(22, 10),
					LightEmission = 0.78,
					Brightness = 3.8,
				})
				VFXToolkit.SpawnSakugaHitFlash(folder, slashStartPos + slashDir * (2.5 * scaleUnit), brightCrimson, 1.85 * scaleUnit)
				VFXToolkit.EmitSpriteBurst(folder, slashStartPos + slashDir * (3.0 * scaleUnit), VFXAssets.Textures.Canon_ConquerorHakiCross, 4, {
					Name = "KamusariLaunchHakiCross",
					Color = ColorSequence.new(brightCrimson, crimson),
					Size = NumberSequence.new(6.8 * scaleUnit, 11.5 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 10 * scaleUnit),
					Lifetime = NumberRange.new(0.24, 0.42),
					SpreadAngle = Vector2.new(75, 45),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
			end

			local flyU = easeOutCubic(VFXToolkit.SubProgress(elapsed, 1.36, 2.08))
			local fadeA = VFXToolkit.SubProgress(elapsed, 1.92, 2.30)
			local curPos = slashStartPos:Lerp(slashEndPos, flyU)
			local curCF = CFrame.lookAt(curPos, curPos + slashDir, Vector3.new(0, 1, 0))
			local curWidth = lerpNum(20, 34, flyU) * scaleUnit
			local curDepth = lerpNum(12, 20, flyU) * scaleUnit
			local slashRight = Vector3.new(-slashDir.Z, 0, slashDir.X)

			if slashOuterMesh and slashOuterMesh.Parent then
				slashOuterMesh.Size = Vector3.new(curWidth, lerpNum(0.85, 0.52, fadeA) * scaleUnit, curDepth)
				slashOuterMesh.CFrame = curCF
				slashOuterMesh.Transparency = lerpNum(0.16, 1, fadeA)
			end
			if slashRibbonAttL and slashRibbonAttL.Parent then
				slashRibbonAttL.Position = Vector3.new(-curWidth * 0.48, 0, 1.2 * scaleUnit)
			end
			if slashRibbonAttR and slashRibbonAttR.Parent then
				slashRibbonAttR.Position = Vector3.new(curWidth * 0.48, 0, 1.2 * scaleUnit)
			end
			if slashInnerMesh and slashInnerMesh.Parent then
				slashInnerMesh.Size = Vector3.new(curWidth * 0.88, lerpNum(0.56, 0.34, fadeA) * scaleUnit, curDepth * 0.84)
				slashInnerMesh.CFrame = curCF * CFrame.new(0, 0.04 * scaleUnit, 0.75 * scaleUnit)
				slashInnerMesh.Transparency = lerpNum(0.08, 1, fadeA)
			end
			slashHighlight = fadeAndDestroyHighlight(slashHighlight, 0.88, 0.16, VFXToolkit.SubProgress(elapsed, 1.85, 2.22))
			if slashLight then
				slashLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.55 * (1 - fadeA))
			end
			if slashBoltEm then
				slashBoltEm.Enabled = elapsed <= 2.04
			end
			if slashRibbonBeam and slashRibbonBeam.Parent then
				slashRibbonBeam.Transparency = NumberSequence.new(lerpNum(0.16, 1, fadeA))
			end

			local backPos = slashStartPos:Lerp(curPos, math.max(0, flyU - 0.45))
			if slashBlackTrailA and slashBlackTrailA.Anchor0.Parent and slashBlackTrailA.Anchor1.Parent then
				local p0 = curPos - slashRight * (curWidth * 0.36)
				local p1 = backPos - slashRight * (curWidth * 0.18)
				slashBlackTrailA.Anchor0.CFrame = safeLookCF(p0, slashDir)
				slashBlackTrailA.Anchor1.CFrame = safeLookCF(p1, slashDir)
				slashBlackTrailA.Beam.CurveSize0 = math.sin(elapsed * 24) * 3.5 * scaleUnit
				slashBlackTrailA.Beam.CurveSize1 = -slashBlackTrailA.Beam.CurveSize0
				slashBlackTrailA.Beam.Transparency = NumberSequence.new(lerpNum(0.06, 1, fadeA))
			end
			if slashBlackTrailB and slashBlackTrailB.Anchor0.Parent and slashBlackTrailB.Anchor1.Parent then
				local p0 = curPos + slashRight * (curWidth * 0.36)
				local p1 = backPos + slashRight * (curWidth * 0.18)
				slashBlackTrailB.Anchor0.CFrame = safeLookCF(p0, slashDir)
				slashBlackTrailB.Anchor1.CFrame = safeLookCF(p1, slashDir)
				slashBlackTrailB.Beam.CurveSize0 = math.cos(elapsed * 26) * 3.5 * scaleUnit
				slashBlackTrailB.Beam.CurveSize1 = -slashBlackTrailB.Beam.CurveSize0
				slashBlackTrailB.Beam.Transparency = NumberSequence.new(lerpNum(0.06, 1, fadeA))
			end
			if slashJaggedTrail and slashJaggedTrail.Anchor0.Parent and slashJaggedTrail.Anchor1.Parent then
				slashJaggedTrail.Anchor0.CFrame = safeLookCF(curPos + Vector3.new(0, 0.35 * scaleUnit, 0), slashDir)
				slashJaggedTrail.Anchor1.CFrame = safeLookCF(backPos + Vector3.new(0, 0.35 * scaleUnit, 0), slashDir)
				slashJaggedTrail.Beam.CurveSize0 = math.sin(elapsed * 32) * 4.2 * scaleUnit
				slashJaggedTrail.Beam.CurveSize1 = math.cos(elapsed * 28) * 4.2 * scaleUnit
				slashJaggedTrail.Beam.Transparency = NumberSequence.new(lerpNum(0.12, 1, fadeA))
			end

			for i, erTime in ipairs(slashEruptTimes) do
				if elapsed >= erTime and not slashEruptFired[i] then
					slashEruptFired[i] = true
					local frac = i / #slashEruptTimes
					local eruptPt = slashStartPos:Lerp(slashEndPos, frac * 0.92)
					local eruptFloor = resolveFloor(ctx, eruptPt)
					local sideSign = if i % 2 == 0 then 1 else -1
					VFXToolkit.SpawnLightningArcs(
						folder,
						Vector3.new(eruptPt.X, eruptFloor, eruptPt.Z),
						eruptPt + Vector3.new(0, (7 + i * 1.2) * scaleUnit, 0) + slashRight * (sideSign * 8 * scaleUnit),
						{
							ArcCount = 3,
							Color = pureWhite,
							CoreColor = pureWhite,
							Width = 1.65 * scaleUnit,
							Jitter = 2.6 * scaleUnit,
							LifeSec = 0.28,
							IsBlackCore = true,
						}
					)
					VFXToolkit.SpawnLightningArcs(
						folder,
						eruptPt - slashRight * (10 * scaleUnit),
						eruptPt + slashRight * (10 * scaleUnit) + Vector3.new(0, 2.5 * scaleUnit, 0),
						{
							ArcCount = 2,
							Color = crimson,
							CoreColor = paleCrimson,
							Width = 1.2 * scaleUnit,
							Jitter = 2.2 * scaleUnit,
							LifeSec = 0.24,
							IsBlackCore = false,
						}
					)
					emitDirectionalBurst(folder, eruptPt, slashDir, VFXAssets.Textures.Ptc_BlackFlashBolt, 10, {
						Name = "KamusariFlashBurst_" .. tostring(i),
						Color = ColorSequence.new(pureWhite),
						Size = NumberSequence.new(4.0 * scaleUnit, 0),
						Speed = NumberRange.new(12 * scaleUnit, 28 * scaleUnit),
						Lifetime = NumberRange.new(0.18, 0.34),
						SpreadAngle = Vector2.new(85, 55),
						LightEmission = 0.34,
					})
				end
			end

			if elapsed >= 1.64 and not groundImpactFired then
				groundImpactFired = true
				VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.2 * scaleUnit, 0), crimson, 2.3 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
					Radius = 17 * scaleUnit,
					PrimaryColor = crimson,
					SecondaryColor = brightCrimson,
					LifeSec = 1.45,
					RockCount = 10,
					LightningCount = 8,
					PlumeHeight = 32 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 3.8 * scaleUnit, 0), VFXAssets.Textures.Canon_ConquerorHakiCross, 6, {
					Name = "KamusariImpactHakiCross",
					Color = ColorSequence.new(brightCrimson, crimson),
					Size = NumberSequence.new(9.5 * scaleUnit, 16.0 * scaleUnit),
					Speed = NumberRange.new(3 * scaleUnit, 10 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.50),
					SpreadAngle = Vector2.new(135, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
			end
		elseif slashSpawned and not slashCleaned then
			slashCleaned = true
			if slashBoltEm then
				slashBoltEm.Enabled = false
			end
			if slashRibbonBeam and slashRibbonBeam.Parent then
				slashRibbonBeam.Enabled = false
			end
			if slashBlackTrailA and slashBlackTrailA.Beam.Parent then
				slashBlackTrailA.Beam.Enabled = false
			end
			if slashBlackTrailB and slashBlackTrailB.Beam.Parent then
				slashBlackTrailB.Beam.Enabled = false
			end
			if slashJaggedTrail and slashJaggedTrail.Beam.Parent then
				slashJaggedTrail.Beam.Enabled = false
			end
			if slashOuterMesh and slashOuterMesh.Parent then
				slashOuterMesh.Transparency = 1
			end
			if slashInnerMesh and slashInnerMesh.Parent then
				slashInnerMesh.Transparency = 1
			end
			if slashLight then
				slashLight.Brightness = 0
			end
			if slashHighlight and slashHighlight.Parent then
				slashHighlight:Destroy()
				slashHighlight = nil
			end
		end
	end)
end

-- ============================================================================
-- 6. OP_Shanks_Evo: Emperor Peak: Sovereign Gryphon (Duration = 3.70s)
-- ============================================================================
local SHANKS_EVO_DURATION = 3.70

local function computeShanksEvoPose(
	_unitId: string,
	elapsed: number,
	dur: number,
	rigScale: number
): (R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local rawT = math.clamp(elapsed, 0, safeDur)
	local t = rawT * (SHANKS_EVO_DURATION / safeDur)
	local liveW = entryExitEnvelope(rawT, safeDur)

	local breath = math.sin(t * 5.6) * liveW
	local hakiHum = math.sin(t * 20.0) * 1.2 * liveW

	local poseRegal = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.04, 0),
		Root = Vector3.new(-2, 6, 0),
		Waist = Vector3.new(-6 + breath * 1.0, 18, 0),
		Neck = Vector3.new(8 - breath * 0.5, -16, 0),
		LeftShoulder = Vector3.new(-12 + breath * 0.6, -10, -16),
		LeftElbow = Vector3.new(26, 0, 0),
		RightShoulder = Vector3.new(56 + hakiHum * 0.4, 30, 14),
		RightElbow = Vector3.new(64, 0, 0),
		RightWrist = Vector3.new(6, -12, 8),
		LeftHip = Vector3.new(16, 6, -6),
		LeftKnee = Vector3.new(-20, 0, 0),
		RightHip = Vector3.new(-12, -6, 6),
		RightKnee = Vector3.new(-16, 0, 0),
	})

	local poseXWindup1 = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.06, 0),
		Root = Vector3.new(4, -6, 0),
		Waist = Vector3.new(-10, -36, -6),
		Neck = Vector3.new(12, 32, 0),
		LeftShoulder = Vector3.new(-18, -14, -22),
		LeftElbow = Vector3.new(32, 0, 0),
		RightShoulder = Vector3.new(128, -32, 42),
		RightElbow = Vector3.new(22, 0, 0),
		LeftHip = Vector3.new(26, 6, -8),
		LeftKnee = Vector3.new(-48, 0, 0),
		RightHip = Vector3.new(8, -6, 8),
		RightKnee = Vector3.new(-24, 0, 0),
	})

	local poseXSlash1 = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.04, 0),
		Root = Vector3.new(-8, 8, 0),
		Waist = Vector3.new(-22, 44, 8),
		Neck = Vector3.new(24, -36, 0),
		LeftShoulder = Vector3.new(-22, -16, -24),
		LeftElbow = Vector3.new(36, 0, 0),
		RightShoulder = Vector3.new(28, 48, -28),
		RightElbow = Vector3.new(16, 0, 0),
		RightWrist = Vector3.new(0, -18, -14),
		LeftHip = Vector3.new(22, 6, -8),
		LeftKnee = Vector3.new(-42, 0, 0),
		RightHip = Vector3.new(-10, -6, 8),
		RightKnee = Vector3.new(-28, 0, 0),
	})

	local poseXPrep2 = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.05, 0),
		Root = Vector3.new(-6, 10, 0),
		Waist = Vector3.new(-16, 48, 10),
		Neck = Vector3.new(18, -40, 0),
		LeftShoulder = Vector3.new(-22, -16, -24),
		LeftElbow = Vector3.new(36, 0, 0),
		RightShoulder = Vector3.new(22, 56, -34),
		RightElbow = Vector3.new(22, 0, 0),
		LeftHip = Vector3.new(24, 6, -8),
		LeftKnee = Vector3.new(-44, 0, 0),
		RightHip = Vector3.new(-12, -6, 8),
		RightKnee = Vector3.new(-26, 0, 0),
	})

	local poseXSlash2 = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.06, 0),
		Root = Vector3.new(-6, -10, 0),
		Waist = Vector3.new(-18, 38, -8),
		Neck = Vector3.new(20, -30, 0),
		LeftShoulder = Vector3.new(-18, -14, -22),
		LeftElbow = Vector3.new(32, 0, 0),
		RightShoulder = Vector3.new(118, -38, 48),
		RightElbow = Vector3.new(14, 0, 0),
		RightWrist = Vector3.new(4, -20, 16),
		LeftHip = Vector3.new(28, 6, -8),
		LeftKnee = Vector3.new(-44, 0, 0),
		RightHip = Vector3.new(-8, -6, 8),
		RightKnee = Vector3.new(-22, 0, 0),
	})

	local poseCommandThrust = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.02, 0),
		Root = Vector3.new(-6, 4, 0),
		Waist = Vector3.new(-20 + hakiHum * 0.5, -14, 0),
		Neck = Vector3.new(22, 12, 0),
		LeftShoulder = Vector3.new(-18, -14, -20),
		LeftElbow = Vector3.new(30, 0, 0),
		RightShoulder = Vector3.new(92, -6, 4),
		RightElbow = Vector3.new(8, 0, 0),
		RightWrist = Vector3.new(14, 0, 0),
		LeftHip = Vector3.new(20, 6, -8),
		LeftKnee = Vector3.new(-36, 0, 0),
		RightHip = Vector3.new(-16, -6, 8),
		RightKnee = Vector3.new(-26, 0, 0),
	})

	local posePlantLand = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.14, 0),
		Root = Vector3.new(-4, 0, 0),
		Waist = Vector3.new(-16 + breath * 1.0, 8, 0),
		Neck = Vector3.new(18 - breath * 0.5, -8, 0),
		LeftShoulder = Vector3.new(-8 + breath * 0.6, -8, -12),
		LeftElbow = Vector3.new(22, 0, 0),
		RightShoulder = Vector3.new(36, 8, 12),
		RightElbow = Vector3.new(22, 0, 0),
		RightWrist = Vector3.new(-18, 0, 0),
		LeftHip = Vector3.new(24, 6, -8),
		LeftKnee = Vector3.new(-34, 0, 0),
		LeftAnkle = Vector3.new(10, 0, 0),
		RightHip = Vector3.new(-18, -6, 8),
		RightKnee = Vector3.new(-24, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	local pose: R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	local hAt185 = 3.2 + math.sin((1.85 - 1.22) * 12) * 0.14
	if t <= 1.02 then
		local stanceA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.00, 0.55))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseRegal, stanceA)
		lungeZ = lerpNum(0, -0.8, stanceA)
	elseif t <= 1.22 then
		local upA = easeOutCubic(VFXToolkit.SubProgress(t, 1.02, 1.22))
		pose = VFXToolkit.LerpPose(poseRegal, poseXWindup1, upA)
		hoverY = lerpNum(0, 3.2, upA)
		lungeZ = lerpNum(-0.8, -2.0, upA)
	elseif t <= 1.44 then
		local slash1A = easeOutCubic(VFXToolkit.SubProgress(t, 1.22, 1.40))
		pose = VFXToolkit.LerpPose(poseXWindup1, poseXSlash1, slash1A)
		hoverY = 3.2 + math.sin((t - 1.22) * 12) * 0.14
		lungeZ = lerpNum(-2.0, -2.2, slash1A)
	elseif t <= 1.56 then
		local prep2A = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.44, 1.56))
		pose = VFXToolkit.LerpPose(poseXSlash1, poseXPrep2, prep2A)
		hoverY = 3.2 + math.sin((t - 1.22) * 12) * 0.14
		lungeZ = -2.2
	elseif t <= 1.85 then
		local slash2A = easeOutCubic(VFXToolkit.SubProgress(t, 1.56, 1.76))
		pose = VFXToolkit.LerpPose(poseXPrep2, poseXSlash2, slash2A)
		hoverY = 3.2 + math.sin((t - 1.22) * 12) * 0.14
		lungeZ = -2.2
	elseif t <= 2.25 then
		local cmdA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.85, 2.08))
		pose = VFXToolkit.LerpPose(poseXSlash2, poseCommandThrust, cmdA)
		hoverY = lerpNum(hAt185, 3.0, cmdA)
		lungeZ = lerpNum(-2.2, -2.8, cmdA)
	elseif t <= 2.95 then
		local landA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.25, 2.75))
		pose = VFXToolkit.LerpPose(poseCommandThrust, posePlantLand, landA)
		hoverY = lerpNum(3.0, 0, landA)
		lungeZ = lerpNum(-2.8, -1.6, landA)
	else
		local exitA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.95, SHANKS_EVO_DURATION))
		pose = VFXToolkit.LerpPose(posePlantLand, VFXToolkit.NeutralPose(), exitA)
		lungeZ = lerpNum(-1.6, 0, exitA)
	end

	return finalizePose(pose, hoverY, lungeZ, rawT, safeDur, rigScale)
end

local function playShanksEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "OP_ShanksEvo_SovereignGryphonVFX", SHANKS_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 14 * scaleUnit, 50)
	local targetAirPos = targetGround + Vector3.new(0, 3.8 * scaleUnit, 0)

	local crimson = Color3.fromRGB(245, 16, 38)
	local brightRed = Color3.fromRGB(255, 65, 70)
	local paleCrimson = Color3.fromRGB(255, 165, 175)
	local imperialGold = Color3.fromRGB(255, 195, 28)
	local darkCore = Color3.fromRGB(10, 4, 8)
	local abyssBlack = Color3.fromRGB(8, 3, 8)
	local pureWhite = Color3.new(1, 1, 1)

	-- Window 1: Layered Haki shockwaves + BlackLightningCore arcs (0.12-1.02s)
	local skySplitFired = false
	local twinXCardFired = false
	local talonImpactFired = false
	local hakiSpawned = false
	local hakiCleaned = false
	local hakiAnchor: Part? = nil
	local hakiRingEm: ParticleEmitter? = nil
	local hakiBoltEm: ParticleEmitter? = nil
	local hakiLight: PointLight? = nil
	local hakiArcClocks = { 0.16, 0.44, 0.72 }
	local hakiArcsFired = { false, false, false }

	-- Window 2: Twin intersecting X-slashes at target (1.22s & 1.56s, blazing until 2.25s)
	local x1Fired = false
	local x2Fired = false
	local xMarkSpawned = false
	local xMarkCleaned = false
	local x1Outer: BasePart? = nil
	local x1Inner: BasePart? = nil
	local x2Outer: BasePart? = nil
	local x2Inner: BasePart? = nil
	local xMarkLight: PointLight? = nil

	-- Window 3: Soaring 22-stud crimson-black Mesh_EnergyWingPair Gryphon (1.82-2.72s)
	local gryphonSpawned = false
	local gryphonCleaned = false
	local gryphonLaunchPos = initRig.RootPos
	local gryphonEndPos = targetGround + Vector3.new(0, 2.0 * scaleUnit, 0)
	local gryphonFlightDir = resolveHorizDir(initRig.RootPos, targetGround, initRig.FlatFwd)
	local gryphonOuterWings: BasePart? = nil
	local gryphonInnerWings: BasePart? = nil
	local gryphonCoreCone: BasePart? = nil
	local gryphonHighlight: Highlight? = nil
	local gryphonLight: PointLight? = nil
	local gryphonBoltEm: ParticleEmitter? = nil
	local wingBlackL: CurveBeamRig? = nil
	local wingBlackR: CurveBeamRig? = nil
	local wingFlameL: CurveBeamRig? = nil
	local wingFlameR: CurveBeamRig? = nil
	local gryphonDetonated = false

	local function spawnXBar(tag: string, rollDeg: number, spawnPos: Vector3, fwdDir: Vector3): (BasePart, BasePart)
		local barCF = CFrame.lookAt(spawnPos, spawnPos + fwdDir, safeUp(fwdDir)) * CFrame.Angles(0, 0, math.rad(rollDeg))
		local outer = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_SlashCrescent",
			Vector3.new(13.5 * scaleUnit, 0.72 * scaleUnit, 6.4 * scaleUnit),
			barCF,
			brightRed,
			Enum.Material.Neon,
			0.14
		)
		local inner = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_SlashCrescent",
			Vector3.new(11.6 * scaleUnit, 0.45 * scaleUnit, 5.2 * scaleUnit),
			barCF * CFrame.new(0, 0, 0.25 * scaleUnit),
			darkCore,
			Enum.Material.SmoothPlastic,
			0.06
		)
		outer.Name = "ShanksXBarOuter_" .. tag
		inner.Name = "ShanksXBarInner_" .. tag
		return outer, inner
	end

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local floorY = resolveFloor(ctx, rig.RootPos)

		-- 0.25s: High overhead Detail_ShanksEvo_EmperorSkySplit
		if not skySplitFired and elapsed >= 0.25 then
			skySplitFired = true
			local skyPos = Vector3.new(targetGround.X, resolveFloor(ctx, targetGround) + 22 * scaleUnit, targetGround.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(skyPos, skyPos + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_ShanksEvo_EmperorSkySplit,
				44 * scaleUnit,
				16 * scaleUnit,
				{
					Name = "ShanksEvoEmperorSkySplit",
					Color = imperialGold,
					DeepRimColor = Color3.fromRGB(14, 4, 8),
					Brightness = 3.9,
					StartScale = 0.90,
					EndScale = 1.12,
					LifeSec = 1.65,
					StartTransparency = 0.02,
				}
			)
		end

		-- 1.10s: Twin X Cross Slash Sakuga card
		if not twinXCardFired and elapsed >= 1.10 then
			twinXCardFired = true
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(targetAirPos, targetAirPos + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_ShanksEvo_TwinXCrossSlash,
				26 * scaleUnit,
				26 * scaleUnit,
				{
					Name = "ShanksEvoTwinXCrossSlash",
					CrossPlanes = true,
					Color = brightRed,
					DeepRimColor = abyssBlack,
					Brightness = 4.2,
					StartScale = 0.88,
					EndScale = 1.10,
					LifeSec = 0.95,
					StartTransparency = 0.02,
				}
			)
		end

		-- 2.15s: Gryphon Talon Impact Sakuga card
		if not talonImpactFired and elapsed >= 2.15 then
			talonImpactFired = true
			local talonPos = targetGround + Vector3.new(0, 8 * scaleUnit, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(talonPos, talonPos + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_ShanksEvo_GryphonTalonImpact,
				24 * scaleUnit,
				24 * scaleUnit,
				{
					Name = "ShanksEvoGryphonTalonImpact",
					CrossPlanes = true,
					Color = brightRed,
					DeepRimColor = abyssBlack,
					Brightness = 4.2,
					StartScale = 0.88,
					EndScale = 1.12,
					LifeSec = 1.05,
					StartTransparency = 0.02,
				}
			)
		end

		-- 0.12-1.02s: Heavy Conqueror Haki rings + BlackLightningCore arcs
		if elapsed >= 0.12 and elapsed <= 1.02 then
			if not hakiSpawned then
				hakiSpawned = true
				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"ShanksEvoHakiAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rig.RootPos.X, floorY + 0.18, rig.RootPos.Z),
					crimson,
					Enum.Material.SmoothPlastic,
					1
				)
				hakiAnchor = anchor
				hakiLight = session.TrackLight(makeSafePointLight(anchor, crimson, 24 * scaleUnit, 1.38))

				local rEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_HakiWaveRing,
					ColorSequence.new(brightRed, darkCore),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 2.5 * scaleUnit),
						NumberSequenceKeypoint.new(0.55, 13.5 * scaleUnit),
						NumberSequenceKeypoint.new(1, 21.0 * scaleUnit),
					}),
					10,
					NumberRange.new(0.3 * scaleUnit, 1.0 * scaleUnit),
					NumberRange.new(0.32, 0.48),
					0.46,
					Vector2.new(0, 0)
				))
				rEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
				hakiRingEm = rEm

				hakiBoltEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(pureWhite),
					NumberSequence.new(2.6 * scaleUnit, 0.4 * scaleUnit),
					20,
					NumberRange.new(7 * scaleUnit, 16 * scaleUnit),
					NumberRange.new(0.14, 0.26),
					0.34,
					Vector2.new(180, 180)
				))
			end

			if hakiAnchor and hakiAnchor.Parent then
				hakiAnchor.CFrame = CFrame.new(rig.RootPos.X, floorY + 0.18, rig.RootPos.Z)
			end
			for i, aTime in ipairs(hakiArcClocks) do
				if elapsed >= aTime and not hakiArcsFired[i] then
					hakiArcsFired[i] = true
					local fCenter = Vector3.new(rig.RootPos.X, floorY + 0.14, rig.RootPos.Z)
					spawnShockRingPulse(
						folder,
						fCenter,
						3.4 * scaleUnit,
						(16 + i * 3.5) * scaleUnit,
						0.30 * scaleUnit,
						crimson,
						0.16,
						0.36
					)
					local sideAng = i * 2.1
					local arcEnd = fCenter + Vector3.new(math.cos(sideAng), 0, math.sin(sideAng)) * (8.5 * scaleUnit)
					VFXToolkit.SpawnLightningArcs(folder, rig.RootPos + Vector3.new(0, 1.8 * scaleUnit, 0), arcEnd, {
						ArcCount = 3,
						Color = pureWhite,
						CoreColor = pureWhite,
						Width = 1.05 * scaleUnit,
						Jitter = 1.9 * scaleUnit,
						LifeSec = 0.26,
						IsBlackCore = true,
					})
				end
			end
		elseif hakiSpawned and not hakiCleaned then
			hakiCleaned = true
			if hakiRingEm then
				hakiRingEm.Enabled = false
			end
			if hakiBoltEm then
				hakiBoltEm.Enabled = false
			end
			if hakiLight then
				hakiLight.Brightness = 0
			end
		end

		-- 1.22s & 1.56s: Twin intersecting crimson Mesh_SlashCrescent X-slashes (+42 / -42 deg) blazing at target
		local slashFwd = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
		if elapsed >= 1.22 and not x1Fired then
			x1Fired = true
			xMarkSpawned = true
			VFXToolkit.SpawnSlashWave3D(folder, rHandPos + slashFwd * (1.2 * scaleUnit), slashFwd, {
				WideWave = false,
				Color = brightRed,
				RimColor = darkCore,
				Width = 10.5 * scaleUnit,
				Range = math.max(10 * scaleUnit, (targetAirPos - rHandPos).Magnitude),
				RollDeg = 42,
				TravelSec = 0.24,
				TextureId = VFXAssets.Textures.Beam_SlashRibbon,
			})
			x1Outer, x1Inner = spawnXBar("1", 42, targetAirPos, slashFwd)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetAirPos, crimson, 1.85 * scaleUnit)
			VFXToolkit.EmitSpriteBurst(folder, targetAirPos, VFXAssets.Textures.Canon_ConquerorHakiCross, 4, {
				Name = "ShanksX1HakiCross",
				Color = ColorSequence.new(imperialGold, crimson),
				Size = NumberSequence.new(7.4 * scaleUnit, 12.2 * scaleUnit),
				Speed = NumberRange.new(2 * scaleUnit, 8 * scaleUnit),
				Lifetime = NumberRange.new(0.24, 0.40),
				SpreadAngle = Vector2.new(95, 65),
				LightEmission = 0.80,
				Brightness = 4.2,
			})
			local xCarrier = VFXToolkit.MakeSafePart(
				folder,
				"ShanksEvoXMarkLight",
				Enum.PartType.Ball,
				Vector3.new(0.2, 0.2, 0.2),
				CFrame.new(targetAirPos),
				brightRed,
				Enum.Material.SmoothPlastic,
				1
			)
			xMarkLight = session.TrackLight(makeSafePointLight(xCarrier, brightRed, 24 * scaleUnit, 1.35))
			emitDirectionalBurst(folder, targetAirPos, slashFwd, VFXAssets.Textures.Ptc_BlackFlashBolt, 10, {
				Name = "ShanksX1FlashBurst",
				Color = ColorSequence.new(pureWhite),
				Size = NumberSequence.new(3.2 * scaleUnit, 0),
				Speed = NumberRange.new(10 * scaleUnit, 22 * scaleUnit),
				Lifetime = NumberRange.new(0.18, 0.30),
				SpreadAngle = Vector2.new(90, 90),
				LightEmission = 0.34,
			})
		end

		if elapsed >= 1.56 and not x2Fired then
			x2Fired = true
			VFXToolkit.SpawnSlashWave3D(folder, rHandPos + slashFwd * (1.2 * scaleUnit), slashFwd, {
				WideWave = false,
				Color = brightRed,
				RimColor = darkCore,
				Width = 10.5 * scaleUnit,
				Range = math.max(10 * scaleUnit, (targetAirPos - rHandPos).Magnitude),
				RollDeg = -42,
				TravelSec = 0.24,
				TextureId = VFXAssets.Textures.Beam_SlashRibbon,
			})
			x2Outer, x2Inner = spawnXBar("2", -42, targetAirPos, slashFwd)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetAirPos, imperialGold, 2.0 * scaleUnit)
			VFXToolkit.EmitSpriteBurst(folder, targetAirPos, VFXAssets.Textures.Canon_ConquerorHakiCross, 5, {
				Name = "ShanksX2HakiCross",
				Color = ColorSequence.new(brightRed, imperialGold),
				Size = NumberSequence.new(8.2 * scaleUnit, 13.5 * scaleUnit),
				Speed = NumberRange.new(2 * scaleUnit, 9 * scaleUnit),
				Lifetime = NumberRange.new(0.24, 0.42),
				SpreadAngle = Vector2.new(105, 75),
				LightEmission = 0.80,
				Brightness = 4.2,
			})
			emitDirectionalBurst(folder, targetAirPos, slashFwd, VFXAssets.Textures.Ptc_BlackFlashBolt, 12, {
				Name = "ShanksX2FlashBurst",
				Color = ColorSequence.new(pureWhite),
				Size = NumberSequence.new(3.6 * scaleUnit, 0),
				Speed = NumberRange.new(12 * scaleUnit, 26 * scaleUnit),
				Lifetime = NumberRange.new(0.18, 0.32),
				SpreadAngle = Vector2.new(90, 90),
				LightEmission = 0.34,
			})
		end

		if elapsed >= 1.22 and elapsed <= 2.34 then
			local xPulse = 1 + math.sin(elapsed * 22) * 0.06
			local xFade = VFXToolkit.SubProgress(elapsed, 2.15, 2.34)
			if x1Outer and x1Outer.Parent then
				x1Outer.Size = Vector3.new(13.5 * xPulse * scaleUnit, 0.72 * scaleUnit, 6.4 * xPulse * scaleUnit)
				x1Outer.Transparency = lerpNum(0.14, 1, xFade)
			end
			if x1Inner and x1Inner.Parent then
				x1Inner.Size = Vector3.new(11.6 * xPulse * scaleUnit, 0.45 * scaleUnit, 5.2 * xPulse * scaleUnit)
				x1Inner.Transparency = lerpNum(0.06, 1, xFade)
			end
			if x2Outer and x2Outer.Parent then
				x2Outer.Size = Vector3.new(13.5 * xPulse * scaleUnit, 0.72 * scaleUnit, 6.4 * xPulse * scaleUnit)
				x2Outer.Transparency = lerpNum(0.14, 1, xFade)
			end
			if x2Inner and x2Inner.Parent then
				x2Inner.Size = Vector3.new(11.6 * xPulse * scaleUnit, 0.45 * scaleUnit, 5.2 * xPulse * scaleUnit)
				x2Inner.Transparency = lerpNum(0.06, 1, xFade)
			end
			if xMarkLight then
				xMarkLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.35 * (1 - xFade))
			end
		elseif xMarkSpawned and not xMarkCleaned then
			xMarkCleaned = true
			if x1Outer and x1Outer.Parent then
				x1Outer.Transparency = 1
			end
			if x1Inner and x1Inner.Parent then
				x1Inner.Transparency = 1
			end
			if x2Outer and x2Outer.Parent then
				x2Outer.Transparency = 1
			end
			if x2Inner and x2Inner.Parent then
				x2Inner.Transparency = 1
			end
			if xMarkLight then
				xMarkLight.Brightness = 0
			end
		end

		-- 1.82-2.72s: Colossal 22-stud crimson-black Mesh_EnergyWingPair Gryphon manifestation blitzing through X-mark
		if elapsed >= 1.82 and elapsed <= 2.72 then
			if not gryphonSpawned then
				gryphonSpawned = true
				local horizAim = resolveHorizDir(rHandPos, targetGround, rig.FlatFwd)
				gryphonLaunchPos = rHandPos + horizAim * (2.0 * scaleUnit)
				gryphonEndPos = targetGround + horizAim * (3.5 * scaleUnit) + Vector3.new(0, 1.8 * scaleUnit, 0)
				local fullVec = gryphonEndPos - gryphonLaunchPos
				gryphonFlightDir = if fullVec.Magnitude > 0.1 then fullVec.Unit else horizAim

				local initCF = safeLookCF(gryphonLaunchPos, gryphonFlightDir)
				local outerW = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_EnergyWingPair",
					Vector3.new(6.0 * scaleUnit, 5.2 * scaleUnit, 2.2 * scaleUnit),
					initCF,
					crimson,
					Enum.Material.SmoothPlastic,
					0.08
				)
				local innerW = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_EnergyWingPair",
					Vector3.new(4.8 * scaleUnit, 4.15 * scaleUnit, 1.75 * scaleUnit),
					initCF * CFrame.new(0, 0, 0.28 * scaleUnit),
					abyssBlack,
					Enum.Material.SmoothPlastic,
					0.08
				)
				local coreCone = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_WindCone",
					Vector3.new(2.6 * scaleUnit, 2.6 * scaleUnit, 6.2 * scaleUnit),
					initCF,
					crimson,
					Enum.Material.Neon,
					0.24
				)
				gryphonOuterWings = outerW
				gryphonInnerWings = innerW
				gryphonCoreCone = coreCone
				gryphonHighlight = session.TrackHighlight(makeSafeHighlight(outerW, crimson, 0.88, imperialGold, 0.06))
				gryphonLight = session.TrackLight(makeSafePointLight(outerW, crimson, 36 * scaleUnit, 1.60))

				gryphonBoltEm = session.TrackEmitter(makeContinuousEmitter(
					outerW,
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(pureWhite),
					NumberSequence.new(3.4 * scaleUnit, 0.5 * scaleUnit),
					34,
					NumberRange.new(8 * scaleUnit, 24 * scaleUnit),
					NumberRange.new(0.16, 0.28),
					0.34,
					Vector2.new(180, 180)
				))

				local bL = createCurveBeamRig(
					folder,
					"GryphonWingBlackL",
					gryphonLaunchPos,
					gryphonLaunchPos,
					gryphonFlightDir,
					VFXAssets.Textures.Beam_BlackLightningCore,
					ColorSequence.new(pureWhite),
					3.0 * scaleUnit,
					0.9 * scaleUnit,
					0
				)
				local bR = createCurveBeamRig(
					folder,
					"GryphonWingBlackR",
					gryphonLaunchPos,
					gryphonLaunchPos,
					gryphonFlightDir,
					VFXAssets.Textures.Beam_BlackLightningCore,
					ColorSequence.new(pureWhite),
					3.0 * scaleUnit,
					0.9 * scaleUnit,
					0
				)
				local fL = createCurveBeamRig(
					folder,
					"GryphonWingFlameL",
					gryphonLaunchPos,
					gryphonLaunchPos,
					gryphonFlightDir,
					VFXAssets.Textures.Beam_AnimeFlame,
					ColorSequence.new(brightRed, imperialGold),
					3.8 * scaleUnit,
					0.9 * scaleUnit,
					0.80
				)
				local fR = createCurveBeamRig(
					folder,
					"GryphonWingFlameR",
					gryphonLaunchPos,
					gryphonLaunchPos,
					gryphonFlightDir,
					VFXAssets.Textures.Beam_AnimeFlame,
					ColorSequence.new(brightRed, imperialGold),
					3.8 * scaleUnit,
					0.9 * scaleUnit,
					0.80
				)
				VFXToolkit.EmitSpriteBurst(folder, gryphonLaunchPos + gryphonFlightDir * (2.5 * scaleUnit), VFXAssets.Textures.Canon_GryphonCrestBurst, 5, {
					Name = "GryphonLaunchCrest",
					Color = ColorSequence.new(imperialGold, crimson),
					Size = NumberSequence.new(7.5 * scaleUnit, 12.5 * scaleUnit),
					Speed = NumberRange.new(8 * scaleUnit, 18 * scaleUnit),
					Lifetime = NumberRange.new(0.24, 0.42),
					SpreadAngle = Vector2.new(65, 45),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
				VFXToolkit.EmitSpriteBurst(folder, gryphonLaunchPos + gryphonFlightDir * (2.0 * scaleUnit), VFXAssets.Textures.Canon_FirePhoenixWings, 4, {
					Name = "GryphonLaunchPhoenixWings",
					Color = ColorSequence.new(imperialGold, crimson),
					Size = NumberSequence.new(6.8 * scaleUnit, 11.2 * scaleUnit),
					Speed = NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					Lifetime = NumberRange.new(0.22, 0.38),
					SpreadAngle = Vector2.new(55, 35),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
				session.TrackBeam(bL.Beam)
				session.TrackBeam(bR.Beam)
				session.TrackBeam(fL.Beam)
				session.TrackBeam(fR.Beam)
				wingBlackL = bL
				wingBlackR = bR
				wingFlameL = fL
				wingFlameR = fR
			end

			local expandA = easeOutCubic(VFXToolkit.SubProgress(elapsed, 1.82, 2.02))
			local blitzU = easeInCubic(VFXToolkit.SubProgress(elapsed, 1.88, 2.30))
			local fadeA = VFXToolkit.SubProgress(elapsed, 2.40, 2.72)
			local curPos = gryphonLaunchPos:Lerp(gryphonEndPos, blitzU)
			local flap = math.sin(math.max(0, elapsed - 1.82) * 24)
			local flapPitch = flap * 0.07 * expandA
			local flapRoll = flap * 0.12 * expandA
			local baseFlightCF = safeLookCF(curPos, gryphonFlightDir)
			local wingCF = baseFlightCF * CFrame.Angles(flapPitch, 0, flapRoll)

			local wingSpan = lerpNum(6.0, 16.0, expandA) * scaleUnit
			local wingHeight = (lerpNum(5.2, 14.0, expandA) + flap * 0.9 * expandA) * scaleUnit
			local wingDepth = lerpNum(2.2, 6.0, expandA) * scaleUnit

			if gryphonOuterWings and gryphonOuterWings.Parent then
				gryphonOuterWings.Size = Vector3.new(wingSpan, math.max(1.5 * scaleUnit, wingHeight), wingDepth)
				gryphonOuterWings.CFrame = wingCF
				gryphonOuterWings.Transparency = lerpNum(0.08, 1, fadeA)
			end
			if gryphonInnerWings and gryphonInnerWings.Parent then
				gryphonInnerWings.Size = Vector3.new(wingSpan * 0.84, math.max(1.2 * scaleUnit, wingHeight * 0.80), wingDepth * 0.78)
				gryphonInnerWings.CFrame = wingCF * CFrame.new(0, 0, 0.35 * scaleUnit)
				gryphonInnerWings.Transparency = lerpNum(0.08, 1, fadeA)
			end
			if gryphonCoreCone and gryphonCoreCone.Parent then
				local coneScale = lerpNum(1.0, 1.45, expandA)
				gryphonCoreCone.Size = Vector3.new(3.2 * coneScale * scaleUnit, 3.2 * coneScale * scaleUnit, 7.6 * coneScale * scaleUnit)
				gryphonCoreCone.CFrame = baseFlightCF
				gryphonCoreCone.Transparency = lerpNum(0.24, 1, fadeA)
			end
			gryphonHighlight = fadeAndDestroyHighlight(gryphonHighlight, 0.88, 0.06, VFXToolkit.SubProgress(elapsed, 2.34, 2.66))
			if gryphonLight then
				gryphonLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.60 * (1 - fadeA))
			end
			if gryphonBoltEm then
				gryphonBoltEm.Enabled = elapsed <= 2.36
			end

			local rightAxis = wingCF.RightVector
			local tipOffset = wingSpan * 0.44
			local tailDist = lerpNum(3.0, 12.0, blitzU) * scaleUnit
			local tipL = curPos - rightAxis * tipOffset
			local tipR = curPos + rightAxis * tipOffset
			local tailL = tipL - gryphonFlightDir * tailDist + rightAxis * (1.8 * scaleUnit)
			local tailR = tipR - gryphonFlightDir * tailDist - rightAxis * (1.8 * scaleUnit)

			local function updateFeatherBeam(rigPair: CurveBeamRig?, p0: Vector3, p1: Vector3, waveAmp: number)
				if rigPair and rigPair.Anchor0.Parent and rigPair.Anchor1.Parent then
					rigPair.Anchor0.CFrame = safeLookCF(p0, gryphonFlightDir)
					rigPair.Anchor1.CFrame = safeLookCF(p1, gryphonFlightDir)
					rigPair.Beam.CurveSize0 = waveAmp
					rigPair.Beam.CurveSize1 = -waveAmp
					rigPair.Beam.Transparency = NumberSequence.new(lerpNum(0.10, 1, fadeA))
				end
			end
			updateFeatherBeam(wingBlackL, tipL, tailL, flap * 2.2 * scaleUnit)
			updateFeatherBeam(wingBlackR, tipR, tailR, -flap * 2.2 * scaleUnit)
			updateFeatherBeam(wingFlameL, tipL - Vector3.new(0, 0.25 * scaleUnit, 0), tailL - Vector3.new(0, 0.4 * scaleUnit, 0), -flap * 1.6 * scaleUnit)
			updateFeatherBeam(wingFlameR, tipR - Vector3.new(0, 0.25 * scaleUnit, 0), tailR - Vector3.new(0, 0.4 * scaleUnit, 0), flap * 1.6 * scaleUnit)

			if elapsed >= 2.24 and not gryphonDetonated then
				gryphonDetonated = true
				VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.6 * scaleUnit, 0), imperialGold, 2.6 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
					Radius = 21 * scaleUnit,
					PrimaryColor = crimson,
					SecondaryColor = imperialGold,
					LifeSec = 1.50,
					RockCount = 11,
					LightningCount = 10,
					PlumeHeight = 38 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 4.2 * scaleUnit, 0), VFXAssets.Textures.Canon_GryphonCrestBurst, 6, {
					Name = "GryphonImpactCrestBurst",
					Color = ColorSequence.new(imperialGold, crimson),
					Size = NumberSequence.new(10.5 * scaleUnit, 17.0 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.50),
					SpreadAngle = Vector2.new(145, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 3.4 * scaleUnit, 0), VFXAssets.Textures.Canon_ConquerorHakiCross, 5, {
					Name = "GryphonImpactHakiCross",
					Color = ColorSequence.new(brightRed, imperialGold),
					Size = NumberSequence.new(9.5 * scaleUnit, 15.5 * scaleUnit),
					Speed = NumberRange.new(3 * scaleUnit, 10 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.48),
					SpreadAngle = Vector2.new(140, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
			end
		elseif gryphonSpawned and not gryphonCleaned then
			gryphonCleaned = true
			if gryphonBoltEm then
				gryphonBoltEm.Enabled = false
			end
			for _, bmRig in ipairs({ wingBlackL, wingBlackR, wingFlameL, wingFlameR }) do
				if bmRig and bmRig.Beam.Parent then
					bmRig.Beam.Enabled = false
				end
			end
			if gryphonOuterWings and gryphonOuterWings.Parent then
				gryphonOuterWings.Transparency = 1
			end
			if gryphonInnerWings and gryphonInnerWings.Parent then
				gryphonInnerWings.Transparency = 1
			end
			if gryphonCoreCone and gryphonCoreCone.Parent then
				gryphonCoreCone.Transparency = 1
			end
			if gryphonLight then
				gryphonLight.Brightness = 0
			end
			if gryphonHighlight and gryphonHighlight.Parent then
				gryphonHighlight:Destroy()
				gryphonHighlight = nil
			end
		end
	end)
end

-- ============================================================================
-- 7. OP_Luffy: Gear 3: Red Roc (Duration = 3.40s)
-- ============================================================================
local LUFFY_DURATION = 3.40

local function computeLuffyPose(
	_unitId: string,
	elapsed: number,
	dur: number,
	rigScale: number
): (R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local rawT = math.clamp(elapsed, 0, safeDur)
	local t = rawT * (LUFFY_DURATION / safeDur)
	local liveW = entryExitEnvelope(rawT, safeDur)

	local breath = math.sin(t * 6.4) * liveW
	local tensionTremor = math.sin(t * 28.0) * 1.9 * liveW

	local poseLeapCoil = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.08, 0),
		Root = Vector3.new(6, 0, 0),
		Waist = Vector3.new(16 + tensionTremor * 0.5, -42 + tensionTremor * 0.6, 0),
		Neck = Vector3.new(-10, 40 - tensionTremor * 0.4, 0),
		LeftShoulder = Vector3.new(126, 0, 18),
		LeftElbow = Vector3.new(116, 0, 0),
		LeftWrist = Vector3.new(10, -12, 0),
		RightShoulder = Vector3.new(-54 + tensionTremor * 0.7, 0, 34 + tensionTremor * 0.5),
		RightElbow = Vector3.new(46, 0, 0),
		LeftHip = Vector3.new(40, 6, -8),
		LeftKnee = Vector3.new(-68, 0, 0),
		LeftAnkle = Vector3.new(16, 0, 0),
		RightHip = Vector3.new(16, -6, 8),
		RightKnee = Vector3.new(-38, 0, 0),
		RightAnkle = Vector3.new(12, 0, 0),
	})

	local poseRedRocSlam = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.10, 0),
		Root = Vector3.new(-4, 0, 0),
		Waist = Vector3.new(-30, 36, 0),
		Neck = Vector3.new(22, -32, 0),
		LeftShoulder = Vector3.new(-28, 0, -34),
		LeftElbow = Vector3.new(32, 0, 0),
		RightShoulder = Vector3.new(54, -12, 10),
		RightElbow = Vector3.new(12, 0, 0),
		RightWrist = Vector3.new(8, 0, 0),
		LeftHip = Vector3.new(26, 8, -8),
		LeftKnee = Vector3.new(-42, 0, 0),
		RightHip = Vector3.new(-24, -8, 8),
		RightKnee = Vector3.new(-32, 0, 0),
	})

	local poseFollowHold = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.06, 0),
		Root = Vector3.new(-8, 0, 0),
		Waist = Vector3.new(-24 + breath * 1.1, 30, 0),
		Neck = Vector3.new(18 - breath * 0.6, -26, 0),
		LeftShoulder = Vector3.new(-20, 0, -26),
		LeftElbow = Vector3.new(28, 0, 0),
		RightShoulder = Vector3.new(48, -10, 12),
		RightElbow = Vector3.new(16, 0, 0),
		LeftHip = Vector3.new(22, 6, -8),
		LeftKnee = Vector3.new(-34, 0, 0),
		RightHip = Vector3.new(-18, -6, 8),
		RightKnee = Vector3.new(-24, 0, 0),
	})

	local poseCrouchLand = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.24, 0),
		Root = Vector3.new(-6, 0, 0),
		Waist = Vector3.new(-14 + breath * 1.2, 8, 0),
		Neck = Vector3.new(16, -8, 0),
		LeftShoulder = Vector3.new(-10, 0, -18),
		LeftElbow = Vector3.new(28, 0, 0),
		RightShoulder = Vector3.new(14, 0, 16),
		RightElbow = Vector3.new(34, 0, 0),
		LeftHip = Vector3.new(42, 8, -8),
		LeftKnee = Vector3.new(-74, 0, 0),
		LeftAnkle = Vector3.new(24, 0, 0),
		RightHip = Vector3.new(32, -8, 8),
		RightKnee = Vector3.new(-62, 0, 0),
		RightAnkle = Vector3.new(20, 0, 0),
	})

	local pose: R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.98 then
		local leapA = easeOutCubic(VFXToolkit.SubProgress(t, 0.00, 0.92))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseLeapCoil, leapA)
		hoverY = lerpNum(0, 4.8, leapA)
		lungeZ = lerpNum(0, 0.8, leapA)
	elseif t <= 1.55 then
		pose = poseLeapCoil
		local winEnv = math.sin(VFXToolkit.SubProgress(t, 0.98, 1.55) * math.pi)
		local floatBob = math.sin((t - 0.98) * 9.5) * 0.18 * winEnv
		hoverY = 4.8 + floatBob
		lungeZ = 0.8 + math.cos((t - 0.98) * 14.0) * 0.06 * winEnv
	elseif t <= 1.92 then
		local slamA = easeInCubic(VFXToolkit.SubProgress(t, 1.55, 1.92))
		pose = VFXToolkit.LerpPose(poseLeapCoil, poseRedRocSlam, slamA)
		hoverY = lerpNum(4.8, 2.4, slamA)
		lungeZ = lerpNum(0.8, -2.4, slamA)
	elseif t <= 2.38 then
		local followA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.92, 2.38))
		pose = VFXToolkit.LerpPose(poseRedRocSlam, poseFollowHold, followA)
		hoverY = lerpNum(2.4, 2.1, followA)
		lungeZ = lerpNum(-2.4, -2.1, followA)
	elseif t <= 2.94 then
		local flipU = VFXToolkit.SubProgress(t, 2.38, 2.94)
		local smoothFlip = VFXToolkit.SmootherStep(flipU)
		pose = VFXToolkit.LerpPose(poseFollowHold, poseCrouchLand, smoothFlip)
		pose.Root = CFrame.new(0, lerpNum(-0.06, -0.24, smoothFlip), 0)
			* CFrame.Angles(math.rad(lerpNum(-8, -6, smoothFlip) - 360 * smoothFlip), 0, 0)
		hoverY = lerpNum(2.1, 0, smoothFlip) + math.sin(flipU * math.pi) * 1.15
		lungeZ = lerpNum(-2.1, -0.5, smoothFlip)
	else
		local standA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.94, LUFFY_DURATION))
		local bounceBump = math.sin(VFXToolkit.SubProgress(t, 2.94, 3.22) * math.pi) * 0.25
		pose = VFXToolkit.LerpPose(poseCrouchLand, VFXToolkit.NeutralPose(), standA)
		hoverY = bounceBump * (1 - standA)
		lungeZ = lerpNum(-0.5, 0, standA)
	end

	return finalizePose(pose, hoverY, lungeZ, rawT, safeDur, rigScale)
end

local function playLuffyVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "OP_Luffy_RedRocVFX", LUFFY_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 11 * scaleUnit, 44)

	local hakiBlack = Color3.fromRGB(18, 12, 18)
	local fireRed = Color3.fromRGB(255, 58, 12)
	local emberOrange = Color3.fromRGB(255, 130, 20)
	local paleFlame = Color3.fromRGB(255, 175, 155)
	local warmGold = Color3.fromRGB(255, 215, 45)
	local smokeGrey = Color3.fromRGB(55, 48, 58)

	-- Window 1: Giant Red Roc Mesh_GiantFist cocked high & plunging into crater (0.35-2.10s)
	local fistSpawned = false
	local fistCleaned = false
	local redRocCardFired = false
	local mushroomCardFired = false
	local fistSpiralBeams: { Beam } = {}
	local fistSpiralTop: Part? = nil
	local fistSpiralBot: Part? = nil
	local fistMesh: BasePart? = nil
	local fistHighlight: Highlight? = nil
	local fistLight: PointLight? = nil
	local fistFireEm: ParticleEmitter? = nil
	local fistSparkEm: ParticleEmitter? = nil
	local fistFlameBeamA: CurveBeamRig? = nil
	local fistFlameBeamB: CurveBeamRig? = nil
	local cockedBasePos = initRig.RootPos
	local slamArcMid = initRig.RootPos
	local slamEndPos = targetGround + Vector3.new(0, 3.2 * scaleUnit, 0)
	local prevFistPos = initRig.RootPos

	-- Window 2: Red Roc mushroom blast at targetGround (2.00-3.20s)
	local blastSpawned = false
	local blastCleaned = false
	local blastAnchor: Part? = nil
	local blastSmokeEm: ParticleEmitter? = nil
	local blastFireEm: ParticleEmitter? = nil
	local blastLight: PointLight? = nil
	local blastRingsFired = { false, false, false }
	local blastRingClocks = { 2.00, 2.12, 2.26 }

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local flatFwd = rig.FlatFwd

		-- 0.35-2.10s: Gear 3 Armament-black + fiery crimson Mesh_GiantFist windup & plunge
		if elapsed >= 0.35 and elapsed <= 2.10 then
			if not fistSpawned then
				fistSpawned = true
				local horizAim = resolveHorizDir(rig.RootPos, targetGround, flatFwd)
				cockedBasePos = rHandPos - horizAim * (2.8 * scaleUnit) + Vector3.new(0, 3.4 * scaleUnit, 0)
				slamEndPos = targetGround + Vector3.new(0, 3.2 * scaleUnit, 0)
				slamArcMid = cockedBasePos:Lerp(slamEndPos, 0.5) + Vector3.new(0, 4.5 * scaleUnit, 0)
				prevFistPos = cockedBasePos

				local initDir = (slamEndPos - cockedBasePos)
				local fist = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_GiantFist",
					Vector3.new(2.00 * scaleUnit, 3.12 * scaleUnit, 1.62 * scaleUnit),
					fistLookCF(cockedBasePos, initDir, flatFwd),
					hakiBlack,
					Enum.Material.SmoothPlastic,
					0.06
				)
				fistMesh = fist
				fistHighlight = session.TrackHighlight(makeSafeHighlight(fist, fireRed, 0.88, paleFlame, 0.18))
				fistLight = session.TrackLight(makeSafePointLight(fist, fireRed, 26 * scaleUnit, 1.48))

				local fEm = session.TrackEmitter(makeContinuousEmitter(
					fist,
					VFXAssets.Textures.Canon_LuffyRedRocFist,
					ColorSequence.new({
						ColorSequenceKeypoint.new(0, warmGold),
						ColorSequenceKeypoint.new(0.45, fireRed),
						ColorSequenceKeypoint.new(1, emberOrange),
					}),
					NumberSequence.new(4.2 * scaleUnit, 0.7 * scaleUnit),
					44,
					NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					NumberRange.new(0.20, 0.38),
					0.80,
					Vector2.new(95, 95),
					4.2
				))
				fEm.Acceleration = Vector3.new(0, 12 * scaleUnit, 0)
				fistFireEm = fEm

				fistSparkEm = session.TrackEmitter(makeContinuousEmitter(
					fist,
					VFXAssets.Textures.Ptc_SparkStreak,
					ColorSequence.new(warmGold, fireRed),
					NumberSequence.new(2.0 * scaleUnit, 0),
					34,
					NumberRange.new(10 * scaleUnit, 24 * scaleUnit),
					NumberRange.new(0.18, 0.32),
					0.80,
					Vector2.new(160, 160),
					4.0
				))

				local fbA = createCurveBeamRig(
					folder,
					"RedRocFlameBeamA",
					cockedBasePos,
					cockedBasePos,
					initDir,
					VFXAssets.Textures.Beam_AnimeFlame,
					ColorSequence.new(warmGold, fireRed),
					5.5 * scaleUnit,
					2.2 * scaleUnit,
					0.66
				)
				local fbB = createCurveBeamRig(
					folder,
					"RedRocFlameBeamB",
					cockedBasePos,
					cockedBasePos,
					initDir,
					VFXAssets.Textures.Beam_AnimeFlame,
					ColorSequence.new(fireRed, emberOrange),
					4.8 * scaleUnit,
					1.6 * scaleUnit,
					0.64
				)
				session.TrackBeam(fbA.Beam)
				session.TrackBeam(fbB.Beam)
				fistFlameBeamA = fbA
				fistFlameBeamB = fbB

				-- 2-plane ArmamentHeatSpiral wake wrapping Mesh_GiantFist cleanly along punch axis
				local spTop = VFXToolkit.MakeSafePart(folder, "RedRocSpiralTop", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(cockedBasePos), warmGold, Enum.Material.SmoothPlastic, 1)
				local spBot = VFXToolkit.MakeSafePart(folder, "RedRocSpiralBot", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(cockedBasePos), fireRed, Enum.Material.SmoothPlastic, 1)
				fistSpiralTop = spTop
				fistSpiralBot = spBot
				for _, rotZ in ipairs({ 0, math.pi * 0.5 }) do
					local basis = CFrame.Angles(0, 0, rotZ)
					local sa0 = Instance.new("Attachment"); sa0.CFrame = basis; sa0.Parent = spTop
					local sa1 = Instance.new("Attachment"); sa1.CFrame = basis; sa1.Parent = spBot
					local sbm = session.TrackBeam(makeSafeBeam(
						spTop,
						sa0,
						sa1,
						VFXAssets.Textures.Detail_Luffy_ArmamentHeatSpiral,
						ColorSequence.new(warmGold, fireRed),
						7.5 * scaleUnit,
						4.5 * scaleUnit,
						0.80,
						NumberSequence.new(0.08),
						4.2
					))
					sbm.FaceCamera = false
					sbm.Segments = 8
					sbm.TextureSpeed = 7.5
					sbm.TextureLength = 10 * scaleUnit
					table.insert(fistSpiralBeams, sbm)
				end
			end

			if not redRocCardFired and elapsed >= 1.45 then
				redRocCardFired = true
				local cardStart = cockedBasePos
				local cardTravel = slamEndPos - cardStart
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(cardStart, cardStart + flatFwd, Vector3.yAxis),
					VFXAssets.Textures.Detail_Luffy_RedRocFistSilhouette,
					14 * scaleUnit,
					16 * scaleUnit,
					{
						Name = "LuffyRedRocFistSilhouetteCard",
						CrossPlanes = true,
						Color = fireRed,
						DeepRimColor = hakiBlack,
						Brightness = 4.2,
						StartScale = 0.85,
						EndScale = 1.15,
						TravelOffset = cardTravel,
						LifeSec = 0.65,
						StartTransparency = 0.02,
					}
				)
			end

			local inflateA = easeOutBack(VFXToolkit.SubProgress(elapsed, 0.35, 0.78))
			local curSize = Vector3.new(8.32, 13.0, 6.76) * scaleUnit * lerpNum(0.24, 1.0, inflateA)
			local fistPos: Vector3
			local punchDir: Vector3

			if elapsed <= 1.55 then
				local liveCock = rHandPos - flatFwd * (2.6 * scaleUnit) + Vector3.new(0, 3.2 * scaleUnit, 0)
				local tremor = Vector3.new(
					math.sin(elapsed * 34) * 0.14 * scaleUnit,
					math.cos(elapsed * 29) * 0.14 * scaleUnit,
					0
				)
				fistPos = liveCock + tremor
				cockedBasePos = liveCock
				slamArcMid = cockedBasePos:Lerp(slamEndPos, 0.45) + Vector3.new(0, 5.2 * scaleUnit, 0)
				punchDir = (slamEndPos - fistPos)
			else
				local arcU = easeInCubic(VFXToolkit.SubProgress(elapsed, 1.55, 1.94))
				local p01 = cockedBasePos:Lerp(slamArcMid, arcU)
				local p12 = slamArcMid:Lerp(slamEndPos, arcU)
				fistPos = p01:Lerp(p12, arcU)
				local delta = fistPos - prevFistPos
				if delta.Magnitude > 0.04 then
					punchDir = delta.Unit
				else
					punchDir = (slamEndPos - cockedBasePos)
				end
			end
			prevFistPos = fistPos

			local fistFade = VFXToolkit.SubProgress(elapsed, 1.96, 2.10)
			local fistCF = fistLookCF(fistPos, punchDir, flatFwd)
			if fistMesh and fistMesh.Parent then
				fistMesh.Size = curSize
				fistMesh.CFrame = fistCF
				fistMesh.Transparency = lerpNum(0.06, 1, fistFade)
			end
			fistHighlight = fadeAndDestroyHighlight(fistHighlight, 0.88, 0.18, VFXToolkit.SubProgress(elapsed, 1.92, 2.08))
			if fistLight then
				fistLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.48 * (1 - fistFade))
			end
			if fistFireEm then
				fistFireEm.Enabled = elapsed <= 1.96
			end
			if fistSparkEm then
				fistSparkEm.Enabled = elapsed <= 1.96
			end

			local cleanDir = if punchDir.Magnitude > 0.01 then punchDir.Unit else flatFwd
			local cuffPos = fistPos - cleanDir * (curSize.Y * 0.45)
			local knucklePos = fistPos + cleanDir * (curSize.Y * 0.42)
			local tailPos = if elapsed > 1.55 then cockedBasePos:Lerp(cuffPos, 0.35) else cuffPos - cleanDir * (4.0 * scaleUnit)
			if fistSpiralTop and fistSpiralTop.Parent and fistSpiralBot and fistSpiralBot.Parent then
				fistSpiralTop.CFrame = safeLookCF(tailPos, cleanDir)
				fistSpiralBot.CFrame = safeLookCF(knucklePos, cleanDir)
				for _, sbm in ipairs(fistSpiralBeams) do
					if sbm.Parent then
						sbm.Transparency = NumberSequence.new(lerpNum(0.08, 1, fistFade))
					end
				end
			end
			if fistFlameBeamA and fistFlameBeamA.Anchor0.Parent and fistFlameBeamA.Anchor1.Parent then
				fistFlameBeamA.Anchor0.CFrame = safeLookCF(knucklePos, cleanDir)
				fistFlameBeamA.Anchor1.CFrame = safeLookCF(tailPos, cleanDir)
				fistFlameBeamA.Beam.CurveSize0 = math.sin(elapsed * 22) * 2.2 * scaleUnit
				fistFlameBeamA.Beam.CurveSize1 = -fistFlameBeamA.Beam.CurveSize0
				fistFlameBeamA.Beam.Transparency = NumberSequence.new(lerpNum(0.14, 1, fistFade))
			end
			if fistFlameBeamB and fistFlameBeamB.Anchor0.Parent and fistFlameBeamB.Anchor1.Parent then
				fistFlameBeamB.Anchor0.CFrame = safeLookCF(cuffPos, cleanDir)
				fistFlameBeamB.Anchor1.CFrame = safeLookCF(tailPos - Vector3.new(0, 1.0 * scaleUnit, 0), cleanDir)
				fistFlameBeamB.Beam.CurveSize0 = math.cos(elapsed * 20) * 2.4 * scaleUnit
				fistFlameBeamB.Beam.CurveSize1 = -fistFlameBeamB.Beam.CurveSize0
				fistFlameBeamB.Beam.Transparency = NumberSequence.new(lerpNum(0.18, 1, fistFade))
			end
		elseif fistSpawned and not fistCleaned then
			fistCleaned = true
			for _, sbm in ipairs(fistSpiralBeams) do
				if sbm.Parent then
					sbm.Enabled = false
				end
			end
			if fistFireEm then
				fistFireEm.Enabled = false
			end
			if fistSparkEm then
				fistSparkEm.Enabled = false
			end
			if fistFlameBeamA and fistFlameBeamA.Beam.Parent then
				fistFlameBeamA.Beam.Enabled = false
			end
			if fistFlameBeamB and fistFlameBeamB.Beam.Parent then
				fistFlameBeamB.Beam.Enabled = false
			end
			if fistMesh and fistMesh.Parent then
				fistMesh.Transparency = 1
			end
			if fistLight then
				fistLight.Brightness = 0
			end
			if fistHighlight and fistHighlight.Parent then
				fistHighlight:Destroy()
				fistHighlight = nil
			end
		end

		-- 1.88s: Towering Detail_Luffy_MagmaMushroomPlume + 2.00-3.20s Red Roc mushroom blast
		if not mushroomCardFired and elapsed >= 1.88 then
			mushroomCardFired = true
			local plumePos = targetGround + Vector3.new(0, 17 * scaleUnit, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(plumePos, plumePos + flatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_Luffy_MagmaMushroomPlume,
				22 * scaleUnit,
				34 * scaleUnit,
				{
					Name = "LuffyMagmaMushroomPlumeCard",
					CrossPlanes = true,
					Color = emberOrange,
					DeepRimColor = fireRed,
					Brightness = 4.2,
					StartScale = 1.0,
					EndScale = 1.28,
					LifeSec = 1.25,
					StartTransparency = 0.02,
				}
			)
		end

		if elapsed >= 2.00 and elapsed <= 3.20 then
			if not blastSpawned then
				blastSpawned = true
				VFXToolkit.SpawnDecalPlate(
					folder,
					"RedRocScorchDecal",
					VFXAssets.Textures.Ground_ScorchMark,
					targetGround + Vector3.new(0, 0.04, 0),
					26 * scaleUnit,
					Color3.new(1, 1, 1),
					0.16,
					1.65,
					math.random(0, 360)
				)
				VFXToolkit.SpawnDecalPlate(
					folder,
					"RedRocCraterDecal",
					VFXAssets.Textures.Ground_CraterCrack,
					targetGround + Vector3.new(0, 0.07, 0),
					28 * scaleUnit,
					Color3.new(1, 1, 1),
					0.12,
					1.65,
					math.random(0, 360)
				)

				spawnGroundedHalfDome(folder, targetGround, 5.0 * scaleUnit, 2.5 * scaleUnit, 28.0 * scaleUnit, 14.0 * scaleUnit, fireRed, 0.22, 0.48)
				spawnGroundedHalfDome(folder, targetGround, 3.6 * scaleUnit, 1.8 * scaleUnit, 21.0 * scaleUnit, 10.5 * scaleUnit, emberOrange, 0.26, 0.42)

				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"RedRocBlastAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(targetGround + Vector3.new(0, 1.2 * scaleUnit, 0)),
					fireRed,
					Enum.Material.SmoothPlastic,
					1
				)
				blastAnchor = anchor
				blastLight = session.TrackLight(makeSafePointLight(anchor, emberOrange, 34 * scaleUnit, 1.58))

				local smokeEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_AnimeSmokeCloud,
					ColorSequence.new({
						ColorSequenceKeypoint.new(0, emberOrange),
						ColorSequenceKeypoint.new(0.32, fireRed),
						ColorSequenceKeypoint.new(1, smokeGrey),
					}),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 4.2 * scaleUnit),
						NumberSequenceKeypoint.new(0.5, 9.8 * scaleUnit),
						NumberSequenceKeypoint.new(1, 14.5 * scaleUnit),
					}),
					34,
					NumberRange.new(14 * scaleUnit, 30 * scaleUnit),
					NumberRange.new(0.58, 0.95),
					0.36,
					Vector2.new(32, 32)
				))
				smokeEm.Acceleration = Vector3.new(0, 18 * scaleUnit, 0)
				smokeEm.Drag = 2.6
				blastSmokeEm = smokeEm

				local bFireEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_AnimeFireTongue,
					ColorSequence.new(warmGold, fireRed),
					NumberSequence.new(5.2 * scaleUnit, 0.8 * scaleUnit),
					44,
					NumberRange.new(12 * scaleUnit, 28 * scaleUnit),
					NumberRange.new(0.24, 0.46),
					0.68,
					Vector2.new(75, 75)
				))
				bFireEm.Acceleration = Vector3.new(0, 16 * scaleUnit, 0)
				blastFireEm = bFireEm

				-- Towering mushroom cap burst aloft
				emitDirectionalBurst(folder, targetGround + Vector3.new(0, 15 * scaleUnit, 0), Vector3.new(0, 1, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 14, {
					Name = "RedRocMushroomCap",
					Color = ColorSequence.new(emberOrange, smokeGrey),
					Size = NumberSequence.new(8.5 * scaleUnit, 16.0 * scaleUnit),
					Speed = NumberRange.new(8 * scaleUnit, 18 * scaleUnit),
					Lifetime = NumberRange.new(0.65, 1.05),
					SpreadAngle = Vector2.new(88, 35),
					LightEmission = 0.30,
					EmitDelay = 0.14,
				})

				VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.2 * scaleUnit, 0), warmGold, 2.4 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
					Radius = 17 * scaleUnit,
					PrimaryColor = fireRed,
					SecondaryColor = warmGold,
					LifeSec = 1.40,
					RockCount = 10,
					LightningCount = 6,
					PlumeHeight = 32 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 3.6 * scaleUnit, 0), VFXAssets.Textures.Canon_LuffyRedRocFist, 6, {
					Name = "RedRocImpactCanon",
					Color = ColorSequence.new(warmGold, fireRed),
					Size = NumberSequence.new(8.5 * scaleUnit, 15.0 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.48),
					SpreadAngle = Vector2.new(135, 75),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
			end

			for i, rTime in ipairs(blastRingClocks) do
				if elapsed >= rTime and not blastRingsFired[i] then
					blastRingsFired[i] = true
					local ringColor = if i == 1 then fireRed elseif i == 2 then emberOrange else warmGold
					spawnShockRingPulse(
						folder,
						targetGround + Vector3.new(0, (0.20 + i * 0.12) * scaleUnit, 0),
						4.5 * scaleUnit,
						(24 + i * 6.5) * scaleUnit,
						0.45 * scaleUnit,
						ringColor,
						0.18,
						0.46
					)
				end
			end

			local emitActive = elapsed <= 2.68
			if blastSmokeEm then
				blastSmokeEm.Enabled = emitActive
			end
			if blastFireEm then
				blastFireEm.Enabled = emitActive
			end
			if blastLight then
				local lFade = VFXToolkit.SubProgress(elapsed, 2.45, 3.18)
				blastLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.58 * (1 - lFade))
			end
		elseif blastSpawned and not blastCleaned then
			blastCleaned = true
			if blastSmokeEm then
				blastSmokeEm.Enabled = false
			end
			if blastFireEm then
				blastFireEm.Enabled = false
			end
			if blastLight then
				blastLight.Brightness = 0
			end
		end
	end)
end

-- ============================================================================
-- 8. OP_Luffy_Evo: Gear 5 Nika: Bajrang Gun (Duration = 3.80s)
-- ============================================================================
local LUFFY_EVO_DURATION = 3.80

local function computeLuffyEvoPose(
	_unitId: string,
	elapsed: number,
	dur: number,
	rigScale: number
): (R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local rawT = math.clamp(elapsed, 0, safeDur)
	local t = rawT * (LUFFY_EVO_DURATION / safeDur)
	local liveW = entryExitEnvelope(rawT, safeDur)

	local bounceWave = math.sin(t * 14.0) * liveW
	local joyTilt = math.sin(t * 7.5) * 7.0 * liveW
	local breath = math.sin(t * 6.2) * liveW

	local poseNikaSkyLift = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.12 + bounceWave * 0.08, 0),
		Root = Vector3.new(8, -8, joyTilt * 0.5),
		Waist = Vector3.new(12 + bounceWave * 3.0, -14, -joyTilt * 0.4),
		Neck = Vector3.new(10, 12, joyTilt),
		LeftShoulder = Vector3.new(68 + bounceWave * 6, -18, -36),
		LeftElbow = Vector3.new(74, 0, 0),
		RightShoulder = Vector3.new(168, 0, 12),
		RightElbow = Vector3.new(8, 0, 0),
		LeftHip = Vector3.new(34 + bounceWave * 10, 8, -10),
		LeftKnee = Vector3.new(-62 - math.max(0, bounceWave) * 14, 0, 0),
		LeftAnkle = Vector3.new(16, 0, 0),
		RightHip = Vector3.new(16 - bounceWave * 8, -8, 10),
		RightKnee = Vector3.new(-36 - math.max(0, -bounceWave) * 14, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	local poseNikaWindup = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.10 + bounceWave * 0.06, 0),
		Root = Vector3.new(6, -6, joyTilt * 0.4),
		Waist = Vector3.new(20 + bounceWave * 2.5, -18, 0),
		Neck = Vector3.new(-6, 16, joyTilt * 0.7),
		LeftShoulder = Vector3.new(76 + bounceWave * 5, -14, -38),
		LeftElbow = Vector3.new(68, 0, 0),
		RightShoulder = Vector3.new(168, 0, 10),
		RightElbow = Vector3.new(10, 0, 0),
		LeftHip = Vector3.new(38 + bounceWave * 8, 8, -10),
		LeftKnee = Vector3.new(-66, 0, 0),
		RightHip = Vector3.new(20 - bounceWave * 8, -8, 10),
		RightKnee = Vector3.new(-44, 0, 0),
	})

	local poseBajrangSlam = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.12, 0),
		Root = Vector3.new(-4, 0, 0),
		Waist = Vector3.new(-34, 14, 0),
		Neck = Vector3.new(24, -12, 0),
		LeftShoulder = Vector3.new(-24, -18, -36),
		LeftElbow = Vector3.new(48, 0, 0),
		RightShoulder = Vector3.new(24, 12, 10),
		RightElbow = Vector3.new(16, 0, 0),
		RightWrist = Vector3.new(12, 0, 0),
		LeftHip = Vector3.new(32, 8, -8),
		LeftKnee = Vector3.new(-54, 0, 0),
		RightHip = Vector3.new(-18, -8, 8),
		RightKnee = Vector3.new(-26, 0, 0),
	})

	local poseNikaBounceLand = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.18 + math.abs(bounceWave) * 0.10, 0),
		Root = Vector3.new(-4, 0, joyTilt * 0.4),
		Waist = Vector3.new(-10 + breath * 1.6, 6, 0),
		Neck = Vector3.new(12 - breath * 0.8, -6, joyTilt * 0.6),
		LeftShoulder = Vector3.new(18, -8, -22),
		LeftElbow = Vector3.new(38, 0, 0),
		RightShoulder = Vector3.new(22, 8, 22),
		RightElbow = Vector3.new(36, 0, 0),
		LeftHip = Vector3.new(34, 8, -8),
		LeftKnee = Vector3.new(-58, 0, 0),
		LeftAnkle = Vector3.new(18, 0, 0),
		RightHip = Vector3.new(28, -8, 8),
		RightKnee = Vector3.new(-48, 0, 0),
		RightAnkle = Vector3.new(16, 0, 0),
	})

	local pose: R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 1.18 then
		local liftA = easeOutCubic(VFXToolkit.SubProgress(t, 0.00, 1.12))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseNikaSkyLift, liftA)
		hoverY = lerpNum(0, 8.5, liftA) + math.sin(t * 10.5) * 0.25 * math.sin(liftA * math.pi)
		lungeZ = lerpNum(0, 1.8, liftA)
	elseif t <= 1.92 then
		local windA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.18, 1.52))
		local winEnv = math.sin(VFXToolkit.SubProgress(t, 1.18, 1.92) * math.pi)
		pose = VFXToolkit.LerpPose(poseNikaSkyLift, poseNikaWindup, windA)
		hoverY = 8.5 + math.sin((t - 1.18) * 7.5) * 0.28 * winEnv
		lungeZ = 1.8 + math.cos((t - 1.18) * 9.0) * 0.08 * winEnv
	elseif t <= 2.35 then
		local slamA = easeInCubic(VFXToolkit.SubProgress(t, 1.92, 2.35))
		pose = VFXToolkit.LerpPose(poseNikaWindup, poseBajrangSlam, slamA)
		hoverY = lerpNum(8.5, 5.2, slamA)
		lungeZ = lerpNum(1.8, 0.4, slamA)
	elseif t <= 3.12 then
		local dropU = VFXToolkit.SubProgress(t, 2.35, 3.12)
		local dropA = VFXToolkit.SmootherStep(dropU)
		pose = VFXToolkit.LerpPose(poseBajrangSlam, poseNikaBounceLand, dropA)
		local nikaSpring = math.max(0, math.sin(VFXToolkit.SubProgress(t, 2.75, 3.12) * math.pi)) * 1.15
		hoverY = lerpNum(5.2, 0, easeOutCubic(VFXToolkit.SubProgress(t, 2.35, 2.82))) + nikaSpring
		lungeZ = lerpNum(0.4, 0, dropA)
	else
		local exitA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 3.12, LUFFY_EVO_DURATION))
		local hopWave = math.sin(VFXToolkit.SubProgress(t, 3.12, 3.45) * math.pi) * 0.35
		pose = VFXToolkit.LerpPose(poseNikaBounceLand, VFXToolkit.NeutralPose(), exitA)
		hoverY = hopWave * (1 - exitA)
	end

	return finalizePose(pose, hoverY, lungeZ, rawT, safeDur, rigScale)
end

local function playLuffyEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "OP_LuffyEvo_BajrangGunVFX", LUFFY_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 12 * scaleUnit, 48)

	local pearlWhite = Color3.fromRGB(248, 252, 255)
	local dawnGold = Color3.fromRGB(255, 215, 60)
	local obsidianHaki = Color3.fromRGB(24, 14, 48)
	local cloudSilver = Color3.fromRGB(215, 225, 240)
	local pureWhite = Color3.new(1, 1, 1)

	-- Window 1: Gear 5 vertical aura + Hagoromo cloud scarf halo (0.08-3.40s)
	local auraSpawned = false
	local auraCleaned = false
	local auraBotPart: Part? = nil
	local auraTopPart: Part? = nil
	local auraBeams: { Beam } = {}
	local hagoromoAnchorL: Part? = nil
	local hagoromoAnchorR: Part? = nil
	local hagoromoEmL: ParticleEmitter? = nil
	local hagoromoEmR: ParticleEmitter? = nil
	local auraLight: PointLight? = nil

	-- Window 2: Colossal overhead Mesh_ThunderCloud + Ptc_StormCloud sky parting (0.20-2.35s)
	local cloudSpawned = false
	local cloudCleaned = false
	local nikaCloudMeshL: BasePart? = nil
	local nikaCloudMeshR: BasePart? = nil
	local nikaCloudHLL: Highlight? = nil
	local nikaCloudHLR: Highlight? = nil
	local cloudRingAnchors: { Part } = {}
	local cloudEmitters: { ParticleEmitter } = {}

	-- Window 3: Colossal 20-stud descending Bajrang Gun Mesh_GiantFist (1.15-2.38s)
	local bajrangSpawned = false
	local bajrangCleaned = false
	local bajrangCardFired = false
	local nikaClimaxCardsFired = false
	local bajrangFist: BasePart? = nil
	local bajrangRingAnchor: Part? = nil
	local bajrangHighlight: Highlight? = nil
	local bajrangLight: PointLight? = nil
	local bajrangRingEm: ParticleEmitter? = nil
	local bajrangBoltEm: ParticleEmitter? = nil
	local bajrangBlackArcs: { CurveBeamRig } = {}

	-- Window 4: Dawn Bajrang Gun detonation (2.32-3.55s)
	local impactSpawned = false
	local impactCleaned = false
	local impactAnchor: Part? = nil
	local impactLight: PointLight? = nil
	local impactHakiEm: ParticleEmitter? = nil
	local impactSmokeEm: ParticleEmitter? = nil
	local impactRingClocks = { 2.32, 2.44, 2.58 }
	local impactRingsFired = { false, false, false }
	local secondaryArcFired = false

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)
		local flatFwd = rig.FlatFwd

		-- 0.08-3.40s: Pearl-white Gear 5 FX_AuraVerticalFlow + Hagoromo cloud scarf halo
		if elapsed >= 0.08 and elapsed <= 3.40 then
			if not auraSpawned then
				auraSpawned = true
				local botP = VFXToolkit.MakeSafePart(
					folder,
					"NikaAuraBot",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					safeLookCF(rig.RootPos - Vector3.new(0, 2.6 * scaleUnit, 0), flatFwd),
					pearlWhite,
					Enum.Material.SmoothPlastic,
					1
				)
				local topP = VFXToolkit.MakeSafePart(
					folder,
					"NikaAuraTop",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					safeLookCF(rig.RootPos + Vector3.new(0, 3.8 * scaleUnit, 0), flatFwd),
					dawnGold,
					Enum.Material.SmoothPlastic,
					1
				)
				auraBotPart = botP
				auraTopPart = topP
				auraLight = session.TrackLight(makeSafePointLight(botP, pearlWhite, 18 * scaleUnit, 1.25))

				for k = 1, 2 do
					local a0 = Instance.new("Attachment")
					a0.CFrame = CFrame.Angles(0, (k - 1) * math.pi * 0.5, 0)
					a0.Parent = botP
					local a1 = Instance.new("Attachment")
					a1.CFrame = CFrame.Angles(0, (k - 1) * math.pi * 0.5, 0)
					a1.Parent = topP
					local bm = session.TrackBeam(makeSafeBeam(
						botP,
						a0,
						a1,
						VFXAssets.Textures.FX_AuraVerticalFlow,
						ColorSequence.new(pearlWhite, dawnGold),
						4.4 * scaleUnit,
						5.2 * scaleUnit,
						0.72,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.88),
							NumberSequenceKeypoint.new(0.25, 0.22),
							NumberSequenceKeypoint.new(0.75, 0.28),
							NumberSequenceKeypoint.new(1, 0.94),
						}),
						3.8
					))
					bm.TextureSpeed = 2.6
					bm.TextureLength = 6
					table.insert(auraBeams, bm)
				end

				local hL = VFXToolkit.MakeSafePart(
					folder,
					"NikaHagoromoL",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(torsoPos),
					pearlWhite,
					Enum.Material.SmoothPlastic,
					1
				)
				local hR = VFXToolkit.MakeSafePart(
					folder,
					"NikaHagoromoR",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(torsoPos),
					pearlWhite,
					Enum.Material.SmoothPlastic,
					1
				)
				hagoromoAnchorL = hL
				hagoromoAnchorR = hR

				local function makeHagoromoCloud(parentPart: Part): ParticleEmitter
					local em = session.TrackEmitter(makeContinuousEmitter(
						parentPart,
						VFXAssets.Textures.Canon_NikaCloudRibbon,
						ColorSequence.new(pearlWhite, dawnGold),
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1.45 * scaleUnit),
							NumberSequenceKeypoint.new(0.5, 1.95 * scaleUnit),
							NumberSequenceKeypoint.new(1, 0.55 * scaleUnit),
						}),
						28,
						NumberRange.new(0.4 * scaleUnit, 1.6 * scaleUnit),
						NumberRange.new(0.24, 0.38),
						0.72,
						Vector2.new(180, 180),
						3.8
					))
					em.Drag = 4.5
					return em
				end
				hagoromoEmL = makeHagoromoCloud(hL)
				hagoromoEmR = makeHagoromoCloud(hR)
			end

			local auraFade = VFXToolkit.SubProgress(elapsed, 2.95, 3.40)
			if auraBotPart and auraBotPart.Parent and auraTopPart and auraTopPart.Parent then
				auraBotPart.CFrame = safeLookCF(rig.RootPos - Vector3.new(0, 2.6 * scaleUnit, 0), flatFwd)
					* CFrame.Angles(0, elapsed * 1.4, 0)
				auraTopPart.CFrame = safeLookCF(rig.RootPos + Vector3.new(0, 3.8 * scaleUnit, 0), flatFwd)
					* CFrame.Angles(0, elapsed * 1.4, 0)
			end
			for _, bm in ipairs(auraBeams) do
				if bm.Parent then
					bm.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, lerpNum(0.88, 1, auraFade)),
						NumberSequenceKeypoint.new(0.25, lerpNum(0.28, 1, auraFade)),
						NumberSequenceKeypoint.new(0.75, lerpNum(0.34, 1, auraFade)),
						NumberSequenceKeypoint.new(1, 1),
					})
				end
			end
			local orbitAng = elapsed * 4.5
			local ringR = 1.65 * scaleUnit
			local scarfCenter = torsoPos + Vector3.new(0, 0.55 * scaleUnit, 0) - flatFwd * (0.35 * scaleUnit)
			if hagoromoAnchorL and hagoromoAnchorL.Parent then
				hagoromoAnchorL.CFrame = CFrame.new(
					scarfCenter + Vector3.new(math.cos(orbitAng) * ringR, math.sin(elapsed * 6) * 0.25 * scaleUnit, math.sin(orbitAng) * ringR)
				)
			end
			if hagoromoAnchorR and hagoromoAnchorR.Parent then
				hagoromoAnchorR.CFrame = CFrame.new(
					scarfCenter + Vector3.new(-math.cos(orbitAng) * ringR, -math.sin(elapsed * 6) * 0.25 * scaleUnit, -math.sin(orbitAng) * ringR)
				)
			end
			local hagEnabled = elapsed <= 3.12
			if hagoromoEmL then
				hagoromoEmL.Enabled = hagEnabled
			end
			if hagoromoEmR then
				hagoromoEmR.Enabled = hagEnabled
			end
			if auraLight then
				auraLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.25 * (1 - auraFade))
			end
		elseif auraSpawned and not auraCleaned then
			auraCleaned = true
			for _, bm in ipairs(auraBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			if hagoromoEmL then
				hagoromoEmL.Enabled = false
			end
			if hagoromoEmR then
				hagoromoEmR.Enabled = false
			end
			if auraLight then
				auraLight.Brightness = 0
			end
		end

		-- 0.20-2.35s: Twin sculpted Nika Mesh_ThunderCloud clusters + Ptc_StormCloud sky parting +24..26 studs above target
		if elapsed >= 0.20 and elapsed <= 2.35 then
			if not cloudSpawned then
				cloudSpawned = true
				local skyCenter = targetGround + Vector3.new(0, 24 * scaleUnit, 0)
				local cloudLPos = skyCenter - initRig.FlatRight * (11 * scaleUnit)
				local cloudRPos = skyCenter + initRig.FlatRight * (11 * scaleUnit)
				local nCloudL = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ThunderCloud",
					Vector3.new(18 * scaleUnit, 13 * scaleUnit, 27 * scaleUnit),
					safeLookCF(cloudLPos, initRig.FlatFwd),
					Color3.fromRGB(240, 245, 255),
					Enum.Material.SmoothPlastic,
					0.05
				)
				local nCloudR = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ThunderCloud",
					Vector3.new(18 * scaleUnit, 13 * scaleUnit, 27 * scaleUnit),
					safeLookCF(cloudRPos, -initRig.FlatFwd),
					Color3.fromRGB(240, 245, 255),
					Enum.Material.SmoothPlastic,
					0.05
				)
				nikaCloudMeshL = nCloudL
				nikaCloudMeshR = nCloudR
				nikaCloudHLL = session.TrackHighlight(makeSafeHighlight(nCloudL, pearlWhite, 0.88, dawnGold, 0.06))
				nikaCloudHLR = session.TrackHighlight(makeSafeHighlight(nCloudR, pearlWhite, 0.88, dawnGold, 0.06))

				local ringCount = 6
				for i = 1, ringCount do
					local ang = (i / ringCount) * math.pi * 2
					local outDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
					local cPos = skyCenter + Vector3.new(0, 2 * scaleUnit, 0) + outDir * (9.5 * scaleUnit)
					local cAnchor = VFXToolkit.MakeSafePart(
						folder,
						"BajrangSkyPartCloud_" .. tostring(i),
						Enum.PartType.Ball,
						Vector3.new(0.2, 0.2, 0.2),
						safeLookCF(cPos, outDir) * CFrame.Angles(math.rad(-90), 0, 0),
						cloudSilver,
						Enum.Material.SmoothPlastic,
						1
					)
					table.insert(cloudRingAnchors, cAnchor)
					local cEm = session.TrackEmitter(makeContinuousEmitter(
						cAnchor,
						VFXAssets.Textures.Ptc_StormCloud,
						ColorSequence.new(pearlWhite, cloudSilver),
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 7.5 * scaleUnit),
							NumberSequenceKeypoint.new(0.5, 11.5 * scaleUnit),
							NumberSequenceKeypoint.new(1, 14.0 * scaleUnit),
						}),
						14,
						NumberRange.new(10 * scaleUnit, 22 * scaleUnit),
						NumberRange.new(0.55, 0.90),
						0.22,
						Vector2.new(35, 20)
					))
					cEm.Drag = 2.8
					table.insert(cloudEmitters, cEm)
				end
			end

			local partSpread = VFXToolkit.SubProgress(elapsed, 0.20, 1.95)
			local skyFade = VFXToolkit.SubProgress(elapsed, 2.00, 2.35)
			local skyCenter = targetGround + Vector3.new(0, 26 * scaleUnit, 0)
			if nikaCloudMeshL and nikaCloudMeshL.Parent then
				local sep = lerpNum(10.5, 15.0, partSpread) * scaleUnit
				nikaCloudMeshL.CFrame = safeLookCF(targetGround + Vector3.new(0, 24 * scaleUnit, 0) - initRig.FlatRight * sep, initRig.FlatFwd)
				nikaCloudMeshL.Transparency = lerpNum(0.05, 1, skyFade)
			end
			if nikaCloudMeshR and nikaCloudMeshR.Parent then
				local sep = lerpNum(10.5, 15.0, partSpread) * scaleUnit
				nikaCloudMeshR.CFrame = safeLookCF(targetGround + Vector3.new(0, 24 * scaleUnit, 0) + initRig.FlatRight * sep, -initRig.FlatFwd)
				nikaCloudMeshR.Transparency = lerpNum(0.05, 1, skyFade)
			end
			nikaCloudHLL = fadeAndDestroyHighlight(nikaCloudHLL, 0.88, 0.06, VFXToolkit.SubProgress(elapsed, 1.95, 2.32))
			nikaCloudHLR = fadeAndDestroyHighlight(nikaCloudHLR, 0.88, 0.06, VFXToolkit.SubProgress(elapsed, 1.95, 2.32))
			for i, cAnchor in ipairs(cloudRingAnchors) do
				if cAnchor.Parent then
					local ang = (i / #cloudRingAnchors) * math.pi * 2 + elapsed * 0.22
					local outDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
					local rad = lerpNum(7.0, 15.5, partSpread) * scaleUnit
					cAnchor.CFrame = safeLookCF(skyCenter + outDir * rad, outDir) * CFrame.Angles(math.rad(-90), 0, 0)
				end
			end
			local cloudEmitOn = elapsed <= 2.12
			for _, cEm in ipairs(cloudEmitters) do
				cEm.Enabled = cloudEmitOn
			end
		elseif cloudSpawned and not cloudCleaned then
			cloudCleaned = true
			if nikaCloudMeshL and nikaCloudMeshL.Parent then
				nikaCloudMeshL.Transparency = 1
			end
			if nikaCloudMeshR and nikaCloudMeshR.Parent then
				nikaCloudMeshR.Transparency = 1
			end
			if nikaCloudHLL and nikaCloudHLL.Parent then
				nikaCloudHLL:Destroy(); nikaCloudHLL = nil
			end
			if nikaCloudHLR and nikaCloudHLR.Parent then
				nikaCloudHLR:Destroy(); nikaCloudHLR = nil
			end
			for _, cEm in ipairs(cloudEmitters) do
				cEm.Enabled = false
			end
		end

		-- 1.15-2.38s: Colossal 20-stud descending Mesh_GiantFist + 1.25s Detail_LuffyG5_BajrangFistSilhouette
		if not bajrangCardFired and elapsed >= 1.25 then
			bajrangCardFired = true
			local fistCardStart = targetGround + Vector3.new(0, 24 * scaleUnit, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(fistCardStart, fistCardStart + flatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_LuffyG5_BajrangFistSilhouette,
				22 * scaleUnit,
				26 * scaleUnit,
				{
					Name = "LuffyG5BajrangFistSilhouetteCard",
					CrossPlanes = true,
					Color = pearlWhite,
					DeepRimColor = obsidianHaki,
					Brightness = 4.2,
					StartScale = 0.90,
					EndScale = 1.10,
					TravelOffset = Vector3.new(0, -18 * scaleUnit, 0),
					LifeSec = 1.05,
					StartTransparency = 0.02,
				}
			)
		end

		if not nikaClimaxCardsFired and elapsed >= 2.20 then
			nikaClimaxCardsFired = true
			VFXToolkit.SpawnDecalPlate(
				folder,
				"LuffyG5DrumsOfLiberationRingPlate",
				VFXAssets.Textures.Detail_LuffyG5_DrumsOfLiberationRing,
				Vector3.new(targetGround.X, resolveFloor(ctx, targetGround) + 0.08, targetGround.Z),
				46 * scaleUnit,
				dawnGold,
				0.04,
				1.65,
				0
			)
			local haloPos = targetGround + Vector3.new(0, 15 * scaleUnit, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(haloPos, haloPos + flatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_LuffyG5_DawnSunburstHalo,
				30 * scaleUnit,
				30 * scaleUnit,
				{
					Name = "LuffyG5DawnSunburstHaloCard",
					CrossPlanes = true,
					Color = Color3.fromRGB(255, 215, 55),
					DeepRimColor = obsidianHaki,
					Brightness = 4.3,
					StartScale = 1.0,
					EndScale = 42 / 30,
					LifeSec = 1.15,
					StartTransparency = 0.02,
				}
			)
		end

		if elapsed >= 1.15 and elapsed <= 2.38 then
			if not bajrangSpawned then
				bajrangSpawned = true
				local startPos = targetGround + Vector3.new(0, 28 * scaleUnit, 0)
				local downCF = CFrame.lookAt(startPos, startPos - Vector3.yAxis, flatFwd) * CFrame.Angles(math.rad(-90), 0, 0)
				local fist = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_GiantFist",
					Vector3.new(3.50 * scaleUnit, 5.46 * scaleUnit, 2.84 * scaleUnit),
					downCF,
					obsidianHaki,
					Enum.Material.SmoothPlastic,
					0.06
				)
				bajrangFist = fist
				bajrangHighlight = session.TrackHighlight(makeSafeHighlight(fist, dawnGold, 0.88, pearlWhite, 0.16))
				bajrangLight = session.TrackLight(makeSafePointLight(fist, dawnGold, 38 * scaleUnit, 1.62))

				local ringAnchor = VFXToolkit.MakeSafePart(
					folder,
					"BajrangHakiRingAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(startPos),
					dawnGold,
					Enum.Material.SmoothPlastic,
					1
				)
				bajrangRingAnchor = ringAnchor

				local rEm = session.TrackEmitter(makeContinuousEmitter(
					ringAnchor,
					VFXAssets.Textures.Ptc_HakiWaveRing,
					ColorSequence.new(dawnGold, obsidianHaki),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 12.0 * scaleUnit),
						NumberSequenceKeypoint.new(0.6, 24.0 * scaleUnit),
						NumberSequenceKeypoint.new(1, 32.0 * scaleUnit),
					}),
					10,
					NumberRange.new(0.4 * scaleUnit, 1.2 * scaleUnit),
					NumberRange.new(0.28, 0.42),
					0.46,
					Vector2.new(0, 0)
				))
				rEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
				bajrangRingEm = rEm

				bajrangBoltEm = session.TrackEmitter(makeContinuousEmitter(
					fist,
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(pureWhite),
					NumberSequence.new(4.8 * scaleUnit, 0.6 * scaleUnit),
					34,
					NumberRange.new(12 * scaleUnit, 28 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.34,
					Vector2.new(180, 180)
				))

				for k = 1, 3 do
					local arc = createCurveBeamRig(
						folder,
						"BajrangBlackLightning_" .. tostring(k),
						startPos,
						startPos,
						Vector3.new(0, -1, 0),
						VFXAssets.Textures.Beam_BlackLightningCore,
						ColorSequence.new(pureWhite),
						3.8 * scaleUnit,
						1.4 * scaleUnit,
						0
					)
					session.TrackBeam(arc.Beam)
					table.insert(bajrangBlackArcs, arc)
				end
			end

			local swellA = easeOutBack(VFXToolkit.SubProgress(elapsed, 1.15, 1.62))
			local fistSize = Vector3.new(13.44, 21.0, 10.92) * scaleUnit * lerpNum(0.26, 1.0, swellA)
			local fistPos: Vector3
			if elapsed <= 1.92 then
				local hoverH = lerpNum(28.0, 24.5, VFXToolkit.SubProgress(elapsed, 1.15, 1.92))
					+ math.sin(elapsed * 18) * 0.32
				fistPos = targetGround + Vector3.new(0, hoverH * scaleUnit, 0)
			else
				local plungeU = easeInCubic(VFXToolkit.SubProgress(elapsed, 1.92, 2.34))
				local plungeH = lerpNum(24.5, 10.5, plungeU)
				fistPos = targetGround + Vector3.new(0, plungeH * scaleUnit, 0)
			end

			local downCF = CFrame.lookAt(fistPos, fistPos - Vector3.yAxis, flatFwd) * CFrame.Angles(math.rad(-90), 0, 0)
			local fistFade = VFXToolkit.SubProgress(elapsed, 2.32, 2.38)
			if bajrangFist and bajrangFist.Parent then
				bajrangFist.Size = fistSize
				bajrangFist.CFrame = downCF
				bajrangFist.Transparency = lerpNum(0.06, 1, fistFade)
			end
			if bajrangRingAnchor and bajrangRingAnchor.Parent then
				bajrangRingAnchor.CFrame = CFrame.new(fistPos)
			end
			bajrangHighlight = fadeAndDestroyHighlight(bajrangHighlight, 0.88, 0.16, VFXToolkit.SubProgress(elapsed, 2.28, 2.37))
			if bajrangLight then
				bajrangLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.62 * (1 - fistFade))
			end
			if bajrangRingEm then
				bajrangRingEm.Enabled = elapsed <= 2.30
			end
			if bajrangBoltEm then
				bajrangBoltEm.Enabled = elapsed <= 2.30
			end

			for k, arc in ipairs(bajrangBlackArcs) do
				if arc.Anchor0.Parent and arc.Anchor1.Parent then
					local angA = elapsed * 6.5 + k * 2.094
					local angB = angA + 1.6
					local rSide = 9.0 * scaleUnit * swellA
					local p0 = fistPos + Vector3.new(math.cos(angA) * rSide, 8.5 * scaleUnit * swellA, math.sin(angA) * rSide)
					local p1 = fistPos + Vector3.new(math.cos(angB) * rSide, -8.5 * scaleUnit * swellA, math.sin(angB) * rSide)
					arc.Anchor0.CFrame = safeLookCF(p0, Vector3.new(0, -1, 0), flatFwd)
					arc.Anchor1.CFrame = safeLookCF(p1, Vector3.new(0, -1, 0), flatFwd)
					arc.Beam.CurveSize0 = math.sin(elapsed * 26 + k) * 4.5 * scaleUnit
					arc.Beam.CurveSize1 = -arc.Beam.CurveSize0
					arc.Beam.Transparency = NumberSequence.new(lerpNum(0.06, 1, fistFade))
				end
			end
		elseif bajrangSpawned and not bajrangCleaned then
			bajrangCleaned = true
			if bajrangRingEm then
				bajrangRingEm.Enabled = false
			end
			if bajrangBoltEm then
				bajrangBoltEm.Enabled = false
			end
			for _, arc in ipairs(bajrangBlackArcs) do
				if arc.Beam.Parent then
					arc.Beam.Enabled = false
				end
			end
			if bajrangFist and bajrangFist.Parent then
				bajrangFist.Transparency = 1
			end
			if bajrangLight then
				bajrangLight.Brightness = 0
			end
			if bajrangHighlight and bajrangHighlight.Parent then
				bajrangHighlight:Destroy()
				bajrangHighlight = nil
			end
		end

		-- 2.32-3.55s: Triple ShockRings, dawn-gold HalfDome, HakiWaveRing, BlackCore LightningArcs & GroundImpact
		if elapsed >= 2.32 and elapsed <= 3.55 then
			if not impactSpawned then
				impactSpawned = true
				spawnGroundedHalfDome(folder, targetGround, 6.0 * scaleUnit, 3.0 * scaleUnit, 38.0 * scaleUnit, 19.0 * scaleUnit, dawnGold, 0.24, 0.56)
				spawnGroundedHalfDome(folder, targetGround, 4.5 * scaleUnit, 2.2 * scaleUnit, 28.0 * scaleUnit, 14.0 * scaleUnit, pearlWhite, 0.28, 0.46)

				local iAnchor = VFXToolkit.MakeSafePart(
					folder,
					"BajrangImpactAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(targetGround + Vector3.new(0, 0.45 * scaleUnit, 0)),
					dawnGold,
					Enum.Material.SmoothPlastic,
					1
				)
				impactAnchor = iAnchor
				impactLight = session.TrackLight(makeSafePointLight(iAnchor, dawnGold, 42 * scaleUnit, 1.65))

				local hEm = session.TrackEmitter(makeContinuousEmitter(
					iAnchor,
					VFXAssets.Textures.Ptc_HakiWaveRing,
					ColorSequence.new(dawnGold, obsidianHaki),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 6.0 * scaleUnit),
						NumberSequenceKeypoint.new(0.55, 24.0 * scaleUnit),
						NumberSequenceKeypoint.new(1, 38.0 * scaleUnit),
					}),
					14,
					NumberRange.new(0.5 * scaleUnit, 1.4 * scaleUnit),
					NumberRange.new(0.32, 0.48),
					0.48,
					Vector2.new(0, 0)
				))
				hEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
				impactHakiEm = hEm

				local sEm = session.TrackEmitter(makeContinuousEmitter(
					iAnchor,
					VFXAssets.Textures.Ptc_AnimeSmokeCloud,
					ColorSequence.new(pearlWhite, cloudSilver),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 5.5 * scaleUnit),
						NumberSequenceKeypoint.new(0.6, 12.0 * scaleUnit),
						NumberSequenceKeypoint.new(1, 16.5 * scaleUnit),
					}),
					28,
					NumberRange.new(16 * scaleUnit, 34 * scaleUnit),
					NumberRange.new(0.45, 0.80),
					0.32,
					Vector2.new(88, 28)
				))
				sEm.Drag = 3.2
				impactSmokeEm = sEm

				for k = 1, 5 do
					local ang = (k / 5) * math.pi * 2
					local arcEnd = targetGround + Vector3.new(math.cos(ang) * 18 * scaleUnit, (8 + k * 1.4) * scaleUnit, math.sin(ang) * 18 * scaleUnit)
					VFXToolkit.SpawnLightningArcs(folder, targetGround + Vector3.new(0, 1.5 * scaleUnit, 0), arcEnd, {
						ArcCount = 2,
						Color = pureWhite,
						CoreColor = pureWhite,
						Width = 2.1 * scaleUnit,
						Jitter = 3.0 * scaleUnit,
						LifeSec = 0.42,
						IsBlackCore = true,
					})
				end

				emitDirectionalBurst(folder, targetGround + Vector3.new(0, 1.5 * scaleUnit, 0), Vector3.new(0, 1, 0), VFXAssets.Textures.Ptc_BlackFlashBolt, 18, {
					Name = "BajrangBlackFlashImpact",
					Color = ColorSequence.new(pureWhite),
					Size = NumberSequence.new(5.2 * scaleUnit, 0),
					Speed = NumberRange.new(16 * scaleUnit, 38 * scaleUnit),
					Lifetime = NumberRange.new(0.24, 0.46),
					SpreadAngle = Vector2.new(85, 85),
					LightEmission = 0.34,
				})

				VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 4.2 * scaleUnit, 0), dawnGold, 3.0 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
					Radius = 22 * scaleUnit,
					PrimaryColor = dawnGold,
					SecondaryColor = pearlWhite,
					LifeSec = 1.60,
					RockCount = 12,
					LightningCount = 10,
					PlumeHeight = 44 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 4.5 * scaleUnit, 0), VFXAssets.Textures.Canon_NikaCloudRibbon, 7, {
					Name = "BajrangNikaCloudShock",
					Color = ColorSequence.new(pearlWhite, dawnGold),
					Size = NumberSequence.new(10.5 * scaleUnit, 17.5 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
					Lifetime = NumberRange.new(0.32, 0.56),
					SpreadAngle = Vector2.new(145, 75),
					LightEmission = 0.76,
					Brightness = 3.8,
				})
			end

			for i, rTime in ipairs(impactRingClocks) do
				if elapsed >= rTime and not impactRingsFired[i] then
					impactRingsFired[i] = true
					local rCol = if i == 1 then dawnGold elseif i == 2 then pearlWhite else obsidianHaki
					spawnShockRingPulse(
						folder,
						targetGround + Vector3.new(0, (0.24 + i * 0.16) * scaleUnit, 0),
						5.5 * scaleUnit,
						(34 + i * 8.5) * scaleUnit,
						0.55 * scaleUnit,
						rCol,
						0.16,
						0.52
					)
				end
			end

			if elapsed >= 2.52 and not secondaryArcFired then
				secondaryArcFired = true
				for k = 1, 4 do
					local ang = (k / 4) * math.pi * 2 + 0.45
					local arcEnd = targetGround + Vector3.new(math.cos(ang) * 20 * scaleUnit, 11 * scaleUnit, math.sin(ang) * 20 * scaleUnit)
					VFXToolkit.SpawnLightningArcs(folder, targetGround + Vector3.new(0, 1.2 * scaleUnit, 0), arcEnd, {
						ArcCount = 2,
						Color = pureWhite,
						CoreColor = pureWhite,
						Width = 1.75 * scaleUnit,
						Jitter = 2.6 * scaleUnit,
						LifeSec = 0.36,
						IsBlackCore = true,
					})
				end
			end

			local emitActive = elapsed <= 2.95
			if impactHakiEm then
				impactHakiEm.Enabled = emitActive
			end
			if impactSmokeEm then
				impactSmokeEm.Enabled = emitActive
			end
			if impactLight then
				local lFade = VFXToolkit.SubProgress(elapsed, 2.65, 3.50)
				impactLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, 1.65 * (1 - lFade))
			end
		elseif impactSpawned and not impactCleaned then
			impactCleaned = true
			if impactHakiEm then
				impactHakiEm.Enabled = false
			end
			if impactSmokeEm then
				impactSmokeEm.Enabled = false
			end
			if impactLight then
				impactLight.Brightness = 0
			end
		end
	end)
end

-- ============================================================================
-- Exported One Piece Wave 2B Skill Specs
-- ============================================================================
local OP_Wave2B: { SkillModuleSpec } = {
	{
		UnitId = "OP_Shanks",
		Duration = SHANKS_DURATION,
		ComputePose = computeShanksPose,
		PlayVFX = playShanksVFX,
	},
	{
		UnitId = "OP_Shanks_Evo",
		Duration = SHANKS_EVO_DURATION,
		ComputePose = computeShanksEvoPose,
		PlayVFX = playShanksEvoVFX,
	},
	{
		UnitId = "OP_Luffy",
		Duration = LUFFY_DURATION,
		ComputePose = computeLuffyPose,
		PlayVFX = playLuffyVFX,
	},
	{
		UnitId = "OP_Luffy_Evo",
		Duration = LUFFY_EVO_DURATION,
		ComputePose = computeLuffyEvoPose,
		PlayVFX = playLuffyEvoVFX,
	},
}

return OP_Wave2B
