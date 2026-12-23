--!strict
-- Automated test suite for Update 1 Core Expansion:
--   - 25 Tactical Traits (97%/3% roll, no duplicates, lock prefs, live TraitEffects combat hooks)
--   - 4-Chain Interconnected Item Catalog (items, recipes, link graph integrity)
--   - 30-Floor 3-Chapter Story Tower (chapters, checkpoints, story beats, First-Clear milestones)
--   - 10 Normal Raids + 2-Hour Rotating Daily Raid (5/day cap, 1.5x fair harvester mult)

local Shared = game:GetService("ReplicatedStorage").Shared
local TraitCatalog = require(Shared.TraitCatalog)
local ItemCatalog = require(Shared.ItemCatalog)
local TowerChapters = require(Shared.TowerChapters)
local RaidCatalog = require(Shared.RaidCatalog)
local Combat = require(script.Parent.Parent.Combat.CombatResolver)
local TraitEffects = require(script.Parent.Parent.Combat.TraitEffects)

local CoreExpansionTests = {}

function CoreExpansionTests.Run(): number
	local checks = 0
	local function check(ok: boolean, msg: string)
		assert(ok, "CoreExpansionTests FAILED: " .. msg)
		checks += 1
	end

	-- 1. 25 Traits Catalog & Roll Distribution
	check(#TraitCatalog.List == 25, "Expected exactly 25 traits, got " .. tostring(#TraitCatalog.List))
	check(TraitCatalog.TotalWeight == 1000, "Expected TotalWeight == 1000")
	check(TraitCatalog.MAX_SLOTS == 2, "Expected MAX_SLOTS == 2")
	check(math.abs(TraitCatalog.DOUBLE_TRAIT_CHANCE - 0.03) < 1e-6, "Expected 3% double trait chance")

	local seenTrait: { [string]: boolean } = {}
	for _, def in ipairs(TraitCatalog.List) do
		check(not seenTrait[def.Id], "Duplicate trait id: " .. def.Id)
		seenTrait[def.Id] = true
		check(def.IconKey == "Trait_" .. def.Id, "Bad IconKey for " .. def.Id)
		check(TraitCatalog.Get(def.Id) == def, "TraitCatalog.Get mismatch for " .. def.Id)
	end

	-- Verify single roll (roll >= 0.03) vs double roll (roll < 0.03) & distinct dual slots
	local seqIdx = 0
	local seqVals = { 0.10, 0.50 } -- single
	local tSingle, isDbl1 = TraitCatalog.RollTraits(function()
		seqIdx += 1
		return seqVals[seqIdx] or 0.5
	end)
	check(not isDbl1 and #tSingle == 1, "Single roll must return 1 trait")

	seqIdx = 0
	local dblVals = { 0.001, 0.01, 0.001 } -- double roll (< 0.03) even with same initial bucket -> must pick distinct 2nd!
	local tDouble, isDbl2 = TraitCatalog.RollTraits(function()
		seqIdx += 1
		return dblVals[seqIdx] or 0.01
	end)
	check(isDbl2 and #tDouble == 2 and tDouble[1] ~= tDouble[2], "Double roll must return 2 distinct traits")

	-- Default lock preferences: Legendary & Mythical protected; Common/Rare/Epic unprotected
	local defLocks = TraitCatalog.GetDefaultLockPrefs()
	local protMyth, _ = TraitCatalog.IsProtected({ "AstralSovereign" }, defLocks)
	local protLeg, _ = TraitCatalog.IsProtected({ "ChronoEcho" }, defLocks)
	local protCom, _ = TraitCatalog.IsProtected({ "Ironclad" }, defLocks)
	check(protMyth and protLeg and not protCom, "Default lock prefs must protect Legendary+Mythical only")

	-- Live combat hooks verification for TraitEffects
	local hero: Combat.Actor = {
		Key = "U:hero", Side = "Unit", UnitId = "Goku", IsBoss = false, IsDummy = false,
		HP = 1000, MaxHP = 1000, ShieldHP = 0, Armor = 0, Attack = 200, Speed = 20,
		CritRate = 0, CritDamage = 1.5, Charge = 0, Threshold = 8, X = 0, Z = 0,
	}
	local boss: Combat.Actor = {
		Key = "E:boss", Side = "Enemy", UnitId = "Boss_Test", IsBoss = true, IsDummy = false,
		HP = 5000, MaxHP = 5000, ShieldHP = 400, Armor = 0, Attack = 1200, Speed = 13,
		CritRate = 0, CritDamage = 1.5, Charge = 0, Threshold = 8, X = 6, Z = 0,
	}
	local state = Combat.New(9001, 0, { ["U:hero"] = hero, ["E:boss"] = boss }, {
		Read = function() end,
		Commit = function(a, hp)
			a.HP = hp
		end,
		Shield = function(a, v)
			a.ShieldHP = v
		end,
		Changed = function() end,
		Hit = function() end,
		Random = function()
			return 0.5
		end,
	})
	TraitEffects.Install(state, hero, { "Quickdraw", "ImmortalPhoenix" })
	Combat.Open(state)
	check(hero.Charge >= 2, "Quickdraw must grant +2 opening charge")

	-- Lethal hit on hero triggers ImmortalPhoenix revive at 55% HP + full charge!
	local lethal = Combat.Request("E:boss", "U:hero", "Basic", 5000, "fatal_test")
	local res = Combat.ApplyDamage(state, lethal)
	check(res.Rescued and hero.HP >= 500 and hero.Charge >= hero.Threshold, "ImmortalPhoenix must rescue at 55% HP & full charge")
	TraitEffects.ClearBattle(9001)
	Combat.Clear(state)

	-- 2. Interconnected Item Catalog Integrity
	check(#ItemCatalog.Items >= 35, "Expected >= 35 interconnected items")
	check(#ItemCatalog.Recipes >= 20, "Expected >= 20 craft recipes")
	for _, r in ipairs(ItemCatalog.Recipes) do
		check(ItemCatalog.Get(r.ResultItemId) ~= nil, "Missing result item for recipe " .. r.Id)
		for _, ing in ipairs(r.Ingredients) do
			check(ItemCatalog.Get(ing.ItemId) ~= nil, "Missing ingredient " .. ing.ItemId .. " in " .. r.Id)
			check(ing.Count > 0, "Non-positive ingredient count in " .. r.Id)
		end
	end
	check(ItemCatalog.GetRecipe("Craft_TraitShard") ~= nil, "Missing TraitDust -> TraitShard recipe")
	check(ItemCatalog.GetRecipe("Craft_AstralHammer") ~= nil, "Missing AstralHammer recipe")

	-- 3. 30-Floor 3-Chapter Story Tower
	check(TowerChapters.STORY_MAX_FLOOR == 30, "Expected 30 story floors")
	check(#TowerChapters.Chapters == 3, "Expected 3 chapters")
	check(#TowerChapters.CHECKPOINTS == 3, "Expected 3 chapter checkpoints")
	for chIdx = 1, 3 do
		local ch = TowerChapters.Chapters[chIdx]
		check(ch.StartFloor == (chIdx - 1) * 10 + 1 and ch.EndFloor == chIdx * 10, "Chapter floor bounds " .. chIdx)
		check(#ch.StoryBeats == 3, "Expected 3 story beats in Ch." .. chIdx)
		check(TowerChapters.GetBossSpecForFloor(ch.MiniBoss.Floor) == ch.MiniBoss, "MiniBoss lookup Ch." .. chIdx)
		check(TowerChapters.GetBossSpecForFloor(ch.ChapterBoss.Floor) == ch.ChapterBoss, "ChapterBoss lookup Ch." .. chIdx)
	end
	for _, mf in ipairs({ 5, 10, 15, 20, 25, 30 }) do
		local m = TowerChapters.GetMilestoneForFloor(mf)
		check(m ~= nil and m.TraitShards > 0 and m.Gems > 0, "First-Clear milestone F" .. mf)
	end

	-- 4. 10 Normal Raids & 2-Hour Rotating Daily Raid
	check(#RaidCatalog.NormalRaids == 10, "Expected exactly 10 normal raids")
	check(RaidCatalog.LUCKY_HARVESTER_MULT == 1.5, "Expected fair 1.5x GP_LuckyMiner multiplier")
	check(RaidCatalog.DAILY_MAX_RUNS_PER_DAY == 5, "Expected 5/day Daily Raid cap")
	check(RaidCatalog.DAILY_ROTATION_SECONDS == 7200, "Expected 2-hour Daily Raid rotation")
	local seenThemes: { [string]: boolean } = {}
	for _, raid in ipairs(RaidCatalog.NormalRaids) do
		check(not seenThemes[raid.ArenaThemeId], "Duplicate Raid arena theme: " .. raid.ArenaThemeId)
		seenThemes[raid.ArenaThemeId] = true
		check(#raid.Drops >= 3, "Raid " .. raid.Id .. " should have >= 3 drop entries")
	end
	local rotA = RaidCatalog.GetCurrentDailyRotation(100000)
	local rotB = RaidCatalog.GetCurrentDailyRotation(100000 + 7200)
	check(rotA.RotationId + 1 == rotB.RotationId and rotA.Preset.Id ~= rotB.Preset.Id, "Daily Raid must rotate map/boss every 2 hours")

	return checks
end

return CoreExpansionTests
