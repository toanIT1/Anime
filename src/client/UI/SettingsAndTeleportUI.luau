--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.AnimeTheme)
local UIComponents = require(script.Parent.UIComponents)

local SettingsAndTeleportUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local initialized = false
local started = false

local lastSettingsKey: string = ""

-- Exact 6 Settings Toggles (Section 3.4.2) synced to DataManager
local localSettings: Types.PlayerSettings = {
	BGMVolume = 0.75,
	SFXVolume = 0.75,
	HideOtherUnits = false,
	HideOtherVFX = false,
	HideAuras = false,
	ShowDamageNumbers = true,
}
local autoSprintEnabled = false
local toggles: { [string]: AnimeTheme.ToggleSwitchHandle } = {}

local function styleObsidianToggleRow(row: Frame)
	row.ClipsDescendants = true

	local stroke = row:FindFirstChild("CardStroke")
	if stroke and stroke:IsA("UIStroke") then
		stroke.Transparency = 0.26
		local sGrad = stroke:FindFirstChild("StrokeGradient")
		if sGrad and sGrad:IsA("UIGradient") then
			sGrad.Color = ColorSequence.new(
				AnimeTheme.Colors.Settings.Neon:Lerp(AnimeTheme.Colors.Divider, 0.62),
				Color3.fromHex("#161924")
			)
		end
	end
end

local function copySettings(src: Types.PlayerSettings): Types.PlayerSettings
	return {
		BGMVolume = src.BGMVolume,
		SFXVolume = src.SFXVolume,
		HideOtherUnits = src.HideOtherUnits,
		HideOtherVFX = src.HideOtherVFX,
		HideAuras = src.HideAuras,
		ShowDamageNumbers = src.ShowDamageNumbers,
	}
end

local function persistSettings()
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.ApplySettings then
		pcall(controllersRef.WorldAndVFXController.ApplySettings, copySettings(localSettings))
	end
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RetentionAction):InvokeServer({
				Action = "UpdateSettings",
				Settings = localSettings,
			})
		end)
		if not ok then
			UIComponents.ShowToast("Failed to save settings.", "Error")
		elseif type(res) == "table" and res.Success == false and type(res.Message) == "string" then
			UIComponents.ShowToast(res.Message, "Error")
		end
	end)
end

local function refreshSettingsVisuals()
	if toggles.HideOtherVFX then toggles.HideOtherVFX.SetState(localSettings.HideOtherVFX) end
	if toggles.HideAuras then toggles.HideAuras.SetState(localSettings.HideAuras) end
	if toggles.HideDamageNumbers then toggles.HideDamageNumbers.SetState(not localSettings.ShowDamageNumbers) end
	if toggles.AutoSprint then toggles.AutoSprint.SetState(autoSprintEnabled) end
	if toggles.BGM then toggles.BGM.SetState(localSettings.BGMVolume > 0.01) end
	if toggles.SFX then toggles.SFX.SetState(localSettings.SFXVolume > 0.01) end
end

function SettingsAndTeleportUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	-- -------------------- MODAL A: SETTINGS (Frost-Cyan #5CE1FF, Exact 6 Obsidian Toggle Cards) --------------------
	local sShell = UIComponents.CreateModalShell({
		ModalId = "Settings",
		Title = "SETTINGS",
		GlowTheme = "Settings",
		TransitionMode = "ScalePop",
		Size = UDim2.fromOffset(820, 350),
		OnOpened = refreshSettingsVisuals,
	})

	local toggleGridHost = AnimeTheme.CreateInnerCard(
		sShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Settings.Neon,
		45,
		nil,
		{ SpotlightAlpha = 0.88 }
	)
	toggleGridHost.ClipsDescendants = true

	local gridContainer = Instance.new("Frame")
	gridContainer.Name = "GridContainer"
	gridContainer.Size = UDim2.fromScale(1, 1)
	gridContainer.BackgroundTransparency = 1
	gridContainer.ZIndex = 46
	gridContainer.Parent = toggleGridHost

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.49, 0, 0, 68)
	grid.CellPadding = UDim2.new(0.02, 0, 0, 14)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridContainer

	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop = UDim.new(0, 18)
	gPad.PaddingBottom = UDim.new(0, 18)
	gPad.PaddingLeft = UDim.new(0, 16)
	gPad.PaddingRight = UDim.new(0, 16)
	gPad.Parent = gridContainer

	toggles.HideOtherVFX = AnimeTheme.CreateToggleSwitch(
		gridContainer,
		"Hide Other VFX",
		"Hide other players' effects",
		localSettings.HideOtherVFX,
		function(val)
			localSettings.HideOtherVFX = val
			persistSettings()
		end,
		1,
		47
	)

	toggles.HideAuras = AnimeTheme.CreateToggleSwitch(
		gridContainer,
		"Hide S-Rank Auras",
		"Disable S-tier glow",
		localSettings.HideAuras,
		function(val)
			localSettings.HideAuras = val
			persistSettings()
		end,
		2,
		47
	)

	toggles.HideDamageNumbers = AnimeTheme.CreateToggleSwitch(
		gridContainer,
		"Hide Damage Numbers",
		"Hide floating hit numbers",
		not localSettings.ShowDamageNumbers,
		function(val)
			localSettings.ShowDamageNumbers = not val
			persistSettings()
		end,
		3,
		47
	)

	toggles.AutoSprint = AnimeTheme.CreateToggleSwitch(
		gridContainer,
		"Auto-Sprint",
		"Always sprint",
		autoSprintEnabled,
		function(val)
			autoSprintEnabled = val
			localPlayer:SetAttribute("AutoSprintEnabled", val)
			UIComponents.ShowToast(if val then "Auto-Sprint enabled." else "Auto-Sprint disabled.", "Info")
		end,
		4,
		47
	)

	toggles.BGM = AnimeTheme.CreateToggleSwitch(
		gridContainer,
		"Music (BGM)",
		"Background music",
		localSettings.BGMVolume > 0.01,
		function(val)
			localSettings.BGMVolume = if val then 0.75 else 0
			persistSettings()
		end,
		5,
		47
	)

	toggles.SFX = AnimeTheme.CreateToggleSwitch(
		gridContainer,
		"Sound (SFX)",
		"UI & combat audio",
		localSettings.SFXVolume > 0.01,
		function(val)
			localSettings.SFXVolume = if val then 0.75 else 0
			persistSettings()
		end,
		6,
		47
	)

	for _, handle in pairs(toggles) do
		styleObsidianToggleRow(handle.Row)
	end
end

function SettingsAndTeleportUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function(profile: Types.PlayerProfileData)
		if profile.Settings then
			local s = profile.Settings
			local settingsKey = string.format(
				"%.2f|%.2f|%s|%s|%s|%s",
				s.BGMVolume,
				s.SFXVolume,
				tostring(s.HideOtherUnits),
				tostring(s.HideOtherVFX),
				tostring(s.HideAuras),
				tostring(s.ShowDamageNumbers)
			)
			if settingsKey ~= lastSettingsKey then
				lastSettingsKey = settingsKey
				localSettings = copySettings(s)
				refreshSettingsVisuals()
				if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.ApplySettings then
					pcall(controllersRef.WorldAndVFXController.ApplySettings, copySettings(localSettings))
				end
			end
		end
	end)
end

return SettingsAndTeleportUI
