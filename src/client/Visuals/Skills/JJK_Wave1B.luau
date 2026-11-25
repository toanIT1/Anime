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

local NOBARA_DURATION = 2.70
local NOBARA_EVO_DURATION = 3.20
local INUMAKI_DURATION = 3.00

-- 3-Tier Vivid Daylight Palettes
local NOBARA_DEEP_PLUM = Color3.fromRGB(115, 8, 52)
local NOBARA_VIVID_MAGENTA = Color3.fromRGB(245, 32, 130)
local NOBARA_CYAN_CORE = Color3.fromRGB(175, 245, 255)

local RES_DEEP_BLOOD = Color3.fromRGB(92, 6, 36)
local RES_VIVID_ROSE = Color3.fromRGB(245, 22, 85)
local RES_HOT_CORE = Color3.fromRGB(255, 210, 235)

local INU_DEEP_INDIGO = Color3.fromRGB(48, 12, 125)
local INU_VIVID_VIOLET = Color3.fromRGB(165, 55, 255)
local INU_LAVENDER_CORE = Color3.fromRGB(235, 215, 255)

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

	function session.TrackInstance(inst: Instance): Instance
		table.insert(extraCleanup, inst)
		return inst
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
			a1.Position = off + Vector3.new(0, 7.2 * scaleUnit, 0)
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
		Brightness = 3.8,
		RotSpeed = NumberRange.new(-rSpd, rSpd),
		AnchorCFrame = orientCF,
		EmissionDirection = Enum.NormalId.Front,
	})
end

-- ============================================================================
-- UNIT 1: JJK_Nobara — Nobara Kugisaki (Straw Doll Technique: Hairpin | 2.70s)
-- ============================================================================
local NOBARA_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.45s: Nail Toss & Hammer Ready (left hand tosses upward, right draws hammer back)
	{
		Time = 0.34,
		HoverY = 0,
		LungeZ = 0.3,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.12, 0),
			Waist = Vector3.new(-6, 18, 0),
			Neck = Vector3.new(-6, -14, 0),
			LeftShoulder = Vector3.new(108, -12, -16),
			LeftElbow = Vector3.new(38, 0, 0),
			LeftWrist = Vector3.new(18, 0, 0),
			RightShoulder = Vector3.new(42, -52, 24),
			RightElbow = Vector3.new(84, 0, 0),
			LeftHip = Vector3.new(16, 4, -5),
			LeftKnee = Vector3.new(-24, 0, 0),
			RightHip = Vector3.new(-14, -6, 6),
			RightKnee = Vector3.new(-20, 0, 0),
		}),
	},
	-- Beat 1 Swing (0.55s)
	{
		Time = 0.55,
		HoverY = 0,
		LungeZ = 0.9,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.16, 0),
			Waist = Vector3.new(-12, -26, 0),
			Neck = Vector3.new(10, 22, 0),
			RightShoulder = Vector3.new(76, 36, -12),
			RightElbow = Vector3.new(22, 0, 0),
			RightWrist = Vector3.new(-28, 0, 0),
			LeftShoulder = Vector3.new(64, 14, -18),
			LeftElbow = Vector3.new(46, 0, 0),
			LeftHip = Vector3.new(24, 6, -6),
			LeftKnee = Vector3.new(-30, 0, 0),
			RightHip = Vector3.new(-18, -6, 6),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
	},
	-- Beat 2 Windup -> Swing (0.80s)
	{
		Time = 0.68,
		HoverY = 0,
		LungeZ = 1.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(-6, 32, 0),
			Neck = Vector3.new(8, -26, 0),
			RightShoulder = Vector3.new(98, -48, 22),
			RightElbow = Vector3.new(74, 0, 0),
			LeftShoulder = Vector3.new(48, 8, -16),
			LeftElbow = Vector3.new(52, 0, 0),
		}),
	},
	{
		Time = 0.80,
		HoverY = 0,
		LungeZ = 1.3,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Waist = Vector3.new(-14, -30, 0),
			Neck = Vector3.new(12, 26, 0),
			RightShoulder = Vector3.new(78, 42, -16),
			RightElbow = Vector3.new(18, 0, 0),
			RightWrist = Vector3.new(-30, 0, 0),
			LeftShoulder = Vector3.new(58, 12, -18),
			LeftElbow = Vector3.new(44, 0, 0),
		}),
	},
	-- Beat 3 Windup -> Swing (1.05s)
	{
		Time = 0.93,
		HoverY = 0,
		LungeZ = 1.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(-6, 36, 0),
			Neck = Vector3.new(8, -28, 0),
			RightShoulder = Vector3.new(104, -52, 24),
			RightElbow = Vector3.new(68, 0, 0),
			LeftShoulder = Vector3.new(46, 10, -16),
			LeftElbow = Vector3.new(48, 0, 0),
		}),
	},
	{
		Time = 1.06,
		HoverY = 0,
		LungeZ = 1.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Waist = Vector3.new(-14, -28, 0),
			Neck = Vector3.new(10, 24, 0),
			RightShoulder = Vector3.new(82, 38, -14),
			RightElbow = Vector3.new(16, 0, 0),
			RightWrist = Vector3.new(-32, 0, 0),
			LeftShoulder = Vector3.new(52, 10, -18),
			LeftElbow = Vector3.new(46, 0, 0),
		}),
	},
	-- 1.25-1.65s: "Hairpin!" Iconic Left-Hand Eye-Level Finger Snap
	{
		Time = 1.48,
		HoverY = 0,
		LungeZ = 1.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(6, -12, 0),
			Neck = Vector3.new(-6, 10, 6),
			LeftShoulder = Vector3.new(88, 18, -12),
			LeftElbow = Vector3.new(82, 0, 0),
			LeftWrist = Vector3.new(12, 18, 0),
			RightShoulder = Vector3.new(22, -16, 22),
			RightElbow = Vector3.new(44, 0, 0),
		}),
	},
	{
		Time = 1.78,
		HoverY = 0,
		LungeZ = 1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.08, 0),
			Waist = Vector3.new(10, -16, 0),
			Neck = Vector3.new(-8, 12, 6),
			LeftShoulder = Vector3.new(104, 22, -16),
			LeftElbow = Vector3.new(68, 0, 0),
			LeftWrist = Vector3.new(22, 22, 0),
			RightShoulder = Vector3.new(16, -12, 20),
			RightElbow = Vector3.new(38, 0, 0),
		}),
	},
	{
		Time = 2.35,
		HoverY = 0,
		LungeZ = 0.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.04, 0),
			Waist = Vector3.new(4, -6, 0),
			RightShoulder = Vector3.new(18, -8, 16),
			RightElbow = Vector3.new(26, 0, 0),
			LeftShoulder = Vector3.new(24, 6, -12),
			LeftElbow = Vector3.new(26, 0, 0),
		}),
	},
	{
		Time = NOBARA_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeNobaraPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(NOBARA_KEYFRAMES, elapsed, dur > 0 and dur or NOBARA_DURATION, rigScale)
end

local function buildHammerProp(session: any, color: Color3, highlightCol: Color3, scaleUnit: number)
	local folder = session.Folder
	local handle = VFXToolkit.MakeSafePart(
		folder,
		"NobaraHammerHandle",
		Enum.PartType.Cylinder,
		Vector3.new(2.2 * scaleUnit, 0.24 * scaleUnit, 0.24 * scaleUnit),
		CFrame.new(),
		Color3.fromRGB(34, 26, 36),
		Enum.Material.SmoothPlastic,
		0
	)
	local head = VFXToolkit.MakeSafePart(
		folder,
		"NobaraHammerHead",
		Enum.PartType.Block,
		Vector3.new(0.75 * scaleUnit, 0.65 * scaleUnit, 1.45 * scaleUnit),
		CFrame.new(),
		color,
		Enum.Material.SmoothPlastic,
		0
	)
	session.TrackHighlight(makeSafeHighlight(head, highlightCol, 0.88, highlightCol, 0.10))

	local function update(handCF: CFrame)
		local gripCF = handCF * CFrame.new(0, -0.15 * scaleUnit, -0.55 * scaleUnit) * CFrame.Angles(math.rad(75), 0, 0)
		handle.CFrame = gripCF * CFrame.Angles(0, 0, math.rad(90))
		head.CFrame = gripCF * CFrame.new(0, 1.0 * scaleUnit, 0)
	end

	local function fadeOut()
		for _, p in ipairs({ handle, head }) do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 1,
				}):Play()
			end
		end
	end

	return {
		Handle = handle,
		Head = head,
		Update = update,
		FadeOut = fadeOut,
	}
end

local function playNobaraVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Nobara_Hairpin", NOBARA_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(NOBARA_VIVID_MAGENTA, NOBARA_DEEP_PLUM)

	local hammer = buildHammerProp(session, Color3.fromRGB(28, 22, 32), NOBARA_VIVID_MAGENTA, s)
	local floatingNails: { BasePart } = {}
	local embeddedNails: { { Part: BasePart, Ring: BasePart, Pos: Vector3 } } = {}

	local initTarget, _ = resolveTargetGround(ctx, session.InitRig.RootPos, session.InitRig.FlatFwd, session.InitFloorY, 10 * s, 18 * s)
	local nailOffsets: { Vector3 } = {}
	for i = 1, 6 do
		local ang = math.rad((i - 1) * 60 + 15)
		local nPos = initTarget + Vector3.new(math.cos(ang) * 4.5 * s, 0, math.sin(ang) * 4.5 * s)
		local fy = resolveGroundGuarded(ctx, nPos, session.InitFloorY)
		nailOffsets[i] = Vector3.new(nPos.X, fy, nPos.Z)
	end

	local spawnedToss = false
	local beatDone = { false, false, false }
	local beatTimes = { 0.55, 0.80, 1.05 }
	local snapped = false
	local detonated = false
	local fadedHammer = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, _curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		local lHandCF = samplePartCF(ctx, "LeftHand", rig, s)
		if elapsed < 2.35 then
			hammer.Update(rHandCF)
		elseif not fadedHammer then
			fadedHammer = true
			hammer.FadeOut()
		end

		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 10 * s, 18 * s)
		local chestForward = rig.RootPos + aimDir * (2.2 * s) + Vector3.new(0, 0.8 * s, 0)

		-- 0.10s: Toss 6 floating Mesh_CursedSpike nails in front of Nobara
		if not spawnedToss and elapsed >= 0.10 then
			spawnedToss = true
			for i = 1, 6 do
				local arcOff = rig.FlatRight * ((i - 3.5) * 0.55 * s) + Vector3.new(0, (1.4 - math.abs(i - 3.5) * 0.25) * s, 0)
				local startNailCF = CFrame.new(lHandCF.Position + aimDir * (0.6 * s))
				local hoverCF = CFrame.lookAt(chestForward + arcOff, targetGround + Vector3.new(0, 2.5 * s, 0)) * CFrame.Angles(math.rad(90), 0, 0)
				local nail = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_CursedSpike",
					Vector3.new(0.24 * s, 1.15 * s, 0.24 * s),
					startNailCF,
					Color3.fromRGB(22, 16, 26),
					Enum.Material.SmoothPlastic,
					0
				)
				session.TrackHighlight(makeSafeHighlight(nail, NOBARA_VIVID_MAGENTA, 0.88, NOBARA_VIVID_MAGENTA, 0.08))
				TweenService:Create(nail, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					CFrame = hoverCF,
				}):Play()
				floatingNails[i] = nail
			end
		end

		-- Gentle hover shimmer on un-fired nails
		for i = 1, 6 do
			local fn = floatingNails[i]
			if fn and fn.Parent and elapsed > 0.36 and elapsed < 1.05 then
				fn.Position += Vector3.new(0, math.sin(elapsed * 14 + i) * 0.008 * s, 0)
			end
		end

		-- 0.55s, 0.80s, 1.05s: 3-Beat Hammer Volley firing 2 nails per beat
		for bIdx, bTime in ipairs(beatTimes) do
			if not beatDone[bIdx] and elapsed >= bTime then
				beatDone[bIdx] = true
				local hammerHitPos = rHandCF.Position + aimDir * (1.2 * s)
				VFXToolkit.SpawnSakugaHitFlash(folder, hammerHitPos, NOBARA_VIVID_MAGENTA, 0.85 * s)
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(hammerHitPos + aimDir * (1.2 * s), targetGround),
					VFXAssets.Textures.Detail_Nobara_CursedIronNails,
					7.5 * s,
					7.5 * s,
					{
						Name = "NobaraCursedIronNails_" .. tostring(bIdx),
						Color = NOBARA_CYAN_CORE,
						DeepRimColor = NOBARA_VIVID_MAGENTA,
						CrossPlanes = true,
						Brightness = 4.2,
						StartScale = 0.65,
						EndScale = 1.25,
						TravelOffset = (targetGround - hammerHitPos) * 0.65,
						LifeSec = 0.42,
						StartTransparency = 0.04,
					}
				)
				for pairIdx = 0, 1 do
					local nailIdx = (bIdx - 1) * 2 + 1 + pairIdx
					local fn = floatingNails[nailIdx]
					if fn and fn.Parent then
						fn:Destroy()
					end
					local endGround = nailOffsets[nailIdx] or targetGround
					local embedTip = endGround + Vector3.new(0, 0.45 * s, 0)
					local flightDir = safeUnit(embedTip - hammerHitPos, aimDir)
					local launchCF = CFrame.lookAt(hammerHitPos, embedTip) * CFrame.Angles(math.rad(-90), 0, 0)
					local finalCF = CFrame.lookAt(embedTip, targetGround + Vector3.new(0, 2.4 * s, 0)) * CFrame.Angles(math.rad(28), 0, 0)

					local projNail = VFXToolkit.SpawnVFXMesh(
						folder,
						"Mesh_CursedSpike",
						Vector3.new(0.28 * s, 1.55 * s, 0.28 * s),
						launchCF,
						Color3.fromRGB(22, 16, 26),
						Enum.Material.SmoothPlastic,
						0
					)
					session.TrackHighlight(makeSafeHighlight(projNail, NOBARA_VIVID_MAGENTA, 0.88, NOBARA_CYAN_CORE, 0.08))

					-- Beam_SlashRibbon trail during projectile flight
					local trailPart = VFXToolkit.MakeSafePart(
						folder,
						"NailRibbon_" .. tostring(nailIdx),
						Enum.PartType.Block,
						Vector3.new(0.1, 0.1, 0.1),
						CFrame.new(hammerHitPos),
						NOBARA_VIVID_MAGENTA,
						Enum.Material.SmoothPlastic,
						1
					)
					local ta0 = Instance.new("Attachment")
					ta0.Position = Vector3.new(0, 0.35 * s, 0)
					ta0.Parent = projNail
					local ta1 = Instance.new("Attachment")
					ta1.Parent = trailPart
					local bm = Instance.new("Beam")
					bm.Attachment0 = ta0
					bm.Attachment1 = ta1
					bm.Texture = VFXAssets.Textures.Beam_SlashRibbon
					bm.TextureMode = Enum.TextureMode.Stretch
					bm.Width0 = 0.85 * s
					bm.Width1 = 0.15 * s
					bm.Color = ColorSequence.new(NOBARA_CYAN_CORE, NOBARA_VIVID_MAGENTA)
					bm.Brightness = 3.8
					bm.LightEmission = 0.80
					bm.LightInfluence = 0
					bm.FaceCamera = true
					bm.Parent = trailPart
					session.TrackBeam(bm)
					Debris:AddItem(trailPart, 0.35)

					TweenService:Create(projNail, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = finalCF,
					}):Play()

					local ring = VFXToolkit.SpawnVFXMesh(
						folder,
						"Mesh_ShockRing",
						Vector3.new(1.4 * s, 0.16 * s, 1.4 * s),
						CFrame.new(endGround + Vector3.new(0, 0.08, 0)),
						NOBARA_VIVID_MAGENTA,
						Enum.Material.Neon,
						0.12
					)
					embeddedNails[nailIdx] = { Part = projNail, Ring = ring, Pos = endGround }

					task.delay(0.16, function()
						if folder.Parent then
							VFXToolkit.EmitSpriteBurst(folder, endGround + Vector3.new(0, 0.15, 0), VFXAssets.Textures.Ptc_WindPressureRing, 1, {
								Name = "NailImpactRing_" .. tostring(nailIdx),
								Color = ColorSequence.new(NOBARA_CYAN_CORE, NOBARA_VIVID_MAGENTA),
								Size = NumberSequence.new(1.2 * s, 4.2 * s),
								Speed = NumberRange.new(0.2, 0.6),
								Lifetime = NumberRange.new(0.22, 0.30),
								LightEmission = 0.78,
								Brightness = 3.5,
							})
							VFXToolkit.EmitSpriteBurst(folder, embedTip, VFXAssets.Textures.Ptc_SparkStreak, 6, {
								Name = "NailImpactSparks_" .. tostring(nailIdx),
								Color = ColorSequence.new(NOBARA_CYAN_CORE, NOBARA_VIVID_MAGENTA),
								Size = NumberSequence.new(0.35 * s, 0),
								Speed = NumberRange.new(14, 28),
								Lifetime = NumberRange.new(0.14, 0.24),
								Orientation = Enum.ParticleOrientation.VelocityParallel,
								LightEmission = 0.80,
								Brightness = 3.6,
							})
						end
					end)
				end
			end
		end

		-- 1.52s: "Hairpin!" Finger Snap flash at raised left fingertips
		if not snapped and elapsed >= 1.52 then
			snapped = true
			local snapPos = lHandCF.Position + aimDir * (0.45 * s) + Vector3.new(0, 0.15 * s, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(snapPos, snapPos + aimDir),
				VFXAssets.Textures.Detail_Nobara_FingerSnapSpark,
				7.0 * s,
				7.0 * s,
				{
					Name = "NobaraFingerSnapSparkCard",
					Color = NOBARA_CYAN_CORE,
					DeepRimColor = NOBARA_VIVID_MAGENTA,
					Brightness = 4.4,
					StartScale = 0.60,
					EndScale = 1.38,
					SpinDegPerSec = 90,
					LifeSec = 0.48,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, snapPos, VFXAssets.Textures.Ptc_MuzzleFlareSpikes, 2, {
				Name = "HairpinSnapFlash",
				Color = ColorSequence.new(NOBARA_CYAN_CORE, NOBARA_VIVID_MAGENTA),
				Size = NumberSequence.new(0.6 * s, 3.8 * s),
				Speed = NumberRange.new(0.2, 0.8),
				Lifetime = NumberRange.new(0.18, 0.24),
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end

		-- 1.66s: 6-Point Thorny Rose Cursed Detonation
		if not detonated and elapsed >= 1.66 then
			detonated = true
			local hitChest = targetGround + Vector3.new(0, 3.0 * s, 0)
			for i, rec in ipairs(embeddedNails) do
				local startN = rec.Pos + Vector3.new(0, 0.2 * s, 0)
				local spikeDir = safeUnit(hitChest - startN, Vector3.yAxis)
				local midPt = startN + spikeDir * (5.5 * s)
				local spikeCF = CFrame.lookAt(midPt, hitChest) * CFrame.Angles(math.rad(-90), 0, 0)
				local lance = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_CursedSpike",
					Vector3.new(0.55 * s, 0.4 * s, 0.55 * s),
					CFrame.lookAt(startN, hitChest) * CFrame.Angles(math.rad(-90), 0, 0),
					Color3.fromRGB(24, 8, 20),
					Enum.Material.SmoothPlastic,
					0,
					0.16,
					{
						CFrame = spikeCF,
						Size = Vector3.new(1.35 * s, 14.0 * s, 1.35 * s),
					}
				)
				session.TrackHighlight(makeSafeHighlight(lance, NOBARA_VIVID_MAGENTA, 0.88, NOBARA_CYAN_CORE, 0.06))
				Debris:AddItem(lance, 0.85)
				if rec.Part.Parent then rec.Part:Destroy() end
				if rec.Ring.Parent then rec.Ring:Destroy() end
			end

			spawnDualContrastBurst(
				folder,
				hitChest,
				Vector3.yAxis,
				VFXAssets.Textures.Canon_NobaraRoseThorns,
				"NobaraHairpinRose",
				NOBARA_CYAN_CORE,
				NOBARA_VIVID_MAGENTA,
				NOBARA_DEEP_PLUM,
				4.5 * s,
				22.0 * s,
				0.58,
				180
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, hitChest, NOBARA_VIVID_MAGENTA, 1.75 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 10 * s, 0)),
				VFXAssets.Textures.Detail_Nobara_HairpinSpikeEruption,
				24 * s,
				22 * s,
				{
					Name = "NobaraHairpinSpikeEruptionCard",
					Color = NOBARA_VIVID_MAGENTA,
					DeepRimColor = NOBARA_DEEP_PLUM,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.68,
					EndScale = 1.34,
					LifeSec = 0.95,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 11 * s,
				PrimaryColor = NOBARA_VIVID_MAGENTA,
				SecondaryColor = NOBARA_CYAN_CORE,
				LifeSec = 1.10,
				RockCount = 7,
				LightningCount = 5,
				PlumeHeight = 18 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 2: JJK_Nobara_Evo — Straw Doll: Soul Resonance (3.20s)
-- ============================================================================
local NOBARA_EVO_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.95s: Hold Straw Doll cleanly ahead + high-voltage overhead hammer raise
	{
		Time = 0.45,
		HoverY = 0,
		LungeZ = 0.3,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(8, 22, 0),
			Neck = Vector3.new(-8, -18, 0),
			LeftShoulder = Vector3.new(82, 16, -10),
			LeftElbow = Vector3.new(54, 0, 0),
			RightShoulder = Vector3.new(152, -26, 22),
			RightElbow = Vector3.new(58, 0, 0),
			LeftHip = Vector3.new(20, 6, -6),
			LeftKnee = Vector3.new(-28, 0, 0),
			RightHip = Vector3.new(-16, -6, 6),
			RightKnee = Vector3.new(-24, 0, 0),
		}),
	},
	{
		Time = 0.92,
		HoverY = 0.25,
		LungeZ = 0.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(16, 28, 0),
			Neck = Vector3.new(-14, -22, 0),
			LeftShoulder = Vector3.new(86, 18, -10),
			LeftElbow = Vector3.new(58, 0, 0),
			RightShoulder = Vector3.new(166, -24, 18),
			RightElbow = Vector3.new(44, 0, 0),
			LeftHip = Vector3.new(22, 6, -6),
			LeftKnee = Vector3.new(-30, 0, 0),
			RightHip = Vector3.new(-16, -6, 6),
			RightKnee = Vector3.new(-26, 0, 0),
		}),
	},
	-- 1.18s: VIOLENT RESONANCE HAMMER SLAM DOWNWARD
	{
		Time = 1.18,
		HoverY = 0,
		LungeZ = 2.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.38, 0),
			Root = Vector3.new(-14, 0, 0),
			Waist = Vector3.new(-24, -18, 0),
			Neck = Vector3.new(18, 16, 0),
			LeftShoulder = Vector3.new(74, 22, -8),
			LeftElbow = Vector3.new(62, 0, 0),
			RightShoulder = Vector3.new(58, 26, -12),
			RightElbow = Vector3.new(24, 0, 0),
			RightWrist = Vector3.new(-36, 0, 0),
			LeftHip = Vector3.new(38, 8, -8),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightHip = Vector3.new(-28, -8, 8),
			RightKnee = Vector3.new(-34, 0, 0),
		}),
	},
	-- Hold drive through 1.48s then dramatic point-hold at 1.95s
	{
		Time = 1.52,
		HoverY = 0,
		LungeZ = 1.9,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.32, 0),
			Root = Vector3.new(-10, 0, 0),
			Waist = Vector3.new(-18, -14, 0),
			Neck = Vector3.new(14, 12, 0),
			LeftShoulder = Vector3.new(76, 18, -10),
			LeftElbow = Vector3.new(54, 0, 0),
			RightShoulder = Vector3.new(64, 20, -10),
			RightElbow = Vector3.new(26, 0, 0),
		}),
	},
	{
		Time = 2.05,
		HoverY = 0,
		LungeZ = 1.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(4, -16, 0),
			Neck = Vector3.new(-4, 14, 0),
			RightShoulder = Vector3.new(52, -22, 24),
			RightElbow = Vector3.new(72, 0, 0),
			LeftShoulder = Vector3.new(34, 12, -14),
			LeftElbow = Vector3.new(42, 0, 0),
		}),
	},
	{
		Time = 2.60,
		HoverY = 0,
		LungeZ = 0.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(2, -6, 0),
			RightShoulder = Vector3.new(26, -12, 18),
			RightElbow = Vector3.new(46, 0, 0),
		}),
	},
	{
		Time = NOBARA_EVO_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeNobaraEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(NOBARA_EVO_KEYFRAMES, elapsed, dur > 0 and dur or NOBARA_EVO_DURATION, rigScale)
end

local function buildStrawDollProxy(session: any, initPos: Vector3, scaleUnit: number)
	local folder = session.Folder
	-- Sculpted AI Mesh_StrawDoll (1.474 : 2.546 : 0.800 upright +Y, keeps textured woven look + rose rim Highlight)
	local dollMesh = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_StrawDoll",
		Vector3.new(1.15 * scaleUnit, 1.98 * scaleUnit, 0.62 * scaleUnit),
		CFrame.new(initPos),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		0
	)
	dollMesh.Name = "ResonanceSculptedStrawDoll"
	session.TrackHighlight(makeSafeHighlight(dollMesh, RES_VIVID_ROSE, 0.88, RES_HOT_CORE, 0.06))

	local sigilPlate = VFXToolkit.MakeSafePart(
		folder,
		"ResonanceDollReticle",
		Enum.PartType.Block,
		Vector3.new(3.2 * scaleUnit, 3.2 * scaleUnit, 0.04),
		CFrame.new(initPos),
		RES_VIVID_ROSE,
		Enum.Material.SmoothPlastic,
		1
	)
	for _, faceId in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(512, 512)
		sg.LightInfluence = 0
		sg.Brightness = 4.0
		sg.AlwaysOnTop = false
		sg.Parent = sigilPlate
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = VFXAssets.Textures.Detail_NobaraEvo_StrawDollSigil
		img.ImageColor3 = RES_VIVID_ROSE
		img.ImageTransparency = 0.04
		img.Parent = sg
	end

	local function update(cf: CFrame, tNow: number)
		local bob = cf * CFrame.Angles(0, tNow * 1.4, math.sin(tNow * 5) * 0.08)
		if dollMesh.Parent then
			dollMesh.CFrame = bob
		end
		if sigilPlate.Parent then
			sigilPlate.CFrame = cf * CFrame.new(0, 0, -0.45 * scaleUnit) * CFrame.Angles(0, 0, tNow * 2.6)
		end
	end

	local function shatter()
		for _, p in ipairs({ dollMesh, sigilPlate }) do
			if p.Parent then
				p:Destroy()
			end
		end
	end

	return {
		Update = update,
		Shatter = shatter,
	}
end

local function playNobaraEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_NobaraEvo_Resonance", NOBARA_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(RES_VIVID_ROSE, RES_DEEP_BLOOD)

	local hammer = buildHammerProp(session, Color3.fromRGB(32, 10, 22), RES_VIVID_ROSE, s * 1.15)
	local doll = buildStrawDollProxy(session, session.InitRig.RootPos + session.InitRig.FlatFwd * (1.8 * s), s)
	local auraAnchor = createDualLayerVerticalAura(
		session,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY, session.InitRig.RootPos.Z),
		s,
		RES_DEEP_BLOOD,
		RES_VIVID_ROSE,
		2.8,
		1.9,
		"NobaraResAura"
	)

	VFXToolkit.SpawnDecalPlate(
		folder,
		"NobaraResChargeCrack",
		VFXAssets.Textures.Ground_CraterCrack,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY + 0.04, session.InitRig.RootPos.Z),
		12 * s,
		Color3.new(1, 1, 1),
		0.10,
		1.55,
		0
	)

	local nextChargeArc = 0.12
	local droveNail = false
	local spikedTarget = false
	local detonated = false
	local fadedHammer = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		if elapsed < 2.60 then
			hammer.Update(rHandCF)
		elseif not fadedHammer then
			fadedHammer = true
			hammer.FadeOut()
		end
		if auraAnchor.Parent then
			auraAnchor.CFrame = CFrame.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
		end

		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 11 * s, 20 * s)
		local dollPos = rig.RootPos + aimDir * (1.65 * s) + Vector3.new(0, 0.35 * s, 0)
		if elapsed < 1.38 then
			doll.Update(CFrame.lookAt(dollPos, targetGround + Vector3.new(0, 2.5 * s, 0)), elapsed)
		end

		-- High-voltage crimson lightning crackling around hammer overhead
		if elapsed < 1.15 and elapsed >= nextChargeArc then
			nextChargeArc = elapsed + 0.14
			local hTop = hammer.Head.Position
			VFXToolkit.SpawnLightningArcs(folder, hTop, hTop + Vector3.new((math.random() - 0.5) * 4 * s, (math.random() - 0.5) * 4 * s, (math.random() - 0.5) * 4 * s), {
				ArcCount = 2,
				Color = RES_VIVID_ROSE,
				CoreColor = RES_HOT_CORE,
				Width = 0.75 * s,
				Jitter = 1.1 * s,
				LifeSec = 0.14,
				IsBlackCore = true,
			})
		end

		-- 1.18s: Hammer slams nail through Straw Doll -> blazing ground soul-tether racing to targetGround!
		if not droveNail and elapsed >= 1.18 then
			droveNail = true
			VFXToolkit.SpawnSakugaHitFlash(folder, dollPos, RES_VIVID_ROSE, 1.5 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(dollPos, dollPos + aimDir),
				VFXAssets.Textures.Detail_NobaraEvo_StrawDollSigil,
				9.0 * s,
				9.0 * s,
				{
					Name = "NobaraEvoStrawDollSigilCard",
					Color = RES_HOT_CORE,
					DeepRimColor = RES_VIVID_ROSE,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.60,
					EndScale = 1.32,
					SpinDegPerSec = 90,
					LifeSec = 0.65,
					StartTransparency = 0.04,
				}
			)
			local nailInDoll = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_CursedSpike",
				Vector3.new(0.45 * s, 2.4 * s, 0.45 * s),
				CFrame.lookAt(dollPos + aimDir * (0.4 * s), dollPos - aimDir * (2 * s)) * CFrame.Angles(math.rad(-90), 0, 0),
				Color3.fromRGB(20, 6, 16),
				Enum.Material.SmoothPlastic,
				0
			)
			session.TrackHighlight(makeSafeHighlight(nailInDoll, RES_VIVID_ROSE, 0.88, RES_HOT_CORE, 0.06))
			Debris:AddItem(nailInDoll, 0.25)

			-- Soul tether racing along the ground (floorY + 0.15) into targetGround
			local tetherStart = Vector3.new(rig.RootPos.X, curFloorY + 0.15, rig.RootPos.Z)
			local tetherEnd = targetGround + Vector3.new(0, 0.18, 0)
			local p0 = VFXToolkit.MakeSafePart(folder, "SoulTetherHead", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(tetherStart), RES_VIVID_ROSE, Enum.Material.SmoothPlastic, 1)
			local p1 = VFXToolkit.MakeSafePart(folder, "SoulTetherTip", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(tetherStart + aimDir * 0.5), RES_VIVID_ROSE, Enum.Material.SmoothPlastic, 1)
			local a0 = Instance.new("Attachment"); a0.Parent = p0
			local a1 = Instance.new("Attachment"); a1.Parent = p1

			local deepBm = Instance.new("Beam")
			deepBm.Attachment0 = a0
			deepBm.Attachment1 = a1
			deepBm.Texture = VFXAssets.Textures.Beam_LightningJagged
			deepBm.Width0 = 3.2 * s
			deepBm.Width1 = 2.6 * s
			deepBm.Color = ColorSequence.new(RES_DEEP_BLOOD)
			deepBm.Brightness = 2.6
			deepBm.LightEmission = 0.26
			deepBm.FaceCamera = true
			deepBm.Parent = p0
			session.TrackBeam(deepBm)

			local brightBm = Instance.new("Beam")
			brightBm.Attachment0 = a0
			brightBm.Attachment1 = a1
			brightBm.Texture = VFXAssets.Textures.Detail_NobaraEvo_SoulLinkVeinBeam
			brightBm.TextureSpeed = 6.0
			brightBm.Width0 = 3.2 * s
			brightBm.Width1 = 2.4 * s
			brightBm.Color = ColorSequence.new(RES_HOT_CORE, RES_VIVID_ROSE)
			brightBm.Brightness = 4.2
			brightBm.LightEmission = 0.80
			brightBm.FaceCamera = true
			brightBm.Parent = p0
			session.TrackBeam(brightBm)

			TweenService:Create(p1, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = tetherEnd,
			}):Play()
			Debris:AddItem(p0, 0.95)
			Debris:AddItem(p1, 0.95)
		end

		-- 1.38s: Resonance Heart Lock + 10-spike 3D Cursed Thorn-Flower Crown + Giant Rose
		if not spikedTarget and elapsed >= 1.38 then
			spikedTarget = true
			doll.Shatter()
			local targetChest = targetGround + Vector3.new(0, 2.8 * s, 0)

			VFXToolkit.SpawnDecalPlate(
				folder,
				"NobaraResHeartGround",
				VFXAssets.Textures.Canon_NobaraResonanceHeart,
				targetGround + Vector3.new(0, 0.05, 0),
				24 * s,
				RES_VIVID_ROSE,
				0.06,
				1.35,
				25
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"NobaraResHeartFissure",
				VFXAssets.Textures.Ground_EnergyFissureGlow,
				targetGround + Vector3.new(0, 0.07, 0),
				22 * s,
				RES_VIVID_ROSE,
				0.08,
				1.25,
				-15
			)

			-- 10-spike 3D outward thorn crown in 2 tiers
			for idx = 1, 10 do
				local ang = math.rad((idx - 1) * 36)
				local pitch = if idx <= 5 then 34 else 62
				local outDir = Vector3.new(math.cos(ang), math.sin(math.rad(pitch)), math.sin(ang)).Unit
				local len = (if idx <= 5 then 15 else 11.5) * s
				local startCF = CFrame.lookAt(targetChest, targetChest + outDir) * CFrame.Angles(math.rad(-90), 0, 0)
				local endCF = CFrame.lookAt(targetChest + outDir * (len * 0.45), targetChest + outDir * (len * 2)) * CFrame.Angles(math.rad(-90), 0, 0)
				local spike = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_CursedSpike",
					Vector3.new(0.45 * s, 1.5 * s, 0.45 * s),
					startCF,
					Color3.fromRGB(22, 6, 16),
					Enum.Material.SmoothPlastic,
					0,
					0.22,
					{
						CFrame = endCF,
						Size = Vector3.new(1.35 * s, len, 1.35 * s),
					}
				)
				session.TrackHighlight(makeSafeHighlight(spike, RES_VIVID_ROSE, 0.88, RES_HOT_CORE, 0.06))
				Debris:AddItem(spike, 1.25)
			end

			-- 8 jagged soul lightning arcs radiating from heart
			for i = 1, 8 do
				local ang = math.rad((i - 1) * 45)
				local edgePos = targetChest + Vector3.new(math.cos(ang) * 14 * s, (2 + (i % 3) * 2.5) * s, math.sin(ang) * 14 * s)
				VFXToolkit.SpawnLightningArcs(folder, targetChest, edgePos, {
					ArcCount = 1,
					Color = RES_VIVID_ROSE,
					CoreColor = RES_HOT_CORE,
					Width = 1.0 * s,
					Jitter = 1.6 * s,
					LifeSec = 0.45,
					IsBlackCore = true,
				})
			end

			spawnDualContrastBurst(
				folder,
				targetChest + Vector3.new(0, 1.5 * s, 0),
				Vector3.yAxis,
				VFXAssets.Textures.Canon_NobaraRoseThorns,
				"ResonanceGiantRose",
				RES_HOT_CORE,
				RES_VIVID_ROSE,
				RES_DEEP_BLOOD,
				5.0 * s,
				20.0 * s,
				0.72,
				140
			)
		end

		-- 1.72s: Full Soul Resonance Detonation
		if not detonated and elapsed >= 1.72 then
			detonated = true
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 3.0 * s, 0), RES_VIVID_ROSE, 2.0 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 12 * s, 0)),
				VFXAssets.Textures.Detail_NobaraEvo_ThornyBloomFinale,
				28 * s,
				26 * s,
				{
					Name = "NobaraEvoThornyBloomCard",
					Color = RES_VIVID_ROSE,
					DeepRimColor = RES_DEEP_BLOOD,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.68,
					EndScale = 1.35,
					SpinDegPerSec = 32,
					LifeSec = 1.15,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 14 * s,
				PrimaryColor = RES_VIVID_ROSE,
				SecondaryColor = Color3.fromRGB(255, 200, 225),
				LifeSec = 1.25,
				RockCount = 9,
				LightningCount = 6,
				PlumeHeight = 24 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 3: JJK_Inumaki — Toge Inumaki (Cursed Speech: CRUSH / PLUMMET! | 3.00s)
-- ============================================================================
local INUMAKI_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.88s: Left hand unzips collar cleanly down from chin, slight forward inhale
	{
		Time = 0.36,
		HoverY = 0,
		LungeZ = 0.3,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.08, 0),
			Waist = Vector3.new(-6, 4, 0),
			Neck = Vector3.new(8, 0, 0),
			LeftShoulder = Vector3.new(64, 24, -14),
			LeftElbow = Vector3.new(96, 0, 0),
			RightShoulder = Vector3.new(12, -8, 12),
			RightElbow = Vector3.new(26, 0, 0),
		}),
	},
	{
		Time = 0.78,
		HoverY = 0,
		LungeZ = 0.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(-12, 0, 0),
			Neck = Vector3.new(12, 0, 0),
			LeftShoulder = Vector3.new(54, 18, -14),
			LeftElbow = Vector3.new(84, 0, 0),
			RightShoulder = Vector3.new(54, -18, 14),
			RightElbow = Vector3.new(84, 0, 0),
		}),
	},
	-- 0.88-1.55s: "PLUMMET! / CRUSH!" Megaphone cupped hands beside mouth, sharp forward snap
	{
		Time = 0.96,
		HoverY = 0,
		LungeZ = 1.1,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Root = Vector3.new(-10, 0, 0),
			Waist = Vector3.new(-14, 0, 0),
			Neck = Vector3.new(-8, 0, 0),
			LeftShoulder = Vector3.new(86, 22, -16),
			LeftElbow = Vector3.new(98, 0, 0),
			LeftWrist = Vector3.new(14, 16, 0),
			RightShoulder = Vector3.new(86, -22, 16),
			RightElbow = Vector3.new(98, 0, 0),
			RightWrist = Vector3.new(14, -16, 0),
			LeftHip = Vector3.new(24, 4, -5),
			LeftKnee = Vector3.new(-32, 0, 0),
			RightHip = Vector3.new(-18, -4, 5),
			RightKnee = Vector3.new(-24, 0, 0),
		}),
	},
	{
		Time = 1.52,
		HoverY = 0,
		LungeZ = 1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Root = Vector3.new(-10, 0, 0),
			Waist = Vector3.new(-14, 0, 0),
			Neck = Vector3.new(-10, 0, 0),
			LeftShoulder = Vector3.new(88, 20, -16),
			LeftElbow = Vector3.new(96, 0, 0),
			RightShoulder = Vector3.new(88, -20, 16),
			RightElbow = Vector3.new(96, 0, 0),
		}),
	},
	-- 1.55-2.45s: Gravity Crush Command Follow-Through
	{
		Time = 1.85,
		HoverY = 0,
		LungeZ = 1.3,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.22, 0),
			Root = Vector3.new(-12, 0, 0),
			Waist = Vector3.new(-16, 0, 0),
			Neck = Vector3.new(12, 0, 0),
			LeftShoulder = Vector3.new(44, 14, -22),
			LeftElbow = Vector3.new(42, 0, 0),
			RightShoulder = Vector3.new(44, -14, 22),
			RightElbow = Vector3.new(42, 0, 0),
		}),
	},
	-- 2.45-3.00s: Left hand zips collar cleanly back up -> NeutralPose
	{
		Time = 2.52,
		HoverY = 0,
		LungeZ = 0.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(-4, 0, 0),
			LeftShoulder = Vector3.new(66, 22, -12),
			LeftElbow = Vector3.new(96, 0, 0),
			RightShoulder = Vector3.new(10, -4, 10),
			RightElbow = Vector3.new(18, 0, 0),
		}),
	},
	{
		Time = INUMAKI_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeInumakiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(INUMAKI_KEYFRAMES, elapsed, dur > 0 and dur or INUMAKI_DURATION, rigScale)
end

local function playInumakiVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Inumaki_CursedSpeech", INUMAKI_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(INU_VIVID_VIOLET, INU_DEEP_INDIGO)

	local auraAnchor = createDualLayerVerticalAura(
		session,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY, session.InitRig.RootPos.Z),
		s,
		INU_DEEP_INDIGO,
		INU_VIVID_VIOLET,
		2.6,
		1.75,
		"InumakiAura"
	)

	-- Glowing Canon_InumakiSnakeFangs sigil cleanly 1.5 studs IN FRONT of mouth (never overlapping head)
	local mouthSigilPart = VFXToolkit.MakeSafePart(
		folder,
		"InumakiMouthSigil",
		Enum.PartType.Block,
		Vector3.new(3.2 * s, 3.2 * s, 0.04),
		CFrame.new(session.InitRig.RootPos + session.InitRig.FlatFwd * (1.5 * s) + Vector3.new(0, 1.5 * s, 0)),
		INU_VIVID_VIOLET,
		Enum.Material.SmoothPlastic,
		1
	)
	local sigDecFront = Instance.new("Decal")
	sigDecFront.Face = Enum.NormalId.Front
	sigDecFront.Texture = VFXAssets.Textures.Canon_InumakiSnakeFangs
	sigDecFront.Color3 = INU_VIVID_VIOLET
	sigDecFront.Transparency = 0.06
	sigDecFront.Parent = mouthSigilPart
	local sigDecBack = sigDecFront:Clone()
	sigDecBack.Face = Enum.NormalId.Back
	sigDecBack.Parent = mouthSigilPart

	local waveTimes = { 0.95, 1.07, 1.19, 1.31, 1.43 }
	local waveFired = { false, false, false, false, false }
	local nextInhale = 0.16
	local spawnedDome = false
	local crushedImpact = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		if auraAnchor.Parent then
			auraAnchor.CFrame = CFrame.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
		end

		local headCF = samplePartCF(ctx, "Head", rig, s)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 12 * s, 22 * s)
		local targetChest = targetGround + Vector3.new(0, 2.6 * s, 0)
		local mouthFrontPos = headCF.Position + aimDir * (1.55 * s)

		if mouthSigilPart.Parent then
			if elapsed < 1.65 then
				local sc = if elapsed < 0.30 then clamp01(elapsed / 0.30) else 1.0 + math.sin(elapsed * 22) * 0.06
				mouthSigilPart.Size = Vector3.new(3.2 * s * sc, 3.2 * s * sc, 0.04)
				mouthSigilPart.CFrame = CFrame.lookAt(mouthFrontPos, targetChest)
			elseif sigDecFront.Transparency < 0.98 then
				sigDecFront.Transparency = 1
				sigDecBack.Transparency = 1
			end
		end

		-- Inward throat wind inhale (0.16-0.84s)
		if elapsed < 0.84 and elapsed >= nextInhale then
			nextInhale = elapsed + 0.18
			VFXToolkit.EmitSpriteBurst(folder, mouthFrontPos + aimDir * (0.4 * s), VFXAssets.Textures.Ptc_WindPressureRing, 1, {
				Name = "InumakiInhaleWind",
				Color = ColorSequence.new(INU_LAVENDER_CORE, INU_VIVID_VIOLET),
				Size = NumberSequence.new(4.8 * s, 0.8 * s),
				Speed = NumberRange.new(0.2, 0.6),
				Lifetime = NumberRange.new(0.22, 0.28),
				LightEmission = 0.76,
				Brightness = 3.4,
			})
		end

		-- 5-Ring Conical Sonic Barrage (0.95s..1.43s)
		for wIdx, wTime in ipairs(waveTimes) do
			if not waveFired[wIdx] and elapsed >= wTime then
				waveFired[wIdx] = true
				local spawnAt = headCF.Position + aimDir * (1.85 * s)
				local travelDir = safeUnit(targetChest - spawnAt, aimDir)
				local travelCF0 = CFrame.lookAt(spawnAt, targetChest)
				local travelCF1 = CFrame.lookAt(targetChest, targetChest + travelDir)
				local ringCol = if (wIdx % 2 == 1) then INU_VIVID_VIOLET else INU_DEEP_INDIGO

				-- Travelling Mesh_ShockRing expanding 3 -> 18 studs along flight cone
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(3.0 * s, 0.32 * s, 3.0 * s),
					travelCF0 * CFrame.Angles(math.rad(90), 0, 0),
					ringCol,
					Enum.Material.Neon,
					0.12,
					0.36,
					{
						CFrame = travelCF1 * CFrame.Angles(math.rad(90), 0, 0),
						Size = Vector3.new(18.0 * s, 0.24 * s, 18.0 * s),
						Transparency = 1,
					}
				)

				-- Detail_Inumaki_SonicConeWave + Canon_InumakiSnakeFangs sonic pulse ring
				if wIdx == 1 or wIdx == 3 or wIdx == 5 then
					VFXToolkit.SpawnSakugaCard3D(
						folder,
						travelCF0,
						VFXAssets.Textures.Detail_Inumaki_SonicConeWave,
						11 * s,
						11 * s,
						{
							Name = "InumakiSonicConeWave_" .. tostring(wIdx),
							Color = INU_VIVID_VIOLET,
							DeepRimColor = INU_DEEP_INDIGO,
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 0.45,
							EndScale = 1.45,
							TravelOffset = targetChest - spawnAt,
							LifeSec = 0.44,
							StartTransparency = 0.04,
						}
					)
				end
				local fangPlane = VFXToolkit.MakeSafePart(
					folder,
					"InumakiSonicWave_" .. tostring(wIdx),
					Enum.PartType.Block,
					Vector3.new(3.4 * s, 3.4 * s, 0.04),
					travelCF0,
					INU_VIVID_VIOLET,
					Enum.Material.SmoothPlastic,
					1
				)
				local wf = Instance.new("Decal")
				wf.Face = Enum.NormalId.Front
				wf.Texture = VFXAssets.Textures.Canon_InumakiSnakeFangs
				wf.Color3 = if wIdx == 5 then INU_LAVENDER_CORE else INU_VIVID_VIOLET
				wf.Transparency = 0.06
				wf.Parent = fangPlane
				local wb = wf:Clone()
				wb.Face = Enum.NormalId.Back
				wb.Parent = fangPlane

				TweenService:Create(fangPlane, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = travelCF1,
					Size = Vector3.new(16.5 * s, 16.5 * s, 0.04),
				}):Play()
				task.delay(0.18, function()
					if wf.Parent then
						TweenService:Create(wf, TweenInfo.new(0.18), { Transparency = 1 }):Play()
						TweenService:Create(wb, TweenInfo.new(0.18), { Transparency = 1 }):Play()
					end
				end)
				Debris:AddItem(fangPlane, 0.42)

				VFXToolkit.EmitSpriteBurst(folder, spawnAt, VFXAssets.Textures.Ptc_WindPressureRing, 2, {
					Name = "InumakiConeWind_" .. tostring(wIdx),
					Color = ColorSequence.new(INU_LAVENDER_CORE, INU_VIVID_VIOLET),
					Size = NumberSequence.new(3.0 * s, 18.0 * s),
					Speed = NumberRange.new(28, 42),
					Lifetime = NumberRange.new(0.28, 0.36),
					SpreadAngle = Vector2.new(8, 8),
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = 0.78,
					Brightness = 3.6,
					AnchorCFrame = travelCF0,
					EmissionDirection = Enum.NormalId.Front,
				})
			end
		end

		-- 1.55s: Colossal Inverted Mesh_HalfDome Gravity Press Slams Downward
		if not spawnedDome and elapsed >= 1.55 then
			spawnedDome = true
			local highPos = targetGround + Vector3.new(0, 18.0 * s, 0)
			local lowPos = targetGround + Vector3.new(0, 3.8 * s, 0)

			local pressDome = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_HalfDome",
				Vector3.new(22 * s, 11 * s, 22 * s),
				CFrame.new(highPos) * CFrame.Angles(math.rad(180), 0, 0),
				INU_DEEP_INDIGO,
				Enum.Material.ForceField,
				0.14,
				0.26,
				{
					CFrame = CFrame.new(lowPos) * CFrame.Angles(math.rad(180), math.rad(90), 0),
					Size = Vector3.new(25 * s, 8 * s, 25 * s),
				}
			)
			session.TrackHighlight(makeSafeHighlight(pressDome, INU_VIVID_VIOLET, 0.88, INU_LAVENDER_CORE, 0.06))
			task.delay(0.28, function()
				if pressDome.Parent then
					TweenService:Create(pressDome, TweenInfo.new(0.32), {
						Size = Vector3.new(30 * s, 1.5 * s, 30 * s),
						Transparency = 1,
					}):Play()
				end
			end)
			Debris:AddItem(pressDome, 0.65)

			-- Spinning horizontal Canon_InumakiSnakeFangs + Detail_Inumaki_GravityCrushSeal emblem slamming downward
			VFXToolkit.SpawnDecalPlate(
				folder,
				"InumakiGravityCrushSealPlate",
				VFXAssets.Textures.Detail_Inumaki_GravityCrushSeal,
				targetGround + Vector3.new(0, 0.08, 0),
				28 * s,
				INU_VIVID_VIOLET,
				0.04,
				1.45,
				0
			)
			local skySeal = VFXToolkit.MakeSafePart(
				folder,
				"InumakiGravitySeal",
				Enum.PartType.Block,
				Vector3.new(26 * s, 0.05, 26 * s),
				CFrame.new(highPos),
				INU_VIVID_VIOLET,
				Enum.Material.SmoothPlastic,
				1
			)
			local sDecTop = Instance.new("Decal")
			sDecTop.Face = Enum.NormalId.Top
			sDecTop.Texture = VFXAssets.Textures.Canon_InumakiSnakeFangs
			sDecTop.Color3 = INU_VIVID_VIOLET
			sDecTop.Transparency = 0.04
			sDecTop.Parent = skySeal
			local sDecBot = sDecTop:Clone()
			sDecBot.Face = Enum.NormalId.Bottom
			sDecBot.Parent = skySeal

			TweenService:Create(skySeal, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(targetGround + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, math.rad(140), 0),
			}):Play()
			task.delay(0.45, function()
				if sDecTop.Parent then
					TweenService:Create(sDecTop, TweenInfo.new(0.45), { Transparency = 1 }):Play()
					TweenService:Create(sDecBot, TweenInfo.new(0.45), { Transparency = 1 }):Play()
				end
			end)
			Debris:AddItem(skySeal, 0.95)
		end

		-- 1.82s: Crush Impact Detonation + Floor-hugging Wind Rings
		if not crushedImpact and elapsed >= 1.82 then
			crushedImpact = true
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, INU_VIVID_VIOLET, 2.0 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 10 * s, 0)),
				VFXAssets.Textures.Detail_Inumaki_AirFlattenBurst,
				30 * s,
				20 * s,
				{
					Name = "InumakiAirFlattenBurstCard",
					Color = INU_LAVENDER_CORE,
					DeepRimColor = INU_DEEP_INDIGO,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.72,
					EndScale = 1.38,
					SpinDegPerSec = 28,
					LifeSec = 1.05,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 14 * s,
				PrimaryColor = INU_VIVID_VIOLET,
				SecondaryColor = INU_LAVENDER_CORE,
				LifeSec = 1.15,
				RockCount = 9,
				LightningCount = 6,
				PlumeHeight = 20 * s,
			})
			for rIdx = 1, 2 do
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.14 * rIdx, 0), VFXAssets.Textures.Ptc_WindPressureRing, 2, {
					Name = "InumakiFloorCrushRing_" .. tostring(rIdx),
					Color = ColorSequence.new(INU_LAVENDER_CORE, if rIdx == 1 then INU_VIVID_VIOLET else INU_DEEP_INDIGO),
					Size = NumberSequence.new(6.0 * s, (26 + rIdx * 8) * s),
					Speed = NumberRange.new(0.2, 0.8),
					Lifetime = NumberRange.new(0.32 + rIdx * 0.06, 0.42 + rIdx * 0.06),
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = if rIdx == 1 then 0.78 else 0.26,
					Brightness = if rIdx == 1 then 3.8 else 2.6,
					AnchorCFrame = CFrame.lookAt(targetGround + Vector3.new(0, 0.14 * rIdx, 0), targetGround + Vector3.new(0, 5, 0), Vector3.zAxis),
					EmissionDirection = Enum.NormalId.Front,
				})
			end
		end
	end)
end

-- ============================================================================
-- Exported JJK Wave 1B Skill Specs (Auto-loaded by UnitSkillVFXEngine)
-- ============================================================================
local JJK_Wave1B: { SkillModuleSpec } = {
	{
		UnitId = "JJK_Nobara",
		Duration = NOBARA_DURATION,
		ComputePose = computeNobaraPose,
		PlayVFX = playNobaraVFX,
	},
	{
		UnitId = "JJK_Nobara_Evo",
		Duration = NOBARA_EVO_DURATION,
		ComputePose = computeNobaraEvoPose,
		PlayVFX = playNobaraEvoVFX,
	},
	{
		UnitId = "JJK_Inumaki",
		Duration = INUMAKI_DURATION,
		ComputePose = computeInumakiPose,
		PlayVFX = playInumakiVFX,
	},
}

return JJK_Wave1B
