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

-- Cleared: new unit skills will be added later.
SkillRegistry.Skills = {} :: { [string]: UnitSkillData }

function SkillRegistry.Get(unitId: string): UnitSkillData?
	return SkillRegistry.Skills[unitId]
end

function SkillRegistry.Has(unitId: string): boolean
	return SkillRegistry.Skills[unitId] ~= nil
end

return SkillRegistry
