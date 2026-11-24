--!strict

local SkillRegistry = {}

export type SkillTier = number

export type JointPoseMap = { [string]: CFrame }

export type SkillKeyframe = {
	Time: number,
	Duration: number,
	EasingStyle: Enum.EasingStyle,
	EasingDirection: Enum.EasingDirection,
	Pose: JointPoseMap,
	MicroShakeAmp: number?,
	MicroShakeFreq: number?,
}

export type SkillPalette = {
	Core: Color3,
	Primary: Color3,
	Secondary: Color3,
}

export type UnitSkillData = {
	UnitId: string,
	SkillName: string,
	Tier: SkillTier,
	Duration: number,
	Palette: SkillPalette,
	Keyframes: { SkillKeyframe },
	VFXPreset: string,
}

local function deg(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function fullRecoveryPose(): JointPoseMap
	return {
		Root = CFrame.identity,
		Waist = CFrame.identity,
		Neck = CFrame.identity,
		LeftShoulder = CFrame.identity,
		LeftElbow = CFrame.identity,
		LeftWrist = CFrame.identity,
		RightShoulder = CFrame.identity,
		RightElbow = CFrame.identity,
		RightWrist = CFrame.identity,
		LeftHip = CFrame.identity,
		LeftKnee = CFrame.identity,
		LeftAnkle = CFrame.identity,
		RightHip = CFrame.identity,
		RightKnee = CFrame.identity,
		RightAnkle = CFrame.identity,
	}
end

-- Helper for DB_Goku Kamehameha Charge Pose (0.00s -> 0.42s)
local KAMEHAMEHA_CHARGE_POSE: JointPoseMap = {
	Root = CFrame.new(0, -0.55, 0) * deg(0, 34, 0),
	Waist = deg(-10, 26, 0),
	Neck = deg(4, -48, 0),
	LeftHip = deg(36, 0, -6),
	LeftKnee = deg(-52, 0, 0),
	LeftAnkle = deg(16, 0, 0),
	RightHip = deg(-24, -8, 8),
	RightKnee = deg(-28, 0, 0),
	RightAnkle = deg(10, 0, 0),
	RightShoulder = CFrame.new(0, -0.08, 0) * deg(-28, -32, 18),
	RightElbow = deg(110, 0, 0),
	RightWrist = CFrame.new(-0.18, 0, -0.15) * deg(15, 65, -20),
	LeftShoulder = CFrame.new(0.22, -0.08, -0.12) * deg(24, -58, -14),
	LeftElbow = deg(110, 0, 0),
	LeftWrist = CFrame.new(0.18, 0, -0.15) * deg(15, -65, 20),
}

-- Helper for DB_Goku Kamehameha Fire & Sustain Pose (0.42s -> 0.85s)
local KAMEHAMEHA_FIRE_POSE: JointPoseMap = {
	Root = CFrame.new(0, -0.35, -0.50) * deg(0, 0, 0),
	Waist = deg(-14, 0, 0),
	Neck = deg(12, 0, 0),
	LeftHip = deg(42, 0, -6),
	LeftKnee = deg(-46, 0, 0),
	LeftAnkle = deg(8, 0, 0),
	RightHip = deg(-32, 0, 6),
	RightKnee = deg(-18, 0, 0),
	RightAnkle = deg(12, 0, 0),
	RightShoulder = CFrame.new(-0.12, 0, -0.10) * deg(90, -14, 0),
	RightElbow = deg(0, 0, 0),
	RightWrist = deg(-0.10, 0, -0.06) * deg(75, 18, -15),
	LeftShoulder = CFrame.new(0.12, 0, -0.10) * deg(90, 14, 0),
	LeftElbow = deg(0, 0, 0),
	LeftWrist = CFrame.new(0.10, 0, -0.06) * deg(75, -18, 15),
}

SkillRegistry.Skills = {
	DB_Goku = {
		UnitId = "DB_Goku",
		SkillName = "Super Kamehameha",
		Tier = 1,
		Duration = 1.15,
		VFXPreset = "DB_Goku_Kamehameha",
		Palette = {
			Core = Color3.fromHex("#FFFFFF"),
			Primary = Color3.fromHex("#0EA5E9"),
			Secondary = Color3.fromHex("#1D4ED8"),
		},
		Keyframes = {
			-- Phase 1: Charge at right hip (0.00s -> 0.42s, Quad.Out)
			{
				Time = 0.00,
				Duration = 0.42,
				EasingStyle = Enum.EasingStyle.Quad,
				EasingDirection = Enum.EasingDirection.Out,
				Pose = KAMEHAMEHA_CHARGE_POSE,
			},
			-- Phase 2: Step & Fire (0.42s -> 0.52s, Exponential.Out)
			{
				Time = 0.42,
				Duration = 0.10,
				EasingStyle = Enum.EasingStyle.Exponential,
				EasingDirection = Enum.EasingDirection.Out,
				Pose = KAMEHAMEHA_FIRE_POSE,
			},
			-- Phase 3: Full-power Sustain with micro-recoil vibration (+/- 0.07 studs every 0.04s)
			{
				Time = 0.52,
				Duration = 0.33,
				EasingStyle = Enum.EasingStyle.Linear,
				EasingDirection = Enum.EasingDirection.Out,
				Pose = KAMEHAMEHA_FIRE_POSE,
				MicroShakeAmp = 0.07,
				MicroShakeFreq = 0.04,
			},
			-- Phase 4: Recovery (0.85s -> 1.15s, Sine.Out)
			{
				Time = 0.85,
				Duration = 0.30,
				EasingStyle = Enum.EasingStyle.Sine,
				EasingDirection = Enum.EasingDirection.Out,
				Pose = fullRecoveryPose(),
			},
		},
	},
} :: { [string]: UnitSkillData }

function SkillRegistry.Get(unitId: string): UnitSkillData?
	return SkillRegistry.Skills[unitId]
end

return SkillRegistry
