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

local YUJI_DURATION = 3.10
local YUJI_EVO_DURATION = 3.50
local YUJI_EVO2_DURATION = 3.80

-- 3-Tier Vivid Daylight Palettes
local YUJI_DIV_NAVY = Color3.fromRGB(6, 38, 145)
local YUJI_DIV_CYAN = Color3.fromRGB(0, 140, 255)
local YUJI_DIV_HOT = Color3.fromRGB(185, 242, 255)

local BF_OBSIDIAN = Color3.fromRGB(8, 6, 10)
local BF_CRIMSON = Color3.fromRGB(245, 18, 36)
local BF_SCAR_RED = Color3.fromRGB(255, 120, 130)

local SHRINE_DEEP = Color3.fromRGB(120, 8, 22)
local SHRINE_VIVID = Color3.fromRGB(245, 24, 42)
local SHRINE_BONE = Color3.fromRGB(255, 240, 242)

local MOD_OBSIDIAN = Color3.fromRGB(8, 5, 10)
local MOD_SCARLET = Color3.fromRGB(250, 20, 38)
local MOD_GOLD = Color3.fromRGB(255, 205, 40)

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

local function spawnBlackFlashCoreBurst(parent: Instance, pos: Vector3, scaleUnit: number, namePrefix: string, accentCol: Color3, flashScale: number, boltsCount: number)
	if not parent.Parent then
		return
	end
	-- Pitch-black Ptc_EclipseCore framed by blazing Ptc_AnimeImpactFlash + Ptc_BlackFlashBolt
	VFXToolkit.EmitSpriteBurst(parent, pos, VFXAssets.Textures.Ptc_EclipseCore, 1, {
		Name = namePrefix .. "_Eclipse",
		Color = ColorSequence.new(BF_OBSIDIAN, Color3.fromRGB(24, 4, 12)),
		Size = NumberSequence.new(2.2 * scaleUnit * flashScale, 10.0 * scaleUnit * flashScale),
		Speed = NumberRange.new(0, 0.5),
		Lifetime = NumberRange.new(0.14, 0.18),
		LightEmission = 0.08,
		Brightness = 1.0,
	})
	VFXToolkit.EmitSpriteBurst(parent, pos, VFXAssets.Textures.Ptc_AnimeImpactFlash, 1, {
		Name = namePrefix .. "_Flash",
		Color = ColorSequence.new(accentCol, BF_CRIMSON),
		Size = NumberSequence.new(4.0 * scaleUnit * flashScale, 18.0 * scaleUnit * flashScale),
		Speed = NumberRange.new(0.2, 0.8),
		Lifetime = NumberRange.new(0.14, 0.18),
		LightEmission = 0.82,
		Brightness = 4.2,
	})
	VFXToolkit.EmitSpriteBurst(parent, pos, VFXAssets.Textures.Ptc_BlackFlashBolt, boltsCount, {
		Name = namePrefix .. "_Bolts",
		Color = ColorSequence.new(accentCol, BF_CRIMSON),
		Size = NumberSequence.new(1.1 * scaleUnit * flashScale, 0.2),
		Speed = NumberRange.new(28, 58),
		Lifetime = NumberRange.new(0.18, 0.30),
		SpreadAngle = Vector2.new(180, 180),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 0.82,
		Brightness = 4.0,
	})
end

-- ============================================================================
-- UNIT 1: JJK_Yuji — Divergent Fist -> Consecutive Black Flash (3.10s)
-- ============================================================================
local YUJI_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.92s: Drive forward into crisp straight Left Jab (Divergent Fist)
	{
		Time = 0.22,
		HoverY = 0,
		LungeZ = 1.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Root = Vector3.new(-18, -14, 0),
			Waist = Vector3.new(-14, -20, 0),
			Neck = Vector3.new(14, 24, 0),
			LeftShoulder = Vector3.new(24, 28, -18),
			LeftElbow = Vector3.new(96, 0, 0),
			RightShoulder = Vector3.new(54, -18, 14),
			RightElbow = Vector3.new(88, 0, 0),
			LeftHip = Vector3.new(38, 6, -6),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightHip = Vector3.new(-28, -6, 6),
			RightKnee = Vector3.new(-32, 0, 0),
		}),
	},
	{
		Time = 0.38,
		HoverY = 0,
		LungeZ = 2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.32, 0),
			Root = Vector3.new(-16, 18, 0),
			Waist = Vector3.new(-12, 32, 0),
			Neck = Vector3.new(14, -38, 0),
			LeftShoulder = Vector3.new(92, -6, -6),
			LeftElbow = Vector3.new(6, 0, 0),
			RightShoulder = Vector3.new(38, -22, 18),
			RightElbow = Vector3.new(96, 0, 0),
			LeftHip = Vector3.new(40, 8, -8),
			LeftKnee = Vector3.new(-50, 0, 0),
			RightHip = Vector3.new(-30, -8, 8),
			RightKnee = Vector3.new(-34, 0, 0),
		}),
	},
	{
		Time = 0.72,
		HoverY = 0,
		LungeZ = 2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.30, 0),
			Root = Vector3.new(-14, 16, 0),
			Waist = Vector3.new(-10, 26, 0),
			Neck = Vector3.new(12, -32, 0),
			LeftShoulder = Vector3.new(84, -8, -8),
			LeftElbow = Vector3.new(14, 0, 0),
			RightShoulder = Vector3.new(36, -24, 18),
			RightElbow = Vector3.new(92, 0, 0),
		}),
	},
	-- 0.92-1.60s: BLACK FLASH WINDUP COIL (Waist -62 deg, right fist cocked far behind right hip)
	{
		Time = 1.48,
		HoverY = 0,
		LungeZ = 2.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.46, 0),
			Root = Vector3.new(-18, -22, 0),
			Waist = Vector3.new(-14, -40, 0),
			Neck = Vector3.new(16, 52, 0),
			RightShoulder = Vector3.new(-42, -36, 26),
			RightElbow = Vector3.new(84, 0, 0),
			RightWrist = Vector3.new(8, -14, 0),
			LeftShoulder = Vector3.new(66, 22, -16),
			LeftElbow = Vector3.new(68, 0, 0),
			LeftHip = Vector3.new(46, 10, -8),
			LeftKnee = Vector3.new(-62, 0, 0),
			RightHip = Vector3.new(-32, -10, 8),
			RightKnee = Vector3.new(-40, 0, 0),
		}),
	},
	-- 1.72s: MAXIMUM BLACK FLASH HOOK IMPACT (LungeZ = +3.6)
	{
		Time = 1.72,
		HoverY = 0,
		LungeZ = 3.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.36, 0),
			Root = Vector3.new(-16, 26, 0),
			Waist = Vector3.new(-16, 42, 0),
			Neck = Vector3.new(16, -54, 0),
			RightShoulder = Vector3.new(94, 16, -12),
			RightElbow = Vector3.new(8, 0, 0),
			LeftShoulder = Vector3.new(-18, -14, -22),
			LeftElbow = Vector3.new(54, 0, 0),
			LeftHip = Vector3.new(44, 8, -8),
			LeftKnee = Vector3.new(-54, 0, 0),
			RightHip = Vector3.new(-32, -8, 8),
			RightKnee = Vector3.new(-34, 0, 0),
		}),
	},
	-- Hold decisive hook follow-through until 2.25s, then boxing recoil slide-back
	{
		Time = 2.22,
		HoverY = 0,
		LungeZ = 3.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Root = Vector3.new(-14, 24, 0),
			Waist = Vector3.new(-14, 38, 0),
			Neck = Vector3.new(14, -48, 0),
			RightShoulder = Vector3.new(90, 14, -10),
			RightElbow = Vector3.new(12, 0, 0),
		}),
	},
	{
		Time = 2.65,
		HoverY = 0,
		LungeZ = 1.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(-4, 10, 0),
			RightShoulder = Vector3.new(46, -16, 14),
			RightElbow = Vector3.new(82, 0, 0),
			LeftShoulder = Vector3.new(48, 16, -14),
			LeftElbow = Vector3.new(84, 0, 0),
		}),
	},
	{
		Time = YUJI_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeYujiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(YUJI_KEYFRAMES, elapsed, dur > 0 and dur or YUJI_DURATION, rigScale)
end

local function playYujiVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Yuji_BlackFlash", YUJI_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(YUJI_DIV_CYAN, YUJI_DIV_NAVY)

	local didJab = false
	local didEcho = false
	local startedCoil = false
	local nextCoilArc = 0.96
	local coilOrb: BasePart? = nil
	local didBlackFlash = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		local lHandCF = samplePartCF(ctx, "LeftHand", rig, s)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 9.5 * s, 16 * s)
		local targetChest = targetGround + Vector3.new(0, 2.9 * s, 0)

		-- 0.38s: Hit 1 Divergent Jab + Cyan Cursed Aura + Pressure Ring
		if not didJab and elapsed >= 0.38 then
			didJab = true
			local jabPos = lHandCF.Position + aimDir * (0.9 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(jabPos, targetChest),
				VFXAssets.Textures.Detail_Yuji_DivergentFistAura,
				9.5 * s,
				9.5 * s,
				{
					Name = "YujiDivergentFistAuraCard",
					Color = YUJI_DIV_CYAN,
					DeepRimColor = YUJI_DIV_NAVY,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.65,
					EndScale = 1.32,
					LifeSec = 0.60,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, jabPos, VFXAssets.Textures.Ptc_CursedAuraFlame, 8, {
				Name = "YujiDivergentJabFlame",
				Color = ColorSequence.new(YUJI_DIV_HOT, YUJI_DIV_CYAN),
				Size = NumberSequence.new(1.8 * s, 0.2),
				Speed = NumberRange.new(14, 28),
				Lifetime = NumberRange.new(0.22, 0.36),
				LightEmission = 0.78,
				Brightness = 3.8,
			})
			VFXToolkit.EmitSpriteBurst(folder, targetChest, VFXAssets.Textures.Ptc_WindPressureRing, 1, {
				Name = "YujiDivergentHit1Ring",
				Color = ColorSequence.new(YUJI_DIV_HOT, YUJI_DIV_CYAN),
				Size = NumberSequence.new(2.0 * s, 9.0 * s),
				Speed = NumberRange.new(0.2, 0.8),
				Lifetime = NumberRange.new(0.20, 0.26),
				LightEmission = 0.76,
				Brightness = 3.4,
			})
		end

		-- 0.60s: 0.22s DELAYED SECOND IMPACT -> Giant Canon_YujiDivergentImpact Explosion!
		if not didEcho and elapsed >= 0.60 then
			didEcho = true
			spawnDualContrastBurst(
				folder,
				targetChest,
				aimDir,
				VFXAssets.Textures.Canon_YujiDivergentImpact,
				"YujiDivergentEchoBurst",
				YUJI_DIV_HOT,
				YUJI_DIV_CYAN,
				YUJI_DIV_NAVY,
				3.8 * s,
				15.0 * s,
				0.36,
				220
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, YUJI_DIV_CYAN, 1.6 * s)
		end

		-- 0.94-1.68s: Black Flash Windup Coil (Dark Obsidian core offset cleanly outside coiled right fist + ground fissure)
		if not startedCoil and elapsed >= 0.94 then
			startedCoil = true
			local orbPos = rHandCF.Position - aimDir * (0.85 * s) + rig.FlatRight * (0.65 * s)
			coilOrb = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SwirlSphere",
				Vector3.new(1.55 * s, 1.55 * s, 1.55 * s),
				CFrame.new(orbPos),
				BF_OBSIDIAN,
				Enum.Material.SmoothPlastic,
				0.10
			)
			session.TrackHighlight(makeSafeHighlight(coilOrb, BF_CRIMSON, 0.88, BF_SCAR_RED, 0.04))

			VFXToolkit.SpawnDecalPlate(
				folder,
				"YujiCoilCrack",
				VFXAssets.Textures.Ground_CraterCrack,
				Vector3.new(rig.RootPos.X, curFloorY + 0.04, rig.RootPos.Z),
				11.5 * s,
				Color3.new(1, 1, 1),
				0.08,
				0.95,
				0
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"YujiCoilFissure",
				VFXAssets.Textures.Ground_EnergyFissureGlow,
				Vector3.new(rig.RootPos.X, curFloorY + 0.06, rig.RootPos.Z),
				11.0 * s,
				BF_CRIMSON,
				0.08,
				0.90,
				0
			)
		end

		if coilOrb and coilOrb.Parent and elapsed < 1.72 then
			local orbPos = rHandCF.Position - aimDir * (0.65 * s) + rig.FlatRight * (0.45 * s)
			coilOrb.CFrame = CFrame.new(orbPos) * CFrame.Angles(elapsed * 8, elapsed * 10, 0)
			if elapsed >= nextCoilArc then
				nextCoilArc = elapsed + 0.09
				local arcEnd = orbPos + Vector3.new((math.random() - 0.5) * 4.5 * s, (math.random() - 0.5) * 4.5 * s, (math.random() - 0.5) * 4.5 * s)
				VFXToolkit.SpawnLightningArcs(folder, orbPos, arcEnd, {
					ArcCount = 1,
					Color = BF_CRIMSON,
					CoreColor = BF_OBSIDIAN,
					Width = 0.85 * s,
					Jitter = 1.2 * s,
					LifeSec = 0.14,
					IsBlackCore = true,
				})
			end
		end

		-- 1.72s: MAXIMUM BLACK FLASH HOOK IMPACT!
		if not didBlackFlash and elapsed >= 1.72 then
			didBlackFlash = true
			if coilOrb and coilOrb.Parent then
				coilOrb:Destroy()
			end
			spawnBlackFlashCoreBurst(folder, targetChest, s, "YujiMaxBlackFlash", BF_SCAR_RED, 1.0, 14)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetChest),
				VFXAssets.Textures.Detail_Yuji_BlackFlashCrackSpace,
				24 * s,
				24 * s,
				{
					Name = "YujiBlackFlashCrackSpaceCard",
					Color = BF_CRIMSON,
					DeepRimColor = BF_OBSIDIAN,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.60,
					EndScale = 1.38,
					SpinDegPerSec = 42,
					LifeSec = 0.95,
					StartTransparency = 0.04,
				}
			)

			-- 12 violent 3D crimson-black lightning forks tearing 24 studs outward in 360 deg
			for i = 1, 12 do
				local ang = math.rad((i - 1) * 30)
				local elev = ((i % 3) - 0.5) * 10 * s
				local forkEnd = targetChest + Vector3.new(math.cos(ang) * 24 * s, elev, math.sin(ang) * 24 * s)
				VFXToolkit.SpawnLightningArcs(folder, targetChest, forkEnd, {
					ArcCount = 1,
					Color = BF_CRIMSON,
					CoreColor = BF_OBSIDIAN,
					Width = 1.35 * s,
					Jitter = 2.4 * s,
					LifeSec = 0.42,
					IsBlackCore = true,
				})
			end

			VFXToolkit.SpawnDecalPlate(
				folder,
				"YujiSparksOfBlackWebPlate",
				VFXAssets.Textures.Detail_Yuji_SparksOfBlackWeb,
				targetGround + Vector3.new(0, 0.08, 0),
				34 * s,
				BF_CRIMSON,
				0.04,
				1.35,
				15
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 15 * s,
				PrimaryColor = BF_CRIMSON,
				SecondaryColor = Color3.fromRGB(255, 145, 155),
				LifeSec = 1.25,
				RockCount = 10,
				LightningCount = 8,
				PlumeHeight = 26 * s,
			})
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(6.0 * s, 0.35 * s, 6.0 * s),
				CFrame.new(targetGround + Vector3.new(0, 0.25, 0)),
				BF_CRIMSON,
				Enum.Material.Neon,
				0.10,
				0.42,
				{
					Size = Vector3.new(30 * s, 0.2 * s, 30 * s),
					Transparency = 1,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.25, 0), VFXAssets.Textures.Ptc_HakiWaveRing, 2, {
				Name = "YujiBFShockWave",
				Color = ColorSequence.new(BF_SCAR_RED, BF_CRIMSON),
				Size = NumberSequence.new(5.0 * s, 26.0 * s),
				Speed = NumberRange.new(0.2, 0.8),
				Lifetime = NumberRange.new(0.32, 0.42),
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				LightEmission = 0.80,
				Brightness = 3.9,
				AnchorCFrame = CFrame.lookAt(targetGround + Vector3.new(0, 0.25, 0), targetGround + Vector3.new(0, 6, 0), Vector3.zAxis),
				EmissionDirection = Enum.NormalId.Front,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 2: JJK_Yuji_Evo — Awakened Mizushi: Soul Dismantle (3.50s)
-- ============================================================================
local YUJI_EVO_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-1.05s: Dash forward & drop low slamming left palm flush onto ground (0.55s)
	{
		Time = 0.55,
		HoverY = 0,
		LungeZ = 3.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.78, 0),
			Root = Vector3.new(-32, 16, 0),
			Waist = Vector3.new(-34, 18, 0),
			Neck = Vector3.new(28, -18, 0),
			LeftShoulder = Vector3.new(88, 12, -10),
			LeftElbow = Vector3.new(6, 0, 0),
			LeftWrist = Vector3.new(-32, 0, 0),
			RightShoulder = Vector3.new(-28, -28, 22),
			RightElbow = Vector3.new(68, 0, 0),
			LeftHip = Vector3.new(58, 10, -10),
			LeftKnee = Vector3.new(-82, 0, 0),
			RightHip = Vector3.new(-42, -10, 10),
			RightKnee = Vector3.new(-48, 0, 0),
		}),
	},
	{
		Time = 0.96,
		HoverY = 0,
		LungeZ = 3.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.68, 0),
			Root = Vector3.new(-28, 12, 0),
			Waist = Vector3.new(-28, 14, 0),
			Neck = Vector3.new(24, -14, 0),
			LeftShoulder = Vector3.new(84, 10, -10),
			LeftElbow = Vector3.new(12, 0, 0),
			RightShoulder = Vector3.new(-22, -24, 20),
			RightElbow = Vector3.new(64, 0, 0),
		}),
	},
	-- 1.05-2.10s: Acrobatic Vault Up (HoverY = +4.2), furious X-cut arms wide (1.35s)
	{
		Time = 1.35,
		HoverY = 4.2,
		LungeZ = 3.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(-10, 0, 0),
			Waist = Vector3.new(8, 0, 0),
			Neck = Vector3.new(14, 0, 0),
			RightShoulder = Vector3.new(64, -68, 32),
			RightElbow = Vector3.new(18, 0, 0),
			LeftShoulder = Vector3.new(64, 68, -32),
			LeftElbow = Vector3.new(18, 0, 0),
			LeftHip = Vector3.new(34, 8, -8),
			LeftKnee = Vector3.new(-58, 0, 0),
			RightHip = Vector3.new(-12, -8, 8),
			RightKnee = Vector3.new(-42, 0, 0),
		}),
	},
	-- 2.10s Peak -> 2.28s Sky-Drop Black Flash Dive Finisher
	{
		Time = 2.02,
		HoverY = 4.5,
		LungeZ = 3.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(-16, -24, 0),
			Waist = Vector3.new(12, -26, 0),
			Neck = Vector3.new(18, 22, 0),
			RightShoulder = Vector3.new(148, -28, 24),
			RightElbow = Vector3.new(46, 0, 0),
			LeftShoulder = Vector3.new(44, 24, -18),
			LeftElbow = Vector3.new(64, 0, 0),
			LeftHip = Vector3.new(36, 6, -6),
			LeftKnee = Vector3.new(-60, 0, 0),
		}),
	},
	{
		Time = 2.28,
		HoverY = 0,
		LungeZ = 3.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.54, 0),
			Root = Vector3.new(-26, 20, 0),
			Waist = Vector3.new(-24, 26, 0),
			Neck = Vector3.new(24, -28, 0),
			RightShoulder = Vector3.new(54, 18, -12),
			RightElbow = Vector3.new(10, 0, 0),
			LeftShoulder = Vector3.new(-22, -16, -22),
			LeftElbow = Vector3.new(48, 0, 0),
			LeftHip = Vector3.new(48, 8, -8),
			LeftKnee = Vector3.new(-64, 0, 0),
			RightHip = Vector3.new(-32, -8, 8),
			RightKnee = Vector3.new(-36, 0, 0),
		}),
	},
	{
		Time = 2.75,
		HoverY = 0,
		LungeZ = 2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.26, 0),
			Waist = Vector3.new(-10, 12, 0),
			RightShoulder = Vector3.new(48, 10, -10),
			RightElbow = Vector3.new(32, 0, 0),
		}),
	},
	{
		Time = YUJI_EVO_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeYujiEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(YUJI_EVO_KEYFRAMES, elapsed, dur > 0 and dur or YUJI_EVO_DURATION, rigScale)
end

local function playYujiEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_YujiEvo_SoulDismantle", YUJI_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(SHRINE_VIVID, SHRINE_DEEP)

	local didPalmTouch = false
	local didXCutStorm = false
	local didSkyDrop = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 10 * s, 18 * s)
		local targetChest = targetGround + Vector3.new(0, 3.0 * s, 0)

		-- 0.55s: Palm Ground Touch -> 4 intersecting Canon_ScissorCutLine paths on floor + 3 aerial scissor rings
		if not didPalmTouch and elapsed >= 0.55 then
			didPalmTouch = true
			local eyeFocusPos = samplePartCF(ctx, "Head", rig, s).Position + aimDir * (0.9 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(eyeFocusPos, targetChest),
				VFXAssets.Textures.Detail_YujiEvo_AwakenedEyeSpiral,
				7.5 * s,
				4.4 * s,
				{
					Name = "YujiEvoAwakenedEyeSpiralCard",
					Color = SHRINE_VIVID,
					DeepRimColor = SHRINE_DEEP,
					Brightness = 4.4,
					StartScale = 0.65,
					EndScale = 1.32,
					LifeSec = 0.82,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"YujiPalmGroundCrack",
				VFXAssets.Textures.Ground_CraterCrack,
				Vector3.new(rig.RootPos.X, curFloorY + 0.04, rig.RootPos.Z),
				10.5 * s,
				Color3.new(1, 1, 1),
				0.08,
				1.35,
				0
			)
			for i = 1, 4 do
				local angDeg = (i - 1) * 45
				VFXToolkit.SpawnDecalPlate(
					folder,
					"SoulScissorGroundPath_" .. tostring(i),
					VFXAssets.Textures.Canon_ScissorCutLine,
					targetGround + Vector3.new(0, 0.06 + i * 0.008, 0),
					26 * s,
					SHRINE_VIVID,
					0.04,
					1.35,
					angDeg
				)
			end
			for aIdx = 1, 3 do
				local ringY = 1.6 + aIdx * 1.15
				local cutPlate = VFXToolkit.MakeSafePart(
					folder,
					"SoulScissorAerial_" .. tostring(aIdx),
					Enum.PartType.Block,
					Vector3.new(9.5 * s, 0.04, 9.5 * s),
					CFrame.new(targetGround + Vector3.new(0, ringY * s, 0)) * CFrame.Angles(math.rad((aIdx - 2) * 24), math.rad(aIdx * 35), math.rad(14)),
					SHRINE_VIVID,
					Enum.Material.SmoothPlastic,
					1
				)
				local dT = Instance.new("Decal")
				dT.Face = Enum.NormalId.Top
				dT.Texture = VFXAssets.Textures.Canon_ScissorCutLine
				dT.Color3 = SHRINE_VIVID
				dT.Transparency = 0.06
				dT.Parent = cutPlate
				local dB = dT:Clone()
				dB.Face = Enum.NormalId.Bottom
				dB.Parent = cutPlate
				Debris:AddItem(cutPlate, 0.85)
			end
		end

		-- 1.35s: 8-Blade Dismantle Storm + Canon_ShrineCleaveGrid Spatial Cut-Web
		if not didXCutStorm and elapsed >= 1.35 then
			didXCutStorm = true
			for idx = 1, 8 do
				local ang = math.rad((idx - 1) * 45)
				local dir = Vector3.new(math.cos(ang), 0, math.sin(ang)).Unit
				local origin = targetChest - dir * (7.5 * s)
				VFXToolkit.SpawnSlashWave3D(folder, origin, dir, {
					WideWave = true,
					Color = SHRINE_VIVID,
					RimColor = SHRINE_BONE,
					Width = 13.0 * s,
					Range = 15.0 * s,
					RollDeg = ((idx % 2 == 1) and 34 or -34),
					TravelSec = 0.34,
					WithSpaceTear = true,
				})
			end
			spawnDualContrastBurst(
				folder,
				targetChest,
				aimDir,
				VFXAssets.Textures.Canon_ShrineCleaveGrid,
				"YujiAwakenedShrineWeb",
				SHRINE_BONE,
				SHRINE_VIVID,
				SHRINE_DEEP,
				6.0 * s,
				20.0 * s,
				0.52,
				240
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, SHRINE_VIVID, 2.0 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(targetChest, targetChest + aimDir),
				VFXAssets.Textures.Detail_YujiEvo_SoulBoundarySever,
				22 * s,
				18 * s,
				{
					Name = "YujiEvoSoulBoundarySeverCard",
					Color = SHRINE_BONE,
					DeepRimColor = SHRINE_VIVID,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.72,
					EndScale = 1.34,
					SpinDegPerSec = 55,
					LifeSec = 0.90,
					StartTransparency = 0.04,
				}
			)
		end

		-- 2.28s: Sky-Drop Awakened Black Flash Finisher (34-stud Crimson-Black Pillar + 10 forks)
		if not didSkyDrop and elapsed >= 2.28 then
			didSkyDrop = true
			spawnBlackFlashCoreBurst(folder, targetChest, s, "YujiEvoSkyDropBF", SHRINE_BONE, 1.15, 16)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 17 * s, 0)),
				VFXAssets.Textures.Detail_YujiEvo_BlackFlashSkyPillar,
				24 * s,
				36 * s,
				{
					Name = "YujiEvoBlackFlashSkyPillarCard",
					Color = SHRINE_VIVID,
					DeepRimColor = BF_OBSIDIAN,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.68,
					EndScale = 1.28,
					SpinDegPerSec = 36,
					LifeSec = 1.15,
					StartTransparency = 0.04,
				}
			)

			local tornado = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_VortexTornado",
				Vector3.new(4.0 * s, 6.0 * s, 4.0 * s),
				CFrame.new(targetGround + Vector3.new(0, 3.0 * s, 0)),
				SHRINE_VIVID,
				Enum.Material.ForceField,
				0.14,
				0.55,
				{
					CFrame = CFrame.new(targetGround + Vector3.new(0, 17.0 * s, 0)) * CFrame.Angles(0, math.rad(280), 0),
					Size = Vector3.new(11.5 * s, 34.0 * s, 11.5 * s),
				}
			)
			session.TrackHighlight(makeSafeHighlight(tornado, BF_OBSIDIAN, 0.88, SHRINE_VIVID, 0.04))
			task.delay(0.55, function()
				if tornado.Parent then
					TweenService:Create(tornado, TweenInfo.new(0.42), { Transparency = 1 }):Play()
				end
			end)
			Debris:AddItem(tornado, 1.05)

			for i = 1, 10 do
				local ang = math.rad((i - 1) * 36)
				local forkEnd = targetGround + Vector3.new(math.cos(ang) * 26 * s, (12 + (i % 3) * 6) * s, math.sin(ang) * 26 * s)
				VFXToolkit.SpawnLightningArcs(folder, targetChest, forkEnd, {
					ArcCount = 1,
					Color = SHRINE_VIVID,
					CoreColor = BF_OBSIDIAN,
					Width = 1.45 * s,
					Jitter = 2.6 * s,
					LifeSec = 0.45,
					IsBlackCore = true,
				})
			end

			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 16 * s,
				PrimaryColor = SHRINE_VIVID,
				SecondaryColor = Color3.fromRGB(255, 215, 220),
				LifeSec = 1.25,
				RockCount = 11,
				LightningCount = 9,
				PlumeHeight = 32 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 3: JJK_Yuji_Evo2 — Shinjuku Awakening: Eightfold Black Flash Storm (3.80s)
-- ============================================================================
local YUJI_EVO2_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.92s: Shinjuku Domain Hand-Sign in front of chest
	{
		Time = 0.44,
		HoverY = 0,
		LungeZ = 0.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(6, 0, 0),
			Neck = Vector3.new(-6, 0, 0),
			RightShoulder = Vector3.new(68, -26, 18),
			RightElbow = Vector3.new(104, 0, 0),
			LeftShoulder = Vector3.new(68, 26, -18),
			LeftElbow = Vector3.new(104, 0, 0),
		}),
	},
	-- 0.92-2.25s: Rapid Supersonic Star-Blitz Boxing Barrage
	{
		Time = 1.12,
		HoverY = 0.4,
		LungeZ = 2.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.32, 0),
			Root = Vector3.new(-22, -24, 0),
			Waist = Vector3.new(-16, -34, 0),
			Neck = Vector3.new(16, 42, 0),
			RightShoulder = Vector3.new(92, 12, -10),
			RightElbow = Vector3.new(10, 0, 0),
			LeftShoulder = Vector3.new(34, 24, -18),
			LeftElbow = Vector3.new(86, 0, 0),
		}),
	},
	{
		Time = 1.54,
		HoverY = 0.8,
		LungeZ = 3.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.28, 0),
			Root = Vector3.new(-20, 26, 0),
			Waist = Vector3.new(-16, 36, 0),
			Neck = Vector3.new(16, -44, 0),
			LeftShoulder = Vector3.new(94, -12, 10),
			LeftElbow = Vector3.new(10, 0, 0),
			RightShoulder = Vector3.new(38, -26, 18),
			RightElbow = Vector3.new(88, 0, 0),
		}),
	},
	{
		Time = 1.98,
		HoverY = 1.4,
		LungeZ = 3.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.24, 0),
			Root = Vector3.new(-18, -28, 0),
			Waist = Vector3.new(-14, -36, 0),
			Neck = Vector3.new(14, 46, 0),
			RightShoulder = Vector3.new(96, 16, -12),
			RightElbow = Vector3.new(8, 0, 0),
			LeftShoulder = Vector3.new(44, 20, -16),
			LeftElbow = Vector3.new(78, 0, 0),
		}),
	},
	-- 2.25s: Vault High (HoverY = +6.0) coiled for 8th Ultimate Black Flash!
	{
		Time = 2.25,
		HoverY = 6.0,
		LungeZ = 3.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(14, -32, 0),
			Waist = Vector3.new(18, -36, 0),
			Neck = Vector3.new(-16, 48, 0),
			RightShoulder = Vector3.new(152, -38, 28),
			RightElbow = Vector3.new(48, 0, 0),
			LeftShoulder = Vector3.new(48, 28, -22),
			LeftElbow = Vector3.new(76, 0, 0),
			LeftHip = Vector3.new(44, 8, -8),
			LeftKnee = Vector3.new(-66, 0, 0),
		}),
	},
	-- 2.42s: THE 8TH BLACK FLASH DRIVE STRAIGHT DOWN!
	{
		Time = 2.42,
		HoverY = 0,
		LungeZ = 3.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.58, 0),
			Root = Vector3.new(-28, 28, 0),
			Waist = Vector3.new(-26, 34, 0),
			Neck = Vector3.new(26, -38, 0),
			RightShoulder = Vector3.new(58, 16, -12),
			RightElbow = Vector3.new(6, 0, 0),
			LeftShoulder = Vector3.new(-28, -18, -24),
			LeftElbow = Vector3.new(46, 0, 0),
			LeftHip = Vector3.new(48, 8, -8),
			LeftKnee = Vector3.new(-66, 0, 0),
			RightHip = Vector3.new(-32, -8, 8),
			RightKnee = Vector3.new(-38, 0, 0),
		}),
	},
	{
		Time = 3.15,
		HoverY = 0,
		LungeZ = 2.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.20, 0),
			Waist = Vector3.new(-8, 14, 0),
			RightShoulder = Vector3.new(42, 8, -8),
			RightElbow = Vector3.new(28, 0, 0),
		}),
	},
	{
		Time = YUJI_EVO2_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeYujiEvo2Pose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(YUJI_EVO2_KEYFRAMES, elapsed, dur > 0 and dur or YUJI_EVO2_DURATION, rigScale)
end

local function playYujiEvo2VFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_YujiEvo2_EightfoldStorm", YUJI_EVO2_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(MOD_SCARLET, MOD_GOLD)

	local auraAnchor = createDualLayerVerticalAura(
		session,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY, session.InitRig.RootPos.Z),
		s,
		MOD_SCARLET,
		MOD_GOLD,
		3.0,
		2.05,
		"YujiModuloAura"
	)

	local starSpawned = false
	local blitzTimes = { 0.98, 1.16, 1.34, 1.52, 1.70, 1.88, 2.06 }
	local blitzDone = { false, false, false, false, false, false, false }
	local final8th = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		if auraAnchor.Parent then
			auraAnchor.CFrame = CFrame.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
		end

		local targetGround, _ = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 11 * s, 20 * s)
		local targetChest = targetGround + Vector3.new(0, 3.0 * s, 0)

		-- 0.22s: 40-stud Canon_YujiEightfoldStar Array flush on targetGround
		if not starSpawned and elapsed >= 0.22 then
			starSpawned = true
			VFXToolkit.SpawnDecalPlate(
				folder,
				"YujiEvo2DomainBarrierFloorPlate",
				VFXAssets.Textures.Detail_YujiEvo2_DomainBarrierFloor,
				targetGround + Vector3.new(0, 0.04, 0),
				44 * s,
				MOD_SCARLET,
				0.04,
				3.25,
				0
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"YujiEightfoldStarBase",
				VFXAssets.Textures.Canon_YujiEightfoldStar,
				targetGround + Vector3.new(0, 0.06, 0),
				40 * s,
				MOD_SCARLET,
				0.04,
				3.20,
				0
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"YujiEightfoldStarGoldInner",
				VFXAssets.Textures.Canon_YujiEightfoldStar,
				targetGround + Vector3.new(0, 0.08, 0),
				32 * s,
				MOD_GOLD,
				0.10,
				3.05,
				22.5
			)
		end

		-- 0.98..2.06s: 7-Hit Supersonic Star-Blitz Black Flash Chain across all 8 star points!
		for idx, tBlitz in ipairs(blitzTimes) do
			if not blitzDone[idx] and elapsed >= tBlitz then
				blitzDone[idx] = true
				local ptA = targetGround + Vector3.new(math.cos(math.rad((idx - 1) * 135)) * 16 * s, (1.5 + (idx % 3) * 1.4) * s, math.sin(math.rad((idx - 1) * 135)) * 16 * s)
				local ptB = targetGround + Vector3.new(math.cos(math.rad(idx * 135)) * 16 * s, (2.2 + ((idx + 1) % 3) * 1.3) * s, math.sin(math.rad(idx * 135)) * 16 * s)

				-- Blinding crimson-black speed-dash trail across star vertices
				local p0 = VFXToolkit.MakeSafePart(folder, "StarBlitzA_" .. tostring(idx), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(ptA), MOD_SCARLET, Enum.Material.SmoothPlastic, 1)
				local p1 = VFXToolkit.MakeSafePart(folder, "StarBlitzB_" .. tostring(idx), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(ptA + safeUnit(ptB - ptA, Vector3.zAxis) * 0.5), MOD_SCARLET, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = p0
				local a1 = Instance.new("Attachment"); a1.Parent = p1

				for lIdx, tex in ipairs({ VFXAssets.Textures.Beam_BlackLightningCore, VFXAssets.Textures.Detail_YujiEvo2_BlitzDashLightning }) do
					local bm = Instance.new("Beam")
					bm.Attachment0 = a0
					bm.Attachment1 = a1
					bm.Texture = tex
					bm.TextureMode = Enum.TextureMode.Stretch
					bm.Width0 = (if lIdx == 1 then 3.4 else 3.2) * s
					bm.Width1 = 0.6 * s
					bm.Color = ColorSequence.new(if lIdx == 1 then MOD_SCARLET else MOD_GOLD, MOD_OBSIDIAN)
					bm.Brightness = 4.2
					bm.LightEmission = 0.82
					bm.FaceCamera = true
					bm.Parent = p0
					session.TrackBeam(bm)
				end
				TweenService:Create(p1, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = ptB,
				}):Play()
				Debris:AddItem(p0, 0.36)
				Debris:AddItem(p1, 0.36)

				local accentCol = if (idx % 2 == 1) then MOD_GOLD else MOD_SCARLET
				spawnBlackFlashCoreBurst(folder, targetChest + Vector3.new(0, (idx % 2) * 0.8 * s, 0), s, "EightfoldBlitz_" .. tostring(idx), accentCol, 0.68, 8)
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.18, 0), VFXAssets.Textures.Ptc_WindPressureRing, 1, {
					Name = "EightfoldBlitzGroundRing_" .. tostring(idx),
					Color = ColorSequence.new(accentCol, MOD_SCARLET),
					Size = NumberSequence.new(3.0 * s, 14.5 * s),
					Speed = NumberRange.new(0.2, 0.6),
					Lifetime = NumberRange.new(0.22, 0.30),
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = 0.78,
					Brightness = 3.6,
					AnchorCFrame = CFrame.lookAt(targetGround + Vector3.new(0, 0.18, 0), targetGround + Vector3.new(0, 5, 0), Vector3.zAxis),
					EmissionDirection = Enum.NormalId.Front,
				})
			end
		end

		-- 2.42s: THE 8TH BLACK FLASH — 44-STUD TOWERING BLACK-RED-GOLD LIGHTNING PILLAR!
		if not final8th and elapsed >= 2.42 then
			final8th = true
			spawnBlackFlashCoreBurst(folder, targetChest, s, "EightfoldFinal8thBF", MOD_GOLD, 1.30, 18)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, MOD_GOLD, 2.6 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 18 * s, 0)),
				VFXAssets.Textures.Detail_YujiEvo2_EightfoldSupernova,
				36 * s,
				40 * s,
				{
					Name = "YujiEvo2EightfoldSupernovaCard",
					Color = MOD_GOLD,
					DeepRimColor = MOD_SCARLET,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.68,
					EndScale = 1.35,
					SpinDegPerSec = 42,
					LifeSec = 1.25,
					StartTransparency = 0.04,
				}
			)

			-- 44-stud Towering Tornado Pillar
			local pillar = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_VortexTornado",
				Vector3.new(5.0 * s, 8.0 * s, 5.0 * s),
				CFrame.new(targetGround + Vector3.new(0, 4.0 * s, 0)),
				MOD_SCARLET,
				Enum.Material.ForceField,
				0.12,
				0.60,
				{
					CFrame = CFrame.new(targetGround + Vector3.new(0, 22.0 * s, 0)) * CFrame.Angles(0, math.rad(340), 0),
					Size = Vector3.new(14.0 * s, 44.0 * s, 14.0 * s),
				}
			)
			session.TrackHighlight(makeSafeHighlight(pillar, MOD_OBSIDIAN, 0.88, MOD_GOLD, 0.04))
			task.delay(0.62, function()
				if pillar.Parent then
					TweenService:Create(pillar, TweenInfo.new(0.45), { Transparency = 1 }):Play()
				end
			end)
			Debris:AddItem(pillar, 1.15)

			-- 4 Vertical Beam_BlackLightningCore ribbons up the pillar
			for i = 1, 4 do
				local ang = math.rad((i - 1) * 90)
				local off = Vector3.new(math.cos(ang) * 2.2 * s, 0, math.sin(ang) * 2.2 * s)
				local bP = VFXToolkit.MakeSafePart(folder, "PillarRibBase_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround + off), MOD_SCARLET, Enum.Material.SmoothPlastic, 1)
				local tP = VFXToolkit.MakeSafePart(folder, "PillarRibTop_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround + off + Vector3.new(0, 44 * s, 0)), MOD_SCARLET, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = bP
				local a1 = Instance.new("Attachment"); a1.Parent = tP
				local bm = Instance.new("Beam")
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = VFXAssets.Textures.Beam_BlackLightningCore
				bm.TextureMode = Enum.TextureMode.Wrap
				bm.TextureSpeed = 6.5
				bm.Width0 = 3.6 * s
				bm.Width1 = 2.4 * s
				bm.Color = ColorSequence.new(MOD_GOLD, MOD_SCARLET)
				bm.Brightness = 4.2
				bm.LightEmission = 0.82
				bm.FaceCamera = true
				bm.Parent = bP
				session.TrackBeam(bm)
				Debris:AddItem(bP, 0.90)
				Debris:AddItem(tP, 0.90)
			end

			-- 14 branching Beam_LightningJagged forks tearing 34 studs outward
			for i = 1, 14 do
				local ang = math.rad((i - 1) * (360 / 14))
				local forkEnd = targetGround + Vector3.new(math.cos(ang) * 34 * s, (8 + (i % 4) * 6) * s, math.sin(ang) * 34 * s)
				VFXToolkit.SpawnLightningArcs(folder, targetChest, forkEnd, {
					ArcCount = 1,
					Color = if (i % 2 == 1) then MOD_SCARLET else MOD_GOLD,
					CoreColor = MOD_OBSIDIAN,
					Width = 1.55 * s,
					Jitter = 2.8 * s,
					LifeSec = 0.48,
					IsBlackCore = true,
				})
			end

			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 20 * s,
				PrimaryColor = MOD_SCARLET,
				SecondaryColor = MOD_GOLD,
				LifeSec = 1.25,
				RockCount = 12,
				LightningCount = 10,
				PlumeHeight = 40 * s,
			})
		end
	end)
end

-- ============================================================================
-- Exported JJK Wave 2A Skill Specs (Auto-loaded by UnitSkillVFXEngine)
-- ============================================================================
local JJK_Wave2A: { SkillModuleSpec } = {
	{
		UnitId = "JJK_Yuji",
		Duration = YUJI_DURATION,
		ComputePose = computeYujiPose,
		PlayVFX = playYujiVFX,
	},
	{
		UnitId = "JJK_Yuji_Evo",
		Duration = YUJI_EVO_DURATION,
		ComputePose = computeYujiEvoPose,
		PlayVFX = playYujiEvoVFX,
	},
	{
		UnitId = "JJK_Yuji_Evo2",
		Duration = YUJI_EVO2_DURATION,
		ComputePose = computeYujiEvo2Pose,
		PlayVFX = playYujiEvo2VFX,
	},
}

return JJK_Wave2A
