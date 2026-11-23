--!strict

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AnimeIcons = require(script.Parent.AnimeIcons)

local AnimeTheme = {}

export type AccentTheme = {
	Neon: Color3,
	Light: Color3,
	Dark: Color3,
	TintBg: Color3,
}

export type ActionPair = {
	Light: Color3,
	Dark: Color3,
}

export type RaritySpec = {
	Main: Color3,
	Dark: Color3,
	Bg: Color3,
}

AnimeTheme.Colors = {
	-- Layer 0: Deep Space Backgrounds (Never flat #000000)
	ShellBg       = Color3.fromHex("#0B0B0E"),
	ShellBgBottom = Color3.fromHex("#111116"),
	DeepSlate     = Color3.fromHex("#0F172A"),

	-- Layer 1: Elevated Dark Fantasy Slate Surfaces
	PanelBg       = Color3.fromHex("#1C1C24"),
	CardBg        = Color3.fromHex("#1F2937"),
	CardBgHover   = Color3.fromHex("#272733"),
	SlotBg        = Color3.fromHex("#161722"),
	InputBg       = Color3.fromHex("#141620"),
	Divider       = Color3.fromHex("#2E3346"),
	MutedBorder   = Color3.fromHex("#4B5563"),
	GlassEdge     = Color3.fromHex("#FFFFFF"),

	-- Typography & Strokes
	TextPrimary   = Color3.fromHex("#FFFFFF"),
	TextSecondary = Color3.fromHex("#CBD5E1"),
	TextMuted     = Color3.fromHex("#94A3B8"),
	TextGold      = Color3.fromHex("#FDE047"),
	TextCyan      = Color3.fromHex("#22D3EE"),
	TextGreen     = Color3.fromHex("#4ADE80"),
	TextRed       = Color3.fromHex("#F87171"),
	TextPink      = Color3.fromHex("#F472B6"),
	StrokeBlack   = Color3.fromHex("#08080C"),

	-- Layer 2: Per-Screen Dark Fantasy Neon Accents (2-Stop Glow Identity)
	Store = {
		Neon   = Color3.fromHex("#EC4899"),
		Light  = Color3.fromHex("#EC4899"),
		Dark   = Color3.fromHex("#8B5CF6"),
		TintBg = Color3.fromHex("#201124"),
	},
	Units = {
		Neon   = Color3.fromHex("#F59E0B"),
		Light  = Color3.fromHex("#FDE047"),
		Dark   = Color3.fromHex("#F59E0B"),
		TintBg = Color3.fromHex("#1F170B"),
	},
	Equipment = {
		Neon   = Color3.fromHex("#06B6D4"),
		Light  = Color3.fromHex("#22D3EE"),
		Dark   = Color3.fromHex("#3B82F6"),
		TintBg = Color3.fromHex("#0D1C26"),
	},
	Index = {
		Neon   = Color3.fromHex("#8B5CF6"),
		Light  = Color3.fromHex("#D946EF"),
		Dark   = Color3.fromHex("#8B5CF6"),
		TintBg = Color3.fromHex("#1B122A"),
	},
	Achievements = {
		Neon   = Color3.fromHex("#F97316"),
		Light  = Color3.fromHex("#FACC15"),
		Dark   = Color3.fromHex("#F97316"),
		TintBg = Color3.fromHex("#21140C"),
	},
	Settings = {
		Neon   = Color3.fromHex("#10B981"),
		Light  = Color3.fromHex("#34D399"),
		Dark   = Color3.fromHex("#047857"),
		TintBg = Color3.fromHex("#0C1E18"),
	},
	Station = {
		Neon   = Color3.fromHex("#3B82F6"),
		Light  = Color3.fromHex("#60A5FA"),
		Dark   = Color3.fromHex("#3B82F6"),
		TintBg = Color3.fromHex("#0F1A2C"),
	},
	Teleport = {
		Neon   = Color3.fromHex("#06B6D4"),
		Light  = Color3.fromHex("#3B82F6"),
		Dark   = Color3.fromHex("#06B6D4"),
		TintBg = Color3.fromHex("#0C1B26"),
	},
	Daily = {
		Neon   = Color3.fromHex("#F97316"),
		Light  = Color3.fromHex("#FACC15"),
		Dark   = Color3.fromHex("#F97316"),
		TintBg = Color3.fromHex("#21140C"),
	},
	Inventory = {
		Neon   = Color3.fromHex("#06B6D4"),
		Light  = Color3.fromHex("#22D3EE"),
		Dark   = Color3.fromHex("#3B82F6"),
		TintBg = Color3.fromHex("#0C1B26"),
	},
	Profile = {
		Neon   = Color3.fromHex("#3B82F6"),
		Light  = Color3.fromHex("#60A5FA"),
		Dark   = Color3.fromHex("#3B82F6"),
		TintBg = Color3.fromHex("#0E192D"),
	},
	Raid = {
		Neon   = Color3.fromHex("#EF4444"),
		Light  = Color3.fromHex("#F87171"),
		Dark   = Color3.fromHex("#B91C1C"),
		TintBg = Color3.fromHex("#240E12"),
	},

	-- Semantic & Action Button Gradients
	ActionGreen  = { Light = Color3.fromHex("#22C55E"), Dark = Color3.fromHex("#15803D") },
	ActionOrange = { Light = Color3.fromHex("#FACC15"), Dark = Color3.fromHex("#F97316") },
	ActionGold   = { Light = Color3.fromHex("#FDE047"), Dark = Color3.fromHex("#F59E0B") },
	ActionPurple = { Light = Color3.fromHex("#D946EF"), Dark = Color3.fromHex("#8B5CF6") },
	ActionRed    = { Light = Color3.fromHex("#EF4444"), Dark = Color3.fromHex("#B91C1C") },
	ActionCyan   = { Light = Color3.fromHex("#06B6D4"), Dark = Color3.fromHex("#3B82F6") },
	ActionSlate  = { Light = Color3.fromHex("#4B5563"), Dark = Color3.fromHex("#374151") },

	-- Rarity Spectrum
	Rarity = {
		Common    = { Main = Color3.fromHex("#9CA3AF"), Dark = Color3.fromHex("#4B5563"), Bg = Color3.fromHex("#1B1D26") },
		Uncommon  = { Main = Color3.fromHex("#22C55E"), Dark = Color3.fromHex("#15803D"), Bg = Color3.fromHex("#112119") },
		Rare      = { Main = Color3.fromHex("#3B82F6"), Dark = Color3.fromHex("#1D4ED8"), Bg = Color3.fromHex("#111B2E") },
		Epic      = { Main = Color3.fromHex("#8B5CF6"), Dark = Color3.fromHex("#6D28D9"), Bg = Color3.fromHex("#1B142E") },
		Legendary = { Main = Color3.fromHex("#F59E0B"), Dark = Color3.fromHex("#D97706"), Bg = Color3.fromHex("#24190C") },
		Mythical  = { Main = Color3.fromHex("#EF4444"), Dark = Color3.fromHex("#B91C1C"), Bg = Color3.fromHex("#261014") },
		Secret    = { Main = Color3.fromHex("#EC4899"), Dark = Color3.fromHex("#9D174D"), Bg = Color3.fromHex("#241021") },
		Craft     = { Main = Color3.fromHex("#06B6D4"), Dark = Color3.fromHex("#0E7490"), Bg = Color3.fromHex("#0F1E26") },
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

function AnimeTheme.AddNeonStroke(target: Instance, c0: Color3, c1: Color3, thickness: number?): (UIStroke, UIGradient)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "NeonStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = thickness or 2.4
	stroke.Transparency = 0.05
	stroke.Parent = target

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(c0, c1)
	grad.Rotation = 35
	grad.Parent = stroke
	return stroke, grad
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

function AnimeTheme.AttachGlowSweep(target: GuiObject, cornerRadius: UDim?, zIndex: number?): () -> ()
	local existing = target:FindFirstChild("GlowSweepClip")
	if existing and existing:IsA("Frame") then
		local bar = existing:FindFirstChild("SweepGradient", true)
		if bar and bar:IsA("UIGradient") then
			local grad = bar
			return function()
				grad.Offset = Vector2.new(-1.1, 0)
				TweenService:Create(grad, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Offset = Vector2.new(1.1, 0),
				}):Play()
			end
		end
	end

	local clip = Instance.new("Frame")
	clip.Name = "GlowSweepClip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = zIndex or (target.ZIndex + 6)
	clip.Parent = target
	AnimeTheme.AddCorner(clip, cornerRadius or UDim.new(0.12, 0))

	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.Size = UDim2.fromScale(1, 1)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0
	sheen.BorderSizePixel = 0
	sheen.ZIndex = clip.ZIndex
	sheen.Parent = clip

	local grad = Instance.new("UIGradient")
	grad.Name = "SweepGradient"
	grad.Rotation = 25
	grad.Offset = Vector2.new(-1.1, 0)
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.35, 1.0),
		NumberSequenceKeypoint.new(0.50, 0.74),
		NumberSequenceKeypoint.new(0.65, 1.0),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	grad.Parent = sheen

	local activeTween: Tween? = nil
	return function()
		if not sheen.Parent then
			return
		end
		if activeTween then
			activeTween:Cancel()
		end
		grad.Offset = Vector2.new(-1.1, 0)
		local tw = TweenService:Create(grad, TweenInfo.new(0.40, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Offset = Vector2.new(1.1, 0),
		})
		activeTween = tw
		tw:Play()
	end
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
		return
	end

	local scaleTarget = if opts and opts.ScaleTarget then opts.ScaleTarget else btn
	local sc = getOrCreateSingleScale(scaleTarget)

	local stroke: UIStroke? = if opts and opts.Stroke then opts.Stroke else nil
	local baseThick = if stroke then stroke.Thickness else 1.2
	local baseCol = if stroke then stroke.Color else AnimeTheme.Colors.GlassEdge
	local iconObj: GuiObject? = if opts and opts.IconObj then opts.IconObj else nil
	local baseIconPos: UDim2? = if iconObj then iconObj.Position else nil

	local enableSweep = if opts and opts.EnableGlowSweep ~= nil then opts.EnableGlowSweep else true
	local triggerSweep: (() -> ())? = nil
	if enableSweep then
		triggerSweep = AnimeTheme.AttachGlowSweep(scaleTarget, opts and opts.SweepCorner)
	end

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
			tweenMotionScale(st, safeHover, 0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		if st.Stroke and st.Stroke.Parent then
			st.BaseThickness = st.BaseThickness
			local bright = st.Stroke.Color:Lerp(Color3.new(1, 1, 1), 0.35)
			TweenService:Create(st.Stroke, TweenInfo.new(0.16), {
				Thickness = st.BaseThickness + 1.0,
				Color = bright,
			}):Play()
		end
		if st.IconObj and st.IconObj.Parent and st.BaseIconPos then
			local bp = st.BaseIconPos
			TweenService:Create(st.IconObj, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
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
			TweenService:Create(st.Stroke, TweenInfo.new(0.16), {
				Thickness = st.BaseThickness,
				Color = st.BaseColor,
			}):Play()
		end
		if st.IconObj and st.IconObj.Parent and st.BaseIconPos then
			TweenService:Create(st.IconObj, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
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
			tweenMotionScale(st, 1.0, 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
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
			tweenMotionScale(st, overshoot, 0.07, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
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

function AnimeTheme.AttachCardHover(card: GuiObject, stroke: UIStroke?, iconObj: GuiObject?, hoverScale: number?)
	AnimeTheme.AttachInteractiveButton(card, {
		Stroke = stroke,
		IconObj = iconObj,
		HoverScale = hoverScale or 1.025,
		PressScale = 0.96,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0.08, 0),
		PlaySFXOnClick = false,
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
-- HOTKEY BADGE HELPER
-- ============================================================================
local function createHotkeyBadge(parent: Instance, hotkey: string, zIndex: number): Frame
	local badge = Instance.new("Frame")
	badge.Name = "HotkeyBadge"
	badge.Position = UDim2.fromOffset(-5, -5)
	badge.Size = UDim2.fromOffset(20, 20)
	badge.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	badge.BackgroundTransparency = 0.08
	badge.BorderSizePixel = 0
	badge.ZIndex = zIndex
	badge.Parent = parent
	AnimeTheme.AddCorner(badge, UDim.new(0.28, 0))
	AnimeTheme.AddGlassStroke(badge, AnimeTheme.Colors.GlassEdge, 1.0, 0.65)

	local hkLbl = Instance.new("TextLabel")
	hkLbl.Size = UDim2.fromScale(1, 1)
	hkLbl.BackgroundTransparency = 1
	hkLbl.Font = Enum.Font.GothamBlack
	hkLbl.TextSize = 10
	hkLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	hkLbl.Text = hotkey
	hkLbl.ZIndex = zIndex + 1
	hkLbl.Parent = badge
	AnimeTheme.ApplyTextConstraint(hkLbl, 7, 10)
	AnimeTheme.ApplyTextStroke(hkLbl, 1.5)

	return badge
end

-- ============================================================================
-- 1. LAYER-1 CARDS & RARITY SLOT CARDS (SLEEK DARK FANTASY FRAMES)
-- ============================================================================
function AnimeTheme.CreateInnerCard(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	tintColor: Color3?,
	zIndex: number?,
	anchorPoint: Vector2?
): Frame
	local z = zIndex or 46
	local container = Instance.new("Frame")
	container.Name = "AIInnerCard"
	container.Size = size
	container.Position = pos
	container.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	container.BackgroundColor3 = AnimeTheme.Colors.CardBgHover
	container.BackgroundTransparency = 0.12
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent

	local isSmallPill = (size.Y.Scale == 0 and size.Y.Offset > 0 and size.Y.Offset <= 56)
	local cornerScale = if isSmallPill then 0.12 else 0.03
	AnimeTheme.AddCorner(container, UDim.new(cornerScale, 0))
	AnimeTheme.AddGradient(container, Color3.new(1, 1, 1), Color3.fromHex("#C8CCD8"), 90)
	container.BackgroundColor3 = AnimeTheme.Colors.PanelBg

	local isNeutral = (tintColor == nil)
		or (tintColor == AnimeTheme.Colors.Divider)
		or (tintColor == AnimeTheme.Colors.MutedBorder)
	local stroke = AnimeTheme.AddGlassStroke(
		container,
		if isNeutral then AnimeTheme.Colors.GlassEdge else tintColor,
		if isNeutral then 1.0 else 1.5,
		if isNeutral then 0.85 else 0.18
	)

	-- Compatibility proxy named ChromeFrame so any caller reading/updating ImageColor3 stays synced cleanly
	local proxy = Instance.new("ImageLabel")
	proxy.Name = "ChromeFrame"
	proxy.Size = UDim2.fromScale(0, 0)
	proxy.BackgroundTransparency = 1
	proxy.Image = ""
	proxy.ImageColor3 = tintColor or AnimeTheme.Colors.MutedBorder
	proxy.Visible = false
	proxy.ZIndex = z
	proxy.Parent = container
	proxy:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		local c = proxy.ImageColor3
		local neutralNow = (c == AnimeTheme.Colors.Divider) or (c == AnimeTheme.Colors.MutedBorder)
		stroke.Color = if neutralNow then AnimeTheme.Colors.GlassEdge else c
		stroke.Thickness = if neutralNow then 1.0 else 1.6
		stroke.Transparency = if neutralNow then 0.85 else 0.15
	end)

	return container
end

export type SlotCardHandle = {
	Root: Frame,
	Inner: Frame,
	FrameImage: ImageLabel,
	SetRarityColor: (color: Color3, bgTint: Color3?) -> (),
}

function AnimeTheme.CreateSlotCard(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	rarityColor: Color3,
	zIndex: number?,
	bgTint: Color3?
): SlotCardHandle
	local z = zIndex or 48
	local root = Instance.new("Frame")
	root.Name = "AISlotCard"
	root.Size = size
	root.Position = pos
	root.BackgroundColor3 = bgTint or AnimeTheme.Colors.SlotBg
	root.BackgroundTransparency = 0.10
	root.BorderSizePixel = 0
	root.ZIndex = z
	root.Parent = parent
	AnimeTheme.AddCorner(root, UDim.new(0.09, 0))
	AnimeTheme.AddGradient(root, Color3.new(1, 1, 1), Color3.fromHex("#AEAFB8"), 90)

	local stroke = AnimeTheme.AddGlassStroke(root, rarityColor, 1.8, 0.12)

	local proxy = Instance.new("ImageLabel")
	proxy.Name = "SlotBorderAI"
	proxy.Size = UDim2.fromScale(0, 0)
	proxy.BackgroundTransparency = 1
	proxy.Image = ""
	proxy.ImageColor3 = rarityColor
	proxy.Visible = false
	proxy.ZIndex = z
	proxy.Parent = root

	local inner = Instance.new("Frame")
	inner.Name = "SlotInner"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -10, 1, -10)
	inner.BackgroundTransparency = 1
	inner.ClipsDescendants = true
	inner.ZIndex = z + 2
	inner.Parent = root

	local function applyRarity(color: Color3, newBg: Color3?)
		stroke.Color = color
		proxy.ImageColor3 = color
		if newBg then
			root.BackgroundColor3 = newBg
		end
	end

	proxy:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		stroke.Color = proxy.ImageColor3
	end)

	return {
		Root = root,
		Inner = inner,
		FrameImage = proxy,
		SetRarityColor = applyRarity,
	}
end

-- ============================================================================
-- 2. HUD STORE BANNER & SQUARE NEON HUD BUTTONS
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
	TintBg: Color3?,
	SliceScale: number?,
	TextSize: number?,
	Hotkey: string?,
	OnClick: () -> (),
}

function AnimeTheme.CreateHudStoreBanner(cfg: HudStoreBannerConfig): TextButton
	local sz = cfg.Size or UDim2.fromOffset(136, 42)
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
	body.BackgroundColor3 = cfg.TintBg or AnimeTheme.Colors.Store.TintBg
	body.BackgroundTransparency = 0.14
	body.BorderSizePixel = 0
	body.ZIndex = 15
	body.Parent = btn
	AnimeTheme.AddCorner(body, UDim.new(0.14, 0))
	AnimeTheme.AddGradient(body, Color3.new(1, 1, 1), Color3.fromHex("#B6B2C6"), 90)
	local stroke = AnimeTheme.AddGlassStroke(body, cfg.FrameTint or AnimeTheme.Colors.Store.Neon, 2.0, 0.1)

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
	lbl.Size = UDim2.new(1, -50, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = cfg.TextSize or 17
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	lbl.Text = cfg.LabelText or "Store"
	lbl.ZIndex = 19
	lbl.Parent = body
	AnimeTheme.ApplyTextConstraint(lbl, 11, cfg.TextSize or 17)
	AnimeTheme.ApplyTextStroke(lbl, 2.0)

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		createHotkeyBadge(btn, cfg.Hotkey, 22)
	end

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconImg,
		HoverScale = 1.03,
		PressScale = 0.93,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0.14, 0),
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
	body.BackgroundColor3 = cfg.TintBg or AnimeTheme.Colors.ShellBgBottom
	body.BackgroundTransparency = 0.16
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.ZIndex = baseZ + 1
	body.Parent = btn
	AnimeTheme.AddCorner(body, UDim.new(0.14, 0))
	AnimeTheme.AddGradient(body, Color3.new(1, 1, 1), Color3.fromHex("#9FA6B8"), 90)
	local stroke = AnimeTheme.AddGlassStroke(body, cfg.NeonColor, 2.0, 0.1)

	-- Subtle internal pattern overlay inside clipped obsidian plate
	AnimeIcons.CreateImage(body, "Chrome_HudPattern", {
		Name = "PatternTile",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Tint = cfg.NeonColor,
		TileSize = UDim2.fromOffset(48, 48),
		ImageTransparency = 0.90,
		ZIndex = baseZ + 2,
		ShowPlaceholderTag = false,
	})

	local proxy = Instance.new("ImageLabel")
	proxy.Name = "SquareFrameAI"
	proxy.Size = UDim2.fromScale(0, 0)
	proxy.BackgroundTransparency = 1
	proxy.Image = ""
	proxy.ImageColor3 = cfg.NeonColor
	proxy.Visible = false
	proxy.ZIndex = baseZ + 1
	proxy.Parent = body

	local iconSize = math.floor(px * 0.60)
	local iconImg = AnimeIcons.CreateImage(body, cfg.ArtKey, {
		Name = "CenterIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.44, 0),
		Size = UDim2.fromOffset(iconSize, iconSize),
		DropShadow = true,
		ZIndex = baseZ + 5,
	})

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, 5)
	lbl.Size = UDim2.fromOffset(px + 14, 17)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 13
	lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	lbl.Text = cfg.LabelText
	lbl.ZIndex = baseZ + 7
	lbl.Parent = btn
	AnimeTheme.ApplyTextConstraint(lbl, 9, 13)
	AnimeTheme.ApplyTextStroke(lbl, 2.0)

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		createHotkeyBadge(btn, cfg.Hotkey, baseZ + 8)
	end

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconImg,
		HoverScale = 1.03,
		PressScale = 0.93,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0.14, 0),
	})

	btn.MouseButton1Click:Connect(cfg.OnClick)

	proxy:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		stroke.Color = proxy.ImageColor3
	end)

	return {
		Button = btn,
		FrameImage = proxy,
		IconImage = iconImg,
		Label = lbl,
		SetTint = function(color: Color3)
			stroke.Color = color
			proxy.ImageColor3 = color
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
	AnimeTheme.AddCorner(btn, UDim.new(0.14, 0))
	local grad = AnimeTheme.AddGradient(btn, Color3.new(1, 1, 1), Color3.fromHex("#BEBFC9"), 90)
	local stroke = AnimeTheme.AddGlassStroke(btn, AnimeTheme.Colors.GlassEdge, 1.1, 0.85)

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
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = 12
	lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	lbl.Text = text
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = baseZ + 2
	lbl.Parent = btn
	AnimeTheme.ApplyTextConstraint(lbl, 8, 13)
	AnimeTheme.ApplyTextStroke(lbl, 1.6)

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		HoverScale = 1.02,
		PressScale = 0.94,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0.14, 0),
	})

	btn.MouseButton1Click:Connect(onClick)

	local function setActive(isActive: boolean)
		if isActive then
			btn.BackgroundColor3 = activeColor:Lerp(AnimeTheme.Colors.ShellBg, 0.58)
			btn.BackgroundTransparency = 0.06
			grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#C8C8D4"))
			stroke.Color = activeColor
			stroke.Thickness = 2.0
			stroke.Transparency = 0.05
			lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
			proxy.ImageColor3 = activeColor
			local st = motionStates[btn]
			if st then
				st.BaseColor = activeColor
				st.BaseThickness = 2.0
			end
		else
			btn.BackgroundColor3 = AnimeTheme.Colors.PanelBg
			btn.BackgroundTransparency = 0.16
			grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#BEBFC9"))
			stroke.Color = AnimeTheme.Colors.GlassEdge
			stroke.Thickness = 1.1
			stroke.Transparency = 0.85
			lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
			proxy.ImageColor3 = Color3.fromHex("#1E293B")
			local st = motionStates[btn]
			if st then
				st.BaseColor = AnimeTheme.Colors.GlassEdge
				st.BaseThickness = 1.1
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

function AnimeTheme.CreateJuicyButtonHandle(cfg: JuicyBtnConfig): JuicyBtnHandle
	local baseZ = cfg.ZIndex or 50
	local activeLight = cfg.LightColor
	local activeDark = cfg.DarkColor

	local btn = Instance.new("TextButton")
	btn.Name = cfg.Name or "JuicyBtn"
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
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

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.BackgroundTransparency = 0.04
	face.BorderSizePixel = 0
	face.ZIndex = baseZ + 1
	face.Parent = btn
	AnimeTheme.AddCorner(face, UDim.new(cfg.CornerRadius or 0.14, 0))

	local grad = Instance.new("UIGradient")
	grad.Name = "ArtGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(activeLight, activeDark)
	grad.Parent = face

	local stroke = AnimeTheme.AddGlassStroke(
		face,
		cfg.StrokeColor or activeLight:Lerp(Color3.new(1, 1, 1), 0.35),
		1.6,
		0.25
	)

	-- Compatibility proxy for any legacy FaceGradientRef / BtnPlateAI lookup
	local proxy = Instance.new("ImageLabel")
	proxy.Name = "BtnPlateAI"
	proxy.Size = UDim2.fromScale(0, 0)
	proxy.BackgroundTransparency = 1
	proxy.Image = ""
	proxy.Visible = false
	proxy.ZIndex = baseZ + 1
	proxy.Parent = face

	local textLeft = 6
	local textWidthSub = -12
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
		textLeft = 30
		textWidthSub = -38
	end

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, textWidthSub, 1, -4)
	lbl.Position = UDim2.fromOffset(textLeft, 2)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = cfg.TextSize or 15
	lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	lbl.Text = cfg.Text
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = baseZ + 4
	lbl.Parent = face
	AnimeTheme.ApplyTextConstraint(lbl, 9, cfg.TextSize or 16)
	AnimeTheme.ApplyTextStroke(lbl, 1.9)

	local marker = Instance.new("ObjectValue")
	marker.Name = "FaceGradientRef"
	marker.Value = grad
	marker.Parent = face

	AnimeTheme.AttachInteractiveButton(btn, {
		ScaleTarget = btn,
		Stroke = stroke,
		IconObj = iconObj,
		HoverScale = 1.02,
		PressScale = 0.94,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(cfg.CornerRadius or 0.14, 0),
		SparkOnClick = cfg.SparkOnClick == true,
		SparkColor = activeLight,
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
			lbl.Text = text
		end,
		SetColors = function(lightColor: Color3, darkColor: Color3)
			activeLight = lightColor
			activeDark = darkColor
			grad.Color = ColorSequence.new(lightColor, darkColor)
			if btn.Active then
				local sc = lightColor:Lerp(Color3.new(1, 1, 1), 0.35)
				stroke.Color = sc
				local st = motionStates[btn]
				if st then
					st.BaseColor = sc
					st.SparkColor = lightColor
				end
			end
		end,
		SetEnabled = function(enabled: boolean)
			btn.Active = enabled
			if enabled then
				grad.Color = ColorSequence.new(activeLight, activeDark)
				lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
				face.BackgroundTransparency = 0.04
				local sc = cfg.StrokeColor or activeLight:Lerp(Color3.new(1, 1, 1), 0.35)
				stroke.Color = sc
				stroke.Transparency = 0.25
				local st = motionStates[btn]
				if st then
					st.BaseColor = sc
				end
			else
				grad.Color = ColorSequence.new(AnimeTheme.Colors.ActionSlate.Light, AnimeTheme.Colors.ActionSlate.Dark)
				lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
				face.BackgroundTransparency = 0.18
				stroke.Color = AnimeTheme.Colors.MutedBorder
				stroke.Transparency = 0.55
				local st = motionStates[btn]
				if st then
					st.BaseColor = AnimeTheme.Colors.MutedBorder
				end
			end
		end,
	}
end

-- ============================================================================
-- 4. DARK FANTASY MODAL WINDOW SHELL (PROTRUDING BANNER + FLOATING RED [X])
-- ============================================================================
export type ModalConfig = {
	Parent: Instance,
	Name: string,
	Title: string,
	AccentNeon: Color3,
	AccentLight: Color3,
	AccentDark: Color3,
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
}

function AnimeTheme.CreateModalWindow(cfg: ModalConfig): ModalWindowHandle
	local root = Instance.new("Frame")
	root.Name = cfg.Name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.52)
	root.Size = cfg.Size or UDim2.fromOffset(820, 485)
	root.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	root.BackgroundTransparency = 0.14
	root.BorderSizePixel = 0
	root.Visible = false
	root.Active = true
	root.ClipsDescendants = false
	root.ZIndex = 40
	root.Parent = cfg.Parent

	AnimeTheme.AddCorner(root, UDim.new(0.03, 0))
	AnimeTheme.AddGradient(root, AnimeTheme.Colors.DeepSlate, AnimeTheme.Colors.ShellBg, 90)
	AnimeTheme.AddNeonStroke(root, cfg.AccentLight, cfg.AccentDark, 2.6)

	local popScale = Instance.new("UIScale")
	popScale.Name = "ModalPopScale"
	popScale.Scale = 0.90
	popScale.Parent = root

	-- Subtle clipped texture inside Layer 0 modal shell
	local backdrop = Instance.new("Frame")
	backdrop.Name = "ObsidianInterior"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.ClipsDescendants = true
	backdrop.ZIndex = 41
	backdrop.Parent = root
	AnimeTheme.AddCorner(backdrop, UDim.new(0.03, 0))

	AnimeIcons.CreateImage(backdrop, "Chrome_HudPattern", {
		Name = "PatternTile",
		Size = UDim2.fromScale(1, 1),
		Tint = cfg.AccentNeon,
		TileSize = UDim2.fromOffset(72, 72),
		ImageTransparency = 0.92,
		ZIndex = 41,
		ShowPlaceholderTag = false,
	})

	-- Protruding Top-Left Dark Fantasy Header Banner
	local ribbon = Instance.new("Frame")
	ribbon.Name = "RibbonHeader"
	ribbon.Position = UDim2.new(0, 16, 0, -18)
	ribbon.Size = UDim2.fromOffset(252, 40)
	ribbon.BackgroundColor3 = cfg.AccentDark:Lerp(AnimeTheme.Colors.ShellBg, 0.42)
	ribbon.BackgroundTransparency = 0.04
	ribbon.BorderSizePixel = 0
	ribbon.ZIndex = 68
	ribbon.Parent = root
	AnimeTheme.AddCorner(ribbon, UDim.new(0.14, 0))
	AnimeTheme.AddGradient(ribbon, cfg.AccentLight:Lerp(AnimeTheme.Colors.ShellBgBottom, 0.55), AnimeTheme.Colors.ShellBg, 25)
	AnimeTheme.AddNeonStroke(ribbon, cfg.AccentLight, cfg.AccentDark, 2.0)

	local strip = Instance.new("Frame")
	strip.Name = "AccentStrip"
	strip.AnchorPoint = Vector2.new(0, 0.5)
	strip.Position = UDim2.new(0, 8, 0.5, 0)
	strip.Size = UDim2.fromOffset(5, 24)
	strip.BackgroundColor3 = cfg.AccentLight
	strip.BorderSizePixel = 0
	strip.ZIndex = 69
	strip.Parent = ribbon
	AnimeTheme.AddCorner(strip, UDim.new(0.5, 0))
	AnimeTheme.AddGradient(strip, cfg.AccentLight, cfg.AccentNeon, 90)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromOffset(20, 2)
	titleLbl.Size = UDim2.new(1, -30, 1, -4)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 20
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = cfg.Title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 70
	titleLbl.Parent = ribbon
	AnimeTheme.ApplyTextConstraint(titleLbl, 13, 20)
	AnimeTheme.ApplyTextStroke(titleLbl, 2.0)

	-- TopBarSlot cleanly clears both Banner (right edge 268) and floating CloseBtn
	local topBarSlot = Instance.new("Frame")
	topBarSlot.Name = "TopBarSlot"
	topBarSlot.Position = UDim2.new(0, 278, 0, 10)
	topBarSlot.Size = UDim2.new(1, -326, 0, 32)
	topBarSlot.BackgroundTransparency = 1
	topBarSlot.ZIndex = 55
	topBarSlot.Parent = root

	-- Floating Crimson [X] Close Button protruding ~10px outside top-right corner
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.Position = UDim2.new(1, 2, 0, -2)
	closeBtn.Size = UDim2.fromOffset(42, 42)
	closeBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	closeBtn.BackgroundTransparency = 0.02
	closeBtn.AutoButtonColor = false
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = ""
	closeBtn.ZIndex = 96
	closeBtn.Parent = root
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
	closeBtn.MouseButton1Click:Connect(cfg.OnClose)

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, 18, 0, 50)
	content.Size = UDim2.new(1, -36, 1, -66)
	content.BackgroundTransparency = 1
	content.ZIndex = 44
	content.Parent = root

	return {
		Root = root,
		Content = content,
		TopBarSlot = topBarSlot,
		TitleLabel = titleLbl,
		CloseBtn = closeBtn,
		Scale = popScale,
		RibbonHeader = ribbon,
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
	titleLbl.Font = Enum.Font.GothamBlack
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
	rankLbl.Font = Enum.Font.FredokaOne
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
	valLbl.Font = Enum.Font.FredokaOne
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

	local row = AnimeTheme.CreateInnerCard(parent, UDim2.fromOffset(360, 56), UDim2.fromOffset(0, 0), AnimeTheme.Colors.Divider, z)
	row.Name = "ToggleRow_" .. title
	if layoutOrder then
		row.LayoutOrder = layoutOrder
	end

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(14, 9)
	titleLbl.Size = UDim2.new(1, -96, 0, 18)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = z + 2
	titleLbl.Parent = row
	AnimeTheme.ApplyTextConstraint(titleLbl, 9, 13)
	AnimeTheme.ApplyTextStroke(titleLbl, 1.5)

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(14, 29)
	subLbl.Size = UDim2.new(1, -96, 0, 15)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamBold
	subLbl.TextSize = 11
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	subLbl.Text = subtitle
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.ZIndex = z + 2
	subLbl.Parent = row
	AnimeTheme.ApplyTextConstraint(subLbl, 8, 11)

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "ToggleSwitchBtn"
	toggleBtn.Text = ""
	toggleBtn.AutoButtonColor = false
	toggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	toggleBtn.Position = UDim2.new(1, -12, 0.5, 0)
	toggleBtn.Size = UDim2.fromOffset(64, 28)
	toggleBtn.BackgroundColor3 = if state then AnimeTheme.Colors.Settings.Neon else AnimeTheme.Colors.ActionSlate.Dark
	toggleBtn.BorderSizePixel = 0
	toggleBtn.ZIndex = z + 2
	toggleBtn.Parent = row
	AnimeTheme.AddCorner(toggleBtn, UDim.new(0.5, 0))
	local trackStroke = AnimeTheme.AddGlassStroke(
		toggleBtn,
		if state then AnimeTheme.Colors.Settings.Light else AnimeTheme.Colors.GlassEdge,
		1.4,
		if state then 0.2 else 0.75
	)

	local stateLbl = Instance.new("TextLabel")
	stateLbl.Size = UDim2.fromScale(1, 1)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = Enum.Font.GothamBlack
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
		TweenService:Create(toggleBtn, TweenInfo.new(0.18), {
			BackgroundColor3 = if state then AnimeTheme.Colors.Settings.Neon else AnimeTheme.Colors.ActionSlate.Dark,
		}):Play()
		local tCol = if state then AnimeTheme.Colors.Settings.Light else AnimeTheme.Colors.GlassEdge
		local tTrans = if state then 0.2 else 0.75
		trackStroke.Color = tCol
		trackStroke.Transparency = tTrans
		local st = motionStates[toggleBtn]
		if st then
			st.BaseColor = tCol
		end
		TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
			Position = if state then UDim2.new(1, -24, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
		}):Play()
	end

	toggleBtn.MouseButton1Click:Connect(function()
		applyVisual(not state)
		onToggle(state)
	end)

	return {
		Row = row,
		SetState = applyVisual,
	}
end

return AnimeTheme
