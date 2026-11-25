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

local function addOsc(pose: R15SkillPose, jointName: "Waist" | "Neck" | "LeftShoulder" | "RightShoulder", degX: number, degY: number, degZ: number)
	local rot = CFrame.Angles(math.rad(degX), math.rad(degY), math.rad(degZ))
	if jointName == "Waist" then
		pose.Waist *= rot
	elseif jointName == "Neck" then
		pose.Neck *= rot
	elseif jointName == "LeftShoulder" then
		pose.LeftShoulder *= rot
	elseif jointName == "RightShoulder" then
		pose.RightShoulder *= rot
	end
end

-- ============================================================================
-- SHARED LIVE ORIGIN, HORIZONTAL AIM, & VFX FACTORY HELPERS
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
	name: string,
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

-- Helper wrapper keeping clean teardown registration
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
-- 5. DB_GOHAN — ONE-HAND FATHER-SON KAMEHAMEHA (3.10s)
-- ============================================================================
local GOHAN_DUR = 3.10

local GOHAN_CHARGE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.45, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-8, -34, 0),
	Neck = Vector3.new(6, 34, 0),
	LeftShoulder = Vector3.new(-8, 0, -10),
	LeftElbow = Vector3.new(18, 0, 0),
	RightShoulderPos = Vector3.new(-0.04, -0.04, 0.08),
	RightShoulder = Vector3.new(-32, -20, 18),
	RightElbow = Vector3.new(112, 0, 0),
	RightWrist = Vector3.new(18, 68, -16),
	LeftHip = Vector3.new(26, 8, -8),
	LeftKnee = Vector3.new(-38, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-22, -8, 8),
	RightKnee = Vector3.new(-26, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local GOHAN_STEP1_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.50, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-10, -24, 0),
	Neck = Vector3.new(8, 24, 0),
	LeftShoulder = Vector3.new(-8, 0, -10),
	LeftElbow = Vector3.new(18, 0, 0),
	RightShoulderPos = Vector3.new(-0.05, -0.04, 0.08),
	RightShoulder = Vector3.new(-26, -16, 14),
	RightElbow = Vector3.new(116, 0, 0),
	RightWrist = Vector3.new(18, 64, -14),
	LeftHip = Vector3.new(44, 6, -6),
	LeftKnee = Vector3.new(-54, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(-30, -6, 6),
	RightKnee = Vector3.new(-20, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local GOHAN_STEP2_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.52, 0),
	Root = Vector3.new(-12, 0, 0),
	Waist = Vector3.new(-14, -14, 0),
	Neck = Vector3.new(10, 14, 0),
	LeftShoulder = Vector3.new(-8, 0, -10),
	LeftElbow = Vector3.new(18, 0, 0),
	RightShoulderPos = Vector3.new(-0.06, -0.04, 0.06),
	RightShoulder = Vector3.new(-16, -10, 12),
	RightElbow = Vector3.new(118, 0, 0),
	RightWrist = Vector3.new(20, 56, -12),
	LeftHip = Vector3.new(-32, 6, -6),
	LeftKnee = Vector3.new(-24, 0, 0),
	LeftAnkle = Vector3.new(12, 0, 0),
	RightHip = Vector3.new(46, -6, 6),
	RightKnee = Vector3.new(-56, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local GOHAN_FIRE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.44, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-16, 6, 0),
	Neck = Vector3.new(12, -6, 0),
	LeftShoulder = Vector3.new(-8, 0, -10),
	LeftElbow = Vector3.new(18, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, 0, -0.10),
	RightShoulder = Vector3.new(92, 0, 0),
	RightElbow = Vector3.new(6, 0, 0),
	RightWrist = Vector3.new(72, 0, 0),
	LeftHip = Vector3.new(38, 6, -6),
	LeftKnee = Vector3.new(-46, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-30, -8, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local GOHAN_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = GOHAN_CHARGE_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 0.40, Pose = GOHAN_CHARGE_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 0.90, Pose = GOHAN_CHARGE_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 1.22, Pose = GOHAN_STEP1_POSE, HoverY = 0.08, LungeZ = -1.4 },
	{ Time = 1.55, Pose = GOHAN_STEP2_POSE, HoverY = 0.06, LungeZ = -2.8 },
	{ Time = 1.63, Pose = GOHAN_FIRE_POSE, HoverY = 0, LungeZ = -2.3 },
	{ Time = 2.60, Pose = GOHAN_FIRE_POSE, HoverY = 0, LungeZ = -2.0 },
	{ Time = 3.10, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeGohanPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else GOHAN_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(GOHAN_KEYFRAMES, GOHAN_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)
	local breath = math.sin(t * 4.4) * 1.4 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	addOsc(pose, "LeftShoulder", math.sin(t * 3.6) * 1.2 * mask, 0, 0)
	if t >= 0.85 and t <= 1.58 then
		local vib = math.sin(t * 38) * 1.6 * mask
		addOsc(pose, "RightShoulder", vib, 0, vib * 0.4)
	elseif t > 1.58 and t <= 2.62 then
		local recoil = math.sin(t * 46) * 1.5 * mask
		addOsc(pose, "RightShoulder", recoil, 0, 0)
		addOsc(pose, "Waist", -recoil * 0.5, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playGohanVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Gohan_FatherSonKame", GOHAN_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		initRight,
		registerExternal,
		registerEmitter
	)
		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 28)

		local bodyHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(
				ctx.UnitModel,
				Color3.fromHex("#FACC15"),
				0.90,
				Color3.fromHex("#FEF08A"),
				0.22
			)
			bodyHL = hl
			registerExternal(hl)
		end

		-- Father Spirit translucent golden silhouette behind Gohan's right shoulder
		local initFloorY = resolveFloor(ctx, initBasePos)
		local spiritPos = Vector3.new(initBasePos.X, initFloorY + 0.15, initBasePos.Z)
			- initFwd * (2.5 * scaleUnit)
			+ initRight * (1.15 * scaleUnit)
		local spiritAura = createAuraColumn(
			effectFolder,
			"FatherSpiritSilhouette",
			spiritPos,
			7.2 * scaleUnit,
			Color3.fromHex("#FACC15"),
			Color3.fromHex("#FEF08A"),
			3.5 * scaleUnit,
			4.8 * scaleUnit,
			1.75 * scaleUnit,
			2.5 * scaleUnit,
			0.50,
			1.65
		)
		VFXToolkit.SpawnSakugaCard3D(
			effectFolder,
			CFrame.fromMatrix(spiritPos + Vector3.new(0, 5.2 * scaleUnit, 0), initAimDir, Vector3.yAxis),
			VFXAssets.Textures.Detail_Gohan_GokuSpiritSilhouette,
			11.5 * scaleUnit,
			11.5 * scaleUnit,
			{
				Name = "GohanGokuSpiritCard",
				Color = Color3.fromHex("#FACC15"),
				DeepRimColor = Color3.fromRGB(0, 175, 255),
				Brightness = 4.0,
				StartScale = 0.80,
				EndScale = 1.12,
				LifeSec = 2.65,
				StartTransparency = 0.06,
			}
		)
		local spiritHaloPart = VFXToolkit.MakeSafePart(
			effectFolder,
			"FatherSpiritHalo",
			Enum.PartType.Ball,
			Vector3.new(0.25, 0.25, 0.25),
			CFrame.new(spiritPos + Vector3.new(0, 4.1 * scaleUnit, 0)),
			Color3.fromHex("#FACC15"),
			Enum.Material.SmoothPlastic,
			1
		)
		local haloGlowEm = createContinuousEmitter(
			spiritHaloPart,
			"SpiritHaloGlow",
			VFXAssets.Textures.Ptc_SoftGlowOrb,
			ColorSequence.new(Color3.fromHex("#FEF08A"), Color3.fromHex("#FACC15")),
			NumberSequence.new(2.3 * scaleUnit, 4.1 * scaleUnit),
			16,
			NumberRange.new(0.42, 0.68),
			NumberRange.new(0.8, 2.2),
			0.50,
			Vector3.new(0, 3.2, 0),
			Vector2.new(35, 35)
		)
		local spiritStarEm = createContinuousEmitter(
			spiritHaloPart,
			"SpiritSparkleMotes",
			VFXAssets.Textures.Ptc_SparkleStar,
			ColorSequence.new(Color3.fromHex("#FEF9C3"), Color3.fromHex("#FACC15")),
			NumberSequence.new(0.85 * scaleUnit, 0),
			20,
			NumberRange.new(0.45, 0.80),
			NumberRange.new(2.0, 5.5),
			0.58,
			Vector3.new(0, 6.5, 0),
			Vector2.new(45, 45)
		)
		registerEmitter(haloGlowEm)
		registerEmitter(spiritStarEm)

		-- Golden SSJ2 electric sparks & Canon_GohanSSJ2Sparks around Gohan & Father Spirit
		local ssj2Carrier = VFXToolkit.MakeSafePart(
			effectFolder,
			"GohanSSJ2AuraCarrier",
			Enum.PartType.Block,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(initBasePos),
			Color3.fromRGB(255, 200, 20),
			Enum.Material.SmoothPlastic,
			1
		)
		local ssj2SparkEm = createContinuousEmitter(
			ssj2Carrier,
			"SSJ2ElectricSparks",
			VFXAssets.Textures.Canon_GohanSSJ2Sparks,
			ColorSequence.new(Color3.fromRGB(255, 245, 175), Color3.fromRGB(0, 175, 255)),
			NumberSequence.new(2.6 * scaleUnit, 0.45 * scaleUnit),
			28,
			NumberRange.new(0.14, 0.26),
			NumberRange.new(5, 15),
			0.82,
			Vector3.new(0, 4, 0),
			Vector2.new(180, 180),
			4.2
		)
		registerEmitter(ssj2SparkEm)

		local spiritCanonSparks = createContinuousEmitter(
			spiritHaloPart,
			"FatherSpiritSSJ2Sparks",
			VFXAssets.Textures.Canon_GohanSSJ2Sparks,
			ColorSequence.new(Color3.fromRGB(255, 240, 145), Color3.fromRGB(255, 200, 20)),
			NumberSequence.new(2.8 * scaleUnit, 0.4 * scaleUnit),
			18,
			NumberRange.new(0.16, 0.30),
			NumberRange.new(3, 10),
			0.80,
			Vector3.new(0, 5, 0),
			Vector2.new(180, 180),
			4.2
		)
		registerEmitter(spiritCanonSparks)

		-- Right-hand 3-tier cyan-cobalt Ki charge orb (nested Mesh_SwirlSphere, ZERO plain Neon balls!)
		local initChargePos = getLivePartPos(
			ctx.UnitModel,
			"RightHand",
			initBasePos + initRight * (0.9 * scaleUnit) - initFwd * (0.4 * scaleUnit)
		)
		local chargeSwirl = VFXToolkit.SpawnVFXMesh(
			effectFolder,
			"Mesh_SwirlSphere",
			Vector3.new(0.6, 0.6, 0.6) * scaleUnit,
			CFrame.new(initChargePos),
			Color3.fromRGB(0, 55, 215),
			Enum.Material.ForceField,
			0.14
		)
		makeSafeHighlight(chargeSwirl, Color3.fromRGB(0, 175, 255), 0.88, Color3.fromRGB(220, 248, 255), 0.06)
		local chargeCore = VFXToolkit.SpawnVFXMesh(
			effectFolder,
			"Mesh_SwirlSphere",
			Vector3.new(0.35, 0.35, 0.35) * scaleUnit,
			CFrame.new(initChargePos),
			Color3.fromRGB(0, 175, 255),
			Enum.Material.Neon,
			0.14
		)
		local chargeLight = makeSafePointLight(chargeCore, Color3.fromRGB(0, 175, 255), 24, 1.45)
		local plasmaOrbEm = createContinuousEmitter(
			chargeCore,
			"GohanPlasmaOrbEm",
			VFXAssets.Textures.Ptc_PlasmaOrb,
			ColorSequence.new(Color3.fromRGB(220, 248, 255), Color3.fromRGB(0, 175, 255)),
			NumberSequence.new(1.25 * scaleUnit, 0.15 * scaleUnit),
			32,
			NumberRange.new(0.18, 0.32),
			NumberRange.new(2, 6),
			0.80,
			Vector3.zero,
			Vector2.new(180, 180),
			4.0
		)
		registerEmitter(plasmaOrbEm)

		local beamHandle: VFXToolkit.EnergyBeamHandle? = nil
		local didStartBeam = false
		local didEndBeam = false
		local didDetonate = false
		local didFadeSpirit = false
		local nextArcClk = 0.10
		local nextWakeClk = 1.60
		local lastLaunchPos = initChargePos
		local lastHorizDir = initAimDir
		local lastTargetDist = initTargetDist

		local function destroyChargeOrb()
			plasmaOrbEm.Enabled = false
			if chargeSwirl.Parent then
				chargeSwirl:Destroy()
			end
			if chargeCore.Parent then
				chargeCore:Destroy()
			end
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, flatRight, _ = sampleLiveOrigin(ctx)
			local floorY = resolveFloor(ctx, curPos)

			-- Update Father Spirit golden silhouette behind Gohan's right shoulder
			local curSpiritPos = Vector3.new(curPos.X, floorY + 0.15, curPos.Z)
				- flatFwd * (2.5 * scaleUnit)
				+ flatRight * (1.15 * scaleUnit)
			spiritAura:SetBasePosition(curSpiritPos, 7.2 * scaleUnit)
			if spiritHaloPart.Parent then
				spiritHaloPart.CFrame = CFrame.new(curSpiritPos + Vector3.new(0, 4.1 * scaleUnit, 0))
			end
			if ssj2Carrier.Parent then
				ssj2Carrier.CFrame = CFrame.new(curPos)
			end

			if elapsed >= 2.60 and not didFadeSpirit then
				didFadeSpirit = true
				haloGlowEm.Enabled = false
				spiritStarEm.Enabled = false
				spiritCanonSparks.Enabled = false
				ssj2SparkEm.Enabled = false
				spiritAura:FadeOut(0.32)
			end

			if bodyHL and bodyHL.Parent then
				if elapsed >= 2.85 then
					bodyHL:Destroy()
					bodyHL = nil
				elseif elapsed >= 1.58 then
					bodyHL.FillColor = Color3.fromHex("#0EA5E9")
					bodyHL.OutlineColor = Color3.fromHex("#E0F2FE")
					if elapsed > 2.55 then
						local fa = clamp01((elapsed - 2.55) / 0.30)
						bodyHL.FillTransparency = 0.90 + 0.10 * fa
						bodyHL.OutlineTransparency = 0.22 + 0.78 * fa
					end
				end
			end

			-- Periodic SSJ2 golden lightning arcs around Gohan
			if elapsed >= 0.10 and elapsed < 2.55 and elapsed >= nextArcClk then
				nextArcClk = elapsed + 0.11
				local randA = Vector3.new((math.random() - 0.5) * 3.8, (math.random() - 0.2) * 3.8, (math.random() - 0.5) * 3.8) * scaleUnit
				local randB = Vector3.new((math.random() - 0.5) * 4.2, (math.random() - 0.2) * 4.2, (math.random() - 0.5) * 4.2) * scaleUnit
				VFXToolkit.SpawnLightningArcs(effectFolder, curPos + randA, curPos + randB, {
					ArcCount = 2,
					Color = Color3.fromHex("#FACC15"),
					CoreColor = Color3.fromHex("#FEF9C3"),
					Width = 0.75 * scaleUnit,
					Jitter = 1.2 * scaleUnit,
					LifeSec = 0.14,
				})
			end

			-- Phase 1 (0.10-1.64s): One-Hand Charge Orb
			if elapsed < 1.64 then
				local chargePos = getLivePartPos(
					ctx.UnitModel,
					"RightHand",
					curPos + flatRight * (0.95 * scaleUnit) - flatFwd * (0.35 * scaleUnit)
				)
				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.10, 1.58))
				local swirlDia = (0.55 + 2.15 * growA) * scaleUnit
				local coreDia = (0.30 + 1.15 * growA) * scaleUnit
				if chargeSwirl.Parent then
					chargeSwirl.CFrame = CFrame.new(chargePos) * CFrame.Angles(elapsed * 5, elapsed * 8, elapsed * 3)
					chargeSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if chargeCore.Parent then
					chargeCore.CFrame = CFrame.new(chargePos)
					chargeCore.Size = Vector3.new(coreDia, coreDia, coreDia)
					chargeLight.Brightness = clampBrightness(0.75 + 0.65 * growA)
				end
				return
			end

			-- Phase 2 (1.64-2.60s): Colossal 6-Layer One-Hand Father-Son Kamehameha (cleanly in front of palm!)
			local handPos = getLivePartPos(
				ctx.UnitModel,
				"RightHand",
				curPos + flatFwd * (2.2 * scaleUnit) + Vector3.new(0, 0.3 * scaleUnit, 0)
			)
			local horizDir, targetDist = computeHorizAimFromLaunch(handPos, ctx.TargetPos, initAimDir, initTargetDist)
			local launchPos = handPos + horizDir * (1.25 * scaleUnit)
			local beamLen = math.clamp(targetDist + 5, 24, 78)
			local endPos = launchPos + horizDir * beamLen -- strictly level Y = launchPos.Y

			lastLaunchPos = launchPos
			lastHorizDir = horizDir
			lastTargetDist = targetDist

			if elapsed < 2.60 then
				if not didStartBeam then
					didStartBeam = true
					destroyChargeOrb()
					beamHandle = VFXToolkit.SpawnEnergyBeam3Layer(effectFolder, launchPos, endPos, {
						CoreRadius = 1.65 * scaleUnit,
						JacketRadius = 3.25 * scaleUnit,
						CoreColor = Color3.fromRGB(220, 248, 255),
						JacketColor = Color3.fromRGB(0, 175, 255),
						HelixColor = Color3.fromRGB(255, 200, 20),
						LightningColor = Color3.fromRGB(0, 175, 255),
						FlowTexture = VFXAssets.Textures.Beam_KameCorePlasma,
						SpiralTexture = VFXAssets.Textures.Beam_EnergySpiral,
						LightRange = 28,
						LightBrightness = 1.45,
						RingInterval = 0.12,
						ResolveFloorY = function(p)
							return resolveFloor(ctx, p)
						end,
						WithGroundTrench = true,
						WithImpactGrind = true,
					})
					VFXToolkit.SpawnSakugaHitFlash(effectFolder, launchPos + horizDir * 0.6, Color3.fromRGB(0, 175, 255), 1.45 * scaleUnit)
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.lookAt(launchPos + horizDir * (3.2 * scaleUnit), launchPos + horizDir * (14 * scaleUnit)),
						VFXAssets.Textures.Detail_Gohan_OneHandMuzzleBlast,
						12.5 * scaleUnit,
						12.5 * scaleUnit,
						{
							Name = "GohanOneHandMuzzleCard",
							Color = Color3.fromRGB(220, 248, 255),
							DeepRimColor = Color3.fromRGB(0, 175, 255),
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 0.68,
							EndScale = 1.38,
							LifeSec = 0.94,
							StartTransparency = 0.04,
						}
					)
					local slideXZ = launchPos + horizDir * (math.min(beamLen * 0.42, 16 * scaleUnit))
					local slideY = resolveFloor(ctx, slideXZ)
					VFXToolkit.SpawnDecalPlate(
						effectFolder,
						"GohanGroundSlideShockPlate",
						VFXAssets.Textures.Detail_Gohan_GroundSlideShock,
						Vector3.new(slideXZ.X, slideY + 0.07, slideXZ.Z),
						34 * scaleUnit,
						Color3.fromRGB(0, 175, 255),
						0.04,
						1.45,
						math.deg(math.atan2(-horizDir.X, -horizDir.Z))
					)
					VFXToolkit.EmitSpriteBurst(effectFolder, launchPos + horizDir * 1.4, VFXAssets.Textures.Ptc_ImpactStarBurst, 10, {
						Color = ColorSequence.new(Color3.fromRGB(220, 248, 255), Color3.fromRGB(0, 175, 255)),
						Size = NumberSequence.new(4.6 * scaleUnit, 0),
						Speed = NumberRange.new(18, 36),
						Lifetime = NumberRange.new(0.20, 0.36),
						SpreadAngle = Vector2.new(40, 40),
						LightEmission = 0.80,
						Brightness = 4.0,
					})
				end

				if beamHandle then
					beamHandle:Update(launchPos, endPos, elapsed)
				end

				-- Flanking ground dust wake underneath the firing beam
				if elapsed >= nextWakeClk and elapsed < 2.52 then
					nextWakeClk = elapsed + 0.14
					local wakeAlong = math.clamp((elapsed - 1.58) / 0.90, 0.1, 0.9) * math.min(beamLen, 36)
					local wakeXY = launchPos + horizDir * wakeAlong
					local wakeFloor = resolveFloor(ctx, wakeXY)
					VFXToolkit.EmitSpriteBurst(
						effectFolder,
						Vector3.new(wakeXY.X, wakeFloor + 0.35, wakeXY.Z),
						VFXAssets.Textures.Ptc_ShockRingDust,
						6,
						{
							Color = ColorSequence.new(Color3.fromHex("#BAE6FD"), Color3.fromRGB(205, 212, 224)),
							Size = NumberSequence.new(2.2 * scaleUnit, 6.2 * scaleUnit),
							Speed = NumberRange.new(10, 22),
							Lifetime = NumberRange.new(0.28, 0.48),
							SpreadAngle = Vector2.new(80, 35),
							LightEmission = 0.38,
						}
					)
				end
			elseif not didEndBeam then
				didEndBeam = true
				if beamHandle then
					beamHandle:Destroy(0.26)
					beamHandle = nil
				end
			end

			-- Phase 3 (2.55s): Sakuga Father-Son Detonation at target XZ
			if elapsed >= 2.55 and not didDetonate then
				didDetonate = true
				destroyChargeOrb()
				local detDist = math.clamp(lastTargetDist, 14, 72)
				local detXZ = lastLaunchPos + lastHorizDir * detDist
				local detFloorY = resolveFloor(ctx, detXZ)
				local groundPos = Vector3.new(detXZ.X, detFloorY, detXZ.Z)

				VFXToolkit.SpawnSakugaHitFlash(effectFolder, Vector3.new(detXZ.X, lastLaunchPos.Y, detXZ.Z), Color3.fromRGB(0, 175, 255), 2.2 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 16 * scaleUnit,
					PrimaryColor = Color3.fromRGB(0, 175, 255),
					SecondaryColor = Color3.fromRGB(255, 200, 20),
					LifeSec = 1.15,
					RockCount = 9,
					LightningCount = 7,
					PlumeHeight = 28 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(
					effectFolder,
					Vector3.new(detXZ.X, lastLaunchPos.Y, detXZ.Z),
					VFXAssets.Textures.Canon_GohanSSJ2Sparks,
					8,
					{
						Color = ColorSequence.new(Color3.fromRGB(255, 200, 20), Color3.fromRGB(0, 175, 255)),
						Size = NumberSequence.new(7.0 * scaleUnit, 0),
						Speed = NumberRange.new(28, 58),
						Lifetime = NumberRange.new(0.24, 0.44),
						LightEmission = 0.82,
						Brightness = 4.2,
					}
				)
			end
		end

		local function onTeardown()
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
-- 6. DB_GOHAN_EVO — SPECIAL BEAST CANNON (3.50s)
-- ============================================================================
local GOHAN_EVO_DUR = 3.50

local BEAST_AIM_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.35, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(-6, -36, 0),
	Neck = Vector3.new(6, 34, 0),
	LeftShoulder = Vector3.new(-6, 0, -10),
	LeftElbow = Vector3.new(16, 0, 0),
	RightShoulder = Vector3.new(118, -18, -28),
	RightElbow = Vector3.new(128, 0, 0),
	RightWrist = Vector3.new(14, 20, -10),
	LeftHip = Vector3.new(26, 8, -8),
	LeftKnee = Vector3.new(-36, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-22, -8, 8),
	RightKnee = Vector3.new(-24, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local BEAST_COMPRESS_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.58, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-12, -42, 0),
	Neck = Vector3.new(10, 40, 0),
	LeftShoulder = Vector3.new(-12, 0, -14),
	LeftElbow = Vector3.new(24, 0, 0),
	RightShoulder = Vector3.new(120, -20, -30),
	RightElbow = Vector3.new(130, 0, 0),
	RightWrist = Vector3.new(16, 22, -12),
	LeftHip = Vector3.new(36, 8, -8),
	LeftKnee = Vector3.new(-52, 0, 0),
	LeftAnkle = Vector3.new(16, 0, 0),
	RightHip = Vector3.new(-28, -10, 10),
	RightKnee = Vector3.new(-36, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local BEAST_THRUST_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.44, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-14, 8, 0),
	Neck = Vector3.new(10, -8, 0),
	LeftShoulder = Vector3.new(-16, 0, -14),
	LeftElbow = Vector3.new(26, 0, 0),
	RightShoulderPos = Vector3.new(-0.08, 0.04, -0.10),
	RightShoulder = Vector3.new(92, 0, 0),
	RightElbow = Vector3.new(4, 0, 0),
	RightWrist = Vector3.new(0, 0, 0),
	LeftHip = Vector3.new(42, 6, -6),
	LeftKnee = Vector3.new(-48, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-32, -8, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local GOHAN_EVO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = BEAST_AIM_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 0.40, Pose = BEAST_AIM_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 1.10, Pose = BEAST_AIM_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 1.75, Pose = BEAST_COMPRESS_POSE, HoverY = 0, LungeZ = 0.6 },
	{ Time = 1.82, Pose = BEAST_THRUST_POSE, HoverY = 0, LungeZ = -1.4 },
	{ Time = 2.90, Pose = BEAST_THRUST_POSE, HoverY = 0, LungeZ = -1.2 },
	{ Time = 3.50, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeGohanEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else GOHAN_EVO_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(GOHAN_EVO_KEYFRAMES, GOHAN_EVO_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)
	local breath = math.sin(t * 4.2) * 1.2 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	if t >= 1.10 and t <= 1.75 then
		local tremor = math.sin(t * 44) * 1.4 * mask
		addOsc(pose, "RightShoulder", tremor, 0, tremor * 0.5)
		addOsc(pose, "Neck", tremor * 0.4, 0, 0)
	elseif t > 1.85 and t <= 2.92 then
		local beamJit = math.sin(t * 48) * 1.3 * mask
		addOsc(pose, "RightShoulder", beamJit, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playGohanEvoVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Gohan_Evo_SpecialBeastCannon", GOHAN_EVO_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		_initRight,
		registerExternal,
		registerEmitter
	)
		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 30)

		local beastHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(
				ctx.UnitModel,
				Color3.fromHex("#E2E8F0"),
				0.89,
				Color3.fromHex("#F8FAFC"),
				0.18
			)
			beastHL = hl
			registerExternal(hl)
		end

		local initFloorY = resolveFloor(ctx, initBasePos)
		local beastAura = createAuraColumn(
			effectFolder,
			"BeastSilverAura",
			Vector3.new(initBasePos.X, initFloorY + 0.1, initBasePos.Z),
			7.4 * scaleUnit,
			Color3.fromHex("#E2E8F0"),
			Color3.fromHex("#C084FC"),
			3.2 * scaleUnit,
			4.6 * scaleUnit,
			1.6 * scaleUnit,
			2.4 * scaleUnit,
			0.54,
			2.1
		)

		local auraCarrier = VFXToolkit.MakeSafePart(
			effectFolder,
			"BeastSparkCarrier",
			Enum.PartType.Ball,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(initBasePos),
			Color3.fromHex("#DC2626"),
			Enum.Material.SmoothPlastic,
			1
		)
		local crimsonSparkEm = createContinuousEmitter(
			auraCarrier,
			"BeastCrimsonSparks",
			VFXAssets.Textures.Ptc_ElectricArc,
			ColorSequence.new(Color3.fromHex("#FCA5A5"), Color3.fromHex("#DC2626")),
			NumberSequence.new(1.65 * scaleUnit, 0.35 * scaleUnit),
			26,
			NumberRange.new(0.14, 0.26),
			NumberRange.new(6, 15),
			0.65,
			Vector3.new(0, 4, 0)
		)
		registerEmitter(crimsonSparkEm)

		-- Forehead Beast spiral orb (nested Mesh_SwirlSphere, ZERO plain Neon balls!)
		local initHeadPos = getLivePartPos(ctx.UnitModel, "Head", initBasePos + Vector3.new(0, 1.8 * scaleUnit, 0))
		local initForeheadPos = initHeadPos + initFwd * (1.05 * scaleUnit) + Vector3.new(0, 0.15 * scaleUnit, 0)
		local foreheadSwirl = VFXToolkit.SpawnVFXMesh(
			effectFolder,
			"Mesh_SwirlSphere",
			Vector3.new(0.45, 0.45, 0.45) * scaleUnit,
			CFrame.new(initForeheadPos),
			Color3.fromRGB(140, 8, 28),
			Enum.Material.ForceField,
			0.14
		)
		makeSafeHighlight(foreheadSwirl, Color3.fromRGB(245, 25, 95), 0.88, Color3.fromRGB(235, 245, 255), 0.06)
		local foreheadInner = VFXToolkit.SpawnVFXMesh(
			effectFolder,
			"Mesh_SwirlSphere",
			Vector3.new(0.28, 0.28, 0.28) * scaleUnit,
			CFrame.new(initForeheadPos),
			Color3.fromRGB(245, 25, 95),
			Enum.Material.Neon,
			0.14
		)
		local foreheadLight = makeSafePointLight(foreheadInner, Color3.fromRGB(245, 25, 95), 22, 1.45)
		local foreheadOrbEm = createContinuousEmitter(
			foreheadInner,
			"BeastForeheadPlasma",
			VFXAssets.Textures.Detail_GohanBeast_ForeheadSparkCore,
			ColorSequence.new(Color3.fromRGB(235, 245, 255), Color3.fromRGB(245, 25, 95)),
			NumberSequence.new(1.85 * scaleUnit, 0.25 * scaleUnit),
			32,
			NumberRange.new(0.16, 0.28),
			NumberRange.new(2.5, 6.5),
			0.80,
			Vector3.zero,
			Vector2.new(180, 180),
			4.0
		)
		registerEmitter(foreheadOrbEm)
		VFXToolkit.SpawnSakugaCard3D(
			effectFolder,
			CFrame.lookAt(initForeheadPos + initFwd * (0.45 * scaleUnit), initForeheadPos + initFwd * (10 * scaleUnit)),
			VFXAssets.Textures.Detail_GohanBeast_ForeheadSparkCore,
			8.5 * scaleUnit,
			8.5 * scaleUnit,
			{
				Name = "GohanBeastForeheadCoreCard",
				Color = Color3.fromRGB(235, 245, 255),
				DeepRimColor = Color3.fromRGB(245, 25, 95),
				Brightness = 4.2,
				StartScale = 0.55,
				EndScale = 1.25,
				SpinDegPerSec = 115,
				LifeSec = 1.65,
				StartTransparency = 0.04,
			}
		)

		-- 6-Layer Special Beast Cannon Lance (created at 1.83s)
		local beastBeamHandle: VFXToolkit.EnergyBeamHandle? = nil
		local lanceFolder: Folder? = nil
		local sonicCones: { BasePart } = {}

		local didStartLance = false
		local didEndLance = false
		local didFadeLance = false
		local didShatter = false
		local didFadeAura = false
		local nextArcClk = 0.08
		local lastLaunchPos = initForeheadPos
		local lastHorizDir = initAimDir
		local lastTargetDist = initTargetDist

		local function destroyForeheadCharge()
			foreheadOrbEm.Enabled = false
			if foreheadSwirl.Parent then
				foreheadSwirl:Destroy()
			end
			if foreheadInner.Parent then
				foreheadInner:Destroy()
			end
		end

		local function fadeLance()
			if didFadeLance then
				return
			end
			didFadeLance = true
			if beastBeamHandle then
				beastBeamHandle:Destroy(0.24)
				beastBeamHandle = nil
			end
			local ti = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			for _, cone in ipairs(sonicCones) do
				if cone.Parent then
					TweenService:Create(cone, ti, {
						Size = Vector3.new(0.2, 0.2, 0.2),
						Transparency = 1,
					}):Play()
				end
			end
			if lanceFolder and lanceFolder.Parent then
				Debris:AddItem(lanceFolder, 0.30)
			end
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, _flatRight, _ = sampleLiveOrigin(ctx)
			local floorY = resolveFloor(ctx, curPos)

			beastAura:SetBasePosition(Vector3.new(curPos.X, floorY + 0.1, curPos.Z), 7.4 * scaleUnit)
			if auraCarrier.Parent then
				auraCarrier.CFrame = CFrame.new(curPos)
			end

			if elapsed >= 2.95 and not didFadeAura then
				didFadeAura = true
				crimsonSparkEm.Enabled = false
				beastAura:FadeOut(0.32)
			end

			if beastHL and beastHL.Parent then
				if elapsed >= 3.15 then
					beastHL:Destroy()
					beastHL = nil
				elseif elapsed > 2.85 then
					local fa = clamp01((elapsed - 2.85) / 0.30)
					beastHL.FillTransparency = 0.89 + 0.11 * fa
					beastHL.OutlineTransparency = 0.18 + 0.82 * fa
				end
			end

			if elapsed >= 0.08 and elapsed < 2.85 and elapsed >= nextArcClk then
				nextArcClk = elapsed + 0.10
				local rA = Vector3.new((math.random() - 0.5) * 4.0, (math.random() - 0.2) * 4.2, (math.random() - 0.5) * 4.0) * scaleUnit
				local rB = Vector3.new((math.random() - 0.5) * 4.4, (math.random() - 0.2) * 4.4, (math.random() - 0.5) * 4.4) * scaleUnit
				VFXToolkit.SpawnLightningArcs(effectFolder, curPos + rA, curPos + rB, {
					ArcCount = 2,
					Color = Color3.fromHex("#DC2626"),
					CoreColor = Color3.fromHex("#FECACA"),
					Width = 0.85 * scaleUnit,
					Jitter = 1.35 * scaleUnit,
					LifeSec = 0.14,
				})
			end

			-- Phase 1 (0.08-1.83s): Forehead violet-crimson spiral orb
			if elapsed < 1.83 then
				local headPos = getLivePartPos(ctx.UnitModel, "Head", curPos + Vector3.new(0, 1.8 * scaleUnit, 0))
				local fhPos = headPos + flatFwd * (0.95 * scaleUnit) + Vector3.new(0, 0.15 * scaleUnit, 0)
				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.08, 1.78))
				local swirlDia = (0.45 + 1.50 * growA) * scaleUnit
				local innerDia = (0.28 + 0.78 * growA) * scaleUnit
				if foreheadSwirl.Parent then
					foreheadSwirl.CFrame = CFrame.new(fhPos) * CFrame.Angles(elapsed * 7, elapsed * 11, elapsed * 5)
					foreheadSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if foreheadInner.Parent then
					foreheadInner.CFrame = CFrame.new(fhPos)
					foreheadInner.Size = Vector3.new(innerDia, innerDia, innerDia)
					foreheadLight.Brightness = clampBrightness(0.75 + 0.65 * growA)
				end
				return
			end

			-- Phase 2 (1.83-2.95s): 6-Layer Piercing Special Beast Cannon Lance (Canon_BeastSpiralDrill FlowTexture!)
			local handPos = getLivePartPos(
				ctx.UnitModel,
				"RightHand",
				curPos + flatFwd * (2.2 * scaleUnit) + Vector3.new(0, 0.45 * scaleUnit, 0)
			)
			local horizDir, targetDist = computeHorizAimFromLaunch(handPos, ctx.TargetPos, initAimDir, initTargetDist)
			local launchPos = handPos + horizDir * (1.25 * scaleUnit)
			local beamLen = math.clamp(targetDist + 6, 26, 82)
			local endPos = launchPos + horizDir * beamLen -- strictly Y = 0 level

			lastLaunchPos = launchPos
			lastHorizDir = horizDir
			lastTargetDist = targetDist

			if elapsed < 2.95 then
				if not didStartLance then
					didStartLance = true
					destroyForeheadCharge()

					local lf = Instance.new("Folder")
					lf.Name = "SpecialBeastCannonLance"
					lf.Parent = effectFolder
					lanceFolder = lf

					beastBeamHandle = VFXToolkit.SpawnEnergyBeam3Layer(lf, launchPos, endPos, {
						CoreRadius = 1.35 * scaleUnit,
						JacketRadius = 2.65 * scaleUnit,
						CoreColor = Color3.fromRGB(235, 245, 255),
						JacketColor = Color3.fromRGB(245, 25, 95),
						HelixColor = Color3.fromRGB(255, 45, 75),
						LightningColor = Color3.fromRGB(245, 25, 95),
						FlowTexture = VFXAssets.Textures.Canon_BeastSpiralDrill,
						SpiralTexture = VFXAssets.Textures.Beam_EnergySpiral,
						LightRange = 28,
						LightBrightness = 1.50,
						RingInterval = 0.11,
						ResolveFloorY = function(p)
							return resolveFloor(ctx, p)
						end,
						WithGroundTrench = true,
						WithImpactGrind = true,
					})

					-- 5 Mesh_WindCone sonic rings along lance
					local coneFracs = { 0.08, 0.26, 0.46, 0.66, 0.86 }
					for idx, frac in ipairs(coneFracs) do
						local coneDia = (4.8 - idx * 0.35) * scaleUnit
						local conePos = launchPos + horizDir * (beamLen * frac)
						local cone = VFXToolkit.SpawnVFXMesh(
							lf,
							"Mesh_WindCone",
							Vector3.new(coneDia, coneDia, 2.8 * scaleUnit),
							CFrame.lookAt(conePos, conePos + horizDir),
							if idx % 2 == 1 then Color3.fromRGB(235, 245, 255) else Color3.fromRGB(245, 25, 95),
							Enum.Material.ForceField,
							0.14
						)
						table.insert(sonicCones, cone)
					end

					VFXToolkit.SpawnSakugaHitFlash(lf, launchPos + horizDir * 0.8, Color3.fromRGB(245, 25, 95), 1.5 * scaleUnit)
					VFXToolkit.SpawnSakugaCard3D(
						lf,
						CFrame.lookAt(launchPos + horizDir * (4.5 * scaleUnit), launchPos + horizDir * (20 * scaleUnit)),
						VFXAssets.Textures.Detail_GohanBeast_SonicConeRings,
						15 * scaleUnit,
						15 * scaleUnit,
						{
							Name = "GohanBeastSonicConesCard",
							Color = Color3.fromRGB(245, 25, 95),
							DeepRimColor = Color3.fromRGB(235, 245, 255),
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 0.72,
							EndScale = 1.28,
							TravelOffset = horizDir * (beamLen * 0.52),
							LifeSec = 1.05,
							StartTransparency = 0.04,
						}
					)
				end

				if beastBeamHandle then
					beastBeamHandle:Update(launchPos, endPos, elapsed)
				end

				local coneFracs = { 0.08, 0.26, 0.46, 0.66, 0.86 }
				for idx, cone in ipairs(sonicCones) do
					if cone.Parent then
						local frac = coneFracs[idx] or 0.5
						local cPos = launchPos + horizDir * (beamLen * frac)
						local cDia = (4.8 - idx * 0.35) * scaleUnit * (1 + math.sin(elapsed * 26 + idx) * 0.12)
						cone.CFrame = CFrame.lookAt(cPos, cPos + horizDir) * CFrame.Angles(0, 0, elapsed * 6.5 + idx)
						cone.Size = Vector3.new(cDia, cDia, 2.8 * scaleUnit)
					end
				end
			elseif not didEndLance then
				didEndLance = true
				fadeLance()
			end

			-- Phase 3 (2.85s): FX_SpaceShatter + SakugaHitFlash + PlumeHeight=36 AnimeDetonation
			if elapsed >= 2.85 and not didShatter then
				didShatter = true
				destroyForeheadCharge()
				local detDist = math.clamp(lastTargetDist, 14, 76)
				local detXZ = lastLaunchPos + lastHorizDir * detDist
				local detFloorY = resolveFloor(ctx, detXZ)
				local groundPos = Vector3.new(detXZ.X, detFloorY, detXZ.Z)

				VFXToolkit.SpawnSakugaHitFlash(effectFolder, Vector3.new(detXZ.X, lastLaunchPos.Y, detXZ.Z), Color3.fromRGB(245, 25, 95), 2.5 * scaleUnit)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(groundPos + Vector3.new(0, 16 * scaleUnit, 0)),
					VFXAssets.Textures.Detail_GohanBeast_CrimsonSkyPillar,
					24 * scaleUnit,
					38 * scaleUnit,
					{
						Name = "GohanBeastCrimsonSkyPillarCard",
						Color = Color3.fromRGB(245, 25, 95),
						DeepRimColor = Color3.fromRGB(235, 245, 255),
						CrossPlanes = true,
						Brightness = 4.4,
						StartScale = 0.65,
						EndScale = 1.32,
						SpinDegPerSec = 32,
						LifeSec = 1.25,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 17.5 * scaleUnit,
					PrimaryColor = Color3.fromRGB(245, 25, 95),
					SecondaryColor = Color3.fromRGB(235, 245, 255),
					LifeSec = 1.20,
					RockCount = 10,
					LightningCount = 8,
					PlumeHeight = 36 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(
					effectFolder,
					Vector3.new(detXZ.X, lastLaunchPos.Y, detXZ.Z),
					VFXAssets.Textures.FX_SpaceShatter,
					10,
					{
						Color = ColorSequence.new(Color3.fromRGB(235, 245, 255), Color3.fromRGB(245, 25, 95)),
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0.0, 3.2 * scaleUnit),
							NumberSequenceKeypoint.new(0.45, 14.5 * scaleUnit),
							NumberSequenceKeypoint.new(1.0, 20.0 * scaleUnit),
						}),
						Speed = NumberRange.new(8, 22),
						Lifetime = NumberRange.new(0.35, 0.62),
						LightEmission = 0.80,
						Brightness = 4.0,
					}
				)
			end
		end

		local function onTeardown()
			fadeLance()
			if beastHL and beastHL.Parent then
				beastHL:Destroy()
				beastHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- 7. DB_TRUNKS — BURNING ATTACK (3.00s)
-- ============================================================================
local TRUNKS_DUR = 3.00

local TRUNKS_HOP_PEAK_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.15, 0),
	Root = Vector3.new(-8, 0, 0),
	Waist = Vector3.new(-10, 0, 0),
	Neck = Vector3.new(10, 0, 0),
	LeftShoulder = Vector3.new(34, 0, -24),
	LeftElbow = Vector3.new(58, 0, 0),
	RightShoulder = Vector3.new(34, 0, 24),
	RightElbow = Vector3.new(58, 0, 0),
	LeftHip = Vector3.new(36, 4, -6),
	LeftKnee = Vector3.new(-60, 0, 0),
	RightHip = Vector3.new(30, -4, 6),
	RightKnee = Vector3.new(-54, 0, 0),
})

local TRUNKS_WEAVE_L_OVER_R = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.34, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-6, 16, 0),
	Neck = Vector3.new(6, -14, 0),
	LeftShoulder = Vector3.new(68, 26, 34),
	LeftElbow = Vector3.new(95, 0, 0),
	LeftWrist = Vector3.new(12, 18, 0),
	RightShoulder = Vector3.new(48, -24, -32),
	RightElbow = Vector3.new(98, 0, 0),
	RightWrist = Vector3.new(12, -18, 0),
	LeftHip = Vector3.new(26, 6, -8),
	LeftKnee = Vector3.new(-34, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-20, -6, 8),
	RightKnee = Vector3.new(-26, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local TRUNKS_WEAVE_R_OVER_L = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.36, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-6, -18, 0),
	Neck = Vector3.new(6, 16, 0),
	LeftShoulder = Vector3.new(46, 22, 30),
	LeftElbow = Vector3.new(100, 0, 0),
	LeftWrist = Vector3.new(12, 18, 0),
	RightShoulder = Vector3.new(72, -28, -36),
	RightElbow = Vector3.new(96, 0, 0),
	RightWrist = Vector3.new(12, -18, 0),
	LeftHip = Vector3.new(24, 6, -8),
	LeftKnee = Vector3.new(-32, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-22, -6, 8),
	RightKnee = Vector3.new(-28, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local TRUNKS_WEAVE_FLARE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.30, 0),
	Root = Vector3.new(4, 0, 0),
	Waist = Vector3.new(8, 0, 0),
	Neck = Vector3.new(-6, 0, 0),
	LeftShoulder = Vector3.new(52, -32, -56),
	LeftElbow = Vector3.new(42, 0, 0),
	LeftWrist = Vector3.new(0, -16, 0),
	RightShoulder = Vector3.new(52, 32, 56),
	RightElbow = Vector3.new(42, 0, 0),
	RightWrist = Vector3.new(0, 16, 0),
	LeftHip = Vector3.new(24, 8, -10),
	LeftKnee = Vector3.new(-30, 0, 0),
	LeftAnkle = Vector3.new(8, 0, 0),
	RightHip = Vector3.new(-18, -8, 10),
	RightKnee = Vector3.new(-24, 0, 0),
	RightAnkle = Vector3.new(8, 0, 0),
})

local TRUNKS_DIAMOND_FRAME = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.38, 0),
	Root = Vector3.new(-6, 0, 0),
	Waist = Vector3.new(-10, 0, 0),
	Neck = Vector3.new(8, 0, 0),
	LeftShoulderPos = Vector3.new(0.14, 0, -0.08),
	LeftShoulder = Vector3.new(88, 16, 22),
	LeftElbow = Vector3.new(46, 0, 0),
	LeftWrist = Vector3.new(-18, 24, 22),
	RightShoulderPos = Vector3.new(-0.14, 0, -0.08),
	RightShoulder = Vector3.new(88, -16, -22),
	RightElbow = Vector3.new(46, 0, 0),
	RightWrist = Vector3.new(-18, -24, -22),
	LeftHip = Vector3.new(30, 6, -8),
	LeftKnee = Vector3.new(-38, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-22, -6, 8),
	RightKnee = Vector3.new(-28, 0, 0),
	RightAnkle = Vector3.new(10, 0, 0),
})

local TRUNKS_THRUST_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.44, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-14, 0, 0),
	Neck = Vector3.new(12, 0, 0),
	LeftShoulderPos = Vector3.new(0.10, 0, -0.10),
	LeftShoulder = Vector3.new(92, 6, 6),
	LeftElbow = Vector3.new(6, 0, 0),
	LeftWrist = Vector3.new(74, -14, 10),
	RightShoulderPos = Vector3.new(-0.10, 0, -0.10),
	RightShoulder = Vector3.new(92, -6, -6),
	RightElbow = Vector3.new(6, 0, 0),
	RightWrist = Vector3.new(74, 14, -10),
	LeftHip = Vector3.new(40, 6, -8),
	LeftKnee = Vector3.new(-46, 0, 0),
	LeftAnkle = Vector3.new(10, 0, 0),
	RightHip = Vector3.new(-30, -8, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(12, 0, 0),
})

local TRUNKS_GUARD_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.22, 0),
	Root = Vector3.new(-4, 0, 0),
	Waist = Vector3.new(-6, 18, 0),
	Neck = Vector3.new(4, -18, 0),
	LeftShoulder = Vector3.new(42, 14, -16),
	LeftElbow = Vector3.new(62, 0, 0),
	RightShoulder = Vector3.new(-18, -12, 20),
	RightElbow = Vector3.new(44, 0, 0),
	LeftHip = Vector3.new(20, 6, -6),
	LeftKnee = Vector3.new(-26, 0, 0),
	RightHip = Vector3.new(-16, -6, 6),
	RightKnee = Vector3.new(-20, 0, 0),
})

local TRUNKS_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	{ Time = 0.18, Pose = TRUNKS_HOP_PEAK_POSE, HoverY = 1.45, LungeZ = 1.4 },
	{ Time = 0.32, Pose = TRUNKS_WEAVE_L_OVER_R, HoverY = 0, LungeZ = 2.4 },
	{ Time = 0.54, Pose = TRUNKS_WEAVE_R_OVER_L, HoverY = 0, LungeZ = 2.4 },
	{ Time = 0.77, Pose = TRUNKS_WEAVE_FLARE, HoverY = 0, LungeZ = 2.4 },
	{ Time = 1.00, Pose = TRUNKS_WEAVE_L_OVER_R, HoverY = 0, LungeZ = 2.4 },
	{ Time = 1.22, Pose = TRUNKS_DIAMOND_FRAME, HoverY = 0, LungeZ = 2.4 },
	{ Time = 1.60, Pose = TRUNKS_DIAMOND_FRAME, HoverY = 0, LungeZ = 2.4 },
	{ Time = 1.74, Pose = TRUNKS_THRUST_POSE, HoverY = 0, LungeZ = 1.2 },
	{ Time = 2.42, Pose = TRUNKS_THRUST_POSE, HoverY = 0, LungeZ = 1.2 },
	{ Time = 2.68, Pose = TRUNKS_GUARD_POSE, HoverY = 0, LungeZ = 0.6 },
	{ Time = 3.00, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeTrunksPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else TRUNKS_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(TRUNKS_KEYFRAMES, TRUNKS_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)
	local breath = math.sin(t * 5.2) * 1.3 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	if t >= 1.22 and t <= 1.62 then
		local chargeVib = math.sin(t * 40) * 1.4 * mask
		addOsc(pose, "LeftShoulder", chargeVib, 0, 0)
		addOsc(pose, "RightShoulder", chargeVib, 0, 0)
	elseif t > 1.62 and t <= 2.42 then
		local recoil = math.sin(t * 42) * 1.2 * mask
		addOsc(pose, "LeftShoulder", recoil, 0, 0)
		addOsc(pose, "RightShoulder", recoil, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playTrunksVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Trunks_BurningAttack", TRUNKS_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		_initRight,
		_registerExternal,
		registerEmitter
	)
		local initAimDir, initTargetDist = resolveInitHorizAim(ctx, initBasePos, initFwd, 24)

		-- Solar core inside diamond hands (1.25-1.62s) — nested Mesh_SwirlSphere, ZERO plain Neon balls!
		local solarCoreSwirl: BasePart? = nil
		local solarCoreInner: BasePart? = nil
		local solarCoreLight: PointLight? = nil
		local solarSparkEm: ParticleEmitter? = nil

		-- Launched 7-stud fiery sun projectile (1.62-2.22s)
		local projSwirl: BasePart? = nil
		local projInner: BasePart? = nil
		local projTrailAnchor: Part? = nil
		local projFlameBeams: { Beam } = {}
		local projFireEm: ParticleEmitter? = nil
		local projSparkEm: ParticleEmitter? = nil

		local nextRippleIdx = 1
		local rippleTimes = { 0.42, 0.64, 0.86, 1.08 }

		local didStartDiamond = false
		local didLaunchProj = false
		local didDetonate = false

		local launchOrigin = initBasePos + initFwd * (1.8 * scaleUnit)
		local launchHorizDir = initAimDir
		local launchEndPos = launchOrigin + initAimDir * 24

		local function destroySolarCharge()
			if solarSparkEm and solarSparkEm.Parent then
				solarSparkEm.Enabled = false
			end
			if solarCoreSwirl and solarCoreSwirl.Parent then
				solarCoreSwirl:Destroy()
			end
			if solarCoreInner and solarCoreInner.Parent then
				solarCoreInner:Destroy()
			end
			solarCoreSwirl = nil
			solarCoreInner = nil
		end

		local function destroyProjectile()
			if projFireEm and projFireEm.Parent then
				projFireEm.Enabled = false
			end
			if projSparkEm and projSparkEm.Parent then
				projSparkEm.Enabled = false
			end
			for _, bm in ipairs(projFlameBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			if projSwirl and projSwirl.Parent then
				projSwirl:Destroy()
			end
			if projInner and projInner.Parent then
				projInner:Destroy()
			end
			if projTrailAnchor and projTrailAnchor.Parent then
				projTrailAnchor:Destroy()
			end
			projSwirl = nil
			projInner = nil
			projTrailAnchor = nil
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, flatFwd, _flatRight, _ = sampleLiveOrigin(ctx)
			local handMid = getLiveMidHands(ctx.UnitModel, curPos + flatFwd * (1.8 * scaleUnit) + Vector3.new(0, 0.4 * scaleUnit, 0))

			-- 0.35-1.25s: Golden heat ripples on hand-weave beats
			if nextRippleIdx <= #rippleTimes and elapsed >= rippleTimes[nextRippleIdx] then
				nextRippleIdx += 1
				local ringCF = CFrame.lookAt(handMid, handMid + flatFwd) * CFrame.Angles(math.rad(90), 0, 0)
				VFXToolkit.SpawnVFXMesh(
					effectFolder,
					"Mesh_ShockRing",
					Vector3.new(2.0 * scaleUnit, 0.25, 2.0 * scaleUnit),
					ringCF,
					Color3.fromHex("#F59E0B"),
					Enum.Material.Neon,
					0.30,
					0.24,
					{
						Size = Vector3.new(6.8 * scaleUnit, 0.14, 6.8 * scaleUnit),
						Transparency = 1,
					}
				)
				VFXToolkit.EmitSpriteBurst(effectFolder, handMid, VFXAssets.Textures.Ptc_SparkStreak, 8, {
					Color = ColorSequence.new(Color3.fromHex("#FEF08A"), Color3.fromHex("#F59E0B")),
					Size = NumberSequence.new(1.1 * scaleUnit, 0),
					Speed = NumberRange.new(10, 22),
					Lifetime = NumberRange.new(0.16, 0.28),
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					LightEmission = 0.62,
				})
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.lookAt(handMid, handMid + flatFwd),
					VFXAssets.Textures.Detail_Trunks_HandSealFlashRing,
					7.5 * scaleUnit,
					7.5 * scaleUnit,
					{
						Name = "TrunksHandSealFlash_" .. tostring(nextRippleIdx),
						Color = Color3.fromHex("#FEF08A"),
						DeepRimColor = Color3.fromHex("#F59E0B"),
						Brightness = 4.2,
						StartScale = 0.60,
						EndScale = 1.35,
						SpinDegPerSec = 110,
						LifeSec = 0.42,
						StartTransparency = 0.04,
					}
				)
			end

			-- 1.25-1.62s: Dense solar core + Canon_TrunksBurningFlare inside diamond hands
			if elapsed >= 1.25 and elapsed < 1.62 then
				if not didStartDiamond then
					didStartDiamond = true
					solarCoreSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.5, 0.5, 0.5) * scaleUnit,
						CFrame.new(handMid),
						Color3.fromRGB(155, 28, 4),
						Enum.Material.ForceField,
						0.14
					)
					solarCoreInner = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(0.3, 0.3, 0.3) * scaleUnit,
						CFrame.new(handMid),
						Color3.fromRGB(255, 115, 10),
						Enum.Material.Neon,
						0.14
					)
					if solarCoreInner then
						solarCoreLight = makeSafePointLight(solarCoreInner, Color3.fromRGB(255, 115, 10), 20, 1.45)
						local em = createContinuousEmitter(
							solarCoreInner,
							"TrunksChargeSparks",
							VFXAssets.Textures.Canon_TrunksBurningFlare,
							ColorSequence.new(Color3.fromRGB(255, 240, 145), Color3.fromRGB(255, 115, 10)),
							NumberSequence.new(1.55 * scaleUnit, 0),
							28,
							NumberRange.new(0.14, 0.24),
							NumberRange.new(4, 10),
							0.80,
							Vector3.zero,
							Vector2.new(180, 180),
							4.0
						)
						solarSparkEm = em
						registerEmitter(em)
					end
				end

				local growA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.25, 1.60))
				local swirlDia = (0.55 + 2.25 * growA) * scaleUnit
				local innerDia = (0.30 + 1.25 * growA) * scaleUnit
				if solarCoreSwirl and solarCoreSwirl.Parent then
					solarCoreSwirl.CFrame = CFrame.new(handMid) * CFrame.Angles(elapsed * 8, elapsed * 10, elapsed * 6)
					solarCoreSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				end
				if solarCoreInner and solarCoreInner.Parent then
					solarCoreInner.CFrame = CFrame.new(handMid) * CFrame.Angles(-elapsed * 10, elapsed * 8, 0)
					solarCoreInner.Size = Vector3.new(innerDia, innerDia, innerDia)
					if solarCoreLight then
						solarCoreLight.Brightness = clampBrightness(0.8 + 0.65 * growA)
					end
				end
				return
			end

			-- 1.62-2.22s: Launch 7-stud fiery orange-gold Canon_TrunksBurningFlare sun strictly horizontally (Y = 0)
			if elapsed >= 1.62 and elapsed < 2.22 then
				if not didLaunchProj then
					didLaunchProj = true
					destroySolarCharge()

					local horizDir, targetDist = computeHorizAimFromLaunch(handMid, ctx.TargetPos, initAimDir, initTargetDist)
					local travelDist = math.clamp(targetDist, 14, 52)
					launchOrigin = handMid + horizDir * (0.95 * scaleUnit)
					launchHorizDir = horizDir
					launchEndPos = launchOrigin + horizDir * travelDist

					local sunDia = 7.0 * scaleUnit
					projSwirl = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(sunDia, sunDia, sunDia),
						CFrame.new(launchOrigin),
						Color3.fromRGB(155, 28, 4),
						Enum.Material.ForceField,
						0.14
					)
					makeSafeHighlight(projSwirl :: Instance, Color3.fromRGB(255, 115, 10), 0.88, Color3.fromRGB(255, 240, 145), 0.06)
					local pIn = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_SwirlSphere",
						Vector3.new(sunDia * 0.56, sunDia * 0.56, sunDia * 0.56),
						CFrame.new(launchOrigin),
						Color3.fromRGB(255, 115, 10),
						Enum.Material.Neon,
						0.14
					)
					projInner = pIn
					makeSafePointLight(pIn, Color3.fromRGB(255, 115, 10), 28, 1.48)

					local tAnchor = VFXToolkit.MakeSafePart(
						effectFolder,
						"BurningAttackTrailAnchor",
						Enum.PartType.Block,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.lookAt(launchOrigin - horizDir * (9 * scaleUnit), launchOrigin),
						Color3.fromRGB(255, 115, 10),
						Enum.Material.SmoothPlastic,
						1
					)
					projTrailAnchor = tAnchor

					local attHeadA = Instance.new("Attachment")
					attHeadA.Parent = pIn
					local attTailA = Instance.new("Attachment")
					attTailA.Parent = tAnchor
					local attHeadB = Instance.new("Attachment")
					attHeadB.CFrame = CFrame.Angles(0, 0, math.pi * 0.5)
					attHeadB.Parent = pIn
					local attTailB = Instance.new("Attachment")
					attTailB.CFrame = CFrame.Angles(0, 0, math.pi * 0.5)
					attTailB.Parent = tAnchor

					for idx, pair in ipairs({ { attTailA, attHeadA }, { attTailB, attHeadB } }) do
						local fb = Instance.new("Beam")
						fb.Name = "BurningFlameTrail_" .. tostring(idx)
						fb.Attachment0 = pair[1]
						fb.Attachment1 = pair[2]
						fb.Texture = VFXAssets.Textures.Detail_Trunks_SolarHeatTrail
						fb.TextureMode = Enum.TextureMode.Wrap
						fb.TextureLength = 8 * scaleUnit
						fb.TextureSpeed = 4.8
						fb.Width0 = 3.2 * scaleUnit
						fb.Width1 = 7.4 * scaleUnit
						fb.Segments = 8
						fb.LightEmission = 0.80
						fb.Brightness = 4.2
						fb.LightInfluence = 0
						fb.Color = ColorSequence.new(Color3.fromRGB(255, 115, 10), Color3.fromRGB(255, 240, 145))
						fb.Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.85),
							NumberSequenceKeypoint.new(0.4, 0.16),
							NumberSequenceKeypoint.new(1, 0.08),
						})
						fb.Parent = pIn
						table.insert(projFlameBeams, fb)
					end

					local fEm = createContinuousEmitter(
						pIn,
						"BurningFireTongues",
						VFXAssets.Textures.Canon_TrunksBurningFlare,
						ColorSequence.new(Color3.fromRGB(255, 240, 145), Color3.fromRGB(255, 115, 10)),
						NumberSequence.new(5.2 * scaleUnit, 0.6 * scaleUnit),
						32,
						NumberRange.new(0.20, 0.36),
						NumberRange.new(6, 16),
						0.80,
						Vector3.zero,
						Vector2.new(180, 180),
						4.0
					)
					local sEm = createContinuousEmitter(
						pIn,
						"BurningEmberStreaks",
						VFXAssets.Textures.Ptc_AnimeFireTongue,
						ColorSequence.new(Color3.fromRGB(255, 240, 145), Color3.fromRGB(155, 28, 4)),
						NumberSequence.new(2.4 * scaleUnit, 0),
						34,
						NumberRange.new(0.22, 0.42),
						NumberRange.new(12, 28),
						0.80,
						Vector3.zero,
						Vector2.new(180, 180),
						4.0
					)
					projFireEm = fEm
					projSparkEm = sEm
					registerEmitter(fEm)
					registerEmitter(sEm)

					local muzRingCF = CFrame.lookAt(launchOrigin, launchOrigin + horizDir) * CFrame.Angles(math.rad(90), 0, 0)
					VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_ShockRing",
						Vector3.new(4.5 * scaleUnit, 0.35, 4.5 * scaleUnit),
						muzRingCF,
						Color3.fromRGB(255, 115, 10),
						Enum.Material.Neon,
						0.16,
						0.25,
						{
							Size = Vector3.new(12 * scaleUnit, 0.18, 12 * scaleUnit),
							Transparency = 1,
						}
					)
				end

				local alpha = clamp01((elapsed - 1.62) / 0.60)
				local curProjPos = launchOrigin:Lerp(launchEndPos, alpha)
				if projSwirl and projSwirl.Parent then
					projSwirl.CFrame = CFrame.new(curProjPos) * CFrame.Angles(elapsed * 9, elapsed * 13, elapsed * 7)
				end
				if projInner and projInner.Parent then
					projInner.CFrame = CFrame.lookAt(curProjPos, curProjPos + launchHorizDir)
				end
				if projTrailAnchor and projTrailAnchor.Parent then
					local tailLen = math.min(9.5 * scaleUnit, math.max(1.5, (curProjPos - launchOrigin).Magnitude))
					projTrailAnchor.CFrame = CFrame.lookAt(curProjPos - launchHorizDir * tailLen, curProjPos)
				end
				return
			end

			-- 2.22-2.95s: Burning Attack Solar Sakuga Detonation
			if elapsed >= 2.22 and not didDetonate then
				didDetonate = true
				destroySolarCharge()
				destroyProjectile()

				local detFloorY = resolveFloor(ctx, launchEndPos)
				local groundPos = Vector3.new(launchEndPos.X, detFloorY, launchEndPos.Z)

				VFXToolkit.SpawnSakugaHitFlash(effectFolder, Vector3.new(launchEndPos.X, launchOrigin.Y, launchEndPos.Z), Color3.fromRGB(255, 115, 10), 2.2 * scaleUnit)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(groundPos + Vector3.new(0, 12 * scaleUnit, 0)),
					VFXAssets.Textures.Detail_Trunks_FireDomeCinders,
					26 * scaleUnit,
					24 * scaleUnit,
					{
						Name = "TrunksFireDomeCindersCard",
						Color = Color3.fromRGB(255, 115, 10),
						DeepRimColor = Color3.fromRGB(255, 240, 145),
						CrossPlanes = true,
						Brightness = 4.2,
						StartScale = 0.65,
						EndScale = 1.32,
						SpinDegPerSec = 38,
						LifeSec = 1.15,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundPos, {
					Radius = 15.5 * scaleUnit,
					PrimaryColor = Color3.fromRGB(255, 115, 10),
					SecondaryColor = Color3.fromRGB(255, 240, 145),
					LifeSec = 1.25,
					RockCount = 9,
					LightningCount = 7,
					PlumeHeight = 28 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, Vector3.new(launchEndPos.X, launchOrigin.Y, launchEndPos.Z), VFXAssets.Textures.Canon_TrunksBurningFlare, 4, {
					Name = "BurningFlareSolarBurst",
					Color = ColorSequence.new(Color3.fromRGB(255, 240, 145), Color3.fromRGB(255, 115, 10)),
					Size = NumberSequence.new(4.5 * scaleUnit, 22.0 * scaleUnit),
					Speed = NumberRange.new(4, 16),
					Lifetime = NumberRange.new(0.28, 0.44),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
			end
		end

		local function onTeardown()
			destroySolarCharge()
			destroyProjectile()
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- 8. DB_TRUNKS_EVO — SWORD OF HOPE (3.50s)
-- ============================================================================
local TRUNKS_EVO_DUR = 3.50

local SOH_GATHER_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.25, 0),
	Root = Vector3.new(2, 0, 0),
	Waist = Vector3.new(6, 0, 0),
	Neck = Vector3.new(22, 0, 0),
	LeftShoulderPos = Vector3.new(0.14, 0.06, -0.04),
	LeftShoulder = Vector3.new(162, -10, 14),
	LeftElbow = Vector3.new(16, 0, 0),
	LeftWrist = Vector3.new(-12, 0, 12),
	RightShoulderPos = Vector3.new(-0.14, 0.06, -0.04),
	RightShoulder = Vector3.new(162, 10, -14),
	RightElbow = Vector3.new(16, 0, 0),
	RightWrist = Vector3.new(-12, 0, -12),
	LeftHip = Vector3.new(22, 6, -8),
	LeftKnee = Vector3.new(-30, 0, 0),
	LeftAnkle = Vector3.new(8, 0, 0),
	RightHip = Vector3.new(-16, -6, 8),
	RightKnee = Vector3.new(-22, 0, 0),
	RightAnkle = Vector3.new(8, 0, 0),
})

local SOH_LEAP_ARCH_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.10, 0),
	Root = Vector3.new(10, 0, 0),
	Waist = Vector3.new(24, 0, 0),
	Neck = Vector3.new(16, 0, 0),
	LeftShoulderPos = Vector3.new(0.14, 0.06, -0.02),
	LeftShoulder = Vector3.new(172, -10, 14),
	LeftElbow = Vector3.new(16, 0, 0),
	LeftWrist = Vector3.new(-14, 0, 12),
	RightShoulderPos = Vector3.new(-0.14, 0.06, -0.02),
	RightShoulder = Vector3.new(172, 10, -14),
	RightElbow = Vector3.new(16, 0, 0),
	RightWrist = Vector3.new(-14, 0, -12),
	LeftHip = Vector3.new(28, 6, -8),
	LeftKnee = Vector3.new(-48, 0, 0),
	RightHip = Vector3.new(-18, -6, 8),
	RightKnee = Vector3.new(-36, 0, 0),
})

local SOH_CLEAVE_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.62, 0),
	Root = Vector3.new(-14, 0, 0),
	Waist = Vector3.new(-34, 0, 0),
	Neck = Vector3.new(14, 0, 0),
	LeftShoulderPos = Vector3.new(0.16, 0, -0.12),
	LeftShoulder = Vector3.new(28, 12, 18),
	LeftElbow = Vector3.new(18, 0, 0),
	LeftWrist = Vector3.new(-28, 0, 14),
	RightShoulderPos = Vector3.new(-0.16, 0, -0.12),
	RightShoulder = Vector3.new(28, -12, -18),
	RightElbow = Vector3.new(18, 0, 0),
	RightWrist = Vector3.new(-28, 0, -14),
	LeftHip = Vector3.new(44, 6, -8),
	LeftKnee = Vector3.new(-60, 0, 0),
	LeftAnkle = Vector3.new(16, 0, 0),
	RightHip = Vector3.new(-28, -8, 8),
	RightKnee = Vector3.new(-38, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local SOH_KNEEL_FOLLOW_POSE = VFXToolkit.BuildPoseFromDeg({
	RootPos = Vector3.new(0, -0.58, 0),
	Root = Vector3.new(-10, 0, 0),
	Waist = Vector3.new(-24, 0, 0),
	Neck = Vector3.new(14, 0, 0),
	LeftShoulderPos = Vector3.new(0.14, 0, -0.10),
	LeftShoulder = Vector3.new(32, 10, 16),
	LeftElbow = Vector3.new(24, 0, 0),
	RightShoulderPos = Vector3.new(-0.14, 0, -0.10),
	RightShoulder = Vector3.new(32, -10, -16),
	RightElbow = Vector3.new(24, 0, 0),
	LeftHip = Vector3.new(42, 6, -8),
	LeftKnee = Vector3.new(-58, 0, 0),
	LeftAnkle = Vector3.new(16, 0, 0),
	RightHip = Vector3.new(-26, -8, 8),
	RightKnee = Vector3.new(-36, 0, 0),
	RightAnkle = Vector3.new(14, 0, 0),
})

local TRUNKS_EVO_KEYFRAMES: { PoseKeyframe } = {
	{ Time = 0.00, Pose = SOH_GATHER_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 0.40, Pose = SOH_GATHER_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 1.15, Pose = SOH_GATHER_POSE, HoverY = 0, LungeZ = 0 },
	{ Time = 1.82, Pose = SOH_LEAP_ARCH_POSE, HoverY = 4.5, LungeZ = -3.8 },
	{ Time = 2.10, Pose = SOH_CLEAVE_POSE, HoverY = 0.15, LungeZ = -4.8 },
	{ Time = 2.35, Pose = SOH_CLEAVE_POSE, HoverY = 0.15, LungeZ = -4.8 },
	{ Time = 2.85, Pose = SOH_KNEEL_FOLLOW_POSE, HoverY = 0, LungeZ = -4.2 },
	{ Time = 3.50, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

local function computeTrunksEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local totalDur = if dur > 0.05 then dur else TRUNKS_EVO_DUR
	local pose, hoverY, lungeZ = evaluateScaledTimeline(TRUNKS_EVO_KEYFRAMES, TRUNKS_EVO_DUR, elapsed, totalDur, rigScale)
	local t = math.clamp(elapsed, 0, totalDur)
	local mask = entryExitEnvelope(t, totalDur)
	local breath = math.sin(t * 4.6) * 1.3 * mask
	addOsc(pose, "Waist", breath, 0, 0)
	if t >= 0.25 and t <= 1.20 then
		local surge = math.sin(t * 32) * 1.4 * mask
		addOsc(pose, "LeftShoulder", surge, 0, 0)
		addOsc(pose, "RightShoulder", surge, 0, 0)
	elseif t >= 2.15 and t <= 2.90 then
		local heave = math.sin(t * 7.5) * 1.8 * mask
		addOsc(pose, "Waist", heave, 0, 0)
	end
	return pose, hoverY, lungeZ
end

local function playTrunksEvoVFX(rawCtx: any)
	local ctx = rawCtx :: SkillContext
	startSkillTimeline(ctx, "DB_Trunks_Evo_SwordOfHope", TRUNKS_EVO_DUR, function(
		effectFolder,
		scaleUnit,
		initBasePos,
		initFwd,
		_initRight,
		registerExternal,
		registerEmitter
	)
		local initAimDir, _ = resolveInitHorizAim(ctx, initBasePos, initFwd, 24)

		-- SSJ Rage Highlight on Trunks
		local rageHL: Highlight? = nil
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local hl = makeSafeHighlight(
				ctx.UnitModel,
				Color3.fromHex("#38BDF8"),
				0.89,
				Color3.fromHex("#FDE047"),
				0.18
			)
			rageHL = hl
			registerExternal(hl)
		end

		-- Dual Gold + Cyan SSJ Rage Aura
		local initFloorY = resolveFloor(ctx, initBasePos)
		local auraCyan = createAuraColumn(
			effectFolder,
			"SSJRageAuraCyan",
			Vector3.new(initBasePos.X, initFloorY + 0.1, initBasePos.Z),
			7.8 * scaleUnit,
			Color3.fromHex("#38BDF8"),
			Color3.fromHex("#BAE6FD"),
			3.8 * scaleUnit,
			5.4 * scaleUnit,
			1.9 * scaleUnit,
			2.8 * scaleUnit,
			0.54,
			1.85
		)
		local auraGold = createAuraColumn(
			effectFolder,
			"SSJRageAuraGold",
			Vector3.new(initBasePos.X, initFloorY + 0.1, initBasePos.Z),
			7.2 * scaleUnit,
			Color3.fromHex("#FDE047"),
			Color3.fromHex("#FEF08A"),
			2.6 * scaleUnit,
			3.8 * scaleUnit,
			1.3 * scaleUnit,
			2.0 * scaleUnit,
			0.56,
			2.35
		)

		-- Colossal 20-stud Sword of Hope Mesh_EnergyBlade (+Y hilt-to-tip)
		local bladeRight = Vector3.new(-initAimDir.Z, 0, initAimDir.X)
		local initHilt = getLiveMidHands(ctx.UnitModel, initBasePos + Vector3.new(0, 2.8 * scaleUnit, 0))
		local bladeDirInit = Vector3.new(0, 1, 0)
		local bladeCFInit = CFrame.fromMatrix(initHilt + bladeDirInit * (2.0 * scaleUnit), bladeRight, bladeDirInit)
			* CFrame.Angles(0, math.pi * 0.5, 0)

		local hopeBladeOuter = VFXToolkit.SpawnVFXMesh(
			effectFolder,
			"Mesh_EnergyBlade",
			Vector3.new(1.65 * scaleUnit, 4.0 * scaleUnit, 0.62 * scaleUnit),
			bladeCFInit,
			Color3.fromRGB(0, 195, 255),
			Enum.Material.ForceField,
			0.16
		)
		local hopeBladeCore = VFXToolkit.SpawnVFXMesh(
			effectFolder,
			"Mesh_EnergyBlade",
			Vector3.new(0.82 * scaleUnit, 3.6 * scaleUnit, 0.32 * scaleUnit),
			bladeCFInit,
			Color3.fromRGB(255, 200, 25),
			Enum.Material.ForceField,
			0.16
		)
		local bladeHL = makeSafeHighlight(hopeBladeOuter, Color3.fromRGB(8, 55, 195), 0.88, Color3.fromRGB(255, 200, 25), 0.04)
		local bladeLight = makeSafePointLight(hopeBladeOuter, Color3.fromRGB(0, 195, 255), 28, 1.48)
		VFXToolkit.SpawnSakugaCard3D(
			effectFolder,
			CFrame.lookAt(initBasePos + Vector3.new(0, 6.5 * scaleUnit, 0), initBasePos + Vector3.new(0, 6.5 * scaleUnit, 0) + initAimDir),
			VFXAssets.Textures.Detail_TrunksEvo_DualRageAura,
			14 * scaleUnit,
			18 * scaleUnit,
			{
				Name = "TrunksEvoDualRageAuraCard",
				Color = Color3.fromRGB(0, 195, 255),
				DeepRimColor = Color3.fromRGB(255, 200, 25),
				CrossPlanes = true,
				Brightness = 4.0,
				StartScale = 0.78,
				EndScale = 1.22,
				SpinDegPerSec = 28,
				LifeSec = 1.65,
				StartTransparency = 0.06,
			}
		)
		VFXToolkit.SpawnSakugaCard3D(
			effectFolder,
			CFrame.lookAt(initHilt + Vector3.new(0, 11 * scaleUnit, 0), initHilt + Vector3.new(0, 11 * scaleUnit, 0) + initAimDir),
			VFXAssets.Textures.Detail_TrunksEvo_HopeBladeSilhouette,
			10 * scaleUnit,
			22 * scaleUnit,
			{
				Name = "TrunksEvoHopeBladeCard",
				Color = Color3.fromRGB(0, 195, 255),
				DeepRimColor = Color3.fromRGB(255, 200, 25),
				CrossPlanes = true,
				Brightness = 4.2,
				StartScale = 0.45,
				EndScale = 1.05,
				LifeSec = 1.50,
				StartTransparency = 0.06,
			}
		)

		-- Detail_TrunksEvo_HopeBladeSilhouette + Canon_SwordOfHopeGlyph surging along blade spine!
		local hiltAtt = Instance.new("Attachment")
		hiltAtt.Position = Vector3.new(0, -2.0 * scaleUnit, 0)
		hiltAtt.Parent = hopeBladeOuter
		local tipAtt = Instance.new("Attachment")
		tipAtt.Position = Vector3.new(0, 2.0 * scaleUnit, 0)
		tipAtt.Parent = hopeBladeOuter

		local bladeRibbon = Instance.new("Beam")
		bladeRibbon.Name = "HopeBladeSlashRibbon"
		bladeRibbon.Attachment0 = hiltAtt
		bladeRibbon.Attachment1 = tipAtt
		bladeRibbon.Texture = VFXAssets.Textures.Detail_TrunksEvo_HopeBladeSilhouette
		bladeRibbon.TextureMode = Enum.TextureMode.Wrap
		bladeRibbon.TextureSpeed = 4.2
		bladeRibbon.Width0 = 2.4 * scaleUnit
		bladeRibbon.Width1 = 3.2 * scaleUnit
		bladeRibbon.FaceCamera = true
		bladeRibbon.LightEmission = 0.80
		bladeRibbon.Brightness = 4.0
		bladeRibbon.LightInfluence = 0
		bladeRibbon.Color = ColorSequence.new(Color3.fromRGB(255, 200, 25), Color3.fromRGB(0, 195, 255))
		bladeRibbon.Transparency = NumberSequence.new(0.10)
		bladeRibbon.Parent = hopeBladeOuter

		local bladeSparkEm = createContinuousEmitter(
			hopeBladeOuter,
			"HopeBladeCrystalSparks",
			VFXAssets.Textures.Canon_SwordOfHopeGlyph,
			ColorSequence.new(Color3.fromRGB(0, 195, 255), Color3.fromRGB(255, 200, 25)),
			NumberSequence.new(2.2 * scaleUnit, 0),
			24,
			NumberRange.new(0.24, 0.45),
			NumberRange.new(3, 9),
			0.80,
			Vector3.new(0, 6, 0),
			Vector2.new(35, 35),
			4.0
		)
		registerEmitter(bladeSparkEm)

		-- 12 Converging skyward cyan-gold Beam_GalaxyStream ribbons (0.08-1.22s)
		local streamFolder = Instance.new("Folder")
		streamFolder.Name = "HopeGalaxyStreams"
		streamFolder.Parent = effectFolder
		local streamAttTarget = Instance.new("Attachment")
		streamAttTarget.Parent = hopeBladeOuter
		local streamSources: { { Part: Part, Angle: number, Radius: number, Height: number, Beam: Beam } } = {}
		for i = 1, 12 do
			local ang = (i / 12) * math.pi * 2
			local rad = (11 + (i % 3) * 3.5) * scaleUnit
			local h = (1.5 + (i % 4) * 3.2) * scaleUnit
			local srcPos = initBasePos + Vector3.new(math.cos(ang) * rad, h, math.sin(ang) * rad)
			local srcPart = VFXToolkit.MakeSafePart(
				streamFolder,
				"HopeStreamSource_" .. tostring(i),
				Enum.PartType.Ball,
				Vector3.new(0.15, 0.15, 0.15),
				CFrame.new(srcPos),
				Color3.fromHex("#38BDF8"),
				Enum.Material.SmoothPlastic,
				1
			)
			local srcAtt = Instance.new("Attachment")
			srcAtt.Parent = srcPart
			local gb = Instance.new("Beam")
			gb.Name = "GalaxyHopeStream_" .. tostring(i)
			gb.Attachment0 = srcAtt
			gb.Attachment1 = streamAttTarget
			gb.Texture = VFXAssets.Textures.Beam_GalaxyStream
			gb.TextureMode = Enum.TextureMode.Wrap
			gb.TextureLength = 10
			gb.TextureSpeed = 3.2
			gb.Width0 = 1.65 * scaleUnit
			gb.Width1 = 0.35 * scaleUnit
			gb.Segments = 10
			gb.CurveSize0 = (if i % 2 == 0 then 2.6 else -2.6) * scaleUnit
			gb.CurveSize1 = (if i % 2 == 0 then -1.4 else 1.4) * scaleUnit
			gb.FaceCamera = true
			gb.LightEmission = 0.64
			gb.LightInfluence = 0
			gb.Color = if i % 2 == 0
				then ColorSequence.new(Color3.fromHex("#38BDF8"), Color3.fromHex("#BAE6FD"))
				else ColorSequence.new(Color3.fromHex("#FDE047"), Color3.fromHex("#38BDF8"))
			gb.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.90),
				NumberSequenceKeypoint.new(0.45, 0.20),
				NumberSequenceKeypoint.new(1, 0.10),
			})
			gb.Parent = srcPart
			table.insert(streamSources, {
				Part = srcPart,
				Angle = ang,
				Radius = rad,
				Height = h,
				Beam = gb,
			})
		end

		local didEndStreams = false
		local didCleaveImpact = false
		local didFadeAura = false
		local didFadeBlade = false

		local function destroyStreams()
			if streamFolder.Parent then
				for _, s in ipairs(streamSources) do
					if s.Beam.Parent then
						s.Beam.Enabled = false
					end
				end
				streamFolder:Destroy()
			end
			table.clear(streamSources)
		end

		local function onFrame(elapsed: number, _dt: number)
			local curPos, _flatFwd, _flatRight, _ = sampleLiveOrigin(ctx)
			local floorY = resolveFloor(ctx, curPos)

			-- Update SSJ Rage dual aura
			local auraGroundPos = Vector3.new(curPos.X, floorY + 0.1, curPos.Z)
			auraCyan:SetBasePosition(auraGroundPos, 7.8 * scaleUnit)
			auraGold:SetBasePosition(auraGroundPos, 7.2 * scaleUnit)

			if elapsed >= 2.75 and not didFadeAura then
				didFadeAura = true
				auraCyan:FadeOut(0.40)
				auraGold:FadeOut(0.40)
			end

			if rageHL and rageHL.Parent then
				if elapsed >= 3.00 then
					rageHL:Destroy()
					rageHL = nil
				elseif elapsed > 2.60 then
					local fa = clamp01((elapsed - 2.60) / 0.40)
					rageHL.FillTransparency = 0.89 + 0.11 * fa
					rageHL.OutlineTransparency = 0.18 + 0.82 * fa
				end
			end

			-- Update Sword of Hope 20-stud Mesh_EnergyBlade length and cleave angle
			local hiltPos = getLiveMidHands(ctx.UnitModel, curPos + Vector3.new(0, 2.6 * scaleUnit, 0))
			local lenGrow = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 0.12, 1.15))
			local curLen = (4.0 + 16.0 * lenGrow) * scaleUnit -- grows cleanly to 20 studs!
			local widthScale = 1.0 + math.sin(elapsed * 24) * 0.06

			local cleaveDir: Vector3
			if elapsed < 1.15 then
				-- Skyward charge overhead
				cleaveDir = (Vector3.new(0, 1, 0) - initAimDir * 0.08).Unit
			elseif elapsed < 1.82 then
				-- Heroic leap arch back overhead
				local archA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.15, 1.82))
				local upSky = (Vector3.new(0, 1, 0) - initAimDir * 0.08).Unit
				local cockedBack = (Vector3.new(0, 1, 0) - initAimDir * 0.55).Unit
				cleaveDir = upSky:Lerp(cockedBack, archA).Unit
			elseif elapsed < 2.10 then
				-- Overhead vertical cleave down into ground
				local slashA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.82, 2.08))
				local cockedBack = (Vector3.new(0, 1, 0) - initAimDir * 0.55).Unit
				local forwardSlash = (initAimDir * 0.92 - Vector3.new(0, 0.40, 0)).Unit
				local midUp = (Vector3.new(0, 0.72, 0) + initAimDir * 0.70).Unit
				if slashA < 0.45 then
					cleaveDir = cockedBack:Lerp(midUp, slashA / 0.45).Unit
				else
					cleaveDir = midUp:Lerp(forwardSlash, (slashA - 0.45) / 0.55).Unit
				end
			else
				cleaveDir = (initAimDir * 0.94 - Vector3.new(0, 0.34, 0)).Unit
			end

			if elapsed >= 2.28 and not didFadeBlade then
				didFadeBlade = true
				bladeSparkEm.Enabled = false
				if bladeRibbon.Parent then
					bladeRibbon.Enabled = false
				end
				local fadeTi = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				if hopeBladeOuter.Parent then
					TweenService:Create(hopeBladeOuter, fadeTi, {
						Size = Vector3.new(0.2, curLen * 0.65, 0.1),
						Transparency = 1,
					}):Play()
				end
				if hopeBladeCore.Parent then
					TweenService:Create(hopeBladeCore, fadeTi, {
						Size = Vector3.new(0.1, curLen * 0.6, 0.06),
						Transparency = 1,
					}):Play()
				end
				if bladeHL.Parent then
					TweenService:Create(bladeHL, fadeTi, {
						FillTransparency = 1,
						OutlineTransparency = 1,
					}):Play()
				end
				TweenService:Create(bladeLight, fadeTi, { Brightness = 0 }):Play()
			elseif not didFadeBlade then
				local bladeBack = bladeRight:Cross(cleaveDir).Unit
				-- Mesh_EnergyBlade chord is local X, thickness is local Z: rotate +90 deg around Y so the sharp edge leads forward in the cleave plane
				local bladeCF = CFrame.fromMatrix(hiltPos + cleaveDir * (curLen * 0.5), bladeRight, cleaveDir, bladeBack)
					* CFrame.Angles(0, math.pi * 0.5, 0)
				if hopeBladeOuter.Parent then
					hopeBladeOuter.CFrame = bladeCF
					hopeBladeOuter.Size = Vector3.new(1.65 * scaleUnit * widthScale, curLen, 0.62 * scaleUnit)
				end
				if hopeBladeCore.Parent then
					hopeBladeCore.CFrame = bladeCF
					hopeBladeCore.Size = Vector3.new(0.82 * scaleUnit * widthScale, curLen * 0.94, 0.32 * scaleUnit)
				end
				hiltAtt.Position = Vector3.new(0, -curLen * 0.46, 0)
				tipAtt.Position = Vector3.new(0, curLen * 0.48, 0)
			end

			-- Update 12 converging skyward GalaxyStream ribbons (0.08-1.22s)
			if elapsed < 1.22 then
				local shrinkA = 1 - clamp01(VFXToolkit.SubProgress(elapsed, 0.95, 1.22))
				for _, s in ipairs(streamSources) do
					if s.Part.Parent then
						local spinAng = s.Angle + elapsed * 1.8
						local curRad = s.Radius * (0.35 + 0.65 * shrinkA)
						local pos = curPos + Vector3.new(math.cos(spinAng) * curRad, s.Height + elapsed * 2.5, math.sin(spinAng) * curRad)
						s.Part.CFrame = CFrame.new(pos)
					end
				end
			elseif not didEndStreams then
				didEndStreams = true
				destroyStreams()
			end

			-- 2.08s: 30-stud ground fissure (tiled Ground_LinearTrench), vertical Mesh_SlashWaveWide, crystal mist & crater
			if elapsed >= 2.08 and not didCleaveImpact then
				didCleaveImpact = true

				local cleaveOrigin = Vector3.new(curPos.X, floorY, curPos.Z) + initAimDir * (2.2 * scaleUnit)
				local plateYawDeg = math.deg(math.atan2(-initAimDir.X, -initAimDir.Z))

				-- Tile 6 Ground_LinearTrench decal plates covering 30 studs along flat forward direction
				for idx = 0, 5 do
					local stepDist = (2.8 + idx * 5.2) * scaleUnit
					local tileXZ = cleaveOrigin + initAimDir * stepDist
					local tileFloorY = resolveFloor(ctx, tileXZ)
					VFXToolkit.SpawnDecalPlate(
						effectFolder,
						"SwordOfHopeTrench_" .. tostring(idx + 1),
						VFXAssets.Textures.Ground_LinearTrench,
						Vector3.new(tileXZ.X, tileFloorY + 0.05, tileXZ.Z),
						7.8 * scaleUnit,
						if idx % 2 == 0 then Color3.fromHex("#38BDF8") else Color3.fromHex("#BAE6FD"),
						0.08,
						1.15,
						plateYawDeg
					)
				end

				-- Vertical Mesh_SlashWaveWide + Canon_SwordOfHopeGlyph + Canon_DimensionGlassShatter + AnimeDetonation
				local slashStartPos = Vector3.new(cleaveOrigin.X, floorY + 3.6 * scaleUnit, cleaveOrigin.Z)
				VFXToolkit.SpawnSlashWave3D(effectFolder, slashStartPos, initAimDir, {
					WideWave = true,
					RollDeg = 90,
					WithSpaceTear = true,
					Color = Color3.fromRGB(0, 195, 255),
					RimColor = Color3.fromRGB(255, 200, 25),
					Width = 14 * scaleUnit,
					Range = 30 * scaleUnit,
					TravelSec = 0.48,
					TextureId = VFXAssets.Textures.Beam_SlashRibbon,
				})

				local impactPos = cleaveOrigin + initAimDir * (12 * scaleUnit)
				local impactFloorY = resolveFloor(ctx, impactPos)
				local groundImpactPos = Vector3.new(impactPos.X, impactFloorY, impactPos.Z)

				VFXToolkit.SpawnDecalPlate(
					effectFolder,
					"TrunksEvoSkyCleaveTrenchPlate",
					VFXAssets.Textures.Detail_TrunksEvo_SkyCleaveTrench,
					groundImpactPos + Vector3.new(0, 0.08, 0),
					42 * scaleUnit,
					Color3.fromRGB(0, 195, 255),
					0.04,
					1.55,
					plateYawDeg
				)
				VFXToolkit.SpawnSakugaHitFlash(effectFolder, groundImpactPos + Vector3.new(0, 3.2 * scaleUnit, 0), Color3.fromRGB(0, 195, 255), 2.4 * scaleUnit)
				VFXToolkit.EmitSpriteBurst(effectFolder, groundImpactPos + Vector3.new(0, 3.6 * scaleUnit, 0), VFXAssets.Textures.Canon_SwordOfHopeGlyph, 2, {
					Name = "SwordOfHopeCleaveGlyphBurst",
					Color = ColorSequence.new(Color3.fromRGB(255, 200, 25), Color3.fromRGB(0, 195, 255)),
					Size = NumberSequence.new(6.0 * scaleUnit, 24.0 * scaleUnit),
					Speed = NumberRange.new(4, 14),
					Lifetime = NumberRange.new(0.35, 0.52),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, groundImpactPos + Vector3.new(0, 4.0 * scaleUnit, 0), VFXAssets.Textures.Canon_DimensionGlassShatter, 2, {
					Name = "SwordOfHopeGlassShatter",
					Color = ColorSequence.new(Color3.fromRGB(215, 248, 255), Color3.fromRGB(8, 55, 195)),
					Size = NumberSequence.new(5.0 * scaleUnit, 22.0 * scaleUnit),
					Speed = NumberRange.new(6, 18),
					Lifetime = NumberRange.new(0.32, 0.50),
					LightEmission = 0.78,
					Brightness = 3.8,
				})

				-- Rising cyan-gold Ptc_SparkleStar crystal mist along 30-stud fissure
				for _, mistDist in ipairs({ 6, 15, 24 }) do
					local mXZ = cleaveOrigin + initAimDir * (mistDist * scaleUnit)
					local mFloorY = resolveFloor(ctx, mXZ)
					VFXToolkit.EmitSpriteBurst(
						effectFolder,
						Vector3.new(mXZ.X, mFloorY + 0.6, mXZ.Z),
						VFXAssets.Textures.Ptc_SparkleStar,
						10,
						{
							Color = ColorSequence.new(Color3.fromRGB(255, 200, 25), Color3.fromRGB(0, 195, 255)),
							Size = NumberSequence.new(1.45 * scaleUnit, 0),
							Speed = NumberRange.new(3, 10),
							Lifetime = NumberRange.new(0.55, 0.95),
							SpreadAngle = Vector2.new(35, 35),
							Acceleration = Vector3.new(0, 9, 0),
							LightEmission = 0.80,
							Brightness = 3.8,
						}
					)
				end

				VFXToolkit.SpawnAnimeDetonation(effectFolder, groundImpactPos, {
					Radius = 17 * scaleUnit,
					PrimaryColor = Color3.fromRGB(0, 195, 255),
					SecondaryColor = Color3.fromRGB(255, 200, 25),
					LifeSec = 1.15,
					RockCount = 10,
					LightningCount = 8,
					PlumeHeight = 32 * scaleUnit,
				})
			end
		end

		local function onTeardown()
			destroyStreams()
			if rageHL and rageHL.Parent then
				rageHL:Destroy()
				rageHL = nil
			end
		end

		return onFrame, onTeardown
	end)
end

-- ============================================================================
-- MODULE EXPORT (ARRAY OF 4 SKILL MODULE SPECS)
-- ============================================================================
local DB_Wave1B: { SkillModuleSpec } = {
	{
		UnitId = "DB_Gohan",
		Duration = GOHAN_DUR,
		ComputePose = computeGohanPose,
		PlayVFX = playGohanVFX,
	},
	{
		UnitId = "DB_Gohan_Evo",
		Duration = GOHAN_EVO_DUR,
		ComputePose = computeGohanEvoPose,
		PlayVFX = playGohanEvoVFX,
	},
	{
		UnitId = "DB_Trunks",
		Duration = TRUNKS_DUR,
		ComputePose = computeTrunksPose,
		PlayVFX = playTrunksVFX,
	},
	{
		UnitId = "DB_Trunks_Evo",
		Duration = TRUNKS_EVO_DUR,
		ComputePose = computeTrunksEvoPose,
		PlayVFX = playTrunksEvoVFX,
	},
}

return DB_Wave1B
