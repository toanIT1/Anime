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

local MIWA_DURATION = 2.40
local MIWA_EVO_DURATION = 2.90
local PANDA_DURATION = 2.50

-- 3-Tier Vivid Daylight Palettes
local MAKI_DEEP_CRIMSON = Color3.fromRGB(140, 12, 24)
local MAKI_DARK_CONTRAST = Color3.fromRGB(115, 8, 18)
local MAKI_VIVID_RED = Color3.fromRGB(235, 32, 48)
local MAKI_STEEL_SILVER = Color3.fromRGB(225, 238, 250)

local SOK_DEEP_JADE = Color3.fromRGB(8, 95, 78)
local SOK_VIVID_EMERALD = Color3.fromRGB(22, 235, 175)
local SOK_ICE_SILVER = Color3.fromRGB(220, 255, 248)

local PANDA_DEEP_BRONZE = Color3.fromRGB(95, 42, 6)
local PANDA_VIVID_AMBER = Color3.fromRGB(255, 165, 18)
local PANDA_SHOCK_YELLOW = Color3.fromRGB(255, 242, 165)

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

local function applyMeshTexture(part: BasePart, texId: string?)
	if texId and part:IsA("MeshPart") then
		pcall(function()
			(part :: MeshPart).TextureID = texId
		end)
	end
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

local FALLBACK_HAND_OFFSETS: { [string]: Vector3 } = {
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
	local off = FALLBACK_HAND_OFFSETS[partName] or Vector3.zero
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

	function session.Start(onFrame: (elapsed: number, dt: number, rig: RigSample, floorY: number) -> ())
		task.delay(duration + 1.35, teardown)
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
	prefix: string
): Part
	local holder = VFXToolkit.MakeSafePart(
		session.Folder,
		prefix .. "_Anchor",
		Enum.PartType.Block,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(originPos),
		innerColor,
		Enum.Material.SmoothPlastic,
		1
	)
	local halfH = 3.2 * scaleUnit
	local outerTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.16, 0.14),
		NumberSequenceKeypoint.new(0.78, 0.20),
		NumberSequenceKeypoint.new(1, 1),
	})
	local innerTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.16),
		NumberSequenceKeypoint.new(0.75, 0.24),
		NumberSequenceKeypoint.new(1, 1),
	})

	local configs = {
		{ Sub = "Outer", Angles = { 0, 60, 120 }, Col = outerColor, LightEm = 0.24, Bright = 2.5, Trans = outerTrans, W0 = 3.1, W1 = 3.9, Rad = 1.85 },
		{ Sub = "Inner", Angles = { 30, 90, 150 }, Col = innerColor, LightEm = 0.78, Bright = 3.8, Trans = innerTrans, W0 = 2.4, W1 = 3.2, Rad = 1.62 },
	}
	for _, layer in ipairs(configs) do
		for i, deg in ipairs(layer.Angles) do
			local ang = math.rad(deg)
			local rOff = Vector3.new(math.cos(ang), 0, math.sin(ang)) * (layer.Rad * scaleUnit)
			local a0 = Instance.new("Attachment")
			a0.Position = rOff + Vector3.new(0, -halfH * 0.50, 0)
			a0.Parent = holder
			local a1 = Instance.new("Attachment")
			a1.Position = rOff + Vector3.new(0, halfH * 1.12, 0)
			a1.Parent = holder

			local bm = Instance.new("Beam")
			bm.Name = string.format("%s_%s_%d", prefix, layer.Sub, i)
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.Texture = VFXAssets.Textures.FX_AuraVerticalFlow
			bm.TextureMode = Enum.TextureMode.Wrap
			bm.TextureLength = 6
			bm.TextureSpeed = 3.4
			bm.Width0 = layer.W0 * scaleUnit
			bm.Width1 = layer.W1 * scaleUnit
			bm.Segments = 6
			bm.Brightness = layer.Bright
			bm.LightEmission = math.min(layer.LightEm, MAX_LIGHT_EMISSION)
			bm.LightInfluence = 0
			bm.Color = ColorSequence.new(layer.Col)
			bm.Transparency = layer.Trans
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
	-- Deep contrast base ring/arc
	VFXToolkit.EmitSpriteBurst(parent, pos, texId, 1, {
		Name = namePrefix .. "_Deep",
		Color = ColorSequence.new(mainCol, deepCol),
		Size = NumberSequence.new(size0 * 1.06, size1 * 1.06),
		Speed = NumberRange.new(0.2, 0.6),
		Lifetime = NumberRange.new(life, life + 0.05),
		SpreadAngle = Vector2.zero,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LightEmission = 0.22,
		Brightness = 2.4,
		RotSpeed = NumberRange.new(-rSpd * 0.7, rSpd * 0.7),
		AnchorCFrame = orientCF,
		EmissionDirection = Enum.NormalId.Front,
	})
	-- Vivid Sakuga energy layer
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
		Brightness = 3.6,
		RotSpeed = NumberRange.new(-rSpd, rSpd),
		AnchorCFrame = orientCF,
		EmissionDirection = Enum.NormalId.Front,
	})
end

-- ============================================================================
-- UNIT 1: JJK_Miwa — Maki Zenin (Playful Cloud: Three-Section Tempest | 2.40s)
-- ============================================================================
local MAKI_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- Phase 1 (0.00-0.45s): Low predatory sprint dash + Playful Cloud twirl
	{
		Time = 0.22,
		HoverY = 0,
		LungeZ = 2.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.45, 0),
			Root = Vector3.new(-26, -10, 0),
			Waist = Vector3.new(-26, 22, 0),
			Neck = Vector3.new(22, -12, 0),
			RightShoulder = Vector3.new(-28, -26, 24),
			RightElbow = Vector3.new(64, 0, 0),
			RightWrist = Vector3.new(12, -24, 18),
			LeftShoulder = Vector3.new(38, -22, -14),
			LeftElbow = Vector3.new(54, 0, 0),
			LeftHip = Vector3.new(42, 6, -6),
			LeftKnee = Vector3.new(-58, 0, 0),
			LeftAnkle = Vector3.new(18, 0, 0),
			RightHip = Vector3.new(-32, -8, 8),
			RightKnee = Vector3.new(-42, 0, 0),
			RightAnkle = Vector3.new(14, 0, 0),
		}),
	},
	-- Hit 1 Windup (0.45s): Coiled +55 deg right torso twist
	{
		Time = 0.45,
		HoverY = 0,
		LungeZ = 2.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.46, 0),
			Root = Vector3.new(-16, 18, 0),
			Waist = Vector3.new(-14, 37, 0),
			Neck = Vector3.new(16, -42, 0),
			RightShoulder = Vector3.new(42, -78, 36),
			RightElbow = Vector3.new(34, 0, 0),
			RightWrist = Vector3.new(10, -32, 0),
			LeftShoulder = Vector3.new(48, 28, -22),
			LeftElbow = Vector3.new(58, 0, 0),
			LeftHip = Vector3.new(44, 10, -8),
			LeftKnee = Vector3.new(-56, 0, 0),
			LeftAnkle = Vector3.new(16, 0, 0),
			RightHip = Vector3.new(-30, -10, 8),
			RightKnee = Vector3.new(-38, 0, 0),
			RightAnkle = Vector3.new(14, 0, 0),
		}),
	},
	-- Hit 1 Follow-Through (0.64s): Explosive 140 deg whip -> -52 deg left
	{
		Time = 0.64,
		HoverY = 0,
		LungeZ = 2.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.42, 0),
			Root = Vector3.new(-14, -20, 0),
			Waist = Vector3.new(-12, -32, 0),
			Neck = Vector3.new(14, 42, 0),
			RightShoulder = Vector3.new(82, 54, -28),
			RightElbow = Vector3.new(14, 0, 0),
			RightWrist = Vector3.new(8, 36, 0),
			LeftShoulder = Vector3.new(-24, -18, -28),
			LeftElbow = Vector3.new(46, 0, 0),
			LeftHip = Vector3.new(40, 8, -8),
			LeftKnee = Vector3.new(-52, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightHip = Vector3.new(-32, -8, 8),
			RightKnee = Vector3.new(-34, 0, 0),
			RightAnkle = Vector3.new(12, 0, 0),
		}),
	},
	-- Hold Hit 1 end briefly for crisp whip snap (0.82s)
	{
		Time = 0.82,
		HoverY = 0,
		LungeZ = 2.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.42, 0),
			Root = Vector3.new(-14, -20, 0),
			Waist = Vector3.new(-12, -32, 0),
			Neck = Vector3.new(14, 42, 0),
			RightShoulder = Vector3.new(78, 56, -24),
			RightElbow = Vector3.new(18, 0, 0),
			RightWrist = Vector3.new(6, 38, 0),
			LeftShoulder = Vector3.new(-20, -18, -26),
			LeftElbow = Vector3.new(44, 0, 0),
			LeftHip = Vector3.new(40, 8, -8),
			LeftKnee = Vector3.new(-52, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightHip = Vector3.new(-32, -8, 8),
			RightKnee = Vector3.new(-34, 0, 0),
			RightAnkle = Vector3.new(12, 0, 0),
		}),
	},
	-- Hit 2 Backhand Whip (1.06s): Explosive -52 -> +62 deg whip left-to-right
	{
		Time = 1.06,
		HoverY = 0,
		LungeZ = 2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.44, 0),
			Root = Vector3.new(-16, 24, 0),
			Waist = Vector3.new(-12, 38, 0),
			Neck = Vector3.new(14, -46, 0),
			RightShoulder = Vector3.new(86, -68, 22),
			RightElbow = Vector3.new(10, 0, 0),
			RightWrist = Vector3.new(-8, -42, 0),
			LeftShoulder = Vector3.new(36, 24, -18),
			LeftElbow = Vector3.new(52, 0, 0),
			LeftHip = Vector3.new(44, 8, -8),
			LeftKnee = Vector3.new(-54, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightHip = Vector3.new(-32, -10, 10),
			RightKnee = Vector3.new(-36, 0, 0),
			RightAnkle = Vector3.new(14, 0, 0),
		}),
	},
	-- Phase 3 Vault Peak (1.50s): HoverY = +3.6, both hands overhead gripping Playful Cloud back
	{
		Time = 1.50,
		HoverY = 3.6,
		LungeZ = 2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(14, 0, 0),
			Waist = Vector3.new(24, 0, 0),
			Neck = Vector3.new(-22, 0, 0),
			RightShoulder = Vector3.new(152, 14, 10),
			RightElbow = Vector3.new(32, 0, 0),
			RightWrist = Vector3.new(18, 0, 0),
			LeftShoulder = Vector3.new(152, -14, -10),
			LeftElbow = Vector3.new(32, 0, 0),
			LeftWrist = Vector3.new(18, 0, 0),
			LeftHip = Vector3.new(46, 6, -6),
			LeftKnee = Vector3.new(-68, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightHip = Vector3.new(-18, -6, 6),
			RightKnee = Vector3.new(-48, 0, 0),
			RightAnkle = Vector3.new(14, 0, 0),
		}),
	},
	-- Phase 3 Crush Slam Impact (1.68s): Driven violently onto target ground
	{
		Time = 1.68,
		HoverY = 0,
		LungeZ = 2.9,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.52, 0),
			Root = Vector3.new(-22, 0, 0),
			Waist = Vector3.new(-32, 0, 0),
			Neck = Vector3.new(24, 0, 0),
			RightShoulder = Vector3.new(28, -14, 6),
			RightElbow = Vector3.new(16, 0, 0),
			RightWrist = Vector3.new(-22, 0, 0),
			LeftShoulder = Vector3.new(28, 14, -6),
			LeftElbow = Vector3.new(16, 0, 0),
			LeftWrist = Vector3.new(-22, 0, 0),
			LeftHip = Vector3.new(48, 8, -8),
			LeftKnee = Vector3.new(-62, 0, 0),
			LeftAnkle = Vector3.new(16, 0, 0),
			RightHip = Vector3.new(-34, -8, 8),
			RightKnee = Vector3.new(-38, 0, 0),
			RightAnkle = Vector3.new(14, 0, 0),
		}),
	},
	-- Hold impact shock briefly (1.88s)
	{
		Time = 1.88,
		HoverY = 0,
		LungeZ = 2.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.45, 0),
			Root = Vector3.new(-18, 0, 0),
			Waist = Vector3.new(-26, 0, 0),
			Neck = Vector3.new(20, 0, 0),
			RightShoulder = Vector3.new(34, -12, 8),
			RightElbow = Vector3.new(24, 0, 0),
			LeftShoulder = Vector3.new(34, 12, -8),
			LeftElbow = Vector3.new(24, 0, 0),
			LeftHip = Vector3.new(42, 8, -8),
			LeftKnee = Vector3.new(-54, 0, 0),
			RightHip = Vector3.new(-28, -8, 8),
			RightKnee = Vector3.new(-32, 0, 0),
		}),
	},
	-- Phase 4 Shoulder Rest Recovery (2.08s -> blends cleanly to Neutral by 2.40s)
	{
		Time = 2.08,
		HoverY = 0,
		LungeZ = 1.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.10, 0),
			Waist = Vector3.new(4, -10, 0),
			Neck = Vector3.new(-4, 10, 0),
			RightShoulder = Vector3.new(48, -18, 24),
			RightElbow = Vector3.new(88, 0, 0),
			LeftShoulder = Vector3.new(8, 0, -14),
			LeftElbow = Vector3.new(18, 0, 0),
		}),
	},
	{
		Time = MIWA_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeMakiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(MAKI_KEYFRAMES, elapsed, dur > 0 and dur or MIWA_DURATION, rigScale)
end

local function buildPlayfulCloudVisual(session: any, initCF: CFrame, scaleUnit: number)
	local folder = session.Folder
	local segParts: { BasePart } = {}
	local linkRings: { BasePart } = {}

	local segLen = 2.15 * scaleUnit
	local segDia = 0.24 * scaleUnit
	for i = 1, 3 do
		local rod = VFXToolkit.MakeSafePart(
			folder,
			"PlayfulCloudRod_" .. tostring(i),
			Enum.PartType.Cylinder,
			Vector3.new(segLen, segDia, segDia),
			initCF,
			MAKI_VIVID_RED,
			Enum.Material.SmoothPlastic,
			0.02
		)
		local tipBand = makeSafeHighlight(rod, MAKI_VIVID_RED, 0.88, MAKI_STEEL_SILVER, 0.22)
		session.TrackHighlight(tipBand)
		table.insert(segParts, rod)
	end
	for i = 1, 2 do
		local ring = VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_ShockRing",
			Vector3.new(0.46 * scaleUnit, 0.14 * scaleUnit, 0.46 * scaleUnit),
			initCF,
			MAKI_STEEL_SILVER,
			Enum.Material.SmoothPlastic,
			0.08
		)
		table.insert(linkRings, ring)
	end

	-- Circular spinning crimson-silver SlashRibbon wind loop around twirling staff
	local loopAnchor = VFXToolkit.MakeSafePart(
		folder,
		"PlayfulCloudRibbonLoop",
		Enum.PartType.Ball,
		Vector3.new(0.15, 0.15, 0.15),
		initCF,
		MAKI_VIVID_RED,
		Enum.Material.SmoothPlastic,
		1
	)
	local attA = Instance.new("Attachment")
	attA.Position = Vector3.new(0, 0, -2.6 * scaleUnit)
	attA.Parent = loopAnchor
	local attB = Instance.new("Attachment")
	attB.Position = Vector3.new(0, 0, 2.6 * scaleUnit)
	attB.Parent = loopAnchor
	local ribbon = Instance.new("Beam")
	ribbon.Name = "PlayfulCloudSpinRibbon"
	ribbon.Attachment0 = attA
	ribbon.Attachment1 = attB
	ribbon.Texture = VFXAssets.Textures.Beam_SlashRibbon
	ribbon.TextureMode = Enum.TextureMode.Wrap
	ribbon.TextureLength = 6
	ribbon.TextureSpeed = 7.5
	ribbon.Width0 = 1.6 * scaleUnit
	ribbon.Width1 = 1.6 * scaleUnit
	ribbon.Segments = 14
	ribbon.CurveSize0 = 2.4 * scaleUnit
	ribbon.CurveSize1 = -2.4 * scaleUnit
	ribbon.Brightness = 3.6
	ribbon.LightEmission = 0.78
	ribbon.LightInfluence = 0
	ribbon.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, MAKI_STEEL_SILVER),
		ColorSequenceKeypoint.new(0.45, MAKI_VIVID_RED),
		ColorSequenceKeypoint.new(1, MAKI_DEEP_CRIMSON),
	})
	ribbon.Transparency = NumberSequence.new(0.06)
	ribbon.Parent = loopAnchor
	session.TrackBeam(ribbon)

	return {
		Update = function(handCF: CFrame, elapsed: number)
			local isTwirling = elapsed < 0.45
			local isSlamming = elapsed >= 1.25 and elapsed <= 1.88
			local spinCF = if isTwirling
				then CFrame.Angles(elapsed * 18.0, elapsed * 6.0, 0)
				elseif isSlamming then CFrame.Angles(math.rad(-25), 0, 0)
				else CFrame.identity
			local staffCF = handCF * spinCF

			if loopAnchor.Parent then
				loopAnchor.CFrame = staffCF * CFrame.Angles(0, elapsed * 14, 0)
				ribbon.Enabled = elapsed < 1.88
			end

			-- Cylinder axis is X in Roblox, so rotate +90 on Y to align segments along Z (or gentle 3-section angle)
			local baseRot = CFrame.Angles(0, math.pi * 0.5, 0)
			if segParts[1].Parent then
				segParts[1].CFrame = staffCF * CFrame.new(0, 0, -2.30 * scaleUnit) * CFrame.Angles(0, math.rad(16), 0) * baseRot
			end
			if segParts[2].Parent then
				segParts[2].CFrame = staffCF * baseRot
			end
			if segParts[3].Parent then
				segParts[3].CFrame = staffCF * CFrame.new(0, 0, 2.30 * scaleUnit) * CFrame.Angles(0, math.rad(-16), 0) * baseRot
			end
			if linkRings[1].Parent then
				linkRings[1].CFrame = staffCF * CFrame.new(0, 0, -1.15 * scaleUnit) * CFrame.Angles(math.rad(90), 0, 0)
			end
			if linkRings[2].Parent then
				linkRings[2].CFrame = staffCF * CFrame.new(0, 0, 1.15 * scaleUnit) * CFrame.Angles(math.rad(90), 0, 0)
			end
		end,
		FadeOut = function()
			ribbon.Enabled = false
			for _, rod in ipairs(segParts) do
				if rod.Parent then
					TweenService:Create(rod, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end
			for _, ring in ipairs(linkRings) do
				if ring.Parent then
					TweenService:Create(ring, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end
		end,
	}
end

local function playMakiVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Miwa_PlayfulCloud", MIWA_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(MAKI_VIVID_RED, MAKI_DEEP_CRIMSON)

	local initHandCF = samplePartCF(ctx, "RightHand", session.InitRig, s)
	local staff = buildPlayfulCloudVisual(session, initHandCF, s)

	local didDash = false
	local didHit1 = false
	local didHit2 = false
	local didSlam = false
	local didFadeStaff = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		if elapsed < 2.15 then
			staff.Update(rHandCF, elapsed)
		elseif not didFadeStaff then
			didFadeStaff = true
			staff.FadeOut()
		end

		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 7.5 * s, 14.0 * s)

		-- 0.18s: Launch dash skid under rear boot (floorY + 0.05)
		if not didDash and elapsed >= 0.18 then
			didDash = true
			local bootPos = Vector3.new(rig.RootPos.X, curFloorY, rig.RootPos.Z) - aimDir * (0.9 * s)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MakiDashFootSkidPlate",
				VFXAssets.Textures.Detail_Maki_DashFootSkid,
				bootPos + Vector3.new(0, 0.085, 0),
				14 * s,
				MAKI_VIVID_RED,
				0.04,
				1.45,
				math.deg(math.atan2(-aimDir.X, -aimDir.Z))
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MakiLaunchSkidCrack",
				VFXAssets.Textures.Ground_CraterCrack,
				bootPos + Vector3.new(0, 0.05, 0),
				9.5 * s,
				Color3.new(1, 1, 1),
				0.08,
				1.35,
				math.deg(math.atan2(aimDir.X, aimDir.Z))
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MakiLaunchSkidGlow",
				VFXAssets.Textures.Ground_EnergyFissureGlow,
				bootPos + Vector3.new(0, 0.07, 0),
				9.5 * s,
				MAKI_VIVID_RED,
				0.10,
				1.10,
				math.deg(math.atan2(aimDir.X, aimDir.Z))
			)
			VFXToolkit.EmitSpriteBurst(folder, bootPos + Vector3.new(0, 0.08, 0), VFXAssets.Textures.Ptc_WindPressureRing, 1, {
				Name = "MakiLaunchPressureRing",
				Color = ColorSequence.new(MAKI_VIVID_RED, MAKI_DEEP_CRIMSON),
				Size = NumberSequence.new(2.8 * s, 12.5 * s),
				Speed = NumberRange.new(0.4, 1.0),
				Lifetime = NumberRange.new(0.26, 0.34),
				SpreadAngle = Vector2.zero,
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				LightEmission = 0.78,
				Brightness = 3.4,
				AnchorCFrame = CFrame.lookAt(bootPos + Vector3.new(0, 0.08, 0), bootPos + Vector3.new(0, 4, 0), Vector3.zAxis),
				EmissionDirection = Enum.NormalId.Front,
			})
			VFXToolkit.EmitSpriteBurst(folder, bootPos + Vector3.new(0, 0.45, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 6, {
				Name = "MakiLaunchDust",
				Color = ColorSequence.new(Color3.fromRGB(48, 34, 42), Color3.fromRGB(26, 22, 26)),
				Size = NumberSequence.new(1.8 * s, 4.5 * s),
				Speed = NumberRange.new(10, 20),
				Lifetime = NumberRange.new(0.32, 0.52),
				SpreadAngle = Vector2.new(65, 65),
				LightEmission = 0.06,
				Brightness = 1.0,
			})
		end

		-- Hit 1 (0.56s) & Hit 2 (0.98s): Twin Brutal Horizontal Sweeps
		if not didHit1 and elapsed >= 0.56 then
			didHit1 = true
			local spawnPos = rig.RootPos + aimDir * (2.8 * s) + Vector3.new(0, 0.25 * s, 0)
			VFXToolkit.SpawnSlashWave3D(folder, spawnPos, aimDir, {
				WideWave = true,
				Color = MAKI_VIVID_RED,
				RimColor = MAKI_STEEL_SILVER,
				Width = 11 * s,
				Range = 16 * s,
				RollDeg = 14,
				TravelSec = 0.34,
			})
			local sweepPos = Vector3.new(targetGround.X, targetGround.Y + 2.8 * s, targetGround.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(sweepPos, sweepPos + aimDir) * CFrame.Angles(math.rad(-75), 0, 0),
				VFXAssets.Textures.Detail_Maki_PlayfulCloudWhip,
				18 * s,
				14 * s,
				{
					Name = "MakiPlayfulCloudWhip_1",
					Color = MAKI_VIVID_RED,
					DeepRimColor = MAKI_DEEP_CRIMSON,
					Brightness = 4.2,
					StartScale = 0.72,
					EndScale = 1.32,
					LifeSec = 0.65,
					StartTransparency = 0.04,
				}
			)
			spawnDualContrastBurst(
				folder,
				sweepPos,
				Vector3.yAxis,
				VFXAssets.Textures.Canon_MakiPlayfulCloudArc,
				"MakiSweep1",
				MAKI_STEEL_SILVER,
				MAKI_VIVID_RED,
				MAKI_DARK_CONTRAST,
				11 * s,
				15 * s,
				0.28,
				320
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, sweepPos, MAKI_VIVID_RED, 1.35 * s)
			VFXToolkit.EmitSpriteBurst(folder, sweepPos, VFXAssets.Textures.Ptc_SparkStreak, 14, {
				Name = "MakiHit1Sparks",
				Color = ColorSequence.new(MAKI_STEEL_SILVER, MAKI_VIVID_RED),
				Size = NumberSequence.new(0.45 * s, 0),
				Speed = NumberRange.new(24, 48),
				Lifetime = NumberRange.new(0.18, 0.34),
				SpreadAngle = Vector2.new(150, 150),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				LightEmission = 0.80,
				Brightness = 3.6,
			})
		end

		if not didHit2 and elapsed >= 0.98 then
			didHit2 = true
			local spawnPos = rig.RootPos + aimDir * (2.8 * s) + Vector3.new(0, 0.25 * s, 0)
			VFXToolkit.SpawnSlashWave3D(folder, spawnPos, aimDir, {
				WideWave = true,
				Color = MAKI_DEEP_CRIMSON,
				RimColor = MAKI_STEEL_SILVER,
				Width = 11 * s,
				Range = 16 * s,
				RollDeg = -14,
				TravelSec = 0.34,
			})
			local sweepPos = Vector3.new(targetGround.X, targetGround.Y + 2.9 * s, targetGround.Z)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(sweepPos, sweepPos + aimDir) * CFrame.Angles(math.rad(-75), 0, math.rad(28)),
				VFXAssets.Textures.Detail_Maki_PlayfulCloudWhip,
				19 * s,
				15 * s,
				{
					Name = "MakiPlayfulCloudWhip_2",
					Color = MAKI_DEEP_CRIMSON,
					DeepRimColor = MAKI_STEEL_SILVER,
					Brightness = 4.2,
					StartScale = 0.74,
					EndScale = 1.34,
					LifeSec = 0.65,
					StartTransparency = 0.04,
				}
			)
			spawnDualContrastBurst(
				folder,
				sweepPos,
				Vector3.yAxis,
				VFXAssets.Textures.Canon_MakiPlayfulCloudArc,
				"MakiSweep2",
				MAKI_STEEL_SILVER,
				MAKI_VIVID_RED,
				MAKI_DARK_CONTRAST,
				11.5 * s,
				15.5 * s,
				0.28,
				-320
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, sweepPos, MAKI_VIVID_RED, 1.40 * s)
			VFXToolkit.EmitSpriteBurst(folder, sweepPos, VFXAssets.Textures.Ptc_SparkStreak, 14, {
				Name = "MakiHit2Sparks",
				Color = ColorSequence.new(MAKI_STEEL_SILVER, MAKI_VIVID_RED),
				Size = NumberSequence.new(0.45 * s, 0),
				Speed = NumberRange.new(24, 48),
				Lifetime = NumberRange.new(0.18, 0.34),
				SpreadAngle = Vector2.new(150, 150),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				LightEmission = 0.80,
				Brightness = 3.6,
			})
		end

		-- Phase 3 Slam Impact (1.66s) on targetGround
		if not didSlam and elapsed >= 1.66 then
			didSlam = true
			local hitChest = targetGround + Vector3.new(0, 3.0 * s, 0)
			local cleaveSideAxis = Vector3.new(-aimDir.Z, 0, aimDir.X)
			cleaveSideAxis = if cleaveSideAxis.Magnitude > 0.05 then cleaveSideAxis.Unit else Vector3.new(1, 0, 0)

			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(hitChest + Vector3.new(0, 4 * s, 0), targetGround + aimDir * (6 * s)),
				VFXAssets.Textures.Detail_Maki_OverheadSlamCross,
				20 * s,
				22 * s,
				{
					Name = "MakiOverheadSlamCrossCard",
					Color = MAKI_STEEL_SILVER,
					DeepRimColor = MAKI_VIVID_RED,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.72,
					EndScale = 1.28,
					LifeSec = 0.90,
					StartTransparency = 0.04,
				}
			)
			spawnDualContrastBurst(
				folder,
				hitChest,
				cleaveSideAxis,
				VFXAssets.Textures.Canon_MakiPlayfulCloudArc,
				"MakiVerticalSlamArc",
				MAKI_STEEL_SILVER,
				MAKI_VIVID_RED,
				MAKI_DARK_CONTRAST,
				12 * s,
				17 * s,
				0.34,
				260
			)
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SlashWaveWide",
				Vector3.new(12 * s, 1.1 * s, 8.5 * s),
				CFrame.lookAt(hitChest + Vector3.new(0, 4.5 * s, 0), targetGround, aimDir) * CFrame.Angles(0, 0, math.rad(90)),
				MAKI_VIVID_RED,
				Enum.Material.Neon,
				0.14,
				0.30,
				{
					CFrame = CFrame.lookAt(targetGround + Vector3.new(0, 0.5 * s, 0), targetGround - aimDir) * CFrame.Angles(0, 0, math.rad(90)),
					Size = Vector3.new(15 * s, 0.65 * s, 11 * s),
					Transparency = 1,
				}
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, hitChest, MAKI_VIVID_RED, 1.6 * s)
			VFXToolkit.SpawnCleanGroundImpact(folder, targetGround, {
				Radius = 11 * s,
				PrimaryColor = MAKI_VIVID_RED,
				SecondaryColor = MAKI_STEEL_SILVER,
				LifeSec = 1.15,
				RockCount = 8,
				WithCrater = true,
				WithScorch = true,
			})
			for idx = 1, 2 do
				local ringCol = if idx == 1 then MAKI_VIVID_RED else MAKI_DARK_CONTRAST
				local ringOrigin = targetGround + Vector3.new(0, 0.10 + (idx - 1) * 0.25, 0)
				VFXToolkit.EmitSpriteBurst(folder, ringOrigin, VFXAssets.Textures.Ptc_WindPressureRing, 1, {
					Name = "MakiSlamWindRing_" .. tostring(idx),
					Color = ColorSequence.new(MAKI_STEEL_SILVER, ringCol),
					Size = NumberSequence.new(4 * s, (18 + idx * 5) * s),
					Speed = NumberRange.new(0.5, 1.2),
					Lifetime = NumberRange.new(0.28 + idx * 0.05, 0.36 + idx * 0.05),
					SpreadAngle = Vector2.zero,
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = if idx == 1 then 0.78 else 0.26,
					Brightness = if idx == 1 then 3.6 else 2.5,
					EmitDelay = (idx - 1) * 0.06,
					AnchorCFrame = CFrame.lookAt(ringOrigin, ringOrigin + Vector3.yAxis, Vector3.zAxis),
					EmissionDirection = Enum.NormalId.Front,
				})
			end
		end
	end)
end

-- ============================================================================
-- UNIT 2: JJK_Miwa_Evo — Maki Zenin Awakened (Split Soul Katana | 2.90s)
-- ============================================================================
local MAKI_EVO_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- Phase 1 (0.00-0.58s): Zero-Cursed deep predator crouch, blade low at left hip
	{
		Time = 0.28,
		HoverY = 0,
		LungeZ = 0.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.65, 0),
			Root = Vector3.new(-20, 12, 0),
			Waist = Vector3.new(-24, 18, 0),
			Neck = Vector3.new(-24, -18, 0),
			RightShoulder = Vector3.new(42, 48, -18),
			RightElbow = Vector3.new(68, 0, 0),
			RightWrist = Vector3.new(-12, 24, -14),
			LeftShoulder = Vector3.new(32, -14, -22),
			LeftElbow = Vector3.new(48, 0, 0),
			LeftHip = Vector3.new(54, 10, -10),
			LeftKnee = Vector3.new(-74, 0, 0),
			LeftAnkle = Vector3.new(20, 0, 0),
			RightHip = Vector3.new(-28, -12, 10),
			RightKnee = Vector3.new(-46, 0, 0),
			RightAnkle = Vector3.new(16, 0, 0),
		}),
	},
	{
		Time = 0.54,
		HoverY = 0,
		LungeZ = 1.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.58, 0),
			Root = Vector3.new(-28, 8, 0),
			Waist = Vector3.new(-24, 16, 0),
			Neck = Vector3.new(20, -14, 0),
			RightShoulder = Vector3.new(36, 52, -16),
			RightElbow = Vector3.new(72, 0, 0),
			LeftShoulder = Vector3.new(-18, -12, -24),
			LeftElbow = Vector3.new(36, 0, 0),
			LeftHip = Vector3.new(48, 8, -8),
			LeftKnee = Vector3.new(-64, 0, 0),
			RightHip = Vector3.new(-32, -10, 10),
			RightKnee = Vector3.new(-38, 0, 0),
		}),
	},
	-- Phase 2 Corner A (0.76s): Diagonal rising draw-cut
	{
		Time = 0.76,
		HoverY = 0.4,
		LungeZ = 2.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.35, 0),
			Root = Vector3.new(-14, -22, 0),
			Waist = Vector3.new(-10, -34, 0),
			Neck = Vector3.new(14, 38, 0),
			RightShoulder = Vector3.new(112, -32, 28),
			RightElbow = Vector3.new(16, 0, 0),
			RightWrist = Vector3.new(16, -20, 18),
			LeftShoulder = Vector3.new(-22, -24, -28),
			LeftElbow = Vector3.new(42, 0, 0),
			LeftHip = Vector3.new(40, 8, -8),
			LeftKnee = Vector3.new(-48, 0, 0),
			RightHip = Vector3.new(-28, -8, 8),
			RightKnee = Vector3.new(-30, 0, 0),
		}),
	},
	-- Phase 2 Corner B (1.12s): Mid-air inverted reverse slash (HoverY = +2.8)
	{
		Time = 1.12,
		HoverY = 2.8,
		LungeZ = 2.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(12, 24, 14),
			Waist = Vector3.new(-10, 48, 0),
			Neck = Vector3.new(10, -48, 0),
			RightShoulder = Vector3.new(138, 28, -32),
			RightElbow = Vector3.new(18, 0, 0),
			RightWrist = Vector3.new(12, 28, -24),
			LeftShoulder = Vector3.new(42, -32, -26),
			LeftElbow = Vector3.new(48, 0, 0),
			LeftHip = Vector3.new(36, 8, -8),
			LeftKnee = Vector3.new(-58, 0, 0),
			RightHip = Vector3.new(-14, -8, 8),
			RightKnee = Vector3.new(-42, 0, 0),
		}),
	},
	-- Phase 2 Corner C (1.52s): Low sweeping finisher crouch (LungeZ = +3.0)
	{
		Time = 1.52,
		HoverY = 0,
		LungeZ = 3.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.58, 0),
			Root = Vector3.new(-18, -32, 0),
			Waist = Vector3.new(-16, -42, 0),
			Neck = Vector3.new(18, 52, 0),
			RightShoulder = Vector3.new(74, 62, -22),
			RightElbow = Vector3.new(12, 0, 0),
			RightWrist = Vector3.new(6, 34, 0),
			LeftShoulder = Vector3.new(-26, -18, -28),
			LeftElbow = Vector3.new(44, 0, 0),
			LeftHip = Vector3.new(48, 8, -8),
			LeftKnee = Vector3.new(-62, 0, 0),
			RightHip = Vector3.new(-34, -8, 8),
			RightKnee = Vector3.new(-38, 0, 0),
		}),
	},
	-- Phase 3 Iai Freeze (1.82s) -> Sharp Katana Wrist Flick (1.96s)
	{
		Time = 1.82,
		HoverY = 0,
		LungeZ = 2.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.48, 0),
			Root = Vector3.new(-12, 16, 0),
			Waist = Vector3.new(-12, 14, 0),
			Neck = Vector3.new(14, -22, 0),
			RightShoulder = Vector3.new(46, -42, 22),
			RightElbow = Vector3.new(34, 0, 0),
			RightWrist = Vector3.new(8, -12, -10),
			LeftShoulder = Vector3.new(18, 12, -22),
			LeftElbow = Vector3.new(48, 0, 0),
			LeftHip = Vector3.new(40, 8, -8),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightHip = Vector3.new(-26, -8, 8),
			RightKnee = Vector3.new(-32, 0, 0),
		}),
	},
	{
		Time = 1.96,
		HoverY = 0,
		LungeZ = 2.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.44, 0),
			Root = Vector3.new(-10, 18, 0),
			Waist = Vector3.new(-10, 14, 0),
			Neck = Vector3.new(12, -22, 0),
			RightShoulder = Vector3.new(54, -58, 34),
			RightElbow = Vector3.new(18, 0, 0),
			RightWrist = Vector3.new(25, -45, 52),
			LeftShoulder = Vector3.new(18, 12, -22),
			LeftElbow = Vector3.new(48, 0, 0),
			LeftHip = Vector3.new(38, 8, -8),
			LeftKnee = Vector3.new(-48, 0, 0),
			RightHip = Vector3.new(-24, -8, 8),
			RightKnee = Vector3.new(-28, 0, 0),
		}),
	},
	-- Hold cool post-flick stance until 2.38s
	{
		Time = 2.38,
		HoverY = 0,
		LungeZ = 2.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.30, 0),
			Root = Vector3.new(-6, 12, 0),
			Waist = Vector3.new(-6, 10, 0),
			Neck = Vector3.new(8, -18, 0),
			RightShoulder = Vector3.new(36, 36, -14),
			RightElbow = Vector3.new(72, 0, 0),
			LeftShoulder = Vector3.new(16, 10, -16),
			LeftElbow = Vector3.new(38, 0, 0),
		}),
	},
	{
		Time = MIWA_EVO_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeMakiEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(MAKI_EVO_KEYFRAMES, elapsed, dur > 0 and dur or MIWA_EVO_DURATION, rigScale)
end

local function buildSplitSoulKatana(session: any, initCF: CFrame, scaleUnit: number)
	local folder = session.Folder
	local bladeLen = 4.8 * scaleUnit
	local spine = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_EnergyBlade",
		Vector3.new(0.22 * scaleUnit, bladeLen, 0.42 * scaleUnit),
		initCF,
		Color3.fromRGB(22, 28, 30),
		Enum.Material.SmoothPlastic,
		0.02
	)
	local edge = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_EnergyBlade",
		Vector3.new(0.28 * scaleUnit, bladeLen * 1.02, 0.48 * scaleUnit),
		initCF,
		SOK_VIVID_EMERALD,
		Enum.Material.ForceField,
		0.14
	)
	session.TrackHighlight(makeSafeHighlight(edge, SOK_VIVID_EMERALD, 0.88, SOK_ICE_SILVER, 0.08))

	return {
		Update = function(handCF: CFrame)
			local katCF = handCF * CFrame.new(0, 0.1 * scaleUnit, -bladeLen * 0.45) * CFrame.Angles(math.rad(-82), 0, 0)
			if spine.Parent then
				spine.CFrame = katCF
			end
			if edge.Parent then
				edge.CFrame = katCF * CFrame.new(0, 0.04 * scaleUnit, -0.02 * scaleUnit)
			end
		end,
		FadeOut = function()
			for _, part in ipairs({ spine, edge }) do
				if part.Parent then
					TweenService:Create(part, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end
		end,
	}
end

local function spawnTriangleEdgeCut(
	session: any,
	pA: Vector3,
	pB: Vector3,
	scaleUnit: number
): ({ Beam }, Part)
	local holder = VFXToolkit.MakeSafePart(
		session.Folder,
		"SplitSoulEdgeHolder",
		Enum.PartType.Block,
		Vector3.new(0.15, 0.15, 0.15),
		CFrame.identity,
		SOK_VIVID_EMERALD,
		Enum.Material.SmoothPlastic,
		1
	)
	local a0 = Instance.new("Attachment")
	a0.WorldPosition = pA
	a0.Parent = holder
	local a1 = Instance.new("Attachment")
	a1.WorldPosition = pB
	a1.Parent = holder

	-- Deep jade shadow ribbon + vivid icy-emerald edge beam suspended in 3D space
	local deepBm = Instance.new("Beam")
	deepBm.Name = "SplitSoulEdgeDeep"
	deepBm.Attachment0 = a0
	deepBm.Attachment1 = a1
	deepBm.Texture = VFXAssets.Textures.Beam_SlashRibbon
	deepBm.TextureMode = Enum.TextureMode.Stretch
	deepBm.TextureLength = 1
	deepBm.Width0 = 1.05 * scaleUnit
	deepBm.Width1 = 1.05 * scaleUnit
	deepBm.FaceCamera = true
	deepBm.Segments = 8
	deepBm.Brightness = 2.6
	deepBm.LightEmission = 0.24
	deepBm.LightInfluence = 0
	deepBm.Color = ColorSequence.new(SOK_DEEP_JADE, SOK_VIVID_EMERALD)
	deepBm.Transparency = NumberSequence.new(0.06)
	deepBm.Parent = holder
	session.TrackBeam(deepBm)

	local brightBm = Instance.new("Beam")
	brightBm.Name = "SplitSoulEdgeBright"
	brightBm.Attachment0 = a0
	brightBm.Attachment1 = a1
	brightBm.Texture = VFXAssets.Textures.Beam_SlashRibbon
	brightBm.TextureMode = Enum.TextureMode.Stretch
	brightBm.TextureLength = 1
	brightBm.Width0 = 0.75 * scaleUnit
	brightBm.Width1 = 0.75 * scaleUnit
	brightBm.FaceCamera = true
	brightBm.Segments = 8
	brightBm.Brightness = 4.0
	brightBm.LightEmission = 0.80
	brightBm.LightInfluence = 0
	brightBm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, SOK_ICE_SILVER),
		ColorSequenceKeypoint.new(0.45, SOK_VIVID_EMERALD),
		ColorSequenceKeypoint.new(1, SOK_DEEP_JADE),
	})
	brightBm.Transparency = NumberSequence.new(0.02)
	brightBm.Parent = holder
	session.TrackBeam(brightBm)

	local edgeVec = pB - pA
	local edgeDir = safeUnit(edgeVec, Vector3.new(0, 0, -1))
	local midPt = (pA + pB) * 0.5
	local crescent = VFXToolkit.SpawnVFXMesh(
		session.Folder,
		"Mesh_SlashCrescent",
		Vector3.new(6.8 * scaleUnit, 0.45 * scaleUnit, 4.4 * scaleUnit),
		CFrame.lookAt(midPt, midPt + edgeDir),
		SOK_VIVID_EMERALD,
		Enum.Material.Neon,
		0.14,
		0.28,
		{
			CFrame = CFrame.lookAt(pB, pB + edgeDir),
			Size = Vector3.new(8.2 * scaleUnit, 0.28 * scaleUnit, 5.2 * scaleUnit),
			Transparency = 1,
		}
	)
	session.TrackHighlight(makeSafeHighlight(crescent, SOK_VIVID_EMERALD, 0.88, SOK_DEEP_JADE, 0.08))

	VFXToolkit.EmitSpriteBurst(session.Folder, pA, VFXAssets.Textures.Ptc_SparkStreak, 12, {
		Name = "SplitSoulDashStreaks",
		Color = ColorSequence.new(SOK_ICE_SILVER, SOK_VIVID_EMERALD),
		Size = NumberSequence.new(0.42 * scaleUnit, 0),
		Speed = NumberRange.new(32, 56),
		Lifetime = NumberRange.new(0.16, 0.28),
		SpreadAngle = Vector2.new(18, 18),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 0.80,
		Brightness = 3.8,
		AnchorCFrame = CFrame.lookAt(pA, pB),
		EmissionDirection = Enum.NormalId.Front,
	})
	VFXToolkit.SpawnSakugaHitFlash(session.Folder, pB, SOK_VIVID_EMERALD, 1.10 * scaleUnit)

	return { deepBm, brightBm }, holder
end

local function playMakiEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_MiwaEvo_SplitSoul", MIWA_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(SOK_VIVID_EMERALD, SOK_DEEP_JADE)

	local initHandCF = samplePartCF(ctx, "RightHand", session.InitRig, s)
	local katana = buildSplitSoulKatana(session, initHandCF, s)

	local cageBeams: { Beam } = {}
	local groundTriDeep: Part? = nil
	local groundTriMain: Part? = nil
	local triVerts: { Vector3 } = {}

	local didImplode = false
	local didSonicDash = false
	local didCorner1 = false
	local didCorner2 = false
	local didCorner3 = false
	local didShatterFlick = false
	local didFadeKatana = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		if elapsed < 2.55 then
			katana.Update(rHandCF)
		elseif not didFadeKatana then
			didFadeKatana = true
			katana.FadeOut()
		end

		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 8.5 * s, 16.0 * s)

		if #triVerts == 0 then
			local triRadius = 10.5 * s
			local chestY = targetGround.Y + 3.2 * s
			local baseYaw = math.atan2(aimDir.Z, aimDir.X) + math.pi
			for k = 1, 3 do
				local a = baseYaw + ((k - 1) / 3) * (math.pi * 2)
				table.insert(triVerts, Vector3.new(
					targetGround.X + math.cos(a) * triRadius,
					chestY,
					targetGround.Z + math.sin(a) * triRadius
				))
			end
		end

		-- 0.30s: Zero-Cursed crouch air implosion under boots
		if not didImplode and elapsed >= 0.30 then
			didImplode = true
			local footP = Vector3.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MakiEvoImplodeCrack",
				VFXAssets.Textures.Ground_CraterCrack,
				footP + Vector3.new(0, 0.04, 0),
				10.5 * s,
				Color3.new(1, 1, 1),
				0.06,
				1.35,
				math.random(0, 360)
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MakiEvoImplodeGlow",
				VFXAssets.Textures.Ground_EnergyFissureGlow,
				footP + Vector3.new(0, 0.06, 0),
				10.5 * s,
				SOK_VIVID_EMERALD,
				0.06,
				1.10,
				math.random(0, 360)
			)
			VFXToolkit.EmitSpriteBurst(folder, footP + Vector3.new(0, 0.10, 0), VFXAssets.Textures.Ptc_WindPressureRing, 1, {
				Name = "MakiEvoContractWind",
				Color = ColorSequence.new(SOK_ICE_SILVER, SOK_VIVID_EMERALD),
				Size = NumberSequence.new(12.0 * s, 1.8 * s),
				Speed = NumberRange.new(0.2, 0.6),
				Lifetime = NumberRange.new(0.20, 0.26),
				SpreadAngle = Vector2.zero,
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				LightEmission = 0.78,
				Brightness = 3.5,
				AnchorCFrame = CFrame.lookAt(footP + Vector3.new(0, 0.10, 0), footP + Vector3.new(0, 4, 0), Vector3.zAxis),
				EmissionDirection = Enum.NormalId.Front,
			})
			VFXToolkit.EmitSpriteBurst(folder, footP + Vector3.new(0, 0.35, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 6, {
				Name = "MakiEvoCrouchDust",
				Color = ColorSequence.new(Color3.fromRGB(28, 46, 44), Color3.fromRGB(16, 22, 22)),
				Size = NumberSequence.new(1.6 * s, 4.4 * s),
				Speed = NumberRange.new(9, 18),
				Lifetime = NumberRange.new(0.28, 0.46),
				SpreadAngle = Vector2.new(80, 80),
				LightEmission = 0.06,
				Brightness = 1.0,
			})
		end

		-- 0.52s: Sonic Vanish Burst
		if not didSonicDash and elapsed >= 0.52 then
			didSonicDash = true
			local sonicPos = rig.RootPos + aimDir * (1.8 * s)
			local cone = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_WindCone",
				Vector3.new(5.5 * s, 5.5 * s, 7.5 * s),
				CFrame.lookAt(sonicPos, sonicPos + aimDir),
				SOK_VIVID_EMERALD,
				Enum.Material.ForceField,
				0.18,
				0.26,
				{
					CFrame = CFrame.lookAt(sonicPos + aimDir * (9 * s), sonicPos + aimDir * (18 * s)),
					Size = Vector3.new(8.2 * s, 8.2 * s, 9.5 * s),
					Transparency = 1,
				}
			)
			applyMeshTexture(cone, VFXAssets.Textures.FX_MeshEnergyShell)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(sonicPos, sonicPos + aimDir),
				VFXAssets.Textures.Detail_MakiEvo_SonicGhostAfterimage,
				12 * s,
				12 * s,
				{
					Name = "MakiEvoSonicGhostAfterimageCard",
					Color = SOK_ICE_SILVER,
					DeepRimColor = SOK_VIVID_EMERALD,
					CrossPlanes = true,
					Brightness = 4.0,
					StartScale = 0.75,
					EndScale = 1.28,
					TravelOffset = aimDir * (8 * s),
					LifeSec = 0.65,
					StartTransparency = 0.06,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, sonicPos, VFXAssets.Textures.Ptc_SpeedLines, 8, {
				Name = "MakiEvoSonicLines",
				Color = ColorSequence.new(SOK_ICE_SILVER, SOK_VIVID_EMERALD),
				Size = NumberSequence.new(1.4 * s, 3.6 * s),
				Speed = NumberRange.new(30, 56),
				Lifetime = NumberRange.new(0.18, 0.28),
				SpreadAngle = Vector2.new(16, 16),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				LightEmission = 0.78,
				Brightness = 3.8,
				AnchorCFrame = CFrame.lookAt(sonicPos, sonicPos + aimDir),
				EmissionDirection = Enum.NormalId.Front,
			})
		end

		-- Corner 1 (0.62s) + stamp ground Canon_SplitSoulTriangle
		if not didCorner1 and elapsed >= 0.62 then
			didCorner1 = true
			local beams, _ = spawnTriangleEdgeCut(session, triVerts[1], triVerts[2], s)
			for _, bm in ipairs(beams) do table.insert(cageBeams, bm) end
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(targetGround + Vector3.new(0, 7 * s, 0), targetGround + aimDir * (10 * s)),
				VFXAssets.Textures.Detail_MakiEvo_SplitSoulBlade,
				14 * s,
				22 * s,
				{
					Name = "MakiEvoSplitSoulBladeCard",
					Color = SOK_ICE_SILVER,
					DeepRimColor = SOK_VIVID_EMERALD,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.76,
					EndScale = 1.22,
					LifeSec = 1.25,
					StartTransparency = 0.04,
				}
			)

			local triDiameter = 22 * s
			groundTriDeep = VFXToolkit.SpawnDecalPlate(
				folder,
				"SplitSoulTriangleShadow",
				VFXAssets.Textures.Canon_SplitSoulTriangle,
				targetGround + Vector3.new(0, 0.04, 0),
				triDiameter * 1.04,
				SOK_DEEP_JADE,
				0.10,
				1.60,
				0
			)
			groundTriMain = VFXToolkit.SpawnDecalPlate(
				folder,
				"SplitSoulTriangleMain",
				VFXAssets.Textures.Canon_SplitSoulTriangle,
				targetGround + Vector3.new(0, 0.06, 0),
				triDiameter,
				SOK_VIVID_EMERALD,
				0.04,
				1.55,
				0
			)
		end

		if groundTriMain and groundTriMain.Parent and elapsed < 1.92 then
			local spinCF = CFrame.Angles(0, elapsed * 0.45, 0)
			groundTriMain.CFrame = CFrame.new(targetGround + Vector3.new(0, 0.06, 0)) * spinCF
			if groundTriDeep and groundTriDeep.Parent then
				groundTriDeep.CFrame = CFrame.new(targetGround + Vector3.new(0, 0.04, 0)) * spinCF
			end
		end

		-- Corner 2 (1.00s)
		if not didCorner2 and elapsed >= 1.00 then
			didCorner2 = true
			local beams, _ = spawnTriangleEdgeCut(session, triVerts[2], triVerts[3], s)
			for _, bm in ipairs(beams) do table.insert(cageBeams, bm) end
		end

		-- Corner 3 (1.38s) locks the full 3D triangle cage
		if not didCorner3 and elapsed >= 1.38 then
			didCorner3 = true
			local beams, _ = spawnTriangleEdgeCut(session, triVerts[3], triVerts[1], s)
			for _, bm in ipairs(beams) do table.insert(cageBeams, bm) end
		end

		-- 1.92s: Wrist flick -> all 3 triangle cage edges flare & shatter inward into AnimeDetonation
		if not didShatterFlick and elapsed >= 1.92 then
			didShatterFlick = true
			for _, bm in ipairs(cageBeams) do
				if bm.Parent then
					bm.Width0 = 1.65 * s
					bm.Width1 = 1.65 * s
					bm.Brightness = 4.0
					bm.Color = ColorSequence.new(SOK_ICE_SILVER, SOK_VIVID_EMERALD)
				end
			end
			task.delay(0.12, function()
				for _, bm in ipairs(cageBeams) do
					if bm.Parent then
						bm.Enabled = false
					end
				end
			end)

			local targetChest = targetGround + Vector3.new(0, 3.2 * s, 0)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetChest + Vector3.new(0, 4 * s, 0)),
				VFXAssets.Textures.Detail_MakiEvo_SoulShatterBurst,
				26 * s,
				26 * s,
				{
					Name = "MakiEvoSoulShatterBurstCard",
					Color = SOK_VIVID_EMERALD,
					DeepRimColor = SOK_DEEP_JADE,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.65,
					EndScale = 1.38,
					SpinDegPerSec = 48,
					LifeSec = 1.05,
					StartTransparency = 0.04,
				}
			)
			spawnDualContrastBurst(
				folder,
				targetChest,
				aimDir,
				VFXAssets.Textures.Canon_SplitSoulTriangle,
				"SplitSoulFinalTriangle",
				SOK_ICE_SILVER,
				SOK_VIVID_EMERALD,
				SOK_DEEP_JADE,
				6.5 * s,
				18.0 * s,
				0.34,
				180
			)
			VFXToolkit.EmitSpriteBurst(folder, targetChest, VFXAssets.Textures.Canon_ShrineCleaveGrid, 2, {
				Name = "SplitSoulCleaveGridBurst",
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, SOK_ICE_SILVER),
					ColorSequenceKeypoint.new(0.45, SOK_VIVID_EMERALD),
					ColorSequenceKeypoint.new(1, SOK_DEEP_JADE),
				}),
				Size = NumberSequence.new(6.0 * s, 18.0 * s),
				Speed = NumberRange.new(0.4, 1.2),
				Lifetime = NumberRange.new(0.26, 0.34),
				SpreadAngle = Vector2.new(15, 15),
				LightEmission = 0.80,
				Brightness = 4.0,
				RotSpeed = NumberRange.new(-160, 160),
			})
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 12 * s,
				PrimaryColor = SOK_VIVID_EMERALD,
				SecondaryColor = SOK_ICE_SILVER,
				LifeSec = 1.10,
				RockCount = 8,
				LightningCount = 5,
				PlumeHeight = 20 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 3: JJK_Panda — Panda (Gorilla Mode: Unblockable Drumming Beat | 2.50s)
-- ============================================================================
local PANDA_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- Beat 1 right fist thumps chest (0.22s)
	{
		Time = 0.22,
		HoverY = 0,
		LungeZ = 0.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.35, 0),
			Root = Vector3.new(6, 0, 0),
			Waist = Vector3.new(18, 6, 0),
			Neck = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(54, 42, -24),
			RightElbow = Vector3.new(118, 0, 0),
			RightWrist = Vector3.new(0, 16, 0),
			LeftShoulder = Vector3.new(18, -16, -26),
			LeftElbow = Vector3.new(44, 0, 0),
			LeftHip = Vector3.new(24, 10, -14),
			LeftKnee = Vector3.new(-28, 0, 0),
			LeftAnkle = Vector3.new(8, 0, 0),
			RightHip = Vector3.new(-18, -10, 14),
			RightKnee = Vector3.new(-22, 0, 0),
			RightAnkle = Vector3.new(8, 0, 0),
		}),
	},
	-- Beat 2 left fist thumps chest (0.46s)
	{
		Time = 0.46,
		HoverY = 0,
		LungeZ = 0.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.35, 0),
			Root = Vector3.new(8, 0, 0),
			Waist = Vector3.new(20, -6, 0),
			Neck = Vector3.new(-16, 0, 0),
			RightShoulder = Vector3.new(22, 16, 28),
			RightElbow = Vector3.new(46, 0, 0),
			LeftShoulder = Vector3.new(54, -42, 24),
			LeftElbow = Vector3.new(118, 0, 0),
			LeftWrist = Vector3.new(0, -16, 0),
			LeftHip = Vector3.new(24, 10, -14),
			LeftKnee = Vector3.new(-28, 0, 0),
			RightHip = Vector3.new(-18, -10, 14),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
	},
	-- Phase 2 Gorilla Leap Peak (0.98s): HoverY = +3.2, both giant fists raised overhead
	{
		Time = 0.98,
		HoverY = 3.2,
		LungeZ = 2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(16, 0, 0),
			Waist = Vector3.new(22, 0, 0),
			Neck = Vector3.new(-20, 0, 0),
			RightShoulder = Vector3.new(158, 12, 16),
			RightElbow = Vector3.new(28, 0, 0),
			LeftShoulder = Vector3.new(158, -12, -16),
			LeftElbow = Vector3.new(28, 0, 0),
			LeftHip = Vector3.new(44, 8, -12),
			LeftKnee = Vector3.new(-62, 0, 0),
			RightHip = Vector3.new(-20, -8, 12),
			RightKnee = Vector3.new(-48, 0, 0),
		}),
	},
	-- Phase 2 Twin-Fist Seismic Pound Impact (1.26s)
	{
		Time = 1.26,
		HoverY = 0,
		LungeZ = 3.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.52, 0),
			Root = Vector3.new(-20, 0, 0),
			Waist = Vector3.new(-34, 0, 0),
			Neck = Vector3.new(24, 0, 0),
			RightShoulder = Vector3.new(38, -18, -10),
			RightElbow = Vector3.new(20, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
			LeftShoulder = Vector3.new(38, 18, 10),
			LeftElbow = Vector3.new(20, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			LeftHip = Vector3.new(46, 10, -14),
			LeftKnee = Vector3.new(-58, 0, 0),
			LeftAnkle = Vector3.new(14, 0, 0),
			RightHip = Vector3.new(-28, -10, 14),
			RightKnee = Vector3.new(-34, 0, 0),
			RightAnkle = Vector3.new(12, 0, 0),
		}),
	},
	-- Phase 3 Drumming Reverberation hold (1.88s)
	{
		Time = 1.88,
		HoverY = 0,
		LungeZ = 2.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.44, 0),
			Root = Vector3.new(-14, 0, 0),
			Waist = Vector3.new(-24, 0, 0),
			Neck = Vector3.new(18, 0, 0),
			RightShoulder = Vector3.new(44, -14, -8),
			RightElbow = Vector3.new(26, 0, 0),
			LeftShoulder = Vector3.new(44, 14, 8),
			LeftElbow = Vector3.new(26, 0, 0),
			LeftHip = Vector3.new(40, 10, -12),
			LeftKnee = Vector3.new(-50, 0, 0),
			RightHip = Vector3.new(-24, -10, 12),
			RightKnee = Vector3.new(-28, 0, 0),
		}),
	},
	-- Phase 4 Solid Brawler Guard Recovery (2.18s -> blends cleanly to Neutral by 2.50s)
	{
		Time = 2.18,
		HoverY = 0,
		LungeZ = 1.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.16, 0),
			Waist = Vector3.new(-8, 0, 0),
			Neck = Vector3.new(8, 0, 0),
			RightShoulder = Vector3.new(54, -22, 10),
			RightElbow = Vector3.new(68, 0, 0),
			LeftShoulder = Vector3.new(54, 22, -10),
			LeftElbow = Vector3.new(68, 0, 0),
		}),
	},
	{
		Time = PANDA_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computePandaPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	local pose, hoverY, lungeZ = VFXToolkit.EvaluatePoseTimeline(PANDA_KEYFRAMES, elapsed, dur > 0 and dur or PANDA_DURATION, rigScale)
	-- Add rhythmic chest-beat / drumming seismic tremor during Phase 3 cascade
	if elapsed >= 1.28 and elapsed <= 1.92 then
		local vib = math.sin(elapsed * 58) * 1.6
		local rot = CFrame.Angles(math.rad(vib), 0, 0)
		pose.Waist *= rot
		pose.RightShoulder *= rot
		pose.LeftShoulder *= rot
	end
	return pose, hoverY, lungeZ
end

local function spawnPandaChestThump(session: any, chestPos: Vector3, groundPos: Vector3, aimDir: Vector3, scaleUnit: number, isFirst: boolean)
	local folder = session.Folder
	spawnDualContrastBurst(
		folder,
		chestPos,
		aimDir,
		VFXAssets.Textures.Canon_PandaDrummingWave,
		if isFirst then "PandaChestBeat1" else "PandaChestBeat2",
		PANDA_SHOCK_YELLOW,
		PANDA_VIVID_AMBER,
		PANDA_DEEP_BRONZE,
		2.8 * scaleUnit,
		11.5 * scaleUnit,
		0.32,
		220
	)
	VFXToolkit.SpawnDecalPlate(
		folder,
		if isFirst then "PandaStompCrack1" else "PandaStompCrack2",
		VFXAssets.Textures.Ground_CraterCrack,
		groundPos + Vector3.new(0, 0.04, 0),
		9.5 * scaleUnit,
		Color3.new(1, 1, 1),
		0.08,
		1.45,
		math.random(0, 360)
	)
	VFXToolkit.SpawnDecalPlate(
		folder,
		if isFirst then "PandaStompGlow1" else "PandaStompGlow2",
		VFXAssets.Textures.Ground_EnergyFissureGlow,
		groundPos + Vector3.new(0, 0.06, 0),
		9.5 * scaleUnit,
		PANDA_VIVID_AMBER,
		0.08,
		1.20,
		math.random(0, 360)
	)
end

local function playPandaVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Panda_DrummingBeat", PANDA_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(PANDA_VIVID_AMBER, PANDA_DEEP_BRONZE)

	local auraHolder: Part? = nil
	local gauntlets: { BasePart } = {}

	local didAura = false
	local didBeat1 = false
	local didBeat2 = false
	local didGauntlets = false
	local didFadeGauntlets = false
	local beatTriggers = { false, false, false, false }
	local BEAT_TIMES = { 1.28, 1.44, 1.60, 1.78 }

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 7.0 * s, 14.0 * s)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		local lHandCF = samplePartCF(ctx, "LeftHand", rig, s)
		local chestPos = samplePartCF(ctx, "UpperTorso", rig, s).Position

		-- 0.16s: Spawn dual-layer Gorilla Beast Aura (FX_AuraVerticalFlow)
		if not didAura and elapsed >= 0.16 then
			didAura = true
			auraHolder = createDualLayerVerticalAura(
				session,
				Vector3.new(rig.RootPos.X, curFloorY + 2.4 * s, rig.RootPos.Z),
				s,
				PANDA_DEEP_BRONZE,
				PANDA_VIVID_AMBER,
				"PandaBeastAura"
			)
		end
		if auraHolder and auraHolder.Parent then
			if elapsed < 2.05 then
				auraHolder.CFrame = CFrame.new(rig.RootPos.X, curFloorY + 2.4 * s, rig.RootPos.Z) * CFrame.Angles(0, elapsed * 2.0, 0)
			else
				auraHolder:Destroy()
				auraHolder = nil
			end
		end

		-- Double chest beat (0.22s & 0.46s)
		if not didBeat1 and elapsed >= 0.22 then
			didBeat1 = true
			spawnPandaChestThump(session, chestPos, Vector3.new(rig.RootPos.X, curFloorY, rig.RootPos.Z), aimDir, s, true)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(chestPos + aimDir * (1.2 * s), chestPos + aimDir * (10 * s)),
				VFXAssets.Textures.Detail_Panda_ChestBeatPulse,
				10 * s,
				10 * s,
				{
					Name = "PandaChestBeatPulse_1",
					Color = PANDA_SHOCK_YELLOW,
					DeepRimColor = PANDA_VIVID_AMBER,
					Brightness = 4.2,
					StartScale = 0.60,
					EndScale = 1.35,
					SpinDegPerSec = 85,
					LifeSec = 0.42,
					StartTransparency = 0.04,
				}
			)
		end
		if not didBeat2 and elapsed >= 0.46 then
			didBeat2 = true
			spawnPandaChestThump(session, chestPos, Vector3.new(rig.RootPos.X, curFloorY, rig.RootPos.Z), aimDir, s, false)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(chestPos + aimDir * (1.2 * s), chestPos + aimDir * (10 * s)),
				VFXAssets.Textures.Detail_Panda_ChestBeatPulse,
				11.5 * s,
				11.5 * s,
				{
					Name = "PandaChestBeatPulse_2",
					Color = PANDA_VIVID_AMBER,
					DeepRimColor = PANDA_DEEP_BRONZE,
					Brightness = 4.2,
					StartScale = 0.65,
					EndScale = 1.40,
					SpinDegPerSec = -90,
					LifeSec = 0.44,
					StartTransparency = 0.04,
				}
			)
		end

		-- Twin Mesh_GiantFist energy gauntlets (0.60s -> 1.95s, native 0.64:1.0:0.52 Y-long axis tilted -90X forward)
		if not didGauntlets and elapsed >= 0.60 then
			didGauntlets = true
			for sideIdx, hCF in ipairs({ rHandCF, lHandCF }) do
				local fist = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_GiantFist",
					Vector3.new(2.30 * s, 3.60 * s, 1.87 * s),
					hCF * CFrame.new(0, 0, -0.35 * s) * CFrame.Angles(math.rad(-90), 0, 0),
					PANDA_VIVID_AMBER,
					Enum.Material.ForceField,
					0.16
				)
				applyMeshTexture(fist, VFXAssets.Textures.FX_MeshEnergyShell)
				session.TrackHighlight(makeSafeHighlight(fist, PANDA_VIVID_AMBER, 0.88, PANDA_DEEP_BRONZE, 0.06))
				gauntlets[sideIdx] = fist
			end
		end
		if didGauntlets and not didFadeGauntlets then
			if elapsed < 1.95 then
				local pulse = 1 + math.sin(elapsed * 26) * 0.08
				local fSize = Vector3.new(2.30 * s, 3.60 * s, 1.87 * s) * pulse
				if gauntlets[1] and gauntlets[1].Parent then
					gauntlets[1].CFrame = rHandCF * CFrame.new(0, 0, -0.35 * s) * CFrame.Angles(math.rad(-90), 0, 0)
					gauntlets[1].Size = fSize
				end
				if gauntlets[2] and gauntlets[2].Parent then
					gauntlets[2].CFrame = lHandCF * CFrame.new(0, 0, -0.35 * s) * CFrame.Angles(math.rad(-90), 0, 0)
					gauntlets[2].Size = fSize
				end
			else
				didFadeGauntlets = true
				for _, g in ipairs(gauntlets) do
					if g.Parent then
						TweenService:Create(g, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Size = Vector3.new(0.2, 0.2, 0.2),
							Transparency = 1,
						}):Play()
					end
				end
			end
		end

		-- Phase 3 (1.28s, 1.44s, 1.60s, 1.78s): 4-Beat Unblockable Internal Drumming Resonance Cascade
		for beatIdx, tBeat in ipairs(BEAT_TIMES) do
			if not beatTriggers[beatIdx] and elapsed >= tBeat then
				beatTriggers[beatIdx] = true
				local targetChest = targetGround + Vector3.new(0, 2.8 * s, 0)
				local beatDia = (16 + beatIdx * 7.5) * s
				local isOdd = (beatIdx % 2 == 1)
				local beatCol = if isOdd then PANDA_VIVID_AMBER else PANDA_DEEP_BRONZE

				if beatIdx == 1 then
					VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, PANDA_VIVID_AMBER, 1.5 * s)
					VFXToolkit.SpawnSakugaCard3D(
						folder,
						CFrame.new(targetGround + Vector3.new(0, 8 * s, 0)),
						VFXAssets.Textures.Detail_Panda_GorillaFistImpact,
						20 * s,
						20 * s,
						{
							Name = "PandaGorillaFistImpactCard",
							Color = PANDA_VIVID_AMBER,
							DeepRimColor = PANDA_DEEP_BRONZE,
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 0.68,
							EndScale = 1.34,
							LifeSec = 0.90,
							StartTransparency = 0.04,
						}
					)
					VFXToolkit.SpawnCleanGroundImpact(folder, targetGround, {
						Radius = 11 * s,
						PrimaryColor = PANDA_VIVID_AMBER,
						SecondaryColor = PANDA_SHOCK_YELLOW,
						LifeSec = 1.25,
						RockCount = 8,
						WithCrater = true,
						WithScorch = true,
					})
				end

				-- Flush ground Canon_PandaDrummingWave + Detail_Panda_InternalVibrationRings concentric seismic decal
				VFXToolkit.SpawnDecalPlate(
					folder,
					"PandaVibrationGround_" .. tostring(beatIdx),
					VFXAssets.Textures.Detail_Panda_InternalVibrationRings,
					targetGround + Vector3.new(0, 0.08 + beatIdx * 0.015, 0),
					beatDia * 1.15,
					beatCol,
					0.04,
					0.85,
					beatIdx * 28
				)
				VFXToolkit.SpawnDecalPlate(
					folder,
					"PandaDrummingGround_" .. tostring(beatIdx),
					VFXAssets.Textures.Canon_PandaDrummingWave,
					targetGround + Vector3.new(0, 0.06 + beatIdx * 0.015, 0),
					beatDia,
					beatCol,
					0.06,
					0.75,
					beatIdx * 35
				)
				spawnDualContrastBurst(
					folder,
					targetGround + Vector3.new(0, 0.14, 0),
					Vector3.yAxis,
					VFXAssets.Textures.Canon_PandaDrummingWave,
					"PandaDrummingWave_" .. tostring(beatIdx),
					PANDA_SHOCK_YELLOW,
					PANDA_VIVID_AMBER,
					PANDA_DEEP_BRONZE,
					6.0 * s,
					beatDia,
					0.40,
					120
				)
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(5.5 * s, 0.25 * s, 5.5 * s),
					CFrame.new(targetGround + Vector3.new(0, 0.18, 0)),
					beatCol,
					Enum.Material.Neon,
					0.10,
					0.42,
					{
						CFrame = CFrame.new(targetGround + Vector3.new(0, (1.8 + beatIdx * 0.4) * s, 0)),
						Size = Vector3.new(beatDia, 0.16 * s, beatDia),
						Transparency = 1,
					}
				)
				-- Unblockable internal reverberation ring passing straight through target's torso
				VFXToolkit.EmitSpriteBurst(folder, targetChest, VFXAssets.Textures.Ptc_WindPressureRing, 2, {
					Name = "PandaInternalReverb_" .. tostring(beatIdx),
					Color = ColorSequence.new(PANDA_SHOCK_YELLOW, beatCol),
					Size = NumberSequence.new(2.5 * s, 11.5 * s),
					Speed = NumberRange.new(12, 22),
					Lifetime = NumberRange.new(0.24, 0.34),
					SpreadAngle = Vector2.new(10, 10),
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = if isOdd then 0.78 else 0.28,
					Brightness = if isOdd then 3.6 else 2.5,
					AnchorCFrame = CFrame.lookAt(targetChest - aimDir * (1.2 * s), targetChest + aimDir * (3 * s)),
					EmissionDirection = Enum.NormalId.Front,
				})

				if beatIdx == 4 then
					VFXToolkit.SpawnSakugaCard3D(
						folder,
						CFrame.new(targetChest + Vector3.new(0, 4 * s, 0)),
						VFXAssets.Textures.Detail_Panda_InternalVibrationRings,
						24 * s,
						24 * s,
						{
							Name = "PandaInternalVibrationFinaleCard",
							Color = PANDA_SHOCK_YELLOW,
							DeepRimColor = PANDA_DEEP_BRONZE,
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 0.70,
							EndScale = 1.36,
							SpinDegPerSec = 52,
							LifeSec = 0.95,
							StartTransparency = 0.04,
						}
					)
					VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
						Radius = 11 * s,
						PrimaryColor = PANDA_VIVID_AMBER,
						SecondaryColor = PANDA_SHOCK_YELLOW,
						LifeSec = 1.0,
						RockCount = 7,
						LightningCount = 4,
						PlumeHeight = 18 * s,
					})
					-- Warm amber-gold protective shield dome pulse around Panda
					local shieldPos = Vector3.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
					local shieldDome = VFXToolkit.SpawnVFXMesh(
						folder,
						"Mesh_HalfDome",
						Vector3.new(6.8 * s, 3.6 * s, 6.8 * s),
						CFrame.new(shieldPos + Vector3.new(0, 1.8 * s, 0)),
						PANDA_VIVID_AMBER,
						Enum.Material.ForceField,
						0.45,
						0.62,
						{
							Size = Vector3.new(9.6 * s, 5.0 * s, 9.6 * s),
							CFrame = CFrame.new(shieldPos + Vector3.new(0, 2.5 * s, 0)),
							Transparency = 1,
						}
					)
					applyMeshTexture(shieldDome, VFXAssets.Textures.FX_MeshEnergyShell)
					session.TrackHighlight(makeSafeHighlight(shieldDome, PANDA_VIVID_AMBER, 0.90, PANDA_SHOCK_YELLOW, 0.14))
				end
			end
		end
	end)
end

-- ============================================================================
-- Exported JJK Wave 1A Skill Specs (Auto-loaded by UnitSkillVFXEngine)
-- ============================================================================
local JJK_Wave1A: { SkillModuleSpec } = {
	{
		UnitId = "JJK_Miwa",
		Duration = MIWA_DURATION,
		ComputePose = computeMakiPose,
		PlayVFX = playMakiVFX,
	},
	{
		UnitId = "JJK_Miwa_Evo",
		Duration = MIWA_EVO_DURATION,
		ComputePose = computeMakiEvoPose,
		PlayVFX = playMakiEvoVFX,
	},
	{
		UnitId = "JJK_Panda",
		Duration = PANDA_DURATION,
		ComputePose = computePandaPose,
		PlayVFX = playPandaVFX,
	},
}

return JJK_Wave1A
