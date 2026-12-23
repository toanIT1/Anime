--!strict
-- AAA Anime VFX Engine v3 (Bespoke Blender 5.3.0 3D VFX Mesh Kit + Custom Open Cloud Anime Runes/Clock/Bagua/Petals).
-- Replaces repetitive solid discs, pebble donuts, sniper crosshairs, soap bubbles, and spaghetti beams with:
--   AAA_SlashCrescent, AAA_AuraCrown, AAA_MachRing, AAA_ImpactCrown, AAA_HelixVortex, AAA_CraterRim,
--   AAA_MalevolentShrine, AAA_KurohitsugiBox, AAA_KaguneWhip, AAA_TitanFist, AAA_AnimeLance, AAA_ThrowingKnife
--   + AnimeMagicCircle, BaguaMandala, DioClockFace, SakuraPetal.
-- Zero global Lighting/ColorCorrection/FOV mutations (Auto-Battler concurrent-cast safe).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local CastArt = require(ReplicatedStorage.Shared.CastArt)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local ClientRoot = script.Parent.Parent.Parent
local combatFolder = ClientRoot:FindFirstChild("Combat")
local cameraJuiceScript = if combatFolder then combatFolder:FindFirstChild("CameraJuice") else nil
local CameraJuice: { TriggerForTier: (number, Vector3, Model?, Color3?) -> () }? =
	if cameraJuiceScript and cameraJuiceScript:IsA("ModuleScript")
		then require(cameraJuiceScript) :: { TriggerForTier: (number, Vector3, Model?, Color3?) -> () }
		else nil
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

task.spawn(function()
	if type(VFXAssets.WarmupMeshesAsync) == "function" then
		pcall(VFXAssets.WarmupMeshesAsync)
	end
end)

export type SkillContext = {
	UnitId: string,
	UnitModel: Model?,
	VFXFolder: Folder,
	ResolveFloorY: ((Vector3) -> number)?,
	StartPos: Vector3,
	FacingYaw: number,
	TargetPos: Vector3?,
	EnemyPositions: { Vector3 }?,
	AllyPositions: { Vector3 }?,
	WeakestEnemyAt: ((Vector3, number) -> Vector3?)?,
	RigScale: number,
	SoleOffsetY: number,
	HeadTopOffsetY: number,
	IsLocal: boolean?,
	OnPlaySFX: ((string) -> ())?,
	CastId: string?,
	BattleId: number?,
	StartsAt: number?,
	ArenaId: string?,
	TargetGUIDs: { string }?,
	VFXScope: VFXToolkit.VisualScope?,
	Quality: string?,
}

export type ImpactPreset =
	"ComplementaryFlip"
	| "OneBitManga"
	| "DualPolaritySlash"
	| "FourteenFrameStrobe"
	| "SolarBlackSmash"
	| "HDRBlackout"

export type WeaponKind = "Knife" | "Lance" | "Meteor" | "Capsule" | "Spear" | "Fist"
export type Emitter = "Hands" | "LeftHand" | "RightHand" | "LeftFoot" | "RightFoot" | "UpperTorso"

local AAA = {}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local FORWARD_FLIP = CFrame.Angles(0, math.pi, 0)
local FLIPPED_HANDOFF_FAMILIES: { [string]: boolean } = {
	AnimeLance = true,
	ThrowingKnife = true,
	TitanFist = true,
	KaguneWhip = true,
	blades = true,
	meteor = true,
	SlashCrescent = true,
	waves = true,
	MalevolentShrine = true,
}

local function getHandoffForwardCF(meshKey: string?): CFrame
	if not meshKey or not string.find(meshKey, "__", 1, true) then
		return CFrame.identity
	end
	local info = VFXAssets.GetSkillMeshInfoByName(meshKey)
	if info and FLIPPED_HANDOFF_FAMILIES[info.GeometryFamily] then
		return FORWARD_FLIP
	end
	return CFrame.identity
end

local function makeNoCollideMesh(
	meshKey: string,
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	fallbackShape: Enum.PartType?
): BasePart
	if string.find(meshKey, "__", 1, true) then
		local info = VFXAssets.GetSkillMeshInfoByName(meshKey)
		if info then
			local sm = VFXAssets.CreateSkillMeshPart(info.UnitId, info.EffectRole, parent, size, cf, color, material, transparency)
			if sm then
				return sm
			end
		end
	end
	local m = VFXAssets.CreateMeshPart(meshKey, parent, size, cf, color, material, transparency, false)
	if m then
		m.Name = name
		m.DoubleSided = true
		return m
	end
	return VFXToolkit.MakeSafePart(parent, name, fallbackShape or Enum.PartType.Ball, size, cf, color, material, transparency)
end

local function scalePreservingAspect(meshKey: string, targetMax: number, fallbackSize: Vector3): Vector3
	local info = VFXAssets.GetSkillMeshInfoByName(meshKey)
	if info then
		local ms = info.MeshSize
		local maxDim = math.max(ms.X, ms.Y, ms.Z, 0.01)
		return ms * (targetMax / maxDim)
	end
	return fallbackSize
end

function AAA.GetTex(key: string): string
	if key == "Circle_16" then
		return VFXAssets.GetMaskTexture("Circle_19")
	end
	if string.sub(key, 1, 10) == "Crosshair_" then
		return VFXAssets.GetMaskTexture("AnimeMagicCircle")
	end
	return VFXAssets.GetMaskTexture(key)
end

-- Fixed chest/hand origin: StartPos is HRP (~floorY + 3.2), so anchor origin cleanly at floorY + 2.75 * scale!
function AAA.ResolveAim(ctx: SkillContext): (Vector3, Vector3, Vector3, number, number, number, VFXToolkit.VisualScope)
	local scale = ctx.RigScale or 1.0
	local scope = ctx.VFXScope or VFXToolkit.CreateVisualScope(ctx.UnitId .. ":" .. tostring(os.clock()))
	local floorY = if ctx.ResolveFloorY then ctx.ResolveFloorY(ctx.StartPos) else (ctx.StartPos.Y - (ctx.SoleOffsetY or 3.0))
	local origin = Vector3.new(ctx.StartPos.X, floorY + 2.75 * scale, ctx.StartPos.Z)
	local rawTarget = if typeof(ctx.TargetPos) == "Vector3"
		then (ctx.TargetPos :: Vector3)
		else (ctx.StartPos + CFrame.Angles(0, ctx.FacingYaw, 0).LookVector * (18 * scale))
	local flat = Vector3.new(rawTarget.X - ctx.StartPos.X, 0, rawTarget.Z - ctx.StartPos.Z)
	local dirXZ = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local flatYaw = math.atan2(-dirXZ.X, -dirXZ.Z)
	local target = Vector3.new(rawTarget.X, floorY + 2.65 * scale, rawTarget.Z)
	return origin, target, dirXZ, flatYaw, floorY, scale, scope
end

local function getRigPart(model: Model?, name: string): BasePart?
	local part = if model and model.Parent then model:FindFirstChild(name) else nil
	return if part and part:IsA("BasePart") then part else nil
end

function AAA.GetRigPoint(ctx: SkillContext, emitter: Emitter, fallback: Vector3, offset: Vector3?): Vector3
	if emitter == "Hands" then
		local left = getRigPart(ctx.UnitModel, "LeftHand")
		local right = getRigPart(ctx.UnitModel, "RightHand")
		if left and right then
			return left.Position:Lerp(right.Position, 0.5) + (offset or Vector3.zero)
		end
		return fallback
	end
	local part = getRigPart(ctx.UnitModel, emitter)
	return if part then part.CFrame:PointToWorldSpace(offset or Vector3.zero) else fallback
end

function AAA.GetLineEnd(ctx: SkillContext, origin: Vector3, direction: Vector3): Vector3
	local unit = GameConfig.Units[ctx.UnitId]
	local skill = if unit then unit.Skill else nil
	local length = (if skill then skill.Length else nil) or (if unit then unit.AttackRangeStuds else nil) or 24
	return origin + direction * length
end

function AAA.AtCastTime(ctx: SkillContext, scope: VFXToolkit.VisualScope, time: number, callback: () -> ())
	local startsAt = ctx.StartsAt
	local elapsed = if startsAt then math.max(0, workspace:GetServerTimeNow() - startsAt) else 0
	scope.Delay(time - elapsed, callback)
end

function AAA.TrackPart(scope: VFXToolkit.VisualScope, part: Instance, lifetime: number)
	scope.AddInstance(part)
	if lifetime > 0 then
		if RunService:IsRunning() then
			Debris:AddItem(part, lifetime)
		else
			scope.Delay(lifetime, function()
				if part.Parent then
					part:Destroy()
				end
			end)
		end
	end
end

function AAA.PlayRigTrail(
	ctx: SkillContext,
	scope: VFXToolkit.VisualScope,
	limb: Emitter,
	startTime: number,
	window: number,
	length: number,
	core: Color3,
	accent: Color3
)
	AAA.AtCastTime(ctx, scope, startTime, function()
		local part = getRigPart(ctx.UnitModel, limb)
		if not part then
			return
		end
		local scale = ctx.RigScale
		local lower = Instance.new("Attachment")
		lower.Name = "CastTrailBase"
		lower.Position = Vector3.new(0, -part.Size.Y * 0.16, 0)
		lower.Parent = part
		local tip = Instance.new("Attachment")
		tip.Name = "CastTrailTip"
		tip.Position = if limb == "RightFoot" or limb == "LeftFoot"
			then Vector3.new(0, 0, -part.Size.Z * 0.5 - length * scale)
			else Vector3.new(0, -part.Size.Y * 0.45 - length * scale, 0)
		tip.Parent = part

		local trail = Instance.new("Trail")
		trail.Name = "CastMotionRibbon"
		trail.Attachment0 = lower
		trail.Attachment1 = tip
		trail.FaceCamera = true
		local score = CastArt[ctx.UnitId]
		trail.Texture = (score and score.Images.Wake) or AAA.GetTex("Trail_17")
		trail.Color = ColorSequence.new(core, accent)
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.42, 0.28),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.LightInfluence = 0
		trail.LightEmission = 0.65
		trail.Brightness = 1.7
		trail.MinLength = 0.035 * scale
		trail.Lifetime = math.clamp(window * 0.72, 0.11, 0.31)
		trail.Parent = part
		local lifetime = window + trail.Lifetime + 0.04
		AAA.TrackPart(scope, lower, lifetime)
		AAA.TrackPart(scope, tip, lifetime)
		AAA.TrackPart(scope, trail, lifetime)
		scope.Delay(window, function()
			trail.Enabled = false
		end)
	end)
end

function AAA.PlayCameraJuice(ctx: SkillContext, tier: number, epicenter: Vector3, accentColor: Color3?)
	if ctx.IsLocal and CameraJuice then
		CameraJuice.TriggerForTier(tier, epicenter, ctx.UnitModel, accentColor)
	end
end

-- Localized 3D Impact Burst (AAA_ImpactCrown spikes + hollow AAA_MachRing + Blast_12 anime burst — ZERO washout orbs!)
function AAA.PlayImpactFrame(ctx: SkillContext, preset: ImpactPreset, onMidFlash: (() -> ())?, impactPos: Vector3?)
	if onMidFlash then
		pcall(onMidFlash)
	end
	if VFXToolkit.GetVFXQuality() == "Low" then
		return
	end
	local scope = ctx.VFXScope or VFXToolkit.CreateVisualScope(ctx.UnitId .. ":impact")
	local scale = ctx.RigScale or 1.0
	local floorY = if ctx.ResolveFloorY then ctx.ResolveFloorY(ctx.StartPos) else (ctx.StartPos.Y - 3.0)
	local pos = impactPos or ctx.TargetPos or Vector3.new(ctx.StartPos.X, floorY + 2.75 * scale, ctx.StartPos.Z)

	local flashColor = Color3.fromRGB(255, 252, 236)
	local accentColor = Color3.fromRGB(115, 224, 255)
	local inkColor = Color3.fromRGB(16, 18, 28)
	local flashRadius = 2.4 * scale
	local dur = 0.20
	if preset == "OneBitManga" or preset == "DualPolaritySlash" then
		flashColor = Color3.fromRGB(255, 255, 255)
		accentColor = Color3.fromRGB(255, 58, 96)
		inkColor = Color3.fromRGB(10, 8, 14)
		flashRadius = 2.8 * scale
		dur = 0.20
	elseif preset == "FourteenFrameStrobe" then
		flashColor = Color3.fromRGB(246, 224, 255)
		accentColor = Color3.fromRGB(168, 62, 255)
		inkColor = Color3.fromRGB(18, 8, 32)
		flashRadius = 3.3 * scale
		dur = 0.24
	elseif preset == "SolarBlackSmash" then
		flashColor = Color3.fromRGB(255, 246, 152)
		accentColor = Color3.fromRGB(255, 182, 36)
		inkColor = Color3.fromRGB(28, 12, 8)
		flashRadius = 3.2 * scale
		dur = 0.22
	elseif preset == "HDRBlackout" then
		flashColor = Color3.fromRGB(224, 242, 255)
		accentColor = Color3.fromRGB(215, 42, 76)
		inkColor = Color3.fromRGB(14, 10, 20)
		flashRadius = 3.0 * scale
		dur = 0.22
	end

	AAA.SpawnImpactCrown(scope, ctx.VFXFolder, pos, flashRadius * 0.92, flashColor, accentColor, dur + 0.08)
	AAA.EmitInkedBurst(scope, ctx.VFXFolder, pos, "Blast_12", flashColor, accentColor, inkColor, 2, flashRadius * 0.78, 2.0, dur + 0.05, 0.72)

	local lightAnchor = VFXToolkit.MakeSafePart(ctx.VFXFolder, "ImpactFlashLight", Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(pos), accentColor, Enum.Material.SmoothPlastic, 1)
	VFXToolkit.TrySpawnLight(lightAnchor, accentColor, 1.8, math.min(22, 14 * scale), dur + 0.12, scope)
	AAA.TrackPart(scope, lightAnchor, dur + 0.16)

	if ctx.IsLocal and CameraJuice then
		CameraJuice.TriggerForTier(2, pos, ctx.UnitModel, accentColor)
	end
end

-- 1. Crisp 4-Point Anime Star Glint (Star_10 / Star_13 — ZERO soap bubbles!)
function AAA.EmitCrossGlint(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	pos: Vector3,
	color: Color3,
	peakSize: number,
	life: number?
)
	local dur = life or 0.18
	local capped = math.clamp(peakSize, 0.9, 4.2)
	local anchor = VFXToolkit.MakeSafePart(folder, "StarGlintAnchor", Enum.PartType.Ball, Vector3.one * 0.15, CFrame.new(pos), color, Enum.Material.SmoothPlastic, 1)
	local att = Instance.new("Attachment")
	att.Parent = anchor

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = AAA.GetTex("Star_10")
	pe.LockedToPart = true
	pe.Speed = NumberRange.new(0)
	pe.Rate = 0
	pe.Lifetime = NumberRange.new(dur)
	pe.RotSpeed = NumberRange.new(-65, 65)
	pe.LightEmission = 1.0
	pe.LightInfluence = 0
	pe.Brightness = 8.0
	pe.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, capped * 0.2),
		NumberSequenceKeypoint.new(0.28, capped),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.65, 0.12),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.ZOffset = 2.6
	pe.Parent = att
	pe:Emit(1)

	AAA.TrackPart(scope, anchor, dur + 0.12)
end

-- 2. Full-360 RGB Chromatic Shockwave Ring (Wave_7 full ring + hollow AAA_MachRing!)
function AAA.EmitChromaticRing(scope: VFXToolkit.VisualScope, folder: Folder, pos: Vector3, peakSize: number, duration: number)
	local anchor = VFXToolkit.MakeSafePart(folder, "ChromaticRingAnchor", Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(pos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local att = Instance.new("Attachment")
	att.Parent = anchor
	local tex = AAA.GetTex("Wave_7")
	for _, ch in ipairs({
		{ Color = Color3.fromRGB(255, 42, 82), Mult = 0.92 },
		{ Color = Color3.fromRGB(64, 245, 196), Mult = 1.00 },
		{ Color = Color3.fromRGB(72, 132, 255), Mult = 1.08 },
	}) do
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = tex
		pe.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		pe.EmissionDirection = Enum.NormalId.Top
		pe.LockedToPart = true
		pe.Speed = NumberRange.new(0.01)
		pe.Rate = 0
		pe.Lifetime = NumberRange.new(duration)
		pe.LightEmission = 1
		pe.LightInfluence = 0
		pe.Brightness = 3.8
		pe.Color = ColorSequence.new(ch.Color)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, peakSize * 0.18 * ch.Mult),
			NumberSequenceKeypoint.new(1, peakSize * ch.Mult),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.20),
			NumberSequenceKeypoint.new(0.60, 0.42),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.Parent = att
		pe:Emit(1)
	end
	AAA.TrackPart(scope, anchor, duration + 0.15)
end

-- 3. Exact Bezier (4/3)*R Scrolling Circular Beam Ring
function AAA.CreateBezierBeamRing(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	cf: CFrame,
	radius: number,
	width: number,
	textureKey: string,
	color: Color3,
	texSpeed: number,
	duration: number
): Part
	local host = VFXToolkit.MakeSafePart(folder, "BezierBeamRing", Enum.PartType.Ball, Vector3.one * 0.2, cf, color, Enum.Material.SmoothPlastic, 1)
	local curve = (4 / 3) * radius
	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(-radius, 0, 0)
	att0.Orientation = Vector3.new(0, 0, 90)
	att0.Parent = host
	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(radius, 0, 0)
	att1.Orientation = Vector3.new(0, 0, 90)
	att1.Parent = host

	local tex = AAA.GetTex(textureKey)
	for _, sign in ipairs({ 1, -1 }) do
		local b = Instance.new("Beam")
		b.Attachment0 = att0
		b.Attachment1 = att1
		b.CurveSize0 = sign * curve
		b.CurveSize1 = -sign * curve
		b.Segments = 24
		b.Width0 = width
		b.Width1 = width
		b.FaceCamera = false
		b.LightEmission = 0.92
		b.LightInfluence = 0
		b.Brightness = 3.2
		b.Color = ColorSequence.new(color)
		b.Texture = tex
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureSpeed = texSpeed
		b.TextureLength = math.max(2, radius * 0.65)
		b.Transparency = NumberSequence.new(0.10)
		b.Parent = host
		local tw = TweenService:Create(b, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Width0 = width * 0.12,
			Width1 = width * 0.12,
		})
		scope.AddTween(tw)
		tw:Play()
	end
	AAA.TrackPart(scope, host, duration + 0.08)
	return host
end

-- 4. Parametric CFrame + Trail Helical Spiral
function AAA.SpawnHelicalTrail(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	startCF: CFrame,
	length: number,
	startRadius: number,
	endRadius: number,
	turns: number,
	color: Color3,
	darkInkColor: Color3?,
	duration: number,
	width: number?
)
	local trailW = width or 0.62
	local function makeStrand(phase: number, strandColor: Color3, lightEm: number)
		local orb = VFXToolkit.MakeSafePart(folder, "HelixOrb", Enum.PartType.Ball, Vector3.one * (trailW * 0.42), startCF, strandColor, if lightEm > 0.3 then Enum.Material.Neon else Enum.Material.SmoothPlastic, 0.20)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, trailW * 0.62, 0)
		a0.Parent = orb
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -trailW * 0.62, 0)
		a1.Parent = orb
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Texture = AAA.GetTex("Trail_20")
		tr.Lifetime = math.clamp(duration * 0.55, 0.22, 0.58)
		tr.MinLength = 0.05
		tr.LightEmission = lightEm
		tr.LightInfluence = 0
		tr.Brightness = if lightEm > 0.3 then 3.4 else 1.0
		tr.Color = ColorSequence.new(strandColor)
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.65, 0.72),
			NumberSequenceKeypoint.new(1, 0),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		})
		tr.Parent = orb
		AAA.TrackPart(scope, orb, duration + 0.6)

		local startClock = os.clock()
		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function()
			if scope.Cancelled or not orb.Parent then
				if conn then conn:Disconnect(); conn = nil end
				return
			end
			local u = clamp01((os.clock() - startClock) / math.max(0.08, duration))
			local r = startRadius + (endRadius - startRadius) * u
			local ang = u * turns * math.pi * 2 + phase
			orb.CFrame = startCF * CFrame.new(math.cos(ang) * r, math.sin(ang) * r, -u * length)
			if u >= 1 and conn then
				conn:Disconnect()
				conn = nil
			end
		end)
		if conn then
			scope.AddConnection(conn)
		end
	end

	makeStrand(0, color, 0.96)
	if darkInkColor then
		makeStrand(math.pi, darkInkColor, 0.0)
	end
end

-- 5. Razor Spatial Rift Cuts (Line_18 tapered speed-needles + scattered 3D orientations!)
function AAA.SpawnCutLines(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	center: Vector3,
	count: number,
	spanLength: number,
	color: Color3,
	inkColor: Color3,
	duration: number
)
	local scaled = math.max(4, math.floor(count * math.max(0.65, VFXToolkit.GetQualityScale())))
	local scatterR = spanLength * 0.34
	local tex = AAA.GetTex("Line_18")
	for i = 1, scaled do
		local seed = i * 2.39996
		local off = Vector3.new(
			math.cos(seed) * scatterR * (0.35 + (i % 3) * 0.28),
			((i % 5) - 2) * math.max(0.85, spanLength * 0.09),
			math.sin(seed) * scatterR * (0.35 + ((i + 1) % 3) * 0.28)
		)
		local yaw = seed * 1.41
		local pitch = ((i % 7) - 3) * 0.32
		local dir = (CFrame.Angles(pitch, yaw, 0).LookVector).Unit
		local half = spanLength * (0.30 + 0.14 * (i % 3))
		local mid = center + off

		local host = VFXToolkit.MakeSafePart(folder, "SpatialCut", Enum.PartType.Ball, Vector3.one * 0.18, CFrame.new(mid), color, Enum.Material.SmoothPlastic, 1)
		local a0 = Instance.new("Attachment")
		a0.Position = -dir * half
		a0.Parent = host
		local a1 = Instance.new("Attachment")
		a1.Position = -dir * (half * 0.5)
		a1.Parent = host

		local isInk = (i % 3 == 0)
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.FaceCamera = true
		b.Texture = tex
		b.TextureMode = Enum.TextureMode.Stretch
		b.Color = ColorSequence.new(if isInk then inkColor else color)
		b.LightEmission = if isInk then 0 else 1.0
		b.LightInfluence = 0
		b.Brightness = if isInk then 1.0 else 6.0
		b.Width0 = if isInk then 0.85 else 0.52
		b.Width1 = if isInk then 0.85 else 0.52
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.04),
			NumberSequenceKeypoint.new(0.5, 0.08),
			NumberSequenceKeypoint.new(1, 0.04),
		})
		b.Parent = host

		local openTw = TweenService:Create(a1, TweenInfo.new(0.055, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = dir * half,
		})
		scope.AddTween(openTw)
		openTw:Play()

		scope.Delay(0.06, function()
			if b.Parent then
				local fadeTw = TweenService:Create(b, TweenInfo.new(math.max(0.12, duration - 0.06), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Width0 = 0,
					Width1 = 0,
				})
				scope.AddTween(fadeTw)
				fadeTw:Play()
			end
		end)
		AAA.TrackPart(scope, host, duration + 0.12)
	end
end

-- 6. 1.32x Ink-Backed Particle Burst (Auto-sanitizes soap bubbles!)
function AAA.EmitInkedBurst(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	pos: Vector3,
	textureKey: string,
	coreColor: Color3,
	midColor: Color3,
	inkColor: Color3,
	count: number,
	sizePeak: number,
	speedMax: number,
	life: number,
	lightEmission: number?
)
	local safeKey = if textureKey == "Circle_16" then "Circle_19" else textureKey
	local tex = AAA.GetTex(safeKey)
	local emitN = math.max(2, math.floor(count * VFXToolkit.GetQualityScale()))
	local resolvedLE = lightEmission or 0.85
	local isGlowTex = string.find(safeKey, "Circle_", 1, true) ~= nil or string.find(safeKey, "Star_", 1, true) ~= nil
	if isGlowTex then
		resolvedLE = 1.0
	end
	local anchor, core = VFXToolkit.EmitSpriteBurst(folder, pos, tex, emitN, {
		Name = "InkedBurst_" .. safeKey,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, coreColor),
			ColorSequenceKeypoint.new(0.45, midColor),
			ColorSequenceKeypoint.new(1, midColor),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, sizePeak * 0.35),
			NumberSequenceKeypoint.new(0.28, sizePeak),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(speedMax * 0.35, speedMax),
		Lifetime = NumberRange.new(life * 0.65, life),
		LightEmission = resolvedLE,
		Brightness = if isGlowTex then 5.2 else 3.6,
		Drag = 4.2,
		ZOffset = 1.2,
	})
	if not isGlowTex and resolvedLE < 0.90 then
		local ink = core:Clone()
		ink.Name = core.Name .. "_Ink"
		ink.Color = ColorSequence.new(inkColor)
		ink.LightEmission = 0
		ink.LightInfluence = 0
		ink.Brightness = 1.0
		ink.ZOffset = core.ZOffset - 1.5
		ink.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, sizePeak * 0.45),
			NumberSequenceKeypoint.new(0.28, sizePeak * 1.32),
			NumberSequenceKeypoint.new(1, 0),
		})
		ink.Speed = NumberRange.new(speedMax * 0.45, speedMax * 1.25)
		ink.Parent = anchor
		ink:Emit(math.max(1, math.floor(emitN * 0.7)))
	end
	AAA.TrackPart(scope, anchor, life + 0.25)
end

-- 7. Animated Flipdeck Flipbook Emitter
function AAA.SpawnFlipbookAt(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	pos: Vector3,
	flipbookKey: string,
	colorSeq: ColorSequence,
	size: number,
	life: number,
	orientation: Enum.ParticleOrientation?,
	lightEmission: number?
)
	if not VFXAssets.GetFlipbook(flipbookKey) then
		return
	end
	local anchor = VFXToolkit.MakeSafePart(folder, "FB_" .. flipbookKey, Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(pos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local fb = VFXToolkit.SpawnFlipbookBurst(anchor, flipbookKey, {
		Count = 1,
		Size = size,
		Lifetime = life,
		Color = colorSeq,
		Orientation = orientation,
		LightEmission = lightEmission or 0.85,
		Brightness = 3.8,
	})
	if fb then
		scope.AddInstance(fb)
	end
	AAA.TrackPart(scope, anchor, life + 0.22)
end

-- 8. Grounded Expanding Shockwave Ring (Hollow MachRing 3D Collar + Full-360 Wave_7 Ring — ZERO solid discs!)
function AAA.SpawnGroundShockwave(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	startRadius: number,
	endRadius: number,
	coreColor: Color3,
	inkColor: Color3,
	duration: number,
	ringMeshKey: string?
)
	local p = Vector3.new(floorPos.X, floorPos.Y + 0.10, floorPos.Z)
	local ringMesh = makeNoCollideMesh(
		ringMeshKey or "AAA_MachRing",
		folder,
		"GroundMachRing",
		Vector3.new(startRadius * 1.80, math.clamp(startRadius * 0.11, 0.08, 0.25), startRadius * 1.80),
		CFrame.new(p),
		coreColor,
		Enum.Material.Neon,
		0.43
	)
	local mTw = TweenService:Create(ringMesh, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endRadius * 1.85, 0.12, endRadius * 1.85),
		CFrame = CFrame.new(p) * CFrame.Angles(0, math.rad(72), 0),
		Transparency = 1,
	})
	scope.AddTween(mTw)
	mTw:Play()
	AAA.TrackPart(scope, ringMesh, duration + 0.08)

	local anchor = VFXToolkit.MakeSafePart(folder, "GroundShockwaveAnchor", Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(p), coreColor, Enum.Material.SmoothPlastic, 1)
	local att = Instance.new("Attachment")
	att.Parent = anchor

	local peCore = Instance.new("ParticleEmitter")
	peCore.Texture = AAA.GetTex("Wave_7")
	peCore.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	peCore.EmissionDirection = Enum.NormalId.Top
	peCore.LockedToPart = true
	peCore.Speed = NumberRange.new(0.01)
	peCore.Rate = 0
	peCore.Lifetime = NumberRange.new(duration)
	peCore.LightEmission = 0.56
	peCore.LightInfluence = 0
	peCore.Brightness = 1.65
	peCore.Color = ColorSequence.new(coreColor)
	peCore.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, startRadius * 2),
		NumberSequenceKeypoint.new(1, endRadius * 2),
	})
	peCore.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.56, 0.57),
		NumberSequenceKeypoint.new(1, 1),
	})
	peCore.ZOffset = 0.25
	peCore.Parent = att
	peCore:Emit(1)

	local peInk = peCore:Clone()
	peInk.Color = ColorSequence.new(inkColor)
	peInk.LightEmission = 0
	peInk.Brightness = 1.0
	peInk.ZOffset = -0.18
	peInk.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, startRadius * 2.18),
		NumberSequenceKeypoint.new(1, endRadius * 2.18),
	})
	peInk.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.44),
		NumberSequenceKeypoint.new(1, 1),
	})
	peInk.Parent = att
	peInk:Emit(1)

	AAA.TrackPart(scope, anchor, duration + 0.16)
end

-- 9. Sculpted Asymmetric Tectonic Crater (CraterRim 3D mesh + Glowing Fissures + Flying Rock Splinters — ZERO pebble donuts!)
function AAA.SpawnCraterSlabs(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	radius: number,
	slabCount: number,
	rockColor: Color3,
	glowColor: Color3?,
	holdDuration: number,
	craterMeshKey: string?
)
	local yaw = ((floorPos.X * 13 + floorPos.Z * 7) % 628) * 0.01
	local startCF = CFrame.new(floorPos.X, floorPos.Y - radius * 0.25, floorPos.Z) * CFrame.Angles(0, yaw, 0)
	local upCF = CFrame.new(floorPos.X, floorPos.Y + radius * 0.11, floorPos.Z) * CFrame.Angles(0, yaw, 0)

	local rim = makeNoCollideMesh(
		craterMeshKey or "AAA_CraterRim",
		folder,
		"SculptedCraterRim",
		Vector3.new(radius * 1.82, radius * 0.27, radius * 1.82),
		startCF,
		rockColor,
		Enum.Material.Basalt,
		0
	)
	local popTw = TweenService:Create(rim, TweenInfo.new(0.10, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = upCF,
	})
	scope.AddTween(popTw)
	popTw:Play()

	scope.Delay(holdDuration, function()
		if rim.Parent then
			local sinkTw = TweenService:Create(rim, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(floorPos.X, floorPos.Y - radius * 0.55, floorPos.Z) * CFrame.Angles(0, yaw, 0),
				Transparency = 1,
			})
			scope.AddTween(sinkTw)
			sinkTw:Play()
		end
	end)
	AAA.TrackPart(scope, rim, holdDuration + 0.55)

	-- 6 ballistic airborne rock splinters launched outward on gravity arcs
	local flyN = math.clamp(math.floor(slabCount * 0.45), 4, 8)
	for i = 1, flyN do
		local ang = (i / flyN) * math.pi * 2 + yaw
		local p0 = Vector3.new(floorPos.X + math.cos(ang) * radius * 0.45, floorPos.Y + 0.5, floorPos.Z + math.sin(ang) * radius * 0.45)
		local pPeak = Vector3.new(floorPos.X + math.cos(ang) * radius * 1.22, floorPos.Y + radius * (0.28 + (i % 3) * 0.16), floorPos.Z + math.sin(ang) * radius * 1.22)
		local sz = radius * (0.076 + (i % 3) * 0.024)
		local rock = makeNoCollideMesh(
			if i % 2 == 0 then "MiniRock1" else "MiniRock2",
			folder,
			"CraterSplinter",
			Vector3.new(sz * 1.2, sz * 0.9, sz * 1.1),
			CFrame.new(p0) * CFrame.Angles(i, i * 1.3, 0),
			rockColor,
			Enum.Material.Basalt,
			0
		)
		local flyTw = TweenService:Create(rock, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(pPeak) * CFrame.Angles(i + 3.2, i * 2.1, 1.8),
			Transparency = 1,
		})
		scope.AddTween(flyTw)
		flyTw:Play()
		AAA.TrackPart(scope, rock, 0.50)
	end

	-- Shattered dust & gravel burst
	local chipAnchor, _ = VFXToolkit.EmitSpriteBurst(folder, Vector3.new(floorPos.X, floorPos.Y + 0.45, floorPos.Z), AAA.GetTex("Debris_1"), math.max(10, flyN * 2), {
		Name = "CraterChips",
		Color = ColorSequence.new(rockColor),
		Size = NumberSequence.new(radius * 0.08, radius * 0.02),
		Speed = NumberRange.new(16, 32),
		Lifetime = NumberRange.new(0.40, 0.85),
		SpreadAngle = Vector2.new(62, 62),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -72, 0),
		LightEmission = 0,
		Brightness = 1.0,
		Drag = 1.1,
	})
	AAA.TrackPart(scope, chipAnchor, 0.98)

	if glowColor then
		AAA.SpawnFlipbookAt(
			scope,
			folder,
			Vector3.new(floorPos.X, floorPos.Y + 0.20, floorPos.Z),
			"FB_Cracks_1",
			ColorSequence.new(glowColor, rockColor),
			radius * 2.25,
			math.min(1.8, holdDuration + 0.35),
			Enum.ParticleOrientation.VelocityPerpendicular,
			0.82
		)
	end
end

-- 10. Volumetric Swirling AAA Plasma Beam (Trail_20/21 + 3D HelixVortex + Hollow MachRing + Stream Core + ImpactCrown!)
function AAA.SpawnBeamAssembly(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	origin: Vector3,
	target: Vector3,
	coreRadius: number,
	outerRadius: number,
	coreColor: Color3,
	midColor: Color3,
	darkColor: Color3,
	coilCount: number,
	duration: number,
	followMuzzle: (() -> Vector3)?,
	helixMeshKey: string?,
	ringMeshKey: string?,
	streamMeshKey: string?
)
	local dir = target - origin
	if dir.Magnitude < 0.08 then
		return
	end
	local len = dir.Magnitude
	local dirUnit = dir.Unit
	local lookCF = CFrame.lookAt(origin, origin + dirUnit)

	local host = VFXToolkit.MakeSafePart(folder, "VolumetricBeamHost", Enum.PartType.Ball, Vector3.one * 0.2, lookCF, midColor, Enum.Material.SmoothPlastic, 1)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.zero
	a0.Parent = host
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0, -2)
	a1.Parent = host

	local unitId = if streamMeshKey then string.match(streamMeshKey, "^([%w]+)__") else nil
	local score = if unitId then CastArt[unitId] else nil
	local coreTex = (score and score.Images.BeamCore) or AAA.GetTex("Trail_1")
	local sheathTex = (score and score.Images.Flow) or AAA.GetTex("Trail_14")
	local darkTex = (score and score.Images.BeamEdge) or AAA.GetTex("Trail_21")

	local coreBeam = Instance.new("Beam")
	coreBeam.Attachment0 = a0
	coreBeam.Attachment1 = a1
	coreBeam.Width0 = coreRadius * 1.25
	coreBeam.Width1 = coreRadius * 1.55
	coreBeam.FaceCamera = true
	coreBeam.LightEmission = if score then 0.53 else 1.0
	coreBeam.LightInfluence = 0
	coreBeam.Brightness = if score then 1.16 else 2.1
	coreBeam.Texture = coreTex
	coreBeam.TextureMode = Enum.TextureMode.Wrap
	coreBeam.TextureLength = math.max(8, outerRadius * 3.2)
	coreBeam.TextureSpeed = 14.0
	coreBeam.Color = if score then ColorSequence.new(coreColor, midColor) else ColorSequence.new(coreColor)
	coreBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.85, 0.16),
		NumberSequenceKeypoint.new(1, 0.75),
	})
	coreBeam.Parent = host

	local swirlBeams: { { Beam: Beam, Tip: Attachment, Phase: number, BaseCurve: number, BaseW: number } } = {}
	for sIdx = 1, 3 do
		local rollDeg = (sIdx - 1) * 60
		local sa0 = Instance.new("Attachment")
		sa0.Position = Vector3.zero
		sa0.Orientation = Vector3.new(0, 0, rollDeg)
		sa0.Parent = host
		local sa1 = Instance.new("Attachment")
		sa1.Position = Vector3.new(0, 0, -2)
		sa1.Orientation = Vector3.new(0, 0, rollDeg)
		sa1.Parent = host
		local sb = Instance.new("Beam")
		sb.Attachment0 = sa0
		sb.Attachment1 = sa1
		sb.Segments = 22
		sb.FaceCamera = false
		local isDark = (sIdx == 3)
		sb.Texture = if isDark then darkTex else sheathTex
		sb.TextureMode = Enum.TextureMode.Wrap
		sb.TextureLength = math.max(8, outerRadius * 4.0)
		sb.TextureSpeed = if isDark then 8.5 else (11.0 + sIdx * 1.8)
		sb.LightEmission = if isDark then 0.20 elseif score then 0.36 else 0.86
		sb.LightInfluence = 0
		sb.Brightness = if isDark then 0.85 elseif score then 1.07 else 1.65
		sb.Width0 = outerRadius * (if isDark then 1.35 else 1.15)
		sb.Width1 = outerRadius * (if isDark then 1.65 else 1.45)
		sb.Color = if isDark then ColorSequence.new(darkColor, midColor) else ColorSequence.new(coreColor, midColor)
		sb.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if isDark then 0.42 else 0.28),
			NumberSequenceKeypoint.new(0.85, if isDark then 0.58 else 0.42),
			NumberSequenceKeypoint.new(1, 1),
		})
		sb.Parent = host
		table.insert(swirlBeams, { Beam = sb, Tip = sa1, Phase = sIdx * 2.09, BaseCurve = outerRadius * 0.42, BaseW = sb.Width0 })

		local twA = TweenService:Create(sa1, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = Vector3.new(0, 0, -len) })
		scope.AddTween(twA)
		twA:Play()
	end

	local growTw = TweenService:Create(a1, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = Vector3.new(0, 0, -len) })
	scope.AddTween(growTw)
	growTw:Play()

	-- Spinning 3D sculpted HelixVortex coiled around the beam shaft!
	local helixMesh = makeNoCollideMesh(
		helixMeshKey or "AAA_HelixVortex",
		folder,
		"BeamHelixVortex",
		Vector3.new(outerRadius * 2.5, len * 0.92, outerRadius * 2.5),
		lookCF * CFrame.new(0, 0, -len * 0.48) * CFrame.Angles(-math.pi / 2, 0, 0),
		midColor,
		Enum.Material.Neon,
		0.24
	)
	AAA.TrackPart(scope, helixMesh, duration + 0.12)

	local streamMesh: BasePart? = nil
	if streamMeshKey then
		streamMesh = makeNoCollideMesh(
			streamMeshKey,
			folder,
			"BeamCoreStream",
			Vector3.new(outerRadius * 1.65, outerRadius * 1.35, len * 0.96),
			lookCF * CFrame.new(0, 0, -len * 0.50),
			coreColor,
			Enum.Material.Neon,
			0.16
		)
		AAA.TrackPart(scope, streamMesh :: BasePart, duration + 0.12)
	end
	local muzzleOrb = VFXToolkit.MakeSafePart(folder, "BeamMuzzleOrb", Enum.PartType.Ball, Vector3.one * (coreRadius * 1.9), CFrame.new(origin), coreColor, Enum.Material.Neon, 0.08)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not host.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.12, duration))
		if followMuzzle then
			local muzzle = followMuzzle()
			local liveLength = (target - muzzle).Magnitude
			if liveLength > 0.08 then
				lookCF = CFrame.lookAt(muzzle, target)
				len = liveLength
				host.CFrame = lookCF
				muzzleOrb.CFrame = lookCF
				if elapsed >= 0.08 then
					local tipPos = Vector3.new(0, 0, -len)
					a1.Position = tipPos
					for _, item in ipairs(swirlBeams) do item.Tip.Position = tipPos end
				end
			end
		end
		local fadeMult = if u > 0.72 then (1 - clamp01((u - 0.72) / 0.28)) else 1
		coreBeam.Width0 = coreRadius * 1.25 * fadeMult
		coreBeam.Width1 = coreRadius * 1.55 * fadeMult
		for _, item in ipairs(swirlBeams) do
			local wave = math.sin(elapsed * 28 + item.Phase) * item.BaseCurve * fadeMult
			item.Beam.CurveSize0 = wave
			item.Beam.CurveSize1 = -wave * 0.85
			item.Beam.Width0 = item.BaseW * fadeMult
			item.Beam.Width1 = item.BaseW * 1.25 * fadeMult
		end
		if helixMesh.Parent then
			local spin = elapsed * 13.5
			local rad = outerRadius * (2.25 + 0.35 * math.sin(elapsed * 18)) * math.max(0.12, fadeMult)
			helixMesh.Size = Vector3.new(rad, len * clamp01(elapsed / 0.10) * 0.92 + 0.4, rad)
			helixMesh.CFrame = lookCF * CFrame.new(0, 0, -len * 0.48) * CFrame.Angles(-math.pi / 2, spin, 0)
			helixMesh.Transparency = 0.45 + (1 - fadeMult) * 0.55
		end
		if streamMesh and streamMesh.Parent then
			local reachLen = len * clamp01(elapsed / 0.08) * 0.96 + 0.4
			local coreW = math.max(0.28, outerRadius * (if score then 0.68 else 1.55) * (1 + 0.12 * math.sin(elapsed * 24)) * math.max(0.12, fadeMult))
			streamMesh.Size = Vector3.new(coreW, coreW * 0.82, reachLen)
			streamMesh.CFrame = lookCF * CFrame.new(0, 0, -reachLen * 0.5) * CFrame.Angles(0, 0, -elapsed * 11.0)
			streamMesh.Transparency = 1 - fadeMult * (if score then 0.54 else 0.82)
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
	AAA.TrackPart(scope, host, duration + 0.14)

	-- Sliding HOLLOW 3D MachRing supersonic collars flying muzzle -> target!
	local ringCount = math.max(1, math.ceil((coilCount + 1) * VFXToolkit.GetQualityScale()))
	for i = 1, ringCount do
		scope.Delay((i - 1) * math.min(0.085, duration * 0.15), function()
			local ring = makeNoCollideMesh(
				ringMeshKey or "AAA_MachRing",
				folder,
				"BeamMachRing",
				Vector3.new(outerRadius * 1.84, math.max(0.16, outerRadius * 0.23), outerRadius * 1.84),
				lookCF * CFrame.new(0, 0, -1.6) * CFrame.Angles(math.pi / 2, 0, 0),
				if i % 2 == 1 then coreColor else midColor,
				Enum.Material.Neon,
				0.43
			)
			local cTw = TweenService:Create(ring, TweenInfo.new(math.max(0.18, duration * 0.58), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = lookCF * CFrame.new(0, 0, -len * 0.94) * CFrame.Angles(math.pi / 2, 0, math.rad(120)),
				Size = Vector3.new(outerRadius * 2.8, math.max(0.10, outerRadius * 0.15), outerRadius * 2.8),
				Transparency = 1,
			})
			scope.AddTween(cTw)
			cTw:Play()
			AAA.TrackPart(scope, ring, duration * 0.65 + 0.08)
		end)
	end

	-- Crisp muzzle flare + 3D AAA_ImpactCrown spike explosion at target
	local mzTw = TweenService:Create(muzzleOrb, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = Vector3.one * (coreRadius * 0.35),
		Transparency = 1,
	})
	scope.AddTween(mzTw)
	mzTw:Play()
	AAA.TrackPart(scope, muzzleOrb, duration + 0.08)

	AAA.SpawnImpactCrown(scope, folder, target, outerRadius * 2.4, coreColor, midColor, math.min(0.55, duration * 0.85))
	AAA.EmitInkedBurst(scope, folder, target, "Blast_12", coreColor, midColor, darkColor, 3, outerRadius * 2.6, 4.0, math.min(0.45, duration * 0.75), 0.92)

	-- Helical plasma ribbon strands
	for c = 1, math.min(2, coilCount) do
		AAA.SpawnHelicalTrail(
			scope,
			folder,
			lookCF * CFrame.Angles(0, 0, (c / math.max(1, coilCount)) * math.pi * 2),
			len,
			outerRadius * 1.05,
			outerRadius * 1.75,
			2.4,
			if c % 2 == 1 then midColor else coreColor,
			darkColor,
			math.min(duration, 0.62),
			math.max(0.42, outerRadius * 0.28)
		)
	end

	-- High-speed velocity-parallel Line_18 needles streaking down the beam
	local sparkA, _ = VFXToolkit.EmitSpriteBurst(folder, origin + dirUnit * (len * 0.18), AAA.GetTex("Line_18"), 14, {
		Name = "BeamStreaks",
		AnchorCFrame = lookCF,
		Color = ColorSequence.new(coreColor, midColor),
		Size = NumberSequence.new(math.clamp(outerRadius * 0.42, 0.55, 1.7), 0),
		Speed = NumberRange.new(len * 1.5, len * 2.3),
		Lifetime = NumberRange.new(0.20, 0.36),
		SpreadAngle = Vector2.new(10, 10),
		EmissionDirection = Enum.NormalId.Front,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 1.0,
		Brightness = 2.3,
		Drag = 1.6,
	})
	AAA.TrackPart(scope, sparkA, 0.52)

	local anchor = VFXToolkit.MakeSafePart(folder, "BeamLight", Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(origin + dirUnit * (len * 0.38)), midColor, Enum.Material.SmoothPlastic, 1)
	VFXToolkit.TrySpawnLight(anchor, midColor, 1.9, math.min(26, outerRadius * 8), duration, scope)
	AAA.TrackPart(scope, anchor, duration + 0.1)
end

-- 11. Live-Sweeping 3D Bespoke Anime Crescent Slash (SlashCrescent 3D Mesh + Brush Trail_17!)
function AAA.SpawnArcSlash(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	cf: CFrame,
	radius: number,
	thickness: number,
	coreColor: Color3,
	midColor: Color3,
	darkColor: Color3,
	sweepDeg: number,
	duration: number,
	crescentMeshKey: string?
)
	local halfRad = math.rad(math.clamp(sweepDeg, 90, 260)) * 0.5
	local sweepDur = math.clamp(duration * 0.45, 0.12, 0.24)
	local bladeW = math.max(0.57, thickness * 1.36)
	local chosenKey = crescentMeshKey or "AAA_SlashCrescent"
	local fwdFlip = getHandoffForwardCF(chosenKey)

	-- Bespoke 3D Sculpted Double-Crescent Mesh sweeping dynamically through the arc!
	local crescent = makeNoCollideMesh(
		chosenKey,
		folder,
		"SlashCrescent3D",
		Vector3.new(radius * 1.58, math.max(0.17, bladeW * 0.30), radius * 1.84),
		cf * CFrame.Angles(0, -halfRad * 0.65, 0) * fwdFlip,
		midColor,
		Enum.Material.Neon,
		0.05
	)
	local hasSA = crescent:FindFirstChildWhichIsA("SurfaceAppearance") ~= nil
	if not hasSA then
		crescent.Transparency = 0.31
	end
	local cTw = TweenService:Create(crescent, TweenInfo.new(duration * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = cf * CFrame.Angles(0, halfRad * 0.85, 0) * CFrame.new(0, 0, -radius * 0.28) * fwdFlip,
		Size = Vector3.new(radius * 1.95, math.max(0.12, bladeW * 0.20), radius * 2.16),
		Transparency = 1,
	})
	scope.AddTween(cTw)
	cTw:Play()
	AAA.TrackPart(scope, crescent, duration + 0.08)

	-- Inner hot-white core crescent slightly offset for authentic anime 2-tone layering (skip heavy opaque duplicate when alpha SurfaceAppearance already paints core+ink!)
	local innerCrescent = makeNoCollideMesh(
		chosenKey,
		folder,
		"SlashCrescentCore",
		Vector3.new(radius * 1.35, math.max(0.12, bladeW * 0.18), radius * 1.63),
		cf * CFrame.Angles(0, -halfRad * 0.55, 0) * CFrame.new(0, 0.12, 0) * fwdFlip,
		coreColor,
		Enum.Material.Neon,
		if hasSA then 0.28 else 0.22
	)
	local icTw = TweenService:Create(innerCrescent, TweenInfo.new(duration * 0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = cf * CFrame.Angles(0, halfRad * 0.90, 0) * CFrame.new(0, 0.14, -radius * 0.34) * fwdFlip,
		Size = Vector3.new(radius * 1.81, 0.11, radius * 2.01),
		Transparency = 1,
	})
	scope.AddTween(icTw)
	icTw:Play()
	AAA.TrackPart(scope, innerCrescent, duration + 0.08)

	-- Sweeping brush-stroke Trail_17 + dark-ink Trail_18 ribbons
	local head = VFXToolkit.MakeSafePart(folder, "SlashSweepTip", Enum.PartType.Ball, Vector3.one * 0.22, cf * CFrame.new(0, 0, -radius), coreColor, Enum.Material.Neon, 1)
	local function addRibbon(offset0: Vector3, offset1: Vector3, col: Color3, le: number, texKey: string)
		local p0 = Instance.new("Attachment"); p0.Position = offset0; p0.Parent = head
		local p1 = Instance.new("Attachment"); p1.Position = offset1; p1.Parent = head
		local tr = Instance.new("Trail")
		tr.Attachment0 = p0; tr.Attachment1 = p1
		tr.Texture = AAA.GetTex(texKey)
		tr.Lifetime = math.clamp(duration * 0.82, 0.24, 0.52)
		tr.MinLength = 0.04
		tr.LightEmission = le
		tr.LightInfluence = 0
		tr.Brightness = if le > 0.3 then 1.85 else 0.9
		tr.Color = ColorSequence.new(col)
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.45, 0.86),
			NumberSequenceKeypoint.new(1, 0),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.04),
			NumberSequenceKeypoint.new(0.65, 0.20),
			NumberSequenceKeypoint.new(1, 1),
		})
		tr.Parent = head
	end
	addRibbon(Vector3.new(0, 0, -bladeW * 0.82), Vector3.new(0, 0, bladeW * 0.82), midColor, 0.96, "Trail_17")
	addRibbon(Vector3.new(0, -bladeW * 0.45, 0), Vector3.new(0, bladeW * 0.45, 0), coreColor, 1.0, "Trail_13")
	addRibbon(Vector3.new(0, 0, -bladeW * 1.08), Vector3.new(0, 0, bladeW * 1.08), darkColor, 0.0, "Trail_18")
	AAA.TrackPart(scope, head, duration + 0.50)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not head.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local u = clamp01((os.clock() - startClk) / sweepDur)
		local eased = 1 - (1 - u) * (1 - u) * (1 - u)
		local ang = -halfRad + (halfRad * 2) * eased
		head.CFrame = cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -radius)
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end

	-- Crisp tangential slash sparks
	local sparkA, _ = VFXToolkit.EmitSpriteBurst(folder, cf.Position + cf.LookVector * (radius * 0.65), AAA.GetTex("Line_18"), 10, {
		Name = "SlashSparks",
		Color = ColorSequence.new(coreColor, midColor),
		Size = NumberSequence.new(math.clamp(radius * 0.14, 0.4, 1.2), 0),
		Speed = NumberRange.new(14, 28),
		Lifetime = NumberRange.new(0.18, 0.32),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 1.0,
		Brightness = 6.2,
		Drag = 3.0,
	})
	AAA.TrackPart(scope, sparkA, 0.45)
end

-- 12. Zero-Skybox Local Domain Dome
function AAA.SpawnInvertedDomainDome(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	center: Vector3,
	startRadius: number,
	endRadius: number,
	color: Color3,
	transparency: number,
	duration: number
): Part
	local dome = VFXToolkit.MakeSafePart(folder, "InvertedDomainDome", Enum.PartType.Ball, Vector3.one * (startRadius * 2), CFrame.new(center), color, Enum.Material.Neon, math.max(0.84, transparency))
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Scale = Vector3.new(-1, 1, 1)
	sm.Parent = dome

	local tw = TweenService:Create(dome, TweenInfo.new(duration * 0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * (endRadius * 2),
	})
	scope.AddTween(tw)
	tw:Play()
	scope.Delay(duration * 0.72, function()
		if dome.Parent then
			local outTw = TweenService:Create(dome, TweenInfo.new(duration * 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			})
			scope.AddTween(outTw)
			outTw:Play()
		end
	end)
	AAA.TrackPart(scope, dome, duration + 0.15)

	AAA.CreateBezierBeamRing(scope, folder, CFrame.new(center + Vector3.new(0, 0.22, 0)), endRadius * 0.96, 0.56, "Trail_20", color, 2.2, duration * 0.92)
	AAA.CreateBezierBeamRing(scope, folder, CFrame.new(center + Vector3.new(0, 0.30, 0)), endRadius * 0.62, 0.36, "Trail_1", color, -2.8, duration * 0.92)
	return dome
end

-- 13. 80/20 Cel Smoke Cloud Sandwich
function AAA.SpawnSmokeSandwich(scope: VFXToolkit.VisualScope, folder: Folder, pos: Vector3, radius: number, count: number, smokeColor: Color3, duration: number)
	local emitN = math.max(3, math.floor(count * VFXToolkit.GetQualityScale()))
	local anchor, _ = VFXToolkit.EmitSpriteBurst(folder, pos, AAA.GetTex("Smoke_9"), emitN, {
		Name = "SmokeSandwich",
		Color = ColorSequence.new(smokeColor),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.42),
			NumberSequenceKeypoint.new(0.45, radius * 1.12),
			NumberSequenceKeypoint.new(1, radius * 1.42),
		}),
		Speed = NumberRange.new(radius * 0.75, radius * 2.0),
		Lifetime = NumberRange.new(duration * 0.62, duration),
		LightEmission = 0,
		Brightness = 1.0,
		Drag = 4.2,
		ZOffset = -1.0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(0.65, 0.50),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	AAA.TrackPart(scope, anchor, duration + 0.2)
end

-- 14. Floating Reflective Shards / Shattered Mirror Plates
function AAA.SpawnFloatingShards(scope: VFXToolkit.VisualScope, folder: Folder, center: Vector3, radius: number, count: number, shardColor: Color3, rimColor: Color3, duration: number, shatterAt: number?)
	local n = math.max(6, math.floor(count * math.max(0.65, VFXToolkit.GetQualityScale())))
	for i = 1, n do
		local ang = (i / n) * math.pi * 2
		local h = (i % 3 - 1) * 1.9
		local p = center + Vector3.new(math.cos(ang) * radius, h, math.sin(ang) * radius)
		local shard = Instance.new("WedgePart")
		shard.Name = "FloatingShard"
		shard.Size = Vector3.new(0.28, 3.0, 1.15)
		shard.CFrame = CFrame.lookAt(p, center) * CFrame.Angles(0, 0, if i % 2 == 0 then 0.16 else -0.16)
		shard.Color = if i % 2 == 0 then shardColor else rimColor
		shard.Material = if i % 2 == 0 then Enum.Material.Glass else Enum.Material.Neon
		shard.Transparency = 0.14
		shard.Anchored = true; shard.CanCollide = false; shard.CanTouch = false; shard.CanQuery = false; shard.CastShadow = false
		shard.Parent = folder
		if shatterAt and shatterAt < duration then
			scope.Delay(shatterAt, function()
				if shard.Parent then
					local outPos = p + (p - center).Unit * (radius * 2.0) + Vector3.new(0, if i % 2 == 0 then 2.6 else -1.4, 0)
					local tw = TweenService:Create(shard, TweenInfo.new(duration - shatterAt, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = CFrame.new(outPos) * CFrame.Angles(i, i * 1.7, i * 0.6),
						Transparency = 1,
					})
					scope.AddTween(tw)
					tw:Play()
				end
			end)
		end
		AAA.TrackPart(scope, shard, duration + 0.15)
	end
end

-- 15. Roaring Multi-Layer Sculpted 3D Anime Ki Aura (Dual Counter-Rotating AuraCrown Meshes — ZERO spaghetti noodles!)
function AAA.SpawnEnergyAura(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	radius: number,
	height: number,
	coreColor: Color3,
	midColor: Color3,
	duration: number,
	auraMeshKey: string?
)
	local p = Vector3.new(floorPos.X, floorPos.Y + 0.12, floorPos.Z)
	local chosenAura = auraMeshKey or "AAA_AuraCrown"

	-- Outer vivid sculpted 3D flame crown + Inner blazing core crown
	local outerCrown = makeNoCollideMesh(
		chosenAura,
		folder,
		"AuraCrownOuter",
		Vector3.new(radius * 2.02, height * 0.68, radius * 2.02),
		CFrame.new(p.X, p.Y + height * 0.36, p.Z),
		midColor,
		Enum.Material.Neon,
		0.55
	)
	local innerCrown = makeNoCollideMesh(
		chosenAura,
		folder,
		"AuraCrownInner",
		Vector3.new(radius * 1.43, height * 0.46, radius * 1.43),
		CFrame.new(p.X, p.Y + height * 0.28, p.Z) * CFrame.Angles(0, math.pi / 4, 0),
		coreColor,
		Enum.Material.Neon,
		0.59
	)
	AAA.TrackPart(scope, outerCrown, duration + 0.12)
	AAA.TrackPart(scope, innerCrown, duration + 0.12)

	-- Live pulsing, breathing, counter-spinning Ki flame motion!
	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not outerCrown.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.12, duration))
		local env = if u < 0.15 then (u / 0.15) elseif u > 0.78 then (1 - (u - 0.78) / 0.22) else 1
		local pulse = 1 + 0.10 * math.sin(elapsed * 24)
		local hPulse = 1 + 0.14 * math.sin(elapsed * 19 + 0.8)

		outerCrown.Size = Vector3.new(radius * 2.02 * pulse * env, height * 0.68 * hPulse * env, radius * 2.02 * pulse * env)
		outerCrown.CFrame = CFrame.new(p.X, p.Y + outerCrown.Size.Y * 0.44, p.Z) * CFrame.Angles(0, elapsed * 3.6, 0)
		outerCrown.Transparency = 0.55 + (1 - env) * 0.45

		if innerCrown.Parent then
			innerCrown.Size = Vector3.new(radius * 1.43 * (2 - pulse) * env, height * 0.46 * hPulse * env, radius * 1.43 * (2 - pulse) * env)
			innerCrown.CFrame = CFrame.new(p.X, p.Y + innerCrown.Size.Y * 0.42, p.Z) * CFrame.Angles(0, -elapsed * 5.2 + 0.7, 0)
			innerCrown.Transparency = 0.59 + (1 - env) * 0.41
		end

		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end

	-- Ground hollow shock collar + roaring flame ring + crisp rising Circle_19 embers (NO soap bubbles!)
	AAA.CreateBezierBeamRing(scope, folder, CFrame.new(p + Vector3.new(0, 0.12, 0)), radius * 1.05, 0.38, "Trail_24", midColor, 4.8, duration)

	local sparkAnchor, _ = VFXToolkit.EmitSpriteBurst(folder, p + Vector3.new(0, 0.3, 0), AAA.GetTex("Circle_19"), 18, {
		Name = "AuraEmbers",
		Color = ColorSequence.new(coreColor, midColor),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.48), NumberSequenceKeypoint.new(0.5, 0.26), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(height * 1.15, height * 2.2),
		Lifetime = NumberRange.new(duration * 0.42, duration * 0.88),
		SpreadAngle = Vector2.new(34, 34),
		EmissionDirection = Enum.NormalId.Top,
		LightEmission = 1.0,
		Brightness = 5.5,
		Drag = 1.8,
	})
	AAA.TrackPart(scope, sparkAnchor, duration + 0.18)

	-- 4 levitating pebbles orbiting gently around base
	for i = 1, 4 do
		local a = (i / 4) * math.pi * 2 + 0.35
		local rPos = p + Vector3.new(math.cos(a) * radius * 1.08, 0.22, math.sin(a) * radius * 1.08)
		local peb = makeNoCollideMesh("MiniRock1", folder, "AuraPebble", Vector3.new(0.48, 0.54, 0.44), CFrame.new(rPos) * CFrame.Angles(i, i * 0.8, 0), Color3.fromRGB(76, 80, 92), Enum.Material.Basalt, 0)
		local tw = TweenService:Create(peb, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(rPos + Vector3.new(0, height * 0.58, 0)) * CFrame.Angles(i + 2.4, i + 1.8, 1.2),
			Transparency = 1,
		})
		scope.AddTween(tw)
		tw:Play()
		AAA.TrackPart(scope, peb, duration + 0.10)
	end
end

-- 16. Turbulent 3D Orbital Charge Sphere (Unit Orb mesh or Sphere core + spinning hollow MachRing gyros!)
function AAA.SpawnOrbitalCharge(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	startPos: Vector3,
	endPos: Vector3,
	startRadius: number,
	endRadius: number,
	coreColor: Color3,
	midColor: Color3,
	duration: number,
	followCenter: (() -> Vector3)?,
	orbMeshKey: string?,
	ringMeshKey: string?
): BasePart
	local orb: BasePart
	if orbMeshKey then
		orb = makeNoCollideMesh(
			orbMeshKey,
			folder,
			"OrbitalCore",
			scalePreservingAspect(orbMeshKey, startRadius * 2.25, Vector3.one * (startRadius * 1.95)),
			CFrame.new(startPos),
			coreColor,
			Enum.Material.Neon,
			0.06
		)
	else
		orb = VFXToolkit.MakeSafePart(folder, "OrbitalCore", Enum.PartType.Ball, Vector3.one * (startRadius * 1.85), CFrame.new(startPos), coreColor, Enum.Material.Neon, 0.06)
	end
	local rimShell: BasePart
	if orbMeshKey then
		rimShell = makeNoCollideMesh(
			orbMeshKey,
			folder,
			"OrbitalRim",
			scalePreservingAspect(orbMeshKey, startRadius * 2.75, Vector3.one * (startRadius * 2.35)),
			CFrame.new(startPos),
			midColor,
			Enum.Material.Neon,
			0.52
		)
	else
		rimShell = VFXToolkit.MakeSafePart(folder, "OrbitalRim", Enum.PartType.Ball, Vector3.one * (startRadius * 2.25), CFrame.new(startPos), midColor, Enum.Material.ForceField, 0.16)
	end
	local orbInfo = if orbMeshKey then VFXAssets.GetSkillMeshInfoByName(orbMeshKey) else nil
	local hasSculptedRings = orbInfo ~= nil and orbInfo.MeshSize.X > 1.25
	local chosenRing = ringMeshKey or "AAA_MachRing"
	local gyro1: BasePart? = nil
	local gyro2: BasePart? = nil
	if not hasSculptedRings or ringMeshKey ~= nil then
		gyro1 = makeNoCollideMesh(chosenRing, folder, "OrbitalGyro1", Vector3.new(startRadius * 3.1, startRadius * 0.42, startRadius * 3.1), CFrame.new(startPos), midColor, Enum.Material.Neon, 0.26)
		gyro2 = makeNoCollideMesh(chosenRing, folder, "OrbitalGyro2", Vector3.new(startRadius * 2.75, startRadius * 0.34, startRadius * 2.75), CFrame.new(startPos) * CFrame.Angles(math.pi / 2, 0.5, 0), coreColor, Enum.Material.Neon, 0.32)
		AAA.TrackPart(scope, gyro1 :: BasePart, duration + 0.12)
		AAA.TrackPart(scope, gyro2 :: BasePart, duration + 0.12)
	end
	AAA.TrackPart(scope, orb, duration + 0.12)
	AAA.TrackPart(scope, rimShell, duration + 0.12)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not orb.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.08, duration))
		local eased = u * u * (3 - 2 * u)
		local pos = if followCenter then followCenter() else startPos:Lerp(endPos, eased)
		local r = startRadius + (endRadius - startRadius) * eased
		if orbMeshKey then
			orb.CFrame = CFrame.new(pos) * CFrame.Angles(elapsed * 2.6, elapsed * 4.4, elapsed * 1.4)
			orb.Size = scalePreservingAspect(orbMeshKey, r * 2.25, Vector3.one * (r * 1.95))
		else
			orb.CFrame = CFrame.new(pos)
			orb.Size = Vector3.one * (r * 1.85)
		end
		if rimShell.Parent then
			if orbMeshKey then
				rimShell.CFrame = CFrame.new(pos) * CFrame.Angles(-elapsed * 2.2, -elapsed * 3.8, elapsed * 1.9)
				rimShell.Size = scalePreservingAspect(orbMeshKey, r * 2.75, Vector3.one * (r * 2.35))
			else
				rimShell.CFrame = CFrame.new(pos)
				rimShell.Size = Vector3.one * (r * 2.25)
			end
		end
		if gyro1 and gyro1.Parent then
			gyro1.CFrame = CFrame.new(pos) * CFrame.Angles(elapsed * 5.8, elapsed * 7.4, elapsed * 2.2)
			gyro1.Size = Vector3.new(r * 3.2, r * 0.42, r * 3.2)
		end
		if gyro2 and gyro2.Parent then
			gyro2.CFrame = CFrame.new(pos) * CFrame.Angles(math.pi / 2 - elapsed * 4.9, elapsed * 3.1, elapsed * 6.5)
			gyro2.Size = Vector3.new(r * 2.8, r * 0.34, r * 2.8)
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
	AAA.SpawnFlipbookAt(scope, folder, startPos, "FB_Lightning_2", ColorSequence.new(coreColor, midColor), math.max(4.5, endRadius * 2.4), math.min(0.60, duration), nil, 0.92)
	return orb
end

-- 17. Sculpted 3D Barbed Kagune / Demon Blade-Whip (KaguneWhip 3D Mesh + Sweeping Lash Trail!)
function AAA.SpawnArticulatedTendril(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	origin: Vector3,
	target: Vector3,
	color: Color3,
	inkColor: Color3,
	thickness: number,
	duration: number,
	seedOffset: number?,
	followRoot: (() -> Vector3)?,
	whipMeshKey: string?
)
	local phase = seedOffset or 0
	local dir = target - origin
	if dir.Magnitude < 0.08 then return end
	local lookCF = CFrame.lookAt(origin, target)
	local roll = math.sin(phase) * 1.15
	local chosenWhip = whipMeshKey or "AAA_KaguneWhip"
	local fwdFlip = getHandoffForwardCF(chosenWhip)

	local whip = makeNoCollideMesh(
		chosenWhip,
		folder,
		"KaguneWhip3D",
		Vector3.new(thickness * 1.6, thickness * 1.9, 1.2),
		lookCF * CFrame.Angles(0, 0, roll) * fwdFlip,
		color,
		Enum.Material.Neon,
		0.06
	)
	-- Dark glossy shell slightly offset for iconic crimson-black Ghoul/Muzan contrast
	local shell = makeNoCollideMesh(
		chosenWhip,
		folder,
		"KaguneWhipInk",
		Vector3.new(thickness * 1.85, thickness * 2.1, 1.2),
		lookCF * CFrame.Angles(0, 0, roll + 0.12) * fwdFlip,
		inkColor,
		Enum.Material.SmoothPlastic,
		0.18
	)

	-- Tip motion trail
	local tipZ = if fwdFlip == FORWARD_FLIP then 0.5 else -0.5
	local tipA0 = Instance.new("Attachment"); tipA0.Position = Vector3.new(0, thickness * 0.45, tipZ); tipA0.Parent = whip
	local tipA1 = Instance.new("Attachment"); tipA1.Position = Vector3.new(0, -thickness * 0.45, tipZ); tipA1.Parent = whip
	local tr = Instance.new("Trail")
	tr.Attachment0 = tipA0; tr.Attachment1 = tipA1
	tr.Texture = AAA.GetTex("Trail_17")
	tr.Lifetime = 0.19; tr.MinLength = 0.05; tr.LightEmission = 0.72; tr.LightInfluence = 0; tr.Brightness = 1.8
	tr.Color = ColorSequence.new(color, inkColor)
	tr.Transparency = NumberSequence.new(0.08, 1)
	tr.Parent = whip

	AAA.TrackPart(scope, whip, duration + 0.14)
	AAA.TrackPart(scope, shell, duration + 0.14)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not whip.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.15, duration))
		local reach = if u < 0.24 then (u / 0.24) elseif u > 0.76 then (1 - (u - 0.76) / 0.24) else 1
		local base = if followRoot then followRoot() else origin
		local dist = (target - base).Magnitude
		if dist > 0.08 then lookCF = CFrame.lookAt(base, target) end
		local whipLen = math.max(0.3, dist * reach)
		local slack = 1 - reach * 0.81
		local yawSwing = math.sin(elapsed * 14 + phase) * 0.31 * slack
		local pitchSwing = math.cos(elapsed * 11 + phase) * 0.26 * slack
		local wCF = lookCF * CFrame.Angles(pitchSwing, yawSwing, roll + math.sin(elapsed * 9 + phase) * 0.28) * CFrame.new(0, 0, -whipLen * 0.5) * fwdFlip
		whip.Size = Vector3.new(thickness * 1.65, thickness * 1.95, whipLen)
		whip.CFrame = wCF
		whip.Transparency = 0.06 + (1 - reach) * 0.94
		if shell.Parent then
			shell.Size = Vector3.new(thickness * 1.92, thickness * 2.18, whipLen * 0.96)
			shell.CFrame = wCF * CFrame.Angles(0, 0, 0.12)
			shell.Transparency = 0.20 + (1 - reach) * 0.80
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
end

-- 18. Rotating Floor Anime Magic Seal / Bagua Mandala / Dio Clock (Custom Open Cloud Runes — ZERO Sniper Crosshairs!)
function AAA.SpawnMagicSeal(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	radius: number,
	symbolKey: string,
	coreColor: Color3,
	midColor: Color3,
	duration: number
)
	local p = Vector3.new(floorPos.X, floorPos.Y + 0.16, floorPos.Z)
	local safeSymbol = if string.sub(symbolKey, 1, 10) == "Crosshair_" or symbolKey == "" then "AnimeMagicCircle" else symbolKey
	AAA.CreateBezierBeamRing(scope, folder, CFrame.new(p + Vector3.new(0, 0.05, 0)), radius, 0.28, "Trail_20", midColor, 2.2, duration)
	AAA.CreateBezierBeamRing(scope, folder, CFrame.new(p + Vector3.new(0, 0.09, 0)), radius * 0.72, 0.18, "Trail_1", coreColor, -3.0, duration)

	local anchor = VFXToolkit.MakeSafePart(folder, "MagicSealGlyph", Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(p), coreColor, Enum.Material.SmoothPlastic, 1)
	local att = Instance.new("Attachment"); att.Parent = anchor

	-- Crisp luminous magic rune layer
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = AAA.GetTex(safeSymbol)
	pe.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	pe.EmissionDirection = Enum.NormalId.Top
	pe.LockedToPart = true
	pe.Speed = NumberRange.new(0.01)
	pe.Rate = 0
	pe.Lifetime = NumberRange.new(duration)
	pe.RotSpeed = NumberRange.new(26)
	pe.LightEmission = 0.92
	pe.LightInfluence = 0
	pe.Brightness = 3.2
	pe.Color = ColorSequence.new(coreColor, midColor)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.45),
		NumberSequenceKeypoint.new(0.10, radius * 1.98),
		NumberSequenceKeypoint.new(0.88, radius * 1.98),
		NumberSequenceKeypoint.new(1, radius * 2.12),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.12, 0.08),
		NumberSequenceKeypoint.new(0.86, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.ZOffset = 0.2
	pe.Parent = att
	pe:Emit(1)

	-- Dark contrast backing so delicate rune lines read unmistakably in bright daylight too!
	local peBack = pe:Clone()
	peBack.Color = ColorSequence.new(Color3.fromRGB(12, 14, 22))
	peBack.LightEmission = 0
	peBack.Brightness = 1.0
	peBack.ZOffset = -0.2
	peBack.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.48),
		NumberSequenceKeypoint.new(0.10, radius * 2.04),
		NumberSequenceKeypoint.new(0.88, radius * 2.04),
		NumberSequenceKeypoint.new(1, radius * 2.18),
	})
	peBack.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.12, 0.42),
		NumberSequenceKeypoint.new(0.86, 0.50),
		NumberSequenceKeypoint.new(1, 1),
	})
	peBack.Parent = att
	peBack:Emit(1)

	AAA.TrackPart(scope, anchor, duration + 0.16)
end

-- 19. Atmospheric Shock Cone (Hollow MachRing Collars + Waves + Stream Front + ImpactCrown + Smoke Canyon!)
function AAA.SpawnAtmosphericShockCone(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	origin: Vector3,
	dirXZ: Vector3,
	length: number,
	coreColor: Color3,
	dustColor: Color3,
	duration: number,
	ringMeshKey: string?,
	waveMeshKey: string?,
	streamMeshKey: string?
)
	local flatYaw = math.atan2(-dirXZ.X, -dirXZ.Z)
	local baseCF = CFrame.new(origin) * CFrame.Angles(0, flatYaw, 0)

	AAA.SpawnImpactCrown(scope, folder, origin + dirXZ * 2.0, 4.8, coreColor, dustColor, duration * 0.65, nil, ringMeshKey)

	if streamMeshKey then
		AAA.SpawnStreamMesh(scope, folder, streamMeshKey, origin, origin + dirXZ * (length * 0.92), 3.4, coreColor, dustColor, duration * 0.85, nil)
	end
	if waveMeshKey then
		for w = 1, 3 do
			scope.Delay((w - 1) * 0.05, function()
				local wStart = baseCF * CFrame.new(0, 0, -2.0 - (w - 1) * 3.5)
				AAA.SpawnWaveArcMesh(scope, folder, waveMeshKey, wStart, 3.0 + w * 1.4, 9.0 + w * 3.6, length * 0.52, coreColor, dustColor, duration * 0.72)
			end)
		end
	end

	for i = 1, 6 do
		local dist = i * (length / 6.2)
		local r0 = 1.6 + i * 0.85
		local r1 = 6.2 + i * 3.4
		scope.Delay((i - 1) * 0.038, function()
			local ring = makeNoCollideMesh(
				ringMeshKey or "AAA_MachRing",
				folder,
				"AirMachRing",
				Vector3.new(r0 * 2, 0.75, r0 * 2),
				baseCF * CFrame.new(0, 0, -dist * 0.35) * CFrame.Angles(math.pi / 2, 0, 0),
				if i % 2 == 1 then coreColor else dustColor,
				Enum.Material.Neon,
				0.26
			)
			local tw = TweenService:Create(ring, TweenInfo.new(duration * 0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = baseCF * CFrame.new(0, 0, -dist * 1.12) * CFrame.Angles(math.pi / 2, 0, math.rad(85)),
				Size = Vector3.new(r1 * 2, 0.42, r1 * 2),
				Transparency = 1,
			})
			scope.AddTween(tw)
			tw:Play()
			AAA.TrackPart(scope, ring, duration + 0.08)
		end)
	end

	for i = 1, 5 do
		local p = origin + dirXZ * (i * (length / 5.4))
		AAA.SpawnSmokeSandwich(scope, folder, p, 3.6 + i * 1.35, 8, dustColor, duration * 1.15)
	end
	AAA.EmitInkedBurst(scope, folder, origin + dirXZ * (length * 0.25) + Vector3.new(0, 0.8, 0), "Blast_12", coreColor, dustColor, Color3.fromRGB(22, 18, 20), 4, 8.5, 16, duration * 0.70, 0.88)
end

-- 20. Sculpted 3D Flying Weapon / Projectile (ThrowingKnife, AnimeLance, TitanFist, MeteorCore, RescueCapsule!)
function AAA.SpawnFlyingWeapon(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	startPos: Vector3,
	endPos: Vector3,
	kind: WeaponKind,
	coreColor: Color3,
	midColor: Color3,
	scale: number,
	travelDur: number,
	holdBeforeLaunch: number?,
	meshKey: string?
)
	local dir = endPos - startPos
	local lookCF = if dir.Magnitude > 0.05 then CFrame.lookAt(startPos, endPos) else CFrame.new(startPos)
	local fwdFlip = getHandoffForwardCF(meshKey)
	local body: BasePart
	if kind == "Meteor" then
		local key = meshKey or "Rock5"
		local sz = if meshKey then scalePreservingAspect(key, 5.2 * scale, Vector3.one * (4.8 * scale)) else Vector3.one * (4.8 * scale)
		body = makeNoCollideMesh(key, folder, "MagmaMeteor", sz, lookCF * fwdFlip, midColor:Lerp(Color3.fromRGB(28, 16, 14), 0.35), Enum.Material.CrackedLava, 0.0)
		local ember = Instance.new("ParticleEmitter")
		ember.Texture = AAA.GetTex("Smoke_9")
		ember.Rate = 52
		ember.Speed = NumberRange.new(2, 7)
		ember.Lifetime = NumberRange.new(0.24, 0.45)
		ember.Color = ColorSequence.new(coreColor, midColor)
		ember.Size = NumberSequence.new(3.0 * scale, 0.5 * scale)
		ember.LightEmission = 0.88
		ember.Brightness = 3.4
		ember.Transparency = NumberSequence.new(0.12, 1)
		ember.Parent = body
	elseif kind == "Capsule" then
		if meshKey then
			local sz = scalePreservingAspect(meshKey, 2.4 * scale, Vector3.new(1.1 * scale, 1.1 * scale, 2.4 * scale))
			body = makeNoCollideMesh(meshKey, folder, "CapsulePod", sz, lookCF * fwdFlip, coreColor, Enum.Material.SmoothPlastic, 0)
		else
			body = VFXToolkit.MakeSafePart(folder, "CapsulePod", Enum.PartType.Cylinder, Vector3.new(2.2 * scale, 1.35 * scale, 1.35 * scale), lookCF * CFrame.Angles(0, math.pi / 2, 0), coreColor, Enum.Material.SmoothPlastic, 0)
		end
	elseif kind == "Lance" or kind == "Spear" then
		local key = meshKey or "AAA_AnimeLance"
		local sz = if meshKey then scalePreservingAspect(key, 7.8 * scale, Vector3.new(2.4 * scale, 0.78 * scale, 7.8 * scale)) else Vector3.new(2.1 * scale, 0.72 * scale, 7.6 * scale)
		body = makeNoCollideMesh(key, folder, "FlyingAnimeLance", sz, lookCF * fwdFlip, coreColor, Enum.Material.Neon, 0)
	elseif kind == "Fist" then
		local key = meshKey or "AAA_TitanFist"
		local sz = if meshKey then scalePreservingAspect(key, 5.8 * scale, Vector3.new(3.6 * scale, 3.6 * scale, 5.8 * scale)) else Vector3.new(3.6 * scale, 3.6 * scale, 5.8 * scale)
		body = makeNoCollideMesh(key, folder, "FlyingTitanFist", sz, lookCF * fwdFlip, coreColor, Enum.Material.Neon, 0.04)
	else -- Knife
		local key = meshKey or "AAA_ThrowingKnife"
		local sz = if meshKey then scalePreservingAspect(key, 3.5 * scale, Vector3.new(0.72 * scale, 0.24 * scale, 3.5 * scale)) else Vector3.new(0.68 * scale, 0.24 * scale, 3.4 * scale)
		body = makeNoCollideMesh(key, folder, "FlyingDioKnife", sz, lookCF * fwdFlip, coreColor, Enum.Material.Neon, 0)
	end

	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.35 * scale, 0); a0.Parent = body
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.35 * scale, 0); a1.Parent = body
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0; tr.Attachment1 = a1
	tr.Texture = AAA.GetTex("Trail_20")
	tr.Lifetime = 0.24; tr.MinLength = 0.05; tr.LightEmission = 1.0; tr.Brightness = 4.8
	tr.Color = ColorSequence.new(coreColor, midColor)
	tr.Transparency = NumberSequence.new(0.06, 1)
	tr.Parent = body

	local hold = holdBeforeLaunch or 0
	AAA.TrackPart(scope, body, hold + travelDur + 0.32)

	local function launch()
		if not body.Parent then return end
		local endCF = (if dir.Magnitude > 0.05 then CFrame.lookAt(endPos, endPos + dir.Unit) else CFrame.new(endPos)) * fwdFlip
		if kind == "Capsule" then
			local start = os.clock()
			local height = math.clamp(dir.Magnitude * 0.28, 1.0, 3.5)
			local flight = RunService.Heartbeat:Connect(function()
				if scope.Cancelled or not body.Parent then return end
				local t = clamp01((os.clock() - start) / math.max(0.08, travelDur))
				local pos = startPos:Lerp(endPos, t) + Vector3.yAxis * (4 * t * (1 - t) * height)
				local rotSpin = if meshKey then CFrame.Angles(t * math.pi * 3, 0, t * math.pi * 1.5) else CFrame.Angles(t * math.pi * 3, math.pi / 2, 0)
				body.CFrame = CFrame.new(pos) * (endCF - endCF.Position) * rotSpin
			end)
			scope.AddConnection(flight)
			scope.Delay(travelDur, function()
				flight:Disconnect()
				if body.Parent then body.Transparency = 1 end
			end)
			return
		end
		local tw = TweenService:Create(body, TweenInfo.new(math.max(0.08, travelDur), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = endCF,
		})
		scope.AddTween(tw)
		tw:Play()
		scope.Delay(travelDur, function()
			if body.Parent then
				body.Transparency = 1
			end
		end)
	end

	if hold > 0 then
		scope.Delay(hold, launch)
	else
		launch()
	end
end

-- ============================================================================
-- v3 BESPOKE SIGNATURE HERO MESH PRIMITIVES (AAA 3D Setpieces!)
-- ============================================================================

-- 21. 3D Starburst Impact Spike Crown (ImpactCrown + Hollow MachRing!)
function AAA.SpawnImpactCrown(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	pos: Vector3,
	radius: number,
	coreColor: Color3,
	accentColor: Color3,
	duration: number,
	crownMeshKey: string?,
	ringMeshKey: string?
)
	local crown = makeNoCollideMesh(
		crownMeshKey or "AAA_ImpactCrown",
		folder,
		"ImpactCrown3D",
		Vector3.new(radius * 0.56, radius * 0.28, radius * 0.56),
		CFrame.new(pos) * CFrame.Angles(0.14, math.rad(25), 0.07),
		coreColor:Lerp(accentColor, 0.58),
		Enum.Material.Neon,
		0.24
	)
	local tw = TweenService:Create(crown, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 1.54, radius * 0.62, radius * 1.54),
		CFrame = CFrame.new(pos) * CFrame.Angles(0.15, math.rad(60), 0.10),
		Transparency = 1,
	})
	scope.AddTween(tw)
	tw:Play()
	AAA.TrackPart(scope, crown, duration + 0.08)

	local ring = makeNoCollideMesh(
		ringMeshKey or "AAA_MachRing",
		folder,
		"ImpactMachCollar",
		Vector3.new(radius * 0.78, radius * 0.10, radius * 0.78),
		CFrame.new(pos) * CFrame.Angles(math.rad(18), 0, math.rad(-14)),
		accentColor,
		Enum.Material.Neon,
		0.48
	)
	local rTw = TweenService:Create(ring, TweenInfo.new(duration * 1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 1.92, radius * 0.055, radius * 1.92),
		Transparency = 1,
	})
	scope.AddTween(rTw)
	rTw:Play()
	AAA.TrackPart(scope, ring, duration * 1.15 + 0.08)
end

-- 22. Rising Spinning 3D Plasma Helix Column (HelixVortex!)
function AAA.SpawnHelixColumn(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	radius: number,
	height: number,
	coreColor: Color3,
	midColor: Color3,
	duration: number,
	helixMeshKey: string?
)
	local p = Vector3.new(floorPos.X, floorPos.Y, floorPos.Z)
	local chosenHelix = helixMeshKey or "AAA_HelixVortex"
	local helix = makeNoCollideMesh(
		chosenHelix,
		folder,
		"HelixColumn3D",
		Vector3.new(radius * 1.4, height * 0.15, radius * 1.4),
		CFrame.new(p.X, p.Y + height * 0.08, p.Z),
		midColor,
		Enum.Material.Neon,
		0.53
	)
	local inner = makeNoCollideMesh(
		chosenHelix,
		folder,
		"HelixColumnInner",
		Vector3.new(radius * 0.68, height * 0.13, radius * 0.68),
		CFrame.new(p.X, p.Y + height * 0.08, p.Z) * CFrame.Angles(0, 1.0, 0),
		coreColor,
		Enum.Material.Neon,
		0.63
	)
	AAA.TrackPart(scope, helix, duration + 0.12)
	AAA.TrackPart(scope, inner, duration + 0.12)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not helix.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.14, duration))
		local grow = 1 - (1 - clamp01(u / 0.35)) ^ 2
		local fade = if u > 0.72 then (1 - (u - 0.72) / 0.28) else 1
		local hNow = height * grow
		local rNow = radius * (1.38 + 0.29 * u) * math.max(0.15, fade)
		helix.Size = Vector3.new(rNow, math.max(0.5, hNow), rNow)
		helix.CFrame = CFrame.new(p.X, p.Y + hNow * 0.5, p.Z) * CFrame.Angles(0, elapsed * 7.5, 0)
		helix.Transparency = 0.53 + (1 - fade) * 0.47
		if inner.Parent then
			inner.Size = Vector3.new(rNow * 0.62, math.max(0.5, hNow * 0.94), rNow * 0.62)
			inner.CFrame = CFrame.new(p.X, p.Y + hNow * 0.47, p.Z) * CFrame.Angles(0, -elapsed * 10.2, 0)
			inner.Transparency = 0.63 + (1 - fade) * 0.37
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
end

-- 23. Sukuna Bespoke Malevolent Shrine Monument (Multi-Part Sculpted PBR Model OR Fallback Mesh!)
function AAA.SpawnMalevolentShrine(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	facingYaw: number,
	scale: number,
	duration: number,
	shrineMeshKey: string?
)
	local s = scale
	local multiModel = VFXAssets.CreateSkillModel("Sukuna", "MalevolentShrine", folder)
	if multiModel then
		-- Natural height ~6.5 studs -> scale ~2.18*s = ~14.2 studs tall; measure exact bottom offset via GetBoundingBox!
		local targetScale = 2.18 * s
		multiModel:ScaleTo(targetScale)
		local curPivot = multiModel:GetPivot()
		local bbCF, bbSz = multiModel:GetBoundingBox()
		local pivotToBottom = curPivot.Position.Y - (bbCF.Position.Y - bbSz.Y * 0.5)
		local groundedY = floorPos.Y + pivotToBottom
		local riseDepth = bbSz.Y * 0.92
		local riseCF = CFrame.new(floorPos.X, groundedY, floorPos.Z) * CFrame.Angles(0, facingYaw, 0)
		local startCF = CFrame.new(floorPos.X, groundedY - riseDepth, floorPos.Z) * CFrame.Angles(0, facingYaw, 0)
		multiModel:PivotTo(startCF)
		scope.AddInstance(multiModel)

		-- Warm crimson altar PointLight anchored inside the gaping fanged maw
		local mawWorldPos = (CFrame.new(floorPos.X, floorPos.Y + 3.6 * s, floorPos.Z) * CFrame.Angles(0, facingYaw, 0) * CFrame.new(0, 0, -2.0 * s)).Position
		local lightPart = VFXToolkit.MakeSafePart(
			folder,
			"ShrineMawLight",
			Enum.PartType.Ball,
			Vector3.one * 0.25,
			CFrame.new(mawWorldPos),
			Color3.fromRGB(255, 36, 56),
			Enum.Material.SmoothPlastic,
			1
		)
		VFXToolkit.TrySpawnLight(lightPart, Color3.fromRGB(255, 36, 56), 2.2, 20 * s, duration, scope)
		AAA.TrackPart(scope, lightPart, duration + 0.15)

		local startClk = os.clock()
		local riseDur = 0.42
		local sinkStart = math.max(0.65, duration - 0.36)
		local sinkDur = 0.34
		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function()
			if scope.Cancelled or not multiModel.Parent then
				if conn then conn:Disconnect(); conn = nil end
				return
			end
			local elapsed = os.clock() - startClk
			if elapsed <= riseDur then
				local u = clamp01(elapsed / riseDur)
				-- Smooth Back.Out rise from cursed blood floor
				local c1 = 1.25
				local c3 = c1 + 1
				local eased = 1 + c3 * ((u - 1) ^ 3) + c1 * ((u - 1) ^ 2)
				local yNow = groundedY - riseDepth * (1 - eased)
				multiModel:PivotTo(CFrame.new(floorPos.X, yNow, floorPos.Z) * CFrame.Angles(0, facingYaw, 0))
			elseif elapsed >= sinkStart then
				local u = clamp01((elapsed - sinkStart) / sinkDur)
				local eased = u * u
				local yNow = groundedY - riseDepth * eased
				multiModel:PivotTo(CFrame.new(floorPos.X, yNow, floorPos.Z) * CFrame.Angles(0, facingYaw, 0))
				if u >= 1 then
					if conn then conn:Disconnect(); conn = nil end
					if multiModel.Parent then multiModel:Destroy() end
				end
			else
				multiModel:PivotTo(riseCF)
			end
		end)
		if conn then
			scope.AddConnection(conn)
		end
		scope.Delay(duration + 0.18, function()
			if multiModel.Parent then
				multiModel:Destroy()
			end
		end)

		-- Flipdeck animated dark blood-smoke & rising cursed crimson flames around the shrine base & jaws!
		AAA.SpawnFlipbookAt(scope, folder, Vector3.new(floorPos.X, floorPos.Y + 2.2 * s, floorPos.Z), "FB_Smoke_Ambience_3", ColorSequence.new(Color3.fromRGB(72, 10, 18), Color3.fromRGB(16, 4, 8)), 13.0 * s, duration * 0.85, nil, 0.25)
		AAA.SpawnFlipbookAt(scope, folder, mawWorldPos, "FB_Fire_2_2", ColorSequence.new(Color3.fromRGB(255, 86, 98), Color3.fromRGB(165, 10, 26)), 4.6 * s, 0.90, nil, 0.78)
		AAA.EmitInkedBurst(scope, folder, Vector3.new(floorPos.X, floorPos.Y + 2.8 * s, floorPos.Z), "Circle_19", Color3.fromRGB(255, 86, 104), Color3.fromRGB(175, 16, 36), Color3.fromRGB(16, 6, 10), 14, 0.62 * s, 14, duration * 0.82, 1.0)
		return
	end

	local chosenShrine = shrineMeshKey or "AAA_MalevolentShrine"
	local fwdFlip = getHandoffForwardCF(chosenShrine)
	local shrineSize = if shrineMeshKey
		then scalePreservingAspect(chosenShrine, 13.8 * s, Vector3.new(13.8 * s, 10.0 * s, 10.3 * s))
		else Vector3.new(13.8 * s, 10.0 * s, 10.3 * s)
	local baseStartCF = CFrame.new(floorPos.X, floorPos.Y - shrineSize.Y * 0.55, floorPos.Z) * CFrame.Angles(0, facingYaw, 0)
	local baseRiseCF = CFrame.new(floorPos.X, floorPos.Y + shrineSize.Y * 0.48, floorPos.Z) * CFrame.Angles(0, facingYaw, 0)
	local startCF = baseStartCF * fwdFlip
	local riseCF = baseRiseCF * fwdFlip

	local shrine = makeNoCollideMesh(
		chosenShrine,
		folder,
		"SukunaMalevolentShrine",
		shrineSize,
		startCF,
		Color3.fromRGB(52, 20, 26),
		Enum.Material.Slate,
		0
	)
	shrine.CastShadow = true
	-- Glowing crimson demonic heart inside the open shrine mouth
	local mawCore = VFXToolkit.MakeSafePart(
		folder,
		"ShrineMawCore",
		Enum.PartType.Ball,
		Vector3.new(2.8 * s, 3.0 * s, 1.8 * s),
		baseStartCF * CFrame.new(0, -1.5 * s, -0.9 * s),
		Color3.fromRGB(240, 32, 52),
		Enum.Material.Neon,
		0.18
	)
	VFXToolkit.TrySpawnLight(mawCore, Color3.fromRGB(240, 36, 56), 1.15, 12 * s, duration, scope)

	local riseTw = TweenService:Create(shrine, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = riseCF,
	})
	local mawTw = TweenService:Create(mawCore, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = baseRiseCF * CFrame.new(0, -1.5 * s, -0.9 * s),
	})
	scope.AddTween(riseTw); riseTw:Play()
	scope.AddTween(mawTw); mawTw:Play()

	scope.Delay(math.max(0.55, duration - 0.36), function()
		if shrine.Parent then
			local sinkTw = TweenService:Create(shrine, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = startCF,
				Transparency = 1,
			})
			scope.AddTween(sinkTw); sinkTw:Play()
		end
		if mawCore.Parent then
			local mSink = TweenService:Create(mawCore, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			})
			scope.AddTween(mSink); mSink:Play()
		end
	end)
	AAA.TrackPart(scope, shrine, duration + 0.12)
	AAA.TrackPart(scope, mawCore, duration + 0.12)

	-- Crimson blood-mist + cursed embers around shrine base
	AAA.SpawnSmokeSandwich(scope, folder, Vector3.new(floorPos.X, floorPos.Y + 0.8, floorPos.Z), 6.5 * s, 10, Color3.fromRGB(58, 12, 18), duration * 0.9)
	AAA.EmitInkedBurst(scope, folder, Vector3.new(floorPos.X, floorPos.Y + 2.5 * s, floorPos.Z), "Circle_19", Color3.fromRGB(255, 86, 104), Color3.fromRGB(175, 16, 36), Color3.fromRGB(16, 6, 10), 18, 0.72 * s, 16, duration * 0.85, 1.0)
end

-- 24. Aizen Bespoke Hado #90 Kurohitsugi Black Coffin Monolith (KurohitsugiCoffin + CoffinLock + CollapseSplinters!)
function AAA.SpawnKurohitsugiMonolith(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	scale: number,
	duration: number,
	shatterAt: number,
	coffinMeshKey: string?,
	lockMeshKey: string?,
	splintersMeshKey: string?
)
	local s = scale
	local chosenCoffin = coffinMeshKey or "AAA_KurohitsugiBox"
	local boxSize = if coffinMeshKey
		then scalePreservingAspect(chosenCoffin, 13.2 * s, Vector3.new(6.8 * s, 13.2 * s, 6.8 * s))
		else Vector3.new(6.8 * s, 13.2 * s, 6.8 * s)
	local finalCF = CFrame.new(floorPos.X, floorPos.Y + boxSize.Y * 0.49, floorPos.Z)
	local dropCF = CFrame.new(floorPos.X, floorPos.Y + boxSize.Y * 1.35, floorPos.Z)

	local coffin = makeNoCollideMesh(
		chosenCoffin,
		folder,
		"KurohitsugiMonolith",
		boxSize,
		dropCF,
		Color3.fromRGB(22, 12, 42),
		Enum.Material.SmoothPlastic,
		0.08
	)
	local rimAura = makeNoCollideMesh(
		chosenCoffin,
		folder,
		"KurohitsugiRimGlow",
		boxSize * 1.06,
		dropCF,
		Color3.fromRGB(152, 68, 255),
		Enum.Material.ForceField,
		0.18
	)

	local dropTw = TweenService:Create(coffin, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = finalCF,
	})
	local rimTw = TweenService:Create(rimAura, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = finalCF,
	})
	scope.AddTween(dropTw); dropTw:Play()
	scope.AddTween(rimTw); rimTw:Play()

	AAA.TrackPart(scope, coffin, duration + 0.15)
	AAA.TrackPart(scope, rimAura, duration + 0.15)

	if lockMeshKey then
		AAA.SpawnCoffinLocksMesh(
			scope,
			folder,
			lockMeshKey,
			floorPos,
			boxSize.X * 0.56,
			boxSize.Y * 0.72,
			Color3.fromRGB(48, 22, 86),
			Color3.fromRGB(196, 118, 255),
			duration,
			shatterAt
		)
	end

	-- Glowing violet spiritual cross-beams bursting from all 4 coffin faces
	scope.Delay(0.28, function()
		for i = 0, 3 do
			local ang = i * (math.pi / 2)
			local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			local p0 = Vector3.new(floorPos.X, floorPos.Y + 8.5 * s, floorPos.Z) + dir * (3.2 * s)
			local p1 = p0 + dir * (10.5 * s)
			AAA.SpawnCutLines(scope, folder, p0:Lerp(p1, 0.35), 2, 7.5 * s, Color3.fromRGB(196, 118, 255), Color3.fromRGB(18, 8, 34), math.max(0.25, shatterAt - 0.25))
		end
	end)

	-- Shattering implosion at shatterAt
	scope.Delay(shatterAt, function()
		local crushCF = CFrame.new(floorPos.X, floorPos.Y + 3.0 * s, floorPos.Z)
		if coffin.Parent then
			local implTw = TweenService:Create(coffin, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = crushCF,
				Size = boxSize * 0.28,
				Transparency = 1,
			})
			scope.AddTween(implTw); implTw:Play()
		end
		if rimAura.Parent then
			local rOut = TweenService:Create(rimAura, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = crushCF,
				Size = boxSize * 1.65,
				Transparency = 1,
			})
			scope.AddTween(rOut); rOut:Play()
		end
		AAA.SpawnImpactCrown(scope, folder, Vector3.new(floorPos.X, floorPos.Y + 5.5 * s, floorPos.Z), 8.5 * s, Color3.fromRGB(238, 206, 255), Color3.fromRGB(142, 52, 255), 0.42)
		if splintersMeshKey then
			AAA.SpawnShardBurstMesh(
				scope,
				folder,
				splintersMeshKey,
				Vector3.new(floorPos.X, floorPos.Y + 6.5 * s, floorPos.Z),
				4.5 * s,
				15.0 * s,
				Color3.fromRGB(196, 118, 255),
				Color3.fromRGB(36, 16, 68),
				0.58,
				nil
			)
		else
			AAA.SpawnFloatingShards(scope, folder, Vector3.new(floorPos.X, floorPos.Y + 6.5 * s, floorPos.Z), 4.6 * s, 14, Color3.fromRGB(48, 20, 88), Color3.fromRGB(196, 118, 255), 0.55, 0.02)
		end
	end)
end

-- 25. Giant Sculpted Anime Fist Strike (TitanFist — Luffy / Akainu / Gon / Sakura / Chopper / MajinBuu / MrSatan!)
function AAA.SpawnTitanFist(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	startPos: Vector3,
	endPos: Vector3,
	coreColor: Color3,
	rimColor: Color3,
	fistScale: number,
	travelDur: number,
	material: Enum.Material?,
	fistMeshKey: string?,
	ringMeshKey: string?
)
	local dir = endPos - startPos
	local dirUnit = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	local chosenFist = fistMeshKey or "AAA_TitanFist"
	local fwdFlip = getHandoffForwardCF(chosenFist)
	local lookCF = CFrame.lookAt(startPos, startPos + dirUnit) * fwdFlip
	local endLookCF = CFrame.lookAt(endPos, endPos + dirUnit) * fwdFlip
	local mat = material or Enum.Material.Neon
	local fSize = if fistMeshKey
		then scalePreservingAspect(chosenFist, 6.8 * fistScale, Vector3.new(4.2 * fistScale, 3.6 * fistScale, 6.8 * fistScale))
		else Vector3.new(4.2 * fistScale, 4.2 * fistScale, 6.8 * fistScale)

	local fist = makeNoCollideMesh(chosenFist, folder, "TitanFist3D", fSize * 0.35, lookCF, coreColor, mat, 0)
	local auraShell = makeNoCollideMesh(chosenFist, folder, "TitanFistAura", fSize * 0.42, lookCF, rimColor, Enum.Material.ForceField, 0.25)

	local tw1 = TweenService:Create(fist, TweenInfo.new(travelDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = endLookCF,
		Size = fSize,
	})
	local tw2 = TweenService:Create(auraShell, TweenInfo.new(travelDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = endLookCF,
		Size = fSize * 1.14,
	})
	scope.AddTween(tw1); tw1:Play()
	scope.AddTween(tw2); tw2:Play()

	-- 3 hollow Mach pressure rings peeled off the fist mid-flight!
	for i = 1, 3 do
		scope.Delay(travelDur * (i * 0.26), function()
			local mp = startPos:Lerp(endPos, i * 0.28)
			local ring = makeNoCollideMesh(
				ringMeshKey or "AAA_MachRing",
				folder,
				"FistPressureRing",
				Vector3.new(3.2 * fistScale, 0.55, 3.2 * fistScale),
				CFrame.lookAt(mp, mp + dirUnit) * CFrame.Angles(math.pi / 2, 0, 0),
				rimColor,
				Enum.Material.Neon,
				0.22
			)
			local rTw = TweenService:Create(ring, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(7.4 * fistScale, 0.25, 7.4 * fistScale),
				Transparency = 1,
			})
			scope.AddTween(rTw); rTw:Play()
			AAA.TrackPart(scope, ring, 0.34)
		end)
	end

	-- Hold briefly on impact then dissolve with shock burst
	scope.Delay(travelDur + 0.14, function()
		if fist.Parent then
			local out1 = TweenService:Create(fist, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = fSize * 1.25,
				Transparency = 1,
			})
			scope.AddTween(out1); out1:Play()
		end
		if auraShell.Parent then
			local out2 = TweenService:Create(auraShell, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			})
			scope.AddTween(out2); out2:Play()
		end
	end)
	AAA.TrackPart(scope, fist, travelDur + 0.42)
	AAA.TrackPart(scope, auraShell, travelDur + 0.42)
end

-- 26. Dio Bespoke Golden Clock Face + Ticking/Freezing 3D Clock Hands!
function AAA.SpawnDioClockStage(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	floorPos: Vector3,
	radius: number,
	freezeAt: number,
	duration: number,
	clockSigilMeshKey: string?
)
	local p = Vector3.new(floorPos.X, floorPos.Y + 0.18, floorPos.Z)
	if clockSigilMeshKey then
		AAA.SpawnFloorSigilMesh(scope, folder, clockSigilMeshKey, floorPos, radius, Color3.fromRGB(255, 242, 165), Color3.fromRGB(245, 185, 32), duration, 0.35)
	end
	AAA.SpawnMagicSeal(scope, folder, floorPos, radius, "DioClockFace", Color3.fromRGB(255, 242, 165), Color3.fromRGB(245, 185, 32), duration)

	-- 3D Golden Hour & Minute Clock Hands pivoting around center, spinning rapidly then FREEZING dead at freezeAt!
	local pivot = VFXToolkit.MakeSafePart(folder, "DioClockPivot", Enum.PartType.Cylinder, Vector3.new(0.35, 1.1, 1.1), CFrame.new(p) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 226, 98), Enum.Material.Neon, 0)
	local hourHand = VFXToolkit.MakeSafePart(folder, "DioHourHand", Enum.PartType.Block, Vector3.new(0.45, 0.24, radius * 0.56), CFrame.new(p), Color3.fromRGB(255, 214, 72), Enum.Material.Neon, 0)
	local minHand = VFXToolkit.MakeSafePart(folder, "DioMinHand", Enum.PartType.Block, Vector3.new(0.28, 0.26, radius * 0.86), CFrame.new(p), Color3.fromRGB(255, 246, 178), Enum.Material.Neon, 0)
	AAA.TrackPart(scope, pivot, duration + 0.12)
	AAA.TrackPart(scope, hourHand, duration + 0.12)
	AAA.TrackPart(scope, minHand, duration + 0.12)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not hourHand.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.15, duration))
		-- Smooth deceleration into dead STOP at freezeAt!
		local tEff = if elapsed < freezeAt then elapsed else freezeAt
		local decel = 1 - (clamp01(tEff / math.max(0.08, freezeAt)) ^ 2) * 0.45
		local minAng = -tEff * 10.5 * decel
		local hrAng = -tEff * 2.1 * decel - 0.8
		hourHand.CFrame = CFrame.new(p + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, hrAng, 0) * CFrame.new(0, 0, -radius * 0.28)
		minHand.CFrame = CFrame.new(p + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, minAng, 0) * CFrame.new(0, 0, -radius * 0.43)
		if u > 0.84 then
			local fade = clamp01((u - 0.84) / 0.16)
			pivot.Transparency = fade
			hourHand.Transparency = fade
			minHand.Transparency = fade
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
end

-- 27. Bespoke Floating Sakura Cherry-Blossom Petal Storm (SakuraPetal custom Open Cloud texture!)
function AAA.SpawnSakuraPetalStorm(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	center: Vector3,
	radius: number,
	count: number,
	coreColor: Color3,
	petalColor: Color3,
	duration: number
)
	local emitN = math.max(12, math.floor(count * math.max(0.7, VFXToolkit.GetQualityScale())))
	local anchor = VFXToolkit.MakeSafePart(folder, "SakuraPetalStorm", Enum.PartType.Ball, Vector3.new(radius * 1.4, 2.2, radius * 1.4), CFrame.new(center), petalColor, Enum.Material.SmoothPlastic, 1)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = AAA.GetTex("SakuraPetal")
	pe.Shape = Enum.ParticleEmitterShape.Cylinder
	pe.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pe.Color = ColorSequence.new(coreColor, petalColor)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.45, 0.88),
		NumberSequenceKeypoint.new(1, 0.22),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.75, 0.16),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Speed = NumberRange.new(radius * 0.7, radius * 1.8)
	pe.Lifetime = NumberRange.new(duration * 0.65, duration)
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-160, 160)
	pe.Acceleration = Vector3.new(2.2, 1.8, -1.8)
	pe.Drag = 3.2
	pe.LightEmission = 0.42
	pe.LightInfluence = 0.25
	pe.Brightness = 2.4
	pe.Rate = 0
	pe.Parent = anchor
	pe:Emit(emitN)
	AAA.TrackPart(scope, anchor, duration + 0.35)
end

-- ============================================================================
-- 156-MESH UNIT HANDOFF FAMILY PRIMITIVES (+Y up, -Z forward verified)
-- ============================================================================

-- 28. Grounded 3D Floor Sigil Mesh (sigil family: flat XZ, +Y up, smooth spin & daylight dark-backing)
function AAA.SpawnFloorSigilMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	sigilMeshKey: string,
	floorPos: Vector3,
	radius: number,
	coreColor: Color3,
	midColor: Color3,
	duration: number,
	spinSpeed: number?
)
	local p = Vector3.new(floorPos.X, floorPos.Y + 0.08, floorPos.Z)
	local diam = radius * 2.0
	local thick = math.clamp(radius * 0.016, 0.05, 0.14)
	local spin = spinSpeed or 0.75

	local sigil = makeNoCollideMesh(
		sigilMeshKey,
		folder,
		sigilMeshKey,
		Vector3.new(diam * 0.35, thick, diam * 0.35),
		CFrame.new(p),
		midColor,
		Enum.Material.Neon,
		0.02
	)
	local hasSA = sigil:FindFirstChildWhichIsA("SurfaceAppearance") ~= nil
	if not hasSA then
		sigil.Transparency = 0.16
	end
	local backing: BasePart? = nil
	if not hasSA then
		backing = makeNoCollideMesh(
			sigilMeshKey,
			folder,
			sigilMeshKey .. "_Ink",
			Vector3.new(diam * 0.38, thick * 0.65, diam * 0.38),
			CFrame.new(p.X, p.Y - 0.03, p.Z),
			Color3.fromRGB(12, 14, 22),
			Enum.Material.SmoothPlastic,
			0.38
		)
		AAA.TrackPart(scope, backing :: BasePart, duration + 0.12)
	end
	AAA.TrackPart(scope, sigil, duration + 0.12)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not sigil.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.12, duration))
		local openA = 1 - (1 - clamp01(u / 0.14)) ^ 2
		local fadeA = if u > 0.80 then clamp01((u - 0.80) / 0.20) else 0
		local curD = diam * (0.35 + 0.65 * openA)
		local yaw = elapsed * spin
		sigil.Size = Vector3.new(curD, thick, curD)
		sigil.CFrame = CFrame.new(p) * CFrame.Angles(0, yaw, 0)
		if not hasSA then
			sigil.Color = coreColor:Lerp(midColor, 0.55 + 0.25 * math.sin(elapsed * 8))
			sigil.Transparency = 0.14 + fadeA * 0.86
		else
			sigil.Transparency = 0.02 + fadeA * 0.98
		end
		if backing and backing.Parent then
			backing.Size = Vector3.new(curD * 1.03, thick * 0.65, curD * 1.03)
			backing.CFrame = CFrame.new(p.X, p.Y - 0.03, p.Z) * CFrame.Angles(0, yaw, 0)
			backing.Transparency = 0.40 + fadeA * 0.60
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
end

-- 29. Grounded 2-Layer Cooling Floor Crack Mesh (cracks family: emissive glow dies before dark scar!)
function AAA.SpawnFloorCrackMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	crackMeshKey: string,
	floorPos: Vector3,
	radius: number,
	yaw: number,
	darkColor: Color3,
	glowColor: Color3,
	holdDuration: number
)
	local info = VFXAssets.GetSkillMeshInfoByName(crackMeshKey)
	local is3DCrater = info ~= nil and info.MeshSize.Y > 0.20
	if is3DCrater then
		local finalSz = scalePreservingAspect(crackMeshKey, radius * 2.0, Vector3.new(radius * 2.0, radius * 0.34, radius * 2.0))
		local startSz = Vector3.new(finalSz.X * 0.38, finalSz.Y * 0.25, finalSz.Z * 0.38)
		local finalCF = CFrame.new(floorPos.X, floorPos.Y + finalSz.Y * 0.46, floorPos.Z) * CFrame.Angles(0, yaw, 0)
		local startCF = CFrame.new(floorPos.X, floorPos.Y + startSz.Y * 0.46, floorPos.Z) * CFrame.Angles(0, yaw, 0)
		local crater = makeNoCollideMesh(crackMeshKey, folder, crackMeshKey, startSz, startCF, darkColor, Enum.Material.Basalt, 0)
		local pop = TweenService:Create(crater, TweenInfo.new(0.11, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = finalSz,
			CFrame = finalCF,
		})
		scope.AddTween(pop); pop:Play()
		scope.Delay(math.max(0.32, holdDuration), function()
			if crater.Parent then
				local fadeTw = TweenService:Create(crater, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Transparency = 1,
				})
				scope.AddTween(fadeTw); fadeTw:Play()
			end
		end)
		AAA.TrackPart(scope, crater, holdDuration + 0.45)
		return
	end

	local p = Vector3.new(floorPos.X, floorPos.Y + 0.06, floorPos.Z)
	local diam = radius * 2.05
	local thick = math.clamp(radius * 0.015, 0.045, 0.12)
	local baseCF = CFrame.new(p) * CFrame.Angles(0, yaw, 0)

	local scar = makeNoCollideMesh(
		crackMeshKey,
		folder,
		crackMeshKey .. "_Scar",
		Vector3.new(diam * 0.35, thick * 0.7, diam * 0.35),
		baseCF * CFrame.new(0, -0.015, 0),
		darkColor,
		Enum.Material.Basalt,
		0.08
	)
	local glow = makeNoCollideMesh(
		crackMeshKey,
		folder,
		crackMeshKey,
		Vector3.new(diam * 0.35, thick, diam * 0.35),
		baseCF,
		glowColor,
		Enum.Material.Neon,
		0.14
	)

	local popS = TweenService:Create(scar, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = Vector3.new(diam * 1.04, thick * 0.7, diam * 1.04),
	})
	local popG = TweenService:Create(glow, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = Vector3.new(diam, thick, diam),
	})
	scope.AddTween(popS); popS:Play()
	scope.AddTween(popG); popG:Play()

	-- Tier 3 staggered cooling: glowing magma/energy seams fade BEFORE dark rock scars!
	scope.Delay(math.max(0.18, holdDuration * 0.45), function()
		if glow.Parent then
			local coolTw = TweenService:Create(glow, TweenInfo.new(math.max(0.20, holdDuration * 0.45), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			})
			scope.AddTween(coolTw); coolTw:Play()
		end
	end)
	scope.Delay(math.max(0.32, holdDuration), function()
		if scar.Parent then
			local fadeTw = TweenService:Create(scar, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			})
			scope.AddTween(fadeTw); fadeTw:Play()
		end
	end)
	AAA.TrackPart(scope, scar, holdDuration + 0.45)
	AAA.TrackPart(scope, glow, holdDuration + 0.15)
end

-- 30. Grounded 3D Ribbed Barrier / Domain Dome Mesh (barrier family: +Y up hemisphere flush on floor!)
function AAA.SpawnBarrierDomeMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	barrierMeshKey: string,
	floorPos: Vector3,
	startRadius: number,
	endRadius: number,
	coreColor: Color3,
	accentColor: Color3,
	duration: number,
	spinSpeed: number?
)
	local spin = spinSpeed or 1.4
	-- Wide clock ribs overlap the dial in elevated and near-field views.
	local clock = barrierMeshKey == "Dio__StoppedTimeDome"
	local shellAlpha = if clock then 0.67 else 0.28
	local liningAlpha = if clock then 0.84 else 0.54
	local dome = makeNoCollideMesh(
		barrierMeshKey,
		folder,
		barrierMeshKey,
		Vector3.new(startRadius * 2, startRadius * 0.98, startRadius * 2),
		CFrame.new(floorPos.X, floorPos.Y + startRadius * 0.48, floorPos.Z),
		coreColor,
		Enum.Material.Neon,
		shellAlpha + 0.04
	)
	local inner = makeNoCollideMesh(
		barrierMeshKey,
		folder,
		barrierMeshKey .. "_Inner",
		Vector3.new(startRadius * 1.72, startRadius * 0.84, startRadius * 1.72),
		CFrame.new(floorPos.X, floorPos.Y + startRadius * 0.41, floorPos.Z) * CFrame.Angles(0, math.pi / 6, 0),
		accentColor,
		Enum.Material.Neon,
		liningAlpha + 0.02
	)
	AAA.TrackPart(scope, dome, duration + 0.12)
	AAA.TrackPart(scope, inner, duration + 0.12)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not dome.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.12, duration))
		local openA = 1 - (1 - clamp01(u / 0.25)) ^ 3
		local fadeA = if u > 0.74 then clamp01((u - 0.74) / 0.26) else 0
		local r = startRadius + (endRadius - startRadius) * openA
		local h = r * 0.98
		dome.Size = Vector3.new(r * 2.0, h, r * 2.0)
		dome.CFrame = CFrame.new(floorPos.X, floorPos.Y + h * 0.48, floorPos.Z) * CFrame.Angles(0, elapsed * spin, 0)
		dome.Transparency = shellAlpha + fadeA * (1 - shellAlpha)
		if inner.Parent then
			local ih = h * 0.88
			inner.Size = Vector3.new(r * 1.78, ih, r * 1.78)
			inner.CFrame = CFrame.new(floorPos.X, floorPos.Y + ih * 0.48, floorPos.Z) * CFrame.Angles(0, -elapsed * spin * 1.35, 0)
			inner.Transparency = liningAlpha + fadeA * (1 - liningAlpha)
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
end

-- 31. Directional 3D Stream / Jet / Slipstream Wake Mesh (stream family: elongated along -Z!)
function AAA.SpawnStreamMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	streamMeshKey: string,
	origin: Vector3,
	target: Vector3,
	width: number,
	coreColor: Color3,
	accentColor: Color3,
	duration: number,
	followOrigin: (() -> Vector3)?
)
	local delta = target - origin
	if delta.Magnitude < 0.08 then
		return
	end
	local len = delta.Magnitude
	local lookCF = CFrame.lookAt(origin, target)

	local stream = makeNoCollideMesh(
		streamMeshKey,
		folder,
		streamMeshKey,
		Vector3.new(width, width * 0.68, math.max(0.5, len * 0.2)),
		lookCF * CFrame.new(0, 0, -len * 0.1),
		coreColor,
		Enum.Material.Neon,
		0.18
	)
	local outer = makeNoCollideMesh(
		streamMeshKey,
		folder,
		streamMeshKey .. "_Outer",
		Vector3.new(width * 1.38, width * 0.92, math.max(0.5, len * 0.2)),
		lookCF * CFrame.new(0, 0, -len * 0.1) * CFrame.Angles(0, 0, math.pi * 0.5),
		accentColor,
		Enum.Material.Neon,
		0.46
	)
	AAA.TrackPart(scope, stream, duration + 0.10)
	AAA.TrackPart(scope, outer, duration + 0.10)

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not stream.Parent then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local elapsed = os.clock() - startClk
		local u = clamp01(elapsed / math.max(0.08, duration))
		local base = if followOrigin then followOrigin() else origin
		local d = target - base
		if d.Magnitude > 0.08 then
			len = d.Magnitude
			lookCF = CFrame.lookAt(base, target)
		end
		local stretch = 1 - (1 - clamp01(u / 0.28)) ^ 2
		local fade = if u > 0.62 then clamp01((u - 0.62) / 0.38) else 0
		local curLen = math.max(0.4, len * stretch)
		local wNow = width * (1 - fade * 0.65)
		local roll = elapsed * 10.5
		stream.Size = Vector3.new(math.max(0.12, wNow), math.max(0.10, wNow * 0.68), curLen)
		stream.CFrame = lookCF * CFrame.new(0, 0, -curLen * 0.5) * CFrame.Angles(0, 0, roll)
		stream.Transparency = 0.18 + fade * 0.82
		if outer.Parent then
			outer.Size = Vector3.new(math.max(0.16, wNow * 1.42), math.max(0.12, wNow * 0.96), curLen * 0.95)
			outer.CFrame = lookCF * CFrame.new(0, 0, -curLen * 0.48) * CFrame.Angles(0, 0, -roll * 0.8 + 1.2)
			outer.Transparency = 0.46 + fade * 0.54
		end
		if u >= 1 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	if conn then
		scope.AddConnection(conn)
	end
end

-- 32. Forward-Bowing 3D Shock / Counter Wave Arcs (waves family: FORWARD_FLIP so convex arcs bow toward -Z!)
function AAA.SpawnWaveArcMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	waveMeshKey: string,
	cf: CFrame,
	startRadius: number,
	endRadius: number,
	forwardTravel: number,
	coreColor: Color3,
	accentColor: Color3,
	duration: number
)
	local fwdFlip = getHandoffForwardCF(waveMeshKey)
	local startH = math.max(0.28, startRadius * 0.26)
	local endH = math.max(0.22, endRadius * 0.24)

	local wave = makeNoCollideMesh(
		waveMeshKey,
		folder,
		waveMeshKey,
		Vector3.new(startRadius * 2.0, startH, startRadius * 1.8),
		cf * fwdFlip,
		accentColor,
		Enum.Material.Neon,
		0.24
	)
	local core = makeNoCollideMesh(
		waveMeshKey,
		folder,
		waveMeshKey .. "_Core",
		Vector3.new(startRadius * 1.65, startH * 0.68, startRadius * 1.5),
		cf * CFrame.new(0, 0.10, -0.15) * fwdFlip,
		coreColor,
		Enum.Material.Neon,
		0.14
	)
	local tw1 = TweenService:Create(wave, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = cf * CFrame.new(0, 0, -forwardTravel) * fwdFlip,
		Size = Vector3.new(endRadius * 2.0, endH, endRadius * 1.8),
		Transparency = 1,
	})
	local tw2 = TweenService:Create(core, TweenInfo.new(duration * 0.82, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = cf * CFrame.new(0, 0.14, -forwardTravel * 1.06) * fwdFlip,
		Size = Vector3.new(endRadius * 1.72, endH * 0.65, endRadius * 1.55),
		Transparency = 1,
	})
	scope.AddTween(tw1); tw1:Play()
	scope.AddTween(tw2); tw2:Play()
	AAA.TrackPart(scope, wave, duration + 0.08)
	AAA.TrackPart(scope, core, duration + 0.08)
end

-- 33. 3D Radial Shard / Splinter / Fragment Cluster Mesh (shards family: orbit->shatter or instant burst!)
function AAA.SpawnShardBurstMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	shardMeshKey: string,
	center: Vector3,
	startRadius: number,
	endRadius: number,
	coreColor: Color3,
	rimColor: Color3,
	duration: number,
	shatterAt: number?,
	material: Enum.Material?
)
	local mat = material or Enum.Material.Neon
	local startSz = scalePreservingAspect(shardMeshKey, startRadius * 2.0, Vector3.new(startRadius * 2, startRadius * 1.0, startRadius * 2))
	local endSz = scalePreservingAspect(shardMeshKey, endRadius * 2.0, Vector3.new(endRadius * 2, endRadius * 1.0, endRadius * 2))

	local primary = makeNoCollideMesh(shardMeshKey, folder, shardMeshKey, startSz, CFrame.new(center), coreColor, mat, 0.08)
	local rim = makeNoCollideMesh(shardMeshKey, folder, shardMeshKey .. "_Rim", startSz * 1.12, CFrame.new(center) * CFrame.Angles(0.18, math.pi * 0.65, -0.14), rimColor, Enum.Material.SmoothPlastic, 0.24)
	AAA.TrackPart(scope, primary, duration + 0.10)
	AAA.TrackPart(scope, rim, duration + 0.10)

	if shatterAt and shatterAt > 0 and shatterAt < duration then
		local orbitTw1 = TweenService:Create(primary, TweenInfo.new(shatterAt, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			CFrame = CFrame.new(center) * CFrame.Angles(0, math.rad(75), 0),
		})
		local orbitTw2 = TweenService:Create(rim, TweenInfo.new(shatterAt, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			CFrame = CFrame.new(center) * CFrame.Angles(0.18, math.pi * 0.65 - math.rad(85), -0.14),
		})
		scope.AddTween(orbitTw1); orbitTw1:Play()
		scope.AddTween(orbitTw2); orbitTw2:Play()
		scope.Delay(shatterAt, function()
			local rem = math.max(0.12, duration - shatterAt)
			if primary.Parent then
				local b1 = TweenService:Create(primary, TweenInfo.new(rem, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = endSz,
					CFrame = CFrame.new(center + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0.35, math.rad(195), 0.20),
					Transparency = 1,
				})
				scope.AddTween(b1); b1:Play()
			end
			if rim.Parent then
				local b2 = TweenService:Create(rim, TweenInfo.new(rem, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = endSz * 1.18,
					CFrame = CFrame.new(center + Vector3.new(0, 0.8, 0)) * CFrame.Angles(-0.25, -math.rad(160), -0.18),
					Transparency = 1,
				})
				scope.AddTween(b2); b2:Play()
			end
		end)
	else
		local b1 = TweenService:Create(primary, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = endSz,
			CFrame = CFrame.new(center + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0.28, math.rad(135), 0.16),
			Transparency = 1,
		})
		local b2 = TweenService:Create(rim, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = endSz * 1.15,
			CFrame = CFrame.new(center + Vector3.new(0, 0.6, 0)) * CFrame.Angles(-0.22, -math.rad(120), -0.14),
			Transparency = 1,
		})
		scope.AddTween(b1); b1:Play()
		scope.AddTween(b2); b2:Play()
	end
end

-- 34. Swirling 3D Petal / Rosette Cluster Mesh (petals family!)
function AAA.SpawnPetalBurstMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	petalMeshKey: string,
	center: Vector3,
	startRadius: number,
	endRadius: number,
	coreColor: Color3,
	petalColor: Color3,
	duration: number
)
	local s0 = scalePreservingAspect(petalMeshKey, startRadius * 1.8, Vector3.new(startRadius * 1.8, startRadius * 0.8, startRadius * 1.8))
	local s1 = scalePreservingAspect(petalMeshKey, endRadius * 2.1, Vector3.new(endRadius * 2.1, endRadius * 1.1, endRadius * 2.1))
	local p1 = makeNoCollideMesh(petalMeshKey, folder, petalMeshKey, s0, CFrame.new(center), petalColor, Enum.Material.Neon, 0.16)
	local p2 = makeNoCollideMesh(petalMeshKey, folder, petalMeshKey .. "_Core", s0 * 0.78, CFrame.new(center + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.pi * 0.5, 0), coreColor, Enum.Material.Neon, 0.24)
	AAA.TrackPart(scope, p1, duration + 0.10)
	AAA.TrackPart(scope, p2, duration + 0.10)

	local tw1 = TweenService:Create(p1, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = s1,
		CFrame = CFrame.new(center + Vector3.new(0, 2.8, 0)) * CFrame.Angles(0.12, math.rad(220), 0.08),
		Transparency = 1,
	})
	local tw2 = TweenService:Create(p2, TweenInfo.new(duration * 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = s1 * 0.85,
		CFrame = CFrame.new(center + Vector3.new(0, 3.6, 0)) * CFrame.Angles(-0.10, -math.rad(250), -0.06),
		Transparency = 1,
	})
	scope.AddTween(tw1); tw1:Play()
	scope.AddTween(tw2); tw2:Play()
end

-- 35. Directional 3D Multi-Blade / Fan / Cross Mesh (blades family: FORWARD_FLIP so sharp tips lead -Z!)
function AAA.SpawnBladeClusterMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	bladeMeshKey: string,
	cf: CFrame,
	startSize: number,
	endSize: number,
	forwardTravel: number,
	coreColor: Color3,
	accentColor: Color3,
	duration: number
)
	local fwdFlip = getHandoffForwardCF(bladeMeshKey)
	local s0 = scalePreservingAspect(bladeMeshKey, startSize, Vector3.new(startSize * 0.58, startSize * 0.10, startSize))
	local s1 = scalePreservingAspect(bladeMeshKey, endSize, Vector3.new(endSize * 0.58, endSize * 0.10, endSize))

	local blades = makeNoCollideMesh(bladeMeshKey, folder, bladeMeshKey, s0, cf * fwdFlip, coreColor, Enum.Material.Neon, 0.02)
	local hasSA = blades:FindFirstChildWhichIsA("SurfaceAppearance") ~= nil
	if not hasSA then
		blades.Transparency = 0.06
	end
	AAA.TrackPart(scope, blades, duration + 0.08)
	local tw1 = TweenService:Create(blades, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = cf * CFrame.new(0, 0, -forwardTravel) * fwdFlip,
		Size = s1,
		Transparency = 1,
	})
	scope.AddTween(tw1); tw1:Play()

	if not hasSA then
		local shadow = makeNoCollideMesh(bladeMeshKey, folder, bladeMeshKey .. "_Ink", s0 * 1.12, cf * CFrame.new(0, -0.08, 0.12) * fwdFlip, accentColor, Enum.Material.SmoothPlastic, 0.24)
		AAA.TrackPart(scope, shadow, duration + 0.08)
		local tw2 = TweenService:Create(shadow, TweenInfo.new(duration * 0.92, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = cf * CFrame.new(0, -0.10, -forwardTravel * 0.95) * fwdFlip,
			Size = s1 * 1.12,
			Transparency = 1,
		})
		scope.AddTween(tw2); tw2:Play()
	end
end

-- 36. Jagged 3D Lightning / Space-Time Fracture Mesh (lightning family!)
function AAA.SpawnLightningMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	lightningMeshKey: string,
	cf: CFrame,
	startRadius: number,
	endRadius: number,
	coreColor: Color3,
	accentColor: Color3,
	duration: number
)
	local s0 = scalePreservingAspect(lightningMeshKey, startRadius * 2.0, Vector3.new(startRadius * 2, startRadius * 0.36, startRadius * 2))
	local s1 = scalePreservingAspect(lightningMeshKey, endRadius * 2.0, Vector3.new(endRadius * 2, endRadius * 0.42, endRadius * 2))

	local bolt = makeNoCollideMesh(lightningMeshKey, folder, lightningMeshKey, s0, cf, coreColor, Enum.Material.Neon, 0.04)
	local ink = makeNoCollideMesh(lightningMeshKey, folder, lightningMeshKey .. "_Accent", s0 * 1.14, cf * CFrame.Angles(0.12, 0.45, -0.10), accentColor, Enum.Material.Neon, 0.34)
	AAA.TrackPart(scope, bolt, duration + 0.08)
	AAA.TrackPart(scope, ink, duration + 0.08)

	local tw1 = TweenService:Create(bolt, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = s1,
		CFrame = cf * CFrame.Angles(0, math.rad(28), 0),
		Transparency = 1,
	})
	local tw2 = TweenService:Create(ink, TweenInfo.new(duration * 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = s1 * 1.18,
		CFrame = cf * CFrame.Angles(0.18, math.rad(-32), -0.14),
		Transparency = 1,
	})
	scope.AddTween(tw1); tw1:Play()
	scope.AddTween(tw2); tw2:Play()
end

-- 37. Vertical Gothic Coffin Lock Doors (doors family: Aizen__CoffinLock slamming onto 4 faces of Kurohitsugi!)
function AAA.SpawnCoffinLocksMesh(
	scope: VFXToolkit.VisualScope,
	folder: Folder,
	lockMeshKey: string,
	floorPos: Vector3,
	coffinHalfExtent: number,
	height: number,
	lockColor: Color3,
	rimColor: Color3,
	duration: number,
	shatterAt: number
)
	local doorSz = scalePreservingAspect(lockMeshKey, height, Vector3.new(height * 0.63, height, height * 0.16))
	for i = 0, 3 do
		local yaw = i * (math.pi * 0.5)
		local dir = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		local outerPos = Vector3.new(floorPos.X, floorPos.Y + doorSz.Y * 0.50, floorPos.Z) + dir * (coffinHalfExtent * 2.15)
		local lockedPos = Vector3.new(floorPos.X, floorPos.Y + doorSz.Y * 0.50, floorPos.Z) + dir * (coffinHalfExtent * 1.04)
		local openCF = CFrame.new(outerPos) * CFrame.Angles(0, yaw, 0)
		local lockCF = CFrame.new(lockedPos) * CFrame.Angles(0, yaw, 0)

		local door = makeNoCollideMesh(lockMeshKey, folder, lockMeshKey, doorSz, openCF, if i % 2 == 0 then lockColor else rimColor, if i % 2 == 0 then Enum.Material.SmoothPlastic else Enum.Material.Neon, if i % 2 == 0 then 0.12 else 0.42)
		local slamTw = TweenService:Create(door, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			CFrame = lockCF,
		})
		scope.AddTween(slamTw); slamTw:Play()

		scope.Delay(shatterAt, function()
			if door.Parent then
				local blastPos = lockedPos + dir * (coffinHalfExtent * 2.2) + Vector3.new(0, 1.5, 0)
				local outTw = TweenService:Create(door, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = CFrame.new(blastPos) * CFrame.Angles(0.35, yaw + 0.5, 0.25),
					Transparency = 1,
				})
				scope.AddTween(outTw); outTw:Play()
			end
		end)
		AAA.TrackPart(scope, door, duration + 0.15)
	end
end

return AAA
