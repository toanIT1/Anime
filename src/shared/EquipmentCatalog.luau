--!strict
-- Pure immutable equipment catalog: 18 items, 6 sets, Relic extra mats, Boss drop tables.
-- CLI-compatible (no Roblox service calls).

export type EquipmentSlot = "Weapon" | "Necklace" | "Relic"

export type SetId =
	"CrimsonVampire"
	| "ThunderTempo"
	| "ObsidianAegis"
	| "CursedExecutioner"
	| "CelestialSovereign"
	| "DawnMedic"

export type EquipmentTemplate = {
	EquipId: string,
	Name: string,
	Slot: EquipmentSlot,
	Tier: number,
	SetId: SetId,
	BaseStat: number,
	EffectId: string,
	Description: string,
}

export type EquipmentSetSpec = {
	SetId: SetId,
	Name: string,
	Tier: number,
	ItemIds: { string },
	TwoPieceDesc: string,
	ThreePieceDesc: string,
}

export type BossConsumableDrop = {
	ItemId: string,
	Count: number,
}

export type BossRelicDropConfig = {
	Chance: number,
	Tier: number,
	RelicIds: { string },
}

local ITEMS_LIST: { EquipmentTemplate } = {
	-- Tier 1: Crimson Vampire
	{
		EquipId = "Wep_T1_IronBlade",
		Name = "Forged Iron Blade",
		Slot = "Weapon",
		Tier = 1,
		SetId = "CrimsonVampire",
		BaseStat = 45,
		EffectId = "Eff_Wep_IronBlade",
		Description = "Heal for 6% of direct HP damage.",
	},
	{
		EquipId = "Neck_T1_CopperCharm",
		Name = "Copper Rune Charm",
		Slot = "Necklace",
		Tier = 1,
		SetId = "CrimsonVampire",
		BaseStat = 35,
		EffectId = "Eff_Neck_CopperCharm",
		Description = "Every third landed basic adds Bleed for 3s.",
	},
	{
		EquipId = "Relic_T1_BloodVial",
		Name = "Blood Vial",
		Slot = "Relic",
		Tier = 1,
		SetId = "CrimsonVampire",
		BaseStat = 30,
		EffectId = "Eff_Relic_BloodVial",
		Description = "Heal for 20% of own Bleed damage once per second.",
	},
	-- Tier 1: Thunder Tempo
	{
		EquipId = "Wep_T1_SparkRod",
		Name = "Spark Rod",
		Slot = "Weapon",
		Tier = 1,
		SetId = "ThunderTempo",
		BaseStat = 45,
		EffectId = "Eff_Wep_SparkRod",
		Description = "Every fifth landed basic grants 1 extra charge.",
	},
	{
		EquipId = "Neck_T1_StormWire",
		Name = "Storm Wire",
		Slot = "Necklace",
		Tier = 1,
		SetId = "ThunderTempo",
		BaseStat = 35,
		EffectId = "Eff_Neck_StormWire",
		Description = "A direct Crit grants 14% Haste for 3s. Cooldown 5s.",
	},
	{
		EquipId = "Relic_T1_StormCell",
		Name = "Storm Cell",
		Slot = "Relic",
		Tier = 1,
		SetId = "ThunderTempo",
		BaseStat = 30,
		EffectId = "Eff_Relic_StormCell",
		Description = "Reduce the charge threshold by 1 hit (min 3).",
	},
	-- Tier 2: Obsidian Aegis
	{
		EquipId = "Wep_T2_MythrilCleaver",
		Name = "Mythril Soul Cleaver",
		Slot = "Weapon",
		Tier = 2,
		SetId = "ObsidianAegis",
		BaseStat = 155,
		EffectId = "Eff_Wep_MythrilCleaver",
		Description = "Reflect 12% of direct melee HP damage, capped at 0.7x per hit.",
	},
	{
		EquipId = "Neck_T2_MythrilPendant",
		Name = "Mythril Spirit Pendant",
		Slot = "Necklace",
		Tier = 2,
		SetId = "ObsidianAegis",
		BaseStat = 120,
		EffectId = "Eff_Neck_MythrilPendant",
		Description = "Start with a 12% Max HP Shield for 7s.",
	},
	{
		EquipId = "Relic_T2_Bastion",
		Name = "Bastion Seal",
		Slot = "Relic",
		Tier = 2,
		SetId = "ObsidianAegis",
		BaseStat = 95,
		EffectId = "Eff_Relic_Bastion",
		Description = "Shorten incoming hard control by 25%.",
	},
	-- Tier 2: Cursed Executioner
	{
		EquipId = "Wep_T2_GraveEdge",
		Name = "Grave Edge",
		Slot = "Weapon",
		Tier = 2,
		SetId = "CursedExecutioner",
		BaseStat = 155,
		EffectId = "Eff_Wep_GraveEdge",
		Description = "A direct hit below 25% target HP adds 1.5x true damage, 0.6x against bosses. Cooldown 5s.",
	},
	{
		EquipId = "Neck_T2_AshFang",
		Name = "Ash Fang",
		Slot = "Necklace",
		Tier = 2,
		SetId = "CursedExecutioner",
		BaseStat = 120,
		EffectId = "Eff_Neck_AshFang",
		Description = "A direct Crit applies Burn for 4s. Cooldown 2s.",
	},
	{
		EquipId = "Relic_T2_BlackSigil",
		Name = "Black Sigil",
		Slot = "Relic",
		Tier = 2,
		SetId = "CursedExecutioner",
		BaseStat = 95,
		EffectId = "Eff_Relic_BlackSigil",
		Description = "The first hit of each skill applies 22% ArmorShred for 5s.",
	},
	-- Tier 3: Celestial Sovereign
	{
		EquipId = "Wep_T3_CelestialEdge",
		Name = "Celestial Void Edge",
		Slot = "Weapon",
		Tier = 3,
		SetId = "CelestialSovereign",
		BaseStat = 420,
		EffectId = "Eff_Wep_CelestialEdge",
		Description = "Direct hits deal 18% more damage to bosses.",
	},
	{
		EquipId = "Neck_T3_VoidHeart",
		Name = "Void Sovereign Heart",
		Slot = "Necklace",
		Tier = 3,
		SetId = "CelestialSovereign",
		BaseStat = 320,
		EffectId = "Eff_Neck_VoidHeart",
		Description = "Taking a boss hit grants 22% DamageReduction for 3s. Cooldown 7s.",
	},
	{
		EquipId = "Relic_T3_StarDial",
		Name = "Star Dial",
		Slot = "Relic",
		Tier = 3,
		SetId = "CelestialSovereign",
		BaseStat = 260,
		EffectId = "Eff_Relic_StarDial",
		Description = "After surviving a boss special, gain 2 charge. Cooldown 6s.",
	},
	-- Tier 3: Dawn Medic
	{
		EquipId = "Wep_T3_SunStaff",
		Name = "Sun Staff",
		Slot = "Weapon",
		Tier = 3,
		SetId = "DawnMedic",
		BaseStat = 420,
		EffectId = "Eff_Wep_SunStaff",
		Description = "Every fourth landed basic heals the weakest ally for 5% of their Max HP.",
	},
	{
		EquipId = "Neck_T3_Halo",
		Name = "Solar Halo",
		Slot = "Necklace",
		Tier = 3,
		SetId = "DawnMedic",
		BaseStat = 320,
		EffectId = "Eff_Neck_Halo",
		Description = "First crossing below 35% HP gives wearer and weakest other ally a 12% Max HP Shield for 5s.",
	},
	{
		EquipId = "Relic_T3_Daybreak",
		Name = "Daybreak Lens",
		Slot = "Relic",
		Tier = 3,
		SetId = "DawnMedic",
		BaseStat = 260,
		EffectId = "Eff_Relic_Daybreak",
		Description = "Every 8s cleanse one debuff from the weakest debuffed ally and heal them for 6% Max HP.",
	},
}

local SETS_MAP: { [SetId]: EquipmentSetSpec } = {
	CrimsonVampire = {
		SetId = "CrimsonVampire",
		Name = "Crimson Vampire",
		Tier = 1,
		ItemIds = table.freeze({ "Wep_T1_IronBlade", "Neck_T1_CopperCharm", "Relic_T1_BloodVial" }),
		TwoPieceDesc = "Heal for 5% of direct HP damage against bleeding targets.",
		ThreePieceDesc = "Convert 50% of overheal into a 5s Shield, up to 12% Max HP. Refresh at most once per second.",
	},
	ThunderTempo = {
		SetId = "ThunderTempo",
		Name = "Thunder Tempo",
		Tier = 1,
		ItemIds = table.freeze({ "Wep_T1_SparkRod", "Neck_T1_StormWire", "Relic_T1_StormCell" }),
		TwoPieceDesc = "Open with 1 charge and 10% Haste for 4s.",
		ThreePieceDesc = "Every fourth landed basic chains 0.7x to two other enemies within 13 studs, once per 3s.",
	},
	ObsidianAegis = {
		SetId = "ObsidianAegis",
		Name = "Obsidian Aegis",
		Tier = 2,
		ItemIds = table.freeze({ "Wep_T2_MythrilCleaver", "Neck_T2_MythrilPendant", "Relic_T2_Bastion" }),
		TwoPieceDesc = "Start with a 10% Max HP Shield for 8s.",
		ThreePieceDesc = "When the last Shield breaks from damage, Taunt within 13 studs for 1s and gain 25% DamageReduction for 3s. Cooldown 10s.",
	},
	CursedExecutioner = {
		SetId = "CursedExecutioner",
		Name = "Cursed Executioner",
		Tier = 2,
		ItemIds = table.freeze({ "Wep_T2_GraveEdge", "Neck_T2_AshFang", "Relic_T2_BlackSigil" }),
		TwoPieceDesc = "Deal 12% more direct damage to marked or shredded enemies.",
		ThreePieceDesc = "A kill transfers a normal Mark for 5s to the nearest enemy within 18 studs and grants 2 charge. Cooldown 5s.",
	},
	CelestialSovereign = {
		SetId = "CelestialSovereign",
		Name = "Celestial Sovereign",
		Tier = 3,
		ItemIds = table.freeze({ "Wep_T3_CelestialEdge", "Neck_T3_VoidHeart", "Relic_T3_StarDial" }),
		TwoPieceDesc = "Deal 15% more direct damage to bosses.",
		ThreePieceDesc = "Upon a boss telegraph, Shield allies on threatened cells for 9% of their Max HP for 3s. Team cooldown 9s.",
	},
	DawnMedic = {
		SetId = "DawnMedic",
		Name = "Dawn Medic",
		Tier = 3,
		ItemIds = table.freeze({ "Wep_T3_SunStaff", "Neck_T3_Halo", "Relic_T3_Daybreak" }),
		TwoPieceDesc = "Heal and Shield others for 12% more.",
		ThreePieceDesc = "Each skill's first ally heal also cleanses one debuff from the weakest healed ally and grants them 20% Haste for 4s. Cooldown 6s.",
	},
}

local ITEMS_BY_ID: { [string]: EquipmentTemplate } = {}
for _, item in ITEMS_LIST do
	ITEMS_BY_ID[item.EquipId] = item
	table.freeze(item)
end
table.freeze(ITEMS_BY_ID)
table.freeze(ITEMS_LIST)

for _, spec in SETS_MAP do
	table.freeze(spec)
end
table.freeze(SETS_MAP)

local RELIC_EXTRA_MATERIALS: { [number]: { MaterialId: string, Count: number } } = {
	[1] = { MaterialId = "SaiyanCore", Count = 1 },
	[2] = { MaterialId = "HakiCrystal", Count = 1 },
	[3] = { MaterialId = "CursedFinger", Count = 1 },
}

local BOSS_CONSUMABLE_DROPS: { [number]: { BossConsumableDrop } } = {
	[15] = {
		{ ItemId = "LuckPotion_30m", Count = 1 },
		{ ItemId = "StatRerollCrystal", Count = 1 },
	},
	[30] = {
		{ ItemId = "DamagePotion_30m", Count = 1 },
		{ ItemId = "ForgeProtectionScroll", Count = 1 },
	},
	[45] = {
		{ ItemId = "CoinPotion_30m", Count = 1 },
		{ ItemId = "StatRerollCrystal", Count = 1 },
	},
	[60] = {
		{ ItemId = "ForgeProtectionScroll", Count = 1 },
		{ ItemId = "PotentialScroll", Count = 1 },
	},
}

local BOSS_RELIC_DROPS: { [number]: BossRelicDropConfig } = {
	[15] = { Chance = 0.10, Tier = 1, RelicIds = { "Relic_T1_BloodVial", "Relic_T1_StormCell" } },
	[30] = { Chance = 0.15, Tier = 2, RelicIds = { "Relic_T2_Bastion", "Relic_T2_BlackSigil" } },
	[45] = { Chance = 0.20, Tier = 3, RelicIds = { "Relic_T3_StarDial", "Relic_T3_Daybreak" } },
	[60] = { Chance = 0.30, Tier = 3, RelicIds = { "Relic_T3_StarDial", "Relic_T3_Daybreak" } },
}

for _, v in RELIC_EXTRA_MATERIALS do
	table.freeze(v)
end
table.freeze(RELIC_EXTRA_MATERIALS)
for _, list in BOSS_CONSUMABLE_DROPS do
	for _, entry in list do
		table.freeze(entry)
	end
	table.freeze(list)
end
table.freeze(BOSS_CONSUMABLE_DROPS)
for _, cfg in BOSS_RELIC_DROPS do
	table.freeze(cfg.RelicIds)
	table.freeze(cfg)
end
table.freeze(BOSS_RELIC_DROPS)

local EquipmentCatalog = {}

EquipmentCatalog.Items = ITEMS_BY_ID
EquipmentCatalog.ItemList = ITEMS_LIST
EquipmentCatalog.Sets = SETS_MAP

function EquipmentCatalog.GetItem(equipId: string): EquipmentTemplate?
	return ITEMS_BY_ID[equipId]
end

function EquipmentCatalog.GetSet(setId: SetId): EquipmentSetSpec?
	return SETS_MAP[setId]
end

function EquipmentCatalog.GetByTierAndSlot(tier: number, slot: EquipmentSlot): { EquipmentTemplate }
	local out: { EquipmentTemplate } = {}
	for _, item in ITEMS_LIST do
		if item.Tier == tier and item.Slot == slot then
			table.insert(out, item)
		end
	end
	table.sort(out, function(a: EquipmentTemplate, b: EquipmentTemplate): boolean
		return a.EquipId < b.EquipId
	end)
	return out
end

function EquipmentCatalog.GetRelicsByTier(tier: number): { string }
	local out: { string } = {}
	for _, item in ITEMS_LIST do
		if item.Tier == tier and item.Slot == "Relic" then
			table.insert(out, item.EquipId)
		end
	end
	table.sort(out)
	return out
end

function EquipmentCatalog.GetRelicExtraMaterial(tier: number): { MaterialId: string, Count: number }?
	return RELIC_EXTRA_MATERIALS[tier]
end

function EquipmentCatalog.GetBossConsumableDrops(floor: number): { BossConsumableDrop }
	return BOSS_CONSUMABLE_DROPS[floor] or {}
end

function EquipmentCatalog.GetBossRelicDropConfig(floor: number): BossRelicDropConfig?
	return BOSS_RELIC_DROPS[floor]
end

return table.freeze(EquipmentCatalog)
