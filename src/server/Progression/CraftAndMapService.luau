--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)

local CraftAndMapService = {}

local services: Types.ServiceRegistry

local function rollWeightedRank(weights: { { Rank: Types.RankTier, Weight: number } }): Types.RankTier
	local totalWeight = 0
	for _, entry in ipairs(weights) do
		totalWeight += entry.Weight
	end
	if totalWeight <= 0 then
		return "D"
	end

	local roll = math.random() * totalWeight
	local cumulative = 0
	for _, entry in ipairs(weights) do
		cumulative += entry.Weight
		if roll <= cumulative then
			return entry.Rank
		end
	end

	return weights[#weights].Rank
end

local function handleCraftMythicalUnit(player: Player, payload: any): { Success: boolean, Message: string, Unit: Types.UnitInstance? }
	if not Remotes.CheckRateLimit(player, "CraftMythicalUnit", 5, 2) then
		return { Success = false, Message = "Too many craft requests. Please wait." }
	end

	if not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid request payload." }
	end

	local seriesId = payload.Series or payload.WorldId
	local fodderGUIDs = payload.FodderGUIDs

	if not Remotes.Validators.IsNonEmptyString(seriesId, 32) then
		return { Success = false, Message = "Invalid Series." }
	end

	local recipe = (GameConfig.CraftRecipes :: { [string]: any })[seriesId]
	if not recipe then
		return { Success = false, Message = "No craft recipe found for this series." }
	end

	if not Remotes.Validators.IsStringArray(fodderGUIDs, recipe.RequiredMythicalCount) then
		return { Success = false, Message = "Invalid FodderGUIDs list." }
	end

	local failMessage = "Craft failed."
	local craftedUnit: Types.UnitInstance? = nil

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		if #fodderGUIDs ~= recipe.RequiredMythicalCount then
			failMessage = string.format("Requires exactly %d Mythical units.", recipe.RequiredMythicalCount)
			return false
		end

		local seen: { [string]: boolean } = {}
		for _, guid in ipairs(fodderGUIDs) do
			if guid == "" or seen[guid] then
				failMessage = "Fodder GUIDs must be unique and non-empty."
				return false
			end
			seen[guid] = true
		end

		local inSquad: { [string]: boolean } = {}
		for _, squadGuid in ipairs(profile.ActiveSquad) do
			inSquad[squadGuid] = true
		end

		local fodderUnits: { Types.UnitInstance } = {}
		for _, guid in ipairs(fodderGUIDs) do
			local unit = profile.Units[guid]
			if not unit then
				failMessage = "One or more fodder units do not exist."
				return false
			end

			local def = GameConfig.Units[unit.UnitId]
			if not def or def.Rarity ~= "Mythical" then
				failMessage = "All fodder units must be Mythical rarity."
				return false
			end

			if unit.IsLocked then
				failMessage = "Cannot sacrifice a locked unit."
				return false
			end
			if inSquad[guid] then
				failMessage = "Cannot sacrifice a unit currently in your Active Squad."
				return false
			end
			if services.InventoryService.IsUnitAssignedToMine(profile, guid) then
				failMessage = "Cannot sacrifice a unit currently assigned to the Mine."
				return false
			end

			table.insert(fodderUnits, unit)
		end

		if (profile.Currencies.TowerCoin or 0) < recipe.TowerCoinCost then
			failMessage = string.format("Insufficient TowerCoin (need %d).", recipe.TowerCoinCost)
			return false
		end

		local matCount = profile.Materials[recipe.RequiredMaterialId] or 0
		if matCount < recipe.RequiredMaterialCount then
			failMessage = string.format("Insufficient %s (need %d).", recipe.RequiredMaterialId, recipe.RequiredMaterialCount)
			return false
		end

		profile.Currencies.TowerCoin -= recipe.TowerCoinCost
		profile.Materials[recipe.RequiredMaterialId] = matCount - recipe.RequiredMaterialCount

		for _, unit in ipairs(fodderUnits) do
			if unit.EquippedGear then
				for _, equipGuid in pairs(unit.EquippedGear) do
					if type(equipGuid) == "string" and profile.Equipments[equipGuid] then
						profile.Equipments[equipGuid].EquippedByUnitGUID = nil
					end
				end
			end
			profile.Units[unit.GUID] = nil
			if profile.TowerFormation then
				profile.TowerFormation[unit.GUID] = nil
			end
		end

		local newUnit: Types.UnitInstance = {
			GUID = HttpService:GenerateGUID(false),
			UnitId = recipe.ResultUnitId,
			Potential = rollWeightedRank(GameConfig.Gacha.PotentialWeights),
			StatRanks = {
				Damage = rollWeightedRank(GameConfig.Gacha.StatRankWeights),
				HP = rollWeightedRank(GameConfig.Gacha.StatRankWeights),
				Speed = rollWeightedRank(GameConfig.Gacha.StatRankWeights),
			},
			IsEvolved = false,
			IsLocked = false,
			EquippedGear = {},
			ObtainedAt = os.time(),
		}

		profile.Units[newUnit.GUID] = newUnit
		profile.DiscoveredIndex[recipe.ResultUnitId] = true
		craftedUnit = newUnit

		return true
	end, nil)

	if ok and craftedUnit then
		local unitDef = GameConfig.Units[craftedUnit.UnitId]
		local unitName = if unitDef then unitDef.Name else craftedUnit.UnitId
		return {
			Success = true,
			Message = string.format("Successfully crafted %s!", unitName),
			Unit = craftedUnit,
		}
	end

	return { Success = false, Message = failMessage }
end

local function handleExchangeSecretUnit(player: Player, rawUnitId: any): { Success: boolean, Message: string, Unit: Types.UnitInstance? }
	if not Remotes.CheckRateLimit(player, "ExchangeSecretUnit", 4, 2) then
		return { Success = false, Message = "Too many requests. Please wait." }
	end
	if not Remotes.Validators.IsNonEmptyString(rawUnitId, 48) then
		return { Success = false, Message = "Invalid Secret unit ID." }
	end

	local recipe = (GameConfig.SecretExchange :: { [string]: any })[rawUnitId :: string]
	if not recipe then
		return { Success = false, Message = "No secret exchange found for this unit." }
	end

	if not services.InventoryService.CanAddUnits(player, 1) then
		return { Success = false, Message = "Unit inventory is full." }
	end

	local failMessage = "Secret exchange failed."
	local grantedUnit: Types.UnitInstance? = nil

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		if (profile.Currencies.TowerCoin or 0) < recipe.TowerCoinCost then
			failMessage = string.format("Insufficient TowerCoin (need %d).", recipe.TowerCoinCost)
			return false
		end
		local matCount = profile.Materials[recipe.MaterialId] or 0
		if matCount < recipe.MaterialCount then
			failMessage = string.format("Insufficient %s (need %d).", recipe.MaterialId, recipe.MaterialCount)
			return false
		end

		profile.Currencies.TowerCoin -= recipe.TowerCoinCost
		profile.Materials[recipe.MaterialId] = matCount - recipe.MaterialCount

		local newUnit: Types.UnitInstance = {
			GUID = HttpService:GenerateGUID(false),
			UnitId = recipe.ResultUnitId,
			Potential = rollWeightedRank(GameConfig.Gacha.PotentialWeights),
			StatRanks = {
				Damage = rollWeightedRank(GameConfig.Gacha.StatRankWeights),
				HP = rollWeightedRank(GameConfig.Gacha.StatRankWeights),
				Speed = rollWeightedRank(GameConfig.Gacha.StatRankWeights),
			},
			IsEvolved = false,
			IsLocked = false,
			EquippedGear = {},
			ObtainedAt = os.time(),
		}

		profile.Units[newUnit.GUID] = newUnit
		profile.DiscoveredIndex[recipe.ResultUnitId] = true
		grantedUnit = newUnit
		return true
	end, nil)

	if ok and grantedUnit then
		local unitDef = GameConfig.Units[grantedUnit.UnitId]
		return {
			Success = true,
			Message = string.format("Exchanged Boss Relics for SECRET %s!", if unitDef then unitDef.Name else grantedUnit.UnitId),
			Unit = grantedUnit,
		}
	end

	return { Success = false, Message = failMessage }
end

local function handleClaimSeriesIndexReward(player: Player, seriesId: any): { Success: boolean, Message: string }
	if not Remotes.CheckRateLimit(player, "ClaimSeriesIndexReward", 5, 2) then
		return { Success = false, Message = "Too many requests. Please wait." }
	end

	if not Remotes.Validators.IsNonEmptyString(seriesId, 32) then
		return { Success = false, Message = "Invalid Series." }
	end

	local seriesCfg = (GameConfig.SeriesInfo :: { [string]: any })[seriesId]
	if not seriesCfg or not seriesCfg.IndexCompletionBonus then
		return { Success = false, Message = "No index completion reward for this collection." }
	end

	local typedSeries = seriesId :: Types.AnimeSeries
	local failMessage = "Cannot claim index reward."

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		if profile.ClaimedSeriesIndexRewards[typedSeries] then
			failMessage = "Collection index reward already claimed."
			return false
		end

		local seen: { [string]: boolean } = {}
		local baseCount = 0
		for _, unitDef in pairs(GameConfig.Units) do
			if not seen[unitDef.Id] then
				seen[unitDef.Id] = true
				if unitDef.IsBaseIndexUnit and unitDef.Series == typedSeries then
					baseCount += 1
					if not profile.DiscoveredIndex[unitDef.Id] then
						failMessage = "Discover all base units in this collection before claiming."
						return false
					end
				end
			end
		end

		if baseCount < 1 then
			failMessage = "Collection configuration incomplete."
			return false
		end

		profile.ClaimedSeriesIndexRewards[typedSeries] = true
		profile.Currencies.TowerCoin += seriesCfg.IndexCompletionBonus.RewardTowerCoin
		profile.Currencies.Gems += seriesCfg.IndexCompletionBonus.RewardGems

		return true
	end, nil)

	if ok then
		services.InventoryService.RefreshActiveSquadStats(player)
		return {
			Success = true,
			Message = string.format("Claimed %s Index Completion Reward!", seriesCfg.DisplayName),
		}
	end

	return { Success = false, Message = failMessage }
end

local function handleCraftItem(player: Player, payload: any): { Success: boolean, Message: string, ResultItemId: string?, CraftedCount: number? }
	if not Remotes.CheckRateLimit(player, "CraftItem", 12, 2) then
		return { Success = false, Message = "Crafting too fast. Please wait." }
	end
	if not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid craft payload." }
	end
	local recipeId = payload.RecipeId
	if not Remotes.Validators.IsNonEmptyString(recipeId, 64) then
		return { Success = false, Message = "Invalid RecipeId." }
	end
	local recipe = ItemCatalog.GetRecipe(recipeId)
	if not recipe then
		return { Success = false, Message = "Unknown craft recipe." }
	end

	local qty = 1
	if type(payload.Quantity) == "number" and payload.Quantity == payload.Quantity then
		qty = math.clamp(math.floor(payload.Quantity), 1, 50)
	end

	local failMessage = "Craft failed."
	local totalCrafted = 0

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		if recipe.RequiredFloor and (profile.HighestTowerFloor or 0) < recipe.RequiredFloor then
			failMessage = string.format("Requires Tower Floor %d cleared.", recipe.RequiredFloor)
			return false
		end

		local totalCoin = recipe.TowerCoinCost * qty
		if (profile.Currencies.TowerCoin or 0) < totalCoin then
			failMessage = string.format("Not enough TowerCoin (need %d).", totalCoin)
			return false
		end

		for _, ing in ipairs(recipe.Ingredients) do
			local need = ing.Count * qty
			local have = math.floor(profile.Materials[ing.ItemId] or 0)
			if have < need then
				local itemDef = ItemCatalog.Get(ing.ItemId)
				local itemName = if itemDef then itemDef.Name else ing.ItemId
				failMessage = string.format("Need %dx %s (have %d).", need, itemName, have)
				return false
			end
		end

		profile.Currencies.TowerCoin -= totalCoin
		for _, ing in ipairs(recipe.Ingredients) do
			local need = ing.Count * qty
			profile.Materials[ing.ItemId] = math.floor(profile.Materials[ing.ItemId] or 0) - need
		end

		totalCrafted = recipe.ResultCount * qty
		profile.Materials[recipe.ResultItemId] = math.floor(profile.Materials[recipe.ResultItemId] or 0) + totalCrafted
		return true
	end, "Inventory")

	if ok then
		local resultDef = ItemCatalog.Get(recipe.ResultItemId)
		local resultName = if resultDef then resultDef.Name else recipe.ResultItemId
		return {
			Success = true,
			Message = string.format("Crafted %dx %s!", totalCrafted, resultName),
			ResultItemId = recipe.ResultItemId,
			CraftedCount = totalCrafted,
		}
	end

	return { Success = false, Message = failMessage }
end

function CraftAndMapService.Init(registry: Types.ServiceRegistry)
	services = registry
end

function CraftAndMapService.Start()
	Remotes.GetFunction(Remotes.FunctionNames.CraftMythicalUnit).OnServerInvoke = handleCraftMythicalUnit
	Remotes.GetFunction(Remotes.FunctionNames.ExchangeSecretUnit).OnServerInvoke = handleExchangeSecretUnit
	Remotes.GetFunction(Remotes.FunctionNames.ClaimSeriesIndexReward).OnServerInvoke = handleClaimSeriesIndexReward
	Remotes.GetFunction(Remotes.FunctionNames.CraftItem).OnServerInvoke = handleCraftItem
end

return CraftAndMapService
