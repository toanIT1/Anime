--!strict
local Types = require("./CombatTypes")
local Status = require("./StatusEffectSystem")
local Passive = require("./PassiveEngine")
export type Actor = {
	Key: string,
	Side: "Unit" | "Enemy",
	UnitId: string?,
	Series: Types.AnimeSeries?,
	Role: Types.Role?,
	CritBonus: number?,
	ControlResist: number?,
	IsBoss: boolean,
	IsDummy: boolean,
	HP: number,
	MaxHP: number,
	ShieldHP: number,
	Armor: number,
	Attack: number,
	Speed: number,
	CritRate: number,
	CritDamage: number,
	Charge: number,
	Threshold: number,
	X: number,
	Z: number,
	Link: string?,
	Focus: string?,
	SpecialAt: number?,
	SpecialDelay: number?,
	MoveAt: number?,
	BaseAttack: number?,
	AttackBuff: number?,
	TeamBuffUntil: number?,
	TeamCritBonus: number?,
	TeamDamageBonus: number?,
	RedirectTarget: string?,
	RedirectUntil: number?,
	HealShieldBonus: number?,
	DodgeUntil: number?,
	RangeOverride: number?,
	SlowScale: number?,
}
export type DamageRequest = {
	Source: string,
	Target: string,
	Kind: "Basic" | "Skill" | "DoT" | "Proc" | "Reflect" | "Cost",
	Amount: number,
	IsCrit: boolean,
	IsPhysical: boolean,
	IsRanged: boolean,
	IsTrue: boolean,
	BypassShield: boolean,
	BypassReduction: boolean,
	CastId: string?,
	HitIndex: number?,
	RootId: string,
	Depth: number,
	DotId: string?,
}
export type DamageResult = Passive.DamageResult
export type UnitMetrics = Types.UnitMetrics
export type BattleSummary = Types.BattleSummary
export type CastState = {
	CastId: string,
	BattleId: number,
	Source: string,
	Target: string?,
	SkillId: string,
	StartedAt: number,
	NextHit: number,
	OriginX: number,
	OriginZ: number,
	AimX: number,
	AimZ: number,
	SnapshotATK: number,
	Spec: Types.SkillSpec,
	PausedAt: number?,
	Sequence: number,
	Healed: boolean?,
	CenterSelf: boolean?,
}
export type Adapter = {
	Read: (Actor) -> (),
	Charge: ((Actor, number) -> ())?,
	Cancelled: ((CastState) -> ())?,
	Commit: (Actor, number, string) -> (),
	Shield: (Actor, number) -> (),
	Changed: (Status.StatusRecord, string) -> (),
	Hit: (CastState, Actor, Types.SkillHit, number) -> (),
	Random: () -> number,
	Move: ((Actor, number, number) -> ())?,
	Pulse: ((CastState, number) -> ())?,
	OnOverheal: ((Actor, number) -> ())?,
	OnHealAlly: ((Actor, Actor, number) -> ())?,
	OnShieldBreak: ((Actor, string) -> ())?,
	OnProc: ((string, string, string?) -> ())?,
}
type Stored = { Req: DamageRequest, Amount: number }
export type State = {
	BattleId: number,
	StartedAt: number,
	Now: number,
	NextPeriodic: number,
	Actors: { [string]: Actor },
	Keys: { string },
	Adapter: Adapter,
	Status: Status.State,
	Passive: Passive.State,
	Metrics: { [string]: UnitMetrics },
	Stored: { [string]: { Stored } },
	Queue: { DamageRequest },
	Busy: boolean,
	Sequence: number,
	Casts: { [string]: CastState },
	Closed: boolean,
}
local Resolver = {}
local function empty(): DamageResult
	return { Applied = false, Absorbed = 0, HPRemoved = 0, Prevented = 0, Stored = 0, Killed = false, Rescued = false }
end

local function actor(s: State, key: string): Actor?
	local a = s.Actors[key]
	if not a or s.Closed then
		return nil
	end
	s.Adapter.Read(a)
	return a
end

function Resolver.Request(
	source: string,
	target: string,
	kind: "Basic" | "Skill" | "DoT" | "Proc" | "Reflect" | "Cost",
	amount: number,
	root: string
): DamageRequest
	return {
		Source = source,
		Target = target,
		Kind = kind,
		Amount = amount,
		IsCrit = false,
		IsPhysical = true,
		IsRanged = false,
		IsTrue = false,
		BypassShield = false,
		BypassReduction = false,
		RootId = root,
		Depth = 0,
	}
end
local function context(s: State, q: DamageRequest): Passive.Context
	return {
		BattleId = s.BattleId,
		Source = q.Source,
		Target = q.Target,
		RootId = q.RootId,
		Depth = q.Depth,
		Kind = q.Kind,
		Stage = "Before",
		Time = s.Now,
		Modifiers = { Multiplier = 1, Flat = 0, RescueHP = 0, Accuracy = 1, CritBonus = 0 },
		Amount = q.Amount,
		IsPhysical = q.IsPhysical,
		IsRanged = q.IsRanged,
		IsCrit = q.IsCrit,
		CastId = q.CastId,
		HitIndex = q.HitIndex,
		DotId = q.DotId,
	}
end
local function commit(s: State, a: Actor, hp: number, source: string)
	s.Adapter.Commit(a, hp, source)
	a.HP = hp
end
function Resolver.Heal(s: State, source: string, target: string, amount: number): number
	local a = actor(s, target)
	local src = s.Actors[source]
	if not a or a.HP <= 0 or not src or not (amount > 0 and amount < math.huge) then
		return 0
	end
	local mult = 1
	if source ~= target and src.HealShieldBonus and src.HealShieldBonus > 0 then
		mult += src.HealShieldBonus
	end
	local rawHeal = math.round(amount * mult * (1 - Status.Value(s.Status, target, "AntiHeal")))
	if rawHeal <= 0 then
		return 0
	end
	local gain = math.min(a.MaxHP - a.HP, rawHeal)
	local overheal = rawHeal - gain
	if gain > 0 then
		commit(s, a, a.HP + gain, source)
		local m = s.Metrics[source]
		if m then
			m.Healing += gain
		end
		if source ~= target and s.Adapter.OnHealAlly then
			s.Adapter.OnHealAlly(src, a, gain)
		end
	end
	if overheal > 0 and s.Adapter.OnOverheal then
		s.Adapter.OnOverheal(src, overheal)
	end
	return gain
end

function Resolver.Charge(s: State, key: string, delta: number)
	local a = actor(s, key)
	if not a or a.HP <= 0 then
		return
	end
	a.Charge = math.clamp(a.Charge + delta, 0, a.Threshold)
	if s.Adapter.Charge then
		s.Adapter.Charge(a, a.Charge)
	end
end

function Resolver.Cancel(s: State, key: string)
	local c = s.Casts[key]
	s.Casts[key] = nil
	if c and s.Adapter.Cancelled then
		s.Adapter.Cancelled(c)
	end
end

local function settle(s: State, q: DamageRequest, amount: number, c: Passive.Context, out: DamageResult)
	local a = actor(s, q.Target)
	if not a or a.HP <= 0 then
		return
	end
	local cost = q.Kind == "Cost"
	out.Applied = true
	if not cost and not q.BypassShield and not c.Modifiers.BypassShield then
		local hadShield = Status.Value(s.Status, a.Key, "Shield") > 0
		out.Absorbed = Status.Absorb(s.Status, a.Key, amount)
		amount -= out.Absorbed
		local tank = s.Metrics[a.Key]
		if tank then
			tank.ShieldAbsorbed += out.Absorbed
		end
		if hadShield and out.Absorbed > 0 and Status.Value(s.Status, a.Key, "Shield") <= 0 and s.Adapter.OnShieldBreak then
			s.Adapter.OnShieldBreak(a, q.Source)
		end
	end
	local before = a.HP
	local minimum = if a.IsDummy or cost then 1 else 0
	if amount >= before and minimum == 0 then
		Passive.Dispatch(s.Passive, "OnFatalDamage", c)
		if c.Modifiers.RescueHP > 0 then
			minimum = math.clamp(math.round(c.Modifiers.RescueHP), 1, a.MaxHP)
			out.Rescued = true
		end
	end
	local hp = math.max(minimum, before - amount)
	out.HPRemoved = math.max(0, before - hp)
	out.Killed = hp == 0
	if hp ~= before then
		commit(s, a, hp, q.Source)
	end
	if cost then
		return
	end
	local m = s.Metrics[q.Source]
	if m then
		m.Damage += out.HPRemoved
		if q.Kind == "Basic" then
			m.Basic += out.HPRemoved
		elseif q.Kind == "Skill" then
			m.Skill += out.HPRemoved
		elseif q.Kind == "DoT" then
			m.DoT += out.HPRemoved
		else
			m.Proc += out.HPRemoved
		end
		if out.Killed then
			m.Kills += 1
		end
	end
	c.Result = out
	c.Stage = "After"
	c.HealthBefore = before / a.MaxHP
	c.HealthAfter = hp / a.MaxHP
	if out.Killed then
		Resolver.Cancel(s, a.Key)
		s.Stored[a.Key] = nil
		Status.ClearTarget(s.Status, a.Key)
	end
	Passive.Dispatch(s.Passive, "OnDamageTaken", c)
	if q.Kind == "Basic" or q.Kind == "Skill" then
		Passive.Dispatch(s.Passive, "OnHitLanded", c)
		if q.Kind == "Basic" then Passive.Dispatch(s.Passive, "OnBasicAttack", c) end
		if q.IsCrit then
			Passive.Dispatch(s.Passive, "OnCrit", c)
		end
	end
	if out.Killed then
		Passive.Dispatch(s.Passive, "OnKill", c)
	elseif hp < before then
		for _, threshold in { 0.5, 0.4, 0.35, 0.3, 0.25, 0.2 } do
			if before >= threshold * a.MaxHP and hp < threshold * a.MaxHP then
				Passive.Dispatch(s.Passive, "OnAllyLowHP", c)
				break
			end
		end
	end
end

local function resolve(s: State, q: DamageRequest): DamageResult
	local out = empty()
	local a = actor(s, q.Target)
	local source = actor(s, q.Source)
	if not a or not source or a.HP <= 0 or not (q.Amount >= 0 and q.Amount < math.huge) then
		return out
	end
	local direct = q.Kind == "Basic" or q.Kind == "Skill"
	if direct and (source.HP <= 0 or Status.Get(s.Status, q.Source, "TimeStop")) then
		return out
	end
	local c = context(s, q)
	if q.Kind == "Cost" then
		settle(s, q, math.round(q.Amount), c, out)
		return out
	end
	if q.Kind == "Basic" then
		Passive.Dispatch(s.Passive, "OnBasicAttack", c)
		local accuracy = c.Modifiers.Accuracy - Status.Value(s.Status, q.Source, "Blind")
		if accuracy < 1 and s.Adapter.Random() >= accuracy then
			return out
		end
	end
	if direct then
		Passive.Dispatch(s.Passive, "OnHitLanded", c)
	end
	Passive.Dispatch(s.Passive, "OnDamageTaken", c)
	if c.Modifiers.Cancel then
		out.Prevented = q.Amount
		return out
	end
	if Status.Get(s.Status, a.Key, "Invulnerable") then
		out.Prevented = q.Amount
		return out
	end
	if direct and a.DodgeUntil and s.Now < a.DodgeUntil then
		out.Prevented = q.Amount
		return out
	end
	local amount = math.max(0, q.Amount * c.Modifiers.Multiplier + c.Modifiers.Flat)
	if direct then
		if source.TeamBuffUntil and s.Now < source.TeamBuffUntil then
			if source.TeamDamageBonus and source.TeamDamageBonus > 0 then
				amount *= (1 + source.TeamDamageBonus)
			end
		end
		local teamCrit = if source.TeamBuffUntil and s.Now < source.TeamBuffUntil then (source.TeamCritBonus or 0) else 0
		local extraCrit = (c.Modifiers.CritRateBonus or 0) + teamCrit
		local effectiveCrit = math.min(0.95, source.CritRate + extraCrit)
		if not q.IsCrit and effectiveCrit > source.CritRate and s.Adapter.Random() < (effectiveCrit - source.CritRate) / math.max(1e-6, 1 - source.CritRate) then
			q.IsCrit = true
			c.IsCrit = true
		end
		if q.IsCrit then
			amount *= source.CritDamage + c.Modifiers.CritBonus
		end
		amount *= 1 + Status.Value(s.Status, a.Key, "Mark")
		if Status.Remove(s.Status, a.Key, "Freeze", "Broken") then
			amount *= 1.15
		end
	end
	if not q.IsTrue and not c.Modifiers.TrueDamage then
		amount *= 1 - math.clamp(a.Armor - Status.Value(s.Status, a.Key, "ArmorShred"), -0.3, 0.6)
		if not q.BypassReduction and not c.Modifiers.BypassReduction then
			amount *= 1 - Status.Value(s.Status, a.Key, "DamageReduction")
		end
	end
	amount = math.round(amount)
	out.Prevented = math.max(0, q.Amount - amount)
	if Status.Get(s.Status, a.Key, "TimeStop") then
		local hits = s.Stored[a.Key] or {}
		if #hits >= 256 then
			s.Passive.GuardTrips += 1
			return out
		end
		table.insert(hits, { Req = table.clone(q), Amount = amount })
		s.Stored[a.Key] = hits
		out.Stored = amount
		out.Applied = true
	else
		settle(s, q, amount, c, out)
	end
	return out
end

function Resolver.ApplyDamage(s: State, q: DamageRequest): DamageResult
	if s.Closed or q.Depth > 3 or #s.Queue >= 64 then
		s.Passive.GuardTrips += 1
		return empty()
	end
	if s.Busy then
		if q.Depth <= 0 or q.Kind == "Basic" or q.Kind == "Skill" then
			s.Passive.GuardTrips += 1
			return empty()
		end
		table.insert(s.Queue, table.clone(q))
		return empty()
	end
	s.Busy = true
	local out = resolve(s, q)
	local i = 1
	while i <= #s.Queue do
		resolve(s, s.Queue[i])
		i += 1
	end
	table.clear(s.Queue)
	s.Busy = false
	return out
end

function Resolver.Open(s: State)
	local c = context(s, Resolver.Request("", "", "Proc", 0, "opening"))
	c.Stage = "After"
	Passive.Dispatch(s.Passive, "OnBattleStart", c)
end

local function changed(s: State, r: Status.StatusRecord, reason: string)
	local a = s.Actors[r.Target]
	if not a then
		return
	end
	local adding = reason == "Added" or reason == "Updated"
	local cast = s.Casts[r.Target]
	if r.Id == "Shield" then
		a.ShieldHP = Status.Value(s.Status, r.Target, "Shield")
		s.Adapter.Shield(a, a.ShieldHP)
	elseif r.Id == "TimeStop" then
		if adding then
			if cast then
				cast.PausedAt = r.StartsAt
			end
		else
			local held = s.Stored[r.Target]
			s.Stored[r.Target] = nil
			if reason ~= "Discarded" then
				if cast and cast.PausedAt then
					cast.StartedAt += math.min(s.Now, r.EndsAt) - cast.PausedAt
					cast.PausedAt = nil
				end
				if held then
					for _, h in held do
						settle(s, h.Req, h.Amount, context(s, h.Req), empty())
					end
				end
			end
		end
	elseif adding and (r.Id == "Freeze" or r.Id == "Stun") then
		Resolver.Cancel(s, r.Target)
	end
	s.Adapter.Changed(r, reason)
	if r.SlowAfter and not adding and reason ~= "Discarded" then
		Status.Apply(s.Status, {
			Id = "Slow",
			Key = "Slow",
			Source = r.Source,
			Target = r.Target,
			Stacks = 1,
			Magnitude = 0.25,
			StartsAt = s.Now,
			EndsAt = s.Now + 3,
			SnapshotATK = 0,
		}, s.Now)
	end
	local source = s.Actors[r.Source]
	if adding and source and source.Side ~= a.Side then
		local c = context(s, Resolver.Request(r.Source, r.Target, "Proc", 0, r.Key))
		c.Stage = "After"
		c.StatusId = r.Id
		Passive.Dispatch(s.Passive, "OnEnemyStatusApplied", c)
	end
end

function Resolver.New(battleId: number, now: number, actors: { [string]: Actor }, adapter: Adapter): State
	local s: State
	local status = Status.New(function(key: string): Status.Subject?
		local a = actor(s, key)
		if not a or a.HP <= 0 then
			return nil
		end
		return {
			MaxHP = a.MaxHP,
			IsEnemy = a.Side == "Enemy",
			IsBoss = a.IsBoss,
			ControlResist = a.ControlResist,
			SlowScale = a.SlowScale,
		}
	end, function(r, reason)
		changed(s, r, reason)
	end)
	s = {
		BattleId = battleId,
		StartedAt = now,
		Now = now,
		NextPeriodic = now + 1,
		Actors = actors,
		Keys = {},
		Adapter = adapter,
		Status = status,
		Passive = Passive.New(battleId),
		Metrics = {},
		Stored = {},
		Queue = {},
		Busy = false,
		Sequence = 0,
		Casts = {},
		Closed = false,
	}
	for key, a in actors do
		table.insert(s.Keys, key)
		if a.Side == "Unit" then
			s.Metrics[key] = {
				Damage = 0,
				Basic = 0,
				Skill = 0,
				DoT = 0,
				Proc = 0,
				Healing = 0,
				ShieldAbsorbed = 0,
				Kills = 0,
				DPS = 0,
			}
		end
	end
	table.sort(s.Keys)
	return s
end

function Resolver.Snapshot(s: State, now: number): BattleSummary
	local duration = math.max(0, now - s.StartedAt)
	local summary: BattleSummary =
		{ BattleId = s.BattleId, Duration = duration, ByGUID = {}, TotalDamage = 0, TeamDPS = 0 }
	for key, m in s.Metrics do
		local copy = table.clone(m)
		copy.DPS = if duration > 0 then copy.Damage / duration else 0
		summary.ByGUID[string.sub(key, 3)] = copy
		summary.TotalDamage += m.Damage
	end
	if duration > 0 then
		summary.TeamDPS = summary.TotalDamage / duration
	end
	return summary
end

function Resolver.Clear(s: State)
	for _, key in s.Keys do
		Resolver.Cancel(s, key)
	end
	s.Closed = true
	Status.Clear(s.Status)
	Passive.Clear(s.Passive)
	table.clear(s.Casts)
	table.clear(s.Queue)
	table.clear(s.Stored)
	table.clear(s.Metrics)
	table.clear(s.Keys)
	table.clear(s.Actors)
end

local function positive(n: number?): boolean
	return n ~= nil and n > 0 and n < math.huge
end

function Resolver.Valid(spec: Types.SkillSpec): boolean
	if not positive(spec.Duration) or #spec.Hits < 1 or #spec.Hits > 16 or #spec.Hits ~= #spec.HitTimings then
		return false
	end
	local last = -1
	for i, t in spec.HitTimings do
		local h = spec.Hits[i]
		if not (t >= 0 and t > last and t <= spec.Duration and h.Multiplier >= 0 and h.Multiplier < math.huge) then
			return false
		end
		if h.TargetCap and (h.TargetCap % 1 ~= 0 or h.TargetCap < 1 or h.TargetCap > 60) then
			return false
		end
		if h.EffectId == "" then
			return false
		end
		last = t
	end
	local shape = spec.Shape
	if shape == "Line" or shape == "DashThrough" then
		return positive(spec.Length) and positive(spec.Width)
	end
	if shape == "Cone" then
		return positive(spec.Length) and positive(spec.AngleDeg) and (spec.AngleDeg or 0) <= 360
	end
	if shape == "CircleAoE" or shape == "Domain" or shape == "AllyAoE" then
		return positive(spec.Radius)
	end
	return shape == "Global" or shape == "Single" or shape == "SelfBuff" or shape == "MultiHitBarrage"
end

function Resolver.Select(
	s: State,
	source: string,
	priority: Types.TargetPriority,
	focus: string?,
	reachable: ((Actor) -> boolean)?
): Actor?
	local a = actor(s, source)
	if not a or a.HP <= 0 then
		return nil
	end
	local ally = priority == "LowestHPAlly"
	if not ally then
		local taunt = Status.Get(s.Status, source, "Taunt")
		if taunt then
			local b = actor(s, taunt.Source)
			if b and b.Side ~= a.Side and b.HP > 0 and (not reachable or reachable(b)) then
				return b
			end
			Status.Remove(s.Status, source, taunt.Key, "Unreachable")
		end
		if a.RedirectTarget and a.RedirectUntil and s.Now < a.RedirectUntil then
			local redir = actor(s, a.RedirectTarget)
			if redir and redir.HP > 0 and (not reachable or reachable(redir)) then
				return redir
			end
		end
		local linked = if focus then actor(s, focus) else nil
		if linked and linked.HP > 0 and linked.Side ~= a.Side and (not reachable or reachable(linked)) then
			return linked
		end
	end
	local best: Actor? = nil
	local score, dist = math.huge, math.huge
	for _, key in s.Keys do
		local b = actor(s, key)
		if not b or b.HP <= 0 or (b.Side == a.Side) ~= ally then
			continue
		end
		local d = (a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2
		local rank = if priority == "Backline"
			then (if a.Side == "Unit" then -b.X else b.X)
			elseif priority == "HighestHP" then -b.HP / b.MaxHP
			elseif priority == "LowestHP" or ally then b.HP / b.MaxHP
			else 0
		if (rank < score or (rank == score and d < dist)) and (not reachable or reachable(b)) then
			best = b
			score = rank
			dist = d
		end
	end
	return best
end

function Resolver.Disabled(s: State, key: string): boolean
	return Status.Get(s.Status, key, "Stun") ~= nil
		or Status.Get(s.Status, key, "Freeze") ~= nil
		or Status.Get(s.Status, key, "TimeStop") ~= nil
end

function Resolver.BeginCast(s: State, source: string, target: string?, spec: Types.SkillSpec, now: number): string?
	local a = actor(s, source)
	if
		not a
		or a.HP <= 0
		or a.Charge < a.Threshold
		or s.Casts[source]
		or Resolver.Disabled(s, source)
		or not Resolver.Valid(spec)
	then
		return nil
	end
	local shape = spec.Shape
	-- Garou buffs himself but aims the subsequent counter at the selected enemy.
	local aim = if spec.Id == "Skill_Garou" and target then actor(s, target) else nil
	local centerSelf = target == source and (shape == "CircleAoE" or shape == "Domain" or spec.Id == "Skill_Muzan")
	if shape == "SelfBuff" or (not target and (shape == "Global" or shape == "AllyAoE" or shape == "Domain")) then
		target = source
	end
	local b = if target then actor(s, target) else nil
	if not b or b.HP <= 0 then
		return nil
	end
	if not centerSelf
		and shape ~= "Global"
		and shape ~= "Domain"
		and (a.Side == b.Side) ~= (shape == "SelfBuff" or shape == "AllyAoE")
	then
		return nil
	end
	s.Sequence += 1
	local id = tostring(s.BattleId) .. ":" .. s.Sequence
	s.Casts[source] = {
		CastId = id,
		BattleId = s.BattleId,
		Source = source,
		Target = target,
		SkillId = spec.Id,
		StartedAt = now,
		NextHit = 1,
		OriginX = a.X,
		OriginZ = a.Z,
		AimX = if aim then aim.X else b.X,
		AimZ = if aim then aim.Z else b.Z,
		SnapshotATK = a.Attack,
		Spec = spec,
		Sequence = s.Sequence,
		CenterSelf = centerSelf or nil,
	}
	Resolver.Charge(s, source, -a.Threshold)
	local c = context(s, Resolver.Request(source, b.Key, "Skill", 0, id))
	c.Stage = "After"
	Passive.Dispatch(s.Passive, "OnSkillCast", c)
	return id
end

function Resolver.Contains(c: CastState, a: Actor, b: Actor): boolean
	local spec = c.Spec
	local shape = spec.Shape
	if b.HP <= 0 then
		return false
	end
	if shape == "SelfBuff" then
		return b.Key == a.Key
	end
	if (a.Side == b.Side) ~= (shape == "AllyAoE") then
		return false
	end
	if shape == "Global" then
		return true
	end
	if shape == "Single" or shape == "MultiHitBarrage" then
		return b.Key == c.Target
	end
	if shape == "CircleAoE" or shape == "Domain" or shape == "AllyAoE" then
		local cx = if c.CenterSelf then c.OriginX else c.AimX
		local cz = if c.CenterSelf then c.OriginZ else c.AimZ
		return (b.X - cx) ^ 2 + (b.Z - cz) ^ 2 <= (spec.Radius or 0) ^ 2
	end
	local dx, dz = c.AimX - c.OriginX, c.AimZ - c.OriginZ
	local x, z = b.X - c.OriginX, b.Z - c.OriginZ
	local length = math.sqrt(dx * dx + dz * dz)
	if length == 0 then
		return x == 0 and z == 0
	end
	local forward = (x * dx + z * dz) / length
	if shape == "Cone" then
		local d = math.sqrt(x * x + z * z)
		return d <= (spec.Length or 0) and forward + 1e-9 >= d * math.cos(math.rad((spec.AngleDeg or 0) / 2))
	end
	return forward >= 0
		and forward <= (spec.Length or 0)
		and math.abs(x * dz - z * dx) / length <= (spec.Width or 0) / 2
end

local function impact(s: State, cast: CastState)
	local a = actor(s, cast.Source)
	if not a or a.HP <= 0 or cast.BattleId ~= s.BattleId then
		s.Casts[cast.Source] = nil
		return
	end
	local index = cast.NextHit
	local hit = cast.Spec.Hits[index]
	cast.NextHit += 1
	if s.Adapter.Pulse then
		s.Adapter.Pulse(cast, index)
		return
	end
	local n = 0
	for _, key in s.Keys do
		if s.Casts[cast.Source] ~= cast then
			break
		end
		local b = actor(s, key)
		if b and Resolver.Contains(cast, a, b) then
			s.Adapter.Hit(cast, b, hit, index)
			n += 1
			if hit.TargetCap and n >= hit.TargetCap then
				break
			end
		end
	end
end

function Resolver.Step(s: State, now: number): boolean
	if s.Closed then
		return true
	end
	for _ = 1, 128 do
		local due = math.min(now, s.NextPeriodic)
		for _, r in s.Status.Active do
			due = math.min(due, r.EndsAt, r.NextTick or math.huge)
		end
		local nextCast: CastState? = nil
		for key, c in s.Casts do
			if c.PausedAt then
				continue
			end
			local offset = c.Spec.HitTimings[c.NextHit] or (c.Spec.Duration + 0.25)
			local at = c.StartedAt + offset
			if at < due or (at == due and (not nextCast or key < nextCast.Source)) then
				due = at
				nextCast = c
			end
		end
		s.Now = due
		if
			not Status.Step(s.Status, due, function(r, amount, at)
				local req = Resolver.Request(r.Source, r.Target, "DoT", amount, r.Key .. ":" .. at)
				req.DotId = r.Id
				Resolver.ApplyDamage(s, req)
			end)
		then
			return false
		end
		if due >= s.NextPeriodic then
			s.NextPeriodic += 1
			local c = context(s, Resolver.Request("", "", "Proc", 0, "timer:" .. due))
			c.Stage = "After"
			Passive.Dispatch(s.Passive, "OnPeriodicTick", c)
		elseif nextCast and s.Casts[nextCast.Source] == nextCast and not nextCast.PausedAt then
			if nextCast.NextHit > #nextCast.Spec.Hits then
				s.Casts[nextCast.Source] = nil
			else
				impact(s, nextCast)
			end
		elseif due >= now then
			return true
		end
	end
	return false
end

return Resolver
