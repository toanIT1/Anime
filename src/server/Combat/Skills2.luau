--!strict
local Combat = require("./CombatResolver")
local Status = require("./StatusEffectSystem")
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
		return a.Key < b.Key
	end)
	return out
end

-- ZeroTwo: Partner Dive — Single locked target.
-- Hit 1: Mark 4s + 1.2x. Hit 2: 1.9x + 0.5x linked partner's ATK if alive.
local function zeroTwoDive(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	local target = if cast.Target then s.Actors[cast.Target] else nil
	if not source or not target or target.HP <= 0 then
		return
	end
	if index == 1 then
		R.Give(s, source, target, "Mark", 0, 4, "ZeroTwoDiveMark", 1)
		R.Strike(s, cast, target, index, 1.2)
		return
	end
	local partner = if source.Link then s.Actors[source.Link] else nil
	local bonus = if partner and partner.HP > 0 then partner.Attack * 0.5 else 0
	R.Strike(s, cast, target, index, 1.9, bonus)
end

-- Genos: Spiral Incinerator — Cone 29 x 52 deg.
-- Hits 1-3: 0.6x. Hit 4: 1.2x + Burn 3s.
local function genosIncinerator(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local mult = if index == 4 then 1.2 else 0.6
	for _, target in containedEnemies(s, cast, source) do
		local res = R.Strike(s, cast, target, index, mult)
		if index == 4 and res.Applied and target.HP > 0 then
			R.Give(s, source, target, "Burn", 0, 3, "GenosBurn", 1)
		end
	end
end

-- Choso: Piercing Blood — Line 34 x 5.
-- Hit 1: 2.2x + BloodPoison 5s. Hit 2: 1.1x to poisoned targets still in line.
local function chosoPiercingBlood(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	for _, target in containedEnemies(s, cast, source) do
		if index == 1 then
			local res = R.Strike(s, cast, target, index, 2.2)
			if res.Applied and target.HP > 0 then
				R.Give(s, source, target, "BloodPoison", 0, 5, "ChosoBloodPoison", 1)
			end
		elseif Status.Get(s.Status, target.Key, "BloodPoison") then
			R.Strike(s, cast, target, index, 1.1)
		end
	end
end

-- Luffy: Haki Gatling — Cone 16 x 90 deg.
-- Hits 1-4: 0.55x. Hit 5: 1.6x + Stun 0.8s + push 1 tile.
local function luffyGatling(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local isLast = index == 5
	local mult = if isLast then 1.6 else 0.55
	for _, target in containedEnemies(s, cast, source) do
		local res = R.Strike(s, cast, target, index, mult)
		if isLast and res.Applied and target.HP > 0 then
			R.Give(s, source, target, "Stun", 0, 0.8, "LuffyGatlingStun", 1)
			R.Move(s, target, cast.OriginX, cast.OriginZ, 1)
		end
	end
end

-- Zoro: Three-Sword Crossing — DashThrough 21 x 8.
-- Hits 1-2: 1.0x along corridor (+ dash on hit 1). Hit 3: 2.3x + Bleed 4s.
local function zoroCrossing(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local isLast = index == 3
	local mult = if isLast then 2.3 else 1.0
	for _, target in containedEnemies(s, cast, source) do
		local res = R.Strike(s, cast, target, index, mult)
		if isLast and res.Applied and target.HP > 0 then
			R.Give(s, source, target, "Bleed", 0, 4, "ZoroBleed", 1)
		end
	end
	if index == 1 and s.Adapter.Move then
		local dx, dz = cast.AimX - cast.OriginX, cast.AimZ - cast.OriginZ
		local len = math.sqrt(dx * dx + dz * dz)
		if len > 1e-6 then
			local dist = math.min(21, len)
			s.Adapter.Move(source, cast.OriginX + (dx / len) * dist, cast.OriginZ + (dz / len) * dist)
		end
	end
end

-- Ichigo: Getsuga Break — Line 28 x 10.
-- Hit 1: 1.4x. Hit 2: 2.6x + 18% ArmorShred 4s.
local function ichigoGetsuga(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local isLast = index == 2
	local mult = if isLast then 2.6 else 1.4
	for _, target in containedEnemies(s, cast, source) do
		local res = R.Strike(s, cast, target, index, mult)
		if isLast and res.Applied and target.HP > 0 then
			R.Give(s, source, target, "ArmorShred", 0.18, 4, "IchigoShred", 1)
		end
	end
end

local HANDLERS: { [string]: (State, CastState, number) -> () } = {
	Skill_ZeroTwo = zeroTwoDive,
	Skill_Genos = genosIncinerator,
	Skill_Choso = chosoPiercingBlood,
	Skill_Luffy = luffyGatling,
	Skill_Zoro = zoroCrossing,
	Skill_Ichigo = ichigoGetsuga,
}

function Skills.Pulse(s: State, cast: CastState, index: number)
	local fn = HANDLERS[cast.SkillId]
	if fn then
		fn(s, cast, index)
	end
end

return Skills
