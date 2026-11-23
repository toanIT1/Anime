--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)

local SettingsAndTeleportUI = {}

local WORLD_DESCRIPTIONS: { [string]: string } = {
	Lobby = "Central hub for Forge, Evolutions, Trial & Raid portals.",
	DragonBall = "Starter anime world. Defeat Frieza Scout & Frieza Final Form.",
	OnePiece = "High seas adventure. Battle Donquixote Officer & Doflamingo.",
	JujutsuKaisen = "Endgame cursed realm. Challenge Grade-1 Curse & Mahoraga.",
	MiningZone = "Crystal cavern with 4 ore zones to forge & enhance gear.",
}

local WORLD_ACCENTS: { [string]: Color3 } = {
	Lobby = Color3.fromHex("#FBBF24"),
	DragonBall = Color3.fromHex("#4ADE80"),
	OnePiece = Color3.fromHex("#38BDF8"),
	JujutsuKaisen = Color3.fromHex("#A855F7"),
	MiningZone = Color3.fromHex("#F97316"),
}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local initialized = false
local started = false
local requestBusy = false

local teleportShell: UIComponents.ModalShellHandle? = nil
local teleportScroll: ScrollingFrame? = nil
local lastTeleportKey: string = ""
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

local function clearChildren(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") and c.Name ~= "ChromeFrame" then
			c:Destroy()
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

local function invokeWorldAction(remoteName: string, worldId: string)
	if requestBusy then
		return
	end
	requestBusy = true
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(remoteName):InvokeServer(worldId)
		end)
		requestBusy = false
		if not ok or type(res) ~= "table" then
			UIComponents.ShowToast("World action failed.", "Error")
			return
		end
		if res.Success then
			UIComponents.ShowToast(tostring(res.Message or "World updated!"), "Success")
			if remoteName == Remotes.FunctionNames.TeleportWorld then
				UIComponents.CloseModal("Teleport")
			end
		else
			UIComponents.ShowToast(tostring(res.Message or "Action failed."), "Error")
		end
	end)
end

local function refreshTeleportModal(profile: Types.PlayerProfileData?)
	local scroll = teleportScroll
	if not scroll then
		return
	end

	local unlockedMap = if profile and profile.UnlockedWorlds then profile.UnlockedWorlds else { Lobby = true, DragonBall = true, MiningZone = true }
	local sigParts: { string } = {}
	for _, wId in ipairs(GameConfig.WorldOrder) do
		table.insert(sigParts, wId .. ":" .. (if unlockedMap[wId] == true then "1" else "0"))
	end
	local key = table.concat(sigParts, "|")
	if key == lastTeleportKey and #scroll:GetChildren() > 2 then
		return
	end
	lastTeleportKey = key

	local savedPos = scroll.CanvasPosition
	clearChildren(scroll)
	for idx, wId in ipairs(GameConfig.WorldOrder) do
		local wCfg = (GameConfig.Worlds :: { [string]: any })[wId]
		if wCfg then
			local accent = WORLD_ACCENTS[wId] or AnimeTheme.Colors.Teleport.Neon
			local isUnlocked = unlockedMap[wId] == true
			local unlockCost = wCfg.UnlockGold or 0

			local row = AnimeTheme.CreateInnerCard(
				scroll,
				UDim2.new(1, 0, 0, 74),
				UDim2.fromOffset(0, 0),
				if isUnlocked then accent else AnimeTheme.Colors.Divider,
				47
			)
			row.LayoutOrder = idx

			local iconSlot = AnimeTheme.CreateSlotCard(
				row,
				UDim2.fromOffset(48, 48),
				UDim2.new(0, 12, 0.5, -24),
				accent,
				48,
				AnimeTheme.Colors.ShellBg
			)
			local tpIcon = AnimeIcons.CreateImage(iconSlot.Inner, "Store_Teleport", {
				Name = "TeleportIconAI",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.84, 0.84),
				DropShadow = true,
				ZIndex = 50,
			})
			AnimeTheme.AttachCardHover(row, row:FindFirstChildOfClass("UIStroke"), tpIcon, 1.0)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Position = UDim2.fromOffset(72, 10)
			nameLbl.Size = UDim2.new(1, -244, 0, 24)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.FredokaOne
			nameLbl.TextSize = 18
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextColor3 = accent
			nameLbl.Text = wCfg.DisplayName or wId
			nameLbl.ZIndex = 49
			nameLbl.Parent = row
			AnimeTheme.ApplyTextConstraint(nameLbl, 12, 18)
			AnimeTheme.ApplyTextStroke(nameLbl, 1.6)

			local descLbl = Instance.new("TextLabel")
			descLbl.Position = UDim2.fromOffset(72, 36)
			descLbl.Size = UDim2.new(1, -244, 0, 28)
			descLbl.BackgroundTransparency = 1
			descLbl.Font = Enum.Font.GothamBold
			descLbl.TextSize = 11
			descLbl.TextWrapped = true
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
			descLbl.Text = WORLD_DESCRIPTIONS[wId] or "Anime Realm"
			descLbl.ZIndex = 49
			descLbl.Parent = row

			if isUnlocked then
				AnimeTheme.CreateJuicyButton({
					Parent = row,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -16, 0.5, 0),
					Size = UDim2.fromOffset(138, 40),
					Text = "TELEPORT",
					TextSize = 15,
					LightColor = AnimeTheme.Colors.ActionCyan.Light,
					DarkColor = AnimeTheme.Colors.ActionCyan.Dark,
					ZIndex = 49,
					OnClick = function()
						invokeWorldAction(Remotes.FunctionNames.TeleportWorld, wId)
					end,
				})
			else
				AnimeTheme.CreateJuicyButton({
					Parent = row,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -16, 0.5, 0),
					Size = UDim2.fromOffset(146, 40),
					Text = "UNLOCK (" .. AnimeTheme.FormatCompact(unlockCost) .. "G)",
					TextSize = 13,
					LightColor = AnimeTheme.Colors.ActionGold.Light,
					DarkColor = AnimeTheme.Colors.ActionGold.Dark,
					SparkOnClick = true,
					ZIndex = 49,
					OnClick = function()
						invokeWorldAction(Remotes.FunctionNames.UnlockWorld, wId)
					end,
				})
			end
		end
	end
	scroll.CanvasPosition = savedPos
end

function SettingsAndTeleportUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	-- -------------------- MODAL A: SETTINGS (Green Neon #4ADE80, Exact 6 AI Toggles in 2-Column Grid) --------------------
	local sShell = UIComponents.CreateModalShell({
		ModalId = "Settings",
		Title = "SETTINGS",
		GlowTheme = "Settings",
		Size = UDim2.fromOffset(820, 350),
		OnOpened = refreshSettingsVisuals,
	})

	local toggleGridHost = AnimeTheme.CreateInnerCard(
		sShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		45
	)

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
		"Hide Other Players VFX",
		"Hide combat VFX from other players",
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
		"Disable aura effects on S-Tier units",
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
		"Turn off floating combat damage popups",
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
		"Automatically keep sprint active",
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
		"BGM",
		"Toggle world background music",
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
		"SFX",
		"Toggle UI and combat sound effects",
		localSettings.SFXVolume > 0.01,
		function(val)
			localSettings.SFXVolume = if val then 0.75 else 0
			persistSettings()
		end,
		6,
		47
	)

	-- -------------------- MODAL B: TELEPORT (Registered for World Portals) --------------------
	local tShell = UIComponents.CreateModalShell({
		ModalId = "Teleport",
		Title = "TELEPORT",
		GlowTheme = "Teleport",
		Size = UDim2.fromOffset(760, 460),
		OnOpened = function()
			refreshTeleportModal(UIComponents.GetProfile())
		end,
	})
	teleportShell = tShell

	local tContainer = AnimeTheme.CreateInnerCard(
		tShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		46
	)

	local tScroll = Instance.new("ScrollingFrame")
	tScroll.Position = UDim2.fromOffset(4, 4)
	tScroll.Size = UDim2.new(1, -8, 1, -8)
	tScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	tScroll.ZIndex = 47
	tScroll.Parent = tContainer
	AnimeTheme.StyleScrollingFrame(tScroll)
	teleportScroll = tScroll

	local tList = Instance.new("UIListLayout")
	tList.FillDirection = Enum.FillDirection.Vertical
	tList.Padding = UDim.new(0, 8)
	tList.SortOrder = Enum.SortOrder.LayoutOrder
	tList.Parent = tScroll
	local tPad = Instance.new("UIPadding")
	tPad.PaddingTop = UDim.new(0, 10)
	tPad.PaddingLeft = UDim.new(0, 10)
	tPad.PaddingRight = UDim.new(0, 10)
	tPad.PaddingBottom = UDim.new(0, 10)
	tPad.Parent = tScroll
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
		if teleportShell and teleportShell.IsOpen() then
			refreshTeleportModal(profile)
		end
	end)
end

return SettingsAndTeleportUI
