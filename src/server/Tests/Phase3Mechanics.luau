--!strict
-- Phase 3 mechanics: per-unit isolated fixtures exercising real PassivesN.Install + SkillsN.Pulse.
local Types = if game then require(game:GetService("ReplicatedStorage").Shared.Types) else require("../../shared/Types")
local Status = require("../Combat/StatusEffectSystem")
local Combat = require("../Combat/CombatResolver")
local Passives1 = require("../Combat/Passives1")
local Passives2 = require("../Combat/Passives2")
local Passives3 = require("../Combat/Passives3")
local Passives4 = require("../Combat/Passives4")
local Skills1 = require("../Combat/Skills1")
local Skills2 = require("../Combat/Skills2")
local Skills3 = require("../Combat/Skills3")
local Skills4 = require("../Combat/Skills4")

local loadCLI = require
local Roster = if game
	then require(game:GetService("ReplicatedStorage").Shared.TacticalRoster)
	else loadCLI("../../shared/TacticalRoster")

type PassivesModule = { Install: (Combat.State, Combat.Actor, Types.PassiveSpec) -> () }
type SkillsModule = { Pulse: (Combat.State, Combat.CastState, number) -> () }

local GROUPS: { { string } } = {
	{ "Bulma", "Chopper", "MrSatan", "Sakura", "Neji", "Gon", "Sanji" },
	{ "ZeroTwo", "Genos", "Choso", "Luffy", "Zoro", "Ichigo" },
	{ "Killua", "KanekiKen", "Dio", "Vegeta", "Akainu", "Garou", "MajinBuu" },
	{ "Gojo", "Goku", "Aizen", "Muzan", "Sukuna", "Saitama" },
}

local PASSIVES: { PassivesModule } = { Passives1, Passives2, Passives3, Passives4 }
local SKILLS: { SkillsModule } = { Skills1, Skills2, Skills3, Skills4 }

local function actor(
	key: string,
	side: "Unit" | "Enemy",
	series: Types.AnimeSeries?,
	role: Types.Role?,
	x: number,
	hp: number
): Combat.Actor
	return {
		Key = key,
		Side = side,
		UnitId = if side == "Unit" then key else nil,
		Series = series,
		Role = role,
		IsBoss = false,
		IsDummy = false,
		HP = hp,
		MaxHP = hp,
		ShieldHP = 0,
		Armor = 0,
		Attack = 100,
		Speed = 10,
		CritRate = 0,
		CritDamage = 1.5,
		Charge = 0,
		Threshold = 3,
		X = x,
		Z = 0,
	}
end

local function newState(
	actors: { [string]: Combat.Actor },
	pulse: (Combat.State, Combat.CastState, number) -> ()
): Combat.State
	local state: Combat.State? = nil
	local adapter: Combat.Adapter = {
		Read = function(_) end,
		Commit = function(a, hp, _)
			a.HP = hp
		end,
		Shield = function(a, hp)
			a.ShieldHP = hp
		end,
		Changed = function(_, _) end,
		Hit = function(_, _, _, _) end,
		Random = function()
			return 0
		end,
		Pulse = function(c, index)
			pulse(assert(state, "Missing combat state"), c, index)
		end,
	}
	state = Combat.New(-260026, 0, actors, adapter)
	return state
end

local function Run(): number
	local checks = 0
	local function check(cond: boolean, label: string)
		checks += 1
		if not cond then
			error("Phase3Mechanics failed: " .. label, 2)
		end
	end

	for groupIndex, group in GROUPS do
		local passives = PASSIVES[groupIndex]
		local skills = SKILLS[groupIndex]
		for _, unitId in group do
			local def = Roster[unitId]
			check(def ~= nil, `roster entry {unitId}`)
			if def == nil then
				continue
			end

			local owner = actor("owner", "Unit", def.Series, def.Role, 0, def.BaseHP)
			owner.UnitId = unitId
			local ally = actor("ally", "Unit", def.Series, def.Role, 6.5, def.BaseHP)
			ally.HP = math.max(1, math.floor(def.BaseHP * 0.4))
			local e1 = actor("e1", "Enemy", "Multiverse", nil, 5, 5000)
			local e2 = actor("e2", "Enemy", "Multiverse", nil, if unitId == "Garou" then -6 else 6, 5000)

			local map: { [string]: Combat.Actor } = {
				owner = owner,
				ally = ally,
				e1 = e1,
				e2 = e2,
			}

			local pulses = 0
			local s = newState(map, function(state, cast, index)
				pulses += 1
				skills.Pulse(state, cast, index)
			end)
			passives.Install(s, owner, def.Passive)
			local registered = 0
			for _, entries in s.Passive.Hooks do
				for _, entry in entries do
					if entry.Owner == "owner" then
						registered += 1
					end
				end
			end
			check(registered > 0, `{unitId} registered at least one passive handler`)

			Combat.Open(s)

			-- Charge owner to threshold so skill cast is permitted.
			owner.Charge = owner.Threshold

			local targetKey: string
			local shape = def.Skill.Shape
			if shape == "AllyAoE" then
				targetKey = "ally"
			elseif
				unitId == "Muzan"
				or shape == "Domain"
				or unitId == "Chopper"
				or unitId == "KanekiKen"
				or unitId == "MajinBuu"
			then
				targetKey = "owner"
			else
				targetKey = "e1"
			end

			local allyHPBefore = ally.HP
			local ownerHPBefore = owner.HP
			local e1HPBefore = e1.HP
			local e2HPBefore = e2.HP

			local castId = Combat.BeginCast(s, "owner", targetKey, def.Skill, s.Now)
			check(castId ~= nil, `{unitId} cast began`)

			-- Step through all impacts plus 12 seconds of simulation.
			local endTime = s.Now + 12
			local guard = 0
			local hasted = false
			while s.Now < endTime and guard < 2000 do
				guard += 1
				Combat.Step(s, s.Now + 0.05)
				hasted = hasted or Status.Get(s.Status, "ally", "Haste") ~= nil
			end

			check(pulses == #def.Skill.HitTimings, `{unitId} delivered all hits`)
			-- Health bounds.
			check(owner.HP >= 0 and owner.HP <= owner.MaxHP, `{unitId} owner HP bounds`)
			check(ally.HP >= 0 and ally.HP <= ally.MaxHP, `{unitId} ally HP bounds`)
			check(e1.HP >= 0 and e1.HP <= e1.MaxHP, `{unitId} e1 HP bounds`)
			check(e2.HP >= 0 and e2.HP <= e2.MaxHP, `{unitId} e2 HP bounds`)

			-- No unexpected damage to allies from owner's own skill.
			check(ally.HP >= allyHPBefore, `{unitId} ally not damaged by owner skill`)
			check(owner.HP >= ownerHPBefore, `{unitId} owner not damaged by own skill`)

			-- At least one enemy took damage OR the unit is a documented support (ally healed/shielded).
			if unitId == "Garou" then
				check(e1.HP < e1HPBefore and e2.HP == e2HPBefore, "Counter only hits forward")
			end
			local enemyDamaged = (e1.HP < e1HPBefore) or (e2.HP < e2HPBefore)
			local allySupported = hasted or (ally.HP > allyHPBefore) or (ally.ShieldHP > 0)
			local ownerSupported = (owner.HP > ownerHPBefore) or (owner.ShieldHP > 0)
			check(enemyDamaged or allySupported or ownerSupported, `{unitId} produced hit or documented support`)

			Combat.Clear(s)
		end
	end

	return checks
end

return { Run = Run }
