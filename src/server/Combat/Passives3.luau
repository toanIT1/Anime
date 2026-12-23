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

local TILE = 6.5

local P = {}

-- Active magma pools keyed by Akainu actor key so Skills3 hit 3 can populate them.
type MagmaCell = { X: number, Z: number, ExpiresAt: number }
local magmaByOwner: { [string]: { MagmaCell } } = {}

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

local function addMagmaCell(ownerKey: string, x: number, z: number, now: number, duration: number)
	local list = magmaByOwner[ownerKey]
	if not list then
		list = {}
		magmaByOwner[ownerKey] = list
	end
	local gx = math.floor(x / TILE + 0.5) * TILE
	local gz = math.floor(z / TILE + 0.5) * TILE
	for _, cell in list do
		if math.abs(cell.X - gx) < 0.1 and math.abs(cell.Z - gz) < 0.1 then
			cell.ExpiresAt = math.max(cell.ExpiresAt, now + duration)
			return
		end
	end
	if #list >= 8 then
		table.remove(list, 1)
	end
	table.insert(list, { X = gx, Z = gz, ExpiresAt = now + duration })
end

function P.AddAkainuMagmaPool(s: State, a: Actor, cx: number, cz: number, duration: number)
	addMagmaCell(a.Key, cx, cz, s.Now, duration)
	addMagmaCell(a.Key, cx + TILE, cz, s.Now, duration)
	addMagmaCell(a.Key, cx - TILE, cz, s.Now, duration)
	addMagmaCell(a.Key, cx, cz + TILE, s.Now, duration)
	addMagmaCell(a.Key, cx, cz - TILE, s.Now, duration)
end

function P.ClearBattle(battleId: number)
	-- Keys are battle-scoped when called after Resolver.Clear; clear table cleanly.
	local _ = battleId
	table.clear(magmaByOwner)
end

-- Killua: +1 Static per landed basic, +6% Haste per stack for 4s (refreshing together).
-- At 4 stacks consume all, clear Haste, arc 0.85x + Stun 0.45s to primary & 2 nearest other enemies in 13 studs.
local function installGodspeed(s: State, a: Actor, spec: Types.PassiveSpec)
	local stacks = 0
	local expiresAt = -math.huge
	local reg = withHooks(spec, { "OnBasicAttack", "OnPeriodicTick" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			stacks += 1
			expiresAt = s.Now + 4
			if stacks >= 4 then
				stacks = 0
				expiresAt = -math.huge
				Status.Remove(s.Status, a.Key, "Haste:" .. a.Key, "Consumed")
				local primary = s.Actors[c.Target]
				if primary and primary.HP > 0 then
					R.Proc(s, a, primary, a.Attack * 0.85, c, false, "Proc")
					R.Give(s, a, primary, "Stun", 0, 0.45, "KilluaStaticStun", 1)
				end
				local ax = if primary then primary.X else a.X
				local az = if primary then primary.Z else a.Z
				local hitCount = 0
				for _, t in R.List(s, "Enemy", ax, az, 13) do
					if primary and t.Key == primary.Key then
						continue
					end
					hitCount += 1
					if hitCount > 2 then
						break
					end
					R.Proc(s, a, t, a.Attack * 0.85, c, false, "Proc")
					R.Give(s, a, t, "Stun", 0, 0.45, "KilluaStaticStun", 1)
				end
				emitProc(s, a.Key, spec.Id, c.Target)
			else
				R.Give(s, a, a, "Haste", 0.06 * stacks, 4, "KilluaStaticHaste", 1)
			end
			return
		end
		if hook == "OnPeriodicTick" then
			if stacks > 0 and s.Now >= expiresAt then
				stacks = 0
				expiresAt = -math.huge
				Status.Remove(s.Status, a.Key, "Haste:" .. a.Key, "Expired")
			end
		end
	end)
end

-- KanekiKen: Above 15% HP, pay 2% current HP (nonlethal Cost request) to add 0.4x true damage
-- and heal 15% of that basic's actual HP damage. On kill (3s cd): heal 12% MaxHP + 10% MaxHP Shield 5s.
local function installKaguneFrenzy(s: State, a: Actor, spec: Types.PassiveSpec)
	local reg = withHooks(spec, { "OnBasicAttack", "OnKill" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			if c.Result and c.Result.Applied and a.HP > a.MaxHP * 0.15 then
				local cost = math.round(a.HP * 0.02)
				if cost > 0 then
					local costReq = Combat.Request(a.Key, a.Key, "Cost", cost, c.RootId .. ":cost")
					costReq.Depth = c.Depth + 1
					Combat.ApplyDamage(s, costReq)
				end
				local target = s.Actors[c.Target]
				if target and target.HP > 0 then
					R.Proc(s, a, target, a.Attack * 0.4, c, true, "Proc")
				end
				if c.Result.HPRemoved > 0 then
					Combat.Heal(s, a.Key, a.Key, c.Result.HPRemoved * 0.15)
				end
			end
			return
		end
		if hook == "OnKill" and c.Source == a.Key then
			if Passive.Ready(s.Passive, a.Key, "kaneki_kill", nil, s.Now, 3) then
				Combat.Heal(s, a.Key, a.Key, a.MaxHP * 0.12)
				R.Give(s, a, a, "Shield", math.round(a.MaxHP * 0.10), 5, "KaguneShield", 1)
				emitProc(s, a.Key, spec.Id, c.Target)
			end
		end
	end)
end

-- Dio: Every 12s or on first surviving below 50% HP, TimeStop enemies in 13 studs for 1.1s. Shared cd 10s.
local function installWorldAuthority(s: State, a: Actor, spec: Types.PassiveSpec)
	local nextPeriodic = s.StartedAt + 12
	local belowHalfUsed = false
	local function trigger(targetKey: string?)
		if not Passive.Ready(s.Passive, a.Key, "dio_authority", nil, s.Now, 10) then
			return
		end
		for _, t in R.List(s, "Enemy", a.X, a.Z, 13) do
			if not Status.Get(s.Status, t.Key, "TimeStop") then
				R.Give(s, a, t, "TimeStop", 0, 1.1, "DioTimeStop", 1)
			end
		end
		emitProc(s, a.Key, spec.Id, targetKey)
	end
	local reg = withHooks(spec, { "OnPeriodicTick", "OnDamageTaken" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnPeriodicTick" then
			if a.HP > 0 and s.Now >= nextPeriodic then
				nextPeriodic = s.Now + 12
				trigger(nil)
			end
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key then
			if not belowHalfUsed and a.HP > 0 and (a.HP / a.MaxHP) < 0.5 then
				belowHalfUsed = true
				trigger(c.Source)
			end
		end
	end)
end

-- Vegeta: Direct hits +20% to bosses, +15% vs higher HP fraction (cap +30%).
-- Dealing or suffering a direct Crit grants +1 charge (shared 1.25s cd).
local function installSaiyanPride(s: State, a: Actor, spec: Types.PassiveSpec)
	local reg = withHooks(spec, { "OnHitLanded", "OnCrit", "OnDamageTaken" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnHitLanded" and c.Stage == "Before" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if not target or target.HP <= 0 then
				return
			end
			local bonus = 0
			if target.IsBoss then
				bonus += 0.20
			end
			if (target.HP / target.MaxHP) > (a.HP / a.MaxHP) then
				bonus += 0.15
			end
			c.Modifiers.Multiplier *= (1 + math.min(0.30, bonus))
			return
		end
		if hook == "OnCrit" and c.Stage == "After" and c.Source == a.Key then
			if Passive.Ready(s.Passive, a.Key, "vegeta_crit_charge", nil, s.Now, 1.25) then
				Combat.Charge(s, a.Key, 1)
				emitProc(s, a.Key, spec.Id, c.Target)
			end
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key and c.IsCrit and (c.Kind == "Basic" or c.Kind == "Skill") then
			if Passive.Ready(s.Passive, a.Key, "vegeta_crit_charge", nil, s.Now, 1.25) then
				Combat.Charge(s, a.Key, 1)
				emitProc(s, a.Key, spec.Id, c.Source)
			end
		end
	end)
end

-- Akainu: Landed basic leaves magma on target's cell for 3s. Skill hit 3 adds 5-cell pool for 5s.
-- Every 1s occupied cells apply Burn 3s and AntiHeal 35% 2s. Cap 8 cells per caster (retire oldest).
local function installAbsoluteJustice(s: State, a: Actor, spec: Types.PassiveSpec)
	magmaByOwner[a.Key] = {}
	local reg = withHooks(spec, { "OnBasicAttack", "OnPeriodicTick" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target then
				addMagmaCell(a.Key, target.X, target.Z, s.Now, 3)
			end
			return
		end
		if hook == "OnPeriodicTick" then
			local list = magmaByOwner[a.Key]
			if not list then
				return
			end
			local i = 1
			while i <= #list do
				local cell = list[i]
				if s.Now >= cell.ExpiresAt then
					table.remove(list, i)
				else
					for _, e in R.List(s, "Enemy", cell.X, cell.Z, TILE * 0.65) do
						R.Give(s, a, e, "Burn", 0, 3, "AkainuMagmaBurn", 1)
						R.Give(s, a, e, "AntiHeal", 0.35, 2, "AkainuMagmaAntiHeal", 1)
					end
					i += 1
				end
			end
		end
	end)
end

-- Garou: Counter surviving melee hit for 0.8x (1.2s cd). Gain 1 Adaptation vs attacker (6s, max 3):
-- 6% DR against attacker & +4 Crit points when striking attacker.
local function installWaterStream(s: State, a: Actor, spec: Types.PassiveSpec)
	local adaptation: { [string]: { Stacks: number, ExpiresAt: number } } = {}
	local reg = withHooks(spec, { "OnDamageTaken", "OnHitLanded" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnDamageTaken" and c.Target == a.Key then
			if c.Stage == "Before" then
				local entry = adaptation[c.Source]
				if entry and s.Now < entry.ExpiresAt and entry.Stacks > 0 then
					c.Modifiers.Multiplier *= (1 - 0.06 * entry.Stacks)
				end
				return
			end
			-- After stage
			if a.HP <= 0 or c.IsRanged or (c.Kind ~= "Basic" and c.Kind ~= "Skill") then
				return
			end
			local attacker = s.Actors[c.Source]
			if attacker and attacker.HP > 0 then
				local entry = adaptation[attacker.Key]
				if not entry or s.Now >= entry.ExpiresAt then
					entry = { Stacks = 0, ExpiresAt = 0 }
					adaptation[attacker.Key] = entry
				end
				entry.Stacks = math.min(3, entry.Stacks + 1)
				entry.ExpiresAt = s.Now + 6
				if Passive.Ready(s.Passive, a.Key, "garou_counter", nil, s.Now, 1.2) then
					R.Proc(s, a, attacker, a.Attack * 0.8, c, false, "Reflect")
					emitProc(s, a.Key, spec.Id, attacker.Key)
				end
			end
			return
		end
		if hook == "OnHitLanded" and c.Stage == "Before" and c.Source == a.Key then
			local entry = adaptation[c.Target]
			if entry and s.Now < entry.ExpiresAt and entry.Stacks > 0 then
				c.Modifiers.CritRateBonus = (c.Modifiers.CritRateBonus or 0) + 0.04 * entry.Stacks
			end
		end
	end)
end

-- MajinBuu: Restore 5% MaxHP every 4s. After losing >= 12% MaxHP in one hit (6s cd):
-- heal weakest other ally for 8% MaxHP and Shield them for 8% for 4s.
local function installElasticRegen(s: State, a: Actor, spec: Types.PassiveSpec)
	local healNext = s.StartedAt + 4
	local reg = withHooks(spec, { "OnPeriodicTick", "OnDamageTaken" })
	Passive.Register(s.Passive, a.Key, reg, function(owner: string, hook: Hook, c: Context)
		if owner ~= a.Key then
			return
		end
		if hook == "OnPeriodicTick" then
			if a.HP > 0 and s.Now >= healNext then
				healNext = s.Now + 4
				Combat.Heal(s, a.Key, a.Key, a.MaxHP * 0.05)
			end
			return
		end
		if hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key and c.Result then
			if c.Result.HPRemoved >= a.MaxHP * 0.12 and Passive.Ready(s.Passive, a.Key, "buu_aid", nil, s.Now, 6) then
				local weakest: Actor? = nil
				local bestFrac = math.huge
				for _, key in s.Keys do
					local ally = s.Actors[key]
					if ally and ally.Side == a.Side and ally.Key ~= a.Key and ally.HP > 0 then
						local frac = ally.HP / ally.MaxHP
						if not weakest or frac < bestFrac or (frac == bestFrac and ally.Key < weakest.Key) then
							weakest = ally
							bestFrac = frac
						end
					end
				end
				if weakest then
					Combat.Heal(s, a.Key, weakest.Key, weakest.MaxHP * 0.08)
					R.Give(s, a, weakest, "Shield", math.round(weakest.MaxHP * 0.08), 4, "BuuShield", 1)
					emitProc(s, a.Key, spec.Id, weakest.Key)
				end
			end
		end
	end)
end

local INSTALLERS: { [string]: (State, Actor, Types.PassiveSpec) -> () } = {
	Killua = installGodspeed,
	KanekiKen = installKaguneFrenzy,
	Dio = installWorldAuthority,
	Vegeta = installSaiyanPride,
	Akainu = installAbsoluteJustice,
	Garou = installWaterStream,
	MajinBuu = installElasticRegen,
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
