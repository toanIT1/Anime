--!strict
-- Single server adapter for Roblox AnalyticsService.
-- Bounded dedupe per player, zero PII/GUIDs/usernames, protected delivery, injectable test sink.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type SinkEvent = {
	Kind: "Onboarding" | "Economy" | "Custom",
	UserId: number,
	Name: string,
	Value: number?,
	Fields: { [string]: any }?,
}

export type SinkFn = (SinkEvent) -> ()

local MAX_DEDUPE_PER_PLAYER = 128

local GameplayAnalytics = {}

local customSink: SinkFn? = nil
local dedupeByUser: { [number]: { Keys: { string }, Set: { [string]: boolean? } } } = {}
local removingConn: RBXScriptConnection? = nil

local function ensureCleanupBound()
	if removingConn then
		return
	end
	removingConn = Players.PlayerRemoving:Connect(function(player: Player)
		dedupeByUser[player.UserId] = nil
	end)
end

local function markOnce(userId: number, key: string): boolean
	local bucket = dedupeByUser[userId]
	if not bucket then
		bucket = { Keys = {}, Set = {} }
		dedupeByUser[userId] = bucket
	end
	if bucket.Set[key] then
		return false
	end
	if #bucket.Keys >= MAX_DEDUPE_PER_PLAYER then
		local oldest = table.remove(bucket.Keys, 1)
		if oldest ~= nil then
			bucket.Set[oldest] = nil
		end
	end
	table.insert(bucket.Keys, key)
	bucket.Set[key] = true
	return true
end

local function emit(player: Player, event: SinkEvent, fn: () -> ())
	ensureCleanupBound()
	if customSink then
		local ok = pcall(customSink, event)
		local _ = ok
		return
	end
	if RunService:IsStudio() then
		return
	end
	local ok = pcall(fn)
	local _ = ok
end

function GameplayAnalytics.SetSinkForTests(sink: SinkFn?)
	customSink = sink
end

function GameplayAnalytics.ClearUser(userId: number)
	dedupeByUser[userId] = nil
end

function GameplayAnalytics.OnboardingStep(player: Player, stepIndex: number, stepName: string)
	if stepIndex < 1 or stepIndex > 5 or stepIndex % 1 ~= 0 then
		return
	end
	if not markOnce(player.UserId, "onb:" .. stepIndex) then
		return
	end
	emit(player, {
		Kind = "Onboarding",
		UserId = player.UserId,
		Name = stepName,
		Value = stepIndex,
	}, function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, stepIndex, stepName)
	end)
end

function GameplayAnalytics.TowerFloorStart(player: Player, attemptId: string, floor: number, roomType: string)
	local clampedFloor = math.clamp(math.floor(floor), 1, 60)
	if not markOnce(player.UserId, "tf_start:" .. attemptId) then
		return
	end
	emit(player, {
		Kind = "Custom",
		UserId = player.UserId,
		Name = "TowerFloorStart",
		Value = clampedFloor,
		Fields = { RoomType = roomType },
	}, function()
		AnalyticsService:LogCustomEvent(player, "TowerFloorStart", clampedFloor, { RoomType = roomType })
	end)
end

function GameplayAnalytics.TowerFloorClear(player: Player, attemptId: string, floor: number, roomType: string, durationSec: number)
	local clampedFloor = math.clamp(math.floor(floor), 1, 60)
	if not markOnce(player.UserId, "tf_end:" .. attemptId) then
		return
	end
	local dur = math.max(0, math.round(durationSec))
	emit(player, {
		Kind = "Custom",
		UserId = player.UserId,
		Name = "TowerFloorClear",
		Value = clampedFloor,
		Fields = { RoomType = roomType, DurationSec = dur },
	}, function()
		AnalyticsService:LogCustomEvent(player, "TowerFloorClear", clampedFloor, { RoomType = roomType, DurationSec = dur })
	end)
end

function GameplayAnalytics.TowerFloorFail(player: Player, attemptId: string, floor: number, roomType: string, reason: string, durationSec: number)
	local clampedFloor = math.clamp(math.floor(floor), 1, 60)
	if not markOnce(player.UserId, "tf_end:" .. attemptId) then
		return
	end
	local dur = math.max(0, math.round(durationSec))
	emit(player, {
		Kind = "Custom",
		UserId = player.UserId,
		Name = "TowerFloorFail",
		Value = clampedFloor,
		Fields = { RoomType = roomType, Reason = reason, DurationSec = dur },
	}, function()
		AnalyticsService:LogCustomEvent(player, "TowerFloorFail", clampedFloor, { RoomType = roomType, Reason = reason, DurationSec = dur })
	end)
end

function GameplayAnalytics.EconomySource(
	player: Player,
	currency: string,
	amount: number,
	endingBalance: number,
	txType: string,
	itemCategory: string?
)
	if not (amount > 0 and amount < math.huge) then
		return
	end
	local amt = math.round(amount)
	local bal = math.max(0, math.round(endingBalance))
	emit(player, {
		Kind = "Economy",
		UserId = player.UserId,
		Name = currency,
		Value = amt,
		Fields = { Flow = "Source", EndingBalance = bal, TransactionType = txType, ItemCategory = itemCategory or "None" },
	}, function()
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, currency, amt, bal, txType, itemCategory)
	end)
end

function GameplayAnalytics.EconomySink(
	player: Player,
	currency: string,
	amount: number,
	endingBalance: number,
	txType: string,
	itemCategory: string?
)
	if not (amount > 0 and amount < math.huge) then
		return
	end
	local amt = math.round(amount)
	local bal = math.max(0, math.round(endingBalance))
	emit(player, {
		Kind = "Economy",
		UserId = player.UserId,
		Name = currency,
		Value = amt,
		Fields = { Flow = "Sink", EndingBalance = bal, TransactionType = txType, ItemCategory = itemCategory or "None" },
	}, function()
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Sink, currency, amt, bal, txType, itemCategory)
	end)
end

function GameplayAnalytics.GachaRoll(player: Player, count: number, bestRarity: string, spentGems: number)
	emit(player, {
		Kind = "Custom",
		UserId = player.UserId,
		Name = "GachaRoll",
		Value = math.max(1, math.floor(count)),
		Fields = { BestRarity = bestRarity, SpentGems = math.max(0, math.round(spentGems)) },
	}, function()
		AnalyticsService:LogCustomEvent(player, "GachaRoll", math.max(1, math.floor(count)), { BestRarity = bestRarity })
	end)
end

function GameplayAnalytics.ForgeResult(player: Player, action: string, tier: number, level: number, outcome: string)
	local clampedTier = math.clamp(math.floor(tier), 1, 3)
	local clampedLevel = math.clamp(math.floor(level), 0, 7)
	emit(player, {
		Kind = "Custom",
		UserId = player.UserId,
		Name = "ForgeResult",
		Value = clampedTier,
		Fields = { Action = action, Level = clampedLevel, Outcome = outcome },
	}, function()
		AnalyticsService:LogCustomEvent(player, "ForgeResult", clampedTier, {
			Action = action,
			Level = clampedLevel,
			Outcome = outcome,
		})
	end)
end

return GameplayAnalytics
