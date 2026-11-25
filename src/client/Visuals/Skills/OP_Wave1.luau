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

-- ============================================================================
-- Zero-Glare Constructors & Live Rig Sampling Helpers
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
	local em = Instance.new("ParticleEmitter")
	em.Texture = textureId
	em.Color = colorSeq
	em.Size = sizeSeq
	em.Rate = rate
	em.Speed = speed
	em.Lifetime = lifetime
	em.LightEmission = math.min(lightEmission, MAX_LIGHT_EMISSION)
	em.Brightness = brightness or 3.6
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
	beam.LightEmission = math.min(lightEmission, MAX_LIGHT_EMISSION)
	beam.Brightness = brightness or 3.6
	beam.LightInfluence = 0
	beam.Color = colorSeq
	beam.Transparency = transparency or NumberSequence.new(0.14)
	beam.Parent = parent
	return beam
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
		elseif partName == "RightFoot" or partName == "RightLowerLeg" then
			local alt = unitModel:FindFirstChild("RightLowerLeg")
				or unitModel:FindFirstChild("RightFoot")
				or unitModel:FindFirstChild("Right Leg")
			if alt and alt:IsA("BasePart") then
				return alt.Position
			end
		elseif partName == "LeftFoot" or partName == "LeftLowerLeg" then
			local alt = unitModel:FindFirstChild("LeftLowerLeg")
				or unitModel:FindFirstChild("LeftFoot")
				or unitModel:FindFirstChild("Left Leg")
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

-- ============================================================================
-- 1. OP_Usopp: Fire Bird Star (Duration = 2.40s)
-- ============================================================================
local USOPP_DURATION = 2.40

local function computeUsoppPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local breath = math.sin(t * 6.8) * liveW
	local aimTension = math.sin(t * 14.5) * 1.1 * liveW

	-- 0.00-0.88s: Sideways sniper stance holding Kabuto extended forward, right hand drawn to cheek
	local poseSniperAim = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.22, 0),
		Root = Vector3.new(2, 0, 0),
		Waist = Vector3.new(-6 + breath * 1.1, -48, 0),
		Neck = Vector3.new(6 - breath * 0.6, 46, -4),
		LeftElbow = Vector3.new(8, 0, 0),
		LeftWrist = Vector3.new(0, 0, -10),
		RightShoulder = Vector3.new(84 + aimTension, -12, 45),
		RightElbow = Vector3.new(118 + aimTension * 0.8, 0, 0),
		RightWrist = Vector3.new(10, 0, 0),
		LeftHip = Vector3.new(28, 12, -10),
		LeftKnee = Vector3.new(-34, 0, 0),
		LeftAnkle = Vector3.new(8, 0, 0),
		RightHip = Vector3.new(-18, -14, 12),
		RightKnee = Vector3.new(-22, 0, 0),
		RightAnkle = Vector3.new(12, 0, 0),
	})
	-- Aim left arm straight along world target line despite -48 deg waist twist
	poseSniperAim.LeftShoulder = CFrame.fromEulerAnglesYXZ(math.rad(90 + breath * 0.7), math.rad(44), math.rad(-4))

	-- 0.88-1.05s: Crisp slingshot snap release & recoil backstep
	local poseReleaseSnap = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.26, 0),
		Root = Vector3.new(-4, 0, 0),
		Waist = Vector3.new(8, -42, 0),
		Neck = Vector3.new(-4, 42, 0),
		LeftElbow = Vector3.new(12, 0, 0),
		LeftWrist = Vector3.new(-14, 0, -10),
		RightShoulder = Vector3.new(72, -24, 68),
		RightElbow = Vector3.new(26, 0, 0),
		RightWrist = Vector3.new(-12, 0, 0),
		LeftHip = Vector3.new(34, 10, -10),
		LeftKnee = Vector3.new(-40, 0, 0),
		LeftAnkle = Vector3.new(8, 0, 0),
		RightHip = Vector3.new(-24, -14, 12),
		RightKnee = Vector3.new(-28, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})
	poseReleaseSnap.LeftShoulder = CFrame.fromEulerAnglesYXZ(math.rad(98), math.rad(44), math.rad(-8))

	-- 1.05-1.85s: Proud hands-on-hips sniper pose watching Fire Bird Star detonate
	local poseProudHips = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.06, 0),
		Root = Vector3.new(0, -8, 0),
		Waist = Vector3.new(7 + breath * 1.6, 10, 0),
		Neck = Vector3.new(-6 + breath * 0.9, -10, 0),
		LeftShoulder = Vector3.new(-10, 0, -44 - breath * 1.2),
		LeftElbow = Vector3.new(32, 0, 74),
		LeftWrist = Vector3.new(0, 0, 12),
		RightShoulder = Vector3.new(-10, 0, 44 + breath * 1.2),
		RightElbow = Vector3.new(32, 0, -74),
		RightWrist = Vector3.new(0, 0, -12),
		LeftHip = Vector3.new(10, 8, -8),
		LeftKnee = Vector3.new(-14, 0, 0),
		LeftAnkle = Vector3.new(4, 0, 0),
		RightHip = Vector3.new(-6, -8, 8),
		RightKnee = Vector3.new(-10, 0, 0),
		RightAnkle = Vector3.new(6, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local lungeZ = 0

	if t <= 0.88 then
		local drawRamp = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.15, 0.88))
		pose = poseSniperAim
		lungeZ = lerpNum(0, 0.25, drawRamp)
	elseif t <= 1.05 then
		local snapA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.88, 1.02))
		pose = VFXToolkit.LerpPose(poseSniperAim, poseReleaseSnap, snapA)
		lungeZ = lerpNum(0.25, 0.85, snapA)
	elseif t <= 1.85 then
		local proudA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.05, 1.26))
		pose = VFXToolkit.LerpPose(poseReleaseSnap, poseProudHips, proudA)
		lungeZ = lerpNum(0.85, 0.45, proudA)
	else
		local recA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.85, safeDur))
		pose = poseProudHips
		lungeZ = lerpNum(0.45, 0, recA)
	end

	return finalizePose(pose, 0, lungeZ, t, safeDur, rigScale)
end

local function playUsoppVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Usopp_FireBirdStarVFX", USOPP_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)

	local fireGold = Color3.fromRGB(255, 220, 65)
	local fireOrange = Color3.fromRGB(255, 115, 12)
	local fireCrimson = Color3.fromRGB(155, 22, 4)

	-- Phase 1: Slingshot charge spark & Kabuto elastic line (0.15-0.88s)
	local chargeSpawned = false
	local chargeCleaned = false
	local releaseCardFired = false
	local birdCardFired = false
	local impactFeatherFired = false
	local chargeAnchor: Part? = nil
	local kabutoForkAnchor: Part? = nil
	local chargeSparkEm: ParticleEmitter? = nil
	local chargeFireEm: ParticleEmitter? = nil
	local chargeElasticBeam: Beam? = nil
	local chargeLight: PointLight? = nil

	-- Phase 2: Fiery pellet -> 8-stud Flame Phoenix flight (0.92-1.72s)
	local flightSpawned = false
	local flightCleaned = false
	local launchPos = initRig.RootPos + Vector3.new(0, 2.5 * scaleUnit, 0)
	local horizDir = initRig.FlatFwd
	local travelDist = 26 * scaleUnit
	local targetAtLaunchY = launchPos + horizDir * travelDist

	local pelletCore: BasePart? = nil
	local phoenixWings: BasePart? = nil
	local phoenixHighlight: Highlight? = nil
	local phoenixLight: PointLight? = nil
	local phoenixFireEm: ParticleEmitter? = nil
	local phoenixEmberEm: ParticleEmitter? = nil
	local wingTrailFrontA: Part? = nil
	local wingTrailBackA: Part? = nil
	local wingTrailFrontB: Part? = nil
	local wingTrailBackB: Part? = nil
	local wingBeamA: Beam? = nil
	local wingBeamB: Beam? = nil

	-- Phase 3: Explosive fireball detonation (1.68-2.35s)
	local detSpawned = false
	local detCleaned = false
	local detLight: PointLight? = nil
	local detGroundPos = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 26 * scaleUnit, 64)

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local lHandPos = samplePartPos(ctx, "LeftHand", rig, scaleUnit)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)

		-- 0.15-0.88s: Subtle fiery ember spark at slingshot pouch
		if elapsed >= 0.15 and elapsed <= 0.88 then
			if not chargeSpawned then
				chargeSpawned = true
				local pouchAnchor = VFXToolkit.MakeSafePart(
					folder,
					"UsoppPouchAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rHandPos),
					fireOrange,
					Enum.Material.SmoothPlastic,
					1
				)
				local forkAnchor = VFXToolkit.MakeSafePart(
					folder,
					"UsoppForkAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.lookAt(lHandPos, lHandPos + rig.FlatFwd),
					fireGold,
					Enum.Material.SmoothPlastic,
					1
				)
				local pAtt = Instance.new("Attachment")
				pAtt.Parent = pouchAnchor
				local fAtt = Instance.new("Attachment")
				fAtt.Parent = forkAnchor

				chargeElasticBeam = session.TrackBeam(makeSafeBeam(
					pouchAnchor,
					pAtt,
					fAtt,
					VFXAssets.Textures.Beam_EnergyFlow,
					ColorSequence.new(fireGold, fireOrange),
					0.16 * scaleUnit,
					0.12 * scaleUnit,
					0.55,
					NumberSequence.new(0.24)
				))
				chargeLight = session.TrackLight(makeSafePointLight(pouchAnchor, fireOrange, 12 * scaleUnit, 0.95))
				chargeSparkEm = session.TrackEmitter(makeContinuousEmitter(
					pouchAnchor,
					VFXAssets.Textures.Ptc_SparkStreak,
					ColorSequence.new(fireGold, fireOrange),
					NumberSequence.new(0.65 * scaleUnit, 0),
					20,
					NumberRange.new(4 * scaleUnit, 11 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.62,
					Vector2.new(120, 120)
				))
				chargeFireEm = session.TrackEmitter(makeContinuousEmitter(
					pouchAnchor,
					VFXAssets.Textures.Ptc_AnimeFireTongue,
					ColorSequence.new(fireGold, fireCrimson),
					NumberSequence.new(0.95 * scaleUnit, 0.1 * scaleUnit),
					14,
					NumberRange.new(1.5 * scaleUnit, 4 * scaleUnit),
					NumberRange.new(0.18, 0.32),
					0.58,
					Vector2.new(90, 90)
				))

				chargeAnchor = pouchAnchor
				kabutoForkAnchor = forkAnchor
			end

			local aimVec = lHandPos - rHandPos
			local aimDir = if aimVec.Magnitude > 0.05 then aimVec.Unit else rig.FlatFwd
			local pouchPos = rHandPos + aimDir * (0.18 * scaleUnit)
			if chargeAnchor and chargeAnchor.Parent then
				chargeAnchor.CFrame = CFrame.lookAt(pouchPos, pouchPos + aimDir)
			end
			if kabutoForkAnchor and kabutoForkAnchor.Parent then
				kabutoForkAnchor.CFrame = CFrame.lookAt(lHandPos, lHandPos + aimDir)
			end
			if chargeLight then
				local ramp = VFXToolkit.SubProgress(elapsed, 0.15, 0.80)
				chargeLight.Brightness = 0.95 * (0.5 + 0.5 * ramp)
			end
		elseif chargeSpawned and not chargeCleaned then
			chargeCleaned = true
			if chargeSparkEm then
				chargeSparkEm.Enabled = false
			end
			if chargeFireEm then
				chargeFireEm.Enabled = false
			end
			if chargeElasticBeam then
				chargeElasticBeam.Enabled = false
			end
			if chargeLight then
				chargeLight.Brightness = 0
			end
		end

		-- Release (0.88s): Detail_Usopp_KabutoSlingSnap Sakuga card in front of hands
		if not releaseCardFired and elapsed >= 0.88 then
			releaseCardFired = true
			local snapPos = lHandPos + rig.FlatFwd * (1.2 * scaleUnit)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(snapPos, snapPos + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_Usopp_KabutoSlingSnap,
				6 * scaleUnit,
				6 * scaleUnit,
				{
					Name = "UsoppKabutoSlingSnapCard",
					Color = Color3.fromRGB(65, 235, 115),
					DeepRimColor = Color3.fromRGB(190, 145, 12),
					Brightness = 4.0,
					StartScale = 1.0,
					EndScale = 11 / 6,
					LifeSec = 0.65,
					StartTransparency = 0.02,
				}
			)
		end

		-- 0.92-1.72s: Horizontal fiery pellet -> 8-stud Flame Phoenix flight
		if elapsed >= 0.92 and elapsed <= 1.72 then
			if not flightSpawned then
				flightSpawned = true
				local floorLaunch = resolveFloor(ctx, lHandPos)
				local levelY = math.max(lHandPos.Y, floorLaunch + 1.8 * scaleUnit)
				launchPos = Vector3.new(lHandPos.X, levelY, lHandPos.Z)

				local initHorizDir = rig.FlatFwd
				horizDir = initHorizDir
				travelDist = 28 * scaleUnit

				local rawTarget = getRawTargetPos(ctx)
				if rawTarget then
					local flatDelta = Vector3.new(rawTarget.X - launchPos.X, 0, rawTarget.Z - launchPos.Z)
					if flatDelta.Magnitude > 0.05 and flatDelta.Unit:Dot(initHorizDir) > 0.20 then
						horizDir = flatDelta.Unit
						travelDist = math.clamp(flatDelta.Magnitude, 5 * scaleUnit, 64)
					end
				end
				targetAtLaunchY = Vector3.new(launchPos.X + horizDir.X * travelDist, launchPos.Y, launchPos.Z + horizDir.Z * travelDist)

				-- Muzzle flash burst at slingshot fork
				local muzzleBurst = VFXToolkit.EmitSpriteBurst(folder, launchPos, VFXAssets.Textures.Ptc_SparkStreak, 12, {
					Name = "UsoppLaunchSparks",
					Color = ColorSequence.new(fireGold, fireOrange),
					Size = NumberSequence.new(1.25 * scaleUnit, 0),
					Speed = NumberRange.new(14 * scaleUnit, 28 * scaleUnit),
					Lifetime = NumberRange.new(0.18, 0.34),
					SpreadAngle = Vector2.new(35, 35),
					LightEmission = 0.80,
					Brightness = 4.0,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
				})
				muzzleBurst.CFrame = CFrame.lookAt(launchPos, launchPos + horizDir) * CFrame.Angles(math.rad(-90), 0, 0)

				local core = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SwirlSphere",
					Vector3.new(1.35 * scaleUnit, 1.35 * scaleUnit, 1.35 * scaleUnit),
					CFrame.lookAt(launchPos, launchPos + horizDir),
					fireGold,
					Enum.Material.ForceField,
					0.14
				)
				pelletCore = core
				phoenixLight = session.TrackLight(makeSafePointLight(core, fireOrange, 24 * scaleUnit, 1.45))
				phoenixFireEm = session.TrackEmitter(makeContinuousEmitter(
					core,
					VFXAssets.Textures.Canon_FirePhoenixWings,
					ColorSequence.new(fireGold, fireOrange),
					NumberSequence.new(2.8 * scaleUnit, 0.4 * scaleUnit),
					32,
					NumberRange.new(4 * scaleUnit, 10 * scaleUnit),
					NumberRange.new(0.20, 0.36),
					0.80,
					Vector2.new(55, 55),
					4.0
				))
				phoenixEmberEm = session.TrackEmitter(makeContinuousEmitter(
					core,
					VFXAssets.Textures.Ptc_SparkStreak,
					ColorSequence.new(fireGold, fireOrange),
					NumberSequence.new(1.1 * scaleUnit, 0),
					32,
					NumberRange.new(8 * scaleUnit, 18 * scaleUnit),
					NumberRange.new(0.25, 0.46),
					0.80,
					Vector2.new(65, 65),
					4.0
				))
				phoenixEmberEm.Acceleration = Vector3.new(0, -22 * scaleUnit, 0)

				-- Twin trailing Beam_AnimeFlame ribbons & 8-stud Flame Phoenix wings spawn at 1.05s morph
			end

			local flyU = clamp01((elapsed - 0.92) / (1.68 - 0.92))
			local curPos = launchPos:Lerp(targetAtLaunchY, flyU)
			curPos = Vector3.new(curPos.X, launchPos.Y, curPos.Z)

			local morphAlpha = easeOutCubic(VFXToolkit.SubProgress(elapsed, 1.05, 1.24))
			local fadeOutAlpha = VFXToolkit.SubProgress(elapsed, 1.64, 1.72)
			local flap = math.sin(math.max(0, elapsed - 1.05) * 26)
			local rightVec = Vector3.new(-horizDir.Z, 0, horizDir.X)

			local flightCF = CFrame.lookAt(curPos, curPos + horizDir)
				* CFrame.Angles(flap * 0.08 * morphAlpha, 0, flap * 0.14 * morphAlpha)

			if elapsed >= 0.95 and not phoenixWings then
				local wings = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_EnergyWingPair",
					Vector3.new(2.8 * scaleUnit, 2.38 * scaleUnit, 1.01 * scaleUnit),
					flightCF,
					fireOrange,
					Enum.Material.SmoothPlastic,
					0.10
				)
				phoenixWings = wings
				phoenixHighlight = session.TrackHighlight(makeSafeHighlight(wings, fireOrange, 0.88, fireGold, 0.08))

				if not birdCardFired then
					birdCardFired = true
					-- Detail_Usopp_PhoenixBirdHead faces -X on sheet; orient plane RightVector = -horizDir so beak charges forward along +horizDir
					local birdStart = curPos + horizDir * (0.6 * scaleUnit)
					local birdRight = Vector3.new(-horizDir.Z, 0, horizDir.X)
					VFXToolkit.SpawnSakugaCard3D(
						folder,
						CFrame.lookAt(birdStart, birdStart - birdRight, Vector3.yAxis),
						VFXAssets.Textures.Detail_Usopp_PhoenixBirdHead,
						8 * scaleUnit,
						8 * scaleUnit,
						{
							Name = "UsoppPhoenixBirdHeadCard",
							CrossPlanes = true,
							Color = fireOrange,
							DeepRimColor = fireGold,
							Brightness = 4.2,
							StartScale = 0.92,
							EndScale = 1.15,
							TravelOffset = targetAtLaunchY - birdStart,
							LifeSec = 0.70,
							StartTransparency = 0.02,
						}
					)
				end

				local function buildWingRibbon(tag: string)
					local frontA = VFXToolkit.MakeSafePart(
						folder,
						"PhoenixWingFront_" .. tag,
						Enum.PartType.Ball,
						Vector3.new(0.15, 0.15, 0.15),
						CFrame.lookAt(curPos, curPos + horizDir),
						fireOrange,
						Enum.Material.SmoothPlastic,
						1
					)
					local backA = VFXToolkit.MakeSafePart(
						folder,
						"PhoenixWingBack_" .. tag,
						Enum.PartType.Ball,
						Vector3.new(0.15, 0.15, 0.15),
						CFrame.lookAt(curPos, curPos + horizDir),
						fireCrimson,
						Enum.Material.SmoothPlastic,
						1
					)
					local a0 = Instance.new("Attachment")
					a0.Parent = frontA
					local a1 = Instance.new("Attachment")
					a1.Parent = backA
					local bm = session.TrackBeam(makeSafeBeam(
						frontA,
						a0,
						a1,
						VFXAssets.Textures.Beam_AnimeFlame,
						ColorSequence.new(fireGold, fireCrimson),
						2.4 * scaleUnit,
						0.5 * scaleUnit,
						0.80,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.12),
							NumberSequenceKeypoint.new(0.6, 0.34),
							NumberSequenceKeypoint.new(1, 0.96),
						}),
						4.0
					))
					bm.TextureMode = Enum.TextureMode.Stretch
					return frontA, backA, bm
				end

				wingTrailFrontA, wingTrailBackA, wingBeamA = buildWingRibbon("L")
				wingTrailFrontB, wingTrailBackB, wingBeamB = buildWingRibbon("R")
			end

			if pelletCore and pelletCore.Parent then
				local coreDia = lerpNum(1.15, 2.35, morphAlpha) * scaleUnit
				pelletCore.Size = Vector3.new(coreDia, coreDia, coreDia * 1.25)
				pelletCore.CFrame = flightCF
				pelletCore.Color = fireGold:Lerp(fireOrange, morphAlpha * 0.65)
				pelletCore.Transparency = lerpNum(0.14, 1, fadeOutAlpha)
			end

			if phoenixWings and phoenixWings.Parent then
				local wingSpan = lerpNum(2.8, 10.0, morphAlpha) * scaleUnit
				local wingHeight = (lerpNum(2.38, 8.50, morphAlpha) + flap * 0.45 * morphAlpha) * scaleUnit
				local wingDepth = lerpNum(1.01, 3.60, morphAlpha) * scaleUnit
				phoenixWings.Size = Vector3.new(wingSpan, math.max(0.5 * scaleUnit, wingHeight), wingDepth)
				phoenixWings.CFrame = flightCF
				phoenixWings.Transparency = lerpNum(0.10, 1, fadeOutAlpha)
			end

			if phoenixHighlight and phoenixHighlight.Parent then
				if elapsed >= 0.95 then
					local hlFade = VFXToolkit.SubProgress(elapsed, 1.56, 1.70)
					phoenixHighlight.FillTransparency = lerpNum(0.88, 1, hlFade)
					phoenixHighlight.OutlineTransparency = lerpNum(0.08, 1, hlFade)
					if hlFade >= 1 then
						phoenixHighlight:Destroy()
						phoenixHighlight = nil
					end
				end
			end

			if elapsed >= 1.05 and elapsed <= 1.68 then
				local tipSpread = lerpNum(0.8, 3.3, morphAlpha) * scaleUnit
				local trailLen = lerpNum(2.5, 9.5, morphAlpha) * scaleUnit
				local lTip = curPos - rightVec * tipSpread - horizDir * (0.4 * scaleUnit)
				local rTip = curPos + rightVec * tipSpread - horizDir * (0.4 * scaleUnit)
				local lTail = lTip - horizDir * trailLen + Vector3.new(0, flap * 0.35 * scaleUnit, 0)
				local rTail = rTip - horizDir * trailLen - Vector3.new(0, flap * 0.35 * scaleUnit, 0)

				if wingTrailFrontA and wingTrailFrontA.Parent then
					wingTrailFrontA.CFrame = CFrame.lookAt(lTip, lTip + horizDir)
				end
				if wingTrailBackA and wingTrailBackA.Parent then
					wingTrailBackA.CFrame = CFrame.lookAt(lTail, lTail + horizDir)
				end
				if wingTrailFrontB and wingTrailFrontB.Parent then
					wingTrailFrontB.CFrame = CFrame.lookAt(rTip, rTip + horizDir)
				end
				if wingTrailBackB and wingTrailBackB.Parent then
					wingTrailBackB.CFrame = CFrame.lookAt(rTail, rTail + horizDir)
				end
				if wingBeamA then
					wingBeamA.Enabled = true
				end
				if wingBeamB then
					wingBeamB.Enabled = true
				end
			else
				if wingBeamA then
					wingBeamA.Enabled = false
				end
				if wingBeamB then
					wingBeamB.Enabled = false
				end
			end

			if elapsed >= 1.68 then
				if phoenixFireEm then
					phoenixFireEm.Enabled = false
				end
				if phoenixEmberEm then
					phoenixEmberEm.Enabled = false
				end
			end
			if phoenixLight then
				phoenixLight.Brightness = 1.45 * (1 - fadeOutAlpha)
			end
		elseif flightSpawned and not flightCleaned then
			flightCleaned = true
			if phoenixFireEm then
				phoenixFireEm.Enabled = false
			end
			if phoenixEmberEm then
				phoenixEmberEm.Enabled = false
			end
			if wingBeamA then
				wingBeamA.Enabled = false
			end
			if wingBeamB then
				wingBeamB.Enabled = false
			end
			if phoenixLight then
				phoenixLight.Brightness = 0
			end
			if pelletCore and pelletCore.Parent then
				pelletCore.Transparency = 1
			end
			if phoenixWings and phoenixWings.Parent then
				phoenixWings.Transparency = 1
			end
			if phoenixHighlight and phoenixHighlight.Parent then
				phoenixHighlight:Destroy()
				phoenixHighlight = nil
			end
		end

		-- 1.62s: FlameFeatherScatter crossed-plane card + 1.68-2.35s Explosive Fire Bird Star Sakuga detonation
		if elapsed >= 1.62 and not impactFeatherFired then
			impactFeatherFired = true
			local fGroundY = resolveFloor(ctx, targetAtLaunchY)
			local scatterPos = Vector3.new(targetAtLaunchY.X, math.max(fGroundY + 3.2 * scaleUnit, launchPos.Y), targetAtLaunchY.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(scatterPos, scatterPos + horizDir, Vector3.yAxis),
				VFXAssets.Textures.Detail_Usopp_FlameFeatherScatter,
				14 * scaleUnit,
				14 * scaleUnit,
				{
					Name = "UsoppFlameFeatherScatterCard",
					CrossPlanes = true,
					Color = fireOrange,
					DeepRimColor = fireGold,
					Brightness = 4.2,
					StartScale = 1.0,
					EndScale = 22 / 14,
					LifeSec = 0.95,
					StartTransparency = 0.02,
				}
			)
		end
		if elapsed >= 1.68 and elapsed <= 2.35 then
			if not detSpawned then
				detSpawned = true
				local groundY = resolveFloor(ctx, targetAtLaunchY)
				detGroundPos = Vector3.new(targetAtLaunchY.X, groundY, targetAtLaunchY.Z)
				local blastPos = Vector3.new(targetAtLaunchY.X, math.max(groundY + 1.4 * scaleUnit, launchPos.Y), targetAtLaunchY.Z)

				VFXToolkit.SpawnSakugaHitFlash(folder, blastPos, fireOrange, 1.65 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, detGroundPos, {
					Radius = 11 * scaleUnit,
					PrimaryColor = fireOrange,
					SecondaryColor = fireGold,
					LifeSec = 1.05,
					RockCount = 6,
					LightningCount = 0,
					PlumeHeight = 20 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, blastPos, VFXAssets.Textures.Canon_FirePhoenixWings, 6, {
					Name = "UsoppFirePhoenixCanonBurst",
					Color = ColorSequence.new(fireGold, fireOrange),
					Size = NumberSequence.new(6.8 * scaleUnit, 11.5 * scaleUnit),
					Speed = NumberRange.new(4 * scaleUnit, 12 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.46),
					SpreadAngle = Vector2.new(165, 95),
					LightEmission = 0.80,
					Brightness = 4.2,
				})

				local detAnchor = VFXToolkit.MakeSafePart(
					folder,
					"UsoppDetLightAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(blastPos),
					fireOrange,
					Enum.Material.SmoothPlastic,
					1
				)
				detLight = session.TrackLight(makeSafePointLight(detAnchor, fireOrange, 30 * scaleUnit, 1.50))
			end

			local expU = VFXToolkit.SubProgress(elapsed, 1.68, 2.35)
			if detLight then
				detLight.Brightness = 1.50 * (1 - expU)
			end
		elseif detSpawned and not detCleaned then
			detCleaned = true
			if detLight then
				detLight.Brightness = 0
			end
		end
	end)
end

-- ============================================================================
-- 2. OP_Chopper: Sakura Miracle (Duration = 2.50s)
-- ============================================================================
local CHOPPER_DURATION = 2.50

local function computeChopperPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local breath = math.sin(t * 7.2) * liveW
	local sway = math.sin(t * 5.6) * liveW

	-- 0.00-0.42s: Right hand tosses Rumble Ball up to open mouth
	local poseRumbleToss = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.18, 0),
		Root = Vector3.new(4, -6, 0),
		Waist = Vector3.new(6 + breath * 1.2, -10, 0),
		Neck = Vector3.new(18, 6, 0),
		RightShoulder = Vector3.new(105 + breath * 2.0, -24, -12),
		RightElbow = Vector3.new(112, 0, 0),
		RightWrist = Vector3.new(16, 0, 0),
		LeftShoulder = Vector3.new(18, 0, -26),
		LeftElbow = Vector3.new(44, 0, 0),
		LeftHip = Vector3.new(26, 8, -8),
		LeftKnee = Vector3.new(-36, 0, 0),
		LeftAnkle = Vector3.new(10, 0, 0),
		RightHip = Vector3.new(22, -8, 8),
		RightKnee = Vector3.new(-32, 0, 0),
		RightAnkle = Vector3.new(10, 0, 0),
	})

	-- 0.42-0.98s: Joyful mid-air leap + continuous 360-deg spin with arms wide
	local spinAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.42, 0.98))
	local spinDeg = 360 * spinAlpha
	local poseAirSpin = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, 0.08, 0),
		Root = Vector3.new(-6, spinDeg, 0),
		Waist = Vector3.new(8, 0, 0),
		Neck = Vector3.new(10, 0, 0),
		LeftShoulder = Vector3.new(44, 0, -78),
		RightShoulder = Vector3.new(44, 0, 78),
		LeftElbow = Vector3.new(22, 0, 0),
		RightElbow = Vector3.new(22, 0, 0),
		LeftHip = Vector3.new(38, 0, -10),
		LeftKnee = Vector3.new(-54, 0, 0),
		LeftAnkle = Vector3.new(14, 0, 0),
		RightHip = Vector3.new(34, 0, 10),
		RightKnee = Vector3.new(-48, 0, 0),
		RightAnkle = Vector3.new(14, 0, 0),
	})

	-- 0.98-1.95s: Graceful landing with wide welcoming open arms & cheerful sway
	local poseWelcomeOpen = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.10, 0),
		Root = Vector3.new(0, 0, sway * 3),
		Waist = Vector3.new(8 + breath * 1.8, sway * 9, sway * 4),
		Neck = Vector3.new(6, -sway * 7, 0),
		LeftShoulder = Vector3.new(26 + breath * 2.2, 0, -74 - sway * 3),
		RightShoulder = Vector3.new(26 + breath * 2.2, 0, 74 + sway * 3),
		LeftElbow = Vector3.new(24, 0, 0),
		RightElbow = Vector3.new(24, 0, 0),
		LeftWrist = Vector3.new(0, 12, -10),
		RightWrist = Vector3.new(0, -12, 10),
		LeftHip = Vector3.new(18, 10, -12),
		LeftKnee = Vector3.new(-26, 0, 0),
		LeftAnkle = Vector3.new(8, 0, 0),
		RightHip = Vector3.new(18, -10, 12),
		RightKnee = Vector3.new(-26, 0, 0),
		RightAnkle = Vector3.new(8, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.42 then
		pose = poseRumbleToss
		hoverY = 0
	elseif t <= 0.98 then
		local leapBlend = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.42, 0.56))
		local baseAir = VFXToolkit.LerpPose(poseRumbleToss, poseAirSpin, leapBlend)
		-- Preserve exact continuous Root.Y spin angle during the jump
		baseAir.Root = CFrame.new(0, lerpNum(-0.18, 0.08, leapBlend), 0)
			* CFrame.Angles(math.rad(lerpNum(4, -6, leapBlend)), math.rad(lerpNum(-6, 0, leapBlend) + spinDeg), 0)
		pose = baseAir
		hoverY = math.sin(VFXToolkit.SubProgress(t, 0.42, 1.04) * math.pi) * 2.4
	elseif t <= 1.95 then
		local landA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.98, 1.18))
		local spinEndHover = math.sin(VFXToolkit.SubProgress(0.98, 0.42, 1.04) * math.pi) * 2.4
		pose = VFXToolkit.LerpPose(poseAirSpin, poseWelcomeOpen, landA)
		hoverY = lerpNum(spinEndHover, 0, landA)
	else
		local exitBounce = math.sin(VFXToolkit.SubProgress(t, 1.95, safeDur) * math.pi) * 0.25
		pose = poseWelcomeOpen
		hoverY = exitBounce
	end

	return finalizePose(pose, hoverY, lungeZ, t, safeDur, rigScale)
end

local function playChopperVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Chopper_SakuraMiracleVFX", CHOPPER_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 14 * scaleUnit, 56)

	local rumbleGold = Color3.fromRGB(255, 210, 30)
	local sakuraLight = Color3.fromRGB(255, 105, 180)
	local sakuraDeep = Color3.fromRGB(165, 24, 95)
	local sakuraMist = Color3.fromRGB(255, 195, 225)
	local healEmerald = Color3.fromRGB(35, 235, 145)

	-- Phase 1: Rumble Ball orb rising to mouth (0.12-0.42s)
	local rumbleSpawned = false
	local rumbleCleaned = false
	local rumbleCardFired = false
	local rumbleOrb: BasePart? = nil
	local rumblePopFired = false

	-- Phase 2: Sweeping Sakura Miracle whirlwind & emerald heal motes (0.85-2.35s)
	local sakuraFloorFired = false
	local sakuraFloorPlate: Part? = nil
	local healPillarSpawned = false
	local healPillarCleaned = false
	local healPillarBot: Part? = nil
	local healPillarTop: Part? = nil
	local healPillarBeams: { Beam } = {}
	local sakuraSpawned = false
	local sakuraCleaned = false
	local sakuraCenterGround = targetGround
	local sakuraOrbitAnchors: { { Top: Part, Bot: Part, BeamFlow: Beam, BeamSpiral: Beam, Phase: number } } = {}
	local petalEmitterTarget: ParticleEmitter? = nil
	local petalEmitterSelf: ParticleEmitter? = nil
	local smokeEmitterTarget: ParticleEmitter? = nil
	local healEmitterTarget: ParticleEmitter? = nil
	local healEmitterSelf: ParticleEmitter? = nil
	local sakuraAnchorTarget: Part? = nil
	local sakuraAnchorSelf: Part? = nil
	local sakuraLightObj: PointLight? = nil
	local nextRingTime = 0.88

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)
		local headPos = samplePartPos(ctx, "Head", rig, scaleUnit)

		-- 0.12-0.42s: Small golden Rumble Ball orb rising to mouth + 0.22s Detail_Chopper_RumbleBallGlow card
		if not rumbleCardFired and elapsed >= 0.22 then
			rumbleCardFired = true
			local cardPos = rHandPos + Vector3.new(0, 0.9 * scaleUnit, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(cardPos, cardPos + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_Chopper_RumbleBallGlow,
				5 * scaleUnit,
				5 * scaleUnit,
				{
					Name = "ChopperRumbleBallGlowCard",
					Color = rumbleGold,
					DeepRimColor = sakuraLight,
					Brightness = 4.0,
					StartScale = 1.0,
					EndScale = 2.0,
					SpinDegPerSec = 260,
					LifeSec = 0.75,
					StartTransparency = 0.02,
				}
			)
		end

		if elapsed >= 0.12 and elapsed <= 0.42 then
			if not rumbleSpawned then
				rumbleSpawned = true
				rumbleOrb = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SwirlSphere",
					Vector3.new(0.46 * scaleUnit, 0.46 * scaleUnit, 0.46 * scaleUnit),
					CFrame.new(rHandPos),
					rumbleGold,
					Enum.Material.ForceField,
					0.14
				)
			end
			local tossU = VFXToolkit.SubProgress(elapsed, 0.12, 0.39)
			local arcPos = rHandPos:Lerp(headPos + rig.FlatFwd * (0.28 * scaleUnit), tossU)
				+ Vector3.new(0, math.sin(tossU * math.pi) * 0.65 * scaleUnit, 0)
			if rumbleOrb and rumbleOrb.Parent then
				rumbleOrb.CFrame = CFrame.new(arcPos)
				local shrink = if elapsed >= 0.37 then VFXToolkit.SubProgress(elapsed, 0.37, 0.42) else 0
				rumbleOrb.Transparency = lerpNum(0.14, 1, shrink)
			end
			if elapsed >= 0.37 and not rumblePopFired then
				rumblePopFired = true
				VFXToolkit.EmitSpriteBurst(folder, headPos + rig.FlatFwd * (0.3 * scaleUnit), VFXAssets.Textures.Ptc_SparkleStar, 6, {
					Name = "ChopperRumbleSwallowSpark",
					Color = ColorSequence.new(rumbleGold, sakuraLight),
					Size = NumberSequence.new(0.95 * scaleUnit, 0),
					Speed = NumberRange.new(3 * scaleUnit, 7 * scaleUnit),
					Lifetime = NumberRange.new(0.18, 0.30),
					LightEmission = 0.78,
					Brightness = 3.6,
				})
			end
		elseif rumbleSpawned and not rumbleCleaned then
			rumbleCleaned = true
			if rumbleOrb and rumbleOrb.Parent then
				rumbleOrb.Transparency = 1
			end
		end

		-- 0.80s: Flush rotating self-lit Detail_Chopper_SakuraVortexFloor plate on targetGround
		if not sakuraFloorFired and elapsed >= 0.80 then
			sakuraFloorFired = true
			local fGround = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, 12 * scaleUnit, 56)
			sakuraCenterGround = fGround
			sakuraFloorPlate = VFXToolkit.SpawnDecalPlate(
				folder,
				"ChopperSakuraVortexFloor",
				VFXAssets.Textures.Detail_Chopper_SakuraVortexFloor,
				Vector3.new(fGround.X, resolveFloor(ctx, fGround) + 0.06, fGround.Z),
				26 * scaleUnit,
				sakuraLight,
				0.04,
				1.65,
				0
			)
		end
		if sakuraFloorPlate and sakuraFloorPlate.Parent then
			sakuraFloorPlate.CFrame = CFrame.new(sakuraFloorPlate.Position) * CFrame.Angles(0, elapsed * 1.4, 0)
		end

		-- 0.95-2.20s: 4-plane vertical scrolling Beam around Chopper (Detail_Chopper_HealingLightPillar)
		if elapsed >= 0.95 and elapsed <= 2.20 then
			local sFloorY = resolveFloor(ctx, rig.RootPos)
			local botPos = Vector3.new(rig.RootPos.X, sFloorY + 0.15, rig.RootPos.Z)
			local topPos = botPos + Vector3.new(0, 14 * scaleUnit, 0)
			if not healPillarSpawned then
				healPillarSpawned = true
				local pBot = VFXToolkit.MakeSafePart(folder, "ChopperHealPillarBot", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(botPos), healEmerald, Enum.Material.SmoothPlastic, 1)
				local pTop = VFXToolkit.MakeSafePart(folder, "ChopperHealPillarTop", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(topPos), sakuraLight, Enum.Material.SmoothPlastic, 1)
				healPillarBot = pBot
				healPillarTop = pTop
				for _, deg in ipairs({ 0, 45, 90, 135 }) do
					local rad = math.rad(deg)
					local wDir = Vector3.new(math.cos(rad), 0, math.sin(rad))
					local basis = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, wDir)
					local a0 = Instance.new("Attachment"); a0.CFrame = basis; a0.Parent = pBot
					local a1 = Instance.new("Attachment"); a1.CFrame = basis; a1.Parent = pTop
					local bm = session.TrackBeam(makeSafeBeam(
						pBot,
						a0,
						a1,
						VFXAssets.Textures.Detail_Chopper_HealingLightPillar,
						ColorSequence.new(Color3.fromRGB(45, 245, 155), sakuraLight),
						7.5 * scaleUnit,
						9.0 * scaleUnit,
						0.78,
						NumberSequence.new(0.12),
						3.6
					))
					bm.FaceCamera = false
					bm.Segments = 4
					bm.TextureLength = 10 * scaleUnit
					bm.TextureSpeed = 4.5
					table.insert(healPillarBeams, bm)
				end
			end
			if healPillarBot and healPillarBot.Parent then
				healPillarBot.CFrame = CFrame.new(botPos)
			end
			if healPillarTop and healPillarTop.Parent then
				healPillarTop.CFrame = CFrame.new(topPos)
			end
			local pFade = VFXToolkit.SubProgress(elapsed, 1.92, 2.20)
			for _, bm in ipairs(healPillarBeams) do
				if bm.Parent then
					bm.Transparency = NumberSequence.new(lerpNum(0.12, 1, pFade))
				end
			end
		elseif healPillarSpawned and not healPillarCleaned then
			healPillarCleaned = true
			for _, bm in ipairs(healPillarBeams) do
				if bm.Parent then bm.Enabled = false end
			end
		end

		-- 0.85-2.35s: Sweeping pink sakura whirlwind & emerald healing motes
		if elapsed >= 0.85 and elapsed <= 2.35 then
			if not sakuraSpawned then
				sakuraSpawned = true
				local selfFloorY = resolveFloor(ctx, rig.RootPos)
				local selfGround = Vector3.new(rig.RootPos.X, selfFloorY, rig.RootPos.Z)
				sakuraCenterGround = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, 12 * scaleUnit, 56)

				local tAnchor = VFXToolkit.MakeSafePart(
					folder,
					"ChopperSakuraTargetCenter",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(sakuraCenterGround + Vector3.new(0, 1.5 * scaleUnit, 0)),
					sakuraLight,
					Enum.Material.SmoothPlastic,
					1
				)
				sakuraAnchorTarget = tAnchor
				sakuraLightObj = session.TrackLight(makeSafePointLight(tAnchor, sakuraDeep, 32 * scaleUnit, 1.25))

				local sAnchor = VFXToolkit.MakeSafePart(
					folder,
					"ChopperSakuraSelfCenter",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(selfGround + Vector3.new(0, 1.5 * scaleUnit, 0)),
					sakuraLight,
					Enum.Material.SmoothPlastic,
					1
				)
				sakuraAnchorSelf = sAnchor

				-- Vivid Canon_SakuraPetal + Canon_RobinFleurBurst emitters
				petalEmitterTarget = session.TrackEmitter(makeContinuousEmitter(
					tAnchor,
					VFXAssets.Textures.Canon_SakuraPetal,
					ColorSequence.new(sakuraMist, sakuraDeep),
					NumberSequence.new(1.35 * scaleUnit, 0.72 * scaleUnit),
					56,
					NumberRange.new(10 * scaleUnit, 22 * scaleUnit),
					NumberRange.new(0.55, 1.05),
					0.72,
					Vector2.new(165, 65),
					3.4
				))
				petalEmitterTarget.Acceleration = Vector3.new(0, 4.5 * scaleUnit, 0)

				petalEmitterSelf = session.TrackEmitter(makeContinuousEmitter(
					sAnchor,
					VFXAssets.Textures.Canon_SakuraPetal,
					ColorSequence.new(sakuraLight, sakuraMist),
					NumberSequence.new(1.05 * scaleUnit, 0.60 * scaleUnit),
					34,
					NumberRange.new(7 * scaleUnit, 16 * scaleUnit),
					NumberRange.new(0.45, 0.90),
					0.72,
					Vector2.new(165, 55),
					3.4
				))
				petalEmitterSelf.Acceleration = Vector3.new(0, 5.0 * scaleUnit, 0)

				-- Deep rose-contrast smoke base
				smokeEmitterTarget = session.TrackEmitter(makeContinuousEmitter(
					tAnchor,
					VFXAssets.Textures.Ptc_AnimeSmokeCloud,
					ColorSequence.new(sakuraDeep, sakuraLight),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 2.6 * scaleUnit),
						NumberSequenceKeypoint.new(0.6, 5.2 * scaleUnit),
						NumberSequenceKeypoint.new(1, 7.0 * scaleUnit),
					}),
					18,
					NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					NumberRange.new(0.48, 0.82),
					0.28,
					Vector2.new(180, 24),
					2.6
				))
				smokeEmitterTarget.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.42),
					NumberSequenceKeypoint.new(0.6, 0.60),
					NumberSequenceKeypoint.new(1, 1),
				})

				-- Uplifting vivid emerald Ptc_SparkleStar healing motes
				healEmitterTarget = session.TrackEmitter(makeContinuousEmitter(
					tAnchor,
					VFXAssets.Textures.Ptc_SparkleStar,
					ColorSequence.new(healEmerald, Color3.fromRGB(190, 255, 225)),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1.0 * scaleUnit),
						NumberSequenceKeypoint.new(0.5, 1.5 * scaleUnit),
						NumberSequenceKeypoint.new(1, 0),
					}),
					26,
					NumberRange.new(5 * scaleUnit, 12 * scaleUnit),
					NumberRange.new(0.55, 0.95),
					0.78,
					Vector2.new(120, 35),
					3.6
				))
				healEmitterTarget.Acceleration = Vector3.new(0, 12 * scaleUnit, 0)

				healEmitterSelf = session.TrackEmitter(makeContinuousEmitter(
					sAnchor,
					VFXAssets.Textures.Ptc_SparkleStar,
					ColorSequence.new(healEmerald, Color3.fromRGB(190, 255, 225)),
					NumberSequence.new(1.15 * scaleUnit, 0),
					22,
					NumberRange.new(4 * scaleUnit, 10 * scaleUnit),
					NumberRange.new(0.50, 0.85),
					0.78,
					Vector2.new(110, 35),
					3.6
				))
				healEmitterSelf.Acceleration = Vector3.new(0, 11 * scaleUnit, 0)

				-- Twin spiraling pink Beam_EnergyFlow & Beam_EnergySpiral ribbons (#F9A8D4 -> #F472B6, LightEmission = 0.45)
				for idx = 1, 2 do
					local phase = (idx - 1) * math.pi
					local botPart = VFXToolkit.MakeSafePart(
						folder,
						"SakuraRibbonBot_" .. tostring(idx),
						Enum.PartType.Ball,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(sakuraCenterGround),
						sakuraLight,
						Enum.Material.SmoothPlastic,
						1
					)
					local topPart = VFXToolkit.MakeSafePart(
						folder,
						"SakuraRibbonTop_" .. tostring(idx),
						Enum.PartType.Ball,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(sakuraCenterGround + Vector3.new(0, 11 * scaleUnit, 0)),
						sakuraDeep,
						Enum.Material.SmoothPlastic,
						1
					)
					local att0 = Instance.new("Attachment")
					att0.Parent = botPart
					local att1 = Instance.new("Attachment")
					att1.Parent = topPart

					local flowBm = session.TrackBeam(makeSafeBeam(
						botPart,
						att0,
						att1,
						VFXAssets.Textures.Beam_EnergyFlow,
						ColorSequence.new(sakuraLight, sakuraDeep),
						3.4 * scaleUnit,
						2.4 * scaleUnit,
						0.76,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.86),
							NumberSequenceKeypoint.new(0.35, 0.16),
							NumberSequenceKeypoint.new(0.75, 0.24),
							NumberSequenceKeypoint.new(1, 0.92),
						}),
						3.4
					))
					flowBm.TextureLength = 10
					flowBm.TextureSpeed = 3.2
					flowBm.Segments = 18
					flowBm.CurveSize0 = 6.8 * scaleUnit
					flowBm.CurveSize1 = -6.8 * scaleUnit

					local spiralBm = session.TrackBeam(makeSafeBeam(
						botPart,
						att0,
						att1,
						VFXAssets.Textures.Beam_EnergySpiral,
						ColorSequence.new(sakuraDeep, sakuraLight),
						2.8 * scaleUnit,
						2.0 * scaleUnit,
						0.76,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.88),
							NumberSequenceKeypoint.new(0.4, 0.20),
							NumberSequenceKeypoint.new(1, 0.94),
						}),
						3.4
					))
					spiralBm.TextureLength = 12
					spiralBm.TextureSpeed = 4.0
					spiralBm.Segments = 18
					spiralBm.CurveSize0 = -5.5 * scaleUnit
					spiralBm.CurveSize1 = 5.5 * scaleUnit

					table.insert(sakuraOrbitAnchors, {
						Top = topPart,
						Bot = botPart,
						BeamFlow = flowBm,
						BeamSpiral = spiralBm,
						Phase = phase,
					})
				end
			end

			local sFloor = resolveFloor(ctx, rig.RootPos)
			if sakuraAnchorSelf and sakuraAnchorSelf.Parent then
				sakuraAnchorSelf.CFrame = CFrame.new(rig.RootPos.X, sFloor + 1.5 * scaleUnit, rig.RootPos.Z)
			end

			local wU = VFXToolkit.SubProgress(elapsed, 0.85, 2.35)
			local orbitSpin = elapsed * 4.4
			local radiusBot = lerpNum(4.5, 9.5, easeOutCubic(VFXToolkit.SubProgress(wU, 0, 0.45))) * scaleUnit
			local radiusTop = radiusBot * 1.32
			local swirlH = lerpNum(7.5, 13.5, VFXToolkit.SubProgress(wU, 0, 0.6)) * scaleUnit

			for _, item in ipairs(sakuraOrbitAnchors) do
				local angB = orbitSpin + item.Phase
				local angT = angB + math.pi * 0.72
				local bPos = sakuraCenterGround + Vector3.new(math.cos(angB) * radiusBot, 0.8 * scaleUnit, math.sin(angB) * radiusBot)
				local tPos = sakuraCenterGround + Vector3.new(math.cos(angT) * radiusTop, swirlH, math.sin(angT) * radiusTop)
				local bTangent = Vector3.new(-math.sin(angB), 0.35, math.cos(angB)).Unit
				local tTangent = Vector3.new(-math.sin(angT), 0.35, math.cos(angT)).Unit

				if item.Bot.Parent then
					item.Bot.CFrame = CFrame.lookAt(bPos, bPos + bTangent)
				end
				if item.Top.Parent then
					item.Top.CFrame = CFrame.lookAt(tPos, tPos + tTangent)
				end
				local ribbonWave = math.sin(elapsed * 5.0 + item.Phase) * (6.2 * scaleUnit)
				if item.BeamFlow.Parent then
					item.BeamFlow.CurveSize0 = ribbonWave
					item.BeamFlow.CurveSize1 = -ribbonWave
				end
				if item.BeamSpiral.Parent then
					item.BeamSpiral.CurveSize0 = -ribbonWave * 0.85
					item.BeamSpiral.CurveSize1 = ribbonWave * 0.85
				end
			end

			-- Periodic vivid rose-pink sakura waves + Canon_RobinFleurBurst + Ptc_WindPressureRing
			if elapsed >= nextRingTime and elapsed <= 1.85 then
				nextRingTime = elapsed + 0.42
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(3.0 * scaleUnit, 0.24 * scaleUnit, 3.0 * scaleUnit),
					CFrame.new(sakuraCenterGround + Vector3.new(0, 0.22, 0)),
					sakuraLight,
					Enum.Material.Neon,
					0.24,
					0.62,
					{
						Size = Vector3.new(23.0 * scaleUnit, 0.14 * scaleUnit, 23.0 * scaleUnit),
						Transparency = 1,
					}
				)
				VFXToolkit.EmitSpriteBurst(folder, sakuraCenterGround + Vector3.new(0, 1.2 * scaleUnit, 0), VFXAssets.Textures.Canon_SakuraPetal, 18, {
					Name = "ChopperSakuraWaveBurst",
					Color = ColorSequence.new(sakuraMist, sakuraDeep),
					Size = NumberSequence.new(1.5 * scaleUnit, 0.6 * scaleUnit),
					Speed = NumberRange.new(14 * scaleUnit, 28 * scaleUnit),
					Lifetime = NumberRange.new(0.45, 0.85),
					SpreadAngle = Vector2.new(165, 45),
					LightEmission = 0.72,
					Brightness = 3.4,
				})
				VFXToolkit.EmitSpriteBurst(folder, sakuraCenterGround + Vector3.new(0, 1.4 * scaleUnit, 0), VFXAssets.Textures.Canon_RobinFleurBurst, 6, {
					Name = "ChopperFleurBurst",
					Color = ColorSequence.new(sakuraMist, sakuraDeep),
					Size = NumberSequence.new(4.2 * scaleUnit, 6.8 * scaleUnit),
					Speed = NumberRange.new(6 * scaleUnit, 14 * scaleUnit),
					Lifetime = NumberRange.new(0.35, 0.62),
					SpreadAngle = Vector2.new(165, 45),
					LightEmission = 0.74,
					Brightness = 3.4,
				})
				VFXToolkit.EmitSpriteBurst(folder, sakuraCenterGround + Vector3.new(0, 0.8 * scaleUnit, 0), VFXAssets.Textures.Ptc_WindPressureRing, 3, {
					Name = "ChopperSakuraWindRing",
					Color = ColorSequence.new(sakuraLight, sakuraDeep),
					Size = NumberSequence.new(4.5 * scaleUnit, 11.5 * scaleUnit),
					Speed = NumberRange.new(2 * scaleUnit, 6 * scaleUnit),
					Lifetime = NumberRange.new(0.32, 0.54),
					SpreadAngle = Vector2.new(160, 25),
					LightEmission = 0.70,
					Brightness = 3.4,
				})
			end

			local fadeOut = VFXToolkit.SubProgress(elapsed, 2.02, 2.35)
			local emitActive = elapsed <= 2.04
			if petalEmitterTarget then
				petalEmitterTarget.Enabled = emitActive
			end
			if petalEmitterSelf then
				petalEmitterSelf.Enabled = emitActive
			end
			if smokeEmitterTarget then
				smokeEmitterTarget.Enabled = emitActive
			end
			if healEmitterTarget then
				healEmitterTarget.Enabled = emitActive
			end
			if healEmitterSelf then
				healEmitterSelf.Enabled = emitActive
			end
			if sakuraLightObj then
				sakuraLightObj.Brightness = 1.25 * (1 - fadeOut)
			end
		elseif sakuraSpawned and not sakuraCleaned then
			sakuraCleaned = true
			if petalEmitterTarget then
				petalEmitterTarget.Enabled = false
			end
			if petalEmitterSelf then
				petalEmitterSelf.Enabled = false
			end
			if smokeEmitterTarget then
				smokeEmitterTarget.Enabled = false
			end
			if healEmitterTarget then
				healEmitterTarget.Enabled = false
			end
			if healEmitterSelf then
				healEmitterSelf.Enabled = false
			end
			for _, item in ipairs(sakuraOrbitAnchors) do
				if item.BeamFlow.Parent then
					item.BeamFlow.Enabled = false
				end
				if item.BeamSpiral.Parent then
					item.BeamSpiral.Enabled = false
				end
			end
			if sakuraLightObj then
				sakuraLightObj.Brightness = 0
			end
		end
	end)
end

-- ============================================================================
-- 3. OP_Nami: Zeus Breeze Tempo (Duration = 2.70s)
-- ============================================================================
local NAMI_DURATION = 2.70

local function computeNamiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local breath = math.sin(t * 6.5) * liveW

	-- 0.00-0.92s: Graceful overhead Sorcery Clima-Tact twirl via smooth sin/cos arcs
	local twirlTheta = t * 9.2
	local twS = math.sin(twirlTheta)
	local twC = math.cos(twirlTheta)

	local poseTwirl = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.06, 0),
		Root = Vector3.new(2, 0, 0),
		Waist = Vector3.new(-4 + twS * 5, twC * 14, twS * 6),
		Neck = Vector3.new(-8, -twC * 8, 0),
		RightShoulder = Vector3.new(150 + twS * 18, twC * 24, 20 + twC * 26),
		RightElbow = Vector3.new(34 + math.sin(twirlTheta + 0.8) * 18, 0, twC * 14),
		RightWrist = Vector3.new(12, twS * 24, 0),
		LeftShoulder = Vector3.new(14, 0, -30 + twS * 6),
		LeftElbow = Vector3.new(42, 0, 24),
		LeftHip = Vector3.new(14, 8, -8),
		LeftKnee = Vector3.new(-18, 0, 0),
		LeftAnkle = Vector3.new(4, 0, 0),
		RightHip = Vector3.new(-8, -8, 8),
		RightKnee = Vector3.new(-14, 0, 0),
		RightAnkle = Vector3.new(6, 0, 0),
	})

	-- 3 downward staff-sweep beats (1.02s, 1.42s, 1.82s)
	local function makeSweepPose(yawDir: number, raiseAlpha: number): VFXToolkit.R15SkillPose
		local shX = lerpNum(46, 148, raiseAlpha)
		local elX = lerpNum(18, 46, raiseAlpha)
		local waistX = lerpNum(-18, 6, raiseAlpha)
		return VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Root = Vector3.new(-2, 0, 0),
			Waist = Vector3.new(waistX + breath * 1.1, yawDir * 18, yawDir * 5),
			Neck = Vector3.new(-waistX * 0.7, -yawDir * 16, 0),
			RightShoulder = Vector3.new(shX, -yawDir * 12, 16 + yawDir * 18),
			RightElbow = Vector3.new(elX, 0, 0),
			RightWrist = Vector3.new(lerpNum(-18, 12, raiseAlpha), 0, 0),
			LeftShoulder = Vector3.new(28, 12, -32),
			LeftElbow = Vector3.new(64, 0, 24),
			LeftHip = Vector3.new(28, 8, -8),
			LeftKnee = Vector3.new(-36, 0, 0),
			LeftAnkle = Vector3.new(8, 0, 0),
			RightHip = Vector3.new(-18, -10, 10),
			RightKnee = Vector3.new(-22, 0, 0),
			RightAnkle = Vector3.new(12, 0, 0),
		})
	end

	-- 2.08-2.70s: Sassy staff-on-shoulder pose with left hand on hip
	local poseSassyShoulder = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.05, 0),
		Root = Vector3.new(0, -10, 0),
		Waist = Vector3.new(6 + breath * 1.4, -14, -6),
		Neck = Vector3.new(-4, 14, 4),
		RightShoulder = Vector3.new(65 + breath * 1.5, -18, 22),
		RightElbow = Vector3.new(108, 0, -12),
		RightWrist = Vector3.new(12, 0, 0),
		LeftShoulder = Vector3.new(-8, 0, -42 - breath * 1.1),
		LeftElbow = Vector3.new(32, 0, 72),
		LeftWrist = Vector3.new(0, 0, 10),
		LeftHip = Vector3.new(12, 6, -6),
		LeftKnee = Vector3.new(-16, 0, 0),
		LeftAnkle = Vector3.new(4, 0, 0),
		RightHip = Vector3.new(-6, -8, 10),
		RightKnee = Vector3.new(-12, 0, 0),
		RightAnkle = Vector3.new(6, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local lungeZ = 0

	if t <= 0.92 then
		local prepA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.80, 0.92))
		pose = VFXToolkit.LerpPose(poseTwirl, makeSweepPose(-1, 1), prepA)
		local stepPrep = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.72, 0.92))
		lungeZ = lerpNum(0, -0.45, stepPrep)
	elseif t <= 2.08 then
		local stepForward = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.92, 1.02))
		lungeZ = lerpNum(-0.45, -1.0, stepForward)

		if t <= 1.04 then
			-- Beat 1 downward sweep (1.02s)
			local downA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.92, 1.02))
			pose = makeSweepPose(-1, 1 - downA)
		elseif t <= 1.24 then
			-- Rebound up into Beat 2 windup
			local upA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.04, 1.24))
			pose = VFXToolkit.LerpPose(makeSweepPose(-1, 0), makeSweepPose(1, 0.92), upA)
		elseif t <= 1.44 then
			-- Beat 2 downward sweep (1.42s)
			local downA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.24, 1.42))
			pose = makeSweepPose(1, lerpNum(0.92, 0, downA))
		elseif t <= 1.64 then
			-- Rebound up into Beat 3 windup
			local upA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.44, 1.64))
			pose = VFXToolkit.LerpPose(makeSweepPose(1, 0), makeSweepPose(-0.6, 1.0), upA)
		elseif t <= 1.84 then
			-- Beat 3 downward sweep (1.82s)
			local downA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.64, 1.82))
			pose = makeSweepPose(-0.6, 1 - downA)
		else
			-- Smooth follow-through toward sassy shoulder pose
			local followA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.84, 2.08))
			pose = VFXToolkit.LerpPose(makeSweepPose(-0.6, 0), poseSassyShoulder, followA)
		end
	else
		local recA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.08, safeDur))
		pose = poseSassyShoulder
		lungeZ = lerpNum(-1.0, 0, recA)
	end

	return finalizePose(pose, 0, lungeZ, t, safeDur, rigScale)
end

local function playNamiVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Nami_ZeusBreezeTempoVFX", NAMI_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 20 * scaleUnit, 64)

	local stormDark = Color3.fromRGB(28, 16, 115)
	local stormSlate = Color3.fromRGB(48, 38, 130)
	local stormLightSlate = Color3.fromRGB(72, 62, 165)
	local boltGold = Color3.fromRGB(255, 215, 25)
	local boltCyan = Color3.fromRGB(0, 205, 255)

	-- Phase 1: Overhead sky-blue/gold weather swirl above Nami's hand (0.15-0.92s)
	local swirlSpawned = false
	local swirlCleaned = false
	local swirlCardFired = false
	local swirlAnchor: Part? = nil
	local swirlStarEm: ParticleEmitter? = nil
	local swirlGlowEm: ParticleEmitter? = nil
	local swirlArcEm: ParticleEmitter? = nil
	local swirlLight: PointLight? = nil

	-- Phase 2: Dark Zeus storm cloud +16 studs above target (0.35-2.35s)
	local cloudSpawned = false
	local cloudCleaned = false
	local cloudCenter = targetGround + Vector3.new(0, 16 * scaleUnit, 0)
	local cloudAnchor: Part? = nil
	local cloudMesh: BasePart? = nil
	local cloudHighlight: Highlight? = nil
	local cloudPuffEm: ParticleEmitter? = nil
	local cloudArcEm: ParticleEmitter? = nil
	local cloudLight: PointLight? = nil

	-- Phase 3: 3 sequential jagged thunderbolts at 1.02s, 1.42s, 1.82s + 1.05s, 1.35s, 1.65s electric ground grid
	local boltTimes = { 1.02, 1.42, 1.82 }
	local gridTimes = { 1.05, 1.35, 1.65 }
	local gridFired = { false, false, false }
	local boltOffsets = {
		Vector3.new(-2.2, 0, 1.0),
		Vector3.new(2.4, 0, -1.2),
		Vector3.new(0, 0, 0),
	}
	local boltFired = { false, false, false }
	local lastStrikeClock = -10

	local function triggerZeusBolt(idx: number)
		local off = boltOffsets[idx] * scaleUnit
		local skyStart = cloudCenter + Vector3.new(off.X * 0.35, -0.8 * scaleUnit, off.Z * 0.35)
		local rawGroundGuess = targetGround + off
		local floorY = resolveFloor(ctx, rawGroundGuess)
		local strikePos = Vector3.new(rawGroundGuess.X, floorY, rawGroundGuess.Z)

		-- Primary multi-bolt lightning column (gold #FDE047 + cyan #38BDF8, ArcCount = 4, Width = 1.6 * scale, LifeSec = 0.28)
		VFXToolkit.SpawnLightningArcs(folder, skyStart, strikePos, {
			ArcCount = 4,
			Color = boltCyan,
			CoreColor = boltGold,
			Width = 1.6 * scaleUnit,
			Jitter = 2.8 * scaleUnit,
			LifeSec = 0.28,
			Segments = 12,
		})

		-- Secondary side-branch jagged arcs mid-column to outer ground
		local midSky = skyStart:Lerp(strikePos, 0.45)
		local branchEnd = strikePos + Vector3.new((if idx % 2 == 0 then 2.8 else -2.8) * scaleUnit, 0, (if idx == 1 then -2.0 else 2.2) * scaleUnit)
		branchEnd = Vector3.new(branchEnd.X, resolveFloor(ctx, branchEnd), branchEnd.Z)
		VFXToolkit.SpawnLightningArcs(folder, midSky, branchEnd, {
			ArcCount = 2,
			Color = boltGold,
			CoreColor = boltCyan,
			Width = 0.9 * scaleUnit,
			Jitter = 2.0 * scaleUnit,
			LifeSec = 0.24,
			Segments = 10,
		})

		VFXToolkit.SpawnDecalPlate(
			folder,
			"ZeusScorch_" .. tostring(idx),
			VFXAssets.Textures.Ground_ScorchMark,
			strikePos + Vector3.new(0, 0.04, 0),
			10.5 * scaleUnit,
			Color3.new(1, 1, 1),
			0.22,
			1.15,
			math.random(0, 360)
		)

		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_ShockRing",
			Vector3.new(2.2 * scaleUnit, 0.28 * scaleUnit, 2.2 * scaleUnit),
			CFrame.new(strikePos + Vector3.new(0, 0.20, 0)),
			boltCyan,
			Enum.Material.Neon,
			0.22,
			0.40,
			{
				Size = Vector3.new(13.5 * scaleUnit, 0.14 * scaleUnit, 13.5 * scaleUnit),
				Transparency = 1,
			}
		)

		VFXToolkit.SpawnSakugaHitFlash(folder, strikePos + Vector3.new(0, 1.8 * scaleUnit, 0), boltGold, 1.55 * scaleUnit)

		VFXToolkit.EmitSpriteBurst(folder, strikePos + Vector3.new(0, 2.2 * scaleUnit, 0), VFXAssets.Textures.Canon_ZeusThunderClaw, 5, {
			Name = "ZeusThunderClawCanon_" .. tostring(idx),
			Color = ColorSequence.new(boltGold, boltCyan),
			Size = NumberSequence.new(6.2 * scaleUnit, 9.8 * scaleUnit),
			Speed = NumberRange.new(2 * scaleUnit, 8 * scaleUnit),
			Lifetime = NumberRange.new(0.24, 0.42),
			SpreadAngle = Vector2.new(95, 65),
			LightEmission = 0.80,
			Brightness = 4.2,
		})

		VFXToolkit.EmitSpriteBurst(folder, strikePos + Vector3.new(0, 0.6 * scaleUnit, 0), VFXAssets.Textures.Ptc_ElectricArc, 10, {
			Name = "ZeusGroundArcBounce_" .. tostring(idx),
			Color = ColorSequence.new(boltGold, boltCyan),
			Size = NumberSequence.new(2.4 * scaleUnit, 0),
			Speed = NumberRange.new(10 * scaleUnit, 24 * scaleUnit),
			Lifetime = NumberRange.new(0.20, 0.38),
			SpreadAngle = Vector2.new(140, 45),
			LightEmission = 0.80,
			Brightness = 4.0,
		})

		VFXToolkit.EmitSpriteBurst(folder, strikePos + Vector3.new(0, 0.8 * scaleUnit, 0), VFXAssets.Textures.Ptc_ImpactStarBurst, 9, {
			Name = "ZeusGroundStarBurst_" .. tostring(idx),
			Color = ColorSequence.new(boltGold, boltCyan),
			Size = NumberSequence.new(2.8 * scaleUnit, 0),
			Speed = NumberRange.new(14 * scaleUnit, 30 * scaleUnit),
			Lifetime = NumberRange.new(0.20, 0.36),
			SpreadAngle = Vector2.new(165, 165),
			LightEmission = 0.80,
			Brightness = 4.0,
		})

		if idx == 3 then
			VFXToolkit.SpawnSakugaHitFlash(folder, strikePos + Vector3.new(0, 2.6 * scaleUnit, 0), boltCyan, 2.1 * scaleUnit)
			VFXToolkit.SpawnAnimeDetonation(folder, strikePos, {
				Radius = 13 * scaleUnit,
				PrimaryColor = boltCyan,
				SecondaryColor = boltGold,
				LifeSec = 1.15,
				RockCount = 8,
				LightningCount = 6,
				PlumeHeight = 22 * scaleUnit,
			})
			VFXToolkit.EmitSpriteBurst(folder, strikePos + Vector3.new(0, 3.0 * scaleUnit, 0), VFXAssets.Textures.Canon_ZeusThunderClaw, 6, {
				Name = "ZeusThunderClawFinale",
				Color = ColorSequence.new(boltGold, boltCyan),
				Size = NumberSequence.new(8.2 * scaleUnit, 13.0 * scaleUnit),
				Speed = NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
				Lifetime = NumberRange.new(0.28, 0.48),
				SpreadAngle = Vector2.new(120, 75),
				LightEmission = 0.80,
				Brightness = 4.2,
			})
		end
	end

	session.BindRenderStepped(function(elapsed: number, _dt: number)
		local rig = sampleRigOrigin(ctx)
		local rHandPos = samplePartPos(ctx, "RightHand", rig, scaleUnit)

		-- 0.15-0.92s: Sky-blue/gold weather swirl above Nami's hand + spinning Detail_Nami_ClimaTactWindSwirl
		if elapsed >= 0.15 and elapsed <= 0.92 then
			local swPos = rHandPos + Vector3.new(math.cos(elapsed * 9) * 0.4 * scaleUnit, 1.45 * scaleUnit, math.sin(elapsed * 9) * 0.4 * scaleUnit)
			if not swirlCardFired then
				swirlCardFired = true
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(swPos, swPos + rig.FlatFwd, Vector3.yAxis),
					VFXAssets.Textures.Detail_Nami_ClimaTactWindSwirl,
					8 * scaleUnit,
					8 * scaleUnit,
					{
						Name = "NamiClimaTactWindSwirlCard",
						Color = boltCyan,
						DeepRimColor = boltGold,
						Brightness = 4.0,
						StartScale = 1.0,
						EndScale = 13 / 8,
						SpinDegPerSec = 420,
						LifeSec = 0.85,
						StartTransparency = 0.02,
					}
				)
			end
			if not swirlSpawned then
				swirlSpawned = true
				local anchor = VFXToolkit.MakeSafePart(
					folder,
					"NamiWeatherSwirlAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(swPos),
					boltCyan,
					Enum.Material.SmoothPlastic,
					1
				)
				swirlAnchor = anchor
				swirlLight = session.TrackLight(makeSafePointLight(anchor, boltCyan, 14 * scaleUnit, 0.95))
				swirlStarEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_SparkleStar,
					ColorSequence.new(boltGold, boltCyan),
					NumberSequence.new(1.1 * scaleUnit, 0),
					24,
					NumberRange.new(3 * scaleUnit, 8 * scaleUnit),
					NumberRange.new(0.22, 0.40),
					0.78,
					Vector2.new(180, 180),
					3.8
				))
				swirlGlowEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_SoftGlowOrb,
					ColorSequence.new(boltCyan, boltGold),
					NumberSequence.new(1.9 * scaleUnit, 0.2 * scaleUnit),
					14,
					NumberRange.new(1 * scaleUnit, 4 * scaleUnit),
					NumberRange.new(0.22, 0.36),
					0.74,
					Vector2.new(180, 180),
					3.6
				))
				swirlArcEm = session.TrackEmitter(makeContinuousEmitter(
					anchor,
					VFXAssets.Textures.Ptc_ElectricArc,
					ColorSequence.new(boltGold, boltCyan),
					NumberSequence.new(1.25 * scaleUnit, 0),
					12,
					NumberRange.new(2 * scaleUnit, 6 * scaleUnit),
					NumberRange.new(0.14, 0.24),
					0.80,
					Vector2.new(180, 180),
					4.0
				))
			end
			if swirlAnchor and swirlAnchor.Parent then
				swirlAnchor.CFrame = CFrame.new(swPos)
			end
			if swirlLight then
				swirlLight.Brightness = 0.95 * (1 - VFXToolkit.SubProgress(elapsed, 0.78, 0.92))
			end
		elseif swirlSpawned and not swirlCleaned then
			swirlCleaned = true
			if swirlStarEm then
				swirlStarEm.Enabled = false
			end
			if swirlGlowEm then
				swirlGlowEm.Enabled = false
			end
			if swirlArcEm then
				swirlArcEm.Enabled = false
			end
			if swirlLight then
				swirlLight.Brightness = 0
			end
		end

		-- 0.35-2.35s: Dark brooding Zeus storm cloud hovering +16 studs above target
		if elapsed >= 0.35 and elapsed <= 2.35 then
			if not cloudSpawned then
				cloudSpawned = true
				cloudCenter = targetGround + Vector3.new(0, 16 * scaleUnit, 0)
				local cAnchor = VFXToolkit.MakeSafePart(
					folder,
					"NamiZeusCloudAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(cloudCenter),
					stormSlate,
					Enum.Material.SmoothPlastic,
					1
				)
				cloudAnchor = cAnchor
				cloudLight = session.TrackLight(makeSafePointLight(cAnchor, boltGold, 34 * scaleUnit, 1.0))

				-- Sculpted 3D Mesh_ThunderCloud (proportional 5.96:4.50:9.15) + glowing ZeusCloudSilhouette card
				local cm = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ThunderCloud",
					Vector3.new(15 * scaleUnit, 11 * scaleUnit, 22 * scaleUnit),
					CFrame.lookAt(cloudCenter, cloudCenter + initRig.FlatFwd),
					Color3.fromRGB(48, 36, 82),
					Enum.Material.SmoothPlastic,
					0.05
				)
				cloudMesh = cm
				cloudHighlight = session.TrackHighlight(makeSafeHighlight(cm, stormSlate, 0.88, boltGold, 0.06))
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(cloudCenter, cloudCenter + initRig.FlatFwd, Vector3.yAxis),
					VFXAssets.Textures.Detail_Nami_ZeusCloudSilhouette,
					18 * scaleUnit,
					14 * scaleUnit,
					{
						Name = "NamiZeusCloudSilhouetteCard",
						CrossPlanes = true,
						Color = Color3.fromRGB(115, 92, 205),
						DeepRimColor = boltGold,
						Brightness = 3.8,
						StartScale = 0.92,
						EndScale = 1.08,
						LifeSec = 1.95,
						StartTransparency = 0.04,
					}
				)

				cloudPuffEm = session.TrackEmitter(makeContinuousEmitter(
					cAnchor,
					VFXAssets.Textures.Ptc_StormCloud,
					ColorSequence.new({
						ColorSequenceKeypoint.new(0, stormDark),
						ColorSequenceKeypoint.new(0.5, stormSlate),
						ColorSequenceKeypoint.new(1, stormLightSlate),
					}),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 5.2 * scaleUnit),
						NumberSequenceKeypoint.new(0.5, 8.2 * scaleUnit),
						NumberSequenceKeypoint.new(1, 9.6 * scaleUnit),
					}),
					28,
					NumberRange.new(2 * scaleUnit, 6 * scaleUnit),
					NumberRange.new(0.65, 1.05),
					0.16,
					Vector2.new(180, 28),
					1.8
				))
				cloudPuffEm.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.85),
					NumberSequenceKeypoint.new(0.25, 0.14),
					NumberSequenceKeypoint.new(0.75, 0.24),
					NumberSequenceKeypoint.new(1, 1),
				})
				cloudPuffEm.Drag = 4.0

				cloudArcEm = session.TrackEmitter(makeContinuousEmitter(
					cAnchor,
					VFXAssets.Textures.Ptc_ElectricArc,
					ColorSequence.new(boltGold, boltCyan),
					NumberSequence.new(3.0 * scaleUnit, 0.4 * scaleUnit),
					18,
					NumberRange.new(4 * scaleUnit, 10 * scaleUnit),
					NumberRange.new(0.14, 0.26),
					0.80,
					Vector2.new(180, 45),
					4.0
				))
			end

			local bob = math.sin(elapsed * 3.5) * (0.45 * scaleUnit)
			if cloudAnchor and cloudAnchor.Parent then
				cloudAnchor.CFrame = CFrame.new(cloudCenter + Vector3.new(0, bob, 0))
			end
			local cloudFadeOut = VFXToolkit.SubProgress(elapsed, 2.02, 2.35)
			if cloudMesh and cloudMesh.Parent then
				cloudMesh.CFrame = CFrame.lookAt(cloudCenter + Vector3.new(0, bob, 0), cloudCenter + Vector3.new(0, bob, 0) + initRig.FlatFwd)
				cloudMesh.Transparency = lerpNum(0.05, 1, cloudFadeOut)
			end
			if cloudHighlight and cloudHighlight.Parent then
				cloudHighlight.FillTransparency = lerpNum(0.88, 1, cloudFadeOut)
				cloudHighlight.OutlineTransparency = lerpNum(0.06, 1, cloudFadeOut)
				if cloudFadeOut >= 1 then
					cloudHighlight:Destroy()
					cloudHighlight = nil
				end
			end

			local cloudEmitOn = elapsed <= 2.02
			if cloudPuffEm then
				cloudPuffEm.Enabled = cloudEmitOn
			end
			if cloudArcEm then
				cloudArcEm.Enabled = cloudEmitOn
			end
			if cloudLight then
				local strikeBoost = if (elapsed - lastStrikeClock) >= 0 and (elapsed - lastStrikeClock) <= 0.24
					then 1 - (elapsed - lastStrikeClock) / 0.24
					else 0
				local cloudFade = 1 - VFXToolkit.SubProgress(elapsed, 2.02, 2.35)
				cloudLight.Brightness = math.min(MAX_LIGHT_BRIGHTNESS, (0.65 + 0.70 * strikeBoost) * cloudFade)
			end
		elseif cloudSpawned and not cloudCleaned then
			cloudCleaned = true
			if cloudPuffEm then
				cloudPuffEm.Enabled = false
			end
			if cloudArcEm then
				cloudArcEm.Enabled = false
			end
			if cloudLight then
				cloudLight.Brightness = 0
			end
			if cloudMesh and cloudMesh.Parent then
				cloudMesh.Transparency = 1
			end
			if cloudHighlight and cloudHighlight.Parent then
				cloudHighlight:Destroy()
				cloudHighlight = nil
			end
		end

		-- 3 sequential thunderbolts at 1.02s, 1.42s, 1.82s
		for i, strikeT in ipairs(boltTimes) do
			if elapsed >= strikeT and not boltFired[i] then
				boltFired[i] = true
				lastStrikeClock = elapsed
				triggerZeusBolt(i)
			end
		end

		-- 1.05s, 1.35s, 1.65s: Flush self-lit Detail_Nami_ElectricGroundGrid plates under Zeus bolts
		for i, gridT in ipairs(gridTimes) do
			if elapsed >= gridT and not gridFired[i] then
				gridFired[i] = true
				local gFloor = resolveFloor(ctx, targetGround)
				VFXToolkit.SpawnDecalPlate(
					folder,
					"NamiElectricGroundGrid_" .. tostring(i),
					VFXAssets.Textures.Detail_Nami_ElectricGroundGrid,
					Vector3.new(targetGround.X, gFloor + 0.07, targetGround.Z),
					28 * scaleUnit,
					boltGold,
					0.04,
					1.50,
					i * 42
				)
			end
		end
	end)
end

-- ============================================================================
-- 4. OP_Sanji: Ifrit Jambe: Boeuf Burst (Duration = 3.00s)
-- ============================================================================
local SANJI_DURATION = 3.00

local function computeSanjiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local t = math.clamp(elapsed, 0, safeDur)
	local _, _, liveW = computeEntryExitWeights(t, safeDur)

	local breath = math.sin(t * 6.8) * liveW

	-- Helper that keeps BOTH hands tucked cleanly in Sanji's pockets across EVERY phase!
	local function buildSanjiPocketPose(spec: VFXToolkit.PoseDegSpec): VFXToolkit.R15SkillPose
		spec.LeftShoulder = Vector3.new(-14 + breath * 0.6, 0, 10)
		spec.LeftElbow = Vector3.new(26, 0, 12)
		spec.LeftWrist = Vector3.new(10, 0, 12)
		spec.RightShoulder = Vector3.new(-14 + breath * 0.6, 0, -10)
		spec.RightElbow = Vector3.new(26, 0, -12)
		spec.RightWrist = Vector3.new(10, 0, -12)
		return VFXToolkit.BuildPoseFromDeg(spec)
	end

	-- 0.00-0.78s: Cool hands-in-pockets 360-deg spin pivoting on left leg to ignite right leg
	local igniteSpinAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.00, 0.78))
	local igniteSpinDeg = 360 * igniteSpinAlpha

	-- 0.78-1.22s: Sky Walk blitz forward & upward
	local airStepWave = math.sin(VFXToolkit.SubProgress(t, 0.78, 1.22) * math.pi * 3)
	local poseSkyWalk = buildSanjiPocketPose({
		RootPos = Vector3.new(0, 0.04, 0),
		Root = Vector3.new(-14, 0, 0),
		Waist = Vector3.new(-20 + breath * 1.0, 6, 0),
		Neck = Vector3.new(18, -6, 0),
		LeftHip = Vector3.new(16 + airStepWave * 28, 0, -6),
		LeftKnee = Vector3.new(-38 - math.max(0, airStepWave) * 28, 0, 0),
		LeftAnkle = Vector3.new(18, 0, 0),
		RightHip = Vector3.new(16 - airStepWave * 28, 0, 6),
		RightKnee = Vector3.new(-38 - math.max(0, -airStepWave) * 28, 0, 0),
		RightAnkle = Vector3.new(18, 0, 0),
	})

	-- 1.22-1.85s: Rapid spinning cobalt roundhouse kicks (RightHip whipping +82 deg, Root.Y spinning smoothly)
	local kickSpinAlpha = VFXToolkit.SubProgress(t, 1.22, 1.85)
	local kickSpinDeg = 720 * kickSpinAlpha
	local kickWhip = math.sin(kickSpinAlpha * math.pi * 4) * 8

	-- 1.85-2.18s: High aerial heel-drop apex (HoverY = +4.2, LungeZ = -4.2)
	local poseApex = buildSanjiPocketPose({
		RootPos = Vector3.new(0, 0.12, 0),
		Root = Vector3.new(8, -10, 0),
		Waist = Vector3.new(18, -14, -8),
		Neck = Vector3.new(-14, 14, 0),
		LeftHip = Vector3.new(-14, 0, -10),
		LeftKnee = Vector3.new(-42, 0, 0),
		LeftAnkle = Vector3.new(14, 0, 0),
		RightHip = Vector3.new(124, 6, 12),
		RightKnee = Vector3.new(-14, 0, 0),
		RightAnkle = Vector3.new(-16, 0, 0),
	})

	-- 2.18-2.36s: Smashing right heel down (HoverY -> 0.2, RightHip X = +98, Waist X = -28)
	local poseHeelSlam = buildSanjiPocketPose({
		RootPos = Vector3.new(0, -0.30, 0),
		Root = Vector3.new(-10, 8, 0),
		Waist = Vector3.new(-28, 12, 0),
		Neck = Vector3.new(22, -10, 0),
		LeftHip = Vector3.new(-24, -6, -8),
		LeftKnee = Vector3.new(-34, 0, 0),
		LeftAnkle = Vector3.new(16, 0, 0),
		RightHip = Vector3.new(98, 0, 6),
		RightKnee = Vector3.new(-10, 0, 0),
		RightAnkle = Vector3.new(-18, 0, 0),
	})

	-- 2.36-3.00s: Stylish back-glide landing into cool pocket stance
	local poseCoolLand = buildSanjiPocketPose({
		RootPos = Vector3.new(0, -0.10, 0),
		Root = Vector3.new(0, -14, 0),
		Waist = Vector3.new(-6 + breath * 1.4, 14, 0),
		Neck = Vector3.new(6, -14, 0),
		LeftHip = Vector3.new(18, 8, -8),
		LeftKnee = Vector3.new(-24, 0, 0),
		LeftAnkle = Vector3.new(8, 0, 0),
		RightHip = Vector3.new(-12, -8, 8),
		RightKnee = Vector3.new(-16, 0, 0),
		RightAnkle = Vector3.new(8, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local hoverY = 0
	local lungeZ = 0

	local poseIgniteEnd = buildSanjiPocketPose({
		RootPos = Vector3.new(0, -0.08, 0),
		Root = Vector3.new(2, 0, 0),
		Waist = Vector3.new(-6 + breath * 1.2, -10, 0),
		Neck = Vector3.new(6, 10, 0),
		LeftHip = Vector3.new(8, 0, -4),
		LeftKnee = Vector3.new(-12, 0, 0),
		LeftAnkle = Vector3.new(4, 0, 0),
		RightHip = Vector3.new(-16, -8, 8),
		RightKnee = Vector3.new(-58, 0, 0),
		RightAnkle = Vector3.new(22, 0, 0),
	})

	if t <= 0.78 then
		pose = buildSanjiPocketPose({
			RootPos = Vector3.new(0, -0.08, 0),
			Root = Vector3.new(2, igniteSpinDeg, 0),
			Waist = Vector3.new(-6 + breath * 1.2, -10, 0),
			Neck = Vector3.new(6, 10, 0),
			LeftHip = Vector3.new(8, 0, -4),
			LeftKnee = Vector3.new(-12, 0, 0),
			LeftAnkle = Vector3.new(4, 0, 0),
			RightHip = Vector3.new(-16, -8, 8),
			RightKnee = Vector3.new(-58, 0, 0),
			RightAnkle = Vector3.new(22, 0, 0),
		})
	elseif t <= 1.22 then
		local enterSky = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.78, 0.90))
		local blitzA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.78, 1.22))
		pose = VFXToolkit.LerpPose(poseIgniteEnd, poseSkyWalk, enterSky)
		hoverY = lerpNum(0, 1.8, blitzA)
		lungeZ = lerpNum(0, -3.8, blitzA)
	elseif t <= 1.85 then
		local roundhousePose = buildSanjiPocketPose({
			RootPos = Vector3.new(0, 0.06, 0),
			Root = Vector3.new(-6, kickSpinDeg, 12),
			Waist = Vector3.new(-14, -18, -14),
			Neck = Vector3.new(10, 18, 0),
			LeftHip = Vector3.new(-12, 0, -10),
			LeftKnee = Vector3.new(-36, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightHip = Vector3.new(82 + kickWhip, 12, 34),
			RightKnee = Vector3.new(-10, 0, 0),
			RightAnkle = Vector3.new(-12, 0, 0),
		})
		local enterKick = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.22, 1.32))
		pose = VFXToolkit.LerpPose(poseSkyWalk, roundhousePose, enterKick)
		pose.Root = CFrame.new(0, lerpNum(0.04, 0.06, enterKick), 0)
			* CFrame.Angles(math.rad(lerpNum(-14, -6, enterKick)), math.rad(kickSpinDeg), math.rad(12 * enterKick))
		local riseU = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.22, 1.85))
		hoverY = lerpNum(1.8, 2.7, riseU)
		lungeZ = lerpNum(-3.8, -4.0, riseU)
	elseif t <= 2.18 then
		local apexA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.85, 2.18))
		local poseKickExit = buildSanjiPocketPose({
			RootPos = Vector3.new(0, 0.06, 0),
			Root = Vector3.new(-6, 0, 12),
			Waist = Vector3.new(-14, -18, -14),
			Neck = Vector3.new(10, 18, 0),
			LeftHip = Vector3.new(-12, 0, -10),
			LeftKnee = Vector3.new(-36, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightHip = Vector3.new(82, 12, 34),
			RightKnee = Vector3.new(-10, 0, 0),
			RightAnkle = Vector3.new(-12, 0, 0),
		})
		pose = VFXToolkit.LerpPose(poseKickExit, poseApex, apexA)
		hoverY = lerpNum(2.7, 4.2, apexA)
		lungeZ = lerpNum(-4.0, -4.2, apexA)
	elseif t <= 2.36 then
		local slamA = easeInCubic(VFXToolkit.SubProgress(t, 2.18, 2.36))
		pose = VFXToolkit.LerpPose(poseApex, poseHeelSlam, slamA)
		hoverY = lerpNum(4.2, 0.2, slamA)
		lungeZ = -4.2
	else
		local glideA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.36, safeDur))
		local settlePoseA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.36, 2.66))
		pose = VFXToolkit.LerpPose(poseHeelSlam, poseCoolLand, settlePoseA)
		hoverY = lerpNum(0.2, 0, settlePoseA)
		lungeZ = lerpNum(-4.2, 0, glideA)
	end

	return finalizePose(pose, hoverY, lungeZ, t, safeDur, rigScale)
end

local function playSanjiVFX(ctx: any)
	local session = createSkillSession(ctx, "OP_Sanji_IfritJambeVFX", SANJI_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initRig = sampleRigOrigin(ctx)
	local targetGround = resolveTargetGround(ctx, initRig.RootPos, initRig.FlatFwd, 10 * scaleUnit, 48)

	local cobaltBlue = Color3.fromRGB(0, 48, 215)
	local iceBlue = Color3.fromRGB(0, 175, 255)
	local paleSky = Color3.fromRGB(165, 235, 255)
	local arcWhite = Color3.fromRGB(220, 248, 255)

	-- Phase 1: Cobalt-blue Ifrit Jambe fire + crackling white arcs on live RightFoot/RightLowerLeg (0.15-2.55s)
	local jambeSpawned = false
	local jambeCleaned = false
	local footAnchor: Part? = nil
	local shinAnchor: Part? = nil
	local footFireEm: ParticleEmitter? = nil
	local shinFireEm: ParticleEmitter? = nil
	local footArcEm: ParticleEmitter? = nil
	local footLight: PointLight? = nil

	-- Phase 2: Sky Walk speed lines + air-step shock rings (0.45s, 0.78s, 0.85-1.18s)
	local skyWalkSpawned = false
	local skyWalkCleaned = false
	local speedLineAnchor: Part? = nil
	local speedLineEm: ParticleEmitter? = nil
	local skyRing1Fired = false
	local skyRing2Fired = false
	local airStep1Fired = false
	local airStep2Fired = false

	-- Phase 3: Two spinning blue-fire Mesh_SlashCrescent kick waves + IfritFlameArcRibbon multi-plane beam (0.85-1.65s)
	local ribbonSpawned = false
	local ribbonCleaned = false
	local ribbonFrontAnchor: Part? = nil
	local ribbonBackAnchor: Part? = nil
	local ribbonBeams: { Beam } = {}
	local boeufPillarFired = false
	local kick1Fired = false
	local kick2Fired = false

	-- Phase 4: Heel-drop cobalt VortexTornado fire pillar (2.28-2.95s)
	local pillarSpawned = false
	local pillarCleaned = false
	local pillarGround = targetGround
	local pillarOuter: BasePart? = nil
	local pillarInner: BasePart? = nil
	local pillarHighlight: Highlight? = nil
	local pillarLight: PointLight? = nil
	local pillarFireEm: ParticleEmitter? = nil
	local pillarFlameBeams: { { Bot: Part, Top: Part, Beam: Beam, Phase: number } } = {}
	local pillarSpin = 0

	local function resolveHorizKickDir(originPos: Vector3, fallbackFwd: Vector3): Vector3
		local rawTarget = getRawTargetPos(ctx)
		if rawTarget then
			local flatDelta = Vector3.new(rawTarget.X - originPos.X, 0, rawTarget.Z - originPos.Z)
			if flatDelta.Magnitude > 0.05 and flatDelta.Unit:Dot(fallbackFwd) > 0.20 then
				return flatDelta.Unit
			end
		end
		return fallbackFwd
	end

	session.BindRenderStepped(function(elapsed: number, dt: number)
		local rig = sampleRigOrigin(ctx)
		local rFootPos = samplePartPos(ctx, "RightFoot", rig, scaleUnit)
		local rShinPos = samplePartPos(ctx, "RightLowerLeg", rig, scaleUnit)

		-- 0.15-2.55s: Cobalt-blue Ifrit Jambe fire + crackling white Ptc_ElectricArc on RightFoot/RightLowerLeg
		if elapsed >= 0.15 and elapsed <= 2.55 then
			if not jambeSpawned then
				jambeSpawned = true
				local fPart = VFXToolkit.MakeSafePart(
					folder,
					"SanjiIfritFootAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rFootPos),
					cobaltBlue,
					Enum.Material.SmoothPlastic,
					1
				)
				local sPart = VFXToolkit.MakeSafePart(
					folder,
					"SanjiIfritShinAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(rShinPos),
					cobaltBlue,
					Enum.Material.SmoothPlastic,
					1
				)
				footAnchor = fPart
				shinAnchor = sPart
				footLight = session.TrackLight(makeSafePointLight(fPart, cobaltBlue, 18 * scaleUnit, 1.35))

				footFireEm = session.TrackEmitter(makeContinuousEmitter(
					fPart,
					VFXAssets.Textures.Ptc_AnimeFireTongue,
					ColorSequence.new(iceBlue, cobaltBlue),
					NumberSequence.new(2.0 * scaleUnit, 0.25 * scaleUnit),
					42,
					NumberRange.new(3 * scaleUnit, 8 * scaleUnit),
					NumberRange.new(0.18, 0.34),
					0.80,
					Vector2.new(95, 95),
					4.0
				))
				footFireEm.Acceleration = Vector3.new(0, 10 * scaleUnit, 0)

				shinFireEm = session.TrackEmitter(makeContinuousEmitter(
					sPart,
					VFXAssets.Textures.Ptc_AnimeFireTongue,
					ColorSequence.new(cobaltBlue, iceBlue),
					NumberSequence.new(1.65 * scaleUnit, 0.2 * scaleUnit),
					30,
					NumberRange.new(2 * scaleUnit, 7 * scaleUnit),
					NumberRange.new(0.16, 0.30),
					0.78,
					Vector2.new(85, 85),
					3.8
				))
				shinFireEm.Acceleration = Vector3.new(0, 9 * scaleUnit, 0)

				footArcEm = session.TrackEmitter(makeContinuousEmitter(
					fPart,
					VFXAssets.Textures.Ptc_ElectricArc,
					ColorSequence.new(arcWhite, iceBlue),
					NumberSequence.new(1.65 * scaleUnit, 0),
					28,
					NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
					NumberRange.new(0.10, 0.20),
					0.80,
					Vector2.new(180, 180),
					4.0
				))
			end

			if footAnchor and footAnchor.Parent then
				footAnchor.CFrame = CFrame.new(rFootPos)
			end
			if shinAnchor and shinAnchor.Parent then
				shinAnchor.CFrame = CFrame.new(rShinPos)
			end
			local jambeFade = VFXToolkit.SubProgress(elapsed, 2.35, 2.55)
			local jambeEmitOn = elapsed <= 2.38
			if footFireEm then
				footFireEm.Enabled = jambeEmitOn
			end
			if shinFireEm then
				shinFireEm.Enabled = jambeEmitOn
			end
			if footArcEm then
				footArcEm.Enabled = jambeEmitOn
			end
			if footLight then
				footLight.Brightness = 1.35 * (1 - jambeFade)
			end
		elseif jambeSpawned and not jambeCleaned then
			jambeCleaned = true
			if footFireEm then
				footFireEm.Enabled = false
			end
			if shinFireEm then
				shinFireEm.Enabled = false
			end
			if footArcEm then
				footArcEm.Enabled = false
			end
			if footLight then
				footLight.Brightness = 0
			end
		end

		-- Sky Walk leaps (0.45s, 0.78s): Horizontal Detail_Sanji_SkyWalkAirRing under boots
		if not skyRing1Fired and elapsed >= 0.45 then
			skyRing1Fired = true
			local bootPos = Vector3.new(rFootPos.X, math.max(rFootPos.Y, resolveFloor(ctx, rFootPos) + 0.14), rFootPos.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(bootPos) * CFrame.Angles(math.rad(-90), 0, 0),
				VFXAssets.Textures.Detail_Sanji_SkyWalkAirRing,
				6 * scaleUnit,
				6 * scaleUnit,
				{
					Name = "SanjiSkyWalkAirRing_1",
					Color = arcWhite,
					DeepRimColor = iceBlue,
					Brightness = 3.9,
					StartScale = 1.0,
					EndScale = 2.0,
					LifeSec = 0.60,
					StartTransparency = 0.02,
				}
			)
		end
		if not skyRing2Fired and elapsed >= 0.78 then
			skyRing2Fired = true
			local lFootPos = samplePartPos(ctx, "LeftFoot", rig, scaleUnit)
			local bootPos = Vector3.new(lFootPos.X, math.max(lFootPos.Y, resolveFloor(ctx, lFootPos) + 0.14), lFootPos.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(bootPos) * CFrame.Angles(math.rad(-90), 0, 0),
				VFXAssets.Textures.Detail_Sanji_SkyWalkAirRing,
				6 * scaleUnit,
				6 * scaleUnit,
				{
					Name = "SanjiSkyWalkAirRing_2",
					Color = arcWhite,
					DeepRimColor = iceBlue,
					Brightness = 3.9,
					StartScale = 1.0,
					EndScale = 2.0,
					LifeSec = 0.60,
					StartTransparency = 0.02,
				}
			)
		end

		-- Kick sweep (0.85-1.65s): Multi-plane Beam ribbon using Detail_Sanji_IfritFlameArcRibbon
		if elapsed >= 0.85 and elapsed <= 1.65 then
			local kickFwd = resolveHorizKickDir(rFootPos, rig.FlatFwd)
			local frontPos = rFootPos + kickFwd * (1.2 * scaleUnit)
			local backPos = rFootPos - kickFwd * (8.5 * scaleUnit) + Vector3.new(0, 0.5 * scaleUnit, 0)
			if not ribbonSpawned then
				ribbonSpawned = true
				local pF = VFXToolkit.MakeSafePart(folder, "SanjiIfritRibbonFront", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(frontPos), arcWhite, Enum.Material.SmoothPlastic, 1)
				local pB = VFXToolkit.MakeSafePart(folder, "SanjiIfritRibbonBack", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(backPos), iceBlue, Enum.Material.SmoothPlastic, 1)
				ribbonFrontAnchor = pF
				ribbonBackAnchor = pB
				for _, rotZ in ipairs({ 0, math.pi * 0.5 }) do
					local basis = CFrame.Angles(0, 0, rotZ)
					local a0 = Instance.new("Attachment"); a0.CFrame = basis; a0.Parent = pF
					local a1 = Instance.new("Attachment"); a1.CFrame = basis; a1.Parent = pB
					local bm = session.TrackBeam(makeSafeBeam(
						pF,
						a0,
						a1,
						VFXAssets.Textures.Detail_Sanji_IfritFlameArcRibbon,
						ColorSequence.new(arcWhite, Color3.fromRGB(0, 165, 255)),
						4.4 * scaleUnit,
						2.8 * scaleUnit,
						0.80,
						NumberSequence.new(0.08),
						4.2
					))
					bm.FaceCamera = false
					bm.Segments = 8
					bm.TextureSpeed = 7.5
					bm.TextureLength = 8 * scaleUnit
					table.insert(ribbonBeams, bm)
				end
			end
			local ribFade = VFXToolkit.SubProgress(elapsed, 1.48, 1.65)
			if ribbonFrontAnchor and ribbonFrontAnchor.Parent then
				ribbonFrontAnchor.CFrame = CFrame.lookAt(frontPos, backPos)
			end
			if ribbonBackAnchor and ribbonBackAnchor.Parent then
				ribbonBackAnchor.CFrame = CFrame.lookAt(backPos, frontPos)
			end
			for _, bm in ipairs(ribbonBeams) do
				if bm.Parent then
					bm.CurveSize0 = math.sin(elapsed * 18) * 1.8 * scaleUnit
					bm.CurveSize1 = -bm.CurveSize0
					bm.Transparency = NumberSequence.new(lerpNum(0.08, 1, ribFade))
				end
			end
		elseif ribbonSpawned and not ribbonCleaned then
			ribbonCleaned = true
			for _, bm in ipairs(ribbonBeams) do
				if bm.Parent then bm.Enabled = false end
			end
		end

		-- Impact (1.68s): Towering crossed-plane Detail_Sanji_BoeufBurstPillar + SpawnAnimeDetonation
		if not boeufPillarFired and elapsed >= 1.68 then
			boeufPillarFired = true
			local pFloorY = resolveFloor(ctx, targetGround)
			local burstGround = Vector3.new(targetGround.X, pFloorY, targetGround.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(burstGround + Vector3.new(0, 14 * scaleUnit, 0), burstGround + Vector3.new(0, 14 * scaleUnit, 0) + rig.FlatFwd, Vector3.yAxis),
				VFXAssets.Textures.Detail_Sanji_BoeufBurstPillar,
				14 * scaleUnit,
				28 * scaleUnit,
				{
					Name = "SanjiBoeufBurstPillarCard",
					CrossPlanes = true,
					Color = Color3.fromRGB(0, 165, 255),
					DeepRimColor = cobaltBlue,
					Brightness = 4.2,
					StartScale = 1.0,
					EndScale = 1.38,
					LifeSec = 1.15,
					StartTransparency = 0.02,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, burstGround, {
				Radius = 12 * scaleUnit,
				PrimaryColor = Color3.fromRGB(0, 165, 255),
				SecondaryColor = arcWhite,
				LifeSec = 1.10,
				RockCount = 7,
				LightningCount = 5,
				PlumeHeight = 24 * scaleUnit,
			})
		end

		-- 0.82-1.18s: Sky Walk speed lines & air-step white shock rings under feet
		if elapsed >= 0.82 and elapsed <= 1.18 then
			local blitzDir = (rig.FlatFwd + Vector3.new(0, 0.32, 0)).Unit
			if not skyWalkSpawned then
				skyWalkSpawned = true
				local slAnchor = VFXToolkit.MakeSafePart(
					folder,
					"SanjiSkyWalkSpeedAnchor",
					Enum.PartType.Ball,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.lookAt(rig.RootPos, rig.RootPos + blitzDir) * CFrame.Angles(math.rad(-90), 0, 0),
					arcWhite,
					Enum.Material.SmoothPlastic,
					1
				)
				speedLineAnchor = slAnchor
				speedLineEm = session.TrackEmitter(makeContinuousEmitter(
					slAnchor,
					VFXAssets.Textures.Ptc_SpeedLines,
					ColorSequence.new(arcWhite, iceBlue),
					NumberSequence.new(2.2 * scaleUnit, 0.4 * scaleUnit),
					26,
					NumberRange.new(16 * scaleUnit, 30 * scaleUnit),
					NumberRange.new(0.14, 0.24),
					0.62,
					Vector2.new(24, 24)
				))
				speedLineEm.Orientation = Enum.ParticleOrientation.VelocityParallel
			end
			if speedLineAnchor and speedLineAnchor.Parent then
				speedLineAnchor.CFrame = CFrame.lookAt(rig.RootPos - blitzDir * (1.2 * scaleUnit), rig.RootPos - blitzDir * (8 * scaleUnit))
					* CFrame.Angles(math.rad(-90), 0, 0)
			end

			local function spawnAirStepRing(stepTag: string, stepPos: Vector3)
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(1.6 * scaleUnit, 0.22 * scaleUnit, 1.6 * scaleUnit),
					CFrame.lookAt(stepPos, stepPos + blitzDir) * CFrame.Angles(math.rad(72), 0, 0),
					arcWhite,
					Enum.Material.Neon,
					0.16,
					0.30,
					{
						Size = Vector3.new(7.4 * scaleUnit, 0.12 * scaleUnit, 7.4 * scaleUnit),
						Transparency = 1,
					}
				)
				local bAnchor = VFXToolkit.EmitSpriteBurst(folder, stepPos, VFXAssets.Textures.Ptc_SpeedLines, 8, {
					Name = "SanjiAirStep_" .. stepTag,
					Color = ColorSequence.new(arcWhite, paleSky),
					Size = NumberSequence.new(1.6 * scaleUnit, 0),
					Speed = NumberRange.new(12 * scaleUnit, 24 * scaleUnit),
					Lifetime = NumberRange.new(0.14, 0.24),
					SpreadAngle = Vector2.new(30, 30),
					LightEmission = 0.60,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
				})
				bAnchor.CFrame = CFrame.lookAt(stepPos, stepPos - blitzDir) * CFrame.Angles(math.rad(-90), 0, 0)
			end

			if elapsed >= 0.85 and not airStep1Fired then
				airStep1Fired = true
				spawnAirStepRing("1", rFootPos - Vector3.new(0, 0.2 * scaleUnit, 0))
			end
			if elapsed >= 1.03 and not airStep2Fired then
				airStep2Fired = true
				spawnAirStepRing("2", samplePartPos(ctx, "LeftFoot", rig, scaleUnit) - Vector3.new(0, 0.2 * scaleUnit, 0))
			end
		elseif skyWalkSpawned and not skyWalkCleaned then
			skyWalkCleaned = true
			if speedLineEm then
				speedLineEm.Enabled = false
			end
		end

		-- 1.30s & 1.62s: Two spinning blue-fire Mesh_SlashCrescent kick waves + Canon_SanjiBlueFlameKick
		local function triggerKickWave(idx: number, rollDeg: number)
			local kickDir = resolveHorizKickDir(rFootPos, rig.FlatFwd)
			local origin = Vector3.new(rFootPos.X, math.max(rFootPos.Y, rig.RootPos.Y), rFootPos.Z) + kickDir * (0.8 * scaleUnit)
			VFXToolkit.SpawnSakugaHitFlash(folder, origin + kickDir * (1.4 * scaleUnit), iceBlue, 1.45 * scaleUnit)
			VFXToolkit.EmitSpriteBurst(folder, origin + kickDir * (2.2 * scaleUnit), VFXAssets.Textures.Canon_SanjiBlueFlameKick, 4, {
				Name = "SanjiKickCanon_" .. tostring(idx),
				Color = ColorSequence.new(arcWhite, iceBlue),
				Size = NumberSequence.new(5.6 * scaleUnit, 9.2 * scaleUnit),
				Speed = NumberRange.new(4 * scaleUnit, 10 * scaleUnit),
				Lifetime = NumberRange.new(0.22, 0.38),
				SpreadAngle = Vector2.new(55, 45),
				LightEmission = 0.80,
				Brightness = 4.2,
			})
			VFXToolkit.SpawnSlashWave3D(folder, origin, kickDir, {
				WideWave = false,
				Color = cobaltBlue,
				RimColor = paleSky,
				Width = 9.2 * scaleUnit,
				Range = 18 * scaleUnit,
				RollDeg = rollDeg,
				TravelSec = 0.36,
				TextureId = VFXAssets.Textures.Beam_AnimeFlame,
			})
			local arcAnchor = VFXToolkit.EmitSpriteBurst(folder, origin, VFXAssets.Textures.Ptc_ElectricArc, 10, {
				Name = "SanjiKickElectricBurst_" .. tostring(idx),
				Color = ColorSequence.new(arcWhite, iceBlue),
				Size = NumberSequence.new(2.4 * scaleUnit, 0),
				Speed = NumberRange.new(12 * scaleUnit, 28 * scaleUnit),
				Lifetime = NumberRange.new(0.16, 0.30),
				SpreadAngle = Vector2.new(65, 40),
				LightEmission = 0.80,
				Brightness = 4.0,
			})
			arcAnchor.CFrame = CFrame.lookAt(origin, origin + kickDir) * CFrame.Angles(math.rad(-90), 0, 0)
		end

		if elapsed >= 1.30 and not kick1Fired then
			kick1Fired = true
			triggerKickWave(1, 22)
		end
		if elapsed >= 1.62 and not kick2Fired then
			kick2Fired = true
			triggerKickWave(2, -22)
		end

		-- 2.28-2.95s: Aerial heel-drop impact detonating towering cobalt-blue Mesh_VortexTornado fire pillar
		if elapsed >= 2.28 and elapsed <= 2.95 then
			if not pillarSpawned then
				pillarSpawned = true
				local heelFloorY = resolveFloor(ctx, rFootPos)
				local heelGround = Vector3.new(rFootPos.X, heelFloorY, rFootPos.Z)
				local distToTarget = Vector3.new(targetGround.X - heelGround.X, 0, targetGround.Z - heelGround.Z).Magnitude
				pillarGround = if distToTarget <= 5.5 * scaleUnit then targetGround else heelGround

				local pillarHeight = 26 * scaleUnit
				pillarOuter = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(4.2 * scaleUnit, pillarHeight, 4.2 * scaleUnit),
					CFrame.new(pillarGround.X, pillarGround.Y + pillarHeight * 0.5, pillarGround.Z),
					cobaltBlue,
					Enum.Material.Neon,
					0.24
				)
				pillarInner = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(2.4 * scaleUnit, pillarHeight * 0.96, 2.4 * scaleUnit),
					CFrame.new(pillarGround.X, pillarGround.Y + (pillarHeight * 0.96) * 0.5, pillarGround.Z),
					iceBlue,
					Enum.Material.Neon,
					0.18
				)

				if pillarOuter then
					pillarHighlight = session.TrackHighlight(makeSafeHighlight(pillarOuter, cobaltBlue, 0.88, paleSky, 0.18))
					pillarLight = session.TrackLight(makeSafePointLight(pillarOuter, cobaltBlue, 36 * scaleUnit, 1.55))
					pillarFireEm = session.TrackEmitter(makeContinuousEmitter(
						pillarOuter,
						VFXAssets.Textures.Ptc_AnimeFireTongue,
						ColorSequence.new(iceBlue, cobaltBlue),
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 3.0 * scaleUnit),
							NumberSequenceKeypoint.new(0.5, 4.6 * scaleUnit),
							NumberSequenceKeypoint.new(1, 0.4 * scaleUnit),
						}),
						48,
						NumberRange.new(12 * scaleUnit, 26 * scaleUnit),
						NumberRange.new(0.28, 0.52),
						0.80,
						Vector2.new(135, 35),
						4.0
					))
					pillarFireEm.Acceleration = Vector3.new(0, 22 * scaleUnit, 0)
				end

				-- Helical Beam_AnimeFlame ribbons wrapping the 26-stud fire pillar
				for idx = 1, 2 do
					local phase = (idx - 1) * math.pi
					local bBot = VFXToolkit.MakeSafePart(
						folder,
						"SanjiPillarBeamBot_" .. tostring(idx),
						Enum.PartType.Ball,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(pillarGround),
						cobaltBlue,
						Enum.Material.SmoothPlastic,
						1
					)
					local bTop = VFXToolkit.MakeSafePart(
						folder,
						"SanjiPillarBeamTop_" .. tostring(idx),
						Enum.PartType.Ball,
						Vector3.new(0.2, 0.2, 0.2),
						CFrame.new(pillarGround + Vector3.new(0, pillarHeight, 0)),
						iceBlue,
						Enum.Material.SmoothPlastic,
						1
					)
					local a0 = Instance.new("Attachment")
					a0.Parent = bBot
					local a1 = Instance.new("Attachment")
					a1.Parent = bTop
					local bm = session.TrackBeam(makeSafeBeam(
						bBot,
						a0,
						a1,
						VFXAssets.Textures.Beam_AnimeFlame,
						ColorSequence.new(iceBlue, cobaltBlue),
						4.4 * scaleUnit,
						3.0 * scaleUnit,
						0.80,
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.85),
							NumberSequenceKeypoint.new(0.3, 0.12),
							NumberSequenceKeypoint.new(0.75, 0.22),
							NumberSequenceKeypoint.new(1, 0.92),
						}),
						4.0
					))
					bm.TextureLength = 12
					bm.TextureSpeed = 4.6
					bm.Segments = 18
					table.insert(pillarFlameBeams, {
						Bot = bBot,
						Top = bTop,
						Beam = bm,
						Phase = phase,
					})
				end

				-- White lightning arcs crackling around the fire tornado column
				VFXToolkit.SpawnLightningArcs(
					folder,
					pillarGround + Vector3.new(0, 1.0 * scaleUnit, 0),
					pillarGround + Vector3.new(0, 24 * scaleUnit, 0),
					{
						ArcCount = 4,
						Color = iceBlue,
						CoreColor = arcWhite,
						Width = 1.15 * scaleUnit,
						Jitter = 3.2 * scaleUnit,
						LifeSec = 0.30,
						Segments = 14,
					}
				)

				VFXToolkit.SpawnSakugaHitFlash(folder, pillarGround + Vector3.new(0, 2.2 * scaleUnit, 0), iceBlue, 2.1 * scaleUnit)
				VFXToolkit.SpawnAnimeDetonation(folder, pillarGround, {
					Radius = 13 * scaleUnit,
					PrimaryColor = cobaltBlue,
					SecondaryColor = iceBlue,
					LifeSec = 1.20,
					RockCount = 8,
					LightningCount = 6,
					PlumeHeight = 26 * scaleUnit,
				})
				VFXToolkit.EmitSpriteBurst(folder, pillarGround + Vector3.new(0, 3.0 * scaleUnit, 0), VFXAssets.Textures.Canon_SanjiBlueFlameKick, 6, {
					Name = "SanjiPillarCanonBurst",
					Color = ColorSequence.new(arcWhite, iceBlue),
					Size = NumberSequence.new(7.4 * scaleUnit, 12.2 * scaleUnit),
					Speed = NumberRange.new(3 * scaleUnit, 9 * scaleUnit),
					Lifetime = NumberRange.new(0.28, 0.48),
					SpreadAngle = Vector2.new(120, 65),
					LightEmission = 0.80,
					Brightness = 4.2,
				})
			end

			pillarSpin += dt * 16.5
			local pU = VFXToolkit.SubProgress(elapsed, 2.28, 2.95)
			local growA = easeOutCubic(VFXToolkit.SubProgress(pU, 0, 0.22))
			local fadeA = VFXToolkit.SubProgress(pU, 0.45, 1.0)
			local hScale = lerpNum(0.35, 1.0, growA)
			local curH = 26 * scaleUnit * hScale
			local wOuter = lerpNum(4.2, 11.2, growA) * scaleUnit
			local wInner = lerpNum(2.4, 6.8, growA) * scaleUnit

			if pillarOuter and pillarOuter.Parent then
				pillarOuter.Size = Vector3.new(wOuter, curH, wOuter)
				pillarOuter.CFrame = CFrame.new(pillarGround.X, pillarGround.Y + curH * 0.5, pillarGround.Z)
					* CFrame.Angles(0, pillarSpin, 0)
				pillarOuter.Transparency = lerpNum(0.24, 1, fadeA)
			end
			if pillarInner and pillarInner.Parent then
				pillarInner.Size = Vector3.new(wInner, curH * 0.96, wInner)
				pillarInner.CFrame = CFrame.new(pillarGround.X, pillarGround.Y + (curH * 0.96) * 0.5, pillarGround.Z)
					* CFrame.Angles(0, -pillarSpin * 1.35, 0)
				pillarInner.Transparency = lerpNum(0.18, 1, fadeA)
			end

			if pillarHighlight and pillarHighlight.Parent then
				local hlFade = VFXToolkit.SubProgress(pU, 0.35, 0.85)
				pillarHighlight.FillTransparency = lerpNum(0.88, 1, hlFade)
				pillarHighlight.OutlineTransparency = lerpNum(0.18, 1, hlFade)
				if hlFade >= 1 then
					pillarHighlight:Destroy()
					pillarHighlight = nil
				end
			end

			local beamR = wOuter * 0.48
			for _, item in ipairs(pillarFlameBeams) do
				local ang = pillarSpin * 0.65 + item.Phase
				local bPos = pillarGround + Vector3.new(math.cos(ang) * beamR * 0.65, 0.4 * scaleUnit, math.sin(ang) * beamR * 0.65)
				local tPos = pillarGround + Vector3.new(math.cos(ang + math.pi * 0.8) * beamR, curH, math.sin(ang + math.pi * 0.8) * beamR)
				local tanDir = Vector3.new(-math.sin(ang), 0.5, math.cos(ang)).Unit
				if item.Bot.Parent then
					item.Bot.CFrame = CFrame.lookAt(bPos, bPos + tanDir)
				end
				if item.Top.Parent then
					item.Top.CFrame = CFrame.lookAt(tPos, tPos + tanDir)
				end
				if item.Beam.Parent then
					local curveAmp = beamR * 1.15
					item.Beam.CurveSize0 = math.sin(elapsed * 8 + item.Phase) * curveAmp
					item.Beam.CurveSize1 = -item.Beam.CurveSize0
					item.Beam.Enabled = pU < 0.72
				end
			end

			if pillarFireEm then
				pillarFireEm.Enabled = pU < 0.62
			end
			if pillarLight then
				pillarLight.Brightness = 1.55 * (1 - fadeA)
			end
		elseif pillarSpawned and not pillarCleaned then
			pillarCleaned = true
			if pillarFireEm then
				pillarFireEm.Enabled = false
			end
			for _, item in ipairs(pillarFlameBeams) do
				if item.Beam.Parent then
					item.Beam.Enabled = false
				end
			end
			if pillarOuter and pillarOuter.Parent then
				pillarOuter.Transparency = 1
			end
			if pillarInner and pillarInner.Parent then
				pillarInner.Transparency = 1
			end
			if pillarLight then
				pillarLight.Brightness = 0
			end
			if pillarHighlight and pillarHighlight.Parent then
				pillarHighlight:Destroy()
				pillarHighlight = nil
			end
		end
	end)
end

-- ============================================================================
-- Exported One Piece Wave 1 Skill Specs
-- ============================================================================
local OP_Wave1: { SkillModuleSpec } = {
	{
		UnitId = "OP_Usopp",
		Duration = USOPP_DURATION,
		ComputePose = computeUsoppPose,
		PlayVFX = playUsoppVFX,
	},
	{
		UnitId = "OP_Chopper",
		Duration = CHOPPER_DURATION,
		ComputePose = computeChopperPose,
		PlayVFX = playChopperVFX,
	},
	{
		UnitId = "OP_Nami",
		Duration = NAMI_DURATION,
		ComputePose = computeNamiPose,
		PlayVFX = playNamiVFX,
	},
	{
		UnitId = "OP_Sanji",
		Duration = SANJI_DURATION,
		ComputePose = computeSanjiPose,
		PlayVFX = playSanjiVFX,
	},
}

return OP_Wave1
