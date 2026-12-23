--!strict
-- Combat hook executor for all 25 tactical traits in TraitCatalog.
-- Pure CLI-compatible (no Roblox service calls).

local Types = require("./CombatTypes")
local Combat = require("./CombatResolver")
local Passive = require("./PassiveEngine")
local Status = require("./StatusEffectSystem")
local R = require("./RuleSupport")

type Actor = Combat.Actor
type State = Combat.State
type Context = Passive.Context
type Hook = Types.PassiveHook

local TraitEffects = {}

-- Per-battle tracking for BloodMonarch overheal -> Shield conversion.
local bloodMonarchHolders: { [string]: boolean } = {}

function TraitEffects.ClearBattle(_battleId: number)
	table.clear(bloodMonarchHolders)
end

function TraitEffects.HandleOverheal(s: State, source: Actor, overheal: number)
	if not bloodMonarchHolders[source.Key] or overheal <= 0 or source.HP <= 0 then
		return
	end
	if not Passive.Ready(s.Passive, source.Key, "trait_bloodmonarch_oh", nil, s.Now, 1) then
		return
	end
	local cap = math.round(source.MaxHP * 0.25)
	local shieldAmt = math.min(cap, math.round(overheal))
	if shieldAmt > 0 then
		R.Give(s, source, source, "Shield", shieldAmt, 5, "Trait_BloodMonarch_Shield", 1)
	end
end

local function emitProc(s: State, ownerKey: string, traitId: string, targetKey: string)
	if s.Adapter.OnProc then
		s.Adapter.OnProc(ownerKey, "Trait_" .. traitId, targetKey)
	end
end

local function lowestAlly(s: State, a: Actor): Actor?
	local best: Actor? = nil
	local bestFrac = math.huge
	for _, key in s.Keys do
		local ally = s.Actors[key]
		if ally and ally.Side == a.Side and ally.HP > 0 then
			local frac = ally.HP / math.max(1, ally.MaxHP)
			if not best or frac < bestFrac or (frac == bestFrac and ally.Key < best.Key) then
				best = ally
				bestFrac = frac
			end
		end
	end
	return best
end

local function installSingleTrait(s: State, a: Actor, traitId: string)
	local ownerKey = a.Key
	local oppSide: "Unit" | "Enemy" = if a.Side == "Unit" then "Enemy" else "Unit"

	if traitId == "Ironclad" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Ironclad", Name = "Ironclad", Description = "", Hooks = { "OnBattleStart" } }, function(_, _, _)
			R.Give(s, a, a, "Shield", math.round(a.MaxHP * 0.10), 8, "Trait_Ironclad_Shield", 1)
			emitProc(s, ownerKey, traitId, ownerKey)
		end)
	elseif traitId == "Quickdraw" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Quickdraw", Name = "Quickdraw", Description = "", Hooks = { "OnBattleStart" } }, function(_, _, _)
			Combat.Charge(s, ownerKey, 2)
			emitProc(s, ownerKey, traitId, ownerKey)
		end)
	elseif traitId == "VanguardGrit" then
		a.Armor += 12
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_VanguardGrit", Name = "Vanguard Grit", Description = "", Hooks = { "OnBattleStart" } }, function(_, _, _)
			local foes = R.List(s, oppSide, a.X, a.Z, 40)
			if #foes > 0 then
				R.Give(s, a, foes[1], "Taunt", 0, 4, "Trait_Vanguard_Taunt", 1)
				emitProc(s, ownerKey, traitId, foes[1].Key)
			end
		end)
	elseif traitId == "Sharpshooter" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Sharpshooter", Name = "Sharpshooter", Description = "", Hooks = { "OnHitLanded" } }, function(_, _, c: Context)
			if c.Stage ~= "Before" or c.Source ~= ownerKey then
				return
			end
			local target = s.Actors[c.Target]
			if target and R.Distance(a, target) > 10 then
				c.Modifiers.Multiplier *= 1.12
			end
		end)
	elseif traitId == "Swiftfoot" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Swiftfoot", Name = "Swiftfoot", Description = "", Hooks = { "OnBasicAttack" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey then
				return
			end
			local n = Passive.Count(s.Passive, ownerKey, "trait_swift_cnt", nil, 1)
			if n % 4 == 0 then
				R.Give(s, a, a, "Haste", 0.12, 3, "Trait_Swiftfoot_Haste", 1)
				emitProc(s, ownerKey, traitId, ownerKey)
			end
		end)
	elseif traitId == "Leechfang" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Leechfang", Name = "Leechfang", Description = "", Hooks = { "OnBasicAttack" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey or not c.Result or c.Result.HPRemoved <= 0 then
				return
			end
			Combat.Heal(s, ownerKey, ownerKey, math.round(c.Result.HPRemoved * 0.08))
		end)
	elseif traitId == "Pyromancer" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Pyromancer", Name = "Pyromancer", Description = "", Hooks = { "OnBasicAttack", "OnHitLanded" } }, function(_, hook: Hook, c: Context)
			if c.Source ~= ownerKey then
				return
			end
			local target = s.Actors[c.Target]
			if not target then
				return
			end
			if hook == "OnHitLanded" and c.Stage == "Before" then
				if Status.Get(s.Status, target.Key, "Burn") then
					c.Modifiers.Multiplier *= 1.18
				end
			elseif hook == "OnBasicAttack" and c.Stage == "After" then
				local n = Passive.Count(s.Passive, ownerKey, "trait_pyro_cnt", nil, 1)
				if n % 3 == 0 and target.HP > 0 then
					R.Give(s, a, target, "Burn", 0, 3.5, "Trait_Pyro_Burn", 1)
					emitProc(s, ownerKey, traitId, target.Key)
				end
			end
		end)
	elseif traitId == "Frostbite" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Frostbite", Name = "Frostbite", Description = "", Hooks = { "OnBasicAttack" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey then
				return
			end
			local target = s.Actors[c.Target]
			if not target or target.HP <= 0 then
				return
			end
			local n = Passive.Count(s.Passive, ownerKey, "trait_frost_cnt", nil, 1)
			if n % 4 == 0 then
				R.Give(s, a, target, "Slow", 0.25, 3, "Trait_Frost_Slow", 1)
				if s.Adapter.Random() < 0.25 then
					R.Give(s, a, target, "Freeze", 0, 1.2, "Trait_Frost_Freeze", 1)
				end
				emitProc(s, ownerKey, traitId, target.Key)
			end
		end)
	elseif traitId == "Voltstep" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Voltstep", Name = "Voltstep", Description = "", Hooks = { "OnHitLanded" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey or c.Depth > 0 then
				return
			end
			local target = s.Actors[c.Target]
			if not target then
				return
			end
			local n = Passive.Count(s.Passive, ownerKey, "trait_volt_cnt", nil, 1)
			if n % 3 == 0 then
				local foes = R.List(s, oppSide, target.X, target.Z, 16)
				for _, foe in ipairs(foes) do
					if foe.Key ~= target.Key and foe.HP > 0 then
						R.Proc(s, a, foe, a.Attack * 0.45, c, false, "Proc")
						emitProc(s, ownerKey, traitId, foe.Key)
						break
					end
				end
			end
		end)
	elseif traitId == "Venomblade" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Venomblade", Name = "Venomblade", Description = "", Hooks = { "OnHitLanded" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey or c.Depth > 0 then
				return
			end
			local target = s.Actors[c.Target]
			if not target or target.HP <= 0 then
				return
			end
			if Passive.Ready(s.Passive, ownerKey, "trait_venom_cd", target.Key, s.Now, 4) then
				R.Give(s, a, target, "Bleed", 0, 3, "Trait_Venom_Bleed", 1)
				R.Give(s, a, target, "AntiHeal", 0.40, 4, "Trait_Venom_AntiHeal", 1)
				emitProc(s, ownerKey, traitId, target.Key)
			end
		end)
	elseif traitId == "Sunderer" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Sunderer", Name = "Sunderer", Description = "", Hooks = { "OnBasicAttack", "OnSkillCast" } }, function(_, hook: Hook, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey then
				return
			end
			local target = s.Actors[c.Target]
			if not target or target.HP <= 0 then
				return
			end
			if hook == "OnSkillCast" then
				R.Give(s, a, target, "ArmorShred", 0.25, 5, "Trait_Sunder_Shred", 1)
				emitProc(s, ownerKey, traitId, target.Key)
			else
				local n = Passive.Count(s.Passive, ownerKey, "trait_sunder_cnt", nil, 1)
				if n % 3 == 0 then
					R.Give(s, a, target, "ArmorShred", 0.20, 5, "Trait_Sunder_Shred", 1)
					emitProc(s, ownerKey, traitId, target.Key)
				end
			end
		end)
	elseif traitId == "AegisWeaver" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_AegisWeaver", Name = "Aegis Weaver", Description = "", Hooks = { "OnSkillCast" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey then
				return
			end
			local ally = lowestAlly(s, a)
			if ally then
				local amt = math.round(ally.MaxHP * 0.10)
				Combat.Heal(s, ownerKey, ally.Key, amt)
				R.Give(s, a, ally, "Shield", amt, 6, "Trait_Aegis_Shield", 1)
				emitProc(s, ownerKey, traitId, ally.Key)
			end
		end)
	elseif traitId == "GlassCannon" then
		-- Pure stat trade-off (+42% DMG, +12% Crit, -18% HP) applied in StatCalculator; nothing extra needed.
		return
	elseif traitId == "Executioner" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Executioner", Name = "Executioner", Description = "", Hooks = { "OnHitLanded", "OnKill" } }, function(_, hook: Hook, c: Context)
			if c.Source ~= ownerKey then
				return
			end
			if hook == "OnHitLanded" and c.Stage == "Before" then
				local target = s.Actors[c.Target]
				if target and target.MaxHP > 0 and (target.HP / target.MaxHP) <= 0.30 then
					c.Modifiers.Multiplier *= 1.35
				end
			elseif hook == "OnKill" then
				Combat.Charge(s, ownerKey, 2)
				emitProc(s, ownerKey, traitId, c.Target)
			end
		end)
	elseif traitId == "Berserker" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Berserker", Name = "Berserker", Description = "", Hooks = { "OnHitLanded", "OnDamageTaken" } }, function(_, hook: Hook, c: Context)
			if hook == "OnHitLanded" and c.Stage == "Before" and c.Source == ownerKey then
				local missingFrac = math.clamp(1 - (a.HP / math.max(1, a.MaxHP)), 0, 1)
				c.Modifiers.Multiplier *= (1 + 0.45 * missingFrac)
			elseif hook == "OnDamageTaken" and c.Stage == "After" and c.Target == ownerKey and a.HP > 0 then
				local missingFrac = math.clamp(1 - (a.HP / math.max(1, a.MaxHP)), 0, 1)
				if missingFrac >= 0.25 and Passive.Ready(s.Passive, ownerKey, "trait_berserk_haste", nil, s.Now, 3) then
					R.Give(s, a, a, "Haste", 0.25 * missingFrac, 3.5, "Trait_Berserk_Haste", 1)
				end
			end
		end)
	elseif traitId == "Tactician" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Tactician", Name = "Tactician", Description = "", Hooks = { "OnBattleStart" } }, function(_, _, _)
			local allies = R.List(s, a.Side, a.X, a.Z, 8.5)
			for _, ally in ipairs(allies) do
				R.Give(s, a, ally, "Shield", math.round(ally.MaxHP * 0.08), 10, "Trait_Tactician_Shield", 1)
				R.Give(s, a, ally, "Haste", 0.12, 8, "Trait_Tactician_Haste", 1)
			end
			emitProc(s, ownerKey, traitId, ownerKey)
		end)
	elseif traitId == "Opportunist" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Opportunist", Name = "Opportunist", Description = "", Hooks = { "OnHitLanded" } }, function(_, _, c: Context)
			if c.Stage ~= "Before" or c.Source ~= ownerKey then
				return
			end
			if Status.Debuffed(s.Status, c.Target) then
				c.Modifiers.Multiplier *= 1.28
			end
		end)
	elseif traitId == "ChronoEcho" then
		a.Threshold = math.max(3, a.Threshold - 1)
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_ChronoEcho", Name = "Chrono Echo", Description = "", Hooks = { "OnSkillCast" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey or c.Depth > 0 then
				return
			end
			if s.Adapter.Random() < 0.30 then
				Combat.Charge(s, ownerKey, 2)
				local target = s.Actors[c.Target]
				if target and target.Side == oppSide and target.HP > 0 then
					R.Proc(s, a, target, a.Attack * 0.55, c, true, "Proc")
				end
				emitProc(s, ownerKey, traitId, c.Target)
			end
		end)
	elseif traitId == "SoulHarvester" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_SoulHarvester", Name = "Soul Harvester", Description = "", Hooks = { "OnKill", "OnHitLanded" } }, function(_, hook: Hook, c: Context)
			if c.Source ~= ownerKey then
				return
			end
			if hook == "OnKill" then
				local stacks = Passive.Count(s.Passive, ownerKey, "trait_harvester_stacks", nil, 1)
				if stacks <= 5 then
					Combat.Heal(s, ownerKey, ownerKey, math.round(a.MaxHP * 0.15))
					emitProc(s, ownerKey, traitId, ownerKey)
				end
			elseif hook == "OnHitLanded" and c.Stage == "Before" then
				local stacks = math.min(5, Passive.Count(s.Passive, ownerKey, "trait_harvester_stacks", nil, 0))
				if stacks > 0 then
					c.Modifiers.Multiplier *= (1 + stacks * 0.12)
				end
			end
		end)
	elseif traitId == "Thunderlord" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_Thunderlord", Name = "Thunderlord", Description = "", Hooks = { "OnCrit" } }, function(_, _, c: Context)
			if c.Source ~= ownerKey or c.Depth > 0 then
				return
			end
			local target = s.Actors[c.Target]
			if not target then
				return
			end
			if Passive.Ready(s.Passive, ownerKey, "trait_thunderlord_cd", nil, s.Now, 3) then
				R.Give(s, a, a, "Haste", 0.15, 3, "Trait_Thunderlord_Haste", 1)
				local foes = R.List(s, oppSide, target.X, target.Z, 12)
				for i = 1, math.min(3, #foes) do
					R.Proc(s, a, foes[i], a.Attack * 0.60, c, false, "Proc")
				end
				emitProc(s, ownerKey, traitId, target.Key)
			end
		end)
	elseif traitId == "GlacierFortress" then
		a.Armor += 20
		a.ControlResist = math.min(0.75, (a.ControlResist or 0) + 0.25)
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_GlacierFortress", Name = "Glacier Fortress", Description = "", Hooks = { "OnDamageTaken" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Target ~= ownerKey or c.Depth > 0 then
				return
			end
			local attacker = s.Actors[c.Source]
			if not attacker or attacker.Side ~= oppSide or attacker.HP <= 0 then
				return
			end
			R.Give(s, a, attacker, "Slow", 0.30, 2.5, "Trait_Glacier_Slow", 1)
			if Passive.Ready(s.Passive, ownerKey, "trait_glacier_freeze", attacker.Key, s.Now, 6) then
				R.Give(s, a, attacker, "Freeze", 0, 1.0, "Trait_Glacier_Freeze", 1)
				emitProc(s, ownerKey, traitId, attacker.Key)
			end
		end)
	elseif traitId == "BloodMonarch" then
		bloodMonarchHolders[ownerKey] = true
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_BloodMonarch", Name = "Blood Monarch", Description = "", Hooks = { "OnHitLanded" } }, function(_, _, c: Context)
			if c.Stage ~= "After" or c.Source ~= ownerKey or not c.Result or c.Result.HPRemoved <= 0 then
				return
			end
			Combat.Heal(s, ownerKey, ownerKey, math.round(c.Result.HPRemoved * 0.14))
		end)
	elseif traitId == "AstralSovereign" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_AstralSovereign", Name = "Astral Sovereign", Description = "", Hooks = { "OnPeriodicTick" } }, function(_, _, c: Context)
			if a.HP <= 0 then
				return
			end
			if Passive.Ready(s.Passive, ownerKey, "trait_astral_nova", nil, s.Now, 6) then
				local foes = R.List(s, oppSide, a.X, a.Z, 20)
				for i = 1, math.min(4, #foes) do
					R.Proc(s, a, foes[i], a.Attack * 0.85, c, true, "Proc")
				end
				if #foes > 0 then
					emitProc(s, ownerKey, traitId, foes[1].Key)
				end
			end
		end)
	elseif traitId == "DomainBreaker" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_DomainBreaker", Name = "Domain Breaker", Description = "", Hooks = { "OnHitLanded" } }, function(_, _, c: Context)
			if c.Stage ~= "Before" or c.Source ~= ownerKey then
				return
			end
			c.Modifiers.BypassShield = true
			c.Modifiers.BypassReduction = true
			local target = s.Actors[c.Target]
			if target and target.IsBoss then
				c.Modifiers.Multiplier *= 1.30
			end
		end)
	elseif traitId == "ImmortalPhoenix" then
		Passive.Register(s.Passive, ownerKey, { Id = "Trait_ImmortalPhoenix", Name = "Immortal Phoenix", Description = "", Hooks = { "OnFatalDamage" } }, function(_, _, c: Context)
			if c.Target ~= ownerKey then
				return
			end
			if Passive.Ready(s.Passive, ownerKey, "trait_phoenix_revive", nil, s.Now, math.huge) then
				c.Modifiers.RescueHP = math.max(c.Modifiers.RescueHP, math.round(a.MaxHP * 0.55))
				R.Give(s, a, a, "Invulnerable", 0, 2.0, "Trait_Phoenix_Invuln", 1)
				Combat.Charge(s, ownerKey, a.Threshold)
				local foes = R.List(s, oppSide, a.X, a.Z, 16)
				for _, foe in ipairs(foes) do
					R.Give(s, a, foe, "Burn", 0, 4, "Trait_Phoenix_Burn", 1)
				end
				emitProc(s, ownerKey, traitId, ownerKey)
			end
		end)
	end
end

function TraitEffects.Install(s: State, a: Actor, traits: { string }?)
	if type(traits) ~= "table" or #traits == 0 then
		return
	end
	local seen: { [string]: boolean } = {}
	for i = 1, math.min(2, #traits) do
		local traitId = traits[i]
		if type(traitId) == "string" and not seen[traitId] then
			seen[traitId] = true
			installSingleTrait(s, a, traitId)
		end
	end
end

return TraitEffects
