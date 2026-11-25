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
	jointName: "Waist" | "Neck" | "LeftShoulder" | "RightShoulder" | "LeftElbow" | "RightElbow",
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
	end
end

-- ============================================================================
-- SHARED LIVE ORIGIN, AIM GUARDS, & VFX HELPERS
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

local function getLivePartPos(model: Model?, partName: string, fallbackPos: Vector3): Vector3
	if model and model.Parent then
		local part = model:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			return part.Position
		end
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

local function clampForwardLaunch(
	rawLaunch: Vector3,
	curPos: Vector3,
	horizDir: Vector3,
	minFwdOffset: number
): Vector3
	local rel = rawLaunch - curPos
	local alongFwd = rel:Dot(horizDir)
	if alongFwd < minFwdOffset then
		return rawLaunch + horizDir * (minFwdOffset - alongFwd)
	end
	return rawLaunch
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

local function emitDirectionalSpriteBurst(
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
	}
): (Part, ParticleEmitter)
	local cleanDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	local burstCfg = table.clone(config) :: any
	burstCfg.EmitDelay = 0.001
	local anchor, em = VFXToolkit.EmitSpriteBurst(parent, pos, textureId, count, burstCfg)
	anchor.CFrame = CFrame.lookAt(pos, pos + cleanDir) * CFrame.Angles(math.rad(-90), 0, 0)
	return anchor, em
end

type AuraColumnHandle = {
	Carrier: Part,
	Beams: { Beam },
	TopAtt: Attachment,
	BotAtt: Attachment,
	SetBasePosition: (self: AuraColumnHandle, bottomPos: Vector3, height: number) -> (),
	FadeOut: (self: AuraColumnHandle, fadeSec: number) -> (),
}

local function createAuraColumn(
	parent: Instance,
	name: string,
	bottomPos: Vector3,
	height: number,
	outerColor: Color3,
	innerColor: Color3,
	outerWidth0: number,
	outerWidth1: number,
	innerWidth0: number,
	innerWidth1: number,
	lightEmission: number,
	texSpeed: number
): AuraColumnHandle
	local carrier = VFXToolkit.MakeSafePart(
		parent,
		name,
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(bottomPos),
		outerColor,
		Enum.Material.SmoothPlastic,
		1
	)
	local topAtt = Instance.new("Attachment")
	topAtt.Position = Vector3.new(0, height, 0)
	topAtt.Parent = carrier
	local botAtt = Instance.new("Attachment")
	botAtt.Position = Vector3.zero
	botAtt.Parent = carrier

	local beams: { Beam } = {}
	local configs = {
		{
			Name = name .. "_OuterFlow",
			Color = ColorSequence.new(outerColor, innerColor),
			W0 = outerWidth0,
			W1 = outerWidth1,
			TexLen = math.max(4, height * 0.9),
			Speed = texSpeed,
			Emission = math.min(0.28, clampEmission(lightEmission)),
			Bright = 2.6,
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.96),
				NumberSequenceKeypoint.new(0.25, 0.28),
				NumberSequenceKeypoint.new(0.75, 0.42),
				NumberSequenceKeypoint.new(1.0, 0.96),
			}),
		},
		{
			Name = name .. "_InnerFlow",
			Color = ColorSequence.new(innerColor, outerColor),
			W0 = innerWidth0,
			W1 = innerWidth1,
			TexLen = math.max(3, height * 0.7),
			Speed = texSpeed * 1.32,
			Emission = clampEmission(math.max(0.78, lightEmission + 0.14)),
			Bright = 3.8,
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.94),
				NumberSequenceKeypoint.new(0.28, 0.16),
				NumberSequenceKeypoint.new(0.75, 0.34),
				NumberSequenceKeypoint.new(1.0, 0.95),
			}),
		},
	}

	for _, cfg in ipairs(configs) do
		local b = Instance.new("Beam")
		b.Name = cfg.Name
		b.Attachment0 = topAtt
		b.Attachment1 = botAtt
		b.Texture = VFXAssets.Textures.FX_AuraVerticalFlow
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = cfg.TexLen
		b.TextureSpeed = cfg.Speed
		b.Width0 = cfg.W0
		b.Width1 = cfg.W1
		b.FaceCamera = true
		b.LightEmission = cfg.Emission
		b.Brightness = cfg.Bright
		b.LightInfluence = 0
		b.Color = cfg.Color
		b.Transparency = cfg.Trans
		b.Parent = carrier
		table.insert(beams, b)
	end

	local fading = false
	return {
		Carrier = carrier,
		Beams = beams,
		TopAtt = topAtt,
		BotAtt = botAtt,
		SetBasePosition = function(_self: AuraColumnHandle, bPos: Vector3, h: number)
			if carrier.Parent then
				carrier.CFrame = CFrame.new(bPos)
				topAtt.Position = Vector3.new(0, h, 0)
			end
		end,
		FadeOut = function(_self: AuraColumnHandle, fadeSec: number)
			if fading or not carrier.Parent then
				return
			end
			fading = true
			local nv = Instance.new("NumberValue")
			nv.Value = 0
			nv.Parent = carrier
			nv:GetPropertyChangedSignal("Value"):Connect(function()
				local a = nv.Value
				for idx, bm in ipairs(beams) do
					if bm.Parent then
						local midT = if idx == 1 then 0.44 else 0.36
						local curT = midT + (1 - midT) * a
						bm.Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0.0, 0.96 + 0.04 * a),
							NumberSequenceKeypoint.new(0.45, curT),
							NumberSequenceKeypoint.new(1.0, 0.96 + 0.04 * a),
						})
					end
				end
			end)
			TweenService:Create(nv, TweenInfo.new(fadeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Value = 1,
			}):Play()
			task.delay(fadeSec + 0.04, function()
				for _, bm in ipairs(beams) do
					if bm.Parent then
						bm.Enabled = false
					end
				end
			end)
		end,
	}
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
	em.Drag = 2.5
	em.Acceleration = accel or Vector3.zero
	em.SpreadAngle = spreadAngle or Vector2.new(180, 180)
	em.Rotation = NumberRange.new(0, 360)
	em.RotSpeed = NumberRange.new(-140, 140)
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
	_name: string,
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

	local startClk = os.clock()
	local lastClk = startClk
	local renderConn: RBXScriptConnection? = nil
	local tornDown = false
	local onTeardownCallback: (() -> ())? = nil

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
		if onTeardownCallback then
			onTeardownCallback()
		end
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

	local onFrame, onTeardown = setupAndGetCallback(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)
	onTeardownCallback = onTeardown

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
-- 1. DB_VEGETA — FINAL FLASH (3.40s)
-- ============================================================================
local VEGETA_DUR = 3.40

local VEGETA_RISE_SPREAD_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0.08, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(6, 0, 0),
	Neck = Vector3.new(-6, 0, 0),
	LeftShoulder = Vector3.new(28, 10, -48),
	LeftElbow = Vector3.new(20, 0, 0),
	LeftWrist = Vector3.new(32, 0, 0),
	RightShoulder = Vector3.new(28, -10, 48),
	RightElbow = Vector3.new(20, 0, 0),
	RightWrist = Vector3.new(32, 0, 0),
	LeftHip = Vector3.new(10, 4, -8),
	LeftKnee = Vector3.new(-20, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-6, -4, 8),
	RightKnee = Vector3.new(-14, 0, 0),
	RightAnkle = Vector3.new(8, 0, 0),
})

local VEGETA_TSPREAD_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0.12, 0),
	Root = Vector3.new(6, 0, 0),
	Waist = Vector3.new(12, 0, 0),
	Neck = Vector3.new(-10, 0, 0),
	LeftShoulderPos = Vector3.new(0, 0.04, 0.04),
	LeftShoulder = Vector3.new(68, 14, -86),
	LeftElbow = Vector3.new(14, 0, 0),
	LeftWrist = Vector3.new(24, 0, 0),
	RightShoulderPos = Vector3.new(0, 0.04, 0.04),
	RightShoulder = Vector3.new(68, -14, 86),
	RightElbow = Vector3.new(14, 0, 0),
	RightWrist = Vector3.new(24, 0, 0),
	LeftHip = Vector3.new(14, 6, -10),
	LeftKnee = Vector3.new(-26, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(-10, -6, 10),
	RightKnee = Vector3.new(-18, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local VEGETA_SWEEP_MID_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.06, 0),
	Root = Vector3.new(-2, 0, 0),
	Waist = Vector3.new(2, 0, 0),
	Neck = Vector3.new(-2, 0, 0),
	LeftShoulder = Vector3.new(84, -6, -34),
	LeftElbow = Vector3.new(24, 0, 0),
	LeftWrist = Vector3.new(54, 0, 0),
	RightShoulder = Vector3.new(84, 6, 34),
	RightElbow = Vector3.new(24, 0, 0),
	RightWrist = Vector3.new(54, 0, 0),
	LeftHip = Vector3.new(20, 6, -8),
	LeftKnee = Vector3.new(-32, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(10, -6, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local VEGETA_MERGE_CROUCH_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.28, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-10, 0, 0),
	Neck = Vector3.new(8, 0, 0),
	LeftShoulderPos = Vector3.new(0.08, 0, -0.08),
	LeftShoulder = Vector3.new(88, -14, 16),
	LeftElbow = Vector3.new(16, 0, 0),
	LeftWrist = Vector3.new(72, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, 0, -0.08),
	RightShoulder = Vector3.new(88, 14, -16),
	RightElbow = Vector3.new(16, 0, 0),
	RightWrist = Vector3.new(72, 0, 0),
	LeftHip = Vector3.new(28, 6, -8),
	LeftKnee = Vector3.new(-42, 0, 0),
	LeftAnkle = Vector3.new(16, 0, 0),
	RightHip = Vector3.new(18, -6, 8),
	RightKnee = Vector3.new(-32, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local VEGETA_THRUST_FIRE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.18, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-12, 0, 0),
	Neck = Vector3.new(10, 0, 0),
	LeftShoulderPos = Vector3.new(0.10, 0.02, -0.14),
	LeftShoulder = Vector3.new(90, -4, 10),
	LeftElbow = Vector3.new(4, 0, 0),
	LeftWrist = Vector3.new(72, 0, 0),
	RightShoulderPos = Vector3.new(-0.10, 0.02, -0.14),
	RightShoulder = Vector3.new(90, 4, -10),
	RightElbow = Vector3.new(4, 0, 0),
	RightWrist = Vector3.new(72, 0, 0),
	LeftHip = Vector3.new(24, 6, -10),
	LeftKnee = Vector3.new(-34, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-16, -6, 10),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local VEGETA_RECOIL_HOLD_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.14, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-10, 0, 0),
	Neck = Vector3.new(14, 0, 0),
	LeftShoulderPos = Vector3.new(0.10, 0.03, -0.12),
	LeftShoulder = Vector3.new(92, -3, 9),
	LeftElbow = Vector3.new(6, 0, 0),
	LeftWrist = Vector3.new(74, 0, 0),
	RightShoulderPos = Vector3.new(-0.10, 0.03, -0.12),
	RightShoulder = Vector3.new(92, 3, -9),
	RightElbow = Vector3.new(6, 0, 0),
	RightWrist = Vector3.new(74, 0, 0),
	LeftHip = Vector3.new(20, 6, -10),
	LeftKnee = Vector3.new(-28, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-14, -6, 10),
	RightKnee = Vector3.new(-20, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local VEGETA_ARMS_CROSSED_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(6, 0, 0),
	Neck = Vector3.new(-4, 0, 0),
	LeftShoulderPos = Vector3.new(-0.04, 0, 0),
	LeftShoulder = Vector3.new(38, -48, 32),
	LeftElbow = Vector3.new(96, 0, 0),
	LeftWrist = Vector3.new(10, 0, 0),
	RightShoulderPos = Vector3.new(0.04, 0, 0),
	RightShoulder = Vector3.new(42, 48, -32),
	RightElbow = Vector3.new(98, 0, 0),
	RightWrist = Vector3.new(10, 0, 0),
	LeftHip = Vector3.new(6, 4, -4),
	LeftKnee = Vector3.new(-10, 0, 0),
	LeftAnkle = Vector3.new(4, 0, 0),
	RightHip = Vector3.new(-4, -4, 4),
	RightKnee = Vector3.new(-8, 0, 0),
	RightAnkle = Vector3.new(4, 0, 0),
})

local VEGETA_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	{ Time = 0.36, Pose = VEGETA_RISE_SPREAD_POSE, HoverY = 1.4, LungeZ = 0.2 },
	{ Time = 1.15, Pose = VEGETA_TSPREAD_POSE, HoverY = 2.8, LungeZ = 0.35 },
	{ Time = 1.44, Pose = VEGETA_SWEEP_MID_POSE, HoverY = 2.65, LungeZ = 0.48 },
	{ Time = 1.72, Pose = VEGETA_MERGE_CROUCH_POSE, HoverY = 2.50, LungeZ = 0.6 },
	{ Time = 1.80, Pose = VEGETA_THRUST_FIRE_POSE, HoverY = 2.60, LungeZ = -0.9 },
	{ Time = 2.82, Pose = VEGETA_RECOIL_HOLD_POSE, HoverY = 2.60, LungeZ = -0.35 },
	{ Time = 3.06, Pose = VEGETA_ARMS_CROSSED_POSE, HoverY = 1.10, LungeZ = 0 },
	{ Time = 3.40, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeVegetaPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else VEGETA_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(VEGETA_KEYFRAMES, VEGETA_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)
	local breath = math.sin(t * 4.5) * 1.3 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	if t >= 0.30 and t < 1.15 then
		local spreadPulse = math.sin(t * 14) * 1.4 * mask
		addOsc(pose, "LeftShoulder", 0, 0, -spreadPulse)
		addOsc(pose, "RightShoulder", 0, 0, spreadPulse)
	elseif t >= 1.15 and t < 1.75 then
		local chargeTremor = math.sin(t * 40) * 1.6 * mask
		addOsc(pose, "LeftShoulder", chargeTremor, 0, chargeTremor * 0.4)
		addOsc(pose, "RightShoulder", -chargeTremor, 0, -chargeTremor * 0.4)
		addOsc(pose, "Neck", chargeTremor * 0.5, 0, 0)
	elseif t >= 1.80 and t <= 2.84 then
		local roarRecoil = math.sin(t * 52) * 1.6 * mask
		local sideShudder = math.cos(t * 44) * 0.8 * mask
		addOsc(pose, "LeftShoulder", roarRecoil, sideShudder, 0)
		addOsc(pose, "RightShoulder", -roarRecoil, -sideShudder, 0)
		addOsc(pose, "Waist", -roarRecoil * 0.55, 0, 0)
		addOsc(pose, "Neck", roarRecoil * 0.7, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playVegetaVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Vegeta_FinalFlash", VEGETA_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)
		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 30)

		local goldCore = Color3.fromRGB(255, 250, 195)
		local goldBright = Color3.fromRGB(255, 228, 95)
		local goldOuter = Color3.fromRGB(255, 195, 12)
		local goldDeep = Color3.fromRGB(155, 85, 0)

		local bodyHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(ctx.UnitModel, goldOuter, 0.89, goldBright, 0.20)
			bodyHL = hl
			registerExternal(hl)
		end

		local ssjAura: AuraColumnHandle? = nil
		local sparkCarrier = VFXToolkit.MakeSafePart(
			effectFolder,
			"VegetaAuraSparkCarrier",
			Enum.PartType.Ball,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(initBasePos),
			goldOuter,
			Enum.Material.SmoothPlastic,
			1
		)
		local auraSparkEm = createContinuousEmitter(
			sparkCarrier,
			"VegetaSSJSparks",
			VFXAssets.Textures.Ptc_ElectricArc,
			ColorSequence.new(goldCore, goldOuter),
			NumberSequence.new(1.5 * scaleUnit, 0.3 * scaleUnit),
			24,
			NumberRange.new(0.14, 0.26),
			NumberRange.new(6, 15),
			0.62,
			Vector3.new(0, 4.5, 0)
		)
		auraSparkEm.Enabled = false
		registerEmitter(auraSparkEm)

		-- Twin hand orb state (0.15-1.75s)
		local leftOrbSwirl: BasePart? = nil
		local leftOrbCore: BasePart? = nil
		local leftOrbEm: ParticleEmitter? = nil
		local leftOrbLight: PointLight? = nil

		local rightOrbSwirl: BasePart? = nil
		local rightOrbCore: BasePart? = nil
		local rightOrbEm: ParticleEmitter? = nil
		local rightOrbLight: PointLight? = nil

		local bridgeAnchorL: Part? = nil
		local bridgeAnchorR: Part? = nil
		local bridgeBeams: { Beam } = {}

		-- Merged chest core state (1.35-1.78s)
		local mergeSwirl: BasePart? = nil
		local mergeCore: BasePart? = nil
		local mergeEm: ParticleEmitter? = nil
		local mergeLight: PointLight? = nil

		local beamHandle: VFXToolkit.EnergyBeamHandle? = nil

		local didStartAura = false
		local didEndAura = false
		local didStartHandOrbs = false
		local didEndHandOrbs = false
		local didStartMerge = false
		local didEndMerge = false
		local didStartBeam = false
		local didEndBeam = false
		local didDetonate = false

		local nextBridgeArcClk = 0.18
		local nextFlankArcClk = 1.82
		local nextWakeDustClk = 1.84
		local lastLaunchPos = initBasePos + initAimDir * (2.0 * scaleUnit) + Vector3.new(0, 2.8 * scaleUnit, 0)
		local lastHorizDir = initAimDir
		local lastTargetDist = initTargetDist

		local function cleanupHandOrbs()
			if didEndHandOrbs then
				return
			end
			didEndHandOrbs = true
			if leftOrbEm then
				leftOrbEm.Enabled = false
			end
			if rightOrbEm then
				rightOrbEm.Enabled = false
			end
			for _, b in ipairs(bridgeBeams) do
				if b.Parent then
					b.Enabled = false
					b:Destroy()
				end
			end
			table.clear(bridgeBeams)
			if leftOrbSwirl and leftOrbSwirl.Parent then
				leftOrbSwirl:Destroy()
			end
			if leftOrbCore and leftOrbCore.Parent then
				leftOrbCore:Destroy()
			end
			if rightOrbSwirl and rightOrbSwirl.Parent then
				rightOrbSwirl:Destroy()
			end
			if rightOrbCore and rightOrbCore.Parent then
				rightOrbCore:Destroy()
			end
			if bridgeAnchorL and bridgeAnchorL.Parent then
				bridgeAnchorL:Destroy()
			end
			if bridgeAnchorR and bridgeAnchorR.Parent then
				bridgeAnchorR:Destroy()
			end
			leftOrbSwirl = nil
			leftOrbCore = nil
			leftOrbEm = nil
			leftOrbLight = nil
			rightOrbSwirl = nil
			rightOrbCore = nil
			rightOrbEm = nil
			rightOrbLight = nil
			bridgeAnchorL = nil
			bridgeAnchorR = nil
		end

		local function cleanupMergeCore()
			if didEndMerge then
				return
			end
			didEndMerge = true
			if mergeEm then
				mergeEm.Enabled = false
			end
			if mergeSwirl and mergeSwirl.Parent then
				mergeSwirl:Destroy()
			end
			if mergeCore and mergeCore.Parent then
				mergeCore:Destroy()
			end
			mergeSwirl = nil
			mergeCore = nil
			mergeEm = nil
			mergeLight = nil
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, flatRight, _ = sampleLiveOrigin(ctx)
			local floorY = resolveFloor(ctx, curPos)

			-- Aura & highlight lifecycle (0.06-2.92s)
			if elapsed >= 0.06 and elapsed <= 2.92 then
				if not didStartAura then
					didStartAura = true
					auraSparkEm.Enabled = true
					ssjAura = createAuraColumn(
						effectFolder,
						"VegetaSSJAura",
						Vector3.new(curPos.X, floorY + 0.1, curPos.Z),
						7.8 * scaleUnit,
						goldOuter,
						goldCore,
						3.3 * scaleUnit,
						4.9 * scaleUnit,
						1.6 * scaleUnit,
						2.5 * scaleUnit,
						0.52,
						2.0
					)
				end
				local auraHeight = math.max(7.2 * scaleUnit, (curPos.Y - floorY) + 5.2 * scaleUnit)
				if ssjAura then
					ssjAura:SetBasePosition(Vector3.new(curPos.X, floorY + 0.1, curPos.Z), auraHeight)
				end
				if sparkCarrier.Parent then
					sparkCarrier.CFrame = CFrame.new(curPos)
				end
			elseif didStartAura and not didEndAura then
				didEndAura = true
				auraSparkEm.Enabled = false
				if ssjAura then
					ssjAura:FadeOut(0.28)
				end
			end

			if bodyHL and bodyHL.Parent then
				if elapsed >= 3.06 then
					bodyHL:Destroy()
					bodyHL = nil
				elseif elapsed > 2.75 then
					local fa = clamp01((elapsed - 2.75) / 0.31)
					bodyHL.FillTransparency = 0.89 + 0.11 * fa
					bodyHL.OutlineTransparency = 0.20 + 0.80 * fa
				end
			end

			local lHandPos = getLivePartPos(ctx.UnitModel, "LeftHand", curPos - flatRight * (2.3 * scaleUnit))
			local rHandPos = getLivePartPos(ctx.UnitModel, "RightHand", curPos + flatRight * (2.3 * scaleUnit))

			-- Phase 1 (0.15-1.75s): Twin crackling golden orbs + Canon_VegetaFinalFlashArc chest lightning bridge (ZERO plain Neon balls!)
			if elapsed >= 0.15 and elapsed <= 1.75 then
				if not didStartHandOrbs then
					didStartHandOrbs = true
					leftOrbSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.65, 0.65, 0.65) * scaleUnit,
						CFrame.new(lHandPos),
						goldDeep,
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(leftOrbSwirl :: Instance, goldOuter, 0.88, goldCore, 0.06)
					local lCore = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.38, 0.38, 0.38) * scaleUnit,
						CFrame.new(lHandPos),
						goldOuter,
						Enum.Material.Neon,
						0.14
					)
					leftOrbCore = lCore
					leftOrbLight = makeSafePointLight(lCore, goldOuter, 18, 1.35)
					local lEm = createContinuousEmitter(
						lCore,
						"VegetaLeftArcs",
						VFXAssets.Textures.Canon_VegetaFinalFlashArc,
						ColorSequence.new(goldCore, goldOuter),
						NumberSequence.new(1.65 * scaleUnit, 0.2 * scaleUnit),
						24,
						NumberRange.new(0.14, 0.26),
						NumberRange.new(3, 8),
						0.82,
						Vector3.zero,
						Vector2.new(180, 180),
						4.2
					)
					leftOrbEm = lEm
					registerEmitter(lEm)

					rightOrbSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.65, 0.65, 0.65) * scaleUnit,
						CFrame.new(rHandPos),
						goldDeep,
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(rightOrbSwirl :: Instance, goldOuter, 0.88, goldCore, 0.06)
					local rCore = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.38, 0.38, 0.38) * scaleUnit,
						CFrame.new(rHandPos),
						goldOuter,
						Enum.Material.Neon,
						0.14
					)
					rightOrbCore = rCore
					rightOrbLight = makeSafePointLight(rCore, goldOuter, 18, 1.35)
					local rEm = createContinuousEmitter(
						rCore,
						"VegetaRightArcs",
						VFXAssets.Textures.Canon_VegetaFinalFlashArc,
						ColorSequence.new(goldCore, goldOuter),
						NumberSequence.new(1.65 * scaleUnit, 0.2 * scaleUnit),
						24,
						NumberRange.new(0.14, 0.26),
						NumberRange.new(3, 8),
						0.82,
						Vector3.zero,
						Vector2.new(180, 180),
						4.2
					)
					rightOrbEm = rEm
					registerEmitter(rEm)

					local aL = VFXToolkit.MakeSafePart(
						effectFolder,
						"VegetaBridgeAnchorL",
						Enum.PartType.Block,
						Vector3.new(0.16, 0.16, 0.16),
						CFrame.new(lHandPos),
						goldBright,
						Enum.Material.SmoothPlastic,
						1
					)
					local aR = VFXToolkit.MakeSafePart(
						effectFolder,
						"VegetaBridgeAnchorR",
						Enum.PartType.Block,
						Vector3.new(0.16, 0.16, 0.16),
						CFrame.new(rHandPos),
						goldBright,
						Enum.Material.SmoothPlastic,
						1
					)
					bridgeAnchorL = aL
					bridgeAnchorR = aR

					local attL = Instance.new("Attachment")
					attL.Parent = aL
					local attR = Instance.new("Attachment")
					attR.Parent = aR
					for idx, texId in ipairs({ VFXAssets.Textures.Canon_VegetaFinalFlashArc, VFXAssets.Textures.Detail_Vegeta_DualPalmLightningBridge }) do
						local bm = Instance.new("Beam")
						bm.Name = "VegetaChestLightningBridge_" .. tostring(idx)
						bm.Attachment0 = attL
						bm.Attachment1 = attR
						bm.Texture = texId
						bm.TextureMode = Enum.TextureMode.Stretch
						bm.TextureLength = 1
						bm.Segments = 12
						bm.FaceCamera = true
						bm.LightEmission = 0.82
						bm.Brightness = 4.2
						bm.LightInfluence = 0
						bm.Width0 = (if idx == 1 then 1.85 else 3.4) * scaleUnit
						bm.Width1 = (if idx == 1 then 1.85 else 3.4) * scaleUnit
						bm.Color = ColorSequence.new(goldCore, goldOuter)
						bm.Transparency = NumberSequence.new(0.06)
						bm.Parent = aL
						table.insert(bridgeBeams, bm)
					end
				end

				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.15, 1.25))
				local convergeShrink = if elapsed > 1.38
					then (1 - 0.62 * VFXToolkit.SubProgress(elapsed, 1.38, 1.75))
					else 1
				local swirlDia = (0.65 + 1.65 * growA) * convergeShrink * scaleUnit
				local coreDia = (0.36 + 0.92 * growA) * convergeShrink * scaleUnit

				if leftOrbSwirl and leftOrbSwirl.Parent then
					leftOrbSwirl.CFrame = CFrame.new(lHandPos) * CFrame.Angles(elapsed * 7, elapsed * 10, elapsed * 4)
					leftOrbSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if leftOrbCore and leftOrbCore.Parent then
					leftOrbCore.CFrame = CFrame.new(lHandPos)
					leftOrbCore.Size = Vector3.new(coreDia, coreDia, coreDia)
				end
				if leftOrbLight and leftOrbLight.Parent then
					leftOrbLight.Brightness = clampBrightness((0.65 + 0.65 * growA) * convergeShrink)
				end

				if rightOrbSwirl and rightOrbSwirl.Parent then
					rightOrbSwirl.CFrame = CFrame.new(rHandPos) * CFrame.Angles(-elapsed * 7, -elapsed * 10, elapsed * 5)
					rightOrbSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if rightOrbCore and rightOrbCore.Parent then
					rightOrbCore.CFrame = CFrame.new(rHandPos)
					rightOrbCore.Size = Vector3.new(coreDia, coreDia, coreDia)
				end
				if rightOrbLight and rightOrbLight.Parent then
					rightOrbLight.Brightness = clampBrightness((0.65 + 0.65 * growA) * convergeShrink)
				end

				local handSpan = rHandPos - lHandPos
				if handSpan.Magnitude > 0.12 then
					if bridgeAnchorL and bridgeAnchorL.Parent then
						bridgeAnchorL.CFrame = CFrame.lookAt(lHandPos, rHandPos)
					end
					if bridgeAnchorR and bridgeAnchorR.Parent then
						bridgeAnchorR.CFrame = CFrame.lookAt(rHandPos, lHandPos)
					end
					for idx, bm in ipairs(bridgeBeams) do
						if bm.Parent then
							local amp = math.min(2.2 * scaleUnit, handSpan.Magnitude * 0.45)
							local wv = math.sin(elapsed * 32 + idx * 2.1) * amp
							bm.CurveSize0 = wv
							bm.CurveSize1 = -wv * 0.85
						end
					end
				end

				if elapsed >= nextBridgeArcClk then
					nextBridgeArcClk = elapsed + 0.11
					if handSpan.Magnitude > 0.25 * scaleUnit then
						VFXToolkit.SpawnLightningArcs(effectFolder, lHandPos, rHandPos, {
							ArcCount = 2,
							Color = goldOuter,
							CoreColor = goldCore,
							Width = 0.85 * scaleUnit,
							Jitter = math.min(1.6 * scaleUnit, handSpan.Magnitude * 0.35),
							LifeSec = 0.14,
						})
					end
					VFXToolkit.SpawnLightningArcs(
						effectFolder,
						curPos + Vector3.new(0, 0.8 * scaleUnit, 0),
						lHandPos,
						{
							ArcCount = 1,
							Color = goldBright,
							CoreColor = goldCore,
							Width = 0.60 * scaleUnit,
							Jitter = 0.9 * scaleUnit,
							LifeSec = 0.12,
						}
					)
					VFXToolkit.SpawnLightningArcs(
						effectFolder,
						curPos + Vector3.new(0, 0.8 * scaleUnit, 0),
						rHandPos,
						{
							ArcCount = 1,
							Color = goldBright,
							CoreColor = goldCore,
							Width = 0.60 * scaleUnit,
							Jitter = 0.9 * scaleUnit,
							LifeSec = 0.12,
						}
					)
				end
			elseif didStartHandOrbs and not didEndHandOrbs then
				cleanupHandOrbs()
			end

			-- Phase 1B (1.35-1.78s): Merged blazing chest/wrist Final Flash core (nested Mesh_SwirlSphere)
			if elapsed >= 1.35 and elapsed <= 1.78 then
				local midHands = getLiveMidHands(ctx.UnitModel, curPos + flatFwd * (1.7 * scaleUnit))
				local mergePos = clampForwardLaunch(midHands, curPos, flatFwd, 1.55 * scaleUnit)
				if not didStartMerge then
					didStartMerge = true
					mergeSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(1.0, 1.0, 1.0) * scaleUnit,
						CFrame.new(mergePos),
						goldDeep,
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(mergeSwirl :: Instance, goldOuter, 0.88, goldCore, 0.06)
					local mCore = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.65, 0.65, 0.65) * scaleUnit,
						CFrame.new(mergePos),
						goldOuter,
						Enum.Material.Neon,
						0.12
					)
					mergeCore = mCore
					mergeLight = makeSafePointLight(mCore, goldOuter, 24, 1.50)
					local mEm = createContinuousEmitter(
						mCore,
						"VegetaMergePlasma",
						VFXAssets.Textures.Canon_VegetaFinalFlashArc,
						ColorSequence.new(goldCore, goldOuter),
						NumberSequence.new(2.2 * scaleUnit, 0.25 * scaleUnit),
						34,
						NumberRange.new(0.14, 0.26),
						NumberRange.new(4, 10),
						0.82,
						Vector3.zero,
						Vector2.new(180, 180),
						4.2
					)
					mergeEm = mEm
					registerEmitter(mEm)
				end

				local mergeA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.35, 1.76))
				local mSwirlDia = (1.05 + 2.35 * mergeA) * scaleUnit
				local mCoreDia = (0.60 + 1.45 * mergeA) * scaleUnit
				if mergeSwirl and mergeSwirl.Parent then
					mergeSwirl.CFrame = CFrame.new(mergePos) * CFrame.Angles(elapsed * 10, elapsed * 14, elapsed * 7)
					mergeSwirl.Size = Vector3.new(mSwirlDia, mSwirlDia, mSwirlDia)
				end
				if mergeCore and mergeCore.Parent then
					mergeCore.CFrame = CFrame.new(mergePos)
					mergeCore.Size = Vector3.new(mCoreDia, mCoreDia, mCoreDia)
				end
				if mergeLight and mergeLight.Parent then
					mergeLight.Brightness = clampBrightness(0.90 + 0.65 * mergeA)
				end
			elseif didStartMerge and not didEndMerge then
				cleanupMergeCore()
			end

			-- Phase 2 (1.80-2.85s): Strictly Horizontal (Y = 0) 6-Layer Royal Golden Final Flash cleanly ahead of palms!
			local rawMid = getLiveMidHands(ctx.UnitModel, curPos + flatFwd * (2.2 * scaleUnit))
			local horizDir, targetDist = computeHorizAimFromLaunch(rawMid, ctx.TargetPos, initAimDir, initTargetDist)
			local launchPos = clampForwardLaunch(rawMid, curPos, horizDir, 2.0 * scaleUnit) + horizDir * (1.25 * scaleUnit)
			local beamLen = math.clamp(targetDist + 6, 26, 84)
			local endPos = launchPos + horizDir * beamLen

			if elapsed >= 1.80 and elapsed <= 2.85 then
				lastLaunchPos = launchPos
				lastHorizDir = horizDir
				lastTargetDist = targetDist

				if not didStartBeam then
					didStartBeam = true
					cleanupHandOrbs()
					cleanupMergeCore()

					beamHandle = VFXToolkit.SpawnEnergyBeam3Layer(effectFolder, launchPos, endPos, {
						CoreRadius = 1.75 * scaleUnit,
						JacketRadius = 3.45 * scaleUnit,
						CoreColor = goldCore,
						JacketColor = goldOuter,
						HelixColor = goldDeep,
						LightningColor = goldBright,
						FlowTexture = VFXAssets.Textures.Detail_Vegeta_FinalFlashBeamCore,
						SpiralTexture = VFXAssets.Textures.Beam_EnergySpiral,
						LightRange = 30,
						LightBrightness = 1.50,
						RingInterval = 0.12,
						ResolveFloorY = function(p)
							return resolveFloor(ctx, p)
						end,
						WithGroundTrench = true,
						WithImpactGrind = true,
					})
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, launchPos + horizDir * (0.8 * scaleUnit), goldOuter, 1.8 * scaleUnit)

					emitDirectionalSpriteBurst(
						effectFolder,
						launchPos + horizDir * (1.2 * scaleUnit),
						horizDir,
						VFXAssets.Textures.Canon_VegetaFinalFlashArc,
						12,
						{
							Name = "FinalFlashMuzzleBurst",
							Color = ColorSequence.new(goldCore, goldOuter),
							Size = NumberSequence.new(5.8 * scaleUnit, 0),
							Speed = NumberRange.new(20, 44),
							Lifetime = NumberRange.new(0.20, 0.36),
							SpreadAngle = Vector2.new(38, 38),
							LightEmission = 0.82,
							Orientation = Enum.ParticleOrientation.VelocityParallel,
						}
					)
				end

				if beamHandle then
					beamHandle:Update(launchPos, endPos, elapsed)
				end

				-- Golden lightning arcs crackling along beam flanks
				if elapsed >= nextFlankArcClk and elapsed < 2.78 then
					nextFlankArcClk = elapsed + 0.10
					local lateral = Vector3.new(-horizDir.Z, 0, horizDir.X)
					local d1 = (0.12 + math.random() * 0.45) * beamLen
					local d2 = d1 + (5 + math.random() * 10) * scaleUnit
					local sideSign = if math.random() < 0.5 then 1 else -1
					local offA = lateral * (sideSign * (3.2 + math.random() * 2.0) * scaleUnit)
						+ Vector3.new(0, (math.random() - 0.5) * 3.8 * scaleUnit, 0)
					local offB = lateral * (-sideSign * (3.0 + math.random() * 2.2) * scaleUnit)
						+ Vector3.new(0, (math.random() - 0.5) * 3.8 * scaleUnit, 0)
					VFXToolkit.SpawnLightningArcs(effectFolder, launchPos + horizDir * d1 + offA, launchPos + horizDir * d2 + offB, {
						ArcCount = 2,
						Color = goldOuter,
						CoreColor = goldCore,
						Width = 1.05 * scaleUnit,
						Jitter = 1.8 * scaleUnit,
						LifeSec = 0.15,
					})
				end

				-- Ground shock dust swept underneath the horizontal Final Flash
				if elapsed >= nextWakeDustClk and elapsed < 2.76 then
					nextWakeDustClk = elapsed + 0.13
					local wakeAlong = math.clamp((elapsed - 1.80) / 0.92, 0.08, 0.92) * math.min(beamLen, 36)
					local wakeXZ = launchPos + horizDir * wakeAlong
					local wakeFloor = resolveFloor(ctx, wakeXZ)
					VFXToolkit.EmitSpriteBurst(
						effectFolder,
						Vector3.new(wakeXZ.X, wakeFloor + 0.4, wakeXZ.Z),
						VFXAssets.Textures.Ptc_ShockRingDust,
						6,
						{
							Color = ColorSequence.new(goldBright, Color3.fromRGB(220, 214, 195)),
							Size = NumberSequence.new(2.5 * scaleUnit, 6.8 * scaleUnit),
							Speed = NumberRange.new(12, 24),
							Lifetime = NumberRange.new(0.28, 0.46),
							SpreadAngle = Vector2.new(82, 32),
							LightEmission = 0.40,
						}
					)
				end
			elseif didStartBeam and not didEndBeam then
				didEndBeam = true
				if beamHandle then
					beamHandle:Destroy(0.24)
					beamHandle = nil
				end
			end

			-- Phase 3 (2.80s): Royal Gold Final Flash Sakuga Detonation
			if elapsed >= 2.80 and not didDetonate then
				didDetonate = true
				local detDist = math.clamp(lastTargetDist, 14, 72)
				local detXZ = lastLaunchPos + lastHorizDir * detDist
				local detFloorY = resolveFloor(ctx, detXZ)
				local groundPos = Vector3.new(detXZ.X, detFloorY, detXZ.Z)

				VFXToolkit.SpawnSakugaHitFlash(effectFolder, Vector3.new(detXZ.X, math.max(detFloorY + 2.5 * scaleUnit, lastLaunchPos.Y), detXZ.Z), goldOuter, 2.5 * scaleUnit)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(groundPos + Vector3.new(0, 14 * scaleUnit, 0)),
					VFXAssets.Textures.Detail_Vegeta_SkyHorizonFlare,
					42 * scaleUnit,
					26 * scaleUnit,
					{
						Name = "VegetaSkyHorizonFlareCard",
						Color = goldOuter,
						DeepRimColor = goldDeep,
						CrossPlanes = true,
						Brightness = 4.4,
						StartScale = 0.65,
						EndScale = 1.35,
						SpinDegPerSec = 26,
						LifeSec = 1.25,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 18 * scaleUnit,
					PrimaryColor = goldOuter,
					SecondaryColor = goldCore,
					LifeSec = 1.25,
					RockCount = 10,
					LightningCount = 8,
					PlumeHeight = 36 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(
					effectFolder,
					Vector3.new(detXZ.X, math.max(detFloorY + 2.5 * scaleUnit, lastLaunchPos.Y), detXZ.Z),
					VFXAssets.Textures.Canon_VegetaFinalFlashArc,
					8,
					{
						Color = ColorSequence.new(goldCore, goldDeep),
						Size = NumberSequence.new(8.2 * scaleUnit, 0),
						Speed = NumberRange.new(28, 58),
						Lifetime = NumberRange.new(0.24, 0.44),
						LightEmission = 0.82,
						Brightness = 4.2,
					}
				)
			end
		end

		local function onTeardown()
			cleanupHandOrbs()
			cleanupMergeCore()
			if beamHandle then
				beamHandle:Destroy(0.10)
				beamHandle = nil
			end
			if bodyHL and bodyHL.Parent then
				bodyHL:Destroy()
				bodyHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- 2. DB_VEGETA_EVO — ULTRA EGO: HAKAI SPHERE (3.60s)
-- ============================================================================
local VEGETA_EVO_DUR = 3.60

local UE_STEP_OUT_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.14, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(4, -8, 0),
	Neck = Vector3.new(-4, 8, 0),
	LeftShoulder = Vector3.new(-10, 8, -12),
	LeftElbow = Vector3.new(28, 0, 0),
	RightShoulder = Vector3.new(52, -6, 10),
	RightElbow = Vector3.new(22, 0, 0),
	RightWrist = Vector3.new(54, 0, 0),
	LeftHip = Vector3.new(14, 4, -4),
	LeftKnee = Vector3.new(-18, 0, 0),
	LeftAnkle = Vector3.new(6, 0, 0),
	RightHip = Vector3.new(-10, -4, 4),
	RightKnee = Vector3.new(-12, 0, 0),
	RightAnkle = Vector3.new(6, 0, 0),
})

local UE_PROUD_PALM_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.22, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(8, -14, 0),
	Neck = Vector3.new(-6, 14, 0),
	LeftShoulder = Vector3.new(-16, 12, -16),
	LeftElbow = Vector3.new(38, 0, 0),
	RightShoulderPos = Vector3.new(-0.04, 0.02, -0.06),
	RightShoulder = Vector3.new(84, -8, 12),
	RightElbow = Vector3.new(14, 0, 0),
	RightWrist = Vector3.new(68, 0, 0),
	LeftHip = Vector3.new(24, 6, -6),
	LeftKnee = Vector3.new(-30, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-18, -6, 6),
	RightKnee = Vector3.new(-18, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local UE_HOIST_MID_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.18, 0),
	Root = Vector3.new(6, 0, 0),
	Waist = Vector3.new(12, -12, 0),
	Neck = Vector3.new(6, 12, 0),
	LeftShoulder = Vector3.new(-20, 14, -20),
	LeftElbow = Vector3.new(34, 0, 0),
	RightShoulderPos = Vector3.new(-0.04, 0.06, -0.02),
	RightShoulder = Vector3.new(128, -4, 10),
	RightElbow = Vector3.new(10, 0, 0),
	RightWrist = Vector3.new(72, 0, 0),
	LeftHip = Vector3.new(22, 6, -6),
	LeftKnee = Vector3.new(-26, 0, 0),
	LeftAnkle = Vector3.new(8, 0, 0),
	RightHip = Vector3.new(-16, -6, 6),
	RightKnee = Vector3.new(-18, 0, 0),
	RightAnkle = Vector3.new(8, 0, 0),
})

local UE_OVERHEAD_HOLD_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.16, 0),
	Root = Vector3.new(8, 0, 0),
	Waist = Vector3.new(16, -8, 0),
	Neck = Vector3.new(14, 8, 0),
	LeftShoulder = Vector3.new(-24, 16, -24),
	LeftElbow = Vector3.new(30, 0, 0),
	RightShoulderPos = Vector3.new(-0.04, 0.10, 0),
	RightShoulder = Vector3.new(166, 0, 8),
	RightElbow = Vector3.new(8, 0, 0),
	RightWrist = Vector3.new(76, 0, 0),
	LeftHip = Vector3.new(20, 6, -8),
	LeftKnee = Vector3.new(-24, 0, 0),
	LeftAnkle = Vector3.new(8, 0, 0),
	RightHip = Vector3.new(-18, -6, 8),
	RightKnee = Vector3.new(-20, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local UE_HURL_SNAP_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.34, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-8, 4, 0),
	Neck = Vector3.new(8, -4, 0),
	LeftShoulder = Vector3.new(-28, 18, -26),
	LeftElbow = Vector3.new(26, 0, 0),
	RightShoulderPos = Vector3.new(-0.06, 0.04, -0.08),
	RightShoulder = Vector3.new(106, 6, 8),
	RightElbow = Vector3.new(10, 0, 0),
	RightWrist = Vector3.new(38, 0, 0),
	LeftHip = Vector3.new(30, 6, -6),
	LeftKnee = Vector3.new(-38, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-24, -6, 6),
	RightKnee = Vector3.new(-20, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local UE_HURL_FOLLOW_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.44, 0),
	Root = Vector3.new(-12, 0, 0),
	Waist = Vector3.new(-24, 16, 0),
	Neck = Vector3.new(16, -14, 0),
	LeftShoulder = Vector3.new(-34, 18, -28),
	LeftElbow = Vector3.new(22, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, -0.02, -0.10),
	RightShoulder = Vector3.new(36, 12, 10),
	RightElbow = Vector3.new(14, 0, 0),
	RightWrist = Vector3.new(16, 0, 0),
	LeftHip = Vector3.new(36, 6, -6),
	LeftKnee = Vector3.new(-46, 0, 0),
	LeftAnkle = Vector3.new(14, 0, 0),
	RightHip = Vector3.new(-30, -8, 8),
	RightKnee = Vector3.new(-24, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local UE_SMUG_WATCH_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.06, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(8, -10, 0),
	Neck = Vector3.new(-6, 10, 0),
	LeftShoulder = Vector3.new(-12, 10, -14),
	LeftElbow = Vector3.new(34, 0, 0),
	RightShoulder = Vector3.new(22, -8, 14),
	RightElbow = Vector3.new(22, 0, 0),
	RightWrist = Vector3.new(14, 0, 0),
	LeftHip = Vector3.new(10, 4, -5),
	LeftKnee = Vector3.new(-12, 0, 0),
	LeftAnkle = Vector3.new(4, 0, 0),
	RightHip = Vector3.new(-8, -4, 5),
	RightKnee = Vector3.new(-10, 0, 0),
	RightAnkle = Vector3.new(4, 0, 0),
})

local UE_SMUG_RELAX_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.02, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(4, -4, 0),
	Neck = Vector3.new(-3, 4, 0),
	LeftShoulder = Vector3.new(-6, 4, -10),
	LeftElbow = Vector3.new(24, 0, 0),
	RightShoulder = Vector3.new(12, -4, 10),
	RightElbow = Vector3.new(18, 0, 0),
	RightWrist = Vector3.new(6, 0, 0),
	LeftHip = Vector3.new(6, 3, -3),
	LeftKnee = Vector3.new(-8, 0, 0),
	LeftAnkle = Vector3.new(3, 0, 0),
	RightHip = Vector3.new(-5, -3, 3),
	RightKnee = Vector3.new(-7, 0, 0),
	RightAnkle = Vector3.new(3, 0, 0),
})

local VEGETA_EVO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	{ Time = 0.42, Pose = UE_STEP_OUT_POSE, HoverY = 0.08, LungeZ = -0.6 },
	{ Time = 0.95, Pose = UE_PROUD_PALM_POSE, HoverY = 0.14, LungeZ = -1.2 },
	{ Time = 1.40, Pose = UE_HOIST_MID_POSE, HoverY = 0.24, LungeZ = -1.1 },
	{ Time = 1.85, Pose = UE_OVERHEAD_HOLD_POSE, HoverY = 0.30, LungeZ = -1.2 },
	{ Time = 1.93, Pose = UE_HURL_SNAP_POSE, HoverY = 0.22, LungeZ = -1.7 },
	{ Time = 2.02, Pose = UE_HURL_FOLLOW_POSE, HoverY = 0.06, LungeZ = -2.2 },
	{ Time = 2.75, Pose = UE_SMUG_WATCH_POSE, HoverY = 0, LungeZ = -1.4 },
	{ Time = 3.22, Pose = UE_SMUG_RELAX_POSE, HoverY = 0, LungeZ = -0.9 },
	{ Time = 3.60, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeVegetaEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else VEGETA_EVO_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(VEGETA_EVO_KEYFRAMES, VEGETA_EVO_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)
	local breath = math.sin(t * 4.2) * 1.4 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	if t >= 0.95 and t <= 1.86 then
		local heft = math.sin(t * 28) * 1.3 * mask
		addOsc(pose, "RightShoulder", heft, 0, heft * 0.4)
		addOsc(pose, "Waist", -heft * 0.35, 0, 0)
	elseif t > 2.02 and t <= 3.30 then
		local calmSway = math.cos(t * 3.1) * 1.6 * mask
		addOsc(pose, "LeftShoulder", calmSway * 0.7, 0, -calmSway * 0.3)
		addOsc(pose, "RightShoulder", -calmSway * 0.5, 0, calmSway * 0.3)
	end
	return pose, hoverY, lungeZ
end

local function playVegetaEvoVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Vegeta_Evo_HakaiSphere", VEGETA_EVO_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)
		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 28)

		local pitchBlack = Color3.fromRGB(16, 4, 24)
		local hakaiPurple = Color3.fromRGB(205, 28, 255)
		local hakaiDeep = Color3.fromRGB(32, 6, 68)
		local hakaiMagenta = Color3.fromRGB(235, 65, 255)
		local hakaiLavender = Color3.fromRGB(245, 200, 255)

		local egoHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(ctx.UnitModel, Color3.fromHex("#9333EA"), 0.89, hakaiLavender, 0.22)
			egoHL = hl
			registerExternal(hl)
		end

		local initFloorY = resolveFloor(ctx, initBasePos)
		local egoAura: AuraColumnHandle? = nil
		local auraCarrier = VFXToolkit.MakeSafePart(
			effectFolder,
			"UltraEgoAuraCarrier",
			Enum.PartType.Ball,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(initBasePos),
			hakaiPurple,
			Enum.Material.SmoothPlastic,
			1
		)
		local flameEm = createContinuousEmitter(
			auraCarrier,
			"UltraEgoCursedFlames",
			VFXAssets.Textures.Ptc_CursedAuraFlame,
			ColorSequence.new(hakaiMagenta, hakaiDeep),
			NumberSequence.new(2.2 * scaleUnit, 0.35 * scaleUnit),
			30,
			NumberRange.new(0.32, 0.56),
			NumberRange.new(4, 10),
			0.62,
			Vector3.new(0, 11, 0),
			Vector2.new(35, 35)
		)
		flameEm.Enabled = false
		registerEmitter(flameEm)

		-- Hakai Sphere state (created 0.25s, thrown 1.95-2.52s, implodes 2.52-2.66s)
		local sphereRoot: Folder? = nil
		local innerBlackBall: BasePart? = nil
		local outerSwirlA: BasePart? = nil
		local outerSwirlB: BasePart? = nil
		local eclipseEm: ParticleEmitter? = nil
		local sphereLight: PointLight? = nil
		local suctionAnchors: { Part } = {}
		local suctionBeams: { Beam } = {}
		local trailVoidEm: ParticleEmitter? = nil

		local didStartAura = false
		local didEndAura = false
		local didCreateSphere = false
		local didEndSuction = false
		local didStartThrow = false
		local didStartImplode = false
		local didDetonate = false

		local launchSpherePos = initBasePos + Vector3.new(0, 5.2 * scaleUnit, 0) + initRight * (0.4 * scaleUnit)
		local targetDetCenter = initBasePos + initAimDir * (math.clamp(initTargetDist, 14, 62)) + Vector3.new(0, 3.0 * scaleUnit, 0)
		local targetDetFloorY = initFloorY
		local nextArcClk = 1.98
		local nextPostArcClk = 2.68

		local function cleanupSuctionStrands()
			if didEndSuction then
				return
			end
			didEndSuction = true
			for _, bm in ipairs(suctionBeams) do
				if bm.Parent then
					bm.Enabled = false
					bm:Destroy()
				end
			end
			table.clear(suctionBeams)
			for _, anc in ipairs(suctionAnchors) do
				if anc.Parent then
					anc:Destroy()
				end
			end
			table.clear(suctionAnchors)
		end

		local function destroyHakaiSphere()
			cleanupSuctionStrands()
			if eclipseEm then
				eclipseEm.Enabled = false
			end
			if trailVoidEm then
				trailVoidEm.Enabled = false
			end
			if sphereRoot and sphereRoot.Parent then
				sphereRoot:Destroy()
			end
			sphereRoot = nil
			innerBlackBall = nil
			outerSwirlA = nil
			outerSwirlB = nil
			eclipseEm = nil
			sphereLight = nil
			trailVoidEm = nil
		end

		local function ensureHakaiSphere(pos: Vector3, withSuction: boolean)
			if didCreateSphere then
				return
			end
			didCreateSphere = true
			local sf = Instance.new("Folder")
			sf.Name = "HakaiSphereAssembly"
			sf.Parent = effectFolder
			sphereRoot = sf

			local bBall = VFXToolkit.SpawnVFXMesh(
				sf,
				"Mesh_SwirlSphere",
				Vector3.new(0.85, 0.85, 0.85) * scaleUnit,
				CFrame.new(pos),
				pitchBlack,
				Enum.Material.SmoothPlastic,
				0.02
			)
			makeSafeHighlight(bBall, hakaiPurple, 0.88, hakaiLavender, 0.06)
			innerBlackBall = bBall

			outerSwirlA = VFXToolkit.SpawnVFXMesh(
				sf,
				"Mesh_SwirlSphere",
				Vector3.new(1.2, 1.2, 1.2) * scaleUnit,
				CFrame.new(pos),
				hakaiPurple,
				Enum.Material.ForceField,
				0.14
			)
			outerSwirlB = VFXToolkit.SpawnVFXMesh(
				sf,
				"Mesh_SwirlSphere",
				Vector3.new(1.32, 1.32, 1.32) * scaleUnit,
				CFrame.new(pos),
				hakaiMagenta,
				Enum.Material.ForceField,
				0.16
			)

			-- Canon_HakaiDestroyOrb crisp sprite layered onto the Hakai sphere!
			local ecEm = Instance.new("ParticleEmitter")
			ecEm.Name = "HakaiCanonDestroyOrb"
			ecEm.Texture = VFXAssets.Textures.Canon_HakaiDestroyOrb
			ecEm.Color = ColorSequence.new(hakaiLavender, hakaiPurple)
			ecEm.LightEmission = 0.80
			ecEm.Brightness = 4.0
			ecEm.LightInfluence = 0
			ecEm.Size = NumberSequence.new(1.8 * scaleUnit, 2.2 * scaleUnit)
			ecEm.Rate = 18
			ecEm.Lifetime = NumberRange.new(0.18, 0.28)
			ecEm.Speed = NumberRange.new(0.1, 0.6)
			ecEm.LockedToPart = true
			ecEm.Rotation = NumberRange.new(0, 360)
			ecEm.RotSpeed = NumberRange.new(-110, 110)
			ecEm.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(0.7, 0.24),
				NumberSequenceKeypoint.new(1, 1),
			})
			ecEm.Enabled = true
			ecEm.Parent = bBall
			eclipseEm = ecEm
			registerEmitter(ecEm)

			sphereLight = makeSafePointLight(bBall, hakaiPurple, 26, 1.40)

			-- Swirling purple Beam_EnergySpiral suction strands feeding into the growing orb
			if withSuction then
				local centerAtt = Instance.new("Attachment")
				centerAtt.Parent = bBall
				for idx = 1, 5 do
					local anc = VFXToolkit.MakeSafePart(
						sf,
						"HakaiSuctionAnchor_" .. tostring(idx),
						Enum.PartType.Ball,
						Vector3.new(0.16, 0.16, 0.16),
						CFrame.new(pos),
						hakaiPurple,
						Enum.Material.SmoothPlastic,
						1
					)
					local outerAtt = Instance.new("Attachment")
					outerAtt.Parent = anc
					local sb = Instance.new("Beam")
					sb.Name = "HakaiSuctionSpiral_" .. tostring(idx)
					sb.Attachment0 = outerAtt
					sb.Attachment1 = centerAtt
					sb.Texture = VFXAssets.Textures.Detail_VegetaEvo_ErasureDustVortex
					sb.TextureMode = Enum.TextureMode.Wrap
					sb.TextureLength = 8
					sb.TextureSpeed = 4.8
					sb.Width0 = 2.2 * scaleUnit
					sb.Width1 = 0.65 * scaleUnit
					sb.Segments = 14
					sb.FaceCamera = true
					sb.LightEmission = 0.78
					sb.Brightness = 4.0
					sb.LightInfluence = 0
					sb.Color = ColorSequence.new(hakaiMagenta, hakaiPurple)
					sb.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.90),
						NumberSequenceKeypoint.new(0.35, 0.24),
						NumberSequenceKeypoint.new(1, 0.80),
					})
					sb.Parent = anc
					table.insert(suctionAnchors, anc)
					table.insert(suctionBeams, sb)
				end
			end
		end

		local function updateSpherePoseAndSize(centerPos: Vector3, dia: number, elapsed: number, spinMul: number)
			local coreDia = dia * 0.72
			local shellADia = dia
			local shellBDia = dia * 1.12
			if innerBlackBall and innerBlackBall.Parent then
				innerBlackBall.CFrame = CFrame.new(centerPos)
				innerBlackBall.Size = Vector3.new(coreDia, coreDia, coreDia)
			end
			if outerSwirlA and outerSwirlA.Parent then
				outerSwirlA.CFrame = CFrame.new(centerPos) * CFrame.Angles(elapsed * 4.2 * spinMul, elapsed * 6.5 * spinMul, elapsed * 2.8)
				outerSwirlA.Size = Vector3.new(shellADia, shellADia, shellADia)
			end
			if outerSwirlB and outerSwirlB.Parent then
				outerSwirlB.CFrame = CFrame.new(centerPos) * CFrame.Angles(-elapsed * 5.0 * spinMul, elapsed * 4.5, -elapsed * 6.2 * spinMul)
				outerSwirlB.Size = Vector3.new(shellBDia, shellBDia, shellBDia)
			end
			if eclipseEm and eclipseEm.Parent then
				eclipseEm.Size = NumberSequence.new(dia * 1.18, dia * 1.38)
			end
			if sphereLight and sphereLight.Parent then
				sphereLight.Range = math.clamp(dia * 3.2, 10, 42)
			end
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, flatRight, _ = sampleLiveOrigin(ctx)
			local floorY = resolveFloor(ctx, curPos)

			-- Rising purple Ultra Ego flame aura (0.08-2.10s)
			if elapsed >= 0.08 and elapsed <= 2.10 then
				if not didStartAura then
					didStartAura = true
					flameEm.Enabled = true
					egoAura = createAuraColumn(
						effectFolder,
						"UltraEgoFlameAura",
						Vector3.new(curPos.X, floorY + 0.1, curPos.Z),
						8.0 * scaleUnit,
						Color3.fromHex("#9333EA"),
						hakaiMagenta,
						3.6 * scaleUnit,
						5.4 * scaleUnit,
						1.8 * scaleUnit,
						2.8 * scaleUnit,
						0.56,
						2.25
					)
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.new(Vector3.new(curPos.X, floorY + 7.5 * scaleUnit, curPos.Z)),
						VFXAssets.Textures.Detail_VegetaEvo_DestroyerFlameAura,
						14 * scaleUnit,
						17 * scaleUnit,
						{
							Name = "VegetaEvoDestroyerAuraCard",
							Color = Color3.fromHex("#9333EA"),
							DeepRimColor = hakaiMagenta,
							CrossPlanes = true,
							Brightness = 4.0,
							StartScale = 0.72,
							EndScale = 1.18,
							SpinDegPerSec = 40,
							LifeSec = 1.95,
							StartTransparency = 0.06,
						}
					)
				end
				if egoAura then
					egoAura:SetBasePosition(Vector3.new(curPos.X, floorY + 0.1, curPos.Z), 8.2 * scaleUnit)
				end
				if auraCarrier.Parent then
					auraCarrier.CFrame = CFrame.new(curPos)
				end
			elseif didStartAura and not didEndAura then
				didEndAura = true
				flameEm.Enabled = false
				if egoAura then
					egoAura:FadeOut(0.32)
				end
			end

			if egoHL and egoHL.Parent then
				if elapsed >= 2.28 then
					egoHL:Destroy()
					egoHL = nil
				elseif elapsed > 1.95 then
					local fa = clamp01((elapsed - 1.95) / 0.33)
					egoHL.FillTransparency = 0.89 + 0.11 * fa
					egoHL.OutlineTransparency = 0.22 + 0.78 * fa
				end
			end

			-- Phase 1 (0.25-1.94s): Growing Hakai Sphere in RightHand (1.2 -> 9.5 studs)
			if elapsed >= 0.25 and elapsed <= 1.94 then
				local handPos = getLivePartPos(
					ctx.UnitModel,
					"RightHand",
					curPos + flatFwd * (1.2 * scaleUnit) + Vector3.new(0, 3.2 * scaleUnit, 0)
				)
				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.25, 1.90))
				local sphereDia = (1.2 + 8.3 * growA) * scaleUnit
				local hoistBlend = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.90, 1.75))
				local palmOutDir = flatFwd:Lerp(Vector3.new(0, 1, 0), hoistBlend).Unit
				local orbPos = handPos + palmOutDir * (sphereDia * 0.48 + 0.2 * scaleUnit) + Vector3.new(0, hoistBlend * 0.35 * scaleUnit, 0)
				launchSpherePos = orbPos

				ensureHakaiSphere(orbPos, true)
				updateSpherePoseAndSize(orbPos, sphereDia, elapsed, 1.0)
				if sphereLight and sphereLight.Parent then
					sphereLight.Brightness = clampBrightness(0.85 + 0.65 * growA)
				end

				-- Update orbiting suction strands pulling inward
				local strandRad = (sphereDia * 0.78 + 2.6 * scaleUnit)
				for idx, anc in ipairs(suctionAnchors) do
					if anc.Parent then
						local theta = elapsed * 4.5 + (idx / #suctionAnchors) * math.pi * 2
						local phi = math.sin(elapsed * 2.8 + idx * 1.4) * 0.85
						local off = Vector3.new(
							math.cos(theta) * math.cos(phi),
							math.sin(phi),
							math.sin(theta) * math.cos(phi)
						) * strandRad
						local startPt = orbPos + off
						local pullDir = orbPos - startPt
						if pullDir.Magnitude > 0.05 then
							anc.CFrame = CFrame.lookAt(startPt, orbPos)
						else
							anc.CFrame = CFrame.new(startPt)
						end
						local bm = suctionBeams[idx]
						if bm and bm.Parent then
							bm.CurveSize0 = math.sin(elapsed * 8 + idx) * (sphereDia * 0.38)
							bm.CurveSize1 = -math.cos(elapsed * 8 + idx) * (sphereDia * 0.25)
						end
					end
				end
			elseif didCreateSphere and not didEndSuction and elapsed > 1.94 then
				cleanupSuctionStrands()
			end

			-- Phase 2 (1.95-2.52s): Hurl sphere along downward arc to target center (floorY + 3.0)
			if elapsed >= 1.95 and elapsed <= 2.52 then
				if not didStartThrow then
					didStartThrow = true
					cleanupSuctionStrands()
					ensureHakaiSphere(launchSpherePos, false)

					local throwDir, throwDist = computeHorizAimFromLaunch(curPos, ctx.TargetPos, initAimDir, initTargetDist)
					local clampedDist = math.clamp(throwDist, 12, 60)
					local destXZ = curPos + throwDir * clampedDist
					targetDetFloorY = resolveFloor(ctx, destXZ)
					targetDetCenter = Vector3.new(destXZ.X, targetDetFloorY + 3.0 * scaleUnit, destXZ.Z)

					local aimVec = targetDetCenter - launchSpherePos
					local throwUnit = if aimVec.Magnitude > 0.05 then aimVec.Unit else throwDir
					local throwConePos = launchSpherePos + throwUnit * (1.2 * scaleUnit)
					local cone = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_WindCone",
						Vector3.new(8.5, 8.5, 5.2) * scaleUnit,
						CFrame.lookAt(throwConePos, throwConePos + throwUnit),
						hakaiPurple,
						Enum.Material.Neon,
						0.38,
						0.32,
						{
							Size = Vector3.new(13, 13, 8) * scaleUnit,
							Transparency = 1,
						}
					)
					cone.Name = "HakaiThrowCone"

					if innerBlackBall and innerBlackBall.Parent then
						local vEm = createContinuousEmitter(
							innerBlackBall,
							"HakaiVoidFlightSmoke",
							VFXAssets.Textures.Ptc_DarkWispySmoke,
							ColorSequence.new(hakaiPurple, pitchBlack),
							NumberSequence.new(4.2 * scaleUnit, 7.8 * scaleUnit),
							36,
							NumberRange.new(0.28, 0.48),
							NumberRange.new(3, 9),
							0.24
						)
						trailVoidEm = vEm
						registerEmitter(vEm)
					end
				end

				local u = VFXToolkit.SubProgress(elapsed, 1.95, 2.52)
				local easeU = VFXToolkit.SmootherStep(u)
				local arcLift = math.sin(u * math.pi) * (2.4 * scaleUnit)
				local curSpherePos = launchSpherePos:Lerp(targetDetCenter, easeU) + Vector3.new(0, arcLift, 0)
				updateSpherePoseAndSize(curSpherePos, 9.5 * scaleUnit, elapsed, 1.6)

				if elapsed >= nextArcClk then
					nextArcClk = elapsed + 0.11
					local randOff = Vector3.new((math.random() - 0.5) * 8, (math.random() - 0.5) * 6, (math.random() - 0.5) * 8) * scaleUnit
					VFXToolkit.SpawnLightningArcs(effectFolder, curSpherePos, curSpherePos + randOff, {
						ArcCount = 2,
						Color = hakaiPurple,
						CoreColor = pitchBlack,
						Width = 1.15 * scaleUnit,
						Jitter = 1.9 * scaleUnit,
						LifeSec = 0.14,
						IsBlackCore = true,
					})
				end
			elseif didStartThrow and trailVoidEm and elapsed > 2.52 then
				trailVoidEm.Enabled = false
			end

			-- Phase 3 (2.52-2.66s): Momentary Implosion Inward at target center
			if elapsed >= 2.52 and elapsed <= 2.66 then
				if not didStartImplode then
					didStartImplode = true
					ensureHakaiSphere(targetDetCenter, false)
					if trailVoidEm then
						trailVoidEm.Enabled = false
					end
					local implRing = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_ShockRing",
						Vector3.new(18, 0.45, 18) * scaleUnit,
						CFrame.new(targetDetCenter),
						hakaiMagenta,
						Enum.Material.Neon,
						0.30,
						0.14,
						{
							Size = Vector3.new(1.5, 0.25, 1.5) * scaleUnit,
							Transparency = 0.9,
						}
					)
					implRing.Name = "HakaiImplosionRing"
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.new(targetDetCenter),
						VFXAssets.Textures.Detail_VegetaEvo_VoidCollapseImplosion,
						22 * scaleUnit,
						22 * scaleUnit,
						{
							Name = "VegetaEvoVoidImplosionCard",
							Color = hakaiMagenta,
							DeepRimColor = hakaiDeep,
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 1.30,
							EndScale = 0.35,
							SpinDegPerSec = 180,
							LifeSec = 0.38,
							StartTransparency = 0.04,
						}
					)
				end

				local impA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 2.52, 2.66))
				local impDia = (9.5 - 7.7 * impA) * scaleUnit
				updateSpherePoseAndSize(targetDetCenter, impDia, elapsed, 3.0)
				if sphereLight and sphereLight.Parent then
					sphereLight.Brightness = clampBrightness(1.45 * (1 - 0.7 * impA))
				end
			elseif (didCreateSphere or didStartThrow or didStartImplode) and elapsed > 2.66 and sphereRoot then
				destroyHakaiSphere()
			end

			-- Phase 4 (2.66-3.45s): Purple-Black Hakai Disintegration Detonation
			if elapsed >= 2.66 and not didDetonate then
				didDetonate = true
				destroyHakaiSphere()

				local groundPos = Vector3.new(targetDetCenter.X, targetDetFloorY, targetDetCenter.Z)
				VFXToolkit.SpawnDecalPlate(
					effectFolder,
					"VegetaEvoErasureDustVortexPlate",
					VFXAssets.Textures.Detail_VegetaEvo_ErasureDustVortex,
					groundPos + Vector3.new(0, 0.08, 0),
					34 * scaleUnit,
					hakaiPurple,
					0.04,
					1.45,
					0
				)
				VFXToolkit.SpawnSakugaHitFlash(effectFolder, targetDetCenter, hakaiPurple, 2.5 * scaleUnit)
				VFXToolkit.EmitSpriteBurst(effectFolder, targetDetCenter, VFXAssets.Textures.Canon_HakaiDestroyOrb, 6, {
					Name = "HakaiDestroyCanonBurst",
					Color = ColorSequence.new(hakaiLavender, hakaiPurple),
					Size = NumberSequence.new(5.5 * scaleUnit, 22.0 * scaleUnit),
					Speed = NumberRange.new(4, 16),
					Lifetime = NumberRange.new(0.32, 0.52),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, targetDetCenter, VFXAssets.Textures.FX_SpaceShatter, 16, {
					Name = "HakaiSpaceShatter",
					Color = ColorSequence.new(hakaiLavender, hakaiDeep),
					Size = NumberSequence.new(9.5 * scaleUnit, 16.5 * scaleUnit),
					Speed = NumberRange.new(10, 26),
					Lifetime = NumberRange.new(0.32, 0.58),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 0.78,
					Brightness = 3.8,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, targetDetCenter, VFXAssets.Textures.Ptc_DarkWispySmoke, 22, {
					Name = "HakaiDisintegrationSmoke",
					Color = ColorSequence.new(hakaiDeep, pitchBlack),
					Size = NumberSequence.new(5.5 * scaleUnit, 13.5 * scaleUnit),
					Speed = NumberRange.new(14, 34),
					Lifetime = NumberRange.new(0.55, 0.95),
					SpreadAngle = Vector2.new(180, 180),
					Acceleration = Vector3.new(0, 7, 0),
					LightEmission = 0.14,
					Brightness = 1.4,
				})
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 20 * scaleUnit,
					PrimaryColor = hakaiPurple,
					SecondaryColor = hakaiLavender,
					LifeSec = 1.25,
					RockCount = 10,
					LightningCount = 8,
					PlumeHeight = 36 * scaleUnit,
				})
			end

			if elapsed >= 2.68 and elapsed <= 3.45 and elapsed >= nextPostArcClk then
				nextPostArcClk = elapsed + 0.14
				local rOffA = Vector3.new((math.random() - 0.5) * 16, math.random() * 7, (math.random() - 0.5) * 16) * scaleUnit
				local rOffB = Vector3.new((math.random() - 0.5) * 20, math.random() * 9, (math.random() - 0.5) * 20) * scaleUnit
				VFXToolkit.SpawnLightningArcs(effectFolder, targetDetCenter + rOffA * 0.4, targetDetCenter + rOffB, {
					ArcCount = 2,
					Color = hakaiMagenta,
					CoreColor = pitchBlack,
					Width = 1.15 * scaleUnit,
					Jitter = 2.1 * scaleUnit,
					LifeSec = 0.18,
					IsBlackCore = true,
				})
			end
		end

		local function onTeardown()
			destroyHakaiSphere()
			if egoHL and egoHL.Parent then
				egoHL:Destroy()
				egoHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- 3. DB_GOKU_EVO — TRUE ULTRA INSTINCT: AUTONOMOUS RUSH -> DIVINE KAMEHAMEHA (3.80s)
-- ============================================================================
local GOKU_EVO_DUR = 3.80

local UI_SERENE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0, 0),
	Root = Vector3.new(0, 0, 0),
	Waist = Vector3.new(0, 0, 0),
	Neck = Vector3.new(0, 0, 0),
	LeftShoulder = Vector3.new(6, 0, -14),
	LeftElbow = Vector3.new(28, 0, 0),
	RightShoulder = Vector3.new(6, 0, 14),
	RightElbow = Vector3.new(28, 0, 0),
	LeftHip = Vector3.new(8, 4, -4),
	LeftKnee = Vector3.new(-12, 0, 0),
	LeftAnkle = Vector3.new(4, 0, 0),
	RightHip = Vector3.new(-6, -4, 4),
	RightKnee = Vector3.new(-10, 0, 0),
	RightAnkle = Vector3.new(4, 0, 0),
})

-- Blitz 1: Right-hand high knife-hand blitz
local UI_BLITZ1_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.20, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-16, 32, -8),
	Neck = Vector3.new(12, -28, 0),
	LeftShoulder = Vector3.new(-26, 12, -24),
	LeftElbow = Vector3.new(44, 0, 0),
	RightShoulderPos = Vector3.new(-0.04, 0.04, -0.10),
	RightShoulder = Vector3.new(102, -18, 12),
	RightElbow = Vector3.new(12, 0, 0),
	RightWrist = Vector3.new(14, 0, 0),
	LeftHip = Vector3.new(42, 8, -8),
	LeftKnee = Vector3.new(-50, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-28, -8, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

-- Blitz 2: Left-hand low sweeping cross-slash blitz
local UI_BLITZ2_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.24, 0),
	Root = Vector3.new(-12, 0, 0),
	Waist = Vector3.new(-14, -36, 10),
	Neck = Vector3.new(12, 32, 0),
	LeftShoulderPos = Vector3.new(0.04, 0.02, -0.10),
	LeftShoulder = Vector3.new(84, 24, -22),
	LeftElbow = Vector3.new(16, 0, 0),
	LeftWrist = Vector3.new(18, 0, 0),
	RightShoulder = Vector3.new(-32, -16, 28),
	RightElbow = Vector3.new(42, 0, 0),
	LeftHip = Vector3.new(-30, 8, -8),
	LeftKnee = Vector3.new(-24, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(44, -8, 8),
	RightKnee = Vector3.new(-52, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

-- Blitz 3: Aerial rising knee + skyward uppercut
local UI_BLITZ3_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0.10, 0),
	Root = Vector3.new(8, 0, 0),
	Waist = Vector3.new(8, 24, -6),
	Neck = Vector3.new(-8, -22, 0),
	LeftShoulder = Vector3.new(-18, 14, -20),
	LeftElbow = Vector3.new(52, 0, 0),
	RightShoulder = Vector3.new(134, 0, 16),
	RightElbow = Vector3.new(64, 0, 0),
	LeftHip = Vector3.new(68, 0, -6),
	LeftKnee = Vector3.new(-92, 0, 0),
	LeftAnkle = Vector3.new(24, 0, 0),
	RightHip = Vector3.new(-22, -6, 6),
	RightKnee = Vector3.new(-18, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

-- Blitz 4: Double-palm autonomous surge
local UI_BLITZ4_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.20, 0),
	Root = Vector3.new(-12, 0, 0),
	Waist = Vector3.new(-22, -16, 0),
	Neck = Vector3.new(14, 14, 0),
	LeftShoulderPos = Vector3.new(0.06, 0.02, -0.10),
	LeftShoulder = Vector3.new(94, -10, 14),
	LeftElbow = Vector3.new(10, 0, 0),
	LeftWrist = Vector3.new(66, 0, 0),
	RightShoulderPos = Vector3.new(-0.06, 0.02, -0.10),
	RightShoulder = Vector3.new(94, 10, -14),
	RightElbow = Vector3.new(10, 0, 0),
	RightWrist = Vector3.new(66, 0, 0),
	LeftHip = Vector3.new(-24, 6, -6),
	LeftKnee = Vector3.new(-24, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(36, -6, 6),
	RightKnee = Vector3.new(-44, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

-- Aerial backflip arc (3 waypoints <125 deg apart for clean backward rotation)
local UI_BACKFLIP_A_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0.18, 0),
	Root = Vector3.new(118, 0, 0),
	Waist = Vector3.new(18, 0, 0),
	Neck = Vector3.new(10, 0, 0),
	LeftShoulder = Vector3.new(46, 0, -24),
	LeftElbow = Vector3.new(72, 0, 0),
	RightShoulder = Vector3.new(46, 0, 24),
	RightElbow = Vector3.new(72, 0, 0),
	LeftHip = Vector3.new(76, 0, -6),
	LeftKnee = Vector3.new(-102, 0, 0),
	RightHip = Vector3.new(76, 0, 6),
	RightKnee = Vector3.new(-102, 0, 0),
})

local UI_BACKFLIP_B_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0.22, 0),
	Root = Vector3.new(236, 0, 0),
	Waist = Vector3.new(14, -18, 0),
	Neck = Vector3.new(8, 16, 0),
	LeftShoulder = Vector3.new(38, -14, -18),
	LeftElbow = Vector3.new(78, 0, 0),
	RightShoulder = Vector3.new(24, -14, 18),
	RightElbow = Vector3.new(86, 0, 0),
	LeftHip = Vector3.new(54, 4, -6),
	LeftKnee = Vector3.new(-74, 0, 0),
	RightHip = Vector3.new(44, -4, 6),
	RightKnee = Vector3.new(-64, 0, 0),
})

local UI_HIP_CHARGE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.10, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(-8, -45, 0),
	Neck = Vector3.new(8, 42, 0),
	LeftShoulderPos = Vector3.new(0.06, -0.02, -0.08),
	LeftShoulder = Vector3.new(38, -32, 22),
	LeftElbow = Vector3.new(84, 0, 0),
	LeftWrist = Vector3.new(20, -44, 0),
	RightShoulderPos = Vector3.new(-0.04, -0.04, 0.08),
	RightShoulder = Vector3.new(-22, -26, 20),
	RightElbow = Vector3.new(108, 0, 0),
	RightWrist = Vector3.new(22, 58, -18),
	LeftHip = Vector3.new(22, 6, -8),
	LeftKnee = Vector3.new(-30, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-16, -6, 8),
	RightKnee = Vector3.new(-20, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local UI_DIVINE_KAME_FIRE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.18, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-16, 0, 0),
	Neck = Vector3.new(14, 0, 0),
	LeftShoulderPos = Vector3.new(0.10, 0.02, -0.14),
	LeftShoulder = Vector3.new(92, -6, 10),
	LeftElbow = Vector3.new(6, 0, 0),
	LeftWrist = Vector3.new(72, 0, 0),
	RightShoulderPos = Vector3.new(-0.10, 0.02, -0.14),
	RightShoulder = Vector3.new(92, 6, -10),
	RightElbow = Vector3.new(6, 0, 0),
	RightWrist = Vector3.new(72, 0, 0),
	LeftHip = Vector3.new(26, 6, -8),
	LeftKnee = Vector3.new(-32, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-18, -6, 8),
	RightKnee = Vector3.new(-20, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local UI_SLIDE_RECOIL_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.12, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-14, 0, 0),
	Neck = Vector3.new(12, 0, 0),
	LeftShoulderPos = Vector3.new(0.10, 0.02, -0.14),
	LeftShoulder = Vector3.new(90, -5, 9),
	LeftElbow = Vector3.new(8, 0, 0),
	LeftWrist = Vector3.new(74, 0, 0),
	RightShoulderPos = Vector3.new(-0.10, 0.02, -0.14),
	RightShoulder = Vector3.new(90, 5, -9),
	RightElbow = Vector3.new(8, 0, 0),
	RightWrist = Vector3.new(74, 0, 0),
	LeftHip = Vector3.new(18, 6, -8),
	LeftKnee = Vector3.new(-22, 0, 0),
	LeftAnkle = Vector3.new(8, 0, 0),
	RightHip = Vector3.new(-14, -6, 8),
	RightKnee = Vector3.new(-16, 0, 0),
	RightAnkle = Vector3.new(8, 0, 0),
})

local UI_FEATHER_LAND_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, 0.04, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(2, 0, 0),
	Neck = Vector3.new(-2, 0, 0),
	LeftShoulder = Vector3.new(10, 0, -18),
	LeftElbow = Vector3.new(22, 0, 0),
	RightShoulder = Vector3.new(10, 0, 18),
	RightElbow = Vector3.new(22, 0, 0),
	LeftHip = Vector3.new(8, 4, -4),
	LeftKnee = Vector3.new(-14, 0, 0),
	RightHip = Vector3.new(-4, -4, 4),
	RightKnee = Vector3.new(-10, 0, 0),
})

local UI_SERENE_COIL_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.04, 0),
	Root = Vector3.new(-2, 0, 0),
	Waist = Vector3.new(-3, 4, 0),
	Neck = Vector3.new(2, -4, 0),
	LeftShoulder = Vector3.new(10, 2, -16),
	LeftElbow = Vector3.new(32, 0, 0),
	RightShoulder = Vector3.new(12, -2, 16),
	RightElbow = Vector3.new(32, 0, 0),
	LeftHip = Vector3.new(12, 4, -5),
	LeftKnee = Vector3.new(-18, 0, 0),
	LeftAnkle = Vector3.new(6, 0, 0),
	RightHip = Vector3.new(-8, -4, 5),
	RightKnee = Vector3.new(-14, 0, 0),
	RightAnkle = Vector3.new(6, 0, 0),
})

local UI_HIP_CHARGE_PEAK_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.14, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-10, -45, 0),
	Neck = Vector3.new(10, 42, 0),
	LeftShoulderPos = Vector3.new(0.06, -0.02, -0.08),
	LeftShoulder = Vector3.new(42, -34, 20),
	LeftElbow = Vector3.new(88, 0, 0),
	LeftWrist = Vector3.new(24, -46, 0),
	RightShoulderPos = Vector3.new(-0.04, -0.04, 0.08),
	RightShoulder = Vector3.new(-26, -28, 22),
	RightElbow = Vector3.new(112, 0, 0),
	RightWrist = Vector3.new(24, 62, -18),
	LeftHip = Vector3.new(26, 6, -8),
	LeftKnee = Vector3.new(-34, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-18, -6, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local GOKU_EVO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = UI_SERENE_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 0.28, Pose = UI_SERENE_COIL_POSE, HoverY = 0.06, LungeZ = 0 },
	{ Time = 0.42, Pose = UI_BLITZ1_POSE, HoverY = 0.55, LungeZ = -1.6 },
	{ Time = 0.62, Pose = UI_BLITZ2_POSE, HoverY = 0.95, LungeZ = -2.2 },
	{ Time = 0.82, Pose = UI_BLITZ3_POSE, HoverY = 1.65, LungeZ = -1.8 },
	{ Time = 1.04, Pose = UI_BLITZ4_POSE, HoverY = 2.05, LungeZ = -2.6 },
	{ Time = 1.33, Pose = UI_BACKFLIP_A_POSE, HoverY = 3.10, LungeZ = -0.3 },
	{ Time = 1.46, Pose = UI_BACKFLIP_B_POSE, HoverY = 3.85, LungeZ = 1.4 },
	{ Time = 1.62, Pose = UI_HIP_CHARGE_POSE, HoverY = 4.00, LungeZ = 2.4 },
	{ Time = 1.90, Pose = UI_HIP_CHARGE_PEAK_POSE, HoverY = 4.00, LungeZ = 2.4 },
	{ Time = 2.00, Pose = UI_DIVINE_KAME_FIRE_POSE, HoverY = 4.00, LungeZ = 1.8 },
	{ Time = 3.12, Pose = UI_SLIDE_RECOIL_POSE, HoverY = 3.40, LungeZ = 3.0 },
	{ Time = 3.46, Pose = UI_FEATHER_LAND_POSE, HoverY = 1.15, LungeZ = 0.9 },
	{ Time = 3.80, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeGokuEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else GOKU_EVO_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(GOKU_EVO_KEYFRAMES, GOKU_EVO_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)
	local breath = math.sin(t * 4.0) * 1.1 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	if t <= 0.30 then
		local calmFloat = math.sin(t * 6.5) * 1.2 * mask
		addOsc(pose, "LeftShoulder", 0, 0, -calmFloat)
		addOsc(pose, "RightShoulder", 0, 0, calmFloat)
	elseif t >= 1.60 and t < 1.92 then
		local gatherVib = math.sin(t * 36) * 1.3 * mask
		addOsc(pose, "LeftShoulder", gatherVib, 0, 0)
		addOsc(pose, "RightShoulder", -gatherVib, 0, 0)
	elseif t >= 2.00 and t <= 3.12 then
		local slidePulse = math.sin(t * 44) * 1.2 * mask
		addOsc(pose, "LeftShoulder", slidePulse, 0, 0)
		addOsc(pose, "RightShoulder", -slidePulse, 0, 0)
		addOsc(pose, "Waist", -slidePulse * 0.4, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playGokuEvoVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Goku_Evo_TrueUI", GOKU_EVO_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)
		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 28)

		local silverWhite = Color3.fromRGB(240, 250, 255)
		local silverMist = Color3.fromRGB(165, 225, 255)
		local uiCyan = Color3.fromRGB(125, 215, 255)
		local divineBlue = Color3.fromRGB(18, 42, 145)

		local uiHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(ctx.UnitModel, silverMist, 0.88, silverWhite, 0.14)
			uiHL = hl
			registerExternal(hl)
		end

		-- Serene silver UI heat mist + Canon_UltraInstinctHeatAura (0.06-3.40s)
		local uiAura: AuraColumnHandle? = nil
		local auraCarrier = VFXToolkit.MakeSafePart(
			effectFolder,
			"UIAuraSparkCarrier",
			Enum.PartType.Block,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(initBasePos),
			silverMist,
			Enum.Material.SmoothPlastic,
			1
		)
		local uiStarEm = createContinuousEmitter(
			auraCarrier,
			"UISilverSparkles",
			VFXAssets.Textures.Ptc_SparkleStar,
			ColorSequence.new(silverWhite, uiCyan),
			NumberSequence.new(1.05 * scaleUnit, 0),
			24,
			NumberRange.new(0.45, 0.85),
			NumberRange.new(2.0, 5.2),
			0.80,
			Vector3.new(0, 6.2, 0),
			Vector2.new(45, 45),
			3.8
		)
		local uiHeatEm = createContinuousEmitter(
			auraCarrier,
			"UIHeatMistOrbs",
			VFXAssets.Textures.Canon_UltraInstinctHeatAura,
			ColorSequence.new(silverWhite, divineBlue),
			NumberSequence.new(2.6 * scaleUnit, 4.4 * scaleUnit),
			16,
			NumberRange.new(0.45, 0.72),
			NumberRange.new(1.2, 3.8),
			0.78,
			Vector3.new(0, 5.5, 0),
			Vector2.new(36, 36),
			3.8
		)
		uiStarEm.Enabled = false
		uiHeatEm.Enabled = false
		registerEmitter(uiStarEm)
		registerEmitter(uiHeatEm)

		-- Precompute 4 hyper-speed blitz corners around target
		local targetDistClamped = math.clamp(initTargetDist, 10, 64)
		local blitzTargetXZ = initBasePos + initAimDir * targetDistClamped
		local blitzFloorY = resolveFloor(ctx, blitzTargetXZ)
		local blitzCenter = Vector3.new(blitzTargetXZ.X, blitzFloorY + 2.6 * scaleUnit, blitzTargetXZ.Z)
		local blitzOffsets = {
			-initAimDir * (3.8 * scaleUnit) - initRight * (4.6 * scaleUnit) + Vector3.new(0, 0.2 * scaleUnit, 0),
			initAimDir * (3.6 * scaleUnit) + initRight * (4.8 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0),
			-initAimDir * (2.6 * scaleUnit) + initRight * (5.2 * scaleUnit) + Vector3.new(0, 2.2 * scaleUnit, 0),
			initAimDir * (4.2 * scaleUnit) - initRight * (3.6 * scaleUnit) + Vector3.new(0, 1.4 * scaleUnit, 0),
		}
		local blitzTimes = { 0.38, 0.58, 0.78, 0.98 }
		local blitzTriggered = { false, false, false, false }
		local prevBlitzPos = initBasePos + Vector3.new(0, 2.2 * scaleUnit, 0)

		-- Silver-cyan galaxy charge orb (1.30-1.95s)
		local chargeSwirl: BasePart? = nil
		local chargeCore: BasePart? = nil
		local chargeStarEm: ParticleEmitter? = nil
		local chargeLight: PointLight? = nil

		-- Aerial 6-Layer Silver Galaxy Kamehameha handle (2.00-3.15s)
		local galaxyBeamHandle: VFXToolkit.EnergyBeamHandle? = nil

		local didStartAura = false
		local didEndAura = false
		local didStartCharge = false
		local didEndCharge = false
		local didStartBeam = false
		local didEndBeam = false
		local didDetonate = false

		local lastBeamTargetCenter = blitzCenter
		local lastBeamFloorY = blitzFloorY

		local function spawnAfterimageDash(fromPos: Vector3, toPos: Vector3)
			local span = toPos - fromPos
			if span.Magnitude < 0.25 or not effectFolder.Parent then
				return
			end
			local dashDir = span.Unit
			local dashFolder = Instance.new("Folder")
			dashFolder.Name = "UIAfterimageDash"
			dashFolder.Parent = effectFolder

			local a0Part = VFXToolkit.MakeSafePart(
				dashFolder,
				"DashStart",
				Enum.PartType.Ball,
				Vector3.new(0.15, 0.15, 0.15),
				CFrame.lookAt(fromPos, toPos),
				silverMist,
				Enum.Material.SmoothPlastic,
				1
			)
			local a1Part = VFXToolkit.MakeSafePart(
				dashFolder,
				"DashEnd",
				Enum.PartType.Ball,
				Vector3.new(0.15, 0.15, 0.15),
				CFrame.lookAt(toPos, toPos + dashDir),
				uiCyan,
				Enum.Material.SmoothPlastic,
				1
			)
			local att0 = Instance.new("Attachment")
			att0.Parent = a0Part
			local att1 = Instance.new("Attachment")
			att1.Parent = a1Part

			local b = Instance.new("Beam")
			b.Name = "UIAfterimageGalaxyStream"
			b.Attachment0 = att0
			b.Attachment1 = att1
			b.Texture = VFXAssets.Textures.Beam_GalaxyStream
			b.TextureMode = Enum.TextureMode.Stretch
			b.TextureLength = 1
			b.Segments = 10
			b.FaceCamera = true
			b.LightEmission = 0.56
			b.LightInfluence = 0
			b.Width0 = 1.6 * scaleUnit
			b.Width1 = 2.8 * scaleUnit
			b.Color = ColorSequence.new(silverWhite, uiCyan)
			b.Transparency = NumberSequence.new(0.22)
			b.Parent = a0Part

			local nv = Instance.new("NumberValue")
			nv.Value = 0.22
			nv.Parent = dashFolder
			nv:GetPropertyChangedSignal("Value"):Connect(function()
				if b.Parent then
					b.Transparency = NumberSequence.new(nv.Value)
				end
			end)
			TweenService:Create(nv, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Value = 1,
			}):Play()
			Debris:AddItem(dashFolder, 0.42)
		end

		local function spawnBlitzImpact(idx: number, fromPos: Vector3, cornerPos: Vector3)
			if not effectFolder.Parent then
				return
			end
			local dashVec = cornerPos - fromPos
			local dashDir = if dashVec.Magnitude > 0.05 then dashVec.Unit else initAimDir
			local strikePos = cornerPos:Lerp(blitzCenter, 0.55)

			spawnAfterimageDash(fromPos, cornerPos)

			emitDirectionalSpriteBurst(
				effectFolder,
				strikePos,
				dashDir,
				VFXAssets.Textures.Ptc_SpeedLines,
				12,
				{
					Name = "UIBlitzSpeedLines_" .. tostring(idx),
					Color = ColorSequence.new(silverWhite, uiCyan),
					Size = NumberSequence.new(2.2 * scaleUnit, 0.2 * scaleUnit),
					Speed = NumberRange.new(26, 52),
					Lifetime = NumberRange.new(0.18, 0.30),
					SpreadAngle = Vector2.new(24, 24),
					LightEmission = 0.60,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
				}
			)

			VFXToolkit.SpawnVFXMesh(
				effectFolder,
				"Mesh_ShockRing",
				Vector3.new(2.2, 0.24, 2.2) * scaleUnit,
				CFrame.lookAt(strikePos, strikePos + dashDir) * CFrame.Angles(math.rad(90), 0, 0),
				silverWhite,
				Enum.Material.Neon,
				0.26,
				0.26,
				{
					Size = Vector3.new(9.5, 0.14, 9.5) * scaleUnit,
					Transparency = 1,
				}
			)

			VFXToolkit.SpawnSakugaHitFlash(effectFolder, strikePos, uiCyan, 1.45 * scaleUnit)
			VFXToolkit.SpawnSakugaCard3D(
				effectFolder,
				CFrame.lookAt(strikePos, strikePos + dashDir),
				VFXAssets.Textures.Detail_GokuUI_AirPunchShockRing,
				11.5 * scaleUnit,
				11.5 * scaleUnit,
				{
					Name = "GokuUIAirPunchRing_" .. tostring(idx),
					Color = silverWhite,
					DeepRimColor = divineBlue,
					Brightness = 4.2,
					StartScale = 0.65,
					EndScale = 1.40,
					SpinDegPerSec = 85,
					LifeSec = 0.45,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.EmitSpriteBurst(effectFolder, strikePos, VFXAssets.Textures.Canon_UltraInstinctHeatAura, 4, {
				Name = "UIBlitzStarBurst_" .. tostring(idx),
				Color = ColorSequence.new(silverWhite, divineBlue),
				Size = NumberSequence.new(4.2 * scaleUnit, 0),
				Speed = NumberRange.new(16, 36),
				Lifetime = NumberRange.new(0.18, 0.32),
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end

		local function cleanupChargeOrb()
			if didEndCharge then
				return
			end
			didEndCharge = true
			if chargeStarEm then
				chargeStarEm.Enabled = false
			end
			if chargeSwirl and chargeSwirl.Parent then
				chargeSwirl:Destroy()
			end
			if chargeCore and chargeCore.Parent then
				chargeCore:Destroy()
			end
			chargeSwirl = nil
			chargeCore = nil
			chargeStarEm = nil
			chargeLight = nil
		end

		local function cleanupAngledBeam(fadeSec: number)
			if didEndBeam then
				return
			end
			didEndBeam = true
			if galaxyBeamHandle then
				galaxyBeamHandle:Destroy(fadeSec)
				galaxyBeamHandle = nil
			end
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, flatRight, _ = sampleLiveOrigin(ctx)
			local floorY = resolveFloor(ctx, curPos)

			-- Serene silver UI heat mist (0.06-3.40s)
			if elapsed >= 0.06 and elapsed <= 3.40 then
				if not didStartAura then
					didStartAura = true
					uiStarEm.Enabled = true
					uiHeatEm.Enabled = true
					uiAura = createAuraColumn(
						effectFolder,
						"UltraInstinctHeatMist",
						Vector3.new(curPos.X, floorY + 0.1, curPos.Z),
						7.8 * scaleUnit,
						silverMist,
						uiCyan,
						3.2 * scaleUnit,
						4.8 * scaleUnit,
						1.5 * scaleUnit,
						2.4 * scaleUnit,
						0.45,
						1.65
					)
				end
				local auraHeight = math.max(7.4 * scaleUnit, (curPos.Y - floorY) + 5.2 * scaleUnit)
				if uiAura then
					uiAura:SetBasePosition(Vector3.new(curPos.X, floorY + 0.1, curPos.Z), auraHeight)
				end
				if auraCarrier.Parent then
					auraCarrier.CFrame = CFrame.new(curPos)
				end
			elseif didStartAura and not didEndAura then
				didEndAura = true
				uiStarEm.Enabled = false
				uiHeatEm.Enabled = false
				if uiAura then
					uiAura:FadeOut(0.28)
				end
			end

			if uiHL and uiHL.Parent then
				if elapsed >= 3.44 then
					uiHL:Destroy()
					uiHL = nil
				elseif elapsed > 3.12 then
					local fa = clamp01((elapsed - 3.12) / 0.32)
					uiHL.FillTransparency = 0.90 + 0.10 * fa
					uiHL.OutlineTransparency = 0.24 + 0.76 * fa
				end
			end

			-- Phase 1 (0.35-1.20s): 4 sequential hyper-speed blitz impacts around target
			if elapsed >= 0.35 and elapsed <= 1.25 then
				for idx, fireTime in ipairs(blitzTimes) do
					if elapsed >= fireTime and not blitzTriggered[idx] then
						blitzTriggered[idx] = true
						local cornerPos = blitzCenter + blitzOffsets[idx]
						spawnBlitzImpact(idx, prevBlitzPos, cornerPos)
						prevBlitzPos = cornerPos
					end
				end
			end

			-- Phase 2 (1.30-1.95s): Silver-cyan galaxy charge orb at tucked hands
			if elapsed >= 1.30 and elapsed <= 1.95 then
				local fallbackHipPos = curPos + flatRight * (0.85 * scaleUnit) - flatFwd * (0.25 * scaleUnit) + Vector3.new(0, 0.2 * scaleUnit, 0)
				local orbPos = getLiveMidHands(ctx.UnitModel, fallbackHipPos)
				if not didStartCharge then
					didStartCharge = true
					chargeSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.55, 0.55, 0.55) * scaleUnit,
						CFrame.new(orbPos),
						divineBlue,
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(chargeSwirl :: Instance, uiCyan, 0.88, silverWhite, 0.06)
					local cCore = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.32, 0.32, 0.32) * scaleUnit,
						CFrame.new(orbPos),
						silverWhite,
						Enum.Material.Neon,
						0.14
					)
					chargeCore = cCore
					chargeLight = makeSafePointLight(cCore, uiCyan, 22, 1.40)
					local cStar = createContinuousEmitter(
						cCore,
						"UIGalaxyChargeSparkles",
						VFXAssets.Textures.Canon_UltraInstinctHeatAura,
						ColorSequence.new(silverWhite, divineBlue),
						NumberSequence.new(1.55 * scaleUnit, 0),
						32,
						NumberRange.new(0.18, 0.34),
						NumberRange.new(3, 8),
						0.80,
						Vector3.zero,
						Vector2.new(180, 180),
						3.8
					)
					chargeStarEm = cStar
					registerEmitter(cStar)
				end

				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.30, 1.92))
				local swirlDia = (0.55 + 2.05 * growA) * scaleUnit
				local coreDia = (0.32 + 1.05 * growA) * scaleUnit
				if chargeSwirl and chargeSwirl.Parent then
					chargeSwirl.CFrame = CFrame.new(orbPos) * CFrame.Angles(elapsed * 6, elapsed * 9, elapsed * 4)
					chargeSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if chargeCore and chargeCore.Parent then
					chargeCore.CFrame = CFrame.new(orbPos)
					chargeCore.Size = Vector3.new(coreDia, coreDia, coreDia)
				end
				if chargeLight and chargeLight.Parent then
					chargeLight.Brightness = clampBrightness(0.75 + 0.60 * growA)
				end
			elseif didStartCharge and not didEndCharge then
				cleanupChargeOrb()
			end

			-- Phase 3 (2.00-3.15s): Aerial 6-Layer Silver Galaxy Kamehameha cleanly ahead of palms!
			local rawHands = getLiveMidHands(ctx.UnitModel, curPos + flatFwd * (2.1 * scaleUnit))
			local horizDir, targetDist = computeHorizAimFromLaunch(curPos, ctx.TargetPos, initAimDir, initTargetDist)
			local launchPos = clampForwardLaunch(rawHands, curPos, horizDir, 2.0 * scaleUnit) + horizDir * (1.25 * scaleUnit)
			local safeHorizDist = math.clamp(targetDist, 12, 68)
			local destXZ = curPos + horizDir * safeHorizDist
			local destFloorY = resolveFloor(ctx, destXZ)
			local targetCenter = Vector3.new(destXZ.X, math.min(launchPos.Y - 1.5 * scaleUnit, destFloorY + 1.5 * scaleUnit), destXZ.Z)

			if elapsed >= 2.00 and elapsed <= 3.15 then
				lastBeamTargetCenter = targetCenter
				lastBeamFloorY = destFloorY

				local vec = targetCenter - launchPos
				local beamDir = if vec.Magnitude > 0.05 then vec.Unit else horizDir

				if not didStartBeam then
					didStartBeam = true
					cleanupChargeOrb()

					galaxyBeamHandle = VFXToolkit.SpawnEnergyBeam3Layer(effectFolder, launchPos, targetCenter, {
						CoreRadius = 1.65 * scaleUnit,
						JacketRadius = 3.35 * scaleUnit,
						CoreColor = silverWhite,
						JacketColor = uiCyan,
						HelixColor = divineBlue,
						LightningColor = silverWhite,
						FlowTexture = VFXAssets.Textures.Detail_GokuUI_GalaxyBeamStream,
						SpiralTexture = VFXAssets.Textures.Beam_GalaxyStream,
						LightRange = 30,
						LightBrightness = 1.50,
						RingInterval = 0.11,
						ResolveFloorY = function(p)
							return resolveFloor(ctx, p)
						end,
						WithGroundTrench = true,
						WithImpactGrind = true,
					})
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, launchPos + beamDir * (0.9 * scaleUnit), uiCyan, 1.75 * scaleUnit)

					emitDirectionalSpriteBurst(
						effectFolder,
						launchPos + beamDir * (1.2 * scaleUnit),
						beamDir,
						VFXAssets.Textures.Ptc_ImpactStarBurst,
						12,
						{
							Name = "DivineKameMuzzleBurst",
							Color = ColorSequence.new(silverWhite, uiCyan),
							Size = NumberSequence.new(4.8 * scaleUnit, 0),
							Speed = NumberRange.new(18, 38),
							Lifetime = NumberRange.new(0.18, 0.34),
							SpreadAngle = Vector2.new(36, 36),
							LightEmission = 0.80,
							Orientation = Enum.ParticleOrientation.VelocityParallel,
						}
					)
				end

				if galaxyBeamHandle then
					galaxyBeamHandle:Update(launchPos, targetCenter, elapsed)
				end
			elseif didStartBeam and not didEndBeam then
				cleanupAngledBeam(0.24)
			end

			-- Phase 4 (3.08s): Vast silver-sapphire Ultra Instinct Nebula Detonation
			if elapsed >= 3.08 and not didDetonate then
				didDetonate = true
				local groundPos = Vector3.new(lastBeamTargetCenter.X, lastBeamFloorY, lastBeamTargetCenter.Z)

				VFXToolkit.SpawnSakugaHitFlash(effectFolder, lastBeamTargetCenter, uiCyan, 2.6 * scaleUnit)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(groundPos + Vector3.new(0, 15 * scaleUnit, 0)),
					VFXAssets.Textures.Detail_GokuUI_NebulaNovaBurst,
					34 * scaleUnit,
					34 * scaleUnit,
					{
						Name = "GokuUINebulaNovaBurstCard",
						Color = silverWhite,
						DeepRimColor = divineBlue,
						CrossPlanes = true,
						Brightness = 4.4,
						StartScale = 0.65,
						EndScale = 1.36,
						SpinDegPerSec = 42,
						LifeSec = 1.25,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 20 * scaleUnit,
					PrimaryColor = uiCyan,
					SecondaryColor = divineBlue,
					LifeSec = 1.25,
					RockCount = 10,
					LightningCount = 8,
					PlumeHeight = 38 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, lastBeamTargetCenter, VFXAssets.Textures.Canon_UltraInstinctHeatAura, 8, {
					Name = "DivineNebulaHeatBurst",
					Color = ColorSequence.new(silverWhite, divineBlue),
					Size = NumberSequence.new(4.8 * scaleUnit, 22.0 * scaleUnit),
					Speed = NumberRange.new(8, 28),
					Lifetime = NumberRange.new(0.32, 0.56),
					LightEmission = 0.80,
					Brightness = 3.8,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, lastBeamTargetCenter, VFXAssets.Textures.Ptc_SparkleStar, 26, {
					Name = "DivineNebulaSparkles",
					Color = ColorSequence.new(silverWhite, uiCyan),
					Size = NumberSequence.new(3.2 * scaleUnit, 0),
					Speed = NumberRange.new(14, 44),
					Lifetime = NumberRange.new(0.45, 0.85),
					SpreadAngle = Vector2.new(180, 180),
					Acceleration = Vector3.new(0, 6, 0),
					LightEmission = 0.80,
					Brightness = 3.8,
				})
			end
		end

		local function onTeardown()
			cleanupChargeOrb()
			cleanupAngledBeam(0.10)
			if uiHL and uiHL.Parent then
				uiHL:Destroy()
				uiHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- MODULE EXPORT (ARRAY OF 3 SKILL MODULE SPECS)
-- ============================================================================
local DB_Wave2A: { SkillModuleSpec } = {
	{
		UnitId = "DB_Vegeta",
		Duration = VEGETA_DUR,
		ComputePose = computeVegetaPose,
		PlayVFX = playVegetaVFX,
	},
	{
		UnitId = "DB_Vegeta_Evo",
		Duration = VEGETA_EVO_DUR,
		ComputePose = computeVegetaEvoPose,
		PlayVFX = playVegetaEvoVFX,
	},
	{
		UnitId = "DB_Goku_Evo",
		Duration = GOKU_EVO_DUR,
		ComputePose = computeGokuEvoPose,
		PlayVFX = playGokuEvoVFX,
	},
}

return DB_Wave2A
