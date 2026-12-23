--!strict

local AnimeTheme = require(script.Parent.AnimeTheme)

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

local UITheme = {}

UITheme.Fonts = {
	Primary = Enum.Font.BuilderSansExtraBold,
	Secondary = Enum.Font.BuilderSansBold,
}

UITheme.Stroke = {
	TextDark = AnimeTheme.Colors.StrokeBlack,
	BodyThickness = 2.0,
	SmallThickness = 1.6,
	HeaderThickness = 2.2,
	TitleBannerBrown = AnimeTheme.Colors.StrokeBlack,
}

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
	ProgressPartEnd = Color3.fromHex("#FACC15"),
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
		Top = Color3.fromHex("#49983B"),
		Bottom = Color3.fromHex("#6FED57"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Gold = {
		Top = Color3.fromHex("#DEAF3A"),
		Bottom = Color3.fromHex("#F7EF6C"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Purple = {
		Top = Color3.fromHex("#622898"),
		Bottom = Color3.fromHex("#964FD2"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Blue = {
		Top = Color3.fromHex("#0E6BFF"),
		Bottom = Color3.fromHex("#5CE1FF"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Orange = {
		Top = Color3.fromHex("#B36023"),
		Bottom = Color3.fromHex("#EE9A3B"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Red = {
		Top = Color3.fromHex("#912433"),
		Bottom = Color3.fromHex("#D5344A"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Cyan = {
		Top = Color3.fromHex("#0E6BFF"),
		Bottom = Color3.fromHex("#5CE1FF"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	DarkTab = {
		Top = Color3.fromHex("#181822"),
		Bottom = Color3.fromHex("#111118"),
		Stroke = Color3.fromHex("#2D2D3A"),
		TextColor = Color3.fromRGB(203, 213, 225),
	},
	HoloEvolve = {
		Top = Color3.fromHex("#622898"),
		Bottom = Color3.fromHex("#EA5ABC"),
		Stroke = Color3.fromHex("#080A10"),
		TextColor = Color3.fromRGB(255, 255, 255),
		IsHolo = true,
	},
	DisabledGrey = {
		Top = Color3.fromHex("#262830"),
		Bottom = Color3.fromHex("#1A1C24"),
		Stroke = Color3.fromHex("#3F3F46"),
		TextColor = Color3.fromRGB(160, 168, 184),
	},
} :: { [ButtonPresetName]: ButtonPresetVisual }

UITheme.AssetOverrides = {
	Icons = {} :: { [string]: string },
	Portraits = {} :: { [string]: string },
}

function UITheme.GetRarityVisual(rarity: string): RarityVisual
	return UITheme.RarityColors[rarity] or UITheme.RarityColors.Common
end

return UITheme

