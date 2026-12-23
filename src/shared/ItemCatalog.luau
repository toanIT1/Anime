--!strict

export type ItemCategory = "Ore" | "Alloy" | "Hammer" | "Core" | "Reagent" | "Consumable" | "Trait" | "Tactical" | "Crate"
export type ItemRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythical"
export type CraftCategory = "AlloysHammers" | "EvoSoul" | "Alchemy" | "TraitFusion" | "TacticalCrates"
export type ItemDef = {
	Id: string, Name: string, Category: ItemCategory, Rarity: ItemRarity,
	IconKey: string, Description: string, Sources: { string }, UsedIn: { string },
	IsUsable: boolean?, StackMax: number?,
}
export type CraftIngredient = { ItemId: string, Count: number }
export type CraftRecipe = {
	Id: string, Category: CraftCategory, Name: string, ResultItemId: string, ResultCount: number,
	TowerCoinCost: number, Ingredients: { CraftIngredient }, RequiredFloor: number?, Description: string,
}

local ItemCatalog = {}
local items: { ItemDef } = {}
local byId: { [string]: ItemDef } = {}
local recipes: { CraftRecipe } = {}
local recipesById: { [string]: CraftRecipe } = {}

ItemCatalog.Items = items
ItemCatalog.ById = byId
ItemCatalog.Recipes = recipes
ItemCatalog.RecipesById = recipesById
ItemCatalog.CategoryOrder = { "AlloysHammers", "EvoSoul", "Alchemy", "TraitFusion", "TacticalCrates" } :: { CraftCategory }
ItemCatalog.CategoryLabels = {
	AlloysHammers = "Alloys & Hammers",
	EvoSoul = "Evo & Soul",
	Alchemy = "Alchemy & Scrolls",
	TraitFusion = "Trait Fusion",
	TacticalCrates = "Tactical & Crates",
}
ItemCatalog.RarityColors = {
	Common = "#CBD5E1", Uncommon = "#4ADE80", Rare = "#60A5FA",
	Epic = "#C084FC", Legendary = "#FBBF24", Mythical = "#FB7185",
}

local function item(
	id: string, name: string, category: ItemCategory, rarity: ItemRarity,
	description: string, sources: { string }, features: { string }?, usable: boolean?
)
	local def: ItemDef = {
		Id = id, Name = name, Category = category, Rarity = rarity, IconKey = "Item_" .. id,
		Description = description, Sources = sources, UsedIn = features or {}, IsUsable = usable,
	}
	table.insert(items, def)
	byId[id] = def
end


item("CopperOre", "Copper Ore", "Ore", "Common",
	"Base metal for steel and forge upgrades.", { "Mine", "Tower Chapter 1", "Raid 1" }, { "Equipment Crafting", "Enhancement" })
item("IronOre", "Iron Ore", "Ore", "Common",
	"Strengthens steel and early equipment.", { "Mine", "Tower Chapter 1", "Raid 2" }, { "Equipment Crafting", "Enhancement" })
item("MythrilOre", "Mythril Ore", "Ore", "Rare",
	"Light metal for refined alloys.", { "Mine", "Tower Chapter 2", "Raid 3" }, { "Equipment Crafting", "Enhancement" })
item("CobaltOre", "Cobalt Ore", "Ore", "Rare",
	"Stabilizes molten mythril.", { "Mine", "Tower Chapter 2", "Raid 4" }, { "Equipment Crafting", "Enhancement" })
item("CelestialOre", "Celestial Ore", "Ore", "Epic",
	"Star metal for void forging.", { "Mine", "Tower Chapter 3", "Raid 5" }, { "Equipment Crafting", "Enhancement" })
item("VoidCrystal", "Void Crystal", "Ore", "Legendary",
	"Binds void energy to celestial metal.", { "Mine", "Tower Chapter 3", "Raid 6" }, { "Equipment Crafting", "Enhancement" })

item("SteelIngot", "Steel Ingot", "Alloy", "Uncommon",
	"Refined steel for tools and catalysts.", { "Craft" })
item("MythrilAlloy", "Mythril Alloy", "Alloy", "Rare",
	"Reinforced mythril for advanced crafts.", { "Craft" })
item("VoidCoreIngot", "Void Core Ingot", "Alloy", "Epic",
	"Dense alloy for astral tools and relic crates.", { "Craft" })

item("IronHammer", "Iron Hammer", "Hammer", "Uncommon",
	"Grants +10% Forge success.", { "Craft" }, { "Forge" })
item("MasterHammer", "Master Hammer", "Hammer", "Epic",
	"Grants +20% Forge success.", { "Craft" }, { "Forge" })
item("AstralHammer", "Astral Hammer", "Hammer", "Mythical",
	"Grants +35% Forge success.", { "Craft" }, { "Forge" })

item("SaiyanCore", "Saiyan Core", "Core", "Rare",
	"Powers warrior evolution.", { "Tower - Iron Comet", "Raid 7" }, { "Evolution", "Relic Crafting" })
item("HakiCrystal", "Haki Crystal", "Core", "Rare",
	"Channels willpower into evolution.", { "Tower - Tide Marshal", "Raid 8" }, { "Evolution", "Relic Crafting" })
item("CursedFinger", "Cursed Finger", "Core", "Epic",
	"Stores cursed energy for evolution.", { "Tower - Veil Keeper", "Tower - Star Eater", "Raid 9" }, { "Evolution", "Relic Crafting" })
item("AstralFragment", "Astral Fragment", "Core", "Legendary",
	"A shard of starlight for rare crafts.", { "Raid 10", "Daily Raid" })
item("SoulEssence", "Soul Essence", "Core", "Uncommon",
	"Feeds Soul Tower progression.", { "Craft" }, { "Soul Tower" })
item("GrandSoulCrystal", "Grand Soul Crystal", "Core", "Epic",
	"Concentrated essence for advanced soul upgrades.", { "Craft" }, { "Soul Tower" })
item("AwakenedCore", "Awakened Core", "Core", "Epic",
	"Combines warrior energy and willpower.", { "Craft" }, { "Evolution" })
item("MultiverseCatalyst", "Multiverse Catalyst", "Core", "Mythical",
	"Unlocks advanced unit evolution.", { "Craft" }, { "Evolution" })

item("BlazeHerb", "Blaze Herb", "Reagent", "Common",
	"A fiery herb for damage brews.", { "Tower Chapter 1", "Raid 1" })
item("FrostCrystal", "Frost Crystal", "Reagent", "Uncommon",
	"Cooling reagent for elixirs and scrolls.", { "Tower Chapter 2", "Raid 2" })
item("AetherDust", "Aether Dust", "Reagent", "Rare",
	"Catalyzes potions and trait fusion.", { "Tower Chapter 3", "Raid 3", "Daily Raid" })
item("LuckyClover", "Lucky Clover", "Reagent", "Rare",
	"Improves luck and coin brews.", { "Tower Chapter 1", "Raid 4" })
item("BossEssence", "Boss Essence", "Reagent", "Epic",
	"Concentrated boss energy for advanced crafts.", { "Daily Raid", "Raid 10" })
item("TraitDust", "Trait Dust", "Reagent", "Rare",
	"Fuse into shards for trait rerolls.", { "Daily Raid", "Raid 5" })

item("TraitShard", "Trait Shard", "Trait", "Legendary",
	"Spend to reroll a unit trait.", { "Craft", "Daily Raid" }, { "Trait Reroll" })

item("LuckPotion_30m", "Luck Potion (30m)", "Consumable", "Rare",
	"Boosts luck for 30 minutes.", { "Craft" }, { "Luck Boost" }, true)
item("DamagePotion_30m", "Damage Potion (30m)", "Consumable", "Rare",
	"Boosts damage for 30 minutes.", { "Craft" }, { "Damage Boost" }, true)
item("CoinPotion_30m", "Coin Potion (30m)", "Consumable", "Rare",
	"Boosts coin earnings for 30 minutes.", { "Craft" }, { "Coin Boost" }, true)
item("SwiftnessElixir_30m", "Swiftness Elixir (30m)", "Consumable", "Epic",
	"Boosts speed for 30 minutes.", { "Craft" }, { "Speed Boost" }, true)
item("BossSlayerTonic_30m", "Boss Slayer Tonic (30m)", "Consumable", "Epic",
	"Boosts damage against bosses for 30 minutes.", { "Craft" }, { "Boss Damage Boost" }, true)
item("ForgeProtectionScroll", "Forge Protection Scroll", "Consumable", "Epic",
	"Protects equipment during enhancement.", { "Craft" }, { "Forge" }, true)
item("StatRerollCrystal", "Stat Reroll Crystal", "Consumable", "Epic",
	"Rerolls unit stats.", { "Craft" }, { "Stat Reroll" }, true)
item("PotentialScroll", "Potential Scroll", "Consumable", "Legendary",
	"Improves a unit's potential.", { "Craft" }, { "Unit Potential" }, true)

item("BattleDropPack_Fire", "Battle Drop Pack Fire", "Tactical", "Uncommon",
	"Adds three Inferno drops.", { "Craft" }, { "Battle Supply" }, true)
item("BattleDropPack_Frost", "Battle Drop Pack Frost", "Tactical", "Uncommon",
	"Adds three Glacier drops.", { "Craft" }, { "Battle Supply" }, true)
item("BattleDropPack_Storm", "Battle Drop Pack Storm", "Tactical", "Rare",
	"Adds three Storm Energy drops.", { "Craft" }, { "Battle Supply" }, true)
item("RelicBlueprint", "Relic Blueprint", "Tactical", "Legendary",
	"Plans for assembling a boss relic crate.", { "Craft" })

item("ChapterSupplyCrate", "Chapter Supply Crate", "Crate", "Rare",
	"Open for chapter supplies.", { "Tower Chapter 1", "Tower Chapter 2", "Tower Chapter 3" }, { "Open Crate" }, true)
item("BossRelicCrate", "Boss Relic Crate", "Crate", "Legendary",
	"Open for boss relic rewards.", { "Craft" }, { "Open Crate" }, true)

local function ingredient(id: string, count: number): CraftIngredient
	return { ItemId = id, Count = count }
end

local function craft(
	category: CraftCategory, id: string, result: string, count: number,
	cost: number, ingredients: { CraftIngredient }
)
	local output = byId[result]
	local recipe: CraftRecipe = {
		Id = id, Category = category, Name = output.Name .. (if count > 1 then " x" .. count else ""),
		ResultItemId = result, ResultCount = count, TowerCoinCost = cost, Ingredients = ingredients,
		Description = output.Description,
	}
	table.insert(recipes, recipe)
	recipesById[id] = recipe
	for _, input in ingredients do
		table.insert(byId[input.ItemId].UsedIn, id)
	end
end

craft("AlloysHammers", "Craft_SteelIngot", "SteelIngot", 1, 600, {
	ingredient("CopperOre", 6), ingredient("IronOre", 4),
})
craft("AlloysHammers", "Craft_MythrilAlloy", "MythrilAlloy", 1, 3500, {
	ingredient("MythrilOre", 6), ingredient("CobaltOre", 4), ingredient("SteelIngot", 1),
})
craft("AlloysHammers", "Craft_VoidCoreIngot", "VoidCoreIngot", 1, 18000, {
	ingredient("CelestialOre", 6), ingredient("VoidCrystal", 4), ingredient("MythrilAlloy", 1),
})
craft("AlloysHammers", "Craft_IronHammer", "IronHammer", 1, 2000, {
	ingredient("SteelIngot", 3),
})
craft("AlloysHammers", "Craft_MasterHammer", "MasterHammer", 1, 12000, {
	ingredient("MythrilAlloy", 3), ingredient("IronHammer", 1),
})
craft("AlloysHammers", "Craft_AstralHammer", "AstralHammer", 1, 45000, {
	ingredient("VoidCoreIngot", 3), ingredient("MasterHammer", 1), ingredient("AstralFragment", 1),
})

craft("EvoSoul", "Craft_SoulEssence", "SoulEssence", 3, 1200, {
	ingredient("SteelIngot", 2), ingredient("BlazeHerb", 2),
})
craft("EvoSoul", "Craft_GrandSoulCrystal", "GrandSoulCrystal", 1, 9500, {
	ingredient("SoulEssence", 5), ingredient("MythrilAlloy", 2), ingredient("BossEssence", 1),
})
craft("EvoSoul", "Craft_AwakenedCore", "AwakenedCore", 1, 15000, {
	ingredient("SaiyanCore", 2), ingredient("HakiCrystal", 2), ingredient("SteelIngot", 2),
})
craft("EvoSoul", "Craft_MultiverseCatalyst", "MultiverseCatalyst", 1, 40000, {
	ingredient("AwakenedCore", 1), ingredient("CursedFinger", 2), ingredient("VoidCoreIngot", 1),
})

craft("Alchemy", "Craft_DamagePotion", "DamagePotion_30m", 1, 2500, {
	ingredient("BlazeHerb", 4), ingredient("AetherDust", 2),
})
craft("Alchemy", "Craft_LuckPotion", "LuckPotion_30m", 1, 2500, {
	ingredient("LuckyClover", 4), ingredient("AetherDust", 2),
})
craft("Alchemy", "Craft_CoinPotion", "CoinPotion_30m", 1, 2000, {
	ingredient("LuckyClover", 3), ingredient("CopperOre", 3),
})
craft("Alchemy", "Craft_SwiftnessElixir", "SwiftnessElixir_30m", 1, 4500, {
	ingredient("FrostCrystal", 4), ingredient("AetherDust", 3),
})
craft("Alchemy", "Craft_BossSlayerTonic", "BossSlayerTonic_30m", 1, 7500, {
	ingredient("BlazeHerb", 3), ingredient("BossEssence", 2), ingredient("SoulEssence", 1),
})
craft("Alchemy", "Craft_ForgeProtectionScroll", "ForgeProtectionScroll", 1, 8000, {
	ingredient("MythrilAlloy", 2), ingredient("FrostCrystal", 3),
})
craft("Alchemy", "Craft_StatRerollCrystal", "StatRerollCrystal", 1, 10000, {
	ingredient("AetherDust", 3), ingredient("BossEssence", 2),
})
craft("Alchemy", "Craft_PotentialScroll", "PotentialScroll", 1, 25000, {
	ingredient("BossEssence", 2), ingredient("AwakenedCore", 1), ingredient("AstralFragment", 1),
})

craft("TraitFusion", "Craft_TraitShard", "TraitShard", 1, 3500, {
	ingredient("TraitDust", 10), ingredient("AetherDust", 3),
})
craft("TraitFusion", "Craft_TraitShardBulk", "TraitShard", 5, 15000, {
	ingredient("TraitDust", 45), ingredient("AetherDust", 12), ingredient("BossEssence", 1),
})

craft("TacticalCrates", "Craft_BattleDropFire", "BattleDropPack_Fire", 1, 1500, {
	ingredient("BlazeHerb", 3), ingredient("CopperOre", 2),
})
craft("TacticalCrates", "Craft_BattleDropFrost", "BattleDropPack_Frost", 1, 1500, {
	ingredient("FrostCrystal", 3), ingredient("IronOre", 2),
})
craft("TacticalCrates", "Craft_BattleDropStorm", "BattleDropPack_Storm", 1, 2200, {
	ingredient("AetherDust", 3), ingredient("SteelIngot", 1),
})
craft("TacticalCrates", "Craft_RelicBlueprint", "RelicBlueprint", 1, 22000, {
	ingredient("MythrilAlloy", 2), ingredient("BossEssence", 2), ingredient("AstralFragment", 1),
})
craft("TacticalCrates", "Craft_BossRelicCrate", "BossRelicCrate", 1, 30000, {
	ingredient("RelicBlueprint", 1), ingredient("VoidCoreIngot", 2),
})

function ItemCatalog.Get(itemId: string?): ItemDef?
	return if itemId then byId[itemId] else nil
end

function ItemCatalog.GetRecipe(recipeId: string?): CraftRecipe?
	return if recipeId then recipesById[recipeId] else nil
end

function ItemCatalog.GetRecipesByCategory(category: CraftCategory): { CraftRecipe }
	local matches: { CraftRecipe } = {}
	for _, recipe in recipes do
		if recipe.Category == category then
			table.insert(matches, recipe)
		end
	end
	return matches
end

function ItemCatalog.GetRecipesUsingItem(itemId: string): { CraftRecipe }
	local matches: { CraftRecipe } = {}
	local def = byId[itemId]
	if def then
		for _, usage in def.UsedIn do
			local recipe = recipesById[usage]
			if recipe then
				table.insert(matches, recipe)
			end
		end
	end
	return matches
end

return ItemCatalog
