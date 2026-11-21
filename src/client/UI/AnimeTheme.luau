--!strict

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
	-- Obsidian Dark-Neon Core Surfaces
	ShellBg       = Color3.fromHex("#080A11"),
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

local function createHotkeyBadge(parent: Instance, hotkey: string, zIndex: number): Frame
	local badge = Instance.new("Frame")
	badge.Name = "HotkeyBadge"
	badge.Position = UDim2.fromOffset(-5, -5)
	badge.Size = UDim2.fromOffset(20, 20)
	badge.BackgroundTransparency = 1
	badge.ZIndex = zIndex
	badge.Parent = parent

	AnimeIcons.CreateImage(badge, "Frame_CollapseBtn", {
		Name = "BadgePlate",
		Size = UDim2.fromScale(1, 1),
		Tint = AnimeTheme.Colors.MutedBorder,
		UseSlice = true,
		ZIndex = zIndex,
		ShowPlaceholderTag = false,
	})

	local hkLbl = Instance.new("TextLabel")
	hkLbl.Size = UDim2.fromScale(1, 1)
	hkLbl.BackgroundTransparency = 1
	hkLbl.Font = Enum.Font.GothamBold
	hkLbl.TextSize = 10
	hkLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	hkLbl.Text = hotkey
	hkLbl.ZIndex = zIndex + 1
	hkLbl.Parent = badge
	AnimeTheme.ApplyTextStroke(hkLbl, 1.4)

	return badge
end

-- ============================================================================
-- 1. 9-SLICE AI CHROME: INNER SUB-PANEL & RARITY SLOT CARD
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
	container.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	container.BackgroundTransparency = 0.22
	container.BorderSizePixel = 0
	container.ZIndex = z
	container.Parent = parent
	AnimeTheme.AddCorner(container, UDim.new(0, 10))

	AnimeIcons.CreateImage(container, "Chrome_InnerCard", {
		Name = "ChromeFrame",
		Size = UDim2.fromScale(1, 1),
		Tint = tintColor or AnimeTheme.Colors.MutedBorder,
		UseSlice = true,
		ZIndex = z,
		ShowPlaceholderTag = false,
	})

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
	root.BackgroundTransparency = 0.15
	root.BorderSizePixel = 0
	root.ZIndex = z
	root.Parent = parent
	AnimeTheme.AddCorner(root, UDim.new(0, 10))

	local frameImg = AnimeIcons.CreateImage(root, "Chrome_SlotFrame", {
		Name = "SlotBorderAI",
		Size = UDim2.fromScale(1, 1),
		Tint = rarityColor,
		UseSlice = true,
		ZIndex = z,
		ShowPlaceholderTag = false,
	})

	local inner = Instance.new("Frame")
	inner.Name = "SlotInner"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -12, 1, -12)
	inner.BackgroundTransparency = 1
	inner.ClipsDescendants = true
	inner.ZIndex = z + 2
	inner.Parent = root

	return {
		Root = root,
		Inner = inner,
		FrameImage = frameImg,
		SetRarityColor = function(color: Color3, newBg: Color3?)
			frameImg.ImageColor3 = color
			if newBg then
				root.BackgroundColor3 = newBg
			end
		end,
	}
end

-- ============================================================================
-- 2. 9-SLICE AI CHROME: HUD STORE BANNER & SQUARE NEON HUD BUTTONS
-- ============================================================================
export type HudStoreBannerConfig = {
	Parent: Instance,
	Position: UDim2,
	Size: UDim2?,
	Hotkey: string?,
	OnClick: () -> (),
}

function AnimeTheme.CreateHudStoreBanner(cfg: HudStoreBannerConfig): TextButton
	local sz = cfg.Size or UDim2.fromOffset(136, 42)
	local btn = Instance.new("TextButton")
	btn.Name = "HudBtn_Store"
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.Position = cfg.Position
	btn.Size = sz
	btn.ClipsDescendants = false
	btn.ZIndex = 15
	btn.Parent = cfg.Parent

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local body = Instance.new("Frame")
	body.Name = "BannerBody"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = AnimeTheme.Colors.Store.TintBg
	body.BackgroundTransparency = 0.25
	body.BorderSizePixel = 0
	body.ZIndex = 15
	body.Parent = btn
	AnimeTheme.AddCorner(body, UDim.new(0, 10))

	AnimeIcons.CreateImage(body, "Frame_HudStoreBanner", {
		Name = "BannerFrameAI",
		Size = UDim2.fromScale(1, 1),
		UseSlice = true,
		ZIndex = 16,
		ShowPlaceholderTag = false,
	})

	AnimeIcons.CreateImage(body, "Store", {
		Name = "StoreIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		DropShadow = true,
		ZIndex = 18,
	})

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
	lbl.Parent = body
	AnimeTheme.ApplyTextStroke(lbl, 2.0)

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		createHotkeyBadge(btn, cfg.Hotkey, 22)
	end

	btn.MouseEnter:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1.05,
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
			Scale = 1.0,
		}):Play()
	end)
	btn.MouseButton1Click:Connect(function()
		body.Position = UDim2.fromOffset(0, 2)
		task.delay(0.08, function()
			if body.Parent then
				body.Position = UDim2.fromOffset(0, 0)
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

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local body = Instance.new("Frame")
	body.Name = "SquareBody"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = cfg.TintBg or AnimeTheme.Colors.ShellBg
	body.BackgroundTransparency = 0.25
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.ZIndex = baseZ
	body.Parent = btn
	AnimeTheme.AddCorner(body, UDim.new(0, 11))

	local frameImg = AnimeIcons.CreateImage(body, "Frame_HudSquareBtn", {
		Name = "SquareFrameAI",
		Size = UDim2.fromScale(1, 1),
		Tint = cfg.NeonColor,
		UseSlice = true,
		ZIndex = baseZ + 1,
		ShowPlaceholderTag = false,
	})

	AnimeIcons.CreateImage(body, "Chrome_HudPattern", {
		Name = "PatternTile",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -10, 1, -10),
		Tint = cfg.NeonColor,
		TileSize = UDim2.fromOffset(48, 48),
		ImageTransparency = 0.88,
		ZIndex = baseZ + 2,
		ShowPlaceholderTag = false,
	})

	local iconSize = math.floor(px * 0.60)
	local iconImg = AnimeIcons.CreateImage(body, cfg.ArtKey, {
		Name = "CenterIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.44, 0),
		Size = UDim2.fromOffset(iconSize, iconSize),
		DropShadow = true,
		ZIndex = baseZ + 4,
	})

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
	lbl.ZIndex = baseZ + 7
	lbl.Parent = btn
	AnimeTheme.ApplyTextStroke(lbl, 2.0)

	if cfg.Hotkey and cfg.Hotkey ~= "" then
		createHotkeyBadge(btn, cfg.Hotkey, baseZ + 8)
	end

	btn.MouseEnter:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1.08,
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
			Scale = 1.0,
		}):Play()
	end)
	btn.MouseButton1Click:Connect(function()
		body.Position = UDim2.fromOffset(0, 2)
		task.delay(0.08, function()
			if body.Parent then
				body.Position = UDim2.fromOffset(0, 0)
			end
		end)
		cfg.OnClick()
	end)

	return {
		Button = btn,
		FrameImage = frameImg,
		IconImage = iconImg,
		Label = lbl,
		SetTint = function(color: Color3)
			frameImg.ImageColor3 = color
		end,
	}
end

-- ============================================================================
-- 3. 9-SLICE AI CHROME: PILL TABS & JUICY ACTION BUTTONS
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
	btn.BackgroundTransparency = 1
	btn.Size = size
	if layoutOrder then
		btn.LayoutOrder = layoutOrder
	end
	btn.ZIndex = baseZ
	btn.Parent = parent

	local pillImg = AnimeIcons.CreateImage(btn, "Chrome_TabPill", {
		Name = "PillFrameAI",
		Size = UDim2.fromScale(1, 1),
		Tint = Color3.fromHex("#1E293B"),
		UseSlice = true,
		ZIndex = baseZ,
		ShowPlaceholderTag = false,
	})

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, -10, 1, 0)
	lbl.Position = UDim2.fromOffset(5, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	lbl.Text = text
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = baseZ + 2
	lbl.Parent = btn
	AnimeTheme.ApplyTextStroke(lbl, 1.5)

	btn.MouseButton1Click:Connect(onClick)

	local function setActive(isActive: boolean)
		if isActive then
			pillImg.ImageColor3 = activeColor
			lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		else
			pillImg.ImageColor3 = Color3.fromHex("#1E293B")
			lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		end
	end

	return {
		Button = btn,
		Label = lbl,
		FrameImage = pillImg,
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
	local baseZ = cfg.ZIndex or 50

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

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundTransparency = 1
	face.ZIndex = baseZ + 1
	face.Parent = btn

	local plateImg = AnimeIcons.CreateImage(face, "Chrome_BtnJuicy", {
		Name = "BtnPlateAI",
		Size = UDim2.fromScale(1, 1),
		Tint = Color3.new(1, 1, 1),
		Gradient = { cfg.LightColor, cfg.DarkColor },
		GradientRotation = 90,
		UseSlice = true,
		ZIndex = baseZ + 1,
		ShowPlaceholderTag = false,
	})

	local grad = plateImg:FindFirstChild("ArtGradient") :: UIGradient

	local textLeftOffset = 4
	local textWidthSub = -8
	if cfg.IconKey and cfg.IconKey ~= "" then
		AnimeIcons.CreateImage(face, cfg.IconKey, {
			Name = "BtnIconAI",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, -1),
			Size = UDim2.fromOffset(18, 18),
			DropShadow = true,
			ZIndex = baseZ + 3,
		})
		textLeftOffset = 28
		textWidthSub = -34
	end

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, textWidthSub, 1, -2)
	label.Position = UDim2.fromOffset(textLeftOffset, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = cfg.TextSize or 15
	label.TextColor3 = AnimeTheme.Colors.TextPrimary
	label.Text = cfg.Text
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = baseZ + 4
	label.Parent = face
	AnimeTheme.ApplyTextStroke(label, 1.9)

	btn.MouseEnter:Connect(function()
		if btn.Active then
			TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 1.03,
			}):Play()
		end
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
			Scale = 1.0,
		}):Play()
	end)

	btn.MouseButton1Click:Connect(function()
		if not btn.Active then
			return
		end
		face.Position = UDim2.fromOffset(0, 2)
		task.delay(0.08, function()
			if face.Parent then
				face.Position = UDim2.fromOffset(0, 0)
			end
		end)
		cfg.OnClick()
	end)

	-- Reference gradient on face for handle compatibility
	if not face:FindFirstChild("FaceGradientRef") then
		local marker = Instance.new("ObjectValue")
		marker.Name = "FaceGradientRef"
		marker.Value = grad
		marker.Parent = face
	end

	return btn
end

function AnimeTheme.CreateJuicyButtonHandle(cfg: JuicyBtnConfig): JuicyBtnHandle
	local btn = AnimeTheme.CreateJuicyButton(cfg)
	local face = btn:FindFirstChild("Face") :: Frame
	local plateImg = face:FindFirstChild("BtnPlateAI") :: ImageLabel
	local grad = plateImg:FindFirstChild("ArtGradient") :: UIGradient
	local lbl = face:FindFirstChild("Label") :: TextLabel

	local activeLight = cfg.LightColor
	local activeDark = cfg.DarkColor

	return {
		Button = btn,
		Face = face,
		Label = lbl,
		Gradient = grad,
		FrameImage = plateImg,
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
				plateImg.ImageTransparency = 0
			else
				grad.Color = ColorSequence.new(AnimeTheme.Colors.ActionSlate.Light, AnimeTheme.Colors.ActionSlate.Dark)
				lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
				plateImg.ImageTransparency = 0.12
			end
		end,
	}
end

-- ============================================================================
-- 4. 9-SLICE AI CHROME: MODAL WINDOW SHELL (RIBBON HEADER + FLAME X)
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
	root.Position = UDim2.fromScale(0.5, 0.54)
	root.Size = cfg.Size or UDim2.fromOffset(820, 485)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Active = true
	root.ClipsDescendants = false
	root.ZIndex = 40
	root.Parent = cfg.Parent

	local popScale = Instance.new("UIScale")
	popScale.Name = "ModalPopScale"
	popScale.Scale = 0.90
	popScale.Parent = root

	-- Outer 9-Slice AI Modal Panel Frame (behind interior pattern & content)
	AnimeIcons.CreateImage(root, "Chrome_ModalPanel", {
		Name = "ModalFrameAI",
		Size = UDim2.fromScale(1, 1),
		Tint = cfg.AccentNeon,
		UseSlice = true,
		ZIndex = 41,
		ShowPlaceholderTag = false,
	})

	-- Subtle tiled HUD pattern inside modal bounds above panel interior
	local backdrop = Instance.new("Frame")
	backdrop.Name = "ObsidianInterior"
	backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.Position = UDim2.fromScale(0.5, 0.5)
	backdrop.Size = UDim2.new(1, -24, 1, -24)
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.ClipsDescendants = true
	backdrop.ZIndex = 42
	backdrop.Parent = root
	AnimeTheme.AddCorner(backdrop, UDim.new(0, 12))

	AnimeIcons.CreateImage(backdrop, "Chrome_HudPattern", {
		Name = "PatternTile",
		Size = UDim2.fromScale(1, 1),
		Tint = cfg.AccentNeon,
		TileSize = UDim2.fromOffset(72, 72),
		ImageTransparency = 0.86,
		ZIndex = 42,
		ShowPlaceholderTag = false,
	})

	-- Top-Left AI Ribbon Nameplate Banner
	local ribbon = Instance.new("Frame")
	ribbon.Name = "RibbonHeader"
	ribbon.Position = UDim2.new(0, 16, 0, -20)
	ribbon.Size = UDim2.fromOffset(264, 42)
	ribbon.BackgroundTransparency = 1
	ribbon.ZIndex = 68
	ribbon.Parent = root

	AnimeIcons.CreateImage(ribbon, "Chrome_RibbonBanner", {
		Name = "RibbonBannerAI",
		Size = UDim2.fromScale(1, 1),
		Gradient = { cfg.AccentLight, cfg.AccentDark },
		GradientRotation = 15,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 68,
		ShowPlaceholderTag = false,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromOffset(28, 0)
	titleLbl.Size = UDim2.new(1, -44, 1, -2)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 20
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = cfg.Title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 70
	titleLbl.Parent = ribbon
	AnimeTheme.ApplyTextStroke(titleLbl, 2.0)

	-- TopBar right of RibbonHeader
	local topBarSlot = Instance.new("Frame")
	topBarSlot.Name = "TopBarSlot"
	topBarSlot.Position = UDim2.new(0, 290, 0, 10)
	topBarSlot.Size = UDim2.new(1, -342, 0, 32)
	topBarSlot.BackgroundTransparency = 1
	topBarSlot.ZIndex = 55
	topBarSlot.Parent = root

	-- AI Spirit Flame Close Button (58x58 Flame Aura behind bold "X")
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.Position = UDim2.new(1, -4, 0, 2)
	closeBtn.Size = UDim2.fromOffset(58, 58)
	closeBtn.BackgroundTransparency = 1
	closeBtn.AutoButtonColor = false
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextSize = 24
	closeBtn.TextColor3 = AnimeTheme.Colors.TextPrimary
	closeBtn.Text = "X"
	closeBtn.ZIndex = 73
	closeBtn.Parent = root
	AnimeTheme.ApplyTextStroke(closeBtn, 2.4)

	local flameImg = AnimeIcons.CreateImage(closeBtn, "Chrome_FlameClose", {
		Name = "FlameAuraAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Tint = cfg.AccentNeon,
		ZIndex = 71,
		ShowPlaceholderTag = false,
	})

	closeBtn.MouseEnter:Connect(function()
		TweenService:Create(flameImg, TweenInfo.new(0.15, Enum.EasingStyle.Back), {
			Size = UDim2.fromOffset(64, 64),
		}):Play()
	end)
	closeBtn.MouseLeave:Connect(function()
		TweenService:Create(flameImg, TweenInfo.new(0.15), {
			Size = UDim2.fromScale(1, 1),
		}):Play()
	end)
	closeBtn.MouseButton1Click:Connect(cfg.OnClose)

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, 16, 0, 48)
	content.Size = UDim2.new(1, -32, 1, -62)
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
-- 5. 9-SLICE AI CHROME: PROGRESS BAR, BOXED STAT CARD, TOGGLE SWITCH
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
	container.BackgroundTransparency = 1
	container.ZIndex = z
	container.Parent = parent

	AnimeIcons.CreateImage(container, "Chrome_ProgressTrack", {
		Name = "ProgressTrackAI",
		Size = UDim2.fromScale(1, 1),
		Tint = Color3.fromHex("#475569"),
		UseSlice = true,
		ZIndex = z,
		ShowPlaceholderTag = false,
	})

	local inset = Instance.new("Frame")
	inset.Name = "FillInset"
	inset.AnchorPoint = Vector2.new(0.5, 0.5)
	inset.Position = UDim2.fromScale(0.5, 0.5)
	inset.Size = UDim2.new(1, -6, 1, -6)
	inset.BackgroundTransparency = 1
	inset.ZIndex = z + 1
	inset.Parent = container

	local clip = Instance.new("Frame")
	clip.Name = "FillClip"
	clip.Size = UDim2.fromScale(0, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = z + 1
	clip.Parent = inset

	local fillImg = AnimeIcons.CreateImage(clip, "Chrome_ProgressFill", {
		Name = "ProgressFillAI",
		Size = UDim2.fromScale(1, 1),
		Tint = fillColor,
		UseSlice = true,
		ZIndex = z + 2,
		ShowPlaceholderTag = false,
	})

	return {
		Container = container,
		SetProgress = function(ratio: number)
			local clamped = math.clamp(ratio, 0, 1)
			TweenService:Create(clip, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(clamped, 1),
			}):Play()
		end,
		SetFillColor = function(newColor: Color3)
			fillImg.ImageColor3 = newColor
		end,
	}
end

-- Alias kept cleanly so existing modules can call either name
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

	AnimeIcons.CreateImage(box, statArtKey, {
		Name = "StatIconAI",
		Position = UDim2.fromOffset(7, 6),
		Size = UDim2.fromOffset(22, 22),
		DropShadow = true,
		ZIndex = z + 2,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(33, 5)
	titleLbl.Size = UDim2.new(1, -40, 0, 14)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 10
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = accentColor
	titleLbl.Text = statTitle
	titleLbl.ZIndex = z + 2
	titleLbl.Parent = box

	local rankLbl = Instance.new("TextLabel")
	rankLbl.Name = "RankLabel"
	rankLbl.Position = UDim2.new(0, 8, 1, -18)
	rankLbl.Size = UDim2.fromOffset(24, 15)
	rankLbl.BackgroundTransparency = 1
	rankLbl.Font = Enum.Font.FredokaOne
	rankLbl.TextSize = 12
	rankLbl.TextXAlignment = Enum.TextXAlignment.Left
	rankLbl.TextColor3 = AnimeTheme.Colors.TextGold
	rankLbl.Text = "B"
	rankLbl.ZIndex = z + 2
	rankLbl.Parent = box
	AnimeTheme.ApplyTextStroke(rankLbl, 1.4)

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "ValueLabel"
	valLbl.Position = UDim2.fromOffset(34, 18)
	valLbl.Size = UDim2.new(1, -41, 1, -22)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.FredokaOne
	valLbl.TextSize = 14
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	valLbl.Text = "0"
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.ZIndex = z + 2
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

	local row = AnimeTheme.CreateInnerCard(parent, UDim2.fromOffset(360, 56), UDim2.fromOffset(0, 0), AnimeTheme.Colors.Divider, z)
	row.Name = "ToggleRow_" .. title
	if layoutOrder then
		row.LayoutOrder = layoutOrder
	end

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(14, 9)
	titleLbl.Size = UDim2.new(1, -96, 0, 18)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = z + 2
	titleLbl.Parent = row
	AnimeTheme.ApplyTextStroke(titleLbl, 1.4)

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(14, 29)
	subLbl.Size = UDim2.new(1, -96, 0, 15)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.Gotham
	subLbl.TextSize = 11
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	subLbl.Text = subtitle
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.ZIndex = z + 2
	subLbl.Parent = row

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "ToggleSwitchBtn"
	toggleBtn.Text = ""
	toggleBtn.AutoButtonColor = false
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	toggleBtn.Position = UDim2.new(1, -12, 0.5, 0)
	toggleBtn.Size = UDim2.fromOffset(64, 30)
	toggleBtn.ZIndex = z + 2
	toggleBtn.Parent = row

	local trackImg = AnimeIcons.CreateImage(toggleBtn, "Chrome_ToggleTrack", {
		Name = "ToggleTrackAI",
		Size = UDim2.fromScale(1, 1),
		Tint = if state then Color3.fromHex("#10B981") else Color3.fromHex("#334155"),
		UseSlice = true,
		ZIndex = z + 2,
		ShowPlaceholderTag = false,
	})

	local stateLbl = Instance.new("TextLabel")
	stateLbl.Size = UDim2.fromScale(1, 1)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = Enum.Font.GothamBold
	stateLbl.TextSize = 10
	stateLbl.TextColor3 = Color3.new(1, 1, 1)
	stateLbl.Text = if state then "ON     " else "     OFF"
	stateLbl.ZIndex = z + 3
	stateLbl.Parent = toggleBtn
	AnimeTheme.ApplyTextStroke(stateLbl, 1.3)

	local knobImg = AnimeIcons.CreateImage(toggleBtn, "Chrome_ToggleKnob", {
		Name = "ToggleKnobAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = if state then UDim2.new(1, -26, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		DropShadow = false,
		ZIndex = z + 4,
		ShowPlaceholderTag = false,
	})

	local function applyVisual(newState: boolean)
		state = newState
		stateLbl.Text = if state then "ON     " else "     OFF"
		TweenService:Create(trackImg, TweenInfo.new(0.18), {
			ImageColor3 = if state then Color3.fromHex("#10B981") else Color3.fromHex("#334155"),
		}):Play()
		TweenService:Create(knobImg, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
			Position = if state then UDim2.new(1, -26, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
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
