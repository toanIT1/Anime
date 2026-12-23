--!strict
local Types = require("./CombatTypes")
local Combat = require("./CombatResolver")
local Passive = require("./PassiveEngine")
local Status = require("./StatusEffectSystem")

type Actor = Combat.Actor
type State = Combat.State
type CastState = Combat.CastState
type DamageResult = Combat.DamageResult

local TILE = 6.5

local R = {}

function R.Distance(a: Actor, b: Actor): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

function R.List(s: State, side: "Unit" | "Enemy", x: number, z: number, radius: number): { Actor }
	local out: { Actor } = {}
	local r2 = radius * radius
	for _, key in s.Keys do
		local a = s.Actors[key]
		if not a or a.Side ~= side then
			continue
		end
		s.Adapter.Read(a)
		if a.HP <= 0 then
			continue
		end
		local dx, dz = a.X - x, a.Z - z
		if dx * dx + dz * dz <= r2 then
			table.insert(out, a)
		end
	end
	table.sort(out, function(a: Actor, b: Actor): boolean
		local da = (a.X - x) ^ 2 + (a.Z - z) ^ 2
		local db = (b.X - x) ^ 2 + (b.Z - z) ^ 2
		if da ~= db then
			return da < db
		end
		return a.Key < b.Key
	end)
	return out
end

function R.Give(
	s: State,
	source: Actor,
	target: Actor,
	id: Types.StatusId,
	amount: number,
	duration: number,
	key: string?,
	stacks: number?,
	channel: ("Move" | "Attack")?
): boolean
	if target.HP <= 0 or not (duration > 0 and duration < math.huge) then
		return false
	end
	return Status.Apply(s.Status, {
		Id = id,
		Key = key or id,
		Source = source.Key,
		Target = target.Key,
		Stacks = stacks or 1,
		Magnitude = amount,
		StartsAt = s.Now,
		EndsAt = s.Now + duration,
		SnapshotATK = source.Attack,
		Channel = channel,
	}, s.Now)
end

function R.Move(s: State, target: Actor, x: number, z: number, tiles: number)
	if not s.Adapter.Move or target.HP <= 0 or tiles == 0 then
		return
	end
	if Status.Get(s.Status, target.Key, "Unstoppable") then
		return
	end
	local dx, dz = target.X - x, target.Z - z
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		return
	end
	local step = tiles * TILE
	local nx = target.X + (dx / len) * step
	local nz = target.Z + (dz / len) * step
	if target.IsBoss then
		-- shortcut: bosses resist displacement, upgrade when boss knockback rules exist
		return
	end
	s.Adapter.Move(target, nx, nz)
end

function R.Proc(
	s: State,
	source: Actor,
	target: Actor,
	amount: number,
	c: Passive.Context,
	trueDamage: boolean?,
	kind: ("Proc" | "Reflect" | "Cost")?
): DamageResult
	local req = Combat.Request(source.Key, target.Key, kind or "Proc", amount, c.RootId)
	req.Depth = c.Depth + 1
	req.IsTrue = trueDamage == true
	req.CastId = c.CastId
	req.HitIndex = c.HitIndex
	return Combat.ApplyDamage(s, req)
end

function R.Strike(
	s: State,
	cast: CastState,
	target: Actor,
	index: number,
	multiplier: number,
	flat: number?
): DamageResult
	local source = s.Actors[cast.Source]
	if not source then
		return {
			Applied = false,
			Absorbed = 0,
			HPRemoved = 0,
			Prevented = 0,
			Stored = 0,
			Killed = false,
			Rescued = false,
		}
	end
	local amount = cast.SnapshotATK * multiplier + (flat or 0)
	local crit = s.Adapter.Random() < source.CritRate
	local req = Combat.Request(cast.Source, target.Key, "Skill", amount, cast.CastId)
	req.IsCrit = crit
	req.CastId = cast.CastId
	req.HitIndex = index
	req.IsRanged = R.Distance(source, target) > 7
	return Combat.ApplyDamage(s, req)
end

function R.Delay(target: Actor, seconds: number, cap: number)
	if target.IsBoss or not target.SpecialAt then
		return
	end
	if not (seconds > 0 and seconds < math.huge) then
		return
	end
	target.SpecialDelay = math.min((target.SpecialDelay or 0) + seconds, cap)
end

return R
