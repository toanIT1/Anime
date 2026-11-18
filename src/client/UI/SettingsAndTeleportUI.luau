--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type DailyTabKey = "Daily" | "UpdateLog"

local SettingsAndTeleportUI = {}

local WORLD_DESCRIPTIONS: { [string]: string } = {
	Lobby = "Central hub for Forge, Evolutions, Trial & Raid portals.",
	DragonBall = "Starter anime world. Defeat Frieza Scout & Frieza Final Form.",
	OnePiece = "High seas adventure. Battle Donquixote Officer & Doflamingo.",
	JujutsuKaisen = "Endgame cursed realm. Challenge Grade-1 Curse & Mahoraga.",
	MiningZone = "Crystal cavern with 4 ore zones to forge & enhance gear.",
}

local WORLD_ICONS: { [string]: string } = {
	Lobby = "RaidCrest",
	DragonBall = "VortexPortal",
	OnePiece = "VortexPortal",
	JujutsuKaisen = "VortexPortal",
	MiningZone = "GoldPickaxe",
}

local MATERIAL_LABELS: { [string]: string } = {
	IronOre = "Iron Ore",
	IronHammer = "Iron Hammer",
	MasterHammer = "Master Hammer",
	ProtectionHammer = "Protect Hammer",
}

local controllersRef: any = nil
local settingsShell: UIComponents.ModalShellHandle? = nil
local teleportShell: UIComponents.ModalShellHandle? = nil
local dailyShell: UIComponents.ModalShellHandle? = nil

local activeDailyTab: DailyTabKey = "Daily"
local initialized = false
local started = false
local requestBusy = false

local dailyTabButtons: { [DailyTabKey]: UIComponents.GlossyButtonHandle } = {}
local dailyTabPages: { [DailyTabKey]: Frame } = {}

-- Settings modal state & widgets
local localSettings: Types.PlayerSettings = {
	BGMVolume = 0.75,
	SFXVolume = 0.75,
	HideOtherUnits = false,
	HideOtherVFX = false,
	HideAuras = false,
	ShowDamageNumbers = true,
}
local toggleButtons: { [string]: UIComponents.GlossyButtonHandle } = {}
local volumeOptionButtons: { [string]: { [number]: UIComponents.GlossyButtonHandle } } = {}
local volumeValueLabels: { [string]: TextLabel } = {}

-- Teleport modal widgets
local teleportScroll: ScrollingFrame? = nil

-- Daily & Gifts modal widgets & timer tracking
local lastOnlineSyncClock = os.clock()
local lastOnlineSecondsBase = 0
local onlineCountdownLabels: { [number]: TextLabel } = {}
local onlineClaimButtons: { [number]: UIComponents.GlossyButtonHandle } = {}
local dailyLoginButtons: { [number]: UIComponents.GlossyButtonHandle } = {}

local function normalizeDailyTabKey(raw: string?): DailyTabKey
	if raw == "UpdateLog" or raw == "Updates" then
		return "UpdateLog"
	end
	return "Daily"
end

local function formatCountdown(secondsLeft: number): string
	local clamped = math.max(0, math.floor(secondsLeft))
	local mins = math.floor(clamped / 60)
	local secs = clamped % 60
	return string.format("%02d:%02d", mins, secs)
end

local function formatDurationLabel(totalSeconds: number): string
	local mins = math.floor(totalSeconds / 60)
	return string.format("%dm", mins)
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

local function applyAndPersistSettings(newSettings: Types.PlayerSettings)
	localSettings = copySettings(newSettings)

	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.ApplySettings then
		controllersRef.WorldAndVFXController.ApplySettings(copySettings(localSettings))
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
	local boolKeys: { { Key: string, Value: boolean } } = {
		{ Key = "HideOtherUnits", Value = localSettings.HideOtherUnits },
		{ Key = "HideOtherVFX", Value = localSettings.HideOtherVFX },
		{ Key = "HideAuras", Value = localSettings.HideAuras },
		{ Key = "ShowDamageNumbers", Value = localSettings.ShowDamageNumbers },
	}
	for _, entry in ipairs(boolKeys) do
		local btn = toggleButtons[entry.Key]
		if btn then
			if entry.Value then
				btn.SetText("ON")
				btn.SetPreset("Green")
			else
				btn.SetText("OFF")
				btn.SetPreset("Red")
			end
		end
	end

	local volKeys: { { Key: string, Value: number } } = {
		{ Key = "BGMVolume", Value = localSettings.BGMVolume },
		{ Key = "SFXVolume", Value = localSettings.SFXVolume },
	}
	for _, entry in ipairs(volKeys) do
		local pct = math.floor(math.clamp(entry.Value, 0, 1) * 100 + 0.5)
		local lbl = volumeValueLabels[entry.Key]
		if lbl then
			lbl.Text = string.format("%d%%", pct)
		end
		local btnMap = volumeOptionButtons[entry.Key]
		if btnMap then
			for stepPct, stepBtn in pairs(btnMap) do
				if math.abs(pct - stepPct) <= 12 then
					stepBtn.SetPreset("Cyan")
				else
					stepBtn.SetPreset("DarkTab")
				end
			end
		end
	end
end

local function invokeRetentionAction(payload: { [string]: any }, onSuccessMessage: string?, onDone: ((boolean) -> ())?)
	if requestBusy then
		return
	end
	requestBusy = true
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RetentionAction):InvokeServer(payload)
		end)
		requestBusy = false
		if not ok then
			UIComponents.ShowToast("Action failed. Please try again.", "Error")
			if onDone then
				onDone(false)
			end
			return
		end
		local success = false
		if type(res) == "table" then
			if res.Success then
				success = true
				UIComponents.ShowToast(res.Message or onSuccessMessage or "Success!", "Success")
			else
				UIComponents.ShowToast(res.Message or "Unable to complete action.", "Error")
			end
		end
		if onDone then
			onDone(success)
		end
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
		if not ok then
			UIComponents.ShowToast("World request failed.", "Error")
			return
		end
		if type(res) == "table" then
			if res.Success then
				UIComponents.ShowToast(res.Message or "World updated!", "Success")
				if remoteName == Remotes.FunctionNames.TeleportWorld then
					UIComponents.CloseModal("Teleport")
				end
			else
				UIComponents.ShowToast(res.Message or "Action failed.", "Error")
			end
		end
	end)
end

local function buildRewardSummary(reward: { [string]: any }): string
	local parts: { string } = {}
	if type(reward.Gold) == "number" and reward.Gold > 0 then
		table.insert(parts, UIComponents.FormatCompact(reward.Gold) .. " Gold")
	end
	if type(reward.Gems) == "number" and reward.Gems > 0 then
		table.insert(parts, UIComponents.FormatCompact(reward.Gems) .. " Gems")
	end
	if type(reward.ExpEssence) == "number" and reward.ExpEssence > 0 then
		table.insert(parts, tostring(reward.ExpEssence) .. " EXP")
	end
	if type(reward.RaidTickets) == "number" and reward.RaidTickets > 0 then
		table.insert(parts, tostring(reward.RaidTickets) .. " Raid Tkt")
	end
	if type(reward.MaterialId) == "string" and type(reward.MaterialCount) == "number" then
		local matName = MATERIAL_LABELS[reward.MaterialId] or reward.MaterialId
		table.insert(parts, string.format("%dx %s", reward.MaterialCount, matName))
	end
	return table.concat(parts, " + ")
end

local function createCardFrame(parent: Instance, name: string, height: number, layoutOrder: number, strokeColor: Color3?): Frame
	local card = Instance.new("Frame")
	card.Name = name
	card.Size = UDim2.new(1, -8, 0, height)
	card.LayoutOrder = layoutOrder
	card.BackgroundColor3 = UITheme.Colors.CardSurface
	card.BorderSizePixel = 0
	card.ZIndex = 55
	card.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.RowCard
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = strokeColor or UITheme.Colors.RecessedBorder
	stroke.Thickness = 1.8
	stroke.Parent = card

	return card
end

local function createText(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	font: Enum.Font,
	textSize: number,
	color: Color3,
	alignX: Enum.TextXAlignment?,
	strokeThickness: number?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextColor3 = color
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = 56
	lbl.Parent = parent
	if strokeThickness and strokeThickness > 0 then
		UIComponents.ApplyTextStroke(lbl, strokeThickness)
	end
	return lbl
end

local function createIconBox(parent: Instance, iconType: string, sizePx: number, pos: UDim2, borderColor: Color3): Frame
	local box = Instance.new("Frame")
	box.Name = "IconBox"
	box.Size = UDim2.fromOffset(sizePx, sizePx)
	box.Position = pos
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.BackgroundColor3 = UITheme.Colors.RecessedPanel
	box.BorderSizePixel = 0
	box.ZIndex = 56
	box.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = box

	local stroke = Instance.new("UIStroke")
	stroke.Color = borderColor
	stroke.Thickness = 2.0
	stroke.Parent = box

	PortraitAndIconRenderer.Attach3DIcon(box, iconType)
	return box
end

-- ============================================================================
-- MODAL 1: SETTINGS (Lag Optimization Toggles & Volume Bars)
-- ============================================================================
local function buildSettingsContent(container: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "SettingsScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Settings
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = container

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = scroll

	local toggleDefs: { { Key: string, Title: string, Desc: string, Icon: string } } = {
		{
			Key = "HideOtherUnits",
			Title = "Hide Other Units",
			Desc = "Hide other players' anime squad models to boost FPS.",
			Icon = "CrossedSwords",
		},
		{
			Key = "HideOtherVFX",
			Title = "Hide Other VFX",
			Desc = "Disable skill particles & explosions from other squads.",
			Icon = "FlameShard",
		},
		{
			Key = "HideAuras",
			Title = "Hide S-Rank Auras",
			Desc = "Hide glowing Thien Menh Chi Tu clouds above S-Potential units.",
			Icon = "SStarBadge",
		},
		{
			Key = "ShowDamageNumbers",
			Title = "Damage Numbers",
			Desc = "Display floating hit & critical damage numbers in combat.",
			Icon = "GoldStar",
		},
	}

	for idx, def in ipairs(toggleDefs) do
		local card = createCardFrame(scroll, def.Key .. "Card", 60, idx)
		createIconBox(card, def.Icon, 44, UDim2.new(0, 10, 0.5, 0), UITheme.WindowGlows.Settings)

		createText(
			card,
			def.Title,
			UDim2.new(1, -200, 0, 24),
			UDim2.fromOffset(66, 7),
			UITheme.Fonts.Primary,
			20,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Left,
			2.0
		)
		createText(
			card,
			def.Desc,
			UDim2.new(1, -200, 0, 18),
			UDim2.fromOffset(66, 33),
			UITheme.Fonts.Secondary,
			12,
			UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Left,
			0
		)

		local toggleBtn = UIComponents.CreateGlossyButton({
			Parent = card,
			Name = def.Key .. "Toggle",
			Text = "OFF",
			Size = UDim2.fromOffset(108, 38),
			Position = UDim2.new(1, -14, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Preset = "Red",
			TextSize = 18,
			ZIndex = 57,
			OnActivated = function()
				local nextSettings = copySettings(localSettings)
				if def.Key == "HideOtherUnits" then
					nextSettings.HideOtherUnits = not nextSettings.HideOtherUnits
				elseif def.Key == "HideOtherVFX" then
					nextSettings.HideOtherVFX = not nextSettings.HideOtherVFX
				elseif def.Key == "HideAuras" then
					nextSettings.HideAuras = not nextSettings.HideAuras
				elseif def.Key == "ShowDamageNumbers" then
					nextSettings.ShowDamageNumbers = not nextSettings.ShowDamageNumbers
				end
				applyAndPersistSettings(nextSettings)
				refreshSettingsVisuals()
			end,
		})
		toggleButtons[def.Key] = toggleBtn
	end

	local volumeDefs: { { Key: string, Title: string, Icon: string } } = {
		{ Key = "BGMVolume", Title = "BGM Volume", Icon = "MagicBook" },
		{ Key = "SFXVolume", Title = "SFX Volume", Icon = "GearCog" },
	}
	local steps = { 0, 25, 50, 75, 100 }

	for vIdx, vDef in ipairs(volumeDefs) do
		local card = createCardFrame(scroll, vDef.Key .. "Card", 68, #toggleDefs + vIdx)
		createIconBox(card, vDef.Icon, 46, UDim2.new(0, 10, 0.5, 0), UITheme.WindowGlows.Station)

		createText(
			card,
			vDef.Title,
			UDim2.fromOffset(180, 26),
			UDim2.fromOffset(68, 9),
			UITheme.Fonts.Primary,
			20,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Left,
			2.0
		)

		local valLbl = createText(
			card,
			"75%",
			UDim2.fromOffset(70, 22),
			UDim2.fromOffset(68, 37),
			UITheme.Fonts.Primary,
			16,
			UITheme.Colors.ActiveCyanUnderline,
			Enum.TextXAlignment.Left,
			1.8
		)
		volumeValueLabels[vDef.Key] = valLbl

		local stepsHolder = Instance.new("Frame")
		stepsHolder.Name = "VolumeSteps"
		stepsHolder.AnchorPoint = Vector2.new(1, 0.5)
		stepsHolder.Position = UDim2.new(1, -14, 0.5, 0)
		stepsHolder.Size = UDim2.fromOffset(390, 40)
		stepsHolder.BackgroundColor3 = UITheme.Colors.RecessedPanel
		stepsHolder.BorderSizePixel = 0
		stepsHolder.ZIndex = 56
		stepsHolder.Parent = card

		local shCorner = Instance.new("UICorner")
		shCorner.CornerRadius = UITheme.Corners.Pill
		shCorner.Parent = stepsHolder

		local shStroke = Instance.new("UIStroke")
		shStroke.Color = UITheme.Colors.RecessedBorder
		shStroke.Thickness = 1.6
		shStroke.Parent = stepsHolder

		local shLayout = Instance.new("UIListLayout")
		shLayout.FillDirection = Enum.FillDirection.Horizontal
		shLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		shLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		shLayout.Padding = UDim.new(0, 6)
		shLayout.SortOrder = Enum.SortOrder.LayoutOrder
		shLayout.Parent = stepsHolder

		volumeOptionButtons[vDef.Key] = {}
		for sIdx, stepPct in ipairs(steps) do
			local stepBtn = UIComponents.CreateGlossyButton({
				Parent = stepsHolder,
				Name = string.format("Vol_%d", stepPct),
				Text = string.format("%d%%", stepPct),
				Size = UDim2.fromOffset(68, 30),
				LayoutOrder = sIdx,
				CornerRadius = UITheme.Corners.Pill,
				Preset = "DarkTab",
				TextSize = 14,
				ZIndex = 58,
				OnActivated = function()
					local nextSettings = copySettings(localSettings)
					local decimal = stepPct / 100
					if vDef.Key == "BGMVolume" then
						nextSettings.BGMVolume = decimal
					else
						nextSettings.SFXVolume = decimal
					end
					applyAndPersistSettings(nextSettings)
					refreshSettingsVisuals()
				end,
			})
			volumeOptionButtons[vDef.Key][stepPct] = stepBtn
		end
	end

	refreshSettingsVisuals()
end

-- ============================================================================
-- MODAL 2: TELEPORT (5 Worlds)
-- ============================================================================
local function rebuildTeleportTab(profile: Types.PlayerProfileData?)
	local scroll = teleportScroll
	if not scroll then
		return
	end
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for idx, worldId in ipairs(GameConfig.WorldOrder) do
		local worldDef = GameConfig.Worlds[worldId]
		if worldDef then
			local unlocked = false
			if profile and profile.UnlockedWorlds then
				unlocked = profile.UnlockedWorlds[worldId] == true
			end
			if worldDef.UnlockGold == 0 then
				unlocked = true
			end

			local cardColor = worldDef.Color or UITheme.WindowGlows.Station
			local card = createCardFrame(scroll, worldId .. "WorldCard", 76, idx, if unlocked then cardColor else UITheme.Colors.LockedBorder)
			createIconBox(card, WORLD_ICONS[worldId] or "VortexPortal", 54, UDim2.new(0, 10, 0.5, 0), cardColor)

			local badgeText = if unlocked then "UNLOCKED" else string.format("LOCKED (%s Gold)", UIComponents.FormatCompact(worldDef.UnlockGold))
			createText(
				card,
				worldDef.DisplayName,
				UDim2.new(1, -245, 0, 26),
				UDim2.fromOffset(76, 9),
				UITheme.Fonts.Primary,
				21,
				UITheme.Colors.TextWhite,
				Enum.TextXAlignment.Left,
				2.2
			)

			createText(
				card,
				WORLD_DESCRIPTIONS[worldId] or badgeText,
				UDim2.new(1, -245, 0, 18),
				UDim2.fromOffset(76, 36),
				UITheme.Fonts.Secondary,
				12,
				UITheme.Colors.TextMuted,
				Enum.TextXAlignment.Left,
				0
			)

			local statusColor = if unlocked then UITheme.Colors.StatHPEnd else UITheme.Colors.TextGold
			createText(
				card,
				badgeText,
				UDim2.new(1, -245, 0, 16),
				UDim2.fromOffset(76, 54),
				UITheme.Fonts.Secondary,
				11,
				statusColor,
				Enum.TextXAlignment.Left,
				0
			)

			if unlocked then
				UIComponents.CreateGlossyButton({
					Parent = card,
					Name = "TeleportBtn",
					Text = "TELEPORT",
					Size = UDim2.fromOffset(146, 42),
					Position = UDim2.new(1, -14, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					Preset = "Green",
					TextSize = 18,
					ZIndex = 57,
					OnActivated = function()
						invokeWorldAction(Remotes.FunctionNames.TeleportWorld, worldId)
					end,
				})
			else
				local unlockLabel = string.format("UNLOCK (%s)", UIComponents.FormatCompact(worldDef.UnlockGold))
				UIComponents.CreateGlossyButton({
					Parent = card,
					Name = "UnlockBtn",
					Text = unlockLabel,
					Size = UDim2.fromOffset(146, 42),
					Position = UDim2.new(1, -14, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					Preset = "Gold",
					TextSize = 16,
					ZIndex = 57,
					OnActivated = function()
						invokeWorldAction(Remotes.FunctionNames.UnlockWorld, worldId)
					end,
				})
			end
		end
	end
end

local function buildTeleportContent(container: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "TeleportScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Station
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = container

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = scroll

	teleportScroll = scroll
	rebuildTeleportTab(UIComponents.GetProfile())
end

-- ============================================================================
-- MODAL 3: DAILY & UPDATES (Daily Login, Online Gifts, Codes, Group, Update Log)
-- ============================================================================
local function refreshDailyTimersAndButtons(profile: Types.PlayerProfileData?)
	if not profile or not profile.DailyTracking then
		return
	end
	local tracking = profile.DailyTracking
	local currentOnlineSec = lastOnlineSecondsBase + math.max(0, math.floor(os.clock() - lastOnlineSyncClock))

	for i, milestone in ipairs(GameConfig.Retention.OnlineMilestones) do
		local claimed = tracking.ClaimedOnlineRewardsToday and tracking.ClaimedOnlineRewardsToday[i] == true
		local remaining = milestone.Seconds - currentOnlineSec
		local timerLbl = onlineCountdownLabels[i]
		local btn = onlineClaimButtons[i]

		if claimed then
			if timerLbl then
				timerLbl.Text = "CLAIMED"
				timerLbl.TextColor3 = UITheme.Colors.StatHPEnd
			end
			if btn then
				btn.SetText("CLAIMED")
				btn.SetEnabled(false)
			end
		elseif remaining <= 0 then
			if timerLbl then
				timerLbl.Text = "READY!"
				timerLbl.TextColor3 = UITheme.Colors.TextGold
			end
			if btn then
				btn.SetText("CLAIM")
				btn.SetPreset("Green")
				btn.SetEnabled(true)
			end
		else
			if timerLbl then
				timerLbl.Text = formatCountdown(remaining)
				timerLbl.TextColor3 = UITheme.Colors.TextMuted
			end
			if btn then
				btn.SetText(formatCountdown(remaining))
				btn.SetEnabled(false)
			end
		end
	end

	local streak = tracking.LoginStreak or 0
	local claimedToday = tracking.ClaimedDailyLoginToday == true
	local nextDay = (streak % 7) + 1
	if claimedToday and streak > 0 then
		nextDay = ((streak - 1) % 7) + 1
	end

	for day = 1, 7 do
		local btn = dailyLoginButtons[day]
		if btn then
			if claimedToday then
				if day <= ((streak - 1) % 7) + 1 and streak > 0 then
					btn.SetText("CLAIMED")
					btn.SetEnabled(false)
				else
					btn.SetText("LOCKED")
					btn.SetEnabled(false)
				end
			else
				if day < nextDay then
					btn.SetText("CLAIMED")
					btn.SetEnabled(false)
				elseif day == nextDay then
					btn.SetText("CLAIM")
					btn.SetPreset("Green")
					btn.SetEnabled(true)
				else
					btn.SetText("LOCKED")
					btn.SetEnabled(false)
				end
			end
		end
	end
end

local function buildDailyTab(page: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "DailyScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Achievements
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = page

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = scroll

	-- Section 1: 7-Day Daily Login
	local dailyHeader = createText(
		scroll,
		"7-DAY DAILY LOGIN",
		UDim2.new(1, -8, 0, 24),
		UDim2.fromOffset(0, 0),
		UITheme.Fonts.Primary,
		20,
		UITheme.Colors.TextGold,
		Enum.TextXAlignment.Left,
		2.0
	)
	dailyHeader.LayoutOrder = 1

	local dailyGridContainer = Instance.new("Frame")
	dailyGridContainer.Name = "DailyGridContainer"
	dailyGridContainer.Size = UDim2.new(1, -8, 0, 0)
	dailyGridContainer.AutomaticSize = Enum.AutomaticSize.Y
	dailyGridContainer.LayoutOrder = 2
	dailyGridContainer.BackgroundTransparency = 1
	dailyGridContainer.ZIndex = 54
	dailyGridContainer.Parent = scroll

	local dailyGridLayout = Instance.new("UIGridLayout")
	dailyGridLayout.CellSize = UDim2.fromOffset(96, 134)
	dailyGridLayout.CellPadding = UDim2.fromOffset(7, 8)
	dailyGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dailyGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dailyGridLayout.Parent = dailyGridContainer

	for day = 1, 7 do
		local rewardDef = GameConfig.Retention.DailyLoginRewards[day]
		local dayCard = Instance.new("Frame")
		dayCard.Name = "Day" .. tostring(day)
		dayCard.LayoutOrder = day
		dayCard.BackgroundColor3 = UITheme.Colors.CardSurface
		dayCard.BorderSizePixel = 0
		dayCard.ZIndex = 55
		dayCard.Parent = dailyGridContainer

		local dc = Instance.new("UICorner")
		dc.CornerRadius = UITheme.Corners.UnitCard
		dc.Parent = dayCard

		local ds = Instance.new("UIStroke")
		ds.Color = if day == 7 then UITheme.WindowGlows.Achievements else UITheme.Colors.RecessedBorder
		ds.Thickness = if day == 7 then 2.2 else 1.6
		ds.Parent = dayCard

		createText(
			dayCard,
			"DAY " .. tostring(day),
			UDim2.new(1, -6, 0, 20),
			UDim2.fromOffset(3, 5),
			UITheme.Fonts.Primary,
			15,
			UITheme.Colors.TextGold,
			Enum.TextXAlignment.Center,
			1.8
		)

		local iconHolder = Instance.new("Frame")
		iconHolder.AnchorPoint = Vector2.new(0.5, 0)
		iconHolder.Position = UDim2.new(0.5, 0, 0, 26)
		iconHolder.Size = UDim2.fromOffset(38, 38)
		iconHolder.BackgroundTransparency = 1
		iconHolder.ZIndex = 56
		iconHolder.Parent = dayCard
		PortraitAndIconRenderer.Attach3DIcon(iconHolder, if day == 7 then "GoldTrophy" else "GoldCoin")

		local rewardText = createText(
			dayCard,
			if rewardDef then buildRewardSummary(rewardDef) else "",
			UDim2.new(1, -8, 0, 28),
			UDim2.fromOffset(4, 66),
			UITheme.Fonts.Secondary,
			10,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Center,
			1.2
		)
		rewardText.TextWrapped = true
		rewardText.TextTruncate = Enum.TextTruncate.None

		local claimBtn = UIComponents.CreateGlossyButton({
			Parent = dayCard,
			Name = "ClaimDay" .. tostring(day),
			Text = "CLAIM",
			Size = UDim2.new(1, -12, 0, 28),
			Position = UDim2.new(0.5, 0, 1, -6),
			AnchorPoint = Vector2.new(0.5, 1),
			Preset = "Green",
			TextSize = 13,
			ZIndex = 57,
			OnActivated = function()
				invokeRetentionAction({ Action = "ClaimDailyLogin" }, "Daily login reward claimed!")
			end,
		})
		dailyLoginButtons[day] = claimBtn
	end

	-- Section 2: 6 Online Rewards
	local onlineHeader = createText(
		scroll,
		"ONLINE PLAYTIME GIFTS (6 MILESTONES)",
		UDim2.new(1, -8, 0, 24),
		UDim2.fromOffset(0, 0),
		UITheme.Fonts.Primary,
		20,
		UITheme.Colors.ActiveCyanUnderline,
		Enum.TextXAlignment.Left,
		2.0
	)
	onlineHeader.LayoutOrder = 3

	local onlineGridContainer = Instance.new("Frame")
	onlineGridContainer.Name = "OnlineGridContainer"
	onlineGridContainer.Size = UDim2.new(1, -8, 0, 0)
	onlineGridContainer.AutomaticSize = Enum.AutomaticSize.Y
	onlineGridContainer.LayoutOrder = 4
	onlineGridContainer.BackgroundTransparency = 1
	onlineGridContainer.ZIndex = 54
	onlineGridContainer.Parent = scroll

	local onlineGridLayout = Instance.new("UIGridLayout")
	onlineGridLayout.CellSize = UDim2.fromOffset(234, 88)
	onlineGridLayout.CellPadding = UDim2.fromOffset(10, 10)
	onlineGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	onlineGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	onlineGridLayout.Parent = onlineGridContainer

	for i, milestone in ipairs(GameConfig.Retention.OnlineMilestones) do
		local mCard = Instance.new("Frame")
		mCard.Name = "Milestone" .. tostring(i)
		mCard.LayoutOrder = i
		mCard.BackgroundColor3 = UITheme.Colors.CardSurface
		mCard.BorderSizePixel = 0
		mCard.ZIndex = 55
		mCard.Parent = onlineGridContainer

		local mc = Instance.new("UICorner")
		mc.CornerRadius = UITheme.Corners.RowCard
		mc.Parent = mCard

		local ms = Instance.new("UIStroke")
		ms.Color = UITheme.Colors.RecessedBorder
		ms.Thickness = 1.6
		ms.Parent = mCard

		createIconBox(mCard, "GoldenEgg", 44, UDim2.new(0, 8, 0.5, 0), UITheme.WindowGlows.Station)

		createText(
			mCard,
			string.format("Play %s", formatDurationLabel(milestone.Seconds)),
			UDim2.fromOffset(92, 20),
			UDim2.fromOffset(58, 8),
			UITheme.Fonts.Primary,
			15,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Left,
			1.8
		)

		local cdLbl = createText(
			mCard,
			formatCountdown(milestone.Seconds),
			UDim2.fromOffset(88, 20),
			UDim2.new(1, -94, 0, 8),
			UITheme.Fonts.Primary,
			14,
			UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Right,
			1.6
		)
		onlineCountdownLabels[i] = cdLbl

		local rwLbl = createText(
			mCard,
			buildRewardSummary(milestone),
			UDim2.new(1, -66, 0, 20),
			UDim2.fromOffset(58, 28),
			UITheme.Fonts.Secondary,
			11,
			UITheme.Colors.TextGold,
			Enum.TextXAlignment.Left,
			0
		)
		rwLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local mBtn = UIComponents.CreateGlossyButton({
			Parent = mCard,
			Name = "ClaimOnline" .. tostring(i),
			Text = formatCountdown(milestone.Seconds),
			Size = UDim2.new(1, -66, 0, 28),
			Position = UDim2.fromOffset(58, 52),
			Preset = "Green",
			TextSize = 13,
			ZIndex = 57,
			OnActivated = function()
				invokeRetentionAction({ Action = "ClaimOnlineReward", MilestoneIndex = i }, "Online reward claimed!")
			end,
		})
		onlineClaimButtons[i] = mBtn
	end

	refreshDailyTimersAndButtons(UIComponents.GetProfile())
end

local function buildUpdateLogTab(page: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "UpdateLogScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Achievements
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = page

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = scroll

	for idx, entry in ipairs(GameConfig.Retention.UpdateLog) do
		local highlights = entry.Highlights or {}
		local cardHeight = 64 + (#highlights * 28)
		local card = createCardFrame(scroll, "Update_" .. tostring(idx), cardHeight, idx, UITheme.WindowGlows.Station)

		local verBadge = Instance.new("Frame")
		verBadge.Size = UDim2.fromOffset(148, 30)
		verBadge.Position = UDim2.fromOffset(14, 12)
		verBadge.BackgroundColor3 = UITheme.Colors.RecessedPanel
		verBadge.BorderSizePixel = 0
		verBadge.ZIndex = 56
		verBadge.Parent = card

		local vc = Instance.new("UICorner")
		vc.CornerRadius = UITheme.Corners.Pill
		vc.Parent = verBadge

		local vs = Instance.new("UIStroke")
		vs.Color = UITheme.WindowGlows.Station
		vs.Thickness = 1.8
		vs.Parent = verBadge

		createText(
			verBadge,
			entry.Version,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			UITheme.Fonts.Primary,
			16,
			UITheme.Colors.ActiveCyanUnderline,
			Enum.TextXAlignment.Center,
			1.8
		)

		createText(
			card,
			"Released: " .. tostring(entry.Date),
			UDim2.fromOffset(220, 24),
			UDim2.fromOffset(174, 15),
			UITheme.Fonts.Secondary,
			13,
			UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Left,
			0
		)

		for hIdx, line in ipairs(highlights) do
			local yPos = 50 + (hIdx - 1) * 28
			local bullet = Instance.new("Frame")
			bullet.Size = UDim2.fromOffset(8, 8)
			bullet.Position = UDim2.fromOffset(20, yPos + 7)
			bullet.BackgroundColor3 = UITheme.Colors.TextGold
			bullet.BorderSizePixel = 0
			bullet.ZIndex = 56
			bullet.Parent = card

			local bc = Instance.new("UICorner")
			bc.CornerRadius = UITheme.Corners.Pill
			bc.Parent = bullet

			local lineLbl = createText(
				card,
				line,
				UDim2.new(1, -50, 0, 24),
				UDim2.fromOffset(38, yPos),
				UITheme.Fonts.Secondary,
				13,
				UITheme.Colors.TextWhite,
				Enum.TextXAlignment.Left,
				0
			)
			lineLbl.TextWrapped = true
		end
	end
end

-- ============================================================================
-- DAILY TAB SWITCHING & PROFILE SYNC
-- ============================================================================
local function switchDailyTab(tabKey: DailyTabKey)
	activeDailyTab = tabKey
	for key, page in pairs(dailyTabPages) do
		page.Visible = (key == tabKey)
	end
	for key, btn in pairs(dailyTabButtons) do
		if key == tabKey then
			btn.SetPreset("Gold")
		else
			btn.SetPreset("DarkTab")
		end
	end
	if dailyShell then
		dailyShell.SetTitle(if tabKey == "UpdateLog" then "UPDATE LOG" else "DAILY & GIFTS")
	end
	if tabKey == "Daily" then
		refreshDailyTimersAndButtons(UIComponents.GetProfile())
	end
end

local function onProfileUpdated(profile: Types.PlayerProfileData)
	if profile.Settings then
		localSettings = copySettings(profile.Settings)
		refreshSettingsVisuals()
	end
	if profile.DailyTracking then
		lastOnlineSecondsBase = profile.DailyTracking.OnlineSecondsToday or 0
		lastOnlineSyncClock = os.clock()
	end
	rebuildTeleportTab(profile)
	refreshDailyTimersAndButtons(profile)
end

-- ============================================================================
-- LIFECYCLE EXPORTS
-- ============================================================================
function SettingsAndTeleportUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	UIComponents.EnsureProfileSyncStarted()

	-- 1. Independent Settings Modal
	local sShell = UIComponents.CreateModalShell({
		ModalId = "Settings",
		Title = "SETTINGS",
		GlowTheme = "Settings",
		HeaderStyle = "SilverBadge",
		Size = UDim2.fromOffset(780, 490),
		OnOpened = function()
			refreshSettingsVisuals()
		end,
	})
	settingsShell = sShell

	local settingsPanel = UIComponents.CreateRecessedPanel(
		sShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	settingsPanel.ZIndex = 53
	buildSettingsContent(settingsPanel)

	-- 2. Independent Teleport Modal
	local tShell = UIComponents.CreateModalShell({
		ModalId = "Teleport",
		Title = "WORLD TELEPORT",
		GlowTheme = "Station",
		HeaderStyle = "CyanStation",
		Size = UDim2.fromOffset(800, 500),
		OnOpened = function()
			rebuildTeleportTab(UIComponents.GetProfile())
		end,
	})
	teleportShell = tShell

	local teleportPanel = UIComponents.CreateRecessedPanel(
		tShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	teleportPanel.ZIndex = 53
	buildTeleportContent(teleportPanel)

	-- 3. Independent Daily & Gifts Modal (Update Log separated into its own modal)
	local dShell = UIComponents.CreateModalShell({
		ModalId = "Daily",
		Title = "DAILY & GIFTS",
		GlowTheme = "Achievements",
		HeaderStyle = "TrapezoidGold",
		Size = UDim2.fromOffset(820, 510),
		OnOpened = function(_context: any?)
			refreshDailyTimersAndButtons(UIComponents.GetProfile())
		end,
	})
	dailyShell = dShell

	local dailyPanel = UIComponents.CreateRecessedPanel(
		dShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	dailyPanel.ZIndex = 53
	buildDailyTab(dailyPanel)

	-- 4. Independent Update Log Modal
	local uShell = UIComponents.CreateModalShell({
		ModalId = "UpdateLog",
		Title = "UPDATE LOG",
		GlowTheme = "Station",
		HeaderStyle = "CyanStation",
		Size = UDim2.fromOffset(780, 490),
	})

	local updateLogPanel = UIComponents.CreateRecessedPanel(
		uShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	updateLogPanel.ZIndex = 53
	buildUpdateLogTab(updateLogPanel)

	UIComponents.OnProfileChanged(onProfileUpdated)
end

function SettingsAndTeleportUI.Start()
	if started then
		return
	end
	started = true

	-- Real-time 1s countdown loop for Online Playtime Gifts while Daily modal is open
	task.spawn(function()
		while true do
			task.wait(1)
			if dailyShell and dailyShell.IsOpen() then
				refreshDailyTimersAndButtons(UIComponents.GetProfile())
			end
		end
	end)
end

function SettingsAndTeleportUI.OpenTab(tabName: string)
	if tabName == "Teleport" then
		UIComponents.OpenModal("Teleport")
	elseif tabName == "Daily" or tabName == "DailyGifts" then
		UIComponents.OpenModal("Daily")
	elseif tabName == "UpdateLog" or tabName == "Updates" then
		UIComponents.OpenModal("UpdateLog")
	else
		UIComponents.OpenModal("Settings")
	end
end

return SettingsAndTeleportUI
