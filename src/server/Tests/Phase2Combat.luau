--!strict

local Resolver = require(script.Parent.Parent.Combat.SynergyResolver)
local Combat = require(script.Parent.Parent.Combat.CombatResolver)
local Passive = require(script.Parent.Parent.Combat.PassiveEngine)
local Status = require(script.Parent.Parent.Combat.StatusEffectSystem)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local Tests = {}

local function fixture(id: number): (Combat.State, { number })
	local hits: { number } = {}
	local actors: { [string]: Combat.Actor } = {}
	for _, key in { "U:a", "E:b", "E:c" } do
		actors[key] = {
			Key = key,
			Side = if key == "U:a" then "Unit" else "Enemy",
			IsBoss = false,
			IsDummy = false,
			HP = 100,
			MaxHP = 100,
			ShieldHP = 0,
			Armor = 0,
			Attack = 100,
			Speed = 20,
			CritRate = 0,
			CritDamage = 2,
			Charge = 8,
			Threshold = 8,
			X = if key == "U:a" then 0 else 10,
			Z = 0,
		}
	end
	local s = Combat.New(id, 0, actors, {
		Read = function() end,
		Commit = function() end,
		Shield = function() end,
		Changed = function() end,
		Hit = function(_, _, _, i)
			table.insert(hits, i)
		end,
		Random = function()
			return 0.5
		end,
	})
	return s, hits
end

local function apply(
	s: Combat.State,
	id: Types.StatusId,
	duration: number,
	value: number,
	target: string?,
	source: string?
): boolean
	return Status.Apply(
		s.Status,
		{
			Id = id,
			Key = id,
			Source = source or "U:a",
			Target = target or "E:b",
			Stacks = 1,
			Magnitude = value,
			StartsAt = s.Now,
			EndsAt = s.Now + duration,
			SnapshotATK = 100,
		},
		s.Now
	)
end

local function combatTests(check: (boolean) -> ())
	local s, hits = fixture(1)
	local q = Combat.Request("U:a", "E:b", "Basic", 150, "hit")
	s.Actors["E:b"].HP = 80
	check(apply(s, "Shield", 3, 30))
	check(apply(s, "DamageReduction", 3, 0.2))
	local out = Combat.ApplyDamage(s, q)
	check(out.Absorbed == 30 and out.HPRemoved == 80 and out.Killed)
	check(not Combat.ApplyDamage(s, q).Applied)
	local summary = Combat.Snapshot(s, 2)
	check(summary.ByGUID.a.Kills == 1 and summary.TotalDamage == 80 and summary.TeamDPS == 40)
	check(Combat.Snapshot(s, 0).TeamDPS == 0)
	s = fixture(2)
	Passive.Register(
		s.Passive,
		"E:b",
		{ Id = "save", Name = "", Description = "", Hooks = { "OnFatalDamage" } },
		function(_, _, c)
			c.Modifiers.RescueHP = 10
		end
	)
	out = Combat.ApplyDamage(s, q)
	check(out.Rescued and not out.Killed and s.Actors["E:b"].HP == 10)
	s = fixture(3)
	check(apply(s, "Burn", 3, 0))
	Combat.Step(s, 3)
	check(s.Actors["E:b"].HP == 64 and #s.Status.Active == 0)
	check(apply(s, "Burn", 3, 0))
	Combat.Step(s, 3.99)
	check(apply(s, "Burn", 3, 0))
	Combat.Step(s, 4)
	check(s.Actors["E:b"].HP == 40)
	check(Status.Cleanse(s.Status, "E:b", 1) == 1)
	s = fixture(4)
	q.Amount = 25
	check(apply(s, "TimeStop", 2, 0))
	check(Combat.ApplyDamage(s, q).Stored == 25)
	check(s.Actors["E:b"].HP == 100)
	check(Status.Cleanse(s.Status, "E:b", 1) == 1)
	Combat.Step(s, 3)
	check(s.Actors["E:b"].HP == 75 and s.Metrics["U:a"].Damage == 25)
	check(apply(s, "Shield", 2, 35))
	check(apply(s, "Shield", 1, 15, nil, "E:c"))
	check(s.Actors["E:b"].ShieldHP == 40)
	check(Status.Absorb(s.Status, "E:b", 10) == 10 and s.Actors["E:b"].ShieldHP == 30)
	check(#s.Status.Active == 1 and s.Status.Active[1].Source == "U:a")
	check(apply(s, "Unstoppable", 1, 0))
	check(not apply(s, "Freeze", 3, 0) and not apply(s, "Slow", 3, 0))
	s, hits = fixture(5)
	local spec: Types.SkillSpec = {
		Id = "test",
		Name = "",
		Description = "",
		Shape = "Single",
		Duration = 1,
		HitTimings = { 0.2, 0.5, 0.8 },
		Hits = { { Multiplier = 1 }, { Multiplier = 1 }, { Multiplier = 1 } },
	}
	check(Combat.BeginCast(s, "U:a", nil, spec, 0) == nil and s.Actors["U:a"].Charge == 8)
	spec.HitTimings[2] = 0.2
	check(Combat.BeginCast(s, "U:a", "E:b", spec, 0) == nil and s.Actors["U:a"].Charge == 8)
	spec.HitTimings[2] = 0.5
	check(Combat.BeginCast(s, "U:a", "E:b", spec, 0) ~= nil)
	Combat.Step(s, 0.1)
	Combat.Step(s, 0.65)
	check(#hits == 2 and hits[1] == 1 and hits[2] == 2)
	check(apply(s, "Stun", 1, 0, "U:a", "E:b"))
	Combat.Step(s, 2)
	check(#hits == 2)
	s, hits = fixture(6)
	spec.Shape = "CircleAoE"
	spec.Radius = 1
	check(Combat.BeginCast(s, "U:a", "E:b", spec, 0) ~= nil)
	s.Actors["E:b"].HP = 0
	Combat.Step(s, 1)
	check(#hits == 3)
	for i = 1, 100 do
		local battle = fixture(i)
		apply(battle, "TimeStop", 2, 0)
		Combat.ApplyDamage(battle, q)
		Combat.BeginCast(battle, "U:a", "E:b", spec, 0)
		Passive.Ready(battle.Passive, "U:a", "cd", nil, 0, 5)
		Combat.Clear(battle)
		Combat.Step(battle, 3)
		check(
			not next(battle.Stored)
				and not next(battle.Casts)
				and not next(battle.Passive.Cooldowns)
				and not next(battle.Actors)
				and not next(battle.Metrics)
				and #battle.Status.Active == 0
		)
	end
end

function Tests.Run(): number
	local count = 0
	local function check(condition: boolean)
		assert(condition, "Phase2Combat assertion " .. (count + 1))
		count += 1
	end

	local team: { Resolver.Member } = {}
	check(#Resolver.Resolve(team).ActiveKeys == 0)
	for i = 1, 5 do
		local member: Resolver.Member = { UnitId = tostring(i), Series = "JujutsuKaisen", Role = "Support" }
		table.insert(team, member)
		table.insert(team, member)
		local result = Resolver.Resolve(team)
		check(result.SeriesCounts.JujutsuKaisen == i)
		check(result.RoleCounts.Support == i)
		if i == 1 then
			check(#result.ActiveKeys == 0)
		else
			check(table.concat(result.ActiveKeys, ",") == "Role:Support:2,Series:JujutsuKaisen:" .. math.min(i, 4))
		end
	end
	local legacy = Resolver.Resolve({
		{ UnitId = "a", Series = "Multiverse" },
		{ UnitId = "b", Series = "Multiverse" },
	})
	check(next(legacy.RoleCounts) == nil)
	check(legacy.ActiveKeys[1] == "Series:Multiverse:2")
	combatTests(check)
	count += require(script.Parent.Phase2Shapes).Run()
	count += require(script.Parent.Phase2Status).Run()
	count += require(script.Parent.Phase2Hooks).Run()
	count += require(script.Parent.Phase2Synergies).Run()
	return count
end

return Tests
