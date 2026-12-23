--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.VFXToolkit)

local UnitCombatMotion = {}

export type AttackStyle = "Martial" | "Blade" | "Kick" | "Caster"
export type MoveStyle =
	| "DBZFlight"
	| "CrossedArmsFlight"
	| "InfinityFloat"
	| "NikaFloat"
	| "MartialNatural"
	| "PocketsGentleman"
	| "SwordsmanCool"
	| "PirateEnergetic"
	| "YonkoHeavy"
	| "CurseKingSwagger"
	| "AthleticFighter"
	| "AssassinDash"
	| "SorcererComposed"

export type R15PoseTransforms = {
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

export type MotionEvalResult = {
	Pose: R15PoseTransforms,
	HoverY: number,
	LungeZ: number,
	IsSpinAttack: boolean,
}

UnitCombatMotion.ATTACK_DURATION = 0.38
UnitCombatMotion.COMBO_RESET_SECONDS = 1.6
UnitCombatMotion.STRIKE_VFX_DELAY = 0.09

UnitCombatMotion.JOINT_NAMES = {
	"Root",
	"Waist",
	"Neck",
	"LeftShoulder",
	"RightShoulder",
	"LeftElbow",
	"RightElbow",
	"LeftWrist",
	"RightWrist",
	"LeftHip",
	"RightHip",
	"LeftKnee",
	"RightKnee",
	"LeftAnkle",
	"RightAnkle",
}

local ATTACK_STYLE_BY_UNIT: { [string]: AttackStyle } = {
	-- Martial (18)
	DB_Goku = "Martial",
	DB_Goku_Evo = "Martial",
	DB_Vegeta = "Martial",
	DB_Vegeta_Evo = "Martial",
	DB_Broly = "Martial",
	DB_Broly_Evo = "Martial",
	DB_Vegito_Craft = "Martial",
	DB_Gohan = "Martial",
	DB_Gohan_Evo = "Martial",
	DB_Krillin = "Martial",
	DB_Yamcha = "Martial",
	DB_Tien = "Martial",
	OP_Luffy = "Martial",
	OP_Luffy_Evo = "Martial",
	JJK_Yuji = "Martial",
	JJK_Yuji_Evo = "Martial",
	JJK_Yuji_Evo2 = "Martial",
	JJK_Panda = "Martial",

	-- Blade (17)
	DB_Trunks = "Blade",
	DB_Trunks_Evo = "Blade",
	OP_Zoro = "Blade",
	OP_Zoro_Evo = "Blade",
	OP_Shanks = "Blade",
	OP_Shanks_Evo = "Blade",
	OP_Roger_Craft = "Blade",
	OP_Law = "Blade",
	OP_Law_Evo = "Blade",
	OP_Kaido = "Blade",
	OP_Kaido_Evo = "Blade",
	JJK_Miwa = "Blade",
	JJK_Miwa_Evo = "Blade",
	JJK_Yuta = "Blade",
	JJK_Yuta_Evo = "Blade",
	JJK_Nanami = "Blade",
	JJK_Toji_Craft = "Blade",

	-- Kick (1)
	OP_Sanji = "Kick",

	-- Caster (14)
	JJK_Gojo = "Caster",
	JJK_Gojo_Evo = "Caster",
	JJK_Gojo_Evo2 = "Caster",
	JJK_Sukuna = "Caster",
	JJK_Sukuna_Evo = "Caster",
	DB_Piccolo = "Caster",
	JJK_Megumi = "Caster",
	JJK_Megumi_Evo = "Caster",
	JJK_Nobara = "Caster",
	JJK_Nobara_Evo = "Caster",
	JJK_Inumaki = "Caster",
	OP_Nami = "Caster",
	OP_Usopp = "Caster",
	OP_Chopper = "Caster",
}

local MOVE_STYLE_BY_UNIT: { [string]: MoveStyle } = {
	-- DBZFlight (7)
	DB_Goku = "DBZFlight",
	DB_Goku_Evo = "DBZFlight",
	DB_Gohan = "DBZFlight",
	DB_Gohan_Evo = "DBZFlight",
	DB_Broly_Evo = "DBZFlight",
	DB_Vegito_Craft = "DBZFlight",
	DB_Tien = "DBZFlight",

	-- CrossedArmsFlight (3)
	DB_Vegeta = "CrossedArmsFlight",
	DB_Vegeta_Evo = "CrossedArmsFlight",
	DB_Piccolo = "CrossedArmsFlight",

	-- InfinityFloat (3)
	JJK_Gojo = "InfinityFloat",
	JJK_Gojo_Evo = "InfinityFloat",
	JJK_Gojo_Evo2 = "InfinityFloat",

	-- NikaFloat (1)
	OP_Luffy_Evo = "NikaFloat",

	-- PocketsGentleman (1)
	OP_Sanji = "PocketsGentleman",

	-- SwordsmanCool (12)
	OP_Zoro = "SwordsmanCool",
	OP_Zoro_Evo = "SwordsmanCool",
	OP_Law = "SwordsmanCool",
	OP_Law_Evo = "SwordsmanCool",
	OP_Shanks = "SwordsmanCool",
	OP_Shanks_Evo = "SwordsmanCool",
	DB_Trunks = "SwordsmanCool",
	DB_Trunks_Evo = "SwordsmanCool",
	JJK_Yuta = "SwordsmanCool",
	JJK_Yuta_Evo = "SwordsmanCool",
	JJK_Miwa = "SwordsmanCool",
	JJK_Miwa_Evo = "SwordsmanCool",

	-- MartialNatural (5)
	JJK_Yuji = "MartialNatural",
	JJK_Yuji_Evo = "MartialNatural",
	JJK_Yuji_Evo2 = "MartialNatural",
	DB_Krillin = "MartialNatural",
	DB_Yamcha = "MartialNatural",

	-- CurseKingSwagger (2)
	JJK_Sukuna = "CurseKingSwagger",
	JJK_Sukuna_Evo = "CurseKingSwagger",

	-- YonkoHeavy (5)
	OP_Kaido = "YonkoHeavy",
	OP_Kaido_Evo = "YonkoHeavy",
	OP_Roger_Craft = "YonkoHeavy",
	DB_Broly = "YonkoHeavy",
	JJK_Panda = "YonkoHeavy",

	-- PirateEnergetic (4)
	OP_Luffy = "PirateEnergetic",
	OP_Nami = "PirateEnergetic",
	OP_Usopp = "PirateEnergetic",
	OP_Chopper = "PirateEnergetic",

	-- AthleticFighter (1)
	JJK_Nanami = "AthleticFighter",

	-- AssassinDash (1)
	JJK_Toji_Craft = "AssassinDash",

	-- SorcererComposed (5)
	JJK_Megumi = "SorcererComposed",
	JJK_Megumi_Evo = "SorcererComposed",
	JJK_Nobara = "SorcererComposed",
	JJK_Nobara_Evo = "SorcererComposed",
	JJK_Inumaki = "SorcererComposed",
}

local IDENTITY_POSE: R15PoseTransforms = {
	Root = CFrame.identity,
	Waist = CFrame.identity,
	Neck = CFrame.identity,
	LeftShoulder = CFrame.identity,
	RightShoulder = CFrame.identity,
	LeftElbow = CFrame.identity,
	RightElbow = CFrame.identity,
	LeftWrist = CFrame.identity,
	RightWrist = CFrame.identity,
	LeftHip = CFrame.identity,
	RightHip = CFrame.identity,
	LeftKnee = CFrame.identity,
	RightKnee = CFrame.identity,
	LeftAnkle = CFrame.identity,
	RightAnkle = CFrame.identity,
}

UnitCombatMotion.IDENTITY_POSE = IDENTITY_POSE

-- ============================================================================
-- MATH & POSE BLENDING HELPERS
-- ============================================================================
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function smootherStep(u: number): number
	local c = clamp01(u)
	return c * c * c * (c * (c * 6 - 15) + 10)
end

local function subProgress(t: number, t0: number, t1: number): number
	if t1 <= t0 then
		return if t >= t1 then 1 else 0
	end
	return clamp01((t - t0) / (t1 - t0))
end

local function easeOutCubic(u: number): number
	local x = 1 - clamp01(u)
	return 1 - x * x * x
end

local function easeInOutSine(u: number): number
	return 0.5 - 0.5 * math.cos(clamp01(u) * math.pi)
end

local function easeOutBack(u: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	local x = clamp01(u) - 1
	return 1 + c3 * x * x * x + c1 * x * x
end

local function radCF(px: number, py: number, pz: number): CFrame
	return CFrame.Angles(math.rad(px), math.rad(py), math.rad(pz))
end

type JointVectorTable = {
	RootPos: Vector3?,
	Root: Vector3?,
	Waist: Vector3?,
	Neck: Vector3?,
	LeftShoulder: Vector3?,
	RightShoulder: Vector3?,
	LeftElbow: Vector3?,
	RightElbow: Vector3?,
	LeftWrist: Vector3?,
	RightWrist: Vector3?,
	LeftHip: Vector3?,
	RightHip: Vector3?,
	LeftKnee: Vector3?,
	RightKnee: Vector3?,
	LeftAnkle: Vector3?,
	RightAnkle: Vector3?,
}

local function buildPoseFromDeg(t: JointVectorTable): R15PoseTransforms
	local rootRot = t.Root or Vector3.zero
	local rootPos = t.RootPos or Vector3.zero
	local waist = t.Waist or Vector3.zero
	local neck = t.Neck or Vector3.zero
	local lSh = t.LeftShoulder or Vector3.zero
	local rSh = t.RightShoulder or Vector3.zero
	local lEl = t.LeftElbow or Vector3.zero
	local rEl = t.RightElbow or Vector3.zero
	local lWr = t.LeftWrist or Vector3.zero
	local rWr = t.RightWrist or Vector3.zero
	local lHp = t.LeftHip or Vector3.zero
	local rHp = t.RightHip or Vector3.zero
	local lKn = t.LeftKnee or Vector3.zero
	local rKn = t.RightKnee or Vector3.zero
	local lAn = t.LeftAnkle or Vector3.zero
	local rAn = t.RightAnkle or Vector3.zero

	return {
		Root = CFrame.new(rootPos) * radCF(rootRot.X, rootRot.Y, rootRot.Z),
		Waist = radCF(waist.X, waist.Y, waist.Z),
		Neck = radCF(neck.X, neck.Y, neck.Z),
		LeftShoulder = radCF(lSh.X, lSh.Y, lSh.Z),
		RightShoulder = radCF(rSh.X, rSh.Y, rSh.Z),
		LeftElbow = radCF(lEl.X, lEl.Y, lEl.Z),
		RightElbow = radCF(rEl.X, rEl.Y, rEl.Z),
		LeftWrist = radCF(lWr.X, lWr.Y, lWr.Z),
		RightWrist = radCF(rWr.X, rWr.Y, rWr.Z),
		LeftHip = radCF(lHp.X, lHp.Y, lHp.Z),
		RightHip = radCF(rHp.X, rHp.Y, rHp.Z),
		LeftKnee = radCF(lKn.X, lKn.Y, lKn.Z),
		RightKnee = radCF(rKn.X, rKn.Y, rKn.Z),
		LeftAnkle = radCF(lAn.X, lAn.Y, lAn.Z),
		RightAnkle = radCF(rAn.X, rAn.Y, rAn.Z),
	}
end

local function lerpPose(a: R15PoseTransforms, b: R15PoseTransforms, alpha: number): R15PoseTransforms
	local u = clamp01(alpha)
	if u <= 0.001 then
		return a
	elseif u >= 0.999 then
		return b
	end
	return {
		Root = a.Root:Lerp(b.Root, u),
		Waist = a.Waist:Lerp(b.Waist, u),
		Neck = a.Neck:Lerp(b.Neck, u),
		LeftShoulder = a.LeftShoulder:Lerp(b.LeftShoulder, u),
		RightShoulder = a.RightShoulder:Lerp(b.RightShoulder, u),
		LeftElbow = a.LeftElbow:Lerp(b.LeftElbow, u),
		RightElbow = a.RightElbow:Lerp(b.RightElbow, u),
		LeftWrist = a.LeftWrist:Lerp(b.LeftWrist, u),
		RightWrist = a.RightWrist:Lerp(b.RightWrist, u),
		LeftHip = a.LeftHip:Lerp(b.LeftHip, u),
		RightHip = a.RightHip:Lerp(b.RightHip, u),
		LeftKnee = a.LeftKnee:Lerp(b.LeftKnee, u),
		RightKnee = a.RightKnee:Lerp(b.RightKnee, u),
		LeftAnkle = a.LeftAnkle:Lerp(b.LeftAnkle, u),
		RightAnkle = a.RightAnkle:Lerp(b.RightAnkle, u),
	}
end

--- Resolves a unit's procedural AttackStyle and anime MoveStyle (covering all 50 units).
function UnitCombatMotion.GetUnitStyles(unitId: string): (AttackStyle, MoveStyle)
	local atk: AttackStyle = ATTACK_STYLE_BY_UNIT[unitId] or "Martial"
	local mov: MoveStyle = MOVE_STYLE_BY_UNIT[unitId] or "MartialNatural"
	return atk, mov
end

--- Computes continuous stride frequency (rad/s) for monotonic phase integration.
function UnitCombatMotion.ComputeStrideFreq(unitId: string, speed: number): number
	local mov: MoveStyle = MOVE_STYLE_BY_UNIT[unitId] or "MartialNatural"
	if mov == "YonkoHeavy" then
		return math.clamp(6.8 + speed * 0.22, 6.8, 11.5)
	elseif mov == "AssassinDash" or mov == "SwordsmanCool" or mov == "PocketsGentleman" then
		return math.clamp(8.5 + speed * 0.30, 8.5, 16.0)
	end
	return math.clamp(7.8 + speed * 0.27, 7.8, 14.5)
end

-- ============================================================================
-- CALM ANIME IDLE POSES (1.8-2.1 RAD/S BREATHING + CHARACTER-SPECIFIC POISE)
-- ============================================================================
local function computeCombatIdlePose(
	_attackStyle: AttackStyle,
	moveStyle: MoveStyle,
	elapsed: number,
	phaseOffset: number
): (R15PoseTransforms, number)
	local t = elapsed + phaseOffset
	local breath = math.sin(t * 1.9)
	local sway = math.sin(t * 1.05)
	local glance = math.sin(t * 0.72) * 4.2

	if moveStyle == "CrossedArmsFlight" then
		-- Vegeta / Piccolo: proud upright float with arms folded across upper chest
		local hoverY = 0.44 + breath * 0.11
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.02, 0),
			Root = Vector3.new(2 + breath * 1.0, 7 + sway * 1.2, 0),
			Waist = Vector3.new(1 + breath * 1.2, 6 - sway * 1.0, 0),
			Neck = Vector3.new(-3 - breath * 1.0, -12 + glance, 0),
			LeftShoulder = Vector3.new(26 + breath * 1.2, -54, 16),
			RightShoulder = Vector3.new(20 + breath * 1.0, 56, -16),
			LeftElbow = Vector3.new(84, 0, 0),
			RightElbow = Vector3.new(80, 0, 0),
			LeftWrist = Vector3.new(0, 0, 8),
			RightWrist = Vector3.new(0, 0, -8),
			LeftHip = Vector3.new(16 + breath * 1.6, 4, -4),
			RightHip = Vector3.new(-4 - breath * 1.2, -4, 4),
			LeftKnee = Vector3.new(-36 - breath * 1.6, 0, 0),
			RightKnee = Vector3.new(-12, 0, 0),
			LeftAnkle = Vector3.new(-22, 0, 0),
			RightAnkle = Vector3.new(-18, 0, 0),
		})
		return pose, hoverY
	elseif moveStyle == "InfinityFloat" then
		-- Gojo: effortless levitation, calm head tilt, one knee raised, casual chin-poised hand
		local hoverY = 0.46 + breath * 0.11
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.02, 0),
			Root = Vector3.new(-2 + breath * 1.2, 8 + sway * 1.4, -2),
			Waist = Vector3.new(-1 + breath * 1.6, 6 - sway * 1.2, 0),
			Neck = Vector3.new(3 - breath * 1.2, -14 + glance, 3),
			LeftShoulder = Vector3.new(4 + breath * 1.8, 6, -12),
			RightShoulder = Vector3.new(26 + breath * 1.8, 12, 8),
			LeftElbow = Vector3.new(18 + breath * 1.2, 0, 0),
			RightElbow = Vector3.new(52 + breath * 1.6, 0, 0),
			LeftWrist = Vector3.new(-4, 6, 0),
			RightWrist = Vector3.new(-10, 16, 0),
			LeftHip = Vector3.new(22 + breath * 1.8, 5, -4),
			RightHip = Vector3.new(-4 - breath * 1.4, -4, 4),
			LeftKnee = Vector3.new(-42 - breath * 1.8, 0, 0),
			RightKnee = Vector3.new(-10 + breath * 1.0, 0, 0),
			LeftAnkle = Vector3.new(-24, 0, 0),
			RightAnkle = Vector3.new(-18, 0, 0),
		})
		return pose, hoverY
	elseif moveStyle == "NikaFloat" then
		-- Luffy Gear 5: buoyant, carefree aerial poise with bright open stance
		local hoverWave = math.sin(t * 2.05)
		local hoverY = 0.46 + hoverWave * 0.15
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, hoverWave * 0.03, 0),
			Root = Vector3.new(3 + hoverWave * 1.5, -6 + sway * 2.0, 0),
			Waist = Vector3.new(3 + hoverWave * 1.8, 8 - sway * 1.5, 0),
			Neck = Vector3.new(-2 - hoverWave * 1.2, -4 + glance, 2),
			LeftShoulder = Vector3.new(12 + hoverWave * 2.6, -6, -18),
			RightShoulder = Vector3.new(16 - hoverWave * 2.2, 6, 18),
			LeftElbow = Vector3.new(28 + hoverWave * 2.0, 0, 0),
			RightElbow = Vector3.new(32 - hoverWave * 2.0, 0, 0),
			LeftWrist = Vector3.new(-6, 8, 4),
			RightWrist = Vector3.new(-6, -8, -4),
			LeftHip = Vector3.new(28 + hoverWave * 2.0, 8, -7),
			RightHip = Vector3.new(4 - hoverWave * 1.5, -4, 6),
			LeftKnee = Vector3.new(-54 - hoverWave * 2.0, 0, 0),
			RightKnee = Vector3.new(-14 + hoverWave * 1.2, 0, 0),
			LeftAnkle = Vector3.new(-24, 0, 0),
			RightAnkle = Vector3.new(-20, 0, 0),
		})
		return pose, hoverY
	elseif moveStyle == "DBZFlight" then
		-- Goku / Gohan / Vegito: serene ki hover, fists relaxed low beside hips
		local hoverY = 0.42 + breath * 0.11
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.02, 0),
			Root = Vector3.new(-3 + breath * 1.2, 8 + sway * 1.2, 0),
			Waist = Vector3.new(-1 + breath * 1.5, 7 - sway * 1.2, 0),
			Neck = Vector3.new(3 - breath * 1.2, -14 + glance, 0),
			LeftShoulder = Vector3.new(12 + breath * 1.8, 8, -14),
			RightShoulder = Vector3.new(8 - breath * 1.6, -6, 15),
			LeftElbow = Vector3.new(32 + breath * 1.6, 0, 0),
			RightElbow = Vector3.new(26 - breath * 1.4, 0, 0),
			LeftWrist = Vector3.new(0, 6, 4),
			RightWrist = Vector3.new(0, -6, -4),
			LeftHip = Vector3.new(16 + breath * 1.6, 4, -4),
			RightHip = Vector3.new(-4 - breath * 1.2, -4, 4),
			LeftKnee = Vector3.new(-34 - breath * 1.6, 0, 0),
			RightKnee = Vector3.new(-10, 0, 0),
			LeftAnkle = Vector3.new(-22, 0, 0),
			RightAnkle = Vector3.new(-18, 0, 0),
		})
		return pose, hoverY
	elseif moveStyle == "PocketsGentleman" then
		-- Sanji: cool hands-in-pockets gentleman silhouette, calm planted legs
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.015, 0),
			Root = Vector3.new(-1 + breath * 0.8, -10 + sway * 1.0, 0),
			Waist = Vector3.new(-1 + breath * 1.0, -8 - sway * 0.8, 0),
			Neck = Vector3.new(2 - breath * 0.9, 17 + glance, 1.5),
			LeftShoulder = Vector3.new(-14 + breath * 1.0, -10, -10),
			RightShoulder = Vector3.new(-14 - breath * 1.0, 10, 10),
			LeftElbow = Vector3.new(36 + breath * 0.8, 0, 0),
			RightElbow = Vector3.new(36 - breath * 0.8, 0, 0),
			LeftWrist = Vector3.new(0, 0, 10),
			RightWrist = Vector3.new(0, 0, -10),
			LeftHip = Vector3.new(8 + breath * 0.6, 5, -4),
			RightHip = Vector3.new(-7 - breath * 0.6, -5, 4),
			LeftKnee = Vector3.new(-7 - breath * 0.6, 0, 0),
			RightKnee = Vector3.new(-6 + breath * 0.6, 0, 0),
			LeftAnkle = Vector3.new(2, 0, 0),
			RightAnkle = Vector3.new(-2, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "SwordsmanCool" then
		-- Zoro / Law / Shanks / Trunks / Yuta / Miwa: composed hilt-ready poise
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.016, 0),
			Root = Vector3.new(-2 + breath * 0.9, 12 + sway * 1.0, 0),
			Waist = Vector3.new(-1 + breath * 1.2, 10 - sway * 0.9, 0),
			Neck = Vector3.new(2 - breath * 1.0, -20 + glance, 0),
			LeftShoulder = Vector3.new(14 + breath * 1.6, 8, -8),
			RightShoulder = Vector3.new(8 + breath * 1.2, -8, 10),
			LeftElbow = Vector3.new(38 + breath * 1.4, 0, 0),
			RightElbow = Vector3.new(30 + breath * 1.0, 0, 0),
			LeftWrist = Vector3.new(4, 6, 0),
			RightWrist = Vector3.new(-8, -8, -4),
			LeftHip = Vector3.new(9 + breath * 0.6, 6, -5),
			RightHip = Vector3.new(-8 - breath * 0.6, -6, 5),
			LeftKnee = Vector3.new(-8 - breath * 0.6, 0, 0),
			RightKnee = Vector3.new(-7 + breath * 0.6, 0, 0),
			LeftAnkle = Vector3.new(2, 0, 0),
			RightAnkle = Vector3.new(-2, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "CurseKingSwagger" then
		-- Sukuna: relaxed predatory dominance, chin slightly lifted, loose heavy swagger
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.016, 0),
			Root = Vector3.new(2 + breath * 1.0, -12 + sway * 1.2, 0),
			Waist = Vector3.new(2 + breath * 1.4, -10 - sway * 1.0, 0),
			Neck = Vector3.new(-3 - breath * 0.9, 20 + glance, -3),
			LeftShoulder = Vector3.new(4 + breath * 1.6, 0, -13),
			RightShoulder = Vector3.new(18 + breath * 1.6, 14, 14),
			LeftElbow = Vector3.new(18 + breath * 1.2, 0, 0),
			RightElbow = Vector3.new(40 + breath * 1.4, 0, 0),
			LeftWrist = Vector3.new(0, 4, 4),
			RightWrist = Vector3.new(-6, 12, -4),
			LeftHip = Vector3.new(8 + breath * 0.6, 7, -6),
			RightHip = Vector3.new(-8 - breath * 0.6, -7, 6),
			LeftKnee = Vector3.new(-8 - breath * 0.6, 0, 0),
			RightKnee = Vector3.new(-7 + breath * 0.6, 0, 0),
			LeftAnkle = Vector3.new(2, 0, 0),
			RightAnkle = Vector3.new(-2, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "YonkoHeavy" then
		-- Kaido / Roger / Broly / Panda: broad imposing grounded mountain stance
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.015, 0),
			Root = Vector3.new(-2 + breath * 0.9, 6 + sway * 0.8, 0),
			Waist = Vector3.new(-2 + breath * 1.3, 6 - sway * 0.8, 0),
			Neck = Vector3.new(3 - breath * 0.9, -11 + glance * 0.8, 0),
			LeftShoulder = Vector3.new(6 + breath * 1.3, 0, -16),
			RightShoulder = Vector3.new(6 + breath * 1.3, 0, 16),
			LeftElbow = Vector3.new(22 + breath * 1.0, 0, 0),
			RightElbow = Vector3.new(22 + breath * 1.0, 0, 0),
			LeftWrist = Vector3.new(0, 6, 4),
			RightWrist = Vector3.new(0, -6, -4),
			LeftHip = Vector3.new(6 + breath * 0.5, 8, -8),
			RightHip = Vector3.new(-6 - breath * 0.5, -8, 8),
			LeftKnee = Vector3.new(-7 - breath * 0.5, 0, 0),
			RightKnee = Vector3.new(-7 + breath * 0.5, 0, 0),
			LeftAnkle = Vector3.new(2, 0, 0),
			RightAnkle = Vector3.new(-2, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "PirateEnergetic" then
		-- Luffy / Nami / Usopp / Chopper: bright, relaxed heroic stance
		local upbeat = math.sin(t * 2.05)
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, upbeat * 0.018, 0),
			Root = Vector3.new(-1 + upbeat * 1.1, 8 + sway * 1.3, 0),
			Waist = Vector3.new(0 + upbeat * 1.4, 7 - sway * 1.0, 0),
			Neck = Vector3.new(1 - upbeat * 1.0, -14 + glance, 2),
			LeftShoulder = Vector3.new(8 + upbeat * 1.5, -6, -13),
			RightShoulder = Vector3.new(12 - upbeat * 1.8, 6, 12),
			LeftElbow = Vector3.new(36 + upbeat * 1.2, 0, 0),
			RightElbow = Vector3.new(26 - upbeat * 1.2, 0, 0),
			LeftWrist = Vector3.new(4, 6, 6),
			RightWrist = Vector3.new(0, -6, -4),
			LeftHip = Vector3.new(8 + upbeat * 0.6, 6, -5),
			RightHip = Vector3.new(-7 - upbeat * 0.6, -6, 5),
			LeftKnee = Vector3.new(-8 - upbeat * 0.6, 0, 0),
			RightKnee = Vector3.new(-7 + upbeat * 0.6, 0, 0),
			LeftAnkle = Vector3.new(2, 0, 0),
			RightAnkle = Vector3.new(-2, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "AssassinDash" then
		-- Toji: coiled predatory stance, loose heavy arms hanging agilely
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.015, 0),
			Root = Vector3.new(-4 + breath * 0.9, 10 + sway * 1.0, 0),
			Waist = Vector3.new(-2 + breath * 1.2, 8 - sway * 0.9, 0),
			Neck = Vector3.new(5 - breath * 0.9, -18 + glance, 0),
			LeftShoulder = Vector3.new(-4 + breath * 1.3, 6, -12),
			RightShoulder = Vector3.new(10 - breath * 1.3, -10, 12),
			LeftElbow = Vector3.new(16 + breath * 1.0, 0, 0),
			RightElbow = Vector3.new(28 + breath * 1.0, 0, 0),
			LeftWrist = Vector3.new(0, 4, 0),
			RightWrist = Vector3.new(-6, -8, -4),
			LeftHip = Vector3.new(10 + breath * 0.6, 6, -6),
			RightHip = Vector3.new(-9 - breath * 0.6, -6, 6),
			LeftKnee = Vector3.new(-10 - breath * 0.6, 0, 0),
			RightKnee = Vector3.new(-8 + breath * 0.6, 0, 0),
			LeftAnkle = Vector3.new(3, 0, 0),
			RightAnkle = Vector3.new(-3, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "AthleticFighter" then
		-- Nanami: crisp disciplined pro fighter stance
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.015, 0),
			Root = Vector3.new(-2 + breath * 0.9, 8 + sway * 1.0, 0),
			Waist = Vector3.new(-1 + breath * 1.2, 8 - sway * 0.8, 0),
			Neck = Vector3.new(2 - breath * 0.9, -15 + glance, 0),
			LeftShoulder = Vector3.new(18 + breath * 1.6, 12, -10),
			RightShoulder = Vector3.new(12 - breath * 1.4, -8, 12),
			LeftElbow = Vector3.new(44 + breath * 1.3, 0, 0),
			RightElbow = Vector3.new(32 - breath * 1.2, 0, 0),
			LeftWrist = Vector3.new(4, 6, 0),
			RightWrist = Vector3.new(0, -6, 0),
			LeftHip = Vector3.new(8 + breath * 0.6, 5, -5),
			RightHip = Vector3.new(-7 - breath * 0.6, -5, 5),
			LeftKnee = Vector3.new(-8 - breath * 0.6, 0, 0),
			RightKnee = Vector3.new(-7 + breath * 0.6, 0, 0),
			LeftAnkle = Vector3.new(2, 0, 0),
			RightAnkle = Vector3.new(-2, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "SorcererComposed" then
		-- Megumi / Nobara / Inumaki: poised calm sorcerer stance
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, breath * 0.016, 0),
			Root = Vector3.new(-1 + breath * 0.9, 8 + sway * 1.0, 0),
			Waist = Vector3.new(0 + breath * 1.3, 7 - sway * 0.9, 0),
			Neck = Vector3.new(1 - breath * 1.0, -14 + glance, 1),
			LeftShoulder = Vector3.new(18 + breath * 1.6, 12, -10),
			RightShoulder = Vector3.new(6 - breath * 1.4, -6, 11),
			LeftElbow = Vector3.new(42 + breath * 1.3, 0, 0),
			RightElbow = Vector3.new(22 - breath * 1.1, 0, 0),
			LeftWrist = Vector3.new(-6, 8, 4),
			RightWrist = Vector3.new(2, 0, -2),
			LeftHip = Vector3.new(7 + breath * 0.6, 5, -4),
			RightHip = Vector3.new(-6 - breath * 0.6, -5, 4),
			LeftKnee = Vector3.new(-7 - breath * 0.6, 0, 0),
			RightKnee = Vector3.new(-6 + breath * 0.6, 0, 0),
			LeftAnkle = Vector3.new(2, 0, 0),
			RightAnkle = Vector3.new(-2, 0, 0),
		})
		return pose, 0
	end

	-- MartialNatural (Yuji, Krillin, Yamcha): relaxed calm hands near belt, steady grounded poise
	local pose = buildPoseFromDeg({
		RootPos = Vector3.new(0, breath * 0.016, 0),
		Root = Vector3.new(-2 + breath * 1.0, 7 + sway * 1.0, 0),
		Waist = Vector3.new(-1 + breath * 1.3, 7 - sway * 1.0, 0),
		Neck = Vector3.new(2 - breath * 1.0, -13 + glance, 0),
		LeftShoulder = Vector3.new(10 + breath * 1.8, 4, -9 - breath * 0.8),
		RightShoulder = Vector3.new(6 - breath * 1.5, -6, 10 + breath * 0.8),
		LeftElbow = Vector3.new(26 + breath * 1.5, 0, 0),
		RightElbow = Vector3.new(20 + breath * 1.3, 0, 0),
		LeftWrist = Vector3.new(2, 6, 0),
		RightWrist = Vector3.new(2, -6, 0),
		LeftHip = Vector3.new(8 + breath * 0.6, 5, -5),
		RightHip = Vector3.new(-7 - breath * 0.6, -5, 5),
		LeftKnee = Vector3.new(-8 - breath * 0.6, 0, 0),
		RightKnee = Vector3.new(-7 + breath * 0.6, 0, 0),
		LeftAnkle = Vector3.new(2, 0, 0),
		RightAnkle = Vector3.new(-2, 0, 0),
	})
	return pose, 0
end

-- ============================================================================
-- CONTINUOUS STRIDE LOCOMOTION POSES (ZERO WOBBLE + STYLE-SPECIFIC CADENCE)
-- ============================================================================
local function computeMovePose(
	moveStyle: MoveStyle,
	moveAlpha: number,
	elapsed: number,
	phaseOffset: number,
	stridePhase: number,
	smoothedYawVel: number
): (R15PoseTransforms, number)
	local lookYaw = math.clamp(-smoothedYawVel * 2.2, -8, 8)
	local yawMag = math.max(0, math.abs(smoothedYawVel) - 0.8)
	local airBankDeg = math.sign(smoothedYawVel) * math.clamp(yawMag * 2.2, 0, 5) * moveAlpha

	if moveStyle == "CrossedArmsFlight" then
		local t = elapsed + phaseOffset
		local glideWave = math.sin(t * 2.4)
		local hoverY = 0.56 + 0.34 * moveAlpha + glideWave * 0.09
		local leanPitch = 14 + 8 * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, glideWave * 0.025, 0),
			Root = Vector3.new(-leanPitch, 0, airBankDeg),
			Waist = Vector3.new(-6 * moveAlpha, glideWave * 2.5, 0),
			Neck = Vector3.new(leanPitch * 0.72, lookYaw, -airBankDeg * 0.35),
			LeftShoulder = Vector3.new(26, -54, 16),
			RightShoulder = Vector3.new(20, 56, -16),
			LeftElbow = Vector3.new(84, 0, 0),
			RightElbow = Vector3.new(80, 0, 0),
			LeftWrist = Vector3.new(0, 0, 8),
			RightWrist = Vector3.new(0, 0, -8),
			LeftHip = Vector3.new(10 - 20 * moveAlpha + glideWave * 2.5, 4, -4),
			RightHip = Vector3.new(-8 - 16 * moveAlpha - glideWave * 2.5, -4, 4),
			LeftKnee = Vector3.new(-40, 0, 0),
			RightKnee = Vector3.new(-20, 0, 0),
			LeftAnkle = Vector3.new(-28, 0, 0),
			RightAnkle = Vector3.new(-26, 0, 0),
		})
		return pose, hoverY
	elseif moveStyle == "InfinityFloat" then
		local t = elapsed + phaseOffset
		local glideWave = math.sin(t * 2.2)
		local hoverY = 0.54 + 0.34 * moveAlpha + glideWave * 0.09
		local leanPitch = 10 + 7 * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, glideWave * 0.025, 0),
			Root = Vector3.new(-leanPitch, 4, airBankDeg - 2),
			Waist = Vector3.new(-5 * moveAlpha, glideWave * 2.2, 0),
			Neck = Vector3.new(leanPitch * 0.72, -8 + lookYaw, 2 - airBankDeg * 0.35),
			LeftShoulder = Vector3.new(-10 - 12 * moveAlpha + glideWave * 2.5, 4, -14),
			RightShoulder = Vector3.new(24 - 8 * moveAlpha - glideWave * 2.0, 12, 10),
			LeftElbow = Vector3.new(20, 0, 0),
			RightElbow = Vector3.new(48, 0, 0),
			LeftWrist = Vector3.new(-6, 0, 0),
			RightWrist = Vector3.new(-10, 14, 0),
			LeftHip = Vector3.new(14 - 22 * moveAlpha + glideWave * 3.0, 4, -4),
			RightHip = Vector3.new(-8 - 18 * moveAlpha - glideWave * 2.5, -4, 4),
			LeftKnee = Vector3.new(-42, 0, 0),
			RightKnee = Vector3.new(-18, 0, 0),
			LeftAnkle = Vector3.new(-28, 0, 0),
			RightAnkle = Vector3.new(-26, 0, 0),
		})
		return pose, hoverY
	elseif moveStyle == "DBZFlight" then
		local t = elapsed + phaseOffset
		local glideWave = math.sin(t * 2.6)
		local hoverY = 0.56 + 0.38 * moveAlpha + glideWave * 0.10
		local leanPitch = 15 + 10 * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, glideWave * 0.03, 0),
			Root = Vector3.new(-leanPitch, 0, airBankDeg),
			Waist = Vector3.new(-7 * moveAlpha, glideWave * 2.5, 0),
			Neck = Vector3.new(leanPitch * 0.75, lookYaw, -airBankDeg * 0.35),
			LeftShoulder = Vector3.new(-18 - 14 * moveAlpha + glideWave * 3, 0, -16 - 4 * moveAlpha),
			RightShoulder = Vector3.new(-22 - 14 * moveAlpha - glideWave * 3, 0, 16 + 4 * moveAlpha),
			LeftElbow = Vector3.new(20 + glideWave * 2.5, 0, 0),
			RightElbow = Vector3.new(24 - glideWave * 2.5, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightWrist = Vector3.new(-8, 0, 0),
			LeftHip = Vector3.new(10 - 20 * moveAlpha + glideWave * 3, 4, -4),
			RightHip = Vector3.new(-8 - 18 * moveAlpha - glideWave * 3, -4, 4),
			LeftKnee = Vector3.new(-38, 0, 0),
			RightKnee = Vector3.new(-18, 0, 0),
			LeftAnkle = Vector3.new(-28, 0, 0),
			RightAnkle = Vector3.new(-26, 0, 0),
		})
		return pose, hoverY
	end

	-- Monotonically integrated stride cycle (zero phase discontinuities when speed changes)
	local sinP = math.sin(stridePhase)
	local cosP = math.cos(stridePhase)

	if moveStyle == "NikaFloat" then
		-- Playful floating Gear 5 sky-run, strictly zero roll wobble
		local hoverY = 0.52 + 0.22 * moveAlpha + math.abs(cosP) * 0.08 * moveAlpha
		local lean = 10 * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, math.abs(cosP) * 0.06 * moveAlpha, 0),
			Root = Vector3.new(-lean, sinP * 3 * moveAlpha, 0),
			Waist = Vector3.new(-4 * moveAlpha, -sinP * 9 * moveAlpha, 0),
			Neck = Vector3.new(lean * 0.8, sinP * 4 * moveAlpha + lookYaw, 0),
			LeftShoulder = Vector3.new(-sinP * 42 * moveAlpha, 0, -16),
			RightShoulder = Vector3.new(sinP * 42 * moveAlpha, 0, 16),
			LeftElbow = Vector3.new(34 + math.max(0, -sinP) * 24 * moveAlpha, 0, 0),
			RightElbow = Vector3.new(34 + math.max(0, sinP) * 24 * moveAlpha, 0, 0),
			LeftWrist = Vector3.zero,
			RightWrist = Vector3.zero,
			LeftHip = Vector3.new(sinP * 48 * moveAlpha, 4, -5),
			RightHip = Vector3.new(-sinP * 48 * moveAlpha, -4, 5),
			LeftKnee = Vector3.new(-18 - math.max(0, -sinP) * 56 * moveAlpha, 0, 0),
			RightKnee = Vector3.new(-18 - math.max(0, sinP) * 56 * moveAlpha, 0, 0),
			LeftAnkle = Vector3.new(sinP * 18 * moveAlpha - 14, 0, 0),
			RightAnkle = Vector3.new(-sinP * 18 * moveAlpha - 14, 0, 0),
		})
		return pose, hoverY
	end

	-- Grounded strides: ZERO artificial roll banking (bankDeg = 0), zero lateral root wobble
	local legAmp = (if moveStyle == "YonkoHeavy" then 38 elseif moveStyle == "AssassinDash" or moveStyle == "PocketsGentleman" then 54 else 48) * moveAlpha
	local kneeMax = (if moveStyle == "YonkoHeavy" then 46 elseif moveStyle == "AssassinDash" or moveStyle == "PocketsGentleman" then 68 else 60) * moveAlpha
	local lHipPitch = sinP * legAmp
	local rHipPitch = -sinP * legAmp
	local lKnee = -8 - math.max(0, -sinP) * kneeMax - math.max(0, cosP) * 10 * moveAlpha
	local rKnee = -8 - math.max(0, sinP) * kneeMax - math.max(0, -cosP) * 10 * moveAlpha
	local lAnkle = sinP * 20 * moveAlpha
	local rAnkle = -sinP * 20 * moveAlpha

	if moveStyle == "PocketsGentleman" then
		-- Sanji: hands tucked near trouser pockets, agile kick-ready lean
		local lean = 16 * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, math.abs(cosP) * 0.11 * moveAlpha, 0),
			Root = Vector3.new(-lean, sinP * 3 * moveAlpha, 0),
			Waist = Vector3.new(-6 * moveAlpha, -sinP * 8 * moveAlpha, 0),
			Neck = Vector3.new(lean + 2 * moveAlpha, sinP * 4 * moveAlpha + lookYaw, 0),
			LeftShoulder = Vector3.new(-22 * moveAlpha, -10, -12),
			RightShoulder = Vector3.new(-22 * moveAlpha, 10, 12),
			LeftElbow = Vector3.new(38, 0, 0),
			RightElbow = Vector3.new(38, 0, 0),
			LeftWrist = Vector3.new(0, 0, 10),
			RightWrist = Vector3.new(0, 0, -10),
			LeftHip = Vector3.new(lHipPitch, 0, -4),
			RightHip = Vector3.new(rHipPitch, 0, 4),
			LeftKnee = Vector3.new(lKnee, 0, 0),
			RightKnee = Vector3.new(rKnee, 0, 0),
			LeftAnkle = Vector3.new(lAnkle, 0, 0),
			RightAnkle = Vector3.new(rAnkle, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "SwordsmanCool" then
		-- Zoro / Law / Shanks / Trunks / Yuta / Miwa: right sword arm swept cleanly back, left arm balancing
		local lean = 15 * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, math.abs(cosP) * 0.12 * moveAlpha, 0),
			Root = Vector3.new(-lean, sinP * 3.5 * moveAlpha, 0),
			Waist = Vector3.new(-6 * moveAlpha, -sinP * 10 * moveAlpha, 0),
			Neck = Vector3.new(lean + 3 * moveAlpha, sinP * 4 * moveAlpha + lookYaw, 0),
			LeftShoulder = Vector3.new(-sinP * 42 * moveAlpha, 0, -12),
			RightShoulder = Vector3.new(-34 * moveAlpha + sinP * 6, -10, 18),
			LeftElbow = Vector3.new(32 + math.max(0, -sinP) * 26 * moveAlpha, 0, 0),
			RightElbow = Vector3.new(20, 0, 0),
			LeftWrist = Vector3.zero,
			RightWrist = Vector3.new(-10, -8, 0),
			LeftHip = Vector3.new(lHipPitch, 0, -4),
			RightHip = Vector3.new(rHipPitch, 0, 4),
			LeftKnee = Vector3.new(lKnee, 0, 0),
			RightKnee = Vector3.new(rKnee, 0, 0),
			LeftAnkle = Vector3.new(lAnkle, 0, 0),
			RightAnkle = Vector3.new(rAnkle, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "AssassinDash" then
		-- Toji: razor-sharp forward blitz with both arms swept low behind
		local lean = 19 * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, math.abs(cosP) * 0.12 * moveAlpha, 0),
			Root = Vector3.new(-lean, -sinP * 4 * moveAlpha, 0),
			Waist = Vector3.new(-8 * moveAlpha, sinP * 8 * moveAlpha, 0),
			Neck = Vector3.new(lean + 4 * moveAlpha, -sinP * 3 * moveAlpha + lookYaw, 0),
			LeftShoulder = Vector3.new(-36 * moveAlpha + sinP * 5, -8, -16),
			RightShoulder = Vector3.new(-36 * moveAlpha - sinP * 5, 8, 16),
			LeftElbow = Vector3.new(14, 0, 0),
			RightElbow = Vector3.new(14, 0, 0),
			LeftWrist = Vector3.new(-10, 0, 0),
			RightWrist = Vector3.new(-10, 0, 0),
			LeftHip = Vector3.new(lHipPitch, 0, -4),
			RightHip = Vector3.new(rHipPitch, 0, 4),
			LeftKnee = Vector3.new(lKnee, 0, 0),
			RightKnee = Vector3.new(rKnee, 0, 0),
			LeftAnkle = Vector3.new(lAnkle, 0, 0),
			RightAnkle = Vector3.new(rAnkle, 0, 0),
		})
		return pose, 0
	elseif moveStyle == "YonkoHeavy" or moveStyle == "CurseKingSwagger" then
		-- Heavy/Predatory commanding grounded stride (strictly zero lateral roll wobble)
		local lean = (if moveStyle == "YonkoHeavy" then 8 else 10) * moveAlpha
		local pose = buildPoseFromDeg({
			RootPos = Vector3.new(0, math.abs(cosP) * 0.10 * moveAlpha, 0),
			Root = Vector3.new(-lean, sinP * 3.5 * moveAlpha, 0),
			Waist = Vector3.new(-5 * moveAlpha, -sinP * 10 * moveAlpha, 0),
			Neck = Vector3.new(lean + 2 * moveAlpha, sinP * 4 * moveAlpha + lookYaw, 0),
			LeftShoulder = Vector3.new(-sinP * 40 * moveAlpha, 0, -14),
			RightShoulder = Vector3.new(sinP * 40 * moveAlpha, 0, 14),
			LeftElbow = Vector3.new(26 + math.max(0, -sinP) * 20 * moveAlpha, 0, 0),
			RightElbow = Vector3.new(26 + math.max(0, sinP) * 20 * moveAlpha, 0, 0),
			LeftWrist = Vector3.zero,
			RightWrist = Vector3.zero,
			LeftHip = Vector3.new(lHipPitch, 0, -6),
			RightHip = Vector3.new(rHipPitch, 0, 6),
			LeftKnee = Vector3.new(lKnee, 0, 0),
			RightKnee = Vector3.new(rKnee, 0, 0),
			LeftAnkle = Vector3.new(lAnkle, 0, 0),
			RightAnkle = Vector3.new(rAnkle, 0, 0),
		})
		return pose, 0
	end

	-- MartialNatural / AthleticFighter / PirateEnergetic / SorcererComposed: crisp upright anime sprint
	local lean = 12 * moveAlpha
	local armSwing = sinP * 50 * moveAlpha
	local pose = buildPoseFromDeg({
		RootPos = Vector3.new(0, math.abs(cosP) * 0.12 * moveAlpha, 0),
		Root = Vector3.new(-lean, sinP * 3.5 * moveAlpha, 0),
		Waist = Vector3.new(-5 * moveAlpha, -sinP * 10 * moveAlpha, 0),
		Neck = Vector3.new(lean + 3 * moveAlpha, sinP * 5 * moveAlpha + lookYaw, 0),
		LeftShoulder = Vector3.new(-armSwing, 0, -10),
		RightShoulder = Vector3.new(armSwing, 0, 10),
		LeftElbow = Vector3.new(32 + math.max(0, -sinP) * 28 * moveAlpha, 0, 0),
		RightElbow = Vector3.new(32 + math.max(0, sinP) * 28 * moveAlpha, 0, 0),
		LeftWrist = Vector3.zero,
		RightWrist = Vector3.zero,
		LeftHip = Vector3.new(lHipPitch, 0, -4),
		RightHip = Vector3.new(rHipPitch, 0, 4),
		LeftKnee = Vector3.new(lKnee, 0, 0),
		RightKnee = Vector3.new(rKnee, 0, 0),
		LeftAnkle = Vector3.new(lAnkle, 0, 0),
		RightAnkle = Vector3.new(rAnkle, 0, 0),
	})
	return pose, 0
end

-- ============================================================================
-- 4-HIT ANIME BASIC ATTACK COMBO SYSTEM (0.38s/HIT, ANTICIPATION->SNAP->FOLLOW)
-- ============================================================================
type PhaseKeyframes = {
	Start: R15PoseTransforms,
	Windup: R15PoseTransforms,
	Strike: R15PoseTransforms,
	Recover: R15PoseTransforms,
	LungeMax: number,
	HoverPeak: number,
	SpinYawTotalDeg: number?,
}

local function evalThreePhaseCombo(
	cfg: PhaseKeyframes,
	t: number,
	baseIdle: R15PoseTransforms,
	baseHoverY: number
): (R15PoseTransforms, number, number, boolean)
	local pose: R15PoseTransforms
	local lungeZ: number
	local hoverY = baseHoverY
	local isSpin = cfg.SpinYawTotalDeg ~= nil

	if t < 0.22 then
		local u = easeOutCubic(subProgress(t, 0.00, 0.22))
		pose = lerpPose(cfg.Start, cfg.Windup, u)
		lungeZ = cfg.LungeMax * 0.15 * u
		if cfg.HoverPeak < 0 then
			hoverY = math.max(0, baseHoverY + cfg.HoverPeak * u)
		end
	elseif t < 0.48 then
		local u = easeOutBack(subProgress(t, 0.22, 0.48))
		pose = lerpPose(cfg.Windup, cfg.Strike, clamp01(u))
		lungeZ = cfg.LungeMax * (0.15 + 0.85 * clamp01(u))
		if cfg.HoverPeak > 0 then
			hoverY = baseHoverY + cfg.HoverPeak * clamp01(u)
		elseif cfg.HoverPeak < 0 then
			hoverY = baseHoverY + cfg.HoverPeak * (1 - clamp01(u))
		end
	else
		local u = easeInOutSine(subProgress(t, 0.48, 1.00))
		pose = lerpPose(cfg.Strike, cfg.Recover, u)
		-- Gentle hold then recover cleanly to Combat Idle at tail
		if t > 0.72 then
			local idleBlend = easeInOutSine(subProgress(t, 0.72, 1.00))
			pose = lerpPose(pose, baseIdle, idleBlend)
		end
		lungeZ = cfg.LungeMax * (1 - u)
		if cfg.HoverPeak > 0 then
			hoverY = baseHoverY + cfg.HoverPeak * (1 - u)
		end
	end

	-- Inject exact continuous spin rotation onto Root when hit uses 360/720 whirlwind
	if cfg.SpinYawTotalDeg then
		local spinU = easeInOutSine(subProgress(t, 0.12, 0.88))
		local spinCF = CFrame.Angles(0, math.rad(cfg.SpinYawTotalDeg * spinU), 0)
		pose.Root = pose.Root * spinCF
	end

	return pose, hoverY, lungeZ, isSpin
end

local function computeMartialCombo(
	stepIdx: number,
	t: number,
	baseIdle: R15PoseTransforms,
	baseHoverY: number
): (R15PoseTransforms, number, number, boolean)
	if stepIdx == 1 then
		-- Hit 1: Step-In Left Jab
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(-4, 18, 0),
				Waist = Vector3.new(-4, 16, 0),
				Neck = Vector3.new(5, -24, 0),
				LeftShoulder = Vector3.new(26, 22, -18),
				LeftElbow = Vector3.new(96, 0, 0),
				RightShoulder = Vector3.new(48, -14, 16),
				RightElbow = Vector3.new(95, 0, 0),
				LeftHip = Vector3.new(18, 8, -6),
				RightHip = Vector3.new(-16, -8, 6),
				LeftKnee = Vector3.new(-20, 0, 0),
				RightKnee = Vector3.new(-14, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(-12, -16, 0),
				Waist = Vector3.new(-10, -28, 0),
				Neck = Vector3.new(12, 34, 0),
				LeftShoulder = Vector3.new(94, 10, -6),
				LeftElbow = Vector3.new(6, 0, 0),
				LeftWrist = Vector3.new(0, 88, 0),
				RightShoulder = Vector3.new(50, -18, 16),
				RightElbow = Vector3.new(96, 0, 0),
				LeftHip = Vector3.new(32, 6, -6),
				RightHip = Vector3.new(-30, -8, 6),
				LeftKnee = Vector3.new(-32, 0, 0),
				RightKnee = Vector3.new(-12, 0, 0),
				LeftAnkle = Vector3.new(14, 0, 0),
				RightAnkle = Vector3.new(-18, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(-8, -8, 0),
				Waist = Vector3.new(-6, -12, 0),
				Neck = Vector3.new(8, 16, 0),
				LeftShoulder = Vector3.new(62, 10, -12),
				LeftElbow = Vector3.new(64, 0, 0),
				RightShoulder = Vector3.new(52, -14, 14),
				RightElbow = Vector3.new(90, 0, 0),
			}),
			LungeMax = 0.42,
			HoverPeak = 0,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 2 then
		-- Hit 2: Heavy Right Cross
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(-6, -18, 0),
				Waist = Vector3.new(-6, -24, 0),
				Neck = Vector3.new(8, 28, 0),
				LeftShoulder = Vector3.new(58, 14, -12),
				LeftElbow = Vector3.new(82, 0, 0),
				RightShoulder = Vector3.new(22, -26, 26),
				RightElbow = Vector3.new(98, 0, 0),
				LeftHip = Vector3.new(20, 6, -6),
				RightHip = Vector3.new(-22, -8, 6),
				LeftKnee = Vector3.new(-24, 0, 0),
				RightKnee = Vector3.new(-16, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(-14, 22, 0),
				Waist = Vector3.new(-12, 36, 0),
				Neck = Vector3.new(12, -44, 0),
				LeftShoulder = Vector3.new(-26, -18, -28),
				LeftElbow = Vector3.new(52, 0, 0),
				RightShoulder = Vector3.new(94, 22, 6),
				RightElbow = Vector3.new(12, 0, 0),
				RightWrist = Vector3.new(0, -88, 0),
				LeftHip = Vector3.new(-24, 6, -6),
				RightHip = Vector3.new(34, -8, 6),
				LeftKnee = Vector3.new(-14, 0, 0),
				RightKnee = Vector3.new(-32, 0, 0),
				RightAnkle = Vector3.new(14, 0, 0),
				LeftAnkle = Vector3.new(-18, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(-6, 10, 0),
				Waist = Vector3.new(-6, 16, 0),
				Neck = Vector3.new(8, -20, 0),
				RightShoulder = Vector3.new(60, 12, 12),
				RightElbow = Vector3.new(68, 0, 0),
				LeftShoulder = Vector3.new(44, 10, -14),
				LeftElbow = Vector3.new(74, 0, 0),
			}),
			LungeMax = 0.52,
			HoverPeak = 0,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 3 then
		-- Hit 3: Spinning High Roundhouse Kick
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(4, 24, 12),
				Waist = Vector3.new(8, 12, -10),
				Neck = Vector3.new(-4, -24, 0),
				LeftShoulder = Vector3.new(26, 0, -48),
				RightShoulder = Vector3.new(22, 0, 46),
				LeftElbow = Vector3.new(34, 0, 0),
				RightElbow = Vector3.new(38, 0, 0),
				LeftHip = Vector3.new(8, 0, -6),
				RightHip = Vector3.new(52, -16, 18),
				LeftKnee = Vector3.new(-18, 0, 0),
				RightKnee = Vector3.new(-72, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(14, 0, 22),
				Waist = Vector3.new(14, -18, -22),
				Neck = Vector3.new(-8, 18, 6),
				LeftShoulder = Vector3.new(18, 0, -62),
				RightShoulder = Vector3.new(18, 0, 58),
				LeftElbow = Vector3.new(22, 0, 0),
				RightElbow = Vector3.new(24, 0, 0),
				LeftHip = Vector3.new(-10, 0, -6),
				RightHip = Vector3.new(88, 18, 38),
				LeftKnee = Vector3.new(-12, 0, 0),
				RightKnee = Vector3.new(-4, 0, 0),
				RightAnkle = Vector3.new(-35, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(4, 0, 8),
				Waist = Vector3.new(4, 0, -6),
				LeftShoulder = Vector3.new(30, 0, -24),
				RightShoulder = Vector3.new(30, 0, 24),
				RightHip = Vector3.new(26, 0, 12),
				RightKnee = Vector3.new(-28, 0, 0),
			}),
			LungeMax = 0.58,
			HoverPeak = 0.25,
			SpinYawTotalDeg = 360,
		}, t, baseIdle, baseHoverY)
	end

	-- Hit 4 (Finisher): Rising Dragon Uppercut
	return evalThreePhaseCombo({
		Start = baseIdle,
		Windup = buildPoseFromDeg({
			RootPos = Vector3.new(0, -0.22, 0),
			Root = Vector3.new(-14, -14, 0),
			Waist = Vector3.new(-14, -22, 0),
			Neck = Vector3.new(18, 28, 0),
			LeftShoulder = Vector3.new(36, 12, -20),
			LeftElbow = Vector3.new(78, 0, 0),
			RightShoulder = Vector3.new(-22, -22, 22),
			RightElbow = Vector3.new(104, 0, 0),
			LeftHip = Vector3.new(38, 6, -8),
			RightHip = Vector3.new(34, -8, 8),
			LeftKnee = Vector3.new(-52, 0, 0),
			RightKnee = Vector3.new(-48, 0, 0),
		}),
		Strike = buildPoseFromDeg({
			Root = Vector3.new(12, 16, 0),
			Waist = Vector3.new(12, 26, 0),
			Neck = Vector3.new(-10, -32, 0),
			LeftShoulder = Vector3.new(-28, -10, -34),
			LeftElbow = Vector3.new(44, 0, 0),
			RightShoulder = Vector3.new(146, -12, 10),
			RightElbow = Vector3.new(22, 0, 0),
			RightWrist = Vector3.new(12, -90, 0),
			LeftHip = Vector3.new(24, 6, -6),
			RightHip = Vector3.new(-18, -6, 6),
			LeftKnee = Vector3.new(-42, 0, 0),
			RightKnee = Vector3.new(-12, 0, 0),
			LeftAnkle = Vector3.new(-24, 0, 0),
			RightAnkle = Vector3.new(-28, 0, 0),
		}),
		Recover = buildPoseFromDeg({
			Root = Vector3.new(0, 8, 0),
			Waist = Vector3.new(0, 10, 0),
			RightShoulder = Vector3.new(78, 0, 18),
			RightElbow = Vector3.new(54, 0, 0),
		}),
		LungeMax = 0.65,
		HoverPeak = 0.55,
	}, t, baseIdle, baseHoverY)
end

local function computeBladeCombo(
	stepIdx: number,
	t: number,
	baseIdle: R15PoseTransforms,
	baseHoverY: number,
	unitId: string?
): (R15PoseTransforms, number, number, boolean)
	local isOneHanded = (unitId == "OP_Shanks" or unitId == "OP_Shanks_Evo")
	local relaxedLeftShoulder = Vector3.new(4, 2, -10)
	local relaxedLeftElbow = Vector3.new(12, 0, 0)

	if stepIdx == 1 then
		-- Hit 1: Wide Diagonal-Horizontal Cleave sweeping across the body (far right-high -> far left-across)
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(4, -22, 0),
				Waist = Vector3.new(4, -38, 0),
				Neck = Vector3.new(-4, 36, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(26, 16, -28),
				LeftElbow = if isOneHanded then relaxedLeftElbow else Vector3.new(46, 0, 0),
				RightShoulder = Vector3.new(84, -36, 62),
				RightElbow = Vector3.new(22, 0, 0),
				RightWrist = Vector3.new(-16, -28, 34),
				LeftHip = Vector3.new(18, 6, -6),
				RightHip = Vector3.new(-18, -6, 6),
				LeftKnee = Vector3.new(-22, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(-14, 24, 0),
				Waist = Vector3.new(-12, 40, 0),
				Neck = Vector3.new(16, -42, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(-24, -16, -34),
				LeftElbow = if isOneHanded then relaxedLeftElbow else Vector3.new(36, 0, 0),
				RightShoulder = Vector3.new(42, 54, -42),
				RightElbow = Vector3.new(14, 0, 0),
				RightWrist = Vector3.new(-36, 36, -34),
				LeftHip = Vector3.new(34, 8, -8),
				RightHip = Vector3.new(-28, -8, 8),
				LeftKnee = Vector3.new(-32, 0, 0),
				RightKnee = Vector3.new(-10, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(-6, 12, 0),
				Waist = Vector3.new(-4, 18, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else nil,
				LeftElbow = if isOneHanded then relaxedLeftElbow else nil,
				RightShoulder = Vector3.new(30, 26, -12),
				RightElbow = Vector3.new(36, 0, 0),
			}),
			LungeMax = 0.44,
			HoverPeak = 0,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 2 then
		-- Hit 2: Wide Reverse Rising Cross-Slash (deep left-across -> wide high-outside right)
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.14, 0),
				Root = Vector3.new(-12, 22, 0),
				Waist = Vector3.new(-10, 36, 0),
				Neck = Vector3.new(12, -36, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(-14, 12, -28),
				LeftElbow = if isOneHanded then relaxedLeftElbow else Vector3.new(32, 0, 0),
				RightShoulder = Vector3.new(30, 56, -44),
				RightElbow = Vector3.new(26, 0, 0),
				RightWrist = Vector3.new(-24, 32, -30),
				LeftHip = Vector3.new(28, 8, -8),
				RightHip = Vector3.new(-22, -8, 8),
				LeftKnee = Vector3.new(-36, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(6, -22, 0),
				Waist = Vector3.new(8, -34, 0),
				Neck = Vector3.new(-6, 34, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(-22, -12, -36),
				LeftElbow = if isOneHanded then relaxedLeftElbow else Vector3.new(38, 0, 0),
				RightShoulder = Vector3.new(96, -38, 66),
				RightElbow = Vector3.new(12, 0, 0),
				RightWrist = Vector3.new(-24, -34, 36),
				LeftHip = Vector3.new(-18, 6, -6),
				RightHip = Vector3.new(30, -6, 6),
				RightKnee = Vector3.new(-26, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(0, -8, 0),
				Waist = Vector3.new(0, -12, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else nil,
				LeftElbow = if isOneHanded then relaxedLeftElbow else nil,
				RightShoulder = Vector3.new(64, -16, 34),
				RightElbow = Vector3.new(38, 0, 0),
			}),
			LungeMax = 0.48,
			HoverPeak = 0,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 3 then
		-- Hit 3: Horizontal Whirlwind 360 Spin-Slash
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.10, 0),
				Root = Vector3.new(-8, 22, 0),
				Waist = Vector3.new(-6, 18, 0),
				RightShoulder = Vector3.new(58, -32, 68),
				RightElbow = Vector3.new(18, 0, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(36, 12, -38),
				LeftElbow = if isOneHanded then relaxedLeftElbow else nil,
				LeftKnee = Vector3.new(-26, 0, 0),
				RightKnee = Vector3.new(-24, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.12, 0),
				Root = Vector3.new(-12, 0, 8),
				Waist = Vector3.new(-10, -22, 0),
				Neck = Vector3.new(10, 18, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(20, -12, -52),
				LeftElbow = if isOneHanded then relaxedLeftElbow else Vector3.new(28, 0, 0),
				RightShoulder = Vector3.new(55, 22, 78),
				RightElbow = Vector3.new(8, 0, 0),
				RightWrist = Vector3.new(-26, 0, -24),
				LeftHip = Vector3.new(22, 6, -12),
				RightHip = Vector3.new(-18, -6, 12),
				LeftKnee = Vector3.new(-30, 0, 0),
				RightKnee = Vector3.new(-26, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(-6, 0, 0),
				LeftShoulder = if isOneHanded then relaxedLeftShoulder else nil,
				LeftElbow = if isOneHanded then relaxedLeftElbow else nil,
				RightShoulder = Vector3.new(34, 14, 24),
				RightElbow = Vector3.new(48, 0, 0),
			}),
			LungeMax = 0.55,
			HoverPeak = 0.12,
			SpinYawTotalDeg = -360,
		}, t, baseIdle, baseHoverY)
	end

	-- Hit 4 (Finisher): Overhead Guillotine Slam (Single-Handed for Shanks, Two-Handed for others)
	return evalThreePhaseCombo({
		Start = baseIdle,
		Windup = buildPoseFromDeg({
			Root = Vector3.new(12, 0, 0),
			Waist = Vector3.new(14, if isOneHanded then -18 else 0, 0),
			Neck = Vector3.new(-8, if isOneHanded then 16 else 0, 0),
			LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(155, 22, -16),
			RightShoulder = Vector3.new(155, -22, 16),
			LeftElbow = if isOneHanded then relaxedLeftElbow else Vector3.new(22, 0, 0),
			RightElbow = Vector3.new(22, 0, 0),
			LeftHip = Vector3.new(22, 4, -6),
			RightHip = Vector3.new(-10, -4, 6),
			LeftKnee = Vector3.new(-44, 0, 0),
			RightKnee = Vector3.new(-28, 0, 0),
			LeftAnkle = Vector3.new(-26, 0, 0),
			RightAnkle = Vector3.new(-26, 0, 0),
		}),
		Strike = buildPoseFromDeg({
			RootPos = Vector3.new(0, -0.18, 0),
			Root = Vector3.new(-18, 0, 0),
			Waist = Vector3.new(-26, if isOneHanded then 24 else 0, 0),
			Neck = Vector3.new(28, if isOneHanded then -20 else 0, 0),
			LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(16, 20, -14),
			RightShoulder = Vector3.new(16, if isOneHanded then 28 else -20, if isOneHanded then -14 else 14),
			LeftElbow = if isOneHanded then relaxedLeftElbow else Vector3.new(18, 0, 0),
			RightElbow = Vector3.new(18, 0, 0),
			LeftWrist = if isOneHanded then Vector3.zero else Vector3.new(-26, 0, 0),
			RightWrist = Vector3.new(-28, if isOneHanded then 16 else 0, 0),
			LeftHip = Vector3.new(36, 8, -10),
			RightHip = Vector3.new(-16, -8, 10),
			LeftKnee = Vector3.new(-44, 0, 0),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
		Recover = buildPoseFromDeg({
			Root = Vector3.new(-8, 0, 0),
			Waist = Vector3.new(-10, 0, 0),
			LeftShoulder = if isOneHanded then relaxedLeftShoulder else Vector3.new(32, 14, -14),
			LeftElbow = if isOneHanded then relaxedLeftElbow else nil,
			RightShoulder = Vector3.new(32, -14, 14),
		}),
		LungeMax = 0.68,
		HoverPeak = 0.65,
	}, t, baseIdle, baseHoverY)
end

local function computeKickCombo(
	stepIdx: number,
	t: number,
	baseIdle: R15PoseTransforms,
	baseHoverY: number
): (R15PoseTransforms, number, number, boolean)
	if stepIdx == 1 then
		-- Hit 1: Low Sweep Kick
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.22, 0),
				Root = Vector3.new(-14, -18, 0),
				LeftShoulder = Vector3.new(24, 0, -32),
				RightShoulder = Vector3.new(24, 0, 32),
				LeftHip = Vector3.new(34, 0, -8),
				RightHip = Vector3.new(22, 0, 12),
				LeftKnee = Vector3.new(-54, 0, 0),
				RightKnee = Vector3.new(-48, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.32, 0),
				Root = Vector3.new(-18, 0, -14),
				Waist = Vector3.new(-8, 12, 0),
				Neck = Vector3.new(14, 0, 0),
				LeftShoulder = Vector3.new(-18, 0, -48),
				RightShoulder = Vector3.new(12, 0, 44),
				LeftHip = Vector3.new(44, 0, -8),
				LeftKnee = Vector3.new(-64, 0, 0),
				RightHip = Vector3.new(28, 22, 52),
				RightKnee = Vector3.new(-4, 0, 0),
				RightAnkle = Vector3.new(-28, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(-6, 0, 0),
				LeftHip = Vector3.new(18, 0, -6),
				RightHip = Vector3.new(-12, 0, 6),
			}),
			LungeMax = 0.42,
			HoverPeak = 0,
			SpinYawTotalDeg = 360,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 2 then
		-- Hit 2: High Crescent Kick (hands stay cool near hips)
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(8, -24, 0),
				Waist = Vector3.new(8, -16, 0),
				Neck = Vector3.new(-4, 24, 0),
				LeftShoulder = Vector3.new(-12, 6, -14),
				RightShoulder = Vector3.new(-10, -6, 14),
				LeftElbow = Vector3.new(32, 0, 0),
				RightElbow = Vector3.new(32, 0, 0),
				RightHip = Vector3.new(62, -28, 18),
				RightKnee = Vector3.new(-46, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(20, 26, -12),
				Waist = Vector3.new(14, 18, 10),
				Neck = Vector3.new(-10, -32, 0),
				LeftShoulder = Vector3.new(-14, 8, -16),
				RightShoulder = Vector3.new(-14, -8, 16),
				LeftElbow = Vector3.new(34, 0, 0),
				RightElbow = Vector3.new(34, 0, 0),
				LeftHip = Vector3.new(-14, 0, -6),
				RightHip = Vector3.new(98, 28, 22),
				LeftKnee = Vector3.new(-10, 0, 0),
				RightKnee = Vector3.new(-4, 0, 0),
				RightAnkle = Vector3.new(-32, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(6, 10, 0),
				RightHip = Vector3.new(28, 0, 8),
				RightKnee = Vector3.new(-24, 0, 0),
			}),
			LungeMax = 0.48,
			HoverPeak = 0.15,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 3 then
		-- Hit 3: Inverted Handstand Whirlwind Spin Kick (Party Table Kick Course)
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.20, 0),
				Root = Vector3.new(-68, 0, 0),
				LeftShoulder = Vector3.new(155, 0, -18),
				RightShoulder = Vector3.new(155, 0, 18),
				LeftHip = Vector3.new(20, 0, -14),
				RightHip = Vector3.new(-12, 0, 14),
			}),
			Strike = buildPoseFromDeg({
				RootPos = Vector3.new(0, 0.20, 0),
				Root = Vector3.new(-158, 0, 0),
				Waist = Vector3.new(-10, 0, 0),
				Neck = Vector3.new(18, 0, 0),
				LeftShoulder = Vector3.new(165, 0, -16),
				RightShoulder = Vector3.new(165, 0, 16),
				LeftElbow = Vector3.new(10, 0, 0),
				RightElbow = Vector3.new(10, 0, 0),
				LeftHip = Vector3.new(18, 0, -62),
				RightHip = Vector3.new(-18, 0, 62),
				LeftKnee = Vector3.new(-8, 0, 0),
				RightKnee = Vector3.new(-8, 0, 0),
				LeftAnkle = Vector3.new(-32, 0, 0),
				RightAnkle = Vector3.new(-32, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(-34, 0, 0),
				LeftShoulder = Vector3.new(45, 0, -24),
				RightShoulder = Vector3.new(45, 0, 24),
			}),
			LungeMax = 0.55,
			HoverPeak = 0.25,
			SpinYawTotalDeg = 720,
		}, t, baseIdle, baseHoverY)
	end

	-- Hit 4 (Finisher): Aerial Diving Heel Drop (Concasse)
	return evalThreePhaseCombo({
		Start = baseIdle,
		Windup = buildPoseFromDeg({
			Root = Vector3.new(16, 0, 0),
			Waist = Vector3.new(16, 0, 0),
			LeftShoulder = Vector3.new(-12, 6, -18),
			RightShoulder = Vector3.new(-12, -6, 18),
			LeftElbow = Vector3.new(32, 0, 0),
			RightElbow = Vector3.new(32, 0, 0),
			LeftHip = Vector3.new(26, 0, -6),
			LeftKnee = Vector3.new(-48, 0, 0),
			RightHip = Vector3.new(124, -8, 10),
			RightKnee = Vector3.new(-18, 0, 0),
		}),
		Strike = buildPoseFromDeg({
			Root = Vector3.new(-20, 8, 0),
			Waist = Vector3.new(-18, 12, 0),
			Neck = Vector3.new(16, -12, 0),
			LeftShoulder = Vector3.new(-22, 6, -24),
			RightShoulder = Vector3.new(-22, -6, 24),
			LeftHip = Vector3.new(-22, 0, -6),
			LeftKnee = Vector3.new(-24, 0, 0),
			RightHip = Vector3.new(22, 0, 8),
			RightKnee = Vector3.new(-4, 0, 0),
			RightAnkle = Vector3.new(-32, 0, 0),
		}),
		Recover = buildPoseFromDeg({
			Root = Vector3.new(-8, 0, 0),
			RightHip = Vector3.new(12, 0, 6),
		}),
		LungeMax = 0.65,
		HoverPeak = 0.72,
	}, t, baseIdle, baseHoverY)
end

local function computeCasterCombo(
	stepIdx: number,
	t: number,
	baseIdle: R15PoseTransforms,
	baseHoverY: number
): (R15PoseTransforms, number, number, boolean)
	if stepIdx == 1 then
		-- Hit 1: Casual Side-Stance Left Palm Flick
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(-2, 18, 0),
				Waist = Vector3.new(-2, 16, 0),
				Neck = Vector3.new(4, -24, 2),
				LeftShoulder = Vector3.new(44, 24, -22),
				LeftElbow = Vector3.new(86, 0, 0),
				LeftWrist = Vector3.new(-26, 0, 0),
				RightShoulder = Vector3.new(10, -8, 16),
				RightElbow = Vector3.new(24, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(-4, 10, 0),
				Waist = Vector3.new(-6, -14, 0),
				Neck = Vector3.new(4, 14, 0),
				LeftShoulder = Vector3.new(86, -10, -8),
				LeftElbow = Vector3.new(8, 0, 0),
				LeftWrist = Vector3.new(32, 0, 0),
				RightShoulder = Vector3.new(-10, -10, 22),
				RightElbow = Vector3.new(22, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Waist = Vector3.new(0, -4, 0),
				LeftShoulder = Vector3.new(54, 6, -12),
				LeftElbow = Vector3.new(42, 0, 0),
			}),
			LungeMax = 0.35,
			HoverPeak = 0,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 2 then
		-- Hit 2: Right Backhand Energy Sweep
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(-2, -20, 0),
				Waist = Vector3.new(-4, -24, 0),
				Neck = Vector3.new(4, 30, 0),
				RightShoulder = Vector3.new(58, 34, -18),
				RightElbow = Vector3.new(78, 0, 0),
				RightWrist = Vector3.new(-22, 0, 0),
				LeftShoulder = Vector3.new(18, 12, -16),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(-4, 16, 0),
				Waist = Vector3.new(-6, 26, 0),
				Neck = Vector3.new(6, -34, 0),
				RightShoulder = Vector3.new(78, -32, 34),
				RightElbow = Vector3.new(8, 0, 0),
				RightWrist = Vector3.new(28, -24, 0),
				LeftShoulder = Vector3.new(-18, -12, -24),
			}),
			Recover = buildPoseFromDeg({
				Waist = Vector3.new(0, 12, 0),
				RightShoulder = Vector3.new(44, -12, 22),
				RightElbow = Vector3.new(36, 0, 0),
			}),
			LungeMax = 0.42,
			HoverPeak = 0,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 3 then
		-- Hit 3: Dual-Palm Cross Thrust
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(6, 0, 0),
				Waist = Vector3.new(8, 0, 0),
				Neck = Vector3.new(-4, 0, 0),
				LeftShoulder = Vector3.new(20, 16, -24),
				RightShoulder = Vector3.new(20, -16, 24),
				LeftElbow = Vector3.new(88, 0, 0),
				RightElbow = Vector3.new(88, 0, 0),
				LeftWrist = Vector3.new(-24, 0, 0),
				RightWrist = Vector3.new(-24, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(-12, 0, 0),
				Waist = Vector3.new(-16, 0, 0),
				Neck = Vector3.new(16, 0, 0),
				LeftShoulder = Vector3.new(92, -10, -8),
				RightShoulder = Vector3.new(92, 10, 8),
				LeftElbow = Vector3.new(8, 0, 0),
				RightElbow = Vector3.new(8, 0, 0),
				LeftWrist = Vector3.new(42, 0, 0),
				RightWrist = Vector3.new(42, 0, 0),
				LeftHip = Vector3.new(18, 4, -6),
				RightHip = Vector3.new(-18, -4, 6),
				LeftKnee = Vector3.new(-20, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Waist = Vector3.new(-6, 0, 0),
				LeftShoulder = Vector3.new(54, -4, -12),
				RightShoulder = Vector3.new(54, 4, 12),
				LeftElbow = Vector3.new(36, 0, 0),
				RightElbow = Vector3.new(36, 0, 0),
			}),
			LungeMax = 0.52,
			HoverPeak = 0.14,
		}, t, baseIdle, baseHoverY)
	end

	-- Hit 4 (Finisher): Hovering Finger-Snap / Shockwave Palm
	return evalThreePhaseCombo({
		Start = baseIdle,
		Windup = buildPoseFromDeg({
			Root = Vector3.new(-4, -18, 0),
			Waist = Vector3.new(-4, -18, 0),
			Neck = Vector3.new(4, 24, 4),
			LeftShoulder = Vector3.new(-18, -10, -26),
			LeftElbow = Vector3.new(42, 0, 0),
			RightShoulder = Vector3.new(78, 12, 14),
			RightElbow = Vector3.new(66, 0, 0),
			RightWrist = Vector3.new(-28, 0, 0),
			LeftHip = Vector3.new(26, 6, -6),
			LeftKnee = Vector3.new(-48, 0, 0),
			RightKnee = Vector3.new(-16, 0, 0),
			LeftAnkle = Vector3.new(-28, 0, 0),
			RightAnkle = Vector3.new(-26, 0, 0),
		}),
		Strike = buildPoseFromDeg({
			Root = Vector3.new(6, 16, 0),
			Waist = Vector3.new(-8, 22, 0),
			Neck = Vector3.new(-2, -24, 0),
			LeftShoulder = Vector3.new(-28, -16, -34),
			LeftElbow = Vector3.new(34, 0, 0),
			RightShoulder = Vector3.new(96, -12, 6),
			RightElbow = Vector3.new(6, 0, 0),
			RightWrist = Vector3.new(36, 0, -6),
			LeftHip = Vector3.new(32, 6, -6),
			LeftKnee = Vector3.new(-56, 0, 0),
			RightHip = Vector3.new(-10, -4, 6),
			RightKnee = Vector3.new(-14, 0, 0),
			LeftAnkle = Vector3.new(-30, 0, 0),
			RightAnkle = Vector3.new(-28, 0, 0),
		}),
		Recover = buildPoseFromDeg({
			Waist = Vector3.new(0, 8, 0),
			RightShoulder = Vector3.new(64, -6, 12),
			RightElbow = Vector3.new(34, 0, 0),
		}),
		LungeMax = 0.45,
		HoverPeak = 0.45,
	}, t, baseIdle, baseHoverY)
end

-- ============================================================================
-- UNIFIED POSE EVALUATION (CONTINUOUS IDLE <-> LOCOMOTION + 4-HIT COMBO OVERLAY)
-- ============================================================================
function UnitCombatMotion.EvaluateUnitPose(
	unitId: string,
	speed: number,
	elapsed: number,
	phaseOffset: number,
	stridePhase: number,
	smoothedYawVel: number,
	isAttacking: boolean,
	atkElapsed: number,
	comboStep: number
): MotionEvalResult
	local atkStyle, movStyle = UnitCombatMotion.GetUnitStyles(unitId)
	local idlePose, idleHoverY = computeCombatIdlePose(atkStyle, movStyle, elapsed, phaseOffset)

	local moveAlpha = smootherStep((speed - 0.35) / 11.5)
	local basePose = idlePose
	local baseHoverY = idleHoverY
	if moveAlpha > 0.005 then
		local movePose, moveHoverY = computeMovePose(movStyle, moveAlpha, elapsed, phaseOffset, stridePhase, smoothedYawVel)
		basePose = lerpPose(idlePose, movePose, moveAlpha)
		baseHoverY = idleHoverY + (moveHoverY - idleHoverY) * moveAlpha
	end

	if isAttacking then
		local stepIdx = math.clamp(comboStep, 1, 4)
		local normT = clamp01(atkElapsed / UnitCombatMotion.ATTACK_DURATION)
		local atkPose: R15PoseTransforms
		local atkHoverY: number
		local atkLungeZ: number
		local isSpin: boolean

		if atkStyle == "Blade" then
			atkPose, atkHoverY, atkLungeZ, isSpin = computeBladeCombo(stepIdx, normT, basePose, baseHoverY, unitId)
		elseif atkStyle == "Kick" then
			atkPose, atkHoverY, atkLungeZ, isSpin = computeKickCombo(stepIdx, normT, basePose, baseHoverY)
		elseif atkStyle == "Caster" then
			atkPose, atkHoverY, atkLungeZ, isSpin = computeCasterCombo(stepIdx, normT, basePose, baseHoverY)
		else
			atkPose, atkHoverY, atkLungeZ, isSpin = computeMartialCombo(stepIdx, normT, basePose, baseHoverY)
		end

		return {
			Pose = atkPose,
			HoverY = atkHoverY,
			LungeZ = atkLungeZ,
			IsSpinAttack = isSpin,
		}
	end

	return {
		Pose = basePose,
		HoverY = baseHoverY,
		LungeZ = 0,
		IsSpinAttack = false,
	}
end

-- ============================================================================
-- DIRECTIONAL 4-HIT BASIC ATTACK VFX (NON-COLLIDING, ACCENT-COLORED ARCS)
-- ============================================================================
local function makeSafeFXPart(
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

local function makeSafeFXWedge(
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
	w.Massless = true
	w.Parent = parent
	return w
end

local function spawnBasicBladeSlashWave(
	parent: Instance,
	startCF: CFrame,
	endCF: CFrame,
	scaleRatio: number,
	color: Color3,
	durationSec: number
): boolean
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local studioVfxFolder = if assetsFolder then assetsFolder:FindFirstChild("StudioVFX") else nil
	local studioSlashTmpl = if studioVfxFolder then studioVfxFolder:FindFirstChild("BasicBladeSlash") else nil
	if not (studioSlashTmpl and studioSlashTmpl:IsA("Model")) then
		warn("[UnitCombatMotion] Missing StudioVFX template: ReplicatedStorage.Assets.StudioVFX.BasicBladeSlash")
		return false
	end

	local white = Color3.new(1, 1, 1)
	local inkBlack = Color3.fromRGB(10, 6, 14)
	local ti = TweenInfo.new(durationSec, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

	local slashClone = studioSlashTmpl:Clone()
	local origPivot = slashClone:GetPivot()
	local s = math.clamp(scaleRatio, 0.50, 2.40)

	for _, desc in ipairs(slashClone:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.CastShadow = false
			desc.Massless = true
			if desc ~= slashClone.PrimaryPart then
				local rel = origPivot:ToObjectSpace(desc.CFrame)
				local relRot = rel - rel.Position
				desc.Size *= s
				desc.CFrame = origPivot * CFrame.new(rel.Position * s) * relRot
			end
		end
	end

	slashClone:PivotTo(startCF)
	slashClone.Parent = parent

	for _, desc in ipairs(slashClone:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= slashClone.PrimaryPart then
			local relOff = startCF:ToObjectSpace(desc.CFrame)
			local expandMult = Vector3.new(0.65, 1.30, 1.24)
			if desc.Name == "BladeArcOuter" then
				desc.Color = color
				expandMult = Vector3.new(0.65, 1.34, 1.26)
			elseif desc.Name == "BladeArcCore" then
				desc.Color = white
				expandMult = Vector3.new(0.55, 1.20, 1.14)
			elseif desc.Name == "BladeArcInk" then
				desc.Color = inkBlack
				expandMult = Vector3.new(0.60, 1.24, 1.18)
			end
			TweenService:Create(desc, ti, {
				CFrame = endCF * relOff,
				Size = desc.Size * expandMult,
				Transparency = 1,
			}):Play()
		elseif desc:IsA("ParticleEmitter") then
			desc.Enabled = false
			desc.Color = ColorSequence.new(white, color)
			local emitCnt = tonumber(desc:GetAttribute("EmitCount")) or 6
			desc:Emit(math.clamp(math.floor(emitCnt), 3, 14))
		end
	end

	Debris:AddItem(slashClone, durationSec + 0.16)
	return true
end

local function spawnCrescentArc(
	parent: Instance,
	originCF: CFrame,
	rollDeg: number,
	radius: number,
	thickness: number,
	color: Color3,
	durationSec: number
)
	local sweepRad = math.rad(155)
	local arcRadius = radius * 1.15
	local arcFrame = originCF * CFrame.Angles(0, 0, math.rad(rollDeg))
	local white = Color3.new(1, 1, 1)
	local ti = TweenInfo.new(durationSec, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

	-- 1. Primary StudioVFX BasicBladeSlash (Creator Store crescent MeshParts + BladeSlashSparks — ZERO legacy VFXAssets)
	local startMeshCF = arcFrame * CFrame.new(0, 0, -arcRadius * 0.45) * CFrame.Angles(0, math.rad(26), 0)
	local endMeshCF = arcFrame * CFrame.new(0, 0, -arcRadius * 1.26) * CFrame.Angles(0, math.rad(-26), 0)
	local usedStudioSlash = spawnBasicBladeSlashWave(parent, startMeshCF, endMeshCF, arcRadius / 3.25, color, durationSec)
	if usedStudioSlash then
		return
	end

	-- Fallback ONLY if StudioVFX.BasicBladeSlash is absent (warn already emitted above)
	if not usedStudioSlash then
		local segCount = 8
		local segLen = (arcRadius * sweepRad / segCount) * 1.24
		for i = 1, segCount do
			local frac = (i - 0.5) / segCount - 0.5
			local theta = frac * sweepRad
			local widthScale = math.max(0.24, 1 - math.abs(frac) * 1.25)
			local segRot = CFrame.Angles(0, -theta, math.rad(90))
			local localCF = arcFrame
				* CFrame.new(math.sin(theta) * arcRadius, 0, -math.cos(theta) * arcRadius)
				* segRot
			local pushCF = arcFrame
				* CFrame.new(math.sin(theta) * (arcRadius * 1.48), 0, -math.cos(theta) * (arcRadius * 1.48))
				* segRot

			local outerW = math.max(0.10, thickness * 1.65 * widthScale)
			local outerH = math.max(0.14, thickness * 2.15 * widthScale)
			local outerSeg = makeSafeFXWedge(
				parent,
				"ComboSlashOuterWedge",
				Vector3.new(outerW, outerH, segLen),
				localCF,
				color,
				Enum.Material.Neon,
				0.08
			)
			TweenService:Create(outerSeg, ti, {
				CFrame = pushCF,
				Size = Vector3.new(0.05, 0.06, segLen * 1.25),
				Transparency = 1,
			}):Play()
			Debris:AddItem(outerSeg, durationSec + 0.05)

			local coreW = math.max(0.06, outerW * 0.55)
			local coreH = math.max(0.08, outerH * 0.55)
			local coreCF = arcFrame
				* CFrame.new(math.sin(theta) * (arcRadius * 1.04), 0, -math.cos(theta) * (arcRadius * 1.04))
				* segRot
			local corePushCF = arcFrame
				* CFrame.new(math.sin(theta) * (arcRadius * 1.54), 0, -math.cos(theta) * (arcRadius * 1.54))
				* segRot
			local coreSeg = makeSafeFXWedge(
				parent,
				"ComboSlashCoreWedge",
				Vector3.new(coreW, coreH, segLen * 0.96),
				coreCF,
				white,
				Enum.Material.Neon,
				0.02
			)
			TweenService:Create(coreSeg, ti, {
				CFrame = corePushCF,
				Size = Vector3.new(0.03, 0.04, segLen * 1.18),
				Transparency = 1,
			}):Play()
			Debris:AddItem(coreSeg, durationSec + 0.05)
		end
	end

	-- 2. Studio-native curved 155-deg sword slash Beam ribbon accent (zero legacy VFXAssets textures)
	local halfAng = sweepRad * 0.5
	local bezierK = (4 / 3) * math.tan(sweepRad * 0.25) * arcRadius
	local ribbonHost = makeSafeFXPart(
		parent,
		"ComboSlashRibbonHost",
		Enum.PartType.Block,
		Vector3.new(0.05, 0.05, 0.05),
		arcFrame,
		color,
		Enum.Material.SmoothPlastic,
		1
	)
	local pLeft = Vector3.new(-math.sin(halfAng) * arcRadius, 0, -math.cos(halfAng) * arcRadius)
	local pRight = Vector3.new(math.sin(halfAng) * arcRadius, 0, -math.cos(halfAng) * arcRadius)
	local attL = Instance.new("Attachment")
	attL.CFrame = CFrame.new(pLeft) * CFrame.Angles(0, halfAng, 0) * CFrame.Angles(math.rad(90), 0, 0)
	attL.Parent = ribbonHost
	local attR = Instance.new("Attachment")
	attR.CFrame = CFrame.new(pRight) * CFrame.Angles(0, -halfAng, 0) * CFrame.Angles(math.rad(90), 0, 0)
	attR.Parent = ribbonHost

	local outerRibbon = Instance.new("Beam")
	outerRibbon.Name = "ComboSlashRibbonOuter"
	outerRibbon.Attachment0 = attL
	outerRibbon.Attachment1 = attR
	outerRibbon.Texture = ""
	outerRibbon.Segments = 18
	outerRibbon.FaceCamera = false
	outerRibbon.CurveSize0 = bezierK
	outerRibbon.CurveSize1 = bezierK
	outerRibbon.Width0 = arcRadius * 0.08
	outerRibbon.Width1 = arcRadius * 0.44
	outerRibbon.LightEmission = 0.90
	outerRibbon.Brightness = 3.8
	outerRibbon.LightInfluence = 0
	outerRibbon.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, color),
		ColorSequenceKeypoint.new(0.55, color:Lerp(white, 0.45)),
		ColorSequenceKeypoint.new(1.0, white),
	})
	outerRibbon.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.92),
		NumberSequenceKeypoint.new(0.35, 0.20),
		NumberSequenceKeypoint.new(0.85, 0.12),
		NumberSequenceKeypoint.new(1.0, 0.85),
	})
	outerRibbon.Parent = ribbonHost

	local coreRibbon = Instance.new("Beam")
	coreRibbon.Name = "ComboSlashRibbonCore"
	coreRibbon.Attachment0 = attL
	coreRibbon.Attachment1 = attR
	coreRibbon.Texture = ""
	coreRibbon.Segments = 18
	coreRibbon.FaceCamera = false
	coreRibbon.CurveSize0 = bezierK * 1.03
	coreRibbon.CurveSize1 = bezierK * 1.03
	coreRibbon.Width0 = arcRadius * 0.04
	coreRibbon.Width1 = arcRadius * 0.18
	coreRibbon.LightEmission = 1.0
	coreRibbon.Brightness = 4.6
	coreRibbon.LightInfluence = 0
	coreRibbon.ZOffset = 0.12
	coreRibbon.Color = ColorSequence.new(white)
	coreRibbon.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.45, 0.08),
		NumberSequenceKeypoint.new(0.90, 0.04),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	coreRibbon.Parent = ribbonHost

	TweenService:Create(ribbonHost, ti, {
		CFrame = arcFrame * CFrame.new(0, 0, -arcRadius * 0.44),
	}):Play()
	local ribbonFade = Instance.new("NumberValue")
	ribbonFade.Value = 0
	ribbonFade.Parent = ribbonHost
	ribbonFade:GetPropertyChangedSignal("Value"):Connect(function()
		local a = ribbonFade.Value
		if outerRibbon.Parent then
			outerRibbon.Transparency = NumberSequence.new(0.14 + 0.86 * a)
			outerRibbon.Width1 = arcRadius * 0.44 * (1 - 0.60 * a)
		end
		if coreRibbon.Parent then
			coreRibbon.Transparency = NumberSequence.new(0.04 + 0.96 * a)
			coreRibbon.Width1 = arcRadius * 0.18 * (1 - 0.75 * a)
		end
	end)
	TweenService:Create(ribbonFade, ti, { Value = 1 }):Play()
	Debris:AddItem(ribbonHost, durationSec + 0.06)

	if not usedStudioSlash then
		local sparkHost = makeSafeFXPart(
			parent,
			"ComboSlashSparkHost",
			Enum.PartType.Block,
			Vector3.new(0.05, 0.05, 0.05),
			arcFrame * CFrame.new(0, 0, -arcRadius * 1.05) * CFrame.Angles(0, math.rad(90), 0),
			white,
			Enum.Material.SmoothPlastic,
			1
		)
		local sparkAtt = Instance.new("Attachment")
		sparkAtt.Parent = sparkHost
		local sparkEm = Instance.new("ParticleEmitter")
		sparkEm.Name = "ComboSlashNativeSparks"
		sparkEm.Color = ColorSequence.new(white, color)
		sparkEm.Size = NumberSequence.new(math.max(0.28, arcRadius * 0.14), 0)
		sparkEm.Speed = NumberRange.new(arcRadius * 4.5, arcRadius * 7.8)
		sparkEm.Lifetime = NumberRange.new(0.14, 0.24)
		sparkEm.SpreadAngle = Vector2.new(38, 22)
		sparkEm.Drag = 4.2
		sparkEm.LightEmission = 1.0
		sparkEm.Brightness = 4.2
		sparkEm.LightInfluence = 0
		sparkEm.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparkEm.Squash = NumberSequence.new(-0.75)
		sparkEm.Rate = 0
		sparkEm.Enabled = false
		sparkEm.Parent = sparkAtt
		sparkEm:Emit(5)
		Debris:AddItem(sparkHost, 0.34)
	end
end

local activeBlackFlashShakeConn: RBXScriptConnection? = nil

local function triggerBlackFlashImpactPunch(epicenter: Vector3)
	local cam = Workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - epicenter).Magnitude > 110 then
		return
	end

	-- Gentle camera shake only (zero ColorCorrectionEffect and zero FieldOfView zoom)
	if activeBlackFlashShakeConn then
		activeBlackFlashShakeConn:Disconnect()
		activeBlackFlashShakeConn = nil
	end
	local startClk = os.clock()
	local punchDur = 0.16
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local curCam = Workspace.CurrentCamera
		local dtElapsed = os.clock() - startClk
		if not curCam or dtElapsed >= punchDur then
			if conn then
				conn:Disconnect()
			end
			if activeBlackFlashShakeConn == conn then
				activeBlackFlashShakeConn = nil
			end
			return
		end
		local remain = 1 - (dtElapsed / punchDur)
		local amp = 0.26 * remain * remain
		local ox = (math.random() * 2 - 1) * amp
		local oy = (math.random() * 2 - 1) * amp * 0.85
		curCam.CFrame = curCam.CFrame * CFrame.new(ox, oy, 0) * CFrame.Angles(oy * 0.015, ox * 0.015, 0)
	end)
	activeBlackFlashShakeConn = conn
end

local function spawn3DBlackFlashBolt(
	parent: Instance,
	startPos: Vector3,
	endPos: Vector3,
	segments: number,
	jitter: number,
	thickness: number,
	lifeSec: number
)
	local delta = endPos - startPos
	local totalLen = delta.Magnitude
	if totalLen < 0.08 or not parent.Parent then
		return
	end
	local segCount = math.max(3, math.floor(segments))
	local fwd = delta.Unit
	local upRef = if math.abs(fwd.Y) > 0.92 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local sideA = fwd:Cross(upRef).Unit
	local sideB = sideA:Cross(fwd).Unit

	local pts: { Vector3 } = { startPos }
	local flipSign = if math.random() < 0.5 then 1 else -1
	for i = 1, segCount - 1 do
		local frac = i / segCount
		local env = math.sin(frac * math.pi)
		local mainSign = if (i % 2 == 1) then flipSign else -flipSign
		local offsetA = mainSign * jitter * (0.55 + math.random() * 0.65) * (0.45 + 0.55 * env)
		local offsetB = (math.random() * 2 - 1) * jitter * 0.65 * (0.45 + 0.55 * env)
		table.insert(pts, startPos + fwd * (totalLen * frac) + sideA * offsetA + sideB * offsetB)
	end
	table.insert(pts, endPos)

	local boltModel = Instance.new("Model")
	boltModel.Name = "BlackFlash3DBolt"
	boltModel.Parent = parent

	local cam = Workspace.CurrentCamera
	local crimsonColor = Color3.fromHex("#FF1438")
	local jetBlack = Color3.fromRGB(4, 2, 6)
	local animatedSegs: { { Part: Part, SizeX: number } } = {}

	for i = 2, #pts - 1 do
		local vPos = pts[i]
		local frac = (i - 1) / math.max(1, #pts - 1)
		local jointThick = math.max(0.08, thickness * (1.0 - frac * 0.62))
		local toCam = if cam then (cam.CFrame.Position - vPos) else Vector3.new(0, 1, 0)
		local jDir = if toCam.Magnitude > 0.05 then toCam.Unit else Vector3.new(0, 1, 0)
		local jOuter = makeSafeFXPart(
			boltModel,
			"BF3DJointCasing",
			Enum.PartType.Ball,
			Vector3.new(jointThick, jointThick, jointThick),
			CFrame.new(vPos - jDir * (0.18 * jointThick)),
			crimsonColor,
			Enum.Material.Neon,
			0.12
		)
		local jInner = makeSafeFXPart(
			boltModel,
			"BF3DJointCore",
			Enum.PartType.Ball,
			Vector3.new(jointThick * 0.64, jointThick * 0.64, jointThick * 0.64),
			CFrame.new(vPos + jDir * (0.15 * jointThick)),
			jetBlack,
			Enum.Material.SmoothPlastic,
			0
		)
		table.insert(animatedSegs, { Part = jOuter, SizeX = 0.04 })
		table.insert(animatedSegs, { Part = jInner, SizeX = 0.04 })
	end

	for i = 1, #pts - 1 do
		local p0 = pts[i]
		local p1 = pts[i + 1]
		local segVec = p1 - p0
		local segLen = segVec.Magnitude
		if segLen >= 0.04 then
			local segDir = segVec.Unit
			local mid = (p0 + p1) * 0.5
			local tMid = (i - 0.5) / (#pts - 1)
			local segThick = math.max(0.08, thickness * (1.0 - tMid * 0.62))

			local toCam = if cam then (cam.CFrame.Position - mid) else Vector3.new(0, 1, 0)
			local camProj = toCam - segDir * toCam:Dot(segDir)
			if camProj.Magnitude < 0.05 then
				camProj = sideA
			else
				camProj = camProj.Unit
			end

			local outerPos = mid - camProj * (0.18 * segThick)
			local innerPos = mid + camProj * (0.15 * segThick)

			local outerPart = makeSafeFXPart(
				boltModel,
				"BF3DCasing",
				Enum.PartType.Cylinder,
				Vector3.new(segLen * 1.02, segThick, segThick),
				CFrame.lookAt(outerPos, outerPos + segDir) * CFrame.Angles(0, math.rad(90), 0),
				crimsonColor,
				Enum.Material.Neon,
				0.12
			)
			local innerPart = makeSafeFXPart(
				boltModel,
				"BF3DCore",
				Enum.PartType.Cylinder,
				Vector3.new(segLen * 1.03, segThick * 0.64, segThick * 0.64),
				CFrame.lookAt(innerPos, innerPos + segDir) * CFrame.Angles(0, math.rad(90), 0),
				jetBlack,
				Enum.Material.SmoothPlastic,
				0
			)
			table.insert(animatedSegs, { Part = outerPart, SizeX = segLen * 1.02 })
			table.insert(animatedSegs, { Part = innerPart, SizeX = segLen * 1.03 })
		end
	end

	local fadeDelay = math.max(0.05, lifeSec * 0.50)
	local fadeDur = math.max(0.08, lifeSec - fadeDelay)
	task.delay(fadeDelay, function()
		if not boltModel.Parent then
			return
		end
		local fadeInfo = TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, entry in ipairs(animatedSegs) do
			if entry.Part.Parent then
				TweenService:Create(entry.Part, fadeInfo, {
					Size = Vector3.new(entry.SizeX, 0.04, 0.04),
					Transparency = 1,
				}):Play()
			end
		end
	end)

	Debris:AddItem(boltModel, lifeSec + 0.08)
end

local function spawnBlackFlashVFX(
	vfxFolder: Instance,
	impactCF: CFrame,
	strikeOrigin: Vector3,
	rigScale: number,
	isLocal: boolean
)
	local crimson = Color3.fromHex("#FF1E3C")
	local darkSmokeStart = Color3.fromHex("#14040A")
	local darkSmokeEnd = Color3.fromHex("#991B1B")
	local darkSpark = Color3.fromHex("#050208")
	local origin = impactCF.Position
	local groundY = math.min(strikeOrigin.Y, origin.Y) - 2.6 * rigScale

	local bfModel = Instance.new("Model")
	bfModel.Name = "BlackFlashVFX"
	bfModel.Parent = vfxFolder

	-- 1. Tight invisible spatial core anchor + sharp 0.9-stud momentary core flash (0.12s) + intense PointLight
	local bfCoreAnchor = makeSafeFXPart(
		bfModel,
		"BlackFlashCoreAnchor",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		impactCF,
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	local coreFlash = makeSafeFXPart(
		bfModel,
		"BlackFlashCoreFlash",
		Enum.PartType.Ball,
		Vector3.new(0.75 * rigScale, 0.75 * rigScale, 0.75 * rigScale),
		impactCF,
		crimson,
		Enum.Material.Neon,
		0.38
	)
	TweenService:Create(coreFlash, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.12, 0.12, 0.12),
		Color = crimson,
		Transparency = 1,
	}):Play()
	Debris:AddItem(coreFlash, 0.16)

	local flashLight = Instance.new("PointLight")
	flashLight.Color = crimson
	flashLight.Brightness = 1.6
	flashLight.Range = 36
	flashLight.Shadows = false
	flashLight.Parent = bfCoreAnchor
	TweenService:Create(flashLight, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()

	-- 2. Blazing 4-pointed anime Impact Star (size 14, #FFFFFF -> #FF1E3C) + FX_SpaceShatter distortion crack web
	local impactStarEmitter = Instance.new("ParticleEmitter")
	impactStarEmitter.Name = "BlackFlashImpactStar4"
	impactStarEmitter.Texture = VFXAssets.Textures.Ptc_ImpactStar4
	impactStarEmitter.LockedToPart = true
	impactStarEmitter.ZOffset = 1.2
	impactStarEmitter.LightEmission = 0.68
	impactStarEmitter.LightInfluence = 0
	impactStarEmitter.Rate = 0
	impactStarEmitter.Lifetime = NumberRange.new(0.20, 0.28)
	impactStarEmitter.Speed = NumberRange.new(0, 0)
	impactStarEmitter.Rotation = NumberRange.new(-18, 18)
	impactStarEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.8 * rigScale),
		NumberSequenceKeypoint.new(0.28, 14.0 * rigScale),
		NumberSequenceKeypoint.new(1, 0.4 * rigScale),
	})
	impactStarEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 200, 210), crimson)
	impactStarEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.55, 0.30),
		NumberSequenceKeypoint.new(1, 1),
	})
	impactStarEmitter.Parent = bfCoreAnchor
	impactStarEmitter:Emit(2)

	local shatterEmitter = Instance.new("ParticleEmitter")
	shatterEmitter.Name = "BlackFlashSpaceShatter"
	shatterEmitter.Texture = VFXAssets.Textures.FX_SpaceShatter
	shatterEmitter.LockedToPart = true
	shatterEmitter.ZOffset = 0.6
	shatterEmitter.LightEmission = 0.62
	shatterEmitter.LightInfluence = 0
	shatterEmitter.Rate = 0
	shatterEmitter.Lifetime = NumberRange.new(0.36, 0.46)
	shatterEmitter.Speed = NumberRange.new(0, 0)
	shatterEmitter.Rotation = NumberRange.new(0, 360)
	shatterEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.0 * rigScale),
		NumberSequenceKeypoint.new(0.30, 12.2 * rigScale),
		NumberSequenceKeypoint.new(1, 16.0 * rigScale),
	})
	shatterEmitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, crimson),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(165, 14, 34)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 2, 6)),
	})
	shatterEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.55, 0.36),
		NumberSequenceKeypoint.new(1, 1),
	})
	shatterEmitter.Parent = bfCoreAnchor
	shatterEmitter:Emit(2)

	-- 2b. Pitch-black Eclipse Core orb + razor crimson/black Black Flash Bolt sprite burst
	local eclipseEmitter = Instance.new("ParticleEmitter")
	eclipseEmitter.Name = "BlackFlashEclipseCore"
	eclipseEmitter.Texture = VFXAssets.Textures.Ptc_EclipseCore
	eclipseEmitter.LockedToPart = true
	eclipseEmitter.ZOffset = 1.6
	eclipseEmitter.LightEmission = 0.22
	eclipseEmitter.LightInfluence = 0
	eclipseEmitter.Rate = 0
	eclipseEmitter.Lifetime = NumberRange.new(0.24, 0.32)
	eclipseEmitter.Speed = NumberRange.new(0, 0)
	eclipseEmitter.Rotation = NumberRange.new(0, 360)
	eclipseEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.4 * rigScale),
		NumberSequenceKeypoint.new(0.32, 8.6 * rigScale),
		NumberSequenceKeypoint.new(1, 0.2 * rigScale),
	})
	eclipseEmitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	eclipseEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.02),
		NumberSequenceKeypoint.new(0.60, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	eclipseEmitter.Parent = bfCoreAnchor
	eclipseEmitter:Emit(1)

	local flashBoltEmitter = Instance.new("ParticleEmitter")
	flashBoltEmitter.Name = "BlackFlashBoltSprites"
	flashBoltEmitter.Texture = VFXAssets.Textures.Ptc_BlackFlashBolt
	flashBoltEmitter.ZOffset = 1.0
	flashBoltEmitter.LightEmission = 0.34
	flashBoltEmitter.LightInfluence = 0
	flashBoltEmitter.Rate = 0
	flashBoltEmitter.Lifetime = NumberRange.new(0.24, 0.42)
	flashBoltEmitter.Speed = NumberRange.new(22 * rigScale, 46 * rigScale)
	flashBoltEmitter.SpreadAngle = Vector2.new(180, 180)
	flashBoltEmitter.Drag = 5
	flashBoltEmitter.Rotation = NumberRange.new(0, 360)
	flashBoltEmitter.RotSpeed = NumberRange.new(-150, 150)
	flashBoltEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 4.4 * rigScale),
		NumberSequenceKeypoint.new(0.65, 2.8 * rigScale),
		NumberSequenceKeypoint.new(1, 0.6 * rigScale),
	})
	flashBoltEmitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	flashBoltEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.65, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	flashBoltEmitter.Parent = bfCoreAnchor
	flashBoltEmitter:Emit(10)

	-- 3. Layer A: 12 Animated Radial + 4 Target/Ground-Wrapping Wide Textured Lightning Arcs (0.68s)
	local boltHolder = Instance.new("Part")
	boltHolder.Name = "SparksOfBlackTexturedStorm"
	boltHolder.Size = Vector3.new(0.2, 0.2, 0.2)
	boltHolder.CFrame = CFrame.new(origin)
	boltHolder.Transparency = 1
	boltHolder.Anchored = true
	boltHolder.CanCollide = false
	boltHolder.CanTouch = false
	boltHolder.CanQuery = false
	boltHolder.CastShadow = false
	boltHolder.Parent = vfxFolder

	type AnimatedArcEntry = {
		IsWrap: boolean,
		BaseYaw: number,
		BaseElev: number,
		RayLen: number,
		StartRad: number,
		Att0: Attachment,
		Att1: Attachment,
		CoreBeam: Beam,
		GlowBeam: Beam,
		CoreW0: number,
		CoreW1: number,
		GlowW0: number,
		GlowW1: number,
	}
	local animatedArcs: { AnimatedArcEntry } = {}

	local function makeBeamAlphaEnvelope(baseFade: number): NumberSequence
		local midT = math.clamp(baseFade, 0, 1)
		local tailT = math.clamp(baseFade + 0.12 * (1 - baseFade), 0, 1)
		return NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.08, midT),
			NumberSequenceKeypoint.new(0.80, tailT),
			NumberSequenceKeypoint.new(1, 1),
		})
	end

	local function createTexturedBoltPair(
		att0: Attachment,
		att1: Attachment,
		coreW0: number,
		coreW1: number,
		glowW0: number,
		glowW1: number,
		curve0: number,
		curve1: number,
		idxLabel: string
	): (Beam, Beam)
		local blackBolt = Instance.new("Beam")
		blackBolt.Name = "BlackFlashBoltCore_" .. idxLabel
		blackBolt.Attachment0 = att0
		blackBolt.Attachment1 = att1
		blackBolt.Texture = VFXAssets.Textures.Beam_BlackLightningCore
		blackBolt.TextureMode = Enum.TextureMode.Wrap
		blackBolt.TextureLength = 12.5 * rigScale
		blackBolt.TextureSpeed = 1.6
		blackBolt.Segments = 16
		blackBolt.CurveSize0 = curve0
		blackBolt.CurveSize1 = curve1
		blackBolt.FaceCamera = true
		blackBolt.LightEmission = 0
		blackBolt.LightInfluence = 0
		blackBolt.Width0 = coreW0
		blackBolt.Width1 = coreW1
		blackBolt.Color = ColorSequence.new(Color3.new(1, 1, 1))
		blackBolt.Transparency = makeBeamAlphaEnvelope(0.04)
		blackBolt.Parent = boltHolder

		local glowBolt = Instance.new("Beam")
		glowBolt.Name = "BlackFlashBoltJagged_" .. idxLabel
		glowBolt.Attachment0 = att0
		glowBolt.Attachment1 = att1
		glowBolt.Texture = VFXAssets.Textures.Beam_LightningJagged
		glowBolt.TextureMode = Enum.TextureMode.Wrap
		glowBolt.TextureLength = 13.5 * rigScale
		glowBolt.TextureSpeed = 2.0
		glowBolt.Segments = 16
		glowBolt.CurveSize0 = -curve0 * 0.65
		glowBolt.CurveSize1 = -curve1 * 0.65
		glowBolt.FaceCamera = true
		glowBolt.LightEmission = 0.68
		glowBolt.LightInfluence = 0
		glowBolt.Width0 = glowW0
		glowBolt.Width1 = glowW1
		glowBolt.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 165, 180)),
			ColorSequenceKeypoint.new(0.22, crimson),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#99081E")),
		})
		glowBolt.Transparency = makeBeamAlphaEnvelope(0.14)
		glowBolt.Parent = boltHolder

		return blackBolt, glowBolt
	end

	local function computeArcEndpoints(entry: AnimatedArcEntry, jitterPhase: number): (Vector3, Vector3, number, number)
		if entry.IsWrap then
			local ang0 = entry.BaseYaw + (math.random() * 2 - 1) * 0.45 + jitterPhase * 0.35
			local ang1 = ang0 + 1.15 + (math.random() * 0.9)
			local rTop = (2.2 + math.random() * 1.4) * rigScale
			local rBot = (3.0 + math.random() * 2.4) * rigScale
			local p0 = Vector3.new(math.cos(ang0) * rTop, (1.6 + math.random() * 1.8) * rigScale, math.sin(ang0) * rTop)
			local p1 = Vector3.new(
				math.cos(ang1) * rBot,
				(groundY - origin.Y) + (math.random() * 0.8) * rigScale,
				math.sin(ang1) * rBot
			)
			local c0 = (math.random() * 2 - 1) * 3.4 * rigScale
			local c1 = (math.random() * 2 - 1) * 3.4 * rigScale
			return p0, p1, c0, c1
		else
			local yaw = entry.BaseYaw + (math.random() * 2 - 1) * 0.28
			local elev = math.clamp(entry.BaseElev + (math.random() * 2 - 1) * 0.22, -0.58, 1.18)
			local len = entry.RayLen * (0.86 + math.random() * 0.28)
			local dir = Vector3.new(math.cos(yaw) * math.cos(elev), math.sin(elev), math.sin(yaw) * math.cos(elev)).Unit
			local p0 = dir * entry.StartRad
			local p1 = dir * len
			local maxCurve = math.min((len - entry.StartRad) * 0.28, 3.8 * rigScale)
			local c0 = (math.random() * 2 - 1) * maxCurve
			local c1 = (math.random() * 2 - 1) * maxCurve
			return p0, p1, c0, c1
		end
	end

	-- 12 explosive radiating lightning arcs (12-20 studs)
	for b = 1, 12 do
		local yawAng = ((b - 1) / 12) * math.pi * 2 + (math.random() - 0.5) * 0.24
		local elevAng = if (b % 4 == 0) then math.rad(-18 - math.random() * 12) else math.rad(-10 + math.random() * 72)
		local rayLen = (12.0 + math.random() * 8.0) * rigScale

		local att0 = Instance.new("Attachment")
		att0.Parent = boltHolder
		local att1 = Instance.new("Attachment")
		att1.Parent = boltHolder

		local coreW0 = 1.65 * rigScale
		local coreW1 = 0.72 * rigScale
		local glowW0 = 3.8 * rigScale
		local glowW1 = 2.2 * rigScale

		local arcSpec: AnimatedArcEntry = {
			IsWrap = false,
			BaseYaw = yawAng,
			BaseElev = elevAng,
			RayLen = rayLen,
			StartRad = (1.6 + (b % 3) * 0.75) * rigScale,
			Att0 = att0,
			Att1 = att1,
			CoreBeam = (nil :: any) :: Beam,
			GlowBeam = (nil :: any) :: Beam,
			CoreW0 = coreW0,
			CoreW1 = coreW1,
			GlowW0 = glowW0,
			GlowW1 = glowW1,
		}
		local p0, p1, c0, c1 = computeArcEndpoints(arcSpec, 0)
		local segFwd = p1 - p0
		att0.CFrame = CFrame.lookAt(p0, p1)
		att1.CFrame = CFrame.lookAt(p1, p1 + segFwd)
		arcSpec.CoreBeam, arcSpec.GlowBeam = createTexturedBoltPair(att0, att1, coreW0, coreW1, glowW0, glowW1, c0, c1, "Rad_" .. tostring(b))
		table.insert(animatedArcs, arcSpec)
	end

	-- 4 curling lightning arcs wrapping around target body and striking ground
	for w = 1, 4 do
		local baseYaw = ((w - 1) / 4) * math.pi * 2 + math.random() * 0.5
		local att0 = Instance.new("Attachment")
		att0.Parent = boltHolder
		local att1 = Instance.new("Attachment")
		att1.Parent = boltHolder

		local coreW0 = 1.55 * rigScale
		local coreW1 = 0.68 * rigScale
		local glowW0 = 3.6 * rigScale
		local glowW1 = 2.0 * rigScale

		local wrapSpec: AnimatedArcEntry = {
			IsWrap = true,
			BaseYaw = baseYaw,
			BaseElev = 0,
			RayLen = 6.0 * rigScale,
			StartRad = 2.0 * rigScale,
			Att0 = att0,
			Att1 = att1,
			CoreBeam = (nil :: any) :: Beam,
			GlowBeam = (nil :: any) :: Beam,
			CoreW0 = coreW0,
			CoreW1 = coreW1,
			GlowW0 = glowW0,
			GlowW1 = glowW1,
		}
		local p0, p1, c0, c1 = computeArcEndpoints(wrapSpec, 0)
		local wrapFwd = p1 - p0
		att0.CFrame = CFrame.lookAt(p0, p1)
		att1.CFrame = CFrame.lookAt(p1, p1 + wrapFwd)
		wrapSpec.CoreBeam, wrapSpec.GlowBeam = createTexturedBoltPair(att0, att1, coreW0, coreW1, glowW0, glowW1, c0, c1, "Wrap_" .. tostring(w))
		table.insert(animatedArcs, wrapSpec)
	end

	-- Optional connecting strike flash arc when ranged/offset (e.g. Gojo at 18.5+ studs)
	local strikeDist = (origin - strikeOrigin).Magnitude
	if strikeDist > 4.5 then
		local localStrike = strikeOrigin - origin
		local linkFwd = -localStrike
		local attHand = Instance.new("Attachment")
		attHand.CFrame = CFrame.lookAt(localStrike, Vector3.zero)
		attHand.Parent = boltHolder

		local attHit = Instance.new("Attachment")
		attHit.CFrame = CFrame.lookAt(Vector3.zero, linkFwd)
		attHit.Parent = boltHolder

		local linkCore, linkGlow = createTexturedBoltPair(
			attHand,
			attHit,
			1.55 * rigScale,
			1.85 * rigScale,
			3.2 * rigScale,
			3.8 * rigScale,
			(math.random() * 2 - 1) * 2.2 * rigScale,
			(math.random() * 2 - 1) * 2.2 * rigScale,
			"StrikeLink"
		)
		table.insert(animatedArcs, {
			IsWrap = false,
			BaseYaw = 0,
			BaseElev = 0,
			RayLen = strikeDist,
			StartRad = 0,
			Att0 = attHand,
			Att1 = attHit,
			CoreBeam = linkCore,
			GlowBeam = linkGlow,
			CoreW0 = 1.55 * rigScale,
			CoreW1 = 1.85 * rigScale,
			GlowW0 = 3.2 * rigScale,
			GlowW1 = 3.8 * rigScale,
		})

		spawn3DBlackFlashBolt(bfModel, strikeOrigin, origin, 8, 1.35 * rigScale, 0.52 * rigScale, 0.34)
	end

	-- RenderStepped flicker (every 0.055s) + smooth taper out (0.42s -> 0.68s) over 0.68s
	local totalArcLife = 0.68
	local taperStart = 0.42
	local flickerStep = 0.055
	local startArcClk = os.clock()
	local lastFlickerClk = startArcClk
	local jitterTick = 0
	local arcConn: RBXScriptConnection? = nil
	arcConn = RunService.RenderStepped:Connect(function()
		local nowClk = os.clock()
		local elapsed = nowClk - startArcClk
		if elapsed >= totalArcLife or not boltHolder.Parent then
			if arcConn then
				arcConn:Disconnect()
			end
			return
		end

		local doJitter = false
		if (nowClk - lastFlickerClk) >= flickerStep then
			lastFlickerClk = nowClk
			jitterTick += 1
			doJitter = true
		end

		local fadeFrac = if elapsed > taperStart
			then math.clamp((elapsed - taperStart) / (totalArcLife - taperStart), 0, 1)
			else 0
		local widthMult = 1 - fadeFrac * 0.78
		local coreTrans = makeBeamAlphaEnvelope(0.04 + 0.96 * fadeFrac)
		local glowTrans = makeBeamAlphaEnvelope(0.10 + 0.90 * fadeFrac)

		for _, arc in ipairs(animatedArcs) do
			if arc.CoreBeam.Parent then
				if doJitter and not string.find(arc.CoreBeam.Name, "StrikeLink", 1, true) then
					local np0, np1, nc0, nc1 = computeArcEndpoints(arc, jitterTick)
					local nfwd = np1 - np0
					if nfwd.Magnitude > 0.1 then
						arc.Att0.CFrame = CFrame.lookAt(np0, np1)
						arc.Att1.CFrame = CFrame.lookAt(np1, np1 + nfwd)
					end
					arc.CoreBeam.CurveSize0 = nc0
					arc.CoreBeam.CurveSize1 = nc1
					arc.GlowBeam.CurveSize0 = -nc0 * 0.65
					arc.GlowBeam.CurveSize1 = -nc1 * 0.65
				elseif doJitter then
					local lc0 = (math.random() * 2 - 1) * 2.2 * rigScale
					local lc1 = (math.random() * 2 - 1) * 2.2 * rigScale
					arc.CoreBeam.CurveSize0 = lc0
					arc.CoreBeam.CurveSize1 = lc1
					arc.GlowBeam.CurveSize0 = -lc0 * 0.65
					arc.GlowBeam.CurveSize1 = -lc1 * 0.65
				end
				arc.CoreBeam.Width0 = arc.CoreW0 * widthMult
				arc.CoreBeam.Width1 = arc.CoreW1 * widthMult
				arc.CoreBeam.Transparency = coreTrans
				arc.GlowBeam.Width0 = arc.GlowW0 * widthMult
				arc.GlowBeam.Width1 = arc.GlowW1 * widthMult
				arc.GlowBeam.Transparency = glowTrans
			end
		end
	end)
	Debris:AddItem(boltHolder, 0.76)

	-- 4. Layer B: 2 Waves of Real 3D Volumetric Multi-Segment Jagged Lightning Forks
	-- Wave 1 (t = 0.00s): 8 primary forks shooting 12-18 studs radially + down to the ground
	for i = 1, 8 do
		local yaw = ((i - 1) / 8) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local isGroundSlam = (i == 2 or i == 5 or i == 7)
		local targetEnd: Vector3
		if isGroundSlam then
			local gRad = (9.5 + math.random() * 6.5) * rigScale
			targetEnd = Vector3.new(origin.X + math.cos(yaw) * gRad, groundY, origin.Z + math.sin(yaw) * gRad)
		else
			local elev = math.rad(-8 + math.random() * 62)
			local rayLen = (12.0 + math.random() * 6.0) * rigScale
			local dir = Vector3.new(math.cos(yaw) * math.cos(elev), math.sin(elev), math.sin(yaw) * math.cos(elev)).Unit
			targetEnd = origin + dir * rayLen
		end
		local thick = (0.50 + math.random() * 0.20) * rigScale
		spawn3DBlackFlashBolt(bfModel, origin, targetEnd, 6, 1.65 * rigScale, thick, 0.38)
	end

	-- Wave 2 (t = 0.14s): 6 secondary crackling aftershock forks snapping outward & curling around impact zone
	task.delay(0.14, function()
		if not bfModel.Parent then
			return
		end
		for j = 1, 6 do
			local yaw = ((j - 1) / 6) * math.pi * 2 + 0.32 + (math.random() - 0.5) * 0.42
			local startPos: Vector3
			local endPos: Vector3
			if j <= 4 then
				startPos = origin + Vector3.new((math.random() * 2 - 1) * 1.2 * rigScale, (math.random() * 2 - 1) * 1.2 * rigScale, (math.random() * 2 - 1) * 1.2 * rigScale)
				local elev = math.rad(-22 + math.random() * 76)
				local len = (10.5 + math.random() * 6.5) * rigScale
				local dir = Vector3.new(math.cos(yaw) * math.cos(elev), math.sin(elev), math.sin(yaw) * math.cos(elev)).Unit
				endPos = origin + dir * len
			else
				local a0 = yaw
				local a1 = yaw + 1.8
				local rad = (3.4 + math.random() * 2.2) * rigScale
				startPos = origin + Vector3.new(math.cos(a0) * rad, (1.2 + math.random() * 1.6) * rigScale, math.sin(a0) * rad)
				endPos = Vector3.new(origin.X + math.cos(a1) * rad * 1.4, groundY + math.random() * 1.2 * rigScale, origin.Z + math.sin(a1) * rad * 1.4)
			end
			local thick = (0.42 + math.random() * 0.18) * rigScale
			spawn3DBlackFlashBolt(bfModel, startPos, endPos, 6, 1.85 * rigScale, thick, 0.42)
		end
	end)

	-- 5. Swirling Crimson-Black Cursed Energy Smoke (14 puffs, LightEmission = 0.15)
	local smokeEmitter = Instance.new("ParticleEmitter")
	smokeEmitter.Name = "BlackFlashCursedSmoke"
	smokeEmitter.Texture = VFXAssets.Textures.Ptc_DarkWispySmoke
	smokeEmitter.LightEmission = 0.10
	smokeEmitter.LightInfluence = 0
	smokeEmitter.Rate = 0
	smokeEmitter.Lifetime = NumberRange.new(0.42, 0.65)
	smokeEmitter.Speed = NumberRange.new(10 * rigScale, 24 * rigScale)
	smokeEmitter.SpreadAngle = Vector2.new(180, 180)
	smokeEmitter.Drag = 4.2
	smokeEmitter.Rotation = NumberRange.new(0, 360)
	smokeEmitter.RotSpeed = NumberRange.new(-280, 280)
	smokeEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.0 * rigScale),
		NumberSequenceKeypoint.new(0.45, 5.4 * rigScale),
		NumberSequenceKeypoint.new(1, 7.6 * rigScale),
	})
	smokeEmitter.Color = ColorSequence.new(darkSmokeStart, darkSmokeEnd)
	smokeEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(0.6, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	smokeEmitter.Parent = bfCoreAnchor
	smokeEmitter:Emit(14)

	-- 6. High-Velocity Crimson (45) & Jet-Black (30) Sparks using Ptc_SparkStreak
	local redSparks = Instance.new("ParticleEmitter")
	redSparks.Name = "BlackFlashCrimsonSparks"
	redSparks.Texture = VFXAssets.Textures.Ptc_SparkStreak
	redSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	redSparks.LightEmission = 0.68
	redSparks.LightInfluence = 0
	redSparks.Rate = 0
	redSparks.Lifetime = NumberRange.new(0.24, 0.44)
	redSparks.Speed = NumberRange.new(30 * rigScale, 68 * rigScale)
	redSparks.SpreadAngle = Vector2.new(180, 180)
	redSparks.Drag = 3.2
	redSparks.Squash = NumberSequence.new(1.6, 2.8)
	redSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.50 * rigScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	redSparks.Color = ColorSequence.new(crimson, Color3.fromRGB(255, 175, 185))
	redSparks.Transparency = NumberSequence.new(0, 1)
	redSparks.Parent = bfCoreAnchor
	redSparks:Emit(45)

	local blackSparks = Instance.new("ParticleEmitter")
	blackSparks.Name = "BlackFlashDarkFlecks"
	blackSparks.Texture = VFXAssets.Textures.Ptc_SparkStreak
	blackSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	blackSparks.LightEmission = 0
	blackSparks.LightInfluence = 0
	blackSparks.Rate = 0
	blackSparks.Lifetime = NumberRange.new(0.26, 0.46)
	blackSparks.Speed = NumberRange.new(26 * rigScale, 58 * rigScale)
	blackSparks.SpreadAngle = Vector2.new(180, 180)
	blackSparks.Drag = 3.0
	blackSparks.Squash = NumberSequence.new(1.6, 2.8)
	blackSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.52 * rigScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	blackSparks.Color = ColorSequence.new(darkSpark, Color3.fromRGB(24, 4, 10))
	blackSparks.Transparency = NumberSequence.new(0, 1)
	blackSparks.Parent = bfCoreAnchor
	blackSparks:Emit(30)

	Debris:AddItem(bfModel, 0.90)

	if isLocal then
		triggerBlackFlashImpactPunch(origin)
	end
end

function UnitCombatMotion.SpawnBasicAttackVFX(
	vfxFolder: Instance,
	unitId: string,
	comboStep: number,
	rootPos: Vector3,
	facingYaw: number,
	rigScale: number,
	accentColor: Color3,
	isLocal: boolean?,
	isBlackFlashOverride: boolean?,
	targetPos: Vector3?
)
	local atkStyle = UnitCombatMotion.GetUnitStyles(unitId)
	local baseCF = CFrame.new(rootPos) * CFrame.Angles(0, facingYaw, 0)
	local fwdPos = baseCF * CFrame.new(0, 0.1 * rigScale, -2.6 * rigScale)
	local isFinisher = (comboStep == 4)
	local isJJKBlackFlash = (isBlackFlashOverride == true)

	if isJJKBlackFlash then
		local strikeOrigin = (baseCF * CFrame.new(0.95 * rigScale, 0.35 * rigScale, -1.6 * rigScale)).Position
		local impactPos: Vector3
		if targetPos and (targetPos - rootPos).Magnitude <= 28 then
			impactPos = Vector3.new(targetPos.X, math.max(rootPos.Y, targetPos.Y + 0.5), targetPos.Z)
		else
			impactPos = (baseCF * CFrame.new(0, 0.2 * rigScale, -3.2 * rigScale)).Position
		end
		local flatLook = Vector3.new(impactPos.X - rootPos.X, 0, impactPos.Z - rootPos.Z)
		local impactLookDir = if flatLook.Magnitude > 0.05 then flatLook.Unit else baseCF.LookVector
		local impactCF = CFrame.lookAt(impactPos, impactPos + impactLookDir)
		spawnBlackFlashVFX(vfxFolder, impactCF, strikeOrigin, rigScale, isLocal ~= false)
		return
	end

	-- Resolve hitPos aimed directly at targetPos when within 42 studs
	local originHeightPos = Vector3.new(rootPos.X, rootPos.Y + 0.2 * rigScale, rootPos.Z)
	local hitPos: Vector3
	if targetPos and (targetPos - rootPos).Magnitude <= 42 then
		hitPos = Vector3.new(targetPos.X, rootPos.Y + 0.2 * rigScale, targetPos.Z)
	else
		hitPos = (baseCF * CFrame.new(0, 0.2 * rigScale, -5.5 * rigScale)).Position
	end
	local toHitVec = hitPos - originHeightPos
	local aimDist = math.max(2.2 * rigScale, toHitVec.Magnitude)
	local aimDir = if toHitVec.Magnitude > 0.05 then toHitVec.Unit else baseCF.LookVector
	local aimCF = CFrame.lookAt(originHeightPos, originHeightPos + aimDir)
	local hitLookCF = CFrame.lookAt(hitPos, hitPos + aimDir)
	local handOrigin = (aimCF * CFrame.new(0.75 * rigScale, 0.22 * rigScale, -1.35 * rigScale)).Position
	local white = Color3.new(1, 1, 1)

	if atkStyle == "Blade" then
		if comboStep == 3 then
			-- Whirlwind 360° StudioVFX BasicBladeSlash dual counter-tilted sweeps + hit flash (ZERO legacy VFXAssets!)
			spawnCrescentArc(vfxFolder, baseCF * CFrame.new(0, 0.16 * rigScale, 0), 14, 3.35 * rigScale, 0.30 * rigScale, accentColor, 0.26)
			spawnCrescentArc(
				vfxFolder,
				baseCF * CFrame.new(0, 0.24 * rigScale, 0) * CFrame.Angles(0, math.rad(180), 0),
				-16,
				3.15 * rigScale,
				0.26 * rigScale,
				white:Lerp(accentColor, 0.45),
				0.24
			)
			VFXToolkit.SpawnSakugaHitFlash(vfxFolder, hitPos, accentColor, 1.15 * rigScale)
		else
			-- Steps 1, 2, 4: StudioVFX BasicBladeSlash arc at caster + flying BasicBladeSlash crescent wave -> hitPos + hit flash
			local slashRoll = if comboStep == 1 then -34 elseif comboStep == 2 then 146 else 90
			local arcRad = (if isFinisher then 3.5 else 2.95) * rigScale
			local arcThick = (if isFinisher then 0.36 else 0.26) * rigScale
			spawnCrescentArc(vfxFolder, aimCF * CFrame.new(0, 0.10 * rigScale, -0.5 * rigScale), slashRoll, arcRad, arcThick, accentColor, if isFinisher then 0.26 else 0.22)

			local waveStartCF = aimCF * CFrame.new(0, 0.05 * rigScale, -1.6 * rigScale) * CFrame.Angles(0, 0, math.rad(slashRoll))
			local waveEndCF = hitLookCF * CFrame.Angles(0, 0, math.rad(slashRoll))
			local waveScale = (if isFinisher then 1.20 else 0.92) * rigScale
			spawnBasicBladeSlashWave(vfxFolder, waveStartCF, waveEndCF, waveScale, accentColor, 0.20)
			task.delay(0.11, function()
				if not vfxFolder.Parent then
					return
				end
				VFXToolkit.SpawnSakugaHitFlash(vfxFolder, hitPos, accentColor, (if isFinisher then 1.45 else 1.05) * rigScale)
			end)
		end
	elseif atkStyle == "Kick" then
		local fieryCol = accentColor:Lerp(Color3.fromRGB(255, 165, 55), 0.35)
		local roll = if comboStep == 1 then 8 elseif comboStep == 2 then 38 elseif comboStep == 3 then 12 else 90
		spawnCrescentArc(vfxFolder, aimCF * CFrame.new(0, 0.10 * rigScale, -0.45 * rigScale), roll, (if isFinisher then 3.4 else 2.8) * rigScale, (if isFinisher then 0.34 else 0.28) * rigScale, fieryCol, 0.24)
		if comboStep == 3 then
			spawnCrescentArc(vfxFolder, aimCF * CFrame.new(0, 0.25 * rigScale, -0.45 * rigScale), -24, 3.1 * rigScale, 0.26 * rigScale, accentColor, 0.24)
		end

		-- 3D Mesh_WindCone sonicboom shockwave bursting toward hitPos
		local coneStartCF = aimCF * CFrame.new(0, 0, -1.8 * rigScale)
		local coneEndCF = hitLookCF
		VFXToolkit.SpawnVFXMesh(
			vfxFolder,
			"Mesh_WindCone",
			Vector3.new(2.2 * rigScale, 2.2 * rigScale, 2.8 * rigScale),
			coneStartCF,
			fieryCol,
			Enum.Material.Neon,
			0.10,
			0.20,
			{
				CFrame = coneEndCF,
				Size = Vector3.new(4.6 * rigScale, 4.6 * rigScale, 4.2 * rigScale),
				Transparency = 1,
			}
		)

		-- 3D ground rock shards (Mesh_DebrisRock) + 3D impact star at hitPos
		local kickFloorY = VFXToolkit.ResolveFloorY(hitPos)
		for rIdx = 1, 3 do
			local rAng = ((rIdx - 1) / 3) * math.pi * 2 + math.random() * 0.8
			local rStart = Vector3.new(hitPos.X + math.cos(rAng) * 0.9 * rigScale, kickFloorY + 0.35, hitPos.Z + math.sin(rAng) * 0.9 * rigScale)
			local rEnd = rStart + Vector3.new(math.cos(rAng) * 3.2 * rigScale, (2.2 + math.random() * 1.4) * rigScale, math.sin(rAng) * 3.2 * rigScale)
			local rSz = Vector3.new(0.55, 0.72, 0.52) * rigScale
			VFXToolkit.SpawnVFXMesh(
				vfxFolder,
				"Mesh_DebrisRock",
				rSz,
				CFrame.new(rStart) * CFrame.Angles(math.random() * 4, math.random() * 4, math.random() * 4),
				Color3.fromRGB(78, 72, 68),
				Enum.Material.Slate,
				0.04,
				0.34,
				{
					CFrame = CFrame.new(rEnd) * CFrame.Angles(math.random() * 8, math.random() * 8, math.random() * 8),
					Size = rSz * 0.35,
					Transparency = 1,
				}
			)
		end
		VFXToolkit.SpawnSakugaHitFlash(vfxFolder, hitPos, fieryCol, (if isFinisher then 1.40 else 1.05) * rigScale)
	elseif atkStyle == "Caster" then
		-- 3D multi-layered energy projectile (Mesh_SwirlSphere) with helical 3D trail beam from hand -> hitPos over 0.16s
		local orbDia = (if isFinisher then 2.05 else 1.45) * rigScale
		local projStartCF = CFrame.lookAt(handOrigin, hitPos)
		local projOrb = VFXToolkit.SpawnVFXMesh(
			vfxFolder,
			"Mesh_SwirlSphere",
			Vector3.new(orbDia, orbDia, orbDia),
			projStartCF,
			accentColor,
			Enum.Material.Neon,
			0.08
		)
		local trailStartAnchor = makeSafeFXPart(vfxFolder, "CasterTrailOrigin", Enum.PartType.Ball, Vector3.new(0.15, 0.15, 0.15), projStartCF, accentColor, Enum.Material.SmoothPlastic, 1)
		local tAtt0 = Instance.new("Attachment")
		tAtt0.Parent = trailStartAnchor
		local tAtt1 = Instance.new("Attachment")
		tAtt1.Parent = projOrb
		local helixBeam = Instance.new("Beam")
		helixBeam.Attachment0 = tAtt0
		helixBeam.Attachment1 = tAtt1
		helixBeam.Texture = VFXAssets.Textures.Beam_EnergySpiral
		helixBeam.TextureMode = Enum.TextureMode.Wrap
		helixBeam.TextureLength = 5
		helixBeam.TextureSpeed = 6.5
		helixBeam.Width0 = 0.65 * rigScale
		helixBeam.Width1 = 1.15 * rigScale
		helixBeam.CurveSize0 = 1.4 * rigScale
		helixBeam.CurveSize1 = -1.4 * rigScale
		helixBeam.FaceCamera = true
		helixBeam.LightEmission = 0.92
		helixBeam.Brightness = 4.5
		helixBeam.LightInfluence = 0
		helixBeam.Color = ColorSequence.new(white, accentColor)
		helixBeam.Transparency = NumberSequence.new(0.06)
		helixBeam.Parent = trailStartAnchor

		TweenService:Create(projOrb, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = hitLookCF * CFrame.Angles(math.rad(90), math.rad(180), 0),
			Size = Vector3.new(orbDia * 1.45, orbDia * 1.45, orbDia * 1.45),
			Transparency = 1,
		}):Play()
		Debris:AddItem(projOrb, 0.22)
		Debris:AddItem(trailStartAnchor, 0.24)

		-- 3D multi-layer energy beam pulse (inner #FFFFFF Neon cylinder + outer accentColor Neon cylinder + 3D zig-zag lightning arc)
		local beamVec = hitPos - handOrigin
		local beamLen = math.max(1.5, beamVec.Magnitude)
		local beamMid = (handOrigin + hitPos) * 0.5
		local cylCF = CFrame.lookAt(beamMid, hitPos) * CFrame.Angles(0, math.pi * 0.5, 0)
		local coreDia = (if isFinisher then 0.52 else 0.36) * rigScale
		local outerDia = coreDia * 1.75

		local coreBeamCyl = makeSafeFXPart(vfxFolder, "CasterBeamCoreCyl", Enum.PartType.Cylinder, Vector3.new(beamLen, coreDia, coreDia), cylCF, white, Enum.Material.Neon, 0)
		local outerBeamCyl = makeSafeFXPart(vfxFolder, "CasterBeamOuterCyl", Enum.PartType.Cylinder, Vector3.new(beamLen, outerDia, outerDia), cylCF, accentColor, Enum.Material.Neon, 0.22)
		local beamTI = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(coreBeamCyl, beamTI, {
			Size = Vector3.new(beamLen, 0.04, 0.04),
			Transparency = 1,
		}):Play()
		TweenService:Create(outerBeamCyl, beamTI, {
			Size = Vector3.new(beamLen, outerDia * 1.35, outerDia * 1.35),
			Transparency = 1,
		}):Play()
		Debris:AddItem(coreBeamCyl, 0.26)
		Debris:AddItem(outerBeamCyl, 0.26)

		VFXToolkit.SpawnLightningArcs(vfxFolder, handOrigin, hitPos, {
			ArcCount = 2,
			Color = accentColor,
			CoreColor = white,
			Width = 0.62 * rigScale,
			Jitter = 1.25 * rigScale,
			LifeSec = 0.20,
			Segments = 7,
		})

		-- Detonate at hitPos with 3D Mesh_ShockRing + 6-point 3D WedgePart impact star
		task.delay(0.12, function()
			if not vfxFolder.Parent then
				return
			end
			VFXToolkit.SpawnVFXMesh(
				vfxFolder,
				"Mesh_ShockRing",
				Vector3.new(1.5 * rigScale, 0.24 * rigScale, 1.5 * rigScale),
				hitLookCF * CFrame.Angles(math.rad(90), 0, 0),
				accentColor,
				Enum.Material.Neon,
				0.06,
				0.24,
				{
					Size = Vector3.new((if isFinisher then 7.2 else 5.2) * rigScale, 0.12 * rigScale, (if isFinisher then 7.2 else 5.2) * rigScale),
					Transparency = 1,
				}
			)
			VFXToolkit.SpawnSakugaHitFlash(vfxFolder, hitPos, accentColor, (if isFinisher then 1.45 else 1.05) * rigScale)
		end)
	else
		-- Martial: 3D Mesh_GiantFist (or Mesh_GiantPalm on step 2) phantom construct lunging fwdPos -> hitPos + WindCone + 2 ShockRings + lightning + 6-ray star
		local handMeshName = if comboStep == 2 then "Mesh_GiantPalm" else "Mesh_GiantFist"
		local handStartCF = CFrame.lookAt(fwdPos.Position, fwdPos.Position + aimDir)
		local fistSz = (if isFinisher then 2.9 else 2.2) * rigScale
		VFXToolkit.SpawnVFXMesh(
			vfxFolder,
			handMeshName,
			Vector3.new(fistSz, fistSz * 0.85, fistSz * 1.15),
			handStartCF,
			accentColor,
			Enum.Material.Neon,
			0.10,
			0.18,
			{
				CFrame = hitLookCF,
				Size = Vector3.new(fistSz * 1.38, fistSz * 1.15, fistSz * 1.45),
				Transparency = 1,
			}
		)

		-- 3D Mesh_WindCone Mach shockwave
		VFXToolkit.SpawnVFXMesh(
			vfxFolder,
			"Mesh_WindCone",
			Vector3.new(2.2 * rigScale, 2.2 * rigScale, 2.8 * rigScale),
			handStartCF,
			accentColor:Lerp(white, 0.25),
			Enum.Material.Neon,
			0.10,
			0.22,
			{
				CFrame = hitLookCF,
				Size = Vector3.new(5.2 * rigScale, 5.2 * rigScale, 4.4 * rigScale),
				Transparency = 1,
			}
		)

		-- 2 3D polygonal Mesh_ShockRing pressure waves perpendicular to aimDir
		for ringIdx = 1, 2 do
			local startRPos = fwdPos.Position:Lerp(hitPos, if ringIdx == 1 then 0.25 else 0.72)
			local ringCF = CFrame.lookAt(startRPos, startRPos + aimDir) * CFrame.Angles(math.rad(90), 0, 0)
			local startDia = (1.4 + ringIdx * 0.5) * rigScale
			local endDia = (if isFinisher then 6.8 else 4.8) * rigScale * (if ringIdx == 1 then 0.85 else 1.12)
			VFXToolkit.SpawnVFXMesh(
				vfxFolder,
				"Mesh_ShockRing",
				Vector3.new(startDia, 0.22 * rigScale, startDia),
				ringCF,
				if ringIdx == 1 then accentColor else white,
				Enum.Material.Neon,
				0.06,
				0.24,
				{
					CFrame = ringCF * CFrame.new(0, -1.6 * rigScale, 0),
					Size = Vector3.new(endDia, 0.12 * rigScale, endDia),
					Transparency = 1,
				}
			)
		end

		-- 3D zig-zag ki/Haki lightning bolts + 6-ray impact star at hitPos
		VFXToolkit.SpawnLightningArcs(vfxFolder, fwdPos.Position, hitPos, {
			ArcCount = 2,
			Color = accentColor,
			CoreColor = white,
			Width = 0.72 * rigScale,
			Jitter = math.clamp(aimDist * 0.20, 0.9, 2.0) * rigScale,
			LifeSec = 0.20,
			Segments = 7,
		})
		VFXToolkit.SpawnSakugaHitFlash(vfxFolder, hitPos, accentColor, (if isFinisher then 1.45 else 1.10) * rigScale)
	end

	-- Combo Finisher (Step 4 for ALL styles): 3D crater ground impact + subtle impact CameraJuice
	if isFinisher then
		local floorY = VFXToolkit.ResolveFloorY(hitPos)
		VFXToolkit.SpawnCleanGroundImpact(vfxFolder, Vector3.new(hitPos.X, floorY, hitPos.Z), {
			Radius = 5.5 * rigScale,
			PrimaryColor = accentColor,
			SecondaryColor = white,
			LifeSec = 0.95,
			RockCount = 6,
			WithCrater = true,
			WithScorch = true,
		})
		VFXToolkit.CameraJuice({
			Tier = "Impact",
			Epicenter = hitPos,
			Intensity = 0.55,
			Duration = 0.18,
			FovPunch = 3.5,
			HitstopSec = 0.03,
			IsLocal = isLocal,
		})
	end
end

return UnitCombatMotion
