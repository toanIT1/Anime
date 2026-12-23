--!strict
-- Isolated server test suite for Phase 10 Backend (Tutorial, Analytics, Monetization Audit, LiveOps).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local GameplayAnalytics = require(script.Parent.Parent.Data.GameplayAnalytics)
local LiveOpsConfig = require(script.Parent.Parent.Economy.LiveOpsConfig)
local ProfileMigration = require(script.Parent.Parent.Data.ProfileMigration)
local Types = require(ReplicatedStorage.Shared.Types)

local function Run(): number
	local count = 0
	local function check(ok: boolean, msg: string)
		assert(ok, "Phase10Release: " .. msg)
		count += 1
	end

	-- 1. Monetization placeholder audit flags baseline suspect IDs
	local report = LiveOpsConfig.ValidateMonetizationConfig(GameConfig.Monetization)
	check(not report.IsReleaseReady, "baseline placeholders flagged as not release-ready")
	check(report.UnsafeKeys.GroupId == true, "GroupId 0 flagged")
	check(report.UnsafeKeys.GP_ExtraSquadSlots == true, "GP_ExtraSquadSlots placeholder flagged")
	check(report.UnsafeKeys.DP_ShopMythicUnit == true, "DP_ShopMythicUnit placeholder flagged")

	-- 2. LiveOps bounds clamping
	LiveOpsConfig.ApplyOverrides({ CoinMultiplier = 99, DropRateMultiplier = -5, MaintenanceMode = false })
	check(LiveOpsConfig.GetCoinMultiplier() == 5.0, "CoinMultiplier clamped max 5.0")
	check(LiveOpsConfig.GetDropRateMultiplier() == 0.5, "DropRateMultiplier clamped min 0.5")
	LiveOpsConfig.ApplyOverrides({ CoinMultiplier = 1.0, DropRateMultiplier = 1.0 })

	-- 3. Analytics dedupe & failing sink isolation
	local captured: { GameplayAnalytics.SinkEvent } = {}
	GameplayAnalytics.SetSinkForTests(function(ev)
		table.insert(captured, ev)
	end)
	local fakePlayer = { UserId = 99999901 } :: Player
	GameplayAnalytics.ClearUser(99999901)
	GameplayAnalytics.OnboardingStep(fakePlayer, 1, "Meet your squad")
	GameplayAnalytics.OnboardingStep(fakePlayer, 1, "Meet your squad") -- duplicate suppressed
	check(#captured == 1, "onboarding step deduped")
	GameplayAnalytics.TowerFloorStart(fakePlayer, "att_1", 1, "Monster")
	GameplayAnalytics.TowerFloorStart(fakePlayer, "att_1", 1, "Monster")
	check(#captured == 2, "tower floor start deduped")
	GameplayAnalytics.SetSinkForTests(function()
		error("simulated analytics outage")
	end)
	GameplayAnalytics.EconomySource(fakePlayer, "TowerCoin", 100, 500, "TowerClear", "Monster")
	check(true, "failing analytics sink does not throw")
	GameplayAnalytics.SetSinkForTests(nil)
	GameplayAnalytics.ClearUser(99999901)

	-- 4. Old-save reconciliation sets CompletedTutorial when HighestTowerFloor >= 1
	local rawOld = {
		SchemaVersion = 2,
		Currencies = { TowerCoin = 100, Gems = 50 },
		Units = {},
		Equipments = {},
		ActiveSquad = {},
		SquadPresets = {},
		Materials = {},
		DiscoveredIndex = {},
		ClaimedSeriesIndexRewards = {},
		UnlockedCheckpoints = { [1] = true },
		MineZones = {},
		AutoGacha = { Enabled = false, TargetRarity = {}, AutoDeleteRarities = {} },
		ActiveConsumableUntil = {},
		HighestTowerFloor = 5,
		CompletedTutorial = false,
	} :: Types.PlayerProfileData
	local norm = ProfileMigration.Normalize(rawOld, 1000)
	check(norm.CompletedTutorial == true, "returning player HighestTowerFloor=5 reconciled CompletedTutorial=true")

	return count
end

return { Run = Run }
