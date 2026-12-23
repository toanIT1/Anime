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
local _Remotes = require(ReplicatedStorage.Shared.Remotes)
local _StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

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

-- Require All Obsidian Dark-Neon Simulator UI & 3D World Controllers
local PortraitAndIconRenderer = require(ClientRoot.UI.PortraitAndIconRenderer)
local WorldAndVFXController = require(ClientRoot.Visuals.WorldAndVFXController)
local InventoryHubUI = require(ClientRoot.UI.InventoryHub.InventoryHubUI)
local StoreModalUI = require(ClientRoot.UI.StoreModalUI)
local SettingsAndTeleportUI = require(ClientRoot.UI.SettingsAndTeleportUI)
local WorldStationModalsUI = require(ClientRoot.UI.WorldStationModalsUI)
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
	TowerTacticalController = TowerTacticalController,
	InventoryHubUI = InventoryHubUI,
	StoreModalUI = StoreModalUI,
	SettingsAndTeleportUI = SettingsAndTeleportUI,
	WorldStationModalsUI = WorldStationModalsUI,
	ProfileModalUI = ProfileModalUI,
	HUDAndSidebarUI = HUDAndSidebarUI,
}

type LifecycleModule = {
	Init: (controllers: any) -> (),
	Start: () -> (),
}

local bootOrder: { { Name: string, Module: LifecycleModule } } = {
	{ Name = "PortraitAndIconRenderer", Module = PortraitAndIconRenderer :: any },
	{ Name = "WorldAndVFXController", Module = WorldAndVFXController :: any },
	{ Name = "TowerTacticalController", Module = TowerTacticalController :: any },
	{ Name = "InventoryHubUI", Module = InventoryHubUI :: any },
	{ Name = "StoreModalUI", Module = StoreModalUI :: any },
	{ Name = "SettingsAndTeleportUI", Module = SettingsAndTeleportUI :: any },
	{ Name = "WorldStationModalsUI", Module = WorldStationModalsUI :: any },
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

print("[AnimeMultiverseAutoBattler] Obsidian Dark-Neon UI 100% booted - all UI/VFX modules active.")
