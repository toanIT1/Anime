--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- 1. Bootstrap Shared Contracts & Remote Containers immediately
local Types = require(ReplicatedStorage.Shared.Types)
local _GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local _StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local ServerRoot = script.Parent

-- 2. Build Non-Destructive Mock World & Assets before Services start
local MockWorldBuilder = require(ServerRoot.Bootstrap.MockWorldBuilder)
MockWorldBuilder.BuildIfMissing()

task.spawn(VFXAssets.EnsureReplicatedTemplatesAsync)

local UnitModelFactory = require(ServerRoot.Bootstrap.UnitModelFactory)
task.spawn(UnitModelFactory.BuildAll)

-- 3. Require All 13 Server Services
local ProfileManager = require(ServerRoot.Data.ProfileManager)
local InventoryService = require(ServerRoot.Data.InventoryService)
local AchievementService = require(ServerRoot.Data.AchievementService)

local CombatService = require(ServerRoot.Combat.CombatService)
local EnemyAIService = require(ServerRoot.Combat.EnemyAIService)
local SkillAndReviveService = require(ServerRoot.Combat.SkillAndReviveService)

local GachaService = require(ServerRoot.Progression.GachaService)
local EvolutionService = require(ServerRoot.Progression.EvolutionService)
local CraftAndMapService = require(ServerRoot.Progression.CraftAndMapService)

local MineService = require(ServerRoot.WorldModes.MineService)
local ForgeService = require(ServerRoot.WorldModes.ForgeService)
local DungeonModeService = require(ServerRoot.WorldModes.DungeonModeService)
local TowerModeService = require(ServerRoot.WorldModes.TowerModeService)
local TowerShopService = require(ServerRoot.Economy.TowerShopService)

local MonetizationService = require(ServerRoot.Economy.MonetizationService)

-- 4. Assemble Strongly-Typed ServiceRegistry
local services: Types.ServiceRegistry = {
	ProfileManager = ProfileManager,
	InventoryService = InventoryService,
	AchievementService = AchievementService,
	CombatService = CombatService,
	EnemyAIService = EnemyAIService,
	SkillAndReviveService = SkillAndReviveService,
	GachaService = GachaService,
	EvolutionService = EvolutionService,
	CraftAndMapService = CraftAndMapService,
	MineService = MineService,
	ForgeService = ForgeService,
	DungeonModeService = DungeonModeService,
	TowerModeService = TowerModeService,
	TowerShopService = TowerShopService,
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
	{ Name = "EnemyAIService", Module = EnemyAIService :: any },
	{ Name = "SkillAndReviveService", Module = SkillAndReviveService :: any },
	{ Name = "CombatService", Module = CombatService :: any },
	{ Name = "GachaService", Module = GachaService :: any },
	{ Name = "EvolutionService", Module = EvolutionService :: any },
	{ Name = "CraftAndMapService", Module = CraftAndMapService :: any },
	{ Name = "MineService", Module = MineService :: any },
	{ Name = "ForgeService", Module = ForgeService :: any },
	{ Name = "DungeonModeService", Module = DungeonModeService :: any },
	{ Name = "TowerModeService", Module = TowerModeService :: any },
	{ Name = "TowerShopService", Module = TowerShopService :: any },
	{ Name = "MonetizationService", Module = MonetizationService :: any },
}

-- 5. Phase A: Deterministic Init(services)
for _, entry in ipairs(bootOrder) do
	local ok, err = pcall(function()
		entry.Module.Init(services)
	end)
	if not ok then
		warn(string.format("[Main.server] Init failed for %s: %s", entry.Name, tostring(err)))
	end
end

-- 6. Phase B: Deterministic Start()
for _, entry in ipairs(bootOrder) do
	local ok, err = pcall(function()
		entry.Module.Start()
	end)
	if not ok then
		warn(string.format("[Main.server] Start failed for %s: %s", entry.Name, tostring(err)))
	end
end

-- 7. Rate-limiter cleanup on player disconnect
Players.PlayerRemoving:Connect(function(player: Player)
	Remotes.CleanupPlayer(player)
end)

print("[AnimeMultiverseAutoBattler v1.0] Server booted — all 13 services & MockWorldBuilder ready.")
