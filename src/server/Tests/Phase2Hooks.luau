--!strict
local Passive = require(script.Parent.Parent.Combat.PassiveEngine)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

type Hook = Types.PassiveHook
type State = Passive.State
type Context = Passive.Context
type Modifiers = Passive.Modifiers

local ALL_HOOKS: { Hook } = {
	"OnBattleStart",
	"OnBasicAttack",
	"OnHitLanded",
	"OnCrit",
	"OnDamageTaken",
	"OnSkillCast",
	"OnKill",
	"OnFatalDamage",
	"OnPeriodicTick",
	"OnAllyLowHP",
	"OnEnemyStatusApplied",
}

local function makeModifiers(): Modifiers
	return { Multiplier = 1, Flat = 0, RescueHP = 0, Accuracy = 1, CritBonus = 0 }
end

local function makeContext(
	battleId: number,
	hook: Hook,
	source: string,
	target: string,
	rootId: string,
	depth: number?
): Context
	return {
		BattleId = battleId,
		Source = source,
		Target = target,
		RootId = rootId,
		Depth = depth or 0,
		Kind = "Test",
		Stage = "Before",
		Time = 0,
		Result = nil,
		Modifiers = makeModifiers(),
		HealthBefore = 100,
		HealthAfter = 100,
		StatusId = nil,
	}
end

local function makeSpec(id: string, hooks: { Hook }): Types.PassiveSpec
	return { Id = id, Name = id, Description = id, Hooks = hooks }
end

local function Run(): number
	local checks = 0
	local function check(cond: boolean, label: string)
		checks += 1
		if not cond then
			error("Phase2Hooks failed: " .. label, 2)
		end
	end

	-- New initializes empty state
	local s: State = Passive.New(42)
	check(s.BattleId == 42, "New sets BattleId")
	check(next(s.Hooks) == nil, "New has empty Hooks")
	check(next(s.Cooldowns) == nil, "New has empty Cooldowns")
	check(next(s.Counters) == nil, "New has empty Counters")
	check(next(s.Running) == nil, "New has empty Running")
	check(s.GuardTrips == 0, "New GuardTrips zero")

	-- Register + Dispatch across all eleven hooks, deterministic order
	local order: { string } = {}
	for _, hook in ALL_HOOKS do
		Passive.Register(s, "OwnerB", makeSpec("P1", { hook }), function(owner, h, ctx)
			table.insert(order, owner .. ":" .. h .. ":" .. ctx.Target)
		end)
		Passive.Register(s, "OwnerA", makeSpec("P2", { hook }), function(owner, h, ctx)
			table.insert(order, owner .. ":" .. h .. ":" .. ctx.Target)
		end)
	end
	for _, hook in ALL_HOOKS do
		table.clear(order)
		Passive.Dispatch(s, hook, makeContext(42, hook, "Src", "Tgt", "Root1"))
		check(#order == 2, "Dispatch fires both handlers for " .. hook)
		check(order[1] == "OwnerA:" .. hook .. ":Tgt", "Deterministic order first for " .. hook)
		check(order[2] == "OwnerB:" .. hook .. ":Tgt", "Deterministic order second for " .. hook)
	end

	-- Duplicate registration rejected (same owner + id)
	local dupCount = 0
	Passive.Register(s, "OwnerA", makeSpec("P2", { "OnKill" }), function()
		dupCount += 1
	end)
	Passive.Dispatch(s, "OnKill", makeContext(42, "OnKill", "Src", "Tgt", "RootDup"))
	check(dupCount == 0, "Duplicate registration rejected")

	-- Same-root handler reentry prevention
	local reentryFired = 0
	local s2: State = Passive.New(7)
	Passive.Register(s2, "OwnerR", makeSpec("Reenter", { "OnHitLanded" }), function(owner, hook, ctx)
		reentryFired += 1
		Passive.Dispatch(s2, hook, makeContext(7, hook, "Src", "Tgt", ctx.RootId))
	end)
	Passive.Dispatch(s2, "OnHitLanded", makeContext(7, "OnHitLanded", "Src", "Tgt", "RootR"))
	check(reentryFired == 1, "Same-root reentry prevented")
	check(s2.GuardTrips >= 1, "Reentry trips guard")

	-- Independent targets: cooldown/counter keyed by target
	local s3: State = Passive.New(9)
	check(Passive.Ready(s3, "OwnerC", "CD", "TargetA", 100, 10) == true, "Ready first target")
	check(Passive.Ready(s3, "OwnerC", "CD", "TargetA", 105, 10) == false, "Cooldown blocks same target")
	check(Passive.Ready(s3, "OwnerC", "CD", "TargetB", 105, 10) == true, "Independent target ready")
	check(Passive.Ready(s3, "OwnerC", "CD", "TargetA", 110, 10) == true, "Cooldown expires")
	check(Passive.Count(s3, "OwnerC", "CT", "TargetA", 1) == 1, "Counter target A")
	check(Passive.Count(s3, "OwnerC", "CT", "TargetB", 5) == 5, "Counter target B independent")
	check(Passive.Count(s3, "OwnerC", "CT", "TargetA", 2) == 3, "Counter target A accumulates")

	-- Depth guard: depth > 3 trips guard and does not dispatch
	local depthFired = 0
	local s4: State = Passive.New(11)
	Passive.Register(s4, "OwnerD", makeSpec("Depth", { "OnCrit" }), function()
		depthFired += 1
	end)
	Passive.Dispatch(s4, "OnCrit", makeContext(11, "OnCrit", "Src", "Tgt", "RootD", 4))
	check(depthFired == 0, "Depth guard blocks dispatch")
	check(s4.GuardTrips == 1, "Depth guard trips counter")
	Passive.Dispatch(s4, "OnCrit", makeContext(11, "OnCrit", "Src", "Tgt", "RootD", 3))
	check(depthFired == 1, "Depth 3 allowed")

	-- BattleId mismatch ignored
	local mismatchFired = 0
	local s5: State = Passive.New(20)
	Passive.Register(s5, "OwnerE", makeSpec("Mismatch", { "OnKill" }), function()
		mismatchFired += 1
	end)
	Passive.Dispatch(s5, "OnKill", makeContext(99, "OnKill", "Src", "Tgt", "RootM"))
	check(mismatchFired == 0, "BattleId mismatch ignored")

	-- Clear resets state
	Passive.Clear(s5)
	check(s5.BattleId == -1, "Clear resets BattleId")
	check(next(s5.Hooks) == nil, "Clear empties Hooks")
	check(next(s5.Cooldowns) == nil, "Clear empties Cooldowns")
	check(next(s5.Counters) == nil, "Clear empties Counters")
	check(next(s5.Running) == nil, "Clear empties Running")

	return checks
end

return { Run = Run }
