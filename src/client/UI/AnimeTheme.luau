--!strict

local TweenService = game:GetService("TweenService")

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
	-- Obsidian Dark-Neon Core Surfaces
	ShellBg       = Color3.fromHex("#07090F"),
	ShellBgBottom = Color3.fromHex("#0B0E18"),
	PanelBg       = Color3.fromHex("#0D111C"),
	CardBg        = Color3.fromHex("#121726"),
	CardBgHover   = Color3.fromHex("#182036"),
	SlotBg        = Color3.fromHex("#0A0D16"),
	InputBg       = Color3.fromHex("#090C14"),
	Divider       = Color3.fromHex("#222C45"),
	MutedBorder   = Color3.fromHex("#334155"),

	-- Typography & Strokes
	TextPrimary   = Color3.fromHex("#FFFFFF"),
	TextSecondary = Color3.fromHex("#94A3B8"),
	TextMuted     = Color3.fromHex("#64748B"),
	TextGold      = Color3.fromHex("#FBBF24"),
	TextCyan      = Color3.fromHex("#38BDF8"),
	TextGreen     = Color3.fromHex("#4ADE80"),
	TextRed       = Color3.fromHex("#F87171"),
	TextPink      = Color3.fromHex("#F472B6"),
	StrokeBlack   = Color3.fromHex("#05070C"),

	-- Theme Accents
	Store = {
		Neon   = Color3.fromHex("#EC4899"),
		Light  = Color3.fromHex("#F472B6"),
		Dark   = Color3.fromHex("#9D174D"),
		TintBg = Color3.fromHex("#1F0B16"),
	},
	Units = {
		Neon   = Color3.fromHex("#FBBF24"),
		Light  = Color3.fromHex("#FDE047"),
		Dark   = Color3.fromHex("#B45309"),
		TintBg = Color3.fromHex("#1C1507"),
	},
	Equipment = {
		Neon   = Color3.fromHex("#38BDF8"),
		Light  = Color3.fromHex("#7DD3FC"),
		Dark   = Color3.fromHex("#0369A1"),
		TintBg = Color3.fromHex("#081722"),
	},
	Index = {
		Neon   = Color3.fromHex("#A855F7"),
		Light  = Color3.fromHex("#D8B4FE"),
		Dark   = Color3.fromHex("#6B21A8"),
		TintBg = Color3.fromHex("#160B24"),
	},
	Achievements = {
		Neon   = Color3.fromHex("#F97316"),
		Light  = Color3.fromHex("#FDBA74"),
		Dark   = Color3.fromHex("#C2410C"),
		TintBg = Color3.fromHex("#1E1007"),
	},
	Settings = {
		Neon   = Color3.fromHex("#4ADE80"),
		Light  = Color3.fromHex("#86EFAC"),
		Dark   = Color3.fromHex("#15803D"),
		TintBg = Color3.fromHex("#081D11"),
	},
	Station = {
		Neon   = Color3.fromHex("#38BDF8"),
		Light  = Color3.fromHex("#7DD3FC"),
		Dark   = Color3.fromHex("#0369A1"),
		TintBg = Color3.fromHex("#081722"),
	},
	Teleport = {
		Neon   = Color3.fromHex("#2DD4BF"),
		Light  = Color3.fromHex("#5EEAD4"),
		Dark   = Color3.fromHex("#0F766E"),
		TintBg = Color3.fromHex("#071C1B"),
	},
	Daily = {
		Neon   = Color3.fromHex("#FBBF24"),
		Light  = Color3.fromHex("#FDE047"),
		Dark   = Color3.fromHex("#B45309"),
		TintBg = Color3.fromHex("#1C1507"),
	},

	-- Action Buttons
	ActionGreen  = { Light = Color3.fromHex("#4ADE80"), Dark = Color3.fromHex("#15803D") },
	ActionOrange = { Light = Color3.fromHex("#FB923C"), Dark = Color3.fromHex("#C2410C") },
	ActionGold   = { Light = Color3.fromHex("#FDE047"), Dark = Color3.fromHex("#CA8A04") },
	ActionPurple = { Light = Color3.fromHex("#C084FC"), Dark = Color3.fromHex("#7E22CE") },
	ActionRed    = { Light = Color3.fromHex("#F87171"), Dark = Color3.fromHex("#B91C1C") },
	ActionCyan   = { Light = Color3.fromHex("#38BDF8"), Dark = Color3.fromHex("#0284C7") },
	ActionSlate  = { Light = Color3.fromHex("#475569"), Dark = Color3.fromHex("#1E293B") },

	-- Rarity Spectrum
	Rarity = {
		Common    = { Main = Color3.fromHex("#9CA3AF"), Dark = Color3.fromHex("#374151"), Bg = Color3.fromHex("#14171F") },
		Uncommon  = { Main = Color3.fromHex("#4ADE80"), Dark = Color3.fromHex("#166534"), Bg = Color3.fromHex("#0B1B12") },
		Rare      = { Main = Color3.fromHex("#38BDF8"), Dark = Color3.fromHex("#075985"), Bg = Color3.fromHex("#091622") },
		Epic      = { Main = Color3.fromHex("#C084FC"), Dark = Color3.fromHex("#581C87"), Bg = Color3.fromHex("#160D24") },
		Legendary = { Main = Color3.fromHex("#FBBF24"), Dark = Color3.fromHex("#92400E"), Bg = Color3.fromHex("#1F1608") },
		Mythical  = { Main = Color3.fromHex("#F87171"), Dark = Color3.fromHex("#991B1B"), Bg = Color3.fromHex("#220B0D") },
		Secret    = { Main = Color3.fromHex("#F472B6"), Dark = Color3.fromHex("#831843"), Bg = Color3.fromHex("#210A18") },
		Craft     = { Main = Color3.fromHex("#2DD4BF"), Dark = Color3.fromHex("#115E59"), Bg = Color3.fromHex("#081D1B") },
	} :: { [string]: RaritySpec },

	-- Potential Ranks (D -> S)
	Potential = {
		D = Color3.fromHex("#94A3B8"),
		C = Color3.fromHex("#4ADE80"),
		B = Color3.fromHex("#38BDF8"),
		A = Color3.fromHex("#C084FC"),
		S = Color3.fromHex("#FACC15"),
	} :: { [string]: Color3 },

	-- Boxed Stat Accents
	StatHP  = Color3.fromHex("#22C55E"),
	StatDMG = Color3.fromHex("#EF4444"),
	StatSPD = Color3.fromHex("#38BDF8"),
}

function AnimeTheme.AddCorner(parent: Instance, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function AnimeTheme.AddStroke(parent: Instance, thickness: number, color: Color3, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Thickness = thickness
	s.Color = color
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

function AnimeTheme.ApplyTextStroke(obj: TextLabel | TextButton | TextBox, thickness: number?, color: Color3?): UIStroke
	local existing = obj:FindFirstChildOfClass("UIStroke")
	if existing and existing.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
		existing.Thickness = thickness or 1.8
		existing.Color = color or AnimeTheme.Colors.StrokeBlack
		return existing
	end
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Thickness = thickness or 1.8
	s.Color = color or AnimeTheme.Colors.StrokeBlack
	s.Parent = obj
	return s
end

function AnimeTheme.AddGradient(parent: Instance, c0: Color3, c1: Color3, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c0, c1)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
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

function AnimeTheme.CreateDoubleNeonFrame(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	neonColor: Color3,
	tintBg: Color3,
	cornerPx: number?,
	zIndex: number?
): (Frame, Frame)
	local radius = cornerPx or 12
	local z = zIndex or 10

	local outer = Instance.new("Frame")
	outer.Size = size
	outer.Position = pos
	outer.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	outer.ZIndex = z
	outer.Parent = parent
	AnimeTheme.AddCorner(outer, UDim.new(0, radius))
	AnimeTheme.AddStroke(outer, 2.4, neonColor, 0)

	local halo = Instance.new("Frame")
	halo.Name = "GlowHalo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.new(1, 6, 1, 6)
	halo.BackgroundTransparency = 1
	halo.ZIndex = math.max(1, z - 1)
	halo.Parent = outer
	AnimeTheme.AddCorner(halo, UDim.new(0, radius + 3))
	AnimeTheme.AddStroke(halo, 3.5, neonColor, 0.72)

	local inner = Instance.new("Frame")
	inner.Name = "InnerSurface"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -6, 1, -6)
	inner.BackgroundColor3 = tintBg
	inner.ZIndex = z + 1
	inner.Parent = outer
	AnimeTheme.AddCorner(inner, UDim.new(0, math.max(4, radius - 3)))
	AnimeTheme.AddStroke(inner, 1.2, neonColor, 0.5)
	AnimeTheme.AddGradient(inner, Color3.new(1, 1, 1), Color3.fromRGB(165, 165, 185), 115)

	return outer, inner
end

export type StoreBannerConfig = {
	Parent: Instance,
	Position: UDim2,
	Size: UDim2?,
	Hotkey: string?,
	IconBuilder: (parent: Frame) -> (),
	OnClick: () -> (),
}

function AnimeTheme.CreateStoreBannerButton(cfg: StoreBannerConfig): TextButton
	local sz = cfg.Size or UDim2.fromOffset(136, 42)
	local btn = Instance.new("TextButton")
	btn.Name = "HudBtn_Store"
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.Position = cfg.Position
	btn.Size = sz
	btn.ZIndex = 15
	btn.Parent = cfg.Parent

	local outer, inner = AnimeTheme.CreateDoubleNeonFrame(
		btn,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Store.Neon,
		AnimeTheme.Colors.Store.TintBg,
		10,
		15
	)

	local sheen = Instance.new("Frame")
	sheen.Size = UDim2.new(1, -4, 0.45, 0)
	sheen.Position = UDim2.fromOffset(2, 2)
	sheen.BackgroundColor3 = AnimeTheme.Colors.Store.Light
	sheen.BackgroundTransparency = 0.88
	sheen.ZIndex = 17
	sheen.Parent = inner
	AnimeTheme.AddCorner(sheen, UDim.new(0, 6))

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "IconHolder"
	iconHolder.AnchorPoint = Vector2.new(0, 0.5)
	iconHolder.Position = UDim2.new(0, 10, 0.5, 0)
	iconHolder.Size = UDim2.fromOffset(30, 30)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 18
	iconHolder.Parent = inner
	cfg.IconBuilder(iconHolder)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Position = UDim2.fromOffset(44, 0)
	lbl.Size = UDim2.new(1, -50, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 17
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	lbl.Text = "Store"
	lbl.ZIndex = 19
	lbl.Parent = inner
	AnimeTheme.ApplyTextStroke(lbl, 2.0)

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		local hk = Instance.new("TextLabel")
		hk.Name = "HotkeyBadge"
		hk.Position = UDim2.fromOffset(-5, -5)
		hk.Size = UDim2.fromOffset(18, 18)
		hk.BackgroundColor3 = AnimeTheme.Colors.ShellBg
		hk.Font = Enum.Font.GothamBold
		hk.TextSize = 10
		hk.TextColor3 = AnimeTheme.Colors.TextPrimary
		hk.Text = cfg.Hotkey
		hk.ZIndex = 22
		hk.Parent = btn
		AnimeTheme.AddCorner(hk, UDim.new(1, 0))
		AnimeTheme.AddStroke(hk, 1.4, AnimeTheme.Colors.MutedBorder, 0)
	end

	btn.MouseEnter:Connect(function()
		TweenService:Create(outer, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.new(1, 4, 1, 3),
			Position = UDim2.fromOffset(-2, -1),
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(outer, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, 0),
		}):Play()
	end)
	btn.MouseButton1Click:Connect(function()
		outer.Position = UDim2.fromOffset(0, 2)
		task.delay(0.08, function()
			if outer and outer.Parent then
				outer.Position = UDim2.fromOffset(0, 0)
			end
		end)
		cfg.OnClick()
	end)

	return btn
end

export type SquareHudConfig = {
	Parent: Instance,
	Name: string,
	Position: UDim2,
	SizePx: number?,
	LabelText: string,
	Hotkey: string?,
	NeonColor: Color3,
	TintBg: Color3,
	ZIndex: number?,
	IconBuilder: (parent: Frame) -> (),
	OnClick: () -> (),
}

function AnimeTheme.CreateSquareNeonHudButton(cfg: SquareHudConfig): TextButton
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

	local outer, inner = AnimeTheme.CreateDoubleNeonFrame(
		btn,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0),
		cfg.NeonColor,
		cfg.TintBg,
		12,
		baseZ
	)

	local topGloss = Instance.new("Frame")
	topGloss.Name = "TopGloss"
	topGloss.Size = UDim2.new(1, -4, 0.38, 0)
	topGloss.Position = UDim2.fromOffset(2, 2)
	topGloss.BackgroundColor3 = cfg.NeonColor
	topGloss.BackgroundTransparency = 0.86
	topGloss.ZIndex = baseZ + 2
	topGloss.Parent = inner
	AnimeTheme.AddCorner(topGloss, UDim.new(0, 7))

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "IconHolder"
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.Position = UDim2.new(0.5, 0, 0.44, 0)
	iconHolder.Size = UDim2.fromScale(0.62, 0.62)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = baseZ + 3
	iconHolder.Parent = inner
	cfg.IconBuilder(iconHolder)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, 5)
	lbl.Size = UDim2.fromOffset(px + 14, 18)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 13
	lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	lbl.Text = cfg.LabelText
	lbl.ZIndex = baseZ + 6
	lbl.Parent = btn
	AnimeTheme.ApplyTextStroke(lbl, 2.0)

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		local hk = Instance.new("TextLabel")
		hk.Name = "HotkeyBadge"
		hk.Position = UDim2.fromOffset(-5, -5)
		hk.Size = UDim2.fromOffset(18, 18)
		hk.BackgroundColor3 = AnimeTheme.Colors.ShellBg
		hk.Font = Enum.Font.GothamBold
		hk.TextSize = 10
		hk.TextColor3 = AnimeTheme.Colors.TextPrimary
		hk.Text = cfg.Hotkey
		hk.ZIndex = baseZ + 7
		hk.Parent = btn
		AnimeTheme.AddCorner(hk, UDim.new(1, 0))
		AnimeTheme.AddStroke(hk, 1.4, AnimeTheme.Colors.MutedBorder, 0)
	end

	btn.MouseEnter:Connect(function()
		TweenService:Create(outer, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.new(1, 4, 1, 4),
			Position = UDim2.fromOffset(-2, -2),
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(outer, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, 0),
		}):Play()
	end)
	btn.MouseButton1Click:Connect(function()
		outer.Position = UDim2.fromOffset(0, 2)
		task.delay(0.08, function()
			if outer and outer.Parent then
				outer.Position = UDim2.fromOffset(0, 0)
			end
		end)
		cfg.OnClick()
	end)

	return btn
end

export type PillTabHandle = {
	Button: TextButton,
	Label: TextLabel,
	Stroke: UIStroke,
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
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Size = size
	if layoutOrder then
		btn.LayoutOrder = layoutOrder
	end
	btn.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	btn.ZIndex = baseZ
	btn.Parent = parent
	AnimeTheme.AddCorner(btn, UDim.new(0, 8))
	local stroke = AnimeTheme.AddStroke(btn, 1.6, AnimeTheme.Colors.MutedBorder, 0)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	lbl.Text = text
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = baseZ + 1
	lbl.Parent = btn
	AnimeTheme.ApplyTextStroke(lbl, 1.4)

	btn.MouseButton1Click:Connect(onClick)

	local function setActive(isActive: boolean)
		if isActive then
			btn.BackgroundColor3 = activeColor
			stroke.Color = Color3.new(1, 1, 1)
			stroke.Thickness = 2.0
			lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		else
			btn.BackgroundColor3 = AnimeTheme.Colors.PanelBg
			stroke.Color = AnimeTheme.Colors.MutedBorder
			stroke.Thickness = 1.5
			lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		end
	end

	return {
		Button = btn,
		Label = lbl,
		Stroke = stroke,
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
	OnClick: () -> (),
}

export type JuicyBtnHandle = {
	Button: TextButton,
	Face: Frame,
	Label: TextLabel,
	Gradient: UIGradient,
	Stroke: UIStroke,
	SetText: (text: string) -> (),
	SetColors: (lightColor: Color3, darkColor: Color3) -> (),
	SetEnabled: (enabled: boolean) -> (),
}

function AnimeTheme.CreateJuicyButton(cfg: JuicyBtnConfig): TextButton
	local baseZ = cfg.ZIndex or 50
	local cornerPx = cfg.CornerRadius or 9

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

	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromOffset(0, 3)
	shadow.BackgroundColor3 = Color3.fromHex("#020306")
	shadow.BackgroundTransparency = 0.15
	shadow.ZIndex = baseZ
	shadow.Parent = btn
	AnimeTheme.AddCorner(shadow, UDim.new(0, cornerPx))

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.ZIndex = baseZ + 1
	face.Parent = btn
	AnimeTheme.AddCorner(face, UDim.new(0, cornerPx))
	local grad = AnimeTheme.AddGradient(face, cfg.LightColor, cfg.DarkColor, 90)
	grad.Name = "FaceGradient"
	AnimeTheme.AddStroke(face, 1.8, cfg.StrokeColor or Color3.new(1, 1, 1), 0.25)

	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.Size = UDim2.new(1, -6, 0.44, 0)
	sheen.Position = UDim2.fromOffset(3, 2)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.78
	sheen.ZIndex = baseZ + 2
	sheen.Parent = face
	AnimeTheme.AddCorner(sheen, UDim.new(0, math.max(4, cornerPx - 3)))

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, -8, 1, 0)
	label.Position = UDim2.fromOffset(4, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = cfg.TextSize or 15
	label.TextColor3 = AnimeTheme.Colors.TextPrimary
	label.Text = cfg.Text
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = baseZ + 3
	label.Parent = face
	AnimeTheme.ApplyTextStroke(label, 1.8)

	btn.MouseButton1Click:Connect(function()
		if not btn.Active then
			return
		end
		face.Position = UDim2.fromOffset(0, 2)
		task.delay(0.08, function()
			if face and face.Parent then
				face.Position = UDim2.fromOffset(0, 0)
			end
		end)
		cfg.OnClick()
	end)

	return btn
end

function AnimeTheme.CreateJuicyButtonHandle(cfg: JuicyBtnConfig): JuicyBtnHandle
	local btn = AnimeTheme.CreateJuicyButton(cfg)
	local face = btn:FindFirstChild("Face") :: Frame
	local grad = face:FindFirstChild("FaceGradient") :: UIGradient
	local stroke = face:FindFirstChildOfClass("UIStroke") :: UIStroke
	local lbl = face:FindFirstChild("Label") :: TextLabel

	local activeLight = cfg.LightColor
	local activeDark = cfg.DarkColor

	return {
		Button = btn,
		Face = face,
		Label = lbl,
		Gradient = grad,
		Stroke = stroke,
		SetText = function(text: string)
			lbl.Text = text
		end,
		SetColors = function(lightColor: Color3, darkColor: Color3)
			activeLight = lightColor
			activeDark = darkColor
			grad.Color = ColorSequence.new(lightColor, darkColor)
		end,
		SetEnabled = function(enabled: boolean)
			btn.Active = enabled
			if enabled then
				grad.Color = ColorSequence.new(activeLight, activeDark)
				lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
				face.BackgroundTransparency = 0
			else
				grad.Color = ColorSequence.new(AnimeTheme.Colors.ActionSlate.Light, AnimeTheme.Colors.ActionSlate.Dark)
				lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
				face.BackgroundTransparency = 0.08
			end
		end,
	}
end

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
	root.Position = UDim2.fromScale(0.5, 0.54)
	root.Size = cfg.Size or UDim2.fromOffset(820, 485)
	root.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	root.BackgroundTransparency = 0.02
	root.Visible = false
	root.Active = true
	root.ClipsDescendants = false
	root.ZIndex = 40
	root.Parent = cfg.Parent

	local popScale = Instance.new("UIScale")
	popScale.Name = "ModalPopScale"
	popScale.Scale = 0.90
	popScale.Parent = root

	AnimeTheme.AddCorner(root, UDim.new(0, 14))
	AnimeTheme.AddStroke(root, 2.6, cfg.AccentNeon, 0)

	local outerGlow = Instance.new("Frame")
	outerGlow.Name = "OuterGlow"
	outerGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	outerGlow.Position = UDim2.fromScale(0.5, 0.5)
	outerGlow.Size = UDim2.new(1, 8, 1, 8)
	outerGlow.BackgroundTransparency = 1
	outerGlow.ZIndex = 39
	outerGlow.Parent = root
	AnimeTheme.AddCorner(outerGlow, UDim.new(0, 18))
	AnimeTheme.AddStroke(outerGlow, 4, cfg.AccentNeon, 0.78)

	local innerBezel = Instance.new("Frame")
	innerBezel.Name = "InnerInsetFrame"
	innerBezel.AnchorPoint = Vector2.new(0.5, 0.5)
	innerBezel.Position = UDim2.fromScale(0.5, 0.5)
	innerBezel.Size = UDim2.new(1, -6, 1, -6)
	innerBezel.BackgroundTransparency = 1
	innerBezel.ZIndex = 41
	innerBezel.Parent = root
	AnimeTheme.AddCorner(innerBezel, UDim.new(0, 11))
	AnimeTheme.AddStroke(innerBezel, 1.2, cfg.AccentNeon, 0.5)

	-- Asymmetric Top-Left Anime Ribbon Header
	local ribbon = Instance.new("Frame")
	ribbon.Name = "RibbonHeader"
	ribbon.Position = UDim2.new(0, 18, 0, -18)
	ribbon.Size = UDim2.fromOffset(250, 36)
	ribbon.BackgroundColor3 = Color3.new(1, 1, 1)
	ribbon.ZIndex = 68
	ribbon.Parent = root
	AnimeTheme.AddCorner(ribbon, UDim.new(0, 8))
	AnimeTheme.AddGradient(ribbon, cfg.AccentLight, cfg.AccentDark, 15)
	AnimeTheme.AddStroke(ribbon, 2.2, AnimeTheme.Colors.StrokeBlack, 0)

	local crest = Instance.new("Frame")
	crest.Name = "DiamondCrest"
	crest.AnchorPoint = Vector2.new(0.5, 0.5)
	crest.Position = UDim2.new(0, 4, 0.5, 0)
	crest.Size = UDim2.fromOffset(22, 22)
	crest.Rotation = 45
	crest.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	crest.ZIndex = 69
	crest.Parent = ribbon
	AnimeTheme.AddCorner(crest, UDim.new(0, 4))
	AnimeTheme.AddStroke(crest, 2.0, cfg.AccentLight, 0)

	local crestCore = Instance.new("Frame")
	crestCore.AnchorPoint = Vector2.new(0.5, 0.5)
	crestCore.Position = UDim2.fromScale(0.5, 0.5)
	crestCore.Size = UDim2.fromOffset(9, 9)
	crestCore.BackgroundColor3 = cfg.AccentLight
	crestCore.ZIndex = 70
	crestCore.Parent = crest
	AnimeTheme.AddCorner(crestCore, UDim.new(0, 2))

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromOffset(26, 0)
	titleLbl.Size = UDim2.new(1, -34, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 20
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = cfg.Title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 70
	titleLbl.Parent = ribbon
	AnimeTheme.ApplyTextStroke(titleLbl, 2.2)

	-- TopBar right of RibbonHeader (Pill Tabs + Search)
	local topBarSlot = Instance.new("Frame")
	topBarSlot.Name = "TopBarSlot"
	topBarSlot.Position = UDim2.new(0, 282, 0, 8)
	topBarSlot.Size = UDim2.new(1, -334, 0, 32)
	topBarSlot.BackgroundTransparency = 1
	topBarSlot.ZIndex = 55
	topBarSlot.Parent = root

	-- Glowing Flame Emblem Close Button
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.Position = UDim2.new(1, -2, 0, 2)
	closeBtn.Size = UDim2.fromOffset(40, 40)
	closeBtn.BackgroundColor3 = cfg.AccentDark
	closeBtn.AutoButtonColor = false
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextSize = 22
	closeBtn.TextColor3 = AnimeTheme.Colors.TextPrimary
	closeBtn.Text = "X"
	closeBtn.ZIndex = 72
	closeBtn.Parent = root
	AnimeTheme.AddCorner(closeBtn, UDim.new(1, 0))
	AnimeTheme.AddGradient(closeBtn, cfg.AccentLight, cfg.AccentDark, 45)
	AnimeTheme.AddStroke(closeBtn, 2.4, Color3.new(1, 1, 1), 0.15)
	AnimeTheme.ApplyTextStroke(closeBtn, 2.4)

	local flameAura = Instance.new("Frame")
	flameAura.Name = "FlameAura"
	flameAura.AnchorPoint = Vector2.new(0.5, 0.5)
	flameAura.Position = UDim2.fromScale(0.5, 0.5)
	flameAura.Size = UDim2.fromOffset(48, 48)
	flameAura.Rotation = 25
	flameAura.BackgroundColor3 = cfg.AccentNeon
	flameAura.BackgroundTransparency = 0.65
	flameAura.ZIndex = 71
	flameAura.Parent = closeBtn
	AnimeTheme.AddCorner(flameAura, UDim.new(0, 14))

	closeBtn.MouseEnter:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.15, Enum.EasingStyle.Back), {
			Size = UDim2.fromOffset(44, 44),
		}):Play()
	end)
	closeBtn.MouseLeave:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.15), {
			Size = UDim2.fromOffset(40, 40),
		}):Play()
	end)
	closeBtn.MouseButton1Click:Connect(cfg.OnClose)

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, 14, 0, 46)
	content.Size = UDim2.new(1, -28, 1, -58)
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

function AnimeTheme.CreateSegmentedProgressBar(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	segments: number,
	fillColor: Color3,
	zIndex: number?
)
	local z = zIndex or 48
	local container = Instance.new("Frame")
	container.Position = pos
	container.Size = size
	container.BackgroundColor3 = Color3.fromHex("#080B12")
	container.ZIndex = z
	container.Parent = parent
	AnimeTheme.AddCorner(container, UDim.new(1, 0))
	AnimeTheme.AddStroke(container, 1.3, AnimeTheme.Colors.Divider, 0)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = fillColor
	fill.ZIndex = z + 1
	fill.Parent = container
	AnimeTheme.AddCorner(fill, UDim.new(1, 0))

	local count = math.max(2, segments)
	for i = 1, count - 1 do
		local notch = Instance.new("Frame")
		notch.Position = UDim2.fromScale(i / count, 0)
		notch.Size = UDim2.new(0, 2, 1, 0)
		notch.BackgroundColor3 = AnimeTheme.Colors.ShellBg
		notch.BackgroundTransparency = 0.25
		notch.BorderSizePixel = 0
		notch.ZIndex = z + 2
		notch.Parent = container
	end

	return {
		Container = container,
		Fill = fill,
		SetProgress = function(ratio: number)
			local clamped = math.clamp(ratio, 0, 1)
			TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(clamped, 1),
			}):Play()
		end,
		SetFillColor = function(newColor: Color3)
			fill.BackgroundColor3 = newColor
		end,
	}
end

function AnimeTheme.CreateBoxedStatCard(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	statTitle: string,
	accentColor: Color3,
	zIndex: number?
)
	local z = zIndex or 48
	local box = Instance.new("Frame")
	box.Position = pos
	box.Size = size
	box.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	box.ZIndex = z
	box.Parent = parent
	AnimeTheme.AddCorner(box, UDim.new(0, 8))
	AnimeTheme.AddStroke(box, 1.6, accentColor, 0.25)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(7, 3)
	titleLbl.Size = UDim2.new(0.5, 0, 0, 14)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 10
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = accentColor
	titleLbl.Text = statTitle
	titleLbl.ZIndex = z + 1
	titleLbl.Parent = box

	local rankLbl = Instance.new("TextLabel")
	rankLbl.Name = "RankLabel"
	rankLbl.Position = UDim2.new(0, 7, 1, -18)
	rankLbl.Size = UDim2.fromOffset(22, 16)
	rankLbl.BackgroundTransparency = 1
	rankLbl.Font = Enum.Font.FredokaOne
	rankLbl.TextSize = 13
	rankLbl.TextXAlignment = Enum.TextXAlignment.Left
	rankLbl.TextColor3 = AnimeTheme.Colors.TextGold
	rankLbl.Text = "B"
	rankLbl.ZIndex = z + 1
	rankLbl.Parent = box
	AnimeTheme.ApplyTextStroke(rankLbl, 1.4)

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "ValueLabel"
	valLbl.Position = UDim2.new(0.32, 0, 0, 0)
	valLbl.Size = UDim2.new(0.68, -7, 1, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.FredokaOne
	valLbl.TextSize = 15
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	valLbl.Text = "0"
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.ZIndex = z + 1
	valLbl.Parent = box
	AnimeTheme.ApplyTextStroke(valLbl, 1.5)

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

	local row = Instance.new("Frame")
	row.BackgroundColor3 = AnimeTheme.Colors.CardBg
	if layoutOrder then
		row.LayoutOrder = layoutOrder
	end
	row.ZIndex = z
	row.Parent = parent
	AnimeTheme.AddCorner(row, UDim.new(0, 10))
	AnimeTheme.AddStroke(row, 1.5, AnimeTheme.Colors.Divider, 0)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(14, 8)
	titleLbl.Size = UDim2.new(1, -92, 0, 18)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = z + 1
	titleLbl.Parent = row
	AnimeTheme.ApplyTextStroke(titleLbl, 1.3)

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(14, 27)
	subLbl.Size = UDim2.new(1, -92, 0, 15)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.Gotham
	subLbl.TextSize = 11
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	subLbl.Text = subtitle
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.ZIndex = z + 1
	subLbl.Parent = row

	local pill = Instance.new("TextButton")
	pill.Text = ""
	pill.AutoButtonColor = false
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, -12, 0.5, 0)
	pill.Size = UDim2.fromOffset(60, 28)
	pill.BackgroundColor3 = if state then Color3.fromHex("#10B981") else Color3.fromHex("#1E293B")
	pill.ZIndex = z + 1
	pill.Parent = row
	AnimeTheme.AddCorner(pill, UDim.new(1, 0))
	local stroke = AnimeTheme.AddStroke(
		pill,
		1.6,
		if state then Color3.fromHex("#6EE7B7") else AnimeTheme.Colors.MutedBorder,
		0
	)

	local stateLbl = Instance.new("TextLabel")
	stateLbl.Size = UDim2.fromScale(1, 1)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = Enum.Font.GothamBold
	stateLbl.TextSize = 10
	stateLbl.TextColor3 = Color3.new(1, 1, 1)
	stateLbl.Text = if state then "ON    " else "    OFF"
	stateLbl.ZIndex = z + 2
	stateLbl.Parent = pill

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Position = if state then UDim2.new(1, -24, 0.5, 0) else UDim2.new(0, 4, 0.5, 0)
	knob.Size = UDim2.fromOffset(20, 20)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.ZIndex = z + 3
	knob.Parent = pill
	AnimeTheme.AddCorner(knob, UDim.new(1, 0))

	local function applyVisual(newState: boolean)
		state = newState
		stateLbl.Text = if state then "ON    " else "    OFF"
		stroke.Color = if state then Color3.fromHex("#6EE7B7") else AnimeTheme.Colors.MutedBorder
		TweenService:Create(pill, TweenInfo.new(0.18), {
			BackgroundColor3 = if state then Color3.fromHex("#10B981") else Color3.fromHex("#1E293B"),
		}):Play()
		TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
			Position = if state then UDim2.new(1, -24, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
		}):Play()
	end

	pill.MouseButton1Click:Connect(function()
		applyVisual(not state)
		onToggle(state)
	end)

	return {
		Row = row,
		SetState = applyVisual,
	}
end

return AnimeTheme
