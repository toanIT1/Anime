--!strict

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type ActionResponse = {
	Success: boolean,
	Message: string,
	Data: { [string]: any }?,
}

type WeightedRankEntry = {
	Rank: Types.RankTier,
	Weight: number,
}

type RewardBundle = {
	Gold: number?,
	Gems: number?,
	ExpEssence: number?,
	RaidTickets: number?,
	TrialShards: number?,
	RaidShards: number?,
	MaterialId: string?,
	MaterialCount: number?,
	UnlockAllDevTestKit: boolean?,
}

type GamepassEntry = {
	Key: string,
	GamepassId: number,
	Name: string,
	Robux: number,
	Description: string,
}

type DevProductBaseEntry = {
	Key: string,
	ProductId: number,
	Name: string,
	Robux: number,
}

local MAX_PROCESSED_RECEIPTS = 200
local BPLUS_VOUCHER_MATERIAL_ID = "BPlusResetVoucher"
local SERVER_BUFF_LUCK_BONUS = 0.50
local SERVER_BUFF_DAMAGE_BONUS = 0.50

local MonetizationService = {}

local registry: Types.ServiceRegistry? = nil
local isStarted = false
local serverBuffExpiresAtClock = 0
local syncedUserIds: { [number]: boolean } = {}

local DevProducts = GameConfig.Monetization.DevProducts
local GamepassMap = (GameConfig.Monetization.Gamepasses :: any) :: { [string]: GamepassEntry }

local function getServerNotificationEvent(): RemoteEvent
	return Remotes.GetEvent(Remotes.EventNames.ServerNotification)
end

local function notifyPlayer(player: Player, title: string, message: string, kind: string)
	if player.Parent ~= Players then
		return
	end
	getServerNotificationEvent():FireClient(player, {
		Title = title,
		Message = message,
		Kind = kind,
	})
end

local function notifyAllPlayers(title: string, message: string, kind: string)
	getServerNotificationEvent():FireAllClients({
		Title = title,
		Message = message,
		Kind = kind,
	})
end

--- Rolls a RankTier from a weighted table without mutating config.
local function rollWeightedRank(entries: { WeightedRankEntry }): Types.RankTier
	local totalWeight = 0
	for _, entry in ipairs(entries) do
		totalWeight += entry.Weight
	end
	if totalWeight <= 0 or #entries == 0 then
		return "B"
	end

	local roll = math.random() * totalWeight
	local cumulative = 0
	for _, entry in ipairs(entries) do
		cumulative += entry.Weight
		if roll <= cumulative then
			return entry.Rank
		end
	end
	return entries[#entries].Rank
end

--- Applies currencies and materials from a retention/reward bundle inside an active profile mutation.
local function grantRewardBundle(data: Types.PlayerProfileData, reward: RewardBundle)
	if reward.Gold and reward.Gold > 0 then
		data.Currencies.Gold += reward.Gold
	end
	if reward.Gems and reward.Gems > 0 then
		data.Currencies.Gems += reward.Gems
	end
	if reward.ExpEssence and reward.ExpEssence > 0 then
		data.Currencies.ExpEssence += reward.ExpEssence
	end
	if reward.RaidTickets and reward.RaidTickets > 0 then
		data.Currencies.RaidTickets += reward.RaidTickets
	end
	if reward.TrialShards and reward.TrialShards > 0 then
		data.Currencies.TrialShards += reward.TrialShards
	end
	if reward.RaidShards and reward.RaidShards > 0 then
		data.Currencies.RaidShards += reward.RaidShards
	end
	if reward.MaterialId and reward.MaterialCount and reward.MaterialCount > 0 then
		data.Materials[reward.MaterialId] = (data.Materials[reward.MaterialId] or 0) + reward.MaterialCount
	end
end

local function hasProcessedReceipt(receipts: { string }, purchaseId: string): boolean
	for _, existingId in ipairs(receipts) do
		if existingId == purchaseId then
			return true
		end
	end
	return false
end

local function recordProcessedReceipt(receipts: { string }, purchaseId: string)
	table.insert(receipts, purchaseId)
	while #receipts > MAX_PROCESSED_RECEIPTS do
		table.remove(receipts, 1)
	end
end

local function createUnitInstance(unitId: string): Types.UnitInstance
	return {
		GUID = HttpService:GenerateGUID(false),
		UnitId = unitId,
		Level = 1,
		EXP = 0,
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
end

local function isValidDevProductId(productId: number): boolean
	for _, entry in pairs((DevProducts :: any) :: { [string]: DevProductBaseEntry }) do
		if entry.ProductId == productId then
			return true
		end
	end
	return false
end

local function findDevProductByProductId(productId: number): DevProductBaseEntry?
	for _, entry in pairs((DevProducts :: any) :: { [string]: DevProductBaseEntry }) do
		if entry.ProductId == productId then
			return entry
		end
	end
	return nil
end

local function findGamepassById(gamePassId: number): GamepassEntry?
	for _, gp in pairs(GamepassMap) do
		if gp.GamepassId == gamePassId then
			return gp
		end
	end
	return nil
end

local function refreshSquadStats(player: Player)
	if registry and registry.InventoryService and registry.InventoryService.RefreshActiveSquadStats then
		registry.InventoryService.RefreshActiveSquadStats(player)
	end
end

local function applyActiveServerBuffIfAny(player: Player)
	local remaining = serverBuffExpiresAtClock - os.clock()
	if remaining <= 1 then
		return
	end
	if registry and registry.CombatService and registry.CombatService.ApplySquadBuff then
		registry.CombatService.ApplySquadBuff(player, "LuckBuff", SERVER_BUFF_LUCK_BONUS, remaining)
		registry.CombatService.ApplySquadBuff(player, "DamageBuff", SERVER_BUFF_DAMAGE_BONUS, remaining)
	end
end

--- Synchronizes all 4 Gamepasses for a joining player after their profile finishes loading.
local function syncPlayerGamepasses(player: Player)
	local userId = player.UserId
	if syncedUserIds[userId] then
		return
	end
	syncedUserIds[userId] = true

	local reg = registry
	if not reg or not reg.ProfileManager then
		syncedUserIds[userId] = nil
		return
	end

	local profile: Types.PlayerProfileData? = nil
	for _ = 1, 60 do
		if player.Parent ~= Players then
			syncedUserIds[userId] = nil
			return
		end
		profile = reg.ProfileManager.GetProfileData(player)
		if profile then
			break
		end
		task.wait(0.25)
	end

	if not profile or player.Parent ~= Players then
		syncedUserIds[userId] = nil
		return
	end

	local ownedUpdates: { [string]: boolean } = {}
	local hasAnyNewOwnership = false

	for key, gp in pairs(GamepassMap) do
		if player.Parent ~= Players then
			syncedUserIds[userId] = nil
			return
		end
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, userId, gp.GamepassId)
		if ok and owns == true then
			ownedUpdates[key] = true
			if profile.OwnedGamepasses[key] ~= true then
				hasAnyNewOwnership = true
			end
		elseif profile.OwnedGamepasses[key] == nil then
			ownedUpdates[key] = false
		end
	end

	if player.Parent ~= Players then
		syncedUserIds[userId] = nil
		return
	end

	if next(ownedUpdates) ~= nil then
		reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			for key, state in pairs(ownedUpdates) do
				if state or data.OwnedGamepasses[key] == nil then
					data.OwnedGamepasses[key] = state
				end
			end
			return true
		end, "Gamepasses")
	end

	if hasAnyNewOwnership then
		refreshSquadStats(player)
	end

	applyActiveServerBuffIfAny(player)
end

local function handleGamepassPurchaseFinished(player: Player, gamePassId: number, wasPurchased: boolean)
	if not wasPurchased then
		return
	end
	local reg = registry
	if not reg or not reg.ProfileManager then
		return
	end

	local gp = findGamepassById(gamePassId)
	if not gp then
		return
	end

	local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		data.OwnedGamepasses[gp.Key] = true
		return true
	end, "Gamepasses")

	if mutated then
		refreshSquadStats(player)
		notifyPlayer(player, "Gamepass Unlocked", string.format("Activated %s!", gp.Name), "Success")
	end
end

--- Attempts an atomic B+ Potential roll on targetUnitGUID while enforcing the daily hard cap.
local function tryApplyBPlusRoll(data: Types.PlayerProfileData, targetUnitGUID: string?): (boolean, Types.RankTier?)
	local dailyCap = GameConfig.ServerLimits.DailyBPlusResetLimit
	if data.DailyTracking.PotentialResetBPlusCountToday >= dailyCap then
		return false, nil
	end
	if not targetUnitGUID or targetUnitGUID == "" then
		return false, nil
	end
	local unit = data.Units[targetUnitGUID]
	if not unit then
		return false, nil
	end

	local newPotential = rollWeightedRank(GameConfig.Gacha.BPlusGuaranteedWeights)
	data.DailyTracking.PotentialResetBPlusCountToday += 1
	unit.Potential = newPotential
	return true, newPotential
end

--- Processes MarketplaceService receipts idempotently with 200-entry receipt history and safe B+ fallback vouchers.
local function processReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local playerId = receiptInfo.PlayerId :: number
	local productId = receiptInfo.ProductId :: number
	local purchaseId = tostring(receiptInfo.PurchaseId)

	local player = Players:GetPlayerByUserId(playerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local reg = registry
	if not reg or not reg.ProfileManager then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if hasProcessedReceipt(profile.ProcessedReceipts, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	if not isValidDevProductId(productId) then
		warn(string.format("[MonetizationService] Unknown DevProduct ProductId: %s", tostring(productId)))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local alreadyProcessed = false
	local shouldRefreshSquad = false
	local applyPostMutationEffects: (() -> ())? = nil

	local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if hasProcessedReceipt(data.ProcessedReceipts, purchaseId) then
			alreadyProcessed = true
			return false
		end

		if productId == DevProducts.DP_ShopMythicUnit.ProductId then
			local unitId = DevProducts.DP_ShopMythicUnit.GrantUnitId
			if not GameConfig.Units[unitId] then
				return false
			end
			local unit = createUnitInstance(unitId)
			data.Units[unit.GUID] = unit
			data.DiscoveredIndex[unitId] = true
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)
			applyPostMutationEffects = function()
				notifyPlayer(player, "Purchase Complete", "Received Mythical Unit: Goku!", "Success")
			end
			return true
		elseif productId == DevProducts.DP_LuckPotion30m.ProductId then
			local dp = DevProducts.DP_LuckPotion30m
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)
			applyPostMutationEffects = function()
				if reg.CombatService and reg.CombatService.ApplySquadBuff then
					reg.CombatService.ApplySquadBuff(player, dp.BuffKey, dp.BonusValue, dp.DurationSec)
				end
				notifyPlayer(player, "Buff Activated", "2x Luck Potion (30m) is now active!", "Success")
			end
			return true
		elseif productId == DevProducts.DP_DamagePotion30m.ProductId then
			local dp = DevProducts.DP_DamagePotion30m
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)
			applyPostMutationEffects = function()
				if reg.CombatService and reg.CombatService.ApplySquadBuff then
					reg.CombatService.ApplySquadBuff(player, dp.BuffKey, dp.BonusValue, dp.DurationSec)
				end
				notifyPlayer(player, "Buff Activated", "2x Damage Potion (30m) is now active!", "Success")
			end
			return true
		elseif productId == DevProducts.DP_InstantRevive.ProductId then
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)
			applyPostMutationEffects = function()
				if reg.SkillAndReviveService and reg.SkillAndReviveService.InstantReviveAllUnits then
					reg.SkillAndReviveService.InstantReviveAllUnits(player)
				end
				notifyPlayer(player, "Squad Revived", "All knocked out units have been revived!", "Success")
			end
			return true
		elseif productId == DevProducts.DP_ServerBuff15m.ProductId then
			local dp = DevProducts.DP_ServerBuff15m
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)
			applyPostMutationEffects = function()
				local duration = dp.DurationSec
				serverBuffExpiresAtClock = os.clock() + duration
				for _, targetPlayer in ipairs(Players:GetPlayers()) do
					if reg.CombatService and reg.CombatService.ApplySquadBuff then
						reg.CombatService.ApplySquadBuff(targetPlayer, "LuckBuff", SERVER_BUFF_LUCK_BONUS, duration)
						reg.CombatService.ApplySquadBuff(targetPlayer, "DamageBuff", SERVER_BUFF_DAMAGE_BONUS, duration)
					end
				end
				notifyAllPlayers(
					"Server Boost Activated!",
					string.format("%s activated Server-Wide +50%% Luck & Damage for 15 minutes!", player.Name),
					"Success"
				)
			end
			return true
		elseif productId == DevProducts.DP_ResourceBundle.ProductId then
			local dp = DevProducts.DP_ResourceBundle
			data.Currencies.Gold += dp.Gold
			data.Currencies.Gems += dp.Gems
			data.Currencies.ExpEssence += dp.ExpEssence
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)
			applyPostMutationEffects = function()
				notifyPlayer(
					player,
					"Starter Pack Claimed",
					string.format("+%d Gold, +%d Gems, +%d EXP Essence!", dp.Gold, dp.Gems, dp.ExpEssence),
					"Success"
				)
			end
			return true
		elseif productId == DevProducts.DP_ProtectionHammerPack.ProductId then
			local dp = DevProducts.DP_ProtectionHammerPack
			data.Materials[dp.MaterialId] = (data.Materials[dp.MaterialId] or 0) + dp.Amount
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)
			applyPostMutationEffects = function()
				notifyPlayer(player, "Pack Claimed", string.format("Received %dx Protection Hammer!", dp.Amount), "Success")
			end
			return true
		elseif productId == DevProducts.DP_ResetPotentialBPlus.ProductId then
			local targetGUID = data.PendingBPlusResetUnitGUID
			data.PendingBPlusResetUnitGUID = nil
			recordProcessedReceipt(data.ProcessedReceipts, purchaseId)

			local applied, rolledRank = tryApplyBPlusRoll(data, targetGUID)
			if applied and rolledRank then
				shouldRefreshSquad = true
				applyPostMutationEffects = function()
					notifyPlayer(
						player,
						"Potential Reset Complete",
						string.format("Unit Potential rolled to Rank %s!", rolledRank),
						"Success"
					)
				end
			else
				data.Materials[BPLUS_VOUCHER_MATERIAL_ID] = (data.Materials[BPLUS_VOUCHER_MATERIAL_ID] or 0) + 1
				applyPostMutationEffects = function()
					notifyPlayer(
						player,
						"Voucher Granted",
						"Daily limit reached or unit unavailable. Granted 1x B+ Reset Voucher in Materials!",
						"Info"
					)
				end
			end
			return true
		end

		return false
	end, "Monetization")

	if alreadyProcessed then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	if not mutated then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if shouldRefreshSquad then
		refreshSquadStats(player)
	end

	if applyPostMutationEffects then
		local ok, err = pcall(applyPostMutationEffects)
		if not ok then
			warn(string.format("[MonetizationService] Post-receipt effect error: %s", tostring(err)))
		end
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function handleClaimDailyLogin(player: Player): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local claimedDay = 1
	local failMessage = "Daily login reward already claimed today."

	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.DailyTracking.ClaimedDailyLoginToday then
			failMessage = "Daily login reward already claimed today."
			return false
		end

		local streak = math.clamp(math.floor(data.DailyTracking.LoginStreak or 1), 1, 7)
		local reward = GameConfig.Retention.DailyLoginRewards[streak]
		if not reward then
			failMessage = "Daily login reward configuration missing."
			return false
		end

		data.DailyTracking.ClaimedDailyLoginToday = true
		grantRewardBundle(data, (reward :: any) :: RewardBundle)
		claimedDay = streak
		return true
	end, "DailyTracking")

	if not ok then
		return { Success = false, Message = failMessage }
	end

	return {
		Success = true,
		Message = string.format("Claimed Day %d daily login reward!", claimedDay),
		Data = { Day = claimedDay },
	}
end

local function handleClaimOnlineReward(player: Player, payload: { [string]: any }): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local rawIndex = payload.MilestoneIndex or payload.Index or payload.Milestone
	local maxMilestones = #GameConfig.Retention.OnlineMilestones
	if not Remotes.Validators.IsPositiveInt(rawIndex, maxMilestones) then
		return { Success = false, Message = "Invalid online reward milestone." }
	end

	local milestoneIndex = rawIndex :: number
	local milestone = GameConfig.Retention.OnlineMilestones[milestoneIndex]
	if not milestone then
		return { Success = false, Message = "Online reward milestone not found." }
	end

	local failMessage = "Cannot claim online reward."
	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.DailyTracking.ClaimedOnlineRewardsToday[milestoneIndex] then
			failMessage = "Online reward already claimed today."
			return false
		end
		if data.DailyTracking.OnlineSecondsToday < milestone.Seconds then
			failMessage = string.format(
				"Not enough online time (%ds / %ds).",
				math.floor(data.DailyTracking.OnlineSecondsToday),
				milestone.Seconds
			)
			return false
		end

		data.DailyTracking.ClaimedOnlineRewardsToday[milestoneIndex] = true
		grantRewardBundle(data, (milestone :: any) :: RewardBundle)
		return true
	end, "DailyTracking")

	if not ok then
		return { Success = false, Message = failMessage }
	end

	return {
		Success = true,
		Message = string.format("Claimed Online Reward #%d!", milestoneIndex),
		Data = { MilestoneIndex = milestoneIndex },
	}
end

local function grantDevTestUnits(data: Types.PlayerProfileData)
	if not data.Units then
		data.Units = {}
	end
	if not data.DiscoveredIndex then
		data.DiscoveredIndex = {}
	end

	local ownedByUnitId: { [string]: boolean } = {}
	for _, existingUnit in pairs(data.Units) do
		ownedByUnitId[existingUnit.UnitId] = true
	end

	local unitIds: { string } = {}
	for unitId, _ in pairs(GameConfig.Units) do
		table.insert(unitIds, unitId)
	end
	table.sort(unitIds)

	local maxLevel = GameConfig.ServerLimits.MaxUnitLevel
	local nowUnix = os.time()

	for _, unitId in ipairs(unitIds) do
		local def = GameConfig.Units[unitId]
		if def and unitId == def.Id then
			data.DiscoveredIndex[unitId] = true
			if not ownedByUnitId[unitId] then
				local isLowTierTestSample = (def.Rarity == "Common" or def.Rarity == "Uncommon") and not def.IsEvolvedForm
				local targetRank: Types.RankTier = if isLowTierTestSample then "B" else "S"
				local guid = HttpService:GenerateGUID(false)
				data.Units[guid] = {
					GUID = guid,
					UnitId = unitId,
					Level = if isLowTierTestSample then 1 else maxLevel,
					EXP = 0,
					Potential = targetRank,
					StatRanks = {
						Damage = targetRank,
						HP = targetRank,
						Speed = targetRank,
					},
					IsEvolved = def.IsEvolvedForm == true,
					IsLocked = false,
					EquippedGear = {},
					ObtainedAt = nowUnix,
				}
			end
		end
	end
end

local function grantDevTestEquipments(data: Types.PlayerProfileData)
	if not data.Equipments then
		data.Equipments = {}
	end

	local currentCount = 0
	for _ in pairs(data.Equipments) do
		currentCount += 1
	end
	local maxCap = GameConfig.ServerLimits.DefaultEquipBagCapacity

	type EquipTemplate = { EquipId: string, Name: string, BaseStat: number }
	local templatesBySlot = (GameConfig.Forge.EquipmentTemplates :: any) :: {
		[Types.EquipmentSlot]: { [Types.EquipmentRarity]: EquipTemplate },
	}
	local necklaceEffects = GameConfig.Forge.NecklaceEffects

	local function addGearPiece(slot: Types.EquipmentSlot, rarity: Types.EquipmentRarity, enhanceLevel: number, effectId: string?)
		if currentCount >= maxCap then
			return
		end
		local slotMap = templatesBySlot[slot]
		local tpl = if slotMap then slotMap[rarity] else nil
		if not tpl then
			return
		end

		local resolvedEffect = effectId
		if slot == "Necklace" and not resolvedEffect and #necklaceEffects > 0 then
			resolvedEffect = necklaceEffects[1].Id
		end

		local guid = HttpService:GenerateGUID(false)
		data.Equipments[guid] = {
			GUID = guid,
			EquipId = tpl.EquipId,
			Slot = slot,
			Rarity = rarity,
			EnhanceLevel = enhanceLevel,
			BonusStatValue = tpl.BaseStat,
			SpecialEffectId = resolvedEffect,
			IsLocked = false,
			EquippedByUnitGUID = nil,
		}
		currentCount += 1
	end

	-- 1. Full Mythical +10 sets for up to 5 squad members (covering all Necklace effects)
	local nonNeckSlots: { Types.EquipmentSlot } = { "Weapon", "Armor", "Boots" }
	for _, slot in ipairs(nonNeckSlots) do
		for _ = 1, 5 do
			addGearPiece(slot, "Mythical", GameConfig.ServerLimits.MaxEnhanceLevel, nil)
		end
	end
	for _, effectEntry in ipairs(necklaceEffects) do
		addGearPiece("Necklace", "Mythical", GameConfig.ServerLimits.MaxEnhanceLevel, effectEntry.Id)
	end
	if #necklaceEffects > 0 then
		addGearPiece("Necklace", "Mythical", GameConfig.ServerLimits.MaxEnhanceLevel, necklaceEffects[#necklaceEffects].Id)
	end

	-- 2. +0 samples across every slot & rarity for Forge enhancement testing
	local allSlots: { Types.EquipmentSlot } = { "Weapon", "Armor", "Boots", "Necklace" }
	local allRarities: { Types.EquipmentRarity } = { "Mythical", "Epic", "Rare" }
	for _, rarity in ipairs(allRarities) do
		for _, slot in ipairs(allSlots) do
			addGearPiece(slot, rarity, 0, nil)
		end
	end
end

local function applyFullDevTestKit(data: Types.PlayerProfileData)
	-- Materials (Ores, Evolution Cores, Forge Hammers & B+ Potential Vouchers)
	if not data.Materials then
		data.Materials = {}
	end
	local materialGrants: { [string]: number } = {
		CopperOre = 9999,
		IronOre = 9999,
		MythrilOre = 9999,
		CelestialOre = 9999,
		SaiyanCore = 999,
		HakiCrystal = 999,
		CursedFinger = 999,
		IronHammer = 200,
		MasterHammer = 200,
		ProtectionHammer = 200,
		BPlusResetVoucher = 200,
	}
	for matId, minAmount in pairs(materialGrants) do
		data.Materials[matId] = math.max(data.Materials[matId] or 0, minAmount)
	end

	-- Worlds, Mining Zones & Max Pickaxe
	if not data.UnlockedWorlds then
		data.UnlockedWorlds = {} :: { [Types.WorldId]: boolean }
	end
	for _, worldId in ipairs(GameConfig.WorldOrder) do
		data.UnlockedWorlds[worldId] = true
	end
	if not data.UnlockedMineZones then
		data.UnlockedMineZones = {}
	end
	for zoneIdx = 1, #GameConfig.Mining.Zones do
		data.UnlockedMineZones[zoneIdx] = true
	end
	data.PickaxeLevel = math.max(data.PickaxeLevel or 1, #GameConfig.Mining.Pickaxes)
	data.CompletedTutorial = true

	-- All Gamepasses
	if not data.OwnedGamepasses then
		data.OwnedGamepasses = {}
	end
	for gpKey, _ in pairs(GamepassMap) do
		data.OwnedGamepasses[gpKey] = true
	end

	-- Achievements, Bag/Squad Bonuses & Commander Skills
	if not data.Achievements.ClaimedTiers then
		data.Achievements.ClaimedTiers = {} :: { [Types.AchievementBranch]: number }
	end
	data.Achievements.PlaytimeSeconds = math.max(data.Achievements.PlaytimeSeconds or 0, 20000)
	data.Achievements.MonstersKilled = math.max(data.Achievements.MonstersKilled or 0, 2000)
	data.Achievements.HighestTrialWave = math.max(data.Achievements.HighestTrialWave or 0, 35)
	data.Achievements.TotalEggsOpened = math.max(data.Achievements.TotalEggsOpened or 0, 2000)
	data.Achievements.TotalRaidsCleared = math.max(data.Achievements.TotalRaidsCleared or 0, 60)

	local branches: { Types.AchievementBranch } = { "Playtime", "Kills", "Trial", "Eggs", "Raids" }
	for _, branch in ipairs(branches) do
		data.Achievements.ClaimedTiers[branch] = 3
	end

	if not data.CommanderSkillLevels then
		data.CommanderSkillLevels = {} :: { [Types.CommanderSkillId]: number }
	end
	data.CommanderSkillLevels.HealShield = math.max(data.CommanderSkillLevels.HealShield or 1, 6)
	data.CommanderSkillLevels.RageBuff = math.max(data.CommanderSkillLevels.RageBuff or 0, 5)
	data.CommanderSkillLevels.ShockwaveStun = math.max(data.CommanderSkillLevels.ShockwaveStun or 0, 4)

	-- World Index Completion Bonuses + All 45 Units & Gear
	if not data.ClaimedWorldIndexRewards then
		data.ClaimedWorldIndexRewards = {} :: { [Types.WorldId]: boolean }
	end
	data.ClaimedWorldIndexRewards.DragonBall = true
	data.ClaimedWorldIndexRewards.OnePiece = true
	data.ClaimedWorldIndexRewards.JujutsuKaisen = true

	grantDevTestUnits(data)
	grantDevTestEquipments(data)
end

local function handleRedeemCode(player: Player, payload: { [string]: any }): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local rawCode = payload.Code or payload.code
	if not Remotes.Validators.IsNonEmptyString(rawCode, 64) then
		return { Success = false, Message = "Please enter a valid code." }
	end

	local trimmed = string.gsub(rawCode :: string, "^%s*(.-)%s*$", "%1")
	local normalizedCode = string.upper(trimmed)
	if normalizedCode == "" then
		return { Success = false, Message = "Please enter a valid code." }
	end

	local codeConfigMap = (GameConfig.Retention.Codes :: any) :: { [string]: RewardBundle }
	local codeReward = codeConfigMap[normalizedCode]
	if not codeReward then
		return { Success = false, Message = "Invalid or expired code." }
	end

	local isFullKit = codeReward.UnlockAllDevTestKit == true
	local failMessage = "Code already redeemed."
	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.RedeemedCodes[normalizedCode] then
			failMessage = "Code already redeemed."
			return false
		end

		data.RedeemedCodes[normalizedCode] = true
		grantRewardBundle(data, codeReward)
		if isFullKit then
			applyFullDevTestKit(data)
		end
		return true
	end, if isFullKit then "Full" else "Retention")

	if not ok then
		return { Success = false, Message = failMessage }
	end

	if isFullKit then
		refreshSquadStats(player)
		return {
			Success = true,
			Message = string.format("Redeemed %s! Unlocked all Units, Gear, Materials, Worlds & Achievements.", normalizedCode),
			Data = { Code = normalizedCode },
		}
	end

	return {
		Success = true,
		Message = string.format("Successfully redeemed code %s!", normalizedCode),
		Data = { Code = normalizedCode },
	}
end

local function handleClaimGroupReward(player: Player): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile is still loading." }
	end
	if profile.ClaimedGroupReward then
		return { Success = false, Message = "Group reward already claimed." }
	end

	local groupId = GameConfig.Monetization.GroupId
	local isInGroup = false
	if groupId > 0 then
		local ok, inGroupResult = pcall(player.IsInGroup, player, groupId)
		isInGroup = ok and inGroupResult == true
	elseif RunService:IsStudio() then
		isInGroup = true
	end

	if not isInGroup then
		return { Success = false, Message = "Please join our Roblox Group first to claim this reward!" }
	end

	local failMessage = "Group reward already claimed."
	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.ClaimedGroupReward then
			failMessage = "Group reward already claimed."
			return false
		end
		data.ClaimedGroupReward = true
		grantRewardBundle(data, (GameConfig.Retention.GroupReward :: any) :: RewardBundle)
		return true
	end, "Retention")

	if not ok then
		return { Success = false, Message = failMessage }
	end

	return {
		Success = true,
		Message = "Claimed Group Member reward!",
	}
end

local function handleCompleteTutorial(player: Player): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile is still loading." }
	end
	if profile.CompletedTutorial then
		return { Success = true, Message = "Tutorial already completed." }
	end

	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if data.CompletedTutorial then
			return false
		end
		data.CompletedTutorial = true
		return true
	end, "Retention")

	if not ok then
		return { Success = false, Message = "Could not complete tutorial." }
	end

	return { Success = true, Message = "Tutorial completed!" }
end

--- Validates all 6 PlayerSettings fields strictly before applying partial or full updates.
local function handleUpdateSettings(player: Player, payload: { [string]: any }): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local rawSettings = if type(payload.Settings) == "table" then payload.Settings else payload
	if type(rawSettings) ~= "table" then
		return { Success = false, Message = "Invalid settings payload." }
	end

	local bgmVolume: number? = nil
	local sfxVolume: number? = nil
	local hideOtherUnits: boolean? = nil
	local hideOtherVFX: boolean? = nil
	local hideAuras: boolean? = nil
	local showDamageNumbers: boolean? = nil
	local hasAnyField = false

	if rawSettings.BGMVolume ~= nil then
		if not Remotes.Validators.IsNumber(rawSettings.BGMVolume) then
			return { Success = false, Message = "Invalid BGMVolume value." }
		end
		bgmVolume = math.clamp(rawSettings.BGMVolume :: number, 0, 1)
		hasAnyField = true
	end

	if rawSettings.SFXVolume ~= nil then
		if not Remotes.Validators.IsNumber(rawSettings.SFXVolume) then
			return { Success = false, Message = "Invalid SFXVolume value." }
		end
		sfxVolume = math.clamp(rawSettings.SFXVolume :: number, 0, 1)
		hasAnyField = true
	end

	if rawSettings.HideOtherUnits ~= nil then
		if not Remotes.Validators.IsBoolean(rawSettings.HideOtherUnits) then
			return { Success = false, Message = "Invalid HideOtherUnits value." }
		end
		hideOtherUnits = rawSettings.HideOtherUnits :: boolean
		hasAnyField = true
	end

	if rawSettings.HideOtherVFX ~= nil then
		if not Remotes.Validators.IsBoolean(rawSettings.HideOtherVFX) then
			return { Success = false, Message = "Invalid HideOtherVFX value." }
		end
		hideOtherVFX = rawSettings.HideOtherVFX :: boolean
		hasAnyField = true
	end

	if rawSettings.HideAuras ~= nil then
		if not Remotes.Validators.IsBoolean(rawSettings.HideAuras) then
			return { Success = false, Message = "Invalid HideAuras value." }
		end
		hideAuras = rawSettings.HideAuras :: boolean
		hasAnyField = true
	end

	if rawSettings.ShowDamageNumbers ~= nil then
		if not Remotes.Validators.IsBoolean(rawSettings.ShowDamageNumbers) then
			return { Success = false, Message = "Invalid ShowDamageNumbers value." }
		end
		showDamageNumbers = rawSettings.ShowDamageNumbers :: boolean
		hasAnyField = true
	end

	if not hasAnyField then
		return { Success = false, Message = "No valid settings provided." }
	end

	local ok = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		if bgmVolume ~= nil then
			data.Settings.BGMVolume = bgmVolume
		end
		if sfxVolume ~= nil then
			data.Settings.SFXVolume = sfxVolume
		end
		if hideOtherUnits ~= nil then
			data.Settings.HideOtherUnits = hideOtherUnits
		end
		if hideOtherVFX ~= nil then
			data.Settings.HideOtherVFX = hideOtherVFX
		end
		if hideAuras ~= nil then
			data.Settings.HideAuras = hideAuras
		end
		if showDamageNumbers ~= nil then
			data.Settings.ShowDamageNumbers = showDamageNumbers
		end
		return true
	end, "Settings")

	if not ok then
		return { Success = false, Message = "Failed to save settings." }
	end

	return { Success = true, Message = "Settings updated." }
end

local function handlePromptRobuxItem(player: Player, payload: { [string]: any }): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local profile = reg.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile is still loading." }
	end

	local itemKey = payload.ItemKey or payload.ProductKey or payload.Key
	local dpEntry: DevProductBaseEntry? = nil
	if Remotes.Validators.IsPositiveInt(payload.ProductId) then
		dpEntry = findDevProductByProductId(payload.ProductId :: number)
		if dpEntry then
			itemKey = dpEntry.Key
		end
	end

	if not Remotes.Validators.IsNonEmptyString(itemKey, 64) then
		return { Success = false, Message = "Invalid store item key." }
	end
	local keyStr = itemKey :: string

	local gp = GamepassMap[keyStr]
	if gp then
		if profile.OwnedGamepasses[gp.Key] == true then
			return { Success = false, Message = "You already own this Gamepass." }
		end
		local ok = pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, gp.GamepassId)
		if not ok then
			return { Success = false, Message = "Could not open Gamepass purchase prompt." }
		end
		return { Success = true, Message = "Gamepass prompt opened." }
	end

	if not dpEntry then
		dpEntry = ((DevProducts :: any) :: { [string]: DevProductBaseEntry })[keyStr]
	end
	if not dpEntry then
		return { Success = false, Message = "Store item not found." }
	end

	if dpEntry.Key == DevProducts.DP_ResetPotentialBPlus.Key then
		local rawTargetGUID = payload.TargetUnitGUID or payload.UnitGUID
		if not Remotes.Validators.IsNonEmptyString(rawTargetGUID, 128) then
			return { Success = false, Message = "Please select a valid unit first." }
		end
		local targetUnitGUID = rawTargetGUID :: string

		local dailyCap = GameConfig.ServerLimits.DailyBPlusResetLimit
		if profile.DailyTracking.PotentialResetBPlusCountToday >= dailyCap then
			return {
				Success = false,
				Message = string.format("Daily B+ Potential Reset limit reached (%d/%d).", dailyCap, dailyCap),
			}
		end
		if not profile.Units[targetUnitGUID] then
			return { Success = false, Message = "Target unit not found." }
		end

		local failMessage = "Cannot prepare B+ Potential Reset."
		local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			if data.DailyTracking.PotentialResetBPlusCountToday >= dailyCap then
				failMessage = string.format("Daily B+ Potential Reset limit reached (%d/%d).", dailyCap, dailyCap)
				return false
			end
			if not data.Units[targetUnitGUID] then
				failMessage = "Target unit not found."
				return false
			end
			data.PendingBPlusResetUnitGUID = targetUnitGUID
			return true
		end, "Monetization")

		if not mutated then
			return { Success = false, Message = failMessage }
		end
	end

	local ok = pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, dpEntry.ProductId)
	if not ok then
		return { Success = false, Message = "Could not open product purchase prompt." }
	end
	return { Success = true, Message = "Purchase prompt opened." }
end

local function handleUseBPlusResetVoucher(player: Player, payload: { [string]: any }): ActionResponse
	local reg = registry
	if not reg or not reg.ProfileManager then
		return { Success = false, Message = "Profile service unavailable." }
	end

	local rawTargetGUID = payload.TargetUnitGUID or payload.UnitGUID
	if not Remotes.Validators.IsNonEmptyString(rawTargetGUID, 128) then
		return { Success = false, Message = "Please select a valid unit first." }
	end
	local targetUnitGUID = rawTargetGUID :: string

	local dailyCap = GameConfig.ServerLimits.DailyBPlusResetLimit
	local failMessage = "Cannot use B+ Reset Voucher."
	local newPotential: Types.RankTier? = nil
	local usedCountToday = 0

	local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local vouchers = data.Materials[BPLUS_VOUCHER_MATERIAL_ID] or 0
		if vouchers < 1 then
			failMessage = "You do not have a B+ Reset Voucher."
			return false
		end
		if data.DailyTracking.PotentialResetBPlusCountToday >= dailyCap then
			failMessage = string.format("Daily B+ Potential Reset limit reached (%d/%d).", dailyCap, dailyCap)
			return false
		end

		local applied, rolledRank = tryApplyBPlusRoll(data, targetUnitGUID)
		if not applied or not rolledRank then
			failMessage = "Target unit not found."
			return false
		end

		local remainingVouchers = vouchers - 1
		if remainingVouchers > 0 then
			data.Materials[BPLUS_VOUCHER_MATERIAL_ID] = remainingVouchers
		else
			data.Materials[BPLUS_VOUCHER_MATERIAL_ID] = nil
		end
		newPotential = rolledRank
		usedCountToday = data.DailyTracking.PotentialResetBPlusCountToday
		return true
	end, "Units")

	if not mutated or not newPotential then
		return { Success = false, Message = failMessage }
	end

	refreshSquadStats(player)

	return {
		Success = true,
		Message = string.format("Used B+ Reset Voucher! Potential is now Rank %s.", newPotential),
		Data = {
			UnitGUID = targetUnitGUID,
			NewPotential = newPotential,
			RemainingDailyResets = math.max(0, dailyCap - usedCountToday),
		},
	}
end

local function handleRetentionAction(player: Player, ...: any): ActionResponse
	if not Remotes.CheckRateLimit(player, "RetentionAction", 20, 2) then
		return { Success = false, Message = "Too many requests. Please slow down." }
	end

	local rawPayload, fallbackArg, thirdArg = ...
	local payload: { [string]: any }
	if type(rawPayload) == "table" then
		payload = rawPayload
	elseif type(rawPayload) == "string" then
		payload = { Action = rawPayload }
		if type(fallbackArg) == "table" then
			for k, v in pairs(fallbackArg) do
				payload[k] = v
			end
		elseif fallbackArg ~= nil then
			payload.Arg = fallbackArg
			payload.Code = if type(fallbackArg) == "string" then fallbackArg else nil
			payload.MilestoneIndex = if type(fallbackArg) == "number" then fallbackArg else nil
			payload.TargetUnitGUID = if type(fallbackArg) == "string" then fallbackArg else nil
			payload.ItemKey = if type(fallbackArg) == "string" then fallbackArg else nil
		end
		if type(thirdArg) == "string" then
			payload.TargetUnitGUID = thirdArg
		end
	else
		return { Success = false, Message = "Invalid request payload." }
	end

	local action = payload.Action
	if not Remotes.Validators.IsNonEmptyString(action, 48) then
		return { Success = false, Message = "Missing RetentionAction name." }
	end

	if action == "ClaimDailyLogin" then
		return handleClaimDailyLogin(player)
	elseif action == "ClaimOnlineReward" then
		return handleClaimOnlineReward(player, payload)
	elseif action == "RedeemCode" then
		return handleRedeemCode(player, payload)
	elseif action == "ClaimGroupReward" then
		return handleClaimGroupReward(player)
	elseif action == "CompleteTutorial" then
		return handleCompleteTutorial(player)
	elseif action == "UpdateSettings" then
		return handleUpdateSettings(player, payload)
	elseif action == "PromptRobuxItem" then
		return handlePromptRobuxItem(player, payload)
	elseif action == "UseBPlusResetVoucher" then
		return handleUseBPlusResetVoucher(player, payload)
	end

	return { Success = false, Message = string.format("Unknown RetentionAction '%s'.", tostring(action)) }
end

function MonetizationService.Init(services: Types.ServiceRegistry)
	registry = services
end

function MonetizationService.Start()
	if isStarted then
		return
	end
	isStarted = true

	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(handleGamepassPurchaseFinished)

	local retentionFn = Remotes.GetFunction(Remotes.FunctionNames.RetentionAction)
	retentionFn.OnServerInvoke = handleRetentionAction

	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(syncPlayerGamepasses, player)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		syncedUserIds[player.UserId] = nil
	end)

	for _, existingPlayer in ipairs(Players:GetPlayers()) do
		task.spawn(syncPlayerGamepasses, existingPlayer)
	end

	task.spawn(function()
		local lastClock = os.clock()
		local accumulator = 0
		while isStarted do
			task.wait(1)
			local now = os.clock()
			accumulator += (now - lastClock)
			lastClock = now

			local elapsedSeconds = math.floor(accumulator)
			if elapsedSeconds >= 1 then
				accumulator -= elapsedSeconds
				local reg = registry
				if reg and reg.ProfileManager then
					for _, player in ipairs(Players:GetPlayers()) do
						if player.Parent == Players and reg.ProfileManager.GetProfileData(player) ~= nil then
							reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
								data.DailyTracking.OnlineSecondsToday += elapsedSeconds
								return true
							end, "DailyTracking")
						end
					end
				end
			end
		end
	end)
end

return MonetizationService
