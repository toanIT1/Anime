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

local function easeInCubic(t: number): number
	local s = clamp01(t)
	return s * s * s
end

-- Smooth 0.22s entry and 0.32s exit envelope matching VFXToolkit.EvaluatePoseTimeline
local function entryExitEnvelope(elapsed: number, totalDur: number): number
	local dur = math.max(0.1, totalDur)
	local t = math.clamp(elapsed, 0, dur)
	local entryWin = math.min(0.22, dur * 0.25)
	local enterAlpha = if entryWin > 0.01 then VFXToolkit.SmootherStep(t / entryWin) else 1
	local exitWin = math.min(0.32, dur * 0.28)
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
	if math.abs(totalDur - canonDur) < 0.002 then
		return VFXToolkit.EvaluatePoseTimeline(keyframes, elapsed, totalDur, rigScale)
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
	return VFXToolkit.EvaluatePoseTimeline(scaledKFs, elapsed, totalDur, rigScale)
end

local function addOsc(
	pose: R15SkillPose,
	jointName: "Waist" | "Neck" | "LeftShoulder" | "RightShoulder" | "LeftElbow" | "RightElbow" | "LeftWrist" | "RightWrist",
	degX: number,
	degY: number,
	degZ: number
)
	local rot = CFrame.Angles(math.rad(degX), math.rad(degY), math.rad(degZ))
	if jointName == "Waist" then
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
	elseif jointName == "LeftWrist" then
		pose.LeftWrist *= rot
	elseif jointName == "RightWrist" then
		pose.RightWrist *= rot
	end
end

-- ============================================================================
-- Orientation, Zero-Glare & Live Rig Sampling Helpers
-- ============================================================================
local function safeUpForDir(dir: Vector3, fallbackForward: Vector3?): Vector3
	local cleanDir = if dir.Magnitude > 0.001 then dir.Unit else Vector3.new(0, 0, -1)
	if math.abs(cleanDir:Dot(Vector3.yAxis)) > 0.94 then
		local fb = fallbackForward or Vector3.new(0, 0, -1)
		local horiz = Vector3.new(fb.X, 0, fb.Z)
		if horiz.Magnitude < 0.01 then
			horiz = Vector3.new(1, 0, 0)
		else
			horiz = horiz.Unit
		end
		if math.abs(cleanDir:Dot(horiz)) < 0.94 then
			return horiz
		end
		return Vector3.new(1, 0, 0)
	end
	return Vector3.yAxis
end

local function safeLookAt(pos: Vector3, targetPos: Vector3, fallbackForward: Vector3?): CFrame
	local delta = targetPos - pos
	local dir = if delta.Magnitude > 0.001 then delta.Unit else (fallbackForward or Vector3.new(0, 0, -1))
	return CFrame.lookAt(pos, pos + dir, safeUpForDir(dir, fallbackForward))
end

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

local function makeContinuousEmitter(
	parent: Instance,
	name: string,
	textureId: string,
	colorSeq: ColorSequence,
	sizeSeq: NumberSequence,
	rate: number,
	speed: NumberRange,
	lifetime: NumberRange,
	lightEmission: number,
	spreadAngle: Vector2?,
	accel: Vector3?,
	orientation: Enum.ParticleOrientation?,
	squash: NumberSequence?,
	brightness: number?
): ParticleEmitter
	local isBlackBolt = (textureId == VFXAssets.Textures.Ptc_BlackFlashBolt)
	local em = Instance.new("ParticleEmitter")
	em.Name = name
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
	em.Acceleration = accel or Vector3.zero
	em.Orientation = orientation or Enum.ParticleOrientation.FacingCamera
	em.Squash = squash or NumberSequence.new(0)
	em.Rotation = NumberRange.new(0, 360)
	em.RotSpeed = NumberRange.new(-150, 150)
	em.Drag = 3.0
	em.ZOffset = 0.5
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
	name: string,
	att0: Attachment,
	att1: Attachment,
	textureId: string,
	colorSeq: ColorSequence,
	width0: number,
	width1: number,
	lightEmission: number,
	transparency: NumberSequence?,
	texLen: number?,
	texSpeed: number?,
	curve0: number?,
	curve1: number?,
	brightness: number?
): Beam
	local isBlackCore = (textureId == VFXAssets.Textures.Beam_BlackLightningCore)
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Texture = textureId
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = texLen or 8
	beam.TextureSpeed = texSpeed or 3.6
	beam.Segments = 16
	beam.FaceCamera = true
	beam.CurveSize0 = curve0 or 0
	beam.CurveSize1 = curve1 or 0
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
		Drag: number?,
		Acceleration: Vector3?,
		Orientation: Enum.ParticleOrientation?,
		RotSpeed: NumberRange?,
		Rotation: NumberRange?,
		ZOffset: number?,
		Squash: NumberSequence?,
		Transparency: NumberSequence?,
	},
	fallbackForward: Vector3?
): (Part, ParticleEmitter)
	local cleanDir = if dir.Magnitude > 0.001 then dir.Unit else (fallbackForward or Vector3.new(0, 0, -1))
	local safeUp = safeUpForDir(cleanDir, fallbackForward)
	local burstCfg = table.clone(config) :: any
	burstCfg.EmitDelay = 0.001
	local anchor, em = VFXToolkit.EmitSpriteBurst(parent, pos, textureId, count, burstCfg)
	anchor.CFrame = CFrame.lookAt(pos, pos + cleanDir, safeUp) * CFrame.Angles(math.rad(-90), 0, 0)
	return anchor, em
end

-- Spawns Conqueror Haki black-core arcs via VFXToolkit.SpawnLightningArcs while strictly
-- enforcing LightEmission = 0 & Color = Color3.new(1,1,1) on Beam_BlackLightningCore,
-- paired with an optional colored jagged lightning rim arc.
local function spawnConquerorHakiArcs(
	parent: Instance,
	startPos: Vector3,
	endPos: Vector3,
	rimColor: Color3,
	arcCount: number,
	width: number,
	jitter: number,
	lifeSec: number
)
	if not parent.Parent or (endPos - startPos).Magnitude < 0.08 then
		return
	end
	local hakiBatch = Instance.new("Folder")
	hakiBatch.Name = "ConquerorHakiBatch"
	hakiBatch.Parent = parent

	VFXToolkit.SpawnLightningArcs(hakiBatch, startPos, endPos, {
		ArcCount = arcCount,
		Color = Color3.new(1, 1, 1),
		CoreColor = Color3.new(1, 1, 1),
		Width = width,
		Jitter = jitter,
		LifeSec = lifeSec,
		Segments = 12,
		IsBlackCore = true,
	})
	for _, desc in ipairs(hakiBatch:GetDescendants()) do
		if desc:IsA("Beam") then
			desc.LightEmission = 0
			desc.LightInfluence = 0
			desc.Color = ColorSequence.new(Color3.new(1, 1, 1))
		end
	end

	VFXToolkit.SpawnLightningArcs(hakiBatch, startPos, endPos, {
		ArcCount = math.max(1, math.floor(arcCount * 0.7)),
		Color = rimColor,
		CoreColor = rimColor:Lerp(Color3.new(1, 1, 1), 0.35),
		Width = width * 0.62,
		Jitter = jitter * 1.15,
		LifeSec = lifeSec,
		Segments = 10,
		IsBlackCore = false,
	})

	Debris:AddItem(hakiBatch, lifeSec + 0.08)
end

type RigSample = {
	RootPos: Vector3,
	RootCF: CFrame,
	Yaw: number,
	FlatFwd: Vector3,
	FlatRight: Vector3,
}

local function sampleRigOrigin(ctx: any): RigSample
	local basePos: Vector3 = if typeof(ctx.StartPos) == "Vector3" then ctx.StartPos else Vector3.zero
	local yaw: number = if type(ctx.FacingYaw) == "number" then ctx.FacingYaw else 0
	local unitModel: Model? = ctx.UnitModel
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
	RightLowerLeg = Vector3.new(0.48, -2.28, 0),
	RightFoot = Vector3.new(0.48, -2.85, 0),
	LeftLowerLeg = Vector3.new(-0.48, -2.28, 0),
	LeftFoot = Vector3.new(-0.48, -2.85, 0),
}

local function samplePartPos(ctx: any, partName: string, rig: RigSample, rigScale: number): Vector3
	local unitModel: Model? = ctx.UnitModel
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

local function resolveFloor(ctx: any, pos: Vector3): number
	return VFXToolkit.ResolveFloorY(pos, ctx.ResolveFloorY)
end

local function getRawTargetPos(ctx: any): Vector3?
	if typeof(ctx.TargetPos) == "Vector3" then
		return ctx.TargetPos :: Vector3
	end
	if type(ctx.EnemyPositions) == "table" and typeof(ctx.EnemyPositions[1]) == "Vector3" then
		return ctx.EnemyPositions[1] :: Vector3
	end
	return nil
end

local function resolveTargetGround(ctx: any, originPos: Vector3, flatFwd: Vector3, defaultRange: number, maxRange: number): Vector3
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

local function createSkillSession(ctx: any, folderName: string, duration: number)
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
-- 1. OP_Law (Nico Robin - Hana Hana no Mi: Gigantesco Mano, Duration = 3.10s)
-- ============================================================================
local LAW_ROBIN_DURATION = 3.10

local LAW_ROBIN_KFS: { PoseKeyframe } = {
	{
		-- 0.00-1.05s: Regal standing crossed-arms X pose across chest
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.04, 0),
			Waist = Vector3.new(2, -6, 0),
			Neck = Vector3.new(-2, 6, 8),
			LeftShoulder = Vector3.new(38, -50, 26),
			RightShoulder = Vector3.new(42, 50, -26),
			LeftElbow = Vector3.new(96, 0, 0),
			RightElbow = Vector3.new(96, 0, 0),
			LeftWrist = Vector3.new(-8, -6, -8),
			RightWrist = Vector3.new(-8, 6, 8),
			LeftHip = Vector3.new(4, 5, -3),
			RightHip = Vector3.new(-4, -5, 3),
			LeftKnee = Vector3.new(-6, 0, 0),
			RightKnee = Vector3.new(-8, 0, 0),
		}),
	},
	{
		-- End of initial regal poise at 1.05s
		Time = 1.05,
		HoverY = 0,
		LungeZ = 0.12,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(0, -3, 0),
			Neck = Vector3.new(0, 3, 8),
			LeftShoulder = Vector3.new(39, -51, 27),
			RightShoulder = Vector3.new(43, 51, -27),
			LeftElbow = Vector3.new(98, 0, 0),
			RightElbow = Vector3.new(98, 0, 0),
			LeftWrist = Vector3.new(-12, -8, -8),
			RightWrist = Vector3.new(-12, 8, 8),
			LeftHip = Vector3.new(6, 5, -4),
			RightHip = Vector3.new(-6, -5, 4),
			LeftKnee = Vector3.new(-9, 0, 0),
			RightKnee = Vector3.new(-11, 0, 0),
		}),
	},
	{
		-- 1.05-1.95s: Fleur hold subtly coiling tension before snap
		Time = 1.92,
		HoverY = 0,
		LungeZ = 0.30,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.12, 0),
			Waist = Vector3.new(-4, 0, 0),
			Neck = Vector3.new(3, 0, 9),
			LeftShoulder = Vector3.new(40, -52, 28),
			RightShoulder = Vector3.new(44, 52, -28),
			LeftElbow = Vector3.new(102, 0, 0),
			RightElbow = Vector3.new(102, 0, 0),
			LeftWrist = Vector3.new(-16, -8, -10),
			RightWrist = Vector3.new(-16, 8, 10),
			LeftHip = Vector3.new(10, 6, -5),
			RightHip = Vector3.new(-10, -6, 5),
			LeftKnee = Vector3.new(-14, 0, 0),
			RightKnee = Vector3.new(-14, 0, 0),
		}),
	},
	{
		-- 1.95-2.25s: Crisp wrist-squeeze snap downward (Wrists X = -34, Waist X = -8)
		Time = 2.08,
		HoverY = 0,
		LungeZ = -0.18,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.22, 0),
			Waist = Vector3.new(-8, 0, 0),
			Neck = Vector3.new(7, 0, 6),
			LeftShoulder = Vector3.new(34, -48, 22),
			RightShoulder = Vector3.new(38, 48, -22),
			LeftElbow = Vector3.new(104, 0, 0),
			RightElbow = Vector3.new(104, 0, 0),
			LeftWrist = Vector3.new(-34, -8, -8),
			RightWrist = Vector3.new(-34, 8, 8),
			LeftHip = Vector3.new(14, 6, -5),
			RightHip = Vector3.new(-10, -6, 5),
			LeftKnee = Vector3.new(-18, 0, 0),
			RightKnee = Vector3.new(-18, 0, 0),
		}),
	},
	{
		Time = 2.25,
		HoverY = 0,
		LungeZ = -0.12,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.16, 0),
			Waist = Vector3.new(-6, 0, 0),
			Neck = Vector3.new(5, 0, 6),
			LeftShoulder = Vector3.new(34, -46, 20),
			RightShoulder = Vector3.new(38, 46, -20),
			LeftElbow = Vector3.new(100, 0, 0),
			RightElbow = Vector3.new(100, 0, 0),
			LeftWrist = Vector3.new(-30, -6, -6),
			RightWrist = Vector3.new(-30, 6, 6),
			LeftHip = Vector3.new(12, 5, -4),
			RightHip = Vector3.new(-8, -5, 4),
			LeftKnee = Vector3.new(-14, 0, 0),
			RightKnee = Vector3.new(-14, 0, 0),
		}),
	},
	{
		-- 2.25-3.10s: Serene uncrossing release & neutral return
		Time = 2.66,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.04, 0),
			Waist = Vector3.new(2, 4, 0),
			Neck = Vector3.new(-2, -4, 3),
			LeftShoulder = Vector3.new(16, -20, -10),
			RightShoulder = Vector3.new(18, 20, 10),
			LeftElbow = Vector3.new(42, 0, 0),
			RightElbow = Vector3.new(42, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightWrist = Vector3.new(-8, 0, 0),
			LeftHip = Vector3.new(4, 3, -3),
			RightHip = Vector3.new(-3, -3, 3),
			LeftKnee = Vector3.new(-6, 0, 0),
			RightKnee = Vector3.new(-6, 0, 0),
		}),
	},
	{
		Time = 3.10,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeLawRobinPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local scaleUnit = math.max(0.25, rigScale)
	local safeDur = math.max(0.1, dur)
	local pose, hoverY, lungeZ = evaluateScaledTimeline(LAW_ROBIN_KFS, LAW_ROBIN_DURATION, elapsed, safeDur, scaleUnit)
	local env = entryExitEnvelope(elapsed, safeDur)
	if env > 0.001 then
		local t = math.clamp(elapsed, 0, safeDur) * (LAW_ROBIN_DURATION / safeDur)
		local coilFocus = VFXToolkit.SubProgress(t, 1.05, 1.95) * (1 - VFXToolkit.SubProgress(t, 1.95, 2.25))
		local breath = math.sin(t * 4.2) * 1.15 * env
		local tremor = math.sin(t * 22.0) * 0.9 * coilFocus * env
		addOsc(pose, "Waist", breath, 0, 0)
		addOsc(pose, "Neck", -breath * 0.65, 0, math.sin(t * 2.8) * 0.8 * env)
		addOsc(pose, "LeftShoulder", tremor * 0.7, -tremor * 0.5, breath * 0.6)
		addOsc(pose, "RightShoulder", -tremor * 0.7, tremor * 0.5, -breath * 0.6)
	end
	return pose, hoverY, lungeZ
end

local function playLawRobinVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Law_RobinGigantescoManoVFX", LAW_ROBIN_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 18 * scaleUnit, 48)

	local rosePeach = Color3.fromRGB(255, 195, 225)
	local sakuraPink = Color3.fromRGB(255, 78, 168)
	local magentaGlow = Color3.fromRGB(125, 14, 88)
	local goldWarm = Color3.fromRGB(255, 215, 75)
	local petalColorSeq = ColorSequence.new(rosePeach, sakuraPink)

	-- Phase 1 (0.15-2.45s): Fleur Cross Activation + self-lit ground seal + blooming sakura petal vortex
	local crossCardSpawned = false
	local fleurPlate: Part? = nil
	local fleurPlateSpin = 0
	local petalSpawned = false
	local petalCleaned = false
	local orbitAnchorA: Part? = nil
	local orbitAnchorB: Part? = nil
	local targetVortexAnchor: Part? = nil
	local leftSpawnSmokeAnchor: Part? = nil
	local rightSpawnSmokeAnchor: Part? = nil
	local petalEmA: ParticleEmitter? = nil
	local petalEmB: ParticleEmitter? = nil
	local petalEmTarget: ParticleEmitter? = nil
	local smokeEmL: ParticleEmitter? = nil
	local smokeEmR: ParticleEmitter? = nil
	local robinLight: PointLight? = nil

	-- Phase 2 (0.65-2.50s): Twin colossal Mesh_GiantPalm + soaring Detail_Robin_GiantPalmSilhouette cards
	local palmsSpawned = false
	local palmSlamSilhouettesSpawned = false
	local palmsCleaned = false
	local leftPalm: BasePart? = nil
	local rightPalm: BasePart? = nil
	local leftPalmHL: Highlight? = nil
	local rightPalmHL: Highlight? = nil
	local palmBaseSize = Vector3.new(10, 14, 3.6) * scaleUnit

	-- Phase 3 (2.13s): Crushing clap impact + crossed-plane Detail_Robin_ClapCrushShockwave
	local didClapImpact = false

	session.BindRenderStepped(function(elapsed: number, dt: number)
		local rig = sampleRigOrigin(ctx)

		-- 0.15-1.05s: Fleur Cross Activation right in front of crossed arms + self-lit rotating Canon_RobinFleurBurst floor seal
		if elapsed >= 0.15 and not crossCardSpawned then
			crossCardSpawned = true
			local lHand = samplePartPos(ctx, "LeftHand", rig, scaleUnit)
			local rHand = samplePartPos(ctx, "RightHand", rig, scaleUnit)
			local crossPos = (lHand + rHand) * 0.5 + rig.FlatFwd * (1.4 * scaleUnit)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(crossPos, crossPos + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_Robin_FleurCrossBurst,
				8.0 * scaleUnit,
				8.0 * scaleUnit,
				{
					Name = "RobinFleurCrossActivation",
					Color = Color3.fromRGB(255, 85, 175),
					DeepRimColor = magentaGlow,
					Brightness = 3.8,
					StartScale = 1.0,
					EndScale = 1.75,
					SpinDegPerSec = 28,
					LifeSec = 0.95,
					StartTransparency = 0.02,
				}
			)
			fleurPlate = VFXToolkit.SpawnDecalPlate(
				folder,
				"RobinFleurFloorSeal",
				VFXAssets.Textures.Canon_RobinFleurBurst,
				targetGround + Vector3.new(0, 0.06, 0),
				26 * scaleUnit,
				Color3.fromRGB(255, 85, 175),
				0.06,
				2.35,
				0
			)
		end
		if fleurPlate and fleurPlate.Parent then
			fleurPlateSpin += dt * 0.72
			local plateGrow = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.15, 0.52))
			local curDia = 26 * scaleUnit * lerpNum(0.32, 1.0, plateGrow)
			fleurPlate.Size = Vector3.new(curDia, 0.05, curDia)
			fleurPlate.CFrame = CFrame.new(targetGround.X, targetGround.Y + 0.06, targetGround.Z)
				* CFrame.Angles(0, fleurPlateSpin, 0)
		end

		-- 0.15-2.45s: Sakura petal vortex around Robin & target + rosy smoke clouds
		if elapsed >= 0.15 and elapsed <= 2.45 then
			if not petalSpawned then
				petalSpawned = true
				local aA = VFXToolkit.MakeSafePart(
					folder,
					"RobinPetalOrbitA",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rig.RootPos),
					sakuraPink,
					Enum.Material.SmoothPlastic,
					1
				)
				local aB = VFXToolkit.MakeSafePart(
					folder,
					"RobinPetalOrbitB",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rig.RootPos),
					sakuraPink,
					Enum.Material.SmoothPlastic,
					1
				)
				local tVortex = VFXToolkit.MakeSafePart(
					folder,
					"RobinTargetPetalVortex",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(targetGround + Vector3.new(0, 1.5 * scaleUnit, 0)),
					sakuraPink,
					Enum.Material.SmoothPlastic,
					1
				)
				local sL = VFXToolkit.MakeSafePart(
					folder,
					"RobinPalmSmokeL",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(targetGround - initRig.FlatRight * (13 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)),
					rosePeach,
					Enum.Material.SmoothPlastic,
					1
				)
				local sR = VFXToolkit.MakeSafePart(
					folder,
					"RobinPalmSmokeR",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(targetGround + initRig.FlatRight * (13 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)),
					rosePeach,
					Enum.Material.SmoothPlastic,
					1
				)

				robinLight = session.TrackLight(makeSafePointLight(aA, sakuraPink, 16 * scaleUnit, 1.05))
				petalEmA = session.TrackEmitter(makeContinuousEmitter(
					aA,
					"RobinSakuraA",
					VFXAssets.Textures.Canon_SakuraPetal,
					petalColorSeq,
					NumberSequence.new(1.15 * scaleUnit, 0.30 * scaleUnit),
					26,
					NumberRange.new(3 * scaleUnit, 8 * scaleUnit),
					NumberRange.new(0.65, 1.15),
					0.76,
					Vector2.new(85, 85),
					Vector3.new(0, 3.2 * scaleUnit, 0),
					nil,
					nil,
					3.8
				))
				petalEmB = session.TrackEmitter(makeContinuousEmitter(
					aB,
					"RobinSakuraB",
					VFXAssets.Textures.Canon_SakuraPetal,
					petalColorSeq,
					NumberSequence.new(1.10 * scaleUnit, 0.25 * scaleUnit),
					26,
					NumberRange.new(3 * scaleUnit, 8 * scaleUnit),
					NumberRange.new(0.65, 1.15),
					0.76,
					Vector2.new(85, 85),
					Vector3.new(0, 3.2 * scaleUnit, 0),
					nil,
					nil,
					3.8
				))
				petalEmTarget = session.TrackEmitter(makeContinuousEmitter(
					tVortex,
					"RobinSakuraTarget",
					VFXAssets.Textures.Canon_SakuraPetal,
					petalColorSeq,
					NumberSequence.new(1.55 * scaleUnit, 0.50 * scaleUnit),
					38,
					NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					NumberRange.new(0.70, 1.20),
					0.78,
					Vector2.new(110, 110),
					Vector3.new(0, 4.5 * scaleUnit, 0),
					nil,
					nil,
					3.8
				))
				smokeEmL = session.TrackEmitter(makeContinuousEmitter(
					sL,
					"RobinRosySmokeL",
					VFXAssets.Textures.Canon_RobinFleurBurst,
					ColorSequence.new(rosePeach, magentaGlow),
					NumberSequence.new(3.8 * scaleUnit, 6.2 * scaleUnit),
					16,
					NumberRange.new(3 * scaleUnit, 7 * scaleUnit),
					NumberRange.new(0.45, 0.85),
					0.78,
					Vector2.new(95, 95),
					Vector3.new(0, 2.8 * scaleUnit, 0),
					nil,
					nil,
					3.8
				))
				smokeEmR = session.TrackEmitter(makeContinuousEmitter(
					sR,
					"RobinRosySmokeR",
					VFXAssets.Textures.Canon_RobinFleurBurst,
					ColorSequence.new(rosePeach, magentaGlow),
					NumberSequence.new(3.8 * scaleUnit, 6.2 * scaleUnit),
					16,
					NumberRange.new(3 * scaleUnit, 7 * scaleUnit),
					NumberRange.new(0.45, 0.85),
					0.78,
					Vector2.new(95, 95),
					Vector3.new(0, 2.8 * scaleUnit, 0),
					nil,
					nil,
					3.8
				))

				orbitAnchorA = aA
				orbitAnchorB = aB
				targetVortexAnchor = tVortex
				leftSpawnSmokeAnchor = sL
				rightSpawnSmokeAnchor = sR
			end

			local spinAng = elapsed * 4.4
			local orbitR = 2.6 * scaleUnit
			local orbitY = math.sin(elapsed * 3.1) * 0.9 * scaleUnit + 0.5 * scaleUnit
			if orbitAnchorA and orbitAnchorA.Parent then
				orbitAnchorA.CFrame = CFrame.new(rig.RootPos + Vector3.new(math.cos(spinAng) * orbitR, orbitY, math.sin(spinAng) * orbitR))
			end
			if orbitAnchorB and orbitAnchorB.Parent then
				orbitAnchorB.CFrame = CFrame.new(rig.RootPos + Vector3.new(math.cos(spinAng + math.pi) * orbitR, orbitY + 0.4 * scaleUnit, math.sin(spinAng + math.pi) * orbitR))
			end
			if targetVortexAnchor and targetVortexAnchor.Parent then
				local tvR = lerpNum(12.5, 4.0, easeInCubic(VFXToolkit.SubProgress(elapsed, 1.95, 2.20))) * scaleUnit
				local tvAng = elapsed * 5.2
				targetVortexAnchor.CFrame = CFrame.new(
					targetGround + Vector3.new(math.cos(tvAng) * tvR, 2.2 * scaleUnit + math.sin(elapsed * 3.5) * 1.4 * scaleUnit, math.sin(tvAng) * tvR)
				)
			end
			if leftSpawnSmokeAnchor and leftSpawnSmokeAnchor.Parent and rightSpawnSmokeAnchor and rightSpawnSmokeAnchor.Parent then
				local smokeActive = elapsed <= 1.65
				if smokeEmL then
					smokeEmL.Enabled = smokeActive
				end
				if smokeEmR then
					smokeEmR.Enabled = smokeActive
				end
			end
			if robinLight then
				local fadeOut = VFXToolkit.SubProgress(elapsed, 2.15, 2.45)
				robinLight.Brightness = 1.05 * (1 - fadeOut)
			end
		elseif petalSpawned and not petalCleaned then
			petalCleaned = true
			if petalEmA then
				petalEmA.Enabled = false
			end
			if petalEmB then
				petalEmB.Enabled = false
			end
			if petalEmTarget then
				petalEmTarget.Enabled = false
			end
			if smokeEmL then
				smokeEmL.Enabled = false
			end
			if smokeEmR then
				smokeEmR.Enabled = false
			end
			if robinLight then
				robinLight.Brightness = 0
			end
		end

		-- 0.65-2.50s: Twin colossal Mesh_GiantPalm rising (0.65-1.95s), slamming (1.95-2.22s), fading (2.22-2.50s)
		if elapsed >= 0.65 and elapsed <= 2.50 then
			if not palmsSpawned then
				palmsSpawned = true
				local initDist = 13 * scaleUnit
				local lInitPos = targetGround - initRig.FlatRight * initDist + Vector3.new(0, -4.5 * scaleUnit, 0)
				local rInitPos = targetGround + initRig.FlatRight * initDist + Vector3.new(0, -4.5 * scaleUnit, 0)
				-- Mesh_GiantPalm: +Y fingers up, +Z palm face inward -> CFrame.lookAt(leftPos, leftPos - flatRight)
				local lp = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_GiantPalm",
					palmBaseSize,
					CFrame.lookAt(lInitPos, lInitPos - initRig.FlatRight, Vector3.yAxis),
					rosePeach,
					Enum.Material.SmoothPlastic,
					0.85
				)
				local rp = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_GiantPalm",
					palmBaseSize,
					CFrame.lookAt(rInitPos, rInitPos + initRig.FlatRight, Vector3.yAxis),
					rosePeach,
					Enum.Material.SmoothPlastic,
					0.85
				)
				leftPalmHL = session.TrackHighlight(makeSafeHighlight(lp, magentaGlow, 0.89, sakuraPink, 0.25))
				rightPalmHL = session.TrackHighlight(makeSafeHighlight(rp, magentaGlow, 0.89, sakuraPink, 0.25))
				leftPalm = lp
				rightPalm = rp

				-- Rising 2D Sakuga Giant Palm silhouettes synced with sculpted Mesh_GiantPalm rise
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(lInitPos, lInitPos - initRig.FlatRight, Vector3.yAxis),
					VFXAssets.Textures.Detail_Robin_GiantPalmSilhouette,
					15 * scaleUnit,
					20 * scaleUnit,
					{
						Name = "RobinGiantPalmSilhouetteRiseL",
						CrossPlanes = true,
						Color = Color3.fromRGB(255, 105, 185),
						DeepRimColor = magentaGlow,
						Brightness = 3.6,
						StartScale = 0.72,
						EndScale = 1.04,
						TravelOffset = Vector3.new(0, 11.7 * scaleUnit, 0),
						LifeSec = 1.28,
						StartTransparency = 0.08,
					}
				)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(rInitPos, rInitPos + initRig.FlatRight, Vector3.yAxis),
					VFXAssets.Textures.Detail_Robin_GiantPalmSilhouette,
					15 * scaleUnit,
					20 * scaleUnit,
					{
						Name = "RobinGiantPalmSilhouetteRiseR",
						CrossPlanes = true,
						Color = Color3.fromRGB(255, 105, 185),
						DeepRimColor = magentaGlow,
						Brightness = 3.6,
						StartScale = 0.72,
						EndScale = 1.04,
						TravelOffset = Vector3.new(0, 11.7 * scaleUnit, 0),
						LifeSec = 1.28,
						StartTransparency = 0.08,
					}
				)
			end

			if elapsed >= 1.88 and not palmSlamSilhouettesSpawned then
				palmSlamSilhouettesSpawned = true
				local slamLStart = targetGround - initRig.FlatRight * (14.4 * scaleUnit) + Vector3.new(0, 7.2 * scaleUnit, 0)
				local slamRStart = targetGround + initRig.FlatRight * (14.4 * scaleUnit) + Vector3.new(0, 7.2 * scaleUnit, 0)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(slamLStart, slamLStart - initRig.FlatRight, Vector3.yAxis),
					VFXAssets.Textures.Detail_Robin_GiantPalmSilhouette,
					15 * scaleUnit,
					20 * scaleUnit,
					{
						Name = "RobinGiantPalmSilhouetteSlamL",
						CrossPlanes = true,
						Color = Color3.fromRGB(255, 105, 185),
						DeepRimColor = magentaGlow,
						Brightness = 3.8,
						StartScale = 1.02,
						EndScale = 1.15,
						TravelOffset = initRig.FlatRight * (12.8 * scaleUnit),
						LifeSec = 0.56,
						StartTransparency = 0.06,
					}
				)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(slamRStart, slamRStart + initRig.FlatRight, Vector3.yAxis),
					VFXAssets.Textures.Detail_Robin_GiantPalmSilhouette,
					15 * scaleUnit,
					20 * scaleUnit,
					{
						Name = "RobinGiantPalmSilhouetteSlamR",
						CrossPlanes = true,
						Color = Color3.fromRGB(255, 105, 185),
						DeepRimColor = magentaGlow,
						Brightness = 3.8,
						StartScale = 1.02,
						EndScale = 1.15,
						TravelOffset = -initRig.FlatRight * (12.8 * scaleUnit),
						LifeSec = 0.56,
						StartTransparency = 0.06,
					}
				)
			end

			local riseAlpha = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.65, 1.30))
			local drawBackAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.30, 1.95))
			local slamAlpha = easeInCubic(VFXToolkit.SubProgress(elapsed, 1.95, 2.15))
			local fadeAlpha = VFXToolkit.SubProgress(elapsed, 2.22, 2.50)

			local curDist = lerpNum(13.0, 14.5, drawBackAlpha) * scaleUnit
			curDist = lerpNum(curDist, 1.6 * scaleUnit, slamAlpha)
			local palmY = lerpNum(-4.5, 7.2, riseAlpha) * scaleUnit
			local swayY = math.sin(elapsed * 4.5) * 0.25 * scaleUnit * (1 - slamAlpha)
			local openTiltRad = math.rad(lerpNum(0, -9, drawBackAlpha) * (1 - slamAlpha))
			local trans = lerpNum(0.85, 0.04, VFXToolkit.SubProgress(elapsed, 0.65, 1.05))
			trans = lerpNum(trans, 1, fadeAlpha)

			local lPos = targetGround - initRig.FlatRight * curDist + Vector3.new(0, palmY + swayY, 0)
			local rPos = targetGround + initRig.FlatRight * curDist + Vector3.new(0, palmY + swayY, 0)

			if leftPalm and leftPalm.Parent then
				leftPalm.Size = palmBaseSize
				leftPalm.CFrame = CFrame.lookAt(lPos, lPos - initRig.FlatRight, Vector3.yAxis)
					* CFrame.Angles(openTiltRad, 0, 0)
				leftPalm.Transparency = trans
			end
			if rightPalm and rightPalm.Parent then
				rightPalm.Size = palmBaseSize
				rightPalm.CFrame = CFrame.lookAt(rPos, rPos + initRig.FlatRight, Vector3.yAxis)
					* CFrame.Angles(openTiltRad, 0, 0)
				rightPalm.Transparency = trans
			end

			local hlFade = VFXToolkit.SubProgress(elapsed, 2.20, 2.48)
			if leftPalmHL and leftPalmHL.Parent then
				leftPalmHL.FillTransparency = lerpNum(0.89, 1, hlFade)
				leftPalmHL.OutlineTransparency = lerpNum(0.25, 1, hlFade)
				if hlFade >= 1 then
					leftPalmHL:Destroy()
					leftPalmHL = nil
				end
			end
			if rightPalmHL and rightPalmHL.Parent then
				rightPalmHL.FillTransparency = lerpNum(0.89, 1, hlFade)
				rightPalmHL.OutlineTransparency = lerpNum(0.25, 1, hlFade)
				if hlFade >= 1 then
					rightPalmHL:Destroy()
					rightPalmHL = nil
				end
			end

			-- 2.13s: Slam crush detonation on palm contact
			if elapsed >= 2.13 and not didClapImpact then
				didClapImpact = true
				local clapCenter = targetGround + Vector3.new(0, 6.6 * scaleUnit, 0)

				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(clapCenter, clapCenter + initRig.FlatFwd, Vector3.yAxis),
					VFXAssets.Textures.Detail_Robin_ClapCrushShockwave,
					15 * scaleUnit,
					23 * scaleUnit,
					{
						Name = "RobinClapCrushSakugaCross",
						CrossPlanes = true,
						Color = Color3.fromRGB(255, 228, 244),
						DeepRimColor = Color3.fromRGB(255, 45, 142),
						Brightness = 4.2,
						StartScale = 0.94,
						EndScale = 1.44,
						SpinDegPerSec = 16,
						LifeSec = 0.90,
						StartTransparency = 0.02,
					}
				)

				VFXToolkit.SpawnDecalPlate(
					folder,
					"RobinClapCraterCrack",
					VFXAssets.Textures.Ground_CraterCrack,
					targetGround + Vector3.new(0, 0.06, 0),
					24 * scaleUnit,
					Color3.new(1, 1, 1),
					0.12,
					1.45,
					math.random(0, 360)
				)

				-- Horizontal pink-gold Mesh_ShockRing
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(4 * scaleUnit, 0.45 * scaleUnit, 4 * scaleUnit),
					CFrame.new(targetGround + Vector3.new(0, 0.35 * scaleUnit, 0)),
					sakuraPink,
					Enum.Material.Neon,
					0.24,
					0.48,
					{
						Size = Vector3.new(30 * scaleUnit, 0.16 * scaleUnit, 30 * scaleUnit),
						Transparency = 1,
					}
				)
				-- Vertical clap shock ring squeezed upward/outward between palms
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(3.5 * scaleUnit, 0.40 * scaleUnit, 3.5 * scaleUnit),
					CFrame.lookAt(clapCenter, clapCenter + initRig.FlatRight, Vector3.yAxis) * CFrame.Angles(math.rad(90), 0, 0),
					goldWarm,
					Enum.Material.Neon,
					0.26,
					0.42,
					{
						Size = Vector3.new(22 * scaleUnit, 0.14 * scaleUnit, 22 * scaleUnit),
						Transparency = 1,
					}
				)

				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.6 * scaleUnit, 0), VFXAssets.Textures.Ptc_ShockRingDust, 14, {
					Name = "RobinClapDust",
					Color = ColorSequence.new(rosePeach, sakuraPink),
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 5.5 * scaleUnit),
						NumberSequenceKeypoint.new(0.65, 13.5 * scaleUnit),
						NumberSequenceKeypoint.new(1, 18.0 * scaleUnit),
					}),
					Speed = NumberRange.new(12 * scaleUnit, 28 * scaleUnit),
					Lifetime = NumberRange.new(0.40, 0.72),
					SpreadAngle = Vector2.new(85, 85),
					LightEmission = 0.38,
				})

				VFXToolkit.SpawnSakugaHitFlash(folder, clapCenter, sakuraPink, 2.0 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
					Radius = 15 * scaleUnit,
					PrimaryColor = sakuraPink,
					SecondaryColor = goldWarm,
					LifeSec = 1.35,
					RockCount = 8,
					LightningCount = 0,
					PlumeHeight = 25 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, clapCenter, VFXAssets.Textures.Canon_RobinFleurBurst, 10, {
					Name = "RobinClapFleurCanonBurst",
					Color = ColorSequence.new(rosePeach, sakuraPink),
					Size = NumberSequence.new(6.8 * scaleUnit, 12.0 * scaleUnit),
					Speed = NumberRange.new(6 * scaleUnit, 16 * scaleUnit),
					Lifetime = NumberRange.new(0.32, 0.58),
					SpreadAngle = Vector2.new(165, 165),
					LightEmission = 0.80,
					Brightness = 3.8,
				})
				VFXToolkit.EmitSpriteBurst(folder, clapCenter, VFXAssets.Textures.Canon_SakuraPetal, 28, {
					Name = "RobinClapSakuraBurst",
					Color = ColorSequence.new(rosePeach, magentaGlow),
					Size = NumberSequence.new(2.0 * scaleUnit, 0.45 * scaleUnit),
					Speed = NumberRange.new(16 * scaleUnit, 38 * scaleUnit),
					Lifetime = NumberRange.new(0.55, 1.05),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 0.78,
					Brightness = 3.8,
					Drag = 2.4,
					Acceleration = Vector3.new(0, -10 * scaleUnit, 0),
				})

				local impactCarrier = VFXToolkit.MakeSafePart(
					folder,
					"RobinClapLightCarrier",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(clapCenter),
					sakuraPink,
					Enum.Material.SmoothPlastic,
					1
				)
				local flashLight = session.TrackLight(makeSafePointLight(impactCarrier, sakuraPink, 28 * scaleUnit, 1.55))
				TweenService:Create(flashLight, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Brightness = 0,
				}):Play()
			end
		elseif palmsSpawned and not palmsCleaned then
			palmsCleaned = true
			if leftPalm and leftPalm.Parent then
				leftPalm.Transparency = 1
			end
			if rightPalm and rightPalm.Parent then
				rightPalm.Transparency = 1
			end
			if leftPalmHL and leftPalmHL.Parent then
				leftPalmHL:Destroy()
				leftPalmHL = nil
			end
			if rightPalmHL and rightPalmHL.Parent then
				rightPalmHL:Destroy()
				rightPalmHL = nil
			end
		end
	end)
end

-- ============================================================================
-- 2. OP_Law_Evo (K-Room: Puncture Wille, Duration = 3.50s)
-- ============================================================================
local LAW_EVO_DURATION = 3.50

local LAW_EVO_KFS: { PoseKeyframe } = {
	{
		-- 0.00-0.85s: Left palm opening surgery dome (LeftShoulder X = +82, Z = -22), right arm drawing blade
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(-6, -18, 0),
			Neck = Vector3.new(5, 18, 0),
			LeftShoulder = Vector3.new(82, 12, -22),
			LeftElbow = Vector3.new(18, 0, 0),
			LeftWrist = Vector3.new(-14, 0, -18),
			RightShoulder = Vector3.new(26, -24, 34),
			RightElbow = Vector3.new(78, 0, 0),
			RightWrist = Vector3.new(12, 0, -14),
			LeftHip = Vector3.new(8, 8, -6),
			RightHip = Vector3.new(-8, -8, 6),
			LeftKnee = Vector3.new(-12, 0, 0),
			RightKnee = Vector3.new(-10, 0, 0),
		}),
	},
	{
		Time = 0.85,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(-10, -22, 0),
			Neck = Vector3.new(8, 22, 0),
			LeftShoulder = Vector3.new(82, 10, -22),
			LeftElbow = Vector3.new(22, 0, 0),
			LeftWrist = Vector3.new(-18, 0, -18),
			RightShoulder = Vector3.new(44, -18, 28),
			RightElbow = Vector3.new(52, 0, 0),
			RightWrist = Vector3.new(6, 0, -10),
			LeftHip = Vector3.new(16, 8, -6),
			RightHip = Vector3.new(-12, -8, 6),
			LeftKnee = Vector3.new(-24, 0, 0),
			RightKnee = Vector3.new(-18, 0, 0),
		}),
	},
	{
		-- 0.85-1.30s: Leap to HoverY = +6.0, surging over target (LungeZ = -3.8), grasping hilt with both hands pointing down
		Time = 1.30,
		HoverY = 6.0,
		LungeZ = -3.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Waist = Vector3.new(-16, 0, 0),
			Neck = Vector3.new(14, 0, 0),
			LeftShoulder = Vector3.new(126, -28, 16),
			RightShoulder = Vector3.new(126, 28, -16),
			LeftElbow = Vector3.new(52, 0, 0),
			RightElbow = Vector3.new(52, 0, 0),
			LeftWrist = Vector3.new(-32, -8, 0),
			RightWrist = Vector3.new(-32, 8, 0),
			LeftHip = Vector3.new(40, 6, -6),
			RightHip = Vector3.new(16, -6, 6),
			LeftKnee = Vector3.new(-62, 0, 0),
			RightKnee = Vector3.new(-26, 0, 0),
		}),
	},
	{
		-- 1.30-1.88s: Vertical downward stab plunging blade (Waist X = -28, Neck X = +20, Shoulders X = +42, HoverY = +5.2)
		Time = 1.62,
		HoverY = 5.5,
		LungeZ = -3.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Waist = Vector3.new(-26, 0, 0),
			Neck = Vector3.new(20, 0, 0),
			LeftShoulder = Vector3.new(42, -26, 12),
			RightShoulder = Vector3.new(42, 26, -12),
			LeftElbow = Vector3.new(32, 0, 0),
			RightElbow = Vector3.new(32, 0, 0),
			LeftWrist = Vector3.new(-46, -8, 0),
			RightWrist = Vector3.new(-46, 8, 0),
			LeftHip = Vector3.new(32, 6, -5),
			RightHip = Vector3.new(12, -6, 5),
			LeftKnee = Vector3.new(-48, 0, 0),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
	},
	{
		Time = 1.88,
		HoverY = 5.2,
		LungeZ = -3.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Waist = Vector3.new(-28, 0, 0),
			Neck = Vector3.new(20, 0, 0),
			LeftShoulder = Vector3.new(42, -24, 10),
			RightShoulder = Vector3.new(42, 24, -10),
			LeftElbow = Vector3.new(34, 0, 0),
			RightElbow = Vector3.new(34, 0, 0),
			LeftWrist = Vector3.new(-48, -8, 0),
			RightWrist = Vector3.new(-48, 8, 0),
			LeftHip = Vector3.new(30, 6, -5),
			RightHip = Vector3.new(10, -6, 5),
			LeftKnee = Vector3.new(-46, 0, 0),
			RightKnee = Vector3.new(-20, 0, 0),
		}),
	},
	{
		-- 1.88-2.55s: Hilt-press channeling underground tremor
		Time = 2.55,
		HoverY = 4.9,
		LungeZ = -3.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Waist = Vector3.new(-30, 0, 0),
			Neck = Vector3.new(22, 0, 0),
			LeftShoulder = Vector3.new(34, -24, 10),
			RightShoulder = Vector3.new(34, 24, -10),
			LeftElbow = Vector3.new(46, 0, 0),
			RightElbow = Vector3.new(46, 0, 0),
			LeftWrist = Vector3.new(-52, -8, 0),
			RightWrist = Vector3.new(-52, 8, 0),
			LeftHip = Vector3.new(28, 6, -5),
			RightHip = Vector3.new(8, -6, 5),
			LeftKnee = Vector3.new(-44, 0, 0),
			RightKnee = Vector3.new(-18, 0, 0),
		}),
	},
	{
		-- 2.55-3.50s: Finger-snap Shambles return (HoverY -> 0, LungeZ -> 0)
		Time = 3.05,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.04, 0),
			Waist = Vector3.new(4, 10, 0),
			Neck = Vector3.new(-4, -10, 0),
			LeftShoulder = Vector3.new(-6, 0, -18),
			LeftElbow = Vector3.new(22, 0, 0),
			RightShoulder = Vector3.new(68, 12, 18),
			RightElbow = Vector3.new(64, 0, 0),
			RightWrist = Vector3.new(-12, 0, 14),
			LeftHip = Vector3.new(6, 4, -4),
			RightHip = Vector3.new(-6, -4, 4),
			LeftKnee = Vector3.new(-8, 0, 0),
			RightKnee = Vector3.new(-8, 0, 0),
		}),
	},
	{
		Time = 3.50,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeLawEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local scaleUnit = math.max(0.25, rigScale)
	local safeDur = math.max(0.1, dur)
	local pose, hoverY, lungeZ = evaluateScaledTimeline(LAW_EVO_KFS, LAW_EVO_DURATION, elapsed, safeDur, scaleUnit)
	local env = entryExitEnvelope(elapsed, safeDur)
	if env > 0.001 then
		local t = math.clamp(elapsed, 0, safeDur) * (LAW_EVO_DURATION / safeDur)
		local tremorW = VFXToolkit.SubProgress(t, 1.80, 1.98) * (1 - VFXToolkit.SubProgress(t, 2.50, 2.68))
		local breath = math.sin(t * 4.5) * 1.1 * env
		local tremor = math.sin(t * 28.0) * 1.7 * tremorW * env
		addOsc(pose, "Waist", breath + tremor * 0.6, 0, 0)
		addOsc(pose, "Neck", -breath * 0.7 - tremor * 0.4, 0, 0)
		addOsc(pose, "LeftShoulder", tremor, 0, -breath * 0.5)
		addOsc(pose, "RightShoulder", tremor, 0, breath * 0.5)
	end
	return pose, hoverY, lungeZ
end

local function playLawEvoVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Law_Evo_KRoomPunctureWilleVFX", LAW_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 18 * scaleUnit, 48)

	local cyanRoom = Color3.fromRGB(0, 225, 255)
	local cyanCobalt = Color3.fromRGB(0, 110, 255)
	local cyanPlasma = Color3.fromRGB(0, 210, 255)
	local cyanDeep = Color3.fromRGB(0, 70, 225)
	local cyanCore = Color3.fromRGB(215, 252, 255)

	-- Phase 1 (0.12-3.15s): Translucent cyan surgery dome + counter-rotating Canon_RoomHexGrid & Detail_LawEvo_SurgicalDomeRim
	local domeSpawned = false
	local domeCleaned = false
	local domeMesh: BasePart? = nil
	local domeHL: Highlight? = nil
	local hexPlate: Part? = nil
	local hexPlateInner: Part? = nil
	local rimFloorPlate: Part? = nil
	local hexSpin = 0
	local ringWaveClocks = { 0.18, 0.52, 0.86 }
	local ringWavesFired = { false, false, false }
	local palmSparkEm: ParticleEmitter? = nil
	local palmSparkAnchor: Part? = nil
	local domeLight: PointLight? = nil

	-- Phase 2 (1.15-2.75s): Kikoku Puncture Wille crossed-plane blade card + AI-sculpted Mesh_EnergyBlade + plasma beam + spiral coils
	local lanceSpawned = false
	local lancePlungeCardSpawned = false
	local lancePlantedCardSpawned = false
	local lanceCleaned = false
	local lanceCoreTube: BasePart? = nil
	local lanceBladeMesh: BasePart? = nil
	local lanceBladeHL: Highlight? = nil
	local lanceTopAnchor: Part? = nil
	local lanceBotAnchor: Part? = nil
	local lancePlaneBeams: { Beam } = {}
	local lanceLight: PointLight? = nil
	local lanceArcEm: ParticleEmitter? = nil
	local spiralTopAnchor: Part? = nil
	local spiralBotAnchor: Part? = nil
	local spiralBeamA: Beam? = nil
	local spiralBeamB: Beam? = nil
	local didPunctureFlare = false

	-- Phase 3 (1.85-2.85s): 3 rhythmic internal shockwaves + climax Sakuga detonation
	local wave1Fired = false
	local wave2Fired = false
	local wave3Fired = false
	local nextArcClock = 1.40
	local didShamblesSnap = false

	local function spawnKRoomShockWave(waveIdx: number, ringMaxDia: number, tubeW: number, tubeH: number)
		local floorPos = targetGround
		-- Towering crossed-plane subterranean shock geyser (Detail_LawEvo_InternalShockGeyser)
		local geyserHeight = 36 * scaleUnit
		VFXToolkit.SpawnSakugaCard3D(
			folder,
			CFrame.lookAt(
				floorPos + Vector3.new(0, geyserHeight * 0.5, 0),
				floorPos + Vector3.new(0, geyserHeight * 0.5, 0) + initRig.FlatFwd,
				Vector3.yAxis
			),
			VFXAssets.Textures.Detail_LawEvo_InternalShockGeyser,
			18.5 * scaleUnit,
			geyserHeight,
			{
				Name = "PunctureShockGeyser_" .. tostring(waveIdx),
				CrossPlanes = true,
				Color = cyanCore,
				DeepRimColor = cyanDeep,
				Brightness = 4.2,
				StartScale = if waveIdx == 3 then 1.04 else 0.94,
				EndScale = if waveIdx == 3 then 1.34 else 1.24,
				SpinDegPerSec = if waveIdx % 2 == 1 then 18 else -18,
				TravelOffset = Vector3.new(0, 5.2 * scaleUnit, 0),
				LifeSec = 1.05,
				StartTransparency = 0.02,
			}
		)
		-- Self-lit expanding glowing hex grid & wind pressure wave cards
		VFXToolkit.SpawnSakugaCard3D(
			folder,
			CFrame.new(floorPos + Vector3.new(0, (0.14 + waveIdx * 0.04) * scaleUnit, 0)) * CFrame.Angles(math.rad(-90), 0, 0),
			VFXAssets.Textures.Canon_RoomHexGrid,
			ringMaxDia * 0.88,
			ringMaxDia * 0.88,
			{
				Name = "KRoomShockHexCard_" .. tostring(waveIdx),
				Color = cyanRoom,
				DeepRimColor = cyanDeep,
				Brightness = 3.8,
				StartScale = 0.45,
				EndScale = 1.25,
				SpinDegPerSec = if waveIdx % 2 == 1 then 95 else -95,
				LifeSec = 0.75,
				StartTransparency = 0.08,
			}
		)
		VFXToolkit.SpawnSakugaCard3D(
			folder,
			CFrame.new(floorPos + Vector3.new(0, (0.24 + waveIdx * 0.05) * scaleUnit, 0)) * CFrame.Angles(math.rad(-90), 0, 0),
			VFXAssets.Textures.Ptc_WindPressureRing,
			ringMaxDia,
			ringMaxDia,
			{
				Name = "KRoomShockWindCard_" .. tostring(waveIdx),
				Color = cyanCore,
				DeepRimColor = cyanCobalt,
				Brightness = 3.8,
				StartScale = 0.40,
				EndScale = 1.38,
				SpinDegPerSec = if waveIdx % 2 == 1 then -180 else 180,
				LifeSec = 0.75,
				StartTransparency = 0.06,
			}
		)
		-- Thin outer translucent pulse ring
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_ShockRing",
			Vector3.new(4 * scaleUnit, 0.22 * scaleUnit, 4 * scaleUnit),
			CFrame.new(floorPos + Vector3.new(0, 0.28 * scaleUnit, 0)),
			if waveIdx == 3 then cyanCore else cyanRoom,
			Enum.Material.ForceField,
			0.26,
			0.52,
			{
				Size = Vector3.new(ringMaxDia, 0.12 * scaleUnit, ringMaxDia),
				Transparency = 1,
			}
		)
		-- Slim vertical Mesh_EnergyTube eruption along the puncture axis
		local tubeSafeUp = safeUpForDir(Vector3.yAxis, initRig.FlatFwd)
		local startCenter = floorPos + Vector3.new(0, tubeH * 0.25, 0)
		local endCenter = floorPos + Vector3.new(0, tubeH * 0.50, 0)
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_EnergyTube",
			Vector3.new(tubeW * 0.45, tubeW * 0.45, tubeH * 0.50),
			CFrame.lookAt(startCenter, startCenter + Vector3.yAxis, tubeSafeUp),
			cyanCobalt,
			Enum.Material.ForceField,
			0.26,
			0.48,
			{
				CFrame = CFrame.lookAt(endCenter, endCenter + Vector3.yAxis, tubeSafeUp),
				Size = Vector3.new(tubeW * 0.85, tubeW * 0.85, tubeH),
				Transparency = 1,
			}
		)
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_EnergyTube",
			Vector3.new(tubeW * 0.22, tubeW * 0.22, tubeH * 0.45),
			CFrame.lookAt(startCenter, startCenter + Vector3.yAxis, tubeSafeUp),
			cyanCore,
			Enum.Material.Neon,
			0.20,
			0.42,
			{
				CFrame = CFrame.lookAt(endCenter, endCenter + Vector3.yAxis, tubeSafeUp),
				Size = Vector3.new(tubeW * 0.42, tubeW * 0.42, tubeH * 0.94),
				Transparency = 1,
			}
		)
		VFXToolkit.EmitSpriteBurst(folder, floorPos + Vector3.new(0, 0.7 * scaleUnit, 0), VFXAssets.Textures.Ptc_ShockRingDust, 10 + waveIdx * 3, {
			Name = "PunctureShockDust_" .. tostring(waveIdx),
			Color = ColorSequence.new(cyanCore, cyanRoom),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 4.5 * scaleUnit),
				NumberSequenceKeypoint.new(0.6, (8 + waveIdx * 3) * scaleUnit),
				NumberSequenceKeypoint.new(1, (12 + waveIdx * 4) * scaleUnit),
			}),
			Speed = NumberRange.new(10 * scaleUnit, (22 + waveIdx * 6) * scaleUnit),
			Lifetime = NumberRange.new(0.36, 0.66),
			SpreadAngle = Vector2.new(82, 82),
			LightEmission = 0.72,
			Brightness = 3.4,
		})
		emitDirectionalBurst(
			folder,
			floorPos + Vector3.new(0, 1.0 * scaleUnit, 0),
			Vector3.yAxis,
			VFXAssets.Textures.Ptc_ElectricArc,
			10 + waveIdx * 2,
			{
				Name = "PunctureArcGeyser_" .. tostring(waveIdx),
				Color = ColorSequence.new(cyanCore, cyanDeep),
				Size = NumberSequence.new(1.8 * scaleUnit, 0),
				Speed = NumberRange.new(18 * scaleUnit, 38 * scaleUnit),
				Lifetime = NumberRange.new(0.24, 0.46),
				SpreadAngle = Vector2.new(42, 42),
				LightEmission = 0.80,
				Brightness = 4.0,
			},
			initRig.FlatFwd
		)
	end

	session.BindRenderStepped(function(elapsed: number, dt: number)
		local rig = sampleRigOrigin(ctx)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scaleUnit)

		-- 0.12-3.15s: Expanding translucent cyan surgery dome + counter-rotating Canon_RoomHexGrid plates + rising hex rings
		if elapsed >= 0.12 and elapsed <= 3.15 then
			if not domeSpawned then
				domeSpawned = true
				local dMesh = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_HalfDome",
					Vector3.new(3 * scaleUnit, 1.5 * scaleUnit, 3 * scaleUnit),
					CFrame.new(targetGround.X, targetGround.Y + 0.75 * scaleUnit, targetGround.Z),
					cyanRoom,
					Enum.Material.ForceField,
					0.65
				)
				domeHL = session.TrackHighlight(makeSafeHighlight(dMesh, cyanRoom, 0.90, cyanCore, 0.12))
				domeLight = session.TrackLight(makeSafePointLight(dMesh, cyanRoom, 32 * scaleUnit, 1.25))
				domeMesh = dMesh

				hexPlate = VFXToolkit.SpawnDecalPlate(
					folder,
					"KRoomHexGridOuter",
					VFXAssets.Textures.Canon_RoomHexGrid,
					targetGround + Vector3.new(0, 0.06, 0),
					38 * scaleUnit,
					cyanRoom,
					0.08,
					3.03,
					0
				)
				hexPlateInner = VFXToolkit.SpawnDecalPlate(
					folder,
					"KRoomHexGridInner",
					VFXAssets.Textures.Canon_RoomHexGrid,
					targetGround + Vector3.new(0, 0.08, 0),
					24 * scaleUnit,
					cyanCobalt,
					0.10,
					3.03,
					45
				)
				rimFloorPlate = VFXToolkit.SpawnDecalPlate(
					folder,
					"KRoomSurgicalRimFloor",
					VFXAssets.Textures.Detail_LawEvo_SurgicalDomeRim,
					targetGround + Vector3.new(0, 0.09, 0),
					40 * scaleUnit,
					cyanRoom,
					0.04,
					3.03,
					0
				)
				-- Ascending horizontal Detail_LawEvo_SurgicalDomeRim equator ring circling dome waist at +6.5
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.new(targetGround + Vector3.new(0, 1.2 * scaleUnit, 0)) * CFrame.Angles(math.rad(-90), 0, 0),
					VFXAssets.Textures.Detail_LawEvo_SurgicalDomeRim,
					36 * scaleUnit,
					36 * scaleUnit,
					{
						Name = "KRoomSurgicalDomeEquator",
						Color = cyanRoom,
						DeepRimColor = cyanDeep,
						Brightness = 3.8,
						StartScale = 0.72,
						EndScale = 1.02,
						SpinDegPerSec = 58,
						TravelOffset = Vector3.new(0, 5.3 * scaleUnit, 0),
						LifeSec = 2.75,
						StartTransparency = 0.04,
					}
				)

				local pSpark = VFXToolkit.MakeSafePart(
					folder,
					"LawPalmRoomSpark",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(lHandPos),
					cyanRoom,
					Enum.Material.SmoothPlastic,
					1
				)
				palmSparkEm = session.TrackEmitter(makeContinuousEmitter(
					pSpark,
					"LawPalmRoomArc",
					VFXAssets.Textures.Ptc_ElectricArc,
					ColorSequence.new(cyanCore, cyanRoom),
					NumberSequence.new(1.25 * scaleUnit, 0.1 * scaleUnit),
					22,
					NumberRange.new(2 * scaleUnit, 6 * scaleUnit),
					NumberRange.new(0.14, 0.26),
					0.80,
					Vector2.new(130, 130),
					nil,
					nil,
					nil,
					3.8
				))
				palmSparkAnchor = pSpark
			end

			for rIdx, fireT in ipairs(ringWaveClocks) do
				if elapsed >= fireT and not ringWavesFired[rIdx] then
					ringWavesFired[rIdx] = true
					VFXToolkit.SpawnSakugaCard3D(
						folder,
						CFrame.new(targetGround + Vector3.new(0, 0.35 * scaleUnit, 0)) * CFrame.Angles(math.rad(-90), 0, 0),
						VFXAssets.Textures.Canon_RoomHexGrid,
						18 * scaleUnit,
						18 * scaleUnit,
						{
							Name = "KRoomRisingHexRing_" .. tostring(rIdx),
							Color = if rIdx % 2 == 1 then cyanRoom else cyanCore,
							DeepRimColor = cyanDeep,
							Brightness = 3.5,
							StartScale = 0.65,
							EndScale = 1.45,
							SpinDegPerSec = if rIdx % 2 == 1 then 65 else -65,
							TravelOffset = Vector3.new(0, 9.5 * scaleUnit, 0),
							LifeSec = 1.1,
							StartTransparency = 0.18,
						}
					)
				end
			end

			local expandA = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.12, 0.56))
			local closeA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 2.75, 3.15))
			local curDia = lerpNum(4, 38, expandA) * scaleUnit
			local curH = curDia * 0.5
			local domeTrans = lerpNum(0.65, 0.24, expandA)
			domeTrans = lerpNum(domeTrans, 1, closeA)

			if domeMesh and domeMesh.Parent then
				domeMesh.Size = Vector3.new(curDia, curH, curDia)
				domeMesh.CFrame = CFrame.new(targetGround.X, targetGround.Y + curH * 0.5, targetGround.Z)
				domeMesh.Transparency = domeTrans
			end
			if domeHL and domeHL.Parent then
				local hlFade = VFXToolkit.SubProgress(elapsed, 2.70, 3.10)
				domeHL.FillTransparency = lerpNum(0.90, 1, hlFade)
				domeHL.OutlineTransparency = lerpNum(0.12, 1, hlFade)
				if hlFade >= 1 then
					domeHL:Destroy()
					domeHL = nil
				end
			end
			if domeLight then
				domeLight.Brightness = 1.25 * expandA * (1 - closeA)
			end
			hexSpin += dt * 0.85
			local plateScale = lerpNum(0.25, 1.0, expandA)
			if hexPlate and hexPlate.Parent then
				local curOuterDia = 38 * scaleUnit * plateScale
				hexPlate.Size = Vector3.new(curOuterDia, 0.05, curOuterDia)
				hexPlate.CFrame = CFrame.new(targetGround.X, targetGround.Y + 0.06, targetGround.Z) * CFrame.Angles(0, hexSpin, 0)
			end
			if hexPlateInner and hexPlateInner.Parent then
				local curInnerDia = 24 * scaleUnit * plateScale
				hexPlateInner.Size = Vector3.new(curInnerDia, 0.05, curInnerDia)
				hexPlateInner.CFrame = CFrame.new(targetGround.X, targetGround.Y + 0.08, targetGround.Z) * CFrame.Angles(0, -hexSpin * 1.45, 0)
			end
			if rimFloorPlate and rimFloorPlate.Parent then
				local curRimDia = 40 * scaleUnit * plateScale
				rimFloorPlate.Size = Vector3.new(curRimDia, 0.05, curRimDia)
				rimFloorPlate.CFrame = CFrame.new(targetGround.X, targetGround.Y + 0.09, targetGround.Z) * CFrame.Angles(0, -hexSpin * 1.10, 0)
			end
			if palmSparkAnchor and palmSparkAnchor.Parent then
				palmSparkAnchor.CFrame = CFrame.new(lHandPos)
				if palmSparkEm then
					palmSparkEm.Enabled = elapsed <= 0.86
				end
			end
		elseif domeSpawned and not domeCleaned then
			domeCleaned = true
			if palmSparkEm then
				palmSparkEm.Enabled = false
			end
			if domeLight then
				domeLight.Brightness = 0
			end
			if domeMesh and domeMesh.Parent then
				domeMesh.Transparency = 1
			end
			if domeHL and domeHL.Parent then
				domeHL:Destroy()
				domeHL = nil
			end
		end

		-- 1.15-2.75s: Razor-thin 28-stud 4-plane Sakuga Energy Sword-Lance plunging straight DOWN
		if elapsed >= 1.15 and elapsed <= 2.75 then
			if not lanceSpawned then
				lanceSpawned = true
				local bladeLen = 28 * scaleUnit
				local initCenter = targetGround + Vector3.new(0, 24.0 * scaleUnit, 0)
				local downSafeUp = safeUpForDir(Vector3.new(0, -1, 0), initRig.FlatFwd)

				local cTube = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_EnergyTube",
					Vector3.new(0.48 * scaleUnit, 0.48 * scaleUnit, bladeLen),
					CFrame.lookAt(initCenter, initCenter - Vector3.yAxis, downSafeUp),
					cyanCore,
					Enum.Material.Neon,
					0.14
				)
				cTube.Name = "PunctureWilleCoreTube"
				lanceCoreTube = cTube
				local eBlade = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_EnergyBlade",
					Vector3.new(1.85 * scaleUnit, bladeLen, 1.45 * scaleUnit),
					CFrame.lookAt(initCenter, initCenter + initRig.FlatFwd, Vector3.yAxis) * CFrame.Angles(math.pi, 0, 0),
					cyanPlasma,
					Enum.Material.ForceField,
					0.28
				)
				eBlade.Name = "PunctureKikokuSculptedBlade"
				lanceBladeMesh = eBlade
				lanceBladeHL = session.TrackHighlight(makeSafeHighlight(eBlade, cyanRoom, 0.88, cyanCore, 0.14))
				lanceLight = session.TrackLight(makeSafePointLight(cTube, cyanRoom, 28 * scaleUnit, 1.50))
				lanceArcEm = session.TrackEmitter(makeContinuousEmitter(
					cTube,
					"PunctureBladeArcs",
					VFXAssets.Textures.Ptc_ElectricArc,
					ColorSequence.new(cyanCore, cyanRoom),
					NumberSequence.new(1.8 * scaleUnit, 0.2 * scaleUnit),
					26,
					NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.80,
					Vector2.new(160, 160),
					nil,
					nil,
					nil,
					3.8
				))

				local lTop = VFXToolkit.MakeSafePart(
					folder,
					"PunctureLanceTop",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(initCenter + Vector3.new(0, bladeLen * 0.5, 0)),
					cyanCore,
					Enum.Material.SmoothPlastic,
					1
				)
				local lBot = VFXToolkit.MakeSafePart(
					folder,
					"PunctureLanceBot",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(initCenter - Vector3.new(0, bladeLen * 0.5, 0)),
					cyanRoom,
					Enum.Material.SmoothPlastic,
					1
				)
				lanceTopAnchor = lTop
				lanceBotAnchor = lBot

				-- 4 crossed vertical Beam planes (0, 45, 90, 135 deg) with FaceCamera = false
				for pIdx, deg in ipairs({ 0, 45, 90, 135 }) do
					local rad = math.rad(deg)
					local wDir = Vector3.new(math.cos(rad), 0, math.sin(rad))
					local planeBasis = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), wDir)
					local a0 = Instance.new("Attachment")
					a0.CFrame = planeBasis
					a0.Parent = lTop
					local a1 = Instance.new("Attachment")
					a1.CFrame = planeBasis
					a1.Parent = lBot

					local isPlasma = (pIdx % 2 == 1)
					local texId = if isPlasma then VFXAssets.Textures.Beam_KameCorePlasma else VFXAssets.Textures.Canon_SwordOfHopeGlyph
					local bm = session.TrackBeam(makeSafeBeam(
						lTop,
						"PunctureBladePlane_" .. tostring(deg),
						a0,
						a1,
						texId,
						ColorSequence.new(cyanPlasma, cyanDeep),
						2.6 * scaleUnit,
						2.6 * scaleUnit,
						0.82,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.14),
							NumberSequenceKeypoint.new(0.84, 0.08),
							NumberSequenceKeypoint.new(1, 0.55),
						}),
						if isPlasma then 10 * scaleUnit else 14 * scaleUnit,
						7.5,
						0,
						0,
						4.0
					))
					bm.FaceCamera = false
					bm.Segments = 4
					table.insert(lancePlaneBeams, bm)
				end

				local topA = VFXToolkit.MakeSafePart(
					folder,
					"BladeSpiralTop",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.lookAt(initCenter + Vector3.new(0, 13 * scaleUnit, 0), initCenter, downSafeUp),
					cyanRoom,
					Enum.Material.SmoothPlastic,
					1
				)
				local botA = VFXToolkit.MakeSafePart(
					folder,
					"BladeSpiralBot",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.lookAt(targetGround, targetGround + Vector3.new(0, -1, 0), downSafeUp),
					cyanRoom,
					Enum.Material.SmoothPlastic,
					1
				)
				local tAtt0 = Instance.new("Attachment")
				tAtt0.Parent = topA
				local bAtt0 = Instance.new("Attachment")
				bAtt0.Parent = botA
				local tAtt1 = Instance.new("Attachment")
				tAtt1.CFrame = CFrame.Angles(0, 0, math.pi * 0.5)
				tAtt1.Parent = topA
				local bAtt1 = Instance.new("Attachment")
				bAtt1.CFrame = CFrame.Angles(0, 0, math.pi * 0.5)
				bAtt1.Parent = botA

				spiralBeamA = session.TrackBeam(makeSafeBeam(
					topA,
					"KRoomSpiralA",
					tAtt0,
					bAtt0,
					VFXAssets.Textures.Beam_EnergySpiral,
					ColorSequence.new(cyanCore, cyanRoom),
					2.1 * scaleUnit,
					1.5 * scaleUnit,
					0.82,
					NumberSequence.new(0.12),
					9 * scaleUnit,
					5.4,
					1.45 * scaleUnit,
					-1.45 * scaleUnit,
					3.8
				))
				spiralBeamB = session.TrackBeam(makeSafeBeam(
					topA,
					"KRoomSpiralB",
					tAtt1,
					bAtt1,
					VFXAssets.Textures.Beam_EnergySpiral,
					ColorSequence.new(cyanRoom, cyanDeep),
					1.9 * scaleUnit,
					1.4 * scaleUnit,
					0.82,
					NumberSequence.new(0.14),
					9 * scaleUnit,
					-5.8,
					-1.45 * scaleUnit,
					1.45 * scaleUnit,
					3.8
				))

				spiralTopAnchor = topA
				spiralBotAnchor = botA
			end

			-- Sync 2D Sakuga Kikoku card plunge with 3D lanceCoreTube & lanceBladeMesh plunge (1.32s -> 1.82s)
			if elapsed >= 1.32 and not lancePlungeCardSpawned then
				lancePlungeCardSpawned = true
				local plungeStartPos = targetGround + Vector3.new(0, 24 * scaleUnit, 0)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(plungeStartPos, plungeStartPos + initRig.FlatFwd, Vector3.yAxis) * CFrame.Angles(0, 0, math.pi),
					VFXAssets.Textures.Detail_LawEvo_KikokuPunctureBlade,
					7.5 * scaleUnit,
					30 * scaleUnit,
					{
						Name = "PunctureKikokuBladePlunge",
						CrossPlanes = true,
						Color = Color3.fromRGB(0, 220, 255),
						DeepRimColor = Color3.fromRGB(0, 70, 225),
						Brightness = 4.2,
						StartScale = 0.88,
						EndScale = 1.0,
						TravelOffset = Vector3.new(0, -18 * scaleUnit, 0),
						LifeSec = 0.54,
						StartTransparency = 0.04,
					}
				)
			end

			if elapsed >= 1.82 and not lancePlantedCardSpawned then
				lancePlantedCardSpawned = true
				local plantedPos = targetGround + Vector3.new(0, 6 * scaleUnit, 0)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(plantedPos, plantedPos + initRig.FlatFwd, Vector3.yAxis) * CFrame.Angles(0, 0, math.pi),
					VFXAssets.Textures.Detail_LawEvo_KikokuPunctureBlade,
					7.5 * scaleUnit,
					30 * scaleUnit,
					{
						Name = "PunctureKikokuBladePlanted",
						CrossPlanes = true,
						Color = Color3.fromRGB(0, 220, 255),
						DeepRimColor = Color3.fromRGB(0, 70, 225),
						Brightness = 4.2,
						StartScale = 1.0,
						EndScale = 0.96,
						LifeSec = 0.93,
						StartTransparency = 0.02,
					}
				)
			end

			local formA = easeOutCubic(VFXToolkit.SubProgress(elapsed, 1.15, 1.32))
			local stabA = easeInCubic(VFXToolkit.SubProgress(elapsed, 1.32, 1.82))
			local fadeA = VFXToolkit.SubProgress(elapsed, 2.45, 2.75)

			local bladeLen = 28 * scaleUnit
			local centerY = targetGround.Y + lerpNum(24.0, 6.0, stabA) * scaleUnit
			local tremorShake = if elapsed >= 1.85 and elapsed <= 2.48
				then Vector3.new(math.sin(elapsed * 44) * 0.14 * scaleUnit, 0, math.cos(elapsed * 38) * 0.14 * scaleUnit)
				else Vector3.zero
			local curCenter = Vector3.new(targetGround.X, centerY, targetGround.Z) + tremorShake
			local downSafeUp = safeUpForDir(Vector3.new(0, -1, 0), initRig.FlatFwd)
			local widthScale = lerpNum(0.35, 1.0, formA) * lerpNum(1.0, 0.25, fadeA)

			if lanceCoreTube and lanceCoreTube.Parent then
				lanceCoreTube.Size = Vector3.new(0.48 * scaleUnit * widthScale, 0.48 * scaleUnit * widthScale, bladeLen)
				lanceCoreTube.CFrame = CFrame.lookAt(curCenter, curCenter - Vector3.yAxis, downSafeUp)
				lanceCoreTube.Transparency = lerpNum(lerpNum(0.75, 0.14, formA), 1, fadeA)
			end
			if lanceBladeMesh and lanceBladeMesh.Parent then
				lanceBladeMesh.Size = Vector3.new(1.85 * scaleUnit * widthScale, bladeLen, 1.45 * scaleUnit * widthScale)
				lanceBladeMesh.CFrame = CFrame.lookAt(curCenter, curCenter + initRig.FlatFwd, Vector3.yAxis) * CFrame.Angles(math.pi, 0, 0)
				lanceBladeMesh.Transparency = lerpNum(lerpNum(0.80, 0.24, formA), 1, fadeA)
			end
			if lanceBladeHL and lanceBladeHL.Parent then
				local hlFade = VFXToolkit.SubProgress(elapsed, 2.42, 2.74)
				lanceBladeHL.FillTransparency = lerpNum(0.88, 1, hlFade)
				lanceBladeHL.OutlineTransparency = lerpNum(0.14, 1, hlFade)
				if hlFade >= 1 then
					lanceBladeHL:Destroy()
					lanceBladeHL = nil
				end
			end
			local lanceTopPos = curCenter + Vector3.new(0, bladeLen * 0.5, 0)
			local lanceBotPos = curCenter - Vector3.new(0, bladeLen * 0.5, 0)
			if lanceTopAnchor and lanceTopAnchor.Parent then
				lanceTopAnchor.CFrame = CFrame.new(lanceTopPos)
			end
			if lanceBotAnchor and lanceBotAnchor.Parent then
				lanceBotAnchor.CFrame = CFrame.new(lanceBotPos)
			end
			local curPlaneW = 2.6 * scaleUnit * widthScale
			local planeAlphaTrans = lerpNum(lerpNum(0.75, 0.10, formA), 1, fadeA)
			for _, bm in ipairs(lancePlaneBeams) do
				if bm.Parent then
					bm.Width0 = curPlaneW
					bm.Width1 = curPlaneW
					bm.Transparency = NumberSequence.new(planeAlphaTrans)
				end
			end
			if lanceLight then
				lanceLight.Brightness = 1.50 * formA * (1 - fadeA)
			end
			if lanceArcEm then
				lanceArcEm.Enabled = elapsed <= 2.48
			end

			local topPos = curCenter + Vector3.new(0, bladeLen * 0.45, 0)
			local botPos = Vector3.new(targetGround.X, math.max(targetGround.Y, curCenter.Y - bladeLen * 0.45), targetGround.Z)
			if spiralTopAnchor and spiralTopAnchor.Parent then
				spiralTopAnchor.CFrame = safeLookAt(topPos, botPos, initRig.FlatFwd) * CFrame.Angles(0, 0, elapsed * 7.5)
			end
			if spiralBotAnchor and spiralBotAnchor.Parent then
				spiralBotAnchor.CFrame = safeLookAt(botPos, botPos + Vector3.new(0, -1, 0), initRig.FlatFwd) * CFrame.Angles(0, 0, -elapsed * 7.5)
			end
			local spiralWave = math.sin(elapsed * 18) * (1.45 * scaleUnit)
			if spiralBeamA and spiralBeamA.Parent then
				spiralBeamA.CurveSize0 = spiralWave
				spiralBeamA.CurveSize1 = -spiralWave
				spiralBeamA.Enabled = elapsed <= 2.52
			end
			if spiralBeamB and spiralBeamB.Parent then
				spiralBeamB.CurveSize0 = -spiralWave
				spiralBeamB.CurveSize1 = spiralWave
				spiralBeamB.Enabled = elapsed <= 2.52
			end

			-- 1.80s: Puncture tip CrossPlanes muzzle flare + spinning wind pressure ring + 6 radial surgical Beam_LightningJagged arcs
			if elapsed >= 1.80 and not didPunctureFlare then
				didPunctureFlare = true
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.new(targetGround + Vector3.new(0, 3.0 * scaleUnit, 0)),
					VFXAssets.Textures.Ptc_MuzzleFlareSpikes,
					9.5 * scaleUnit,
					11.5 * scaleUnit,
					{
						Name = "PunctureEntryMuzzleFlares",
						CrossPlanes = true,
						Color = cyanRoom,
						DeepRimColor = cyanDeep,
						Brightness = 4.0,
						StartScale = 0.55,
						EndScale = 1.35,
						SpinDegPerSec = 45,
						LifeSec = 1.05,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.new(targetGround + Vector3.new(0, 0.28 * scaleUnit, 0)) * CFrame.Angles(math.rad(-90), 0, 0),
					VFXAssets.Textures.Ptc_WindPressureRing,
					15 * scaleUnit,
					15 * scaleUnit,
					{
						Name = "PunctureEntryWindRing",
						Color = cyanCore,
						DeepRimColor = cyanRoom,
						Brightness = 3.8,
						StartScale = 0.50,
						EndScale = 1.45,
						SpinDegPerSec = 260,
						LifeSec = 1.0,
						StartTransparency = 0.06,
					}
				)
				for arcIdx = 1, 6 do
					local ang = (arcIdx / 6) * math.pi * 2 + 0.22
					local outerPt = targetGround + Vector3.new(math.cos(ang) * 12.5 * scaleUnit, 0.45 * scaleUnit, math.sin(ang) * 12.5 * scaleUnit)
					VFXToolkit.SpawnLightningArcs(folder, targetGround + Vector3.new(0, 1.8 * scaleUnit, 0), outerPt, {
						ArcCount = 1,
						Color = cyanRoom,
						CoreColor = cyanCore,
						Width = 1.15 * scaleUnit,
						Jitter = 2.0 * scaleUnit,
						LifeSec = 0.36,
						Segments = 10,
					})
				end
			end

			if elapsed >= nextArcClock and elapsed <= 2.48 then
				nextArcClock = elapsed + 0.18
				local randAngle = math.random() * math.pi * 2
				local arcEnd = targetGround + Vector3.new(math.cos(randAngle) * 8.5 * scaleUnit, 0.35 * scaleUnit, math.sin(randAngle) * 8.5 * scaleUnit)
				VFXToolkit.SpawnLightningArcs(folder, targetGround + Vector3.new(0, 2.8 * scaleUnit, 0), arcEnd, {
					ArcCount = 2,
					Color = cyanRoom,
					CoreColor = cyanCore,
					Width = 0.90 * scaleUnit,
					Jitter = 1.7 * scaleUnit,
					LifeSec = 0.18,
					Segments = 8,
				})
			end
		elseif lanceSpawned and not lanceCleaned then
			lanceCleaned = true
			if lanceArcEm then
				lanceArcEm.Enabled = false
			end
			for _, bm in ipairs(lancePlaneBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			if spiralBeamA then
				spiralBeamA.Enabled = false
			end
			if spiralBeamB then
				spiralBeamB.Enabled = false
			end
			if lanceLight then
				lanceLight.Brightness = 0
			end
			if lanceCoreTube and lanceCoreTube.Parent then
				lanceCoreTube.Transparency = 1
			end
			if lanceBladeMesh and lanceBladeMesh.Parent then
				lanceBladeMesh.Transparency = 1
			end
			if lanceBladeHL and lanceBladeHL.Parent then
				lanceBladeHL:Destroy()
				lanceBladeHL = nil
			end
		end

		-- 1.85-2.90s: 3 rhythmic internal shockwaves + climax Sakuga detonation
		if elapsed >= 1.85 and not wave1Fired then
			wave1Fired = true
			VFXToolkit.SpawnDecalPlate(
				folder,
				"PunctureWilleCraterCrack",
				VFXAssets.Textures.Ground_CraterCrack,
				targetGround + Vector3.new(0, 0.07, 0),
				28 * scaleUnit,
				Color3.new(1, 1, 1),
				0.12,
				1.45,
				math.random(0, 360)
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 2.4 * scaleUnit, 0), cyanRoom, 1.85 * scaleUnit)
			spawnKRoomShockWave(1, 22 * scaleUnit, 4.5 * scaleUnit, 22 * scaleUnit)
		end
		if elapsed >= 2.15 and not wave2Fired then
			wave2Fired = true
			spawnKRoomShockWave(2, 30 * scaleUnit, 6.8 * scaleUnit, 28 * scaleUnit)
		end
		if elapsed >= 2.45 and not wave3Fired then
			wave3Fired = true
			spawnKRoomShockWave(3, 38 * scaleUnit, 9.2 * scaleUnit, 34 * scaleUnit)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.4 * scaleUnit, 0), cyanCore, 2.5 * scaleUnit)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 18 * scaleUnit,
				PrimaryColor = Color3.fromRGB(0, 200, 255),
				SecondaryColor = Color3.fromRGB(0, 75, 235),
				LifeSec = 1.30,
				RockCount = 9,
				LightningCount = 6,
				PlumeHeight = 36 * scaleUnit,
			})
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 3.2 * scaleUnit, 0)),
				VFXAssets.Textures.Canon_RoomHexGrid,
				16 * scaleUnit,
				16 * scaleUnit,
				{
					Name = "PunctureWilleClimaxHexCross",
					CrossPlanes = true,
					Color = cyanRoom,
					DeepRimColor = cyanDeep,
					Brightness = 3.8,
					StartScale = 0.65,
					EndScale = 1.35,
					SpinDegPerSec = 90,
					LifeSec = 0.78,
					StartTransparency = 0.06,
				}
			)
		end

		-- 2.65s: Shambles snap flash on Law's teleport return
		if elapsed >= 2.65 and not didShamblesSnap then
			didShamblesSnap = true
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(1.5 * scaleUnit, 0.25 * scaleUnit, 1.5 * scaleUnit),
				CFrame.new(rig.RootPos),
				cyanCore,
				Enum.Material.Neon,
				0.26,
				0.28,
				{
					Size = Vector3.new(8.5 * scaleUnit, 0.12 * scaleUnit, 8.5 * scaleUnit),
					Transparency = 1,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, rig.RootPos, VFXAssets.Textures.Ptc_ElectricArc, 8, {
				Name = "LawShamblesSnap",
				Color = ColorSequence.new(cyanCore, cyanRoom),
				Size = NumberSequence.new(1.4 * scaleUnit, 0),
				Speed = NumberRange.new(8 * scaleUnit, 18 * scaleUnit),
				Lifetime = NumberRange.new(0.16, 0.28),
				SpreadAngle = Vector2.new(180, 180),
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end
	end)
end

-- ============================================================================
-- 3. OP_Zoro (Roronoa Zoro - Three Thousand Worlds, Duration = 3.10s)
-- ============================================================================
local ZORO_DURATION = 3.10

local ZORO_KFS: { PoseKeyframe } = {
	{
		-- 0.00-0.92s: Low crouched Three-Sword stance (Knees -52)
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.56, 0),
			Waist = Vector3.new(-24, -10, 0),
			Neck = Vector3.new(20, 10, 0),
			LeftShoulder = Vector3.new(44, -18, -32),
			RightShoulder = Vector3.new(44, 18, 32),
			LeftElbow = Vector3.new(54, 0, 0),
			RightElbow = Vector3.new(54, 0, 0),
			LeftWrist = Vector3.new(0, 0, -24),
			RightWrist = Vector3.new(0, 0, 24),
			LeftHip = Vector3.new(46, 12, -14),
			RightHip = Vector3.new(32, -14, 14),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightKnee = Vector3.new(-52, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightAnkle = Vector3.new(18, 0, 0),
		}),
	},
	{
		-- End of sword-spin crouch coil at 0.92s
		Time = 0.92,
		HoverY = 0,
		LungeZ = 0.35,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.62, 0),
			Waist = Vector3.new(-28, -22, 0),
			Neck = Vector3.new(22, 20, 0),
			LeftShoulder = Vector3.new(38, -24, -42),
			RightShoulder = Vector3.new(38, 24, 42),
			LeftElbow = Vector3.new(58, 0, 0),
			RightElbow = Vector3.new(58, 0, 0),
			LeftWrist = Vector3.new(0, 0, -26),
			RightWrist = Vector3.new(0, 0, 26),
			LeftHip = Vector3.new(48, 12, -14),
			RightHip = Vector3.new(36, -14, 14),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightKnee = Vector3.new(-52, 0, 0),
			LeftAnkle = Vector3.new(16, 0, 0),
			RightAnkle = Vector3.new(18, 0, 0),
		}),
	},
	{
		-- 0.92-1.38s: Explosive hyper-speed blitz forward (LungeZ: 0 -> -5.5), arms sweeping wide (Shoulders Z = ±84)
		Time = 1.15,
		HoverY = 0.18,
		LungeZ = -2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.44, 0),
			Root = Vector3.new(0, 12, 0),
			Waist = Vector3.new(-28, 16, 0),
			Neck = Vector3.new(22, -14, 0),
			LeftShoulder = Vector3.new(18, -10, -84),
			RightShoulder = Vector3.new(18, 10, 84),
			LeftElbow = Vector3.new(16, 0, 0),
			RightElbow = Vector3.new(16, 0, 0),
			LeftWrist = Vector3.new(0, 0, -28),
			RightWrist = Vector3.new(0, 0, 28),
			LeftHip = Vector3.new(44, 10, -12),
			RightHip = Vector3.new(-28, -10, 12),
			LeftKnee = Vector3.new(-48, 0, 0),
			RightKnee = Vector3.new(-24, 0, 0),
		}),
	},
	{
		Time = 1.38,
		HoverY = 0,
		LungeZ = -5.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.50, 0),
			Root = Vector3.new(0, 96, 0),
			Waist = Vector3.new(-22, 24, 0),
			Neck = Vector3.new(16, -24, 0),
			LeftShoulder = Vector3.new(-10, 8, -84),
			RightShoulder = Vector3.new(12, -8, 84),
			LeftElbow = Vector3.new(20, 0, 0),
			RightElbow = Vector3.new(20, 0, 0),
			LeftHip = Vector3.new(42, 10, -12),
			RightHip = Vector3.new(18, -10, 12),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightKnee = Vector3.new(-44, 0, 0),
		}),
	},
	{
		-- 1.38-1.95s: Dead-stop crouch with dramatic turned back (Root.Y turned silhouette, LungeZ = -5.5)
		Time = 1.56,
		HoverY = 0,
		LungeZ = -5.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.52, 0),
			Root = Vector3.new(0, 152, 0),
			Waist = Vector3.new(-16, 18, 0),
			Neck = Vector3.new(12, -32, 0),
			LeftShoulder = Vector3.new(-14, 12, -38),
			RightShoulder = Vector3.new(18, -18, 46),
			LeftElbow = Vector3.new(36, 0, 0),
			RightElbow = Vector3.new(48, 0, 0),
			LeftHip = Vector3.new(42, 10, -12),
			RightHip = Vector3.new(24, -10, 12),
			LeftKnee = Vector3.new(-54, 0, 0),
			RightKnee = Vector3.new(-46, 0, 0),
		}),
	},
	{
		Time = 1.95,
		HoverY = 0,
		LungeZ = -5.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.50, 0),
			Root = Vector3.new(0, 150, 0),
			Waist = Vector3.new(-14, 16, 0),
			Neck = Vector3.new(10, -28, 0),
			LeftShoulder = Vector3.new(-10, 10, -34),
			RightShoulder = Vector3.new(20, -14, 42),
			LeftElbow = Vector3.new(42, 0, 0),
			RightElbow = Vector3.new(54, 0, 0),
			LeftHip = Vector3.new(40, 10, -12),
			RightHip = Vector3.new(22, -10, 12),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightKnee = Vector3.new(-44, 0, 0),
		}),
	},
	{
		-- 1.95-2.20s: Crisp sword-sheathe click (hands snapping to left hip)
		Time = 2.08,
		HoverY = 0,
		LungeZ = -5.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Root = Vector3.new(0, 144, 0),
			Waist = Vector3.new(-10, 12, 0),
			Neck = Vector3.new(8, -22, 0),
			LeftShoulder = Vector3.new(28, -32, 18),
			LeftElbow = Vector3.new(76, 0, 0),
			LeftWrist = Vector3.new(-14, 0, 20),
			RightShoulder = Vector3.new(44, 48, -28),
			RightElbow = Vector3.new(98, 0, 0),
			RightWrist = Vector3.new(18, 0, -14),
			LeftHip = Vector3.new(28, 8, -10),
			RightHip = Vector3.new(14, -8, 10),
			LeftKnee = Vector3.new(-38, 0, 0),
			RightKnee = Vector3.new(-30, 0, 0),
		}),
	},
	{
		-- 2.20-3.10s: Stand & return (LungeZ -> 0, Root.Y -> 0)
		Time = 2.74,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.05, 0),
			Root = Vector3.new(0, 20, 0),
			Waist = Vector3.new(2, 4, 0),
			Neck = Vector3.new(-2, -6, 0),
			LeftShoulder = Vector3.new(6, 0, -12),
			RightShoulder = Vector3.new(6, 0, 12),
			LeftElbow = Vector3.new(22, 0, 0),
			RightElbow = Vector3.new(22, 0, 0),
			LeftHip = Vector3.new(6, 4, -4),
			RightHip = Vector3.new(-4, -4, 4),
			LeftKnee = Vector3.new(-8, 0, 0),
			RightKnee = Vector3.new(-8, 0, 0),
		}),
	},
	{
		Time = 3.10,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeZoroPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local scaleUnit = math.max(0.25, rigScale)
	local safeDur = math.max(0.1, dur)
	local pose, hoverY, lungeZ = evaluateScaledTimeline(ZORO_KFS, ZORO_DURATION, elapsed, safeDur, scaleUnit)
	local env = entryExitEnvelope(elapsed, safeDur)
	if env > 0.001 then
		local t = math.clamp(elapsed, 0, safeDur) * (ZORO_DURATION / safeDur)
		-- Rapid counter-rotating sword-spin circles during 0.00-0.92s crouch
		local spinEnv = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.14, 0.30))
			* (1 - VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.82, 0.94)))
			* env
		if spinEnv > 0.001 then
			local spinP = t * 18.0
			addOsc(pose, "LeftShoulder", math.sin(spinP) * 40 * spinEnv, math.cos(spinP) * 18 * spinEnv, math.cos(spinP) * 32 * spinEnv)
			addOsc(pose, "RightShoulder", -math.sin(spinP) * 40 * spinEnv, -math.cos(spinP) * 18 * spinEnv, math.cos(spinP) * 32 * spinEnv)
			addOsc(pose, "LeftElbow", math.cos(spinP) * 24 * spinEnv, 0, 0)
			addOsc(pose, "RightElbow", -math.cos(spinP) * 24 * spinEnv, 0, 0)
			addOsc(pose, "LeftWrist", 0, 0, math.sin(spinP) * 24 * spinEnv)
			addOsc(pose, "RightWrist", 0, 0, -math.sin(spinP) * 24 * spinEnv)
		end

		-- Continuous breathing/tension oscillation during dead-stop crouch & return
		local breath = math.sin(t * 4.6) * 1.2 * env
		addOsc(pose, "Waist", breath, 0, 0)
		addOsc(pose, "Neck", -breath * 0.75, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playZoroVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Zoro_ThreeThousandWorldsVFX", ZORO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 16 * scaleUnit, 44)

	local emeraldMain = Color3.fromRGB(18, 245, 105)
	local emeraldBright = Color3.fromRGB(95, 255, 155)
	local emeraldMist = Color3.fromRGB(225, 255, 238)
	local emeraldDark = Color3.fromRGB(6, 88, 38)

	-- Phase 1 (0.10-0.98s): Spinning blade cyclone card + emerald wind rings + sparks
	local windSpawned = false
	local windCleaned = false
	local windRingL: BasePart? = nil
	local windRingR: BasePart? = nil
	local windSparkL: ParticleEmitter? = nil
	local windSparkR: ParticleEmitter? = nil
	local windLight: PointLight? = nil

	-- Phase 2 (0.98-1.75s): 4-plane Detail_Zoro_DashWindStreak ribbon + Ptc_SpeedLines blitz
	local blitzSpawned = false
	local blitzCleaned = false
	local speedLineAnchor: Part? = nil
	local speedLineEm: ParticleEmitter? = nil
	local ribbonStartAnchor: Part? = nil
	local ribbonEndAnchor: Part? = nil
	local dashBeams: { Beam } = {}
	local blitzLight: PointLight? = nil

	-- Phase 3 (1.85-2.65s): Iai katana sheathe click flash + crossed Canon_ZoroThreeBladeCross + 3 delayed slashes
	local didSheatheFlash = false
	local slash1Fired = false
	local slash2Fired = false
	local slash3Fired = false
	local tornadoSpawned = false
	local tornadoCleaned = false
	local tornadoMesh: BasePart? = nil
	local tornadoLight: PointLight? = nil
	local tornadoSpin = 0

	local function spawnDelayedSlashDetonation(rollDeg: number, dirOffsetYawRad: number)
		local rotDir = (CFrame.Angles(0, dirOffsetYawRad, 0):VectorToWorldSpace(initRig.FlatFwd)).Unit
		local strikeCenter = targetGround + Vector3.new(0, 2.8 * scaleUnit, 0)
		local originPos = strikeCenter - rotDir * (9 * scaleUnit)
		VFXToolkit.SpawnSakugaHitFlash(folder, strikeCenter, emeraldMain, 1.55 * scaleUnit)
		VFXToolkit.SpawnSlashWave3D(folder, originPos, rotDir, {
			WideWave = false,
			Color = emeraldMain,
			RimColor = emeraldMist,
			Width = 14.0 * scaleUnit,
			Range = 22 * scaleUnit,
			RollDeg = rollDeg,
			TravelSec = 0.36,
			TextureId = VFXAssets.Textures.Beam_SlashRibbon,
		})
		VFXToolkit.EmitSpriteBurst(folder, strikeCenter, VFXAssets.Textures.Canon_ZoroThreeBladeCross, 4, {
			Name = "ZoroThreeBladeCrossBurst",
			Color = ColorSequence.new(emeraldMist, emeraldMain),
			Size = NumberSequence.new(7.2 * scaleUnit, 12.2 * scaleUnit),
			Speed = NumberRange.new(3 * scaleUnit, 10 * scaleUnit),
			Lifetime = NumberRange.new(0.24, 0.42),
			SpreadAngle = Vector2.new(120, 95),
			LightEmission = 0.80,
			Brightness = 4.0,
		})
		VFXToolkit.EmitSpriteBurst(folder, strikeCenter, VFXAssets.Textures.Ptc_ImpactStarBurst, 12, {
			Name = "ZoroSlashStarBurst",
			Color = ColorSequence.new(emeraldMist, emeraldMain),
			Size = NumberSequence.new(4.5 * scaleUnit, 0),
			Speed = NumberRange.new(12 * scaleUnit, 28 * scaleUnit),
			Lifetime = NumberRange.new(0.20, 0.36),
			SpreadAngle = Vector2.new(165, 165),
			LightEmission = 0.80,
			Brightness = 3.8,
		})
	end

	session.BindRenderStepped(function(elapsed: number, dt: number)
		local rig = sampleRigOrigin(ctx)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scaleUnit)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)

		-- 0.10-0.98s: Spinning Detail_Zoro_SpinningBladeCyclone + emerald wind rings + ground Ptc_WindPressureRing
		if elapsed >= 0.10 and elapsed <= 0.98 then
			if not windSpawned then
				windSpawned = true
				local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)
				local cyclonePos = torsoPos + rig.FlatFwd * (2.2 * scaleUnit)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(cyclonePos, cyclonePos + rig.FlatFwd, Vector3.yAxis),
					VFXAssets.Textures.Detail_Zoro_SpinningBladeCyclone,
					7.0 * scaleUnit,
					7.0 * scaleUnit,
					{
						Name = "ZoroSpinningBladeCycloneCard",
						Color = emeraldMain,
						DeepRimColor = emeraldDark,
						Brightness = 3.9,
						StartScale = 1.0,
						EndScale = 1.64,
						SpinDegPerSec = 520,
						LifeSec = 0.90,
						StartTransparency = 0.02,
					}
				)
				local floorUnderZoro = Vector3.new(rig.RootPos.X, resolveFloor(ctx, rig.RootPos) + 0.25 * scaleUnit, rig.RootPos.Z)
				VFXToolkit.EmitSpriteBurst(folder, floorUnderZoro, VFXAssets.Textures.Ptc_WindPressureRing, 8, {
					Name = "ZoroChargeWindPressure",
					Color = ColorSequence.new(emeraldMist, emeraldMain),
					Size = NumberSequence.new(4.5 * scaleUnit, 11.0 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 10 * scaleUnit),
					Lifetime = NumberRange.new(0.45, 0.85),
					SpreadAngle = Vector2.new(12, 12),
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = 0.78,
					Brightness = 3.8,
				})
				local wL = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(4.2 * scaleUnit, 0.22 * scaleUnit, 4.2 * scaleUnit),
					CFrame.new(lHandPos),
					emeraldMain,
					Enum.Material.Neon,
					0.30
				)
				local wR = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(4.2 * scaleUnit, 0.22 * scaleUnit, 4.2 * scaleUnit),
					CFrame.new(rHandPos),
					emeraldBright,
					Enum.Material.Neon,
					0.30
				)
				windLight = session.TrackLight(makeSafePointLight(wL, emeraldMain, 16 * scaleUnit, 1.15))
				windSparkL = session.TrackEmitter(makeContinuousEmitter(
					wL,
					"ZoroWindSparkL",
					VFXAssets.Textures.Ptc_SparkStreak,
					ColorSequence.new(emeraldMist, emeraldMain),
					NumberSequence.new(0.9 * scaleUnit, 0),
					24,
					NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.62,
					Vector2.new(140, 140),
					nil,
					Enum.ParticleOrientation.VelocityParallel
				))
				windSparkR = session.TrackEmitter(makeContinuousEmitter(
					wR,
					"ZoroWindSparkR",
					VFXAssets.Textures.Ptc_SparkStreak,
					ColorSequence.new(emeraldMist, emeraldMain),
					NumberSequence.new(0.9 * scaleUnit, 0),
					24,
					NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.62,
					Vector2.new(140, 140),
					nil,
					Enum.ParticleOrientation.VelocityParallel
				))
				windRingL = wL
				windRingR = wR
			end

			local rampA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.10, 0.45))
			local spinA = elapsed * 18.0
			local ringSize = Vector3.new(4.8 * scaleUnit * rampA, 0.24 * scaleUnit, 4.8 * scaleUnit * rampA)
			if windRingL and windRingL.Parent then
				windRingL.Size = ringSize
				windRingL.CFrame = CFrame.new(lHandPos) * CFrame.Angles(math.rad(68), spinA, math.rad(16))
				windRingL.Transparency = lerpNum(0.70, 0.26, rampA)
			end
			if windRingR and windRingR.Parent then
				windRingR.Size = ringSize
				windRingR.CFrame = CFrame.new(rHandPos) * CFrame.Angles(math.rad(-68), -spinA, math.rad(-16))
				windRingR.Transparency = lerpNum(0.70, 0.26, rampA)
			end
			if windLight then
				windLight.Brightness = 1.15 * rampA
			end
		elseif windSpawned and not windCleaned then
			windCleaned = true
			if windSparkL then
				windSparkL.Enabled = false
			end
			if windSparkR then
				windSparkR.Enabled = false
			end
			if windLight then
				windLight.Brightness = 0
			end
			if windRingL and windRingL.Parent then
				windRingL.Transparency = 1
			end
			if windRingR and windRingR.Parent then
				windRingR.Transparency = 1
			end
		end

		-- 0.98-1.75s: Blazing 4-plane Detail_Zoro_DashWindStreak ribbon + Ptc_SpeedLines blitz
		if elapsed >= 0.98 and elapsed <= 1.75 then
			if not blitzSpawned then
				blitzSpawned = true
				local backDir = -initRig.FlatFwd
				local safeUp = safeUpForDir(backDir, initRig.FlatRight)
				local sAnchor = VFXToolkit.MakeSafePart(
					folder,
					"ZoroSpeedLineAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.lookAt(rig.RootPos, rig.RootPos + backDir, safeUp) * CFrame.Angles(math.rad(-90), 0, 0),
					emeraldMain,
					Enum.Material.SmoothPlastic,
					1
				)
				speedLineEm = session.TrackEmitter(makeContinuousEmitter(
					sAnchor,
					"ZoroBlitzSpeedLines",
					VFXAssets.Textures.Ptc_SpeedLines,
					ColorSequence.new(emeraldMist, emeraldMain),
					NumberSequence.new(2.4 * scaleUnit, 0.4 * scaleUnit),
					44,
					NumberRange.new(28 * scaleUnit, 52 * scaleUnit),
					NumberRange.new(0.16, 0.28),
					0.64,
					Vector2.new(18, 18),
					nil,
					Enum.ParticleOrientation.VelocityParallel
				))

				local dashStart = initRig.RootPos + Vector3.new(0, 2.4 * scaleUnit, 0) - initRig.FlatFwd * (2.0 * scaleUnit)
				local dashEnd = targetGround + Vector3.new(0, 2.6 * scaleUnit, 0) + initRig.FlatFwd * (7.5 * scaleUnit)
				local dashVec = dashEnd - dashStart
				local dashDir = if dashVec.Magnitude > 0.05 then dashVec.Unit else initRig.FlatFwd
				local dashSide = if math.abs(dashDir:Dot(Vector3.yAxis)) > 0.98 then initRig.FlatRight else dashDir:Cross(Vector3.yAxis).Unit
				local dashUp = dashDir:Cross(dashSide).Unit

				local rStart = VFXToolkit.MakeSafePart(
					folder,
					"ZoroRibbonStart",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(dashStart),
					emeraldMain,
					Enum.Material.SmoothPlastic,
					1
				)
				local rEnd = VFXToolkit.MakeSafePart(
					folder,
					"ZoroRibbonEnd",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(dashEnd),
					emeraldMain,
					Enum.Material.SmoothPlastic,
					1
				)
				for _, deg in ipairs({ 0, 45, 90, 135 }) do
					local rad = math.rad(deg)
					local wDir = dashSide * math.cos(rad) + dashUp * math.sin(rad)
					local basis = CFrame.fromMatrix(Vector3.zero, dashDir, wDir)
					local rAtt0 = Instance.new("Attachment")
					rAtt0.CFrame = basis
					rAtt0.Parent = rStart
					local rAtt1 = Instance.new("Attachment")
					rAtt1.CFrame = basis
					rAtt1.Parent = rEnd

					local bm = session.TrackBeam(makeSafeBeam(
						rStart,
						"ZoroDashWindStreak_" .. tostring(deg),
						rAtt0,
						rAtt1,
						VFXAssets.Textures.Detail_Zoro_DashWindStreak,
						ColorSequence.new(emeraldMist, emeraldMain),
						6.5 * scaleUnit,
						6.5 * scaleUnit,
						0.82,
						NumberSequence.new(0.06),
						14 * scaleUnit,
						8.0,
						0,
						0,
						4.2
					))
					bm.FaceCamera = false
					bm.Segments = 4
					table.insert(dashBeams, bm)
				end
				blitzLight = session.TrackLight(makeSafePointLight(sAnchor, emeraldMain, 20 * scaleUnit, 1.35))

				speedLineAnchor = sAnchor
				ribbonStartAnchor = rStart
				ribbonEndAnchor = rEnd
			end

			local backDir = -initRig.FlatFwd
			local safeUp = safeUpForDir(backDir, initRig.FlatRight)
			if speedLineAnchor and speedLineAnchor.Parent then
				speedLineAnchor.CFrame = CFrame.lookAt(rig.RootPos, rig.RootPos + backDir, safeUp) * CFrame.Angles(math.rad(-90), 0, 0)
			end
			if speedLineEm then
				speedLineEm.Enabled = elapsed <= 1.42
			end
			local dashFade = VFXToolkit.SubProgress(elapsed, 1.45, 1.75)
			local dashAlpha = lerpNum(0.06, 1, dashFade)
			local dashWidth = 6.5 * scaleUnit * lerpNum(1.0, 0.35, dashFade)
			for _, bm in ipairs(dashBeams) do
				if bm.Parent then
					bm.Width0 = dashWidth
					bm.Width1 = dashWidth
					bm.Transparency = NumberSequence.new(dashAlpha)
				end
			end
			if blitzLight then
				blitzLight.Brightness = 1.35 * (1 - dashFade)
			end
		elseif blitzSpawned and not blitzCleaned then
			blitzCleaned = true
			if speedLineEm then
				speedLineEm.Enabled = false
			end
			for _, bm in ipairs(dashBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			if blitzLight then
				blitzLight.Brightness = 0
			end
		end

		-- 1.85-2.65s: Crisp Iai katana sheathe click flash (1.88s) -> Triple-Blade detonation
		if elapsed >= 1.88 and not didSheatheFlash then
			didSheatheFlash = true
			local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)
			local glintPos = torsoPos - rig.FlatRight * (0.9 * scaleUnit) + rig.FlatFwd * (0.8 * scaleUnit)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(glintPos, glintPos + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_Zoro_SheatheClickFlash,
				12 * scaleUnit,
				12 * scaleUnit,
				{
					Name = "ZoroSheatheClickFlashCard",
					Color = Color3.fromRGB(235, 255, 245),
					DeepRimColor = emeraldMain,
					Brightness = 4.4,
					StartScale = 1.0,
					EndScale = 1.67,
					SpinDegPerSec = 14,
					LifeSec = 0.55,
					StartTransparency = 0.01,
				}
			)
		end
		if elapsed >= 1.94 and not slash1Fired then
			slash1Fired = true
			spawnDelayedSlashDetonation(28, math.rad(-22))
		end
		if elapsed >= 2.06 and not slash2Fired then
			slash2Fired = true
			spawnDelayedSlashDetonation(-36, math.rad(24))
		end
		if elapsed >= 2.18 and not slash3Fired then
			slash3Fired = true
			spawnDelayedSlashDetonation(85, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(
					targetGround + Vector3.new(0, 8.5 * scaleUnit, 0),
					targetGround + Vector3.new(0, 8.5 * scaleUnit, 0) + initRig.FlatFwd,
					Vector3.yAxis
				),
				VFXAssets.Textures.Canon_ZoroThreeBladeCross,
				22 * scaleUnit,
				22 * scaleUnit,
				{
					Name = "ZoroThreeBladeCrossCard",
					CrossPlanes = true,
					Color = emeraldMain,
					DeepRimColor = emeraldDark,
					Brightness = 4.2,
					StartScale = 1.0,
					EndScale = 1.36,
					SpinDegPerSec = 18,
					LifeSec = 1.0,
					StartTransparency = 0.02,
				}
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.0 * scaleUnit, 0), emeraldMist, 2.2 * scaleUnit)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 15 * scaleUnit,
				PrimaryColor = emeraldMain,
				SecondaryColor = emeraldDark,
				LifeSec = 1.35,
				RockCount = 8,
				LightningCount = 0,
				PlumeHeight = 27 * scaleUnit,
			})
			VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 3.2 * scaleUnit, 0), VFXAssets.Textures.Canon_ZoroThreeBladeCross, 6, {
				Name = "ZoroThreeBladeCrossFinale",
				Color = ColorSequence.new(emeraldMist, emeraldMain),
				Size = NumberSequence.new(9.5 * scaleUnit, 15.0 * scaleUnit),
				Speed = NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
				Lifetime = NumberRange.new(0.28, 0.48),
				SpreadAngle = Vector2.new(140, 95),
				LightEmission = 0.80,
				Brightness = 4.0,
			})
		end

		-- 2.18-2.85s: Emerald Mesh_VortexTornado sword-wind burst over target
		if elapsed >= 2.18 and elapsed <= 2.85 then
			if not tornadoSpawned then
				tornadoSpawned = true
				local tMesh = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(6 * scaleUnit, 10 * scaleUnit, 6 * scaleUnit),
					CFrame.new(targetGround.X, targetGround.Y + 5 * scaleUnit, targetGround.Z),
					emeraldMain,
					Enum.Material.Neon,
					0.32
				)
				tornadoLight = session.TrackLight(makeSafePointLight(tMesh, emeraldMain, 24 * scaleUnit, 1.30))
				tornadoMesh = tMesh
			end

			tornadoSpin += dt * 16.0
			local tU = VFXToolkit.SubProgress(elapsed, 2.18, 2.85)
			local growA = easeOutCubic(VFXToolkit.SubProgress(tU, 0, 0.30))
			local fadeA = VFXToolkit.SubProgress(tU, 0.45, 1.0)
			local curW = lerpNum(6.5, 16.5, growA) * scaleUnit
			local curH = lerpNum(10.0, 22.0, growA) * scaleUnit
			if tornadoMesh and tornadoMesh.Parent then
				tornadoMesh.Size = Vector3.new(curW, curH, curW)
				tornadoMesh.CFrame = CFrame.new(targetGround.X, targetGround.Y + curH * 0.5, targetGround.Z)
					* CFrame.Angles(0, tornadoSpin, 0)
				tornadoMesh.Transparency = lerpNum(0.28, 1, fadeA)
			end
			if tornadoLight then
				tornadoLight.Brightness = 1.30 * (1 - fadeA)
			end
		elseif tornadoSpawned and not tornadoCleaned then
			tornadoCleaned = true
			if tornadoLight then
				tornadoLight.Brightness = 0
			end
			if tornadoMesh and tornadoMesh.Parent then
				tornadoMesh.Transparency = 1
			end
		end
	end)
end

-- ============================================================================
-- 4. OP_Zoro_Evo (King of Hell: Dragon Damnation, Duration = 3.60s)
-- ============================================================================
local ZORO_EVO_DURATION = 3.60

local ZORO_EVO_KFS: { PoseKeyframe } = {
	{
		-- 0.00-1.05s: Dark menacing stance, arms pulled wide back coiling Enma (Shoulders Z = ±78, X = -28, Waist Y = -38)
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0.25,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Waist = Vector3.new(-16, -38, 0),
			Neck = Vector3.new(14, 34, 0),
			LeftShoulder = Vector3.new(-28, -14, -78),
			RightShoulder = Vector3.new(-28, 14, 78),
			LeftElbow = Vector3.new(32, 0, 0),
			RightElbow = Vector3.new(32, 0, 0),
			LeftWrist = Vector3.new(-8, 0, -24),
			RightWrist = Vector3.new(-8, 0, 24),
			LeftHip = Vector3.new(30, 12, -12),
			RightHip = Vector3.new(-18, -12, 12),
			LeftKnee = Vector3.new(-38, 0, 0),
			RightKnee = Vector3.new(-28, 0, 0),
		}),
	},
	{
		Time = 1.05,
		HoverY = 0,
		LungeZ = 0.55,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.42, 0),
			Waist = Vector3.new(-18, -38, 0),
			Neck = Vector3.new(16, 36, 0),
			LeftShoulder = Vector3.new(-28, -18, -78),
			RightShoulder = Vector3.new(-28, 18, 78),
			LeftElbow = Vector3.new(38, 0, 0),
			RightElbow = Vector3.new(38, 0, 0),
			LeftWrist = Vector3.new(-12, 0, -26),
			RightWrist = Vector3.new(-12, 0, 26),
			LeftHip = Vector3.new(34, 12, -12),
			RightHip = Vector3.new(-20, -12, 12),
			LeftKnee = Vector3.new(-44, 0, 0),
			RightKnee = Vector3.new(-32, 0, 0),
		}),
	},
	{
		-- 1.05-1.65s: Aerial leap to HoverY = +4.2, LungeZ = -1.6 raising swords overhead
		Time = 1.65,
		HoverY = 4.2,
		LungeZ = -1.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Waist = Vector3.new(10, -34, 0),
			Neck = Vector3.new(-8, 28, 0),
			LeftShoulder = Vector3.new(142, -18, -22),
			RightShoulder = Vector3.new(142, 18, 22),
			LeftElbow = Vector3.new(44, 0, 0),
			RightElbow = Vector3.new(44, 0, 0),
			LeftWrist = Vector3.new(14, 0, -16),
			RightWrist = Vector3.new(14, 0, 16),
			LeftHip = Vector3.new(38, 8, -8),
			RightHip = Vector3.new(12, -8, 8),
			LeftKnee = Vector3.new(-58, 0, 0),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
	},
	{
		-- 1.65-2.25s: Ferocious diving slash (HoverY: +4.2 -> 0.2, LungeZ: -1.6 -> -4.8, Waist Y: -38 -> +48, Waist X = -26, Neck X = +20)
		Time = 1.98,
		HoverY = 1.8,
		LungeZ = -3.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.22, 0),
			Waist = Vector3.new(-26, 20, 0),
			Neck = Vector3.new(20, -16, 0),
			LeftShoulder = Vector3.new(54, 16, -68),
			RightShoulder = Vector3.new(50, -16, 68),
			LeftElbow = Vector3.new(22, 0, 0),
			RightElbow = Vector3.new(22, 0, 0),
			LeftWrist = Vector3.new(-24, 0, -24),
			RightWrist = Vector3.new(-24, 0, 24),
			LeftHip = Vector3.new(36, 10, -10),
			RightHip = Vector3.new(-22, -10, 10),
			LeftKnee = Vector3.new(-42, 0, 0),
			RightKnee = Vector3.new(-24, 0, 0),
		}),
	},
	{
		Time = 2.25,
		HoverY = 0.2,
		LungeZ = -4.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.44, 0),
			Waist = Vector3.new(-26, 48, 0),
			Neck = Vector3.new(20, -40, 0),
			LeftShoulder = Vector3.new(28, 22, -74),
			RightShoulder = Vector3.new(24, -22, 74),
			LeftElbow = Vector3.new(20, 0, 0),
			RightElbow = Vector3.new(20, 0, 0),
			LeftWrist = Vector3.new(-22, 0, -24),
			RightWrist = Vector3.new(-22, 0, 24),
			LeftHip = Vector3.new(44, 10, -12),
			RightHip = Vector3.new(-22, -10, 12),
			LeftKnee = Vector3.new(-48, 0, 0),
			RightKnee = Vector3.new(-32, 0, 0),
		}),
	},
	{
		-- 2.25-3.60s: King of Hell sword-shake stance -> neutral
		Time = 2.65,
		HoverY = 0,
		LungeZ = -4.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.22, 0),
			Waist = Vector3.new(-10, 24, 0),
			Neck = Vector3.new(8, -22, 0),
			LeftShoulder = Vector3.new(10, -12, -52),
			RightShoulder = Vector3.new(12, 12, 52),
			LeftElbow = Vector3.new(30, 0, 0),
			RightElbow = Vector3.new(30, 0, 0),
			LeftWrist = Vector3.new(-12, 0, -26),
			RightWrist = Vector3.new(-12, 0, 26),
			LeftHip = Vector3.new(24, 8, -8),
			RightHip = Vector3.new(-14, -8, 8),
			LeftKnee = Vector3.new(-28, 0, 0),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
	},
	{
		Time = 3.12,
		HoverY = 0,
		LungeZ = -1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(-4, 8, 0),
			Neck = Vector3.new(3, -8, 0),
			LeftShoulder = Vector3.new(4, -6, -24),
			RightShoulder = Vector3.new(4, 6, 24),
			LeftElbow = Vector3.new(20, 0, 0),
			RightElbow = Vector3.new(20, 0, 0),
			LeftHip = Vector3.new(8, 4, -4),
			RightHip = Vector3.new(-4, -4, 4),
			LeftKnee = Vector3.new(-10, 0, 0),
			RightKnee = Vector3.new(-8, 0, 0),
		}),
	},
	{
		Time = 3.60,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeZoroEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local scaleUnit = math.max(0.25, rigScale)
	local safeDur = math.max(0.1, dur)
	local pose, hoverY, lungeZ = evaluateScaledTimeline(ZORO_EVO_KFS, ZORO_EVO_DURATION, elapsed, safeDur, scaleUnit)
	local env = entryExitEnvelope(elapsed, safeDur)

	local t = math.clamp(elapsed, 0, safeDur) * (ZORO_EVO_DURATION / safeDur)
	-- Continuous 360-deg Root.Y spinning windup during aerial leap (1.05-1.65s) without shortest-path CFrame:Lerp collapse
	if t >= 1.05 and t <= 1.65 then
		local spinA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.05, 1.65))
		pose.Root = pose.Root * CFrame.Angles(0, math.rad(360 * spinA), 0)
	end

	if env > 0.001 then
		-- King of Hell sword-shake flick (2.42-2.80s) + living aura tension
		local shakeEnv = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.38, 2.48))
			* (1 - VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.74, 2.90)))
			* env
		local breath = math.sin(t * 4.8) * 1.2 * env
		addOsc(pose, "Waist", breath, 0, 0)
		addOsc(pose, "Neck", -breath * 0.7, 0, 0)
		if shakeEnv > 0.001 then
			local flick = math.sin(t * 32.0) * 14 * shakeEnv
			addOsc(pose, "LeftWrist", flick, 0, flick * 0.6)
			addOsc(pose, "RightWrist", flick, 0, -flick * 0.6)
			addOsc(pose, "LeftElbow", flick * 0.4, 0, 0)
			addOsc(pose, "RightElbow", flick * 0.4, 0, 0)
		end
	end

	return pose, hoverY, lungeZ
end

local function playZoroEvoVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Zoro_Evo_KingOfHellDragonDamnationVFX", ZORO_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 18 * scaleUnit, 48)

	local hellfireEmerald = Color3.fromRGB(8, 128, 48)
	local hellfireBright = Color3.fromRGB(22, 255, 95)
	local dragonEmerald = Color3.fromRGB(12, 210, 82)
	local pitchBlack = Color3.fromRGB(5, 5, 8)
	local hakiCrimson = Color3.fromRGB(240, 20, 42)

	-- Phase 1 (0.05-2.80s): Dual-layer vertical Detail_ZoroEvo_EnmaHellfireAura sheath + Haki arcs + Highlight
	local auraSpawned = false
	local auraCleaned = false
	local torsoAuraAnchor: Part? = nil
	local sheathBotAnchor: Part? = nil
	local sheathTopAnchor: Part? = nil
	local sheathOuterBeams: { Beam } = {}
	local sheathInnerBeams: { Beam } = {}
	local handFlameAnchorL: Part? = nil
	local handFlameAnchorR: Part? = nil
	local torsoHellfireEm: ParticleEmitter? = nil
	local handFlameEmL: ParticleEmitter? = nil
	local handFlameEmR: ParticleEmitter? = nil
	local blackFlashEm: ParticleEmitter? = nil
	local rigHL: Highlight? = nil
	local auraLight: PointLight? = nil
	local nextHakiArcClock = 0.14

	-- Phase 2 (1.15-2.45s): 4-plane Detail_ZoroEvo_DragonTornadoCoil column + Mesh_DragonHead + Canon_ZoroHellfireDragon dive card
	local tornadoColSpawned = false
	local tornadoColCleaned = false
	local tornadoColStartAnchor: Part? = nil
	local tornadoColEndAnchor: Part? = nil
	local tornadoColBeams: { Beam } = {}
	local didHellfireDiveCard = false
	local dragonSpawned = false
	local dragonCleaned = false
	local dragonHead: BasePart? = nil
	local dragonHL: Highlight? = nil
	local dragonLight: PointLight? = nil
	local dragonFlameEm: ParticleEmitter? = nil
	local dragonTailAnchor: Part? = nil
	local dragonHeadTrailAnchor: Part? = nil
	local dragonSpiralA: Beam? = nil
	local dragonSpiralB: Beam? = nil
	local dragonStartPos = initRig.RootPos + Vector3.new(0, 8.5 * scaleUnit, 0) - initRig.FlatFwd * (2.0 * scaleUnit)
	local dragonEndPos = targetGround + Vector3.new(0, 2.2 * scaleUnit, 0) + initRig.FlatFwd * (18.0 * scaleUnit)
	local dragonDiveVec = dragonEndPos - dragonStartPos
	local dragonDiveDir = if dragonDiveVec.Magnitude > 0.05 then dragonDiveVec.Unit else initRig.FlatFwd

	-- Phase 3 (2.25-3.25s impact): 38-stud Detail_ZoroEvo_GroundCleaveScars + 8 Haki pillars + crimson-emerald climax detonation
	local didDragonImpact = false

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scaleUnit)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)

		-- 0.05-2.80s: Enma King of Hell Ignition (dual-layer Detail_ZoroEvo_EnmaHellfireAura + Conqueror Haki arcs)
		if elapsed >= 0.05 and elapsed <= 2.80 then
			if not auraSpawned then
				auraSpawned = true
				local tAnc = VFXToolkit.MakeSafePart(
					folder,
					"ZoroHellfireTorso",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(torsoPos),
					hellfireEmerald,
					Enum.Material.SmoothPlastic,
					1
				)
				local sBot = VFXToolkit.MakeSafePart(
					folder,
					"ZoroEnmaSheathBot",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(torsoPos - Vector3.new(0, 3.0 * scaleUnit, 0)),
					hellfireEmerald,
					Enum.Material.SmoothPlastic,
					1
				)
				local sTop = VFXToolkit.MakeSafePart(
					folder,
					"ZoroEnmaSheathTop",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(torsoPos + Vector3.new(0, 4.8 * scaleUnit, 0)),
					hellfireBright,
					Enum.Material.SmoothPlastic,
					1
				)
				local outerObsidian = Color3.fromRGB(8, 48, 22)
				for _, deg in ipairs({ 0, 90 }) do
					local rad = math.rad(deg)
					local wDir = Vector3.new(math.cos(rad), 0, math.sin(rad))
					local basis = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, wDir)

					local oa0 = Instance.new("Attachment")
					oa0.CFrame = basis
					oa0.Parent = sBot
					local oa1 = Instance.new("Attachment")
					oa1.CFrame = basis
					oa1.Parent = sTop
					local outerBm = session.TrackBeam(makeSafeBeam(
						sBot,
						"EnmaOuterAuraSheath_" .. tostring(deg),
						oa0,
						oa1,
						VFXAssets.Textures.Detail_ZoroEvo_EnmaHellfireAura,
						ColorSequence.new(outerObsidian, outerObsidian:Lerp(hellfireEmerald, 0.45)),
						6.2 * scaleUnit,
						5.4 * scaleUnit,
						0.25,
						NumberSequence.new(0.18),
						7.8 * scaleUnit,
						3.4,
						0,
						0,
						2.6
					))
					outerBm.FaceCamera = false
					outerBm.LightEmission = 0.25
					outerBm.Segments = 4
					table.insert(sheathOuterBeams, outerBm)

					local ia0 = Instance.new("Attachment")
					ia0.CFrame = basis
					ia0.Parent = sBot
					local ia1 = Instance.new("Attachment")
					ia1.CFrame = basis
					ia1.Parent = sTop
					local innerBm = session.TrackBeam(makeSafeBeam(
						sBot,
						"EnmaInnerAuraSheath_" .. tostring(deg),
						ia0,
						ia1,
						VFXAssets.Textures.Detail_ZoroEvo_EnmaHellfireAura,
						ColorSequence.new(hellfireBright, dragonEmerald),
						4.6 * scaleUnit,
						3.8 * scaleUnit,
						0.82,
						NumberSequence.new(0.06),
						7.8 * scaleUnit,
						4.8,
						0,
						0,
						4.2
					))
					innerBm.FaceCamera = false
					innerBm.Segments = 4
					table.insert(sheathInnerBeams, innerBm)
				end
				sheathBotAnchor = sBot
				sheathTopAnchor = sTop
				local hL = VFXToolkit.MakeSafePart(
					folder,
					"ZoroHellfireHandL",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(lHandPos),
					hellfireBright,
					Enum.Material.SmoothPlastic,
					1
				)
				local hR = VFXToolkit.MakeSafePart(
					folder,
					"ZoroHellfireHandR",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rHandPos),
					hellfireBright,
					Enum.Material.SmoothPlastic,
					1
				)

				torsoHellfireEm = session.TrackEmitter(makeContinuousEmitter(
					tAnc,
					"ZoroCursedAuraFlame",
					VFXAssets.Textures.Ptc_CursedAuraFlame,
					ColorSequence.new(hellfireEmerald, hellfireBright),
					NumberSequence.new(2.4 * scaleUnit, 0.4 * scaleUnit),
					28,
					NumberRange.new(4 * scaleUnit, 11 * scaleUnit),
					NumberRange.new(0.24, 0.46),
					0.78,
					Vector2.new(95, 95),
					Vector3.new(0, 8 * scaleUnit, 0),
					nil,
					nil,
					3.8
				))
				handFlameEmL = session.TrackEmitter(makeContinuousEmitter(
					hL,
					"ZoroEnmaFlameL",
					VFXAssets.Textures.Ptc_CursedAuraFlame,
					ColorSequence.new(hellfireEmerald, hellfireBright),
					NumberSequence.new(1.65 * scaleUnit, 0.2 * scaleUnit),
					26,
					NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
					NumberRange.new(0.18, 0.34),
					0.80,
					Vector2.new(120, 120),
					Vector3.new(0, 6 * scaleUnit, 0),
					nil,
					nil,
					4.0
				))
				handFlameEmR = session.TrackEmitter(makeContinuousEmitter(
					hR,
					"ZoroEnmaFlameR",
					VFXAssets.Textures.Ptc_CursedAuraFlame,
					ColorSequence.new(hellfireEmerald, hellfireBright),
					NumberSequence.new(1.65 * scaleUnit, 0.2 * scaleUnit),
					26,
					NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
					NumberRange.new(0.18, 0.34),
					0.80,
					Vector2.new(120, 120),
					Vector3.new(0, 6 * scaleUnit, 0),
					nil,
					nil,
					4.0
				))
				-- Ptc_BlackFlashBolt: LightEmission = 0.34, Color = Color3.new(1, 1, 1)
				blackFlashEm = session.TrackEmitter(makeContinuousEmitter(
					tAnc,
					"ZoroConquerorFlashBolts",
					VFXAssets.Textures.Ptc_BlackFlashBolt,
					ColorSequence.new(Color3.new(1, 1, 1)),
					NumberSequence.new(2.6 * scaleUnit, 0.5 * scaleUnit),
					12,
					NumberRange.new(12 * scaleUnit, 24 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.34,
					Vector2.new(180, 180)
				))
				blackFlashEm.LightEmission = 0.34

				auraLight = session.TrackLight(makeSafePointLight(tAnc, hellfireEmerald, 22 * scaleUnit, 1.35))
				local unitModel: Model? = ctx.UnitModel
				if unitModel and unitModel.Parent then
					rigHL = session.TrackHighlight(makeSafeHighlight(unitModel, hellfireEmerald, 0.88, hellfireBright, 0.22))
				end

				torsoAuraAnchor = tAnc
				handFlameAnchorL = hL
				handFlameAnchorR = hR
			end

			if torsoAuraAnchor and torsoAuraAnchor.Parent then
				torsoAuraAnchor.CFrame = CFrame.new(torsoPos)
			end
			if handFlameAnchorL and handFlameAnchorL.Parent then
				handFlameAnchorL.CFrame = CFrame.new(lHandPos)
			end
			if handFlameAnchorR and handFlameAnchorR.Parent then
				handFlameAnchorR.CFrame = CFrame.new(rHandPos)
			end
			if sheathBotAnchor and sheathBotAnchor.Parent then
				sheathBotAnchor.CFrame = CFrame.new(torsoPos - Vector3.new(0, 3.0 * scaleUnit, 0))
			end
			if sheathTopAnchor and sheathTopAnchor.Parent then
				sheathTopAnchor.CFrame = CFrame.new(torsoPos + Vector3.new(0, 4.8 * scaleUnit, 0))
			end
			local sheathFade = VFXToolkit.SubProgress(elapsed, 1.15, 1.65)
			local outerTrans = lerpNum(0.18, 1, sheathFade)
			local innerTrans = lerpNum(0.06, 1, sheathFade)
			for _, bm in ipairs(sheathOuterBeams) do
				if bm.Parent then
					bm.Transparency = NumberSequence.new(outerTrans)
					bm.Enabled = elapsed <= 1.70
				end
			end
			for _, bm in ipairs(sheathInnerBeams) do
				if bm.Parent then
					bm.Transparency = NumberSequence.new(innerTrans)
					bm.Enabled = elapsed <= 1.70
				end
			end
			local activeFlame = elapsed <= 2.48
			if torsoHellfireEm then
				torsoHellfireEm.Enabled = activeFlame
			end
			if handFlameEmL then
				handFlameEmL.Enabled = activeFlame
			end
			if handFlameEmR then
				handFlameEmR.Enabled = activeFlame
			end
			if blackFlashEm then
				blackFlashEm.Enabled = elapsed <= 2.25
			end
			if rigHL and rigHL.Parent then
				local hlFade = VFXToolkit.SubProgress(elapsed, 2.35, 2.78)
				rigHL.FillTransparency = lerpNum(0.88, 1, hlFade)
				rigHL.OutlineTransparency = lerpNum(0.22, 1, hlFade)
				if hlFade >= 1 then
					rigHL:Destroy()
					rigHL = nil
				end
			end
			if auraLight then
				local fadeA = VFXToolkit.SubProgress(elapsed, 2.35, 2.80)
				auraLight.Brightness = 1.35 * (1 - fadeA)
			end

			if elapsed >= nextHakiArcClock and elapsed <= 2.35 then
				nextHakiArcClock = elapsed + 0.16
				local ang = math.random() * math.pi * 2
				local rad = (5.0 + math.random() * 6.0) * scaleUnit
				local arcEnd = rig.RootPos + Vector3.new(math.cos(ang) * rad, (math.random() - 0.3) * 4.5 * scaleUnit, math.sin(ang) * rad)
				spawnConquerorHakiArcs(folder, torsoPos, arcEnd, hakiCrimson, 2, 1.05 * scaleUnit, 1.75 * scaleUnit, 0.16)
			end
		elseif auraSpawned and not auraCleaned then
			auraCleaned = true
			if torsoHellfireEm then
				torsoHellfireEm.Enabled = false
			end
			if handFlameEmL then
				handFlameEmL.Enabled = false
			end
			if handFlameEmR then
				handFlameEmR.Enabled = false
			end
			if blackFlashEm then
				blackFlashEm.Enabled = false
			end
			if auraLight then
				auraLight.Brightness = 0
			end
			if rigHL and rigHL.Parent then
				rigHL:Destroy()
				rigHL = nil
			end
			for _, bm in ipairs(sheathOuterBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			for _, bm in ipairs(sheathInnerBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
		end

		-- 1.15-2.45s: 4-plane Detail_ZoroEvo_DragonTornadoCoil dive column + Canon_ZoroHellfireDragon plunge card
		if elapsed >= 1.15 and elapsed <= 2.45 then
			if not tornadoColSpawned then
				tornadoColSpawned = true
				local colSide = if math.abs(dragonDiveDir:Dot(Vector3.yAxis)) > 0.98 then initRig.FlatRight else dragonDiveDir:Cross(Vector3.yAxis).Unit
				local colPerp = dragonDiveDir:Cross(colSide).Unit
				local cStart = VFXToolkit.MakeSafePart(
					folder,
					"ZoroDragonTornadoStart",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(dragonStartPos),
					hellfireBright,
					Enum.Material.SmoothPlastic,
					1
				)
				local cEnd = VFXToolkit.MakeSafePart(
					folder,
					"ZoroDragonTornadoEnd",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(targetGround + Vector3.new(0, 1.0 * scaleUnit, 0)),
					dragonEmerald,
					Enum.Material.SmoothPlastic,
					1
				)
				for _, deg in ipairs({ 0, 45, 90, 135 }) do
					local rad = math.rad(deg)
					local wDir = colSide * math.cos(rad) + colPerp * math.sin(rad)
					local basis = CFrame.fromMatrix(Vector3.zero, dragonDiveDir, wDir)
					local ca0 = Instance.new("Attachment")
					ca0.CFrame = basis
					ca0.Parent = cStart
					local ca1 = Instance.new("Attachment")
					ca1.CFrame = basis
					ca1.Parent = cEnd
					local tBeam = session.TrackBeam(makeSafeBeam(
						cStart,
						"ZoroDragonTornadoCoil_" .. tostring(deg),
						ca0,
						ca1,
						VFXAssets.Textures.Detail_ZoroEvo_DragonTornadoCoil,
						ColorSequence.new(hellfireBright, dragonEmerald),
						9.5 * scaleUnit,
						11.5 * scaleUnit,
						0.82,
						NumberSequence.new(0.06),
						16 * scaleUnit,
						7.5,
						0,
						0,
						4.2
					))
					tBeam.FaceCamera = false
					tBeam.Segments = 4
					table.insert(tornadoColBeams, tBeam)
				end
				tornadoColStartAnchor = cStart
				tornadoColEndAnchor = cEnd
			end

			if elapsed >= 1.72 and not didHellfireDiveCard then
				didHellfireDiveCard = true
				local diveCardStart = dragonStartPos:Lerp(targetGround + Vector3.new(0, 11 * scaleUnit, 0), 0.35)
				local diveCardEnd = targetGround + Vector3.new(0, 10.5 * scaleUnit, 0)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(diveCardStart, diveCardStart + initRig.FlatFwd, Vector3.yAxis),
					VFXAssets.Textures.Canon_ZoroHellfireDragon,
					22 * scaleUnit,
					22 * scaleUnit,
					{
						Name = "ZoroHellfireDragonPlungeCard",
						CrossPlanes = true,
						Color = hellfireBright,
						DeepRimColor = Color3.fromRGB(165, 12, 28),
						Brightness = 4.2,
						StartScale = 0.85,
						EndScale = 1.15,
						TravelOffset = diveCardEnd - diveCardStart,
						LifeSec = 1.05,
						StartTransparency = 0.02,
					}
				)
			end

			local coilGrow = easeOutCubic(VFXToolkit.SubProgress(elapsed, 1.15, 1.55))
			local coilFade = VFXToolkit.SubProgress(elapsed, 2.22, 2.45)
			local coilAlpha = lerpNum(lerpNum(0.75, 0.06, coilGrow), 1, coilFade)
			for _, tBeam in ipairs(tornadoColBeams) do
				if tBeam.Parent then
					tBeam.Transparency = NumberSequence.new(coilAlpha)
				end
			end
			if tornadoColStartAnchor and tornadoColStartAnchor.Parent then
				tornadoColStartAnchor.CFrame = CFrame.new(dragonStartPos)
			end
			if tornadoColEndAnchor and tornadoColEndAnchor.Parent then
				tornadoColEndAnchor.CFrame = CFrame.new(targetGround + Vector3.new(0, 1.0 * scaleUnit, 0))
			end
		elseif tornadoColSpawned and not tornadoColCleaned then
			tornadoColCleaned = true
			for _, tBeam in ipairs(tornadoColBeams) do
				if tBeam.Parent then
					tBeam.Enabled = false
				end
			end
		end

		-- 1.45-2.45s: Roaring sculpted SmoothPlastic emerald Mesh_DragonHead (+Z snout inverted 180 deg along dive dir) + Beam_EnergySpiral trail
		if elapsed >= 1.45 and elapsed <= 2.45 then
			if not dragonSpawned then
				dragonSpawned = true
				local dSafeUp = safeUpForDir(dragonDiveDir, initRig.FlatFwd)
				local dHead = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_DragonHead",
					Vector3.new(10.5 * scaleUnit, 14.5 * scaleUnit, 13.0 * scaleUnit),
					CFrame.lookAt(dragonStartPos, dragonStartPos + dragonDiveDir, dSafeUp) * CFrame.Angles(0, math.pi, 0),
					Color3.fromRGB(28, 225, 115),
					Enum.Material.SmoothPlastic,
					0.04
				)
				dragonHL = session.TrackHighlight(makeSafeHighlight(
					dHead,
					Color3.fromRGB(16, 185, 85),
					0.88,
					Color3.fromRGB(220, 255, 230),
					0.06
				))
				dragonLight = session.TrackLight(makeSafePointLight(dHead, dragonEmerald, 32 * scaleUnit, 1.55))
				dragonFlameEm = session.TrackEmitter(makeContinuousEmitter(
					dHead,
					"DragonHellfireTrail",
					VFXAssets.Textures.Canon_DragonScaleFlame,
					ColorSequence.new(hellfireEmerald, hellfireBright),
					NumberSequence.new(4.2 * scaleUnit, 0.8 * scaleUnit),
					38,
					NumberRange.new(6 * scaleUnit, 16 * scaleUnit),
					NumberRange.new(0.24, 0.45),
					0.80,
					Vector2.new(65, 65),
					nil,
					nil,
					nil,
					4.2
				))

				local headAnchor = VFXToolkit.MakeSafePart(
					folder,
					"DragonTrailHead",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.lookAt(dragonStartPos, dragonStartPos + dragonDiveDir, dSafeUp),
					dragonEmerald,
					Enum.Material.SmoothPlastic,
					1
				)
				local tailAnchor = VFXToolkit.MakeSafePart(
					folder,
					"DragonTrailTail",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.lookAt(dragonStartPos - dragonDiveDir * (6 * scaleUnit), dragonStartPos, dSafeUp),
					dragonEmerald,
					Enum.Material.SmoothPlastic,
					1
				)
				local hAtt0 = Instance.new("Attachment")
				hAtt0.Parent = headAnchor
				local tAtt0 = Instance.new("Attachment")
				tAtt0.Parent = tailAnchor
				local hAtt1 = Instance.new("Attachment")
				hAtt1.CFrame = CFrame.Angles(0, 0, math.pi * 0.5)
				hAtt1.Parent = headAnchor
				local tAtt1 = Instance.new("Attachment")
				tAtt1.CFrame = CFrame.Angles(0, 0, math.pi * 0.5)
				tAtt1.Parent = tailAnchor

				dragonSpiralA = session.TrackBeam(makeSafeBeam(
					headAnchor,
					"DragonSpiralBodyA",
					hAtt0,
					tAtt0,
					VFXAssets.Textures.Beam_EnergySpiral,
					ColorSequence.new(dragonEmerald, hakiCrimson),
					7.2 * scaleUnit,
					4.5 * scaleUnit,
					0.80,
					NumberSequence.new(0.12),
					14 * scaleUnit,
					4.8,
					4.2 * scaleUnit,
					-4.2 * scaleUnit,
					4.0
				))
				dragonSpiralB = session.TrackBeam(makeSafeBeam(
					headAnchor,
					"DragonSpiralBodyB",
					hAtt1,
					tAtt1,
					VFXAssets.Textures.Beam_EnergySpiral,
					ColorSequence.new(hellfireEmerald, dragonEmerald),
					6.0 * scaleUnit,
					3.8 * scaleUnit,
					0.80,
					NumberSequence.new(0.14),
					14 * scaleUnit,
					-5.2,
					-4.2 * scaleUnit,
					4.2 * scaleUnit,
					4.0
				))

				dragonHead = dHead
				dragonHeadTrailAnchor = headAnchor
				dragonTailAnchor = tailAnchor
			end

			local flyU = VFXToolkit.SubProgress(elapsed, 1.45, 2.45)
			local moveA = easeOutCubic(VFXToolkit.SubProgress(flyU, 0, 0.78))
			local fadeA = VFXToolkit.SubProgress(flyU, 0.62, 1.0)
			local curDragonPos = dragonStartPos:Lerp(dragonEndPos, moveA)
			local dSafeUp = safeUpForDir(dragonDiveDir, initRig.FlatFwd)
			local dragonCF = CFrame.lookAt(curDragonPos, curDragonPos + dragonDiveDir, dSafeUp) * CFrame.Angles(0, math.pi, 0)
			local growS = lerpNum(0.65, 1.15, easeOutCubic(VFXToolkit.SubProgress(flyU, 0, 0.25)))

			if dragonHead and dragonHead.Parent then
				dragonHead.Size = Vector3.new(10.5 * scaleUnit * growS, 14.5 * scaleUnit * growS, 13.0 * scaleUnit * growS)
				dragonHead.CFrame = dragonCF
				dragonHead.Transparency = lerpNum(0.04, 1, fadeA)
			end
			if dragonHL and dragonHL.Parent then
				local hlFade = VFXToolkit.SubProgress(flyU, 0.56, 0.94)
				dragonHL.FillTransparency = lerpNum(0.88, 1, hlFade)
				dragonHL.OutlineTransparency = lerpNum(0.06, 1, hlFade)
				if hlFade >= 1 then
					dragonHL:Destroy()
					dragonHL = nil
				end
			end
			if dragonLight then
				dragonLight.Brightness = 1.55 * (1 - fadeA)
			end
			if dragonFlameEm then
				dragonFlameEm.Enabled = flyU < 0.72
			end

			local neckPos = curDragonPos - dragonDiveDir * (6.5 * scaleUnit)
			local distTravelled = (curDragonPos - dragonStartPos).Magnitude
			local trailDist = math.max(2.5 * scaleUnit, distTravelled * 0.65)
			local tailPos = neckPos - dragonDiveDir * trailDist
			if dragonHeadTrailAnchor and dragonHeadTrailAnchor.Parent then
				dragonHeadTrailAnchor.CFrame = CFrame.lookAt(neckPos, neckPos + dragonDiveDir, dSafeUp) * CFrame.Angles(0, 0, elapsed * 5.0)
			end
			if dragonTailAnchor and dragonTailAnchor.Parent then
				dragonTailAnchor.CFrame = CFrame.lookAt(tailPos, tailPos + dragonDiveDir, dSafeUp) * CFrame.Angles(0, 0, -elapsed * 5.0)
			end
			local bodyWave = math.sin(elapsed * 14) * (4.4 * scaleUnit)
			if dragonSpiralA and dragonSpiralA.Parent then
				dragonSpiralA.CurveSize0 = bodyWave
				dragonSpiralA.CurveSize1 = -bodyWave
				dragonSpiralA.Enabled = flyU < 0.80
			end
			if dragonSpiralB and dragonSpiralB.Parent then
				dragonSpiralB.CurveSize0 = -bodyWave
				dragonSpiralB.CurveSize1 = bodyWave
				dragonSpiralB.Enabled = flyU < 0.80
			end
		elseif dragonSpawned and not dragonCleaned then
			dragonCleaned = true
			if dragonFlameEm then
				dragonFlameEm.Enabled = false
			end
			if dragonSpiralA then
				dragonSpiralA.Enabled = false
			end
			if dragonSpiralB then
				dragonSpiralB.Enabled = false
			end
			if dragonLight then
				dragonLight.Brightness = 0
			end
			if dragonHead and dragonHead.Parent then
				dragonHead.Transparency = 1
			end
			if dragonHL and dragonHL.Parent then
				dragonHL:Destroy()
				dragonHL = nil
			end
		end

		-- 2.25-3.25s: 38-stud Detail_ZoroEvo_GroundCleaveScars + 8 Haki lightning pillars + crimson-emerald detonation
		if elapsed >= 2.25 and not didDragonImpact then
			didDragonImpact = true
			local slashDir = Vector3.new(dragonDiveDir.X, 0, dragonDiveDir.Z)
			if slashDir.Magnitude < 0.05 then
				slashDir = initRig.FlatFwd
			else
				slashDir = slashDir.Unit
			end
			local slashSide = Vector3.new(-slashDir.Z, 0, slashDir.X)
			local slashOrigin = targetGround + Vector3.new(0, 3.2 * scaleUnit, 0) - slashDir * (10 * scaleUnit)
			local plateYawDeg = math.deg(math.atan2(-slashDir.X, -slashDir.Z))

			-- Massive 38-stud self-lit ground cleave scar aligned along Zoro's dive axis
			VFXToolkit.SpawnDecalPlate(
				folder,
				"ZoroDragonCleaveScarPlate",
				VFXAssets.Textures.Detail_ZoroEvo_GroundCleaveScars,
				targetGround + Vector3.new(0, 0.07, 0),
				38 * scaleUnit,
				hellfireBright,
				0.04,
				1.65,
				plateYawDeg
			)

			VFXToolkit.SpawnSlashWave3D(folder, slashOrigin, slashDir, {
				WideWave = true,
				WithSpaceTear = true,
				Color = hellfireEmerald,
				RimColor = pitchBlack:Lerp(hellfireBright, 0.52),
				Width = 22 * scaleUnit,
				Range = 30 * scaleUnit,
				RollDeg = -18,
				TravelSec = 0.45,
				TextureId = VFXAssets.Textures.Beam_SlashRibbon,
			})
			VFXToolkit.SpawnSlashWave3D(folder, slashOrigin, slashDir, {
				WideWave = true,
				WithSpaceTear = false,
				Color = pitchBlack:Lerp(dragonEmerald, 0.35),
				RimColor = hakiCrimson,
				Width = 18 * scaleUnit,
				Range = 28 * scaleUnit,
				RollDeg = 16,
				TravelSec = 0.42,
				TextureId = VFXAssets.Textures.Beam_SlashRibbon,
			})

			-- 32-stud tiled Ground_LinearTrench fissure
			local trenchStart = targetGround - slashDir * (12 * scaleUnit)
			for idx = 0, 5 do
				local stepDist = (2.6 + idx * 5.3) * scaleUnit
				local tileXZ = trenchStart + slashDir * stepDist
				local tileFloorY = resolveFloor(ctx, tileXZ)
				VFXToolkit.SpawnDecalPlate(
					folder,
					"DragonDamnationTrench_" .. tostring(idx + 1),
					VFXAssets.Textures.Ground_LinearTrench,
					Vector3.new(tileXZ.X, tileFloorY + 0.05, tileXZ.Z),
					8.2 * scaleUnit,
					if idx % 2 == 0 then hellfireEmerald else hellfireBright,
					0.10,
					1.45,
					plateYawDeg
				)
			end

			-- 8 crimson-black & emerald Conqueror Haki lightning pillars erupting along the 38-stud scar
			for colIdx = 1, 8 do
				local u = (colIdx - 1) / 7
				local alongDist = lerpNum(-15.5, 15.5, u) * scaleUnit
				local sideJitter = ((colIdx % 2 == 0 and 1 or -1) * 1.8) * scaleUnit
				local colXZ = targetGround + slashDir * alongDist + slashSide * sideJitter
				local colY = resolveFloor(ctx, colXZ)
				local colBase = Vector3.new(colXZ.X, colY + 0.2 * scaleUnit, colXZ.Z)
				local pillarH = (20 + (colIdx % 3) * 4) * scaleUnit
				local colTop = Vector3.new(colXZ.X, colY + pillarH, colXZ.Z)
				local rimCol = if colIdx % 2 == 0 then hakiCrimson else hellfireBright
				spawnConquerorHakiArcs(folder, colBase, colTop, rimCol, 3, 1.95 * scaleUnit, 2.3 * scaleUnit, 0.56)

				VFXToolkit.EmitSpriteBurst(folder, colBase + Vector3.new(0, 1.5 * scaleUnit, 0), VFXAssets.Textures.Ptc_BlackFlashBolt, 4, {
					Name = "DragonHakiBlackFlash_" .. tostring(colIdx),
					Color = Color3.new(1, 1, 1),
					Size = NumberSequence.new(3.8 * scaleUnit, 0.4 * scaleUnit),
					Speed = NumberRange.new(14 * scaleUnit, 30 * scaleUnit),
					Lifetime = NumberRange.new(0.22, 0.40),
					SpreadAngle = Vector2.new(150, 150),
					LightEmission = 0.34,
				})
			end

			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.6 * scaleUnit, 0), hellfireBright, 2.6 * scaleUnit)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 19 * scaleUnit,
				PrimaryColor = hellfireBright,
				SecondaryColor = Color3.fromRGB(165, 12, 28),
				LifeSec = 1.45,
				RockCount = 10,
				LightningCount = 6,
				PlumeHeight = 36 * scaleUnit,
			})
			VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 4.2 * scaleUnit, 0), VFXAssets.Textures.Canon_ZoroHellfireDragon, 6, {
				Name = "DragonDamnationHellfireCanon",
				Color = ColorSequence.new(hellfireEmerald, dragonEmerald),
				Size = NumberSequence.new(10.5 * scaleUnit, 17.0 * scaleUnit),
				Speed = NumberRange.new(3 * scaleUnit, 10 * scaleUnit),
				Lifetime = NumberRange.new(0.30, 0.52),
				SpreadAngle = Vector2.new(135, 75),
				LightEmission = 0.80,
				Brightness = 4.2,
			})
			VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 3.0 * scaleUnit, 0), VFXAssets.Textures.Canon_DragonScaleFlame, 6, {
				Name = "DragonDamnationScaleCanon",
				Color = ColorSequence.new(dragonEmerald, hellfireBright),
				Size = NumberSequence.new(8.2 * scaleUnit, 13.5 * scaleUnit),
				Speed = NumberRange.new(6 * scaleUnit, 16 * scaleUnit),
				Lifetime = NumberRange.new(0.28, 0.48),
				SpreadAngle = Vector2.new(145, 75),
				LightEmission = 0.80,
				Brightness = 4.2,
			})
		end
	end)
end

-- ============================================================================
-- Exported One Piece Wave 2A Skill Specs
-- ============================================================================
local OP_Wave2A: { SkillModuleSpec } = {
	{
		UnitId = "OP_Law",
		Duration = LAW_ROBIN_DURATION,
		ComputePose = computeLawRobinPose,
		PlayVFX = playLawRobinVFX,
	},
	{
		UnitId = "OP_Law_Evo",
		Duration = LAW_EVO_DURATION,
		ComputePose = computeLawEvoPose,
		PlayVFX = playLawEvoVFX,
	},
	{
		UnitId = "OP_Zoro",
		Duration = ZORO_DURATION,
		ComputePose = computeZoroPose,
		PlayVFX = playZoroVFX,
	},
	{
		UnitId = "OP_Zoro_Evo",
		Duration = ZORO_EVO_DURATION,
		ComputePose = computeZoroEvoPose,
		PlayVFX = playZoroEvoVFX,
	},
}

return OP_Wave2A
