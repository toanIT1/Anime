--!strict
-- Immutable typed roster dictionary built from RosterData.Group1..Group4.

local Types = require("./Types")

type RosterRow = {
	Id: string,
	Series: string,
	Rarity: string,
	Role: string,
	AttackRangeType: string,
	AttackRangeStuds: number,
	TargetPriority: string,
	BaseHP: number,
	BaseDamage: number,
	BaseSpeed: number,
	CritRate: number,
	CritDamage: number,
	Budget: number,
	SkillName: string,
	Shape: string,
	Geometry: string,
	Duration: number,
	HitTimings: { number },
	Multipliers: { number },
	Radius: number?,
	Length: number?,
	Width: number?,
	AngleDeg: number?,
	SkillDescription: string,
	PassiveName: string,
	Hooks: { string },
	PassiveDescription: string,
}

export type Definition = {
	Id: string,
	Series: Types.AnimeSeries,
	Rarity: Types.Rarity,
	Role: Types.Role,
	AttackRangeType: Types.AttackRangeType,
	AttackRangeStuds: number,
	TargetPriority: Types.TargetPriority,
	BaseHP: number,
	BaseDamage: number,
	BaseSpeed: number,
	CritRate: number,
	CritDamage: number,
	Budget: number,
	Geometry: string,
	Skill: Types.SkillSpec,
	Passive: Types.PassiveSpec,
}

local EXPECTED_COUNT = 26

local function lock<T>(record: T)
	if type(record) == "table" then table.freeze(record) end
end

local function loadGroups(): { { RosterRow } }
	local groups: { { RosterRow } } = {
		require("./RosterData/Group1") :: { RosterRow },
		require("./RosterData/Group2") :: { RosterRow },
		require("./RosterData/Group3") :: { RosterRow },
		require("./RosterData/Group4") :: { RosterRow },
	}
	return groups
end

local function buildDefinition(row: RosterRow): Definition
	assert(#row.HitTimings == #row.Multipliers, `HitTimings/Multipliers length mismatch for {row.Id}`)
	assert(#row.HitTimings > 0, `Empty HitTimings for {row.Id}`)
	for i = 2, #row.HitTimings do
		assert(row.HitTimings[i] > row.HitTimings[i - 1], `Non-monotonic HitTimings for {row.Id} at index {i}`)
	end

	local hits: { Types.SkillHit } = {}
	for i, timing in row.HitTimings do
		assert(timing >= 0 and timing <= row.Duration, `HitTiming out of Duration range for {row.Id} at index {i}`)
		local hit: Types.SkillHit = {
			Multiplier = row.Multipliers[i],
			EffectId = `{row.Id}_{i}`,
		}
		lock(hit)
		hits[i] = hit
	end

	local hitTimings: { number } = table.clone(row.HitTimings)
	local skillRecord: Types.SkillSpec = {
		Id = "Skill_" .. row.Id,
		Name = row.SkillName,
		Description = row.SkillDescription,
		Shape = row.Shape :: Types.SkillShape,
		Duration = row.Duration,
		HitTimings = table.freeze(hitTimings),
		Hits = table.freeze(hits),
		Radius = row.Radius,
		Length = row.Length,
		Width = row.Width,
		AngleDeg = row.AngleDeg,
	}
	local skill: Types.SkillSpec = skillRecord
	lock(skill)

	local hooks: { Types.PassiveHook } = {}
	for i, hook in row.Hooks do
		hooks[i] = hook :: Types.PassiveHook
	end

	local passiveRecord: Types.PassiveSpec = {
		Id = "Passive_" .. row.Id,
		Name = row.PassiveName,
		Description = row.PassiveDescription,
		Hooks = table.freeze(hooks),
	}
	local passive: Types.PassiveSpec = passiveRecord
	lock(passive)

	local definitionRecord: Definition = {
		Id = row.Id,
		Series = row.Series :: Types.AnimeSeries,
		Rarity = row.Rarity :: Types.Rarity,
		Role = row.Role :: Types.Role,
		AttackRangeType = row.AttackRangeType :: Types.AttackRangeType,
		AttackRangeStuds = row.AttackRangeStuds,
		TargetPriority = row.TargetPriority :: Types.TargetPriority,
		BaseHP = row.BaseHP,
		BaseDamage = row.BaseDamage,
		BaseSpeed = row.BaseSpeed,
		CritRate = row.CritRate,
		CritDamage = row.CritDamage,
		Budget = row.Budget,
		Geometry = row.Geometry,
		Skill = skill,
		Passive = passive,
	}
	lock(definitionRecord)
	return definitionRecord
end

local function buildRoster(): { [string]: Definition }
	local groups = loadGroups()
	local roster: { [string]: Definition } = {}
	local total = 0

	for _, group in groups do
		for _, row in group do
			assert(roster[row.Id] == nil, `Duplicate roster Id: {row.Id}`)
			roster[row.Id] = buildDefinition(row)
			total += 1
		end
	end

	assert(total == EXPECTED_COUNT, `Expected {EXPECTED_COUNT} roster entries, got {total}`)
	local frozenRoster: { [string]: Definition } = table.freeze(roster)
	return frozenRoster
end

return buildRoster()
