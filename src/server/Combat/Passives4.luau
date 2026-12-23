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

-- Shared per-target Sukuna Cleave stack helper so Skills4 (Malevolent Shrine) can apply stacks cleanly.
local cleaveStacks: { [string]: { [string]: number } } = {} -- [ownerKey][targetKey] = count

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

function P.ApplySukunaCleave(s: State, a: Actor, target: Actor, c: Context)
	if target.HP <= 0 then
		return
	end
	local byTarget = cleaveStacks[a.Key]
	if not byTarget then
		byTarget = {}
		cleaveStacks[a.Key] = byTarget
	end
	local count = (byTarget[target.Key] or 0) + 1
	if count >= 4 then
		byTarget[target.Key] = 0
		Status.Remove(s.Status, target.Key, "Cleave:" .. a.Key, "Detonated")
		Status.Remove(s.Status, target.Key, "CleaveShred:" .. a.Key, "Detonated")
		local missing = math.max(0, target.MaxHP - target.HP)
		local cap = a.Attack * (if target.IsBoss then 1 else 2)
		local dmg = math.min(missing * 0.18, cap)
		if dmg > 0 then
			R.Proc(s, a, target, dmg, c, true, "Proc")
		end
		emitProc(s, a.Key, "Passive_Sukuna", target.Key)
	else
		byTarget[target.Key] = count
		Status.Apply(s.Status, {
			Id = "Mark",
			Key = "Cleave",
			Source = a.Key,
			Target = target.Key,
			Stacks = 1,
			Magnitude = 0,
			StartsAt = s.Now,
			EndsAt = s.Now + 6,
			SnapshotATK = a.Attack,
		}, s.Now)
		Status.Apply(s.Status, {
			Id = "ArmorShred",
			Key = "Cleave",
			Source = a.Key,
			Target = target.Key,
			Stacks = 1,
			Magnitude = 0.05 * count,
			StartsAt = s.Now,
			EndsAt = s.Now + 6,
			SnapshotATK = a.Attack,
		}, s.Now)
	end
end

function P.ClearBattle(_battleId: number)
	table.clear(cleaveStacks)
end

-- Gojo: Nullify first direct hit. Reduce later ranged hits by 40%.
-- Every 15% MaxHP prevented grants +1 charge (up to 3/floor). Repel adjacent attacker 1 tile (6s cd).
local function installGojo(s: State, a: Actor, spec: Types.PassiveSpec)
	local nullified = false
	local preventedBank = 0
	local chargesGranted = 0
	local function bankPrevented(amount: number)
		if chargesGranted >= 3 or amount <= 0 then
			return
		end
		preventedBank += amount
		local step = a.MaxHP * 0.15
		while preventedBank >= step and chargesGranted < 3 do
			preventedBank -= step
			chargesGranted += 1
			Combat.Charge(s, a.Key, 1)
		end
	end
	local reg = withHooks(spec, { "OnBattleStart", "OnDamageTaken" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBattleStart" then
			nullified = false
			preventedBank = 0
			chargesGranted = 0
			return
		end
		if hook ~= "OnDamageTaken" or c.Stage ~= "Before" or c.Target ~= a.Key then
			return
		end
		local direct = c.Kind == "Basic" or c.Kind == "Skill"
		local amt = c.Amount or 0
		if direct and not nullified then
			nullified = true
			c.Modifiers.Cancel = true
			bankPrevented(amt)
			emitProc(s, a.Key, spec.Id, c.Source)
		elseif c.IsRanged then
			c.Modifiers.Multiplier *= 0.60
			bankPrevented(amt * 0.40)
		end
		if not c.IsRanged and direct then
			local src = s.Actors[c.Source]
			if src and src.HP > 0 and R.Distance(a, src) <= 7.5 and Passive.Ready(s.Passive, a.Key, "gojo_repel", nil, s.Now, 6) then
				R.Move(s, src, a.X, a.Z, 1)
			end
		end
	end)
end

-- Goku: Each full 20% missing HP grants 6% Haste (up to 24%).
-- Below 60% HP every 2nd landed basic grants +1 charge.
-- First survival below 45% HP activates Ultra Instinct for 1.4s (dodge direct hits).
local function installGoku(s: State, a: Actor, spec: Types.PassiveSpec)
	local basics = 0
	local uiUsed = false
	local function syncZenkaiHaste()
		if a.HP <= 0 then
			return
		end
		local missingFrac = math.max(0, a.MaxHP - a.HP) / a.MaxHP
		local steps = math.min(4, math.floor(missingFrac / 0.20))
		if steps > 0 then
			R.Give(s, a, a, "Haste", 0.06 * steps, 6, "ZenkaiHaste", 1)
		else
			Status.Remove(s.Status, a.Key, "Haste:" .. a.Key, "FullHP")
		end
	end
	local reg = withHooks(spec, { "OnDamageTaken", "OnBasicAttack", "OnPeriodicTick" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnPeriodicTick" then
			syncZenkaiHaste()
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key then
			syncZenkaiHaste()
			if not uiUsed and a.HP > 0 and (a.HP / a.MaxHP) < 0.45 then
				uiUsed = true
				a.DodgeUntil = s.Now + 1.4
				emitProc(s, a.Key, spec.Id, nil)
			end
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			if a.HP < a.MaxHP * 0.60 then
				basics += 1
				if basics % 2 == 0 then
					Combat.Charge(s, a.Key, 1)
				end
			end
		end
	end)
end

-- Aizen: Illusion absorbs first direct hit, Blinds attacker 3s (40%), redirects its basic attacks to healthiest other ally 2s.
-- Direct hits against any debuffed target deal +30%.
local function installAizen(s: State, a: Actor, spec: Types.PassiveSpec)
	local illusionUsed = false
	local reg = withHooks(spec, { "OnBattleStart", "OnDamageTaken", "OnHitLanded" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBattleStart" then
			illusionUsed = false
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "Before" and c.Target == a.Key then
			if not illusionUsed and (c.Kind == "Basic" or c.Kind == "Skill") then
				illusionUsed = true
				c.Modifiers.Cancel = true
				local attacker = s.Actors[c.Source]
				if attacker and attacker.HP > 0 then
					R.Give(s, a, attacker, "Blind", 0, 3, "AizenBlind", 1)
					local healthiest: Actor? = nil
					local bestFrac = -1
					for _, key in s.Keys do
						local ally = s.Actors[key]
						if ally and ally.Side == a.Side and ally.Key ~= a.Key and ally.HP > 0 then
							local frac = ally.HP / ally.MaxHP
							if not healthiest or frac > bestFrac or (frac == bestFrac and ally.Key < healthiest.Key) then
								healthiest = ally
								bestFrac = frac
							end
						end
					end
					if healthiest then
						attacker.RedirectTarget = healthiest.Key
						attacker.RedirectUntil = s.Now + 2
					end
				end
				emitProc(s, a.Key, spec.Id, c.Source)
			end
			return
		end
		if hook == "OnHitLanded" and c.Stage == "Before" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and Status.Debuffed(s.Status, target.Key) then
				c.Modifiers.Multiplier *= 1.30
			end
		end
	end)
end

-- Muzan: Heal 12% of direct HP damage and 25% of own Bleed HP damage.
-- Once per floor replace lethal damage with 35% MaxHP and 35% Haste 6s.
local function installMuzan(s: State, a: Actor, spec: Types.PassiveSpec)
	local rescued = false
	local reg = withHooks(spec, { "OnHitLanded", "OnDamageTaken", "OnFatalDamage" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnHitLanded" and c.Stage == "After" and c.Source == a.Key and c.Result and c.Result.HPRemoved > 0 then
			Combat.Heal(s, a.Key, a.Key, c.Result.HPRemoved * 0.12)
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "After" and c.Kind == "DoT" and c.DotId == "Bleed" and c.Source == a.Key and c.Result and c.Result.HPRemoved > 0 then
			Combat.Heal(s, a.Key, a.Key, c.Result.HPRemoved * 0.25)
			return
		end
		if hook == "OnFatalDamage" and c.Target == a.Key then
			if not rescued then
				rescued = true
				c.Modifiers.RescueHP = math.round(a.MaxHP * 0.35)
				R.Give(s, a, a, "Haste", 0.35, 6, "MuzanHaste", 1)
				emitProc(s, a.Key, spec.Id, nil)
			end
		end
	end)
end

-- Sukuna: Basics (+ Malevolent Shrine cuts) apply Cleave Mark 6s (5% ArmorShred/stack).
-- At 4 consume Cleave & shred, deal 18% missing HP true dmg (cap 2x ATK, 1x boss).
-- On victim death (any killer) transfer up to 3 unspent marks once to nearest enemy in 18 studs.
local function installSukuna(s: State, a: Actor, spec: Types.PassiveSpec)
	cleaveStacks[a.Key] = {}
	local reg = withHooks(spec, { "OnBasicAttack", "OnKill" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and target.HP > 0 then
				P.ApplySukunaCleave(s, a, target, c)
			end
			return
		end
		if hook == "OnKill" then
			local victim = s.Actors[c.Target]
			local byTarget = cleaveStacks[a.Key]
			if not victim or not byTarget then
				return
			end
			local unspent = byTarget[victim.Key] or 0
			if unspent <= 0 then
				return
			end
			byTarget[victim.Key] = nil
			local transfer = math.min(3, unspent)
			local nearest: Actor? = nil
			local bestDist = math.huge
			for _, key in s.Keys do
				local other = s.Actors[key]
				if other and other.Side ~= a.Side and other.HP > 0 and other.Key ~= victim.Key then
					local d = R.Distance(victim, other)
					if d <= 18 and d < bestDist then
						bestDist = d
						nearest = other
					end
				end
			end
			if nearest then
				local newCount = math.min(3, (byTarget[nearest.Key] or 0) + transfer)
				byTarget[nearest.Key] = newCount
				Status.Apply(s.Status, {
					Id = "Mark",
					Key = "Cleave",
					Source = a.Key,
					Target = nearest.Key,
					Stacks = transfer,
					Magnitude = 0,
					StartsAt = s.Now,
					EndsAt = s.Now + 6,
					SnapshotATK = a.Attack,
				}, s.Now)
				Status.Apply(s.Status, {
					Id = "ArmorShred",
					Key = "Cleave",
					Source = a.Key,
					Target = nearest.Key,
					Stacks = 1,
					Magnitude = 0.05 * newCount,
					StartsAt = s.Now,
					EndsAt = s.Now + 6,
					SnapshotATK = a.Attack,
				}, s.Now)
				emitProc(s, a.Key, spec.Id, nearest.Key)
			end
		end
	end)
end

-- Saitama: First 3 landed basics build Serious. 4th consumes all for 3.2x bypassing Shield & DamageReduction.
-- If the 4th kills, shock nearby enemies within 15 studs for 1.5x and Stun 0.8s.
local function installSaitama(s: State, a: Actor, spec: Types.PassiveSpec)
	local serious = 0
	local empoweredRoot: string? = nil
	local reg = withHooks(spec, { "OnBasicAttack", "OnKill" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Source == a.Key then
			if c.Stage == "Before" then
				if serious >= 3 then
					empoweredRoot = c.RootId
					c.Modifiers.Multiplier *= 3.2
					c.Modifiers.BypassShield = true
					c.Modifiers.BypassReduction = true
				end
			else
				if c.RootId == empoweredRoot then
					serious = 0
					emitProc(s, a.Key, spec.Id, c.Target)
				else
					serious += 1
				end
			end
			return
		end
		if hook == "OnKill" and c.Source == a.Key and c.RootId == empoweredRoot then
			local victim = s.Actors[c.Target]
			if not victim then
				return
			end
			for _, other in R.List(s, "Enemy", victim.X, victim.Z, 15) do
				if other.Key ~= victim.Key then
					R.Proc(s, a, other, a.Attack * 1.5, c, false, "Proc")
					R.Give(s, a, other, "Stun", 0, 0.8, "SaitamaShockStun", 1)
				end
			end
		end
	end)
end

local INSTALLERS: { [string]: (State, Actor, Types.PassiveSpec) -> () } = {
	Gojo = installGojo,
	Goku = installGoku,
	Aizen = installAizen,
	Muzan = installMuzan,
	Sukuna = installSukuna,
	Saitama = installSaitama,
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
