--!strict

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
UnitCombatMotion.ANTICIPATION_FRACTIONS = { 0.18, 0.20, 0.22, 0.30 }

function UnitCombatMotion.GetAnticipationFraction(comboStep: number): number
	local idx = math.clamp(math.floor(comboStep), 1, 4)
	return UnitCombatMotion.ANTICIPATION_FRACTIONS[idx] or 0.20
end

local UNIT_COMBO_SIGNATURES: { [string]: { TwistDeg: number, LiftY: number, LungeScale: number } } = {
	Bulma = { TwistDeg = 6, LiftY = 0.0, LungeScale = 0.72 },
	Chopper = { TwistDeg = -8, LiftY = 0.04, LungeScale = 0.90 },
	MrSatan = { TwistDeg = 14, LiftY = 0.02, LungeScale = 1.08 },
	Sakura = { TwistDeg = -12, LiftY = 0.05, LungeScale = 1.15 },
	Neji = { TwistDeg = 10, LiftY = 0.02, LungeScale = 0.95 },
	Gon = { TwistDeg = -10, LiftY = 0.06, LungeScale = 1.22 },
	Sanji = { TwistDeg = 16, LiftY = 0.14, LungeScale = 1.20 },
	ZeroTwo = { TwistDeg = 13, LiftY = 0.09, LungeScale = 1.25 },
	Genos = { TwistDeg = -7, LiftY = 0.04, LungeScale = 0.85 },
	Choso = { TwistDeg = 5, LiftY = 0.02, LungeScale = 0.78 },
	Luffy = { TwistDeg = -15, LiftY = 0.11, LungeScale = 1.28 },
	Zoro = { TwistDeg = 18, LiftY = 0.03, LungeScale = 1.18 },
	Ichigo = { TwistDeg = -17, LiftY = 0.07, LungeScale = 1.22 },
	Killua = { TwistDeg = 19, LiftY = 0.10, LungeScale = 1.32 },
	KanekiKen = { TwistDeg = -14, LiftY = 0.06, LungeScale = 1.16 },
	Dio = { TwistDeg = 11, LiftY = 0.08, LungeScale = 0.92 },
	Vegeta = { TwistDeg = -9, LiftY = 0.12, LungeScale = 0.88 },
	Akainu = { TwistDeg = 15, LiftY = 0.0, LungeScale = 1.10 },
	Garou = { TwistDeg = -18, LiftY = 0.05, LungeScale = 1.24 },
	MajinBuu = { TwistDeg = 12, LiftY = 0.08, LungeScale = 1.05 },
	Gojo = { TwistDeg = -6, LiftY = 0.16, LungeScale = 0.80 },
	Goku = { TwistDeg = 9, LiftY = 0.13, LungeScale = 1.02 },
	Aizen = { TwistDeg = 7, LiftY = 0.10, LungeScale = 0.84 },
	Muzan = { TwistDeg = -13, LiftY = 0.06, LungeScale = 1.12 },
	Sukuna = { TwistDeg = 17, LiftY = 0.04, LungeScale = 1.18 },
	Saitama = { TwistDeg = -5, LiftY = 0.0, LungeScale = 1.36 },
}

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
	-- Martial
	Goku = "Martial",
	Vegeta = "Martial",
	Luffy = "Martial",
	Dio = "Martial",
	Sakura = "Martial",
	Neji = "Martial",
	Akainu = "Martial",
	Garou = "Martial",
	Saitama = "Martial",
	Gon = "Martial",
	Killua = "Martial",
	MrSatan = "Martial",
	MajinBuu = "Martial",
	KanekiKen = "Martial",
	Chopper = "Martial",

	-- Blade
	Zoro = "Blade",
	Ichigo = "Blade",
	Aizen = "Blade",

	-- Kick
	Sanji = "Kick",

	-- Caster
	Gojo = "Caster",
	Sukuna = "Caster",
	Bulma = "Caster",
	Muzan = "Caster",
	ZeroTwo = "Caster",
	Genos = "Caster",
	Choso = "Caster",
}

local MOVE_STYLE_BY_UNIT: { [string]: MoveStyle } = {
	Goku = "DBZFlight",
	Saitama = "DBZFlight",
	Vegeta = "CrossedArmsFlight",
	MajinBuu = "CrossedArmsFlight",
	Gojo = "InfinityFloat",
	Aizen = "InfinityFloat",
	Sanji = "PocketsGentleman",
	Zoro = "SwordsmanCool",
	Ichigo = "SwordsmanCool",
	Sukuna = "CurseKingSwagger",
	Dio = "CurseKingSwagger",
	Muzan = "CurseKingSwagger",
	Akainu = "YonkoHeavy",
	Luffy = "PirateEnergetic",
	Chopper = "PirateEnergetic",
	Gon = "PirateEnergetic",
	Killua = "PirateEnergetic",
	Garou = "MartialNatural",
	Neji = "MartialNatural",
	Sakura = "MartialNatural",
	MrSatan = "MartialNatural",
	Genos = "MartialNatural",
	ZeroTwo = "MartialNatural",
	Bulma = "MartialNatural",
	Choso = "MartialNatural",
	KanekiKen = "MartialNatural",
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

function UnitCombatMotion.GetComboStepVariant(unitId: string, comboStep: number): (AttackStyle, number, number)
	local atk = ATTACK_STYLE_BY_UNIT[unitId] or "Martial"
	local step = math.clamp(math.floor(comboStep), 1, 4)
	return atk, step, UnitCombatMotion.GetAnticipationFraction(step)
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
	baseHoverY: number
): (R15PoseTransforms, number, number, boolean)
	if stepIdx == 1 then
		-- Hit 1: Diagonal Downward Cleave (Right-high -> Left-low)
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				Root = Vector3.new(4, -14, 0),
				Waist = Vector3.new(4, -28, 0),
				Neck = Vector3.new(-4, 34, 0),
				LeftShoulder = Vector3.new(28, 12, -26),
				LeftElbow = Vector3.new(48, 0, 0),
				RightShoulder = Vector3.new(138, -22, 26),
				RightElbow = Vector3.new(34, 0, 0),
				RightWrist = Vector3.new(-24, 0, -14),
				LeftHip = Vector3.new(18, 6, -6),
				RightHip = Vector3.new(-18, -6, 6),
				LeftKnee = Vector3.new(-22, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(-14, 18, 0),
				Waist = Vector3.new(-12, 30, 0),
				Neck = Vector3.new(16, -38, 0),
				LeftShoulder = Vector3.new(-24, -14, -30),
				LeftElbow = Vector3.new(38, 0, 0),
				RightShoulder = Vector3.new(18, 34, -16),
				RightElbow = Vector3.new(10, 0, 0),
				RightWrist = Vector3.new(-28, 18, -16),
				LeftHip = Vector3.new(34, 8, -8),
				RightHip = Vector3.new(-28, -8, 8),
				LeftKnee = Vector3.new(-32, 0, 0),
				RightKnee = Vector3.new(-10, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(-6, 12, 0),
				Waist = Vector3.new(-4, 18, 0),
				RightShoulder = Vector3.new(24, 16, 12),
				RightElbow = Vector3.new(40, 0, 0),
			}),
			LungeMax = 0.42,
			HoverPeak = 0,
		}, t, baseIdle, baseHoverY)
	elseif stepIdx == 2 then
		-- Hit 2: Reverse Rising Slash (Left-low -> Right-high)
		return evalThreePhaseCombo({
			Start = baseIdle,
			Windup = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.14, 0),
				Root = Vector3.new(-12, 16, 0),
				Waist = Vector3.new(-10, 26, 0),
				Neck = Vector3.new(12, -32, 0),
				LeftShoulder = Vector3.new(-12, 10, -24),
				RightShoulder = Vector3.new(-16, 32, -24),
				RightElbow = Vector3.new(34, 0, 0),
				RightWrist = Vector3.new(-18, 10, -14),
				LeftHip = Vector3.new(28, 8, -8),
				RightHip = Vector3.new(-22, -8, 8),
				LeftKnee = Vector3.new(-36, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				Root = Vector3.new(6, -14, 0),
				Waist = Vector3.new(8, -24, 0),
				Neck = Vector3.new(-6, 30, 0),
				LeftShoulder = Vector3.new(-22, -10, -34),
				LeftElbow = Vector3.new(40, 0, 0),
				RightShoulder = Vector3.new(128, -22, 26),
				RightElbow = Vector3.new(14, 0, 0),
				RightWrist = Vector3.new(-24, -12, 16),
				LeftHip = Vector3.new(-18, 6, -6),
				RightHip = Vector3.new(30, -6, 6),
				RightKnee = Vector3.new(-26, 0, 0),
			}),
			Recover = buildPoseFromDeg({
				Root = Vector3.new(0, -8, 0),
				Waist = Vector3.new(0, -12, 0),
				RightShoulder = Vector3.new(68, -8, 22),
				RightElbow = Vector3.new(44, 0, 0),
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
				LeftShoulder = Vector3.new(36, 12, -38),
				LeftKnee = Vector3.new(-26, 0, 0),
				RightKnee = Vector3.new(-24, 0, 0),
			}),
			Strike = buildPoseFromDeg({
				RootPos = Vector3.new(0, -0.12, 0),
				Root = Vector3.new(-12, 0, 8),
				Waist = Vector3.new(-10, -22, 0),
				Neck = Vector3.new(10, 18, 0),
				LeftShoulder = Vector3.new(20, -12, -52),
				LeftElbow = Vector3.new(28, 0, 0),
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
				RightShoulder = Vector3.new(34, 14, 24),
				RightElbow = Vector3.new(48, 0, 0),
			}),
			LungeMax = 0.55,
			HoverPeak = 0.12,
			SpinYawTotalDeg = -360,
		}, t, baseIdle, baseHoverY)
	end

	-- Hit 4 (Finisher): Two-Handed Overhead Guillotine Slam
	return evalThreePhaseCombo({
		Start = baseIdle,
		Windup = buildPoseFromDeg({
			Root = Vector3.new(12, 0, 0),
			Waist = Vector3.new(14, 0, 0),
			Neck = Vector3.new(-8, 0, 0),
			LeftShoulder = Vector3.new(155, 22, -16),
			RightShoulder = Vector3.new(155, -22, 16),
			LeftElbow = Vector3.new(22, 0, 0),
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
			Waist = Vector3.new(-26, 0, 0),
			Neck = Vector3.new(28, 0, 0),
			LeftShoulder = Vector3.new(16, 20, -14),
			RightShoulder = Vector3.new(16, -20, 14),
			LeftElbow = Vector3.new(18, 0, 0),
			RightElbow = Vector3.new(18, 0, 0),
			LeftWrist = Vector3.new(-26, 0, 0),
			RightWrist = Vector3.new(-26, 0, 0),
			LeftHip = Vector3.new(36, 8, -10),
			RightHip = Vector3.new(-16, -8, 10),
			LeftKnee = Vector3.new(-44, 0, 0),
			RightKnee = Vector3.new(-22, 0, 0),
		}),
		Recover = buildPoseFromDeg({
			Root = Vector3.new(-8, 0, 0),
			Waist = Vector3.new(-10, 0, 0),
			LeftShoulder = Vector3.new(32, 14, -14),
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
			atkPose, atkHoverY, atkLungeZ, isSpin = computeBladeCombo(stepIdx, normT, basePose, baseHoverY)
		elseif atkStyle == "Kick" then
			atkPose, atkHoverY, atkLungeZ, isSpin = computeKickCombo(stepIdx, normT, basePose, baseHoverY)
		elseif atkStyle == "Caster" then
			atkPose, atkHoverY, atkLungeZ, isSpin = computeCasterCombo(stepIdx, normT, basePose, baseHoverY)
		else
			atkPose, atkHoverY, atkLungeZ, isSpin = computeMartialCombo(stepIdx, normT, basePose, baseHoverY)
		end

		local sig = UNIT_COMBO_SIGNATURES[unitId]
		if sig then
			local anticFrac = UnitCombatMotion.GetAnticipationFraction(stepIdx)
			local swingWeight = math.sin(clamp01((normT - anticFrac * 0.4) / math.max(0.2, 1 - anticFrac * 0.4)) * math.pi)
			local dir = if stepIdx % 2 == 1 then 1 else -1
			local twistRad = math.rad(sig.TwistDeg * dir * swingWeight * (if stepIdx == 4 then 1.25 else 0.85))
			atkPose.Waist = atkPose.Waist * CFrame.Angles(0, twistRad, 0)
			atkHoverY += sig.LiftY * swingWeight
			atkLungeZ *= sig.LungeScale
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

function UnitCombatMotion.SpawnBasicAttackVFX(
	_vfxFolder: Instance,
	_unitId: string,
	_comboStep: number,
	_rootPos: Vector3,
	_facingYaw: number,
	_rigScale: number,
	_accentColor: Color3,
	_isLocal: boolean?,
	_isBlackFlashOverride: boolean?,
	_targetPos: Vector3?
)
	return
end

return UnitCombatMotion
