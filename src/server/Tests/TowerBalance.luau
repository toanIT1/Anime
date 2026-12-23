--!strict
-- Pure Luau CLI Balance Simulation (Playbook Section 8.1):
-- 3 cohorts x 5 floors (1, 15, 30, 45, 60) x 500 seeds (1..500) = 7,500 baseline matches.
-- Run: tools/bin/luau.exe src/server/Tests/TowerBalance.luau

local Group1 = require("../../shared/RosterData/Group1")
local Group2 = require("../../shared/RosterData/Group2")
local Group3 = require("../../shared/RosterData/Group3")
local Group4 = require("../../shared/RosterData/Group4")
local TacticalStats = require("../../shared/TacticalStats")
local TowerCurves = require("../../shared/TowerCurves")
local EquipmentCatalog = require("../../shared/EquipmentCatalog")
local Combat = require("../Combat/CombatResolver")
local Status = require("../Combat/StatusEffectSystem")
local Synergy = require("../Combat/SynergyResolver")
local UnitPassives = require("../Combat/UnitPassives")
local EquipmentEffects = require("../Combat/EquipmentEffects")
local BossPatterns = require("../Combat/BossPatterns")

-- Build pure roster lookup without Roblox types/script globals.
local ROSTER: { [string]: any } = {}
for _, g in { Group1, Group2, Group3, Group4 } do
	for _, row in g do
		local hits = {}
		for i, mult in row.Multipliers do
			hits[i] = { Multiplier = mult, EffectId = row.Id .. "_" .. i }
		end
		ROSTER[row.Id] = {
			Id = row.Id,
			Series = row.Series,
			Rarity = row.Rarity,
			Role = row.Role,
			AttackRangeType = row.AttackRangeType,
			AttackRangeStuds = row.AttackRangeStuds,
			TargetPriority = row.TargetPriority,
			BaseHP = row.BaseHP,
			BaseDamage = row.BaseDamage,
			BaseSpeed = row.BaseSpeed,
			CritRate = row.CritRate,
			CritDamage = row.CritDamage,
			Skill = {
				Id = "Skill_" .. row.Id,
				Name = row.SkillName,
				Description = row.SkillDescription,
				Shape = row.Shape,
				Duration = row.Duration,
				HitTimings = row.HitTimings,
				Hits = hits,
				Radius = row.Radius,
				Length = row.Length,
				Width = row.Width,
				AngleDeg = row.AngleDeg,
			},
			Passive = {
				Id = "Passive_" .. row.Id,
				Name = row.PassiveName,
				Description = row.PassiveDescription,
				Hooks = row.Hooks,
			},
		}
	end
end

-- Deterministic LCG PRNG (no os.clock/os.time).
local function makeRng(seed: number): () -> number
	local state = (seed * 1664525 + 1013904223) % 4294967296
	return function(): number
		state = (state * 1664525 + 1013904223) % 4294967296
		return state / 4294967296
	end
end

local TILE = 6.5
local ROWS = 6
local COLS = 10

local function gridToWorld(row: number, col: number): (number, number)
	return (col - 1) * TILE - 29.25, (row - 1) * TILE - 16.25
end

local function worldToGrid(x: number, z: number): (number, number)
	local col = math.clamp(math.floor((x + 32.5) / TILE) + 1, 1, COLS)
	local row = math.clamp(math.floor((z + 19.5) / TILE) + 1, 1, ROWS)
	return row, col
end

type GearLoadout = {
	Level: number,
	Potential: string,
	StatRank: string,
	ForgeLevel: number,
	Enhance: number,
	SetId: string?,
	IncludeRelic: boolean,
	LegacyCurve: boolean?,
}

local FLOOR_LOADOUTS: { [number]: GearLoadout } = {
	[1] = { Level = 1, Potential = "C", StatRank = "C", ForgeLevel = 1, Enhance = 0, SetId = nil, IncludeRelic = false },
	[15] = { Level = 15, Potential = "C", StatRank = "C", ForgeLevel = 2, Enhance = 1, SetId = "CrimsonVampire", IncludeRelic = false },
	[30] = { Level = 30, Potential = "B", StatRank = "B", ForgeLevel = 4, Enhance = 2, SetId = "ObsidianAegis", IncludeRelic = false },
	[45] = { Level = 45, Potential = "B", StatRank = "B", ForgeLevel = 6, Enhance = 3, SetId = "CelestialSovereign", IncludeRelic = false },
	[60] = { Level = 60, Potential = "B", StatRank = "B", ForgeLevel = 8, Enhance = 4, SetId = "CelestialSovereign", IncludeRelic = true },
}

local COHORTS: { { Name: string, Units: { string }, Targets: { [number]: number } } } = {
	{
		Name = "F2P",
		Units = { "Neji", "Sanji", "Choso", "Bulma" },
		Targets = { [1] = 0.95, [15] = 0.75, [30] = 0.55, [45] = 0.35, [60] = 0.20 },
	},
	{
		Name = "Mid",
		Units = { "Luffy", "Garou", "Zoro", "Vegeta" },
		Targets = { [1] = 0.98, [15] = 0.90, [30] = 0.80, [45] = 0.65, [60] = 0.50 },
	},
	{
		Name = "Endgame",
		Units = { "Goku", "Saitama", "Gojo", "Chopper" },
		Targets = { [1] = 0.99, [15] = 0.95, [30] = 0.90, [45] = 0.85, [60] = 0.75 },
	},
}

local UNIT_POSITIONS = {
	{ 3, 5 },
	{ 4, 5 },
	{ 2, 3 },
	{ 5, 2 },
}

local function gearRefsAndStats(loadout: GearLoadout): ({ EquipmentEffects.EquippedItemRef }, number, number)
	local refs: { EquipmentEffects.EquippedItemRef } = {}
	local wepDmg = 0
	local extraHP = 0
	if not loadout.SetId then
		return refs, wepDmg, extraHP
	end
	local setSpec = EquipmentCatalog.GetSet(loadout.SetId :: EquipmentCatalog.SetId)
	if not setSpec then
		return refs, wepDmg, extraHP
	end
	local forgeMult = 1 + 0.05 * (loadout.ForgeLevel - 1)
	for _, eqId in setSpec.ItemIds do
		local tmpl = EquipmentCatalog.GetItem(eqId)
		if not tmpl then
			continue
		end
		if tmpl.Slot == "Relic" and not loadout.IncludeRelic then
			continue
		end
		table.insert(refs, { GUID = eqId, EquipId = eqId })
		local base = math.max(1, math.floor(tmpl.BaseStat * forgeMult + 0.5))
		local enhanced = TacticalStats.GetEnhancedGearStat(base, loadout.Enhance, loadout.LegacyCurve)
		if tmpl.Slot == "Weapon" then
			wepDmg += enhanced
		elseif tmpl.Slot == "Necklace" then
			wepDmg += enhanced * 0.5
			extraHP += enhanced * 2.2
		elseif tmpl.Slot == "Relic" then
			extraHP += enhanced * 3
		end
	end
	return refs, wepDmg, extraHP
end

local function simulateMatch(
	unitIds: { string },
	floor: number,
	seed: number,
	loadout: GearLoadout,
	hypercharge: boolean?
): (boolean, number, number, string)
	local rng = makeRng(seed + floor * 1009)
	local isBoss = (floor % 15 == 0)
	local roomType = if isBoss then "Boss" else "Monster"
	local enemyBaseHP, enemyBaseDmg, enemyCount = TowerCurves.GetFloorEnemyStats(floor, roomType)

	local actors: { [string]: Combat.Actor } = {}
	local deployed: { Synergy.Member } = {}
	local gearByKey: { [string]: { EquipmentEffects.EquippedItemRef } } = {}
	local threshold = if hypercharge then 4 else 8
	local levelMult = TacticalStats.GetLevelMultiplier(loadout.Level, loadout.Potential, false)
	local rankMult = TacticalStats.GetRankMultiplier(loadout.StatRank)
	local refs, wepDmg, extraHP = gearRefsAndStats(loadout)

	for i, id in unitIds do
		local def = ROSTER[id]
		local pos = UNIT_POSITIONS[i] or { 3, 5 }
		local wx, wz = gridToWorld(pos[1], pos[2])
		local maxHP = math.max(10, math.floor(def.BaseHP * rankMult * levelMult + extraHP + 0.5))
		local atk = math.max(1, math.floor(def.BaseDamage * rankMult * levelMult + wepDmg + 0.5))
		local spd = math.max(8, def.BaseSpeed * rankMult)
		local key = "U:" .. i
		actors[key] = {
			Key = key,
			Side = "Unit",
			UnitId = id,
			Series = def.Series,
			Role = def.Role,
			IsBoss = false,
			IsDummy = false,
			HP = maxHP,
			MaxHP = maxHP,
			ShieldHP = 0,
			Armor = 0,
			Attack = atk,
			Speed = spd,
			CritRate = def.CritRate,
			CritDamage = def.CritDamage,
			Charge = 0,
			Threshold = threshold,
			X = wx,
			Z = wz,
		}
		table.insert(deployed, { UnitId = id, Series = def.Series, Role = def.Role })
		gearByKey[key] = refs
	end

	local enemyArchs: { [string]: BossPatterns.ArchetypeRuntime } = {}
	local enemyCD: { [string]: number } = {}
	local enemyRange: { [string]: number } = {}
	local enemyMove: { [string]: number } = {}
	local bossRT: BossPatterns.BossRuntime? = nil
	local totalEnemyHP = 0

	if isBoss then
		local wx, wz = gridToWorld(3, 8)
		local key = "E:1"
		actors[key] = {
			Key = key, Side = "Enemy", UnitId = "Boss_" .. floor,
			IsBoss = true, IsDummy = false, HP = enemyBaseHP, MaxHP = enemyBaseHP,
			ShieldHP = 0, Armor = 0, Attack = enemyBaseDmg, Speed = 13,
			CritRate = 0, CritDamage = 1, Charge = 0, Threshold = 8, X = wx, Z = wz,
		}
		totalEnemyHP += enemyBaseHP
		bossRT = BossPatterns.NewBossRuntime(key, floor, "Boss_" .. floor, 0)
		enemyCD[key] = 1.0
		enemyRange[key] = 7.0
		enemyMove[key] = 13
	else
		local archList = BossPatterns.BuildFloorArchetypes(floor, enemyCount, rng)
		for i = 1, enemyCount do
			local archId = archList[i]
			local archCfg = BossPatterns.GetArchetypeConfig(archId)
			local row = ((i - 1) % 6) + 1
			local col = 8 + math.floor((i - 1) / 3)
			local wx, wz = gridToWorld(row, math.min(COLS, col))
			local hp = math.max(10, math.floor(enemyBaseHP * archCfg.HPMult + 0.5))
			local dmg = math.max(1, math.floor(enemyBaseDmg * archCfg.DamageMult + 0.5))
			local key = "E:" .. i
			actors[key] = {
				Key = key, Side = "Enemy", UnitId = archId,
				IsBoss = false, IsDummy = false, HP = hp, MaxHP = hp,
				ShieldHP = 0, Armor = archCfg.Armor, Attack = dmg, Speed = 20,
				CritRate = 0, CritDamage = 1, Charge = 0, Threshold = 8, X = wx, Z = wz,
			}
			totalEnemyHP += hp
			enemyArchs[key] = BossPatterns.NewArchetypeRuntime(key, archId, 0)
			enemyCD[key] = archCfg.AttackCooldown
			enemyRange[key] = archCfg.Range
			enemyMove[key] = archCfg.MoveSpeed
		end
	end

	local s: Combat.State
	local nextAtk: { [string]: number } = {}
	local nextEnemyAtk: { [string]: number } = {}
	local bossCb: BossPatterns.Callbacks = {
		OriginX = 0, OriginZ = 0, TileSize = TILE, Rows = ROWS, Cols = COLS,
		WorldToGrid = worldToGrid,
		GridToWorld = gridToWorld,
		IsBlocked = function() return false end,
		OnSummonAdd = function(_bossKey, archId, row, col, hpMult, dmgMult)
			local normHP, normDmg = TowerCurves.GetFloorEnemyStats(floor, "Monster")
			local cfg = BossPatterns.GetArchetypeConfig(archId)
			local wx, wz = gridToWorld(row, col)
			local addKey = "E:add_" .. (#s.Keys + 1)
			local hp = math.max(10, math.floor(normHP * hpMult * cfg.HPMult + 0.5))
			local dmg = math.max(1, math.floor(normDmg * dmgMult * cfg.DamageMult + 0.5))
			actors[addKey] = {
				Key = addKey, Side = "Enemy", UnitId = archId,
				IsBoss = false, IsDummy = false, HP = hp, MaxHP = hp,
				ShieldHP = 0, Armor = cfg.Armor, Attack = dmg, Speed = 20,
				CritRate = 0, CritDamage = 1, Charge = 0, Threshold = 8, X = wx, Z = wz,
			}
			table.insert(s.Keys, addKey)
			table.sort(s.Keys)
			enemyArchs[addKey] = BossPatterns.NewArchetypeRuntime(addKey, archId, s.Now)
			enemyCD[addKey] = cfg.AttackCooldown
			enemyRange[addKey] = cfg.Range
			enemyMove[addKey] = cfg.MoveSpeed
			return addKey
		end,
		OnClearAdds = function(_bossKey, addKeys)
			for _, ak in addKeys do
				local a = actors[ak]
				if a then
					a.HP = 0
				end
			end
		end,
	}

	s = Combat.New(seed, 0, actors, {
		Read = function() end,
		Commit = function(a, hp) a.HP = hp end,
		Shield = function(a, v) a.ShieldHP = v end,
		Changed = function() end,
		Hit = function() end,
		Random = rng,
		Move = function(a, tx, tz)
			if a.IsBoss then
				return
			end
			local r, c = worldToGrid(tx, tz)
			local wx, wz = gridToWorld(r, c)
			a.X = wx
			a.Z = wz
		end,
		Pulse = function(cast, index)
			UnitPassives.PulseSkill(s, cast, index)
		end,
		OnOverheal = function(src, oh) EquipmentEffects.HandleOverheal(s, src, oh) end,
		OnHealAlly = function(src, tgt, amt) EquipmentEffects.HandleHealAlly(s, src, tgt, amt) end,
		OnShieldBreak = function(v, sKey) EquipmentEffects.HandleShieldBreak(s, v, sKey) end,
	})

	local syn = Synergy.Resolve(deployed)
	Synergy.Install(s, syn)
	for _, key in s.Keys do
		local a = actors[key]
		if a.Side == "Unit" and a.UnitId then
			local def = ROSTER[a.UnitId]
			UnitPassives.Install(s, a, def.Passive)
			if gearByKey[key] and #gearByKey[key] > 0 then
				EquipmentEffects.Install(s, a, gearByKey[key])
			end
		end
	end
	Combat.Open(s)

	local dt = 0.05
	local aiStep = 0.20
	local nextAI = 0
	local elapsed = 0
	local maxTime = 90
	local won = false
	local reason = "Timeout"

	while elapsed < maxTime do
		elapsed += dt
		Combat.Step(s, elapsed)

		-- Unit decisions
		local aliveUnits = 0
		for _, key in s.Keys do
			local u = actors[key]
			if not u or u.Side ~= "Unit" or u.HP <= 0 then
				continue
			end
			aliveUnits += 1
			if s.Casts[key] or Combat.Disabled(s, key) then
				continue
			end
			local def = ROSTER[u.UnitId :: string]
			local prio = def.TargetPriority
			if prio == "LowestHPAlly" then
				prio = "Nearest"
			end
			local target = Combat.Select(s, key, prio, u.Focus, nil)
			if not target then
				continue
			end
			local dx, dz = target.X - u.X, target.Z - u.Z
			local dist = math.sqrt(dx * dx + dz * dz)
			local range = u.RangeOverride or def.AttackRangeStuds
			if dist > range then
				local step = math.min(dist, 16 * (1 - Status.Value(s.Status, key, "Slow", "Move")) * dt)
				if dist > 1e-6 then
					u.X += (dx / dist) * step
					u.Z += (dz / dist) * step
				end
			elseif elapsed >= (nextAtk[key] or 0) then
				local effSpd = math.max(1, u.Speed * (1 + Status.Value(s.Status, key, "Haste")) * (1 - Status.Value(s.Status, key, "Slow", "Attack")))
				local interval = math.clamp(20 / effSpd, 0.55, 1.15)
				if u.Charge >= u.Threshold then
					local castTarget = target.Key
					local shape = def.Skill.Shape
					if shape == "AllyAoE" then
						local ally = Combat.Select(s, key, "LowestHPAlly", nil, nil)
						castTarget = if ally then ally.Key else key
					elseif (shape == "SelfBuff" and u.UnitId ~= "Garou") or u.UnitId == "Chopper" or u.UnitId == "KanekiKen" or u.UnitId == "Dio" or u.UnitId == "MajinBuu" or u.UnitId == "Muzan" or u.UnitId == "Sukuna" then
						castTarget = key
					end
					Combat.BeginCast(s, key, castTarget, def.Skill, elapsed)
					nextAtk[key] = elapsed + interval
				else
					nextAtk[key] = elapsed + interval
					local req = Combat.Request(key, target.Key, "Basic", u.Attack, key .. ":" .. elapsed)
					req.IsCrit = rng() < math.min(0.95, u.CritRate + (u.CritBonus or 0))
					req.IsRanged = def.AttackRangeType ~= "Melee"
					local res = Combat.ApplyDamage(s, req)
					if res.Applied then
						Combat.Charge(s, key, 1)
					end
				end
			end
		end

		-- Enemy / Boss AI tick (0.20s cadence)
		local aliveEnemies = 0
		if elapsed >= nextAI then
			nextAI = elapsed + aiStep
			for _, key in s.Keys do
				local e = actors[key]
				if not e or e.Side ~= "Enemy" or e.HP <= 0 then
					continue
				end
				aliveEnemies += 1
				if e.IsBoss and bossRT then
					if BossPatterns.StepBoss(s, e, bossRT, bossCb) then
						continue
					end
				elseif enemyArchs[key] then
					BossPatterns.OnArchetypeTick(s, e, enemyArchs[key], bossCb)
				end
				if Combat.Disabled(s, key) then
					continue
				end
				local target = Combat.Select(s, key, "Nearest", nil, nil)
				if not target then
					continue
				end
				local dx, dz = target.X - e.X, target.Z - e.Z
				local dist = math.sqrt(dx * dx + dz * dz)
				local rngDist = enemyRange[key] or 7
				if dist > rngDist then
					local spd = (enemyMove[key] or 15) * (1 - Status.Value(s.Status, key, "Slow", "Move"))
					local step = math.min(dist, spd * aiStep)
					if dist > 1e-6 then
						e.X += (dx / dist) * step
						e.Z += (dz / dist) * step
					end
				elseif elapsed >= (nextEnemyAtk[key] or 0) then
					nextEnemyAtk[key] = elapsed + (enemyCD[key] or 0.9)
					local req = Combat.Request(key, target.Key, "Basic", e.Attack, key .. ":" .. elapsed)
					req.IsRanged = rngDist > 10
					local res = Combat.ApplyDamage(s, req)
					if res.Applied and enemyArchs[key] then
						BossPatterns.OnArchetypeBasicHit(s, e, target, enemyArchs[key])
					end
				end
			end
		else
			for _, key in s.Keys do
				local e = actors[key]
				if e and e.Side == "Enemy" and e.HP > 0 then
					aliveEnemies += 1
				end
			end
		end

		if aliveEnemies == 0 then
			won = true
			reason = "Victory"
			break
		end
		if aliveUnits == 0 then
			won = false
			reason = "Defeat"
			break
		end
	end

	local summary = Combat.Snapshot(s, elapsed)
	local dps = if elapsed > 0 then summary.TotalDamage / elapsed else 0
	UnitPassives.ClearBattle(seed)
	EquipmentEffects.ClearBattle(seed)
	Combat.Clear(s)
	return won, elapsed, dps, reason
end

local function percentile(sorted: { number }, p: number): number
	if #sorted == 0 then
		return -1
	end
	local idx = math.clamp(math.ceil(p * #sorted), 1, #sorted)
	return sorted[idx]
end

local SEEDS = 500
local FLOORS = { 1, 15, 30, 45, 60 }
local totalMatches = 0

print("Cohort,Floor,Matches,Wins,WinRate,Target,MedianDPS,MedianTTK,P90TTK,Timeouts")
for _, cohort in COHORTS do
	for _, floor in FLOORS do
		local loadout = FLOOR_LOADOUTS[floor]
		local wins = 0
		local timeouts = 0
		local dpsList: { number } = {}
		local ttkList: { number } = {}
		for seed = 1, SEEDS do
			local won, elapsed, dps, reason = simulateMatch(cohort.Units, floor, seed, loadout, false)
			totalMatches += 1
			table.insert(dpsList, dps)
			if won then
				wins += 1
				table.insert(ttkList, elapsed)
			elseif reason == "Timeout" then
				timeouts += 1
			end
		end
		table.sort(dpsList)
		table.sort(ttkList)
		local wr = wins / SEEDS
		local target = cohort.Targets[floor]
		local medDPS = percentile(dpsList, 0.5)
		local medTTK = percentile(ttkList, 0.5)
		local p90TTK = percentile(ttkList, 0.9)
		print(string.format(
			"%s,%d,%d,%d,%.1f%%,>=%.0f%%,%.1f,%s,%s,%d",
			cohort.Name, floor, SEEDS, wins, wr * 100, target * 100, medDPS,
			if medTTK >= 0 then string.format("%.2fs", medTTK) else "N/A",
			if p90TTK >= 0 then string.format("%.2fs", p90TTK) else "N/A",
			timeouts
		))
	end
end
print("TOTAL_BASELINE_MATCHES=" .. totalMatches)

-- Sensitivity checks (50 seeds each)
local function runSens(label: string, units: { string }, floor: number, loadout: GearLoadout, hyper: boolean?)
	local wins = 0
	for seed = 1, 50 do
		local won = simulateMatch(units, floor, seed, loadout, hyper)
		if won then
			wins += 1
		end
	end
	print(string.format("SENS,%s,F%d,%d/50,%.1f%%", label, floor, wins, wins * 2))
end

runSens("Starter_LuffyGon", { "Luffy", "Gon" }, 1, FLOOR_LOADOUTS[1], false)
runSens("Mid_F60_NoGear", { "Luffy", "Garou", "Zoro", "Vegeta" }, 60, { Level = 60, Potential = "B", StatRank = "B", ForgeLevel = 1, Enhance = 0, SetId = nil, IncludeRelic = false }, false)
runSens("Endgame_F60_LegacyPlus7", { "Goku", "Saitama", "Gojo", "Chopper" }, 60, { Level = 60, Potential = "B", StatRank = "B", ForgeLevel = 8, Enhance = 7, SetId = "CelestialSovereign", IncludeRelic = true, LegacyCurve = true }, false)
runSens("F2P_F30_Hypercharge", { "Neji", "Sanji", "Choso", "Bulma" }, 30, FLOOR_LOADOUTS[30], true)
