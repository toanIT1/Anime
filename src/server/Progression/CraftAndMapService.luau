--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local CraftAndMapService = {}

local services: Types.ServiceRegistry

local WORLD_PREREQUISITES: { [Types.WorldId]: Types.WorldId } = {
	OnePiece = "DragonBall",
	JujutsuKaisen = "OnePiece",
}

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

local function isNearValidLobbyPortal(hrp: BasePart, targetWorldId: Types.WorldId): boolean
	local playerPos = hrp.Position
	local portalFolderNames = { "Portals", "LobbyPortals", "WorldPortals" }

	for _, folderName in ipairs(portalFolderNames) do
		local folder = Workspace:FindFirstChild(folderName)
		if folder then
			for _, child in ipairs(folder:GetDescendants()) do
				if child:IsA("BasePart") then
					local attrWorld = child:GetAttribute("WorldId")
					if attrWorld == targetWorldId or child.Name == targetWorldId or child.Name == (targetWorldId .. "Portal") then
						if (playerPos - child.Position).Magnitude <= 35 then
							return true
						end
					end
				end
			end
		end
	end

	-- Fallback when physical portal parts are not tagged: player must be inside Lobby hub bounds
	return Vector3.new(playerPos.X, 0, playerPos.Z).Magnitude <= 210
end

local function handleCraftMythicalUnit(player: Player, payload: any): { Success: boolean, Message: string, Unit: Types.UnitInstance? }
	if not Remotes.CheckRateLimit(player, "CraftMythicalUnit", 5, 2) then
		return { Success = false, Message = "Too many craft requests. Please wait." }
	end

	if not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid request payload." }
	end

	local worldId = payload.WorldId
	local fodderGUIDs = payload.FodderGUIDs

	if not Remotes.Validators.IsNonEmptyString(worldId, 32) then
		return { Success = false, Message = "Invalid WorldId." }
	end

	local recipe = (GameConfig.CraftRecipes :: { [string]: any })[worldId]
	if not recipe then
		return { Success = false, Message = "No craft recipe found for this world." }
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

			table.insert(fodderUnits, unit)
		end

		if profile.Currencies.Gold < recipe.GoldCost then
			failMessage = string.format("Insufficient Gold (need %d).", recipe.GoldCost)
			return false
		end
		if profile.Currencies.TrialShards < recipe.RequiredTrialShards then
			failMessage = string.format("Insufficient Trial Shards (need %d).", recipe.RequiredTrialShards)
			return false
		end
		if profile.Currencies.RaidShards < recipe.RequiredRaidShards then
			failMessage = string.format("Insufficient Raid Shards (need %d).", recipe.RequiredRaidShards)
			return false
		end

		local matCount = profile.Materials[recipe.RequiredMaterialId] or 0
		if matCount < recipe.RequiredMaterialCount then
			failMessage = string.format("Insufficient %s (need %d).", recipe.RequiredMaterialId, recipe.RequiredMaterialCount)
			return false
		end

		-- Deduct currencies and materials
		profile.Currencies.Gold -= recipe.GoldCost
		profile.Currencies.TrialShards -= recipe.RequiredTrialShards
		profile.Currencies.RaidShards -= recipe.RequiredRaidShards
		profile.Materials[recipe.RequiredMaterialId] = matCount - recipe.RequiredMaterialCount

		-- Unequip any gear back to inventory and delete fodder units
		for _, unit in ipairs(fodderUnits) do
			if unit.EquippedGear then
				for _, equipGuid in pairs(unit.EquippedGear) do
					if type(equipGuid) == "string" and profile.Equipments[equipGuid] then
						profile.Equipments[equipGuid].EquippedByUnitGUID = nil
					end
				end
			end
			profile.Units[unit.GUID] = nil
		end

		local newUnit: Types.UnitInstance = {
			GUID = HttpService:GenerateGUID(false),
			UnitId = recipe.ResultUnitId,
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

local function handleClaimWorldIndexReward(player: Player, worldId: any): { Success: boolean, Message: string }
	if not Remotes.CheckRateLimit(player, "ClaimWorldIndexReward", 5, 2) then
		return { Success = false, Message = "Too many requests. Please wait." }
	end

	if not Remotes.Validators.IsNonEmptyString(worldId, 32) then
		return { Success = false, Message = "Invalid WorldId." }
	end

	local worldCfg = (GameConfig.Worlds :: { [string]: any })[worldId]
	if not worldCfg or not worldCfg.IndexCompletionBonus then
		return { Success = false, Message = "This world does not have an index completion reward." }
	end

	local typedWorldId = worldId :: Types.WorldId
	local failMessage = "Cannot claim index reward."

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		if profile.ClaimedWorldIndexRewards[typedWorldId] then
			failMessage = "World index reward already claimed."
			return false
		end

		local baseCount = 0
		for _, unitDef in pairs(GameConfig.Units) do
			if unitDef.IsBaseIndexUnit and unitDef.WorldId == typedWorldId then
				baseCount += 1
				if not profile.DiscoveredIndex[unitDef.Id] then
					failMessage = "Discover all 9 base units in this world before claiming."
					return false
				end
			end
		end

		if baseCount < 9 then
			failMessage = "World base index configuration incomplete."
			return false
		end

		profile.ClaimedWorldIndexRewards[typedWorldId] = true
		profile.Currencies.Gold += worldCfg.IndexCompletionBonus.RewardGold
		profile.Currencies.Gems += worldCfg.IndexCompletionBonus.RewardGems

		return true
	end, nil)

	if ok then
		services.InventoryService.RefreshActiveSquadStats(player)
		return {
			Success = true,
			Message = string.format("Claimed %s Index Completion Reward!", worldCfg.DisplayName),
		}
	end

	return { Success = false, Message = failMessage }
end

function CraftAndMapService.UnlockWorld(player: Player, worldId: any): { Success: boolean, Message: string }
	if not Remotes.Validators.IsNonEmptyString(worldId, 32) then
		return { Success = false, Message = "Invalid WorldId." }
	end

	local worldCfg = (GameConfig.Worlds :: { [string]: any })[worldId]
	if not worldCfg then
		return { Success = false, Message = "Unknown world." }
	end

	local typedWorldId = worldId :: Types.WorldId
	local failMessage = "Failed to unlock world."

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		if profile.UnlockedWorlds[typedWorldId] then
			failMessage = "World is already unlocked."
			return false
		end

		local prereq = WORLD_PREREQUISITES[typedWorldId]
		if prereq and not profile.UnlockedWorlds[prereq] then
			local prereqCfg = (GameConfig.Worlds :: { [string]: any })[prereq]
			local prereqName = if prereqCfg then prereqCfg.DisplayName else prereq
			failMessage = string.format("Unlock %s first.", prereqName)
			return false
		end

		local cost = worldCfg.UnlockGold or 0
		if profile.Currencies.Gold < cost then
			failMessage = string.format("Need %d Gold to unlock %s.", cost, worldCfg.DisplayName)
			return false
		end

		profile.Currencies.Gold -= cost
		profile.UnlockedWorlds[typedWorldId] = true
		return true
	end, nil)

	if ok then
		return {
			Success = true,
			Message = string.format("Unlocked %s!", worldCfg.DisplayName),
		}
	end

	return { Success = false, Message = failMessage }
end

local function handleUnlockWorld(player: Player, worldId: any): { Success: boolean, Message: string }
	if not Remotes.CheckRateLimit(player, "UnlockWorld", 5, 2) then
		return { Success = false, Message = "Too many requests. Please wait." }
	end
	return CraftAndMapService.UnlockWorld(player, worldId)
end

function CraftAndMapService.TeleportWorld(player: Player, worldId: any): { Success: boolean, Message: string }
	if not Remotes.Validators.IsNonEmptyString(worldId, 32) then
		return { Success = false, Message = "Invalid WorldId." }
	end

	local worldCfg = (GameConfig.Worlds :: { [string]: any })[worldId]
	if not worldCfg then
		return { Success = false, Message = "Unknown world." }
	end

	local activeMode = services.CombatService.GetPlayerMode(player)
	if activeMode == "Trial" or activeMode == "Raid" then
		return { Success = false, Message = "Cannot teleport while in Trial or Raid." }
	end

	local profile = services.ProfileManager.GetProfileData(player)
	if not profile then
		return { Success = false, Message = "Profile not loaded." }
	end

	local typedWorldId = worldId :: Types.WorldId
	if typedWorldId ~= "Lobby" and not Workspace:FindFirstChild(typedWorldId) then
		return { Success = false, Message = string.format("%s map is not active in this hub.", worldCfg.DisplayName) }
	end
	if typedWorldId ~= "Lobby" and not profile.UnlockedWorlds[typedWorldId] then
		return { Success = false, Message = "World is not unlocked yet." }
	end

	local character = player.Character
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp or not hrp:IsA("BasePart") then
		return { Success = false, Message = "Character is not ready." }
	end

	local hasFastTeleportVIP = profile.OwnedGamepasses["GP_FastTeleportVIP"] == true
	if typedWorldId ~= "Lobby" and not hasFastTeleportVIP then
		if not isNearValidLobbyPortal(hrp, typedWorldId) then
			return { Success = false, Message = "Requires Instant Teleport VIP or use a Lobby Portal." }
		end
	end

	local spawnPos: Vector3 = worldCfg.SpawnPosition
	hrp.CFrame = CFrame.new(spawnPos)

	local runtimeStates = services.CombatService.GetSquadRuntimeStates(player)
	if runtimeStates then
		local idx = 0
		for _, state in pairs(runtimeStates) do
			idx += 1
			local offset = Vector3.new((idx - 1) * 4 - 4, 0, 4)
			state.Position = spawnPos + offset
		end
	end

	return {
		Success = true,
		Message = string.format("Teleported to %s.", worldCfg.DisplayName),
	}
end

local function handleTeleportWorld(player: Player, worldId: any): { Success: boolean, Message: string }
	if not Remotes.CheckRateLimit(player, "TeleportWorld", 5, 2) then
		return { Success = false, Message = "Too many requests. Please wait." }
	end
	return CraftAndMapService.TeleportWorld(player, worldId)
end

function CraftAndMapService.Init(registry: Types.ServiceRegistry)
	services = registry
end

function CraftAndMapService.Start()
	Remotes.GetFunction("CraftMythicalUnit").OnServerInvoke = handleCraftMythicalUnit
	Remotes.GetFunction("ClaimWorldIndexReward").OnServerInvoke = handleClaimWorldIndexReward
	Remotes.GetFunction("UnlockWorld").OnServerInvoke = handleUnlockWorld
	Remotes.GetFunction("TeleportWorld").OnServerInvoke = handleTeleportWorld
end

return CraftAndMapService
