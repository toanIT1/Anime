--!strict

export type GlowThemeName = "Units" | "Store" | "Index" | "Achievements" | "Settings" | "Station"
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

-- 2.1 Simulator Fonts & Mandatory Dark Stroke Constants
UITheme.Fonts = {
	Primary = Enum.Font.FredokaOne,
	Secondary = Enum.Font.GothamBold,
}

UITheme.Stroke = {
	TextDark = Color3.fromRGB(12, 15, 24),       -- #0C0F18
	BodyThickness = 2.2,
	SmallThickness = 1.7,
	HeaderThickness = 3.5,
	TitleBannerBrown = Color3.fromRGB(48, 22, 6),
}

-- 2.2 Exact Palette From the 4 Reference Mockups
UITheme.Colors = {
	ModalBody = Color3.fromRGB(28, 34, 48),       -- #1C2230
	ModalInnerDark = Color3.fromRGB(17, 24, 39),  -- #111827
	RecessedPanel = Color3.fromRGB(20, 25, 36),   -- #141924
	RecessedBorder = Color3.fromRGB(45, 55, 76),
	CardSurface = Color3.fromRGB(35, 42, 59),     -- #232A3B
	EmptySlot = Color3.fromRGB(30, 36, 51),       -- #1E2433
	CapsuleBg = Color3.fromRGB(27, 34, 50),       -- #1B2232
	CapsuleBgDark = Color3.fromRGB(18, 23, 35),
	TextWhite = Color3.fromRGB(255, 255, 255),
	TextMuted = Color3.fromRGB(148, 163, 184),    -- #94A3B8
	TextGold = Color3.fromRGB(253, 224, 71),      -- #FDE047
	TextGoldWarm = Color3.fromRGB(251, 191, 36),  -- #FBBF24
	ActiveCyanUnderline = Color3.fromRGB(0, 229, 255), -- #00E5FF
	SilhouetteBlack = Color3.fromRGB(10, 12, 18),
	LockedBorder = Color3.fromRGB(55, 65, 81),    -- #374151

	StatHPStart = Color3.fromRGB(34, 197, 94),    -- #22C55E
	StatHPEnd = Color3.fromRGB(74, 222, 128),     -- #4ADE80
	StatDMGStart = Color3.fromRGB(239, 68, 68),   -- #EF4444
	StatDMGEnd = Color3.fromRGB(251, 146, 60),    -- #FB923C
	StatSPDStart = Color3.fromRGB(6, 182, 212),   -- #06B6D4
	StatSPDEnd = Color3.fromRGB(56, 189, 248),    -- #38BDF8

	ProgressDoneStart = Color3.fromRGB(74, 222, 128),  -- #4ADE80
	ProgressDoneEnd = Color3.fromRGB(34, 211, 238),    -- #22D3EE
	ProgressPartStart = Color3.fromRGB(251, 113, 133), -- #FB7185
	ProgressPartEnd = Color3.fromRGB(250, 204, 21),    -- #FACC15
}

UITheme.Corners = {
	Modal = UDim.new(0, 18),
	Recessed = UDim.new(0, 14),
	RowCard = UDim.new(0, 12),
	UnitCard = UDim.new(0, 10),
	Button = UDim.new(0, 10),
	Pill = UDim.new(1, 0),
}

UITheme.WindowGlows = {
	Units = Color3.fromRGB(217, 154, 58),         -- #D99A3A Warm Bronze Gold
	Store = Color3.fromRGB(52, 211, 153),         -- #34D399 Emerald
	Index = Color3.fromRGB(168, 85, 247),         -- #A855F7 Neon Purple
	Achievements = Color3.fromRGB(234, 179, 8),   -- #EAB308 Royal Gold
	Settings = Color3.fromRGB(203, 213, 225),     -- #CBD5E1 Steel Silver
	Station = Color3.fromRGB(56, 189, 248),       -- #38BDF8 Sky Neon
}

UITheme.Medallions = {
	Units = {
		Outer = Color3.fromRGB(34, 211, 238),
		Top = Color3.fromRGB(34, 211, 238),
		Bottom = Color3.fromRGB(3, 105, 161),
	},
	Store = {
		Outer = Color3.fromRGB(52, 211, 153),
		Top = Color3.fromRGB(52, 211, 153),
		Bottom = Color3.fromRGB(4, 120, 87),
	},
	Index = {
		Outer = Color3.fromRGB(192, 132, 252),
		Top = Color3.fromRGB(192, 132, 252),
		Bottom = Color3.fromRGB(107, 33, 168),
	},
	Achievements = {
		Outer = Color3.fromRGB(251, 191, 36),
		Top = Color3.fromRGB(251, 191, 36),
		Bottom = Color3.fromRGB(146, 64, 14),
	},
	Settings = {
		Outer = Color3.fromRGB(203, 213, 225),
		Top = Color3.fromRGB(203, 213, 225),
		Bottom = Color3.fromRGB(71, 85, 105),
	},
}

UITheme.RarityColors = {
	Common = {
		Stroke = Color3.fromRGB(156, 163, 175),
		BgTop = Color3.fromRGB(39, 46, 63),
		BgBottom = Color3.fromRGB(55, 65, 81),
		TextColor = Color3.fromRGB(209, 213, 219),
		Stars = 1,
		IsRainbow = false,
	},
	Uncommon = {
		Stroke = Color3.fromRGB(34, 197, 94),
		BgTop = Color3.fromRGB(20, 83, 45),
		BgBottom = Color3.fromRGB(22, 101, 52),
		TextColor = Color3.fromRGB(74, 222, 128),
		Stars = 2,
		IsRainbow = false,
	},
	Rare = {
		Stroke = Color3.fromRGB(59, 130, 246),
		BgTop = Color3.fromRGB(30, 58, 138),
		BgBottom = Color3.fromRGB(29, 78, 216),
		TextColor = Color3.fromRGB(96, 165, 250),
		Stars = 3,
		IsRainbow = false,
	},
	Epic = {
		Stroke = Color3.fromRGB(168, 85, 247),
		BgTop = Color3.fromRGB(76, 29, 149),
		BgBottom = Color3.fromRGB(109, 40, 217),
		TextColor = Color3.fromRGB(216, 180, 254),
		Stars = 4,
		IsRainbow = false,
	},
	Legendary = {
		Stroke = Color3.fromRGB(250, 204, 21),
		BgTop = Color3.fromRGB(113, 63, 18),
		BgBottom = Color3.fromRGB(202, 138, 4),
		TextColor = Color3.fromRGB(253, 224, 71),
		Stars = 5,
		IsRainbow = false,
	},
	Mythical = {
		Stroke = Color3.fromRGB(239, 68, 68),
		BgTop = Color3.fromRGB(127, 29, 29),
		BgBottom = Color3.fromRGB(220, 38, 38),
		TextColor = Color3.fromRGB(252, 165, 165),
		Stars = 5,
		IsRainbow = false,
	},
	Secret = {
		Stroke = Color3.fromRGB(34, 211, 238),
		BgTop = Color3.fromRGB(30, 27, 75),
		BgBottom = Color3.fromRGB(126, 34, 206),
		TextColor = Color3.fromRGB(103, 232, 249),
		Stars = 5,
		IsRainbow = true,
	},
	Craft = {
		Stroke = Color3.fromRGB(56, 189, 248),
		BgTop = Color3.fromRGB(12, 74, 110),
		BgBottom = Color3.fromRGB(180, 83, 9),
		TextColor = Color3.fromRGB(125, 211, 252),
		Stars = 5,
		IsRainbow = true,
	},
} :: { [string]: RarityVisual }

UITheme.RainbowSequence = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(34, 211, 238)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(168, 85, 247)),
	ColorSequenceKeypoint.new(0.66, Color3.fromRGB(250, 204, 21)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(239, 68, 68)),
})

UITheme.HoloSSequence = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(34, 211, 238)),
	ColorSequenceKeypoint.new(0.50, Color3.fromRGB(240, 249, 255)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(244, 114, 182)),
})

UITheme.HoloEvolveSequence = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(34, 211, 238)),
	ColorSequenceKeypoint.new(0.50, Color3.fromRGB(59, 130, 246)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(239, 68, 68)),
})

UITheme.PotentialColors = {
	D = Color3.fromRGB(156, 163, 175),
	C = Color3.fromRGB(74, 222, 128),
	B = Color3.fromRGB(56, 189, 248),
	A = Color3.fromRGB(192, 132, 252),
	S = Color3.fromRGB(103, 232, 249),
} :: { [string]: Color3 }

UITheme.ButtonPresets = {
	Green = {
		Top = Color3.fromRGB(74, 222, 128),
		Bottom = Color3.fromRGB(21, 128, 61),
		Stroke = Color3.fromRGB(10, 46, 22),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Gold = {
		Top = Color3.fromRGB(253, 224, 71),
		Bottom = Color3.fromRGB(217, 119, 6),
		Stroke = Color3.fromRGB(69, 26, 3),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Purple = {
		Top = Color3.fromRGB(192, 132, 252),
		Bottom = Color3.fromRGB(109, 40, 217),
		Stroke = Color3.fromRGB(46, 16, 101),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Blue = {
		Top = Color3.fromRGB(56, 189, 248),
		Bottom = Color3.fromRGB(3, 105, 161),
		Stroke = Color3.fromRGB(12, 42, 76),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Orange = {
		Top = Color3.fromRGB(251, 146, 60),
		Bottom = Color3.fromRGB(194, 65, 12),
		Stroke = Color3.fromRGB(67, 20, 7),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Red = {
		Top = Color3.fromRGB(248, 113, 113),
		Bottom = Color3.fromRGB(185, 28, 28),
		Stroke = Color3.fromRGB(69, 10, 10),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	Cyan = {
		Top = Color3.fromRGB(34, 211, 238),
		Bottom = Color3.fromRGB(14, 116, 144),
		Stroke = Color3.fromRGB(8, 51, 68),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	DarkTab = {
		Top = Color3.fromRGB(36, 46, 66),
		Bottom = Color3.fromRGB(24, 31, 46),
		Stroke = Color3.fromRGB(62, 76, 104),
		TextColor = Color3.fromRGB(203, 213, 225),
	},
	HoloEvolve = {
		Top = Color3.fromRGB(255, 255, 255),
		Bottom = Color3.fromRGB(220, 238, 255),
		Stroke = Color3.fromRGB(14, 116, 144),
		TextColor = Color3.fromRGB(255, 255, 255),
		IsHolo = true,
	},
	DisabledGrey = {
		Top = Color3.fromRGB(148, 163, 184),
		Bottom = Color3.fromRGB(71, 85, 105),
		Stroke = Color3.fromRGB(30, 41, 59),
		TextColor = Color3.fromRGB(226, 232, 240),
	},
} :: { [ButtonPresetName]: ButtonPresetVisual }

-- Principle #3: Zero fake rbxassetid://! Optional overrides table for future real PNG swaps.
UITheme.AssetOverrides = {
	Icons = {} :: { [string]: string },
	Portraits = {} :: { [string]: string },
}

function UITheme.GetRarityVisual(rarity: string): RarityVisual
	return UITheme.RarityColors[rarity] or UITheme.RarityColors.Common
end

return UITheme
