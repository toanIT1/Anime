--!strict
local Types = require("./CombatTypes")
local Combat = require("./CombatResolver")
local Passive = require("./PassiveEngine")
local Status = require("./StatusEffectSystem")
local R = require("./RuleSupport")

type Actor = Combat.Actor
type State = Combat.State
type Context = Passive.Context
type Hook = Types.PassiveHook

local P = {}

local function withHooks(spec: Types.PassiveSpec, extra: { Hook }): Types.PassiveSpec
	local out: { Hook } = {}
	for _, h in spec.Hooks do
		if not table.find(out, h) then
			table.insert(out, h)
		end
	end
	for _, h in extra do
		if not table.find(out, h) then
			table.insert(out, h)
		end
	end
	return { Id = spec.Id, Name = spec.Name, Description = spec.Description, Hooks = out }
end

local function emitProc(s: State, owner: string, passiveId: string, target: string?)
	if s.Adapter.OnProc then
		s.Adapter.OnProc(owner, passiveId, target)
	end
end

-- ZeroTwo: Link to highest pre-link ATK other ally. While both live, share 12% Haste and 7% direct lifesteal.
-- Suspend on KO; never relink during this floor.
local function zeroTwoLink(s: State, a: Actor, spec: Types.PassiveSpec)
	local partnerKey: string? = nil
	local linkedOnce = false
	local function partnerAlive(): Actor?
		if not partnerKey or a.HP <= 0 then
			return nil
		end
		local p = s.Actors[partnerKey]
		if p and p.HP > 0 then
			return p
		end
		return nil
	end
	local function clearLinkBuffs()
		Status.Remove(s.Status, a.Key, "Haste:" .. a.Key, "LinkEnded")
		if partnerKey then
			Status.Remove(s.Status, partnerKey, "Haste:" .. a.Key, "LinkEnded")
		end
	end
	local reg = withHooks(spec, { "OnBattleStart", "OnHitLanded", "OnPeriodicTick" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBattleStart" then
			if linkedOnce then
				return
			end
			linkedOnce = true
			local best: Actor? = nil
			for _, key in s.Keys do
				local other = s.Actors[key]
				if other and other.Key ~= a.Key and other.Side == a.Side and other.HP > 0 then
					if not best or other.Attack > best.Attack or (other.Attack == best.Attack and other.Key < best.Key) then
						best = other
					end
				end
			end
			if best then
				partnerKey = best.Key
				a.Link = best.Key
				R.Give(s, a, a, "Haste", 0.12, 999, "StreliziaHaste", 1)
				R.Give(s, a, best, "Haste", 0.12, 999, "StreliziaHaste", 1)
				emitProc(s, a.Key, spec.Id, best.Key)
			end
			return
		end
		if hook == "OnPeriodicTick" then
			if partnerKey and not partnerAlive() then
				clearLinkBuffs()
				a.Focus = nil
			end
			return
		end
		if hook == "OnHitLanded" and c.Stage == "After" then
			local p = partnerAlive()
			if not p then
				clearLinkBuffs()
				return
			end
			if (c.Source == a.Key or c.Source == p.Key) and c.Result and c.Result.HPRemoved > 0 then
				Combat.Heal(s, c.Source, c.Source, c.Result.HPRemoved * 0.07)
				if c.Source == p.Key and c.Kind == "Basic" then
					a.Focus = c.Target
				end
			end
		end
	end)
end

-- Genos: +20 Heat per landed basic. At 100 reset Heat, blast 1.3x in 10 studs + Burn 3s.
-- Next 2 landed basics each grant +1 charge and generate no Heat.
local function genosOverheat(s: State, a: Actor, spec: Types.PassiveSpec)
	local heat = 0
	local freeCharges = 0
	local reg = withHooks(spec, { "OnBasicAttack" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key or hook ~= "OnBasicAttack" or c.Stage ~= "After" or c.Source ~= a.Key then
			return
		end
		if freeCharges > 0 then
			freeCharges -= 1
			Combat.Charge(s, a.Key, 1)
			return
		end
		heat += 20
		if heat >= 100 then
			heat = 0
			freeCharges = 2
			local target = s.Actors[c.Target]
			local cx = if target then target.X else a.X
			local cz = if target then target.Z else a.Z
			for _, t in R.List(s, "Enemy", cx, cz, 10) do
				local res = R.Proc(s, a, t, a.Attack * 1.3, c, false, "Proc")
				if res.Applied then
					R.Give(s, a, t, "Burn", 0, 3, "GenosOverheatBurn", 1)
				end
			end
			emitProc(s, a.Key, spec.Id, c.Target)
		end
	end)
end

-- Choso: Basics apply BloodPoison 4s.
-- Allied direct hit on a previously bleeding/poisoned target deals 1.4% MaxHP (0.25% boss), capped 1.1x Choso ATK. 1s cd/target.
local function chosoRedScale(s: State, a: Actor, spec: Types.PassiveSpec)
	local primed: { [string]: boolean } = {}
	local reg = withHooks(spec, { "OnBasicAttack", "OnHitLanded" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and target.HP > 0 then
				R.Give(s, a, target, "BloodPoison", 0, 4, "ChosoBasicPoison", 1)
			end
			return
		end
		if hook == "OnHitLanded" then
			local src = s.Actors[c.Source]
			local target = s.Actors[c.Target]
			if not src or src.Side ~= a.Side or not target or (c.Kind ~= "Basic" and c.Kind ~= "Skill") then
				return
			end
			local key = c.RootId .. ":" .. target.Key
			if c.Stage == "Before" then
				if Status.Get(s.Status, target.Key, "Bleed") or Status.Get(s.Status, target.Key, "BloodPoison") then
					primed[key] = true
				end
				return
			end
			if primed[key] then
				primed[key] = nil
				if target.HP > 0 and Passive.Ready(s.Passive, "team", "choso_scale", target.Key, s.Now, 1) then
					local pct = if target.IsBoss then 0.0025 else 0.014
					local bonus = math.min(target.MaxHP * pct, a.Attack * 1.1)
					if bonus > 0 then
						R.Proc(s, a, target, bonus, c, false, "Proc")
						emitProc(s, a.Key, spec.Id, target.Key)
					end
				end
			end
		end
	end)
end

-- Luffy: 18% less physical damage, halve Slow strength. Every 3rd landed basic adds 0.8x, Stun 0.5s, push 1 tile.
local function luffyResolve(s: State, a: Actor, spec: Types.PassiveSpec)
	local count = 0
	a.SlowScale = 0.5
	local reg = withHooks(spec, { "OnDamageTaken", "OnBasicAttack" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "Before" and c.Target == a.Key then
			if c.IsPhysical then
				c.Modifiers.Multiplier *= 0.82
			end
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			count += 1
			if count >= 3 then
				count = 0
				local target = s.Actors[c.Target]
				if target and target.HP > 0 then
					R.Proc(s, a, target, a.Attack * 0.8, c, false, "Proc")
					R.Give(s, a, target, "Stun", 0, 0.5, "LuffyStun", 1)
					R.Move(s, target, a.X, a.Z, 1)
					emitProc(s, a.Key, spec.Id, target.Key)
				end
			end
		end
	end)
end

-- Zoro: Basics apply 1 Bleed stack 4s. Direct hits on bleeding targets below 35% HP deal +45%.
-- A kill restores ceil(threshold * 0.5) charge once per cast or basic (RootId).
local function zoroExecution(s: State, a: Actor, spec: Types.PassiveSpec)
	local refundedRoots: { [string]: boolean } = {}
	local reg = withHooks(spec, { "OnBasicAttack", "OnHitLanded", "OnKill" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and target.HP > 0 then
				R.Give(s, a, target, "Bleed", 0, 4, "ZoroWound", 1)
			end
			return
		end
		if hook == "OnHitLanded" and c.Stage == "Before" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and target.HP > 0 and Status.Get(s.Status, target.Key, "Bleed") and (target.HP / target.MaxHP) < 0.35 then
				c.Modifiers.Multiplier *= 1.45
			end
			return
		end
		if hook == "OnKill" and c.Source == a.Key then
			if not refundedRoots[c.RootId] then
				refundedRoots[c.RootId] = true
				Combat.Charge(s, a.Key, math.ceil(a.Threshold * 0.5))
				emitProc(s, a.Key, spec.Id, c.Target)
			end
		end
	end)
end

-- Ichigo: Send each landed basic through a 13 x 5 corridor beyond victim for 0.45x secondary.
-- First survival below 50% HP activates Hollow Mask for 7s (28% Haste, 18% direct lifesteal).
local function ichigoHollow(s: State, a: Actor, spec: Types.PassiveSpec)
	local maskUntil = -math.huge
	local activated = false
	local reg = withHooks(spec, { "OnBasicAttack", "OnDamageTaken", "OnHitLanded" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if not target then
				return
			end
			local dx, dz = target.X - a.X, target.Z - a.Z
			local len = math.sqrt(dx * dx + dz * dz)
			if len < 1e-6 then
				return
			end
			local ux, uz = dx / len, dz / len
			for _, key in s.Keys do
				local e = s.Actors[key]
				if e and e.Side ~= a.Side and e.HP > 0 and e.Key ~= target.Key then
					local rx, rz = e.X - target.X, e.Z - target.Z
					local fwd = rx * ux + rz * uz
					local perp = math.abs(rx * uz - rz * ux)
					if fwd >= 0 and fwd <= 13 and perp <= 2.5 then
						R.Proc(s, a, e, a.Attack * 0.45, c, false, "Proc")
					end
				end
			end
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key then
			if not activated and a.HP > 0 and (a.HP / a.MaxHP) < 0.5 then
				activated = true
				maskUntil = s.Now + 7
				R.Give(s, a, a, "Haste", 0.28, 7, "HollowMaskHaste", 1)
				emitProc(s, a.Key, spec.Id, nil)
			end
			return
		end
		if hook == "OnHitLanded" and c.Stage == "After" and c.Source == a.Key then
			if s.Now < maskUntil and c.Result and c.Result.HPRemoved > 0 then
				Combat.Heal(s, a.Key, a.Key, c.Result.HPRemoved * 0.18)
			end
		end
	end)
end

local INSTALLERS: { [string]: (State, Actor, Types.PassiveSpec) -> () } = {
	ZeroTwo = zeroTwoLink,
	Genos = genosOverheat,
	Choso = chosoRedScale,
	Luffy = luffyResolve,
	Zoro = zoroExecution,
	Ichigo = ichigoHollow,
}

function P.Install(s: State, a: Actor, spec: Types.PassiveSpec)
	local id = a.UnitId
	if not id then
		return
	end
	local fn = INSTALLERS[id]
	if fn then
		fn(s, a, spec)
	end
end

return P
