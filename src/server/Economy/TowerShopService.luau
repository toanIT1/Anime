--!strict

-- TowerShopService: Handles TowerCoin Shop purchases, Quick-Sell of Monster Drops/Ores, and Consumables.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local TowerShopService = {}
local services: Types.ServiceRegistry? = nil
local started = false

local ORE_IDS: { [string]: boolean } = {
	CopperOre = true,
	IronOre = true,
	MythrilOre = true,
	CelestialOre = true,
}

local function handleBuyItem(player: Player, svc: Types.ServiceRegistry, payload: any)
	local itemId = payload.ItemId
	local qty = math.clamp(math.floor(tonumber(payload.Amount) or 1), 1, 50)
	if not Remotes.Validators.IsNonEmptyString(itemId, 64) then
		return { Success = false, Message = "Invalid shop ItemId." }
	end
	local shopItem = (GameConfig.TowerShop :: any)[itemId]
	if not shopItem then
		return { Success = false, Message = "Unknown TowerShop item." }
	end
	local totalCost = shopItem.CostTowerCoin * qty
	local failMsg = "Not enough TowerCoin."

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local coin = data.Currencies.TowerCoin or data.Currencies.Gold or 0
		if coin < totalCost then
			failMsg = string.format("Not enough TowerCoin (requires %d).", totalCost)
			return false
		end
		data.Currencies.TowerCoin = coin - totalCost
		data.Currencies.Gold = data.Currencies.TowerCoin
		if shopItem.ItemType == "Currency" then
			local curMap = data.Currencies :: any
			curMap[shopItem.Key] = (curMap[shopItem.Key] or 0) + (shopItem.Amount * qty)
		else
			data.Materials[shopItem.Key] = (data.Materials[shopItem.Key] or 0) + (shopItem.Amount * qty)
		end
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = failMsg }
	end
	return { Success = true, Message = string.format("Purchased %dx %s!", qty, shopItem.Name) }
end

local function handleQuickSellDrops(player: Player, svc: Types.ServiceRegistry, payload: any)
	local includeOres = payload.IncludeOres == true
	local totalEarned = 0
	local totalItemsSold = 0

	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local soldAny = false
		for matId, count in pairs(data.Materials) do
			local unitPrice = GameConfig.MaterialSellValues[matId]
			if unitPrice and count > 0 then
				local isOre = ORE_IDS[matId] == true
				if (not isOre) or includeOres then
					totalEarned += unitPrice * count
					totalItemsSold += count
					data.Materials[matId] = 0
					soldAny = true
				end
			end
		end
		if not soldAny then
			return false
		end
		data.Currencies.TowerCoin = (data.Currencies.TowerCoin or data.Currencies.Gold or 0) + totalEarned
		data.Currencies.Gold = data.Currencies.TowerCoin
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = "No sellable monster drops found." }
	end
	return {
		Success = true,
		Message = string.format("Sold %d items for +%d TowerCoin!", totalItemsSold, totalEarned),
		TowerCoinEarned = totalEarned,
	}
end

local function handleSellMaterial(player: Player, svc: Types.ServiceRegistry, payload: any)
	local matId = payload.MaterialId
	local qty = math.floor(tonumber(payload.Amount) or 0)
	if not Remotes.Validators.IsNonEmptyString(matId, 64) or qty <= 0 then
		return { Success = false, Message = "Invalid material or quantity." }
	end
	local unitPrice = GameConfig.MaterialSellValues[matId]
	if not unitPrice then
		return { Success = false, Message = "This item cannot be sold." }
	end
	local earned = 0
	local failMsg = "Not enough items to sell."
	local ok = svc.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local owned = data.Materials[matId] or 0
		if owned < qty then
			failMsg = string.format("You only have %d %s.", owned, matId)
			return false
		end
		earned = unitPrice * qty
		data.Materials[matId] = owned - qty
		data.Currencies.TowerCoin = (data.Currencies.TowerCoin or data.Currencies.Gold or 0) + earned
		data.Currencies.Gold = data.Currencies.TowerCoin
		return true
	end, nil)

	if not ok then
		return { Success = false, Message = failMsg }
	end
	return { Success = true, Message = string.format("Sold %dx %s for +%d TowerCoin!", qty, matId, earned) }
end

local function handleShopAndSellAction(player: Player, payload: any)
	local svc = services
	if not svc then
		return { Success = false, Message = "TowerShopService not initialized." }
	end
	if not Remotes.CheckRateLimit(player, "ShopAndSellAction", 15, 1.0) then
		return { Success = false, Message = "Slow down!" }
	end
	if not Remotes.Validators.IsTable(payload) or not Remotes.Validators.IsNonEmptyString(payload.Action, 32) then
		return { Success = false, Message = "Invalid request." }
	end

	local action = payload.Action :: string
	if action == "BuyItem" then
		return handleBuyItem(player, svc, payload)
	elseif action == "QuickSellDrops" then
		return handleQuickSellDrops(player, svc, payload)
	elseif action == "SellMaterial" then
		return handleSellMaterial(player, svc, payload)
	end
	return { Success = false, Message = "Unsupported ShopAndSellAction." }
end

function TowerShopService.Init(serviceRegistry: Types.ServiceRegistry)
	services = serviceRegistry
end

function TowerShopService.Start()
	if started then
		return
	end
	started = true
	Remotes.GetFunction(Remotes.FunctionNames.ShopAndSellAction).OnServerInvoke = handleShopAndSellAction
end

return TowerShopService
