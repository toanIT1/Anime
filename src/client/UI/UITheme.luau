--!strict

local AnimeTheme = require(script.Parent.AnimeTheme)
local VisualTheme = require(script.Parent.Parent.Visuals.VisualTheme)

export type GlowThemeName = "Units" | "Store" | "Index" | "Achievements" | "Settings" | "Station" | "Teleport" | "Daily" | "Inventory" | "Profile"
export type ButtonPresetName =
	"Green"
	| "Gold"
	| "Purple"
	| "Blue"
	| "Orange"
	| "Red"
	| "Cyan"
	| "DarkTab"
	| "HoloEvolve"
	| "DisabledGrey"

export type RarityVisual = {
	Stroke: Color3,
	BgTop: Color3,
	BgBottom: Color3,
	TextColor: Color3,
	Stars: number,
	IsRainbow: boolean,
}

export type ButtonPresetVisual = {
	Top: Color3,
	Bottom: Color3,
	Stroke: Color3,
	TextColor: Color3,
	IsHolo: boolean?,
}

-- Reference visual system types (docs/UI_STYLE_BIBLE.md).
export type AccentSpec = {
	Base: Color3,
	Light: Color3,
	Dark: Color3,
	Glow: Color3,
	Ink: Color3,
}

export type GradientSpec = {
	Color: ColorSequence,
	Rotation: number,
	Transparency: NumberSequence?,
	TextColor: Color3?,
}

export type StrokePreset = {
	Thickness: number,
	Color: Color3,
	Transparency: number,
	Gradient: ColorSequence?,
	GradientRotation: number?,
}

export type TypeStep = {
	Font: Enum.Font,
	Size: number,
	Stroke: number,
	LineHeight: number,
}

local UITheme = {}

UITheme.Fonts = {
	Primary = Enum.Font.GothamBlack,
	Secondary = Enum.Font.GothamBold,
}

-- Shared text color tokens. OnAccent is for light/gold surfaces, Primary/Secondary/Bright
-- are for dark blue-black glass. Legacy aliases below keep existing callers working.
local TextOnAccent = Color3.fromHex("#101520")
local TextPrimary = Color3.fromHex("#FCF5E6")
local TextSecondary = Color3.fromHex("#C6D6D6")
local TextBright = Color3.fromHex("#FFFFFF")

UITheme.Stroke = {
	TextDark = AnimeTheme.Colors.StrokeBlack,
	BodyThickness = 2.0,
	SmallThickness = 1.6,
	HeaderThickness = 2.2,
	TitleBannerBrown = AnimeTheme.Colors.StrokeBlack,
}

-- Single source for shape, spacing and motion so every menu (Summon, Forge,
-- Inventory, Tower, HUD) shares one rhythm instead of per-file guesses.
UITheme.Tokens = AnimeTheme.Tokens

-- Dark Fantasy 3-Layer Matrix (backwards-compatible tokens)
UITheme.Colors = {
	ModalBody = AnimeTheme.Colors.ShellBgBottom,
	ModalInnerDark = AnimeTheme.Colors.ShellBg,
	RecessedPanel = AnimeTheme.Colors.PanelBg,
	RecessedBorder = AnimeTheme.Colors.Divider,
	CardSurface = AnimeTheme.Colors.CardBgHover,
	EmptySlot = AnimeTheme.Colors.SlotBg,
	CapsuleBg = AnimeTheme.Colors.ShellBgBottom,
	CapsuleBgDark = AnimeTheme.Colors.InputBg,
	TextWhite = AnimeTheme.Colors.TextPrimary,
	TextOnAccent = TextOnAccent,
	TextPrimary = TextPrimary,
	TextSecondary = TextSecondary,
	TextBright = TextBright,
	TextMuted = AnimeTheme.Colors.TextSecondary,
	TextGold = AnimeTheme.Colors.TextGold,
	TextGoldWarm = AnimeTheme.Colors.Units.Neon,
	ActiveCyanUnderline = AnimeTheme.Colors.TextCyan,
	SilhouetteBlack = Color3.fromHex("#08080C"),
	LockedBorder = AnimeTheme.Colors.MutedBorder,

	StatHPStart = Color3.fromHex("#15803D"),
	StatHPEnd = AnimeTheme.Colors.StatHP,
	StatDMGStart = Color3.fromHex("#B91C1C"),
	StatDMGEnd = AnimeTheme.Colors.StatDMG,
	StatSPDStart = Color3.fromHex("#3B82F6"),
	StatSPDEnd = AnimeTheme.Colors.StatSPD,

	ProgressDoneStart = Color3.fromHex("#22C55E"),
	ProgressDoneEnd = Color3.fromHex("#06B6D4"),
	ProgressPartStart = Color3.fromHex("#F97316"),
	ProgressPartEnd = AnimeTheme.Colors.AccentGold,
}

UITheme.Corners = {
	Modal = UDim.new(0, 14),
	Recessed = UDim.new(0, 10),
	RowCard = UDim.new(0, 10),
	UnitCard = UDim.new(0, 10),
	Button = UDim.new(0, 10),
	Pill = UDim.new(0, 10),
}

UITheme.WindowGlows = {
	Units = AnimeTheme.Colors.Units.Neon,
	Store = AnimeTheme.Colors.Store.Neon,
	Index = AnimeTheme.Colors.Index.Neon,
	Achievements = AnimeTheme.Colors.Achievements.Neon,
	Settings = AnimeTheme.Colors.Settings.Neon,
	Station = AnimeTheme.Colors.Station.Neon,
	Teleport = AnimeTheme.Colors.Teleport.Neon,
	Daily = AnimeTheme.Colors.Daily.Neon,
	Inventory = AnimeTheme.Colors.Inventory.Neon,
	Profile = AnimeTheme.Colors.Profile.Neon,
}

UITheme.WindowAccents = {
	Units = AnimeTheme.Colors.Units,
	Store = AnimeTheme.Colors.Store,
	Index = AnimeTheme.Colors.Index,
	Achievements = AnimeTheme.Colors.Achievements,
	Settings = AnimeTheme.Colors.Settings,
	Station = AnimeTheme.Colors.Station,
	Teleport = AnimeTheme.Colors.Teleport,
	Daily = AnimeTheme.Colors.Daily,
	Inventory = AnimeTheme.Colors.Inventory,
	Profile = AnimeTheme.Colors.Profile,
}

UITheme.Medallions = {
	Units = {
		Outer = AnimeTheme.Colors.Units.Neon,
		Top = AnimeTheme.Colors.Units.Light,
		Bottom = AnimeTheme.Colors.Units.Dark,
	},
	Store = {
		Outer = AnimeTheme.Colors.Store.Neon,
		Top = AnimeTheme.Colors.Store.Light,
		Bottom = AnimeTheme.Colors.Store.Dark,
	},
	Index = {
		Outer = AnimeTheme.Colors.Equipment.Neon,
		Top = AnimeTheme.Colors.Equipment.Light,
		Bottom = AnimeTheme.Colors.Equipment.Dark,
	},
	Achievements = {
		Outer = AnimeTheme.Colors.Achievements.Neon,
		Top = AnimeTheme.Colors.Achievements.Light,
		Bottom = AnimeTheme.Colors.Achievements.Dark,
	},
	Settings = {
		Outer = AnimeTheme.Colors.Settings.Neon,
		Top = AnimeTheme.Colors.Settings.Light,
		Bottom = AnimeTheme.Colors.Settings.Dark,
	},
}

UITheme.RarityColors = {
	Common = {
		Stroke = AnimeTheme.Colors.Rarity.Common.Main,
		BgTop = AnimeTheme.Colors.Rarity.Common.Bg,
		BgBottom = AnimeTheme.Colors.Rarity.Common.Dark,
		TextColor = Color3.fromRGB(209, 213, 219),
		Stars = 1,
		IsRainbow = false,
	},
	Uncommon = {
		Stroke = AnimeTheme.Colors.Rarity.Uncommon.Main,
		BgTop = AnimeTheme.Colors.Rarity.Uncommon.Bg,
		BgBottom = AnimeTheme.Colors.Rarity.Uncommon.Dark,
		TextColor = AnimeTheme.Colors.Rarity.Uncommon.Main,
		Stars = 2,
		IsRainbow = false,
	},
	Rare = {
		Stroke = AnimeTheme.Colors.Rarity.Rare.Main,
		BgTop = AnimeTheme.Colors.Rarity.Rare.Bg,
		BgBottom = AnimeTheme.Colors.Rarity.Rare.Dark,
		TextColor = AnimeTheme.Colors.Rarity.Rare.Main,
		Stars = 3,
		IsRainbow = false,
	},
	Epic = {
		Stroke = AnimeTheme.Colors.Rarity.Epic.Main,
		BgTop = AnimeTheme.Colors.Rarity.Epic.Bg,
		BgBottom = AnimeTheme.Colors.Rarity.Epic.Dark,
		TextColor = AnimeTheme.Colors.Rarity.Epic.Main,
		Stars = 4,
		IsRainbow = false,
	},
	Legendary = {
		Stroke = AnimeTheme.Colors.Rarity.Legendary.Main,
		BgTop = AnimeTheme.Colors.Rarity.Legendary.Bg,
		BgBottom = AnimeTheme.Colors.Rarity.Legendary.Dark,
		TextColor = AnimeTheme.Colors.Rarity.Legendary.Main,
		Stars = 5,
		IsRainbow = false,
	},
	Mythical = {
		Stroke = AnimeTheme.Colors.Rarity.Mythical.Main,
		BgTop = Color3.fromHex("#3B0B1E"),
		BgBottom = Color3.fromHex("#14050B"),
		TextColor = Color3.fromHex("#FF5C8A"),
		Stars = 5,
		IsRainbow = true,
	},
	Secret = {
		Stroke = Color3.fromHex("#DC2626"),
		BgTop = Color3.fromHex("#450A0A"),
		BgBottom = Color3.fromHex("#160406"),
		TextColor = Color3.fromHex("#FF3B4E"),
		Stars = 5,
		IsRainbow = false,
	},
	Craft = {
		Stroke = AnimeTheme.Colors.Rarity.Craft.Main,
		BgTop = AnimeTheme.Colors.Rarity.Craft.Bg,
		BgBottom = AnimeTheme.Colors.Rarity.Craft.Dark,
		TextColor = AnimeTheme.Colors.Rarity.Craft.Main,
		Stars = 5,
		IsRainbow = true,
	},
} :: { [string]: RarityVisual }

UITheme.RainbowSequence = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(56, 189, 248)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(168, 85, 247)),
	ColorSequenceKeypoint.new(0.66, Color3.fromRGB(244, 114, 182)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(251, 191, 36)),
})

UITheme.HoloSSequence = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(250, 204, 21)),
	ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(249, 115, 22)),
})

UITheme.HoloEvolveSequence = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(56, 189, 248)),
	ColorSequenceKeypoint.new(0.50, Color3.fromRGB(168, 85, 247)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(236, 72, 153)),
})

UITheme.PotentialColors = AnimeTheme.Colors.Potential

UITheme.ButtonPresets = {
	Green = {
		Top = Color3.fromHex("#92D8B4"),
		Bottom = Color3.fromHex("#83CAA8"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = TextOnAccent,
	},
	Gold = {
		Top = Color3.fromHex("#E9C68D"),
		Bottom = Color3.fromHex("#E4BD81"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = TextOnAccent,
	},
	Purple = {
		Top = Color3.fromHex("#71648B"),
		Bottom = Color3.fromHex("#68577D"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Blue = {
		Top = Color3.fromHex("#87C8CA"),
		Bottom = Color3.fromHex("#81C3C6"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = TextOnAccent,
	},
	Orange = {
		Top = Color3.fromHex("#A35732"),
		Bottom = Color3.fromHex("#A45731"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Red = {
		Top = Color3.fromHex("#A34C51"),
		Bottom = Color3.fromHex("#963F46"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Cyan = {
		Top = Color3.fromHex("#87C8CA"),
		Bottom = Color3.fromHex("#81C3C6"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = TextOnAccent,
	},
	DarkTab = {
		Top = Color3.fromHex("#1B273E"),
		Bottom = Color3.fromHex("#101828"),
		Stroke = AnimeTheme.Colors.Divider,
		TextColor = TextPrimary,
	},
	HoloEvolve = {
		Top = Color3.fromHex("#622898"),
		Bottom = Color3.fromHex("#EA5ABC"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
		IsHolo = true,
	},
	DisabledGrey = {
		Top = Color3.fromHex("#202B40"),
		Bottom = Color3.fromHex("#141C2B"),
		Stroke = AnimeTheme.Colors.MutedBorder,
		TextColor = Color3.fromHex("#A4BCC0"),
	},
} :: { [ButtonPresetName]: ButtonPresetVisual }

UITheme.AssetOverrides = {
	Icons = {} :: { [string]: string },
	Portraits = {} :: { [string]: string },
}

-- ============================================================================
-- REFERENCE VISUAL SYSTEM
-- Derived from the 23 screenshots in C:\Users\Windows\Downloads\anh1 (refs
-- 01-23). Rules, measured metrics and per-image citations: docs/UI_STYLE_BIBLE.md.
-- Legacy keys above are untouched for existing call sites.
-- ============================================================================

local Accent: { [string]: AccentSpec } = {
	Gold = {
		Base = Color3.fromHex("#E3BD82"),
		Light = Color3.fromHex("#F6DDA7"),
		Dark = Color3.fromHex("#976D41"),
		Glow = Color3.fromHex("#E3BD82"),
		Ink = Color3.fromHex("#141008"),
	},
	Cyan = {
		Base = Color3.fromHex("#7ACBC8"),
		Light = Color3.fromHex("#B2E0D9"),
		Dark = Color3.fromHex("#0E7FA6"),
		Glow = Color3.fromHex("#7ACBC8"),
		Ink = Color3.fromHex("#04171F"),
	},
	Teal = {
		Base = Color3.fromHex("#70C4B1"),
		Light = Color3.fromHex("#A8F5EA"),
		Dark = Color3.fromHex("#167A72"),
		Glow = Color3.fromHex("#70C4B1"),
		Ink = Color3.fromHex("#051C1A"),
	},
	Blue = {
		Base = Color3.fromHex("#659ECD"),
		Light = Color3.fromHex("#A9CCFF"),
		Dark = Color3.fromHex("#1646A5"),
		Glow = Color3.fromHex("#659ECD"),
		Ink = Color3.fromHex("#04122B"),
	},
	Purple = {
		Base = Color3.fromHex("#9A7BE8"),
		Light = Color3.fromHex("#CEC0FA"),
		Dark = Color3.fromHex("#513596"),
		Glow = Color3.fromHex("#9A7BE8"),
		Ink = Color3.fromHex("#110924"),
	},
	Magenta = {
		Base = Color3.fromHex("#FF4FA3"),
		Light = Color3.fromHex("#FFA5D2"),
		Dark = Color3.fromHex("#A9175B"),
		Glow = Color3.fromHex("#FF4FA3"),
		Ink = Color3.fromHex("#2A0517"),
	},
	Green = {
		Base = Color3.fromHex("#3EE06B"),
		Light = Color3.fromHex("#A5FFB9"),
		Dark = Color3.fromHex("#15803D"),
		Glow = Color3.fromHex("#3EE06B"),
		Ink = Color3.fromHex("#041A0C"),
	},
	Red = {
		Base = Color3.fromHex("#E35668"),
		Light = Color3.fromHex("#F7A3AE"),
		Dark = Color3.fromHex("#8C2132"),
		Glow = Color3.fromHex("#E35668"),
		Ink = Color3.fromHex("#24070C"),
	},
	Silver = {
		Base = Color3.fromHex("#D5DAE3"),
		Light = Color3.fromHex("#F4F6FA"),
		Dark = Color3.fromHex("#6B7280"),
		Glow = Color3.fromHex("#C9D0DC"),
		Ink = Color3.fromHex("#0C0D10"),
	},
	Bronze = {
		Base = Color3.fromHex("#D2A26A"),
		Light = Color3.fromHex("#F3D9B5"),
		Dark = Color3.fromHex("#7A4A1E"),
		Glow = Color3.fromHex("#D2A26A"),
		Ink = Color3.fromHex("#1E1206"),
	},
}

UITheme.Palette = {
	Portrait = VisualTheme.Portrait,
	UnitColors = VisualTheme.UnitColors,
	-- Obsidian layer stack, darkest (Void) to highest (CardHover). Ref 22 body,
	-- ref 08 group panel, ref 03 detail wells, ref 18 shell.
	Surfaces = {
		Void = Color3.fromHex("#08131C"),
		Shell = Color3.fromHex("#101E2A"),
		ShellTop = Color3.fromHex("#172C38"),
		Panel = Color3.fromHex("#142532"),
		PanelRaised = Color3.fromHex("#1C3340"),
		Card = Color3.fromHex("#1B303C"),
		CardHover = Color3.fromHex("#264350"),
		Inset = Color3.fromHex("#0C1923"),
		InsetDeep = Color3.fromHex("#09141C"),
		Slot = Color3.fromHex("#10202B"),
		Track = Color3.fromHex("#08131C"),
		Glass = Color3.fromHex("#142532"),
		Divider = Color3.fromHex("#2F4854"),
		Edge = Color3.fromHex("#4A6671"),
		Outline = Color3.fromHex("#08131C"),
		Scrim = Color3.fromHex("#000000"),
	} :: { [string]: Color3 },
	Text = {
		OnAccent = TextOnAccent,
		Primary = TextPrimary,
		Secondary = TextSecondary,
		Bright = TextBright,
		Muted = Color3.fromHex("#A4BCC0"),
		Faint = Color3.fromHex("#8DA5AE"),
		Ink = Color3.fromHex("#0C1923"),
		Gold = Color3.fromHex("#E9C181"),
		Cyan = Color3.fromHex("#8FD8D1"),
		Green = Color3.fromHex("#87D5B0"),
		Red = Color3.fromHex("#E99587"),
	} :: { [string]: Color3 },
	Accents = Accent,
	-- Rarity stroke/text tint observed in refs 01, 02, 03, 10, 11, 12.
	AccentByRarity = {
		Common = Accent.Silver,
		Uncommon = Accent.Green,
		Rare = Accent.Blue,
		Epic = Accent.Purple,
		Legendary = Accent.Gold,
		Mythical = Accent.Magenta,
		Secret = Accent.Red,
		Craft = Accent.Bronze,
	} :: { [string]: AccentSpec },
	-- 3D backdrop palette for the Inventory unit showcase room. Scene colors are
	-- art, not chrome, so they live apart from the obsidian ladder.
	Scene = {
		BackdropTop = Color3.fromHex("#090A0F"),
		BackdropMid = Color3.fromHex("#1C1A22"),
		BackdropLow = Color3.fromHex("#0D0D12"),
		Space = Color3.fromHex("#040712"),
		StarCore = Color3.fromHex("#FFFFFF"),
		NebulaHigh = Color3.fromHex("#D6EAFF"),
		NebulaMid = Color3.fromHex("#B8DBFF"),
		NebulaWarm = Color3.fromHex("#FFF3DC"),
		NebulaEmber = Color3.fromHex("#FFE0B5"),
		SkyDeep = Color3.fromHex("#1E3A8A"),
		SkyGlow = Color3.fromHex("#60A5FA"),
		Sun = Color3.fromHex("#DCEEFF"),
		WashViolet = Color3.fromHex("#8B6CF6"),
		HaloViolet = Color3.fromHex("#A78BFA"),
		Fog = Color3.fromHex("#050814"),
		KeyLight = Color3.fromHex("#FFF6EC"),
		FillLight = Color3.fromHex("#C4D2FF"),
		Ambient = Color3.fromHex("#62667C"),
		OutdoorAmbient = Color3.fromHex("#4C5268"),
		EmitterWarm = Color3.fromHex("#E0CEFF"),
		EmitterCool = Color3.fromHex("#A584FF"),
		AuraFallback = Color3.fromHex("#A855F7"),
	} :: { [string]: Color3 },
}

-- UIGradient recipes. Rotation 90 = top-to-bottom, 0 = left-to-right.
UITheme.Gradients = {
	Shell = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#172C38")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#101E2A")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#08131C")),
		}),
	},
	Panel = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#1C3340")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#142532")),
		}),
	},
	Card = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#264350")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#1B303C")),
		}),
	},
	Inset = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#0C1923")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#09141C")),
		}),
	},
	Glass = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#142532")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#101E2A")),
		}),
	},
	MetalDark = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#4A6671")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#2F4854")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#101828")),
		}),
	},
	MetalSilver = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#F4F6FA")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#C3CAD6")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#8A93A3")),
		}),
	},
	MetalGold = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#F6DDA7")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#E3BD82")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#976D41")),
		}),
	},
	-- CTA fills: light top edge to deep bottom, always with a 2px dark stroke.
	ButtonGold = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#E9C68D")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#E3BD82")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#E4BD81")),
		}),
		TextColor = TextOnAccent,
	},
	ButtonGreen = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#83CAA8")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#3F8F32")),
		}),
	},
	ButtonCyan = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#7FE6FF")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#1187C9")),
		}),
	},
	ButtonBlue = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#6FA8FF")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#1D4FD1")),
		}),
	},
	ButtonPurple = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#71648B")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#7B63C8")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#68577D")),
		}),
	},
	ButtonRed = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#A34C51")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#B24A5A")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#963F46")),
		}),
	},
	ButtonSilver = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#F5F7FB")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#9AA3B3")),
		}),
	},
	ButtonDark = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#2E303B")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#171820")),
		}),
	},
	ButtonSlate = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#283754")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#182236")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#101725")),
		}),
		TextColor = TextPrimary,
	},
	TabActiveStarRail = {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#F4E4BC")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#DFC282")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#B89652")),
		}),
		TextColor = TextOnAccent,
	},
	TabInactiveStarRail = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#1C2840")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#11192B")),
		}),
		TextColor = TextPrimary,
	},
	StarRailSheen = {
		Rotation = 22,
		Color = ColorSequence.new(Color3.fromHex("#FFFFFF"), Color3.fromHex("#FFFFFF")),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 1.00),
			NumberSequenceKeypoint.new(0.32, 1.00),
			NumberSequenceKeypoint.new(0.50, 0.80),
			NumberSequenceKeypoint.new(0.68, 1.00),
			NumberSequenceKeypoint.new(1.00, 1.00),
		}),
	},
	-- Header ribbons (refs 01, 03, 06, 10, 11, 12, 13, 22): 2-3 stops, angled
	-- tails are geometry, the gradient itself stays horizontal.
	RibbonGold = {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#A87442")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#A36C38")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#986333")),
		}),
	},
	RibbonTeal = {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#A8FFF1")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#0FB3BE")),
		}),
	},
	RibbonRed = {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#FF8A9C")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#C21F3B")),
		}),
	},
	RibbonBlue = {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#9CD4FF")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#1F6FE0")),
		}),
	},
	RibbonPurple = {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#DCC8FF")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#7B3FF2")),
		}),
	},
	RibbonIce = {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#DFF6FF")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#6FB6E8")),
		}),
	},
	-- Progress fills, light tip to saturated tail (refs 02, 07, 10, 11, 12).
	ProgressGold = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#A87442")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#C98A1E")),
		}),
	},
	ProgressCyan = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#B2E0D9")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#1B9BD6")),
		}),
	},
	ProgressGreen = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#A5FFB9")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#1E9E45")),
		}),
	},
	ProgressRed = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#FFA3A3")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#C41E35")),
		}),
	},
	ProgressPurple = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#D5C2FF")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#6D3BD6")),
		}),
	},
	-- Overlay recipes: bottom scrim for art windows (ref 04 banners, ref 02 hero),
	-- top bevel highlight for raised cards/buttons (refs 02, 22).
	-- Bottom-anchored art scrim: clear at the top so face/bust stay visible, dark at
	-- the bottom edge so the name plate reads (refs 04 banners, 02 hero, 01 cards).
	ScrimBottom = {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHex("#000000"), Color3.fromHex("#000000")),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 1.00),
			NumberSequenceKeypoint.new(0.45, 1.00),
			NumberSequenceKeypoint.new(1.00, 0.15),
		}),
	},
	BevelTop = {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHex("#FFFFFF"), Color3.fromHex("#FFFFFF")),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 0),
			NumberSequenceKeypoint.new(1.00, 0.9),
		}),
	},
	-- Star-field wash behind the Inventory showcase stage.
	Nebula = {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#D6EAFF")),
			ColorSequenceKeypoint.new(0.35, Color3.fromHex("#B8DBFF")),
			ColorSequenceKeypoint.new(0.70, Color3.fromHex("#FFF3DC")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#FFE0B5")),
		}),
	},
}

-- Stroke recipes. Geometry lives here; accent color comes from
-- Palette.Accents[name].Base. Gradient strokes need Color = white and a
-- UIGradient child on the UIStroke (engine supports this).
local accentStrokes: { [string]: { [string]: StrokePreset } } = {}
for accentName, accent in pairs(Accent) do
	accentStrokes[accentName] = {
		Edge = { Thickness = 2, Color = accent.Base, Transparency = 0 },
		Glow = { Thickness = 5, Color = accent.Glow, Transparency = 0.7 },
		GlowStrong = { Thickness = 7, Color = accent.Glow, Transparency = 0.5 },
	}
end

UITheme.StrokePresets = {
	Hairline = { Thickness = 1, Color = Color3.fromHex("#4A6671"), Transparency = 0.45 },
	Inset = { Thickness = 1.5, Color = Color3.fromHex("#2F4854"), Transparency = 0.15 },
	CardOutline = { Thickness = 2, Color = Color3.fromHex("#08131C"), Transparency = 0 },
	Heavy = { Thickness = 3, Color = Color3.fromHex("#08131C"), Transparency = 0 },
	Bevel = { Thickness = 1, Color = Color3.fromHex("#FFFFFF"), Transparency = 0.6 },
	TextOutline = { Thickness = 2.5, Color = Color3.fromHex("#08131C"), Transparency = 0 },
	GlowSoft = { Thickness = 5, Color = Color3.fromHex("#FFFFFF"), Transparency = 0.72 },
	GlowStrong = { Thickness = 7, Color = Color3.fromHex("#FFFFFF"), Transparency = 0.52 },
	GoldMetal = {
		Thickness = 2,
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = 0,
		GradientRotation = 90,
		Gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#F7E8C3")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#E3BD82")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#976D41")),
		}),
	},
	SilverMetal = {
		Thickness = 2,
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = 0,
		GradientRotation = 90,
		Gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#C3CAD6")),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#7C8494")),
		}),
	},
	ByAccent = accentStrokes,
}

-- Corner radii. Modal shell 16-18, cards 10-12, chips 8, pills full.
UITheme.Radii = {
	Modal = UDim.new(0, 18),
	Panel = UDim.new(0, 14),
	Card = UDim.new(0, 12),
	Row = UDim.new(0, 10),
	Button = UDim.new(0, 12),
	Slot = UDim.new(0, 10),
	Chip = UDim.new(0, 8),
	Pill = UDim.new(1, 0),
	-- Dot 3 Manga Hard Contrast: chamfer/9-slice geometry is sharp, never a pill.
	Sharp = UDim.new(0, 4),
}

-- Typography scale. Stroke = dark outline thickness in px (heavy outlines keep
-- text readable over art, refs 04, 18, 19, 20). Roblox has no letter-spacing;
-- uppercase micro copy is spaced with manual spaces in the string.
local Display = Enum.Font.GothamBlack
local Body = Enum.Font.GothamBold

UITheme.Typography = {
	Scale = {
		Display = { Font = Display, Size = 46, Stroke = 3.5, LineHeight = 1.00 } :: TypeStep,
		H1 = { Font = Display, Size = 34, Stroke = 3.0, LineHeight = 1.05 } :: TypeStep,
		H2 = { Font = Display, Size = 26, Stroke = 2.5, LineHeight = 1.10 } :: TypeStep,
		H3 = { Font = Display, Size = 20, Stroke = 2.0, LineHeight = 1.15 } :: TypeStep,
		Body = { Font = Body, Size = 16, Stroke = 1.25, LineHeight = 1.35 } :: TypeStep,
		Caption = { Font = Body, Size = 14, Stroke = 1.0, LineHeight = 1.25 } :: TypeStep,
		Micro = { Font = Body, Size = 12, Stroke = 1.0, LineHeight = 1.15 } :: TypeStep,
		Stat = { Font = Display, Size = 24, Stroke = 2.5, LineHeight = 1.00 } :: TypeStep,
		Price = { Font = Display, Size = 18, Stroke = 1.75, LineHeight = 1.00 } :: TypeStep,
	} :: { [string]: TypeStep },
}

-- Layout metrics at 1920x1080. Scale linearly by viewport width / 1920.
UITheme.Metrics = {
	HeaderHeight = 56,
	RibbonHeight = 52,
	TabHeight = 36,
	TabMinWidth = 96,
	RowHeight = 52,
	ButtonHeight = 44,
	ButtonHeightLarge = 52,
	PillHeight = 28,
	IconButton = 36,
	CloseButton = 52,
	SlotSize = 72,
	AvatarSize = 64,
	ScrollbarWidth = 6,
	ProgressThin = 8,
	ProgressThick = 14,
	StarSize = 14,
	PanelPadding = 16,
	ModalPadding = 22,
	CardPadding = 12,
	ContentInset = 10,
	CardGap = 10,
	ListGap = 8,
	GridGap = 10,
	SectionGap = 22,
	StrokeHairline = 1,
	StrokeBody = 1.5,
	StrokeStrong = 2,
	StrokeHeavy = 3,
}

-- Motion + light rules: one glowing element per view, glow follows the accent,
-- hover/press stay under 0.15s.
UITheme.Effects = {
	HoverBrightness = 1.08,
	PressBrightness = 0.94,
	HoverScale = 1.02,
	PressScale = 0.97,
	SelectedScale = 1.03,
	Glow = {
		Soft = { Thickness = 5, Transparency = 0.72 },
		Strong = { Thickness = 7, Transparency = 0.52 },
	},
	Bevel = { Thickness = 1, Transparency = 0.6, Color = Color3.fromHex("#FFFFFF") },
	Shadow = {
		Panel = {
			Offset = UDim2.fromOffset(0, 6),
			Color = Color3.fromHex("#000000"),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.00, 0),
				NumberSequenceKeypoint.new(1.00, 0.6),
			}),
		},
		Button = {
			Offset = UDim2.fromOffset(0, 3),
			Color = Color3.fromHex("#000000"),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.00, 0),
				NumberSequenceKeypoint.new(1.00, 0.55),
			}),
		},
	},
	-- Dot 3 Manga Hard Contrast: flat offset drop (no blur), the print/comic look.
	HardShadow = {
		Offset = UDim2.fromOffset(3, 4),
		Color = UITheme.Palette.Surfaces.Outline,
		Transparency = 0.15,
	},
	-- Dot 3: halftone wash rendered as ImageTransparency (0.86 = light manga dots).
	HalftoneAlpha = 0.86,
	Motion = {
		TabSwitch = 0.22,
		PanelFade = 0.20,
		Hover = 0.16,
		Leave = 0.18,
		Press = 0.08,
		Select = 0.18,
		Sheen = 2.4,
		EasingStyle = Enum.EasingStyle.Quint,
		EasingDirection = Enum.EasingDirection.Out,
	},
}

-- Bible §1.5: a feature card carries a wash of its accent, value stays dark.
-- `mix` is how much of the accent's dark stop goes into Surfaces.Card.
function UITheme.TintedSurface(accent: AccentSpec | Color3, mix: number?): Color3
	local dark = if typeof(accent) == "Color3" then accent else (accent :: AccentSpec).Dark
	return UITheme.Palette.Surfaces.Card:Lerp(dark, mix or 0.2)
end

-- Bible §2.3: active tabs/CTAs fill with the accent's light->dark ramp.
function UITheme.AccentGradient(accent: AccentSpec): GradientSpec
	return { Rotation = 90, Color = ColorSequence.new(accent.Light, accent.Dark) }
end

function UITheme.GetRarityVisual(rarity: string): RarityVisual
	return UITheme.RarityColors[rarity] or UITheme.RarityColors.Common
end

-- Bible §4.8: character names run a vertical gradient keyed to rarity. Primary on
-- top keeps the glyph edge bright, the accent anchors it to the rarity.
function UITheme.RarityNameGradient(rarity: string): GradientSpec
	if rarity == "Mythical" or rarity == "Craft" then
		return { Rotation = 90, Color = UITheme.RainbowSequence }
	end
	if rarity == "Secret" then
		local red = UITheme.Palette.Accents.Red
		return {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, red.Light),
				ColorSequenceKeypoint.new(0.45, red.Base),
				ColorSequenceKeypoint.new(1.00, red.Dark),
			}),
		}
	end
	local accent = UITheme.Palette.AccentByRarity[rarity] or UITheme.Palette.AccentByRarity.Common
	return {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, UITheme.Palette.Text.Primary),
			ColorSequenceKeypoint.new(0.45, accent.Light),
			ColorSequenceKeypoint.new(1.00, accent.Base),
		}),
	}
end

-- Bible §2.5: badge fills are a top accent tint falling into the deepest surface,
-- so the badge reads as a lit plate instead of a flat coloured rectangle.
function UITheme.TintedBandGradient(accent: AccentSpec, mix: number?): GradientSpec
	return {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, UITheme.TintedSurface(accent, mix)),
			ColorSequenceKeypoint.new(1.00, UITheme.Palette.Surfaces.InsetDeep),
		}),
	}
end

return UITheme
