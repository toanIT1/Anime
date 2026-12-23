--!strict
-- Server-authoritative Unit Trait reroll & lock-preference service.
-- Roll rule: 1x TraitShard -> 97% single trait, 3% double distinct traits, NO pity.
-- Protects user-configured rarities/traits (default Legendary + Mythical) unless explicitly confirmed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TraitCatalog = require(ReplicatedStorage.Shared.TraitCatalog)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

export type RollTraitResult = {
	Success: boolean,
	Message: string,
	RequiresConfirm: boolean?,
	ProtectedTraits: { string }?,
	Traits: { string }?,
	IsDoubleRoll: boolean?,
	RemainingShards: number?,
}

local TraitService = {}

local servicesRef: Types.ServiceRegistry? = nil
local isStarted = false
local rng = Random.new()

local function getServices(): Types.ServiceRegistry
	assert(servicesRef ~= nil, "[TraitService] Init(services) must be called first.")
	return servicesRef :: Types.ServiceRegistry
end

local function normalizeLockPrefs(rawPrefs: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(rawPrefs) ~= "table" then
		return TraitCatalog.GetDefaultLockPrefs()
	end
	for key, val in pairs(rawPrefs) do
		if type(key) == "string" and val == true then
			local validRarity = table.find(TraitCatalog.RarityOrder, key :: any) ~= nil
			local validTrait = TraitCatalog.Get(key) ~= nil
			if validRarity or validTrait then
				out[key] = true
			end
		end
	end
	return out
end

function TraitService.RollUnitTrait(
	player: Player,
	unitGUID: string,
	confirmProtected: boolean?,
	rngOverride: (() -> number)?
): RollTraitResult
	local services = getServices()
	if not Remotes.CheckRateLimit(player, "TraitRoll", 25, 2) then
		return { Success = false, Message = "Rolling too fast. Please wait a moment." }
	end
	if not Remotes.Validators.IsNonEmptyString(unitGUID, 128) then
		return { Success = false, Message = "Invalid Unit GUID." }
	end

	local errMsg = "Trait reroll failed."
	local requiresConfirm = false
	local protectedMatches: { string }? = nil
	local rolledTraits: { string }? = nil
	local isDouble = false
	local remainingShards = 0
	local unitName = "Unit"
	local announceMythical = false

	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		local unit = profile.Units[unitGUID]
		if not unit then
			errMsg = "Unit not found in your inventory."
			return false
		end

		local unitDef = GameConfig.Units[unit.UnitId]
		if unitDef then
			unitName = unitDef.Name
		end

		local lockPrefs = profile.TraitLockPrefs
		if type(lockPrefs) ~= "table" then
			lockPrefs = TraitCatalog.GetDefaultLockPrefs()
			profile.TraitLockPrefs = lockPrefs
		end

		local isProtected, matched = TraitCatalog.IsProtected(unit.Traits, lockPrefs)
		if isProtected and confirmProtected ~= true then
			requiresConfirm = true
			protectedMatches = matched
			errMsg = "Unit holds a protected Trait. Confirm to reroll."
			return false
		end

		local shardId = TraitCatalog.REROLL_MATERIAL_ID
		local cost = TraitCatalog.REROLL_COST
		local stock = math.floor(profile.Materials[shardId] or 0)
		remainingShards = stock
		if stock < cost then
			errMsg = string.format("Not enough Trait Shards (need %d, have %d).", cost, stock)
			return false
		end

		local nextRand = rngOverride or function(): number
			return rng:NextNumber()
		end
		local newTraits, rolledDouble = TraitCatalog.RollTraits(nextRand)

		profile.Materials[shardId] = stock - cost
		unit.Traits = newTraits
		remainingShards = stock - cost
		rolledTraits = newTraits
		isDouble = rolledDouble

		for _, tid in ipairs(newTraits) do
			local td = TraitCatalog.Get(tid)
			if td and td.Rarity == "Mythical" then
				announceMythical = true
				break
			end
		end
		return true
	end, "Traits")

	if not ok then
		return {
			Success = false,
			Message = errMsg,
			RequiresConfirm = requiresConfirm,
			ProtectedTraits = protectedMatches,
			RemainingShards = remainingShards,
		}
	end

	services.InventoryService.RefreshActiveSquadStats(player)

	if rolledTraits and (announceMythical or isDouble) then
		local ev = Remotes.GetEvent(Remotes.EventNames.TraitGlobalAnnounce)
		ev:FireAllClients({
			PlayerName = player.DisplayName,
			UnitName = unitName,
			Traits = rolledTraits,
			IsDoubleRoll = isDouble,
			HasMythical = announceMythical,
		})
	end

	return {
		Success = true,
		Message = if isDouble then "JACKPOT! Rolled Dual Traits!" else "Trait rerolled!",
		Traits = rolledTraits,
		IsDoubleRoll = isDouble,
		RemainingShards = remainingShards,
	}
end

function TraitService.UpdateLockPrefs(player: Player, rawPrefs: any): { Success: boolean, Message: string, LockPrefs: { [string]: boolean }? }
	local services = getServices()
	if not Remotes.CheckRateLimit(player, "TraitLockPrefs", 15, 2) then
		return { Success = false, Message = "Updating lock settings too fast." }
	end
	local normalized = normalizeLockPrefs(rawPrefs)
	local ok = services.ProfileManager.MutateProfile(player, function(profile: Types.PlayerProfileData): boolean
		profile.TraitLockPrefs = normalized
		return true
	end, "Traits")
	if not ok then
		return { Success = false, Message = "Failed to save lock preferences." }
	end
	return { Success = true, Message = "Lock preferences updated.", LockPrefs = normalized }
end

local function handleTraitAction(player: Player, payload: any): any
	if not Remotes.Validators.IsTable(payload) then
		return { Success = false, Message = "Invalid request payload." }
	end
	local action = payload.Action
	if not Remotes.Validators.IsNonEmptyString(action, 32) then
		return { Success = false, Message = "Missing Action." }
	end

	if action == "Roll" then
		local unitGUID = payload.UnitGUID
		local confirm = payload.ConfirmProtected == true
		return TraitService.RollUnitTrait(player, unitGUID, confirm, nil)
	elseif action == "UpdateLockPrefs" then
		return TraitService.UpdateLockPrefs(player, payload.LockPrefs)
	elseif action == "GetCatalog" then
		local profile = getServices().ProfileManager.GetProfileData(player)
		local lockPrefs = if profile and type(profile.TraitLockPrefs) == "table"
			then profile.TraitLockPrefs
			else TraitCatalog.GetDefaultLockPrefs()
		return {
			Success = true,
			DoubleChance = TraitCatalog.DOUBLE_TRAIT_CHANCE,
			RerollMaterialId = TraitCatalog.REROLL_MATERIAL_ID,
			RerollCost = TraitCatalog.REROLL_COST,
			LockPrefs = lockPrefs,
		}
	end
	return { Success = false, Message = "Unknown TraitAction: " .. tostring(action) }
end

function TraitService.Init(services: Types.ServiceRegistry)
	servicesRef = services
end

function TraitService.Start()
	if isStarted then
		return
	end
	isStarted = true
	Remotes.GetFunction(Remotes.FunctionNames.TraitAction).OnServerInvoke = handleTraitAction
end

return TraitService
