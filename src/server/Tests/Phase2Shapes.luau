--!strict
-- Inert server test module: exercises CombatResolver.Contains/Select/Valid against all ten skill shapes.
local Status = require(script.Parent.Parent.Combat.StatusEffectSystem)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local Combat = require(script.Parent.Parent.Combat.CombatResolver)

type Actor = Combat.Actor
type State = Combat.State
type CastState = Combat.CastState

local Test = {}

local function actor(key: string, side: "Unit" | "Enemy", x: number, z: number, hp: number, maxHP: number): Actor
	return {
		Key = key,
		Side = side,
		UnitId = nil,
		Series = nil,
		Role = nil,
		CritBonus = nil,
		ControlResist = nil,
		IsBoss = false,
		IsDummy = false,
		HP = hp,
		MaxHP = maxHP,
		ShieldHP = 0,
		Armor = 0,
		Attack = 100,
		Speed = 10,
		CritRate = 0,
		CritDamage = 1.5,
		Charge = 0,
		Threshold = 100,
		X = x,
		Z = z,
	}
end

local function adapter(): Combat.Adapter
	return {
		Read = function(_a: Actor) end,
		Charge = nil,
		Cancelled = nil,
		Commit = function(_a: Actor, _hp: number, _src: string) end,
		Shield = function(_a: Actor, _hp: number) end,
		Changed = function(_r: Status.StatusRecord, _reason: string) end,
		Hit = function(_c: CastState, _a: Actor, _h: Types.SkillHit, _i: number) end,
		Random = function(): number
			return 0.5
		end,
	}
end

local function newState(actors: { [string]: Actor }): State
	return Combat.New(1, 0, actors, adapter())
end

type Options = {
	Radius: number?,
	Length: number?,
	Width: number?,
	AngleDeg: number?,
	Duration: number?,
	HitTimings: { number }?,
	Hits: { Types.SkillHit }?,
}
local function spec(shape: Types.SkillShape, overrides: Options?): Types.SkillSpec
	local opts: Options = overrides or {}
	return {
		Id = "TestSkill",
		Name = "Test",
		Description = "",
		Shape = shape,
		Duration = opts.Duration or 1,
		HitTimings = opts.HitTimings or { 0.5 },
		Hits = opts.Hits or { { Multiplier = 1 } },
		Radius = opts.Radius,
		Length = opts.Length,
		Width = opts.Width,
		AngleDeg = opts.AngleDeg,
	}
end

local function castFor(source: Actor, target: Actor, s: Types.SkillSpec): CastState
	return {
		CastId = "1:1",
		BattleId = 1,
		Source = source.Key,
		Target = target.Key,
		SkillId = s.Id,
		StartedAt = 0,
		NextHit = 1,
		OriginX = source.X,
		OriginZ = source.Z,
		AimX = target.X,
		AimZ = target.Z,
		SnapshotATK = source.Attack,
		Spec = s,
		Sequence = 1,
	}
end

local function check(cond: boolean, label: string, count: { number })
	count[1] += 1
	if not cond then
		error("assertion failed: " .. label, 2)
	end
end

function Test.Run(): number
	local count = { 0 }
	local c = count

	-- Valid: all ten shapes
	local shapes: { Types.SkillShape } = {
		"Single",
		"Line",
		"Cone",
		"CircleAoE",
		"Global",
		"SelfBuff",
		"AllyAoE",
		"DashThrough",
		"MultiHitBarrage",
		"Domain",
	}
	for _, shape in shapes do
		local overrides: Options = {}
		if shape == "Line" or shape == "DashThrough" then
			overrides.Length = 10
			overrides.Width = 2
		elseif shape == "Cone" then
			overrides.Length = 10
			overrides.AngleDeg = 60
		elseif shape == "CircleAoE" or shape == "Domain" or shape == "AllyAoE" then
			overrides.Radius = 5
		end
		check(Combat.Valid(spec(shape, overrides)), "Valid " .. shape, c)
	end

	-- Valid rejects bad specs
	check(not Combat.Valid(spec("Single", { Duration = 0 })), "Valid rejects zero duration", c)
	check(not Combat.Valid(spec("Single", { HitTimings = {}, Hits = {} })), "Valid rejects empty hits", c)
	check(not Combat.Valid(spec("Line", { Length = 10 })), "Valid rejects Line without Width", c)
	check(not Combat.Valid(spec("Cone", { Length = 10 })), "Valid rejects Cone without Angle", c)
	check(not Combat.Valid(spec("CircleAoE")), "Valid rejects CircleAoE without Radius", c)

	-- Contains: Single
	local u = actor("U1", "Unit", 0, 0, 100, 100)
	local e1 = actor("E1", "Enemy", 5, 0, 100, 100)
	local e2 = actor("E2", "Enemy", 6, 0, 100, 100)
	local single = spec("Single")
	local cs = castFor(u, e1, single)
	check(Combat.Contains(cs, u, e1), "Single hits target", c)
	check(not Combat.Contains(cs, u, e2), "Single misses non-target", c)
	check(not Combat.Contains(cs, u, u), "Single misses self", c)

	-- Contains: MultiHitBarrage behaves like Single
	local barrage = spec("MultiHitBarrage")
	local cb = castFor(u, e1, barrage)
	check(Combat.Contains(cb, u, e1), "Barrage hits target", c)
	check(not Combat.Contains(cb, u, e2), "Barrage misses non-target", c)

	-- Contains: SelfBuff
	local selfBuff = spec("SelfBuff")
	local csb = castFor(u, u, selfBuff)
	check(Combat.Contains(csb, u, u), "SelfBuff hits self", c)
	check(not Combat.Contains(csb, u, e1), "SelfBuff misses enemy", c)

	-- Contains: Global
	local global = spec("Global")
	local cg = castFor(u, e1, global)
	check(Combat.Contains(cg, u, e1), "Global hits enemy", c)
	check(Combat.Contains(cg, u, e2), "Global hits other enemy", c)
	check(not Combat.Contains(cg, u, u), "Global misses ally", c)

	-- Contains: CircleAoE boundary
	local circle = spec("CircleAoE", { Radius = 5 })
	local eEdge = actor("E3", "Enemy", 10, 0, 100, 100)
	local eOut = actor("E4", "Enemy", 10.01, 0, 100, 100)
	local cc = castFor(u, e1, circle)
	check(Combat.Contains(cc, u, eEdge), "CircleAoE includes boundary", c)
	check(not Combat.Contains(cc, u, eOut), "CircleAoE excludes outside", c)

	-- Contains: Domain behaves like CircleAoE
	local domain = spec("Domain", { Radius = 5 })
	local cd = castFor(u, e1, domain)
	check(Combat.Contains(cd, u, eEdge), "Domain includes boundary", c)
	check(not Combat.Contains(cd, u, eOut), "Domain excludes outside", c)

	-- Contains: AllyAoE filters allies only
	local allyAoE = spec("AllyAoE", { Radius = 5 })
	local ally = actor("U2", "Unit", 3, 0, 100, 100)
	local ca = castFor(u, u, allyAoE)
	check(Combat.Contains(ca, u, ally), "AllyAoE hits ally", c)
	check(not Combat.Contains(ca, u, e1), "AllyAoE misses enemy", c)

	-- Contains: Line
	local line = spec("Line", { Length = 10, Width = 2 })
	local eLine = actor("E5", "Enemy", 5, 0, 100, 100)
	local eSide = actor("E6", "Enemy", 5, 2, 100, 100)
	local eBehind = actor("E7", "Enemy", -1, 0, 100, 100)
	local cl = castFor(u, eLine, line)
	check(Combat.Contains(cl, u, eLine), "Line hits forward", c)
	check(not Combat.Contains(cl, u, eSide), "Line misses outside width", c)
	check(not Combat.Contains(cl, u, eBehind), "Line misses behind", c)

	-- Contains: DashThrough behaves like Line
	local dash = spec("DashThrough", { Length = 10, Width = 2 })
	local cda = castFor(u, eLine, dash)
	check(Combat.Contains(cda, u, eLine), "DashThrough hits forward", c)
	check(not Combat.Contains(cda, u, eSide), "DashThrough misses outside width", c)

	-- Contains: Cone
	local cone = spec("Cone", { Length = 10, AngleDeg = 60 })
	local eCone = actor("E8", "Enemy", 5, 0, 100, 100)
	local eConeOut = actor("E9", "Enemy", 0, 5, 100, 100)
	local cco = castFor(u, eCone, cone)
	check(Combat.Contains(cco, u, eCone), "Cone hits inside angle", c)
	check(not Combat.Contains(cco, u, eConeOut), "Cone misses outside angle", c)

	-- Contains: zero distance
	local uZero = actor("UZ", "Unit", 0, 0, 100, 100)
	local eZero = actor("EZ", "Enemy", 0, 0, 100, 100)
	local lineZero = spec("Line", { Length = 10, Width = 2 })
	local cz = castFor(uZero, eZero, lineZero)
	check(Combat.Contains(cz, uZero, eZero), "Line zero distance hits", c)

	-- Contains: dead target excluded
	local eDead = actor("ED", "Enemy", 5, 0, 0, 100)
	check(not Combat.Contains(cl, u, eDead), "Contains excludes dead target", c)

	-- Select: nearest XZ
	local s1 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E1 = actor("E1", "Enemy", 10, 0, 100, 100),
		E2 = actor("E2", "Enemy", 3, 0, 100, 100),
	})
	local picked = Combat.Select(s1, "U1", "Nearest", nil, nil)
	check(picked ~= nil and picked.Key == "E2", "Select Nearest picks closest", c)

	-- Select: stable key tiebreak on equal distance
	local s2 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E2 = actor("E2", "Enemy", 5, 0, 100, 100),
		E1 = actor("E1", "Enemy", -5, 0, 100, 100),
	})
	local tie = Combat.Select(s2, "U1", "Nearest", nil, nil)
	check(tie ~= nil and tie.Key == "E1", "Select tiebreak by key", c)

	-- Select: LowestHP by HP fraction
	local s3 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E1 = actor("E1", "Enemy", 1, 0, 80, 100),
		E2 = actor("E2", "Enemy", 2, 0, 30, 100),
	})
	local low = Combat.Select(s3, "U1", "LowestHP", nil, nil)
	check(low ~= nil and low.Key == "E2", "Select LowestHP picks lowest fraction", c)

	-- Select: HighestHP by HP fraction
	local high = Combat.Select(s3, "U1", "HighestHP", nil, nil)
	check(high ~= nil and high.Key == "E1", "Select HighestHP picks highest fraction", c)

	-- Select: Backline picks deepest enemy X for Unit side
	local s4 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E1 = actor("E1", "Enemy", 5, 0, 100, 100),
		E2 = actor("E2", "Enemy", 15, 0, 100, 100),
	})
	local back = Combat.Select(s4, "U1", "Backline", nil, nil)
	check(back ~= nil and back.Key == "E2", "Select Backline picks deepest enemy X", c)

	-- Select: LowestHPAlly filters allies
	local s5 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		U2 = actor("U2", "Unit", 1, 0, 40, 100),
		E1 = actor("E1", "Enemy", 2, 0, 10, 100),
	})
	local allyPick = Combat.Select(s5, "U1", "LowestHPAlly", nil, nil)
	check(allyPick ~= nil and allyPick.Key == "U2", "Select LowestHPAlly picks ally", c)

	-- Select: focus link overrides nearest
	local s6 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E1 = actor("E1", "Enemy", 1, 0, 100, 100),
		E2 = actor("E2", "Enemy", 20, 0, 100, 100),
	})
	local focusPick = Combat.Select(s6, "U1", "Nearest", "E2", nil)
	check(focusPick ~= nil and focusPick.Key == "E2", "Select focus link overrides nearest", c)

	-- Select: taunt invalid source removal
	local s7 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E1 = actor("E1", "Enemy", 1, 0, 100, 100),
		E2 = actor("E2", "Enemy", 5, 0, 100, 100),
	})
	local tauntOk = Status.Apply(s7.Status, {
		Id = "Taunt",
		Key = "Taunt",
		Source = "E2",
		Target = "U1",
		Stacks = 1,
		Magnitude = 0,
		StartsAt = 0,
		EndsAt = 10,
		SnapshotATK = 0,
	}, 0)
	check(tauntOk, "Taunt applied", c)
	local tauntPick = Combat.Select(s7, "U1", "Nearest", nil, nil)
	check(tauntPick ~= nil and tauntPick.Key == "E2", "Select honors taunt source", c)
	-- Kill taunt source, taunt should be removed and nearest chosen
	s7.Actors["E2"].HP = 0
	local afterTaunt = Combat.Select(s7, "U1", "Nearest", nil, nil)
	check(afterTaunt ~= nil and afterTaunt.Key == "E1", "Select removes invalid taunt source", c)
	check(Status.Get(s7.Status, "U1", "Taunt") == nil, "Invalid taunt removed", c)

	-- Overlapping arenas with same keys remain isolated
	local a1 = newState({
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E1 = actor("E1", "Enemy", 5, 0, 100, 100),
	})
	local a2 = Combat.New(2, 0, {
		U1 = actor("U1", "Unit", 0, 0, 100, 100),
		E1 = actor("E1", "Enemy", 50, 0, 100, 100),
	}, adapter())
	local p1 = Combat.Select(a1, "U1", "Nearest", nil, nil)
	local p2 = Combat.Select(a2, "U1", "Nearest", nil, nil)
	check(p1 ~= nil and p1.Key == "E1", "Arena 1 selects its enemy", c)
	check(p2 ~= nil and p2.Key == "E1", "Arena 2 selects its enemy", c)
	check(a1.Actors["E1"].X == 5 and a2.Actors["E1"].X == 50, "Arenas isolated by actor map", c)

	return count[1]
end

return Test
