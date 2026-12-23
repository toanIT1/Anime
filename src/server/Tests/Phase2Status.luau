--!strict
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local Status = require(script.Parent.Parent.Combat.StatusEffectSystem)

local function Run(): number
	local count = 0
	local function check(ok: boolean, label: string)
		count += 1
		assert(ok, "Phase2Status: " .. label)
	end
	local state = Status.New(function(key: string): Status.Subject?
		return { MaxHP = 100, IsEnemy = key ~= "U:a", IsBoss = key == "E:boss" }
	end, function() end)
	local function apply(
		target: string,
		id: Types.StatusId,
		amount: number,
		seconds: number,
		source: string?,
		at: number?,
		key: string?
	): boolean
		local now = at or 0
		return Status.Apply(
			state,
			{
				Id = id,
				Source = source or "caster",
				Key = key or id,
				Target = target,
				Magnitude = amount,
				Stacks = 1,
				SnapshotATK = 100,
				StartsAt = now,
				EndsAt = now + seconds,
			},
			now
		)
	end
	local ids: { Types.StatusId } = {
		"Stun",
		"Freeze",
		"TimeStop",
		"Burn",
		"Bleed",
		"BloodPoison",
		"Slow",
		"ArmorShred",
		"Blind",
		"Mark",
		"AntiHeal",
		"Shield",
		"Taunt",
		"DamageReduction",
		"Haste",
		"Invulnerable",
		"Unstoppable",
	}
	for _, target in { "U:a", "E:b" } do
		for _, id in ids do
			check(apply(target, id, 1, 1), id)
			check(Status.Get(state, target, id) ~= nil, "get " .. id)
			Status.Clear(state)
		end
		local dots: { Types.StatusId } = { "Burn", "Bleed", "BloodPoison" }
		for i, id in dots do
			for n = 1, 6 do
				apply(target, id, 0, 3, nil, n / 10)
			end
			apply(target, id, 0, 3, "other")
			local first = state.Active[1]
			check(
				first.Stacks == ({ 3, 4, 2 })[i] and first.NextTick == 1.1 and #state.Active == 2,
				"DoT refresh " .. id
			)
			local damage = 0
			Status.Step(state, 4, function(_, amount)
				damage += amount
			end)
			check(math.abs(damage - ({ 144, 135, 72 })[i]) < 0.001, "DoT damage " .. id)
		end
		for _, source in { "one", "two" } do
			apply(target, "ArmorShred", 0.3, 3, source)
			apply(target, "Haste", 0.4, 3, source)
			apply(target, "DamageReduction", 0.4, 3, source)
		end
		check(Status.Value(state, target, "ArmorShred") == 0.45, "shred cap")
		check(Status.Value(state, target, "DamageReduction") == 0.65, "reduction cap")
		check(Status.Value(state, target, "Haste") == 0.6, "haste cap")
		apply(target, "AntiHeal", 0.7, 3)
		apply(target, "BloodPoison", 0, 3)
		apply(target, "BloodPoison", 0, 3)
		check(Status.Value(state, target, "AntiHeal") == 0.8, "antiheal cap")
		check(not apply(target, "AntiHeal", 0.1, 6), "strongest wins")
		apply(target, "Mark", 0, 3)
		for _ = 1, 6 do
			apply(target, "Mark", 0, 3, nil, nil, "Cleave")
		end
		check(
			Status.Value(state, target, "Mark") == 0.08 and state.Active[#state.Active].Stacks == 4,
			"Cleave separate"
		)
		apply(target, "Shield", 30, 4)
		apply(target, "Shield", 20, 1, "other")
		check(Status.Value(state, target, "Shield") == 40, "shield cap")
		check(Status.Absorb(state, target, 15) == 15 and Status.Value(state, target, "Shield") == 25, "shield spend")
		Status.Step(state, 1, function() end)
		check(Status.Value(state, target, "Shield") == 25, "earliest shield first")
		Status.Clear(state)
		apply(target, "Unstoppable", 0, 3)
		check(
			not apply(target, "Freeze", 0, 3) and not apply(target, "Taunt", 0, 3) and not apply(target, "Slow", 0, 3),
			"unstoppable"
		)
		Status.Clear(state)
	end
	apply("E:b", "Stun", 0, 2)
	apply("E:b", "Freeze", 0, 2, nil, 1.5)
	check(state.Active[2].EndsAt == 2.5, "normal chain")
	Status.Step(state, 2.5, function() end)
	check(not apply("E:b", "Stun", 0, 2, nil, 3) and apply("E:b", "Stun", 0, 2, nil, 3.5), "normal immunity")
	apply("E:boss", "TimeStop", 0, 4)
	check(state.Active[#state.Active].EndsAt == 0.6, "boss cap")
	Status.Step(state, 1, function() end)
	check(not apply("E:boss", "Freeze", 0, 2, nil, 4.5) and apply("E:boss", "Freeze", 0, 2, nil, 4.6), "boss immunity")
	check(state.Active[#state.Active].EndsAt == 5.1, "boss quarter")
	Status.Clear(state)
	apply("U:a", "Blind", 0, 2)
	apply("U:a", "Stun", 0, 2)
	apply("U:a", "TimeStop", 0, 2)
	check(
		Status.Cleanse(state, "U:a", 2) == 2 and #state.Active == 1 and state.Active[1].Id == "Blind",
		"cleanse priority"
	)
	Status.Clear(state)
	check(#state.Active == 0 and next(state.Chains) == nil, "clear")
	return count
end
return { Run = Run }
