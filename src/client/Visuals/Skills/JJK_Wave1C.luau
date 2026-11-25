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

local NANAMI_DURATION = 3.00
local MEGUMI_DURATION = 3.20
local MEGUMI_EVO_DURATION = 3.60

-- 3-Tier Vivid Daylight Palettes
local NANAMI_DEEP_NAVY = Color3.fromRGB(18, 42, 115)
local NANAMI_VIVID_GOLD = Color3.fromRGB(255, 195, 28)
local NANAMI_VIVID_CYAN = Color3.fromRGB(24, 185, 255)
local NANAMI_WHITE_GOLD = Color3.fromRGB(255, 250, 205)

local MEG_DEEP_INK = Color3.fromRGB(16, 10, 34)
local MEG_VIVID_VIOLET = Color3.fromRGB(145, 48, 255)
local MEG_NUE_AMBER = Color3.fromRGB(255, 135, 20)
local MEG_HOT_CORE = Color3.fromRGB(255, 232, 175)

local DOM_ABYSSAL_INK = Color3.fromRGB(10, 8, 22)
local DOM_ROYAL_VIOLET = Color3.fromRGB(130, 38, 255)
local DOM_MAHORAGA_GOLD = Color3.fromRGB(255, 205, 35)
local DOM_DEEP_BRONZE = Color3.fromRGB(110, 68, 6)

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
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
	RightHand = Vector3.new(1.15, 0.25, -0.85),
	LeftHand = Vector3.new(-1.15, 0.25, -0.85),
	Head = Vector3.new(0, 1.5, 0),
	UpperTorso = Vector3.new(0, 0.25, 0),
}

local function samplePartCF(ctx: SkillContext, partName: string, rig: RigSample, rigScale: number): CFrame
	local unitModel = ctx.UnitModel
	if unitModel and unitModel.Parent then
		local found = unitModel:FindFirstChild(partName)
		if found and found:IsA("BasePart") then
			return found.CFrame
		end
		if partName == "RightHand" then
			local alt = unitModel:FindFirstChild("RightLowerArm") or unitModel:FindFirstChild("Right Arm")
			if alt and alt:IsA("BasePart") then
				return alt.CFrame
			end
		elseif partName == "LeftHand" then
			local alt = unitModel:FindFirstChild("LeftLowerArm") or unitModel:FindFirstChild("Left Arm")
			if alt and alt:IsA("BasePart") then
				return alt.CFrame
			end
		end
	end
	local off = FALLBACK_PART_OFFSETS[partName] or Vector3.zero
	return rig.RootCF * CFrame.new(off * rigScale)
end

local function resolveFloor(ctx: SkillContext, pos: Vector3): number
	return VFXToolkit.ResolveFloorY(pos, ctx.ResolveFloorY)
end

local function resolveGroundGuarded(ctx: SkillContext, pos: Vector3, initFloorY: number): number
	local y = resolveFloor(ctx, pos)
	if y > initFloorY + 3.5 then
		y = resolveFloor(ctx, Vector3.new(pos.X, initFloorY + 2.0, pos.Z))
		if y > initFloorY + 3.5 then
			y = initFloorY
		end
	end
	return y
end

local function resolveTargetGround(
	ctx: SkillContext,
	originPos: Vector3,
	flatFwd: Vector3,
	initFloorY: number,
	defaultRange: number,
	maxRange: number
): (Vector3, Vector3)
	local rawTarget = if typeof(ctx.TargetPos) == "Vector3"
		then ctx.TargetPos :: Vector3
		elseif type(ctx.EnemyPositions) == "table" and typeof(ctx.EnemyPositions[1]) == "Vector3" then ctx.EnemyPositions[1] :: Vector3
		else nil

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
	local floorY = resolveGroundGuarded(ctx, targetXZ, initFloorY)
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

	local rigInit = sampleRigOrigin(ctx)
	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initFloorY = resolveFloor(ctx, rigInit.RootPos)

	local bodyHL: Highlight? = nil
	local startClk = os.clock()

	local session = {}
	session.Folder = effectFolder
	session.Scale = scaleUnit
	session.InitRig = rigInit
	session.InitFloorY = initFloorY
	session.StartClock = startClk

	function session.TrackEmitter(em: ParticleEmitter): ParticleEmitter
		table.insert(trackedEmitters, em)
		return em
	end

	function session.TrackBeam(bm: Beam): Beam
		table.insert(trackedBeams, bm)
		return bm
	end

	function session.TrackLight(pl: PointLight): PointLight
		pl.Brightness = math.min(pl.Brightness, MAX_LIGHT_BRIGHTNESS)
		pl.Shadows = false
		table.insert(trackedLights, pl)
		return pl
	end

	function session.TrackHighlight(hl: Highlight): Highlight
		table.insert(trackedHighlights, hl)
		return hl
	end

	function session.AttachBodyHighlight(fillCol: Color3, outlineCol: Color3)
		if ctx.UnitModel and ctx.UnitModel.Parent then
			bodyHL = session.TrackHighlight(makeSafeHighlight(ctx.UnitModel, fillCol, 0.88, outlineCol, 0.14))
		end
	end

	function session.Start(onFrame: (elapsed: number, dt: number, rig: RigSample, curFloorY: number) -> ())
		conn = RunService.RenderStepped:Connect(function(dt: number)
			local elapsed = os.clock() - startClk
			if elapsed > duration + 1.25 or not effectFolder.Parent then
				teardown()
				return
			end
			if bodyHL and bodyHL.Parent and elapsed > duration - 0.30 then
				local fadeU = clamp01((elapsed - (duration - 0.30)) / 0.30)
				bodyHL.OutlineTransparency = 0.14 + fadeU * 0.86
				bodyHL.FillTransparency = 0.88 + fadeU * 0.12
			end
			local rig = sampleRigOrigin(ctx)
			local curFloorY = resolveGroundGuarded(ctx, rig.RootPos, initFloorY)
			onFrame(elapsed, math.min(dt, 0.05), rig, curFloorY)
		end)
	end

	return session
end

local function createDualLayerVerticalAura(
	session: any,
	originPos: Vector3,
	scaleUnit: number,
	outerColor: Color3,
	innerColor: Color3,
	radiusOuter: number,
	radiusInner: number,
	prefix: string
): Part
	local folder = session.Folder
	local holder = VFXToolkit.MakeSafePart(
		folder,
		prefix .. "_Anchor",
		Enum.PartType.Block,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(originPos),
		outerColor,
		Enum.Material.SmoothPlastic,
		1
	)

	local layers = {
		{ Radius = radiusOuter * scaleUnit, Color = outerColor, LightEm = 0.24, Bright = 2.6, Width = 2.2 * scaleUnit, Speed = 3.2, Trans = 0.25, Sub = "Outer" },
		{ Radius = radiusInner * scaleUnit, Color = innerColor, LightEm = 0.78, Bright = 3.8, Width = 1.65 * scaleUnit, Speed = 4.4, Trans = 0.14, Sub = "Inner" },
	}

	for _, layer in ipairs(layers) do
		for i = 1, 3 do
			local ang = math.rad((i - 1) * 120 + (if layer.Sub == "Inner" then 30 else 0))
			local off = Vector3.new(math.cos(ang) * layer.Radius, 0, math.sin(ang) * layer.Radius)
			local a0 = Instance.new("Attachment")
			a0.Position = off + Vector3.new(0, -0.1 * scaleUnit, 0)
			a0.Parent = holder
			local a1 = Instance.new("Attachment")
			a1.Position = off + Vector3.new(0, 7.6 * scaleUnit, 0)
			a1.Parent = holder

			local bm = Instance.new("Beam")
			bm.Name = string.format("%s_%s_%d", prefix, layer.Sub, i)
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.Texture = VFXAssets.Textures.FX_AuraVerticalFlow
			bm.TextureMode = Enum.TextureMode.Wrap
			bm.TextureLength = 3.2 * scaleUnit
			bm.TextureSpeed = layer.Speed
			bm.Width0 = layer.Width
			bm.Width1 = layer.Width * 0.48
			bm.Color = ColorSequence.new(layer.Color)
			bm.Brightness = layer.Bright
			bm.LightEmission = math.min(layer.LightEm, MAX_LIGHT_EMISSION)
			bm.LightInfluence = 0
			bm.FaceCamera = true
			bm.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.18, layer.Trans),
				NumberSequenceKeypoint.new(0.75, layer.Trans + 0.14),
				NumberSequenceKeypoint.new(1, 1),
			})
			bm.Parent = holder
			session.TrackBeam(bm)
		end
	end
	return holder
end

local function spawnDualContrastBurst(
	parent: Instance,
	pos: Vector3,
	axisDir: Vector3,
	texId: string,
	namePrefix: string,
	coreCol: Color3,
	mainCol: Color3,
	deepCol: Color3,
	size0: number,
	size1: number,
	life: number,
	rotSpeed: number?
)
	if not parent.Parent then
		return
	end
	local orientCF = safeLookAt(pos, axisDir, Vector3.new(0, 0, -1))
	local rSpd = math.abs(rotSpeed or 260)
	VFXToolkit.EmitSpriteBurst(parent, pos, texId, 1, {
		Name = namePrefix .. "_Deep",
		Color = ColorSequence.new(mainCol, deepCol),
		Size = NumberSequence.new(size0 * 1.06, size1 * 1.06),
		Speed = NumberRange.new(0.2, 0.6),
		Lifetime = NumberRange.new(life, life + 0.05),
		SpreadAngle = Vector2.zero,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LightEmission = 0.22,
		Brightness = 2.5,
		RotSpeed = NumberRange.new(-rSpd * 0.7, rSpd * 0.7),
		AnchorCFrame = orientCF,
		EmissionDirection = Enum.NormalId.Front,
	})
	VFXToolkit.EmitSpriteBurst(parent, pos, texId, 1, {
		Name = namePrefix .. "_Vivid",
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, coreCol),
			ColorSequenceKeypoint.new(0.45, mainCol),
			ColorSequenceKeypoint.new(1, deepCol),
		}),
		Size = NumberSequence.new(size0, size1),
		Speed = NumberRange.new(0.2, 0.8),
		Lifetime = NumberRange.new(life * 0.92, life),
		SpreadAngle = Vector2.zero,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LightEmission = 0.78,
		Brightness = 3.9,
		RotSpeed = NumberRange.new(-rSpd, rSpd),
		AnchorCFrame = orientCF,
		EmissionDirection = Enum.NormalId.Front,
	})
end

-- ============================================================================
-- UNIT 1: JJK_Nanami — Kento Nanami (Overtime Binding Vow: 7:3 Collapse | 3.00s)
-- ============================================================================
local NANAMI_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.92s: Tie-Wrap Overtime Ignition (left hand wraps tie around right forearm)
	{
		Time = 0.42,
		HoverY = 0,
		LungeZ = 0.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(4, -14, 0),
			Neck = Vector3.new(-4, 14, 0),
			RightShoulder = Vector3.new(54, 12, -16),
			RightElbow = Vector3.new(82, 0, 0),
			LeftShoulder = Vector3.new(58, 28, -20),
			LeftElbow = Vector3.new(92, 0, 0),
		}),
	},
	{
		Time = 0.88,
		HoverY = 0,
		LungeZ = 0.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.10, 0),
			Waist = Vector3.new(6, -16, 0),
			Neck = Vector3.new(-6, 16, 0),
			RightShoulder = Vector3.new(112, -28, 24),
			RightElbow = Vector3.new(58, 0, 0),
			LeftShoulder = Vector3.new(28, 18, -14),
			LeftElbow = Vector3.new(54, 0, 0),
		}),
	},
	-- 1.10-1.35s: Sharp Forward Dash Crouch -> Coiled Cleaver Draw-Back (LungeZ = +3.6)
	{
		Time = 1.28,
		HoverY = 0,
		LungeZ = 2.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.44, 0),
			Root = Vector3.new(-20, 14, 0),
			Waist = Vector3.new(-14, 28, 0),
			Neck = Vector3.new(16, -34, 0),
			RightShoulder = Vector3.new(68, -68, 28),
			RightElbow = Vector3.new(42, 0, 0),
			LeftShoulder = Vector3.new(42, 24, -16),
			LeftElbow = Vector3.new(62, 0, 0),
			LeftHip = Vector3.new(44, 8, -8),
			LeftKnee = Vector3.new(-58, 0, 0),
			RightHip = Vector3.new(-32, -8, 8),
			RightKnee = Vector3.new(-36, 0, 0),
		}),
	},
	{
		Time = 1.48,
		HoverY = 0,
		LungeZ = 3.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.42, 0),
			Root = Vector3.new(-18, 22, 0),
			Waist = Vector3.new(-12, 34, 0),
			Neck = Vector3.new(14, -44, 0),
			RightShoulder = Vector3.new(136, -42, 30),
			RightElbow = Vector3.new(26, 0, 0),
			LeftShoulder = Vector3.new(38, 22, -16),
			LeftElbow = Vector3.new(58, 0, 0),
			LeftHip = Vector3.new(46, 8, -8),
			LeftKnee = Vector3.new(-56, 0, 0),
			RightHip = Vector3.new(-34, -8, 8),
			RightKnee = Vector3.new(-38, 0, 0),
		}),
	},
	-- 1.62s: CRITICAL 7:3 SINGLE-HAND DIAGONAL DOWNWARD CLEAVE!
	{
		Time = 1.66,
		HoverY = 0,
		LungeZ = 3.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.36, 0),
			Root = Vector3.new(-16, -24, 0),
			Waist = Vector3.new(-22, -32, 0),
			Neck = Vector3.new(18, 42, 0),
			RightShoulder = Vector3.new(42, 46, -24),
			RightElbow = Vector3.new(14, 0, 0),
			RightWrist = Vector3.new(-26, 22, 0),
			LeftShoulder = Vector3.new(-18, -12, -20),
			LeftElbow = Vector3.new(38, 0, 0),
			LeftHip = Vector3.new(42, 6, -8),
			LeftKnee = Vector3.new(-50, 0, 0),
			RightHip = Vector3.new(-28, -6, 8),
			RightKnee = Vector3.new(-32, 0, 0),
		}),
	},
	-- Hold decisive cleave follow-through through 2.15s
	{
		Time = 2.12,
		HoverY = 0,
		LungeZ = 3.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.28, 0),
			Root = Vector3.new(-10, -18, 0),
			Waist = Vector3.new(-14, -24, 0),
			Neck = Vector3.new(12, 32, 0),
			RightShoulder = Vector3.new(36, 42, -20),
			RightElbow = Vector3.new(20, 0, 0),
		}),
	},
	-- 2.55-2.78s: Upright composed stance, left hand briefly touches glasses
	{
		Time = 2.62,
		HoverY = 0,
		LungeZ = 1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.02, 0),
			Waist = Vector3.new(2, 6, 0),
			Neck = Vector3.new(4, -6, 0),
			LeftShoulder = Vector3.new(96, 18, -14),
			LeftElbow = Vector3.new(108, 0, 0),
			RightShoulder = Vector3.new(14, -12, 16),
			RightElbow = Vector3.new(28, 0, 0),
		}),
	},
	{
		Time = NANAMI_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeNanamiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(NANAMI_KEYFRAMES, elapsed, dur > 0 and dur or NANAMI_DURATION, rigScale)
end

local function buildNanamiCleaver(session: any, scaleUnit: number)
	local folder = session.Folder
	local blade = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_EnergyBlade",
		Vector3.new(0.24 * scaleUnit, 4.2 * scaleUnit, 0.72 * scaleUnit),
		CFrame.new(),
		Color3.fromRGB(228, 224, 212),
		Enum.Material.SmoothPlastic,
		0
	)
	local clothBand = VFXToolkit.MakeSafePart(
		folder,
		"NanamiCleaverWrap",
		Enum.PartType.Block,
		Vector3.new(0.28 * scaleUnit, 3.0 * scaleUnit, 0.78 * scaleUnit),
		CFrame.new(),
		Color3.fromRGB(242, 240, 232),
		Enum.Material.SmoothPlastic,
		0
	)
	session.TrackHighlight(makeSafeHighlight(blade, NANAMI_VIVID_GOLD, 0.88, NANAMI_VIVID_CYAN, 0.08))

	local function update(handCF: CFrame)
		local cf = handCF * CFrame.new(0, -0.15 * scaleUnit, -2.0 * scaleUnit) * CFrame.Angles(math.rad(-82), 0, 0)
		blade.CFrame = cf
		clothBand.CFrame = cf
	end

	local function fadeOut()
		for _, p in ipairs({ blade, clothBand }) do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			end
		end
	end

	return { Update = update, FadeOut = fadeOut }
end

local function playNanamiVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Nanami_Ratio73", NANAMI_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(NANAMI_VIVID_GOLD, NANAMI_DEEP_NAVY)

	local cleaver = buildNanamiCleaver(session, s)
	local auraAnchor = createDualLayerVerticalAura(
		session,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY, session.InitRig.RootPos.Z),
		s,
		NANAMI_DEEP_NAVY,
		NANAMI_VIVID_GOLD,
		2.8,
		1.85,
		"NanamiOvertimeAura"
	)

	VFXToolkit.SpawnDecalPlate(
		folder,
		"NanamiDressShoeCrack",
		VFXAssets.Textures.Ground_CraterCrack,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY + 0.04, session.InitRig.RootPos.Z),
		12 * s,
		Color3.new(1, 1, 1),
		0.08,
		1.45,
		0
	)
	VFXToolkit.SpawnSakugaCard3D(
		folder,
		CFrame.lookAt(session.InitRig.RootPos + Vector3.new(0, 5.2 * s, 0), session.InitRig.RootPos + Vector3.new(0, 5.2 * s, 0) + session.InitRig.FlatFwd),
		VFXAssets.Textures.Detail_Nanami_OvertimeTieFlame,
		11 * s,
		14 * s,
		{
			Name = "NanamiOvertimeTieFlameCard",
			Color = NANAMI_VIVID_GOLD,
			DeepRimColor = NANAMI_DEEP_NAVY,
			CrossPlanes = true,
			Brightness = 4.0,
			StartScale = 0.72,
			EndScale = 1.18,
			SpinDegPerSec = 32,
			LifeSec = 1.65,
			StartTransparency = 0.06,
		}
	)

	local rulerBoard: Part? = nil
	local lockedRatio = false
	local cleaved = false
	local collapsed = false
	local fadedCleaver = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		if elapsed < 2.35 then
			cleaver.Update(rHandCF)
		elseif not fadedCleaver then
			fadedCleaver = true
			cleaver.FadeOut()
		end
		if auraAnchor.Parent then
			auraAnchor.CFrame = CFrame.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
		end

		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 9.5 * s, 16 * s)
		local rulerPos = targetGround + Vector3.new(0, 3.2 * s, 0)
		local rightAxis = safeUnit(Vector3.new(-aimDir.Z, 0, aimDir.X), Vector3.new(1, 0, 0))
		local ratioNodePos = rulerPos + rightAxis * (2.8 * s) -- Exact 70% (7:3) mark across the 14-stud span

		-- 0.92s: 7:3 Geometric Ratio Lock-On (Canon_Ratio73Ruler + pulsing 70% weak-point node)
		if not lockedRatio and elapsed >= 0.92 then
			lockedRatio = true
			local rb = VFXToolkit.MakeSafePart(
				folder,
				"NanamiRatio73Overlay",
				Enum.PartType.Block,
				Vector3.new(14.0 * s, 6.5 * s, 0.05),
				CFrame.lookAt(rulerPos, rig.RootPos),
				NANAMI_VIVID_GOLD,
				Enum.Material.SmoothPlastic,
				1
			)
			local dF = Instance.new("Decal")
			dF.Face = Enum.NormalId.Front
			dF.Texture = VFXAssets.Textures.Canon_Ratio73Ruler
			dF.Color3 = NANAMI_VIVID_GOLD
			dF.Transparency = 0.04
			dF.Parent = rb
			local dB = dF:Clone()
			dB.Face = Enum.NormalId.Back
			dB.Parent = rb
			rulerBoard = rb
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(ratioNodePos, rig.RootPos),
				VFXAssets.Textures.Detail_Nanami_WeakpointCrosshair,
				10.5 * s,
				10.5 * s,
				{
					Name = "NanamiWeakpointCrosshairCard",
					Color = NANAMI_VIVID_CYAN,
					DeepRimColor = NANAMI_VIVID_GOLD,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 1.45,
					EndScale = 0.85,
					SpinDegPerSec = 120,
					LifeSec = 0.72,
					StartTransparency = 0.04,
				}
			)

			spawnDualContrastBurst(
				folder,
				rulerPos,
				aimDir,
				VFXAssets.Textures.Canon_Ratio73Ruler,
				"NanamiRatioOverlayBurst",
				NANAMI_WHITE_GOLD,
				NANAMI_VIVID_GOLD,
				NANAMI_DEEP_NAVY,
				8.0 * s,
				14.5 * s,
				0.72,
				0
			)
			VFXToolkit.EmitSpriteBurst(folder, ratioNodePos, VFXAssets.Textures.Ptc_ImpactStar4, 2, {
				Name = "Nanami73WeakPointStar",
				Color = ColorSequence.new(NANAMI_WHITE_GOLD, NANAMI_VIVID_CYAN),
				Size = NumberSequence.new(2.2 * s, 4.6 * s),
				Speed = NumberRange.new(0.2, 0.6),
				Lifetime = NumberRange.new(0.55, 0.68),
				LightEmission = 0.80,
				Brightness = 4.0,
			})
			VFXToolkit.EmitSpriteBurst(folder, ratioNodePos, VFXAssets.Textures.Ptc_MuzzleFlareSpikes, 2, {
				Name = "Nanami73WeakPointFlare",
				Color = ColorSequence.new(NANAMI_VIVID_GOLD, NANAMI_VIVID_CYAN),
				Size = NumberSequence.new(1.8 * s, 4.2 * s),
				Speed = NumberRange.new(0.2, 0.6),
				Lifetime = NumberRange.new(0.55, 0.68),
				LightEmission = 0.80,
				Brightness = 4.0,
			})
		end

		-- 1.62s: Critical 7:3 Cleave through weak-point node
		if not cleaved and elapsed >= 1.62 then
			cleaved = true
			if rulerBoard and rulerBoard.Parent then
				rulerBoard:Destroy()
			end
			local slashStart = rig.RootPos + aimDir * (2.6 * s) + Vector3.new(0, 0.45 * s, 0)
			VFXToolkit.SpawnSlashWave3D(folder, slashStart, aimDir, {
				WideWave = true,
				Color = NANAMI_VIVID_GOLD,
				RimColor = NANAMI_VIVID_CYAN,
				Width = 14.0 * s,
				Range = 20.0 * s,
				RollDeg = -36,
				TravelSec = 0.36,
				WithSpaceTear = true,
			})
			VFXToolkit.SpawnSakugaHitFlash(folder, ratioNodePos, NANAMI_VIVID_GOLD, 2.1 * s)
			spawnDualContrastBurst(
				folder,
				ratioNodePos,
				aimDir,
				VFXAssets.Textures.Canon_Ratio73Ruler,
				"Nanami73Shatter",
				NANAMI_WHITE_GOLD,
				NANAMI_VIVID_GOLD,
				NANAMI_DEEP_NAVY,
				12.0 * s,
				22.0 * s,
				0.34,
				210
			)
			VFXToolkit.EmitSpriteBurst(folder, ratioNodePos, VFXAssets.Textures.Ptc_SparkStreak, 22, {
				Name = "Nanami73GoldenShards",
				Color = ColorSequence.new(NANAMI_WHITE_GOLD, NANAMI_VIVID_CYAN),
				Size = NumberSequence.new(0.55 * s, 0),
				Speed = NumberRange.new(32, 64),
				Lifetime = NumberRange.new(0.24, 0.42),
				SpreadAngle = Vector2.new(165, 165),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				LightEmission = 0.82,
				Brightness = 4.0,
			})
			VFXToolkit.EmitSpriteBurst(folder, ratioNodePos, VFXAssets.Textures.Ptc_SpeedLines, 14, {
				Name = "Nanami73SlashRays",
				Color = ColorSequence.new(NANAMI_WHITE_GOLD, NANAMI_VIVID_GOLD),
				Size = NumberSequence.new(0.95 * s, 0.1),
				Speed = NumberRange.new(38, 72),
				Lifetime = NumberRange.new(0.18, 0.30),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end

		-- 1.77s: Collapse Structural Eruption from targetGround
		if not collapsed and elapsed >= 1.77 then
			collapsed = true
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 12 * s, 0)),
				VFXAssets.Textures.Detail_Nanami_CollapseShatterWave,
				26 * s,
				24 * s,
				{
					Name = "NanamiCollapseShatterWaveCard",
					Color = NANAMI_VIVID_GOLD,
					DeepRimColor = NANAMI_DEEP_NAVY,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.68,
					EndScale = 1.34,
					SpinDegPerSec = 38,
					LifeSec = 1.15,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 13 * s,
				PrimaryColor = NANAMI_VIVID_GOLD,
				SecondaryColor = NANAMI_VIVID_CYAN,
				LifeSec = 1.25,
				RockCount = 11,
				LightningCount = 6,
				PlumeHeight = 24 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 2: JJK_Megumi — Ten Shadows: Nue & Divine Dog Totality (3.20s)
-- ============================================================================
local MEGUMI_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.98s: Ten Shadows Wing Shadow-Puppet Mudra in front of chest
	{
		Time = 0.32,
		HoverY = 0,
		LungeZ = 0.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(-8, 0, 0),
			Neck = Vector3.new(8, 0, 0),
			RightShoulder = Vector3.new(68, -28, 18),
			RightElbow = Vector3.new(96, 0, 0),
			RightWrist = Vector3.new(-14, -22, 18),
			LeftShoulder = Vector3.new(68, 28, -18),
			LeftElbow = Vector3.new(96, 0, 0),
			LeftWrist = Vector3.new(-14, 22, -18),
			LeftHip = Vector3.new(16, 4, -5),
			LeftKnee = Vector3.new(-24, 0, 0),
			RightHip = Vector3.new(-12, -4, 5),
			RightKnee = Vector3.new(-18, 0, 0),
		}),
	},
	{
		Time = 0.90,
		HoverY = 0,
		LungeZ = 0.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Waist = Vector3.new(-10, 0, 0),
			Neck = Vector3.new(10, 0, 0),
			RightShoulder = Vector3.new(74, -32, 20),
			RightElbow = Vector3.new(102, 0, 0),
			LeftShoulder = Vector3.new(74, 32, -20),
			LeftElbow = Vector3.new(102, 0, 0),
		}),
	},
	-- 0.98-1.85s: Snap right arm forward commanding Divine Dog & Nue
	{
		Time = 1.12,
		HoverY = 0,
		LungeZ = 1.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.24, 0),
			Root = Vector3.new(-12, -14, 0),
			Waist = Vector3.new(-12, -16, 0),
			Neck = Vector3.new(10, 26, 0),
			RightShoulder = Vector3.new(96, 6, -6),
			RightElbow = Vector3.new(10, 0, 0),
			LeftShoulder = Vector3.new(26, 14, -18),
			LeftElbow = Vector3.new(64, 0, 0),
			LeftHip = Vector3.new(30, 6, -6),
			LeftKnee = Vector3.new(-40, 0, 0),
			RightHip = Vector3.new(-22, -6, 6),
			RightKnee = Vector3.new(-28, 0, 0),
		}),
	},
	-- 1.45-2.15s: Hold command as Nue dives
	{
		Time = 1.88,
		HoverY = 0,
		LungeZ = 1.7,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.20, 0),
			Root = Vector3.new(-10, -10, 0),
			Waist = Vector3.new(-8, -12, 0),
			Neck = Vector3.new(-4, 18, 0),
			RightShoulder = Vector3.new(112, 4, -8),
			RightElbow = Vector3.new(12, 0, 0),
			LeftShoulder = Vector3.new(32, 12, -16),
			LeftElbow = Vector3.new(54, 0, 0),
		}),
	},
	{
		Time = 2.65,
		HoverY = 0,
		LungeZ = 0.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(2, -4, 0),
			RightShoulder = Vector3.new(28, -8, 12),
			RightElbow = Vector3.new(28, 0, 0),
		}),
	},
	{
		Time = MEGUMI_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeMegumiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(MEGUMI_KEYFRAMES, elapsed, dur > 0 and dur or MEGUMI_DURATION, rigScale)
end

local function playMegumiVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Megumi_TenShadows", MEGUMI_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(MEG_VIVID_VIOLET, MEG_DEEP_INK)

	local spawnedInkPool = false
	local dogSlashed = false
	local nueDived = false
	local nueDetonated = false
	local nextShadowWisp = 0.25

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 11 * s, 20 * s)
		local targetChest = targetGround + Vector3.new(0, 2.8 * s, 0)

		-- 0.25s: Expanding Ten Shadows glossy black ink pool flush on targetGround
		if not spawnedInkPool and elapsed >= 0.25 then
			spawnedInkPool = true
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MegumiShadowInkSplashPlate",
				VFXAssets.Textures.Detail_Megumi_ShadowInkSplash,
				targetGround + Vector3.new(0, 0.08, 0),
				26 * s,
				MEG_VIVID_VIOLET,
				0.04,
				2.40,
				18
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MegumiTenShadowsInkPool",
				VFXAssets.Textures.Canon_TenShadowsInkPool,
				targetGround + Vector3.new(0, 0.05, 0),
				24 * s,
				MEG_VIVID_VIOLET,
				0.04,
				2.65,
				0
			)
		end

		if elapsed >= 0.28 and elapsed < 2.50 and elapsed >= nextShadowWisp then
			nextShadowWisp = elapsed + 0.26
			for _, origin in ipairs({ Vector3.new(rig.RootPos.X, curFloorY + 0.2, rig.RootPos.Z), targetGround + Vector3.new(0, 0.2, 0) }) do
				VFXToolkit.EmitSpriteBurst(folder, origin, VFXAssets.Textures.Ptc_DarkWispySmoke, 3, {
					Name = "MegumiShadowSmoke",
					Color = ColorSequence.new(Color3.fromRGB(20, 12, 42), Color3.fromRGB(6, 4, 12)),
					Size = NumberSequence.new(3.2 * s, 7.5 * s),
					Speed = NumberRange.new(2, 8),
					Lifetime = NumberRange.new(0.42, 0.65),
					LightEmission = 0.05,
					Brightness = 1.0,
				})
				VFXToolkit.EmitSpriteBurst(folder, origin, VFXAssets.Textures.Ptc_CursedAuraFlame, 2, {
					Name = "MegumiShadowFlame",
					Color = ColorSequence.new(MEG_VIVID_VIOLET, MEG_DEEP_INK),
					Size = NumberSequence.new(2.2 * s, 5.2 * s),
					Speed = NumberRange.new(5, 13),
					Lifetime = NumberRange.new(0.32, 0.48),
					LightEmission = 0.76,
					Brightness = 3.5,
				})
			end
		end

		-- 1.12s: Divine Dog Totality Twin Crossing Claw Swipes
		if not dogSlashed and elapsed >= 1.12 then
			dogSlashed = true
			local clawOrigin = targetGround - aimDir * (6.5 * s) + Vector3.new(0, 2.2 * s, 0)
			for _, rollDeg in ipairs({ 28, -28 }) do
				VFXToolkit.SpawnSlashWave3D(folder, clawOrigin, aimDir, {
					WideWave = true,
					Color = MEG_VIVID_VIOLET,
					RimColor = MEG_NUE_AMBER,
					Width = 12.5 * s,
					Range = 16.0 * s,
					RollDeg = rollDeg,
					TravelSec = 0.34,
					WithSpaceTear = true,
				})
			end
			spawnDualContrastBurst(
				folder,
				targetChest,
				aimDir,
				VFXAssets.Textures.Canon_MegumiNueClawBolt,
				"DivineDogClawTear",
				MEG_HOT_CORE,
				MEG_VIVID_VIOLET,
				MEG_DEEP_INK,
				4.5 * s,
				16.0 * s,
				0.40,
				220
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, MEG_VIVID_VIOLET, 1.7 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(targetChest + Vector3.new(0, 4 * s, 0), targetChest + aimDir * (8 * s)),
				VFXAssets.Textures.Detail_Megumi_DivineDogSilhouette,
				18 * s,
				16 * s,
				{
					Name = "MegumiDivineDogSilhouetteCard",
					Color = MEG_VIVID_VIOLET,
					DeepRimColor = MEG_DEEP_INK,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.72,
					EndScale = 1.24,
					LifeSec = 0.78,
					StartTransparency = 0.04,
				}
			)
		end

		-- 1.42s: Nue Swooping Wing Dive (Mesh_EnergyWingPair diving from targetFloorY + 18)
		if not nueDived and elapsed >= 1.42 then
			nueDived = true
			local diveStart = targetGround - aimDir * (10 * s) + Vector3.new(0, 18 * s, 0)
			local diveEnd = targetGround + Vector3.new(0, 1.8 * s, 0)
			local diveCF0 = CFrame.lookAt(diveStart, diveEnd)
			local diveCF1 = CFrame.lookAt(diveEnd, diveEnd + safeUnit(diveEnd - diveStart, aimDir))

			local wings = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_EnergyWingPair",
				Vector3.new(17.5 * s, 15.0 * s, 6.5 * s),
				diveCF0,
				MEG_NUE_AMBER,
				Enum.Material.SmoothPlastic,
				0.08,
				0.48,
				{
					CFrame = diveCF1,
					Size = Vector3.new(21.0 * s, 18.0 * s, 7.8 * s),
				}
			)
			session.TrackHighlight(makeSafeHighlight(wings, MEG_NUE_AMBER, 0.86, MEG_HOT_CORE, 0.06))
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				diveCF0,
				VFXAssets.Textures.Detail_Megumi_NueThunderWings,
				22 * s,
				18 * s,
				{
					Name = "MegumiNueThunderWingsCard",
					Color = MEG_NUE_AMBER,
					DeepRimColor = MEG_VIVID_VIOLET,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.75,
					EndScale = 1.25,
					TravelOffset = diveEnd - diveStart,
					LifeSec = 0.72,
					StartTransparency = 0.04,
				}
			)
			task.delay(0.46, function()
				if wings.Parent then
					TweenService:Create(wings, TweenInfo.new(0.24), { Transparency = 1 }):Play()
				end
			end)
			Debris:AddItem(wings, 0.72)

			VFXToolkit.SpawnLightningArcs(folder, diveStart, diveEnd, {
				ArcCount = 4,
				Color = MEG_NUE_AMBER,
				CoreColor = MEG_VIVID_VIOLET,
				Width = 1.2 * s,
				Jitter = 2.0 * s,
				LifeSec = 0.48,
			})
		end

		-- 1.92s: Nue Lightning Grid Detonation
		if not nueDetonated and elapsed >= 1.92 then
			nueDetonated = true
			spawnDualContrastBurst(
				folder,
				targetChest,
				Vector3.yAxis,
				VFXAssets.Textures.Canon_MegumiNueClawBolt,
				"NueLightningClawBurst",
				MEG_HOT_CORE,
				MEG_NUE_AMBER,
				MEG_VIVID_VIOLET,
				6.0 * s,
				20.0 * s,
				0.52,
				240
			)
			-- 8 jagged violet-orange lightning arcs webbing across the shadow pool
			for i = 1, 8 do
				local ang = math.rad((i - 1) * 45)
				local rimPt = targetGround + Vector3.new(math.cos(ang) * 12 * s, 0.45 * s, math.sin(ang) * 12 * s)
				VFXToolkit.SpawnLightningArcs(folder, targetChest, rimPt, {
					ArcCount = 1,
					Color = if (i % 2 == 1) then MEG_NUE_AMBER else MEG_VIVID_VIOLET,
					CoreColor = MEG_HOT_CORE,
					Width = 1.05 * s,
					Jitter = 1.6 * s,
					LifeSec = 0.45,
				})
			end
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 14 * s,
				PrimaryColor = MEG_NUE_AMBER,
				SecondaryColor = MEG_VIVID_VIOLET,
				LifeSec = 1.20,
				RockCount = 8,
				LightningCount = 8,
				PlumeHeight = 24 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 3: JJK_Megumi_Evo — Domain Expansion: Chimera Shadow Garden (3.60s)
-- ============================================================================
local MEGUMI_EVO_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-1.05s: Interlocked Domain Mudra in front of chest, fierce chin-lift
	{
		Time = 0.42,
		HoverY = 0,
		LungeZ = 0.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.16, 0),
			Waist = Vector3.new(8, 0, 0),
			Neck = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(64, -24, 16),
			RightElbow = Vector3.new(108, 0, 0),
			RightWrist = Vector3.new(-10, -18, 0),
			LeftShoulder = Vector3.new(64, 24, -16),
			LeftElbow = Vector3.new(108, 0, 0),
			LeftWrist = Vector3.new(-10, 18, 0),
			LeftHip = Vector3.new(18, 6, -6),
			LeftKnee = Vector3.new(-26, 0, 0),
			RightHip = Vector3.new(-14, -6, 6),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
	},
	{
		Time = 0.98,
		HoverY = 0,
		LungeZ = 0.3,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Waist = Vector3.new(12, 0, 0),
			Neck = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(68, -26, 18),
			RightElbow = Vector3.new(112, 0, 0),
			LeftShoulder = Vector3.new(68, 26, -18),
			LeftElbow = Vector3.new(112, 0, 0),
		}),
	},
	-- 1.15-2.55s: Sweep BOTH arms wide commanding the shadow ocean
	{
		Time = 1.32,
		HoverY = 0,
		LungeZ = 1.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.22, 0),
			Root = Vector3.new(6, 0, 0),
			Waist = Vector3.new(10, 0, 0),
			Neck = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(38, -76, 36),
			RightElbow = Vector3.new(18, 0, 0),
			LeftShoulder = Vector3.new(38, 76, -36),
			LeftElbow = Vector3.new(18, 0, 0),
		}),
	},
	{
		Time = 2.15,
		HoverY = 0.3,
		LungeZ = 1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(14, 0, 0),
			Neck = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(122, -48, 28),
			RightElbow = Vector3.new(26, 0, 0),
			LeftShoulder = Vector3.new(122, 48, -28),
			LeftElbow = Vector3.new(26, 0, 0),
		}),
	},
	{
		Time = 2.75,
		HoverY = 0,
		LungeZ = 0.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.08, 0),
			Waist = Vector3.new(4, 0, 0),
			RightShoulder = Vector3.new(24, -14, 16),
			LeftShoulder = Vector3.new(24, 14, -16),
		}),
	},
	{
		Time = MEGUMI_EVO_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeMegumiEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(MEGUMI_EVO_KEYFRAMES, elapsed, dur > 0 and dur or MEGUMI_EVO_DURATION, rigScale)
end

local function playMegumiEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_MegumiEvo_ChimeraGarden", MEGUMI_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(DOM_ROYAL_VIOLET, DOM_MAHORAGA_GOLD)

	local oceanDisc: Part? = nil
	local wheelMesh: BasePart? = nil
	local wheelClick1 = false
	local wheelClick2 = false
	local ringTriggered = { false, false, false }
	local ringTimes = { 1.25, 1.55, 1.85 }
	local tendrilsSpawned = false
	local nextPerimSmoke = 0.35

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, _curFloorY: number)
		local targetGround, _ = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 12 * s, 22 * s)

		-- 0.16s: Expand colossal 42-stud Chimera Shadow Garden ink ocean flush on targetGround
		if not oceanDisc and elapsed >= 0.16 then
			oceanDisc = VFXToolkit.MakeSafePart(
				folder,
				"ChimeraShadowOceanBase",
				Enum.PartType.Cylinder,
				Vector3.new(0.08, 4.0 * s, 4.0 * s),
				CFrame.new(targetGround + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				DOM_ABYSSAL_INK,
				Enum.Material.SmoothPlastic,
				0.08
			)
			TweenService:Create(oceanDisc, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.08, 42 * s, 42 * s),
			}):Play()

			VFXToolkit.SpawnDecalPlate(
				folder,
				"ChimeraShadowInkPoolDecal",
				VFXAssets.Textures.Canon_TenShadowsInkPool,
				targetGround + Vector3.new(0, 0.09, 0),
				42 * s,
				DOM_ROYAL_VIOLET,
				0.04,
				3.20,
				0
			)
		end

		if oceanDisc and oceanDisc.Parent and elapsed > 2.65 then
			local fadeU = clamp01((elapsed - 2.65) / 0.85)
			local curDia = math.max(1.0, 42 * s * (1 - fadeU))
			oceanDisc.Size = Vector3.new(0.08, curDia, curDia)
			oceanDisc.Transparency = 0.08 + fadeU * 0.92
		end

		-- Boiling shadow smoke + purple flame rising around 42-stud perimeter
		if elapsed >= 0.35 and elapsed < 2.55 and elapsed >= nextPerimSmoke then
			nextPerimSmoke = elapsed + 0.24
			for pIdx = 1, 3 do
				local ang = math.rad((pIdx - 1) * 120 + elapsed * 75)
				local rimPt = targetGround + Vector3.new(math.cos(ang) * 18 * s, 0.25 * s, math.sin(ang) * 18 * s)
				VFXToolkit.EmitSpriteBurst(folder, rimPt, VFXAssets.Textures.Ptc_DarkWispySmoke, 2, {
					Name = "ChimeraPerimeterSmoke",
					Color = ColorSequence.new(Color3.fromRGB(22, 12, 44), Color3.fromRGB(8, 6, 14)),
					Size = NumberSequence.new(4.0 * s, 9.0 * s),
					Speed = NumberRange.new(3, 10),
					Lifetime = NumberRange.new(0.45, 0.70),
					LightEmission = 0.05,
					Brightness = 1.0,
				})
				VFXToolkit.EmitSpriteBurst(folder, rimPt, VFXAssets.Textures.Ptc_CursedAuraFlame, 2, {
					Name = "ChimeraPerimeterFlame",
					Color = ColorSequence.new(DOM_ROYAL_VIOLET, DOM_ABYSSAL_INK),
					Size = NumberSequence.new(2.6 * s, 6.2 * s),
					Speed = NumberRange.new(6, 14),
					Lifetime = NumberRange.new(0.35, 0.55),
					LightEmission = 0.78,
					Brightness = 3.6,
				})
			end
		end

		-- 0.65s: Sacred Eight-Handled Dharma Wheel cleanly +6.5 studs above Megumi's head (native XY plane laid horizontal via +90 deg X)
		if not wheelMesh and elapsed >= 0.65 then
			local wheelStartCF = CFrame.new(rig.RootPos + Vector3.new(0, 6.5 * s, 0)) * CFrame.Angles(math.rad(90), 0, 0)
			local wm = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_DharmaWheel",
				Vector3.new(6.5 * s, 6.5 * s, 0.75 * s),
				wheelStartCF,
				DOM_MAHORAGA_GOLD,
				Enum.Material.SmoothPlastic,
				0
			)
			session.TrackHighlight(makeSafeHighlight(wm, DOM_MAHORAGA_GOLD, 0.88, DOM_DEEP_BRONZE, 0.06))
			wheelMesh = wm
		end

		if wheelMesh and wheelMesh.Parent then
			local wheelBasePos = rig.RootPos + Vector3.new(0, 6.5 * s, 0)
			local rotAngle = 0
			if elapsed >= 0.85 then
				local u1 = clamp01((elapsed - 0.85) / 0.30)
				rotAngle = math.rad(45) * VFXToolkit.SmootherStep(u1)
			end
			if elapsed >= 2.10 then
				local u2 = clamp01((elapsed - 2.10) / 0.25)
				rotAngle += math.rad(45) * VFXToolkit.SmootherStep(u2)
			end
			wheelMesh.CFrame = CFrame.new(wheelBasePos) * CFrame.Angles(0, rotAngle, 0) * CFrame.Angles(math.rad(90), 0, 0)
			if elapsed > 2.65 then
				local dissolveU = clamp01((elapsed - 2.65) / 0.75)
				wheelMesh.Transparency = dissolveU
			end
		end

		-- First Dharma Wheel Click Pulse (0.88s)
		if not wheelClick1 and elapsed >= 0.88 then
			wheelClick1 = true
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(rig.RootPos + Vector3.new(0, 6.5 * s, 0)) * CFrame.Angles(math.rad(90), 0, 0),
				VFXAssets.Textures.Detail_MegumiEvo_MahoragaWheelHalo,
				11.5 * s,
				11.5 * s,
				{
					Name = "MegumiEvoMahoragaHalo_1",
					Color = DOM_MAHORAGA_GOLD,
					DeepRimColor = DOM_DEEP_BRONZE,
					Brightness = 4.2,
					StartScale = 0.70,
					EndScale = 1.38,
					SpinDegPerSec = 95,
					LifeSec = 0.75,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, rig.RootPos + Vector3.new(0, 6.5 * s, 0), VFXAssets.Textures.Ptc_AnimeImpactFlash, 2, {
				Name = "DharmaWheelChime_1",
				Color = ColorSequence.new(Color3.fromRGB(255, 250, 200), DOM_MAHORAGA_GOLD),
				Size = NumberSequence.new(2.2 * s, 9.5 * s),
				Speed = NumberRange.new(0.2, 0.8),
				Lifetime = NumberRange.new(0.24, 0.34),
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end

		-- 8 twisting 3D shadow-ink Beam_VoidSmoke tendrils curling 26 studs skyward
		if not tendrilsSpawned and elapsed >= 1.18 then
			tendrilsSpawned = true
			for i = 1, 8 do
				local ang = math.rad((i - 1) * 45)
				local bPt = targetGround + Vector3.new(math.cos(ang) * 14 * s, 0.1, math.sin(ang) * 14 * s)
				local tPt = targetGround + Vector3.new(math.cos(ang + 0.5) * 6 * s, 26 * s, math.sin(ang + 0.5) * 6 * s)
				local p0 = VFXToolkit.MakeSafePart(folder, "ShadowTendrilBase_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(bPt), DOM_ROYAL_VIOLET, Enum.Material.SmoothPlastic, 1)
				local p1 = VFXToolkit.MakeSafePart(folder, "ShadowTendrilTop_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(bPt + Vector3.new(0, 1, 0)), DOM_ROYAL_VIOLET, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = p0
				local a1 = Instance.new("Attachment"); a1.Parent = p1
				local bm = Instance.new("Beam")
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = VFXAssets.Textures.Detail_MegumiEvo_ShadowTendrilWhip
				bm.TextureMode = Enum.TextureMode.Wrap
				bm.TextureSpeed = 3.8
				bm.Width0 = 4.0 * s
				bm.Width1 = 1.5 * s
				bm.CurveSize0 = 4.0 * s
				bm.CurveSize1 = -4.0 * s
				bm.Color = ColorSequence.new(DOM_ROYAL_VIOLET, DOM_ABYSSAL_INK)
				bm.Brightness = 3.8
				bm.LightEmission = 0.72
				bm.FaceCamera = true
				bm.Parent = p0
				session.TrackBeam(bm)
				TweenService:Create(p1, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = tPt,
				}):Play()
				Debris:AddItem(p0, 1.85)
				Debris:AddItem(p1, 1.85)
			end
		end

		-- 14 colossal jagged Mesh_CursedSpike shadow-lances in 3 staggered rings (1.25s, 1.55s, 1.85s)
		local countsPerRing = { 5, 5, 4 }
		local radiiPerRing = { 16, 12, 8 }
		for rIdx, rTime in ipairs(ringTimes) do
			if not ringTriggered[rIdx] and elapsed >= rTime then
				ringTriggered[rIdx] = true
				local count = countsPerRing[rIdx]
				local ringR = radiiPerRing[rIdx] * s
				for i = 1, count do
					local ang = math.rad((i - 1) * (360 / count) + rIdx * 24)
					local basePt = targetGround + Vector3.new(math.cos(ang) * ringR, 0, math.sin(ang) * ringR)
					local len = (14 + ((i + rIdx) % 3) * 5) * s
					local aimTarget = targetGround + Vector3.new(0, 5.0 * s, 0)
					local startCF = CFrame.lookAt(basePt - Vector3.new(0, len * 0.45, 0), aimTarget) * CFrame.Angles(math.rad(-90), 0, 0)
					local upCF = CFrame.lookAt(basePt + safeUnit(aimTarget - basePt, Vector3.yAxis) * (len * 0.42), aimTarget) * CFrame.Angles(math.rad(-90), 0, 0)
					local spike = VFXToolkit.SpawnVFXMesh(
						folder,
						"Mesh_CursedSpike",
						Vector3.new(2.0 * s, len, 2.0 * s),
						startCF,
						Color3.fromRGB(16, 10, 24),
						Enum.Material.SmoothPlastic,
						0,
						0.22,
						{ CFrame = upCF }
					)
					session.TrackHighlight(makeSafeHighlight(spike, DOM_ROYAL_VIOLET, 0.88, DOM_ROYAL_VIOLET, 0.06))
					task.delay(0.85, function()
						if spike.Parent then
							TweenService:Create(spike, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
								CFrame = startCF,
								Transparency = 1,
							}):Play()
						end
					end)
					Debris:AddItem(spike, 1.35)
				end
			end
		end

		-- 2.15s: Second Dharma Wheel Click -> Golden-Violet Adaptation Detonation
		if not wheelClick2 and elapsed >= 2.15 then
			wheelClick2 = true
			local wheelPos = rig.RootPos + Vector3.new(0, 6.5 * s, 0)
			VFXToolkit.EmitSpriteBurst(folder, wheelPos, VFXAssets.Textures.Ptc_AnimeImpactFlash, 2, {
				Name = "DharmaWheelChime_2",
				Color = ColorSequence.new(Color3.fromRGB(255, 250, 200), DOM_MAHORAGA_GOLD),
				Size = NumberSequence.new(3.0 * s, 12.0 * s),
				Speed = NumberRange.new(0.2, 0.8),
				Lifetime = NumberRange.new(0.28, 0.38),
				LightEmission = 0.80,
				Brightness = 4.0,
			})
			spawnDualContrastBurst(
				folder,
				targetGround + Vector3.new(0, 3.0 * s, 0),
				Vector3.yAxis,
				VFXAssets.Textures.Canon_MegumiNueClawBolt,
				"ChimeraAdaptationBurst",
				DOM_MAHORAGA_GOLD,
				DOM_ROYAL_VIOLET,
				DOM_ABYSSAL_INK,
				6.0 * s,
				24.0 * s,
				0.58,
				200
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.0 * s, 0), DOM_MAHORAGA_GOLD, 2.2 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 16 * s, 0)),
				VFXAssets.Textures.Detail_MegumiEvo_GardenSpinePillar,
				28 * s,
				32 * s,
				{
					Name = "MegumiEvoGardenSpinePillarCard",
					Color = DOM_ROYAL_VIOLET,
					DeepRimColor = DOM_MAHORAGA_GOLD,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.65,
					EndScale = 1.25,
					LifeSec = 1.25,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 18 * s,
				PrimaryColor = DOM_ROYAL_VIOLET,
				SecondaryColor = DOM_MAHORAGA_GOLD,
				LifeSec = 1.25,
				RockCount = 10,
				LightningCount = 8,
				PlumeHeight = 32 * s,
			})
		end
	end)
end

-- ============================================================================
-- Exported JJK Wave 1C Skill Specs (Auto-loaded by UnitSkillVFXEngine)
-- ============================================================================
local JJK_Wave1C: { SkillModuleSpec } = {
	{
		UnitId = "JJK_Nanami",
		Duration = NANAMI_DURATION,
		ComputePose = computeNanamiPose,
		PlayVFX = playNanamiVFX,
	},
	{
		UnitId = "JJK_Megumi",
		Duration = MEGUMI_DURATION,
		ComputePose = computeMegumiPose,
		PlayVFX = playMegumiVFX,
	},
	{
		UnitId = "JJK_Megumi_Evo",
		Duration = MEGUMI_EVO_DURATION,
		ComputePose = computeMegumiEvoPose,
		PlayVFX = playMegumiEvoVFX,
	},
}

return JJK_Wave1C
