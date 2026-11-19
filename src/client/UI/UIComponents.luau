--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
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
	OnActivated: (() -> ())?,
}

export type GlossyButtonHandle = {
	Button: TextButton,
	Label: TextLabel,
	Gradient: UIGradient,
	OuterStroke: UIStroke,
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
	HeaderStyle: HeaderBannerStyle,
	Size: UDim2?,
	OnOpened: ((context: any?) -> ())?,
	OnClosed: (() -> ())?,
}

export type ModalShellHandle = {
	RootWrapper: Frame,
	ModalBody: Frame,
	ContentArea: Frame,
	TitleLabel: TextLabel,
	CloseButton: TextButton,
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

local UIComponents = {}

-- ============================================================================
-- 1. ROOT SCREENGUI & RESPONSIVE PC/MOBILE UISCALE
-- ============================================================================
local rootScreenGui: ScreenGui? = nil
local hudLayer: Frame? = nil
local backdropDim: TextButton? = nil
local modalLayer: Frame? = nil
local popupLayer: Frame? = nil
local toastLayer: Frame? = nil
local hudScale: UIScale? = nil
local modalScale: UIScale? = nil
local popupScale: UIScale? = nil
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

local function createLayerScale(parent: Frame, name: string): UIScale
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Scale = 1
	scale.Parent = parent
	return scale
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

	local modalS = math.clamp(math.min(vp.X / 1080, vp.Y / 620), 0.66, 1.18)
	local hudS = math.clamp(math.min(vp.X / 1280, math.max(0.85, vp.Y / 650)), 0.82, 1.22)

	-- Full-screen layers use Size = 1 / scale from screen center so edge/center anchors stay aligned to true viewport bounds.
	applyFullLayerScale(hudLayer, hudScale, hudS)
	applyFullLayerScale(modalLayer, modalScale, modalS)
	applyFullLayerScale(popupLayer, popupScale, modalS)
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

	-- Remove any legacy ScreenGuis if present so old UI can never overlap
	for _, oldName in ipairs({ "CoreAndInventoryGui", "FeaturePanelsGui", "AutoBattlerCoreGui" }) do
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

	local dim = Instance.new("TextButton")
	dim.Name = "ModalBackdropDim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.fromRGB(6, 10, 18)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.Visible = false
	dim.ZIndex = 40
	dim.Parent = gui
	dim.Activated:Connect(function()
		UIComponents.CloseAllModals()
	end)
	backdropDim = dim

	local modals = Instance.new("Frame")
	modals.Name = "ModalLayer"
	modals.AnchorPoint = Vector2.new(0.5, 0.5)
	modals.Position = UDim2.fromScale(0.5, 0.5)
	modals.Size = UDim2.fromScale(1, 1)
	modals.BackgroundTransparency = 1
	modals.ZIndex = 50
	modals.Parent = gui
	modalLayer = modals
	modalScale = createLayerScale(modals, "ModalResponsiveScale")

	local popups = Instance.new("Frame")
	popups.Name = "PopupLayer"
	popups.AnchorPoint = Vector2.new(0.5, 0.5)
	popups.Position = UDim2.fromScale(0.5, 0.5)
	popups.Size = UDim2.fromScale(1, 1)
	popups.BackgroundTransparency = 1
	popups.ZIndex = 90
	popups.Parent = gui
	popupLayer = popups
	popupScale = createLayerScale(popups, "PopupResponsiveScale")

	local toasts = Instance.new("Frame")
	toasts.Name = "ToastLayer"
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.new(0.5, 0, 0.12, 0)
	toasts.Size = UDim2.fromOffset(480, 100)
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

-- ============================================================================
-- 2. CENTRAL CLIENT PROFILE STATE & SYNC BUS
-- ============================================================================
local currentProfile: Types.PlayerProfileData? = nil
local selectedUnitGUID: string? = nil
local profileListeners: { (Types.PlayerProfileData) -> () } = {}
local syncStarted = false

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

	task.spawn(function()
		local ok, initial = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RequestProfileSync):InvokeServer()
		end)
		if ok and type(initial) == "table" then
			UIComponents.SetProfile(initial :: Types.PlayerProfileData)
		end
	end)
end

-- ============================================================================
-- 3. NUMBER FORMATTING & ANIMATED RAINBOW HELPERS
-- ============================================================================
function UIComponents.FormatCommas(n: number): string
	local rounded = math.floor(math.max(0, n) + 0.5)
	local formatted = tostring(rounded)
	while true do
		local nextStr, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = nextStr
		if count == 0 then
			break
		end
	end
	return formatted
end

function UIComponents.FormatCompact(n: number): string
	local val = math.max(0, n)
	if val < 10000 then
		return UIComponents.FormatCommas(val)
	elseif val < 1000000 then
		local k = val / 1000
		if k >= 100 or math.abs(k - math.floor(k)) < 0.05 then
			return string.format("%dK", math.floor(k + 0.5))
		end
		return string.format("%.1fK", k)
	elseif val < 1000000000 then
		local m = val / 1000000
		if m >= 100 or math.abs(m - math.floor(m)) < 0.05 then
			return string.format("%dM", math.floor(m + 0.5))
		end
		return string.format("%.1fM", m)
	else
		return string.format("%.1fB", val / 1000000000)
	end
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
-- 4. TEXT STROKE, GLOSSY BUTTON, CLOSE BUTTON & BLUR MANAGER (SECTION 2.3)
-- ============================================================================
function UIComponents.ApplyTextStroke(
	textObj: TextLabel | TextButton | TextBox,
	thickness: number?,
	strokeColor: Color3?
): UIStroke
	local existing = textObj:FindFirstChildOfClass("UIStroke")
	if existing and existing.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
		existing.Thickness = thickness or UITheme.Stroke.BodyThickness
		existing.Color = strokeColor or UITheme.Stroke.TextDark
		return existing
	end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "TextOutline"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = strokeColor or UITheme.Stroke.TextDark
	stroke.Thickness = thickness or UITheme.Stroke.BodyThickness
	stroke.Parent = textObj
	return stroke
end

function UIComponents.CreateRecessedPanel(parent: Instance, size: UDim2, pos: UDim2, anchor: Vector2?): Frame
	local panel = Instance.new("Frame")
	panel.Name = "RecessedPanel"
	panel.Size = size
	panel.Position = pos
	panel.AnchorPoint = anchor or Vector2.new(0, 0)
	panel.BackgroundColor3 = UITheme.Colors.RecessedPanel
	panel.BorderSizePixel = 0
	panel.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.Recessed
	corner.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UITheme.Colors.RecessedBorder
	stroke.Thickness = 1.6
	stroke.Parent = panel

	return panel
end

-- 2.3.1 Mandatory 48px Circular Glossy Red Close Button at Top-Right
function UIComponents.CreateCloseButton(parent: Instance, onActivated: () -> ()): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = "CloseButton"
	btn.Size = UDim2.fromOffset(48, 48)
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.Position = UDim2.new(1, -8, 0, 8)
	btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = 65
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.Pill
	corner.Parent = btn

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 113, 113)), -- #F87171
		ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 28, 28)),   -- #B91C1C
	})
	grad.Parent = btn

	local outerStroke = Instance.new("UIStroke")
	outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerStroke.Color = Color3.fromRGB(17, 24, 39) -- #111827
	outerStroke.Thickness = 2.5
	outerStroke.Parent = btn

	local innerRing = Instance.new("Frame")
	innerRing.Name = "InnerHighlightRing"
	innerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRing.Position = UDim2.fromScale(0.5, 0.5)
	innerRing.Size = UDim2.new(1, -6, 1, -6)
	innerRing.BackgroundTransparency = 1
	innerRing.ZIndex = 66
	innerRing.Parent = btn

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UITheme.Corners.Pill
	innerCorner.Parent = innerRing

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Color = Color3.fromRGB(252, 165, 165) -- #FCA5A5
	innerStroke.Thickness = 1.6
	innerStroke.Transparency = 0.25
	innerStroke.Parent = innerRing

	local gloss = Instance.new("Frame")
	gloss.Name = "TopGloss"
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.new(0.5, 0, 0, 4)
	gloss.Size = UDim2.new(0.7, 0, 0.36, 0)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.76
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 66
	gloss.Parent = btn

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = UITheme.Corners.Pill
	glossCorner.Parent = gloss

	local xLabel = Instance.new("TextLabel")
	xLabel.Name = "XGlyph"
	xLabel.Size = UDim2.fromScale(1, 1)
	xLabel.BackgroundTransparency = 1
	xLabel.Font = UITheme.Fonts.Primary
	xLabel.Text = "X"
	xLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	xLabel.TextSize = 24
	xLabel.ZIndex = 67
	xLabel.Parent = btn
	UIComponents.ApplyTextStroke(xLabel, 2.4)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = btn

	local hoverIn = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	btn.MouseEnter:Connect(function()
		TweenService:Create(scale, hoverIn, { Scale = 1.08 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(scale, hoverIn, { Scale = 1.0 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(scale, hoverIn, { Scale = 0.92 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(scale, hoverIn, { Scale = 1.04 }):Play()
	end)
	btn.Activated:Connect(onActivated)

	return btn
end

-- 2.3.2 Mandatory 3D Glossy Button with Top Highlight Frame & Presets
function UIComponents.CreateGlossyButton(props: GlossyButtonProps): GlossyButtonHandle
	local presetName: UITheme.ButtonPresetName = props.Preset or "Green"
	local preset = UITheme.ButtonPresets[presetName] or UITheme.ButtonPresets.Green

	local btn = Instance.new("TextButton")
	btn.Name = props.Name or "GlossyButton"
	btn.Size = props.Size or UDim2.fromOffset(120, 42)
	btn.Position = props.Position or UDim2.fromScale(0, 0)
	btn.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	btn.LayoutOrder = props.LayoutOrder or 0
	btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = props.ZIndex or 5
	if props.Parent then
		btn.Parent = props.Parent
	end

	local cornerRadius = props.CornerRadius or UITheme.Corners.Button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = cornerRadius
	corner.Parent = btn

	local grad = Instance.new("UIGradient")
	grad.Parent = btn

	local outerStroke = Instance.new("UIStroke")
	outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerStroke.Thickness = 2.0
	outerStroke.Color = preset.Stroke
	outerStroke.Parent = btn

	local gloss = Instance.new("Frame")
	gloss.Name = "GlossHighlight"
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.new(0.5, 0, 0, 2)
	gloss.Size = UDim2.new(1, -6, 0.46, 0)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.85 -- 15% glossy highlight
	gloss.BorderSizePixel = 0
	gloss.ZIndex = btn.ZIndex + 1
	gloss.Parent = btn

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = cornerRadius
	glossCorner.Parent = gloss

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, -8, 1, 0)
	label.Position = UDim2.fromOffset(4, 0)
	label.BackgroundTransparency = 1
	label.Font = UITheme.Fonts.Primary
	label.Text = props.Text
	label.TextColor3 = preset.TextColor
	label.TextSize = props.TextSize or 18
	label.TextScaled = false
	label.ZIndex = btn.ZIndex + 2
	label.Parent = btn
	UIComponents.ApplyTextStroke(label, 2.2)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = btn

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
		outerStroke.Color = p.Stroke
		label.TextColor3 = p.TextColor
	end

	applyPresetVisual(presetName)

	local tweenFast = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	btn.MouseEnter:Connect(function()
		if isEnabled then
			TweenService:Create(scale, tweenFast, { Scale = 1.04 }):Play()
		end
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(scale, tweenFast, { Scale = 1.0 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		if isEnabled then
			TweenService:Create(scale, tweenFast, { Scale = 0.94 }):Play()
		end
	end)
	btn.MouseButton1Up:Connect(function()
		if isEnabled then
			TweenService:Create(scale, tweenFast, { Scale = 1.02 }):Play()
		end
	end)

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
		OuterStroke = outerStroke,
		Scale = scale,
		SetText = function(newText: string)
			label.Text = newText
		end,
		SetPreset = function(newPreset: UITheme.ButtonPresetName)
			presetName = newPreset
			applyPresetVisual(newPreset)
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

-- 2.3.3 Mandatory BlurEffect & Exclusive Modal Manager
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
	local targetSize = if isOpen then 16 else 0
	TweenService:Create(blur, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = targetSize,
	}):Play()

	if hudLayer then
		hudLayer.Visible = not isOpen
	end

	local dim = backdropDim
	if dim then
		if isOpen then
			dim.Visible = true
			TweenService:Create(dim, TweenInfo.new(0.18), { BackgroundTransparency = 0.45 }):Play()
		else
			local tw = TweenService:Create(dim, TweenInfo.new(0.15), { BackgroundTransparency = 1 })
			tw:Play()
			task.delay(0.16, function()
				if activeModalId == nil and dim.Parent then
					dim.Visible = false
				end
			end)
		end
	end
end

local function notifyModalListeners()
	for _, fn in ipairs(modalStateListeners) do
		task.spawn(fn, activeModalId)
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

function UIComponents.OpenModal(modalId: string, context: any?)
	local entry = registeredModals[modalId]
	if not entry then
		return
	end
	for id, other in pairs(registeredModals) do
		if id ~= modalId and other.IsOpen() then
			other.Close()
		end
	end
	activeModalId = modalId
	UIComponents.SetModalBlurActive(true)
	entry.Open(context)
	notifyModalListeners()
end

function UIComponents.CloseModal(modalId: string)
	local entry = registeredModals[modalId]
	if entry and entry.IsOpen() then
		entry.Close()
	end
	if activeModalId == modalId then
		activeModalId = nil
		UIComponents.SetModalBlurActive(false)
		notifyModalListeners()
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
	if activeModalId ~= nil then
		activeModalId = nil
		UIComponents.SetModalBlurActive(false)
		notifyModalListeners()
	end
end

-- ============================================================================
-- 5. SIMULATOR MODAL WINDOW FACTORY (MATCHING ALL 4 MOCKUP HEADERS & GLOWS)
-- ============================================================================
local function buildHeaderBanner(modalBody: Frame, title: string, style: HeaderBannerStyle): TextLabel
	if style == "SlantedRedLeft" then
		-- Matches UNITS screenshot: wide red-orange banner on top-left with 30-deg angled right edge
		local holder = Instance.new("Frame")
		holder.Name = "SlantedHeader"
		holder.Position = UDim2.new(0, -2, 0, -24)
		holder.Size = UDim2.fromOffset(310, 52)
		holder.BackgroundTransparency = 1
		holder.ZIndex = 60
		holder.Parent = modalBody

		local mainBar = Instance.new("Frame")
		mainBar.Size = UDim2.new(1, -26, 1, 0)
		mainBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		mainBar.BorderSizePixel = 0
		mainBar.ZIndex = 61
		mainBar.Parent = holder

		local barCorner = Instance.new("UICorner")
		barCorner.CornerRadius = UDim.new(0, 12)
		barCorner.Parent = mainBar

		local barGrad = Instance.new("UIGradient")
		barGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 38, 38)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(249, 115, 22)),
		})
		barGrad.Parent = mainBar

		local barStroke = Instance.new("UIStroke")
		barStroke.Color = Color3.fromRGB(17, 24, 39)
		barStroke.Thickness = 2.6
		barStroke.Parent = mainBar

		local slantWedge = Instance.new("Frame")
		slantWedge.AnchorPoint = Vector2.new(0.5, 0.5)
		slantWedge.Position = UDim2.new(1, -26, 0.52, 0)
		slantWedge.Size = UDim2.fromOffset(42, 46)
		slantWedge.Rotation = 26
		slantWedge.BackgroundColor3 = Color3.fromRGB(249, 115, 22)
		slantWedge.BorderSizePixel = 0
		slantWedge.ZIndex = 60
		slantWedge.Parent = holder

		local wedgeCorner = Instance.new("UICorner")
		wedgeCorner.CornerRadius = UDim.new(0, 8)
		wedgeCorner.Parent = slantWedge

		local wedgeStroke = Instance.new("UIStroke")
		wedgeStroke.Color = Color3.fromRGB(17, 24, 39)
		wedgeStroke.Thickness = 2.4
		wedgeStroke.Parent = slantWedge

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TitleLabel"
		lbl.Position = UDim2.fromOffset(22, 0)
		lbl.Size = UDim2.new(1, -40, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = title
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextSize = 32
		lbl.ZIndex = 62
		lbl.Parent = holder
		UIComponents.ApplyTextStroke(lbl, UITheme.Stroke.HeaderThickness)
		return lbl
	elseif style == "FloatingGold3D" then
		-- Matches STORE screenshot: floating oversized 3D Yellow->Orange title at top center
		local lbl = Instance.new("TextLabel")
		lbl.Name = "FloatingTitle"
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.new(0.5, 0, 0, 2)
		lbl.Size = UDim2.fromOffset(340, 62)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = title
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextSize = 46
		lbl.ZIndex = 62
		lbl.Parent = modalBody

		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(254, 240, 138)), -- #FEF08A
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(251, 191, 36)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(234, 88, 12)),   -- #EA580C
		})
		grad.Parent = lbl

		UIComponents.ApplyTextStroke(lbl, 4.0, UITheme.Stroke.TitleBannerBrown)
		return lbl
	elseif style == "HexagonOrange" then
		-- Matches INDEX screenshot: chamfered hexagonal dark-slate plaque with bright #F97316 border
		local plaque = Instance.new("Frame")
		plaque.Name = "HexHeader"
		plaque.AnchorPoint = Vector2.new(0.5, 0.5)
		plaque.Position = UDim2.new(0.5, 0, 0, 2)
		plaque.Size = UDim2.fromOffset(290, 50)
		plaque.BackgroundColor3 = Color3.fromRGB(30, 37, 54) -- #1E2536
		plaque.BorderSizePixel = 0
		plaque.ZIndex = 61
		plaque.Parent = modalBody

		local pCorner = Instance.new("UICorner")
		pCorner.CornerRadius = UDim.new(0, 12)
		pCorner.Parent = plaque

		local pStroke = Instance.new("UIStroke")
		pStroke.Color = Color3.fromRGB(249, 115, 22) -- #F97316
		pStroke.Thickness = 3.0
		pStroke.Parent = plaque

		for _, side in ipairs({ -1, 1 }) do
			local tip = Instance.new("Frame")
			tip.AnchorPoint = Vector2.new(0.5, 0.5)
			tip.Position = UDim2.new(if side < 0 then 0 else 1, side * 2, 0.5, 0)
			tip.Size = UDim2.fromOffset(32, 32)
			tip.Rotation = 45
			tip.BackgroundColor3 = Color3.fromRGB(30, 37, 54)
			tip.BorderSizePixel = 0
			tip.ZIndex = 60
			tip.Parent = plaque

			local tipCorner = Instance.new("UICorner")
			tipCorner.CornerRadius = UDim.new(0, 5)
			tipCorner.Parent = tip

			local tipStroke = Instance.new("UIStroke")
			tipStroke.Color = Color3.fromRGB(249, 115, 22)
			tipStroke.Thickness = 2.8
			tipStroke.Parent = tip
		end

		local innerMask = Instance.new("Frame")
		innerMask.Size = UDim2.new(1, -4, 1, -4)
		innerMask.Position = UDim2.fromOffset(2, 2)
		innerMask.BackgroundColor3 = Color3.fromRGB(30, 37, 54)
		innerMask.BorderSizePixel = 0
		innerMask.ZIndex = 61
		innerMask.Parent = plaque

		local maskCorner = Instance.new("UICorner")
		maskCorner.CornerRadius = UDim.new(0, 10)
		maskCorner.Parent = innerMask

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TitleLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = title
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextSize = 30
		lbl.ZIndex = 62
		lbl.Parent = plaque
		UIComponents.ApplyTextStroke(lbl, UITheme.Stroke.HeaderThickness)
		return lbl
	elseif style == "TrapezoidGold" then
		-- Matches ACHIEVEMENTS screenshot: wide brushed gold trapezoid banner at top center
		local banner = Instance.new("Frame")
		banner.Name = "GoldTrapezoidHeader"
		banner.AnchorPoint = Vector2.new(0.5, 0.5)
		banner.Position = UDim2.new(0.5, 0, 0, 6)
		banner.Size = UDim2.fromOffset(410, 54)
		banner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		banner.BorderSizePixel = 0
		banner.ZIndex = 61
		banner.Parent = modalBody

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 10)
		bCorner.Parent = banner

		local bGrad = Instance.new("UIGradient")
		bGrad.Rotation = 15
		bGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(146, 64, 14)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(217, 154, 38)),
			ColorSequenceKeypoint.new(1.0, Color3.fromRGB(120, 53, 15)),
		})
		bGrad.Parent = banner

		local bStroke = Instance.new("UIStroke")
		bStroke.Color = Color3.fromRGB(253, 224, 71)
		bStroke.Thickness = 2.4
		bStroke.Parent = banner

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TitleLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = title
		lbl.TextColor3 = Color3.fromRGB(254, 240, 138)
		lbl.TextSize = 33
		lbl.ZIndex = 62
		lbl.Parent = banner
		UIComponents.ApplyTextStroke(lbl, UITheme.Stroke.HeaderThickness, UITheme.Stroke.TitleBannerBrown)
		return lbl
	elseif style == "CrimsonGoldBanner" then
		for side = -1, 1, 2 do
			local ear = Instance.new("Frame")
			ear.Name = if side < 0 then "CrimsonBannerEarLeft" else "CrimsonBannerEarRight"
			ear.AnchorPoint = Vector2.new(0.5, 0.5)
			ear.Position = UDim2.new(0.5, side * 212, 0, 5)
			ear.Size = UDim2.fromOffset(26, 28)
			ear.Rotation = side * 14
			ear.BackgroundColor3 = Color3.fromRGB(145, 24, 24)
			ear.BorderSizePixel = 0
			ear.ZIndex = 60
			ear.Parent = modalBody

			local earCorner = Instance.new("UICorner")
			earCorner.CornerRadius = UDim.new(0, 6)
			earCorner.Parent = ear

			local earStroke = Instance.new("UIStroke")
			earStroke.Color = Color3.fromRGB(245, 190, 66)
			earStroke.Thickness = 2.2
			earStroke.Parent = ear
		end

		local banner = Instance.new("Frame")
		banner.Name = "CrimsonGoldBanner"
		banner.AnchorPoint = Vector2.new(0.5, 0.5)
		banner.Position = UDim2.new(0.5, 0, 0, 2)
		banner.Size = UDim2.fromOffset(430, 48)
		banner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		banner.BorderSizePixel = 0
		banner.ZIndex = 61
		banner.Parent = modalBody

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 12)
		c.Parent = banner

		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(Color3.fromRGB(185, 28, 28), Color3.fromRGB(127, 29, 29))
		g.Parent = banner

		local s = Instance.new("UIStroke")
		s.Color = Color3.fromRGB(245, 190, 66)
		s.Thickness = 2.6
		s.Parent = banner

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TitleLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = title
		lbl.TextColor3 = Color3.fromRGB(254, 240, 138)
		lbl.TextSize = 25
		lbl.ZIndex = 62
		lbl.Parent = banner
		UIComponents.ApplyTextStroke(lbl, 3.0, Color3.fromRGB(69, 26, 3))
		return lbl
	else
		local badge = Instance.new("Frame")
		badge.Name = "TopBadgeHeader"
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.new(0.5, 0, 0, 4)
		badge.Size = UDim2.fromOffset(330, 50)
		badge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		badge.BorderSizePixel = 0
		badge.ZIndex = 61
		badge.Parent = modalBody

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 12)
		c.Parent = badge

		local g = Instance.new("UIGradient")
		g.Rotation = 90
		if style == "SilverBadge" then
			g.Color = ColorSequence.new(Color3.fromRGB(100, 116, 139), Color3.fromRGB(30, 41, 59))
		else
			g.Color = ColorSequence.new(Color3.fromRGB(14, 165, 233), Color3.fromRGB(30, 58, 138))
		end
		g.Parent = badge

		local s = Instance.new("UIStroke")
		s.Color = if style == "SilverBadge" then Color3.fromRGB(226, 232, 240) else Color3.fromRGB(56, 189, 248)
		s.Thickness = 2.8
		s.Parent = badge

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TitleLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = title
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextSize = 30
		lbl.ZIndex = 62
		lbl.Parent = badge
		UIComponents.ApplyTextStroke(lbl, UITheme.Stroke.HeaderThickness)
		return lbl
	end
end

function UIComponents.CreateModalShell(props: ModalShellProps): ModalShellHandle
	local layer = UIComponents.GetModalLayer()
	local glowColor = UITheme.WindowGlows[props.GlowTheme] or UITheme.WindowGlows.Units

	local wrapper = Instance.new("Frame")
	wrapper.Name = props.ModalId .. "Modal"
	wrapper.AnchorPoint = Vector2.new(0.5, 0.5)
	wrapper.Position = UDim2.fromScale(0.52, 0.50)
	wrapper.Size = props.Size or UDim2.fromOffset(880, 520)
	wrapper.BackgroundTransparency = 1
	wrapper.Visible = false
	wrapper.ZIndex = 50
	wrapper.Parent = layer

	local popScale = Instance.new("UIScale")
	popScale.Scale = 0.85
	popScale.Parent = wrapper

	-- Native multi-ring Neon Outer Glow (zero external asset IDs needed!)
	for i, cfg in ipairs({
		{ Pad = 18, Trans = 0.86, Thick = 8 },
		{ Pad = 9, Trans = 0.68, Thick = 5 },
	}) do
		local halo = Instance.new("Frame")
		halo.Name = "OuterGlowHalo" .. tostring(i)
		halo.AnchorPoint = Vector2.new(0.5, 0.5)
		halo.Position = UDim2.fromScale(0.5, 0.5)
		halo.Size = UDim2.new(1, cfg.Pad, 1, cfg.Pad)
		halo.BackgroundTransparency = 1
		halo.ZIndex = 48
		halo.Parent = wrapper

		local hc = Instance.new("UICorner")
		hc.CornerRadius = UDim.new(0, 18 + math.floor(cfg.Pad / 2))
		hc.Parent = halo

		local hs = Instance.new("UIStroke")
		hs.Color = glowColor
		hs.Transparency = cfg.Trans
		hs.Thickness = cfg.Thick
		hs.Parent = halo
	end

	local body = Instance.new("Frame")
	body.Name = "ModalBody"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = UITheme.Colors.ModalBody
	body.BorderSizePixel = 0
	body.ZIndex = 50
	body.Active = true
	body.Parent = wrapper

	local bodyCorner = Instance.new("UICorner")
	bodyCorner.CornerRadius = UITheme.Corners.Modal
	bodyCorner.Parent = body

	local outerGlowStroke = Instance.new("UIStroke")
	outerGlowStroke.Name = "OuterGlowStroke"
	outerGlowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerGlowStroke.Color = glowColor
	outerGlowStroke.Thickness = 3.5
	outerGlowStroke.Parent = body

	local innerDarkBorder = Instance.new("Frame")
	innerDarkBorder.Name = "DoubleInnerBorder"
	innerDarkBorder.AnchorPoint = Vector2.new(0.5, 0.5)
	innerDarkBorder.Position = UDim2.fromScale(0.5, 0.5)
	innerDarkBorder.Size = UDim2.new(1, -8, 1, -8)
	innerDarkBorder.BackgroundTransparency = 1
	innerDarkBorder.ZIndex = 51
	innerDarkBorder.Parent = body

	local ic = Instance.new("UICorner")
	ic.CornerRadius = UDim.new(0, 14)
	ic.Parent = innerDarkBorder

	local is = Instance.new("UIStroke")
	is.Color = UITheme.Colors.ModalInnerDark
	is.Thickness = 3.0
	is.Parent = innerDarkBorder

	local topSheen = Instance.new("Frame")
	topSheen.Name = "TopInnerSheen"
	topSheen.Position = UDim2.fromOffset(10, 4)
	topSheen.Size = UDim2.new(1, -20, 0, 34)
	topSheen.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topSheen.BackgroundTransparency = 0.94
	topSheen.BorderSizePixel = 0
	topSheen.ZIndex = 51
	topSheen.Parent = body

	local sheenCorner = Instance.new("UICorner")
	sheenCorner.CornerRadius = UDim.new(0, 12)
	sheenCorner.Parent = topSheen

	local sheenGrad = Instance.new("UIGradient")
	sheenGrad.Rotation = 90
	sheenGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	sheenGrad.Parent = topSheen

	local titleLabel = buildHeaderBanner(wrapper, props.Title, props.HeaderStyle)

	local closeBtn = UIComponents.CreateCloseButton(wrapper, function()
		UIComponents.CloseModal(props.ModalId)
	end)

	local content = Instance.new("Frame")
	content.Name = "ContentArea"
	content.Position = UDim2.fromOffset(18, 36)
	content.Size = UDim2.new(1, -36, 1, -52)
	content.BackgroundTransparency = 1
	content.ZIndex = 52
	content.Parent = body

	local isOpen = false

	local function openInternal(context: any?)
		isOpen = true
		wrapper.Visible = true
		popScale.Scale = 0.85
		TweenService:Create(
			popScale,
			TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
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
		wrapper.Visible = false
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
		RootWrapper = wrapper,
		ModalBody = body,
		ContentArea = content,
		TitleLabel = titleLabel,
		CloseButton = closeBtn,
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
			titleLabel.Text = newTitle
		end,
	}
end

-- ============================================================================
-- 6. COMPACT TOP PILL TOAST (DEDUPLICATED, MAX 2 STACKED)
-- ============================================================================
type ActiveToastEntry = {
	Key: string,
	Frame: Frame,
	Label: TextLabel,
	Stroke: UIStroke,
	Scale: UIScale,
	ExpireAt: number,
	Token: number,
	Fading: boolean,
}

local TOAST_DURATION_SECONDS = 1.6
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
		local fadeInfo = TweenInfo.new(0.2)
		TweenService:Create(entry.Frame, fadeInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(entry.Label, fadeInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(entry.Stroke, fadeInfo, { Transparency = 1 }):Play()
		task.delay(0.22, function()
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

	-- Prune any destroyed toast references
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
			existing.Frame.BackgroundTransparency = 0.08
			existing.Label.TextTransparency = 0
			existing.Stroke.Transparency = 0
			existing.ExpireAt = os.clock() + TOAST_DURATION_SECONDS
			existing.Scale.Scale = 1.06
			TweenService:Create(existing.Scale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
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

	local strokeColor = Color3.fromRGB(56, 189, 248)
	if string.find(lower, "success") then
		strokeColor = Color3.fromRGB(74, 222, 128)
	elseif string.find(lower, "err") then
		strokeColor = Color3.fromRGB(248, 113, 113)
	elseif string.find(lower, "warn") then
		strokeColor = Color3.fromRGB(250, 204, 21)
	end

	toastOrderCounter += 1

	local pill = Instance.new("Frame")
	pill.Name = "ToastPill"
	pill.LayoutOrder = toastOrderCounter
	pill.Size = UDim2.fromOffset(0, 34)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	pill.BackgroundTransparency = 0.08
	pill.BorderSizePixel = 0
	pill.Active = false
	pill.ZIndex = 131
	pill.Parent = container

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(0, 34)
	sizeConstraint.MaxSize = Vector2.new(440, 34)
	sizeConstraint.Parent = pill

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = pill

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.Pill
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = strokeColor
	stroke.Thickness = 2
	stroke.Parent = pill

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(0, 0)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Primary
	lbl.Text = message
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 15
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = 132
	lbl.Parent = pill

	local lblConstraint = Instance.new("UISizeConstraint")
	lblConstraint.MaxSize = Vector2.new(404, 34)
	lblConstraint.Parent = lbl

	UIComponents.ApplyTextStroke(lbl, 1.8)

	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = pill
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	local entry: ActiveToastEntry = {
		Key = key,
		Frame = pill,
		Label = lbl,
		Stroke = stroke,
		Scale = scale,
		ExpireAt = os.clock() + TOAST_DURATION_SECONDS,
		Token = 0,
		Fading = false,
	}
	table.insert(activeToasts, entry)
	scheduleToastExpiry(entry)
end

return UIComponents
