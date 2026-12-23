--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.VFXToolkit)
local CastLayers = require(script.Parent.CastLayers)

local UnitSkillVFXEngine = {}

UnitSkillVFXEngine.GOJO_SKILL_DURATION = 4.00

export type R15SkillPose = VFXToolkit.R15SkillPose

export type GojoVFXContext = {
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


export type SkillModuleSpec = {
	UnitId: string?,
	UnitIds: { string }?,
	Duration: number?,
	ComputePose: (unitId: string, elapsed: number, dur: number, rigScale: number) -> (R15SkillPose, number, number),
	PlayVFX: (ctx: GojoVFXContext) -> (),
}

local skillModules: { [string]: SkillModuleSpec } = {}

function UnitSkillVFXEngine.RegisterSkillModule(unitId: string, spec: SkillModuleSpec)
	if not GameConfig.Units[unitId] or type(spec.ComputePose) ~= "function" or type(spec.PlayVFX) ~= "function" then
		return
	end
	skillModules[unitId] = spec
end

local EXPLICIT_SKILL_PACKS: { string } = {}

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
	return skillModules[unitId] ~= nil
end

function UnitSkillVFXEngine.GetSkillDuration(unitId: string): number
	local mod = skillModules[unitId]
	if mod and type(mod.Duration) == "number" and mod.Duration > 0 and mod.Duration < math.huge then
		return mod.Duration
	end
	return GameConfig.GetUnitSkillDuration(unitId)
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
-- Preserve the locally edited pose study without registering or playing it.
local function _legacyPoseStudy(unitId: string, elapsed: number, rigScale: number): (R15SkillPose, number, number)
	local dur = UnitSkillVFXEngine.GOJO_SKILL_DURATION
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

	local useBaseCustomLegs = (unitId == "JJK_Gojo")
	local customLHip = Vector3.new(4, 0, -4)
	local customRHip = Vector3.new(-4, 0, 4)
	local customLKnee = Vector3.new(-6, 0, 0)
	local customRKnee = Vector3.new(-6, 0, 0)
	local customLAnk = Vector3.new(2, 0, 0)
	local customRAnk = Vector3.new(2, 0, 0)

	if unitId == "JJK_Gojo_Evo" then
		-- ====================================================================
		-- TIER 2 (Evo 1 - 5.40s): 1:1 JJS HOLLOW PURPLE NUKE (UPRIGHT REGAL STANCE)
		-- HARD PITCH RULE: Root.X in [-6, 0], Waist.X in [-4, 0], legHoverAlpha <= 0.55
		-- Beat 0 (0.00-0.65): Cyan cyclone backstep into calm upright low hover + Left arm aim
		-- Beat 1 (0.65-1.95): Sustaining raging deep-cobalt Maximum Output: Blue over target
		-- Beat 2A (1.95-2.45): Red aura ignition & right-hand Reversal Red aim at Blue
		-- Beat 2B (2.45-3.05): Crisp right-hand Red release & finger-flick recoil
		-- Beat 3 (3.05-3.85): Rising into Honored One arms-open stance watching glittering vortex
		-- Beat 4 (3.85-4.85): Upright regal hover basking in 58-stud Hollow Purple Nuke wave
		-- Beat 5 (4.85-5.40): Smooth Limitless return glide back to neutral stance
		-- ====================================================================
		local backstepDist = 12.0
		local calmHoverY = 1.8
		if t <= 0.65 then
			local a = smootherStep(subProgress(t, 0, 0.58))
			local hop = math.sin(a * math.pi)
			liftY = calmHoverY * a + 0.65 * hop
			recoilZ = backstepDist * rigScale * a
			legHoverAlpha = 0.45 * a
			rootRotDeg = lerpVec3(Vector3.zero, Vector3.new(-3, 8, 0), a)
			waistDeg = lerpVec3(Vector3.zero, Vector3.new(-2, -8, 0), a)
			neckDeg = lerpVec3(Vector3.zero, Vector3.new(4, 0, 0), a)
			lShDeg = lerpVec3(Vector3.new(0, 0, -6), Vector3.new(88, 6, -8), a)
			lElDeg = lerpVec3(Vector3.new(14, 0, 0), Vector3.new(10, 0, 0), a)
			lWrDeg = lerpVec3(Vector3.zero, Vector3.new(16, 0, 0), a)
			rShDeg = lerpVec3(Vector3.new(0, 0, 6), Vector3.new(-10, 6, 18), a)
			rElDeg = lerpVec3(Vector3.new(14, 0, 0), Vector3.new(26, 0, 0), a)
			rWrDeg = Vector3.zero
		elseif t <= 1.95 then
			local breath = math.sin((t - 0.65) * 3.0) * 0.10
			liftY = calmHoverY + breath
			recoilZ = backstepDist * rigScale
			legHoverAlpha = 0.45
			rootRotDeg = Vector3.new(-3, 8, 0)
			waistDeg = Vector3.new(-2, -8, 0)
			neckDeg = Vector3.new(4, 0, 0)
			lShDeg = Vector3.new(88, 6, -8) + Vector3.new(0, 0, breath * 4)
			lElDeg = Vector3.new(10, 0, 0)
			lWrDeg = Vector3.new(16, 0, 0)
			rShDeg = Vector3.new(-10, 6, 18)
			rElDeg = Vector3.new(26, 0, 0)
			rWrDeg = Vector3.zero
		elseif t <= 2.45 then
			local aimA = smootherStep(subProgress(t, 1.95, 2.34))
			local vib = math.sin(t * 40) * 0.45 * clamp01(subProgress(t, 2.18, 2.45))
			liftY = calmHoverY + 0.25 * aimA
			recoilZ = backstepDist * rigScale
			legHoverAlpha = 0.45
			rootRotDeg = lerpVec3(Vector3.new(-3, 8, 0), Vector3.new(-3, -10, 0), aimA)
			waistDeg = lerpVec3(Vector3.new(-2, -8, 0), Vector3.new(-2, 14, 0), aimA)
			neckDeg = lerpVec3(Vector3.new(4, 0, 0), Vector3.new(2, -6, 0), aimA)
			lShDeg = lerpVec3(Vector3.new(88, 6, -8), Vector3.new(-14, -8, -18), aimA)
			lElDeg = lerpVec3(Vector3.new(10, 0, 0), Vector3.new(28, 0, 0), aimA)
			lWrDeg = lerpVec3(Vector3.new(16, 0, 0), Vector3.zero, aimA)
			rShDeg = lerpVec3(Vector3.new(-10, 6, 18), Vector3.new(94, -4, 4), aimA) + Vector3.new(vib, 0, vib)
			rElDeg = lerpVec3(Vector3.new(26, 0, 0), Vector3.new(4, 0, 0), aimA)
			rWrDeg = lerpVec3(Vector3.zero, Vector3.new(22, 0, 0), aimA)
		elseif t <= 3.05 then
			local shotSnap = clamp01(easeOutBack(subProgress(t, 2.45, 2.65)))
			liftY = calmHoverY + 0.25 + 0.20 * shotSnap
			recoilZ = (backstepDist + 0.80 * shotSnap) * rigScale
			legHoverAlpha = 0.45
			rootRotDeg = lerpVec3(Vector3.new(-3, -10, 0), Vector3.new(-4, -14, 0), shotSnap)
			waistDeg = lerpVec3(Vector3.new(-2, 14, 0), Vector3.new(-3, 18, 0), shotSnap)
			neckDeg = Vector3.new(2, -6, 0)
			lShDeg = Vector3.new(-14, -8, -18)
			lElDeg = Vector3.new(28, 0, 0)
			lWrDeg = Vector3.zero
			rShDeg = lerpVec3(Vector3.new(94, -4, 4), Vector3.new(98, -6, 6), shotSnap)
			rElDeg = Vector3.new(4, 0, 0)
			rWrDeg = lerpVec3(Vector3.new(22, 0, 0), Vector3.new(32, 0, 0), shotSnap)
		elseif t <= 3.85 then
			local riseA = easeInOutSine(subProgress(t, 3.05, 3.72))
			liftY = calmHoverY + 0.45 + 1.85 * riseA
			recoilZ = (backstepDist + 0.80 + 1.20 * riseA) * rigScale
			legHoverAlpha = 0.45 + 0.10 * riseA
			rootRotDeg = lerpVec3(Vector3.new(-4, -14, 0), Vector3.zero, riseA)
			waistDeg = lerpVec3(Vector3.new(-3, 18, 0), Vector3.zero, riseA)
			neckDeg = lerpVec3(Vector3.new(2, -6, 0), Vector3.new(-4, 0, 0), riseA)
			lShDeg = lerpVec3(Vector3.new(-14, -8, -18), Vector3.new(10, -8, -42), riseA)
			rShDeg = lerpVec3(Vector3.new(98, -6, 6), Vector3.new(10, 8, 42), riseA)
			lElDeg = lerpVec3(Vector3.new(28, 0, 0), Vector3.new(10, 0, 0), riseA)
			rElDeg = lerpVec3(Vector3.new(4, 0, 0), Vector3.new(10, 0, 0), riseA)
			lWrDeg = Vector3.zero
			rWrDeg = lerpVec3(Vector3.new(32, 0, 0), Vector3.zero, riseA)
		elseif t <= 4.85 then
			local blastA = clamp01(easeOutBack(subProgress(t, 3.85, 4.10)))
			local hang = smootherStep(subProgress(t, 4.10, 4.85))
			liftY = 4.10 + 1.40 * blastA - 0.90 * hang
			recoilZ = (backstepDist + 2.00 + 2.20 * blastA * (1 - 0.30 * hang)) * rigScale
			legHoverAlpha = 0.55
			rootRotDeg = Vector3.zero
			waistDeg = Vector3.zero
			neckDeg = Vector3.new(-4, 0, 0)
			lShDeg = lerpVec3(Vector3.new(10, -8, -42), Vector3.new(12, -8, -48), blastA)
			rShDeg = lerpVec3(Vector3.new(10, 8, 42), Vector3.new(12, 8, 48), blastA)
			lElDeg = lerpVec3(Vector3.new(10, 0, 0), Vector3.new(8, 0, 0), blastA)
			rElDeg = lerpVec3(Vector3.new(10, 0, 0), Vector3.new(8, 0, 0), blastA)
			lWrDeg = Vector3.zero
			rWrDeg = Vector3.zero
		else
			local d = smootherStep(subProgress(t, 4.85, dur))
			local retZ = smootherStep(subProgress(t, 4.85, 5.28))
			liftY = 4.60 * (1 - d)
			recoilZ = (backstepDist + 3.54) * rigScale * (1 - retZ)
			legHoverAlpha = 0.55 * (1 - d)
			rootRotDeg = Vector3.zero
			waistDeg = Vector3.zero
			neckDeg = lerpVec3(Vector3.new(-4, 0, 0), Vector3.zero, d)
			lShDeg = lerpVec3(Vector3.new(12, -8, -48), Vector3.new(0, 0, -6), d)
			rShDeg = lerpVec3(Vector3.new(12, 8, 48), Vector3.new(0, 0, 6), d)
			lElDeg = lerpVec3(Vector3.new(8, 0, 0), Vector3.new(14, 0, 0), d)
			rElDeg = lerpVec3(Vector3.new(8, 0, 0), Vector3.new(14, 0, 0), d)
			lWrDeg = Vector3.zero
			rWrDeg = Vector3.zero
		end
	elseif unitId == "JJK_Gojo_Evo2" then
		-- ====================================================================
		-- TIER 3 (Evo 2 - 6.40s): DOMAIN EXPANSION: UNLIMITED VOID -> HOLLOW PURPLE -> GLASS SHATTER
		-- HARD PITCH & SIGN INVARIANTS (VERIFIED ON R6 & R15 RIGS):
		-- Root.X strictly in [-6, 0], Waist.X strictly in [-6, 0], legHoverAlpha <= 0.55
		-- Act 1a (0.00-0.75): Calm upright backstep 13.0 studs + Taishakuten-in Mudra
		-- Act 1b (0.75-1.35): Regal arm opening as 130-stud Cosmic Domain expands
		-- Act 2  (1.35-2.65): Honored One overseer hover over Gargantua Black Hole & Stun
		-- Act 3a (2.65-3.35): Wide arms Dual Polarity Summon (Blue left / Red right)
		-- Act 3b (3.35-3.95): Chest Venn convergence + 200ms pinpoint hold (3.75-3.95)
		-- Act 3c (3.95-4.85): Crisp right-hand finger-flick launch & poised firing hold
		-- Act 4a (4.85-5.55): Right fist clench/snap imploding Black Hole & shattering Domain
		-- Act 4b (5.55-6.40): Graceful Limitless glide back down & forward to neutral stance
		-- ====================================================================
		local endlessBackstepDist = 13.0

		-- Local upright mudra & regal pose targets (overrides shared signWaist +3 -> -2)
		local uvSignRoot = Vector3.new(-3, 0, 0)
		local uvSignWaist = Vector3.new(-2, -8, 0)
		local uvSignNeck = Vector3.new(-4, 8, 6)
		local uvSignLSh = Vector3.new(10, 0, -12)
		local uvSignLEl = Vector3.new(26, 0, 0)
		local uvSignLWr = Vector3.new(6, 0, 0)
		local uvSignRSh = Vector3.new(68, 22, -26)
		local uvSignREl = Vector3.new(116, 0, 0)
		local uvSignRWr = Vector3.new(14, -20, 8)

		local regalOpenRoot = Vector3.new(-3, 0, 0)
		local regalOpenWaist = Vector3.new(-2, 0, 0)
		local regalOpenNeck = Vector3.new(-2, 0, 2)
		local regalOpenLSh = Vector3.new(14, -12, -52)
		local regalOpenRSh = Vector3.new(14, 12, 52)
		local regalOpenEl = Vector3.new(18, 0, 0)
		local regalOpenWr = Vector3.new(-6, 0, 0)

		local overseerRoot = Vector3.new(-3, 0, 0)
		local overseerWaist = Vector3.new(-3, 0, 0)
		local overseerNeck = Vector3.new(2, 0, 0)
		local overseerLSh = Vector3.new(12, -10, -64)
		local overseerRSh = Vector3.new(12, 10, 64)
		local overseerEl = Vector3.new(14, 0, 0)
		local overseerWr = Vector3.new(-4, 0, 0)

		local tWingRoot = Vector3.new(-3, 0, 0)
		local tWingWaist = Vector3.new(-4, 0, 0)
		local tWingNeck = Vector3.new(4, 0, 0)
		local tWingLSh = Vector3.new(6, -4, -82)
		local tWingRSh = Vector3.new(6, 4, 82)
		local tWingLEl = Vector3.new(10, 0, 0)
		local tWingREl = Vector3.new(10, 0, 0)
		local tWingLWr = Vector3.new(0, 165, 10)
		local tWingRWr = Vector3.new(0, -165, -10)

		local mergeRoot = Vector3.new(-4, 0, 0)
		local mergeWaist = Vector3.new(-6, 0, 0)
		local mergeNeck = Vector3.new(6, 0, 0)
		local mergeLSh = Vector3.new(80, 16, -24)
		local mergeRSh = Vector3.new(80, -16, 24)
		local mergeEl = Vector3.new(44, 0, 0)
		local mergeWr = Vector3.new(8, 0, 0)

		local flickRoot = Vector3.new(-3, -8, 0)
		local flickWaist = Vector3.new(-4, 14, 0)
		local flickNeck = Vector3.new(4, -12, 0)
		local flickLSh = Vector3.new(-16, -10, -18)
		local flickLEl = Vector3.new(24, 0, 0)
		local flickRSh = Vector3.new(96, -4, 4)
		local flickREl = Vector3.new(4, 0, 0)
		local flickRWr = Vector3.new(24, 0, 0)

		local holdRoot = Vector3.new(-3, -6, 0)
		local holdWaist = Vector3.new(-4, 10, 0)
		local holdNeck = Vector3.new(3, -8, 0)
		local holdRSh = Vector3.new(92, -6, 4)
		local holdRWr = Vector3.new(14, 0, 0)

		local clenchRoot = Vector3.new(-2, -4, 0)
		local clenchWaist = Vector3.new(-4, 8, 0)
		local clenchNeck = Vector3.new(-2, -6, 0)
		local clenchLSh = Vector3.new(-12, -8, -20)
		local clenchLEl = Vector3.new(32, 0, 0)
		local clenchRSh = Vector3.new(54, 16, -8)
		local clenchREl = Vector3.new(92, 0, 0)

		if t <= 0.75 then
			-- Act 1a (0.00-0.75s): Calm upright backstep glide + Taishakuten-in mudra
			local enterA = smootherStep(subProgress(t, 0, 0.34))
			local enterBack = smootherStep(subProgress(t, 0.04, 0.72))
			local handBreath = math.sin(t * 2.4) * 0.8 * clamp01((t - 0.25) / 0.20)
			liftY = 1.85 * enterA
			recoilZ = endlessBackstepDist * rigScale * enterBack
			legHoverAlpha = 0.50 * enterA
			rootRotDeg = lerpVec3(Vector3.zero, uvSignRoot, enterA)
			waistDeg = lerpVec3(Vector3.zero, uvSignWaist, enterA)
			neckDeg = lerpVec3(Vector3.zero, uvSignNeck, enterA)
			lShDeg = lerpVec3(Vector3.new(0, 0, -6), uvSignLSh, enterA)
			lElDeg = lerpVec3(Vector3.new(14, 0, 0), uvSignLEl, enterA)
			lWrDeg = lerpVec3(Vector3.zero, uvSignLWr, enterA)
			rShDeg = lerpVec3(Vector3.new(0, 0, 6), uvSignRSh + Vector3.new(handBreath, 0, 0), enterA)
			rElDeg = lerpVec3(Vector3.new(14, 0, 0), uvSignREl, enterA)
			rWrDeg = lerpVec3(Vector3.zero, uvSignRWr, enterA)
		elseif t <= 1.35 then
			-- Act 1b (0.75-1.35s): Smooth regal arm opening as 130-stud Cosmic Domain expands
			local a = smootherStep(subProgress(t, 0.75, 1.35))
			liftY = 1.85 + 0.30 * a
			recoilZ = endlessBackstepDist * rigScale
			legHoverAlpha = 0.50 + 0.02 * a
			rootRotDeg = lerpVec3(uvSignRoot, regalOpenRoot, a)
			waistDeg = lerpVec3(uvSignWaist, regalOpenWaist, a)
			neckDeg = lerpVec3(uvSignNeck, regalOpenNeck, a)
			lShDeg = lerpVec3(uvSignLSh, regalOpenLSh, a)
			rShDeg = lerpVec3(uvSignRSh, regalOpenRSh, a)
			lElDeg = lerpVec3(uvSignLEl, regalOpenEl, a)
			rElDeg = lerpVec3(uvSignREl, regalOpenEl, a)
			lWrDeg = lerpVec3(uvSignLWr, regalOpenWr, a)
			rWrDeg = lerpVec3(uvSignRWr, regalOpenWr, a)
		elseif t <= 2.65 then
			-- Act 2 (1.35-2.65s): Honored One overseer hover over Gargantua Black Hole & Stun
			local settleA = smootherStep(subProgress(t, 1.35, 1.85))
			local armWave = math.sin((t - 1.35) * 2.4) * 1.4
			liftY = 2.15 + math.sin((t - 1.35) * 2.4) * 0.06
			recoilZ = endlessBackstepDist * rigScale
			legHoverAlpha = 0.52
			rootRotDeg = lerpVec3(regalOpenRoot, overseerRoot, settleA)
			waistDeg = lerpVec3(regalOpenWaist, overseerWaist, settleA)
			neckDeg = lerpVec3(regalOpenNeck, overseerNeck, settleA)
			lShDeg = lerpVec3(regalOpenLSh, overseerLSh, settleA) + Vector3.new(0, 0, -armWave * 0.5)
			rShDeg = lerpVec3(regalOpenRSh, overseerRSh, settleA) + Vector3.new(0, 0, armWave * 0.5)
			lElDeg = lerpVec3(regalOpenEl, overseerEl, settleA)
			rElDeg = lerpVec3(regalOpenEl, overseerEl, settleA)
			lWrDeg = lerpVec3(regalOpenWr, overseerWr, settleA)
			rWrDeg = lerpVec3(regalOpenWr, overseerWr, settleA)
		elseif t <= 3.35 then
			-- Act 3a (2.65-3.35s): Wide Dual Polarity Summon (Blue left / Red right inside cosmos)
			local spreadA = smootherStep(subProgress(t, 2.65, 3.05))
			local armWave = math.sin((t - 2.65) * 3.2) * 1.1
			liftY = 2.15 + 0.05 * spreadA + math.sin((t - 1.35) * 2.4) * 0.04 * (1 - spreadA)
			recoilZ = endlessBackstepDist * rigScale
			legHoverAlpha = 0.52
			rootRotDeg = lerpVec3(overseerRoot, tWingRoot, spreadA)
			waistDeg = lerpVec3(overseerWaist, tWingWaist, spreadA)
			neckDeg = lerpVec3(overseerNeck, tWingNeck, spreadA)
			lShDeg = lerpVec3(overseerLSh, tWingLSh, spreadA) + Vector3.new(0, 0, -armWave * 0.5)
			rShDeg = lerpVec3(overseerRSh, tWingRSh, spreadA) + Vector3.new(0, 0, armWave * 0.5)
			lElDeg = lerpVec3(overseerEl, tWingLEl, spreadA)
			rElDeg = lerpVec3(overseerEl, tWingREl, spreadA)
			lWrDeg = lerpVec3(overseerWr, tWingLWr, spreadA)
			rWrDeg = lerpVec3(overseerWr, tWingRWr, spreadA)
		elseif t <= 3.95 then
			-- Act 3b (3.35-3.95s): Chest Venn convergence + 200ms pinpoint hold (3.75-3.95s)
			local convA = easeInOutSine(subProgress(t, 3.35, 3.75))
			local holdComp = smootherStep(subProgress(t, 3.75, 3.95))
			local vib = math.sin((t - 3.75) * 58) * 0.85 * holdComp
			liftY = 2.20 + 0.06 * holdComp
			recoilZ = endlessBackstepDist * rigScale
			legHoverAlpha = 0.52
			rootRotDeg = lerpVec3(tWingRoot, mergeRoot, convA)
			waistDeg = lerpVec3(tWingWaist, mergeWaist, convA)
			neckDeg = lerpVec3(tWingNeck, mergeNeck, convA)
			lShDeg = lerpVec3(tWingLSh, mergeLSh + Vector3.new(3 * holdComp, 2 * holdComp, 0), convA) + Vector3.new(vib, 0, vib)
			rShDeg = lerpVec3(tWingRSh, mergeRSh + Vector3.new(3 * holdComp, -2 * holdComp, 0), convA) - Vector3.new(vib, 0, vib)
			lElDeg = lerpVec3(tWingLEl, mergeEl + Vector3.new(5 * holdComp, 0, 0), convA)
			rElDeg = lerpVec3(tWingREl, mergeEl + Vector3.new(5 * holdComp, 0, 0), convA)
			lWrDeg = lerpVec3(tWingLWr, mergeWr, convA)
			rWrDeg = lerpVec3(tWingRWr, mergeWr, convA)
		elseif t <= 4.25 then
			-- Act 3c-1 (3.95-4.25s): Crisp upright right-hand finger-flick launch
			local snap = clamp01(easeOutBack(subProgress(t, 3.95, 4.18)))
			local wristSnap = easeOutCubic(subProgress(t, 3.95, 4.16))
			liftY = 2.26 - 0.12 * smootherStep(subProgress(t, 3.95, 4.25))
			recoilZ = (endlessBackstepDist + 0.60 * snap) * rigScale
			legHoverAlpha = 0.52
			rootRotDeg = lerpVec3(mergeRoot, flickRoot, snap)
			waistDeg = lerpVec3(mergeWaist, flickWaist, snap)
			neckDeg = lerpVec3(mergeNeck, flickNeck, snap)
			lShDeg = lerpVec3(mergeLSh, flickLSh, snap)
			lElDeg = lerpVec3(mergeEl, flickLEl, snap)
			lWrDeg = lerpVec3(mergeWr, Vector3.zero, snap)
			rShDeg = lerpVec3(mergeRSh, flickRSh, snap)
			rElDeg = lerpVec3(mergeEl, flickREl, snap)
			rWrDeg = lerpVec3(mergeWr, flickRWr, wristSnap)
		elseif t <= 4.85 then
			-- Act 3c-2 (4.25-4.85s): Poised upright firing hold watching Hollow Purple detonate
			local holdA = easeInOutSine(subProgress(t, 4.25, 4.85))
			liftY = 2.14 + math.sin((t - 4.25) * 4.0) * 0.04
			recoilZ = (endlessBackstepDist + 0.60 - 0.25 * holdA) * rigScale
			legHoverAlpha = 0.52
			rootRotDeg = lerpVec3(flickRoot, holdRoot, holdA)
			waistDeg = lerpVec3(flickWaist, holdWaist, holdA)
			neckDeg = lerpVec3(flickNeck, holdNeck, holdA)
			lShDeg = flickLSh
			lElDeg = flickLEl
			lWrDeg = Vector3.zero
			rShDeg = lerpVec3(flickRSh, holdRSh, holdA)
			rElDeg = flickREl
			rWrDeg = lerpVec3(flickRWr, holdRWr, holdA)
		elseif t <= 5.55 then
			-- Act 4a (4.85-5.55s): Right-hand fist clench/snap imploding Black Hole & shattering Domain
			local clench = clamp01(easeOutBack(subProgress(t, 4.85, 5.15)))
			local shReturn = smootherStep(subProgress(t, 4.85, 5.55))
			liftY = 2.14 - 0.24 * shReturn
			recoilZ = (13.35 - 2.85 * shReturn) * rigScale
			legHoverAlpha = 0.52 - 0.07 * shReturn
			rootRotDeg = lerpVec3(holdRoot, clenchRoot, clench)
			waistDeg = lerpVec3(holdWaist, clenchWaist, clench)
			neckDeg = lerpVec3(holdNeck, clenchNeck, clench)
			lShDeg = lerpVec3(flickLSh, clenchLSh, clench)
			lElDeg = lerpVec3(flickLEl, clenchLEl, clench)
			lWrDeg = Vector3.zero
			rShDeg = lerpVec3(holdRSh, clenchRSh, clench)
			rElDeg = lerpVec3(flickREl, clenchREl, clench)
			rWrDeg = lerpVec3(holdRWr, Vector3.zero, clench)
		else
			-- Act 4b (5.55-6.40s): Graceful Limitless return glide back to neutral combat stance
			local d = smootherStep(subProgress(t, 5.55, dur))
			liftY = 1.90 * (1 - d)
			recoilZ = 10.5 * rigScale * (1 - d)
			legHoverAlpha = 0.45 * (1 - d)
			rootRotDeg = lerpVec3(clenchRoot, Vector3.zero, d)
			waistDeg = lerpVec3(clenchWaist, Vector3.zero, d)
			neckDeg = lerpVec3(clenchNeck, Vector3.zero, d)
			lShDeg = lerpVec3(clenchLSh, Vector3.new(0, 0, -6), d)
			rShDeg = lerpVec3(clenchRSh, Vector3.new(0, 0, 6), d)
			lElDeg = lerpVec3(clenchLEl, Vector3.new(14, 0, 0), d)
			rElDeg = lerpVec3(clenchREl, Vector3.new(14, 0, 0), d)
			lWrDeg = Vector3.zero
			rWrDeg = Vector3.zero
		end
	else
		-- ====================================================================
		-- TIER 1 (Base - 4.00s): 1:1 MAPPA EP 20 GROUNDED HOLLOW PURPLE (vs Hanami)
		-- Beat 0 (0.00-0.45): Tactical backstep leap landing grounded into chest-clasp mudra
		-- Beat 1 (0.45-1.55): Calm grounded chest-clasp mudra (00:03-00:10)
		-- Beat 2A (1.55-2.15): Cross-hand reach & open-palm convergence (00:12-00:16)
		-- Beat 2B (2.15-2.38): 230ms coiled grounded compression (00:17)
		-- Beat 3/4 (2.38-3.42): Iconic grounded wide-lunge open-palm release (00:18-00:22)
		-- Beat 5 (3.42-4.00): Smooth stand-up & glide back to combat stance
		-- ====================================================================
		local backstepDist = 15.0
		local mudraLSh = Vector3.new(48, 34, -18)
		local mudraRSh = Vector3.new(48, -34, 18)
		local mudraEl = Vector3.new(106, 0, 0)
		local mudraLWr = Vector3.new(0, -22, 12)
		local mudraRWr = Vector3.new(0, 22, -12)

		local standLHip = Vector3.new(4, 0, -4)
		local standRHip = Vector3.new(-4, 0, 4)
		local standKnee = Vector3.new(-6, 0, 0)
		local standAnk = Vector3.new(2, 0, 0)

		local lungeLHip = Vector3.new(38, 8, -12)
		local lungeLKnee = Vector3.new(-46, 0, 0)
		local lungeLAnk = Vector3.new(12, 0, 0)
		local lungeRHip = Vector3.new(-36, -10, 12)
		local lungeRKnee = Vector3.new(-12, 0, 0)
		local lungeRAnk = Vector3.new(24, 0, 0)

		if t <= 0.45 then
			-- Beat 0: Tactical Backstep Leap Landing Grounded (0.00s - 0.45s)
			local backA = smootherStep(subProgress(t, 0, 0.42))
			local hopArc = math.sin(backA * math.pi)
			local mudraA = smootherStep(subProgress(t, 0.08, 0.45))
			liftY = 1.15 * hopArc
			recoilZ = backstepDist * rigScale * backA
			legHoverAlpha = 0

			rootRotDeg = Vector3.new(-8 * hopArc, 0, 0)
			waistDeg = lerpVec3(Vector3.zero, Vector3.new(-4, 0, 0), mudraA)
			neckDeg = lerpVec3(Vector3.zero, Vector3.new(6, 0, 0), mudraA)
			lShDeg = lerpVec3(Vector3.new(0, 0, -6), mudraLSh, mudraA)
			rShDeg = lerpVec3(Vector3.new(0, 0, 6), mudraRSh, mudraA)
			lElDeg = lerpVec3(Vector3.new(14, 0, 0), mudraEl, mudraA)
			rElDeg = lerpVec3(Vector3.new(14, 0, 0), mudraEl, mudraA)
			lWrDeg = lerpVec3(Vector3.zero, mudraLWr, mudraA)
			rWrDeg = lerpVec3(Vector3.zero, mudraRWr, mudraA)

			customLHip = standLHip + Vector3.new(16 * hopArc, 0, 0)
			customLKnee = standKnee + Vector3.new(-24 * hopArc, 0, 0)
			customLAnk = standAnk
			customRHip = standRHip + Vector3.new(-10 * hopArc, 0, 0)
			customRKnee = standKnee + Vector3.new(-16 * hopArc, 0, 0)
			customRAnk = standAnk
		elseif t <= 1.55 then
			-- Beat 1: Calm Grounded Chest-Clasp Mudra (0.45s - 1.55s)
			local breath = math.sin((t - 0.45) * 3.0) * 1.2
			liftY = 0
			recoilZ = backstepDist * rigScale
			legHoverAlpha = 0

			rootRotDeg = Vector3.zero
			waistDeg = Vector3.new(-4 + breath * 0.3, 0, 0)
			neckDeg = Vector3.new(6, math.sin((t - 0.45) * 2.2) * 5, 0)
			lShDeg = mudraLSh
			rShDeg = mudraRSh
			lElDeg = mudraEl
			rElDeg = mudraEl
			lWrDeg = mudraLWr
			rWrDeg = mudraRWr

			customLHip = standLHip
			customRHip = standRHip
			customLKnee = standKnee
			customRKnee = standKnee
			customLAnk = standAnk
			customRAnk = standAnk
		elseif t <= 2.15 then
			-- Beat 2A: Cross-Hand Reach & Open-Palm Convergence (1.55s - 2.15s)
			local leftReach = smootherStep(subProgress(t, 1.55, 1.82))
			local rightCross = easeOutCubic(subProgress(t, 1.76, 2.15))
			liftY = -0.12 * rightCross
			recoilZ = backstepDist * rigScale
			legHoverAlpha = 0

			local lExtSh = lerpVec3(mudraLSh, Vector3.new(86, 12, -6), leftReach)
			local lExtEl = lerpVec3(mudraEl, Vector3.new(16, 0, 0), leftReach)
			local lExtWr = lerpVec3(mudraLWr, Vector3.new(8, 0, 0), leftReach)
			lShDeg = lerpVec3(lExtSh, Vector3.new(64, 26, -14), rightCross)
			lElDeg = lerpVec3(lExtEl, Vector3.new(68, 0, 0), rightCross)
			lWrDeg = lerpVec3(lExtWr, Vector3.new(4, -10, 0), rightCross)

			rShDeg = lerpVec3(mudraRSh, Vector3.new(94, -10, 6), rightCross)
			rElDeg = lerpVec3(mudraEl, Vector3.new(8, 0, 0), rightCross)
			rWrDeg = lerpVec3(mudraRWr, Vector3.new(16, 0, 0), rightCross)

			rootRotDeg = lerpVec3(Vector3.zero, Vector3.new(6, -12, 0), rightCross)
			waistDeg = lerpVec3(Vector3.new(-4, 0, 0), Vector3.new(-8, 16, 0), rightCross)
			neckDeg = lerpVec3(Vector3.new(6, 0, 0), Vector3.new(4, -10, 0), rightCross)

			customLHip = standLHip
			customRHip = standRHip
			customLKnee = standKnee
			customRKnee = standKnee
			customLAnk = standAnk
			customRAnk = standAnk
		elseif t <= 2.38 then
			-- Beat 2B: 230ms Coiled Grounded Compression (2.15s - 2.38s)
			local coilA = smootherStep(subProgress(t, 2.15, 2.38))
			local vib = math.sin(t * 46) * 0.6 * coilA
			liftY = -0.12 - 0.34 * coilA
			recoilZ = backstepDist * rigScale
			legHoverAlpha = 0

			rootRotDeg = lerpVec3(Vector3.new(6, -12, 0), Vector3.new(9, -14, 0), coilA)
			waistDeg = lerpVec3(Vector3.new(-8, 16, 0), Vector3.new(-9, 19, 0), coilA)
			neckDeg = lerpVec3(Vector3.new(4, -10, 0), Vector3.new(1, -12, 0), coilA)
			lShDeg = lerpVec3(Vector3.new(64, 26, -14), Vector3.new(52, 27, -18), coilA)
			lElDeg = lerpVec3(Vector3.new(68, 0, 0), Vector3.new(86, 0, 0), coilA)
			lWrDeg = Vector3.new(4, -10, 0)
			rShDeg = Vector3.new(94, -10, 6) + Vector3.new(vib, 0, vib)
			rElDeg = Vector3.new(8, 0, 0)
			rWrDeg = Vector3.new(16, 0, 0)

			customLHip = lerpVec3(standLHip, Vector3.new(22, 6, -8), coilA)
			customLKnee = lerpVec3(standKnee, Vector3.new(-28, 0, 0), coilA)
			customLAnk = lerpVec3(standAnk, Vector3.new(6, 0, 0), coilA)
			customRHip = lerpVec3(standRHip, Vector3.new(-18, -6, 8), coilA)
			customRKnee = lerpVec3(standKnee, Vector3.new(-16, 0, 0), coilA)
			customRAnk = lerpVec3(standAnk, Vector3.new(10, 0, 0), coilA)
		elseif t <= 3.42 then
			-- Beat 3 & 4: Iconic Grounded Wide-Lunge Open-Palm Release (2.38s - 3.42s)
			local lungeSnap = clamp01(easeOutBack(subProgress(t, 2.38, 2.56)))
			local holdA = easeInOutSine(subProgress(t, 2.56, 3.42))
			liftY = -0.46 - 0.14 * lungeSnap + 0.08 * holdA
			recoilZ = (backstepDist + 0.85 * lungeSnap * (1 - 0.35 * holdA)) * rigScale
			legHoverAlpha = 0

			rootRotDeg = lerpVec3(Vector3.new(9, -14, 0), Vector3.new(14, -18, 0), lungeSnap)
			waistDeg = lerpVec3(Vector3.new(-9, 19, 0), Vector3.new(-10, 24, 0), lungeSnap)
			neckDeg = lerpVec3(Vector3.new(1, -12, 0), Vector3.new(-4, -14, 0), lungeSnap)
			rShDeg = lerpVec3(Vector3.new(94, -10, 6), Vector3.new(96, -4, 4), lungeSnap)
			rElDeg = lerpVec3(Vector3.new(8, 0, 0), Vector3.new(4, 0, 0), lungeSnap)
			rWrDeg = lerpVec3(Vector3.new(16, 0, 0), Vector3.new(28, 0, 0), lungeSnap)
			lShDeg = lerpVec3(Vector3.new(52, 27, -18), Vector3.new(36, 28, -22), lungeSnap)
			lElDeg = lerpVec3(Vector3.new(86, 0, 0), Vector3.new(112, 0, 0), lungeSnap)
			lWrDeg = lerpVec3(Vector3.new(4, -10, 0), Vector3.new(10, -14, 0), lungeSnap)

			customLHip = lerpVec3(Vector3.new(22, 6, -8), lungeLHip, lungeSnap)
			customLKnee = lerpVec3(Vector3.new(-28, 0, 0), lungeLKnee, lungeSnap)
			customLAnk = lerpVec3(Vector3.new(6, 0, 0), lungeLAnk, lungeSnap)
			customRHip = lerpVec3(Vector3.new(-18, -6, 8), lungeRHip, lungeSnap)
			customRKnee = lerpVec3(Vector3.new(-16, 0, 0), lungeRKnee, lungeSnap)
			customRAnk = lerpVec3(Vector3.new(10, 0, 0), lungeRAnk, lungeSnap)
		else
			-- Beat 5: Smooth Stand-Up & Glide Back to Combat Stance (3.42s - 4.00s)
			local d = smootherStep(subProgress(t, 3.42, dur))
			local retZ = smootherStep(subProgress(t, 3.42, 3.84))
			liftY = -0.52 * (1 - d)
			recoilZ = (backstepDist + 0.55) * rigScale * (1 - retZ)
			legHoverAlpha = 0

			rootRotDeg = lerpVec3(Vector3.new(14, -18, 0), Vector3.zero, d)
			waistDeg = lerpVec3(Vector3.new(-10, 24, 0), Vector3.zero, d)
			neckDeg = lerpVec3(Vector3.new(-4, -14, 0), Vector3.zero, d)
			rShDeg = lerpVec3(Vector3.new(96, -4, 4), Vector3.new(0, 0, 6), d)
			rElDeg = lerpVec3(Vector3.new(4, 0, 0), Vector3.new(14, 0, 0), d)
			rWrDeg = lerpVec3(Vector3.new(28, 0, 0), Vector3.zero, d)
			lShDeg = lerpVec3(Vector3.new(36, 28, -22), Vector3.new(0, 0, -6), d)
			lElDeg = lerpVec3(Vector3.new(112, 0, 0), Vector3.new(14, 0, 0), d)
			lWrDeg = lerpVec3(Vector3.new(10, -14, 0), Vector3.zero, d)

			customLHip = lerpVec3(lungeLHip, Vector3.new(0, 0, -2), d)
			customLKnee = lerpVec3(lungeLKnee, Vector3.new(-3, 0, 0), d)
			customLAnk = lerpVec3(lungeLAnk, Vector3.zero, d)
			customRHip = lerpVec3(lungeRHip, Vector3.new(0, 0, 2), d)
			customRKnee = lerpVec3(lungeRKnee, Vector3.new(-3, 0, 0), d)
			customRAnk = lerpVec3(lungeRAnk, Vector3.zero, d)
		end
	end

	local lHipDeg: Vector3
	local rHipDeg: Vector3
	local lKneeDeg: Vector3
	local rKneeDeg: Vector3
	local lAnkDeg: Vector3
	local rAnkDeg: Vector3
	if useBaseCustomLegs then
		lHipDeg = customLHip
		rHipDeg = customRHip
		lKneeDeg = customLKnee
		rKneeDeg = customRKnee
		lAnkDeg = customLAnk
		rAnkDeg = customRAnk
	else
		local legWave = math.sin(t * 2.8) * 2.2 * legHoverAlpha
		lHipDeg = lerpVec3(Vector3.new(0, 0, -2), airLHip + Vector3.new(legWave, 0, 0), legHoverAlpha)
		rHipDeg = lerpVec3(Vector3.new(0, 0, 2), airRHip - Vector3.new(legWave * 0.5, 0, 0), legHoverAlpha)
		lKneeDeg = lerpVec3(Vector3.new(-3, 0, 0), airLKnee, legHoverAlpha)
		rKneeDeg = lerpVec3(Vector3.new(-3, 0, 0), airRKnee, legHoverAlpha)
		lAnkDeg = lerpVec3(Vector3.zero, airAnkle, legHoverAlpha)
		rAnkDeg = lerpVec3(Vector3.zero, airAnkle, legHoverAlpha)
	end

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

local activeCastScopes: { [string]: VFXToolkit.VisualScope } = {}

local function makeCastKey(battleId: number?, castId: string?): string?
	if type(castId) == "string" and castId ~= "" then
		return string.format("%d:%s", battleId or 0, castId)
	end
	return nil
end

function UnitSkillVFXEngine.GetRegisteredUnitIds(): { string }
	local out: { string } = {}
	for unitId in pairs(skillModules) do
		table.insert(out, unitId)
	end
	table.sort(out)
	return out
end

function UnitSkillVFXEngine.CancelCast(battleId: number?, castId: string?)
	local key = makeCastKey(battleId, castId)
	if not key then
		return
	end
	local scope = activeCastScopes[key]
	if scope then
		activeCastScopes[key] = nil
		scope.Cancel()
	end
end

function UnitSkillVFXEngine.CancelBattle(battleId: number)
	local prefix = string.format("%d:", battleId)
	local toClear: { string } = {}
	for key in pairs(activeCastScopes) do
		if string.sub(key, 1, #prefix) == prefix then
			table.insert(toClear, key)
		end
	end
	for _, key in ipairs(toClear) do
		local scope = activeCastScopes[key]
		if scope then
			activeCastScopes[key] = nil
			scope.Cancel()
		end
	end
end

function UnitSkillVFXEngine.GetActiveCastCount(): number
	local n = 0
	for _ in pairs(activeCastScopes) do
		n += 1
	end
	return n
end

function UnitSkillVFXEngine.ComputeGojoSkillPose(unitId: string, elapsed: number, rigScale: number): (R15SkillPose, number, number)
	local spec = skillModules[unitId]
	if spec then
		return spec.ComputePose(unitId, elapsed, UnitSkillVFXEngine.GetSkillDuration(unitId), rigScale)
	end
	return VFXToolkit.NeutralPose(), 0, 0
end

function UnitSkillVFXEngine.PlayGojoSkillVFX(ctx: GojoVFXContext)
	local spec = skillModules[ctx.UnitId]
	if not spec then
		return
	end
	local key = makeCastKey(ctx.BattleId, ctx.CastId)
	local activeScope: VFXToolkit.VisualScope = if ctx.VFXScope
		then ctx.VFXScope
		else VFXToolkit.CreateVisualScope(key or (ctx.UnitId .. ":" .. tostring(os.clock())))
	ctx.VFXScope = activeScope
	if key then
		local prev = activeCastScopes[key]
		if prev and prev ~= activeScope then
			prev.Cancel()
		end
		activeCastScopes[key] = activeScope
		local origCancel = activeScope.Cancel
		activeScope.Cancel = function()
			if activeCastScopes[key] == activeScope then
				activeCastScopes[key] = nil
			end
			origCancel()
		end
	end
	local ok, err = pcall(spec.PlayVFX, ctx)
	if not ok then
		warn("[UnitSkillVFXEngine] PlayVFX error for", ctx.UnitId, err)
	end
	local artOK, artError = pcall(CastLayers.Play, ctx)
	if not artOK then
		warn("[UnitSkillVFXEngine] CastLayers error for", ctx.UnitId, artError)
	end
	local dur = UnitSkillVFXEngine.GetSkillDuration(ctx.UnitId)
	activeScope.Delay(dur + 1.25, function()
		activeScope.Cancel()
	end)
end

UnitSkillVFXEngine.ComputeUnitSkillPose = UnitSkillVFXEngine.ComputeGojoSkillPose
UnitSkillVFXEngine.PlayUnitSkillVFX = UnitSkillVFXEngine.PlayGojoSkillVFX

return UnitSkillVFXEngine
