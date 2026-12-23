--!strict
-- 25 Tactical Unit Traits across 5 tiers (Common -> Mythical).
-- Roll rule: 97% single trait, 3% double distinct traits, NO pity.
-- Pure CLI-compatible (no Roblox service calls).

export type TraitRarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythical"
export type TraitElement = "Neutral" | "Fire" | "Ice" | "Lightning" | "Venom" | "Void" | "Astral"

export type TraitStatMods = {
	DamagePct: number?,
	HPPct: number?,
	SpeedPct: number?,
	CritRate: number?,
	CritDamage: number?,
	ArmorFlat: number?,
	ControlResist: number?,
	StartCharge: number?,
	ThresholdDelta: number?,
}

export type TraitDef = {
	Id: string,
	Name: string,
	Rarity: TraitRarity,
	Weight: number, -- Out of 1000 total weight (exact probability = Weight / TotalWeight)
	Element: TraitElement,
	IconKey: string,
	ShortTag: string,
	Description: string,
	StatMods: TraitStatMods,
}

local TraitCatalog = {}

TraitCatalog.MAX_SLOTS = 2
TraitCatalog.DOUBLE_TRAIT_CHANCE = 0.03 -- 3% double trait, 97% single trait
TraitCatalog.REROLL_MATERIAL_ID = "TraitShard"
TraitCatalog.REROLL_COST = 1

TraitCatalog.RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythical" } :: { TraitRarity }

TraitCatalog.DefaultLockPrefs = {
	Legendary = true,
	Mythical = true,
} :: { [string]: boolean }

TraitCatalog.RarityColors = {
	Common = Color3.fromRGB(168, 178, 194),
	Rare = Color3.fromRGB(72, 168, 255),
	Epic = Color3.fromRGB(182, 92, 255),
	Legendary = Color3.fromRGB(255, 196, 56),
	Mythical = Color3.fromRGB(255, 72, 134),
} :: { [TraitRarity]: Color3 }

TraitCatalog.ElementColors = {
	Neutral = Color3.fromRGB(190, 200, 214),
	Fire = Color3.fromRGB(255, 118, 48),
	Ice = Color3.fromRGB(92, 214, 255),
	Lightning = Color3.fromRGB(255, 224, 72),
	Venom = Color3.fromRGB(108, 228, 118),
	Void = Color3.fromRGB(168, 86, 255),
	Astral = Color3.fromRGB(255, 212, 112),
} :: { [TraitElement]: Color3 }

local TRAIT_LIST: { TraitDef } = {
	-- Common (6 traits, weight 80 each = 48.0%)
	{
		Id = "Ironclad",
		Name = "Ironclad",
		Rarity = "Common",
		Weight = 80,
		Element = "Neutral",
		IconKey = "Trait_Ironclad",
		ShortTag = "+10% HP | Opening Shield",
		Description = "+10% Max HP. Starts combat with a 10% Max HP Shield for 8s.",
		StatMods = { HPPct = 0.10 },
	},
	{
		Id = "Quickdraw",
		Name = "Quickdraw",
		Rarity = "Common",
		Weight = 80,
		Element = "Neutral",
		IconKey = "Trait_Quickdraw",
		ShortTag = "+8% SPD | +2 Start Charge",
		Description = "+8% Speed. Begins every fight with +2 Skill Charge.",
		StatMods = { SpeedPct = 0.08, StartCharge = 2 },
	},
	{
		Id = "VanguardGrit",
		Name = "Vanguard Grit",
		Rarity = "Common",
		Weight = 80,
		Element = "Neutral",
		IconKey = "Trait_VanguardGrit",
		ShortTag = "+12% HP | Opening Taunt",
		Description = "+12% Max HP, +12 Armor. Taunts nearest foe for 4s on battle start.",
		StatMods = { HPPct = 0.12, ArmorFlat = 12 },
	},
	{
		Id = "Sharpshooter",
		Name = "Sharpshooter",
		Rarity = "Common",
		Weight = 80,
		Element = "Neutral",
		IconKey = "Trait_Sharpshooter",
		ShortTag = "+10% DMG | Long-Range Bonus",
		Description = "+10% DMG, +8% Crit. Deals +12% extra damage to targets over 10 studs away.",
		StatMods = { DamagePct = 0.10, CritRate = 0.08 },
	},
	{
		Id = "Swiftfoot",
		Name = "Swiftfoot",
		Rarity = "Common",
		Weight = 80,
		Element = "Lightning",
		IconKey = "Trait_Swiftfoot",
		ShortTag = "+16% SPD | Rhythm Haste",
		Description = "+16% Speed. Every 4th basic attack grants +12% Haste for 3s.",
		StatMods = { SpeedPct = 0.16 },
	},
	{
		Id = "Leechfang",
		Name = "Leechfang",
		Rarity = "Common",
		Weight = 80,
		Element = "Venom",
		IconKey = "Trait_Leechfang",
		ShortTag = "+6% DMG | 8% Lifesteal",
		Description = "+6% DMG. Basic attacks heal for 8% of direct HP damage dealt.",
		StatMods = { DamagePct = 0.06 },
	},

	-- Rare (6 traits, weight 50 each = 30.0%)
	{
		Id = "Pyromancer",
		Name = "Pyromancer",
		Rarity = "Rare",
		Weight = 50,
		Element = "Fire",
		IconKey = "Trait_Pyromancer",
		ShortTag = "Fire | Burn +18% vs Burning",
		Description = "+10% DMG. Every 3rd basic applies Burn (3.5s); +18% DMG vs burning foes.",
		StatMods = { DamagePct = 0.10 },
	},
	{
		Id = "Frostbite",
		Name = "Frostbite",
		Rarity = "Rare",
		Weight = 50,
		Element = "Ice",
		IconKey = "Trait_Frostbite",
		ShortTag = "Ice | Slow & Freeze Proc",
		Description = "+8% HP, +6% DMG. Every 4th basic applies Slow (3s) with 25% Freeze (1.2s).",
		StatMods = { HPPct = 0.08, DamagePct = 0.06 },
	},
	{
		Id = "Voltstep",
		Name = "Voltstep",
		Rarity = "Rare",
		Weight = 50,
		Element = "Lightning",
		IconKey = "Trait_Voltstep",
		ShortTag = "Lightning | Chain Arc",
		Description = "+10% SPD, +5% Crit. Every 3rd hit arcs lightning to another foe for 45% ATK.",
		StatMods = { SpeedPct = 0.10, CritRate = 0.05 },
	},
	{
		Id = "Venomblade",
		Name = "Venomblade",
		Rarity = "Rare",
		Weight = 50,
		Element = "Venom",
		IconKey = "Trait_Venomblade",
		ShortTag = "Venom | Bleed & Anti-Heal",
		Description = "+8% DMG, +6% SPD. Hits inflict Bleed (3s) and Anti-Heal (4s) (4s CD).",
		StatMods = { DamagePct = 0.08, SpeedPct = 0.06 },
	},
	{
		Id = "Sunderer",
		Name = "Sunderer",
		Rarity = "Rare",
		Weight = 50,
		Element = "Void",
		IconKey = "Trait_Sunderer",
		ShortTag = "Void | Armor Shred",
		Description = "+12% DMG. Skills and every 3rd basic apply Armor Shred for 5s.",
		StatMods = { DamagePct = 0.12 },
	},
	{
		Id = "AegisWeaver",
		Name = "Aegis Weaver",
		Rarity = "Rare",
		Weight = 50,
		Element = "Astral",
		IconKey = "Trait_AegisWeaver",
		ShortTag = "Astral | Ally Heal & Shield",
		Description = "+12% HP. Casting Ultimate heals & shields the lowest-HP ally for 10% Max HP.",
		StatMods = { HPPct = 0.12 },
	},

	-- Epic (5 traits, weight 30 each = 15.0%)
	{
		Id = "GlassCannon",
		Name = "Glass Cannon",
		Rarity = "Epic",
		Weight = 30,
		Element = "Fire",
		IconKey = "Trait_GlassCannon",
		ShortTag = "+42% DMG | -18% HP",
		Description = "+42% DMG, +12% Crit Rate, but -18% Max HP. High-risk burst specialist.",
		StatMods = { DamagePct = 0.42, CritRate = 0.12, HPPct = -0.18 },
	},
	{
		Id = "Executioner",
		Name = "Executioner",
		Rarity = "Epic",
		Weight = 30,
		Element = "Void",
		IconKey = "Trait_Executioner",
		ShortTag = "Execute <30% HP | +2 Charge",
		Description = "+14% DMG. +35% DMG vs targets below 30% HP; scoring a kill grants +2 Charge.",
		StatMods = { DamagePct = 0.14 },
	},
	{
		Id = "Berserker",
		Name = "Berserker",
		Rarity = "Epic",
		Weight = 30,
		Element = "Fire",
		IconKey = "Trait_Berserker",
		ShortTag = "Low HP -> Up to +45% DMG",
		Description = "+10% HP. Missing HP grants up to +45% DMG and +25% Haste dynamically.",
		StatMods = { HPPct = 0.10 },
	},
	{
		Id = "Tactician",
		Name = "Tactician",
		Rarity = "Epic",
		Weight = 30,
		Element = "Astral",
		IconKey = "Trait_Tactician",
		ShortTag = "Adjacent Ally Aura",
		Description = "+10% HP, +10% SPD. Grants adjacent allies (<=8 studs) Shield & Haste at start.",
		StatMods = { HPPct = 0.10, SpeedPct = 0.10 },
	},
	{
		Id = "Opportunist",
		Name = "Opportunist",
		Rarity = "Epic",
		Weight = 30,
		Element = "Venom",
		IconKey = "Trait_Opportunist",
		ShortTag = "+28% DMG vs Debuffed",
		Description = "+12% Crit, +25% Crit DMG. Deals +28% bonus damage against debuffed enemies.",
		StatMods = { CritRate = 0.12, CritDamage = 0.25 },
	},

	-- Legendary (5 traits, weight 11 each = 5.5%)
	{
		Id = "ChronoEcho",
		Name = "Chrono Echo",
		Rarity = "Legendary",
		Weight = 11,
		Element = "Astral",
		IconKey = "Trait_ChronoEcho",
		ShortTag = "30% Skill Echo & Refund",
		Description = "+14% SPD, +12% DMG. Ultimates have 30% chance to trigger a 55% ATK echo & +2 Charge.",
		StatMods = { SpeedPct = 0.14, DamagePct = 0.12, ThresholdDelta = -1 },
	},
	{
		Id = "SoulHarvester",
		Name = "Soul Harvester",
		Rarity = "Legendary",
		Weight = 11,
		Element = "Void",
		IconKey = "Trait_SoulHarvester",
		ShortTag = "Kill Stacker (+60% Max)",
		Description = "+14% DMG, +10% HP. Each kill grants +12% battle DMG (max 5 stacks) & 15% heal.",
		StatMods = { DamagePct = 0.14, HPPct = 0.10 },
	},
	{
		Id = "Thunderlord",
		Name = "Thunderlord",
		Rarity = "Legendary",
		Weight = 11,
		Element = "Lightning",
		IconKey = "Trait_Thunderlord",
		ShortTag = "Crit Lightning AoE",
		Description = "+22% SPD, +14% Crit. Crits summon 60% ATK AoE lightning + 15% Haste (3s CD).",
		StatMods = { SpeedPct = 0.22, CritRate = 0.14 },
	},
	{
		Id = "GlacierFortress",
		Name = "Glacier Fortress",
		Rarity = "Legendary",
		Weight = 11,
		Element = "Ice",
		IconKey = "Trait_GlacierFortress",
		ShortTag = "Tank Reflect Freeze",
		Description = "+28% HP, +20 Armor, +25% CC Resist. Attackers are Slowed & periodically Frozen.",
		StatMods = { HPPct = 0.28, ArmorFlat = 20, ControlResist = 0.25 },
	},
	{
		Id = "BloodMonarch",
		Name = "Blood Monarch",
		Rarity = "Legendary",
		Weight = 11,
		Element = "Venom",
		IconKey = "Trait_BloodMonarch",
		ShortTag = "14% Omnivamp -> Shield",
		Description = "+20% DMG, +15% HP. Heals 14% of all damage dealt; overheal converts to Shield.",
		StatMods = { DamagePct = 0.20, HPPct = 0.15 },
	},

	-- Mythical (3 traits, weight 5 each = 1.5%)
	{
		Id = "AstralSovereign",
		Name = "Astral Sovereign",
		Rarity = "Mythical",
		Weight = 5,
		Element = "Astral",
		IconKey = "Trait_AstralSovereign",
		ShortTag = "All Stats | Cosmic Nova",
		Description = "+32% DMG, +25% HP, +18% SPD, +15% Crit. Unleashes 85% ATK Cosmic Nova every 6s.",
		StatMods = { DamagePct = 0.32, HPPct = 0.25, SpeedPct = 0.18, CritRate = 0.15 },
	},
	{
		Id = "DomainBreaker",
		Name = "Domain Breaker",
		Rarity = "Mythical",
		Weight = 5,
		Element = "Void",
		IconKey = "Trait_DomainBreaker",
		ShortTag = "Ignore Shield/DR | +30% Boss",
		Description = "+35% DMG, +30% Crit DMG. Bypasses Shields & DR; deals +30% bonus DMG to Bosses.",
		StatMods = { DamagePct = 0.35, CritDamage = 0.30 },
	},
	{
		Id = "ImmortalPhoenix",
		Name = "Immortal Phoenix",
		Rarity = "Mythical",
		Weight = 5,
		Element = "Fire",
		IconKey = "Trait_ImmortalPhoenix",
		ShortTag = "Cheat-Death Revive + Burn",
		Description = "+26% DMG, +22% HP. Revives once per fight at 55% HP, 2s Invulnerable, full Charge.",
		StatMods = { DamagePct = 0.26, HPPct = 0.22 },
	},
}

local BY_ID: { [string]: TraitDef } = {}
local TOTAL_WEIGHT = 0
for _, def in ipairs(TRAIT_LIST) do
	BY_ID[def.Id] = def
	TOTAL_WEIGHT += def.Weight
end

TraitCatalog.List = TRAIT_LIST
TraitCatalog.ById = BY_ID
TraitCatalog.TotalWeight = TOTAL_WEIGHT

function TraitCatalog.Get(traitId: string?): TraitDef?
	if type(traitId) ~= "string" then
		return nil
	end
	return BY_ID[traitId]
end

function TraitCatalog.GetDropChancePct(traitId: string): number
	local def = BY_ID[traitId]
	if not def or TOTAL_WEIGHT <= 0 then
		return 0
	end
	return (def.Weight / TOTAL_WEIGHT) * 100
end

function TraitCatalog.GetDefaultLockPrefs(): { [string]: boolean }
	return table.clone(TraitCatalog.DefaultLockPrefs)
end

function TraitCatalog.IsProtected(traits: { string }?, lockPrefs: { [string]: boolean }?): (boolean, { string })
	local prefs = lockPrefs or TraitCatalog.DefaultLockPrefs
	local matched: { string } = {}
	if type(traits) ~= "table" then
		return false, matched
	end
	for _, traitId in ipairs(traits) do
		local def = BY_ID[traitId]
		if def then
			if prefs[def.Id] == true or prefs[def.Rarity] == true then
				table.insert(matched, def.Id)
			end
		end
	end
	return #matched > 0, matched
end

local function pickWeighted(rngFn: () -> number, excludeId: string?): TraitDef
	local poolWeight = 0
	for _, def in ipairs(TRAIT_LIST) do
		if def.Id ~= excludeId then
			poolWeight += def.Weight
		end
	end
	local roll = rngFn() * poolWeight
	local acc = 0
	for _, def in ipairs(TRAIT_LIST) do
		if def.Id ~= excludeId then
			acc += def.Weight
			if roll < acc then
				return def
			end
		end
	end
	for i = #TRAIT_LIST, 1, -1 do
		if TRAIT_LIST[i].Id ~= excludeId then
			return TRAIT_LIST[i]
		end
	end
	return TRAIT_LIST[1]
end

-- Deterministic-injectable roll helper (97% 1 trait, 3% 2 distinct traits, zero pity).
function TraitCatalog.RollTraits(rngFn: (() -> number)?): ({ string }, boolean)
	local nextRand: () -> number = rngFn or function(): number
		return math.random()
	end
	local first = pickWeighted(nextRand, nil)
	local isDouble = nextRand() < TraitCatalog.DOUBLE_TRAIT_CHANCE
	if isDouble then
		local second = pickWeighted(nextRand, first.Id)
		return { first.Id, second.Id }, true
	end
	return { first.Id }, false
end

return TraitCatalog
