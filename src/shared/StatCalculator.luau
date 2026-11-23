--!strict

local Types = require(script.Parent.Types)
local GameConfig = require(script.Parent.GameConfig)

local StatCalculator = {}

export type AchievementBonusSummary = {
	LuckBonus: number,
	DamagePct: number,
	ExtraSquadSlots: number,
	MoveSpeedBonus: number,
	EggSpeedBonus: number,
	ExtraUnitBagSlots: number,
	RaidShardBonusPct: number,
}

export type IndexBonusSummary = {
	DamagePct: number,
	HPPct: number,
}

export type UnitGearBonusSummary = {
	WeaponDamage: number,
	ArmorHP: number,
	BootsSpeed: number,
	NecklaceBaseBonus: number,
	NecklaceDamagePct: number,
	NecklaceHPPct: number,
	NecklaceCritRate: number,
}

export type CalculatedUnitStats = {
	Damage: number,
	MaxHP: number,
	Speed: number,
	CritRate: number,
	CritDamage: number,
}

export type EnhanceOdds = {
	Destroyed: number,
	MinusOne: number,
	Maintain: number,
	Success: number,
	RankUp: number,
}

local RANK_MULTIPLIERS: { [Types.RankTier]: number } = {
	D = 0.85,
	C = 1.00,
	B = 1.15,
	A = 1.35,
	S = 1.60,
}

local POTENTIAL_GROWTH_RATES: { [Types.RankTier]: number } = {
	D = 0.04,
	C = 0.06,
	B = 0.085,
	A = 0.115,
	S = 0.16,
}

-- 1. Individual Stat Rank Multiplier M_rank(r)
function StatCalculator.GetRankMultiplier(rank: Types.RankTier): number
	return RANK_MULTIPLIERS[rank] or 1.00
end

-- 2a. Potential per-level growth rate g(p)
function StatCalculator.GetPotentialGrowthRate(potential: Types.RankTier): number
	return POTENTIAL_GROWTH_RATES[potential] or 0.04
end

-- 2b. Level growth factor G_level(L, p) = 1 + (L - 1) * g(p)
function StatCalculator.GetLevelMultiplier(level: number, potential: Types.RankTier): number
	local clampedLevel = math.clamp(math.floor(level), 1, GameConfig.ServerLimits.MaxUnitLevel)
	return 1 + (clampedLevel - 1) * StatCalculator.GetPotentialGrowthRate(potential)
end

-- 2c. Required EXP for next level (1 <= L < 50): floor(100 * L^1.65)
function StatCalculator.GetRequiredEXP(level: number): number
	local clampedLevel = math.clamp(math.floor(level), 1, GameConfig.ServerLimits.MaxUnitLevel - 1)
	return math.floor(100 * (clampedLevel ^ 1.65))
end

-- EXP granted when sacrificing a fodder unit in Feed/Fuse
function StatCalculator.GetFeedEXPValue(unit: Types.UnitInstance): number
	local def = GameConfig.Units[unit.UnitId]
	local rarity: Types.Rarity = if def then def.Rarity else "Common"
	local baseVal = GameConfig.Gacha.BaseFeedUnitEXP[rarity] or 120
	local storedTransfer = math.floor(math.max(0, unit.EXP) * 0.80)
	local levelBonus = (math.max(1, unit.Level) - 1) * 140
	return baseVal + storedTransfer + levelBonus
end

-- 3. Enhanced Equipment Stat V_gear(k) = B_gear * (1 + 0.15*k + 0.02*k^2), k in [0, 10]
-- Note: EquipmentInstance.BonusStatValue stores the base stat B_gear at +0.
function StatCalculator.GetEnhancedGearStat(baseStat: number, enhanceLevel: number): number
	local k = math.clamp(math.floor(enhanceLevel), 0, GameConfig.ServerLimits.MaxEnhanceLevel)
	return baseStat * (1 + 0.15 * k + 0.02 * (k * k))
end

function StatCalculator.GetAchievementBonuses(profile: Types.PlayerProfileData): AchievementBonusSummary
	local summary: AchievementBonusSummary = {
		LuckBonus = 0,
		DamagePct = 0,
		ExtraSquadSlots = 0,
		MoveSpeedBonus = 0,
		EggSpeedBonus = 0,
		ExtraUnitBagSlots = 0,
		RaidShardBonusPct = 0,
	}

	local claimed = profile.Achievements and profile.Achievements.ClaimedTiers
	if not claimed then
		return summary
	end

	local ptTier = claimed.Playtime or 0
	if ptTier > 0 then
		local t = GameConfig.Achievements.Playtime.Tiers[math.min(ptTier, #GameConfig.Achievements.Playtime.Tiers)]
		if t then
			summary.LuckBonus += t.BonusValue or 0
		end
	end

	local killTier = claimed.Kills or 0
	if killTier > 0 then
		local t = GameConfig.Achievements.Kills.Tiers[math.min(killTier, #GameConfig.Achievements.Kills.Tiers)]
		if t then
			summary.DamagePct += t.BonusValue or 0
		end
	end

	local trialTier = claimed.Trial or 0
	if trialTier > 0 then
		local t = GameConfig.Achievements.Trial.Tiers[math.min(trialTier, #GameConfig.Achievements.Trial.Tiers)]
		if t then
			summary.ExtraSquadSlots += t.BonusValue or 0
			summary.MoveSpeedBonus += t.SpeedBonus or 0
			summary.EggSpeedBonus += t.EggSpeedBonus or 0
		end
	end

	local eggTier = claimed.Eggs or 0
	if eggTier > 0 then
		local t = GameConfig.Achievements.Eggs.Tiers[math.min(eggTier, #GameConfig.Achievements.Eggs.Tiers)]
		if t then
			summary.ExtraUnitBagSlots += t.BagBonus or 0
			summary.EggSpeedBonus += t.EggSpeedBonus or 0
		end
	end

	local raidTier = claimed.Raids or 0
	if raidTier > 0 then
		local t = GameConfig.Achievements.Raids.Tiers[math.min(raidTier, #GameConfig.Achievements.Raids.Tiers)]
		if t then
			summary.RaidShardBonusPct += t.BonusValue or 0
		end
	end

	return summary
end

function StatCalculator.GetIndexBonuses(profile: Types.PlayerProfileData): IndexBonusSummary
	local damagePct = 0
	local hpPct = 0
	local claimedWorlds = profile.ClaimedWorldIndexRewards
	if claimedWorlds then
		if claimedWorlds.DragonBall then
			damagePct += GameConfig.Worlds.DragonBall.IndexCompletionBonus.DamagePct
			hpPct += GameConfig.Worlds.DragonBall.IndexCompletionBonus.HPPct
		end
		if claimedWorlds.OnePiece then
			damagePct += GameConfig.Worlds.OnePiece.IndexCompletionBonus.DamagePct
			hpPct += GameConfig.Worlds.OnePiece.IndexCompletionBonus.HPPct
		end
		if claimedWorlds.JujutsuKaisen then
			damagePct += GameConfig.Worlds.JujutsuKaisen.IndexCompletionBonus.DamagePct
			hpPct += GameConfig.Worlds.JujutsuKaisen.IndexCompletionBonus.HPPct
		end
	end
	return {
		DamagePct = damagePct,
		HPPct = hpPct,
	}
end

function StatCalculator.GetUnitGearBonuses(unit: Types.UnitInstance, profile: Types.PlayerProfileData): UnitGearBonusSummary
	local gearSummary: UnitGearBonusSummary = {
		WeaponDamage = 0,
		ArmorHP = 0,
		BootsSpeed = 0,
		NecklaceBaseBonus = 0,
		NecklaceDamagePct = 0,
		NecklaceHPPct = 0,
		NecklaceCritRate = 0,
	}

	local equips = profile.Equipments
	local map = unit.EquippedGear
	if not equips or not map then
		return gearSummary
	end

	if map.Weapon and equips[map.Weapon] then
		local item = equips[map.Weapon]
		gearSummary.WeaponDamage = StatCalculator.GetEnhancedGearStat(item.BonusStatValue, item.EnhanceLevel)
	end

	if map.Armor and equips[map.Armor] then
		local item = equips[map.Armor]
		gearSummary.ArmorHP = StatCalculator.GetEnhancedGearStat(item.BonusStatValue, item.EnhanceLevel)
	end

	if map.Boots and equips[map.Boots] then
		local item = equips[map.Boots]
		gearSummary.BootsSpeed = StatCalculator.GetEnhancedGearStat(item.BonusStatValue, item.EnhanceLevel)
	end

	if map.Necklace and equips[map.Necklace] then
		local item = equips[map.Necklace]
		gearSummary.NecklaceBaseBonus = StatCalculator.GetEnhancedGearStat(item.BonusStatValue, item.EnhanceLevel)
		local enhanceScale = 1 + 0.05 * math.clamp(item.EnhanceLevel, 0, 10)
		if item.SpecialEffectId then
			for _, eff in ipairs(GameConfig.Forge.NecklaceEffects) do
				if eff.Id == item.SpecialEffectId then
					gearSummary.NecklaceDamagePct = eff.DamagePct * enhanceScale
					gearSummary.NecklaceHPPct = eff.HPPct * enhanceScale
					gearSummary.NecklaceCritRate = eff.CritRateBonus * enhanceScale
					break
				end
			end
		end
	end

	return gearSummary
end

-- 4a. Final Unit Stats (matches Section 3.4 equations)
function StatCalculator.CalculateUnitFinalStats(
	unit: Types.UnitInstance,
	profile: Types.PlayerProfileData,
	cmdDamageBuff: number?
): CalculatedUnitStats
	local def = GameConfig.Units[unit.UnitId]
	if not def then
		return {
			Damage = 10,
			MaxHP = 100,
			Speed = 16,
			CritRate = 0.05,
			CritDamage = 1.5,
		}
	end

	local levelMult = StatCalculator.GetLevelMultiplier(unit.Level, unit.Potential)
	local dmgRankMult = StatCalculator.GetRankMultiplier(unit.StatRanks.Damage)
	local hpRankMult = StatCalculator.GetRankMultiplier(unit.StatRanks.HP)
	local spdRankMult = StatCalculator.GetRankMultiplier(unit.StatRanks.Speed)

	local ach = StatCalculator.GetAchievementBonuses(profile)
	local idx = StatCalculator.GetIndexBonuses(profile)
	local gear = StatCalculator.GetUnitGearBonuses(unit, profile)

	local passiveDmg = if def.PassiveType == "DamagePct" then def.PassiveValue else 0
	local passiveHP = if def.PassiveType == "HPPct" then def.PassiveValue else 0
	local passiveSpeed = if def.PassiveType == "SpeedPct" then def.PassiveValue else 0
	local passiveCritRate = if def.PassiveType == "CritRate" then def.PassiveValue else 0
	local passiveCritDmg = if def.PassiveType == "CritDamage" then def.PassiveValue else 0

	local betaCmd = math.max(0, cmdDamageBuff or 0)

	local rawDamage = def.BaseDamage * dmgRankMult * levelMult + gear.WeaponDamage + (gear.NecklaceBaseBonus * 0.5)
	local finalDamage = rawDamage * (1 + idx.DamagePct + ach.DamagePct + gear.NecklaceDamagePct + passiveDmg) * (1 + betaCmd)

	local rawHP = def.BaseHP * hpRankMult * levelMult + gear.ArmorHP + (gear.NecklaceBaseBonus * 2.0)
	local finalHP = rawHP * (1 + idx.HPPct + gear.NecklaceHPPct + passiveHP)

	local finalSpeed = (def.BaseSpeed * spdRankMult + gear.BootsSpeed) * (1 + passiveSpeed)
	local finalCritRate = math.clamp(def.CritRate + gear.NecklaceCritRate + passiveCritRate, 0, 0.95)
	local finalCritDamage = math.max(1.2, def.CritDamage + passiveCritDmg)

	return {
		Damage = math.max(1, math.floor(finalDamage + 0.5)),
		MaxHP = math.max(10, math.floor(finalHP + 0.5)),
		Speed = math.max(8, finalSpeed),
		CritRate = finalCritRate,
		CritDamage = finalCritDamage,
	}
end

-- 4b. Commander Click Damage: D_click = max(5, 0.25 * sum_{u in AliveSquad} D_final(u))
function StatCalculator.CalculateCommanderClickDamage(
	profile: Types.PlayerProfileData,
	runtimeStates: { [string]: Types.UnitCombatRuntimeState }?,
	cmdDamageBuff: number?
): number
	local sumAliveDamage = 0
	for _, unitGUID in ipairs(profile.ActiveSquad) do
		local unit = profile.Units[unitGUID]
		if unit then
			local isAlive = true
			if runtimeStates and runtimeStates[unitGUID] then
				if runtimeStates[unitGUID].IsKnockedOut or runtimeStates[unitGUID].CurrentHP <= 0 then
					isAlive = false
				end
			end
			if isAlive then
				local stats = StatCalculator.CalculateUnitFinalStats(unit, profile, cmdDamageBuff)
				sumAliveDamage += stats.Damage
			end
		end
	end
	return math.max(5, math.floor(0.25 * sumAliveDamage))
end

function StatCalculator.CalculateSquadTotalPower(profile: Types.PlayerProfileData): number
	local totalPower = 0
	for _, unitGUID in ipairs(profile.ActiveSquad) do
		local unit = profile.Units[unitGUID]
		if unit then
			local stats = StatCalculator.CalculateUnitFinalStats(unit, profile, 0)
			local critFactor = 1 + stats.CritRate * (stats.CritDamage - 1)
			local unitPower = (stats.Damage * critFactor * 4.0) + (stats.MaxHP * 0.45) + (stats.Speed * 8.0)
			totalPower += math.floor(unitPower)
		end
	end
	return totalPower
end

local function roundOdds1Decimal(v: number): number
	return math.floor(v * 10 + 0.5) / 10
end

-- 5. Blacksmith 5-Outcome Probability Matrix (+0 -> +10) with Hammer & Protection Support
function StatCalculator.GetEnhanceOddsWithCap(
	enhanceLevel: number,
	hammerBonus: number,
	rankUpBonus: number?,
	useProtection: boolean?
): EnhanceOdds
	local k = math.clamp(math.floor(enhanceLevel), 0, GameConfig.ServerLimits.MaxEnhanceLevel - 1)
	local baseRow = GameConfig.Forge.EnhanceMatrix[k]
	if not baseRow then
		baseRow = {
			Destroyed = 20,
			MinusOne = 32,
			Maintain = 26,
			Success = 19,
			RankUp = 3,
		}
	end

	local destroyed = math.max(0, baseRow.Destroyed or 0)
	local minusOne = math.max(0, baseRow.MinusOne or 0)
	local maintain = math.max(0, baseRow.Maintain or 0)
	local success = math.max(0, baseRow.Success or 0)
	local rankUp = math.max(0, baseRow.RankUp or 0)

	local rawSuccessShift = math.max(0, hammerBonus or 0)
	local rawRankShift = if rankUpBonus ~= nil
		then math.max(0, rankUpBonus)
		elseif rawSuccessShift >= 20 then 2
		elseif rawSuccessShift >= 8 then 1
		else 0

	-- Shift odds cleanly from Maintain + MinusOne pool into Success & RankUp
	local pool = maintain + minusOne
	if pool > 0 and (rawSuccessShift > 0 or rawRankShift > 0) then
		local rankGain = math.min(pool, rawRankShift)
		local successGain = math.min(pool - rankGain, rawSuccessShift)
		local remainPool = math.max(0, pool - rankGain - successGain)
		local scale = remainPool / pool
		maintain = maintain * scale
		minusOne = minusOne * scale
		success += successGain
		rankUp += rankGain
	end

	-- ProtectionHammer sets Destroyed = 0 and adds those odds cleanly into Maintain
	if useProtection then
		maintain += destroyed
		destroyed = 0
	end

	destroyed = roundOdds1Decimal(destroyed)
	minusOne = roundOdds1Decimal(minusOne)
	maintain = roundOdds1Decimal(maintain)
	success = roundOdds1Decimal(success)
	rankUp = roundOdds1Decimal(rankUp)

	local total = roundOdds1Decimal(destroyed + minusOne + maintain + success + rankUp)
	local diff = roundOdds1Decimal(100 - total)
	if diff ~= 0 then
		if maintain + diff >= 0 then
			maintain = roundOdds1Decimal(maintain + diff)
		elseif success + diff >= 0 then
			success = roundOdds1Decimal(success + diff)
		elseif minusOne + diff >= 0 then
			minusOne = roundOdds1Decimal(minusOne + diff)
		else
			rankUp = math.max(0, roundOdds1Decimal(rankUp + diff))
		end
	end

	return {
		Destroyed = destroyed,
		MinusOne = minusOne,
		Maintain = maintain,
		Success = success,
		RankUp = rankUp,
	}
end

return StatCalculator
