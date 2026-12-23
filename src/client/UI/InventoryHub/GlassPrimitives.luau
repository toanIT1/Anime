--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UITheme = require(script.Parent.Parent.UITheme)
local UIComponents = require(script.Parent.Parent.UIComponents)
local AnimeArtManifest = require(script.Parent.Parent.AnimeArtManifest)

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
	ShowGlow: boolean?, -- false = static obsidian panel: no themed frame gradient, no accent sheen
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
	SetBaseScale: (scale: number) -> (),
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

-- ============================================================================
-- Đợt 3 "Manga Hard Contrast" plates (docs/UI_STYLE_BIBLE.md §4.9)
-- Chamfered 9-slice plate + halftone wash + flat hard offset shadow. The four
-- plate keys and the dots pattern live in AnimeArtManifest.Assets
-- (FrameChamferPanel / BtnAngledPlate / TabAngledPlate / StatPlateCut /
-- HalftoneDotsPattern); while their Id is "" the builders draw the sharp
-- Radii.Sharp fallback with the same silhouette, and the 9-slice swaps in
-- automatically once the manifest ids land.
-- ============================================================================

export type AngledPlateStyle = "Panel" | "Button" | "Tab" | "Stat"

export type HalftoneOverlayProps = {
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	ZIndex: number?,
	Alpha: number?,
}

export type AngledPlateProps = {
	Parent: Instance?,
	Name: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	Style: AngledPlateStyle,
	BackgroundColor: Color3?,
	BackgroundTransparency: number?,
	BackgroundGradient: ColorSequence?,
	BackgroundGradientRotation: number?,
	StrokeColor: Color3?,
	StrokeThickness: number?,
	StrokeTransparency: number?,
	ShowHalftone: boolean?,
	ShowHardShadow: boolean?,
	ShadowMode: "Inside" | "Sibling"?,
	-- Retired decorations (crisp flat plate pass): kept as safe no-ops so
	-- existing callers keep compiling; nothing is rendered from them.
	AccentRuleColor: Color3?,
	AccentBarColor: Color3?,
}

export type AngledPlateHandle = {
	Frame: Frame,
	Fill: Frame,
	Image: ImageLabel?,
	Halftone: ImageLabel?,
	Shadow: Frame?,
	Corner: UICorner,
	Stroke: UIStroke,
	SetFill: (color: Color3?, transparency: number?, gradient: ColorSequence?) -> (),
}

export type AngledButtonProps = {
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
	IconKey: string?,
	IconSize: number?,
	IsPrimaryCTA: boolean?,
	FillColor: Color3?,
	FillGradient: ColorSequence?,
	BackgroundTransparency: number?,
	StrokeColor: Color3?,
	StrokeThickness: number?,
	StrokeTransparency: number?,
	ShowHalftone: boolean?,
	-- Retired decorations (crisp flat plate pass): kept as safe no-ops so
	-- existing callers keep compiling; nothing is rendered from them.
	AccentRuleColor: Color3?,
	AccentBarColor: Color3?,
	Disabled: boolean?,
	OnClick: (() -> ())?,
}

export type AngledButtonHandle = {
	Button: TextButton,
	Label: TextLabel,
	Stroke: UIStroke,
	Icon: ImageLabel?,
	Plate: AngledPlateHandle,
	SetText: (text: string) -> (),
	SetEnabled: (enabled: boolean) -> (),
	SetPreset: (preset: string) -> (),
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

local GlassPrimitives = {}

local Surfaces = UITheme.Palette.Surfaces
local Accents = UITheme.Palette.Accents

local GLASS_BG = Surfaces.Glass
local GLASS_ROW_BG = Surfaces.Card
local GLASS_BTN_BG = Surfaces.PanelRaised
local SUBTLE_OBSIDIAN_STROKE = Surfaces.Edge
local MUTED_BORDER = Surfaces.Edge
local BTN_CONTOUR_DARK = Surfaces.Outline
local DISABLED_FILL = Surfaces.Inset
local DISABLED_STROKE = Surfaces.Edge

local SECRET_ACCENT = UITheme.Palette.AccentByRarity.Secret
local SECRET_STROKE = SECRET_ACCENT.Base
local SECRET_VIGNETTE_TOP = UITheme.TintedSurface(SECRET_ACCENT, 0.55)
local SECRET_VIGNETTE_BOT = UITheme.TintedSurface(SECRET_ACCENT, 0.3)

-- Bible §1.4/§1.5: rarity tint derives from the accent ramp, never a new literal.
local function rarityEntry(accent: UITheme.AccentSpec): RarityPaletteEntry
	return {
		Main = accent.Base,
		Dark = accent.Dark,
		PillBg = UITheme.TintedSurface(accent, 0.45),
		CardBg = UITheme.TintedSurface(accent, 0.22),
	}
end

local GACHA_RARITY_PALETTE: { [string]: RarityPaletteEntry } = {}
for rarity, accent in pairs(UITheme.Palette.AccentByRarity) do
	GACHA_RARITY_PALETTE[rarity] = rarityEntry(accent)
end

local hoverHandlesByStroke: { [UIStroke]: HoverScaleHandle } = setmetatable({}, { __mode = "k" }) :: any

-- ----------------------------------------------------------------------------
-- Text contrast helpers (docs/UI_STYLE_BIBLE.md §1.3/§1.4, §2.2 rule 3).
-- Readability comes from the fill/text pairing alone: bright champagne/gold/
-- silver fills carry the dark Text.OnAccent ink, dark obsidian/glass fills
-- carry Text.Primary, and no Contextual UIStroke is ever attached to button
-- text (the legacy thick black halo smudged labels into black-on-black on
-- Open Gear / "All (0)").
-- ----------------------------------------------------------------------------

local function isBrightFill(fillColor: Color3): boolean
	local luminance = 0.2126 * fillColor.R + 0.7152 * fillColor.G + 0.0722 * fillColor.B
	return luminance >= 0.5
end

local function resolveLabelTextColor(fillColor: Color3): Color3
	return if isBrightFill(fillColor) then UITheme.Palette.Text.OnAccent else UITheme.Palette.Text.Primary
end

local function sequenceEndColor(seq: ColorSequence): Color3
	local keypoints = seq.Keypoints
	return keypoints[#keypoints].Value
end

local function fillReferenceColor(fillColor: Color3?, fillGrad: ColorSequence?): Color3?
	if fillColor ~= nil then
		return fillColor
	end
	if fillGrad ~= nil then
		return sequenceEndColor(fillGrad)
	end
	return nil
end

-- Pins the built-in TextStroke off (TextStrokeTransparency = 1) and strips any
-- legacy Contextual UIStroke so the label renders as clean fill text.
local function clearContextualTextStroke(obj: TextLabel | TextButton | TextBox)
	obj.TextStrokeTransparency = 1
	for _, child in ipairs(obj:GetChildren()) do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			child:Destroy()
		end
	end
end

-- Contrast-fixed default: NO outline unless the caller explicitly passes BOTH
-- thickness and color (reserved for display text over art, Bible §2.2). The
-- returned UIStroke is a disabled placeholder when no outline was requested,
-- keeping the historical signature intact.
function GlassPrimitives.ApplyTextStroke(obj: TextLabel | TextButton | TextBox, thickness: number?, color: Color3?): UIStroke
	clearContextualTextStroke(obj)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "TextStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	if thickness ~= nil and color ~= nil and thickness > 0 then
		stroke.Thickness = thickness
		stroke.Color = color
		stroke.Enabled = true
	else
		stroke.Thickness = 0
		stroke.Enabled = false
	end
	stroke.Parent = obj
	return stroke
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
	shadow.TextColor3 = Surfaces.Outline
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
	scroll.ScrollBarThickness = UITheme.Metrics.ScrollbarWidth
	scroll.ScrollBarImageColor3 = UITheme.Palette.Accents.Gold.Base
	scroll.ScrollBarImageTransparency = 0.25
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
		return ColorSequence.new(col:Lerp(UITheme.Effects.Bevel.Color, 0.22), col:Lerp(GLASS_BG, 0.28)), col
	end

	local rarity = rarityOrColor :: string
	if rarity == "Secret" then
		return ColorSequence.new(SECRET_STROKE, SECRET_VIGNETTE_TOP), SECRET_STROKE
	elseif rarity == "Mythical" or rarity == "Craft" then
		local spec = GlassPrimitives.GetRarityColors(rarity)
		return UITheme.RainbowSequence, spec.Main
	end

	local spec = GlassPrimitives.GetRarityColors(rarity)
	return ColorSequence.new(spec.Main:Lerp(UITheme.Effects.Bevel.Color, 0.16), spec.Dark), spec.Main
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
	c1.CornerRadius = UITheme.Radii.Row
	c1.Parent = spot

	local grad = Instance.new("UIGradient")
	grad.Name = "SoftGlowGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(color:Lerp(UITheme.Effects.Bevel.Color, 0.20), color)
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
		grad.Color = ColorSequence.new(color:Lerp(UITheme.Effects.Bevel.Color, 0.20), color)
	end
end

function GlassPrimitives.ApplyMythicTitleGradient(label: TextLabel, isMythic: boolean, phaseDeg: number?)
	local existing = label:FindFirstChild("MythicTitleRainbow")
	if existing then
		existing:Destroy()
	end
	if isMythic then
		label.TextColor3 = UITheme.Palette.Text.Primary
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
	local showGlow = cfg.ShowGlow ~= false

	local frame = Instance.new("Frame")
	frame.Name = cfg.Name or "GlassPanel"
	frame.Size = cfg.Size or UDim2.fromOffset(240, 160)
	frame.Position = cfg.Position or UDim2.fromOffset(0, 0)
	frame.AnchorPoint = cfg.AnchorPoint or Vector2.new(0, 0)
	if cfg.LayoutOrder then
		frame.LayoutOrder = cfg.LayoutOrder
	end
	local isLargePanel = (frame.Size.Y.Scale > 0) or (frame.Size.Y.Offset >= 96)
	local baseTrans = if cfg.BackgroundTransparency ~= nil then cfg.BackgroundTransparency else 0.26
	local useFrostedGlass = isLargePanel and not cfg.BackgroundGradient and not cfg.BackgroundGradientTransparency
	if useFrostedGlass then
		frame.BackgroundColor3 = UITheme.Effects.Bevel.Color
		frame.BackgroundTransparency = 0.0
	else
		frame.BackgroundColor3 = if cfg.BackgroundGradient then UITheme.Effects.Bevel.Color else (cfg.BackgroundColor or GLASS_BG)
		frame.BackgroundTransparency = baseTrans
	end
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = if cfg.ClipsDescendants ~= nil then cfg.ClipsDescendants else false
	frame.ZIndex = z
	if parent then
		frame.Parent = parent
	end

	if frame.Name == "SellPopupGlassCard" or frame.Name == "PresetsGlassCard" then
		frame.ClipsDescendants = false
		AnimeTheme.AddRibbon(frame, if frame.Name == "SellPopupGlassCard" then "Trade" else "Squad", UDim2.fromOffset(-7,-32), 198, Accents.Gold.Dark, z+5)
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
	elseif useFrostedGlass then
		frame.BackgroundColor3 = Surfaces.Panel
		frame.BackgroundTransparency = .08
	end

	local corner = Instance.new("UICorner")
	corner.CornerRadius = cfg.CornerRadius or UDim.new(0, 12)
	corner.Parent = frame

	local strokeThick = if cfg.StrokeThickness ~= nil then cfg.StrokeThickness else 1.8
	local strokeTrans = if cfg.StrokeTransparency ~= nil then cfg.StrokeTransparency else 0.12
	local useGoldFrameBorder = showGlow and isLargePanel and not cfg.StrokeGradient and (cfg.StrokeColor == nil or cfg.StrokeColor == AnimeTheme.Colors.Divider)
	-- Static obsidian panels (ShowGlow == false) read as crisp Star Rail tech
	-- glass: 1px hairline in Surfaces.Edge instead of the heavier default rule.
	local useHairlineEdge = (not showGlow) and isLargePanel and cfg.StrokeThickness == nil and cfg.StrokeColor == nil
	local stroke = Instance.new("UIStroke")
	stroke.Name = "GlassStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = if useGoldFrameBorder then 2.4 elseif useHairlineEdge then UITheme.StrokePresets.Hairline.Thickness else strokeThick
	stroke.Transparency = if useGoldFrameBorder then 0.08 else strokeTrans
	stroke.Color = if useGoldFrameBorder then UITheme.Effects.Bevel.Color elseif useHairlineEdge then Surfaces.Edge else (cfg.StrokeColor or SUBTLE_OBSIDIAN_STROKE)
	stroke.Enabled = strokeThick > 0.05 and strokeTrans < 0.98
	stroke.Parent = frame

	local strokeGrad: UIGradient? = nil
	if cfg.StrokeGradient then
		local grad = Instance.new("UIGradient")
		grad.Name = "StrokeGradient"
		grad.Color = cfg.StrokeGradient
		grad.Rotation = 35
		grad.Parent = stroke
		strokeGrad = grad
	elseif useGoldFrameBorder then
		local _, invBorderSeq = AnimeTheme.ResolveModalGradient("Inventory")
		local themeBorderGrad = Instance.new("UIGradient")
		themeBorderGrad.Name = "GoldFrameGradient"
		themeBorderGrad.Rotation = 0
		themeBorderGrad.Color = invBorderSeq
		themeBorderGrad.Parent = stroke
		strokeGrad = themeBorderGrad
	end

	if cfg.ShowSheen == true or (isLargePanel and showGlow) then
		local invSheenCol = if showGlow then select(3, AnimeTheme.ResolveModalGradient("Inventory")) else UITheme.Effects.Bevel.Color
		local sheen = Instance.new("Frame")
		sheen.Name = "TopSheen"
		sheen.Size = UDim2.new(1, -24, 0, 2)
		sheen.Position = UDim2.fromOffset(12, 1)
		sheen.BackgroundColor3 = invSheenCol
		sheen.BackgroundTransparency = 0.65
		sheen.BorderSizePixel = 0
		sheen.Active = false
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
				stroke.Color = UITheme.Effects.Bevel.Color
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
	local baseScale = 1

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
	local customHoverColor = hoverStrokeColor or Accents.Gold.Light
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
			TweenInfo.new(duration, UITheme.Effects.Motion.EasingStyle, UITheme.Effects.Motion.EasingDirection),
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
			TweenInfo.new(duration, UITheme.Effects.Motion.EasingStyle, UITheme.Effects.Motion.EasingDirection),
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
			tweenStroke(baseColor, baseThickness, 1, UITheme.Effects.Motion.Leave, function()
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
			tweenStroke(baseColor, baseThickness, if showStroke then baseTransparency else 1, UITheme.Effects.Motion.Leave, function()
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
				playScaleTween(targetScale, UITheme.Effects.Motion.Hover)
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
				tweenStroke(customHoverColor, math.max(2.0, baseThickness + 0.5), 0.02, UITheme.Effects.Motion.Hover)
			end
		end)
	)

	table.insert(
		conns,
		buttonOrFrame.MouseLeave:Connect(function()
			hovered = false
			pressed = false
			playScaleTween(baseScale, UITheme.Effects.Motion.Leave)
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
				playScaleTween(0.95, UITheme.Effects.Motion.Press)
			end)
		)
		table.insert(
			conns,
			buttonOrFrame.MouseButton1Up:Connect(function()
				if not pressed then
					return
				end
				pressed = false
				playScaleTween(if hovered then targetScale else baseScale, UITheme.Effects.Motion.Hover)
			end)
		)
	end

	local handle: HoverScaleHandle = {
		Scale = scale,
		SetBaseScale = function(nextScale: number)
			baseScale = nextScale
			if not hovered and not pressed then
				playScaleTween(baseScale, UITheme.Effects.Motion.Hover)
			end
		end,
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
					stroke.Color = customHoverColor
					stroke.Thickness = UITheme.Metrics.StrokeStrong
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
			customHoverColor = color or Accents.Gold.Light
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
	vig.BackgroundColor3 = UITheme.Effects.Bevel.Color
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
	stroke.Color = UITheme.Effects.Bevel.Color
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

		if currentIridescent or isRainbow then
			activeGrad = LivingUIMotion.AttachChromaSweep(
				stroke,
				LivingUIMotion.Palettes.IridescentChroma,
				if isRainbow then 0.85 else 0.72,
				(currentPhase / 180) % 2.0,
				24
			)
			newColor = UITheme.Effects.Bevel.Color
			newThick = if sel then 2.4 else math.max(1.8, baseThick)
			newTrans = 0
		elseif isSecret then
			-- Ominous static Blood-Crimson: Accents.Red 2px border + red-tinted vignette, ZERO rainbow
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
				g.Color = ColorSequence.new(UITheme.Effects.Bevel.Color, mainCol:Lerp(UITheme.Effects.Bevel.Color, 0.35))
			else
				g.Color = seq
			end
			g.Parent = stroke
			activeGrad = g
			newColor = UITheme.Effects.Bevel.Color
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
	corner.CornerRadius = UITheme.Radii.Chip
	corner.Parent = row

	local rowStroke = Instance.new("UIStroke")
	rowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rowStroke.Color = SUBTLE_OBSIDIAN_STROKE
	rowStroke.Thickness = UITheme.Metrics.StrokeHairline
	rowStroke.Transparency = 0.35
	rowStroke.Parent = row

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = row

	AnimeIcons.CreateImage(row, iconArtKey, {
		Name = "StatIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		Tint = UITheme.Palette.Text.Primary,
		DropShadow = false,
		ZIndex = z + 2,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "StatLabel"
	titleLbl.Position = UDim2.fromOffset(30, 0)
	titleLbl.Size = UDim2.new(0.46, -30, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = UITheme.Fonts.Secondary
	titleLbl.TextSize = UITheme.Typography.Scale.Price.Size
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = UITheme.Palette.Text.Secondary
	-- Dark-surface labels stay crisp: built-in TextStroke pinned off, no
	-- Contextual UIStroke anywhere in the row (Bible §2.2 rule 3).
	titleLbl.TextStrokeTransparency = 1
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
	rankBadge.BackgroundColor3 = Surfaces.CardHover
	rankBadge.BackgroundTransparency = 0.20
	rankBadge.BorderSizePixel = 0
	rankBadge.ZIndex = z + 2
	rankBadge.Parent = rightWrap
	local rbCorner = Instance.new("UICorner")
	rbCorner.CornerRadius = UITheme.Radii.Chip
	rbCorner.Parent = rankBadge

	local rankLbl = Instance.new("TextLabel")
	rankLbl.Name = "RankLetter"
	rankLbl.Size = UDim2.fromScale(1, 1)
	rankLbl.BackgroundTransparency = 1
	rankLbl.Font = UITheme.Fonts.Primary
	rankLbl.TextSize = UITheme.Typography.Scale.Price.Size
	rankLbl.TextTransparency = 0
	rankLbl.TextColor3 = AnimeTheme.Colors.Potential.C
	rankLbl.TextStrokeTransparency = 1
	rankLbl.Text = "C"
	rankLbl.ZIndex = z + 3
	rankLbl.Parent = rankBadge

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "StatValue"
	valLbl.LayoutOrder = 2
	valLbl.Size = UDim2.fromOffset(0, 30)
	valLbl.AutomaticSize = Enum.AutomaticSize.X
	valLbl.BackgroundTransparency = 1
	valLbl.Font = UITheme.Fonts.Primary
	valLbl.TextSize = UITheme.Typography.Scale.Stat.Size
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.TextColor3 = valueColor
	valLbl.TextStrokeTransparency = 1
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
				rankLbl.TextColor3 = rCol:Lerp(UITheme.Palette.Text.Secondary, 0.35)
			end
		end,
	}
end

function GlassPrimitives.CreateGlassButton(props: GlassButtonProps): GlassButtonHandle
	local z = props.ZIndex or 48
	local activePreset: UITheme.ButtonPresetName? = props.Preset
	local presetSpec = if activePreset then UITheme.ButtonPresets[activePreset] else nil
	local isPrimary = (activePreset ~= nil) or (props.IsPrimaryCTA == true)
	local useBoldItalic = props.BoldItalic == true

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
	-- Contrast fix (Bible §1.3/§1.4): label ink is derived from the fill —
	-- bright champagne/gold fills carry Text.OnAccent, dark obsidian/glass
	-- fills carry Text.Primary. props.TextColor still wins for custom fills;
	-- preset switches re-derive so the pairing can never drift.
	local explicitTextColor: Color3? = if presetSpec then nil else props.TextColor
	local activeTextColor = explicitTextColor or resolveLabelTextColor(activeFill)

	-- Inverted bottom-bright vertical gradient (deeper Top -> luminous Bottom backlit glass tube)
	local function buildBottomBrightGradient(fillCol: Color3): (ColorSequence, Color3)
		local topCol = fillCol:Lerp(BTN_CONTOUR_DARK, 0.28)
		local botCol = fillCol:Lerp(UITheme.Effects.Bevel.Color, 0.20)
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

	-- Layer 1: Bold comic-ink dark outer contour (matches video's crisp outlined glossy pills)
	local bloom = Instance.new("Frame")
	bloom.Name = "OuterBloom"
	bloom.AnchorPoint = Vector2.new(0.5, 0.5)
	bloom.Position = UDim2.fromScale(0.5, 0.5)
	bloom.Size = UDim2.new(1, 2, 1, 2)
	bloom.BackgroundColor3 = BTN_CONTOUR_DARK
	bloom.BackgroundTransparency = 0.25
	bloom.BorderSizePixel = 0
	bloom.Active = false
	bloom.ZIndex = z
	bloom.Parent = btn
	local bloomCorner = Instance.new("UICorner")
	bloomCorner.CornerRadius = UDim.new(cornerRadius.Scale, cornerRadius.Offset + 1)
	bloomCorner.Parent = bloom
	local bloomStroke = Instance.new("UIStroke")
	bloomStroke.Name = "OuterGlowStroke"
	bloomStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bloomStroke.LineJoinMode = Enum.LineJoinMode.Round
	bloomStroke.Color = BTN_CONTOUR_DARK
	bloomStroke.Thickness = UITheme.Metrics.StrokeHeavy
	bloomStroke.Transparency = 0.05
	bloomStroke.Parent = bloom

	-- Clipped Face container holding gradient, contour stroke, specular gloss & content
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = UITheme.Effects.Bevel.Color
	face.BackgroundTransparency = baseTrans
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.Active = false
	face.ZIndex = z + 1
	face.Parent = btn
	local faceCorner = Instance.new("UICorner")
	faceCorner.CornerRadius = cornerRadius
	faceCorner.Parent = face

	-- Layer 2: Surfaces.Outline 2px outer contour snapping to the white bevel in 1 frame on hover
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
			Tint = UITheme.Palette.Text.Primary,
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
		lbl.Font = UITheme.Fonts.Primary
	end
	lbl.TextSize = math.max(UITheme.Typography.Scale.Caption.Size, props.TextSize or 14)
	lbl.TextScaled = false
	lbl.TextWrapped = false
	lbl.TextColor3 = activeTextColor
	lbl.Text = props.Text
	lbl.Visible = hasText
	lbl.Active = false
	lbl.ZIndex = z + 3
	lbl.Parent = contentWrap
	-- Contrast fix: button labels never carry a Contextual UIStroke and the
	-- built-in TextStroke stays pinned off — fill/text contrast alone carries
	-- readability (Bible §2.2 rule 3). TextStrokeThickness/TextStrokeColor
	-- props remain in the type as no-ops for caller compatibility.
	clearContextualTextStroke(lbl)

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
			lbl.TextColor3 = UITheme.Palette.Text.Muted
			bloom.Visible = false
			hoverHandle.SetBaseStroke(DISABLED_STROKE, 1.2, 0.45)
			return
		end

		face.BackgroundColor3 = UITheme.Effects.Bevel.Color
		face.BackgroundTransparency = baseTrans
		activeTextColor = explicitTextColor or resolveLabelTextColor(activeFill)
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
			local rimCol = if showGlow then glowCol:Lerp(UITheme.Effects.Bevel.Color, 0.32) else pSpec.Stroke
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
			local rimCol = if isGlow then glowCol:Lerp(UITheme.Effects.Bevel.Color, 0.32) else activeStrokeCol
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
				hoverHandle.SetBaseStroke(botCol:Lerp(UITheme.Effects.Bevel.Color, 0.32), activeStrokeThick, 0.08)
			elseif hasVividStroke then
				bloom.BackgroundColor3 = activeStrokeCol
				bloom.BackgroundTransparency = 0.80
				bloomStroke.Color = activeStrokeCol
				bloomStroke.Transparency = 0.42
				bloom.Visible = true
				hoverHandle.SetBaseStroke(activeStrokeCol, activeStrokeThick, activeStrokeTrans)
			else
				bloom.Visible = false
				hoverHandle.SetBaseStroke(activeStrokeCol, activeStrokeThick, activeStrokeTrans)
			end
		end
	end

	applyVisuals()

	-- Bible §1.4 hover cue: dark obsidian/glass fills lift the label to
	-- Text.Bright on hover; bright gold/ink fills keep their OnAccent ink so
	-- contrast never inverts mid-gesture.
	btn.MouseEnter:Connect(function()
		if isEnabled and not isBrightFill(activeFill) then
			lbl.TextColor3 = UITheme.Palette.Text.Bright
		end
	end)
	btn.MouseLeave:Connect(function()
		if isEnabled then
			lbl.TextColor3 = activeTextColor
		end
	end)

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
				-- Contrast fix: re-derive the label ink from the new fill
				-- (Text.OnAccent on bright gold, Text.Primary on dark glass)
				-- instead of remapping to Accents.Gold.Ink.
				explicitTextColor = nil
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
				explicitTextColor = textColor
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
	container.BackgroundColor3 = AnimeTheme.Colors.InkDeep
	container.BackgroundTransparency = 0.04
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UITheme.Radii.Pill
	cCorner.Parent = container

	local trackStroke = Instance.new("UIStroke")
	trackStroke.Name = "ProgressTrackStroke"
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.LineJoinMode = Enum.LineJoinMode.Round
	trackStroke.Color = AnimeTheme.Colors.SlateEdge
	trackStroke.Thickness = UITheme.Metrics.StrokeBody
	trackStroke.Transparency = 0.22
	trackStroke.Parent = container

	local inset = Instance.new("Frame")
	inset.Name = "Inset"
	inset.AnchorPoint = Vector2.new(0.5, 0.5)
	inset.Position = UDim2.fromScale(0.5, 0.5)
	inset.Size = UDim2.new(1, -4, 1, -4)
	inset.BackgroundTransparency = 1
	inset.ClipsDescendants = true
	inset.ZIndex = z + 1
	inset.Parent = container
	local inCorner = Instance.new("UICorner")
	inCorner.CornerRadius = UITheme.Radii.Pill
	inCorner.Parent = inset

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = UITheme.Effects.Bevel.Color
	fill.BorderSizePixel = 0
	fill.Visible = false
	fill.ZIndex = z + 2
	fill.Parent = inset
	local fCorner = Instance.new("UICorner")
	fCorner.CornerRadius = UITheme.Radii.Pill
	fCorner.Parent = fill

	-- Crisp cel-shaded specular top shine inside the flowing bar
	local gloss = Instance.new("Frame")
	gloss.Name = "CelGloss"
	gloss.Position = UDim2.fromOffset(2, 1)
	gloss.Size = UDim2.new(1, -4, 0, 2)
	gloss.BackgroundColor3 = UITheme.Effects.Bevel.Color
	gloss.BackgroundTransparency = 0.50
	gloss.BorderSizePixel = 0
	gloss.Active = false
	gloss.ZIndex = z + 3
	gloss.Parent = fill
	local gCorner = Instance.new("UICorner")
	gCorner.CornerRadius = UITheme.Radii.Pill
	gCorner.Parent = gloss

	local function buildBarGradient(c: Color3): ColorSequence
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, c:Lerp(UITheme.Effects.Bevel.Color, 0.18)),
			ColorSequenceKeypoint.new(0.60, c),
			ColorSequenceKeypoint.new(1.00, c:Lerp(AnimeTheme.Colors.InkDeep, 0.25)),
		})
	end

	local grad = Instance.new("UIGradient")
	grad.Name = "BarFillGradient"
	grad.Rotation = 90
	grad.Color = buildBarGradient(fillColor)
	grad.Parent = fill

	return {
		Container = container,
		SetProgress = function(ratio: number)
			local clamped = math.clamp(ratio, 0, 1)
			fill.Visible = clamped > 0.001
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

-- ----------------------------------------------------------------------------
-- Đợt 3 Manga Hard Contrast builders (docs/UI_STYLE_BIBLE.md §4.9)
-- ----------------------------------------------------------------------------

local ANGLED_PLATE_STYLE_TO_KEY: { [AngledPlateStyle]: string } = {
	Panel = "FrameChamferPanel",
	Button = "BtnAngledPlate",
	Tab = "TabAngledPlate",
	Stat = "StatPlateCut",
}

-- Halftone dots wash built directly as an ImageLabel (no AnimeIcons placeholder
-- tag); the image stays empty until HalftoneDotsPattern gets its real id.
-- HalftoneAlpha = 0.86 is the ImageTransparency (light manga wash); pass Alpha to override.
function GlassPrimitives.CreateHalftoneOverlay(parent: Instance?, props: HalftoneOverlayProps?): ImageLabel
	local p = props or ({} :: HalftoneOverlayProps)
	local image = Instance.new("ImageLabel")
	image.Name = "HalftoneOverlay"
	image.Size = p.Size or UDim2.fromScale(1, 1)
	if p.Position then
		image.Position = p.Position
	end
	if p.AnchorPoint then
		image.AnchorPoint = p.AnchorPoint
	end
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	local id = AnimeArtManifest.GetImageId("HalftoneDotsPattern")
	image.Image = id or ""
	image.ZIndex = p.ZIndex or 6
	image.ImageTransparency = p.Alpha or UITheme.Effects.HalftoneAlpha
	if parent then
		image.Parent = parent
	end
	return image
end

function GlassPrimitives.CreateAngledPlate(parent: Instance?, props: AngledPlateProps): AngledPlateHandle
	local artKey = ANGLED_PLATE_STYLE_TO_KEY[props.Style]
	local entry = if artKey then AnimeArtManifest.GetEntry(artKey) else nil
	local imageId = if artKey then AnimeArtManifest.GetImageId(artKey) else nil
	local baseZIndex = props.ZIndex or 45
	local hardShadow = UITheme.Effects.HardShadow

	-- The returned Frame is a transparent container; every visual is a child
	-- layer so a hard-shadow layer can sit behind the fill.
	local container = Instance.new("Frame")
	container.Name = props.Name or "AngledPlate"
	container.Size = props.Size or UDim2.fromOffset(240, 48)
	if props.Position then
		container.Position = props.Position
	end
	if props.AnchorPoint then
		container.AnchorPoint = props.AnchorPoint
	end
	if props.LayoutOrder then
		container.LayoutOrder = props.LayoutOrder
	end
	container.ZIndex = baseZIndex
	container.ClipsDescendants = false
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.Parent = parent

	-- Stat plates stay flat: cold blue-black Surfaces.Panel fill + uniform 1px
	-- UIStroke — never the heavy hard shadow, never the retired accent bar or
	-- bottom rule. Other styles keep the Đợt 3 hard-shadow signature.
	local isStatStyle = props.Style == "Stat"
	local shadow: Frame? = nil
	if props.ShowHardShadow == true and not isStatStyle then
		local shadowFrame = Instance.new("Frame")
		shadowFrame.Name = "HardShadow"
		shadowFrame.Size = UDim2.fromScale(1, 1)
		shadowFrame.BackgroundColor3 = hardShadow.Color
		shadowFrame.BackgroundTransparency = hardShadow.Transparency
		shadowFrame.BorderSizePixel = 0
		if props.ShadowMode == "Sibling" then
			-- Flat drop behind the plate: same placement shifted by the hard offset.
			local base = props.Position or UDim2.new()
			shadowFrame.Position = UDim2.new(
				base.X.Scale + hardShadow.Offset.X.Scale,
				base.X.Offset + hardShadow.Offset.X.Offset,
				base.Y.Scale + hardShadow.Offset.Y.Scale,
				base.Y.Offset + hardShadow.Offset.Y.Offset
			)
			if props.AnchorPoint then
				shadowFrame.AnchorPoint = props.AnchorPoint
			end
			if props.LayoutOrder then
				shadowFrame.LayoutOrder = props.LayoutOrder
			end
			shadowFrame.ZIndex = baseZIndex - 1
			shadowFrame.Parent = props.Parent
		else
			shadowFrame.Position = hardShadow.Offset
			shadowFrame.ZIndex = baseZIndex
			shadowFrame.Parent = container
		end
		local shadowCorner = Instance.new("UICorner")
		shadowCorner.CornerRadius = UITheme.Radii.Sharp
		shadowCorner.Parent = shadowFrame
		shadow = shadowFrame
	end

	-- Default surface: cold blue-black obsidian panel (Bible §1.1
	-- Surfaces.Panel). Stat plates land on this token flat — no heavy shadow,
	-- no accent bar/rule — with a uniform 1px UIStroke edge.
	local fill = Instance.new("Frame")
	fill.Name = "PlateFill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = props.BackgroundColor
		or (if props.BackgroundGradient then UITheme.Palette.Text.Primary else UITheme.Palette.Surfaces.Panel)
	fill.BackgroundTransparency = props.BackgroundTransparency or 0
	fill.BorderSizePixel = 0
	fill.ZIndex = baseZIndex + 1
	fill.Parent = container

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UITheme.Radii.Sharp
	fillCorner.Parent = fill

	local fillGradientObj: UIGradient? = nil
	if props.BackgroundGradient then
		fillGradientObj = Instance.new("UIGradient")
		fillGradientObj.Name = "PlateFillGradient"
		fillGradientObj.Rotation = props.BackgroundGradientRotation or 90
		fillGradientObj.Color = props.BackgroundGradient
		fillGradientObj.Parent = fill
	end

	-- Crisp flat plates: Button/Tab/Stat render one clean uniform 1px UIStroke
	-- (Hairline thickness, StrokePresets only) so gold/active buttons and tabs
	-- read as a single flat surface; Panel keeps the Bible §4.2 2px dark
	-- contour. Stat tiles take the full Hairline preset — a cool uniform 1px
	-- edge over the cold blue-black fill.
	local defaultPlateStroke: UITheme.StrokePreset
	if props.Style == "Panel" then
		defaultPlateStroke = UITheme.StrokePresets.CardOutline :: UITheme.StrokePreset
	elseif props.Style == "Stat" then
		defaultPlateStroke = UITheme.StrokePresets.Hairline :: UITheme.StrokePreset
	else
		defaultPlateStroke = {
			Thickness = UITheme.StrokePresets.Hairline.Thickness,
			Color = UITheme.StrokePresets.CardOutline.Color,
			Transparency = UITheme.StrokePresets.CardOutline.Transparency,
		}
	end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "PlateStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = props.StrokeColor or defaultPlateStroke.Color
	stroke.Thickness = props.StrokeThickness or defaultPlateStroke.Thickness
	stroke.Transparency = if props.StrokeTransparency ~= nil
		then props.StrokeTransparency
		else defaultPlateStroke.Transparency
	stroke.Parent = fill

	local plateImage: ImageLabel? = nil
	if imageId then
		local art = Instance.new("ImageLabel")
		art.Name = "PlateArt"
		art.Size = UDim2.fromScale(1, 1)
		art.BackgroundTransparency = 1
		art.BorderSizePixel = 0
		art.Image = imageId
		art.ScaleType = Enum.ScaleType.Slice
		if entry and entry.SliceCenter then
			art.SliceCenter = entry.SliceCenter
		end
		art.SliceScale = (entry and entry.SliceScale) or 0.5
		art.ZIndex = baseZIndex + 2
		art.Parent = container
		plateImage = art
	end
	-- Fallback (asset not uploaded yet): the sharp Radii.Sharp Frame + uniform
	-- UIStroke above already carries the full plate silhouette. The bottom
	-- accent rule pair (AccentRuleA/B) is retired so Equip Best and all
	-- gold/active buttons/tabs read as one crisp flat surface with a clean
	-- 1px border; the AccentRuleColor prop stays as a no-op for callers.

	-- Halftone wash: exactly the plate size (never spills) and always below the
	-- label layer — label content must take ZIndex >= baseZIndex + 4.
	local halftone: ImageLabel? = nil
	if props.ShowHalftone == true and imageId then
		halftone = GlassPrimitives.CreateHalftoneOverlay(container, {
			Size = UDim2.fromScale(1, 1),
			ZIndex = baseZIndex + 3,
		})
	end

	-- Left vertical accent bar (AccentBar) retired: no card, stat tile or
	-- button renders a thick left bar anymore. AccentBarColor stays in props
	-- as a safe no-op for caller compatibility.

	local function setFill(color: Color3?, transparency: number?, gradient: ColorSequence?)
		if color then
			fill.BackgroundColor3 = color
		end
		if transparency ~= nil then
			fill.BackgroundTransparency = transparency
		end
		if gradient then
			-- UIGradient.Color multiplies BackgroundColor3: with no explicit base,
			-- reset to white so the gradient renders its true colors.
			if color == nil then
				fill.BackgroundColor3 = UITheme.Palette.Text.Primary
			end
			if fillGradientObj then
				fillGradientObj.Color = gradient
				fillGradientObj.Enabled = true
			else
				local gradObj = Instance.new("UIGradient")
				gradObj.Name = "PlateFillGradient"
				gradObj.Rotation = props.BackgroundGradientRotation or 90
				gradObj.Color = gradient
				gradObj.Parent = fill
				fillGradientObj = gradObj
			end
		end
	end

	return {
		Frame = container,
		Fill = fill,
		Image = plateImage,
		Halftone = halftone,
		Shadow = shadow,
		Corner = fillCorner,
		Stroke = stroke,
		SetFill = setFill,
	}
end

-- HSR primary-CTA sheen (Bible §1.2 Gradients.StarRailSheen): a clipped overlay
-- frame carries the diagonal white band and its gradient Offset sweeps
-- left -> right every ~2.8s while the target is visible. Returns a cleanup
-- function; the layer also tears itself down with the target.
function GlassPrimitives.AttachButtonSheen(target: GuiObject, zIndex: number?): () -> ()
	local SHEEN_SWEEP_SECONDS = 2.8
	local SHEEN_REST_SECONDS = 0.9
	local SHEEN_OFFSET_START = Vector2.new(-1.1, 0)
	local SHEEN_OFFSET_END = Vector2.new(1.1, 0)

	local sheenHost = Instance.new("Frame")
	sheenHost.Name = "StarRailSheen"
	sheenHost.Size = UDim2.fromScale(1, 1)
	sheenHost.Position = UDim2.fromScale(0, 0)
	sheenHost.BackgroundTransparency = 1
	sheenHost.BorderSizePixel = 0
	sheenHost.ClipsDescendants = true
	sheenHost.Active = false
	sheenHost.ZIndex = zIndex or (target.ZIndex + 4)
	sheenHost.Parent = target

	-- Rounded targets keep their silhouette: copy the corner so the band never
	-- spills past the plate edges.
	local targetCorner = target:FindFirstChildOfClass("UICorner")
	if targetCorner then
		local sheenCorner = Instance.new("UICorner")
		sheenCorner.CornerRadius = targetCorner.CornerRadius
		sheenCorner.Parent = sheenHost
	end

	local sheenBand = Instance.new("Frame")
	sheenBand.Name = "SheenBand"
	sheenBand.Size = UDim2.fromScale(1, 1)
	sheenBand.BackgroundTransparency = 0
	sheenBand.BorderSizePixel = 0
	sheenBand.Active = false
	sheenBand.ZIndex = sheenHost.ZIndex
	sheenBand.Parent = sheenHost

	local sheenSpec = UITheme.Gradients.StarRailSheen
	local sheenTransparency = sheenSpec.Transparency
	local grad = Instance.new("UIGradient")
	grad.Name = "SheenSweep"
	grad.Rotation = sheenSpec.Rotation
	grad.Color = sheenSpec.Color
	if sheenTransparency then
		grad.Transparency = sheenTransparency
	end
	grad.Offset = SHEEN_OFFSET_START
	grad.Parent = sheenBand

	local cleanedUp = false
	local activeSweep: Tween? = nil

	local function startSweep()
		if cleanedUp or not target.Visible or not grad.Parent then
			return
		end
		if activeSweep then
			activeSweep:Cancel()
		end
		grad.Offset = SHEEN_OFFSET_START
		local tw = TweenService:Create(
			grad,
			TweenInfo.new(SHEEN_SWEEP_SECONDS, UITheme.Effects.Motion.EasingStyle, UITheme.Effects.Motion.EasingDirection),
			{ Offset = SHEEN_OFFSET_END }
		)
		activeSweep = tw
		tw.Completed:Once(function(state)
			if state ~= Enum.PlaybackState.Completed or cleanedUp then
				return
			end
			task.delay(SHEEN_REST_SECONDS, startSweep)
		end)
		tw:Play()
	end

	local visibleConn = target:GetPropertyChangedSignal("Visible"):Connect(function()
		if target.Visible then
			startSweep()
		elseif activeSweep then
			activeSweep:Cancel()
		end
	end)

	if target.Visible then
		startSweep()
	end

	local function cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		visibleConn:Disconnect()
		if activeSweep then
			activeSweep:Cancel()
		end
		if sheenHost.Parent then
			sheenHost:Destroy()
		end
	end

	target.Destroying:Connect(cleanup)

	return cleanup
end

function GlassPrimitives.CreateAngledButton(props: AngledButtonProps): AngledButtonHandle
	local baseZIndex = props.ZIndex or 48

	local btn = Instance.new("TextButton")
	btn.Name = props.Name or "AngledButton"
	btn.Size = props.Size or UDim2.fromOffset(120, UITheme.Metrics.ButtonHeight)
	if props.Position then
		btn.Position = props.Position
	end
	if props.AnchorPoint then
		btn.AnchorPoint = props.AnchorPoint
	end
	if props.LayoutOrder then
		btn.LayoutOrder = props.LayoutOrder
	end
	btn.ZIndex = baseZIndex
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = props.Parent

	-- Bible §4.9 CTA ramp + HSR color hierarchy: the primary call rides the
	-- champagne-gold TabActiveStarRail ramp with a Gold.Light bevel edge and a
	-- Text.OnAccent ink label; every other action is the ButtonSlate tech plate
	-- with a hairline edge and a Text.Primary label. Explicit props always win
	-- over defaults.
	local primaryCTA = props.IsPrimaryCTA == true
	local explicitFill = props.FillGradient ~= nil or props.FillColor ~= nil
	local defaultFillGrad: ColorSequence
	local defaultStrokeColor: Color3
	local defaultTextColor: Color3
	if primaryCTA then
		defaultFillGrad = UITheme.Gradients.TabActiveStarRail.Color
		defaultStrokeColor = Accents.Gold.Light
		defaultTextColor = UITheme.Palette.Text.OnAccent
	else
		defaultFillGrad = UITheme.Gradients.ButtonSlate.Color
		defaultStrokeColor = UITheme.StrokePresets.Hairline.Color
		defaultTextColor = UITheme.Palette.Text.Primary
	end

	local plate = GlassPrimitives.CreateAngledPlate(btn, {
		Name = "AngledButtonPlate",
		Style = "Button",
		Size = UDim2.fromScale(1, 1),
		ZIndex = baseZIndex,
		BackgroundColor = props.FillColor,
		BackgroundTransparency = props.BackgroundTransparency,
		BackgroundGradient = if explicitFill then props.FillGradient else defaultFillGrad,
		StrokeColor = props.StrokeColor or defaultStrokeColor,
		StrokeThickness = props.StrokeThickness,
		StrokeTransparency = props.StrokeTransparency,
		ShowHardShadow = true,
		ShowHalftone = props.ShowHalftone,
		-- AccentRuleColor/AccentBarColor are retained no-ops (bottom rule and
		-- left bar retired); passed through so the props contract is unchanged.
		AccentRuleColor = props.AccentRuleColor,
		AccentBarColor = props.AccentBarColor,
	})

	-- Values restored by SetEnabled(true) (saved at creation time).
	local enabledFillColor: Color3? = props.FillColor
	local enabledFillGrad: ColorSequence? = if explicitFill then props.FillGradient else defaultFillGrad
	local enabledFillTransparency: number? = props.BackgroundTransparency
	-- Contrast fix: derive the label ink from the actual fill (flat color or
	-- the deep stop of the fill ramp) so bright gold ramps get Text.OnAccent
	-- and dark slate ramps keep Text.Primary.
	local creationFillRef = fillReferenceColor(props.FillColor, props.FillGradient)
	local enabledTextColor: Color3 = props.TextColor
		or (if creationFillRef ~= nil then resolveLabelTextColor(creationFillRef) else defaultTextColor)
	local enabledFillRef: Color3 = creationFillRef or sequenceEndColor(defaultFillGrad)
	local enabledStroke = {
		Color = plate.Stroke.Color,
		Thickness = plate.Stroke.Thickness,
		Transparency = plate.Stroke.Transparency,
	}

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ZIndex = baseZIndex + 5
	content.Parent = btn

	local contentPad = Instance.new("UIPadding")
	contentPad.PaddingLeft = UDim.new(0, 10)
	contentPad.PaddingRight = UDim.new(0, 10)
	contentPad.Parent = content

	local contentList = Instance.new("UIListLayout")
	contentList.FillDirection = Enum.FillDirection.Horizontal
	contentList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	contentList.VerticalAlignment = Enum.VerticalAlignment.Center
	contentList.Padding = UDim.new(0, 6)
	contentList.SortOrder = Enum.SortOrder.LayoutOrder
	contentList.Parent = content

	local icon: ImageLabel? = nil
	if props.IconKey then
		local createdIcon = AnimeIcons.CreateImage(content, props.IconKey, {
			Size = UDim2.fromOffset(props.IconSize or 14, props.IconSize or 14),
			Tint = UITheme.Palette.Text.Primary,
			DropShadow = false,
			ZIndex = baseZIndex + 6,
		})
		createdIcon.LayoutOrder = 1
		icon = createdIcon
	end

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = UITheme.Fonts.Primary
	label.TextSize = props.TextSize or UITheme.Typography.Scale.Caption.Size
	label.TextColor3 = enabledTextColor
	label.Text = props.Text
	label.LayoutOrder = 2
	label.ZIndex = baseZIndex + 6
	label.Parent = content
	-- Button labels never render below 12px (Bible §2.2 Micro floor).
	GlassPrimitives.ApplyTextConstraint(label, 12, math.max(14, props.TextSize or 18))

	-- Contrast fix: angled button labels never render a Contextual UIStroke —
	-- the thick black halo smudged ink-on-gold and Primary-on-slate text alike
	-- (Open Gear / "All (0)"). The built-in TextStroke stays pinned off and any
	-- legacy stroke is stripped; contrast comes from the fill/text pairing.
	-- TextStrokeThickness/TextStrokeColor props remain in the type as no-ops.
	local function applyLabelTextStroke(_textColor: Color3)
		clearContextualTextStroke(label)
	end
	applyLabelTextStroke(enabledTextColor)

	local action = props.OnClick
	if action then
		local click = btn.Activated:Connect(function() action() end)
		btn.Destroying:Once(function() click:Disconnect() end)
	end

	-- Manga plate hover: scale + gold-light bevel via the shared helper, no new
	-- tween code. Primary CTAs also ride the clipped StarRailSheen sweep.
	GlassPrimitives.AttachHoverScale(btn, plate.Stroke, UITheme.Effects.HoverScale, Accents.Gold.Light)

	if primaryCTA then
		GlassPrimitives.AttachButtonSheen(btn, baseZIndex + 4)
	end

	-- Bible §1.4 hover cue: dark slate/red fills lift the label to Text.Bright
	-- on hover; champagne-gold fills keep their OnAccent ink.
	btn.MouseEnter:Connect(function()
		if btn.Active and not isBrightFill(enabledFillRef) then
			label.TextColor3 = UITheme.Palette.Text.Bright
		end
	end)
	btn.MouseLeave:Connect(function()
		if btn.Active then
			label.TextColor3 = enabledTextColor
		end
	end)

	local function setText(text: string)
		label.Text = text
	end

	local function setEnabled(enabled: boolean)
		btn.Active = enabled
		btn.AutoButtonColor = false
		if enabled then
			plate.SetFill(enabledFillColor, enabledFillTransparency or 0, enabledFillGrad)
			-- Disabling forces a MetalDark gradient on; a flat enabled fill gets it back off.
			local gradObj = plate.Fill:FindFirstChild("PlateFillGradient")
			if gradObj and gradObj:IsA("UIGradient") then
				gradObj.Enabled = enabledFillGrad ~= nil
			end
			plate.Stroke.Color = enabledStroke.Color
			plate.Stroke.Thickness = enabledStroke.Thickness
			plate.Stroke.Transparency = enabledStroke.Transparency
			label.TextColor3 = enabledTextColor
			applyLabelTextStroke(enabledTextColor)
		else
			plate.SetFill(nil, 0.55, UITheme.Gradients.MetalDark.Color)
			plate.Stroke.Color = UITheme.StrokePresets.Hairline.Color
			plate.Stroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
			plate.Stroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
			label.TextColor3 = UITheme.Palette.Text.Muted
		end
	end

	local function setPreset(preset: string)
		if preset == "Gold" then
			-- HSR champagne-gold preset: tab-active ramp, gold-light edge,
			-- Text.OnAccent ink label with no text stroke (dark-on-gold).
			enabledFillColor = nil
			enabledFillGrad = UITheme.Gradients.TabActiveStarRail.Color
			enabledFillRef = sequenceEndColor(UITheme.Gradients.TabActiveStarRail.Color)
			enabledTextColor = UITheme.Palette.Text.OnAccent
			enabledStroke.Color = Accents.Gold.Light
			plate.SetFill(nil, nil, UITheme.Gradients.TabActiveStarRail.Color)
			plate.Stroke.Color = Accents.Gold.Light
			applyLabelTextStroke(enabledTextColor)
			label.TextColor3 = enabledTextColor
			return
		end
		if preset == "Red" then
			-- Destructive ramp: ButtonRed fill, Text.Primary label, no text stroke.
			local redSpec = UITheme.ButtonPresets.Red
			enabledFillColor = nil
			enabledFillGrad = UITheme.Gradients.ButtonRed.Color
			enabledFillRef = sequenceEndColor(UITheme.Gradients.ButtonRed.Color)
			enabledTextColor = UITheme.Palette.Text.Primary
			enabledStroke.Color = redSpec.Stroke
			plate.SetFill(nil, nil, UITheme.Gradients.ButtonRed.Color)
			plate.Stroke.Color = redSpec.Stroke
			applyLabelTextStroke(enabledTextColor)
			label.TextColor3 = enabledTextColor
			return
		end
		local spec = (UITheme.ButtonPresets :: any)[preset]
		if not spec then
			return
		end
		if spec.Top and spec.Bottom then
			local gradSeq = ColorSequence.new(spec.Top, spec.Bottom)
			enabledFillColor = nil
			enabledFillGrad = gradSeq
			enabledFillRef = sequenceEndColor(gradSeq)
			plate.SetFill(nil, nil, gradSeq)
		else
			enabledFillColor = spec.Bottom
			enabledFillGrad = nil
			if spec.Bottom ~= nil then
				enabledFillRef = spec.Bottom
			end
			plate.SetFill(spec.Bottom, nil, nil)
		end
		-- Contrast fix: derive the label ink from the preset fill (Text.OnAccent
		-- on bright gold/green/cyan ramps, Text.Primary on dark slate ramps).
		enabledTextColor = if spec.Bottom ~= nil then resolveLabelTextColor(spec.Bottom) else UITheme.Palette.Text.Primary
		enabledStroke.Color = spec.Stroke
		plate.Stroke.Color = spec.Stroke
		applyLabelTextStroke(enabledTextColor)
		label.TextColor3 = enabledTextColor
	end

	local function setAccent(
		fillColor: Color3,
		strokeColor: Color3?,
		fillGrad: ColorSequence?,
		strokeThickness: number?,
		strokeTransparency: number?,
		textColor: Color3?,
		bgTransparency: number?
	)
		plate.SetFill(fillColor, bgTransparency, fillGrad)
		if strokeColor then
			plate.Stroke.Color = strokeColor
		end
		if strokeThickness ~= nil then
			plate.Stroke.Thickness = strokeThickness
		end
		if strokeTransparency ~= nil then
			plate.Stroke.Transparency = strokeTransparency
		end
		-- Contrast fix: re-derive the label ink from the new fill unless the
		-- caller pins an explicit text color; never re-attach a text stroke.
		local refColor = fillReferenceColor(fillColor, fillGrad)
		if textColor then
			enabledTextColor = textColor
		elseif refColor ~= nil then
			enabledTextColor = resolveLabelTextColor(refColor)
		end
		if refColor ~= nil then
			enabledFillRef = refColor
		end
		label.TextColor3 = enabledTextColor
		applyLabelTextStroke(enabledTextColor)
	end

	local function setIconKey(artKey: string)
		if icon then
			AnimeIcons.SetImageKey(icon, artKey, false)
		else
			local createdIcon = AnimeIcons.CreateImage(content, artKey, {
				Size = UDim2.fromOffset(props.IconSize or 14, props.IconSize or 14),
				Tint = UITheme.Palette.Text.Primary,
				DropShadow = false,
				ZIndex = baseZIndex + 6,
			})
			createdIcon.LayoutOrder = 1
			icon = createdIcon
		end
	end

	if props.Disabled then
		setEnabled(false)
	end

	return {
		Button = btn,
		Label = label,
		Stroke = plate.Stroke,
		Icon = icon,
		Plate = plate,
		SetText = setText,
		SetEnabled = setEnabled,
		SetPreset = setPreset,
		SetAccent = setAccent,
		SetIconKey = setIconKey,
	}
end

return GlassPrimitives
