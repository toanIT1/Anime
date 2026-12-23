--!strict

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Types = require(ReplicatedStorage.Shared.Types)
local ProfileMigration = require(script.Parent.ProfileMigration)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DATASTORE_NAME = "AnimeMultiverseSquad_PlayerData_v2"
local SESSION_LOCK_TIMEOUT_SECONDS = 300
local MAX_LOAD_ATTEMPTS = 8
local LOAD_RETRY_DELAY_SECONDS = 1.5
local BIND_TO_CLOSE_TIMEOUT_SECONDS = 25
local MAX_OFFLINE_MINE_SECONDS = 86400 -- 24h offline cap per collection window

local SERVER_SESSION_ID: string = if game.JobId ~= ""
	then game.JobId
	else ("Studio_" .. HttpService:GenerateGUID(false))

local VALID_CURRENCIES: { [string]: boolean } = {
	TowerCoin = true,
	Gems = true,
}

type StoredRecord = {
	SessionOwnerJobId: string?,
	SessionTimestamp: number?,
	Data: { [string]: any },
}

type PlayerSessionState = {
	Profile: Types.PlayerProfileData?,
	IsLoading: boolean,
	IsSaving: boolean,
	IsDirty: boolean,
	Removed: boolean,
	LockAcquired: boolean,
	LockReleased: boolean,
	TeleportLocked: boolean,
	LastSaveTime: number,
}

local function makeDefaultMineZones(): { [number]: Types.MineZoneSaveState }
	local nowUnix = os.time()
	return {
		[1] = {
			ZoneIndex = 1,
			Unlocked = true,
			AssignedUnitGUIDs = {},
			StoredOres = {},
			LastTickUnix = nowUnix,
			StorageLevel = 1,
			SpeedLevel = 1,
			SlotLevel = 1,
		},
		[2] = {
			ZoneIndex = 2,
			Unlocked = false,
			AssignedUnitGUIDs = {},
			StoredOres = {},
			LastTickUnix = nowUnix,
			StorageLevel = 1,
			SpeedLevel = 1,
			SlotLevel = 1,
		},
		[3] = {
			ZoneIndex = 3,
			Unlocked = false,
			AssignedUnitGUIDs = {},
			StoredOres = {},
			LastTickUnix = nowUnix,
			StorageLevel = 1,
			SpeedLevel = 1,
			SlotLevel = 1,
		},
	}
end

local DEFAULT_PROFILE_TEMPLATE: Types.PlayerProfileData = {
	Currencies = {
		TowerCoin = 600,
		Gems = 150,
	},
	Materials = {},
	ActiveConsumableUntil = {},
	HighestTowerFloor = 0,
	UnlockedCheckpoints = {
		[1] = true,
	},
	ClaimedTowerMilestones = {},
	CompletedTowerChapters = {},
	TraitLockPrefs = {
		Legendary = true,
		Mythical = true,
	},
	BattleDropStock = {
		FireBomb = 2,
		FrostBomb = 2,
		EnergyOrb = 2,
	},
	SoulTowerLevel = 1,
	ForgeLevel = 1,
	ForgeXP = 0,
	MineZones = makeDefaultMineZones(),
	TowerFormation = {},

	Units = {},
	Equipments = {},
	ActiveSquad = {},
	SquadPresets = {},

	DiscoveredIndex = {},
	ClaimedSeriesIndexRewards = {},
	PityCounters = {
		Legendary = 0,
		Mythical = 0,
		ActiveStage = "Legendary" :: Types.PityStage,
	},
	AutoGacha = {
		AutoOpenEnabled = false,
		AutoDeleteRarities = {},
		AutoFuseRarities = {},
		TargetFuseUnitGUID = nil,
	},

	Achievements = {
		PlaytimeSeconds = 0,
		MonstersKilled = 0,
		HighestTowerFloor = 0,
		TotalSummons = 0,
		TotalBossesCleared = 0,
		ClaimedTiers = {
			Playtime = 0,
			Kills = 0,
			TowerFloor = 0,
			Summons = 0,
			TowerBosses = 0,
		} :: { [Types.AchievementBranch]: number },
	},

	DailyTracking = {
		LastDayKeyUTC = 0,
		PotentialResetBPlusCountToday = 0,
		DailyRaidRunsToday = 0,
		LoginStreak = 1,
		ClaimedDailyLoginToday = false,
		OnlineSecondsToday = 0,
		ClaimedOnlineRewardsToday = {},
	},

	ProcessedReceipts = {},
	RedeemedCodes = {},
	ClaimedGroupReward = false,
	CompletedTutorial = false,
	OwnedGamepasses = {},
	PendingBPlusResetUnitGUID = nil,
	Settings = {
		BGMVolume = 0.5,
		SFXVolume = 0.75,
		HideOtherUnits = false,
		HideOtherVFX = false,
		HideAuras = false,
		ShowDamageNumbers = true,
		VFXQuality = "High",
	},
}

local ProfileManager = {}

local initialized = false
local started = false
local isShuttingDown = false

local dataStore: GlobalDataStore? = nil
local useMockStore = false
local warnedMockStore = false
local mockStore: { [string]: StoredRecord } = {}

local activeProfiles: { [Player]: Types.PlayerProfileData } = {}
local playerSessions: { [Player]: PlayerSessionState } = {}

local playerAddedConn: RBXScriptConnection? = nil
local playerRemovingConn: RBXScriptConnection? = nil

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function getCurrentDayKeyUTC(): number
	return math.floor(os.time() / 86400)
end

local function getStoreKey(player: Player): string
	return "Player_" .. tostring(player.UserId)
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		if type(value) == "number" and not isFiniteNumber(value) then
			return 0
		end
		return value
	end

	local copy: { [any]: any } = {}
	for k, v in pairs(value :: { [any]: any }) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function sanitizeForDataStore(value: any): any
	if type(value) ~= "table" then
		if type(value) == "number" and not isFiniteNumber(value) then
			return 0
		end
		return value
	end

	local out: { [any]: any } = {}
	for k, v in pairs(value :: { [any]: any }) do
		out[k] = sanitizeForDataStore(v)
	end
	return out
end

local function serializeNumberMap(rawMap: any): { [string]: any }
	local out: { [string]: any } = {}
	if type(rawMap) ~= "table" then
		return out
	end
	for k, v in pairs(rawMap :: { [any]: any }) do
		out[tostring(k)] = sanitizeForDataStore(v)
	end
	return out
end

local function deserializeNumberMap(raw: any): { [number]: any }
	local out: { [number]: any } = {}
	if type(raw) ~= "table" then
		return out
	end
	for k, v in pairs(raw :: { [any]: any }) do
		if type(k) == "number" then
			out[k] = deepCopy(v)
		elseif type(k) == "string" then
			local numKey = tonumber(k)
			if numKey ~= nil then
				out[numKey] = deepCopy(v)
			end
		end
	end
	return out
end

local function serializeProfileForStore(profile: Types.PlayerProfileData): { [string]: any }
	local serialized = sanitizeForDataStore(profile) :: { [string]: any }
	serialized.UnlockedCheckpoints = serializeNumberMap(profile.UnlockedCheckpoints)
	serialized.ClaimedTowerMilestones = serializeNumberMap(profile.ClaimedTowerMilestones or {})
	serialized.CompletedTowerChapters = serializeNumberMap(profile.CompletedTowerChapters or {})
	serialized.MineZones = serializeNumberMap(profile.MineZones)
	serialized.SquadPresets = serializeNumberMap(profile.SquadPresets)
	if type(serialized.DailyTracking) == "table" then
		serialized.DailyTracking.ClaimedOnlineRewardsToday =
			serializeNumberMap(profile.DailyTracking.ClaimedOnlineRewardsToday)
	end
	return serialized
end

local function reconcileTable(targetRaw: any, templateRaw: any)
	local target = targetRaw :: { [any]: any }
	local template = templateRaw :: { [any]: any }
	for key, templateVal in pairs(template) do
		local existingVal = target[key]
		if existingVal == nil then
			target[key] = deepCopy(templateVal)
		elseif type(templateVal) == "table" then
			if type(existingVal) ~= "table" then
				target[key] = deepCopy(templateVal)
			else
				reconcileTable(existingVal, templateVal)
			end
		elseif type(templateVal) == "number" then
			if type(existingVal) ~= "number" or not isFiniteNumber(existingVal) then
				target[key] = templateVal
			end
		elseif type(templateVal) == "boolean" then
			if type(existingVal) ~= "boolean" then
				target[key] = templateVal
			end
		elseif type(templateVal) == "string" then
			if type(existingVal) ~= "string" then
				target[key] = templateVal
			end
		end
	end
end

local function grantStarterUnitsIfEmpty(profile: Types.PlayerProfileData)
	if next(profile.Units) ~= nil then
		return
	end
	local starterIds = { "Luffy", "Gon" }
	local nowUnix = os.time()
	for idx, unitId in ipairs(starterIds) do
		if GameConfig.Units[unitId] then
			local guid = HttpService:GenerateGUID(false)
			profile.Units[guid] = {
				GUID = guid,
				UnitId = unitId,
				Potential = "C",
				StatRanks = { Damage = "C", HP = "C", Speed = "C" },
				IsEvolved = false,
				IsLocked = false,
				EquippedGear = {},
				ObtainedAt = nowUnix,
			}
			profile.DiscoveredIndex[unitId] = true
			table.insert(profile.ActiveSquad, guid)
			profile.TowerFormation[guid] = { Row = idx + 1, Col = 3 }
		end
	end
end

local function applyOfflineMineProgress(profile: Types.PlayerProfileData, nowUnix: number)
	local luckyBonus = if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_LuckyMiner == true then 1.5 else 1.0

	for zoneIndex = 1, 3 do
		local zoneCfg = GameConfig.Mining.Zones[zoneIndex]
		local zoneState = profile.MineZones[zoneIndex]
		if zoneCfg and zoneState and zoneState.Unlocked then
			local lastTick = zoneState.LastTickUnix or nowUnix
			local elapsed = math.clamp(nowUnix - lastTick, 0, MAX_OFFLINE_MINE_SECONDS)
			if elapsed >= 1 and #zoneState.AssignedUnitGUIDs > 0 then
				local speedMult = GameConfig.Mining.GetSpeedMultiplier(zoneState.SpeedLevel) * luckyBonus
				local totalUnitMult = 0
				for _, unitGUID in ipairs(zoneState.AssignedUnitGUIDs) do
					local unit = profile.Units[unitGUID]
					if unit then
						local def = GameConfig.Units[unit.UnitId]
						local rMult = if def then (GameConfig.Mining.RaritySpeedMultiplier[def.Rarity] or 1.0) else 1.0
						totalUnitMult += rMult
					end
				end

				if totalUnitMult > 0 then
					local storageCap = GameConfig.Mining.GetZoneStorageCap(zoneIndex, zoneState.StorageLevel)
					local currentStoredTotal = 0
					for _, amt in pairs(zoneState.StoredOres) do
						currentStoredTotal += math.max(0, amt)
					end
					local remainingCap = math.max(0, storageCap - currentStoredTotal)
					if remainingCap > 0 then
						local minutes = elapsed / 60
						for _, oreEntry in ipairs(zoneCfg.Ores) do
							if remainingCap <= 0 then
								break
							end
							local produced = math.floor(oreEntry.BasePerMinPerUnit * totalUnitMult * speedMult * minutes)
							if produced > 0 then
								local add = math.min(produced, remainingCap)
								zoneState.StoredOres[oreEntry.OreId] = (zoneState.StoredOres[oreEntry.OreId] or 0) + add
								remainingCap -= add
							end
						end
					end
				end
			end
			zoneState.LastTickUnix = nowUnix
		end
	end
end

local function reconcileProfileData(rawData: any, atUnix: number?): ProfileMigration.ServerProfile
	local working: { [string]: any } = if type(rawData) == "table"
		then deepCopy(rawData)
		else {}

	working.UnlockedCheckpoints = deserializeNumberMap(working.UnlockedCheckpoints)
	working.ClaimedTowerMilestones = deserializeNumberMap(working.ClaimedTowerMilestones)
	working.CompletedTowerChapters = deserializeNumberMap(working.CompletedTowerChapters)
	working.MineZones = deserializeNumberMap(working.MineZones)
	working.SquadPresets = deserializeNumberMap(working.SquadPresets)
	if type(working.DailyTracking) == "table" then
		working.DailyTracking.ClaimedOnlineRewardsToday =
			deserializeNumberMap(working.DailyTracking.ClaimedOnlineRewardsToday)
	end

	reconcileTable(working, DEFAULT_PROFILE_TEMPLATE)

	local now = atUnix or os.time()
	local profile = ProfileMigration.Normalize(working :: Types.PlayerProfileData, now)

	-- Core Tower, Soul Tower, Forge & Mine invariants
	profile.UnlockedCheckpoints[1] = true
	profile.SoulTowerLevel = math.clamp(math.floor(profile.SoulTowerLevel or 1), 1, GameConfig.ServerLimits.MaxSoulTowerLevel)
	profile.ForgeLevel = math.clamp(math.floor(profile.ForgeLevel or 1), 1, GameConfig.ServerLimits.MaxForgeLevel)
	profile.ForgeXP = math.max(0, math.floor(profile.ForgeXP or 0))
	profile.HighestTowerFloor = math.clamp(math.floor(profile.HighestTowerFloor or 0), 0, GameConfig.ServerLimits.TowerMaxFloor)

	for z = 1, 3 do
		if not profile.MineZones[z] then
			profile.MineZones[z] = makeDefaultMineZones()[z]
		end
		profile.MineZones[z].ZoneIndex = z
		if z == 1 then
			profile.MineZones[z].Unlocked = true
		end
	end

	-- Alternating single-bar pity invariant (Legendary <-> Mythical)
	if profile.PityCounters.ActiveStage ~= "Legendary" and profile.PityCounters.ActiveStage ~= "Mythical" then
		profile.PityCounters.ActiveStage = "Legendary"
	end
	if profile.PityCounters.ActiveStage == "Mythical" then
		profile.PityCounters.Legendary = 0
		profile.PityCounters.Mythical = math.max(0, math.floor(profile.PityCounters.Mythical))
	else
		profile.PityCounters.ActiveStage = "Legendary"
		profile.PityCounters.Mythical = 0
		profile.PityCounters.Legendary = math.max(0, math.floor(profile.PityCounters.Legendary))
	end

	-- Clamp numeric currency floors
	local currenciesMap = profile.Currencies :: { [string]: number }
	for currencyKey, _ in pairs(VALID_CURRENCIES) do
		local val = currenciesMap[currencyKey]
		if type(val) ~= "number" or not isFiniteNumber(val) or val < 0 then
			currenciesMap[currencyKey] = 0
		end
	end

	if profile.DailyTracking.LoginStreak < 1 then
		profile.DailyTracking.LoginStreak = 1
	elseif profile.DailyTracking.LoginStreak > 7 then
		profile.DailyTracking.LoginStreak = 7
	end

	grantStarterUnitsIfEmpty(profile)
	applyOfflineMineProgress(profile, now)

	return profile
end

local function reconcileDailyTracking(profile: Types.PlayerProfileData): boolean
	local daily = profile.DailyTracking
	local currentDayKey = getCurrentDayKeyUTC()
	local lastDay = daily.LastDayKeyUTC

	if type(lastDay) ~= "number" or not isFiniteNumber(lastDay) then
		lastDay = 0
	end

	if currentDayKey > lastDay then
		daily.PotentialResetBPlusCountToday = 0
		daily.DailyRaidRunsToday = 0
		daily.ClaimedDailyLoginToday = false
		daily.OnlineSecondsToday = 0
		daily.ClaimedOnlineRewardsToday = {}

		if lastDay > 0 and currentDayKey == (lastDay + 1) then
			local prevStreak = math.clamp(math.floor(daily.LoginStreak or 0), 0, 7)
			daily.LoginStreak = math.min(7, prevStreak + 1)
		else
			daily.LoginStreak = 1
		end

		daily.LastDayKeyUTC = currentDayKey
		return true
	end

	return false
end

local function isStudioOfflineError(errMsg: string): boolean
	local lower = string.lower(errMsg)
	if string.find(lower, "studio", 1, true)
		or string.find(lower, "api services", 1, true)
		or string.find(lower, "not allowed", 1, true)
		or string.find(lower, "cannot write", 1, true)
		or string.find(lower, "403", 1, true)
		or string.find(lower, "502", 1, true)
		or string.find(lower, "http", 1, true)
	then
		return true
	end
	return RunService:IsStudio()
end

local function switchToMockStore(reason: string)
	useMockStore = true
	if not warnedMockStore then
		warnedMockStore = true
		warn(string.format("[ProfileManager] Switching to in-memory MockStore (%s)", reason))
	end
end

local function extractDeltaData(profile: Types.PlayerProfileData, category: string): any
	if category == "Full" then
		return profile
	elseif category == "Inventory" then
		return {
			Units = profile.Units,
			Equipments = profile.Equipments,
			ActiveSquad = profile.ActiveSquad,
			SquadPresets = profile.SquadPresets,
			Currencies = profile.Currencies,
			Materials = profile.Materials,
			ActiveConsumableUntil = profile.ActiveConsumableUntil,
		}
	elseif category == "Gacha" then
		return {
			Units = profile.Units,
			Currencies = profile.Currencies,
			PityCounters = profile.PityCounters,
			DiscoveredIndex = profile.DiscoveredIndex,
			AutoGacha = profile.AutoGacha,
		}
	elseif category == "Mining" or category == "Mine" then
		return {
			MineZones = profile.MineZones,
			Materials = profile.Materials,
			Currencies = profile.Currencies,
		}
	elseif category == "Daily" then
		return profile.DailyTracking
	elseif category == "Progression" or category == "Evolution" or category == "SoulTower" or category == "Traits" then
		return {
			Units = profile.Units,
			SoulTowerLevel = profile.SoulTowerLevel,
			Materials = profile.Materials,
			Currencies = profile.Currencies,
			DiscoveredIndex = profile.DiscoveredIndex,
			TraitLockPrefs = profile.TraitLockPrefs,
		}
	elseif category == "Tower" or category == "Raid" then
		return {
			HighestTowerFloor = profile.HighestTowerFloor,
			UnlockedCheckpoints = profile.UnlockedCheckpoints,
			ClaimedTowerMilestones = profile.ClaimedTowerMilestones,
			CompletedTowerChapters = profile.CompletedTowerChapters,
			BattleDropStock = profile.BattleDropStock,
			DailyTracking = profile.DailyTracking,
			TowerFormation = profile.TowerFormation,
			Currencies = profile.Currencies,
			Materials = profile.Materials,
			Units = profile.Units,
			Equipments = profile.Equipments,
			DiscoveredIndex = profile.DiscoveredIndex,
			CompletedTutorial = profile.CompletedTutorial,
			ActiveConsumableUntil = profile.ActiveConsumableUntil,
		}
	elseif category == "Monetization" or category == "Retention" then
		return {
			Currencies = profile.Currencies,
			Materials = profile.Materials,
			DailyTracking = profile.DailyTracking,
			OwnedGamepasses = profile.OwnedGamepasses,
			RedeemedCodes = profile.RedeemedCodes,
			ClaimedGroupReward = profile.ClaimedGroupReward,
			CompletedTutorial = profile.CompletedTutorial,
			PendingBPlusResetUnitGUID = profile.PendingBPlusResetUnitGUID,
			ActiveConsumableUntil = profile.ActiveConsumableUntil,
			Settings = profile.Settings,
		}
	end

	local fields = profile :: { [string]: unknown }
	local directField = fields[category]
	if directField ~= nil then
		return directField
	end

	return profile
end

function ProfileManager.BuildSyncPayload(profile: Types.PlayerProfileData, category: string)
	local snapshot = ProfileMigration.ClientSnapshot(profile)
	return {
		Category = category,
		Data = extractDeltaData(snapshot, category),
		FullProfile = snapshot,
	}
end

function ProfileManager.SyncProfile(player: Player, syncCategory: string?)
	local profile = activeProfiles[player]
	if not profile then
		return
	end

	if reconcileDailyTracking(profile) then
		local session = playerSessions[player]
		if session then
			session.IsDirty = true
		end
	end

	if not player:IsDescendantOf(Players) then
		return
	end

	local resolvedCategory = if type(syncCategory) == "string" and syncCategory ~= ""
		then syncCategory
		else "Full"

	local deltaEvent = Remotes.GetEvent(Remotes.EventNames.ProfileDeltaSync)
	deltaEvent:FireClient(player, ProfileManager.BuildSyncPayload(profile, resolvedCategory))
end

function ProfileManager.GetProfileData(player: Player): Types.PlayerProfileData?
	local profile = activeProfiles[player]
	if not profile then
		return nil
	end

	if reconcileDailyTracking(profile) then
		local session = playerSessions[player]
		if session then
			session.IsDirty = true
		end
		task.defer(ProfileManager.SyncProfile, player, "DailyTracking")
	end

	return profile
end

function ProfileManager.MutateProfile(
	player: Player,
	mutator: (data: Types.PlayerProfileData) -> boolean,
	syncCategory: string?
): boolean
	local profile = activeProfiles[player]
	if not profile then
		return false
	end

	local session = playerSessions[player]
	if session and session.TeleportLocked then
		return false
	end
	local dailyRolledOver = reconcileDailyTracking(profile)
	if dailyRolledOver and session then
		session.IsDirty = true
	end

	local ok, changed = pcall(mutator, profile)
	if not ok then
		warn(string.format("[ProfileManager] MutateProfile error for %s: %s", player.Name, tostring(changed)))
		if dailyRolledOver then
			ProfileManager.SyncProfile(player, "DailyTracking")
		end
		return false
	end

	if not activeProfiles[player] then
		return false
	end

	if changed == true then
		if session then
			session.IsDirty = true
		end
		if dailyRolledOver and syncCategory and syncCategory ~= "DailyTracking" and syncCategory ~= "Full" then
			ProfileManager.SyncProfile(player, "DailyTracking")
		end
		ProfileManager.SyncProfile(player, syncCategory)
		return true
	end

	if dailyRolledOver then
		ProfileManager.SyncProfile(player, "DailyTracking")
	end

	return false
end

function ProfileManager.AddCurrency(player: Player, currency: string, amount: number): boolean
	if not VALID_CURRENCIES[currency] then
		return false
	end
	if not isFiniteNumber(amount) or amount <= 0 then
		return false
	end

	return ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local currenciesMap = data.Currencies :: { [string]: number }
		local current = currenciesMap[currency] or 0
		currenciesMap[currency] = current + amount
		return true
	end, "Currencies")
end

function ProfileManager.TrySpendCurrency(player: Player, currency: string, amount: number): boolean
	if not VALID_CURRENCIES[currency] then
		return false
	end
	if not isFiniteNumber(amount) or amount <= 0 then
		return false
	end

	return ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local currenciesMap = data.Currencies :: { [string]: number }
		local current = currenciesMap[currency] or 0
		if not isFiniteNumber(current) or current < amount then
			return false
		end
		currenciesMap[currency] = current - amount
		return true
	end, "Currencies")
end

function ProfileManager.AddMaterial(player: Player, materialId: string, amount: number): boolean
	if type(materialId) ~= "string" or #materialId == 0 or #materialId > 64 then
		return false
	end
	if not isFiniteNumber(amount) or amount <= 0 then
		return false
	end

	return ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local current = data.Materials[materialId] or 0
		data.Materials[materialId] = current + amount
		return true
	end, "Materials")
end

function ProfileManager.TrySpendMaterial(player: Player, materialId: string, amount: number): boolean
	if type(materialId) ~= "string" or #materialId == 0 or #materialId > 64 then
		return false
	end
	if not isFiniteNumber(amount) or amount <= 0 then
		return false
	end

	return ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
		local current = data.Materials[materialId] or 0
		if not isFiniteNumber(current) or current < amount then
			return false
		end
		local remaining = current - amount
		data.Materials[materialId] = if remaining > 0 then remaining else nil
		return true
	end, "Materials")
end

local function isLockHeldByOtherServer(record: any): boolean
	if type(record) ~= "table" then
		return false
	end
	local owner = record.SessionOwnerJobId
	if type(owner) ~= "string" or owner == "" or owner == SERVER_SESSION_ID then
		return false
	end
	local ts = record.SessionTimestamp
	if type(ts) == "number" and isFiniteNumber(ts) then
		return (os.time() - ts) < SESSION_LOCK_TIMEOUT_SECONDS
	end
	return false
end

local function loadFromMockStore(key: string): (boolean, Types.PlayerProfileData?, boolean)
	local existing = mockStore[key]
	if existing and isLockHeldByOtherServer(existing) then
		return false, nil, true
	end

	local rawData = if existing then existing.Data else nil
	local profile = reconcileProfileData(rawData)
	reconcileDailyTracking(profile)

	mockStore[key] = {
		SessionOwnerJobId = SERVER_SESSION_ID,
		SessionTimestamp = os.time(),
		Data = serializeProfileForStore(profile),
	}
	return true, profile, false
end

local function saveToMockStore(key: string, serializedData: { [string]: any }, releaseLock: boolean): boolean
	local existing = mockStore[key]
	if existing and isLockHeldByOtherServer(existing) then
		return false
	end

	mockStore[key] = {
		SessionOwnerJobId = if releaseLock then nil else SERVER_SESSION_ID,
		SessionTimestamp = if releaseLock then nil else os.time(),
		Data = serializedData,
	}
	return true
end

local function releaseLockInStore(key: string)
	if useMockStore or not dataStore then
		local existing = mockStore[key]
		if existing and existing.SessionOwnerJobId == SERVER_SESSION_ID then
			existing.SessionOwnerJobId = nil
			existing.SessionTimestamp = nil
		end
		return
	end

	local store = dataStore :: GlobalDataStore
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(oldValue: any): any
			if type(oldValue) ~= "table" then
				return nil
			end
			if oldValue.SessionOwnerJobId ~= SERVER_SESSION_ID then
				return nil
			end
			oldValue.SessionOwnerJobId = nil
			oldValue.SessionTimestamp = nil
			return oldValue
		end)
	end)
	if not ok then
		warn(string.format("[ProfileManager] Failed to release lock for %s: %s", key, tostring(err)))
	end
end

local function savePlayerProfile(player: Player, releaseLock: boolean): boolean
	local session = playerSessions[player]
	if not session then
		return false
	end

	while session.IsSaving do
		task.wait(0.05)
	end

	if releaseLock and session.LockReleased and not session.IsDirty then
		return true
	end

	local profile = session.Profile
	if not profile then
		if releaseLock and session.LockAcquired and not session.LockReleased then
			releaseLockInStore(getStoreKey(player))
			session.LockReleased = true
		end
		return false
	end

	session.IsSaving = true
	local key = getStoreKey(player)
	local snapshot = serializeProfileForStore(profile)
	session.IsDirty = false

	local savedSuccess = false
	if useMockStore or not dataStore then
		savedSuccess = saveToMockStore(key, snapshot, releaseLock)
	else
		local store = dataStore :: GlobalDataStore
		local lockStolen = false
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(oldValue: any): any
				if type(oldValue) == "table" and isLockHeldByOtherServer(oldValue) then
					lockStolen = true
					return nil
				end
				return {
					SessionOwnerJobId = if releaseLock then nil else SERVER_SESSION_ID,
					SessionTimestamp = if releaseLock then nil else os.time(),
					Data = snapshot,
				}
			end)
		end)

		if ok then
			savedSuccess = not lockStolen
			if lockStolen then
				warn(string.format("[ProfileManager] Save aborted for %s: session lock held by another server", player.Name))
			end
		else
			local errStr = tostring(err)
			if isStudioOfflineError(errStr) then
				switchToMockStore(errStr)
				savedSuccess = saveToMockStore(key, snapshot, releaseLock)
			else
				session.IsDirty = true
				warn(string.format("[ProfileManager] Save error for %s: %s", player.Name, errStr))
			end
		end
	end

	if savedSuccess then
		session.LastSaveTime = os.time()
		if releaseLock then
			session.LockReleased = true
		end
	else
		session.IsDirty = true
	end

	session.IsSaving = false
	return savedSuccess
end

local function loadPlayerProfile(player: Player)
	if isShuttingDown then
		return
	end

	local session: PlayerSessionState = {
		Profile = nil,
		IsLoading = true,
		IsSaving = false,
		IsDirty = false,
		Removed = false,
		LockAcquired = false,
		LockReleased = false,
		TeleportLocked = false,
		LastSaveTime = 0,
	}
	playerSessions[player] = session

	local key = getStoreKey(player)
	local loadedProfile: Types.PlayerProfileData? = nil
	local lockConflict = false

	for attempt = 1, MAX_LOAD_ATTEMPTS do
		if session.Removed or isShuttingDown or not player:IsDescendantOf(Players) then
			if session.LockAcquired and not session.LockReleased then
				session.LockReleased = true
				releaseLockInStore(key)
			end
			session.IsLoading = false
			playerSessions[player] = nil
			return
		end

		if useMockStore or not dataStore then
			local mockOk, mockProf, mockLocked = loadFromMockStore(key)
			if mockOk and mockProf then
				loadedProfile = mockProf
				session.LockAcquired = true
				break
			elseif mockLocked then
				lockConflict = true
			end
		else
			local store = dataStore :: GlobalDataStore
			local attemptProfile: Types.PlayerProfileData? = nil
			local attemptLocked = false

			local ok, err = pcall(function()
				store:UpdateAsync(key, function(oldValue: any): any
					attemptLocked = false
					attemptProfile = nil

					if type(oldValue) == "table" and isLockHeldByOtherServer(oldValue) then
						attemptLocked = true
						return nil
					end

					local rawInner: any = nil
					if type(oldValue) == "table" then
						local record = oldValue :: { [string]: unknown }
						if type(record.Data) == "table" then
							rawInner = record.Data
						elseif record.Currencies ~= nil then
							rawInner = oldValue
						end
					end

					local reconciled = reconcileProfileData(rawInner)
					reconcileDailyTracking(reconciled)
					attemptProfile = reconciled

					return {
						SessionOwnerJobId = SERVER_SESSION_ID,
						SessionTimestamp = os.time(),
						Data = serializeProfileForStore(reconciled),
					}
				end)
			end)

			if ok then
				if attemptLocked then
					lockConflict = true
				elseif attemptProfile then
					loadedProfile = attemptProfile
					session.LockAcquired = true
					break
				end
			else
				local errStr = tostring(err)
				if isStudioOfflineError(errStr) then
					switchToMockStore(errStr)
					local mockOk, mockProf, mockLocked = loadFromMockStore(key)
					if mockOk and mockProf then
						loadedProfile = mockProf
						session.LockAcquired = true
						break
					elseif mockLocked then
						lockConflict = true
					end
				else
					warn(string.format("[ProfileManager] Load attempt %d failed for %s: %s", attempt, player.Name, errStr))
				end
			end
		end

		if attempt < MAX_LOAD_ATTEMPTS then
			task.wait(LOAD_RETRY_DELAY_SECONDS)
		end
	end

	if session.Removed or isShuttingDown or not player:IsDescendantOf(Players) then
		if session.LockAcquired and not session.LockReleased then
			session.LockReleased = true
			releaseLockInStore(key)
		end
		session.IsLoading = false
		playerSessions[player] = nil
		return
	end

	session.IsLoading = false

	if not loadedProfile then
		local kickReason = if lockConflict
			then "Your data is currently locked by another server. Please rejoin in a few seconds."
			else "Failed to load your player data. Please rejoin to try again."
		playerSessions[player] = nil
		player:Kick(kickReason)
		return
	end

	session.Profile = loadedProfile
	session.LastSaveTime = os.time()
	activeProfiles[player] = loadedProfile

	local fullSyncEvent = Remotes.GetEvent(Remotes.EventNames.ProfileFullSync)
	fullSyncEvent:FireClient(player, ProfileMigration.ClientSnapshot(loadedProfile))
end

local function onPlayerRemoving(player: Player)
	local session = playerSessions[player]
	if not session then
		task.delay(1, Remotes.CleanupPlayer, player)
		return
	end

	session.Removed = true

	while session.IsLoading do
		task.wait(0.05)
	end

	task.wait()

	if session.Profile then
		if not (session.TeleportLocked and session.LockReleased and not session.IsDirty) then
			savePlayerProfile(player, true)
		end
	elseif session.LockAcquired and not session.LockReleased then
		session.LockReleased = true
		releaseLockInStore(getStoreKey(player))
	end

	activeProfiles[player] = nil
	playerSessions[player] = nil
	task.delay(1, Remotes.CleanupPlayer, player)
end

local function handleRequestProfileSync(player: Player): Types.PlayerProfileData?
	if not Remotes.CheckRateLimit(player, "RequestProfileSync", 10, 5) then
		local current = activeProfiles[player]
		return if current then ProfileMigration.ClientSnapshot(current) else nil
	end

	local waitElapsed = 0
	while player:IsDescendantOf(Players) do
		local session = playerSessions[player]
		if activeProfiles[player] then
			break
		end
		if not session or not session.IsLoading or waitElapsed >= 10 then
			break
		end
		task.wait(0.05)
		waitElapsed += 0.05
	end

	local current = ProfileManager.GetProfileData(player)
	return if current then ProfileMigration.ClientSnapshot(current) else nil
end

ProfileManager.ReconcileProfileData = reconcileProfileData
ProfileManager.SerializeProfileForStore = serializeProfileForStore

function ProfileManager.WaitForProfile(player: Player, timeoutSec: number?): Types.PlayerProfileData?
	local limit = math.clamp(timeoutSec or 15, 0.5, 30)
	local startedAt = os.clock()
	while player.Parent == Players do
		local existing = activeProfiles[player]
		if existing then
			return existing
		end
		local session = playerSessions[player]
		if session and not session.IsLoading then
			return activeProfiles[player]
		end
		if (os.clock() - startedAt) >= limit then
			break
		end
		task.wait(0.05)
	end
	return activeProfiles[player]
end

function ProfileManager.FreezeAndReleaseForTeleport(player: Player): boolean
	local session = playerSessions[player]
	if not session or session.Removed then
		return false
	end
	while session.IsLoading do
		if session.Removed or player.Parent ~= Players then
			return false
		end
		task.wait(0.05)
	end
	if not session.Profile then
		return false
	end
	session.TeleportLocked = true
	local ok = savePlayerProfile(player, true)
	if not ok then
		session.TeleportLocked = false
		return false
	end
	return true
end

function ProfileManager.UnfreezeAfterTeleportFailed(player: Player): boolean
	local session = playerSessions[player]
	if not session or session.Removed or player.Parent ~= Players then
		return false
	end
	session.LockReleased = false
	session.IsDirty = true
	local ok = savePlayerProfile(player, false)
	session.TeleportLocked = false
	return ok
end

function ProfileManager.Init(_services: Types.ServiceRegistry)
	if initialized then
		return
	end
	initialized = true

	local ok, storeOrErr = pcall(function(): DataStore?
		if RunService:IsStudio() and game:GetService("ServerStorage"):GetAttribute("IsolatedCombatQA") == true then
			useMockStore = true
			return nil
		end
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if useMockStore then
		dataStore = nil
	elseif ok and storeOrErr then
		dataStore = storeOrErr
	else
		switchToMockStore(tostring(storeOrErr))
	end

	local requestFn = Remotes.GetFunction(Remotes.FunctionNames.RequestProfileSync)
	requestFn.OnServerInvoke = handleRequestProfileSync
end

function ProfileManager.Start()
	if started then
		return
	end
	if not initialized then
		ProfileManager.Init({} :: Types.ServiceRegistry)
	end
	started = true

	playerAddedConn = Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(loadPlayerProfile, player)
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayerProfile, player)
	end

	playerRemovingConn = Players.PlayerRemoving:Connect(function(player: Player)
		onPlayerRemoving(player)
	end)

	task.spawn(function()
		local interval = GameConfig.ServerLimits.AutosaveIntervalSeconds
		while not isShuttingDown do
			task.wait(interval)
			if isShuttingDown then
				break
			end
			local snapshotPlayers: { Player } = {}
			for player, session in pairs(playerSessions) do
				if session.Profile and not session.Removed then
					table.insert(snapshotPlayers, player)
				end
			end
			for _, player in ipairs(snapshotPlayers) do
				task.spawn(savePlayerProfile, player, false)
			end
		end
	end)

	game:BindToClose(function()
		isShuttingDown = true
		if playerAddedConn then
			playerAddedConn:Disconnect()
		end
		if playerRemovingConn then
			playerRemovingConn:Disconnect()
		end

		local pendingCount = 0
		local snapshotPlayers: { Player } = {}
		for player, session in pairs(playerSessions) do
			if session.Profile or session.IsSaving or session.IsLoading then
				table.insert(snapshotPlayers, player)
			end
		end

		for _, player in ipairs(snapshotPlayers) do
			pendingCount += 1
			task.spawn(function()
				local session = playerSessions[player]
				if session then
					while session.IsLoading do
						task.wait(0.05)
					end
					if session.Profile or session.IsSaving then
						savePlayerProfile(player, true)
					end
				end
				pendingCount -= 1
			end)
		end

		local startClock = os.clock()
		while pendingCount > 0 and (os.clock() - startClock) < BIND_TO_CLOSE_TIMEOUT_SECONDS do
			task.wait(0.05)
		end
	end)
end

return ProfileManager
