--!strict
-- Single server owner for UseConsumable remote and active consumable buff queries.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type UseConsumableRequest = {
	ItemId: string,
	RequestId: string,
	UnitGUID: string?,
}

export type UseConsumableResult = {
	Success: boolean,
	Message: string,
	ItemId: string,
	Remaining: number,
	ExpiresAt: number?,
	Changed: boolean?,
}

type IdempotencyEntry = {
	Fingerprint: string,
	Result: UseConsumableResult,
	StoredAt: number,
}

local POTION_DURATION_SEC = 1800
local POTION_MAX_REMAINING_SEC = 7200
local IDEMPOTENCY_MAX_ENTRIES = 32
local IDEMPOTENCY_TTL_SEC = 120

local STAT_REROLL_WEIGHTS: { { Rank: Types.RankTier, Weight: number } } = {
	{ Rank = "D", Weight = 8 },
	{ Rank = "C", Weight = 32 },
	{ Rank = "B", Weight = 38 },
	{ Rank = "A", Weight = 18 },
	{ Rank = "S", Weight = 4 },
}

local POTENTIAL_PROMOTE: { [Types.RankTier]: { Next: Types.RankTier, Chance: number }? } = {
	D = { Next = "C", Chance = 1.00 },
	C = { Next = "B", Chance = 0.60 },
	B = { Next = "A", Chance = 0.30 },
	A = { Next = "S", Chance = 0.10 },
	S = nil,
}

local FORGE_ONLY_ITEMS: { [string]: boolean } = {
	ForgeProtectionScroll = true,
	IronHammer = true,
	MasterHammer = true,
	AstralHammer = true,
}

local ConsumableService = {}

local servicesRef: Types.ServiceRegistry? = nil
local started = false
local playerRemovingConn: RBXScriptConnection? = nil
local inFlightPlayers: { [Player]: boolean } = {}
local idempotencyCache: { [Player]: { Entries: { IdempotencyEntry }, ById: { [string]: IdempotencyEntry? } } } = {}
local rng = Random.new()

local function getTimeNow(): number
	return os.time()
end

local function isValidId(s: any, maxLen: number): boolean
	return type(s) == "string" and #s > 0 and #s <= maxLen
end

local function rollWeightedStatRank(): Types.RankTier
	local roll = rng:NextNumber(0, 100)
	local cumulative = 0
	for _, entry in STAT_REROLL_WEIGHTS do
		cumulative += entry.Weight
		if roll < cumulative then
			return entry.Rank
		end
	end
	return "C"
end

local function pruneCache(player: Player, now: number)
	local bucket = idempotencyCache[player]
	if not bucket then
		return
	end
	local i = 1
	while i <= #bucket.Entries do
		local e = bucket.Entries[i]
		if (now - e.StoredAt) > IDEMPOTENCY_TTL_SEC then
			table.remove(bucket.Entries, i)
			local sep = string.find(e.Fingerprint, "|", 1, true)
			local oldId = if sep then string.sub(e.Fingerprint, 1, sep - 1) else e.Fingerprint
			bucket.ById[oldId] = nil
		else
			i += 1
		end
	end
end

local function getCachedResult(player: Player, requestId: string, fingerprint: string, now: number): (boolean, UseConsumableResult?)
	pruneCache(player, now)
	local bucket = idempotencyCache[player]
	if not bucket then
		return false, nil
	end
	local entry = bucket.ById[requestId]
	if not entry then
		return false, nil
	end
	if entry.Fingerprint ~= fingerprint then
		return true, {
			Success = false,
			Message = "RequestId already used with different parameters.",
			ItemId = "",
			Remaining = 0,
		}
	end
	return true, table.clone(entry.Result)
end

local function storeCachedResult(player: Player, requestId: string, fingerprint: string, result: UseConsumableResult, now: number)
	local bucket = idempotencyCache[player]
	if not bucket then
		bucket = { Entries = {}, ById = {} }
		idempotencyCache[player] = bucket
	end
	if #bucket.Entries >= IDEMPOTENCY_MAX_ENTRIES then
		local oldest = table.remove(bucket.Entries, 1)
		if oldest ~= nil then
			local sep = string.find(oldest.Fingerprint, "|", 1, true)
			local oldId = if sep then string.sub(oldest.Fingerprint, 1, sep - 1) else oldest.Fingerprint
			bucket.ById[oldId] = nil
		end
	end
	local entry: IdempotencyEntry = {
		Fingerprint = fingerprint,
		Result = table.clone(result),
		StoredAt = now,
	}
	table.insert(bucket.Entries, entry)
	bucket.ById[requestId] = entry
end

-- Pure active-buff queries (safe to call from GachaService, CombatService, TowerService).
function ConsumableService.GetActiveLuckMultiplier(profile: Types.PlayerProfileData, nowUnix: number?): number
	local now = nowUnix or getTimeNow()
	local map = profile.ActiveConsumableUntil
	local untilTs = if map then map.LuckPotion_30m else nil
	if type(untilTs) == "number" and untilTs > now then
		return 1.20
	end
	return 1.0
end

function ConsumableService.GetActiveDamageBonus(profile: Types.PlayerProfileData, nowUnix: number?): number
	local now = nowUnix or getTimeNow()
	local map = profile.ActiveConsumableUntil
	local untilTs = if map then map.DamagePotion_30m else nil
	if type(untilTs) == "number" and untilTs > now then
		return 0.15
	end
	return 0.0
end

function ConsumableService.GetActiveCoinBonus(profile: Types.PlayerProfileData, nowUnix: number?): number
	local now = nowUnix or getTimeNow()
	local map = profile.ActiveConsumableUntil
	local untilTs = if map then map.CoinPotion_30m else nil
	if type(untilTs) == "number" and untilTs > now then
		return 0.20
	end
	return 0.0
end

function ConsumableService.GetActiveSpeedBonus(profile: Types.PlayerProfileData, nowUnix: number?): number
	local now = nowUnix or getTimeNow()
	local map = profile.ActiveConsumableUntil
	local untilTs = if map then map.SwiftnessElixir_30m else nil
	if type(untilTs) == "number" and untilTs > now then
		return 0.18
	end
	return 0.0
end

function ConsumableService.GetActiveBossDamageBonus(profile: Types.PlayerProfileData, nowUnix: number?): number
	local now = nowUnix or getTimeNow()
	local map = profile.ActiveConsumableUntil
	local untilTs = if map then map.BossSlayerTonic_30m else nil
	if type(untilTs) == "number" and untilTs > now then
		return 0.25
	end
	return 0.0
end

function ConsumableService.ExecuteUse(
	player: Player,
	rawPayload: any,
	nowUnix: number?,
	rngOverride: (() -> number)?
): UseConsumableResult
	local reg = servicesRef
	if not reg then
		return { Success = false, Message = "ConsumableService unavailable.", ItemId = "", Remaining = 0 }
	end
	if type(rawPayload) ~= "table" then
		return { Success = false, Message = "Invalid request payload.", ItemId = "", Remaining = 0 }
	end
	local itemId = rawPayload.ItemId
	local requestId = rawPayload.RequestId
	local unitGUID = rawPayload.UnitGUID
	if not isValidId(itemId, 64) or not isValidId(requestId, 64) then
		return { Success = false, Message = "Invalid ItemId or RequestId.", ItemId = if type(itemId) == "string" then itemId else "", Remaining = 0 }
	end
	if unitGUID ~= nil and not isValidId(unitGUID, 64) then
		return { Success = false, Message = "Invalid UnitGUID.", ItemId = itemId, Remaining = 0 }
	end

	local now = nowUnix or getTimeNow()
	local fingerprint = requestId .. "|" .. itemId .. "|" .. (unitGUID or "")
	local hit, cached = getCachedResult(player, requestId, fingerprint, now)
	if hit and cached then
		return cached
	end

	if FORGE_ONLY_ITEMS[itemId] then
		local msg = if itemId == "ForgeProtectionScroll"
			then "Use ForgeProtectionScroll inside EnhanceEquipment (+4, +5, or +6)."
			else "Hammers are used inside EnhanceEquipment at the Forge."
		return { Success = false, Message = msg, ItemId = itemId, Remaining = 0 }
	end

	local cfg = (GameConfig.Consumables :: { [string]: { Name: string, DurationSec: number?, Target: string } })[itemId]
	if not cfg then
		return { Success = false, Message = "Unknown consumable item.", ItemId = itemId, Remaining = 0 }
	end

	local failMessage = "Could not use consumable."
	local remaining = 0
	local expiresAt: number? = nil
	local changed: boolean? = nil

	local mutated = reg.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local stock = math.floor(data.Materials[itemId] or 0)
		remaining = stock
		if stock < 1 then
			failMessage = "Not enough " .. cfg.Name .. "."
			return false
		end

		if cfg.Target == "Self" then
			if not data.ActiveConsumableUntil then
				data.ActiveConsumableUntil = {}
			end
			local oldEnd = data.ActiveConsumableUntil[itemId] or 0
			if oldEnd ~= oldEnd or oldEnd < 0 or oldEnd == math.huge then
				oldEnd = 0
			end
			local base = math.max(now, oldEnd)
			local newEnd = base + (cfg.DurationSec or POTION_DURATION_SEC)
			if newEnd > now + POTION_MAX_REMAINING_SEC then
				failMessage = cfg.Name .. " duration cap (2 hours) reached."
				return false
			end
			data.Materials[itemId] = stock - 1
			data.ActiveConsumableUntil[itemId] = newEnd
			remaining = stock - 1
			expiresAt = newEnd
			changed = true
			return true
		end

		if cfg.Target == "Unit" then
			if not unitGUID then
				failMessage = "Select a target unit."
				return false
			end
			local unit = data.Units[unitGUID]
			if not unit then
				failMessage = "Unit not owned."
				return false
			end
			if unit.IsLocked then
				failMessage = "Unlock this unit before using " .. cfg.Name .. "."
				return false
			end
			if reg.InventoryService.IsUnitAssignedToMine(data, unitGUID) then
				failMessage = "Cannot use on a unit currently mining."
				return false
			end
			local inActiveSquad = table.find(data.ActiveSquad, unitGUID) ~= nil
			if inActiveSquad and reg.CombatService.GetPlayerMode(player) == "Tower" then
				failMessage = "Cannot use on a unit deployed in active Tower."
				return false
			end

			if itemId == "StatRerollCrystal" then
				local newDmg = rollWeightedStatRank()
				local newHP = rollWeightedStatRank()
				local newSpd = rollWeightedStatRank()
				data.Materials[itemId] = stock - 1
				unit.StatRanks = { Damage = newDmg, HP = newHP, Speed = newSpd }
				remaining = stock - 1
				changed = true
				return true
			elseif itemId == "PotentialScroll" then
				local rule = POTENTIAL_PROMOTE[unit.Potential]
				if not rule then
					failMessage = "Unit is already at maximum Potential (S)."
					return false
				end
				data.Materials[itemId] = stock - 1
				remaining = stock - 1
				local roll = if rngOverride then rngOverride() else rng:NextNumber()
				if roll < rule.Chance then
					unit.Potential = rule.Next
					changed = true
				else
					changed = false
				end
				return true
			end
		end

		if cfg.Target == "BattleSupply" then
			if not data.BattleDropStock then
				data.BattleDropStock = {}
			end
			local stockMap = data.BattleDropStock :: { [string]: number }
			local dropKey = if itemId == "BattleDropPack_Fire"
				then "FireBomb"
				elseif itemId == "BattleDropPack_Frost" then "FrostBomb"
				else "EnergyOrb"
			data.Materials[itemId] = stock - 1
			stockMap[dropKey] = (stockMap[dropKey] or 0) + 3
			remaining = stock - 1
			changed = true
			return true
		end

		if cfg.Target == "Crate" then
			data.Materials[itemId] = stock - 1
			remaining = stock - 1
			local roll = if rngOverride then rngOverride() else rng:NextNumber()
			if itemId == "ChapterSupplyCrate" then
				data.Currencies.TowerCoin += 3500
				data.Materials.CopperOre = (data.Materials.CopperOre or 0) + 8
				data.Materials.IronOre = (data.Materials.IronOre or 0) + 5
				data.Materials.TraitDust = (data.Materials.TraitDust or 0) + 3
				local bonusHerb = if roll < 0.34 then "BlazeHerb" elseif roll < 0.67 then "FrostCrystal" else "AetherDust"
				data.Materials[bonusHerb] = (data.Materials[bonusHerb] or 0) + 3
			elseif itemId == "BossRelicCrate" then
				local shardGrant = if roll < 0.35 then 2 else 1
				data.Currencies.Gems += 65
				data.Materials.TraitShard = (data.Materials.TraitShard or 0) + shardGrant
				data.Materials.BossEssence = (data.Materials.BossEssence or 0) + 2
				if roll > 0.70 then
					data.Materials.StatRerollCrystal = (data.Materials.StatRerollCrystal or 0) + 1
				end
			end
			changed = true
			return true
		end

		failMessage = "Unsupported consumable target."
		return false
	end, "Inventory")

	if not mutated then
		return {
			Success = false,
			Message = failMessage,
			ItemId = itemId,
			Remaining = remaining,
		}
	end

	if cfg.Target == "Unit" and changed then
		reg.InventoryService.RefreshActiveSquadStats(player)
	end

	local msg = if changed == false
		then cfg.Name .. " failed to promote Potential (consumed 1)."
		elseif expiresAt then string.format("Activated %s!", cfg.Name)
		else string.format("Used %s!", cfg.Name)

	local result: UseConsumableResult = {
		Success = true,
		Message = msg,
		ItemId = itemId,
		Remaining = remaining,
		ExpiresAt = expiresAt,
		Changed = changed,
	}
	storeCachedResult(player, requestId, fingerprint, result, now)
	return result
end

local function handleUseConsumable(player: Player, payload: any): UseConsumableResult
	if not Remotes.CheckRateLimit(player, "UseConsumable", 4, 2) then
		return { Success = false, Message = "Too many requests.", ItemId = "", Remaining = 0 }
	end
	if inFlightPlayers[player] then
		return { Success = false, Message = "Another consumable action is in progress.", ItemId = "", Remaining = 0 }
	end
	inFlightPlayers[player] = true
	local ok, result = pcall(ConsumableService.ExecuteUse, player, payload)
	inFlightPlayers[player] = nil
	if not ok then
		return { Success = false, Message = "Consumable processing error.", ItemId = "", Remaining = 0 }
	end
	return result
end

function ConsumableService.Init(services: Types.ServiceRegistry)
	servicesRef = services
end

function ConsumableService.Start()
	if started then
		return
	end
	started = true
	Remotes.GetFunction(Remotes.FunctionNames.UseConsumable).OnServerInvoke = handleUseConsumable
	if playerRemovingConn then
		playerRemovingConn:Disconnect()
	end
	playerRemovingConn = Players.PlayerRemoving:Connect(function(player: Player)
		inFlightPlayers[player] = nil
		idempotencyCache[player] = nil
	end)
end

return ConsumableService
