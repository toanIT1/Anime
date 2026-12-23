--!strict
-- Inert curve test module. Returns positive assertion count from Run().

local loadCLI = require
local TowerCurves = if game
	then require(game:GetService("ReplicatedStorage").Shared.TowerCurves)
	else loadCLI("../../shared/TowerCurves")

local MAX_FLOOR = 60
local MAX_LEVEL = 60

-- Independent expected rows: { floor, hp, dmg, count, bossHp, bossDmg }
local NORMAL_KNOTS = {
	{ 1, 200, 15, 2 },
	{ 15, 1250, 52, 3 },
	{ 30, 5300, 145, 5 },
	{ 45, 11500, 310, 5 },
	{ 60, 19000, 480, 5 },
}

local BOSS_KNOTS = {
	{ 15, 7500, 94 },
	{ 30, 40280, 261 },
	{ 45, 96600, 558 },
	{ 60, 180500, 864 },
}

local function assertEq(label: string, got: number, want: number, count: number): number
	if got ~= want then
		error(string.format("[Phase3Curves] %s: got %s, want %s", label, tostring(got), tostring(want)), 2)
	end
	return count + 1
end

local function clampFloor(floor: number): number
	if floor ~= floor then
		return 1
	end
	if floor == math.huge then
		return MAX_FLOOR
	end
	if floor == -math.huge then
		return 1
	end
	local f = math.floor(floor)
	if f < 1 then
		return 1
	elseif f > MAX_FLOOR then
		return MAX_FLOOR
	end
	return f
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function expectedNormalRaw(floor: number): (number, number, number)
	local f = clampFloor(floor)
	local lo = NORMAL_KNOTS[1]
	local hi = NORMAL_KNOTS[#NORMAL_KNOTS]
	local t = 0
	for i = 1, #NORMAL_KNOTS - 1 do
		local a = NORMAL_KNOTS[i]
		local b = NORMAL_KNOTS[i + 1]
		if f >= a[1] and f <= b[1] then
			lo = a
			hi = b
			t = (f - a[1]) / (b[1] - a[1])
			break
		end
	end
	local hp = lerp(lo[2], hi[2], t)
	local dmg = lerp(lo[3], hi[3], t)
	local count = math.min(5, 2 + math.floor((f + 4) / 10))
	return hp, dmg, count
end

local function expectedNormal(floor: number): (number, number, number)
	local hp, dmg, count = expectedNormalRaw(floor)
	return math.floor(hp + 0.5), math.floor(dmg + 0.5), count
end

local function expectedRewards(floor: number, roomType: string): (number, number)
	local f = clampFloor(floor)
	local n = f - 1
	local coin = 200 + 20 * n + 4 * n * n
	local gems: number
	if f % 5 == 0 then
		gems = 15 + math.floor(0.6 * f)
	else
		gems = 5 + math.floor(0.25 * f)
	end
	if roomType == "TreasureChallenge" then
		return math.floor(2.2 * coin), math.floor(2.5 * gems) + 12
	elseif roomType == "Boss" then
		return 4 * coin, 4 * gems + 40
	end
	return coin, gems
end

local function expectedUpgrade(level: number): number
	if level ~= level then
		return 0
	end
	if level == math.huge or level == -math.huge then
		return 0
	end
	local L = math.floor(level)
	if L < 1 then
		L = 1
	end
	if L >= MAX_LEVEL then
		return 0
	end
	local m = L - 1
	return 300 + 25 * m + 5 * m * m
end

local function Run(): number
	local count = 0

	-- Normal knots
	for _, row in NORMAL_KNOTS do
		local hp, dmg, cnt = TowerCurves.GetFloorEnemyStats(row[1], "Monster")
		count = assertEq(string.format("normal hp f%d", row[1]), hp, row[2], count)
		count = assertEq(string.format("normal dmg f%d", row[1]), dmg, row[3], count)
		count = assertEq(string.format("normal count f%d", row[1]), cnt, row[4], count)
	end

	-- Boss knots
	for _, row in BOSS_KNOTS do
		local hp, dmg, cnt = TowerCurves.GetFloorEnemyStats(row[1], "Boss")
		count = assertEq(string.format("boss hp f%d", row[1]), hp, row[2], count)
		count = assertEq(string.format("boss dmg f%d", row[1]), dmg, row[3], count)
		count = assertEq(string.format("boss count f%d", row[1]), cnt, 1, count)
	end

	-- All floors: normal interpolation, treasure, event, rewards
	for f = 1, MAX_FLOOR do
		local ehp, edmg, ecnt = expectedNormal(f)
		local rawHp, rawDmg = expectedNormalRaw(f)
		local hp, dmg, cnt = TowerCurves.GetFloorEnemyStats(f, "Monster")
		count = assertEq(string.format("all normal hp f%d", f), hp, ehp, count)
		count = assertEq(string.format("all normal dmg f%d", f), dmg, edmg, count)
		count = assertEq(string.format("all normal count f%d", f), cnt, ecnt, count)

		local thp, tdmg, tcnt = TowerCurves.GetFloorEnemyStats(f, "TreasureChallenge")
		count = assertEq(string.format("treasure hp f%d", f), thp, math.floor(rawHp * 1.35 + 0.5), count)
		count = assertEq(string.format("treasure dmg f%d", f), tdmg, math.floor(rawDmg * 1.20 + 0.5), count)
		count = assertEq(string.format("treasure count f%d", f), tcnt, 5, count)

		local evhp, evdmg, evcnt = TowerCurves.GetFloorEnemyStats(f, "Event")
		count = assertEq(string.format("event hp f%d", f), evhp, ehp, count)
		count = assertEq(string.format("event dmg f%d", f), evdmg, edmg, count)
		count = assertEq(string.format("event count f%d", f), evcnt, ecnt, count)

		local ec, eg = expectedRewards(f, "Monster")
		local c, g = TowerCurves.GetFloorClearRewards(f, "Monster")
		count = assertEq(string.format("reward coin f%d", f), c, ec, count)
		count = assertEq(string.format("reward gems f%d", f), g, eg, count)

		local tc, tg = expectedRewards(f, "TreasureChallenge")
		local rc, rg = TowerCurves.GetFloorClearRewards(f, "TreasureChallenge")
		count = assertEq(string.format("treasure coin f%d", f), rc, tc, count)
		count = assertEq(string.format("treasure gems f%d", f), rg, tg, count)

		local bc, bg = expectedRewards(f, "Boss")
		local bcr, bgr = TowerCurves.GetFloorClearRewards(f, "Boss")
		count = assertEq(string.format("boss coin f%d", f), bcr, bc, count)
		count = assertEq(string.format("boss gems f%d", f), bgr, bg, count)
	end

	-- Clamps
	local c1hp, c1dmg, c1cnt = TowerCurves.GetFloorEnemyStats(0, "Monster")
	local e1hp, e1dmg, e1cnt = expectedNormal(1)
	count = assertEq("clamp low hp", c1hp, e1hp, count)
	count = assertEq("clamp low dmg", c1dmg, e1dmg, count)
	count = assertEq("clamp low count", c1cnt, e1cnt, count)

	local c2hp, c2dmg, c2cnt = TowerCurves.GetFloorEnemyStats(999, "Monster")
	local e2hp, e2dmg, e2cnt = expectedNormal(MAX_FLOOR)
	count = assertEq("clamp high hp", c2hp, e2hp, count)
	count = assertEq("clamp high dmg", c2dmg, e2dmg, count)
	count = assertEq("clamp high count", c2cnt, e2cnt, count)

	local nanHp, nanDmg, nanCnt = TowerCurves.GetFloorEnemyStats(0 / 0, "Monster")
	count = assertEq("clamp nan hp", nanHp, e1hp, count)
	count = assertEq("clamp nan dmg", nanDmg, e1dmg, count)
	count = assertEq("clamp nan count", nanCnt, e1cnt, count)

	local infHp, infDmg, infCnt = TowerCurves.GetFloorEnemyStats(math.huge, "Monster")
	count = assertEq("clamp inf hp", infHp, e2hp, count)
	count = assertEq("clamp inf dmg", infDmg, e2dmg, count)
	count = assertEq("clamp inf count", infCnt, e2cnt, count)

	local ninfHp, ninfDmg, ninfCnt = TowerCurves.GetFloorEnemyStats(-math.huge, "Monster")
	count = assertEq("clamp -inf hp", ninfHp, e1hp, count)
	count = assertEq("clamp -inf dmg", ninfDmg, e1dmg, count)
	count = assertEq("clamp -inf count", ninfCnt, e1cnt, count)

	-- Boss interpolation between knots
	-- One third from floor 15 to 30, before the next boss multiplier.
	local bhp = math.round((1250 + (5300 - 1250) / 3) * 7.6)
	local bdmg = math.round((52 + (145 - 52) / 3) * 1.8)
	local gbhp, gbdmg, gbcnt = TowerCurves.GetFloorEnemyStats(20, "Boss")
	count = assertEq("boss interp hp f20", gbhp, bhp, count)
	count = assertEq("boss interp dmg f20", gbdmg, bdmg, count)
	count = assertEq("boss interp count f20", gbcnt, 1, count)

	-- Upgrade costs
	for L = 1, MAX_LEVEL do
		local got = TowerCurves.UpgradeCoin(L)
		count = assertEq(string.format("upgrade L%d", L), got, expectedUpgrade(L), count)
	end
	count = assertEq("upgrade L0", TowerCurves.UpgradeCoin(0), expectedUpgrade(1), count)
	count = assertEq("upgrade L61", TowerCurves.UpgradeCoin(61), 0, count)
	count = assertEq("upgrade nan", TowerCurves.UpgradeCoin(0 / 0), 0, count)
	count = assertEq("upgrade inf", TowerCurves.UpgradeCoin(math.huge), 0, count)
	count = assertEq("upgrade -inf", TowerCurves.UpgradeCoin(-math.huge), 0, count)

	return count
end

return table.freeze({
	Run = Run,
})
