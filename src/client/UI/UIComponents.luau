--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AnimeIcons = require(script.Parent.AnimeIcons)
local AnimeTheme = require(script.Parent.AnimeTheme)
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

export type ModalShellProps = {
	ModalId: string,
	Title: string,
	GlowTheme: UITheme.GlowThemeName,
	HeaderStyle: HeaderBannerStyle?,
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

local hudScale: UIScale? = nil
local modalScale: UIScale? = nil
local popupScale: UIScale? = nil
local currencyScale: UIScale? = nil
local toastScale: UIScale? = nil
local viewportConn: RBXScriptConnection? = nil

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
	return math.clamp(s, 0.50, 1.60)
end

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end

	local modalS = computeSpecScale(vp)
	local hudS = math.clamp(math.min(vp.X / 1280, vp.Y / 760) * 1.02, 0.58, 1.12)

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

	local gui = Instance.new("ScreenGui")
	gui.Name = "SimulatorUIRoot"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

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
	dim.BackgroundColor3 = Color3.fromHex("#04060A")
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.Active = true
	dim.Modal = false
	dim.Visible = false
	dim.ZIndex = 35
	dim.Parent = gui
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

	rootScreenGui = gui
	updateResponsiveScale()

	if viewportConn then
		viewportConn:Disconnect()
	end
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

	return gui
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

local rainbowGradients: { UIGradient } = {}
local rainbowLoopRunning = false

function UIComponents.AttachRainbowGradient(target: Instance): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Color = UITheme.RainbowSequence
	grad.Rotation = 15
	grad.Parent = target
	table.insert(rainbowGradients, grad)

	if not rainbowLoopRunning then
		rainbowLoopRunning = true
		RunService.RenderStepped:Connect(function(dt: number)
			for i = #rainbowGradients, 1, -1 do
				local g = rainbowGradients[i]
				if not g.Parent then
					table.remove(rainbowGradients, i)
				else
					g.Rotation = (g.Rotation + dt * 95) % 360
				end
			end
		end)
	end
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
	closeBtn.Position = UDim2.new(1, 2, 0, -2)
	closeBtn.Size = UDim2.fromOffset(42, 42)
	closeBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	closeBtn.BackgroundTransparency = 0.02
	closeBtn.BorderSizePixel = 0
	closeBtn.AutoButtonColor = false
	closeBtn.Text = ""
	closeBtn.ZIndex = 96
	closeBtn.Parent = parent
	AnimeTheme.AddCorner(closeBtn, UDim.new(0.5, 0))
	AnimeTheme.AddGradient(closeBtn, AnimeTheme.Colors.ActionRed.Light, AnimeTheme.Colors.ActionRed.Dark, 90)
	local closeStroke = AnimeTheme.AddGlassStroke(closeBtn, Color3.fromHex("#FCA5A5"), 2.2, 0.1)

	local xLbl = Instance.new("TextLabel")
	xLbl.Name = "XLabel"
	xLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	xLbl.Position = UDim2.fromScale(0.5, 0.49)
	xLbl.Size = UDim2.fromScale(0.68, 0.68)
	xLbl.BackgroundTransparency = 1
	xLbl.Font = Enum.Font.FredokaOne
	xLbl.Text = "X"
	xLbl.TextSize = 20
	xLbl.TextXAlignment = Enum.TextXAlignment.Center
	xLbl.TextYAlignment = Enum.TextYAlignment.Center
	xLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	xLbl.ZIndex = 98
	xLbl.Parent = closeBtn
	AnimeTheme.ApplyTextConstraint(xLbl, 14, 22)
	AnimeTheme.ApplyTextStroke(xLbl, 2.0)

	AnimeTheme.AttachInteractiveButton(closeBtn, {
		ScaleTarget = closeBtn,
		Stroke = closeStroke,
		HoverScale = 1.04,
		PressScale = 0.92,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0.5, 0),
	})
	closeBtn.MouseButton1Click:Connect(onActivated)
	return closeBtn
end

function UIComponents.CreateGlossyButton(props: GlossyButtonProps): GlossyButtonHandle
	local presetName: UITheme.ButtonPresetName = props.Preset or "Green"
	local preset = UITheme.ButtonPresets[presetName] or UITheme.ButtonPresets.Green

	local btn = Instance.new("TextButton")
	btn.Name = props.Name or "JuicyButton"
	btn.Size = props.Size or UDim2.fromOffset(120, 40)
	btn.Position = props.Position or UDim2.fromScale(0, 0)
	btn.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	btn.LayoutOrder = props.LayoutOrder or 0
	btn.BackgroundTransparency = 1
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = props.ZIndex or 52
	if props.Parent then
		btn.Parent = props.Parent
	end

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.BackgroundTransparency = 0.04
	face.BorderSizePixel = 0
	face.ZIndex = btn.ZIndex + 1
	face.Parent = btn
	AnimeTheme.AddCorner(face, props.CornerRadius or UDim.new(0.14, 0))

	local grad = Instance.new("UIGradient")
	grad.Name = "ArtGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(preset.Top, preset.Bottom)
	grad.Parent = face

	local stroke = AnimeTheme.AddGlassStroke(face, preset.Stroke, 1.5, 0.25)

	local textLeft = 6
	local textSub = -12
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
		textLeft = 30
		textSub = -38
	end

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, textSub, 1, -4)
	label.Position = UDim2.fromOffset(textLeft, 2)
	label.BackgroundTransparency = 1
	label.Font = UITheme.Fonts.Primary
	label.Text = props.Text
	label.TextColor3 = preset.TextColor
	label.TextSize = props.TextSize or 16
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = btn.ZIndex + 4
	label.Parent = face
	AnimeTheme.ApplyTextConstraint(label, 9, props.TextSize or 16)
	AnimeTheme.ApplyTextStroke(label, 1.8)

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconObj,
		HoverScale = 1.02,
		PressScale = 0.94,
		EnableGlowSweep = true,
		SweepCorner = props.CornerRadius or UDim.new(0.14, 0),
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
		stroke.Color = p.Stroke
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
			label.Text = newText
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
local modalBlurEffect: BlurEffect? = nil
local registeredModals: { [string]: ModalControllerEntry } = {}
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

function UIComponents.SetModalBlurActive(isOpen: boolean)
	UIComponents.GetRootGui()
	local blur = getOrCreateBlur()
	TweenService:Create(blur, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = if isOpen then 10 else 0,
	}):Play()

	local dim = backdropDim
	if dim then
		if isOpen then
			dim.Visible = true
			TweenService:Create(dim, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
				BackgroundTransparency = 0.45,
			}):Play()
		else
			TweenService:Create(dim, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
				BackgroundTransparency = 1,
			}):Play()
			task.delay(0.17, function()
				if activeModalId == nil and dim.Parent then
					dim.Visible = false
				end
			end)
		end
	end
end

function UIComponents.RegisterModal(modalId: string, entry: ModalControllerEntry)
	registeredModals[modalId] = entry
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
	local target = registeredModals[modalId]
	if not target then
		return
	end

	for id, entry in pairs(registeredModals) do
		if id ~= modalId and entry.IsOpen() then
			entry.Close()
		end
	end

	activeModalId = modalId
	UIComponents.SetModalBlurActive(true)
	target.Open(context)
	notifyModalStateListeners(modalId)
end

function UIComponents.CloseModal(modalId: string)
	local target = registeredModals[modalId]
	if not target then
		return
	end
	if target.IsOpen() then
		target.Close()
	end
	if activeModalId == modalId then
		activeModalId = nil
		UIComponents.SetModalBlurActive(false)
		notifyModalStateListeners(nil)
	end
end

function UIComponents.ToggleModal(modalId: string, context: any?)
	if activeModalId == modalId then
		UIComponents.CloseModal(modalId)
	else
		UIComponents.OpenModal(modalId, context)
	end
end

function UIComponents.CloseAllModals()
	for _, entry in pairs(registeredModals) do
		if entry.IsOpen() then
			entry.Close()
		end
	end
	activeModalId = nil
	UIComponents.SetModalBlurActive(false)
	notifyModalStateListeners(nil)
end

-- ============================================================================
-- 6. OBSIDIAN DARK-NEON MODAL SHELL FACTORY (RIBBON HEADER + FLAME X)
-- ============================================================================
function UIComponents.CreateModalShell(props: ModalShellProps): ModalShellHandle
	local layer = UIComponents.GetModalLayer()
	local accent = (UITheme.WindowAccents :: { [string]: AnimeTheme.AccentTheme })[props.GlowTheme]
		or AnimeTheme.Colors.Units

	local win = AnimeTheme.CreateModalWindow({
		Parent = layer,
		Name = props.ModalId .. "Modal",
		Title = props.Title,
		AccentNeon = accent.Neon,
		AccentLight = accent.Light,
		AccentDark = accent.Dark,
		Size = props.Size or UDim2.fromOffset(820, 485),
		OnClose = function()
			UIComponents.CloseModal(props.ModalId)
		end,
	})

	local isOpen = false

	local function openInternal(context: any?)
		isOpen = true
		win.Root.Visible = true
		win.Scale.Scale = 0.90
		TweenService:Create(
			win.Scale,
			TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1.0 }
		):Play()
		if props.OnOpened then
			props.OnOpened(context)
		end
	end

	local function closeInternal()
		if not isOpen then
			return
		end
		isOpen = false
		win.Root.Visible = false
		if props.OnClosed then
			props.OnClosed()
		end
	end

	UIComponents.RegisterModal(props.ModalId, {
		Open = openInternal,
		Close = closeInternal,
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
	overlay.BackgroundColor3 = Color3.fromHex("#04060A")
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
	card.Size = UDim2.fromOffset(404, 206)
	card.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.ZIndex = 122
	card.Parent = overlay
	AnimeTheme.AddCorner(card, UDim.new(0.05, 0))
	AnimeTheme.AddGradient(card, AnimeTheme.Colors.DeepSlate, AnimeTheme.Colors.ShellBg, 90)
	AnimeTheme.AddNeonStroke(card, accent, accent:Lerp(AnimeTheme.Colors.ShellBg, 0.35), 2.4)

	local scale = Instance.new("UIScale")
	scale.Scale = 0.90
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(20, 16)
	titleLbl.Size = UDim2.new(1, -40, 0, 26)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 20
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = accent
	titleLbl.Text = cfg.Title
	titleLbl.ZIndex = 124
	titleLbl.Parent = card
	AnimeTheme.ApplyTextConstraint(titleLbl, 13, 20)
	AnimeTheme.ApplyTextStroke(titleLbl, 2.0)

	local msgLbl = Instance.new("TextLabel")
	msgLbl.Position = UDim2.fromOffset(20, 50)
	msgLbl.Size = UDim2.new(1, -40, 0, 74)
	msgLbl.BackgroundTransparency = 1
	msgLbl.Font = Enum.Font.GothamBlack
	msgLbl.TextSize = 13
	msgLbl.TextWrapped = true
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextYAlignment = Enum.TextYAlignment.Top
	msgLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	msgLbl.Text = cfg.Message
	msgLbl.ZIndex = 124
	msgLbl.Parent = card
	AnimeTheme.ApplyTextConstraint(msgLbl, 10, 14)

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
	pill.Size = UDim2.fromOffset(0, 38)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	pill.BackgroundTransparency = 0.10
	pill.BorderSizePixel = 0
	pill.Active = false
	pill.ZIndex = 131
	pill.Parent = container
	AnimeTheme.AddCorner(pill, UDim.new(0.16, 0))
	AnimeTheme.AddGradient(pill, AnimeTheme.Colors.DeepSlate, AnimeTheme.Colors.ShellBg, 90)
	local stroke = AnimeTheme.AddGlassStroke(pill, tintColor, 2.0, 0.1)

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

	AnimeTheme.ApplyTextStroke(lbl, 1.8)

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
