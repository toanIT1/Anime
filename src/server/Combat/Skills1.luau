--!strict
local Combat = require("./CombatResolver")
local R = require("./RuleSupport")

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
		local da = (a.X - cast.OriginX) ^ 2 + (a.Z - cast.OriginZ) ^ 2
		local db = (b.X - cast.OriginX) ^ 2 + (b.Z - cast.OriginZ) ^ 2
		if da ~= db then
			return da < db
		end
		return a.Key < b.Key
	end)
	return out
end

local function healAlliesInRadius(s: State, source: Actor, x: number, z: number, radius: number, pct: number)
	for _, a in R.List(s, "Unit", x, z, radius) do
		Combat.Heal(s, source.Key, a.Key, a.MaxHP * pct)
	end
end

-- Bulma: Capsule Rescue — AllyAoE R13 around injured ally.
-- Hit 1: Shield allies 12% MaxHP for 5s. Hit 2: Haste 18% for 4s.
local function capsuleRescue(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	for _, a in R.List(s, "Unit", cast.AimX, cast.AimZ, 13) do
		if index == 1 then
			R.Give(s, source, a, "Shield", math.round(a.MaxHP * 0.12), 5, "CapsuleRescueShield", 1)
		elseif index == 2 then
			R.Give(s, source, a, "Haste", 0.18, 4, "CapsuleRescueHaste", 1)
		end
	end
end

-- Chopper: Monster Point Rally — Self R13.
-- Hit 1: Slam 1.8x and push enemies 1 tile. Hit 2: Heal every ally for 14% MaxHP.
local function monsterPointRally(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	if index == 1 then
		for _, e in R.List(s, "Enemy", cast.OriginX, cast.OriginZ, 13) do
			local res = R.Strike(s, cast, e, index, 1.8)
			if res.Applied and e.HP > 0 then
				R.Move(s, e, cast.OriginX, cast.OriginZ, 1)
			end
		end
	elseif index == 2 then
		for _, key in s.Keys do
			local ally = s.Actors[key]
			if ally and ally.Side == source.Side and ally.HP > 0 then
				Combat.Heal(s, source.Key, ally.Key, ally.MaxHP * 0.14)
			end
		end
	end
end

-- MrSatan: Champion's Challenge — Cone 15 x 120 deg.
-- Hit 1: Taunt 2s. Hit 2: 1.9x and self 30% DamageReduction for 3s.
local function championsChallenge(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local targets = containedEnemies(s, cast, source)
	if index == 1 then
		for _, e in targets do
			R.Give(s, source, e, "Taunt", 1, 2, "ChampionsChallengeTaunt", 1)
		end
	elseif index == 2 then
		for _, e in targets do
			R.Strike(s, cast, e, index, 1.9)
		end
		R.Give(s, source, source, "DamageReduction", 0.30, 3, "ChampionsChallengeDR", 1)
	end
end

-- Sakura: Cherry Blossom Impact — CircleAoE target R10.
-- Hit 1: 2.1x and Stun 0.6s. Hit 2: Heal allies within 13 studs of impact 10% MaxHP.
local function cherryBlossomImpact(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	if index == 1 then
		for _, e in R.List(s, "Enemy", cast.AimX, cast.AimZ, 10) do
			local res = R.Strike(s, cast, e, index, 2.1)
			if res.Applied and e.HP > 0 then
				R.Give(s, source, e, "Stun", 0, 0.6, "CherryBlossomStun", 1)
			end
		end
	elseif index == 2 then
		healAlliesInRadius(s, source, cast.AimX, cast.AimZ, 13, 0.10)
	end
end

-- Neji: Sixty-Four Palms — MultiHitBarrage locked target: 0.5x, 0.5x, 0.5x, 1.1x.
-- Last hit delays next non-boss special by 1.5s.
local function sixtyFourPalms(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	local target = if cast.Target then s.Actors[cast.Target] else nil
	if not source or not target or target.HP <= 0 then
		return
	end
	local mult = if index == 4 then 1.1 else 0.5
	local res = R.Strike(s, cast, target, index, mult)
	if res.Applied and index == 4 then
		R.Delay(target, 1.5, 1.5)
	end
end

-- Gon: Jajanken Breaker — Line 20 x 7.
-- Deal 3.2x to first enemy (push 2 tiles) and 1.6x to others.
local function jajankenBreaker(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local targets = containedEnemies(s, cast, source)
	for i, e in targets do
		local mult = if i == 1 then 3.2 else 1.6
		local res = R.Strike(s, cast, e, index, mult)
		if res.Applied and i == 1 and e.HP > 0 then
			R.Move(s, e, cast.OriginX, cast.OriginZ, 2)
		end
	end
end

-- Sanji: Sky Step Flambé — DashThrough 20 x 6.
-- Hit 1: Cut through for 1.0x and dash to landing.
-- Hit 2: Kick locked target for 2.2x if within 7 studs of landing + Burn 4s.
local function skyStepFlambe(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	if index == 1 then
		for _, e in containedEnemies(s, cast, source) do
			R.Strike(s, cast, e, index, 1.0)
		end
		if s.Adapter.Move then
			local dx, dz = cast.AimX - cast.OriginX, cast.AimZ - cast.OriginZ
			local len = math.sqrt(dx * dx + dz * dz)
			if len > 1e-6 then
				local dist = math.min(20, len)
				local lx = cast.OriginX + (dx / len) * dist
				local lz = cast.OriginZ + (dz / len) * dist
				s.Adapter.Move(source, lx, lz)
			end
		end
	elseif index == 2 then
		local target = if cast.Target then s.Actors[cast.Target] else nil
		if target and target.HP > 0 and R.Distance(source, target) <= 7 then
			local res = R.Strike(s, cast, target, index, 2.2)
			if res.Applied and target.HP > 0 then
				R.Give(s, source, target, "Burn", 0, 4, "SkyStepBurn", 1)
			end
		end
	end
end

local HANDLERS: { [string]: (State, CastState, number) -> () } = {
	Skill_Bulma = capsuleRescue,
	Skill_Chopper = monsterPointRally,
	Skill_MrSatan = championsChallenge,
	Skill_Sakura = cherryBlossomImpact,
	Skill_Neji = sixtyFourPalms,
	Skill_Gon = jajankenBreaker,
	Skill_Sanji = skyStepFlambe,
}

function Skills.Pulse(s: State, cast: CastState, index: number)
	local fn = HANDLERS[cast.SkillId]
	if fn then
		fn(s, cast, index)
	end
end

return Skills
