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
-- 5. OP_Shanks: Divine Departure / Kamusari (Episode 1112 Canon, Duration = 3.40s)
-- ============================================================================
local SHANKS_DURATION = 3.40

-- Note on LungeZ sign convention: negative lungeZ (-4.8) moves Shanks +4.8 * scaleUnit
-- studs forward toward targetGround in WorldAndVFXController.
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

	local breath = math.sin(t * 5.2) * liveW
	local hakiQuiver = math.sin(t * 24.0) * 1.15 * liveW

	-- Left arm remains composed and relaxed at Shanks's side throughout (single-handed swordsman)
	local relaxedLeftSh = Vector3.new(4 + breath * 0.3, 2, -10)
	local relaxedLeftEl = Vector3.new(12, 0, 0)

	-- Beat 1 (0.00-0.90s): Single-handed Gryphon draw back over right shoulder/side
	local poseGryphonDraw = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.10, 0),
		Root = Vector3.new(-6, -12, 0),
		Waist = Vector3.new(-8 + breath * 0.9, -36, 0),
		Neck = Vector3.new(10 - breath * 0.5, 34, 0),
		LeftShoulder = relaxedLeftSh,
		LeftElbow = relaxedLeftEl,
		RightShoulder = Vector3.new(52 + hakiQuiver * 0.6, -34, 44),
		RightElbow = Vector3.new(64, 0, 0),
		RightWrist = Vector3.new(-14, -18, 18),
		LeftHip = Vector3.new(22, 6, -8),
		LeftKnee = Vector3.new(-28, 0, 0),
		LeftAnkle = Vector3.new(8, 0, 0),
		RightHip = Vector3.new(-18, -8, 8),
		RightKnee = Vector3.new(-22, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	-- Beat 2 (0.90-1.32s): Low high-speed blitz lunge toward target with Gryphon coiled wide right
	local poseBlitzLunge = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.28, 0),
		Root = Vector3.new(-26, -10, 0),
		Waist = Vector3.new(-20 + hakiQuiver * 0.8, -46, 0),
		Neck = Vector3.new(30, 42, 0),
		LeftShoulder = relaxedLeftSh,
		LeftElbow = relaxedLeftEl,
		RightShoulder = Vector3.new(36, -46, 58),
		RightElbow = Vector3.new(38, 0, 0),
		RightWrist = Vector3.new(-18, -22, 22),
		LeftHip = Vector3.new(48, 8, -10),
		LeftKnee = Vector3.new(-60, 0, 0),
		LeftAnkle = Vector3.new(18, 0, 0),
		RightHip = Vector3.new(-38, -8, 10),
		RightKnee = Vector3.new(-34, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	-- Beat 3 (1.32-1.56s): Violent single-handed horizontal-diagonal Kamusari cleave across body
	local poseKamusariCleave = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.14, 0),
		Root = Vector3.new(-14, 14, 0),
		Waist = Vector3.new(-16, 52, 0),
		Neck = Vector3.new(20, -46, 0),
		LeftShoulder = relaxedLeftSh,
		LeftElbow = relaxedLeftEl,
		RightShoulder = Vector3.new(68, 52, -32),
		RightElbow = Vector3.new(10, 0, 0),
		RightWrist = Vector3.new(-24, 26, -22),
		LeftHip = Vector3.new(36, 10, -10),
		LeftKnee = Vector3.new(-44, 0, 0),
		LeftAnkle = Vector3.new(12, 0, 0),
		RightHip = Vector3.new(-28, -12, 10),
		RightKnee = Vector3.new(-22, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	-- Beat 4 & 5 (1.56-2.95s): Extended Emperor follow-through stance
	local poseFollowThrough = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.10, 0),
		Root = Vector3.new(-8, 10, 0),
		Waist = Vector3.new(-10 + breath * 1.0, 44, 0),
		Neck = Vector3.new(12 - breath * 0.5, -38, 0),
		LeftShoulder = relaxedLeftSh,
		LeftElbow = relaxedLeftEl,
		RightShoulder = Vector3.new(62 + breath * 0.9, 46, -26),
		RightElbow = Vector3.new(14, 0, 0),
		RightWrist = Vector3.new(-18, 22, -16),
		LeftHip = Vector3.new(26, 8, -8),
		LeftKnee = Vector3.new(-32, 0, 0),
		LeftAnkle = Vector3.new(8, 0, 0),
		RightHip = Vector3.new(-20, -8, 8),
		RightKnee = Vector3.new(-18, 0, 0),
		RightAnkle = Vector3.new(8, 0, 0),
	})

	local pose: R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.90 then
		local drawA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.00, 0.72))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseGryphonDraw, drawA)
		lungeZ = lerpNum(0, -0.6, drawA)
	elseif t <= 1.32 then
		local blitzA = easeInCubic(VFXToolkit.SubProgress(t, 0.90, 1.32))
		local coilA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.90, 1.22))
		pose = VFXToolkit.LerpPose(poseGryphonDraw, poseBlitzLunge, coilA)
		hoverY = math.sin(VFXToolkit.SubProgress(t, 0.90, 1.32) * math.pi) * 0.42
		lungeZ = lerpNum(-0.6, -4.8, blitzA)
	elseif t <= 1.56 then
		local cleaveA = easeOutCubic(VFXToolkit.SubProgress(t, 1.32, 1.56))
		pose = VFXToolkit.LerpPose(poseBlitzLunge, poseKamusariCleave, cleaveA)
		hoverY = 0
		lungeZ = lerpNum(-4.8, -5.0, cleaveA)
	elseif t <= 2.35 then
		local followA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.56, 2.35))
		pose = VFXToolkit.LerpPose(poseKamusariCleave, poseFollowThrough, followA)
		lungeZ = lerpNum(-5.0, -4.4, followA)
	elseif t <= 2.95 then
		local holdA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.35, 2.95))
		pose = poseFollowThrough
		lungeZ = lerpNum(-4.4, -3.6, holdA)
	else
		local settleA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.95, SHANKS_DURATION))
		pose = VFXToolkit.LerpPose(poseFollowThrough, VFXToolkit.NeutralPose(), settleA)
		lungeZ = lerpNum(-3.6, 0, settleA)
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
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 14 * scaleUnit, 48)

	-- 3-Tier Episode 1112 Canon Color Palette
	local tier1Core = Color3.fromRGB(255, 250, 245) -- LE=1.0, Brightness=4.6
	local tier2Crimson = Color3.fromRGB(255, 32, 62) -- LE=0.85, Brightness=3.5
	local tier2Gold = Color3.fromRGB(255, 168, 72) -- LE=0.85, Brightness=3.5
	local tier3InkBlack = Color3.fromRGB(8, 4, 12) -- LE=0.0 contrast core
	local tier3DeepCrimson = Color3.fromRGB(210, 18, 44)

	local coreToCrimsonGold = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, tier1Core),
		ColorSequenceKeypoint.new(0.35, tier2Crimson),
		ColorSequenceKeypoint.new(1.0, tier2Gold),
	})
	local crimsonToDeep = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, tier2Crimson),
		ColorSequenceKeypoint.new(0.55, tier3DeepCrimson),
		ColorSequenceKeypoint.new(1.0, tier3InkBlack),
	})
	local crimsonGoldBokeh = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, tier1Core),
		ColorSequenceKeypoint.new(0.45, tier2Gold),
		ColorSequenceKeypoint.new(1.0, tier2Crimson),
	})

	-- Strict 0-volume Attachment helpers (0.05-stud invisible micro-anchor)
	local function makeZeroVolAnchor(name: string, cf: CFrame): (Part, Attachment)
		local p = VFXToolkit.MakeSafePart(
			folder,
			name,
			Enum.PartType.Block,
			Vector3.new(0.05, 0.05, 0.05),
			cf,
			tier3InkBlack,
			Enum.Material.SmoothPlastic,
			1
		)
		local att = Instance.new("Attachment")
		att.Name = name .. "_Att"
		att.Parent = p
		return p, att
	end

	local function makeShanksEmitter(
		att: Attachment,
		name: string,
		textureId: string,
		colorSeq: ColorSequence,
		sizeSeq: NumberSequence,
		rate: number,
		speed: NumberRange,
		lifetime: NumberRange,
		lightEmission: number,
		brightness: number,
		spreadAngle: Vector2,
		orientation: Enum.ParticleOrientation?,
		drag: number?,
		zOffset: number?,
		squash: NumberSequence?
	): ParticleEmitter
		local em = Instance.new("ParticleEmitter")
		em.Name = name
		em.Texture = textureId
		em.Color = colorSeq
		em.Size = sizeSeq
		em.Rate = rate
		em.Speed = speed
		em.Lifetime = lifetime
		em.LightEmission = lightEmission
		em.Brightness = brightness
		em.LightInfluence = 0
		em.SpreadAngle = spreadAngle
		em.Orientation = orientation or Enum.ParticleOrientation.FacingCamera
		em.Drag = drag or 3.4
		em.ZOffset = zOffset or 0.4
		em.Squash = squash or NumberSequence.new(0)
		em.Rotation = NumberRange.new(0, 360)
		em.RotSpeed = NumberRange.new(-150, 150)
		em.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.04),
			NumberSequenceKeypoint.new(0.55, 0.18),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		em.Enabled = rate > 0
		em.Parent = att
		return em
	end

	local function emitZeroVolBurst(
		name: string,
		cf: CFrame,
		textureId: string,
		count: number,
		colorSeq: ColorSequence,
		sizeSeq: NumberSequence,
		speed: NumberRange,
		lifetime: NumberRange,
		lightEmission: number,
		brightness: number,
		spreadAngle: Vector2,
		orientation: Enum.ParticleOrientation?,
		drag: number?,
		zOffset: number?,
		squash: NumberSequence?
	)
		if not folder.Parent then
			return
		end
		local anchor, att = makeZeroVolAnchor(name, cf)
		local em = makeShanksEmitter(
			att,
			name .. "_PE",
			textureId,
			colorSeq,
			sizeSeq,
			0,
			speed,
			lifetime,
			lightEmission,
			brightness,
			spreadAngle,
			orientation,
			drag,
			zOffset,
			squash
		)
		em:Emit(math.max(1, math.floor(count)))
		Debris:AddItem(anchor, lifetime.Max + 0.18)
	end

	-- Conqueror's Haki lightning arc pair: LE=0 pitch-black core + crimson-gold jagged corona
	local function spawnHaoshokuArcs(startPos: Vector3, endPos: Vector3, arcCount: number, width: number, jitter: number, lifeSec: number)
		if not folder.Parent or (endPos - startPos).Magnitude < 0.08 then
			return
		end
		local batch = Instance.new("Folder")
		batch.Name = "ShanksHaoshokuBatch"
		batch.Parent = folder
		VFXToolkit.SpawnLightningArcs(batch, startPos, endPos, {
			ArcCount = arcCount,
			Color = Color3.new(1, 1, 1),
			CoreColor = Color3.new(1, 1, 1),
			Width = width,
			Jitter = jitter,
			LifeSec = lifeSec,
			Segments = 10,
			IsBlackCore = true,
		})
		for _, desc in ipairs(batch:GetDescendants()) do
			if desc:IsA("Beam") then
				desc.LightEmission = 0
				desc.LightInfluence = 0
				desc.Color = ColorSequence.new(Color3.new(1, 1, 1))
			end
		end
		VFXToolkit.SpawnLightningArcs(batch, startPos, endPos, {
			ArcCount = math.max(1, math.floor(arcCount * 0.7)),
			Color = tier2Crimson,
			CoreColor = tier2Gold,
			Width = width * 0.65,
			Jitter = jitter * 1.15,
			LifeSec = lifeSec,
			Segments = 10,
			IsBlackCore = false,
		})
		Debris:AddItem(batch, lifeSec + 0.08)
	end

	-- Discrete client-only impact frame (<= 67ms, guaranteed teardown via session.TrackExternal)
	local function fireLocalKamusariImpactFrame()
		if not ctx.IsLocal then
			return
		end
		local Lighting = game:GetService("Lighting")
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "Shanks_Kamusari_ImpactCC"
		cc.Saturation = -1
		cc.Contrast = -10
		cc.Brightness = 0.20
		cc.Parent = Lighting
		session.TrackExternal(cc)

		task.spawn(function()
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()
			if cc.Parent then
				cc.Saturation = -1
				cc.Contrast = 12
				cc.Brightness = -0.08
				cc.TintColor = Color3.fromRGB(255, 224, 228)
			end
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()
			if cc.Parent then
				cc:Destroy()
			end
		end)
	end

	-- Splintered debris chunks (CanCollide=false, parabolic motion + Exponential fade)
	type DebrisSplinter = {
		Part: Part,
		StartPos: Vector3,
		Vel: Vector3,
		RotVel: Vector3,
		SpawnT: number,
		Life: number,
		FloorY: number,
		Fading: boolean,
	}
	local splinters: { DebrisSplinter } = {}

	local function spawnSplinteredDebris(epicenter: Vector3, forwardDir: Vector3, count: number, nowT: number)
		local floorY = resolveFloor(ctx, epicenter)
		local rightDir = Vector3.new(-forwardDir.Z, 0, forwardDir.X)
		for i = 1, count do
			local spread = ((i - 1) / math.max(1, count - 1) - 0.5) * 2.2
			local launchDir = (forwardDir * (0.65 + math.random() * 0.55) + rightDir * spread).Unit
			local sz = Vector3.new(
				(0.28 + math.random() * 0.45) * scaleUnit,
				(0.22 + math.random() * 0.34) * scaleUnit,
				(0.85 + math.random() * 1.10) * scaleUnit
			)
			local startPos = Vector3.new(epicenter.X, floorY + 0.65 * scaleUnit, epicenter.Z)
				+ rightDir * (spread * 3.5 * scaleUnit)
			local shard = VFXToolkit.MakeSafePart(
				folder,
				"KamusariDebris_" .. tostring(i),
				Enum.PartType.Block,
				sz,
				CFrame.new(startPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
				if i % 3 == 0 then Color3.fromRGB(78, 52, 34) else Color3.fromRGB(32, 28, 34),
				if i % 3 == 0 then Enum.Material.WoodPlanks else Enum.Material.Slate,
				0
			)
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 0, sz.Z * 0.4)
			a0.Parent = shard
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, 0, -sz.Z * 0.4)
			a1.Parent = shard
			local tr = Instance.new("Trail")
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Color = ColorSequence.new(tier2Crimson, tier2Gold)
			tr.LightEmission = 0.85
			tr.LightInfluence = 0
			tr.Lifetime = 0.22
			tr.MinLength = 0.06
			tr.WidthScale = NumberSequence.new(0.45, 0)
			tr.Transparency = NumberSequence.new(0.2, 1)
			tr.Parent = shard

			table.insert(splinters, {
				Part = shard,
				StartPos = startPos,
				Vel = launchDir * ((14 + math.random() * 18) * scaleUnit)
					+ Vector3.new(0, (12 + math.random() * 15) * scaleUnit, 0),
				RotVel = Vector3.new(
					(math.random() * 2 - 1) * 11,
					(math.random() * 2 - 1) * 11,
					(math.random() * 2 - 1) * 11
				),
				SpawnT = nowT,
				Life = 0.85 + math.random() * 0.28,
				FloorY = floorY + sz.Y * 0.45,
				Fading = false,
			})
		end
	end

	-- Beat 1 state (0.00-0.90s)
	local beat1Spawned = false
	local beat1Cleaned = false
	local beat1Pulses = { 0.14, 0.46, 0.74 }
	local beat1PulsesFired = { false, false, false }
	local drawHandAnchor: Part? = nil
	local drawTipAnchor: Part? = nil
	local drawFloorAnchor: Part? = nil
	local drawRingEm: ParticleEmitter? = nil
	local drawBoltEm: ParticleEmitter? = nil
	local drawBeams: { Beam } = {}
	local drawLight: PointLight? = nil

	-- Beat 2 state (0.90-1.32s)
	local beat2Spawned = false
	local beat2LaunchRing = false
	local beat2Cleaned = false
	local blitzSpeedAnchor: Part? = nil
	local blitzSpeedEm: ParticleEmitter? = nil
	local blitzOrigAnchor: Part? = nil
	local blitzTipAnchor: Part? = nil
	local blitzBeams: { Beam } = {}

	-- Beat 3 state (1.32-1.56s)
	local beat3Triggered = false

	-- Beat 4 state (1.56-2.35s)
	local beat4Spawned = false
	local beat4Cleaned = false
	local waveDir = resolveHorizDir(initRig.RootPos, targetGround, initRig.FlatFwd)
	local waveStartPos = initRig.RootPos
	local waveEndPos = targetGround
	local waveOuterMesh: BasePart? = nil
	local waveCoreMesh: BasePart? = nil
	local waveInkMesh: BasePart? = nil
	local waveWingAttL: Attachment? = nil
	local waveWingAttR: Attachment? = nil
	local waveWingTrailL: Part? = nil
	local waveWingTrailR: Part? = nil
	local waveWingBeams: { Beam } = {}
	local waveBoltAnchor: Part? = nil
	local waveBoltEm: ParticleEmitter? = nil
	local waveLight: PointLight? = nil
	local waveEruptClocks = { 1.66, 1.88, 2.10 }
	local waveEruptFired = { false, false, false }

	-- Beat 5 state (2.35-2.95s)
	local beat5Spawned = false
	local beat5SparkFired = false
	local groundTrenchDecal: Decal? = nil
	local groundScorchDecal: Decal? = nil
	local groundGlowImg: ImageLabel? = nil

	-- Beat 6 state (2.95-3.40s)
	local beat6GlowFade = false
	local beat6BokehFired = false
	local beat6DarkFade = false

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)
		local floorY = resolveFloor(ctx, rig.RootPos)
		local aimDir = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
		local gryphonTipPos = rHandPos + aimDir * (2.6 * scaleUnit) + rig.FlatRight * (0.9 * scaleUnit)

		-- Animate splintered debris parabolically
		local gravity = 46 * scaleUnit
		for _, sp in ipairs(splinters) do
			if sp.Part.Parent then
				local age = elapsed - sp.SpawnT
				if age >= 0 then
					local x = sp.StartPos.X + sp.Vel.X * age
					local z = sp.StartPos.Z + sp.Vel.Z * age
					local y = sp.StartPos.Y + sp.Vel.Y * age - 0.5 * gravity * age * age
					if y < sp.FloorY then
						y = sp.FloorY
					end
					sp.Part.CFrame = CFrame.new(x, y, z)
						* CFrame.Angles(sp.RotVel.X * age, sp.RotVel.Y * age, sp.RotVel.Z * age)
					if age >= sp.Life * 0.65 and not sp.Fading then
						sp.Fading = true
						TweenService:Create(
							sp.Part,
							TweenInfo.new(math.max(0.18, sp.Life * 0.35), Enum.EasingStyle.Exponential, Enum.EasingDirection.In),
							{ Transparency = 1, Size = Vector3.new(0.05, 0.05, 0.05) }
						):Play()
					end
				end
			end
		end

		-- ====================================================================
		-- BEAT 1 (0.00s - 0.90s): Single-Handed Gryphon Draw & Haoshoku Charge
		-- ====================================================================
		if elapsed >= 0.02 and elapsed <= 0.90 then
			local bladeBackTip = rHandPos - aimDir * (2.8 * scaleUnit) + rig.FlatRight * (1.8 * scaleUnit) + Vector3.new(0, 1.1 * scaleUnit, 0)
			if not beat1Spawned then
				beat1Spawned = true
				local hPart, hAtt = makeZeroVolAnchor("ShanksDrawHand", CFrame.new(rHandPos))
				local tPart, tAtt = makeZeroVolAnchor("ShanksDrawTip", CFrame.new(bladeBackTip))
				local fPart, fAtt = makeZeroVolAnchor("ShanksDrawFloor", CFrame.new(rig.RootPos.X, floorY + 0.04, rig.RootPos.Z))
				drawHandAnchor = hPart
				drawTipAnchor = tPart
				drawFloorAnchor = fPart

				-- Crimson-black Beam_BlackLightningCore (LE=0) + Beam_LightningJagged along Gryphon
				local blackBeam = Instance.new("Beam")
				blackBeam.Name = "GryphonDrawBlackHaki"
				blackBeam.Attachment0 = hAtt
				blackBeam.Attachment1 = tAtt
				blackBeam.Texture = VFXAssets.Textures.Beam_BlackLightningCore
				blackBeam.TextureMode = Enum.TextureMode.Wrap
				blackBeam.TextureLength = 3.2 * scaleUnit
				blackBeam.TextureSpeed = 6.0
				blackBeam.Segments = 12
				blackBeam.FaceCamera = true
				blackBeam.Width0 = 1.45 * scaleUnit
				blackBeam.Width1 = 0.65 * scaleUnit
				blackBeam.LightEmission = 0.0
				blackBeam.Brightness = 1.0
				blackBeam.LightInfluence = 0
				blackBeam.Color = ColorSequence.new(Color3.new(1, 1, 1))
				blackBeam.Transparency = NumberSequence.new(0.06)
				blackBeam.Parent = hPart
				session.TrackBeam(blackBeam)
				table.insert(drawBeams, blackBeam)

				local crimsonBeam = Instance.new("Beam")
				crimsonBeam.Name = "GryphonDrawCrimsonJagged"
				crimsonBeam.Attachment0 = hAtt
				crimsonBeam.Attachment1 = tAtt
				crimsonBeam.Texture = VFXAssets.Textures.Beam_LightningJagged
				crimsonBeam.TextureMode = Enum.TextureMode.Wrap
				crimsonBeam.TextureLength = 3.0 * scaleUnit
				crimsonBeam.TextureSpeed = 8.5
				crimsonBeam.Segments = 12
				crimsonBeam.FaceCamera = true
				crimsonBeam.Width0 = 1.05 * scaleUnit
				crimsonBeam.Width1 = 0.45 * scaleUnit
				crimsonBeam.LightEmission = 0.85
				crimsonBeam.Brightness = 3.5
				crimsonBeam.LightInfluence = 0
				crimsonBeam.ZOffset = 0.15
				crimsonBeam.Color = coreToCrimsonGold
				crimsonBeam.Transparency = NumberSequence.new(0.08)
				crimsonBeam.Parent = hPart
				session.TrackBeam(crimsonBeam)
				table.insert(drawBeams, crimsonBeam)

				-- Grounded Ptc_HakiWaveRing ripples at Shanks's feet (ResolveFloorY + 0.04)
				drawRingEm = session.TrackEmitter(makeShanksEmitter(
					fAtt,
					"ShanksFootHakiRing",
					VFXAssets.Textures.Ptc_HakiWaveRing,
					crimsonToDeep,
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 2.2 * scaleUnit),
						NumberSequenceKeypoint.new(0.5, 11.0 * scaleUnit),
						NumberSequenceKeypoint.new(1, 17.5 * scaleUnit),
					}),
					6,
					NumberRange.new(0.02, 0.05),
					NumberRange.new(0.36, 0.52),
					0.62,
					3.0,
					Vector2.new(2, 2),
					Enum.ParticleOrientation.VelocityPerpendicular,
					0,
					0.2
				))

				-- Conqueror's Haki black-crimson bolts crackling off Gryphon's hilt/blade
				drawBoltEm = session.TrackEmitter(makeShanksEmitter(
					hAtt,
					"ShanksDrawHakiBolts",
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(tier2Crimson, tier3DeepCrimson),
					NumberSequence.new(1.8 * scaleUnit, 0.3 * scaleUnit),
					16,
					NumberRange.new(5 * scaleUnit, 12 * scaleUnit),
					NumberRange.new(0.14, 0.26),
					0.0,
					1.0,
					Vector2.new(180, 180),
					Enum.ParticleOrientation.FacingCamera,
					3.8,
					0.6
				))

				drawLight = session.TrackLight(makeSafePointLight(hPart, tier2Crimson, 18 * scaleUnit, 1.35))
			end

			if drawHandAnchor and drawHandAnchor.Parent then
				drawHandAnchor.CFrame = CFrame.new(rHandPos)
			end
			if drawTipAnchor and drawTipAnchor.Parent then
				drawTipAnchor.CFrame = CFrame.new(bladeBackTip)
			end
			if drawFloorAnchor and drawFloorAnchor.Parent then
				drawFloorAnchor.CFrame = CFrame.new(rig.RootPos.X, floorY + 0.04, rig.RootPos.Z)
			end
			for idx, bm in ipairs(drawBeams) do
				if bm.Parent then
					local osc = math.sin(elapsed * 26 + idx * 1.6) * 0.9 * scaleUnit
					bm.CurveSize0 = osc
					bm.CurveSize1 = -osc
				end
			end

			for i, pTime in ipairs(beat1Pulses) do
				if elapsed >= pTime and not beat1PulsesFired[i] then
					beat1PulsesFired[i] = true
					local sideSign = if i % 2 == 0 then 1 else -1
					local groundPt = Vector3.new(
						rig.RootPos.X + rig.FlatRight.X * (sideSign * (4.2 + i) * scaleUnit),
						floorY + 0.08,
						rig.RootPos.Z + rig.FlatRight.Z * (sideSign * (4.2 + i) * scaleUnit)
					)
					spawnHaoshokuArcs(bladeBackTip, groundPt, 2, 0.95 * scaleUnit, 1.6 * scaleUnit, 0.24)
					-- Grounded pitch-black contrast ring + crimson ring
					emitZeroVolBurst(
						"ShanksHakiFootInk_" .. tostring(i),
						CFrame.new(rig.RootPos.X, floorY + 0.04, rig.RootPos.Z),
						VFXAssets.Textures.Ptc_HakiWaveRing,
						1,
						ColorSequence.new(tier3InkBlack),
						NumberSequence.new(2.5 * scaleUnit, (12 + i * 2.5) * scaleUnit),
						NumberRange.new(0.02, 0.04),
						NumberRange.new(0.32, 0.42),
						0.0,
						1.0,
						Vector2.new(2, 2),
						Enum.ParticleOrientation.VelocityPerpendicular,
						0,
						0.1
					)
				end
			end
		elseif beat1Spawned and not beat1Cleaned then
			beat1Cleaned = true
			if drawRingEm then
				drawRingEm.Enabled = false
			end
			if drawBoltEm then
				drawBoltEm.Enabled = false
			end
			for _, bm in ipairs(drawBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			if drawLight then
				drawLight.Brightness = 0
			end
		end

		-- ====================================================================
		-- BEAT 2 (0.90s - 1.32s): High-Speed Blitz Lunge
		-- ====================================================================
		if elapsed >= 0.90 and elapsed <= 1.33 then
			local backDir = -aimDir
			if not beat2Spawned then
				beat2Spawned = true
				local spdPart, spdAtt = makeZeroVolAnchor(
					"ShanksBlitzSpeed",
					safeLookCF(torsoPos, backDir) * CFrame.Angles(math.rad(-90), 0, 0)
				)
				blitzSpeedAnchor = spdPart
				blitzSpeedEm = session.TrackEmitter(makeShanksEmitter(
					spdAtt,
					"ShanksBlitzSpeedLines",
					VFXAssets.Textures.Ptc_SpeedLines,
					coreToCrimsonGold,
					NumberSequence.new(2.2 * scaleUnit, 0.30 * scaleUnit),
					48,
					NumberRange.new(32 * scaleUnit, 56 * scaleUnit),
					NumberRange.new(0.12, 0.22),
					1.0,
					4.4,
					Vector2.new(18, 18),
					Enum.ParticleOrientation.VelocityParallel,
					2.4,
					0.6
				))

				local origP, origAtt = makeZeroVolAnchor("ShanksBlitzOrig", CFrame.new(rHandPos))
				local tipP, tipAtt = makeZeroVolAnchor("ShanksBlitzTip", CFrame.new(rHandPos))
				blitzOrigAnchor = origP
				blitzTipAnchor = tipP

				local function addBlitzRibbon(name: string, tex: string, colSeq: ColorSequence, width: number, le: number, bright: number, zOff: number)
					local bm = Instance.new("Beam")
					bm.Name = name
					bm.Attachment0 = tipAtt
					bm.Attachment1 = origAtt
					bm.Texture = tex
					bm.TextureMode = Enum.TextureMode.Wrap
					bm.TextureLength = 6.5 * scaleUnit
					bm.TextureSpeed = 9.0
					bm.Segments = 10
					bm.FaceCamera = true
					bm.Width0 = width
					bm.Width1 = width * 0.20
					bm.LightEmission = le
					bm.Brightness = bright
					bm.LightInfluence = 0
					bm.ZOffset = zOff
					bm.Color = colSeq
					bm.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.04),
						NumberSequenceKeypoint.new(0.75, 0.25),
						NumberSequenceKeypoint.new(1, 1.0),
					})
					bm.Parent = origP
					session.TrackBeam(bm)
					table.insert(blitzBeams, bm)
				end

				addBlitzRibbon("ShanksBlitzInk", VFXAssets.Textures.Beam_BlackLightningCore, ColorSequence.new(Color3.new(1, 1, 1)), 2.2 * scaleUnit, 0.0, 1.0, -0.30)
				addBlitzRibbon("ShanksBlitzRibbon", VFXAssets.Textures.Beam_SlashRibbon, coreToCrimsonGold, 1.75 * scaleUnit, 0.85, 3.5, 0.05)
				addBlitzRibbon("ShanksBlitzCore", VFXAssets.Textures.Beam_SlashRibbon, ColorSequence.new(tier1Core), 0.52 * scaleUnit, 1.0, 4.6, 0.22)
			end

			if elapsed >= 0.92 and not beat2LaunchRing then
				beat2LaunchRing = true
				local launchCF = safeLookCF(rig.RootPos + backDir * (1.0 * scaleUnit), aimDir) * CFrame.Angles(math.rad(-90), 0, 0)
				emitZeroVolBurst(
					"ShanksBlitzLaunchRing",
					launchCF,
					VFXAssets.Textures.Ptc_ShockRingSharp,
					2,
					coreToCrimsonGold,
					NumberSequence.new(1.8 * scaleUnit, 11.5 * scaleUnit),
					NumberRange.new(0.02, 0.04),
					NumberRange.new(0.24, 0.34),
					1.0,
					4.6,
					Vector2.new(2, 2),
					Enum.ParticleOrientation.VelocityPerpendicular,
					0,
					0.5
				)
				emitZeroVolBurst(
					"ShanksBlitzFloorRing",
					CFrame.new(rig.RootPos.X, floorY + 0.04, rig.RootPos.Z),
					VFXAssets.Textures.Ptc_HakiWaveRing,
					2,
					crimsonToDeep,
					NumberSequence.new(2.0 * scaleUnit, 11.0 * scaleUnit),
					NumberRange.new(0.02, 0.04),
					NumberRange.new(0.28, 0.40),
					0.65,
					3.0,
					Vector2.new(3, 3),
					Enum.ParticleOrientation.VelocityPerpendicular,
					0,
					0.2
				)
			end

			if blitzSpeedAnchor and blitzSpeedAnchor.Parent then
				blitzSpeedAnchor.CFrame = safeLookCF(torsoPos, backDir) * CFrame.Angles(math.rad(-90), 0, 0)
			end
			if blitzTipAnchor and blitzTipAnchor.Parent then
				blitzTipAnchor.CFrame = CFrame.new(rHandPos + rig.FlatRight * (0.65 * scaleUnit))
			end
			-- Brief compression pinch (1.26-1.32s) right before Kamusari impact
			if blitzSpeedEm then
				blitzSpeedEm.Enabled = elapsed < 1.26
			end
		elseif beat2Spawned and not beat2Cleaned then
			beat2Cleaned = true
			if blitzSpeedEm then
				blitzSpeedEm.Enabled = false
			end
			for _, bm in ipairs(blitzBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
		end

		-- ====================================================================
		-- BEAT 3 (1.32s - 1.56s): Kamusari Cleave & Impact Frame
		-- ====================================================================
		if elapsed >= 1.32 and not beat3Triggered then
			beat3Triggered = true
			local cleaveDir = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
			local targetFloorY = resolveFloor(ctx, targetGround)
			local cleavePos = rig.RootPos + cleaveDir * (3.2 * scaleUnit) + Vector3.new(0, 1.4 * scaleUnit, 0)
			local targetImpactPos = Vector3.new(targetGround.X, targetFloorY + 2.8 * scaleUnit, targetGround.Z)

			fireLocalKamusariImpactFrame()
			VFXToolkit.CameraJuice({
				Epicenter = targetImpactPos,
				Tier = "Impact",
				Intensity = 1.35,
				Duration = 0.30,
				FovPunch = 11,
				IsLocal = ctx.IsLocal,
			})

			-- Crisp Sakuga hit flash at cleave release + target epicenter
			VFXToolkit.SpawnSakugaHitFlash(folder, cleavePos, tier2Crimson, 1.75 * scaleUnit)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetImpactPos, tier1Core, 2.05 * scaleUnit)

			-- Blinding white-hot curved Mesh_SlashCrescent sweeping horizontally-diagonally across target
			local sweepStartCF = CFrame.lookAt(cleavePos, cleavePos + cleaveDir, Vector3.yAxis)
				* CFrame.Angles(0, math.rad(42), math.rad(-14))
			local sweepEndCF = CFrame.lookAt(targetImpactPos, targetImpactPos + cleaveDir, Vector3.yAxis)
				* CFrame.Angles(0, math.rad(-42), math.rad(-14))
			local sweepTI = TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

			local cleaveCore = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SlashCrescent",
				Vector3.new(15 * scaleUnit, 0.55 * scaleUnit, 9.5 * scaleUnit),
				sweepStartCF,
				tier1Core,
				Enum.Material.Neon,
				0.02
			)
			TweenService:Create(cleaveCore, sweepTI, {
				CFrame = sweepEndCF,
				Size = Vector3.new(26 * scaleUnit, 0.32 * scaleUnit, 15 * scaleUnit),
				Transparency = 1,
			}):Play()
			Debris:AddItem(cleaveCore, 0.34)

			local cleaveCrimson = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SlashCrescent",
				Vector3.new(17.5 * scaleUnit, 0.85 * scaleUnit, 11.0 * scaleUnit),
				sweepStartCF * CFrame.new(0, 0, 0.25 * scaleUnit),
				tier2Crimson,
				Enum.Material.Neon,
				0.10
			)
			TweenService:Create(cleaveCrimson, sweepTI, {
				CFrame = sweepEndCF * CFrame.new(0, 0, 0.35 * scaleUnit),
				Size = Vector3.new(29 * scaleUnit, 0.50 * scaleUnit, 17 * scaleUnit),
				Transparency = 1,
			}):Play()
			Debris:AddItem(cleaveCrimson, 0.34)

			local cleaveInk = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SlashCrescent",
				Vector3.new(18.5 * scaleUnit, 0.72 * scaleUnit, 11.6 * scaleUnit),
				sweepStartCF * CFrame.new(0, 0, 0.65 * scaleUnit),
				tier3InkBlack,
				Enum.Material.SmoothPlastic,
				0.06
			)
			TweenService:Create(cleaveInk, sweepTI, {
				CFrame = sweepEndCF * CFrame.new(0, 0, 0.85 * scaleUnit),
				Size = Vector3.new(30 * scaleUnit, 0.45 * scaleUnit, 18 * scaleUnit),
				Transparency = 1,
			}):Play()
			Debris:AddItem(cleaveInk, 0.34)

			-- Staggered Ptc_ShockRingSharp rings + radial crimson-white & outrunning black ink sparks
			for i = 1, 2 do
				task.delay((i - 1) * 0.04, function()
					if not folder.Parent then
						return
					end
					emitZeroVolBurst(
						"KamusariCleaveShockRing_" .. tostring(i),
						CFrame.new(targetImpactPos) * CFrame.Angles(math.rad((i - 1) * 28), 0, math.rad(-14)),
						VFXAssets.Textures.Ptc_ShockRingSharp,
						1,
						coreToCrimsonGold,
						NumberSequence.new(2.2 * scaleUnit, (14.5 + i * 4.5) * scaleUnit),
						NumberRange.new(0.01, 0.03),
						NumberRange.new(0.22 + i * 0.04, 0.30 + i * 0.04),
						1.0,
						4.6,
						Vector2.new(2, 2),
						Enum.ParticleOrientation.VelocityPerpendicular,
						0,
						0.7
					)
				end)
			end
			emitZeroVolBurst(
				"KamusariCleaveSparksCore",
				CFrame.new(targetImpactPos),
				VFXAssets.Textures.Ptc_SparkStreak,
				24,
				coreToCrimsonGold,
				NumberSequence.new(1.5 * scaleUnit, 0),
				NumberRange.new(24 * scaleUnit, 48 * scaleUnit),
				NumberRange.new(0.18, 0.32),
				1.0,
				4.6,
				Vector2.new(180, 180),
				Enum.ParticleOrientation.VelocityParallel,
				5.0,
				0.8,
				NumberSequence.new(-0.65)
			)
			emitZeroVolBurst(
				"KamusariCleaveSparksInk",
				CFrame.new(targetImpactPos),
				VFXAssets.Textures.Ptc_SparkStreak,
				16,
				ColorSequence.new(tier3InkBlack),
				NumberSequence.new(1.9 * scaleUnit, 0),
				NumberRange.new(30 * scaleUnit, 56 * scaleUnit),
				NumberRange.new(0.22, 0.38),
				0.0,
				1.0,
				Vector2.new(180, 180),
				Enum.ParticleOrientation.VelocityParallel,
				4.6,
				-0.6,
				NumberSequence.new(-0.65)
			)
		end

		-- ====================================================================
		-- BEAT 4 (1.56s - 2.35s): Colossal Kamusari Energy Wave Payload
		-- ====================================================================
		if elapsed >= 1.56 and elapsed <= 2.36 then
			if not beat4Spawned then
				beat4Spawned = true
				waveDir = resolveHorizDir(rig.RootPos, targetGround, rig.FlatFwd)
				local waveY = math.max(floorY + 2.4 * scaleUnit, rig.RootPos.Y + 0.35 * scaleUnit)
				waveStartPos = Vector3.new(rig.RootPos.X, waveY, rig.RootPos.Z) + waveDir * (2.2 * scaleUnit)
				local travelDist = math.max(
					24 * scaleUnit,
					Vector3.new(targetGround.X - waveStartPos.X, 0, targetGround.Z - waveStartPos.Z).Magnitude + 11 * scaleUnit
				)
				waveEndPos = waveStartPos + waveDir * travelDist

				local startCF = CFrame.lookAt(waveStartPos, waveStartPos + waveDir, Vector3.yAxis)
					* CFrame.Angles(0, 0, math.rad(-10))

				-- 3-Tier Colossal Curved Kamusari Wave (Crimson Outer + White-Hot Razor Core + Pitch-Black Ink Wake)
				local outerM = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SlashCrescent",
					Vector3.new(19 * scaleUnit, 1.25 * scaleUnit, 11.5 * scaleUnit),
					startCF,
					tier2Crimson,
					Enum.Material.Neon,
					0.10
				)
				local coreM = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SlashCrescent",
					Vector3.new(16.5 * scaleUnit, 0.65 * scaleUnit, 9.6 * scaleUnit),
					startCF * CFrame.new(0, 0, -0.45 * scaleUnit),
					tier1Core,
					Enum.Material.Neon,
					0.02
				)
				local inkM = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SlashCrescent",
					Vector3.new(20.5 * scaleUnit, 1.05 * scaleUnit, 12.2 * scaleUnit),
					startCF * CFrame.new(0, 0, 0.72 * scaleUnit),
					tier3InkBlack,
					Enum.Material.SmoothPlastic,
					0.05
				)
				waveOuterMesh = outerM
				waveCoreMesh = coreM
				waveInkMesh = inkM
				waveLight = session.TrackLight(makeSafePointLight(outerM, tier2Crimson, 32 * scaleUnit, 1.60))

				-- Flanking Beam_SlashRibbon wing-arcs + Conqueror's Haki black-lightning tendrils
				local wAttL = Instance.new("Attachment")
				wAttL.Position = Vector3.new(-9.0 * scaleUnit, 0, 0.8 * scaleUnit)
				wAttL.Parent = outerM
				local wAttR = Instance.new("Attachment")
				wAttR.Position = Vector3.new(9.0 * scaleUnit, 0, 0.8 * scaleUnit)
				wAttR.Parent = outerM
				waveWingAttL = wAttL
				waveWingAttR = wAttR

				local trailL, trailLAtt = makeZeroVolAnchor("KamusariWingTailL", CFrame.new(waveStartPos))
				local trailR, trailRAtt = makeZeroVolAnchor("KamusariWingTailR", CFrame.new(waveStartPos))
				waveWingTrailL = trailL
				waveWingTrailR = trailR

				local function addWaveBeam(name: string, a0: Attachment, a1: Attachment, tex: string, colSeq: ColorSequence, w0: number, w1: number, le: number, bright: number, zOff: number)
					local bm = Instance.new("Beam")
					bm.Name = name
					bm.Attachment0 = a0
					bm.Attachment1 = a1
					bm.Texture = tex
					bm.TextureMode = Enum.TextureMode.Wrap
					bm.TextureLength = 10 * scaleUnit
					bm.TextureSpeed = 7.5
					bm.Segments = 14
					bm.FaceCamera = true
					bm.Width0 = w0
					bm.Width1 = w1
					bm.LightEmission = le
					bm.Brightness = bright
					bm.LightInfluence = 0
					bm.ZOffset = zOff
					bm.Color = colSeq
					bm.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.04),
						NumberSequenceKeypoint.new(0.75, 0.24),
						NumberSequenceKeypoint.new(1, 1.0),
					})
					bm.Parent = outerM
					session.TrackBeam(bm)
					table.insert(waveWingBeams, bm)
				end

				-- Left & Right flanking slash-ribbon wings + pitch-black Haoshoku tendrils
				addWaveBeam("KamusariWingL_Ribbon", wAttL, trailLAtt, VFXAssets.Textures.Beam_SlashRibbon, coreToCrimsonGold, 4.6 * scaleUnit, 0.8 * scaleUnit, 0.85, 3.5, 0.05)
				addWaveBeam("KamusariWingL_Black", wAttL, trailLAtt, VFXAssets.Textures.Beam_BlackLightningCore, ColorSequence.new(Color3.new(1, 1, 1)), 3.6 * scaleUnit, 1.0 * scaleUnit, 0.0, 1.0, -0.25)
				addWaveBeam("KamusariWingR_Ribbon", wAttR, trailRAtt, VFXAssets.Textures.Beam_SlashRibbon, coreToCrimsonGold, 4.6 * scaleUnit, 0.8 * scaleUnit, 0.85, 3.5, 0.05)
				addWaveBeam("KamusariWingR_Black", wAttR, trailRAtt, VFXAssets.Textures.Beam_BlackLightningCore, ColorSequence.new(Color3.new(1, 1, 1)), 3.6 * scaleUnit, 1.0 * scaleUnit, 0.0, 1.0, -0.25)

				-- Continuous 0-volume Attachment Ptc_BlackFlashBolt emitter riding the wave crest
				local bAnchor, bAtt = makeZeroVolAnchor("KamusariWaveBoltAnchor", startCF)
				waveBoltAnchor = bAnchor
				waveBoltEm = session.TrackEmitter(makeShanksEmitter(
					bAtt,
					"KamusariWaveBlackBolts",
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(tier2Crimson, tier3DeepCrimson),
					NumberSequence.new(3.2 * scaleUnit, 0.5 * scaleUnit),
					28,
					NumberRange.new(10 * scaleUnit, 24 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.0,
					1.0,
					Vector2.new(180, 65),
					Enum.ParticleOrientation.FacingCamera,
					3.4,
					0.7
				))

				-- Launch 10 splintered debris chunks bursting forward from targetGround
				spawnSplinteredDebris(targetGround, waveDir, 10, elapsed)
			end

			local flyU = easeOutCubic(VFXToolkit.SubProgress(elapsed, 1.56, 2.18))
			local fadeA = VFXToolkit.SubProgress(elapsed, 2.02, 2.35)
			local curPos = waveStartPos:Lerp(waveEndPos, flyU)
			local curCF = CFrame.lookAt(curPos, curPos + waveDir, Vector3.yAxis) * CFrame.Angles(0, 0, math.rad(-10))
			local curW = lerpNum(19, 34, flyU) * scaleUnit
			local curD = lerpNum(11.5, 20.5, flyU) * scaleUnit
			local waveRight = Vector3.new(-waveDir.Z, 0, waveDir.X)

			if waveOuterMesh and waveOuterMesh.Parent then
				waveOuterMesh.Size = Vector3.new(curW, lerpNum(1.25, 0.65, fadeA) * scaleUnit, curD)
				waveOuterMesh.CFrame = curCF
				waveOuterMesh.Transparency = lerpNum(0.10, 1, fadeA)
			end
			if waveCoreMesh and waveCoreMesh.Parent then
				waveCoreMesh.Size = Vector3.new(curW * 0.85, lerpNum(0.65, 0.32, fadeA) * scaleUnit, curD * 0.82)
				waveCoreMesh.CFrame = curCF * CFrame.new(0, 0, -0.45 * scaleUnit)
				waveCoreMesh.Transparency = lerpNum(0.02, 1, fadeA)
			end
			if waveInkMesh and waveInkMesh.Parent then
				waveInkMesh.Size = Vector3.new(curW * 1.04, lerpNum(1.05, 0.55, fadeA) * scaleUnit, curD * 1.04)
				waveInkMesh.CFrame = curCF * CFrame.new(0, 0, 0.72 * scaleUnit)
				waveInkMesh.Transparency = lerpNum(0.05, 1, fadeA)
			end
			if waveWingAttL and waveWingAttL.Parent then
				waveWingAttL.Position = Vector3.new(-curW * 0.46, 0, 0.8 * scaleUnit)
			end
			if waveWingAttR and waveWingAttR.Parent then
				waveWingAttR.Position = Vector3.new(curW * 0.46, 0, 0.8 * scaleUnit)
			end

			local backPos = waveStartPos:Lerp(curPos, math.max(0, flyU - 0.42))
			if waveWingTrailL and waveWingTrailL.Parent then
				waveWingTrailL.CFrame = CFrame.new(backPos - waveRight * (curW * 0.28))
			end
			if waveWingTrailR and waveWingTrailR.Parent then
				waveWingTrailR.CFrame = CFrame.new(backPos + waveRight * (curW * 0.28))
			end
			for idx, bm in ipairs(waveWingBeams) do
				if bm.Parent then
					local osc = math.sin(elapsed * 24 + idx * 1.4) * 3.2 * scaleUnit
					bm.CurveSize0 = osc
					bm.CurveSize1 = -osc
					bm.Transparency = NumberSequence.new(lerpNum(0.06, 1, fadeA))
				end
			end
			if waveBoltAnchor and waveBoltAnchor.Parent then
				waveBoltAnchor.CFrame = curCF
			end
			if waveBoltEm then
				waveBoltEm.Enabled = elapsed <= 2.15
			end
			if waveLight then
				waveLight.Brightness = 1.60 * (1 - fadeA)
			end

			-- Staggered Conqueror's Haki lightning eruptions flanking the surging Kamusari wave
			for i, erTime in ipairs(waveEruptClocks) do
				if elapsed >= erTime and not waveEruptFired[i] then
					waveEruptFired[i] = true
					local frac = i / #waveEruptClocks
					local eruptPt = waveStartPos:Lerp(waveEndPos, frac * 0.90)
					local eruptFloor = resolveFloor(ctx, eruptPt)
					local sideSign = if i % 2 == 0 then 1 else -1
					spawnHaoshokuArcs(
						Vector3.new(eruptPt.X, eruptFloor + 0.08, eruptPt.Z),
						eruptPt + Vector3.new(0, (6.5 + i * 1.4) * scaleUnit, 0) + waveRight * (sideSign * 8.5 * scaleUnit),
						3,
						1.45 * scaleUnit,
						2.4 * scaleUnit,
						0.26
					)
					spawnHaoshokuArcs(
						eruptPt - waveRight * (9.0 * scaleUnit),
						eruptPt + waveRight * (9.0 * scaleUnit) + Vector3.new(0, 2.0 * scaleUnit, 0),
						2,
						1.15 * scaleUnit,
						2.0 * scaleUnit,
						0.24
					)
				end
			end
		elseif beat4Spawned and not beat4Cleaned then
			beat4Cleaned = true
			if waveBoltEm then
				waveBoltEm.Enabled = false
			end
			for _, bm in ipairs(waveWingBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			if waveOuterMesh and waveOuterMesh.Parent then
				waveOuterMesh.Transparency = 1
			end
			if waveCoreMesh and waveCoreMesh.Parent then
				waveCoreMesh.Transparency = 1
			end
			if waveInkMesh and waveInkMesh.Parent then
				waveInkMesh.Transparency = 1
			end
			if waveLight then
				waveLight.Brightness = 0
			end
		end

		-- ====================================================================
		-- BEAT 5 (2.35s - 2.95s): Follow-Through & Crimson-Gold Ground Aftermath
		-- ====================================================================
		if elapsed >= 2.35 and not beat5Spawned then
			beat5Spawned = true
			local targetFloorY = resolveFloor(ctx, targetGround) + 0.04
			local waveYaw = math.atan2(-waveDir.X, -waveDir.Z)

			-- 1. Ground_LinearTrench (pitch-black scorched cleave trench at ResolveFloorY + 0.04)
			local trenchPlate = VFXToolkit.MakeSafePart(
				folder,
				"KamusariGroundTrench",
				Enum.PartType.Block,
				Vector3.new(13.5 * scaleUnit, 0.05, 25.0 * scaleUnit),
				CFrame.new(targetGround.X, targetFloorY, targetGround.Z) * CFrame.Angles(0, waveYaw, 0),
				tier3InkBlack,
				Enum.Material.SmoothPlastic,
				1
			)
			local tDecal = Instance.new("Decal")
			tDecal.Face = Enum.NormalId.Top
			tDecal.Texture = VFXAssets.Textures.Ground_LinearTrench
			tDecal.Color3 = tier3InkBlack
			tDecal.Transparency = 0.06
			tDecal.Parent = trenchPlate
			groundTrenchDecal = tDecal

			-- 2. Ground_ScorchMark (deep scorch crater center at +0.015 above trench)
			local scorchPlate = VFXToolkit.MakeSafePart(
				folder,
				"KamusariGroundScorch",
				Enum.PartType.Block,
				Vector3.new(20.0 * scaleUnit, 0.05, 20.0 * scaleUnit),
				CFrame.new(targetGround.X, targetFloorY + 0.015, targetGround.Z) * CFrame.Angles(0, waveYaw + 0.4, 0),
				tier3InkBlack,
				Enum.Material.SmoothPlastic,
				1
			)
			local sDecal = Instance.new("Decal")
			sDecal.Face = Enum.NormalId.Top
			sDecal.Texture = VFXAssets.Textures.Ground_ScorchMark
			sDecal.Color3 = Color3.fromRGB(16, 8, 12)
			sDecal.Transparency = 0.10
			sDecal.Parent = scorchPlate
			groundScorchDecal = sDecal

			-- 3. Glowing crimson-gold emissive trench fissure overlay (cools gold -> crimson)
			local glowPlate = VFXToolkit.MakeSafePart(
				folder,
				"KamusariGroundGlow",
				Enum.PartType.Block,
				Vector3.new(14.5 * scaleUnit, 0.05, 23.0 * scaleUnit),
				CFrame.new(targetGround.X, targetFloorY + 0.03, targetGround.Z) * CFrame.Angles(0, waveYaw, 0),
				tier2Gold,
				Enum.Material.SmoothPlastic,
				1
			)
			local sgui = Instance.new("SurfaceGui")
			sgui.Face = Enum.NormalId.Top
			sgui.LightInfluence = 0
			sgui.Brightness = 4.2
			sgui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			sgui.PixelsPerStud = 32
			sgui.Parent = glowPlate
			local gImg = Instance.new("ImageLabel")
			gImg.Size = UDim2.fromScale(1, 1)
			gImg.BackgroundTransparency = 1
			gImg.Image = VFXAssets.Textures.Ground_EnergyFissureGlow
			gImg.ImageColor3 = tier2Gold
			gImg.ImageTransparency = 0.08
			gImg.Parent = sgui
			groundGlowImg = gImg

			TweenService:Create(
				gImg,
				TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
				{ ImageColor3 = tier3DeepCrimson }
			):Play()

			-- Ground shockwave ripple at aftermath center
			emitZeroVolBurst(
				"KamusariAftermathRing",
				CFrame.new(targetGround.X, targetFloorY, targetGround.Z),
				VFXAssets.Textures.Ptc_HakiWaveRing,
				2,
				coreToCrimsonGold,
				NumberSequence.new(4.0 * scaleUnit, 22.0 * scaleUnit),
				NumberRange.new(0.02, 0.04),
				NumberRange.new(0.42, 0.58),
				0.78,
				3.4,
				Vector2.new(3, 3),
				Enum.ParticleOrientation.VelocityPerpendicular,
				0,
				0.2
			)
		end

		if elapsed >= 2.58 and not beat5SparkFired then
			beat5SparkFired = true
			-- Final subtle Haoshoku lightning crackle off extended Gryphon blade
			spawnHaoshokuArcs(rHandPos, gryphonTipPos, 2, 0.65 * scaleUnit, 1.15 * scaleUnit, 0.24)
		end

		-- ====================================================================
		-- BEAT 6 (2.95s - 3.40s): 4-Tier Dissipation & Crimson-Gold Bokeh Sparks
		-- ====================================================================
		if elapsed >= 2.95 and not beat6GlowFade then
			beat6GlowFade = true
			-- Tier 3A: Emissive crimson-gold fissure cools & fades first (Exponential)
			if groundGlowImg and groundGlowImg.Parent then
				TweenService:Create(
					groundGlowImg,
					TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
					{ ImageTransparency = 1 }
				):Play()
			end
		end

		if elapsed >= 2.97 and not beat6BokehFired then
			beat6BokehFired = true
			-- Tier 4: Subtle lingering additive crimson-gold bokeh sparks (LE = 1.0, high Drag)
			emitZeroVolBurst(
				"KamusariAftermathBokehTarget",
				CFrame.new(targetGround + Vector3.new(0, 1.5 * scaleUnit, 0)),
				VFXAssets.Textures.Ptc_SparkleStar,
				18,
				crimsonGoldBokeh,
				NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.58 * scaleUnit),
					NumberSequenceKeypoint.new(0.55, 0.32 * scaleUnit),
					NumberSequenceKeypoint.new(1.0, 0),
				}),
				NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
				NumberRange.new(0.32, 0.44),
				1.0,
				4.2,
				Vector2.new(180, 90),
				Enum.ParticleOrientation.FacingCamera,
				5.6,
				0.5
			)
			emitZeroVolBurst(
				"KamusariAftermathBokehCaster",
				CFrame.new(rHandPos),
				VFXAssets.Textures.Ptc_SoftGlowOrb,
				10,
				crimsonGoldBokeh,
				NumberSequence.new(0.45 * scaleUnit, 0),
				NumberRange.new(3 * scaleUnit, 8 * scaleUnit),
				NumberRange.new(0.30, 0.42),
				1.0,
				3.8,
				Vector2.new(180, 120),
				Enum.ParticleOrientation.FacingCamera,
				5.8,
				0.5
			)
		end

		if elapsed >= 3.06 and not beat6DarkFade then
			beat6DarkFade = true
			-- Tier 3B: Dark ground trench & scorch mark fade LAST (Exponential)
			local fadeTI = TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
			if groundTrenchDecal and groundTrenchDecal.Parent then
				TweenService:Create(groundTrenchDecal, fadeTI, { Transparency = 1 }):Play()
			end
			if groundScorchDecal and groundScorchDecal.Parent then
				TweenService:Create(groundScorchDecal, fadeTI, { Transparency = 1 }):Play()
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
				VFXToolkit.SpawnSakugaImpactBurst(folder, targetGround, 21 * scaleUnit, Color3.fromRGB(255, 30, 60), Color3.fromRGB(8, 4, 12))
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
-- 7. OP_Luffy: Red Roc — Grounded Gear 3 Thumb-Blow -> Stretched Fire Punch (3.40s)
-- 100% StudioVFX.OP_Luffy (VFX Studio + Flipdeck) — ZERO swirl/vortex/legacy assets
-- ============================================================================
local LUFFY_DURATION = 3.40

local function luffyEaseOutExponential(x: number): number
	local c = clamp01(x)
	if c >= 1 then
		return 1
	elseif c <= 0 then
		return 0
	end
	return 1 - math.pow(2, -10 * c)
end

local function luffyEaseInExponential(x: number): number
	local c = clamp01(x)
	if c <= 0 then
		return 0
	elseif c >= 1 then
		return 1
	end
	return math.pow(2, 10 * c - 10)
end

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
	local pumpPulse = math.abs(math.sin(t * 14.5)) * liveW
	local tremor = math.sin(t * 32.0) * 2.2 * liveW

	-- Beat 1 (0.00s -> 0.70s): Grounded Gear 3 thumb-blow arm inflation stance
	local poseThumbBlowInflate = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.22, 0),
		Root = Vector3.new(-4, 0, 0),
		Waist = Vector3.new(10 + pumpPulse * 4, 8, 0),
		Neck = Vector3.new(16 - pumpPulse * 3, -8, 0),
		LeftShoulder = Vector3.new(18, 0, -32),
		LeftElbow = Vector3.new(68, 0, 0),
		RightShoulder = Vector3.new(108, 22, -26),
		RightElbow = Vector3.new(118, 0, 0),
		RightWrist = Vector3.new(18, -14, 0),
		LeftHip = Vector3.new(36, 12, -14),
		LeftKnee = Vector3.new(-64, 0, 0),
		LeftAnkle = Vector3.new(22, 0, 0),
		RightHip = Vector3.new(30, -12, 14),
		RightKnee = Vector3.new(-58, 0, 0),
		RightAnkle = Vector3.new(20, 0, 0),
	})

	-- Beat 2 (0.70s -> 1.35s): Deep coiled drawback + high-frequency tension tremor
	local poseCoilDrawback = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.26, 0),
		Root = Vector3.new(-4, 0, 0),
		Waist = Vector3.new(-10 + tremor * 0.5, -48 + tremor * 0.6, -4),
		Neck = Vector3.new(10, 46 - tremor * 0.4, 0),
		LeftShoulder = Vector3.new(82, 8, -14),
		LeftElbow = Vector3.new(12, 0, 0),
		RightShoulder = Vector3.new(-62 + tremor * 0.8, -18, 38),
		RightElbow = Vector3.new(34, 0, 0),
		RightWrist = Vector3.new(12, 0, 0),
		LeftHip = Vector3.new(42, 14, -14),
		LeftKnee = Vector3.new(-72, 0, 0),
		LeftAnkle = Vector3.new(26, 0, 0),
		RightHip = Vector3.new(22, -16, 16),
		RightKnee = Vector3.new(-48, 0, 0),
		RightAnkle = Vector3.new(18, 0, 0),
	})

	-- Beat 3-4 (1.35s -> 1.62s launch, 1.62s -> 2.10s impact hold + recoil vibration)
	local poseRedRocPunch = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.20, 0),
		Root = Vector3.new(-12, 0, 0),
		Waist = Vector3.new(-20, 44, 4),
		Neck = Vector3.new(18, -42, 0),
		LeftShoulder = Vector3.new(-34, 0, -38),
		LeftElbow = Vector3.new(42, 0, 0),
		RightShoulder = Vector3.new(88, -8, 6),
		RightElbow = Vector3.new(4, 0, 0),
		RightWrist = Vector3.new(0, 0, 0),
		LeftHip = Vector3.new(38, 10, -10),
		LeftKnee = Vector3.new(-62, 0, 0),
		LeftAnkle = Vector3.new(20, 0, 0),
		RightHip = Vector3.new(-28, -10, 12),
		RightKnee = Vector3.new(-26, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	-- Beat 5 (2.10s -> 2.65s): Elastic rubber snap-back recoil
	local poseSnapRecoil = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.14, 0),
		Root = Vector3.new(4, 0, 0),
		Waist = Vector3.new(8, -16, 0),
		Neck = Vector3.new(-6, 16, 0),
		LeftShoulder = Vector3.new(-14, 0, -22),
		LeftElbow = Vector3.new(36, 0, 0),
		RightShoulder = Vector3.new(-24, 0, 26),
		RightElbow = Vector3.new(92, 0, 0),
		LeftHip = Vector3.new(22, 8, -10),
		LeftKnee = Vector3.new(-38, 0, 0),
		RightHip = Vector3.new(16, -8, 10),
		RightKnee = Vector3.new(-32, 0, 0),
	})

	local pose: R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.70 then
		local p = easeOutCubic(VFXToolkit.SubProgress(t, 0.00, 0.70))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseThumbBlowInflate, p)
		lungeZ = 0
	elseif t <= 1.35 then
		local p = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.70, 1.35))
		pose = VFXToolkit.LerpPose(poseThumbBlowInflate, poseCoilDrawback, p)
		lungeZ = lerpNum(0, 0.5, p)
	elseif t <= 1.62 then
		local p = luffyEaseOutExponential(VFXToolkit.SubProgress(t, 1.35, 1.62))
		pose = VFXToolkit.LerpPose(poseCoilDrawback, poseRedRocPunch, p)
		lungeZ = lerpNum(0.5, -1.8, p)
	elseif t <= 2.10 then
		pose = poseRedRocPunch
		lungeZ = -1.8 + math.sin(t * 48.0) * 0.08 * liveW
	elseif t <= 2.65 then
		local p = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.10, 2.65))
		pose = VFXToolkit.LerpPose(poseRedRocPunch, poseSnapRecoil, p)
		lungeZ = lerpNum(-1.8, -0.4, p)
	else
		local p = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.65, LUFFY_DURATION))
		pose = VFXToolkit.LerpPose(poseSnapRecoil, VFXToolkit.NeutralPose(), p)
		lungeZ = lerpNum(-0.4, 0, p)
	end

	-- Strictly grounded throughout all 3.40s (hoverY = 0)
	return finalizePose(pose, hoverY, lungeZ, rawT, safeDur, rigScale)
end

local function playLuffyVFX(ctx: SkillContext)
	local Lighting = game:GetService("Lighting")

	local assetsRoot = ReplicatedStorage:FindFirstChild("Assets")
	local studioVfxRoot = if assetsRoot then assetsRoot:FindFirstChild("StudioVFX") else nil
	local studioLuffyFolder = if studioVfxRoot then studioVfxRoot:FindFirstChild("OP_Luffy") else nil
	if not studioLuffyFolder then
		warn("[OP_Luffy] Missing ReplicatedStorage.Assets.StudioVFX.OP_Luffy folder! Cannot render Red Roc VFX.")
		return
	end

	local session = createSkillSession(ctx, "OP_Luffy_RedRocVFX", LUFFY_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local rawTargetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 24 * scaleUnit, 44 * scaleUnit)
	local flatAim = resolveHorizDir(initRig.RootPos, rawTargetGround, initRig.FlatFwd)

	local flatDelta = Vector3.new(rawTargetGround.X - initRig.RootPos.X, 0, rawTargetGround.Z - initRig.RootPos.Z)
	local punchDist = math.clamp(flatDelta.Magnitude, 14 * scaleUnit, 30 * scaleUnit)
	local targetXZ = initRig.RootPos + flatAim * punchDist
	local casterFloorY = resolveFloor(ctx, initRig.RootPos) + 0.04
	local floorY = resolveFloor(ctx, targetXZ) + 0.04
	local targetGround = Vector3.new(targetXZ.X, floorY - 0.04, targetXZ.Z)

	-- 3-Tier Color Palette constants
	local InflateSkinWarm = Color3.fromRGB(246, 186, 158)
	local HakiBlack = Color3.fromRGB(18, 12, 20)

	-- Dynamic R15 / R6 limb resolution (Head, RightHand, RightLowerArm, RightUpperArm -> HumanoidRootPart)
	local function resolveLuffyLimbs(rig: RigSample): (Vector3, Vector3, Vector3, Vector3)
		local unitModel = ctx.UnitModel
		local headPos = rig.RootPos + Vector3.new(0, 1.50 * scaleUnit, 0)
		local upperPos = rig.RootPos + rig.FlatRight * (1.10 * scaleUnit) + Vector3.new(0, 0.70 * scaleUnit, 0)
		local lowerPos = rig.RootPos + rig.FlatRight * (1.15 * scaleUnit) + Vector3.new(0, 0.25 * scaleUnit, 0)
		local handPos = rig.RootPos + rig.FlatRight * (0.95 * scaleUnit) + Vector3.new(0, 0.25 * scaleUnit, 0)

		if unitModel and unitModel.Parent then
			local head = unitModel:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				headPos = head.Position
			end
			local rua = unitModel:FindFirstChild("RightUpperArm")
			local rla = unitModel:FindFirstChild("RightLowerArm")
			local rh = unitModel:FindFirstChild("RightHand")
			local r6Arm = unitModel:FindFirstChild("Right Arm") or unitModel:FindFirstChild("RightArm")

			if rua and rua:IsA("BasePart") then
				upperPos = rua.Position
			elseif r6Arm and r6Arm:IsA("BasePart") then
				upperPos = (r6Arm.CFrame * CFrame.new(0, r6Arm.Size.Y * 0.30, 0)).Position
			end

			if rla and rla:IsA("BasePart") then
				lowerPos = rla.Position
			elseif r6Arm and r6Arm:IsA("BasePart") then
				lowerPos = r6Arm.Position
			end

			if rh and rh:IsA("BasePart") then
				handPos = rh.Position
			elseif rla and rla:IsA("BasePart") then
				handPos = (rla.CFrame * CFrame.new(0, -rla.Size.Y * 0.40, 0)).Position
			elseif r6Arm and r6Arm:IsA("BasePart") then
				handPos = (r6Arm.CFrame * CFrame.new(0, -r6Arm.Size.Y * 0.38, 0)).Position
			else
				local hrp = unitModel:FindFirstChild("HumanoidRootPart") or unitModel.PrimaryPart
				if hrp and hrp:IsA("BasePart") then
					handPos = hrp.Position + rig.FlatRight * (0.95 * scaleUnit) + Vector3.new(0, 0.25 * scaleUnit, 0)
				end
			end
		end
		return headPos, upperPos, lowerPos, handPos
	end

	local function normalizeInstance(root: Instance)
		for _, desc in ipairs(root:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.CastShadow = false
				desc.Massless = true
			elseif desc:IsA("ParticleEmitter") then
				desc.Enabled = false
			elseif desc:IsA("Trail") then
				desc.Enabled = false
			end
		end
		if root:IsA("BasePart") then
			root.Anchored = true
			root.CanCollide = false
			root.CanQuery = false
			root.CanTouch = false
			root.CastShadow = false
			root.Massless = true
		end
	end

	local function cloneTemplate(templateName: string): Model?
		if not folder.Parent then
			return nil
		end
		local tmpl = studioLuffyFolder:FindFirstChild(templateName)
		if not tmpl or not tmpl:IsA("Model") then
			warn(string.format("[OP_Luffy] Missing StudioVFX template '%s'", templateName))
			return nil
		end
		local clone = tmpl:Clone()
		normalizeInstance(clone)
		clone.Parent = folder
		return clone
	end

	local function makeZeroAnchor(name: string, cf: CFrame): (Part, Attachment)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Transparency = 1
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.Parent = folder
		local att = Instance.new("Attachment")
		att.Position = Vector3.zero
		att.Parent = p
		return p, att
	end

	-- State holders across Beats 1-6 (ZERO swirl/vortex/wind-cone meshes)
	local gearModel: Model? = nil
	local gearRoot: BasePart? = nil
	local gearSteamFlip: ParticleEmitter? = nil
	local gearSteamPuff: ParticleEmitter? = nil
	local gearGroundRing: BasePart? = nil

	local inflateModel: Model? = nil
	local inflateRoot: BasePart? = nil
	local airPumpSteam: ParticleEmitter? = nil
	local airBolus: BasePart? = nil
	local forearmBalloon: BasePart? = nil
	local pumpRingTmpl: BasePart? = nil
	local airBolusBase = Vector3.new(0.8, 0.8, 0.8)
	local forearmBase = Vector3.new(1.1, 1.5, 1.1)

	local fistModel: Model? = nil
	local fistRoot: BasePart? = nil
	local fistFireFlip1: ParticleEmitter? = nil
	local fistFireFlip3: ParticleEmitter? = nil
	local fistFireTrail: Trail? = nil
	local fistCore: BasePart? = nil
	local fistKnuckle: BasePart? = nil
	local fistCrimson: BasePart? = nil
	local armShaft: BasePart? = nil
	local sonicRingTmpl: BasePart? = nil
	local shockRingTmpl: BasePart? = nil
	local fistCoreBase = Vector3.new(2.6, 2.4, 2.8)
	local fistKnuckleBase = Vector3.new(2.7, 2.2, 2.2)
	local fistCrimsonBase = Vector3.new(3.0, 2.6, 3.0)

	local sonicRingsFired = { false, false, false }
	local sonicRingThresholds = { 0.25, 0.55, 0.85 }

	local blastModel: Model? = nil
	local blastRoot: BasePart? = nil
	local groundShockOuter: BasePart? = nil
	local groundShockInner: BasePart? = nil
	local fadeSteamTemplate: ParticleEmitter? = nil

	-- 3 Air-Pump Inflation Pulse clocks (0.15s, 0.36s, 0.56s)
	local pumpTimes = { 0.15, 0.36, 0.56 }
	local pumpFired = { false, false, false }
	local activePumpIdx = 0
	local activePumpStart = -1

	local impactCC: ColorCorrectionEffect? = nil
	local impactActive = false
	local beat2Started = false
	local beat3Started = false
	local beat4Started = false
	local beat5Started = false
	local fistHidden = false
	local beat6Started = false
	local fadeStarted = false
	local retractSteamMarks = { false, false, false }
	local retractSteamAlphas = { 0.22, 0.55, 0.85 }

	local launchOrigin = initRig.RootPos
	local impactPos = Vector3.new(targetGround.X, initRig.RootPos.Y, targetGround.Z)
	local currentFistPos = initRig.RootPos

	-- Zero-drift camera shake state (magnitude = 1.65, duration = 0.45s)
	local shakeActive = false
	local shakeStart = 0
	local shakeDuration = 0.45
	local shakeMagnitude = 1.65
	local lastShakeOffset = CFrame.identity
	local shakeSeedX = math.random() * 100
	local shakeSeedY = math.random() * 100

	local function clearCameraShake()
		if lastShakeOffset ~= CFrame.identity then
			local cam = workspace.CurrentCamera
			if cam then
				cam.CFrame = cam.CFrame * lastShakeOffset:Inverse()
			end
			lastShakeOffset = CFrame.identity
		end
		shakeActive = false
	end

	-- 16 physical-arc 3D debris rocks state
	type DebrisRockState = {
		Part: BasePart,
		Pos: Vector3,
		Vel: Vector3,
		RotAngles: Vector3,
		AngVel: Vector3,
		Radius: number,
		Bounced: boolean,
	}
	local activeRocks: { DebrisRockState } = {}

	-- Guaranteed deterministic teardown at t = 3.40s (including CC & camera shake reset)
	local function fullCleanup()
		clearCameraShake()
		if impactCC and impactCC.Parent then
			impactCC:Destroy()
			impactCC = nil
		end
		session.Teardown()
	end
	task.delay(LUFFY_DURATION, fullCleanup)

	-- ========================================================================
	-- BEAT 1 (0.00s - 0.70s | Frame 0 - 21): GEAR 3 THUMB-BLOW & ARM INFLATION
	-- ========================================================================
	gearModel = cloneTemplate("GearSteamAura")
	if gearModel then
		gearRoot = gearModel:FindFirstChild("Root") :: BasePart?
		if gearRoot then
			gearRoot.CFrame = CFrame.new(initRig.RootPos)
			local steamAtt = gearRoot:FindFirstChild("SteamAttachment")
			if steamAtt then
				local sf = steamAtt:FindFirstChild("SteamFlipbook")
				if sf and sf:IsA("ParticleEmitter") then
					sf.Rate = 28
					sf.Enabled = true
					sf:Emit(12)
					gearSteamFlip = session.TrackEmitter(sf)
				end
				local sp = steamAtt:FindFirstChild("SteamPuff")
				if sp and sp:IsA("ParticleEmitter") then
					sp.Rate = 18
					sp.Enabled = true
					sp:Emit(8)
					gearSteamPuff = session.TrackEmitter(sp)
				end
			end
		end
		local gr = gearModel:FindFirstChild("GroundRing")
		if gr and gr:IsA("BasePart") then
			gearGroundRing = gr
			gr.Size = Vector3.new(4, 0.35, 4) * scaleUnit
			gr.Transparency = 0.35
			gr.CFrame = CFrame.new(initRig.RootPos.X, casterFloorY, initRig.RootPos.Z)
			TweenService:Create(
				gr,
				TweenInfo.new(0.65, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
				{
					Size = Vector3.new(14, 0.35, 14) * scaleUnit,
					Transparency = 0.85,
				}
			):Play()
		end
	end

	-- Clone Gear3InflateArm (AirBolus, ForearmBalloon, PumpRing, AirPumpSteam)
	inflateModel = cloneTemplate("Gear3InflateArm")
	if inflateModel then
		inflateRoot = inflateModel:FindFirstChild("Root") :: BasePart?
		if inflateRoot then
			local pumpAtt = inflateRoot:FindFirstChild("PumpAtt")
			if pumpAtt then
				local aps = pumpAtt:FindFirstChild("AirPumpSteam")
				if aps and aps:IsA("ParticleEmitter") then
					airPumpSteam = aps
				end
			end
		end
		airBolus = inflateModel:FindFirstChild("AirBolus") :: BasePart?
		forearmBalloon = inflateModel:FindFirstChild("ForearmBalloon") :: BasePart?
		pumpRingTmpl = inflateModel:FindFirstChild("PumpRing") :: BasePart?
		if airBolus then
			airBolusBase = airBolus.Size
			airBolus.Color = InflateSkinWarm
			airBolus.Transparency = 1
		end
		if forearmBalloon then
			forearmBase = forearmBalloon.Size
			forearmBalloon.Color = InflateSkinWarm
			forearmBalloon.Reflectance = 0.15
			forearmBalloon.Transparency = 0
		end
		if pumpRingTmpl then
			pumpRingTmpl.Transparency = 1
		end
	end

	-- Clone RedRocFistAssembly immediately at 0.65x InflateSkinWarm for Gear 3 inflation
	fistModel = cloneTemplate("RedRocFistAssembly")
	if fistModel then
		fistRoot = fistModel:FindFirstChild("Root") :: BasePart?
		fistCore = fistModel:FindFirstChild("FistCore") :: BasePart?
		fistKnuckle = fistModel:FindFirstChild("FistKnuckleDome") :: BasePart?
		fistCrimson = fistModel:FindFirstChild("FistCrimsonShell") :: BasePart?
		armShaft = fistModel:FindFirstChild("ArmShaft") :: BasePart?
		sonicRingTmpl = fistModel:FindFirstChild("SonicRing") :: BasePart?
		shockRingTmpl = fistModel:FindFirstChild("ShockRing") :: BasePart?

		if fistCore then
			fistCoreBase = fistCore.Size
			fistCore.Color = InflateSkinWarm
			fistCore.Reflectance = 0.15
			fistCore.Transparency = 0
		end
		if fistKnuckle then
			fistKnuckleBase = fistKnuckle.Size
			fistKnuckle.Color = InflateSkinWarm
			fistKnuckle.Reflectance = 0.15
			fistKnuckle.Transparency = 0
		end
		if fistCrimson then
			fistCrimsonBase = fistCrimson.Size
			fistCrimson.Transparency = 1
		end
		if armShaft then
			armShaft.Transparency = 1
		end
		if sonicRingTmpl then
			sonicRingTmpl.Transparency = 1
		end
		if shockRingTmpl then
			shockRingTmpl.Transparency = 1
		end

		if fistRoot then
			local att = fistRoot:FindFirstChild("FistCenterAtt")
			if att then
				local ff1 = att:FindFirstChild("FireFlip1")
				if ff1 and ff1:IsA("ParticleEmitter") then
					ff1.Size = NumberSequence.new(4.2 * scaleUnit, 9.6 * scaleUnit)
					ff1.Speed = NumberRange.new(11 * scaleUnit, 24 * scaleUnit)
					ff1.Enabled = false
					fistFireFlip1 = session.TrackEmitter(ff1)
				end
				local ff3 = att:FindFirstChild("FireFlip3")
				if ff3 and ff3:IsA("ParticleEmitter") then
					ff3.Size = NumberSequence.new(3.4 * scaleUnit, 8.0 * scaleUnit)
					ff3.Speed = NumberRange.new(13 * scaleUnit, 26 * scaleUnit)
					ff3.Enabled = false
					fistFireFlip3 = session.TrackEmitter(ff3)
				end
			end
			local topAtt = fistRoot:FindFirstChild("TrailAttTop")
			if topAtt and topAtt:IsA("Attachment") then
				topAtt.Position = Vector3.new(0, 3.0 * scaleUnit, 0)
			end
			local botAtt = fistRoot:FindFirstChild("TrailAttBot")
			if botAtt and botAtt:IsA("Attachment") then
				botAtt.Position = Vector3.new(0, -3.0 * scaleUnit, 0)
			end
			local tr = fistRoot:FindFirstChild("FireTrail")
			if tr and tr:IsA("Trail") then
				tr.Enabled = false
				fistFireTrail = tr
			end
		end
	end

	-- Main RenderStepped loop driving Beats 1-6 cleanly
	session.BindRenderStepped(function(elapsed: number, dt: number)
		if elapsed >= LUFFY_DURATION then
			fullCleanup()
			return
		end

		local rig = sampleRigOrigin(ctx)
		local headPos, _upperPos, lowerArmPos, handPos = resolveLuffyLimbs(rig)
		local liveAim = resolveHorizDir(rig.RootPos, targetGround, flatAim)
		local aimCF = CFrame.lookAt(Vector3.zero, liveAim, Vector3.yAxis)
		local mouthPos = headPos + liveAim * (0.45 * scaleUnit) - Vector3.new(0, 0.25 * scaleUnit, 0)

		-- Keep GearSteamAura locked to caster & GroundRing flat on casterFloorY
		if gearRoot and gearRoot.Parent then
			gearRoot.CFrame = CFrame.new(rig.RootPos)
		end
		if gearGroundRing and gearGroundRing.Parent then
			local curCasterFloorY = resolveFloor(ctx, rig.RootPos) + 0.04
			gearGroundRing.CFrame = CFrame.new(rig.RootPos.X, curCasterFloorY, rig.RootPos.Z)
		end

		-- ====================================================================
		-- BEAT 1 AIR-PUMP INFLATION PULSES (t = 0.15s, 0.36s, 0.56s)
		-- ====================================================================
		if elapsed < 0.70 then
			for idx, pTime in ipairs(pumpTimes) do
				if not pumpFired[idx] and elapsed >= pTime then
					pumpFired[idx] = true
					activePumpIdx = idx
					activePumpStart = elapsed

					if inflateRoot and inflateRoot.Parent then
						inflateRoot.CFrame = CFrame.new(mouthPos:Lerp(handPos, 0.5))
					end
					if airPumpSteam and airPumpSteam.Parent then
						airPumpSteam:Emit(10)
					end
					if pumpRingTmpl and pumpRingTmpl.Parent then
						local ring = pumpRingTmpl:Clone()
						local armDir = handPos - lowerArmPos
						local ringDir = if armDir.Magnitude > 0.05 then armDir.Unit else liveAim
						ring.Size = Vector3.new(1.2, 0.22, 1.2) * scaleUnit
						ring.Transparency = 0.25
						ring.CFrame = CFrame.lookAt(lowerArmPos, lowerArmPos + ringDir, safeUp(ringDir))
							* CFrame.Angles(math.pi * 0.5, 0, 0)
						ring.Parent = folder
						TweenService:Create(
							ring,
							TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
							{
								Size = Vector3.new(4.2, 0.22, 4.2) * scaleUnit,
								Transparency = 1,
							}
						):Play()
					end
				end
			end
		end

		-- ====================================================================
		-- BEAT 2 (0.70s - 1.35s | Frame 21 - 41): HAKI COATING & FIRE IGNITION
		-- ====================================================================
		if elapsed >= 0.70 and not beat2Started then
			beat2Started = true
			if airBolus and airBolus.Parent then
				airBolus.Transparency = 1
			end
			if gearSteamFlip then
				gearSteamFlip.Rate = 34
			end
			if gearSteamPuff then
				gearSteamPuff.Rate = 24
			end
			-- Pure Flipbook Fire Ignition on FistCenterAtt (ZERO swirl/vortex meshes)
			if fistFireFlip1 and fistFireFlip1.Parent then
				fistFireFlip1.Rate = 38
				fistFireFlip1.Enabled = true
				fistFireFlip1:Emit(16)
			end
			if fistFireFlip3 and fistFireFlip3.Parent then
				fistFireFlip3.Rate = 28
				fistFireFlip3.Enabled = true
				fistFireFlip3:Emit(10)
			end
		end

		-- ====================================================================
		-- BEAT 3 (1.35s - 1.62s | Frame 41 - 49): STRETCHED GIANT FIST LAUNCH
		-- ====================================================================
		if elapsed >= 1.35 and not beat3Started then
			beat3Started = true
			launchOrigin = handPos
			impactPos = Vector3.new(targetGround.X, math.max(floorY + 5.1 * scaleUnit, handPos.Y + 1.8 * scaleUnit), targetGround.Z)
			if fistFireTrail and fistFireTrail.Parent then
				fistFireTrail.Enabled = true
			end
			if armShaft and armShaft.Parent then
				armShaft.Transparency = 0
			end
		end

		-- ====================================================================
		-- DRIVE GEAR 3 INFLATION, HAKI TRANSITION, STRETCH & ELASTIC SNAP-BACK
		-- ====================================================================
		if not fistHidden then
			local fistScale = 4.2
			local forearmScale = 2.6
			local showArm = false

			if elapsed < 0.70 then
				-- 3 elastic step-inflation jumps: 0.65 -> 1.6 (0.15s) -> 2.9 (0.36s) -> 4.5 overshoot -> 4.2 settle (0.56s..0.70s)
				if elapsed < 0.15 then
					fistScale = 0.65
					forearmScale = 1.0
				elseif elapsed < 0.36 then
					local p = VFXToolkit.SubProgress(elapsed, 0.15, 0.33)
					fistScale = lerpNum(0.65, 1.60, easeOutBack(p))
					forearmScale = lerpNum(1.0, 1.8, easeOutCubic(p))
				elseif elapsed < 0.56 then
					local p = VFXToolkit.SubProgress(elapsed, 0.36, 0.54)
					fistScale = lerpNum(1.60, 2.90, easeOutBack(p))
					forearmScale = lerpNum(1.8, 2.35, easeOutCubic(p))
				else
					local p = VFXToolkit.SubProgress(elapsed, 0.56, 0.70)
					if p < 0.55 then
						fistScale = lerpNum(2.90, 4.50, easeOutCubic(p / 0.55))
					else
						fistScale = lerpNum(4.50, 4.20, VFXToolkit.SmootherStep((p - 0.55) / 0.45))
					end
					forearmScale = lerpNum(2.35, 2.60, easeOutCubic(p))
				end

				-- Position inflating fist right outside RightHand so thumb-blow + ballooning arm read clearly
				local outOffset = rig.FlatRight * (fistScale * 0.95 * scaleUnit)
					+ Vector3.new(0, math.max(0.2, fistScale * 0.48) * scaleUnit, 0)
				currentFistPos = handPos + outOffset
				local minClearY = casterFloorY + fistScale * 1.25 * scaleUnit
				if currentFistPos.Y < minClearY then
					currentFistPos = Vector3.new(currentFistPos.X, minClearY, currentFistPos.Z)
				end

				-- Animate AirBolus traveling Head (mouth) -> RightLowerArm -> RightHand/Fist over 0.18s
				if airBolus and airBolus.Parent then
					local pulseAge = elapsed - activePumpStart
					if activePumpIdx > 0 and pulseAge >= 0 and pulseAge <= 0.18 then
						local bp = pulseAge / 0.18
						local bolusPos: Vector3
						if bp < 0.5 then
							bolusPos = mouthPos:Lerp(lowerArmPos, bp * 2)
						else
							bolusPos = lowerArmPos:Lerp(currentFistPos, (bp - 0.5) * 2)
						end
						local bolusScale = if bp < 0.5
							then lerpNum(0.6, 2.1, bp * 2)
							else lerpNum(2.1, 1.1, (bp - 0.5) * 2)
						airBolus.Size = airBolusBase * (bolusScale * scaleUnit)
						airBolus.CFrame = CFrame.new(bolusPos)
						airBolus.Transparency = 0
					else
						airBolus.Transparency = 1
					end
				end

				-- Position ForearmBalloon smoothly along RightLowerArm -> Fist
				if forearmBalloon and forearmBalloon.Parent then
					local midArm = lowerArmPos:Lerp(currentFistPos, 0.45)
					local dir = currentFistPos - lowerArmPos
					local cf = if dir.Magnitude > 0.05
						then CFrame.lookAt(midArm, currentFistPos, safeUp(dir)) * CFrame.Angles(math.pi * 0.5, 0, 0)
						else CFrame.new(midArm)
					forearmBalloon.Size = forearmBase * (forearmScale * scaleUnit)
					forearmBalloon.CFrame = cf
					forearmBalloon.Transparency = 0
				end
			elseif elapsed < 1.35 then
				-- Beat 2: Haki Coating (0.70s -> 1.00s) + Giant 4.2x Fist Drawback
				fistScale = 4.2
				forearmScale = 2.6
				local hakiA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.70, 1.00))
				local curColor = InflateSkinWarm:Lerp(HakiBlack, hakiA)
				local curRefl = lerpNum(0.15, 0.30, hakiA)

				if fistCore and fistCore.Parent then
					fistCore.Color = curColor
					fistCore.Reflectance = curRefl
				end
				if fistKnuckle and fistKnuckle.Parent then
					fistKnuckle.Color = curColor
					fistKnuckle.Reflectance = curRefl
				end
				if fistCrimson and fistCrimson.Parent then
					fistCrimson.Transparency = lerpNum(1.0, 0.42, hakiA)
				end
				if forearmBalloon and forearmBalloon.Parent then
					forearmBalloon.Color = curColor
					forearmBalloon.Reflectance = curRefl
				end

				local drawP = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.70, 1.05))
				local beat1EndPos = handPos + rig.FlatRight * (4.2 * 0.95 * scaleUnit) + Vector3.new(0, 4.2 * 0.48 * scaleUnit, 0)
				local drawnBackPos = handPos
					- liveAim * (3.2 * scaleUnit)
					+ rig.FlatRight * (1.8 * scaleUnit)
					+ Vector3.new(0, 2.2 * scaleUnit, 0)
				local chargeTremor = Vector3.new(
					math.sin(elapsed * 38) * 0.10 * scaleUnit,
					math.cos(elapsed * 33) * 0.10 * scaleUnit,
					0
				)
				currentFistPos = beat1EndPos:Lerp(drawnBackPos, drawP) + chargeTremor
				local minClearY = casterFloorY + 5.1 * scaleUnit
				if currentFistPos.Y < minClearY then
					currentFistPos = Vector3.new(currentFistPos.X, minClearY, currentFistPos.Z)
				end

				-- Merge ForearmBalloon cleanly behind FistCore
				if forearmBalloon and forearmBalloon.Parent then
					local cuffPos = currentFistPos - liveAim * (3.6 * scaleUnit)
					forearmBalloon.Size = forearmBase * (2.4 * scaleUnit)
					forearmBalloon.CFrame = CFrame.lookAt(cuffPos, currentFistPos, Vector3.yAxis) * CFrame.Angles(math.pi * 0.5, 0, 0)
					forearmBalloon.Transparency = 0
				end
			elseif elapsed < 1.62 then
				-- Beat 3: Stretched Giant Fist Rocket Launch
				showArm = true
				local u = luffyEaseOutExponential(VFXToolkit.SubProgress(elapsed, 1.35, 1.62))
				currentFistPos = launchOrigin:Lerp(impactPos, u)
				fistScale = 4.2

				if forearmBalloon and forearmBalloon.Parent then
					local cuffPos = currentFistPos - liveAim * (3.4 * scaleUnit)
					forearmBalloon.Size = forearmBase * (2.1 * scaleUnit)
					forearmBalloon.CFrame = CFrame.lookAt(cuffPos, currentFistPos, Vector3.yAxis) * CFrame.Angles(math.pi * 0.5, 0, 0)
				end

				-- Spawn 3 detached flat SonicRing + ShockRing pairs at u = 0.25, 0.55, 0.85
				for i, thresh in ipairs(sonicRingThresholds) do
					if not sonicRingsFired[i] and u >= thresh then
						sonicRingsFired[i] = true
						local ringPos = launchOrigin:Lerp(impactPos, thresh)
						local ringCF = CFrame.lookAt(ringPos, ringPos + liveAim, Vector3.yAxis)
							* CFrame.Angles(math.pi * 0.5, 0, 0)
						if sonicRingTmpl and sonicRingTmpl.Parent then
							local sr = sonicRingTmpl:Clone()
							sr.Size = Vector3.new(5.0, 0.45, 5.0) * scaleUnit
							sr.Transparency = 0.20
							sr.CFrame = ringCF
							sr.Parent = folder
							TweenService:Create(
								sr,
								TweenInfo.new(0.35, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
								{
									Size = Vector3.new(17.0, 0.45, 17.0) * scaleUnit,
									Transparency = 1,
								}
							):Play()
						end
						if shockRingTmpl and shockRingTmpl.Parent then
							local sh = shockRingTmpl:Clone()
							sh.Size = Vector3.new(6.0, 0.60, 6.0) * scaleUnit
							sh.Transparency = 0.20
							sh.CFrame = ringCF * CFrame.Angles(0, math.rad(i * 45), 0)
							sh.Parent = folder
							TweenService:Create(
								sh,
								TweenInfo.new(0.35, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
								{
									Size = Vector3.new(17.0, 0.60, 17.0) * scaleUnit,
									Transparency = 1,
								}
							):Play()
						end
					end
				end
			elseif elapsed < 2.10 then
				-- Beat 4-5 Impact Hold + Recoil Vibration
				showArm = true
				local impactJitter = liveAim * (math.sin(elapsed * 54) * 0.16 * scaleUnit)
				currentFistPos = impactPos + impactJitter
				fistScale = 4.2
				if forearmBalloon and forearmBalloon.Parent then
					local cuffPos = currentFistPos - liveAim * (3.4 * scaleUnit)
					forearmBalloon.CFrame = CFrame.lookAt(cuffPos, currentFistPos, Vector3.yAxis) * CFrame.Angles(math.pi * 0.5, 0, 0)
				end
			elseif elapsed < 2.55 then
				-- Beat 5 Elastic Snap-Back via Exponential (4.2x -> 0.2x)
				showArm = true
				local retU = VFXToolkit.SubProgress(elapsed, 2.10, 2.55)
				local snapAlpha = luffyEaseInExponential(retU)
				currentFistPos = impactPos:Lerp(handPos, snapAlpha)
				fistScale = lerpNum(4.2, 0.2, luffyEaseOutExponential(retU))

				if forearmBalloon and forearmBalloon.Parent then
					forearmBalloon.Size = forearmBase * (lerpNum(2.1, 0.15, luffyEaseOutExponential(retU)) * scaleUnit)
					forearmBalloon.CFrame = CFrame.new(currentFistPos)
					forearmBalloon.Transparency = retU
				end

				-- Emit FadeSteamFlip3 along retract path (total 18 across 3 bursts)
				if fadeSteamTemplate and fadeSteamTemplate.Parent then
					for i, alphaMark in ipairs(retractSteamAlphas) do
						if not retractSteamMarks[i] and retU >= alphaMark then
							retractSteamMarks[i] = true
							local _, rAtt = makeZeroAnchor("RetractSteam_" .. tostring(i), CFrame.new(currentFistPos))
							local emClone = fadeSteamTemplate:Clone()
							emClone.Enabled = false
							emClone.Parent = rAtt
							emClone:Emit(6)
						end
					end
				end
			else
				fistHidden = true
				if fistFireTrail and fistFireTrail.Parent then
					fistFireTrail.Enabled = false
				end
				if fistFireFlip1 and fistFireFlip1.Parent then
					fistFireFlip1.Enabled = false
				end
				if fistFireFlip3 and fistFireFlip3.Parent then
					fistFireFlip3.Enabled = false
				end
				for _, part in ipairs({ fistCore, fistKnuckle, fistCrimson, armShaft, airBolus, forearmBalloon }) do
					if part and part.Parent then
						part.Transparency = 1
					end
				end
			end

			if not fistHidden then
				local fistOrient = CFrame.new(currentFistPos) * aimCF
				local s = fistScale * scaleUnit
				if fistRoot and fistRoot.Parent then
					fistRoot.CFrame = fistOrient
				end
				if fistCore and fistCore.Parent then
					fistCore.Size = fistCoreBase * s
					fistCore.CFrame = fistOrient
				end
				if fistKnuckle and fistKnuckle.Parent then
					fistKnuckle.Size = fistKnuckleBase * s
					fistKnuckle.CFrame = fistOrient * CFrame.new(0, 0, -0.55 * s)
				end
				if fistCrimson and fistCrimson.Parent then
					fistCrimson.Size = fistCrimsonBase * s
					fistCrimson.CFrame = fistOrient * CFrame.new(0, 0, -0.20 * s)
				end

				-- Stretch ArmShaft dynamically every frame between RightHand and fistPos (ZERO wind sleeve)
				if showArm and armShaft and armShaft.Parent then
					local armVec = currentFistPos - handPos
					local armLen = armVec.Magnitude
					if armLen > 0.25 then
						local armMid = (handPos + currentFistPos) * 0.5
						local armCF = CFrame.lookAt(armMid, currentFistPos, safeUp(armVec))
							* CFrame.Angles(math.pi * 0.5, 0, 0)
						local armThick = lerpNum(1.25, 0.25, VFXToolkit.SubProgress(elapsed, 2.10, 2.55)) * scaleUnit
						armShaft.Size = Vector3.new(armThick, armLen, armThick)
						armShaft.CFrame = armCF
						armShaft.Transparency = 0
					else
						armShaft.Transparency = 1
					end
				end
			end
		end

		-- ====================================================================
		-- BEAT 4 (1.62s - 1.75s | Frame 49 - 53): IMPACT FRAME & CORE DETONATION
		-- ====================================================================
		if elapsed >= 1.62 and not beat4Started then
			beat4Started = true

			-- 3-frame Impact Frame (~0.10s) via temporary Lighting ColorCorrectionEffect
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "OP_Luffy_RedRocImpactCC"
			cc.Contrast = 1.5
			cc.Saturation = -0.95
			cc.TintColor = Color3.fromRGB(255, 220, 210)
			cc.Brightness = 0.25
			cc.Parent = Lighting
			impactCC = cc
			impactActive = true
			session.TrackExternal(cc)

			task.delay(0.06, function()
				if cc.Parent then
					TweenService:Create(
						cc,
						TweenInfo.new(0.04, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
						{
							Contrast = 0,
							Saturation = 0,
							TintColor = Color3.new(1, 1, 1),
							Brightness = 0,
						}
					):Play()
				end
			end)
			task.delay(0.10, function()
				impactActive = false
				if cc.Parent then
					cc:Destroy()
				end
				if impactCC == cc then
					impactCC = nil
				end
			end)

			-- Camera shake impulse (magnitude = 1.65, duration = 0.45s, decaying)
			shakeActive = true
			shakeStart = elapsed

			-- Spawn RedRocImpactBlast at impactPos
			blastModel = cloneTemplate("RedRocImpactBlast")
			if blastModel then
				blastRoot = blastModel:FindFirstChild("Root") :: BasePart?
				if blastRoot then
					blastRoot.CFrame = CFrame.new(impactPos)
					local blastAtt = blastRoot:FindFirstChild("BlastAtt")
					if blastAtt then
						local coreFlash = blastAtt:FindFirstChild("CoreImpactFlash")
						if coreFlash and coreFlash:IsA("ParticleEmitter") then
							coreFlash:Emit(2)
						end
						local burst3 = blastAtt:FindFirstChild("BurstFlip3")
						if burst3 and burst3:IsA("ParticleEmitter") then
							burst3:Emit(6)
						end
						local fs = blastAtt:FindFirstChild("FadeSteamFlip3")
						if fs and fs:IsA("ParticleEmitter") then
							fadeSteamTemplate = fs
						end
					end
				end

				local expDome = blastModel:FindFirstChild("ExplosionDome")
				if expDome and expDome:IsA("BasePart") then
					expDome.Size = Vector3.new(6, 6, 6) * scaleUnit
					expDome.Transparency = 0.20
					expDome.CFrame = CFrame.new(impactPos)
					TweenService:Create(
						expDome,
						TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
						{
							Size = Vector3.new(30, 30, 30) * scaleUnit,
							Transparency = 0.95,
						}
					):Play()
				end

				local pierceWave = blastModel:FindFirstChild("PierceShockwave")
				if pierceWave and pierceWave:IsA("BasePart") then
					local behindPos = impactPos + liveAim * (3.0 * scaleUnit)
					pierceWave.Size = Vector3.new(8, 1.5, 8) * scaleUnit
					pierceWave.Transparency = 0.20
					pierceWave.CFrame = CFrame.lookAt(behindPos, behindPos + liveAim, Vector3.yAxis)
						* CFrame.Angles(-math.pi * 0.5, 0, 0)
					TweenService:Create(
						pierceWave,
						TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
						{
							Size = Vector3.new(26, 6.0, 26) * scaleUnit,
							Transparency = 1,
						}
					):Play()
				end

				-- Keep flat GroundShockwaveOuter & GroundShockwaveInner hidden until Beat 5 (t = 1.75s)
				groundShockOuter = blastModel:FindFirstChild("GroundShockwaveOuter") :: BasePart?
				if groundShockOuter then
					groundShockOuter.Transparency = 1
				end
				groundShockInner = blastModel:FindFirstChild("GroundShockwaveInner") :: BasePart?
				if groundShockInner then
					groundShockInner.Transparency = 1
				end
			end
		end

		-- ====================================================================
		-- BEAT 5 (1.75s - 2.65s | Frame 53 - 80): AoE FIRE, FLAT SHOCKWAVES & 16 ROCKS
		-- ====================================================================
		if elapsed >= 1.75 and not beat5Started then
			beat5Started = true

			-- Flat GroundShockwaveOuter (CircleShockwave) & GroundShockwaveInner (Shockwave) locked to floorY
			if groundShockOuter and groundShockOuter.Parent then
				groundShockOuter.Size = Vector3.new(8, 0.6, 8) * scaleUnit
				groundShockOuter.Transparency = 0.25
				groundShockOuter.CFrame = CFrame.new(targetGround.X, floorY, targetGround.Z)
				TweenService:Create(
					groundShockOuter,
					TweenInfo.new(0.72, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
					{
						Size = Vector3.new(38, 0.8, 38) * scaleUnit,
						Transparency = 1,
					}
				):Play()
			end
			if groundShockInner and groundShockInner.Parent then
				groundShockInner.Size = Vector3.new(6, 0.9, 6) * scaleUnit
				groundShockInner.Transparency = 0.25
				groundShockInner.CFrame = CFrame.new(targetGround.X, floorY + 0.08 * scaleUnit, targetGround.Z)
				TweenService:Create(
					groundShockInner,
					TweenInfo.new(0.72, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
					{
						Size = Vector3.new(28, 1.4, 28) * scaleUnit,
						Transparency = 1,
					}
				):Play()
			end

			-- GroundCrackFlip flat on floorY & DebrisParticles
			if blastRoot and blastRoot.Parent then
				local blastAtt = blastRoot:FindFirstChild("BlastAtt")
				if blastAtt then
					local crackTmpl = blastAtt:FindFirstChild("GroundCrackFlip")
					if crackTmpl and crackTmpl:IsA("ParticleEmitter") then
						local _, crackAtt = makeZeroAnchor(
							"GroundCrackAnchor",
							CFrame.new(targetGround.X, floorY, targetGround.Z)
						)
						local crackEm = crackTmpl:Clone()
						crackEm.Enabled = false
						crackEm.Parent = crackAtt
						crackEm:Emit(1)
					end

					local debTmpl = blastAtt:FindFirstChild("DebrisParticles")
					if debTmpl and debTmpl:IsA("ParticleEmitter") then
						local _, debAtt = makeZeroAnchor(
							"DebrisParticleAnchor",
							CFrame.new(targetGround.X, floorY + 0.4 * scaleUnit, targetGround.Z)
						)
						local debEm = debTmpl:Clone()
						debEm.Enabled = false
						debEm.Parent = debAtt
						debEm:Emit(36)
					end
				end
			end

			-- Rising AoE Fire Burst (30 FireFlip1 particles from ground anchor)
			if fistFireFlip1 and fistFireFlip1.Parent then
				local _, fireColAtt = makeZeroAnchor(
					"AoEFireColumnAnchor",
					CFrame.new(targetGround.X, floorY + 0.8 * scaleUnit, targetGround.Z)
				)
				local fireCol = fistFireFlip1:Clone()
				fireCol.Enabled = false
				fireCol.Rate = 0
				fireCol.EmissionDirection = Enum.NormalId.Top
				fireCol.SpreadAngle = Vector2.new(55, 55)
				fireCol.Speed = NumberRange.new(14 * scaleUnit, 30 * scaleUnit)
				fireCol.Acceleration = Vector3.new(0, 16 * scaleUnit, 0)
				fireCol.Size = NumberSequence.new(3.2 * scaleUnit, 7.5 * scaleUnit)
				fireCol.Lifetime = NumberRange.new(0.55, 0.90)
				fireCol.Parent = fireColAtt
				fireCol:Emit(30)
			end

			-- Spawn 16 physical-arc 3D debris rocks from DebrisRockTemplates
			local rockTemplateModel = studioLuffyFolder:FindFirstChild("DebrisRockTemplates")
			if rockTemplateModel then
				local rockChoices: { BasePart } = {}
				for _, rName in ipairs({ "Rock1", "Rock2", "Rock3", "MiniRock" }) do
					local rp = rockTemplateModel:FindFirstChild(rName)
					if rp and rp:IsA("BasePart") then
						table.insert(rockChoices, rp)
					end
				end
				if #rockChoices > 0 then
					for i = 1, 16 do
						local proto = rockChoices[((i - 1) % #rockChoices) + 1]
						local rock = proto:Clone()
						normalizeInstance(rock)
						local rScale = (0.85 + math.random() * 0.65) * scaleUnit
						rock.Size = proto.Size * rScale
						rock.Transparency = 0

						local angle = ((i - 1) / 16) * math.pi * 2 + (math.random() - 0.5) * 0.35
						local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
						local radialSpd = (22 + math.random() * 24) * scaleUnit
						local upSpd = (24 + math.random() * 20) * scaleUnit
						local radius = math.max(rock.Size.X, rock.Size.Y, rock.Size.Z) * 0.45
						local spawnPos = Vector3.new(
							targetGround.X + radial.X * (1.2 + math.random() * 2.5) * scaleUnit,
							floorY + radius + 0.4 * scaleUnit,
							targetGround.Z + radial.Z * (1.2 + math.random() * 2.5) * scaleUnit
						)
						local initRot = Vector3.new(
							math.random() * math.pi * 2,
							math.random() * math.pi * 2,
							math.random() * math.pi * 2
						)
						local spinDeg = 180 + math.random() * 300
						local spinAxis = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
						if spinAxis.Magnitude < 0.05 then
							spinAxis = Vector3.new(1, 0.5, 0.3)
						end
						local angVel = spinAxis.Unit * math.rad(spinDeg)

						rock.CFrame = CFrame.new(spawnPos) * CFrame.Angles(initRot.X, initRot.Y, initRot.Z)
						rock.Parent = folder
						table.insert(activeRocks, {
							Part = rock,
							Pos = spawnPos,
							Vel = radial * radialSpd + Vector3.new(0, upSpd, 0),
							RotAngles = initRot,
							AngVel = angVel,
							Radius = radius,
							Bounced = false,
						})
					end
				end
			end
		end

		-- Step 16 parabolic 3D debris rocks (gravity -72, 1 bounce restitution = 0.35, fade 2.30s -> 2.85s)
		if #activeRocks > 0 then
			local grav = -72 * scaleUnit
			local rockFade = VFXToolkit.SubProgress(elapsed, 2.30, 2.85)
			for _, rk in ipairs(activeRocks) do
				if rk.Part.Parent then
					rk.Vel = Vector3.new(rk.Vel.X, rk.Vel.Y + grav * dt, rk.Vel.Z)
					rk.Pos += rk.Vel * dt
					local minY = floorY + rk.Radius
					if rk.Pos.Y <= minY then
						rk.Pos = Vector3.new(rk.Pos.X, minY, rk.Pos.Z)
						if not rk.Bounced and rk.Vel.Y < -2 then
							rk.Bounced = true
							rk.Vel = Vector3.new(rk.Vel.X * 0.65, -rk.Vel.Y * 0.35, rk.Vel.Z * 0.65)
							rk.AngVel *= 0.65
						else
							rk.Vel = Vector3.new(rk.Vel.X * 0.85, 0, rk.Vel.Z * 0.85)
							rk.AngVel *= 0.85
						end
					end
					rk.RotAngles += rk.AngVel * dt
					rk.Part.CFrame = CFrame.new(rk.Pos)
						* CFrame.Angles(rk.RotAngles.X, rk.RotAngles.Y, rk.RotAngles.Z)
					rk.Part.Transparency = rockFade
				end
			end
		end

		-- ====================================================================
		-- BEAT 6 (2.65s - 3.40s | Frame 80 - 102): COOLDOWN & CLEANUP
		-- ====================================================================
		if elapsed >= 2.65 and not beat6Started then
			beat6Started = true
			if gearSteamFlip and gearSteamFlip.Parent then
				gearSteamFlip.Enabled = false
			end
			if gearSteamPuff and gearSteamPuff.Parent then
				gearSteamPuff.Enabled = false
			end
			if fistFireFlip1 and fistFireFlip1.Parent then
				fistFireFlip1.Enabled = false
			end
			if fistFireFlip3 and fistFireFlip3.Parent then
				fistFireFlip3.Enabled = false
			end
			-- Emit final light steam wisp on caster RightHand
			if fadeSteamTemplate and fadeSteamTemplate.Parent then
				local _, wispAtt = makeZeroAnchor("CooldownSteamWisp", CFrame.new(handPos))
				local wisp = fadeSteamTemplate:Clone()
				wisp.Enabled = false
				wisp.Size = NumberSequence.new(1.2 * scaleUnit, 3.4 * scaleUnit)
				wisp.Speed = NumberRange.new(2 * scaleUnit, 5 * scaleUnit)
				wisp.Lifetime = NumberRange.new(0.45, 0.65)
				wisp.Parent = wispAtt
				wisp:Emit(8)
			end
		end

		if elapsed >= 2.75 and not fadeStarted then
			fadeStarted = true
			for _, desc in ipairs(folder:GetDescendants()) do
				if desc:IsA("BasePart") and desc.Transparency < 1 then
					TweenService:Create(
						desc,
						TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
						{ Transparency = 1 }
					):Play()
				end
			end
		end

		-- Apply decaying zero-drift camera shake impulse
		if shakeActive then
			local cam = workspace.CurrentCamera
			if cam then
				-- Undo previous frame's offset first
				if lastShakeOffset ~= CFrame.identity then
					cam.CFrame = cam.CFrame * lastShakeOffset:Inverse()
					lastShakeOffset = CFrame.identity
				end
				local shakeAge = elapsed - shakeStart
				if shakeAge < shakeDuration then
					local decay = (1 - shakeAge / shakeDuration) ^ 2
					local freq = shakeAge * 44
					local ox = math.noise(freq, shakeSeedX) * 2 * shakeMagnitude * decay
					local oy = math.noise(freq, shakeSeedY) * 2 * shakeMagnitude * decay
					local roll = math.rad(math.noise(freq, shakeSeedX + 17) * 3.5 * decay)
					local offset = CFrame.new(ox, oy, 0) * CFrame.Angles(0, 0, roll)
					cam.CFrame = cam.CFrame * offset
					lastShakeOffset = offset
				else
					shakeActive = false
				end
			else
				shakeActive = false
			end
		end

		-- Safety check: ensure Impact Frame CC never lingers past t = 1.75s
		if impactActive and elapsed >= 1.75 then
			impactActive = false
			if impactCC and impactCC.Parent then
				impactCC:Destroy()
				impactCC = nil
			end
		end
	end)
end

-- ============================================================================
-- 8. OP_Luffy_Evo: Gear 5 Nika — Dawn Bajrang Impact (Duration = 3.80s, 114f)
-- 100% StudioVFX.OP_Luffy_Evo (VFX Studio + Flipdeck)
-- ============================================================================
local LUFFY_EVO_DURATION = 3.80

local function easeOutExp(t: number): number
	local c = clamp01(t)
	if c >= 1 then
		return 1
	end
	return 1 - math.pow(2, -10 * c)
end

local function easeInExp(t: number): number
	local c = clamp01(t)
	if c <= 0 then
		return 0
	end
	return math.pow(2, 10 * (c - 1))
end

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

	-- F0..F9 (0.00s..0.30s): Telegraph & Crouch Bounce
	local poseCrouchBounce = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.35, 0),
		Root = Vector3.new(-14, 0, joyTilt),
		Waist = Vector3.new(-16, 0, -joyTilt * 0.5),
		Neck = Vector3.new(18, 0, joyTilt),
		LeftShoulder = Vector3.new(45, -20, -45),
		LeftElbow = Vector3.new(85, 0, 0),
		RightShoulder = Vector3.new(45, 20, 45),
		RightElbow = Vector3.new(85, 0, 0),
		LeftHip = Vector3.new(48, 8, -12),
		LeftKnee = Vector3.new(-88, 0, 0),
		RightHip = Vector3.new(48, -8, 12),
		RightKnee = Vector3.new(-88, 0, 0),
	})

	-- F9..F31 (0.30s..1.05s): Sky Ascent onto the Storm Cloud
	local poseSkyAscent = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.12 + bounceWave * 0.06, 0),
		Root = Vector3.new(14, -8, joyTilt * 0.6),
		Waist = Vector3.new(12 + bounceWave * 3.0, -10, -joyTilt * 0.4),
		Neck = Vector3.new(20, 8, joyTilt),
		LeftShoulder = Vector3.new(135, -18, -36),
		LeftElbow = Vector3.new(36, 0, 0),
		RightShoulder = Vector3.new(155, 10, 22),
		RightElbow = Vector3.new(28, 0, 0),
		LeftHip = Vector3.new(42 + bounceWave * 10, 8, -10),
		LeftKnee = Vector3.new(-72, 0, 0),
		RightHip = Vector3.new(22 - bounceWave * 8, -8, 10),
		RightKnee = Vector3.new(-42, 0, 0),
	})

	-- F31..F49 (1.05s..1.65s): Perched on Cloud, Grab Lightning & Cock Back
	local poseCloudPerchGrab = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.08 + bounceWave * 0.04, 0),
		Root = Vector3.new(-8, 42, -6),
		Waist = Vector3.new(-6, 30, -4),
		Neck = Vector3.new(-18, -34, 6),
		LeftShoulder = Vector3.new(74, -22, -52),
		LeftElbow = Vector3.new(32, 0, 0),
		RightShoulder = Vector3.new(165, -26, 38),
		RightElbow = Vector3.new(52, 0, 0),
		LeftHip = Vector3.new(34 + bounceWave * 6, 8, -10),
		LeftKnee = Vector3.new(-62, 0, 0),
		RightHip = Vector3.new(16 - bounceWave * 6, -8, 10),
		RightKnee = Vector3.new(-36, 0, 0),
	})

	-- F49..F61 (1.65s..2.05s): Overhead Hurl Downward
	local poseOverheadHurl = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.10, 0),
		Root = Vector3.new(-26, -46, 8),
		Waist = Vector3.new(-28, -38, 6),
		Neck = Vector3.new(-16, 36, -4),
		LeftShoulder = Vector3.new(-32, -14, -40),
		LeftElbow = Vector3.new(56, 0, 0),
		RightShoulder = Vector3.new(28, 10, 18),
		RightElbow = Vector3.new(6, 0, 0),
		RightWrist = Vector3.new(-18, 0, 0),
		LeftHip = Vector3.new(38, 8, -8),
		LeftKnee = Vector3.new(-58, 0, 0),
		RightHip = Vector3.new(-16, -8, 8),
		RightKnee = Vector3.new(-28, 0, 0),
	})

	-- F61..F70 (2.05s..2.35s): Cloud Perch Follow-Through & Dive Descent
	local poseImpactFollow = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.04 + bounceWave * 0.06, 0),
		Root = Vector3.new(-14, -24, joyTilt * 0.5),
		Waist = Vector3.new(-12, -18, -joyTilt * 0.4),
		Neck = Vector3.new(10, 16, joyTilt * 0.7),
		LeftShoulder = Vector3.new(68, -18, -46),
		LeftElbow = Vector3.new(42, 0, 0),
		RightShoulder = Vector3.new(38, 12, 20),
		RightElbow = Vector3.new(22, 0, 0),
		LeftHip = Vector3.new(34, 8, -10),
		LeftKnee = Vector3.new(-56, 0, 0),
		RightHip = Vector3.new(22, -8, 10),
		RightKnee = Vector3.new(-40, 0, 0),
	})

	local pose: R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.30 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.00, 0.30))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseCrouchBounce, a)
		if t <= 0.18 then
			hoverY = lerpNum(0, -0.35, VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.00, 0.18)))
		else
			hoverY = lerpNum(-0.35, 0.15, VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.18, 0.30)))
		end
	elseif t <= 1.05 then
		local u = VFXToolkit.SubProgress(t, 0.30, 1.05)
		local leapA = easeOutExp(u)
		pose = VFXToolkit.LerpPose(poseCrouchBounce, poseSkyAscent, VFXToolkit.SmootherStep(u))
		hoverY = lerpNum(0.15, 21.50, leapA)
		lungeZ = lerpNum(0, -2.0, VFXToolkit.SmootherStep(u))
	elseif t <= 1.65 then
		local u = VFXToolkit.SubProgress(t, 1.05, 1.65)
		pose = VFXToolkit.LerpPose(poseSkyAscent, poseCloudPerchGrab, VFXToolkit.SmootherStep(math.min(1, u * 1.45)))
		hoverY = 21.50 + math.sin(t * 9.0) * 0.45
		lungeZ = -2.0
	elseif t <= 2.05 then
		local u = VFXToolkit.SubProgress(t, 1.65, 2.05)
		local whipA = easeInCubic(u)
		pose = VFXToolkit.LerpPose(poseCloudPerchGrab, poseOverheadHurl, whipA)
		hoverY = lerpNum(21.50, 19.50, whipA)
		lungeZ = lerpNum(-2.0, 2.0, whipA)
	elseif t <= 2.35 then
		local u = VFXToolkit.SubProgress(t, 2.05, 2.35)
		local followA = VFXToolkit.SmootherStep(u)
		pose = VFXToolkit.LerpPose(poseOverheadHurl, poseImpactFollow, followA)
		hoverY = lerpNum(19.50, 8.50, followA)
		lungeZ = lerpNum(2.0, 0.8, followA)
	elseif t <= 2.70 then
		local u = VFXToolkit.SubProgress(t, 2.35, 2.70)
		local dropA = easeInExp(u)
		local blendA = VFXToolkit.SubProgress(t, 2.35, LUFFY_EVO_DURATION)
		pose = VFXToolkit.LerpPose(poseImpactFollow, VFXToolkit.NeutralPose(), VFXToolkit.SmootherStep(blendA))
		hoverY = lerpNum(8.50, 0.0, dropA)
		lungeZ = lerpNum(0.8, 0.0, VFXToolkit.SmootherStep(u))
	else
		local alpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.70, LUFFY_EVO_DURATION))
		local poseBlend = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.35, LUFFY_EVO_DURATION))
		pose = VFXToolkit.LerpPose(poseImpactFollow, VFXToolkit.NeutralPose(), poseBlend)
		hoverY = math.abs(math.sin((t - 2.70) * 8.0)) * 0.65 * (1 - alpha)
		lungeZ = 0.0
	end

	return finalizePose(pose, hoverY, lungeZ, rawT, safeDur, rigScale)
end

local function playLuffyEvoVFX(ctx: SkillContext)
	local Lighting = game:GetService("Lighting")

	local assetsRoot = ReplicatedStorage:FindFirstChild("Assets")
	local studioVfxRoot = if assetsRoot then assetsRoot:FindFirstChild("StudioVFX") else nil
	local studioEvoFolder = if studioVfxRoot then studioVfxRoot:FindFirstChild("OP_Luffy_Evo") else nil
	if not studioEvoFolder then
		warn("[OP_Luffy_Evo] Missing ReplicatedStorage.Assets.StudioVFX.OP_Luffy_Evo folder!")
		return
	end

	local session = createSkillSession(ctx, "OP_LuffyEvo_DawnBajrangVFX", LUFFY_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	Debris:AddItem(folder, LUFFY_EVO_DURATION + 1.5)

	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local casterGroundY = resolveFloor(ctx, initRig.RootPos) + 0.04
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 16 * scaleUnit, 42 * scaleUnit)
	local targetGroundPos = Vector3.new(targetGround.X, resolveFloor(ctx, targetGround) + 0.04, targetGround.Z)

	-- 3-Tier Color Palette + Dark Anchor
	local CoreWhite = Color3.fromRGB(255, 255, 255)
	local CoreCream = Color3.fromRGB(255, 244, 184)
	local NikaGold = Color3.fromRGB(255, 214, 51)
	local CloudSilver = Color3.fromRGB(230, 232, 245)
	local HakiRed = Color3.fromRGB(200, 30, 50)
	local HakiBlack = Color3.fromRGB(11, 9, 16)

	local function normalizeInstance(inst: Instance)
		local function fixPart(p: BasePart)
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Massless = true
		end
		if inst:IsA("BasePart") then
			fixPart(inst)
		end
		for _, desc in ipairs(inst:GetDescendants()) do
			if desc:IsA("BasePart") then
				fixPart(desc)
			elseif desc:IsA("ParticleEmitter") then
				desc.Enabled = false
			elseif desc:IsA("Trail") then
				desc.Enabled = false
			end
		end
	end

	local function makeZeroAnchor(name: string, cf: CFrame): (Part, Attachment)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Transparency = 1
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.Parent = folder
		local att = Instance.new("Attachment")
		att.Position = Vector3.zero
		att.Parent = p
		return p, att
	end

	local function resolveRightHandPos(rig: RigSample): Vector3
		return samplePartPos(ctx, "RightHand", rig, scaleUnit)
	end

	local impactTmplFolder = studioEvoFolder:FindFirstChild("ImpactDetonation")
	local emitterTemplates = if impactTmplFolder then impactTmplFolder:FindFirstChild("EmitterTemplates") else nil

	local function cloneEmitterInto(att: Attachment, groupName: string, emName: string): ParticleEmitter?
		if not emitterTemplates then
			return nil
		end
		local grp = emitterTemplates:FindFirstChild(groupName)
		local src = if grp then grp:FindFirstChild(emName) else nil
		if src and src:IsA("ParticleEmitter") then
			local c = src:Clone()
			c.Enabled = false
			c.Rate = 0
			c.Parent = att
			session.TrackEmitter(c)
			return c
		end
		return nil
	end

	local function scaleModelAround(model: Model, centerCF: CFrame, baseOffsets: { [BasePart]: { Offset: CFrame, Size: Vector3 } }, factor: number)
		for part, info in pairs(baseOffsets) do
			if part.Parent then
				local scaledOff = CFrame.new(info.Offset.Position * factor) * (info.Offset - info.Offset.Position)
				part.CFrame = centerCF * scaledOff
				part.Size = info.Size * factor
			end
		end
	end

	-- State flags across Beats 0..5
	local beat0Fired = false
	local cloudSpawned = false
	local cloudModel: Model? = nil
	local cloudCenterCF = CFrame.new(Vector3.new(initRig.RootPos.X, casterGroundY + 18.5 * scaleUnit, initRig.RootPos.Z))
	local cloudBaseOffsets: { [BasePart]: { Offset: CFrame, Size: Vector3 } } = {}
	local cloudRimVortex: BasePart? = nil
	local cloudRimSpin = 0
	local cloudSmokeEmitters: { ParticleEmitter } = {}
	local cloudDisolveEmitters: { ParticleEmitter } = {}
	local cloudLightningEmitters: { ParticleEmitter } = {}
	local cloudLight: PointLight? = nil
	local lastCloudPulse = 0
	local lastLightningPulse = 0
	local cloudCurrentScale = 0.15 * scaleUnit
	local cloudDissipating = false

	local tetherFired = false
	local spearSpawned = false
	local spearModel: Model? = nil
	local spearBaseOffsets: { [BasePart]: { Offset: CFrame, Size: Vector3 } } = {}
	local spearSpiral: BasePart? = nil
	local spearTipGlint: BasePart? = nil
	local spearTrails: { Trail } = {}
	local spearBeams: { Beam } = {}
	local spearSpiralSpin = 0
	local spearCompressed = false
	local spearThrown = false
	local spearThrowStartPos = Vector3.zero
	local spearThrowSpin = 0

	local fovPulledIn = false
	local savedFov: number? = nil
	local impactFired = false
	local sparkTailFired = false

	local function restoreFov()
		local cam = workspace.CurrentCamera
		if cam and savedFov then
			TweenService:Create(cam, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				FieldOfView = savedFov,
			}):Play()
			savedFov = nil
		end
	end

	session.BindRenderStepped(function(elapsed: number, dt: number)
		local rig = sampleRigOrigin(ctx)

		-- ================================================================
		-- Beat 0 (F0..F9, 0.00s..0.30s): Telegraph & Crouch Bounce
		-- ================================================================
		if not beat0Fired and elapsed >= 0.01 then
			beat0Fired = true
			if impactTmplFolder then
				local ringSrc = impactTmplFolder:FindFirstChild("CircleShockwave")
				if ringSrc and ringSrc:IsA("BasePart") then
					local ring = ringSrc:Clone()
					normalizeInstance(ring)
					ring.Color = CoreWhite
					ring.Transparency = 0.15
					ring.Size = Vector3.new(0.4, 0.15, 0.4) * scaleUnit
					ring.CFrame = CFrame.new(rig.RootPos.X, casterGroundY, rig.RootPos.Z)
					ring.Parent = folder
					TweenService:Create(ring, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
						Size = Vector3.new(10 * scaleUnit, 0.10, 10 * scaleUnit),
						Color = NikaGold,
						Transparency = 1,
					}):Play()
				end
			end

			local _, torsoAtt = makeZeroAnchor("Beat0TorsoPuffs", CFrame.new(rig.RootPos + Vector3.new(0, 0.8 * scaleUnit, 0)))
			local cloudTmpl = studioEvoFolder:FindFirstChild("StormCloudCluster")
			local cloudAttSrc = if cloudTmpl then cloudTmpl:FindFirstChild("CloudAttachment", true) else nil
			if cloudAttSrc then
				local smk1 = cloudAttSrc:FindFirstChild("Smoke_1")
				if smk1 and smk1:IsA("ParticleEmitter") then
					local em = smk1:Clone()
					em.Color = ColorSequence.new(CoreWhite, CloudSilver)
					em.Size = NumberSequence.new(1.5 * scaleUnit, 3.8 * scaleUnit)
					em.Speed = NumberRange.new(4 * scaleUnit, 9 * scaleUnit)
					em.Lifetime = NumberRange.new(0.28, 0.48)
					em.SpreadAngle = Vector2.new(180, 180)
					em.Parent = torsoAtt
					em:Emit(6)
				end
			end

			local burstEm = cloneEmitterInto(torsoAtt, "ImpactFlashPtc", "Burst_1")
			if burstEm then
				burstEm.Color = ColorSequence.new(CoreWhite, NikaGold)
				burstEm.Size = NumberSequence.new(2.5 * scaleUnit, 6.5 * scaleUnit)
				burstEm.Lifetime = NumberRange.new(0.18, 0.24)
				burstEm:Emit(1)
			end
		end

		-- ================================================================
		-- Beat 1 (F9..F31, 0.30s..1.05s): Sky Leap & Storm Cloud Summon
		-- ================================================================
		if not cloudSpawned and elapsed >= 0.30 then
			cloudSpawned = true
			local cloudTmpl = studioEvoFolder:FindFirstChild("StormCloudCluster")
			if cloudTmpl and cloudTmpl:IsA("Model") then
				local clone = cloudTmpl:Clone()
				normalizeInstance(clone)
				clone.Parent = folder
				cloudModel = clone

				local rootCF = if clone.PrimaryPart then clone.PrimaryPart.CFrame else CFrame.identity
				for _, desc in ipairs(clone:GetDescendants()) do
					if desc:IsA("BasePart") then
						cloudBaseOffsets[desc] = {
							Offset = rootCF:ToObjectSpace(desc.CFrame),
							Size = desc.Size,
						}
						if desc.Name == "RimVortex" then
							cloudRimVortex = desc
						end
					elseif desc:IsA("ParticleEmitter") then
						desc.Enabled = false
						desc.Rate = 0
						session.TrackEmitter(desc)
						if string.sub(desc.Name, 1, 13) == "Smoke_Disolve" then
							table.insert(cloudDisolveEmitters, desc)
						elseif string.sub(desc.Name, 1, 5) == "Smoke" then
							table.insert(cloudSmokeEmitters, desc)
						elseif string.sub(desc.Name, 1, 9) == "Lightning" then
							table.insert(cloudLightningEmitters, desc)
						end
					end
				end

				scaleModelAround(clone, cloudCenterCF, cloudBaseOffsets, 0.15 * scaleUnit)
				if clone.PrimaryPart then
					cloudLight = makeSafePointLight(clone.PrimaryPart, NikaGold, 45, 1.5)
					session.TrackLight(cloudLight :: PointLight)
				end
			end
		end

		if cloudModel and cloudModel.Parent then
			if not cloudDissipating then
				if elapsed <= 0.80 then
					local growU = VFXToolkit.SubProgress(elapsed, 0.30, 0.80)
					cloudCurrentScale = lerpNum(0.15, 1.0, easeOutBack(growU)) * scaleUnit
				else
					cloudCurrentScale = 1.0 * scaleUnit
				end
				cloudRimSpin += dt * math.rad(140)
				scaleModelAround(cloudModel, cloudCenterCF, cloudBaseOffsets, cloudCurrentScale)
				if cloudRimVortex and cloudRimVortex.Parent then
					local info = cloudBaseOffsets[cloudRimVortex]
					if info then
						local scaledOff = CFrame.new(info.Offset.Position * cloudCurrentScale) * (info.Offset - info.Offset.Position)
						cloudRimVortex.CFrame = cloudCenterCF * scaledOff * CFrame.Angles(0, cloudRimSpin, 0)
					end
				end

				if elapsed - lastCloudPulse >= 0.16 then
					lastCloudPulse = elapsed
					for _, em in ipairs(cloudSmokeEmitters) do
						em:Emit(2)
					end
					for _, em in ipairs(cloudDisolveEmitters) do
						em:Emit(1)
					end
				end

				if elapsed - lastLightningPulse >= 0.12 then
					lastLightningPulse = elapsed
					for _, em in ipairs(cloudLightningEmitters) do
						em:Emit(1)
					end
				end
			end
		end

		-- ================================================================
		-- Beat 2 (F31..F49, 1.05s..1.65s): Pull Lightning from Cloud & Compression
		-- ================================================================
		if not tetherFired and elapsed >= 1.05 then
			tetherFired = true
			local handPos = resolveRightHandPos(rig)
			local cloudCore = cloudCenterCF.Position
			local _, a0 = makeZeroAnchor("TetherCore", CFrame.new(cloudCore))
			local _, a1 = makeZeroAnchor("TetherHand", CFrame.new(handPos))
			local bm = Instance.new("Beam")
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.Color = ColorSequence.new(CoreWhite, NikaGold)
			bm.Width0 = 2.4 * scaleUnit
			bm.Width1 = 1.2 * scaleUnit
			bm.LightEmission = 1
			bm.LightInfluence = 0
			bm.Brightness = 10
			bm.Segments = 10
			bm.FaceCamera = true
			bm.Parent = folder
			session.TrackBeam(bm)
			task.delay(0.18, function()
				if bm.Parent then
					bm.Enabled = false
					bm:Destroy()
				end
			end)
		end

		if not spearSpawned and elapsed >= 1.08 then
			spearSpawned = true
			local spearTmpl = studioEvoFolder:FindFirstChild("LightningSpear")
			if spearTmpl and spearTmpl:IsA("Model") then
				local clone = spearTmpl:Clone()
				normalizeInstance(clone)
				clone.Parent = folder
				spearModel = clone
				local rootCF = if clone.PrimaryPart then clone.PrimaryPart.CFrame else CFrame.identity
				for _, desc in ipairs(clone:GetDescendants()) do
					if desc:IsA("BasePart") then
						spearBaseOffsets[desc] = {
							Offset = rootCF:ToObjectSpace(desc.CFrame),
							Size = desc.Size,
						}
						if desc.Name == "SpiralWrap" then
							spearSpiral = desc
						elseif desc.Name == "TipGlint" then
							spearTipGlint = desc
						end
					elseif desc:IsA("Trail") then
						desc.Enabled = true
						session.TrackExternal(desc)
						table.insert(spearTrails, desc)
					elseif desc:IsA("Beam") then
						desc.Enabled = true
						session.TrackBeam(desc)
						table.insert(spearBeams, desc)
					end
				end
			end
		end

		if not spearCompressed and elapsed >= 1.40 then
			spearCompressed = true
			if cloudModel and cloudModel.Parent then
				for _, desc in ipairs(cloudModel:GetDescendants()) do
					if desc:IsA("BasePart") and desc.Transparency < 1 then
						desc.Transparency = math.min(0.85, desc.Transparency + 0.15)
					end
				end
			end
			if spearTipGlint and spearTipGlint.Parent then
				spearTipGlint.Color = CoreWhite
				local glintLight = makeSafePointLight(spearTipGlint, CoreCream, 22, 1.65)
				session.TrackLight(glintLight)
			end
			local cam = workspace.CurrentCamera
			if cam and ctx.IsLocal ~= false and not fovPulledIn then
				fovPulledIn = true
				savedFov = cam.FieldOfView
				TweenService:Create(cam, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					FieldOfView = 64,
				}):Play()
			end
		end

		-- ================================================================
		-- Beat 3 (F49..F61, 1.65s..2.05s): Throw & Dive Strike
		-- ================================================================
		if not spearThrown and elapsed >= 1.65 then
			spearThrown = true
			spearThrowStartPos = resolveRightHandPos(rig)

			-- Spawn 2 coaxial MachCones along trajectory
			if impactTmplFolder then
				local coneSrc = impactTmplFolder:FindFirstChild("MachCone")
				if coneSrc and coneSrc:IsA("BasePart") then
					local dir = (targetGroundPos - spearThrowStartPos)
					local unitDir = if dir.Magnitude > 0.05 then dir.Unit else initRig.FlatFwd
					for i = 1, 2 do
						local cone = coneSrc:Clone()
						normalizeInstance(cone)
						local pos = spearThrowStartPos:Lerp(targetGroundPos, 0.25 * i)
						cone.CFrame = CFrame.lookAt(pos, pos + unitDir) * CFrame.Angles(math.rad(-90), 0, 0)
						cone.Size = Vector3.new(2, 2.5, 2) * scaleUnit
						cone.Color = if i == 1 then CoreCream else NikaGold
						cone.Transparency = 0.20
						cone.Parent = folder
						TweenService:Create(cone, TweenInfo.new(0.25, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
							Size = Vector3.new(14 * scaleUnit, 6 * scaleUnit, 14 * scaleUnit),
							Transparency = 1,
						}):Play()
					end
				end
			end

			local cam = workspace.CurrentCamera
			if cam and ctx.IsLocal ~= false then
				TweenService:Create(cam, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					FieldOfView = 84,
				}):Play()
				task.delay(0.35, restoreFov)
			end
		end

		-- Update 3D Zig-Zag LightningSpear transform during Beat 2 & Beat 3
		if spearModel and spearModel.Parent and not impactFired then
			spearSpiralSpin += dt * math.rad(720)
			if not spearThrown then
				local handPos = resolveRightHandPos(rig)
				local aimDir = (targetGroundPos - handPos)
				local unitAim = if aimDir.Magnitude > 0.05 then aimDir.Unit else initRig.FlatFwd
				local crackleJitter = math.sin(elapsed * 48.0) * 0.12
				local spearCF = CFrame.lookAt(handPos, handPos + unitAim) * CFrame.Angles(math.rad(-90), crackleJitter, 0)
				scaleModelAround(spearModel, spearCF, spearBaseOffsets, scaleUnit)
				if spearSpiral and spearSpiral.Parent then
					local info = spearBaseOffsets[spearSpiral]
					if info then
						spearSpiral.CFrame = spearCF * CFrame.new(info.Offset.Position * scaleUnit) * CFrame.Angles(0, spearSpiralSpin, 0)
					end
				end
			else
				local flyU = clamp01((elapsed - 1.65) / 0.38)
				local easeFly = math.pow(2, 10 * (flyU - 1)) -- Exponential.In
				local curPos = spearThrowStartPos:Lerp(targetGroundPos, easeFly)
				local aimDir = (targetGroundPos - spearThrowStartPos)
				local unitAim = if aimDir.Magnitude > 0.05 then aimDir.Unit else initRig.FlatFwd
				spearThrowSpin += dt * math.rad(360)
				local spearCF = CFrame.lookAt(curPos, curPos + unitAim) * CFrame.Angles(math.rad(-90), spearThrowSpin, 0)
				scaleModelAround(spearModel, spearCF, spearBaseOffsets, scaleUnit)
			end
		end

		-- ================================================================
		-- Beat 4 (F61..F70, 2.05s..2.35s): Impact Frame & Thunder Detonation
		-- ================================================================
		if not impactFired and elapsed >= 2.05 then
			impactFired = true
			if spearModel and spearModel.Parent then
				for _, tr in ipairs(spearTrails) do
					tr.Enabled = false
				end
				for _, bm in ipairs(spearBeams) do
					bm.Enabled = false
				end
				-- Tier 1 fade on spear
				for _, desc in ipairs(spearModel:GetDescendants()) do
					if desc:IsA("BasePart") and desc.Transparency < 1 then
						TweenService:Create(desc, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Transparency = 1,
						}):Play()
					end
				end
			end

			-- 1-Bit Manga Impact Frame (Client-Only, 50ms -> 50ms = 100ms total)
			if ctx.IsLocal ~= false then
				local cam = workspace.CurrentCamera
				local dist = if cam then (cam.CFrame.Position - targetGroundPos).Magnitude else 0
				if dist <= 120 then
					local cc = Instance.new("ColorCorrectionEffect")
					cc.Name = "OP_LuffyEvo_ImpactCC"
					cc.Saturation = -1
					cc.Contrast = -10
					cc.Brightness = 0.25
					cc.Parent = Lighting
					session.TrackExternal(cc)
					task.delay(0.05, function()
						if cc.Parent then
							cc.Contrast = 10
							cc.Brightness = -0.10
						end
						task.delay(0.05, function()
							if cc.Parent then
								cc:Destroy()
							end
						end)
					end)
				end

				-- Damped camera shake
				VFXToolkit.CameraJuice({
					Epicenter = targetGroundPos,
					Tier = "Impact",
					Intensity = 1.6,
					Duration = 0.42,
					IsLocal = true,
				})
			end

			-- Detonation geometry at targetGroundPos (ResolveFloorY + 0.04)
			if impactTmplFolder then
				-- ImpactDome
				local domeTmpl = impactTmplFolder:FindFirstChild("ImpactDome")
				if domeTmpl and domeTmpl:IsA("Model") then
					local domeClone = domeTmpl:Clone()
					normalizeInstance(domeClone)
					domeClone.Parent = folder
					local outer = domeClone:FindFirstChild("OuterDome")
					local inner = domeClone:FindFirstChild("InnerDome")
					if outer and outer:IsA("BasePart") then
						outer.Size = Vector3.new(2, 2, 2) * scaleUnit
						outer.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 1 * scaleUnit, 0))
						outer.Color = CoreWhite
						TweenService:Create(outer, TweenInfo.new(0.35, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
							Size = Vector3.new(42 * scaleUnit, 26 * scaleUnit, 42 * scaleUnit),
							CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 13 * scaleUnit, 0)),
							Color = NikaGold,
							Transparency = 1,
						}):Play()
					end
					if inner and inner:IsA("BasePart") then
						inner.Size = Vector3.new(1.5, 1.5, 1.5) * scaleUnit
						inner.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 0.75 * scaleUnit, 0))
						inner.Color = CoreWhite
						TweenService:Create(inner, TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
							Size = Vector3.new(32 * scaleUnit, 20 * scaleUnit, 32 * scaleUnit),
							CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 10 * scaleUnit, 0)),
							Transparency = 1,
						}):Play()
					end
				end

				-- ExplosionShell
				local expSrc = impactTmplFolder:FindFirstChild("ExplosionShell")
				if expSrc and expSrc:IsA("BasePart") then
					local exp = expSrc:Clone()
					normalizeInstance(exp)
					exp.Size = Vector3.new(4, 4, 4) * scaleUnit
					exp.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 2 * scaleUnit, 0))
					exp.Color = NikaGold
					exp.Transparency = 0.12
					exp.Parent = folder
					TweenService:Create(exp, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
						Size = Vector3.new(34, 34, 34) * scaleUnit,
						CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 12 * scaleUnit, 0)),
						Color = HakiRed,
						Transparency = 1,
					}):Play()
				end

				-- ShockwaveRingA & ShockwaveRingB
				for idx, ringName in ipairs({ "ShockwaveRingA", "ShockwaveRingB" }) do
					local rSrc = impactTmplFolder:FindFirstChild(ringName)
					if rSrc and rSrc:IsA("BasePart") then
						local r = rSrc:Clone()
						normalizeInstance(r)
						r.Size = Vector3.new(4, 0.8, 4) * scaleUnit
						r.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, (idx - 1) * 0.15 * scaleUnit, 0))
						r.Color = if idx == 1 then CoreCream else HakiRed
						r.Transparency = 0.10
						r.Parent = folder
						TweenService:Create(r, TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
							Size = Vector3.new(44 * scaleUnit, 0.4 * scaleUnit, 44 * scaleUnit),
							Transparency = 1,
						}):Play()
					end
				end

				-- Sky-to-Ground 5-Kink Zig-Zag Thunder Pillar (StormCloudCluster -> targetGroundPos)
				do
					local pillarTop = cloudCenterCF.Position
					local shaftSrc = impactTmplFolder:FindFirstChild("ThunderPillarCore")
					local shellSrc = impactTmplFolder:FindFirstChild("ThunderPillarOuter")
					local pillarPts: { Vector3 } = {}
					local kinkCount = 5
					local kinkOffsets = { 0, 2.4, -2.6, 2.2, -1.8, 0 }
					for k = 0, kinkCount do
						local u = k / kinkCount
						local basePt = pillarTop:Lerp(targetGroundPos, u)
						local lat = kinkOffsets[k + 1] * scaleUnit
						local perpX = initRig.FlatRight * lat
						local perpZ = initRig.FlatFwd * (lat * 0.35 * (if k % 2 == 0 then -1 else 1))
						table.insert(pillarPts, basePt + perpX + perpZ)
					end

					local pillarAtts: { Attachment } = {}
					for k, pt in ipairs(pillarPts) do
						local _, att = makeZeroAnchor("ZigZagPillarNode_" .. tostring(k), CFrame.new(pt))
						table.insert(pillarAtts, att)
					end

					for k = 1, kinkCount do
						local p0 = pillarPts[k]
						local p1 = pillarPts[k + 1]
						local segLen = math.max(0.5, (p1 - p0).Magnitude)
						local segMid = (p0 + p1) * 0.5
						local segCF = CFrame.lookAt(segMid, p1) * CFrame.Angles(math.rad(-90), 0, 0)

						if shaftSrc and shaftSrc:IsA("BasePart") then
							local segCore = shaftSrc:Clone()
							normalizeInstance(segCore)
							segCore.Size = Vector3.new(1.8 * scaleUnit, segLen + 0.6 * scaleUnit, 1.8 * scaleUnit)
							segCore.CFrame = segCF
							segCore.Color = CoreWhite
							segCore.Parent = folder
							TweenService:Create(segCore, TweenInfo.new(0.35, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
								Size = Vector3.new(0.15 * scaleUnit, segLen, 0.15 * scaleUnit),
								Transparency = 1,
							}):Play()
						end
						if shellSrc and shellSrc:IsA("BasePart") then
							local segOuter = shellSrc:Clone()
							normalizeInstance(segOuter)
							segOuter.Size = Vector3.new(3.8 * scaleUnit, segLen + 0.8 * scaleUnit, 3.8 * scaleUnit)
							segOuter.CFrame = segCF
							segOuter.Color = NikaGold
							segOuter.Transparency = 0.22
							segOuter.Parent = folder
							TweenService:Create(segOuter, TweenInfo.new(0.38, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
								Size = Vector3.new(6.2 * scaleUnit, segLen, 6.2 * scaleUnit),
								Transparency = 1,
							}):Play()
						end

						local segBeam = Instance.new("Beam")
						segBeam.Attachment0 = pillarAtts[k]
						segBeam.Attachment1 = pillarAtts[k + 1]
						segBeam.Texture = "rbxassetid://11862051043"
						segBeam.Color = ColorSequence.new(CoreWhite, NikaGold)
						segBeam.Width0 = 3.2 * scaleUnit
						segBeam.Width1 = 3.2 * scaleUnit
						segBeam.LightEmission = 1
						segBeam.LightInfluence = 0
						segBeam.Brightness = 12
						segBeam.FaceCamera = true
						segBeam.Parent = folder
						session.TrackBeam(segBeam)
						task.delay(0.35, function()
							if segBeam.Parent then
								segBeam.Enabled = false
							end
						end)
					end
				end

				-- ImpactFlashPtc & BoltArcPtc
				local _, detAtt = makeZeroAnchor("ImpactDetonationAtt", CFrame.new(targetGroundPos + Vector3.new(0, 1.5 * scaleUnit, 0)))
				for _, ptcName in ipairs({ "Impact_1", "Impact_2", "Impact_3", "Impact_4", "Burst_1", "Blast_1" }) do
					local em = cloneEmitterInto(detAtt, "ImpactFlashPtc", ptcName)
					if em then
						em.Size = NumberSequence.new(12 * scaleUnit, 26 * scaleUnit)
						em:Emit(2)
					end
				end
				for _, boltName in ipairs({ "Lightning_8", "Lightning_9", "Lightning_10" }) do
					local em = cloneEmitterInto(detAtt, "BoltArcPtc", boltName)
					if em then
						em.Speed = NumberRange.new(28 * scaleUnit, 56 * scaleUnit)
						em:Emit(6)
					end
				end

				-- 8 CraterDebris Rocks around perimeter (R = 14..22 * scale, Back.Out in 60ms -> Quad.In sink)
				local debrisFolder = impactTmplFolder:FindFirstChild("CraterDebris")
				if debrisFolder then
					local rockChoices = {}
					for _, child in ipairs(debrisFolder:GetChildren()) do
						if child:IsA("BasePart") then
							table.insert(rockChoices, child)
						end
					end
					if #rockChoices > 0 then
						for i = 1, 8 do
							local ang = (i / 8) * math.pi * 2 + (i % 2) * 0.22
							local rad = (14 + (i % 3) * 4) * scaleUnit
							local rx = targetGroundPos.X + math.cos(ang) * rad
							local rz = targetGroundPos.Z + math.sin(ang) * rad
							local ry = resolveFloor(ctx, Vector3.new(rx, targetGroundPos.Y, rz)) + 0.04
							local srcRock = rockChoices[((i - 1) % #rockChoices) + 1]
							local rock = srcRock:Clone()
							normalizeInstance(rock)
							local restCF = CFrame.lookAt(Vector3.new(rx, ry + 0.6 * scaleUnit, rz), targetGroundPos) * CFrame.Angles(math.rad(-25), 0, 0)
							local buriedCF = restCF * CFrame.new(0, -4.0 * scaleUnit, 0)
							rock.Size = srcRock.Size * scaleUnit
							rock.CFrame = buriedCF
							rock.Parent = folder
							TweenService:Create(rock, TweenInfo.new(0.06, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
								CFrame = restCF,
							}):Play()
							task.delay(0.85 + (i % 3) * 0.12, function()
								if rock.Parent then
									TweenService:Create(rock, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
										CFrame = buriedCF,
										Transparency = 1,
									}):Play()
								end
							end)
						end
					end
				end

				-- 2-Layer GroundCrackDecal (38 * scale studs: Gold/HakiRed 0.5s -> charred LE=0 black +0.9s)
				local crackGrp = if emitterTemplates then emitterTemplates:FindFirstChild("GroundCrackDecal") else nil
				local crackSrc = if crackGrp then crackGrp:FindFirstChild("Crack_Dissolve_1") else nil
				local crackTex = if crackSrc and crackSrc:IsA("Decal") then crackSrc.Texture else "rbxassetid://13781849388"

				local crackSize = 38 * scaleUnit
				local darkPlate = Instance.new("Part")
				darkPlate.Name = "GroundCrackDark"
				darkPlate.Anchored = true
				darkPlate.CanCollide = false
				darkPlate.CanQuery = false
				darkPlate.CanTouch = false
				darkPlate.CastShadow = false
				darkPlate.Massless = true
				darkPlate.Transparency = 1
				darkPlate.Size = Vector3.new(crackSize, 0.05, crackSize)
				darkPlate.CFrame = CFrame.new(targetGroundPos)
				darkPlate.Parent = folder

				local darkDecal = Instance.new("Decal")
				darkDecal.Face = Enum.NormalId.Top
				darkDecal.Texture = crackTex
				darkDecal.Color3 = HakiBlack
				darkDecal.Transparency = 0.08
				darkDecal.Parent = darkPlate

				local glowGui = Instance.new("SurfaceGui")
				glowGui.Face = Enum.NormalId.Top
				glowGui.LightInfluence = 0
				glowGui.Brightness = 5
				glowGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				glowGui.PixelsPerStud = 12
				glowGui.Parent = darkPlate

				local glowImg = Instance.new("ImageLabel")
				glowImg.Size = UDim2.fromScale(1, 1)
				glowImg.BackgroundTransparency = 1
				glowImg.Image = crackTex
				glowImg.ImageColor3 = NikaGold
				glowImg.ImageTransparency = 0.1
				glowImg.Parent = glowGui

				TweenService:Create(glowImg, TweenInfo.new(0.50, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					ImageColor3 = HakiRed,
					ImageTransparency = 1,
				}):Play()
				task.delay(0.55, function()
					if darkDecal.Parent then
						TweenService:Create(darkDecal, TweenInfo.new(0.90, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
							Transparency = 1,
						}):Play()
					end
				end)
			end
		end

		-- ================================================================
		-- Beat 5 (F70..F114, 2.35s..3.80s): Tier 3-4 Cloud Shrink & Embers
		-- ================================================================
		if not cloudDissipating and elapsed >= 2.50 then
			cloudDissipating = true
			for _, em in ipairs(cloudDisolveEmitters) do
				em:Emit(4)
			end
			if cloudModel and cloudModel.Parent then
				for _, desc in ipairs(cloudModel:GetDescendants()) do
					if desc:IsA("BasePart") and desc.Transparency < 1 then
						TweenService:Create(desc, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
							Size = desc.Size * 0.15,
							Transparency = 1,
						}):Play()
					end
				end
			end
			if cloudLight and cloudLight.Parent then
				TweenService:Create(cloudLight, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Brightness = 0,
				}):Play()
			end
		end

		if not sparkTailFired and elapsed >= 2.40 then
			sparkTailFired = true
			local _, tailAtt = makeZeroAnchor("Tier4SparkTail", CFrame.new(targetGroundPos + Vector3.new(0, 1.5 * scaleUnit, 0)))
			local sparkEm = cloneEmitterInto(tailAtt, "BoltArcPtc", "Lightning_8")
			if sparkEm then
				sparkEm.Orientation = Enum.ParticleOrientation.FacingCamera
				sparkEm.Squash = NumberSequence.new(0)
				sparkEm.Drag = 5.0
				sparkEm.Acceleration = Vector3.new(0, 12 * scaleUnit, 0)
				sparkEm.Color = ColorSequence.new(NikaGold, HakiRed)
				sparkEm.Size = NumberSequence.new(1.4 * scaleUnit, 0)
				sparkEm.Speed = NumberRange.new(10 * scaleUnit, 24 * scaleUnit)
				sparkEm.Lifetime = NumberRange.new(0.85, 1.35)
				sparkEm:Emit(22)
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
