--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

export type SkillModuleSpec = {
	UnitId: string,
	Duration: number,
	ComputePose: (unitId: string, elapsed: number, dur: number, rigScale: number) -> (VFXToolkit.R15SkillPose, number, number),
	PlayVFX: (ctx: any) -> (),
}

local MAX_LIGHT_BRIGHTNESS = 1.65
local MAX_EMISSION = 0.82
local MIN_HIGHLIGHT_FILL_TRANS = 0.86

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function lerpNum(a: number, b: number, alpha: number): number
	return a + (b - a) * clamp01(alpha)
end

local function lerpVec3(a: Vector3, b: Vector3, alpha: number): Vector3
	return a:Lerp(b, clamp01(alpha))
end

local function easeOutCubic(t: number): number
	local inv = 1 - clamp01(t)
	return 1 - inv * inv * inv
end

local function easeInCubic(t: number): number
	local s = clamp01(t)
	return s * s * s
end

local function cubicBezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = clamp01(t)
	local inv = 1 - u
	local inv2 = inv * inv
	local u2 = u * u
	return p0 * (inv2 * inv) + p1 * (3 * inv2 * u) + p2 * (3 * inv * u2) + p3 * (u2 * u)
end

local function cubicBezierTangent(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = clamp01(t)
	local inv = 1 - u
	return (p1 - p0) * (3 * inv * inv) + (p2 - p1) * (6 * inv * u) + (p3 - p2) * (3 * u * u)
end

-- Smooth 0.22s entry and 0.32s exit blend back to NeutralPose, plus living weight
local function computeEntryExitWeights(elapsed: number, totalDur: number): (number, number, number)
	local dur = math.max(0.1, totalDur)
	local t = math.clamp(elapsed, 0, dur)
	local entryWin = math.min(0.22, dur * 0.25)
	local entryAlpha = if entryWin > 0.01 and t < entryWin then VFXToolkit.SmootherStep(t / entryWin) else 1

	local exitWin = math.min(0.32, dur * 0.28)
	local exitStart = math.max(entryWin, dur - exitWin)
	local exitAlpha = if t > exitStart and dur > exitStart then VFXToolkit.SmootherStep((t - exitStart) / (dur - exitStart)) else 0

	return entryAlpha, exitAlpha, entryAlpha * (1 - exitAlpha)
end

local function finalizePose(
	pose: VFXToolkit.R15SkillPose,
	hoverY: number,
	lungeZ: number,
	elapsed: number,
	dur: number,
	rigScale: number
): (VFXToolkit.R15SkillPose, number, number)
	local scale = math.max(0.25, rigScale)
	local neutral = VFXToolkit.NeutralPose()
	local entryAlpha, exitAlpha, _ = computeEntryExitWeights(elapsed, dur)

	local outPose = pose
	local outHover = hoverY
	local outLunge = lungeZ

	if entryAlpha < 1 then
		outPose = VFXToolkit.LerpPose(neutral, outPose, entryAlpha)
		outHover *= entryAlpha
		outLunge *= entryAlpha
	end
	if exitAlpha > 0 then
		outPose = VFXToolkit.LerpPose(outPose, neutral, exitAlpha)
		outHover *= (1 - exitAlpha)
		outLunge *= (1 - exitAlpha)
	end

	return outPose, outHover * scale, outLunge * scale
end

-- Safe zero-glare constructors
local function makeSafeLight(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = math.clamp(range, 4, 42)
	pl.Brightness = math.min(brightness, MAX_LIGHT_BRIGHTNESS)
	pl.Shadows = false
	pl.Parent = parent
	return pl
end

local function makeSafeHighlight(
	target: Instance,
	fillColor: Color3,
	fillTransparency: number,
	outlineColor: Color3,
	outlineTransparency: number
): Highlight
	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = fillColor
	hl.FillTransparency = math.max(fillTransparency, MIN_HIGHLIGHT_FILL_TRANS)
	hl.OutlineColor = outlineColor
	hl.OutlineTransparency = clamp01(outlineTransparency)
	hl.Parent = target
	return hl
end

local function makeContinuousEmitter(
	parent: Instance,
	textureId: string,
	color: ColorSequence,
	size: NumberSequence,
	rate: number,
	speed: NumberRange,
	lifetime: NumberRange,
	lightEmission: number,
	spread: Vector2?,
	brightness: number?
): ParticleEmitter
	local em = Instance.new("ParticleEmitter")
	em.Texture = textureId
	em.Color = color
	em.Size = size
	em.Rate = rate
	em.Speed = speed
	em.Lifetime = lifetime
	em.LightEmission = math.min(lightEmission, MAX_EMISSION)
	em.Brightness = brightness or 3.6
	em.LightInfluence = 0
	em.SpreadAngle = spread or Vector2.new(180, 180)
	em.Rotation = NumberRange.new(0, 360)
	em.RotSpeed = NumberRange.new(-150, 150)
	em.Drag = 3.5
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.65, 0.25),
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
	color: ColorSequence,
	width0: number,
	width1: number,
	lightEmission: number,
	transparency: NumberSequence?,
	brightness: number?
): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Texture = textureId
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 8
	beam.TextureSpeed = 3.6
	beam.Segments = 16
	beam.FaceCamera = true
	beam.Width0 = width0
	beam.Width1 = width1
	beam.LightEmission = math.min(lightEmission, MAX_EMISSION)
	beam.Brightness = brightness or 3.8
	beam.LightInfluence = 0
	beam.Color = color
	beam.Transparency = transparency or NumberSequence.new(0.14)
	beam.Parent = parent
	return beam
end

local function makeSafeTrail(
	parent: Instance,
	att0: Attachment,
	att1: Attachment,
	textureId: string,
	color: ColorSequence,
	lifetime: number,
	lightEmission: number,
	transparency: NumberSequence?,
	brightness: number?
): Trail
	local tr = Instance.new("Trail")
	tr.Attachment0 = att0
	tr.Attachment1 = att1
	tr.Texture = textureId
	tr.TextureMode = Enum.TextureMode.Stretch
	tr.Lifetime = lifetime
	tr.MinLength = 0.08
	tr.FaceCamera = true
	tr.LightEmission = math.min(lightEmission, MAX_EMISSION)
	tr.Brightness = brightness or 3.6
	tr.LightInfluence = 0
	tr.Color = color
	tr.Transparency = transparency or NumberSequence.new(0.12, 1)
	tr.WidthScale = NumberSequence.new(1, 0.15)
	tr.Parent = parent
	return tr
end

-- Live character sampling helpers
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
	UpperTorso = Vector3.new(0, 0.45, 0),
	Head = Vector3.new(0, 1.55, 0),
	RightHand = Vector3.new(1.15, 0.20, -0.55),
	LeftHand = Vector3.new(-1.15, 0.20, -0.55),
}

local function samplePartPos(ctx: any, partName: string, rig: RigSample, rigScale: number): Vector3
	local unitModel: Model? = ctx.UnitModel
	if unitModel and unitModel.Parent then
		local found = unitModel:FindFirstChild(partName)
		if found and found:IsA("BasePart") then
			return found.Position
		end
		if partName == "RightHand" then
			local rArm = unitModel:FindFirstChild("Right Arm") or unitModel:FindFirstChild("RightLowerArm")
			if rArm and rArm:IsA("BasePart") then
				return rArm.Position
			end
		elseif partName == "LeftHand" then
			local lArm = unitModel:FindFirstChild("Left Arm") or unitModel:FindFirstChild("LeftLowerArm")
			if lArm and lArm:IsA("BasePart") then
				return lArm.Position
			end
		elseif partName == "UpperTorso" then
			local torso = unitModel:FindFirstChild("Torso")
			if torso and torso:IsA("BasePart") then
				return torso.Position
			end
		end
	end
	local localOff = FALLBACK_PART_OFFSETS[partName] or Vector3.zero
	return (rig.RootCF * CFrame.new(localOff * rigScale)).Position
end

local function resolveFloorY(ctx: any, pos: Vector3): number
	return VFXToolkit.ResolveFloorY(pos, ctx.ResolveFloorY)
end

local function resolveTargetGround(ctx: any, originPos: Vector3, flatFwd: Vector3, defaultRange: number, maxRange: number): Vector3
	local rawTarget: Vector3? = if typeof(ctx.TargetPos) == "Vector3" then ctx.TargetPos else nil
	if not rawTarget and type(ctx.EnemyPositions) == "table" and typeof(ctx.EnemyPositions[1]) == "Vector3" then
		rawTarget = ctx.EnemyPositions[1]
	end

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

	local floorY = resolveFloorY(ctx, targetXZ)
	return Vector3.new(targetXZ.X, floorY, targetXZ.Z)
end

local function createSkillSession(ctx: any, folderName: string, duration: number)
	local effectFolder = Instance.new("Folder")
	effectFolder.Name = folderName
	effectFolder.Parent = ctx.VFXFolder

	local conn: RBXScriptConnection? = nil
	local ancConn: RBXScriptConnection? = nil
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

	task.delay(duration + 0.9, teardown)

	return {
		Folder = effectFolder,
		TrackExternal = function(inst: Instance)
			table.insert(extraCleanup, inst)
		end,
		IsCleaned = function(): boolean
			return cleaned or effectFolder.Parent == nil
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
				local dt = math.min(math.max(now - lastClk, 1 / 240), 0.05)
				lastClk = now
				stepFn(now - startClk, dt)
			end)
		end,
	}
end

-- ============================================================================
-- 1. DB_Krillin: Solar Flare -> Destructo Disc (Duration = 2.40s)
-- ============================================================================
local KRILLIN_DURATION = 2.40

local function computeKrillinPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local breath = math.sin(t * 7.2) * liveW
	local chargeVib = math.sin(t * 24.0) * liveW

	local poseSolar = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.28, 0),
		Root = Vector3.new(4, 0, 0),
		Waist = Vector3.new(-10 + breath * 1.4, 0, 0),
		Neck = Vector3.new(10 - breath * 0.8, 0, 0),
		LeftShoulder = Vector3.new(112 + chargeVib * 1.2, 18, -24),
		RightShoulder = Vector3.new(112 + chargeVib * 1.2, -18, 24),
		LeftElbow = Vector3.new(115, 0, 18),
		RightElbow = Vector3.new(115, 0, -18),
		LeftWrist = Vector3.new(0, 24, 18),
		RightWrist = Vector3.new(0, -24, -18),
		LeftHip = Vector3.new(36, 8, -10),
		RightHip = Vector3.new(28, -8, 10),
		LeftKnee = Vector3.new(-46, 0, 0),
		RightKnee = Vector3.new(-42, 0, 0),
		LeftAnkle = Vector3.new(12, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	local poseDiscCharge = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.34, 0),
		Root = Vector3.new(0, -14, 0),
		Waist = Vector3.new(-8 + breath * 1.5, -45, -6),
		Neck = Vector3.new(8, 42, 4),
		RightShoulder = Vector3.new(168 + chargeVib * 1.4, 0, 10),
		RightElbow = Vector3.new(8, 0, 0),
		RightWrist = Vector3.new(72 + chargeVib * 2.0, 0, 0),
		LeftShoulder = Vector3.new(44, 24, 34),
		LeftElbow = Vector3.new(96, 0, 0),
		LeftWrist = Vector3.new(12, 0, -14),
		LeftHip = Vector3.new(46, 10, -8),
		LeftKnee = Vector3.new(-56, 0, 0),
		LeftAnkle = Vector3.new(10, 0, 0),
		RightHip = Vector3.new(-24, -14, 10),
		RightKnee = Vector3.new(-26, 0, 0),
		RightAnkle = Vector3.new(16, 0, 0),
	})

	local poseThrowMid = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.30, 0),
		Root = Vector3.new(-4, 4, 0),
		Waist = Vector3.new(-12, 6, 0),
		Neck = Vector3.new(10, -6, 0),
		RightShoulder = Vector3.new(90, -12, 46),
		RightElbow = Vector3.new(16, 0, 0),
		RightWrist = Vector3.new(8, -20, -64),
		LeftShoulder = Vector3.new(48, 22, 26),
		LeftElbow = Vector3.new(92, 0, 0),
		LeftHip = Vector3.new(42, 8, -8),
		LeftKnee = Vector3.new(-50, 0, 0),
		LeftAnkle = Vector3.new(12, 0, 0),
		RightHip = Vector3.new(-20, -10, 8),
		RightKnee = Vector3.new(-24, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	local poseThrowFinish = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.26, 0),
		Root = Vector3.new(-6, 14, 0),
		Waist = Vector3.new(-14 + breath * 1.4, 50, 6),
		Neck = Vector3.new(12, -48, -4),
		RightShoulder = Vector3.new(82, 42, -42),
		RightElbow = Vector3.new(18, 0, 0),
		RightWrist = Vector3.new(0, -24, -76),
		LeftShoulder = Vector3.new(42, 16, -28),
		LeftElbow = Vector3.new(88, 0, 0),
		LeftHip = Vector3.new(38, 6, -8),
		LeftKnee = Vector3.new(-46, 0, 0),
		LeftAnkle = Vector3.new(10, 0, 0),
		RightHip = Vector3.new(-18, -8, 8),
		RightKnee = Vector3.new(-22, 0, 0),
		RightAnkle = Vector3.new(12, 0, 0),
	})

	local poseTurtleGuard = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.22, 0),
		Root = Vector3.new(0, 8, 0),
		Waist = Vector3.new(-8 + breath * 1.8, 14, 0),
		Neck = Vector3.new(6, -14, 0),
		LeftShoulder = Vector3.new(64 + breath * 1.6, 14, 10),
		LeftElbow = Vector3.new(92, 0, 0),
		LeftWrist = Vector3.new(14, 0, 12),
		RightShoulder = Vector3.new(54 + breath * 1.6, -12, -12),
		RightElbow = Vector3.new(98, 0, 0),
		RightWrist = Vector3.new(14, 0, -12),
		LeftHip = Vector3.new(30, 8, -8),
		LeftKnee = Vector3.new(-38, 0, 0),
		LeftAnkle = Vector3.new(10, 0, 0),
		RightHip = Vector3.new(-16, -8, 8),
		RightKnee = Vector3.new(-20, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local hoverY = 0
	local lungeZ = 1.0

	if t <= 0.65 then
		pose = poseSolar
		lungeZ = 1.0
	elseif t <= 1.28 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.65, 0.88))
		pose = VFXToolkit.LerpPose(poseSolar, poseDiscCharge, a)
		lungeZ = lerpNum(1.0, 0.45, a)
	elseif t <= 1.36 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.28, 1.36))
		pose = VFXToolkit.LerpPose(poseDiscCharge, poseThrowMid, a)
		lungeZ = lerpNum(0.45, -0.35, a)
	elseif t <= 1.54 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.36, 1.54))
		pose = VFXToolkit.LerpPose(poseThrowMid, poseThrowFinish, a)
		lungeZ = lerpNum(-0.35, -0.8, a)
	elseif t <= 1.88 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.60, 1.88))
		pose = VFXToolkit.LerpPose(poseThrowFinish, poseTurtleGuard, a)
		lungeZ = -0.8
	else
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.88, safeDur))
		pose = poseTurtleGuard
		lungeZ = lerpNum(-0.8, 0, a)
	end

	return finalizePose(pose, hoverY, lungeZ, t, safeDur, rigScale)
end

local function playKrillinVFX(ctx: any)
	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	local scale = math.max(0.25, ctx.RigScale or 1)
	local session = createSkillSession(ctx, "DB_Krillin_SolarDestructoVFX", KRILLIN_DURATION)
	local folder = session.Folder

	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 24 * scale, 64)

	-- Phase 1: Solar Flare state (0.15 - 0.62s)
	local solarTriggered = false
	local solarAnchor: Part? = nil
	local solarStarEm: ParticleEmitter? = nil
	local solarGlowEm: ParticleEmitter? = nil
	local solarLight: PointLight? = nil

	-- Phase 2 & 3: Razor Disc state (0.68 - 2.05s)
	local discSpawned = false
	local discLaunched = false
	local targetSliced = false
	local discEnded = false

	local outerDisc: BasePart? = nil
	local innerDisc: BasePart? = nil
	local discSawOverlay: Part? = nil
	local discSawDecTop: Decal? = nil
	local discSawDecBot: Decal? = nil
	local discHighlight: Highlight? = nil
	local discLight: PointLight? = nil
	local discSparks: ParticleEmitter? = nil
	local discTrail: Trail? = nil
	local ribbonBeam: Beam? = nil
	local ribbonStartAnchor: Part? = nil
	local ribbonEndAnchor: Part? = nil
	local spinAngle = 0

	local launchPos = initRig.RootPos + Vector3.new(0, 2.5 * scale, 0)
	local bezierA0, bezierA1, bezierA2, bezierA3 = launchPos, launchPos, launchPos, launchPos
	local bezierB0, bezierB1, bezierB2, bezierB3 = launchPos, launchPos, launchPos, launchPos

	local deepBronze = Color3.fromRGB(145, 75, 0)
	local goldOuter = Color3.fromRGB(255, 190, 10)
	local goldInner = Color3.fromRGB(255, 248, 195)
	local flareWhite = Color3.fromRGB(255, 252, 225)

	local function ensureDiscCreated(spawnPos: Vector3)
		if discSpawned or session.IsCleaned() then
			return
		end
		discSpawned = true

		local outer = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_RazorDisc",
			Vector3.new(0.6 * scale, 0.08 * scale, 0.6 * scale),
			CFrame.new(spawnPos),
			goldOuter,
			Enum.Material.Neon,
			0.12
		)
		local inner = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_RazorDisc",
			Vector3.new(0.4 * scale, 0.10 * scale, 0.4 * scale),
			CFrame.new(spawnPos),
			goldInner,
			Enum.Material.Neon,
			0.16
		)
		local sawPlate = VFXToolkit.MakeSafePart(
			folder,
			"CanonKienzanSawDisc",
			Enum.PartType.Block,
			Vector3.new(0.7 * scale, 0.04, 0.7 * scale),
			CFrame.new(spawnPos),
			goldOuter,
			Enum.Material.SmoothPlastic,
			1
		)
		local dTop = Instance.new("Decal")
		dTop.Face = Enum.NormalId.Top
		dTop.Texture = VFXAssets.Textures.Canon_KienzanSawDisc
		dTop.Color3 = goldOuter
		dTop.Transparency = 0.04
		dTop.Parent = sawPlate
		local dBot = dTop:Clone()
		dBot.Face = Enum.NormalId.Bottom
		dBot.Parent = sawPlate
		discSawOverlay = sawPlate
		discSawDecTop = dTop
		discSawDecBot = dBot

		discHighlight = makeSafeHighlight(outer, deepBronze, 0.88, deepBronze, 0.06)
		discLight = makeSafeLight(outer, goldOuter, 18 * scale, 1.35)

		discSparks = makeContinuousEmitter(
			outer,
			VFXAssets.Textures.Ptc_SparkStreak,
			ColorSequence.new(flareWhite, goldOuter),
			NumberSequence.new(0.95 * scale, 0),
			34,
			NumberRange.new(10 * scale, 22 * scale),
			NumberRange.new(0.18, 0.34),
			0.80,
			Vector2.new(180, 22),
			4.0
		)
		discSparks.Orientation = Enum.ParticleOrientation.VelocityParallel

		local trA0 = Instance.new("Attachment")
		trA0.Position = Vector3.new(0, 0, -1.8 * scale)
		trA0.Parent = outer
		local trA1 = Instance.new("Attachment")
		trA1.Position = Vector3.new(0, 0, 1.8 * scale)
		trA1.Parent = outer
		discTrail = makeSafeTrail(
			outer,
			trA0,
			trA1,
			VFXAssets.Textures.Beam_SlashRibbon,
			ColorSequence.new(goldInner, goldOuter),
			0.26,
			0.78,
			NumberSequence.new(0.08, 1),
			3.8
		)
		discTrail.Enabled = false

		outerDisc = outer
		innerDisc = inner
	end

	session.BindRenderStepped(function(elapsed: number, dt: number)
		local rig = sampleRigOrigin(ctx)
		local headPos = samplePartPos(ctx, "Head", rig, scale)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scale)

		-- 0.15-0.62s: Blazing Solar Flare (Taiyoken) at temples
		if elapsed >= 0.15 and elapsed <= 0.65 then
			local flarePos = headPos + rig.FlatFwd * (0.35 * scale)
			if not solarTriggered then
				solarTriggered = true
				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"KrillinSolarFlareAnchor",
					Enum.PartType.Block,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(flarePos),
					flareWhite,
					Enum.Material.SmoothPlastic,
					1
				)
				solarAnchor = anchor
				solarLight = makeSafeLight(anchor, goldInner, 22 * scale, 1.45)
				solarStarEm = makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_AnimeImpactFlash,
					ColorSequence.new(flareWhite, goldOuter),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 2.4 * scale),
						NumberSequenceKeypoint.new(0.5, 5.4 * scale),
						NumberSequenceKeypoint.new(1, 0.2 * scale),
					}),
					22,
					NumberRange.new(1.5, 5),
					NumberRange.new(0.16, 0.26),
					0.80,
					Vector2.new(180, 180),
					4.0
				)
				solarGlowEm = makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_ImpactStar4,
					ColorSequence.new(flareWhite, goldInner),
					NumberSequence.new(3.8 * scale, 0.5 * scale),
					18,
					NumberRange.new(1, 4),
					NumberRange.new(0.18, 0.28),
					0.78,
					Vector2.new(180, 180),
					3.8
				)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(flarePos, flarePos + rig.FlatFwd),
					VFXAssets.Textures.Detail_Krillin_TaiyokenSunburst,
					10.5 * scale,
					10.5 * scale,
					{
						Name = "KrillinTaiyokenSunburstCard",
						Color = flareWhite,
						DeepRimColor = goldOuter,
						Brightness = 4.2,
						StartScale = 0.70,
						EndScale = 1.45,
						SpinDegPerSec = 90,
						LifeSec = 0.62,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.EmitSpriteBurst(folder, flarePos, VFXAssets.Textures.Ptc_AnimeImpactFlash, 6, {
					Name = "SolarFlareTaiyokenFlash",
					Color = ColorSequence.new(flareWhite, goldInner),
					Size = NumberSequence.new(5.0 * scale, 0),
					Speed = NumberRange.new(3, 11),
					Lifetime = NumberRange.new(0.22, 0.34),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
			end
			if solarAnchor and solarAnchor.Parent then
				solarAnchor.CFrame = CFrame.new(flarePos)
			end
			local activeFlare = elapsed <= 0.48
			if solarStarEm then
				solarStarEm.Enabled = activeFlare
			end
			if solarGlowEm then
				solarGlowEm.Enabled = activeFlare
			end
			if solarLight then
				local fade = 1 - VFXToolkit.SubProgress(elapsed, 0.34, 0.62)
				solarLight.Brightness = 1.40 * fade
			end
		elseif solarTriggered and solarAnchor and solarAnchor.Parent then
			if solarStarEm then
				solarStarEm.Enabled = false
			end
			if solarGlowEm then
				solarGlowEm.Enabled = false
			end
			if solarLight then
				solarLight.Brightness = 0
			end
		end

		-- 0.68-1.35s: Overhead spinning Destructo Disc
		if elapsed >= 0.68 and elapsed < 1.35 then
			local holdPos = rHandPos + Vector3.new(0, 1.35 * scale, 0)
			ensureDiscCreated(holdPos)
			spinAngle += dt * 28
			local growAlpha = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.68, 0.90))
			local pulse = 1 + math.sin(elapsed * 26) * 0.05
			local outerDia = 4.6 * scale * growAlpha * pulse
			local innerDia = 2.8 * scale * growAlpha * pulse

			if outerDisc and outerDisc.Parent then
				outerDisc.Size = Vector3.new(outerDia, 0.22 * scale, outerDia)
				outerDisc.CFrame = CFrame.new(holdPos) * CFrame.Angles(0, spinAngle, 0)
			end
			if innerDisc and innerDisc.Parent then
				innerDisc.Size = Vector3.new(innerDia, 0.28 * scale, innerDia)
				innerDisc.CFrame = CFrame.new(holdPos) * CFrame.Angles(0, -spinAngle * 1.3, 0)
			end
			if discSawOverlay and discSawOverlay.Parent then
				discSawOverlay.Size = Vector3.new(outerDia * 1.15, 0.04, outerDia * 1.15)
				discSawOverlay.CFrame = CFrame.new(holdPos + Vector3.new(0, 0.16 * scale, 0)) * CFrame.Angles(0, spinAngle * 1.1, 0)
			end
		end

		-- 1.35-2.05s: Strictly horizontal (Y=0) Bezier slice through target XZ
		if elapsed >= 1.35 and not discEnded then
			if not discLaunched then
				discLaunched = true
				local floorLaunch = resolveFloorY(ctx, rHandPos)
				local clampedLaunchY = math.clamp(rHandPos.Y, floorLaunch + 2.2 * scale, floorLaunch + 3.4 * scale)
				launchPos = Vector3.new(rHandPos.X, clampedLaunchY, rHandPos.Z)
				ensureDiscCreated(launchPos)

				local flatDelta = Vector3.new(targetGround.X - launchPos.X, 0, targetGround.Z - launchPos.Z)
				local dist = flatDelta.Magnitude
				local horizDir = if flatDelta.Magnitude > 0.05 then flatDelta.Unit else rig.FlatFwd
				local horizRight = Vector3.new(-horizDir.Z, 0, horizDir.X)
				local targetAtLaunchY = Vector3.new(targetGround.X, launchPos.Y, targetGround.Z)
				local arcLat = math.clamp(dist * 0.34, 4.0, 9.5) * scale

				-- C1-continuous strictly level (Y = launchPos.Y) Bezier segments:
				-- Segment A (u in [0, 0.74]) sweeps right then slices cleanly into targetAtLaunchY
				-- Segment B (u in [0.74, 1]) slices through targetAtLaunchY along exit tangent
				bezierA0 = launchPos
				bezierA1 = launchPos + horizDir * (dist * 0.30) + horizRight * arcLat
				bezierA2 = targetAtLaunchY - horizDir * (dist * 0.22) + horizRight * (arcLat * 0.35)
				bezierA3 = targetAtLaunchY

				local entryTan = (bezierA3 - bezierA2)
				local exitDir = if entryTan.Magnitude > 0.05 then entryTan.Unit else horizDir
				local passLen = 9.5 * scale
				bezierB0 = targetAtLaunchY
				bezierB1 = targetAtLaunchY + exitDir * (passLen * 0.35)
				bezierB2 = targetAtLaunchY + horizDir * (passLen * 0.72) - horizRight * (1.2 * scale)
				bezierB3 = targetAtLaunchY + horizDir * passLen - horizRight * (2.2 * scale)

				if discTrail then
					discTrail.Enabled = true
				end

				-- Curved Beam_SlashRibbon linking launch arc to the flying disc
				local rStart = VFXToolkit.MakeSafePart(
					folder,
					"DiscRibbonStart",
					Enum.PartType.Ball,
					Vector3.new(0.15, 0.15, 0.15),
					CFrame.lookAt(launchPos, launchPos + Vector3.new(bezierA1.X - launchPos.X, 0, bezierA1.Z - launchPos.Z)),
					goldOuter,
					Enum.Material.SmoothPlastic,
					1
				)
				local rEnd = VFXToolkit.MakeSafePart(
					folder,
					"DiscRibbonEnd",
					Enum.PartType.Ball,
					Vector3.new(0.15, 0.15, 0.15),
					rStart.CFrame,
					goldOuter,
					Enum.Material.SmoothPlastic,
					1
				)
				local a0 = Instance.new("Attachment")
				a0.Parent = rStart
				local a1 = Instance.new("Attachment")
				a1.Parent = rEnd
				local rBeam = makeSafeBeam(
					rStart,
					a0,
					a1,
					VFXAssets.Textures.Detail_Krillin_KienzanArcTrail,
					ColorSequence.new(goldInner, goldOuter),
					3.6 * scale,
					4.4 * scale,
					0.80,
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.80),
						NumberSequenceKeypoint.new(0.5, 0.16),
						NumberSequenceKeypoint.new(1, 0.06),
					}),
					4.2
				)
				rBeam.TextureMode = Enum.TextureMode.Stretch
				rBeam.CurveSize0 = arcLat * 0.65
				rBeam.CurveSize1 = -arcLat * 0.25
				ribbonStartAnchor = rStart
				ribbonEndAnchor = rEnd
				ribbonBeam = rBeam
			end

			local u = clamp01((elapsed - 1.35) / 0.70)
			local curPos: Vector3
			local curTan: Vector3
			local splitU = 0.74
			if u <= splitU then
				local segU = u / splitU
				curPos = cubicBezier(bezierA0, bezierA1, bezierA2, bezierA3, segU)
				curTan = cubicBezierTangent(bezierA0, bezierA1, bezierA2, bezierA3, segU)
			else
				local segU = (u - splitU) / (1 - splitU)
				curPos = cubicBezier(bezierB0, bezierB1, bezierB2, bezierB3, segU)
				curTan = cubicBezierTangent(bezierB0, bezierB1, bezierB2, bezierB3, segU)
			end
			-- Strictly level Y = launchPos.Y
			curPos = Vector3.new(curPos.X, launchPos.Y, curPos.Z)
			local flatTan = Vector3.new(curTan.X, 0, curTan.Z)
			local tanDir = if flatTan.Magnitude > 0.01 then flatTan.Unit else rig.FlatFwd

			spinAngle += dt * 40
			local discScaleFly = 5.2 * scale
			local fadeT = VFXToolkit.SubProgress(u, 0.82, 1.0)
			local discTransOuter = lerpNum(0.14, 1, fadeT)
			local discTransInner = lerpNum(0.20, 1, fadeT)

			if outerDisc and outerDisc.Parent then
				outerDisc.Size = Vector3.new(discScaleFly, 0.22 * scale, discScaleFly)
				outerDisc.CFrame = CFrame.new(curPos) * CFrame.Angles(0, spinAngle, 0)
				outerDisc.Transparency = discTransOuter
			end
			if innerDisc and innerDisc.Parent then
				innerDisc.Size = Vector3.new(discScaleFly * 0.62, 0.28 * scale, discScaleFly * 0.62)
				innerDisc.CFrame = CFrame.new(curPos) * CFrame.Angles(0, -spinAngle * 1.4, 0)
				innerDisc.Transparency = discTransInner
			end
			if discSawOverlay and discSawOverlay.Parent then
				discSawOverlay.Size = Vector3.new(discScaleFly * 1.18, 0.04, discScaleFly * 1.18)
				discSawOverlay.CFrame = CFrame.new(curPos + Vector3.new(0, 0.16 * scale, 0)) * CFrame.Angles(0, spinAngle * 1.15, 0)
				if discSawDecTop then discSawDecTop.Transparency = lerpNum(0.04, 1, fadeT) end
				if discSawDecBot then discSawDecBot.Transparency = lerpNum(0.04, 1, fadeT) end
			end
			if discHighlight and discHighlight.Parent then
				discHighlight.FillTransparency = lerpNum(0.88, 1, fadeT)
				discHighlight.OutlineTransparency = lerpNum(0.18, 1, fadeT)
				if fadeT >= 1 then
					discHighlight:Destroy()
					discHighlight = nil
				end
			end
			if discLight then
				discLight.Brightness = 1.30 * (1 - fadeT)
			end
			if ribbonEndAnchor and ribbonEndAnchor.Parent then
				ribbonEndAnchor.CFrame = CFrame.lookAt(curPos, curPos + tanDir)
			end
			if ribbonStartAnchor and ribbonStartAnchor.Parent then
				local trailTail = curPos - tanDir * math.min((curPos - launchPos).Magnitude, 14 * scale)
				local tailPos = Vector3.new(trailTail.X, launchPos.Y, trailTail.Z)
				ribbonStartAnchor.CFrame = CFrame.lookAt(tailPos, tailPos + tanDir)
			end

			-- Tangent sparks, Canon_KienzanSawDisc slice burst & Sakuga hit flash upon slicing target XZ
			if u >= splitU and not targetSliced then
				targetSliced = true
				local hitPos = Vector3.new(targetGround.X, launchPos.Y, targetGround.Z)
				VFXToolkit.SpawnSakugaHitFlash(folder, hitPos, goldOuter, 1.85 * scale)
				VFXToolkit.SpawnLightningArcs(folder, hitPos - tanDir * (6 * scale), hitPos + tanDir * (6 * scale), {
					ArcCount = 3,
					Color = goldOuter,
					CoreColor = flareWhite,
					Width = 0.85 * scale,
					Jitter = 1.65 * scale,
					LifeSec = 0.24,
					Segments = 8,
				})
				VFXToolkit.SpawnCleanGroundImpact(folder, targetGround, {
					Radius = 9.5 * scale,
					PrimaryColor = goldOuter,
					SecondaryColor = goldInner,
					LifeSec = 1.10,
					RockCount = 7,
					WithCrater = false,
					WithScorch = true,
				})
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(hitPos, hitPos + tanDir) * CFrame.Angles(math.rad(-76), 0, 0),
					VFXAssets.Textures.Detail_Krillin_CleanSliceCut,
					22 * scale,
					14 * scale,
					{
						Name = "KrillinCleanSliceCutCard",
						Color = goldInner,
						DeepRimColor = deepBronze,
						CrossPlanes = true,
						Brightness = 4.2,
						StartScale = 0.72,
						EndScale = 1.32,
						LifeSec = 0.78,
						StartTransparency = 0.04,
					}
				)
				VFXToolkit.EmitSpriteBurst(folder, hitPos, VFXAssets.Textures.Canon_KienzanSawDisc, 1, {
					Name = "KienzanSliceDiscBurst_Deep",
					Color = ColorSequence.new(goldOuter, deepBronze),
					Size = NumberSequence.new(4.5 * scale, 13.5 * scale),
					Speed = NumberRange.new(0.2, 0.6),
					Lifetime = NumberRange.new(0.26, 0.34),
					LightEmission = 0.26,
					Brightness = 2.6,
				})
				VFXToolkit.EmitSpriteBurst(folder, hitPos, VFXAssets.Textures.Canon_KienzanSawDisc, 1, {
					Name = "KienzanSliceDiscBurst_Vivid",
					Color = ColorSequence.new(goldInner, goldOuter),
					Size = NumberSequence.new(4.2 * scale, 12.8 * scale),
					Speed = NumberRange.new(0.2, 0.6),
					Lifetime = NumberRange.new(0.24, 0.30),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(3.2 * scale, 0.26 * scale, 3.2 * scale),
					CFrame.new(hitPos),
					goldOuter,
					Enum.Material.Neon,
					0.14,
					0.38,
					{
						Size = Vector3.new(17.5 * scale, 0.14 * scale, 17.5 * scale),
						Transparency = 1,
					}
				)
				local spAnchor = VFXToolkit.EmitSpriteBurst(folder, hitPos, VFXAssets.Textures.Ptc_ImpactStarBurst, 14, {
					Name = "DestructoSliceSparks",
					Color = ColorSequence.new(flareWhite, goldOuter),
					Size = NumberSequence.new(1.8 * scale, 0),
					Speed = NumberRange.new(18 * scale, 38 * scale),
					Lifetime = NumberRange.new(0.22, 0.40),
					SpreadAngle = Vector2.new(42, 18),
					LightEmission = 0.80,
					Brightness = 3.8,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
				})
				spAnchor.CFrame = CFrame.lookAt(hitPos, hitPos + tanDir) * CFrame.Angles(math.rad(-90), 0, 0)
				local stAnchor = VFXToolkit.EmitSpriteBurst(folder, hitPos, VFXAssets.Textures.Ptc_SparkStreak, 14, {
					Name = "DestructoTangentStreaks",
					Color = ColorSequence.new(goldInner, goldOuter),
					Size = NumberSequence.new(1.6 * scale, 0),
					Speed = NumberRange.new(22 * scale, 44 * scale),
					Lifetime = NumberRange.new(0.20, 0.36),
					SpreadAngle = Vector2.new(30, 16),
					LightEmission = 0.80,
					Brightness = 4.0,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
				})
				stAnchor.CFrame = CFrame.lookAt(hitPos, hitPos + tanDir) * CFrame.Angles(math.rad(-90), 0, 0)
			end

			if u >= 1 then
				discEnded = true
				if discSparks then
					discSparks.Enabled = false
				end
				if discTrail then
					discTrail.Enabled = false
				end
				if ribbonBeam then
					ribbonBeam.Enabled = false
				end
			end
		end
	end)
end

-- ============================================================================
-- 2. DB_Yamcha (Master Roshi): Evil Containment Wave / Mafuba (Duration = 2.60s)
-- ============================================================================
local ROSHI_DURATION = 2.60

local function computeRoshiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local breath = math.sin(t * 7.8) * liveW

	local poseTurtleStance = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.38, 0),
		Root = Vector3.new(6, 0, 0),
		Waist = Vector3.new(-8 + breath * 1.5, 0, 0),
		Neck = Vector3.new(8, 0, 0),
		LeftShoulder = Vector3.new(-18, 12, -24),
		RightShoulder = Vector3.new(-18, -12, 24),
		LeftElbow = Vector3.new(108, 0, 0),
		RightElbow = Vector3.new(108, 0, 0),
		LeftWrist = Vector3.new(15, 0, 10),
		RightWrist = Vector3.new(15, 0, -10),
		LeftHip = Vector3.new(30, 16, -24),
		RightHip = Vector3.new(30, -16, 24),
		LeftKnee = Vector3.new(-48, 0, 0),
		RightKnee = Vector3.new(-48, 0, 0),
		LeftAnkle = Vector3.new(18, 0, 0),
		RightAnkle = Vector3.new(18, 0, 0),
	})

	-- Counter-clockwise swirling arms during 0.65-1.65s:
	-- Right hand at theta, Left hand at theta + pi; +Z = right, +X = up
	local swirlTheta = math.clamp(t - 0.65, 0, 1.0) * 9.8
	local rHx = math.cos(swirlTheta)
	local rVy = math.sin(swirlTheta)
	local lHx = math.cos(swirlTheta + math.pi)
	local lVy = math.sin(swirlTheta + math.pi)

	local poseSwirl = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.32, 0),
		Root = Vector3.new(4, 0, 0),
		Waist = Vector3.new(-10 + rVy * 4, rHx * 9, rHx * 4),
		Neck = Vector3.new(10, -rHx * 6, 0),
		RightShoulder = Vector3.new(90 + rVy * 28, -rHx * 10, 14 + rHx * 26),
		LeftShoulder = Vector3.new(90 + lVy * 28, -lHx * 10, -14 + lHx * 26),
		RightElbow = Vector3.new(22 + rVy * 8, 0, 0),
		LeftElbow = Vector3.new(22 + lVy * 8, 0, 0),
		RightWrist = Vector3.new(24, 0, -14),
		LeftWrist = Vector3.new(24, 0, 14),
		LeftHip = Vector3.new(32, 14, -20),
		RightHip = Vector3.new(26, -14, 20),
		LeftKnee = Vector3.new(-46, 0, 0),
		RightKnee = Vector3.new(-40, 0, 0),
		LeftAnkle = Vector3.new(14, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	local poseSealSlam = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.38, 0),
		Root = Vector3.new(-6, 0, 0),
		Waist = Vector3.new(-24, 0, 0),
		Neck = Vector3.new(20, 0, 0),
		LeftShoulder = Vector3.new(36, 10, -12),
		RightShoulder = Vector3.new(36, -10, 12),
		LeftElbow = Vector3.new(28, 0, 0),
		RightElbow = Vector3.new(28, 0, 0),
		LeftWrist = Vector3.new(-35, 0, 8),
		RightWrist = Vector3.new(-35, 0, -8),
		LeftHip = Vector3.new(38, 12, -16),
		RightHip = Vector3.new(22, -12, 16),
		LeftKnee = Vector3.new(-48, 0, 0),
		RightKnee = Vector3.new(-34, 0, 0),
		LeftAnkle = Vector3.new(14, 0, 0),
		RightAnkle = Vector3.new(12, 0, 0),
	})

	local beardStroke = math.sin(t * 11.0) * 4.5 * liveW
	local posePoisedStroke = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.06, 0),
		Root = Vector3.new(0, -6, 0),
		Waist = Vector3.new(4 + breath * 1.2, -8, 0),
		Neck = Vector3.new(-4, 10, 0),
		RightShoulder = Vector3.new(66 + beardStroke, -12, -24),
		RightElbow = Vector3.new(112 - beardStroke * 0.6, 0, 0),
		RightWrist = Vector3.new(14, -18, 0),
		LeftShoulder = Vector3.new(-16, 12, -16),
		LeftElbow = Vector3.new(78, 0, 0),
		LeftWrist = Vector3.new(10, 0, 0),
		LeftHip = Vector3.new(8, 6, -6),
		RightHip = Vector3.new(-4, -6, 6),
		LeftKnee = Vector3.new(-12, 0, 0),
		RightKnee = Vector3.new(-8, 0, 0),
		LeftAnkle = Vector3.new(4, 0, 0),
		RightAnkle = Vector3.new(4, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local lungeZ = 0.9

	if t <= 0.65 then
		pose = poseTurtleStance
		lungeZ = 0.9
	elseif t <= 1.65 then
		local blendIn = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.65, 0.84))
		pose = VFXToolkit.LerpPose(poseTurtleStance, poseSwirl, blendIn)
		lungeZ = lerpNum(0.9, -0.85, blendIn)
	elseif t <= 1.92 then
		local slamAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.65, 1.84))
		pose = VFXToolkit.LerpPose(poseSwirl, poseSealSlam, slamAlpha)
		lungeZ = lerpNum(-0.85, -1.0, slamAlpha)
	else
		local recAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.92, 2.24))
		pose = VFXToolkit.LerpPose(poseSealSlam, posePoisedStroke, recAlpha)
		lungeZ = lerpNum(-1.0, 0, recAlpha)
	end

	return finalizePose(pose, 0, lungeZ, t, safeDur, rigScale)
end

local function playRoshiVFX(ctx: any)
	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	local scale = math.max(0.25, ctx.RigScale or 1)
	local session = createSkillSession(ctx, "DB_Yamcha_MafubaVFX", ROSHI_DURATION)
	local folder = session.Folder

	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 22 * scale, 60)

	local deepForestJade = Color3.fromRGB(0, 85, 48)
	local emerald = Color3.fromRGB(0, 225, 135)
	local mint = Color3.fromRGB(95, 245, 175)
	local paleMint = Color3.fromRGB(195, 255, 225)

	-- Phase 1: White-emerald shoulder steam (0.20 - 0.65s)
	local steamSpawned = false
	local lSteamAnchor: Part? = nil
	local rSteamAnchor: Part? = nil
	local lSteamEm: ParticleEmitter? = nil
	local rSteamEm: ParticleEmitter? = nil
	local lGlowEm: ParticleEmitter? = nil
	local rGlowEm: ParticleEmitter? = nil

	-- Phase 2: Tornado + 5 helical Beam_EnergySpiral strands + rotating ground seal (0.65 - 2.10s)
	local vortexSpawned = false
	local outerTornado: BasePart? = nil
	local innerTornado: BasePart? = nil
	local vortexHighlight: Highlight? = nil
	local vortexLight: PointLight? = nil
	local vortexStars: ParticleEmitter? = nil
	local sealPlate: Part? = nil

	type HelixStrand = {
		HandSide: number,
		StartAnchor: Part,
		EndAnchor: Part,
		Beam: Beam,
		Phase: number,
	}
	local helixStrands: { HelixStrand } = {}
	local slamTriggered = false

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local torsoPos = samplePartPos(ctx, "UpperTorso", rig, scale)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scale)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scale)

		-- 0.20-0.65s: White-emerald shoulder steam
		if elapsed >= 0.20 and elapsed <= 0.72 then
			local lShoulderPos = torsoPos - rig.FlatRight * (1.25 * scale) + Vector3.new(0, 0.55 * scale, 0)
			local rShoulderPos = torsoPos + rig.FlatRight * (1.25 * scale) + Vector3.new(0, 0.55 * scale, 0)
			if not steamSpawned then
				steamSpawned = true
				local la = VFXToolkit.MakeSafePart(folder, "RoshiSteamL", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(lShoulderPos), paleMint, Enum.Material.SmoothPlastic, 1)
				local ra = VFXToolkit.MakeSafePart(folder, "RoshiSteamR", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(rShoulderPos), paleMint, Enum.Material.SmoothPlastic, 1)
				lSteamAnchor = la
				rSteamAnchor = ra
				lSteamEm = makeContinuousEmitter(la, VFXAssets.Textures.Ptc_AnimeSmokeCloud, ColorSequence.new(paleMint, mint), NumberSequence.new(1.1 * scale, 2.8 * scale), 18, NumberRange.new(3 * scale, 7 * scale), NumberRange.new(0.25, 0.45), 0.42, Vector2.new(45, 45))
				rSteamEm = makeContinuousEmitter(ra, VFXAssets.Textures.Ptc_AnimeSmokeCloud, ColorSequence.new(paleMint, mint), NumberSequence.new(1.1 * scale, 2.8 * scale), 18, NumberRange.new(3 * scale, 7 * scale), NumberRange.new(0.25, 0.45), 0.42, Vector2.new(45, 45))
				lGlowEm = makeContinuousEmitter(la, VFXAssets.Textures.Ptc_SoftGlowOrb, ColorSequence.new(paleMint, emerald), NumberSequence.new(1.2 * scale, 0), 12, NumberRange.new(2 * scale, 5 * scale), NumberRange.new(0.22, 0.36), 0.58)
				rGlowEm = makeContinuousEmitter(ra, VFXAssets.Textures.Ptc_SoftGlowOrb, ColorSequence.new(paleMint, emerald), NumberSequence.new(1.2 * scale, 0), 12, NumberRange.new(2 * scale, 5 * scale), NumberRange.new(0.22, 0.36), 0.58)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(torsoPos + Vector3.new(0, 1.6 * scale, 0), torsoPos + Vector3.new(0, 1.6 * scale, 0) + rig.FlatFwd),
					VFXAssets.Textures.Detail_Roshi_TurtleAuraSteam,
					10 * scale,
					9 * scale,
					{
						Name = "RoshiTurtleAuraSteamCard",
						Color = paleMint,
						DeepRimColor = emerald,
						Brightness = 3.8,
						StartScale = 0.74,
						EndScale = 1.28,
						LifeSec = 0.65,
						StartTransparency = 0.06,
					}
				)
			end
			if lSteamAnchor and lSteamAnchor.Parent then
				lSteamAnchor.CFrame = CFrame.new(lShoulderPos)
			end
			if rSteamAnchor and rSteamAnchor.Parent then
				rSteamAnchor.CFrame = CFrame.new(rShoulderPos)
			end
			local steamOn = elapsed <= 0.64
			if lSteamEm then lSteamEm.Enabled = steamOn end
			if rSteamEm then rSteamEm.Enabled = steamOn end
			if lGlowEm then lGlowEm.Enabled = steamOn end
			if rGlowEm then rGlowEm.Enabled = steamOn end
		elseif steamSpawned then
			if lSteamEm then lSteamEm.Enabled = false end
			if rSteamEm then rSteamEm.Enabled = false end
			if lGlowEm then lGlowEm.Enabled = false end
			if rGlowEm then rGlowEm.Enabled = false end
		end

		-- 0.65-2.10s: Rich Emerald-White Mesh_VortexTornado + 6 Beam_EnergySpiral strands + Canon_MafubaSealTalisman
		if elapsed >= 0.65 and elapsed <= 2.15 then
			if not vortexSpawned then
				vortexSpawned = true
				sealPlate = VFXToolkit.SpawnDecalPlate(
					folder,
					"MafubaSealTalismanPlate",
					VFXAssets.Textures.Canon_MafubaSealTalisman,
					targetGround + Vector3.new(0, 0.05, 0),
					22.0 * scale,
					emerald,
					0.04,
					1.95,
					0
				)
				VFXToolkit.SpawnDecalPlate(
					folder,
					"MafubaSealFissureBase",
					VFXAssets.Textures.Ground_EnergyFissureGlow,
					targetGround + Vector3.new(0, 0.03, 0),
					20.5 * scale,
					deepForestJade,
					0.10,
					1.95,
					22
				)

				local oTorn = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(2.0 * scale, 2.0 * scale, 2.0 * scale),
					CFrame.new(targetGround + Vector3.new(0, 1.0 * scale, 0)),
					deepForestJade,
					Enum.Material.ForceField,
					0.14
				)
				local iTorn = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(1.4 * scale, 2.2 * scale, 1.4 * scale),
					CFrame.new(targetGround + Vector3.new(0, 1.1 * scale, 0)),
					emerald,
					Enum.Material.Neon,
					0.24
				)
				vortexHighlight = makeSafeHighlight(oTorn, deepForestJade, 0.88, paleMint, 0.08)
				vortexLight = makeSafeLight(oTorn, emerald, 24 * scale, 1.45)
				vortexStars = makeContinuousEmitter(
					oTorn,
					VFXAssets.Textures.Ptc_SparkleStar,
					ColorSequence.new(paleMint, emerald),
					NumberSequence.new(0.95 * scale, 0),
					30,
					NumberRange.new(7 * scale, 16 * scale),
					NumberRange.new(0.32, 0.58),
					0.80,
					Vector2.new(55, 55),
					3.8
				)
				vortexStars.Acceleration = Vector3.new(0, 14 * scale, 0)

				outerTornado = oTorn
				innerTornado = iTorn

				-- 6 vivid helical Beam_EnergySpiral ribbons linking Roshi's palms into the tornado
				for i = 1, 6 do
					local handSide = if i % 2 == 1 then -1 else 1
					local startPos = if handSide < 0 then lHandPos else rHandPos
					local sA = VFXToolkit.MakeSafePart(folder, "MafubaStrandStart_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(startPos), mint, Enum.Material.SmoothPlastic, 1)
					local eA = VFXToolkit.MakeSafePart(folder, "MafubaStrandEnd_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(targetGround + Vector3.new(0, 6 * scale, 0)), mint, Enum.Material.SmoothPlastic, 1)
					local a0 = Instance.new("Attachment")
					a0.Parent = sA
					local a1 = Instance.new("Attachment")
					a1.Parent = eA
					local strandBeam = makeSafeBeam(
						sA,
						a0,
						a1,
						VFXAssets.Textures.Detail_Roshi_MafubaVortexStream,
						ColorSequence.new(paleMint, emerald),
						2.0 * scale,
						2.6 * scale,
						0.80,
						NumberSequence.new(0.06),
						4.0
					)
					strandBeam.TextureLength = 10
					strandBeam.TextureSpeed = 5.4
					strandBeam.Segments = 24
					table.insert(helixStrands, {
						HandSide = handSide,
						StartAnchor = sA,
						EndAnchor = eA,
						Beam = strandBeam,
						Phase = (i - 1) * (math.pi * 2 / 6),
					})
				end
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.new(targetGround + Vector3.new(0, 7.2 * scale, 0)),
					VFXAssets.Textures.Detail_Roshi_MafubaVortexStream,
					12 * scale,
					16 * scale,
					{
						Name = "RoshiMafubaVortexCard",
						Color = mint,
						DeepRimColor = deepForestJade,
						CrossPlanes = true,
						Brightness = 4.0,
						StartScale = 0.72,
						EndScale = 1.18,
						SpinDegPerSec = 140,
						LifeSec = 1.42,
						StartTransparency = 0.08,
					}
				)
			end

			local growAlpha = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.65, 0.96))
			local slamAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.70, 2.08))

			local curDia = lerpNum(2.2, 9.6, growAlpha) * scale
			local curH = lerpNum(2.5, 14.2, growAlpha) * scale
			local curTransOuter = 0.30
			local curTransInner = 0.38

			if slamAlpha > 0 then
				-- Compress down into the sealing circle on wrist snap
				local flare = math.sin(slamAlpha * math.pi) * 2.8 * scale
				curDia = lerpNum(9.6 * scale, 3.2 * scale, slamAlpha) + flare
				curH = lerpNum(14.2 * scale, 1.8 * scale, slamAlpha)
				local fade = VFXToolkit.SubProgress(slamAlpha, 0.45, 1.0)
				curTransOuter = lerpNum(0.30, 1, fade)
				curTransInner = lerpNum(0.38, 1, fade)
			end

			local spinSpin = (elapsed - 0.65) * 11.5
			if outerTornado and outerTornado.Parent then
				outerTornado.Size = Vector3.new(curDia, curH, curDia)
				outerTornado.CFrame = CFrame.new(targetGround.X, targetGround.Y + curH * 0.5, targetGround.Z)
					* CFrame.Angles(0, spinSpin, 0)
				outerTornado.Transparency = curTransOuter
			end
			if innerTornado and innerTornado.Parent then
				innerTornado.Size = Vector3.new(curDia * 0.68, curH * 1.04, curDia * 0.68)
				innerTornado.CFrame = CFrame.new(targetGround.X, targetGround.Y + curH * 0.52, targetGround.Z)
					* CFrame.Angles(0, spinSpin * 1.45, 0)
				innerTornado.Transparency = curTransInner
			end
			if sealPlate and sealPlate.Parent then
				sealPlate.CFrame = CFrame.new(targetGround + Vector3.new(0, 0.05, 0))
					* CFrame.Angles(0, (elapsed - 0.65) * 2.8, 0)
			end
			if vortexHighlight and vortexHighlight.Parent then
				vortexHighlight.FillTransparency = lerpNum(0.89, 1, slamAlpha)
				vortexHighlight.OutlineTransparency = lerpNum(0.24, 1, slamAlpha)
			end
			if vortexLight then
				vortexLight.Brightness = 1.38 * (1 - VFXToolkit.SubProgress(elapsed, 1.80, 2.10))
			end
			if vortexStars then
				vortexStars.Enabled = elapsed < 1.85
			end

			local strandFade = VFXToolkit.SubProgress(elapsed, 1.82, 2.08)
			for _, st in ipairs(helixStrands) do
				local handOrigin = if st.HandSide < 0 then lHandPos else rHandPos
				local orbAng = spinSpin * 0.9 + st.Phase
				local rimR = curDia * 0.44
				local rimY = lerpNum(curH * 0.62, 0.45 * scale, slamAlpha)
				local rimPos = targetGround + Vector3.new(math.cos(orbAng) * rimR, rimY, math.sin(orbAng) * rimR)

				if st.StartAnchor.Parent then
					st.StartAnchor.CFrame = CFrame.new(handOrigin)
				end
				if st.EndAnchor.Parent then
					st.EndAnchor.CFrame = CFrame.new(rimPos)
				end
				if st.Beam.Parent then
					local amp = (3.4 * scale) * (1 - slamAlpha * 0.7)
					st.Beam.CurveSize0 = math.sin(elapsed * 8.5 + st.Phase) * amp
					st.Beam.CurveSize1 = math.cos(elapsed * 8.5 + st.Phase) * amp
					st.Beam.Transparency = NumberSequence.new(lerpNum(0.16, 1, strandFade))
					if elapsed >= 2.08 then
						st.Beam.Enabled = false
					end
				end
			end
		elseif vortexSpawned then
			if outerTornado and outerTornado.Parent then outerTornado.Transparency = 1 end
			if innerTornado and innerTornado.Parent then innerTornado.Transparency = 1 end
			if vortexHighlight and vortexHighlight.Parent then
				vortexHighlight:Destroy()
				vortexHighlight = nil
			end
			if vortexLight then vortexLight.Brightness = 0 end
			if vortexStars then vortexStars.Enabled = false end
			for _, st in ipairs(helixStrands) do
				if st.Beam.Parent then st.Beam.Enabled = false end
			end
		end

		-- 1.70-2.35s: Sealing wrist-snap impact burst + CleanGroundImpact + Mafuba seal flash
		if elapsed >= 1.70 and not slamTriggered then
			slamTriggered = true
			VFXToolkit.SpawnDecalPlate(
				folder,
				"RoshiContainmentUrnSigilPlate",
				VFXAssets.Textures.Detail_Roshi_ContainmentUrnSigil,
				targetGround + Vector3.new(0, 0.08, 0),
				24 * scale,
				emerald,
				0.04,
				1.35,
				0
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 1.8 * scale, 0), emerald, 1.75 * scale)
			VFXToolkit.SpawnLightningArcs(folder, lHandPos, targetGround + Vector3.new(0, 2.5 * scale, 0), {
				ArcCount = 2,
				Color = emerald,
				CoreColor = paleMint,
				Width = 0.82 * scale,
				Jitter = 2.0 * scale,
				LifeSec = 0.28,
				Segments = 8,
			})
			VFXToolkit.SpawnLightningArcs(folder, rHandPos, targetGround + Vector3.new(0, 2.5 * scale, 0), {
				ArcCount = 2,
				Color = emerald,
				CoreColor = paleMint,
				Width = 0.82 * scale,
				Jitter = 2.0 * scale,
				LifeSec = 0.28,
				Segments = 8,
			})
			VFXToolkit.SpawnCleanGroundImpact(folder, targetGround, {
				Radius = 11.5 * scale,
				PrimaryColor = emerald,
				SecondaryColor = deepForestJade,
				LifeSec = 1.35,
				RockCount = 8,
				WithCrater = true,
				WithScorch = true,
			})
			VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.55, 0), VFXAssets.Textures.Ptc_ShockRingDust, 10, {
				Name = "MafubaSealDust",
				Color = ColorSequence.new(mint, deepForestJade),
				Size = NumberSequence.new(4.2 * scale, 11.5 * scale),
				Speed = NumberRange.new(10 * scale, 22 * scale),
				Lifetime = NumberRange.new(0.34, 0.58),
				SpreadAngle = Vector2.new(82, 82),
				LightEmission = 0.28,
				Brightness = 2.6,
			})
			VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.85, 0), VFXAssets.Textures.Ptc_ImpactStarBurst, 14, {
				Name = "MafubaSealSparks",
				Color = ColorSequence.new(paleMint, emerald),
				Size = NumberSequence.new(2.6 * scale, 0),
				Speed = NumberRange.new(14 * scale, 32 * scale),
				Lifetime = NumberRange.new(0.24, 0.46),
				SpreadAngle = Vector2.new(150, 150),
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end
	end)
end

-- ============================================================================
-- 3. DB_Tien: Neo Tri-Beam / Shin Kikoho (Duration = 2.70s)
-- ============================================================================
local TIEN_DURATION = 2.70

local function computeTienPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local microTension = math.sin(t * 25.0) * liveW
	local breath = math.sin(t * 6.5) * liveW

	local poseCrouchSpring = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.34, 0),
		Root = Vector3.new(-10, 0, 0),
		Waist = Vector3.new(-18, 0, 0),
		Neck = Vector3.new(14, 0, 0),
		LeftShoulder = Vector3.new(34, 10, -20),
		RightShoulder = Vector3.new(34, -10, 20),
		LeftElbow = Vector3.new(72, 0, 0),
		RightElbow = Vector3.new(72, 0, 0),
		LeftHip = Vector3.new(42, 6, -8),
		RightHip = Vector3.new(42, -6, 8),
		LeftKnee = Vector3.new(-54, 0, 0),
		RightKnee = Vector3.new(-54, 0, 0),
		LeftAnkle = Vector3.new(14, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	-- Triangular aim frame above brow looking downward at target
	local poseTriFrame = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(-10, 0, 0),
		Waist = Vector3.new(-24 + microTension * 1.1, 0, 0),
		Neck = Vector3.new(14, 0, 0),
		LeftShoulder = Vector3.new(124 + microTension * 1.4, 14, 24),
		RightShoulder = Vector3.new(124 + microTension * 1.4, -14, -24),
		LeftElbow = Vector3.new(102, 0, 16),
		RightElbow = Vector3.new(102, 0, -16),
		LeftWrist = Vector3.new(22, 18, -28),
		RightWrist = Vector3.new(22, -18, 28),
		LeftHip = Vector3.new(28, 4, -8),
		RightHip = Vector3.new(12, -4, 8),
		LeftKnee = Vector3.new(-42, 0, 0),
		RightKnee = Vector3.new(-26, 0, 0),
		LeftAnkle = Vector3.new(12, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	local poseBeatSnap = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(-12, 0, 0),
		Waist = Vector3.new(-32, 0, 0),
		Neck = Vector3.new(18, 0, 0),
		LeftShoulder = Vector3.new(100, 12, 18),
		RightShoulder = Vector3.new(100, -12, -18),
		LeftElbow = Vector3.new(54, 0, 12),
		RightElbow = Vector3.new(54, 0, -12),
		LeftWrist = Vector3.new(30, 16, -24),
		RightWrist = Vector3.new(30, -16, 24),
		LeftHip = Vector3.new(22, 4, -8),
		RightHip = Vector3.new(8, -4, 8),
		LeftKnee = Vector3.new(-36, 0, 0),
		RightKnee = Vector3.new(-22, 0, 0),
		LeftAnkle = Vector3.new(10, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	local poseRecoilBack = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(6, 0, 0),
		Waist = Vector3.new(-14 + microTension * 1.2, 0, 0),
		Neck = Vector3.new(12, 0, 0),
		LeftShoulder = Vector3.new(132, 14, 24),
		RightShoulder = Vector3.new(132, -14, -24),
		LeftElbow = Vector3.new(106, 0, 16),
		RightElbow = Vector3.new(106, 0, -16),
		LeftWrist = Vector3.new(18, 18, -28),
		RightWrist = Vector3.new(18, -18, 28),
		LeftHip = Vector3.new(34, 4, -8),
		RightHip = Vector3.new(18, -4, 8),
		LeftKnee = Vector3.new(-48, 0, 0),
		RightKnee = Vector3.new(-30, 0, 0),
		LeftAnkle = Vector3.new(12, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	local poseDescentGuard = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(0, 0, 0),
		Waist = Vector3.new(-6 + breath * 1.5, 0, 0),
		Neck = Vector3.new(6, 0, 0),
		LeftShoulder = Vector3.new(42 + breath * 1.2, 10, -16),
		RightShoulder = Vector3.new(42 + breath * 1.2, -10, 16),
		LeftElbow = Vector3.new(82, 0, 0),
		RightElbow = Vector3.new(82, 0, 0),
		LeftHip = Vector3.new(14, 4, -4),
		RightHip = Vector3.new(-8, -4, 4),
		LeftKnee = Vector3.new(-22, 0, 0),
		RightKnee = Vector3.new(-14, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose = poseTriFrame
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.16 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0, 0.16))
		pose = poseCrouchSpring
		hoverY = 0.2 * a
		lungeZ = 0.35 * a
	elseif t <= 0.75 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.16, 0.75))
		pose = VFXToolkit.LerpPose(poseCrouchSpring, poseTriFrame, a)
		hoverY = lerpNum(0.2, 3.2, a)
		lungeZ = lerpNum(0.35, 1.2, a)
	elseif t <= 1.95 then
		-- 3 distinct recoil-kicking blasts at 0.85s, 1.30s, 1.75s
		local beats = {
			{ Time = 0.85, H0 = 3.20, H1 = 3.75, L0 = 1.2, L1 = 1.8 },
			{ Time = 1.30, H0 = 3.75, H1 = 4.15, L0 = 1.8, L1 = 2.3 },
			{ Time = 1.75, H0 = 4.15, H1 = 4.55, L0 = 2.3, L1 = 2.8 },
		}
		hoverY = 3.20 + math.sin(t * 7.5) * 0.08 * liveW
		lungeZ = 1.20
		pose = poseTriFrame

		for _, b in ipairs(beats) do
			local bT = b.Time
			if t >= bT - 0.05 and t < bT + 0.04 then
				local s = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, bT - 0.05, bT + 0.04))
				pose = VFXToolkit.LerpPose(poseTriFrame, poseBeatSnap, s)
				hoverY = b.H0
				lungeZ = b.L0
				break
			elseif t >= bT + 0.04 and t < bT + 0.19 then
				local k = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, bT + 0.04, bT + 0.19))
				pose = VFXToolkit.LerpPose(poseBeatSnap, poseRecoilBack, k)
				hoverY = lerpNum(b.H0, b.H1, k)
				lungeZ = lerpNum(b.L0, b.L1, k)
				break
			elseif t >= bT + 0.19 and t < bT + 0.40 then
				local r = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, bT + 0.19, bT + 0.40))
				pose = VFXToolkit.LerpPose(poseRecoilBack, poseTriFrame, r)
				hoverY = b.H1 + math.sin(t * 9.0) * 0.08 * liveW
				lungeZ = b.L1
				break
			elseif t >= bT + 0.40 then
				hoverY = b.H1 + math.sin(t * 9.0) * 0.08 * liveW
				lungeZ = b.L1
				pose = poseTriFrame
			end
		end
	else
		local d = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.95, safeDur))
		local arcLift = math.sin(d * math.pi) * 0.45
		pose = VFXToolkit.LerpPose(poseRecoilBack, poseDescentGuard, d)
		hoverY = lerpNum(4.55, 0, d) + arcLift
		lungeZ = lerpNum(2.8, 0, d)
	end

	return finalizePose(pose, hoverY, lungeZ, t, safeDur, rigScale)
end

local function playTienVFX(ctx: any)
	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	local scale = math.max(0.25, ctx.RigScale or 1)
	local session = createSkillSession(ctx, "DB_Tien_NeoTriBeamVFX", TIEN_DURATION)
	local folder = session.Folder

	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 24 * scale, 64)

	local burntAmber = Color3.fromRGB(135, 55, 0)
	local amber = Color3.fromRGB(255, 175, 15)
	local cream = Color3.fromRGB(255, 245, 185)
	local brightAmber = Color3.fromRGB(255, 195, 45)

	-- Subtle amber Highlight during charge/beats
	local bodyHL: Highlight? = nil
	if ctx.UnitModel and ctx.UnitModel.Parent then
		local hl = makeSafeHighlight(ctx.UnitModel, amber, 0.89, cream, 0.28)
		hl.Name = "TienAmberAuraHighlight"
		bodyHL = hl
		session.TrackExternal(hl)
	end

	-- Charge aura around brow hands (0.30-0.85s)
	local chargeSpawned = false
	local chargeAnchor: Part? = nil
	local chargeGlowEm: ParticleEmitter? = nil
	local chargeSparkEm: ParticleEmitter? = nil
	local chargeLight: PointLight? = nil

	local blastTimes = { 0.85, 1.30, 1.75 }
	local blastFired = { false, false, false }

	type ActiveBeamColumn = {
		OuterTube: BasePart,
		InnerTube: BasePart,
		Beam: Beam,
		AnchorA: Part,
		AnchorB: Part,
		StartTime: number,
		HoldDur: number,
		OuterDia: number,
		InnerDia: number,
		TargetPos: Vector3,
	}
	local activeColumns: { ActiveBeamColumn } = {}

	local function fireTriBeamBlast(blastIdx: number, muzzlePos: Vector3)
		local blastScale = if blastIdx == 1 then 0.85 elseif blastIdx == 2 then 1.08 else 1.38
		local jitterXZ = if blastIdx < 3
			then Vector3.new((blastIdx == 1 and -1.2 or 1.2) * scale, 0, (blastIdx == 1 and 0.9 or -0.9) * scale)
			else Vector3.zero
		local hitGround = Vector3.new(targetGround.X + jitterXZ.X, targetGround.Y, targetGround.Z + jitterXZ.Z)

		local aim = hitGround - muzzlePos
		local len = math.max(4, aim.Magnitude)
		local dir = if aim.Magnitude > 0.05 then aim.Unit else Vector3.new(0, -1, 0)
		local mid = (muzzlePos + hitGround) * 0.5
		local lookCF = CFrame.lookAt(mid, hitGround)

		local outerDia = 5.4 * scale * blastScale
		local innerDia = 2.8 * scale * blastScale

		local outerTube = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_EnergyTube",
			Vector3.new(outerDia * 0.45, outerDia * 0.45, len),
			lookCF,
			amber,
			Enum.Material.Neon,
			0.26
		)
		local innerTube = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_EnergyTube",
			Vector3.new(innerDia * 0.45, innerDia * 0.45, len),
			lookCF,
			cream,
			Enum.Material.Neon,
			0.14
		)
		local _muzzleCone = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_WindCone",
			Vector3.new(outerDia * 1.15, outerDia * 1.15, 4.6 * scale * blastScale),
			CFrame.lookAt(muzzlePos + dir * (1.8 * scale), hitGround),
			brightAmber,
			Enum.Material.Neon,
			0.32,
			0.28,
			{
				Size = Vector3.new(outerDia * 1.75, outerDia * 1.75, 6.2 * scale * blastScale),
				Transparency = 1,
			}
		)

		local anchorA = VFXToolkit.MakeSafePart(folder, "TriBeamA_" .. tostring(blastIdx), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(muzzlePos), amber, Enum.Material.SmoothPlastic, 1)
		local anchorB = VFXToolkit.MakeSafePart(folder, "TriBeamB_" .. tostring(blastIdx), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(hitGround), amber, Enum.Material.SmoothPlastic, 1)
		local a0 = Instance.new("Attachment")
		a0.Parent = anchorA
		local a1 = Instance.new("Attachment")
		a1.Parent = anchorB
		local flowBeam = makeSafeBeam(
			anchorA,
			a0,
			a1,
			VFXAssets.Textures.Detail_Tien_KikohoBlastColumn,
			ColorSequence.new(cream, amber),
			outerDia * 1.35,
			outerDia * 1.65,
			0.80,
			NumberSequence.new(0.06),
			4.2
		)
		flowBeam.TextureSpeed = 5.4

		-- Stamp Canon_KikohoDiamondSight + Detail_Tien_SquareCraterStamp flush on targetGround on ALL 3 aerial Shin Kikoho cannon impacts!
		VFXToolkit.SpawnDecalPlate(
			folder,
			"TienSquareCraterStamp_" .. tostring(blastIdx),
			VFXAssets.Textures.Detail_Tien_SquareCraterStamp,
			hitGround + Vector3.new(0, 0.075 + blastIdx * 0.015, 0),
			(18 + blastIdx * 4) * scale,
			amber,
			0.04,
			1.45,
			blastIdx * 8
		)
		VFXToolkit.SpawnDecalPlate(
			folder,
			"KikohoDiamondSightGround_" .. tostring(blastIdx),
			VFXAssets.Textures.Canon_KikohoDiamondSight,
			hitGround + Vector3.new(0, 0.06 + blastIdx * 0.015, 0),
			22.0 * scale,
			amber,
			0.04,
			1.10,
			blastIdx * 12
		)
		VFXToolkit.EmitSpriteBurst(folder, hitGround + Vector3.new(0, 0.35, 0), VFXAssets.Textures.Canon_KikohoDiamondSight, 1, {
			Name = "KikohoDiamondContrast_" .. tostring(blastIdx),
			Color = ColorSequence.new(amber, burntAmber),
			Size = NumberSequence.new(10 * scale, 22 * scale),
			Speed = NumberRange.new(0.2, 0.6),
			Lifetime = NumberRange.new(0.26, 0.34),
			LightEmission = 0.26,
			Brightness = 2.6,
		})
		VFXToolkit.SpawnSakugaHitFlash(folder, hitGround + Vector3.new(0, 2.0 * scale, 0), amber, 1.65 * scale * blastScale)
		VFXToolkit.SpawnLightningArcs(folder, muzzlePos, hitGround, {
			ArcCount = 2,
			Color = amber,
			CoreColor = cream,
			Width = 0.90 * scale * blastScale,
			Jitter = 1.85 * scale,
			LifeSec = 0.26,
			Segments = 8,
		})
		if blastIdx < 3 then
			VFXToolkit.SpawnCleanGroundImpact(folder, hitGround, {
				Radius = (9.5 + blastIdx * 2.0) * scale,
				PrimaryColor = amber,
				SecondaryColor = cream,
				LifeSec = 1.15,
				RockCount = 7,
				WithCrater = true,
				WithScorch = true,
			})
		end

		-- Ground pressure slam: concentric ShockRings, Ground_CraterCrack decal, dust, starburst
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_ShockRing",
			Vector3.new(3.2 * scale * blastScale, 0.42 * scale, 3.2 * scale * blastScale),
			CFrame.new(hitGround + Vector3.new(0, 0.22, 0)),
			amber,
			Enum.Material.Neon,
			0.14,
			0.40,
			{
				Size = Vector3.new(19.0 * scale * blastScale, 0.18 * scale, 19.0 * scale * blastScale),
				Transparency = 1,
			}
		)
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_ShockRing",
			Vector3.new(2.0 * scale * blastScale, 0.34 * scale, 2.0 * scale * blastScale),
			CFrame.new(hitGround + Vector3.new(0, 0.30, 0)),
			burntAmber,
			Enum.Material.Neon,
			0.18,
			0.32,
			{
				Size = Vector3.new(13.0 * scale * blastScale, 0.14 * scale, 13.0 * scale * blastScale),
				Transparency = 1,
			}
		)
		VFXToolkit.SpawnDecalPlate(
			folder,
			"TriBeamCrater_" .. tostring(blastIdx),
			VFXAssets.Textures.Ground_CraterCrack,
			hitGround + Vector3.new(0, 0.05 + blastIdx * 0.01, 0),
			12.5 * scale * blastScale,
			Color3.new(1, 1, 1),
			0.12,
			1.25,
			blastIdx * 47
		)
		VFXToolkit.EmitSpriteBurst(folder, hitGround + Vector3.new(0, 0.55, 0), VFXAssets.Textures.Ptc_ShockRingDust, 8, {
			Name = "TriBeamDust_" .. tostring(blastIdx),
			Color = ColorSequence.new(cream, Color3.fromRGB(165, 135, 115)),
			Size = NumberSequence.new(3.2 * scale * blastScale, 9.5 * scale * blastScale),
			Speed = NumberRange.new(10 * scale, 24 * scale),
			Lifetime = NumberRange.new(0.32, 0.54),
			SpreadAngle = Vector2.new(82, 82),
			LightEmission = 0.28,
			Brightness = 2.6,
		})
		VFXToolkit.EmitSpriteBurst(folder, hitGround + Vector3.new(0, 0.85, 0), VFXAssets.Textures.Ptc_ImpactStarBurst, 10, {
			Name = "TriBeamSparks_" .. tostring(blastIdx),
			Color = ColorSequence.new(cream, amber),
			Size = NumberSequence.new(2.4 * scale * blastScale, 0),
			Speed = NumberRange.new(16 * scale, 36 * scale),
			Lifetime = NumberRange.new(0.22, 0.42),
			SpreadAngle = Vector2.new(150, 150),
			LightEmission = 0.80,
			Brightness = 4.0,
		})

		if blastIdx == 3 then
			VFXToolkit.SpawnAnimeDetonation(folder, hitGround, {
				Radius = 14.5 * scale,
				PrimaryColor = amber,
				SecondaryColor = cream,
				LifeSec = 1.35,
				RockCount = 9,
				LightningCount = 6,
				PlumeHeight = 25 * scale,
			})
		end

		table.insert(activeColumns, {
			OuterTube = outerTube,
			InnerTube = innerTube,
			Beam = flowBeam,
			AnchorA = anchorA,
			AnchorB = anchorB,
			StartTime = blastTimes[blastIdx],
			HoldDur = if blastIdx == 3 then 0.38 else 0.30,
			OuterDia = outerDia,
			InnerDia = innerDia,
			TargetPos = hitGround,
		})
	end

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scale)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scale)
		local headPos = samplePartPos(ctx, "Head", rig, scale)
		local framePos = (lHandPos + rHandPos) * 0.5
		if (framePos - headPos).Magnitude > 3.5 * scale then
			framePos = headPos + rig.FlatFwd * (1.25 * scale) + Vector3.new(0, 0.25 * scale, 0)
		end

		-- 0.30-0.85s: Amber-gold Canon_KikohoDiamondSight reticle at Tien's diamond hand-sight
		if elapsed >= 0.30 and elapsed <= 0.90 then
			local sightPos = framePos + rig.FlatFwd * (0.95 * scale)
			if not chargeSpawned then
				chargeSpawned = true
				local anchor = VFXToolkit.MakeSafePart(folder, "TienChargeAnchor", Enum.PartType.Block, Vector3.new(3.8 * scale, 3.8 * scale, 0.04), CFrame.lookAt(sightPos, targetGround), amber, Enum.Material.SmoothPlastic, 1)
				local sDecF = Instance.new("Decal")
				sDecF.Face = Enum.NormalId.Front
				sDecF.Texture = VFXAssets.Textures.Canon_KikohoDiamondSight
				sDecF.Color3 = amber
				sDecF.Transparency = 0.06
				sDecF.Parent = anchor
				local sDecB = sDecF:Clone()
				sDecB.Face = Enum.NormalId.Back
				sDecB.Parent = anchor
				chargeAnchor = anchor
				chargeLight = makeSafeLight(anchor, amber, 20 * scale, 1.45)
				chargeGlowEm = makeContinuousEmitter(anchor, VFXAssets.Textures.Canon_KikohoDiamondSight, ColorSequence.new(cream, amber), NumberSequence.new(2.8 * scale, 1.2 * scale), 16, NumberRange.new(1 * scale, 3 * scale), NumberRange.new(0.18, 0.28), 0.80, Vector2.new(180, 180), 4.0)
				chargeSparkEm = makeContinuousEmitter(anchor, VFXAssets.Textures.Ptc_SparkStreak, ColorSequence.new(cream, brightAmber), NumberSequence.new(1.1 * scale, 0), 24, NumberRange.new(6 * scale, 14 * scale), NumberRange.new(0.16, 0.28), 0.80, Vector2.new(180, 180), 3.8)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(headPos + rig.FlatFwd * (0.55 * scale) + Vector3.new(0, 0.22 * scale, 0), targetGround),
					VFXAssets.Textures.Detail_Tien_ThirdEyeFlash,
					6.8 * scale,
					6.8 * scale,
					{
						Name = "TienThirdEyeFlashCard",
						Color = cream,
						DeepRimColor = amber,
						Brightness = 4.2,
						StartScale = 0.65,
						EndScale = 1.40,
						LifeSec = 0.62,
						StartTransparency = 0.04,
					}
				)
			end
			if chargeAnchor and chargeAnchor.Parent then
				chargeAnchor.CFrame = CFrame.lookAt(sightPos, targetGround)
			end
			local charging = elapsed <= 0.85
			if chargeGlowEm then chargeGlowEm.Enabled = charging end
			if chargeSparkEm then chargeSparkEm.Enabled = charging end
			if chargeLight then
				chargeLight.Brightness = 1.42 * (1 - VFXToolkit.SubProgress(elapsed, 0.80, 0.90))
			end
		elseif chargeSpawned then
			if chargeGlowEm then chargeGlowEm.Enabled = false end
			if chargeSparkEm then chargeSparkEm.Enabled = false end
			if chargeLight then chargeLight.Brightness = 0 end
		end

		-- Fire 3 escalating blasts at 0.85s, 1.30s, 1.75s
		for i = 1, 3 do
			if not blastFired[i] and elapsed >= blastTimes[i] then
				blastFired[i] = true
				fireTriBeamBlast(i, framePos)
			end
		end

		-- Update active angled pressure columns
		for _, col in ipairs(activeColumns) do
			local age = elapsed - col.StartTime
			if age >= 0 and age <= col.HoldDur then
				local expandA = easeOutCubic(VFXToolkit.SubProgress(age, 0, 0.06))
				local fadeA = VFXToolkit.SubProgress(age, col.HoldDur * 0.45, col.HoldDur)
				local curOuterDia = col.OuterDia * lerpNum(0.45, 1.0, expandA) * lerpNum(1.0, 0.25, fadeA)
				local curInnerDia = col.InnerDia * lerpNum(0.45, 1.0, expandA) * lerpNum(1.0, 0.15, fadeA)

				local aim = col.TargetPos - framePos
				local len = math.max(4, aim.Magnitude)
				local lookCF = CFrame.lookAt((framePos + col.TargetPos) * 0.5, col.TargetPos)

				if col.OuterTube.Parent then
					col.OuterTube.CFrame = lookCF
					col.OuterTube.Size = Vector3.new(curOuterDia, curOuterDia, len)
					col.OuterTube.Transparency = lerpNum(0.24, 1, fadeA)
				end
				if col.InnerTube.Parent then
					col.InnerTube.CFrame = lookCF
					col.InnerTube.Size = Vector3.new(curInnerDia, curInnerDia, len)
					col.InnerTube.Transparency = lerpNum(0.14, 1, fadeA)
				end
				if col.AnchorA.Parent then
					col.AnchorA.CFrame = CFrame.new(framePos)
				end
				if col.Beam.Parent then
					col.Beam.Transparency = NumberSequence.new(lerpNum(0.14, 1, fadeA))
				end
			else
				if col.OuterTube.Parent then col.OuterTube.Transparency = 1 end
				if col.InnerTube.Parent then col.InnerTube.Transparency = 1 end
				if col.Beam.Parent then col.Beam.Enabled = false end
			end
		end

		-- Smoothly fade and release body Highlight after final blast
		if bodyHL and bodyHL.Parent then
			if elapsed >= 2.25 then
				bodyHL:Destroy()
				bodyHL = nil
			else
				local hlAlpha = VFXToolkit.SubProgress(elapsed, 0.25, 0.48)
				local hlExit = VFXToolkit.SubProgress(elapsed, 1.90, 2.25)
				bodyHL.FillTransparency = lerpNum(1, 0.89, hlAlpha * (1 - hlExit))
				bodyHL.OutlineTransparency = lerpNum(1, 0.28, hlAlpha * (1 - hlExit))
			end
		end
	end)
end

-- ============================================================================
-- 4. DB_Piccolo: Hellzone Grenade (Duration = 2.90s)
-- ============================================================================
local PICCOLO_DURATION = 2.90

local function computePiccoloPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local levBob = math.sin(t * 5.2) * 0.16 * liveW
	local breath = math.sin(t * 6.4) * liveW

	-- Alternating rapid arm throws during 0.00-0.95s
	local throwWave = math.cos(math.clamp(t - 0.15, 0, 0.80) * math.pi * 10.0)
	local lPush = clamp01(0.5 + 0.5 * throwWave)
	local rPush = clamp01(0.5 - 0.5 * throwWave)

	local poseBarrage = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(-4, 0, 0),
		Waist = Vector3.new(-10 + breath * 1.2, (rPush - lPush) * 22, 0),
		Neck = Vector3.new(8, -(rPush - lPush) * 16, 0),
		LeftShoulder = Vector3.new(lerpNum(28, 102, lPush), 10, lerpNum(-28, -14, lPush)),
		RightShoulder = Vector3.new(lerpNum(28, 102, rPush), -10, lerpNum(28, 14, rPush)),
		LeftElbow = Vector3.new(lerpNum(96, 14, lPush), 0, 0),
		RightElbow = Vector3.new(lerpNum(96, 14, rPush), 0, 0),
		LeftWrist = Vector3.new(12, 0, 0),
		RightWrist = Vector3.new(12, 0, 0),
		LeftHip = Vector3.new(16, 4, -6),
		RightHip = Vector3.new(6, -4, 6),
		LeftKnee = Vector3.new(-24, 0, 0),
		RightKnee = Vector3.new(-12, 0, 0),
	})

	local cageTremor = math.sin(t * 18.0) * 1.5 * liveW
	local poseCageWide = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(2, 0, 0),
		Waist = Vector3.new(8 + breath * 1.4, 0, 0),
		Neck = Vector3.new(-6, 0, 0),
		LeftShoulder = Vector3.new(18 + cageTremor, 0, -82),
		RightShoulder = Vector3.new(18 + cageTremor, 0, 82),
		LeftElbow = Vector3.new(14, 0, 0),
		RightElbow = Vector3.new(14, 0, 0),
		LeftWrist = Vector3.new(10, 0, -16),
		RightWrist = Vector3.new(10, 0, 16),
		LeftHip = Vector3.new(14, 4, -6),
		RightHip = Vector3.new(4, -4, 6),
		LeftKnee = Vector3.new(-22, 0, 0),
		RightKnee = Vector3.new(-10, 0, 0),
	})

	local poseClap = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(-6, 0, 0),
		Waist = Vector3.new(-16, 0, 0),
		Neck = Vector3.new(12, 0, 0),
		LeftShoulder = Vector3.new(84, 24, 38),
		RightShoulder = Vector3.new(84, -24, -38),
		LeftElbow = Vector3.new(44, 0, 0),
		RightElbow = Vector3.new(44, 0, 0),
		LeftWrist = Vector3.new(8, 0, -68),
		RightWrist = Vector3.new(8, 0, 68),
		LeftHip = Vector3.new(20, 4, -6),
		RightHip = Vector3.new(8, -4, 6),
		LeftKnee = Vector3.new(-28, 0, 0),
		RightKnee = Vector3.new(-14, 0, 0),
	})

	local poseClapRecoil = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(8, 0, 0),
		Waist = Vector3.new(12, 0, 0),
		Neck = Vector3.new(-8, 0, 0),
		LeftShoulder = Vector3.new(66, 16, -24),
		RightShoulder = Vector3.new(66, -16, 24),
		LeftElbow = Vector3.new(64, 0, 0),
		RightElbow = Vector3.new(64, 0, 0),
		LeftHip = Vector3.new(22, 4, -6),
		RightHip = Vector3.new(10, -4, 6),
		LeftKnee = Vector3.new(-30, 0, 0),
		RightKnee = Vector3.new(-16, 0, 0),
	})

	local poseArmsCrossed = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(0, 0, 0),
		Waist = Vector3.new(2 + breath * 1.5, 0, 0),
		Neck = Vector3.new(-4, 0, 0),
		LeftShoulder = Vector3.new(52 + breath * 1.2, 32, 42),
		RightShoulder = Vector3.new(48 + breath * 1.2, -32, -42),
		LeftElbow = Vector3.new(105, 0, 0),
		RightElbow = Vector3.new(108, 0, 0),
		LeftWrist = Vector3.new(10, 0, 0),
		RightWrist = Vector3.new(10, 0, 0),
		LeftHip = Vector3.new(6, 2, -4),
		RightHip = Vector3.new(-4, -2, 4),
		LeftKnee = Vector3.new(-10, 0, 0),
		RightKnee = Vector3.new(-6, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.95 then
		local levIn = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0, 0.45))
		pose = poseBarrage
		hoverY = 1.8 * levIn + levBob
		lungeZ = 0.45 * levIn
	elseif t <= 1.55 then
		local wideIn = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.95, 1.16))
		pose = VFXToolkit.LerpPose(poseBarrage, poseCageWide, wideIn)
		hoverY = 1.8 + levBob
		lungeZ = 0.45
	elseif t <= 1.85 then
		local clapIn = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.55, 1.63))
		pose = VFXToolkit.LerpPose(poseCageWide, poseClap, clapIn)
		hoverY = 1.8 + levBob * 0.5
		lungeZ = lerpNum(0.45, -0.85, clapIn)
	elseif t <= 2.08 then
		local recA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.85, 2.05))
		pose = VFXToolkit.LerpPose(poseClap, poseClapRecoil, recA)
		hoverY = lerpNum(1.8, 2.15, recA)
		lungeZ = lerpNum(-0.85, 1.1, recA)
	else
		local crossA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.08, 2.34))
		local descA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.12, 2.70))
		pose = VFXToolkit.LerpPose(poseClapRecoil, poseArmsCrossed, crossA)
		hoverY = lerpNum(2.15, 0, descA)
		lungeZ = lerpNum(1.1, 0, descA)
	end

	return finalizePose(pose, hoverY, lungeZ, t, safeDur, rigScale)
end

local function playPiccoloVFX(ctx: any)
	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	local scale = math.max(0.25, ctx.RigScale or 1)
	local session = createSkillSession(ctx, "DB_Piccolo_HellzoneGrenadeVFX", PICCOLO_DURATION)
	local folder = session.Folder

	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 24 * scale, 64)
	local lockCenterPos = targetGround + Vector3.new(0, 3.4 * scale, 0)

	local deepOlive = Color3.fromRGB(25, 90, 15)
	local gold = Color3.fromRGB(255, 205, 20)
	local goldLight = Color3.fromRGB(255, 248, 175)
	local emerald = Color3.fromRGB(55, 235, 85)

	local lockAnchor = VFXToolkit.MakeSafePart(
		folder,
		"HellzoneLockCenter",
		Enum.PartType.Block,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(lockCenterPos),
		gold,
		Enum.Material.SmoothPlastic,
		1
	)
	local hellzoneGroundSeal = VFXToolkit.SpawnDecalPlate(
		folder,
		"PiccoloHellzoneOrbsSeal",
		VFXAssets.Textures.Canon_PiccoloHellzoneOrbs,
		targetGround + Vector3.new(0, 0.05, 0),
		24.0 * scale,
		gold,
		0.06,
		2.30,
		0
	)
	VFXToolkit.SpawnDecalPlate(
		folder,
		"PiccoloHellzoneOliveContrast",
		VFXAssets.Textures.Ground_EnergyFissureGlow,
		targetGround + Vector3.new(0, 0.03, 0),
		22.5 * scale,
		deepOlive,
		0.12,
		2.25,
		18
	)
	local lockAtt = Instance.new("Attachment")
	lockAtt.Parent = lockAnchor

	local cageLight = makeSafeLight(lockAnchor, gold, 24 * scale, 0)

	type GrenadeOrb = {
		Index: number,
		HandSide: number,
		LaunchTime: number,
		FlightDur: number,
		Spawned: boolean,
		Arrived: boolean,
		Part: BasePart?,
		Highlight: Highlight?,
		Emitter: ParticleEmitter?,
		Trail: Trail?,
		LockBeam: Beam?,
		P0: Vector3,
		P1: Vector3,
		P2: Vector3,
		P3: Vector3,
		Azimuth: number,
		Radius: number,
		Height: number,
		CagePos: Vector3,
	}

	local orbs: { GrenadeOrb } = {}
	for i = 1, 8 do
		local side = if i % 2 == 1 then -1 else 1
		local az = (i - 1) * 2.399963 + initRig.Yaw
		local rad = (8.2 + (i % 3) * 0.85) * scale
		local h = (2.2 + ((i - 1) / 7) * 6.6) * scale
		local dest = targetGround + Vector3.new(math.cos(az) * rad, h, math.sin(az) * rad)

		table.insert(orbs, {
			Index = i,
			HandSide = side,
			LaunchTime = 0.15 + (i - 1) * 0.075,
			FlightDur = 0.27,
			Spawned = false,
			Arrived = false,
			Part = nil,
			Highlight = nil,
			Emitter = nil,
			Trail = nil,
			LockBeam = nil,
			P0 = initRig.RootPos,
			P1 = initRig.RootPos,
			P2 = dest,
			P3 = dest,
			Azimuth = az,
			Radius = rad,
			Height = h,
			CagePos = dest,
		})
	end

	local explosionTriggered = false
	local domeOuter: BasePart? = nil
	local domeInner: BasePart? = nil
	local explosionTime = 1.84

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scale)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scale)

		-- Spawn & update 8 golden-emerald orbs
		for _, orb in ipairs(orbs) do
			if not orb.Spawned and elapsed >= orb.LaunchTime then
				orb.Spawned = true
				local startHand = if orb.HandSide < 0 then lHandPos else rHandPos
				local sideVec = rig.FlatRight * (orb.HandSide * (4.5 + (orb.Index % 2) * 2.2) * scale)
				local midLift = Vector3.new(0, (3.2 + (orb.Index % 3) * 1.4) * scale, 0)
				orb.P0 = startHand
				orb.P1 = startHand + rig.FlatFwd * (5.5 * scale) + sideVec + midLift
				orb.P2 = orb.P3 + (orb.P3 - targetGround) * 0.28 + sideVec * 0.5 + Vector3.new(0, 1.8 * scale, 0)

				local part = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SwirlSphere",
					Vector3.new(1.85 * scale, 1.85 * scale, 1.85 * scale),
					CFrame.new(startHand),
					gold,
					Enum.Material.ForceField,
					0.14
				)
				orb.Part = part
				orb.Highlight = makeSafeHighlight(part, deepOlive, 0.88, emerald, 0.08)
				orb.Emitter = makeContinuousEmitter(
					part,
					VFXAssets.Textures.Detail_Piccolo_FloatingGrenadeOrb,
					ColorSequence.new(goldLight, emerald),
					NumberSequence.new(2.4 * scale, 0.4 * scale),
					18,
					NumberRange.new(0.8 * scale, 2.8 * scale),
					NumberRange.new(0.20, 0.36),
					0.80,
					Vector2.new(180, 180),
					4.0
				)

				local t0 = Instance.new("Attachment")
				t0.Position = Vector3.new(0, 0.45 * scale, 0)
				t0.Parent = part
				local t1 = Instance.new("Attachment")
				t1.Position = Vector3.new(0, -0.45 * scale, 0)
				t1.Parent = part
				orb.Trail = makeSafeTrail(
					part,
					t0,
					t1,
					VFXAssets.Textures.Beam_EnergyFlow,
					ColorSequence.new(goldLight, emerald),
					0.24,
					0.78,
					NumberSequence.new(0.12, 1),
					3.8
				)

				local centerAtt = Instance.new("Attachment")
				centerAtt.Parent = part
				local lBeam = makeSafeBeam(
					part,
					centerAtt,
					lockAtt,
					VFXAssets.Textures.Detail_Piccolo_ConvergeLaserWeb,
					ColorSequence.new(gold, emerald),
					0.95 * scale,
					0.45 * scale,
					0.80,
					NumberSequence.new(0.18),
					4.2
				)
				lBeam.Segments = 8
				lBeam.Enabled = false
				orb.LockBeam = lBeam
			end

			if orb.Spawned and orb.Part and orb.Part.Parent then
				local curPos: Vector3
				local flyEnd = orb.LaunchTime + orb.FlightDur

				if elapsed < flyEnd then
					local u = VFXToolkit.SmootherStep((elapsed - orb.LaunchTime) / orb.FlightDur)
					curPos = cubicBezier(orb.P0, orb.P1, orb.P2, orb.P3, u)
				elseif elapsed < 1.62 then
					if not orb.Arrived then
						orb.Arrived = true
						if orb.LockBeam and orb.LockBeam.Parent then
							orb.LockBeam.Enabled = true
						end
					end
					local orbitAngle = orb.Azimuth + (elapsed - flyEnd) * 0.48
					local bobY = math.sin(elapsed * 4.6 + orb.Index * 0.9) * 0.48 * scale
					curPos = targetGround + Vector3.new(
						math.cos(orbitAngle) * orb.Radius,
						orb.Height + bobY,
						math.sin(orbitAngle) * orb.Radius
					)
					orb.CagePos = curPos
					if orb.LockBeam and orb.LockBeam.Parent then
						local lockPulse = 0.44 - 0.14 * math.sin(elapsed * 10 + orb.Index)
						orb.LockBeam.Transparency = NumberSequence.new(lockPulse)
					end
				elseif elapsed <= explosionTime then
					local pullU = easeInCubic(VFXToolkit.SubProgress(elapsed, 1.62, explosionTime))
					curPos = lerpVec3(orb.CagePos, lockCenterPos, pullU)
					if orb.LockBeam and orb.LockBeam.Parent then
						orb.LockBeam.Transparency = NumberSequence.new(lerpNum(0.32, 0.85, pullU))
					end
				else
					curPos = lockCenterPos
					if orb.Emitter then orb.Emitter.Enabled = false end
					if orb.Trail then orb.Trail.Enabled = false end
					if orb.LockBeam then orb.LockBeam.Enabled = false end
					orb.Part.Transparency = 1
					if orb.Highlight and orb.Highlight.Parent then
						orb.Highlight:Destroy()
						orb.Highlight = nil
					end
				end

				orb.Part.CFrame = CFrame.new(curPos) * CFrame.Angles(elapsed * 5 + orb.Index, elapsed * 7, 0)
			end
		end

		if hellzoneGroundSeal and hellzoneGroundSeal.Parent then
			hellzoneGroundSeal.CFrame = CFrame.new(targetGround + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, elapsed * 1.8, 0)
		end

		-- Smoothly illuminate cage while orbs gather and hold before detonation
		if cageLight and not explosionTriggered then
			local gatherIn = VFXToolkit.SubProgress(elapsed, 0.25, 0.95)
			cageLight.Brightness = lerpNum(0, 1.35, gatherIn)
		end

		-- 1.84-2.45s: Sakuga Gold-Emerald Detonation + HalfDome + Clean Ground Impact
		if elapsed >= explosionTime and not explosionTriggered then
			explosionTriggered = true
			domeOuter = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_HalfDome",
				Vector3.new(4 * scale, 2.2 * scale, 4 * scale),
				CFrame.new(targetGround.X, targetGround.Y + 1.1 * scale, targetGround.Z),
				emerald,
				Enum.Material.ForceField,
				0.14
			)
			domeInner = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_HalfDome",
				Vector3.new(3 * scale, 1.8 * scale, 3 * scale),
				CFrame.new(targetGround.X, targetGround.Y + 0.9 * scale, targetGround.Z),
				gold,
				Enum.Material.ForceField,
				0.16
			)

			VFXToolkit.SpawnSakugaHitFlash(folder, lockCenterPos, gold, 2.1 * scale)
			for bIdx = 1, 4 do
				local bAng = ((bIdx - 1) / 4) * math.pi * 2
				local rimPt = targetGround + Vector3.new(math.cos(bAng) * 11 * scale, 2.5 * scale, math.sin(bAng) * 11 * scale)
				VFXToolkit.SpawnLightningArcs(folder, lockCenterPos, rimPt, {
					ArcCount = 1,
					Color = if bIdx % 2 == 1 then emerald else gold,
					CoreColor = goldLight,
					Width = 0.95 * scale,
					Jitter = 1.8 * scale,
					LifeSec = 0.30,
					Segments = 8,
				})
			end
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 12 * scale, 0)),
				VFXAssets.Textures.Detail_Piccolo_DomeDetonationShell,
				28 * scale,
				26 * scale,
				{
					Name = "PiccoloDomeDetonationShellCard",
					Color = emerald,
					DeepRimColor = gold,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.65,
					EndScale = 1.35,
					SpinDegPerSec = 36,
					LifeSec = 1.15,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 15 * scale,
				PrimaryColor = gold,
				SecondaryColor = emerald,
				LifeSec = 1.45,
				RockCount = 9,
				LightningCount = 7,
				PlumeHeight = 26 * scale,
			})

			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(4.2 * scale, 0.42 * scale, 4.2 * scale),
				CFrame.new(targetGround + Vector3.new(0, 0.25, 0)),
				gold,
				Enum.Material.Neon,
				0.14,
				0.48,
				{
					Size = Vector3.new(26 * scale, 0.16 * scale, 26 * scale),
					Transparency = 1,
				}
			)

			VFXToolkit.EmitSpriteBurst(folder, lockCenterPos, VFXAssets.Textures.Ptc_ImpactStarBurst, 18, {
				Name = "HellzoneExplosionStars",
				Color = ColorSequence.new(goldLight, emerald),
				Size = NumberSequence.new(3.2 * scale, 0),
				Speed = NumberRange.new(18 * scale, 42 * scale),
				Lifetime = NumberRange.new(0.28, 0.52),
				SpreadAngle = Vector2.new(180, 180),
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end

		if explosionTriggered then
			local expU = VFXToolkit.SubProgress(elapsed, explosionTime, explosionTime + 0.62)
			local expandA = easeOutCubic(VFXToolkit.SubProgress(expU, 0, 0.55))
			local fadeA = VFXToolkit.SubProgress(expU, 0.35, 1.0)

			local outerDia = lerpNum(4, 24.5, expandA) * scale
			local outerH = lerpNum(2.2, 13.0, expandA) * scale
			local innerDia = lerpNum(3, 17.5, expandA) * scale
			local innerH = lerpNum(1.8, 9.8, expandA) * scale

			if domeOuter and domeOuter.Parent then
				domeOuter.Size = Vector3.new(outerDia, outerH, outerDia)
				domeOuter.CFrame = CFrame.new(targetGround.X, targetGround.Y + outerH * 0.5, targetGround.Z)
				domeOuter.Transparency = lerpNum(0.24, 1, fadeA)
			end
			if domeInner and domeInner.Parent then
				domeInner.Size = Vector3.new(innerDia, innerH, innerDia)
				domeInner.CFrame = CFrame.new(targetGround.X, targetGround.Y + innerH * 0.5, targetGround.Z)
				domeInner.Transparency = lerpNum(0.18, 1, fadeA)
			end
			if cageLight then
				cageLight.Brightness = lerpNum(1.55, 0, expU)
			end
		end
	end)
end

-- ============================================================================
-- Exported Wave 1A Skill Specs
-- ============================================================================
local DB_Wave1A: { SkillModuleSpec } = {
	{
		UnitId = "DB_Krillin",
		Duration = KRILLIN_DURATION,
		ComputePose = computeKrillinPose,
		PlayVFX = playKrillinVFX,
	},
	{
		UnitId = "DB_Yamcha",
		Duration = ROSHI_DURATION,
		ComputePose = computeRoshiPose,
		PlayVFX = playRoshiVFX,
	},
	{
		UnitId = "DB_Tien",
		Duration = TIEN_DURATION,
		ComputePose = computeTienPose,
		PlayVFX = playTienVFX,
	},
	{
		UnitId = "DB_Piccolo",
		Duration = PICCOLO_DURATION,
		ComputePose = computePiccoloPose,
		PlayVFX = playPiccoloVFX,
	},
}

return DB_Wave1A
