--!strict

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AnimeIcons = require(script.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.LivingUIMotion)

local AnimeTheme = {}

export type AccentTheme = {
	Neon: Color3,
	Light: Color3,
	Dark: Color3,
	TintBg: Color3,
	Palette: ColorSequence?,
	PaletteSpeed: number?,
	FlameTint: Color3?,
}

export type ActionPair = {
	Light: Color3,
	Dark: Color3,
	Top: Color3?,
	Bottom: Color3?,
}

export type RaritySpec = {
	Main: Color3,
	Dark: Color3,
	Bg: Color3,
}

AnimeTheme.Colors = {
	-- Layer 0: Void Obsidian Surfaces (Anime Crusaders Obsidian-First Contrast)
	ShellBg       = Color3.fromHex("#101C28"),
	ShellBgTop    = Color3.fromHex("#182A38"),
	ShellBgBottom = Color3.fromHex("#09141E"),
	HeaderBg      = Color3.fromHex("#142533"),
	DeepSlate     = Color3.fromHex("#09141E"),

	-- Layer 1: Inner Cards, Recessed Wells & Borders
	PanelBg       = Color3.fromHex("#152634"),
	CardBg        = Color3.fromHex("#182A38"),
	CardBgHover   = Color3.fromHex("#243E4D"),
	SlotBg        = Color3.fromHex("#0B1924"),
	InputBg       = Color3.fromHex("#0E1C27"),
	WellBorder    = Color3.fromHex("#2E4653"),
	Divider       = Color3.fromHex("#35505B"),
	-- Slate line/edge ramp reused by station cards, HUD and inventory (was 28 raw literals).
	SlateEdge     = Color3.fromHex("#45616D"),
	SlateMuted    = Color3.fromHex("#56737F"),
	MutedBorder   = Color3.fromHex("#3F3F46"),
	GlassEdge     = Color3.fromHex("#35505B"),

	-- Recessed near-black wells used inside station panels (was 24 raw hex literals spread
	-- across WorldStationModalsUI / HUDAndSidebarUI / StoreModalUI / GlassPrimitives).
	Ink           = Color3.fromHex("#0D1A25"),
	InkDeep       = Color3.fromHex("#09131E"),
	InkRaised     = Color3.fromHex("#1A2C39"),
	InkCard       = Color3.fromHex("#142532"),

	-- Cross-modal accent duo used by store/inventory/profile/HUD alike (37 + 21 call sites).
	AccentCyan    = Color3.fromHex("#73C7C6"),
	AccentViolet  = Color3.fromHex("#B6A1D6"),

	-- Typography & Strokes
	TextPrimary   = Color3.fromHex("#FAF4E7"),
	TextSecondary = Color3.fromHex("#DADFD8"),
	TextMuted     = Color3.fromHex("#A1B4BA"),
	TextGold      = Color3.fromHex("#E9C181"),
	TextCyan      = Color3.fromHex("#8FD8D1"),
	TextGreen     = Color3.fromHex("#80CEA5"),
	TextRed       = Color3.fromHex("#EC9086"),
	TextPink      = Color3.fromHex("#DC9CAB"),
	-- Slate ramp used for secondary body copy (was 40+ raw hex literals across modals).
	TextSoft      = Color3.fromHex("#C5D6D6"),
	TextDim       = Color3.fromHex("#A9BBC1"),
	TextFaint     = Color3.fromHex("#869EA8"),
	-- Legendary/priority accent (matches Rarity.Legendary.Main).
	AccentGold    = Color3.fromHex("#E3B975"),
	StrokeBlack   = Color3.fromHex("#000000"),

	-- Layer 2: Distinct Per-Modal Chromatic Identities
	Store = {
		Neon         = Color3.fromHex("#E9C181"),
		Light        = Color3.fromHex("#FFE066"),
		Dark         = Color3.fromHex("#C8832A"),
		TintBg       = Color3.fromHex("#1D1408"),
		Palette      = LivingUIMotion.Palettes.AnniversaryGold,
		PaletteSpeed = 48,
		FlameTint    = Color3.fromHex("#FFD45A"),
	},
	Units = {
		Neon         = Color3.fromHex("#F4FF3E"),
		Light        = Color3.fromHex("#FFE042"),
		Dark         = Color3.fromHex("#BF000F"),
		TintBg       = Color3.fromHex("#1B1208"),
		Palette      = LivingUIMotion.Palettes.UnitsFireGold,
		PaletteSpeed = 54,
		FlameTint    = Color3.fromHex("#FF9B26"),
	},
	Equipment = {
		Neon         = Color3.fromHex("#80CEA5"),
		Light        = Color3.fromHex("#2DD4BF"),
		Dark         = Color3.fromHex("#15803D"),
		TintBg       = Color3.fromHex("#0B1C14"),
		Palette      = LivingUIMotion.Palettes.EmeraldForge,
		PaletteSpeed = 54,
		FlameTint    = Color3.fromHex("#80CEA5"),
	},
	Index = {
		Neon         = Color3.fromHex("#A855F7"),
		Light        = Color3.fromHex("#C49BDF"),
		Dark         = Color3.fromHex("#521982"),
		TintBg       = Color3.fromHex("#150C24"),
		Palette      = LivingUIMotion.Palettes.VioletOrbit,
		PaletteSpeed = 75,
		FlameTint    = Color3.fromHex("#B6A1D6"),
	},
	Achievements = {
		Neon         = Color3.fromHex("#E9C181"),
		Light        = Color3.fromHex("#FDE047"),
		Dark         = Color3.fromHex("#D97706"),
		TintBg       = Color3.fromHex("#1E1608"),
		Palette      = LivingUIMotion.Palettes.AnniversaryGold,
		PaletteSpeed = 48,
		FlameTint    = Color3.fromHex("#FFB732"),
	},
	Settings = {
		Neon         = Color3.fromHex("#8FD8D1"),
		Light        = Color3.fromHex("#D5E8F6"),
		Dark         = Color3.fromHex("#0E6BFF"),
		TintBg       = Color3.fromHex("#08192C"),
		Palette      = LivingUIMotion.Palettes.FrostCyan,
		PaletteSpeed = 60,
		FlameTint    = Color3.fromHex("#74C0FC"),
	},
	Station = {
		Neon         = Color3.fromHex("#73D0F9"),
		Light        = Color3.fromHex("#67E8F9"),
		Dark         = Color3.fromHex("#6192EE"),
		TintBg       = Color3.fromHex("#0A1728"),
		Palette      = LivingUIMotion.Palettes.SummonGlobal,
		PaletteSpeed = 24,
		FlameTint    = Color3.fromHex("#8FD8D1"),
	},
	Teleport = {
		Neon         = Color3.fromHex("#8FD8D1"),
		Light        = Color3.fromHex("#D5E8F6"),
		Dark         = Color3.fromHex("#0E6BFF"),
		TintBg       = Color3.fromHex("#08192C"),
		Palette      = LivingUIMotion.Palettes.FrostCyan,
		PaletteSpeed = 60,
		FlameTint    = Color3.fromHex("#74C0FC"),
	},
	Daily = {
		Neon         = Color3.fromHex("#E9C181"),
		Light        = Color3.fromHex("#FDE047"),
		Dark         = Color3.fromHex("#D97706"),
		TintBg       = Color3.fromHex("#1E1608"),
		Palette      = LivingUIMotion.Palettes.AnniversaryGold,
		PaletteSpeed = 48,
		FlameTint    = Color3.fromHex("#FFB732"),
	},
	Inventory = {
		Neon         = Color3.fromHex("#F4FF3E"),
		Light        = Color3.fromHex("#FFE042"),
		Dark         = Color3.fromHex("#BF000F"),
		TintBg       = Color3.fromHex("#1B1208"),
		Palette      = LivingUIMotion.Palettes.UnitsFireGold,
		PaletteSpeed = 54,
		FlameTint    = Color3.fromHex("#FF9B26"),
	},
	Profile = {
		Neon         = Color3.fromHex("#A855F7"),
		Light        = Color3.fromHex("#C49BDF"),
		Dark         = Color3.fromHex("#521982"),
		TintBg       = Color3.fromHex("#150C24"),
		Palette      = LivingUIMotion.Palettes.VioletOrbit,
		PaletteSpeed = 75,
		FlameTint    = Color3.fromHex("#B6A1D6"),
	},
	Raid = {
		Neon         = Color3.fromHex("#EF4444"),
		Light        = Color3.fromHex("#FB7185"),
		Dark         = Color3.fromHex("#991B1B"),
		TintBg       = Color3.fromHex("#1E090C"),
		Palette      = LivingUIMotion.Palettes.UnitsFireGold,
		PaletteSpeed = 54,
		FlameTint    = Color3.fromHex("#EC9086"),
	},

	-- Inverted Bottom-Bright Glossy Button Palette (deeper Top -> luminous Bottom)
	ActionGreen  = { Light = Color3.fromHex("#6FED57"), Dark = Color3.fromHex("#49983B"), Top = Color3.fromHex("#49983B"), Bottom = Color3.fromHex("#6FED57") },
	ActionOrange = { Light = Color3.fromHex("#EE9A3B"), Dark = Color3.fromHex("#B36023"), Top = Color3.fromHex("#B36023"), Bottom = Color3.fromHex("#EE9A3B") },
	ActionGold   = { Light = Color3.fromHex("#F7EF6C"), Dark = Color3.fromHex("#DEAF3A"), Top = Color3.fromHex("#DEAF3A"), Bottom = Color3.fromHex("#F7EF6C") },
	ActionPurple = { Light = Color3.fromHex("#964FD2"), Dark = Color3.fromHex("#622898"), Top = Color3.fromHex("#622898"), Bottom = Color3.fromHex("#964FD2") },
	ActionRed    = { Light = Color3.fromHex("#D5344A"), Dark = Color3.fromHex("#912433"), Top = Color3.fromHex("#912433"), Bottom = Color3.fromHex("#D5344A") },
	ActionCyan   = { Light = Color3.fromHex("#8FD8D1"), Dark = Color3.fromHex("#0E6BFF"), Top = Color3.fromHex("#0E6BFF"), Bottom = Color3.fromHex("#8FD8D1") },
	ActionSlate  = { Light = Color3.fromHex("#262830"), Dark = Color3.fromHex("#1A1C24"), Top = Color3.fromHex("#262830"), Bottom = Color3.fromHex("#1A1C24") },

	-- Rarity Spectrum (Mythical cycles 360 rainbow; Secret stays static ominous Blood-Crimson)
	Rarity = {
		Common    = { Main = Color3.fromHex("#C5D6D6"), Dark = Color3.fromHex("#56737F"), Bg = Color3.fromHex("#14161E") },
		Uncommon  = { Main = Color3.fromHex("#80CEA5"), Dark = Color3.fromHex("#15803D"), Bg = Color3.fromHex("#0D1E15") },
		Rare      = { Main = Color3.fromHex("#60A5FA"), Dark = Color3.fromHex("#1D4ED8"), Bg = Color3.fromHex("#0D172B") },
		Epic      = { Main = Color3.fromHex("#A855F7"), Dark = Color3.fromHex("#6D28D9"), Bg = Color3.fromHex("#18102A") },
		Legendary = { Main = Color3.fromHex("#E3B975"), Dark = Color3.fromHex("#D97706"), Bg = Color3.fromHex("#23170A") },
		Mythical  = { Main = Color3.fromHex("#F43F5E"), Dark = Color3.fromHex("#9F1239"), Bg = Color3.fromHex("#2A0A18") },
		Secret    = { Main = Color3.fromHex("#DC2626"), Dark = Color3.fromHex("#450A0A"), Bg = Color3.fromHex("#160406") },
		Craft     = { Main = Color3.fromHex("#73C7C6"), Dark = Color3.fromHex("#0E7490"), Bg = Color3.fromHex("#0B1C26") },
	} :: { [string]: RaritySpec },

	-- Potential Ranks (D -> S)
	Potential = {
		D = Color3.fromHex("#A9BBC1"),
		C = Color3.fromHex("#80CEA5"),
		B = Color3.fromHex("#73C7C6"),
		A = Color3.fromHex("#B6A1D6"),
		S = Color3.fromHex("#FDE047"),
	} :: { [string]: Color3 },

	-- Stat Accents
	StatHP  = Color3.fromHex("#22C55E"),
	StatDMG = Color3.fromHex("#EF4444"),
	StatSPD = Color3.fromHex("#06B6D4"),
}

-- ============================================================================
-- DESIGN TOKENS: one source for shape, spacing and motion timing
-- ============================================================================
AnimeTheme.Tokens = {
	PaletteGain = 0.36,
	Radius = {
		Chip = UDim.new(0, 8),
		Card = UDim.new(0, 12),
		Panel = UDim.new(0, 16),
		Pill = UDim.new(1, 0),
	},
	Space = {
		Xs = 4,
		Sm = 8,
		Md = 12,
		Lg = 18,
		Xl = 24,
	},
	Motion = {
		-- Hover/press stay under 0.15s so input feels instant; opens run slower.
		Hover = 0.08,
		Press = 0.07,
		Open = 0.22,
		Close = 0.16,
		Easing = Enum.EasingStyle.Quad,
	},
}

-- ============================================================================
-- UTILITIES: CORNERS, STROKES, GRADIENTS, SCROLLING & TYPOGRAPHY
-- ============================================================================
function AnimeTheme.AddCorner(parent: Instance, radius: UDim): UICorner
	local existing = parent:FindFirstChildOfClass("UICorner")
	if existing then
		existing.CornerRadius = radius
		return existing
	end
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function AnimeTheme.ApplyTextStroke(obj: TextLabel | TextButton | TextBox, thickness: number?, color: Color3?): UIStroke
	local sc = color or AnimeTheme.Colors.StrokeBlack
	local sLum = 0.299 * sc.R + 0.587 * sc.G + 0.114 * sc.B
	local s: UIStroke? = nil
	for _, ch in ipairs(obj:GetChildren()) do
		if ch:IsA("UIStroke") and ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			s = ch
			break
		end
	end
	if not s then
		local created = Instance.new("UIStroke")
		created.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		created.LineJoinMode = Enum.LineJoinMode.Round
		created.Parent = obj
		s = created
	end
	local stroke = s :: UIStroke
	stroke.Thickness = thickness or 1.8
	stroke.Color = sc
	local function syncStroke()
		local tc = obj.TextColor3
		local lum = 0.299 * tc.R + 0.587 * tc.G + 0.114 * tc.B
		local darkOnDark = (lum < 0.45 and sLum < 0.35)
		stroke.Enabled = not darkOnDark
		stroke.Transparency = if darkOnDark then 1 else 0
		if darkOnDark then
			obj.TextStrokeTransparency = 1
		end
	end
	syncStroke()
	if not stroke:GetAttribute("SyncedTextColor") then
		stroke:SetAttribute("SyncedTextColor", true)
		obj:GetPropertyChangedSignal("TextColor3"):Connect(syncStroke)
	end
	return stroke
end

function AnimeTheme.ApplyTextConstraint(
	lbl: TextLabel | TextButton | TextBox,
	minSize: number?,
	maxSize: number?
): UITextSizeConstraint
	lbl.TextScaled = true
	local existing = lbl:FindFirstChildOfClass("UITextSizeConstraint")
	if existing then
		existing.MinTextSize = minSize or 8
		existing.MaxTextSize = maxSize or 18
		return existing
	end
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = minSize or 8
	c.MaxTextSize = maxSize or 18
	c.Parent = lbl
	return c
end

function AnimeTheme.AddGradient(parent: Instance, c0: Color3, c1: Color3, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c0, c1)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

-- Shared station-header furniture: 4px accent rule with a vertical fade and an optional
-- 1px hairline along the panel edge. Forge and the summon hero both use it, so every
-- station header reads as one system instead of per-panel decoration.
function AnimeTheme.AddHeaderAccent(
	parent: GuiObject,
	accent: Color3,
	opts: { Height: number?, Offset: number?, X: number?, ZIndex: number?, Hairline: boolean?, HairlineParent: GuiObject? }?
): Frame
	local cfg: { Height: number?, Offset: number?, X: number?, ZIndex: number?, Hairline: boolean?, HairlineParent: GuiObject? } = opts or {}
	local rule = Instance.new("Frame")
	rule.Name = "HeaderAccentRule"
	rule.Position = UDim2.fromOffset(cfg.X or 0, cfg.Offset or 10)
	rule.Size = UDim2.fromOffset(4, cfg.Height or 22)
	rule.BackgroundColor3 = accent
	rule.BorderSizePixel = 0
	rule.ZIndex = cfg.ZIndex or 52
	rule.Parent = parent
	AnimeTheme.AddCorner(rule, UDim.new(1, 0))
	AnimeTheme.AddGradient(rule, accent, accent:Lerp(Color3.new(0, 0, 0), 0.55), 90)

	if cfg.Hairline then
		local hair = Instance.new("Frame")
		hair.Name = "HeaderHairline"
		hair.AnchorPoint = Vector2.new(0, 1)
		hair.Position = UDim2.new(0, 0, 1, 0)
		hair.Size = UDim2.new(1, 0, 0, 1)
		hair.BackgroundColor3 = accent
		hair.BackgroundTransparency = 0.55
		hair.BorderSizePixel = 0
		hair.ZIndex = cfg.ZIndex or 52
		hair.Parent = cfg.HairlineParent or parent
	end
	return rule
end

function AnimeTheme.AddGlassStroke(
	target: Instance,
	color: Color3?,
	thickness: number?,
	transparency: number?
): UIStroke
	for _, ch in ipairs(target:GetChildren()) do
		if ch:IsA("UIStroke") and ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Border and ch.Name ~= "GlowStroke" then
			ch.Color = color or AnimeTheme.Colors.GlassEdge
			ch.Thickness = thickness or 1.0
			ch.Transparency = transparency or 0.85
			return ch
		end
	end
	local s = Instance.new("UIStroke")
	s.Name = "BorderStroke"
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Color = color or AnimeTheme.Colors.GlassEdge
	s.Thickness = thickness or 1.0
	s.Transparency = transparency or 0.85
	s.Parent = target
	return s
end

local BOLD_ITALIC_FONT_FACE = Font.new(
	"rbxasset://fonts/families/Montserrat.json",
	Enum.FontWeight.ExtraBold,
	Enum.FontStyle.Italic
)

function AnimeTheme.ApplyBoldItalicFont(obj: TextLabel | TextButton)
	local ok = pcall(function()
		obj.FontFace = BOLD_ITALIC_FONT_FACE
	end)
	if not ok then
		obj.Font = Enum.Font.BuilderSansExtraBold
	end
end

function AnimeTheme.AddNeonStroke(
	target: Instance,
	c0: Color3,
	c1: Color3,
	thickness: number?,
	rotatingSpeed: number?
): (UIStroke, UIGradient)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "NeonStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = thickness or 2.0
	stroke.Transparency = 0
	stroke.Parent = target

	if rotatingSpeed and rotatingSpeed > 0 then
		local seq = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, c0),
			ColorSequenceKeypoint.new(0.5, c1),
			ColorSequenceKeypoint.new(1.0, c0),
		})
		local grad = LivingUIMotion.AttachRotatingGradient(stroke, seq, rotatingSpeed, 0)
		return stroke, grad
	end

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(c0, c1)
	grad.Rotation = 90
	grad.Parent = stroke
	return stroke, grad
end

function AnimeTheme.AttachCardHoverSnap(frame: GuiObject, stroke: UIStroke)
	if frame:GetAttribute("CardHoverSnapBound") then
		return
	end
	frame:SetAttribute("CardHoverSnapBound", true)

	local savedColor = stroke.Color
	local savedThickness = stroke.Thickness
	local savedTransparency = stroke.Transparency
	local savedGradEnabled: boolean? = nil

	frame.MouseEnter:Connect(function()
		if not stroke.Parent then
			return
		end
		savedColor = stroke.Color
		savedThickness = stroke.Thickness
		savedTransparency = stroke.Transparency
		local grad = stroke:FindFirstChildOfClass("UIGradient")
		if grad then
			savedGradEnabled = grad.Enabled
			grad.Enabled = false
		else
			savedGradEnabled = nil
		end
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 2
		stroke.Transparency = 0
	end)

	frame.MouseLeave:Connect(function()
		if not stroke.Parent then
			return
		end
		local grad = stroke:FindFirstChildOfClass("UIGradient")
		if grad and savedGradEnabled ~= nil then
			grad.Enabled = savedGradEnabled
		end
		stroke.Color = savedColor
		stroke.Thickness = savedThickness
		stroke.Transparency = savedTransparency
	end)
end

function AnimeTheme.StyleScrollingFrame(sf: ScrollingFrame)
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ScrollBarImageTransparency = 1
	sf.ScrollBarThickness = 4
	sf.TopImage = ""
	sf.MidImage = ""
	sf.BottomImage = ""
end

function AnimeTheme.FormatNumber(n: number): string
	local rounded = math.floor(n)
	local formatted = tostring(rounded)
	while true do
		local nextStr, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = nextStr
		if k == 0 then
			break
		end
	end
	return formatted
end

function AnimeTheme.FormatCompact(n: number): string
	local val = math.max(0, n)
	if val < 10000 then
		return AnimeTheme.FormatNumber(val)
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

-- ============================================================================
-- MICRO-INTERACTIONS: SPRING HOVER, GLOW SWEEP, SPARK BURST & BREATHING CTA
-- ============================================================================
function AnimeTheme.PlayClickSFX(soundName: string?)
	pcall(function()
		local name = soundName or "SFX_Button"
		local sfx = SoundService:FindFirstChild(name)
		if sfx and sfx:IsA("Sound") then
			sfx:Play()
		end
	end)
end

function AnimeTheme.AttachGlowSweep(_target: GuiObject, _cornerRadius: UDim?, _zIndex: number?): () -> ()
	return function() end
end

function AnimeTheme.EmitSparkBurst(target: GuiObject, sparkColor: Color3?)
	if not target.Parent or not target.Visible then
		return
	end
	local col = sparkColor or AnimeTheme.Colors.TextGold
	local baseZ = target.ZIndex + 20
	local count = 6
	for i = 1, count do
		local spark = Instance.new("Frame")
		spark.Name = "UISparkFX"
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.Position = UDim2.fromScale(0.5, 0.5)
		spark.Size = UDim2.fromOffset(7, 7)
		spark.Rotation = 45
		spark.BackgroundColor3 = if (i % 2 == 0) then Color3.new(1, 1, 1) else col
		spark.BackgroundTransparency = 0.05
		spark.BorderSizePixel = 0
		spark.ZIndex = baseZ
		spark.Parent = target
		AnimeTheme.AddCorner(spark, UDim.new(0.2, 0))

		local angle = ((i - 1) / count) * math.pi * 2 + 0.25
		local dist = 24 + (i % 2) * 10
		local dx = math.cos(angle) * dist
		local dy = math.sin(angle) * dist

		local tw = TweenService:Create(spark, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.round(dx), 0.5, math.round(dy)),
			Size = UDim2.fromOffset(2, 2),
			Rotation = 135,
			BackgroundTransparency = 1,
		})
		tw.Completed:Connect(function()
			if spark.Parent then
				spark:Destroy()
			end
		end)
		tw:Play()
	end
end

type ButtonMotionState = {
	Scale: UIScale,
	Hovered: boolean,
	Pressed: boolean,
	Breathing: boolean,
	BreathTween: Tween?,
	ScaleTween: Tween?,
	HoverScale: number,
	PressScale: number,
	Stroke: UIStroke?,
	BaseThickness: number,
	BaseColor: Color3,
	BaseTransparency: number,
	SnapWhiteHover: boolean,
	SavedGradEnabled: boolean?,
	IconObj: GuiObject?,
	BaseIconPos: UDim2?,
	TriggerSweep: (() -> ())?,
	SparkOnClick: boolean,
	SparkColor: Color3?,
}

local motionStates: { [GuiObject]: ButtonMotionState } = {}

local function getOrCreateSingleScale(target: GuiObject): UIScale
	for _, ch in ipairs(target:GetChildren()) do
		if ch:IsA("UIScale") then
			return ch
		end
	end
	local sc = Instance.new("UIScale")
	sc.Name = "InteractiveScale"
	sc.Scale = 1
	sc.Parent = target
	return sc
end

local function computeSafeHoverScale(scaleTarget: GuiObject, desiredScale: number, curScale: number): number
	if desiredScale <= 1.0 then
		return 1.0
	end
	-- Full-width list-row cards inside clipped scrolls highlight with GlowSweep + neon stroke (never expand outside row width)
	if scaleTarget.Size.X.Scale >= 0.85 and scaleTarget.Size.Y.Offset > 0 and scaleTarget.Size.Y.Offset <= 110 then
		return 1.0
	end
	local absSz = scaleTarget.AbsoluteSize
	if absSz.X <= 4 or absSz.Y <= 4 then
		return math.min(desiredScale, 1.02)
	end
	local safeCur = math.max(0.05, curScale)
	local baseW = absSz.X / safeCur
	local baseH = absSz.Y / safeCur
	local pos = scaleTarget.AbsolutePosition
	local ax = scaleTarget.AnchorPoint.X
	local ay = scaleTarget.AnchorPoint.Y
	local unscaledPosX = if curScale ~= 1 then (pos.X + absSz.X * ax - baseW * ax) else pos.X
	local unscaledPosY = if curScale ~= 1 then (pos.Y + absSz.Y * ay - baseH * ay) else pos.Y

	local parent = scaleTarget.Parent
	local hasLayout = parent ~= nil and (parent:FindFirstChildOfClass("UIGridLayout") ~= nil or parent:FindFirstChildOfClass("UIListLayout") ~= nil)
	local expandLeftFrac = if hasLayout then math.max(ax, 0) else ax
	local expandRightFrac = if hasLayout then 1.0 else (1.0 - ax)
	local expandTopFrac = if hasLayout then math.max(ay, 0) else ay
	local expandBottomFrac = if hasLayout then 1.0 else (1.0 - ay)

	local strokePad = 3
	local maxScale = desiredScale
	local anc: Instance? = parent
	while anc do
		if anc:IsA("ScreenGui") then
			break
		end
		if anc:IsA("GuiObject") and anc.ClipsDescendants then
			local aPos = anc.AbsolutePosition
			local aSz = anc.AbsoluteSize
			if aSz.X > 4 and aSz.Y > 4 then
				local availLeft = math.max(0, unscaledPosX - aPos.X - strokePad)
				local availRight = math.max(0, (aPos.X + aSz.X) - (unscaledPosX + baseW) - strokePad)
				local availTop = math.max(0, unscaledPosY - aPos.Y - strokePad)
				local availBottom = math.max(0, (aPos.Y + aSz.Y) - (unscaledPosY + baseH) - strokePad)

				if expandLeftFrac > 0.001 then
					maxScale = math.min(maxScale, 1 + availLeft / (baseW * expandLeftFrac))
				end
				if expandRightFrac > 0.001 then
					maxScale = math.min(maxScale, 1 + availRight / (baseW * expandRightFrac))
				end
				if expandTopFrac > 0.001 then
					maxScale = math.min(maxScale, 1 + availTop / (baseH * expandTopFrac))
				end
				if expandBottomFrac > 0.001 then
					maxScale = math.min(maxScale, 1 + availBottom / (baseH * expandBottomFrac))
				end
			end
		end
		anc = anc.Parent
	end
	return math.clamp(maxScale, 1.0, desiredScale)
end

local function tweenMotionScale(st: ButtonMotionState, targetScale: number, duration: number, style: Enum.EasingStyle, dir: Enum.EasingDirection)
	if st.ScaleTween then
		st.ScaleTween:Cancel()
		st.ScaleTween = nil
	end
	if st.BreathTween then
		st.BreathTween:Cancel()
		st.BreathTween = nil
	end
	local tw = TweenService:Create(st.Scale, TweenInfo.new(duration, style, dir), {
		Scale = targetScale,
	})
	st.ScaleTween = tw
	tw:Play()
end

local function resumeBreathingIfIdle(btn: GuiObject, st: ButtonMotionState)
	if not st.Breathing or st.Hovered or st.Pressed or not btn.Parent then
		return
	end
	if st.BreathTween then
		st.BreathTween:Cancel()
	end
	st.Scale.Scale = 1.0
	local safeBreath = computeSafeHoverScale(btn, math.min(1.025, math.max(1.0, st.HoverScale)), 1.0)
	if safeBreath <= 1.001 then
		return
	end
	local tw = TweenService:Create(
		st.Scale,
		TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = safeBreath }
	)
	st.BreathTween = tw
	tw:Play()
end

local function isEffectivelyVisible(gui: GuiObject): boolean
	local cur: Instance? = gui
	while cur do
		if cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		elseif cur:IsA("LayerCollector") then
			if not cur.Enabled then
				return false
			end
		end
		cur = cur.Parent
	end
	return true
end

-- Resets hover/press state when a button or any ancestor container hides (Roblox skips MouseLeave).
local function bindAncestorHiddenReset(gui: GuiObject, onHidden: () -> ())
	local conns: { RBXScriptConnection } = {}
	local function clearConns()
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		table.clear(conns)
	end
	local function rebind()
		clearConns()
		local cur: Instance? = gui
		while cur do
			if cur:IsA("GuiObject") then
				table.insert(conns, cur:GetPropertyChangedSignal("Visible"):Connect(function()
					if not isEffectivelyVisible(gui) then
						onHidden()
					end
				end))
			elseif cur:IsA("LayerCollector") then
				table.insert(conns, cur:GetPropertyChangedSignal("Enabled"):Connect(function()
					if not isEffectivelyVisible(gui) then
						onHidden()
					end
				end))
			end
			cur = cur.Parent
		end
	end
	rebind()
	local ancConn = gui.AncestryChanged:Connect(function()
		rebind()
		if not isEffectivelyVisible(gui) then
			onHidden()
		end
	end)
	gui.Destroying:Connect(function()
		clearConns()
		ancConn:Disconnect()
	end)
end

export type InteractiveOpts = {
	ScaleTarget: GuiObject?,
	Stroke: UIStroke?,
	IconObj: GuiObject?,
	HoverScale: number?,
	PressScale: number?,
	EnableGlowSweep: boolean?,
	SweepCorner: UDim?,
	SparkOnClick: boolean?,
	SparkColor: Color3?,
	PlaySFXOnClick: boolean?,
	SnapWhiteHover: boolean?,
}

function AnimeTheme.AttachInteractiveButton(btn: GuiObject, opts: InteractiveOpts?)
	local existing = motionStates[btn]
	if existing then
		if opts and opts.HoverScale ~= nil then
			existing.HoverScale = opts.HoverScale
		end
		if opts and opts.SparkOnClick ~= nil then
			existing.SparkOnClick = opts.SparkOnClick
		end
		if opts and opts.SparkColor ~= nil then
			existing.SparkColor = opts.SparkColor
		end
		if opts and opts.SnapWhiteHover ~= nil then
			existing.SnapWhiteHover = opts.SnapWhiteHover
		end
		return
	end

	local scaleTarget = if opts and opts.ScaleTarget then opts.ScaleTarget else btn
	local sc = getOrCreateSingleScale(scaleTarget)

	local stroke: UIStroke? = if opts and opts.Stroke then opts.Stroke else nil
	local baseThick = if stroke then stroke.Thickness else 2.0
	local baseCol = if stroke then stroke.Color else AnimeTheme.Colors.GlassEdge
	local baseTrans = if stroke then stroke.Transparency else 0
	local iconObj: GuiObject? = if opts and opts.IconObj then opts.IconObj else nil
	local baseIconPos: UDim2? = if iconObj then iconObj.Position else nil

	local triggerSweep: (() -> ())? = nil

	local st: ButtonMotionState = {
		Scale = sc,
		Hovered = false,
		Pressed = false,
		Breathing = false,
		BreathTween = nil,
		ScaleTween = nil,
		HoverScale = if opts and opts.HoverScale then opts.HoverScale else 1.025,
		PressScale = if opts and opts.PressScale then opts.PressScale else 0.94,
		Stroke = stroke,
		BaseThickness = baseThick,
		BaseColor = baseCol,
		BaseTransparency = baseTrans,
		SnapWhiteHover = if opts and opts.SnapWhiteHover ~= nil then opts.SnapWhiteHover else false,
		SavedGradEnabled = nil,
		IconObj = iconObj,
		BaseIconPos = baseIconPos,
		TriggerSweep = triggerSweep,
		SparkOnClick = if opts and opts.SparkOnClick == true then true else false,
		SparkColor = if opts then opts.SparkColor else nil,
	}
	motionStates[btn] = st

	btn.Destroying:Connect(function()
		if st.BreathTween then st.BreathTween:Cancel() end
		if st.ScaleTween then st.ScaleTween:Cancel() end
		motionStates[btn] = nil
	end)

	btn.MouseEnter:Connect(function()
		if btn:IsA("GuiButton") and not btn.Active then
			return
		end
		st.Hovered = true
		if not st.Pressed then
			local safeHover = computeSafeHoverScale(scaleTarget, st.HoverScale, st.Scale.Scale)
			tweenMotionScale(st, safeHover, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
		if st.Stroke and st.Stroke.Parent then
			if st.SnapWhiteHover then
				local grad = st.Stroke:FindFirstChildOfClass("UIGradient")
				if grad then
					st.SavedGradEnabled = grad.Enabled
					grad.Enabled = false
				else
					st.SavedGradEnabled = nil
				end
				st.Stroke.Color = Color3.new(1, 1, 1)
				st.Stroke.Thickness = 2
				st.Stroke.Transparency = 0
			else
				local bright = st.Stroke.Color:Lerp(Color3.new(1, 1, 1), 0.35)
				TweenService:Create(st.Stroke, TweenInfo.new(0.14), {
					Thickness = st.BaseThickness + 0.8,
					Color = bright,
				}):Play()
			end
		end
		if st.IconObj and st.IconObj.Parent and st.BaseIconPos then
			local bp = st.BaseIconPos
			TweenService:Create(st.IconObj, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.new(bp.X.Scale, bp.X.Offset, bp.Y.Scale, bp.Y.Offset - 2),
				Rotation = 2,
			}):Play()
		end
		if st.TriggerSweep then
			st.TriggerSweep()
		end
	end)

	local function resetHoverVisuals(instant: boolean)
		st.Hovered = false
		st.Pressed = false
		if st.Stroke and st.Stroke.Parent then
			if st.SnapWhiteHover or instant then
				local grad = st.Stroke:FindFirstChildOfClass("UIGradient")
				if grad and st.SavedGradEnabled ~= nil then
					grad.Enabled = st.SavedGradEnabled
				end
				st.Stroke.Color = st.BaseColor
				st.Stroke.Thickness = st.BaseThickness
				st.Stroke.Transparency = st.BaseTransparency
			else
				TweenService:Create(st.Stroke, TweenInfo.new(0.14), {
					Thickness = st.BaseThickness,
					Color = st.BaseColor,
				}):Play()
			end
		end
		if st.IconObj and st.IconObj.Parent and st.BaseIconPos then
			if instant then
				st.IconObj.Position = st.BaseIconPos
				st.IconObj.Rotation = 0
			else
				TweenService:Create(st.IconObj, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = st.BaseIconPos,
					Rotation = 0,
				}):Play()
			end
		end
		if instant then
			if st.ScaleTween then
				st.ScaleTween:Cancel()
				st.ScaleTween = nil
			end
			st.Scale.Scale = 1.0
		elseif st.Breathing then
			tweenMotionScale(st, 1.0, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(0.15, function()
				resumeBreathingIfIdle(btn, st)
			end)
		else
			tweenMotionScale(st, 1.0, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end

	btn.MouseLeave:Connect(function()
		resetHoverVisuals(false)
	end)

	bindAncestorHiddenReset(btn, function()
		if st.Hovered or st.Pressed or math.abs(st.Scale.Scale - 1.0) > 0.001 then
			resetHoverVisuals(true)
		end
	end)

	if btn:IsA("GuiButton") then
		btn.MouseButton1Down:Connect(function()
			if not btn.Active then
				return
			end
			st.Pressed = true
			tweenMotionScale(st, st.PressScale, 0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)

		local function handleRelease()
			if not st.Pressed then
				return
			end
			st.Pressed = false
			if st.SparkOnClick then
				AnimeTheme.EmitSparkBurst(btn, st.SparkColor)
			end
			if not opts or opts.PlaySFXOnClick ~= false then
				AnimeTheme.PlayClickSFX("SFX_Button")
			end
			local restScale = if st.Hovered then computeSafeHoverScale(scaleTarget, st.HoverScale, st.Scale.Scale) else 1.0
			local overshoot = computeSafeHoverScale(scaleTarget, math.min(1.015, math.max(1.0, st.HoverScale)), st.Scale.Scale)
			tweenMotionScale(st, overshoot, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(0.08, function()
				if btn.Parent and not st.Pressed then
					tweenMotionScale(st, restScale, 0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					if st.Breathing and not st.Hovered then
						task.delay(0.11, function()
							resumeBreathingIfIdle(btn, st)
						end)
					end
				end
			end)
		end

		btn.MouseButton1Up:Connect(handleRelease)
	end
end

function AnimeTheme.SetButtonBaseStroke(btn: GuiObject, color: Color3, thickness: number?, transparency: number?)
	local st = motionStates[btn]
	if st then
		st.BaseColor = color
		if thickness ~= nil then
			st.BaseThickness = thickness
		end
		if transparency ~= nil then
			st.BaseTransparency = transparency
		end
		if st.Stroke and st.Stroke.Parent and not st.Hovered then
			st.Stroke.Color = color
			if thickness ~= nil then
				st.Stroke.Thickness = thickness
			end
			if transparency ~= nil then
				st.Stroke.Transparency = transparency
			end
		end
	end
end

function AnimeTheme.AttachCardHover(card: GuiObject, stroke: UIStroke?, iconObj: GuiObject?, hoverScale: number?)
	AnimeTheme.AttachInteractiveButton(card, {
		Stroke = stroke,
		IconObj = iconObj,
		HoverScale = hoverScale or 1.025,
		PressScale = 0.96,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0, 10),
		PlaySFXOnClick = false,
		SnapWhiteHover = true,
	})
end

function AnimeTheme.AttachBreathingCTA(target: GuiObject, active: boolean)
	local st = motionStates[target]
	if not st then
		AnimeTheme.AttachInteractiveButton(target, {
			HoverScale = 1.025,
			PressScale = 0.94,
			EnableGlowSweep = true,
		})
		st = motionStates[target]
	end
	if not st then
		return
	end
	if st.Breathing == active then
		return
	end
	st.Breathing = active
	if active then
		resumeBreathingIfIdle(target, st)
	else
		if st.BreathTween then
			st.BreathTween:Cancel()
			st.BreathTween = nil
		end
		if not st.Hovered and not st.Pressed then
			tweenMotionScale(st, 1.0, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end
end

function AnimeTheme.TriggerScreenFeedback(flashColor: Color3?)
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local pgui = lp:FindFirstChildOfClass("PlayerGui")
	local rootGui = if pgui then pgui:FindFirstChild("SimulatorUIRoot") else nil
	if not rootGui or not rootGui:IsA("ScreenGui") then
		return
	end

	-- Screen edge / flash overlay (non-blinding: Transparency = 0.80 -> 1.0)
	local flash = rootGui:FindFirstChild("CombatFeedbackFlash")
	if not flash or not flash:IsA("Frame") then
		local f = Instance.new("Frame")
		f.Name = "CombatFeedbackFlash"
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = flashColor or Color3.new(1, 1, 1)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Active = false
		f.ZIndex = 128
		f.Parent = rootGui
		flash = f
	end
	if flash and flash:IsA("Frame") then
		flash.BackgroundColor3 = flashColor or Color3.new(1, 1, 1)
		flash.BackgroundTransparency = 0.82
		TweenService:Create(flash, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end

	-- Subtle HUD micro-shake (-3..+3px for 0.15s)
	local hud = rootGui:FindFirstChild("HUDLayer")
	if hud and hud:IsA("Frame") then
		task.spawn(function()
			local offsets = {
				Vector2.new(-3, 2),
				Vector2.new(3, -2),
				Vector2.new(-2, -2),
				Vector2.new(2, 1),
				Vector2.new(0, 0),
			}
			for _, off in ipairs(offsets) do
				if not hud.Parent then
					break
				end
				hud.Position = UDim2.new(0.5, off.X, 0.5, off.Y)
				task.wait(0.03)
			end
			if hud.Parent then
				hud.Position = UDim2.fromScale(0.5, 0.5)
			end
		end)
	end
end

-- ============================================================================
-- HOTKEY BADGE HELPER (CIRCULAR BLACK BREAKOUT PILL STRADDLING TOP-LEFT)
-- ============================================================================
local function createHotkeyBadge(parent: Instance, hotkey: string, zIndex: number): Frame
	local badge = Instance.new("Frame")
	badge.Name = "HotkeyBadge"
	badge.Position = UDim2.fromOffset(-6, -6)
	badge.Size = UDim2.fromOffset(22, 22)
	badge.BackgroundColor3 = Color3.fromHex("#09141E")
	badge.BackgroundTransparency = 0.04
	badge.BorderSizePixel = 0
	badge.ZIndex = zIndex
	badge.Parent = parent
	AnimeTheme.AddCorner(badge, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(badge, Color3.fromHex("#DADFD8"), 1.5, 0.20)

	local hkLbl = Instance.new("TextLabel")
	hkLbl.Size = UDim2.fromScale(1, 1)
	hkLbl.BackgroundTransparency = 1
	hkLbl.Font = Enum.Font.BuilderSansExtraBold
	hkLbl.TextSize = 11
	hkLbl.TextColor3 = Color3.new(1, 1, 1)
	hkLbl.Text = hotkey
	hkLbl.ZIndex = zIndex + 1
	hkLbl.Parent = badge
	AnimeTheme.ApplyTextConstraint(hkLbl, 8, 11)
	AnimeTheme.ApplyTextStroke(hkLbl, 1.8, Color3.new(0, 0, 0))

	return badge
end

local function createRadialSpotlight(parent: Instance, color: Color3, zIndex: number, _sizeScale: number?, alpha: number?): Frame
	local peakAlpha = math.clamp(alpha or 0.78, 0.65, 0.92)
	local glow = Instance.new("Frame")
	glow.Name = "RadialSpotlight"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundColor3 = color
	glow.BackgroundTransparency = 0
	glow.BorderSizePixel = 0
	glow.Active = false
	glow.ZIndex = zIndex
	glow.Parent = parent
	AnimeTheme.AddCorner(glow, UDim.new(0, 10))

	local grad = Instance.new("UIGradient")
	grad.Name = "SoftGlowGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.20), color)
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, peakAlpha),
		NumberSequenceKeypoint.new(0.45, math.clamp(peakAlpha + 0.12, 0, 1)),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	grad.Parent = glow

	return glow
end

-- ============================================================================
-- 1. LAYER-1 CARDS & RARITY SLOT CARDS (OBSIDIAN + RADIAL SPOTLIGHT)
-- ============================================================================
export type InnerCardOpts = {
	Iridescent: boolean?,
	EnableHoverSnap: boolean?,
	SpotlightAlpha: number?,
}

function AnimeTheme.CreateInnerCard(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	tintColor: Color3?,
	zIndex: number?,
	anchorPoint: Vector2?,
	opts: InnerCardOpts?
): Frame
	local z = zIndex or 46
	local accent = tintColor or AnimeTheme.Colors.Divider
	local isAccentVivid = (tintColor ~= nil and tintColor ~= AnimeTheme.Colors.Divider and tintColor ~= AnimeTheme.Colors.WellBorder)

	local container = Instance.new("Frame")
	container.Name = "AIInnerCard"
	container.Size = size
	container.Position = pos
	container.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	container.BackgroundColor3 = Color3.fromHex("#131620")
	container.BackgroundTransparency = 0.08
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent

	AnimeTheme.AddCorner(container, UDim.new(0, 10))

	if isAccentVivid then
		createRadialSpotlight(container, accent, z + 1, 0.72, if opts and opts.SpotlightAlpha then opts.SpotlightAlpha else 0.86)
	end

	local stroke = Instance.new("UIStroke")
	stroke.Name = "CardStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = if isAccentVivid then 1.8 else 1.4
	stroke.Transparency = if isAccentVivid then 0.18 else 0.35
	stroke.Color = if isAccentVivid then accent else Color3.fromHex("#343A4E")
	stroke.Parent = container

	if opts and opts.Iridescent then
		LivingUIMotion.AttachChromaSweep(stroke, LivingUIMotion.Palettes.IridescentChroma, 0.75, 0, 22)
	else
		local sGrad = Instance.new("UIGradient")
		sGrad.Name = "StrokeGradient"
		sGrad.Rotation = 90
		sGrad.Color = ColorSequence.new(accent, accent:Lerp(Color3.fromHex("#243E4D"), 0.58))
		sGrad.Parent = stroke
	end

	if opts and opts.EnableHoverSnap then
		AnimeTheme.AttachCardHoverSnap(container, stroke)
	end

	return container
end

export type SlotCardOpts = {
	Iridescent: boolean?,
	IsRainbow: boolean?,
	PhaseDeg: number?,
	EnableHoverSnap: boolean?,
}

export type SlotCardHandle = {
	Root: Frame,
	Inner: Frame,
	Stroke: UIStroke,
	SetRarityColor: (color: Color3, bgTint: Color3?) -> (),
}

function AnimeTheme.CreateSlotCard(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	rarityColor: Color3,
	zIndex: number?,
	bgTint: Color3?,
	opts: SlotCardOpts?
): SlotCardHandle
	local z = zIndex or 48
	local root = Instance.new("Frame")
	root.Name = "AISlotCard"
	root.Size = size
	root.Position = pos
	root.BackgroundColor3 = if bgTint then bgTint:Lerp(Color3.fromHex("#0B0D12"), 0.70) else Color3.fromHex("#0B0D12")
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.ZIndex = z
	root.Parent = parent
	AnimeTheme.AddCorner(root, UDim.new(0, 10))

	local slotFrameImg = AnimeIcons.CreateImage(root, "Chrome_SlotFrame", {
		Name = "SlotFrameAI",
		Size = UDim2.fromScale(1, 1),
		UseSlice = true,
		Tint = rarityColor:Lerp(Color3.new(1, 1, 1), 0.38),
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = z,
	})

	local spotlight = createRadialSpotlight(root, rarityColor, z + 1, 0.80, 0.78)

	local slotStroke = Instance.new("UIStroke")
	slotStroke.Name = "SlotStroke"
	slotStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	slotStroke.LineJoinMode = Enum.LineJoinMode.Round
	slotStroke.Thickness = 1.5
	slotStroke.Transparency = if opts and (opts.Iridescent or opts.IsRainbow) then 0.08 else 1
	slotStroke.Color = Color3.new(1, 1, 1)
	slotStroke.Parent = root

	local strokeGrad: UIGradient
	if opts and (opts.Iridescent or opts.IsRainbow) then
		strokeGrad = LivingUIMotion.AttachChromaSweep(
			slotStroke,
			LivingUIMotion.Palettes.IridescentChroma,
			0.78,
			((opts.PhaseDeg or 0) / 180) % 2.0,
			25
		)
	else
		strokeGrad = Instance.new("UIGradient")
		strokeGrad.Name = "SlotStrokeGrad"
		strokeGrad.Rotation = 90
		strokeGrad.Color = ColorSequence.new(rarityColor:Lerp(Color3.new(1, 1, 1), 0.18), rarityColor:Lerp(Color3.fromHex("#0B1924"), 0.45))
		strokeGrad.Parent = slotStroke
	end

	local inner = Instance.new("Frame")
	inner.Name = "SlotInner"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -12, 1, -12)
	inner.BackgroundTransparency = 1
	inner.ClipsDescendants = true
	inner.ZIndex = z + 2
	inner.Parent = root

	if opts and opts.EnableHoverSnap then
		AnimeTheme.AttachCardHoverSnap(root, slotStroke)
	end

	local function applyRarity(color: Color3, newBg: Color3?)
		slotFrameImg.ImageColor3 = color:Lerp(Color3.new(1, 1, 1), 0.38)
		spotlight.BackgroundColor3 = color
		local softGrad = spotlight:FindFirstChild("SoftGlowGradient")
		if softGrad and softGrad:IsA("UIGradient") then
			softGrad.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.20), color)
		end
		if not (opts and (opts.Iridescent or opts.IsRainbow)) then
			strokeGrad.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.18), color:Lerp(Color3.fromHex("#0B1924"), 0.45))
		end
		if newBg then
			root.BackgroundColor3 = newBg:Lerp(Color3.fromHex("#0B0D12"), 0.70)
		end
	end

	return {
		Root = root,
		Inner = inner,
		Stroke = slotStroke,
		SetRarityColor = applyRarity,
	}
end

-- ============================================================================
-- 2. HUD STORE BANNER & SQUARE NEON HUD BUTTONS (COLOR-CODED PERIPHERAL DOCK)
-- ============================================================================
export type HudStoreBannerConfig = {
	Parent: Instance,
	Name: string?,
	Position: UDim2,
	Size: UDim2?,
	LabelText: string?,
	ArtKey: string?,
	FrameKey: string?,
	FrameTint: Color3?,
	NeonColor: Color3?,
	NeonEndColor: Color3?,
	TintBg: Color3?,
	SliceScale: number?,
	TextSize: number?,
	Hotkey: string?,
	EnableSheen: boolean?,
	OnClick: () -> (),
}

local function attachVideoHudHoverJuice(
	btn: TextButton,
	body: Frame,
	neonStroke: UIStroke,
	glowOverlay: Frame,
	iconImg: ImageLabel,
	neonStart: Color3,
	restIconColor: Color3
)
	local hoverIconColor = neonStart:Lerp(Color3.new(1, 1, 1), 0.32)
	local restStrokeThickness = neonStroke.Thickness
	local iconScale = iconImg:FindFirstChildOfClass("UIScale")
	if not iconScale then
		iconScale = Instance.new("UIScale")
		iconScale.Scale = 1
		iconScale.Parent = iconImg
	end

	local enterInfo = TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local leaveInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local wobbleInfo = TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local isHovered = false
	local activeTweens: { Tween } = {}

	local function trackPlay(tw: Tween)
		table.insert(activeTweens, tw)
		tw:Play()
		return tw
	end

	local function cancelActiveTweens()
		for _, tw in ipairs(activeTweens) do
			tw:Cancel()
		end
		table.clear(activeTweens)
	end

	local function resetJuice(instant: boolean)
		isHovered = false
		cancelActiveTweens()
		if instant then
			neonStroke.Thickness = restStrokeThickness
			glowOverlay.BackgroundTransparency = 1
			(iconScale :: UIScale).Scale = 1.0
			iconImg.ImageColor3 = restIconColor
			iconImg.Rotation = 0
			body.BackgroundTransparency = 0.08
			return
		end
		trackPlay(TweenService:Create(neonStroke, leaveInfo, { Thickness = restStrokeThickness }))
		trackPlay(TweenService:Create(glowOverlay, leaveInfo, { BackgroundTransparency = 1 }))
		trackPlay(TweenService:Create(iconScale :: UIScale, leaveInfo, { Scale = 1.0 }))
		trackPlay(TweenService:Create(iconImg, leaveInfo, { ImageColor3 = restIconColor, Rotation = 0 }))
		trackPlay(TweenService:Create(body, leaveInfo, { BackgroundTransparency = 0.08 }))
	end

	btn.MouseEnter:Connect(function()
		isHovered = true
		cancelActiveTweens()
		trackPlay(TweenService:Create(neonStroke, enterInfo, { Thickness = restStrokeThickness + 1.0 }))
		trackPlay(TweenService:Create(glowOverlay, enterInfo, { BackgroundTransparency = .83 }))
		trackPlay(TweenService:Create(iconScale :: UIScale, enterInfo, { Scale = 1.13 }))
		trackPlay(TweenService:Create(iconImg, enterInfo, { ImageColor3 = hoverIconColor }))
		local tiltA = trackPlay(TweenService:Create(iconImg, wobbleInfo, { Rotation = -7 }))
		tiltA.Completed:Connect(function(st)
			if st == Enum.PlaybackState.Completed and isHovered then
				trackPlay(TweenService:Create(iconImg, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 3 }))
			end
		end)
		trackPlay(TweenService:Create(body, enterInfo, { BackgroundTransparency = 0.02 }))
	end)

	btn.MouseLeave:Connect(function()
		resetJuice(false)
	end)

	bindAncestorHiddenReset(btn, function()
		if isHovered then
			resetJuice(true)
		end
	end)
end

local function createVideoKeyBadge(parent: Instance, hotkey: string, zIndex: number)
	local badge = Instance.new("Frame")
	badge.Name = "KeybindBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(0, 6, 0, 6)
	badge.Size = UDim2.fromOffset(22, 22)
	badge.BackgroundColor3 = Color3.fromHex("#0B0C12")
	badge.BackgroundTransparency = 0
	badge.BorderSizePixel = 0
	badge.ZIndex = zIndex
	badge.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Color = AnimeTheme.Colors.SlateMuted
	stroke.Thickness = 1
	stroke.Transparency = 0.25
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = badge

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.BuilderSansExtraBold
	txt.TextSize = 12
	txt.TextColor3 = AnimeTheme.Colors.TextSoft
	txt.Text = hotkey
	txt.ZIndex = zIndex + 1
	txt.Parent = badge
end

-- The same cut fabric and M emblem are used by full screens and smaller panels.
function AnimeTheme.AddRibbon(parent: GuiObject, title: string, pos: UDim2, width: number, tint: Color3, z: number): Frame
	local ribbon = Instance.new("Frame")
	ribbon.Name = "RibbonHeader"
	ribbon.Size = UDim2.fromOffset(width, math.round(width / 5))
	ribbon.Position = pos
	ribbon.BackgroundTransparency = 1
	ribbon.ZIndex = z
	ribbon.Parent = parent
	AnimeIcons.CreateImage(ribbon, "Chrome_RibbonBanner", {
		Name = "RibbonBanner", Size = UDim2.fromScale(1, 1), Tint = tint,
		ScaleType = Enum.ScaleType.Fit, DropShadow = false, ZIndex = z,
	})
	AnimeIcons.CreateImage(ribbon, "Chrome_RibbonEmblem", {
		Name = "RibbonMEmblem", Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit, DropShadow = false, ZIndex = z + 1,
	})
	local text = Instance.new("TextLabel")
	text.Name = "RibbonTitle"
	text.Position = UDim2.fromScale(.285, .15)
	text.Size = UDim2.fromScale(.62, .65)
	text.BackgroundTransparency = 1
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = string.upper(title)
	text.Font = Enum.Font.BuilderSansExtraBold
	text.TextColor3 = AnimeTheme.Colors.TextPrimary
	text.TextScaled = true
	text.ZIndex = z + 2
	text.Parent = ribbon
	AnimeTheme.ApplyTextConstraint(text, 9, 16)
	AnimeTheme.ApplyTextStroke(text, 1, AnimeTheme.Colors.Ink)
	return ribbon
end

export type SquareHudConfig = {
	Parent: Instance,
	Name: string,
	Position: UDim2,
	SizePx: number?,
	Size: UDim2?,
	LabelText: string,
	Hotkey: string?,
	ArtKey: string,
	NeonColor: Color3,
	NeonEndColor: Color3?,
	TintBg: Color3?,
	ZIndex: number?,
	OnClick: () -> (),
}

export type SquareHudHandle = {
	Button: TextButton,
	FrameImage: ImageLabel,
	IconImage: ImageLabel,
	Label: TextLabel,
	SetTint: (color: Color3) -> (),
}

function AnimeTheme.CreateHudSquareButton(cfg: SquareHudConfig): SquareHudHandle
	local c = AnimeTheme.Colors
	local px = cfg.SizePx or 80
	local size = cfg.Size or UDim2.fromOffset(px, px)
	local wide = size.X.Offset > size.Y.Offset * 1.5
	local z = cfg.ZIndex or 15
	local btn = Instance.new("TextButton")
	btn.Name = cfg.Name
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.Position = cfg.Position
	btn.Size = size
	btn.ZIndex = z
	btn.Parent = cfg.Parent

	local body = Instance.new("Frame")
	body.Name = "SquareBody"
	body.Size = UDim2.fromScale(1,1)
	body.BackgroundTransparency = .08
	body.BorderSizePixel = 0
	body.ZIndex = z
	body.Parent = btn
	AnimeTheme.AddCorner(body, AnimeTheme.Tokens.Radius.Chip)
	local stroke = AnimeTheme.AddGlassStroke(body, c.SlateEdge, 1.2, .19)
	local glow = Instance.new("Frame")
	glow.Name = "HoverGlowOverlay"
	glow.Size = UDim2.fromScale(1,1)
	glow.BackgroundTransparency = 1
	glow.BorderSizePixel = 0
	glow.Parent = body
	glow.ZIndex = z + 1
	AnimeTheme.AddCorner(glow, AnimeTheme.Tokens.Radius.Chip)
	local rail = Instance.new("Frame")
	rail.Name = "Inlay"
	rail.BorderSizePixel = 0
	rail.AnchorPoint = Vector2.new(.5,.5)
	rail.Size = if wide then UDim2.fromOffset(3,24) else UDim2.fromOffset(26,2)
	rail.Position = if wide then UDim2.new(0,1,.5,0) else UDim2.new(.5,0,1,-1)
	rail.ZIndex = z + 2
	rail.Parent = body
	AnimeTheme.AddCorner(rail, AnimeTheme.Tokens.Radius.Pill)
	local iconSize = if wide then 30 else math.floor(px * .5)
	local icon = AnimeIcons.CreateImage(body, cfg.ArtKey, {
		Name = "Icon", AnchorPoint = Vector2.new(.5,.5),
		Position = if wide then UDim2.new(0,25,.5,0) else UDim2.fromScale(.5,.38),
		Size = UDim2.fromOffset(iconSize,iconSize), DropShadow = false, ZIndex = z + 3,
	})
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Text = cfg.LabelText
	label.Font = Enum.Font.BuilderSansBold
	label.TextColor3 = c.TextPrimary
	label.TextSize = if wide then 17 else 14
	label.TextXAlignment = if wide then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	label.Size = if wide then UDim2.new(1,-72,1,0) else UDim2.new(1,0,0,21)
	label.Position = if wide then UDim2.fromOffset(47,0) else UDim2.new(0,0,1,-25)
	label.ZIndex = z + 3
	label.Parent = body
	if cfg.Hotkey and cfg.Hotkey ~= "" and not game:GetService("UserInputService").TouchEnabled then
		createVideoKeyBadge(btn, cfg.Hotkey, z + 4)
		local badge = btn:FindFirstChild("KeybindBadge")
		if wide and badge and badge:IsA("Frame") then badge.Position = UDim2.new(1,-19,.5,0) end
	end
	local function tint(color: Color3)
		rail.BackgroundColor3 = color
		glow.BackgroundColor3 = color
		body.BackgroundColor3 = c.ShellBg:Lerp(color,.065)
		stroke.Color = c.SlateEdge:Lerp(color,.32)
	end
	tint(cfg.NeonColor)
	attachVideoHudHoverJuice(btn,body,stroke,glow,icon,cfg.NeonColor,icon.ImageColor3)
	AnimeTheme.AttachInteractiveButton(btn,{ScaleTarget = btn, Stroke = stroke, HoverScale = 1.035, PressScale = .94, SnapWhiteHover = false})
	local click = btn.Activated:Connect(function() cfg.OnClick() end)
	btn.Destroying:Once(function() click:Disconnect() end)
	return {Button=btn, FrameImage=icon, IconImage=icon, Label=label, SetTint=tint}
end

function AnimeTheme.CreateHudStoreBanner(cfg: HudStoreBannerConfig): TextButton
	return AnimeTheme.CreateHudSquareButton({
		Parent = cfg.Parent, Name = cfg.Name or "HudBtn_Store", Position = cfg.Position,
		Size = cfg.Size or UDim2.fromOffset(174,48), Hotkey = cfg.Hotkey,
		ArtKey = cfg.ArtKey or "Store", LabelText = cfg.LabelText or "Store",
		NeonColor = cfg.NeonColor or AnimeTheme.Colors.TextGold, OnClick = cfg.OnClick,
	}).Button
end

-- ============================================================================
-- 3. PILL TABS & DARK FANTASY ACTION BUTTONS
-- ============================================================================
-- Dark text (luminance < 0.45) on bright/gold faces must stay razor-sharp: no
-- contextual black stroke and no leftover UIStroke smudge. Bright text keeps
-- the standard anime outline.
local function applyAdaptiveTextStroke(
	lbl: TextLabel | TextButton | TextBox,
	thickness: number?,
	color: Color3?
): UIStroke?
	local c = lbl.TextColor3
	local luminance = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	if luminance < 0.45 then
		lbl.TextStrokeTransparency = 1
		for _, ch in ipairs(lbl:GetChildren()) do
			if ch:IsA("UIStroke") then
				ch:Destroy()
			end
		end
		return nil
	end
	return AnimeTheme.ApplyTextStroke(lbl, thickness, color)
end

export type PillTabHandle = {
	Button: TextButton,
	Label: TextLabel,
	FrameImage: ImageLabel,
	SetActive: (isActive: boolean) -> (),
	SetText: (newText: string) -> (),
}

function AnimeTheme.CreatePillTab(
	parent: Instance,
	text: string,
	size: UDim2,
	activeColor: Color3,
	onClick: () -> (),
	layoutOrder: number?,
	zIndex: number?
): PillTabHandle
	local baseZ = zIndex or 56
	local btn = Instance.new("TextButton")
	btn.Name = "PillTab_" .. text
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.Size = size
	if layoutOrder then
		btn.LayoutOrder = layoutOrder
	end
	btn.ZIndex = baseZ
	btn.Parent = parent
	local stroke = AnimeTheme.AddGlassStroke(btn, AnimeTheme.Colors.GlassEdge, 1.0, 1)

	local proxy = AnimeIcons.CreateImage(btn, "Chrome_TabPill", {
		Name = "PillFrameAI",
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Stretch,
		KeepAspectRatio = false,
		Tint = Color3.fromHex("#869EA8"),
		ImageTransparency = 0.18,
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = baseZ + 1,
	})

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, -14, 1, -2)
	lbl.Position = UDim2.fromOffset(7, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.BuilderSansExtraBold
	lbl.TextSize = 15
	lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	lbl.Text = text
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = baseZ + 2
	lbl.Parent = btn
	AnimeTheme.ApplyTextConstraint(lbl, 11, 16)
	applyAdaptiveTextStroke(lbl, 1.6, Color3.new(0, 0, 0))

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		HoverScale = 1.02,
		PressScale = 0.94,
		EnableGlowSweep = false,
	})

	btn.MouseButton1Click:Connect(onClick)

	local function setActive(isActive: boolean)
		if isActive then
			proxy.ImageColor3 = activeColor:Lerp(Color3.new(1, 1, 1), 0.25)
			proxy.ImageTransparency = 0
			lbl.TextColor3 = Color3.new(1, 1, 1)
		else
			proxy.ImageColor3 = Color3.fromHex("#869EA8")
			proxy.ImageTransparency = 0.22
			lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		end
		applyAdaptiveTextStroke(lbl, 1.6, Color3.new(0, 0, 0))
	end

	return {
		Button = btn,
		Label = lbl,
		FrameImage = proxy,
		SetActive = setActive,
		SetText = function(newText: string)
			lbl.Text = newText
		end,
	}
end

export type JuicyBtnConfig = {
	Parent: Instance,
	Name: string?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Text: string,
	TextSize: number?,
	LightColor: Color3,
	DarkColor: Color3,
	StrokeColor: Color3?,
	LayoutOrder: number?,
	ZIndex: number?,
	CornerRadius: number?,
	IconKey: string?,
	SparkOnClick: boolean?,
	OnClick: () -> (),
}

export type JuicyBtnHandle = {
	Button: TextButton,
	Face: Frame,
	Label: TextLabel,
	Gradient: UIGradient,
	FrameImage: ImageLabel,
	SetText: (text: string) -> (),
	SetColors: (lightColor: Color3, darkColor: Color3) -> (),
	SetEnabled: (enabled: boolean) -> (),
}

function AnimeTheme.CreateJuicyButton(cfg: JuicyBtnConfig): TextButton
	return AnimeTheme.CreateJuicyButtonHandle(cfg).Button
end

local function makeBottomBrightSequence(lightColor: Color3, darkColor: Color3): (Color3, Color3)
	-- Disabled slate stays slightly lighter at top; vibrant anime buttons run deeper Top -> luminous Bottom
	if lightColor == AnimeTheme.Colors.ActionSlate.Light and darkColor == AnimeTheme.Colors.ActionSlate.Dark then
		return lightColor, darkColor
	end
	return darkColor, lightColor
end

function AnimeTheme.CreateJuicyButtonHandle(cfg: JuicyBtnConfig): JuicyBtnHandle
	local baseZ = cfg.ZIndex or 50
	local activeLight = cfg.LightColor
	local activeDark = cfg.DarkColor
	local cornerPx = cfg.CornerRadius or 10
	local topCol, bottomCol = makeBottomBrightSequence(activeLight, activeDark)

	local btn = Instance.new("TextButton")
	btn.Name = cfg.Name or "JuicyBtn"
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.ClipsDescendants = false
	btn.Size = cfg.Size
	if cfg.Position then
		btn.Position = cfg.Position
	end
	if cfg.AnchorPoint then
		btn.AnchorPoint = cfg.AnchorPoint
	end
	if cfg.LayoutOrder then
		btn.LayoutOrder = cfg.LayoutOrder
	end
	btn.ZIndex = baseZ
	btn.Parent = cfg.Parent

	-- Clean dark comic outer shadow rim (replaces old rainbow OuterBloom & beveled Chrome_BtnJuicy)
	local bloom = Instance.new("Frame")
	bloom.Name = "OuterBloom"
	bloom.AnchorPoint = Vector2.new(0.5, 0.5)
	bloom.Position = UDim2.fromScale(0.5, 0.5)
	bloom.Size = UDim2.new(1, 2, 1, 2)
	bloom.BackgroundColor3 = Color3.fromHex("#07070C")
	bloom.BackgroundTransparency = 0.20
	bloom.BorderSizePixel = 0
	bloom.Active = false
	bloom.ZIndex = baseZ
	bloom.Parent = btn
	AnimeTheme.AddCorner(bloom, UDim.new(0, cornerPx + 1))

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.BackgroundTransparency = 0.02
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.ZIndex = baseZ + 1
	face.Parent = btn
	AnimeTheme.AddCorner(face, UDim.new(0, cornerPx))

	local topGloss = Instance.new("Frame")
	topGloss.Name = "BtnTopGloss"
	topGloss.Position = UDim2.fromOffset(6, 2)
	topGloss.Size = UDim2.new(1, -12, 0, 5)
	topGloss.BackgroundColor3 = Color3.new(1, 1, 1)
	topGloss.BackgroundTransparency = 0.72
	topGloss.BorderSizePixel = 0
	topGloss.Active = false
	topGloss.ZIndex = baseZ + 2
	topGloss.Parent = face
	AnimeTheme.AddCorner(topGloss, UDim.new(1, 0))

	local proxy = Instance.new("ImageLabel")
	proxy.Name = "BtnPlateProxy"
	proxy.Size = UDim2.fromScale(1, 1)
	proxy.BackgroundTransparency = 1
	proxy.ImageTransparency = 1
	proxy.ZIndex = baseZ + 1
	proxy.Parent = face

	local grad = Instance.new("UIGradient")
	grad.Name = "ArtGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(topCol, bottomCol)
	grad.Parent = face

	local restStrokeColor = cfg.StrokeColor or Color3.fromHex("#09090E")
	local stroke = Instance.new("UIStroke")
	stroke.Name = "BtnContour"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = 2.4
	stroke.Color = restStrokeColor
	stroke.Transparency = 0.05
	stroke.Parent = face

	local textLeft = 12
	local textWidthSub = -24
	local iconObj: ImageLabel? = nil
	if cfg.IconKey and cfg.IconKey ~= "" then
		iconObj = AnimeIcons.CreateImage(face, cfg.IconKey, {
			Name = "BtnIconAI",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, -1),
			Size = UDim2.fromOffset(18, 18),
			DropShadow = true,
			ZIndex = baseZ + 3,
		})
		textLeft = 36
		textWidthSub = -48
	end

	-- Layer 5: Bold Italic white label + 2.2px black stroke + generous padding for diacritics
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, textWidthSub, 1, 0)
	lbl.Position = UDim2.fromOffset(textLeft, -1)
	lbl.BackgroundTransparency = 1
	AnimeTheme.ApplyBoldItalicFont(lbl)
	lbl.TextSize = cfg.TextSize or 15
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Text = string.upper(cfg.Text)
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = baseZ + 4
	lbl.Parent = face

	local lblPad = Instance.new("UIPadding")
	lblPad.PaddingTop = UDim.new(0, 4)
	lblPad.PaddingBottom = UDim.new(0, 4)
	lblPad.PaddingLeft = UDim.new(0, 2)
	lblPad.PaddingRight = UDim.new(0, 2)
	lblPad.Parent = lbl

	AnimeTheme.ApplyTextConstraint(lbl, 10, cfg.TextSize or 17)
	applyAdaptiveTextStroke(lbl, 2.2, Color3.new(0, 0, 0))

	local marker = Instance.new("ObjectValue")
	marker.Name = "FaceGradientRef"
	marker.Value = grad
	marker.Parent = face

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconObj,
		HoverScale = 1.03,
		PressScale = 0.95,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0, cornerPx),
		SparkOnClick = cfg.SparkOnClick == true,
		SparkColor = bottomCol,
		SnapWhiteHover = true,
	})

	btn.MouseButton1Click:Connect(function()
		if not btn.Active then
			return
		end
		cfg.OnClick()
	end)

	return {
		Button = btn,
		Face = face,
		Label = lbl,
		Gradient = grad,
		FrameImage = proxy,
		SetText = function(text: string)
			lbl.Text = string.upper(text)
		end,
		SetColors = function(lightColor: Color3, darkColor: Color3)
			activeLight = lightColor
			activeDark = darkColor
			local nextTop, nextBottom = makeBottomBrightSequence(lightColor, darkColor)
			grad.Color = ColorSequence.new(nextTop, nextBottom)
			bloom.BackgroundColor3 = Color3.new(1, 1, 1)
			if btn.Active then
				stroke.Color = restStrokeColor
				local st = motionStates[btn]
				if st then
					st.BaseColor = restStrokeColor
					st.SparkColor = nextBottom
				end
			end
		end,
		SetEnabled = function(enabled: boolean)
			btn.Active = enabled
			if enabled then
				local nextTop, nextBottom = makeBottomBrightSequence(activeLight, activeDark)
				grad.Color = ColorSequence.new(nextTop, nextBottom)
				bloom.Visible = true
				bloom.BackgroundColor3 = Color3.new(1, 1, 1)
				lbl.TextColor3 = Color3.new(1, 1, 1)
				proxy.ImageTransparency = 0
			else
				grad.Color = ColorSequence.new(
					AnimeTheme.Colors.ActionSlate.Top or AnimeTheme.Colors.ActionSlate.Light,
					AnimeTheme.Colors.ActionSlate.Bottom or AnimeTheme.Colors.ActionSlate.Dark
				)
				bloom.Visible = false
				lbl.TextColor3 = AnimeTheme.Colors.TextMuted
				proxy.ImageTransparency = 0.20
			end
			applyAdaptiveTextStroke(lbl, 2.2, Color3.new(0, 0, 0))
		end,
	}
end

-- ============================================================================
-- 4. DOUBLE-RING LIVING OBSIDIAN MODAL WINDOW (BREAKOUT RIBBON + FLAME [X])
-- ============================================================================
export type ModalConfig = {
	Parent: Instance,
	Name: string,
	Title: string,
	AccentNeon: Color3,
	AccentLight: Color3,
	AccentDark: Color3,
	ThemeKey: string?,
	Palette: ColorSequence?,
	PaletteSpeed: number?,
	FlameTint: Color3?,
	Size: UDim2?,
	OnClose: () -> (),
}

export type ModalWindowHandle = {
	Root: Frame,
	Content: Frame,
	TopBarSlot: Frame,
	TitleLabel: TextLabel,
	CloseBtn: TextButton,
	Scale: UIScale,
	RibbonHeader: Frame,
	OuterStroke: UIStroke?,
	OuterBloom: Frame?,
	RibbonBanner: ImageLabel?,
	FlameCloseImage: ImageLabel?,
	-- Additive HSR-minimal keys; every legacy key above stays intact for callers.
	Header: Frame,
	SubtitleLabel: TextLabel,
	CloseButton: TextButton,
	SetTitle: (text: string) -> (),
	SetTheme: (themeKeyOrSeq: string | ColorSequence, flameTint: Color3?, speed: number?) -> (),
}

-- ============================================================================
-- HSR MINIMAL MODAL CHROME TOKENS
-- AnimeTheme must NOT require UITheme (UITheme requires AnimeTheme, so that
-- would be a circular dependency). The three chrome hexes below mirror the
-- UITheme StarRail palette locally for the shared modal shell only.
-- ============================================================================
local MODAL_GLASS_COLOR = Color3.fromHex("#11202C") -- cold blue-black glass pane
local MODAL_BORDER_COLOR = Color3.fromHex("#678088") -- uniform neutral hairline
local MODAL_TEXT_COLOR = Color3.fromHex("#F9F2DF") -- crisp header / close text

export type ModalThemePair = {
	Start: Color3,
	End: Color3,
}

local MODAL_THEME_PAIRS: { [string]: ModalThemePair } = {

	Profile = { Start = Color3.fromHex("#32716B"), End = Color3.fromHex("#32716B") },

	Store = { Start = Color3.fromHex("#9C662F"), End = Color3.fromHex("#9C662F") },

	Settings = { Start = Color3.fromHex("#436684"), End = Color3.fromHex("#436684") },

	Inventory = { Start = Color3.fromHex("#986531"), End = Color3.fromHex("#986531") },

	Units = { Start = Color3.fromHex("#916333"), End = Color3.fromHex("#916333") },

	Index = { Start = Color3.fromHex("#496477"), End = Color3.fromHex("#496477") },

	Achievements = { Start = Color3.fromHex("#986531"), End = Color3.fromHex("#986531") },

	Station = { Start = Color3.fromHex("#3A7474"), End = Color3.fromHex("#3A7474") },

	Teleport = { Start = Color3.fromHex("#32716B"), End = Color3.fromHex("#32716B") },

	Daily = { Start = Color3.fromHex("#916333"), End = Color3.fromHex("#916333") },

	Raid = { Start = Color3.fromHex("#9A4741"), End = Color3.fromHex("#9A4741") },
	-- Station PaletteKeys from WorldStationModalsUI

	UnitsFireGold = { Start = Color3.fromHex("#A25739"), End = Color3.fromHex("#A25739") },

	EmeraldForge = { Start = Color3.fromHex("#3A7366"), End = Color3.fromHex("#3A7366") },

	FrostCyan = { Start = Color3.fromHex("#3D6877"), End = Color3.fromHex("#3D6877") },

	VioletOrbit = { Start = Color3.fromHex("#67577B"), End = Color3.fromHex("#67577B") },

	AnniversaryGold = { Start = Color3.fromHex("#94612C"), End = Color3.fromHex("#94612C") },

	SummonGlobal = { Start = Color3.fromHex("#605780"), End = Color3.fromHex("#605780") },

	SummonSelection = { Start = Color3.fromHex("#955368"), End = Color3.fromHex("#955368") },

	IridescentSlot = { Start = Color3.fromHex("#586786"), End = Color3.fromHex("#586786") },
}

function AnimeTheme.ResolveModalGradient(
	themeKeyOrSeq: (string | ColorSequence)?,
	fallbackStart: Color3?,
	fallbackEnd: Color3?
): (ColorSequence, ColorSequence, Color3)
	if typeof(themeKeyOrSeq) == "ColorSequence" then
		local kps = themeKeyOrSeq.Keypoints
		local firstCol = if #kps > 0 then kps[1].Value else Color3.fromHex("#00E096")
		return themeKeyOrSeq, themeKeyOrSeq, firstCol
	end
	local pair = if typeof(themeKeyOrSeq) == "string" then MODAL_THEME_PAIRS[themeKeyOrSeq] else nil
	local startCol = if pair then pair.Start else (fallbackStart or Color3.fromHex("#00E096"))
	local endCol = if pair then pair.End else (fallbackEnd or Color3.fromHex("#00BAFF"))
	local midCol = startCol:Lerp(endCol, 0.5)
	local ribbonSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, startCol),
		ColorSequenceKeypoint.new(0.55, midCol),
		ColorSequenceKeypoint.new(1.00, endCol),
	})
	local borderSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, startCol),
		ColorSequenceKeypoint.new(0.50, midCol),
		ColorSequenceKeypoint.new(1.00, endCol),
	})
	return ribbonSeq, borderSeq, startCol
end

function AnimeTheme.CreateModalWindow(cfg: ModalConfig): ModalWindowHandle
	local initialRibbonSeq = AnimeTheme.ResolveModalGradient(
		cfg.ThemeKey or cfg.Palette,
		cfg.AccentLight or cfg.AccentNeon,
		cfg.AccentDark
	)
	-- HSR minimal redesign: AccentNeon/Light/Dark, Palette and ThemeKey stay in
	-- ModalConfig for caller compatibility, but the chrome below is intentionally
	-- accent-neutral (uniform cold glass + 1px hairline border, no gradient stroke).

	local root = Instance.new("Frame")
	root.Name = cfg.Name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.52)
	root.Size = cfg.Size or UDim2.fromOffset(820, 485)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Visible = false
	root.Active = true
	root.ClipsDescendants = false
	root.ZIndex = 40
	root.Parent = cfg.Parent

	-- Subtle dark outer shadow rim (softened so translucent glass chassis stays crisp)
	local outerBloom = Instance.new("Frame")
	outerBloom.Name = "OuterBloom"
	outerBloom.AnchorPoint = Vector2.new(0.5, 0.5)
	outerBloom.Position = UDim2.fromScale(0.5, 0.5)
	outerBloom.Size = UDim2.new(1, 6, 1, 6)
	outerBloom.BackgroundColor3 = Color3.fromHex("#07070C")
	outerBloom.BackgroundTransparency = 0.58
	outerBloom.BorderSizePixel = 0
	outerBloom.Active = false
	outerBloom.ZIndex = 40
	outerBloom.Parent = root
	AnimeTheme.AddCorner(outerBloom, UDim.new(0, 16))

	-- Frosted glass chassis: unified translucent cold blue-black glass across all modals
	local outerRing = Instance.new("Frame")
	outerRing.Name = "OuterObsidianRing"
	outerRing.Size = UDim2.fromScale(1, 1)
	outerRing.BackgroundColor3 = Color3.fromHex("#0C1524")
	outerRing.BackgroundTransparency = 0.22
	outerRing.BorderSizePixel = 0
	outerRing.ClipsDescendants = true
	outerRing.ZIndex = 41
	outerRing.Parent = root
	AnimeTheme.AddCorner(outerRing, UDim.new(0, 14))

	local glassTopSheen = Instance.new("UIGradient")
	glassTopSheen.Rotation = 90
	glassTopSheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#18273E")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#0D1727")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#080F1B")),
	})
	glassTopSheen.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.14),
		NumberSequenceKeypoint.new(1.0, 0.24),
	})
	glassTopSheen.Parent = outerRing

	local modalPanelImg = Instance.new("ImageLabel")
	modalPanelImg.Name = "ModalPanelFrameProxy"
	modalPanelImg.Size = UDim2.fromScale(1, 1)
	modalPanelImg.BackgroundTransparency = 1
	modalPanelImg.ImageTransparency = 1
	modalPanelImg.ZIndex = 41
	modalPanelImg.Parent = outerRing

	-- Crisp 1px frosted glass perimeter hairline
	local outerStroke = Instance.new("UIStroke")
	outerStroke.Name = "PerimeterStroke"
	outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerStroke.LineJoinMode = Enum.LineJoinMode.Round
	outerStroke.Thickness = 1
	outerStroke.Color = Color3.fromHex("#7FA4CE")
	outerStroke.Transparency = 0.64
	outerStroke.Parent = outerRing

	local innerObsidian = Instance.new("Frame")
	innerObsidian.Name = "InnerObsidian"
	innerObsidian.Position = UDim2.fromOffset(12, 12)
	innerObsidian.Size = UDim2.new(1, -24, 1, -24)
	innerObsidian.BackgroundTransparency = 1
	innerObsidian.BorderSizePixel = 0
	innerObsidian.ClipsDescendants = true
	innerObsidian.ZIndex = 42
	innerObsidian.Parent = root

	local popScale = Instance.new("UIScale")
	popScale.Name = "ModalPopScale"
	popScale.Scale = 0.84
	popScale.Parent = root

	-- HSR minimal header strip: transparent bar over the glass + 1px bottom hairline
	-- divider, crisp uppercase title (no text stroke) and an optional small subtitle.
	-- The skewed Chrome_RibbonBanner art, emblem and theme gradient are removed.
	local headerBar = Instance.new("Frame")
	headerBar.Name = "HeaderBar"
	headerBar.Position = UDim2.fromOffset(0, 0)
	headerBar.Size = UDim2.new(1, 0, 0, 52)
	headerBar.BackgroundTransparency = 1
	headerBar.BorderSizePixel = 0
	headerBar.ClipsDescendants = false
	headerBar.ZIndex = 66
	headerBar.Parent = root

	local headerHairline = Instance.new("Frame")
	headerHairline.Name = "HeaderHairline"
	headerHairline.AnchorPoint = Vector2.new(0, 1)
	headerHairline.Position = UDim2.new(0, 0, 1, 0)
	headerHairline.Size = UDim2.new(1, 0, 0, 1)
	headerHairline.BackgroundColor3 = MODAL_BORDER_COLOR
	headerHairline.BackgroundTransparency = 0.45
	headerHairline.BorderSizePixel = 0
	headerHairline.ZIndex = 67
	headerHairline.Parent = headerBar

	-- Signature M emblem + cut ribbon banner floating cleanly over the frosted glass top-left corner
	local ribbon = Instance.new("Frame")
	ribbon.Name = "RibbonHeader"
	ribbon.Position = UDim2.fromOffset(-10, -32)
	ribbon.Size = UDim2.fromOffset(276, 56)
	ribbon.BackgroundTransparency = 1
	ribbon.BorderSizePixel = 0
	ribbon.ZIndex = 75
	ribbon.Parent = headerBar

	local ribbonImg = AnimeIcons.CreateImage(ribbon, "Chrome_RibbonBanner", {
		Name = "RibbonBanner",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		DropShadow = false,
		ZIndex = 75,
	})

	local ribbonGrad = Instance.new("UIGradient")
	ribbonGrad.Name = "RibbonThemeGrad"
	ribbonGrad.Color = initialRibbonSeq
	ribbonGrad.Parent = ribbonImg

	AnimeIcons.CreateImage(ribbon, "Chrome_RibbonEmblem", {
		Name = "RibbonMEmblem",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		DropShadow = false,
		ZIndex = 77,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromScale(0.285, 0.15)
	titleLbl.Size = UDim2.fromScale(0.64, 0.66)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 18
	titleLbl.TextScaled = true
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextYAlignment = Enum.TextYAlignment.Center
	titleLbl.TextColor3 = Color3.fromHex("#F5F0E6")
	titleLbl.TextStrokeTransparency = 1
	titleLbl.Text = string.upper(cfg.Title)
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 78
	titleLbl.Parent = ribbon
	AnimeTheme.ApplyTextConstraint(titleLbl, 10, 17)
	AnimeTheme.ApplyTextStroke(titleLbl, 1.1, AnimeTheme.Colors.Ink)

	local subtitleLbl = Instance.new("TextLabel")
	subtitleLbl.Name = "SubtitleLabel"
	subtitleLbl.Position = UDim2.fromOffset(20, 43)
	subtitleLbl.Size = UDim2.new(0, 250, 0, 13)
	subtitleLbl.BackgroundTransparency = 1
	subtitleLbl.Font = Enum.Font.BuilderSans
	subtitleLbl.TextSize = 11
	subtitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	subtitleLbl.TextYAlignment = Enum.TextYAlignment.Center
	subtitleLbl.TextColor3 = AnimeTheme.Colors.TextMuted
	subtitleLbl.TextStrokeTransparency = 1
	subtitleLbl.Text = ""
	subtitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subtitleLbl.ZIndex = 72
	subtitleLbl.Parent = headerBar

	local topBarSlot = Instance.new("Frame")
	topBarSlot.Name = "TopBarSlot"
	topBarSlot.Position = UDim2.new(0, 294, 0, 10)
	topBarSlot.Size = UDim2.new(1, -354, 0, 32)
	topBarSlot.BackgroundTransparency = 1
	topBarSlot.ZIndex = 68
	topBarSlot.Parent = headerBar

	-- Minimal ghost close: borderless crisp "X" centered vertically in headerBar.
	-- Hover = soft translucent slate wash + 1.06 lift; press = 0.94 dip. Zero outline box.
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -10, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.BackgroundColor3 = AnimeTheme.Colors.WellBorder
	closeBtn.BackgroundTransparency = 1
	closeBtn.AutoButtonColor = false
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = ""
	closeBtn.ZIndex = 96
	closeBtn.Parent = headerBar
	AnimeTheme.AddCorner(closeBtn, UDim.new(0, 8))

	local closeScale = Instance.new("UIScale")
	closeScale.Name = "ClosePopScale"
	closeScale.Scale = 1.0
	closeScale.Parent = closeBtn

	-- Invisible proxy keeps the legacy FlameCloseImage: ImageLabel? handle key alive.
	local flameCloseImg = Instance.new("ImageLabel")
	flameCloseImg.Name = "FlameCloseProxy"
	flameCloseImg.Size = UDim2.fromScale(1, 1)
	flameCloseImg.BackgroundTransparency = 1
	flameCloseImg.ImageTransparency = 1
	flameCloseImg.ZIndex = 96
	flameCloseImg.Parent = closeBtn

	local closeXLbl = Instance.new("TextLabel")
	closeXLbl.Name = "CloseXLabel"
	closeXLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	closeXLbl.Position = UDim2.fromScale(0.5, 0.5)
	closeXLbl.Size = UDim2.fromScale(1, 1)
	closeXLbl.BackgroundTransparency = 1
	closeXLbl.Font = Enum.Font.BuilderSansExtraBold
	closeXLbl.TextSize = 16
	closeXLbl.TextColor3 = MODAL_TEXT_COLOR
	closeXLbl.TextStrokeTransparency = 1
	closeXLbl.Text = "X"
	closeXLbl.ZIndex = 98
	closeXLbl.Parent = closeBtn

	local function animateClose(hovered: boolean, pressed: boolean)
		local info = TweenInfo.new(AnimeTheme.Tokens.Motion.Hover, AnimeTheme.Tokens.Motion.Easing, Enum.EasingDirection.Out)
		local targetScale = if pressed then 0.94 elseif hovered then 1.06 else 1.0
		local targetFill = if hovered then 0.78 else 1
		TweenService:Create(closeScale, info, { Scale = targetScale }):Play()
		TweenService:Create(closeBtn, info, { BackgroundTransparency = targetFill }):Play()
	end

	closeBtn.MouseEnter:Connect(function()
		animateClose(true, false)
	end)
	closeBtn.MouseButton1Down:Connect(function()
		animateClose(true, true)
	end)
	closeBtn.MouseLeave:Connect(function()
		animateClose(false, false)
	end)
	closeBtn.MouseButton1Click:Connect(function()
		animateClose(false, false)
		cfg.OnClose()
	end)

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, 22, 0, 56)
	content.Size = UDim2.new(1, -44, 1, -78)
	content.BackgroundTransparency = 1
	content.ZIndex = 44
	content.Parent = root

	-- Theme swaps retint the ribbon gradient while the cold glass shell stays neutral.
	local function setTheme(themeKeyOrSeq: string | ColorSequence, _flameTint: Color3?, _speed: number?)
		local nextRibbonSeq = AnimeTheme.ResolveModalGradient(
			themeKeyOrSeq,
			cfg.AccentLight or cfg.AccentNeon,
			cfg.AccentDark
		)
		ribbonGrad.Color = nextRibbonSeq
		if typeof(themeKeyOrSeq) == "string" then
			root:SetAttribute("ModalThemeKey", themeKeyOrSeq)
		end
	end

	return {
		Root = root,
		Content = content,
		TopBarSlot = topBarSlot,
		TitleLabel = titleLbl,
		CloseBtn = closeBtn,
		Scale = popScale,
		RibbonHeader = ribbon,
		OuterStroke = outerStroke,
		OuterBloom = outerBloom,
		RibbonBanner = ribbonImg,
		FlameCloseImage = flameCloseImg,
		-- Additive HSR-minimal keys; every legacy key above is untouched.
		Header = headerBar,
		SubtitleLabel = subtitleLbl,
		CloseButton = closeBtn,
		SetTitle = function(text: string)
			titleLbl.Text = string.upper(text)
		end,
		SetTheme = setTheme,
	}
end

-- ============================================================================
-- 5. PROGRESS BAR, BOXED STAT CARD, TOGGLE SWITCH
-- ============================================================================
export type ProgressBarHandle = {
	Container: Frame,
	SetProgress: (ratio: number) -> (),
	SetFillColor: (newColor: Color3) -> (),
}

function AnimeTheme.CreateProgressBar(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	fillColor: Color3,
	zIndex: number?
): ProgressBarHandle
	local z = zIndex or 48
	local container = Instance.new("Frame")
	container.Name = "AIProgressBar"
	container.Position = pos
	container.Size = size
	container.BackgroundColor3 = Color3.fromHex("#09131E")
	container.BackgroundTransparency = 0.04
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent
	AnimeTheme.AddCorner(container, UDim.new(0.5, 0))

	local trackStroke = Instance.new("UIStroke")
	trackStroke.Name = "ProgressTrackStroke"
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.LineJoinMode = Enum.LineJoinMode.Round
	trackStroke.Color = Color3.fromHex("#45616D")
	trackStroke.Thickness = 1.4
	trackStroke.Transparency = 0.22
	trackStroke.Parent = container

	local inset = Instance.new("Frame")
	inset.Name = "FillInset"
	inset.AnchorPoint = Vector2.new(0.5, 0.5)
	inset.Position = UDim2.fromScale(0.5, 0.5)
	inset.Size = UDim2.new(1, -4, 1, -4)
	inset.BackgroundTransparency = 1
	inset.ClipsDescendants = true
	inset.ZIndex = z + 1
	inset.Parent = container
	AnimeTheme.AddCorner(inset, UDim.new(0.5, 0))

	local fill = Instance.new("Frame")
	fill.Name = "ProgressFill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Visible = false
	fill.ZIndex = z + 2
	fill.Parent = inset
	AnimeTheme.AddCorner(fill, UDim.new(0.5, 0))

	local gloss = Instance.new("Frame")
	gloss.Name = "CelGloss"
	gloss.Position = UDim2.fromOffset(2, 1)
	gloss.Size = UDim2.new(1, -4, 0, 2)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.50
	gloss.BorderSizePixel = 0
	gloss.Active = false
	gloss.ZIndex = z + 3
	gloss.Parent = fill
	AnimeTheme.AddCorner(gloss, UDim.new(0.5, 0))

	local function buildBarGradient(c: Color3): ColorSequence
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, c:Lerp(Color3.new(1, 1, 1), 0.18)),
			ColorSequenceKeypoint.new(0.60, c),
			ColorSequenceKeypoint.new(1.00, c:Lerp(Color3.fromHex("#09131E"), 0.25)),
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
			TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(clamped, 1),
			}):Play()
		end,
		SetFillColor = function(newColor: Color3)
			grad.Color = buildBarGradient(newColor)
		end,
	}
end

function AnimeTheme.CreateSegmentedProgressBar(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	_segments: number,
	fillColor: Color3,
	zIndex: number?
): ProgressBarHandle
	return AnimeTheme.CreateProgressBar(parent, pos, size, fillColor, zIndex)
end

function AnimeTheme.CreateBoxedStatCard(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	statTitle: string,
	statArtKey: string,
	accentColor: Color3,
	zIndex: number?
)
	local z = zIndex or 48
	local box = AnimeTheme.CreateInnerCard(parent, size, pos, accentColor, z)
	local isTall = (size.Y.Scale == 0 and size.Y.Offset >= 60)

	AnimeIcons.CreateImage(box, statArtKey, {
		Name = "StatIconAI",
		Position = UDim2.fromOffset(if isTall then 12 else 10, if isTall then 10 else 8),
		Size = UDim2.fromOffset(if isTall then 22 else 20, if isTall then 22 else 20),
		DropShadow = true,
		ZIndex = z + 2,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(if isTall then 40 else 35, if isTall then 9 else 6)
	titleLbl.Size = UDim2.new(1, if isTall then -50 else -44, 0, if isTall then 16 else 14)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = if isTall then 12 else 10
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = accentColor
	titleLbl.Text = statTitle
	titleLbl.ZIndex = z + 2
	titleLbl.Parent = box
	AnimeTheme.ApplyTextConstraint(titleLbl, 8, if isTall then 12 else 10)
	AnimeTheme.ApplyTextStroke(titleLbl, 1.4)

	local rankLbl = Instance.new("TextLabel")
	rankLbl.Name = "RankLabel"
	rankLbl.Position = UDim2.new(0, 8, 1, if isTall then -22 else -18)
	rankLbl.Size = UDim2.fromOffset(26, if isTall then 18 else 15)
	rankLbl.BackgroundTransparency = 1
	rankLbl.Font = Enum.Font.BuilderSansExtraBold
	rankLbl.TextSize = if isTall then 15 else 12
	rankLbl.TextXAlignment = Enum.TextXAlignment.Left
	rankLbl.TextColor3 = AnimeTheme.Colors.TextGold
	rankLbl.Text = "B"
	rankLbl.ZIndex = z + 2
	rankLbl.Parent = box
	AnimeTheme.ApplyTextConstraint(rankLbl, 8, if isTall then 15 else 12)
	AnimeTheme.ApplyTextStroke(rankLbl, 1.5)

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "ValueLabel"
	valLbl.Position = UDim2.fromOffset(if isTall then 38 else 34, if isTall then 24 else 18)
	valLbl.Size = UDim2.new(1, if isTall then -46 else -41, 1, if isTall then -28 else -22)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.BuilderSansExtraBold
	valLbl.TextSize = if isTall then 19 else 14
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	valLbl.Text = "0"
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.ZIndex = z + 2
	valLbl.Parent = box
	AnimeTheme.ApplyTextConstraint(valLbl, 10, if isTall then 19 else 14)
	AnimeTheme.ApplyTextStroke(valLbl, 1.6)

	return {
		Box = box,
		SetStat = function(valueText: string, rankLetter: string?)
			valLbl.Text = valueText
			if rankLetter then
				rankLbl.Text = rankLetter
				rankLbl.TextColor3 = AnimeTheme.Colors.Potential[rankLetter] or AnimeTheme.Colors.TextGold
			end
		end,
	}
end

export type ToggleSwitchHandle = {
	Row: Frame,
	SetState: (newState: boolean) -> (),
}

function AnimeTheme.CreateToggleSwitch(
	parent: Instance,
	title: string,
	subtitle: string,
	initial: boolean,
	onToggle: (boolean) -> (),
	layoutOrder: number?,
	zIndex: number?
): ToggleSwitchHandle
	local state = initial
	local z = zIndex or 46

	local row = AnimeTheme.CreateInnerCard(
		parent,
		UDim2.fromOffset(360, 56),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		z,
		nil,
		{ EnableHoverSnap = true }
	)
	row.Name = "ToggleRow_" .. title
	if layoutOrder then
		row.LayoutOrder = layoutOrder
	end

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(14, 8)
	titleLbl.Size = UDim2.new(1, -96, 0, 20)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansBold
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = z + 2
	titleLbl.Parent = row
	AnimeTheme.ApplyTextConstraint(titleLbl, 10, 14)

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(14, 30)
	subLbl.Size = UDim2.new(1, -96, 0, 17)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.BuilderSans
	subLbl.TextSize = 12
	subLbl.TextTransparency = 0.12
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	subLbl.Text = subtitle
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.ZIndex = z + 2
	subLbl.Parent = row
	AnimeTheme.ApplyTextConstraint(subLbl, 10, 12)

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "ToggleSwitchBtn"
	toggleBtn.Text = ""
	toggleBtn.AutoButtonColor = false
	toggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	toggleBtn.Position = UDim2.new(1, -12, 0.5, 0)
	toggleBtn.Size = UDim2.fromOffset(66, 30)
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.BorderSizePixel = 0
	toggleBtn.ZIndex = z + 2
	toggleBtn.Parent = row

	local trackOnSeq = ColorSequence.new(Color3.fromHex("#49983B"), Color3.fromHex("#6FED57"))
	local trackOffSeq = ColorSequence.new(Color3.fromHex("#869EA8"), Color3.fromHex("#45616D"))

	local trackImg = AnimeIcons.CreateImage(toggleBtn, "Chrome_ToggleTrack", {
		Name = "ToggleTrackAI",
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Stretch,
		KeepAspectRatio = false,
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = z + 2,
	})
	local trackGrad = Instance.new("UIGradient")
	trackGrad.Rotation = 90
	trackGrad.Color = if state then trackOnSeq else trackOffSeq
	trackGrad.Parent = trackImg

	local stateLbl = Instance.new("TextLabel")
	stateLbl.Size = UDim2.fromScale(1, 1)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = Enum.Font.BuilderSansExtraBold
	stateLbl.TextSize = 10
	stateLbl.TextColor3 = Color3.new(1, 1, 1)
	stateLbl.Text = if state then "ON     " else "     OFF"
	stateLbl.ZIndex = z + 3
	stateLbl.Parent = toggleBtn
	AnimeTheme.ApplyTextStroke(stateLbl, 1.4)

	local knob = AnimeIcons.CreateImage(toggleBtn, "Chrome_ToggleKnob", {
		Name = "ToggleKnob",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = if state then UDim2.new(1, -25, 0.5, 0) else UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = z + 4,
	})

	AnimeTheme.AttachInteractiveButton(toggleBtn, {
		ScaleTarget = toggleBtn,
		HoverScale = 1.02,
		PressScale = 0.94,
		EnableGlowSweep = false,
	})

	local function applyVisual(newState: boolean)
		state = newState
		stateLbl.Text = if state then "ON     " else "     OFF"
		trackGrad.Color = if state then trackOnSeq else trackOffSeq
		TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = if state then UDim2.new(1, -25, 0.5, 0) else UDim2.new(0, 3, 0.5, 0),
		}):Play()
	end

	toggleBtn.Activated:Connect(function()
		applyVisual(not state)
		onToggle(state)
	end)

	return {
		Row = row,
		SetState = applyVisual,
	}
end

return AnimeTheme
