--!strict
-- Pure tower curve math. No dependencies.

local MAX_FLOOR = 60
local MAX_LEVEL = 60

-- Milestone anchors: { floor, hp, dmg, count, bossHpMult, bossHp, bossDmg }
local ANCHORS = {
	{ 1, 200, 15, 2, 0, 0, 0 },
	{ 15, 1250, 52, 3, 6, 7500, 94 },
	{ 30, 5300, 145, 5, 7.6, 40280, 261 },
	{ 45, 11500, 310, 5, 8.4, 96600, 558 },
	{ 60, 19000, 480, 5, 9.5, 180500, 864 },
}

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

local function findBracket(f: number): (typeof(ANCHORS[1]), typeof(ANCHORS[1]), number)
	for i = 1, #ANCHORS - 1 do
		local lo = ANCHORS[i]
		local hi = ANCHORS[i + 1]
		if f >= lo[1] and f <= hi[1] then
			local t = (f - lo[1]) / (hi[1] - lo[1])
			return lo, hi, t
		end
	end
	local last = ANCHORS[#ANCHORS]
	return last, last, 0
end

local function nextBossFactor(f: number): number
	for i = 1, #ANCHORS do
		local a = ANCHORS[i]
		if a[5] > 0 and f <= a[1] then
			return a[5]
		end
	end
	return ANCHORS[#ANCHORS][5]
end

local function GetFloorEnemyStats(floor: number, roomType: string): (number, number, number)
	local f = clampFloor(floor)
	local lo, hi, t = findBracket(f)

	-- Interpolate unrounded; round only after room multipliers so milestones stay exact.
	local hp = lerp(lo[2], hi[2], t)
	local dmg = lerp(lo[3], hi[3], t)
	local count = math.min(5, 2 + math.floor((f + 4) / 10))

	if roomType == "Boss" then
		local factor = nextBossFactor(f)
		return math.floor(hp * factor + 0.5), math.floor(dmg * 1.80 + 0.5), 1
	elseif roomType == "TreasureChallenge" then
		return math.floor(hp * 1.35 + 0.5), math.floor(dmg * 1.20 + 0.5), 5
	end
	return math.floor(hp + 0.5), math.floor(dmg + 0.5), count
end

local function GetFloorClearRewards(floor: number, roomType: string): (number, number)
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

local function UpgradeCoin(level: number): number
	if level ~= level then
		return 0
	end
	if level == math.huge then
		return 0
	end
	if level == -math.huge then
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

local module = {
	GetFloorEnemyStats = GetFloorEnemyStats,
	GetFloorClearRewards = GetFloorClearRewards,
	UpgradeCoin = UpgradeCoin,
}

return table.freeze(module)
