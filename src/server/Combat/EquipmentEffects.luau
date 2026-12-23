--!strict
-- Installs all 18 equipment item effects and 12 set bonus thresholds (2pc / 3pc).
-- Pure CLI-compatible (no Roblox service calls).

local Types = require("./CombatTypes")
local Combat = require("./CombatResolver")
local Passive = require("./PassiveEngine")
local Status = require("./StatusEffectSystem")
local R = require("./RuleSupport")

-- Pure CLI- & Studio-safe EquipId -> SetId map (mirrors shared/EquipmentCatalog.luau).
local EQUIP_SET_BY_ID: { [string]: string } = {
	Wep_T1_IronBlade = "CrimsonVampire",
	Neck_T1_CopperCharm = "CrimsonVampire",
	Relic_T1_BloodVial = "CrimsonVampire",
	Wep_T1_SparkRod = "ThunderTempo",
	Neck_T1_StormWire = "ThunderTempo",
	Relic_T1_StormCell = "ThunderTempo",
	Wep_T2_MythrilCleaver = "ObsidianAegis",
	Neck_T2_MythrilPendant = "ObsidianAegis",
	Relic_T2_Bastion = "ObsidianAegis",
	Wep_T2_GraveEdge = "CursedExecutioner",
	Neck_T2_AshFang = "CursedExecutioner",
	Relic_T2_BlackSigil = "CursedExecutioner",
	Wep_T3_CelestialEdge = "CelestialSovereign",
	Neck_T3_VoidHeart = "CelestialSovereign",
	Relic_T3_StarDial = "CelestialSovereign",
	Wep_T3_SunStaff = "DawnMedic",
	Neck_T3_Halo = "DawnMedic",
	Relic_T3_Daybreak = "DawnMedic",
}

type Actor = Combat.Actor
type State = Combat.State
type Context = Passive.Context
type Hook = Types.PassiveHook

export type EquippedItemRef = {
	GUID: string,
	EquipId: string,
}

local EquipmentEffects = {}

-- Per-battle tracking for Celestial Sovereign 3pc holders & Dawn Medic / Crimson Vampire hooks.
local celestialThreePiece: { [string]: boolean } = {}
local overhealHolders: { [string]: boolean } = {}
local shieldBreakHolders: { [string]: boolean } = {}
local dawnThreePiece: { [string]: boolean } = {}

local function weakestAlly(s: State, a: Actor, excludeSelf: boolean): Actor?
	local best: Actor? = nil
	local bestFrac = math.huge
	for _, key in s.Keys do
		local ally = s.Actors[key]
		if ally and ally.Side == a.Side and ally.HP > 0 and (not excludeSelf or ally.Key ~= a.Key) then
			local frac = ally.HP / ally.MaxHP
			if not best or frac < bestFrac or (frac == bestFrac and ally.Key < best.Key) then
				best = ally
				bestFrac = frac
			end
		end
	end
	return best
end

local function weakestDebuffedAlly(s: State, a: Actor): Actor?
	local best: Actor? = nil
	local bestFrac = math.huge
	for _, key in s.Keys do
		local ally = s.Actors[key]
		if ally and ally.Side == a.Side and ally.HP > 0 and Status.Debuffed(s.Status, ally.Key) then
			local frac = ally.HP / ally.MaxHP
			if not best or frac < bestFrac or (frac == bestFrac and ally.Key < best.Key) then
				best = ally
				bestFrac = frac
			end
		end
	end
	return best
end

function EquipmentEffects.ClearBattle(_battleId: number)
	table.clear(celestialThreePiece)
	table.clear(overhealHolders)
	table.clear(shieldBreakHolders)
	table.clear(dawnThreePiece)
end

-- Called by BossPatterns when a boss telegraph begins (Playbook Section 5: Celestial Sovereign 3pc).
function EquipmentEffects.OnBossTelegraph(s: State, threatenedKeys: { string })
	local anyHolder = false
	for key in celestialThreePiece do
		local holder = s.Actors[key]
		if holder and holder.HP > 0 then
			anyHolder = true
			break
		end
	end
	if not anyHolder then
		return
	end
	if not Passive.Ready(s.Passive, "team", "celestial_3pc_telegraph", nil, s.Now, 9) then
		return
	end
	for _, key in threatenedKeys do
		local ally = s.Actors[key]
		if ally and ally.Side == "Unit" and ally.HP > 0 then
			R.Give(s, ally, ally, "Shield", math.round(ally.MaxHP * 0.09), 3, "CelestialTelegraphShield", 1)
		end
	end
end

-- Resolver adapter helpers for Crimson Vampire 3pc, Obsidian Aegis 3pc, Dawn Medic 3pc.
function EquipmentEffects.HandleOverheal(s: State, source: Actor, overheal: number)
	if not overhealHolders[source.Key] or overheal <= 0 or source.HP <= 0 then
		return
	end
	if not Passive.Ready(s.Passive, source.Key, "cv_3pc_overheal", nil, s.Now, 1) then
		return
	end
	local shieldAmt = math.min(math.round(overheal * 0.5), math.round(source.MaxHP * 0.12))
	if shieldAmt > 0 then
		R.Give(s, source, source, "Shield", shieldAmt, 5, "CrimsonOverhealShield", 1)
	end
end

function EquipmentEffects.HandleShieldBreak(s: State, victim: Actor, _sourceKey: string)
	if not shieldBreakHolders[victim.Key] or victim.HP <= 0 then
		return
	end
	if not Passive.Ready(s.Passive, victim.Key, "oa_3pc_break", nil, s.Now, 10) then
		return
	end
	for _, e in R.List(s, "Enemy", victim.X, victim.Z, 13) do
		R.Give(s, victim, e, "Taunt", 1, 1, "ObsidianBreakTaunt", 1)
	end
	R.Give(s, victim, victim, "DamageReduction", 0.25, 3, "ObsidianBreakDR", 1)
end

function EquipmentEffects.HandleHealAlly(s: State, source: Actor, target: Actor, _amount: number)
	if not dawnThreePiece[source.Key] or target.HP <= 0 then
		return
	end
	if not Passive.Ready(s.Passive, source.Key, "dm_3pc_heal", nil, s.Now, 6) then
		return
	end
	Status.Cleanse(s.Status, target.Key, 1)
	R.Give(s, source, target, "Haste", 0.20, 4, "DawnMedicHaste", 1)
end

local ITEM_HOOKS: { [string]: { Hook } } = {
	Wep_T1_IronBlade = { "OnHitLanded" },
	Neck_T1_CopperCharm = { "OnBasicAttack" },
	Relic_T1_BloodVial = { "OnDamageTaken" },
	Wep_T1_SparkRod = { "OnBasicAttack" },
	Neck_T1_StormWire = { "OnCrit" },
	Wep_T2_MythrilCleaver = { "OnDamageTaken" },
	Neck_T2_MythrilPendant = { "OnBattleStart" },
	Wep_T2_GraveEdge = { "OnHitLanded" },
	Neck_T2_AshFang = { "OnCrit" },
	Relic_T2_BlackSigil = { "OnHitLanded" },
	Wep_T3_CelestialEdge = { "OnHitLanded" },
	Neck_T3_VoidHeart = { "OnDamageTaken" },
	Relic_T3_StarDial = { "OnDamageTaken" },
	Wep_T3_SunStaff = { "OnBasicAttack" },
	Neck_T3_Halo = { "OnDamageTaken" },
	Relic_T3_Daybreak = { "OnPeriodicTick" },
}

local function registerItem(s: State, a: Actor, equipId: string)
	local key = "Equip_" .. equipId
	local basicCount = 0
	local daybreakNext = s.StartedAt + 8
	local haloUsed = false

	if equipId == "Relic_T1_StormCell" then
		a.Threshold = math.max(3, a.Threshold - 1)
		return
	elseif equipId == "Relic_T2_Bastion" then
		a.ControlResist = math.min(0.6, (a.ControlResist or 0) + 0.25)
		return
	end

	local hooks = ITEM_HOOKS[equipId]
	if not hooks then
		return
	end

	Passive.Register(s.Passive, a.Key, { Id = key, Name = equipId, Description = "", Hooks = hooks }, function(owner, hook, c)
		if owner ~= a.Key then
			return
		end
		if equipId == "Wep_T1_IronBlade" and hook == "OnHitLanded" and c.Stage == "After" and c.Source == a.Key then
			if (c.Kind == "Basic" or c.Kind == "Skill") and c.Result and c.Result.HPRemoved > 0 then
				Combat.Heal(s, a.Key, a.Key, c.Result.HPRemoved * 0.06)
			end
		elseif equipId == "Neck_T1_CopperCharm" and hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			basicCount += 1
			if basicCount >= 3 then
				basicCount = 0
				local target = s.Actors[c.Target]
				if target and target.HP > 0 then
					R.Give(s, a, target, "Bleed", 0, 3, "CopperCharmBleed", 1)
				end
			end
		elseif equipId == "Relic_T1_BloodVial" and hook == "OnDamageTaken" and c.Stage == "After" then
			if c.Kind == "DoT" and c.DotId == "Bleed" and c.Source == a.Key and c.Result and c.Result.HPRemoved > 0 then
				if Passive.Ready(s.Passive, a.Key, "blood_vial", nil, s.Now, 1) then
					Combat.Heal(s, a.Key, a.Key, c.Result.HPRemoved * 0.20)
				end
			end
		elseif equipId == "Wep_T1_SparkRod" and hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			basicCount += 1
			if basicCount >= 5 then
				basicCount = 0
				Combat.Charge(s, a.Key, 1)
			end
		elseif equipId == "Neck_T1_StormWire" and hook == "OnCrit" and c.Stage == "After" and c.Source == a.Key then
			if Passive.Ready(s.Passive, a.Key, "storm_wire", nil, s.Now, 5) then
				R.Give(s, a, a, "Haste", 0.14, 3, "StormWireHaste", 1)
			end
		elseif equipId == "Wep_T2_MythrilCleaver" and hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key then
			if not c.IsRanged and (c.Kind == "Basic" or c.Kind == "Skill") and c.Result and c.Result.HPRemoved > 0 then
				local src = s.Actors[c.Source]
				if src and src.HP > 0 then
					local dmg = math.min(c.Result.HPRemoved * 0.12, a.Attack * 0.7)
					if dmg > 0 then
						R.Proc(s, a, src, dmg, c, false, "Reflect")
					end
				end
			end
		elseif equipId == "Neck_T2_MythrilPendant" and hook == "OnBattleStart" then
			R.Give(s, a, a, "Shield", math.round(a.MaxHP * 0.12), 7, "MythrilPendantShield", 1)
		elseif equipId == "Wep_T2_GraveEdge" and hook == "OnHitLanded" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and target.HP > 0 and (c.Kind == "Basic" or c.Kind == "Skill") and (target.HP / target.MaxHP) < 0.25 then
				if Passive.Ready(s.Passive, a.Key, "grave_edge", nil, s.Now, 5) then
					local mult = if target.IsBoss then 0.6 else 1.5
					R.Proc(s, a, target, a.Attack * mult, c, true, "Proc")
				end
			end
		elseif equipId == "Neck_T2_AshFang" and hook == "OnCrit" and c.Stage == "After" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and target.HP > 0 and Passive.Ready(s.Passive, a.Key, "ash_fang", nil, s.Now, 2) then
				R.Give(s, a, target, "Burn", 0, 4, "AshFangBurn", 1)
			end
		elseif equipId == "Relic_T2_BlackSigil" and hook == "OnHitLanded" and c.Stage == "After" and c.Source == a.Key then
			if c.Kind == "Skill" and c.HitIndex == 1 then
				local target = s.Actors[c.Target]
				if target and target.HP > 0 then
					R.Give(s, a, target, "ArmorShred", 0.22, 5, "BlackSigilShred", 1)
				end
			end
		elseif equipId == "Wep_T3_CelestialEdge" and hook == "OnHitLanded" and c.Stage == "Before" and c.Source == a.Key then
			local target = s.Actors[c.Target]
			if target and target.IsBoss then
				c.Modifiers.Multiplier *= 1.18
			end
		elseif equipId == "Neck_T3_VoidHeart" and hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key then
			local src = s.Actors[c.Source]
			if src and src.IsBoss and c.Result and c.Result.Applied and Passive.Ready(s.Passive, a.Key, "void_heart", nil, s.Now, 7) then
				R.Give(s, a, a, "DamageReduction", 0.22, 3, "VoidHeartDR", 1)
			end
		elseif equipId == "Relic_T3_StarDial" and hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key then
			local src = s.Actors[c.Source]
			if src and src.IsBoss and c.Kind == "Skill" and a.HP > 0 and Passive.Ready(s.Passive, a.Key, "star_dial", nil, s.Now, 6) then
				Combat.Charge(s, a.Key, 2)
			end
		elseif equipId == "Wep_T3_SunStaff" and hook == "OnBasicAttack" and c.Stage == "After" and c.Source == a.Key then
			basicCount += 1
			if basicCount >= 4 then
				basicCount = 0
				local ally = weakestAlly(s, a, false)
				if ally then
					Combat.Heal(s, a.Key, ally.Key, ally.MaxHP * 0.05)
				end
			end
		elseif equipId == "Neck_T3_Halo" and hook == "OnDamageTaken" and c.Stage == "After" and c.Target == a.Key then
			if not haloUsed and a.HP > 0 and (a.HP / a.MaxHP) < 0.35 then
				haloUsed = true
				R.Give(s, a, a, "Shield", math.round(a.MaxHP * 0.12), 5, "SolarHaloShield", 1)
				local other = weakestAlly(s, a, true)
				if other then
					R.Give(s, a, other, "Shield", math.round(other.MaxHP * 0.12), 5, "SolarHaloShield", 1)
				end
			end
		elseif equipId == "Relic_T3_Daybreak" and hook == "OnPeriodicTick" then
			if a.HP > 0 and s.Now >= daybreakNext then
				daybreakNext = s.Now + 8
				local ally = weakestDebuffedAlly(s, a)
				if ally then
					Status.Cleanse(s.Status, ally.Key, 1)
					Combat.Heal(s, a.Key, ally.Key, ally.MaxHP * 0.06)
				end
			end
		end
	end)
end

local function registerSet(s: State, a: Actor, setId: string, count: number)
	local basicCount = 0
	if count >= 2 then
		if setId == "CrimsonVampire" then
			Passive.Register(s.Passive, a.Key, { Id = "Set_CV_2", Name = "CV 2pc", Description = "", Hooks = { "OnHitLanded" } }, function(owner, hook, c)
				if owner == a.Key and hook == "OnHitLanded" and c.Stage == "After" and c.Source == a.Key and c.Result and c.Result.HPRemoved > 0 then
					if Status.Get(s.Status, c.Target, "Bleed") then
						Combat.Heal(s, a.Key, a.Key, c.Result.HPRemoved * 0.05)
					end
				end
			end)
		elseif setId == "ThunderTempo" then
			Passive.Register(s.Passive, a.Key, { Id = "Set_TT_2", Name = "TT 2pc", Description = "", Hooks = { "OnBattleStart" } }, function(owner, hook, _c)
				if owner == a.Key and hook == "OnBattleStart" then
					Combat.Charge(s, a.Key, 1)
					R.Give(s, a, a, "Haste", 0.10, 4, "ThunderTempoOpen", 1)
				end
			end)
		elseif setId == "ObsidianAegis" then
			Passive.Register(s.Passive, a.Key, { Id = "Set_OA_2", Name = "OA 2pc", Description = "", Hooks = { "OnBattleStart" } }, function(owner, hook, _c)
				if owner == a.Key and hook == "OnBattleStart" then
					R.Give(s, a, a, "Shield", math.round(a.MaxHP * 0.10), 8, "ObsidianAegisOpen", 1)
				end
			end)
		elseif setId == "CursedExecutioner" then
			Passive.Register(s.Passive, a.Key, { Id = "Set_CE_2", Name = "CE 2pc", Description = "", Hooks = { "OnHitLanded" } }, function(owner, hook, c)
				if owner == a.Key and hook == "OnHitLanded" and c.Stage == "Before" and c.Source == a.Key then
					if Status.Get(s.Status, c.Target, "Mark") or Status.Get(s.Status, c.Target, "ArmorShred") then
						c.Modifiers.Multiplier *= 1.12
					end
				end
			end)
		elseif setId == "CelestialSovereign" then
			Passive.Register(s.Passive, a.Key, { Id = "Set_CS_2", Name = "CS 2pc", Description = "", Hooks = { "OnHitLanded" } }, function(owner, hook, c)
				if owner == a.Key and hook == "OnHitLanded" and c.Stage == "Before" and c.Source == a.Key then
					local target = s.Actors[c.Target]
					if target and target.IsBoss then
						c.Modifiers.Multiplier *= 1.15
					end
				end
			end)
		elseif setId == "DawnMedic" then
			a.HealShieldBonus = (a.HealShieldBonus or 0) + 0.12
		end
	end

	if count >= 3 then
		if setId == "CrimsonVampire" then
			overhealHolders[a.Key] = true
		elseif setId == "ThunderTempo" then
			Passive.Register(s.Passive, a.Key, { Id = "Set_TT_3", Name = "TT 3pc", Description = "", Hooks = { "OnBasicAttack" } }, function(owner, hook, c)
				if owner ~= a.Key or hook ~= "OnBasicAttack" or c.Stage ~= "After" or c.Source ~= a.Key then
					return
				end
				basicCount += 1
				if basicCount >= 4 then
					basicCount = 0
					if Passive.Ready(s.Passive, a.Key, "tt_3pc_chain", nil, s.Now, 3) then
						local primary = s.Actors[c.Target]
						local ax = if primary then primary.X else a.X
						local az = if primary then primary.Z else a.Z
						local hits = 0
						for _, t in R.List(s, "Enemy", ax, az, 13) do
							if primary and t.Key == primary.Key then
								continue
							end
							hits += 1
							if hits > 2 then
								break
							end
							R.Proc(s, a, t, a.Attack * 0.7, c, false, "Proc")
						end
					end
				end
			end)
		elseif setId == "ObsidianAegis" then
			shieldBreakHolders[a.Key] = true
		elseif setId == "CursedExecutioner" then
			Passive.Register(s.Passive, a.Key, { Id = "Set_CE_3", Name = "CE 3pc", Description = "", Hooks = { "OnKill" } }, function(owner, hook, c)
				if owner ~= a.Key or hook ~= "OnKill" or c.Source ~= a.Key then
					return
				end
				if not Passive.Ready(s.Passive, a.Key, "ce_3pc_kill", nil, s.Now, 5) then
					return
				end
				Combat.Charge(s, a.Key, 2)
				local victim = s.Actors[c.Target]
				if not victim then
					return
				end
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
					R.Give(s, a, nearest, "Mark", 0, 5, "Mark", 1)
				end
			end)
		elseif setId == "CelestialSovereign" then
			celestialThreePiece[a.Key] = true
		elseif setId == "DawnMedic" then
			dawnThreePiece[a.Key] = true
		end
	end
end

function EquipmentEffects.Install(s: State, a: Actor, equippedItems: { EquippedItemRef })
	local seenGUIDs: { [string]: boolean } = {}
	local setCounts: { [string]: number } = {}
	for _, ref in equippedItems do
		if seenGUIDs[ref.GUID] then
			continue
		end
		seenGUIDs[ref.GUID] = true
		local setId = EQUIP_SET_BY_ID[ref.EquipId]
		if not setId then
			continue
		end
		registerItem(s, a, ref.EquipId)
		setCounts[setId] = (setCounts[setId] or 0) + 1
	end
	for setId, count in setCounts do
		registerSet(s, a, setId, count)
	end
end

return EquipmentEffects
