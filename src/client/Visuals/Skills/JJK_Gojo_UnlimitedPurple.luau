--!strict
-- ============================================================================
-- JJK_Gojo_Evo — HƯ THỨC: TỬ VÔ HẠN (UNLIMITED HOLLOW PURPLE)
-- Built with /roblox-anime-vfx-mastery (Tier B Hybrid Composition):
--   - #17 & #47: Optical Venn-Diagram Merge + Quiet Bubble Valley + 14f Live-3D 1-Bit Strobe
--   - #66: 400ms Silence Pinpoint Bead (<0.3% bright) + 4-Shell Counter-Rotating Cutout Nuke
--   - #33 & #61: Mid-Flash Concealed Dual-Ring Basalt Crater (13 inner + 11 outer)
--   - #73B: Native EmitterShape Razor Ground Ring (Disc+Volume+P=0, Y=0.135) +
--           Ground-Flush Hemisphere (Sphere+Surface+P=0.5) + Dual-Layer Volumetric Orbs
--   - #11/#23/#60E: 2-Layer Cooling Fissures + 4-Tier Staggered Void-Inversion Dissipation
-- ============================================================================

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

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
	ComputePose: (unitId: string, elapsed: number, dur: number, rigScale: number) -> (VFXToolkit.R15SkillPose, number, number),
	PlayVFX: (ctx: SkillContext) -> (),
}

local UNLIMITED_PURPLE_DURATION = 3.80
local MAX_IMPACT_FRAME_DIST = 125

-- ============================================================================
-- 3-TIER HOLLOW PURPLE / COSMIC VOID PALETTE (Zero-3rd-Channel Lock & Anti-Salmon)
-- ============================================================================
local BLUE_CORE = Color3.fromRGB(228, 254, 255)
local BLUE_MID = Color3.fromRGB(24, 228, 230) -- #18E4E6 (R=0 lock)
local BLUE_RIM = Color3.fromRGB(2, 53, 191) -- #0235BF

local RED_CORE = Color3.fromRGB(255, 232, 240) -- #FFE8F0
local RED_MID = Color3.fromRGB(255, 14, 42) -- #FF0E2A (Anti-Salmon LE <= 0.65)
local RED_RIM = Color3.fromRGB(90, 0, 12) -- #5A000C

local PURPLE_CORE = Color3.fromRGB(253, 251, 253) -- #FDFBFD (<= 2% screen cap)
local PURPLE_MID = Color3.fromRGB(168, 85, 247) -- #A855F7
local PURPLE_INDIGO = Color3.fromRGB(105, 94, 254) -- #695EFE
local ROSE_ACCENT = Color3.fromRGB(255, 136, 184) -- #FF88B8 (<= 15% nebula contact)
local VOID_DARK = Color3.fromRGB(5, 2, 8) -- #050208 (LE=0 event horizon)
local BASALT_DARK = Color3.fromRGB(20, 24, 32) -- #141820 (Reflectance=0.12)
local PURE_WHITE = Color3.new(1, 1, 1)

-- Shared client-side active strobe / FOV guard for 2Hz spam safety
local activeStrobeToken = 0
local activeFovBase: number? = nil
local activeFovToken = 0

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

local function easeOutBack(t: number): number
	local s = clamp01(t) - 1
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * s * s * s + c1 * s * s
end

local function waitFrames(count: number)
	for _ = 1, count do
		RunService.RenderStepped:Wait()
	end
end

-- ============================================================================
-- CLIENT-ONLY 14-FRAME LIVE-3D 1-BIT STROBE (#47: 2B->4W->2B->1W->1N->4W)
-- ============================================================================
local function playFourteenFrameImpactStrobe(epicenter: Vector3, isLocal: boolean, onMidFlash: (() -> ())?)
	if not isLocal or not RunService:IsClient() then
		if onMidFlash then
			onMidFlash()
		end
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - epicenter).Magnitude > MAX_IMPACT_FRAME_DIST then
		if onMidFlash then
			onMidFlash()
		end
		return
	end

	-- Destroy any stale impact CC from overlapping casts (2Hz spam safe)
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch.Name == "VFX_UnlimitedPurpleImpactCC" and ch:IsA("ColorCorrectionEffect") then
			ch:Destroy()
		end
	end

	activeStrobeToken += 1
	local myToken = activeStrobeToken

	task.spawn(function()
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "VFX_UnlimitedPurpleImpactCC"
		cc.Parent = Lighting

		local B = { Bri = -0.35, Con = 42, Sat = -1 }
		local W = { Bri = 0.42, Con = -42, Sat = -1 }
		local N = { Bri = 0, Con = 0, Sat = 0 }

		local steps = {
			{ Frames = 2, State = B, TriggerMid = true },
			{ Frames = 4, State = W, TriggerMid = false },
			{ Frames = 2, State = B, TriggerMid = false },
			{ Frames = 1, State = W, TriggerMid = false },
			{ Frames = 1, State = N, TriggerMid = false }, -- 1f color breath resets eye fatigue
			{ Frames = 4, State = W, TriggerMid = false },
		}

		local midFired = false
		local ok, err = pcall(function()
			for _, step in ipairs(steps) do
				if activeStrobeToken ~= myToken or not cc.Parent then
					break
				end
				cc.Brightness = step.State.Bri
				cc.Contrast = step.State.Con
				cc.Saturation = step.State.Sat
				cc.TintColor = PURE_WHITE
				if step.TriggerMid and not midFired then
					midFired = true
					if onMidFlash then
						onMidFlash()
					end
				end
				waitFrames(step.Frames)
			end
		end)

		if cc.Parent then
			cc:Destroy()
		end
		if not midFired and onMidFlash then
			onMidFlash()
		end
		if not ok then
			warn("[JJK_Gojo_UnlimitedPurple] Strobe error:", err)
		end
	end)
end

-- ============================================================================
-- CAMERA FOV RUBBER-BAND (#07: Pull-In 70->62 -> Explosive Kick -> 92 -> 70)
-- ============================================================================
local function driveCameraFovRubberBand(epicenter: Vector3, isLocal: boolean, targetDelta: number, snapSec: number, settleSec: number?)
	if not isLocal or not RunService:IsClient() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - epicenter).Magnitude > MAX_IMPACT_FRAME_DIST then
		return
	end

	if activeFovBase == nil then
		activeFovBase = cam.FieldOfView
	end
	local baseFov = activeFovBase or 70
	activeFovToken += 1
	local myToken = activeFovToken
	local targetFov = math.clamp(baseFov + targetDelta, 50, 102)

	local tw = TweenService:Create(
		cam,
		TweenInfo.new(snapSec, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
		{ FieldOfView = targetFov }
	)
	tw:Play()

	if settleSec and settleSec > 0 then
		tw.Completed:Once(function()
			local curCam = Workspace.CurrentCamera
			if curCam and activeFovToken == myToken then
				local backTw = TweenService:Create(
					curCam,
					TweenInfo.new(settleSec, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
					{ FieldOfView = baseFov }
				)
				backTw:Play()
				backTw.Completed:Once(function()
					if activeFovToken == myToken then
						activeFovBase = nil
					end
				end)
			end
		end)
	end
end

-- ============================================================================
-- NATIVE EMITTERSHAPE PRIMITIVES (#73B) + 1.3x INK-BACKING (#13 B12)
-- ============================================================================
local function attachInkBackingClone(coreEmitter: ParticleEmitter, inkColor: Color3?, sizeMult: number?, speedMult: number?): ParticleEmitter
	local sM = sizeMult or 1.35
	local vM = speedMult or 1.25
	local ink = coreEmitter:Clone()
	ink.Name = coreEmitter.Name .. "_InkBacking"
	ink.Color = ColorSequence.new(inkColor or VOID_DARK)
	ink.LightEmission = 0
	ink.LightInfluence = 0
	ink.Brightness = 1
	ink.ZOffset = coreEmitter.ZOffset - 1.5
	ink.Speed = NumberRange.new(coreEmitter.Speed.Min * vM, coreEmitter.Speed.Max * vM)
	local kps: { NumberSequenceKeypoint } = {}
	for _, kp in ipairs(coreEmitter.Size.Keypoints) do
		table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value * sM, kp.Envelope * sM))
	end
	ink.Size = NumberSequence.new(kps)
	ink.Parent = coreEmitter.Parent
	return ink
end

-- #73B: Razor 2D Ground Ring (Disc + Volume + ShapePartial = 0, Size.Y = 0.135, Unlit-HDR B=10)
local function createRazorGroundRing(parent: Instance, groundPos: Vector3, radius: number, color: Color3, rate: number): (Part, ParticleEmitter)
	local host = VFXToolkit.MakeSafePart(
		parent,
		"UnlimitedPurpleRazorRing",
		Enum.PartType.Block,
		Vector3.new(radius * 2, 0.135, radius * 2),
		CFrame.new(groundPos + Vector3.new(0, 0.07, 0)),
		color,
		Enum.Material.SmoothPlastic,
		1
	)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = VFXAssets.Textures.Ptc_ImpactStar4 or VFXAssets.Textures.Ptc_SoftGlowOrb
	pe.Shape = Enum.ParticleEmitterShape.Disc
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pe.ShapePartial = 0
	pe.EmissionDirection = Enum.NormalId.Top
	pe.LockedToPart = true
	pe.Speed = NumberRange.new(0)
	pe.Lifetime = NumberRange.new(0.45, 0.72)
	pe.Rate = rate
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(0.4, 1.05),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0
	pe.LightInfluence = 0
	pe.Brightness = 10 -- Unlit-HDR alpha glow: zero additive whiteout
	pe.Parent = host
	return host, pe
end

-- #73B: Zero-Waste Ground Hemisphere Dome (Sphere + Surface + ShapePartial = 0.5, Dir = Top)
local function createGroundHemisphereField(parent: Instance, groundPos: Vector3, radiusXZ: number, heightY: number, color: Color3): (Part, ParticleEmitter)
	local host = VFXToolkit.MakeSafePart(
		parent,
		"UnlimitedPurpleHemisphere",
		Enum.PartType.Block,
		Vector3.new(radiusXZ * 2, heightY * 2, radiusXZ * 2),
		CFrame.new(groundPos),
		color,
		Enum.Material.SmoothPlastic,
		1
	)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = VFXAssets.Textures.Ptc_SparkleStar or VFXAssets.Textures.Ptc_SoftGlowOrb
	pe.Shape = Enum.ParticleEmitterShape.Sphere
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	pe.ShapePartial = 0.5
	pe.EmissionDirection = Enum.NormalId.Top
	pe.LockedToPart = true
	pe.Speed = NumberRange.new(0)
	pe.Lifetime = NumberRange.new(0.55, 0.85)
	pe.Rate = 210
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 1.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PURPLE_CORE),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(1, ROSE_ACCENT),
	})
	pe.LightEmission = 0
	pe.LightInfluence = 0
	pe.Brightness = 10 -- Unlit-HDR alpha glow
	pe.Parent = host
	return host, pe
end

-- #73B: Dual-Layer Volumetric Orb (Sphere+Volume core + Sphere+Surface rim + Mesh_SwirlSphere)
type DualLayerOrb = {
	Host: Part,
	Swirl: BasePart,
	VolumeEm: ParticleEmitter,
	SurfaceEm: ParticleEmitter,
	InkEm: ParticleEmitter?,
	Light: PointLight,
	BaseRadius: number,
	Update: (self: DualLayerOrb, pos: Vector3, scaleMult: number, spinRad: number) -> (),
	Destroy: (self: DualLayerOrb) -> (),
}

local function createDualLayerOrb(
	parent: Instance,
	name: string,
	radius: number,
	coreCol: Color3,
	midCol: Color3,
	rimCol: Color3,
	midLE: number,
	isSuction: boolean
): DualLayerOrb
	local dia = radius * 2
	local host = VFXToolkit.MakeSafePart(
		parent,
		name .. "_Host",
		Enum.PartType.Ball,
		Vector3.new(dia, dia, dia),
		CFrame.identity,
		midCol,
		Enum.Material.SmoothPlastic,
		1
	)
	local swirl = VFXToolkit.SpawnVFXMesh(
		parent,
		"Mesh_SwirlSphere",
		Vector3.new(dia, dia, dia),
		CFrame.identity,
		midCol,
		Enum.Material.Neon,
		0.14
	)

	-- Inner chord-bright Volume core
	local volEm = Instance.new("ParticleEmitter")
	volEm.Name = "OrbVolumeCore"
	volEm.Texture = VFXAssets.Textures.Ptc_SoftGlowOrb
	volEm.Shape = Enum.ParticleEmitterShape.Sphere
	volEm.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	volEm.LockedToPart = true
	volEm.Speed = NumberRange.new(0.2, 1.2)
	volEm.Lifetime = NumberRange.new(0.18, 0.28)
	volEm.Rate = 48
	volEm.LightEmission = math.min(midLE + 0.2, 0.90)
	volEm.Brightness = 6
	volEm.LightInfluence = 0
	volEm.Color = ColorSequence.new(coreCol, midCol)
	volEm.Size = NumberSequence.new(radius * 0.55, 0)
	volEm.Parent = host

	-- Outer Fresnel Surface shell (Inward for Blue suction, Outward for Red repulsion)
	local surfEm = Instance.new("ParticleEmitter")
	surfEm.Name = "OrbSurfaceShell"
	surfEm.Texture = VFXAssets.Textures.Ptc_SparkStreak
	surfEm.Shape = Enum.ParticleEmitterShape.Sphere
	surfEm.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	surfEm.ShapeInOut = if isSuction then Enum.ParticleEmitterShapeInOut.Inward else Enum.ParticleEmitterShapeInOut.Outward
	surfEm.Orientation = Enum.ParticleOrientation.VelocityParallel
	surfEm.Speed = NumberRange.new(if isSuction then 14 else 16, if isSuction then 24 else 28)
	surfEm.Drag = 4.5
	surfEm.Lifetime = NumberRange.new(0.20, 0.34)
	surfEm.Rate = 36
	surfEm.LightEmission = midLE
	surfEm.Brightness = 5
	surfEm.LightInfluence = 0
	surfEm.Color = ColorSequence.new(midCol, rimCol)
	surfEm.Size = NumberSequence.new(radius * 0.32, 0)
	surfEm.Parent = host

	local inkEm: ParticleEmitter? = nil
	if not isSuction then
		inkEm = attachInkBackingClone(surfEm, VOID_DARK, 1.32, 1.22)
	end

	local pl = Instance.new("PointLight")
	pl.Color = midCol
	pl.Range = math.clamp(radius * 8, 16, 42)
	pl.Brightness = 2.4
	pl.Shadows = false
	pl.Parent = host

	local dead = false
	return {
		Host = host,
		Swirl = swirl,
		VolumeEm = volEm,
		SurfaceEm = surfEm,
		InkEm = inkEm,
		Light = pl,
		BaseRadius = radius,
		Update = function(self: DualLayerOrb, pos: Vector3, scaleMult: number, spinRad: number)
			if dead or not host.Parent then
				return
			end
			local curDia = math.max(0.25, self.BaseRadius * 2 * scaleMult)
			host.Size = Vector3.new(curDia, curDia, curDia)
			host.CFrame = CFrame.new(pos)
			if swirl.Parent then
				swirl.Size = Vector3.new(curDia, curDia, curDia)
				swirl.CFrame = CFrame.new(pos) * CFrame.Angles(spinRad * 0.7, spinRad, spinRad * 0.45)
			end
		end,
		Destroy = function(_self: DualLayerOrb)
			if dead then
				return
			end
			dead = true
			volEm.Enabled = false
			surfEm.Enabled = false
			if inkEm then
				inkEm.Enabled = false
			end
			pl.Enabled = false
			if swirl.Parent then
				swirl:Destroy()
			end
			Debris:AddItem(host, 0.35)
		end,
	}
end

-- ============================================================================
-- #33 + #61: DUAL-RING BASALT CRATER + #17 TRAIL-ANCHORED MONOLITHS + 2-LAYER COOLING FISSURE
-- ============================================================================
local function spawnDualRingBasaltCrater(parent: Instance, groundPos: Vector3, scale: number, holdSec: number)
	local craterFolder = Instance.new("Folder")
	craterFolder.Name = "UnlimitedPurpleDualRingCrater"
	craterFolder.Parent = parent

	-- 2-Layer Decoupled Cooling Fissures (#11/#58): Emissive veins die 0.75s BEFORE LE=0 black cracks!
	VFXToolkit.SpawnDecalPlate(
		craterFolder,
		"UnlimitedPurpleDarkScar",
		VFXAssets.Textures.Ground_CraterCrack,
		groundPos + Vector3.new(0, 0.03, 0),
		46 * scale,
		VOID_DARK,
		0.04,
		holdSec + 1.45,
		math.random(0, 360)
	)
	VFXToolkit.SpawnDecalPlate(
		craterFolder,
		"UnlimitedPurpleCoolingVeins",
		VFXAssets.Textures.Ground_EnergyFissureGlow or VFXAssets.Textures.Ground_CraterCrack,
		groundPos + Vector3.new(0, 0.06, 0),
		42 * scale,
		PURPLE_MID,
		0.04,
		holdSec + 0.55, -- Cools and fades 0.90s BEFORE dark scar!
		math.random(0, 360)
	)

	-- Inner Ring (N=13, steep 40-55 deg) + Outer Ring (N=11, wide 15-28 deg)
	local rings = {
		{ Radius = 10.5 * scale, Count = 13, TiltMin = 40, TiltMax = 55, Scale = 1.0 * scale },
		{ Radius = 21.0 * scale, Count = 11, TiltMin = 15, TiltMax = 28, Scale = 1.45 * scale },
	}
	for rIdx, ring in ipairs(rings) do
		local circumference = 2 * math.pi * ring.Radius
		local slabW = (circumference / ring.Count) * 1.12
		for i = 1, ring.Count do
			local ang = ((i - 1) / ring.Count) * math.pi * 2 + (math.random() - 0.5) * 0.14
			local worldPt = groundPos + Vector3.new(math.cos(ang) * ring.Radius, 0, math.sin(ang) * ring.Radius)
			local tiltDeg = -(ring.TiltMin + math.random() * (ring.TiltMax - ring.TiltMin))
			local slabH = (2.4 + math.random() * 1.6) * ring.Scale
			local slabD = (3.2 + math.random() * 1.8) * ring.Scale

			local lookOut = CFrame.lookAt(worldPt, groundPos) * CFrame.Angles(math.rad(tiltDeg), 0, math.rad((math.random() - 0.5) * 14))
			local restCF = lookOut * CFrame.new(0, slabH * 0.24, 0)
			local buriedCF = restCF * CFrame.new(0, -slabH * 1.45, 0)

			local slab = Instance.new("WedgePart")
			slab.Name = string.format("BasaltSlab_%d_%d", rIdx, i)
			slab.Material = Enum.Material.Slate
			slab.Color = BASALT_DARK
			slab.Reflectance = 0.12
			slab.Anchored = true
			slab.CanCollide = false
			slab.CanTouch = false
			slab.CanQuery = false
			slab.CastShadow = false
			slab.Size = Vector3.new(slabW, slabH, slabD)
			slab.CFrame = buriedCF
			slab.Parent = craterFolder

			-- 80ms Back.Out rise concealed cleanly inside the 14-frame monochrome impact strobe!
			TweenService:Create(slab, TweenInfo.new(0.08, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = restCF,
			}):Play()

			task.delay(holdSec + math.random() * 0.30, function()
				if slab.Parent then
					TweenService:Create(slab, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = buriedCF,
						Transparency = 1,
					}):Play()
				end
			end)
		end
	end

	Debris:AddItem(craterFolder, holdSec + 1.65)
end

-- #17 + #13 B13: Trail-Anchored Monolithic Basalt Debris (kinetic motion arcs across sky)
local function launchTrailAnchoredMonoliths(parent: Instance, groundPos: Vector3, scale: number, count: number)
	type Monolith = {
		Part: Part,
		Pos: Vector3,
		Vel: Vector3,
		RotVel: Vector3,
		Age: number,
		Life: number,
		Trail: Trail,
	}
	local rocks: { Monolith } = {}
	for i = 1, math.min(count, 12) do
		local ang = ((i - 1) / math.max(1, count)) * math.pi * 2 + (math.random() - 0.5) * 0.4
		local dirXZ = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local sz = Vector3.new(1.8 + math.random() * 1.8, 2.4 + math.random() * 2.4, 1.8 + math.random() * 1.6) * scale
		local startPos = groundPos + dirXZ * ((4 + math.random() * 5) * scale) + Vector3.new(0, 1.5 * scale, 0)

		local p = VFXToolkit.MakeSafePart(
			parent,
			"VoidMonolith_" .. tostring(i),
			Enum.PartType.Block,
			sz,
			CFrame.new(startPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			BASALT_DARK,
			Enum.Material.Slate,
			0.02
		)
		p.Reflectance = 0.12

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, sz.Y * 0.42, 0)
		a0.Parent = p
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -sz.Y * 0.42, 0)
		a1.Parent = p

		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = 0.42
		tr.MinLength = 0.06
		tr.LightEmission = 0.65
		tr.LightInfluence = 0
		tr.Color = ColorSequence.new(Color3.fromRGB(235, 240, 248), PURPLE_MID)
		tr.Transparency = NumberSequence.new(0.18, 1)
		tr.WidthScale = NumberSequence.new(0.32, 0)
		tr.Parent = p

		table.insert(rocks, {
			Part = p,
			Pos = startPos,
			Vel = dirXZ * ((24 + math.random() * 22) * scale) + Vector3.new(0, (46 + math.random() * 28) * scale, 0),
			RotVel = Vector3.new((math.random() - 0.5) * 8, (math.random() - 0.5) * 8, (math.random() - 0.5) * 8),
			Age = 0,
			Life = 1.15 + math.random() * 0.45,
			Trail = tr,
		})
	end

	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		local stepDt = math.min(dt, 0.05)
		for idx = #rocks, 1, -1 do
			local rk = rocks[idx]
			rk.Age += stepDt
			local a = rk.Age / rk.Life
			if a >= 1 or not rk.Part.Parent or not parent.Parent then
				if rk.Part.Parent then
					rk.Part:Destroy()
				end
				table.remove(rocks, idx)
			else
				rk.Vel += Vector3.new(0, -78 * scale, 0) * stepDt
				rk.Pos += rk.Vel * stepDt
				if rk.Pos.Y < groundPos.Y + rk.Part.Size.Y * 0.3 then
					rk.Pos = Vector3.new(rk.Pos.X, groundPos.Y + rk.Part.Size.Y * 0.3, rk.Pos.Z)
					rk.Vel = Vector3.new(rk.Vel.X * 0.58, math.abs(rk.Vel.Y) * 0.22, rk.Vel.Z * 0.58)
				end
				local rot = rk.RotVel * rk.Age
				rk.Part.CFrame = CFrame.new(rk.Pos) * CFrame.Angles(rot.X, rot.Y, rot.Z)
				if a > 0.70 then
					rk.Trail.Enabled = false
					rk.Part.Transparency = clamp01((a - 0.70) / 0.30)
				end
			end
		end
		if #rocks == 0 then
			conn:Disconnect()
		end
	end)
end

-- ============================================================================
-- R15 CHOREOGRAPHY (3.80s — SKY ASCENT -> DUAL ORBS -> SILENCE PINCH -> UNLIMITED RELEASE)
-- ============================================================================
local function computeUnlimitedPurplePose(
	_unitId: string,
	elapsed: number,
	dur: number,
	rigScale: number
): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local rawT = math.clamp(elapsed, 0, safeDur)
	local t = rawT * (UNLIMITED_PURPLE_DURATION / safeDur)
	local scale = math.max(0.25, rigScale)

	local poseNeutral = VFXToolkit.NeutralPose()
	local poseCrouch = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(12, 0, 0),
		Waist = Vector3.new(-14, 0, 0),
		LeftShoulder = Vector3.new(-18, -8, -18),
		RightShoulder = Vector3.new(-18, 8, 18),
		LeftHip = Vector3.new(34, 8, -8),
		RightHip = Vector3.new(34, -8, 8),
		LeftKnee = Vector3.new(-54, 0, 0),
		RightKnee = Vector3.new(-54, 0, 0),
	})
	local poseSpread = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(-10, 0, 0),
		Waist = Vector3.new(-6, 0, 0),
		Neck = Vector3.new(20, 0, 0),
		LeftShoulder = Vector3.new(102, -16, -86),
		RightShoulder = Vector3.new(102, 16, 86),
		LeftElbow = Vector3.new(18, 0, 0),
		RightElbow = Vector3.new(18, 0, 0),
		LeftHip = Vector3.new(26, 6, -6),
		RightHip = Vector3.new(8, -4, 6),
		LeftKnee = Vector3.new(-48, 0, 0),
		RightKnee = Vector3.new(-18, 0, 0),
		LeftAnkle = Vector3.new(-22, 0, 0),
		RightAnkle = Vector3.new(-22, 0, 0),
	})
	local posePinch = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(-8, 4, 0),
		Waist = Vector3.new(-10, -14, 0),
		Neck = Vector3.new(22, 12, 0),
		LeftShoulder = Vector3.new(126, 18, -16),
		RightShoulder = Vector3.new(132, -18, 16),
		LeftElbow = Vector3.new(42, 0, 0),
		RightElbow = Vector3.new(46, 0, 0),
		LeftHip = Vector3.new(28, 6, -6),
		RightHip = Vector3.new(10, -4, 6),
		LeftKnee = Vector3.new(-50, 0, 0),
		RightKnee = Vector3.new(-20, 0, 0),
	})
	local poseUnleash = VFXToolkit.BuildPoseFromDeg({
		Root = Vector3.new(-18, -8, 0),
		Waist = Vector3.new(-16, 18, 0),
		Neck = Vector3.new(26, -10, 0),
		LeftShoulder = Vector3.new(14, -22, -96),
		RightShoulder = Vector3.new(78, -10, 26),
		LeftElbow = Vector3.new(16, 0, 0),
		RightElbow = Vector3.new(6, 0, 0),
		RightWrist = Vector3.new(24, 0, 0),
		LeftHip = Vector3.new(24, 6, -6),
		RightHip = Vector3.new(6, -4, 6),
		LeftKnee = Vector3.new(-44, 0, 0),
		RightKnee = Vector3.new(-14, 0, 0),
	})

	local backstep = 11.5
	local pose = poseNeutral
	local hoverY = 0
	local lungeZ = 0

	if t <= 0.22 then
		local a = VFXToolkit.SmootherStep(t / 0.22)
		pose = VFXToolkit.LerpPose(poseNeutral, poseCrouch, a)
		hoverY = -0.30 * a
	elseif t <= 0.68 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.22, 0.68))
		pose = VFXToolkit.LerpPose(poseCrouch, poseSpread, a)
		hoverY = lerpNum(-0.30, 12.5, a)
		lungeZ = backstep * a
	elseif t <= 1.78 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.30, 1.78))
		pose = VFXToolkit.LerpPose(poseSpread, posePinch, a)
		hoverY = 12.5 + math.sin(t * 2.8) * 0.18
		lungeZ = backstep
	elseif t <= 2.18 then
		-- Silence Vacuum hold: subtle high-frequency tremor
		local vib = math.sin(t * 48) * 0.06
		pose = posePinch
		hoverY = 12.85 + vib
		lungeZ = backstep
	elseif t <= 3.15 then
		local snap = easeOutBack(VFXToolkit.SubProgress(t, 2.18, 2.36))
		local hang = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 2.36, 3.15))
		pose = VFXToolkit.LerpPose(posePinch, poseUnleash, clamp01(snap))
		hoverY = 12.85 + 1.15 * snap - 1.45 * hang
		lungeZ = backstep + 0.85 * snap
	else
		local d = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 3.15, UNLIMITED_PURPLE_DURATION))
		pose = VFXToolkit.LerpPose(poseUnleash, poseNeutral, d)
		hoverY = 12.55 * (1 - d)
		lungeZ = (backstep + 0.85) * (1 - d)
	end

	return pose, hoverY * scale, lungeZ * scale
end

local function sampleRigOrigin(ctx: SkillContext): (Vector3, Vector3, Vector3)
	local basePos = ctx.StartPos
	local yaw = ctx.FacingYaw
	if ctx.UnitModel and ctx.UnitModel.Parent then
		local rp = ctx.UnitModel:FindFirstChild("HumanoidRootPart") or ctx.UnitModel.PrimaryPart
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
	flatFwd = if flatFwd.Magnitude > 0.01 then flatFwd.Unit else Vector3.new(0, 0, -1)
	local flatRight = Vector3.new(-flatFwd.Z, 0, flatFwd.X)
	return basePos, flatFwd, flatRight
end

-- ============================================================================
-- MASTER 6-BEAT VFX DIRECTOR — HƯ THỨC: TỬ VÔ HẠN
-- ============================================================================
local function playUnlimitedPurpleVFX(ctx: SkillContext)
	if not ctx.VFXFolder or not ctx.VFXFolder.Parent then
		return
	end
	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	local isLocal = if ctx.IsLocal ~= nil then ctx.IsLocal else true
	local scaleUnit = math.max(0.45, ctx.RigScale or 1)
	local folder = Instance.new("Folder")
	folder.Name = "JJK_Gojo_UnlimitedHollowPurpleVFX"
	folder.Parent = ctx.VFXFolder

	local initPos, initFwd, _ = sampleRigOrigin(ctx)
	local initFloorY = VFXToolkit.ResolveFloorY(initPos, ctx.ResolveFloorY)

	local rawTarget = ctx.TargetPos
	if not rawTarget and ctx.EnemyPositions and ctx.EnemyPositions[1] then
		rawTarget = ctx.EnemyPositions[1]
	end
	local targetXZ: Vector3
	if rawTarget then
		local delta = Vector3.new(rawTarget.X - initPos.X, 0, rawTarget.Z - initPos.Z)
		if delta.Magnitude < 2.0 then
			targetXZ = initPos + initFwd * (24 * scaleUnit)
		elseif delta.Magnitude > 58 then
			targetXZ = initPos + delta.Unit * 58
		else
			targetXZ = Vector3.new(rawTarget.X, initPos.Y, rawTarget.Z)
		end
	else
		targetXZ = initPos + initFwd * (24 * scaleUnit)
	end
	local targetFloorY = VFXToolkit.ResolveFloorY(targetXZ, ctx.ResolveFloorY)
	local targetGround = Vector3.new(targetXZ.X, targetFloorY, targetXZ.Z)

	-- Six-Eyes Z=-1.75 aura outline highlight (strictly cleaned on exit)
	local bodyHL: Highlight? = nil
	if ctx.UnitModel and ctx.UnitModel.Parent then
		local hl = Instance.new("Highlight")
		hl.Name = "GojoUnlimitedSixEyesHL"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = BLUE_MID
		hl.FillTransparency = 0.88
		hl.OutlineColor = BLUE_MID
		hl.OutlineTransparency = 0.14
		hl.Parent = ctx.UnitModel
		bodyHL = hl
	end

	-- Beat state flags & handles
	local didTakeoff = false
	local didSpawnBlue = false
	local didSpawnRed = false
	local didCreateVenn = false
	local didEnterSilence = false
	local didPreFracture = false
	local didDetonate = false
	local didFinishCutout = false

	local blueOrb: DualLayerOrb? = nil
	local redOrb: DualLayerOrb? = nil
	local vennHost: Part? = nil
	local vennEmitter: ParticleEmitter? = nil
	local bridgeAnchorA: Part? = nil
	local bridgeAnchorB: Part? = nil
	local bridgeBeams: { Beam } = {}
	local nextBridgeBolt = 0

	-- Beat 2 Silence Singularity handles (#66 + #73B)
	local pinchBead: Part? = nil
	local pinchBlackCore: Part? = nil
	local pinchCompressEm: ParticleEmitter? = nil
	local mergePosWorld = targetGround + Vector3.new(0, 12 * scaleUnit, 0)

	-- Beat 4 Cutout Mesh Nuke handles (#66)
	local nukeStartClk = 0
	local nukeCoreShell: BasePart? = nil
	local nukeMidShell: BasePart? = nil
	local nukeOuterShell: BasePart? = nil
	local nukeDarkSkirt: BasePart? = nil
	local nukeHemiHost: Part? = nil
	local nukeHemiEm: ParticleEmitter? = nil
	local nukeRazorHost: Part? = nil
	local nukeRazorEm: ParticleEmitter? = nil
	local bokehHost: Part? = nil
	local bokehEm: ParticleEmitter? = nil

	local startClk = os.clock()
	local lastClk = startClk
	local conn: RBXScriptConnection? = nil
	local cleaned = false

	local function destroyVennAndOrbs()
		if blueOrb then
			blueOrb:Destroy()
			blueOrb = nil
		end
		if redOrb then
			redOrb:Destroy()
			redOrb = nil
		end
		if vennEmitter then
			vennEmitter.Enabled = false
		end
		if vennHost and vennHost.Parent then
			Debris:AddItem(vennHost, 0.30)
		end
		vennHost = nil
		vennEmitter = nil
		for _, bm in ipairs(bridgeBeams) do
			if bm.Parent then
				bm.Enabled = false
			end
		end
		table.clear(bridgeBeams)
		if bridgeAnchorA and bridgeAnchorA.Parent then
			bridgeAnchorA:Destroy()
		end
		if bridgeAnchorB and bridgeAnchorB.Parent then
			bridgeAnchorB:Destroy()
		end
		bridgeAnchorA = nil
		bridgeAnchorB = nil
	end

	local function teardown()
		if cleaned then
			return
		end
		cleaned = true
		if conn and conn.Connected then
			conn:Disconnect()
		end
		conn = nil
		destroyVennAndOrbs()
		if bodyHL and bodyHL.Parent then
			bodyHL:Destroy()
		end
		bodyHL = nil
		if folder.Parent then
			folder:Destroy()
		end
	end

	task.delay(UNLIMITED_PURPLE_DURATION + 2.40, teardown)

	conn = RunService.RenderStepped:Connect(function()
		if cleaned or not folder.Parent then
			teardown()
			return
		end
		local now = os.clock()
		local elapsed = now - startClk
		local dt = math.min(math.max(now - lastClk, 1 / 240), 0.05)
		lastClk = now

		local curPos, curFwd, curRight = sampleRigOrigin(ctx)

		-- Update Six-Eyes highlight hue: Cyan -> Crimson/Violet -> Fade
		if bodyHL and bodyHL.Parent then
			if elapsed >= UNLIMITED_PURPLE_DURATION then
				bodyHL:Destroy()
				bodyHL = nil
			elseif elapsed >= 1.78 then
				local fadeOut = VFXToolkit.SubProgress(elapsed, 3.15, UNLIMITED_PURPLE_DURATION)
				bodyHL.FillColor = PURPLE_MID
				bodyHL.OutlineColor = PURPLE_CORE:Lerp(PURPLE_MID, 0.4)
				bodyHL.OutlineTransparency = lerpNum(0.08, 1, fadeOut)
				bodyHL.FillTransparency = lerpNum(0.84, 1, fadeOut)
			end
		end

		-- ====================================================================
		-- BEAT 0 (0.20s): SKY ASCENT TELEGRAPH + #73B RAZOR GROUND RING
		-- ====================================================================
		if not didTakeoff and elapsed >= 0.20 then
			didTakeoff = true
			local takeOffPos = Vector3.new(curPos.X, initFloorY, curPos.Z)
			local rHost, rEm = createRazorGroundRing(folder, takeOffPos, 5.5 * scaleUnit, BLUE_MID, 180)
			task.delay(0.32, function()
				rEm.Enabled = false
				Debris:AddItem(rHost, 0.75)
			end)
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(3.5 * scaleUnit, 0.30 * scaleUnit, 3.5 * scaleUnit),
				CFrame.new(takeOffPos + Vector3.new(0, 0.18, 0)),
				BLUE_MID,
				Enum.Material.Neon,
				0.08,
				0.42,
				{
					Size = Vector3.new(18 * scaleUnit, 0.12 * scaleUnit, 18 * scaleUnit),
					Transparency = 1,
				}
			)
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_WindCone",
				Vector3.new(4.2 * scaleUnit, 4.2 * scaleUnit, 5.2 * scaleUnit),
				CFrame.lookAt(takeOffPos + Vector3.new(0, 2.0 * scaleUnit, 0), takeOffPos + Vector3.new(0, 14 * scaleUnit, 0), curFwd),
				BLUE_CORE,
				Enum.Material.Neon,
				0.18,
				0.44,
				{
					CFrame = CFrame.lookAt(takeOffPos + Vector3.new(0, 8.5 * scaleUnit, 0), takeOffPos + Vector3.new(0, 20 * scaleUnit, 0), curFwd),
					Size = Vector3.new(10.5 * scaleUnit, 10.5 * scaleUnit, 9.0 * scaleUnit),
					Transparency = 1,
				}
			)
		end

		-- ====================================================================
		-- BEAT 1 (0.68s - 1.78s): LAPSE BLUE + REVERSAL RED + OPTICAL VENN MERGE (#17)
		-- ====================================================================
		local leftOrbGoal = curPos - curRight * (3.8 * scaleUnit) + curFwd * (1.2 * scaleUnit) + Vector3.new(0, 1.2 * scaleUnit, 0)
		local rightOrbGoal = curPos + curRight * (3.8 * scaleUnit) + curFwd * (1.2 * scaleUnit) + Vector3.new(0, 1.2 * scaleUnit, 0)
		local overheadMerge = curPos + curFwd * (4.6 * scaleUnit) + Vector3.new(0, 2.4 * scaleUnit, 0)

		if elapsed >= 0.68 and not didSpawnBlue then
			didSpawnBlue = true
			blueOrb = createDualLayerOrb(folder, "LapseBlue", 2.1 * scaleUnit, BLUE_CORE, BLUE_MID, BLUE_RIM, 0.85, true)
			VFXToolkit.SpawnSakugaHitFlash(folder, leftOrbGoal, BLUE_MID, 1.15 * scaleUnit)
		end
		if elapsed >= 1.02 and not didSpawnRed then
			didSpawnRed = true
			redOrb = createDualLayerOrb(folder, "ReversalRed", 2.1 * scaleUnit, RED_CORE, RED_MID, RED_RIM, 0.58, false) -- Anti-Salmon cap
			VFXToolkit.SpawnSakugaHitFlash(folder, rightOrbGoal, RED_MID, 1.15 * scaleUnit)
		end

		if elapsed < 1.78 then
			local bPos = leftOrbGoal
			local rPos = rightOrbGoal
			if blueOrb then
				local bScale: number
				if elapsed < 1.32 then
					bScale = 0.20 + 0.85 * easeOutBack(VFXToolkit.SubProgress(elapsed, 0.68, 1.02))
				else
					local convA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.32, 1.78))
					local theta = convA * math.pi * 2.5
					local swirlR = (1 - convA) * 3.0 * scaleUnit
					bPos = leftOrbGoal:Lerp(overheadMerge, convA)
						+ curRight * (-math.cos(theta) * swirlR * 0.55)
						+ Vector3.new(0, math.sin(theta) * swirlR * 0.55, 0)
					bScale = lerpNum(1.05, 0.55, convA) -- 0.55x compression pinch!
				end
				blueOrb:Update(bPos, bScale, elapsed * 9.5)
			end
			if redOrb then
				local rScale: number
				if elapsed < 1.32 then
					rScale = 0.20 + 0.85 * easeOutBack(VFXToolkit.SubProgress(elapsed, 1.02, 1.30))
				else
					local convA = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(elapsed, 1.32, 1.78))
					local theta = convA * math.pi * 2.5
					local swirlR = (1 - convA) * 3.0 * scaleUnit
					rPos = rightOrbGoal:Lerp(overheadMerge, convA)
						+ curRight * (math.cos(theta) * swirlR * 0.55)
						+ Vector3.new(0, -math.sin(theta) * swirlR * 0.55, 0)
					rScale = lerpNum(1.05, 0.55, convA)
				end
				redOrb:Update(rPos, rScale, -elapsed * 10.5)
			end

			-- Optical Venn-Diagram Merge (#17): overlap = clamp(1 - dist / ((Ra + Rb) * 0.55), 0, 1)
			if elapsed >= 1.32 and blueOrb and redOrb then
				local dist = (bPos - rPos).Magnitude
				local sumR = (blueOrb.BaseRadius + redOrb.BaseRadius) * 2.1
				local overlap = clamp01(1 - dist / math.max(0.1, sumR * 0.55))
				local midPt = (bPos + rPos) * 0.5

				if not didCreateVenn then
					didCreateVenn = true
					local vHost = VFXToolkit.MakeSafePart(folder, "VennFusionMidpoint", Enum.PartType.Ball, Vector3.new(0.4, 0.4, 0.4), CFrame.new(midPt), PURPLE_MID, Enum.Material.SmoothPlastic, 1)
					vennHost = vHost
					local vEm = Instance.new("ParticleEmitter")
					vEm.Texture = VFXAssets.Textures.Ptc_PlasmaOrb or VFXAssets.Textures.Ptc_SoftGlowOrb
					vEm.LockedToPart = true
					vEm.Rate = 45
					vEm.Lifetime = NumberRange.new(0.16, 0.28)
					vEm.Speed = NumberRange.new(2, 6)
					vEm.SpreadAngle = Vector2.new(180, 180)
					vEm.LightEmission = 0.85
					vEm.Brightness = 6
					vEm.LightInfluence = 0
					vEm.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, PURPLE_CORE),
						ColorSequenceKeypoint.new(0.45, PURPLE_MID),
						ColorSequenceKeypoint.new(0.85, ROSE_ACCENT),
						ColorSequenceKeypoint.new(1, VOID_DARK),
					})
					vEm.Size = NumberSequence.new(0.8 * scaleUnit, 0)
					vEm.Parent = vHost
					vennEmitter = vEm

					local pA = VFXToolkit.MakeSafePart(folder, "DipoleBridgeA", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(bPos), BLUE_MID, Enum.Material.SmoothPlastic, 1)
					local pB = VFXToolkit.MakeSafePart(folder, "DipoleBridgeB", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(rPos), RED_MID, Enum.Material.SmoothPlastic, 1)
					bridgeAnchorA = pA
					bridgeAnchorB = pB
					for bIdx = 1, 2 do
						local a0 = Instance.new("Attachment")
						a0.Parent = pA
						local a1 = Instance.new("Attachment")
						a1.Parent = pB
						local bm = Instance.new("Beam")
						bm.Attachment0 = a0
						bm.Attachment1 = a1
						bm.Texture = VFXAssets.Textures.Beam_EnergySpiral
						bm.TextureMode = Enum.TextureMode.Wrap
						bm.TextureLength = 5
						bm.TextureSpeed = 7 * (if bIdx == 1 then 1 else -1)
						bm.Segments = 18
						bm.FaceCamera = true
						bm.LightEmission = 0.88
						bm.Brightness = 4.2
						bm.LightInfluence = 0
						bm.Width0 = 0.95 * scaleUnit
						bm.Width1 = 0.95 * scaleUnit
						bm.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, BLUE_MID),
							ColorSequenceKeypoint.new(0.5, PURPLE_MID),
							ColorSequenceKeypoint.new(1, RED_MID),
						})
						bm.Transparency = NumberSequence.new(0.14)
						bm.Parent = pA
						table.insert(bridgeBeams, bm)
					end
				end

				if vennHost and vennHost.Parent then
					vennHost.CFrame = CFrame.new(midPt)
				end
				if vennEmitter then
					local vSize = (0.8 + overlap * 4.4) * scaleUnit
					vennEmitter.Size = NumberSequence.new(vSize, 0)
					vennEmitter.Rate = 25 + overlap * 75
				end
				if bridgeAnchorA and bridgeAnchorB then
					bridgeAnchorA.CFrame = CFrame.new(bPos)
					bridgeAnchorB.CFrame = CFrame.new(rPos)
					local curveAmp = (1.6 + overlap * 2.2) * scaleUnit
					for idx, bm in ipairs(bridgeBeams) do
						local s = if idx == 1 then 1 else -1
						bm.CurveSize0 = s * math.sin(elapsed * 24) * curveAmp
						bm.CurveSize1 = -s * math.cos(elapsed * 24) * curveAmp
					end
				end
				if elapsed >= nextBridgeBolt then
					nextBridgeBolt = elapsed + 0.065
					VFXToolkit.SpawnLightningArcs(folder, bPos, rPos, {
						ArcCount = 1,
						Color = PURPLE_MID,
						CoreColor = PURPLE_CORE,
						Width = 0.85 * scaleUnit,
						Jitter = 1.45 * scaleUnit,
						LifeSec = 0.14,
						Segments = 7,
						IsBlackCore = true,
					})
				end
			end
			return
		end

		-- ====================================================================
		-- BEAT 2 (1.78s - 2.18s, 400ms): COMPRESSION / SILENCE VACUUM (#66 + #73B + #07)
		-- ====================================================================
		if not didEnterSilence then
			didEnterSilence = true
			destroyVennAndOrbs()
			mergePosWorld = overheadMerge

			-- Drop bright coverage to <0.3% pinpoint bead + #050208 event horizon core
			local bead = VFXToolkit.MakeSafePart(
				folder,
				"UnlimitedPinpointBead",
				Enum.PartType.Ball,
				Vector3.new(2.2 * scaleUnit, 2.2 * scaleUnit, 2.2 * scaleUnit),
				CFrame.new(mergePosWorld),
				PURPLE_CORE,
				Enum.Material.Neon,
				0.04
			)
			local blackCore = VFXToolkit.MakeSafePart(
				folder,
				"UnlimitedEventHorizonCore",
				Enum.PartType.Ball,
				Vector3.new(1.25 * scaleUnit, 1.25 * scaleUnit, 1.25 * scaleUnit),
				CFrame.new(mergePosWorld),
				VOID_DARK,
				Enum.Material.SmoothPlastic,
				0
			)
			pinchBead = bead
			pinchBlackCore = blackCore

			-- #73B Alpha-Blended Singularity Compression (Sphere+Surface collapsing P: 1 -> 0, LE=0, LI=0, B=10)
			local compEm = Instance.new("ParticleEmitter")
			compEm.Name = "SingularityPinchCompression"
			compEm.Texture = VFXAssets.Textures.Ptc_ImpactStar4 or VFXAssets.Textures.Ptc_SoftGlowOrb
			compEm.Shape = Enum.ParticleEmitterShape.Sphere
			compEm.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			compEm.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			compEm.ShapePartial = 1.0
			compEm.LockedToPart = true
			compEm.Speed = NumberRange.new(16 * scaleUnit, 28 * scaleUnit)
			compEm.Drag = 4.0
			compEm.Lifetime = NumberRange.new(0.22, 0.34)
			compEm.Rate = 180
			compEm.LightEmission = 0
			compEm.LightInfluence = 0
			compEm.Brightness = 10 -- Unlit-HDR alpha glow: zero flashbang!
			compEm.Color = ColorSequence.new(PURPLE_CORE, PURPLE_MID)
			compEm.Size = NumberSequence.new(0.75 * scaleUnit, 0)
			compEm.Parent = bead
			pinchCompressEm = compEm

			-- #07 Camera Anticipation Pull-In (narrow FOV by -8 deg before detonation!)
			driveCameraFovRubberBand(mergePosWorld, isLocal, -8, 0.34, nil)
		end

		if elapsed < 2.18 then
			local silU = VFXToolkit.SubProgress(elapsed, 1.78, 2.18)
			local targetAimPos = targetGround + Vector3.new(0, 4.2 * scaleUnit, 0)
			-- Glide silently toward detonation focal point while compressing to razor pinpoint
			local curPinchPos = mergePosWorld:Lerp(targetAimPos, easeOutCubic(VFXToolkit.SubProgress(elapsed, 1.92, 2.18)))
			local beadDia = lerpNum(2.2, 0.85, silU) * scaleUnit
			local darkDia = lerpNum(1.25, 1.65, silU) * scaleUnit
			if pinchBead and pinchBead.Parent then
				pinchBead.Size = Vector3.new(beadDia, beadDia, beadDia)
				pinchBead.CFrame = CFrame.new(curPinchPos)
			end
			if pinchBlackCore and pinchBlackCore.Parent then
				pinchBlackCore.Size = Vector3.new(darkDia, darkDia, darkDia)
				pinchBlackCore.CFrame = CFrame.new(curPinchPos)
			end
			if pinchCompressEm then
				pinchCompressEm.ShapePartial = math.max(0.05, 1.0 - silU * 0.95)
			end

			-- #04 4B: 200ms Pre-Detonation Seismic Telegraph on targetGround (at 1.98s)
			if not didPreFracture and elapsed >= 1.98 then
				didPreFracture = true
				VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_ShockRing",
					Vector3.new(16 * scaleUnit, 0.24 * scaleUnit, 16 * scaleUnit),
					CFrame.new(targetGround + Vector3.new(0, 0.12, 0)),
					PURPLE_MID,
					Enum.Material.Neon,
					0.18,
					0.20,
					{
						Size = Vector3.new(4 * scaleUnit, 0.14 * scaleUnit, 4 * scaleUnit),
						Transparency = 0.04,
					}
				)
			end
			return
		end

		-- ====================================================================
		-- BEAT 3 & 4 (2.18s+): 14-FRAME 1-BIT IMPACT STROBE + 4-SHELL CUTOUT NUKE
		-- ====================================================================
		if not didDetonate then
			didDetonate = true
			nukeStartClk = now
			if pinchCompressEm then
				pinchCompressEm.Enabled = false
			end
			if pinchBead and pinchBead.Parent then
				pinchBead:Destroy()
			end
			if pinchBlackCore and pinchBlackCore.Parent then
				pinchBlackCore:Destroy()
			end
			pinchBead = nil
			pinchBlackCore = nil

			local maxR = 26 * scaleUnit

			-- Client-only 14-Frame Live-3D 1-Bit Strobe (#47) + Mid-Flash Concealed Dual-Ring Crater (#61)
			playFourteenFrameImpactStrobe(targetGround, isLocal, function()
				if not folder.Parent then
					return
				end
				spawnDualRingBasaltCrater(folder, targetGround, scaleUnit, 1.85)
			end)

			-- Camera FOV Rubber-Band Explosion Kick (62 -> 92 -> 70) + Impact Shake
			driveCameraFovRubberBand(targetGround, isLocal, 22, 0.08, 0.58)
			VFXToolkit.CameraJuice({
				Tier = "Impact",
				Epicenter = targetGround,
				Intensity = 1.45,
				Duration = 0.44,
				FovPunch = 0, -- Handled cleanly by explicit FOV rubber-band above
				HitstopSec = 0.045,
				IsLocal = isLocal,
			})

			-- #66: 4 Concentric Counter-Rotating Cutout Shells + Matte Dark Crater Skirt
			nukeCoreShell = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_HalfDome",
				Vector3.new(8 * scaleUnit, 4 * scaleUnit, 8 * scaleUnit),
				CFrame.new(targetGround + Vector3.new(0, 2 * scaleUnit, 0)),
				PURPLE_CORE,
				Enum.Material.Neon,
				0.04
			)
			nukeMidShell = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_HalfDome",
				Vector3.new(8.4 * scaleUnit, 4.2 * scaleUnit, 8.4 * scaleUnit),
				CFrame.new(targetGround + Vector3.new(0, 2.1 * scaleUnit, 0)),
				PURPLE_MID,
				Enum.Material.Neon,
				0.10
			)
			nukeOuterShell = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_HalfDome",
				Vector3.new(8.8 * scaleUnit, 4.4 * scaleUnit, 8.8 * scaleUnit),
				CFrame.new(targetGround + Vector3.new(0, 2.2 * scaleUnit, 0)),
				PURPLE_INDIGO,
				Enum.Material.Neon,
				0.18
			)
			nukeDarkSkirt = VFXToolkit.MakeSafePart(
				folder,
				"UnlimitedDarkCraterSkirt",
				Enum.PartType.Cylinder,
				Vector3.new(2.2 * scaleUnit, 10 * scaleUnit, 10 * scaleUnit),
				CFrame.new(targetGround + Vector3.new(0, 1.1 * scaleUnit, 0)) * CFrame.Angles(0, 0, math.pi * 0.5),
				VOID_DARK,
				Enum.Material.SmoothPlastic,
				0.06
			)

			-- #73B Ground-Flush Hemisphere Barrier (0% underground waste) + Razor Ground Ring
			nukeHemiHost, nukeHemiEm = createGroundHemisphereField(folder, targetGround, maxR * 0.92, maxR * 0.62, PURPLE_MID)
			nukeRazorHost, nukeRazorEm = createRazorGroundRing(folder, targetGround, maxR * 1.18, ROSE_ACCENT, 260)

			-- Multi-Ring Shockwave Stack (3 staggered 60ms rings: Violet -> White -> Ink-Black Bloom-Divider)
			local ringSpecs = {
				{ Delay = 0.00, Col = PURPLE_MID, EndMult = 2.65, Mat = Enum.Material.Neon },
				{ Delay = 0.06, Col = PURPLE_CORE, EndMult = 2.25, Mat = Enum.Material.Neon },
				{ Delay = 0.12, Col = VOID_DARK, EndMult = 2.95, Mat = Enum.Material.SmoothPlastic },
			}
			for _, rs in ipairs(ringSpecs) do
				task.delay(rs.Delay, function()
					if not folder.Parent then
						return
					end
					VFXToolkit.SpawnVFXMesh(
						folder,
						"Mesh_ShockRing",
						Vector3.new(maxR * 0.35, 0.55 * scaleUnit, maxR * 0.35),
						CFrame.new(targetGround + Vector3.new(0, 0.35 * scaleUnit, 0)),
						rs.Col,
						rs.Mat,
						0.06,
						0.52,
						{
							Size = Vector3.new(maxR * rs.EndMult, 0.18 * scaleUnit, maxR * rs.EndMult),
							CFrame = CFrame.new(targetGround + Vector3.new(0, 0.35 * scaleUnit, 0)) * CFrame.Angles(0, math.rad(65), 0),
							Transparency = 1,
						}
					)
				end)
			end

			-- #13 B10 / #15 Architectural 4-pt Cross-Flare (RotSpeed = 0, Squash ±3.0) + Sakuga Impact Burst
			VFXToolkit.SpawnSakugaImpactBurst(folder, targetGround, maxR * 0.72, PURPLE_MID, VOID_DARK)
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 5.5 * scaleUnit, 0), PURPLE_MID, 2.8 * scaleUnit)

			-- 8 Radial Tapered 3D Void-Haki Lightning Bolts
			for bIdx = 1, 8 do
				local ang = ((bIdx - 1) / 8) * math.pi * 2 + (math.random() - 0.5) * 0.25
				local reach = maxR * (1.25 + math.random() * 0.55)
				local bStart = targetGround + Vector3.new(math.cos(ang) * 2.5 * scaleUnit, 2.5 * scaleUnit, math.sin(ang) * 2.5 * scaleUnit)
				local bEnd = targetGround + Vector3.new(math.cos(ang) * reach, (1.5 + math.random() * 14) * scaleUnit, math.sin(ang) * reach)
				VFXToolkit.SpawnLightningArcs(folder, bStart, bEnd, {
					ArcCount = 1,
					Color = if bIdx % 3 == 0 then ROSE_ACCENT elseif bIdx % 2 == 0 then PURPLE_MID else PURPLE_INDIGO,
					CoreColor = PURPLE_CORE,
					Width = 1.65 * scaleUnit,
					Jitter = 3.8 * scaleUnit,
					LifeSec = 0.42,
					Segments = 8,
					IsBlackCore = true,
				})
			end

			-- #17 Trail-Anchored Monolithic Basalt Debris raining across sky
			launchTrailAnchoredMonoliths(folder, targetGround, scaleUnit, 10)

			-- Tier 4 Atmospheric Tail: High-Drag (5.5) Violet/Rose Bokeh Embers + LE=0 Anti-Whiteout Ink Shards
			local bHost = VFXToolkit.MakeSafePart(
				folder,
				"UnlimitedVoidAftermathBokeh",
				Enum.PartType.Block,
				Vector3.new(maxR * 1.8, 4 * scaleUnit, maxR * 1.8),
				CFrame.new(targetGround + Vector3.new(0, 3.0 * scaleUnit, 0)),
				PURPLE_MID,
				Enum.Material.SmoothPlastic,
				1
			)
			bokehHost = bHost
			local bEm = Instance.new("ParticleEmitter")
			bEm.Texture = VFXAssets.Textures.Ptc_SparkleStar or VFXAssets.Textures.Ptc_SoftGlowOrb
			bEm.Shape = Enum.ParticleEmitterShape.Disc
			bEm.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			bEm.EmissionDirection = Enum.NormalId.Top
			bEm.Speed = NumberRange.new(12 * scaleUnit, 28 * scaleUnit)
			bEm.Drag = 5.5 -- Anime air-brake bokeh suspension
			bEm.Acceleration = Vector3.new(0, 4.5 * scaleUnit, 0)
			bEm.Lifetime = NumberRange.new(1.35, 2.25)
			bEm.Rate = 55
			bEm.LightEmission = 0
			bEm.LightInfluence = 0
			bEm.Brightness = 10
			bEm.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, PURPLE_CORE),
				ColorSequenceKeypoint.new(0.45, PURPLE_MID),
				ColorSequenceKeypoint.new(1, ROSE_ACCENT),
			})
			bEm.Size = NumberSequence.new(0.95 * scaleUnit, 0)
			bEm.Parent = bHost
			bokehEm = bEm

			-- LE=0 Void-Inversion Ink Shards outliving the bright glow (+0.9s)
			local inkShardEm = Instance.new("ParticleEmitter")
			inkShardEm.Texture = VFXAssets.Textures.Ptc_SparkStreak
			inkShardEm.Shape = Enum.ParticleEmitterShape.Sphere
			inkShardEm.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			inkShardEm.ShapePartial = 0.5
			inkShardEm.EmissionDirection = Enum.NormalId.Top
			inkShardEm.Speed = NumberRange.new(22 * scaleUnit, 48 * scaleUnit)
			inkShardEm.Drag = 4.2
			inkShardEm.ZOffset = 1.2 -- Slices cleanly across bloom!
			inkShardEm.LightEmission = 0
			inkShardEm.LightInfluence = 0
			inkShardEm.Brightness = 1
			inkShardEm.Color = ColorSequence.new(VOID_DARK)
			inkShardEm.Size = NumberSequence.new(1.65 * scaleUnit, 0.25 * scaleUnit)
			inkShardEm.Lifetime = NumberRange.new(0.95, 1.65)
			inkShardEm.Rate = 0
			inkShardEm.Parent = bHost
			inkShardEm:Emit(32)
		end

		-- Drive 4-Shell Counter-Rotating Cutout Expansion + 4-Tier Staggered Peel-Back (#66)
		if didDetonate and not didFinishCutout then
			local nukeElapsed = now - nukeStartClk
			local expandDur = 1.28
			local a = clamp01(nukeElapsed / expandDur)
			local eased = 1 - (1 - a) ^ 2 -- Quad.Out
			local maxR = 26 * scaleUnit
			local r = (4 * scaleUnit) + (maxR - 4 * scaleUnit) * eased

			-- Tier 1 fades core early (0.35 -> 0.72), Tier 2 fades outer shells (0.58 -> 1.0), Dark skirt lingers longest!
			local coreFade = VFXToolkit.SubProgress(a, 0.35, 0.72)
			local shellFade = VFXToolkit.SubProgress(a, 0.58, 1.0)
			local skirtFade = VFXToolkit.SubProgress(a, 0.72, 1.0)

			if nukeCoreShell and nukeCoreShell.Parent then
				nukeCoreShell.Size = Vector3.new(2 * r, r, 2 * r)
				nukeCoreShell.CFrame = CFrame.new(targetGround + Vector3.new(0, r * 0.5, 0))
				nukeCoreShell.Transparency = lerpNum(0.04, 1, coreFade)
			end
			if nukeMidShell and nukeMidShell.Parent then
				nukeMidShell.Size = Vector3.new(2.08 * r, 1.04 * r, 2.08 * r)
				nukeMidShell.CFrame = CFrame.new(targetGround + Vector3.new(0, r * 0.52, 0)) * CFrame.Angles(0, math.rad(nukeElapsed * 38), 0)
				nukeMidShell.Transparency = lerpNum(0.10, 1, shellFade)
			end
			if nukeOuterShell and nukeOuterShell.Parent then
				nukeOuterShell.Size = Vector3.new(2.16 * r, 1.08 * r, 2.16 * r)
				nukeOuterShell.CFrame = CFrame.new(targetGround + Vector3.new(0, r * 0.54, 0)) * CFrame.Angles(0, math.rad(-nukeElapsed * 26), 0)
				nukeOuterShell.Transparency = lerpNum(0.18, 1, shellFade)
			end
			if nukeDarkSkirt and nukeDarkSkirt.Parent then
				local skH = 0.28 * r
				nukeDarkSkirt.Size = Vector3.new(skH, 2.28 * r, 2.28 * r)
				nukeDarkSkirt.CFrame = CFrame.new(targetGround + Vector3.new(0, skH * 0.5, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
				nukeDarkSkirt.Transparency = lerpNum(0.06, 1, skirtFade ^ 1.3)
			end

			if a >= 0.72 then
				if nukeHemiEm then nukeHemiEm.Enabled = false end
				if nukeRazorEm then nukeRazorEm.Enabled = false end
			end
			if a >= 1 then
				didFinishCutout = true
				if nukeCoreShell and nukeCoreShell.Parent then nukeCoreShell:Destroy() end
				if nukeMidShell and nukeMidShell.Parent then nukeMidShell:Destroy() end
				if nukeOuterShell and nukeOuterShell.Parent then nukeOuterShell:Destroy() end
				if nukeDarkSkirt and nukeDarkSkirt.Parent then nukeDarkSkirt:Destroy() end
				if nukeHemiHost and nukeHemiHost.Parent then Debris:AddItem(nukeHemiHost, 0.9) end
				if nukeRazorHost and nukeRazorHost.Parent then Debris:AddItem(nukeRazorHost, 0.8) end
				task.delay(0.85, function()
					if bokehEm then bokehEm.Enabled = false end
					if bokehHost and bokehHost.Parent then Debris:AddItem(bokehHost, 2.2) end
				end)
			end
		end
	end)
end

local JJK_Gojo_UnlimitedPurple: SkillModuleSpec = {
	UnitId = "JJK_Gojo_Evo",
	Duration = UNLIMITED_PURPLE_DURATION,
	ComputePose = computeUnlimitedPurplePose,
	PlayVFX = playUnlimitedPurpleVFX,
}

return JJK_Gojo_UnlimitedPurple
