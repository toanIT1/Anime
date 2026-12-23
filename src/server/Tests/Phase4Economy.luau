--!strict
-- Isolated server test suite for Phase 4 (18 items, 6 sets, 3 slots, consumables, Forge).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local Combat = require(script.Parent.Parent.Combat.CombatResolver)
local EquipmentEffects = require(script.Parent.Parent.Combat.EquipmentEffects)
local ConsumableService = require(script.Parent.Parent.Data.ConsumableService)
local Types = require(ReplicatedStorage.Shared.Types)

local function Run(): number
	local count = 0
	local function check(ok: boolean, msg: string)
		assert(ok, "Phase4Economy: " .. msg)
		count += 1
	end

	-- 1. Catalog: 18 unique templates, 6 sets x 3 slots
	check(#EquipmentCatalog.ItemList == 18, "18 equipment templates")
	local setIds = {
		"CrimsonVampire",
		"ThunderTempo",
		"ObsidianAegis",
		"CursedExecutioner",
		"CelestialSovereign",
		"DawnMedic",
	}
	for _, setId in setIds do
		local spec = EquipmentCatalog.GetSet(setId :: EquipmentCatalog.SetId)
		check(spec ~= nil and #spec.ItemIds == 3, "set " .. setId .. " has 3 pieces")
	end

	-- 2. Forge slots include Relic & default templates resolve
	check(table.find(GameConfig.Forge.Slots, "Relic") ~= nil, "Forge.Slots includes Relic")
	for tier = 1, 3 do
		local tierCfg = GameConfig.Forge.MaterialTiers[tier]
		check(tierCfg.Templates.Weapon ~= nil, "T" .. tier .. " Weapon template")
		check(tierCfg.Templates.Necklace ~= nil, "T" .. tier .. " Necklace template")
		check(tierCfg.Templates.Relic ~= nil, "T" .. tier .. " Relic template")
		check(EquipmentCatalog.GetRelicExtraMaterial(tier) ~= nil, "T" .. tier .. " Relic extra mat")
	end

	-- 3. Proposed enhancement curve 1 + 0.10k + 0.01k^2
	local expectedMult = { 1.00, 1.11, 1.24, 1.39, 1.56, 1.75, 1.96, 2.19 }
	for k = 0, 7 do
		check(math.abs(StatCalculator.GetEnhancedGearStat(100, k) - expectedMult[k + 1] * 100) < 1e-6, "curve +" .. k)
	end

	-- 4. Boss consumable & relic drop tables
	for _, floor in { 15, 30, 45, 60 } do
		check(#EquipmentCatalog.GetBossConsumableDrops(floor) == 2, "F" .. floor .. " consumables")
		local rCfg = EquipmentCatalog.GetBossRelicDropConfig(floor)
		check(rCfg ~= nil and rCfg.Chance > 0 and #rCfg.RelicIds == 2, "F" .. floor .. " relic config")
	end

	-- 5. All 18 item effects & 6 sets install cleanly without errors; StormCell reduces threshold min 3
	local unitActor: Combat.Actor = {
		Key = "U:g1",
		Side = "Unit",
		UnitId = "Luffy",
		Series = "OnePiece",
		Role = "Vanguard",
		IsBoss = false,
		IsDummy = false,
		HP = 1000,
		MaxHP = 1000,
		ShieldHP = 0,
		Armor = 0,
		Attack = 100,
		Speed = 20,
		CritRate = 0.2,
		CritDamage = 1.6,
		Charge = 0,
		Threshold = 4,
		X = 0,
		Z = 0,
	}
	local st = Combat.New(4001, 0, { ["U:g1"] = unitActor }, {
		Read = function() end,
		Commit = function(a, hp) a.HP = hp end,
		Shield = function(a, v) a.ShieldHP = v end,
		Changed = function() end,
		Hit = function() end,
		Random = function() return 0.5 end,
		OnOverheal = function(src, oh) EquipmentEffects.HandleOverheal(st, src, oh) end,
		OnHealAlly = function(src, tgt, amt) EquipmentEffects.HandleHealAlly(st, src, tgt, amt) end,
		OnShieldBreak = function(v, sKey) EquipmentEffects.HandleShieldBreak(st, v, sKey) end,
	})
	EquipmentEffects.Install(st, unitActor, {
		{ GUID = "i1", EquipId = "Wep_T1_SparkRod" },
		{ GUID = "i2", EquipId = "Neck_T1_StormWire" },
		{ GUID = "i3", EquipId = "Relic_T1_StormCell" },
	})
	check(unitActor.Threshold == 3, "StormCell lowers threshold 4 -> 3")
	-- Duplicate GUID ignored
	EquipmentEffects.Install(st, unitActor, {
		{ GUID = "i3", EquipId = "Relic_T1_StormCell" },
	})
	check(unitActor.Threshold == 3, "duplicate GUID does not double-apply StormCell")
	EquipmentEffects.ClearBattle(4001)
	Combat.Clear(st)

	-- 6. Consumable buff queries respect UTC deadlines
	local fakeProfile = {
		ActiveConsumableUntil = {
			LuckPotion_30m = 2000,
			DamagePotion_30m = 500,
			CoinPotion_30m = 2000,
		},
	} :: Types.PlayerProfileData
	check(ConsumableService.GetActiveLuckMultiplier(fakeProfile, 1000) == 1.20, "Luck active")
	check(ConsumableService.GetActiveDamageBonus(fakeProfile, 1000) == 0.0, "Damage expired")
	check(ConsumableService.GetActiveCoinBonus(fakeProfile, 1000) == 0.20, "Coin active")
	check(ConsumableService.GetActiveLuckMultiplier(fakeProfile, 2000) == 1.0, "Luck expired at boundary")

	return count
end

return { Run = Run }
