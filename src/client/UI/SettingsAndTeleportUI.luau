--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)

type DailyTabKey = "Daily" | "Online" | "UpdateLog"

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

local settingsShell: UIComponents.ModalShellHandle? = nil
local teleportShell: UIComponents.ModalShellHandle? = nil
local dailyShell: UIComponents.ModalShellHandle? = nil

-- Settings State & Toggles
local localSettings: Types.PlayerSettings = {
	BGMVolume = 0.75,
	SFXVolume = 0.75,
	HideOtherUnits = false,
	HideOtherVFX = false,
	HideAuras = false,
	ShowDamageNumbers = true,
}
local autoSprintEnabled = false
local lowLagEnabled = false

local toggles: { [string]: AnimeTheme.ToggleSwitchHandle } = {}
local bgmVolumeTabs: { [number]: AnimeTheme.PillTabHandle } = {}
local sfxVolumeTabs: { [number]: AnimeTheme.PillTabHandle } = {}

-- Teleport Refs
local teleportScroll: ScrollingFrame? = nil

-- Daily & Gifts State & Refs
local activeDailyTab: DailyTabKey = "Daily"
local dailyTabHandles: { [DailyTabKey]: AnimeTheme.PillTabHandle } = {}
local dailyLoginPage: ScrollingFrame? = nil
local onlineGiftsPage: ScrollingFrame? = nil
local updateLogPage: ScrollingFrame? = nil

local dailyDayButtons: { [number]: AnimeTheme.JuicyBtnHandle } = {}
local onlineButtons: { [number]: AnimeTheme.JuicyBtnHandle } = {}
local onlineTimerLabels: { [number]: TextLabel } = {}

local lastOnlineSyncClock = os.clock()
local lastOnlineSecondsBase = 0

local function clearChildren(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function formatCountdown(secondsLeft: number): string
	local clamped = math.max(0, math.floor(secondsLeft))
	local mins = math.floor(clamped / 60)
	local secs = clamped % 60
	return string.format("%02d:%02d", mins, secs)
end

local function buildRewardSummary(reward: { [string]: any }): string
	local parts: { string } = {}
	if type(reward.Gold) == "number" and reward.Gold > 0 then
		table.insert(parts, AnimeTheme.FormatCompact(reward.Gold) .. " G")
	end
	if type(reward.Gems) == "number" and reward.Gems > 0 then
		table.insert(parts, AnimeTheme.FormatCompact(reward.Gems) .. " Gem")
	end
	if type(reward.ExpEssence) == "number" and reward.ExpEssence > 0 then
		table.insert(parts, tostring(reward.ExpEssence) .. " EXP")
	end
	if type(reward.RaidTickets) == "number" and reward.RaidTickets > 0 then
		table.insert(parts, tostring(reward.RaidTickets) .. " Ticket")
	end
	if type(reward.MaterialId) == "string" and type(reward.MaterialCount) == "number" then
		table.insert(parts, string.format("%dx %s", reward.MaterialCount, reward.MaterialId))
	end
	return table.concat(parts, " + ")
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
	if toggles.HideOtherUnits then toggles.HideOtherUnits.SetState(localSettings.HideOtherUnits) end

	lowLagEnabled = localSettings.HideOtherUnits and localSettings.HideOtherVFX and localSettings.HideAuras
	if toggles.LowLag then toggles.LowLag.SetState(lowLagEnabled) end

	local bgmPct = math.floor(math.clamp(localSettings.BGMVolume, 0, 1) * 100 + 0.5)
	for stepPct, tab in pairs(bgmVolumeTabs) do
		tab.SetActive(math.abs(bgmPct - stepPct) <= 12)
	end
	local sfxPct = math.floor(math.clamp(localSettings.SFXVolume, 0, 1) * 100 + 0.5)
	for stepPct, tab in pairs(sfxVolumeTabs) do
		tab.SetActive(math.abs(sfxPct - stepPct) <= 12)
	end
end

local function invokeRetentionAction(payload: { [string]: any }, fallbackMsg: string)
	if requestBusy then
		return
	end
	requestBusy = true
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RetentionAction):InvokeServer(payload)
		end)
		requestBusy = false
		if not ok or type(res) ~= "table" then
			UIComponents.ShowToast("Request failed.", "Error")
			return
		end
		local success = res.Success == true
		UIComponents.ShowToast(tostring(res.Message or (if success then fallbackMsg else "Failed.")), if success then "Success" else "Warning")
	end)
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

-- ============================================================================
-- 1. TELEPORT MODAL REFRESH
-- ============================================================================
local function refreshTeleportModal(profile: Types.PlayerProfileData?)
	local scroll = teleportScroll
	if not scroll then
		return
	end
	clearChildren(scroll)

	local unlockedMap = if profile and profile.UnlockedWorlds then profile.UnlockedWorlds else { Lobby = true, DragonBall = true, MiningZone = true }
	for idx, wId in ipairs(GameConfig.WorldOrder) do
		local wCfg = (GameConfig.Worlds :: { [string]: any })[wId]
		if wCfg then
			local accent = WORLD_ACCENTS[wId] or AnimeTheme.Colors.Teleport.Neon
			local isUnlocked = unlockedMap[wId] == true
			local unlockCost = wCfg.UnlockGold or 0

			local row = Instance.new("Frame")
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, -8, 0, 74)
			row.BackgroundColor3 = AnimeTheme.Colors.CardBg
			row.ZIndex = 47
			row.Parent = scroll
			AnimeTheme.AddCorner(row, UDim.new(0, 11))
			AnimeTheme.AddStroke(row, 1.8, if isUnlocked then accent else AnimeTheme.Colors.Divider, if isUnlocked then 0.2 else 0)

			local iconBox = Instance.new("Frame")
			iconBox.AnchorPoint = Vector2.new(0, 0.5)
			iconBox.Position = UDim2.new(0, 12, 0.5, 0)
			iconBox.Size = UDim2.fromOffset(44, 44)
			iconBox.BackgroundColor3 = AnimeTheme.Colors.ShellBg
			iconBox.ZIndex = 48
			iconBox.Parent = row
			AnimeTheme.AddCorner(iconBox, UDim.new(0, 9))
			AnimeTheme.AddStroke(iconBox, 1.5, accent, 0)
			AnimeIcons.DrawTeleportPortal(iconBox)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Position = UDim2.fromOffset(68, 10)
			nameLbl.Size = UDim2.new(1, -230, 0, 24)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.FredokaOne
			nameLbl.TextSize = 18
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextColor3 = accent
			nameLbl.Text = wCfg.DisplayName or wId
			nameLbl.ZIndex = 48
			nameLbl.Parent = row
			AnimeTheme.ApplyTextStroke(nameLbl, 1.6)

			local descLbl = Instance.new("TextLabel")
			descLbl.Position = UDim2.fromOffset(68, 36)
			descLbl.Size = UDim2.new(1, -230, 0, 26)
			descLbl.BackgroundTransparency = 1
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextSize = 11
			descLbl.TextWrapped = true
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
			descLbl.Text = WORLD_DESCRIPTIONS[wId] or "Anime Realm"
			descLbl.ZIndex = 48
			descLbl.Parent = row

			if isUnlocked then
				AnimeTheme.CreateJuicyButton({
					Parent = row,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -14, 0.5, 0),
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
					Position = UDim2.new(1, -14, 0.5, 0),
					Size = UDim2.fromOffset(146, 40),
					Text = "UNLOCK (" .. AnimeTheme.FormatCompact(unlockCost) .. "G)",
					TextSize = 13,
					LightColor = AnimeTheme.Colors.ActionGold.Light,
					DarkColor = AnimeTheme.Colors.ActionGold.Dark,
					ZIndex = 49,
					OnClick = function()
						invokeWorldAction(Remotes.FunctionNames.UnlockWorld, wId)
					end,
				})
			end
		end
	end
end

-- ============================================================================
-- 2. DAILY LOGIN & ONLINE GIFTS REFRESH
-- ============================================================================
local function refreshDailyModal(profile: Types.PlayerProfileData?)
	local streak = if profile and profile.DailyTracking then (profile.DailyTracking.LoginStreak or 0) else 0
	local claimedToday = if profile and profile.DailyTracking then (profile.DailyTracking.ClaimedDailyLoginToday == true) else false
	local targetDay = ((streak) % 7) + 1

	for day = 1, 7 do
		local btn = dailyDayButtons[day]
		if btn then
			if claimedToday and day <= streak then
				btn.SetText("CLAIMED")
				btn.SetEnabled(false)
			elseif (not claimedToday) and day == targetDay then
				btn.SetText("CLAIM")
				btn.SetColors(AnimeTheme.Colors.ActionGreen.Light, AnimeTheme.Colors.ActionGreen.Dark)
				btn.SetEnabled(true)
			elseif day < targetDay then
				btn.SetText("CLAIMED")
				btn.SetEnabled(false)
			else
				btn.SetText("LOCKED")
				btn.SetEnabled(false)
			end
		end
	end

	local claimedOnline = if profile and profile.DailyTracking and profile.DailyTracking.ClaimedOnlineRewardsToday
		then profile.DailyTracking.ClaimedOnlineRewardsToday
		else {}
	local elapsedSinceSync = math.max(0, os.clock() - lastOnlineSyncClock)
	local currentOnlineSecs = lastOnlineSecondsBase + elapsedSinceSync

	for i, milestone in ipairs(GameConfig.Retention.OnlineMilestones) do
		local btn = onlineButtons[i]
		local lbl = onlineTimerLabels[i]
		local isDone = claimedOnline[i] == true
		local rem = math.max(0, (milestone.Seconds or 0) - currentOnlineSecs)
		if lbl then
			lbl.Text = if isDone then "CLAIMED" elseif rem <= 0 then "READY!" else formatCountdown(rem)
			lbl.TextColor3 = if isDone then AnimeTheme.Colors.TextMuted elseif rem <= 0 then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextCyan
		end
		if btn then
			if isDone then
				btn.SetText("CLAIMED")
				btn.SetEnabled(false)
			elseif rem <= 0 then
				btn.SetText("CLAIM NOW")
				btn.SetColors(AnimeTheme.Colors.ActionGreen.Light, AnimeTheme.Colors.ActionGreen.Dark)
				btn.SetEnabled(true)
			else
				btn.SetText(formatCountdown(rem))
				btn.SetEnabled(false)
			end
		end
	end
end

local function setDailyTab(tab: DailyTabKey)
	activeDailyTab = tab
	for key, handle in pairs(dailyTabHandles) do
		handle.SetActive(key == tab)
	end
	if dailyLoginPage then dailyLoginPage.Visible = (tab == "Daily") end
	if onlineGiftsPage then onlineGiftsPage.Visible = (tab == "Online") end
	if updateLogPage then updateLogPage.Visible = (tab == "UpdateLog") end
end

-- ============================================================================
-- 3. LIFECYCLE & MODAL BUILDERS
-- ============================================================================
function SettingsAndTeleportUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	-- -------------------- MODAL A: SETTINGS (Green Neon, 2-Column 8 Toggles) --------------------
	local sShell = UIComponents.CreateModalShell({
		ModalId = "Settings",
		Title = "SETTINGS",
		GlowTheme = "Settings",
		HeaderStyle = "SilverBadge",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = refreshSettingsVisuals,
	})
	settingsShell = sShell

	local toggleGridHost = Instance.new("Frame")
	toggleGridHost.Size = UDim2.new(1, 0, 1, -86)
	toggleGridHost.BackgroundColor3 = Color3.fromHex("#0B0F19")
	toggleGridHost.ZIndex = 45
	toggleGridHost.Parent = sShell.ContentArea
	AnimeTheme.AddCorner(toggleGridHost, UDim.new(0, 12))
	AnimeTheme.AddStroke(toggleGridHost, 1.5, AnimeTheme.Colors.Divider, 0)

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.49, 0, 0, 56)
	grid.CellPadding = UDim2.new(0.02, 0, 0, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = toggleGridHost

	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop = UDim.new(0, 14)
	gPad.PaddingLeft = UDim.new(0, 14)
	gPad.PaddingRight = UDim.new(0, 14)
	gPad.Parent = toggleGridHost

	toggles.HideOtherVFX = AnimeTheme.CreateToggleSwitch(
		toggleGridHost,
		"Hide Other Players VFX",
		"Hide skills & effects from other players to boost FPS",
		localSettings.HideOtherVFX,
		function(val)
			localSettings.HideOtherVFX = val
			persistSettings()
		end,
		1,
		47
	)

	toggles.HideAuras = AnimeTheme.CreateToggleSwitch(
		toggleGridHost,
		"Hide S-Rank Auras",
		"Disable floating clouds & aura particles on S-Tier units",
		localSettings.HideAuras,
		function(val)
			localSettings.HideAuras = val
			persistSettings()
		end,
		2,
		47
	)

	toggles.HideDamageNumbers = AnimeTheme.CreateToggleSwitch(
		toggleGridHost,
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
		toggleGridHost,
		"Auto-Sprint",
		"Automatically keep sprint active while moving",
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
		toggleGridHost,
		"Background Music (BGM)",
		"Toggle game world background music",
		localSettings.BGMVolume > 0.01,
		function(val)
			localSettings.BGMVolume = if val then 0.75 else 0
			refreshSettingsVisuals()
			persistSettings()
		end,
		5,
		47
	)

	toggles.SFX = AnimeTheme.CreateToggleSwitch(
		toggleGridHost,
		"Sound Effects (SFX)",
		"Toggle combat, summon, and UI click sounds",
		localSettings.SFXVolume > 0.01,
		function(val)
			localSettings.SFXVolume = if val then 0.75 else 0
			refreshSettingsVisuals()
			persistSettings()
		end,
		6,
		47
	)

	toggles.HideOtherUnits = AnimeTheme.CreateToggleSwitch(
		toggleGridHost,
		"Hide Other Players Units",
		"Hide ally squad models from other players in lobby & raids",
		localSettings.HideOtherUnits,
		function(val)
			localSettings.HideOtherUnits = val
			persistSettings()
		end,
		7,
		47
	)

	toggles.LowLag = AnimeTheme.CreateToggleSwitch(
		toggleGridHost,
		"Low-Lag Performance Mode",
		"1-click optimize: hide other units, VFX & S-Rank auras",
		lowLagEnabled,
		function(val)
			lowLagEnabled = val
			localSettings.HideOtherUnits = val
			localSettings.HideOtherVFX = val
			localSettings.HideAuras = val
			refreshSettingsVisuals()
			persistSettings()
		end,
		8,
		47
	)

	-- Bottom Volume Preset Fine-Tuning Bar
	local volBar = Instance.new("Frame")
	volBar.Position = UDim2.new(0, 0, 1, -76)
	volBar.Size = UDim2.new(1, 0, 0, 72)
	volBar.BackgroundColor3 = Color3.fromHex("#0B0F19")
	volBar.ZIndex = 46
	volBar.Parent = sShell.ContentArea
	AnimeTheme.AddCorner(volBar, UDim.new(0, 12))
	AnimeTheme.AddStroke(volBar, 1.5, AnimeTheme.Colors.Settings.Neon, 0.35)

	local function buildVolRow(titleTxt: string, yPos: number, targetMap: { [number]: AnimeTheme.PillTabHandle }, onPick: (number) -> ())
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(16, yPos)
		lbl.Size = UDim2.fromOffset(110, 26)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextSize = 14
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = AnimeTheme.Colors.Settings.Neon
		lbl.Text = titleTxt
		lbl.ZIndex = 47
		lbl.Parent = volBar

		for idx, pct in ipairs({ 0, 25, 50, 75, 100 }) do
			local pill = AnimeTheme.CreatePillTab(volBar, tostring(pct) .. "%", UDim2.fromOffset(66, 24), AnimeTheme.Colors.Settings.Dark, function()
				onPick(pct / 100)
			end, idx, 48)
			pill.Button.Position = UDim2.fromOffset(134 + (idx - 1) * 74, yPos + 1)
			targetMap[pct] = pill
		end
	end

	buildVolRow("BGM Level:", 8, bgmVolumeTabs, function(v)
		localSettings.BGMVolume = v
		refreshSettingsVisuals()
		persistSettings()
	end)
	buildVolRow("SFX Level:", 38, sfxVolumeTabs, function(v)
		localSettings.SFXVolume = v
		refreshSettingsVisuals()
		persistSettings()
	end)

	-- -------------------- MODAL B: TELEPORT --------------------
	local tShell = UIComponents.CreateModalShell({
		ModalId = "Teleport",
		Title = "TELEPORT",
		GlowTheme = "Teleport",
		HeaderStyle = "CyanStation",
		Size = UDim2.fromOffset(760, 460),
		OnOpened = function()
			refreshTeleportModal(UIComponents.GetProfile())
		end,
	})
	teleportShell = tShell

	local tScroll = Instance.new("ScrollingFrame")
	tScroll.Size = UDim2.fromScale(1, 1)
	tScroll.BackgroundColor3 = Color3.fromHex("#0B0F19")
	tScroll.BorderSizePixel = 0
	tScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	tScroll.ScrollBarThickness = 5
	tScroll.ZIndex = 46
	tScroll.Parent = tShell.ContentArea
	AnimeTheme.AddCorner(tScroll, UDim.new(0, 12))
	AnimeTheme.AddStroke(tScroll, 1.5, AnimeTheme.Colors.Divider, 0)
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

	-- -------------------- MODAL C: DAILY / ONLINE GIFTS / UPDATE LOG --------------------
	local dShell = UIComponents.CreateModalShell({
		ModalId = "Daily",
		Title = "GIFTS & NEWS",
		GlowTheme = "Daily",
		HeaderStyle = "FloatingGold3D",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshDailyModal(UIComponents.GetProfile())
		end,
	})
	dailyShell = dShell

	local dTopLayout = Instance.new("UIListLayout")
	dTopLayout.FillDirection = Enum.FillDirection.Horizontal
	dTopLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	dTopLayout.Padding = UDim.new(0, 8)
	dTopLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dTopLayout.Parent = dShell.TopBarSlot

	dailyTabHandles.Daily = AnimeTheme.CreatePillTab(dShell.TopBarSlot, "Daily Login (7d)", UDim2.fromOffset(128, 28), AnimeTheme.Colors.Units.Dark, function()
		setDailyTab("Daily")
	end, 1, 56)

	dailyTabHandles.Online = AnimeTheme.CreatePillTab(dShell.TopBarSlot, "Online Gifts (6)", UDim2.fromOffset(126, 28), AnimeTheme.Colors.Equipment.Dark, function()
		setDailyTab("Online")
	end, 2, 56)

	dailyTabHandles.UpdateLog = AnimeTheme.CreatePillTab(dShell.TopBarSlot, "Update Log", UDim2.fromOffset(102, 28), AnimeTheme.Colors.Index.Dark, function()
		setDailyTab("UpdateLog")
	end, 3, 56)

	-- Page 1: Daily Login 7 Days
	local dPage = Instance.new("ScrollingFrame")
	dPage.Size = UDim2.fromScale(1, 1)
	dPage.BackgroundColor3 = Color3.fromHex("#0B0F19")
	dPage.BorderSizePixel = 0
	dPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
	dPage.CanvasSize = UDim2.new(0, 0, 0, 0)
	dPage.ScrollBarThickness = 5
	dPage.ZIndex = 46
	dPage.Parent = dShell.ContentArea
	AnimeTheme.AddCorner(dPage, UDim.new(0, 12))
	AnimeTheme.AddStroke(dPage, 1.5, AnimeTheme.Colors.Divider, 0)
	dailyLoginPage = dPage

	local dGrid = Instance.new("UIGridLayout")
	dGrid.CellSize = UDim2.fromOffset(178, 174)
	dGrid.CellPadding = UDim2.fromOffset(12, 12)
	dGrid.SortOrder = Enum.SortOrder.LayoutOrder
	dGrid.Parent = dPage
	local dPad = Instance.new("UIPadding")
	dPad.PaddingTop = UDim.new(0, 12)
	dPad.PaddingLeft = UDim.new(0, 12)
	dPad.PaddingBottom = UDim.new(0, 12)
	dPad.Parent = dPage

	for day = 1, 7 do
		local rDef = GameConfig.Retention.DailyLoginRewards[day]
		local card = Instance.new("Frame")
		card.LayoutOrder = day
		card.BackgroundColor3 = AnimeTheme.Colors.CardBg
		card.ZIndex = 47
		card.Parent = dPage
		AnimeTheme.AddCorner(card, UDim.new(0, 10))
		AnimeTheme.AddStroke(card, if day == 7 then 2.2 else 1.5, if day == 7 then AnimeTheme.Colors.Units.Neon else AnimeTheme.Colors.Divider, 0)

		local dayLbl = Instance.new("TextLabel")
		dayLbl.Position = UDim2.fromOffset(8, 8)
		dayLbl.Size = UDim2.new(1, -16, 0, 22)
		dayLbl.BackgroundTransparency = 1
		dayLbl.Font = Enum.Font.FredokaOne
		dayLbl.TextSize = 17
		dayLbl.TextColor3 = AnimeTheme.Colors.TextGold
		dayLbl.Text = "DAY " .. tostring(day)
		dayLbl.ZIndex = 48
		dayLbl.Parent = card
		AnimeTheme.ApplyTextStroke(dayLbl, 1.6)

		local iBox = Instance.new("Frame")
		iBox.AnchorPoint = Vector2.new(0.5, 0)
		iBox.Position = UDim2.new(0.5, 0, 0, 34)
		iBox.Size = UDim2.fromOffset(44, 44)
		iBox.BackgroundTransparency = 1
		iBox.ZIndex = 48
		iBox.Parent = card
		if day == 7 then AnimeIcons.DrawGiftBox(iBox) else AnimeIcons.DrawGoldCoin(iBox) end

		local rwTxt = Instance.new("TextLabel")
		rwTxt.Position = UDim2.fromOffset(8, 82)
		rwTxt.Size = UDim2.new(1, -16, 0, 42)
		rwTxt.BackgroundTransparency = 1
		rwTxt.Font = Enum.Font.GothamBold
		rwTxt.TextSize = 11
		rwTxt.TextWrapped = true
		rwTxt.TextColor3 = AnimeTheme.Colors.TextPrimary
		rwTxt.Text = if rDef then buildRewardSummary(rDef) else ""
		rwTxt.ZIndex = 48
		rwTxt.Parent = card

		dailyDayButtons[day] = AnimeTheme.CreateJuicyButtonHandle({
			Parent = card,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -20, 0, 34),
			Text = "CLAIM",
			TextSize = 14,
			LightColor = AnimeTheme.Colors.ActionGreen.Light,
			DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
			ZIndex = 49,
			OnClick = function()
				invokeRetentionAction({ Action = "ClaimDailyLogin" }, "Daily login reward claimed!")
			end,
		})
	end

	-- Page 2: Online Playtime Gifts (6 Milestones)
	local oPage = Instance.new("ScrollingFrame")
	oPage.Size = UDim2.fromScale(1, 1)
	oPage.BackgroundColor3 = Color3.fromHex("#0B0F19")
	oPage.BorderSizePixel = 0
	oPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
	oPage.CanvasSize = UDim2.new(0, 0, 0, 0)
	oPage.ScrollBarThickness = 5
	oPage.Visible = false
	oPage.ZIndex = 46
	oPage.Parent = dShell.ContentArea
	AnimeTheme.AddCorner(oPage, UDim.new(0, 12))
	AnimeTheme.AddStroke(oPage, 1.5, AnimeTheme.Colors.Divider, 0)
	onlineGiftsPage = oPage

	local oGrid = Instance.new("UIGridLayout")
	oGrid.CellSize = UDim2.fromOffset(244, 118)
	oGrid.CellPadding = UDim2.fromOffset(12, 12)
	oGrid.SortOrder = Enum.SortOrder.LayoutOrder
	oGrid.Parent = oPage
	local oPad = Instance.new("UIPadding")
	oPad.PaddingTop = UDim.new(0, 12)
	oPad.PaddingLeft = UDim.new(0, 12)
	oPad.PaddingBottom = UDim.new(0, 12)
	oPad.Parent = oPage

	for i, milestone in ipairs(GameConfig.Retention.OnlineMilestones) do
		local mCard = Instance.new("Frame")
		mCard.LayoutOrder = i
		mCard.BackgroundColor3 = AnimeTheme.Colors.CardBg
		mCard.ZIndex = 47
		mCard.Parent = oPage
		AnimeTheme.AddCorner(mCard, UDim.new(0, 10))
		AnimeTheme.AddStroke(mCard, 1.5, AnimeTheme.Colors.Equipment.Neon, 0.35)

		local mins = math.floor(milestone.Seconds / 60)
		local mTitle = Instance.new("TextLabel")
		mTitle.Position = UDim2.fromOffset(12, 8)
		mTitle.Size = UDim2.fromOffset(120, 20)
		mTitle.BackgroundTransparency = 1
		mTitle.Font = Enum.Font.FredokaOne
		mTitle.TextSize = 15
		mTitle.TextXAlignment = Enum.TextXAlignment.Left
		mTitle.TextColor3 = AnimeTheme.Colors.TextPrimary
		mTitle.Text = string.format("Play %dm", mins)
		mTitle.ZIndex = 48
		mTitle.Parent = mCard

		local tLbl = Instance.new("TextLabel")
		tLbl.AnchorPoint = Vector2.new(1, 0)
		tLbl.Position = UDim2.new(1, -12, 0, 8)
		tLbl.Size = UDim2.fromOffset(80, 20)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.GothamBold
		tLbl.TextSize = 12
		tLbl.TextXAlignment = Enum.TextXAlignment.Right
		tLbl.TextColor3 = AnimeTheme.Colors.TextCyan
		tLbl.Text = formatCountdown(milestone.Seconds)
		tLbl.ZIndex = 48
		tLbl.Parent = mCard
		onlineTimerLabels[i] = tLbl

		local mRw = Instance.new("TextLabel")
		mRw.Position = UDim2.fromOffset(12, 32)
		mRw.Size = UDim2.new(1, -24, 0, 32)
		mRw.BackgroundTransparency = 1
		mRw.Font = Enum.Font.GothamBold
		mRw.TextSize = 11
		mRw.TextWrapped = true
		mRw.TextXAlignment = Enum.TextXAlignment.Left
		mRw.TextColor3 = AnimeTheme.Colors.TextGold
		mRw.Text = buildRewardSummary(milestone)
		mRw.ZIndex = 48
		mRw.Parent = mCard

		onlineButtons[i] = AnimeTheme.CreateJuicyButtonHandle({
			Parent = mCard,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -24, 0, 34),
			Text = formatCountdown(milestone.Seconds),
			TextSize = 13,
			LightColor = AnimeTheme.Colors.ActionGreen.Light,
			DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
			ZIndex = 49,
			OnClick = function()
				invokeRetentionAction({ Action = "ClaimOnlineReward", MilestoneIndex = i }, "Online reward claimed!")
			end,
		})
	end

	-- Page 3: Update Log
	local uPage = Instance.new("ScrollingFrame")
	uPage.Size = UDim2.fromScale(1, 1)
	uPage.BackgroundColor3 = Color3.fromHex("#0B0F19")
	uPage.BorderSizePixel = 0
	uPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
	uPage.CanvasSize = UDim2.new(0, 0, 0, 0)
	uPage.ScrollBarThickness = 5
	uPage.Visible = false
	uPage.ZIndex = 46
	uPage.Parent = dShell.ContentArea
	AnimeTheme.AddCorner(uPage, UDim.new(0, 12))
	AnimeTheme.AddStroke(uPage, 1.5, AnimeTheme.Colors.Divider, 0)
	updateLogPage = uPage

	local uList = Instance.new("UIListLayout")
	uList.FillDirection = Enum.FillDirection.Vertical
	uList.Padding = UDim.new(0, 10)
	uList.SortOrder = Enum.SortOrder.LayoutOrder
	uList.Parent = uPage
	local uPad = Instance.new("UIPadding")
	uPad.PaddingTop = UDim.new(0, 12)
	uPad.PaddingLeft = UDim.new(0, 12)
	uPad.PaddingRight = UDim.new(0, 12)
	uPad.Parent = uPage

	for idx, entry in ipairs(GameConfig.Retention.UpdateLog) do
		local uCard = Instance.new("Frame")
		uCard.LayoutOrder = idx
		uCard.Size = UDim2.new(1, 0, 0, 170)
		uCard.BackgroundColor3 = AnimeTheme.Colors.CardBg
		uCard.ZIndex = 47
		uCard.Parent = uPage
		AnimeTheme.AddCorner(uCard, UDim.new(0, 10))
		AnimeTheme.AddStroke(uCard, 1.6, AnimeTheme.Colors.Index.Neon, 0.35)

		local verLbl = Instance.new("TextLabel")
		verLbl.Position = UDim2.fromOffset(16, 10)
		verLbl.Size = UDim2.new(1, -32, 0, 24)
		verLbl.BackgroundTransparency = 1
		verLbl.Font = Enum.Font.FredokaOne
		verLbl.TextSize = 18
		verLbl.TextXAlignment = Enum.TextXAlignment.Left
		verLbl.TextColor3 = AnimeTheme.Colors.TextGold
		verLbl.Text = string.format("%s (%s)", entry.Version, entry.Date)
		verLbl.ZIndex = 48
		verLbl.Parent = uCard

		local bodyText = Instance.new("TextLabel")
		bodyText.Position = UDim2.fromOffset(16, 40)
		bodyText.Size = UDim2.new(1, -32, 1, -48)
		bodyText.BackgroundTransparency = 1
		bodyText.Font = Enum.Font.Gotham
		bodyText.TextSize = 12
		bodyText.TextWrapped = true
		bodyText.TextXAlignment = Enum.TextXAlignment.Left
		bodyText.TextYAlignment = Enum.TextYAlignment.Top
		bodyText.TextColor3 = AnimeTheme.Colors.TextPrimary
		local lines: { string } = {}
		for _, hl in ipairs(entry.Highlights) do
			table.insert(lines, "- " .. hl)
		end
		bodyText.Text = table.concat(lines, "\n")
		bodyText.ZIndex = 48
		bodyText.Parent = uCard
	end

	setDailyTab("Daily")
end

function SettingsAndTeleportUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function(profile: Types.PlayerProfileData)
		if profile.Settings then
			localSettings = copySettings(profile.Settings)
			refreshSettingsVisuals()
			if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.ApplySettings then
				pcall(controllersRef.WorldAndVFXController.ApplySettings, copySettings(localSettings))
			end
		end
		if profile.DailyTracking then
			lastOnlineSecondsBase = profile.DailyTracking.OnlineSecondsToday or 0
			lastOnlineSyncClock = os.clock()
		end
		if teleportShell and teleportShell.IsOpen() then
			refreshTeleportModal(profile)
		end
		if dailyShell and dailyShell.IsOpen() then
			refreshDailyModal(profile)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			if dailyShell and dailyShell.IsOpen() then
				refreshDailyModal(UIComponents.GetProfile())
			end
		end
	end)
end

function SettingsAndTeleportUI.OpenTab(tabName: string)
	if tabName == "Teleport" then
		UIComponents.OpenModal("Teleport")
	elseif tabName == "Daily" or tabName == "DailyGifts" then
		setDailyTab("Daily")
		UIComponents.OpenModal("Daily")
	elseif tabName == "UpdateLog" or tabName == "Updates" then
		setDailyTab("UpdateLog")
		UIComponents.OpenModal("Daily")
	else
		UIComponents.OpenModal("Settings")
	end
end

return SettingsAndTeleportUI
