--!strict
-- Roster26Skills: Dedicated AAA Multi-Beat Anime VFX Library for ALL 26 Live Season 1 Units.
-- Strictly enforces 3-Tier Luminance Hierarchy (Hot Core -> Saturated Mid -> LE=0 Dark Ink Contrast),
-- >= 3 distinct animation beats (Windup -> Peak Impact + Impact Frame/Camera Shake -> Staggered Aftermath),
-- Open Cloud VFXMeshes safe lookup with procedural native fallback, and deterministic Debris + task.delay cleanup.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets: any = nil
pcall(function()
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local mod = if sharedFolder then sharedFolder:FindFirstChild("VFXAssets") else nil
	if mod and mod:IsA("ModuleScript") then
		VFXAssets = require(mod)
	end
end)

export type SkillPayload = {
	Origin: Vector3,
	Target: Vector3,
	FacingDir: Vector3?,
	SkillName: string?,
	Color: Color3?,
	AccentColor: Color3?,
	IsOnePunch: boolean?,
}

type SkillHandler = (folder: Folder, origin: Vector3, target: Vector3, dir: Vector3, groundY: number, payload: SkillPayload) -> ()

local Roster26Skills = {}

-- ============================================================================
-- 1. CORE AAA PRIMITIVES, SAFE MESH/TEXTURE LOOKUP, IMPACT FRAMES & CAMERA SHAKE
-- ============================================================================
local INK_BLACK = Color3.fromRGB(12, 10, 18)
local PURE_WHITE = Color3.fromRGB(255, 255, 255)

local function mkPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function tryCloneMesh(
	meshName: string,
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): MeshPart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local meshes = if assets then assets:FindFirstChild("VFXMeshes") else nil
	local tmpl = if meshes then meshes:FindFirstChild(meshName) else nil
	if not (tmpl and tmpl:IsA("MeshPart")) then
		return nil
	end
	local clone = tmpl:Clone()
	clone.Name = meshName
	clone.Size = size
	clone.CFrame = cf
	clone.Color = color
	clone.Material = material
	clone.Transparency = transparency or 0
	clone.Anchored = true
	clone.CanCollide = false
	clone.CanQuery = false
	clone.CanTouch = false
	clone.CastShadow = false
	clone.Massless = true
	clone.Parent = parent
	return clone
end

local function getSafeTexture(key: string): string?
	if type(VFXAssets) ~= "table" then
		return nil
	end
	local ok, val = pcall(function()
		if type(VFXAssets.Textures) == "table" and type(VFXAssets.Textures[key]) == "string" and VFXAssets.Textures[key] ~= "" then
			return VFXAssets.Textures[key]
		end
		if type(VFXAssets.Flipbooks) == "table" and type(VFXAssets.Flipbooks[key]) == "string" and VFXAssets.Flipbooks[key] ~= "" then
			return VFXAssets.Flipbooks[key]
		end
		return nil
	end)
	if ok and type(val) == "string" and val ~= "" then
		return val
	end
	return nil
end

local function resolveGroundY(pos: Vector3): number
	local floorY = math.max(0.55, pos.Y - 2.35)
	if pos.Y > 0.2 and pos.Y < 8.0 then
		return 0.56
	end
	return floorY
end

local function horizontalDir(origin: Vector3, target: Vector3, fallback: Vector3?): Vector3
	local flat = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	if flat.Magnitude > 0.05 then
		return flat.Unit
	end
	if fallback then
		local ff = Vector3.new(fallback.X, 0, fallback.Z)
		if ff.Magnitude > 0.05 then
			return ff.Unit
		end
	end
	return Vector3.new(1, 0, 0)
end

local function createSkillFolder(tag: string, lifetimeSec: number): Folder
	local f = Instance.new("Folder")
	f.Name = "AAA_Skill_" .. tag
	f.Parent = Workspace
	Debris:AddItem(f, lifetimeSec)
	task.delay(lifetimeSec, function()
		if f and f.Parent then
			f:Destroy()
		end
	end)
	return f
end

-- Guarded Single-Slot Client Impact Frame Router (ZERO leaked ColorCorrectionEffects!)
local activeImpactCC: ColorCorrectionEffect? = nil
local impactToken = 0

type ImpactFrameStep = {
	Duration: number,
	Brightness: number,
	Contrast: number,
	Saturation: number,
	TintColor: Color3,
}

local function playImpactFrames(steps: { ImpactFrameStep })
	impactToken += 1
	local myToken = impactToken
	if activeImpactCC and activeImpactCC.Parent then
		activeImpactCC:Destroy()
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AAA_SkillImpactFrame"
	cc.Parent = Lighting
	activeImpactCC = cc

	local totalDur = 0
	for _, st in ipairs(steps) do
		totalDur += st.Duration
	end
	Debris:AddItem(cc, totalDur + 0.08)

	task.spawn(function()
		for _, st in ipairs(steps) do
			if impactToken ~= myToken or not cc.Parent then
				return
			end
			cc.Brightness = st.Brightness
			cc.Contrast = st.Contrast
			cc.Saturation = st.Saturation
			cc.TintColor = st.TintColor
			task.wait(st.Duration)
		end
		if cc and cc.Parent then
			cc:Destroy()
		end
		if activeImpactCC == cc then
			activeImpactCC = nil
		end
	end)
end

-- Lightweight Non-Destructive Camera Micro-Shake + Subtle FOV Punch
local shakeConn: RBXScriptConnection? = nil
local shakeEndT = 0
local shakeIntensity = 0
local shakeFovKick = 0
local shakeBaseFov: number? = nil

local function triggerCameraShake(intensity: number, duration: number, fovKick: number?)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	shakeIntensity = math.max(shakeIntensity, intensity)
	shakeEndT = math.max(shakeEndT, now + duration)
	if fovKick and fovKick ~= 0 then
		if shakeBaseFov == nil then
			shakeBaseFov = cam.FieldOfView
		end
		shakeFovKick = fovKick
	end
	if shakeConn then
		return
	end
	shakeConn = RunService.RenderStepped:Connect(function()
		local c = Workspace.CurrentCamera
		local t = os.clock()
		if not c or t >= shakeEndT then
			if c and shakeBaseFov ~= nil then
				c.FieldOfView = shakeBaseFov
			end
			shakeBaseFov = nil
			shakeIntensity = 0
			shakeFovKick = 0
			if shakeConn then
				shakeConn:Disconnect()
				shakeConn = nil
			end
			return
		end
		local rem = math.clamp((shakeEndT - t) / math.max(0.05, duration), 0, 1)
		local amp = shakeIntensity * rem * rem
		local rx = (math.random() * 2 - 1) * amp
		local ry = (math.random() * 2 - 1) * amp
		c.CFrame = c.CFrame * CFrame.new(rx, ry, 0)
		if shakeBaseFov ~= nil then
			c.FieldOfView = shakeBaseFov + shakeFovKick * rem
		end
	end)
end

-- ============================================================================
-- 2. REUSABLE 3-TIER AAA VFX COMPOSITE BUILDERS
-- ============================================================================
local function emitParticles(
	parent: Instance,
	colorSeq: ColorSequence,
	sizeSeq: NumberSequence,
	speedRange: NumberRange,
	lifeRange: NumberRange,
	count: number,
	lightEmission: number,
	orientation: Enum.ParticleOrientation?,
	spreadAngle: Vector2?,
	drag: number?,
	accel: Vector3?,
	texKey: string?
)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = colorSeq
	pe.Size = sizeSeq
	pe.Speed = speedRange
	pe.Lifetime = lifeRange
	pe.Rate = 0
	pe.LightEmission = math.clamp(lightEmission, 0, 1)
	pe.LightInfluence = if lightEmission <= 0.05 then 0.25 else 0
	pe.SpreadAngle = spreadAngle or Vector2.new(180, 180)
	pe.Drag = drag or 2.5
	pe.Acceleration = accel or Vector3.zero
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	if orientation then
		pe.Orientation = orientation
	end
	if texKey then
		local tex = getSafeTexture(texKey)
		if tex then
			pe.Texture = tex
		end
	end
	pe.Parent = parent
	pe:Emit(count)
end

-- 3-Tier Luminance Orb (Hot White Core -> Saturated Neon Mid -> LE=0 Dark Ink Corona)
local function spawn3TierOrb(
	folder: Folder,
	cf: CFrame,
	startR: number,
	endR: number,
	cCore: Color3,
	cMid: Color3,
	cInk: Color3,
	dur: number,
	easingDir: Enum.EasingDirection?
)
	local dir = easingDir or Enum.EasingDirection.Out
	local core = mkPart(folder, "OrbCore", Vector3.one * (startR * 0.52), cf, cCore, Enum.Material.Neon, 0.02, Enum.PartType.Ball)
	local mid = mkPart(folder, "OrbMid", Vector3.one * startR, cf, cMid, Enum.Material.Neon, 0.24, Enum.PartType.Ball)
	local ink = mkPart(folder, "OrbInk", Vector3.one * (startR * 1.18), cf, cInk, Enum.Material.SmoothPlastic, 0.42, Enum.PartType.Ball)

	TweenService:Create(core, TweenInfo.new(dur * 0.72, Enum.EasingStyle.Exponential, dir), {
		Size = Vector3.one * (endR * 0.45),
		Transparency = 1,
	}):Play()
	TweenService:Create(mid, TweenInfo.new(dur, Enum.EasingStyle.Exponential, dir), {
		Size = Vector3.one * endR,
		Transparency = 1,
	}):Play()
	TweenService:Create(ink, TweenInfo.new(dur * 1.08, Enum.EasingStyle.Exponential, dir), {
		Size = Vector3.one * (endR * 1.15),
		Transparency = 1,
	}):Play()
end

-- Expanding Hollow Ring (uses Open Cloud Mesh if present, else crisp 3D segmented hollow hoop + ink rim!)
local function spawnHollowRing(
	folder: Folder,
	cf: CFrame,
	startR: number,
	endR: number,
	thickness: number,
	cMain: Color3,
	cInk: Color3,
	dur: number,
	meshName: string?
)
	if meshName then
		local mesh = tryCloneMesh(meshName, folder, Vector3.new(startR * 2, thickness, startR * 2), cf, cMain, Enum.Material.Neon, 0.08)
		if mesh then
			local inkMesh = tryCloneMesh(meshName, folder, Vector3.new(startR * 2.12, thickness * 0.75, startR * 2.12), cf, cInk, Enum.Material.SmoothPlastic, 0.35)
			TweenService:Create(mesh, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Size = Vector3.new(endR * 2, thickness * 0.35, endR * 2),
				CFrame = cf * CFrame.Angles(0, math.rad(110), 0),
				Transparency = 1,
			}):Play()
			if inkMesh then
				TweenService:Create(inkMesh, TweenInfo.new(dur * 1.08, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Size = Vector3.new(endR * 2.14, thickness * 0.25, endR * 2.14),
					CFrame = cf * CFrame.Angles(0, math.rad(-90), 0),
					Transparency = 1,
				}):Play()
			end
			return
		end
	end

	-- Procedural Hollow Segmented 3D Ring (ZERO solid flat cylinder discs!)
	local segCount = 14
	local segs: { Part } = {}
	local inks: { Part } = {}
	for i = 1, segCount do
		segs[i] = mkPart(folder, "RingSeg", Vector3.new(0.5, thickness, thickness * 0.75), cf, cMain, Enum.Material.Neon, 0.08)
		inks[i] = mkPart(folder, "RingInk", Vector3.new(0.5, thickness * 0.65, thickness * 1.15), cf, cInk, Enum.Material.SmoothPlastic, 0.32)
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - startT) / math.max(0.05, dur), 0, 1)
		local ease = 1 - math.pow(2, -8 * a)
		local r = startR + (endR - startR) * ease
		local chord = (2 * math.pi * r / segCount) + 0.16
		local th = thickness * (1 - a * 0.62)
		local spin = a * 1.25
		local tr = 0.08 + a * a * 0.92
		local inkTr = 0.30 + a * 0.70

		for i = 1, segCount do
			local ang = (i / segCount) * math.pi * 2 + spin
			local localCF = CFrame.new(math.cos(ang) * r, 0, math.sin(ang) * r) * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
			local s = segs[i]
			if s.Parent then
				s.Size = Vector3.new(chord, th, th * 0.75)
				s.CFrame = cf * localCF
				s.Transparency = tr
			end
			local k = inks[i]
			if k.Parent then
				k.Size = Vector3.new(chord * 1.04, th * 0.6, th * 1.25)
				k.CFrame = cf * (CFrame.new(math.cos(ang) * (r + 0.22), 0, math.sin(ang) * (r + 0.22)) * CFrame.Angles(0, -ang + math.pi * 0.5, 0))
				k.Transparency = inkTr
			end
		end
		if a >= 1 then
			conn:Disconnect()
			for i = 1, segCount do
				if segs[i].Parent then segs[i]:Destroy() end
				if inks[i].Parent then inks[i]:Destroy() end
			end
		end
	end)
end

-- 3-Tier HDR Anime Beam (Hot Core + Saturated Mid + LE=0 Dark Contrast Outer + Optional Sliding Coaxial Rings)
local function spawnBeam3Tier(
	folder: Folder,
	startPos: Vector3,
	endPos: Vector3,
	coreW: number,
	midW: number,
	cCore: Color3,
	cMid: Color3,
	cDark: Color3,
	dur: number,
	ringCount: number?
)
	local delta = endPos - startPos
	local len = math.max(1.0, delta.Magnitude)
	local midCF = CFrame.lookAt(startPos + delta * 0.5, endPos) * CFrame.Angles(0, math.rad(90), 0)

	-- Tier 1 Core Cylinder
	local core = mkPart(folder, "BeamCore", Vector3.new(len, coreW, coreW), midCF, cCore, Enum.Material.Neon, 0.02, Enum.PartType.Cylinder)
	-- Tier 2 Mid Cylinder
	local mid = mkPart(folder, "BeamMid", Vector3.new(len, midW, midW), midCF, cMid, Enum.Material.Neon, 0.34, Enum.PartType.Cylinder)
	-- Tier 3 Dark Ink Envelope Beam (LE=0 contrast silhouette!)
	local a0Part = mkPart(folder, "BeamA0", Vector3.one * 0.2, CFrame.new(startPos), cDark, Enum.Material.SmoothPlastic, 1)
	local a1Part = mkPart(folder, "BeamA1", Vector3.one * 0.2, CFrame.new(endPos), cDark, Enum.Material.SmoothPlastic, 1)
	local att0 = Instance.new("Attachment"); att0.Parent = a0Part
	local att1 = Instance.new("Attachment"); att1.Parent = a1Part

	local inkBeam = Instance.new("Beam")
	inkBeam.Attachment0 = att0
	inkBeam.Attachment1 = att1
	inkBeam.Color = ColorSequence.new(cDark)
	inkBeam.Width0 = midW * 1.45
	inkBeam.Width1 = midW * 1.65
	inkBeam.FaceCamera = true
	inkBeam.LightEmission = 0
	inkBeam.LightInfluence = 0
	inkBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 0.7),
	})
	inkBeam.Parent = a0Part

	-- Snap-in punch then decay
	local holdT = dur * 0.48
	local fadeT = dur * 0.52
	task.delay(holdT, function()
		if core.Parent then
			TweenService:Create(core, TweenInfo.new(fadeT, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Size = Vector3.new(len, 0.05, 0.05),
				Transparency = 1,
			}):Play()
		end
		if mid.Parent then
			TweenService:Create(mid, TweenInfo.new(fadeT, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Size = Vector3.new(len, midW * 1.35, midW * 1.35),
				Transparency = 1,
			}):Play()
		end
		if inkBeam.Parent then
			inkBeam.Enabled = false
		end
	end)

	-- Optional sliding coaxial energy rings along shaft
	local rCount = ringCount or 0
	for i = 1, rCount do
		task.delay((i - 1) * (dur * 0.14), function()
			if not folder.Parent then return end
			local ringCFStart = CFrame.lookAt(startPos + delta.Unit * 1.2, endPos) * CFrame.Angles(math.rad(90), 0, 0)
			local ringCFEnd = CFrame.lookAt(endPos, endPos + delta.Unit) * CFrame.Angles(math.rad(90), 0, 0)
			local ring = tryCloneMesh("AAA_MachRing", folder, Vector3.new(midW * 1.8, 0.55, midW * 1.8), ringCFStart, cCore:Lerp(cMid, 0.5), Enum.Material.Neon, 0.1)
			if ring then
				TweenService:Create(ring, TweenInfo.new(dur * 0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					CFrame = ringCFEnd * CFrame.Angles(0, math.rad(160), 0),
					Size = Vector3.new(midW * 3.1, 0.3, midW * 3.1),
					Transparency = 1,
				}):Play()
			else
				spawnHollowRing(folder, ringCFStart, midW * 0.75, midW * 1.9, 0.45, cMid, cDark, dur * 0.48, nil)
			end
		end)
	end
end

-- Curved 3D Slash Crescent (uses AAA_SlashCrescent if available, else procedural 7-segment tapered 3-tier arc!)
local function spawnSlashArc(
	folder: Folder,
	cf: CFrame,
	radius: number,
	thickness: number,
	cCore: Color3,
	cMid: Color3,
	cInk: Color3,
	dur: number,
	travelOffset: Vector3?
)
	local move = travelOffset or Vector3.zero
	local mesh = tryCloneMesh("AAA_SlashCrescent", folder, Vector3.new(radius * 2, thickness, radius * 1.2), cf, cMid, Enum.Material.Neon, 0.05)
	if mesh then
		local coreMesh = tryCloneMesh("AAA_SlashCrescent", folder, Vector3.new(radius * 1.82, thickness * 0.5, radius * 1.0), cf, cCore, Enum.Material.Neon, 0.0)
		local inkMesh = tryCloneMesh("AAA_SlashCrescent", folder, Vector3.new(radius * 2.15, thickness * 1.1, radius * 1.32), cf * CFrame.new(0, -0.08, 0.25), cInk, Enum.Material.SmoothPlastic, 0.28)
		local endCF = (cf + move) * CFrame.Angles(0, math.rad(72), 0)
		TweenService:Create(mesh, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			CFrame = endCF,
			Size = Vector3.new(radius * 2.6, thickness * 0.35, radius * 1.45),
			Transparency = 1,
		}):Play()
		if coreMesh then
			TweenService:Create(coreMesh, TweenInfo.new(dur * 0.8, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				CFrame = endCF,
				Size = Vector3.new(radius * 2.3, thickness * 0.18, radius * 1.2),
				Transparency = 1,
			}):Play()
		end
		if inkMesh then
			TweenService:Create(inkMesh, TweenInfo.new(dur * 1.08, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				CFrame = endCF * CFrame.new(0, -0.06, 0.35),
				Size = Vector3.new(radius * 2.75, thickness * 0.45, radius * 1.55),
				Transparency = 1,
			}):Play()
		end
		return
	end

	-- Procedural Tapered 3-Tier Curved Crescent Blade (7 segments across 140 deg)
	local segs = 7
	local arcDeg = 140
	for i = 1, segs do
		local t0 = (i - 1) / segs
		local t1 = i / segs
		local tm = (t0 + t1) * 0.5
		local taper = math.sin(tm * math.pi)
		local ang = math.rad(-arcDeg * 0.5 + tm * arcDeg)
		local localPos = Vector3.new(math.sin(ang) * radius, 0, -math.cos(ang) * radius)
		local segLen = (math.rad(arcDeg / segs) * radius) * 1.15
		local segCF = cf * CFrame.new(localPos) * CFrame.Angles(0, -ang, 0)
		local endSegCF = (cf + move) * CFrame.Angles(0, math.rad(48), 0) * CFrame.new(localPos * 1.28) * CFrame.Angles(0, -ang, 0)

		local coreW = math.max(0.12, thickness * 0.42 * taper)
		local midW = math.max(0.24, thickness * 1.15 * taper)
		local inkW = math.max(0.32, thickness * 1.65 * taper)

		local pCore = mkPart(folder, "SlashCore", Vector3.new(segLen, coreW, coreW * 1.4), segCF, cCore, Enum.Material.Neon, 0.02)
		local pMid = mkPart(folder, "SlashMid", Vector3.new(segLen * 1.05, midW * 0.6, midW * 1.8), segCF * CFrame.new(0, 0, 0.22), cMid, Enum.Material.Neon, 0.22)
		local pInk = mkPart(folder, "SlashInk", Vector3.new(segLen * 1.08, inkW * 0.45, inkW * 2.1), segCF * CFrame.new(0, -0.05, 0.52), cInk, Enum.Material.SmoothPlastic, 0.30)

		TweenService:Create(pCore, TweenInfo.new(dur * 0.82, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = endSegCF, Transparency = 1 }):Play()
		TweenService:Create(pMid, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = endSegCF * CFrame.new(0, 0, 0.35), Transparency = 1 }):Play()
		TweenService:Create(pInk, TweenInfo.new(dur * 1.08, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = endSegCF * CFrame.new(0, -0.05, 0.72), Transparency = 1 }):Play()
	end
end

-- Multi-Segment Jagged Forked Lightning Bolt (3-Tier Core + Glow + Dark Contrast)
local function spawnJaggedLightning(
	folder: Folder,
	fromPos: Vector3,
	toPos: Vector3,
	segments: number,
	jitter: number,
	width: number,
	cCore: Color3,
	cMid: Color3,
	cInk: Color3,
	dur: number
)
	local pts: { Vector3 } = {}
	pts[1] = fromPos
	for i = 2, segments do
		local a = (i - 1) / segments
		local base = fromPos:Lerp(toPos, a)
		local off = Vector3.new((math.random() * 2 - 1) * jitter, (math.random() * 2 - 1) * jitter * 0.4, (math.random() * 2 - 1) * jitter)
		pts[i] = base + off
	end
	pts[segments + 1] = toPos

	for i = 1, segments do
		local p0, p1 = pts[i], pts[i + 1]
		local d = p1 - p0
		local len = math.max(0.2, d.Magnitude)
		local cf = CFrame.lookAt(p0 + d * 0.5, p1)
		local cPart = mkPart(folder, "BoltCore", Vector3.new(width * 0.45, width * 0.45, len + 0.12), cf, cCore, Enum.Material.Neon, 0)
		local mPart = mkPart(folder, "BoltMid", Vector3.new(width, width, len + 0.16), cf, cMid, Enum.Material.Neon, 0.35)
		local kPart = mkPart(folder, "BoltInk", Vector3.new(width * 1.35, width * 0.32, len + 0.12), cf * CFrame.new(0, -width * 0.4, 0), cInk, Enum.Material.SmoothPlastic, 0.38)
		TweenService:Create(cPart, TweenInfo.new(dur * 0.75, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.04, 0.04, len), Transparency = 1 }):Play()
		TweenService:Create(mPart, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.08, 0.08, len), Transparency = 1 }):Play()
		TweenService:Create(kPart, TweenInfo.new(dur * 1.05, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
	end
end

-- Ballistic Parabolic Debris Chunks (4h*a*(1-a) arc, zero Physics solver load!)
local function spawnBallisticDebris(
	folder: Folder,
	origin: Vector3,
	count: number,
	spreadRadius: number,
	arcHeight: number,
	chunkScale: number,
	color: Color3,
	material: Enum.Material,
	life: number,
	forwardBias: Vector3?
)
	local bias = forwardBias or Vector3.zero
	type ChunkState = { Part: Part, P0: Vector3, P1: Vector3, H: number, RotAxis: Vector3, Spin: number }
	local chunks: { ChunkState } = {}

	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.5
		local dist = spreadRadius * (0.45 + math.random() * 0.75)
		local p0 = origin + Vector3.new(math.cos(ang) * 0.9, 0.4, math.sin(ang) * 0.9)
		local p1 = origin + Vector3.new(math.cos(ang) * dist, 0.3, math.sin(ang) * dist) + bias * (0.5 + math.random() * 0.8)
		local sz = Vector3.new(
			chunkScale * (0.65 + math.random() * 0.75),
			chunkScale * (0.55 + math.random() * 0.65),
			chunkScale * (0.65 + math.random() * 0.75)
		)
		local p = mkPart(folder, "DebrisChunk", sz, CFrame.new(p0), color, material, 0)
		chunks[i] = {
			Part = p,
			P0 = p0,
			P1 = p1,
			H = arcHeight * (0.65 + math.random() * 0.7),
			RotAxis = Vector3.new(math.random(), math.random(), math.random()).Unit,
			Spin = 4.5 + math.random() * 7.0,
		}
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - startT) / math.max(0.1, life), 0, 1)
		local fade = if a > 0.65 then (a - 0.65) / 0.35 else 0
		for _, c in ipairs(chunks) do
			if c.Part.Parent then
				local base = c.P0:Lerp(c.P1, a)
				local yLift = 4 * c.H * a * (1 - a)
				c.Part.CFrame = CFrame.new(base.X, base.Y + yLift, base.Z) * CFrame.fromAxisAngle(c.RotAxis, a * c.Spin)
				c.Part.Transparency = fade
			end
		end
		if a >= 1 then
			conn:Disconnect()
			for _, c in ipairs(chunks) do
				if c.Part.Parent then c.Part:Destroy() end
			end
		end
	end)
end

-- Rotating Ground Seal / Geometric Rune Sigil
local function spawnGroundSigil(
	folder: Folder,
	pos: Vector3,
	radius: number,
	cMain: Color3,
	cInk: Color3,
	spokes: number,
	spinSpeed: number,
	dur: number
)
	local baseCF = CFrame.new(pos.X, pos.Y + 0.08, pos.Z)
	local parts: { { Part: Part, RelCF: CFrame } } = {}
	local segCount = 16
	local chord = (2 * math.pi * radius / segCount) + 0.14
	for i = 1, segCount do
		local ang = (i / segCount) * math.pi * 2
		local rel = CFrame.new(math.cos(ang) * radius, 0, math.sin(ang) * radius) * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
		local p = mkPart(folder, "SigilRim", Vector3.new(chord, 0.10, 0.28), baseCF * rel, cMain, Enum.Material.Neon, 0.12)
		table.insert(parts, { Part = p, RelCF = rel })
	end
	for s = 1, spokes do
		local ang = (s / spokes) * math.pi
		local rel = CFrame.Angles(0, ang, 0)
		local bar = mkPart(folder, "SigilSpoke", Vector3.new(radius * 1.92, 0.07, 0.18), baseCF * rel, cMain:Lerp(PURE_WHITE, 0.35), Enum.Material.Neon, 0.24)
		table.insert(parts, { Part = bar, RelCF = rel })
	end
	local inkRim = mkPart(folder, "SigilInkBase", Vector3.new(0.05, radius * 2.04, radius * 2.04), baseCF * CFrame.Angles(0, 0, math.rad(90)), cInk, Enum.Material.SmoothPlastic, 0.62, Enum.PartType.Cylinder)

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - startT) / math.max(0.1, dur), 0, 1)
		local rot = CFrame.Angles(0, a * spinSpeed, 0)
		local fade = if a > 0.72 then (a - 0.72) / 0.28 else 0
		for _, item in ipairs(parts) do
			if item.Part.Parent then
				item.Part.CFrame = baseCF * rot * item.RelCF
				item.Part.Transparency = 0.14 + fade * 0.86
			end
		end
		if inkRim.Parent then
			inkRim.Transparency = 0.62 + fade * 0.38
		end
		if a >= 1 then
			conn:Disconnect()
			for _, item in ipairs(parts) do
				if item.Part.Parent then item.Part:Destroy() end
			end
			if inkRim.Parent then inkRim:Destroy() end
		end
	end)
end

-- ============================================================================
-- 3. ALL 26 DEDICATED AAA CANON SKILL HANDLERS
-- ============================================================================
local SKILL_HANDLERS: { [string]: SkillHandler } = {}

-- 1. SAITAMA — Serious Punch (Golden-white compression -> 2-Frame B&W/Crimson Impact Frame -> 34-stud Mach Cone + 5 Coaxial Rings + Fissure + 12 Rocks)
SKILL_HANDLERS.Saitama = function(folder, origin, target, dir, groundY, _pl)
	local cCore = PURE_WHITE
	local cGold = Color3.fromRGB(255, 214, 48)
	local cCrim = Color3.fromRGB(238, 36, 36)
	local fistPos = origin + dir * 1.4 + Vector3.new(0, 0.4, 0)
	local aimCF = CFrame.lookAt(fistPos, fistPos + dir)

	-- Beat 1 (0.00-0.12s): Golden-white fist compression windup
	local compCore = mkPart(folder, "WindupCore", Vector3.one * 3.8, aimCF, cGold, Enum.Material.Neon, 0.15, Enum.PartType.Ball)
	local compInk = mkPart(folder, "WindupInk", Vector3.one * 4.8, aimCF, INK_BLACK, Enum.Material.SmoothPlastic, 0.45, Enum.PartType.Ball)
	TweenService:Create(compCore, TweenInfo.new(0.11, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Size = Vector3.one * 0.65, Color = cCore }):Play()
	TweenService:Create(compInk, TweenInfo.new(0.11, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Size = Vector3.one * 0.9, Transparency = 1 }):Play()
	spawnHollowRing(folder, aimCF * CFrame.Angles(math.rad(90), 0, 0), 4.6, 0.6, 0.35, cGold, INK_BLACK, 0.12, nil)

	-- Beat 2 (0.12s): Discrete 2-Frame Black/White/Crimson Anime Impact Frame (0.085s) + Heavy Camera Punch
	task.delay(0.12, function()
		if not folder.Parent then return end
		if compCore.Parent then compCore:Destroy() end
		playImpactFrames({
			{ Duration = 0.042, Brightness = 0.38, Contrast = 1.65, Saturation = -1.0, TintColor = Color3.fromRGB(255, 255, 255) },
			{ Duration = 0.043, Brightness = 0.14, Contrast = 1.35, Saturation = -0.35, TintColor = Color3.fromRGB(255, 76, 68) },
		})
		triggerCameraShake(0.95, 0.34, 7.5)

		-- Glowing Gold-White Fist Burst
		local fistMesh = tryCloneMesh("AAA_TitanFist", folder, Vector3.new(3.2, 3.2, 4.4), aimCF * CFrame.new(0, 0, -2.5), cGold, Enum.Material.Neon, 0.05)
		if fistMesh then
			TweenService:Create(fistMesh, TweenInfo.new(0.30, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				CFrame = aimCF * CFrame.new(0, 0, -14),
				Size = Vector3.new(6.8, 6.8, 9.2),
				Transparency = 1,
			}):Play()
		end
		spawn3TierOrb(folder, aimCF * CFrame.new(0, 0, -2.5), 2.4, 11.5, cCore, cGold, cCrim, 0.34)

		-- Colossal 34-stud Forward Compressed-Air Mach Shockwave Cone (3-Tier!)
		local corridorLen = 34
		local endPoint = fistPos + dir * corridorLen
		spawnBeam3Tier(folder, fistPos, endPoint, 2.2, 5.4, cCore, cGold, cCrim, 0.46, 0)

		-- Expanding Conic Pressure Sheath (4 stepped flaring cones along the 34-stud blast)
		for ci = 1, 4 do
			local dist = 4 + ci * 7.2
			local rStart = 1.8 + ci * 0.9
			local rEnd = 5.5 + ci * 2.8
			local coneCF = aimCF * CFrame.new(0, 0, -dist) * CFrame.Angles(math.rad(90), 0, 0)
			local sheath = mkPart(folder, "MachConeSeg", Vector3.new(rStart * 2, 5.2, rStart * 2), coneCF, if ci % 2 == 1 then cCore else cGold, Enum.Material.Neon, 0.32, Enum.PartType.Cylinder)
			TweenService:Create(sheath, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Size = Vector3.new(rEnd * 2, 2.4, rEnd * 2),
				CFrame = coneCF * CFrame.new(0, -3.5, 0),
				Transparency = 1,
			}):Play()
		end

		-- 5 Expanding Coaxial Pressure Rings (AAA_MachRing or Hollow Rings)
		for ri = 1, 5 do
			task.delay((ri - 1) * 0.032, function()
				if not folder.Parent then return end
				local rCF = aimCF * CFrame.new(0, 0, -(2.5 + ri * 6.0)) * CFrame.Angles(math.rad(90), 0, 0)
				spawnHollowRing(folder, rCF, 1.8 + ri * 0.5, 7.2 + ri * 2.1, 0.55, if ri == 1 then cCore elseif ri <= 3 then cGold else cCrim, INK_BLACK, 0.44, "AAA_MachRing")
			end)
		end

		-- Beat 3: Ground Fissure Scorch + 12 Flying Ballistic Rock Debris Chunks + Dark Ink Shock Smoke
		local trenchCF = CFrame.lookAt(Vector3.new(fistPos.X, groundY + 0.06, fistPos.Z) + dir * (corridorLen * 0.46), Vector3.new(endPoint.X, groundY + 0.06, endPoint.Z))
		local scorchInk = mkPart(folder, "FissureScorch", Vector3.new(4.4, 0.08, corridorLen), trenchCF, INK_BLACK, Enum.Material.SmoothPlastic, 0.18)
		local scorchGlow = mkPart(folder, "FissureGlow", Vector3.new(1.5, 0.11, corridorLen * 0.94), trenchCF, cCrim, Enum.Material.Neon, 0.12)
		task.delay(0.45, function()
			if scorchInk.Parent then TweenService:Create(scorchInk, TweenInfo.new(0.65, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
			if scorchGlow.Parent then TweenService:Create(scorchGlow, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
		end)

		spawnBallisticDebris(folder, Vector3.new(target.X, groundY + 0.4, target.Z), 12, 9.5, 7.2, 0.95, Color3.fromRGB(78, 72, 66), Enum.Material.Slate, 0.85, dir * 10)
		local smokeAnchor = mkPart(folder, "SmokeBurst", Vector3.one * 0.2, CFrame.new(target.X, groundY + 1.0, target.Z), INK_BLACK, Enum.Material.SmoothPlastic, 1)
		emitParticles(smokeAnchor, ColorSequence.new(Color3.fromRGB(36, 30, 34), INK_BLACK), NumberSequence.new(1.8, 4.4), NumberRange.new(12, 26), NumberRange.new(0.45, 0.8), 16, 0, Enum.ParticleOrientation.FacingCamera, Vector2.new(85, 85), 3.2, Vector3.new(0, 6, 0))
		emitParticles(smokeAnchor, ColorSequence.new(cCore, cGold), NumberSequence.new(0.9, 0.1), NumberRange.new(22, 42), NumberRange.new(0.25, 0.5), 20, 0.9, Enum.ParticleOrientation.VelocityParallel, Vector2.new(60, 60), 2.0, Vector3.zero)
	end)
end

-- 2. GOJO — Hollow Purple (Orbiting Blue & Red spiral collide -> dark-violet implosion + Impact Frame -> Hollow Purple orb & void rings)
SKILL_HANDLERS.Gojo = function(folder, origin, target, dir, groundY, _pl)
	local cBlue = Color3.fromRGB(56, 189, 248)
	local cRed = Color3.fromRGB(255, 56, 92)
	local cPurple = Color3.fromRGB(168, 85, 247)
	local cVoid = Color3.fromRGB(20, 6, 34)
	local mergePos = origin + dir * 3.0 + Vector3.new(0, 1.1, 0)

	-- Beat 1 (0.00-0.26s): Orbiting Blue & Red spheres spiral together
	local blueOrb = mkPart(folder, "LapseBlue", Vector3.one * 2.0, CFrame.new(mergePos), cBlue, Enum.Material.Neon, 0.05, Enum.PartType.Ball)
	local redOrb = mkPart(folder, "ReversalRed", Vector3.one * 2.0, CFrame.new(mergePos), cRed, Enum.Material.Neon, 0.05, Enum.PartType.Ball)
	local startT = os.clock()
	local orbitConn: RBXScriptConnection
	orbitConn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - startT) / 0.25, 0, 1)
		local r = 3.6 * (1 - a)
		local ang = a * math.pi * 3.4
		local right = dir:Cross(Vector3.yAxis)
		if right.Magnitude < 0.01 then right = Vector3.xAxis else right = right.Unit end
		local off = right * (math.cos(ang) * r) + Vector3.new(0, math.sin(ang) * r, 0)
		if blueOrb.Parent then blueOrb.Position = mergePos + off end
		if redOrb.Parent then redOrb.Position = mergePos - off end
		if a >= 1 then
			orbitConn:Disconnect()
			if blueOrb.Parent then blueOrb:Destroy() end
			if redOrb.Parent then redOrb:Destroy() end
		end
	end)

	-- Beat 2 (0.26s): Dark-violet implosion + brief Violet Impact Frame (0.065s) -> Colossal Hollow Purple Orb blasting forward
	task.delay(0.26, function()
		if not folder.Parent then return end
		playImpactFrames({
			{ Duration = 0.032, Brightness = -0.18, Contrast = 1.45, Saturation = -0.5, TintColor = Color3.fromRGB(190, 120, 255) },
			{ Duration = 0.033, Brightness = 0.25, Contrast = 1.25, Saturation = 0.2, TintColor = Color3.fromRGB(235, 200, 255) },
		})
		triggerCameraShake(0.62, 0.28, 4.5)
		spawn3TierOrb(folder, CFrame.new(mergePos), 6.2, 1.0, PURE_WHITE, cPurple, cVoid, 0.14, Enum.EasingDirection.In)

		local endPos = target + dir * 7.5 + Vector3.new(0, 0.8, 0)
		local pCore = mkPart(folder, "PurpleCore", Vector3.one * 3.6, CFrame.new(mergePos), PURE_WHITE, Enum.Material.Neon, 0, Enum.PartType.Ball)
		local pMid = mkPart(folder, "PurpleMid", Vector3.one * 6.4, CFrame.new(mergePos), cPurple, Enum.Material.Neon, 0.22, Enum.PartType.Ball)
		local pInk = mkPart(folder, "PurpleVoid", Vector3.one * 7.6, CFrame.new(mergePos), cVoid, Enum.Material.SmoothPlastic, 0.44, Enum.PartType.Ball)

		local helix = tryCloneMesh("AAA_HelixVortex", folder, Vector3.new(8.5, 8.5, 8.5), CFrame.lookAt(mergePos, endPos), cPurple, Enum.Material.Neon, 0.25)

		TweenService:Create(pCore, TweenInfo.new(0.46, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = endPos, Size = Vector3.one * 5.2, Transparency = 1 }):Play()
		TweenService:Create(pMid, TweenInfo.new(0.52, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = endPos, Size = Vector3.one * 11.5, Transparency = 1 }):Play()
		TweenService:Create(pInk, TweenInfo.new(0.58, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = endPos, Size = Vector3.one * 13.0, Transparency = 1 }):Play()
		if helix then
			TweenService:Create(helix, TweenInfo.new(0.52, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				CFrame = CFrame.lookAt(endPos, endPos + dir) * CFrame.Angles(0, 0, math.rad(240)),
				Size = Vector3.new(12, 12, 14),
				Transparency = 1,
			}):Play()
		end

		for ri = 1, 4 do
			task.delay((ri - 1) * 0.055, function()
				if not folder.Parent then return end
				local p = mergePos:Lerp(endPos, ri / 4.2)
				spawnHollowRing(folder, CFrame.lookAt(p, endPos) * CFrame.Angles(math.rad(90), 0, 0), 2.4, 8.5 + ri, 0.48, cPurple, cVoid, 0.42, "AAA_MachRing")
			end)
		end

		-- Beat 3 (0.48s): Void erasure aftermath
		task.delay(0.22, function()
			if not folder.Parent then return end
			local trenchLen = math.max(10, (endPos - mergePos).Magnitude)
			local tCF = CFrame.lookAt(Vector3.new(mergePos.X, groundY + 0.06, mergePos.Z):Lerp(Vector3.new(endPos.X, groundY + 0.06, endPos.Z), 0.5), Vector3.new(endPos.X, groundY + 0.06, endPos.Z))
			local scar = mkPart(folder, "VoidScar", Vector3.new(4.2, 0.08, trenchLen), tCF, cVoid, Enum.Material.SmoothPlastic, 0.2)
			TweenService:Create(scar, TweenInfo.new(0.75, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
			local burst = mkPart(folder, "VoidEmbers", Vector3.one * 0.2, CFrame.new(target), cVoid, Enum.Material.SmoothPlastic, 1)
			emitParticles(burst, ColorSequence.new(PURE_WHITE, cPurple), NumberSequence.new(0.85, 0.1), NumberRange.new(10, 24), NumberRange.new(0.35, 0.65), 18, 0.9, nil, Vector2.new(180, 180), 3.0)
			emitParticles(burst, ColorSequence.new(cVoid, INK_BLACK), NumberSequence.new(1.2, 2.6), NumberRange.new(6, 16), NumberRange.new(0.45, 0.8), 12, 0, nil, Vector2.new(180, 180), 2.5)
		end)
	end)
end

-- 3. SUKUNA — Malevolent Shrine (Crimson seal + Shrine silhouette -> dark ink flash -> 12 criss-crossing razor Dismantle/Cleave slashes -> blood-mist & ground scars)
SKILL_HANDLERS.Sukuna = function(folder, _origin, target, dir, groundY, _pl)
	local cCrim = Color3.fromRGB(220, 38, 38)
	local cInk = Color3.fromRGB(20, 10, 14)
	local centerGround = Vector3.new(target.X, groundY, target.Z)

	-- Beat 1 (0.00-0.18s): Crimson domain floor seal + AAA_MalevolentShrine silhouette rise
	spawnGroundSigil(folder, centerGround, 11.5, cCrim, cInk, 8, 1.8, 1.05)
	local shrinePos = centerGround - dir * 5.5
	local shrineCF = CFrame.lookAt(shrinePos + Vector3.new(0, -3.5, 0), centerGround + Vector3.new(0, -3.5, 0))
	local shrineUpCF = CFrame.lookAt(shrinePos + Vector3.new(0, 4.2, 0), centerGround + Vector3.new(0, 4.2, 0))
	local shrineMesh = tryCloneMesh("AAA_MalevolentShrine", folder, Vector3.new(9.5, 11.0, 7.5), shrineCF, cInk, Enum.Material.SmoothPlastic, 0.14)
	if shrineMesh then
		TweenService:Create(shrineMesh, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = shrineUpCF }):Play()
		task.delay(0.72, function()
			if shrineMesh.Parent then TweenService:Create(shrineMesh, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Transparency = 1, CFrame = shrineCF }):Play() end
		end)
	else
		-- Procedural Torii Shrine Silhouette Fallback (2 dark pillars + sweeping curved crimson-trimmed eaves)
		local pL = mkPart(folder, "ShrinePillarL", Vector3.new(1.1, 8.2, 1.1), shrineUpCF * CFrame.new(-3.4, 0, 0), cInk, Enum.Material.SmoothPlastic, 0.16)
		local pR = mkPart(folder, "ShrinePillarR", Vector3.new(1.1, 8.2, 1.1), shrineUpCF * CFrame.new(3.4, 0, 0), cInk, Enum.Material.SmoothPlastic, 0.16)
		local roof = mkPart(folder, "ShrineRoof", Vector3.new(10.8, 1.4, 2.2), shrineUpCF * CFrame.new(0, 4.2, 0), cInk, Enum.Material.SmoothPlastic, 0.12)
		local roofTrim = mkPart(folder, "ShrineTrim", Vector3.new(11.2, 0.32, 2.4), shrineUpCF * CFrame.new(0, 3.55, 0), cCrim, Enum.Material.Neon, 0.08)
		task.delay(0.72, function()
			for _, sp in ipairs({ pL, pR, roof, roofTrim }) do
				if sp.Parent then TweenService:Create(sp, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
			end
		end)
	end

	-- Beat 2 (0.18s): Dark Ink Impact Frame (0.065s) -> 12 Rapid Criss-Crossing Dismantle/Cleave 3D Slash Arcs
	task.delay(0.18, function()
		if not folder.Parent then return end
		playImpactFrames({
			{ Duration = 0.032, Brightness = -0.22, Contrast = 1.65, Saturation = -0.85, TintColor = Color3.fromRGB(255, 72, 72) },
			{ Duration = 0.033, Brightness = 0.18, Contrast = 1.30, Saturation = -0.35, TintColor = Color3.fromRGB(255, 195, 195) },
		})
		triggerCameraShake(0.65, 0.38, 3.5)

		for si = 1, 12 do
			task.delay((si - 1) * 0.032, function()
				if not folder.Parent then return end
				local jitter = Vector3.new((math.random() - 0.5) * 9.5, 0.8 + math.random() * 4.2, (math.random() - 0.5) * 9.5)
				local sCF = CFrame.new(centerGround + jitter) * CFrame.Angles(math.rad(math.random(-65, 65)), math.rad(math.random(0, 360)), math.rad(math.random(-65, 65)))
				spawnSlashArc(folder, sCF, 4.4 + math.random() * 2.4, 0.42, PURE_WHITE, cCrim, cInk, 0.24, Vector3.zero)
			end)
		end

		-- Beat 3 (0.48s): Crimson blood-mist burst + dark ground slash scars
		task.delay(0.30, function()
			if not folder.Parent then return end
			for gi = 1, 6 do
				local ang = (gi / 6) * math.pi + (math.random() - 0.5) * 0.35
				local off = Vector3.new((math.random() - 0.5) * 6, 0.07, (math.random() - 0.5) * 6)
				local scar = mkPart(folder, "GroundSlashScar", Vector3.new(0.36, 0.06, 9.5), CFrame.new(centerGround + off) * CFrame.Angles(0, ang, 0), cInk, Enum.Material.SmoothPlastic, 0.15)
				local scarEdge = mkPart(folder, "GroundSlashEdge", Vector3.new(0.14, 0.08, 8.8), CFrame.new(centerGround + off) * CFrame.Angles(0, ang, 0), cCrim, Enum.Material.Neon, 0.2)
				TweenService:Create(scar, TweenInfo.new(0.7, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
				TweenService:Create(scarEdge, TweenInfo.new(0.58, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
			end
			local mist = mkPart(folder, "BloodMist", Vector3.one * 0.2, CFrame.new(target), cCrim, Enum.Material.SmoothPlastic, 1)
			emitParticles(mist, ColorSequence.new(cCrim, cInk), NumberSequence.new(1.5, 3.6), NumberRange.new(8, 20), NumberRange.new(0.4, 0.75), 22, 0.35, nil, Vector2.new(180, 180), 3.0)
			emitParticles(mist, ColorSequence.new(cInk), NumberSequence.new(0.9, 2.2), NumberRange.new(10, 22), NumberRange.new(0.45, 0.8), 14, 0, nil, Vector2.new(180, 180), 2.5)
		end)
	end)
end

-- 4. GOKU — Kamehameha (Blue-white ki charge pulling inward arcs -> 3-tier HDR cyan-blue beam + 4 sliding rings -> terminal blast dome & scorched ground)
SKILL_HANDLERS.Goku = function(folder, origin, target, dir, groundY, _pl)
	local cCyan = Color3.fromRGB(56, 200, 255)
	local cDeep = Color3.fromRGB(29, 78, 216)
	local muzzle = origin + dir * 1.6 + Vector3.new(0, 0.6, 0)
	local endPos = target + dir * 9.0 + Vector3.new(0, 0.6, 0)

	-- Beat 1 (0.00-0.22s): Blue-white ki charge sphere + inward pulling arcs
	local chargeCore = mkPart(folder, "KameChargeCore", Vector3.one * 0.6, CFrame.new(muzzle), PURE_WHITE, Enum.Material.Neon, 0, Enum.PartType.Ball)
	local chargeAura = mkPart(folder, "KameChargeAura", Vector3.one * 1.4, CFrame.new(muzzle), cCyan, Enum.Material.Neon, 0.25, Enum.PartType.Ball)
	TweenService:Create(chargeCore, TweenInfo.new(0.21, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 2.2 }):Play()
	TweenService:Create(chargeAura, TweenInfo.new(0.21, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 4.4 }):Play()
	for ai = 1, 6 do
		local ang = (ai / 6) * math.pi * 2
		local arcStart = muzzle + Vector3.new(math.cos(ang) * 5.2, math.sin(ang * 2) * 2.2, math.sin(ang) * 5.2)
		spawnJaggedLightning(folder, arcStart, muzzle, 4, 0.55, 0.22, PURE_WHITE, cCyan, cDeep, 0.20)
	end

	-- Beat 2 (0.22-0.72s): Massive 3-tier HDR piercing cyan-blue beam + 4 sliding rings
	task.delay(0.22, function()
		if not folder.Parent then return end
		if chargeCore.Parent then chargeCore:Destroy() end
		if chargeAura.Parent then chargeAura:Destroy() end
		triggerCameraShake(0.55, 0.36, 4.0)

		spawnBeam3Tier(folder, muzzle, endPos, 2.2, 4.8, PURE_WHITE, cCyan, cDeep, 0.54, 4)
		spawnHollowRing(folder, CFrame.lookAt(muzzle, endPos) * CFrame.Angles(math.rad(90), 0, 0), 1.8, 7.6, 0.45, cCyan, cDeep, 0.36, "AAA_MachRing")

		-- Beat 3 (0.42s): Blinding terminal blast dome & scorched ground
		task.delay(0.18, function()
			if not folder.Parent then return end
			spawn3TierOrb(folder, CFrame.new(target.X, groundY + 1.2, target.Z), 3.0, 14.5, PURE_WHITE, cCyan, cDeep, 0.52)
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.18, target.Z), 2.5, 13.0, 0.55, cCyan, INK_BLACK, 0.55, "AAA_ImpactCrown")
			local scorch = mkPart(folder, "KameScorch", Vector3.new(0.08, 12.0, 12.0), CFrame.new(target.X, groundY + 0.05, target.Z) * CFrame.Angles(0, 0, math.rad(90)), INK_BLACK, Enum.Material.SmoothPlastic, 0.32, Enum.PartType.Cylinder)
			TweenService:Create(scorch, TweenInfo.new(0.85, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		end)
	end)
end

-- 5. AIZEN — Hado #90: Kurohitsugi (Pitch-black gravitational coffin cube w/ violet runes -> 8 dark energy spears pierce inward -> implosion & shatter)
SKILL_HANDLERS.Aizen = function(folder, _origin, target, _dir, groundY, _pl)
	local cLight = Color3.fromRGB(232, 213, 255)
	local cViol = Color3.fromRGB(124, 58, 237)
	local cBlack = Color3.fromRGB(11, 6, 20)
	local center = Vector3.new(target.X, groundY + 4.8, target.Z)

	-- Beat 1 (0.00-0.28s): Floor rune + towering pitch-black coffin cube rises
	spawnGroundSigil(folder, Vector3.new(target.X, groundY, target.Z), 8.2, cViol, cBlack, 6, -1.6, 0.95)
	local coffinParts: { BasePart } = {}
	local boxMesh = tryCloneMesh("AAA_KurohitsugiBox", folder, Vector3.new(8.2, 0.4, 8.2), CFrame.new(target.X, groundY + 0.2, target.Z), cBlack, Enum.Material.SmoothPlastic, 0.22)
	if boxMesh then
		table.insert(coffinParts, boxMesh)
		TweenService:Create(boxMesh, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(8.2, 9.6, 8.2),
			CFrame = CFrame.new(center),
		}):Play()
	else
		local body = mkPart(folder, "CoffinBody", Vector3.new(7.8, 0.4, 7.8), CFrame.new(target.X, groundY + 0.2, target.Z), cBlack, Enum.Material.SmoothPlastic, 0.22)
		table.insert(coffinParts, body)
		TweenService:Create(body, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(7.8, 9.4, 7.8),
			CFrame = CFrame.new(center),
		}):Play()
	end
	-- Glowing violet corner rune frames
	for _, corner in ipairs({
		Vector3.new(-3.95, 0, -3.95), Vector3.new(3.95, 0, -3.95),
		Vector3.new(-3.95, 0, 3.95), Vector3.new(3.95, 0, 3.95),
	}) do
		local bar = mkPart(folder, "CoffinRuneEdge", Vector3.new(0.24, 0.2, 0.24), CFrame.new(target.X + corner.X, groundY + 0.2, target.Z + corner.Z), cViol, Enum.Material.Neon, 0.08)
		table.insert(coffinParts, bar)
		TweenService:Create(bar, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.24, 9.6, 0.24),
			CFrame = CFrame.new(center + corner),
		}):Play()
	end

	-- Beat 2 (0.28-0.54s): 8 Dark-violet energy spears pierce inward simultaneously
	task.delay(0.28, function()
		if not folder.Parent then return end
		for si = 1, 8 do
			local ang = (si / 8) * math.pi * 2
			local yOff = ((si % 2) - 0.5) * 3.4
			local outer = center + Vector3.new(math.cos(ang) * 10.5, yOff, math.sin(ang) * 10.5)
			local inner = center + Vector3.new(math.cos(ang) * 0.4, yOff * 0.3, math.sin(ang) * 0.4)
			local sCF = CFrame.lookAt(outer, inner)
			local spear = mkPart(folder, "GravitySpear", Vector3.new(0.32, 0.32, 6.2), sCF, cLight, Enum.Material.Neon, 0.04)
			local spearAura = mkPart(folder, "GravitySpearAura", Vector3.new(0.68, 0.68, 6.6), sCF, cViol, Enum.Material.Neon, 0.35)
			TweenService:Create(spear, TweenInfo.new(0.20, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(inner, outer) * CFrame.Angles(0, math.pi, 0), Transparency = 1 }):Play()
			TweenService:Create(spearAura, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(inner, outer) * CFrame.Angles(0, math.pi, 0), Transparency = 1 }):Play()
		end
	end)

	-- Beat 3 (0.54s): Gravitational implosion flash & coffin shatter
	task.delay(0.54, function()
		if not folder.Parent then return end
		triggerCameraShake(0.55, 0.25, 3.0)
		for _, p in ipairs(coffinParts) do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Size = Vector3.one * 0.5, Transparency = 1 }):Play()
			end
		end
		spawn3TierOrb(folder, CFrame.new(center), 2.5, 13.0, cLight, cViol, cBlack, 0.42)
		spawnBallisticDebris(folder, center, 10, 9.0, 4.5, 1.15, cBlack, Enum.Material.SmoothPlastic, 0.65)
	end)
end

-- 6. MUZAN — Black Blood Brambles (Dark crimson blood pool -> 8 whipping curved black-crimson thorn tendrils -> rose-crimson blood burst LE<=0.65)
SKILL_HANDLERS.Muzan = function(folder, _origin, target, _dir, groundY, _pl)
	local cRose = Color3.fromRGB(255, 148, 178)
	local cCrim = Color3.fromRGB(220, 30, 72)
	local cInk = Color3.fromRGB(26, 8, 18)
	local basePos = Vector3.new(target.X, groundY + 0.06, target.Z)

	-- Beat 1 (0.00-0.18s): Dark crimson blood pool erupts under target
	local pool = mkPart(folder, "BloodPool", Vector3.new(0.10, 2.0, 2.0), CFrame.new(basePos) * CFrame.Angles(0, 0, math.rad(90)), cInk, Enum.Material.SmoothPlastic, 0.14, Enum.PartType.Cylinder)
	local poolRim = mkPart(folder, "BloodPoolRim", Vector3.new(0.08, 2.2, 2.2), CFrame.new(basePos + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)), cCrim, Enum.Material.Neon, 0.35, Enum.PartType.Cylinder)
	TweenService:Create(pool, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.10, 14.5, 14.5) }):Play()
	TweenService:Create(poolRim, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.08, 15.2, 15.2) }):Play()

	-- Beat 2 (0.18-0.62s): 8 Whipping Curved Black-Crimson Thorn Tendrils surge & lash outward
	task.delay(0.16, function()
		if not folder.Parent then return end
		triggerCameraShake(0.38, 0.25)
		for wi = 1, 8 do
			task.delay((wi - 1) * 0.028, function()
				if not folder.Parent then return end
				local ang = (wi / 8) * math.pi * 2
				local rootCF = CFrame.new(basePos) * CFrame.Angles(0, ang, 0)
				local whipMesh = tryCloneMesh("AAA_KaguneWhip", folder, Vector3.new(1.2, 1.4, 2.5), rootCF * CFrame.new(0, 1.2, -1.5), cInk, Enum.Material.SmoothPlastic, 0.05)
				if whipMesh then
					TweenService:Create(whipMesh, TweenInfo.new(0.34, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
						Size = Vector3.new(2.2, 4.8, 9.8),
						CFrame = rootCF * CFrame.new(0, 3.2, -5.8) * CFrame.Angles(math.rad(-28), math.rad(35), 0),
						Transparency = 1,
					}):Play()
				else
					-- Procedural 4-segment articulated curved briar whip
					for seg = 1, 4 do
						local r = seg * 2.1
						local y = math.sin((seg / 4) * math.pi * 0.85) * 4.6
						local wCF = rootCF * CFrame.new(math.sin(seg * 0.9) * 0.8, y, -r) * CFrame.Angles(math.rad(38 - seg * 18), math.rad(seg * 12), 0)
						local thorn = mkPart(folder, "BrambleSeg", Vector3.new(0.45 - seg * 0.06, 0.45 - seg * 0.06, 2.7), wCF, if seg == 4 then cCrim else cInk, if seg == 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic, 0.06)
						TweenService:Create(thorn, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
							CFrame = wCF * CFrame.new(0, 1.4, -2.4) * CFrame.Angles(math.rad(-25), 0, 0),
							Transparency = 1,
						}):Play()
					end
				end
			end)
		end

		-- Beat 3 (0.50s): Rose-crimson blood burst (LE <= 0.65!) + pool recede
		task.delay(0.34, function()
			if not folder.Parent then return end
			spawnHollowRing(folder, CFrame.new(basePos + Vector3.new(0, 0.4, 0)), 2.0, 12.0, 0.45, cCrim, cInk, 0.44, nil)
			local burst = mkPart(folder, "RoseBurst", Vector3.one * 0.2, CFrame.new(target), cCrim, Enum.Material.SmoothPlastic, 1)
			emitParticles(burst, ColorSequence.new(cRose, cCrim), NumberSequence.new(0.8, 0.15), NumberRange.new(10, 24), NumberRange.new(0.35, 0.65), 22, 0.60, Enum.ParticleOrientation.VelocityParallel, Vector2.new(180, 180), 3.0, Vector3.new(0, -14, 0))
			emitParticles(burst, ColorSequence.new(cInk), NumberSequence.new(1.1, 2.4), NumberRange.new(6, 16), NumberRange.new(0.4, 0.75), 14, 0, nil, Vector2.new(180, 180), 2.5)
			if pool.Parent then TweenService:Create(pool, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
			if poolRim.Parent then TweenService:Create(poolRim, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
		end)
	end)
end

-- 7. DIO — The World: Time Stop Knives (Expanding inverted gold/emerald dome + desat CC 0.15s + clock gear ring -> 10 knives pause 0.18s -> slam in unison!)
SKILL_HANDLERS.Dio = function(folder, origin, target, _dir, groundY, _pl)
	local cGold = Color3.fromRGB(250, 204, 21)
	local cEmer = Color3.fromRGB(16, 185, 129)
	local cSilver = Color3.fromRGB(240, 246, 255)
	local cDark = Color3.fromRGB(15, 23, 42)

	-- Beat 1 (0.00-0.18s): Time-Stop Dome Wave + Brief Desaturation/Invert CC (0.15s) + Golden Clock-Gear Ground Ring
	playImpactFrames({
		{ Duration = 0.055, Brightness = -0.10, Contrast = 1.45, Saturation = -1.0, TintColor = Color3.fromRGB(220, 245, 210) },
		{ Duration = 0.095, Brightness = 0.04, Contrast = 0.65, Saturation = -0.82, TintColor = Color3.fromRGB(255, 238, 175) },
	})
	local dome = mkPart(folder, "TimeStopDome", Vector3.one * 2.5, CFrame.new(origin), cGold, Enum.Material.ForceField, 0.15, Enum.PartType.Ball)
	local domeInner = mkPart(folder, "TimeStopInner", Vector3.one * 2.2, CFrame.new(origin), cEmer, Enum.Material.Neon, 0.55, Enum.PartType.Ball)
	TweenService:Create(dome, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 28, Transparency = 1 }):Play()
	TweenService:Create(domeInner, TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 24, Transparency = 1 }):Play()
	spawnGroundSigil(folder, Vector3.new(target.X, groundY, target.Z), 7.8, cGold, cDark, 12, 2.2, 0.92)

	-- Beat 2 (0.16-0.34s): Fan of 10 Glowing Silver-Gold Throwing Knives materialize midair & PAUSE 0.18s!
	local knives: { BasePart } = {}
	task.delay(0.14, function()
		if not folder.Parent then return end
		for ki = 1, 10 do
			local ang = ((ki - 1) / 10) * math.pi * 2
			local r = 7.2 + (ki % 2) * 1.4
			local y = 3.2 + (ki % 3) * 1.2
			local kPos = Vector3.new(target.X + math.cos(ang) * r, groundY + y, target.Z + math.sin(ang) * r)
			local kCF = CFrame.lookAt(kPos, target + Vector3.new(0, 1.2, 0))
			local knife: BasePart = tryCloneMesh("AAA_ThrowingKnife", folder, Vector3.new(0.38, 0.22, 2.2), kCF, cSilver, Enum.Material.Neon, 0.04)
				or mkPart(folder, "DioKnife", Vector3.new(0.18, 0.34, 2.2), kCF, cSilver, Enum.Material.Neon, 0.04)
			-- Gold glint hilt ring
			local glint = mkPart(folder, "KnifeGlint", Vector3.new(0.45, 0.45, 0.2), kCF * CFrame.new(0, 0, 0.9), cGold, Enum.Material.Neon, 0.1)
			TweenService:Create(glint, TweenInfo.new(0.17, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(1.1, 1.1, 0.08), Transparency = 1 }):Play()
			table.insert(knives, knife)
		end

		-- Beat 3 (0.32s = after exact 0.18s Time-Stop hover pause!): All 10 knives slam into target in unison!
		task.delay(0.18, function()
			if not folder.Parent then return end
			triggerCameraShake(0.48, 0.22, 2.5)
			for _, kn in ipairs(knives) do
				if kn.Parent then
					local endCF = CFrame.lookAt(target + Vector3.new((math.random() - 0.5) * 1.4, 1.0 + math.random(), (math.random() - 0.5) * 1.4), kn.Position) * CFrame.Angles(0, math.pi, 0)
					TweenService:Create(kn, TweenInfo.new(0.12, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = endCF }):Play()
					task.delay(0.24, function()
						if kn.Parent then TweenService:Create(kn, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
					end)
				end
			end
			task.delay(0.11, function()
				if not folder.Parent then return end
				spawn3TierOrb(folder, CFrame.new(target + Vector3.new(0, 1.2, 0)), 1.8, 9.2, PURE_WHITE, cGold, cEmer, 0.38)
				spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.2, target.Z), 2.0, 11.5, 0.48, cGold, cDark, 0.42, "AAA_ImpactCrown")
			end)
		end)
	end)
end

-- 8. VEGETA — Final Flash (Crackling golden SSJ lightning converge -> colossal golden-white beam w/ electric spirals -> amber explosion flare)
SKILL_HANDLERS.Vegeta = function(folder, origin, target, dir, groundY, _pl)
	local cGold = Color3.fromRGB(250, 204, 21)
	local cAmber = Color3.fromRGB(234, 88, 12)
	local muzzle = origin + dir * 1.8 + Vector3.new(0, 0.8, 0)
	local endPos = target + dir * 10.0 + Vector3.new(0, 0.8, 0)

	-- Beat 1 (0.00-0.22s): Crackling golden SSJ lightning arcs converge
	for i = 1, 6 do
		local ang = (i / 6) * math.pi * 2
		local outer = muzzle + Vector3.new(math.cos(ang) * 6.5, 1.5 + math.sin(ang) * 2.5, math.sin(ang) * 6.5)
		spawnJaggedLightning(folder, outer, muzzle, 5, 0.85, 0.26, PURE_WHITE, cGold, cAmber, 0.22)
	end
	spawnHollowRing(folder, CFrame.new(origin.X, groundY + 0.16, origin.Z), 6.5, 1.5, 0.36, cGold, cAmber, 0.22, nil)

	-- Beat 2 (0.22-0.75s): Colossal golden-white beam crackling with jagged electric spirals
	task.delay(0.22, function()
		if not folder.Parent then return end
		triggerCameraShake(0.60, 0.38, 4.2)
		spawnBeam3Tier(folder, muzzle, endPos, 2.5, 5.4, PURE_WHITE, cGold, cAmber, 0.56, 3)
		for si = 1, 3 do
			task.delay((si - 1) * 0.10, function()
				if not folder.Parent then return end
				spawnJaggedLightning(folder, muzzle, endPos, 8, 2.2, 0.36, PURE_WHITE, cGold, INK_BLACK, 0.28)
			end)
		end

		-- Beat 3 (0.44s): Amber explosion flare
		task.delay(0.22, function()
			if not folder.Parent then return end
			spawn3TierOrb(folder, CFrame.new(target + Vector3.new(0, 1.4, 0)), 3.2, 15.0, PURE_WHITE, cGold, cAmber, 0.50)
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.22, target.Z), 2.8, 14.0, 0.58, cGold, INK_BLACK, 0.52, "AAA_ImpactCrown")
		end)
	end)
end

-- 9. AKAINU — Dai Funka: Meteor Volcano (Magma fissure cracks -> 3 giant molten magma fist meteors rain diagonally -> erupting lava pools + dark ash & embers)
SKILL_HANDLERS.Akainu = function(folder, _origin, target, dir, groundY, _pl)
	local cHot = Color3.fromRGB(255, 240, 153)
	local cLava = Color3.fromRGB(255, 100, 24)
	local cCrust = Color3.fromRGB(127, 29, 29)
	local center = Vector3.new(target.X, groundY + 0.08, target.Z)

	-- Beat 1 (0.00-0.18s): Magma fissure cracks open under target
	for fi = 1, 5 do
		local ang = (fi / 5) * math.pi * 2
		local crack = mkPart(folder, "MagmaCrack", Vector3.new(0.42, 0.08, 0.5), CFrame.new(center) * CFrame.Angles(0, ang, 0), cLava, Enum.Material.Neon, 0.08)
		TweenService:Create(crack, TweenInfo.new(0.20, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.55, 0.08, 10.5) }):Play()
		task.delay(0.75, function()
			if crack.Parent then TweenService:Create(crack, TweenInfo.new(0.35, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
		end)
	end

	-- Beat 2 (0.16-0.62s): 3 Giant Molten Magma Fist Meteors rain down diagonally
	local offsets = { Vector3.new(-3.2, 0, -2.2), Vector3.new(3.0, 0, 2.4), Vector3.zero }
	for mi = 1, 3 do
		task.delay(0.14 + (mi - 1) * 0.14, function()
			if not folder.Parent then return end
			local impactPos = center + offsets[mi]
			local skyStart = impactPos - dir * 14 + Vector3.new(0, 22, 0)
			local mCF = CFrame.lookAt(skyStart, impactPos)
			local meteor: BasePart = tryCloneMesh("AAA_TitanFist", folder, Vector3.new(3.8, 3.8, 4.8), mCF, cLava, Enum.Material.Neon, 0.05)
				or mkPart(folder, "MagmaMeteor", Vector3.one * 3.6, mCF, cLava, Enum.Material.Neon, 0.05, Enum.PartType.Ball)
			local crust = mkPart(folder, "MagmaCrust", Vector3.one * 4.1, mCF, cCrust, Enum.Material.CrackedLava, 0.25, Enum.PartType.Ball)
			TweenService:Create(meteor, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(impactPos, impactPos + dir) }):Play()
			TweenService:Create(crust, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.new(impactPos) }):Play()

			task.delay(0.18, function()
				if not folder.Parent then return end
				if meteor.Parent then meteor:Destroy() end
				if crust.Parent then crust:Destroy() end
				triggerCameraShake(0.45, 0.20, 2.0)
				spawn3TierOrb(folder, CFrame.new(impactPos + Vector3.new(0, 0.8, 0)), 2.2, 9.8, cHot, cLava, cCrust, 0.40)
				spawnHollowRing(folder, CFrame.new(impactPos + Vector3.new(0, 0.15, 0)), 1.6, 8.8, 0.5, cLava, INK_BLACK, 0.42, "AAA_CraterRim")
				local pool = mkPart(folder, "LavaPool", Vector3.new(0.12, 7.2, 7.2), CFrame.new(impactPos) * CFrame.Angles(0, 0, math.rad(90)), cLava, Enum.Material.Neon, 0.18, Enum.PartType.Cylinder)
				task.delay(0.35, function()
					if pool.Parent then TweenService:Create(pool, TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
				end)
			end)
		end)
	end

	-- Beat 3 (0.58s): Dark ash & ember fountain + ballistic volcanic rocks
	task.delay(0.54, function()
		if not folder.Parent then return end
		spawnBallisticDebris(folder, center, 9, 8.5, 6.8, 0.85, cCrust, Enum.Material.Slate, 0.72)
		local ash = mkPart(folder, "VolcanoAsh", Vector3.one * 0.2, CFrame.new(center + Vector3.new(0, 0.8, 0)), INK_BLACK, Enum.Material.SmoothPlastic, 1)
		emitParticles(ash, ColorSequence.new(cHot, cLava), NumberSequence.new(0.75, 0.1), NumberRange.new(12, 26), NumberRange.new(0.4, 0.75), 22, 0.9, nil, Vector2.new(60, 60), 2.0, Vector3.new(0, 10, 0))
		emitParticles(ash, ColorSequence.new(Color3.fromRGB(38, 28, 28), INK_BLACK), NumberSequence.new(1.8, 4.2), NumberRange.new(8, 16), NumberRange.new(0.5, 0.85), 14, 0, nil, Vector2.new(75, 75), 2.5, Vector3.new(0, 8, 0))
	end)
end

-- 10. GAROU — Cosmic Water Stream Fist (Twin azure-starlight ribbons swirl -> 6 curved martial impact waves -> crashing tidal-star shockwave)
SKILL_HANDLERS.Garou = function(folder, origin, target, _dir, groundY, _pl)
	local cAzure = Color3.fromRGB(56, 189, 248)
	local cCosmos = Color3.fromRGB(30, 27, 75)

	-- Beat 1 (0.00-0.18s): Twin flowing azure & starlight ribbons swirl around caster
	for ri = 1, 2 do
		local pA = mkPart(folder, "RibbonA", Vector3.one * 0.2, CFrame.new(origin), cAzure, Enum.Material.Neon, 1)
		local tr = Instance.new("Trail")
		tr.Color = ColorSequence.new(if ri == 1 then PURE_WHITE else cAzure, if ri == 1 then cAzure else cCosmos)
		tr.Lifetime = 0.26
		tr.LightEmission = if ri == 1 then 0.85 else 0.45
		tr.WidthScale = NumberSequence.new(1, 0)
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.55, 0); a0.Parent = pA
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.55, 0); a1.Parent = pA
		tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Parent = pA
		local sT = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local a = math.clamp((os.clock() - sT) / 0.24, 0, 1)
			local ang = a * math.pi * 4 + ri * math.pi
			local r = 3.2 * (1 - a * 0.4)
			if pA.Parent then
				pA.Position = origin + Vector3.new(math.cos(ang) * r, (a - 0.5) * 3.0, math.sin(ang) * r)
			end
			if a >= 1 then conn:Disconnect() end
		end)
	end

	-- Beat 2 (0.18-0.56s): 6 Ultra-fast curved martial impact waves with cosmic nebula sparks
	task.delay(0.18, function()
		if not folder.Parent then return end
		for wi = 1, 6 do
			task.delay((wi - 1) * 0.055, function()
				if not folder.Parent then return end
				local side = if wi % 2 == 0 then 1 else -1
				local sCF = CFrame.new(target + Vector3.new(side * 1.4, 0.5 + (wi % 3) * 1.1, (math.random() - 0.5) * 1.8))
					* CFrame.Angles(math.rad(side * 22), math.rad(wi * 58), math.rad(side * 35))
				spawnSlashArc(folder, sCF, 4.6, 0.48, PURE_WHITE, cAzure, cCosmos, 0.26, Vector3.new(0, 0.4, 0))
			end)
		end

		-- Beat 3 (0.52s): Crashing tidal-star shockwave burst
		task.delay(0.34, function()
			if not folder.Parent then return end
			triggerCameraShake(0.45, 0.22)
			spawn3TierOrb(folder, CFrame.new(target + Vector3.new(0, 1.0, 0)), 2.2, 11.5, PURE_WHITE, cAzure, cCosmos, 0.44)
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.22, target.Z), 2.0, 12.8, 0.52, cAzure, cCosmos, 0.48, "AAA_ImpactCrown")
			local stars = mkPart(folder, "CosmicSparks", Vector3.one * 0.2, CFrame.new(target), cCosmos, Enum.Material.SmoothPlastic, 1)
			emitParticles(stars, ColorSequence.new(PURE_WHITE, cAzure), NumberSequence.new(0.65, 0.05), NumberRange.new(12, 26), NumberRange.new(0.35, 0.7), 24, 0.9, nil, Vector2.new(180, 180), 3.0)
		end)
	end)
end

-- 11. MAJIN BUU — Planet Burst (Rising neon-magenta plasma sphere swells overhead crackling -> slams down -> gigantic magenta dome + pink plasma ring)
SKILL_HANDLERS.MajinBuu = function(folder, origin, target, _dir, groundY, _pl)
	local cPink = Color3.fromRGB(244, 114, 182)
	local cDeep = Color3.fromRGB(157, 23, 77)
	local highPos = origin + Vector3.new(0, 9.5, 0)
	local impactPos = Vector3.new(target.X, groundY + 1.0, target.Z)

	-- Beat 1 (0.00-0.28s): Swelling neon-magenta plasma sphere overhead crackling with pink arcs
	local core = mkPart(folder, "PlanetCore", Vector3.one * 1.4, CFrame.new(highPos), PURE_WHITE, Enum.Material.Neon, 0, Enum.PartType.Ball)
	local mid = mkPart(folder, "PlanetMid", Vector3.one * 2.4, CFrame.new(highPos), cPink, Enum.Material.Neon, 0.18, Enum.PartType.Ball)
	local outer = mkPart(folder, "PlanetDeep", Vector3.one * 2.9, CFrame.new(highPos), cDeep, Enum.Material.SmoothPlastic, 0.42, Enum.PartType.Ball)
	TweenService:Create(core, TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 4.4 }):Play()
	TweenService:Create(mid, TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 7.2 }):Play()
	TweenService:Create(outer, TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 8.4 }):Play()
	for ai = 1, 5 do
		local ang = (ai / 5) * math.pi * 2
		spawnJaggedLightning(folder, highPos + Vector3.new(math.cos(ang) * 6, 1.5, math.sin(ang) * 6), highPos, 4, 0.8, 0.24, PURE_WHITE, cPink, cDeep, 0.26)
	end

	-- Beat 2 (0.28-0.44s): Slams down onto target
	task.delay(0.28, function()
		if not folder.Parent then return end
		TweenService:Create(core, TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Position = impactPos }):Play()
		TweenService:Create(mid, TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Position = impactPos }):Play()
		TweenService:Create(outer, TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Position = impactPos }):Play()

		-- Beat 3 (0.44s): Gigantic magenta dome shockwave + expanding pink plasma ring
		task.delay(0.16, function()
			if not folder.Parent then return end
			if core.Parent then core:Destroy() end
			if mid.Parent then mid:Destroy() end
			if outer.Parent then outer:Destroy() end
			triggerCameraShake(0.68, 0.30, 4.5)
			spawn3TierOrb(folder, CFrame.new(impactPos), 4.2, 18.5, PURE_WHITE, cPink, cDeep, 0.56)
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.22, target.Z), 3.0, 16.5, 0.65, cPink, cDeep, 0.56, "AAA_ImpactCrown")
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 1.2, target.Z), 2.0, 12.5, 0.42, PURE_WHITE, INK_BLACK, 0.45, nil)
		end)
	end)
end

-- 12. LUFFY — Gomu Gomu no Red Hawk (Fire Haki coil -> blazing stretch punch lance wrapped in spiral flames -> crimson-gold explosion & rising embers)
SKILL_HANDLERS.Luffy = function(folder, origin, target, dir, groundY, _pl)
	local cHot = Color3.fromRGB(255, 243, 176)
	local cFlame = Color3.fromRGB(255, 77, 36)
	local cCrim = Color3.fromRGB(153, 27, 27)
	local startPos = origin + Vector3.new(0, 0.8, 0)
	local endPos = target + Vector3.new(0, 0.8, 0)

	-- Beat 1 (0.00-0.16s): Blazing Haki-black & fiery-red arm coil
	spawn3TierOrb(folder, CFrame.new(startPos), 0.9, 4.4, cHot, cFlame, INK_BLACK, 0.18)
	spawnHollowRing(folder, CFrame.lookAt(startPos, endPos) * CFrame.Angles(math.rad(90), 0, 0), 0.8, 4.8, 0.36, cFlame, INK_BLACK, 0.20, nil)

	-- Beat 2 (0.16-0.42s): Fiery stretch punch lance rockets forward wrapped in spiral flames
	task.delay(0.15, function()
		if not folder.Parent then return end
		local dist = math.max(3, (endPos - startPos).Magnitude)
		local lanceCF = CFrame.lookAt(startPos, endPos)
		local arm = mkPart(folder, "RedHawkArm", Vector3.new(0.85, 0.85, 2.0), lanceCF, INK_BLACK, Enum.Material.SmoothPlastic, 0.05)
		local fist: BasePart = tryCloneMesh("AAA_TitanFist", folder, Vector3.new(2.8, 2.8, 3.6), lanceCF * CFrame.new(0, 0, -1.5), cFlame, Enum.Material.Neon, 0.04)
			or mkPart(folder, "RedHawkFist", Vector3.one * 2.8, lanceCF * CFrame.new(0, 0, -1.5), cFlame, Enum.Material.Neon, 0.04, Enum.PartType.Ball)
		TweenService:Create(arm, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.65, 0.65, dist),
			CFrame = CFrame.lookAt(startPos:Lerp(endPos, 0.5), endPos),
		}):Play()
		TweenService:Create(fist, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(endPos, endPos + dir),
		}):Play()
		spawnBeam3Tier(folder, startPos, endPos, 0.9, 2.4, cHot, cFlame, cCrim, 0.30, 3)

		-- Beat 3 (0.33s): Crimson-gold explosion burst + flaming shockwave ring + rising ember trail
		task.delay(0.17, function()
			if not folder.Parent then return end
			if arm.Parent then TweenService:Create(arm, TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
			if fist.Parent then fist:Destroy() end
			triggerCameraShake(0.55, 0.26, 3.2)
			spawn3TierOrb(folder, CFrame.new(endPos), 2.4, 13.0, cHot, cFlame, cCrim, 0.44)
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.25, target.Z), 2.2, 12.2, 0.55, cFlame, INK_BLACK, 0.48, "AAA_ImpactCrown")
			local embers = mkPart(folder, "RedHawkEmbers", Vector3.one * 0.2, CFrame.new(endPos), cFlame, Enum.Material.SmoothPlastic, 1)
			emitParticles(embers, ColorSequence.new(cHot, cFlame), NumberSequence.new(0.85, 0.1), NumberRange.new(10, 26), NumberRange.new(0.4, 0.8), 24, 0.9, nil, Vector2.new(140, 140), 2.2, Vector3.new(0, 14, 0))
			emitParticles(embers, ColorSequence.new(INK_BLACK), NumberSequence.new(1.4, 3.2), NumberRange.new(8, 16), NumberRange.new(0.45, 0.8), 12, 0, nil, Vector2.new(120, 120), 2.8, Vector3.new(0, 6, 0))
		end)
	end)
end

-- 13. ZORO — Three-Thousand Worlds (Emerald-violet Conq-Haki aura -> 3 massive intersecting crescent slashes -> twin emerald tornado ribbons)
SKILL_HANDLERS.Zoro = function(folder, origin, target, dir, groundY, _pl)
	local cMint = Color3.fromRGB(224, 255, 232)
	local cEmer = Color3.fromRGB(34, 197, 94)
	local cViol = Color3.fromRGB(107, 33, 168)

	-- Beat 1 (0.00-0.18s): Emerald-violet Conqueror's Haki aura burst
	spawnHollowRing(folder, CFrame.new(origin.X, groundY + 0.2, origin.Z), 1.5, 9.5, 0.5, cEmer, cViol, 0.34, "AAA_AuraCrown")
	for li = 1, 4 do
		local ang = (li / 4) * math.pi * 2
		spawnJaggedLightning(folder, origin + Vector3.new(math.cos(ang) * 4.5, 0.5, math.sin(ang) * 4.5), origin + Vector3.new(0, 4.5, 0), 4, 0.7, 0.24, cMint, cEmer, cViol, 0.24)
	end

	-- Beat 2 (0.18-0.52s): 3 Massive intersecting emerald & dark-violet crescent blade slashes
	task.delay(0.18, function()
		if not folder.Parent then return end
		triggerCameraShake(0.52, 0.28, 2.8)
		local angles = {
			CFrame.Angles(math.rad(16), math.rad(0), math.rad(-32)),
			CFrame.Angles(math.rad(-16), math.rad(28), math.rad(34)),
			CFrame.Angles(math.rad(6), math.rad(-20), math.rad(0)),
		}
		for i = 1, 3 do
			task.delay((i - 1) * 0.075, function()
				if not folder.Parent then return end
				local sCF = CFrame.lookAt(target + Vector3.new(0, 1.4, 0), target + dir + Vector3.new(0, 1.4, 0)) * angles[i]
				spawnSlashArc(folder, sCF, 6.8 + i * 0.6, 0.65, cMint, cEmer, cViol, 0.34, dir * 3.0)
			end)
		end

		-- Beat 3 (0.42s): Twin emerald tornado ribbons spiraling upward
		task.delay(0.24, function()
			if not folder.Parent then return end
			local helix = tryCloneMesh("AAA_HelixVortex", folder, Vector3.new(5.5, 11.5, 5.5), CFrame.new(target.X, groundY + 4.8, target.Z), cEmer, Enum.Material.Neon, 0.22)
			if helix then
				TweenService:Create(helix, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Size = Vector3.new(11.5, 16.0, 11.5),
					CFrame = CFrame.new(target.X, groundY + 7.2, target.Z) * CFrame.Angles(0, math.rad(270), 0),
					Transparency = 1,
				}):Play()
			else
				for ti = 1, 4 do
					spawnHollowRing(folder, CFrame.new(target.X, groundY + ti * 2.2, target.Z), 2.0 + ti * 0.5, 6.5 + ti * 1.4, 0.38, cEmer, cViol, 0.48, nil)
				end
			end
		end)
	end)
end

-- 14. ICHIGO — Getsuga Tensho (Black-orange reiatsu condense -> giant vertical crescent wave cleaving across 3 tiles -> dark-orange sparks & trench)
SKILL_HANDLERS.Ichigo = function(folder, origin, target, dir, groundY, _pl)
	local cHot = Color3.fromRGB(255, 247, 237)
	local cOrange = Color3.fromRGB(249, 115, 22)
	local cInk = Color3.fromRGB(17, 17, 24)
	local startPos = origin + dir * 1.5 + Vector3.new(0, 2.8, 0)
	local endPos = startPos + dir * 20.0 -- 3+ tiles cleave!

	-- Beat 1 (0.00-0.16s): Reiatsu vertical charge along blade stance
	local charge = mkPart(folder, "GetsugaCharge", Vector3.new(0.45, 7.5, 1.4), CFrame.lookAt(startPos, endPos), cInk, Enum.Material.SmoothPlastic, 0.12)
	local chargeRim = mkPart(folder, "GetsugaRim", Vector3.new(0.75, 8.0, 1.8), CFrame.lookAt(startPos, endPos), cOrange, Enum.Material.Neon, 0.32)
	TweenService:Create(charge, TweenInfo.new(0.15, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.65, 9.8, 2.2) }):Play()
	TweenService:Create(chargeRim, TweenInfo.new(0.15, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(1.05, 10.4, 2.6) }):Play()

	-- Beat 2 (0.16-0.58s): Giant vertical crescent energy wave (pitch-black core rimmed with blazing orange-crimson reiatsu!)
	task.delay(0.16, function()
		if not folder.Parent then return end
		if charge.Parent then charge:Destroy() end
		if chargeRim.Parent then chargeRim:Destroy() end
		triggerCameraShake(0.50, 0.26, 3.0)

		local waveCF = CFrame.lookAt(startPos, endPos) * CFrame.Angles(0, 0, math.rad(90))
		spawnSlashArc(folder, waveCF, 6.4, 1.15, cInk, cOrange, cHot, 0.46, dir * 19.5)
		-- Extra pitch-black ink blade spine flying forward for unmistakable Getsuga silhouette
		local spine = mkPart(folder, "GetsugaBlackSpine", Vector3.new(0.55, 11.2, 3.4), CFrame.lookAt(startPos, endPos), cInk, Enum.Material.SmoothPlastic, 0.04)
		local aura = mkPart(folder, "GetsugaOrangeAura", Vector3.new(1.05, 12.0, 4.1), CFrame.lookAt(startPos, endPos), cOrange, Enum.Material.Neon, 0.28)
		TweenService:Create(spine, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(endPos, endPos + dir), Transparency = 1 }):Play()
		TweenService:Create(aura, TweenInfo.new(0.46, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(endPos, endPos + dir), Transparency = 1 }):Play()

		-- Beat 3 (0.34s): Ground trench + trailing dark-orange flame sparks
		local tLen = 19.5
		local tCF = CFrame.lookAt(Vector3.new(startPos.X, groundY + 0.06, startPos.Z) + dir * (tLen * 0.5), Vector3.new(endPos.X, groundY + 0.06, endPos.Z))
		local trench = mkPart(folder, "GetsugaTrench", Vector3.new(1.8, 0.09, tLen), tCF, cInk, Enum.Material.SmoothPlastic, 0.14)
		local trenchGlow = mkPart(folder, "GetsugaTrenchGlow", Vector3.new(0.7, 0.12, tLen * 0.95), tCF, cOrange, Enum.Material.Neon, 0.12)
		TweenService:Create(trench, TweenInfo.new(0.75, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		TweenService:Create(trenchGlow, TweenInfo.new(0.65, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()

		local sparkAnchor = mkPart(folder, "GetsugaSparks", Vector3.one * 0.2, CFrame.new(target), cOrange, Enum.Material.SmoothPlastic, 1)
		emitParticles(sparkAnchor, ColorSequence.new(cHot, cOrange), NumberSequence.new(0.85, 0.1), NumberRange.new(10, 24), NumberRange.new(0.35, 0.65), 20, 0.85, Enum.ParticleOrientation.VelocityParallel, Vector2.new(90, 90), 2.5)
		emitParticles(sparkAnchor, ColorSequence.new(cInk), NumberSequence.new(1.0, 2.2), NumberRange.new(8, 18), NumberRange.new(0.4, 0.7), 12, 0, nil, Vector2.new(90, 90), 2.5)
	end)
end

-- 15. KILLUA — Godspeed: Thunderbolt (Electric blue afterimage zigzags -> forked sky-to-ground cyan lightning pillar -> radial electric cage & sparks)
SKILL_HANDLERS.Killua = function(folder, origin, target, _dir, groundY, _pl)
	local cCyan = Color3.fromRGB(125, 211, 252)
	local cBlue = Color3.fromRGB(29, 78, 216)

	-- Beat 1 (0.00-0.18s): High-speed electric blue afterimage zigzags
	local pts = {
		origin,
		origin:Lerp(target, 0.35) + Vector3.new(2.8, 0.6, -2.2),
		origin:Lerp(target, 0.72) + Vector3.new(-2.6, 0.6, 2.4),
		target + Vector3.new(0, 0.6, 0),
	}
	for i = 1, 3 do
		task.delay((i - 1) * 0.045, function()
			if not folder.Parent then return end
			spawnJaggedLightning(folder, pts[i], pts[i + 1], 4, 0.65, 0.32, PURE_WHITE, cCyan, cBlue, 0.20)
			local ghost = mkPart(folder, "GodspeedGhost", Vector3.new(1.6, 4.2, 1.2), CFrame.new(pts[i + 1] + Vector3.new(0, 1.6, 0)), cCyan, Enum.Material.Neon, 0.35)
			TweenService:Create(ghost, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1, Size = Vector3.new(0.8, 4.6, 0.6) }):Play()
		end)
	end

	-- Beat 2 (0.18-0.54s): Forked sky-to-ground cyan lightning pillar slams target
	task.delay(0.18, function()
		if not folder.Parent then return end
		triggerCameraShake(0.58, 0.25, 3.0)
		local skyTop = Vector3.new(target.X, groundY + 32, target.Z)
		local strikePos = Vector3.new(target.X, groundY + 0.3, target.Z)
		spawnJaggedLightning(folder, skyTop, strikePos, 10, 1.6, 1.25, PURE_WHITE, cCyan, cBlue, 0.42)
		for fi = 1, 4 do
			local ang = (fi / 4) * math.pi * 2 + 0.4
			spawnJaggedLightning(folder, skyTop + Vector3.new(math.cos(ang) * 5.5, -4, math.sin(ang) * 5.5), strikePos + Vector3.new(math.cos(ang) * 3.8, 0, math.sin(ang) * 3.8), 7, 1.3, 0.48, PURE_WHITE, cCyan, cBlue, 0.36)
		end
		spawn3TierOrb(folder, CFrame.new(strikePos + Vector3.new(0, 1.2, 0)), 2.2, 10.5, PURE_WHITE, cCyan, cBlue, 0.36)

		-- Beat 3 (0.36s): Crackling radial electric cage & static spark burst
		spawnHollowRing(folder, CFrame.new(strikePos), 1.8, 11.5, 0.48, cCyan, cBlue, 0.46, nil)
		for ci = 1, 6 do
			local ang1 = (ci / 6) * math.pi * 2
			local ang2 = ((ci + 1) / 6) * math.pi * 2
			local p1 = strikePos + Vector3.new(math.cos(ang1) * 5.8, 0.6, math.sin(ang1) * 5.8)
			local p2 = strikePos + Vector3.new(math.cos(ang2) * 5.8, 3.4, math.sin(ang2) * 5.8)
			spawnJaggedLightning(folder, p1, p2, 4, 0.6, 0.25, PURE_WHITE, cCyan, cBlue, 0.44)
		end
		local sp = mkPart(folder, "StaticSparks", Vector3.one * 0.2, CFrame.new(strikePos + Vector3.new(0, 1.5, 0)), cCyan, Enum.Material.SmoothPlastic, 1)
		emitParticles(sp, ColorSequence.new(PURE_WHITE, cCyan), NumberSequence.new(0.65, 0.08), NumberRange.new(14, 30), NumberRange.new(0.25, 0.55), 24, 0.95, Enum.ParticleOrientation.VelocityParallel, Vector2.new(180, 180), 2.5)
	end)
end

-- 16. KANEKI KEN — Kagune Crimson Rampage (4 glossy black-crimson Rinkaku kagune tentacles unfurl & pierce forward in staggered thrusts -> crimson X-impact flash + dark ash)
SKILL_HANDLERS.KanekiKen = function(folder, origin, target, dir, _groundY, _pl)
	local cTint = Color3.fromRGB(255, 214, 220)
	local cCrim = Color3.fromRGB(220, 38, 38)
	local cInk = Color3.fromRGB(24, 24, 27)

	-- Beat 1 (0.00-0.14s): Rinkaku burst behind caster
	spawn3TierOrb(folder, CFrame.new(origin - dir * 1.2 + Vector3.new(0, 1.2, 0)), 1.2, 5.2, cTint, cCrim, cInk, 0.22)

	-- Beat 2 (0.14-0.52s): 4 Glossy black-crimson Rinkaku tentacles pierce forward in staggered thrusts
	local right = dir:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then right = Vector3.xAxis else right = right.Unit end
	local sideOffsets = {
		right * -2.2 + Vector3.new(0, 2.2, 0),
		right * 2.2 + Vector3.new(0, 2.0, 0),
		right * -1.4 + Vector3.new(0, 0.5, 0),
		right * 1.4 + Vector3.new(0, 0.7, 0),
	}
	for ki = 1, 4 do
		task.delay(0.12 + (ki - 1) * 0.07, function()
			if not folder.Parent then return end
			local p0 = origin + sideOffsets[ki]
			local p1 = target + Vector3.new((math.random() - 0.5) * 1.6, 0.8 + math.random() * 1.4, (math.random() - 0.5) * 1.6)
			local d = p1 - p0
			local len = math.max(3, d.Magnitude)
			local cfStart = CFrame.lookAt(p0, p1)
			local cfMid = CFrame.lookAt(p0:Lerp(p1, 0.5), p1)
			local kagune = tryCloneMesh("AAA_KaguneWhip", folder, Vector3.new(0.8, 0.8, 2.0), cfStart, cCrim, Enum.Material.SmoothPlastic, 0.05)
			if kagune then
				TweenService:Create(kagune, TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Size = Vector3.new(1.1, 1.1, len + 2.5),
					CFrame = cfMid,
				}):Play()
				task.delay(0.18, function()
					if kagune.Parent then TweenService:Create(kagune, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
				end)
			else
				local blade = mkPart(folder, "RinkakuBlade", Vector3.new(0.52, 0.36, 1.8), cfStart, cInk, Enum.Material.SmoothPlastic, 0.02)
				local glow = mkPart(folder, "RinkakuEdge", Vector3.new(0.72, 0.16, 2.0), cfStart, cCrim, Enum.Material.Neon, 0.08)
				TweenService:Create(blade, TweenInfo.new(0.13, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.45, 0.32, len + 2.4), CFrame = cfMid }):Play()
				TweenService:Create(glow, TweenInfo.new(0.13, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.68, 0.16, len + 2.6), CFrame = cfMid }):Play()
				task.delay(0.18, function()
					if blade.Parent then TweenService:Create(blade, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
					if glow.Parent then TweenService:Create(glow, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
				end)
			end
		end)
	end

	-- Beat 3 (0.44s): Crimson X-impact flash + dark ash burst
	task.delay(0.42, function()
		if not folder.Parent then return end
		triggerCameraShake(0.46, 0.22)
		local xCF = CFrame.lookAt(target + Vector3.new(0, 1.5, 0), origin + Vector3.new(0, 1.5, 0))
		for _, rot in ipairs({ 45, -45 }) do
			local bar = mkPart(folder, "CrimsonX", Vector3.new(0.45, 7.5, 0.35), xCF * CFrame.Angles(0, 0, math.rad(rot)), cCrim, Enum.Material.Neon, 0.04)
			local core = mkPart(folder, "CrimsonXCore", Vector3.new(0.20, 7.2, 0.38), xCF * CFrame.Angles(0, 0, math.rad(rot)), cTint, Enum.Material.Neon, 0)
			TweenService:Create(bar, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.1, 11.5, 0.1), Transparency = 1 }):Play()
			TweenService:Create(core, TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, 11.0, 0.05), Transparency = 1 }):Play()
		end
		local ash = mkPart(folder, "KanekiAsh", Vector3.one * 0.2, CFrame.new(target + Vector3.new(0, 1.2, 0)), cInk, Enum.Material.SmoothPlastic, 1)
		emitParticles(ash, ColorSequence.new(cInk), NumberSequence.new(1.0, 2.6), NumberRange.new(8, 20), NumberRange.new(0.4, 0.75), 16, 0, nil, Vector2.new(180, 180), 2.5)
		emitParticles(ash, ColorSequence.new(cTint, cCrim), NumberSequence.new(0.7, 0.1), NumberRange.new(12, 26), NumberRange.new(0.3, 0.6), 18, 0.85, Enum.ParticleOrientation.VelocityParallel, Vector2.new(180, 180), 3.0)
	end)
end

-- 17. SANJI — Diable Jambe: Concasse (Golden-orange friction ignition -> flaming heel-drop spiral descending -> fiery vortex ring & scorching ground flame ring)
SKILL_HANDLERS.Sanji = function(folder, origin, target, _dir, groundY, _pl)
	local cHot = Color3.fromRGB(255, 248, 204)
	local cFlame = Color3.fromRGB(255, 159, 28)
	local cDeep = Color3.fromRGB(194, 65, 12)
	local apex = target + Vector3.new(0, 11.5, 0)
	local landing = Vector3.new(target.X, groundY + 0.3, target.Z)

	-- Beat 1 (0.00-0.18s): Blazing friction ignition swirl at origin
	spawnHollowRing(folder, CFrame.new(origin.X, groundY + 0.25, origin.Z), 1.0, 5.4, 0.36, cFlame, cDeep, 0.25, nil)

	-- Beat 2 (0.16-0.44s): Flaming heel-drop spiral descending steeply onto target
	local heel = mkPart(folder, "DiableHeel", Vector3.one * 1.8, CFrame.new(apex), cHot, Enum.Material.Neon, 0, Enum.PartType.Ball)
	local tr = Instance.new("Trail")
	tr.Color = ColorSequence.new(cHot, cFlame)
	tr.Lifetime = 0.32
	tr.LightEmission = 0.9
	tr.WidthScale = NumberSequence.new(1.3, 0)
	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0.7, 0, 0); a0.Parent = heel
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(-0.7, 0, 0); a1.Parent = heel
	tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Parent = heel

	local sT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - sT) / 0.28, 0, 1)
		local ang = a * math.pi * 5.0
		local r = 2.6 * (1 - a)
		if heel.Parent then
			heel.Position = apex:Lerp(landing, a * a) + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
		end
		if a >= 1 then
			conn:Disconnect()
			if heel.Parent then heel:Destroy() end
			-- Beat 3: Fiery vortex ring + scorching ground flame ring
			if not folder.Parent then return end
			triggerCameraShake(0.50, 0.24, 2.5)
			spawn3TierOrb(folder, CFrame.new(landing + Vector3.new(0, 0.8, 0)), 2.2, 11.0, cHot, cFlame, cDeep, 0.42)
			spawnHollowRing(folder, CFrame.new(landing), 2.2, 12.2, 0.55, cFlame, cDeep, 0.48, "AAA_ImpactCrown")
			spawnHollowRing(folder, CFrame.new(landing + Vector3.new(0, 2.2, 0)), 1.6, 8.8, 0.35, cHot, INK_BLACK, 0.42, "AAA_HelixVortex")
			local embers = mkPart(folder, "SanjiFlames", Vector3.one * 0.2, CFrame.new(landing), cFlame, Enum.Material.SmoothPlastic, 1)
			emitParticles(embers, ColorSequence.new(cHot, cFlame), NumberSequence.new(0.95, 0.1), NumberRange.new(10, 22), NumberRange.new(0.35, 0.7), 22, 0.9, nil, Vector2.new(120, 120), 2.2, Vector3.new(0, 12, 0))
		end
	end)
end

-- 18. ZERO TWO — Strelizia Crimson Lance (Rose-crimson energy lance materializes -> pierces through target -> crimson-pink starburst & rose plasma petals)
SKILL_HANDLERS.ZeroTwo = function(folder, origin, target, dir, groundY, _pl)
	local cBlush = Color3.fromRGB(255, 228, 236)
	local cCrim = Color3.fromRGB(225, 29, 72)
	local cPink = Color3.fromRGB(244, 114, 182)
	local startPos = origin + Vector3.new(0, 1.8, 0)
	local endPos = target + dir * 8.5 + Vector3.new(0, 1.4, 0)
	local cfStart = CFrame.lookAt(startPos, endPos)

	-- Beat 1 (0.00-0.18s): Radiant rose-crimson energy lance materializes
	local lance: BasePart = tryCloneMesh("AAA_AnimeLance", folder, Vector3.new(1.5, 1.5, 11.5), cfStart, cCrim, Enum.Material.Neon, 0.04)
		or mkPart(folder, "StreliziaLance", Vector3.new(0.75, 0.75, 11.0), cfStart, cCrim, Enum.Material.Neon, 0.04)
	local lanceCore = mkPart(folder, "LanceCore", Vector3.new(0.35, 0.35, 11.4), cfStart, cBlush, Enum.Material.Neon, 0)
	spawnHollowRing(folder, cfStart * CFrame.Angles(math.rad(90), 0, 0), 0.6, 5.2, 0.32, cPink, cCrim, 0.24, nil)

	-- Beat 2 (0.18-0.44s): Lance pierces straight through target
	task.delay(0.18, function()
		if not folder.Parent then return end
		local cfEnd = CFrame.lookAt(endPos, endPos + dir)
		TweenService:Create(lance, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = cfEnd, Transparency = 1 }):Play()
		TweenService:Create(lanceCore, TweenInfo.new(0.20, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = cfEnd, Transparency = 1 }):Play()
		spawnBeam3Tier(folder, startPos, endPos, 0.85, 2.2, cBlush, cCrim, cPink, 0.32, 3)

		-- Beat 3 (0.32s): Blooming crimson-pink starburst shockwave + drifting rose plasma petals
		task.delay(0.14, function()
			if not folder.Parent then return end
			triggerCameraShake(0.42, 0.20)
			spawn3TierOrb(folder, CFrame.new(target + Vector3.new(0, 1.4, 0)), 2.0, 11.5, cBlush, cCrim, cPink, 0.44)
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.24, target.Z), 1.8, 12.0, 0.45, cPink, cCrim, 0.48, "AAA_ImpactCrown")
			local petals = mkPart(folder, "RosePetals", Vector3.one * 0.2, CFrame.new(target + Vector3.new(0, 2.0, 0)), cPink, Enum.Material.SmoothPlastic, 1)
			emitParticles(petals, ColorSequence.new(cBlush, cPink), NumberSequence.new(0.75, 0.2), NumberRange.new(6, 18), NumberRange.new(0.55, 1.0), 26, 0.75, nil, Vector2.new(180, 180), 3.2, Vector3.new(0, -4, 0), "Canon_SakuraPetal")
		end)
	end)
end

-- 19. GENOS — Incineration Cannon (Twin golden palm vents charge -> superheated thermal flame-beam across 3 tiles + glowing heat rings & roaring ember cone)
SKILL_HANDLERS.Genos = function(folder, origin, target, dir, groundY, _pl)
	local cOrange = Color3.fromRGB(251, 146, 60)
	local cDeep = Color3.fromRGB(185, 28, 28)
	local muzzle = origin + dir * 1.6 + Vector3.new(0, 0.9, 0)
	local endPos = muzzle + dir * 21.0 -- 3+ tiles thermal blast!

	-- Beat 1 (0.00-0.20s): Twin glowing golden cyborg palm vents charge
	local right = dir:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then right = Vector3.xAxis else right = right.Unit end
	for _, s in ipairs({ -1, 1 }) do
		local vent = mkPart(folder, "PalmVent", Vector3.one * 0.6, CFrame.new(muzzle + right * (s * 0.9)), PURE_WHITE, Enum.Material.Neon, 0, Enum.PartType.Ball)
		TweenService:Create(vent, TweenInfo.new(0.19, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 2.2, Color = cOrange }):Play()
		task.delay(0.20, function() if vent.Parent then vent:Destroy() end end)
	end
	spawnHollowRing(folder, CFrame.lookAt(muzzle, endPos) * CFrame.Angles(math.rad(90), 0, 0), 4.2, 0.8, 0.35, cOrange, cDeep, 0.19, nil)

	-- Beat 2 (0.20-0.68s): Superheated thermal flame-beam + 4 glowing heat rings & roaring ember cone
	task.delay(0.20, function()
		if not folder.Parent then return end
		triggerCameraShake(0.56, 0.34, 3.8)
		spawnBeam3Tier(folder, muzzle, endPos, 2.0, 4.6, PURE_WHITE, cOrange, cDeep, 0.50, 4)

		local coneAnchor = mkPart(folder, "EmberCone", Vector3.one * 0.2, CFrame.lookAt(muzzle, endPos), cOrange, Enum.Material.SmoothPlastic, 1)
		emitParticles(coneAnchor, ColorSequence.new(PURE_WHITE, cOrange), NumberSequence.new(1.1, 0.15), NumberRange.new(28, 52), NumberRange.new(0.3, 0.55), 32, 0.95, Enum.ParticleOrientation.VelocityParallel, Vector2.new(22, 22), 1.8, Vector3.new(0, 4, 0))

		-- Beat 3 (0.48s): Superheated ground scorch track & billowing dark smoke
		local tCF = CFrame.lookAt(Vector3.new(muzzle.X, groundY + 0.06, muzzle.Z) + dir * 10.5, Vector3.new(endPos.X, groundY + 0.06, endPos.Z))
		local track = mkPart(folder, "ThermalScorch", Vector3.new(3.8, 0.08, 21.0), tCF, INK_BLACK, Enum.Material.SmoothPlastic, 0.22)
		local glow = mkPart(folder, "ThermalGlow", Vector3.new(1.6, 0.11, 20.0), tCF, cOrange, Enum.Material.Neon, 0.18)
		TweenService:Create(track, TweenInfo.new(0.85, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		TweenService:Create(glow, TweenInfo.new(0.68, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
	end)
end

-- 20. CHOSO — Piercing Blood (Compressed blood sphere condenses -> razor-thin supersonic blood laser + sonic Mach rings -> crimson splatter burst)
SKILL_HANDLERS.Choso = function(folder, origin, target, dir, _groundY, _pl)
	local cHot = Color3.fromRGB(255, 228, 230)
	local cBlood = Color3.fromRGB(190, 18, 60)
	local cDark = Color3.fromRGB(76, 5, 25)
	local muzzle = origin + dir * 1.4 + Vector3.new(0, 1.0, 0)
	local endPos = muzzle + dir * 24.0

	-- Beat 1 (0.00-0.20s): Compressed crimson blood sphere condenses
	local orb = mkPart(folder, "BloodCompress", Vector3.one * 3.4, CFrame.new(muzzle), cBlood, Enum.Material.Neon, 0.1, Enum.PartType.Ball)
	local orbInk = mkPart(folder, "BloodCompressInk", Vector3.one * 4.0, CFrame.new(muzzle), cDark, Enum.Material.SmoothPlastic, 0.32, Enum.PartType.Ball)
	TweenService:Create(orb, TweenInfo.new(0.19, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Size = Vector3.one * 0.45, Color = cHot }):Play()
	TweenService:Create(orbInk, TweenInfo.new(0.19, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Size = Vector3.one * 0.65, Transparency = 1 }):Play()

	-- Beat 2 (0.20-0.52s): Razor-thin supersonic pressurized blood laser + 5 crisp sonic Mach rings
	task.delay(0.20, function()
		if not folder.Parent then return end
		if orb.Parent then orb:Destroy() end
		triggerCameraShake(0.42, 0.18, 2.2)
		spawnBeam3Tier(folder, muzzle, endPos, 0.42, 1.15, cHot, cBlood, cDark, 0.34, 0)
		for ri = 1, 5 do
			task.delay((ri - 1) * 0.025, function()
				if not folder.Parent then return end
				local p = muzzle + dir * (ri * 4.2)
				spawnHollowRing(folder, CFrame.lookAt(p, endPos) * CFrame.Angles(math.rad(90), 0, 0), 0.5, 4.2, 0.24, cHot:Lerp(cBlood, 0.45), cDark, 0.32, "AAA_MachRing")
			end)
		end

		-- Beat 3 (0.30s): High-velocity crimson splatter burst
		task.delay(0.08, function()
			if not folder.Parent then return end
			local splat = mkPart(folder, "BloodSplatter", Vector3.one * 0.2, CFrame.new(target + Vector3.new(0, 1.2, 0)), cBlood, Enum.Material.SmoothPlastic, 1)
			emitParticles(splat, ColorSequence.new(cHot, cBlood), NumberSequence.new(0.75, 0.1), NumberRange.new(16, 36), NumberRange.new(0.25, 0.55), 24, 0.65, Enum.ParticleOrientation.VelocityParallel, Vector2.new(120, 120), 2.6, Vector3.new(0, -18, 0))
			emitParticles(splat, ColorSequence.new(cDark), NumberSequence.new(0.65, 0.15), NumberRange.new(10, 24), NumberRange.new(0.3, 0.6), 16, 0, nil, Vector2.new(140, 140), 2.4, Vector3.new(0, -18, 0))
		end)
	end)
end

-- 21. SAKURA — Cherry Blossom Impact (Pink-chakra fist slam -> radial shattered stone crater + sakura petal vortex + emerald-pink healing wave over Allies)
SKILL_HANDLERS.Sakura = function(folder, origin, target, _dir, groundY, _pl)
	local cBlush = Color3.fromRGB(255, 240, 246)
	local cPink = Color3.fromRGB(244, 114, 182)
	local cHeal = Color3.fromRGB(74, 222, 128)
	local impactPos = Vector3.new(target.X, groundY + 0.15, target.Z)

	-- Beat 1 (0.00-0.18s): Pink chakra fist charge
	spawn3TierOrb(folder, CFrame.new(origin + Vector3.new(0, 2.2, 0)), 0.8, 3.8, cBlush, cPink, Color3.fromRGB(131, 24, 67), 0.18)

	-- Beat 2 (0.18-0.52s): Pink-chakra fist slams ground -> radial shattered stone crater ring + debris
	task.delay(0.18, function()
		if not folder.Parent then return end
		triggerCameraShake(0.62, 0.28, 3.2)
		spawn3TierOrb(folder, CFrame.new(impactPos + Vector3.new(0, 0.8, 0)), 2.2, 11.5, cBlush, cPink, Color3.fromRGB(80, 22, 48), 0.38)
		spawnHollowRing(folder, CFrame.new(impactPos), 2.0, 12.5, 0.65, cPink, INK_BLACK, 0.48, "AAA_CraterRim")

		-- 8 Shattered radial stone crater slabs
		for ci = 1, 8 do
			local ang = (ci / 8) * math.pi * 2
			local slabPos = impactPos + Vector3.new(math.cos(ang) * 4.8, 0.35, math.sin(ang) * 4.8)
			local slab = mkPart(folder, "CraterSlab", Vector3.new(2.2, 0.75, 2.6), CFrame.new(slabPos) * CFrame.Angles(0, -ang, math.rad(-26)), Color3.fromRGB(115, 108, 102), Enum.Material.Slate, 0.04)
			task.delay(0.45, function()
				if slab.Parent then TweenService:Create(slab, TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1, Position = slabPos - Vector3.new(0, 1.0, 0) }):Play() end
			end)
		end
		spawnBallisticDebris(folder, impactPos, 8, 8.5, 6.5, 0.9, Color3.fromRGB(108, 102, 96), Enum.Material.Slate, 0.70)

		-- Beat 3 (0.36s): Rising sakura petal vortex + gentle emerald-pink healing wave sweeping over Allies (centered near origin)
		task.delay(0.18, function()
			if not folder.Parent then return end
			local petals = mkPart(folder, "SakuraVortex", Vector3.one * 0.2, CFrame.new(impactPos + Vector3.new(0, 1.0, 0)), cPink, Enum.Material.SmoothPlastic, 1)
			emitParticles(petals, ColorSequence.new(cBlush, cPink), NumberSequence.new(0.8, 0.2), NumberRange.new(8, 18), NumberRange.new(0.6, 1.0), 30, 0.7, nil, Vector2.new(120, 120), 2.5, Vector3.new(0, 8, 0), "Canon_SakuraPetal")
			spawnHollowRing(folder, CFrame.new(origin.X, groundY + 0.35, origin.Z), 1.8, 15.0, 0.42, cHeal, cPink, 0.58, nil)
		end)
	end)
end

-- 22. NEJI — Eight Trigrams: 64 Palms (Pale-blue Bagua trigrams floor sigil -> 8 rapid blue-white palm bursts -> spiraling air-palm shockwave push)
SKILL_HANDLERS.Neji = function(folder, origin, target, dir, groundY, _pl)
	local cPale = Color3.fromRGB(147, 197, 253)
	local cBlue = Color3.fromRGB(59, 130, 246)
	local floorPos = Vector3.new(target.X, groundY, target.Z)

	-- Beat 1 (0.00-0.20s): Crisp glowing pale-blue Bagua trigrams floor sigil rotates beneath target
	spawnGroundSigil(folder, floorPos, 9.2, cPale, Color3.fromRGB(18, 32, 62), 8, 2.4, 1.0)

	-- Beat 2 (0.18-0.54s): 8 Rapid blue-white gentle-fist palm bursts
	task.delay(0.18, function()
		if not folder.Parent then return end
		for pi = 1, 8 do
			task.delay((pi - 1) * 0.044, function()
				if not folder.Parent then return end
				local off = Vector3.new((math.random() - 0.5) * 4.2, 0.8 + math.random() * 2.8, (math.random() - 0.5) * 4.2)
				local pCF = CFrame.lookAt(target + off, origin + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.rad(90), 0, 0)
				spawnHollowRing(folder, pCF, 0.4, 3.2, 0.22, PURE_WHITE, cBlue, 0.22, nil)
				local flash = mkPart(folder, "PalmFlash", Vector3.one * 1.1, CFrame.new(target + off), PURE_WHITE, Enum.Material.Neon, 0, Enum.PartType.Ball)
				TweenService:Create(flash, TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 2.6, Transparency = 1 }):Play()
			end)
		end

		-- Beat 3 (0.56s): Spiraling air-palm shockwave push
		task.delay(0.38, function()
			if not folder.Parent then return end
			triggerCameraShake(0.42, 0.20)
			local pushStart = target - dir * 1.2 + Vector3.new(0, 1.4, 0)
			local pushEnd = target + dir * 10.5 + Vector3.new(0, 1.4, 0)
			for ri = 1, 3 do
				local rPos = pushStart:Lerp(pushEnd, ri / 3)
				spawnHollowRing(folder, CFrame.lookAt(rPos, pushEnd) * CFrame.Angles(math.rad(90), 0, 0), 1.4, 6.4 + ri * 1.2, 0.4, cPale, cBlue, 0.40, "AAA_MachRing")
			end
		end)
	end)
end

-- 23. GON — Jajanken: Rock (Blazing golden-amber Nen aura + emerald wind rings -> explosive point-blank golden impact dome + flying dust & rock sparks)
SKILL_HANDLERS.Gon = function(folder, origin, target, _dir, groundY, _pl)
	local cHot = Color3.fromRGB(255, 253, 224)
	local cGold = Color3.fromRGB(250, 204, 21)
	local cEmer = Color3.fromRGB(34, 197, 94)
	local fistPos = origin + Vector3.new(0, 1.2, 0)

	-- Beat 1 (0.00-0.24s): Blazing golden-amber Nen aura erupts around fist with emerald wind rings
	local nenCore = mkPart(folder, "NenCore", Vector3.one * 0.9, CFrame.new(fistPos), cHot, Enum.Material.Neon, 0, Enum.PartType.Ball)
	local nenAura = mkPart(folder, "NenAura", Vector3.one * 1.8, CFrame.new(fistPos), cGold, Enum.Material.Neon, 0.22, Enum.PartType.Ball)
	TweenService:Create(nenCore, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 2.8 }):Play()
	TweenService:Create(nenAura, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 5.2 }):Play()
	spawnHollowRing(folder, CFrame.new(origin.X, groundY + 0.3, origin.Z), 5.6, 1.2, 0.34, cEmer, cGold, 0.24, nil)
	spawnHollowRing(folder, CFrame.new(origin.X, groundY + 1.6, origin.Z), 4.2, 0.9, 0.28, cGold, cEmer, 0.24, nil)

	-- Beat 2 (0.24-0.52s): Explosive point-blank golden impact dome
	task.delay(0.24, function()
		if not folder.Parent then return end
		if nenCore.Parent then nenCore:Destroy() end
		if nenAura.Parent then nenAura:Destroy() end
		triggerCameraShake(0.60, 0.26, 3.6)
		spawn3TierOrb(folder, CFrame.new(target + Vector3.new(0, 1.2, 0)), 2.5, 13.5, cHot, cGold, Color3.fromRGB(120, 62, 12), 0.44)
		spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.22, target.Z), 2.0, 12.6, 0.56, cGold, cEmer, 0.48, "AAA_ImpactCrown")

		-- Beat 3: Flying dust & rock sparks
		spawnBallisticDebris(folder, Vector3.new(target.X, groundY + 0.4, target.Z), 9, 8.2, 6.0, 0.8, Color3.fromRGB(110, 98, 84), Enum.Material.Slate, 0.68)
		local sp = mkPart(folder, "RockSparks", Vector3.one * 0.2, CFrame.new(target + Vector3.new(0, 1.0, 0)), cGold, Enum.Material.SmoothPlastic, 1)
		emitParticles(sp, ColorSequence.new(cHot, cGold), NumberSequence.new(0.85, 0.1), NumberRange.new(12, 28), NumberRange.new(0.3, 0.65), 22, 0.9, Enum.ParticleOrientation.VelocityParallel, Vector2.new(160, 160), 2.6)
	end)
end

-- 24. BULMA — Capsule Corp Plasma Strike (Holo-target lock-on reticle -> orbital cyan-pink plasma capsule bolt drops from sky -> sci-fi electric shockwave & digital sparks)
SKILL_HANDLERS.Bulma = function(folder, _origin, target, _dir, groundY, _pl)
	local cIce = Color3.fromRGB(224, 242, 254)
	local cCyan = Color3.fromRGB(56, 189, 248)
	local cPink = Color3.fromRGB(236, 72, 153)
	local groundPos = Vector3.new(target.X, groundY + 0.12, target.Z)
	local skyPos = groundPos + Vector3.new(0, 34, 0)

	-- Beat 1 (0.00-0.24s): Holo-target lock-on reticle paints target
	spawnGroundSigil(folder, groundPos, 6.2, cCyan, Color3.fromRGB(16, 28, 52), 4, 3.2, 0.58)
	spawnHollowRing(folder, CFrame.new(groundPos + Vector3.new(0, 0.2, 0)), 7.2, 2.2, 0.26, cPink, cCyan, 0.24, nil)

	-- Beat 2 (0.24-0.46s): Orbital cyan-pink plasma capsule bolt drops from above
	task.delay(0.24, function()
		if not folder.Parent then return end
		local cap = mkPart(folder, "CapsuleBolt", Vector3.new(1.5, 4.4, 1.5), CFrame.new(skyPos), cIce, Enum.Material.Neon, 0, Enum.PartType.Cylinder)
		cap.CFrame = CFrame.new(skyPos) * CFrame.Angles(0, 0, math.rad(90))
		TweenService:Create(cap, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { CFrame = CFrame.new(groundPos) * CFrame.Angles(0, 0, math.rad(90)) }):Play()
		spawnBeam3Tier(folder, skyPos, groundPos, 1.1, 2.6, cIce, cCyan, cPink, 0.34, 3)

		-- Beat 3 (0.42s): Sci-fi electric shockwave ring & digital sparks
		task.delay(0.18, function()
			if not folder.Parent then return end
			if cap.Parent then cap:Destroy() end
			triggerCameraShake(0.45, 0.22, 2.4)
			spawn3TierOrb(folder, CFrame.new(groundPos + Vector3.new(0, 1.0, 0)), 2.0, 11.2, cIce, cCyan, cPink, 0.40)
			spawnHollowRing(folder, CFrame.new(groundPos), 2.0, 12.2, 0.42, cCyan, cPink, 0.46, nil)
			-- Floating digital holo cubes
			for di = 1, 8 do
				local ang = (di / 8) * math.pi * 2
				local cube = mkPart(folder, "HoloPixel", Vector3.one * 0.55, CFrame.new(groundPos + Vector3.new(math.cos(ang) * 2.2, 1.0, math.sin(ang) * 2.2)), if di % 2 == 0 then cCyan else cPink, Enum.Material.Neon, 0.08)
				TweenService:Create(cube, TweenInfo.new(0.52, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Position = groundPos + Vector3.new(math.cos(ang) * 8.2, 4.5 + (di % 3), math.sin(ang) * 8.2),
					CFrame = CFrame.new(groundPos + Vector3.new(math.cos(ang) * 8.2, 4.5 + (di % 3), math.sin(ang) * 8.2)) * CFrame.Angles(2, 2, 0),
					Transparency = 1,
				}):Play()
			end
		end)
	end)
end

-- 25. CHOPPER — Rumble Guard Heal (Soft emerald-pink sakura medical dome over Allies + floating healing crosses & petals + bouncy golden impact wave on enemy)
SKILL_HANDLERS.Chopper = function(folder, origin, target, _dir, groundY, _pl)
	local cBlush = Color3.fromRGB(255, 241, 242)
	local cEmer = Color3.fromRGB(74, 222, 128)
	local cPink = Color3.fromRGB(244, 114, 182)
	local cGold = Color3.fromRGB(250, 204, 21)
	local allyPos = Vector3.new(origin.X, groundY + 0.2, origin.Z)

	-- Beat 1 (0.00-0.18s): Warm golden Rumble chime ring
	spawnHollowRing(folder, CFrame.new(allyPos), 1.0, 6.5, 0.34, cGold, cPink, 0.26, nil)

	-- Beat 2 (0.16-0.72s): Soft glowing emerald-pink sakura medical dome blossoms over Allies + floating healing crosses
	task.delay(0.14, function()
		if not folder.Parent then return end
		local dome = mkPart(folder, "MedicalDome", Vector3.one * 3.0, CFrame.new(allyPos + Vector3.new(0, 1.0, 0)), cEmer, Enum.Material.ForceField, 0.25, Enum.PartType.Ball)
		local domeInner = mkPart(folder, "MedicalGlow", Vector3.one * 2.5, CFrame.new(allyPos + Vector3.new(0, 1.0, 0)), cPink, Enum.Material.Neon, 0.65, Enum.PartType.Ball)
		TweenService:Create(dome, TweenInfo.new(0.58, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 18.0, Transparency = 1 }):Play()
		TweenService:Create(domeInner, TweenInfo.new(0.54, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 15.0, Transparency = 1 }):Play()

		-- 6 Floating 3D Healing Crosses (+) rising gently
		for ci = 1, 6 do
			local ang = (ci / 6) * math.pi * 2
			local cPos = allyPos + Vector3.new(math.cos(ang) * 4.5, 1.2 + (ci % 2), math.sin(ang) * 4.5)
			local vBar = mkPart(folder, "HealCrossV", Vector3.new(0.26, 1.2, 0.26), CFrame.new(cPos), cEmer, Enum.Material.Neon, 0.05)
			local hBar = mkPart(folder, "HealCrossH", Vector3.new(1.2, 0.26, 0.26), CFrame.new(cPos), cEmer, Enum.Material.Neon, 0.05)
			local endY = cPos + Vector3.new(0, 5.2, 0)
			TweenService:Create(vBar, TweenInfo.new(0.70, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = endY, Transparency = 1 }):Play()
			TweenService:Create(hBar, TweenInfo.new(0.70, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = endY, Transparency = 1 }):Play()
		end
		local petals = mkPart(folder, "ChopperPetals", Vector3.one * 0.2, CFrame.new(allyPos + Vector3.new(0, 2.0, 0)), cPink, Enum.Material.SmoothPlastic, 1)
		emitParticles(petals, ColorSequence.new(cBlush, cPink), NumberSequence.new(0.7, 0.15), NumberRange.new(6, 14), NumberRange.new(0.6, 1.0), 26, 0.7, nil, Vector2.new(140, 140), 2.5, Vector3.new(0, 6, 0), "Canon_SakuraPetal")

		-- Beat 3 (0.32s): Bouncy golden impact wave on nearest enemy
		task.delay(0.18, function()
			if not folder.Parent then return end
			spawn3TierOrb(folder, CFrame.new(target + Vector3.new(0, 1.2, 0)), 1.6, 8.2, cBlush, cGold, cPink, 0.38)
			spawnHollowRing(folder, CFrame.new(target.X, groundY + 0.25, target.Z), 1.4, 8.8, 0.42, cGold, cEmer, 0.40, nil)
		end)
	end)
end

-- 26. MR SATAN — Dynamite Kick & Present Bomb (Bouncing gold-red gift bomb toss -> comic star-burst explosion + Billboard "BOOM!" + cartoon dust puff & star sparks)
SKILL_HANDLERS.MrSatan = function(folder, origin, target, _dir, groundY, _pl)
	local cYel = Color3.fromRGB(254, 240, 138)
	local cOrg = Color3.fromRGB(249, 115, 22)
	local cRed = Color3.fromRGB(220, 38, 38)
	local p0 = origin + Vector3.new(0, 2.0, 0)
	local p1 = Vector3.new(target.X, groundY + 1.0, target.Z)

	-- Beat 1 (0.00-0.28s): Bouncing flashy gold-red gift bomb toss
	local gift = mkPart(folder, "PresentBomb", Vector3.new(1.7, 1.7, 1.7), CFrame.new(p0), cRed, Enum.Material.SmoothPlastic, 0)
	local ribA = mkPart(folder, "RibbonA", Vector3.new(1.82, 1.82, 0.35), CFrame.new(p0), cYel, Enum.Material.Neon, 0)
	local ribB = mkPart(folder, "RibbonB", Vector3.new(0.35, 1.82, 1.82), CFrame.new(p0), cYel, Enum.Material.Neon, 0)

	local sT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - sT) / 0.28, 0, 1)
		local base = p0:Lerp(p1, a)
		local yArc = 4 * 5.2 * a * (1 - a)
		local cf = CFrame.new(base.X, base.Y + yArc, base.Z) * CFrame.Angles(a * 7, a * 5, 0)
		if gift.Parent then gift.CFrame = cf end
		if ribA.Parent then ribA.CFrame = cf end
		if ribB.Parent then ribB.CFrame = cf end
		if a >= 1 then
			conn:Disconnect()
			if gift.Parent then gift:Destroy() end
			if ribA.Parent then ribA:Destroy() end
			if ribB.Parent then ribB:Destroy() end
			if not folder.Parent then return end

			-- Beat 2: Dramatic comic star-burst explosion + Billboard "BOOM!"
			triggerCameraShake(0.50, 0.24, 2.6)
			spawn3TierOrb(folder, CFrame.new(p1 + Vector3.new(0, 0.8, 0)), 2.2, 11.5, cYel, cOrg, cRed, 0.42)
			for si = 1, 8 do
				local ang = (si / 8) * math.pi * 2
				local spike = mkPart(folder, "ComicStarSpike", Vector3.new(0.75, 0.75, 2.0), CFrame.new(p1 + Vector3.new(0, 1.2, 0)) * CFrame.Angles(math.rad((si % 3 - 1) * 35), ang, 0), if si % 2 == 0 then cYel else cOrg, Enum.Material.Neon, 0.04)
				TweenService:Create(spike, TweenInfo.new(0.36, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Size = Vector3.new(0.25, 0.25, 10.5),
					CFrame = CFrame.new(p1 + Vector3.new(math.cos(ang) * 4.5, 2.4, math.sin(ang) * 4.5)) * CFrame.Angles(math.rad((si % 3 - 1) * 35), ang, 0),
					Transparency = 1,
				}):Play()
			end

			-- Comic Billboard "BOOM!"
			local bAnchor = mkPart(folder, "ComicBoomAnchor", Vector3.one * 0.2, CFrame.new(p1 + Vector3.new(0, 3.2, 0)), cYel, Enum.Material.SmoothPlastic, 1)
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(180, 72)
			bb.AlwaysOnTop = true
			bb.Parent = bAnchor
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
			lbl.Text = "BOOM!"
			lbl.TextSize = 36
			lbl.TextColor3 = cYel
			lbl.TextStrokeColor3 = Color3.fromRGB(18, 12, 12)
			lbl.TextStrokeTransparency = 0
			lbl.Parent = bb
			TweenService:Create(bAnchor, TweenInfo.new(0.72, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = p1 + Vector3.new(0, 7.6, 0) }):Play()
			task.delay(0.32, function()
				if lbl.Parent then TweenService:Create(lbl, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end
			end)

			-- Beat 3: Cartoon dust cloud puffs + golden star sparks
			for ci = 1, 6 do
				local ang = (ci / 6) * math.pi * 2
				local puff = mkPart(folder, "CartoonPuff", Vector3.one * 2.2, CFrame.new(p1 + Vector3.new(math.cos(ang) * 1.5, 1.0, math.sin(ang) * 1.5)), Color3.fromRGB(238, 234, 228), Enum.Material.SmoothPlastic, 0.12, Enum.PartType.Ball)
				TweenService:Create(puff, TweenInfo.new(0.62, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Position = p1 + Vector3.new(math.cos(ang) * 7.2, 3.4 + (ci % 2) * 1.6, math.sin(ang) * 7.2),
					Size = Vector3.one * 4.8,
					Transparency = 1,
				}):Play()
			end
			local sparks = mkPart(folder, "StarSparks", Vector3.one * 0.2, CFrame.new(p1 + Vector3.new(0, 1.5, 0)), cYel, Enum.Material.SmoothPlastic, 1)
			emitParticles(sparks, ColorSequence.new(cYel, cOrg), NumberSequence.new(0.85, 0.1), NumberRange.new(12, 28), NumberRange.new(0.4, 0.75), 24, 0.9, nil, Vector2.new(180, 180), 2.5)
		end
	end)
end

-- ============================================================================
-- 4. NORMALIZED CASE-INSENSITIVE LOOKUP TABLE (ALL 26 LIVE UNITS + ALIASES)
-- ============================================================================
local CANONICAL_LIST: { string } = {
	"Saitama", "Gojo", "Sukuna", "Goku", "Aizen", "Muzan", "Dio", "Vegeta",
	"Akainu", "Garou", "MajinBuu", "Luffy", "Zoro", "Ichigo", "Killua",
	"KanekiKen", "Sanji", "ZeroTwo", "Genos", "Choso", "Sakura", "Neji",
	"Gon", "Bulma", "Chopper", "MrSatan",
}

local function normalizeId(raw: string): string
	return string.lower((string.gsub(raw, "[^%w]", "")))
end

local ALIAS_TO_CANON: { [string]: string } = {}
for _, canon in ipairs(CANONICAL_LIST) do
	ALIAS_TO_CANON[normalizeId(canon)] = canon
end

local EXTRA_ALIASES: { [string]: string } = {
	-- Prefixed IDs, display names, & short aliases
	opmsaitama = "Saitama",
	onepunchman = "Saitama",
	capedbaldy = "Saitama",
	jjkgojo = "Gojo",
	gojosatoru = "Gojo",
	satorugojo = "Gojo",
	jjksukuna = "Sukuna",
	ryomensukuna = "Sukuna",
	sukunaryomen = "Sukuna",
	dbgoku = "Goku",
	songoku = "Goku",
	bleachaizen = "Aizen",
	sosukeaizen = "Aizen",
	aizensosuke = "Aizen",
	knymuzan = "Muzan",
	muzankibutsuji = "Muzan",
	kibutsujimuzan = "Muzan",
	jojodio = "Dio",
	diobrando = "Dio",
	dbvegeta = "Vegeta",
	opakainu = "Akainu",
	sakazuki = "Akainu",
	opmgarou = "Garou",
	cosmicgarou = "Garou",
	dbmajinbuu = "MajinBuu",
	buu = "MajinBuu",
	kidbuu = "MajinBuu",
	opluffy = "Luffy",
	monkeydluffy = "Luffy",
	opzoro = "Zoro",
	roronoazoro = "Zoro",
	bleachichigo = "Ichigo",
	ichigokurosaki = "Ichigo",
	hxhkillua = "Killua",
	killuazoldyck = "Killua",
	tgkaneki = "KanekiKen",
	tgkanekiken = "KanekiKen",
	kaneki = "KanekiKen",
	kenkaneki = "KanekiKen",
	opsanji = "Sanji",
	vinsmokesanji = "Sanji",
	ditfzerotwo = "ZeroTwo",
	["02"] = "ZeroTwo",
	code002 = "ZeroTwo",
	opmgenos = "Genos",
	jjkchoso = "Choso",
	narutosakura = "Sakura",
	sakuraharuno = "Sakura",
	narutoneji = "Neji",
	nejihyuga = "Neji",
	hxhgon = "Gon",
	gonfreecss = "Gon",
	dbbulma = "Bulma",
	opchopper = "Chopper",
	tonytonychopper = "Chopper",
	dbmrsatan = "MrSatan",
	hercule = "MrSatan",
	satan = "MrSatan",
}

for k, v in pairs(EXTRA_ALIASES) do
	ALIAS_TO_CANON[k] = v
end

local function resolveCanonicalId(unitId: string?): string?
	if type(unitId) ~= "string" or unitId == "" then
		return nil
	end
	local norm = normalizeId(unitId)
	local direct = ALIAS_TO_CANON[norm]
	if direct then
		return direct
	end
	-- Safe substring fallback for Evo/skin suffixes (e.g., "DB_Goku_Evo", "Saitama_Serious")
	for _, canon in ipairs(CANONICAL_LIST) do
		local cNorm = normalizeId(canon)
		if string.find(norm, cNorm, 1, true) then
			return canon
		end
	end
	return nil
end

-- ============================================================================
-- 5. PUBLIC API
-- ============================================================================
function Roster26Skills.HasSkill(unitId: string): boolean
	return resolveCanonicalId(unitId) ~= nil
end

function Roster26Skills.List(): { string }
	return table.clone(CANONICAL_LIST)
end

function Roster26Skills.Play(unitId: string, payload: SkillPayload): boolean
	local canon = resolveCanonicalId(unitId)
	if not canon then
		return false
	end
	local handler = SKILL_HANDLERS[canon]
	if not handler then
		return false
	end
	local origin = if typeof(payload.Origin) == "Vector3" then payload.Origin else Vector3.zero
	local target = if typeof(payload.Target) == "Vector3" then payload.Target else origin + Vector3.new(8, 0, 0)
	local dir = horizontalDir(origin, target, payload.FacingDir)
	local groundY = resolveGroundY(target)
	local folder = createSkillFolder(canon, 1.85)
	task.spawn(function()
		local ok, err = pcall(handler, folder, origin, target, dir, groundY, payload)
		if not ok then
			warn("[Roster26Skills] Skill VFX error for " .. canon .. ": " .. tostring(err))
		end
	end)
	return true
end

return Roster26Skills
