--!strict

local Types = require(script.Parent.Types)
local GameConfig = require(script.Parent.GameConfig)
local TacticalStats = require(script.Parent.TacticalStats)
local TraitCatalog = require(script.Parent.TraitCatalog)

local StatCalculator = {}

export type AchievementBonusSummary = {
	LuckBonus: number,
	DamagePct: number,
	TowerCoinPct: number,
	ExtraUnitBagSlots: number,
	HPPct: number,
}

export type IndexBonusSummary = {
	DamagePct: number,
	HPPct: number,
}

export type UnitGearBonusSummary = {
	WeaponDamage: number,
	NecklaceBaseBonus: number,
	NecklaceDamagePct: number,
	NecklaceHPPct: number,
	NecklaceCritRate: number,
	RelicHP: number,
}

export type CalculatedUnitStats = {
	Damage: number,
	MaxHP: number,
	Speed: number,
	CritRate: number,
	CritDamage: number,
}

export type EnhanceOdds = {
	Fail: number,
	Maintain: number,
	Success: number,
}

function StatCalculator.GetRankMultiplier(rank: Types.RankTier): number
	return TacticalStats.GetRankMultiplier(rank)
end

function StatCalculator.GetPotentialGrowthRate(potential: Types.RankTier): number
	return TacticalStats.GetPotentialGrowthRate(potential, false)
end

function StatCalculator.GetLevelMultiplier(level: number, potential: Types.RankTier): number
	return TacticalStats.GetLevelMultiplier(level, potential, false)
end

-- Enhanced Equipment Stat V_gear(k) = B_gear * (1 + 0.10*k + 0.01*k^2), k in [0, 7]
function StatCalculator.GetEnhancedGearStat(baseStat: number, enhanceLevel: number): number
	local k = math.clamp(math.floor(enhanceLevel), 0, GameConfig.ServerLimits.MaxEnhanceLevel)
	return TacticalStats.GetEnhancedGearStat(baseStat, k, false)
end

function StatCalculator.GetAchievementBonuses(profile: Types.PlayerProfileData): AchievementBonusSummary
	local summary: AchievementBonusSummary = {
		LuckBonus = 0,
		DamagePct = 0,
		TowerCoinPct = 0,
		ExtraUnitBagSlots = 0,
		HPPct = 0,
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

	local towerTier = claimed.TowerFloor or 0
	if towerTier > 0 then
		local t = GameConfig.Achievements.TowerFloor.Tiers[math.min(towerTier, #GameConfig.Achievements.TowerFloor.Tiers)]
		if t then
			summary.TowerCoinPct += t.BonusValue or 0
		end
	end

	local summonTier = claimed.Summons or 0
	if summonTier > 0 then
		local t = GameConfig.Achievements.Summons.Tiers[math.min(summonTier, #GameConfig.Achievements.Summons.Tiers)]
		if t then
			summary.ExtraUnitBagSlots += t.BagBonus or 0
		end
	end

	local bossTier = claimed.TowerBosses or 0
	if bossTier > 0 then
		local t = GameConfig.Achievements.TowerBosses.Tiers[math.min(bossTier, #GameConfig.Achievements.TowerBosses.Tiers)]
		if t then
			summary.HPPct += t.BonusValue or 0
		end
	end

	local indexTier = claimed.UnitIndex or 0
	if indexTier > 0 and GameConfig.Achievements.UnitIndex then
		local t = GameConfig.Achievements.UnitIndex.Tiers[math.min(indexTier, #GameConfig.Achievements.UnitIndex.Tiers)]
		if t then
			summary.DamagePct += t.BonusValue or 0
			summary.HPPct += t.BonusValue or 0
		end
	end

	return summary
end

function StatCalculator.GetIndexBonuses(profile: Types.PlayerProfileData): IndexBonusSummary
	local damagePct = 0
	local hpPct = 0
	local claimedSeries = profile.ClaimedSeriesIndexRewards
	if claimedSeries then
		for seriesId, info in pairs(GameConfig.SeriesInfo) do
			if (claimedSeries :: { [string]: boolean })[seriesId] then
				damagePct += info.IndexCompletionBonus.DamagePct
				hpPct += info.IndexCompletionBonus.HPPct
			end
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
		NecklaceBaseBonus = 0,
		NecklaceDamagePct = 0,
		NecklaceHPPct = 0,
		NecklaceCritRate = 0,
		RelicHP = 0,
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

	if map.Necklace and equips[map.Necklace] then
		local item = equips[map.Necklace]
		gearSummary.NecklaceBaseBonus = StatCalculator.GetEnhancedGearStat(item.BonusStatValue, item.EnhanceLevel)
		local enhanceScale = 1 + 0.08 * math.clamp(item.EnhanceLevel, 0, GameConfig.ServerLimits.MaxEnhanceLevel)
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

	if map.Relic and equips[map.Relic] then
		local item = equips[map.Relic]
		gearSummary.RelicHP = StatCalculator.GetEnhancedGearStat(item.BonusStatValue, item.EnhanceLevel) * 3
	end

	return gearSummary
end

export type UnitTraitBonusSummary = {
	DamagePct: number,
	HPPct: number,
	SpeedPct: number,
	CritRate: number,
	CritDamage: number,
}

function StatCalculator.GetUnitTraitBonuses(unit: Types.UnitInstance): UnitTraitBonusSummary
	local out: UnitTraitBonusSummary = {
		DamagePct = 0,
		HPPct = 0,
		SpeedPct = 0,
		CritRate = 0,
		CritDamage = 0,
	}
	local traits = unit.Traits
	if type(traits) ~= "table" then
		return out
	end
	local seen: { [string]: boolean } = {}
	for i = 1, math.min(TraitCatalog.MAX_SLOTS, #traits) do
		local traitId = traits[i]
		if type(traitId) == "string" and not seen[traitId] then
			seen[traitId] = true
			local def = TraitCatalog.Get(traitId)
			if def and def.StatMods then
				out.DamagePct += def.StatMods.DamagePct or 0
				out.HPPct += def.StatMods.HPPct or 0
				out.SpeedPct += def.StatMods.SpeedPct or 0
				out.CritRate += def.StatMods.CritRate or 0
				out.CritDamage += def.StatMods.CritDamage or 0
			end
		end
	end
	return out
end

function StatCalculator.CalculateUnitFinalStats(
	unit: Types.UnitInstance,
	profile: Types.PlayerProfileData,
	runDamageBuff: number?,
	tempSoulLevels: number?,
	runHPPct: number?,
	runSpeedPct: number?,
	runCritBonus: number?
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

	local effectiveLevel = math.max(1, (profile.SoulTowerLevel or 1) + math.max(0, tempSoulLevels or 0))
	local levelMult = StatCalculator.GetLevelMultiplier(effectiveLevel, unit.Potential)
	local dmgRankMult = StatCalculator.GetRankMultiplier(unit.StatRanks.Damage)
	local hpRankMult = StatCalculator.GetRankMultiplier(unit.StatRanks.HP)
	local spdRankMult = StatCalculator.GetRankMultiplier(unit.StatRanks.Speed)

	local ach = StatCalculator.GetAchievementBonuses(profile)
	local idx = StatCalculator.GetIndexBonuses(profile)
	local gear = StatCalculator.GetUnitGearBonuses(unit, profile)
	local traitBonus = StatCalculator.GetUnitTraitBonuses(unit)

	local passiveDmg = if not def.Passive and def.PassiveType == "DamagePct" then def.PassiveValue else 0
	local passiveHP = if not def.Passive and def.PassiveType == "HPPct" then def.PassiveValue else 0
	local passiveSpeed = if not def.Passive and def.PassiveType == "SpeedPct" then def.PassiveValue else 0
	local passiveCritRate = if not def.Passive and def.PassiveType == "CritRate" then def.PassiveValue else 0
	local passiveCritDmg = if not def.Passive and def.PassiveType == "CritDamage" then def.PassiveValue else 0

	local bonusDmg = math.max(0, runDamageBuff or 0)
	local bonusHP = runHPPct or 0
	local bonusSpd = math.max(0, runSpeedPct or 0)
	local bonusCrit = math.max(0, runCritBonus or 0)

	local rawDamage = def.BaseDamage * dmgRankMult * levelMult + gear.WeaponDamage + (gear.NecklaceBaseBonus * 0.5)
	local dmgMult = math.max(0.25, 1 + idx.DamagePct + ach.DamagePct + gear.NecklaceDamagePct + passiveDmg + traitBonus.DamagePct)
	local finalDamage = rawDamage * dmgMult * (1 + bonusDmg)

	local rawHP = def.BaseHP * hpRankMult * levelMult + (gear.NecklaceBaseBonus * 2.2) + gear.RelicHP
	local hpMult = math.max(0.25, 1 + idx.HPPct + ach.HPPct + gear.NecklaceHPPct + passiveHP + traitBonus.HPPct + bonusHP)
	local finalHP = rawHP * hpMult

	local finalSpeed = (def.BaseSpeed * spdRankMult) * math.max(0.35, 1 + passiveSpeed + traitBonus.SpeedPct + bonusSpd)
	local finalCritRate = math.clamp(def.CritRate + gear.NecklaceCritRate + passiveCritRate + traitBonus.CritRate + bonusCrit, 0, 0.95)
	local finalCritDamage = math.max(1.2, def.CritDamage + passiveCritDmg + traitBonus.CritDamage)

	return {
		Damage = math.max(1, math.floor(finalDamage + 0.5)),
		MaxHP = math.max(10, math.floor(finalHP + 0.5)),
		Speed = math.max(8, finalSpeed),
		CritRate = finalCritRate,
		CritDamage = finalCritDamage,
	}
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

-- Strictly 3-outcome Blacksmith probability matrix (+0 -> +7): Fail (-1), Maintain (0), Success (+1)
function StatCalculator.GetEnhanceOdds(enhanceLevel: number, hammerBonus: number?): EnhanceOdds
	local k = math.clamp(math.floor(enhanceLevel), 0, GameConfig.ServerLimits.MaxEnhanceLevel - 1)
	local baseRow = GameConfig.Forge.EnhanceMatrix[k]
	if not baseRow then
		baseRow = { Fail = 42, Maintain = 36, Success = 22 }
	end

	local fail = math.max(0, baseRow.Fail or 0)
	local maintain = math.max(0, baseRow.Maintain or 0)
	local success = math.max(0, baseRow.Success or 0)

	local shift = math.max(0, hammerBonus or 0)
	local pool = fail + maintain
	if pool > 0 and shift > 0 then
		local gain = math.min(pool, shift)
		local scale = (pool - gain) / pool
		fail = fail * scale
		maintain = maintain * scale
		success += gain
	end

	fail = roundOdds1Decimal(fail)
	maintain = roundOdds1Decimal(maintain)
	success = roundOdds1Decimal(success)

	local total = roundOdds1Decimal(fail + maintain + success)
	local diff = roundOdds1Decimal(100 - total)
	if diff ~= 0 then
		if maintain + diff >= 0 then
			maintain = roundOdds1Decimal(maintain + diff)
		elseif success + diff >= 0 then
			success = roundOdds1Decimal(success + diff)
		else
			fail = math.max(0, roundOdds1Decimal(fail + diff))
		end
	end

	return {
		Fail = fail,
		Maintain = maintain,
		Success = success,
	}
end

return StatCalculator
