--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer
if not localPlayer then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	localPlayer = Players.LocalPlayer
end
local _playerGui = (localPlayer :: Player):WaitForChild("PlayerGui")
local _sharedReady = ReplicatedStorage:WaitForChild("Shared")

local _Types = require(ReplicatedStorage.Shared.Types)
local _GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local PlaceConfig = require(ReplicatedStorage.Shared.PlaceConfig)
local _Remotes = require(ReplicatedStorage.Shared.Remotes)
local _StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local isCombatServer = PlaceConfig.IsCombatServer()

local ClientRoot = script.Parent
local _uiReady = ClientRoot:WaitForChild("UI")
local _visualsReady = ClientRoot:WaitForChild("Visuals")

-- Bootstrap Obsidian Dark-Neon Theme, AI Art Manifest, Root ScreenGui & Profile State Bus
local AnimeArtManifest = require(ClientRoot.UI.AnimeArtManifest)
local AnimeIcons = require(ClientRoot.UI.AnimeIcons)
local AnimeTheme = require(ClientRoot.UI.AnimeTheme)
local UITheme = require(ClientRoot.UI.UITheme)
local UIComponents = require(ClientRoot.UI.UIComponents)
UIComponents.GetRootGui()
UIComponents.EnsureProfileSyncStarted()

-- Mine moon-event cutscene VFX: only active on Lobby Place.
if not isCombatServer then
	local MineEventVisuals = require(ClientRoot.Visuals.MineEventVisuals)
	MineEventVisuals.SetToastCallback(UIComponents.ShowToast)
	_Remotes.GetEvent(_Remotes.EventNames.MineMeteorEvent).OnClientEvent:Connect(MineEventVisuals.HandleServerEvent)
end

-- ServerNotification toast hook for MatchTeleport & Raid alerts
_Remotes.GetEvent(_Remotes.EventNames.ServerNotification).OnClientEvent:Connect(function(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local tbl = payload :: { [string]: unknown }
	if tbl.Type == "MatchTeleport" and type(tbl.Message) == "string" then
		UIComponents.ShowToast(tbl.Message, "Info")
	end
end)

-- Summon sanctuary VFX: self-contained visual controller started alongside the other visuals.
local SummonSanctuaryEffects = require(ClientRoot.Visuals.SummonSanctuaryEffects)
local ForgeIslandEffects = require(ClientRoot.Visuals.ForgeIslandEffects)
local ArenaAtmosphereController = require(ClientRoot.Visuals.ArenaAtmosphereController)

-- Require All Obsidian Dark-Neon Simulator UI & 3D World Controllers
local PortraitAndIconRenderer = require(ClientRoot.UI.PortraitAndIconRenderer)
local WorldAndVFXController = require(ClientRoot.Visuals.WorldAndVFXController)
local AudioController = require(ClientRoot.Audio.AudioController)
local InventoryHubUI = require(ClientRoot.UI.InventoryHub.InventoryHubUI)
local StoreModalUI = require(ClientRoot.UI.StoreModalUI)
local SettingsAndTeleportUI = require(ClientRoot.UI.SettingsAndTeleportUI)
local WorldStationModalsUI = require(ClientRoot.UI.WorldStationModalsUI)
local PlayHubModalUI = require(ClientRoot.UI.PlayHubModalUI)
local TraitModalUI = require(ClientRoot.UI.TraitModalUI)
local UnitUpgradeUI = require(ClientRoot.UI.UnitUpgradeUI)
local SoulTowerModalUI = require(ClientRoot.UI.SoulTowerModalUI)
local CraftModalUI = require(ClientRoot.UI.CraftModalUI)
local BattleInteractiveHUD = require(ClientRoot.UI.BattleInteractiveHUD)
local ProfileModalUI = require(ClientRoot.UI.ProfileModalUI)
local TowerTacticalController = require(ClientRoot.Combat.TowerTacticalController)
local HUDAndSidebarUI = require(ClientRoot.UI.HUDAndSidebarUI)

local controllers = {
	AnimeArtManifest = AnimeArtManifest,
	AnimeTheme = AnimeTheme,
	AnimeIcons = AnimeIcons,
	UITheme = UITheme,
	UIComponents = UIComponents,
	PortraitAndIconRenderer = PortraitAndIconRenderer,
	WorldAndVFXController = WorldAndVFXController,
	ArenaAtmosphereController = ArenaAtmosphereController,
	AudioController = AudioController,
	TowerTacticalController = TowerTacticalController,
	InventoryHubUI = InventoryHubUI,
	StoreModalUI = StoreModalUI,
	SettingsAndTeleportUI = SettingsAndTeleportUI,
	WorldStationModalsUI = WorldStationModalsUI,
	PlayHubModalUI = PlayHubModalUI,
	TraitModalUI = TraitModalUI,
	UnitUpgradeUI = UnitUpgradeUI,
	SoulTowerModalUI = SoulTowerModalUI,
	CraftModalUI = CraftModalUI,
	BattleInteractiveHUD = BattleInteractiveHUD,
	ProfileModalUI = ProfileModalUI,
	HUDAndSidebarUI = HUDAndSidebarUI,
}

type LifecycleModule = {
	Init: (controllers: any) -> (),
	Start: () -> (),
}

local bootOrder: { { Name: string, Module: LifecycleModule } } = {
	{ Name = "PortraitAndIconRenderer", Module = PortraitAndIconRenderer :: any },
	{ Name = "AudioController", Module = AudioController :: any },
	{ Name = "WorldAndVFXController", Module = WorldAndVFXController :: any },
	{ Name = "ArenaAtmosphereController", Module = ArenaAtmosphereController },
	{ Name = "TowerTacticalController", Module = TowerTacticalController :: any },
	{ Name = "InventoryHubUI", Module = InventoryHubUI :: any },
	{ Name = "StoreModalUI", Module = StoreModalUI :: any },
	{ Name = "SettingsAndTeleportUI", Module = SettingsAndTeleportUI :: any },
	{ Name = "WorldStationModalsUI", Module = WorldStationModalsUI :: any },
	{ Name = "PlayHubModalUI", Module = PlayHubModalUI :: any },
	{ Name = "TraitModalUI", Module = TraitModalUI :: any },
	{ Name = "UnitUpgradeUI", Module = UnitUpgradeUI },
	{ Name = "SoulTowerModalUI", Module = SoulTowerModalUI :: any },
	{ Name = "CraftModalUI", Module = CraftModalUI :: any },
	{ Name = "BattleInteractiveHUD", Module = BattleInteractiveHUD :: any },
	{ Name = "ProfileModalUI", Module = ProfileModalUI :: any },
	{ Name = "HUDAndSidebarUI", Module = HUDAndSidebarUI :: any },
}

-- Phase A: Deterministic Init(controllers) (registers all Modals first)
for _, entry in ipairs(bootOrder) do
	local ok, err = pcall(function()
		entry.Module.Init(controllers)
	end)
	if not ok then
		warn(string.format("[Main.client] Init failed for %s: %s", entry.Name, tostring(err)))
	end
end

-- Phase B: Deterministic Start()
for _, entry in ipairs(bootOrder) do
	local ok, err = pcall(function()
		entry.Module.Start()
	end)
	if not ok then
		warn(string.format("[Main.client] Start failed for %s: %s", entry.Name, tostring(err)))
	end
end

-- Phase C: Standalone Lobby visual controllers (skipped on Combat Sub-Place)
if not isCombatServer then
	local spawnPlaza = workspace:FindFirstChild("SpawnPlaza")
	if spawnPlaza and spawnPlaza:GetAttribute("AstralReach") then
		require(ClientRoot.Visuals.AstralReach).Start()
	else
		local ok, err = pcall(function()
			SummonSanctuaryEffects.Start()
		end)
		if not ok then
			warn(string.format("[Main.client] Start failed for SummonSanctuaryEffects: %s", tostring(err)))
		end

		ok, err = pcall(function()
			ForgeIslandEffects.Start()
		end)
		if not ok then
			warn(string.format("[Main.client] Start failed for ForgeIslandEffects: %s", tostring(err)))
		end
	end
end

print(string.format(
	"[AnimeMultiverseAutoBattler] Obsidian Dark-Neon UI 100%% booted — Role=%s.",
	PlaceConfig.GetServerRole()
))
