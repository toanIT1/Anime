--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.VFXToolkit)

local UnitSkillVFXEngine = {}

UnitSkillVFXEngine.GOJO_SKILL_DURATION = 4.00

local SKILL_DURATIONS: { [string]: number } = {
	JJK_Gojo = 4.00,
	JJK_Gojo_Evo = 3.80,
	JJK_Gojo_Evo2 = 5.80,
	DB_Goku = 4.00,
}

export type R15SkillPose = {
	Root: CFrame,
	Waist: CFrame,
	Neck: CFrame,
	LeftShoulder: CFrame,
	RightShoulder: CFrame,
	LeftElbow: CFrame,
	RightElbow: CFrame,
	LeftWrist: CFrame,
	RightWrist: CFrame,
	LeftHip: CFrame,
	RightHip: CFrame,
	LeftKnee: CFrame,
	RightKnee: CFrame,
	LeftAnkle: CFrame,
	RightAnkle: CFrame,
}

export type GojoVFXContext = {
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

type ShaderOrbHandle = {
	Model: Model,
	Root: Part,
	SetCFrame: (self: ShaderOrbHandle, cf: CFrame, dt: number, scaleMult: number?) -> (),
	Destroy: (self: ShaderOrbHandle) -> (),
}

type FloatingRockRef = {
	Part: BasePart,
	Angle: number,
	Radius: number,
	BaseYOffset: number,
	SpinSpeed: number,
	TargetHeight: number,
	RotVel: Vector3,
	Blasted: boolean,
}

export type SkillModuleSpec = {
	UnitId: string?,
	UnitIds: { string }?,
	Duration: number?,
	ComputePose: (unitId: string, elapsed: number, dur: number, rigScale: number) -> (R15SkillPose, number, number),
	PlayVFX: (ctx: GojoVFXContext) -> (),
}

local GOJO_UNIT_IDS: { [string]: boolean } = {
	JJK_Gojo = true,
	JJK_Gojo_Evo = true,
	JJK_Gojo_Evo2 = true,
	DB_Goku = true,
}

local skillModules: { [string]: SkillModuleSpec } = {}

function UnitSkillVFXEngine.RegisterSkillModule(unitId: string, spec: SkillModuleSpec)
	skillModules[unitId] = spec
	if spec.Duration and spec.Duration > 0 then
		SKILL_DURATIONS[unitId] = spec.Duration
	end
end

local EXPLICIT_SKILL_PACKS: { string } = {
	"DB_Wave1A",
	"DB_Wave1B",
	"DB_Wave2A",
	"DB_Wave2B",
	"OP_Wave1",
	"OP_Wave2A",
	"OP_Wave2B",
	"OP_Wave2C",
}

do
	local skillsFolder = script.Parent:FindFirstChild("Skills")
	if skillsFolder then
		local function bindSpec(spec: any)
			if type(spec) ~= "table" or type(spec.ComputePose) ~= "function" or type(spec.PlayVFX) ~= "function" then
				return
			end
			if type(spec.UnitId) == "string" then
				UnitSkillVFXEngine.RegisterSkillModule(spec.UnitId, spec)
			end
			if type(spec.UnitIds) == "table" then
				for _, uid in ipairs(spec.UnitIds) do
					if type(uid) == "string" then
						UnitSkillVFXEngine.RegisterSkillModule(uid, spec)
					end
				end
			end
		end

		local loadedPackNames: { [string]: boolean } = {}
		local function loadPackModule(modScript: ModuleScript)
			loadedPackNames[modScript.Name] = true
			local ok, modOrErr = pcall(require, modScript)
			if not ok then
				warn("[UnitSkillVFXEngine] Failed to load skill pack", modScript.Name, modOrErr)
				return
			end
			if type(modOrErr) == "table" then
				if type(modOrErr.ComputePose) == "function" then
					bindSpec(modOrErr)
				else
					for _, item in ipairs(modOrErr) do
						bindSpec(item)
					end
				end
			end
		end

		for _, packName in ipairs(EXPLICIT_SKILL_PACKS) do
			local explicitChild = skillsFolder:FindFirstChild(packName)
			if explicitChild and explicitChild:IsA("ModuleScript") then
				loadPackModule(explicitChild)
			else
				warn("[UnitSkillVFXEngine] Failed to load skill pack", packName, "ModuleScript not found in Skills folder")
			end
		end

		for _, child in ipairs(skillsFolder:GetChildren()) do
			if child:IsA("ModuleScript") and not loadedPackNames[child.Name] then
				loadPackModule(child)
			end
		end
	end
end

function UnitSkillVFXEngine.IsSupportedUnit(unitId: string): boolean
	return GOJO_UNIT_IDS[unitId] == true or skillModules[unitId] ~= nil
end

function UnitSkillVFXEngine.GetSkillDuration(unitId: string): number
	local mod = skillModules[unitId]
	if mod and mod.Duration and mod.Duration > 0 then
		return mod.Duration
	end
	return SKILL_DURATIONS[unitId] or GameConfig.GetUnitSkillDuration(unitId)
end

-- ============================================================================
-- INTERPOLATION & JOINT MATH HELPERS
-- ============================================================================
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function smootherStep(t: number): number
	local c = clamp01(t)
	return c * c * c * (c * (c * 6 - 15) + 10)
end

local function easeInOutSine(t: number): number
	local s = clamp01(t)
	return 0.5 - 0.5 * math.cos(math.pi * s)
end

local function easeOutCubic(t: number): number
	local inv = 1 - clamp01(t)
	return 1 - inv * inv * inv
end

local function easeInCubic(t: number): number
	local s = clamp01(t)
	return s * s * s
end

local function easeOutBack(t: number): number
	local s = clamp01(t) - 1
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * s * s * s + c1 * s * s
end

local function subProgress(elapsed: number, tStart: number, tEnd: number): number
	if tEnd <= tStart then
		return if elapsed >= tEnd then 1 else 0
	end
	return clamp01((elapsed - tStart) / (tEnd - tStart))
end

local function radCF(px: number, py: number, pz: number): CFrame
	return CFrame.Angles(math.rad(px), math.rad(py), math.rad(pz))
end

local function lerpVec3(a: Vector3, b: Vector3, alpha: number): Vector3
	return a:Lerp(b, clamp01(alpha))
end

-- ============================================================================
-- SMOOTH VFX CONSTRUCTORS (ZERO BLOCK PRIMITIVES, ZERO TEXT CALLOUTS)
-- ============================================================================
local HORIZ_CYL_ROT = CFrame.Angles(0, 0, math.pi * 0.5)

local function makeSafePart(
	parent: Instance,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function makeSafeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.Transparency = transparency
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = false
	w.Parent = parent
	return w
end

local function makeHorizDisc(
	parent: Instance,
	name: string,
	diameter: number,
	thickness: number,
	pos: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	return makeSafePart(
		parent,
		name,
		Enum.PartType.Cylinder,
		Vector3.new(thickness, diameter, diameter),
		CFrame.new(pos) * HORIZ_CYL_ROT,
		color,
		material,
		transparency
	)
end

local function createVFXMesh(
	parent: Instance?,
	meshName: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	allowYield: boolean?
): MeshPart?
	return VFXAssets.CreateMeshPart(meshName, parent, size, cf, color, material, transparency, allowYield)
end

function UnitSkillVFXEngine.GetOrCreateMeshAsync(meshName: string): MeshPart?
	return VFXAssets.CreateMeshPart(meshName, nil, nil, nil, nil, nil, nil, true)
end

UnitSkillVFXEngine.CreateVFXMesh = createVFXMesh

local function emitOneShotTextureBurst(
	parent: Instance,
	name: string,
	textureId: string,
	colorSeq: ColorSequence,
	sizeSeq: NumberSequence,
	transSeq: NumberSequence,
	lifetime: NumberRange,
	lightEmission: number,
	emitCount: number
): ParticleEmitter
	local em = Instance.new("ParticleEmitter")
	em.Name = name
	em.Texture = textureId
	em.LockedToPart = true
	em.LightEmission = math.min(lightEmission, 0.95)
	em.Brightness = 4.2
	em.LightInfluence = 0
	em.Rate = 0
	em.Lifetime = lifetime
	em.Speed = NumberRange.new(0, 0)
	em.Size = sizeSeq
	em.Color = colorSeq
	em.Transparency = transSeq
	em.Parent = parent
	em:Emit(emitCount)
	return em
end

local function spawnParabolicDebrisShards(
	parent: Instance,
	originPos: Vector3,
	fwdDir: Vector3,
	rightDir: Vector3,
	count: number,
	minStuds: number,
	maxStuds: number,
	radialBurst: boolean
)
	if not parent.Parent then
		return
	end
	type PebbleArc = {
		Part: BasePart,
		Pos: Vector3,
		Vel: Vector3,
		RotVel: Vector3,
		StartSize: Vector3,
		Age: number,
		Life: number,
	}
	local pebbles: { PebbleArc } = {}
	for i = 1, count do
		local sz = minStuds + math.random() * (maxStuds - minStuds)
		local rockSz = Vector3.new(sz * 1.19, sz * 1.65, sz * 0.96)
		local vel: Vector3
		local spawnPt: Vector3
		if radialBurst then
			local ang = ((i - 1) / math.max(1, count)) * math.pi * 2 + (math.random() - 0.5) * 0.45
			local outDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			spawnPt = originPos + outDir * (1.2 + math.random() * 2.2) + Vector3.new(0, 0.25, 0)
			vel = outDir * (10 + math.random() * 12) + Vector3.new(0, 11 + math.random() * 10, 0)
		else
			local side = if i % 2 == 1 then 1 else -1
			local sideSpeed = 8 + math.random() * 8
			local upSpeed = 9 + math.random() * 7
			local fwdSpeed = 4 + math.random() * 4
			spawnPt = originPos + rightDir * (side * (0.9 + math.random() * 1.4)) + Vector3.new(0, 0.22, 0)
			vel = rightDir * (side * sideSpeed) + Vector3.new(0, upSpeed, 0) + fwdDir * fwdSpeed
		end
		local cf = CFrame.new(spawnPt) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		local rock: BasePart = createVFXMesh(
			parent,
			"Mesh_DebrisRock",
			rockSz,
			cf,
			Color3.fromRGB(36, 32, 46),
			Enum.Material.Slate,
			0.04
		) or makeSafeWedge(parent, "ParabolicShard_" .. tostring(i), rockSz, cf, Color3.fromRGB(36, 32, 46), Enum.Material.Slate, 0.04)
		table.insert(pebbles, {
			Part = rock,
			Pos = spawnPt,
			Vel = vel,
			RotVel = Vector3.new((math.random() - 0.5) * 14, (math.random() - 0.5) * 14, (math.random() - 0.5) * 14),
			StartSize = rockSz,
			Age = 0,
			Life = 0.55 + math.random() * 0.30,
		})
	end

	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt: number)
		local stepDt = math.min(dt, 0.05)
		local floorY = originPos.Y
		for idx = #pebbles, 1, -1 do
			local pb = pebbles[idx]
			pb.Age += stepDt
			local alpha = pb.Age / pb.Life
			if alpha >= 1 or not pb.Part.Parent or not parent.Parent then
				if pb.Part.Parent then
					pb.Part:Destroy()
				end
				table.remove(pebbles, idx)
			else
				pb.Vel += Vector3.new(0, -38, 0) * stepDt
				pb.Pos += pb.Vel * stepDt
				if pb.Pos.Y < floorY + 0.1 then
					pb.Pos = Vector3.new(pb.Pos.X, floorY + 0.1, pb.Pos.Z)
					pb.Vel = Vector3.new(pb.Vel.X * 0.72, math.abs(pb.Vel.Y) * 0.25, pb.Vel.Z * 0.72)
				end
				local rot = pb.RotVel * pb.Age
				pb.Part.CFrame = CFrame.new(pb.Pos) * CFrame.Angles(rot.X, rot.Y, rot.Z)
				local sizeFade = math.max(0.08, 1 - alpha * 0.75)
				pb.Part.Size = pb.StartSize * sizeFade
				if alpha > 0.62 then
					pb.Part.Transparency = math.clamp((alpha - 0.62) / 0.38, 0.04, 1)
				end
			end
		end
		if #pebbles == 0 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
end

local function spawnGroundDecalPlate(
	parent: Instance,
	name: string,
	groundPos: Vector3,
	flatDir: Vector3,
	width: number,
	length: number,
	textureId: string,
	color3: Color3,
	transparency: number,
	lifeSec: number
)
	if not parent.Parent then
		return
	end
	local fwd = Vector3.new(flatDir.X, 0, flatDir.Z)
	fwd = if fwd.Magnitude > 0.01 then fwd.Unit else Vector3.new(0, 0, -1)
	local pos = Vector3.new(groundPos.X, groundPos.Y + 0.04, groundPos.Z)
	local plate = makeSafePart(
		parent,
		name,
		Enum.PartType.Block,
		Vector3.new(width, 0.05, length),
		CFrame.lookAt(pos, pos + fwd),
		color3,
		Enum.Material.SmoothPlastic,
		1
	)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = textureId
	decal.Color3 = color3
	decal.Transparency = transparency
	decal.Parent = plate

	TweenService:Create(decal, TweenInfo.new(lifeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
	}):Play()
	task.delay(lifeSec + 0.08, function()
		if plate.Parent then
			plate:Destroy()
		end
	end)
end

-- ============================================================================
-- DB_GOKU (4.00s POSE / 4.20s VFX) 4-PHASE KAMEHAMEHA R15 CHOREOGRAPHY
-- ============================================================================
local function computeGokuKamehamehaPose(t: number, dur: number): (R15SkillPose, number, number)
	local rootPos = Vector3.zero
	local rootRot = Vector3.zero
	local waistRot = Vector3.zero
	local neckRot = Vector3.zero
	local lShPos = Vector3.zero
	local rShPos = Vector3.zero
	local lShRot = Vector3.new(0, 0, -6)
	local rShRot = Vector3.new(0, 0, 6)
	local lElRot = Vector3.new(14, 0, 0)
	local rElRot = Vector3.new(14, 0, 0)
	local lWrRot = Vector3.zero
	local rWrRot = Vector3.zero
	local lHipRot = Vector3.new(0, 0, -2)
	local rHipRot = Vector3.new(0, 0, 2)
	local lKneeRot = Vector3.new(-3, 0, 0)
	local rKneeRot = Vector3.new(-3, 0, 0)
	local lAnkRot = Vector3.zero
	local rAnkRot = Vector3.zero

	-- Phase 1: Wide low martial-arts horse stance, 48 deg right-twist, head -46 deg locked on target
	local chargeRootPos = Vector3.new(0, -0.68, 0)
	local chargeRootRot = Vector3.new(-6, 0, 0)
	local chargeWaist = Vector3.new(-10, -48, 0)
	local chargeNeck = Vector3.new(10, 46, 0)
	local chargeRShPos = Vector3.new(-0.02, -0.10, 0.14)
	local chargeRShRot = Vector3.new(-36, -26, 20)
	local chargeREl = Vector3.new(114, 0, 0)
	local chargeRWr = Vector3.new(16, 74, -18)
	local chargeLShPos = Vector3.new(0.24, -0.14, -0.10)
	local chargeLShRot = Vector3.new(26, -54, 28)
	local chargeLEl = Vector3.new(112, 0, 0)
	local chargeLWr = Vector3.new(16, -96, 18)
	local chargeLHip = Vector3.new(42, 10, -10)
	local chargeLKnee = Vector3.new(-58, 0, 0)
	local chargeLAnk = Vector3.new(18, 0, 0)
	local chargeRHip = Vector3.new(-32, -12, 12)
	local chargeRKnee = Vector3.new(-34, 0, 0)
	local chargeRAnk = Vector3.new(16, 0, 0)

	-- Phase 2 & 3: Whip-snap to 0 deg, double-palm thrust forward, wrists bent 72 deg back
	local fireRootBase = Vector3.new(0, -0.46, -0.42)
	local fireRootRot = Vector3.new(-8, 0, 0)
	local fireWaist = Vector3.new(-12, 0, 0)
	local fireNeck = Vector3.new(10, 0, 0)
	local fireRShPos = Vector3.new(-0.14, 0.02, -0.16)
	local fireRShRot = Vector3.new(90, -12, -4)
	local fireLShPos = Vector3.new(0.14, 0.02, -0.16)
	local fireLShRot = Vector3.new(90, 12, 4)
	local fireEl = Vector3.new(3, 0, 0)
	local fireRWr = Vector3.new(72, 16, -12)
	local fireLWr = Vector3.new(72, -16, 12)
	local fireLHip = Vector3.new(46, 6, -6)
	local fireLKnee = Vector3.new(-54, 0, 0)
	local fireLAnk = Vector3.new(12, 0, 0)
	local fireRHip = Vector3.new(-34, -8, 8)
	local fireRKnee = Vector3.new(-14, 0, 0)
	local fireRAnk = Vector3.new(10, 0, 0)

	if t <= 1.38 then
		local c = smootherStep(subProgress(t, 0, 0.28))
		local tremorAmp = smootherStep(subProgress(t, 0.60, 1.36))
		local vibSh = math.sin(t * 54) * 1.35 * tremorAmp
		local vibEl = math.cos(t * 62) * 1.15 * tremorAmp
		local vibRoot = Vector3.new(math.sin(t * 48) * 0.018, math.cos(t * 58) * 0.014, math.sin(t * 64) * 0.018) * tremorAmp

		rootPos = lerpVec3(Vector3.zero, chargeRootPos, c) + vibRoot
		rootRot = lerpVec3(Vector3.zero, chargeRootRot, c)
		waistRot = lerpVec3(Vector3.zero, chargeWaist, c) + Vector3.new(vibSh * 0.35, 0, 0)
		neckRot = lerpVec3(Vector3.zero, chargeNeck, c)
		rShPos = lerpVec3(Vector3.zero, chargeRShPos, c)
		lShPos = lerpVec3(Vector3.zero, chargeLShPos, c)
		rShRot = lerpVec3(Vector3.new(0, 0, 6), chargeRShRot, c) + Vector3.new(vibSh, 0, vibSh * 0.4)
		lShRot = lerpVec3(Vector3.new(0, 0, -6), chargeLShRot, c) + Vector3.new(vibSh, 0, -vibSh * 0.4)
		rElRot = lerpVec3(Vector3.new(14, 0, 0), chargeREl, c) + Vector3.new(vibEl, 0, 0)
		lElRot = lerpVec3(Vector3.new(14, 0, 0), chargeLEl, c) + Vector3.new(vibEl, 0, 0)
		rWrRot = lerpVec3(Vector3.zero, chargeRWr, c)
		lWrRot = lerpVec3(Vector3.zero, chargeLWr, c)
		lHipRot = lerpVec3(Vector3.new(0, 0, -2), chargeLHip, c)
		lKneeRot = lerpVec3(Vector3.new(-3, 0, 0), chargeLKnee, c)
		lAnkRot = lerpVec3(Vector3.zero, chargeLAnk, c)
		rHipRot = lerpVec3(Vector3.new(0, 0, 2), chargeRHip, c)
		rKneeRot = lerpVec3(Vector3.new(-3, 0, 0), chargeRKnee, c)
		rAnkRot = lerpVec3(Vector3.zero, chargeRAnk, c)
	elseif t <= 3.20 then
		local snap = clamp01(easeOutBack(subProgress(t, 1.38, 1.52)))
		local recoilAlpha = clamp01(subProgress(t, 1.52, 1.62))
		local jitOffset = Vector3.new(math.sin(t * 76) * 0.030, math.cos(t * 64) * 0.022, math.sin(t * 92) * 0.036) * recoilAlpha
		local angJit = math.sin(t * 58) * 1.25 * recoilAlpha

		rootPos = lerpVec3(chargeRootPos, fireRootBase, snap) + jitOffset
		rootRot = lerpVec3(chargeRootRot, fireRootRot, snap)
		waistRot = lerpVec3(chargeWaist, fireWaist, snap) + Vector3.new(angJit * 0.35, 0, 0)
		neckRot = lerpVec3(chargeNeck, fireNeck, snap)
		rShPos = lerpVec3(chargeRShPos, fireRShPos, snap)
		lShPos = lerpVec3(chargeLShPos, fireLShPos, snap)
		rShRot = lerpVec3(chargeRShRot, fireRShRot, snap) + Vector3.new(angJit, 0, 0)
		lShRot = lerpVec3(chargeLShRot, fireLShRot, snap) + Vector3.new(angJit, 0, 0)
		rElRot = lerpVec3(chargeREl, fireEl, snap) + Vector3.new(-angJit * 0.6, 0, 0)
		lElRot = lerpVec3(chargeLEl, fireEl, snap) + Vector3.new(-angJit * 0.6, 0, 0)
		rWrRot = lerpVec3(chargeRWr, fireRWr, snap) + Vector3.new(-angJit * 0.8, 0, 0)
		lWrRot = lerpVec3(chargeLWr, fireLWr, snap) + Vector3.new(-angJit * 0.8, 0, 0)
		lHipRot = lerpVec3(chargeLHip, fireLHip, snap)
		lKneeRot = lerpVec3(chargeLKnee, fireLKnee, snap)
		lAnkRot = lerpVec3(chargeLAnk, fireLAnk, snap)
		rHipRot = lerpVec3(chargeRHip, fireRHip, snap)
		rKneeRot = lerpVec3(chargeRKnee, fireRKnee, snap)
		rAnkRot = lerpVec3(chargeRAnk, fireRAnk, snap)
	else
		local relaxStart = math.min(3.35, math.max(3.22, dur - 0.55))
		local d = smootherStep(subProgress(t, relaxStart, dur))
		rootPos = lerpVec3(fireRootBase, Vector3.zero, d)
		rootRot = lerpVec3(fireRootRot, Vector3.zero, d)
		waistRot = lerpVec3(fireWaist, Vector3.zero, d)
		neckRot = lerpVec3(fireNeck, Vector3.zero, d)
		rShPos = lerpVec3(fireRShPos, Vector3.zero, d)
		lShPos = lerpVec3(fireLShPos, Vector3.zero, d)
		rShRot = lerpVec3(fireRShRot, Vector3.new(0, 0, 6), d)
		lShRot = lerpVec3(fireLShRot, Vector3.new(0, 0, -6), d)
		rElRot = lerpVec3(fireEl, Vector3.new(14, 0, 0), d)
		lElRot = lerpVec3(fireEl, Vector3.new(14, 0, 0), d)
		rWrRot = lerpVec3(fireRWr, Vector3.zero, d)
		lWrRot = lerpVec3(fireLWr, Vector3.zero, d)
		lHipRot = lerpVec3(fireLHip, Vector3.new(0, 0, -2), d)
		lKneeRot = lerpVec3(fireLKnee, Vector3.new(-3, 0, 0), d)
		lAnkRot = lerpVec3(fireLAnk, Vector3.zero, d)
		rHipRot = lerpVec3(fireRHip, Vector3.new(0, 0, 2), d)
		rKneeRot = lerpVec3(fireRKnee, Vector3.new(-3, 0, 0), d)
		rAnkRot = lerpVec3(fireRAnk, Vector3.zero, d)
	end

	local pose: R15SkillPose = {
		Root = CFrame.new(rootPos) * radCF(rootRot.X, rootRot.Y, rootRot.Z),
		Waist = radCF(waistRot.X, waistRot.Y, waistRot.Z),
		Neck = radCF(neckRot.X, neckRot.Y, neckRot.Z),
		LeftShoulder = CFrame.new(lShPos) * radCF(lShRot.X, lShRot.Y, lShRot.Z),
		RightShoulder = CFrame.new(rShPos) * radCF(rShRot.X, rShRot.Y, rShRot.Z),
		LeftElbow = radCF(lElRot.X, lElRot.Y, lElRot.Z),
		RightElbow = radCF(rElRot.X, rElRot.Y, rElRot.Z),
		LeftWrist = radCF(lWrRot.X, lWrRot.Y, lWrRot.Z),
		RightWrist = radCF(rWrRot.X, rWrRot.Y, rWrRot.Z),
		LeftHip = radCF(lHipRot.X, lHipRot.Y, lHipRot.Z),
		RightHip = radCF(rHipRot.X, rHipRot.Y, rHipRot.Z),
		LeftKnee = radCF(lKneeRot.X, lKneeRot.Y, lKneeRot.Z),
		RightKnee = radCF(rKneeRot.X, rKneeRot.Y, rKneeRot.Z),
		LeftAnkle = radCF(lAnkRot.X, lAnkRot.Y, lAnkRot.Z),
		RightAnkle = radCF(rAnkRot.X, rAnkRot.Y, rAnkRot.Z),
	}
	return pose, 0, 0
end

-- ============================================================================
-- 3-TIER CONTINUOUS ANIME R15 CHOREOGRAPHY (NO HARD FREEZES / NO HITCHES)
-- ============================================================================
function UnitSkillVFXEngine.ComputeGojoSkillPose(unitId: string, elapsed: number, rigScale: number): (R15SkillPose, number, number)
	local dur = UnitSkillVFXEngine.GetSkillDuration(unitId)
	local customMod = skillModules[unitId]
	if customMod then
		return customMod.ComputePose(unitId, elapsed, dur, rigScale)
	end
	local t = math.clamp(elapsed, 0, dur)
	if unitId == "DB_Goku" then
		return computeGokuKamehamehaPose(t, dur)
	end

	local liftY = 0
	local recoilZ = 0
	local legHoverAlpha = 1
	local rootRotDeg = Vector3.zero
	local waistDeg = Vector3.zero
	local neckDeg = Vector3.zero
	local lShDeg = Vector3.new(0, 0, -6)
	local rShDeg = Vector3.new(0, 0, 6)
	local lElDeg = Vector3.new(14, 0, 0)
	local rElDeg = Vector3.new(14, 0, 0)
	local lWrDeg = Vector3.zero
	local rWrDeg = Vector3.zero

	local airLHip = Vector3.new(28, 6, -5)
	local airRHip = Vector3.new(6, -4, 5)
	local airLKnee = Vector3.new(-52, 0, 0)
	local airRKnee = Vector3.new(-16, 0, 0)
	local airAnkle = Vector3.new(-26, 0, 0)

	local signRoot = Vector3.new(-5, 0, 0)
	local signWaist = Vector3.new(3, -8, 0)
	local signNeck = Vector3.new(-4, 8, 6)
	local signLSh = Vector3.new(10, 0, -12)
	local signLEl = Vector3.new(26, 0, 0)
	local signLWr = Vector3.new(6, 0, 0)
	local signRSh = Vector3.new(68, 22, -26)
	local signREl = Vector3.new(116, 0, 0)
	local signRWr = Vector3.new(14, -20, 8)

	if unitId == "JJK_Gojo_Evo" then
		-- ====================================================================
		-- TIER 2 (Evo 1 - 3.80s): BACKSTEP SKY-ASCENT (+14 UP, 14 BACK) + DOWNWARD NUKE
		-- ====================================================================
		local evoBackstepDist = 14.0
		if t <= 0.22 then
			local c = smootherStep(subProgress(t, 0, 0.22))
			liftY = -0.35 * c
			legHoverAlpha = c * 0.45
			rootRotDeg = lerpVec3(Vector3.zero, Vector3.new(12, 0, 0), c)
			waistDeg = lerpVec3(Vector3.zero, Vector3.new(-14, 0, 0), c)
			lShDeg = lerpVec3(Vector3.new(0, 0, -6), Vector3.new(-16, -6, -18), c)
			rShDeg = lerpVec3(Vector3.new(0, 0, 6), Vector3.new(-16, 6, 18), c)
		elseif t <= 0.85 then
			local a = smootherStep(subProgress(t, 0.22, 0.85))
			liftY = -0.35 + 14.35 * a
			recoilZ = evoBackstepDist * rigScale * a
			legHoverAlpha = 0.45 + 0.55 * a
			rootRotDeg = lerpVec3(Vector3.new(12, 0, 0), Vector3.new(-10, 0, 0), a)
			waistDeg = lerpVec3(Vector3.new(-14, 0, 0), Vector3.new(-6, 0, 0), a)
			neckDeg = lerpVec3(Vector3.zero, Vector3.new(20, 0, 0), a)
			lShDeg = lerpVec3(Vector3.new(-16, -6, -18), Vector3.new(18, -10, -78), a)
			rShDeg = lerpVec3(Vector3.new(-16, 6, 18), Vector3.new(18, 10, 78), a)
			lElDeg = lerpVec3(Vector3.new(14, 0, 0), Vector3.new(18, 0, 0), a)
			rElDeg = lerpVec3(Vector3.new(14, 0, 0), Vector3.new(18, 0, 0), a)
		elseif t <= 1.65 then
			local a = easeInOutSine(subProgress(t, 0.85, 1.40))
			local wave = math.sin(t * 2.4) * 0.14
			liftY = 14.0 + wave
			recoilZ = evoBackstepDist * rigScale
			rootRotDeg = Vector3.new(-10, 0, 0)
			waistDeg = lerpVec3(Vector3.new(-6, 0, 0), Vector3.new(-8, 4, 0), a)
			neckDeg = Vector3.new(22, math.sin((t - 0.85) * 4.2) * 14 * (1 - subProgress(t, 1.40, 1.65)), 0)
			lShDeg = lerpVec3(Vector3.new(18, -10, -78), Vector3.new(112, -16, -86), a)
			rShDeg = lerpVec3(Vector3.new(18, 10, 78), Vector3.new(112, 16, 86), a)
			lElDeg = Vector3.new(16, 0, 0)
			rElDeg = Vector3.new(16, 0, 0)
		elseif t <= 2.35 then
			-- Overhead convergence -> continuous 0.15x slow-motion downward aim windup
			local convA = easeInOutSine(subProgress(t, 1.65, 2.10))
			local creepA = subProgress(t, 2.10, 2.35) * 0.15
			local a = clamp01(convA + creepA * 0.18)
			local vib = math.sin(t * 42) * (0.6 * subProgress(t, 1.95, 2.35))
			liftY = 14.0 + 0.35 * a
			recoilZ = evoBackstepDist * rigScale
			rootRotDeg = lerpVec3(Vector3.new(-10, 0, 0), Vector3.new(-6, 6, 0), a)
			waistDeg = lerpVec3(Vector3.new(-8, 4, 0), Vector3.new(-10, -18, 0), a)
			neckDeg = lerpVec3(Vector3.new(22, 0, 0), Vector3.new(24, 14, 0), a)
			lShDeg = lerpVec3(Vector3.new(112, -16, -86), Vector3.new(128, -22, -14), a) + Vector3.new(vib, 0, vib)
			rShDeg = lerpVec3(Vector3.new(112, 16, 86), Vector3.new(134, 14, 14), a) - Vector3.new(vib, 0, vib)
			lElDeg = lerpVec3(Vector3.new(16, 0, 0), Vector3.new(34, 0, 0), a)
			rElDeg = lerpVec3(Vector3.new(16, 0, 0), Vector3.new(44, 0, 0), a)
		elseif t <= 3.25 then
			-- Explosive Downward Hurl
			local snap = easeOutBack(subProgress(t, 2.35, 2.52))
			local hang = smootherStep(subProgress(t, 2.52, 3.25))
			liftY = 14.35 + 1.15 * snap - 1.5 * hang
			recoilZ = (evoBackstepDist + 0.65 * snap * (1 - 0.35 * hang)) * rigScale
			rootRotDeg = lerpVec3(Vector3.new(-6, 6, 0), Vector3.new(-18, -10, 0), snap)
			waistDeg = lerpVec3(Vector3.new(-10, -18, 0), Vector3.new(-16, 22, 0), snap)
			neckDeg = lerpVec3(Vector3.new(24, 14, 0), Vector3.new(28, -12, 0), snap)
			lShDeg = lerpVec3(Vector3.new(128, -22, -14), Vector3.new(-28, -16, -34), snap)
			rShDeg = lerpVec3(Vector3.new(134, 14, 14), Vector3.new(72, -12, 8), snap)
			lElDeg = lerpVec3(Vector3.new(34, 0, 0), Vector3.new(40, 0, 0), snap)
			rElDeg = lerpVec3(Vector3.new(44, 0, 0), Vector3.new(8, 0, 0), snap)
			rWrDeg = lerpVec3(Vector3.zero, Vector3.new(22, 0, 0), snap)
		else
			-- Graceful sky-to-ground descent & glide back to close combat range
			local d = smootherStep(subProgress(t, 3.25, dur))
			liftY = 14.0 * (1 - d)
			recoilZ = (evoBackstepDist + 0.42) * rigScale * (1 - d)
			legHoverAlpha = 1 - d
			rootRotDeg = lerpVec3(Vector3.new(-18, -10, 0), Vector3.zero, d)
			waistDeg = lerpVec3(Vector3.new(-16, 22, 0), Vector3.zero, d)
			neckDeg = lerpVec3(Vector3.new(28, -12, 0), Vector3.zero, d)
			lShDeg = lerpVec3(Vector3.new(-28, -16, -34), Vector3.new(0, 0, -6), d)
			rShDeg = lerpVec3(Vector3.new(72, -12, 8), Vector3.new(0, 0, 6), d)
			lElDeg = lerpVec3(Vector3.new(40, 0, 0), Vector3.new(14, 0, 0), d)
			rElDeg = lerpVec3(Vector3.new(8, 0, 0), Vector3.new(14, 0, 0), d)
			rWrDeg = lerpVec3(Vector3.new(22, 0, 0), Vector3.zero, d)
		end
	elseif unitId == "JJK_Gojo_Evo2" then
		-- ====================================================================
		-- TIER 3 (Evo 2 - 5.80s): DOMAIN EXPANSION + BACKSTEP -> HOLLOW PURPLE -> SHATTER
		-- Act 1 (0.00-1.25): Backstep dash 14 studs + Crossed-finger Mudra + 76-stud Domain Expansion
		-- Act 2 (1.25-2.25): Arms Spread Summoning Blue & Red Inside Void
		-- Act 3 (2.25-4.45): Chest Fusion -> Flick -> Horizontal Hollow Purple
		-- Act 4 (4.45-5.80): Domain Shatter Snap -> Graceful Ground Return
		-- ====================================================================
		local endlessBackstepDist = 14.0
		local tWingLSh = Vector3.new(6, -4, -84)
		local tWingRSh = Vector3.new(6, 4, 84)
		local tWingLEl = Vector3.new(12, 0, 0)
		local tWingREl = Vector3.new(12, 0, 0)
		local tWingLWr = Vector3.new(0, 170, 10)
		local tWingRWr = Vector3.new(0, -170, -10)

		local mergeLSh = Vector3.new(82, 16, -24)
		local mergeRSh = Vector3.new(82, -16, 24)
		local mergeEl = Vector3.new(44, 0, 0)

		local flickRoot = Vector3.new(6, -8, 0)
		local flickWaist = Vector3.new(-6, 14, 0)
		local flickNeck = Vector3.new(4, -12, 0)
		local flickLSh = Vector3.new(-18, -10, -18)
		local flickLEl = Vector3.new(24, 0, 0)
		local flickRSh = Vector3.new(96, -4, 4)
		local flickREl = Vector3.new(4, 0, 0)
		local flickRWr = Vector3.new(24, 0, 0)

		if t <= 0.75 then
			-- Act 1a: Float smoothly up (+2.0 studs) + dash back 14 studs + crossed-finger Taishakuten mudra
			local enterA = smootherStep(subProgress(t, 0, 0.28))
			local enterBack = smootherStep(subProgress(t, 0.04, 0.72))
			local floatBreath = math.sin(t * 2.2) * 1.2 * clamp01((t - 0.20) / 0.15)
			liftY = 2.0 * enterA + math.sin(t * 2.1) * 0.08 * enterA
			recoilZ = endlessBackstepDist * rigScale * enterBack
			legHoverAlpha = enterA
			rootRotDeg = lerpVec3(Vector3.zero, signRoot, enterA)
			waistDeg = lerpVec3(Vector3.zero, signWaist + Vector3.new(floatBreath * 0.4, 0, 0), enterA)
			neckDeg = lerpVec3(Vector3.zero, signNeck + Vector3.new(floatBreath * 0.4, 0, 0), enterA)
			lShDeg = lerpVec3(Vector3.new(0, 0, -6), signLSh, enterA)
			lElDeg = lerpVec3(Vector3.new(14, 0, 0), signLEl, enterA)
			lWrDeg = lerpVec3(Vector3.zero, signLWr, enterA)
			rShDeg = lerpVec3(Vector3.new(0, 0, 6), signRSh + Vector3.new(floatBreath * 0.35, 0, 0), enterA)
			rElDeg = lerpVec3(Vector3.new(14, 0, 0), signREl, enterA)
			rWrDeg = lerpVec3(Vector3.zero, signRWr, enterA)
		elseif t <= 1.25 then
			-- Act 1b: Open arms smoothly as Domain barrier expands to 76 studs
			local a = smootherStep(subProgress(t, 0.75, 1.25))
			liftY = 2.0 + 0.35 * a
			recoilZ = endlessBackstepDist * rigScale
			rootRotDeg = lerpVec3(signRoot, Vector3.new(-3, 0, 0), a)
			waistDeg = lerpVec3(signWaist, Vector3.new(4, 0, 0), a)
			neckDeg = lerpVec3(signNeck, Vector3.new(-4, 0, 2), a)
			lShDeg = lerpVec3(signLSh, Vector3.new(16, -12, -52), a)
			rShDeg = lerpVec3(signRSh, Vector3.new(16, 12, 52), a)
			lElDeg = lerpVec3(signLEl, Vector3.new(20, 0, 0), a)
			rElDeg = lerpVec3(signREl, Vector3.new(20, 0, 0), a)
			lWrDeg = lerpVec3(signLWr, Vector3.new(-8, 0, 0), a)
			rWrDeg = lerpVec3(signRWr, Vector3.new(-8, 0, 0), a)
		elseif t <= 2.25 then
			-- Act 2: Spread arms into Dual Polarity Charge (Blue & Red inside Unlimited Void)
			local spreadA = smootherStep(subProgress(t, 1.25, 1.62))
			local armWave = math.sin((t - 1.25) * 3.0) * 1.4
			liftY = 2.35 + math.sin(t * 2.4) * 0.06
			recoilZ = endlessBackstepDist * rigScale
			rootRotDeg = Vector3.new(-3, 0, 0)
			waistDeg = lerpVec3(Vector3.new(4, 0, 0), Vector3.new(-5 + armWave * 0.3, 0, 0), spreadA)
			neckDeg = lerpVec3(Vector3.new(-4, 0, 2), Vector3.new(6, 0, 0), spreadA)
			lShDeg = lerpVec3(Vector3.new(16, -12, -52), tWingLSh, spreadA) + Vector3.new(0, 0, -armWave * 0.6)
			rShDeg = lerpVec3(Vector3.new(16, 12, 52), tWingRSh, spreadA) + Vector3.new(0, 0, armWave * 0.6)
			lElDeg = lerpVec3(Vector3.new(20, 0, 0), tWingLEl, spreadA)
			rElDeg = lerpVec3(Vector3.new(20, 0, 0), tWingREl, spreadA)
			lWrDeg = lerpVec3(Vector3.new(-8, 0, 0), tWingLWr, spreadA)
			rWrDeg = lerpVec3(Vector3.new(-8, 0, 0), tWingRWr, spreadA)
		elseif t <= 3.05 then
			-- Act 3a: Bring Blue & Red forward in front of chest for spatial fusion
			local convA = easeInOutSine(subProgress(t, 2.25, 2.88))
			local compA = smootherStep(subProgress(t, 2.75, 3.05))
			local vib = math.sin(t * 44) * 0.6 * clamp01(subProgress(t, 2.55, 3.05))
			liftY = 2.35 + 0.15 * compA
			recoilZ = endlessBackstepDist * rigScale
			rootRotDeg = lerpVec3(Vector3.new(-3, 0, 0), Vector3.new(-5, 0, 0), convA)
			waistDeg = lerpVec3(Vector3.new(-5, 0, 0), Vector3.new(-10, 0, 0), convA) + Vector3.new(vib * 0.35, 0, 0)
			neckDeg = lerpVec3(Vector3.new(6, 0, 0), Vector3.new(9, 0, 0), convA)
			lShDeg = lerpVec3(tWingLSh, mergeLSh + Vector3.new(4 * compA, 3 * compA, 0), convA) + Vector3.new(vib, 0, vib)
			rShDeg = lerpVec3(tWingRSh, mergeRSh + Vector3.new(4 * compA, -3 * compA, 0), convA) - Vector3.new(vib, 0, vib)
			lElDeg = lerpVec3(tWingLEl, mergeEl + Vector3.new(6 * compA, 0, 0), convA)
			rElDeg = lerpVec3(tWingREl, mergeEl + Vector3.new(6 * compA, 0, 0), convA)
			lWrDeg = lerpVec3(tWingLWr, Vector3.new(8, 0, 0), convA)
			rWrDeg = lerpVec3(tWingRWr, Vector3.new(8, 0, 0), convA)
		elseif t <= 3.40 then
			-- Act 3b: Crisp finger-flick release of 14-stud Hollow Purple inside Domain
			local snap = easeOutBack(subProgress(t, 3.05, 3.28))
			local wristSnap = easeOutCubic(subProgress(t, 3.05, 3.24))
			liftY = 2.50 - 0.12 * smootherStep(subProgress(t, 3.05, 3.40))
			recoilZ = (endlessBackstepDist + 0.65 * clamp01(snap)) * rigScale
			rootRotDeg = lerpVec3(Vector3.new(-5, 0, 0), flickRoot, clamp01(snap))
			waistDeg = lerpVec3(Vector3.new(-10, 0, 0), flickWaist, clamp01(snap))
			neckDeg = lerpVec3(Vector3.new(9, 0, 0), flickNeck, clamp01(snap))
			lShDeg = lerpVec3(mergeLSh, flickLSh, clamp01(snap))
			lElDeg = lerpVec3(mergeEl, flickLEl, clamp01(snap))
			lWrDeg = lerpVec3(Vector3.new(8, 0, 0), Vector3.zero, clamp01(snap))
			rShDeg = lerpVec3(mergeRSh, flickRSh, clamp01(snap))
			rElDeg = lerpVec3(mergeEl, flickREl, clamp01(snap))
			rWrDeg = lerpVec3(Vector3.new(8, 0, 0), flickRWr, wristSnap)
		elseif t <= 4.45 then
			-- Act 3c: Follow-through firing hold as Hollow Purple blasts enemy inside cosmos
			local holdA = easeInOutSine(subProgress(t, 3.40, 4.45))
			liftY = 2.38 + math.sin((t - 3.40) * 4.5) * 0.05
			recoilZ = (endlessBackstepDist + 0.65 * (1 - 0.35 * holdA)) * rigScale
			rootRotDeg = lerpVec3(flickRoot, Vector3.new(3, -6, 0), holdA)
			waistDeg = lerpVec3(flickWaist, Vector3.new(-4, 10, 0), holdA)
			neckDeg = lerpVec3(flickNeck, Vector3.new(4, -8, 0), holdA)
			lShDeg = flickLSh
			lElDeg = flickLEl
			rShDeg = lerpVec3(flickRSh, Vector3.new(90, -6, 4), holdA)
			rElDeg = flickREl
			rWrDeg = lerpVec3(flickRWr, Vector3.new(12, 0, 0), holdA)
		elseif t <= 5.00 then
			-- Act 4a: Clench fist / shatter snap dissolving Unlimited Void
			local clench = easeOutBack(subProgress(t, 4.45, 4.72))
			local shReturn = smootherStep(subProgress(t, 4.45, 5.00))
			liftY = 2.38 - 0.35 * shReturn
			recoilZ = (endlessBackstepDist * (1 - 0.25 * shReturn) + 0.42 * (1 - shReturn)) * rigScale
			rootRotDeg = lerpVec3(Vector3.new(3, -6, 0), Vector3.new(4, -4, 0), clench)
			waistDeg = lerpVec3(Vector3.new(-4, 10, 0), Vector3.new(-6, 8, 0), clench)
			neckDeg = lerpVec3(Vector3.new(4, -8, 0), Vector3.new(-4, -6, 0), clench)
			lShDeg = lerpVec3(flickLSh, Vector3.new(-14, -8, -22), clench)
			rShDeg = lerpVec3(Vector3.new(90, -6, 4), Vector3.new(54, 16, -8), clench)
			lElDeg = lerpVec3(flickLEl, Vector3.new(34, 0, 0), clench)
			rElDeg = lerpVec3(flickREl, Vector3.new(92, 0, 0), clench)
			rWrDeg = lerpVec3(Vector3.new(12, 0, 0), Vector3.zero, clench)
		else
			-- Act 4b: Graceful glide down & forward back to close combat stance (5.00s - 5.80s)
			local d = smootherStep(subProgress(t, 5.00, dur))
			liftY = 2.03 * (1 - d)
			recoilZ = endlessBackstepDist * 0.75 * rigScale * (1 - d)
			legHoverAlpha = 1 - d
			rootRotDeg = lerpVec3(Vector3.new(4, -4, 0), Vector3.zero, d)
			waistDeg = lerpVec3(Vector3.new(-6, 8, 0), Vector3.zero, d)
			neckDeg = lerpVec3(Vector3.new(-4, -6, 0), Vector3.zero, d)
			lShDeg = lerpVec3(Vector3.new(-14, -8, -22), Vector3.new(0, 0, -6), d)
			rShDeg = lerpVec3(Vector3.new(54, 16, -8), Vector3.new(0, 0, 6), d)
			lElDeg = lerpVec3(Vector3.new(34, 0, 0), Vector3.new(14, 0, 0), d)
			rElDeg = lerpVec3(Vector3.new(92, 0, 0), Vector3.new(14, 0, 0), d)
		end
	else
		-- ====================================================================
		-- TIER 1 (Base - 4.00s): BACKSTEP DODGE + 4-STAGE HOLLOW PURPLE
		-- Stage 0 (0.00-0.55): Backstep dash 15 studs away from target
		-- Stage 1 (0.55-1.70): +1.5 levitation, T-wing palms up, target lock
		-- Stage 2 (1.70-2.50): Wide forward chest convergence (~2 studs apart)
		-- Stage 3 (2.50-2.80): Left hip drop, right eye-level flick + recoil
		-- Stage 4 (2.80-4.00): Point hold (2.80-3.30) -> smooth descent & return (3.30-4.00)
		-- ====================================================================
		local tWingLSh = Vector3.new(6, -4, -90)
		local tWingRSh = Vector3.new(6, 4, 90)
		local tWingLEl = Vector3.new(10, 0, 0)
		local tWingREl = Vector3.new(10, 0, 0)
		local tWingLWr = Vector3.new(0, 180, 10)
		local tWingRWr = Vector3.new(0, -180, -10)

		local mergeLSh = Vector3.new(82, 16, -24)
		local mergeRSh = Vector3.new(82, -16, 24)
		local mergeLEl = Vector3.new(44, 0, 0)
		local mergeREl = Vector3.new(44, 0, 0)
		local mergeLWr = Vector3.new(8, 0, 0)
		local mergeRWr = Vector3.new(8, 0, 0)

		local flickRoot = Vector3.new(6, -8, 0)
		local flickWaist = Vector3.new(-6, 14, 0)
		local flickNeck = Vector3.new(4, -12, 0)
		local flickLSh = Vector3.new(-18, -10, -18)
		local flickLEl = Vector3.new(24, 0, 0)
		local flickRSh = Vector3.new(96, -4, 4)
		local flickREl = Vector3.new(4, 0, 0)
		local flickRWr = Vector3.new(24, 0, 0)

		local backstepDist = 15.0

		if t <= 0.55 then
			-- Stage 0: Tactical Backstep Leap (0.00s - 0.55s) before skill cast
			local backA = smootherStep(subProgress(t, 0, 0.52))
			local hopArc = math.sin(backA * math.pi)
			local spreadA = smootherStep(subProgress(t, 0.30, 0.55))
			liftY = 0.90 * hopArc + 1.50 * spreadA
			recoilZ = backstepDist * rigScale * backA
			legHoverAlpha = smootherStep(subProgress(t, 0.04, 0.30))

			local crouchRoot = Vector3.new(-10 * hopArc, 0, 0)
			local crouchWaist = Vector3.new(-14 * hopArc, 0, 0)
			local crouchNeck = Vector3.new(12 * hopArc, 0, 0)
			local dashLSh = lerpVec3(Vector3.new(0, 0, -6), Vector3.new(16, -12, -24), clamp01(backA * 2))
			local dashRSh = lerpVec3(Vector3.new(0, 0, 6), Vector3.new(16, 12, 24), clamp01(backA * 2))
			local dashEl = lerpVec3(Vector3.new(14, 0, 0), Vector3.new(52, 0, 0), clamp01(backA * 2))

			rootRotDeg = lerpVec3(crouchRoot, Vector3.new(-3, 0, 0), spreadA)
			waistDeg = lerpVec3(crouchWaist, Vector3.new(-5, 0, 0), spreadA)
			neckDeg = lerpVec3(crouchNeck, Vector3.new(6, 0, 0), spreadA)
			lShDeg = lerpVec3(dashLSh, tWingLSh, spreadA)
			rShDeg = lerpVec3(dashRSh, tWingRSh, spreadA)
			lElDeg = lerpVec3(dashEl, tWingLEl, spreadA)
			rElDeg = lerpVec3(dashEl, tWingREl, spreadA)
			lWrDeg = lerpVec3(Vector3.zero, tWingLWr, spreadA)
			rWrDeg = lerpVec3(Vector3.zero, tWingRWr, spreadA)
		elseif t <= 1.70 then
			-- Stage 1: Levitating T-Wing & Dual Polarity Charge at range (0.55s - 1.70s)
			local chargePulse = math.sin((t - 0.55) * 2.8) * 0.045
			local armBreath = math.sin((t - 0.55) * 3.2) * 1.4 * clamp01((t - 0.55) / 0.25)
			liftY = 1.50 + chargePulse
			recoilZ = backstepDist * rigScale
			legHoverAlpha = 1
			rootRotDeg = Vector3.new(-3, 0, 0)
			waistDeg = Vector3.new(-5 + armBreath * 0.3, 0, 0)
			neckDeg = Vector3.new(6, 0, 0)
			lShDeg = tWingLSh + Vector3.new(0, 0, -armBreath * 0.8)
			rShDeg = tWingRSh + Vector3.new(0, 0, armBreath * 0.8)
			lElDeg = tWingLEl
			rElDeg = tWingREl
			lWrDeg = tWingLWr
			rWrDeg = tWingRWr
		elseif t <= 2.50 then
			-- Stage 2: Arm Convergence & Spatial Fusion (1.70s - 2.50s)
			local arcA = easeInOutSine(subProgress(t, 1.70, 2.34))
			local compressA = smootherStep(subProgress(t, 2.22, 2.50))
			local vib = math.sin(t * 42) * 0.55 * clamp01(subProgress(t, 1.98, 2.50))
			liftY = 1.50 + 0.14 * compressA
			recoilZ = backstepDist * rigScale
			legHoverAlpha = 1
			rootRotDeg = lerpVec3(Vector3.new(-3, 0, 0), Vector3.new(-5, 0, 0), arcA)
			waistDeg = lerpVec3(Vector3.new(-5, 0, 0), Vector3.new(-11, 0, 0), arcA) + Vector3.new(vib * 0.35, 0, 0)
			neckDeg = lerpVec3(Vector3.new(6, 0, 0), Vector3.new(9, 0, 0), arcA)
			lShDeg = lerpVec3(tWingLSh, mergeLSh + Vector3.new(4 * compressA, 3 * compressA, 0), arcA) + Vector3.new(vib, 0, vib)
			rShDeg = lerpVec3(tWingRSh, mergeRSh + Vector3.new(4 * compressA, -3 * compressA, 0), arcA) - Vector3.new(vib, 0, vib)
			lElDeg = lerpVec3(tWingLEl, mergeLEl + Vector3.new(6 * compressA, 0, 0), arcA)
			rElDeg = lerpVec3(tWingREl, mergeREl + Vector3.new(6 * compressA, 0, 0), arcA)
			lWrDeg = lerpVec3(tWingLWr, mergeLWr, arcA)
			rWrDeg = lerpVec3(tWingRWr, mergeRWr, arcA)
		elseif t <= 2.80 then
			-- Stage 3: Finger-Flick Release & Hollow Purple Formation (2.50s - 2.80s)
			local snap = easeOutBack(subProgress(t, 2.50, 2.72))
			local wristSnap = easeOutCubic(subProgress(t, 2.50, 2.68))
			liftY = 1.64 - 0.12 * smootherStep(subProgress(t, 2.50, 2.80))
			recoilZ = (backstepDist + 0.65 * clamp01(snap)) * rigScale
			legHoverAlpha = 1
			rootRotDeg = lerpVec3(Vector3.new(-5, 0, 0), flickRoot, clamp01(snap))
			waistDeg = lerpVec3(Vector3.new(-11, 0, 0), flickWaist, clamp01(snap))
			neckDeg = lerpVec3(Vector3.new(9, 0, 0), flickNeck, clamp01(snap))
			lShDeg = lerpVec3(mergeLSh + Vector3.new(4, 3, 0), flickLSh, clamp01(snap))
			lElDeg = lerpVec3(mergeLEl + Vector3.new(6, 0, 0), flickLEl, clamp01(snap))
			lWrDeg = lerpVec3(mergeLWr, Vector3.zero, clamp01(snap))
			rShDeg = lerpVec3(mergeRSh + Vector3.new(4, -3, 0), flickRSh, clamp01(snap))
			rElDeg = lerpVec3(mergeREl + Vector3.new(6, 0, 0), flickREl, clamp01(snap))
			rWrDeg = lerpVec3(mergeRWr, flickRWr, wristSnap)
		elseif t <= 3.30 then
			-- Stage 4a: Follow-through point hold while Hollow Purple surges (2.80s - 3.30s)
			local holdA = easeInOutSine(subProgress(t, 2.80, 3.30))
			local settleWave = math.sin((t - 2.80) * 6.5) * 0.025 * (1 - holdA * 0.5)
			liftY = 1.52 + settleWave
			recoilZ = (backstepDist + 0.65 * (1 - holdA)) * rigScale
			legHoverAlpha = 1
			rootRotDeg = lerpVec3(flickRoot, Vector3.new(3, -6, 0), holdA)
			waistDeg = lerpVec3(flickWaist, Vector3.new(-4, 10, 0), holdA)
			neckDeg = lerpVec3(flickNeck, Vector3.new(4, -8, 0), holdA)
			lShDeg = flickLSh
			lElDeg = flickLEl
			lWrDeg = Vector3.zero
			rShDeg = lerpVec3(flickRSh, Vector3.new(92, -4, 4), holdA)
			rElDeg = flickREl
			rWrDeg = lerpVec3(flickRWr, Vector3.new(14, 0, 0), holdA)
		else
			-- Stage 4b: Smooth descent & glide forward back into stance (3.30s - 4.00s)
			local d = smootherStep(subProgress(t, 3.30, dur))
			local backReturn = smootherStep(subProgress(t, 3.30, 3.74))
			liftY = 1.52 * (1 - d)
			recoilZ = backstepDist * rigScale * (1 - backReturn)
			legHoverAlpha = 1 - d
			rootRotDeg = lerpVec3(Vector3.new(3, -6, 0), Vector3.zero, d)
			waistDeg = lerpVec3(Vector3.new(-4, 10, 0), Vector3.zero, d)
			neckDeg = lerpVec3(Vector3.new(4, -8, 0), Vector3.zero, d)
			lShDeg = lerpVec3(flickLSh, Vector3.new(0, 0, -6), d)
			lElDeg = lerpVec3(flickLEl, Vector3.new(14, 0, 0), d)
			lWrDeg = Vector3.zero
			rShDeg = lerpVec3(Vector3.new(92, -4, 4), Vector3.new(0, 0, 6), d)
			rElDeg = lerpVec3(flickREl, Vector3.new(14, 0, 0), d)
			rWrDeg = lerpVec3(Vector3.new(14, 0, 0), Vector3.zero, d)
		end
	end

	local legWave = math.sin(t * 2.8) * 2.2 * legHoverAlpha
	local lHipDeg = lerpVec3(Vector3.new(0, 0, -2), airLHip + Vector3.new(legWave, 0, 0), legHoverAlpha)
	local rHipDeg = lerpVec3(Vector3.new(0, 0, 2), airRHip - Vector3.new(legWave * 0.5, 0, 0), legHoverAlpha)
	local lKneeDeg = lerpVec3(Vector3.new(-3, 0, 0), airLKnee, legHoverAlpha)
	local rKneeDeg = lerpVec3(Vector3.new(-3, 0, 0), airRKnee, legHoverAlpha)
	local lAnkDeg = lerpVec3(Vector3.zero, airAnkle, legHoverAlpha)
	local rAnkDeg = lerpVec3(Vector3.zero, airAnkle, legHoverAlpha)

	local subtleHoverY = math.sin(t * 3.2) * 0.015 * rigScale * legHoverAlpha
	local pose: R15SkillPose = {
		Root = CFrame.new(0, subtleHoverY, 0) * radCF(rootRotDeg.X, rootRotDeg.Y, rootRotDeg.Z),
		Waist = radCF(waistDeg.X, waistDeg.Y, waistDeg.Z),
		Neck = radCF(neckDeg.X, neckDeg.Y, neckDeg.Z),
		LeftShoulder = radCF(lShDeg.X, lShDeg.Y, lShDeg.Z),
		RightShoulder = radCF(rShDeg.X, rShDeg.Y, rShDeg.Z),
		LeftElbow = radCF(lElDeg.X, lElDeg.Y, lElDeg.Z),
		RightElbow = radCF(rElDeg.X, rElDeg.Y, rElDeg.Z),
		LeftWrist = radCF(lWrDeg.X, lWrDeg.Y, lWrDeg.Z),
		RightWrist = radCF(rWrDeg.X, rWrDeg.Y, rWrDeg.Z),
		LeftHip = radCF(lHipDeg.X, lHipDeg.Y, lHipDeg.Z),
		RightHip = radCF(rHipDeg.X, rHipDeg.Y, rHipDeg.Z),
		LeftKnee = radCF(lKneeDeg.X, lKneeDeg.Y, lKneeDeg.Z),
		RightKnee = radCF(rKneeDeg.X, rKneeDeg.Y, rKneeDeg.Z),
		LeftAnkle = radCF(lAnkDeg.X, lAnkDeg.Y, lAnkDeg.Z),
		RightAnkle = radCF(rAnkDeg.X, rAnkDeg.Y, rAnkDeg.Z),
	}

	return pose, liftY, recoilZ
end

-- ============================================================================
-- DYNAMIC LIGHTING, MONOCHROME INVERSION FLASH & 3D CAMERA SHAKE
-- ============================================================================
local activeCamShakeConn: RBXScriptConnection? = nil
local activeCamShakeEnd = 0
local activeCamShakeDur = 0.35
local activeCamShakeAmp = 0
local activeCamShakeSteady = false

local function stopCameraShake()
	activeCamShakeEnd = 0
	activeCamShakeAmp = 0
	activeCamShakeSteady = false
	if activeCamShakeConn then
		activeCamShakeConn:Disconnect()
		activeCamShakeConn = nil
	end
end

local function triggerCameraShake(epicenter: Vector3, maxAmp: number, durationSec: number, isLocal: boolean, isSteady: boolean?)
	if not isLocal then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - epicenter).Magnitude > 180 then
		return
	end

	local cappedAmp = math.min(maxAmp, 0.30)
	local now = os.clock()
	if cappedAmp >= activeCamShakeAmp or now >= activeCamShakeEnd or isSteady then
		activeCamShakeAmp = cappedAmp
		activeCamShakeDur = math.min(durationSec, 0.40)
		activeCamShakeEnd = now + math.min(durationSec, 0.40)
		activeCamShakeSteady = (isSteady == true)
	end

	if not activeCamShakeConn or not activeCamShakeConn.Connected then
		activeCamShakeConn = RunService.RenderStepped:Connect(function()
			local curCam = Workspace.CurrentCamera
			local clk = os.clock()
			if not curCam or clk >= activeCamShakeEnd then
				stopCameraShake()
				return
			end
			local amp = if activeCamShakeSteady
				then activeCamShakeAmp
				else activeCamShakeAmp * clamp01((activeCamShakeEnd - clk) / math.max(0.01, activeCamShakeDur)) ^ 2
			local offX = (math.random() * 2 - 1) * amp
			local offY = (math.random() * 2 - 1) * amp * 0.85
			local offZ = (math.random() * 2 - 1) * amp * 0.35
			curCam.CFrame = curCam.CFrame * CFrame.new(offX, offY, offZ) * CFrame.Angles(offY * 0.015, offX * 0.015, 0)
		end)
	end
end

local function triggerLightingSurge(_tintColor: Color3, _bloomIntensity: number, _durationSec: number, _isLocal: boolean)
	-- Strictly zero Lighting ColorCorrection / Bloom mutations during skills
end

local function triggerMonochromeFlash(_isLocal: boolean, _durationSec: number)
	-- Strictly zero Lighting ColorCorrection mutations during skills
end

-- ============================================================================
-- SHADER ORB CONSTRUCTOR (HIGHLIGHT + 6 ORBITING TRAILS + 3 PARTICLES + LIGHT)
-- ============================================================================
local function createShaderOrb(
	parent: Instance,
	name: string,
	radius: number,
	coreColor: Color3,
	rimColor: Color3,
	lightRange: number,
	lightBrightness: number,
	mode: "Suction" | "Repulsion" | "Chaotic" | "Singularity",
	dualPurpleFillLight: boolean
): ShaderOrbHandle
	local orbModel = Instance.new("Model")
	orbModel.Name = name
	orbModel.Parent = parent

	local dia = radius * 2
	local isSingularity = (mode == "Singularity")
	local isPurpleOrb = isSingularity or (mode == "Chaotic")
	local coreDia = if isPurpleOrb then math.min(dia * 0.42, 4.6) else (dia * 0.56)
	local core = makeSafePart(
		orbModel,
		"ShaderCore",
		Enum.PartType.Ball,
		Vector3.new(coreDia, coreDia, coreDia),
		CFrame.identity,
		if isSingularity then Color3.fromRGB(4, 3, 10) elseif mode == "Chaotic" then Color3.fromRGB(210, 175, 255) else coreColor:Lerp(rimColor, 0.35),
		if isSingularity then Enum.Material.SmoothPlastic else Enum.Material.Neon,
		if isSingularity then 0 else 0.22
	)
	orbModel.PrimaryPart = core

	local shell = makeSafePart(
		orbModel,
		"ShaderRimShell",
		Enum.PartType.Ball,
		Vector3.new(dia, dia, dia),
		CFrame.identity,
		if isPurpleOrb then Color3.fromHex("#7E22CE") else rimColor,
		Enum.Material.Neon,
		if isPurpleOrb then 0.52 else 0.44
	)

	local swirlDia = dia * 0.86
	local swirlMesh: BasePart? = VFXToolkit.SpawnVFXMesh(
		orbModel,
		"Mesh_SwirlSphere",
		Vector3.new(swirlDia, swirlDia, swirlDia),
		CFrame.identity,
		if isPurpleOrb then Color3.fromRGB(168, 85, 247) else rimColor,
		Enum.Material.Neon,
		0.14
	)
	if swirlMesh then
		local swHL = Instance.new("Highlight")
		swHL.DepthMode = Enum.HighlightDepthMode.Occluded
		swHL.FillColor = if isPurpleOrb then Color3.fromHex("#9333EA") else rimColor
		swHL.FillTransparency = 0.58
		swHL.OutlineColor = Color3.new(1, 1, 1)
		swHL.OutlineTransparency = 0.14
		swHL.Parent = swirlMesh
	end

	local hl = Instance.new("Highlight")
	hl.Name = "OrbShaderHighlight"
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = if isPurpleOrb then Color3.fromHex("#9333EA") else rimColor
	hl.FillTransparency = 0.55
	hl.OutlineColor = rimColor
	hl.OutlineTransparency = 0.10
	hl.Parent = orbModel

	local pLight = Instance.new("PointLight")
	pLight.Name = "PrimaryOrbLight"
	pLight.Color = rimColor
	pLight.Brightness = math.clamp(lightBrightness * 1.45, 1.2, 3.0)
	pLight.Range = math.min(lightRange, 45)
	pLight.Shadows = false
	pLight.Parent = core

	local fillLight: PointLight? = nil
	if dualPurpleFillLight then
		local fl = Instance.new("PointLight")
		fl.Name = "OuterPurpleFillLight"
		fl.Color = Color3.fromRGB(168, 85, 247)
		fl.Brightness = 1.9
		fl.Range = math.clamp(radius * 4.5, 26, 44)
		fl.Shadows = false
		fl.Parent = shell
		fillLight = fl
	end

	local coreEmitter = Instance.new("ParticleEmitter")
	coreEmitter.Name = "PlasmaNebula"
	coreEmitter.Texture = VFXAssets.Textures.Ptc_PlasmaOrb
	coreEmitter.LightEmission = 0.90
	coreEmitter.Brightness = 4.2
	coreEmitter.LightInfluence = 0
	coreEmitter.Rate = 50
	coreEmitter.Lifetime = NumberRange.new(0.22, 0.42)
	coreEmitter.Speed = NumberRange.new(3, 9)
	coreEmitter.SpreadAngle = Vector2.new(180, 180)
	coreEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, radius * 0.80),
		NumberSequenceKeypoint.new(0.45, radius * 1.35),
		NumberSequenceKeypoint.new(1.0, 0),
	})
	coreEmitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(210, 175, 255)),
		ColorSequenceKeypoint.new(0.45, rimColor),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(15, 8, 28)),
	})
	coreEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.28),
		NumberSequenceKeypoint.new(0.6, 0.52),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	coreEmitter.Parent = core

	local streakEmitter = Instance.new("ParticleEmitter")
	streakEmitter.Name = "VelocityEnergyStreaks"
	streakEmitter.Texture = VFXAssets.Textures.Ptc_SparkStreak
	streakEmitter.LightEmission = 0.65
	streakEmitter.LightInfluence = 0
	streakEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	streakEmitter.Rate = 48
	streakEmitter.Lifetime = NumberRange.new(0.16, 0.30)
	if mode == "Suction" then
		streakEmitter.EmissionDirection = Enum.NormalId.Back
		streakEmitter.Speed = NumberRange.new(-32, -16)
		streakEmitter.Drag = 4
		streakEmitter.Squash = NumberSequence.new(-0.9, 1.5)
	else
		streakEmitter.Speed = NumberRange.new(20, 48)
		streakEmitter.Drag = 2
		streakEmitter.Squash = NumberSequence.new(0.8, 1.8)
	end
	streakEmitter.SpreadAngle = Vector2.new(180, 180)
	streakEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, radius * 0.28),
		NumberSequenceKeypoint.new(0.5, radius * 0.45),
		NumberSequenceKeypoint.new(1.0, 0.05),
	})
	streakEmitter.Color = ColorSequence.new(coreColor:Lerp(rimColor, 0.40), rimColor)
	streakEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.14),
		NumberSequenceKeypoint.new(0.7, 0.48),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	streakEmitter.Parent = core

	local moteEmitter = Instance.new("ParticleEmitter")
	moteEmitter.Name = "StarlightMotes"
	moteEmitter.Texture = if isPurpleOrb then VFXAssets.Textures.Ptc_DarkWispySmoke else VFXAssets.Textures.Ptc_SoftGlowOrb
	moteEmitter.LightEmission = if isPurpleOrb then 0.10 else 0.58
	moteEmitter.LightInfluence = 0
	moteEmitter.Rate = if isPurpleOrb then 44 else 28
	moteEmitter.Lifetime = NumberRange.new(0.35, 0.65)
	moteEmitter.Speed = NumberRange.new(4, 14)
	moteEmitter.SpreadAngle = Vector2.new(180, 180)
	moteEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.38 * math.max(1, radius * 0.7)),
		NumberSequenceKeypoint.new(1.0, if isPurpleOrb then 0.75 * radius else 0),
	})
	moteEmitter.Color = if isPurpleOrb
		then ColorSequence.new(rimColor, Color3.fromRGB(12, 8, 22))
		else ColorSequence.new(coreColor:Lerp(rimColor, 0.4), rimColor)
	moteEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.30),
		NumberSequenceKeypoint.new(1, 1),
	})
	moteEmitter.Parent = shell

	type SatelliteRibbon = {
		Carrier: Part,
		Angle: number,
		Speed: number,
		TiltCF: CFrame,
		OrbitRadius: number,
		Trail: Trail,
	}
	local satellites: { SatelliteRibbon } = {}
	local tilts = {
		radCF(24, 0, 15),
		radCF(-32, 42, -20),
		radCF(68, -28, 35),
	}
	for i = 1, 6 do
		local carrier = makeSafePart(
			orbModel,
			"RibbonSat_" .. tostring(i),
			Enum.PartType.Ball,
			Vector3.new(0.15, 0.15, 0.15),
			CFrame.identity,
			rimColor,
			Enum.Material.Neon,
			1
		)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.18 * math.max(0.8, radius * 0.65), 0)
		a0.Parent = carrier
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.18 * math.max(0.8, radius * 0.65), 0)
		a1.Parent = carrier

		local tr = Instance.new("Trail")
		tr.Name = "PlasmaRibbon_" .. tostring(i)
		tr.Texture = VFXAssets.Textures.Beam_VoidSmoke
		tr.TextureMode = Enum.TextureMode.Wrap
		tr.TextureLength = 5
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.LightEmission = 0.60
		tr.LightInfluence = 0
		tr.FaceCamera = true
		tr.Lifetime = 0.24
		tr.MinLength = 0.08
		tr.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(210, 175, 255)),
			ColorSequenceKeypoint.new(0.35, rimColor),
			ColorSequenceKeypoint.new(1.0, rimColor),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.18),
			NumberSequenceKeypoint.new(0.55, 0.48),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.0),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1.0, 0.0),
		})
		tr.Parent = carrier

		local tiltIdx = ((i - 1) % 3) + 1
		local dirSign = if i % 2 == 1 then 1 else -1
		table.insert(satellites, {
			Carrier = carrier,
			Angle = ((i - 1) / 6) * math.pi * 2,
			Speed = dirSign * (13.0 + (i % 3) * 2.2),
			TiltCF = tilts[tiltIdx],
			OrbitRadius = radius * (1.22 + (i % 2) * 0.22),
			Trail = tr,
		})
	end

	local destroyed = false
	local baseCoreScale = dia * 0.62
	local baseShellScale = dia
	local swirlSpinVec = Vector3.zero

	local handle: ShaderOrbHandle = {
		Model = orbModel,
		Root = core,
		SetCFrame = function(_self: ShaderOrbHandle, cf: CFrame, dt: number, scaleMult: number?)
			if destroyed or not orbModel.Parent then
				return
			end
			local sc = scaleMult or 1.0
			core.CFrame = cf
			shell.CFrame = cf
			local cSz = baseCoreScale * sc
			local sSz = baseShellScale * sc
			core.Size = Vector3.new(cSz, cSz, cSz)
			shell.Size = Vector3.new(sSz, sSz, sSz)

			if swirlMesh and swirlMesh.Parent then
				swirlSpinVec += Vector3.new(8.5, 11.5, 6.5) * dt
				swirlMesh.CFrame = cf * CFrame.Angles(swirlSpinVec.X, swirlSpinVec.Y, swirlSpinVec.Z)
				local swSz = swirlDia * sc
				swirlMesh.Size = Vector3.new(swSz, swSz, swSz)
			end

			for _, sat in ipairs(satellites) do
				sat.Angle += sat.Speed * dt
				local localOff = sat.TiltCF * CFrame.Angles(0, sat.Angle, 0) * CFrame.new(sat.OrbitRadius * sc, 0, 0)
				sat.Carrier.CFrame = cf * localOff
			end
		end,
		Destroy = function(_self: ShaderOrbHandle)
			if destroyed then
				return
			end
			destroyed = true
			pLight.Enabled = false
			if fillLight then
				fillLight.Enabled = false
			end
			coreEmitter.Enabled = false
			streakEmitter.Enabled = false
			moteEmitter.Enabled = false
			for _, sat in ipairs(satellites) do
				sat.Trail.Enabled = false
			end
			if orbModel.Parent then
				orbModel:Destroy()
			end
		end,
	}

	return handle
end

-- ============================================================================
-- SMOOTH CYLINDER LIGHTNING, SPATIAL FRACTURES, SONIC CONE & SCORCH TRENCH
-- ============================================================================
local function spawnLightningBolt(
	parent: Instance,
	startPos: Vector3,
	endPos: Vector3,
	segments: number,
	jitter: number,
	thickness: number,
	color: Color3,
	lifeSec: number,
	isBlackCore: boolean?
)
	local totalVec = endPos - startPos
	if totalVec.Magnitude < 0.05 then
		return
	end

	local anchor = makeSafePart(parent, "TexturedBoltAnchor", Enum.PartType.Ball, Vector3.new(0.1, 0.1, 0.1), CFrame.identity, color, Enum.Material.Neon, 1)
	local a0 = Instance.new("Attachment")
	a0.WorldPosition = startPos
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.WorldPosition = endPos
	a1.Parent = anchor

	local curveAmp = math.max(0.6, jitter * 1.45)
	local beam = Instance.new("Beam")
	beam.Name = if isBlackCore then "BlackCoreBoltBeam" else "JaggedLightningBeam"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Texture = if isBlackCore then VFXAssets.Textures.Beam_BlackLightningCore else VFXAssets.Textures.Beam_LightningJagged
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.Segments = math.max(8, segments * 2)
	beam.FaceCamera = true
	beam.CurveSize0 = (math.random() * 2 - 1) * curveAmp
	beam.CurveSize1 = (math.random() * 2 - 1) * curveAmp
	beam.LightEmission = if isBlackCore then 0 else 0.68
	beam.LightInfluence = 0
	local beamWidth = math.max(0.45, thickness * (if isBlackCore then 7.2 else 5.2))
	beam.Width0 = beamWidth
	beam.Width1 = beamWidth * 0.72
	beam.Color = if isBlackCore then ColorSequence.new(Color3.new(1, 1, 1)) else ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	beam.Transparency = NumberSequence.new(0.04)
	beam.Parent = anchor

	local fadeVal = Instance.new("NumberValue")
	fadeVal.Value = 0.04
	fadeVal.Parent = anchor
	fadeVal:GetPropertyChangedSignal("Value"):Connect(function()
		if beam.Parent then
			beam.Transparency = NumberSequence.new(math.clamp(fadeVal.Value, 0, 1))
		end
	end)
	TweenService:Create(fadeVal, TweenInfo.new(lifeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Value = 1,
	}):Play()

	task.delay(lifeSec + 0.05, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function spawnSpatialFractureCracks(parent: Instance, centerPos: Vector3, lookDir: Vector3, scale: number, durationSec: number)
	local baseDir = if lookDir.Magnitude > 0.05 then lookDir.Unit else Vector3.new(0, 0, -1)
	local baseCF = CFrame.lookAt(centerPos, centerPos + baseDir)

	local anchor = makeSafePart(parent, "SpaceShatterAnchor", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), baseCF, Color3.fromRGB(168, 85, 247), Enum.Material.Neon, 1)
	emitOneShotTextureBurst(
		anchor,
		"SpaceShatterBurst",
		VFXAssets.Textures.FX_SpaceShatter,
		ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(168, 85, 247)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.2 * scale),
			NumberSequenceKeypoint.new(0.35, 9.5 * scale),
			NumberSequenceKeypoint.new(1, 13.5 * scale),
		}),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(0.65, 0.42),
			NumberSequenceKeypoint.new(1, 1),
		}),
		NumberRange.new(durationSec * 0.9, durationSec * 1.1),
		0.95,
		2
	)
	emitOneShotTextureBurst(
		anchor,
		"FractureImpactStar",
		VFXAssets.Textures.Ptc_ImpactStar4,
		ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(192, 132, 252)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.5 * scale),
			NumberSequenceKeypoint.new(0.3, 8.2 * scale),
			NumberSequenceKeypoint.new(1, 0),
		}),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		NumberRange.new(durationSec * 0.65, durationSec * 0.85),
		1,
		1
	)

	task.delay(durationSec + 0.14, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function spawnSonicMachCone(parent: Instance, handPos: Vector3, lookDir: Vector3, scale: number)
	local fwd = if lookDir.Magnitude > 0.05 then lookDir.Unit else Vector3.new(0, 0, -1)
	local cf = CFrame.lookAt(handPos, handPos + fwd)
	local meshParts: { BasePart } = {}

	for c = 1, 2 do
		local coneDia = (3.4 + c * 2.2) * scale
		local coneLen = (4.6 + c * 1.8) * scale
		local coneColor = if c == 1 then Color3.fromRGB(210, 175, 255) else Color3.fromRGB(168, 85, 247)
		local startConeCF = cf * CFrame.new(0, 0, -c * 1.2 * scale)
		local cone = VFXToolkit.SpawnVFXMesh(
			parent,
			"Mesh_WindCone",
			Vector3.new(coneDia, coneDia, coneLen),
			startConeCF,
			coneColor,
			Enum.Material.Neon,
			if c == 1 then 0.16 else 0.28
		)
		table.insert(meshParts, cone)
		TweenService:Create(cone, TweenInfo.new(0.34, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			CFrame = startConeCF * CFrame.new(0, 0, -4.5 * scale),
			Size = Vector3.new(coneDia * 2.2, coneDia * 2.2, coneLen * 1.45),
			Transparency = 1,
		}):Play()

		local ringDia = (3.6 + c * 2.6) * scale
		local ringCF = startConeCF * CFrame.Angles(math.rad(90), 0, 0)
		local shockRing = VFXToolkit.SpawnVFXMesh(
			parent,
			"Mesh_ShockRing",
			Vector3.new(ringDia, 0.26 * scale, ringDia),
			ringCF,
			if c == 1 then Color3.fromRGB(210, 175, 255) else Color3.fromRGB(147, 51, 234),
			Enum.Material.Neon,
			0.12
		)
		table.insert(meshParts, shockRing)
		TweenService:Create(shockRing, TweenInfo.new(0.34, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			CFrame = ringCF * CFrame.new(0, 2.8 * scale, 0),
			Size = Vector3.new(ringDia * 2.4, 0.08 * scale, ringDia * 2.4),
			Transparency = 1,
		}):Play()
	end

	local burstPart = makeSafePart(parent, "MachRingPtcHub", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), cf, Color3.fromRGB(210, 175, 255), Enum.Material.Neon, 1)
	table.insert(meshParts, burstPart)
	emitOneShotTextureBurst(
		burstPart,
		"MachSharpRingBurst",
		VFXAssets.Textures.Ptc_ShockRingSharp,
		ColorSequence.new(Color3.fromRGB(210, 175, 255), Color3.fromRGB(168, 85, 247)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.5 * scale),
			NumberSequenceKeypoint.new(1, 14.5 * scale),
		}),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.20),
			NumberSequenceKeypoint.new(1, 1),
		}),
		NumberRange.new(0.28, 0.36),
		0.65,
		2
	)

	task.delay(0.42, function()
		for _, rp in ipairs(meshParts) do
			if rp.Parent then
				rp:Destroy()
			end
		end
	end)
end

local function spawnScorchAndTumblingSlabs(parent: Instance, groundPos: Vector3, sideDir: Vector3, scaleMult: number)
	local trenchFwd = Vector3.new(-sideDir.Z, 0, sideDir.X)
	spawnGroundDecalPlate(
		parent,
		"CataclysmTrenchDecal",
		groundPos,
		trenchFwd,
		6.8 * scaleMult,
		8.2 * scaleMult,
		VFXAssets.Textures.Ground_LinearTrench,
		Color3.fromRGB(115, 55, 195),
		0.06,
		1.85
	)
	spawnParabolicDebrisShards(parent, groundPos, trenchFwd, sideDir, 4, 0.30 * scaleMult, 0.65 * scaleMult, false)
end

-- ============================================================================
-- MULTI-STAGE CATACLYSMIC DETONATION (MONUMENTAL SUPERNOVA DOME)
-- ============================================================================
local function spawnCataclysmicDetonation(
	parent: Instance,
	impactPos: Vector3,
	groundY: number,
	diameter: number,
	pillarHeight: number,
	primaryCol: Color3,
	secondaryCol: Color3,
	isEndless: boolean,
	isLocal: boolean
)
	local implodeBlack = makeSafePart(
		parent,
		"DetonateImplodeBlack",
		Enum.PartType.Ball,
		Vector3.new(diameter * 0.34, diameter * 0.34, diameter * 0.34),
		CFrame.new(impactPos),
		Color3.fromRGB(6, 4, 14),
		Enum.Material.SmoothPlastic,
		0
	)
	local implodeWhite = makeSafePart(
		parent,
		"DetonateImplodeWhite",
		Enum.PartType.Ball,
		Vector3.new(diameter * 0.42, diameter * 0.42, diameter * 0.42),
		CFrame.new(impactPos),
		secondaryCol:Lerp(Color3.fromRGB(210, 175, 255), 0.35),
		Enum.Material.Neon,
		0.48
	)
	TweenService:Create(implodeBlack, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = Vector3.new(0.5, 0.5, 0.5),
	}):Play()
	TweenService:Create(implodeWhite, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = Vector3.new(0.8, 0.8, 0.8),
		Transparency = 0.42,
	}):Play()

	task.delay(0.10, function()
		if implodeBlack.Parent then
			implodeBlack:Destroy()
		end
		if implodeWhite.Parent then
			implodeWhite:Destroy()
		end
		if not parent.Parent then
			return
		end

		triggerCameraShake(impactPos, 0.30, 0.35, isLocal)

		local domeModel = Instance.new("Model")
		domeModel.Name = "CataclysmSupernova"
		domeModel.Parent = parent

		local innerFlash = makeSafePart(
			domeModel,
			"SupernovaCore",
			Enum.PartType.Ball,
			Vector3.new(3.5, 3.5, 3.5),
			CFrame.new(impactPos),
			secondaryCol:Lerp(Color3.fromRGB(210, 175, 255), 0.30),
			Enum.Material.Neon,
			0.42
		)
		local midDome = makeSafePart(domeModel, "SupernovaMid", Enum.PartType.Ball, Vector3.new(4.5, 4.5, 4.5), CFrame.new(impactPos), primaryCol, Enum.Material.Neon, 0.36)
		local outerDome = makeSafePart(domeModel, "SupernovaOuter", Enum.PartType.Ball, Vector3.new(5.5, 5.5, 5.5), CFrame.new(impactPos), secondaryCol, Enum.Material.Neon, 0.52)

		local hl = Instance.new("Highlight")
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = primaryCol
		hl.FillTransparency = 0.88
		hl.OutlineColor = secondaryCol
		hl.OutlineTransparency = 0.18
		hl.Parent = domeModel

		local dLight = Instance.new("PointLight")
		dLight.Color = primaryCol
		dLight.Brightness = 1.6
		dLight.Range = math.clamp(diameter, 24, 40)
		dLight.Shadows = false
		dLight.Parent = innerFlash

		local dur = if isEndless then 0.96 else 0.78
		TweenService:Create(innerFlash, TweenInfo.new(dur * 0.65, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Size = Vector3.new(diameter * 0.64, diameter * 0.64, diameter * 0.64),
			Transparency = 1,
		}):Play()
		TweenService:Create(midDome, TweenInfo.new(dur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Size = Vector3.new(diameter, diameter, diameter),
			Transparency = 1,
		}):Play()
		TweenService:Create(outerDome, TweenInfo.new(dur * 1.12, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Size = Vector3.new(diameter * 1.24, diameter * 1.24, diameter * 1.24),
			Transparency = 1,
		}):Play()
		TweenService:Create(dLight, TweenInfo.new(dur * 1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 0,
		}):Play()
		TweenService:Create(hl, TweenInfo.new(dur * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FillTransparency = 1,
			OutlineTransparency = 1,
		}):Play()

		-- Clean Layered Ground_LinearTrench + FX_SpaceShatter ground decals + parabolic debris shards (NO giant Mesh_CraterBowl blob)
		local groundImpactPos = Vector3.new(impactPos.X, groundY, impactPos.Z)
		spawnGroundDecalPlate(
			parent,
			"CataclysmImpactDecal",
			groundImpactPos,
			Vector3.new(0, 0, -1),
			diameter * 0.78,
			diameter * 0.78,
			VFXAssets.Textures.Ground_LinearTrench,
			Color3.fromRGB(115, 55, 195),
			0.06,
			2.10
		)
		spawnGroundDecalPlate(
			parent,
			"CataclysmShatterGroundDecal",
			groundImpactPos,
			Vector3.new(0.7, 0, -0.7),
			diameter * 0.64,
			diameter * 0.64,
			VFXAssets.Textures.FX_SpaceShatter,
			secondaryCol,
			0.12,
			1.95
		)
		spawnParabolicDebrisShards(parent, groundImpactPos, Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), 12, 0.35, 0.85, true)
		emitOneShotTextureBurst(
			innerFlash,
			"CataclysmSpaceShatter",
			VFXAssets.Textures.FX_SpaceShatter,
			ColorSequence.new(Color3.new(1, 1, 1), primaryCol),
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 6),
				NumberSequenceKeypoint.new(0.45, diameter * 0.85),
				NumberSequenceKeypoint.new(1, diameter * 1.15),
			}),
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) }),
			NumberRange.new(0.55, 0.72),
			0.95,
			2
		)
		emitOneShotTextureBurst(
			innerFlash,
			"CataclysmImpactStar",
			VFXAssets.Textures.Ptc_ImpactStar4,
			ColorSequence.new(Color3.new(1, 1, 1), secondaryCol),
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 8),
				NumberSequenceKeypoint.new(0.3, diameter * 0.72),
				NumberSequenceKeypoint.new(1, 0),
			}),
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			NumberRange.new(0.32, 0.44),
			1,
			2
		)

		-- 4 smooth concentric 3D Mesh_ShockRing shockwave rings
		for r = 1, 4 do
			task.delay((r - 1) * 0.05, function()
				if not parent.Parent then
					return
				end
				local ringPos = Vector3.new(impactPos.X, groundY + 0.18 + (r - 1) * 0.08, impactPos.Z)
				local ringCol = if r % 2 == 1 then primaryCol else secondaryCol
				local shockRing = createVFXMesh(
					parent,
					"Mesh_ShockRing",
					Vector3.new(6, 0.42, 6),
					CFrame.new(ringPos),
					ringCol,
					Enum.Material.Neon,
					0.06
				)
				local ringTarget: BasePart = shockRing
					or makeHorizDisc(
						parent,
						"CraterShockRing_" .. tostring(r),
						6,
						0.36,
						ringPos,
						ringCol,
						Enum.Material.Neon,
						0.08
					)
				local targetDia = diameter * (0.95 + r * 0.24)
				local endSz = if shockRing then Vector3.new(targetDia, 0.08, targetDia) else Vector3.new(0.06, targetDia, targetDia)
				TweenService:Create(ringTarget, TweenInfo.new(dur * 0.95, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = endSz,
					Transparency = 1,
				}):Play()
				task.delay(dur + 0.05, function()
					if ringTarget.Parent then
						ringTarget:Destroy()
					end
				end)
			end)
		end

		-- Monumental sky-to-ground Cylinder beam pillar
		local skyPillar = makeSafePart(
			parent,
			"CataclysmSkyPillar",
			Enum.PartType.Cylinder,
			Vector3.new(pillarHeight, 5.5, 5.5),
			CFrame.new(impactPos.X, groundY + pillarHeight * 0.5, impactPos.Z) * HORIZ_CYL_ROT,
			if isEndless then primaryCol else secondaryCol,
			Enum.Material.Neon,
			0.10
		)
		TweenService:Create(skyPillar, TweenInfo.new(dur * 1.08, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Size = Vector3.new(pillarHeight * 1.08, diameter * 0.42, diameter * 0.42),
			Transparency = 1,
		}):Play()

		-- 16 radial sky-to-ground textured lightning bolts (alternating BlackLightningCore + LightningJagged)
		for i = 1, 16 do
			local ang = ((i - 1) / 16) * math.pi * 2 + math.random() * 0.2
			local rDist = (0.35 + math.random() * 0.55) * diameter * 0.5
			local gPt = Vector3.new(impactPos.X + math.cos(ang) * rDist, groundY + 0.2, impactPos.Z + math.sin(ang) * rDist)
			local topPt = Vector3.new(impactPos.X + math.cos(ang) * (rDist * 0.4), groundY + pillarHeight * 0.48 + math.random() * 10, impactPos.Z + math.sin(ang) * (rDist * 0.4))
			spawnLightningBolt(parent, topPt, gPt, 7, 1.5, 0.24, if i % 2 == 0 then primaryCol else secondaryCol, 0.52, (i % 3 == 0))
		end

		-- Lingering void embers & wispy dark smoke rising from crater
		local emberDisc = makeHorizDisc(parent, "CraterVoidEmbers", diameter * 0.42, 0.12, Vector3.new(impactPos.X, groundY + 0.12, impactPos.Z), primaryCol, Enum.Material.Neon, 1)
		local emberEmitter = Instance.new("ParticleEmitter")
		emberEmitter.Name = "VoidFireEmbers"
		emberEmitter.Texture = VFXAssets.Textures.Ptc_SoftGlowOrb
		emberEmitter.LightEmission = 0.65
		emberEmitter.LightInfluence = 0
		emberEmitter.Rate = 65
		emberEmitter.Lifetime = NumberRange.new(0.55, 1.15)
		emberEmitter.Speed = NumberRange.new(4, 14)
		emberEmitter.EmissionDirection = Enum.NormalId.Right
		emberEmitter.SpreadAngle = Vector2.new(35, 35)
		emberEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.5, 0.42),
			NumberSequenceKeypoint.new(1, 0),
		})
		emberEmitter.Color = ColorSequence.new(secondaryCol, primaryCol)
		emberEmitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.7, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		emberEmitter.Parent = emberDisc

		local smokeEmitter = Instance.new("ParticleEmitter")
		smokeEmitter.Name = "CataclysmDarkSmoke"
		smokeEmitter.Texture = VFXAssets.Textures.Ptc_DarkWispySmoke
		smokeEmitter.LightEmission = 0.10
		smokeEmitter.LightInfluence = 0.25
		smokeEmitter.Rate = 48
		smokeEmitter.Lifetime = NumberRange.new(0.85, 1.55)
		smokeEmitter.Speed = NumberRange.new(5, 15)
		smokeEmitter.SpreadAngle = Vector2.new(60, 60)
		smokeEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.8),
			NumberSequenceKeypoint.new(0.5, 5.4),
			NumberSequenceKeypoint.new(1, 7.6),
		})
		smokeEmitter.Color = ColorSequence.new(Color3.fromRGB(59, 7, 100), Color3.fromRGB(8, 6, 12))
		smokeEmitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		smokeEmitter.Parent = emberDisc

		task.delay(0.95, function()
			emberEmitter.Enabled = false
			smokeEmitter.Enabled = false
		end)
		task.delay(dur * 1.18 + 0.05, function()
			if domeModel.Parent then
				domeModel:Destroy()
			end
			if skyPillar.Parent then
				skyPillar:Destroy()
			end
		end)
		task.delay(2.55, function()
			if emberDisc.Parent then
				emberDisc:Destroy()
			end
		end)
	end)
end

-- ============================================================================
-- BASE GOJO (JJK_Gojo) 3.50s 4-STAGE HOLLOW PURPLE CINEMATIC SYSTEM
-- ============================================================================
type ChainedBeamHandle = {
	AnchorPart: Part,
	Attachments: { Attachment },
	Beams: { Beam },
	Update: (self: ChainedBeamHandle, a: Vector3, b: Vector3, jitterAmp: number, width0: number, width1: number) -> (),
	SetTransparency: (self: ChainedBeamHandle, alpha: number) -> (),
	Destroy: (self: ChainedBeamHandle) -> (),
}

type TrenchBeamEntry = {
	Handle: ChainedBeamHandle,
	AnchorA: Vector3,
	AnchorB: Vector3,
	SpawnClk: number,
	LifeSec: number,
}

type BasePolarityOrbHandle = {
	MainPart: Part,
	SetCFrame: (cf: CFrame, scaleMult: number) -> (),
	SpawnPulseRing: (pos: Vector3, lookDir: Vector3) -> (),
	Destroy: () -> (),
}

type BasePurpleHandle = {
	Carrier: Part,
	OuterDiameter: number,
	Update: (cf: CFrame, dt: number, scaleMult: number, launching: boolean) -> (),
	SpawnNoseConicalShock: (cf: CFrame) -> (),
	Destroy: () -> (),
}

local function createChainedLightningBeam(
	parent: Instance,
	namePrefix: string,
	linkCount: number,
	beamColor: ColorSequence,
	width0: number,
	width1: number,
	textureId: string?,
	lightEmission: number?
): ChainedBeamHandle
	local anchor = makeSafePart(
		parent,
		namePrefix .. "_Anchor",
		Enum.PartType.Ball,
		Vector3.new(0.1, 0.1, 0.1),
		CFrame.identity,
		Color3.new(1, 1, 1),
		Enum.Material.Neon,
		1
	)
	local nodeCount = math.max(3, linkCount + 1)
	local atts: { Attachment } = {}
	for i = 1, nodeCount do
		local att = Instance.new("Attachment")
		att.Name = "Node_" .. tostring(i)
		att.Parent = anchor
		table.insert(atts, att)
	end

	local resolvedTex = textureId or VFXAssets.Textures.Beam_LightningJagged
	local resolvedEmission = if lightEmission ~= nil then math.min(lightEmission, 0.68) else 0.68
	local beams: { Beam } = {}
	for i = 1, nodeCount - 1 do
		local bm = Instance.new("Beam")
		bm.Name = namePrefix .. "_Seg_" .. tostring(i)
		bm.Attachment0 = atts[i]
		bm.Attachment1 = atts[i + 1]
		bm.Texture = resolvedTex
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.TextureLength = 1
		bm.Segments = 4
		bm.FaceCamera = true
		bm.LightEmission = resolvedEmission
		bm.LightInfluence = 0
		bm.Width0 = width0
		bm.Width1 = width1
		bm.Color = beamColor
		bm.Transparency = NumberSequence.new(0.04)
		bm.Parent = anchor
		table.insert(beams, bm)
	end

	local destroyed = false
	local handle: ChainedBeamHandle = {
		AnchorPart = anchor,
		Attachments = atts,
		Beams = beams,
		Update = function(_self: ChainedBeamHandle, a: Vector3, b: Vector3, jitterAmp: number, w0: number, w1: number)
			if destroyed or not anchor.Parent then
				return
			end
			local delta = b - a
			if delta.Magnitude < 0.05 then
				for _, att in ipairs(atts) do
					att.Position = a
				end
				return
			end
			local fwd = delta.Unit
			local upRef = if math.abs(fwd.Y) > 0.92 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
			local right = fwd:Cross(upRef).Unit
			local up = right:Cross(fwd).Unit

			local totalNodes = #atts
			for i = 1, totalNodes do
				local frac = (i - 1) / (totalNodes - 1)
				if i == 1 then
					atts[i].Position = a
				elseif i == totalNodes then
					atts[i].Position = b
				else
					local env = math.sin(frac * math.pi)
					local ox = (math.random() * 2 - 1) * jitterAmp * env
					local oy = (math.random() * 2 - 1) * jitterAmp * env
					atts[i].Position = a:Lerp(b, frac) + right * ox + up * oy
				end
			end
			for _, bm in ipairs(beams) do
				bm.Width0 = w0
				bm.Width1 = w1
			end
		end,
		SetTransparency = function(_self: ChainedBeamHandle, alpha: number)
			if destroyed or not anchor.Parent then
				return
			end
			local ns = NumberSequence.new(math.clamp(alpha, 0, 1))
			for _, bm in ipairs(beams) do
				bm.Transparency = ns
			end
		end,
		Destroy = function(_self: ChainedBeamHandle)
			if destroyed then
				return
			end
			destroyed = true
			if anchor.Parent then
				anchor:Destroy()
			end
		end,
	}
	return handle
end

local function getModelPartPosition(model: Model?, partName: string, fallback: Vector3): Vector3
	if model and model.Parent then
		local part = model:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			return part.Position
		end
	end
	return fallback
end

local function createBasePolarityOrb(parent: Instance, isRed: boolean, scaleUnit: number)
	local model = Instance.new("Model")
	model.Name = if isRed then "GojoBaseReversalRed" else "GojoBaseLapseBlue"
	model.Parent = parent

	local baseSize = 1.2 * scaleUnit
	local col = if isRed then Color3.fromRGB(239, 68, 68) else Color3.fromRGB(0, 102, 255)

	local mainPart = makeSafePart(
		model,
		"PolarityBody",
		Enum.PartType.Ball,
		Vector3.new(baseSize, baseSize, baseSize),
		CFrame.identity,
		col,
		Enum.Material.Neon,
		if isRed then 0.20 else 0.04
	)
	model.PrimaryPart = mainPart

	local subSize = if isRed then 0.66 * scaleUnit else 1.55 * scaleUnit
	local subPart = makeSafePart(
		model,
		if isRed then "RedWhiteCore" else "BlueForceFieldShell",
		Enum.PartType.Ball,
		Vector3.new(subSize, subSize, subSize),
		CFrame.identity,
		if isRed then Color3.fromRGB(255, 165, 185) else col,
		if isRed then Enum.Material.Neon else Enum.Material.ForceField,
		if isRed then 0.25 else 0.22
	)

	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = col
	hl.FillTransparency = 0.88
	hl.OutlineColor = if isRed then Color3.fromHex("#EF4444") else Color3.fromRGB(56, 189, 248)
	hl.OutlineTransparency = 0.16
	hl.Parent = model

	local light = Instance.new("PointLight")
	light.Color = col
	light.Range = 22
	light.Brightness = if isRed then 1.4 else 1.2
	light.Shadows = false
	light.Parent = mainPart

	local ringEmitter = Instance.new("ParticleEmitter")
	ringEmitter.Name = if isRed then "OutwardShockRings" else "InwardPullRings"
	ringEmitter.Texture = VFXAssets.Textures.Ptc_ShockRingSharp
	ringEmitter.LightEmission = 0.65
	ringEmitter.LightInfluence = 0
	ringEmitter.LockedToPart = true
	ringEmitter.Rate = 24
	ringEmitter.Lifetime = NumberRange.new(0.28, 0.38)
	ringEmitter.Speed = NumberRange.new(0, 0)
	if isRed then
		ringEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 4.8),
			NumberSequenceKeypoint.new(1, 8),
		})
		ringEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 185, 200), col)
		ringEmitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
	else
		ringEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 6),
			NumberSequenceKeypoint.new(0.55, 2.4),
			NumberSequenceKeypoint.new(1, 0),
		})
		ringEmitter.Color = ColorSequence.new(col, Color3.fromRGB(145, 205, 255))
		ringEmitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.88),
			NumberSequenceKeypoint.new(0.55, 0.36),
			NumberSequenceKeypoint.new(1, 0.15),
		})
	end
	ringEmitter.Parent = mainPart

	local plasmaOrbEmitter = Instance.new("ParticleEmitter")
	plasmaOrbEmitter.Name = "PolarityPlasmaGlow"
	plasmaOrbEmitter.Texture = VFXAssets.Textures.Ptc_PlasmaOrb
	plasmaOrbEmitter.LightEmission = 0.62
	plasmaOrbEmitter.LightInfluence = 0
	plasmaOrbEmitter.LockedToPart = true
	plasmaOrbEmitter.Rate = 18
	plasmaOrbEmitter.Lifetime = NumberRange.new(0.24, 0.36)
	plasmaOrbEmitter.Speed = NumberRange.new(0, 0)
	plasmaOrbEmitter.RotSpeed = NumberRange.new(-90, 90)
	plasmaOrbEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2 * scaleUnit),
		NumberSequenceKeypoint.new(0.5, 3.0 * scaleUnit),
		NumberSequenceKeypoint.new(1, 1.4 * scaleUnit),
	})
	plasmaOrbEmitter.Color = ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.35), col)
	plasmaOrbEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(0.6, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	plasmaOrbEmitter.Parent = mainPart

	local flowEmitter = Instance.new("ParticleEmitter")
	flowEmitter.Name = if isRed then "CrimsonStreaks" else "PulledSwirlDust"
	flowEmitter.Texture = if isRed then VFXAssets.Textures.Ptc_SparkStreak else VFXAssets.Textures.Ptc_DarkWispySmoke
	flowEmitter.LightEmission = if isRed then 0.65 else 0.10
	flowEmitter.LightInfluence = if isRed then 0 else 0.2
	flowEmitter.SpreadAngle = Vector2.new(180, 180)
	if isRed then
		flowEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		flowEmitter.Rate = 48
		flowEmitter.Lifetime = NumberRange.new(0.18, 0.30)
		flowEmitter.Speed = NumberRange.new(20, 42)
		flowEmitter.Drag = 2
		flowEmitter.Squash = NumberSequence.new(1.1, 2.2)
		flowEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.5, 0.28),
			NumberSequenceKeypoint.new(1, 0.04),
		})
		flowEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 175, 195), col)
	else
		flowEmitter.Rate = 38
		flowEmitter.Lifetime = NumberRange.new(0.28, 0.48)
		flowEmitter.Speed = NumberRange.new(-16, -6)
		flowEmitter.Drag = 3.5
		flowEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(0.6, 0.34),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		flowEmitter.Color = ColorSequence.new(Color3.fromRGB(100, 116, 139), col)
	end
	flowEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.75, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	flowEmitter.Parent = mainPart

	local pullDebris: { { Part: MeshPart, BaseAngle: number, Radius: number, YOff: number } } = {}
	if not isRed then
		for i = 1, 3 do
			local deb = createVFXMesh(
				model,
				"Mesh_DebrisRock",
				Vector3.new(0.32 * scaleUnit, 0.48 * scaleUnit, 0.28 * scaleUnit),
				CFrame.identity,
				Color3.fromRGB(58, 64, 84),
				Enum.Material.Slate,
				0.08
			)
			if deb then
				deb.Name = "BlueInwardRock_" .. tostring(i)
				table.insert(pullDebris, {
					Part = deb,
					BaseAngle = ((i - 1) / 3) * math.pi * 2,
					Radius = (2.6 + i * 0.55) * scaleUnit,
					YOff = (i - 2) * 0.45 * scaleUnit,
				})
			end
		end
	end

	local orbClkStart = os.clock()
	local destroyed = false
	local function setCFrame(cf: CFrame, scaleMult: number)
		if destroyed or not model.Parent then
			return
		end
		mainPart.CFrame = cf
		subPart.CFrame = cf
		local m = math.max(0.05, scaleMult)
		mainPart.Size = Vector3.new(baseSize * m, baseSize * m, baseSize * m)
		subPart.Size = Vector3.new(subSize * m, subSize * m, subSize * m)
		local age = os.clock() - orbClkStart
		for idx, pd in ipairs(pullDebris) do
			if pd.Part.Parent then
				local cycle = ((age * 1.45 + (idx - 1) * 0.33) % 1)
				local curR = pd.Radius * (1 - cycle * 0.82)
				local curAng = pd.BaseAngle + age * 6.5 + cycle * 4.2
				pd.Part.CFrame = cf
					* CFrame.new(math.cos(curAng) * curR, pd.YOff * (1 - cycle), math.sin(curAng) * curR)
					* CFrame.Angles(age * 4, age * 5, 0)
				local debSc = (1 - cycle * 0.72) * math.min(1.2, m)
				pd.Part.Size = Vector3.new(0.32 * scaleUnit * debSc, 0.48 * scaleUnit * debSc, 0.28 * scaleUnit * debSc)
			end
		end
	end

	local function spawnPulseRing(pos: Vector3, lookDir: Vector3)
		if destroyed or not parent.Parent then
			return
		end
		local dir = if lookDir.Magnitude > 0.05 then lookDir.Unit else Vector3.new(0, 0, -1)
		local baseLookCF = CFrame.lookAt(pos, pos + dir)
			* CFrame.Angles(math.rad((math.random() - 0.5) * 35), math.rad((math.random() - 0.5) * 35), 0)
		local startDia = if isRed then 0.6 else 5.0
		local endDia = if isRed then 5.8 else 0.4
		local ringColor = if isRed then Color3.fromRGB(239, 68, 68) else Color3.fromRGB(96, 165, 250)
		local ringTrans = if isRed then 0.20 else 0.38
		local meshRing = createVFXMesh(
			parent,
			"Mesh_ShockRing",
			Vector3.new(startDia, 0.14, startDia),
			baseLookCF * CFrame.Angles(math.rad(90), 0, 0),
			ringColor,
			Enum.Material.Neon,
			ringTrans
		)
		local ring: BasePart = meshRing
			or makeSafePart(
				parent,
				if isRed then "RedPulseRing" else "BluePullRing",
				Enum.PartType.Cylinder,
				Vector3.new(0.07, startDia, startDia),
				baseLookCF * CFrame.Angles(0, math.rad(90), 0),
				ringColor,
				Enum.Material.Neon,
				ringTrans
			)
		local endSz = if meshRing then Vector3.new(endDia, 0.04, endDia) else Vector3.new(0.04, endDia, endDia)
		TweenService:Create(ring, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = endSz,
			Transparency = 1,
		}):Play()
		task.delay(0.28, function()
			if ring.Parent then
				ring:Destroy()
			end
		end)
	end

	local function destroyOrb()
		if destroyed then
			return
		end
		destroyed = true
		light.Enabled = false
		ringEmitter.Enabled = false
		plasmaOrbEmitter.Enabled = false
		flowEmitter.Enabled = false
		if model.Parent then
			model:Destroy()
		end
	end

	return {
		MainPart = mainPart,
		SetCFrame = setCFrame,
		SpawnPulseRing = spawnPulseRing,
		Destroy = destroyOrb,
	}
end

local function createBaseThreeLayerPurple(parent: Instance, scaleUnit: number)
	local model = Instance.new("Model")
	model.Name = "BaseThreeLayerHollowPurple"
	model.Parent = parent

	local s = math.max(0.85, scaleUnit)
	local coreDia = 4.5 * s
	local midDia = 9.8 * s
	local outerDia = 12.5 * s

	local carrier = makeSafePart(model, "FlightCarrier", Enum.PartType.Ball, Vector3.new(0.6, 0.6, 0.6), CFrame.identity, Color3.fromRGB(210, 175, 255), Enum.Material.Neon, 1)
	model.PrimaryPart = carrier

	local innerCore = makeSafePart(model, "InnerWhiteCore", Enum.PartType.Ball, Vector3.new(coreDia, coreDia, coreDia), CFrame.identity, Color3.fromRGB(210, 175, 255), Enum.Material.Neon, 0.22)
	local midShell: BasePart = createVFXMesh(
		model,
		"Mesh_SwirlSphere",
		Vector3.new(midDia, midDia, midDia),
		CFrame.identity,
		Color3.fromRGB(138, 43, 226),
		Enum.Material.Neon,
		0.18
	) or makeSafePart(model, "MidChurningShell", Enum.PartType.Ball, Vector3.new(midDia, midDia, midDia), CFrame.identity, Color3.fromRGB(138, 43, 226), Enum.Material.Neon, 0.24)
	midShell.Name = "MidChurningSwirlShell"
	local outerShell = makeSafePart(model, "OuterVoidAura", Enum.PartType.Ball, Vector3.new(outerDia, outerDia, outerDia), CFrame.identity, Color3.fromHex("#3B0764"), Enum.Material.ForceField, 0.45)

	local midHL = Instance.new("Highlight")
	midHL.Name = "HollowPurpleHighlight"
	midHL.DepthMode = Enum.HighlightDepthMode.Occluded
	midHL.FillColor = Color3.fromHex("#9333EA")
	midHL.FillTransparency = 0.88
	midHL.OutlineColor = Color3.fromHex("#9333EA")
	midHL.OutlineTransparency = 0.16
	midHL.Parent = midShell

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "HollowPurpleShadowLight"
	coreLight.Color = Color3.fromRGB(192, 132, 252)
	coreLight.Range = 34
	coreLight.Brightness = 1.5
	coreLight.Shadows = false
	coreLight.Parent = innerCore

	local auraLight = Instance.new("PointLight")
	auraLight.Name = "HollowPurpleFillLight"
	auraLight.Color = Color3.fromRGB(147, 51, 234)
	auraLight.Range = 38
	auraLight.Brightness = 1.0
	auraLight.Shadows = false
	auraLight.Parent = outerShell

	local darkSmoke = Instance.new("ParticleEmitter")
	darkSmoke.Name = "VoidPurpleSmoke"
	darkSmoke.Texture = VFXAssets.Textures.Ptc_DarkWispySmoke
	darkSmoke.LightEmission = 0.10
	darkSmoke.LightInfluence = 0.35
	darkSmoke.Rate = 78
	darkSmoke.Lifetime = NumberRange.new(0.32, 0.62)
	darkSmoke.Speed = NumberRange.new(3, 10)
	darkSmoke.SpreadAngle = Vector2.new(180, 180)
	darkSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2 * s),
		NumberSequenceKeypoint.new(0.5, 4.0 * s),
		NumberSequenceKeypoint.new(1, 5.4 * s),
	})
	darkSmoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(59, 7, 100)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(24, 10, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(9, 9, 11)),
	})
	darkSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.65, 0.50),
		NumberSequenceKeypoint.new(1, 1),
	})
	darkSmoke.Parent = outerShell

	-- Orbiting swirling plasma ribbon Trails around the churning Mesh_SwirlSphere (Beam_VoidSmoke texture)
	type OrbitBand = { Carrier: Part, Angle: number, Speed: number, TiltCF: CFrame, Radius: number, Trail: Trail }
	local bands: { OrbitBand } = {}
	local bandTilts = { radCF(22, 0, 18), radCF(-35, 38, -22), radCF(66, -24, 34) }
	for i = 1, 6 do
		local sat = makeSafePart(model, "ChurnBand_" .. tostring(i), Enum.PartType.Ball, Vector3.new(0.18, 0.18, 0.18), CFrame.identity, Color3.fromRGB(192, 132, 252), Enum.Material.Neon, 1)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.92 * s, 0)
		a0.Parent = sat
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.92 * s, 0)
		a1.Parent = sat
		local tr = Instance.new("Trail")
		tr.Texture = VFXAssets.Textures.Beam_VoidSmoke
		tr.TextureMode = Enum.TextureMode.Wrap
		tr.TextureLength = 6
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.LightEmission = 0.60
		tr.LightInfluence = 0
		tr.FaceCamera = true
		tr.Lifetime = 0.24
		tr.MinLength = 0.08
		tr.Color = ColorSequence.new(Color3.fromRGB(210, 175, 255), Color3.fromRGB(147, 51, 234))
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 1) })
		tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		tr.Parent = sat
		table.insert(bands, {
			Carrier = sat,
			Angle = ((i - 1) / 6) * math.pi * 2,
			Speed = (if i % 2 == 1 then 1 else -1) * (12.5 + (i % 3) * 2.5),
			TiltCF = bandTilts[((i - 1) % 3) + 1],
			Radius = (midDia * 0.5) * (1.02 + (i % 2) * 0.10),
			Trail = tr,
		})
	end

	-- Forward nose conical shockwave attachment & perpendicular ring emitter (Ptc_ShockRingSharp)
	local noseAtt = Instance.new("Attachment")
	noseAtt.Name = "NoseShockAttachment"
	noseAtt.Position = Vector3.new(0, 0, -outerDia * 0.48)
	noseAtt.Parent = carrier

	local noseRingEmitter = Instance.new("ParticleEmitter")
	noseRingEmitter.Name = "NosePerpShockRings"
	noseRingEmitter.Texture = VFXAssets.Textures.Ptc_ShockRingSharp
	noseRingEmitter.LightEmission = 0.62
	noseRingEmitter.LightInfluence = 0
	noseRingEmitter.Enabled = false
	noseRingEmitter.EmissionDirection = Enum.NormalId.Front
	noseRingEmitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	noseRingEmitter.Rate = 28
	noseRingEmitter.Lifetime = NumberRange.new(0.22, 0.34)
	noseRingEmitter.Speed = NumberRange.new(2, 5)
	noseRingEmitter.SpreadAngle = Vector2.new(4, 4)
	noseRingEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 4.2 * s),
		NumberSequenceKeypoint.new(0.45, 8.2 * s),
		NumberSequenceKeypoint.new(1, 12.0 * s),
	})
	noseRingEmitter.Color = ColorSequence.new(Color3.fromRGB(210, 175, 255), Color3.fromRGB(192, 132, 252))
	noseRingEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.58),
		NumberSequenceKeypoint.new(1, 1),
	})
	noseRingEmitter.Parent = noseAtt

	-- Top & bottom vortex Trail (Beam_VoidSmoke) + trailing violet sparkles (Ptc_SoftGlowOrb)
	local topTrailAtt = Instance.new("Attachment")
	topTrailAtt.Position = Vector3.new(0, outerDia * 0.46, 0)
	topTrailAtt.Parent = carrier
	local botTrailAtt = Instance.new("Attachment")
	botTrailAtt.Position = Vector3.new(0, -outerDia * 0.46, 0)
	botTrailAtt.Parent = carrier

	local vortexTrail = Instance.new("Trail")
	vortexTrail.Name = "HollowPurpleVortexTrail"
	vortexTrail.Texture = VFXAssets.Textures.Beam_VoidSmoke
	vortexTrail.TextureMode = Enum.TextureMode.Wrap
	vortexTrail.TextureLength = 8
	vortexTrail.Attachment0 = topTrailAtt
	vortexTrail.Attachment1 = botTrailAtt
	vortexTrail.Enabled = false
	vortexTrail.LightEmission = 0.58
	vortexTrail.LightInfluence = 0
	vortexTrail.FaceCamera = true
	vortexTrail.Lifetime = 0.44
	vortexTrail.MinLength = 0.12
	vortexTrail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(210, 175, 255)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(147, 51, 234)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(59, 7, 100)),
	})
	vortexTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.65, 0.58),
		NumberSequenceKeypoint.new(1, 1),
	})
	vortexTrail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.6, 0.72),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	vortexTrail.Parent = carrier

	local tailSparkles = Instance.new("ParticleEmitter")
	tailSparkles.Name = "TrailingVioletSparkles"
	tailSparkles.Texture = VFXAssets.Textures.Ptc_SoftGlowOrb
	tailSparkles.LightEmission = 0.62
	tailSparkles.LightInfluence = 0
	tailSparkles.Enabled = false
	tailSparkles.Rate = 68
	tailSparkles.Lifetime = NumberRange.new(0.35, 0.70)
	tailSparkles.Speed = NumberRange.new(3, 14)
	tailSparkles.SpreadAngle = Vector2.new(180, 180)
	tailSparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05 * s),
		NumberSequenceKeypoint.new(0.55, 0.50 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	tailSparkles.Color = ColorSequence.new(Color3.fromRGB(210, 175, 255), Color3.fromRGB(147, 51, 234))
	tailSparkles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.20),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	tailSparkles.Parent = carrier

	local spinVec = Vector3.zero
	local destroyed = false

	local function update(cf: CFrame, dt: number, scaleMult: number, launching: boolean)
		if destroyed or not model.Parent then
			return
		end
		local m = math.max(0.05, scaleMult)
		spinVec += Vector3.new(11.0, 14.5, 8.8) * dt
		local spinCF = CFrame.Angles(spinVec.X, spinVec.Y, spinVec.Z)

		carrier.CFrame = cf
		innerCore.CFrame = cf
		midShell.CFrame = cf * spinCF
		outerShell.CFrame = cf * CFrame.Angles(-spinVec.Y * 0.45, spinVec.X * 0.35, 0)

		innerCore.Size = Vector3.new(coreDia * m, coreDia * m, coreDia * m)
		midShell.Size = Vector3.new(midDia * m, midDia * m, midDia * m)
		outerShell.Size = Vector3.new(outerDia * m, outerDia * m, outerDia * m)

		noseRingEmitter.Enabled = launching
		vortexTrail.Enabled = launching
		tailSparkles.Enabled = launching

		for _, band in ipairs(bands) do
			band.Angle += band.Speed * dt
			band.Carrier.CFrame = cf * band.TiltCF * CFrame.Angles(0, band.Angle, 0) * CFrame.new(band.Radius * m, 0, 0)
		end
	end

	local function spawnNoseConicalShock(cf: CFrame)
		if destroyed or not parent.Parent then
			return
		end
		local spawned: { BasePart } = {}
		local coneDia = 11.2 * s
		local coneLen = 7.2 * s
		local startConeCF = cf * CFrame.new(0, 0, -outerDia * 0.34)
		local noseCone = createVFXMesh(
			parent,
			"Mesh_WindCone",
			Vector3.new(coneDia, coneDia, coneLen),
			startConeCF,
			Color3.fromRGB(216, 180, 254),
			Enum.Material.Neon,
			0.26
		)
		if noseCone then
			table.insert(spawned, noseCone)
			TweenService:Create(noseCone, TweenInfo.new(0.26, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				CFrame = startConeCF * CFrame.new(0, 0, 3.6 * s),
				Size = Vector3.new(coneDia * 1.65, coneDia * 1.65, coneLen * 1.35),
				Transparency = 1,
			}):Play()
		end

		for idx = 1, 2 do
			local startDia = (if idx == 1 then 5.2 else 8.0) * s
			local endDia = (if idx == 1 then 12.8 else 17.2) * s
			local ringCF = cf * CFrame.new(0, 0, -outerDia * 0.38 + (idx - 1) * 1.1 * s) * CFrame.Angles(math.rad(90), 0, 0)
			local ringColor = if idx == 1 then Color3.fromRGB(224, 196, 255) else Color3.fromRGB(192, 132, 252)
			local ringTrans = if idx == 1 then 0.30 else 0.40
			local meshRing = createVFXMesh(
				parent,
				"Mesh_ShockRing",
				Vector3.new(startDia, 0.18 * s, startDia),
				ringCF,
				ringColor,
				Enum.Material.Neon,
				ringTrans
			)
			local coneRing: BasePart = meshRing
				or makeSafePart(
					parent,
					"ConicalNoseRing_" .. tostring(idx),
					Enum.PartType.Cylinder,
					Vector3.new(0.16 * s, startDia, startDia),
					ringCF * CFrame.Angles(0, 0, math.rad(90)),
					ringColor,
					Enum.Material.Neon,
					ringTrans
				)
			table.insert(spawned, coneRing)
			local endSz = if meshRing then Vector3.new(endDia, 0.06 * s, endDia) else Vector3.new(0.06 * s, endDia, endDia)
			TweenService:Create(coneRing, TweenInfo.new(0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				CFrame = ringCF * CFrame.new(0, 3.2 * s, 0),
				Size = endSz,
				Transparency = 1,
			}):Play()
		end
		task.delay(0.28, function()
			for _, sp in ipairs(spawned) do
				if sp.Parent then
					sp:Destroy()
				end
			end
		end)
	end

	local function destroyPurple()
		if destroyed then
			return
		end
		destroyed = true
		coreLight.Enabled = false
		auraLight.Enabled = false
		darkSmoke.Enabled = false
		noseRingEmitter.Enabled = false
		vortexTrail.Enabled = false
		tailSparkles.Enabled = false
		for _, band in ipairs(bands) do
			band.Trail.Enabled = false
		end
		if model.Parent then
			model:Destroy()
		end
	end

	return {
		Carrier = carrier,
		OuterDiameter = outerDia,
		Update = update,
		SpawnNoseConicalShock = spawnNoseConicalShock,
		Destroy = destroyPurple,
	}
end

local function spawnFissureTrenchSlice(
	parent: Instance,
	trenchBeams: { TrenchBeamEntry },
	groundPos: Vector3,
	rightDir: Vector3,
	scaleMult: number,
	lifeSec: number,
	withStaticBeam: boolean
)
	if not parent.Parent then
		return
	end
	local trenchFwd = Vector3.new(-rightDir.Z, 0, rightDir.X)
	local decalSize = 7.4 * scaleMult
	spawnGroundDecalPlate(
		parent,
		"GroundTrenchDecal",
		groundPos,
		trenchFwd,
		decalSize,
		decalSize * 1.15,
		VFXAssets.Textures.Ground_LinearTrench,
		Color3.fromRGB(115, 55, 195),
		0.04,
		lifeSec
	)

	-- Dynamic parabolic flying pebble shards (0.28-0.65 studs)
	local shardCount = if math.random() < 0.5 then 4 else 5
	spawnParabolicDebrisShards(parent, groundPos, trenchFwd, rightDir, shardCount, 0.28, 0.65, false)

	-- Low ground-hugging dark wispy smoke carrier (invisible non-colliding carrier, ZERO cylinder disc)
	local mistCarrier = makeSafePart(
		parent,
		"FissureGroundMistCarrier",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(groundPos.X, groundPos.Y + 0.16, groundPos.Z),
		Color3.fromRGB(24, 12, 42),
		Enum.Material.SmoothPlastic,
		1
	)
	local smokeEmitter = Instance.new("ParticleEmitter")
	smokeEmitter.Name = "FissureBlackSmoke"
	smokeEmitter.Texture = VFXAssets.Textures.Ptc_DarkWispySmoke
	smokeEmitter.LightEmission = 0.08
	smokeEmitter.LightInfluence = 0.35
	smokeEmitter.Rate = 20
	smokeEmitter.Lifetime = NumberRange.new(0.75, 1.35)
	smokeEmitter.Speed = NumberRange.new(1.5, 4.5)
	smokeEmitter.SpreadAngle = Vector2.new(80, 18)
	smokeEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4 * scaleMult),
		NumberSequenceKeypoint.new(0.5, 2.6 * scaleMult),
		NumberSequenceKeypoint.new(1, 3.6 * scaleMult),
	})
	smokeEmitter.Color = ColorSequence.new(Color3.fromRGB(48, 16, 78), Color3.fromRGB(10, 6, 16))
	smokeEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(0.65, 0.60),
		NumberSequenceKeypoint.new(1, 1),
	})
	smokeEmitter.Parent = mistCarrier
	task.delay(math.max(0.45, lifeSec * 0.45), function()
		smokeEmitter.Enabled = false
	end)

	if withStaticBeam then
		local beamCol = ColorSequence.new(Color3.fromRGB(192, 132, 252), Color3.new(1, 1, 1))
		local bm = createChainedLightningBeam(parent, "FissureStaticArc", 4, beamCol, 0.32, 0.18, VFXAssets.Textures.Beam_LightningJagged, 1)
		local aPos = Vector3.new(groundPos.X, groundPos.Y + 0.35, groundPos.Z) - rightDir * (2.6 * scaleMult)
		local bPos = Vector3.new(groundPos.X, groundPos.Y + 0.35, groundPos.Z) + rightDir * (2.6 * scaleMult)
		bm:Update(aPos, bPos, 0.65 * scaleMult, 0.32, 0.18)
		table.insert(trenchBeams, {
			Handle = bm,
			AnchorA = aPos,
			AnchorB = bPos,
			SpawnClk = os.clock(),
			LifeSec = lifeSec,
		})
	end

	task.delay(lifeSec + 0.15, function()
		if mistCarrier.Parent then
			mistCarrier:Destroy()
		end
	end)
end

local function spawnBaseDetonationBurst(
	parent: Instance,
	trenchBeams: { TrenchBeamEntry },
	impactPos: Vector3,
	groundY: number,
	flyDir: Vector3?
)
	if not parent.Parent then
		return
	end
	local aimFwd = if flyDir and Vector3.new(flyDir.X, 0, flyDir.Z).Magnitude > 0.05
		then Vector3.new(flyDir.X, 0, flyDir.Z).Unit
		else Vector3.new(0, 0, -1)
	local aimRight = Vector3.new(-aimFwd.Z, 0, aimFwd.X)
	local groundImpactPos = Vector3.new(impactPos.X, groundY, impactPos.Z)

	-- Layered radial Ground_LinearTrench + FX_SpaceShatter flush floor decals (NO dark crater blob)
	spawnGroundDecalPlate(
		parent,
		"BaseDetonationTrenchDecalA",
		groundImpactPos,
		aimFwd,
		34,
		34,
		VFXAssets.Textures.Ground_LinearTrench,
		Color3.fromRGB(115, 55, 195),
		0.05,
		2.10
	)
	spawnGroundDecalPlate(
		parent,
		"BaseDetonationTrenchDecalB",
		groundImpactPos,
		aimRight,
		28,
		28,
		VFXAssets.Textures.FX_SpaceShatter,
		Color3.fromRGB(192, 132, 252),
		0.12,
		1.95
	)

	-- Radial dynamic burst of 12 flying rock shards (0.35-0.85 studs)
	spawnParabolicDebrisShards(parent, groundImpactPos, aimFwd, aimRight, 12, 0.35, 0.85, true)

	local burstCore = makeSafePart(parent, "DetonationCore", Enum.PartType.Ball, Vector3.new(8, 8, 8), CFrame.new(impactPos), Color3.fromRGB(210, 175, 255), Enum.Material.Neon, 0.42)
	local burstDome = makeSafePart(parent, "DetonationDome", Enum.PartType.Ball, Vector3.new(12, 12, 12), CFrame.new(impactPos), Color3.fromRGB(147, 51, 234), Enum.Material.ForceField, 0.34)
	emitOneShotTextureBurst(
		burstCore,
		"BaseImpactStar",
		VFXAssets.Textures.Ptc_ImpactStar4,
		ColorSequence.new(Color3.fromRGB(210, 175, 255), Color3.fromRGB(192, 132, 252)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 6),
			NumberSequenceKeypoint.new(0.35, 34),
			NumberSequenceKeypoint.new(1, 0),
		}),
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }),
		NumberRange.new(0.28, 0.38),
		0.65,
		2
	)
	emitOneShotTextureBurst(
		burstCore,
		"BaseSpaceShatter",
		VFXAssets.Textures.FX_SpaceShatter,
		ColorSequence.new(Color3.fromRGB(192, 132, 252), Color3.fromRGB(147, 51, 234)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 8),
			NumberSequenceKeypoint.new(0.45, 36),
			NumberSequenceKeypoint.new(1, 46),
		}),
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 1) }),
		NumberRange.new(0.45, 0.60),
		0.65,
		2
	)

	-- Rising dark-violet smoke plume on flush invisible ground anchor
	local smokeBase = makeSafePart(parent, "DetonationSmokeBase", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(groundImpactPos.X, groundY + 0.3, groundImpactPos.Z), Color3.fromRGB(59, 7, 100), Enum.Material.SmoothPlastic, 1)
	local impactSmoke = Instance.new("ParticleEmitter")
	impactSmoke.Name = "BaseDetonationDarkSmoke"
	impactSmoke.Texture = VFXAssets.Textures.Ptc_DarkWispySmoke
	impactSmoke.LightEmission = 0.10
	impactSmoke.LightInfluence = 0.30
	impactSmoke.Rate = 45
	impactSmoke.Lifetime = NumberRange.new(0.85, 1.50)
	impactSmoke.Speed = NumberRange.new(5, 14)
	impactSmoke.SpreadAngle = Vector2.new(65, 65)
	impactSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(0.5, 5.6),
		NumberSequenceKeypoint.new(1, 7.8),
	})
	impactSmoke.Color = ColorSequence.new(Color3.fromRGB(115, 55, 195), Color3.fromRGB(12, 8, 22))
	impactSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.65, 0.52),
		NumberSequenceKeypoint.new(1, 1),
	})
	impactSmoke.Parent = smokeBase
	task.delay(0.85, function()
		impactSmoke.Enabled = false
	end)

	-- Forward + radial Mesh_WindCone & Mesh_ShockRing shockwaves
	local blastCone = createVFXMesh(
		parent,
		"Mesh_WindCone",
		Vector3.new(8, 8, 9),
		CFrame.lookAt(impactPos, impactPos + aimFwd),
		Color3.fromRGB(192, 132, 252),
		Enum.Material.Neon,
		0.22
	)
	if blastCone then
		TweenService:Create(blastCone, TweenInfo.new(0.45, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			CFrame = blastCone.CFrame * CFrame.new(0, 0, -10),
			Size = Vector3.new(28, 28, 18),
			Transparency = 1,
		}):Play()
		task.delay(0.50, function()
			if blastCone.Parent then
				blastCone:Destroy()
			end
		end)
	end

	TweenService:Create(burstCore, TweenInfo.new(0.45, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(30, 30, 30),
		Transparency = 1,
	}):Play()
	TweenService:Create(burstDome, TweenInfo.new(0.65, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(44, 44, 44),
		Transparency = 1,
	}):Play()

	for r = 1, 3 do
		local ringPos = Vector3.new(impactPos.X, groundY + 0.18 + (r - 1) * 0.15, impactPos.Z)
		local ringCol = if r == 1 then Color3.fromRGB(210, 175, 255) elseif r == 2 then Color3.fromRGB(168, 85, 247) else Color3.fromRGB(147, 51, 234)
		local meshRing = createVFXMesh(
			parent,
			"Mesh_ShockRing",
			Vector3.new(10, 0.4, 10),
			CFrame.new(ringPos),
			ringCol,
			Enum.Material.Neon,
			0.30
		)
		local ring: BasePart = meshRing
			or makeHorizDisc(
				parent,
				"DetonationShockRing_" .. tostring(r),
				10,
				0.35,
				ringPos,
				ringCol,
				Enum.Material.Neon,
				0.32
			)
		local targetDia = 36 + r * 8
		local endSz = if meshRing then Vector3.new(targetDia, 0.08, targetDia) else Vector3.new(0.06, targetDia, targetDia)
		TweenService:Create(ring, TweenInfo.new(0.55 + r * 0.10, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Size = endSz,
			Transparency = 1,
		}):Play()
		task.delay(0.85, function()
			if ring.Parent then
				ring:Destroy()
			end
		end)
	end

	for b = 1, 8 do
		local ang = ((b - 1) / 8) * math.pi * 2
		local rDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local bStart = impactPos + Vector3.new(0, 2, 0)
		local bEnd = Vector3.new(impactPos.X + rDir.X * 19, groundY + 0.3, impactPos.Z + rDir.Z * 19)
		spawnLightningBolt(parent, bStart, bEnd, 5, 1.4, 0.22, Color3.fromRGB(192, 132, 252), 0.45, (b % 3 == 0))
	end

	-- Static lightning crackle beams around outer perimeter (trench spacing >= 8 studs)
	for k = 1, 4 do
		local ang = ((k - 1) / 4) * math.pi * 2 + 0.35
		local rDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local aPt = groundImpactPos + Vector3.new(0, 0.35, 0) + rDir * 3.5
		local bPt = groundImpactPos + Vector3.new(0, 0.35, 0) + rDir * 14.5
		local bm = createChainedLightningBeam(parent, "DetonationCrackArc_" .. tostring(k), 4, ColorSequence.new(Color3.fromRGB(192, 132, 252), Color3.fromRGB(224, 196, 255)), 0.32, 0.16, VFXAssets.Textures.Beam_LightningJagged, 0.65)
		bm:Update(aPt, bPt, 0.9, 0.32, 0.16)
		table.insert(trenchBeams, {
			Handle = bm,
			AnchorA = aPt,
			AnchorB = bPt,
			SpawnClk = os.clock(),
			LifeSec = 1.9,
		})
	end

	task.delay(0.75, function()
		if burstCore.Parent then
			burstCore:Destroy()
		end
		if burstDome.Parent then
			burstDome:Destroy()
		end
	end)
	task.delay(2.45, function()
		if smokeBase.Parent then
			smokeBase:Destroy()
		end
	end)
end

local function playBaseHollowPurpleCinematic(
	ctx: GojoVFXContext,
	effectFolder: Folder,
	isLocal: boolean,
	skillDur: number,
	startClk: number,
	resolveGroundY: (Vector3) -> number,
	sampleOrigin: () -> (Vector3, Vector3, Vector3),
	initBasePos: Vector3,
	flatFwd: Vector3,
	targetCenter: Vector3,
	targetFloorY: number,
	bodyHighlight: Highlight?,
	cleanupCharacterAttachments: () -> ()
)
	local scaleUnit = math.max(0.85, ctx.RigScale)

	-- 1. Save Accessory welds on Gojo for hair/coat wind flutter (0.0s - 1.2s, easing out by 2.6s)
	type AccWeldRef = { Joint: Weld | Motor6D, OrigC0: CFrame, Phase: number }
	local accWelds: { AccWeldRef } = {}
	if ctx.UnitModel and ctx.UnitModel.Parent then
		for idx, desc in ipairs(ctx.UnitModel:GetDescendants()) do
			if desc:IsA("Accessory") then
				for _, j in ipairs(desc:GetDescendants()) do
					if j:IsA("Weld") or j:IsA("Motor6D") then
						table.insert(accWelds, {
							Joint = j,
							OrigC0 = j.C0,
							Phase = idx * 1.43,
						})
					end
				end
			end
		end
	end

	local function restoreAccessoryWelds()
		for _, ref in ipairs(accWelds) do
			if ref.Joint.Parent then
				ref.Joint.C0 = ref.OrigC0
			end
		end
	end

	-- 2. Environment Lighting untouched (zero ColorCorrection / Bloom / FOV mutations during skills)
	local function beginLightingDarken()
		-- Intentionally empty: zero screen tint, zero bloom, zero FOV changes
	end

	local function destroyLightingImmediate()
		-- Intentionally empty: zero screen tint, zero bloom, zero FOV changes
	end

	local function beginLightingRestore()
		-- Intentionally empty: zero screen tint, zero bloom, zero FOV changes
	end

	-- 3. Stage Visual State Handles (lazy orb creation avoids origin emitter pops)
	local blueOrb: BasePolarityOrbHandle? = nil
	local redOrb: BasePolarityOrbHandle? = nil
	local distortionSphere: Part? = nil
	local purpleModel: BasePurpleHandle? = nil

	local convColorSeqA = ColorSequence.new(Color3.fromRGB(107, 33, 168), Color3.new(1, 1, 1))
	local convColorSeqB = ColorSequence.new(Color3.fromRGB(9, 9, 11), Color3.fromRGB(107, 33, 168))
	local convBeams: { ChainedBeamHandle } = {}
	local downBeams: { ChainedBeamHandle } = {}
	local trenchBeams: { TrenchBeamEntry } = {}

	local backstepDashCount = 0
	local didFlash05 = false
	local didStage3Spawn = false
	local didStage4Launch = false
	local didDetonate = false
	local didRestoreUnitAndEnv = false
	local nextBlueRingClk = 0.72
	local nextRedRingClk = 0.92
	local nextBeamJitterClk = 0
	local nextNoseConeClk = 0
	local lastTrenchPos: Vector3? = nil

	local initTargetDelta = Vector3.new(targetCenter.X - initBasePos.X, 0, targetCenter.Z - initBasePos.Z)
	local launchDir = if initTargetDelta.Magnitude < 1.0 then flatFwd else initTargetDelta.Unit
	local launchRight = Vector3.new(-launchDir.Z, 0, launchDir.X)
	local spawnPosWorld = initBasePos - launchDir * (9.2 * scaleUnit) + Vector3.new(0, 1.35 * scaleUnit, 0)
	local lockedEndTarget = spawnPosWorld + launchDir * 36

	local renderConn: RBXScriptConnection? = nil
	local lastClk = startClk

	local function fullTeardown()
		if renderConn and renderConn.Connected then
			renderConn:Disconnect()
		end
		destroyLightingImmediate()
		restoreAccessoryWelds()
		cleanupCharacterAttachments()
		if blueOrb then
			blueOrb.Destroy()
			blueOrb = nil
		end
		if redOrb then
			redOrb.Destroy()
			redOrb = nil
		end
		if distortionSphere and distortionSphere.Parent then
			distortionSphere:Destroy()
		end
		distortionSphere = nil
		if purpleModel then
			purpleModel.Destroy()
			purpleModel = nil
		end
		for _, bm in ipairs(convBeams) do
			bm:Destroy()
		end
		table.clear(convBeams)
		for _, bm in ipairs(downBeams) do
			bm:Destroy()
		end
		table.clear(downBeams)
		for _, tb in ipairs(trenchBeams) do
			tb.Handle:Destroy()
		end
		table.clear(trenchBeams)
		if effectFolder.Parent then
			effectFolder:Destroy()
		end
	end

	task.delay(5.75, fullTeardown)

	renderConn = RunService.RenderStepped:Connect(function()
		local nowClk = os.clock()
		local elapsed = nowClk - startClk
		local dt = math.clamp(nowClk - lastClk, 1 / 240, 0.05)
		lastClk = nowClk

		if elapsed >= 5.70 or not effectFolder.Parent then
			fullTeardown()
			return
		end

		-- Step lingering ground trench static beams (2.0s fade-out)
		for i = #trenchBeams, 1, -1 do
			local tb = trenchBeams[i]
			local age = nowClk - tb.SpawnClk
			if age >= tb.LifeSec then
				tb.Handle:Destroy()
				table.remove(trenchBeams, i)
			else
				tb.Handle:SetTransparency(0.1 + 0.9 * (age / tb.LifeSec))
			end
		end

		local curPos, curFwd, _ = sampleOrigin()
		local curFlatFwd = Vector3.new(curFwd.X, 0, curFwd.Z)
		curFlatFwd = if curFlatFwd.Magnitude < 0.01 then flatFwd else curFlatFwd.Unit
		local curFlatRight = Vector3.new(-curFlatFwd.Z, 0, curFlatFwd.X)

		if elapsed >= 0.42 then
			beginLightingDarken()
		end
		if elapsed >= 3.25 then
			beginLightingRestore()
		end
		if elapsed >= skillDur and not didRestoreUnitAndEnv then
			didRestoreUnitAndEnv = true
			destroyLightingImmediate()
			restoreAccessoryWelds()
			cleanupCharacterAttachments()
		end

		if bodyHighlight and bodyHighlight.Parent and elapsed < skillDur then
			if elapsed > skillDur - 0.35 then
				local outA = subProgress(elapsed, skillDur - 0.35, skillDur)
				bodyHighlight.OutlineTransparency = 0.18 + outA * 0.82
				bodyHighlight.FillTransparency = 0.88 + outA * 0.12
			elseif elapsed < 0.55 then
				bodyHighlight.OutlineColor = Color3.fromRGB(186, 230, 253)
			elseif elapsed < 1.70 then
				bodyHighlight.OutlineColor = Color3.fromRGB(0, 102, 255)
			elseif elapsed < 2.50 then
				bodyHighlight.OutlineColor = Color3.fromRGB(168, 85, 247)
			else
				bodyHighlight.OutlineColor = Color3.fromRGB(192, 132, 252)
			end
		end

		-- Hair / coat flutter during charge Stages 1-3 (easing smoothly out before recovery)
		if elapsed >= 0.45 and elapsed < 3.10 then
			local flutterWeight = if elapsed < 1.70
				then smootherStep(subProgress(elapsed, 0.45, 0.78))
				elseif elapsed < 2.50 then 1.0
				else 1.0 - smootherStep(subProgress(elapsed, 2.50, 3.10))
			for _, ref in ipairs(accWelds) do
				if ref.Joint.Parent then
					local waveA = math.sin(elapsed * 38 + ref.Phase) * math.rad(5.8) * flutterWeight
					local waveB = math.cos(elapsed * 29 + ref.Phase * 1.3) * math.rad(3.4) * flutterWeight
					ref.Joint.C0 = ref.OrigC0 * CFrame.Angles(waveA, waveB, waveA * 0.5)
				end
			end
		elseif not didRestoreUnitAndEnv then
			restoreAccessoryWelds()
		end

		-- Stage 0 (0.00s - 0.55s): Backstep takeoff wind rings before skill charge starts (Mesh_ShockRing)
		if elapsed < 0.55 then
			if (backstepDashCount == 0 and elapsed >= 0.02) or (backstepDashCount == 1 and elapsed >= 0.14) then
				backstepDashCount += 1
				local lookCF = CFrame.lookAt(curPos, curPos - curFlatFwd)
				local col = if backstepDashCount == 1 then Color3.fromRGB(224, 242, 254) else Color3.fromRGB(96, 165, 250)
				if backstepDashCount == 1 then
					local headPos = getModelPartPosition(ctx.UnitModel, "Head", curPos + Vector3.new(0, 1.8 * scaleUnit, 0))
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.lookAt(headPos + curFlatFwd * (0.8 * scaleUnit), headPos + curFlatFwd * (8 * scaleUnit)),
						VFXAssets.Textures.Detail_Gojo_SixEyesGlint,
						6.5 * scaleUnit,
						3.8 * scaleUnit,
						{
							Name = "GojoSixEyesGlintCard",
							Color = Color3.fromRGB(186, 230, 253),
							DeepRimColor = Color3.fromRGB(56, 189, 248),
							Brightness = 4.4,
							StartScale = 0.65,
							EndScale = 1.35,
							LifeSec = 0.72,
							StartTransparency = 0.04,
						}
					)
				end
				local meshRing = createVFXMesh(
					effectFolder,
					"Mesh_ShockRing",
					Vector3.new(2.2 * scaleUnit, 0.16 * scaleUnit, 2.2 * scaleUnit),
					lookCF * CFrame.Angles(math.rad(90), 0, 0),
					col,
					Enum.Material.Neon,
					0.24
				)
				local dashRing: BasePart = meshRing
					or makeSafePart(
						effectFolder,
						"BackstepWindRing_" .. tostring(backstepDashCount),
						Enum.PartType.Cylinder,
						Vector3.new(0.14 * scaleUnit, 2.0 * scaleUnit, 2.0 * scaleUnit),
						lookCF * CFrame.Angles(0, math.rad(90), 0),
						col,
						Enum.Material.Neon,
						0.28
					)
				local targetCF = if meshRing then lookCF * CFrame.new(0, 0, -3.2 * scaleUnit) * CFrame.Angles(math.rad(90), 0, 0) else dashRing.CFrame * CFrame.new(-3.2 * scaleUnit, 0, 0)
				local targetSz = if meshRing then Vector3.new(5.6 * scaleUnit, 0.05 * scaleUnit, 5.6 * scaleUnit) else Vector3.new(0.05 * scaleUnit, 5.4 * scaleUnit, 5.4 * scaleUnit)
				TweenService:Create(dashRing, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = targetCF,
					Size = targetSz,
					Transparency = 1,
				}):Play()
				task.delay(0.34, function()
					if dashRing.Parent then
						dashRing:Destroy()
					end
				end)
			end
			return
		end

		-- Stages 1 & 2 (0.55s - 2.50s): Blue/Red Dual Charge -> Chest Spatial Distortion Convergence
		if elapsed < 2.50 then
			local fallbackL = curPos - curFlatRight * (2.6 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)
			local fallbackR = curPos + curFlatRight * (2.6 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)
			local handL = getModelPartPosition(ctx.UnitModel, "LeftHand", fallbackL)
			local handR = getModelPartPosition(ctx.UnitModel, "RightHand", fallbackR)

			local convA = easeInOutSine(subProgress(elapsed, 1.70, 2.48))
			local palmHoverOffset = Vector3.new(0, 0.85 * scaleUnit * (1 - convA), 0)
			local chestGapCenter = curPos + curFlatFwd * (2.5 * scaleUnit) + Vector3.new(0, 0.85 * scaleUnit, 0)

			local bluePos = (handL + palmHoverOffset + curFlatRight * (0.45 * convA * scaleUnit)):Lerp(chestGapCenter, convA ^ 1.35)
			local redPos = (handR + palmHoverOffset - curFlatRight * (0.45 * convA * scaleUnit)):Lerp(chestGapCenter, convA ^ 1.35)

			if elapsed >= 0.66 then
				local bOrb = blueOrb
				if not bOrb then
					bOrb = createBasePolarityOrb(effectFolder, false, scaleUnit)
					blueOrb = bOrb
				end
				if bOrb then
					local blueScale = if elapsed < 1.70 then math.max(0.12, easeOutBack(subProgress(elapsed, 0.66, 1.15))) else 1.0 + 0.25 * convA
					bOrb.SetCFrame(CFrame.new(bluePos), blueScale)
					if elapsed >= nextBlueRingClk then
						nextBlueRingClk = elapsed + 0.16
						bOrb.SpawnPulseRing(bluePos, curPos - bluePos)
					end
				end
			end

			if elapsed >= 0.86 then
				local rOrb = redOrb
				if not rOrb then
					rOrb = createBasePolarityOrb(effectFolder, true, scaleUnit)
					redOrb = rOrb
				end
				if rOrb then
					local redScale = if elapsed < 1.70 then math.max(0.12, easeOutBack(subProgress(elapsed, 0.86, 1.35))) else 1.0 + 0.25 * convA
					rOrb.SetCFrame(CFrame.new(redPos), redScale)
					if elapsed >= nextRedRingClk then
						nextRedRingClk = elapsed + 0.16
						rOrb.SpawnPulseRing(redPos, redPos - curPos)
					end
				end
			end

			if elapsed >= 1.75 then
				local midPos = (bluePos + redPos) * 0.5
				local ds = distortionSphere
				if not ds then
					VFXToolkit.SpawnSakugaCard3D(
						effectFolder,
						CFrame.lookAt(midPos, midPos + curFlatFwd),
						VFXAssets.Textures.Detail_Gojo_BlueRedGravitySwirl,
						14 * scaleUnit,
						14 * scaleUnit,
						{
							Name = "GojoBlueRedGravitySwirlCard",
							Color = Color3.fromRGB(192, 132, 252),
							DeepRimColor = Color3.fromRGB(56, 189, 248),
							CrossPlanes = true,
							Brightness = 4.2,
							StartScale = 0.70,
							EndScale = 1.35,
							SpinDegPerSec = 145,
							LifeSec = 0.85,
							StartTransparency = 0.04,
						}
					)
					local newSphere = makeSafePart(
						effectFolder,
						"SpatialDistortionSphere",
						Enum.PartType.Ball,
						Vector3.new(1.8, 1.8, 1.8),
						CFrame.new(midPos),
						Color3.fromRGB(168, 85, 247),
						Enum.Material.Glass,
						0.85
					)
					newSphere.Reflectance = 0.5
					emitOneShotTextureBurst(
						newSphere,
						"ConvergenceSpaceShatter",
						VFXAssets.Textures.FX_SpaceShatter,
						ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(168, 85, 247)),
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1.4 * scaleUnit),
							NumberSequenceKeypoint.new(0.55, 6.2 * scaleUnit),
							NumberSequenceKeypoint.new(1, 8.8 * scaleUnit),
						}),
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.12),
							NumberSequenceKeypoint.new(0.7, 0.45),
							NumberSequenceKeypoint.new(1, 1),
						}),
						NumberRange.new(0.55, 0.72),
						0.95,
						2
					)
					distortionSphere = newSphere
					ds = newSphere

					for b = 1, 4 do
						local isBlackBolt = (b % 2 == 0)
						local seq = if isBlackBolt then ColorSequence.new(Color3.new(1, 1, 1)) else convColorSeqA
						local tex = if isBlackBolt then VFXAssets.Textures.Beam_BlackLightningCore else VFXAssets.Textures.Beam_LightningJagged
						local le = if isBlackBolt then 0 else 1
						table.insert(convBeams, createChainedLightningBeam(effectFolder, "Stage2Arc_" .. tostring(b), 5, seq, 0.48, 0.34, tex, le))
					end
				end

				if ds then
					local fuseA = subProgress(elapsed, 1.75, 2.50)
					local pulse = math.sin(elapsed * 32) * 0.35
					local dia = (1.8 + 2.8 * fuseA + pulse) * scaleUnit
					local jitter = Vector3.new((math.random() - 0.5) * 0.14, (math.random() - 0.5) * 0.14, (math.random() - 0.5) * 0.14) * fuseA
					ds.Size = Vector3.new(dia, dia, dia)
					ds.CFrame = CFrame.new(midPos + jitter)
				end

				if elapsed >= nextBeamJitterClk then
					nextBeamJitterClk = elapsed + 0.036
					for idx, bm in ipairs(convBeams) do
						local jit = 0.55 + (idx % 2) * 0.35
						local w0 = if idx % 2 == 0 then 0.62 else 0.48
						local w1 = if idx % 2 == 0 then 0.42 else 0.32
						bm:Update(bluePos, redPos, jit * scaleUnit, w0 * scaleUnit, w1 * scaleUnit)
					end
				end
			end
			return
		end

		-- Exact Merge Impact Flash (0.05s) + Ptc_ImpactStar4 -> 3-Layer Hollow Purple Formation
		if not didFlash05 then
			didFlash05 = true
			local flashAnchor = makeSafePart(effectFolder, "MergeImpactStarAnchor", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(curPos + curFlatFwd * (2.8 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)), Color3.fromRGB(210, 175, 255), Enum.Material.Neon, 1)
			emitOneShotTextureBurst(
				flashAnchor,
				"MergeImpactStar4",
				VFXAssets.Textures.Ptc_ImpactStar4,
				ColorSequence.new(Color3.fromRGB(210, 175, 255), Color3.fromRGB(192, 132, 252)),
				NumberSequence.new({
					NumberSequenceKeypoint.new(0, 3 * scaleUnit),
					NumberSequenceKeypoint.new(0.3, 14 * scaleUnit),
					NumberSequenceKeypoint.new(1, 0),
				}),
				NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 1) }),
				NumberRange.new(0.22, 0.30),
				0.65,
				2
			)
			task.delay(0.35, function()
				if flashAnchor.Parent then
					flashAnchor:Destroy()
				end
			end)
			triggerCameraShake(curPos, 0.26, 0.24, isLocal)
		end

		if not didStage3Spawn then
			didStage3Spawn = true
			if blueOrb then
				blueOrb.Destroy()
				blueOrb = nil
			end
			if redOrb then
				redOrb.Destroy()
				redOrb = nil
			end
			if distortionSphere and distortionSphere.Parent then
				distortionSphere:Destroy()
			end
			distortionSphere = nil
			for _, bm in ipairs(convBeams) do
				bm:Destroy()
			end
			table.clear(convBeams)

			local curTargetDelta = Vector3.new(targetCenter.X - curPos.X, 0, targetCenter.Z - curPos.Z)
			launchDir = if curTargetDelta.Magnitude < 1.0 then curFlatFwd else curTargetDelta.Unit
			launchRight = Vector3.new(-launchDir.Z, 0, launchDir.X)
			local spawnY = curPos.Y + 1.35 * scaleUnit
			spawnPosWorld = Vector3.new(curPos.X, spawnY, curPos.Z) + launchDir * (4.2 * scaleUnit)
			local horizontalDistToTarget = Vector3.new(targetCenter.X - spawnPosWorld.X, 0, targetCenter.Z - spawnPosWorld.Z).Magnitude
			lockedEndTarget = Vector3.new(spawnPosWorld.X, spawnY, spawnPosWorld.Z)
				+ launchDir * math.max(34, horizontalDistToTarget + 12)
			purpleModel = createBaseThreeLayerPurple(effectFolder, scaleUnit)

			local groundSeq = ColorSequence.new(Color3.fromRGB(192, 132, 252), Color3.new(1, 1, 1))
			for i = 1, 3 do
				table.insert(downBeams, createChainedLightningBeam(effectFolder, "PurpleGroundBolt_" .. tostring(i), 5, groundSeq, 0.34, 0.16))
			end
		end

		local launchEndT = 3.36
		local flyDir = launchDir

		if elapsed < 2.80 then
			local formA = easeOutBack(subProgress(elapsed, 2.50, 2.74))
			local spawnY = curPos.Y + 1.35 * scaleUnit
			spawnPosWorld = Vector3.new(curPos.X, spawnY, curPos.Z) + launchDir * (4.2 * scaleUnit)
			local horizontalDistToTarget = Vector3.new(targetCenter.X - spawnPosWorld.X, 0, targetCenter.Z - spawnPosWorld.Z).Magnitude
			lockedEndTarget = Vector3.new(spawnPosWorld.X, spawnY, spawnPosWorld.Z)
				+ launchDir * math.max(34, horizontalDistToTarget + 12)
			local curCF = CFrame.lookAt(spawnPosWorld, spawnPosWorld + flyDir)
			if purpleModel then
				purpleModel.Update(curCF, dt, 0.35 + 0.65 * formA, false)
			end
			if elapsed >= nextBeamJitterClk then
				nextBeamJitterClk = elapsed + 0.04
				local gY = resolveGroundY(spawnPosWorld)
				for _, bm in ipairs(downBeams) do
					local ang = math.random() * math.pi * 2
					local rad = (1.6 + math.random() * 3.8) * scaleUnit
					local gPt = Vector3.new(spawnPosWorld.X + math.cos(ang) * rad, gY + 0.1, spawnPosWorld.Z + math.sin(ang) * rad)
					bm:Update(spawnPosWorld - Vector3.new(0, 4.0 * scaleUnit, 0), gPt, 1.35 * scaleUnit, 0.34, 0.18)
				end
			end
			return
		end

		if not didStage4Launch then
			didStage4Launch = true
			triggerCameraShake(spawnPosWorld, 0.26, 0.30, isLocal)
			VFXToolkit.SpawnSakugaCard3D(
				effectFolder,
				CFrame.lookAt(spawnPosWorld + flyDir * (6 * scaleUnit), lockedEndTarget),
				VFXAssets.Textures.Detail_Gojo_HollowPurpleConicWake,
				18 * scaleUnit,
				18 * scaleUnit,
				{
					Name = "GojoHollowPurpleConicWakeCard",
					Color = Color3.fromRGB(192, 132, 252),
					DeepRimColor = Color3.fromRGB(109, 40, 217),
					CrossPlanes = true,
					Brightness = 4.2,
					StartScale = 0.82,
					EndScale = 1.25,
					TravelOffset = (lockedEndTarget - spawnPosWorld) * 0.65,
					LifeSec = math.max(0.55, launchEndT - 2.80 + 0.25),
					StartTransparency = 0.06,
				}
			)
		end

		if not didDetonate and elapsed < launchEndT then
			local flyA = clamp01(subProgress(elapsed, 2.80, launchEndT))
			local horizTravel = (lockedEndTarget - spawnPosWorld) * flyA
			local curBallPos = Vector3.new(spawnPosWorld.X + horizTravel.X, spawnPosWorld.Y, spawnPosWorld.Z + horizTravel.Z)
			local travelCF = CFrame.lookAt(curBallPos, curBallPos + flyDir)
			if purpleModel then
				purpleModel.Update(travelCF, dt, 1.0 + 0.05 * math.sin(elapsed * 26), true)
				if elapsed >= nextNoseConeClk then
					nextNoseConeClk = elapsed + 0.06
					purpleModel.SpawnNoseConicalShock(travelCF)
				end
			end
			if elapsed >= nextBeamJitterClk then
				nextBeamJitterClk = elapsed + 0.038
				local gY = resolveGroundY(curBallPos)
				for _, bm in ipairs(downBeams) do
					local ang = math.random() * math.pi * 2
					local rad = (1.8 + math.random() * 4.8) * scaleUnit
					local gPt = Vector3.new(curBallPos.X + math.cos(ang) * rad, gY + 0.1, curBallPos.Z + math.sin(ang) * rad)
					bm:Update(curBallPos - Vector3.new(0, 4.4 * scaleUnit, 0), gPt, 1.55 * scaleUnit, 0.38, 0.18)
				end
			end
			local canPlaceTrench = if not lastTrenchPos
				then true
				else Vector3.new(curBallPos.X - lastTrenchPos.X, 0, curBallPos.Z - lastTrenchPos.Z).Magnitude >= 7.5
			if canPlaceTrench then
				lastTrenchPos = Vector3.new(curBallPos.X, 0, curBallPos.Z)
				local gY = resolveGroundY(curBallPos)
				spawnFissureTrenchSlice(
					effectFolder,
					trenchBeams,
					Vector3.new(curBallPos.X, gY, curBallPos.Z),
					launchRight,
					1.15 * scaleUnit,
					2.0,
					true
				)
			end
		elseif not didDetonate then
			didDetonate = true
			triggerCameraShake(lockedEndTarget, 0.30, 0.35, isLocal)
			if purpleModel then
				purpleModel.Destroy()
				purpleModel = nil
			end
			for _, bm in ipairs(downBeams) do
				bm:Destroy()
			end
			table.clear(downBeams)
			local impactGroundY = resolveGroundY(lockedEndTarget)
			spawnBaseDetonationBurst(effectFolder, trenchBeams, lockedEndTarget, impactGroundY, flyDir)
		end
	end)
end

-- ============================================================================
-- DB_GOKU (4.20s) 4-PHASE SAKUGA KAMEHAMEHA CINEMATIC SYSTEM
-- ============================================================================
local function resolveGokuHandChargePos(model: Model?, fallbackBase: Vector3, flatFwd: Vector3, scaleUnit: number): Vector3
	local rightAxis = Vector3.new(-flatFwd.Z, 0, flatFwd.X)
	rightAxis = if rightAxis.Magnitude > 0.05 then rightAxis.Unit else Vector3.new(1, 0, 0)
	if model and model.Parent then
		local rHand = model:FindFirstChild("RightHand")
		local lHand = model:FindFirstChild("LeftHand")
		if rHand and rHand:IsA("BasePart") and lHand and lHand:IsA("BasePart") then
			return (rHand.Position + lHand.Position) * 0.5
		end
		local upperTorso = model:FindFirstChild("UpperTorso")
		if upperTorso and upperTorso:IsA("BasePart") then
			return (upperTorso.CFrame * CFrame.new(1.35 * scaleUnit, -0.45 * scaleUnit, 0.45 * scaleUnit)).Position
		end
	end
	return fallbackBase + Vector3.new(0, 0.45 * scaleUnit, 0) + rightAxis * (1.25 * scaleUnit) - flatFwd * (0.45 * scaleUnit)
end

local function resolveGokuMuzzlePos(model: Model?, beamDir: Vector3, fallbackBase: Vector3, flatFwd: Vector3, scaleUnit: number): Vector3
	if model and model.Parent then
		local rHand = model:FindFirstChild("RightHand")
		local lHand = model:FindFirstChild("LeftHand")
		if rHand and rHand:IsA("BasePart") and lHand and lHand:IsA("BasePart") then
			return ((rHand.Position + lHand.Position) * 0.5) + beamDir * (0.70 * scaleUnit)
		end
		local upperTorso = model:FindFirstChild("UpperTorso")
		if upperTorso and upperTorso:IsA("BasePart") then
			return (upperTorso.CFrame * CFrame.new(0, 0.05 * scaleUnit, -2.85 * scaleUnit)).Position
		end
	end
	return fallbackBase + Vector3.new(0, 0.35 * scaleUnit, 0) + flatFwd * (2.85 * scaleUnit)
end

local GOKU_DEEP_COBALT = Color3.fromRGB(0, 60, 230)
local GOKU_VIVID_AZURE = Color3.fromRGB(0, 145, 255)
local GOKU_HOT_CORE = Color3.fromRGB(150, 245, 255)
local GOKU_LIGHTNING_COL = Color3.fromRGB(120, 230, 255)
local GOKU_GRADIENT_SEQ = ColorSequence.new({
	ColorSequenceKeypoint.new(0, GOKU_HOT_CORE),
	ColorSequenceKeypoint.new(0.45, GOKU_VIVID_AZURE),
	ColorSequenceKeypoint.new(1, GOKU_DEEP_COBALT),
})

local function createGokuAuraSheath(parent: Instance, originPos: Vector3, scaleUnit: number): (Part, { Beam })
	local holder = makeSafePart(
		parent,
		"GokuKiAuraSheathAnchor",
		Enum.PartType.Block,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(originPos),
		GOKU_VIVID_AZURE,
		Enum.Material.SmoothPlastic,
		1
	)
	local beams: { Beam } = {}
	local halfHeight = 3.25 * scaleUnit
	local outerTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.12),
		NumberSequenceKeypoint.new(0.78, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	local innerTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.16),
		NumberSequenceKeypoint.new(0.76, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})

	local layers = {
		{ Prefix = "GokuOuterCobaltAura_", Angles = { 0, 60, 120 }, Color = GOKU_DEEP_COBALT, LightEm = 0.24, Bright = 2.4, Trans = outerTrans, W0 = 3.2, W1 = 4.0, Rad = 1.75 },
		{ Prefix = "GokuInnerAzureAura_", Angles = { 30, 90, 150 }, Color = GOKU_VIVID_AZURE, LightEm = 0.78, Bright = 3.8, Trans = innerTrans, W0 = 2.5, W1 = 3.3, Rad = 1.55 },
	}
	for _, layer in ipairs(layers) do
		for idx, deg in ipairs(layer.Angles) do
			local ang = math.rad(deg)
			local rOff = Vector3.new(math.cos(ang), 0, math.sin(ang)) * (layer.Rad * scaleUnit)
			local aBot = Instance.new("Attachment")
			aBot.Position = rOff + Vector3.new(0, -halfHeight * 0.55, 0)
			aBot.Parent = holder
			local aTop = Instance.new("Attachment")
			aTop.Position = rOff + Vector3.new(0, halfHeight * 1.15, 0)
			aTop.Parent = holder

			local b = Instance.new("Beam")
			b.Name = layer.Prefix .. tostring(idx)
			b.Attachment0 = aBot
			b.Attachment1 = aTop
			b.Texture = VFXAssets.Textures.FX_AuraVerticalFlow
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = 6
			b.TextureSpeed = 3.2
			b.Width0 = layer.W0 * scaleUnit
			b.Width1 = layer.W1 * scaleUnit
			b.Segments = 6
			b.Brightness = layer.Bright
			b.LightEmission = layer.LightEm
			b.LightInfluence = 0
			b.Color = ColorSequence.new(layer.Color)
			b.Transparency = layer.Trans
			b.Parent = holder
			table.insert(beams, b)
		end
	end
	return holder, beams
end

local function emitKameWaveRingBurst(parent: Instance, pos: Vector3, axisDir: Vector3, startDia: number, endDia: number, speed: number, life: number)
	if not parent.Parent then
		return
	end
	local waveTex = VFXAssets.Textures.Canon_GokuKameWaveRing or VFXAssets.Textures.Ptc_WindPressureRing
	VFXToolkit.EmitSpriteBurst(parent, pos, waveTex, 1, {
		Name = "GokuKameWaveRing",
		Color = GOKU_GRADIENT_SEQ,
		Size = NumberSequence.new(startDia, endDia),
		Speed = NumberRange.new(speed, speed * 1.15),
		Lifetime = NumberRange.new(life, life + 0.04),
		SpreadAngle = Vector2.new(3, 3),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LightEmission = 0.78,
		Brightness = 3.8,
		RotSpeed = NumberRange.new(-240, 240),
		AnchorCFrame = CFrame.lookAt(pos, pos + axisDir),
		EmissionDirection = Enum.NormalId.Front,
	})
end

local function playGokuKamehamehaCinematic(
	ctx: GojoVFXContext,
	effectFolder: Folder,
	isLocal: boolean,
	skillDur: number,
	startClk: number,
	resolveGroundY: (Vector3) -> number,
	sampleOrigin: () -> (Vector3, Vector3, Vector3),
	initBasePos: Vector3,
	flatFwd: Vector3
)
	local scaleUnit = math.max(0.85, ctx.RigScale)

	-- Resolve target clamped up to 100 studs for Kamehameha beam range
	local targetCenter: Vector3
	if typeof(ctx.TargetPos) == "Vector3" then
		local tPos = ctx.TargetPos :: Vector3
		local flatDelta = Vector3.new(tPos.X - initBasePos.X, 0, tPos.Z - initBasePos.Z)
		local tDist = flatDelta.Magnitude
		if tDist < 4 then
			targetCenter = initBasePos + flatFwd * 30
		elseif tDist > 100 then
			targetCenter = initBasePos + flatDelta.Unit * 100
		else
			targetCenter = Vector3.new(tPos.X, initBasePos.Y, tPos.Z)
		end
	else
		targetCenter = initBasePos + flatFwd * 30
	end
	local initFloorY = resolveGroundY(initBasePos)
	local targetFloorY = resolveGroundY(targetCenter)
	if targetFloorY > initFloorY + 3.5 then
		targetFloorY = resolveGroundY(Vector3.new(targetCenter.X, initFloorY + 2.0, targetCenter.Z))
		if targetFloorY > initFloorY + 3.5 then
			targetFloorY = initFloorY
		end
	end
	local impactTargetPos = Vector3.new(targetCenter.X, targetFloorY + 2.2, targetCenter.Z)

	-- Subtle blue Ki aura highlight on Goku during cast (FillTransparency >= 0.86, zero text callouts)
	local bodyHL: Highlight? = nil
	if ctx.UnitModel and ctx.UnitModel.Parent then
		local hl = Instance.new("Highlight")
		hl.Name = "GokuKameBodyHighlight"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = GOKU_VIVID_AZURE
		hl.FillTransparency = 0.88
		hl.OutlineColor = GOKU_VIVID_AZURE
		hl.OutlineTransparency = 0.12
		hl.Parent = ctx.UnitModel
		bodyHL = hl
	end

	-- Phase 1 visual handles (0.00s - 1.44s)
	local initChargePos = resolveGokuHandChargePos(ctx.UnitModel, initBasePos, flatFwd, scaleUnit)
	local palmSwirl = VFXToolkit.SpawnVFXMesh(
		effectFolder,
		"Mesh_SwirlSphere",
		Vector3.new(0.45 * scaleUnit, 0.45 * scaleUnit, 0.45 * scaleUnit),
		CFrame.new(initChargePos),
		GOKU_VIVID_AZURE,
		Enum.Material.Neon,
		0.12
	)
	local swirlHL = Instance.new("Highlight")
	swirlHL.DepthMode = Enum.HighlightDepthMode.Occluded
	swirlHL.FillColor = GOKU_VIVID_AZURE
	swirlHL.FillTransparency = 0.55
	swirlHL.OutlineColor = Color3.new(1, 1, 1)
	swirlHL.OutlineTransparency = 0.06
	swirlHL.Parent = palmSwirl

	local chargeLight = Instance.new("PointLight")
	chargeLight.Color = GOKU_VIVID_AZURE
	chargeLight.Range = 28
	chargeLight.Brightness = 2.4
	chargeLight.Shadows = false
	chargeLight.Parent = palmSwirl

	-- Layered billboard CuppedPalmCoreStar & swirling GokuKameWaveRing strictly inside cupped palms
	local palmOrbEm = Instance.new("ParticleEmitter")
	palmOrbEm.Name = "PalmPlasmaOrbEmitter"
	palmOrbEm.Texture = VFXAssets.Textures.Detail_Goku_CuppedPalmCoreStar
	palmOrbEm.LockedToPart = true
	palmOrbEm.LightEmission = 0.80
	palmOrbEm.Brightness = 4.2
	palmOrbEm.LightInfluence = 0
	palmOrbEm.Rate = 24
	palmOrbEm.Speed = NumberRange.new(0, 0.4)
	palmOrbEm.Lifetime = NumberRange.new(0.18, 0.26)
	palmOrbEm.RotSpeed = NumberRange.new(-260, 260)
	palmOrbEm.Rotation = NumberRange.new(0, 360)
	palmOrbEm.Color = GOKU_GRADIENT_SEQ
	palmOrbEm.Size = NumberSequence.new(0.75 * scaleUnit, 2.0 * scaleUnit)
	palmOrbEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.65, 0.16),
		NumberSequenceKeypoint.new(1, 1),
	})
	palmOrbEm.Parent = palmSwirl

	local palmWaveEm = Instance.new("ParticleEmitter")
	palmWaveEm.Name = "PalmKameWaveEmitter"
	palmWaveEm.Texture = VFXAssets.Textures.Canon_GokuKameWaveRing or VFXAssets.Textures.Ptc_WindPressureRing
	palmWaveEm.LockedToPart = true
	palmWaveEm.LightEmission = 0.78
	palmWaveEm.Brightness = 3.8
	palmWaveEm.LightInfluence = 0
	palmWaveEm.Rate = 16
	palmWaveEm.Speed = NumberRange.new(0, 0.2)
	palmWaveEm.Lifetime = NumberRange.new(0.20, 0.28)
	palmWaveEm.RotSpeed = NumberRange.new(-360, 360)
	palmWaveEm.Rotation = NumberRange.new(0, 360)
	palmWaveEm.Color = GOKU_GRADIENT_SEQ
	palmWaveEm.Size = NumberSequence.new(0.55 * scaleUnit, 1.65 * scaleUnit)
	palmWaveEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(0.75, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	palmWaveEm.Parent = palmSwirl

	-- 6 live 3D crackling Beam_LightningJagged arcs snapping to forearms/shoulders and cracked floor
	local chargeBolts: { ChainedBeamHandle } = {}
	for b = 1, 6 do
		local handle = createChainedLightningBeam(
			effectFolder,
			"KameChargeBolt_" .. tostring(b),
			4,
			GOKU_GRADIENT_SEQ,
			0.22 * scaleUnit,
			0.11 * scaleUnit,
			VFXAssets.Textures.Beam_LightningJagged,
			0.68
		)
		for _, bm in ipairs(handle.Beams) do
			bm.Brightness = 4.0
			bm.LightEmission = 0.80
		end
		table.insert(chargeBolts, handle)
	end

	-- Vertical Ki Aura Sheath & 12 levitating orbital debris stones
	local auraHolder: Part? = nil
	local auraBeams: { Beam } = {}
	type LevitatingStone = {
		Part: BasePart,
		Angle: number,
		Radius: number,
		TargetHeight: number,
		RiseSpeed: number,
		OrbitSpeed: number,
		RotSpeed: Vector3,
		BaseSize: Vector3,
		Pos: Vector3,
	}
	local stones: { LevitatingStone } = {}

	-- Phase 2/3 handles
	local kameBeamHandle: VFXToolkit.EnergyBeamHandle? = nil

	local nextBoltClk = 0
	local nextRingDustClk = 0.18
	local nextSustainRingClk = 1.48
	local nextShakeClk = 1.48
	local nextSyllableIdx = 1
	local SYLLABLE_TIMES = { 0.25, 0.55, 0.85, 1.15 }

	local didGroundShatter = false
	local didStartKiAura = false
	local didLaunchBackblast = false
	local didStartBeam = false
	local didStartPhase4 = false
	local didStopCameraShake = false
	local lastEndPos = impactTargetPos

	local renderConn: RBXScriptConnection? = nil

	local function destroyChargePhase()
		if palmSwirl.Parent then
			palmOrbEm.Enabled = false
			palmWaveEm.Enabled = false
			palmSwirl:Destroy()
		end
		if auraHolder and auraHolder.Parent then
			for _, b in ipairs(auraBeams) do
				b.Enabled = false
			end
			auraHolder:Destroy()
		end
		auraHolder = nil
		table.clear(auraBeams)
		for _, bolt in ipairs(chargeBolts) do
			bolt:Destroy()
		end
		table.clear(chargeBolts)
	end

	local function destroyFloatingStones()
		for _, st in ipairs(stones) do
			if st.Part.Parent then
				st.Part:Destroy()
			end
		end
		table.clear(stones)
	end

	local function stopShakeImmediate()
		if isLocal and not didStopCameraShake then
			didStopCameraShake = true
			stopCameraShake()
		end
	end

	local function fullTeardown()
		if renderConn and renderConn.Connected then
			renderConn:Disconnect()
		end
		destroyChargePhase()
		destroyFloatingStones()
		if kameBeamHandle then
			kameBeamHandle:Destroy(0.10)
			kameBeamHandle = nil
		end
		stopShakeImmediate()
		if bodyHL and bodyHL.Parent then
			bodyHL:Destroy()
		end
		bodyHL = nil
		if effectFolder.Parent then
			effectFolder:Destroy()
		end
	end

	task.delay(4.55, fullTeardown)

	renderConn = RunService.RenderStepped:Connect(function(dt: number)
		local nowClk = os.clock()
		local elapsed = nowClk - startClk
		local stepDt = math.min(dt, 0.05)

		if elapsed >= 4.50 or not effectFolder.Parent then
			fullTeardown()
			return
		end

		local curPos, curFwd, curRight = sampleOrigin()
		local curFlatFwd = Vector3.new(curFwd.X, 0, curFwd.Z)
		curFlatFwd = if curFlatFwd.Magnitude < 0.01 then flatFwd else curFlatFwd.Unit
		local curFloorY = resolveGroundY(curPos)

		if bodyHL and bodyHL.Parent then
			if elapsed >= skillDur then
				bodyHL:Destroy()
				bodyHL = nil
			elseif elapsed > 3.20 then
				local fadeA = subProgress(elapsed, 3.20, skillDur)
				bodyHL.OutlineTransparency = 0.18 + fadeA * 0.82
				bodyHL.FillTransparency = 0.88 + fadeA * 0.12
			end
		end

		-- Stance Crack (0.16s) + CuppedPalmCoreStar flash
		if not didGroundShatter and elapsed >= 0.16 then
			didGroundShatter = true
			VFXToolkit.SpawnSakugaCard3D(
				effectFolder,
				CFrame.lookAt(palmSwirl.Position, palmSwirl.Position + curFlatFwd),
				VFXAssets.Textures.Detail_Goku_CuppedPalmCoreStar,
				5.2 * scaleUnit,
				5.2 * scaleUnit,
				{
					Name = "GokuCuppedPalmCoreStarCard",
					Color = GOKU_HOT_CORE,
					DeepRimColor = GOKU_VIVID_AZURE,
					Brightness = 4.2,
					StartScale = 0.55,
					EndScale = 1.25,
					SpinDegPerSec = 140,
					LifeSec = 1.20,
					StartTransparency = 0.04,
				}
			)
			local stanceGround = Vector3.new(curPos.X, curFloorY, curPos.Z)
			VFXToolkit.SpawnCleanGroundImpact(effectFolder, stanceGround, {
				Radius = 6.8 * scaleUnit,
				PrimaryColor = GOKU_VIVID_AZURE,
				SecondaryColor = GOKU_HOT_CORE,
				LifeSec = 1.25,
				RockCount = 6,
				WithCrater = false,
				WithScorch = false,
			})
			VFXToolkit.SpawnDecalPlate(
				effectFolder,
				"GokuStanceCrater",
				VFXAssets.Textures.Ground_CraterCrack,
				stanceGround + Vector3.new(0, 0.04, 0),
				13.5 * scaleUnit,
				Color3.new(1, 1, 1),
				0.14,
				1.75,
				math.random(0, 360)
			)
			VFXToolkit.SpawnDecalPlate(
				effectFolder,
				"GokuStanceFissureGlow",
				VFXAssets.Textures.Ground_EnergyFissureGlow or VFXAssets.Textures.Ground_CraterCrack,
				stanceGround + Vector3.new(0, 0.06, 0),
				13.8 * scaleUnit,
				GOKU_VIVID_AZURE,
				0.04,
				1.45,
				math.random(0, 360)
			)
			VFXToolkit.EmitSpriteBurst(
				effectFolder,
				stanceGround + Vector3.new(0, 0.10, 0),
				VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp,
				1,
				{
					Name = "GokuStancePressureRing",
					Color = ColorSequence.new(GOKU_VIVID_AZURE, GOKU_DEEP_COBALT),
					Size = NumberSequence.new(3.5 * scaleUnit, 16.0 * scaleUnit),
					Speed = NumberRange.new(0.5, 1.5),
					Lifetime = NumberRange.new(0.32, 0.40),
					SpreadAngle = Vector2.zero,
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = 0.76,
					Brightness = 3.6,
					AnchorCFrame = CFrame.lookAt(stanceGround + Vector3.new(0, 0.10, 0), stanceGround + Vector3.new(0, 5, 0), curFlatFwd),
					EmissionDirection = Enum.NormalId.Front,
				}
			)
		end

		-- Spawn Vertical Ki Aura Sheath & 12 orbital stones at 0.18s
		if not didStartKiAura and elapsed >= 0.18 then
			didStartKiAura = true
			auraHolder, auraBeams = createGokuAuraSheath(effectFolder, Vector3.new(curPos.X, curFloorY + 2.4 * scaleUnit, curPos.Z), scaleUnit)
			for i = 1, 12 do
				local ang = ((i - 1) / 12) * math.pi * 2 + (math.random() - 0.5) * 0.25
				local rDist = (3.0 + math.random() * 5.0) * scaleUnit
				local sScale = (0.45 + math.random() * 0.45) * scaleUnit
				local rockSz = Vector3.new(sScale * 1.15, sScale * 1.45, sScale * 0.95)
				local startPos = Vector3.new(curPos.X + math.cos(ang) * rDist, curFloorY + 0.40, curPos.Z + math.sin(ang) * rDist)
				local rock = createVFXMesh(
					effectFolder,
					"Mesh_DebrisRock",
					rockSz,
					CFrame.new(startPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
					Color3.fromRGB(78, 72, 68),
					Enum.Material.Slate,
					0.06
				) or makeSafeWedge(
					effectFolder,
					"GokuLevRock_" .. tostring(i),
					rockSz,
					CFrame.new(startPos),
					Color3.fromRGB(78, 72, 68),
					Enum.Material.Slate,
					0.06
				)
				table.insert(stones, {
					Part = rock,
					Angle = ang,
					Radius = rDist,
					TargetHeight = (0.8 + math.random() * 3.4) * scaleUnit,
					RiseSpeed = 1.6 + math.random() * 1.4,
					OrbitSpeed = (0.8 + math.random() * 0.9) * (if i % 2 == 0 then 1 else -1),
					RotSpeed = Vector3.new((math.random() - 0.5) * 8, (math.random() - 0.5) * 8, (math.random() - 0.5) * 8),
					BaseSize = rockSz,
					Pos = startPos,
				})
			end
		end

		-- PHASE 1: Cupped-Hand Plasma Core & Environmental Ki (0.00s - 1.44s)
		if elapsed < 1.44 then
			local chargePos = resolveGokuHandChargePos(ctx.UnitModel, curPos, curFlatFwd, scaleUnit)
			local growA = clamp01(subProgress(elapsed, 0.20, 1.38))
			-- Strictly <= 1.70 * scaleUnit inside cupped palms
			local swirlDia = (0.35 + 1.35 * growA) * scaleUnit

			if palmSwirl.Parent then
				palmSwirl.Size = Vector3.new(swirlDia, swirlDia, swirlDia)
				palmSwirl.CFrame = CFrame.new(chargePos) * CFrame.Angles(elapsed * 9.0, elapsed * 14.5, 0)
			end
			if auraHolder and auraHolder.Parent then
				auraHolder.CFrame = CFrame.new(curPos.X, curFloorY + 2.4 * scaleUnit, curPos.Z) * CFrame.Angles(0, elapsed * 2.2, 0)
			end

			-- Update trembling / levitating 12 stones
			for _, st in ipairs(stones) do
				if st.Part.Parent then
					local liftFrac = smootherStep(subProgress(elapsed, 0.18, 1.36))
					local curOrbitR = st.Radius * (1.0 - 0.18 * liftFrac)
					local curAng = st.Angle + elapsed * st.OrbitSpeed * 0.85
					local shake = Vector3.new(math.sin(elapsed * 65 + st.Angle) * 0.08, math.cos(elapsed * 72 + st.Angle) * 0.08, 0) * growA
					local p = Vector3.new(
						curPos.X + math.cos(curAng) * curOrbitR,
						curFloorY + 0.40 + st.TargetHeight * liftFrac,
						curPos.Z + math.sin(curAng) * curOrbitR
					) + shake
					st.Pos = p
					st.Part.CFrame = CFrame.new(p) * CFrame.Angles(st.RotSpeed.X * elapsed, st.RotSpeed.Y * elapsed, st.RotSpeed.Z * elapsed)
				end
			end

			-- Rhythmic 4-syllable "KA! ME! HA! ME!" pulses (0.25, 0.55, 0.85, 1.15)
			if nextSyllableIdx <= #SYLLABLE_TIMES and elapsed >= SYLLABLE_TIMES[nextSyllableIdx] then
				local pScale = (0.85 + nextSyllableIdx * 0.18) * scaleUnit
				nextSyllableIdx += 1
				VFXToolkit.CameraJuice({
					Tier = "Charge",
					Epicenter = chargePos,
					Intensity = 0.65 + nextSyllableIdx * 0.12,
					Duration = 0.24,
					IsLocal = isLocal,
				})
				VFXToolkit.SpawnLightningArcs(
					effectFolder,
					chargePos,
					Vector3.new(curPos.X + (math.random() - 0.5) * 6.5 * scaleUnit, curFloorY + 0.15, curPos.Z + (math.random() - 0.5) * 6.5 * scaleUnit),
					{
						ArcCount = 2,
						Color = GOKU_VIVID_AZURE,
						CoreColor = Color3.new(1, 1, 1),
						Width = 0.72 * scaleUnit,
						Jitter = 1.35 * scaleUnit,
						LifeSec = 0.18,
						Segments = 7,
					}
				)
				VFXToolkit.EmitSpriteBurst(effectFolder, chargePos, VFXAssets.Textures.Ptc_ImpactStar4, 1, {
					Name = "KameSyllableStar4",
					Color = GOKU_GRADIENT_SEQ,
					Size = NumberSequence.new(0.6 * pScale, 3.6 * pScale),
					Speed = NumberRange.new(0, 1),
					Lifetime = NumberRange.new(0.16, 0.22),
					SpreadAngle = Vector2.zero,
					LightEmission = 0.80,
					Brightness = 3.8,
					RotSpeed = NumberRange.new(-180, 180),
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, chargePos, VFXAssets.Textures.Ptc_MuzzleFlareSpikes, 2, {
					Name = "KameSyllableFlare",
					Color = GOKU_GRADIENT_SEQ,
					Size = NumberSequence.new(0.5 * pScale, 2.8 * pScale),
					Speed = NumberRange.new(0, 2),
					Lifetime = NumberRange.new(0.15, 0.20),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 0.80,
					Brightness = 3.8,
					RotSpeed = NumberRange.new(-320, 320),
				})
				local sucAnchor, sucEm = VFXToolkit.EmitSpriteBurst(effectFolder, chargePos, VFXAssets.Textures.Ptc_SparkStreak, 18, {
					Name = "KameInwardNeedles",
					Color = GOKU_GRADIENT_SEQ,
					Size = NumberSequence.new(0.45 * scaleUnit, 0.08 * scaleUnit),
					Speed = NumberRange.new(36, 48),
					Lifetime = NumberRange.new(0.22, 0.28),
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					LightEmission = 0.78,
					Brightness = 3.6,
					EmitDelay = 0.01,
				})
				sucEm.Shape = Enum.ParticleEmitterShape.Sphere
				sucEm.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
				sucEm.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
				sucAnchor.Size = Vector3.new(28 * scaleUnit, 28 * scaleUnit, 28 * scaleUnit)
			end

			-- 6 live crackling arcs (3 to forearms/shoulders + 3 to cracked ground around boots)
			if elapsed >= nextBoltClk then
				nextBoltClk = elapsed + 0.04
				for idx, bolt in ipairs(chargeBolts) do
					if idx <= 3 then
						local armTarget = curPos + curRight * ((idx - 2) * 0.9 * scaleUnit) + Vector3.new(0, (0.3 + idx * 0.5) * scaleUnit, 0) - curFlatFwd * (0.2 * scaleUnit)
						bolt:Update(chargePos, armTarget, 0.38 * scaleUnit, 0.16 * scaleUnit, 0.08 * scaleUnit)
					else
						local ang = (idx - 3) * 2.1 + math.random() * 1.4
						local bootRadius = (3.2 + math.random() * 3.8) * scaleUnit
						local floorHit = Vector3.new(curPos.X + math.cos(ang) * bootRadius, curFloorY + 0.08, curPos.Z + math.sin(ang) * bootRadius)
						bolt:Update(chargePos, floorHit, 0.72 * scaleUnit, 0.22 * scaleUnit, 0.11 * scaleUnit)
					end
				end
			end

			-- Every 0.24s: inward-contracting KameWaveRing + WindPressureRing + hugging foot smoke
			if elapsed >= nextRingDustClk and elapsed >= 0.18 then
				nextRingDustClk = elapsed + 0.24
				local footPos = Vector3.new(curPos.X, curFloorY + 0.10, curPos.Z)
				VFXToolkit.EmitSpriteBurst(effectFolder, footPos, VFXAssets.Textures.Canon_GokuKameWaveRing or VFXAssets.Textures.Ptc_WindPressureRing, 1, {
					Name = "KameChargeContractRing",
					Color = GOKU_GRADIENT_SEQ,
					Size = NumberSequence.new(11.5 * scaleUnit, 2.2 * scaleUnit),
					Speed = NumberRange.new(0.2, 0.6),
					Lifetime = NumberRange.new(0.26, 0.32),
					SpreadAngle = Vector2.zero,
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = 0.76,
					Brightness = 3.6,
					RotSpeed = NumberRange.new(160, 240),
					AnchorCFrame = CFrame.lookAt(footPos, footPos + Vector3.yAxis, curFlatFwd),
					EmissionDirection = Enum.NormalId.Front,
				})
				VFXToolkit.EmitSpriteBurst(effectFolder, footPos + Vector3.new(0, 0.28, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 4, {
					Name = "KameChargeFootDust",
					Color = ColorSequence.new(Color3.fromRGB(48, 62, 92), Color3.fromRGB(28, 34, 48)),
					Size = NumberSequence.new(1.8 * scaleUnit, 4.4 * scaleUnit),
					Speed = NumberRange.new(6, 12),
					Lifetime = NumberRange.new(0.32, 0.52),
					SpreadAngle = Vector2.new(85, 85),
					LightEmission = 0.06,
					Brightness = 1.0,
				})
			end
			return
		end

		-- Resolve beam trajectory cleanly in front of outstretched palms
		local aimGuessVec = impactTargetPos - curPos
		local roughDir = if aimGuessVec.Magnitude > 0.05 then aimGuessVec.Unit else curFlatFwd
		local handTipPos = resolveGokuMuzzlePos(ctx.UnitModel, roughDir, curPos, curFlatFwd, scaleUnit)
		local aimVec = impactTargetPos - handTipPos
		local beamLen = math.clamp(aimVec.Magnitude, 8, 105)
		local beamDir = if aimVec.Magnitude > 0.05 then aimVec.Unit else curFlatFwd
		local endPos = handTipPos + beamDir * beamLen

		-- PHASE 2 (1.44s+): "HAAA!!" Launch Impact Flash, Rear Backblast, Debris Blast-Away & 3 Staggered Launch Rings
		if not didLaunchBackblast then
			didLaunchBackblast = true
			destroyChargePhase()

			VFXToolkit.CameraJuice({
				Tier = "Release",
				Epicenter = handTipPos,
				Intensity = 1.15,
				Duration = 0.30,
				FovPunch = 8.5,
				IsLocal = isLocal,
			})
			VFXToolkit.SpawnLightningArcs(effectFolder, handTipPos, handTipPos + beamDir * (14 * scaleUnit), {
				ArcCount = 3,
				Color = GOKU_VIVID_AZURE,
				CoreColor = Color3.new(1, 1, 1),
				Width = 0.95 * scaleUnit,
				Jitter = 2.0 * scaleUnit,
				LifeSec = 0.24,
				Segments = 8,
			})
			VFXToolkit.SpawnSakugaHitFlash(effectFolder, handTipPos + beamDir * (1.8 * scaleUnit), GOKU_VIVID_AZURE, 1.35 * scaleUnit)

			-- Rear backblast shockwave + reversed WindCone behind Goku's shoulders/boots
			local backOrigin = curPos - beamDir * (1.4 * scaleUnit)
			VFXToolkit.EmitSpriteBurst(effectFolder, backOrigin, VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp, 2, {
				Name = "KameRearBackblastRing",
				Color = GOKU_GRADIENT_SEQ,
				Size = NumberSequence.new(4.2 * scaleUnit, 14.5 * scaleUnit),
				Speed = NumberRange.new(16, 26),
				Lifetime = NumberRange.new(0.24, 0.34),
				SpreadAngle = Vector2.new(14, 14),
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				LightEmission = 0.78,
				Brightness = 3.6,
				AnchorCFrame = CFrame.lookAt(backOrigin, backOrigin - beamDir),
				EmissionDirection = Enum.NormalId.Front,
			})
			VFXToolkit.EmitSpriteBurst(effectFolder, Vector3.new(curPos.X, curFloorY + 0.5, curPos.Z) - curFlatFwd * (1.5 * scaleUnit), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 8, {
				Name = "KameRearDustPlume",
				Color = ColorSequence.new(Color3.fromRGB(48, 62, 92), Color3.fromRGB(28, 34, 48)),
				Size = NumberSequence.new(2.2 * scaleUnit, 5.8 * scaleUnit),
				Speed = NumberRange.new(16, 28),
				Lifetime = NumberRange.new(0.32, 0.56),
				SpreadAngle = Vector2.new(55, 55),
				LightEmission = 0.06,
				Brightness = 1.0,
				AnchorCFrame = CFrame.lookAt(curPos, curPos - curFlatFwd),
				EmissionDirection = Enum.NormalId.Front,
			})
			local backCone = VFXToolkit.SpawnVFXMesh(
				effectFolder,
				"Mesh_WindCone",
				Vector3.new(4.8 * scaleUnit, 4.8 * scaleUnit, 4.4 * scaleUnit),
				CFrame.lookAt(backOrigin, backOrigin - beamDir),
				GOKU_VIVID_AZURE,
				Enum.Material.Neon,
				0.12
			)
			if backCone:IsA("MeshPart") and VFXAssets.Textures.FX_MeshEnergyShell then
				pcall(function()
					backCone.TextureID = VFXAssets.Textures.FX_MeshEnergyShell
				end)
			end
			TweenService:Create(backCone, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.lookAt(backOrigin - beamDir * (4.5 * scaleUnit), backOrigin - beamDir * (9 * scaleUnit)),
				Size = Vector3.new(10.5 * scaleUnit, 10.5 * scaleUnit, 6.2 * scaleUnit),
				Transparency = 1,
			}):Play()
			Debris:AddItem(backCone, 0.36)
			-- Stretched 2-plane Detail_Goku_BackblastGaleCone Beam (-X narrow tip at backOrigin -> +X wide flare behind Goku!)
			local rearEndPos = backOrigin - beamDir * (14 * scaleUnit)
			local bbP0 = makeSafePart(effectFolder, "GokuBackblastBeamOrigin", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(backOrigin, rearEndPos), GOKU_VIVID_AZURE, Enum.Material.SmoothPlastic, 1)
			local bbP1 = makeSafePart(effectFolder, "GokuBackblastBeamTip", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(rearEndPos, rearEndPos - beamDir), GOKU_VIVID_AZURE, Enum.Material.SmoothPlastic, 1)
			local backblastBeams: { Beam } = {}
			for _, rollDeg in ipairs({ 0, 90 }) do
				local a0 = Instance.new("Attachment")
				a0.CFrame = CFrame.Angles(0, 0, math.rad(rollDeg))
				a0.Parent = bbP0
				local a1 = Instance.new("Attachment")
				a1.CFrame = CFrame.Angles(0, 0, math.rad(rollDeg))
				a1.Parent = bbP1
				local bm = Instance.new("Beam")
				bm.Name = "GokuBackblastGaleConeBeam_" .. tostring(rollDeg)
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = VFXAssets.Textures.Detail_Goku_BackblastGaleCone
				bm.TextureMode = Enum.TextureMode.Stretch
				bm.TextureLength = 1
				bm.TextureSpeed = 0
				bm.Width0 = 4.5 * scaleUnit
				bm.Width1 = 18.5 * scaleUnit
				bm.FaceCamera = false
				bm.LightEmission = 0.80
				bm.Brightness = 4.2
				bm.LightInfluence = 0
				bm.Color = GOKU_GRADIENT_SEQ
				bm.Transparency = NumberSequence.new(0.06)
				bm.Parent = bbP0
				table.insert(backblastBeams, bm)
			end
			task.delay(0.55, function()
				for _, bm in ipairs(backblastBeams) do
					if bm.Parent then
						bm.Enabled = false
					end
				end
				if bbP0.Parent then bbP0:Destroy() end
				if bbP1.Parent then bbP1:Destroy() end
			end)

			-- Violently blast all 12 levitating pebbles radially away from Goku
			for _, st in ipairs(stones) do
				if st.Part.Parent then
					local outVec = Vector3.new(st.Pos.X - curPos.X, 0.25, st.Pos.Z - curPos.Z)
					local outDir = if outVec.Magnitude > 0.05 then outVec.Unit else -curFlatFwd
					local blastEnd = st.Pos + outDir * ((14 + math.random() * 10) * scaleUnit) + Vector3.new(0, 1.5, 0)
					local flyDur = 0.45 + math.random() * 0.20
					TweenService:Create(st.Part, TweenInfo.new(flyDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = CFrame.new(blastEnd) * CFrame.Angles(math.random() * 10, math.random() * 10, math.random() * 10),
						Transparency = 1,
					}):Play()
				end
			end
			task.delay(0.70, destroyFloatingStones)

			-- 3 staggered concentric Canon_GokuKameWaveRing + Mesh_ShockRing launch rings (0.00s, 0.05s, 0.10s)
			for ringIdx = 1, 3 do
				local delaySec = (ringIdx - 1) * 0.05
				task.delay(delaySec, function()
					if not effectFolder.Parent then
						return
					end
					local ringStartPos = handTipPos + beamDir * ((0.9 + ringIdx * 1.1) * scaleUnit)
					emitKameWaveRingBurst(effectFolder, ringStartPos, beamDir, (3.2 + ringIdx * 1.2) * scaleUnit, (12.5 + ringIdx * 2.2) * scaleUnit, 42, 0.26)
					local meshCF = CFrame.lookAt(ringStartPos, ringStartPos + beamDir) * CFrame.Angles(math.rad(90), 0, 0)
					local sr = VFXToolkit.SpawnVFXMesh(
						effectFolder,
						"Mesh_ShockRing",
						Vector3.new((3.4 + ringIdx * 1.2) * scaleUnit, 0.22 * scaleUnit, (3.4 + ringIdx * 1.2) * scaleUnit),
						meshCF,
						if (ringIdx % 2 == 1) then GOKU_VIVID_AZURE else GOKU_DEEP_COBALT,
						Enum.Material.Neon,
						0.12
					)
					TweenService:Create(sr, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = meshCF * CFrame.new(0, -(5.0 + ringIdx * 2.5) * scaleUnit, 0),
						Size = Vector3.new(15.5 * scaleUnit, 0.14 * scaleUnit, 15.5 * scaleUnit),
						Transparency = 1,
					}):Play()
					Debris:AddItem(sr, 0.32)
				end)
			end
		end

		-- PHASE 3 (1.46s - 3.20s): 6-Layer Full-Power Kamehameha Torrent
		if elapsed < 3.20 then
			if elapsed < 1.46 then
				return
			end
			lastEndPos = endPos

			if not didStartBeam then
				didStartBeam = true
				kameBeamHandle = VFXToolkit.SpawnEnergyBeam3Layer(effectFolder, handTipPos, endPos, {
					CoreRadius = 1.10 * scaleUnit,
					JacketRadius = 2.40 * scaleUnit,
					CoreColor = GOKU_HOT_CORE,
					JacketColor = GOKU_VIVID_AZURE,
					HelixColor = GOKU_DEEP_COBALT,
					LightningColor = GOKU_LIGHTNING_COL,
					FlowTexture = VFXAssets.Textures.Beam_KameCorePlasma,
					SpiralTexture = VFXAssets.Textures.Beam_EnergySpiral,
					LightRange = 24,
					LightBrightness = 1.30,
					RingInterval = 0.11,
					ResolveFloorY = resolveGroundY,
					WithGroundTrench = true,
					WithImpactGrind = true,
				})
				if isLocal then
					triggerCameraShake(handTipPos, 0.22, 0.38, true, true)
					nextShakeClk = elapsed + 0.34
				end
			end

			if kameBeamHandle then
				kameBeamHandle:Update(handTipPos, endPos, elapsed, stepDt)
			end

			if elapsed >= nextSustainRingClk then
				nextSustainRingClk = elapsed + 0.22
				emitKameWaveRingBurst(effectFolder, handTipPos + beamDir * (1.6 * scaleUnit), beamDir, 4.2 * scaleUnit, 13.5 * scaleUnit, 56, 0.24)
			end

			if isLocal and elapsed >= nextShakeClk then
				nextShakeClk = elapsed + 0.34
				triggerCameraShake(handTipPos, 0.22, 0.38, true, true)
			end
			return
		end

		-- PHASE 4 (3.20s - 4.20s): 5-Layer Anime Plasma Detonation
		if not didStartPhase4 then
			didStartPhase4 = true
			stopShakeImmediate()

			if kameBeamHandle then
				kameBeamHandle:Destroy(0.22)
				kameBeamHandle = nil
			end

			local impactGroundY = resolveGroundY(lastEndPos)
			if impactGroundY > initFloorY + 3.5 then
				impactGroundY = resolveGroundY(Vector3.new(lastEndPos.X, initFloorY + 2.0, lastEndPos.Z))
				if impactGroundY > initFloorY + 3.5 then
					impactGroundY = initFloorY
				end
			end
			local detGroundPos = Vector3.new(lastEndPos.X, impactGroundY, lastEndPos.Z)
			local flatShotVec = Vector3.new(lastEndPos.X - curPos.X, 0, lastEndPos.Z - curPos.Z)
			local shotYawDeg = if flatShotVec.Magnitude > 0.1 then math.deg(math.atan2(-flatShotVec.X, -flatShotVec.Z)) else 0
			VFXToolkit.SpawnDecalPlate(
				effectFolder,
				"GokuGroundTrenchScorchPlate",
				VFXAssets.Textures.Detail_Goku_GroundTrenchScorch,
				detGroundPos + Vector3.new(0, 0.08, 0),
				42 * scaleUnit,
				GOKU_VIVID_AZURE,
				0.04,
				1.65,
				shotYawDeg
			)

			VFXToolkit.CameraJuice({
				Tier = "Impact",
				Epicenter = detGroundPos,
				Intensity = 1.25,
				Duration = 0.38,
				FovPunch = 7.5,
				HitstopSec = 0.06,
				IsLocal = isLocal,
			})
			VFXToolkit.SpawnSakugaHitFlash(effectFolder, Vector3.new(lastEndPos.X, impactGroundY + 3.0, lastEndPos.Z), GOKU_VIVID_AZURE, 2.4)
			VFXToolkit.SpawnAnimeDetonation(effectFolder, detGroundPos, {
				Radius = 15,
				PrimaryColor = GOKU_VIVID_AZURE,
				SecondaryColor = GOKU_HOT_CORE,
				LifeSec = 1.35,
				RockCount = 10,
				LightningCount = 7,
				PlumeHeight = 30,
			})

			-- Lingering vivid Canon_GokuKameWaveRing ground sweep 36 studs wide flush at impactGroundY + 0.08
			VFXToolkit.EmitSpriteBurst(
				effectFolder,
				detGroundPos + Vector3.new(0, 0.10, 0),
				VFXAssets.Textures.Canon_GokuKameWaveRing or VFXAssets.Textures.Ptc_WindPressureRing,
				2,
				{
					Name = "GokuDetonationWaveRingGlow",
					Color = GOKU_GRADIENT_SEQ,
					Size = NumberSequence.new(10, 36),
					Speed = NumberRange.new(0.2, 0.6),
					Lifetime = NumberRange.new(0.75, 0.90),
					SpreadAngle = Vector2.zero,
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					LightEmission = 0.76,
					Brightness = 3.6,
					RotSpeed = NumberRange.new(-140, 140),
					AnchorCFrame = CFrame.lookAt(detGroundPos + Vector3.new(0, 0.10, 0), detGroundPos + Vector3.new(0, 5, 0), curFlatFwd),
					EmissionDirection = Enum.NormalId.Front,
				}
			)
			local sweepPlate = makeSafePart(
				effectFolder,
				"GokuDetonationWaveSweep",
				Enum.PartType.Block,
				Vector3.new(8, 0.05, 8),
				CFrame.new(detGroundPos + Vector3.new(0, 0.08, 0)),
				GOKU_VIVID_AZURE,
				Enum.Material.SmoothPlastic,
				1
			)
			local sweepDecal = Instance.new("Decal")
			sweepDecal.Face = Enum.NormalId.Top
			sweepDecal.Texture = VFXAssets.Textures.Canon_GokuKameWaveRing or VFXAssets.Textures.Ptc_WindPressureRing
			sweepDecal.Color3 = GOKU_VIVID_AZURE
			sweepDecal.Transparency = 0.06
			sweepDecal.Parent = sweepPlate

			TweenService:Create(sweepPlate, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(36, 0.05, 36),
				CFrame = CFrame.new(detGroundPos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, math.rad(110), 0),
			}):Play()
			TweenService:Create(sweepDecal, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			}):Play()
			task.delay(0.90, function()
				if sweepPlate.Parent then
					sweepPlate:Destroy()
				end
			end)
		end
	end)
end

-- ============================================================================
-- GLOBAL SKILL CAST JUICE: DUAL-TONE HIGHLIGHT PULSE, R15 NEON AFTERIMAGES, CAMERA JUICE
-- ============================================================================
local R15_GHOST_LIMB_SET: { [string]: boolean } = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
	Torso = true,
	["Left Arm"] = true,
	["Right Arm"] = true,
	["Left Leg"] = true,
	["Right Leg"] = true,
}

local function resolveUnitCastAccent(unitId: string): Color3
	if unitId == "DB_Goku" or unitId == "DB_Goku_Evo" then
		return Color3.fromRGB(0, 175, 255)
	elseif string.find(unitId, "Gojo", 1, true) then
		return Color3.fromRGB(168, 85, 247)
	elseif string.find(unitId, "Sukuna", 1, true) or string.find(unitId, "Shanks", 1, true) or string.find(unitId, "Roger", 1, true) or string.find(unitId, "Luffy", 1, true) then
		return Color3.fromRGB(220, 38, 38)
	elseif string.find(unitId, "Zoro", 1, true) or string.find(unitId, "Piccolo", 1, true) or string.find(unitId, "Broly", 1, true) then
		return Color3.fromRGB(34, 197, 94)
	elseif string.find(unitId, "DB_", 1, true) then
		return Color3.fromRGB(250, 204, 21)
	elseif string.find(unitId, "JJK_", 1, true) then
		return Color3.fromRGB(147, 51, 234)
	elseif string.find(unitId, "OP_", 1, true) then
		return Color3.fromRGB(249, 115, 22)
	end
	return Color3.fromRGB(56, 189, 248)
end

local function pulseCharacterCastAura(unitModel: Model, accentColor: Color3)
	local existing = unitModel:FindFirstChild("SkillCastAuraPulse")
	if existing and existing:IsA("Highlight") then
		existing:Destroy()
	end
	local pulseHL = Instance.new("Highlight")
	pulseHL.Name = "SkillCastAuraPulse"
	pulseHL.DepthMode = Enum.HighlightDepthMode.Occluded
	pulseHL.FillColor = accentColor
	pulseHL.FillTransparency = 0.35
	pulseHL.OutlineColor = Color3.new(1, 1, 1)
	pulseHL.OutlineTransparency = 0.04
	pulseHL.Parent = unitModel

	TweenService:Create(pulseHL, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(pulseHL, 0.62)
end

local function spawnR15NeonGhostAfterimage(
	parent: Instance,
	unitModel: Model,
	accentColor: Color3,
	posOffset: Vector3?,
	lifeSec: number?
)
	if not parent.Parent or not unitModel.Parent then
		return
	end
	local dur = lifeSec or 0.34
	local delta = posOffset or Vector3.zero
	local ghost = Instance.new("Model")
	ghost.Name = "R15NeonAfterimage"
	local ghostParts: { BasePart } = {}

	for _, child in ipairs(unitModel:GetChildren()) do
		if child:IsA("BasePart") and R15_GHOST_LIMB_SET[child.Name] and child.Transparency < 0.9 then
			local clonePart = child:Clone()
			for _, desc in ipairs(clonePart:GetDescendants()) do
				if not desc:IsA("SpecialMesh") then
					desc:Destroy()
				end
			end
			clonePart.Anchored = true
			clonePart.CanCollide = false
			clonePart.CanTouch = false
			clonePart.CanQuery = false
			clonePart.CastShadow = false
			clonePart.Massless = true
			clonePart.Material = Enum.Material.Neon
			clonePart.Color = accentColor
			clonePart.Transparency = 0.50
			clonePart.CFrame = child.CFrame + delta
			clonePart.Parent = ghost
			table.insert(ghostParts, clonePart)
		end
	end

	if #ghostParts == 0 then
		ghost:Destroy()
		return
	end

	ghost.Parent = parent
	local ti = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, gp in ipairs(ghostParts) do
		TweenService:Create(gp, ti, {
			Transparency = 1,
		}):Play()
	end
	Debris:AddItem(ghost, dur + 0.06)
end

local function watchDashAfterimages(ctx: GojoVFXContext, accentColor: Color3, skillDur: number)
	local unitModel = ctx.UnitModel
	if not unitModel or not unitModel.Parent or not ctx.VFXFolder.Parent then
		return
	end
	local rootPart = unitModel:FindFirstChild("HumanoidRootPart") or unitModel.PrimaryPart
	if not rootPart or not rootPart:IsA("BasePart") then
		return
	end

	local startClk = os.clock()
	local lastPos = rootPart.Position
	local lastGhostClk = -1
	local ghostsSpawned = 0
	local maxGhosts = 4
	local conn: RBXScriptConnection? = nil

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClk
		if elapsed >= skillDur or ghostsSpawned >= maxGhosts or not unitModel.Parent or not rootPart.Parent or not ctx.VFXFolder.Parent then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			return
		end
		local curPos = rootPart.Position
		local stepVec = curPos - lastPos
		local stepDist = stepVec.Magnitude
		if stepDist >= 2.8 then
			-- Teleport / flash-step detected: immediately spawn 2 translucent Neon R15 afterimages along warp path
			spawnR15NeonGhostAfterimage(ctx.VFXFolder, unitModel, accentColor, lastPos - curPos, 0.36)
			spawnR15NeonGhostAfterimage(ctx.VFXFolder, unitModel, accentColor:Lerp(Color3.new(1, 1, 1), 0.35), (lastPos - curPos) * 0.5, 0.30)
			ghostsSpawned += 2
			lastGhostClk = elapsed
			lastPos = curPos
		elseif stepDist >= 0.55 and (elapsed - lastGhostClk) >= 0.09 then
			-- High-speed dash / lunge detected: spawn 2 staggered translucent Neon R15 afterimages
			spawnR15NeonGhostAfterimage(ctx.VFXFolder, unitModel, accentColor, Vector3.zero, 0.34)
			ghostsSpawned += 1
			lastGhostClk = elapsed
			if ghostsSpawned < maxGhosts then
				task.delay(0.075, function()
					if unitModel.Parent and ctx.VFXFolder.Parent then
						spawnR15NeonGhostAfterimage(ctx.VFXFolder, unitModel, accentColor:Lerp(Color3.new(1, 1, 1), 0.30), Vector3.zero, 0.30)
					end
				end)
				ghostsSpawned += 1
			end
			lastPos = curPos
		elseif stepDist > 0.15 then
			lastPos = curPos
		end
	end)
end

-- ============================================================================
-- FULL 3-TIER GOJO & GOKU VFX DIRECTOR
-- ============================================================================
function UnitSkillVFXEngine.PlayGojoSkillVFX(ctx: GojoVFXContext)
	local unitId = ctx.UnitId
	local isLocal = if ctx.IsLocal ~= nil then ctx.IsLocal else true
	local skillDur = UnitSkillVFXEngine.GetSkillDuration(unitId)
	local castAccent = resolveUnitCastAccent(unitId)

	-- Universal cast polish: dramatic dual-tone Highlight aura pulse + dash/teleport R15 Neon afterimages
	if ctx.UnitModel and ctx.UnitModel.Parent then
		pulseCharacterCastAura(ctx.UnitModel, castAccent)
		watchDashAfterimages(ctx, castAccent, skillDur)
	end

	-- Tiered CameraJuice (charge tremor, release FOV punch, impact hitstop) for all 50 units
	local originPos = ctx.StartPos
	local impactPos = ctx.TargetPos or originPos
	if unitId ~= "DB_Goku" then
		VFXToolkit.CameraJuice({
			Tier = "Charge",
			Epicenter = originPos,
			Intensity = 0.85,
			Duration = 0.40,
			IsLocal = isLocal,
		})
		local releaseAt = math.clamp(skillDur * 0.34, 0.35, 1.45)
		local impactAt = math.clamp(skillDur * 0.70, releaseAt + 0.35, math.max(releaseAt + 0.40, skillDur - 0.35))
		task.delay(releaseAt, function()
			if ctx.VFXFolder and ctx.VFXFolder.Parent then
				VFXToolkit.CameraJuice({
					Tier = "Release",
					Epicenter = originPos,
					Intensity = 1.0,
					Duration = 0.28,
					FovPunch = 7.5,
					IsLocal = isLocal,
				})
			end
		end)
		task.delay(impactAt, function()
			if ctx.VFXFolder and ctx.VFXFolder.Parent then
				VFXToolkit.CameraJuice({
					Tier = "Impact",
					Epicenter = impactPos,
					Intensity = 1.15,
					Duration = 0.34,
					FovPunch = 6.8,
					HitstopSec = 0.055,
					IsLocal = isLocal,
				})
			end
		end)
	end

	local customMod = skillModules[unitId]
	if customMod then
		customMod.PlayVFX(ctx)
		return
	end
	if not GOJO_UNIT_IDS[unitId] then
		return
	end

	local isBase = (unitId == "JJK_Gojo")
	local isEvo = (unitId == "JJK_Gojo_Evo")
	local isEndless = (unitId == "JJK_Gojo_Evo2")
	local maxVfxLifetime = if unitId == "DB_Goku" then 4.20 elseif isBase then 5.75 else (skillDur + 1.15)

	local effectFolder = Instance.new("Folder")
	effectFolder.Name = if unitId == "DB_Goku" then "GokuKamehamehaVFX" else ("GojoSkillVFX_" .. unitId)
	effectFolder.Parent = ctx.VFXFolder

	local startClk = os.clock()
	local lastFrameClk = startClk
	local conn: RBXScriptConnection? = nil

	local bodyHighlight: Highlight? = nil
	local headTrailParts: { Instance } = {}

	local function cleanupCharacterAttachments()
		if bodyHighlight and bodyHighlight.Parent then
			bodyHighlight:Destroy()
		end
		bodyHighlight = nil
		for _, inst in ipairs(headTrailParts) do
			if inst.Parent then
				inst:Destroy()
			end
		end
		table.clear(headTrailParts)
	end

	task.delay(maxVfxLifetime + 0.4, function()
		if conn and conn.Connected then
			conn:Disconnect()
		end
		cleanupCharacterAttachments()
		if effectFolder.Parent then
			effectFolder:Destroy()
		end
	end)

	local function resolveGroundY(p: Vector3): number
		if ctx.ResolveFloorY then
			return ctx.ResolveFloorY(p)
		end
		return p.Y
	end

	local function sampleOrigin(): (Vector3, Vector3, Vector3)
		local basePos = ctx.StartPos
		local yaw = ctx.FacingYaw
		if ctx.UnitModel and ctx.UnitModel.Parent then
			local rp = ctx.UnitModel.PrimaryPart or ctx.UnitModel:FindFirstChild("HumanoidRootPart")
			if rp and rp:IsA("BasePart") then
				basePos = rp.Position
				local lv = rp.CFrame.LookVector
				yaw = math.atan2(-lv.X, -lv.Z)
			end
		end
		local yawCF = CFrame.Angles(0, yaw, 0)
		return basePos, yawCF.LookVector, yawCF.RightVector
	end

	local initBasePos, initFwd, _ = sampleOrigin()
	local initFloorY = resolveGroundY(initBasePos)
	local flatFwd = Vector3.new(initFwd.X, 0, initFwd.Z)
	if flatFwd.Magnitude < 0.01 then
		flatFwd = Vector3.new(0, 0, -1)
	else
		flatFwd = flatFwd.Unit
	end

	if unitId == "DB_Goku" then
		if ctx.OnPlaySFX then
			ctx.OnPlaySFX("Skill")
		end
		playGokuKamehamehaCinematic(
			ctx,
			effectFolder,
			isLocal,
			skillDur,
			startClk,
			resolveGroundY,
			sampleOrigin,
			initBasePos,
			flatFwd
		)
		return
	end

	local targetCenter: Vector3
	if typeof(ctx.TargetPos) == "Vector3" then
		local tPos = ctx.TargetPos :: Vector3
		local tDist = (Vector3.new(tPos.X, initBasePos.Y, tPos.Z) - initBasePos).Magnitude
		if tDist < 1.0 then
			targetCenter = initBasePos + flatFwd * 26
		elseif tDist > 64 then
			targetCenter = initBasePos + (Vector3.new(tPos.X, initBasePos.Y, tPos.Z) - initBasePos).Unit * 52
		else
			targetCenter = Vector3.new(tPos.X, initBasePos.Y, tPos.Z)
		end
	else
		targetCenter = initBasePos + flatFwd * 26
	end
	local targetFloorY = resolveGroundY(targetCenter)
	if targetFloorY > initFloorY + 3.5 then
		targetFloorY = resolveGroundY(Vector3.new(targetCenter.X, initFloorY + 2.0, targetCenter.Z))
		if targetFloorY > initFloorY + 3.5 then
			targetFloorY = initFloorY
		end
	end
	targetCenter = Vector3.new(targetCenter.X, targetFloorY, targetCenter.Z)

	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	-- Body anime Highlight + glowing Six Eyes eye trails (zero text callouts)
	if ctx.UnitModel and ctx.UnitModel.Parent then
		local hl = Instance.new("Highlight")
		hl.Name = "GojoBodyAuraHighlight"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = Color3.fromRGB(56, 189, 248)
		hl.FillTransparency = 0.88
		hl.OutlineColor = Color3.fromRGB(56, 189, 248)
		hl.OutlineTransparency = 0.18
		hl.Parent = ctx.UnitModel
		bodyHighlight = hl

		local headPart = ctx.UnitModel:FindFirstChild("Head")
		if headPart and headPart:IsA("BasePart") then
			for _, side in ipairs({ -1, 1 }) do
				local a0 = Instance.new("Attachment")
				a0.Position = Vector3.new(0.18 * side, 0.10, -0.35)
				a0.Parent = headPart
				local a1 = Instance.new("Attachment")
				a1.Position = Vector3.new(0.18 * side, -0.05, -0.35)
				a1.Parent = headPart

				local tr = Instance.new("Trail")
				tr.Attachment0 = a0
				tr.Attachment1 = a1
				tr.LightEmission = 0.62
				tr.LightInfluence = 0
				tr.FaceCamera = true
				tr.Lifetime = 0.25
				tr.Color = ColorSequence.new(Color3.fromRGB(186, 230, 253), Color3.fromRGB(56, 189, 248))
				tr.Transparency = NumberSequence.new(0, 1)
				tr.WidthScale = NumberSequence.new(1, 0)
				tr.Parent = headPart

				table.insert(headTrailParts, a0)
				table.insert(headTrailParts, a1)
				table.insert(headTrailParts, tr)
			end
		end
	end

	if isBase then
		playBaseHollowPurpleCinematic(
			ctx,
			effectFolder,
			isLocal,
			skillDur,
			startClk,
			resolveGroundY,
			sampleOrigin,
			initBasePos,
			flatFwd,
			targetCenter,
			targetFloorY,
			bodyHighlight,
			cleanupCharacterAttachments
		)
		return
	end

	-- Opening ground shockwave (Mesh_ShockRing) & faceted Mesh_DebrisRock floating stones
	local initShockDia = if isEvo or isEndless then 14 else 10
	local startRingMesh = createVFXMesh(
		effectFolder,
		"Mesh_ShockRing",
		Vector3.new(2.4, 0.18, 2.4),
		CFrame.new(initBasePos.X, initFloorY + 0.12, initBasePos.Z),
		Color3.fromRGB(56, 189, 248),
		Enum.Material.Neon,
		0.12
	)
	local startRing: BasePart = startRingMesh
		or makeHorizDisc(effectFolder, "GojoAscendShockRing", 2.4, 0.16, Vector3.new(initBasePos.X, initFloorY + 0.10, initBasePos.Z), Color3.fromRGB(56, 189, 248), Enum.Material.Neon, 0.14)
	local startRingEndSz = if startRingMesh then Vector3.new(initShockDia, 0.05, initShockDia) else Vector3.new(0.05, initShockDia, initShockDia)
	TweenService:Create(startRing, TweenInfo.new(0.45, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = startRingEndSz,
		Transparency = 1,
	}):Play()

	local rocks: { FloatingRockRef } = {}
	for i = 1, 14 do
		local ang = ((i - 1) / 14) * math.pi * 2 + math.random() * 0.25
		local rad = 2.0 + math.random() * 2.5
		local sz = 0.28 + math.random() * 0.36
		local rPos = Vector3.new(initBasePos.X + math.cos(ang) * rad, initFloorY + 0.2, initBasePos.Z + math.sin(ang) * rad)
		local rPart: BasePart = createVFXMesh(
			effectFolder,
			"Mesh_DebrisRock",
			Vector3.new(sz * 1.19, sz * 1.84, sz * 0.96),
			CFrame.new(rPos),
			Color3.fromRGB(64, 60, 78),
			Enum.Material.Slate,
			0
		) or makeSafeWedge(
			effectFolder,
			"AntiGravShard_" .. tostring(i),
			Vector3.new(sz, sz * 0.78, sz * 1.25),
			CFrame.new(rPos),
			Color3.fromRGB(64, 60, 78),
			Enum.Material.Slate,
			0
		)
		table.insert(rocks, {
			Part = rPart,
			Angle = ang,
			Radius = rad,
			BaseYOffset = 0.15 + math.random() * 0.35,
			SpinSpeed = (if i % 2 == 0 then 1 else -1) * (1.2 + math.random() * 1.0),
			TargetHeight = 1.6 + math.random() * 2.8,
			RotVel = Vector3.new(math.random() * 3, math.random() * 3, math.random() * 3),
			Blasted = false,
		})
	end

	-- Shared orb & beam handles across tiers
	local blueOrb: ShaderOrbHandle? = nil
	local redOrb: ShaderOrbHandle? = nil
	local singularityOrb: ShaderOrbHandle? = nil
	local purpleOrb: ShaderOrbHandle? = nil

	local plasmaBridgeAnchorA: Part? = nil
	local plasmaBridgeAnchorB: Part? = nil
	local plasmaBridgeBeams: { Beam } = {}
	local wakeOriginAnchor: Part? = nil
	local wakeEndAnchor: Part? = nil
	local wakeBeams: { Beam } = {}

	local function destroyPlasmaBridges()
		if plasmaBridgeAnchorA and plasmaBridgeAnchorA.Parent then
			plasmaBridgeAnchorA:Destroy()
		end
		if plasmaBridgeAnchorB and plasmaBridgeAnchorB.Parent then
			plasmaBridgeAnchorB:Destroy()
		end
		plasmaBridgeAnchorA = nil
		plasmaBridgeAnchorB = nil
		table.clear(plasmaBridgeBeams)
	end

	local function destroyWakeBeams()
		if wakeOriginAnchor and wakeOriginAnchor.Parent then
			wakeOriginAnchor:Destroy()
		end
		if wakeEndAnchor and wakeEndAnchor.Parent then
			wakeEndAnchor:Destroy()
		end
		wakeOriginAnchor = nil
		wakeEndAnchor = nil
		table.clear(wakeBeams)
	end

	local function createHelixWake(originPos: Vector3, beamWidth: number, primaryCol: Color3, secCol: Color3)
		local wA = makeSafePart(effectFolder, "WakeBeamOrigin", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(originPos), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
		local wB = makeSafePart(effectFolder, "WakeBeamTip", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(originPos), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
		wakeOriginAnchor = wA
		wakeEndAnchor = wB
		for hIdx = 1, 2 do
			local att0 = Instance.new("Attachment")
			att0.Parent = wA
			local att1 = Instance.new("Attachment")
			att1.Parent = wB
			local wBeam = Instance.new("Beam")
			wBeam.Name = "PurpleHelixWake_" .. tostring(hIdx)
			wBeam.Texture = VFXAssets.Textures.Beam_VoidSmoke
			wBeam.TextureMode = Enum.TextureMode.Wrap
			wBeam.TextureLength = 8
			wBeam.TextureSpeed = 1.6
			wBeam.Attachment0 = att0
			wBeam.Attachment1 = att1
			wBeam.Segments = 36
			wBeam.FaceCamera = true
			wBeam.LightEmission = 0.58
			wBeam.LightInfluence = 0
			wBeam.Width0 = 1.2
			wBeam.Width1 = beamWidth
			wBeam.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, primaryCol),
				ColorSequenceKeypoint.new(0.5, secCol),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 175, 255)),
			})
			wBeam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.50),
				NumberSequenceKeypoint.new(0.6, 0.25),
				NumberSequenceKeypoint.new(1, 0.18),
			})
			wBeam.Parent = wA
			table.insert(wakeBeams, wBeam)
		end
	end

	-- Tier-specific state trackers
	local didStep1 = false
	local didSpawnBlue = false
	local didSpawnRed = false
	local didCreateBridges = false
	local didClash = false
	local didLaunch = false
	local didDetonate = false
	local nextBridgeBoltClock = 0
	local nextPurpleBoltClock = 0
	local nextScorchClock = 0
	local mergePosWorld = initBasePos + flatFwd * 3.0 + Vector3.new(0, 3.0, 0)

	-- Tier 3 Unlimited Void (76-stud Inside/Outside Domain + 14-stud Hollow Purple Finisher) handles
	local domainGroup: Folder? = nil
	local domainExteriorShell: Part? = nil
	local domainExteriorHL: Highlight? = nil
	local domainDescConn: RBXScriptConnection? = nil
	local domainLastInside: boolean? = nil
	local barrierOuterSphere: BasePart? = nil
	local barrierInnerVeil: BasePart? = nil
	local barrierHL: Highlight? = nil
	local portalDisc: Part? = nil
	local portalRim: Part? = nil
	local galaxyHub: Part? = nil
	local spiralBeams: { { Beam: Beam, OuterAtt: Attachment, BaseAngle: number } } = {}
	local sensoryPillars: { Part } = {}
	local starStreaks: ParticleEmitter? = nil
	local blackHoleCore: Part? = nil
	local blackHoleHL: Highlight? = nil
	local blackHoleLight: PointLight? = nil
	local blackHoleHaloGui: BillboardGui? = nil
	local blackHoleHaloImg: ImageLabel? = nil
	local accretionDiscMain: BasePart? = nil
	local accretionDiscTilt: BasePart? = nil
	local endlessBlueOrb: BasePolarityOrbHandle? = nil
	local endlessRedOrb: BasePolarityOrbHandle? = nil
	local endlessDistortOrb: Part? = nil
	local endlessConvBeams: { ChainedBeamHandle } = {}
	local endlessPurpleModel: BasePurpleHandle? = nil
	local endlessDownBeams: { ChainedBeamHandle } = {}
	local endlessTrenchBeams: { TrenchBeamEntry } = {}
	local endlessDidMergeFlash = false
	local endlessDidPurpleSpawn = false
	local endlessDidPurpleLaunch = false
	local endlessDidPurpleDetonate = false
	local endlessNextBlueRing = 1.32
	local endlessNextRedRing = 1.50
	local endlessNextBeamJitter = 0
	local endlessNextNoseCone = 0
	local endlessLastTrenchPos: Vector3? = nil
	local endlessLaunchDelta = Vector3.new(targetCenter.X - initBasePos.X, 0, targetCenter.Z - initBasePos.Z)
	local endlessLaunchDir = if endlessLaunchDelta.Magnitude < 1.0 then flatFwd else endlessLaunchDelta.Unit
	local endlessLaunchRight = Vector3.new(-endlessLaunchDir.Z, 0, endlessLaunchDir.X)
	local endlessSpawnPos = initBasePos + endlessLaunchDir * 4.4 + Vector3.new(0, 1.45, 0)
	local endlessEndTarget = endlessSpawnPos + endlessLaunchDir * 34

	local domainRadius = 38 -- 76-stud diameter encloses Gojo, commander & enemy
	local domainCenter = Vector3.new((initBasePos.X + targetCenter.X) * 0.5, targetFloorY, (initBasePos.Z + targetCenter.Z) * 0.5)
	local domainPos = Vector3.new(domainCenter.X, targetFloorY + 6.0, domainCenter.Z)
	local blackHolePos = Vector3.new(domainCenter.X, targetFloorY + 20.0, domainCenter.Z)

	local function maskDomainDescendant(inst: Instance, isInside: boolean)
		if inst:IsA("BasePart") then
			inst.LocalTransparencyModifier = if isInside then 0 else 1
		elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") or inst:IsA("Highlight") or inst:IsA("PointLight") then
			inst.Enabled = isInside
		elseif inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
			if not isInside then
				if inst.Enabled then
					inst:SetAttribute("_DomWasEnabled", true)
					inst.Enabled = false
				end
			else
				if inst:GetAttribute("_DomWasEnabled") == true then
					inst.Enabled = true
					inst:SetAttribute("_DomWasEnabled", nil)
				end
			end
		elseif inst:IsA("Decal") then
			if not isInside then
				if inst:GetAttribute("_DomSavedTrans") == nil then
					inst:SetAttribute("_DomSavedTrans", inst.Transparency)
				end
				inst.Transparency = 1
			else
				local saved = inst:GetAttribute("_DomSavedTrans")
				if typeof(saved) == "number" then
					inst.Transparency = saved
					inst:SetAttribute("_DomSavedTrans", nil)
				end
			end
		end
	end

	local function applyPerClientDomainVisibility(isInside: boolean)
		if domainExteriorShell and domainExteriorShell.Parent then
			domainExteriorShell.LocalTransparencyModifier = if isInside then 1 else 0
		end
		if domainExteriorHL then
			domainExteriorHL.Enabled = not isInside
		end
		if domainLastInside ~= isInside and domainGroup and domainGroup.Parent then
			domainLastInside = isInside
			for _, desc in ipairs(domainGroup:GetDescendants()) do
				maskDomainDescendant(desc, isInside)
			end
		end
	end

	local function cleanupEndlessExtras()
		if domainDescConn and domainDescConn.Connected then
			domainDescConn:Disconnect()
		end
		domainDescConn = nil
		if endlessBlueOrb then
			endlessBlueOrb.Destroy()
			endlessBlueOrb = nil
		end
		if endlessRedOrb then
			endlessRedOrb.Destroy()
			endlessRedOrb = nil
		end
		if endlessDistortOrb and endlessDistortOrb.Parent then
			endlessDistortOrb:Destroy()
		end
		endlessDistortOrb = nil
		for _, bm in ipairs(endlessConvBeams) do
			bm:Destroy()
		end
		table.clear(endlessConvBeams)
		if endlessPurpleModel then
			endlessPurpleModel.Destroy()
			endlessPurpleModel = nil
		end
		for _, bm in ipairs(endlessDownBeams) do
			bm:Destroy()
		end
		table.clear(endlessDownBeams)
		for _, tb in ipairs(endlessTrenchBeams) do
			tb.Handle:Destroy()
		end
		table.clear(endlessTrenchBeams)
	end

	conn = RunService.RenderStepped:Connect(function()
		local nowClk = os.clock()
		local elapsed = nowClk - startClk
		local dt = math.clamp(nowClk - lastFrameClk, 1 / 240, 0.05)
		lastFrameClk = nowClk

		if elapsed >= maxVfxLifetime or not effectFolder.Parent then
			if conn then
				conn:Disconnect()
			end
			if blueOrb then
				blueOrb:Destroy()
			end
			if redOrb then
				redOrb:Destroy()
			end
			if singularityOrb then
				singularityOrb:Destroy()
			end
			if purpleOrb then
				purpleOrb:Destroy()
			end
			cleanupEndlessExtras()
			destroyPlasmaBridges()
			destroyWakeBeams()
			cleanupCharacterAttachments()
			if effectFolder.Parent then
				effectFolder:Destroy()
			end
			return
		end

		local curPos, curFwd, _ = sampleOrigin()
		local curFlatFwd = Vector3.new(curFwd.X, 0, curFwd.Z)
		if curFlatFwd.Magnitude < 0.01 then
			curFlatFwd = flatFwd
		else
			curFlatFwd = curFlatFwd.Unit
		end
		local curFlatRight = Vector3.new(-curFlatFwd.Z, 0, curFlatFwd.X)

		if bodyHighlight and bodyHighlight.Parent then
			if elapsed >= skillDur then
				cleanupCharacterAttachments()
			elseif elapsed > skillDur - 0.35 then
				local outA = subProgress(elapsed, skillDur - 0.35, skillDur)
				bodyHighlight.OutlineTransparency = 0.18 + outA * 0.82
				bodyHighlight.FillTransparency = 0.88 + outA * 0.12
			elseif isEndless then
				if elapsed < 1.25 then
					bodyHighlight.OutlineColor = Color3.fromRGB(56, 189, 248)
				elseif elapsed < 2.25 then
					bodyHighlight.OutlineColor = Color3.fromRGB(0, 102, 255)
				elseif elapsed < 4.55 then
					bodyHighlight.OutlineColor = Color3.fromRGB(168, 85, 247)
				else
					bodyHighlight.OutlineColor = Color3.fromRGB(103, 232, 249)
				end
			elseif elapsed < 1.15 then
				bodyHighlight.OutlineColor = Color3.fromRGB(56, 189, 248)
			elseif elapsed < 1.55 then
				bodyHighlight.OutlineColor = Color3.fromRGB(244, 63, 94)
			else
				bodyHighlight.OutlineColor = Color3.fromRGB(168, 85, 247)
			end
		end

		local rockBlastTime = if isEndless then 3.05 elseif isEvo then 2.35 else 2.22
		for _, rk in ipairs(rocks) do
			if rk.Part.Parent then
				if elapsed < rockBlastTime then
					local liftA = easeInOutSine(subProgress(elapsed, 0.05, 1.80))
					local curAng = rk.Angle + elapsed * rk.SpinSpeed
					local curY = initFloorY + rk.BaseYOffset + rk.TargetHeight * liftA + math.sin(elapsed * 4 + rk.Angle) * 0.14
					local rotCF = CFrame.Angles(elapsed * rk.RotVel.X, elapsed * rk.RotVel.Y, elapsed * rk.RotVel.Z)
					rk.Part.CFrame = CFrame.new(initBasePos.X + math.cos(curAng) * rk.Radius, curY, initBasePos.Z + math.sin(curAng) * rk.Radius) * rotCF
				elseif not rk.Blasted then
					rk.Blasted = true
					local outDir = Vector3.new(rk.Part.Position.X - initBasePos.X, 0.5, rk.Part.Position.Z - initBasePos.Z)
					outDir = if outDir.Magnitude > 0.1 then outDir.Unit else Vector3.new(math.cos(rk.Angle), 0.6, math.sin(rk.Angle))
					TweenService:Create(rk.Part, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = CFrame.new(rk.Part.Position + outDir * 10) * CFrame.Angles(rk.RotVel.X * 2, rk.RotVel.Y * 2, rk.RotVel.Z * 2),
						Size = Vector3.new(0.08, 0.08, 0.08),
						Transparency = 1,
					}):Play()
				end
			end
		end

		-- ====================================================================
		-- TIER 3: JJK_Gojo_Evo2 — 4-ACT UNLIMITED VOID + HOLLOW PURPLE (5.80s)
		-- ====================================================================
		if isEndless then
			local scaleUnit = math.max(0.85, ctx.RigScale)
			local currentDomeRadius = if elapsed < 0.75
				then 4
				elseif elapsed < 1.25 then 4 + (domainRadius - 4) * smootherStep(subProgress(elapsed, 0.75, 1.25))
				else domainRadius

			-- Step lingering fissure static beams inside Domain
			for i = #endlessTrenchBeams, 1, -1 do
				local tb = endlessTrenchBeams[i]
				local age = nowClk - tb.SpawnClk
				if age >= tb.LifeSec then
					tb.Handle:Destroy()
					table.remove(endlessTrenchBeams, i)
				else
					tb.Handle:SetTransparency(0.1 + 0.9 * (age / tb.LifeSec))
				end
			end

			-- Act 1 (0.75s): Expand 76-stud Inside/Outside Unlimited Void Domain
			if elapsed >= 0.75 and not didStep1 then
				didStep1 = true
				triggerCameraShake(domainCenter, 0.26, 0.30, isLocal)
				local castAnchor = makeSafePart(effectFolder, "VoidCastStarAnchor", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(domainCenter), Color3.fromRGB(125, 211, 252), Enum.Material.SmoothPlastic, 1)
				emitOneShotTextureBurst(
					castAnchor,
					"VoidCastImpactStar",
					VFXAssets.Textures.Ptc_ImpactStar4,
					ColorSequence.new(Color3.fromRGB(186, 230, 253), Color3.fromRGB(125, 211, 252)),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 6),
						NumberSequenceKeypoint.new(0.4, 34),
						NumberSequenceKeypoint.new(1, 0),
					}),
					NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 1) }),
					NumberRange.new(0.22, 0.32),
					0.65,
					2
				)
				task.delay(0.38, function()
					if castAnchor.Parent then
						castAnchor:Destroy()
					end
				end)
			end

			if elapsed >= 0.75 and not didSpawnBlue then
				didSpawnBlue = true
				-- 1) Exterior Solid Pitch-Black Dome (visible ONLY when viewer camera is OUTSIDE radius)
				local extShell = makeSafePart(
					effectFolder,
					"DomainExteriorBlackShell",
					Enum.PartType.Ball,
					Vector3.new(8, 8, 8),
					CFrame.new(domainPos),
					Color3.fromRGB(4, 4, 10),
					Enum.Material.SmoothPlastic,
					0
				)
				extShell.Reflectance = 0.14
				local extHL = Instance.new("Highlight")
				extHL.Name = "DomainExteriorDarkAura"
				extHL.DepthMode = Enum.HighlightDepthMode.Occluded
				extHL.FillColor = Color3.fromRGB(16, 14, 42)
				extHL.FillTransparency = 0.92
				extHL.OutlineColor = Color3.fromRGB(49, 46, 129)
				extHL.OutlineTransparency = 0.25
				extHL.Adornee = extShell
				extHL.Parent = extShell
				domainExteriorShell = extShell
				domainExteriorHL = extHL

				TweenService:Create(extShell, TweenInfo.new(0.50, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = Vector3.new(76, 76, 76),
				}):Play()

				-- 2) Interior Unlimited Void Folder (visible ONLY when viewer camera is INSIDE radius)
				local dg = Instance.new("Folder")
				dg.Name = "DomainInteriorGroup"
				dg.Parent = effectFolder
				domainGroup = dg

				domainDescConn = dg.DescendantAdded:Connect(function(desc: Instance)
					if not didDetonate and domainLastInside ~= nil then
						maskDomainDescendant(desc, domainLastInside == true)
					end
				end)

				local bModel = Instance.new("Model")
				bModel.Name = "DomainInteriorCosmosModel"
				bModel.Parent = dg
				-- Pre-baked Canon_VoidCosmos TextureID from Edit Mode (zero runtime TextureID write!)
				local invCosmos = createVFXMesh(
					bModel,
					"Mesh_DomainSphere_Inverted",
					Vector3.new(7.5, 7.5, 7.5),
					CFrame.new(domainPos),
					Color3.fromRGB(175, 185, 215),
					Enum.Material.SmoothPlastic,
					0
				)
				local interiorSky: BasePart
				if invCosmos then
					invCosmos.Name = "DomainCosmosSphere75"
					invCosmos.DoubleSided = false
					local domLight = Instance.new("PointLight")
					domLight.Name = "DomainInteriorCosmosLight"
					domLight.Color = Color3.fromRGB(190, 220, 255)
					domLight.Brightness = 0.35
					domLight.Range = 75
					domLight.Shadows = false
					domLight.Parent = invCosmos
					interiorSky = invCosmos
				else
					interiorSky = makeSafePart(
						bModel,
						"DomainInteriorFallback",
						Enum.PartType.Ball,
						Vector3.new(7.5, 7.5, 7.5),
						CFrame.new(domainPos),
						Color3.fromRGB(8, 12, 32),
						Enum.Material.SmoothPlastic,
						0.12
					)
				end
				local innerVeil = makeSafePart(
					bModel,
					"DomainCosmicVeil",
					Enum.PartType.Ball,
					Vector3.new(7, 7, 7),
					CFrame.new(domainPos),
					Color3.fromRGB(56, 189, 248),
					Enum.Material.ForceField,
					0.84
				)
				local bHL = Instance.new("Highlight")
				bHL.DepthMode = Enum.HighlightDepthMode.Occluded
				bHL.FillColor = Color3.fromRGB(4, 6, 18)
				bHL.FillTransparency = 0.92
				bHL.OutlineColor = Color3.fromRGB(103, 232, 249)
				bHL.OutlineTransparency = 0.28
				bHL.Parent = bModel
				barrierOuterSphere = interiorSky
				barrierInnerVeil = innerVeil
				barrierHL = bHL

				TweenService:Create(interiorSky, TweenInfo.new(0.50, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = Vector3.new(75, 75, 75),
				}):Play()
				TweenService:Create(innerVeil, TweenInfo.new(0.50, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = Vector3.new(74, 74, 74),
				}):Play()

				-- Cosmic Floor Disc + Horizon Rim
				local pDisc = makeHorizDisc(dg, "VoidPortalFloor74", 8, 0.08, Vector3.new(domainCenter.X, targetFloorY + 0.05, domainCenter.Z), Color3.fromRGB(4, 5, 16), Enum.Material.SmoothPlastic, 0.06)
				local pRim = makeHorizDisc(dg, "VoidHorizonRim75", 9, 0.05, Vector3.new(domainCenter.X, targetFloorY + 0.03, domainCenter.Z), Color3.fromRGB(56, 165, 225), Enum.Material.Neon, 0.74)
				portalDisc = pDisc
				portalRim = pRim
				TweenService:Create(pDisc, TweenInfo.new(0.50, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = Vector3.new(0.08, 74, 74),
				}):Play()
				TweenService:Create(pRim, TweenInfo.new(0.50, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = Vector3.new(0.05, 75.2, 75.2),
				}):Play()

				-- Horizontal Ptc_SparkStreak Starlight Speed-Streams
				local streaks = Instance.new("ParticleEmitter")
				streaks.Name = "UnlimitedVoidStarStreaks"
				streaks.Texture = VFXAssets.Textures.Ptc_SparkStreak
				streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
				streaks.LightEmission = 0.55
				streaks.LightInfluence = 0
				streaks.Rate = 55
				streaks.Lifetime = NumberRange.new(0.65, 1.25)
				streaks.Speed = NumberRange.new(28, 62)
				streaks.EmissionDirection = Enum.NormalId.Front
				streaks.SpreadAngle = Vector2.new(180, 12)
				streaks.Squash = NumberSequence.new(1.2, 2.2)
				streaks.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.24),
					NumberSequenceKeypoint.new(0.4, 0.42),
					NumberSequenceKeypoint.new(1, 0),
				})
				streaks.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(186, 230, 253)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(56, 189, 248)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 85, 247)),
				})
				streaks.Transparency = NumberSequence.new(0.35, 1)
				streaks.Parent = pDisc
				starStreaks = streaks

				-- 8 Sweeping Beam_VoidSmoke Galaxy Nebula Arms
				local gHub = makeSafePart(dg, "CosmicGalaxyHub", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(domainCenter.X, targetFloorY + 0.18, domainCenter.Z), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
				galaxyHub = gHub
				for i = 1, 8 do
					local ang = ((i - 1) / 8) * math.pi * 2
					local innerAtt = Instance.new("Attachment")
					innerAtt.Position = Vector3.new(math.cos(ang) * 2.2, 0, math.sin(ang) * 2.2)
					innerAtt.Parent = gHub
					local outerAtt = Instance.new("Attachment")
					outerAtt.Position = Vector3.new(math.cos(ang) * (domainRadius * 0.95), 0, math.sin(ang) * (domainRadius * 0.95))
					outerAtt.Parent = gHub

					local bm = Instance.new("Beam")
					bm.Name = "NebulaArm_" .. tostring(i)
					bm.Texture = VFXAssets.Textures.Beam_VoidSmoke
					bm.TextureMode = Enum.TextureMode.Wrap
					bm.TextureLength = 6
					bm.TextureSpeed = 0.65
					bm.Attachment0 = innerAtt
					bm.Attachment1 = outerAtt
					bm.Segments = 24
					bm.FaceCamera = false
					bm.LightEmission = 0.55
					bm.LightInfluence = 0
					bm.Width0 = 0.55
					bm.Width1 = 3.2
					bm.CurveSize0 = 6.5
					bm.CurveSize1 = -6.5
					bm.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromHex("#38BDF8")),
						ColorSequenceKeypoint.new(0.5, Color3.fromHex("#A855F7")),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 12, 32)),
					})
					bm.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.40),
						NumberSequenceKeypoint.new(0.65, 0.65),
						NumberSequenceKeypoint.new(1, 1),
					})
					bm.Parent = gHub
					table.insert(spiralBeams, { Beam = bm, OuterAtt = outerAtt, BaseAngle = ang })
				end

				-- Overhead 18-stud Event Horizon Black Hole + Canon_BlackHoleHalo Billboard & Dual Mesh_ShockRing
				local bhModel = Instance.new("Model")
				bhModel.Name = "EventHorizonBlackHole"
				bhModel.Parent = dg
				local bhCore = makeSafePart(
					bhModel,
					"BlackHoleCore18",
					Enum.PartType.Ball,
					Vector3.new(2, 2, 2),
					CFrame.new(blackHolePos),
					Color3.fromRGB(2, 2, 6),
					Enum.Material.SmoothPlastic,
					0
				)
				local bhHL = Instance.new("Highlight")
				bhHL.DepthMode = Enum.HighlightDepthMode.Occluded
				bhHL.FillColor = Color3.new(0, 0, 0)
				bhHL.FillTransparency = 0.88
				bhHL.OutlineColor = Color3.fromRGB(125, 211, 252)
				bhHL.OutlineTransparency = 0.22
				bhHL.Parent = bhModel

				local bhLight = Instance.new("PointLight")
				bhLight.Name = "BlackHoleLight"
				bhLight.Color = Color3.fromRGB(165, 220, 255)
				bhLight.Brightness = 1.1
				bhLight.Range = 45
				bhLight.Shadows = false
				bhLight.Parent = bhCore

				local haloGui = Instance.new("BillboardGui")
				haloGui.Name = "BlackHoleHaloBillboard"
				haloGui.Size = UDim2.fromScale(22, 22)
				haloGui.AlwaysOnTop = false
				haloGui.LightInfluence = 0
				haloGui.Adornee = bhCore
				haloGui.Parent = bhCore

				local haloImg = Instance.new("ImageLabel")
				haloImg.Name = "CanonBlackHoleHalo"
				haloImg.BackgroundTransparency = 1
				haloImg.Size = UDim2.fromScale(1, 1)
				haloImg.Image = VFXAssets.Textures.Canon_BlackHoleHalo
				haloImg.ImageColor3 = Color3.fromRGB(165, 215, 245)
				haloImg.ImageTransparency = 0.14
				haloImg.Parent = haloGui
				blackHoleHaloGui = haloGui
				blackHoleHaloImg = haloImg

				local accMainMesh = createVFXMesh(
					dg,
					"Mesh_ShockRing",
					Vector3.new(3, 0.25, 3),
					CFrame.new(blackHolePos),
					Color3.fromRGB(80, 170, 225),
					Enum.Material.SmoothPlastic,
					0.62
				)
				local accMain: BasePart = accMainMesh
					or makeHorizDisc(dg, "PhotonAccretionMain", 3, 0.14, blackHolePos, Color3.fromRGB(80, 170, 225), Enum.Material.SmoothPlastic, 0.62)
				local accTiltMesh = createVFXMesh(
					dg,
					"Mesh_ShockRing",
					Vector3.new(3, 0.20, 3),
					CFrame.new(blackHolePos) * radCF(22, 0, 68),
					Color3.fromRGB(135, 75, 215),
					Enum.Material.SmoothPlastic,
					0.62
				)
				local accTilt: BasePart = accTiltMesh
					or makeSafePart(
						dg,
						"PhotonAccretionTilt",
						Enum.PartType.Cylinder,
						Vector3.new(0.10, 3, 3),
						CFrame.new(blackHolePos) * radCF(22, 0, 68),
						Color3.fromRGB(135, 75, 215),
						Enum.Material.SmoothPlastic,
						0.62
					)
				blackHoleCore = bhCore
				blackHoleHL = bhHL
				blackHoleLight = bhLight
				accretionDiscMain = accMain
				accretionDiscTilt = accTilt

				TweenService:Create(bhCore, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Size = Vector3.new(18, 18, 18),
				}):Play()
				TweenService:Create(accMain, TweenInfo.new(0.48, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = if accMainMesh then Vector3.new(31, 0.26, 31) else Vector3.new(0.14, 31, 31),
				}):Play()
				TweenService:Create(accTilt, TweenInfo.new(0.48, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = if accTiltMesh then Vector3.new(25, 0.20, 25) else Vector3.new(0.10, 25, 25),
				}):Play()

				-- Sensory-Overload Pillars locking enemies inside the Domain
				if ctx.EnemyPositions then
					for eIdx, ePos in ipairs(ctx.EnemyPositions) do
						if eIdx > 12 then
							break
						end
						local eBeam = makeSafePart(
							dg,
							"SensoryOverloadPillar_" .. tostring(eIdx),
							Enum.PartType.Cylinder,
							Vector3.new(0.8, 3.0, 3.0),
							CFrame.new(ePos.X, targetFloorY + 0.4, ePos.Z) * HORIZ_CYL_ROT,
							Color3.fromRGB(56, 165, 225),
							Enum.Material.Neon,
							0.58
						)
						TweenService:Create(eBeam, TweenInfo.new(0.42, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
							Size = Vector3.new(22, 2.8, 2.8),
							CFrame = CFrame.new(ePos.X, targetFloorY + 11, ePos.Z) * HORIZ_CYL_ROT,
						}):Play()
						table.insert(sensoryPillars, eBeam)
					end
				end

				local initCam = Workspace.CurrentCamera
				VFXToolkit.SpawnSakugaCard3D(
					dg,
					CFrame.new(domainCenter.X, targetFloorY + 11 * scaleUnit, domainCenter.Z),
					VFXAssets.Textures.Detail_GojoEvo2_InfiniteInfoStreams,
					34 * scaleUnit,
					22 * scaleUnit,
					{
						Name = "GojoEvo2InfiniteInfoStreamsCard",
						Color = Color3.fromRGB(125, 211, 252),
						DeepRimColor = Color3.fromRGB(168, 85, 247),
						CrossPlanes = true,
						Brightness = 4.0,
						StartScale = 0.75,
						EndScale = 1.15,
						SpinDegPerSec = 24,
						LifeSec = 3.85,
						StartTransparency = 0.08,
					}
				)
				VFXToolkit.SpawnSakugaCard3D(
					dg,
					CFrame.new(domainCenter.X, targetFloorY + 9 * scaleUnit, domainCenter.Z),
					VFXAssets.Textures.Detail_GojoEvo2_StunLightCage,
					22 * scaleUnit,
					18 * scaleUnit,
					{
						Name = "GojoEvo2StunLightCageCard",
						Color = Color3.fromRGB(186, 230, 253),
						DeepRimColor = Color3.fromRGB(56, 189, 248),
						CrossPlanes = true,
						Brightness = 4.0,
						StartScale = 0.80,
						EndScale = 1.12,
						SpinDegPerSec = -22,
						LifeSec = 3.85,
						StartTransparency = 0.10,
					}
				)
				local initInside = if initCam then (initCam.CFrame.Position - domainPos).Magnitude <= currentDomeRadius else false
				applyPerClientDomainVisibility(initInside)
			end

			-- Evaluate TRUE Inside vs Outside Domain Visibility EVERY RenderStepped Frame prior to Act 4 shatter
			local cam = Workspace.CurrentCamera
			local isCamInside = if cam then (cam.CFrame.Position - domainPos).Magnitude <= currentDomeRadius else false
			if domainGroup and domainGroup.Parent and not didDetonate then
				applyPerClientDomainVisibility(isCamInside)
				local domElapsed = elapsed - 0.75
				if galaxyHub then
					galaxyHub.CFrame = CFrame.new(domainCenter.X, targetFloorY + 0.18, domainCenter.Z) * CFrame.Angles(0, domElapsed * 0.85, 0)
				end
				if blackHoleHaloImg and blackHoleHaloImg.Parent then
					blackHoleHaloImg.Rotation = (domElapsed * 70) % 360
				end
				if accretionDiscMain then
					if accretionDiscMain:IsA("MeshPart") then
						accretionDiscMain.CFrame = CFrame.new(blackHolePos) * CFrame.Angles(0, domElapsed * 2.2, 0)
					else
						accretionDiscMain.CFrame = CFrame.new(blackHolePos) * CFrame.Angles(0, domElapsed * 2.2, 0) * HORIZ_CYL_ROT
					end
				end
				if accretionDiscTilt then
					accretionDiscTilt.CFrame = CFrame.new(blackHolePos) * CFrame.Angles(0, -domElapsed * 2.8, 0) * radCF(22, 0, 68)
				end
			end

			-- Act 2 & Act 3a (1.25s -> 3.05s): Summon Blue & Red inside Unlimited Void -> Chest Fusion
			if elapsed >= 1.25 and elapsed < 3.05 and domainGroup and domainGroup.Parent then
				local fallbackL = curPos - curFlatRight * (2.6 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)
				local fallbackR = curPos + curFlatRight * (2.6 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)
				local handL = getModelPartPosition(ctx.UnitModel, "LeftHand", fallbackL)
				local handR = getModelPartPosition(ctx.UnitModel, "RightHand", fallbackR)
				local convA = if elapsed >= 2.25 then easeInOutSine(subProgress(elapsed, 2.25, 3.03)) else 0
				local palmHover = Vector3.new(0, 0.85 * scaleUnit * (1 - convA), 0)
				local chestCenter = curPos + endlessLaunchDir * (2.6 * scaleUnit) + Vector3.new(0, 0.85 * scaleUnit, 0)

				local bluePos = (handL + palmHover + curFlatRight * (0.45 * convA * scaleUnit)):Lerp(chestCenter, convA ^ 1.35)
				local redPos = (handR + palmHover - curFlatRight * (0.45 * convA * scaleUnit)):Lerp(chestCenter, convA ^ 1.35)

				if elapsed >= 1.28 then
					if not endlessBlueOrb then
						endlessBlueOrb = createBasePolarityOrb(domainGroup, false, scaleUnit)
					end
					if endlessBlueOrb then
						local bScale = if elapsed < 2.25 then math.max(0.14, easeOutBack(subProgress(elapsed, 1.28, 1.72))) else 1.0 + 0.25 * convA
						endlessBlueOrb.SetCFrame(CFrame.new(bluePos), bScale)
						if elapsed >= endlessNextBlueRing then
							endlessNextBlueRing = elapsed + 0.16
							endlessBlueOrb.SpawnPulseRing(bluePos, curPos - bluePos)
						end
					end
				end

				if elapsed >= 1.45 then
					if not endlessRedOrb then
						endlessRedOrb = createBasePolarityOrb(domainGroup, true, scaleUnit)
					end
					if endlessRedOrb then
						local rScale = if elapsed < 2.25 then math.max(0.14, easeOutBack(subProgress(elapsed, 1.45, 1.88))) else 1.0 + 0.25 * convA
						endlessRedOrb.SetCFrame(CFrame.new(redPos), rScale)
						if elapsed >= endlessNextRedRing then
							endlessNextRedRing = elapsed + 0.16
							endlessRedOrb.SpawnPulseRing(redPos, redPos - curPos)
						end
					end
				end

				if elapsed >= 2.25 then
					local midPos = (bluePos + redPos) * 0.5
					if not endlessDistortOrb then
						local ds = makeSafePart(domainGroup, "VoidSpatialDistortionOrb", Enum.PartType.Ball, Vector3.new(1.8, 1.8, 1.8), CFrame.new(midPos), Color3.fromRGB(168, 85, 247), Enum.Material.Glass, 0.85)
						ds.Reflectance = 0.5
						emitOneShotTextureBurst(
							ds,
							"VoidMergeSpaceShatter",
							VFXAssets.Textures.FX_SpaceShatter,
							ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(168, 85, 247)),
							NumberSequence.new({
								NumberSequenceKeypoint.new(0, 1.6 * scaleUnit),
								NumberSequenceKeypoint.new(0.55, 6.6 * scaleUnit),
								NumberSequenceKeypoint.new(1, 9.2 * scaleUnit),
							}),
							NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) }),
							NumberRange.new(0.55, 0.72),
							0.95,
							2
						)
						endlessDistortOrb = ds
						for b = 1, 4 do
							local isBlk = (b % 2 == 0)
							local seq = if isBlk then ColorSequence.new(Color3.new(1, 1, 1)) else ColorSequence.new(Color3.fromRGB(107, 33, 168), Color3.new(1, 1, 1))
							local tex = if isBlk then VFXAssets.Textures.Beam_BlackLightningCore else VFXAssets.Textures.Beam_LightningJagged
							local le = if isBlk then 0 else 1
							table.insert(endlessConvBeams, createChainedLightningBeam(domainGroup, "VoidStage2Arc_" .. tostring(b), 5, seq, 0.52, 0.36, tex, le))
						end
					end
					if endlessDistortOrb and endlessDistortOrb.Parent then
						local fuseA = subProgress(elapsed, 2.25, 3.05)
						local dia = (1.8 + 3.0 * fuseA + math.sin(elapsed * 32) * 0.35) * scaleUnit
						endlessDistortOrb.Size = Vector3.new(dia, dia, dia)
						endlessDistortOrb.CFrame = CFrame.new(midPos)
					end
					if elapsed >= endlessNextBeamJitter then
						endlessNextBeamJitter = elapsed + 0.036
						for idx, bm in ipairs(endlessConvBeams) do
							local jit = 0.55 + (idx % 2) * 0.35
							bm:Update(bluePos, redPos, jit * scaleUnit, 0.52 * scaleUnit, 0.34 * scaleUnit)
						end
					end
				end
			end

			-- Act 3b & 3c (3.05s -> 4.40s): 14-stud Horizontal Hollow Purple Inside Unlimited Void
			if elapsed >= 3.05 and elapsed < 4.55 and domainGroup and domainGroup.Parent then
				if not endlessDidMergeFlash then
					endlessDidMergeFlash = true
					triggerCameraShake(curPos, 0.26, 0.25, isLocal and isCamInside)
				end

				if not endlessDidPurpleSpawn then
					endlessDidPurpleSpawn = true
					if endlessBlueOrb then
						endlessBlueOrb.Destroy()
						endlessBlueOrb = nil
					end
					if endlessRedOrb then
						endlessRedOrb.Destroy()
						endlessRedOrb = nil
					end
					if endlessDistortOrb and endlessDistortOrb.Parent then
						endlessDistortOrb:Destroy()
					end
					endlessDistortOrb = nil
					for _, bm in ipairs(endlessConvBeams) do
						bm:Destroy()
					end
					table.clear(endlessConvBeams)

					local curTargetDelta = Vector3.new(targetCenter.X - curPos.X, 0, targetCenter.Z - curPos.Z)
					endlessLaunchDir = if curTargetDelta.Magnitude < 1.0 then curFlatFwd else curTargetDelta.Unit
					endlessLaunchRight = Vector3.new(-endlessLaunchDir.Z, 0, endlessLaunchDir.X)
					local spawnY = curPos.Y + 1.45 * scaleUnit
					endlessSpawnPos = Vector3.new(curPos.X, spawnY, curPos.Z) + endlessLaunchDir * (4.4 * scaleUnit)
					local horizDist = Vector3.new(targetCenter.X - endlessSpawnPos.X, 0, targetCenter.Z - endlessSpawnPos.Z).Magnitude
					endlessEndTarget = Vector3.new(endlessSpawnPos.X, spawnY, endlessSpawnPos.Z)
						+ endlessLaunchDir * math.max(30, horizDist + 8)

					local starAnchor = makeSafePart(domainGroup, "VoidPurpleSpawnStar", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(endlessSpawnPos), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
					emitOneShotTextureBurst(
						starAnchor,
						"VoidPurpleSpawnImpactStar",
						VFXAssets.Textures.Ptc_ImpactStar4,
						ColorSequence.new(Color3.fromRGB(224, 196, 255), Color3.fromRGB(192, 132, 252)),
						NumberSequence.new({
							NumberSequenceKeypoint.new(0, 4),
							NumberSequenceKeypoint.new(0.3, 18),
							NumberSequenceKeypoint.new(1, 0),
						}),
						NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
						NumberRange.new(0.24, 0.34),
						0.62,
						2
					)
					task.delay(0.38, function()
						if starAnchor.Parent then
							starAnchor:Destroy()
						end
					end)

					-- 14-stud 3-layer Mesh_SwirlSphere Hollow Purple (14 / 12.5 = 1.12)
					endlessPurpleModel = createBaseThreeLayerPurple(domainGroup, scaleUnit * 1.12)
					local groundSeq = ColorSequence.new(Color3.fromRGB(192, 132, 252), Color3.fromRGB(224, 196, 255))
					for i = 1, 3 do
						table.insert(endlessDownBeams, createChainedLightningBeam(domainGroup, "VoidPurpleGroundBolt_" .. tostring(i), 5, groundSeq, 0.38, 0.18))
					end
				end

				if elapsed < 3.40 then
					local formA = easeOutBack(subProgress(elapsed, 3.05, 3.34))
					local spawnY = curPos.Y + 1.45 * scaleUnit
					endlessSpawnPos = Vector3.new(curPos.X, spawnY, curPos.Z) + endlessLaunchDir * (4.4 * scaleUnit)
					local horizDist = Vector3.new(targetCenter.X - endlessSpawnPos.X, 0, targetCenter.Z - endlessSpawnPos.Z).Magnitude
					endlessEndTarget = Vector3.new(endlessSpawnPos.X, spawnY, endlessSpawnPos.Z)
						+ endlessLaunchDir * math.max(30, horizDist + 8)
					local curCF = CFrame.lookAt(endlessSpawnPos, endlessSpawnPos + endlessLaunchDir)
					if endlessPurpleModel then
						endlessPurpleModel.Update(curCF, dt, 0.35 + 0.65 * formA, false)
					end
					if elapsed >= endlessNextBeamJitter then
						endlessNextBeamJitter = elapsed + 0.04
						local gY = resolveGroundY(endlessSpawnPos)
						for _, bm in ipairs(endlessDownBeams) do
							local ang = math.random() * math.pi * 2
							local rad = (1.8 + math.random() * 4.2) * scaleUnit
							local gPt = Vector3.new(endlessSpawnPos.X + math.cos(ang) * rad, gY + 0.1, endlessSpawnPos.Z + math.sin(ang) * rad)
							bm:Update(endlessSpawnPos - Vector3.new(0, 4.4 * scaleUnit, 0), gPt, 1.4 * scaleUnit, 0.38, 0.18)
						end
					end
				elseif not endlessDidPurpleDetonate and elapsed < 4.40 then
					if not endlessDidPurpleLaunch then
						endlessDidPurpleLaunch = true
						triggerCameraShake(endlessSpawnPos, 0.26, 0.30, isLocal and isCamInside)
					end
					local flyA = clamp01(subProgress(elapsed, 3.40, 4.40))
					local horizTravel = (endlessEndTarget - endlessSpawnPos) * flyA
					local curBallPos = Vector3.new(endlessSpawnPos.X + horizTravel.X, endlessSpawnPos.Y, endlessSpawnPos.Z + horizTravel.Z)
					local travelCF = CFrame.lookAt(curBallPos, curBallPos + endlessLaunchDir)
					if endlessPurpleModel then
						endlessPurpleModel.Update(travelCF, dt, 1.0 + 0.05 * math.sin(elapsed * 26), true)
						if elapsed >= endlessNextNoseCone then
							endlessNextNoseCone = elapsed + 0.065
							endlessPurpleModel.SpawnNoseConicalShock(travelCF)
						end
					end
					if elapsed >= endlessNextBeamJitter then
						endlessNextBeamJitter = elapsed + 0.04
						local gY = resolveGroundY(curBallPos)
						for _, bm in ipairs(endlessDownBeams) do
							local ang = math.random() * math.pi * 2
							local rad = (2.0 + math.random() * 5.0) * scaleUnit
							local gPt = Vector3.new(curBallPos.X + math.cos(ang) * rad, gY + 0.1, curBallPos.Z + math.sin(ang) * rad)
							bm:Update(curBallPos - Vector3.new(0, 4.8 * scaleUnit, 0), gPt, 1.6 * scaleUnit, 0.42, 0.18)
						end
					end
					local canTrench = if not endlessLastTrenchPos
						then true
						else Vector3.new(curBallPos.X - endlessLastTrenchPos.X, 0, curBallPos.Z - endlessLastTrenchPos.Z).Magnitude >= 7.5
					if canTrench then
						endlessLastTrenchPos = Vector3.new(curBallPos.X, 0, curBallPos.Z)
						local gY = resolveGroundY(curBallPos)
						spawnFissureTrenchSlice(
							domainGroup,
							endlessTrenchBeams,
							Vector3.new(curBallPos.X, gY, curBallPos.Z),
							endlessLaunchRight,
							1.22 * scaleUnit,
							1.6,
							true
						)
					end
				elseif not endlessDidPurpleDetonate then
					endlessDidPurpleDetonate = true
					triggerCameraShake(endlessEndTarget, 0.30, 0.35, isLocal and isCamInside)
					if endlessPurpleModel then
						endlessPurpleModel.Destroy()
						endlessPurpleModel = nil
					end
					for _, bm in ipairs(endlessDownBeams) do
						bm:Destroy()
					end
					table.clear(endlessDownBeams)
					spawnBaseDetonationBurst(domainGroup, endlessTrenchBeams, endlessEndTarget, resolveGroundY(endlessEndTarget), endlessLaunchDir)
				end
			end

			-- Act 4 (4.45s -> 4.55s): Event Horizon Implosion -> Barrier Fractures & Shatters Outward
			if elapsed >= 4.45 and not didClash then
				didClash = true
				if starStreaks then
					starStreaks.Enabled = false
				end
				if blackHoleCore and blackHoleCore.Parent then
					TweenService:Create(blackHoleCore, TweenInfo.new(0.12, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), {
						Size = Vector3.new(0.8, 0.8, 0.8),
					}):Play()
				end
				if blackHoleHaloGui and blackHoleHaloGui.Parent then
					TweenService:Create(blackHoleHaloGui, TweenInfo.new(0.12, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), {
						Size = UDim2.fromScale(2, 2),
					}):Play()
				end
				if blackHoleHaloImg and blackHoleHaloImg.Parent then
					TweenService:Create(blackHoleHaloImg, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						ImageTransparency = 1,
					}):Play()
				end
				if accretionDiscMain and accretionDiscMain.Parent then
					TweenService:Create(accretionDiscMain, TweenInfo.new(0.12, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), {
						Size = Vector3.new(1.0, 0.06, 1.0),
					}):Play()
				end
				if accretionDiscTilt and accretionDiscTilt.Parent then
					TweenService:Create(accretionDiscTilt, TweenInfo.new(0.12, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), {
						Size = Vector3.new(1.0, 0.06, 1.0),
					}):Play()
				end
			end

			if elapsed >= 4.55 and not didDetonate then
				didDetonate = true
				-- Ensure visibility & dissolve both Exterior Black Shell and Interior Cosmos seamlessly
				applyPerClientDomainVisibility(true)

				if blackHoleHaloGui and blackHoleHaloGui.Parent then
					blackHoleHaloGui:Destroy()
				end
				blackHoleHaloGui = nil
				blackHoleHaloImg = nil
				if blackHoleCore and blackHoleCore.Parent then
					blackHoleCore:Destroy()
				end
				if accretionDiscMain and accretionDiscMain.Parent then
					accretionDiscMain:Destroy()
				end
				if accretionDiscTilt and accretionDiscTilt.Parent then
					accretionDiscTilt:Destroy()
				end
				if blackHoleHL and blackHoleHL.Parent then
					blackHoleHL:Destroy()
				end
				if blackHoleLight and blackHoleLight.Parent then
					blackHoleLight:Destroy()
				end

				triggerCameraShake(domainCenter, 0.30, 0.35, isLocal)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(domainPos),
					VFXAssets.Textures.Detail_GojoEvo2_VoidBarrierCrack,
					38 * scaleUnit,
					38 * scaleUnit,
					{
						Name = "GojoEvo2VoidBarrierCrackCard",
						Color = Color3.fromRGB(186, 230, 253),
						DeepRimColor = Color3.fromRGB(168, 85, 247),
						CrossPlanes = true,
						Brightness = 4.4,
						StartScale = 0.65,
						EndScale = 1.42,
						SpinDegPerSec = 36,
						LifeSec = 1.15,
						StartTransparency = 0.04,
					}
				)
				local shatterCenter = makeSafePart(effectFolder, "DomainShatterBurstAnchor", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(domainPos), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
				emitOneShotTextureBurst(
					shatterCenter,
					"DomainBarrierShatter",
					VFXAssets.Textures.FX_SpaceShatter,
					ColorSequence.new(Color3.fromRGB(186, 230, 253), Color3.fromRGB(103, 232, 249)),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 18),
						NumberSequenceKeypoint.new(0.45, 58),
						NumberSequenceKeypoint.new(1, 78),
					}),
					NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.04), NumberSequenceKeypoint.new(1, 1) }),
					NumberRange.new(0.55, 0.72),
					0.65,
					2
				)
				emitOneShotTextureBurst(
					shatterCenter,
					"DomainShatterImpactStar",
					VFXAssets.Textures.Ptc_ImpactStar4,
					ColorSequence.new(Color3.fromRGB(186, 230, 253), Color3.fromRGB(125, 211, 252)),
					NumberSequence.new({
						NumberSequenceKeypoint.new(0, 14),
						NumberSequenceKeypoint.new(0.35, 52),
						NumberSequenceKeypoint.new(1, 0),
					}),
					NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
					NumberRange.new(0.32, 0.45),
					0.65,
					2
				)
				task.delay(0.85, function()
					if shatterCenter.Parent then
						shatterCenter:Destroy()
					end
				end)

				if domainExteriorShell and domainExteriorShell.Parent then
					domainExteriorShell.LocalTransparencyModifier = 0
					TweenService:Create(domainExteriorShell, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
				if domainExteriorHL and domainExteriorHL.Parent then
					domainExteriorHL:Destroy()
				end
				domainExteriorHL = nil

				if barrierOuterSphere then
					local domLight = barrierOuterSphere:FindFirstChild("DomainInteriorCosmosLight")
					if domLight and domLight:IsA("PointLight") then
						TweenService:Create(domLight, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Brightness = 0,
						}):Play()
					end
					TweenService:Create(barrierOuterSphere, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
				if barrierInnerVeil then
					TweenService:Create(barrierInnerVeil, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
				if barrierHL then
					TweenService:Create(barrierHL, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						FillTransparency = 1,
						OutlineTransparency = 1,
					}):Play()
				end
				if portalDisc then
					TweenService:Create(portalDisc, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
				if portalRim then
					TweenService:Create(portalRim, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
				for _, sb in ipairs(spiralBeams) do
					sb.Beam.Enabled = false
				end
				for _, pil in ipairs(sensoryPillars) do
					if pil.Parent then
						TweenService:Create(pil, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Transparency = 1,
						}):Play()
					end
				end

				-- 32 Glowing Dark-Indigo & Cyan Void Glass Shards shattering outward (4.55s -> 5.40s)
				for sIdx = 1, 32 do
					local phi = ((sIdx - 1) / 32) * math.pi * 2
					local elev = ((sIdx % 5) - 2) * 0.28
					local dir = Vector3.new(math.cos(phi) * math.cos(elev), math.sin(elev), math.sin(phi) * math.cos(elev)).Unit
					local shardPos = domainPos + dir * (domainRadius * 0.92)
					local glassShard = makeSafeWedge(
						effectFolder,
						"VoidGlassShard_" .. tostring(sIdx),
						Vector3.new(0.28, 3.6 + (sIdx % 3) * 1.2, 4.8 + (sIdx % 2) * 1.5),
						CFrame.lookAt(shardPos, shardPos + dir) * CFrame.Angles(math.random(), math.random(), math.random()),
						if sIdx % 2 == 0 then Color3.fromRGB(103, 232, 249) else Color3.fromRGB(30, 27, 75),
						Enum.Material.Glass,
						0.12
					)
					TweenService:Create(glassShard, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = CFrame.new(shardPos + dir * 22 + Vector3.new(0, -4, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
						Size = Vector3.new(0.06, 0.7, 0.9),
						Transparency = 1,
					}):Play()
					task.delay(0.88, function()
						if glassShard.Parent then
							glassShard:Destroy()
						end
					end)
				end
			end
			return
		end

		-- ====================================================================
		-- TIER 2: JJK_Gojo_Evo — SKY ASCENT + 18-STUD DOWNWARD HOLLOW PURPLE (3.80s)
		-- ====================================================================
		if isEvo then
			local scaleUnit = math.max(0.85, ctx.RigScale)
			if elapsed >= 0.22 and not didStep1 then
				didStep1 = true
				local kickPos = Vector3.new(curPos.X, initFloorY + 0.18, curPos.Z)
				local kickRing = createVFXMesh(
					effectFolder,
					"Mesh_ShockRing",
					Vector3.new(3.2, 0.24, 3.2),
					CFrame.new(kickPos),
					Color3.fromRGB(125, 211, 252),
					Enum.Material.Neon,
					0.10
				)
				local kickTarget: BasePart = kickRing
					or makeHorizDisc(effectFolder, "SkyKickSonicDisc", 3.0, 0.14, kickPos, Color3.fromRGB(125, 211, 252), Enum.Material.Neon, 0.10)
				TweenService:Create(kickTarget, TweenInfo.new(0.40, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Size = if kickRing then Vector3.new(17, 0.05, 17) else Vector3.new(0.05, 16, 16),
					Transparency = 1,
				}):Play()

				local liftCone = createVFXMesh(
					effectFolder,
					"Mesh_WindCone",
					Vector3.new(4.2, 4.2, 4.8),
					CFrame.lookAt(kickPos + Vector3.new(0, 1.4, 0), kickPos + Vector3.new(0, 8, 0), if flatFwd.Magnitude > 0.01 then flatFwd else Vector3.zAxis),
					Color3.fromRGB(186, 230, 253),
					Enum.Material.Neon,
					0.24
				)
				if liftCone then
					TweenService:Create(liftCone, TweenInfo.new(0.42, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
						CFrame = liftCone.CFrame * CFrame.new(0, 0, -4.2),
						Size = Vector3.new(10, 10, 8),
						Transparency = 1,
					}):Play()
				end
				task.delay(0.44, function()
					if kickTarget.Parent then
						kickTarget:Destroy()
					end
					if liftCone and liftCone.Parent then
						liftCone:Destroy()
					end
				end)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(kickPos + Vector3.new(0, 10 * scaleUnit, 0)),
					VFXAssets.Textures.Detail_GojoEvo_SkyAscentWindColumn,
					14 * scaleUnit,
					22 * scaleUnit,
					{
						Name = "GojoEvoSkyAscentWindCard",
						Color = Color3.fromRGB(186, 230, 253),
						DeepRimColor = Color3.fromRGB(56, 189, 248),
						CrossPlanes = true,
						Brightness = 4.0,
						StartScale = 0.72,
						EndScale = 1.25,
						SpinDegPerSec = 70,
						LifeSec = 0.95,
						StartTransparency = 0.06,
					}
				)
			end

			local leftHandWorld = curPos - curFlatRight * (3.6 * scaleUnit) + curFlatFwd * (0.8 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)
			local rightHandWorld = curPos + curFlatRight * (3.6 * scaleUnit) + curFlatFwd * (0.8 * scaleUnit) + Vector3.new(0, 1.0 * scaleUnit, 0)
			local evoMergePos = curPos + curFlatFwd * (4.2 * scaleUnit) + Vector3.new(0, 2.2 * scaleUnit, 0)

			if elapsed >= 0.85 and not didSpawnBlue then
				didSpawnBlue = true
				blueOrb = createShaderOrb(effectFolder, "SkyLapseBlue", 2.1, Color3.fromRGB(186, 238, 255), Color3.fromRGB(0, 225, 255), 40, 1.2, "Suction", false)
			end
			if elapsed >= 1.25 and not didSpawnRed then
				didSpawnRed = true
				redOrb = createShaderOrb(effectFolder, "SkyReversalRed", 2.1, Color3.fromRGB(255, 195, 212), Color3.fromRGB(255, 35, 75), 40, 1.3, "Repulsion", false)
			end

			if elapsed < 2.10 then
				if blueOrb then
					local bPos: Vector3
					local bScale: number
					if elapsed < 1.65 then
						bPos = leftHandWorld
						bScale = 0.25 + 0.78 * easeOutBack(subProgress(elapsed, 0.85, 1.20))
					else
						local convA = easeInOutSine(subProgress(elapsed, 1.65, 2.10))
						local theta = convA * math.pi * 2.2
						local swirlR = (1 - convA) * 2.8
						bPos = leftHandWorld:Lerp(evoMergePos, convA) + curFlatRight * (-math.cos(theta) * swirlR * 0.5) + Vector3.new(0, math.sin(theta) * swirlR * 0.5, 0)
						bScale = 1.03 + 0.25 * convA
					end
					blueOrb:SetCFrame(CFrame.new(bPos), dt, bScale)
				end
				if redOrb then
					local rPos: Vector3
					local rScale: number
					if elapsed < 1.65 then
						rPos = rightHandWorld
						rScale = 0.25 + 0.78 * easeOutBack(subProgress(elapsed, 1.25, 1.58))
					else
						local convA = easeInOutSine(subProgress(elapsed, 1.65, 2.10))
						local theta = convA * math.pi * 2.2
						local swirlR = (1 - convA) * 2.8
						rPos = rightHandWorld:Lerp(evoMergePos, convA) + curFlatRight * (math.cos(theta) * swirlR * 0.5) + Vector3.new(0, -math.sin(theta) * swirlR * 0.5, 0)
						rScale = 1.03 + 0.25 * convA
					end
					redOrb:SetCFrame(CFrame.new(rPos), dt, rScale)
				end

				if elapsed >= 1.65 and blueOrb and redOrb then
					local posA = blueOrb.Root.Position
					local posB = redOrb.Root.Position
					if not didCreateBridges then
						didCreateBridges = true
						local pA = makeSafePart(effectFolder, "SkyBridgeA", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(posA), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
						local pB = makeSafePart(effectFolder, "SkyBridgeB", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(posB), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
						plasmaBridgeAnchorA = pA
						plasmaBridgeAnchorB = pB
						for b = 1, 2 do
							local att0 = Instance.new("Attachment")
							att0.Parent = pA
							local att1 = Instance.new("Attachment")
							att1.Parent = pB
							local bm = Instance.new("Beam")
							bm.Attachment0 = att0
							bm.Attachment1 = att1
							bm.Segments = 24
							bm.FaceCamera = true
							bm.LightEmission = 0.62
							bm.LightInfluence = 0
							bm.Width0 = 0.85
							bm.Width1 = 0.85
							bm.Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 225, 255)),
								ColorSequenceKeypoint.new(0.5, Color3.fromRGB(168, 85, 247)),
								ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 35, 75)),
							})
							bm.Transparency = NumberSequence.new(0.24)
							bm.Parent = pA
							table.insert(plasmaBridgeBeams, bm)
						end
					end
					if plasmaBridgeAnchorA and plasmaBridgeAnchorB then
						plasmaBridgeAnchorA.CFrame = CFrame.new(posA)
						plasmaBridgeAnchorB.CFrame = CFrame.new(posB)
						for idx, bm in ipairs(plasmaBridgeBeams) do
							local s = if idx == 1 then 1 else -1
							bm.CurveSize0 = s * math.sin(elapsed * 22) * 3.0
							bm.CurveSize1 = -s * math.cos(elapsed * 22) * 3.0
						end
					end
					if elapsed >= nextBridgeBoltClock then
						nextBridgeBoltClock = elapsed + 0.055
						spawnLightningBolt(effectFolder, posA, posB, 7, 1.0, 0.16, Color3.fromRGB(192, 132, 252), 0.14, math.random() < 0.4)
					end
				end
				return
			end

			if not didClash then
				didClash = true
				if blueOrb then
					blueOrb:Destroy()
					blueOrb = nil
				end
				if redOrb then
					redOrb:Destroy()
					redOrb = nil
				end
				destroyPlasmaBridges()
				mergePosWorld = evoMergePos
				-- 18.0-stud Unlimited Hollow Purple Sun (radius 9.0) charging overhead!
				singularityOrb = createShaderOrb(effectFolder, "UnlimitedHollowSun18", 9.0, Color3.fromRGB(224, 196, 255), Color3.fromRGB(217, 70, 239), 40, 1.4, "Singularity", true)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(mergePosWorld),
					VFXAssets.Textures.Detail_GojoEvo_UnlimitedPurpleSun,
					24 * scaleUnit,
					24 * scaleUnit,
					{
						Name = "GojoEvoUnlimitedPurpleSunCard",
						Color = Color3.fromRGB(224, 196, 255),
						DeepRimColor = Color3.fromRGB(217, 70, 239),
						CrossPlanes = true,
						Brightness = 4.4,
						StartScale = 0.68,
						EndScale = 1.28,
						SpinDegPerSec = 55,
						LifeSec = 0.90,
						StartTransparency = 0.04,
					}
				)
				spawnSpatialFractureCracks(effectFolder, mergePosWorld, targetCenter - mergePosWorld, 1.8, 0.36)
				triggerCameraShake(mergePosWorld, 0.24, 0.26, isLocal)
			end

			if elapsed < 2.35 then
				if singularityOrb then
					local grow = 0.68 + 0.32 * smootherStep(subProgress(elapsed, 2.10, 2.35))
					local tremble = Vector3.new((math.random() - 0.5) * 0.25, (math.random() - 0.5) * 0.25, (math.random() - 0.5) * 0.25)
					singularityOrb:SetCFrame(CFrame.new(evoMergePos + tremble), dt, grow)
				end
				return
			end

			if not didLaunch then
				didLaunch = true
				if singularityOrb then
					singularityOrb:Destroy()
					singularityOrb = nil
				end
				mergePosWorld = evoMergePos
				local aimDir = (targetCenter - mergePosWorld).Unit
				spawnSonicMachCone(effectFolder, mergePosWorld, aimDir, 1.65)
				spawnSpatialFractureCracks(effectFolder, mergePosWorld + aimDir * 2.0, aimDir, 1.6, 0.42)
				triggerCameraShake(mergePosWorld, 0.30, 0.35, isLocal)

				purpleOrb = createShaderOrb(effectFolder, "UnlimitedHollowPurple18", 9.0, Color3.fromRGB(224, 196, 255), Color3.fromRGB(192, 132, 252), 40, 1.6, "Chaotic", true)
				createHelixWake(mergePosWorld, 18.0, Color3.fromRGB(168, 85, 247), Color3.fromRGB(56, 189, 248))
			end

			local travelEnd = 2.88
			local flyAlpha = clamp01(subProgress(elapsed, 2.35, travelEnd))
			local impactTarget = Vector3.new(targetCenter.X, targetFloorY + 3.0, targetCenter.Z)
			local curBallPos = mergePosWorld:Lerp(impactTarget, flyAlpha)
			if not didDetonate and elapsed < travelEnd then
				if purpleOrb then
					local orbLookGoal = impactTarget + Vector3.new(0, -1, 0)
					local orbSafeTarget = if (orbLookGoal - curBallPos).Magnitude > 0.01 then orbLookGoal else (curBallPos - Vector3.yAxis)
					local orbSafeUp = if flatFwd.Magnitude > 0.01 then flatFwd else Vector3.zAxis
					purpleOrb:SetCFrame(CFrame.lookAt(curBallPos, orbSafeTarget, orbSafeUp), dt, 1.0)
				end
				if wakeOriginAnchor and wakeEndAnchor then
					wakeEndAnchor.CFrame = CFrame.new(curBallPos)
					for idx, wb in ipairs(wakeBeams) do
						local sign = if idx == 1 then 1 else -1
						wb.CurveSize0 = sign * math.sin(elapsed * 20) * 5.2
						wb.CurveSize1 = -sign * math.cos(elapsed * 20) * 5.2
					end
				end
				if elapsed >= nextPurpleBoltClock then
					nextPurpleBoltClock = elapsed + 0.04
					local offA = Vector3.new((math.random() - 0.5) * 9, (math.random() - 0.5) * 9, (math.random() - 0.5) * 9)
					local offB = Vector3.new((math.random() - 0.5) * 12, (math.random() - 0.5) * 12, (math.random() - 0.5) * 12)
					spawnLightningBolt(effectFolder, curBallPos + offA, curBallPos + offB, 5, 0.9, 0.18, if math.random() < 0.45 then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(217, 70, 239), 0.15, math.random() < 0.35)
				end
			elseif not didDetonate then
				didDetonate = true
				if purpleOrb then
					purpleOrb:Destroy()
					purpleOrb = nil
				end
				destroyWakeBeams()
				VFXToolkit.SpawnDecalPlate(
					effectFolder,
					"GojoEvoSkyDropImpactCrownPlate",
					VFXAssets.Textures.Detail_GojoEvo_SkyDropImpactCrown,
					Vector3.new(impactTarget.X, targetFloorY + 0.08, impactTarget.Z),
					44 * scaleUnit,
					Color3.fromRGB(192, 132, 252),
					0.04,
					1.55,
					0
				)
				VFXToolkit.SpawnSakugaCard3D(
					effectFolder,
					CFrame.new(impactTarget.X, targetFloorY + 13 * scaleUnit, impactTarget.Z),
					VFXAssets.Textures.Detail_GojoEvo_SkyDropImpactCrown,
					32 * scaleUnit,
					24 * scaleUnit,
					{
						Name = "GojoEvoSkyDropCrownCard",
						Color = Color3.fromRGB(192, 132, 252),
						DeepRimColor = Color3.fromRGB(56, 189, 248),
						CrossPlanes = true,
						Brightness = 4.2,
						StartScale = 0.72,
						EndScale = 1.32,
						SpinDegPerSec = 36,
						LifeSec = 1.15,
						StartTransparency = 0.04,
					}
				)
				spawnCataclysmicDetonation(
					effectFolder,
					impactTarget,
					targetFloorY,
					56,
					58,
					Color3.fromRGB(168, 85, 247),
					Color3.fromRGB(56, 189, 248),
					true,
					isLocal
				)
				for k = 1, 8 do
					local ang = ((k - 1) / 8) * math.pi * 2
					local rPos = Vector3.new(impactTarget.X + math.cos(ang) * 10, targetFloorY, impactTarget.Z + math.sin(ang) * 10)
					spawnScorchAndTumblingSlabs(effectFolder, rPos, Vector3.new(-math.sin(ang), 0, math.cos(ang)), 1.6)
				end
			end
			return
		end

		-- ====================================================================
		-- TIER 1: JJK_Gojo Base — COLOSSAL 13-STUD HOLLOW PURPLE (3.60s)
		-- ====================================================================
		local scaleUnit = math.max(0.85, ctx.RigScale)
		local leftHandWorld = curPos - curFlatRight * (3.4 * scaleUnit) + curFlatFwd * (0.7 * scaleUnit) + Vector3.new(0, 0.85 * scaleUnit, 0)
		local rightHandWorld = curPos + curFlatRight * (3.4 * scaleUnit) + curFlatFwd * (0.7 * scaleUnit) + Vector3.new(0, 0.85 * scaleUnit, 0)
		local targetMerge = curPos + curFlatFwd * (3.6 * scaleUnit) + Vector3.new(0, 1.3 * scaleUnit, 0)

		if elapsed >= 0.70 and not didSpawnBlue then
			didSpawnBlue = true
			-- 3.6-stud Blue (radius 1.8)
			blueOrb = createShaderOrb(effectFolder, "LapseBlueOrb", 1.8, Color3.fromRGB(186, 238, 255), Color3.fromRGB(0, 225, 255), 40, 1.2, "Suction", false)
			spawnLightningBolt(effectFolder, Vector3.new(initBasePos.X, initFloorY + 0.1, initBasePos.Z), leftHandWorld, 6, 0.85, 0.12, Color3.fromRGB(34, 211, 238), 0.22)
		end
		if elapsed >= 1.10 and not didSpawnRed then
			didSpawnRed = true
			-- 3.6-stud Red (radius 1.8)
			redOrb = createShaderOrb(effectFolder, "ReversalRedOrb", 1.8, Color3.fromRGB(255, 195, 212), Color3.fromRGB(255, 35, 75), 40, 1.2, "Repulsion", false)
			spawnLightningBolt(effectFolder, rightHandWorld + curFlatRight * 1.6, rightHandWorld, 6, 0.85, 0.12, Color3.fromRGB(255, 55, 90), 0.22)
		end

		if elapsed < 2.00 then
			if blueOrb then
				local bPos: Vector3
				local bScale: number
				if elapsed < 1.50 then
					bPos = leftHandWorld
					bScale = 0.25 + 0.75 * easeOutBack(subProgress(elapsed, 0.70, 1.05))
				else
					local convA = easeInOutSine(subProgress(elapsed, 1.50, 2.00))
					local theta = convA * math.pi * 2.0
					local swirlR = (1 - convA) * 2.2
					bPos = leftHandWorld:Lerp(targetMerge, convA) + curFlatRight * (-math.cos(theta) * swirlR * 0.5) + Vector3.new(0, math.sin(theta) * swirlR * 0.5 + math.sin(convA * math.pi) * 0.5, 0)
					bScale = 1.0 + 0.25 * convA
				end
				blueOrb:SetCFrame(CFrame.new(bPos), dt, bScale)
			end
			if redOrb then
				local rPos: Vector3
				local rScale: number
				if elapsed < 1.50 then
					rPos = rightHandWorld
					rScale = 0.25 + 0.75 * easeOutBack(subProgress(elapsed, 1.10, 1.42))
				else
					local convA = easeInOutSine(subProgress(elapsed, 1.50, 2.00))
					local theta = convA * math.pi * 2.0
					local swirlR = (1 - convA) * 2.2
					rPos = rightHandWorld:Lerp(targetMerge, convA) + curFlatRight * (math.cos(theta) * swirlR * 0.5) + Vector3.new(0, -math.sin(theta) * swirlR * 0.5 + math.sin(convA * math.pi) * 0.5, 0)
					rScale = 1.0 + 0.25 * convA
				end
				redOrb:SetCFrame(CFrame.new(rPos), dt, rScale)
			end

			if elapsed >= 1.50 and blueOrb and redOrb then
				local posA = blueOrb.Root.Position
				local posB = redOrb.Root.Position
				if not didCreateBridges then
					didCreateBridges = true
					local pA = makeSafePart(effectFolder, "PlasmaBridgeA", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(posA), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
					local pB = makeSafePart(effectFolder, "PlasmaBridgeB", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(posB), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
					plasmaBridgeAnchorA = pA
					plasmaBridgeAnchorB = pB
					for b = 1, 2 do
						local att0 = Instance.new("Attachment")
						att0.Parent = pA
						local att1 = Instance.new("Attachment")
						att1.Parent = pB
						local bm = Instance.new("Beam")
						bm.Attachment0 = att0
						bm.Attachment1 = att1
						bm.Segments = 24
						bm.FaceCamera = true
						bm.LightEmission = 0.62
						bm.LightInfluence = 0
						bm.Width0 = 0.7
						bm.Width1 = 0.7
						bm.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 225, 255)),
							ColorSequenceKeypoint.new(0.5, Color3.fromRGB(168, 85, 247)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 35, 75)),
						})
						bm.Transparency = NumberSequence.new(0.24)
						bm.Parent = pA
						table.insert(plasmaBridgeBeams, bm)
					end
				end
				if plasmaBridgeAnchorA and plasmaBridgeAnchorB then
					plasmaBridgeAnchorA.CFrame = CFrame.new(posA)
					plasmaBridgeAnchorB.CFrame = CFrame.new(posB)
					for idx, bm in ipairs(plasmaBridgeBeams) do
						local s = if idx == 1 then 1 else -1
						bm.CurveSize0 = s * math.sin(elapsed * 22) * 2.6
						bm.CurveSize1 = -s * math.cos(elapsed * 22) * 2.6
					end
				end
				if elapsed >= nextBridgeBoltClock then
					nextBridgeBoltClock = elapsed + 0.06
					spawnLightningBolt(effectFolder, posA, posB, 7, 0.95, 0.13, Color3.fromRGB(192, 132, 252), 0.14)
				end
			end
			return
		end

		if not didClash then
			didClash = true
			if blueOrb then
				blueOrb:Destroy()
				blueOrb = nil
			end
			if redOrb then
				redOrb:Destroy()
				redOrb = nil
			end
			destroyPlasmaBridges()
			mergePosWorld = targetMerge
			singularityOrb = createShaderOrb(effectFolder, "BaseSingularity", 2.2, Color3.fromRGB(224, 196, 255), Color3.fromRGB(168, 85, 247), 40, 1.4, "Singularity", false)
			spawnSpatialFractureCracks(effectFolder, mergePosWorld, curFlatFwd, 1.35, 0.34)
			triggerCameraShake(mergePosWorld, 0.22, 0.24, isLocal)
		end

		if elapsed < 2.22 then
			if singularityOrb then
				local tremble = Vector3.new((math.random() - 0.5) * 0.20, (math.random() - 0.5) * 0.20, (math.random() - 0.5) * 0.20)
				local pulse = 1.0 - 0.18 * easeInCubic(subProgress(elapsed, 2.00, 2.22))
				singularityOrb:SetCFrame(CFrame.new(mergePosWorld + tremble), dt, pulse)
			end
			return
		end

		if not didLaunch then
			didLaunch = true
			if singularityOrb then
				singularityOrb:Destroy()
				singularityOrb = nil
			end
			mergePosWorld = targetMerge
			spawnSonicMachCone(effectFolder, mergePosWorld, curFlatFwd, 1.45)
			spawnSpatialFractureCracks(effectFolder, mergePosWorld + curFlatFwd * 1.4, curFlatFwd, 1.45, 0.42)
			triggerCameraShake(mergePosWorld, 0.30, 0.35, isLocal)

			-- Colossal 13.0-stud diameter Hollow Purple (radius = 6.5) + dual 16-stud helical wake tunnel
			purpleOrb = createShaderOrb(effectFolder, "ColossalHollowPurple13", 6.5, Color3.fromRGB(224, 196, 255), Color3.fromRGB(168, 85, 247), 40, 1.6, "Chaotic", true)
			createHelixWake(mergePosWorld, 16.0, Color3.fromRGB(168, 85, 247), Color3.fromRGB(232, 121, 249))
		end

		local travelEnd = 2.88
		local flyAlpha = clamp01(subProgress(elapsed, 2.22, travelEnd))
		local endTarget = Vector3.new(targetCenter.X, targetFloorY + 3.8, targetCenter.Z)
		local curBallPos = mergePosWorld:Lerp(endTarget, flyAlpha)

		if not didDetonate and elapsed < travelEnd then
			if purpleOrb then
				purpleOrb:SetCFrame(CFrame.lookAt(curBallPos, endTarget + curFlatFwd), dt, 1.0 + 0.06 * math.sin(elapsed * 26))
			end
			if wakeOriginAnchor and wakeEndAnchor then
				wakeEndAnchor.CFrame = CFrame.new(curBallPos)
				for idx, wb in ipairs(wakeBeams) do
					local sign = if idx == 1 then 1 else -1
					wb.CurveSize0 = sign * math.sin(elapsed * 18) * 4.8
					wb.CurveSize1 = -sign * math.cos(elapsed * 18) * 4.8
				end
			end
			if elapsed >= nextPurpleBoltClock then
				nextPurpleBoltClock = elapsed + 0.045
				local offA = Vector3.new((math.random() - 0.5) * 7.5, (math.random() - 0.5) * 7.5, (math.random() - 0.5) * 7.5)
				local offB = Vector3.new((math.random() - 0.5) * 10.5, (math.random() - 0.5) * 10.5, (math.random() - 0.5) * 10.5)
				spawnLightningBolt(effectFolder, curBallPos + offA, curBallPos + offB, 5, 0.85, 0.14, Color3.fromRGB(217, 70, 239), 0.15)
			end
			if elapsed >= nextScorchClock then
				nextScorchClock = elapsed + 0.065
				local gY = resolveGroundY(curBallPos)
				spawnScorchAndTumblingSlabs(effectFolder, Vector3.new(curBallPos.X, gY, curBallPos.Z), curFlatRight, 1.45)
			end
		elseif not didDetonate then
			didDetonate = true
			if purpleOrb then
				purpleOrb:Destroy()
				purpleOrb = nil
			end
			destroyWakeBeams()
			-- 42-stud Supernova Dome Explosion
			spawnCataclysmicDetonation(effectFolder, endTarget, targetFloorY, 42, 44, Color3.fromRGB(147, 51, 234), Color3.fromRGB(232, 121, 249), false, isLocal)
		end
	end)
end

UnitSkillVFXEngine.ComputeUnitSkillPose = UnitSkillVFXEngine.ComputeGojoSkillPose
UnitSkillVFXEngine.PlayUnitSkillVFX = UnitSkillVFXEngine.PlayGojoSkillVFX
UnitSkillVFXEngine.Trigger = UnitSkillVFXEngine.PlayGojoSkillVFX

return UnitSkillVFXEngine
