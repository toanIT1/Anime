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
local MIN_HIGHLIGHT_FILL_TRANS = 0.88

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function lerpNum(a: number, b: number, alpha: number): number
	return a + (b - a) * clamp01(alpha)
end

local function clampBrightness(b: number): number
	return math.min(b, MAX_LIGHT_BRIGHTNESS)
end

local function clampEmission(e: number): number
	return math.min(e, MAX_LIGHT_EMISSION)
end

local function clampFillTrans(t: number): number
	return math.max(t, MIN_HIGHLIGHT_FILL_TRANS)
end

local function entryExitEnvelope(elapsed: number, totalDur: number): number
	local t = math.clamp(elapsed, 0, totalDur)
	local entryWin = math.min(0.22, totalDur * 0.25)
	local exitWin = math.min(0.32, totalDur * 0.28)
	local enterAlpha = if entryWin > 0.01 then VFXToolkit.SmootherStep(t / entryWin) else 1
	local exitStart = math.max(entryWin, totalDur - exitWin)
	local exitAlpha = if totalDur > exitStart and t > exitStart
		then (1 - VFXToolkit.SmootherStep((t - exitStart) / (totalDur - exitStart)))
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
-- SHARED LIVE ORIGIN, LEVEL HORIZONTAL AIM, & SAFE VFX FACTORY HELPERS
-- ============================================================================
local function sampleLiveOrigin(ctx: SkillContext): (Vector3, Vector3, Vector3, number)
	local basePos = ctx.StartPos
	local yaw = ctx.FacingYaw
	local model = ctx.UnitModel
	if model and model.Parent then
		local rp = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
		if rp and rp:IsA("BasePart") then
			basePos = rp.Position
			local lv = rp.CFrame.LookVector
			yaw = math.atan2(-lv.X, -lv.Z)
		end
	end
	local yawCF = CFrame.Angles(0, yaw, 0)
	local rawFwd = yawCF.LookVector
	local flatFwd = Vector3.new(rawFwd.X, 0, rawFwd.Z)
	flatFwd = if flatFwd.Magnitude > 0.01 then flatFwd.Unit else Vector3.new(0, 0, -1)
	local flatRight = Vector3.new(-flatFwd.Z, 0, flatFwd.X)
	return basePos, flatFwd, flatRight, yaw
end

local function getLivePart(model: Model?, partName: string): BasePart?
	if model and model.Parent then
		local part = model:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function getLivePartPos(model: Model?, partName: string, fallbackPos: Vector3): Vector3
	local part = getLivePart(model, partName)
	if part then
		return part.Position
	end
	return fallbackPos
end

local function getLiveMidHands(model: Model?, fallbackPos: Vector3): Vector3
	if model and model.Parent then
		local lHand = model:FindFirstChild("LeftHand")
		local rHand = model:FindFirstChild("RightHand")
		if lHand and lHand:IsA("BasePart") and rHand and rHand:IsA("BasePart") then
			return (lHand.Position + rHand.Position) * 0.5
		end
		if rHand and rHand:IsA("BasePart") then
			return rHand.Position
		end
	end
	return fallbackPos
end

local function resolveFloor(ctx: SkillContext, pos: Vector3): number
	return VFXToolkit.ResolveFloorY(pos, ctx.ResolveFloorY)
end

local function resolveInitHorizAim(ctx: SkillContext, initBasePos: Vector3, flatFwd: Vector3, defaultDist: number): (Vector3, number)
	if typeof(ctx.TargetPos) == "Vector3" then
		local tPos = ctx.TargetPos :: Vector3
		local flatDelta = Vector3.new(tPos.X - initBasePos.X, 0, tPos.Z - initBasePos.Z)
		if flatDelta.Magnitude > 0.05 then
			return flatDelta.Unit, flatDelta.Magnitude
		end
	end
	return flatFwd, defaultDist
end

local function computeHorizAimFromLaunch(
	launchPos: Vector3,
	targetPos: Vector3?,
	initHorizDir: Vector3,
	defaultDist: number
): (Vector3, number)
	if typeof(targetPos) == "Vector3" then
		local tPos = targetPos :: Vector3
		local flatDelta = Vector3.new(tPos.X - launchPos.X, 0, tPos.Z - launchPos.Z)
		if flatDelta.Magnitude > 0.05 and flatDelta.Unit:Dot(initHorizDir) > 0.20 then
			return flatDelta.Unit, flatDelta.Magnitude
		end
	end
	return initHorizDir, defaultDist
end

local function makeSafePointLight(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = math.clamp(range, 4, 45)
	pl.Brightness = clampBrightness(brightness)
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
	hl.FillTransparency = clampFillTrans(fillTrans)
	hl.OutlineColor = outlineColor
	hl.OutlineTransparency = clamp01(outlineTrans)
	hl.Parent = parent
	return hl
end

local function createContinuousEmitter(
	parent: Instance,
	name: string,
	textureId: string,
	colorSeq: ColorSequence,
	sizeSeq: NumberSequence,
	rate: number,
	lifetime: NumberRange,
	speed: NumberRange,
	lightEmission: number,
	accel: Vector3?,
	spreadAngle: Vector2?,
	brightness: number?
): ParticleEmitter
	local em = Instance.new("ParticleEmitter")
	em.Name = name
	em.Texture = textureId
	em.Color = colorSeq
	em.Size = sizeSeq
	em.Rate = rate
	em.Lifetime = lifetime
	em.Speed = speed
	em.LightEmission = clampEmission(lightEmission)
	em.Brightness = brightness or 3.8
	em.LightInfluence = 0
	em.Drag = 2.4
	em.Acceleration = accel or Vector3.zero
	em.SpreadAngle = spreadAngle or Vector2.new(180, 180)
	em.Rotation = NumberRange.new(0, 360)
	em.RotSpeed = NumberRange.new(-150, 150)
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.08),
		NumberSequenceKeypoint.new(0.55, 0.24),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	em.Enabled = true
	em.Parent = parent
	return em
end

local function spawnGroundedHalfDome(
	parent: Instance,
	groundCenterXZ: Vector3,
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
	local startCF = CFrame.new(groundCenterXZ.X, floorY + startHeight * 0.5, groundCenterXZ.Z)
	local endCF = CFrame.new(groundCenterXZ.X, floorY + endHeight * 0.5, groundCenterXZ.Z)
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

local function startSkillTimeline(
	ctx: SkillContext,
	folderName: string,
	duration: number,
	setupAndGetCallback: (
		effectFolder: Folder,
		scaleUnit: number,
		initBasePos: Vector3,
		initFwd: Vector3,
		initRight: Vector3,
		registerExternal: (inst: Instance) -> (),
		registerEmitter: (em: ParticleEmitter) -> ()
	) -> ((elapsed: number, dt: number) -> (), () -> ())
)
	local effectFolder = Instance.new("Folder")
	effectFolder.Name = folderName
	effectFolder.Parent = ctx.VFXFolder

	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initBasePos, initFwd, initRight, _ = sampleLiveOrigin(ctx)
	local externals: { Instance } = {}
	local emitters: { ParticleEmitter } = {}

	local function registerExternal(inst: Instance)
		table.insert(externals, inst)
	end
	local function registerEmitter(em: ParticleEmitter)
		table.insert(emitters, em)
	end

	local onFrame, onTeardown = setupAndGetCallback(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)

	local startClk = os.clock()
	local lastClk = startClk
	local renderConn: RBXScriptConnection? = nil
	local tornDown = false

	local function teardown()
		if tornDown then
			return
		end
		tornDown = true
		if renderConn and renderConn.Connected then
			renderConn:Disconnect()
		end
		renderConn = nil
		for _, em in ipairs(emitters) do
			if em.Parent then
				em.Enabled = false
			end
		end
		table.clear(emitters)
		onTeardown()
		for _, ext in ipairs(externals) do
			if ext.Parent then
				ext:Destroy()
			end
		end
		table.clear(externals)
		if effectFolder.Parent then
			effectFolder:Destroy()
		end
	end

	effectFolder.AncestryChanged:Connect(function(_child, parent)
		if not parent then
			teardown()
		end
	end)

	if not effectFolder.Parent then
		teardown()
		return
	end

	task.delay(duration + 0.9, teardown)

	renderConn = RunService.RenderStepped:Connect(function()
		local nowClk = os.clock()
		local elapsed = nowClk - startClk
		local dt = math.clamp(nowClk - lastClk, 1 / 240, 0.1)
		lastClk = nowClk

		if not effectFolder.Parent or elapsed >= duration + 0.85 then
			teardown()
			return
		end

		onFrame(elapsed, dt)
	end)
end

-- ============================================================================
-- 4. DB_BROLY — OMEGA BLASTER (3.50s)
-- ============================================================================
local BROLY_DUR = 3.50

local BROLY_STOMP_READY_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.15, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(10, -4, 0),
	Neck = Vector3.new(14, 0, 0),
	LeftShoulder = Vector3.new(20, 0, -42),
	LeftElbow = Vector3.new(58, 0, 0),
	RightShoulder = Vector3.new(26, 0, 42),
	RightElbow = Vector3.new(62, 0, 0),
	LeftHip = Vector3.new(-6, 8, -12),
	LeftKnee = Vector3.new(-22, 0, 0),
	LeftAnkle = Vector3.new(8, 0, 0),
	RightHip = Vector3.new(42, -6, 10),
	RightKnee = Vector3.new(-52, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local BROLY_STOMP_LIFT_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.12, 0),
	Root = Vector3.new(8, 0, 0),
	Waist = Vector3.new(18, -8, 0),
	Neck = Vector3.new(22, 0, 0),
	LeftShoulder = Vector3.new(28, 0, -52),
	LeftElbow = Vector3.new(72, 0, 0),
	RightShoulder = Vector3.new(34, 0, 52),
	RightElbow = Vector3.new(74, 0, 0),
	LeftHip = Vector3.new(-10, 10, -14),
	LeftKnee = Vector3.new(-26, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(68, -8, 12),
	RightKnee = Vector3.new(-76, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local BROLY_STOMP_SLAM_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.52, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(18, 0, 0),
	Neck = Vector3.new(26, 0, 0),
	LeftShoulder = Vector3.new(12, 0, -56),
	LeftElbow = Vector3.new(82, 0, 0),
	RightShoulder = Vector3.new(12, 0, 56),
	RightElbow = Vector3.new(82, 0, 0),
	LeftHip = Vector3.new(30, 14, -20),
	LeftKnee = Vector3.new(-48, 0, 0),
	LeftAnkle = Vector3.new(16, 0, 0),
	RightHip = Vector3.new(28, -14, 20),
	RightKnee = Vector3.new(-46, 0, 0),
	RightAnkle = Vector3.new(16, 0, 0),
})

local BROLY_STOMP_SETTLE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.44, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(14, -14, 0),
	Neck = Vector3.new(18, 12, 0),
	LeftShoulder = Vector3.new(-10, 0, -48),
	LeftElbow = Vector3.new(64, 0, 0),
	RightShoulderPos = Vector3.new(-0.06, 0.04, 0),
	RightShoulder = Vector3.new(84, -8, 34),
	RightElbow = Vector3.new(44, 0, 0),
	RightWrist = Vector3.new(-14, 0, -8),
	LeftHip = Vector3.new(28, 12, -16),
	LeftKnee = Vector3.new(-44, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(-18, -10, 16),
	RightKnee = Vector3.new(-32, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_GEM_CHARGE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.36, 0),
	Root = Vector3.new(6, 0, 0),
	Waist = Vector3.new(12, -24, 0),
	Neck = Vector3.new(12, 22, 0),
	LeftShoulder = Vector3.new(-22, -6, -48),
	LeftElbow = Vector3.new(58, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, 0.08, 0),
	RightShoulder = Vector3.new(148, -12, 24),
	RightElbow = Vector3.new(26, 0, 0),
	RightWrist = Vector3.new(-28, 0, -10),
	LeftHip = Vector3.new(28, 12, -16),
	LeftKnee = Vector3.new(-42, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(-22, -10, 14),
	RightKnee = Vector3.new(-30, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_GEM_COIL_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.32, 0),
	Root = Vector3.new(10, 0, 0),
	Waist = Vector3.new(18, -32, 0),
	Neck = Vector3.new(14, 28, 0),
	LeftShoulder = Vector3.new(-28, -8, -54),
	LeftElbow = Vector3.new(62, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, 0.08, 0.04),
	RightShoulder = Vector3.new(156, -16, 28),
	RightElbow = Vector3.new(32, 0, 0),
	RightWrist = Vector3.new(-30, 0, -12),
	LeftHip = Vector3.new(26, 12, -16),
	LeftKnee = Vector3.new(-40, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-24, -10, 14),
	RightKnee = Vector3.new(-28, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_THROW_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.46, 0),
	Root = Vector3.new(-12, 0, 0),
	Waist = Vector3.new(-28, 18, 0),
	Neck = Vector3.new(16, -16, 0),
	LeftShoulder = Vector3.new(-34, 0, -52),
	LeftElbow = Vector3.new(52, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, 0, -0.12),
	RightShoulder = Vector3.new(42, 12, 10),
	RightElbow = Vector3.new(10, 0, 0),
	RightWrist = Vector3.new(38, 0, 0),
	LeftHip = Vector3.new(44, 8, -12),
	LeftKnee = Vector3.new(-54, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(-30, -8, 12),
	RightKnee = Vector3.new(-26, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_ROAR_FOLLOW_A = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.40, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(12, 0, 0),
	Neck = Vector3.new(22, 0, 0),
	LeftShoulder = Vector3.new(-18, 0, -56),
	LeftElbow = Vector3.new(58, 0, 0),
	RightShoulder = Vector3.new(20, 0, 56),
	RightElbow = Vector3.new(54, 0, 0),
	LeftHip = Vector3.new(32, 12, -16),
	LeftKnee = Vector3.new(-44, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-22, -12, 16),
	RightKnee = Vector3.new(-32, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_ROAR_FOLLOW_B = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.34, 0),
	Root = Vector3.new(6, 0, 0),
	Waist = Vector3.new(22, 0, 0),
	Neck = Vector3.new(28, 0, 0),
	LeftShoulder = Vector3.new(-28, -10, -68),
	LeftElbow = Vector3.new(64, 0, 0),
	RightShoulder = Vector3.new(-28, 10, 68),
	RightElbow = Vector3.new(64, 0, 0),
	LeftHip = Vector3.new(28, 14, -18),
	LeftKnee = Vector3.new(-40, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-18, -14, 18),
	RightKnee = Vector3.new(-32, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = BROLY_STOMP_READY_POSE, HoverY = 0.25, LungeZ = 0 },
	{ Time = 0.26, Pose = BROLY_STOMP_LIFT_POSE, HoverY = 0.55, LungeZ = 0.2 },
	{ Time = 0.42, Pose = BROLY_STOMP_SLAM_POSE, HoverY = 0, LungeZ = -0.35 },
	{ Time = 0.55, Pose = BROLY_STOMP_SETTLE_POSE, HoverY = 0, LungeZ = 0.35 },
	{ Time = 0.85, Pose = BROLY_GEM_CHARGE_POSE, HoverY = 0, LungeZ = 0.90 },
	{ Time = 1.55, Pose = BROLY_GEM_COIL_POSE, HoverY = 0.14, LungeZ = 1.25 },
	{ Time = 1.70, Pose = BROLY_THROW_POSE, HoverY = 0, LungeZ = -1.40 },
	{ Time = 1.76, Pose = BROLY_THROW_POSE, HoverY = 0, LungeZ = -1.40 },
	{ Time = 2.18, Pose = BROLY_ROAR_FOLLOW_A, HoverY = 0, LungeZ = -1.10 },
	{ Time = 2.75, Pose = BROLY_ROAR_FOLLOW_B, HoverY = 0.10, LungeZ = -0.80 },
	{ Time = 3.18, Pose = BROLY_ROAR_FOLLOW_A, HoverY = 0, LungeZ = -0.25 },
	{ Time = 3.50, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeBrolyPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else BROLY_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(BROLY_KEYFRAMES, BROLY_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)

	local breath = math.sin(t * 4.2) * 1.5 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	addOsc(pose, "LeftShoulder", math.sin(t * 3.8) * 1.4 * mask, 0, 0)

	if t >= 0.65 and t <= 1.58 then
		local chargeTremor = math.sin(t * 36) * 1.8 * mask
		addOsc(pose, "RightShoulder", chargeTremor, 0, chargeTremor * 0.4)
		addOsc(pose, "Waist", chargeTremor * 0.45, 0, 0)
	elseif t >= 2.15 and t <= 3.22 then
		local roarVib = math.sin(t * 28) * 1.9 * mask
		addOsc(pose, "Neck", roarVib, 0, 0)
		addOsc(pose, "Waist", roarVib * 0.65, 0, 0)
		addOsc(pose, "LeftShoulder", roarVib * 0.5, 0, -roarVib * 0.4)
		addOsc(pose, "RightShoulder", roarVib * 0.5, 0, roarVib * 0.4)
	end

	return pose, hoverY, lungeZ
end

local function playBrolyVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Broly_OmegaBlaster", BROLY_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)
		local emeraldOuter = Color3.fromRGB(8, 95, 28)
		local emeraldBright = Color3.fromRGB(32, 245, 72)
		local emeraldLime = Color3.fromRGB(130, 255, 165)
		local emeraldCore = Color3.fromRGB(220, 255, 225)

		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 24)

		-- 0.15-2.20s: Broly emerald Highlight + raging emerald Ptc_CursedAuraFlame
		local brolyHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(ctx.UnitModel, emeraldBright, 0.88, emeraldLime, 0.18)
			brolyHL = hl
			registerExternal(hl)
		end

		local auraCarrier = VFXToolkit.MakeSafePart(
			effectFolder,
			"BrolyAuraCarrier",
			Enum.PartType.Ball,
			Vector3.new(0.25, 0.25, 0.25),
			CFrame.new(initBasePos),
			emeraldBright,
			Enum.Material.SmoothPlastic,
			1
		)
		local auraFlameOuter = createContinuousEmitter(
			auraCarrier,
			"BrolyEmeraldAuraFlameOuter",
			VFXAssets.Textures.Ptc_CursedAuraFlame,
			ColorSequence.new(emeraldBright, emeraldOuter),
			NumberSequence.new(2.8 * scaleUnit, 4.4 * scaleUnit),
			34,
			NumberRange.new(0.28, 0.52),
			NumberRange.new(5, 13),
			0.58,
			Vector3.new(0, 12, 0),
			Vector2.new(38, 38)
		)
		local auraFlameCore = createContinuousEmitter(
			auraCarrier,
			"BrolyEmeraldAuraFlameCore",
			VFXAssets.Textures.Ptc_CursedAuraFlame,
			ColorSequence.new(emeraldCore, emeraldLime),
			NumberSequence.new(1.8 * scaleUnit, 2.8 * scaleUnit),
			24,
			NumberRange.new(0.24, 0.44),
			NumberRange.new(4, 11),
			0.66,
			Vector3.new(0, 14, 0),
			Vector2.new(28, 28)
		)
		auraFlameOuter.Enabled = false
		auraFlameCore.Enabled = false
		registerEmitter(auraFlameOuter)
		registerEmitter(auraFlameCore)

		-- Transient phase handles
		local didStomp = false
		local auraActive = false
		local auraCleaned = false

		-- 0.65-1.72s RightHand emerald gem charge
		local gemSwirl: BasePart? = nil
		local gemCore: BasePart? = nil
		local gemLight: PointLight? = nil
		local gemPlasmaEm: ParticleEmitter? = nil
		local gemSpawned = false
		local nextChargeArcClk = 0.68

		-- 1.72-2.20s Hurled emerald orb
		local hurledSwirl: BasePart? = nil
		local hurledCore: BasePart? = nil
		local hurledTrailAnchor: Part? = nil
		local hurledTrailBeam: Beam? = nil
		local hurledSparkEm: ParticleEmitter? = nil
		local hurledSpawned = false
		local throwStartPos = initBasePos + Vector3.new(0, 3 * scaleUnit, 0) + initFwd * (1.2 * scaleUnit)
		local landPos = initBasePos + initAimDir * math.clamp(initTargetDist, 10, 48)
		local landFloorY = resolveFloor(ctx, landPos)

		-- 2.20-2.72s Swelling 3 -> 16-stud colossal sphere
		local swellSwirl: BasePart? = nil
		local swellShell: BasePart? = nil
		local swellCore: BasePart? = nil
		local swellLight: PointLight? = nil
		local swellArcEm: ParticleEmitter? = nil
		local swellSpawned = false
		local nextSwellArcClk = 2.24

		-- 2.72-3.45s Towering 34-stud emerald Mesh_VortexTornado pillar
		local pillarOuter: BasePart? = nil
		local pillarInner: BasePart? = nil
		local pillarCarrier: Part? = nil
		local pillarLight: PointLight? = nil
		local pillarFlameEm: ParticleEmitter? = nil
		local pillarArcEm: ParticleEmitter? = nil
		local pillarHelices: { { StartAnchor: Part, EndAnchor: Part, Beam: Beam, Phase: number } } = {}
		local pillarSpawned = false
		local pillarCleaned = false

		local function cleanupGem()
			if gemPlasmaEm and gemPlasmaEm.Parent then
				gemPlasmaEm.Enabled = false
			end
			if gemSwirl and gemSwirl.Parent then
				gemSwirl:Destroy()
			end
			if gemCore and gemCore.Parent then
				gemCore:Destroy()
			end
			gemSwirl = nil
			gemCore = nil
			gemLight = nil
		end

		local function cleanupHurled()
			if hurledSparkEm and hurledSparkEm.Parent then
				hurledSparkEm.Enabled = false
			end
			if hurledTrailBeam and hurledTrailBeam.Parent then
				hurledTrailBeam.Enabled = false
			end
			if hurledSwirl and hurledSwirl.Parent then
				hurledSwirl:Destroy()
			end
			if hurledCore and hurledCore.Parent then
				hurledCore:Destroy()
			end
			if hurledTrailAnchor and hurledTrailAnchor.Parent then
				hurledTrailAnchor:Destroy()
			end
			hurledSwirl = nil
			hurledCore = nil
			hurledTrailAnchor = nil
			hurledTrailBeam = nil
		end

		local function cleanupSwell()
			if swellArcEm and swellArcEm.Parent then
				swellArcEm.Enabled = false
			end
			if swellSwirl and swellSwirl.Parent then
				swellSwirl:Destroy()
			end
			if swellShell and swellShell.Parent then
				swellShell:Destroy()
			end
			if swellCore and swellCore.Parent then
				swellCore:Destroy()
			end
			swellSwirl = nil
			swellShell = nil
			swellCore = nil
			swellLight = nil
		end

		local function cleanupPillar()
			if pillarCleaned then
				return
			end
			pillarCleaned = true
			if pillarFlameEm and pillarFlameEm.Parent then
				pillarFlameEm.Enabled = false
			end
			if pillarArcEm and pillarArcEm.Parent then
				pillarArcEm.Enabled = false
			end
			if pillarLight then
				pillarLight.Brightness = 0
			end
			if pillarOuter and pillarOuter.Parent then
				pillarOuter.Transparency = 1
			end
			if pillarInner and pillarInner.Parent then
				pillarInner.Transparency = 1
			end
			for _, hx in ipairs(pillarHelices) do
				if hx.Beam.Parent then
					hx.Beam.Enabled = false
				end
			end
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, flatRight, _ = sampleLiveOrigin(ctx)
			local floorY = resolveFloor(ctx, curPos)

			-- 0.15-2.20s: Raging emerald Ptc_CursedAuraFlame + emerald Highlight
			if auraCarrier.Parent then
				auraCarrier.CFrame = CFrame.new(curPos)
			end
			if elapsed >= 0.15 and elapsed <= 2.20 then
				auraActive = true
				auraFlameOuter.Enabled = true
				auraFlameCore.Enabled = true
			elseif auraActive and not auraCleaned then
				auraCleaned = true
				auraFlameOuter.Enabled = false
				auraFlameCore.Enabled = false
			end

			if brolyHL and brolyHL.Parent then
				if elapsed >= 2.20 then
					brolyHL:Destroy()
					brolyHL = nil
				elseif elapsed > 1.90 then
					local fa = clamp01((elapsed - 1.90) / 0.30)
					brolyHL.FillTransparency = 0.88 + 0.12 * fa
					brolyHL.OutlineTransparency = 0.18 + 0.82 * fa
				end
			end

			-- 0.42s: Earth-cracking stomp (Ground_CraterCrack + emerald Mesh_ShockRing + Ptc_ShockRingDust)
			if elapsed >= 0.42 and not didStomp then
				didStomp = true
				local stompGround = Vector3.new(curPos.X, floorY, curPos.Z) + flatRight * (0.45 * scaleUnit)
				VFXToolkit.SpawnDecalPlate(
					effectFolder,
					"BrolyBerserkStompCraterPlate",
					VFXAssets.Textures.Detail_Broly_BerserkStompCrater,
					stompGround + Vector3.new(0, 0.08, 0),
					22 * scaleUnit,
					emeraldBright,
					0.04,
					1.55,
					0
				)
				VFXToolkit.SpawnDecalPlate(
					effectFolder,
					"BrolyStompCraterCrack",
					VFXAssets.Textures.Ground_CraterCrack,
					stompGround + Vector3.new(0, 0.06, 0),
					13.5 * scaleUnit,
					emeraldLime,
					0.12,
					1.35,
					math.random(0, 360)
				)
				VFXToolkit.SpawnVFXMesh(
					effectFolder,
					"Mesh_ShockRing",
					Vector3.new(2.8 * scaleUnit, 0.35, 2.8 * scaleUnit),
					CFrame.new(stompGround + Vector3.new(0, 0.22, 0)),
					emeraldBright,
					Enum.Material.Neon,
					0.22,
					0.42,
					{
						Size = Vector3.new(17.5 * scaleUnit, 0.16, 17.5 * scaleUnit),
						Transparency = 1,
					}
				)
				VFXToolkit.EmitSpriteBurst(effectFolder, stompGround + Vector3.new(0, 0.55, 0), VFXAssets.Textures.Ptc_ShockRingDust, 10, {
					Name = "BrolyStompDust",
					Color = ColorSequence.new(emeraldLime, Color3.fromRGB(205, 212, 218)),
					Size = NumberSequence.new(3.2 * scaleUnit, 9.2 * scaleUnit),
					Speed = NumberRange.new(10, 24),
					Lifetime = NumberRange.new(0.32, 0.54),
					SpreadAngle = Vector2.new(82, 82),
					LightEmission = 0.38,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, stompGround + Vector3.new(0, 0.65, 0), VFXAssets.Textures.Ptc_ElectricArc, 8, {
					Name = "BrolyStompArcs",
					Color = ColorSequence.new(emeraldCore, emeraldBright),
					Size = NumberSequence.new(1.8 * scaleUnit, 0.2),
					Speed = NumberRange.new(12, 26),
					Lifetime = NumberRange.new(0.18, 0.30),
					LightEmission = 0.65,
				})
				local stompLightAnchor = VFXToolkit.MakeSafePart(
					effectFolder,
					"BrolyStompLight",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(stompGround + Vector3.new(0, 1.4, 0)),
					emeraldBright,
					Enum.Material.SmoothPlastic,
					1
				)
				local stompPL = makeSafePointLight(stompLightAnchor, emeraldBright, 24, 1.45)
				TweenService:Create(stompPL, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Brightness = 0,
				}):Play()
			end

			-- 0.65-1.72s: Dense emerald Mesh_SwirlSphere charging in RightHand + emerald lightning arcs
			local rightHandPos = getLivePartPos(
				ctx.UnitModel,
				"RightHand",
				curPos + flatRight * (0.9 * scaleUnit) + Vector3.new(0, 3.2 * scaleUnit, 0)
			)
			if elapsed >= 0.65 and elapsed < 1.72 then
				if not gemSpawned then
					gemSpawned = true
					gemSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.6, 0.6, 0.6) * scaleUnit,
						CFrame.new(rightHandPos),
						emeraldOuter,
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(gemSwirl :: Instance, emeraldBright, 0.88, emeraldCore, 0.06)
					local gc = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.35, 0.35, 0.35) * scaleUnit,
						CFrame.new(rightHandPos),
						emeraldBright,
						Enum.Material.Neon,
						0.14
					)
					gemCore = gc
					gemLight = makeSafePointLight(gc, emeraldBright, 22, 1.45)
					local gp = createContinuousEmitter(
						gc,
						"BrolyGemPlasma",
						VFXAssets.Textures.Canon_BrolyOmegaSphere,
						ColorSequence.new(emeraldCore, emeraldBright),
						NumberSequence.new(1.55 * scaleUnit, 0.2 * scaleUnit),
						30,
						NumberRange.new(0.16, 0.28),
						NumberRange.new(2, 6),
						0.80,
						Vector3.zero,
						Vector2.new(180, 180),
						4.0
					)
					gemPlasmaEm = gp
					registerEmitter(gp)
				end

				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.65, 1.58))
				local swirlDia = (0.70 + 2.30 * growA) * scaleUnit
				local coreDia = (0.38 + 1.25 * growA) * scaleUnit
				if gemSwirl and gemSwirl.Parent then
					gemSwirl.CFrame = CFrame.new(rightHandPos) * CFrame.Angles(elapsed * 8, elapsed * 11, elapsed * 6)
					gemSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if gemCore and gemCore.Parent then
					gemCore.CFrame = CFrame.new(rightHandPos)
					gemCore.Size = Vector3.new(coreDia, coreDia, coreDia)
				end
				if gemLight then
					gemLight.Brightness = clampBrightness(0.75 + 0.65 * growA)
				end

				if elapsed >= nextChargeArcClk and elapsed < 1.68 then
					nextChargeArcClk = elapsed + 0.11
					local jitterStart = rightHandPos + Vector3.new(
						(math.random() - 0.5) * 4.5,
						(math.random() - 0.5) * 4.5,
						(math.random() - 0.5) * 4.5
					) * scaleUnit
					VFXToolkit.SpawnLightningArcs(effectFolder, jitterStart, rightHandPos, {
						ArcCount = 2,
						Color = emeraldBright,
						CoreColor = emeraldCore,
						Width = 0.85 * scaleUnit,
						Jitter = 1.45 * scaleUnit,
						LifeSec = 0.15,
					})
				end
			elseif gemSpawned then
				cleanupGem()
			end

			-- 1.72-2.20s: Hurl emerald orb down into target ground (floorY + 2.2)
			if elapsed >= 1.72 and elapsed < 2.20 then
				if not hurledSpawned then
					hurledSpawned = true
					cleanupGem()

					local horizDir, targetDist = computeHorizAimFromLaunch(rightHandPos, ctx.TargetPos, initAimDir, initTargetDist)
					local throwDist = math.clamp(targetDist, 10, 48)
					throwStartPos = rightHandPos + horizDir * (0.6 * scaleUnit)
					local targetXZ = throwStartPos + horizDir * throwDist
					landFloorY = resolveFloor(ctx, targetXZ)
					landPos = Vector3.new(targetXZ.X, landFloorY + 2.2 * scaleUnit, targetXZ.Z)

					local orbDia = 3.0 * scaleUnit
					hurledSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(orbDia, orbDia, orbDia),
						CFrame.new(throwStartPos),
						emeraldOuter,
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(hurledSwirl :: Instance, emeraldBright, 0.88, emeraldCore, 0.06)
					local hc = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(orbDia * 0.55, orbDia * 0.55, orbDia * 0.55),
						CFrame.new(throwStartPos),
						emeraldBright,
						Enum.Material.Neon,
						0.14
					)
					hurledCore = hc
					makeSafePointLight(hc, emeraldBright, 26, 1.50)

					local hs = createContinuousEmitter(
						hc,
						"BrolyHurledSparks",
						VFXAssets.Textures.Canon_BrolyOmegaSphere,
						ColorSequence.new(emeraldCore, emeraldBright),
						NumberSequence.new(2.2 * scaleUnit, 0.2 * scaleUnit),
						30,
						NumberRange.new(0.14, 0.26),
						NumberRange.new(8, 20),
						0.80,
						Vector3.zero,
						Vector2.new(180, 180),
						4.0
					)
					hurledSparkEm = hs
					registerEmitter(hs)

					local tAnchor = VFXToolkit.MakeSafePart(
						effectFolder,
						"BrolyHurledTrailAnchor",
						Enum.PartType.Block,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(throwStartPos),
						emeraldBright,
						Enum.Material.SmoothPlastic,
						1
					)
					hurledTrailAnchor = tAnchor
					local a0 = Instance.new("Attachment")
					a0.Parent = tAnchor
					local a1 = Instance.new("Attachment")
					a1.Parent = hc
					local tb = Instance.new("Beam")
					tb.Name = "BrolyHurledFlowTrail"
					tb.Attachment0 = a0
					tb.Attachment1 = a1
					tb.Texture = VFXAssets.Textures.Detail_Broly_MeteorFlareTail
					tb.TextureMode = Enum.TextureMode.Wrap
					tb.TextureLength = 8
					tb.TextureSpeed = 4.8
					tb.Width0 = 2.8 * scaleUnit
					tb.Width1 = 5.2 * scaleUnit
					tb.FaceCamera = true
					tb.LightEmission = 0.78
					tb.Brightness = 4.2
					tb.LightInfluence = 0
					tb.Color = ColorSequence.new(emeraldBright, emeraldCore)
					tb.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.86),
						NumberSequenceKeypoint.new(0.4, 0.20),
						NumberSequenceKeypoint.new(1, 0.12),
					})
					tb.Parent = hc
					hurledTrailBeam = tb

					local launchDir = (landPos - throwStartPos)
					local dirUnit = if launchDir.Magnitude > 0.05 then launchDir.Unit else horizDir
					VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_ShockRing",
						Vector3.new(2.8 * scaleUnit, 0.3, 2.8 * scaleUnit),
						CFrame.lookAt(throwStartPos, throwStartPos + dirUnit) * CFrame.Angles(math.rad(90), 0, 0),
						emeraldLime,
						Enum.Material.Neon,
						0.25,
						0.24,
						{
							Size = Vector3.new(8.2 * scaleUnit, 0.16, 8.2 * scaleUnit),
							Transparency = 1,
						}
					)
				end

				local flyA = clamp01((elapsed - 1.72) / 0.48)
				local easedA = flyA * flyA * (1.5 - 0.5 * flyA)
				local curOrbPos = throwStartPos:Lerp(landPos, easedA)
				local moveDir = (landPos - throwStartPos)
				local dUnit = if moveDir.Magnitude > 0.05 then moveDir.Unit else initAimDir

				if hurledSwirl and hurledSwirl.Parent then
					hurledSwirl.CFrame = CFrame.new(curOrbPos) * CFrame.Angles(elapsed * 11, elapsed * 14, elapsed * 8)
				end
				if hurledCore and hurledCore.Parent then
					hurledCore.CFrame = CFrame.lookAt(curOrbPos, curOrbPos + dUnit)
				end
				if hurledTrailAnchor and hurledTrailAnchor.Parent then
					local tailDist = math.min(9.0 * scaleUnit, (curOrbPos - throwStartPos).Magnitude + 0.5)
					hurledTrailAnchor.CFrame = CFrame.lookAt(curOrbPos - dUnit * tailDist, curOrbPos)
				end
			elseif hurledSpawned then
				cleanupHurled()
			end

			-- 2.20-2.72s: Orb swells rapidly from 3 -> colossal 16-stud emerald sphere
			if elapsed >= 2.20 and elapsed < 2.72 then
				if not swellSpawned then
					swellSpawned = true
					cleanupHurled()
					if not hurledSpawned then
						local horizDir, targetDist = computeHorizAimFromLaunch(curPos, ctx.TargetPos, initAimDir, initTargetDist)
						local targetXZ = curPos + horizDir * math.clamp(targetDist, 10, 48)
						landFloorY = resolveFloor(ctx, targetXZ)
						landPos = Vector3.new(targetXZ.X, landFloorY + 2.2 * scaleUnit, targetXZ.Z)
					end

					local groundTouch = Vector3.new(landPos.X, landFloorY, landPos.Z)
					VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_ShockRing",
						Vector3.new(4.0 * scaleUnit, 0.35, 4.0 * scaleUnit),
						CFrame.new(groundTouch + Vector3.new(0, 0.22, 0)),
						emeraldBright,
						Enum.Material.Neon,
						0.22,
						0.40,
						{
							Size = Vector3.new(19 * scaleUnit, 0.16, 19 * scaleUnit),
							Transparency = 1,
						}
					)
					VFXToolkit.EmitSpriteBurst(effectFolder, groundTouch + Vector3.new(0, 0.55, 0), VFXAssets.Textures.Ptc_ShockRingDust, 10, {
						Name = "BrolyOrbTouchdownDust",
						Color = ColorSequence.new(emeraldLime, Color3.fromRGB(205, 212, 220)),
						Size = NumberSequence.new(3.0 * scaleUnit, 8.8 * scaleUnit),
						Speed = NumberRange.new(12, 26),
						Lifetime = NumberRange.new(0.28, 0.48),
						SpreadAngle = Vector2.new(82, 82),
						LightEmission = 0.40,
					})

					swellSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(3.0, 3.0, 3.0) * scaleUnit,
						CFrame.new(landPos),
						emeraldOuter,
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(swellSwirl :: Instance, emeraldBright, 0.88, emeraldCore, 0.06)
					swellShell = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(2.7, 2.7, 2.7) * scaleUnit,
						CFrame.new(landPos),
						emeraldBright,
						Enum.Material.ForceField,
						0.16
					)
					local sc = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(1.6, 1.6, 1.6) * scaleUnit,
						CFrame.new(landPos),
						emeraldCore,
						Enum.Material.Neon,
						0.14
					)
					swellCore = sc
					swellLight = makeSafePointLight(sc, emeraldBright, 36, 1.55)
					local sa = createContinuousEmitter(
						sc,
						"BrolySwellElectricArcs",
						VFXAssets.Textures.Canon_BrolyOmegaSphere,
						ColorSequence.new(emeraldCore, emeraldBright),
						NumberSequence.new(3.8 * scaleUnit, 0.5 * scaleUnit),
						32,
						NumberRange.new(0.16, 0.28),
						NumberRange.new(10, 24),
						0.80,
						Vector3.zero,
						Vector2.new(180, 180),
						4.0
					)
					swellArcEm = sa
					registerEmitter(sa)
				end

				local swellA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 2.20, 2.72))
				local pulse = math.sin(elapsed * 44) * 0.40 * scaleUnit
				local curDia = (3.0 + 13.0 * swellA) * scaleUnit + pulse
				local centerY = landFloorY + math.max(2.2, 2.2 + 5.0 * swellA) * scaleUnit
				local curCenter = Vector3.new(landPos.X, centerY, landPos.Z)

				if swellSwirl and swellSwirl.Parent then
					swellSwirl.CFrame = CFrame.new(curCenter) * CFrame.Angles(elapsed * 7, elapsed * 12, elapsed * 5)
					swellSwirl.Size = Vector3.new(curDia, curDia, curDia)
				end
				if swellShell and swellShell.Parent then
					swellShell.CFrame = CFrame.new(curCenter)
					swellShell.Size = Vector3.new(curDia * 0.92, curDia * 0.92, curDia * 0.92)
				end
				if swellCore and swellCore.Parent then
					swellCore.CFrame = CFrame.new(curCenter)
					swellCore.Size = Vector3.new(curDia * 0.52, curDia * 0.52, curDia * 0.52)
				end
				if swellLight then
					swellLight.Brightness = clampBrightness(1.05 + 0.55 * swellA)
				end

				if elapsed >= nextSwellArcClk then
					nextSwellArcClk = elapsed + 0.09
					local r = curDia * 0.58
					local pA = curCenter + Vector3.new((math.random() - 0.5) * 2 * r, (math.random() - 0.3) * r, (math.random() - 0.5) * 2 * r)
					local pB = curCenter + Vector3.new((math.random() - 0.5) * 2 * r, (math.random() - 0.3) * r, (math.random() - 0.5) * 2 * r)
					VFXToolkit.SpawnLightningArcs(effectFolder, pA, pB, {
						ArcCount = 2,
						Color = emeraldBright,
						CoreColor = emeraldCore,
						Width = 1.15 * scaleUnit,
						Jitter = 2.0 * scaleUnit,
						LifeSec = 0.14,
					})
				end
			elseif swellSpawned then
				cleanupSwell()
			end

			-- 2.72-3.45s: Towering emerald Mesh_VortexTornado + SakugaHitFlash + Colossal AnimeDetonation
			if elapsed >= 2.72 and elapsed <= 3.45 then
				if not pillarSpawned then
					pillarSpawned = true
					cleanupSwell()
					cleanupHurled()

					local targetGround = Vector3.new(landPos.X, landFloorY, landPos.Z)
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, targetGround + Vector3.new(0, 4.5 * scaleUnit, 0), emeraldBright, 2.5 * scaleUnit)
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.new(targetGround + Vector3.new(0, 17 * scaleUnit, 0)),
						VFXAssets.Textures.Detail_Broly_EmeraldVolcanoPlume,
						28 * scaleUnit,
						40 * scaleUnit,
						{
							Name = "BrolyEmeraldVolcanoPlumeCard",
							Color = emeraldBright,
							DeepRimColor = emeraldCore,
							CrossPlanes = true,
							Brightness = 4.4,
							StartScale = 0.68,
							EndScale = 1.32,
							SpinDegPerSec = 34,
							LifeSec = 1.25,
							StartTransparency = 0.04,
						}
					)
					VFXToolkit.SpawnAnimeDetonation(effectFolder, targetGround, {
						Radius = 19 * scaleUnit,
						PrimaryColor = emeraldBright,
						SecondaryColor = emeraldCore,
						LifeSec = 1.25,
						RockCount = 10,
						LightningCount = 8,
						PlumeHeight = 38 * scaleUnit,
					})
					VFXToolkit.EmitSpriteBurst(effectFolder, targetGround + Vector3.new(0, 4.5 * scaleUnit, 0), VFXAssets.Textures.Canon_BrolyOmegaSphere, 8, {
						Name = "BrolyEruptionOmegaStars",
						Color = ColorSequence.new(emeraldCore, emeraldBright),
						Size = NumberSequence.new(7.5 * scaleUnit, 22.0 * scaleUnit),
						Speed = NumberRange.new(12, 34),
						Lifetime = NumberRange.new(0.28, 0.48),
						LightEmission = 0.80,
						Brightness = 4.0,
					})

					pillarOuter = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_VortexTornado",
						Vector3.new(12 * scaleUnit, 8 * scaleUnit, 12 * scaleUnit),
						CFrame.new(targetGround.X, landFloorY + 4 * scaleUnit, targetGround.Z),
						emeraldBright,
						Enum.Material.Neon,
						0.28
					)
					pillarInner = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_VortexTornado",
						Vector3.new(7.5 * scaleUnit, 8 * scaleUnit, 7.5 * scaleUnit),
						CFrame.new(targetGround.X, landFloorY + 4 * scaleUnit, targetGround.Z),
						emeraldCore,
						Enum.Material.Neon,
						0.34
					)

					local pCarrier = VFXToolkit.MakeSafePart(
						effectFolder,
						"BrolyPillarCarrier",
						Enum.PartType.Ball,
						Vector3.new(0.25, 0.25, 0.25),
						CFrame.new(targetGround + Vector3.new(0, 8 * scaleUnit, 0)),
						emeraldBright,
						Enum.Material.SmoothPlastic,
						1
					)
					pillarCarrier = pCarrier
					pillarLight = makeSafePointLight(pCarrier, emeraldBright, 42, 1.60)
					local pf = createContinuousEmitter(
						pCarrier,
						"BrolyPillarAuraFlame",
						VFXAssets.Textures.Ptc_CursedAuraFlame,
						ColorSequence.new(emeraldCore, emeraldBright),
						NumberSequence.new(5.5 * scaleUnit, 8.2 * scaleUnit),
						42,
						NumberRange.new(0.32, 0.56),
						NumberRange.new(16, 36),
						0.66,
						Vector3.new(0, 24, 0),
						Vector2.new(35, 35)
					)
					local pa = createContinuousEmitter(
						pCarrier,
						"BrolyPillarSparks",
						VFXAssets.Textures.Ptc_ElectricArc,
						ColorSequence.new(emeraldCore, emeraldLime),
						NumberSequence.new(3.0 * scaleUnit, 0.4 * scaleUnit),
						32,
						NumberRange.new(0.18, 0.34),
						NumberRange.new(14, 30),
						0.68,
						Vector3.new(0, 18, 0)
					)
					pillarFlameEm = pf
					pillarArcEm = pa
					registerEmitter(pf)
					registerEmitter(pa)

					-- 4 spiraling Beam_EnergySpiral strands wrapping up the 34-stud tornado
					for i = 1, 4 do
						local phase = (i - 1) * (math.pi * 0.5)
						local sA = VFXToolkit.MakeSafePart(
							effectFolder,
							"PillarHelixBot_" .. tostring(i),
							Enum.PartType.Ball,
							Vector3.new(0.15, 0.15, 0.15),
							CFrame.new(targetGround),
							emeraldBright,
							Enum.Material.SmoothPlastic,
							1
						)
						local eA = VFXToolkit.MakeSafePart(
							effectFolder,
							"PillarHelixTop_" .. tostring(i),
							Enum.PartType.Ball,
							Vector3.new(0.15, 0.15, 0.15),
							CFrame.new(targetGround + Vector3.new(0, 34 * scaleUnit, 0)),
							emeraldCore,
							Enum.Material.SmoothPlastic,
							1
						)
						local a0 = Instance.new("Attachment")
						a0.Parent = sA
						local a1 = Instance.new("Attachment")
						a1.Parent = eA
						local sb = Instance.new("Beam")
						sb.Name = "PillarEnergySpiral_" .. tostring(i)
						sb.Attachment0 = a0
						sb.Attachment1 = a1
						sb.Texture = VFXAssets.Textures.Beam_EnergySpiral
						sb.TextureMode = Enum.TextureMode.Wrap
						sb.TextureLength = 12
						sb.TextureSpeed = 5.0
						sb.Width0 = 2.8 * scaleUnit
						sb.Width1 = 3.6 * scaleUnit
						sb.Segments = 20
						sb.FaceCamera = true
						sb.LightEmission = 0.66
						sb.LightInfluence = 0
						sb.Color = ColorSequence.new(emeraldBright, emeraldCore)
						sb.Transparency = NumberSequence.new(0.16)
						sb.Parent = sA
						table.insert(pillarHelices, {
							StartAnchor = sA,
							EndAnchor = eA,
							Beam = sb,
							Phase = phase,
						})
					end
				end

				local eruptA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 2.72, 2.90))
				local fadeA = VFXToolkit.SubProgress(elapsed, 3.16, 3.45)
				local curH = lerpNum(8.0, 34.0, eruptA) * scaleUnit
				local curDia = lerpNum(9.0, 14.5, eruptA) * (1 - 0.35 * fadeA) * scaleUnit
				local spinAngle = (elapsed - 2.72) * 14.0

				if pillarOuter and pillarOuter.Parent then
					pillarOuter.Size = Vector3.new(curDia, curH, curDia)
					pillarOuter.CFrame = CFrame.new(landPos.X, landFloorY + curH * 0.5, landPos.Z)
						* CFrame.Angles(0, spinAngle, 0)
					pillarOuter.Transparency = lerpNum(0.28, 1, fadeA)
				end
				if pillarInner and pillarInner.Parent then
					pillarInner.Size = Vector3.new(curDia * 0.60, curH * 1.02, curDia * 0.60)
					pillarInner.CFrame = CFrame.new(landPos.X, landFloorY + curH * 0.51, landPos.Z)
						* CFrame.Angles(0, -spinAngle * 1.35, 0)
					pillarInner.Transparency = lerpNum(0.34, 1, fadeA)
				end
				if pillarCarrier and pillarCarrier.Parent then
					pillarCarrier.CFrame = CFrame.new(landPos.X, landFloorY + curH * 0.25, landPos.Z)
				end
				if pillarLight then
					pillarLight.Brightness = clampBrightness(1.60 * (1 - fadeA))
				end
				if pillarFlameEm then
					pillarFlameEm.Enabled = elapsed < 3.22
				end
				if pillarArcEm then
					pillarArcEm.Enabled = elapsed < 3.20
				end

				for _, hx in ipairs(pillarHelices) do
					local botAng = spinAngle * 0.9 + hx.Phase
					local topAng = botAng + math.pi * 1.4
					local botR = curDia * 0.44
					local topR = curDia * 0.64
					local botPos = Vector3.new(
						landPos.X + math.cos(botAng) * botR,
						landFloorY + 0.5 * scaleUnit,
						landPos.Z + math.sin(botAng) * botR
					)
					local topPos = Vector3.new(
						landPos.X + math.cos(topAng) * topR,
						landFloorY + curH,
						landPos.Z + math.sin(topAng) * topR
					)
					local dir = topPos - botPos
					local dUnit = if dir.Magnitude > 0.05 then dir.Unit else Vector3.yAxis
					local lookUp = if math.abs(dUnit.Y) > 0.98 then initFwd else Vector3.yAxis
					if hx.StartAnchor.Parent then
						hx.StartAnchor.CFrame = CFrame.lookAt(botPos, botPos + dUnit, lookUp)
					end
					if hx.EndAnchor.Parent then
						hx.EndAnchor.CFrame = CFrame.lookAt(topPos, topPos + dUnit, lookUp)
					end
					if hx.Beam.Parent then
						local amp = 4.6 * scaleUnit * (1 - fadeA * 0.6)
						hx.Beam.CurveSize0 = math.sin(elapsed * 12 + hx.Phase) * amp
						hx.Beam.CurveSize1 = -math.cos(elapsed * 12 + hx.Phase) * amp
						hx.Beam.Transparency = NumberSequence.new(lerpNum(0.16, 1, fadeA))
					end
				end
			elseif pillarSpawned then
				cleanupPillar()
			end
		end

		local function onTeardown()
			cleanupGem()
			cleanupHurled()
			cleanupSwell()
			cleanupPillar()
			if brolyHL and brolyHL.Parent then
				brolyHL:Destroy()
				brolyHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- 5. DB_BROLY_EVO — FULL POWER LSSJ: GIGANTIC ROAR (3.80s)
-- ============================================================================
local BROLY_EVO_DUR = 3.80

local BROLY_EVO_ROAR_PEAK = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.52, 0),
	Root = Vector3.new(6, 0, 0),
	Waist = Vector3.new(24, 0, 0),
	Neck = Vector3.new(38, 0, 0),
	LeftShoulder = Vector3.new(-58, -14, -52),
	LeftElbow = Vector3.new(24, 0, 0),
	RightShoulder = Vector3.new(-58, 14, 52),
	RightElbow = Vector3.new(24, 0, 0),
	LeftHip = Vector3.new(32, 16, -22),
	LeftKnee = Vector3.new(-46, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(32, -16, 22),
	RightKnee = Vector3.new(-46, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local BROLY_EVO_ROAR_SURGE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.50, 0),
	Root = Vector3.new(8, 0, 0),
	Waist = Vector3.new(26, 0, 0),
	Neck = Vector3.new(40, 0, 0),
	LeftShoulder = Vector3.new(-62, -16, -58),
	LeftElbow = Vector3.new(20, 0, 0),
	RightShoulder = Vector3.new(-62, 16, 58),
	RightElbow = Vector3.new(20, 0, 0),
	LeftHip = Vector3.new(34, 16, -22),
	LeftKnee = Vector3.new(-46, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(34, -16, 22),
	RightKnee = Vector3.new(-46, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local BROLY_EVO_COIL_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.58, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(18, 0, 0),
	Neck = Vector3.new(30, 0, 0),
	LeftShoulder = Vector3.new(-54, -10, -44),
	LeftElbow = Vector3.new(34, 0, 0),
	RightShoulder = Vector3.new(-54, 10, 44),
	RightElbow = Vector3.new(34, 0, 0),
	LeftHip = Vector3.new(38, 14, -20),
	LeftKnee = Vector3.new(-56, 0, 0),
	LeftAnkle = Vector3.new(18, 0, 0),
	RightHip = Vector3.new(38, -14, 20),
	RightKnee = Vector3.new(-56, 0, 0),
	RightAnkle = Vector3.new(18, 0, 0),
})

local BROLY_EVO_FIRE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.46, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-22, 0, 0),
	Neck = Vector3.new(28, 0, 0),
	LeftShoulder = Vector3.new(-48, -18, -60),
	LeftElbow = Vector3.new(28, 0, 0),
	RightShoulder = Vector3.new(-48, 18, 60),
	RightElbow = Vector3.new(28, 0, 0),
	LeftHip = Vector3.new(42, 12, -18),
	LeftKnee = Vector3.new(-52, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(-28, -12, 18),
	RightKnee = Vector3.new(-28, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_EVO_RECOIL_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.44, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-18, 0, 0),
	Neck = Vector3.new(22, 0, 0),
	LeftShoulder = Vector3.new(-42, -16, -64),
	LeftElbow = Vector3.new(32, 0, 0),
	RightShoulder = Vector3.new(-42, 16, 64),
	RightElbow = Vector3.new(32, 0, 0),
	LeftHip = Vector3.new(38, 12, -18),
	LeftKnee = Vector3.new(-48, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-26, -12, 18),
	RightKnee = Vector3.new(-28, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local BROLY_EVO_RECOVER_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.26, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(8, 0, 0),
	Neck = Vector3.new(6, 0, 0),
	LeftShoulder = Vector3.new(-22, 0, -40),
	LeftElbow = Vector3.new(46, 0, 0),
	RightShoulder = Vector3.new(-22, 0, 40),
	RightElbow = Vector3.new(46, 0, 0),
	LeftHip = Vector3.new(22, 8, -12),
	LeftKnee = Vector3.new(-32, 0, 0),
	RightHip = Vector3.new(-16, -8, 12),
	RightKnee = Vector3.new(-24, 0, 0),
})

local BROLY_EVO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = BROLY_EVO_ROAR_PEAK, HoverY = 0, LungeZ = 0 },
	{ Time = 0.32, Pose = BROLY_EVO_ROAR_PEAK, HoverY = 0, LungeZ = 0 },
	{ Time = 1.15, Pose = BROLY_EVO_ROAR_SURGE, HoverY = 0.12, LungeZ = 0.25 },
	{ Time = 1.70, Pose = BROLY_EVO_COIL_POSE, HoverY = 0, LungeZ = 0.90 },
	{ Time = 1.80, Pose = BROLY_EVO_FIRE_POSE, HoverY = 0, LungeZ = -1.20 },
	{ Time = 2.48, Pose = BROLY_EVO_RECOIL_POSE, HoverY = 0, LungeZ = -1.00 },
	{ Time = 3.15, Pose = BROLY_EVO_RECOIL_POSE, HoverY = 0, LungeZ = -0.80 },
	{ Time = 3.48, Pose = BROLY_EVO_RECOVER_POSE, HoverY = 0, LungeZ = -0.20 },
	{ Time = 3.80, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeBrolyEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else BROLY_EVO_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(BROLY_EVO_KEYFRAMES, BROLY_EVO_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)

	local breath = math.sin(t * 4.5) * 1.6 * mask
	addOsc(pose, "Waist", breath, 0, 0)

	if t >= 0.25 and t <= 1.72 then
		local roarShake = math.sin(t * 34) * 1.9 * mask
		addOsc(pose, "Neck", roarShake, 0, 0)
		addOsc(pose, "LeftShoulder", roarShake * 0.6, 0, -roarShake * 0.4)
		addOsc(pose, "RightShoulder", roarShake * 0.6, 0, roarShake * 0.4)
	elseif t >= 1.80 and t <= 3.16 then
		local beamShake = math.sin(t * 48) * 2.1 * mask
		addOsc(pose, "Neck", beamShake, math.cos(t * 36) * 0.9 * mask, 0)
		addOsc(pose, "Waist", -beamShake * 0.55, 0, 0)
		addOsc(pose, "LeftShoulder", beamShake * 0.5, 0, 0)
		addOsc(pose, "RightShoulder", beamShake * 0.5, 0, 0)
	end

	return pose, hoverY, lungeZ
end

local function playBrolyEvoVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Broly_Evo_GiganticRoar", BROLY_EVO_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		_initRight,
		registerExternal,
		registerEmitter
	)
		local lssjCore = Color3.fromHex("#FEF9C3")
		local lssjGold = Color3.fromHex("#FACC15")
		local lssjEmerald = Color3.fromHex("#22C55E")
		local lssjDeep = Color3.fromHex("#16A34A")

		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 28)

		local evoHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(ctx.UnitModel, lssjEmerald, 0.88, lssjGold, 0.16)
			evoHL = hl
			registerExternal(hl)
		end

		-- 0.10-1.78s (and tapering at beam end): Roaring emerald-gold Ptc_CursedAuraFlame
		local auraCarrier = VFXToolkit.MakeSafePart(
			effectFolder,
			"BrolyEvoAuraCarrier",
			Enum.PartType.Ball,
			Vector3.new(0.25, 0.25, 0.25),
			CFrame.new(initBasePos),
			lssjEmerald,
			Enum.Material.SmoothPlastic,
			1
		)
		local auraEmeraldEm = createContinuousEmitter(
			auraCarrier,
			"BrolyEvoAuraEmeraldFlame",
			VFXAssets.Textures.Ptc_CursedAuraFlame,
			ColorSequence.new(lssjEmerald, lssjDeep),
			NumberSequence.new(3.2 * scaleUnit, 5.2 * scaleUnit),
			38,
			NumberRange.new(0.28, 0.50),
			NumberRange.new(6, 15),
			0.60,
			Vector3.new(0, 14, 0),
			Vector2.new(40, 40)
		)
		local auraGoldEm = createContinuousEmitter(
			auraCarrier,
			"BrolyEvoAuraGoldFlame",
			VFXAssets.Textures.Ptc_CursedAuraFlame,
			ColorSequence.new(lssjCore, lssjGold),
			NumberSequence.new(2.0 * scaleUnit, 3.4 * scaleUnit),
			24,
			NumberRange.new(0.22, 0.42),
			NumberRange.new(5, 13),
			0.65,
			Vector3.new(0, 16, 0),
			Vector2.new(30, 30)
		)
		auraEmeraldEm.Enabled = false
		auraGoldEm.Enabled = false
		registerEmitter(auraEmeraldEm)
		registerEmitter(auraGoldEm)

		-- 0.10-1.78s: Glowing mouth charge orb at Head front offset
		local mouthSwirl: BasePart? = nil
		local mouthCore: Part? = nil
		local mouthLight: PointLight? = nil
		local mouthArcEm: ParticleEmitter? = nil
		local mouthOrbSpawned = false

		-- 1.15-1.78s: 4 angled Mesh_SpaceTear dimensional rifts + FX_SpaceShatter bursts
		local spaceRifts: { { Part: BasePart, Offset: Vector3, RollRad: number, BaseSize: Vector3 } } = {}
		local riftsSpawned = false
		local riftsCleaned = false
		local didShatterBurst1 = false
		local didShatterBurst2 = false

		-- 1.80-3.15s: Colossal strictly horizontal (Y = 0) Mouth Cannon
		local beamHandle: VFXToolkit.EnergyBeamHandle? = nil
		local beamWindCones: { BasePart } = {}
		local beamStarted = false
		local beamEnded = false
		local nextWakeClk = 1.80
		local wakeStepIdx = 0
		local placedWakeScorchAtTarget = false

		local didDetonate = false
		local lastLaunchPos = initBasePos + Vector3.new(0, 2.0 * scaleUnit, 0) + initAimDir * (1.2 * scaleUnit)
		local lastHorizDir = initAimDir
		local lastTargetDist = initTargetDist

		local function sampleMouthChargePos(curPos: Vector3, flatFwd: Vector3): Vector3
			local headPart = getLivePart(ctx.UnitModel, "Head")
			if headPart then
				local lv = headPart.CFrame.LookVector
				return headPart.Position + lv * (1.05 * scaleUnit)
			end
			return curPos + flatFwd * (1.05 * scaleUnit) + Vector3.new(0, 2.0 * scaleUnit, 0)
		end

		local function cleanupMouthOrb()
			if mouthArcEm and mouthArcEm.Parent then
				mouthArcEm.Enabled = false
			end
			if mouthSwirl and mouthSwirl.Parent then
				mouthSwirl:Destroy()
			end
			if mouthCore and mouthCore.Parent then
				mouthCore:Destroy()
			end
			mouthSwirl = nil
			mouthCore = nil
			mouthLight = nil
		end

		local function cleanupRifts()
			if riftsCleaned then
				return
			end
			riftsCleaned = true
			for _, r in ipairs(spaceRifts) do
				if r.Part.Parent then
					r.Part:Destroy()
				end
			end
			table.clear(spaceRifts)
		end

		local function cleanupBeam()
			if beamHandle then
				beamHandle:Destroy(0.24)
				beamHandle = nil
			end
			for _, cone in ipairs(beamWindCones) do
				if cone.Parent then
					TweenService:Create(cone, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Size = Vector3.new(0.2, 0.2, 0.2),
						Transparency = 1,
					}):Play()
					Debris:AddItem(cone, 0.26)
				end
			end
			table.clear(beamWindCones)
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, flatRight, _ = sampleLiveOrigin(ctx)
			local headPos = getLivePartPos(ctx.UnitModel, "Head", curPos + Vector3.new(0, 2.0 * scaleUnit, 0))

			if auraCarrier.Parent then
				auraCarrier.CFrame = CFrame.new(curPos)
			end

			if elapsed >= 0.10 and elapsed <= 3.12 then
				local isPeakCharge = elapsed <= 1.78
				auraEmeraldEm.Enabled = true
				auraGoldEm.Enabled = true
				auraEmeraldEm.Rate = if isPeakCharge then 40 else 24
				auraGoldEm.Rate = if isPeakCharge then 26 else 14
			else
				auraEmeraldEm.Enabled = false
				auraGoldEm.Enabled = false
			end

			if evoHL and evoHL.Parent then
				if elapsed >= 3.22 then
					evoHL:Destroy()
					evoHL = nil
				elseif elapsed > 2.92 then
					local fa = clamp01((elapsed - 2.92) / 0.30)
					evoHL.FillTransparency = 0.88 + 0.12 * fa
					evoHL.OutlineTransparency = 0.16 + 0.84 * fa
				end
			end

			-- 0.10-1.78s: Glowing mouth charge orb at Head front offset
			if elapsed >= 0.10 and elapsed < 1.80 then
				local mouthPos = sampleMouthChargePos(curPos, flatFwd)
				if not mouthOrbSpawned then
					mouthOrbSpawned = true
					mouthSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.6, 0.6, 0.6) * scaleUnit,
						CFrame.new(mouthPos),
						Color3.fromRGB(8, 95, 28),
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(mouthSwirl :: Instance, lssjEmerald, 0.88, lssjCore, 0.06)
					local mc = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.32, 0.32, 0.32) * scaleUnit,
						CFrame.new(mouthPos),
						lssjCore,
						Enum.Material.Neon,
						0.12
					)
					mouthCore = mc
					mouthLight = makeSafePointLight(mc, lssjEmerald, 26, 1.48)
					local ma = createContinuousEmitter(
						mc,
						"BrolyMouthElectricArc",
						VFXAssets.Textures.Ptc_ElectricArc,
						ColorSequence.new(lssjCore, lssjEmerald),
						NumberSequence.new(1.55 * scaleUnit, 0.25 * scaleUnit),
						34,
						NumberRange.new(0.14, 0.24),
						NumberRange.new(4, 12),
						0.80,
						Vector3.zero,
						Vector2.new(180, 180),
						4.0
					)
					mouthArcEm = ma
					registerEmitter(ma)
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.lookAt(mouthPos + flatFwd * (1.4 * scaleUnit), mouthPos + flatFwd * (14 * scaleUnit)),
						VFXAssets.Textures.Detail_BrolyEvo_MouthRoarAperture,
						11 * scaleUnit,
						11 * scaleUnit,
						{
							Name = "BrolyEvoMouthRoarCard",
							Color = lssjCore,
							DeepRimColor = lssjEmerald,
							Brightness = 4.2,
							StartScale = 0.55,
							EndScale = 1.32,
							SpinDegPerSec = 95,
							LifeSec = 1.68,
							StartTransparency = 0.04,
						}
					)
				end

				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.10, 1.72))
				local swirlDia = (0.65 + 2.35 * growA) * scaleUnit
				local coreDia = (0.35 + 1.25 * growA) * scaleUnit
				if mouthSwirl and mouthSwirl.Parent then
					mouthSwirl.CFrame = CFrame.new(mouthPos) * CFrame.Angles(elapsed * 9, elapsed * 13, elapsed * 7)
					mouthSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if mouthCore and mouthCore.Parent then
					mouthCore.CFrame = CFrame.new(mouthPos)
					mouthCore.Size = Vector3.new(coreDia, coreDia, coreDia)
				end
				if mouthLight then
					mouthLight.Brightness = clampBrightness(0.80 + 0.68 * growA)
				end
			elseif mouthOrbSpawned then
				cleanupMouthOrb()
			end

			-- 1.15-1.78s: 4 angled Mesh_SpaceTear dimensional rifts + FX_SpaceShatter bursts
			if elapsed >= 1.15 and elapsed <= 1.79 then
				local mouthPos = sampleMouthChargePos(curPos, flatFwd)
				local shatterCenter = mouthPos + flatFwd * (0.9 * scaleUnit)
				if not riftsSpawned then
					riftsSpawned = true
					local riftSpecs = {
						{ Off = Vector3.new(-1.5, 1.1, 0.2), Roll = 26, Scale = 1.15, Col = lssjEmerald },
						{ Off = Vector3.new(1.6, 0.9, 0.3), Roll = -34, Scale = 1.05, Col = lssjGold },
						{ Off = Vector3.new(-1.1, -1.0, 0.2), Roll = -66, Scale = 0.95, Col = lssjCore },
						{ Off = Vector3.new(1.3, -0.8, 0.25), Roll = 72, Scale = 1.00, Col = lssjEmerald },
					}
					for _, spec in ipairs(riftSpecs) do
						local worldOff = flatRight * (spec.Off.X * scaleUnit)
							+ Vector3.new(0, spec.Off.Y * scaleUnit, 0)
							+ flatFwd * (spec.Off.Z * scaleUnit)
						local baseSz = Vector3.new(4.2, 0.45, 0.95) * (spec.Scale * scaleUnit)
						local rPart = VFXToolkit.SpawnVFXMesh(
							effectFolder,
							"Mesh_SpaceTear",
							baseSz * 0.25,
							CFrame.lookAt(shatterCenter + worldOff, shatterCenter + worldOff + flatFwd)
								* CFrame.Angles(0, 0, math.rad(spec.Roll)),
							spec.Col,
							Enum.Material.Neon,
							0.22
						)
						table.insert(spaceRifts, {
							Part = rPart,
							Offset = spec.Off * scaleUnit,
							RollRad = math.rad(spec.Roll),
							BaseSize = baseSz,
						})
					end
				end

				if not didShatterBurst1 then
					didShatterBurst1 = true
					VFXToolkit.EmitSpriteBurst(effectFolder, shatterCenter, VFXAssets.Textures.Canon_DimensionGlassShatter, 8, {
						Name = "BrolyMouthSpaceShatter1",
						Color = ColorSequence.new(Color3.fromRGB(35, 255, 80), Color3.fromRGB(165, 95, 255)),
						Size = NumberSequence.new(2.2 * scaleUnit, 7.6 * scaleUnit),
						Speed = NumberRange.new(4, 12),
						Lifetime = NumberRange.new(0.24, 0.44),
						LightEmission = 0.80,
						Brightness = 4.2,
					})
				end
				if elapsed >= 1.48 and not didShatterBurst2 then
					didShatterBurst2 = true
					VFXToolkit.EmitSpriteBurst(effectFolder, shatterCenter, VFXAssets.Textures.Canon_DimensionGlassShatter, 10, {
						Name = "BrolyMouthSpaceShatter2",
						Color = ColorSequence.new(Color3.fromRGB(125, 245, 255), Color3.fromRGB(35, 255, 80)),
						Size = NumberSequence.new(2.8 * scaleUnit, 9.2 * scaleUnit),
						Speed = NumberRange.new(6, 16),
						Lifetime = NumberRange.new(0.22, 0.38),
						LightEmission = 0.82,
						Brightness = 4.2,
					})
				end

				local tearGrow = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.15, 1.55))
				local tearFade = VFXToolkit.SubProgress(elapsed, 1.70, 1.79)
				for idx, r in ipairs(spaceRifts) do
					if r.Part.Parent then
						local jitter = math.sin(elapsed * 44 + idx * 1.7) * 0.16 * scaleUnit
						local worldOff = flatRight * (r.Offset.X + jitter)
							+ Vector3.new(0, r.Offset.Y, 0)
							+ flatFwd * r.Offset.Z
						local rPos = shatterCenter + worldOff
						r.Part.CFrame = CFrame.lookAt(rPos, rPos + flatFwd) * CFrame.Angles(0, 0, r.RollRad)
						r.Part.Size = r.BaseSize * (0.28 + 0.85 * tearGrow)
						r.Part.Transparency = lerpNum(0.20, 1, tearFade)
					end
				end
			elseif riftsSpawned then
				cleanupRifts()
			end

			-- 1.80-3.15s: 6-Layer Colossal Mouth Cannon cleanly +2.4 studs IN FRONT of Broly's jaw (ZERO head clipping!)
			if elapsed >= 1.80 and elapsed < 3.15 then
				cleanupMouthOrb()
				cleanupRifts()

				local horizDir, targetDist = computeHorizAimFromLaunch(headPos, ctx.TargetPos, initAimDir, initTargetDist)
				local launchPos = headPos + horizDir * (2.4 * scaleUnit)
				local beamLen = math.clamp(targetDist + 8, 28, 86)
				local endPos = launchPos + horizDir * beamLen

				lastLaunchPos = launchPos
				lastHorizDir = horizDir
				lastTargetDist = targetDist

				if not beamStarted then
					beamStarted = true
					beamHandle = VFXToolkit.SpawnEnergyBeam3Layer(effectFolder, launchPos, endPos, {
						CoreRadius = 1.85 * scaleUnit,
						JacketRadius = 3.55 * scaleUnit,
						CoreColor = lssjCore,
						JacketColor = Color3.fromRGB(35, 255, 80),
						HelixColor = lssjGold,
						LightningColor = Color3.fromRGB(35, 255, 80),
						FlowTexture = VFXAssets.Textures.Detail_BrolyEvo_PrismaticRiftStream,
						SpiralTexture = VFXAssets.Textures.Beam_EnergySpiral,
						LightRange = 32,
						LightBrightness = 1.50,
						RingInterval = 0.12,
						ResolveFloorY = function(p)
							return resolveFloor(ctx, p)
						end,
						WithGroundTrench = true,
						WithImpactGrind = true,
					})
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, launchPos + horizDir * (0.9 * scaleUnit), Color3.fromRGB(35, 255, 80), 1.9 * scaleUnit)
					VFXToolkit.EmitSpriteBurst(effectFolder, launchPos + horizDir * (1.2 * scaleUnit), VFXAssets.Textures.Ptc_ImpactStarBurst, 14, {
						Name = "GiganticRoarMuzzleBurst",
						Color = ColorSequence.new(lssjCore, Color3.fromRGB(35, 255, 80)),
						Size = NumberSequence.new(5.2 * scaleUnit, 0),
						Speed = NumberRange.new(22, 44),
						Lifetime = NumberRange.new(0.20, 0.36),
						SpreadAngle = Vector2.new(38, 38),
						LightEmission = 0.80,
						Brightness = 4.0,
					})

					for idx, frac in ipairs({ 0.22, 0.44, 0.68, 0.88 }) do
						local coneDia = (8.8 - idx * 0.65) * scaleUnit
						local cPos = launchPos + horizDir * (beamLen * frac)
						local cone = VFXToolkit.SpawnVFXMesh(
							effectFolder,
							"Mesh_WindCone",
							Vector3.new(coneDia, coneDia, 3.8 * scaleUnit),
							CFrame.lookAt(cPos, cPos + horizDir),
							if idx % 2 == 1 then lssjEmerald else lssjGold,
							Enum.Material.Neon,
							0.38
						)
						table.insert(beamWindCones, cone)
					end
				end

				if beamHandle then
					beamHandle:Update(launchPos, endPos, elapsed)
				end

				local coneFracs = { 0.22, 0.44, 0.68, 0.88 }
				for idx, cone in ipairs(beamWindCones) do
					if cone.Parent then
						local frac = coneFracs[idx] or 0.5
						local cPos = launchPos + horizDir * (beamLen * frac)
						local pulseDia = (8.8 - idx * 0.65) * scaleUnit * (1 + math.sin(elapsed * 26 + idx) * 0.12)
						cone.CFrame = CFrame.lookAt(cPos, cPos + horizDir) * CFrame.Angles(0, 0, elapsed * 7.0 + idx)
						cone.Size = Vector3.new(pulseDia, pulseDia, 3.8 * scaleUnit)
					end
				end

				-- Blazing ground wake Ground_ScorchMark decals + Ptc_ShockRingDust along floor path
				if elapsed >= nextWakeClk and elapsed < 3.04 then
					nextWakeClk = elapsed + 0.16
					wakeStepIdx += 1
					local clampedTargetDist = math.clamp(targetDist, 14, 76)
					local prog = clamp01((elapsed - 1.80) / 1.12)
					local wakeDist = math.min(beamLen * 0.90, lerpNum(4.5 * scaleUnit, clampedTargetDist, prog))
					local wakeXZ = launchPos + horizDir * wakeDist
					local wakeFloor = resolveFloor(ctx, wakeXZ)
					local yawDeg = math.deg(math.atan2(-horizDir.X, -horizDir.Z))

					VFXToolkit.SpawnDecalPlate(
						effectFolder,
						"GiganticRoarWakeScorch_" .. tostring(wakeStepIdx),
						VFXAssets.Textures.Ground_ScorchMark,
						Vector3.new(wakeXZ.X, wakeFloor + 0.05, wakeXZ.Z),
						9.5 * scaleUnit,
						Color3.new(1, 1, 1),
						0.22,
						1.25,
						yawDeg
					)
					if math.abs(wakeDist - clampedTargetDist) <= 6.5 * scaleUnit then
						placedWakeScorchAtTarget = true
					end
					VFXToolkit.EmitSpriteBurst(
						effectFolder,
						Vector3.new(wakeXZ.X, wakeFloor + 0.45, wakeXZ.Z),
						VFXAssets.Textures.Ptc_ShockRingDust,
						6,
						{
							Name = "GiganticRoarWakeDust_" .. tostring(wakeStepIdx),
							Color = ColorSequence.new(lssjCore, lssjEmerald),
							Size = NumberSequence.new(2.8 * scaleUnit, 7.6 * scaleUnit),
							Speed = NumberRange.new(12, 26),
							Lifetime = NumberRange.new(0.28, 0.46),
							SpreadAngle = Vector2.new(82, 35),
							LightEmission = 0.42,
						}
					)
				end
			elseif beamStarted and not beamEnded then
				beamEnded = true
				cleanupBeam()
			end

			-- 3.10s: Massive Full-Power Emerald Sakuga Detonation (PlumeHeight = 44)
			if elapsed >= 3.10 and not didDetonate then
				didDetonate = true
				cleanupMouthOrb()
				cleanupRifts()

				local detDist = math.clamp(lastTargetDist, 14, 76)
				local detXZ = lastLaunchPos + lastHorizDir * detDist
				local detFloorY = resolveFloor(ctx, detXZ)
				local groundPos = Vector3.new(detXZ.X, detFloorY, detXZ.Z)

				VFXToolkit.SpawnDecalPlate(
					effectFolder,
					"BrolyEvoSeaOfFireGroundPlate",
					VFXAssets.Textures.Detail_BrolyEvo_SeaOfFireGround,
					groundPos + Vector3.new(0, 0.08, 0),
					46 * scaleUnit,
					Color3.fromRGB(35, 255, 80),
					0.04,
					1.65,
					0
				)
				VFXToolkit.SpawnSakugaHitFlash(effectFolder, Vector3.new(detXZ.X, lastLaunchPos.Y, detXZ.Z), Color3.fromRGB(35, 255, 80), 2.8 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 22 * scaleUnit,
					PrimaryColor = Color3.fromRGB(35, 255, 80),
					SecondaryColor = lssjGold,
					LifeSec = 1.30,
					RockCount = 12,
					LightningCount = 8,
					PlumeHeight = 44 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(
					effectFolder,
					Vector3.new(detXZ.X, lastLaunchPos.Y, detXZ.Z),
					VFXAssets.Textures.Canon_DimensionGlassShatter,
					10,
					{
						Name = "GiganticRoarDetShatter",
						Color = ColorSequence.new(lssjCore, Color3.fromRGB(35, 255, 80)),
						Size = NumberSequence.new(4.5 * scaleUnit, 18.5 * scaleUnit),
						Speed = NumberRange.new(10, 26),
						Lifetime = NumberRange.new(0.28, 0.52),
						LightEmission = 0.80,
						Brightness = 4.0,
					}
				)
			end
		end

		local function onTeardown()
			cleanupMouthOrb()
			cleanupRifts()
			cleanupBeam()
			if evoHL and evoHL.Parent then
				evoHL:Destroy()
				evoHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- 6. DB_VEGITO_CRAFT — SPIRIT SWORD -> FINAL KAMEHAMEHA (3.80s)
-- ============================================================================
local VEGITO_DUR = 3.80

local VEGITO_BLITZ_START_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.25, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-14, -22, 0),
	Neck = Vector3.new(10, 20, 0),
	LeftShoulder = Vector3.new(-22, 0, -28),
	LeftElbow = Vector3.new(44, 0, 0),
	RightShoulder = Vector3.new(34, -12, 16),
	RightElbow = Vector3.new(64, 0, 0),
	LeftHip = Vector3.new(32, 6, -8),
	LeftKnee = Vector3.new(-42, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-24, -6, 8),
	RightKnee = Vector3.new(-26, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local VEGITO_STAB_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.35, 0),
	Root = Vector3.new(-12, 0, 0),
	Waist = Vector3.new(-16, -24, 0),
	Neck = Vector3.new(12, 24, 0),
	LeftShoulder = Vector3.new(-30, 0, -34),
	LeftElbow = Vector3.new(48, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, 0, -0.10),
	RightShoulder = Vector3.new(90, 0, 4),
	RightElbow = Vector3.new(4, 0, 0),
	RightWrist = Vector3.new(-6, 0, 0),
	LeftHip = Vector3.new(42, 6, -8),
	LeftKnee = Vector3.new(-48, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-30, -6, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local VEGITO_UPSLASH_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.26, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(18, 16, 0),
	Neck = Vector3.new(12, -16, 0),
	LeftShoulder = Vector3.new(-34, 0, -48),
	LeftElbow = Vector3.new(36, 0, 0),
	RightShoulderPos = Vector3.new(-0.06, 0.06, -0.06),
	RightShoulder = Vector3.new(165, 8, 12),
	RightElbow = Vector3.new(6, 0, 0),
	RightWrist = Vector3.new(-14, 0, 0),
	LeftHip = Vector3.new(36, 8, -10),
	LeftKnee = Vector3.new(-42, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-24, -8, 10),
	RightKnee = Vector3.new(-28, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local VEGITO_FLIP_TUCK_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.15, 0),
	Root = Vector3.zero,
	Waist = Vector3.new(-22, 0, 0),
	Neck = Vector3.new(-16, 0, 0),
	LeftShoulder = Vector3.new(48, 12, -22),
	LeftElbow = Vector3.new(88, 0, 0),
	RightShoulder = Vector3.new(48, -12, 22),
	RightElbow = Vector3.new(88, 0, 0),
	LeftHip = Vector3.new(54, 4, -8),
	LeftKnee = Vector3.new(-82, 0, 0),
	RightHip = Vector3.new(54, -4, 8),
	RightKnee = Vector3.new(-82, 0, 0),
})

local VEGITO_FINAL_FLASH_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.18, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(10, 0, 0),
	Neck = Vector3.new(-6, 0, 0),
	LeftShoulderPos = Vector3.new(0.06, 0.04, 0),
	LeftShoulder = Vector3.new(6, 0, -84),
	LeftElbow = Vector3.new(8, 0, 0),
	LeftWrist = Vector3.new(0, 0, -18),
	RightShoulderPos = Vector3.new(-0.06, 0.04, 0),
	RightShoulder = Vector3.new(6, 0, 84),
	RightElbow = Vector3.new(8, 0, 0),
	RightWrist = Vector3.new(0, 0, 18),
	LeftHip = Vector3.new(18, 8, -12),
	LeftKnee = Vector3.new(-28, 0, 0),
	RightHip = Vector3.new(-14, -8, 12),
	RightKnee = Vector3.new(-22, 0, 0),
})

local VEGITO_FINAL_FLASH_SURGE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.16, 0),
	Root = Vector3.new(6, 0, 0),
	Waist = Vector3.new(14, 0, 0),
	Neck = Vector3.new(-8, 0, 0),
	LeftShoulderPos = Vector3.new(0.06, 0.04, 0),
	LeftShoulder = Vector3.new(4, -12, -84),
	LeftElbow = Vector3.new(10, 0, 0),
	LeftWrist = Vector3.new(0, 0, -20),
	RightShoulderPos = Vector3.new(-0.06, 0.04, 0),
	RightShoulder = Vector3.new(4, 12, 84),
	RightElbow = Vector3.new(10, 0, 0),
	RightWrist = Vector3.new(0, 0, 20),
	LeftHip = Vector3.new(18, 8, -12),
	LeftKnee = Vector3.new(-28, 0, 0),
	RightHip = Vector3.new(-14, -8, 12),
	RightKnee = Vector3.new(-22, 0, 0),
})

local VEGITO_KAME_CUP_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.30, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-10, -42, 0),
	Neck = Vector3.new(8, 42, 0),
	LeftShoulderPos = Vector3.new(0.18, -0.06, -0.10),
	LeftShoulder = Vector3.new(28, -48, 20),
	LeftElbow = Vector3.new(112, 0, 0),
	LeftWrist = Vector3.new(16, -62, 18),
	RightShoulderPos = Vector3.new(-0.08, -0.08, 0.06),
	RightShoulder = Vector3.new(-26, -24, 18),
	RightElbow = Vector3.new(114, 0, 0),
	RightWrist = Vector3.new(16, 64, -18),
	LeftHip = Vector3.new(30, 8, -10),
	LeftKnee = Vector3.new(-42, 0, 0),
	RightHip = Vector3.new(-22, -8, 10),
	RightKnee = Vector3.new(-30, 0, 0),
})

local VEGITO_FIRE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.30, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-16, 0, 0),
	Neck = Vector3.new(14, 0, 0),
	LeftShoulderPos = Vector3.new(0.12, 0, -0.12),
	LeftShoulder = Vector3.new(92, 12, 6),
	LeftElbow = Vector3.new(4, 0, 0),
	LeftWrist = Vector3.new(74, -16, 12),
	RightShoulderPos = Vector3.new(-0.12, 0, -0.12),
	RightShoulder = Vector3.new(92, -12, -6),
	RightElbow = Vector3.new(4, 0, 0),
	RightWrist = Vector3.new(74, 16, -12),
	LeftHip = Vector3.new(34, 6, -8),
	LeftKnee = Vector3.new(-40, 0, 0),
	RightHip = Vector3.new(-26, -6, 8),
	RightKnee = Vector3.new(-24, 0, 0),
})

local VEGITO_COCKY_CROSS_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.12, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(4, -16, 0),
	Neck = Vector3.new(-4, 16, 0),
	LeftShoulderPos = Vector3.new(0.10, 0, -0.08),
	LeftShoulder = Vector3.new(34, -44, 24),
	LeftElbow = Vector3.new(94, 0, 0),
	RightShoulderPos = Vector3.new(-0.10, 0, -0.08),
	RightShoulder = Vector3.new(38, 44, -24),
	RightElbow = Vector3.new(94, 0, 0),
	LeftHip = Vector3.new(14, 6, -6),
	LeftKnee = Vector3.new(-18, 0, 0),
	RightHip = Vector3.new(-10, -6, 6),
	RightKnee = Vector3.new(-16, 0, 0),
})

local VEGITO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = VEGITO_BLITZ_START_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 0.32, Pose = VEGITO_STAB_POSE, HoverY = 0.25, LungeZ = -3.80 },
	{ Time = 0.46, Pose = VEGITO_STAB_POSE, HoverY = 0.28, LungeZ = -3.80 },
	{ Time = 0.62, Pose = VEGITO_UPSLASH_POSE, HoverY = 0.55, LungeZ = -3.80 },
	{ Time = 0.90, Pose = VEGITO_UPSLASH_POSE, HoverY = 0.45, LungeZ = -3.40 },
	{ Time = 1.12, Pose = VEGITO_FLIP_TUCK_POSE, HoverY = 2.60, LungeZ = 0.40 },
	{ Time = 1.35, Pose = VEGITO_FINAL_FLASH_POSE, HoverY = 3.60, LungeZ = 2.60 },
	{ Time = 1.72, Pose = VEGITO_FINAL_FLASH_SURGE, HoverY = 3.60, LungeZ = 2.60 },
	{ Time = 2.02, Pose = VEGITO_KAME_CUP_POSE, HoverY = 3.40, LungeZ = 2.60 },
	{ Time = 2.10, Pose = VEGITO_FIRE_POSE, HoverY = 3.20, LungeZ = 1.40 },
	{ Time = 2.65, Pose = VEGITO_FIRE_POSE, HoverY = 3.20, LungeZ = 1.65 },
	{ Time = 3.18, Pose = VEGITO_FIRE_POSE, HoverY = 3.00, LungeZ = 1.80 },
	{ Time = 3.48, Pose = VEGITO_COCKY_CROSS_POSE, HoverY = 1.20, LungeZ = 0.50 },
	{ Time = 3.80, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeVegitoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else VEGITO_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(VEGITO_KEYFRAMES, VEGITO_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local ratio = totalDur / VEGITO_DUR
	local mask = entryExitEnvelope(t, totalDur)

	-- Smooth 360-degree backward somersault pitch on Root.X during 0.92-1.34s
	local flipStart = 0.92 * ratio
	local flipEnd = 1.34 * ratio
	if t >= flipStart and t <= flipEnd then
		local flipAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, flipStart, flipEnd))
		pose.Root *= CFrame.Angles(flipAlpha * math.pi * 2, 0, 0)
	end

	local breath = math.sin(t * 4.8) * 1.3 * mask
	addOsc(pose, "Waist", breath, 0, 0)

	if t >= 1.35 * ratio and t <= 2.04 * ratio then
		local chargeVib = math.sin(t * 36) * 1.4 * mask
		addOsc(pose, "LeftShoulder", chargeVib, 0, 0)
		addOsc(pose, "RightShoulder", chargeVib, 0, 0)
	elseif t >= 2.10 * ratio and t <= 3.18 * ratio then
		local recoil = math.sin(t * 46) * 1.6 * mask
		addOsc(pose, "LeftShoulder", recoil, 0, 0)
		addOsc(pose, "RightShoulder", recoil, 0, 0)
		addOsc(pose, "Waist", -recoil * 0.5, 0, 0)
	end

	return pose, hoverY, lungeZ
end

local function playVegitoVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Vegito_Craft_FinalKamehameha", VEGITO_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)
		local swordGold = Color3.fromRGB(255, 205, 20)
		local swordCore = Color3.fromRGB(255, 240, 145)
		local swordWhite = Color3.fromRGB(255, 250, 215)
		local ssbDeep = Color3.fromRGB(0, 65, 235)
		local ssbGlow = Color3.fromRGB(0, 195, 255)
		local ssbJacket = Color3.fromRGB(0, 125, 255)
		local ssbCore = Color3.fromRGB(220, 245, 255)

		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 26)
		local bladeRight = Vector3.new(-initAimDir.Z, 0, initAimDir.X)

		local vegitoHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(ctx.UnitModel, swordGold, 0.88, swordWhite, 0.18)
			vegitoHL = hl
			registerExternal(hl)
		end

		-- 0.10-0.92s: 18-stud golden Mesh_EnergyBlade Spirit Sword
		local swordOuter: BasePart? = nil
		local swordInner: BasePart? = nil
		local swordHL: Highlight? = nil
		local swordLight: PointLight? = nil
		local swordRibbon: Beam? = nil
		local swordHiltAtt: Attachment? = nil
		local swordTipAtt: Attachment? = nil
		local swordSparkEm: ParticleEmitter? = nil
		local swordSpawned = false
		local swordCleaned = false
		local didStabFlash = false
		local didUpSlashWave = false

		-- 1.35-1.75s: Final Flash wide T-arms golden orbs + lightning arcs
		local ffLeftSwirl: BasePart? = nil
		local ffLeftCore: BasePart? = nil
		local ffRightSwirl: BasePart? = nil
		local ffRightCore: BasePart? = nil
		local ffLight: PointLight? = nil
		local ffSpawned = false
		local nextFFArcClk = 1.36

		-- 1.75-2.10s: SSB Kamehameha orb ringed with gold lightning
		local kameSwirl: BasePart? = nil
		local kameCore: BasePart? = nil
		local kameLight: PointLight? = nil
		local kamePlasmaEm: ParticleEmitter? = nil
		local kameGoldArcEm: ParticleEmitter? = nil
		local kameOrbSpawned = false
		local nextKameArcClk = 1.76

		-- 2.10-3.18s: Colossal strictly horizontal (Y = 0) 6-layer SSB Final Kamehameha + gold helices
		local finalKameHandle: VFXToolkit.EnergyBeamHandle? = nil
		local beamCones: { BasePart } = {}
		local beamStarted = false
		local beamEnded = false
		local nextWakeClk = 2.14

		local didDetonate = false
		local lastLaunchPos = initBasePos + Vector3.new(0, 3.4 * scaleUnit, 0) + initAimDir * (1.4 * scaleUnit)
		local lastHorizDir = initAimDir
		local lastTargetDist = initTargetDist

		local function cleanupSword()
			if swordCleaned then
				return
			end
			swordCleaned = true
			if swordSparkEm and swordSparkEm.Parent then
				swordSparkEm.Enabled = false
			end
			if swordRibbon and swordRibbon.Parent then
				swordRibbon.Enabled = false
			end
			if swordHL and swordHL.Parent then
				swordHL:Destroy()
			end
			swordHL = nil
			if swordOuter and swordOuter.Parent then
				swordOuter:Destroy()
			end
			if swordInner and swordInner.Parent then
				swordInner:Destroy()
			end
			swordOuter = nil
			swordInner = nil
			swordLight = nil
		end

		local function cleanupFinalFlashOrbs()
			if ffLeftSwirl and ffLeftSwirl.Parent then
				ffLeftSwirl:Destroy()
			end
			if ffLeftCore and ffLeftCore.Parent then
				ffLeftCore:Destroy()
			end
			if ffRightSwirl and ffRightSwirl.Parent then
				ffRightSwirl:Destroy()
			end
			if ffRightCore and ffRightCore.Parent then
				ffRightCore:Destroy()
			end
			ffLeftSwirl = nil
			ffLeftCore = nil
			ffRightSwirl = nil
			ffRightCore = nil
			ffLight = nil
		end

		local function cleanupKameOrb()
			if kamePlasmaEm and kamePlasmaEm.Parent then
				kamePlasmaEm.Enabled = false
			end
			if kameGoldArcEm and kameGoldArcEm.Parent then
				kameGoldArcEm.Enabled = false
			end
			if kameSwirl and kameSwirl.Parent then
				kameSwirl:Destroy()
			end
			if kameCore and kameCore.Parent then
				kameCore:Destroy()
			end
			kameSwirl = nil
			kameCore = nil
			kameLight = nil
		end

		local function fadeFinalKameBeam()
			if finalKameHandle then
				local handleRef = finalKameHandle
				finalKameHandle = nil
				handleRef:Destroy(0.24)
			end
			local ti = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			for _, cone in ipairs(beamCones) do
				if cone.Parent then
					TweenService:Create(cone, ti, {
						Size = Vector3.new(0.2, 0.2, 0.2),
						Transparency = 1,
					}):Play()
					Debris:AddItem(cone, 0.26)
				end
			end
			table.clear(beamCones)
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, flatRight, _ = sampleLiveOrigin(ctx)
			local lHandPos = getLivePartPos(ctx.UnitModel, "LeftHand", curPos - flatRight * (1.8 * scaleUnit) + Vector3.new(0, 0.5 * scaleUnit, 0))
			local rHandPos = getLivePartPos(ctx.UnitModel, "RightHand", curPos + flatRight * (1.8 * scaleUnit) + Vector3.new(0, 0.5 * scaleUnit, 0))
			local handMid = getLiveMidHands(ctx.UnitModel, curPos + flatFwd * (1.6 * scaleUnit) + Vector3.new(0, 0.3 * scaleUnit, 0))

			-- Vegito Highlight color shift & clean early fade/destroy
			if vegitoHL and vegitoHL.Parent then
				if elapsed >= 3.25 then
					vegitoHL:Destroy()
					vegitoHL = nil
				else
					if elapsed >= 1.75 then
						vegitoHL.FillColor = ssbGlow
						vegitoHL.OutlineColor = swordGold
					end
					if elapsed > 2.92 then
						local fa = clamp01((elapsed - 2.92) / 0.33)
						vegitoHL.FillTransparency = 0.88 + 0.12 * fa
						vegitoHL.OutlineTransparency = 0.18 + 0.82 * fa
					end
				end
			end

			-- 0.10-0.92s: 18-stud golden Mesh_EnergyBlade Spirit Sword (sharp X chord aligned in stab-to-slash plane)
			if elapsed >= 0.10 and elapsed < 0.92 then
				if not swordSpawned then
					swordSpawned = true
					local initBladeCF = CFrame.fromMatrix(rHandPos + initAimDir * (2.0 * scaleUnit), bladeRight, initAimDir)
						* CFrame.Angles(0, math.pi * 0.5, 0)
					local sOuter = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_EnergyBlade",
						Vector3.new(2.1 * scaleUnit, 4.0 * scaleUnit, 0.72 * scaleUnit),
						initBladeCF,
						swordGold,
						Enum.Material.ForceField,
						0.16
					)
					swordOuter = sOuter
					swordInner = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_EnergyBlade",
						Vector3.new(1.05 * scaleUnit, 3.8 * scaleUnit, 0.36 * scaleUnit),
						initBladeCF,
						swordCore,
						Enum.Material.ForceField,
						0.14
					)
					swordHL = makeSafeHighlight(sOuter, swordGold, 0.88, swordWhite, 0.06)
					swordLight = makeSafePointLight(sOuter, swordGold, 26, 1.40)

					local hAtt = Instance.new("Attachment")
					hAtt.Position = Vector3.new(0, -2.0 * scaleUnit, 0)
					hAtt.Parent = sOuter
					swordHiltAtt = hAtt
					local tAtt = Instance.new("Attachment")
					tAtt.Position = Vector3.new(0, 2.0 * scaleUnit, 0)
					tAtt.Parent = sOuter
					swordTipAtt = tAtt

					local sr = Instance.new("Beam")
					sr.Name = "SpiritSwordSlashRibbon"
					sr.Attachment0 = hAtt
					sr.Attachment1 = tAtt
					sr.Texture = VFXAssets.Textures.Detail_Vegito_SpiritSwordPierceWave
					sr.TextureMode = Enum.TextureMode.Stretch
					sr.Width0 = 2.0 * scaleUnit
					sr.Width1 = 3.2 * scaleUnit
					sr.FaceCamera = true
					sr.LightEmission = 0.78
					sr.LightInfluence = 0
					sr.Brightness = 3.8
					sr.Color = ColorSequence.new(swordWhite, swordGold)
					sr.Transparency = NumberSequence.new(0.16)
					sr.Parent = sOuter
					swordRibbon = sr

					local ss = createContinuousEmitter(
						sOuter,
						"SpiritSwordSparks",
						VFXAssets.Textures.Ptc_SparkStreak,
						ColorSequence.new(swordWhite, swordGold),
						NumberSequence.new(1.25 * scaleUnit, 0),
						30,
						NumberRange.new(0.16, 0.30),
						NumberRange.new(5, 14),
						0.78,
						nil,
						nil,
						3.8
					)
					swordSparkEm = ss
					registerEmitter(ss)
				end

				local lenGrow = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.10, 0.28))
				local curLen = (4.0 + 14.0 * lenGrow) * scaleUnit -- 18 studs!
				local fadeA = VFXToolkit.SubProgress(elapsed, 0.80, 0.92)
				local widthPulse = 1 + math.sin(elapsed * 28) * 0.06

				local bladeDir: Vector3
				if elapsed < 0.46 then
					bladeDir = initAimDir
				elseif elapsed < 0.64 then
					local slashA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.46, 0.62))
					local midDir = (initAimDir * 0.72 + Vector3.new(0, 0.70, 0)).Unit
					local skyDir = (Vector3.new(0, 0.98, 0) - initAimDir * 0.18).Unit
					if slashA < 0.5 then
						bladeDir = initAimDir:Lerp(midDir, slashA * 2).Unit
					else
						bladeDir = midDir:Lerp(skyDir, (slashA - 0.5) * 2).Unit
					end
				else
					bladeDir = (Vector3.new(0, 0.98, 0) - initAimDir * 0.18).Unit
				end

				local bladeCF = CFrame.fromMatrix(rHandPos + bladeDir * (curLen * 0.5), bladeRight, bladeDir)
					* CFrame.Angles(0, math.pi * 0.5, 0)
				if swordOuter and swordOuter.Parent then
					swordOuter.CFrame = bladeCF
					swordOuter.Size = Vector3.new(2.1 * scaleUnit * widthPulse, curLen, 0.72 * scaleUnit)
					swordOuter.Transparency = lerpNum(0.22, 1, fadeA)
				end
				if swordInner and swordInner.Parent then
					swordInner.CFrame = bladeCF
					swordInner.Size = Vector3.new(1.05 * scaleUnit * widthPulse, curLen * 0.95, 0.36 * scaleUnit)
					swordInner.Transparency = lerpNum(0.14, 1, fadeA)
				end
				if swordHiltAtt and swordTipAtt then
					swordHiltAtt.Position = Vector3.new(0, -curLen * 0.46, 0)
					swordTipAtt.Position = Vector3.new(0, curLen * 0.48, 0)
				end
				if swordHL and swordHL.Parent then
					swordHL.FillTransparency = lerpNum(0.88, 1, fadeA)
					swordHL.OutlineTransparency = lerpNum(0.16, 1, fadeA)
				end
				if swordLight then
					swordLight.Brightness = clampBrightness(1.40 * (1 - fadeA))
				end
				if swordSparkEm then
					swordSparkEm.Enabled = elapsed < 0.80
				end

				-- 0.32s: Piercing stab burst at blade tip
				if elapsed >= 0.32 and not didStabFlash then
					didStabFlash = true
					local stabTip = rHandPos + initAimDir * (math.min(18 * scaleUnit, math.max(8 * scaleUnit, initTargetDist)))
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, stabTip, swordGold, 1.55 * scaleUnit)
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.lookAt(stabTip, stabTip + initAimDir),
						VFXAssets.Textures.Detail_Vegito_SpiritSwordPierceWave,
						15 * scaleUnit,
						15 * scaleUnit,
						{
							Name = "VegitoSpiritSwordPierceCard",
							Color = swordGold,
							DeepRimColor = swordWhite,
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 0.70,
							EndScale = 1.38,
							LifeSec = 0.65,
							StartTransparency = 0.04,
						}
					)
					VFXToolkit.EmitSpriteBurst(effectFolder, stabTip, VFXAssets.Textures.Canon_VegitoSpiritBlade, 3, {
						Name = "SpiritSwordCanonStab",
						Color = ColorSequence.new(swordWhite, swordGold),
						Size = NumberSequence.new(6.8 * scaleUnit, 11.2 * scaleUnit),
						Speed = NumberRange.new(0.5, 2.0),
						Lifetime = NumberRange.new(0.22, 0.36),
						LightEmission = 0.80,
						Brightness = 4.2,
					})
					VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_ShockRing",
						Vector3.new(2.4 * scaleUnit, 0.30, 2.4 * scaleUnit),
						CFrame.lookAt(stabTip, stabTip + initAimDir) * CFrame.Angles(math.rad(90), 0, 0),
						swordCore,
						Enum.Material.Neon,
						0.18,
						0.26,
						{
							Size = Vector3.new(9.2 * scaleUnit, 0.14, 9.2 * scaleUnit),
							Transparency = 1,
						}
					)
					VFXToolkit.EmitSpriteBurst(effectFolder, stabTip, VFXAssets.Textures.Ptc_ImpactStarBurst, 12, {
						Name = "SpiritSwordStabBurst",
						Color = ColorSequence.new(swordWhite, swordGold),
						Size = NumberSequence.new(3.6 * scaleUnit, 0),
						Speed = NumberRange.new(16, 36),
						Lifetime = NumberRange.new(0.18, 0.32),
						LightEmission = 0.80,
						Brightness = 3.8,
					})
				end

				-- 0.60s: Upward vertical SpawnSlashWave3D gold crescent + Canon_VegitoSpiritBlade
				if elapsed >= 0.60 and not didUpSlashWave then
					didUpSlashWave = true
					local slashOrigin = rHandPos + initAimDir * (1.8 * scaleUnit)
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, slashOrigin + initAimDir * (3.2 * scaleUnit), swordGold, 1.75 * scaleUnit)
					VFXToolkit.EmitSpriteBurst(effectFolder, slashOrigin + initAimDir * (4.0 * scaleUnit), VFXAssets.Textures.Canon_VegitoSpiritBlade, 4, {
						Name = "SpiritSwordCanonSlash",
						Color = ColorSequence.new(swordWhite, swordGold),
						Size = NumberSequence.new(8.2 * scaleUnit, 13.5 * scaleUnit),
						Speed = NumberRange.new(2.0, 6.0),
						Lifetime = NumberRange.new(0.26, 0.42),
						LightEmission = 0.80,
						Brightness = 4.2,
					})
					VFXToolkit.SpawnSlashWave3D(effectFolder, slashOrigin, initAimDir, {
						WideWave = false,
						RollDeg = 90,
						Color = swordGold,
						RimColor = swordWhite,
						Width = 12.2 * scaleUnit,
						Range = 26 * scaleUnit,
						TravelSec = 0.42,
						TextureId = VFXAssets.Textures.Beam_SlashRibbon,
					})
					VFXToolkit.EmitSpriteBurst(effectFolder, slashOrigin + initAimDir * (3.5 * scaleUnit), VFXAssets.Textures.Ptc_ImpactStarBurst, 14, {
						Name = "SpiritSwordSlashBurst",
						Color = ColorSequence.new(swordWhite, swordGold),
						Size = NumberSequence.new(4.4 * scaleUnit, 0),
						Speed = NumberRange.new(20, 42),
						Lifetime = NumberRange.new(0.20, 0.36),
						LightEmission = 0.80,
						Brightness = 3.8,
					})
				end
			elseif swordSpawned then
				cleanupSword()
			end

			-- 1.35-1.75s: Golden Final Flash wide T-arms arcs & hand orbs
			if elapsed >= 1.35 and elapsed < 1.75 then
				if not ffSpawned then
					ffSpawned = true
					ffLeftSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(1.4, 1.4, 1.4) * scaleUnit,
						CFrame.new(lHandPos),
						swordGold,
						Enum.Material.Neon,
						0.22
					)
					ffLeftCore = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.85, 0.85, 0.85) * scaleUnit,
						CFrame.new(lHandPos),
						swordWhite,
						Enum.Material.ForceField,
						0.14
					)
					ffRightSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(1.4, 1.4, 1.4) * scaleUnit,
						CFrame.new(rHandPos),
						swordGold,
						Enum.Material.Neon,
						0.22
					)
					local rc = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.85, 0.85, 0.85) * scaleUnit,
						CFrame.new(rHandPos),
						swordWhite,
						Enum.Material.ForceField,
						0.14
					)
					ffRightCore = rc
					ffLight = makeSafePointLight(rc, swordGold, 24, 1.35)
				end

				local ffGrow = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.35, 1.72))
				local orbDia = (1.1 + 1.2 * ffGrow) * scaleUnit
				if ffLeftSwirl and ffLeftSwirl.Parent then
					ffLeftSwirl.CFrame = CFrame.new(lHandPos) * CFrame.Angles(elapsed * 9, elapsed * 12, 0)
					ffLeftSwirl.Size = Vector3.new(orbDia, orbDia, orbDia)
				end
				if ffLeftCore and ffLeftCore.Parent then
					ffLeftCore.CFrame = CFrame.new(lHandPos)
					ffLeftCore.Size = Vector3.new(orbDia * 0.54, orbDia * 0.54, orbDia * 0.54)
				end
				if ffRightSwirl and ffRightSwirl.Parent then
					ffRightSwirl.CFrame = CFrame.new(rHandPos) * CFrame.Angles(-elapsed * 9, elapsed * 12, 0)
					ffRightSwirl.Size = Vector3.new(orbDia, orbDia, orbDia)
				end
				if ffRightCore and ffRightCore.Parent then
					ffRightCore.CFrame = CFrame.new(rHandPos)
					ffRightCore.Size = Vector3.new(orbDia * 0.54, orbDia * 0.54, orbDia * 0.54)
				end
				if ffLight then
					ffLight.Brightness = clampBrightness(0.85 + 0.55 * ffGrow)
				end

				if elapsed >= nextFFArcClk then
					nextFFArcClk = elapsed + 0.09
					VFXToolkit.SpawnLightningArcs(effectFolder, lHandPos, rHandPos, {
						ArcCount = 2,
						Color = swordGold,
						CoreColor = swordWhite,
						Width = 0.85 * scaleUnit,
						Jitter = 1.65 * scaleUnit,
						LifeSec = 0.14,
					})
				end
			elseif ffSpawned then
				cleanupFinalFlashOrbs()
			end

			-- 1.75-2.10s: Roaring SSB #38BDF8 Kamehameha orb ringed with gold #FACC15 lightning
			if elapsed >= 1.75 and elapsed < 2.10 then
				cleanupFinalFlashOrbs()
				if not kameOrbSpawned then
					kameOrbSpawned = true
					kameSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(1.65, 1.65, 1.65) * scaleUnit,
						CFrame.new(handMid),
						ssbDeep,
						Enum.Material.Neon,
						0.20
					)
					local kc = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.95, 0.95, 0.95) * scaleUnit,
						CFrame.new(handMid),
						ssbGlow,
						Enum.Material.ForceField,
						0.14
					)
					kameCore = kc
					kameLight = makeSafePointLight(kc, ssbGlow, 28, 1.48)
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.lookAt(handMid, handMid + flatFwd),
						VFXAssets.Textures.Detail_Vegito_PotaraFusionStar,
						13 * scaleUnit,
						13 * scaleUnit,
						{
							Name = "VegitoPotaraFusionStarCard",
							Color = swordGold,
							DeepRimColor = ssbGlow,
							CrossPlanes = true,
							Brightness = 4.4,
							StartScale = 0.60,
							EndScale = 1.38,
							SpinDegPerSec = 95,
							LifeSec = 0.55,
							StartTransparency = 0.04,
						}
					)
					local kp = createContinuousEmitter(
						kc,
						"VegitoKamePlasma",
						VFXAssets.Textures.Ptc_PlasmaOrb,
						ColorSequence.new(ssbCore, ssbGlow),
						NumberSequence.new(1.35 * scaleUnit, 0.2 * scaleUnit),
						34,
						NumberRange.new(0.14, 0.26),
						NumberRange.new(3, 8),
						0.80,
						nil,
						nil,
						4.0
					)
					local kg = createContinuousEmitter(
						kc,
						"VegitoKameGoldArcs",
						VFXAssets.Textures.Ptc_ElectricArc,
						ColorSequence.new(swordWhite, swordGold),
						NumberSequence.new(1.5 * scaleUnit, 0.2 * scaleUnit),
						30,
						NumberRange.new(0.12, 0.22),
						NumberRange.new(5, 13),
						0.80,
						nil,
						nil,
						4.0
					)
					kamePlasmaEm = kp
					kameGoldArcEm = kg
					registerEmitter(kp)
					registerEmitter(kg)
				end

				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.75, 2.04))
				local swirlDia = (1.35 + 1.85 * growA) * scaleUnit
				local coreDia = (0.72 + 1.05 * growA) * scaleUnit
				if kameSwirl and kameSwirl.Parent then
					kameSwirl.CFrame = CFrame.new(handMid) * CFrame.Angles(elapsed * 10, elapsed * 14, elapsed * 8)
					kameSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if kameCore and kameCore.Parent then
					kameCore.CFrame = CFrame.new(handMid)
					kameCore.Size = Vector3.new(coreDia, coreDia, coreDia)
				end
				if kameLight then
					kameLight.Brightness = clampBrightness(0.95 + 0.55 * growA)
				end

				if elapsed >= nextKameArcClk then
					nextKameArcClk = elapsed + 0.08
					local offA = Vector3.new((math.random() - 0.5) * 3.4, (math.random() - 0.5) * 3.4, (math.random() - 0.5) * 3.4) * scaleUnit
					VFXToolkit.SpawnLightningArcs(effectFolder, handMid + offA, handMid - offA, {
						ArcCount = 2,
						Color = swordGold,
						CoreColor = swordWhite,
						Width = 0.85 * scaleUnit,
						Jitter = 1.45 * scaleUnit,
						LifeSec = 0.13,
					})
				end
			elseif kameOrbSpawned then
				cleanupKameOrb()
			end

			-- 2.10-3.18s: Colossal strictly horizontal (Y = 0) 6-layer SSB Final Kamehameha + gold helices
			if elapsed >= 2.10 and elapsed < 3.18 then
				cleanupKameOrb()
				cleanupFinalFlashOrbs()

				local horizDir, targetDist = computeHorizAimFromLaunch(handMid, ctx.TargetPos, initAimDir, initTargetDist)
				local launchPos = handMid + horizDir * (1.35 * scaleUnit)
				local beamLen = math.clamp(targetDist + 8, 28, 86)
				local endPos = launchPos + horizDir * beamLen -- strictly level Y == launchPos.Y

				lastLaunchPos = launchPos
				lastHorizDir = horizDir
				lastTargetDist = targetDist

				if not beamStarted then
					beamStarted = true
					finalKameHandle = VFXToolkit.SpawnEnergyBeam3Layer(effectFolder, launchPos, endPos, {
						CoreRadius = 1.90 * scaleUnit,
						JacketRadius = 3.50 * scaleUnit,
						CoreColor = ssbCore,
						JacketColor = ssbJacket,
						HelixColor = swordGold,
						LightningColor = swordGold,
						FlowTexture = VFXAssets.Textures.Detail_Vegito_DualHelixFinalStream,
						SpiralTexture = VFXAssets.Textures.Beam_EnergySpiral,
						LightRange = 32,
						LightBrightness = 1.48,
						RingInterval = 0.13,
						ResolveFloorY = function(p)
							return resolveFloor(ctx, p)
						end,
						WithGroundTrench = true,
						WithImpactGrind = true,
					})
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, launchPos + horizDir * (0.9 * scaleUnit), swordGold, 1.85 * scaleUnit)
					VFXToolkit.EmitSpriteBurst(effectFolder, launchPos + horizDir * (1.4 * scaleUnit), VFXAssets.Textures.Ptc_ImpactStarBurst, 14, {
						Name = "FinalKameMuzzleStars",
						Color = ColorSequence.new(swordWhite, ssbGlow),
						Size = NumberSequence.new(5.2 * scaleUnit, 0),
						Speed = NumberRange.new(20, 44),
						Lifetime = NumberRange.new(0.20, 0.36),
						SpreadAngle = Vector2.new(38, 38),
						LightEmission = 0.80,
						Brightness = 4.0,
					})
					for idx, frac in ipairs({ 0.25, 0.55, 0.82 }) do
						local coneDia = (8.4 - idx * 0.65) * scaleUnit
						local cPos = launchPos + horizDir * (beamLen * frac)
						local cone = VFXToolkit.SpawnVFXMesh(
							effectFolder,
							"Mesh_WindCone",
							Vector3.new(coneDia, coneDia, 3.4 * scaleUnit),
							CFrame.lookAt(cPos, cPos + horizDir),
							if idx % 2 == 1 then ssbGlow else swordGold,
							Enum.Material.Neon,
							0.38
						)
						table.insert(beamCones, cone)
					end
				end

				if finalKameHandle then
					finalKameHandle:Update(launchPos, endPos, elapsed)
				end

				local coneFracs = { 0.25, 0.55, 0.82 }
				for idx, cone in ipairs(beamCones) do
					if cone.Parent then
						local frac = coneFracs[idx] or 0.5
						local cPos = launchPos + horizDir * (beamLen * frac)
						local coneDia = (8.4 - idx * 0.65) * scaleUnit * (1 + math.sin(elapsed * 24 + idx) * 0.12)
						cone.CFrame = CFrame.lookAt(cPos, cPos + horizDir) * CFrame.Angles(0, 0, elapsed * 6.5 + idx)
						cone.Size = Vector3.new(coneDia, coneDia, 3.4 * scaleUnit)
					end
				end

				-- Ground dust wake under beam path
				if elapsed >= nextWakeClk and elapsed < 3.06 then
					nextWakeClk = elapsed + 0.15
					local wakeAlong = clamp01((elapsed - 2.10) / 0.96) * math.min(beamLen, 42)
					local wakeXZ = launchPos + horizDir * math.max(3.5 * scaleUnit, wakeAlong)
					local wakeFloor = resolveFloor(ctx, wakeXZ)
					VFXToolkit.EmitSpriteBurst(
						effectFolder,
						Vector3.new(wakeXZ.X, wakeFloor + 0.40, wakeXZ.Z),
						VFXAssets.Textures.Ptc_ShockRingDust,
						6,
						{
							Name = "FinalKameWakeDust",
							Color = ColorSequence.new(ssbCore, ssbGlow),
							Size = NumberSequence.new(2.4 * scaleUnit, 6.8 * scaleUnit),
							Speed = NumberRange.new(10, 22),
							Lifetime = NumberRange.new(0.28, 0.46),
							SpreadAngle = Vector2.new(80, 35),
							LightEmission = 0.55,
							Brightness = 2.8,
						}
					)
				end
			elseif beamStarted and not beamEnded then
				beamEnded = true
				fadeFinalKameBeam()
			end

			-- 3.12s: Colossal SSB Royal-Blue & Divine Gold Sakuga Detonation + Canon_VegitoSpiritBlade
			if elapsed >= 3.12 and not didDetonate then
				didDetonate = true
				cleanupSword()
				cleanupFinalFlashOrbs()
				cleanupKameOrb()

				local detDist = math.clamp(lastTargetDist, 14, 76)
				local detXZ = lastLaunchPos + lastHorizDir * detDist
				local detFloorY = resolveFloor(ctx, detXZ)
				local groundPos = Vector3.new(detXZ.X, detFloorY, detXZ.Z)

				VFXToolkit.SpawnSakugaHitFlash(
					effectFolder,
					groundPos + Vector3.new(0, 3.5 * scaleUnit, 0),
					swordGold,
					2.6 * scaleUnit
				)
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 21 * scaleUnit,
					PrimaryColor = ssbGlow,
					SecondaryColor = swordGold,
					LifeSec = 1.25,
					RockCount = 11,
					LightningCount = 8,
					PlumeHeight = 40 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(
					effectFolder,
					groundPos + Vector3.new(0, 4.2 * scaleUnit, 0),
					VFXAssets.Textures.Canon_VegitoSpiritBlade,
					5,
					{
						Name = "FinalKameCanonBurst",
						Color = ColorSequence.new(swordWhite, swordGold),
						Size = NumberSequence.new(11 * scaleUnit, 16 * scaleUnit),
						Speed = NumberRange.new(2.0, 7.0),
						Lifetime = NumberRange.new(0.30, 0.50),
						LightEmission = 0.80,
						Brightness = 4.2,
					}
				)
			end
		end

		local function onTeardown()
			cleanupSword()
			cleanupFinalFlashOrbs()
			cleanupKameOrb()
			fadeFinalKameBeam()
			if vegitoHL and vegitoHL.Parent then
				vegitoHL:Destroy()
				vegitoHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- MODULE EXPORT (ARRAY OF 3 SKILL MODULE SPECS)
-- ============================================================================
local DB_Wave2B: { SkillModuleSpec } = {
	{
		UnitId = "DB_Broly",
		Duration = BROLY_DUR,
		ComputePose = computeBrolyPose,
		PlayVFX = playBrolyVFX,
	},
	{
		UnitId = "DB_Broly_Evo",
		Duration = BROLY_EVO_DUR,
		ComputePose = computeBrolyEvoPose,
		PlayVFX = playBrolyEvoVFX,
	},
	{
		UnitId = "DB_Vegito_Craft",
		Duration = VEGITO_DUR,
		ComputePose = computeVegitoPose,
		PlayVFX = playVegitoVFX,
	},
}

return DB_Wave2B
