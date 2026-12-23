--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.GameConfig)
local Roster = require(Shared.TacticalRoster)
local Stats = require(Shared.StatCalculator)
local Combat = require(script.Parent.Parent.Combat.CombatResolver)
local Types = require(Shared.Types)

-- Independent HP, ATK, speed and impact counts from the playbook.
local expected: { [string]: { number } } = {
	Bulma = { 621, 73, 20, 2 },
	Chopper = { 648, 75, 19, 2 },
	MrSatan = { 783, 63, 18, 2 },
	Sakura = { 860, 96, 20, 2 },
	Neji = { 1006, 69, 23, 4 },
	Gon = { 831, 100, 19, 1 },
	Sanji = { 739, 118, 26, 2 },
	ZeroTwo = { 826, 132, 23, 2 },
	Genos = { 855, 145, 21, 4 },
	Choso = { 1001, 141, 20, 2 },
	Luffy = { 1917, 141, 20, 5 },
	Zoro = { 1107, 165, 24, 3 },
	Ichigo = { 1485, 153, 23, 2 },
	Killua = { 1013, 152, 28, 5 },
	KanekiKen = { 1512, 156, 22, 3 },
	Dio = { 1909, 229, 22, 5 },
	Vegeta = { 1579, 247, 22, 5 },
	Akainu = { 2001, 265, 19, 3 },
	Garou = { 2203, 183, 24, 2 },
	MajinBuu = { 2717, 208, 18, 3 },
	Gojo = { 2376, 297, 22, 3 },
	Goku = { 2756, 237, 24, 6 },
	Aizen = { 2328, 287, 23, 3 },
	Muzan = { 1925, 279, 25, 6 },
	Sukuna = { 2317, 329, 26, 7 },
	Saitama = { 3623, 346, 20, 2 },
}
local ranged =
	{ Bulma = true, ZeroTwo = true, Genos = true, Choso = true, Vegeta = true, Akainu = true, Gojo = true, Aizen = true }
local function Run(): number
	local count = require(script.Parent.Phase3Curves).Run()
	local function check(ok: boolean, msg: string)
		assert(ok, "Phase3Roster: " .. msg)
		count += 1
	end
	local n = 0
	local unique: { [string]: boolean } = {}
	for id, r in Roster do
		n += 1
		local row = expected[id]
		local d = Config.Units[id]
		check(row ~= nil and d.Id == id and Config.UnitCatalogAppearances.ByKey[id].UnitId == id, id)
		check(d.BaseHP == row[1] and d.BaseDamage == row[2] and d.BaseSpeed == row[3], id .. " stats")
		check(
			d.Series == r.Series and d.Rarity == r.Rarity and d.Role == r.Role and d.TargetPriority == r.TargetPriority,
			id .. " identity"
		)
		check(d.AttackRangeType == r.AttackRangeType and d.AttackRangeStuds == r.AttackRangeStuds, id .. " range")
		local skill, passive = r.Skill, r.Passive
		check(d.Skill == skill and d.Passive == passive and Combat.Valid(skill), id .. " bindings")
		check(
			skill.Id == "Skill_" .. id
				and passive.Id == "Passive_" .. id
				and not unique[skill.Id]
				and not unique[passive.Id],
			id .. " unique"
		)
		unique[skill.Id] = true
		unique[passive.Id] = true
		check(
			#skill.Hits == row[4] and #passive.Hooks > 0 and Config.GetUnitSkillDuration(id) == skill.Duration,
			id .. " timings"
		)
		for i, h in skill.Hits do
			check(h.EffectId == id .. "_" .. i, id .. " effect " .. i)
		end
		local dps = d.BaseDamage * (1 + d.CritRate * (d.CritDamage - 1)) / math.clamp(20 / d.BaseSpeed, 0.55, 1.15)
		local budget = 0.4 * d.BaseHP / 540 + 0.6 * dps / 84.8
		check(math.abs(budget / r.Budget - 1) <= 0.005, id .. " budget")
		check((Config.RANGED_STANDOFF_UNITS[id] == true) == (ranged[id] == true), id .. " standoff")
	end
	check(n == 26, "roster count")
	for id in Config.RANGED_STANDOFF_UNITS do
		check(ranged[id] == true, id .. " unexpected standoff")
	end
	local rates: { [Types.RankTier]: number } = { D = 0.045, C = 0.06, B = 0.075, A = 0.09, S = 0.105 }
	for rank, rate in rates do
		for _, level in { 1, 15, 30, 45, 60, 75 } do
			check(math.abs(Stats.GetLevelMultiplier(level, rank) - 1 - (level - 1) * rate) < 1e-6, "growth " .. rank)
		end
	end
	for k = 0, 7 do
		check(math.abs(Stats.GetEnhancedGearStat(100, k) - (100 + 10 * k + 1 * k * k)) < 1e-6, "enhance " .. k)
	end
	local UnitPassives = require(script.Parent.Parent.Combat.UnitPassives)
	local PassiveEngine = require(script.Parent.Parent.Combat.PassiveEngine)
	-- Verify all 26 passives register cleanly on a fixture state
	local fakeActors: { [string]: Combat.Actor } = {}
	for id in Roster do
		fakeActors["U:" .. id] = {
			Key = "U:" .. id,
			Side = "Unit",
			UnitId = id,
			Series = Roster[id].Series,
			Role = Roster[id].Role,
			IsBoss = false,
			IsDummy = false,
			HP = Roster[id].BaseHP,
			MaxHP = Roster[id].BaseHP,
			ShieldHP = 0,
			Armor = 0,
			Attack = Roster[id].BaseDamage,
			Speed = Roster[id].BaseSpeed,
			CritRate = Roster[id].CritRate,
			CritDamage = Roster[id].CritDamage,
			Charge = 0,
			Threshold = 8,
			X = 0,
			Z = 0,
		}
	end
	local st = Combat.New(9001, 0, fakeActors, {
		Read = function() end,
		Commit = function(a, hp) a.HP = hp end,
		Shield = function(a, v) a.ShieldHP = v end,
		Changed = function() end,
		Hit = function() end,
		Random = function() return 0.5 end,
	})
	for id, r in Roster do
		UnitPassives.Install(st, fakeActors["U:" .. id], r.Passive)
	end
	local totalHandlers = 0
	for _, list in st.Passive.Hooks do
		totalHandlers += #list
	end
	check(totalHandlers >= 26, "all 26 passive handlers registered")
	check(UnitPassives.GetOwnedBulmaBonus({ "Luffy", "Bulma", "Bulma" }) == 0.12, "bulma once bonus")
	check(UnitPassives.GetOwnedBulmaBonus({ "Luffy", "Gon" }) == 0, "no bulma bonus")
	UnitPassives.ClearBattle(9001)
	Combat.Clear(st)
	local _ = PassiveEngine
	for i, mat in { "SaiyanCore", "HakiCrystal", "CursedFinger" } do
		local _, material, amount = Config.SoulTower.GetUpgradeCost(i * 15)
		check(material == mat and amount == i + 1, "material " .. mat)
	end
	return count
end
return { Run = Run }
