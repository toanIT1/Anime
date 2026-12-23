--!strict

-- Pure shared growth math for simulation and runtime (no globals, no services).

local TacticalStats = {}

local MAX_LEVEL = 75

local RANK_MULTIPLIERS: { [string]: number } = {
	D = 0.85,
	C = 1.00,
	B = 1.15,
	A = 1.35,
	S = 1.60,
}

local PROPOSED_GROWTH_RATES: { [string]: number } = {
	D = 0.045,
	C = 0.060,
	B = 0.075,
	A = 0.090,
	S = 0.105,
}

local LEGACY_GROWTH_RATES: { [string]: number } = {
	D = 0.04,
	C = 0.06,
	B = 0.085,
	A = 0.115,
	S = 0.16,
}

function TacticalStats.GetRankMultiplier(rank: string): number
	return RANK_MULTIPLIERS[rank] or 1.00
end

function TacticalStats.GetPotentialGrowthRate(rank: string, legacy: boolean?): number
	if legacy then
		return LEGACY_GROWTH_RATES[rank] or 0.04
	end
	return PROPOSED_GROWTH_RATES[rank] or 0.045
end

function TacticalStats.GetLevelMultiplier(level: number, rank: string, legacy: boolean?): number
	local clampedLevel = math.clamp(math.floor(level), 1, MAX_LEVEL)
	return 1 + (clampedLevel - 1) * TacticalStats.GetPotentialGrowthRate(rank, legacy)
end

-- Enhanced Equipment Stat: proposed 1 + 0.10*k + 0.01*k^2 (legacy 1 + 0.18*k + 0.03*k^2), k in [0, 7]
function TacticalStats.GetEnhancedGearStat(baseStat: number, enhanceLevel: number, legacy: boolean?): number
	local k = math.clamp(math.floor(enhanceLevel), 0, 7)
	if legacy then
		return baseStat * (1 + 0.18 * k + 0.03 * (k * k))
	end
	return baseStat * (1 + 0.10 * k + 0.01 * (k * k))
end

-- Playbook Section 1 Budget: 0.40 * HP / 540 + 0.60 * DPS0 / 84.8
function TacticalStats.Budget(hp: number, atk: number, speed: number, crit: number, critDamage: number): number
	local interval = math.clamp(20 / math.max(1, speed), 0.55, 1.15)
	local dps0 = atk * (1 + crit * (critDamage - 1)) / interval
	return (0.40 * hp / 540) + (0.60 * dps0 / 84.8)
end

return TacticalStats
