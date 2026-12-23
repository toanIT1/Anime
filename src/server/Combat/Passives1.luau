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

local function lowestHPFractionAlly(s: State, x: number, z: number, radius: number, excludeKey: string?): Actor?
	local list = R.List(s, "Unit", x, z, radius)
	local best: Actor? = nil
	local bestFrac = math.huge
	for _, t in list do
		if excludeKey and t.Key == excludeKey then
			continue
		end
		local frac = t.HP / t.MaxHP
		if not best or frac < bestFrac or (frac == bestFrac and t.Key < best.Key) then
			best = t
			bestFrac = frac
		end
	end
	return best
end

-- Bulma: OnBattleStart give each ally a 9% Max HP Shield for 6s and 1 charge.
-- Coin bonus (+12%) is handled once at victory settlement via owned deployed Bulma check.
local function installBulma(s: State, a: Actor, spec: Types.PassiveSpec)
	local reg = withHooks(spec, { "OnBattleStart" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, _c: Context)
		if owner ~= a.Key or hook ~= "OnBattleStart" then
			return
		end
		for _, key in s.Keys do
			local ally = s.Actors[key]
			if ally and ally.Side == a.Side and ally.HP > 0 then
				R.Give(s, a, ally, "Shield", math.round(ally.MaxHP * 0.09), 6, "BulmaLogistics", 1)
				Combat.Charge(s, ally.Key, 1)
			end
		end
		emitProc(s, a.Key, spec.Id, nil)
	end)
end

-- Chopper: Guard Point protects lowest HP ally every 6s starting at 2s (8% Shield + 20% DR for 3s).
-- Pause Guard during the skill's 4s Monster Point, then resume after 2s (next = now + 6).
local function installChopper(s: State, a: Actor, spec: Types.PassiveSpec)
	local guardNext = s.StartedAt + 2
	local pausedUntil = -math.huge
	local reg = withHooks(spec, { "OnPeriodicTick", "OnSkillCast" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnSkillCast" and c.Source == a.Key then
			pausedUntil = s.Now + 4
			guardNext = s.Now + 6
			return
		end
		if hook == "OnPeriodicTick" then
			if a.HP <= 0 or s.Now < pausedUntil or s.Now < guardNext then
				return
			end
			local target = lowestHPFractionAlly(s, a.X, a.Z, math.huge, nil)
			if not target then
				return
			end
			R.Give(s, a, target, "Shield", math.round(target.MaxHP * 0.08), 3, "ChopperGuard", 1)
			R.Give(s, a, target, "DamageReduction", 0.20, 3, "ChopperGuardDR", 1)
			guardNext = s.Now + 6
			emitProc(s, a.Key, spec.Id, target.Key)
		end
	end)
end

-- MrSatan: OnBattleStart Taunt enemies in 20 studs for 2.5s.
-- Dodge 25% of direct hits; dodge grants team +8% Crit & +12% Damage for 4s (8s team cd).
local function installMrSatan(s: State, a: Actor, spec: Types.PassiveSpec)
	local reg = withHooks(spec, { "OnBattleStart", "OnDamageTaken" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBattleStart" then
			for _, e in R.List(s, "Enemy", a.X, a.Z, 20) do
				R.Give(s, a, e, "Taunt", 1, 2.5, "SatanTaunt", 1)
			end
			emitProc(s, a.Key, spec.Id, nil)
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "Before" and c.Target == a.Key then
			if (c.Kind == "Basic" or c.Kind == "Skill") and s.Adapter.Random() < 0.25 then
				c.Modifiers.Cancel = true
				emitProc(s, a.Key, spec.Id, c.Source)
				if Passive.Ready(s.Passive, "team", "champion", nil, s.Now, 8) then
					for _, key in s.Keys do
						local ally = s.Actors[key]
						if ally and ally.Side == a.Side and ally.HP > 0 then
							ally.TeamBuffUntil = s.Now + 4
							ally.TeamCritBonus = 0.08
							ally.TeamDamageBonus = 0.12
						end
					end
				end
			end
		end
	end)
end

-- Sakura: Bank 5% of team HP damage up to 30% Sakura MaxHP.
-- On downward crossing below 50% (10s cd): cleanse 1 debuff per ally within 13 studs,
-- split bank equally among injured recipients + 6% of each recipient's MaxHP, empty bank.
local function installSakura(s: State, a: Actor, spec: Types.PassiveSpec)
	local bank = 0
	local bankCap = a.MaxHP * 0.30
	local reg = withHooks(spec, { "OnHitLanded", "OnAllyLowHP" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnHitLanded" and c.Stage == "After" then
			local src = s.Actors[c.Source]
			if src and src.Side == a.Side and c.Result and c.Result.HPRemoved > 0 then
				bank = math.min(bank + c.Result.HPRemoved * 0.05, bankCap)
			end
			return
		end
		if hook == "OnAllyLowHP" and c.Stage == "After" then
			local target = s.Actors[c.Target]
			if not target or target.Side ~= a.Side or target.HP <= 0 then
				return
			end
			if (c.HealthBefore or 1) < 0.5 or (c.HealthAfter or 1) >= 0.5 then
				return
			end
			if not Passive.Ready(s.Passive, a.Key, "sakura_seal", nil, s.Now, 10) then
				return
			end
			local allies = R.List(s, "Unit", target.X, target.Z, 13)
			local injured: { Actor } = {}
			for _, t in allies do
				Status.Cleanse(s.Status, t.Key, 1)
				if t.HP < t.MaxHP then
					table.insert(injured, t)
				end
			end
			if #injured > 0 then
				local share = bank / #injured
				for _, t in injured do
					Combat.Heal(s, a.Key, t.Key, share + t.MaxHP * 0.06)
				end
				bank = 0
			end
			emitProc(s, a.Key, spec.Id, target.Key)
		end
	end)
end

-- Neji: Each landed basic delays non-boss special by 0.35s (cap 1.4s per special) and slows attack speed 12% for 2s.
-- Every 6s block ranged hits for 1s and reflect 40% within 9 studs (capped at 1x ATK per target per window).
local function installNeji(s: State, a: Actor, spec: Types.PassiveSpec)
	local delayUsed: { [string]: number } = {}
	local reflectUsed: { [string]: number } = {}
	local blockUntil = -math.huge
	local blockNext = s.StartedAt + 6
	local reg = withHooks(spec, { "OnBasicAttack", "OnPeriodicTick", "OnDamageTaken" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if not target or target.HP <= 0 then
				return
			end
			if not target.IsBoss then
				local cur = delayUsed[target.Key] or 0
				local add = math.min(0.35, 1.4 - cur)
				if add > 0 then
					R.Delay(target, add, 1.4)
					delayUsed[target.Key] = cur + add
				end
			end
			R.Give(s, a, target, "Slow", 0.12, 2, "NejiSlow", 1, "Attack")
			return
		end
		if hook == "OnPeriodicTick" then
			if a.HP > 0 and s.Now >= blockNext then
				blockUntil = s.Now + 1
				blockNext = s.Now + 6
				table.clear(reflectUsed)
				emitProc(s, a.Key, spec.Id, nil)
			end
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "Before" and c.Target == a.Key then
			if c.IsRanged and s.Now < blockUntil then
				c.Modifiers.Cancel = true
				local src = s.Actors[c.Source]
				if src and src.HP > 0 and R.Distance(a, src) <= 9 then
					local cap = a.Attack
					local used = reflectUsed[src.Key] or 0
					local dmg = math.min((c.Amount or 0) * 0.40, math.max(0, cap - used))
					if dmg > 0 then
						reflectUsed[src.Key] = used + dmg
						R.Proc(s, a, src, dmg, c, false, "Reflect")
					end
				end
			end
		end
	end)
end

-- Gon: Count consecutive landed basics without moving > 1 stud.
-- On 4th: Rock <= 7 studs (2.4x + Stun 0.7s), Scissors <= 13 studs (2.0x + 25% ArmorShred 4s),
-- Paper <= 26 studs (1.9x in 26 x 5 line). Movement or release resets focus.
local function installGon(s: State, a: Actor, spec: Types.PassiveSpec)
	local count = 0
	local anchorX = a.X
	local anchorZ = a.Z
	local pendingRoot: string? = nil
	local pendingMode: string? = nil
	local reg = withHooks(spec, { "OnBasicAttack" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key or hook ~= "OnBasicAttack" or c.Source ~= a.Key then
			return
		end
		local target = s.Actors[c.Target]
		if not target then
			return
		end
		local moved = math.sqrt((a.X - anchorX) ^ 2 + (a.Z - anchorZ) ^ 2)
		if c.Stage == "Before" then
			if moved > 1 then
				count = 0
				anchorX = a.X
				anchorZ = a.Z
				a.RangeOverride = nil
				pendingRoot = nil
				pendingMode = nil
				return
			end
			if count >= 3 then
				local dist = R.Distance(a, target)
				pendingRoot = c.RootId
				if dist <= 7 then
					pendingMode = "Rock"
					c.Modifiers.Multiplier *= 2.4
				elseif dist <= 13 then
					pendingMode = "Scissors"
					c.Modifiers.Multiplier *= 2.0
				else
					pendingMode = "Paper"
					c.Modifiers.Multiplier *= 1.9
				end
			end
			return
		end
		-- After stage (landed basic)
		if c.RootId == pendingRoot and pendingMode then
			local mode = pendingMode
			pendingRoot = nil
			pendingMode = nil
			count = 0
			a.RangeOverride = nil
			anchorX = a.X
			anchorZ = a.Z
			if mode == "Rock" then
				R.Give(s, a, target, "Stun", 0, 0.7, "GonRockStun", 1)
			elseif mode == "Scissors" then
				R.Give(s, a, target, "ArmorShred", 0.25, 4, "GonScissorsShred", 1)
			elseif mode == "Paper" then
				local dx, dz = target.X - a.X, target.Z - a.Z
				local len = math.sqrt(dx * dx + dz * dz)
				if len > 1e-6 then
					local ux, uz = dx / len, dz / len
					for _, key in s.Keys do
						local e = s.Actors[key]
						if e and e.Side ~= a.Side and e.HP > 0 and e.Key ~= target.Key then
							local rx, rz = e.X - a.X, e.Z - a.Z
							local fwd = rx * ux + rz * uz
							local perp = math.abs(rx * uz - rz * ux)
							if fwd >= 0 and fwd <= 26 and perp <= 2.5 then
								R.Proc(s, a, e, a.Attack * 1.9, c, false, "Proc")
							end
						end
					end
				end
			end
			emitProc(s, a.Key, spec.Id, target.Key)
		else
			if moved > 1 then
				count = 1
				anchorX = a.X
				anchorZ = a.Z
				a.RangeOverride = nil
			else
				count += 1
				if count >= 3 then
					a.RangeOverride = 26
				end
			end
		end
	end)
end

-- Sanji: Dodge the first direct hit within 2s of first entering melee range each battle.
-- Each landed basic applies Burn (3s) and 12% ArmorShred (3s).
local function installSanji(s: State, a: Actor, spec: Types.PassiveSpec)
	local dodged = false
	local firstMeleeAt: number? = nil
	local reg = withHooks(spec, { "OnBattleStart", "OnBasicAttack", "OnDamageTaken" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBattleStart" then
			dodged = false
			firstMeleeAt = nil
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if not target or target.HP <= 0 then
				return
			end
			R.Give(s, a, target, "Burn", 0, 3, "SanjiBurn", 1)
			R.Give(s, a, target, "ArmorShred", 0.12, 3, "SanjiShred", 1)
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "Before" and c.Target == a.Key then
			if dodged or (c.Kind ~= "Basic" and c.Kind ~= "Skill") then
				return
			end
			local src = s.Actors[c.Source]
			if not src then
				return
			end
			if R.Distance(a, src) <= 7 and not firstMeleeAt then
				firstMeleeAt = s.Now
			end
			if firstMeleeAt and (s.Now - firstMeleeAt) <= 2 then
				dodged = true
				c.Modifiers.Cancel = true
				emitProc(s, a.Key, spec.Id, src.Key)
			end
		end
	end)
end

local INSTALLERS: { [string]: (State, Actor, Types.PassiveSpec) -> () } = {
	Bulma = installBulma,
	Chopper = installChopper,
	MrSatan = installMrSatan,
	Sakura = installSakura,
	Neji = installNeji,
	Gon = installGon,
	Sanji = installSanji,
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
