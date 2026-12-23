--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UITheme = require(script.Parent.Parent.UITheme)
local UIComponents = require(script.Parent.Parent.UIComponents)

export type GlassPanelProps = {
	Name: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	BackgroundColor: Color3?,
	BackgroundTransparency: number?,
	BackgroundGradient: ColorSequence?,
	BackgroundGradientTransparency: NumberSequence?,
	BackgroundGradientRotation: number?,
	CornerRadius: UDim?,
	StrokeColor: Color3?,
	StrokeGradient: ColorSequence?,
	StrokeThickness: number?,
	StrokeTransparency: number?,
	ClipsDescendants: boolean?,
	ShowSheen: boolean?,
}

export type GlassPanelHandle = {
	Frame: Frame,
	Corner: UICorner,
	Stroke: UIStroke,
	StrokeGradient: UIGradient?,
	SetBorderColor: (color: Color3) -> (),
	SetBorderGradient: (sequence: ColorSequence?) -> (),
}

export type HoverScaleHandle = {
	Scale: UIScale,
	SetBaseStroke: (color: Color3, thickness: number?, transparency: number?) -> (),
	SetHoverStrokeColor: (color: Color3?) -> (),
	Destroy: () -> (),
}

export type RarityStrokeHandle = {
	Stroke: UIStroke,
	Gradient: UIGradient,
	SetRarity: (rarityOrColor: string | Color3, isSelected: boolean?, phaseDeg: number?, iridescent: boolean?) -> (),
}

export type RankedStatRowHandle = {
	Row: Frame,
	ValueLabel: TextLabel,
	RankBadge: Frame,
	RankLabel: TextLabel,
	SetStat: (valueText: string, rankLetter: string?) -> (),
}

export type GlassButtonProps = {
	Parent: Instance?,
	Name: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	Text: string,
	TextSize: number?,
	TextColor: Color3?,
	TextStrokeThickness: number?,
	TextStrokeColor: Color3?,
	FillColor: Color3?,
	FillGradient: ColorSequence?,
	BackgroundTransparency: number?,
	CornerRadius: UDim?,
	StrokeColor: Color3?,
	StrokeThickness: number?,
	StrokeTransparency: number?,
	HoverStrokeColor: Color3?,
	HoverOnlyStroke: boolean?,
	IconKey: string?,
	IconSize: number?,
	HoverScale: number?,
	Preset: UITheme.ButtonPresetName?,
	IsPrimaryCTA: boolean?,
	BoldItalic: boolean?,
	OnClick: (() -> ())?,
}

export type GlassButtonHandle = {
	Button: TextButton,
	Label: TextLabel,
	Stroke: UIStroke,
	Icon: ImageLabel?,
	SetText: (text: string) -> (),
	SetEnabled: (enabled: boolean) -> (),
	SetPreset: (preset: UITheme.ButtonPresetName) -> (),
	SetAccent: (
		fillColor: Color3,
		strokeColor: Color3?,
		fillGrad: ColorSequence?,
		strokeThickness: number?,
		strokeTransparency: number?,
		textColor: Color3?,
		bgTransparency: number?
	) -> (),
	SetIconKey: (artKey: string) -> (),
}

export type RarityPaletteEntry = {
	Main: Color3,
	Dark: Color3,
	PillBg: Color3,
	CardBg: Color3,
}

export type ProgressBarHandle = {
	Container: Frame,
	SetProgress: (ratio: number) -> (),
	SetFillColor: (color: Color3) -> (),
}

local GlassPrimitives = {}

local GLASS_BG = Color3.fromHex("#0B0B10")
local GLASS_ROW_BG = Color3.fromHex("#08080D")
local GLASS_BTN_BG = Color3.fromHex("#111118")
local SUBTLE_OBSIDIAN_STROKE = Color3.fromHex("#2D2D3A")
local MUTED_BORDER = Color3.fromHex("#3F3F46")
local STROKE_BLACK = Color3.fromHex("#000000")
local BTN_CONTOUR_DARK = Color3.fromHex("#080A10")
local DISABLED_FILL = Color3.fromHex("#111013")
local DISABLED_STROKE = Color3.fromHex("#3F3F46")

local SECRET_STROKE = Color3.fromHex("#DC2626")
local SECRET_VIGNETTE_TOP = Color3.fromHex("#450A0A")
local SECRET_VIGNETTE_BOT = Color3.fromHex("#120305")

local GACHA_RARITY_PALETTE: { [string]: RarityPaletteEntry } = {
	Common = {
		Main = Color3.fromHex("#CBD5E1"),
		Dark = Color3.fromHex("#475569"),
		PillBg = Color3.fromHex("#1E2430"),
		CardBg = Color3.fromHex("#0B0B10"),
	},
	Uncommon = {
		Main = Color3.fromHex("#4ADE80"),
		Dark = Color3.fromHex("#15803D"),
		PillBg = Color3.fromHex("#0C2617"),
		CardBg = Color3.fromHex("#07130C"),
	},
	Rare = {
		Main = Color3.fromHex("#60A5FA"),
		Dark = Color3.fromHex("#1D4ED8"),
		PillBg = Color3.fromHex("#0D1E3B"),
		CardBg = Color3.fromHex("#070E1E"),
	},
	Epic = {
		Main = Color3.fromHex("#A855F7"),
		Dark = Color3.fromHex("#6D28D9"),
		PillBg = Color3.fromHex("#200E36"),
		CardBg = Color3.fromHex("#10081C"),
	},
	Legendary = {
		Main = Color3.fromHex("#FACC15"),
		Dark = Color3.fromHex("#D97706"),
		PillBg = Color3.fromHex("#2C1D06"),
		CardBg = Color3.fromHex("#181006"),
	},
	Mythical = {
		Main = Color3.fromHex("#F43F5E"),
		Dark = Color3.fromHex("#9F1239"),
		PillBg = Color3.fromHex("#310A16"),
		CardBg = Color3.fromHex("#1A060E"),
	},
	Secret = {
		Main = SECRET_STROKE,
		Dark = SECRET_VIGNETTE_TOP,
		PillBg = Color3.fromHex("#3B0A0A"),
		CardBg = SECRET_VIGNETTE_BOT,
	},
	Craft = {
		Main = Color3.fromHex("#38BDF8"),
		Dark = Color3.fromHex("#0E7490"),
		PillBg = Color3.fromHex("#0A2230"),
		CardBg = Color3.fromHex("#08141E"),
	},
}

local hoverHandlesByStroke: { [UIStroke]: HoverScaleHandle } = setmetatable({}, { __mode = "k" }) :: any

function GlassPrimitives.ApplyTextStroke(obj: TextLabel | TextButton | TextBox, thickness: number?, color: Color3?): UIStroke
	return AnimeTheme.ApplyTextStroke(obj, thickness, color or STROKE_BLACK)
end

function GlassPrimitives.ApplyTextConstraint(obj: TextLabel | TextButton | TextBox, minSize: number?, maxSize: number?): UITextSizeConstraint
	return AnimeTheme.ApplyTextConstraint(obj, minSize, maxSize)
end

function GlassPrimitives.ApplyDropShadow(label: TextLabel, offsetY: number?, alpha: number?)
	local p = label.Parent
	if not p or label:GetAttribute("HasDropShadowBinding") then
		return
	end
	for _, ch in ipairs(p:GetChildren()) do
		if ch:IsA("UIListLayout") or ch:IsA("UIGridLayout") or ch:IsA("UIPageLayout") or ch:IsA("UITableLayout") then
			return
		end
	end

	label:SetAttribute("HasDropShadowBinding", true)
	local yOff = offsetY or 2
	local shadowTrans = if alpha ~= nil then alpha else 0.42

	local shadow = Instance.new("TextLabel")
	shadow.Name = label.Name .. "_DropShadow"
	shadow.AnchorPoint = label.AnchorPoint
	shadow.Position = UDim2.new(label.Position.X.Scale, label.Position.X.Offset, label.Position.Y.Scale, label.Position.Y.Offset + yOff)
	shadow.Size = label.Size
	shadow.BackgroundTransparency = 1
	shadow.Font = label.Font
	shadow.TextSize = label.TextSize
	shadow.TextScaled = label.TextScaled
	shadow.TextWrapped = label.TextWrapped
	shadow.TextTruncate = label.TextTruncate
	shadow.TextXAlignment = label.TextXAlignment
	shadow.TextYAlignment = label.TextYAlignment
	shadow.TextColor3 = Color3.fromRGB(5, 4, 10)
	shadow.TextTransparency = shadowTrans
	shadow.Text = label.Text
	shadow.Visible = label.Visible
	shadow.ZIndex = math.max(1, label.ZIndex - 1)

	local c = label:FindFirstChildOfClass("UITextSizeConstraint")
	if c then
		local sc = Instance.new("UITextSizeConstraint")
		sc.MinTextSize = c.MinTextSize
		sc.MaxTextSize = c.MaxTextSize
		sc.Parent = shadow
	end
	shadow.Parent = p

	local function sync()
		if not shadow.Parent then
			return
		end
		shadow.Text = label.Text
		shadow.Visible = label.Visible
		shadow.Position = UDim2.new(label.Position.X.Scale, label.Position.X.Offset, label.Position.Y.Scale, label.Position.Y.Offset + yOff)
		shadow.Size = label.Size
	end

	local c1 = label:GetPropertyChangedSignal("Text"):Connect(sync)
	local c2 = label:GetPropertyChangedSignal("Visible"):Connect(sync)
	local c3 = label:GetPropertyChangedSignal("Position"):Connect(sync)
	local c4 = label:GetPropertyChangedSignal("Size"):Connect(sync)
	label.Destroying:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
		c3:Disconnect()
		c4:Disconnect()
		if shadow and shadow.Parent then
			shadow:Destroy()
		end
	end)
end

function GlassPrimitives.StyleScrollFrame(scroll: ScrollingFrame)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Color3.fromRGB(168, 139, 250)
	scroll.ScrollBarImageTransparency = 0.55
	scroll.TopImage = ""
	scroll.MidImage = ""
	scroll.BottomImage = ""
end

function GlassPrimitives.GetRarityColors(rarity: string): RarityPaletteEntry
	return GACHA_RARITY_PALETTE[rarity] or GACHA_RARITY_PALETTE.Common
end

function GlassPrimitives.GetRarityColorSequence(rarityOrColor: string | Color3): (ColorSequence, Color3)
	if typeof(rarityOrColor) == "Color3" then
		local col = rarityOrColor :: Color3
		return ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.22), col:Lerp(GLASS_BG, 0.28)), col
	end

	local rarity = rarityOrColor :: string
	if rarity == "Secret" then
		return ColorSequence.new(SECRET_STROKE, SECRET_VIGNETTE_TOP), SECRET_STROKE
	elseif rarity == "Mythical" or rarity == "Craft" then
		local spec = GlassPrimitives.GetRarityColors(rarity)
		return UITheme.RainbowSequence, spec.Main
	end

	local spec = GlassPrimitives.GetRarityColors(rarity)
	return ColorSequence.new(spec.Main:Lerp(Color3.new(1, 1, 1), 0.16), spec.Dark), spec.Main
end

function GlassPrimitives.CreateRadialSpotlight(
	parent: Instance,
	color: Color3,
	zIndex: number?,
	_sizeScale: number?,
	_posYScale: number?
): Frame
	local z = zIndex or 48

	local spot = Instance.new("Frame")
	spot.Name = "RadialSpotlight"
	spot.AnchorPoint = Vector2.new(0.5, 0.5)
	spot.Position = UDim2.fromScale(0.5, 0.5)
	spot.Size = UDim2.fromScale(1, 1)
	spot.BackgroundColor3 = color
	spot.BackgroundTransparency = 0
	spot.BorderSizePixel = 0
	spot.Active = false
	spot.ZIndex = z
	spot.Parent = parent

	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 10)
	c1.Parent = spot

	local grad = Instance.new("UIGradient")
	grad.Name = "SoftGlowGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.20), color)
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.78),
		NumberSequenceKeypoint.new(0.45, 0.90),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	grad.Parent = spot

	return spot
end

function GlassPrimitives.SetRadialSpotlightColor(spot: Frame, color: Color3)
	spot.BackgroundColor3 = color
	local grad = spot:FindFirstChild("SoftGlowGradient")
	if grad and grad:IsA("UIGradient") then
		grad.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.20), color)
	end
end

function GlassPrimitives.ApplyMythicTitleGradient(label: TextLabel, isMythic: boolean, phaseDeg: number?)
	local existing = label:FindFirstChild("MythicTitleRainbow")
	if existing then
		existing:Destroy()
	end
	if isMythic then
		label.TextColor3 = Color3.new(1, 1, 1)
		local grad = Instance.new("UIGradient")
		grad.Name = "MythicTitleRainbow"
		grad.Rotation = 0
		grad.Parent = label
		LivingUIMotion.AttachMythicRainbow(grad, 54, phaseDeg or 0)
	end
end

function GlassPrimitives.CreateGlassPanel(parent: Instance?, props: GlassPanelProps?): GlassPanelHandle
	local cfg = props or ({} :: GlassPanelProps)
	local z = cfg.ZIndex or 45

	local frame = Instance.new("Frame")
	frame.Name = cfg.Name or "GlassPanel"
	frame.Size = cfg.Size or UDim2.fromOffset(240, 160)
	frame.Position = cfg.Position or UDim2.fromOffset(0, 0)
	frame.AnchorPoint = cfg.AnchorPoint or Vector2.new(0, 0)
	if cfg.LayoutOrder then
		frame.LayoutOrder = cfg.LayoutOrder
	end
	frame.BackgroundColor3 = if cfg.BackgroundGradient then Color3.new(1, 1, 1) else (cfg.BackgroundColor or GLASS_BG)
	frame.BackgroundTransparency = if cfg.BackgroundTransparency ~= nil then cfg.BackgroundTransparency else 0.08
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = if cfg.ClipsDescendants ~= nil then cfg.ClipsDescendants else false
	frame.ZIndex = z
	if parent then
		frame.Parent = parent
	end

	if cfg.BackgroundGradient or cfg.BackgroundGradientTransparency then
		local bgGrad = Instance.new("UIGradient")
		bgGrad.Name = "GlassFillGradient"
		bgGrad.Rotation = cfg.BackgroundGradientRotation or 90
		if cfg.BackgroundGradient then
			bgGrad.Color = cfg.BackgroundGradient
		end
		if cfg.BackgroundGradientTransparency then
			bgGrad.Transparency = cfg.BackgroundGradientTransparency
		end
		bgGrad.Parent = frame
	end

	local corner = Instance.new("UICorner")
	corner.CornerRadius = cfg.CornerRadius or UDim.new(0, 6)
	corner.Parent = frame

	local isLargePanel = (frame.Size.Y.Scale > 0) or (frame.Size.Y.Offset >= 96)
	if isLargePanel and not cfg.StrokeGradient then
		frame.BackgroundTransparency = 1
		AnimeIcons.CreateImage(frame, "Chrome_InnerCard", {
			Name = "ChromeFrameAI",
			Size = UDim2.fromScale(1, 1),
			UseSlice = true,
			ImageTransparency = 0.02,
			DropShadow = false,
			ZIndex = z,
		})
	end

	local strokeThick = if cfg.StrokeThickness ~= nil then cfg.StrokeThickness else 1.5
	local strokeTrans = if cfg.StrokeTransparency ~= nil then cfg.StrokeTransparency else 0.35
	local stroke = Instance.new("UIStroke")
	stroke.Name = "GlassStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = strokeThick
	stroke.Transparency = strokeTrans
	stroke.Color = cfg.StrokeColor or SUBTLE_OBSIDIAN_STROKE
	stroke.Enabled = (not isLargePanel or cfg.StrokeGradient ~= nil) and (strokeThick > 0.05 and strokeTrans < 0.98)
	stroke.Parent = frame

	local strokeGrad: UIGradient? = nil
	if cfg.StrokeGradient then
		local grad = Instance.new("UIGradient")
		grad.Name = "StrokeGradient"
		grad.Color = cfg.StrokeGradient
		grad.Rotation = 35
		grad.Parent = stroke
		strokeGrad = grad
	end

	if cfg.ShowSheen ~= false then
		local sheen = Instance.new("Frame")
		sheen.Name = "TopSheen"
		sheen.Size = UDim2.new(1, -16, 0, 1)
		sheen.Position = UDim2.fromOffset(8, 0)
		sheen.BackgroundColor3 = Color3.new(1, 1, 1)
		sheen.BackgroundTransparency = 0.86
		sheen.BorderSizePixel = 0
		sheen.ZIndex = z + 1
		sheen.Parent = frame
	end

	return {
		Frame = frame,
		Corner = corner,
		Stroke = stroke,
		StrokeGradient = strokeGrad,
		SetBorderColor = function(color: Color3)
			if strokeGrad then
				strokeGrad.Enabled = false
			end
			stroke.Color = color
			local h = hoverHandlesByStroke[stroke]
			if h then
				h.SetBaseStroke(color, stroke.Thickness, stroke.Transparency)
			end
		end,
		SetBorderGradient = function(sequence: ColorSequence?)
			if sequence then
				if not strokeGrad then
					local grad = Instance.new("UIGradient")
					grad.Name = "StrokeGradient"
					grad.Rotation = 35
					grad.Parent = stroke
					strokeGrad = grad
				end
				local g = strokeGrad :: UIGradient
				g.Color = sequence
				g.Enabled = true
				stroke.Color = Color3.new(1, 1, 1)
			elseif strokeGrad then
				strokeGrad.Enabled = false
			end
		end,
	}
end

function GlassPrimitives.AttachHoverScale(
	buttonOrFrame: GuiObject,
	stroke: UIStroke?,
	hoverScale: number?,
	hoverStrokeColor: Color3?,
	hoverOnlyStroke: boolean?
): HoverScaleHandle
	local targetScale = hoverScale or 1.04

	local existingScale = buttonOrFrame:FindFirstChildOfClass("UIScale")
	local scale: UIScale
	if existingScale then
		scale = existingScale
	else
		scale = Instance.new("UIScale")
		scale.Name = "GlassHoverScale"
		scale.Scale = 1
		scale.Parent = buttonOrFrame
	end

	local baseColor = if stroke then stroke.Color else SUBTLE_OBSIDIAN_STROKE
	local baseThickness = if stroke then stroke.Thickness else 0
	local baseTransparency = if stroke then stroke.Transparency else 1
	local baseEnabled = if stroke then stroke.Enabled else false
	local hoverOnly = hoverOnlyStroke == true
	local customHoverColor = hoverStrokeColor or Color3.new(1, 1, 1)
	local savedGradEnabled: boolean? = nil
	local hovered = false
	local pressed = false
	local activeTween: Tween? = nil
	local activeStrokeTween: Tween? = nil

	local function playScaleTween(toScale: number, duration: number)
		if activeTween then
			activeTween:Cancel()
		end
		local tw = TweenService:Create(
			scale,
			TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = toScale }
		)
		activeTween = tw
		tw:Play()
	end

	local function tweenStroke(toColor: Color3, toThickness: number, toTransparency: number, duration: number, onDone: (() -> ())?)
		if not stroke or not stroke.Parent then
			return
		end
		if activeStrokeTween then
			activeStrokeTween:Cancel()
			activeStrokeTween = nil
		end
		local tw = TweenService:Create(
			stroke,
			TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Color = toColor,
				Thickness = toThickness,
				Transparency = toTransparency,
			}
		)
		activeStrokeTween = tw
		if onDone then
			tw.Completed:Once(function(state)
				if state == Enum.PlaybackState.Completed then
					onDone()
				end
			end)
		end
		tw:Play()
	end

	local function restoreStrokeSmooth()
		if not stroke or not stroke.Parent then
			return
		end
		if hoverOnly then
			tweenStroke(baseColor, baseThickness, 1, 0.15, function()
				if not hovered and stroke and stroke.Parent then
					stroke.Enabled = false
					stroke.Transparency = baseTransparency
					local grad = stroke:FindFirstChildOfClass("UIGradient")
					if grad and savedGradEnabled ~= nil then
						grad.Enabled = savedGradEnabled
					end
					savedGradEnabled = nil
				end
			end)
		else
			local showStroke = baseEnabled and baseThickness > 0.05 and baseTransparency < 0.98
			tweenStroke(baseColor, baseThickness, if showStroke then baseTransparency else 1, 0.15, function()
				if not hovered and stroke and stroke.Parent then
					local grad = stroke:FindFirstChildOfClass("UIGradient")
					if grad and savedGradEnabled ~= nil then
						grad.Enabled = savedGradEnabled
					end
					savedGradEnabled = nil
					stroke.Enabled = showStroke
				end
			end)
		end
	end

	local conns: { RBXScriptConnection } = {}

	table.insert(
		conns,
		buttonOrFrame.MouseEnter:Connect(function()
			if buttonOrFrame:IsA("GuiButton") and not buttonOrFrame.Active then
				return
			end
			hovered = true
			if not pressed then
				playScaleTween(targetScale, 0.13)
			end
			if stroke and stroke.Parent then
				local grad = stroke:FindFirstChildOfClass("UIGradient")
				if grad then
					savedGradEnabled = grad.Enabled
					grad.Enabled = false
				else
					savedGradEnabled = nil
				end
				stroke.Enabled = true
				tweenStroke(customHoverColor, math.max(2.0, baseThickness + 0.5), 0.02, 0.13)
			end
		end)
	)

	table.insert(
		conns,
		buttonOrFrame.MouseLeave:Connect(function()
			hovered = false
			pressed = false
			playScaleTween(1.0, 0.15)
			restoreStrokeSmooth()
		end)
	)

	if buttonOrFrame:IsA("GuiButton") then
		table.insert(
			conns,
			buttonOrFrame.MouseButton1Down:Connect(function()
				if not buttonOrFrame.Active then
					return
				end
				pressed = true
				playScaleTween(0.95, 0.07)
			end)
		)
		table.insert(
			conns,
			buttonOrFrame.MouseButton1Up:Connect(function()
				if not pressed then
					return
				end
				pressed = false
				playScaleTween(if hovered then targetScale else 1.0, 0.10)
			end)
		)
	end

	local handle: HoverScaleHandle = {
		Scale = scale,
		SetBaseStroke = function(color: Color3, thickness: number?, transparency: number?)
			baseColor = color
			if thickness ~= nil then
				baseThickness = thickness
			end
			if transparency ~= nil then
				baseTransparency = transparency
			end
			baseEnabled = (not hoverOnly) and baseThickness > 0.05 and baseTransparency < 0.98
			if stroke and stroke.Parent then
				if hovered then
					local grad = stroke:FindFirstChildOfClass("UIGradient")
					if grad then
						savedGradEnabled = grad.Enabled
						grad.Enabled = false
					end
					stroke.Enabled = true
					stroke.Color = Color3.new(1, 1, 1)
					stroke.Thickness = 2.0
					stroke.Transparency = 0
				elseif hoverOnly then
					stroke.Enabled = false
					stroke.Color = baseColor
					stroke.Thickness = baseThickness
					stroke.Transparency = baseTransparency
				else
					stroke.Color = baseColor
					stroke.Thickness = baseThickness
					stroke.Transparency = baseTransparency
					stroke.Enabled = baseEnabled
				end
			end
		end,
		SetHoverStrokeColor = function(color: Color3?)
			customHoverColor = color or Color3.new(1, 1, 1)
		end,
		Destroy = function()
			if activeTween then
				activeTween:Cancel()
			end
			for _, c in ipairs(conns) do
				c:Disconnect()
			end
			table.clear(conns)
			if stroke then
				hoverHandlesByStroke[stroke] = nil
			end
		end,
	}

	if stroke then
		hoverHandlesByStroke[stroke] = handle
	end

	buttonOrFrame.Destroying:Connect(function()
		handle.Destroy()
	end)

	return handle
end

local function syncSecretVignette(target: Instance, isSecret: boolean)
	local existing = target:FindFirstChild("SecretCrimsonVignette")
	if not isSecret then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing or not target:IsA("GuiObject") then
		return
	end

	local vig = Instance.new("Frame")
	vig.Name = "SecretCrimsonVignette"
	vig.Size = UDim2.fromScale(1, 1)
	vig.BackgroundColor3 = Color3.new(1, 1, 1)
	vig.BackgroundTransparency = 0.08
	vig.BorderSizePixel = 0
	vig.Active = false
	vig.ZIndex = target.ZIndex
	vig.Parent = target

	local corner = target:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = vig
	end

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(SECRET_VIGNETTE_TOP, SECRET_VIGNETTE_BOT)
	grad.Parent = vig
end

function GlassPrimitives.CreateRarityCardStroke(
	target: Instance,
	rarityOrColor: string | Color3,
	thickness: number?,
	phaseDeg: number?,
	iridescent: boolean?
): RarityStrokeHandle
	local baseThick = thickness or 1.6
	local currentPhase = phaseDeg or 0
	local currentIridescent = iridescent == true

	local stroke = Instance.new("UIStroke")
	stroke.Name = "RarityCardStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = baseThick
	stroke.Transparency = 0.08
	stroke.Parent = target

	local activeGrad: UIGradient = Instance.new("UIGradient")
	activeGrad.Name = "RarityGradient"
	activeGrad.Rotation = 90
	activeGrad.Parent = stroke

	local handle: RarityStrokeHandle

	local function clearStrokeGradients()
		for _, ch in ipairs(stroke:GetChildren()) do
			if ch:IsA("UIGradient") then
				ch:Destroy()
			end
		end
	end

	local function applyRarity(
		nextRarity: string | Color3,
		isSelected: boolean?,
		nextPhase: number?,
		nextIridescent: boolean?
	)
		if nextPhase ~= nil then
			currentPhase = nextPhase
		end
		if nextIridescent ~= nil then
			currentIridescent = nextIridescent
		end

		local sel = isSelected == true
		local isSecret = (nextRarity == "Secret")
		local isRainbow = (not currentIridescent) and ((nextRarity == "Mythical") or (nextRarity == "Craft"))

		-- Destroy prior UIGradient first so LivingUIMotion drops stale Heartbeat entries cleanly
		clearStrokeGradients()
		syncSecretVignette(target, isSecret)

		local newThick: number
		local newTrans: number
		local newColor: Color3

		if currentIridescent then
			activeGrad = LivingUIMotion.AttachRotatingGradient(stroke, LivingUIMotion.Palettes.IridescentSlot, 50, currentPhase)
			newColor = Color3.new(1, 1, 1)
			newThick = if sel then 2.4 else math.max(1.8, baseThick)
			newTrans = 0
		elseif isRainbow then
			local g = Instance.new("UIGradient")
			g.Name = "RarityGradient"
			g.Rotation = 45
			g.Parent = stroke
			LivingUIMotion.AttachMythicRainbow(g, 54, currentPhase)
			activeGrad = g
			newColor = Color3.new(1, 1, 1)
			newThick = if sel then 2.4 else math.max(1.8, baseThick)
			newTrans = 0
		elseif isSecret then
			-- Ominous static Blood-Crimson: #DC2626 2px border + #450A0A -> #120305 dark crimson vignette, ZERO rainbow
			local g = Instance.new("UIGradient")
			g.Name = "RarityGradient"
			g.Enabled = false
			g.Color = ColorSequence.new(SECRET_STROKE, SECRET_VIGNETTE_TOP)
			g.Parent = stroke
			activeGrad = g
			newColor = SECRET_STROKE
			newThick = if sel then 2.4 else 2.0
			newTrans = 0
		else
			local seq, mainCol = GlassPrimitives.GetRarityColorSequence(nextRarity)
			local g = Instance.new("UIGradient")
			g.Name = "RarityGradient"
			g.Rotation = 90
			if sel then
				g.Color = ColorSequence.new(Color3.new(1, 1, 1), mainCol:Lerp(Color3.new(1, 1, 1), 0.35))
			else
				g.Color = seq
			end
			g.Parent = stroke
			activeGrad = g
			newColor = Color3.new(1, 1, 1)
			newThick = if sel then 2.2 else math.max(1.5, baseThick)
			newTrans = if sel then 0 else 0.08
		end

		handle.Gradient = activeGrad
		stroke.Color = newColor
		stroke.Thickness = newThick
		stroke.Transparency = newTrans

		local h = hoverHandlesByStroke[stroke]
		if h then
			h.SetBaseStroke(newColor, newThick, newTrans)
		end
	end

	handle = {
		Stroke = stroke,
		Gradient = activeGrad,
		SetRarity = applyRarity,
	}

	applyRarity(rarityOrColor, false, currentPhase, currentIridescent)
	return handle
end

GlassPrimitives.AttachRarityStroke = GlassPrimitives.CreateRarityCardStroke

function GlassPrimitives.CreateSectionDivider(parent: Instance, posOrOrder: UDim2 | number, zIndex: number?): Frame
	local div = Instance.new("Frame")
	div.Name = "SectionDivider"
	div.Size = UDim2.new(1, 0, 0, 1)
	if typeof(posOrOrder) == "UDim2" then
		div.Position = posOrOrder
	else
		div.LayoutOrder = posOrOrder
	end
	div.BackgroundColor3 = SUBTLE_OBSIDIAN_STROKE
	div.BackgroundTransparency = 0.25
	div.BorderSizePixel = 0
	div.ZIndex = zIndex or 48
	div.Parent = parent

	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.10, 0),
		NumberSequenceKeypoint.new(0.90, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = div

	return div
end

function GlassPrimitives.CreateRankedStatRow(
	parent: Instance,
	iconArtKey: string,
	labelText: string,
	valueColor: Color3,
	zIndex: number?
): RankedStatRowHandle
	local z = zIndex or 48

	local row = Instance.new("Frame")
	row.Name = "StatRow_" .. labelText
	row.Size = UDim2.new(1, 0, 0, 42)
	row.BackgroundColor3 = GLASS_ROW_BG
	row.BackgroundTransparency = 0.12
	row.BorderSizePixel = 0
	row.ZIndex = z
	row.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = row

	local rowStroke = Instance.new("UIStroke")
	rowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rowStroke.Color = SUBTLE_OBSIDIAN_STROKE
	rowStroke.Thickness = 1.0
	rowStroke.Transparency = 0.35
	rowStroke.Parent = row

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = row

	AnimeIcons.CreateImage(row, iconArtKey, {
		Name = "StatIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(17, 17),
		Tint = Color3.fromRGB(226, 232, 240),
		DropShadow = false,
		ZIndex = z + 2,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "StatLabel"
	titleLbl.Position = UDim2.fromOffset(28, 0)
	titleLbl.Size = UDim2.new(0.46, -28, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansMedium
	titleLbl.TextSize = 18
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = Color3.fromRGB(185, 190, 200)
	titleLbl.Text = labelText
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = z + 2
	titleLbl.Parent = row
	GlassPrimitives.ApplyTextConstraint(titleLbl, 13, 19)

	local rightWrap = Instance.new("Frame")
	rightWrap.Name = "RightValueGroup"
	rightWrap.AnchorPoint = Vector2.new(1, 0.5)
	rightWrap.Position = UDim2.new(1, 0, 0.5, 0)
	rightWrap.Size = UDim2.fromOffset(0, 30)
	rightWrap.AutomaticSize = Enum.AutomaticSize.X
	rightWrap.BackgroundTransparency = 1
	rightWrap.ZIndex = z + 2
	rightWrap.Parent = row

	local rightLayout = Instance.new("UIListLayout")
	rightLayout.FillDirection = Enum.FillDirection.Horizontal
	rightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rightLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rightLayout.Padding = UDim.new(0, 7)
	rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rightLayout.Parent = rightWrap

	local rankBadge = Instance.new("Frame")
	rankBadge.Name = "RankBadge"
	rankBadge.LayoutOrder = 1
	rankBadge.Size = UDim2.fromOffset(28, 26)
	rankBadge.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
	rankBadge.BackgroundTransparency = 0.20
	rankBadge.BorderSizePixel = 0
	rankBadge.ZIndex = z + 2
	rankBadge.Parent = rightWrap
	local rbCorner = Instance.new("UICorner")
	rbCorner.CornerRadius = UDim.new(0, 5)
	rbCorner.Parent = rankBadge

	local rankLbl = Instance.new("TextLabel")
	rankLbl.Name = "RankLetter"
	rankLbl.Size = UDim2.fromScale(1, 1)
	rankLbl.BackgroundTransparency = 1
	rankLbl.Font = Enum.Font.BuilderSansExtraBold
	rankLbl.TextSize = 18
	rankLbl.TextTransparency = 0
	rankLbl.TextColor3 = AnimeTheme.Colors.Potential.C
	rankLbl.Text = "C"
	rankLbl.ZIndex = z + 3
	rankLbl.Parent = rankBadge

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "StatValue"
	valLbl.LayoutOrder = 2
	valLbl.Size = UDim2.fromOffset(0, 30)
	valLbl.AutomaticSize = Enum.AutomaticSize.X
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.BuilderSansExtraBold
	valLbl.TextSize = 24
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.TextColor3 = valueColor
	valLbl.Text = "0"
	valLbl.ZIndex = z + 2
	valLbl.Parent = rightWrap

	return {
		Row = row,
		ValueLabel = valLbl,
		RankBadge = rankBadge,
		RankLabel = rankLbl,
		SetStat = function(valueText: string, rankLetter: string?)
			valLbl.Text = valueText
			if rankLetter then
				local rCol = AnimeTheme.Colors.Potential[rankLetter] or AnimeTheme.Colors.TextGold
				rankLbl.Text = rankLetter
				rankLbl.TextColor3 = rCol:Lerp(Color3.fromRGB(190, 200, 210), 0.35)
			end
		end,
	}
end

function GlassPrimitives.CreateGlassButton(props: GlassButtonProps): GlassButtonHandle
	local z = props.ZIndex or 48
	local activePreset: UITheme.ButtonPresetName? = props.Preset
	local presetSpec = if activePreset then UITheme.ButtonPresets[activePreset] else nil
	local isPrimary = (activePreset ~= nil) or (props.IsPrimaryCTA == true)
	local useBoldItalic = if props.BoldItalic ~= nil then props.BoldItalic else isPrimary

	local activeFill = if presetSpec then presetSpec.Bottom else (props.FillColor or GLASS_BTN_BG)
	local activeStrokeCol = if presetSpec
		then presetSpec.Stroke
		elseif isPrimary then BTN_CONTOUR_DARK
		else (props.StrokeColor or BTN_CONTOUR_DARK)
	local hoverOnly = props.HoverOnlyStroke == true
	local activeStrokeThick = if hoverOnly
		then 0
		elseif props.StrokeThickness ~= nil then props.StrokeThickness
		else 2.0
	local activeStrokeTrans = if hoverOnly
		then 1
		elseif props.StrokeTransparency ~= nil then props.StrokeTransparency
		elseif isPrimary then 0
		else 0.15
	local activeFillGrad: ColorSequence? = props.FillGradient
	local baseTrans = if props.BackgroundTransparency ~= nil
		then props.BackgroundTransparency
		elseif isPrimary then 0.02
		else 0.06
	local activeTextColor = if presetSpec
		then presetSpec.TextColor
		else (props.TextColor or AnimeTheme.Colors.TextPrimary)

	-- Inverted bottom-bright vertical gradient (deeper Top -> luminous Bottom backlit glass tube)
	local function buildBottomBrightGradient(fillCol: Color3): (ColorSequence, Color3)
		local topCol = fillCol:Lerp(BTN_CONTOUR_DARK, 0.28)
		local botCol = fillCol:Lerp(Color3.new(1, 1, 1), 0.20)
		return ColorSequence.new(topCol, botCol), botCol
	end

	local function isMutedDarkColor(col: Color3): boolean
		local _, s, v = col:ToHSV()
		return v < 0.16 or (s < 0.14 and v < 0.24)
	end

	local function isVividGlowColor(col: Color3): boolean
		local _, s, v = col:ToHSV()
		return (v >= 0.45 and s >= 0.28) or v >= 0.72
	end

	local function resolveButtonCornerRadius(raw: UDim?): UDim
		if not raw then
			return UDim.new(0, 15)
		end
		if raw.Scale > 0 or raw.Offset == 0 or raw.Offset >= 14 then
			return raw
		end
		return UDim.new(0, math.min(16, raw.Offset + 5))
	end

	local btn = Instance.new("TextButton")
	btn.Name = props.Name or "GlassButton"
	btn.Size = props.Size or UDim2.fromOffset(120, 36)
	btn.Position = props.Position or UDim2.fromOffset(0, 0)
	btn.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	if props.LayoutOrder then
		btn.LayoutOrder = props.LayoutOrder
	end
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.ClipsDescendants = false
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	if props.Parent then
		btn.Parent = props.Parent
	end

	local cornerRadius = resolveButtonCornerRadius(props.CornerRadius)

	-- Layer 1: Soft outer colored bloom halo + glowing outer rim matching button color
	local bloom = Instance.new("Frame")
	bloom.Name = "OuterBloom"
	bloom.AnchorPoint = Vector2.new(0.5, 0.5)
	bloom.Position = UDim2.fromScale(0.5, 0.5)
	bloom.Size = UDim2.new(1, 6, 1, 6)
	bloom.BackgroundColor3 = activeFill
	bloom.BackgroundTransparency = 0.72
	bloom.BorderSizePixel = 0
	bloom.Active = false
	bloom.ZIndex = z
	bloom.Parent = btn
	local bloomCorner = Instance.new("UICorner")
	bloomCorner.CornerRadius = UDim.new(cornerRadius.Scale, cornerRadius.Offset + 3)
	bloomCorner.Parent = bloom
	local bloomStroke = Instance.new("UIStroke")
	bloomStroke.Name = "OuterGlowStroke"
	bloomStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bloomStroke.LineJoinMode = Enum.LineJoinMode.Round
	bloomStroke.Color = activeFill
	bloomStroke.Thickness = 2.2
	bloomStroke.Transparency = 0.36
	bloomStroke.Parent = bloom

	-- Clipped Face container holding gradient, contour stroke, specular gloss & content
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.BackgroundTransparency = baseTrans
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.Active = false
	face.ZIndex = z + 1
	face.Parent = btn
	local faceCorner = Instance.new("UICorner")
	faceCorner.CornerRadius = cornerRadius
	faceCorner.Parent = face

	-- Layer 2: #080A10 2px outer contour snapping #FFFFFF 2px in 1 frame on hover
	local stroke = Instance.new("UIStroke")
	stroke.Name = "BtnStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = activeStrokeCol
	stroke.Thickness = activeStrokeThick
	stroke.Transparency = activeStrokeTrans
	stroke.Enabled = (activeStrokeThick > 0.05 and activeStrokeTrans < 0.98)
	stroke.Parent = face

	-- Layer 3: Inverted bottom-bright vertical gradient (deeper Top -> luminous Bottom)
	local fillGradObj = Instance.new("UIGradient")
	fillGradObj.Name = "TactileFillGradient"
	fillGradObj.Rotation = 90
	fillGradObj.Parent = face

	-- Layer 4: Crisp inner top specular gloss (0.44 height)
	local topSpecular = Instance.new("Frame")
	topSpecular.Name = "TopSpecular"
	topSpecular.Size = UDim2.new(1, -4, 0.44, 0)
	topSpecular.Position = UDim2.fromOffset(2, 2)
	topSpecular.BackgroundColor3 = Color3.new(1, 1, 1)
	topSpecular.BackgroundTransparency = 0
	topSpecular.BorderSizePixel = 0
	topSpecular.Active = false
	topSpecular.ZIndex = z + 2
	topSpecular.Parent = face
	local specCorner = Instance.new("UICorner")
	specCorner.CornerRadius = UDim.new(cornerRadius.Scale, math.max(4, cornerRadius.Offset - 2))
	specCorner.Parent = topSpecular
	local specGrad = Instance.new("UIGradient")
	specGrad.Rotation = 90
	specGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.56),
		NumberSequenceKeypoint.new(0.45, 0.88),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	specGrad.Parent = topSpecular

	local contentWrap = Instance.new("Frame")
	contentWrap.Name = "ContentWrap"
	contentWrap.AnchorPoint = Vector2.new(0.5, 0.5)
	contentWrap.Position = UDim2.fromScale(0.5, 0.5)
	contentWrap.AutomaticSize = Enum.AutomaticSize.X
	contentWrap.Size = UDim2.fromScale(0, 1)
	contentWrap.BackgroundTransparency = 1
	contentWrap.Active = false
	contentWrap.ZIndex = z + 3
	contentWrap.Parent = face

	local hasText = (props.Text ~= "")
	local contentLayout = Instance.new("UIListLayout")
	contentLayout.FillDirection = Enum.FillDirection.Horizontal
	contentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	contentLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	contentLayout.Padding = UDim.new(0, if hasText then 6 else 0)
	contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
	contentLayout.Parent = contentWrap

	local iconSize = props.IconSize or 14
	local iconObj: ImageLabel? = nil
	if props.IconKey and props.IconKey ~= "" then
		iconObj = AnimeIcons.CreateImage(contentWrap, props.IconKey, {
			Name = "BtnIcon",
			Size = UDim2.fromOffset(iconSize, iconSize),
			Tint = Color3.fromRGB(235, 240, 248),
			DropShadow = false,
			ZIndex = z + 3,
		})
		if iconObj then
			iconObj.LayoutOrder = 1
			iconObj.Active = false
		end
	end

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.LayoutOrder = 2
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.Size = UDim2.fromScale(0, 1)
	lbl.BackgroundTransparency = 1
	if useBoldItalic then
		AnimeTheme.ApplyBoldItalicFont(lbl)
	else
		lbl.Font = Enum.Font.BuilderSansExtraBold
	end
	lbl.TextSize = props.TextSize or 14
	lbl.TextScaled = false
	lbl.TextWrapped = false
	lbl.TextColor3 = activeTextColor
	lbl.Text = props.Text
	lbl.Visible = hasText
	lbl.Active = false
	lbl.ZIndex = z + 3
	lbl.Parent = contentWrap
	local strokeThickness = props.TextStrokeThickness or (if isPrimary then 2.2 else 1.8)
	GlassPrimitives.ApplyTextStroke(lbl, strokeThickness, props.TextStrokeColor or STROKE_BLACK)

	local hoverHandle = GlassPrimitives.AttachHoverScale(
		btn,
		stroke,
		props.HoverScale or 1.015,
		props.HoverStrokeColor or props.StrokeColor,
		hoverOnly
	)

	local isEnabled = true

	local function applyVisuals()
		if not isEnabled then
			fillGradObj.Enabled = false
			face.BackgroundColor3 = DISABLED_FILL
			face.BackgroundTransparency = 0.25
			lbl.TextColor3 = Color3.fromHex("#71717A")
			bloom.Visible = false
			topSpecular.Visible = false
			hoverHandle.SetBaseStroke(DISABLED_STROKE, 1.2, 0.45)
			return
		end

		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = baseTrans
		lbl.TextColor3 = activeTextColor

		local pSpec = if activePreset then UITheme.ButtonPresets[activePreset] else nil
		if pSpec then
			if pSpec.IsHolo then
				fillGradObj.Rotation = 25
				fillGradObj.Color = UITheme.HoloEvolveSequence
			else
				fillGradObj.Rotation = 90
				fillGradObj.Color = ColorSequence.new(pSpec.Top, pSpec.Bottom)
			end
			fillGradObj.Enabled = true
			local showGlow = (activePreset ~= "DisabledGrey" and activePreset ~= "DarkTab")
			local glowCol = pSpec.Bottom
			bloom.BackgroundColor3 = glowCol
			bloom.BackgroundTransparency = 0.72
			bloomStroke.Color = glowCol
			bloomStroke.Transparency = 0.36
			bloom.Visible = showGlow
			topSpecular.Visible = showGlow
			local rimCol = if showGlow then glowCol:Lerp(Color3.new(1, 1, 1), 0.32) else pSpec.Stroke
			local rimTrans = if hoverOnly then activeStrokeTrans elseif showGlow then 0.08 else activeStrokeTrans
			hoverHandle.SetBaseStroke(rimCol, activeStrokeThick, rimTrans)
		elseif activeFillGrad then
			fillGradObj.Rotation = 90
			fillGradObj.Color = activeFillGrad
			fillGradObj.Enabled = true
			local glowCol = activeFill
			local isGlow = not isMutedDarkColor(glowCol)
			bloom.BackgroundColor3 = glowCol
			bloom.BackgroundTransparency = 0.72
			bloomStroke.Color = glowCol
			bloomStroke.Transparency = 0.36
			bloom.Visible = isGlow
			topSpecular.Visible = isGlow
			local rimCol = if isGlow then glowCol:Lerp(Color3.new(1, 1, 1), 0.32) else activeStrokeCol
			hoverHandle.SetBaseStroke(rimCol, activeStrokeThick, if hoverOnly then activeStrokeTrans elseif isGlow then 0.08 else activeStrokeTrans)
		else
			local seq, botCol = buildBottomBrightGradient(activeFill)
			fillGradObj.Rotation = 90
			fillGradObj.Color = seq
			fillGradObj.Enabled = true
			local darkMuted = isMutedDarkColor(activeFill)
			local isBrightSurface = (not darkMuted) and baseTrans < 0.35
			local hasVividStroke = (not hoverOnly) and activeStrokeTrans < 0.70 and isVividGlowColor(activeStrokeCol)
			if isBrightSurface then
				bloom.BackgroundColor3 = botCol
				bloom.BackgroundTransparency = 0.72
				bloomStroke.Color = botCol
				bloomStroke.Transparency = 0.36
				bloom.Visible = true
				topSpecular.Visible = true
				hoverHandle.SetBaseStroke(botCol:Lerp(Color3.new(1, 1, 1), 0.32), activeStrokeThick, 0.08)
			elseif hasVividStroke then
				bloom.BackgroundColor3 = activeStrokeCol
				bloom.BackgroundTransparency = 0.80
				bloomStroke.Color = activeStrokeCol
				bloomStroke.Transparency = 0.42
				bloom.Visible = true
				topSpecular.Visible = false
				hoverHandle.SetBaseStroke(activeStrokeCol, activeStrokeThick, activeStrokeTrans)
			else
				bloom.Visible = false
				topSpecular.Visible = false
				hoverHandle.SetBaseStroke(activeStrokeCol, activeStrokeThick, activeStrokeTrans)
			end
		end
	end

	applyVisuals()

	if props.OnClick then
		local cb = props.OnClick
		btn.Activated:Connect(function()
			if isEnabled then
				cb()
			end
		end)
	end

	return {
		Button = btn,
		Label = lbl,
		Stroke = stroke,
		Icon = iconObj,
		SetText = function(text: string)
			lbl.Text = text
			local nonEmpty = (text ~= "")
			lbl.Visible = nonEmpty
			contentLayout.Padding = UDim.new(0, if nonEmpty then 6 else 0)
		end,
		SetEnabled = function(enabled: boolean)
			isEnabled = enabled
			btn.Active = enabled
			applyVisuals()
		end,
		SetPreset = function(presetName: UITheme.ButtonPresetName)
			activePreset = presetName
			local pSpec = UITheme.ButtonPresets[presetName]
			if pSpec then
				activeFill = pSpec.Bottom
				activeStrokeCol = pSpec.Stroke
				activeStrokeThick = 2.0
				activeStrokeTrans = 0
				activeTextColor = pSpec.TextColor
				activeFillGrad = nil
				baseTrans = 0.02
			end
			applyVisuals()
		end,
		SetAccent = function(
			fillColor: Color3,
			strokeColor: Color3?,
			fillGrad: ColorSequence?,
			strokeThickness: number?,
			strokeTransparency: number?,
			textColor: Color3?,
			bgTransparency: number?
		)
			activePreset = nil
			activeFill = fillColor
			if textColor then
				activeTextColor = textColor
			end
			if bgTransparency ~= nil then
				baseTrans = bgTransparency
			end
			if strokeColor then
				activeStrokeCol = strokeColor
				if hoverOnly then
					hoverHandle.SetHoverStrokeColor(strokeColor)
				end
			end
			if not hoverOnly then
				if strokeThickness ~= nil then
					activeStrokeThick = math.min(2.0, strokeThickness)
				end
				if strokeTransparency ~= nil then
					activeStrokeTrans = strokeTransparency
				end
			end
			activeFillGrad = fillGrad
			applyVisuals()
		end,
		SetIconKey = function(artKey: string)
			if iconObj then
				AnimeIcons.SetImageKey(iconObj, artKey, false)
			end
		end,
	}
end

function GlassPrimitives.CreateProgressBar(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	fillColor: Color3,
	zIndex: number?
): ProgressBarHandle
	local z = zIndex or 48
	local container = Instance.new("Frame")
	container.Name = "GlassProgressBar"
	container.Position = pos
	container.Size = size
	container.BackgroundColor3 = GLASS_ROW_BG
	container.BackgroundTransparency = 0.10
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0.5, 0)
	cCorner.Parent = container

	local innerStroke = Instance.new("UIStroke")
	innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	innerStroke.Color = SUBTLE_OBSIDIAN_STROKE
	innerStroke.Thickness = 1.2
	innerStroke.Transparency = 0.25
	innerStroke.Parent = container

	local inset = Instance.new("Frame")
	inset.Name = "Inset"
	inset.AnchorPoint = Vector2.new(0.5, 0.5)
	inset.Position = UDim2.fromScale(0.5, 0.5)
	inset.Size = UDim2.new(1, -4, 1, -4)
	inset.BackgroundTransparency = 1
	inset.ZIndex = z + 1
	inset.Parent = container

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = z + 2
	fill.Parent = inset

	local fCorner = Instance.new("UICorner")
	fCorner.CornerRadius = UDim.new(0.5, 0)
	fCorner.Parent = fill

	local function buildBarGradient(c: Color3): ColorSequence
		return ColorSequence.new(
			c:Lerp(Color3.fromHex("#08080D"), 0.28),
			c:Lerp(Color3.new(1, 1, 1), 0.22)
		)
	end

	local grad = Instance.new("UIGradient")
	grad.Color = buildBarGradient(fillColor)
	grad.Rotation = 0
	grad.Parent = fill

	return {
		Container = container,
		SetProgress = function(ratio: number)
			local clamped = math.clamp(ratio, 0, 1)
			TweenService:Create(
				fill,
				TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = UDim2.fromScale(clamped, 1) }
			):Play()
		end,
		SetFillColor = function(color: Color3)
			grad.Color = buildBarGradient(color)
		end,
	}
end

-- Routes legacy simple tooltips through the Phase 0 cursor-tracking FloatingHoverTooltip engine
function GlassPrimitives.AttachTooltip(target: GuiObject, textOrFn: string | (() -> string))
	UIComponents.BindHoverTooltip(target, function(): UIComponents.HoverTooltipSpec?
		local msg = if type(textOrFn) == "function" then textOrFn() else textOrFn
		if not msg or msg == "" then
			return nil
		end
		local lines = string.split(msg, "\n")
		if #lines >= 2 then
			local title = lines[1]
			table.remove(lines, 1)
			return {
				Owner = target,
				Title = title,
				Description = table.concat(lines, "\n"),
				AccentColor = AnimeTheme.Colors.TextGold,
			}
		end
		return {
			Owner = target,
			Title = if #msg <= 30 then msg else "DETAIL",
			Description = if #msg <= 30 then nil else msg,
			AccentColor = MUTED_BORDER,
		}
	end)
end

return GlassPrimitives

