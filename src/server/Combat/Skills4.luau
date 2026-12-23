--!strict
local Types = require("./CombatTypes")
local Combat = require("./CombatResolver")
local Status = require("./StatusEffectSystem")
local R = require("./RuleSupport")
local Passives4 = require("./Passives4")

type Actor = Combat.Actor
type State = Combat.State
type CastState = Combat.CastState

local Skills = {}

local function containedEnemies(s: State, cast: CastState, source: Actor): { Actor }
	local out: { Actor } = {}
	for _, key in s.Keys do
		local e = s.Actors[key]
		if e and e.Side ~= source.Side and e.HP > 0 and Combat.Contains(cast, source, e) then
			table.insert(out, e)
		end
	end
	table.sort(out, function(a: Actor, b: Actor): boolean
		return a.Key < b.Key
	end)
	return out
end

-- Gojo: Hollow Purple — Line 52 x 13.
-- Hit 1: Pull enemies within 13 studs of locked point 1 tile toward it + 0.8x.
-- Hit 2: Freeze that area for 0.7s.
-- Hit 3: Pierce the line 52 x 13 for 5.4x.
local function gojoHollowPurple(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	if index == 1 then
		for _, e in R.List(s, "Enemy", cast.AimX, cast.AimZ, 13) do
			R.Move(s, e, cast.AimX, cast.AimZ, -1)
			R.Strike(s, cast, e, index, 0.8)
		end
		return
	end
	if index == 2 then
		for _, e in R.List(s, "Enemy", cast.AimX, cast.AimZ, 13) do
			R.Give(s, source, e, "Freeze", 0, 0.7, "HollowPurpleFreeze", 1)
		end
		return
	end
	if index == 3 then
		for _, e in containedEnemies(s, cast, source) do
			R.Strike(s, cast, e, index, 5.4)
		end
	end
end

-- Goku: Super Kamehameha — Line 55 x 11.
-- Hits 1-5: 0.9x (gain Unstoppable hit 1 through hit 6). Hit 6: 2.3x + push 2 tiles.
local function gokuKamehameha(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	if index == 1 then
		local dur = (cast.Spec.HitTimings[6] or cast.Spec.Duration) - cast.Spec.HitTimings[1] + 0.05
		R.Give(s, source, source, "Unstoppable", 1, dur, "KamehamehaUnstoppable", 1)
	end
	local mult = if index == 6 then 2.3 else 0.9
	for _, e in containedEnemies(s, cast, source) do
		local res = R.Strike(s, cast, e, index, mult)
		if index == 6 and res.Applied and e.HP > 0 then
			R.Move(s, e, cast.OriginX, cast.OriginZ, 2)
		end
	end
end

-- Aizen: Shattered Reflection — Global enemy team.
-- Hit 1: Blind all enemies 2.5s (40%). Hit 2: 1.5x. Hit 3: 2.7x (+1.2x if >= 2 distinct debuffs).
local DEBUFF_IDS: { Types.StatusId } = {
	"TimeStop", "Freeze", "Stun", "Taunt", "Blind", "AntiHeal", "BloodPoison", "Burn", "Bleed", "Slow", "ArmorShred", "Mark",
}

local function aizenShatteredReflection(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	for _, key in s.Keys do
		local e = s.Actors[key]
		if not e or e.Side == source.Side or e.HP <= 0 then
			continue
		end
		if index == 1 then
			R.Give(s, source, e, "Blind", 0, 2.5, "ShatteredBlind", 1)
		elseif index == 2 then
			R.Strike(s, cast, e, index, 1.5)
		elseif index == 3 then
			local debuffs = 0
			for _, id in DEBUFF_IDS do
				if Status.Get(s.Status, e.Key, id) then
					debuffs += 1
				end
			end
			local mult = if debuffs >= 2 then 3.9 else 2.7
			R.Strike(s, cast, e, index, mult)
		end
	end
end

-- Muzan: Thornblood Feast — MultiHitBarrage self R18.
-- Hits 1-5: Strike lowest HP-fraction enemy in R18 for 0.9x + refresh Bleed 4s.
-- Hit 6: Detonate once for 2.0x on every bleeding enemy in R18.
local function muzanThornbloodFeast(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local targets = R.List(s, "Enemy", cast.OriginX, cast.OriginZ, 18)
	if #targets == 0 then
		return
	end
	if index <= 5 then
		local best = targets[1]
		for _, other in targets do
			if (other.HP / other.MaxHP) < (best.HP / best.MaxHP) then
				best = other
			end
		end
		local res = R.Strike(s, cast, best, index, 0.9)
		if res.Applied and best.HP > 0 then
			R.Give(s, source, best, "Bleed", 0, 4, "ThornbloodBleed", 1)
		end
		return
	end
	if index == 6 then
		for _, e in targets do
			if Status.Get(s.Status, e.Key, "Bleed") then
				R.Strike(s, cast, e, index, 2.0)
			end
		end
	end
end

-- Sukuna: Malevolent Shrine — Domain self R20 (360° AoE around Sukuna).
-- Hits 1-6: 0.8x cuts + 1 Cleave Mark each. Hit 7: 2.6x + 40% AntiHeal 5s.
local function sukunaMalevolentShrine(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local radius = cast.Spec.Radius or 20
	local targets = R.List(s, "Enemy", cast.OriginX, cast.OriginZ, radius)
	if index <= 6 then
		for _, e in targets do
			local res = R.Strike(s, cast, e, index, 0.8)
			if res.Applied and e.HP > 0 then
				Passives4.ApplySukunaCleave(s, source, e, {
					BattleId = s.BattleId,
					Source = source.Key,
					Target = e.Key,
					RootId = cast.CastId .. ":" .. index,
					Depth = 1,
					Kind = "Skill",
					Stage = "After",
					Time = s.Now,
					Modifiers = { Multiplier = 1, Flat = 0, RescueHP = 0, Accuracy = 1, CritBonus = 0 },
					CastId = cast.CastId,
					HitIndex = index,
				})
			end
		end
		return
	end
	if index == 7 then
		for _, e in targets do
			local res = R.Strike(s, cast, e, index, 2.6)
			if res.Applied and e.HP > 0 then
				R.Give(s, source, e, "AntiHeal", 0.40, 5, "ShrineAntiHeal", 1)
			end
		end
	end
end

-- Saitama: Serious Punch — Cone 48 x 65 deg.
-- Hit 1: Punch locked target for 6.2x ignoring Shield and DamageReduction.
-- Hit 2: Pressure wave deals 1.6x to locked target and 4.0x to other enemies in Cone.
local function saitamaSeriousPunch(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local locked = if cast.Target then s.Actors[cast.Target] else nil
	if index == 1 then
		if locked and locked.HP > 0 then
			local req = Combat.Request(cast.Source, locked.Key, "Skill", cast.SnapshotATK * 6.2, cast.CastId)
			req.BypassShield = true
			req.BypassReduction = true
			req.CastId = cast.CastId
			req.HitIndex = index
			req.IsCrit = s.Adapter.Random() < source.CritRate
			Combat.ApplyDamage(s, req)
		end
	else
		for _, e in containedEnemies(s, cast, source) do
			local mult = if e == locked then 1.6 else 4.0
			R.Strike(s, cast, e, index, mult)
		end
	end
end

local HANDLERS: { [string]: (State, CastState, number) -> () } = {
	Skill_Gojo = gojoHollowPurple,
	Skill_Goku = gokuKamehameha,
	Skill_Aizen = aizenShatteredReflection,
	Skill_Muzan = muzanThornbloodFeast,
	Skill_Sukuna = sukunaMalevolentShrine,
	Skill_Saitama = saitamaSeriousPunch,
}

function Skills.Pulse(s: State, cast: CastState, index: number)
	local fn = HANDLERS[cast.SkillId]
	if fn then
		fn(s, cast, index)
	end
end

return Skills
