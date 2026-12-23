--!strict
-- Live-Ops configuration reader & Monetization startup validator (Phase 10 backend).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

export type FlaggedMonetizationEntry = {
	Key: string,
	Category: "Group" | "Gamepass" | "DevProduct",
	ConfiguredId: number,
	Reason: string,
}

export type MonetizationAuditReport = {
	IsReleaseReady: boolean,
	Flagged: { FlaggedMonetizationEntry },
	UnsafeKeys: { [string]: boolean },
}

local SUSPECT_PASS_IDS: { [number]: boolean } = {
	[100001] = true,
	[100002] = true,
	[100003] = true,
}

local SUSPECT_PRODUCT_IDS: { [number]: boolean } = {
	[200001] = true,
	[200002] = true,
	[200003] = true,
	[200005] = true,
	[200006] = true,
	[200008] = true,
}

local LiveOpsConfig = {}

local cachedReport: MonetizationAuditReport? = nil
local coinMultiplier = 1.0
local dropRateMultiplier = 1.0
local maintenanceMode = false
local disabledFeatures: { [string]: boolean } = {}

function LiveOpsConfig.ValidateMonetizationConfig(configOverride: typeof(GameConfig.Monetization)?): MonetizationAuditReport
	local cfg = configOverride or GameConfig.Monetization
	local flagged: { FlaggedMonetizationEntry } = {}
	local unsafeKeys: { [string]: boolean } = {}
	local seenIds: { [string]: string } = {}

	local function flag(key: string, category: "Group" | "Gamepass" | "DevProduct", id: number, reason: string)
		table.insert(flagged, {
			Key = key,
			Category = category,
			ConfiguredId = id,
			Reason = reason,
		})
		unsafeKeys[key] = true
	end

	if type(cfg.GroupId) ~= "number" or cfg.GroupId <= 0 or cfg.GroupId % 1 ~= 0 then
		flag("GroupId", "Group", if type(cfg.GroupId) == "number" then cfg.GroupId else 0, "Zero or invalid GroupId placeholder")
	end

	local gamepasses = cfg.Gamepasses :: { [string]: { GamepassId: number } }
	for key, entry in pairs(gamepasses) do
		local id = entry.GamepassId
		if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 then
			flag(key, "Gamepass", if type(id) == "number" then id else 0, "Zero or non-integer GamepassId")
		elseif SUSPECT_PASS_IDS[id] then
			flag(key, "Gamepass", id, "Suspect placeholder GamepassId")
		elseif seenIds["GP:" .. id] then
			flag(key, "Gamepass", id, "Duplicate GamepassId with " .. seenIds["GP:" .. id])
		else
			seenIds["GP:" .. id] = key
		end
	end

	local devProducts = cfg.DevProducts :: { [string]: { ProductId: number } }
	for key, entry in pairs(devProducts) do
		local id = entry.ProductId
		if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 then
			flag(key, "DevProduct", if type(id) == "number" then id else 0, "Zero or non-integer ProductId")
		elseif SUSPECT_PRODUCT_IDS[id] then
			flag(key, "DevProduct", id, "Suspect placeholder ProductId")
		elseif seenIds["DP:" .. id] then
			flag(key, "DevProduct", id, "Duplicate ProductId with " .. seenIds["DP:" .. id])
		else
			seenIds["DP:" .. id] = key
		end
	end

	table.sort(flagged, function(a: FlaggedMonetizationEntry, b: FlaggedMonetizationEntry): boolean
		return a.Key < b.Key
	end)

	local report: MonetizationAuditReport = {
		IsReleaseReady = #flagged == 0,
		Flagged = flagged,
		UnsafeKeys = unsafeKeys,
	}
	if not configOverride then
		cachedReport = report
	end
	return report
end

function LiveOpsConfig.GetMonetizationAudit(): MonetizationAuditReport
	if not cachedReport then
		return LiveOpsConfig.ValidateMonetizationConfig()
	end
	return cachedReport
end

function LiveOpsConfig.IsSafeForLivePurchase(key: string): boolean
	local report = LiveOpsConfig.GetMonetizationAudit()
	return report.UnsafeKeys[key] ~= true
end

function LiveOpsConfig.GetCoinMultiplier(): number
	return coinMultiplier
end

function LiveOpsConfig.GetDropRateMultiplier(): number
	return dropRateMultiplier
end

function LiveOpsConfig.IsMaintenanceMode(): boolean
	return maintenanceMode
end

function LiveOpsConfig.IsFeatureDisabled(featureKey: string): boolean
	return disabledFeatures[featureKey] == true
end

function LiveOpsConfig.ApplyOverrides(overrides: {
	CoinMultiplier: number?,
	DropRateMultiplier: number?,
	MaintenanceMode: boolean?,
	DisabledFeatures: { [string]: boolean }?,
})
	if type(overrides.CoinMultiplier) == "number" and overrides.CoinMultiplier == overrides.CoinMultiplier then
		coinMultiplier = math.clamp(overrides.CoinMultiplier, 0.5, 5.0)
	end
	if type(overrides.DropRateMultiplier) == "number" and overrides.DropRateMultiplier == overrides.DropRateMultiplier then
		dropRateMultiplier = math.clamp(overrides.DropRateMultiplier, 0.5, 5.0)
	end
	if type(overrides.MaintenanceMode) == "boolean" then
		maintenanceMode = overrides.MaintenanceMode
	end
	if type(overrides.DisabledFeatures) == "table" then
		table.clear(disabledFeatures)
		for k, v in overrides.DisabledFeatures do
			if type(k) == "string" and v == true then
				disabledFeatures[k] = true
			end
		end
	end
end

return LiveOpsConfig
