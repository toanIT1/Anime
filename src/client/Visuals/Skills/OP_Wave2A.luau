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

-- Note on LungeZ sign convention: WorldAndVFXController negates ComputePose's
-- recoilZ and applies CFrame.new(0, 0, -lungeOffsetZ) = CFrame.new(0, 0, +recoilZ).
-- Negative LungeZ (-14) surges Zoro +14 * scaleUnit studs forward along LookVector.
local ZORO_KFS: { PoseKeyframe } = {
	{
		-- Beat 1 (0.00-0.90s): Low Santoryu crouch + level head aiming mouth katana ahead
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.55, 0),
			Root = Vector3.new(-24, 0, 0),
			Waist = Vector3.new(-18, 0, 0),
			Neck = Vector3.new(28, 0, 0),
			LeftShoulder = Vector3.new(38, -22, -34),
			RightShoulder = Vector3.new(38, 22, 34),
			LeftElbow = Vector3.new(46, 0, 0),
			RightElbow = Vector3.new(46, 0, 0),
			LeftWrist = Vector3.new(0, 0, -22),
			RightWrist = Vector3.new(0, 0, 22),
			LeftHip = Vector3.new(58, 0, -10),
			LeftKnee = Vector3.new(-72, 0, 0),
			RightHip = Vector3.new(-32, 0, 10),
			RightKnee = Vector3.new(-54, 0, 0),
			LeftAnkle = Vector3.new(18, 0, 0),
			RightAnkle = Vector3.new(22, 0, 0),
		}),
	},
	{
		-- End of dual blade-spin coil at 0.90s (compression tension right before launch)
		Time = 0.90,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.55, 0),
			Root = Vector3.new(-24, 0, 0),
			Waist = Vector3.new(-18, 0, 0),
			Neck = Vector3.new(28, 0, 0),
			LeftShoulder = Vector3.new(34, -26, -40),
			RightShoulder = Vector3.new(34, 26, 40),
			LeftElbow = Vector3.new(50, 0, 0),
			RightElbow = Vector3.new(50, 0, 0),
			LeftWrist = Vector3.new(0, 0, -24),
			RightWrist = Vector3.new(0, 0, 24),
			LeftHip = Vector3.new(58, 0, -10),
			LeftKnee = Vector3.new(-72, 0, 0),
			RightHip = Vector3.new(-32, 0, 10),
			RightKnee = Vector3.new(-54, 0, 0),
			LeftAnkle = Vector3.new(18, 0, 0),
			RightAnkle = Vector3.new(22, 0, 0),
		}),
	},
	{
		-- Beat 2 (0.90-1.55s): Horizontal Blitz Lunge (arms swept wide like Ep. 1062)
		Time = 1.15,
		HoverY = 0.18,
		LungeZ = -6.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0.15, 0),
			Root = Vector3.new(-38, 0, 0),
			Waist = Vector3.new(-24, 0, 0),
			Neck = Vector3.new(38, 0, 0),
			LeftShoulder = Vector3.new(12, -26, -78),
			RightShoulder = Vector3.new(12, 26, 78),
			LeftElbow = Vector3.new(18, 0, 0),
			RightElbow = Vector3.new(18, 0, 0),
			LeftWrist = Vector3.new(-8, 0, -24),
			RightWrist = Vector3.new(-8, 0, 24),
			LeftHip = Vector3.new(44, 0, -10),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightHip = Vector3.new(-42, 0, 10),
			RightKnee = Vector3.new(-34, 0, 0),
		}),
	},
	{
		-- Peak of horizontal blitz surge arriving across targetGround (+14 * scaleUnit forward)
		Time = 1.55,
		HoverY = 0.08,
		LungeZ = -14.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0.15, 0),
			Root = Vector3.new(-38, 0, 0),
			Waist = Vector3.new(-24, 0, 0),
			Neck = Vector3.new(38, 0, 0),
			LeftShoulder = Vector3.new(12, -26, -78),
			RightShoulder = Vector3.new(12, 26, 78),
			LeftElbow = Vector3.new(18, 0, 0),
			RightElbow = Vector3.new(18, 0, 0),
			LeftWrist = Vector3.new(-10, 0, -26),
			RightWrist = Vector3.new(-10, 0, 26),
			LeftHip = Vector3.new(48, 0, -10),
			LeftKnee = Vector3.new(-58, 0, 0),
			RightHip = Vector3.new(-38, 0, 10),
			RightKnee = Vector3.new(-42, 0, 0),
		}),
	},
	{
		-- Beat 3 (1.55-2.35s): Cross-Cleave snap across chest & dead-stop Iai crouch hold
		Time = 1.66,
		HoverY = 0,
		LungeZ = -14.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.42, 0),
			Root = Vector3.new(-16, 12, 0),
			Waist = Vector3.new(-12, 34, 0),
			Neck = Vector3.new(16, -28, 0),
			LeftShoulder = Vector3.new(75, 42, -28),
			RightShoulder = Vector3.new(75, -42, 28),
			LeftElbow = Vector3.new(58, 0, 0),
			RightElbow = Vector3.new(58, 0, 0),
			LeftWrist = Vector3.new(-14, 0, -18),
			RightWrist = Vector3.new(-14, 0, 18),
			LeftHip = Vector3.new(50, 8, -10),
			LeftKnee = Vector3.new(-62, 0, 0),
			RightHip = Vector3.new(-26, -8, 10),
			RightKnee = Vector3.new(-46, 0, 0),
		}),
	},
	{
		-- Tense Iai crouch hold until 2.35s (sheathe click beat)
		Time = 2.35,
		HoverY = 0,
		LungeZ = -14.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.40, 0),
			Root = Vector3.new(-14, 10, 0),
			Waist = Vector3.new(-12, 34, 0),
			Neck = Vector3.new(14, -26, 0),
			LeftShoulder = Vector3.new(75, 42, -28),
			RightShoulder = Vector3.new(75, -42, 28),
			LeftElbow = Vector3.new(62, 0, 0),
			RightElbow = Vector3.new(62, 0, 0),
			LeftWrist = Vector3.new(-12, 0, -16),
			RightWrist = Vector3.new(-12, 0, 16),
			LeftHip = Vector3.new(46, 8, -10),
			LeftKnee = Vector3.new(-58, 0, 0),
			RightHip = Vector3.new(-24, -8, 10),
			RightKnee = Vector3.new(-42, 0, 0),
		}),
	},
	{
		-- Smooth recovery return from 2.35s -> 3.10s
		Time = 2.76,
		HoverY = 0,
		LungeZ = -3.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.08, 0),
			Root = Vector3.new(-4, 4, 0),
			Waist = Vector3.new(-3, 8, 0),
			Neck = Vector3.new(3, -6, 0),
			LeftShoulder = Vector3.new(14, 4, -14),
			RightShoulder = Vector3.new(14, -4, 14),
			LeftElbow = Vector3.new(24, 0, 0),
			RightElbow = Vector3.new(24, 0, 0),
			LeftHip = Vector3.new(10, 4, -4),
			RightHip = Vector3.new(-6, -4, 4),
			LeftKnee = Vector3.new(-14, 0, 0),
			RightKnee = Vector3.new(-10, 0, 0),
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
		-- Beat 1 (0.00-0.90s): Rapid counter-rotating dual blade-spin oscillations (t * 22.0)
		local spinEnv = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.06, 0.22))
			* (1 - VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.80, 0.90)))
			* env
		if spinEnv > 0.001 then
			local spinP = t * 22.0
			addOsc(pose, "LeftShoulder", math.sin(spinP) * 38 * spinEnv, math.cos(spinP) * 20 * spinEnv, math.cos(spinP) * 30 * spinEnv)
			addOsc(pose, "RightShoulder", -math.sin(spinP) * 38 * spinEnv, -math.cos(spinP) * 20 * spinEnv, math.cos(spinP) * 30 * spinEnv)
			addOsc(pose, "LeftWrist", math.cos(spinP) * 18 * spinEnv, 0, math.sin(spinP) * 36 * spinEnv)
			addOsc(pose, "RightWrist", -math.cos(spinP) * 18 * spinEnv, 0, -math.sin(spinP) * 36 * spinEnv)
		end

		-- Subtle taut combat breathing during dead-stop hold & recovery
		local breath = math.sin(t * 4.8) * 1.15 * env
		addOsc(pose, "Waist", breath, 0, 0)
		addOsc(pose, "Neck", -breath * 0.7, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playZoroVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Zoro_ThreeThousandWorldsVFX", ZORO_DURATION)
	if not session then
		return
	end
	-- Deterministic cleanup guarantee: zero leftover instances after 3.5s
	task.delay(3.35, session.Teardown)

	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 15 * scaleUnit, 44)
	local tier2Emerald = Color3.fromRGB(18, 245, 105)

	-- Locate imported Roblox Studio VFX templates (100% StudioVFX.OP_Zoro — ZERO legacy VFXAssets or blocky Part clutter)
	local assetsRoot = ReplicatedStorage:FindFirstChild("Assets")
	local studioVfxRoot = if assetsRoot then assetsRoot:FindFirstChild("StudioVFX") else nil
	local studioZoroFolder = if studioVfxRoot then studioVfxRoot:FindFirstChild("OP_Zoro") else nil
	if not studioZoroFolder then
		warn("[OP_Zoro] Missing ReplicatedStorage.Assets.StudioVFX.OP_Zoro folder! Cannot render StudioVFX.")
		return
	end

	local requiredTemplates = {
		"SlashSpinAura",
		"DashTrailAndBurst",
		"CrossSlashImpact",
		"HakiLightningBurst",
		"GroundCleaveCrater",
	}
	for _, tmplName in ipairs(requiredTemplates) do
		local found = studioZoroFolder:FindFirstChild(tmplName)
		if not (found and found:IsA("Model")) then
			warn(string.format("[OP_Zoro] Missing StudioVFX Model template: ReplicatedStorage.Assets.StudioVFX.OP_Zoro.%s", tmplName))
		end
	end

	local function cloneStudioTemplate(templateName: string, targetCF: CFrame, scaleMult: number?): Model?
		if not folder.Parent or not studioZoroFolder then
			return nil
		end
		local tmpl = studioZoroFolder:FindFirstChild(templateName)
		if not tmpl or not tmpl:IsA("Model") then
			warn(string.format("[OP_Zoro] Missing StudioVFX template '%s' in ReplicatedStorage.Assets.StudioVFX.OP_Zoro", templateName))
			return nil
		end
		local clone = tmpl:Clone()
		local origPivot = clone:GetPivot()
		local s = (scaleMult or 1.0) * scaleUnit
		for _, desc in ipairs(clone:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.CastShadow = false
				desc.Massless = true
				if desc ~= clone.PrimaryPart and desc.Size.Magnitude > 0.12 then
					local rel = origPivot:ToObjectSpace(desc.CFrame)
					local relRot = rel - rel.Position
					desc.Size *= s
					desc.CFrame = origPivot * CFrame.new(rel.Position * s) * relRot
				end
			elseif desc:IsA("ParticleEmitter") then
				desc.Enabled = false
				if math.abs(s - 1.0) > 0.05 then
					local kps: { NumberSequenceKeypoint } = {}
					for _, kp in ipairs(desc.Size.Keypoints) do
						table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value * s, kp.Envelope * s))
					end
					desc.Size = NumberSequence.new(kps)
					desc.Speed = NumberRange.new(desc.Speed.Min * s, desc.Speed.Max * s)
				end
			end
		end
		clone:PivotTo(targetCF)
		clone.Parent = folder
		return clone
	end

	local function emitTemplateBurst(mdl: Model?, countScale: number?)
		if not mdl then
			return
		end
		local mult = countScale or 1.0
		for _, desc in ipairs(mdl:GetDescendants()) do
			if desc:IsA("ParticleEmitter") then
				local baseCnt = tonumber(desc:GetAttribute("EmitCount")) or 8
				local scaled = math.max(1, math.floor(baseCnt * mult + 0.5))
				desc:Emit(math.clamp(scaled, 1, 18))
			end
		end
	end

	local function setTemplateContinuous(mdl: Model?, enabled: boolean)
		if not mdl then
			return
		end
		for _, desc in ipairs(mdl:GetDescendants()) do
			if desc:IsA("ParticleEmitter") then
				desc.Enabled = enabled
				if enabled then
					session.TrackEmitter(desc)
				end
			end
		end
	end

	local function fadeTemplateMeshes(mdl: Model?, fadeDur: number)
		if not mdl then
			return
		end
		local ti = TweenInfo.new(fadeDur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		for _, desc in ipairs(mdl:GetDescendants()) do
			if desc:IsA("BasePart") and desc ~= mdl.PrimaryPart and desc.Transparency < 1 then
				TweenService:Create(desc, ti, { Transparency = 1 }):Play()
			end
		end
	end

	-- Discrete client-only impact frame (<= 67ms, guaranteed teardown)
	local function fireLocalImpactFrame()
		if not ctx.IsLocal then
			return
		end
		local Lighting = game:GetService("Lighting")
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "Zoro_SanzenSekai_ImpactCC"
		cc.Saturation = -1
		cc.Contrast = -9
		cc.Brightness = 0.16
		cc.Parent = Lighting
		session.TrackExternal(cc)

		task.spawn(function()
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()
			if cc.Parent then
				cc.Saturation = -1
				cc.Contrast = 10
				cc.Brightness = -0.06
			end
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()
			if cc.Parent then
				cc:Destroy()
			end
		end)
	end

	-- Beat 1 state (0.00-0.90s): Dual StudioVFX SlashSpinAura
	local beat1Spawned = false
	local beat1SecondPulse = false
	local beat1Cleaned = false
	local spinAuraL: Model? = nil
	local spinAuraR: Model? = nil
	local chargeLight: PointLight? = nil

	-- Beat 2 state (0.90-1.55s): StudioVFX DashTrailAndBurst
	local beat2Spawned = false
	local beat2Cleaned = false
	local dashLiveMdl: Model? = nil
	local blitzLight: PointLight? = nil

	-- Beat 3 state (1.55-1.75s): 3-Way StudioVFX CrossSlashImpact
	local beat3Triggered = false

	-- Beat 4 state (1.65-2.35s): StudioVFX HakiLightningBurst + GroundCleaveCrater
	local beat4GroundSpawned = false
	local beat4Pulse1 = false
	local beat4Pulse2 = false
	local beat4Pulse3 = false
	local craterMdl: Model? = nil
	local bladeHakiMdl: Model? = nil

	-- Beat 5-6 state (2.35-3.10s): Sheathe pop, emitter stop & staggered MeshPart fade
	local beat5Triggered = false
	local beat6GlowFade = false
	local beat6InkFade = false

	local flatToTarget = Vector3.new(targetGround.X - initRig.RootPos.X, 0, targetGround.Z - initRig.RootPos.Z)
	local dashDir = if flatToTarget.Magnitude > 0.1 then flatToTarget.Unit else initRig.FlatFwd
	local backDir = -dashDir
	local safeBackUp = safeUpForDir(backDir, initRig.FlatRight)

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scaleUnit)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local headPos = samplePartPos(ctx, "Head", rig, scaleUnit)
		local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)
		local mouthPos = headPos + rig.FlatFwd * (0.52 * scaleUnit) - Vector3.new(0, 0.20 * scaleUnit, 0)

		-- ====================================================================
		-- BEAT 1 (0.00s - 0.90s): Dual Spinning Blade Wind (SlashSpinAura)
		-- ====================================================================
		if elapsed >= 0.02 and elapsed <= 0.90 then
			if not beat1Spawned then
				beat1Spawned = true
				local handFwdInit = CFrame.lookAt(Vector3.zero, initRig.FlatFwd, Vector3.yAxis)
				spinAuraL = cloneStudioTemplate("SlashSpinAura", CFrame.new(lHandPos) * handFwdInit, 0.95)
				spinAuraR = cloneStudioTemplate("SlashSpinAura", CFrame.new(rHandPos) * handFwdInit, 0.95)
				setTemplateContinuous(spinAuraL, true)
				setTemplateContinuous(spinAuraR, true)
				emitTemplateBurst(spinAuraL, 0.65)
				emitTemplateBurst(spinAuraR, 0.65)

				if spinAuraL and spinAuraL.PrimaryPart then
					chargeLight = session.TrackLight(makeSafePointLight(spinAuraL.PrimaryPart, tier2Emerald, 16 * scaleUnit, 1.30))
				end

				-- Subtle grounded wind ring pulse via StudioVFX GroundCleaveCrater
				local floorPos = Vector3.new(rig.RootPos.X, resolveFloor(ctx, rig.RootPos) + 0.04, rig.RootPos.Z)
				local floorPulse = cloneStudioTemplate("GroundCleaveCrater", CFrame.new(floorPos) * CFrame.Angles(0, initRig.Yaw, 0), 0.52)
				if floorPulse then
					emitTemplateBurst(floorPulse, 0.60)
					fadeTemplateMeshes(floorPulse, 0.42)
					Debris:AddItem(floorPulse, 0.55)
				end
			end

			if elapsed >= 0.46 and not beat1SecondPulse then
				beat1SecondPulse = true
				emitTemplateBurst(spinAuraL, 0.55)
				emitTemplateBurst(spinAuraR, 0.55)
				local floorPos = Vector3.new(rig.RootPos.X, resolveFloor(ctx, rig.RootPos) + 0.04, rig.RootPos.Z)
				local floorPulse2 = cloneStudioTemplate("GroundCleaveCrater", CFrame.new(floorPos) * CFrame.Angles(0, initRig.Yaw, 0), 0.68)
				if floorPulse2 then
					emitTemplateBurst(floorPulse2, 0.60)
					fadeTemplateMeshes(floorPulse2, 0.36)
					Debris:AddItem(floorPulse2, 0.48)
				end
			end

			local spinAngle = elapsed * 26.0
			local handFwd = CFrame.lookAt(Vector3.zero, rig.FlatFwd, Vector3.yAxis)
			if spinAuraL and spinAuraL.Parent then
				spinAuraL:PivotTo(CFrame.new(lHandPos) * handFwd * CFrame.Angles(math.rad(78), spinAngle, math.rad(-14)))
			end
			if spinAuraR and spinAuraR.Parent then
				spinAuraR:PivotTo(CFrame.new(rHandPos) * handFwd * CFrame.Angles(math.rad(78), -spinAngle, math.rad(14)))
			end
		elseif beat1Spawned and not beat1Cleaned then
			beat1Cleaned = true
			setTemplateContinuous(spinAuraL, false)
			setTemplateContinuous(spinAuraR, false)
			fadeTemplateMeshes(spinAuraL, 0.16)
			fadeTemplateMeshes(spinAuraR, 0.16)
			if chargeLight then
				chargeLight.Brightness = 0
			end
		end

		-- ====================================================================
		-- BEAT 2 (0.90s - 1.55s): Horizontal Blitz Dash (DashTrailAndBurst)
		-- ====================================================================
		if elapsed >= 0.90 and elapsed <= 1.56 then
			if not beat2Spawned then
				beat2Spawned = true
				local launchCF = CFrame.lookAt(rig.RootPos, rig.RootPos + dashDir, Vector3.yAxis)
				local launchBurst = cloneStudioTemplate("DashTrailAndBurst", launchCF, 1.05)
				emitTemplateBurst(launchBurst, 0.75)
				if launchBurst then
					Debris:AddItem(launchBurst, 0.85)
				end

				dashLiveMdl = cloneStudioTemplate("DashTrailAndBurst", CFrame.lookAt(torsoPos, torsoPos + backDir, safeBackUp), 0.95)
				setTemplateContinuous(dashLiveMdl, true)
				if dashLiveMdl and dashLiveMdl.PrimaryPart then
					blitzLight = session.TrackLight(makeSafePointLight(dashLiveMdl.PrimaryPart, tier2Emerald, 20 * scaleUnit, 1.45))
				end
			end

			if dashLiveMdl and dashLiveMdl.Parent then
				dashLiveMdl:PivotTo(CFrame.lookAt(torsoPos, torsoPos + backDir, safeBackUp))
			end
			if elapsed >= 1.48 then
				setTemplateContinuous(dashLiveMdl, false)
			end
		elseif beat2Spawned and not beat2Cleaned then
			beat2Cleaned = true
			setTemplateContinuous(dashLiveMdl, false)
			if blitzLight then
				blitzLight.Brightness = 0
			end
		end

		-- ====================================================================
		-- BEAT 3 (1.55s - 1.75s): 3-Sword Cross-Slash Impact (CrossSlashImpact)
		-- ====================================================================
		if elapsed >= 1.55 and not beat3Triggered then
			beat3Triggered = true
			local impactCenter = targetGround + Vector3.new(0, 2.8 * scaleUnit, 0)

			fireLocalImpactFrame()
			VFXToolkit.CameraJuice({
				Epicenter = impactCenter,
				Tier = "Impact",
				Intensity = 1.25,
				Duration = 0.28,
				FovPunch = 10,
				IsLocal = ctx.IsLocal,
			})

			local slashSpecs = {
				{ RollDeg = 38, YawRad = math.rad(-14), Delay = 0.00, BurstScale = 0.65 },
				{ RollDeg = -38, YawRad = math.rad(14), Delay = 0.05, BurstScale = 0.35 },
				{ RollDeg = 0, YawRad = 0, Delay = 0.10, BurstScale = 0.35 },
			}
			for _, sc in ipairs(slashSpecs) do
				task.delay(sc.Delay, function()
					if not folder.Parent then
						return
					end
					local rotDir = (CFrame.Angles(0, sc.YawRad, 0):VectorToWorldSpace(dashDir)).Unit
					local startPos = impactCenter - rotDir * (7.5 * scaleUnit)
					local endPos = impactCenter + rotDir * (12.5 * scaleUnit)
					local startCF = CFrame.lookAt(startPos, startPos + rotDir, Vector3.yAxis) * CFrame.Angles(0, 0, math.rad(sc.RollDeg))
					local endCF = CFrame.lookAt(endPos, endPos + rotDir, Vector3.yAxis) * CFrame.Angles(0, 0, math.rad(sc.RollDeg))

					local slashMdl = cloneStudioTemplate("CrossSlashImpact", startCF, 1.15)
					if slashMdl then
						emitTemplateBurst(slashMdl, sc.BurstScale)
						local travelTI = TweenInfo.new(0.48, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
						for _, desc in ipairs(slashMdl:GetDescendants()) do
							if desc:IsA("BasePart") and desc ~= slashMdl.PrimaryPart then
								local relOff = startCF:ToObjectSpace(desc.CFrame)
								TweenService:Create(desc, travelTI, {
									CFrame = endCF * relOff,
									Size = desc.Size * Vector3.new(0.65, 1.38, 1.28),
									Transparency = 1,
								}):Play()
							end
						end
						Debris:AddItem(slashMdl, 0.85)
					end
				end)
			end
		end

		-- ====================================================================
		-- BEAT 4 (1.65s - 2.35s): Conqueror's Haki Lightning & Cleaved Ground
		-- ====================================================================
		if elapsed >= 1.65 and not beat4GroundSpawned then
			beat4GroundSpawned = true
			local floorY = resolveFloor(ctx, targetGround) + 0.04
			local craterCF = CFrame.new(targetGround.X, floorY, targetGround.Z) * CFrame.Angles(0, initRig.Yaw, 0)

			craterMdl = cloneStudioTemplate("GroundCleaveCrater", craterCF, 1.15)
			if craterMdl then
				emitTemplateBurst(craterMdl, 0.85)
				local popTI = TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
				for _, desc in ipairs(craterMdl:GetDescendants()) do
					if desc:IsA("BasePart") and desc ~= craterMdl.PrimaryPart then
						local finalSz = desc.Size
						desc.Size = finalSz * Vector3.new(0.25, 0.40, 0.25)
						TweenService:Create(desc, popTI, { Size = finalSz }):Play()
					end
				end
			end

			-- Continuous HakiLightningBurst crackling off Zoro's blades
			bladeHakiMdl = cloneStudioTemplate("HakiLightningBurst", CFrame.new(lHandPos:Lerp(rHandPos, 0.5)), 0.68)
			setTemplateContinuous(bladeHakiMdl, true)
		end

		if bladeHakiMdl and bladeHakiMdl.Parent and elapsed <= 2.35 then
			bladeHakiMdl:PivotTo(CFrame.new(lHandPos:Lerp(rHandPos, 0.5)))
		end

		local function fireConquerorHakiPulse(intensity: number)
			local impactCenter = targetGround + Vector3.new(0, 2.5 * scaleUnit, 0)
			local burstMdl = cloneStudioTemplate(
				"HakiLightningBurst",
				CFrame.lookAt(impactCenter, impactCenter + dashDir, Vector3.yAxis),
				1.05 * intensity
			)
			emitTemplateBurst(burstMdl, 0.80 * intensity)
			if burstMdl then
				Debris:AddItem(burstMdl, 0.72)
			end
		end

		if elapsed >= 1.66 and not beat4Pulse1 then
			beat4Pulse1 = true
			fireConquerorHakiPulse(1.10)
		end
		if elapsed >= 1.90 and not beat4Pulse2 then
			beat4Pulse2 = true
			fireConquerorHakiPulse(0.95)
		end
		if elapsed >= 2.12 and not beat4Pulse3 then
			beat4Pulse3 = true
			fireConquerorHakiPulse(0.80)
		end

		-- ====================================================================
		-- BEAT 5-6 (2.35s - 3.10s): Sheathe Pop, Emitter Stop & Mesh Fade
		-- ====================================================================
		if elapsed >= 2.35 and not beat5Triggered then
			beat5Triggered = true
			setTemplateContinuous(bladeHakiMdl, false)
			for _, desc in ipairs(folder:GetDescendants()) do
				if desc:IsA("ParticleEmitter") then
					desc.Enabled = false
				end
			end

			local clickPos = rHandPos:Lerp(mouthPos, 0.45)
			local clickMdl = cloneStudioTemplate("SlashSpinAura", CFrame.new(clickPos), 0.38)
			if clickMdl then
				for _, d in ipairs(clickMdl:GetDescendants()) do
					if d:IsA("BasePart") and d ~= clickMdl.PrimaryPart then
						d.Transparency = 1
					end
				end
				emitTemplateBurst(clickMdl, 0.45)
				Debris:AddItem(clickMdl, 0.45)
			end
		end

		if elapsed >= 2.58 and not beat6GlowFade then
			beat6GlowFade = true
			setTemplateContinuous(bladeHakiMdl, false)
			-- Tier 3A: Fade emissive emerald & violet crater rings first (Exponential)
			if craterMdl then
				local glowTI = TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
				for _, desc in ipairs(craterMdl:GetDescendants()) do
					if desc:IsA("BasePart") and (desc.Name == "CraterEmeraldRing" or desc.Name == "CraterVioletShock") then
						TweenService:Create(desc, glowTI, { Transparency = 1 }):Play()
					end
				end
			end
		end

		if elapsed >= 2.76 and not beat6InkFade then
			beat6InkFade = true
			-- Tier 3B: Fade pitch-black ink crater ring + any remaining MeshParts (Exponential)
			local inkTI = TweenInfo.new(0.30, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
			for _, desc in ipairs(folder:GetDescendants()) do
				if desc:IsA("MeshPart") and desc.Transparency < 1 then
					TweenService:Create(desc, inkTI, { Transparency = 1 }):Play()
				end
			end
		end
	end)
end

-- ============================================================================
-- 4. OP_Zoro_Evo (King of Hell: Zoro vs King Blitz Climax, Duration = 3.60s)
-- 100% StudioVFX.OP_Zoro_Evo (VFX Studio + Flipdeck) — NEGATIVE recoilZ = FORWARD!
-- ============================================================================
local ZORO_EVO_DURATION = 3.60

local function zoroEaseOutExp(t: number): number
	local c = clamp01(t)
	if c >= 1 then
		return 1
	end
	return 1 - math.pow(2, -10 * c)
end

local ZORO_EVO_KFS: { PoseKeyframe } = {
	{
		-- F0..F13 (0.00s..0.45s): Beat 0 Iaijutsu Low Crouch & 3-Sword Haki Ignition
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.55, 0),
			Root = Vector3.new(-26, -34, 0),
			Waist = Vector3.new(-24, -22, 0),
			Neck = Vector3.new(22, 48, 0),
			LeftShoulder = Vector3.new(42, 44, -18),
			LeftElbow = Vector3.new(76, 0, 0),
			RightShoulder = Vector3.new(28, -36, 48),
			RightElbow = Vector3.new(84, 0, 0),
			LeftHip = Vector3.new(62, 12, -14),
			LeftKnee = Vector3.new(-104, 0, 0),
			RightHip = Vector3.new(-24, -10, 14),
			RightKnee = Vector3.new(-54, 0, 0),
		}),
	},
	{
		-- F13..F31 (0.45s..1.05s): Beat 1 Aura Coil (+0.6 tiny backward coil) & Compression
		Time = 1.05,
		HoverY = 0,
		LungeZ = 0.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.55, 0),
			Root = Vector3.new(-26, -34, 0),
			Waist = Vector3.new(-24, -22, 0),
			Neck = Vector3.new(22, 48, 0),
			LeftShoulder = Vector3.new(42, 44, -18),
			LeftElbow = Vector3.new(76, 0, 0),
			RightShoulder = Vector3.new(28, -36, 48),
			RightElbow = Vector3.new(84, 0, 0),
			LeftHip = Vector3.new(62, 12, -14),
			LeftKnee = Vector3.new(-104, 0, 0),
			RightHip = Vector3.new(-24, -10, 14),
			RightKnee = Vector3.new(-54, 0, 0),
		}),
	},
	{
		-- F31..F42 (1.05s..1.40s): Beat 2 FORWARD Blitz Dash Through Target (NEGATIVE LungeZ = FORWARD!)
		Time = 1.40,
		HoverY = 0,
		LungeZ = -26.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.35, 0),
			Root = Vector3.new(-32, 24, 0),
			Waist = Vector3.new(-26, 44, 0),
			Neck = Vector3.new(18, -28, 0),
			LeftShoulder = Vector3.new(-38, -20, -64),
			LeftElbow = Vector3.new(24, 0, 0),
			RightShoulder = Vector3.new(-38, 20, 64),
			RightElbow = Vector3.new(24, 0, 0),
			LeftHip = Vector3.new(48, 10, -10),
			LeftKnee = Vector3.new(-68, 0, 0),
			RightHip = Vector3.new(-28, -10, 10),
			RightKnee = Vector3.new(-36, 0, 0),
		}),
	},
	{
		-- F42..F61 (1.40s..2.05s): Beat 3 Back-Turned Sheathe Behind Target
		Time = 1.95,
		HoverY = 0,
		LungeZ = -26.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.05, 0),
			Root = Vector3.new(0, 180, 0),
			Waist = Vector3.new(0, -12, 0),
			Neck = Vector3.new(4, 18, 0),
			LeftShoulder = Vector3.new(26, 18, -14),
			LeftElbow = Vector3.new(68, 0, 0),
			RightShoulder = Vector3.new(26, -18, 14),
			RightElbow = Vector3.new(68, 0, 0),
			LeftHip = Vector3.new(6, 4, -4),
			LeftKnee = Vector3.new(-8, 0, 0),
			RightHip = Vector3.new(-4, -4, 4),
			RightKnee = Vector3.new(-8, 0, 0),
		}),
	},
	{
		-- F61..F78 (2.05s..2.60s): Beat 4 Motionless Back-Turned Climax Pose
		Time = 2.60,
		HoverY = 0,
		LungeZ = -26.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.05, 0),
			Root = Vector3.new(0, 180, 0),
			Waist = Vector3.new(0, -12, 0),
			Neck = Vector3.new(4, 18, 0),
			LeftShoulder = Vector3.new(18, 12, -10),
			LeftElbow = Vector3.new(44, 0, 0),
			RightShoulder = Vector3.new(18, -12, 10),
			RightElbow = Vector3.new(44, 0, 0),
			LeftHip = Vector3.new(6, 4, -4),
			LeftKnee = Vector3.new(-8, 0, 0),
			RightHip = Vector3.new(-4, -4, 4),
			RightKnee = Vector3.new(-8, 0, 0),
		}),
	},
	{
		-- F78..F108 (2.60s..3.60s): Beat 5 Return & Idle Recovery
		Time = 3.60,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeZoroEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local scaleUnit = math.max(0.25, rigScale)
	local safeDur = math.max(0.1, dur)
	local pose, _hoverY, recoilZ = evaluateScaledTimeline(ZORO_EVO_KFS, ZORO_EVO_DURATION, elapsed, safeDur, scaleUnit)
	local env = entryExitEnvelope(elapsed, safeDur)
	local t = math.clamp(elapsed, 0, safeDur) * (ZORO_EVO_DURATION / safeDur)

	-- Strictly grounded high-speed dash: HoverY = 0 throughout
	local hoverY = 0

	-- CRITICAL ENGINE SIGN: NEGATIVE recoilZ moves Zoro FORWARD past the target!
	if t >= 1.05 and t <= 1.40 then
		local dashU = VFXToolkit.SubProgress(t, 1.05, 1.33)
		recoilZ = lerpNum(0.6, -26.0, zoroEaseOutExp(dashU)) * scaleUnit
	elseif t > 1.40 and t <= 2.60 then
		recoilZ = -26.0 * scaleUnit
	end

	-- Beat 1 wrist/elbow micro-tremor (0.45s..0.80s), then dead-still lock (0.80s..1.05s)
	if env > 0.001 and t >= 0.45 and t <= 0.80 then
		local shakeEnv = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.45, 0.55))
			* (1 - VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.72, 0.80)))
			* env
		if shakeEnv > 0.001 then
			local tremor = math.sin(t * 36.0) * 8 * shakeEnv
			addOsc(pose, "LeftWrist", tremor, 0, tremor * 0.5)
			addOsc(pose, "RightWrist", tremor, 0, -tremor * 0.5)
			addOsc(pose, "LeftElbow", tremor * 0.4, 0, 0)
			addOsc(pose, "RightElbow", tremor * 0.4, 0, 0)
		end
	end

	return pose, hoverY, recoilZ
end

local function playZoroEvoVFX(ctx: any)
	local assetsRoot = ReplicatedStorage:FindFirstChild("Assets")
	local studioVfxRoot = if assetsRoot then assetsRoot:FindFirstChild("StudioVFX") else nil
	local studioZoroEvo = if studioVfxRoot then studioVfxRoot:FindFirstChild("OP_Zoro_Evo") else nil
	if not studioZoroEvo then
		warn("[OP_Zoro_Evo] Missing ReplicatedStorage.Assets.StudioVFX.OP_Zoro_Evo folder!")
		return
	end

	local session = createSkillSession(ctx, "OP_Zoro_Evo_ZoroVsKingClimaxVFX", ZORO_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	Debris:AddItem(folder, ZORO_EVO_DURATION + 1.5)

	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local casterGroundY = resolveFloor(ctx, initRig.RootPos) + 0.04
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 14 * scaleUnit, 24 * scaleUnit)
	local targetGroundPos = Vector3.new(targetGround.X, resolveFloor(ctx, targetGround) + 0.04, targetGround.Z)

	-- Anime Reference Palette (Zoro vs King)
	local CoreWhite = Color3.fromRGB(255, 255, 255)
	local CoreMint = Color3.fromRGB(168, 255, 221)
	local Emerald = Color3.fromRGB(48, 218, 98)
	local FieryGold = Color3.fromRGB(255, 184, 51)
	local FieryRed = Color3.fromRGB(216, 40, 40)
	local HakiBlack = Color3.fromRGB(11, 9, 16)

	local auraTmpl = studioZoroEvo:FindFirstChild("HakiBladeAura")
	local blitzTmpl = studioZoroEvo:FindFirstChild("EmeraldLaserBlitz")
	local climaxTmpl = studioZoroEvo:FindFirstChild("ClimaxDetonation")

	local FEATHERED_BEAM_TRANS = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0),
		NumberSequenceKeypoint.new(0.85, 0),
		NumberSequenceKeypoint.new(1, 1),
	})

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

	local function cloneEmitterFrom(parentFolder: Instance?, containerName: string, groupName: string, emName: string, targetAtt: Attachment): ParticleEmitter?
		if not parentFolder then
			return nil
		end
		local container = parentFolder:FindFirstChild(containerName)
		local grp = if container then container:FindFirstChild(groupName) else nil
		local src = if grp then grp:FindFirstChild(emName) else nil
		if src and src:IsA("ParticleEmitter") then
			local c = src:Clone()
			c.Enabled = false
			c.Rate = 0
			c.Parent = targetAtt
			session.TrackEmitter(c)
			return c
		end
		return nil
	end

	local function sampleThreeBladeTips(rig: RigSample): { Vector3 }
		local lHand = samplePartPos(ctx, "LeftHand", rig, scaleUnit)
		local rHand = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local head = samplePartPos(ctx, "Head", rig, scaleUnit)
		return {
			lHand + rig.FlatFwd * (1.8 * scaleUnit),
			rHand + rig.FlatFwd * (1.8 * scaleUnit),
			head + rig.FlatRight * (1.6 * scaleUnit) + rig.FlatFwd * (0.6 * scaleUnit),
		}
	end

	-- Pure Flipdeck 4-Point Cross-Starburst (Burst_1 13736993818, Squash = -3.6 / +3.6, ZERO MeshParts!)
	local function emitCrossStarburst(pos: Vector3, peakSize: number, withLight: boolean?)
		local starSrc = if climaxTmpl then climaxTmpl:FindFirstChild("CrossStarburst") else nil
		if starSrc and starSrc:IsA("BasePart") then
			local cloneP = starSrc:Clone()
			normalizeInstance(cloneP)
			cloneP.CFrame = CFrame.new(pos)
			cloneP.Parent = folder
			for _, desc in ipairs(cloneP:GetDescendants()) do
				if desc:IsA("ParticleEmitter") then
					desc.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, peakSize * 0.14 * scaleUnit),
						NumberSequenceKeypoint.new(0.28, peakSize * scaleUnit),
						NumberSequenceKeypoint.new(1, 0),
					})
					session.TrackEmitter(desc)
					desc:Emit(1)
				end
			end
			if withLight then
				local pl = makeSafePointLight(cloneP, CoreMint, 20 * scaleUnit, 1.65)
				session.TrackLight(pl)
				TweenService:Create(pl, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Brightness = 0,
				}):Play()
			end
		end
	end

	-- 2-Layer Feathered Slash Beam (Inner Razor White Core 0.6->0 + Outer Emerald Aura 2.4->0, ZERO solid slabs!)
	local function spawnFeatheredSlashCut(p0: Vector3, p1: Vector3, coreW: number, outerW: number, coreFade: number, outerFade: number)
		local beamTmplF = if blitzTmpl then blitzTmpl:FindFirstChild("FeatheredSlashBeams") else nil
		if not beamTmplF then
			return
		end
		local _, a0 = makeZeroAnchor("SlashCutA0", CFrame.new(p0))
		local _, a1 = makeZeroAnchor("SlashCutA1", CFrame.new(p1))

		local coreSrc = beamTmplF:FindFirstChild("RazorCore")
		if coreSrc and coreSrc:IsA("Beam") then
			local c = coreSrc:Clone()
			c.Attachment0 = a0
			c.Attachment1 = a1
			c.Width0 = coreW * scaleUnit
			c.Width1 = coreW * scaleUnit
			c.Transparency = FEATHERED_BEAM_TRANS
			c.Parent = folder
			session.TrackBeam(c)
			TweenService:Create(c, TweenInfo.new(coreFade, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Width0 = 0,
				Width1 = 0,
			}):Play()
		end

		local outerSrc = beamTmplF:FindFirstChild("EmeraldAura")
		if outerSrc and outerSrc:IsA("Beam") then
			local o = outerSrc:Clone()
			o.Attachment0 = a0
			o.Attachment1 = a1
			o.Width0 = outerW * scaleUnit
			o.Width1 = outerW * scaleUnit
			o.Transparency = FEATHERED_BEAM_TRANS
			o.Parent = folder
			session.TrackBeam(o)
			TweenService:Create(o, TweenInfo.new(outerFade, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Width0 = 0,
				Width1 = 0,
			}):Play()
		end
	end

	-- State holders across Beats 0..5
	local beat0Fired = false
	local torsoAnchor: Part? = nil
	local bladeAnchors: { Part } = {}
	local auraEmitters: { ParticleEmitter } = {}
	local dashTrails: { Trail } = {}

	local compressionGlintFired = false
	local dashFired = false
	local hairlinesFired = false
	local hairlineBeams: { Beam } = {}
	local hairlineSparkClock = 1.40
	local sheatheClickFired = false
	local climaxFired = false

	local savedFov: number? = nil
	local function restoreFov()
		local cam = workspace.CurrentCamera
		if cam and savedFov then
			TweenService:Create(cam, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				FieldOfView = savedFov,
			}):Play()
			savedFov = nil
		end
	end

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scaleUnit)
		local bladeTips = sampleThreeBladeTips(rig)

		-- ================================================================
		-- Beat 0 & 1 (F0..F31, 0.00s..1.05s): 3-Sword Haki Ignition & Compression
		-- ================================================================
		if not beat0Fired and elapsed >= 0.01 then
			beat0Fired = true
			-- Pure Roblox Disc Inward Suction (ZERO MeshParts)
			local inSrc = if auraTmpl then auraTmpl:FindFirstChild("InwardSuctionDisc") else nil
			if inSrc and inSrc:IsA("BasePart") then
				local disc = inSrc:Clone()
				normalizeInstance(disc)
				disc.Size = Vector3.new(20 * scaleUnit, 0.12, 20 * scaleUnit)
				disc.CFrame = CFrame.new(rig.RootPos.X, casterGroundY, rig.RootPos.Z)
				disc.Parent = folder
				for _, em in ipairs(disc:GetChildren()) do
					if em:IsA("ParticleEmitter") then
						session.TrackEmitter(em)
						em:Emit(24)
					end
				end
			end

			local tAnc, tAtt = makeZeroAnchor("ZoroBlitzTorso", CFrame.new(torsoPos))
			torsoAnchor = tAnc
			local tFire = cloneEmitterFrom(auraTmpl, "AuraEmitters", "BladeHakiFirePtc", "Fire_1", tAtt)
			if tFire then
				tFire.ZOffset = -1.75
				tFire.Size = NumberSequence.new(1.8 * scaleUnit, 0.3 * scaleUnit)
				tFire.Speed = NumberRange.new(2 * scaleUnit, 6 * scaleUnit)
				tFire.Lifetime = NumberRange.new(0.24, 0.40)
				tFire.Rate = 12
				tFire.Enabled = true
				table.insert(auraEmitters, tFire)
			end
			local tSmk = cloneEmitterFrom(auraTmpl, "AuraEmitters", "HakiSmokePtc", "Smoke_1", tAtt)
			if tSmk then
				tSmk.ZOffset = -1.5
				tSmk.Size = NumberSequence.new(2.0 * scaleUnit, 3.4 * scaleUnit)
				tSmk.Speed = NumberRange.new(1 * scaleUnit, 4 * scaleUnit)
				tSmk.Lifetime = NumberRange.new(0.30, 0.48)
				tSmk.Rate = 10
				tSmk.Enabled = true
				table.insert(auraEmitters, tSmk)
			end

			local function attachDashTrails(host: Part, halfH: number)
				if not blitzTmpl then
					return
				end
				local trFolder = blitzTmpl:FindFirstChild("DashTrails")
				if not trFolder then
					return
				end
				local a0 = Instance.new("Attachment")
				a0.Position = Vector3.new(0, halfH, 0)
				a0.Parent = host
				local a1 = Instance.new("Attachment")
				a1.Position = Vector3.new(0, -halfH, 0)
				a1.Parent = host
				for _, trName in ipairs({ "TrailCore", "TrailEmerald", "TrailInk" }) do
					local srcTr = trFolder:FindFirstChild(trName)
					if srcTr and srcTr:IsA("Trail") then
						local tr = srcTr:Clone()
						tr.Attachment0 = a0
						tr.Attachment1 = a1
						tr.Enabled = false
						tr.Parent = host
						session.TrackExternal(tr)
						table.insert(dashTrails, tr)
					end
				end
			end
			attachDashTrails(tAnc, 1.4 * scaleUnit)

			for bIdx = 1, 3 do
				local bPart, bAtt = makeZeroAnchor("ZoroBlitzBlade_" .. tostring(bIdx), CFrame.new(bladeTips[bIdx]))
				table.insert(bladeAnchors, bPart)

				local fireEm = cloneEmitterFrom(auraTmpl, "AuraEmitters", "BladeHakiFirePtc", "Fire_" .. tostring(bIdx), bAtt)
				if fireEm then
					fireEm.Size = NumberSequence.new(1.4 * scaleUnit, 0.2 * scaleUnit)
					fireEm.Speed = NumberRange.new(2 * scaleUnit, 6 * scaleUnit)
					fireEm.Lifetime = NumberRange.new(0.22, 0.36)
					fireEm.Rate = 20
					fireEm.Enabled = true
					table.insert(auraEmitters, fireEm)
				end

				local smkEm = cloneEmitterFrom(auraTmpl, "AuraEmitters", "HakiSmokePtc", "Smoke_1", bAtt)
				if smkEm then
					smkEm.Size = NumberSequence.new(1.4 * scaleUnit, 2.4 * scaleUnit)
					smkEm.Speed = NumberRange.new(1 * scaleUnit, 4 * scaleUnit)
					smkEm.Lifetime = NumberRange.new(0.25, 0.42)
					smkEm.Rate = 10
					smkEm.Enabled = true
					table.insert(auraEmitters, smkEm)
				end

				local boltEm = cloneEmitterFrom(auraTmpl, "AuraEmitters", "HakiBoltPtc", "Lightning_" .. tostring(7 + bIdx), bAtt)
				if boltEm then
					boltEm.Size = NumberSequence.new(1.3 * scaleUnit, 0.2 * scaleUnit)
					boltEm.Speed = NumberRange.new(8 * scaleUnit, 16 * scaleUnit)
					boltEm.Lifetime = NumberRange.new(0.14, 0.24)
					boltEm.SpreadAngle = Vector2.new(180, 180)
					boltEm.Rate = 12
					boltEm.Enabled = true
					table.insert(auraEmitters, boltEm)
				end

				attachDashTrails(bPart, 0.65 * scaleUnit)
			end
		end

		if torsoAnchor and torsoAnchor.Parent then
			torsoAnchor.CFrame = CFrame.new(torsoPos)
		end
		for bIdx, bPart in ipairs(bladeAnchors) do
			if bPart.Parent and bladeTips[bIdx] then
				bPart.CFrame = CFrame.new(bladeTips[bIdx])
			end
		end

		if not compressionGlintFired and elapsed >= 0.85 then
			compressionGlintFired = true
			local headPos = samplePartPos(ctx, "Head", rig, scaleUnit)
			emitCrossStarburst(headPos + rig.FlatFwd * (0.6 * scaleUnit), 7.5, true)
			local cam = workspace.CurrentCamera
			if cam and ctx.IsLocal ~= false then
				savedFov = cam.FieldOfView
				TweenService:Create(cam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					FieldOfView = 62,
				}):Play()
			end
		end

		-- ================================================================
		-- Beat 2 (F31..F42, 1.05s..1.40s): Forward Feathered Comet Blitz Dash
		-- ================================================================
		if not dashFired and elapsed >= 1.05 then
			dashFired = true
			local dashStart = initRig.RootPos + Vector3.new(0, 1.8 * scaleUnit, 0)
			local dashEnd = dashStart + initRig.FlatFwd * (26 * scaleUnit)
			spawnFeatheredSlashCut(dashStart, dashEnd, 0.55, 2.0, 0.22, 0.32)

			for _, tr in ipairs(dashTrails) do
				tr.Enabled = true
			end

			local cam = workspace.CurrentCamera
			if cam and ctx.IsLocal ~= false then
				TweenService:Create(cam, TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					FieldOfView = 80,
				}):Play()
				task.delay(0.28, restoreFov)
			end
		end

		-- Leading 4-pt Cross-Starburst + 3 feathered hairline cut beams (+35, -35, 0 deg)
		if not hairlinesFired and elapsed >= 1.18 then
			hairlinesFired = true
			local cutCenter = targetGroundPos + Vector3.new(0, 3.4 * scaleUnit, 0)
			emitCrossStarburst(cutCenter, 13.0, true)

			local cutHalfLen = 14.0 * scaleUnit
			for idx, deg in ipairs({ 35, -35, 0 }) do
				local rad = math.rad(deg)
				local cutDir = (initRig.FlatRight * math.cos(rad) + Vector3.yAxis * math.sin(rad)).Unit
				local _, a0 = makeZeroAnchor("HairlineA_" .. tostring(idx), CFrame.new(cutCenter - cutDir * cutHalfLen))
				local _, a1 = makeZeroAnchor("HairlineB_" .. tostring(idx), CFrame.new(cutCenter + cutDir * cutHalfLen))
				local bm = Instance.new("Beam")
				bm.Name = "DelayedHairlineCut_" .. tostring(idx)
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = "rbxassetid://5155825850"
				bm.TextureMode = Enum.TextureMode.Stretch
				bm.Color = ColorSequence.new(CoreWhite, Emerald)
				bm.Transparency = FEATHERED_BEAM_TRANS
				bm.Width0 = 0.20 * scaleUnit
				bm.Width1 = 0.20 * scaleUnit
				bm.LightEmission = 1
				bm.LightInfluence = 0
				bm.Brightness = 14
				bm.FaceCamera = true
				bm.Parent = folder
				session.TrackBeam(bm)
				table.insert(hairlineBeams, bm)
			end
		end

		-- ================================================================
		-- Beat 3 (F42..F61, 1.40s..2.05s): Back-Turned Sheathe Behind Target
		-- ================================================================
		if elapsed >= 1.40 and elapsed < 2.05 then
			for _, tr in ipairs(dashTrails) do
				tr.Enabled = false
			end
			if elapsed >= hairlineSparkClock then
				hairlineSparkClock = elapsed + 0.14
				local _, hAtt = makeZeroAnchor("HairlineHumSparks", CFrame.new(targetGroundPos + Vector3.new(0, 3.4 * scaleUnit, 0)))
				local sEm = cloneEmitterFrom(auraTmpl, "AuraEmitters", "HakiBoltPtc", "Lightning_8", hAtt)
				if sEm then
					sEm.Size = NumberSequence.new(1.5 * scaleUnit, 0.2 * scaleUnit)
					sEm.Speed = NumberRange.new(10 * scaleUnit, 22 * scaleUnit)
					sEm.SpreadAngle = Vector2.new(180, 120)
					sEm:Emit(3)
				end
			end
		end

		if not sheatheClickFired and elapsed >= 1.95 then
			sheatheClickFired = true
			local hipPos = rig.RootPos + rig.FlatRight * (0.9 * scaleUnit) - Vector3.new(0, 0.3 * scaleUnit, 0)
			emitCrossStarburst(hipPos, 8.5, true)
			for _, em in ipairs(auraEmitters) do
				em.Enabled = false
			end
		end

		-- ================================================================
		-- Beat 4 (F61..F85, 2.05s..2.85s): HYPER-DETAILED 5-LAYER ANIME CLIMAX (0 MESHPARTS!)
		-- ================================================================
		if not climaxFired and elapsed >= 2.05 then
			climaxFired = true
			for _, bm in ipairs(hairlineBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end

			local detCenter = targetGroundPos + Vector3.new(0, 4.0 * scaleUnit, 0)

			-- LAYER 1: Staggered 6-Cut Razor Slash Web (0ms, 25ms, 50ms, 75ms, 100ms, 125ms) + 2x Cross-Starbursts + Vertical LE=0 Ink Cut
			local slashWeb = {
				{ Delay = 0.000, Deg = 38, Yaw = 0, Span = 52 },
				{ Delay = 0.025, Deg = -38, Yaw = 12, Span = 50 },
				{ Delay = 0.050, Deg = 10, Yaw = -10, Span = 58 },
				{ Delay = 0.075, Deg = -72, Yaw = 18, Span = 44 },
				{ Delay = 0.100, Deg = 145, Yaw = -16, Span = 46 },
				{ Delay = 0.125, Deg = 0, Yaw = 6, Span = 56 },
			}
			for _, sw in ipairs(slashWeb) do
				local function fireCut()
					if not folder.Parent then
						return
					end
					local basis = CFrame.lookAt(detCenter, detCenter + initRig.FlatFwd) * CFrame.Angles(0, math.rad(sw.Yaw), math.rad(sw.Deg))
					local cutDir = basis.RightVector
					local halfL = (sw.Span * 0.5) * scaleUnit
					spawnFeatheredSlashCut(detCenter - cutDir * halfL, detCenter + cutDir * halfL, 0.60, 2.40, 0.24, 0.36)
				end
				if sw.Delay <= 0 then
					fireCut()
				else
					task.delay(sw.Delay, fireCut)
				end
			end

			emitCrossStarburst(detCenter, 22.0, false)
			task.delay(0.07, function()
				if folder.Parent then
					emitCrossStarburst(detCenter + Vector3.new(0, 0.6 * scaleUnit, 0), 20.0, false)
				end
			end)

			do
				local _, inkA0 = makeZeroAnchor("VerticalInkTop", CFrame.new(detCenter + Vector3.new(0, 24 * scaleUnit, 0)))
				local _, inkA1 = makeZeroAnchor("VerticalInkBot", CFrame.new(targetGroundPos))
				local inkBm = Instance.new("Beam")
				inkBm.Name = "VerticalInkCutLine"
				inkBm.Attachment0 = inkA0
				inkBm.Attachment1 = inkA1
				inkBm.Color = ColorSequence.new(HakiBlack)
				inkBm.Width0 = 0.16 * scaleUnit
				inkBm.Width1 = 0.16 * scaleUnit
				inkBm.LightEmission = 0
				inkBm.LightInfluence = 0
				inkBm.FaceCamera = true
				inkBm.Parent = folder
				session.TrackBeam(inkBm)
				task.delay(0.20, function()
					if inkBm.Parent then
						inkBm.Enabled = false
					end
				end)
			end

			if climaxTmpl then
				-- LAYER 2A: Outer Fiery Anime Ring (Disc + Volume + ShapePartial = 0, 55 dense puffs!)
				local fierySrc = climaxTmpl:FindFirstChild("FieryDiscRing")
				if fierySrc and fierySrc:IsA("BasePart") then
					local fRing = fierySrc:Clone()
					normalizeInstance(fRing)
					fRing.Size = Vector3.new(36 * scaleUnit, 0.12, 36 * scaleUnit)
					fRing.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 0.08, 0))
					fRing.Parent = folder
					local fEmits = fRing:GetChildren()
					for idx, em in ipairs(fEmits) do
						if em:IsA("ParticleEmitter") then
							em.Speed = NumberRange.new(24 * scaleUnit, 42 * scaleUnit)
							session.TrackEmitter(em)
							em:Emit(if idx <= 6 then 8 else 7) -- 6*8 + 7 = 55 dense fiery puffs!
						end
					end
				end

				-- LAYER 2B: Inner Emerald Hellfire Pillar (Cylinder + Volume, 42 flames!) + 28 Volumetric Smoke_Disolve
				local pillarSrc = climaxTmpl:FindFirstChild("EmeraldHellfirePillar")
				if pillarSrc and pillarSrc:IsA("BasePart") then
					local pil = pillarSrc:Clone()
					normalizeInstance(pil)
					pil.Size = Vector3.new(14 * scaleUnit, 18 * scaleUnit, 14 * scaleUnit)
					pil.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 9 * scaleUnit, 0))
					pil.Parent = folder
					for idx, em in ipairs(pil:GetChildren()) do
						if em:IsA("ParticleEmitter") then
							em.Speed = NumberRange.new(12 * scaleUnit, 26 * scaleUnit)
							session.TrackEmitter(em)
							em:Emit(if idx <= 2 then 11 else 10) -- 2*11 + 2*10 = 42 rising emerald flames!
						end
					end
				end

				local mistSrc = climaxTmpl:FindFirstChild("EmeraldMistRing")
				if mistSrc and mistSrc:IsA("BasePart") then
					local mist = mistSrc:Clone()
					normalizeInstance(mist)
					mist.Size = Vector3.new(24 * scaleUnit, 0.15, 24 * scaleUnit)
					mist.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 0.10, 0))
					mist.Parent = folder
					for _, em in ipairs(mist:GetChildren()) do
						if em:IsA("ParticleEmitter") then
							em.Speed = NumberRange.new(10 * scaleUnit, 22 * scaleUnit)
							session.TrackEmitter(em)
							em:Emit(7) -- 4*7 = 28 volumetric mist rings!
						end
					end
				end

				-- LAYER 3: Conqueror Haki Dual-Polarity Lightning Cage (18 Red Glow + 16 Pitch-Black Ink Bolts)
				local cageSrc = climaxTmpl:FindFirstChild("HakiLightningCage")
				if cageSrc and cageSrc:IsA("BasePart") then
					local cage = cageSrc:Clone()
					normalizeInstance(cage)
					cage.Size = Vector3.new(40 * scaleUnit, 40 * scaleUnit, 40 * scaleUnit)
					cage.CFrame = CFrame.new(targetGroundPos + Vector3.new(0, 8 * scaleUnit, 0))
					cage.Parent = folder
					local redIdx = 0
					for _, em in ipairs(cage:GetChildren()) do
						if em:IsA("ParticleEmitter") then
							session.TrackEmitter(em)
							if string.sub(em.Name, 1, 7) == "RedHaki" then
								redIdx += 1
								em:Emit(if redIdx <= 4 then 3 else 2) -- 4*3 + 3*2 = 18 red glow bolts
							else
								em:Emit(4) -- 4*4 = 16 pitch-black ink bolts (+0.35s longer life!)
							end
						end
					end
				end

				-- LAYER 4: Micro Detail (80 Speed-Needles + 38 Dark Ink Debris Flakes + 55 Floating Bokeh Embers)
				local microSrc = climaxTmpl:FindFirstChild("MicroDetailEmitter")
				if microSrc and microSrc:IsA("BasePart") then
					local micro = microSrc:Clone()
					normalizeInstance(micro)
					micro.CFrame = CFrame.new(detCenter)
					micro.Parent = folder
					local debIdx = 0
					for _, em in ipairs(micro:GetChildren()) do
						if em:IsA("ParticleEmitter") then
							session.TrackEmitter(em)
							if string.sub(em.Name, 1, 11) == "SpeedNeedle" then
								em.Speed = NumberRange.new(48 * scaleUnit, 88 * scaleUnit)
								em:Emit(40) -- 2*40 = 80 VelocityParallel speed-needles!
							elseif string.sub(em.Name, 1, 9) == "InkDebris" then
								debIdx += 1
								em.Speed = NumberRange.new(22 * scaleUnit, 44 * scaleUnit)
								em:Emit(if debIdx <= 3 then 8 else 7) -- 3*8 + 2*7 = 38 dark anime debris flakes!
							elseif em.Name == "BokehEmbers" then
								em.Speed = NumberRange.new(10 * scaleUnit, 24 * scaleUnit)
								em:Emit(55) -- 55 high-Drag floating bokeh embers!
							end
						end
					end
				end
			end

			-- LAYER 5: Dual Dynamic PointLights + 2-Layer Ground Scorch Crack (30 * scale) + Camera Punch
			local lightHost, _ = makeZeroAnchor("ZoroClimaxDualLight", CFrame.new(targetGroundPos + Vector3.new(0, 4 * scaleUnit, 0)))
			local plEmerald = Instance.new("PointLight")
			plEmerald.Name = "ClimaxEmeraldLight"
			plEmerald.Color = Emerald
			plEmerald.Range = 55 * scaleUnit
			plEmerald.Brightness = 8
			plEmerald.Shadows = false
			plEmerald.Parent = lightHost
			session.TrackLight(plEmerald)
			TweenService:Create(plEmerald, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Brightness = 0,
			}):Play()

			local plGold = Instance.new("PointLight")
			plGold.Name = "ClimaxGoldLight"
			plGold.Color = FieryGold
			plGold.Range = 55 * scaleUnit
			plGold.Brightness = 8
			plGold.Shadows = false
			plGold.Parent = lightHost
			session.TrackLight(plGold)
			TweenService:Create(plGold, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Brightness = 0,
			}):Play()

			-- Flat Ground Crack_Dissolve_1 (30 * scale studs: Emerald/Gold 0.45s -> charred LE=0 black 0.85s)
			local crackTex = "rbxassetid://13781849388"
			local crackSize = 30 * scaleUnit
			local darkPlate = Instance.new("Part")
			darkPlate.Name = "ZoroClimaxCrackDark"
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
			glowImg.ImageColor3 = Emerald
			glowImg.ImageTransparency = 0.08
			glowImg.Parent = glowGui

			TweenService:Create(glowImg, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				ImageColor3 = FieryGold,
				ImageTransparency = 1,
			}):Play()
			task.delay(0.45, function()
				if darkDecal.Parent then
					TweenService:Create(darkDecal, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						Transparency = 1,
					}):Play()
				end
			end)

			if ctx.IsLocal ~= false then
				VFXToolkit.CameraJuice({
					Epicenter = targetGroundPos,
					Tier = "Impact",
					Intensity = 1.75,
					Duration = 0.45,
					IsLocal = true,
				})
				local cam = workspace.CurrentCamera
				if cam then
					savedFov = cam.FieldOfView
					TweenService:Create(cam, TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
						FieldOfView = 84,
					}):Play()
					task.delay(0.32, restoreFov)
				end
			end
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
