--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local UITheme = require(script.Parent.UITheme)
local GlassPrimitives = require(script.Parent.InventoryHub.GlassPrimitives)
local UIComponents = require(script.Parent.UIComponents)

type SettingsTab = "General" | "Controls"

-- Restyled handles (docs/UI_STYLE_BIBLE.md §2.3 tabs, §4.6 toggles).
type ToggleHandle = {
	Row: Frame,
	SetState: (value: boolean, instant: boolean?) -> (),
}

type TabHandle = {
	SetActive: (active: boolean, instant: boolean?) -> (),
}

local SettingsAndTeleportUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local initialized = false
local started = false

local lastSettingsKey: string = ""
local activeTab: SettingsTab = "General"

local localSettings: Types.PlayerSettings = {
	BGMVolume = 0.75,
	SFXVolume = 0.75,
	HideOtherUnits = false,
	HideOtherVFX = false,
	HideAuras = false,
	ShowDamageNumbers = true,
}
local localVfxQuality: Types.VFXQuality = "High"
local autoSprintEnabled = false

local toggles: { [string]: ToggleHandle } = {}
local tabHandles: { [SettingsTab]: TabHandle } = {}
local generalPage: Frame? = nil
local controlsPage: Frame? = nil
local bgmSliderUpdate: ((number) -> ())? = nil
local sfxSliderUpdate: ((number) -> ())? = nil
local vfxPillUpdate: ((string) -> ())? = nil

local function copySettingsWithQuality(src: Types.PlayerSettings): Types.PlayerSettings
	return {
		BGMVolume = src.BGMVolume,
		SFXVolume = src.SFXVolume,
		HideOtherUnits = src.HideOtherUnits,
		HideOtherVFX = src.HideOtherVFX,
		HideAuras = src.HideAuras,
		ShowDamageNumbers = src.ShowDamageNumbers,
		VFXQuality = localVfxQuality,
	}
end

-- ===========================================================================
-- Star Rail restyle helpers (docs/UI_STYLE_BIBLE.md). Every color comes from
-- UITheme.Palette; no literal colors, no text strokes, no accent pips.
-- ===========================================================================

-- Cold blue-black glass + 1px neutral hairline. GlassPrimitives is probed for
-- the shared plate recipe first (Bible §4.9) so a later 9-slice swap lands
-- automatically; the token recipe below is the always-available fallback.
local function applyGlassSurface(frame: Frame, radius: UDim, useInset: boolean?)
	local surfaces = UITheme.Palette.Surfaces
	local prim = (GlassPrimitives :: any)
	local shared = prim.ApplyGlassSurface or prim.ApplyGlassPlate
	local sharedOk = false
	if type(shared) == "function" then
		sharedOk = pcall(shared, frame)
	end
	if not sharedOk then
		local spec = if useInset then UITheme.Gradients.Inset else UITheme.Gradients.Glass
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.BackgroundTransparency = if useInset then 0.22 else 0.28
		local gradient = Instance.new("UIGradient")
		gradient.Color = spec.Color
		gradient.Rotation = spec.Rotation
		gradient.Parent = frame
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UITheme.StrokePresets.Hairline.Color
	stroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
	stroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
	stroke.Parent = frame
end

-- Settings toggle row: cold blue-black switch track when OFF, champagne gold
-- (Palette.Accents.Gold.Base) when ON, knob slides via TweenService Quint Out.
local function createToggleRow(
	parent: Instance,
	titleText: string,
	descText: string,
	initialValue: boolean,
	layoutOrder: number,
	onChanged: (value: boolean) -> ()
): ToggleHandle
	local Palette = UITheme.Palette
	local Motion = UITheme.Effects.Motion

	local row = Instance.new("Frame")
	row.Name = "ToggleRow_" .. titleText
	row.Size = UDim2.new(1, 0, 0, 48)
	row.BorderSizePixel = 0
	row.ClipsDescendants = true
	row.ZIndex = 47
	row.Parent = parent
	applyGlassSurface(row, UITheme.Radii.Row, true)
	row.LayoutOrder = layoutOrder

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(14, 7)
	lbl.Size = UDim2.new(1, -120, 0, 18)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Typography.Scale.Caption.Font
	lbl.TextSize = 14
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextStrokeTransparency = 1
	lbl.TextColor3 = Palette.Text.Primary
	lbl.Text = titleText
	lbl.ZIndex = 49
	lbl.Parent = row

	local sub = Instance.new("TextLabel")
	sub.Position = UDim2.fromOffset(14, 26)
	sub.Size = UDim2.new(1, -120, 0, 16)
	sub.BackgroundTransparency = 1
	sub.Font = UITheme.Typography.Scale.Micro.Font
	sub.TextSize = 11
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextStrokeTransparency = 1
	sub.TextColor3 = Palette.Text.Muted
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	sub.Text = descText
	sub.ZIndex = 49
	sub.Parent = row

	local track = Instance.new("TextButton")
	track.Name = "Switch"
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.new(1, -12, 0.5, 0)
	track.Size = UDim2.fromOffset(44, 24)
	track.BackgroundColor3 = Palette.Surfaces.InsetDeep
	track.BorderSizePixel = 0
	track.AutoButtonColor = false
	track.Text = ""
	track.ZIndex = 49
	track.Parent = row
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track
	local trackStroke = Instance.new("UIStroke")
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.Color = Palette.Surfaces.Edge
	trackStroke.Thickness = 1
	trackStroke.Transparency = 0.35
	trackStroke.Parent = track

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(18, 18)
	knob.BackgroundColor3 = Palette.Text.Secondary
	knob.BorderSizePixel = 0
	knob.ZIndex = 50
	knob.Parent = track
	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = knob

	local value = initialValue
	local switchInfo = TweenInfo.new(Motion.Select, Motion.EasingStyle, Motion.EasingDirection)

	local function applyState(state: boolean, instant: boolean)
		value = state
		local knobPos = if state then UDim2.new(0, 32, 0.5, 0) else UDim2.new(0, 12, 0.5, 0)
		local trackColor = if state then Palette.Accents.Gold.Base else Palette.Surfaces.InsetDeep
		local knobColor = if state then Palette.Text.OnAccent else Palette.Text.Secondary
		local edgeColor = if state then Palette.Accents.Gold.Dark else Palette.Surfaces.Edge
		if instant then
			knob.Position = knobPos
			track.BackgroundColor3 = trackColor
			knob.BackgroundColor3 = knobColor
			trackStroke.Color = edgeColor
		else
			TweenService:Create(knob, switchInfo, { Position = knobPos }):Play()
			TweenService:Create(track, switchInfo, { BackgroundColor3 = trackColor }):Play()
			TweenService:Create(knob, switchInfo, { BackgroundColor3 = knobColor }):Play()
			TweenService:Create(trackStroke, switchInfo, { Color = edgeColor }):Play()
		end
	end

	applyState(initialValue, true)

	track.Activated:Connect(function()
		local nextValue = not value
		applyState(nextValue, false)
		onChanged(nextValue)
	end)

	return {
		Row = row,
		SetState = function(state: boolean, instant: boolean?)
			applyState(state, instant == true)
		end,
	}
end

local function applyLocally()
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.ApplySettings then
		pcall(controllersRef.WorldAndVFXController.ApplySettings, copySettingsWithQuality(localSettings))
	end
end

local function persistSettings()
	applyLocally()
	local payloadSettings: Types.PlayerSettings = copySettingsWithQuality(localSettings)
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RetentionAction):InvokeServer({
				Action = "UpdateSettings",
				Settings = payloadSettings,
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
	if toggles.HideOtherUnits then toggles.HideOtherUnits.SetState(localSettings.HideOtherUnits) end
	if toggles.HideOtherVFX then toggles.HideOtherVFX.SetState(localSettings.HideOtherVFX) end
	if toggles.HideAuras then toggles.HideAuras.SetState(localSettings.HideAuras) end
	if toggles.ShowDamageNumbers then toggles.ShowDamageNumbers.SetState(localSettings.ShowDamageNumbers) end
	if toggles.AutoSprint then toggles.AutoSprint.SetState(autoSprintEnabled) end
	if bgmSliderUpdate then bgmSliderUpdate(localSettings.BGMVolume) end
	if sfxSliderUpdate then sfxSliderUpdate(localSettings.SFXVolume) end
	if vfxPillUpdate then vfxPillUpdate(localVfxQuality) end
end

local function setTab(tab: SettingsTab)
	activeTab = tab
	for key, handle in pairs(tabHandles) do
		handle.SetActive(key == tab)
	end
	if generalPage then generalPage.Visible = (tab == "General") end
	if controlsPage then controlsPage.Visible = (tab == "Controls") end
end

-- Volume slider row: thin refined track with a champagne gold fill (Bible
-- §3.1 ProgressGold) — no neon green/purple. Drag + commit logic unchanged.
local function createVolumeSliderRow(
	parent: Instance,
	titleText: string,
	initialValue: number,
	layoutOrder: number,
	onCommit: (number) -> ()
): (number) -> ()
	local Palette = UITheme.Palette
	local gold = Palette.Accents.Gold

	local row = Instance.new("Frame")
	row.Name = "SliderRow_" .. titleText
	row.Size = UDim2.new(1, 0, 0, 74)
	row.BorderSizePixel = 0
	row.ClipsDescendants = true
	row.ZIndex = 47
	row.Parent = parent
	applyGlassSurface(row, UITheme.Radii.Row, true)
	row.LayoutOrder = layoutOrder

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(14, 10)
	lbl.Size = UDim2.new(1, -90, 0, 20)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Typography.Scale.Caption.Font
	lbl.TextSize = 14
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextStrokeTransparency = 1
	lbl.TextColor3 = Palette.Text.Primary
	lbl.Text = titleText
	lbl.ZIndex = 49
	lbl.Parent = row

	local pctLbl = Instance.new("TextLabel")
	pctLbl.AnchorPoint = Vector2.new(1, 0)
	pctLbl.Position = UDim2.new(1, -14, 0, 10)
	pctLbl.Size = UDim2.fromOffset(64, 20)
	pctLbl.BackgroundTransparency = 1
	pctLbl.Font = UITheme.Typography.Scale.Caption.Font
	pctLbl.TextSize = 14
	pctLbl.TextXAlignment = Enum.TextXAlignment.Right
	pctLbl.TextStrokeTransparency = 1
	pctLbl.TextColor3 = gold.Base
	pctLbl.ZIndex = 49
	pctLbl.Parent = row

	local track = Instance.new("TextButton")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(14, 47)
	track.Size = UDim2.new(1, -28, 0, UITheme.Metrics.ProgressThin)
	track.BackgroundColor3 = Palette.Surfaces.InsetDeep
	track.BorderSizePixel = 0
	track.AutoButtonColor = false
	track.Text = ""
	track.ZIndex = 49
	track.Parent = row
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track
	local trackStroke = Instance.new("UIStroke")
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.Color = Palette.Surfaces.Divider
	trackStroke.Thickness = 1
	trackStroke.Transparency = 0.35
	trackStroke.Parent = track

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(math.clamp(initialValue, 0, 1), 1)
	fill.BackgroundColor3 = gold.Base
	fill.BorderSizePixel = 0
	fill.ZIndex = 50
	fill.Parent = track
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Color = UITheme.Gradients.ProgressGold.Color
	fillGradient.Rotation = UITheme.Gradients.ProgressGold.Rotation
	fillGradient.Parent = fill

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(math.clamp(initialValue, 0, 1), 0.5)
	knob.Size = UDim2.fromOffset(16, 16)
	knob.BackgroundColor3 = Palette.Text.Bright
	knob.BorderSizePixel = 0
	knob.ZIndex = 51
	knob.Parent = track
	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = knob
	local knobStroke = Instance.new("UIStroke")
	knobStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	knobStroke.Color = gold.Base
	knobStroke.Thickness = 1.5
	knobStroke.Transparency = 0.1
	knobStroke.Parent = knob

	local currentVal = math.clamp(initialValue, 0, 1)
	local dragging = false

	local function renderValue(val: number)
		local clamped = math.clamp(val, 0, 1)
		currentVal = clamped
		fill.Size = UDim2.fromScale(clamped, 1)
		knob.Position = UDim2.fromScale(clamped, 0.5)
		pctLbl.Text = if clamped <= 0.01 then "MUTED" else string.format("%d%%", math.round(clamped * 100))
		pctLbl.TextColor3 = if clamped <= 0.01 then Palette.Text.Muted else gold.Base
	end

	local function ratioFromX(mouseX: number): number
		local absPos = track.AbsolutePosition.X
		local absWidth = math.max(1, track.AbsoluteSize.X)
		return math.clamp((mouseX - absPos) / absWidth, 0, 1)
	end

	track.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			renderValue(ratioFromX(input.Position.X))
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			renderValue(ratioFromX(input.Position.X))
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragging and input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			onCommit(math.round(currentVal * 20) / 20)
		end
	end)

	renderValue(initialValue)
	return renderValue
end

-- Flat Star Rail tab rail: transparent idle tabs, champagne gold active text
-- and a 2px underline sliding between tabs via TweenService (Quint Out).
local function createTabBar(parent: Instance): { [SettingsTab]: TabHandle }
	local Palette = UITheme.Palette
	local Motion = UITheme.Effects.Motion
	local TAB_GAP = 24

	local bar = Instance.new("Frame")
	bar.Name = "StarRailTabBar"
	bar.Size = UDim2.fromOffset(264, UITheme.Metrics.TabHeight)
	bar.BackgroundTransparency = 1
	bar.ZIndex = 2
	bar.Parent = parent

	local tabsRow = Instance.new("Frame")
	tabsRow.Name = "TabsRow"
	tabsRow.Size = UDim2.fromScale(1, 1)
	tabsRow.BackgroundTransparency = 1
	tabsRow.ZIndex = 2
	tabsRow.Parent = bar

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, TAB_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = tabsRow

	local underline = Instance.new("Frame")
	underline.Name = "ActiveUnderline"
	underline.AnchorPoint = Vector2.new(0, 1)
	underline.Position = UDim2.new(0, 0, 1, 0)
	underline.Size = UDim2.fromOffset(0, 2)
	underline.BackgroundColor3 = Palette.Accents.Gold.Base
	underline.BorderSizePixel = 0
	underline.ZIndex = 3
	underline.Parent = bar

	local tabInfo = {
		{ Key = "General" :: SettingsTab, Text = "GENERAL & AUDIO", Width = 148, Order = 1 },
		{ Key = "Controls" :: SettingsTab, Text = "CONTROLS", Width = 92, Order = 2 },
	}

	local handles: { [SettingsTab]: TabHandle } = {}
	local underlineTween: Tween? = nil
	local switchInfo = TweenInfo.new(Motion.TabSwitch, Motion.EasingStyle, Motion.EasingDirection)
	local hoverInfo = TweenInfo.new(Motion.Hover, Motion.EasingStyle, Motion.EasingDirection)

	local function underlineXFor(index: number): number
		local x = 0
		for _, info in ipairs(tabInfo) do
			if info.Order >= index then
				break
			end
			x += info.Width + TAB_GAP
		end
		return x
	end

	for _, info in ipairs(tabInfo) do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. info.Key
		btn.LayoutOrder = info.Order
		btn.Size = UDim2.fromOffset(info.Width, UITheme.Metrics.TabHeight)
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 2
		btn.Parent = tabsRow

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Typography.Scale.Caption.Font
		lbl.TextSize = 13
		lbl.TextStrokeTransparency = 1
		lbl.TextColor3 = Palette.Text.Muted
		lbl.Text = info.Text
		lbl.ZIndex = 2
		lbl.Parent = btn

		local isActive = false

		local function setActive(active: boolean, instant: boolean?)
			isActive = active
			local goal = if active then Palette.Accents.Gold.Base else Palette.Text.Muted
			if instant then
				lbl.TextColor3 = goal
			else
				TweenService:Create(lbl, switchInfo, { TextColor3 = goal }):Play()
			end
			if active then
				if underlineTween then
					underlineTween:Cancel()
					underlineTween = nil
				end
				local goalPos = UDim2.new(0, underlineXFor(info.Order), 1, 0)
				local goalSize = UDim2.fromOffset(info.Width, 2)
				if instant then
					underline.Position = goalPos
					underline.Size = goalSize
				else
					underlineTween = TweenService:Create(underline, switchInfo, {
						Position = goalPos,
						Size = goalSize,
					})
					underlineTween:Play()
				end
			end
		end

		btn.MouseEnter:Connect(function()
			if not isActive then
				TweenService:Create(lbl, hoverInfo, { TextColor3 = Palette.Text.Secondary }):Play()
			end
		end)
		btn.MouseLeave:Connect(function()
			if not isActive then
				TweenService:Create(lbl, hoverInfo, { TextColor3 = Palette.Text.Muted }):Play()
			end
		end)
		btn.Activated:Connect(function()
			setTab(info.Key)
		end)

		handles[info.Key] = { SetActive = setActive }
	end

	-- Snap the default tab before the first render (no animation from empty).
	handles.General.SetActive(true, true)

	return handles
end

function SettingsAndTeleportUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	local sShell = UIComponents.CreateModalShell({
		ModalId = "Settings",
		Title = "SETTINGS",
		GlowTheme = "Settings",
		TransitionMode = "ScalePop",
		Size = UDim2.fromOffset(880, 444),
		OnOpened = refreshSettingsVisuals,
	})

	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 10)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = sShell.TopBarSlot

	tabHandles = createTabBar(sShell.TopBarSlot)

	-- ==================== TAB 1: GENERAL & AUDIO ====================
	local gPage = Instance.new("Frame")
	gPage.Size = UDim2.fromScale(1, 1)
	gPage.BackgroundTransparency = 1
	gPage.ZIndex = 46
	gPage.Parent = sShell.ContentArea
	generalPage = gPage

	-- Flat glass group: accent pip and bevel bars removed — micro-caps header
	-- over a neutral divider on cold blue-black glass with a 1px hairline.
	local function createSettingsGroup(titleText: string, pos: UDim2, size: UDim2): Frame
		local card = Instance.new("Frame")
		card.Name = "SettingsGroup_" .. titleText
		card.Position = pos
		card.Size = size
		card.BorderSizePixel = 0
		card.ClipsDescendants = true
		card.ZIndex = 46
		card.Parent = gPage
		applyGlassSurface(card, UITheme.Radii.Panel)

		local hdr = Instance.new("TextLabel")
		hdr.Position = UDim2.fromOffset(16, 12)
		hdr.Size = UDim2.new(1, -32, 0, 18)
		hdr.BackgroundTransparency = 1
		hdr.Font = UITheme.Typography.Scale.Micro.Font
		hdr.TextSize = 12
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.TextStrokeTransparency = 1
		hdr.TextColor3 = UITheme.Palette.Text.Secondary
		hdr.Text = titleText
		hdr.ZIndex = 48
		hdr.Parent = card

		local rule = Instance.new("Frame")
		rule.Position = UDim2.fromOffset(16, 36)
		rule.Size = UDim2.new(1, -32, 0, 1)
		rule.BackgroundColor3 = UITheme.Palette.Surfaces.Divider
		rule.BackgroundTransparency = 0.35
		rule.BorderSizePixel = 0
		rule.ZIndex = 48
		rule.Parent = card

		local listHost = Instance.new("Frame")
		listHost.Name = "RowsHost"
		listHost.Position = UDim2.fromOffset(12, 46)
		listHost.Size = UDim2.new(1, -24, 1, -56)
		listHost.BackgroundTransparency = 1
		listHost.ZIndex = 47
		listHost.Parent = card

		local listLayout = Instance.new("UIListLayout")
		listLayout.FillDirection = Enum.FillDirection.Vertical
		listLayout.Padding = UDim.new(0, 8)
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Parent = listHost

		return listHost
	end

	local graphicsHost = createSettingsGroup(
		"GRAPHICS & PERFORMANCE",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.5, -7, 1, 0)
	)
	local audioHost = createSettingsGroup(
		"AUDIO & GAMEPLAY",
		UDim2.new(0.5, 7, 0, 0),
		UDim2.new(0.5, -7, 1, 0)
	)

	-- Toggle rows are fully styled by createToggleRow (cold glass + gold switch).
	toggles.HideOtherUnits = createToggleRow(
		graphicsHost,
		"Hide Other Units",
		"Hide players' squad rigs in lobby",
		localSettings.HideOtherUnits,
		1,
		function(val)
			localSettings.HideOtherUnits = val
			persistSettings()
		end
	)

	toggles.HideOtherVFX = createToggleRow(
		graphicsHost,
		"Hide Other VFX",
		"Reduce other players' spell clutter",
		localSettings.HideOtherVFX,
		2,
		function(val)
			localSettings.HideOtherVFX = val
			persistSettings()
		end
	)

	toggles.HideAuras = createToggleRow(
		graphicsHost,
		"Hide S-Rank Auras",
		"Disable glowing S-tier unit halos",
		localSettings.HideAuras,
		3,
		function(val)
			localSettings.HideAuras = val
			persistSettings()
		end
	)

	toggles.ShowDamageNumbers = createToggleRow(
		graphicsHost,
		"Show Damage Numbers",
		"Display floating combat hit numbers",
		localSettings.ShowDamageNumbers,
		4,
		function(val)
			localSettings.ShowDamageNumbers = val
			persistSettings()
		end
	)

	-- VFX Particle Quality segmented control: champagne gold active pill with
	-- OnAccent text, cold glass idle pills with Secondary text (task spec).
	do
		local qRow = Instance.new("Frame")
		qRow.Name = "VfxQualityRow"
		qRow.Size = UDim2.new(1, 0, 0, 56)
		qRow.BorderSizePixel = 0
		qRow.ClipsDescendants = true
		qRow.ZIndex = 47
		qRow.Parent = graphicsHost
		applyGlassSurface(qRow, UITheme.Radii.Row, true)
		qRow.LayoutOrder = 5

		local qLbl = Instance.new("TextLabel")
		qLbl.Position = UDim2.fromOffset(14, 8)
		qLbl.Size = UDim2.fromOffset(160, 20)
		qLbl.BackgroundTransparency = 1
		qLbl.Font = UITheme.Typography.Scale.Caption.Font
		qLbl.TextSize = 14
		qLbl.TextXAlignment = Enum.TextXAlignment.Left
		qLbl.TextStrokeTransparency = 1
		qLbl.TextColor3 = UITheme.Palette.Text.Primary
		qLbl.Text = "VFX Quality"
		qLbl.ZIndex = 49
		qLbl.Parent = qRow

		local qSub = Instance.new("TextLabel")
		qSub.Position = UDim2.fromOffset(14, 29)
		qSub.Size = UDim2.fromOffset(160, 16)
		qSub.BackgroundTransparency = 1
		qSub.Font = UITheme.Typography.Scale.Micro.Font
		qSub.TextSize = 11
		qSub.TextXAlignment = Enum.TextXAlignment.Left
		qSub.TextStrokeTransparency = 1
		qSub.TextColor3 = UITheme.Palette.Text.Muted
		qSub.Text = "Particle density scale"
		qSub.ZIndex = 49
		qSub.Parent = qRow

		local segWrap = Instance.new("Frame")
		segWrap.Name = "VfxSegments"
		segWrap.AnchorPoint = Vector2.new(1, 0.5)
		segWrap.Position = UDim2.new(1, -12, 0.5, 0)
		segWrap.Size = UDim2.fromOffset(198, 32)
		segWrap.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
		segWrap.BorderSizePixel = 0
		segWrap.ZIndex = 49
		segWrap.Parent = qRow
		local segCorner = Instance.new("UICorner")
		segCorner.CornerRadius = UDim.new(0, 8)
		segCorner.Parent = segWrap
		local segStroke = Instance.new("UIStroke")
		segStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		segStroke.Color = UITheme.Palette.Surfaces.Divider
		segStroke.Thickness = 1
		segStroke.Transparency = 0.35
		segStroke.Parent = segWrap

		local tiers: { Types.VFXQuality } = { "Low", "Medium", "High" }
		local pillButtons: { [string]: { Btn: TextButton, Lbl: TextLabel } } = {}
		local segInfo = TweenInfo.new(
			UITheme.Effects.Motion.Select,
			UITheme.Effects.Motion.EasingStyle,
			UITheme.Effects.Motion.EasingDirection
		)

		local function updateVfxPills(selected: string)
			if selected == "Low" or selected == "Medium" or selected == "High" then
				localVfxQuality = selected
			else
				localVfxQuality = "High"
			end
			for tier, obj in pairs(pillButtons) do
				local active = (tier == localVfxQuality)
				local goalBg = if active then UITheme.Palette.Accents.Gold.Base else UITheme.Palette.Surfaces.InsetDeep
				local goalText = if active then UITheme.Palette.Text.OnAccent else UITheme.Palette.Text.Secondary
				TweenService:Create(obj.Btn, segInfo, {
					BackgroundColor3 = goalBg,
					BackgroundTransparency = if active then 0 else 0.35,
				}):Play()
				TweenService:Create(obj.Lbl, segInfo, { TextColor3 = goalText }):Play()
			end
		end
		vfxPillUpdate = updateVfxPills

		for idx, tier in ipairs(tiers) do
			local btn = Instance.new("TextButton")
			btn.Name = "Vfx_" .. tier
			btn.Position = UDim2.new((idx - 1) / 3, 2, 0, 2)
			btn.Size = UDim2.new(1 / 3, -4, 1, -4)
			btn.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
			btn.BackgroundTransparency = 0.35
			btn.BorderSizePixel = 0
			btn.AutoButtonColor = false
			btn.Text = ""
			btn.ZIndex = 50
			btn.Parent = segWrap
			local btnCorner = Instance.new("UICorner")
			btnCorner.CornerRadius = UDim.new(0, 6)
			btnCorner.Parent = btn

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.fromScale(1, 1)
			tLbl.BackgroundTransparency = 1
			tLbl.Font = UITheme.Typography.Scale.Micro.Font
			tLbl.TextSize = 11
			tLbl.TextStrokeTransparency = 1
			tLbl.TextColor3 = UITheme.Palette.Text.Secondary
			tLbl.Text = if tier == "Medium" then "MED" else string.upper(tier)
			tLbl.ZIndex = 51
			tLbl.Parent = btn

			pillButtons[tier] = { Btn = btn, Lbl = tLbl }
			btn.Activated:Connect(function()
				updateVfxPills(tier)
				persistSettings()
				UIComponents.ShowToast("VFX Quality set to " .. tier, "Info")
			end)
		end
		updateVfxPills(localVfxQuality)
	end

	-- Right Column: Audio Sliders + Auto-Sprint + Reset Defaults
	bgmSliderUpdate = createVolumeSliderRow(audioHost, "Music (BGM) Volume", localSettings.BGMVolume, 1, function(val)
		localSettings.BGMVolume = val
		persistSettings()
	end)

	sfxSliderUpdate = createVolumeSliderRow(audioHost, "Sound Effects (SFX) Volume", localSettings.SFXVolume, 2, function(val)
		localSettings.SFXVolume = val
		persistSettings()
	end)

	toggles.AutoSprint = createToggleRow(
		audioHost,
		"Auto-Sprint",
		"Always sprint while moving in lobby",
		autoSprintEnabled,
		3,
		function(val)
			autoSprintEnabled = val
			if localPlayer then
				localPlayer:SetAttribute("AutoSprintEnabled", val)
			end
			UIComponents.ShowToast(if val then "Auto-Sprint enabled." else "Auto-Sprint disabled.", "Info")
		end
	)

	-- Reset Defaults Row: clean cold glass with muted red text — no glossy gold
	-- fill and no text stroke (task spec).
	do
		local utilRow = Instance.new("Frame")
		utilRow.Name = "ResetRow"
		utilRow.Size = UDim2.new(1, 0, 0, 56)
		utilRow.BorderSizePixel = 0
		utilRow.ClipsDescendants = true
		utilRow.ZIndex = 47
		utilRow.Parent = audioHost
		applyGlassSurface(utilRow, UITheme.Radii.Row, true)
		utilRow.LayoutOrder = 4

		local uTitle = Instance.new("TextLabel")
		uTitle.Position = UDim2.fromOffset(14, 8)
		uTitle.Size = UDim2.fromOffset(180, 18)
		uTitle.BackgroundTransparency = 1
		uTitle.Font = UITheme.Typography.Scale.Caption.Font
		uTitle.TextSize = 13
		uTitle.TextXAlignment = Enum.TextXAlignment.Left
		uTitle.TextStrokeTransparency = 1
		uTitle.TextColor3 = UITheme.Palette.Text.Primary
		uTitle.Text = "Restore Defaults"
		uTitle.ZIndex = 49
		uTitle.Parent = utilRow

		local uSub = Instance.new("TextLabel")
		uSub.Position = UDim2.fromOffset(14, 28)
		uSub.Size = UDim2.fromOffset(200, 16)
		uSub.BackgroundTransparency = 1
		uSub.Font = UITheme.Typography.Scale.Micro.Font
		uSub.TextSize = 11
		uSub.TextXAlignment = Enum.TextXAlignment.Left
		uSub.TextStrokeTransparency = 1
		uSub.TextColor3 = UITheme.Palette.Text.Muted
		uSub.Text = "Reset audio to 75% & VFX High"
		uSub.ZIndex = 49
		uSub.Parent = utilRow

		local resetBtn = Instance.new("TextButton")
		resetBtn.Name = "ResetAllButton"
		resetBtn.AnchorPoint = Vector2.new(1, 0.5)
		resetBtn.Position = UDim2.new(1, -12, 0.5, 0)
		resetBtn.Size = UDim2.fromOffset(128, 34)
		resetBtn.BackgroundColor3 = UITheme.Palette.Surfaces.Card
		resetBtn.BackgroundTransparency = 0.2
		resetBtn.BorderSizePixel = 0
		resetBtn.AutoButtonColor = false
		resetBtn.Text = ""
		resetBtn.ZIndex = 49
		resetBtn.Parent = utilRow
		local resetCorner = Instance.new("UICorner")
		resetCorner.CornerRadius = UITheme.Radii.Row
		resetCorner.Parent = resetBtn
		local resetStroke = Instance.new("UIStroke")
		resetStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		resetStroke.Color = UITheme.Palette.Surfaces.Divider
		resetStroke.Thickness = 1
		resetStroke.Transparency = 0.35
		resetStroke.Parent = resetBtn

		local resetLbl = Instance.new("TextLabel")
		resetLbl.Size = UDim2.fromScale(1, 1)
		resetLbl.BackgroundTransparency = 1
		resetLbl.Font = UITheme.Typography.Scale.Micro.Font
		resetLbl.TextSize = 12
		resetLbl.TextStrokeTransparency = 1
		resetLbl.TextColor3 = UITheme.Palette.Accents.Red.Light
		resetLbl.Text = "RESET ALL"
		resetLbl.ZIndex = 50
		resetLbl.Parent = resetBtn

		local hoverInfo = TweenInfo.new(
			UITheme.Effects.Motion.Hover,
			UITheme.Effects.Motion.EasingStyle,
			UITheme.Effects.Motion.EasingDirection
		)
		resetBtn.MouseEnter:Connect(function()
			TweenService:Create(resetBtn, hoverInfo, { BackgroundColor3 = UITheme.Palette.Surfaces.CardHover }):Play()
		end)
		resetBtn.MouseLeave:Connect(function()
			TweenService:Create(resetBtn, hoverInfo, { BackgroundColor3 = UITheme.Palette.Surfaces.Card }):Play()
		end)

		resetBtn.Activated:Connect(function()
			localSettings.BGMVolume = 0.75
			localSettings.SFXVolume = 0.75
			localSettings.HideOtherUnits = false
			localSettings.HideOtherVFX = false
			localSettings.HideAuras = false
			localSettings.ShowDamageNumbers = true
			localVfxQuality = "High"
			autoSprintEnabled = false
			if localPlayer then
				localPlayer:SetAttribute("AutoSprintEnabled", false)
			end
			refreshSettingsVisuals()
			persistSettings()
			UIComponents.ShowToast("Settings restored to defaults.", "Success")
		end)
	end

	-- ==================== TAB 2: CONTROLS & KEYCAPS ====================
	local cPage = Instance.new("Frame")
	cPage.Size = UDim2.fromScale(1, 1)
	cPage.BackgroundTransparency = 1
	cPage.Visible = false
	cPage.ZIndex = 46
	cPage.Parent = sShell.ContentArea
	controlsPage = cPage

	-- Per-card rainbow accents removed: every keybind card shares the cold
	-- blue-black glass recipe with one neutral 1px hairline (task spec).
	local keybinds = {
		{ Key = "G", Action = "Open Play Hub", Desc = "Story Tower, Raids, Daily & Dispatch" },
		{ Key = "F", Action = "Open Store", Desc = "Gamepasses, Boosts & Promo Codes" },
		{ Key = "B", Action = "Open Inventory", Desc = "Manage Units, Gear, Index & Achievements" },
		{ Key = "T", Action = "Open Teleport", Desc = "Fast travel across all lobby islands" },
		{ Key = "P", Action = "Open Profile", Desc = "Commander Card, Career Stats & Squad" },
		{ Key = "Q", Action = "Toggle Sprint", Desc = "Switch fast run speed in lobby hubs" },
		{ Key = "E", Action = "Interact Station", Desc = "Summon, Soul Tower, Forge, Craft & Evolve" },
		{ Key = "ESC", Action = "Close Modal", Desc = "Close active menu or return to lobby" },
	}

	local kGrid = Instance.new("Frame")
	kGrid.Name = "KeybindGrid"
	kGrid.Position = UDim2.fromOffset(0, 4)
	kGrid.Size = UDim2.new(1, 0, 0, 294)
	kGrid.BackgroundTransparency = 1
	kGrid.ZIndex = 47
	kGrid.Parent = cPage

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.5, -5, 0, 66)
	gridLayout.CellPadding = UDim2.new(0, 10, 0, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = kGrid

	for idx, kb in ipairs(keybinds) do
		local kCard = Instance.new("Frame")
		kCard.Name = "Keybind_" .. kb.Key
		kCard.LayoutOrder = idx
		kCard.BorderSizePixel = 0
		kCard.ClipsDescendants = true
		kCard.ZIndex = 47
		kCard.Parent = kGrid
		applyGlassSurface(kCard, UITheme.Radii.Row)

		local keycap = Instance.new("Frame")
		keycap.Name = "Keycap"
		keycap.AnchorPoint = Vector2.new(0, 0.5)
		keycap.Position = UDim2.new(0, 12, 0.5, 0)
		keycap.Size = UDim2.fromOffset(48, 44)
		keycap.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		keycap.BorderSizePixel = 0
		keycap.ZIndex = 49
		keycap.Parent = kCard
		local keycapCorner = Instance.new("UICorner")
		keycapCorner.CornerRadius = UITheme.Radii.Slot
		keycapCorner.Parent = keycap
		-- Crisp keycap: subtle champagne gold hairline + bright glyph, no text stroke.
		local keycapStroke = Instance.new("UIStroke")
		keycapStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		keycapStroke.Color = UITheme.Palette.Accents.Gold.Base
		keycapStroke.Thickness = 1
		keycapStroke.Transparency = 0.45
		keycapStroke.Parent = keycap

		local keyTxt = Instance.new("TextLabel")
		keyTxt.Size = UDim2.fromScale(1, 1)
		keyTxt.BackgroundTransparency = 1
		keyTxt.Font = UITheme.Typography.Scale.H3.Font
		keyTxt.TextSize = if #kb.Key > 2 then 15 else 22
		keyTxt.TextStrokeTransparency = 1
		keyTxt.TextColor3 = UITheme.Palette.Text.Primary
		keyTxt.Text = kb.Key
		keyTxt.ZIndex = 50
		keyTxt.Parent = keycap

		local actLbl = Instance.new("TextLabel")
		actLbl.Position = UDim2.fromOffset(74, 12)
		actLbl.Size = UDim2.new(1, -86, 0, 20)
		actLbl.BackgroundTransparency = 1
		actLbl.Font = UITheme.Typography.Scale.Body.Font
		actLbl.TextSize = 15
		actLbl.TextXAlignment = Enum.TextXAlignment.Left
		actLbl.TextStrokeTransparency = 1
		actLbl.TextColor3 = UITheme.Palette.Text.Primary
		actLbl.Text = kb.Action
		actLbl.ZIndex = 49
		actLbl.Parent = kCard

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(74, 34)
		descLbl.Size = UDim2.new(1, -86, 0, 20)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = UITheme.Typography.Scale.Caption.Font
		descLbl.TextSize = 12
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextStrokeTransparency = 1
		descLbl.TextColor3 = UITheme.Palette.Text.Secondary
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.Text = kb.Desc
		descLbl.ZIndex = 49
		descLbl.Parent = kCard
	end

	-- Matching TIP bar: same cold glass + neutral hairline as the keybind cards.
	local tipBar = Instance.new("Frame")
	tipBar.Name = "ControlsTipBar"
	tipBar.Position = UDim2.fromOffset(0, 306)
	tipBar.Size = UDim2.new(1, 0, 0, 46)
	tipBar.BorderSizePixel = 0
	tipBar.ClipsDescendants = true
	tipBar.ZIndex = 47
	tipBar.Parent = cPage
	applyGlassSurface(tipBar, UITheme.Radii.Row)

	local tipTxt = Instance.new("TextLabel")
	tipTxt.Position = UDim2.fromOffset(16, 0)
	tipTxt.Size = UDim2.new(1, -32, 1, 0)
	tipTxt.BackgroundTransparency = 1
	tipTxt.Font = UITheme.Typography.Scale.Caption.Font
	tipTxt.TextSize = 13
	tipTxt.TextXAlignment = Enum.TextXAlignment.Left
	tipTxt.TextYAlignment = Enum.TextYAlignment.Center
	tipTxt.TextStrokeTransparency = 1
	tipTxt.TextColor3 = UITheme.Palette.Text.Secondary
	tipTxt.Text = "TIP: Press [T] anytime to fast-travel between Spawn Plaza, Summon Sanctuary, Forge Island, Upgrade Island, and Challenge Tower."
	tipTxt.ZIndex = 49
	tipTxt.Parent = tipBar

	setTab("General")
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
			local q: Types.VFXQuality = if s.VFXQuality == "Low" or s.VFXQuality == "Medium" or s.VFXQuality == "High" then s.VFXQuality else "High"
			local settingsKey = string.format(
				"%.2f|%.2f|%s|%s|%s|%s|%s",
				s.BGMVolume,
				s.SFXVolume,
				tostring(s.HideOtherUnits),
				tostring(s.HideOtherVFX),
				tostring(s.HideAuras),
				tostring(s.ShowDamageNumbers),
				q
			)
			if settingsKey ~= lastSettingsKey then
				lastSettingsKey = settingsKey
				localVfxQuality = q
				localSettings = {
					BGMVolume = s.BGMVolume,
					SFXVolume = s.SFXVolume,
					HideOtherUnits = s.HideOtherUnits,
					HideOtherVFX = s.HideOtherVFX,
					HideAuras = s.HideAuras,
					ShowDamageNumbers = s.ShowDamageNumbers,
					VFXQuality = q,
				}
				refreshSettingsVisuals()
				applyLocally()
			end
		end
	end)
end

return SettingsAndTeleportUI
