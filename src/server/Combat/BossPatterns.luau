--!strict
-- Pure deterministic Enemy Archetype (5) & Floor Boss (4 bosses, 12 skills) state machine.
-- CLI-compatible (no Roblox service calls).

local Combat = require("./CombatResolver")
local R = require("./RuleSupport")
local EquipmentEffects = require("./EquipmentEffects")

type Actor = Combat.Actor
type State = Combat.State

export type EnemyArchetype = "Bruiser" | "ShieldTank" | "RangedArcher" | "DarkMage" | "ShadowAssassin"

export type GridCell = {
	Row: number,
	Col: number,
}

export type ArchetypeConfig = {
	Id: EnemyArchetype,
	UnlockFloor: number,
	HPMult: number,
	DamageMult: number,
	Armor: number,
	MoveSpeed: number,
	Range: number,
	AttackCooldown: number,
	Priority: "Nearest" | "LowestHP" | "HighestHP" | "Backline",
}

export type BossSkillDef = {
	SkillId: string,
	Name: string,
	Floor: number,
	FirstCastSec: number?,
	CooldownSec: number?,
	WarningSec: number,
	PhaseThreshold: number?, -- 0.50 for phase-2 transition skills
	Once: boolean?,
}

export type ActiveTelegraph = {
	CastId: string,
	SourceKey: string,
	SourceId: string,
	SkillId: string,
	Cells: { GridCell },
	StartsAt: number,
	ImpactAt: number,
	OriginX: number,
	OriginZ: number,
	AimX: number,
	AimZ: number,
	SafeStartCol: number?,
	Meta: { [string]: any }?,
}

export type BossRuntime = {
	Key: string,
	BossFloor: number,
	BossId: string,
	NextCastAt: { [string]: number },
	UsedOnce: { [string]: boolean },
	Phase2Triggered: boolean,
	Phase2QueuedSkill: string?,
	SeveringCrossCooldown: number,
	FinalOrbitStartCol: number,
	ActiveTelegraph: ActiveTelegraph?,
	RecoveryUntil: number,
	CastSeq: number,
	AddKeys: { string },
}

export type ArchetypeRuntime = {
	Key: string,
	Archetype: EnemyArchetype,
	HitCount: number,
	NextSpecialAt: number,
	MageCycle: number, -- 0=Slow, 1=Burn, 2=Stun
	NextRetreatAt: number,
	OpeningDone: boolean,
}

export type Callbacks = {
	OriginX: number,
	OriginZ: number,
	TileSize: number,
	Rows: number,
	Cols: number,
	WorldToGrid: (x: number, z: number) -> (number, number),
	GridToWorld: (row: number, col: number) -> (number, number),
	IsBlocked: (row: number, col: number) -> boolean,
	OnTelegraph: ((ActiveTelegraph) -> ())?,
	OnTelegraphCancelled: ((ActiveTelegraph) -> ())?,
	OnSummonAdd: ((bossKey: string, archetype: EnemyArchetype, row: number, col: number, hpMult: number, dmgMult: number) -> string?)?,
	OnClearAdds: ((bossKey: string, addKeys: { string }) -> ())?,
	OnBossDamageUnit: ((source: Actor, target: Actor, mult: number, rootId: string) -> Combat.DamageResult)?,
}

local BossPatterns = {}

local TILE = 6.5

local ARCHETYPES: { [EnemyArchetype]: ArchetypeConfig } = {
	Bruiser = {
		Id = "Bruiser" :: EnemyArchetype,
		UnlockFloor = 1,
		HPMult = 1.00,
		DamageMult = 1.00,
		Armor = 0.00,
		MoveSpeed = 15,
		Range = 7,
		AttackCooldown = 0.90,
		Priority = "Nearest" :: "Nearest",
	},
	ShieldTank = {
		Id = "ShieldTank" :: EnemyArchetype,
		UnlockFloor = 4,
		HPMult = 1.65,
		DamageMult = 0.65,
		Armor = 0.15,
		MoveSpeed = 11,
		Range = 7,
		AttackCooldown = 1.25,
		Priority = "Nearest" :: "Nearest",
	},
	RangedArcher = {
		Id = "RangedArcher" :: EnemyArchetype,
		UnlockFloor = 8,
		HPMult = 0.78,
		DamageMult = 1.05,
		Armor = 0.00,
		MoveSpeed = 16,
		Range = 24,
		AttackCooldown = 1.10,
		Priority = "LowestHP" :: "LowestHP",
	},
	DarkMage = {
		Id = "DarkMage" :: EnemyArchetype,
		UnlockFloor = 16,
		HPMult = 0.88,
		DamageMult = 0.90,
		Armor = 0.05,
		MoveSpeed = 13,
		Range = 23,
		AttackCooldown = 1.35,
		Priority = "HighestHP" :: "HighestHP",
	},
	ShadowAssassin = {
		Id = "ShadowAssassin" :: EnemyArchetype,
		UnlockFloor = 31,
		HPMult = 0.72,
		DamageMult = 1.18,
		Armor = 0.00,
		MoveSpeed = 20,
		Range = 7,
		AttackCooldown = 0.85,
		Priority = "Backline" :: "Backline",
	},
}
for _, cfg in ARCHETYPES do
	table.freeze(cfg)
end
table.freeze(ARCHETYPES)

local ARCHETYPE_ORDER: { EnemyArchetype } = { "Bruiser", "ShieldTank", "RangedArcher", "DarkMage", "ShadowAssassin" }

local BOSS_SKILLS: { [number]: { BossSkillDef } } = {
	[15] = {
		{ SkillId = "Boss15_FaultLine", Name = "Fault Line", Floor = 15, FirstCastSec = 3, CooldownSec = 7, WarningSec = 1.2 },
		{ SkillId = "Boss15_CoreImpact", Name = "Core Impact", Floor = 15, FirstCastSec = 6, CooldownSec = 10, WarningSec = 1.5 },
		{ SkillId = "Boss15_Redline", Name = "Redline", Floor = 15, WarningSec = 1.0, PhaseThreshold = 0.50, Once = true },
	},
	[30] = {
		{ SkillId = "Boss30_Undertow", Name = "Undertow", Floor = 30, FirstCastSec = 3, CooldownSec = 8, WarningSec = 1.2 },
		{ SkillId = "Boss30_Broadside", Name = "Broadside", Floor = 30, FirstCastSec = 6, CooldownSec = 9, WarningSec = 1.4 },
		{ SkillId = "Boss30_DeckGuard", Name = "Deck Guard", Floor = 30, WarningSec = 1.5, PhaseThreshold = 0.50, Once = true },
	},
	[45] = {
		{ SkillId = "Boss45_SealOfSilence", Name = "Seal of Silence", Floor = 45, FirstCastSec = 2, CooldownSec = 7, WarningSec = 1.1 },
		{ SkillId = "Boss45_SeveringCross", Name = "Severing Cross", Floor = 45, FirstCastSec = 5, CooldownSec = 10, WarningSec = 1.3 },
		{ SkillId = "Boss45_VeilCollapse", Name = "Veil Collapse", Floor = 45, WarningSec = 1.5, PhaseThreshold = 0.50, Once = true },
	},
	[60] = {
		{ SkillId = "Boss60_GravityWell", Name = "Gravity Well", Floor = 60, FirstCastSec = 3, CooldownSec = 8, WarningSec = 1.3 },
		{ SkillId = "Boss60_HorizonCut", Name = "Horizon Cut", Floor = 60, FirstCastSec = 6, CooldownSec = 9, WarningSec = 1.5 },
		{ SkillId = "Boss60_FinalOrbit", Name = "Final Orbit", Floor = 60, CooldownSec = 12, WarningSec = 1.5, PhaseThreshold = 0.50, Once = false },
	},
}

BossPatterns.Archetypes = ARCHETYPES
BossPatterns.BossSkills = BOSS_SKILLS

function BossPatterns.GetArchetypeConfig(id: EnemyArchetype): ArchetypeConfig
	return ARCHETYPES[id] or ARCHETYPES.Bruiser
end

function BossPatterns.BuildFloorArchetypes(floor: number, count: number, randFn: () -> number): { EnemyArchetype }
	local out: { EnemyArchetype } = {}
	if count <= 0 then
		return out
	end
	-- Always first slot Bruiser (Playbook Section 7.2)
	table.insert(out, "Bruiser" :: EnemyArchetype)
	local unlocked: { EnemyArchetype } = {}
	for _, id in ARCHETYPE_ORDER do
		if floor >= ARCHETYPES[id].UnlockFloor then
			table.insert(unlocked, id)
		end
	end
	local counts: { [EnemyArchetype]: number } = {
		Bruiser = 1,
		ShieldTank = 0,
		RangedArcher = 0,
		DarkMage = 0,
		ShadowAssassin = 0,
	}
	local caps: { [EnemyArchetype]: number } = {
		Bruiser = 99,
		ShieldTank = 1,
		RangedArcher = 2,
		DarkMage = 1,
		ShadowAssassin = 1,
	}
	for _ = 2, count do
		local candidates: { EnemyArchetype } = {}
		for _, id in unlocked do
			if (counts[id] or 0) < (caps[id] or 1) then
				table.insert(candidates, id)
			end
		end
		if #candidates == 0 then
			table.insert(out, "Bruiser" :: EnemyArchetype)
		else
			local idx = math.min(#candidates, math.floor(randFn() * #candidates) + 1)
			local pick = candidates[idx]
			counts[pick] = (counts[pick] or 0) + 1
			table.insert(out, pick)
		end
	end
	return out
end

function BossPatterns.NewBossRuntime(key: string, bossFloor: number, bossId: string, now: number): BossRuntime?
	local defs = BOSS_SKILLS[bossFloor]
	if not defs then
		return nil
	end
	local nextCastAt: { [string]: number } = {}
	for _, def in defs do
		if def.FirstCastSec then
			nextCastAt[def.SkillId] = now + def.FirstCastSec
		end
	end
	return {
		Key = key,
		BossFloor = bossFloor,
		BossId = bossId,
		NextCastAt = nextCastAt,
		UsedOnce = {},
		Phase2Triggered = false,
		Phase2QueuedSkill = nil,
		SeveringCrossCooldown = 10,
		FinalOrbitStartCol = 1,
		ActiveTelegraph = nil,
		RecoveryUntil = -math.huge,
		CastSeq = 0,
		AddKeys = {},
	}
end

function BossPatterns.NewArchetypeRuntime(key: string, archetype: EnemyArchetype, now: number): ArchetypeRuntime
	local nextSpecial = now + 6
	if archetype == "ShieldTank" then
		nextSpecial = now + 8
	elseif archetype == "ShadowAssassin" then
		nextSpecial = now + 2
	end
	return {
		Key = key,
		Archetype = archetype,
		HitCount = 0,
		NextSpecialAt = nextSpecial,
		MageCycle = 0,
		NextRetreatAt = now,
		OpeningDone = false,
	}
end

local function livingAllies(s: State): { Actor }
	local out: { Actor } = {}
	for _, key in s.Keys do
		local a = s.Actors[key]
		if a and a.Side == "Unit" and a.HP > 0 then
			table.insert(out, a)
		end
	end
	table.sort(out, function(a: Actor, b: Actor): boolean
		return a.Key < b.Key
	end)
	return out
end

local function cellSetAdd(out: { GridCell }, seen: { [string]: boolean }, rows: number, cols: number, r: number, c: number)
	if r < 1 or r > rows or c < 1 or c > cols or #out >= 60 then
		return
	end
	local k = r .. ":" .. c
	if not seen[k] then
		seen[k] = true
		table.insert(out, { Row = r, Col = c })
	end
end

local function cellsInRadius(cb: Callbacks, cx: number, cz: number, radius: number): { GridCell }
	local out: { GridCell } = {}
	local seen: { [string]: boolean } = {}
	local r2 = radius * radius
	for r = 1, cb.Rows do
		for c = 1, cb.Cols do
			local wx, wz = cb.GridToWorld(r, c)
			local dx, dz = wx - cx, wz - cz
			if dx * dx + dz * dz <= r2 then
				cellSetAdd(out, seen, cb.Rows, cb.Cols, r, c)
			end
		end
	end
	return out
end

local function cellsInLine(cb: Callbacks, ox: number, oz: number, ax: number, az: number, length: number, width: number): { GridCell }
	local out: { GridCell } = {}
	local seen: { [string]: boolean } = {}
	local dx, dz = ax - ox, az - oz
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		local r, c = cb.WorldToGrid(ox, oz)
		cellSetAdd(out, seen, cb.Rows, cb.Cols, r, c)
		return out
	end
	local ux, uz = dx / len, dz / len
	local halfW = width * 0.5
	for r = 1, cb.Rows do
		for c = 1, cb.Cols do
			local wx, wz = cb.GridToWorld(r, c)
			local rx, rz = wx - ox, wz - oz
			local fwd = rx * ux + rz * uz
			local perp = math.abs(rx * uz - rz * ux)
			if fwd >= 0 and fwd <= length and perp <= halfW then
				cellSetAdd(out, seen, cb.Rows, cb.Cols, r, c)
			end
		end
	end
	return out
end

local function cellsInCone(cb: Callbacks, ox: number, oz: number, ax: number, az: number, length: number, angleDeg: number): { GridCell }
	local out: { GridCell } = {}
	local seen: { [string]: boolean } = {}
	local dx, dz = ax - ox, az - oz
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		local r, c = cb.WorldToGrid(ox, oz)
		cellSetAdd(out, seen, cb.Rows, cb.Cols, r, c)
		return out
	end
	local ux, uz = dx / len, dz / len
	local cosHalf = math.cos(math.rad(angleDeg * 0.5))
	for r = 1, cb.Rows do
		for c = 1, cb.Cols do
			local wx, wz = cb.GridToWorld(r, c)
			local rx, rz = wx - ox, wz - oz
			local d = math.sqrt(rx * rx + rz * rz)
			if d <= length and (d < 1e-6 or ((rx * ux + rz * uz) / d) + 1e-6 >= cosHalf) then
				cellSetAdd(out, seen, cb.Rows, cb.Cols, r, c)
			end
		end
	end
	return out
end

local function occupantsOfCells(s: State, cb: Callbacks, cells: { GridCell }): { Actor }
	local cellMap: { [string]: boolean } = {}
	for _, cell in cells do
		cellMap[cell.Row .. ":" .. cell.Col] = true
	end
	local out: { Actor } = {}
	for _, a in livingAllies(s) do
		local r, c = cb.WorldToGrid(a.X, a.Z)
		if cellMap[r .. ":" .. c] then
			table.insert(out, a)
		end
	end
	return out
end

local function findDef(floor: number, skillId: string): BossSkillDef?
	local defs = BOSS_SKILLS[floor]
	if not defs then
		return nil
	end
	for _, d in defs do
		if d.SkillId == skillId then
			return d
		end
	end
	return nil
end

local function buildTelegraph(s: State, boss: Actor, br: BossRuntime, def: BossSkillDef, cb: Callbacks): ActiveTelegraph?
	local allies = livingAllies(s)
	if #allies == 0 then
		return nil
	end
	local cells: { GridCell } = {}
	local seen: { [string]: boolean } = {}
	local ax, az = allies[1].X, allies[1].Z
	local safeStartCol: number? = nil
	local id = def.SkillId

	if id == "Boss15_FaultLine" then
		-- Nearest target, Line 32 x 7
		local best = allies[1]
		local bestD = R.Distance(boss, best)
		for _, u in allies do
			local d = R.Distance(boss, u)
			if d < bestD then
				best = u
				bestD = d
			end
		end
		ax, az = best.X, best.Z
		cells = cellsInLine(cb, boss.X, boss.Z, ax, az, 32, 7)
	elseif id == "Boss15_CoreImpact" then
		local radius = if (boss.HP / boss.MaxHP) <= 0.5 then 16 else 13
		cells = cellsInRadius(cb, boss.X, boss.Z, radius)
	elseif id == "Boss15_Redline" then
		cells = cellsInRadius(cb, boss.X, boss.Z, 10)
	elseif id == "Boss30_Undertow" then
		-- Farthest ally, R13
		local far = allies[1]
		local farD = R.Distance(boss, far)
		for _, u in allies do
			local d = R.Distance(boss, u)
			if d > farD then
				far = u
				farD = d
			end
		end
		ax, az = far.X, far.Z
		cells = cellsInRadius(cb, ax, az, 13)
	elseif id == "Boss30_Broadside" then
		-- Two rows with most targets (tie smallest row)
		local rowCounts: { [number]: number } = {}
		for r = 1, cb.Rows do
			rowCounts[r] = 0
		end
		for _, u in allies do
			local r, _ = cb.WorldToGrid(u.X, u.Z)
			if r >= 1 and r <= cb.Rows then
				rowCounts[r] = (rowCounts[r] or 0) + 1
			end
		end
		local rows: { number } = {}
		for r = 1, cb.Rows do
			table.insert(rows, r)
		end
		table.sort(rows, function(a: number, b: number): boolean
			if rowCounts[a] ~= rowCounts[b] then
				return rowCounts[a] > rowCounts[b]
			end
			return a < b
		end)
		for i = 1, math.min(2, #rows) do
			for c = 1, cb.Cols do
				cellSetAdd(cells, seen, cb.Rows, cb.Cols, rows[i], c)
			end
		end
	elseif id == "Boss30_DeckGuard" then
		-- Pick 2 free enemy cells (col 6..10)
		for r = 1, cb.Rows do
			for c = 6, cb.Cols do
				if not cb.IsBlocked(r, c) then
					cellSetAdd(cells, seen, cb.Rows, cb.Cols, r, c)
					if #cells >= 2 then
						break
					end
				end
			end
			if #cells >= 2 then
				break
			end
		end
	elseif id == "Boss45_SealOfSilence" then
		-- Highest charge ratio ally, R10
		local best = allies[1]
		local bestRatio = best.Charge / math.max(1, best.Threshold)
		for _, u in allies do
			local ratio = u.Charge / math.max(1, u.Threshold)
			if ratio > bestRatio then
				best = u
				bestRatio = ratio
			end
		end
		ax, az = best.X, best.Z
		cells = cellsInRadius(cb, ax, az, 10)
	elseif id == "Boss45_SeveringCross" then
		-- Row + Col of lowest HP fraction ally
		local best = allies[1]
		local bestFrac = best.HP / best.MaxHP
		for _, u in allies do
			local frac = u.HP / u.MaxHP
			if frac < bestFrac then
				best = u
				bestFrac = frac
			end
		end
		local rr, cc = cb.WorldToGrid(best.X, best.Z)
		ax, az = best.X, best.Z
		for c = 1, cb.Cols do
			cellSetAdd(cells, seen, cb.Rows, cb.Cols, rr, c)
		end
		for r = 1, cb.Rows do
			cellSetAdd(cells, seen, cb.Rows, cb.Cols, r, cc)
		end
	elseif id == "Boss45_VeilCollapse" then
		-- Even columns (2,4,6,8,10)
		for c = 2, cb.Cols, 2 do
			for r = 1, cb.Rows do
				cellSetAdd(cells, seen, cb.Rows, cb.Cols, r, c)
			end
		end
	elseif id == "Boss60_GravityWell" then
		-- Cell covering most allies within R13 (tie smallest row then col)
		local bestR, bestC, bestCount = 3, 3, -1
		for r = 1, cb.Rows do
			for c = 1, cb.Cols do
				local wx, wz = cb.GridToWorld(r, c)
				local cnt = 0
				for _, u in allies do
					if (u.X - wx) ^ 2 + (u.Z - wz) ^ 2 <= 13 * 13 then
						cnt += 1
					end
				end
				if cnt > bestCount then
					bestCount = cnt
					bestR, bestC = r, c
				end
			end
		end
		ax, az = cb.GridToWorld(bestR, bestC)
		cells = cellsInRadius(cb, ax, az, 13)
	elseif id == "Boss60_HorizonCut" then
		-- Cone 52 x 55 deg toward highest ATK ally
		local best = allies[1]
		for _, u in allies do
			if u.Attack > best.Attack then
				best = u
			end
		end
		ax, az = best.X, best.Z
		cells = cellsInCone(cb, boss.X, boss.Z, ax, az, 52, 55)
	elseif id == "Boss60_FinalOrbit" then
		-- Full grid minus 2 adjacent safe columns
		if not br.UsedOnce[id] then
			local bestStart, bestCount = 1, -1
			for startCol = 1, cb.Cols - 1 do
				local cnt = 0
				for _, u in allies do
					local _, c = cb.WorldToGrid(u.X, u.Z)
					if c == startCol or c == startCol + 1 then
						cnt += 1
					end
				end
				if cnt > bestCount then
					bestCount = cnt
					bestStart = startCol
				end
			end
			br.FinalOrbitStartCol = bestStart
		else
			local nextStart = br.FinalOrbitStartCol + 2
			if nextStart > 9 then
				nextStart = 1
			end
			br.FinalOrbitStartCol = nextStart
		end
		safeStartCol = br.FinalOrbitStartCol
		for r = 1, cb.Rows do
			for c = 1, cb.Cols do
				if c ~= safeStartCol and c ~= (safeStartCol + 1) then
					cellSetAdd(cells, seen, cb.Rows, cb.Cols, r, c)
				end
			end
		end
	end

	if #cells == 0 then
		return nil
	end
	br.CastSeq += 1
	return {
		CastId = br.Key .. ":" .. br.CastSeq,
		SourceKey = boss.Key,
		SourceId = br.BossId,
		SkillId = id,
		Cells = cells,
		StartsAt = s.Now,
		ImpactAt = s.Now + def.WarningSec,
		OriginX = boss.X,
		OriginZ = boss.Z,
		AimX = ax,
		AimZ = az,
		SafeStartCol = safeStartCol,
	}
end

local function applyBossHit(s: State, boss: Actor, target: Actor, mult: number, rootId: string, cb: Callbacks): Combat.DamageResult
	if cb.OnBossDamageUnit then
		return cb.OnBossDamageUnit(boss, target, mult, rootId)
	end
	local req = Combat.Request(boss.Key, target.Key, "Skill", boss.Attack * mult, rootId)
	return Combat.ApplyDamage(s, req)
end

local function resolveTelegraph(s: State, boss: Actor, br: BossRuntime, tg: ActiveTelegraph, cb: Callbacks)
	local id = tg.SkillId
	local occupants = occupantsOfCells(s, cb, tg.Cells)

	if id == "Boss15_FaultLine" then
		for _, u in occupants do
			applyBossHit(s, boss, u, 1.6, tg.CastId, cb)
			if u.HP > 0 then
				R.Move(s, u, tg.OriginX, tg.OriginZ, 1)
			end
		end
	elseif id == "Boss15_CoreImpact" then
		for _, u in occupants do
			local res = applyBossHit(s, boss, u, 1.8, tg.CastId, cb)
			if res.Applied and u.HP > 0 then
				R.Give(s, boss, u, "Stun", 0, 0.6, "CoreImpactStun", 1)
			end
		end
	elseif id == "Boss15_Redline" then
		for _, u in occupants do
			applyBossHit(s, boss, u, 1.0, tg.CastId, cb)
		end
		R.Give(s, boss, boss, "Haste", 0.20, 8, "RedlineHaste", 1)
	elseif id == "Boss30_Undertow" then
		for _, u in occupants do
			local res = applyBossHit(s, boss, u, 1.3, tg.CastId, cb)
			if res.Applied and u.HP > 0 then
				R.Move(s, u, tg.AimX, tg.AimZ, -1)
				R.Give(s, boss, u, "Slow", 0.25, 3, "UndertowSlow", 1)
			end
		end
	elseif id == "Boss30_Broadside" then
		for _, u in occupants do
			applyBossHit(s, boss, u, 1.7, tg.CastId, cb)
		end
	elseif id == "Boss30_DeckGuard" then
		if cb.OnSummonAdd then
			local summonTypes: { EnemyArchetype } = { "ShieldTank", "RangedArcher" }
			for i, cell in tg.Cells do
				if i > 2 then
					break
				end
				local addKey = cb.OnSummonAdd(boss.Key, summonTypes[i], cell.Row, cell.Col, 0.60, 0.70)
				if addKey then
					table.insert(br.AddKeys, addKey)
				end
			end
		end
	elseif id == "Boss45_SealOfSilence" then
		for _, u in occupants do
			local res = applyBossHit(s, boss, u, 1.4, tg.CastId, cb)
			if res.Applied and u.HP > 0 then
				Combat.Charge(s, u.Key, -1)
			end
		end
	elseif id == "Boss45_SeveringCross" then
		for _, u in occupants do
			local res = applyBossHit(s, boss, u, 1.8, tg.CastId, cb)
			if res.Applied and u.HP > 0 then
				R.Give(s, boss, u, "Bleed", 0, 4, "SeveringCrossBleed", 1)
			end
		end
	elseif id == "Boss45_VeilCollapse" then
		for _, u in occupants do
			local res = applyBossHit(s, boss, u, 1.6, tg.CastId, cb)
			if res.Applied and u.HP > 0 then
				R.Give(s, boss, u, "AntiHeal", 0.35, 5, "VeilCollapseAntiHeal", 1)
			end
		end
		br.SeveringCrossCooldown = 8
	elseif id == "Boss60_GravityWell" then
		for _, u in occupants do
			local res = applyBossHit(s, boss, u, 1.5, tg.CastId, cb)
			if res.Applied and u.HP > 0 then
				R.Move(s, u, tg.AimX, tg.AimZ, -1)
				R.Give(s, boss, u, "Slow", 0.30, 2, "GravityWellSlow", 1)
			end
		end
	elseif id == "Boss60_HorizonCut" then
		for _, u in occupants do
			local res = applyBossHit(s, boss, u, 2.0, tg.CastId, cb)
			if res.Applied and u.HP > 0 then
				R.Give(s, boss, u, "ArmorShred", 0.20, 4, "HorizonCutShred", 1)
			end
		end
	elseif id == "Boss60_FinalOrbit" then
		for _, u in occupants do
			applyBossHit(s, boss, u, 2.1, tg.CastId, cb)
		end
	end

	local def = findDef(br.BossFloor, id)
	if def then
		if def.Once then
			br.UsedOnce[id] = true
		elseif def.CooldownSec then
			local cd = if id == "Boss45_SeveringCross" then br.SeveringCrossCooldown else def.CooldownSec
			br.NextCastAt[id] = s.Now + cd
		end
		if id == "Boss60_FinalOrbit" then
			br.UsedOnce[id] = true
		end
	end
	br.RecoveryUntil = s.Now + 0.5
end

-- Returns true if boss is currently busy (telegraph active or in 0.5s recovery) so basic attacks should pause.
function BossPatterns.StepBoss(s: State, boss: Actor, br: BossRuntime, cb: Callbacks): boolean
	if boss.HP <= 0 then
		if br.ActiveTelegraph then
			local tg = br.ActiveTelegraph
			br.ActiveTelegraph = nil
			if cb.OnTelegraphCancelled then
				cb.OnTelegraphCancelled(tg)
			end
		end
		if #br.AddKeys > 0 and cb.OnClearAdds then
			local adds = table.clone(br.AddKeys)
			table.clear(br.AddKeys)
			cb.OnClearAdds(boss.Key, adds)
		end
		return true
	end

	-- Detect first downward crossing <= 50% HP
	if not br.Phase2Triggered and (boss.HP / boss.MaxHP) <= 0.50 then
		br.Phase2Triggered = true
		local defs = BOSS_SKILLS[br.BossFloor]
		if defs then
			for _, d in defs do
				if d.PhaseThreshold and not br.UsedOnce[d.SkillId] then
					br.Phase2QueuedSkill = d.SkillId
					break
				end
			end
		end
	end

	-- Active telegraph resolves strictly at ImpactAt (Stun/TimeStop never shift it).
	if br.ActiveTelegraph then
		if s.Now >= br.ActiveTelegraph.ImpactAt then
			local tg = br.ActiveTelegraph
			br.ActiveTelegraph = nil
			resolveTelegraph(s, boss, br, tg, cb)
		end
		return true
	end

	if s.Now < br.RecoveryUntil or Combat.Disabled(s, boss.Key) then
		return s.Now < br.RecoveryUntil
	end

	-- Choose next ready skill (queued phase-2 has priority).
	local pickDef: BossSkillDef? = nil
	if br.Phase2QueuedSkill then
		pickDef = findDef(br.BossFloor, br.Phase2QueuedSkill)
		br.Phase2QueuedSkill = nil
	end
	if not pickDef then
		local defs = BOSS_SKILLS[br.BossFloor]
		if defs then
			for _, d in defs do
				if d.PhaseThreshold and (not br.Phase2Triggered or (d.Once and br.UsedOnce[d.SkillId])) then
					continue
				end
				if d.Once and br.UsedOnce[d.SkillId] then
					continue
				end
				local readyAt = br.NextCastAt[d.SkillId]
				if readyAt and s.Now >= readyAt then
					pickDef = d
					break
				end
			end
		end
	end

	if pickDef then
		local tg = buildTelegraph(s, boss, br, pickDef, cb)
		if tg then
			br.ActiveTelegraph = tg
			local threatened = occupantsOfCells(s, cb, tg.Cells)
			local keys: { string } = {}
			for _, u in threatened do
				table.insert(keys, u.Key)
			end
			EquipmentEffects.OnBossTelegraph(s, keys)
			if cb.OnTelegraph then
				cb.OnTelegraph(tg)
			end
			return true
		end
	end

	return false
end

function BossPatterns.CancelBoss(br: BossRuntime, cb: Callbacks)
	if br.ActiveTelegraph then
		local tg = br.ActiveTelegraph
		br.ActiveTelegraph = nil
		if cb.OnTelegraphCancelled then
			cb.OnTelegraphCancelled(tg)
		end
	end
	if #br.AddKeys > 0 and cb.OnClearAdds then
		local adds = table.clone(br.AddKeys)
		table.clear(br.AddKeys)
		cb.OnClearAdds(br.Key, adds)
	end
end

-- Archetype combat special triggers (called on enemy basic hits or AI ticks).
function BossPatterns.OnArchetypeTick(s: State, enemy: Actor, ar: ArchetypeRuntime, cb: Callbacks)
	if enemy.HP <= 0 then
		return
	end
	if ar.Archetype == "ShieldTank" then
		if not ar.OpeningDone then
			ar.OpeningDone = true
			R.Give(s, enemy, enemy, "Shield", math.round(enemy.MaxHP * 0.18), 8, "TankOpenShield", 1)
		end
		if s.Now >= ar.NextSpecialAt then
			ar.NextSpecialAt = s.Now + 8 + (enemy.SpecialDelay or 0)
			enemy.SpecialDelay = 0
			R.Give(s, enemy, enemy, "DamageReduction", 0.25, 2, "TankDR", 1)
			for _, u in R.List(s, "Unit", enemy.X, enemy.Z, 10) do
				R.Give(s, enemy, u, "Taunt", 1, 2, "TankTaunt", 1)
			end
		end
	elseif ar.Archetype == "DarkMage" then
		if s.Now >= ar.NextSpecialAt then
			ar.NextSpecialAt = s.Now + 6 + (enemy.SpecialDelay or 0)
			enemy.SpecialDelay = 0
			local allies = livingAllies(s)
			if #allies > 0 then
				local target = allies[1]
				for _, u in allies do
					if (u.HP / u.MaxHP) > (target.HP / target.MaxHP) then
						target = u
					end
				end
				for _, u in R.List(s, "Unit", target.X, target.Z, 9) do
					local res = applyBossHit(s, enemy, u, 1.3, "MageSpecial:" .. s.Now, cb)
					if res.Applied and u.HP > 0 then
						if ar.MageCycle == 0 then
							R.Give(s, enemy, u, "Slow", 0.25, 3, "MageSlow", 1)
						elseif ar.MageCycle == 1 then
							R.Give(s, enemy, u, "Burn", 0, 3, "MageBurn", 1)
						else
							R.Give(s, enemy, u, "Stun", 0, 0.65, "MageStun", 1)
						end
					end
				end
				ar.MageCycle = (ar.MageCycle + 1) % 3
			end
		end
	elseif ar.Archetype == "ShadowAssassin" then
		if s.Now >= ar.NextSpecialAt then
			ar.NextSpecialAt = s.Now + 8 + (enemy.SpecialDelay or 0)
			enemy.SpecialDelay = 0
			local allies = livingAllies(s)
			if #allies > 0 then
				-- Deepest backline (smallest X/col for player units)
				local back = allies[1]
				for _, u in allies do
					if u.X < back.X then
						back = u
					end
				end
				local br, bc = cb.WorldToGrid(back.X, back.Z)
				local er, ec = cb.WorldToGrid(enemy.X, enemy.Z)
				if s.Adapter.Move then
					local dx, dz = back.X - enemy.X, back.Z - enemy.Z
					local dist = math.sqrt(dx * dx + dz * dz)
					if dist > 0.1 then
						local step = math.min(dist, 3 * TILE)
						s.Adapter.Move(enemy, enemy.X + (dx / dist) * step, enemy.Z + (dz / dist) * step)
					end
				end
				local _ = br + bc + er + ec
				applyBossHit(s, enemy, back, 1.6, "AssassinLeap:" .. s.Now, cb)
			end
		end
	end
end

function BossPatterns.OnArchetypeBasicHit(s: State, enemy: Actor, target: Actor, ar: ArchetypeRuntime)
	if ar.Archetype == "Bruiser" then
		ar.HitCount += 1
		if ar.HitCount >= 5 then
			ar.HitCount = 0
			R.Proc(s, enemy, target, enemy.Attack * 0.5, {
				BattleId = s.BattleId,
				Source = enemy.Key,
				Target = target.Key,
				RootId = "BruiserHeavy:" .. s.Now,
				Depth = 1,
				Kind = "Basic",
				Stage = "After",
				Time = s.Now,
				Modifiers = { Multiplier = 1, Flat = 0, RescueHP = 0, Accuracy = 1, CritBonus = 0 },
			}, false, "Proc")
			R.Move(s, target, enemy.X, enemy.Z, 1)
		end
	end
end

return BossPatterns
