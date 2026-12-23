--!strict
-- Isolated server test suite for Phase 5 (5 archetypes, 4 bosses, 12 boss skills, telegraphs).

local Combat = require(script.Parent.Parent.Combat.CombatResolver)
local BossPatterns = require(script.Parent.Parent.Combat.BossPatterns)

local function Run(): number
	local count = 0
	local function check(ok: boolean, msg: string)
		assert(ok, "Phase5Tower: " .. msg)
		count += 1
	end

	-- 1. All 5 archetypes and floor gates (1 / 4 / 8 / 16 / 31)
	local gates: { [BossPatterns.EnemyArchetype]: number } = {
		Bruiser = 1,
		ShieldTank = 4,
		RangedArcher = 8,
		DarkMage = 16,
		ShadowAssassin = 31,
	}
	for id, gate in gates do
		local cfg = BossPatterns.GetArchetypeConfig(id)
		check(cfg.Id == id and cfg.UnlockFloor == gate, "archetype gate " .. id)
	end

	-- 2. Composition rules: always first Bruiser, respects unlock floors and caps
	local rIdx = 0
	local detRng = function(): number
		rIdx += 1
		return ((rIdx * 37) % 100) / 100
	end
	local f1 = BossPatterns.BuildFloorArchetypes(1, 3, detRng)
	check(#f1 == 3 and f1[1] == "Bruiser" and f1[2] == "Bruiser" and f1[3] == "Bruiser", "F1 only Bruiser")
	local f60 = BossPatterns.BuildFloorArchetypes(60, 5, detRng)
	check(#f60 == 5 and f60[1] == "Bruiser", "F60 starts Bruiser")

	-- 3. All 4 bosses x 3 skills = 12 skill definitions
	local totalSkills = 0
	for _, floor in { 15, 30, 45, 60 } do
		local defs = BossPatterns.BossSkills[floor]
		check(defs ~= nil and #defs == 3, "Boss F" .. floor .. " has 3 skills")
		totalSkills += #defs
	end
	check(totalSkills == 12, "12 total boss skills")

	-- 4. Phase-2 50% crossing, single active telegraph, dead source cancel, Final Orbit rotation
	local boss: Combat.Actor = {
		Key = "E:b60", Side = "Enemy", UnitId = "Boss_StarEater", IsBoss = true, IsDummy = false,
		HP = 1000, MaxHP = 1000, ShieldHP = 0, Armor = 0, Attack = 100, Speed = 13,
		CritRate = 0, CritDamage = 1, Charge = 0, Threshold = 8, X = 30, Z = 0,
	}
	local unit: Combat.Actor = {
		Key = "U:u1", Side = "Unit", UnitId = "Goku", IsBoss = false, IsDummy = false,
		HP = 2000, MaxHP = 2000, ShieldHP = 0, Armor = 0, Attack = 100, Speed = 20,
		CritRate = 0, CritDamage = 1, Charge = 0, Threshold = 8, X = -10, Z = 0,
	}
	local s = Combat.New(5001, 0, { ["E:b60"] = boss, ["U:u1"] = unit }, {
		Read = function() end,
		Commit = function(a, hp) a.HP = hp end,
		Shield = function(a, v) a.ShieldHP = v end,
		Changed = function() end,
		Hit = function() end,
		Random = function() return 0.5 end,
	})
	local tgStarted, tgCancelled = 0, 0
	local cb: BossPatterns.Callbacks = {
		OriginX = 0, OriginZ = 0, TileSize = 6.5, Rows = 6, Cols = 10,
		WorldToGrid = function(x, z)
			local col = math.clamp(math.floor((x + 32.5) / 6.5) + 1, 1, 10)
			local row = math.clamp(math.floor((z + 19.5) / 6.5) + 1, 1, 6)
			return row, col
		end,
		GridToWorld = function(r, c)
			return (c - 1) * 6.5 - 29.25, (r - 1) * 6.5 - 16.25
		end,
		IsBlocked = function() return false end,
		OnTelegraph = function(tg)
			check(#tg.Cells > 0 and #tg.Cells <= 60, "telegraph cell bounds")
			tgStarted += 1
		end,
		OnTelegraphCancelled = function() tgCancelled += 1 end,
	}
	local br = assert(BossPatterns.NewBossRuntime("E:b60", 60, "Boss_StarEater", 0))
	-- Drop to 50% HP -> queues Final Orbit
	boss.HP = 500
	s.Now = 0.5
	local busy = BossPatterns.StepBoss(s, boss, br, cb)
	check(busy and br.Phase2Triggered and br.ActiveTelegraph ~= nil and br.ActiveTelegraph.SkillId == "Boss60_FinalOrbit", "F60 50% queues Final Orbit")
	check(tgStarted == 1, "telegraph emitted once")
	-- Kill boss -> telegraph cancelled immediately
	boss.HP = 0
	BossPatterns.StepBoss(s, boss, br, cb)
	check(tgCancelled == 1 and br.ActiveTelegraph == nil, "dead boss cancels telegraph")

	-- Final Orbit safe col wraps past 9 -> 1
	br.UsedOnce.Boss60_FinalOrbit = true
	br.FinalOrbitStartCol = 8
	boss.HP = 400
	s.Now = 20
	br.Phase2QueuedSkill = "Boss60_FinalOrbit"
	BossPatterns.StepBoss(s, boss, br, cb)
	check(br.FinalOrbitStartCol == 1, "Final Orbit safe col wraps 8 -> 10(>9) -> 1")

	Combat.Clear(s)
	return count
end

return { Run = Run }
