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
	ShellBg       = Color3.fromHex("#0B0B10"),
	ShellBgTop    = Color3.fromHex("#0E1018"),
	ShellBgBottom = Color3.fromHex("#060608"),
	HeaderBg      = Color3.fromHex("#0B0D14"),
	DeepSlate     = Color3.fromHex("#060608"),

	-- Layer 1: Inner Cards, Recessed Wells & Borders
	PanelBg       = Color3.fromHex("#111118"),
	CardBg        = Color3.fromHex("#0E1018"),
	CardBgHover   = Color3.fromHex("#181822"),
	SlotBg        = Color3.fromHex("#08080D"),
	InputBg       = Color3.fromHex("#0A0B10"),
	WellBorder    = Color3.fromHex("#232634"),
	Divider       = Color3.fromHex("#2D2D3A"),
	MutedBorder   = Color3.fromHex("#3F3F46"),
	GlassEdge     = Color3.fromHex("#2D2D3A"),

	-- Typography & Strokes
	TextPrimary   = Color3.fromHex("#FFFFFF"),
	TextSecondary = Color3.fromHex("#E2E8F0"),
	TextMuted     = Color3.fromHex("#9CA3AF"),
	TextGold      = Color3.fromHex("#FAC14D"),
	TextCyan      = Color3.fromHex("#5CE1FF"),
	TextGreen     = Color3.fromHex("#4ADE80"),
	TextRed       = Color3.fromHex("#F87171"),
	TextPink      = Color3.fromHex("#EA5ABC"),
	StrokeBlack   = Color3.fromHex("#000000"),

	-- Layer 2: Distinct Per-Modal Chromatic Identities
	Store = {
		Neon         = Color3.fromHex("#FAC14D"),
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
		Neon         = Color3.fromHex("#4ADE80"),
		Light        = Color3.fromHex("#2DD4BF"),
		Dark         = Color3.fromHex("#15803D"),
		TintBg       = Color3.fromHex("#0B1C14"),
		Palette      = LivingUIMotion.Palettes.EmeraldForge,
		PaletteSpeed = 54,
		FlameTint    = Color3.fromHex("#4ADE80"),
	},
	Index = {
		Neon         = Color3.fromHex("#A855F7"),
		Light        = Color3.fromHex("#C49BDF"),
		Dark         = Color3.fromHex("#521982"),
		TintBg       = Color3.fromHex("#150C24"),
		Palette      = LivingUIMotion.Palettes.VioletOrbit,
		PaletteSpeed = 75,
		FlameTint    = Color3.fromHex("#C084FC"),
	},
	Achievements = {
		Neon         = Color3.fromHex("#FAC14D"),
		Light        = Color3.fromHex("#FDE047"),
		Dark         = Color3.fromHex("#D97706"),
		TintBg       = Color3.fromHex("#1E1608"),
		Palette      = LivingUIMotion.Palettes.AnniversaryGold,
		PaletteSpeed = 48,
		FlameTint    = Color3.fromHex("#FFB732"),
	},
	Settings = {
		Neon         = Color3.fromHex("#5CE1FF"),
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
		FlameTint    = Color3.fromHex("#5CE1FF"),
	},
	Teleport = {
		Neon         = Color3.fromHex("#5CE1FF"),
		Light        = Color3.fromHex("#D5E8F6"),
		Dark         = Color3.fromHex("#0E6BFF"),
		TintBg       = Color3.fromHex("#08192C"),
		Palette      = LivingUIMotion.Palettes.FrostCyan,
		PaletteSpeed = 60,
		FlameTint    = Color3.fromHex("#74C0FC"),
	},
	Daily = {
		Neon         = Color3.fromHex("#FAC14D"),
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
		FlameTint    = Color3.fromHex("#C084FC"),
	},
	Raid = {
		Neon         = Color3.fromHex("#EF4444"),
		Light        = Color3.fromHex("#FB7185"),
		Dark         = Color3.fromHex("#991B1B"),
		TintBg       = Color3.fromHex("#1E090C"),
		Palette      = LivingUIMotion.Palettes.UnitsFireGold,
		PaletteSpeed = 54,
		FlameTint    = Color3.fromHex("#F87171"),
	},

	-- Inverted Bottom-Bright Glossy Button Palette (deeper Top -> luminous Bottom)
	ActionGreen  = { Light = Color3.fromHex("#6FED57"), Dark = Color3.fromHex("#49983B"), Top = Color3.fromHex("#49983B"), Bottom = Color3.fromHex("#6FED57") },
	ActionOrange = { Light = Color3.fromHex("#EE9A3B"), Dark = Color3.fromHex("#B36023"), Top = Color3.fromHex("#B36023"), Bottom = Color3.fromHex("#EE9A3B") },
	ActionGold   = { Light = Color3.fromHex("#F7EF6C"), Dark = Color3.fromHex("#DEAF3A"), Top = Color3.fromHex("#DEAF3A"), Bottom = Color3.fromHex("#F7EF6C") },
	ActionPurple = { Light = Color3.fromHex("#964FD2"), Dark = Color3.fromHex("#622898"), Top = Color3.fromHex("#622898"), Bottom = Color3.fromHex("#964FD2") },
	ActionRed    = { Light = Color3.fromHex("#D5344A"), Dark = Color3.fromHex("#912433"), Top = Color3.fromHex("#912433"), Bottom = Color3.fromHex("#D5344A") },
	ActionCyan   = { Light = Color3.fromHex("#5CE1FF"), Dark = Color3.fromHex("#0E6BFF"), Top = Color3.fromHex("#0E6BFF"), Bottom = Color3.fromHex("#5CE1FF") },
	ActionSlate  = { Light = Color3.fromHex("#262830"), Dark = Color3.fromHex("#1A1C24"), Top = Color3.fromHex("#262830"), Bottom = Color3.fromHex("#1A1C24") },

	-- Rarity Spectrum (Mythical cycles 360 rainbow; Secret stays static ominous Blood-Crimson)
	Rarity = {
		Common    = { Main = Color3.fromHex("#CBD5E1"), Dark = Color3.fromHex("#475569"), Bg = Color3.fromHex("#14161E") },
		Uncommon  = { Main = Color3.fromHex("#4ADE80"), Dark = Color3.fromHex("#15803D"), Bg = Color3.fromHex("#0D1E15") },
		Rare      = { Main = Color3.fromHex("#60A5FA"), Dark = Color3.fromHex("#1D4ED8"), Bg = Color3.fromHex("#0D172B") },
		Epic      = { Main = Color3.fromHex("#A855F7"), Dark = Color3.fromHex("#6D28D9"), Bg = Color3.fromHex("#18102A") },
		Legendary = { Main = Color3.fromHex("#FACC15"), Dark = Color3.fromHex("#D97706"), Bg = Color3.fromHex("#23170A") },
		Mythical  = { Main = Color3.fromHex("#F43F5E"), Dark = Color3.fromHex("#9F1239"), Bg = Color3.fromHex("#2A0A18") },
		Secret    = { Main = Color3.fromHex("#DC2626"), Dark = Color3.fromHex("#450A0A"), Bg = Color3.fromHex("#160406") },
		Craft     = { Main = Color3.fromHex("#38BDF8"), Dark = Color3.fromHex("#0E7490"), Bg = Color3.fromHex("#0B1C26") },
	} :: { [string]: RaritySpec },

	-- Potential Ranks (D -> S)
	Potential = {
		D = Color3.fromHex("#94A3B8"),
		C = Color3.fromHex("#4ADE80"),
		B = Color3.fromHex("#38BDF8"),
		A = Color3.fromHex("#C084FC"),
		S = Color3.fromHex("#FDE047"),
	} :: { [string]: Color3 },

	-- Stat Accents
	StatHP  = Color3.fromHex("#22C55E"),
	StatDMG = Color3.fromHex("#EF4444"),
	StatSPD = Color3.fromHex("#06B6D4"),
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
	for _, ch in ipairs(obj:GetChildren()) do
		if ch:IsA("UIStroke") and ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			ch.Thickness = thickness or 1.8
			ch.Color = color or AnimeTheme.Colors.StrokeBlack
			return ch
		end
	end
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Thickness = thickness or 1.8
	s.Color = color or AnimeTheme.Colors.StrokeBlack
	s.Parent = obj
	return s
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

	btn.MouseLeave:Connect(function()
		st.Hovered = false
		st.Pressed = false
		if st.Stroke and st.Stroke.Parent then
			if st.SnapWhiteHover then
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
			TweenService:Create(st.IconObj, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = st.BaseIconPos,
				Rotation = 0,
			}):Play()
		end
		if st.Breathing then
			tweenMotionScale(st, 1.0, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(0.15, function()
				resumeBreathingIfIdle(btn, st)
			end)
		else
			tweenMotionScale(st, 1.0, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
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
	badge.BackgroundColor3 = Color3.fromHex("#060608")
	badge.BackgroundTransparency = 0.04
	badge.BorderSizePixel = 0
	badge.ZIndex = zIndex
	badge.Parent = parent
	AnimeTheme.AddCorner(badge, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(badge, Color3.fromHex("#E2E8F0"), 1.5, 0.20)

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
	container.BackgroundColor3 = Color3.fromHex("#0B0D12")
	container.BackgroundTransparency = 0.06
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent

	AnimeTheme.AddCorner(container, UDim.new(0, 10))

	-- Subtle obsidian vertical tone
	local bgGrad = Instance.new("UIGradient")
	bgGrad.Name = "ObsidianGradient"
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new(
		if isAccentVivid then accent:Lerp(Color3.fromHex("#11131C"), 0.86) else Color3.fromHex("#11131A"),
		Color3.fromHex("#07080C")
	)
	bgGrad.Parent = container

	if isAccentVivid then
		createRadialSpotlight(container, accent, z + 1, 0.72, if opts and opts.SpotlightAlpha then opts.SpotlightAlpha else 0.84)
	end

	local stroke = Instance.new("UIStroke")
	stroke.Name = "CardStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = 1.5
	stroke.Transparency = if isAccentVivid or (opts and opts.Iridescent) then 0.08 else 0.35
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = container

	if opts and opts.Iridescent then
		LivingUIMotion.AttachRotatingGradient(stroke, LivingUIMotion.Palettes.IridescentSlot, 50, 0)
	else
		local sGrad = Instance.new("UIGradient")
		sGrad.Name = "StrokeGradient"
		sGrad.Rotation = 90
		sGrad.Color = ColorSequence.new(accent, accent:Lerp(Color3.fromHex("#181822"), 0.58))
		sGrad.Parent = stroke
	end

	if opts and opts.EnableHoverSnap then
		AnimeTheme.AttachCardHoverSnap(container, stroke)
	end

	-- 1px crisp top inner specular highlight
	local sheen = Instance.new("Frame")
	sheen.Name = "TopSheen"
	sheen.Size = UDim2.new(1, -16, 0, 1)
	sheen.Position = UDim2.fromOffset(8, 1)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.80
	sheen.BorderSizePixel = 0
	sheen.Active = false
	sheen.ZIndex = z + 1
	sheen.Parent = container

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
	root.BackgroundTransparency = 0.06
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.ZIndex = z
	root.Parent = parent
	AnimeTheme.AddCorner(root, UDim.new(0, 10))

	local tintGrad = Instance.new("UIGradient")
	tintGrad.Name = "RarityTintGradient"
	tintGrad.Rotation = 90
	tintGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), rarityColor:Lerp(Color3.fromHex("#0B0D12"), 0.68))
	tintGrad.Parent = root

	local spotlight = createRadialSpotlight(root, rarityColor, z + 1, 0.80, 0.76)

	local slotStroke = Instance.new("UIStroke")
	slotStroke.Name = "SlotStroke"
	slotStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	slotStroke.LineJoinMode = Enum.LineJoinMode.Round
	slotStroke.Thickness = 1.5
	slotStroke.Transparency = 0.05
	slotStroke.Color = Color3.new(1, 1, 1)
	slotStroke.Parent = root

	local strokeGrad: UIGradient
	if opts and opts.Iridescent then
		strokeGrad = LivingUIMotion.AttachRotatingGradient(slotStroke, LivingUIMotion.Palettes.IridescentSlot, 50, opts.PhaseDeg or 0)
	elseif opts and opts.IsRainbow then
		strokeGrad = Instance.new("UIGradient")
		strokeGrad.Name = "SlotRainbowGrad"
		strokeGrad.Rotation = 45
		strokeGrad.Parent = slotStroke
		LivingUIMotion.AttachMythicRainbow(strokeGrad, 54, opts.PhaseDeg or 0)
	else
		strokeGrad = Instance.new("UIGradient")
		strokeGrad.Name = "SlotStrokeGrad"
		strokeGrad.Rotation = 90
		strokeGrad.Color = ColorSequence.new(rarityColor:Lerp(Color3.new(1, 1, 1), 0.18), rarityColor:Lerp(Color3.fromHex("#08080D"), 0.45))
		strokeGrad.Parent = slotStroke
	end

	local inner = Instance.new("Frame")
	inner.Name = "SlotInner"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -10, 1, -10)
	inner.BackgroundTransparency = 1
	inner.ClipsDescendants = true
	inner.ZIndex = z + 2
	inner.Parent = root

	if opts and opts.EnableHoverSnap then
		AnimeTheme.AttachCardHoverSnap(root, slotStroke)
	end

	local function applyRarity(color: Color3, newBg: Color3?)
		spotlight.BackgroundColor3 = color
		local softGrad = spotlight:FindFirstChild("SoftGlowGradient")
		if softGrad and softGrad:IsA("UIGradient") then
			softGrad.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.20), color)
		end
		if not (opts and (opts.Iridescent or opts.IsRainbow)) then
			strokeGrad.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.18), color:Lerp(Color3.fromHex("#08080D"), 0.45))
		end
		tintGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), color:Lerp(Color3.fromHex("#0B0D12"), 0.68))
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

function AnimeTheme.CreateHudStoreBanner(cfg: HudStoreBannerConfig): TextButton
	local sz = cfg.Size or UDim2.fromOffset(136, 42)
	local neonStart = cfg.NeonColor or cfg.FrameTint or Color3.fromHex("#DF4D7E")
	local neonEnd = cfg.NeonEndColor or Color3.fromHex("#E29760")
	local tintBg = cfg.TintBg or Color3.fromHex("#641B42")

	local btn = Instance.new("TextButton")
	btn.Name = cfg.Name or "HudBtn_Store"
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.Position = cfg.Position
	btn.Size = sz
	btn.ClipsDescendants = false
	btn.ZIndex = 15
	btn.Parent = cfg.Parent

	local body = Instance.new("Frame")
	body.Name = "BannerBody"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = tintBg
	body.BackgroundTransparency = 0.14
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.ZIndex = 15
	body.Parent = btn
	AnimeTheme.AddCorner(body, UDim.new(0, 10))
	AnimeTheme.AddGradient(body, tintBg:Lerp(Color3.fromHex("#0B0B10"), 0.35), tintBg:Lerp(Color3.new(1, 1, 1), 0.10), 90)

	local stroke, _sGrad = AnimeTheme.AddNeonStroke(body, neonStart, neonEnd, 2.0)

	local sheen = Instance.new("Frame")
	sheen.Name = "TopSheen"
	sheen.Size = UDim2.new(1, -12, 0, 1)
	sheen.Position = UDim2.fromOffset(6, 1)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.55
	sheen.BorderSizePixel = 0
	sheen.Active = false
	sheen.ZIndex = 17
	sheen.Parent = body

	local iconImg = AnimeIcons.CreateImage(body, cfg.ArtKey or "Store", {
		Name = "StoreIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		DropShadow = true,
		ZIndex = 18,
	})

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Position = UDim2.fromOffset(42, 0)
	lbl.Size = UDim2.new(1, -48, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.BuilderSansExtraBold
	lbl.TextSize = cfg.TextSize or 16
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Text = cfg.LabelText or "Store"
	lbl.ZIndex = 19
	lbl.Parent = body
	AnimeTheme.ApplyTextConstraint(lbl, 11, cfg.TextSize or 16)
	AnimeTheme.ApplyTextStroke(lbl, 2.0, Color3.new(0, 0, 0))

	if cfg.EnableSheen ~= false then
		LivingUIMotion.AttachSpecularSheen(body, 3.5, 0.28)
	end

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		createHotkeyBadge(btn, cfg.Hotkey, 23)
	end

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconImg,
		HoverScale = 1.03,
		PressScale = 0.93,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0, 10),
		SnapWhiteHover = true,
	})

	btn.MouseButton1Click:Connect(cfg.OnClick)
	return btn
end

export type SquareHudConfig = {
	Parent: Instance,
	Name: string,
	Position: UDim2,
	SizePx: number?,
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
	local px = cfg.SizePx or 64
	local baseZ = cfg.ZIndex or 15
	local neonStart = cfg.NeonColor
	local neonEnd = cfg.NeonEndColor or neonStart:Lerp(Color3.new(1, 1, 1), 0.18)
	local tintBg = cfg.TintBg or neonStart:Lerp(Color3.fromHex("#0B0B10"), 0.72)

	local btn = Instance.new("TextButton")
	btn.Name = cfg.Name
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.Position = cfg.Position
	btn.Size = UDim2.fromOffset(px, px)
	btn.ClipsDescendants = false
	btn.ZIndex = baseZ
	btn.Parent = cfg.Parent

	local body = Instance.new("Frame")
	body.Name = "SquareBody"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = tintBg
	body.BackgroundTransparency = 0.14
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.ZIndex = baseZ + 1
	body.Parent = btn
	AnimeTheme.AddCorner(body, UDim.new(0, 10))
	local bodyGrad = AnimeTheme.AddGradient(body, tintBg:Lerp(Color3.fromHex("#060608"), 0.35), tintBg:Lerp(neonStart, 0.18), 90)

	local stroke, strokeGrad = AnimeTheme.AddNeonStroke(body, neonStart, neonEnd, 2.0)

	local sheen = Instance.new("Frame")
	sheen.Name = "TopSheen"
	sheen.Size = UDim2.new(1, -10, 0, 1)
	sheen.Position = UDim2.fromOffset(5, 1)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.55
	sheen.BorderSizePixel = 0
	sheen.Active = false
	sheen.ZIndex = baseZ + 3
	sheen.Parent = body

	local proxy = Instance.new("ImageLabel")
	proxy.Name = "SquareFrameAI"
	proxy.Size = UDim2.fromScale(0, 0)
	proxy.BackgroundTransparency = 1
	proxy.Image = ""
	proxy.ImageColor3 = neonStart
	proxy.Visible = false
	proxy.ZIndex = baseZ + 1
	proxy.Parent = body

	local iconSize = math.floor(px * 0.58)
	local iconImg = AnimeIcons.CreateImage(body, cfg.ArtKey, {
		Name = "CenterIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.44, 0),
		Size = UDim2.fromOffset(iconSize, iconSize),
		DropShadow = true,
		ZIndex = baseZ + 5,
	})

	-- Breakout bottom label straddling the lower border with heavy black stroke
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, 6)
	lbl.Size = UDim2.fromOffset(px + 18, 18)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.BuilderSansExtraBold
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Text = cfg.LabelText
	lbl.ZIndex = baseZ + 7
	lbl.Parent = btn
	AnimeTheme.ApplyTextConstraint(lbl, 9, 13)
	AnimeTheme.ApplyTextStroke(lbl, 2.0, Color3.new(0, 0, 0))

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		createHotkeyBadge(btn, cfg.Hotkey, baseZ + 8)
	end

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconImg,
		HoverScale = 1.04,
		PressScale = 0.93,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0, 10),
		SnapWhiteHover = true,
	})

	btn.MouseButton1Click:Connect(cfg.OnClick)

	local function applyTint(color: Color3)
		strokeGrad.Color = ColorSequence.new(color, color:Lerp(Color3.new(1, 1, 1), 0.18))
		local nextTint = color:Lerp(Color3.fromHex("#0B0B10"), 0.68)
		body.BackgroundColor3 = nextTint
		bodyGrad.Color = ColorSequence.new(nextTint:Lerp(Color3.fromHex("#060608"), 0.35), nextTint:Lerp(color, 0.22))
	end

	proxy:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		applyTint(proxy.ImageColor3)
	end)

	return {
		Button = btn,
		FrameImage = proxy,
		IconImage = iconImg,
		Label = lbl,
		SetTint = function(color: Color3)
			proxy.ImageColor3 = color
			applyTint(color)
		end,
	}
end

-- ============================================================================
-- 3. PILL TABS & DARK FANTASY ACTION BUTTONS
-- ============================================================================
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
	btn.BackgroundTransparency = 0.14
	btn.BorderSizePixel = 0
	btn.Size = size
	if layoutOrder then
		btn.LayoutOrder = layoutOrder
	end
	btn.ZIndex = baseZ
	btn.Parent = parent
	AnimeTheme.AddCorner(btn, UDim.new(0, 6))
	local grad = AnimeTheme.AddGradient(btn, Color3.fromRGB(255, 255, 255), Color3.fromHex("#CBD5E1"), 90)
	local stroke = AnimeTheme.AddGlassStroke(btn, AnimeTheme.Colors.GlassEdge, 1.0, 0.82)

	local proxy = Instance.new("ImageLabel")
	proxy.Name = "PillFrameAI"
	proxy.Size = UDim2.fromScale(0, 0)
	proxy.BackgroundTransparency = 1
	proxy.Image = ""
	proxy.ImageColor3 = AnimeTheme.Colors.CardBg
	proxy.Visible = false
	proxy.ZIndex = baseZ
	proxy.Parent = btn

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, -12, 1, -2)
	lbl.Position = UDim2.fromOffset(6, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.BuilderSansBold
	lbl.TextSize = 13
	lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	lbl.Text = text
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = baseZ + 2
	lbl.Parent = btn
	AnimeTheme.ApplyTextConstraint(lbl, 9, 14)

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		HoverScale = 1.02,
		PressScale = 0.94,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0, 6),
	})

	btn.MouseButton1Click:Connect(onClick)

	local function setActive(isActive: boolean)
		if isActive then
			btn.BackgroundColor3 = activeColor:Lerp(Color3.fromHex("#0B0B10"), 0.72)
			btn.BackgroundTransparency = 0.06
			grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromHex("#CBD5E1"))
			stroke.Color = activeColor
			stroke.Thickness = 1.6
			stroke.Transparency = 0.10
			lbl.TextColor3 = Color3.new(1, 1, 1)
			proxy.ImageColor3 = activeColor
			local st = motionStates[btn]
			if st then
				st.BaseColor = activeColor
				st.BaseThickness = 1.6
				st.BaseTransparency = 0.10
			end
		else
			btn.BackgroundColor3 = AnimeTheme.Colors.PanelBg
			btn.BackgroundTransparency = 0.16
			grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromHex("#BEBFC9"))
			stroke.Color = AnimeTheme.Colors.Divider
			stroke.Thickness = 1.2
			stroke.Transparency = 0.55
			lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
			proxy.ImageColor3 = Color3.fromHex("#1E293B")
			local st = motionStates[btn]
			if st then
				st.BaseColor = AnimeTheme.Colors.Divider
				st.BaseThickness = 1.2
				st.BaseTransparency = 0.55
			end
		end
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

	-- Layer 4: Subtle outer colored bloom halo behind button
	local bloom = Instance.new("Frame")
	bloom.Name = "OuterBloom"
	bloom.AnchorPoint = Vector2.new(0.5, 0.5)
	bloom.Position = UDim2.fromScale(0.5, 0.5)
	bloom.Size = UDim2.new(1, 6, 1, 6)
	bloom.BackgroundColor3 = bottomCol
	bloom.BackgroundTransparency = 0.82
	bloom.BorderSizePixel = 0
	bloom.Active = false
	bloom.ZIndex = baseZ
	bloom.Parent = btn
	AnimeTheme.AddCorner(bloom, UDim.new(0, cornerPx + 2))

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

	-- Layer 2: Inverted bottom-bright vertical gradient (deeper Top -> luminous Bottom)
	local grad = Instance.new("UIGradient")
	grad.Name = "ArtGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(topCol, bottomCol)
	grad.Parent = face

	-- Layer 1: Crisp dark contour (#080A10) that snaps to #FFFFFF 2px in 1 frame on hover
	local restStrokeColor = cfg.StrokeColor or Color3.fromHex("#080A10")
	local stroke = Instance.new("UIStroke")
	stroke.Name = "BtnContour"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = 2.0
	stroke.Color = restStrokeColor
	stroke.Transparency = 0
	stroke.Parent = face

	-- Layer 3: Crisp inner top specular gloss rim
	local topGloss = Instance.new("Frame")
	topGloss.Name = "TopSpecular"
	topGloss.Size = UDim2.new(1, -4, 0.44, 0)
	topGloss.Position = UDim2.fromOffset(2, 2)
	topGloss.BackgroundColor3 = Color3.new(1, 1, 1)
	topGloss.BackgroundTransparency = 0
	topGloss.BorderSizePixel = 0
	topGloss.Active = false
	topGloss.ZIndex = baseZ + 2
	topGloss.Parent = face
	AnimeTheme.AddCorner(topGloss, UDim.new(0, math.max(4, cornerPx - 2)))

	local glossGrad = Instance.new("UIGradient")
	glossGrad.Rotation = 90
	glossGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.58),
		NumberSequenceKeypoint.new(0.45, 0.88),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	glossGrad.Parent = topGloss

	-- Compatibility proxy for any legacy FaceGradientRef / BtnPlateAI lookup
	local proxy = Instance.new("ImageLabel")
	proxy.Name = "BtnPlateAI"
	proxy.Size = UDim2.fromScale(0, 0)
	proxy.BackgroundTransparency = 1
	proxy.Image = ""
	proxy.Visible = false
	proxy.ZIndex = baseZ + 1
	proxy.Parent = face

	local textLeft = 8
	local textWidthSub = -16
	local iconObj: ImageLabel? = nil
	if cfg.IconKey and cfg.IconKey ~= "" then
		iconObj = AnimeIcons.CreateImage(face, cfg.IconKey, {
			Name = "BtnIconAI",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(18, 18),
			DropShadow = true,
			ZIndex = baseZ + 3,
		})
		textLeft = 32
		textWidthSub = -40
	end

	-- Layer 5: Bold Italic white label + 2.2px black stroke + generous padding for diacritics
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, textWidthSub, 1, 0)
	lbl.Position = UDim2.fromOffset(textLeft, 0)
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
	AnimeTheme.ApplyTextStroke(lbl, 2.2, Color3.new(0, 0, 0))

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
			bloom.BackgroundColor3 = nextBottom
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
				bloom.BackgroundColor3 = nextBottom
				lbl.TextColor3 = Color3.new(1, 1, 1)
				face.BackgroundTransparency = 0.02
				stroke.Color = restStrokeColor
				stroke.Transparency = 0
				local st = motionStates[btn]
				if st then
					st.BaseColor = restStrokeColor
					st.BaseTransparency = 0
				end
			else
				grad.Color = ColorSequence.new(
					AnimeTheme.Colors.ActionSlate.Top or AnimeTheme.Colors.ActionSlate.Light,
					AnimeTheme.Colors.ActionSlate.Bottom or AnimeTheme.Colors.ActionSlate.Dark
				)
				bloom.Visible = false
				lbl.TextColor3 = AnimeTheme.Colors.TextMuted
				face.BackgroundTransparency = 0.14
				stroke.Color = AnimeTheme.Colors.MutedBorder
				stroke.Transparency = 0.25
				local st = motionStates[btn]
				if st then
					st.BaseColor = AnimeTheme.Colors.MutedBorder
					st.BaseTransparency = 0.25
				end
			end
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
	SetTheme: (themeKeyOrSeq: string | ColorSequence, flameTint: Color3?, speed: number?) -> (),
}

local function resolvePaletteAndMeta(
	keyOrSeq: string | ColorSequence,
	fallbackNeon: Color3,
	fallbackLight: Color3,
	fallbackDark: Color3
): (ColorSequence, number, Color3, Color3)
	if typeof(keyOrSeq) == "ColorSequence" then
		local seq = keyOrSeq :: ColorSequence
		local kps = seq.Keypoints
		local midCol = if #kps >= 2 then kps[math.ceil(#kps * 0.5)].Value else fallbackNeon
		return seq, 54, midCol, midCol
	end
	local key = keyOrSeq :: string
	local namedAccent = (AnimeTheme.Colors :: any)[key]
	if type(namedAccent) == "table" and namedAccent.Palette then
		return namedAccent.Palette,
			namedAccent.PaletteSpeed or 54,
			namedAccent.Neon or fallbackNeon,
			namedAccent.FlameTint or namedAccent.Light or fallbackLight
	end
	local namedPalette = (LivingUIMotion.Palettes :: any)[key]
	if typeof(namedPalette) == "ColorSequence" then
		local seq = namedPalette :: ColorSequence
		local speed = (LivingUIMotion.PaletteSpeeds :: any)[key] or 54
		local kps = seq.Keypoints
		local midCol = if #kps >= 2 then kps[math.ceil(#kps * 0.5)].Value else fallbackNeon
		return seq, speed, midCol, midCol
	end
	local synth = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, fallbackDark),
		ColorSequenceKeypoint.new(0.5, fallbackNeon),
		ColorSequenceKeypoint.new(1.0, fallbackDark),
	})
	return synth, 54, fallbackNeon, fallbackLight
end

function AnimeTheme.CreateModalWindow(cfg: ModalConfig): ModalWindowHandle
	local accentNeon = cfg.AccentNeon or AnimeTheme.Colors.Units.Neon
	local accentLight = cfg.AccentLight or AnimeTheme.Colors.Units.Light
	local accentDark = cfg.AccentDark or AnimeTheme.Colors.Units.Dark

	local initialPalette, initialSpeed, initialBloomCol, initialFlameCol = resolvePaletteAndMeta(
		cfg.Palette or cfg.ThemeKey or "Units",
		accentNeon,
		accentLight,
		accentDark
	)
	if cfg.Palette then
		initialPalette = cfg.Palette
	end
	if cfg.PaletteSpeed then
		initialSpeed = cfg.PaletteSpeed
	end
	if cfg.FlameTint then
		initialFlameCol = cfg.FlameTint
	end
	local activeFlameTint = initialFlameCol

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

	-- Layer 1: Outer soft colored bloom halo behind Double-Ring chassis
	local outerBloom = Instance.new("Frame")
	outerBloom.Name = "OuterBloom"
	outerBloom.AnchorPoint = Vector2.new(0.5, 0.5)
	outerBloom.Position = UDim2.fromScale(0.5, 0.5)
	outerBloom.Size = UDim2.new(1, 8, 1, 8)
	outerBloom.BackgroundColor3 = initialBloomCol
	outerBloom.BackgroundTransparency = 0.78
	outerBloom.BorderSizePixel = 0
	outerBloom.Active = false
	outerBloom.ZIndex = 40
	outerBloom.Parent = root
	AnimeTheme.AddCorner(outerBloom, UDim.new(0, 18))

	-- Layer 2: Outer Obsidian Ring + synchronized living rotating perimeter UIStroke
	local outerRing = Instance.new("Frame")
	outerRing.Name = "OuterObsidianRing"
	outerRing.Size = UDim2.fromScale(1, 1)
	outerRing.BackgroundColor3 = Color3.fromHex("#07070A")
	outerRing.BackgroundTransparency = 0.05
	outerRing.BorderSizePixel = 0
	outerRing.ZIndex = 41
	outerRing.Parent = root
	AnimeTheme.AddCorner(outerRing, UDim.new(0, 14))

	local outerStroke = Instance.new("UIStroke")
	outerStroke.Name = "PerimeterStroke"
	outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerStroke.LineJoinMode = Enum.LineJoinMode.Round
	outerStroke.Thickness = 2.4
	outerStroke.Color = Color3.new(1, 1, 1)
	outerStroke.Transparency = 0
	outerStroke.Parent = outerRing
	LivingUIMotion.AttachRotatingGradient(outerStroke, initialPalette, initialSpeed, 0)

	-- Layer 3: 6px matte-black gutter enclosing inner obsidian container + subtle tiled pattern
	local innerObsidian = Instance.new("Frame")
	innerObsidian.Name = "InnerObsidian"
	innerObsidian.Position = UDim2.fromOffset(6, 6)
	innerObsidian.Size = UDim2.new(1, -12, 1, -12)
	innerObsidian.BackgroundColor3 = Color3.fromHex("#0B0B10")
	innerObsidian.BackgroundTransparency = 0.05
	innerObsidian.BorderSizePixel = 0
	innerObsidian.ClipsDescendants = true
	innerObsidian.ZIndex = 42
	innerObsidian.Parent = root
	AnimeTheme.AddCorner(innerObsidian, UDim.new(0, 10))
	AnimeTheme.AddGlassStroke(innerObsidian, Color3.fromHex("#2D2D3A"), 1.0, 0.35)

	AnimeIcons.CreateImage(innerObsidian, "Chrome_HudPattern", {
		Name = "ObsidianTilePattern",
		Size = UDim2.fromScale(1, 1),
		TileSize = UDim2.fromOffset(180, 180),
		ImageTransparency = 0.94,
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = 43,
	})

	local popScale = Instance.new("UIScale")
	popScale.Name = "ModalPopScale"
	popScale.Scale = 0.84
	popScale.Parent = root

	-- Layer 4: Breakout Top Chrome (Blade Ribbon + Spirit-Flame [X])
	local headerBar = Instance.new("Frame")
	headerBar.Name = "HeaderBar"
	headerBar.Position = UDim2.fromOffset(0, 0)
	headerBar.Size = UDim2.new(1, 0, 0, 52)
	headerBar.BackgroundTransparency = 1
	headerBar.BorderSizePixel = 0
	headerBar.ClipsDescendants = false
	headerBar.ZIndex = 66
	headerBar.Parent = root

	local ribbon = Instance.new("Frame")
	ribbon.Name = "RibbonHeader"
	ribbon.Position = UDim2.new(0, -12, 0, -14)
	ribbon.Size = UDim2.fromOffset(268, 42)
	ribbon.BackgroundTransparency = 1
	ribbon.BorderSizePixel = 0
	ribbon.ClipsDescendants = false
	ribbon.ZIndex = 68
	ribbon.Parent = headerBar

	local function extractBladeStops(seq: ColorSequence): (Color3, Color3, Color3)
		local kps = seq.Keypoints
		local cStart = if #kps >= 1 then kps[1].Value else accentDark
		local cMid = if #kps >= 2 then kps[math.ceil(#kps * 0.5)].Value else accentNeon
		local cEnd = if #kps >= 1 then kps[#kps].Value else accentLight
		return cStart, cMid, cEnd
	end

	local initStart, initMid, initEnd = extractBladeStops(initialPalette)

	-- Folded wrap-around corner flap tucking cleanly behind the modal's left rim
	local wrapFold = Instance.new("Frame")
	wrapFold.Name = "WrapFold"
	wrapFold.Position = UDim2.fromOffset(2, 26)
	wrapFold.Size = UDim2.fromOffset(18, 18)
	wrapFold.Rotation = -28
	wrapFold.BackgroundColor3 = initStart:Lerp(Color3.fromHex("#0B0B10"), 0.58)
	wrapFold.BorderSizePixel = 0
	wrapFold.Active = false
	wrapFold.ZIndex = 66
	wrapFold.Parent = ribbon
	AnimeTheme.AddCorner(wrapFold, UDim.new(0, 4))
	local wrapStroke = AnimeTheme.AddGlassStroke(wrapFold, Color3.fromHex("#080A10"), 1.6, 0)

	-- Crisp dark outer comic contour behind the swept metallic blade
	local bladeContour = Instance.new("Frame")
	bladeContour.Name = "BladeContour"
	bladeContour.Position = UDim2.fromOffset(-2, -2)
	bladeContour.Size = UDim2.new(1, 4, 1, 4)
	bladeContour.BackgroundColor3 = Color3.fromHex("#080A10")
	bladeContour.BorderSizePixel = 0
	bladeContour.Active = false
	bladeContour.ZIndex = 67
	bladeContour.Parent = ribbon
	AnimeTheme.AddCorner(bladeContour, UDim.new(0, 12))

	-- Main swept blade shell with synchronized living theme border
	local bladeBody = Instance.new("Frame")
	bladeBody.Name = "BladeBody"
	bladeBody.Size = UDim2.fromScale(1, 1)
	bladeBody.BackgroundColor3 = Color3.fromHex("#0B0B10")
	bladeBody.BorderSizePixel = 0
	bladeBody.ClipsDescendants = true
	bladeBody.ZIndex = 68
	bladeBody.Parent = ribbon
	AnimeTheme.AddCorner(bladeBody, UDim.new(0, 10))

	local bladeStroke = Instance.new("UIStroke")
	bladeStroke.Name = "BladeThemeStroke"
	bladeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bladeStroke.LineJoinMode = Enum.LineJoinMode.Round
	bladeStroke.Thickness = 2.0
	bladeStroke.Color = Color3.new(1, 1, 1)
	bladeStroke.Transparency = 0
	bladeStroke.Parent = bladeBody
	LivingUIMotion.AttachRotatingGradient(bladeStroke, initialPalette, initialSpeed, 0)

	-- Rich deep-obsidian-left to vibrant-theme-right inner blade gradient
	local bladeFill = Instance.new("Frame")
	bladeFill.Name = "BladeFill"
	bladeFill.Size = UDim2.fromScale(1, 1)
	bladeFill.BackgroundColor3 = Color3.new(1, 1, 1)
	bladeFill.BorderSizePixel = 0
	bladeFill.Active = false
	bladeFill.ZIndex = 68
	bladeFill.Parent = bladeBody
	AnimeTheme.AddCorner(bladeFill, UDim.new(0, 10))

	local bladeFillGrad = Instance.new("UIGradient")
	bladeFillGrad.Name = "BladeFillGradient"
	bladeFillGrad.Rotation = 12
	bladeFillGrad.Parent = bladeFill

	-- Subtle diagonal slash highlight on the right tip + crisp 1px top specular gloss
	local rightSlash = Instance.new("Frame")
	rightSlash.Name = "RightDiagonalSlash"
	rightSlash.AnchorPoint = Vector2.new(1, 0.5)
	rightSlash.Position = UDim2.new(1, 14, 0.5, 0)
	rightSlash.Size = UDim2.fromOffset(32, 64)
	rightSlash.Rotation = 22
	rightSlash.BackgroundColor3 = initMid:Lerp(Color3.new(1, 1, 1), 0.35)
	rightSlash.BackgroundTransparency = 0.82
	rightSlash.BorderSizePixel = 0
	rightSlash.Active = false
	rightSlash.ZIndex = 69
	rightSlash.Parent = bladeBody

	local bladeGloss = Instance.new("Frame")
	bladeGloss.Name = "BladeTopGloss"
	bladeGloss.Size = UDim2.new(1, -16, 0, 1)
	bladeGloss.Position = UDim2.fromOffset(8, 2)
	bladeGloss.BackgroundColor3 = Color3.new(1, 1, 1)
	bladeGloss.BackgroundTransparency = 0.62
	bladeGloss.BorderSizePixel = 0
	bladeGloss.Active = false
	bladeGloss.ZIndex = 69
	bladeGloss.Parent = bladeBody

	-- Left metallic rivet/stud emblem (matches reference frame 1:1)
	local rivet = Instance.new("Frame")
	rivet.Name = "LeftRivet"
	rivet.AnchorPoint = Vector2.new(0.5, 0.5)
	rivet.Position = UDim2.new(0, 18, 0.5, 0)
	rivet.Size = UDim2.fromOffset(14, 14)
	rivet.BackgroundColor3 = Color3.new(1, 1, 1)
	rivet.BorderSizePixel = 0
	rivet.Active = false
	rivet.ZIndex = 70
	rivet.Parent = bladeBody
	AnimeTheme.AddCorner(rivet, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(rivet, Color3.fromHex("#080A10"), 1.5, 0)
	local rivetGrad = Instance.new("UIGradient")
	rivetGrad.Rotation = 135
	rivetGrad.Parent = rivet

	-- Clean header without broken Unicode sparkle glyph (anti-slop visual discipline)
	local function applyBladeTheme(seq: ColorSequence, flameCol: Color3)
		local cStart, cMid, _cEnd = extractBladeStops(seq)
		local leftDeep = cStart:Lerp(Color3.fromHex("#0D0D16"), 0.52)
		local centerRich = cStart:Lerp(cMid, 0.45):Lerp(Color3.fromHex("#141222"), 0.25)
		local rightLuminous = cMid:Lerp(flameCol, 0.40)
		bladeFillGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, leftDeep),
			ColorSequenceKeypoint.new(0.55, centerRich),
			ColorSequenceKeypoint.new(1.00, rightLuminous),
		})
		wrapFold.BackgroundColor3 = cStart:Lerp(Color3.fromHex("#0B0B10"), 0.58)
		wrapStroke.Color = Color3.fromHex("#080A10")
		rivetGrad.Color = ColorSequence.new(flameCol:Lerp(Color3.new(1, 1, 1), 0.25), cStart:Lerp(Color3.fromHex("#1A120A"), 0.35))
		rightSlash.BackgroundColor3 = cMid:Lerp(Color3.new(1, 1, 1), 0.35)
	end
	applyBladeTheme(initialPalette, initialFlameCol or initEnd)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromOffset(30, 0)
	titleLbl.Size = UDim2.new(1, -44, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 17
	titleLbl.TextXAlignment = Enum.TextXAlignment.Center
	titleLbl.TextYAlignment = Enum.TextYAlignment.Center
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.Text = string.upper(cfg.Title)
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 71
	titleLbl.Parent = bladeBody
	AnimeTheme.ApplyTextConstraint(titleLbl, 10, 17)
	AnimeTheme.ApplyTextStroke(titleLbl, 2.2, Color3.new(0, 0, 0))

	local topBarSlot = Instance.new("Frame")
	topBarSlot.Name = "TopBarSlot"
	topBarSlot.Position = UDim2.new(0, 264, 0, 10)
	topBarSlot.Size = UDim2.new(1, -324, 0, 30)
	topBarSlot.BackgroundTransparency = 1
	topBarSlot.ZIndex = 68
	topBarSlot.Parent = headerBar

	-- Breakout Top-Right Animated Spirit-Flame [X] Close Button (VFXAssets fire flipbook + glowing orb, synced to modal theme)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.Position = UDim2.new(1, -6, 0, 6)
	closeBtn.Size = UDim2.fromOffset(54, 54)
	closeBtn.BackgroundTransparency = 1
	closeBtn.AutoButtonColor = false
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = ""
	closeBtn.ZIndex = 96
	closeBtn.Parent = headerBar

	local closeScale = Instance.new("UIScale")
	closeScale.Name = "ClosePopScale"
	closeScale.Scale = 1.0
	closeScale.Parent = closeBtn

	LivingUIMotion.CreateSpiritFlameButton(closeBtn, initialPalette, activeFlameTint, 95)

	local function flashCloseAndRibbon(hovered: boolean)
		local info = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if hovered then
			TweenService:Create(closeScale, info, { Scale = 1.08 }):Play()
		else
			TweenService:Create(closeScale, info, { Scale = 1.0 }):Play()
		end
	end

	closeBtn.MouseEnter:Connect(function()
		flashCloseAndRibbon(true)
	end)
	closeBtn.MouseButton1Down:Connect(function()
		flashCloseAndRibbon(true)
	end)
	closeBtn.MouseLeave:Connect(function()
		flashCloseAndRibbon(false)
	end)
	closeBtn.MouseButton1Click:Connect(function()
		flashCloseAndRibbon(false)
		cfg.OnClose()
	end)

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, 22, 0, 56)
	content.Size = UDim2.new(1, -44, 1, -78)
	content.BackgroundTransparency = 1
	content.ZIndex = 44
	content.Parent = root

	-- 1-frame instant global theme re-skin across perimeter stroke, ribbon, bloom & flame [X]
	local function setTheme(themeKeyOrSeq: string | ColorSequence, flameTint: Color3?, speed: number?)
		local nextSeq, resolvedSpeed, nextBloom, nextFlame = resolvePaletteAndMeta(
			themeKeyOrSeq,
			accentNeon,
			accentLight,
			accentDark
		)
		local finalSpeed = speed or resolvedSpeed
		activeFlameTint = flameTint or nextFlame
		LivingUIMotion.SetRotatingGradientPalette(outerStroke, nextSeq, finalSpeed)
		LivingUIMotion.SetRotatingGradientPalette(bladeStroke, nextSeq, finalSpeed)
		applyBladeTheme(nextSeq, activeFlameTint)
		outerBloom.BackgroundColor3 = nextBloom
		LivingUIMotion.SetFlameTheme(closeBtn, nextSeq, activeFlameTint)
	end

	return {
		Root = root,
		Content = content,
		TopBarSlot = topBarSlot,
		TitleLabel = titleLbl,
		CloseBtn = closeBtn,
		Scale = popScale,
		RibbonHeader = headerBar,
		OuterStroke = outerStroke,
		OuterBloom = outerBloom,
		RibbonBanner = nil,
		FlameCloseImage = closeBtn:FindFirstChild("FirePlumeOuter") :: ImageLabel?,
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
	container.BackgroundColor3 = AnimeTheme.Colors.InputBg
	container.BackgroundTransparency = 0.12
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent
	AnimeTheme.AddCorner(container, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(container, AnimeTheme.Colors.GlassEdge, 1.0, 0.85)

	local inset = Instance.new("Frame")
	inset.Name = "FillInset"
	inset.AnchorPoint = Vector2.new(0.5, 0.5)
	inset.Position = UDim2.fromScale(0.5, 0.5)
	inset.Size = UDim2.new(1, -4, 1, -4)
	inset.BackgroundTransparency = 1
	inset.ZIndex = z + 1
	inset.Parent = container

	local fill = Instance.new("Frame")
	fill.Name = "ProgressFill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = z + 2
	fill.Parent = inset
	AnimeTheme.AddCorner(fill, UDim.new(0.5, 0))

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(fillColor:Lerp(Color3.new(1, 1, 1), 0.25), fillColor)
	grad.Rotation = 0
	grad.Parent = fill

	return {
		Container = container,
		SetProgress = function(ratio: number)
			local clamped = math.clamp(ratio, 0, 1)
			TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(clamped, 1),
			}):Play()
		end,
		SetFillColor = function(newColor: Color3)
			grad.Color = ColorSequence.new(newColor:Lerp(Color3.new(1, 1, 1), 0.25), newColor)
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
		Position = UDim2.fromOffset(if isTall then 8 else 7, if isTall then 8 else 7),
		Size = UDim2.fromOffset(if isTall then 26 else 22, if isTall then 26 else 22),
		DropShadow = true,
		ZIndex = z + 2,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(if isTall then 38 else 33, if isTall then 7 else 5)
	titleLbl.Size = UDim2.new(1, if isTall then -46 else -40, 0, if isTall then 16 else 14)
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
	toggleBtn.Size = UDim2.fromOffset(66, 28)
	toggleBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	toggleBtn.BorderSizePixel = 0
	toggleBtn.ZIndex = z + 2
	toggleBtn.Parent = row
	AnimeTheme.AddCorner(toggleBtn, UDim.new(0.5, 0))

	local trackOnSeq = ColorSequence.new(Color3.fromHex("#49983B"), Color3.fromHex("#6FED57"))
	local trackOffSeq = ColorSequence.new(Color3.fromHex("#262830"), Color3.fromHex("#1A1C24"))
	local trackGrad = Instance.new("UIGradient")
	trackGrad.Rotation = 90
	trackGrad.Color = if state then trackOnSeq else trackOffSeq
	trackGrad.Parent = toggleBtn

	local trackStroke = AnimeTheme.AddGlassStroke(
		toggleBtn,
		if state then Color3.fromHex("#6FED57") else AnimeTheme.Colors.MutedBorder,
		1.5,
		if state then 0.15 else 0.45
	)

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

	local knob = Instance.new("Frame")
	knob.Name = "ToggleKnob"
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Position = if state then UDim2.new(1, -24, 0.5, 0) else UDim2.new(0, 4, 0.5, 0)
	knob.Size = UDim2.fromOffset(20, 20)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.ZIndex = z + 4
	knob.Parent = toggleBtn
	AnimeTheme.AddCorner(knob, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(knob, AnimeTheme.Colors.StrokeBlack, 1.4, 0.2)

	AnimeTheme.AttachInteractiveButton(toggleBtn, {
		ScaleTarget = toggleBtn,
		Stroke = trackStroke,
		HoverScale = 1.02,
		PressScale = 0.94,
		EnableGlowSweep = false,
	})

	local function applyVisual(newState: boolean)
		state = newState
		stateLbl.Text = if state then "ON     " else "     OFF"
		trackGrad.Color = if state then trackOnSeq else trackOffSeq
		local tCol = if state then Color3.fromHex("#6FED57") else AnimeTheme.Colors.MutedBorder
		local tTrans = if state then 0.15 else 0.45
		trackStroke.Color = tCol
		trackStroke.Transparency = tTrans
		local st = motionStates[toggleBtn]
		if st then
			st.BaseColor = tCol
			st.BaseTransparency = tTrans
		end
		TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = if state then UDim2.new(1, -24, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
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

