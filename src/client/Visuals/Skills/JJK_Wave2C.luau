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

local SUKUNA_DURATION = 3.70
local SUKUNA_EVO_DURATION = 3.90
local TOJI_DURATION = 3.80

-- 3-Tier Vivid Daylight Palettes
local SUK_BLOOD_BLACK = Color3.fromRGB(16, 4, 8)
local SUK_CRIMSON = Color3.fromRGB(235, 16, 32)
local SUK_BONE_WHITE = Color3.fromRGB(255, 235, 238)

local HEIAN_VOID_BLACK = Color3.fromRGB(12, 4, 10)
local HEIAN_CRIMSON = Color3.fromRGB(245, 20, 40)
local HEIAN_DEEP_MAGMA = Color3.fromRGB(165, 28, 4)
local HEIAN_SOLAR_ORANGE = Color3.fromRGB(255, 105, 12)
local HEIAN_INCANDESCENT = Color3.fromRGB(255, 240, 175)

local TOJI_DEEP_STEEL = Color3.fromRGB(24, 30, 48)
local TOJI_GLACIAL_SILVER = Color3.fromRGB(165, 220, 255)
local TOJI_BLOOD_ACCENT = Color3.fromRGB(225, 28, 52)
local TOJI_PLATINUM = Color3.fromRGB(245, 252, 255)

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

-- ============================================================================
-- UNIT 1: JJK_Sukuna — Domain Expansion: Malevolent Shrine (3.70s)
-- ============================================================================
local SUKUNA_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-1.05s: Regal Enmaten Domain Mudra in front of chest, chin slightly lifted
	{
		Time = 0.42,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.04, 0),
			Waist = Vector3.new(6, 0, 0),
			Neck = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(64, -22, 16),
			RightElbow = Vector3.new(106, 0, 0),
			LeftShoulder = Vector3.new(64, 22, -16),
			LeftElbow = Vector3.new(106, 0, 0),
		}),
	},
	{
		Time = 0.96,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.02, 0),
			Waist = Vector3.new(8, 0, 0),
			Neck = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(66, -24, 16),
			RightElbow = Vector3.new(108, 0, 0),
			LeftShoulder = Vector3.new(66, 24, -16),
			LeftElbow = Vector3.new(108, 0, 0),
		}),
	},
	-- 1.05-2.95s: Sukuna opens BOTH arms wide in regal malice during Cleave/Dismantle storm
	{
		Time = 1.25,
		HoverY = 0.15,
		LungeZ = 0.3,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Waist = Vector3.new(10, 0, 0),
			Neck = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(42, -74, 34),
			RightElbow = Vector3.new(16, 0, 0),
			LeftShoulder = Vector3.new(42, 74, -34),
			LeftElbow = Vector3.new(16, 0, 0),
		}),
	},
	{
		Time = 2.65,
		HoverY = 0.15,
		LungeZ = 0.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Waist = Vector3.new(12, 0, 0),
			Neck = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(48, -70, 32),
			RightElbow = Vector3.new(20, 0, 0),
			LeftShoulder = Vector3.new(48, 70, -32),
			LeftElbow = Vector3.new(20, 0, 0),
		}),
	},
	{
		Time = 3.15,
		HoverY = 0,
		LungeZ = 0.1,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.02, 0),
			Waist = Vector3.new(4, 0, 0),
			RightShoulder = Vector3.new(18, -16, 14),
			LeftShoulder = Vector3.new(18, 16, -14),
		}),
	},
	{
		Time = SUKUNA_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeSukunaPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(SUKUNA_KEYFRAMES, elapsed, dur > 0 and dur or SUKUNA_DURATION, rigScale)
end

local function playSukunaVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Sukuna_MalevolentShrine", SUKUNA_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(SUK_CRIMSON, SUK_BLOOD_BLACK)

	local bloodDisc: Part? = nil
	local toriiMesh: BasePart? = nil
	local nextSalvo = 1.08
	local salvoIdx = 0
	local nextEdgeMist = 0.35
	local finalCleave = false
	local sankTorii = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, _curFloorY: number)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 12 * s, 22 * s)
		local targetChest = targetGround + Vector3.new(0, 3.0 * s, 0)

		-- 0.18s: Flood 46-stud Malevolent Blood-Water Sea flush on targetGround
		if not bloodDisc and elapsed >= 0.18 then
			bloodDisc = VFXToolkit.MakeSafePart(
				folder,
				"MalevolentBloodSeaBase",
				Enum.PartType.Cylinder,
				Vector3.new(0.08, 6.0 * s, 6.0 * s),
				CFrame.new(targetGround + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(36, 4, 10),
				Enum.Material.SmoothPlastic,
				0.10
			)
			TweenService:Create(bloodDisc, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.08, 46 * s, 46 * s),
			}):Play()

			VFXToolkit.SpawnDecalPlate(
				folder,
				"MalevolentBloodWaterRipple",
				VFXAssets.Textures.Canon_BloodWaterRipple,
				targetGround + Vector3.new(0, 0.09, 0),
				46 * s,
				SUK_CRIMSON,
				0.04,
				3.30,
				0
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"SukunaEnmatenSealFloorPlate",
				VFXAssets.Textures.Detail_Sukuna_EnmatenSealFloor,
				targetGround + Vector3.new(0, 0.11, 0),
				48 * s,
				SUK_CRIMSON,
				0.04,
				3.25,
				0
			)
		end

		if bloodDisc and bloodDisc.Parent and elapsed > 2.95 then
			local fadeU = clamp01((elapsed - 2.95) / 0.70)
			bloodDisc.Transparency = 0.10 + fadeU * 0.90
		end

		-- Dark crimson smoke hugging sea edges
		if elapsed >= 0.35 and elapsed < 2.85 and elapsed >= nextEdgeMist then
			nextEdgeMist = elapsed + 0.24
			for mIdx = 1, 2 do
				local ang = math.rad((mIdx - 1) * 180 + elapsed * 90)
				local rimPt = targetGround + Vector3.new(math.cos(ang) * 20 * s, 0.25 * s, math.sin(ang) * 20 * s)
				VFXToolkit.EmitSpriteBurst(folder, rimPt, VFXAssets.Textures.Ptc_DarkWispySmoke, 3, {
					Name = "ShrineBloodSeaMist",
					Color = ColorSequence.new(Color3.fromRGB(68, 6, 16), SUK_BLOOD_BLACK),
					Size = NumberSequence.new(4.5 * s, 10.0 * s),
					Speed = NumberRange.new(3, 9),
					Lifetime = NumberRange.new(0.45, 0.72),
					LightEmission = 0.08,
					Brightness = 1.1,
				})
			end
		end

		-- 0.55s: Towering Mesh_ShrineTorii (24x20x5) 16 studs BEHIND targetGround (away from Sukuna)
		if not toriiMesh and elapsed >= 0.55 then
			local shrinePos = targetGround + aimDir * (16 * s)
			local shrineFloor = resolveGroundGuarded(ctx, shrinePos, session.InitFloorY)
			local startCF = CFrame.lookAt(Vector3.new(shrinePos.X, shrineFloor - 14 * s, shrinePos.Z), Vector3.new(rig.RootPos.X, shrineFloor - 14 * s, rig.RootPos.Z))
			local upCF = CFrame.lookAt(Vector3.new(shrinePos.X, shrineFloor + 11.5 * s, shrinePos.Z), Vector3.new(rig.RootPos.X, shrineFloor + 11.5 * s, rig.RootPos.Z))
			local tm = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShrineTorii",
				Vector3.new(22 * s, 25 * s, 13.5 * s),
				startCF,
				Color3.fromRGB(255, 225, 225),
				Enum.Material.SmoothPlastic,
				0,
				0.52,
				{ CFrame = upCF }
			)
			session.TrackHighlight(makeSafeHighlight(tm, SUK_CRIMSON, 0.88, SUK_CRIMSON, 0.06))
			toriiMesh = tm
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(Vector3.new(shrinePos.X, shrineFloor + 14 * s, shrinePos.Z), Vector3.new(rig.RootPos.X, shrineFloor + 14 * s, rig.RootPos.Z)),
				VFXAssets.Textures.Detail_Sukuna_MalevolentShrineSilhouette,
				30 * s,
				28 * s,
				{
					Name = "SukunaMalevolentShrineSilhouetteCard",
					Color = SUK_CRIMSON,
					DeepRimColor = SUK_BLOOD_BLACK,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.65,
					EndScale = 1.15,
					LifeSec = 2.65,
					StartTransparency = 0.06,
				}
			)

			VFXToolkit.EmitSpriteBurst(folder, Vector3.new(shrinePos.X, shrineFloor + 14 * s, shrinePos.Z), VFXAssets.Textures.Ptc_CursedAuraFlame, 10, {
				Name = "ShrineToriiEaveFlame",
				Color = ColorSequence.new(SUK_CRIMSON, SUK_BLOOD_BLACK),
				Size = NumberSequence.new(3.5 * s, 8.0 * s),
				Speed = NumberRange.new(4, 12),
				Lifetime = NumberRange.new(0.55, 0.90),
				LightEmission = 0.78,
				Brightness = 3.8,
			})
		end

		if toriiMesh and toriiMesh.Parent and not sankTorii and elapsed >= 2.95 then
			sankTorii = true
			TweenService:Create(toriiMesh, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = toriiMesh.CFrame * CFrame.new(0, -21 * s, 0),
				Transparency = 1,
			}):Play()
		end

		-- 1.08-2.60s: RELENTLESS 360° CLEAVE & DISMANTLE STORM every 0.11s!
		if elapsed >= nextSalvo and elapsed <= 2.60 and salvoIdx < 16 then
			nextSalvo = elapsed + 0.11
			salvoIdx += 1
			local ang = math.rad(salvoIdx * 137.5)
			local slashDir = Vector3.new(math.cos(ang), 0, math.sin(ang)).Unit
			local hitPos = targetGround + Vector3.new(math.cos(ang + 1.2) * (salvoIdx % 4) * 2.2 * s, (1.4 + (salvoIdx % 3) * 1.4) * s, math.sin(ang + 1.2) * (salvoIdx % 4) * 2.2 * s)
			local slashOrigin = hitPos - slashDir * (8.5 * s)

			VFXToolkit.SpawnSlashWave3D(folder, slashOrigin, slashDir, {
				WideWave = (salvoIdx % 3 == 0),
				Color = SUK_CRIMSON,
				RimColor = SUK_BONE_WHITE,
				Width = (11 + (salvoIdx % 4) * 1.8) * s,
				Range = 17 * s,
				RollDeg = ((salvoIdx % 2 == 0) and 38 or -42),
				TravelSec = 0.24,
				WithSpaceTear = (salvoIdx % 2 == 1),
			})
			if salvoIdx % 2 == 0 then
				VFXToolkit.SpawnSakugaCard3D(
					folder,
					CFrame.lookAt(hitPos, hitPos + slashDir) * CFrame.Angles(0, 0, math.rad(salvoIdx * 35)),
					VFXAssets.Textures.Detail_Sukuna_InvisibleCleaveArcs,
					18 * s,
					18 * s,
					{
						Name = "SukunaInvisibleCleave_" .. tostring(salvoIdx),
						Color = SUK_BONE_WHITE,
						DeepRimColor = SUK_CRIMSON,
						CrossPlanes = true,
						Brightness = 4.2,
						StartScale = 0.72,
						EndScale = 1.32,
						LifeSec = 0.36,
						StartTransparency = 0.04,
					}
				)
				spawnDualContrastBurst(
					folder,
					hitPos,
					slashDir,
					VFXAssets.Textures.Canon_ShrineCleaveGrid,
					"ShrineCleaveSalvo_" .. tostring(salvoIdx),
					SUK_BONE_WHITE,
					SUK_CRIMSON,
					SUK_BLOOD_BLACK,
					4.5 * s,
					(16 + (salvoIdx % 4) * 2) * s,
					0.28,
					260
				)
				VFXToolkit.SpawnLightningArcs(folder, hitPos - slashDir * 6 * s, hitPos + slashDir * 6 * s, {
					ArcCount = 1,
					Color = SUK_CRIMSON,
					CoreColor = SUK_BLOOD_BLACK,
					Width = 1.0 * s,
					Jitter = 1.6 * s,
					LifeSec = 0.20,
					IsBlackCore = true,
				})
			else
				VFXToolkit.EmitSpriteBurst(folder, hitPos, VFXAssets.Textures.Ptc_CrescentSlash2D, 2, {
					Name = "ShrineCrescentFlash_" .. tostring(salvoIdx),
					Color = ColorSequence.new(SUK_BONE_WHITE, SUK_CRIMSON),
					Size = NumberSequence.new(4.0 * s, 14.0 * s),
					Speed = NumberRange.new(2, 8),
					Lifetime = NumberRange.new(0.14, 0.22),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
			end
			if salvoIdx % 3 == 1 then
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.6 * s, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 3, {
					Name = "ShrineShredMist",
					Color = ColorSequence.new(Color3.fromRGB(95, 22, 32), Color3.fromRGB(28, 12, 16)),
					Size = NumberSequence.new(3.2 * s, 7.5 * s),
					Speed = NumberRange.new(12, 24),
					Lifetime = NumberRange.new(0.32, 0.52),
					LightEmission = 0.14,
					Brightness = 1.4,
				})
			end
		end

		-- 2.65s: Final Sovereign 360° Cleave + Detonation
		if not finalCleave and elapsed >= 2.65 then
			finalCleave = true
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SlashWaveWide",
				Vector3.new(12 * s, 0.8 * s, 12 * s),
				CFrame.new(targetChest),
				SUK_CRIMSON,
				Enum.Material.Neon,
				0.10,
				0.34,
				{
					CFrame = CFrame.new(targetChest) * CFrame.Angles(0, math.rad(190), 0),
					Size = Vector3.new(40 * s, 0.5 * s, 40 * s),
					Transparency = 1,
				}
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, SUK_CRIMSON, 2.4 * s)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 18 * s,
				PrimaryColor = SUK_CRIMSON,
				SecondaryColor = Color3.fromRGB(255, 220, 225),
				LifeSec = 1.15,
				RockCount = 10,
				LightningCount = 8,
				PlumeHeight = 32 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 2: JJK_Sukuna_Evo — World Cutting Slash -> Kamino Fuga (3.90s)
-- ============================================================================
local SUKUNA_EVO_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- Act 1 (0.00-1.18s): Levitate +2.4 -> Point Forward -> Cold Wide Diagonal World Cutting Slash (0.68s)
	{
		Time = 0.42,
		HoverY = 2.4,
		LungeZ = 0.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Waist = Vector3.new(8, -26, 0),
			Neck = Vector3.new(-6, 26, 0),
			RightShoulder = Vector3.new(118, -48, 28),
			RightElbow = Vector3.new(28, 0, 0),
			LeftShoulder = Vector3.new(18, 18, -16),
			LeftElbow = Vector3.new(36, 0, 0),
			LeftHip = Vector3.new(24, 6, -6),
			LeftKnee = Vector3.new(-42, 0, 0),
			RightHip = Vector3.new(6, -4, 6),
			RightKnee = Vector3.new(-18, 0, 0),
		}),
	},
	{
		Time = 0.70,
		HoverY = 2.4,
		LungeZ = 1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(-8, 22, 0),
			Waist = Vector3.new(-12, 34, 0),
			Neck = Vector3.new(10, -48, 0),
			RightShoulder = Vector3.new(68, 52, -26),
			RightElbow = Vector3.new(10, 0, 0),
			LeftShoulder = Vector3.new(-14, -14, -20),
			LeftElbow = Vector3.new(36, 0, 0),
		}),
	},
	-- Act 2 (1.18-2.32s): "OPEN. FUGA." Sideways bow draw (Waist yaw -75 deg, left holds bow, right draws arrow)
	{
		Time = 1.48,
		HoverY = 2.6,
		LungeZ = 1.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(0, -42, 0),
			Waist = Vector3.new(4, -33, 0),
			Neck = Vector3.new(-4, 72, 0),
			LeftShoulder = Vector3.new(90, 58, -18),
			LeftElbow = Vector3.new(8, 0, 0),
			RightShoulder = Vector3.new(92, -32, 22),
			RightElbow = Vector3.new(98, 0, 0),
			LeftHip = Vector3.new(28, 6, -6),
			LeftKnee = Vector3.new(-44, 0, 0),
		}),
	},
	{
		Time = 2.15,
		HoverY = 2.8,
		LungeZ = 1.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(0, -44, 0),
			Waist = Vector3.new(6, -34, 0),
			Neck = Vector3.new(-6, 74, 0),
			LeftShoulder = Vector3.new(92, 62, -16),
			LeftElbow = Vector3.new(6, 0, 0),
			RightShoulder = Vector3.new(96, -54, 24),
			RightElbow = Vector3.new(112, 0, 0),
		}),
	},
	-- Act 3 (2.32s Release -> 3.45s Thermobaric Furnace Hold)
	{
		Time = 2.40,
		HoverY = 2.8,
		LungeZ = 1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(6, -38, 0),
			Waist = Vector3.new(8, -28, 0),
			Neck = Vector3.new(-8, 64, 0),
			LeftShoulder = Vector3.new(94, 58, -14),
			LeftElbow = Vector3.new(6, 0, 0),
			RightShoulder = Vector3.new(72, -74, 34),
			RightElbow = Vector3.new(24, 0, 0),
		}),
	},
	{
		Time = 3.35,
		HoverY = 1.2,
		LungeZ = 0.5,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Waist = Vector3.new(4, -10, 0),
			RightShoulder = Vector3.new(28, -18, 18),
			LeftShoulder = Vector3.new(28, 18, -18),
		}),
	},
	{
		Time = SUKUNA_EVO_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeSukunaEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(SUKUNA_EVO_KEYFRAMES, elapsed, dur > 0 and dur or SUKUNA_EVO_DURATION, rigScale)
end

local function playSukunaEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_SukunaEvo_KaminoFuga", SUKUNA_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(HEIAN_CRIMSON, HEIAN_VOID_BLACK)

	local didWCS = false
	local bowSpawned = false
	local flameAura: Part? = nil
	local bowMesh: BasePart? = nil
	local arrowMesh: BasePart? = nil
	local releasedArrow = false
	local didFugaBoom = false
	local nextBowSparks = 1.28

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 14 * s, 26 * s)
		local targetChest = targetGround + Vector3.new(0, 3.0 * s, 0)
		local lHandCF = samplePartCF(ctx, "LeftHand", rig, s)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)

		-- Act 1 (0.68s): WORLD CUTTING SLASH (48-stud Mesh_SpaceTear + Beam_SlashRibbon + Canon_ShrineCleaveGrid + FX_SpaceShatter)
		if not didWCS and elapsed >= 0.68 then
			didWCS = true
			local tearCF = CFrame.lookAt(targetChest, targetChest + aimDir) * CFrame.Angles(0, 0, math.rad(-32))
			local tear = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SpaceTear",
				Vector3.new(2.4 * s, 1.4 * s, 48 * s),
				tearCF,
				HEIAN_VOID_BLACK,
				Enum.Material.SmoothPlastic,
				0.04,
				0.48,
				{
					Size = Vector3.new(4.2 * s, 0.4 * s, 52 * s),
					Transparency = 1,
				}
			)
			session.TrackHighlight(makeSafeHighlight(tear, HEIAN_CRIMSON, 0.88, SUK_BONE_WHITE, 0.04))
			Debris:AddItem(tear, 0.55)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(targetChest, targetChest + aimDir) * CFrame.Angles(0, 0, math.rad(-32)),
				VFXAssets.Textures.Detail_SukunaEvo_WorldSlashTear,
				36 * s,
				14 * s,
				{
					Name = "SukunaEvoWorldSlashTearCard",
					Color = HEIAN_CRIMSON,
					DeepRimColor = HEIAN_VOID_BLACK,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.75,
					EndScale = 1.32,
					LifeSec = 0.78,
					StartTransparency = 0.04,
				}
			)

			VFXToolkit.SpawnSlashWave3D(folder, rig.RootPos + aimDir * (3.0 * s), aimDir, {
				WideWave = true,
				Color = HEIAN_CRIMSON,
				RimColor = SUK_BONE_WHITE,
				Width = 18 * s,
				Range = 28 * s,
				RollDeg = -32,
				TravelSec = 0.38,
				WithSpaceTear = true,
			})
			spawnDualContrastBurst(
				folder,
				targetChest,
				aimDir,
				VFXAssets.Textures.Canon_ShrineCleaveGrid,
				"WorldCuttingGrid",
				SUK_BONE_WHITE,
				HEIAN_CRIMSON,
				HEIAN_VOID_BLACK,
				8.0 * s,
				26.0 * s,
				0.46,
				180
			)
			spawnDualContrastBurst(
				folder,
				targetChest,
				aimDir,
				VFXAssets.Textures.FX_SpaceShatter,
				"WorldCuttingSpaceCrack",
				SUK_BONE_WHITE,
				HEIAN_CRIMSON,
				HEIAN_VOID_BLACK,
				6.0 * s,
				18.0 * s,
				0.55,
				35
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, HEIAN_CRIMSON, 2.2 * s)
		end

		-- Act 2 (1.22s): "OPEN. FUGA." Summon Mesh_FlameBow & Mesh_FlameArrow + Solar-Orange Aura
		if not bowSpawned and elapsed >= 1.22 then
			bowSpawned = true
			flameAura = createDualLayerVerticalAura(
				session,
				Vector3.new(rig.RootPos.X, curFloorY, rig.RootPos.Z),
				s,
				HEIAN_DEEP_MAGMA,
				HEIAN_SOLAR_ORANGE,
				3.1,
				2.1,
				"SukunaFugaAura"
			)

			local bMesh = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_FlameBow",
				Vector3.new(2.2 * s, 7.2 * s, 0.65 * s),
				CFrame.lookAt(lHandCF.Position + aimDir * (1.2 * s), targetChest) * CFrame.Angles(0, math.rad(90), 0),
				HEIAN_SOLAR_ORANGE,
				Enum.Material.ForceField,
				0.15
			)
			session.TrackHighlight(makeSafeHighlight(bMesh, HEIAN_SOLAR_ORANGE, 0.88, HEIAN_INCANDESCENT, 0.04))
			bowMesh = bMesh

			local aMesh = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_FlameArrow",
				Vector3.new(1.1 * s, 1.2 * s, 6.8 * s),
				CFrame.lookAt(rHandCF.Position, targetChest),
				HEIAN_INCANDESCENT,
				Enum.Material.ForceField,
				0.14
			)
			session.TrackHighlight(makeSafeHighlight(aMesh, HEIAN_SOLAR_ORANGE, 0.88, HEIAN_DEEP_MAGMA, 0.04))
			arrowMesh = aMesh
			-- Bow + arrow oriented with +X pointing forward along aimDir
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.fromMatrix(lHandCF.Position + aimDir * (2.8 * s), aimDir, Vector3.yAxis),
				VFXAssets.Textures.Detail_SukunaEvo_FugaFlameBowArrow,
				14 * s,
				14 * s,
				{
					Name = "SukunaEvoFugaFlameBowArrowCard",
					Color = HEIAN_SOLAR_ORANGE,
					DeepRimColor = HEIAN_INCANDESCENT,
					Brightness = 4.2,
					StartScale = 0.75,
					EndScale = 1.18,
					LifeSec = 1.15,
					StartTransparency = 0.04,
				}
			)
		end

		if flameAura and flameAura.Parent then
			flameAura.CFrame = CFrame.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
		end

		-- Hold/aim Bow cleanly ahead of LeftHand & draw Arrow back until release at 2.32s
		if bowMesh and bowMesh.Parent and elapsed < 2.55 then
			local bowPos = lHandCF.Position + aimDir * (1.2 * s)
			bowMesh.CFrame = CFrame.lookAt(bowPos, targetChest) * CFrame.Angles(0, math.rad(90), 0)
		end
		if arrowMesh and arrowMesh.Parent and not releasedArrow then
			local drawProgress = clamp01((elapsed - 1.22) / 0.95)
			local tipAnchor = lHandCF.Position + aimDir * (2.6 * s)
			local drawCenter = tipAnchor - aimDir * (2.4 * s * drawProgress)
			arrowMesh.CFrame = CFrame.lookAt(drawCenter, targetChest)
			if elapsed >= nextBowSparks then
				nextBowSparks = elapsed + 0.14
				local arrowTip = drawCenter + aimDir * (3.2 * s)
				VFXToolkit.EmitSpriteBurst(folder, arrowTip, VFXAssets.Textures.Ptc_MuzzleFlareSpikes, 1, {
					Name = "FugaArrowTipFlare",
					Color = ColorSequence.new(HEIAN_INCANDESCENT, HEIAN_SOLAR_ORANGE),
					Size = NumberSequence.new(1.4 * s, 4.2 * s),
					Speed = NumberRange.new(0.2, 0.8),
					Lifetime = NumberRange.new(0.14, 0.22),
					LightEmission = 0.82,
					Brightness = 4.2,
				})
				VFXToolkit.EmitSpriteBurst(folder, rig.RootPos, VFXAssets.Textures.Ptc_AnimeFireTongue, 5, {
					Name = "FugaAuraFireTongues",
					Color = ColorSequence.new(HEIAN_INCANDESCENT, HEIAN_SOLAR_ORANGE),
					Size = NumberSequence.new(2.2 * s, 5.2 * s),
					Speed = NumberRange.new(6, 15),
					Lifetime = NumberRange.new(0.26, 0.42),
					LightEmission = 0.80,
					Brightness = 4.0,
				})
				VFXToolkit.EmitSpriteBurst(folder, arrowTip, VFXAssets.Textures.Ptc_SparkStreak, 6, {
					Name = "FugaInwardNeedles",
					Color = ColorSequence.new(HEIAN_INCANDESCENT, HEIAN_SOLAR_ORANGE),
					Size = NumberSequence.new(0.42 * s, 0),
					Speed = NumberRange.new(14, 28),
					Lifetime = NumberRange.new(0.14, 0.24),
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					LightEmission = 0.80,
					Brightness = 4.0,
				})
			end
		end

		-- 2.32s: Arrow Release! Blazing flight + Beam_AnimeFlame + Canon_SukunaFugaThermobaric ribbons
		if not releasedArrow and elapsed >= 2.32 then
			releasedArrow = true
			if bowMesh and bowMesh.Parent then
				TweenService:Create(bowMesh, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			end
			if arrowMesh and arrowMesh.Parent then
				local origin = arrowMesh.Position
				TweenService:Create(arrowMesh, TweenInfo.new(0.24, Enum.EasingStyle.Linear), {
					CFrame = CFrame.lookAt(targetGround + Vector3.new(0, 1.5 * s, 0), targetGround + aimDir * 4),
				}):Play()

				local p0 = VFXToolkit.MakeSafePart(folder, "FugaArrowTrailBase", Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(origin), HEIAN_SOLAR_ORANGE, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = p0
				local a1 = Instance.new("Attachment"); a1.Parent = arrowMesh
				for i, tex in ipairs({ VFXAssets.Textures.Beam_AnimeFlame, VFXAssets.Textures.Canon_SukunaFugaThermobaric }) do
					local bm = Instance.new("Beam")
					bm.Attachment0 = a0
					bm.Attachment1 = a1
					bm.Texture = tex
					bm.TextureMode = Enum.TextureMode.Wrap
					bm.TextureSpeed = 6.5
					bm.Width0 = (if i == 1 then 3.2 else 5.2) * s
					bm.Width1 = 1.6 * s
					bm.Color = ColorSequence.new(HEIAN_INCANDESCENT, HEIAN_SOLAR_ORANGE)
					bm.Brightness = 4.2
					bm.LightEmission = 0.82
					bm.FaceCamera = true
					bm.Parent = p0
					session.TrackBeam(bm)
				end
				Debris:AddItem(p0, 0.45)
				Debris:AddItem(arrowMesh, 0.30)

				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(3.5 * s, 0.4 * s, 3.5 * s),
					CFrame.lookAt(origin, targetChest) * CFrame.Angles(math.rad(90), 0, 0),
					HEIAN_SOLAR_ORANGE,
					Enum.Material.Neon,
					0.10,
					0.24,
					{
						Size = Vector3.new(12 * s, 0.3 * s, 12 * s),
						Transparency = 1,
					}
				)
			end
		end

		-- 2.56s: KAMINO FUGA THERMOBARIC DETONATION! (54-stud Pillar + 4 stacked rings)
		if not didFugaBoom and elapsed >= 2.56 then
			didFugaBoom = true
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, HEIAN_SOLAR_ORANGE, 3.0 * s)

			local fireTornado = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_VortexTornado",
				Vector3.new(7.5 * s, 10.0 * s, 7.5 * s),
				CFrame.new(targetGround + Vector3.new(0, 5.0 * s, 0)),
				HEIAN_SOLAR_ORANGE,
				Enum.Material.ForceField,
				0.12,
				0.72,
				{
					CFrame = CFrame.new(targetGround + Vector3.new(0, 27.0 * s, 0)) * CFrame.Angles(0, math.rad(320), 0),
					Size = Vector3.new(26.0 * s, 54.0 * s, 26.0 * s),
				}
			)
			session.TrackHighlight(makeSafeHighlight(fireTornado, HEIAN_SOLAR_ORANGE, 0.88, HEIAN_DEEP_MAGMA, 0.04))
			task.delay(0.74, function()
				if fireTornado.Parent then
					TweenService:Create(fireTornado, TweenInfo.new(0.45), { Transparency = 1 }):Play()
				end
			end)
			Debris:AddItem(fireTornado, 1.25)

			-- 4 vertical scrolling Canon_SukunaFugaThermobaric inferno planes up to 54 studs
			for i = 1, 4 do
				local ang = math.rad((i - 1) * 90)
				local off = Vector3.new(math.cos(ang) * 4.5 * s, 0, math.sin(ang) * 4.5 * s)
				local bP = VFXToolkit.MakeSafePart(folder, "FugaInfernoBot_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround + off), HEIAN_SOLAR_ORANGE, Enum.Material.SmoothPlastic, 1)
				local tP = VFXToolkit.MakeSafePart(folder, "FugaInfernoTop_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround + off + Vector3.new(0, 54 * s, 0)), HEIAN_SOLAR_ORANGE, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = bP
				local a1 = Instance.new("Attachment"); a1.Parent = tP
				local isOuter = (i % 2 == 0)
				local bm = Instance.new("Beam")
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = VFXAssets.Textures.Canon_SukunaFugaThermobaric
				bm.TextureMode = Enum.TextureMode.Wrap
				bm.TextureSpeed = 7.0
				bm.Width0 = (if isOuter then 22 else 14) * s
				bm.Width1 = (if isOuter then 26 else 18) * s
				bm.Color = ColorSequence.new(if isOuter then HEIAN_DEEP_MAGMA else HEIAN_INCANDESCENT, HEIAN_SOLAR_ORANGE)
				bm.Brightness = if isOuter then 2.8 else 4.2
				bm.LightEmission = if isOuter then 0.28 else 0.82
				bm.FaceCamera = true
				bm.Parent = bP
				session.TrackBeam(bm)
				Debris:AddItem(bP, 1.15)
				Debris:AddItem(tP, 1.15)
			end

			-- 4 stacked horizontal expanding fire rings blasting outward along targetGround
			for rIdx = 1, 4 do
				local yOff = (0.35 + (rIdx - 1) * 1.4) * s
				local dia = (28 + rIdx * 8) * s
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(5.0 * s, 0.45 * s, 5.0 * s),
					CFrame.new(targetGround + Vector3.new(0, yOff, 0)),
					if rIdx % 2 == 1 then HEIAN_SOLAR_ORANGE else HEIAN_DEEP_MAGMA,
					Enum.Material.Neon,
					0.10,
					0.45 + rIdx * 0.06,
					{
						CFrame = CFrame.new(targetGround + Vector3.new(0, yOff + 2.5 * s, 0)),
						Size = Vector3.new(dia, 0.30 * s, dia),
						Transparency = 1,
					}
				)
				VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, yOff, 0), VFXAssets.Textures.Ptc_WindPressureRing, 2, {
					Name = "FugaFloorRing_" .. tostring(rIdx),
					Color = ColorSequence.new(HEIAN_INCANDESCENT, HEIAN_SOLAR_ORANGE),
					Size = NumberSequence.new(8 * s, dia),
					Speed = NumberRange.new(0.2, 0.8),
					Lifetime = NumberRange.new(0.35, 0.50),
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = 0.80,
					Brightness = 4.0,
					AnchorCFrame = CFrame.lookAt(targetGround + Vector3.new(0, yOff, 0), targetGround + Vector3.new(0, yOff + 5, 0), Vector3.zAxis),
					EmissionDirection = Enum.NormalId.Front,
				})
			end

			VFXToolkit.SpawnDecalPlate(
				folder,
				"SukunaEvoThermobaricRingPlate",
				VFXAssets.Textures.Detail_SukunaEvo_ThermobaricRingWave,
				targetGround + Vector3.new(0, 0.09, 0),
				48 * s,
				HEIAN_SOLAR_ORANGE,
				0.04,
				1.55,
				0
			)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 14 * s, 0)),
				VFXAssets.Textures.Detail_SukunaEvo_ThermobaricRingWave,
				34 * s,
				28 * s,
				{
					Name = "SukunaEvoThermobaricRingCard",
					Color = HEIAN_INCANDESCENT,
					DeepRimColor = HEIAN_DEEP_MAGMA,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.70,
					EndScale = 1.36,
					SpinDegPerSec = 38,
					LifeSec = 1.15,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 22 * s,
				PrimaryColor = HEIAN_SOLAR_ORANGE,
				SecondaryColor = HEIAN_INCANDESCENT,
				LifeSec = 1.25,
				RockCount = 12,
				LightningCount = 8,
				PlumeHeight = 46 * s,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 3: JJK_Toji_Craft — Heavenly Restriction: Chain & Inverted Spear Blitz (3.80s)
-- ============================================================================
local TOJI_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.78s: Cold neck crack & draw Inverted Spear -> Sprinter's Start -> Earth-Shatter Dash
	{
		Time = 0.26,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(-4, 12, 0),
			Neck = Vector3.new(4, -14, 14),
			RightShoulder = Vector3.new(32, -24, 22),
			RightElbow = Vector3.new(54, 0, 0),
			LeftShoulder = Vector3.new(12, 12, -14),
		}),
	},
	{
		Time = 0.52,
		HoverY = 0,
		LungeZ = 0.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.74, 0),
			Root = Vector3.new(-36, 10, 0),
			Waist = Vector3.new(-28, 12, 0),
			Neck = Vector3.new(34, -12, 0),
			RightShoulder = Vector3.new(-48, -24, 22),
			RightElbow = Vector3.new(44, 0, 0),
			LeftShoulder = Vector3.new(68, 18, -16),
			LeftElbow = Vector3.new(54, 0, 0),
			LeftHip = Vector3.new(62, 10, -8),
			LeftKnee = Vector3.new(-88, 0, 0),
			RightHip = Vector3.new(-44, -10, 8),
			RightKnee = Vector3.new(-42, 0, 0),
		}),
	},
	-- 0.78-2.18s: 6-Point Supersonic Star-Blitz Strikes
	{
		Time = 1.05,
		HoverY = 0.4,
		LungeZ = 2.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Root = Vector3.new(-22, -26, 0),
			Waist = Vector3.new(-16, -34, 0),
			Neck = Vector3.new(16, 44, 0),
			RightShoulder = Vector3.new(86, 54, -22),
			RightElbow = Vector3.new(10, 0, 0),
			LeftShoulder = Vector3.new(38, 22, -18),
			LeftElbow = Vector3.new(62, 0, 0),
		}),
	},
	{
		Time = 1.52,
		HoverY = 1.2,
		LungeZ = 3.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.26, 0),
			Root = Vector3.new(-18, 28, 0),
			Waist = Vector3.new(-14, 38, 0),
			Neck = Vector3.new(14, -48, 0),
			RightShoulder = Vector3.new(96, -64, 24),
			RightElbow = Vector3.new(8, 0, 0),
			LeftShoulder = Vector3.new(-24, -16, -20),
			LeftElbow = Vector3.new(44, 0, 0),
		}),
	},
	{
		Time = 1.94,
		HoverY = 1.8,
		LungeZ = 3.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.22, 0),
			Root = Vector3.new(-16, -24, 0),
			Waist = Vector3.new(-12, -30, 0),
			Neck = Vector3.new(12, 38, 0),
			RightShoulder = Vector3.new(112, 34, -18),
			RightElbow = Vector3.new(14, 0, 0),
		}),
	},
	-- 2.18-2.48s: Sky-Vault High (+9.5 studs) overhead two-handed Inverted Spear windup
	{
		Time = 2.44,
		HoverY = 9.5,
		LungeZ = 3.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, 0, 0),
			Root = Vector3.new(-12, 0, 0),
			Waist = Vector3.new(18, 0, 0),
			Neck = Vector3.new(22, 0, 0),
			RightShoulder = Vector3.new(158, 12, 10),
			RightElbow = Vector3.new(34, 0, 0),
			LeftShoulder = Vector3.new(158, -12, -10),
			LeftElbow = Vector3.new(34, 0, 0),
			LeftHip = Vector3.new(44, 6, -6),
			LeftKnee = Vector3.new(-68, 0, 0),
			RightHip = Vector3.new(-22, -6, 6),
			RightKnee = Vector3.new(-42, 0, 0),
		}),
	},
	-- 2.72s: INVERTED SPEAR METEOR IMPALE INTO HEXAGRAM CENTER!
	{
		Time = 2.72,
		HoverY = 0,
		LungeZ = 3.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.62, 0),
			Root = Vector3.new(-28, 0, 0),
			Waist = Vector3.new(-32, 0, 0),
			Neck = Vector3.new(28, 0, 0),
			RightShoulder = Vector3.new(42, -12, 8),
			RightElbow = Vector3.new(10, 0, 0),
			LeftShoulder = Vector3.new(42, 12, -8),
			LeftElbow = Vector3.new(10, 0, 0),
			LeftHip = Vector3.new(54, 8, -8),
			LeftKnee = Vector3.new(-74, 0, 0),
			RightHip = Vector3.new(-36, -8, 8),
			RightKnee = Vector3.new(-42, 0, 0),
		}),
	},
	-- 3.25-3.80s: Cold casual weapon shoulder-rest & clean recovery
	{
		Time = 3.35,
		HoverY = 0,
		LungeZ = 1.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Waist = Vector3.new(4, -10, 0),
			Neck = Vector3.new(-4, 10, 0),
			RightShoulder = Vector3.new(48, -18, 24),
			RightElbow = Vector3.new(92, 0, 0),
			LeftShoulder = Vector3.new(10, 8, -14),
		}),
	},
	{
		Time = TOJI_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeTojiPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(TOJI_KEYFRAMES, elapsed, dur > 0 and dur or TOJI_DURATION, rigScale)
end

local function playTojiVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Toji_InvertedSpear", TOJI_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(TOJI_GLACIAL_SILVER, TOJI_BLOOD_ACCENT)

	-- Sculpted AI Mesh_InvertedSpear (1.800 : 6.743 : 0.513 upright +Y) + Chain of a Thousand Miles
	local spearBlade = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_InvertedSpear",
		Vector3.new(1.15 * s, 4.30 * s, 0.34 * s),
		CFrame.new(),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		0
	)
	spearBlade.Name = "TojiInvertedSpearWeapon"
	session.TrackHighlight(makeSafeHighlight(spearBlade, TOJI_GLACIAL_SILVER, 0.88, TOJI_BLOOD_ACCENT, 0.06))

	local chainTail = VFXToolkit.MakeSafePart(
		folder,
		"TojiChainTailAnchor",
		Enum.PartType.Block,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(session.InitRig.RootPos),
		TOJI_GLACIAL_SILVER,
		Enum.Material.SmoothPlastic,
		1
	)
	local ca0 = Instance.new("Attachment")
	ca0.Position = Vector3.new(0, 2.0 * s, 0)
	ca0.Parent = spearBlade
	local ca1 = Instance.new("Attachment")
	ca1.Parent = chainTail
	local chainBeam = Instance.new("Beam")
	chainBeam.Attachment0 = ca0
	chainBeam.Attachment1 = ca1
	chainBeam.Texture = VFXAssets.Textures.Beam_ChainLink
	chainBeam.TextureMode = Enum.TextureMode.Wrap
	chainBeam.TextureLength = 2.8 * s
	chainBeam.Width0 = 0.75 * s
	chainBeam.Width1 = 0.65 * s
	chainBeam.Color = ColorSequence.new(TOJI_PLATINUM, TOJI_GLACIAL_SILVER)
	chainBeam.Brightness = 3.6
	chainBeam.LightEmission = 0.78
	chainBeam.FaceCamera = true
	chainBeam.Parent = chainTail
	session.TrackBeam(chainBeam)

	local didDashBoom = false
	local hexSpawned = false
	local blitzBeats = { 0.85, 1.06, 1.27, 1.48, 1.69, 1.90 }
	local blitzDone = { false, false, false, false, false, false }
	local didDiveTrail = false
	local didImpaleBoom = false
	local fadedSpear = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 12 * s, 22 * s)
		local targetChest = targetGround + Vector3.new(0, 3.0 * s, 0)

		if elapsed < 3.45 then
			local bladeCF = rHandCF * CFrame.new(0, -0.15 * s, -2.0 * s) * CFrame.Angles(math.rad(-84), 0, 0)
			spearBlade.CFrame = bladeCF
			chainTail.CFrame = CFrame.new(rig.RootPos - aimDir * (3.5 * s) - rig.FlatRight * (1.8 * s) + Vector3.new(0, 1.8 * s + math.sin(elapsed * 14) * 0.4 * s, 0))
		elseif not fadedSpear then
			fadedSpear = true
			chainBeam.Enabled = false
			TweenService:Create(spearBlade, TweenInfo.new(0.25), { Transparency = 1 }):Play()
		end

		-- 0.68s: Earth-Shatter Vanish Sonic Boom under Toji's boots
		if not didDashBoom and elapsed >= 0.68 then
			didDashBoom = true
			local bootCenter = Vector3.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"TojiShatterDashCrack",
				VFXAssets.Textures.Ground_CraterCrack,
				bootCenter + Vector3.new(0, 0.04, 0),
				15 * s,
				Color3.new(1, 1, 1),
				0.06,
				1.30,
				0
			)
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_WindCone",
				Vector3.new(7.5 * s, 7.5 * s, 9.5 * s),
				CFrame.lookAt(rig.RootPos, rig.RootPos + aimDir),
				TOJI_GLACIAL_SILVER,
				Enum.Material.ForceField,
				0.14,
				0.28,
				{
					CFrame = CFrame.lookAt(rig.RootPos - aimDir * 4 * s, rig.RootPos + aimDir),
					Size = Vector3.new(13 * s, 13 * s, 15 * s),
					Transparency = 1,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, bootCenter + Vector3.new(0, 0.5 * s, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 8, {
				Name = "TojiSonicDust",
				Color = ColorSequence.new(Color3.fromRGB(130, 145, 165), Color3.fromRGB(48, 55, 68)),
				Size = NumberSequence.new(3.0 * s, 7.0 * s),
				Speed = NumberRange.new(16, 32),
				Lifetime = NumberRange.new(0.32, 0.55),
				LightEmission = 0.12,
				Brightness = 1.3,
			})
		end

		-- 0.78s: 32-stud Canon_TojiInvertedSpearStar Hexagram Web flush on targetGround
		if not hexSpawned and elapsed >= 0.78 then
			hexSpawned = true
			VFXToolkit.SpawnDecalPlate(
				folder,
				"TojiInvertedSpearHexagram",
				VFXAssets.Textures.Canon_TojiInvertedSpearStar,
				targetGround + Vector3.new(0, 0.06, 0),
				32 * s,
				TOJI_GLACIAL_SILVER,
				0.04,
				2.50,
				0
			)
		end

		-- 0.85..1.90s: 6 Intersecting Supersonic Silver Chain-Blade Lines forming 3D 6-pointed star cage
		for idx, bTime in ipairs(blitzBeats) do
			if not blitzDone[idx] and elapsed >= bTime then
				blitzDone[idx] = true
				local angA = math.rad((idx - 1) * 60)
				local angB = angA + math.rad(150)
				local ptA = targetGround + Vector3.new(math.cos(angA) * 16 * s, (1.2 + (idx % 3) * 1.8) * s, math.sin(angA) * 16 * s)
				local ptB = targetGround + Vector3.new(math.cos(angB) * 16 * s, (4.2 - (idx % 3) * 1.4) * s, math.sin(angB) * 16 * s)

				local p0 = VFXToolkit.MakeSafePart(folder, "TojiCageA_" .. tostring(idx), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(ptA), TOJI_GLACIAL_SILVER, Enum.Material.SmoothPlastic, 1)
				local p1 = VFXToolkit.MakeSafePart(folder, "TojiCageB_" .. tostring(idx), Enum.PartType.Block, Vector3.new(0.15, 0.15, 0.15), CFrame.new(ptA + safeUnit(ptB - ptA, Vector3.zAxis) * 0.5), TOJI_GLACIAL_SILVER, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = p0
				local a1 = Instance.new("Attachment"); a1.Parent = p1

				for lIdx, tex in ipairs({ VFXAssets.Textures.Beam_ChainLink, VFXAssets.Textures.Detail_Toji_ThousandMileChainWhip }) do
					local bm = Instance.new("Beam")
					bm.Attachment0 = a0
					bm.Attachment1 = a1
					bm.Texture = tex
					bm.TextureMode = Enum.TextureMode.Wrap
					bm.Width0 = (if lIdx == 1 then 1.6 else 3.0) * s
					bm.Width1 = (if lIdx == 1 then 1.2 else 1.6) * s
					bm.Color = ColorSequence.new(TOJI_PLATINUM, if lIdx == 1 then TOJI_GLACIAL_SILVER else TOJI_BLOOD_ACCENT)
					bm.Brightness = 4.2
					bm.LightEmission = 0.80
					bm.FaceCamera = true
					bm.Parent = p0
					session.TrackBeam(bm)
				end
				TweenService:Create(p1, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = ptB,
				}):Play()
				Debris:AddItem(p0, 0.45)
				Debris:AddItem(p1, 0.45)

				VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, if idx % 2 == 0 then TOJI_BLOOD_ACCENT else TOJI_GLACIAL_SILVER, 1.35 * s)
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_SlashCrescent",
					Vector3.new(11 * s, 0.4 * s, 7 * s),
					CFrame.lookAt(targetChest, ptB) * CFrame.Angles(0, 0, math.rad(idx * 42)),
					TOJI_PLATINUM,
					Enum.Material.Neon,
					0.12,
					0.24,
					{
						Size = Vector3.new(18 * s, 0.25 * s, 11 * s),
						Transparency = 1,
					}
				)
				VFXToolkit.EmitSpriteBurst(folder, targetChest, VFXAssets.Textures.Ptc_WindPressureRing, 1, {
					Name = "TojiStarBlitzRing_" .. tostring(idx),
					Color = ColorSequence.new(TOJI_PLATINUM, TOJI_GLACIAL_SILVER),
					Size = NumberSequence.new(2.5 * s, 11.5 * s),
					Speed = NumberRange.new(0.2, 0.8),
					Lifetime = NumberRange.new(0.20, 0.26),
					LightEmission = 0.78,
					Brightness = 3.6,
				})
			end
		end

		-- 2.48s: Silver Meteor Sky-Drop Dive Trails (+9.5 studs down into hexagram center)
		if not didDiveTrail and elapsed >= 2.48 then
			didDiveTrail = true
			local diveTop = targetGround + Vector3.new(0, 12 * s, 0)
			-- Detail_Toji_InvertedSpearBlade native tip is +Y UP: flip 180 deg Z so blade tip plunges straight DOWN (-Y)!
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(diveTop + Vector3.new(0, 2 * s, 0)) * CFrame.Angles(0, 0, math.pi),
				VFXAssets.Textures.Detail_Toji_InvertedSpearBlade,
				11 * s,
				24 * s,
				{
					Name = "TojiInvertedSpearDropCard",
					Color = TOJI_PLATINUM,
					DeepRimColor = TOJI_GLACIAL_SILVER,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.85,
					EndScale = 1.15,
					TravelOffset = Vector3.new(0, -11 * s, 0),
					LifeSec = 0.48,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_WindCone",
				Vector3.new(6.0 * s, 6.0 * s, 12.0 * s),
				CFrame.lookAt(diveTop, targetGround, rig.FlatFwd),
				TOJI_GLACIAL_SILVER,
				Enum.Material.ForceField,
				0.14,
				0.26,
				{
					CFrame = CFrame.lookAt(targetGround + Vector3.new(0, 2.0 * s, 0), targetGround - Vector3.yAxis * 5, rig.FlatFwd),
					Size = Vector3.new(11 * s, 11 * s, 16 * s),
					Transparency = 1,
				}
			)
			VFXToolkit.EmitSpriteBurst(folder, diveTop, VFXAssets.Textures.Ptc_SpeedLines, 14, {
				Name = "TojiSkyDropSpeedLines",
				Color = ColorSequence.new(TOJI_PLATINUM, TOJI_GLACIAL_SILVER),
				Size = NumberSequence.new(0.85 * s, 0.1),
				Speed = NumberRange.new(34, 62),
				Lifetime = NumberRange.new(0.18, 0.28),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				LightEmission = 0.80,
				Brightness = 3.8,
			})
		end

		-- 2.72s: CURSED-NULLIFICATION VACUUM DETONATION!
		if not didImpaleBoom and elapsed >= 2.72 then
			didImpaleBoom = true
			spawnDualContrastBurst(
				folder,
				targetChest,
				Vector3.yAxis,
				VFXAssets.Textures.Canon_TojiInvertedSpearStar,
				"TojiNullificationStar",
				TOJI_PLATINUM,
				TOJI_GLACIAL_SILVER,
				TOJI_DEEP_STEEL,
				6.0 * s,
				24.0 * s,
				0.48,
				210
			)
			spawnDualContrastBurst(
				folder,
				targetChest,
				aimDir,
				VFXAssets.Textures.Canon_ShrineCleaveGrid,
				"TojiNullificationGrid",
				TOJI_PLATINUM,
				TOJI_BLOOD_ACCENT,
				TOJI_DEEP_STEEL,
				6.0 * s,
				24.0 * s,
				0.44,
				-190
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, TOJI_GLACIAL_SILVER, 2.6 * s)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 12 * s, 0)),
				VFXAssets.Textures.Detail_Toji_CursedNullifyVacuum,
				32 * s,
				26 * s,
				{
					Name = "TojiCursedNullifyVacuumCard",
					Color = TOJI_PLATINUM,
					DeepRimColor = TOJI_DEEP_STEEL,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.65,
					EndScale = 1.40,
					SpinDegPerSec = 46,
					LifeSec = 1.10,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 20 * s,
				PrimaryColor = TOJI_GLACIAL_SILVER,
				SecondaryColor = TOJI_BLOOD_ACCENT,
				LifeSec = 1.25,
				RockCount = 12,
				LightningCount = 8,
				PlumeHeight = 36 * s,
			})
			VFXToolkit.EmitSpriteBurst(folder, targetGround + Vector3.new(0, 0.25, 0), VFXAssets.Textures.Ptc_WindPressureRing, 2, {
				Name = "TojiVacuumSweep44",
				Color = ColorSequence.new(TOJI_PLATINUM, TOJI_GLACIAL_SILVER),
				Size = NumberSequence.new(6.0 * s, 44.0 * s),
				Speed = NumberRange.new(0.2, 0.8),
				Lifetime = NumberRange.new(0.36, 0.48),
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				LightEmission = 0.80,
				Brightness = 4.0,
				AnchorCFrame = CFrame.lookAt(targetGround + Vector3.new(0, 0.25, 0), targetGround + Vector3.new(0, 6, 0), Vector3.zAxis),
				EmissionDirection = Enum.NormalId.Front,
			})
		end
	end)
end

-- ============================================================================
-- Exported JJK Wave 2C Skill Specs (Auto-loaded by UnitSkillVFXEngine)
-- ============================================================================
local JJK_Wave2C: { SkillModuleSpec } = {
	{
		UnitId = "JJK_Sukuna",
		Duration = SUKUNA_DURATION,
		ComputePose = computeSukunaPose,
		PlayVFX = playSukunaVFX,
	},
	{
		UnitId = "JJK_Sukuna_Evo",
		Duration = SUKUNA_EVO_DURATION,
		ComputePose = computeSukunaEvoPose,
		PlayVFX = playSukunaEvoVFX,
	},
	{
		UnitId = "JJK_Toji_Craft",
		Duration = TOJI_DURATION,
		ComputePose = computeTojiPose,
		PlayVFX = playTojiVFX,
	},
}

return JJK_Wave2C
