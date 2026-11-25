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

local YUTA_DURATION = 3.50
local YUTA_EVO_DURATION = 3.80

-- 3-Tier Vivid Daylight Palettes
local YUTA_DEEP_PLUM = Color3.fromRGB(68, 8, 92)
local YUTA_VIVID_MAGENTA = Color3.fromRGB(225, 42, 255)
local YUTA_SAKURA_CORE = Color3.fromRGB(255, 215, 255)
local YUTA_HELIX_VIOLET = Color3.fromRGB(95, 16, 175)

local JACOB_DEEP_AMBER = Color3.fromRGB(165, 95, 8)
local JACOB_ANGEL_GOLD = Color3.fromRGB(255, 215, 45)
local JACOB_RIKA_VIOLET = Color3.fromRGB(175, 45, 255)
local JACOB_HEAVEN_CORE = Color3.fromRGB(255, 252, 225)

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

local function buildYutaKatana(session: any, edgeCol: Color3, outlineCol: Color3, scaleUnit: number)
	local blade = VFXToolkit.SpawnVFXMesh(
		session.Folder,
		"Mesh_EnergyBlade",
		Vector3.new(0.18 * scaleUnit, 4.6 * scaleUnit, 0.42 * scaleUnit),
		CFrame.new(),
		Color3.fromRGB(24, 18, 32),
		Enum.Material.SmoothPlastic,
		0
	)
	session.TrackHighlight(makeSafeHighlight(blade, edgeCol, 0.88, outlineCol, 0.06))

	local function update(handCF: CFrame)
		blade.CFrame = handCF * CFrame.new(0, -0.15 * scaleUnit, -2.15 * scaleUnit) * CFrame.Angles(math.rad(-84), 0, 0)
	end

	local function fadeOut()
		if blade.Parent then
			TweenService:Create(blade, TweenInfo.new(0.26), { Transparency = 1 }):Play()
		end
	end

	return { Blade = blade, Update = update, FadeOut = fadeOut }
end

local function createRikaEyeShroud(session: any, initPos: Vector3, scaleUnit: number, eyeSize: number)
	local folder = session.Folder
	local plate = VFXToolkit.MakeSafePart(
		folder,
		"RikaSpectralEye",
		Enum.PartType.Block,
		Vector3.new(eyeSize * scaleUnit, eyeSize * scaleUnit, 0.06),
		CFrame.new(initPos),
		YUTA_VIVID_MAGENTA,
		Enum.Material.SmoothPlastic,
		1
	)
	local dF = Instance.new("Decal")
	dF.Face = Enum.NormalId.Front
	dF.Texture = VFXAssets.Textures.Canon_RikaCursedEye
	dF.Color3 = YUTA_VIVID_MAGENTA
	dF.Transparency = 0.04
	dF.Parent = plate
	local dB = dF:Clone()
	dB.Face = Enum.NormalId.Back
	dB.Parent = plate

	return {
		Plate = plate,
		Update = function(pos: Vector3, aimPos: Vector3, sizeNow: number, alpha: number)
			if not plate.Parent then
				return
			end
			plate.Size = Vector3.new(sizeNow * scaleUnit, sizeNow * scaleUnit, 0.06)
			plate.CFrame = CFrame.lookAt(pos, aimPos)
			dF.Transparency = clamp01(1 - alpha)
			dB.Transparency = clamp01(1 - alpha)
		end,
	}
end

-- ============================================================================
-- UNIT 1: JJK_Yuta — Rika Full Manifestation: Pure Love Beam (3.50s)
-- ============================================================================
local YUTA_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.45s: Left hand lifts ring cleanly to lips
	{
		Time = 0.36,
		HoverY = 0,
		LungeZ = 0.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.08, 0),
			Waist = Vector3.new(4, 10, 0),
			Neck = Vector3.new(10, -8, 0),
			LeftShoulder = Vector3.new(98, 22, -14),
			LeftElbow = Vector3.new(112, 0, 0),
			RightShoulder = Vector3.new(18, -16, 18),
			RightElbow = Vector3.new(44, 0, 0),
		}),
	},
	-- 0.45-1.18s: Draw sculpted katana pointing forward in deep fencer's lunge
	{
		Time = 1.04,
		HoverY = 0,
		LungeZ = 1.1,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Root = Vector3.new(-16, 20, 0),
			Waist = Vector3.new(-12, 18, 0),
			Neck = Vector3.new(14, -36, 0),
			RightShoulder = Vector3.new(88, 12, -10),
			RightElbow = Vector3.new(12, 0, 0),
			LeftShoulder = Vector3.new(38, 16, -24),
			LeftElbow = Vector3.new(54, 0, 0),
			LeftHip = Vector3.new(40, 8, -8),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightHip = Vector3.new(-28, -8, 8),
			RightKnee = Vector3.new(-32, 0, 0),
		}),
	},
	-- 1.18-2.58s: Horizontal Katana Slash-Release + Brace through Pure Love Beam!
	{
		Time = 1.28,
		HoverY = 0,
		LungeZ = 1.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.38, 0),
			Root = Vector3.new(-18, -18, 0),
			Waist = Vector3.new(-14, -18, 0),
			Neck = Vector3.new(14, 34, 0),
			RightShoulder = Vector3.new(86, 48, -24),
			RightElbow = Vector3.new(10, 0, 0),
			LeftShoulder = Vector3.new(82, -16, 10),
			LeftElbow = Vector3.new(26, 0, 0),
			LeftHip = Vector3.new(42, 8, -8),
			LeftKnee = Vector3.new(-54, 0, 0),
			RightHip = Vector3.new(-30, -8, 8),
			RightKnee = Vector3.new(-34, 0, 0),
		}),
	},
	{
		Time = 2.52,
		HoverY = 0,
		LungeZ = 1.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Root = Vector3.new(-14, -14, 0),
			Waist = Vector3.new(-10, -14, 0),
			Neck = Vector3.new(10, 26, 0),
			RightShoulder = Vector3.new(82, 42, -20),
			RightElbow = Vector3.new(14, 0, 0),
			LeftShoulder = Vector3.new(78, -14, 8),
			LeftElbow = Vector3.new(28, 0, 0),
		}),
	},
	-- 2.58-3.50s: Smooth recovery + katana lower
	{
		Time = 2.95,
		HoverY = 0,
		LungeZ = 0.4,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.10, 0),
			Waist = Vector3.new(2, -6, 0),
			RightShoulder = Vector3.new(28, -12, 16),
			RightElbow = Vector3.new(34, 0, 0),
		}),
	},
	{
		Time = YUTA_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeYutaPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(YUTA_KEYFRAMES, elapsed, dur > 0 and dur or YUTA_DURATION, rigScale)
end

local function playYutaVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_Yuta_PureLoveBeam", YUTA_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(YUTA_VIVID_MAGENTA, YUTA_DEEP_PLUM)

	local katana = buildYutaKatana(session, YUTA_VIVID_MAGENTA, YUTA_SAKURA_CORE, s)
	local auraAnchor = createDualLayerVerticalAura(
		session,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY, session.InitRig.RootPos.Z),
		s,
		YUTA_DEEP_PLUM,
		YUTA_VIVID_MAGENTA,
		2.8,
		1.9,
		"YutaPureLoveAura"
	)

	VFXToolkit.SpawnDecalPlate(
		folder,
		"YutaChargeCrack",
		VFXAssets.Textures.Ground_CraterCrack,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY + 0.04, session.InitRig.RootPos.Z),
		12 * s,
		Color3.new(1, 1, 1),
		0.08,
		2.40,
		0
	)
	VFXToolkit.SpawnDecalPlate(
		folder,
		"YutaChargeFissure",
		VFXAssets.Textures.Ground_EnergyFissureGlow,
		Vector3.new(session.InitRig.RootPos.X, session.InitFloorY + 0.06, session.InitRig.RootPos.Z),
		12 * s,
		YUTA_VIVID_MAGENTA,
		0.08,
		2.20,
		0
	)

	local rikaEye = createRikaEyeShroud(session, session.InitRig.RootPos + Vector3.new(0, 5.5 * s, 0), s, 9.5)
	local chargeSwirl: BasePart? = nil
	local beamHandle: VFXToolkit.EnergyBeamHandle? = nil
	local nextShroud = 0.25
	local nextChargeSpark = 0.50
	local firedBeam = false
	local detonated = false
	local fadedKatana = false

	session.Start(function(elapsed: number, dt: number, rig: RigSample, curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		if elapsed < 2.90 then
			katana.Update(rHandCF)
		elseif not fadedKatana then
			fadedKatana = true
			katana.FadeOut()
		end
		if auraAnchor.Parent then
			auraAnchor.CFrame = CFrame.new(rig.RootPos.X, curFloorY, rig.RootPos.Z)
		end

		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 16 * s, 28 * s)
		local targetChest = targetGround + Vector3.new(0, 2.8 * s, 0)
		local rikaPos = rig.RootPos - aimDir * (3.0 * s) - rig.FlatRight * (2.4 * s) + Vector3.new(0, 5.5 * s, 0)

		-- Rika Cursed Eye + Spectral Shroud (+5.5 studs above left shoulder, NEVER blocking Yuta)
		if elapsed >= 0.24 then
			local eyeSize = if elapsed >= 1.18 and elapsed < 2.58 then 12.0 else 9.5
			local eyeAlpha = if elapsed < 0.55 then clamp01((elapsed - 0.24) / 0.31) elseif elapsed > 2.65 then clamp01(1 - (elapsed - 2.65) / 0.65) else 1
			rikaEye.Update(rikaPos, targetChest, eyeSize, eyeAlpha)
		end
		if elapsed >= 0.25 and elapsed < 2.55 and elapsed >= nextShroud then
			nextShroud = elapsed + 0.22
			VFXToolkit.EmitSpriteBurst(folder, rikaPos, VFXAssets.Textures.Ptc_DarkWispySmoke, 3, {
				Name = "RikaSpectralSmoke",
				Color = ColorSequence.new(Color3.fromRGB(48, 8, 72), Color3.fromRGB(16, 4, 24)),
				Size = NumberSequence.new(4.2 * s, 9.0 * s),
				Speed = NumberRange.new(2, 7),
				Lifetime = NumberRange.new(0.42, 0.65),
				LightEmission = 0.08,
				Brightness = 1.2,
			})
			VFXToolkit.EmitSpriteBurst(folder, rikaPos, VFXAssets.Textures.Ptc_CursedAuraFlame, 2, {
				Name = "RikaSpectralFlame",
				Color = ColorSequence.new(YUTA_VIVID_MAGENTA, YUTA_DEEP_PLUM),
				Size = NumberSequence.new(3.0 * s, 6.5 * s),
				Speed = NumberRange.new(4, 11),
				Lifetime = NumberRange.new(0.32, 0.48),
				LightEmission = 0.78,
				Brightness = 3.6,
			})
		end

		-- 0.48-1.18s: Compact swirling Mesh_SwirlSphere cleanly 2.8 studs ahead of torso
		local muzzlePos = rig.RootPos + aimDir * (3.0 * s) + Vector3.new(0, 0.35 * s, 0)
		if not chargeSwirl and elapsed >= 0.48 then
			local cs = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_SwirlSphere",
				Vector3.new(2.0 * s, 2.0 * s, 2.0 * s),
				CFrame.new(muzzlePos),
				YUTA_VIVID_MAGENTA,
				Enum.Material.ForceField,
				0.14
			)
			session.TrackHighlight(makeSafeHighlight(cs, YUTA_VIVID_MAGENTA, 0.88, YUTA_SAKURA_CORE, 0.06))
			chargeSwirl = cs
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(rikaPos + aimDir * (2 * s), targetChest),
				VFXAssets.Textures.Detail_Yuta_RikaSpectralClaws,
				14 * s,
				14 * s,
				{
					Name = "YutaRikaSpectralClawsCard",
					Color = YUTA_VIVID_MAGENTA,
					DeepRimColor = YUTA_DEEP_PLUM,
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.72,
					EndScale = 1.28,
					LifeSec = 1.65,
					StartTransparency = 0.04,
				}
			)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(muzzlePos, targetChest),
				VFXAssets.Textures.Detail_Yuta_RingCurseFlash,
				9.5 * s,
				9.5 * s,
				{
					Name = "YutaRingCurseFlashCard",
					Color = YUTA_SAKURA_CORE,
					DeepRimColor = YUTA_VIVID_MAGENTA,
					Brightness = 4.4,
					StartScale = 0.60,
					EndScale = 1.38,
					SpinDegPerSec = 95,
					LifeSec = 0.75,
					StartTransparency = 0.04,
				}
			)
		end
		if chargeSwirl and chargeSwirl.Parent and elapsed < 1.18 then
			local grow = 0.7 + clamp01((elapsed - 0.48) / 0.70) * 0.4
			chargeSwirl.Size = Vector3.new(2.0 * s * grow, 2.0 * s * grow, 2.0 * s * grow)
			chargeSwirl.CFrame = CFrame.new(muzzlePos) * CFrame.Angles(elapsed * 8, elapsed * 12, 0)
			if elapsed >= nextChargeSpark then
				nextChargeSpark = elapsed + 0.14
				VFXToolkit.EmitSpriteBurst(folder, muzzlePos, VFXAssets.Textures.Ptc_SparkStreak, 6, {
					Name = "PureLoveInwardNeedles",
					Color = ColorSequence.new(YUTA_SAKURA_CORE, YUTA_VIVID_MAGENTA),
					Size = NumberSequence.new(0.35 * s, 0),
					Speed = NumberRange.new(12, 24),
					Lifetime = NumberRange.new(0.18, 0.28),
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					LightEmission = 0.80,
					Brightness = 3.8,
				})
				VFXToolkit.SpawnLightningArcs(folder, muzzlePos, muzzlePos + Vector3.new((math.random() - 0.5) * 4.5 * s, (math.random() - 0.5) * 4.5 * s, (math.random() - 0.5) * 4.5 * s), {
					ArcCount = 2,
					Color = YUTA_VIVID_MAGENTA,
					CoreColor = YUTA_SAKURA_CORE,
					Width = 0.75 * s,
					Jitter = 1.1 * s,
					LifeSec = 0.14,
				})
			end
		end

		-- 1.18-2.58s: 6-Layer PURE LOVE BEAM TORRENT (cleanly ahead of blade tip, ZERO clipping!)
		if not firedBeam and elapsed >= 1.18 then
			firedBeam = true
			if chargeSwirl and chargeSwirl.Parent then
				chargeSwirl:Destroy()
			end
			local bEnd = muzzlePos + aimDir * math.max(18 * s, (targetChest - muzzlePos).Magnitude + 3 * s)
			beamHandle = VFXToolkit.SpawnEnergyBeam3Layer(folder, muzzlePos, bEnd, {
				CoreRadius = 1.25 * s,
				JacketRadius = 2.75 * s,
				CoreColor = YUTA_SAKURA_CORE,
				JacketColor = YUTA_VIVID_MAGENTA,
				HelixColor = YUTA_HELIX_VIOLET,
				FlowTexture = VFXAssets.Textures.Detail_Yuta_PureLoveBeamCore,
				ResolveFloorY = function(p)
					return resolveFloor(ctx, p)
				end,
				WithGroundTrench = true,
				WithImpactGrind = true,
				LightBrightness = 1.55,
			})
		end
		if beamHandle and elapsed >= 1.18 and elapsed < 2.58 then
			local bEnd = muzzlePos + aimDir * math.max(18 * s, (targetChest - muzzlePos).Magnitude + 3 * s)
			beamHandle:Update(muzzlePos, bEnd, elapsed, dt)
		end

		-- 2.58s: Pure Love Detonation + Gentle Healing Mist
		if not detonated and elapsed >= 2.58 then
			detonated = true
			if beamHandle then
				beamHandle:Destroy(0.24)
				beamHandle = nil
			end
			VFXToolkit.SpawnSakugaHitFlash(folder, targetChest, YUTA_VIVID_MAGENTA, 2.3 * s)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 16 * s,
				PrimaryColor = YUTA_VIVID_MAGENTA,
				SecondaryColor = YUTA_SAKURA_CORE,
				LifeSec = 1.25,
				RockCount = 10,
				LightningCount = 7,
				PlumeHeight = 32 * s,
			})
			VFXToolkit.EmitSpriteBurst(folder, Vector3.new(rig.RootPos.X, curFloorY + 0.5 * s, rig.RootPos.Z), VFXAssets.Textures.Ptc_SparkleStar, 14, {
				Name = "YutaHealingMistSparkles",
				Color = ColorSequence.new(Color3.fromRGB(255, 225, 245), YUTA_VIVID_MAGENTA),
				Size = NumberSequence.new(0.85 * s, 0),
				Speed = NumberRange.new(3, 8),
				Lifetime = NumberRange.new(0.55, 0.85),
				LightEmission = 0.72,
				Brightness = 3.2,
			})
		end
	end)
end

-- ============================================================================
-- UNIT 2: JJK_Yuta_Evo — Authentic Mutual Love -> Jacob's Ladder (3.80s)
-- ============================================================================
local YUTA_EVO_KEYFRAMES: { PoseKeyframe } = {
	{
		Time = 0.00,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
	-- 0.00-0.98s: Domain Mudra in front of chest
	{
		Time = 0.45,
		HoverY = 0,
		LungeZ = 0.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.14, 0),
			Waist = Vector3.new(8, 0, 0),
			Neck = Vector3.new(-8, 0, 0),
			RightShoulder = Vector3.new(66, -26, 18),
			RightElbow = Vector3.new(108, 0, 0),
			LeftShoulder = Vector3.new(66, 26, -18),
			LeftElbow = Vector3.new(108, 0, 0),
		}),
	},
	-- 0.98-1.65s: Thin Ice Breaker Twin Diagonal Dashes (LungeZ = +3.0)
	{
		Time = 1.12,
		HoverY = 0,
		LungeZ = 2.6,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.34, 0),
			Root = Vector3.new(-18, -22, 0),
			Waist = Vector3.new(-14, -30, 0),
			Neck = Vector3.new(14, 38, 0),
			RightShoulder = Vector3.new(82, 48, -22),
			RightElbow = Vector3.new(14, 0, 0),
			LeftShoulder = Vector3.new(26, 20, -18),
			LeftElbow = Vector3.new(62, 0, 0),
		}),
	},
	{
		Time = 1.42,
		HoverY = 0.4,
		LungeZ = 3.0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.28, 0),
			Root = Vector3.new(-16, 24, 0),
			Waist = Vector3.new(-12, 32, 0),
			Neck = Vector3.new(12, -40, 0),
			RightShoulder = Vector3.new(96, -54, 24),
			RightElbow = Vector3.new(12, 0, 0),
			LeftShoulder = Vector3.new(-22, -16, -20),
			LeftElbow = Vector3.new(48, 0, 0),
		}),
	},
	-- 1.65-3.15s: Point Katana STRAIGHT SKYWARD -> Call Jacob's Ladder!
	{
		Time = 1.82,
		HoverY = 0.8,
		LungeZ = 2.2,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.06, 0),
			Root = Vector3.new(8, 0, 0),
			Waist = Vector3.new(14, -12, 0),
			Neck = Vector3.new(-24, 10, 0),
			RightShoulder = Vector3.new(168, -10, 8),
			RightElbow = Vector3.new(8, 0, 0),
			LeftShoulder = Vector3.new(26, 18, -18),
			LeftElbow = Vector3.new(54, 0, 0),
		}),
	},
	{
		Time = 2.85,
		HoverY = 0.4,
		LungeZ = 1.8,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0, -0.08, 0),
			Waist = Vector3.new(10, -8, 0),
			Neck = Vector3.new(-18, 6, 0),
			RightShoulder = Vector3.new(162, -8, 8),
			RightElbow = Vector3.new(10, 0, 0),
		}),
	},
	{
		Time = YUTA_EVO_DURATION,
		HoverY = 0,
		LungeZ = 0,
		Pose = VFXToolkit.NeutralPose(),
	},
}

local function computeYutaEvoPose(_unitId: string, elapsed: number, dur: number, rigScale: number): (R15SkillPose, number, number)
	return VFXToolkit.EvaluatePoseTimeline(YUTA_EVO_KEYFRAMES, elapsed, dur > 0 and dur or YUTA_EVO_DURATION, rigScale)
end

local function playYutaEvoVFX(ctx: SkillContext)
	local session = createSkillSession(ctx, "JJK_YutaEvo_JacobsLadder", YUTA_EVO_DURATION)
	if not session then
		return
	end
	local folder = session.Folder
	local s = session.Scale
	session.AttachBodyHighlight(JACOB_ANGEL_GOLD, JACOB_RIKA_VIOLET)

	local katana = buildYutaKatana(session, JACOB_ANGEL_GOLD, JACOB_HEAVEN_CORE, s)
	local rikaEye = createRikaEyeShroud(session, session.InitRig.RootPos + Vector3.new(0, 5.5 * s, 0), s, 10.5)
	local domainKatanas: { BasePart } = {}

	local spawnedGraveyard = false
	local shattered1 = false
	local shattered2 = false
	local summonedHalo = false
	local slammedLadder = false
	local skyHaloPlate: Part? = nil
	local fadedKatana = false

	session.Start(function(elapsed: number, _dt: number, rig: RigSample, _curFloorY: number)
		local rHandCF = samplePartCF(ctx, "RightHand", rig, s)
		if elapsed < 3.15 then
			katana.Update(rHandCF)
		elseif not fadedKatana then
			fadedKatana = true
			katana.FadeOut()
		end

		local targetGround, aimDir = resolveTargetGround(ctx, rig.RootPos, rig.FlatFwd, session.InitFloorY, 12 * s, 22 * s)
		local targetChest = targetGround + Vector3.new(0, 3.0 * s, 0)
		local rikaPos = rig.RootPos - aimDir * (3.2 * s) - rig.FlatRight * (2.6 * s) + Vector3.new(0, 5.6 * s, 0)

		if elapsed >= 0.20 then
			local alpha = if elapsed < 0.50 then clamp01((elapsed - 0.20) / 0.30) elseif elapsed > 3.10 then clamp01(1 - (elapsed - 3.10) / 0.60) else 1
			rikaEye.Update(rikaPos, targetChest, 10.5, alpha)
		end

		-- 0.28s: Authentic Mutual Love — 22-stud Domain Ring + 16 angled perimeter Katanas
		if not spawnedGraveyard and elapsed >= 0.28 then
			spawnedGraveyard = true
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(44 * s, 0.32 * s, 44 * s),
				CFrame.new(targetGround + Vector3.new(0, 0.14, 0)),
				JACOB_RIKA_VIOLET,
				Enum.Material.Neon,
				0.18
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"MutualLoveMistyFloor",
				VFXAssets.Textures.Canon_TenShadowsInkPool,
				targetGround + Vector3.new(0, 0.05, 0),
				44 * s,
				JACOB_RIKA_VIOLET,
				0.18,
				3.20,
				0
			)
			for i = 1, 16 do
				local ang = math.rad((i - 1) * (360 / 16))
				local kPos = targetGround + Vector3.new(math.cos(ang) * 21 * s, 0, math.sin(ang) * 21 * s)
				local tiltCF = CFrame.lookAt(kPos + Vector3.new(0, 2.2 * s, 0), targetGround + Vector3.new(0, 5.0 * s, 0)) * CFrame.Angles(math.rad(-70 + (i % 3) * 8), 0, 0)
				local startCF = CFrame.new(kPos - Vector3.new(0, 3.0 * s, 0))
				local kBlade = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_EnergyBlade",
					Vector3.new(0.28 * s, 6.2 * s, 0.65 * s),
					startCF,
					Color3.fromRGB(28, 22, 42),
					Enum.Material.SmoothPlastic,
					0,
					0.28,
					{ CFrame = tiltCF }
				)
				session.TrackHighlight(makeSafeHighlight(kBlade, JACOB_RIKA_VIOLET, 0.88, Color3.fromRGB(210, 235, 255), 0.08))
				table.insert(domainKatanas, kBlade)
			end
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 7 * s, 0)),
				VFXAssets.Textures.Detail_YutaEvo_SwordGraveyardRing,
				28 * s,
				13 * s,
				{
					Name = "YutaEvoSwordGraveyardRingCard",
					Color = JACOB_RIKA_VIOLET,
					DeepRimColor = Color3.fromRGB(210, 235, 255),
					CrossPlanes = true,
					Brightness = 4.0,
					StartScale = 0.78,
					EndScale = 1.18,
					SpinDegPerSec = 22,
					LifeSec = 2.40,
					StartTransparency = 0.06,
				}
			)
		end

		-- 1.06s & 1.38s: Thin Ice Breaker Spatial Sky Shatters (2x FX_SpaceShatter + SlashWave3D)
		if not shattered1 and elapsed >= 1.06 then
			shattered1 = true
			VFXToolkit.SpawnSlashWave3D(folder, rig.RootPos + aimDir * (2.6 * s) + Vector3.new(0, 0.5 * s, 0), aimDir, {
				WideWave = true,
				Color = JACOB_RIKA_VIOLET,
				RimColor = Color3.fromRGB(220, 245, 255),
				Width = 13 * s,
				Range = 18 * s,
				RollDeg = -28,
				TravelSec = 0.34,
				WithSpaceTear = true,
			})
			spawnDualContrastBurst(
				folder,
				targetChest - rig.FlatRight * (2.5 * s),
				aimDir,
				VFXAssets.Textures.FX_SpaceShatter,
				"ThinIceBreaker_1",
				Color3.fromRGB(225, 248, 255),
				JACOB_RIKA_VIOLET,
				YUTA_DEEP_PLUM,
				4.5 * s,
				14.5 * s,
				0.55,
				45
			)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(targetChest - rig.FlatRight * (2.5 * s), targetChest + aimDir * (8 * s)),
				VFXAssets.Textures.Detail_YutaEvo_ThinIceBreakerCrack,
				18 * s,
				18 * s,
				{
					Name = "YutaEvoThinIceBreaker_1",
					Color = Color3.fromRGB(225, 248, 255),
					DeepRimColor = JACOB_RIKA_VIOLET,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.65,
					EndScale = 1.32,
					SpinDegPerSec = 55,
					LifeSec = 0.78,
					StartTransparency = 0.04,
				}
			)
		end
		if not shattered2 and elapsed >= 1.38 then
			shattered2 = true
			VFXToolkit.SpawnSlashWave3D(folder, rig.RootPos + aimDir * (2.6 * s) + Vector3.new(0, 0.8 * s, 0), aimDir, {
				WideWave = true,
				Color = JACOB_ANGEL_GOLD,
				RimColor = JACOB_HEAVEN_CORE,
				Width = 14 * s,
				Range = 18 * s,
				RollDeg = 32,
				TravelSec = 0.34,
				WithSpaceTear = true,
			})
			spawnDualContrastBurst(
				folder,
				targetChest + rig.FlatRight * (2.5 * s),
				aimDir,
				VFXAssets.Textures.FX_SpaceShatter,
				"ThinIceBreaker_2",
				JACOB_HEAVEN_CORE,
				JACOB_RIKA_VIOLET,
				YUTA_DEEP_PLUM,
				4.5 * s,
				15.0 * s,
				0.55,
				-45
			)
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.lookAt(targetChest + rig.FlatRight * (2.5 * s), targetChest + aimDir * (8 * s)),
				VFXAssets.Textures.Detail_YutaEvo_ThinIceBreakerCrack,
				19 * s,
				19 * s,
				{
					Name = "YutaEvoThinIceBreaker_2",
					Color = JACOB_HEAVEN_CORE,
					DeepRimColor = JACOB_ANGEL_GOLD,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.68,
					EndScale = 1.35,
					SpinDegPerSec = -55,
					LifeSec = 0.80,
					StartTransparency = 0.04,
				}
			)
		end

		-- 1.65s: 48-stud Sky Halo (Canon_JacobsLadderHalo) expands overhead
		if not summonedHalo and elapsed >= 1.65 then
			summonedHalo = true
			local haloPos = targetGround + Vector3.new(0, 48 * s, 0)
			local hp = VFXToolkit.MakeSafePart(
				folder,
				"JacobsLadderSkyHalo",
				Enum.PartType.Block,
				Vector3.new(34 * s, 0.06, 34 * s),
				CFrame.new(haloPos),
				JACOB_ANGEL_GOLD,
				Enum.Material.SmoothPlastic,
				1
			)
			local hT = Instance.new("Decal")
			hT.Face = Enum.NormalId.Top
			hT.Texture = VFXAssets.Textures.Canon_JacobsLadderHalo
			hT.Color3 = JACOB_ANGEL_GOLD
			hT.Transparency = 0.04
			hT.Parent = hp
			local hB = hT:Clone()
			hB.Face = Enum.NormalId.Bottom
			hB.Parent = hp
			skyHaloPlate = hp

			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(36 * s, 0.65 * s, 36 * s),
				CFrame.new(haloPos),
				JACOB_ANGEL_GOLD,
				Enum.Material.Neon,
				0.10,
				1.50,
				{
					CFrame = CFrame.new(haloPos) * CFrame.Angles(0, math.rad(180), 0),
				}
			)
		end

		if skyHaloPlate and skyHaloPlate.Parent then
			skyHaloPlate.CFrame = CFrame.new(targetGround + Vector3.new(0, 48 * s, 0)) * CFrame.Angles(0, elapsed * 1.4, 0)
		end

		-- 1.92s: JACOB'S LADDER COLOSSAL 20x52 HEAVENLY JUDGMENT PILLAR!
		if not slammedLadder and elapsed >= 1.92 then
			slammedLadder = true
			local midPos = targetGround + Vector3.new(0, 26 * s, 0)

			-- Inner white-gold core tube + outer ForceField sheath
			local coreTube = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_EnergyTube",
				Vector3.new(6.8 * s, 6.8 * s, 52 * s),
				CFrame.new(midPos) * CFrame.Angles(math.rad(90), 0, 0),
				JACOB_HEAVEN_CORE,
				Enum.Material.Neon,
				0.06
			)
			local outerTube = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_EnergyTube",
				Vector3.new(19.5 * s, 19.5 * s, 52 * s),
				CFrame.new(midPos) * CFrame.Angles(math.rad(90), 0, 0),
				JACOB_ANGEL_GOLD,
				Enum.Material.ForceField,
				0.14
			)
			session.TrackHighlight(makeSafeHighlight(outerTube, JACOB_ANGEL_GOLD, 0.88, JACOB_DEEP_AMBER, 0.04))

			task.delay(1.15, function()
				for _, tb in ipairs({ coreTube, outerTube }) do
					if tb.Parent then
						TweenService:Create(tb, TweenInfo.new(0.45), {
							Size = Vector3.new(0.6 * s, 0.6 * s, 52 * s),
							Transparency = 1,
						}):Play()
					end
				end
			end)
			Debris:AddItem(coreTube, 1.65)
			Debris:AddItem(outerTube, 1.65)

			-- 4 Vertical High-Speed Plasma / SwordOfHopeGlyph Sheets down the pillar
			for i = 1, 4 do
				local ang = math.rad((i - 1) * 90)
				local off = Vector3.new(math.cos(ang) * 4.5 * s, 0, math.sin(ang) * 4.5 * s)
				local bP = VFXToolkit.MakeSafePart(folder, "LadderSheetBot_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround + off), JACOB_ANGEL_GOLD, Enum.Material.SmoothPlastic, 1)
				local tP = VFXToolkit.MakeSafePart(folder, "LadderSheetTop_" .. tostring(i), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround + off + Vector3.new(0, 52 * s, 0)), JACOB_ANGEL_GOLD, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = bP
				local a1 = Instance.new("Attachment"); a1.Parent = tP
				local bm = Instance.new("Beam")
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = if (i % 2 == 1) then VFXAssets.Textures.Detail_YutaEvo_JacobsLadderPillar else VFXAssets.Textures.Canon_SwordOfHopeGlyph
				bm.TextureMode = Enum.TextureMode.Wrap
				bm.TextureSpeed = 7.5
				bm.Width0 = 15.0 * s
				bm.Width1 = 15.0 * s
				bm.Color = ColorSequence.new(JACOB_HEAVEN_CORE, JACOB_ANGEL_GOLD)
				bm.Brightness = 4.4
				bm.LightEmission = 0.82
				bm.FaceCamera = true
				bm.Parent = bP
				session.TrackBeam(bm)
				Debris:AddItem(bP, 1.35)
				Debris:AddItem(tP, 1.35)
			end
			VFXToolkit.SpawnSakugaCard3D(
				folder,
				CFrame.new(targetGround + Vector3.new(0, 22 * s, 0)),
				VFXAssets.Textures.Detail_YutaEvo_JacobsLadderPillar,
				24 * s,
				44 * s,
				{
					Name = "YutaEvoJacobsLadderPillarCard",
					Color = JACOB_HEAVEN_CORE,
					DeepRimColor = JACOB_ANGEL_GOLD,
					CrossPlanes = true,
					Brightness = 4.4,
					StartScale = 0.78,
					EndScale = 1.24,
					SpinDegPerSec = 34,
					LifeSec = 1.35,
					StartTransparency = 0.04,
				}
			)

			-- 2 counter-rotating external golden helical Beam_GalaxyStream coils
			for hIdx = 1, 2 do
				local sign = if hIdx == 1 then 1 else -1
				local bP = VFXToolkit.MakeSafePart(folder, "LadderHelixBot_" .. tostring(hIdx), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround), JACOB_ANGEL_GOLD, Enum.Material.SmoothPlastic, 1)
				local tP = VFXToolkit.MakeSafePart(folder, "LadderHelixTop_" .. tostring(hIdx), Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.new(targetGround + Vector3.new(0, 52 * s, 0)), JACOB_ANGEL_GOLD, Enum.Material.SmoothPlastic, 1)
				local a0 = Instance.new("Attachment"); a0.Parent = bP
				local a1 = Instance.new("Attachment"); a1.Parent = tP
				local bm = Instance.new("Beam")
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = VFXAssets.Textures.Beam_GalaxyStream
				bm.TextureMode = Enum.TextureMode.Wrap
				bm.TextureSpeed = 6.5 * sign
				bm.Width0 = 16.0 * s
				bm.Width1 = 16.0 * s
				bm.CurveSize0 = 8.0 * s * sign
				bm.CurveSize1 = -8.0 * s * sign
				bm.Color = ColorSequence.new(JACOB_ANGEL_GOLD, JACOB_DEEP_AMBER)
				bm.Brightness = 4.0
				bm.LightEmission = 0.80
				bm.FaceCamera = true
				bm.Parent = bP
				session.TrackBeam(bm)
				Debris:AddItem(bP, 1.35)
				Debris:AddItem(tP, 1.35)
			end

			-- 8 descending golden Beam_LightningJagged purification arcs
			for i = 1, 8 do
				local ang = math.rad((i - 1) * 45)
				local topPt = targetGround + Vector3.new(math.cos(ang) * 14 * s, 48 * s, math.sin(ang) * 14 * s)
				local botPt = targetGround + Vector3.new(math.cos(ang) * 7 * s, 0.25, math.sin(ang) * 7 * s)
				VFXToolkit.SpawnLightningArcs(folder, topPt, botPt, {
					ArcCount = 1,
					Color = JACOB_ANGEL_GOLD,
					CoreColor = JACOB_HEAVEN_CORE,
					Width = 1.65 * s,
					Jitter = 3.0 * s,
					LifeSec = 0.85,
				})
			end

			-- Flush targetGround Canon_JacobsLadderHalo + Ground_EnergyFissureGlow + Detonation
			VFXToolkit.SpawnDecalPlate(
				folder,
				"JacobsLadderGroundHalo",
				VFXAssets.Textures.Canon_JacobsLadderHalo,
				targetGround + Vector3.new(0, 0.06, 0),
				32 * s,
				JACOB_ANGEL_GOLD,
				0.04,
				1.60,
				0
			)
			VFXToolkit.SpawnDecalPlate(
				folder,
				"JacobsLadderGroundFissure",
				VFXAssets.Textures.Ground_EnergyFissureGlow,
				targetGround + Vector3.new(0, 0.08, 0),
				28 * s,
				JACOB_ANGEL_GOLD,
				0.06,
				1.50,
				30
			)
			VFXToolkit.SpawnAnimeDetonation(folder, targetGround, {
				Radius = 19 * s,
				PrimaryColor = JACOB_ANGEL_GOLD,
				SecondaryColor = Color3.fromRGB(255, 250, 220),
				LifeSec = 1.25,
				RockCount = 10,
				LightningCount = 8,
				PlumeHeight = 42 * s,
			})
		end

		-- Dissolve perimeter katanas into golden sparks at 3.15s
		if #domainKatanas > 0 and elapsed >= 3.15 then
			for _, kb in ipairs(domainKatanas) do
				if kb.Parent then
					VFXToolkit.EmitSpriteBurst(folder, kb.Position, VFXAssets.Textures.Ptc_SparkleStar, 4, {
						Name = "MutualLoveSwordDissolve",
						Color = ColorSequence.new(JACOB_HEAVEN_CORE, JACOB_ANGEL_GOLD),
						Size = NumberSequence.new(0.95 * s, 0),
						Speed = NumberRange.new(4, 12),
						Lifetime = NumberRange.new(0.28, 0.45),
						LightEmission = 0.80,
						Brightness = 3.6,
					})
					TweenService:Create(kb, TweenInfo.new(0.32), { Transparency = 1 }):Play()
				end
			end
			table.clear(domainKatanas)
		end
	end)
end

-- ============================================================================
-- Exported JJK Wave 2B Skill Specs (Auto-loaded by UnitSkillVFXEngine)
-- ============================================================================
local JJK_Wave2B: { SkillModuleSpec } = {
	{
		UnitId = "JJK_Yuta",
		Duration = YUTA_DURATION,
		ComputePose = computeYutaPose,
		PlayVFX = playYutaVFX,
	},
	{
		UnitId = "JJK_Yuta_Evo",
		Duration = YUTA_EVO_DURATION,
		ComputePose = computeYutaEvoPose,
		PlayVFX = playYutaEvoVFX,
	},
}

return JJK_Wave2B
