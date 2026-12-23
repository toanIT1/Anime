--!strict
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local Combat = require(script.Parent.Parent.Combat.CombatResolver)
local Status = require(script.Parent.Parent.Combat.StatusEffectSystem)
local Synergy = require(script.Parent.Parent.Combat.SynergyResolver)

local function actor(
	key: string,
	side: "Unit" | "Enemy",
	series: Types.AnimeSeries?,
	role: Types.Role?,
	x: number
): Combat.Actor
	return {
		Key = key,
		Side = side,
		UnitId = if side == "Unit" then key else nil,
		Series = series,
		Role = role,
		IsBoss = false,
		IsDummy = false,
		HP = 1000,
		MaxHP = 1000,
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

local function newState(actors: { [string]: Combat.Actor }): Combat.State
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
	}
	return Combat.New(1, 0, actors, adapter)
end

local function team(units: { Combat.Actor }, enemies: { Combat.Actor }): { [string]: Combat.Actor }
	local map: { [string]: Combat.Actor } = {}
	for _, a in units do
		map[a.Key] = a
	end
	for _, a in enemies do
		map[a.Key] = a
	end
	return map
end

local function install(s: Combat.State, members: { Synergy.Member })
	Synergy.Install(s, Synergy.Resolve(members))
end

local function hit(s: Combat.State, source: string, target: string, amount: number): Combat.DamageResult
	return Combat.ApplyDamage(s, Combat.Request(source, target, "Basic", amount, "t"))
end

local function Run(): number
	local checks = 0
	local function check(cond: boolean, label: string)
		checks += 1
		if not cond then
			error("Phase2Synergies failed: " .. label, 2)
		end
	end

	-- DragonBall tier 4: one-time charge + haste, opening shield on skill cast.
	do
		local u1 = actor("u1", "Unit", "DragonBall", "Vanguard", 13)
		local u2 = actor("u2", "Unit", "DragonBall", "Bruiser", 6.5)
		local u3 = actor("u3", "Unit", "DragonBall", "Assassin", 19.5)
		local u4 = actor("u4", "Unit", "DragonBall", "Vanguard", 13)
		local e = actor("e1", "Enemy", "OnePiece", nil, 30)
		local s = newState(team({ u1, u2, u3, u4 }, { e }))
		install(s, {
			{ UnitId = "u1", Series = "DragonBall", Role = "Vanguard" },
			{ UnitId = "u2", Series = "DragonBall", Role = "Bruiser" },
			{ UnitId = "u3", Series = "DragonBall", Role = "Assassin" },
			{ UnitId = "u4", Series = "DragonBall", Role = "Vanguard" },
		})
		Combat.Open(s)
		check(u1.Charge == 2, "DB4 charge +2")
		check(Status.Get(s.Status, "u1", "Haste") ~= nil, "DB4 haste applied")
		check(Status.Value(s.Status, "u1", "Haste") == 0.16, "DB4 haste magnitude")
		-- Vanguard cover: u2 at x=6.5 gets DamageReduction once.
		check(Status.Get(s.Status, "u2", "DamageReduction") ~= nil, "Vanguard cover applied")
		check(Status.Get(s.Status, "u3", "DamageReduction") == nil, "no cover off-position")
		-- Re-open must not duplicate cover (once guard).
		Combat.Open(s)
		check(u1.Charge == 2, "DB4 charge not re-applied")
		-- Skill cast grants team shield (tier 4).
		local spec: Types.SkillSpec = {
			Id = "sk",
			Name = "sk",
			Description = "",
			Shape = "Single",
			Duration = 0.1,
			HitTimings = { 0.05 },
			Hits = { { Multiplier = 1 } },
		}
		u1.Charge = u1.Threshold
		local castId = Combat.BeginCast(s, "u1", "e1", spec, s.Now)
		check(castId ~= nil, "cast began")
		check(Status.Get(s.Status, "u2", "Shield") ~= nil, "DB4 skill shield on ally")
		Combat.Clear(s)
	end

	-- OnePiece tier 4: opening shield + control resist; OnKill team heal.
	do
		local u1 = actor("u1", "Unit", "OnePiece", "Support", 0)
		local u2 = actor("u2", "Unit", "OnePiece", "Controller", 6.5)
		local u3 = actor("u3", "Unit", "OnePiece", "Vanguard", 13)
		local u4 = actor("u4", "Unit", "OnePiece", "Bruiser", 19.5)
		local e = actor("e1", "Enemy", "Multiverse", nil, 30)
		local s = newState(team({ u1, u2, u3, u4 }, { e }))
		install(s, {
			{ UnitId = "u1", Series = "OnePiece", Role = "Support" },
			{ UnitId = "u2", Series = "OnePiece", Role = "Controller" },
			{ UnitId = "u3", Series = "OnePiece", Role = "Vanguard" },
			{ UnitId = "u4", Series = "OnePiece", Role = "Bruiser" },
		})
		Combat.Open(s)
		check(Status.Get(s.Status, "u1", "Shield") ~= nil, "OP4 opening shield")
		check(u1.ControlResist == 0.25, "OP4 control resist")
		-- Kill triggers team heal (once).
		u1.HP = 500
		u2.HP = 500
		u4.HP = 1
		hit(s, "e1", "u4", 200)
		check(u1.HP > 500, "OP4 kill heal u1")
		check(u2.HP > 500, "OP4 kill heal u2")
		Combat.Clear(s)
	end

	-- Multiverse tier 4: crit bonus + OnKill self heal/charge.
	do
		local u1 = actor("u1", "Unit", "Multiverse", "Assassin", 0)
		local u2 = actor("u2", "Unit", "Multiverse", "Marksman", 6.5)
		local u3 = actor("u3", "Unit", "Multiverse", "Controller", 13)
		local u4 = actor("u4", "Unit", "Multiverse", "Support", 19.5)
		local e = actor("e1", "Enemy", "DragonBall", nil, 30)
		local s = newState(team({ u1, u2, u3, u4 }, { e }))
		install(s, {
			{ UnitId = "u1", Series = "Multiverse", Role = "Assassin" },
			{ UnitId = "u2", Series = "Multiverse", Role = "Marksman" },
			{ UnitId = "u3", Series = "Multiverse", Role = "Controller" },
			{ UnitId = "u4", Series = "Multiverse", Role = "Support" },
		})
		Combat.Open(s)
		check(u1.CritBonus == 0.10, "MV4 crit bonus")
		u1.HP = 500
		e.HP = 1
		hit(s, "u1", "e1", 100)
		check(u1.HP > 500, "MV4 kill self heal")
		check(u1.Charge == 1, "MV4 kill charge")
		Combat.Clear(s)
	end

	-- JujutsuKaisen tier 4: bonus vs debuffed + first skill mark/armor shred.
	do
		local u1 = actor("u1", "Unit", "JujutsuKaisen", "Controller", 0)
		local u2 = actor("u2", "Unit", "JujutsuKaisen", "Assassin", 6.5)
		local u3 = actor("u3", "Unit", "JujutsuKaisen", "Marksman", 13)
		local u4 = actor("u4", "Unit", "JujutsuKaisen", "Support", 19.5)
		local e = actor("e1", "Enemy", "OnePiece", nil, 30)
		local s = newState(team({ u1, u2, u3, u4 }, { e }))
		install(s, {
			{ UnitId = "u1", Series = "JujutsuKaisen", Role = "Controller" },
			{ UnitId = "u2", Series = "JujutsuKaisen", Role = "Assassin" },
			{ UnitId = "u3", Series = "JujutsuKaisen", Role = "Marksman" },
			{ UnitId = "u4", Series = "JujutsuKaisen", Role = "Support" },
		})
		Combat.Open(s)
		Status.Apply(s.Status, {
			Id = "Slow",
			Key = "Slow",
			Source = "u1",
			Target = "e1",
			Stacks = 1,
			Magnitude = 0.2,
			StartsAt = s.Now,
			EndsAt = s.Now + 5,
			SnapshotATK = 0,
		}, s.Now)
		local res = hit(s, "u1", "e1", 100)
		check(res.HPRemoved > 100, "JJK4 bonus vs debuffed")
		Combat.Clear(s)
	end

	-- Bruiser survive + Support cleanse + Assassin/Marksman role synergies.
	do
		local u1 = actor("u1", "Unit", "DragonBall", "Bruiser", 0)
		local u2 = actor("u2", "Unit", "OnePiece", "Bruiser", 6.5)
		local u3 = actor("u3", "Unit", "Multiverse", "Support", 13)
		local u4 = actor("u4", "Unit", "JujutsuKaisen", "Support", 19.5)
		local e = actor("e1", "Enemy", "OnePiece", nil, 30)
		local s = newState(team({ u1, u2, u3, u4 }, { e }))
		install(s, {
			{ UnitId = "u1", Series = "DragonBall", Role = "Bruiser" },
			{ UnitId = "u2", Series = "OnePiece", Role = "Bruiser" },
			{ UnitId = "u3", Series = "Multiverse", Role = "Support" },
			{ UnitId = "u4", Series = "JujutsuKaisen", Role = "Support" },
		})
		Combat.Open(s)
		u1.HP = 600
		hit(s, "e1", "u1", 200)
		check(Status.Get(s.Status, "u1", "Shield") ~= nil, "Bruiser survive shield")
		check(Status.Get(s.Status, "u1", "Unstoppable") ~= nil, "Bruiser unstoppable")
		Status.Apply(s.Status, {
			Id = "Slow",
			Key = "Slow",
			Source = "e1",
			Target = "u3",
			Stacks = 1,
			Magnitude = 0.2,
			StartsAt = s.Now,
			EndsAt = s.Now + 5,
			SnapshotATK = 0,
		}, s.Now)
		u3.HP = 500
		hit(s, "e1", "u3", 101)
		check(u3.HP == 499, "Support heals 10 percent below 40 percent")
		check(Status.Get(s.Status, "u3", "Slow") == nil, "Support cleanse")
		Combat.Clear(s)
	end

	-- Controller role: hard control expiry applies SlowAfter.
	do
		local u1 = actor("u1", "Unit", "DragonBall", "Controller", 0)
		local u2 = actor("u2", "Unit", "OnePiece", "Controller", 6.5)
		local e = actor("e1", "Enemy", "Multiverse", nil, 30)
		local s = newState(team({ u1, u2 }, { e }))
		install(s, {
			{ UnitId = "u1", Series = "DragonBall", Role = "Controller" },
			{ UnitId = "u2", Series = "OnePiece", Role = "Controller" },
		})
		Combat.Open(s)
		Status.Apply(s.Status, {
			Id = "Stun",
			Key = "Stun",
			Source = "u1",
			Target = "e1",
			Stacks = 1,
			Magnitude = 0,
			StartsAt = s.Now,
			EndsAt = s.Now + 1,
			SnapshotATK = 0,
		}, s.Now)
		Combat.Step(s, s.Now + 1)
		check(Status.Get(s.Status, "e1", "Slow") ~= nil, "Controller slow after control")
		Combat.Clear(s)
	end

	-- Assassin + Marksman role synergies.
	do
		local a1 = actor("a1", "Unit", "DragonBall", "Assassin", 0)
		local a2 = actor("a2", "Unit", "OnePiece", "Assassin", 6.5)
		local m1 = actor("m1", "Unit", "Multiverse", "Marksman", 13)
		local m2 = actor("m2", "Unit", "JujutsuKaisen", "Marksman", 19.5)
		local e = actor("e1", "Enemy", "OnePiece", nil, 30)
		local s = newState(team({ a1, a2, m1, m2 }, { e }))
		install(s, {
			{ UnitId = "a1", Series = "DragonBall", Role = "Assassin" },
			{ UnitId = "a2", Series = "OnePiece", Role = "Assassin" },
			{ UnitId = "m1", Series = "Multiverse", Role = "Marksman" },
			{ UnitId = "m2", Series = "JujutsuKaisen", Role = "Marksman" },
		})
		Combat.Open(s)
		hit(s, "a1", "e1", 100)
		check(Status.Get(s.Status, "e1", "Mark") ~= nil, "Assassin first mark")
		local res = hit(s, "a2", "e1", 100)
		check(res.HPRemoved == 173, "Assassin second bonus")
		hit(s, "m1", "e1", 100)
		hit(s, "m2", "e1", 100)
		check(Status.Get(s.Status, "e1", "ArmorShred") ~= nil, "Marksman shred")
		Combat.Clear(s)
	end

	return checks
end

return { Run = Run }
