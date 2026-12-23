--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AnimeIcons = require(script.Parent.AnimeIcons)
local AnimeTheme = require(script.Parent.AnimeTheme)
local LivingUIMotion = require(script.Parent.LivingUIMotion)
local UITheme = require(script.Parent.UITheme)

export type GlossyButtonProps = {
	Parent: Instance?,
	Name: string?,
	Text: string,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	CornerRadius: UDim?,
	TextSize: number?,
	Preset: UITheme.ButtonPresetName?,
	IconKey: string?,
	OnActivated: (() -> ())?,
}

export type GlossyButtonHandle = {
	Button: TextButton,
	Label: TextLabel,
	Gradient: UIGradient,
	Scale: UIScale,
	SetText: (text: string) -> (),
	SetPreset: (preset: UITheme.ButtonPresetName) -> (),
	SetEnabled: (enabled: boolean) -> (),
}

export type HeaderBannerStyle =
	"SlantedRedLeft"
	| "FloatingGold3D"
	| "HexagonOrange"
	| "TrapezoidGold"
	| "SilverBadge"
	| "CyanStation"
	| "CrimsonGoldBanner"

export type ModalTransitionMode = "ScalePop" | "SlideUp" | "VerticalSlit" | "Instant"

export type ModalShellProps = {
	ModalId: string,
	Title: string,
	GlowTheme: UITheme.GlowThemeName,
	HeaderStyle: HeaderBannerStyle?,
	TransitionMode: ModalTransitionMode?,
	BlurSize: number?,
	Size: UDim2?,
	OnOpened: ((context: any?) -> ())?,
	OnClosed: (() -> ())?,
}

export type ModalShellHandle = {
	RootWrapper: Frame,
	ModalBody: Frame,
	ContentArea: Frame,
	TopBarSlot: Frame,
	TitleLabel: TextLabel,
	CloseButton: TextButton,
	WindowHandle: AnimeTheme.ModalWindowHandle,
	Open: (context: any?) -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	SetTitle: (newTitle: string) -> (),
}

export type ModalControllerEntry = {
	Open: (context: any?) -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	SkipGlobalBlur: boolean?,
	BlurSize: number?,
	IsTabActive: ((context: any?) -> boolean)?,
}

export type TooltipTag = {
	Text: string,
	Color: Color3?,
}

export type TooltipStat = {
	Label: string,
	Value: string,
	Grade: string?,
	Color: Color3?,
}

export type HoverTooltipSpec = {
	Owner: GuiObject,
	Title: string,
	Subtitle: string?,
	SubtitleColor: Color3?,
	Description: string?,
	IconKey: string?,
	IconTint: Color3?,
	PreviewUnitId: string?,
	AccentColor: Color3?,
	Tags: { TooltipTag }?,
	Stats: { TooltipStat }?,
	FooterText: string?,
}

export type ConfirmDialogConfig = {
	Title: string,
	Message: string,
	ConfirmText: string?,
	CancelText: string?,
	AccentColor: Color3?,
	OnConfirm: () -> (),
}

local UIComponents = {}

-- ============================================================================
-- 1. ROOT SCREENGUI (6-LAYER Z-INDEX STACK + RESPONSIVE PC/MOBILE SCALE)
-- ============================================================================
local rootScreenGui: ScreenGui? = nil
local hudLayer: Frame? = nil
local backdropDim: TextButton? = nil
local modalLayer: Frame? = nil
local popupLayer: Frame? = nil
local currencyLayer: Frame? = nil
local toastLayer: Frame? = nil
local previewHostFrame: Frame? = nil

local hudScale: UIScale? = nil
local modalScale: UIScale? = nil
local popupScale: UIScale? = nil
local currencyScale: UIScale? = nil
local toastScale: UIScale? = nil
local viewportConn: RBXScriptConnection? = nil

function UIComponents.SetPreviewHost(host: Frame?)
	previewHostFrame = host
	rootScreenGui = nil
	hudLayer = nil
	modalLayer = nil
	popupLayer = nil
	currencyLayer = nil
	backdropDim = nil
end

local function applyFullLayerScale(layer: Frame?, scaleObj: UIScale?, targetScale: number)
	if scaleObj then
		scaleObj.Scale = targetScale
	end
	if layer then
		layer.Size = UDim2.fromScale(1 / targetScale, 1 / targetScale)
	end
end

local function createLayerScale(parent: Instance, name: string): UIScale
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Scale = 1
	scale.Parent = parent
	return scale
end

local function computeSpecScale(vp: Vector2): number
	-- Ensures 1040x610 Units modal + protruding header/close button occupy ~82-88% on 720p/900p/1080p
	-- while auto-fitting smaller/mobile viewports without edge clipping.
	local s = math.min(vp.X / 1240, vp.Y / 720)
	return math.clamp(s, 0.32, 1.60)
end

local function updateResponsiveScale()
	local vp: Vector2
	if previewHostFrame then
		vp = previewHostFrame.AbsoluteSize
	else
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		vp = cam.ViewportSize
	end
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end

	local modalS = computeSpecScale(vp)
	local hudS = math.clamp(math.min(vp.X / 1200, vp.Y / 735), if game:GetService("UserInputService").TouchEnabled then 0.62 else 0.56, 1.14)

	applyFullLayerScale(hudLayer, hudScale, hudS)
	applyFullLayerScale(modalLayer, modalScale, modalS)
	applyFullLayerScale(popupLayer, popupScale, modalS)
	applyFullLayerScale(currencyLayer, currencyScale, hudS)
	if toastScale then
		toastScale.Scale = hudS
	end
end

function UIComponents.GetRootGui(): ScreenGui
	if rootScreenGui and rootScreenGui.Parent then
		return rootScreenGui
	end

	local gui: Instance
	if previewHostFrame then
		local frame = Instance.new("Frame")
		frame.Name = "SimulatorUIRoot"
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundTransparency = 1
		frame.ClipsDescendants = true
		frame.Parent = previewHostFrame
		gui = frame
	else
		local localPlayer = Players.LocalPlayer
		local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

		local existing = playerGui:FindFirstChild("SimulatorUIRoot")
		if existing and existing:IsA("ScreenGui") then
			existing:Destroy()
		end

		for _, oldName in ipairs({ "CoreAndInventoryGui", "FeaturePanelsGui", "AutoBattlerCoreGui", "MainScreenGui" }) do
			local legacy = playerGui:FindFirstChild(oldName)
			if legacy then
				legacy:Destroy()
			end
		end

		local screenGui = Instance.new("ScreenGui")
		screenGui.Name = "SimulatorUIRoot"
		screenGui.IgnoreGuiInset = true
		screenGui.ResetOnSpawn = false
		screenGui.DisplayOrder = 20
		screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		screenGui.Parent = playerGui
		gui = screenGui
	end

	-- Layer 1: Ambient HUD (ZIndex 10-25)
	local hud = Instance.new("Frame")
	hud.Name = "HUDLayer"
	hud.AnchorPoint = Vector2.new(0.5, 0.5)
	hud.Position = UDim2.fromScale(0.5, 0.5)
	hud.Size = UDim2.fromScale(1, 1)
	hud.BackgroundTransparency = 1
	hud.ZIndex = 10
	hud.Parent = gui
	hudLayer = hud
	hudScale = createLayerScale(hud, "HUDResponsiveScale")

	-- Layer 2: ModalBackdrop (ZIndex 35, #04060A Transparency 0.45)
	local dim = Instance.new("TextButton")
	dim.Name = "ModalBackdrop"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = UITheme.Palette.Surfaces.Void
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.Active = true
	dim.Modal = false
	dim.Visible = false
	dim.ZIndex = 35
	dim.Parent = gui
	dim.Activated:Connect(function()
		UIComponents.CloseAllModals()
	end)
	backdropDim = dim

	-- Layer 3 & 4: Modal Windows & Chrome (ZIndex 40-75)
	local modals = Instance.new("Frame")
	modals.Name = "ModalLayer"
	modals.AnchorPoint = Vector2.new(0.5, 0.5)
	modals.Position = UDim2.fromScale(0.5, 0.5)
	modals.Size = UDim2.fromScale(1, 1)
	modals.BackgroundTransparency = 1
	modals.ZIndex = 40
	modals.Parent = gui
	modalLayer = modals
	modalScale = createLayerScale(modals, "ResponsiveScale")

	-- Layer 4b: Sub-Popups & Confirm Dialogs (ZIndex 85-98)
	local popups = Instance.new("Frame")
	popups.Name = "PopupLayer"
	popups.AnchorPoint = Vector2.new(0.5, 0.5)
	popups.Position = UDim2.fromScale(0.5, 0.5)
	popups.Size = UDim2.fromScale(1, 1)
	popups.BackgroundTransparency = 1
	popups.ZIndex = 85
	popups.Parent = gui
	popupLayer = popups
	popupScale = createLayerScale(popups, "PopupResponsiveScale")

	-- Layer 5: Persistent TopCoinPill Currency Layer (ZIndex 100-110, NEVER occluded!)
	local currency = Instance.new("Frame")
	currency.Name = "CurrencyLayer"
	currency.AnchorPoint = Vector2.new(0.5, 0.5)
	currency.Position = UDim2.fromScale(0.5, 0.5)
	currency.Size = UDim2.fromScale(1, 1)
	currency.BackgroundTransparency = 1
	currency.Active = false
	currency.ZIndex = 100
	currency.Parent = gui
	currencyLayer = currency
	currencyScale = createLayerScale(currency, "CurrencyResponsiveScale")

	-- Layer 6: Toast Notifications (ZIndex 130+)
	local toasts = Instance.new("Frame")
	toasts.Name = "ToastLayer"
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.new(0.5, 0, 0, 50)
	toasts.Size = UDim2.fromOffset(480, 110)
	toasts.BackgroundTransparency = 1
	toasts.Active = false
	toasts.ZIndex = 130
	toasts.Parent = gui
	toastLayer = toasts
	toastScale = createLayerScale(toasts, "ToastResponsiveScale")

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Vertical
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toastLayout.Parent = toasts

	rootScreenGui = gui :: any
	updateResponsiveScale()

	if viewportConn then
		viewportConn:Disconnect()
	end
	if previewHostFrame then
		viewportConn = previewHostFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveScale)
		task.defer(updateResponsiveScale)
	else
		local cam = Workspace.CurrentCamera
		if cam then
			viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		end
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			if viewportConn then
				viewportConn:Disconnect()
			end
			local newCam = Workspace.CurrentCamera
			if newCam then
				updateResponsiveScale()
				viewportConn = newCam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
			end
		end)
	end

	return gui :: any
end

function UIComponents.GetHUDLayer(): Frame
	UIComponents.GetRootGui()
	return hudLayer :: Frame
end

function UIComponents.GetModalLayer(): Frame
	UIComponents.GetRootGui()
	return modalLayer :: Frame
end

function UIComponents.GetPopupLayer(): Frame
	UIComponents.GetRootGui()
	return popupLayer :: Frame
end

function UIComponents.GetCurrencyLayer(): Frame
	UIComponents.GetRootGui()
	return currencyLayer :: Frame
end

-- ============================================================================
-- 2. CENTRAL CLIENT PROFILE STATE & SYNC BUS (WITH RETRY FOR INITIAL UNITS)
-- ============================================================================
local currentProfile: Types.PlayerProfileData? = nil
local selectedUnitGUID: string? = nil
local profileListeners: { (Types.PlayerProfileData) -> () } = {}
local currentBuffs: { [string]: number } = {}
local currentBuffDurations: { [string]: number } = {}
local currentBuffSyncedAt = 0
local buffListeners: { ({ [string]: number }, { [string]: number }, number) -> () } = {}
local syncStarted = false

function UIComponents.GetActiveBuffs(): ({ [string]: number }, { [string]: number }, number)
	return currentBuffs, currentBuffDurations, currentBuffSyncedAt
end

function UIComponents.OnBuffsChanged(callback: ({ [string]: number }, { [string]: number }, number) -> ()): () -> ()
	table.insert(buffListeners, callback)
	task.spawn(callback, currentBuffs, currentBuffDurations, currentBuffSyncedAt)
	return function()
		local idx = table.find(buffListeners, callback)
		if idx then
			table.remove(buffListeners, idx)
		end
	end
end

function UIComponents.GetProfile(): Types.PlayerProfileData?
	return currentProfile
end

function UIComponents.SetProfile(profile: Types.PlayerProfileData)
	currentProfile = profile
	if selectedUnitGUID and profile.Units and not profile.Units[selectedUnitGUID] then
		selectedUnitGUID = nil
	end
	if not selectedUnitGUID and profile.ActiveSquad and #profile.ActiveSquad > 0 then
		selectedUnitGUID = profile.ActiveSquad[1]
	end
	if not selectedUnitGUID and profile.Units then
		for guid in pairs(profile.Units) do
			selectedUnitGUID = guid
			break
		end
	end
	for _, fn in ipairs(profileListeners) do
		task.spawn(fn, profile)
	end
end

function UIComponents.OnProfileChanged(callback: (Types.PlayerProfileData) -> ()): () -> ()
	table.insert(profileListeners, callback)
	if currentProfile then
		task.spawn(callback, currentProfile)
	end
	return function()
		local idx = table.find(profileListeners, callback)
		if idx then
			table.remove(profileListeners, idx)
		end
	end
end

function UIComponents.GetSelectedUnitGUID(): string?
	if selectedUnitGUID and currentProfile and currentProfile.Units[selectedUnitGUID] then
		return selectedUnitGUID
	end
	if currentProfile then
		if #currentProfile.ActiveSquad > 0 and currentProfile.Units[currentProfile.ActiveSquad[1]] then
			return currentProfile.ActiveSquad[1]
		end
		for guid in pairs(currentProfile.Units) do
			return guid
		end
	end
	return nil
end

function UIComponents.SetSelectedUnitGUID(guid: string?)
	selectedUnitGUID = guid
end

function UIComponents.EnsureProfileSyncStarted()
	if Players.LocalPlayer == nil then
		return
	end
	if syncStarted then
		return
	end
	syncStarted = true

	Remotes.GetEvent(Remotes.EventNames.ProfileFullSync).OnClientEvent:Connect(function(profile: any)
		if type(profile) == "table" then
			UIComponents.SetProfile(profile :: Types.PlayerProfileData)
		end
	end)

	Remotes.GetEvent(Remotes.EventNames.ProfileDeltaSync).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" and type(payload.FullProfile) == "table" then
			UIComponents.SetProfile(payload.FullProfile :: Types.PlayerProfileData)
		end
	end)

	Remotes.GetEvent(Remotes.EventNames.ServerNotification).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" and type(payload.Message) == "string" then
			UIComponents.ShowToast(payload.Message, tostring(payload.Kind or "Info"))
		end
	end)

	Remotes.GetEvent(Remotes.EventNames.CombatStateSync).OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		local rawBuffs = payload.ActiveBuffs
		if type(rawBuffs) == "table" then
			local nextBuffs: { [string]: number } = {}
			local nextDurs: { [string]: number } = {}
			local rawDurs = if type(payload.ActiveBuffDurations) == "table" then payload.ActiveBuffDurations else nil
			local changed = false
			for k, v in pairs(rawBuffs) do
				if type(k) == "string" and type(v) == "number" and v > 0 then
					nextBuffs[k] = v
					if rawDurs and type(rawDurs[k]) == "number" then
						nextDurs[k] = math.max(0, rawDurs[k])
					end
					if currentBuffs[k] ~= v then
						changed = true
					end
				end
			end
			for k in pairs(currentBuffs) do
				if nextBuffs[k] == nil then
					changed = true
					break
				end
			end
			currentBuffs = nextBuffs
			currentBuffDurations = nextDurs
			currentBuffSyncedAt = os.clock()
			if changed then
				for _, fn in ipairs(buffListeners) do
					task.spawn(fn, currentBuffs, currentBuffDurations, currentBuffSyncedAt)
				end
			end
		end
	end)

	task.spawn(function()
		local reqFn = Remotes.GetFunction(Remotes.FunctionNames.RequestProfileSync)
		for _ = 1, 4 do
			if currentProfile ~= nil then
				break
			end
			local ok, initial = pcall(function()
				return reqFn:InvokeServer()
			end)
			if ok and type(initial) == "table" then
				UIComponents.SetProfile(initial :: Types.PlayerProfileData)
				break
			end
			task.wait(0.4)
		end
	end)
end

-- ============================================================================
-- 3. NUMBER FORMATTING & RAINBOW HELPERS
-- ============================================================================
function UIComponents.FormatCommas(n: number): string
	return AnimeTheme.FormatNumber(math.max(0, math.floor(n + 0.5)))
end

function UIComponents.FormatCompact(n: number): string
	return AnimeTheme.FormatCompact(n)
end

function UIComponents.AttachRainbowGradient(target: Instance, phaseDeg: number?): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Color = UITheme.RainbowSequence
	grad.Rotation = 45
	grad.Parent = target
	LivingUIMotion.AttachMythicRainbow(grad, 54, phaseDeg or 0)
	return grad
end

-- ============================================================================
-- 4. DARK-NEON PANELS, BUTTONS, CLOSE BUTTON & TEXT STROKES
-- ============================================================================
function UIComponents.ApplyTextStroke(
	textObj: TextLabel | TextButton | TextBox,
	thickness: number?,
	strokeColor: Color3?
): UIStroke
	return AnimeTheme.ApplyTextStroke(textObj, thickness, strokeColor)
end

function UIComponents.CreateRecessedPanel(parent: Instance, size: UDim2, pos: UDim2, anchor: Vector2?): Frame
	return AnimeTheme.CreateInnerCard(parent, size, pos, AnimeTheme.Colors.Divider, 46, anchor)
end

function UIComponents.TriggerScreenFeedback(flashColor: Color3?)
	AnimeTheme.TriggerScreenFeedback(flashColor)
end

function UIComponents.CreateCloseButton(parent: Instance, onActivated: () -> ()): TextButton
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.Position = UDim2.new(1, -24, 0, 26)
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.BackgroundColor3 = UITheme.Palette.Surfaces.CardHover
	closeBtn.BackgroundTransparency = 1
	closeBtn.BorderSizePixel = 0
	closeBtn.AutoButtonColor = false
	closeBtn.Text = ""
	closeBtn.ZIndex = 96
	closeBtn.Parent = parent
	AnimeTheme.AddCorner(closeBtn, UITheme.Radii.Chip)

	local xLbl = Instance.new("TextLabel")
	xLbl.Name = "XLabel"
	xLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	xLbl.Position = UDim2.fromScale(0.5, 0.5)
	xLbl.Size = UDim2.fromScale(0.7, 0.7)
	xLbl.BackgroundTransparency = 1
	xLbl.Font = Enum.Font.BuilderSansExtraBold
	xLbl.Text = "X"
	xLbl.TextSize = 15
	xLbl.TextXAlignment = Enum.TextXAlignment.Center
	xLbl.TextYAlignment = Enum.TextYAlignment.Center
	xLbl.TextColor3 = UITheme.Palette.Text.Secondary
	xLbl.TextStrokeTransparency = 1
	xLbl.ZIndex = 98
	xLbl.Parent = closeBtn

	closeBtn.MouseEnter:Connect(function()
		closeBtn.BackgroundTransparency = 0.65
		xLbl.TextColor3 = UITheme.Palette.Text.Bright
	end)
	closeBtn.MouseLeave:Connect(function()
		closeBtn.BackgroundTransparency = 1
		xLbl.TextColor3 = UITheme.Palette.Text.Secondary
	end)
	closeBtn.MouseButton1Click:Connect(onActivated)
	return closeBtn
end

function UIComponents.CreateGlossyButton(props: GlossyButtonProps): GlossyButtonHandle
	local presetName: UITheme.ButtonPresetName = props.Preset or "Green"
	local preset = UITheme.ButtonPresets[presetName] or UITheme.ButtonPresets.Green
	local rawCorner = props.CornerRadius
	local cornerRadius: UDim
	if not rawCorner then
		cornerRadius = UDim.new(0, 15)
	elseif rawCorner.Scale > 0 or rawCorner.Offset == 0 or rawCorner.Offset >= 14 then
		cornerRadius = rawCorner
	else
		cornerRadius = UDim.new(0, math.min(16, rawCorner.Offset + 5))
	end

	local btn = Instance.new("TextButton")
	btn.Name = props.Name or "JuicyButton"
	btn.Size = props.Size or UDim2.fromOffset(120, 40)
	btn.Position = props.Position or UDim2.fromScale(0, 0)
	btn.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	btn.LayoutOrder = props.LayoutOrder or 0
	btn.BackgroundTransparency = 1
	btn.AutoButtonColor = false
	btn.ClipsDescendants = false
	btn.Text = ""
	btn.ZIndex = props.ZIndex or 52
	if props.Parent then
		btn.Parent = props.Parent
	end

	-- Layer 4: Outer colored bloom halo + glowing outer rim matching button color
	local bloom = Instance.new("Frame")
	bloom.Name = "OuterBloom"
	bloom.AnchorPoint = Vector2.new(0.5, 0.5)
	bloom.Position = UDim2.fromScale(0.5, 0.5)
	bloom.Size = UDim2.new(1, 6, 1, 6)
	bloom.BackgroundColor3 = preset.Bottom
	bloom.BackgroundTransparency = .94
	bloom.BorderSizePixel = 0
	bloom.Active = false
	bloom.ZIndex = btn.ZIndex
	bloom.Parent = btn
	AnimeTheme.AddCorner(bloom, UDim.new(cornerRadius.Scale, cornerRadius.Offset + 3))
	local bloomStroke = Instance.new("UIStroke")
	bloomStroke.Name = "OuterGlowStroke"
	bloomStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bloomStroke.LineJoinMode = Enum.LineJoinMode.Round
	bloomStroke.Color = preset.Bottom
	bloomStroke.Thickness = 1
	bloomStroke.Transparency = .85
	bloomStroke.Parent = bloom

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.BackgroundTransparency = 0.02
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.ZIndex = btn.ZIndex + 1
	face.Parent = btn
	AnimeTheme.AddCorner(face, cornerRadius)

	-- Layer 2: Inverted bottom-bright vertical gradient
	local grad = Instance.new("UIGradient")
	grad.Name = "ArtGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(preset.Top, preset.Bottom)
	grad.Parent = face

	-- Layer 1: Dark outer contour (#080A10) snapping to #FFFFFF 2px in 1 frame on hover
	local stroke = Instance.new("UIStroke")
	stroke.Name = "BtnContour"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = 2.0
	stroke.Color = preset.Stroke or UITheme.Palette.Surfaces.Outline
	stroke.Transparency = 0
	stroke.Parent = face

	local textLeft = 8
	local textSub = -16
	local iconObj: ImageLabel? = nil
	if props.IconKey and props.IconKey ~= "" then
		iconObj = AnimeIcons.CreateImage(face, props.IconKey, {
			Name = "BtnIconAI",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(18, 18),
			DropShadow = true,
			ZIndex = btn.ZIndex + 3,
		})
		textLeft = 32
		textSub = -40
	end

	-- Layer 5: Bold Italic white label + 2.2px black stroke + generous padding
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, textSub, 1, 0)
	label.Position = UDim2.fromOffset(textLeft, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.Text = string.upper(props.Text)
	label.TextColor3 = preset.TextColor
	label.TextSize = props.TextSize or 16
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = btn.ZIndex + 4
	label.Parent = face

	local lblPad = Instance.new("UIPadding")
	lblPad.PaddingTop = UDim.new(0, 4)
	lblPad.PaddingBottom = UDim.new(0, 4)
	lblPad.PaddingLeft = UDim.new(0, 2)
	lblPad.PaddingRight = UDim.new(0, 2)
	lblPad.Parent = label

	AnimeTheme.ApplyTextConstraint(label, 9, props.TextSize or 17)
	label.TextStrokeTransparency = 1

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconObj,
		HoverScale = 1.015,
		PressScale = 0.95,
		EnableGlowSweep = true,
		SweepCorner = cornerRadius,
		SnapWhiteHover = true,
	})
	local scale = btn:FindFirstChildOfClass("UIScale") :: UIScale

	local isEnabled = true

	local function applyPresetVisual(targetPresetName: UITheme.ButtonPresetName)
		local p = UITheme.ButtonPresets[targetPresetName] or UITheme.ButtonPresets.Green
		if p.IsHolo then
			grad.Rotation = 25
			grad.Color = UITheme.HoloEvolveSequence
		else
			grad.Rotation = 90
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, p.Top),
				ColorSequenceKeypoint.new(1, p.Bottom),
			})
		end
		label.TextColor3 = p.TextColor
		local showGlow = (targetPresetName ~= "DisabledGrey" and targetPresetName ~= "DarkTab")
		local rimCol = if showGlow then p.Bottom:Lerp(Color3.new(1, 1, 1), 0.32) else p.Stroke
		local rimTrans = if showGlow then 0.08 else 0
		stroke.Color = rimCol
		stroke.Transparency = rimTrans
		bloom.BackgroundColor3 = p.Bottom
		bloomStroke.Color = p.Bottom
		bloom.Visible = showGlow
		AnimeTheme.SetButtonBaseStroke(btn, rimCol, 1, rimTrans)
	end

	applyPresetVisual(presetName)

	if props.OnActivated then
		local cb = props.OnActivated
		btn.Activated:Connect(function()
			if isEnabled then
				cb()
			end
		end)
	end

	return {
		Button = btn,
		Label = label,
		Gradient = grad,
		Scale = scale,
		SetText = function(newText: string)
			label.Text = string.upper(newText)
		end,
		SetPreset = function(newPreset: UITheme.ButtonPresetName)
			presetName = newPreset
			if isEnabled then
				applyPresetVisual(newPreset)
			end
		end,
		SetEnabled = function(enabled: boolean)
			isEnabled = enabled
			btn.Active = enabled
			if not enabled then
				applyPresetVisual("DisabledGrey")
			else
				applyPresetVisual(presetName)
			end
		end,
	}
end

-- ============================================================================
-- 5. SINGLE-MODAL WINDOW MANAGER + MODAL BACKDROP (#04060A, 0.45)
-- ============================================================================
type ModalAliasEntry = {
	TargetId: string,
	DefaultContext: any?,
}

local modalBlurEffect: BlurEffect? = nil
local backdropToken = 0
local registeredModals: { [string]: ModalControllerEntry } = {}
local modalAliases: { [string]: ModalAliasEntry } = {
	Units = { TargetId = "Inventory", DefaultContext = "Units" },
	Index = { TargetId = "Inventory", DefaultContext = "Index" },
	Achievements = { TargetId = "Inventory", DefaultContext = "Achievements" },
}
local activeModalId: string? = nil
local modalStateListeners: { (string?) -> () } = {}

local function getOrCreateBlur(): BlurEffect
	if modalBlurEffect and modalBlurEffect.Parent then
		return modalBlurEffect
	end
	local existing = Lighting:FindFirstChild("SimulatorModalBlur")
	if existing and existing:IsA("BlurEffect") then
		modalBlurEffect = existing
		return existing
	end
	local blur = Instance.new("BlurEffect")
	blur.Name = "SimulatorModalBlur"
	blur.Size = 0
	blur.Enabled = true
	blur.Parent = Lighting
	modalBlurEffect = blur
	return blur
end

function UIComponents.SetModalVisualBackdrop(blurSize: number, dimAlpha: number?)
	UIComponents.GetRootGui()
	if not previewHostFrame then
		local blur = getOrCreateBlur()
		local blurDur = if blurSize <= 0 then 0.12 else 0.18
		TweenService:Create(blur, TweenInfo.new(blurDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = math.max(0, blurSize),
		}):Play()
	end

	local dim = backdropDim
	if dim then
		backdropToken += 1
		local myToken = backdropToken
		if dimAlpha ~= nil and dimAlpha < 1 then
			dim.Visible = true
			TweenService:Create(dim, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
				BackgroundTransparency = math.clamp(dimAlpha, 0, 1),
			}):Play()
		else
			TweenService:Create(dim, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
				BackgroundTransparency = 1,
			}):Play()
			task.delay(0.13, function()
				if backdropToken == myToken and dim.Parent then
					dim.Visible = false
				end
			end)
		end
	end
end

function UIComponents.SetModalBlurActive(isOpen: boolean, blurSizeOverride: number?)
	local targetBlur = if isOpen then (blurSizeOverride or 18) else 0
	UIComponents.SetModalVisualBackdrop(targetBlur, if isOpen then 0.45 else nil)
end

-- ============================================================================
-- 5b. ZERO-LAG 1-FRAME CURSOR-TRACKING FLOATING TOOLTIP ENGINE (POPUPLAYER Z115)
-- ============================================================================
local tooltipFrame: Frame? = nil
local tooltipStroke: UIStroke? = nil
local tooltipFlare: Frame? = nil
local tooltipFlareCore: Frame? = nil
local tooltipIcon: ImageLabel? = nil
local tooltipModelFrame: Frame? = nil
local tooltipModelInner: Frame? = nil
local tooltipModelStroke: UIStroke? = nil
local lastTooltipPreviewUnitId: string? = nil
local tooltipTitle: TextLabel? = nil
local tooltipSubtitle: TextLabel? = nil
local tooltipDesc: TextLabel? = nil
local tooltipTagsRow: Frame? = nil
local tooltipStatsBox: Frame? = nil
local tooltipFooter: Frame? = nil
local tooltipFooterLbl: TextLabel? = nil
local tooltipOwner: GuiObject? = nil
local tooltipTrackConn: RBXScriptConnection? = nil

local function isGuiActuallyVisible(inst: Instance?): boolean
	if not inst or not inst:IsDescendantOf(game) then
		return false
	end
	local cur: Instance? = inst
	while cur do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		elseif cur:IsA("LayerCollector") and not cur.Enabled then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function updateTooltipPosition()
	local box = tooltipFrame
	if not box or not box.Visible then
		return
	end
	if tooltipOwner and not isGuiActuallyVisible(tooltipOwner) then
		UIComponents.HideHoverTooltip()
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam and cam.ViewportSize.X > 0 and cam.ViewportSize.Y > 0
		then cam.ViewportSize
		else Vector2.new(1280, 720)
	local s = if popupScale and popupScale.Scale > 0.05 then popupScale.Scale else 1
	local mouse = UserInputService:GetMouseLocation()
	local localW = vp.X / s
	local localH = vp.Y / s
	local boxW = math.max(380, box.AbsoluteSize.X / s)
	local boxH = math.max(124, box.AbsoluteSize.Y / s)

	local x = (mouse.X / s) + 18
	local y = (mouse.Y / s) + 14
	if x + boxW + 12 > localW then
		x = (mouse.X / s) - boxW - 18
	end
	if y + boxH + 12 > localH then
		y = localH - boxH - 12
	end
	x = math.clamp(x, 10, math.max(10, localW - boxW - 10))
	y = math.clamp(y, 10, math.max(10, localH - boxH - 10))
	box.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
end

local function ensureTooltipBox(): Frame
	if tooltipFrame and tooltipFrame.Parent then
		return tooltipFrame
	end
	local layer = UIComponents.GetPopupLayer()

	local box = Instance.new("Frame")
	box.Name = "FloatingHoverTooltip"
	box.Size = UDim2.fromOffset(450, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
	box.BackgroundTransparency = 0.05
	box.BorderSizePixel = 0
	box.Active = false
	box.ClipsDescendants = false
	box.Visible = false
	box.ZIndex = 115
	box.Parent = layer
	AnimeTheme.AddCorner(box, UDim.new(0, 12))

	local stroke = Instance.new("UIStroke")
	stroke.Name = "TooltipStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = 1.8
	stroke.Color = UITheme.Palette.Accents.Gold.Dark
	stroke.Transparency = 0
	stroke.Parent = box
	tooltipStroke = stroke

	-- Colored soft header wash behind top-right breakout icon (no hard circle edges)
	local flare = Instance.new("Frame")
	flare.Name = "HeaderFlare"
	flare.Position = UDim2.fromScale(0, 0)
	flare.Size = UDim2.new(1, 0, 0, 92)
	flare.BackgroundColor3 = AnimeTheme.Colors.TextGold
	flare.BackgroundTransparency = 0
	flare.BorderSizePixel = 0
	flare.Active = false
	flare.ZIndex = 116
	flare.Parent = box
	AnimeTheme.AddCorner(flare, UDim.new(0, 12))
	local flareGrad = Instance.new("UIGradient")
	flareGrad.Rotation = 135
	flareGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.90),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	flareGrad.Parent = flare
	tooltipFlare = flare
	tooltipFlareCore = nil

	-- Top-right overlapping 86x86 icon breaking slightly outside header corner
	local icon = Instance.new("ImageLabel")
	icon.Name = "TooltipIcon"
	icon.AnchorPoint = Vector2.new(1, 0)
	icon.Position = UDim2.new(1, -10, 0, -14)
	icon.Size = UDim2.fromOffset(86, 86)
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Visible = false
	icon.ZIndex = 119
	icon.Parent = box
	tooltipIcon = icon

	-- Top-right 86x86 framed 3D Unit Model Preview inside the hover tooltip
	local mFrame = Instance.new("Frame")
	mFrame.Name = "TooltipUnitModelPreview"
	mFrame.AnchorPoint = Vector2.new(1, 0)
	mFrame.Position = UDim2.new(1, -12, 0, 10)
	mFrame.Size = UDim2.fromOffset(86, 86)
	mFrame.BackgroundColor3 = UITheme.Palette.Surfaces.Panel
	mFrame.BackgroundTransparency = 0.06
	mFrame.BorderSizePixel = 0
	mFrame.ClipsDescendants = true
	mFrame.Visible = false
	mFrame.Active = false
	mFrame.ZIndex = 119
	mFrame.Parent = box
	AnimeTheme.AddCorner(mFrame, UDim.new(0, 10))
	local mStroke = Instance.new("UIStroke")
	mStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	mStroke.Thickness = 1.6
	mStroke.Color = UITheme.Palette.Accents.Gold.Base
	mStroke.Transparency = 0.12
	mStroke.Parent = mFrame
	local mInner = Instance.new("Frame")
	mInner.Name = "ModelViewportHost"
	mInner.Size = UDim2.fromScale(1, 1)
	mInner.BackgroundTransparency = 1
	mInner.ClipsDescendants = true
	mInner.Active = false
	mInner.ZIndex = 120
	mInner.Parent = mFrame
	tooltipModelFrame = mFrame
	tooltipModelInner = mInner
	tooltipModelStroke = mStroke

	local stack = Instance.new("Frame")
	stack.Name = "ContentStack"
	stack.Size = UDim2.new(1, 0, 0, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Active = false
	stack.ZIndex = 117
	stack.Parent = box

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 16)
	pad.PaddingBottom = UDim.new(0, 16)
	pad.PaddingLeft = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = stack

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 10)
	layout.Parent = stack

	local headerWrap = Instance.new("Frame")
	headerWrap.Name = "HeaderWrap"
	headerWrap.LayoutOrder = 1
	headerWrap.Size = UDim2.new(1, -92, 0, 0)
	headerWrap.AutomaticSize = Enum.AutomaticSize.Y
	headerWrap.BackgroundTransparency = 1
	headerWrap.ZIndex = 118
	headerWrap.Parent = stack

	local hLayout = Instance.new("UIListLayout")
	hLayout.FillDirection = Enum.FillDirection.Vertical
	hLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hLayout.Padding = UDim.new(0, 3)
	hLayout.Parent = headerWrap

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.LayoutOrder = 1
	titleLbl.Size = UDim2.new(1, 0, 0, 30)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 24
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 118
	titleLbl.Parent = headerWrap
	AnimeTheme.ApplyTextStroke(titleLbl, 2.2, Color3.new(0, 0, 0))
	tooltipTitle = titleLbl

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "Subtitle"
	subLbl.LayoutOrder = 2
	subLbl.Size = UDim2.new(1, 0, 0, 22)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.BuilderSansBold
	subLbl.TextSize = 16
	subLbl.TextColor3 = AnimeTheme.Colors.TextGold
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.Visible = false
	subLbl.ZIndex = 118
	subLbl.Parent = headerWrap
	tooltipSubtitle = subLbl

	local tagsRow = Instance.new("Frame")
	tagsRow.Name = "TagsRow"
	tagsRow.LayoutOrder = 2
	tagsRow.Size = UDim2.new(1, 0, 0, 28)
	tagsRow.BackgroundTransparency = 1
	tagsRow.Visible = false
	tagsRow.ZIndex = 118
	tagsRow.Parent = stack
	local tLayout = Instance.new("UIListLayout")
	tLayout.FillDirection = Enum.FillDirection.Horizontal
	tLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tLayout.Padding = UDim.new(0, 6)
	tLayout.Parent = tagsRow
	tooltipTagsRow = tagsRow

	local descLbl = Instance.new("TextLabel")
	descLbl.Name = "Description"
	descLbl.LayoutOrder = 3
	descLbl.Size = UDim2.new(1, 0, 0, 0)
	descLbl.AutomaticSize = Enum.AutomaticSize.Y
	descLbl.BackgroundTransparency = 1
	descLbl.Font = Enum.Font.BuilderSansMedium
	descLbl.TextSize = 17
	descLbl.LineHeight = 1.2
	descLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	descLbl.TextWrapped = true
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.Visible = false
	descLbl.ZIndex = 118
	descLbl.Parent = stack
	tooltipDesc = descLbl

	local statsBox = Instance.new("Frame")
	statsBox.Name = "StatsStrip"
	statsBox.LayoutOrder = 4
	statsBox.Size = UDim2.new(1, 0, 0, 68)
	statsBox.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	statsBox.BackgroundTransparency = 0.08
	statsBox.BorderSizePixel = 0
	statsBox.Visible = false
	statsBox.ZIndex = 118
	statsBox.Parent = stack
	AnimeTheme.AddCorner(statsBox, UDim.new(0, 9))
	AnimeTheme.AddGlassStroke(statsBox, UITheme.Palette.Accents.Gold.Dark, 1.0, 0.25)

	local sLayout = Instance.new("UIListLayout")
	sLayout.FillDirection = Enum.FillDirection.Horizontal
	sLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	sLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sLayout.Padding = UDim.new(0, 6)
	sLayout.Parent = statsBox
	tooltipStatsBox = statsBox

	local footer = Instance.new("Frame")
	footer.Name = "FooterPill"
	footer.LayoutOrder = 5
	footer.Size = UDim2.new(1, 0, 0, 34)
	footer.BackgroundColor3 = UITheme.Palette.Surfaces.Void
	footer.BackgroundTransparency = 0.06
	footer.BorderSizePixel = 0
	footer.Visible = false
	footer.ZIndex = 118
	footer.Parent = stack
	AnimeTheme.AddCorner(footer, UDim.new(0, 7))
	AnimeTheme.AddGlassStroke(footer, AnimeTheme.Colors.Divider, 1.0, 0.45)

	local fLbl = Instance.new("TextLabel")
	fLbl.Name = "FooterText"
	fLbl.Size = UDim2.new(1, -14, 1, 0)
	fLbl.Position = UDim2.fromOffset(7, 0)
	fLbl.BackgroundTransparency = 1
	fLbl.Font = Enum.Font.BuilderSansBold
	fLbl.TextSize = 15
	fLbl.TextColor3 = AnimeTheme.Colors.TextMuted
	fLbl.TextXAlignment = Enum.TextXAlignment.Center
	fLbl.TextTruncate = Enum.TextTruncate.AtEnd
	fLbl.ZIndex = 119
	fLbl.Parent = footer
	tooltipFooter = footer
	tooltipFooterLbl = fLbl

	tooltipFrame = box
	return box
end

function UIComponents.HideHoverTooltip(owner: GuiObject?)
	if owner ~= nil and tooltipOwner ~= owner then
		return
	end
	tooltipOwner = nil
	if tooltipFrame then
		tooltipFrame.Visible = false
	end
	if tooltipTrackConn then
		tooltipTrackConn:Disconnect()
		tooltipTrackConn = nil
	end
end

function UIComponents.ShowHoverTooltip(spec: HoverTooltipSpec)
	if not spec.Owner or not isGuiActuallyVisible(spec.Owner) then
		UIComponents.HideHoverTooltip()
		return
	end
	local box = ensureTooltipBox()
	tooltipOwner = spec.Owner

	local accent = spec.AccentColor or spec.SubtitleColor or UITheme.Palette.Accents.Gold.Dark
	if tooltipStroke then
		tooltipStroke.Color = accent
	end
	local hasModelPreview = (spec.PreviewUnitId ~= nil and spec.PreviewUnitId ~= "")
	if tooltipFlare then
		tooltipFlare.BackgroundColor3 = spec.AccentColor or spec.SubtitleColor or AnimeTheme.Colors.TextGold
		tooltipFlare.Visible = hasModelPreview or (spec.IconKey ~= nil and spec.IconKey ~= "")
	end
	if tooltipFlareCore then
		tooltipFlareCore.BackgroundColor3 = (spec.AccentColor or AnimeTheme.Colors.TextGold):Lerp(Color3.new(1, 1, 1), 0.4)
	end
	if tooltipModelFrame and tooltipModelInner then
		if hasModelPreview and spec.PreviewUnitId then
			tooltipModelFrame.Visible = true
			if tooltipModelStroke then
				tooltipModelStroke.Color = accent
			end
			if lastTooltipPreviewUnitId ~= spec.PreviewUnitId then
				lastTooltipPreviewUnitId = spec.PreviewUnitId
				for _, ch in ipairs(tooltipModelInner:GetChildren()) do
					ch:Destroy()
				end
				local ok, renderer = pcall(function()
					return require(script.Parent.PortraitAndIconRenderer) :: any
				end)
				if ok and renderer and renderer.AttachUnitBustPortrait then
					pcall(renderer.AttachUnitBustPortrait, tooltipModelInner, spec.PreviewUnitId, false)
				end
			end
		else
			tooltipModelFrame.Visible = false
		end
	end
	if tooltipIcon then
		if (not hasModelPreview) and spec.IconKey and spec.IconKey ~= "" then
			AnimeIcons.SetImageKey(tooltipIcon, spec.IconKey, false)
			tooltipIcon.ImageColor3 = spec.IconTint or Color3.new(1, 1, 1)
			tooltipIcon.Visible = true
		else
			tooltipIcon.Visible = false
		end
	end
	if tooltipTitle then
		tooltipTitle.Text = spec.Title
	end
	if tooltipSubtitle then
		if spec.Subtitle and spec.Subtitle ~= "" then
			tooltipSubtitle.Text = spec.Subtitle
			tooltipSubtitle.TextColor3 = spec.SubtitleColor or AnimeTheme.Colors.TextGold
			tooltipSubtitle.Visible = true
		else
			tooltipSubtitle.Visible = false
		end
	end
	if tooltipDesc then
		if spec.Description and spec.Description ~= "" then
			tooltipDesc.Text = spec.Description
			tooltipDesc.Visible = true
		else
			tooltipDesc.Visible = false
		end
	end

	if tooltipTagsRow then
		for _, ch in ipairs(tooltipTagsRow:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		if spec.Tags and #spec.Tags > 0 then
			tooltipTagsRow.Visible = true
			for idx, tag in ipairs(spec.Tags) do
				local tCol = tag.Color or AnimeTheme.Colors.TextCyan
				local pill = Instance.new("Frame")
				pill.Name = "Tag_" .. idx
				pill.LayoutOrder = idx
				pill.Size = UDim2.fromOffset(0, 26)
				pill.AutomaticSize = Enum.AutomaticSize.X
				pill.BackgroundColor3 = tCol:Lerp(AnimeTheme.Colors.ShellBg, 0.78)
				pill.BackgroundTransparency = 0.08
				pill.BorderSizePixel = 0
				pill.ZIndex = 119
				pill.Parent = tooltipTagsRow
				AnimeTheme.AddCorner(pill, UDim.new(0, 6))
				AnimeTheme.AddGlassStroke(pill, tCol, 1.0, 0.30)

				local tPad = Instance.new("UIPadding")
				tPad.PaddingLeft = UDim.new(0, 8)
				tPad.PaddingRight = UDim.new(0, 8)
				tPad.Parent = pill

				local tl = Instance.new("TextLabel")
				tl.Size = UDim2.fromScale(0, 1)
				tl.AutomaticSize = Enum.AutomaticSize.X
				tl.BackgroundTransparency = 1
				tl.Font = Enum.Font.BuilderSansExtraBold
				tl.TextSize = 14
				tl.TextColor3 = tCol:Lerp(Color3.new(1, 1, 1), 0.30)
				tl.Text = tag.Text
				tl.ZIndex = 120
				tl.Parent = pill
			end
		else
			tooltipTagsRow.Visible = false
		end
	end

	if tooltipStatsBox then
		for _, ch in ipairs(tooltipStatsBox:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		if spec.Stats and #spec.Stats > 0 then
			tooltipStatsBox.Visible = true
			local count = math.min(#spec.Stats, 4)
			local cellScale = 1 / count
			for idx = 1, count do
				local st = spec.Stats[idx]
				local stCol = st.Color or Color3.new(1, 1, 1)
				local cell = Instance.new("Frame")
				cell.Name = "StatCell_" .. idx
				cell.LayoutOrder = idx
				cell.Size = UDim2.new(cellScale, -5, 1, -6)
				cell.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
				cell.BackgroundTransparency = 0.15
				cell.BorderSizePixel = 0
				cell.ZIndex = 119
				cell.Parent = tooltipStatsBox
				AnimeTheme.AddCorner(cell, UDim.new(0, 6))

				local headLbl = Instance.new("TextLabel")
				headLbl.Position = UDim2.fromOffset(4, 4)
				headLbl.Size = UDim2.new(1, -8, 0, 18)
				headLbl.BackgroundTransparency = 1
				headLbl.Font = Enum.Font.BuilderSansBold
				headLbl.TextSize = 14
				headLbl.TextColor3 = stCol
				headLbl.Text = if st.Grade and st.Grade ~= "" then (st.Label .. " [" .. st.Grade .. "]") else st.Label
				headLbl.TextTruncate = Enum.TextTruncate.AtEnd
				headLbl.ZIndex = 120
				headLbl.Parent = cell

				local valLbl = Instance.new("TextLabel")
				valLbl.Position = UDim2.fromOffset(4, 24)
				valLbl.Size = UDim2.new(1, -8, 0, 26)
				valLbl.BackgroundTransparency = 1
				valLbl.Font = Enum.Font.BuilderSansExtraBold
				valLbl.TextSize = 19
				valLbl.TextColor3 = Color3.new(1, 1, 1)
				valLbl.Text = st.Value
				valLbl.TextTruncate = Enum.TextTruncate.AtEnd
				valLbl.ZIndex = 120
				valLbl.Parent = cell
				AnimeTheme.ApplyTextStroke(valLbl, 1.8, Color3.new(0, 0, 0))
			end
		else
			tooltipStatsBox.Visible = false
		end
	end

	if tooltipFooter and tooltipFooterLbl then
		if spec.FooterText and spec.FooterText ~= "" then
			tooltipFooterLbl.Text = spec.FooterText
			tooltipFooter.Visible = true
		else
			tooltipFooter.Visible = false
		end
	end

	box.Visible = true
	updateTooltipPosition()
	if not tooltipTrackConn then
		tooltipTrackConn = RunService.RenderStepped:Connect(updateTooltipPosition)
	end
end

function UIComponents.BindHoverTooltip(target: GuiObject, buildSpec: () -> HoverTooltipSpec?)
	if target:GetAttribute("HoverTooltipBound") then
		return
	end
	target:SetAttribute("HoverTooltipBound", true)
	target.MouseEnter:Connect(function()
		local spec = buildSpec()
		if spec then
			UIComponents.ShowHoverTooltip(spec)
		end
	end)
	target.MouseLeave:Connect(function()
		UIComponents.HideHoverTooltip(target)
	end)
	target.Destroying:Connect(function()
		UIComponents.HideHoverTooltip(target)
	end)
end

function UIComponents.TriggerTeleportTransition(onMidpoint: () -> ())
	LivingUIMotion.PlaySteppedDiamondTransition(UIComponents.GetRootGui(), onMidpoint)
end

function UIComponents.RegisterModal(modalId: string, entry: ModalControllerEntry)
	registeredModals[modalId] = entry
end

function UIComponents.RegisterModalAlias(aliasId: string, targetModalId: string, defaultContext: any?)
	modalAliases[aliasId] = {
		TargetId = targetModalId,
		DefaultContext = defaultContext,
	}
end

local function resolveModalTarget(modalId: string, context: any?): (string, any?)
	if registeredModals[modalId] then
		return modalId, context
	end
	local alias = modalAliases[modalId]
	if alias and registeredModals[alias.TargetId] then
		return alias.TargetId, if context ~= nil then context else alias.DefaultContext
	end
	return modalId, context
end

function UIComponents.GetActiveModal(): string?
	return activeModalId
end

function UIComponents.OnModalStateChanged(fn: (string?) -> ()): () -> ()
	table.insert(modalStateListeners, fn)
	return function()
		local idx = table.find(modalStateListeners, fn)
		if idx then
			table.remove(modalStateListeners, idx)
		end
	end
end

local function notifyModalStateListeners(newActive: string?)
	for _, fn in ipairs(modalStateListeners) do
		task.spawn(fn, newActive)
	end
end

function UIComponents.OpenModal(modalId: string, context: any?)
	local resolvedId, resolvedContext = resolveModalTarget(modalId, context)
	local target = registeredModals[resolvedId]
	if not target then
		return
	end

	UIComponents.HideHoverTooltip()
	for id, entry in pairs(registeredModals) do
		if id ~= resolvedId and entry.IsOpen() then
			entry.Close()
		end
	end

	activeModalId = resolvedId
	if hudLayer then
		hudLayer.Visible = false
	end
	if target.SkipGlobalBlur ~= true then
		UIComponents.SetModalBlurActive(true, target.BlurSize)
	end
	target.Open(resolvedContext)
	local window = UIComponents.GetModalLayer():FindFirstChild(resolvedId .. "Modal")
	local title = window and window:FindFirstChild("RibbonHeader", true)
	if title and title:IsA("Frame") then
		local rest = UDim2.fromOffset(-10, -32)
		title.Position = rest - UDim2.fromOffset(18, 0)
		TweenService:Create(title, TweenInfo.new(.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position = rest}):Play()
	end
	notifyModalStateListeners(resolvedId)
end

function UIComponents.CloseModal(modalId: string)
	local resolvedId = resolveModalTarget(modalId, nil)
	local target = registeredModals[resolvedId]
	if not target then
		return
	end
	UIComponents.HideHoverTooltip()
	if target.IsOpen() then
		target.Close()
	end
	if activeModalId == resolvedId then
		activeModalId = nil
		if hudLayer then
			hudLayer.Visible = true
		end
		UIComponents.SetModalBlurActive(false)
		notifyModalStateListeners(nil)
	end
end

function UIComponents.ToggleModal(modalId: string, context: any?)
	local resolvedId, resolvedContext = resolveModalTarget(modalId, context)
	local target = registeredModals[resolvedId]
	if not target then
		return
	end
	if activeModalId == resolvedId then
		if resolvedContext ~= nil and target.IsTabActive ~= nil and not target.IsTabActive(resolvedContext) then
			UIComponents.OpenModal(resolvedId, resolvedContext)
		else
			UIComponents.CloseModal(resolvedId)
		end
	else
		UIComponents.OpenModal(resolvedId, resolvedContext)
	end
end

function UIComponents.CloseAllModals()
	UIComponents.HideHoverTooltip()
	for _, entry in pairs(registeredModals) do
		if entry.IsOpen() then
			entry.Close()
		end
	end
	activeModalId = nil
	if hudLayer then
		hudLayer.Visible = true
	end
	UIComponents.SetModalBlurActive(false)
	notifyModalStateListeners(nil)
end

-- ============================================================================
-- 6. DOUBLE-RING LIVING OBSIDIAN MODAL SHELL FACTORY (ARCHETYPE TRANSITIONS)
-- ============================================================================
function UIComponents.CreateModalShell(props: ModalShellProps): ModalShellHandle
	local layer = UIComponents.GetModalLayer()
	local accent = (UITheme.WindowAccents :: { [string]: AnimeTheme.AccentTheme })[props.GlowTheme]
		or AnimeTheme.Colors.Units
	local transitionMode: ModalTransitionMode = props.TransitionMode or "ScalePop"
	local targetSize = props.Size or UDim2.fromOffset(820, 485)

	local win = AnimeTheme.CreateModalWindow({
		Parent = layer,
		Name = props.ModalId .. "Modal",
		Title = props.Title,
		AccentNeon = accent.Neon,
		AccentLight = accent.Light,
		AccentDark = accent.Dark,
		ThemeKey = props.GlowTheme,
		Palette = accent.Palette,
		PaletteSpeed = accent.PaletteSpeed,
		FlameTint = accent.FlameTint,
		Size = targetSize,
		OnClose = function()
			UIComponents.CloseModal(props.ModalId)
		end,
	})

	local isOpen = false
	local transitionToken = 0
	local restPos = UDim2.fromScale(0.5, 0.52)

	local function openInternal(context: any?)
		isOpen = true
		transitionToken += 1
		win.Root.Size = targetSize
		win.Root.ClipsDescendants = false
		win.Root.Visible = true

		if transitionMode == "ScalePop" then
			win.Root.Position = restPos
			win.Scale.Scale = 0.84
			TweenService:Create(
				win.Scale,
				TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1.0 }
			):Play()
		elseif transitionMode == "SlideUp" then
			win.Scale.Scale = 1.0
			win.Root.Position = UDim2.fromScale(0.5, 0.70)
			TweenService:Create(
				win.Root,
				TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Position = restPos }
			):Play()
		elseif transitionMode == "VerticalSlit" then
			win.Scale.Scale = 1.0
			local hScale = if targetSize.Y.Scale > 0 then targetSize.Y.Scale else 0.56
			LivingUIMotion.OpenVerticalSlit(win.Root, hScale)
		else
			win.Root.Position = restPos
			win.Scale.Scale = 1.0
		end

		if props.OnOpened then
			props.OnOpened(context)
		end
	end

	local function closeInternal()
		if not isOpen then
			return
		end
		isOpen = false
		transitionToken += 1
		local myToken = transitionToken
		UIComponents.HideHoverTooltip()
		if props.OnClosed then
			props.OnClosed()
		end

		if transitionMode == "ScalePop" then
			local tw = TweenService:Create(
				win.Scale,
				TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Scale = 0.93 }
			)
			tw.Completed:Once(function()
				if transitionToken == myToken and not isOpen and win.Root.Parent then
					win.Root.Visible = false
					win.Scale.Scale = 1.0
				end
			end)
			tw:Play()
		elseif transitionMode == "SlideUp" then
			local tw = TweenService:Create(
				win.Root,
				TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.fromScale(0.5, 0.72) }
			)
			tw.Completed:Once(function()
				if transitionToken == myToken and not isOpen and win.Root.Parent then
					win.Root.Visible = false
					win.Root.Position = restPos
				end
			end)
			tw:Play()
		elseif transitionMode == "VerticalSlit" then
			LivingUIMotion.CloseVerticalSlit(win.Root, function()
				if transitionToken == myToken and not isOpen and win.Root.Parent then
					win.Root.Size = targetSize
					win.Root.ClipsDescendants = false
				end
			end)
		else
			win.Root.Visible = false
		end
	end

	UIComponents.RegisterModal(props.ModalId, {
		Open = openInternal,
		Close = closeInternal,
		BlurSize = props.BlurSize or (if props.GlowTheme == "Station" then 22 else 18),
		IsOpen = function()
			return isOpen
		end,
	})

	return {
		RootWrapper = win.Root,
		ModalBody = win.Root,
		ContentArea = win.Content,
		TopBarSlot = win.TopBarSlot,
		TitleLabel = win.TitleLabel,
		CloseButton = win.CloseBtn,
		WindowHandle = win,
		Open = function(context: any?)
			UIComponents.OpenModal(props.ModalId, context)
		end,
		Close = function()
			UIComponents.CloseModal(props.ModalId)
		end,
		IsOpen = function()
			return isOpen
		end,
		SetTitle = function(newTitle: string)
			win.TitleLabel.Text = newTitle
		end,
	}
end

-- ============================================================================
-- 7. CONFIRMATION DIALOG (SAFE SELL / SALVAGE GUARD ON POPUP LAYER)
-- ============================================================================
local activeConfirmOverlay: TextButton? = nil

function UIComponents.ShowConfirmDialog(cfg: ConfirmDialogConfig)
	if activeConfirmOverlay and activeConfirmOverlay.Parent then
		activeConfirmOverlay:Destroy()
		activeConfirmOverlay = nil
	end

	local popupLayerInst = UIComponents.GetPopupLayer()
	local accent = cfg.AccentColor or AnimeTheme.Colors.ActionOrange.Light

	local overlay = Instance.new("TextButton")
	overlay.Name = "ConfirmDialogOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = UITheme.Palette.Surfaces.Void
	overlay.BackgroundTransparency = 0.42
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.Active = true
	overlay.Modal = false
	overlay.ZIndex = 120
	overlay.Parent = popupLayerInst
	activeConfirmOverlay = overlay

	local card = Instance.new("Frame")
	card.Name = "ConfirmCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(412, 212)
	card.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	card.BackgroundTransparency = 0.05
	card.BorderSizePixel = 0
	card.ZIndex = 122
	card.Parent = overlay
	AnimeTheme.AddCorner(card, UDim.new(0, 14))
	AnimeTheme.AddGradient(card, UITheme.Palette.Surfaces.Panel, UITheme.Palette.Surfaces.Void, 90)
	AnimeTheme.AddGlassStroke(card, accent, 1, .32)
	AnimeTheme.AddRibbon(card, "Confirm", UDim2.fromOffset(-6,-33), 205, AnimeTheme.Colors.Store.Dark, 127)

	local scale = Instance.new("UIScale")
	scale.Scale = 0.84
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(20, 16)
	titleLbl.Size = UDim2.new(1, -40, 0, 28)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 20
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.Text = cfg.Title
	titleLbl.ZIndex = 124
	titleLbl.Parent = card
	AnimeTheme.ApplyTextConstraint(titleLbl, 13, 20)
	AnimeTheme.ApplyTextStroke(titleLbl, 2.2, Color3.new(0, 0, 0))

	local msgLbl = Instance.new("TextLabel")
	msgLbl.Position = UDim2.fromOffset(20, 52)
	msgLbl.Size = UDim2.new(1, -40, 0, 74)
	msgLbl.BackgroundTransparency = 1
	msgLbl.Font = Enum.Font.BuilderSansMedium
	msgLbl.TextSize = 14
	msgLbl.TextWrapped = true
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextYAlignment = Enum.TextYAlignment.Top
	msgLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	msgLbl.Text = cfg.Message
	msgLbl.ZIndex = 124
	msgLbl.Parent = card
	AnimeTheme.ApplyTextConstraint(msgLbl, 11, 14)

	local function closeDialog()
		if overlay.Parent then
			overlay:Destroy()
		end
		if activeConfirmOverlay == overlay then
			activeConfirmOverlay = nil
		end
	end

	AnimeTheme.CreateJuicyButton({
		Parent = card,
		Name = "CancelBtn",
		Position = UDim2.new(0, 20, 1, -56),
		Size = UDim2.new(0.5, -26, 0, 40),
		Text = cfg.CancelText or "Cancel",
		TextSize = 15,
		LightColor = AnimeTheme.Colors.ActionSlate.Light,
		DarkColor = AnimeTheme.Colors.ActionSlate.Dark,
		ZIndex = 124,
		OnClick = closeDialog,
	})

	AnimeTheme.CreateJuicyButton({
		Parent = card,
		Name = "ConfirmBtn",
		Position = UDim2.new(0.5, 6, 1, -56),
		Size = UDim2.new(0.5, -26, 0, 40),
		Text = cfg.ConfirmText or "Confirm",
		TextSize = 15,
		LightColor = AnimeTheme.Colors.ActionRed.Light,
		DarkColor = AnimeTheme.Colors.ActionRed.Dark,
		SparkOnClick = true,
		ZIndex = 124,
		OnClick = function()
			closeDialog()
			cfg.OnConfirm()
		end,
	})
end

-- ============================================================================
-- 8. NEON TOAST NOTIFICATION (ZINDEX 130, 2.4S SLIDE-IN/OUT)
-- ============================================================================
type ActiveToastEntry = {
	Key: string,
	Frame: Frame,
	Stroke: UIStroke,
	Label: TextLabel,
	Scale: UIScale,
	ExpireAt: number,
	Token: number,
	Fading: boolean,
}

local TOAST_DURATION_SECONDS = 2.4
local MAX_ACTIVE_TOASTS = 2
local activeToasts: { ActiveToastEntry } = {}
local toastOrderCounter = 0

local function removeToastEntry(entry: ActiveToastEntry)
	local idx = table.find(activeToasts, entry)
	if idx then
		table.remove(activeToasts, idx)
	end
	if entry.Frame.Parent then
		entry.Frame:Destroy()
	end
end

local function scheduleToastExpiry(entry: ActiveToastEntry)
	entry.Token += 1
	local myToken = entry.Token
	local waitSec = math.max(0.05, entry.ExpireAt - os.clock())
	task.delay(waitSec, function()
		if entry.Token ~= myToken or not entry.Frame.Parent then
			return
		end
		local remaining = entry.ExpireAt - os.clock()
		if remaining > 0.02 then
			scheduleToastExpiry(entry)
			return
		end
		entry.Fading = true
		local fadeInfo = TweenInfo.new(0.22)
		TweenService:Create(entry.Frame, fadeInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(entry.Label, fadeInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(entry.Stroke, fadeInfo, { Transparency = 1 }):Play()
		task.delay(0.24, function()
			if entry.Token == myToken then
				removeToastEntry(entry)
			end
		end)
	end)
end

function UIComponents.ShowToast(message: string, kind: string?)
	UIComponents.GetRootGui()
	local container = toastLayer
	if not container then
		return
	end

	for i = #activeToasts, 1, -1 do
		if not activeToasts[i].Frame.Parent then
			table.remove(activeToasts, i)
		end
	end

	local lower = string.lower(kind or "info")
	local key = lower .. "|" .. string.gsub(message, "%d+", "#")

	for _, existing in ipairs(activeToasts) do
		if existing.Key == key then
			existing.Label.Text = message
			existing.Fading = false
			existing.Frame.BackgroundTransparency = 0.12
			existing.Label.TextTransparency = 0
			existing.Stroke.Transparency = 0.1
			existing.ExpireAt = os.clock() + TOAST_DURATION_SECONDS
			existing.Scale.Scale = 1.06
			TweenService:Create(existing.Scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 1.0,
			}):Play()
			scheduleToastExpiry(existing)
			return
		end
	end

	while #activeToasts >= MAX_ACTIVE_TOASTS do
		local oldest = table.remove(activeToasts, 1)
		if oldest then
			oldest.Token += 1
			if oldest.Frame.Parent then
				oldest.Frame:Destroy()
			end
		end
	end

	local tintColor = AnimeTheme.Colors.TextCyan
	if string.find(lower, "success") then
		tintColor = AnimeTheme.Colors.TextGreen
	elseif string.find(lower, "err") then
		tintColor = AnimeTheme.Colors.TextRed
	elseif string.find(lower, "warn") then
		tintColor = AnimeTheme.Colors.TextGold
	end

	toastOrderCounter += 1

	local pill = Instance.new("Frame")
	pill.Name = "ToastPill"
	pill.LayoutOrder = toastOrderCounter
	pill.Size = UDim2.fromOffset(0, 40)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	pill.BackgroundTransparency = 0.06
	pill.BorderSizePixel = 0
	pill.Active = false
	pill.ZIndex = 131
	pill.Parent = container
	AnimeTheme.AddCorner(pill, UDim.new(0, 10))
	AnimeTheme.AddGradient(pill, UITheme.Palette.Surfaces.Panel, UITheme.Palette.Surfaces.Void, 90)
	local stroke, _toastGrad = AnimeTheme.AddNeonStroke(
		pill,
		tintColor,
		tintColor:Lerp(Color3.new(1, 1, 1), 0.35),
		1.8,
		60
	)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(0, 38)
	sizeConstraint.MaxSize = Vector2.new(540, 38)
	sizeConstraint.Parent = pill

	local textWrap = Instance.new("Frame")
	textWrap.Name = "TextWrap"
	textWrap.Size = UDim2.fromScale(0, 1)
	textWrap.AutomaticSize = Enum.AutomaticSize.X
	textWrap.BackgroundTransparency = 1
	textWrap.ZIndex = 132
	textWrap.Parent = pill

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 22)
	pad.PaddingRight = UDim.new(0, 22)
	pad.Parent = textWrap

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0, 1)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Primary
	lbl.Text = message
	lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	lbl.TextSize = 15
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = 132
	lbl.Parent = textWrap

	local lblConstraint = Instance.new("UISizeConstraint")
	lblConstraint.MaxSize = Vector2.new(492, 38)
	lblConstraint.Parent = lbl

	AnimeTheme.ApplyTextStroke(lbl, 2.0, Color3.new(0, 0, 0))

	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = pill
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	local entry: ActiveToastEntry = {
		Key = key,
		Frame = pill,
		Stroke = stroke,
		Label = lbl,
		Scale = scale,
		ExpireAt = os.clock() + TOAST_DURATION_SECONDS,
		Token = 0,
		Fading = false,
	}
	table.insert(activeToasts, entry)
	scheduleToastExpiry(entry)
end

return UIComponents
