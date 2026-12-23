--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local _GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local PlaceConfig = require(ReplicatedStorage.Shared.PlaceConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local _StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local ServerRoot = script.Parent
local isCombatServer = PlaceConfig.IsCombatServer()

if not isCombatServer then
	local MockWorldBuilder = require(ServerRoot.Bootstrap.MockWorldBuilder)
	MockWorldBuilder.BuildIfMissing()

	local SpawnPlazaBuilder = require(ServerRoot.Bootstrap.SpawnPlazaBuilder)
	SpawnPlazaBuilder.BuildIfMissing()

	local SummonSanctuaryBuilder = require(ServerRoot.Bootstrap.SummonSanctuaryBuilder)
	SummonSanctuaryBuilder.BuildIfMissing()

	local UpgradeIslandBuilder = require(ServerRoot.Bootstrap.UpgradeIslandBuilder)
	UpgradeIslandBuilder.BuildIfMissing()
end

VFXAssets.ReplicateSkillHandoffTemplates()
task.spawn(VFXAssets.EnsureReplicatedTemplatesAsync)

local UnitModelFactory = require(ServerRoot.Bootstrap.UnitModelFactory)
UnitModelFactory.BuildAll()

local ProfileManager = require(ServerRoot.Data.ProfileManager)
local InventoryService = require(ServerRoot.Data.InventoryService)
local AchievementService = require(ServerRoot.Data.AchievementService)
local ConsumableService = require(ServerRoot.Data.ConsumableService)
local GameplayAnalytics = require(ServerRoot.Data.GameplayAnalytics)

local CombatService = require(ServerRoot.Combat.CombatService)
local EnemyAIService = require(ServerRoot.Combat.EnemyAIService)
local SkillAndReviveService = require(ServerRoot.Combat.SkillAndReviveService)

local GachaService = require(ServerRoot.Progression.GachaService)
local EvolutionService = require(ServerRoot.Progression.EvolutionService)
local CraftAndMapService = require(ServerRoot.Progression.CraftAndMapService)
local TraitService = require(ServerRoot.Progression.TraitService)

local MineService = require(ServerRoot.WorldModes.MineService)
local ForgeService = require(ServerRoot.WorldModes.ForgeService)
local TowerService = require(ServerRoot.WorldModes.TowerService)
local RaidService = require(ServerRoot.WorldModes.RaidService)
local MatchTeleportService = require(ServerRoot.WorldModes.MatchTeleportService)

local MonetizationService = require(ServerRoot.Economy.MonetizationService)
local LiveOpsConfig = require(ServerRoot.Economy.LiveOpsConfig)

local monetizationReport = LiveOpsConfig.ValidateMonetizationConfig()
if not monetizationReport.IsReleaseReady then
	warn(string.format("[Main.server] Monetization audit flagged %d placeholder/invalid IDs.", #monetizationReport.Flagged))
end

local services: Types.ServiceRegistry = {
	ProfileManager = ProfileManager,
	InventoryService = InventoryService,
	AchievementService = AchievementService,
	ConsumableService = ConsumableService,
	GameplayAnalytics = GameplayAnalytics,
	CombatService = CombatService,
	EnemyAIService = EnemyAIService,
	SkillAndReviveService = SkillAndReviveService,
	GachaService = GachaService,
	EvolutionService = EvolutionService,
	CraftAndMapService = CraftAndMapService,
	TraitService = TraitService,
	MineService = MineService,
	ForgeService = ForgeService,
	TowerService = TowerService,
	RaidService = RaidService,
	MatchTeleportService = MatchTeleportService,
	MonetizationService = MonetizationService,
}

type LifecycleService = {
	Init: (services: Types.ServiceRegistry) -> (),
	Start: () -> (),
}

local bootOrder: { { Name: string, Module: LifecycleService } } = {
	{ Name = "ProfileManager", Module = ProfileManager :: any },
	{ Name = "InventoryService", Module = InventoryService :: any },
	{ Name = "AchievementService", Module = AchievementService :: any },
	{ Name = "ConsumableService", Module = ConsumableService :: any },
	{ Name = "EnemyAIService", Module = EnemyAIService :: any },
	{ Name = "SkillAndReviveService", Module = SkillAndReviveService :: any },
	{ Name = "CombatService", Module = CombatService :: any },
	{ Name = "GachaService", Module = GachaService :: any },
	{ Name = "EvolutionService", Module = EvolutionService :: any },
	{ Name = "CraftAndMapService", Module = CraftAndMapService :: any },
	{ Name = "TraitService", Module = TraitService :: any },
	{ Name = "ForgeService", Module = ForgeService :: any },
	{ Name = "MatchTeleportService", Module = MatchTeleportService },
	{ Name = "TowerService", Module = TowerService :: any },
	{ Name = "RaidService", Module = RaidService :: any },
	{ Name = "MonetizationService", Module = MonetizationService :: any },
}
if not isCombatServer then
	table.insert(bootOrder, 12, { Name = "MineService", Module = MineService :: any })
end

for _, entry in ipairs(bootOrder) do
	local ok, err = pcall(function()
		entry.Module.Init(services)
	end)
	if not ok then
		warn(string.format("[Main.server] Init failed for %s: %s", entry.Name, tostring(err)))
	end
end

for _, entry in ipairs(bootOrder) do
	local ok, err = pcall(function()
		entry.Module.Start()
	end)
	if not ok then
		warn(string.format("[Main.server] Start failed for %s: %s", entry.Name, tostring(err)))
	end
end

if isCombatServer then
	MatchTeleportService.StartCombatServerBootstrap(TowerService.LaunchTransferredTower, RaidService.LaunchTransferredRaid)
end

Players.PlayerRemoving:Connect(function(player: Player)
	Remotes.CleanupPlayer(player)
end)

print(string.format(
	"[AnimeMultiverseAutoBattler v2.0] Server booted — Role=%s (CrossServer=%s).",
	PlaceConfig.GetServerRole(),
	tostring(PlaceConfig.ShouldUseCrossServerMatch())
))
