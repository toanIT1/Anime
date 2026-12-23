--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local UITheme = require(script.Parent.UITheme)

export type HairStyle =
	"Bald"
	| "GokuSideSpikes"
	| "VegetaFlameUp"
	| "TrunksCenterPart"
	| "GohanSweptBang"
	| "GohanBeastTall"
	| "YamchaWildMedium"
	| "BrolyWildMane"
	| "StrawHatMessy"
	| "LuffyNikaCloud"
	| "ZoroMossSpikes"
	| "ZoroBandana"
	| "ShanksPartedWavy"
	| "LawSpottedHat"
	| "KaidoHornsMane"
	| "UsoppCurlyGoggles"
	| "ChopperPinkHat"
	| "NamiLongWavy"
	| "SanjiBlondeSide"
	| "RogerCaptainHat"
	| "GojoWhiteSpikes"
	| "SukunaSweptSpikes"
	| "YujiPinkUndercut"
	| "MegumiUrchinSpikes"
	| "YutaMessyParted"
	| "NanamiBlondePart"
	| "NobaraBob"
	| "MiwaStraightBlue"
	| "PandaHead"
	| "TojiStraightBangs"

export type OutfitStyle =
	"GiOrangeBlue"
	| "GiInvertedBlue"
	| "GiPurpleDemon"
	| "GiBlueTornUI"
	| "GiGreenShoulder"
	| "SaiyanArmor"
	| "SaiyanArmorEgo"
	| "CapsuleJacket"
	| "PiccoloCape"
	| "BrolyPeltChest"
	| "LuffyOpenRed"
	| "LuffyNikaWhite"
	| "ZoroCoatSash"
	| "PirateCloakOpen"
	| "LawHoodie"
	| "KaidoFurs"
	| "SanjiBlackSuit"
	| "NamiHalter"
	| "UsoppOveralls"
	| "ChopperOutfit"
	| "JujutsuDark"
	| "JujutsuRedHood"
	| "JujutsuWhite"
	| "JujutsuTeacher"
	| "NanamiTanSuit"
	| "SukunaKimono"
	| "PandaTorso"
	| "TojiTightShirt"

export type BackAccessory =
	"None"
	| "TrunksSword"
	| "ZoroThreeSwords"
	| "LawKikoku"
	| "ShanksGryphon"
	| "KaidoKanabo"
	| "NamiClimaTact"
	| "YutaKatana"
	| "MiwaKatana"
	| "NanamiCleaver"
	| "RogerAceCutlass"
	| "TojiWormSpear"
	| "ShadowHalo"
	| "RikaHalo"

export type FaceFeature =
	"None"
	| "KrillinDots"
	| "TienThirdEye"
	| "YamchaScars"
	| "PiccoloFeatures"
	| "LuffyEyeScar"
	| "ZoroEyeScar"
	| "ShanksTripleScar"
	| "UsoppLongNoseGoggles"
	| "ChopperReindeer"
	| "SanjiSwirlBrow"
	| "GojoBlindfold"
	| "GojoSixEyes"
	| "SukunaMarkings"
	| "SukunaHeianMask"
	| "YujiCheekSlits"
	| "NanamiSunglasses"
	| "PandaFace"
	| "TojiLipScar"
	| "VegitoPotara"

export type UnitVisualSpec = {
	SkinColor: Color3,
	HairColor: Color3,
	HairNeon: boolean?,
	EyeColor: Color3,
	EyeNeon: boolean?,
	OutfitPrimary: Color3,
	OutfitAccent: Color3,
	PantsColor: Color3,
	HairStyle: HairStyle,
	OutfitStyle: OutfitStyle,
	BackAccessory: BackAccessory,
	FaceFeature: FaceFeature,
	BodyScale: number?,
	FramingYOffset: number?,
	FramingDistMult: number?,
	FierceBrows: boolean?,
	HasGrin: boolean?,
	BrowColor: Color3?,
}

local PortraitAndIconRenderer = {}

local MANAGED_ATTR = "_PortraitRendererManaged"
local RENDER_KEY_ATTR = "_PortraitRendererKey"
local SKIN_DEFAULT = Color3.fromRGB(255, 218, 186)
local SKIN_TAN = Color3.fromRGB(234, 188, 146)
local OUTLINE_DARK = Color3.fromRGB(16, 20, 30)

local cachedFullTemplates: { [string]: Model } = {}
local cachedBustTemplates: { [string]: Model } = {}
local cachedAssetFullTemplates: { [string]: Model } = {}
local cachedAssetBustTemplates: { [string]: Model } = {}
local cachedIconTemplates: { [string]: Model } = {}

local activeInspectors: { [ViewportFrame]: RBXScriptConnection } = {}
local isInitialized = false
local isStarted = false

-- ============================================================================
-- 1. ALL 45 CHARACTER VISUAL SPECS (DRAGON BALL, ONE PIECE, JUJUTSU KAISEN)
-- ============================================================================
local UNIT_VISUAL_SPECS: { [string]: UnitVisualSpec } = {
	-- ---------------- MAP 1: DRAGON BALL ----------------
	DB_Krillin = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(24, 24, 30),
		EyeColor = Color3.fromRGB(28, 32, 42),
		OutfitPrimary = Color3.fromRGB(238, 114, 36),
		OutfitAccent = Color3.fromRGB(36, 72, 168),
		PantsColor = Color3.fromRGB(238, 114, 36),
		HairStyle = "Bald",
		OutfitStyle = "GiOrangeBlue",
		BackAccessory = "None",
		FaceFeature = "KrillinDots",
		FierceBrows = false,
	},
	DB_Yamcha = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(22, 24, 32),
		EyeColor = Color3.fromRGB(24, 28, 38),
		OutfitPrimary = Color3.fromRGB(234, 102, 42),
		OutfitAccent = Color3.fromRGB(48, 86, 178),
		PantsColor = Color3.fromRGB(234, 102, 42),
		HairStyle = "YamchaWildMedium",
		OutfitStyle = "GiOrangeBlue",
		BackAccessory = "None",
		FaceFeature = "YamchaScars",
		FierceBrows = true,
	},
	DB_Tien = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(22, 24, 32),
		EyeColor = Color3.fromRGB(24, 28, 38),
		OutfitPrimary = Color3.fromRGB(64, 152, 92),
		OutfitAccent = Color3.fromRGB(240, 204, 88),
		PantsColor = Color3.fromRGB(48, 128, 76),
		HairStyle = "Bald",
		OutfitStyle = "GiGreenShoulder",
		BackAccessory = "None",
		FaceFeature = "TienThirdEye",
		FierceBrows = true,
	},
	DB_Piccolo = {
		SkinColor = Color3.fromRGB(92, 186, 98),
		HairColor = Color3.fromRGB(92, 186, 98),
		EyeColor = Color3.fromRGB(24, 24, 30),
		OutfitPrimary = Color3.fromRGB(242, 245, 250),
		OutfitAccent = Color3.fromRGB(122, 68, 178),
		PantsColor = Color3.fromRGB(122, 68, 178),
		HairStyle = "Bald",
		OutfitStyle = "PiccoloCape",
		BackAccessory = "None",
		FaceFeature = "PiccoloFeatures",
		FramingYOffset = 0.08,
		FierceBrows = true,
	},
	DB_Gohan = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(22, 24, 34),
		EyeColor = Color3.fromRGB(24, 28, 38),
		OutfitPrimary = Color3.fromRGB(98, 56, 168),
		OutfitAccent = Color3.fromRGB(220, 48, 62),
		PantsColor = Color3.fromRGB(98, 56, 168),
		HairStyle = "GohanSweptBang",
		OutfitStyle = "GiPurpleDemon",
		BackAccessory = "None",
		FaceFeature = "None",
		FierceBrows = true,
	},
	DB_Gohan_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(232, 238, 248),
		EyeColor = Color3.fromRGB(239, 54, 82),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(88, 50, 154),
		OutfitAccent = Color3.fromRGB(224, 52, 68),
		PantsColor = Color3.fromRGB(88, 50, 154),
		HairStyle = "GohanBeastTall",
		OutfitStyle = "GiPurpleDemon",
		BackAccessory = "None",
		FaceFeature = "None",
		FramingYOffset = 0.24,
		FramingDistMult = 1.12,
		FierceBrows = true,
	},
	DB_Trunks = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(186, 152, 238),
		EyeColor = Color3.fromRGB(56, 138, 224),
		OutfitPrimary = Color3.fromRGB(68, 114, 198),
		OutfitAccent = Color3.fromRGB(32, 36, 48),
		PantsColor = Color3.fromRGB(40, 44, 58),
		HairStyle = "TrunksCenterPart",
		OutfitStyle = "CapsuleJacket",
		BackAccessory = "TrunksSword",
		FaceFeature = "None",
		FierceBrows = true,
	},
	DB_Trunks_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(255, 226, 72),
		HairNeon = true,
		EyeColor = Color3.fromRGB(72, 212, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(78, 132, 220),
		OutfitAccent = Color3.fromRGB(255, 224, 96),
		PantsColor = Color3.fromRGB(40, 44, 58),
		HairStyle = "VegetaFlameUp",
		OutfitStyle = "CapsuleJacket",
		BackAccessory = "TrunksSword",
		FaceFeature = "None",
		FramingYOffset = 0.16,
		FramingDistMult = 1.08,
		FierceBrows = true,
	},
	DB_Vegeta = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(20, 22, 30),
		EyeColor = Color3.fromRGB(24, 28, 38),
		OutfitPrimary = Color3.fromRGB(244, 246, 252),
		OutfitAccent = Color3.fromRGB(38, 76, 178),
		PantsColor = Color3.fromRGB(38, 76, 178),
		HairStyle = "VegetaFlameUp",
		OutfitStyle = "SaiyanArmor",
		BackAccessory = "None",
		FaceFeature = "None",
		FramingYOffset = 0.18,
		FramingDistMult = 1.08,
		FierceBrows = true,
	},
	DB_Vegeta_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(154, 62, 224),
		HairNeon = true,
		EyeColor = Color3.fromRGB(216, 108, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(54, 42, 92),
		OutfitAccent = Color3.fromRGB(250, 198, 68),
		PantsColor = Color3.fromRGB(36, 32, 62),
		HairStyle = "VegetaFlameUp",
		OutfitStyle = "SaiyanArmorEgo",
		BackAccessory = "None",
		FaceFeature = "None",
		FramingYOffset = 0.18,
		FramingDistMult = 1.08,
		FierceBrows = true,
	},
	DB_Goku = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(20, 22, 30),
		EyeColor = Color3.fromRGB(24, 28, 38),
		OutfitPrimary = Color3.fromRGB(238, 114, 36),
		OutfitAccent = Color3.fromRGB(32, 68, 168),
		PantsColor = Color3.fromRGB(238, 114, 36),
		HairStyle = "GokuSideSpikes",
		OutfitStyle = "GiOrangeBlue",
		BackAccessory = "None",
		FaceFeature = "None",
		FramingDistMult = 1.06,
		FierceBrows = true,
	},
	DB_Goku_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(224, 236, 252),
		HairNeon = true,
		EyeColor = Color3.fromRGB(186, 230, 253),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(32, 62, 138),
		OutfitAccent = Color3.fromRGB(238, 114, 36),
		PantsColor = Color3.fromRGB(238, 114, 36),
		HairStyle = "GokuSideSpikes",
		OutfitStyle = "GiBlueTornUI",
		BackAccessory = "None",
		FaceFeature = "None",
		FramingDistMult = 1.06,
		FierceBrows = true,
	},
	DB_Broly = {
		SkinColor = SKIN_TAN,
		HairColor = Color3.fromRGB(22, 24, 32),
		EyeColor = Color3.fromRGB(32, 36, 46),
		OutfitPrimary = Color3.fromRGB(48, 168, 72),
		OutfitAccent = Color3.fromRGB(108, 62, 164),
		PantsColor = Color3.fromRGB(82, 48, 128),
		HairStyle = "BrolyWildMane",
		OutfitStyle = "BrolyPeltChest",
		BackAccessory = "None",
		FaceFeature = "None",
		BodyScale = 1.14,
		FramingYOffset = 0.14,
		FramingDistMult = 1.16,
		FierceBrows = true,
	},
	DB_Broly_Evo = {
		SkinColor = SKIN_TAN,
		HairColor = Color3.fromRGB(110, 245, 118),
		HairNeon = true,
		EyeColor = Color3.fromRGB(240, 255, 240),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(58, 224, 88),
		OutfitAccent = Color3.fromRGB(235, 255, 118),
		PantsColor = Color3.fromRGB(122, 52, 178),
		HairStyle = "BrolyWildMane",
		OutfitStyle = "BrolyPeltChest",
		BackAccessory = "None",
		FaceFeature = "None",
		BodyScale = 1.16,
		FramingYOffset = 0.16,
		FramingDistMult = 1.18,
		FierceBrows = true,
	},
	DB_Vegito_Craft = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(48, 186, 255),
		HairNeon = true,
		EyeColor = Color3.fromRGB(96, 224, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(34, 72, 182),
		OutfitAccent = Color3.fromRGB(238, 118, 36),
		PantsColor = Color3.fromRGB(34, 72, 182),
		HairStyle = "VegetaFlameUp",
		OutfitStyle = "GiInvertedBlue",
		BackAccessory = "None",
		FaceFeature = "VegitoPotara",
		BodyScale = 1.08,
		FramingYOffset = 0.16,
		FramingDistMult = 1.12,
		FierceBrows = true,
	},

	-- ---------------- MAP 2: ONE PIECE ----------------
	OP_Usopp = {
		SkinColor = SKIN_TAN,
		HairColor = Color3.fromRGB(24, 24, 30),
		EyeColor = Color3.fromRGB(28, 32, 42),
		OutfitPrimary = Color3.fromRGB(146, 118, 72),
		OutfitAccent = Color3.fromRGB(78, 138, 76),
		PantsColor = Color3.fromRGB(116, 86, 52),
		HairStyle = "UsoppCurlyGoggles",
		OutfitStyle = "UsoppOveralls",
		BackAccessory = "None",
		FaceFeature = "UsoppLongNoseGoggles",
		FierceBrows = false,
		HasGrin = true,
	},
	OP_Chopper = {
		SkinColor = Color3.fromRGB(186, 138, 92),
		HairColor = Color3.fromRGB(238, 124, 166),
		EyeColor = Color3.fromRGB(24, 26, 36),
		OutfitPrimary = Color3.fromRGB(238, 124, 166),
		OutfitAccent = Color3.fromRGB(110, 198, 255),
		PantsColor = Color3.fromRGB(132, 42, 48),
		HairStyle = "ChopperPinkHat",
		OutfitStyle = "ChopperOutfit",
		BackAccessory = "None",
		FaceFeature = "ChopperReindeer",
		FramingYOffset = 0.12,
		FramingDistMult = 1.08,
		FierceBrows = false,
	},
	OP_Nami = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(245, 138, 52),
		EyeColor = Color3.fromRGB(120, 74, 42),
		OutfitPrimary = Color3.fromRGB(56, 168, 224),
		OutfitAccent = Color3.fromRGB(245, 248, 255),
		PantsColor = Color3.fromRGB(48, 86, 168),
		HairStyle = "NamiLongWavy",
		OutfitStyle = "NamiHalter",
		BackAccessory = "NamiClimaTact",
		FaceFeature = "None",
		FierceBrows = false,
		HasGrin = true,
	},
	OP_Sanji = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(245, 212, 78),
		EyeColor = Color3.fromRGB(42, 86, 152),
		OutfitPrimary = Color3.fromRGB(34, 38, 52),
		OutfitAccent = Color3.fromRGB(110, 178, 245),
		PantsColor = Color3.fromRGB(26, 30, 42),
		HairStyle = "SanjiBlondeSide",
		OutfitStyle = "SanjiBlackSuit",
		BackAccessory = "None",
		FaceFeature = "SanjiSwirlBrow",
		FierceBrows = true,
		BrowColor = Color3.fromRGB(204, 168, 48),
	},
	OP_Law = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(24, 28, 38),
		EyeColor = Color3.fromRGB(235, 196, 56),
		OutfitPrimary = Color3.fromRGB(232, 198, 58),
		OutfitAccent = Color3.fromRGB(32, 36, 48),
		PantsColor = Color3.fromRGB(36, 62, 118),
		HairStyle = "LawSpottedHat",
		OutfitStyle = "LawHoodie",
		BackAccessory = "LawKikoku",
		FaceFeature = "None",
		FramingYOffset = 0.08,
		FramingDistMult = 1.04,
		FierceBrows = true,
	},
	OP_Law_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(24, 28, 38),
		EyeColor = Color3.fromRGB(92, 232, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(32, 34, 48),
		OutfitAccent = Color3.fromRGB(242, 206, 64),
		PantsColor = Color3.fromRGB(30, 48, 98),
		HairStyle = "LawSpottedHat",
		OutfitStyle = "LawHoodie",
		BackAccessory = "LawKikoku",
		FaceFeature = "None",
		FramingYOffset = 0.08,
		FramingDistMult = 1.05,
		FierceBrows = true,
	},
	OP_Zoro = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(64, 178, 86),
		EyeColor = Color3.fromRGB(36, 42, 54),
		OutfitPrimary = Color3.fromRGB(36, 118, 62),
		OutfitAccent = Color3.fromRGB(168, 42, 56),
		PantsColor = Color3.fromRGB(28, 36, 42),
		HairStyle = "ZoroMossSpikes",
		OutfitStyle = "ZoroCoatSash",
		BackAccessory = "ZoroThreeSwords",
		FaceFeature = "ZoroEyeScar",
		FierceBrows = true,
	},
	OP_Zoro_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(34, 42, 40),
		EyeColor = Color3.fromRGB(92, 248, 128),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(26, 86, 48),
		OutfitAccent = Color3.fromRGB(186, 72, 245),
		PantsColor = Color3.fromRGB(24, 28, 34),
		HairStyle = "ZoroBandana",
		OutfitStyle = "ZoroCoatSash",
		BackAccessory = "ZoroThreeSwords",
		FaceFeature = "ZoroEyeScar",
		FierceBrows = true,
	},
	OP_Shanks = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(198, 42, 52),
		EyeColor = Color3.fromRGB(32, 36, 48),
		OutfitPrimary = Color3.fromRGB(24, 28, 38),
		OutfitAccent = Color3.fromRGB(240, 242, 248),
		PantsColor = Color3.fromRGB(68, 56, 44),
		HairStyle = "ShanksPartedWavy",
		OutfitStyle = "PirateCloakOpen",
		BackAccessory = "ShanksGryphon",
		FaceFeature = "ShanksTripleScar",
		FierceBrows = true,
	},
	OP_Shanks_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(224, 34, 44),
		EyeColor = Color3.fromRGB(255, 68, 78),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(20, 22, 32),
		OutfitAccent = Color3.fromRGB(250, 204, 72),
		PantsColor = Color3.fromRGB(54, 42, 36),
		HairStyle = "ShanksPartedWavy",
		OutfitStyle = "PirateCloakOpen",
		BackAccessory = "ShanksGryphon",
		FaceFeature = "ShanksTripleScar",
		FierceBrows = true,
	},
	OP_Luffy = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(20, 22, 30),
		EyeColor = Color3.fromRGB(24, 26, 34),
		OutfitPrimary = Color3.fromRGB(228, 48, 48),
		OutfitAccent = Color3.fromRGB(250, 204, 62),
		PantsColor = Color3.fromRGB(48, 92, 186),
		HairStyle = "StrawHatMessy",
		OutfitStyle = "LuffyOpenRed",
		BackAccessory = "None",
		FaceFeature = "LuffyEyeScar",
		FramingYOffset = 0.08,
		FramingDistMult = 1.08,
		FierceBrows = false,
		HasGrin = true,
	},
	OP_Luffy_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(248, 248, 255),
		HairNeon = true,
		EyeColor = Color3.fromRGB(244, 72, 118),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(244, 246, 252),
		OutfitAccent = Color3.fromRGB(168, 92, 224),
		PantsColor = Color3.fromRGB(244, 246, 252),
		HairStyle = "LuffyNikaCloud",
		OutfitStyle = "LuffyNikaWhite",
		BackAccessory = "None",
		FaceFeature = "LuffyEyeScar",
		FramingYOffset = 0.14,
		FramingDistMult = 1.12,
		FierceBrows = false,
		HasGrin = true,
	},
	OP_Kaido = {
		SkinColor = Color3.fromRGB(214, 168, 146),
		HairColor = Color3.fromRGB(24, 26, 34),
		EyeColor = Color3.fromRGB(238, 168, 48),
		OutfitPrimary = Color3.fromRGB(108, 62, 168),
		OutfitAccent = Color3.fromRGB(250, 142, 48),
		PantsColor = Color3.fromRGB(48, 36, 62),
		HairStyle = "KaidoHornsMane",
		OutfitStyle = "KaidoFurs",
		BackAccessory = "KaidoKanabo",
		FaceFeature = "None",
		BodyScale = 1.16,
		FramingYOffset = 0.16,
		FramingDistMult = 1.20,
		FierceBrows = true,
	},
	OP_Kaido_Evo = {
		SkinColor = Color3.fromRGB(224, 138, 102),
		HairColor = Color3.fromRGB(255, 92, 36),
		HairNeon = true,
		EyeColor = Color3.fromRGB(255, 224, 68),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(224, 64, 34),
		OutfitAccent = Color3.fromRGB(255, 212, 64),
		PantsColor = Color3.fromRGB(68, 24, 24),
		HairStyle = "KaidoHornsMane",
		OutfitStyle = "KaidoFurs",
		BackAccessory = "KaidoKanabo",
		FaceFeature = "None",
		BodyScale = 1.18,
		FramingYOffset = 0.18,
		FramingDistMult = 1.22,
		FierceBrows = true,
	},
	OP_Roger_Craft = {
		SkinColor = SKIN_TAN,
		HairColor = Color3.fromRGB(22, 24, 32),
		EyeColor = Color3.fromRGB(28, 32, 42),
		OutfitPrimary = Color3.fromRGB(204, 42, 46),
		OutfitAccent = Color3.fromRGB(250, 204, 64),
		PantsColor = Color3.fromRGB(32, 54, 118),
		HairStyle = "RogerCaptainHat",
		OutfitStyle = "PirateCloakOpen",
		BackAccessory = "RogerAceCutlass",
		FaceFeature = "None",
		BodyScale = 1.10,
		FramingYOffset = 0.16,
		FramingDistMult = 1.15,
		FierceBrows = true,
		HasGrin = true,
	},

	-- ---------------- MAP 3: JUJUTSU KAISEN ----------------
	JJK_Miwa = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(82, 174, 228),
		EyeColor = Color3.fromRGB(56, 132, 204),
		OutfitPrimary = Color3.fromRGB(32, 42, 68),
		OutfitAccent = Color3.fromRGB(242, 246, 252),
		PantsColor = Color3.fromRGB(32, 42, 68),
		HairStyle = "MiwaStraightBlue",
		OutfitStyle = "JujutsuDark",
		BackAccessory = "MiwaKatana",
		FaceFeature = "None",
		FierceBrows = false,
	},
	JJK_Miwa_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(98, 186, 245),
		EyeColor = Color3.fromRGB(118, 212, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(26, 36, 62),
		OutfitAccent = Color3.fromRGB(235, 245, 255),
		PantsColor = Color3.fromRGB(22, 30, 52),
		HairStyle = "MiwaStraightBlue",
		OutfitStyle = "JujutsuDark",
		BackAccessory = "MiwaKatana",
		FaceFeature = "None",
		FierceBrows = true,
	},
	JJK_Panda = {
		SkinColor = Color3.fromRGB(240, 240, 245),
		HairColor = Color3.fromRGB(30, 32, 40),
		EyeColor = Color3.fromRGB(32, 36, 46),
		OutfitPrimary = Color3.fromRGB(240, 240, 245),
		OutfitAccent = Color3.fromRGB(30, 32, 40),
		PantsColor = Color3.fromRGB(30, 32, 40),
		HairStyle = "PandaHead",
		OutfitStyle = "PandaTorso",
		BackAccessory = "None",
		FaceFeature = "PandaFace",
		BodyScale = 1.10,
		FramingDistMult = 1.12,
		FierceBrows = true,
	},
	JJK_Nobara = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(168, 86, 54),
		EyeColor = Color3.fromRGB(168, 92, 48),
		OutfitPrimary = Color3.fromRGB(30, 36, 56),
		OutfitAccent = Color3.fromRGB(245, 204, 72),
		PantsColor = Color3.fromRGB(30, 36, 56),
		HairStyle = "NobaraBob",
		OutfitStyle = "JujutsuDark",
		BackAccessory = "None",
		FaceFeature = "None",
		FierceBrows = true,
	},
	JJK_Nobara_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(186, 102, 72),
		EyeColor = Color3.fromRGB(255, 138, 186),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(42, 32, 58),
		OutfitAccent = Color3.fromRGB(255, 138, 186),
		PantsColor = Color3.fromRGB(36, 28, 52),
		HairStyle = "NobaraBob",
		OutfitStyle = "JujutsuDark",
		BackAccessory = "None",
		FaceFeature = "None",
		FierceBrows = true,
	},
	JJK_Nanami = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(224, 196, 102),
		EyeColor = Color3.fromRGB(48, 128, 92),
		OutfitPrimary = Color3.fromRGB(206, 184, 118),
		OutfitAccent = Color3.fromRGB(78, 152, 224),
		PantsColor = Color3.fromRGB(186, 164, 98),
		HairStyle = "NanamiBlondePart",
		OutfitStyle = "NanamiTanSuit",
		BackAccessory = "NanamiCleaver",
		FaceFeature = "NanamiSunglasses",
		FierceBrows = true,
		BrowColor = Color3.fromRGB(178, 148, 62),
	},
	JJK_Inumaki = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(228, 232, 245),
		EyeColor = Color3.fromRGB(168, 92, 235),
		OutfitPrimary = Color3.fromRGB(32, 38, 60),
		OutfitAccent = Color3.fromRGB(228, 232, 245),
		PantsColor = Color3.fromRGB(28, 32, 50),
		HairStyle = "YutaMessyParted",
		OutfitStyle = "JujutsuDark",
		BackAccessory = "None",
		FaceFeature = "None",
		FierceBrows = true,
	},
	JJK_Megumi = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(24, 28, 44),
		EyeColor = Color3.fromRGB(34, 132, 168),
		OutfitPrimary = Color3.fromRGB(30, 36, 58),
		OutfitAccent = Color3.fromRGB(245, 204, 72),
		PantsColor = Color3.fromRGB(26, 30, 48),
		HairStyle = "MegumiUrchinSpikes",
		OutfitStyle = "JujutsuDark",
		BackAccessory = "None",
		FaceFeature = "None",
		FramingYOffset = 0.10,
		FramingDistMult = 1.08,
		FierceBrows = true,
	},
	JJK_Megumi_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(36, 30, 68),
		EyeColor = Color3.fromRGB(168, 110, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(22, 24, 44),
		OutfitAccent = Color3.fromRGB(142, 86, 245),
		PantsColor = Color3.fromRGB(20, 22, 38),
		HairStyle = "MegumiUrchinSpikes",
		OutfitStyle = "JujutsuDark",
		BackAccessory = "ShadowHalo",
		FaceFeature = "None",
		FramingYOffset = 0.12,
		FramingDistMult = 1.12,
		FierceBrows = true,
	},
	JJK_Yuji = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(240, 128, 152),
		EyeColor = Color3.fromRGB(146, 98, 68),
		OutfitPrimary = Color3.fromRGB(30, 36, 56),
		OutfitAccent = Color3.fromRGB(224, 68, 82),
		PantsColor = Color3.fromRGB(30, 36, 56),
		HairStyle = "YujiPinkUndercut",
		OutfitStyle = "JujutsuRedHood",
		BackAccessory = "None",
		FaceFeature = "YujiCheekSlits",
		FierceBrows = true,
	},
	JJK_Yuji_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(245, 118, 146),
		EyeColor = Color3.fromRGB(255, 86, 108),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(26, 24, 38),
		OutfitAccent = Color3.fromRGB(242, 54, 72),
		PantsColor = Color3.fromRGB(26, 24, 38),
		HairStyle = "YujiPinkUndercut",
		OutfitStyle = "JujutsuRedHood",
		BackAccessory = "None",
		FaceFeature = "YujiCheekSlits",
		FierceBrows = true,
	},
	JJK_Yuji_Evo2 = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(255, 168, 188),
		HairNeon = true,
		EyeColor = Color3.fromRGB(255, 224, 148),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(30, 22, 42),
		OutfitAccent = Color3.fromRGB(255, 58, 92),
		PantsColor = Color3.fromRGB(24, 18, 34),
		HairStyle = "YujiPinkUndercut",
		OutfitStyle = "JujutsuRedHood",
		BackAccessory = "None",
		FaceFeature = "YujiCheekSlits",
		FierceBrows = true,
	},
	JJK_Yuta = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(22, 24, 34),
		EyeColor = Color3.fromRGB(38, 46, 68),
		OutfitPrimary = Color3.fromRGB(238, 242, 248),
		OutfitAccent = Color3.fromRGB(32, 36, 48),
		PantsColor = Color3.fromRGB(28, 32, 44),
		HairStyle = "YutaMessyParted",
		OutfitStyle = "JujutsuWhite",
		BackAccessory = "YutaKatana",
		FaceFeature = "None",
		FierceBrows = true,
	},
	JJK_Yuta_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(22, 24, 36),
		EyeColor = Color3.fromRGB(192, 108, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(248, 248, 255),
		OutfitAccent = Color3.fromRGB(168, 78, 245),
		PantsColor = Color3.fromRGB(28, 30, 44),
		HairStyle = "YutaMessyParted",
		OutfitStyle = "JujutsuWhite",
		BackAccessory = "RikaHalo",
		FaceFeature = "None",
		FramingDistMult = 1.08,
		FierceBrows = true,
	},
	JJK_Gojo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(236, 242, 252),
		EyeColor = Color3.fromRGB(110, 214, 255),
		OutfitPrimary = Color3.fromRGB(26, 32, 48),
		OutfitAccent = Color3.fromRGB(245, 204, 72),
		PantsColor = Color3.fromRGB(22, 26, 40),
		HairStyle = "GojoWhiteSpikes",
		OutfitStyle = "JujutsuTeacher",
		BackAccessory = "None",
		FaceFeature = "GojoBlindfold",
		FramingYOffset = 0.14,
		FramingDistMult = 1.08,
		FierceBrows = false,
		HasGrin = true,
	},
	JJK_Gojo_Evo = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(242, 248, 255),
		HairNeon = true,
		EyeColor = Color3.fromRGB(92, 224, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(28, 38, 62),
		OutfitAccent = Color3.fromRGB(168, 92, 255),
		PantsColor = Color3.fromRGB(24, 30, 48),
		HairStyle = "GojoWhiteSpikes",
		OutfitStyle = "JujutsuTeacher",
		BackAccessory = "None",
		FaceFeature = "GojoSixEyes",
		FramingYOffset = 0.14,
		FramingDistMult = 1.08,
		FierceBrows = false,
		HasGrin = true,
	},
	JJK_Gojo_Evo2 = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(250, 252, 255),
		HairNeon = true,
		EyeColor = Color3.fromRGB(145, 224, 255),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(32, 42, 72),
		OutfitAccent = Color3.fromRGB(238, 168, 255),
		PantsColor = Color3.fromRGB(24, 30, 52),
		HairStyle = "GojoWhiteSpikes",
		OutfitStyle = "JujutsuTeacher",
		BackAccessory = "None",
		FaceFeature = "GojoSixEyes",
		FramingYOffset = 0.14,
		FramingDistMult = 1.08,
		FierceBrows = false,
		HasGrin = true,
	},
	JJK_Sukuna = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(235, 118, 138),
		EyeColor = Color3.fromRGB(228, 42, 58),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(242, 238, 235),
		OutfitAccent = Color3.fromRGB(28, 26, 36),
		PantsColor = Color3.fromRGB(28, 26, 36),
		HairStyle = "SukunaSweptSpikes",
		OutfitStyle = "SukunaKimono",
		BackAccessory = "None",
		FaceFeature = "SukunaMarkings",
		BodyScale = 1.12,
		FramingYOffset = 0.08,
		FramingDistMult = 1.12,
		FierceBrows = true,
		HasGrin = true,
	},
	JJK_Sukuna_Evo = {
		SkinColor = Color3.fromRGB(245, 206, 182),
		HairColor = Color3.fromRGB(245, 108, 128),
		EyeColor = Color3.fromRGB(255, 58, 72),
		EyeNeon = true,
		OutfitPrimary = Color3.fromRGB(32, 24, 34),
		OutfitAccent = Color3.fromRGB(220, 48, 62),
		PantsColor = Color3.fromRGB(24, 20, 28),
		HairStyle = "SukunaSweptSpikes",
		OutfitStyle = "SukunaKimono",
		BackAccessory = "None",
		FaceFeature = "SukunaHeianMask",
		BodyScale = 1.16,
		FramingYOffset = 0.10,
		FramingDistMult = 1.16,
		FierceBrows = true,
		HasGrin = true,
	},
	JJK_Toji_Craft = {
		SkinColor = SKIN_DEFAULT,
		HairColor = Color3.fromRGB(20, 22, 28),
		EyeColor = Color3.fromRGB(38, 108, 86),
		OutfitPrimary = Color3.fromRGB(36, 40, 50),
		OutfitAccent = Color3.fromRGB(168, 224, 255),
		PantsColor = Color3.fromRGB(238, 240, 245),
		HairStyle = "TojiStraightBangs",
		OutfitStyle = "TojiTightShirt",
		BackAccessory = "TojiWormSpear",
		FaceFeature = "TojiLipScar",
		BodyScale = 1.08,
		FramingDistMult = 1.08,
		FierceBrows = true,
		HasGrin = true,
	},
}

-- ============================================================================
-- 2. LOW-LEVEL 3D GEOMETRY HELPERS (ZERO ASSET IDS, 60 FPS SAFE)
-- ============================================================================
local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function makeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Transparency = transparency or 0
	w.Anchored = true
	w.CanCollide = false
	w.Parent = parent
	return w
end

local function makeSphereMeshPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = makePart(parent, name, size, cf, color, material, transparency)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function makeCylinderZ(
	parent: Instance,
	name: string,
	diameter: number,
	thickness: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	return makePart(
		parent,
		name,
		Vector3.new(thickness, diameter, diameter),
		cf * CFrame.Angles(0, math.rad(90), 0),
		color,
		material,
		transparency,
		Enum.PartType.Cylinder
	)
end

local function makeCylinderY(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	return makePart(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		transparency,
		Enum.PartType.Cylinder
	)
end

-- Symmetrical double-wedge triangular spike pointing along local +Y
local function addTriangularSpike(
	parent: Instance,
	baseCF: CFrame,
	width: number,
	height: number,
	depth: number,
	color: Color3,
	mat: Enum.Material?
)
	makeWedge(
		parent,
		"SpikeL",
		Vector3.new(depth, height, width * 0.5),
		baseCF * CFrame.new(-width * 0.25, height * 0.5, 0) * CFrame.Angles(0, math.rad(90), 0),
		color,
		mat
	)
	makeWedge(
		parent,
		"SpikeR",
		Vector3.new(depth, height, width * 0.5),
		baseCF * CFrame.new(width * 0.25, height * 0.5, 0) * CFrame.Angles(0, math.rad(-90), 0),
		color,
		mat
	)
end

local function getFallbackSpec(unitId: string): UnitVisualSpec
	local existing = UNIT_VISUAL_SPECS[unitId]
	if existing then
		return existing
	end
	local def = GameConfig.Units[unitId]
	local primary = if def then def.PrimaryColor else Color3.fromRGB(92, 148, 224)
	local accent = if def then def.AccentColor else Color3.fromRGB(250, 204, 72)
	return {
		SkinColor = SKIN_DEFAULT,
		HairColor = accent,
		EyeColor = Color3.fromRGB(28, 34, 48),
		OutfitPrimary = primary,
		OutfitAccent = accent,
		PantsColor = Color3.fromRGB(36, 40, 52),
		HairStyle = "GohanSweptBang",
		OutfitStyle = "GiOrangeBlue",
		BackAccessory = "None",
		FaceFeature = "None",
		FierceBrows = true,
	}
end

local function clearManagedChildren(targetFrame: GuiObject)
	for _, child in ipairs(targetFrame:GetChildren()) do
		if child:GetAttribute(MANAGED_ATTR) == true then
			child:Destroy()
		end
	end
end

local function getExistingManagedViewport(targetFrame: GuiObject, renderKey: string): ViewportFrame?
	for _, child in ipairs(targetFrame:GetChildren()) do
		if child:GetAttribute(MANAGED_ATTR) == true and child:IsA("ViewportFrame") then
			if child:GetAttribute(RENDER_KEY_ATTR) == renderKey then
				return child
			end
		end
	end
	return nil
end

local function createViewport(targetFrame: GuiObject, name: string, fov: number, renderKey: string): ViewportFrame
	clearManagedChildren(targetFrame)

	local vf = Instance.new("ViewportFrame")
	vf.Name = name
	vf.AnchorPoint = Vector2.new(0.5, 0.5)
	vf.Position = UDim2.fromScale(0.5, 0.5)
	vf.Size = UDim2.fromScale(1, 1)
	vf.BackgroundTransparency = 1
	vf.BorderSizePixel = 0
	vf.ImageColor3 = Color3.fromRGB(255, 255, 255)
	vf.ImageTransparency = 0
	vf.Ambient = Color3.fromRGB(168, 176, 198)
	vf.LightColor = Color3.fromRGB(255, 248, 234)
	vf.LightDirection = Vector3.new(-0.32, -0.45, 0.83)
	vf.ZIndex = targetFrame.ZIndex
	vf:SetAttribute(MANAGED_ATTR, true)
	vf:SetAttribute(RENDER_KEY_ATTR, renderKey)

	local cam = Instance.new("Camera")
	cam.FieldOfView = fov
	cam.Parent = vf
	vf.CurrentCamera = cam

	vf.Parent = targetFrame
	return vf
end

-- ============================================================================
-- 3. ANIME FACE, HAIR, OUTFIT & ACCESSORY BUILDERS
-- ============================================================================
local function buildAnimeFace(parent: Instance, headCF: CFrame, headSize: Vector3, spec: UnitVisualSpec)
	local folder = Instance.new("Folder")
	folder.Name = "FaceDetails"
	folder.Parent = parent

	local sx = headSize.X / 1.42
	local sy = headSize.Y / 1.38
	local frontZ = -(headSize.Z * 0.5)

	local function onFace(x: number, y: number, zOff: number, rotZDeg: number?): CFrame
		local cf = headCF * CFrame.new(x * sx, y * sy, frontZ - zOff)
		if rotZDeg and rotZDeg ~= 0 then
			cf = cf * CFrame.Angles(0, 0, math.rad(rotZDeg))
		end
		return cf
	end

	local eyeMat = if spec.EyeNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local browColor = spec.BrowColor or spec.HairColor
	if spec.HairStyle == "Bald" or spec.HairStyle == "LawSpottedHat" or spec.HairStyle == "StrawHatMessy" then
		browColor = Color3.fromRGB(24, 24, 30)
	elseif spec.HairStyle == "TrunksCenterPart" then
		browColor = Color3.fromRGB(122, 92, 168)
	elseif spec.HairStyle == "YujiPinkUndercut" or spec.HairStyle == "SukunaSweptSpikes" then
		browColor = Color3.fromRGB(120, 48, 62)
	end

	-- Special cases: Gojo Blindfold hides eyes & eyebrows
	if spec.FaceFeature == "GojoBlindfold" then
		makePart(
			folder,
			"BlindfoldFront",
			Vector3.new(headSize.X + 0.08, 0.44 * sy, headSize.Z + 0.08),
			headCF * CFrame.new(0, 0.06 * sy, 0),
			Color3.fromRGB(18, 20, 26)
		)
		makePart(
			folder,
			"BlindfoldRidge",
			Vector3.new(headSize.X + 0.11, 0.07 * sy, 0.04),
			onFace(0, 0.24, 0.045),
			Color3.fromRGB(36, 40, 52)
		)
	else
		-- Left eye (character right = +X, viewer left) & Right eye (-X, viewer right)
		for _, side in ipairs({ -1, 1 }) do
			local isZoroClosed = (spec.FaceFeature == "ZoroEyeScar" and side < 0)
			local eyeX = 0.29 * side
			local eyeY = -0.02
			local browTilt = if spec.FierceBrows then (14 * side) else (5 * side)
			local linerTilt = if spec.FierceBrows then (9 * side) else (3 * side)

			-- Eyebrow
			makePart(
				folder,
				"Brow",
				Vector3.new(0.32 * sx, 0.055 * sy, 0.03),
				onFace(eyeX, 0.19, 0.018, browTilt),
				browColor
			)

			if isZoroClosed then
				-- Closed scarred eye line
				makePart(
					folder,
					"ClosedEye",
					Vector3.new(0.28 * sx, 0.05 * sy, 0.03),
					onFace(eyeX, eyeY, 0.015, 6),
					OUTLINE_DARK
				)
			else
				-- Upper eyelash liner
				makePart(
					folder,
					"EyelashTop",
					Vector3.new(0.32 * sx, 0.055 * sy, 0.03),
					onFace(eyeX, eyeY + 0.095, 0.022, linerTilt),
					OUTLINE_DARK
				)
				-- Sclera
				makePart(
					folder,
					"Sclera",
					Vector3.new(0.28 * sx, 0.18 * sy, 0.02),
					onFace(eyeX, eyeY, 0.012),
					Color3.fromRGB(250, 252, 255)
				)
				-- Iris
				makePart(
					folder,
					"Iris",
					Vector3.new(0.15 * sx, 0.165 * sy, 0.026),
					onFace(eyeX - 0.01 * side, eyeY - 0.005, 0.017),
					spec.EyeColor,
					eyeMat
				)
				-- Pupil
				if not (spec.EyeColor == Color3.fromRGB(240, 255, 240)) then
					makePart(
						folder,
						"Pupil",
						Vector3.new(0.075 * sx, 0.09 * sy, 0.03),
						onFace(eyeX - 0.01 * side, eyeY - 0.005, 0.022),
						OUTLINE_DARK
					)
				end
				-- Catchlight dot
				makePart(
					folder,
					"Catchlight",
					Vector3.new(0.045 * sx, 0.045 * sy, 0.032),
					onFace(eyeX + 0.04, eyeY + 0.045, 0.026),
					Color3.fromRGB(255, 255, 255),
					Enum.Material.Neon
				)
				-- Lower lash accent
				makePart(
					folder,
					"LowerLash",
					Vector3.new(0.20 * sx, 0.022 * sy, 0.02),
					onFace(eyeX, eyeY - 0.095, 0.014),
					Color3.fromRGB(80, 66, 62)
				)
			end
		end
	end

	-- Anime Nose shadow (or Usopp long nose)
	if spec.FaceFeature == "UsoppLongNoseGoggles" then
		makePart(
			folder,
			"LongNose",
			Vector3.new(0.16 * sx, 0.16 * sy, 0.62),
			onFace(0, -0.15, 0.28),
			spec.SkinColor
		)
	elseif spec.FaceFeature == "ChopperReindeer" then
		makePart(
			folder,
			"Snout",
			Vector3.new(0.46 * sx, 0.28 * sy, 0.18),
			onFace(0, -0.24, 0.06),
			Color3.fromRGB(238, 206, 174)
		)
		makeSphereMeshPart(
			folder,
			"BlueNose",
			Vector3.new(0.22 * sx, 0.17 * sy, 0.16),
			onFace(0, -0.16, 0.14),
			Color3.fromRGB(56, 152, 232)
		)
	elseif spec.FaceFeature == "PandaFace" then
		for _, side in ipairs({ -1, 1 }) do
			makePart(
				folder,
				"PandaPatch",
				Vector3.new(0.40 * sx, 0.34 * sy, 0.02),
				onFace(0.29 * side, -0.01, 0.008, 8 * side),
				Color3.fromRGB(28, 30, 38)
			)
		end
		makePart(
			folder,
			"PandaNose",
			Vector3.new(0.24 * sx, 0.16 * sy, 0.10),
			onFace(0, -0.19, 0.04),
			Color3.fromRGB(28, 30, 38)
		)
	else
		makePart(
			folder,
			"NoseShadow",
			Vector3.new(0.065 * sx, 0.11 * sy, 0.045),
			onFace(0.015, -0.18, 0.018),
			spec.SkinColor:Lerp(Color3.fromRGB(120, 72, 54), 0.32)
		)
	end

	-- Anime Mouth / Smirk / Grin
	if spec.HasGrin then
		makePart(
			folder,
			"GrinFill",
			Vector3.new(0.36 * sx, 0.10 * sy, 0.025),
			onFace(0, -0.37, 0.016, 4),
			Color3.fromRGB(248, 250, 255)
		)
		makePart(
			folder,
			"GrinBorder",
			Vector3.new(0.40 * sx, 0.13 * sy, 0.02),
			onFace(0, -0.37, 0.011, 4),
			OUTLINE_DARK
		)
	else
		local mouthRot = if spec.FierceBrows then 5 else 0
		makePart(
			folder,
			"MouthLine",
			Vector3.new(0.26 * sx, 0.036 * sy, 0.025),
			onFace(0, -0.37, 0.015, mouthRot),
			OUTLINE_DARK
		)
		makePart(
			folder,
			"ChinLine",
			Vector3.new(0.11 * sx, 0.022 * sy, 0.02),
			onFace(0, -0.46, 0.01),
			spec.SkinColor:Lerp(OUTLINE_DARK, 0.25)
		)
	end

	-- Signature Face Features
	local feat = spec.FaceFeature
	if feat == "KrillinDots" then
		for row = 0, 2 do
			for col = -1, 1, 2 do
				makeCylinderZ(
					folder,
					"Dot",
					0.065 * sx,
					0.025,
					onFace(0.08 * col, 0.31 + row * 0.11, 0.014),
					Color3.fromRGB(92, 46, 28)
				)
			end
		end
	elseif feat == "TienThirdEye" then
		makePart(folder, "ThirdEyeBorder", Vector3.new(0.16 * sx, 0.24 * sy, 0.02), onFace(0, 0.38, 0.012), OUTLINE_DARK)
		makePart(folder, "ThirdEyeSclera", Vector3.new(0.12 * sx, 0.18 * sy, 0.024), onFace(0, 0.38, 0.016), Color3.fromRGB(252, 252, 255))
		makePart(folder, "ThirdEyePupil", Vector3.new(0.07 * sx, 0.10 * sy, 0.028), onFace(0, 0.38, 0.020), OUTLINE_DARK)
	elseif feat == "YamchaScars" then
		makePart(folder, "CheekScar", Vector3.new(0.20 * sx, 0.03 * sy, 0.02), onFace(-0.34, -0.24, 0.015, -35), Color3.fromRGB(168, 78, 72))
		makePart(folder, "CheekScar2", Vector3.new(0.18 * sx, 0.03 * sy, 0.02), onFace(-0.34, -0.24, 0.015, 55), Color3.fromRGB(168, 78, 72))
		makePart(folder, "BrowScar", Vector3.new(0.16 * sx, 0.03 * sy, 0.02), onFace(0.28, 0.32, 0.015, 28), Color3.fromRGB(168, 78, 72))
	elseif feat == "PiccoloFeatures" then
		for _, side in ipairs({ -1, 1 }) do
			-- Pointed Namekian ears
			addTriangularSpike(
				folder,
				headCF * CFrame.new(0.68 * side * sx, 0.04 * sy, 0.04) * CFrame.Angles(0, 0, math.rad(-76 * side)),
				0.32 * sy,
				0.54,
				0.18,
				spec.SkinColor
			)
			-- Forehead antennae
			makePart(
				folder,
				"Antenna",
				Vector3.new(0.09, 0.46, 0.09),
				headCF * CFrame.new(0.26 * side * sx, 0.68 * sy, -0.58) * CFrame.Angles(math.rad(42), 0, math.rad(-16 * side)),
				spec.SkinColor
			)
		end
	elseif feat == "LuffyEyeScar" then
		makePart(folder, "UnderEyeScar", Vector3.new(0.18 * sx, 0.028 * sy, 0.02), onFace(-0.30, -0.17, 0.015, -18), OUTLINE_DARK)
		makePart(folder, "Stitch1", Vector3.new(0.025 * sx, 0.08 * sy, 0.02), onFace(-0.34, -0.17, 0.016, 15), OUTLINE_DARK)
		makePart(folder, "Stitch2", Vector3.new(0.025 * sx, 0.08 * sy, 0.02), onFace(-0.26, -0.17, 0.016, 15), OUTLINE_DARK)
	elseif feat == "ZoroEyeScar" then
		makePart(folder, "ZoroScar", Vector3.new(0.04 * sx, 0.56 * sy, 0.024), onFace(-0.29, -0.02, 0.02, -8), Color3.fromRGB(162, 68, 62))
		-- 3 gold earrings on left ear (-X)
		for i = 0, 2 do
			makePart(
				folder,
				"Earring",
				Vector3.new(0.04, 0.14, 0.04),
				headCF * CFrame.new(-0.74 * sx, (-0.12 - i * 0.07) * sy, -0.05 + i * 0.06),
				Color3.fromRGB(250, 204, 52)
			)
		end
	elseif feat == "ShanksTripleScar" then
		for i = -1, 1 do
			makePart(
				folder,
				"ShanksScar",
				Vector3.new(0.032 * sx, 0.48 * sy, 0.022),
				onFace(-0.29 + i * 0.08, 0.02, 0.018, 12),
				Color3.fromRGB(168, 52, 52)
			)
		end
	elseif feat == "SanjiSwirlBrow" then
		makePart(folder, "SwirlBrow", Vector3.new(0.11 * sx, 0.11 * sy, 0.025), onFace(-0.22, 0.22, 0.02), browColor)
		makePart(folder, "Goatee", Vector3.new(0.16 * sx, 0.08 * sy, 0.02), onFace(0, -0.52, 0.015), browColor)
	elseif feat == "GojoSixEyes" then
		-- Glowing Six Eyes sheen + subtle cyan ring
		for _, side in ipairs({ -1, 1 }) do
			makePart(
				folder,
				"SixEyesGlow",
				Vector3.new(0.22 * sx, 0.20 * sy, 0.015),
				onFace(0.29 * side, -0.02, 0.016),
				Color3.fromRGB(186, 240, 255),
				Enum.Material.Neon,
				0.35
			)
		end
	elseif feat == "SukunaMarkings" or feat == "SukunaHeianMask" then
		-- Forehead bands + bridge + cheek markings + second pair of eyes!
		makePart(folder, "ForeheadMark1", Vector3.new(0.68 * sx, 0.05 * sy, 0.02), onFace(0, 0.46, 0.015), OUTLINE_DARK)
		makePart(folder, "ForeheadMark2", Vector3.new(0.52 * sx, 0.045 * sy, 0.02), onFace(0, 0.36, 0.015), OUTLINE_DARK)
		makePart(folder, "NoseMark", Vector3.new(0.16 * sx, 0.05 * sy, 0.02), onFace(0, -0.10, 0.015), OUTLINE_DARK)
		for _, side in ipairs({ -1, 1 }) do
			-- Second lower eye slits
			makePart(folder, "SubEyeLine", Vector3.new(0.22 * sx, 0.036 * sy, 0.022), onFace(0.30 * side, -0.19, 0.018, 10 * side), OUTLINE_DARK)
			makePart(folder, "SubEyeIris", Vector3.new(0.08 * sx, 0.045 * sy, 0.025), onFace(0.30 * side, -0.19, 0.022), Color3.fromRGB(235, 42, 58), Enum.Material.Neon)
			-- Side cheek markings
			makePart(folder, "CheekMark", Vector3.new(0.08 * sx, 0.22 * sy, 0.02), onFace(0.55 * side, -0.26, 0.014, -14 * side), OUTLINE_DARK)
		end
		if feat == "SukunaHeianMask" then
			-- Bone-plate mask over left side of Sukuna's face (-X, viewer right)
			makePart(
				folder,
				"HeianPlate",
				Vector3.new(0.58 * sx, 0.92 * sy, 0.20),
				headCF * CFrame.new(-0.46 * sx, 0.08 * sy, frontZ + 0.06),
				Color3.fromRGB(224, 214, 198)
			)
		end
	elseif feat == "YujiCheekSlits" then
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "YujiSlit", Vector3.new(0.16 * sx, 0.028 * sy, 0.02), onFace(0.29 * side, -0.17, 0.015, 6 * side), OUTLINE_DARK)
		end
	elseif feat == "NanamiSunglasses" then
		for _, side in ipairs({ -1, 1 }) do
			makePart(
				folder,
				"Lens",
				Vector3.new(0.34 * sx, 0.22 * sy, 0.05),
				onFace(0.28 * side, 0.01, 0.045),
				Color3.fromRGB(52, 168, 128),
				Enum.Material.Glass,
				0.15
			)
			makePart(
				folder,
				"FrameRim",
				Vector3.new(0.36 * sx, 0.04 * sy, 0.055),
				onFace(0.28 * side, 0.11, 0.046),
				Color3.fromRGB(224, 196, 98)
			)
		end
		makePart(folder, "Bridge", Vector3.new(0.22 * sx, 0.04 * sy, 0.05), onFace(0, 0.04, 0.046), Color3.fromRGB(224, 196, 98))
	elseif feat == "TojiLipScar" then
		makePart(folder, "LipScar", Vector3.new(0.03 * sx, 0.14 * sy, 0.02), onFace(0.15, -0.40, 0.018, -14), Color3.fromRGB(168, 72, 72))
	elseif feat == "VegitoPotara" then
		for _, side in ipairs({ -1, 1 }) do
			makeSphereMeshPart(
				folder,
				"Potara",
				Vector3.new(0.18, 0.22, 0.18),
				headCF * CFrame.new(0.74 * side * sx, -0.22 * sy, -0.02),
				Color3.fromRGB(255, 212, 48),
				Enum.Material.Neon
			)
		end
	end
end

local function buildAnimeHair(parent: Instance, headCF: CFrame, headSize: Vector3, spec: UnitVisualSpec)
	local folder = Instance.new("Folder")
	folder.Name = "HairOrCrown"
	folder.Parent = parent

	local sx = headSize.X / 1.42
	local sy = headSize.Y / 1.38
	local sz = headSize.Z / 1.36
	local c = spec.HairColor
	local mat = if spec.HairNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local style = spec.HairStyle

	local function atHead(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
		return headCF
			* CFrame.new(x * sx, y * sy, z * sz)
			* CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end

	local function addBaseCap(height: number?, backDrop: number?)
		local h = height or 0.44
		local bd = backDrop or 0.92
		makePart(folder, "HairCapTop", Vector3.new(1.52 * sx, h * sy, 1.46 * sz), atHead(0, 0.60, 0.04), c, mat)
		makePart(folder, "HairCapBack", Vector3.new(1.50 * sx, bd * sy, 0.36 * sz), atHead(0, 0.18, 0.62), c, mat)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "Sideburn", Vector3.new(0.18 * sx, 0.64 * sy, 0.42 * sz), atHead(0.68 * side, 0.26, -0.14), c, mat)
		end
	end

	if style == "Bald" then
		-- No hair
		return
	elseif style == "GokuSideSpikes" then
		addBaseCap(0.46, 0.96)
		-- 4 iconic huge spikes fanning left (+X) & 3 fanning right (-X) + top crown + front bangs
		addTriangularSpike(folder, atHead(0.55, 0.64, 0.05, 8, 0, -56), 0.72, 1.32, 0.56, c, mat)
		addTriangularSpike(folder, atHead(0.62, 0.36, 0.08, 6, 0, -76), 0.64, 1.24, 0.50, c, mat)
		addTriangularSpike(folder, atHead(0.58, 0.08, 0.12, 4, 0, -98), 0.54, 1.02, 0.44, c, mat)
		addTriangularSpike(folder, atHead(0.28, 0.78, 0.06, 12, 0, -24), 0.66, 1.18, 0.52, c, mat)

		addTriangularSpike(folder, atHead(-0.55, 0.60, 0.05, 8, 0, 54), 0.70, 1.24, 0.56, c, mat)
		addTriangularSpike(folder, atHead(-0.62, 0.30, 0.08, 6, 0, 78), 0.60, 1.16, 0.48, c, mat)
		addTriangularSpike(folder, atHead(-0.26, 0.76, 0.06, 12, 0, 26), 0.64, 1.12, 0.52, c, mat)

		-- Front spiky bangs over forehead
		addTriangularSpike(folder, atHead(-0.24, 0.58, -0.66, -166, 0, 18), 0.36, 0.54, 0.18, c, mat)
		addTriangularSpike(folder, atHead(0.18, 0.60, -0.66, -165, 0, -16), 0.38, 0.60, 0.18, c, mat)
		addTriangularSpike(folder, atHead(0.02, 0.62, -0.68, -164, 0, 4), 0.30, 0.44, 0.16, c, mat)
	elseif style == "VegetaFlameUp" then
		addBaseCap(0.46, 0.90)
		-- Tall flame-shaped upright spiky hair + prominent widow's peak!
		addTriangularSpike(folder, atHead(0, 0.76, 0.08, 6, 0, 0), 1.10, 1.52, 0.72, c, mat)
		addTriangularSpike(folder, atHead(0.44, 0.72, 0.08, 8, 0, -16), 0.74, 1.28, 0.62, c, mat)
		addTriangularSpike(folder, atHead(-0.44, 0.72, 0.08, 8, 0, 16), 0.74, 1.28, 0.62, c, mat)
		addTriangularSpike(folder, atHead(0.64, 0.54, 0.10, 10, 0, -32), 0.56, 0.96, 0.50, c, mat)
		addTriangularSpike(folder, atHead(-0.64, 0.54, 0.10, 10, 0, 32), 0.56, 0.96, 0.50, c, mat)
		-- Widow's peak triangle dipping between eyebrows
		addTriangularSpike(folder, atHead(0, 0.58, -0.68, -175, 0, 0), 0.44, 0.40, 0.16, c, mat)
	elseif style == "TrunksCenterPart" then
		addBaseCap(0.42, 0.94)
		-- Iconic lavender middle-parted curtain hair framing both cheeks
		makePart(folder, "CrownPart", Vector3.new(1.60 * sx, 0.34 * sy, 1.48 * sz), atHead(0, 0.66, 0), c, mat)
		addTriangularSpike(folder, atHead(0.44, 0.64, -0.58, -168, 0, -16), 0.48, 0.88, 0.28, c, mat)
		addTriangularSpike(folder, atHead(-0.44, 0.64, -0.58, -168, 0, 16), 0.48, 0.88, 0.28, c, mat)
		addTriangularSpike(folder, atHead(0.28, 0.60, -0.66, -168, 0, -24), 0.34, 0.62, 0.20, c, mat)
		addTriangularSpike(folder, atHead(-0.28, 0.60, -0.66, -168, 0, 24), 0.34, 0.62, 0.20, c, mat)
	elseif style == "GohanSweptBang" then
		addBaseCap(0.44, 0.94)
		addTriangularSpike(folder, atHead(0, 0.72, 0.08, 12, 0, -4), 0.84, 1.08, 0.62, c, mat)
		addTriangularSpike(folder, atHead(0.42, 0.64, 0.10, 10, 0, -24), 0.66, 0.92, 0.54, c, mat)
		addTriangularSpike(folder, atHead(-0.42, 0.64, 0.10, 10, 0, 24), 0.66, 0.92, 0.54, c, mat)
		-- Iconic single bold Gohan bang falling between eyes
		addTriangularSpike(folder, atHead(-0.08, 0.60, -0.68, -166, 0, 14), 0.36, 0.62, 0.18, c, mat)
		addTriangularSpike(folder, atHead(0.28, 0.56, -0.66, -166, 0, -18), 0.30, 0.42, 0.16, c, mat)
	elseif style == "GohanBeastTall" then
		addBaseCap(0.48, 0.98)
		-- Massive tall sweeping Gohan Beast spikes + single giant bang
		addTriangularSpike(folder, atHead(0, 0.78, 0.10, 16, 0, 0), 1.05, 1.85, 0.76, c, mat)
		addTriangularSpike(folder, atHead(0.46, 0.72, 0.14, 18, 0, -24), 0.78, 1.56, 0.64, c, mat)
		addTriangularSpike(folder, atHead(-0.46, 0.72, 0.14, 18, 0, 24), 0.78, 1.56, 0.64, c, mat)
		addTriangularSpike(folder, atHead(-0.06, 0.62, -0.70, -164, 0, 12), 0.40, 0.78, 0.20, c, mat)
	elseif style == "YamchaWildMedium" then
		addBaseCap(0.44, 1.28)
		addTriangularSpike(folder, atHead(0.48, 0.58, 0.10, 10, 0, -44), 0.66, 1.04, 0.54, c, mat)
		addTriangularSpike(folder, atHead(-0.48, 0.58, 0.10, 10, 0, 44), 0.66, 1.04, 0.54, c, mat)
		addTriangularSpike(folder, atHead(0.68, -0.10, 0.36, 14, 0, -125), 0.54, 0.90, 0.42, c, mat)
		addTriangularSpike(folder, atHead(-0.68, -0.10, 0.36, 14, 0, 125), 0.54, 0.90, 0.42, c, mat)
		addTriangularSpike(folder, atHead(0.18, 0.58, -0.68, -166, 0, -14), 0.34, 0.50, 0.16, c, mat)
	elseif style == "BrolyWildMane" then
		addBaseCap(0.50, 1.32)
		for _, side in ipairs({ -1, 1 }) do
			addTriangularSpike(folder, atHead(0.48 * side, 0.72, 0.12, 16, 0, -28 * side), 0.82, 1.48, 0.66, c, mat)
			addTriangularSpike(folder, atHead(0.66 * side, 0.42, 0.18, 12, 0, -58 * side), 0.72, 1.24, 0.56, c, mat)
			addTriangularSpike(folder, atHead(0.60 * side, 0.04, 0.26, 8, 0, -96 * side), 0.60, 1.00, 0.48, c, mat)
		end
		addTriangularSpike(folder, atHead(0, 0.80, 0.10, 14, 0, 0), 0.90, 1.56, 0.70, c, mat)
		addTriangularSpike(folder, atHead(0.14, 0.62, -0.70, -166, 0, -16), 0.36, 0.54, 0.18, c, mat)
	elseif style == "StrawHatMessy" then
		-- Messy black hair under iconic wide Straw Hat with bright red band!
		addBaseCap(0.32, 0.88)
		addTriangularSpike(folder, atHead(-0.22, 0.50, -0.68, -166, 0, 16), 0.34, 0.44, 0.16, c, mat)
		addTriangularSpike(folder, atHead(0.22, 0.50, -0.68, -166, 0, -18), 0.34, 0.44, 0.16, c, mat)
		local hatCF = atHead(0, 0.56, 0.06, -12, 0, 0)
		local strawGold = Color3.fromRGB(245, 206, 82)
		makeCylinderY(folder, "HatBrim", 2.75 * sx, 0.12, hatCF, strawGold)
		makeCylinderY(folder, "HatBand", 1.70 * sx, 0.24, hatCF * CFrame.new(0, 0.16, 0), Color3.fromRGB(224, 42, 48))
		makeSphereMeshPart(folder, "HatDome", Vector3.new(1.62 * sx, 0.78 * sy, 1.62 * sz), hatCF * CFrame.new(0, 0.32, 0), strawGold)
	elseif style == "LuffyNikaCloud" then
		addBaseCap(0.46, 0.96)
		-- Pure white flame-puff Nika hair + floating Nika cloud scarf behind neck
		for i = -2, 2 do
			makeSphereMeshPart(
				folder,
				"NikaFlame",
				Vector3.new(0.58, 0.72, 0.54),
				atHead(i * 0.34, 0.74 - math.abs(i) * 0.08, -0.04, 0, 0, -i * 18),
				c,
				mat
			)
		end
		addTriangularSpike(folder, atHead(0, 0.84, 0.04, 8, 0, 0), 0.88, 1.05, 0.56, c, mat)
		-- Nika swirling cloud collar around neck/shoulders
		for i = -3, 3 do
			makeSphereMeshPart(
				folder,
				"Hagoromo",
				Vector3.new(0.62, 0.48, 0.48),
				headCF * CFrame.new(i * 0.46 * sx, -0.62 * sy + math.abs(i) * 0.12, 0.25),
				Color3.fromRGB(248, 250, 255),
				Enum.Material.Neon,
				0.12
			)
		end
	elseif style == "ZoroMossSpikes" or style == "ZoroBandana" then
		addBaseCap(0.46, 0.88)
		if style == "ZoroBandana" then
			makePart(folder, "Bandana", Vector3.new(1.52 * sx, 0.68 * sy, 1.48 * sz), atHead(0, 0.56, 0), Color3.fromRGB(26, 36, 32))
			addTriangularSpike(folder, atHead(-0.72, 0.48, 0.58, 20, 0, 65), 0.36, 0.62, 0.20, Color3.fromRGB(26, 36, 32))
		else
			for i = -2, 2 do
				addTriangularSpike(folder, atHead(i * 0.32, 0.72 - math.abs(i) * 0.05, -0.06, 6, 0, -i * 16), 0.46, 0.68, 0.42, c, mat)
			end
		end
	elseif style == "ShanksPartedWavy" then
		addBaseCap(0.44, 1.10)
		addTriangularSpike(folder, atHead(0.48, 0.62, -0.54, -168, 0, -16), 0.48, 0.78, 0.26, c, mat)
		addTriangularSpike(folder, atHead(-0.48, 0.62, -0.54, -168, 0, 16), 0.48, 0.78, 0.26, c, mat)
		addTriangularSpike(folder, atHead(0.24, 0.58, -0.68, -166, 0, -18), 0.34, 0.52, 0.18, c, mat)
	elseif style == "LawSpottedHat" then
		addBaseCap(0.32, 0.86)
		local hatWhite = Color3.fromRGB(246, 248, 252)
		local hatDark = Color3.fromRGB(28, 32, 42)
		makeCylinderY(folder, "FluffyBrim", 2.04 * sx, 0.46 * sy, atHead(0, 0.50, -0.02), hatWhite)
		makeSphereMeshPart(folder, "HatCrown", Vector3.new(1.88 * sx, 0.92 * sy, 1.88 * sz), atHead(0, 0.78, 0.02), hatWhite)
		-- Spotted leopard/cow pattern dots on hat
		for _, off in ipairs({ { -0.48, 0.52, -0.82 }, { 0.36, 0.64, -0.78 }, { 0.04, 0.46, -0.96 }, { -0.24, 0.88, -0.58 }, { 0.58, 0.50, -0.62 } }) do
			makeSphereMeshPart(
				folder,
				"HatSpot",
				Vector3.new(0.26, 0.22, 0.16),
				atHead(off[1], off[2], off[3]),
				hatDark
			)
		end
	elseif style == "KaidoHornsMane" then
		addBaseCap(0.48, 1.56)
		-- Giant curved pale-grey dragon horns sweeping outward & upward
		local hornColor = if spec.HairNeon then Color3.fromRGB(255, 224, 128) else Color3.fromRGB(224, 226, 232)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "HornBase", Vector3.new(0.34, 0.74, 0.34), atHead(0.76 * side, 0.64, -0.08, -10, 0, -56 * side), hornColor, mat)
			addTriangularSpike(folder, atHead(1.18 * side, 0.94, -0.22, -16, 0, -14 * side), 0.32, 0.88, 0.32, hornColor, mat)
			makePart(folder, "ManeSide", Vector3.new(0.44, 1.24, 0.52), atHead(0.78 * side, -0.10, 0.24, 0, 0, -10 * side), c, mat)
		end
		-- Heavy drooping mustache
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "Stache", Vector3.new(0.54, 0.14, 0.12), atHead(0.30 * side, -0.34, -0.74, 0, 0, 26 * side), c, mat)
		end
	elseif style == "UsoppCurlyGoggles" then
		addBaseCap(0.52, 1.04)
		for i = -2, 2 do
			makeSphereMeshPart(folder, "Curl", Vector3.new(0.62, 0.56, 0.56), atHead(i * 0.32, 0.72, 0.04), c)
		end
		-- Sniper goggles on forehead
		makePart(folder, "GoggleStrap", Vector3.new(1.56 * sx, 0.16 * sy, 1.46 * sz), atHead(0, 0.42, 0), Color3.fromRGB(58, 128, 62))
		for _, side in ipairs({ -1, 1 }) do
			makeCylinderZ(folder, "GoggleRim", 0.38, 0.14, atHead(0.30 * side, 0.46, -0.72), Color3.fromRGB(48, 56, 68))
			makeCylinderZ(folder, "GoggleGlass", 0.28, 0.16, atHead(0.30 * side, 0.46, -0.74), Color3.fromRGB(168, 228, 255))
		end
	elseif style == "ChopperPinkHat" then
		local hatPink = Color3.fromRGB(238, 124, 166)
		local antlerCol = Color3.fromRGB(132, 86, 54)
		makeCylinderY(folder, "ChopperBrim", 2.24 * sx, 0.18, atHead(0, 0.48, 0), hatPink)
		makeCylinderY(folder, "ChopperCrown", 1.56 * sx, 1.06, atHead(0, 1.02, 0), hatPink)
		-- White X emblem on hat front
		makePart(folder, "HatX1", Vector3.new(0.52, 0.12, 0.08), atHead(0, 0.92, -0.78, 0, 0, 42), Color3.fromRGB(252, 252, 255))
		makePart(folder, "HatX2", Vector3.new(0.52, 0.12, 0.08), atHead(0, 0.92, -0.78, 0, 0, -42), Color3.fromRGB(252, 252, 255))
		-- Antlers on left & right
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "AntlerMain", Vector3.new(0.14, 0.72, 0.14), atHead(0.92 * side, 0.44, 0, 0, 0, -42 * side), antlerCol)
			makePart(folder, "AntlerFork", Vector3.new(0.11, 0.42, 0.11), atHead(1.12 * side, 0.70, 0, 0, 0, -12 * side), antlerCol)
		end
	elseif style == "NamiLongWavy" then
		addBaseCap(0.44, 1.48)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "SideLock", Vector3.new(0.38 * sx, 1.38 * sy, 0.48 * sz), atHead(0.74 * side, -0.10, -0.16, 0, 0, -8 * side), c)
		end
		addTriangularSpike(folder, atHead(0.24, 0.56, -0.68, -156, 0, -24), 0.42, 0.52, 0.18, c)
	elseif style == "SanjiBlondeSide" then
		addBaseCap(0.44, 0.90)
		-- Iconic sweeping blonde bang covering viewer's left / character's right eye (+X)!
		addTriangularSpike(folder, atHead(0.32, 0.56, -0.68, -168, 0, -14), 0.62, 0.86, 0.24, c)
		addTriangularSpike(folder, atHead(-0.24, 0.58, -0.68, -166, 0, 22), 0.38, 0.48, 0.18, c)
	elseif style == "RogerCaptainHat" then
		addBaseCap(0.38, 1.02)
		-- Iconic Pirate King Bicorne hat (black & gold trim)
		local hatBlack = Color3.fromRGB(26, 28, 38)
		local hatGold = Color3.fromRGB(250, 204, 64)
		makePart(folder, "BicorneBase", Vector3.new(2.58 * sx, 0.64 * sy, 1.46 * sz), atHead(0, 0.68, -0.04, -8, 0, 0), hatBlack)
		makePart(folder, "BicorneTrim", Vector3.new(2.64 * sx, 0.12 * sy, 1.50 * sz), atHead(0, 0.98, -0.04, -8, 0, 0), hatGold)
		makeCylinderZ(folder, "SkullEmblem", 0.36, 0.12, atHead(0, 0.68, -0.78), hatGold)
		-- Sweeping thick black mustache
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "RogerStache", Vector3.new(0.62, 0.16, 0.14), atHead(0.32 * side, -0.26, -0.72, 0, 0, 16 * side), c)
		end
	elseif style == "GojoWhiteSpikes" then
		addBaseCap(0.48, 0.88)
		-- Tall airy upright snow-white spikes
		for i = -2, 2 do
			local h = 1.02 - math.abs(i) * 0.12
			addTriangularSpike(folder, atHead(i * 0.26, 0.70, -0.08, -6, 0, -i * 14), 0.44, h, 0.44, c, mat)
		end
		addTriangularSpike(folder, atHead(0.22, 0.62, -0.68, -148, 0, -18), 0.34, 0.56, 0.20, c, mat)
		addTriangularSpike(folder, atHead(-0.22, 0.62, -0.68, -148, 0, 18), 0.34, 0.56, 0.20, c, mat)
	elseif style == "SukunaSweptSpikes" then
		addBaseCap(0.46, 0.90)
		for i = -2, 2 do
			addTriangularSpike(folder, atHead(i * 0.28, 0.66, 0.08, 28, 0, -i * 16), 0.48, 0.86, 0.48, c, mat)
		end
		-- Dark shaved undercut side accents
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "Undercut", Vector3.new(0.14, 0.42, 0.44), atHead(0.71 * side, 0.08, 0.14), Color3.fromRGB(32, 26, 36))
		end
	elseif style == "YujiPinkUndercut" then
		addBaseCap(0.44, 0.88)
		for i = -2, 2 do
			addTriangularSpike(folder, atHead(i * 0.28, 0.64, -0.10, -12, 0, -i * 18), 0.44, 0.72, 0.42, c, mat)
		end
		addTriangularSpike(folder, atHead(0.12, 0.60, -0.68, -154, 0, -10), 0.38, 0.48, 0.20, c, mat)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "Undercut", Vector3.new(0.14, 0.42, 0.44), atHead(0.71 * side, 0.08, 0.14), Color3.fromRGB(32, 24, 38))
		end
	elseif style == "MegumiUrchinSpikes" then
		addBaseCap(0.46, 0.96)
		-- Sea-urchin spikes radiating in all directions
		for i = -2, 2 do
			addTriangularSpike(folder, atHead(i * 0.30, 0.70, 0.02, 4, 0, -i * 22), 0.46, 0.94, 0.44, c, mat)
		end
		for _, side in ipairs({ -1, 1 }) do
			addTriangularSpike(folder, atHead(0.68 * side, 0.32, 0.04, 0, 0, -76 * side), 0.44, 0.88, 0.40, c, mat)
			addTriangularSpike(folder, atHead(0.66 * side, -0.02, 0.08, 0, 0, -104 * side), 0.40, 0.78, 0.36, c, mat)
		end
		addTriangularSpike(folder, atHead(0.20, 0.60, -0.68, -152, 0, -12), 0.32, 0.54, 0.20, c, mat)
		addTriangularSpike(folder, atHead(-0.20, 0.60, -0.68, -152, 0, 12), 0.32, 0.54, 0.20, c, mat)
	elseif style == "YutaMessyParted" then
		addBaseCap(0.42, 1.02)
		for i = -2, 2 do
			addTriangularSpike(folder, atHead(i * 0.26, 0.58, -0.68, -158, 0, -i * 12), 0.34, 0.54, 0.20, c, mat)
		end
	elseif style == "NanamiBlondePart" then
		addBaseCap(0.40, 0.84)
		makePart(folder, "SidePart", Vector3.new(1.24 * sx, 0.24 * sy, 1.44 * sz), atHead(0.14, 0.64, -0.06, 0, 0, -6), c)
		addTriangularSpike(folder, atHead(0.48, 0.54, -0.66, -154, 0, -28), 0.32, 0.48, 0.18, c)
	elseif style == "NobaraBob" then
		addBaseCap(0.42, 1.08)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "BobSide", Vector3.new(0.32 * sx, 0.92 * sy, 0.56 * sz), atHead(0.68 * side, 0.12, -0.04, 0, 0, -4 * side), c)
		end
		makePart(folder, "Bangs", Vector3.new(1.28 * sx, 0.28 * sy, 0.16), atHead(0, 0.46, -0.70), c)
	elseif style == "MiwaStraightBlue" then
		addBaseCap(0.40, 1.48)
		makePart(folder, "BluntBangs", Vector3.new(1.32 * sx, 0.28 * sy, 0.18), atHead(0, 0.46, -0.70), c)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "LongSide", Vector3.new(0.28 * sx, 1.42 * sy, 0.46 * sz), atHead(0.68 * side, -0.14, -0.04), c)
		end
	elseif style == "PandaHead" then
		for _, side in ipairs({ -1, 1 }) do
			makeSphereMeshPart(folder, "PandaEar", Vector3.new(0.52, 0.52, 0.36), atHead(0.66 * side, 0.66, 0.04), c)
		end
	elseif style == "TojiStraightBangs" then
		addBaseCap(0.42, 0.94)
		for i = -2, 2 do
			addTriangularSpike(folder, atHead(i * 0.26, 0.56, -0.68, -162, 0, -i * 6), 0.28, 0.52, 0.18, c)
		end
	end
end

local function buildAnimeOutfit(
	parent: Instance,
	torsoCF: CFrame,
	torsoSize: Vector3,
	leftArmCF: CFrame,
	rightArmCF: CFrame,
	spec: UnitVisualSpec
)
	local folder = Instance.new("Folder")
	folder.Name = "OutfitDetails"
	folder.Parent = parent

	local sx = torsoSize.X / 2.0
	local sy = torsoSize.Y / 2.0
	local frontZ = -(torsoSize.Z * 0.5)
	local style = spec.OutfitStyle
	local p = spec.OutfitPrimary
	local a = spec.OutfitAccent

	local function onChest(x: number, y: number, zOff: number, rz: number?): CFrame
		local cf = torsoCF * CFrame.new(x * sx, y * sy, frontZ - zOff)
		if rz and rz ~= 0 then
			cf = cf * CFrame.Angles(0, 0, math.rad(rz))
		end
		return cf
	end

	-- Neck & Chin shadow
	makeCylinderY(folder, "Neck", 0.56 * sx, 0.46 * sy, torsoCF * CFrame.new(0, 1.05 * sy, 0), spec.SkinColor)

	if style == "GiOrangeBlue" or style == "GiInvertedBlue" or style == "GiPurpleDemon" or style == "GiBlueTornUI" then
		-- V-neck undershirt + crisp martial arts gi lapels + sash belt + sleeve trims!
		local underCol = if style == "GiPurpleDemon" then Color3.fromRGB(28, 30, 44) else a
		addTriangularSpike(folder, onChest(0, 1.00, 0.02) * CFrame.Angles(0, 0, math.rad(180)), 0.88 * sx, 0.78 * sy, 0.10, underCol)
		-- Skin chest triangle above undershirt
		addTriangularSpike(folder, onChest(0, 1.01, 0.04) * CFrame.Angles(0, 0, math.rad(180)), 0.58 * sx, 0.36 * sy, 0.10, spec.SkinColor)
		-- Gi sash belt
		local beltCol = a
		makePart(folder, "GiBelt", Vector3.new(2.08 * sx, 0.30 * sy, torsoSize.Z + 0.08), torsoCF * CFrame.new(0, -0.68 * sy, 0), beltCol)
		makePart(folder, "BeltKnot", Vector3.new(0.28 * sx, 0.34 * sy, 0.10), onChest(0.18, -0.74, 0.06, -12), beltCol)
		-- Wristbands on forearms
		for _, armCF in ipairs({ leftArmCF, rightArmCF }) do
			makePart(folder, "Wristband", Vector3.new(0.84 * sx, 0.30 * sy, 0.84 * sx), armCF * CFrame.new(0, -0.58 * sy, 0), beltCol)
		end
	elseif style == "GiGreenShoulder" then
		makePart(folder, "SashStrap", Vector3.new(0.62 * sx, 2.08 * sy, torsoSize.Z + 0.08), torsoCF * CFrame.new(-0.34 * sx, 0, 0) * CFrame.Angles(0, 0, math.rad(28)), p)
		makePart(folder, "GoldBelt", Vector3.new(2.08 * sx, 0.28 * sy, torsoSize.Z + 0.08), torsoCF * CFrame.new(0, -0.68 * sy, 0), a)
	elseif style == "SaiyanArmor" or style == "SaiyanArmorEgo" then
		-- Ribbed chestplate + gold shoulder straps + flared shoulder pauldrons
		local strapCol = Color3.fromRGB(245, 198, 52)
		makePart(folder, "ArmorPlate", Vector3.new(1.86 * sx, 1.48 * sy, torsoSize.Z + 0.12), torsoCF * CFrame.new(0, 0.14 * sy, 0), p)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "GoldStrap", Vector3.new(0.32 * sx, 1.24 * sy, torsoSize.Z + 0.16), torsoCF * CFrame.new(0.46 * side * sx, 0.44 * sy, 0), strapCol)
			makePart(folder, "HipFlap", Vector3.new(0.76 * sx, 0.44 * sy, 0.20), torsoCF * CFrame.new(0.54 * side * sx, -0.82 * sy, -0.48) * CFrame.Angles(math.rad(-14), 0, 0), p)
		end
		makePart(folder, "AbRib1", Vector3.new(1.24 * sx, 0.12 * sy, 0.06), onChest(0, -0.22, 0.08), strapCol)
		makePart(folder, "AbRib2", Vector3.new(1.24 * sx, 0.12 * sy, 0.06), onChest(0, -0.44, 0.08), strapCol)
	elseif style == "CapsuleJacket" then
		-- Popped jacket collar + dark undershirt + diagonal sword strap
		makePart(folder, "DarkShirt", Vector3.new(0.62 * sx, 1.65 * sy, 0.10), onChest(0, 0.15, 0.03), a)
		makePart(folder, "CollarL", Vector3.new(0.42 * sx, 0.42 * sy, 0.32), torsoCF * CFrame.new(0.58 * sx, 0.96 * sy, -0.26) * CFrame.Angles(0, 0, math.rad(-14)), p)
		makePart(folder, "CollarR", Vector3.new(0.42 * sx, 0.42 * sy, 0.32), torsoCF * CFrame.new(-0.58 * sx, 0.96 * sy, -0.26) * CFrame.Angles(0, 0, math.rad(14)), p)
		makePart(folder, "SwordStrap", Vector3.new(0.24 * sx, 2.20 * sy, torsoSize.Z + 0.10), torsoCF * CFrame.Angles(0, 0, math.rad(-38)), Color3.fromRGB(168, 72, 48))
	elseif style == "PiccoloCape" then
		-- Signature wide stiff white Namekian cape + high white collar over purple gi!
		makePart(folder, "CapeShoulders", Vector3.new(3.45 * sx, 0.62 * sy, 1.38), torsoCF * CFrame.new(0, 0.78 * sy, 0.08), p)
		makePart(folder, "CapeBack", Vector3.new(2.85 * sx, 2.35 * sy, 0.34), torsoCF * CFrame.new(0, -0.18 * sy, 0.64), p)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "HighCollar", Vector3.new(0.48 * sx, 0.64 * sy, 0.82), torsoCF * CFrame.new(0.76 * side * sx, 1.12 * sy, 0.02) * CFrame.Angles(0, 0, math.rad(-18 * side)), p)
		end
		makePart(folder, "PurpleChest", Vector3.new(0.84 * sx, 1.48 * sy, 0.14), onChest(0, 0.10, 0.04), a)
	elseif style == "BrolyPeltChest" then
		-- Bare muscular chest with diagonal scar + green pelt waist + collar
		makePart(folder, "ChestScar", Vector3.new(1.18 * sx, 0.08 * sy, 0.04), onChest(0.05, 0.36, 0.03, -24), Color3.fromRGB(178, 86, 82))
		makePart(folder, "GreenPelt", Vector3.new(2.14 * sx, 0.68 * sy, torsoSize.Z + 0.14), torsoCF * CFrame.new(0, -0.68 * sy, 0), p)
	elseif style == "LuffyOpenRed" or style == "LuffyNikaWhite" then
		-- Open vest revealing skin chest + iconic X scar + waist sash!
		makePart(folder, "OpenChest", Vector3.new(0.82 * sx, 1.42 * sy, 0.08), onChest(0, 0.22, 0.02), spec.SkinColor)
		makePart(folder, "XScar1", Vector3.new(0.68 * sx, 0.08 * sy, 0.04), onChest(0, 0.26, 0.06, 42), Color3.fromRGB(168, 72, 72))
		makePart(folder, "XScar2", Vector3.new(0.68 * sx, 0.08 * sy, 0.04), onChest(0, 0.26, 0.06, -42), Color3.fromRGB(168, 72, 72))
		makePart(folder, "WaistSash", Vector3.new(2.08 * sx, 0.36 * sy, torsoSize.Z + 0.08), torsoCF * CFrame.new(0, -0.70 * sy, 0), a)
		for row = 0, 1 do
			makeCylinderZ(folder, "Btn", 0.14, 0.06, onChest(-0.48, 0.40 - row * 0.44, 0.04), Color3.fromRGB(250, 204, 62))
		end
	elseif style == "ZoroCoatSash" then
		makePart(folder, "ZoroChest", Vector3.new(0.74 * sx, 1.32 * sy, 0.08), onChest(0, 0.24, 0.02), spec.SkinColor)
		makePart(folder, "ZoroChestScar", Vector3.new(0.88 * sx, 0.07 * sy, 0.04), onChest(0, 0.26, 0.06, -38), Color3.fromRGB(168, 72, 72))
		makePart(folder, "RedSash", Vector3.new(2.10 * sx, 0.42 * sy, torsoSize.Z + 0.08), torsoCF * CFrame.new(0, -0.72 * sy, 0), a)
	elseif style == "PirateCloakOpen" then
		makePart(folder, "OpenShirt", Vector3.new(0.76 * sx, 1.56 * sy, 0.08), onChest(0, 0.18, 0.02), a)
		makePart(folder, "CloakBack", Vector3.new(2.90 * sx, 2.15 * sy, 0.30), torsoCF * CFrame.new(0, 0.05 * sy, 0.56), p)
		for _, side in ipairs({ -1, 1 }) do
			makePart(folder, "Epaulet", Vector3.new(0.88 * sx, 0.22 * sy, 0.96), torsoCF * CFrame.new(1.24 * side * sx, 0.98 * sy, 0), Color3.fromRGB(250, 204, 64))
		end
	elseif style == "LawHoodie" then
		makePart(folder, "HoodCollar", Vector3.new(1.88 * sx, 0.36 * sy, 1.24), torsoCF * CFrame.new(0, 0.88 * sy, 0.04), a)
		makePart(folder, "HeartEmblem", Vector3.new(0.56 * sx, 0.56 * sy, 0.06), onChest(0, 0.14, 0.04), a)
	elseif style == "KaidoFurs" then
		makePart(folder, "PurpleSash", Vector3.new(2.14 * sx, 0.52 * sy, torsoSize.Z + 0.12), torsoCF * CFrame.new(0, -0.66 * sy, 0), p)
		makePart(folder, "RopeBelt", Vector3.new(2.22 * sx, 0.24 * sy, torsoSize.Z + 0.18), torsoCF * CFrame.new(0, -0.44 * sy, 0), Color3.fromRGB(236, 224, 186))
		makePart(folder, "FeatherMantle", Vector3.new(2.90 * sx, 0.72 * sy, 1.32), torsoCF * CFrame.new(0, 0.74 * sy, 0.22), Color3.fromRGB(92, 48, 128))
	elseif style == "SanjiBlackSuit" or style == "NanamiTanSuit" then
		addTriangularSpike(folder, onChest(0, 0.98, 0.02) * CFrame.Angles(0, 0, math.rad(180)), 0.64 * sx, 0.88 * sy, 0.08, a)
		makePart(folder, "NeckTie", Vector3.new(0.18 * sx, 0.92 * sy, 0.06), onChest(0, 0.36, 0.05), if style == "NanamiTanSuit" then Color3.fromRGB(238, 212, 72) else Color3.fromRGB(22, 24, 34))
	elseif style == "JujutsuDark" or style == "JujutsuWhite" or style == "JujutsuTeacher" or style == "JujutsuRedHood" then
		-- High Jujutsu collar + gold button + optional red hood (Yuji)
		local colColor = if style == "JujutsuRedHood" then a else p
		makePart(folder, "HighCollar", Vector3.new(1.42 * sx, 0.34 * sy, 1.08), torsoCF * CFrame.new(0, 0.94 * sy, 0.02), colColor)
		makeCylinderZ(folder, "JJKBtn", 0.16, 0.06, onChest(-0.22, 0.62, 0.04), Color3.fromRGB(250, 204, 72))
		makePart(folder, "ZipLine", Vector3.new(0.06 * sx, 1.68 * sy, 0.04), onChest(0, 0.02, 0.03), OUTLINE_DARK)
	elseif style == "SukunaKimono" then
		makePart(folder, "KimonoLapelL", Vector3.new(0.32 * sx, 1.56 * sy, 0.10), onChest(0.24, 0.16, 0.03, -24), a)
		makePart(folder, "KimonoLapelR", Vector3.new(0.32 * sx, 1.56 * sy, 0.10), onChest(-0.24, 0.16, 0.03, 24), a)
		makePart(folder, "KimonoObi", Vector3.new(2.10 * sx, 0.42 * sy, torsoSize.Z + 0.10), torsoCF * CFrame.new(0, -0.64 * sy, 0), a)
	elseif style == "TojiTightShirt" then
		-- Compression shirt muscle line + crisp white belt
		makePart(folder, "ChestLine", Vector3.new(1.10 * sx, 0.05 * sy, 0.04), onChest(0, 0.24, 0.03), OUTLINE_DARK)
	end
end

local function buildBackAccessory(parent: Instance, torsoCF: CFrame, spec: UnitVisualSpec)
	local acc = spec.BackAccessory
	if acc == "None" then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "BackAccessory"
	folder.Parent = parent

	if acc == "TrunksSword" or acc == "YutaKatana" or acc == "MiwaKatana" or acc == "LawKikoku" or acc == "ShanksGryphon" or acc == "RogerAceCutlass" or acc == "NanamiCleaver" then
		-- Diagonal sword hilt rising behind right shoulder (+X, viewer top-left like Trunks in Image 2!)
		local swordCF = torsoCF * CFrame.new(0.25, 0.15, 0.66) * CFrame.Angles(0, 0, math.rad(-34))
		local scabbardCol = if acc == "LawKikoku" then Color3.fromRGB(122, 34, 48)
			elseif acc == "NanamiCleaver" then Color3.fromRGB(238, 232, 214)
			else Color3.fromRGB(48, 62, 118)
		local guardCol = if acc == "LawKikoku" then Color3.fromRGB(246, 246, 250)
			elseif acc == "TrunksSword" then Color3.fromRGB(245, 198, 56)
			else Color3.fromRGB(224, 186, 68)
		local hiltCol = if acc == "TrunksSword" then Color3.fromRGB(204, 48, 52) else Color3.fromRGB(32, 34, 44)

		makePart(folder, "Scabbard", Vector3.new(0.28, 3.6, 0.16), swordCF * CFrame.new(0, -0.5, 0), scabbardCol)
		makePart(folder, "Crossguard", Vector3.new(0.88, 0.16, 0.26), swordCF * CFrame.new(0, 1.32, 0), guardCol)
		makePart(folder, "Grip", Vector3.new(0.18, 0.78, 0.18), swordCF * CFrame.new(0, 1.76, 0), hiltCol)
		makeSphereMeshPart(folder, "Pommel", Vector3.new(0.26, 0.26, 0.26), swordCF * CFrame.new(0, 2.20, 0), guardCol)
	elseif acc == "ZoroThreeSwords" then
		for i, col in ipairs({ Color3.fromRGB(245, 248, 255), Color3.fromRGB(168, 72, 232), Color3.fromRGB(214, 48, 56) }) do
			local swordCF = torsoCF * CFrame.new(-0.85, -0.45 + (i - 2) * 0.22, 0.62) * CFrame.Angles(0, 0, math.rad(48 + i * 7))
			makePart(folder, "KatanaScabbard", Vector3.new(0.18, 3.3, 0.14), swordCF, Color3.fromRGB(24, 28, 36))
			makePart(folder, "KatanaHilt", Vector3.new(0.14, 0.72, 0.14), swordCF * CFrame.new(0, 1.95, 0), col)
			makeCylinderY(folder, "Tsuba", 0.36, 0.08, swordCF * CFrame.new(0, 1.62, 0), Color3.fromRGB(245, 204, 62))
		end
	elseif acc == "KaidoKanabo" then
		local clubCF = torsoCF * CFrame.new(0.35, 0.35, 0.78) * CFrame.Angles(0, 0, math.rad(-28))
		makeCylinderY(folder, "KanaboShaft", 0.56, 4.4, clubCF, Color3.fromRGB(52, 58, 72))
		for k = 1, 5 do
			makePart(folder, "Spike", Vector3.new(0.76, 0.14, 0.14), clubCF * CFrame.new(0, 0.4 + k * 0.36, 0), Color3.fromRGB(203, 213, 225))
		end
	elseif acc == "NamiClimaTact" then
		local staffCF = torsoCF * CFrame.new(0.25, 0.15, 0.66) * CFrame.Angles(0, 0, math.rad(-32))
		makeCylinderY(folder, "Staff", 0.16, 4.2, staffCF, Color3.fromRGB(56, 178, 245))
		makeSphereMeshPart(folder, "StaffOrb", Vector3.new(0.42, 0.42, 0.42), staffCF * CFrame.new(0, 2.0, 0), Color3.fromRGB(250, 204, 62))
	elseif acc == "TojiWormSpear" then
		-- Inventory Curse worm coiled diagonally across shoulder + Inverted Spear!
		local wormCol = Color3.fromRGB(168, 128, 186)
		for i = -3, 3 do
			makeSphereMeshPart(
				folder,
				"WormSeg",
				Vector3.new(0.54, 0.50, 0.50),
				torsoCF * CFrame.new(-i * 0.28, 0.12 + i * 0.24, -0.52 + math.abs(i) * 0.12),
				wormCol
			)
		end
		local spearCF = torsoCF * CFrame.new(0.35, 0.25, 0.68) * CFrame.Angles(0, 0, math.rad(-34))
		makePart(folder, "SpearBlade", Vector3.new(0.34, 1.4, 0.12), spearCF * CFrame.new(0, 1.5, 0), Color3.fromRGB(218, 238, 255))
		makePart(folder, "SpearHilt", Vector3.new(0.16, 1.1, 0.16), spearCF * CFrame.new(0, 0.4, 0), Color3.fromRGB(48, 52, 68))
	elseif acc == "ShadowHalo" or acc == "RikaHalo" then
		local haloCol = if acc == "ShadowHalo" then Color3.fromRGB(142, 86, 245) else Color3.fromRGB(216, 108, 255)
		makeCylinderZ(folder, "AuraRing", 3.6, 0.10, torsoCF * CFrame.new(0, 1.1, 0.95), haloCol, Enum.Material.Neon, 0.35)
	end
end

-- ============================================================================
-- 4. TEMPLATE CACHE & SMART ASSET MODEL INTEGRATION
-- ============================================================================
local function suppressBustNeon(model: Model)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Material == Enum.Material.Neon then
			desc.Material = Enum.Material.SmoothPlastic
		end
	end
end

local function buildProceduralUnitTemplate(unitId: string, isBustOnly: boolean): Model
	local cache = if isBustOnly then cachedBustTemplates else cachedFullTemplates
	if cache[unitId] then
		return cache[unitId]
	end

	local spec = getFallbackSpec(unitId)
	local scale = spec.BodyScale or 1.0

	local model = Instance.new("Model")
	model.Name = unitId .. (if isBustOnly then "_Bust" else "_Full")

	local root = makePart(
		model,
		"HumanoidRootPart",
		Vector3.new(2, 2, 1) * scale,
		CFrame.new(0, 3 * scale, 0),
		spec.OutfitPrimary,
		Enum.Material.SmoothPlastic,
		1
	)
	model.PrimaryPart = root

	local torsoCF = CFrame.new(0, 3.0 * scale, 0)
	local torsoSize = Vector3.new(2.0, 2.0, 1.0) * scale
	local upperTorso = makePart(model, "UpperTorso", Vector3.new(1.96, 1.38, 0.98) * scale, CFrame.new(0, 3.31 * scale, 0), spec.OutfitPrimary)
	makePart(model, "LowerTorso", Vector3.new(1.84, 0.64, 0.92) * scale, CFrame.new(0, 2.30 * scale, 0), spec.OutfitPrimary)

	local headCF = CFrame.new(0, 4.72 * scale, 0)
	local headSize = Vector3.new(1.42, 1.38, 1.36) * scale
	makePart(model, "Head", headSize, headCF, spec.SkinColor)

	-- Ears
	for _, side in ipairs({ -1, 1 }) do
		makePart(
			model,
			"Ear",
			Vector3.new(0.16, 0.32, 0.26) * scale,
			headCF * CFrame.new(0.75 * side * scale, -0.04 * scale, 0),
			spec.SkinColor
		)
	end

	-- Articulated R15 Arms (UpperArm -> LowerArm -> Hand; short-sleeve/sleeveless fighters show bare forearms)
	local hasBareForearms = spec.OutfitStyle == "GiOrangeBlue"
		or spec.OutfitStyle == "GiPurpleDemon"
		or spec.OutfitStyle == "GiBlueTornUI"
		or spec.OutfitStyle == "GiGreenShoulder"
		or spec.OutfitStyle == "LuffyOpenRed"
		or spec.OutfitStyle == "LuffyNikaWhite"
		or spec.OutfitStyle == "ZoroCoatSash"
		or spec.OutfitStyle == "BrolyPeltChest"
		or spec.OutfitStyle == "TojiTightShirt"
	local isFullySleeveless = spec.OutfitStyle == "BrolyPeltChest"
		or spec.OutfitStyle == "GiGreenShoulder"
		or spec.OutfitStyle == "GiBlueTornUI"
	local upperArmCol = if isFullySleeveless then spec.SkinColor else spec.OutfitPrimary
	local lowerArmCol = if hasBareForearms then spec.SkinColor else spec.OutfitPrimary

	local function buildR15Arm(prefix: string, side: number): CFrame
		local shoulderPivot = CFrame.new(1.44 * side * scale, 3.92 * scale, 0) * CFrame.Angles(0, 0, math.rad(7 * side))
		local upperCF = shoulderPivot * CFrame.new(0, -0.47 * scale, 0)
		makePart(model, prefix .. "UpperArm", Vector3.new(0.84, 0.94, 0.84) * scale, upperCF, upperArmCol)

		local elbowPivot = shoulderPivot * CFrame.new(0, -0.90 * scale, 0) * CFrame.Angles(math.rad(-10), 0, math.rad(-2 * side))
		local lowerCF = elbowPivot * CFrame.new(0, -0.39 * scale, 0)
		makePart(model, prefix .. "LowerArm", Vector3.new(0.76, 0.78, 0.76) * scale, lowerCF, lowerArmCol)

		local handCF = elbowPivot * CFrame.new(0, -0.90 * scale, 0)
		makePart(model, prefix .. "Hand", Vector3.new(0.70, 0.34, 0.70) * scale, handCF, spec.SkinColor)

		return elbowPivot * CFrame.new(0, -0.04 * scale, 0)
	end

	local leftArmCF = buildR15Arm("Left", -1)
	local rightArmCF = buildR15Arm("Right", 1)

	if not isBustOnly then
		local bootCol = if spec.OutfitStyle == "SaiyanArmor" or spec.OutfitStyle == "SaiyanArmorEgo"
			then Color3.fromRGB(244, 246, 252)
			else Color3.fromRGB(28, 30, 40)
		for _, legDef in ipairs({ { Prefix = "Left", Side = -1 }, { Prefix = "Right", Side = 1 } }) do
			local xPos = 0.50 * legDef.Side * scale
			makePart(model, legDef.Prefix .. "UpperLeg", Vector3.new(0.88, 0.92, 0.88) * scale, CFrame.new(xPos, 1.54 * scale, 0), spec.PantsColor)
			makePart(model, legDef.Prefix .. "LowerLeg", Vector3.new(0.80, 0.78, 0.80) * scale, CFrame.new(xPos, 0.72 * scale, 0), spec.PantsColor)
			makePart(model, legDef.Prefix .. "Foot", Vector3.new(0.88, 0.28, 1.02) * scale, CFrame.new(xPos, 0.22 * scale, -0.05 * scale), bootCol)
		end
	end

	buildAnimeFace(model, headCF, headSize, spec)
	buildAnimeHair(model, headCF, headSize, spec)
	buildAnimeOutfit(model, torsoCF, torsoSize, leftArmCF, rightArmCF, spec)
	buildBackAccessory(model, upperTorso.CFrame * CFrame.new(0, -0.31 * scale, 0), spec)

	if isBustOnly then
		suppressBustNeon(model)
	end

	cache[unitId] = model
	return model
end

local function hasTexturedHeadAccessory(model: Model): boolean
	for _, acc in ipairs(model:GetChildren()) do
		if acc:IsA("Accessory") then
			local lowerName = string.lower(acc.Name)
			if string.find(lowerName, "head", 1, true) or string.find(lowerName, "mask", 1, true) then
				for _, desc in ipairs(acc:GetDescendants()) do
					if desc:IsA("MeshPart") and desc.TextureID ~= "" then
						return true
					end
				end
			end
		end
	end
	return false
end

local function sanitizeViewportParts(model: Model, defaultSkinColor: Color3)
	local preserveHiddenHead = hasTexturedHeadAccessory(model) or model:GetAttribute("HideBaseHead") == true
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("MeshPart") then
			local sa = desc:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				-- Preserve AlphaMode.Overlay base colors (e.g. Panda dark fur/limbs), brightening only near-black/Default PBR base tints
				if sa.AlphaMode ~= Enum.AlphaMode.Overlay or (desc.Color.R + desc.Color.G + desc.Color.B) < 0.08 then
					desc.Color = Color3.new(1, 1, 1)
				end
			elseif desc.TextureID ~= "" and (desc.Color.R + desc.Color.G + desc.Color.B) < 0.08 then
				desc.Color = Color3.new(1, 1, 1)
			end
		elseif desc:IsA("SpecialMesh") then
			if desc.TextureId ~= "" and desc.VertexColor.Magnitude < 0.05 then
				desc.VertexColor = Vector3.new(1, 1, 1)
			end
		end
	end

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		if (head.Color.R + head.Color.G + head.Color.B) < 0.08 then
			head.Color = defaultSkinColor
		end
		if preserveHiddenHead then
			head.Transparency = 1
			for _, hd in ipairs(head:GetDescendants()) do
				if hd:IsA("Decal") or hd:IsA("Texture") then
					hd.Transparency = 1
				end
			end
		else
			head.Transparency = 0
		end
	end
end

local function sanitizeAndPrepareAssetRig(sourceModel: Model, unitId: string, isBustOnly: boolean): Model?
	local isR15Catalog = sourceModel:GetAttribute("IsCatalogR15") == true
		or sourceModel:FindFirstChild("UpperTorso") ~= nil
	local isCustomArtistAsset = isR15Catalog
		or sourceModel:GetAttribute("IsArtistModel") == true
		or sourceModel:GetAttribute("UseInPortraits") == true
	if not isCustomArtistAsset then
		for _, desc in ipairs(sourceModel:GetDescendants()) do
			if
				desc:IsA("MeshPart")
				or desc:IsA("SpecialMesh")
				or desc:IsA("Decal")
				or desc:IsA("Texture")
				or desc:IsA("SurfaceAppearance")
				or desc:IsA("Shirt")
				or desc:IsA("Pants")
				or desc:IsA("Accessory")
			then
				isCustomArtistAsset = true
				break
			end
		end
	end

	-- Use custom artist / Catalog R15 rigs whenever present; otherwise use our cached procedural rigs
	if not isCustomArtistAsset then
		return nil
	end

	local cloned = sourceModel:Clone()
	cloned.Name = unitId .. (if isBustOnly then "_AssetBust" else "_AssetFull")

	if isR15Catalog then
		local root = cloned.PrimaryPart or cloned:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			cloned.PrimaryPart = root
			root.Transparency = 1
		end
		for _, desc in ipairs(cloned:GetDescendants()) do
			if
				desc:IsA("Script")
				or desc:IsA("LocalScript")
				or desc:IsA("Sound")
				or desc:IsA("BillboardGui")
				or desc:IsA("SurfaceGui")
				or desc:IsA("ParticleEmitter")
				or desc:IsA("Beam")
				or desc:IsA("Trail")
			then
				desc:Destroy()
			elseif desc:IsA("BasePart") then
				desc.CanCollide = false
				desc.Massless = true
				desc.Anchored = (desc == root)
			end
		end

		cloned:SetAttribute("IsCatalogR15", true)
		sanitizeViewportParts(cloned, getFallbackSpec(unitId).SkinColor)
		if isBustOnly then
			suppressBustNeon(cloned)
		end
		local bbCF, bbSize = cloned:GetBoundingBox()
		local minY = bbCF.Position.Y - bbSize.Y * 0.5
		if root and root:IsA("BasePart") then
			local deltaY = -minY
			local newOrigin = Vector3.new(0, root.Position.Y + deltaY, 0)
			cloned:PivotTo(CFrame.new(newOrigin))
		else
			cloned:PivotTo(CFrame.new(0, bbSize.Y * 0.5, 0))
		end
		return cloned
	end

	for _, desc in ipairs(cloned:GetDescendants()) do
		if
			desc:IsA("Script")
			or desc:IsA("LocalScript")
			or desc:IsA("Sound")
			or desc:IsA("BillboardGui")
			or desc:IsA("SurfaceGui")
			or desc:IsA("ParticleEmitter")
			or desc:IsA("Beam")
			or desc:IsA("Trail")
			or desc:IsA("WeldConstraint")
			or desc:IsA("Motor6D")
		then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			if desc.Name == "HumanoidRootPart" then
				desc.Transparency = 1
			end
		end
	end

	local spec = getFallbackSpec(unitId)
	sanitizeViewportParts(cloned, spec.SkinColor)
	local head = cloned:FindFirstChild("Head")
	local torso = cloned:FindFirstChild("Torso")
	if head and head:IsA("BasePart") then
		local hasFace = cloned:FindFirstChild("FaceDetails") ~= nil or head:FindFirstChildOfClass("Decal") ~= nil
		if not hasFace then
			buildAnimeFace(cloned, head.CFrame, head.Size, spec)
		end
	end

	if torso and torso:IsA("BasePart") and not cloned:FindFirstChild("OutfitDetails") then
		local lArm = cloned:FindFirstChild("LeftArm")
		local rArm = cloned:FindFirstChild("RightArm")
		local lCF = if lArm and lArm:IsA("BasePart") then lArm.CFrame else torso.CFrame * CFrame.new(-1.45, 0, 0)
		local rCF = if rArm and rArm:IsA("BasePart") then rArm.CFrame else torso.CFrame * CFrame.new(1.45, 0, 0)
		buildAnimeOutfit(cloned, torso.CFrame, torso.Size, lCF, rCF, spec)
	end

	if isBustOnly then
		for _, legName in ipairs({ "LeftLeg", "RightLeg", "Left Leg", "Right Leg" }) do
			local leg = cloned:FindFirstChild(legName)
			if leg then
				leg:Destroy()
			end
		end
		suppressBustNeon(cloned)
	end

	-- Re-center X/Z to origin while preserving ground height so feet rest cleanly on pedestal
	local root = cloned.PrimaryPart or cloned:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		cloned.PrimaryPart = root
		local _, bbSize = cloned:GetBoundingBox()
		local yTarget = if isBustOnly then 3.0 else (bbSize.Y * 0.5)
		cloned:PivotTo(CFrame.new(0, yTarget, 0))
	end

	return cloned
end

local function asStudioPortraitModel(inst: Instance?): Model?
	if inst and inst:IsA("Model") and inst:GetAttribute("UseStudioPortraitModel") == true then
		return inst
	end
	return nil
end

local function findExternalUnitSource(unitId: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end

	local def = GameConfig.Units[unitId]
	local units = assets:FindFirstChild("Units")
	if units then
		local direct = asStudioPortraitModel(units:FindFirstChild(unitId))
		if direct then
			return direct
		end
		if def then
			if type(def.Id) == "string" then
				local byId = asStudioPortraitModel(units:FindFirstChild(def.Id))
				if byId then
					return byId
				end
			end
			if type(def.Name) == "string" then
				local byName = asStudioPortraitModel(units:FindFirstChild(def.Name))
				if byName then
					return byName
				end
			end
			if type(def.CharacterKey) == "string" then
				local byKey = asStudioPortraitModel(units:FindFirstChild(def.CharacterKey))
				if byKey then
					return byKey
				end
			end
		end
	end

	local unitModels = assets:FindFirstChild("UnitModels")
	if unitModels then
		local fallback = asStudioPortraitModel(unitModels:FindFirstChild(unitId))
		if fallback then
			return fallback
		end
		if def and type(def.Id) == "string" then
			local byIdFallback = asStudioPortraitModel(unitModels:FindFirstChild(def.Id))
			if byIdFallback then
				return byIdFallback
			end
		end
	end
	return nil
end

local function acquireRigModel(unitId: string, isBustOnly: boolean): (Model, boolean)
	local def = GameConfig.Units[unitId]
	local canonicalId = if def and type(def.Id) == "string" then def.Id else unitId

	local assetCache = if isBustOnly then cachedAssetBustTemplates else cachedAssetFullTemplates
	if assetCache[canonicalId] then
		return assetCache[canonicalId]:Clone(), true
	end

	local external = findExternalUnitSource(canonicalId)
	if external then
		local prepared = sanitizeAndPrepareAssetRig(external, canonicalId, isBustOnly)
		if prepared then
			assetCache[canonicalId] = prepared
			return prepared:Clone(), true
		end
	end

	local proc = buildProceduralUnitTemplate(canonicalId, isBustOnly)
	return proc:Clone(), false
end

local function mountRigInViewport(vf: ViewportFrame, rig: Model)
	if rig:GetAttribute("IsCatalogR15") == true or rig:FindFirstChild("UpperTorso") ~= nil then
		local worldModel = Instance.new("WorldModel")
		worldModel.Name = "RigWorld"
		worldModel.Parent = vf
		-- UnitModelFactory already binds WrapLayer skinning & joints inside Workspace at build time;
		-- keep the pre-bound rig intact here so WorldModel never resets deformed heads/suits.
		rig.Parent = worldModel
	else
		rig.Parent = vf
	end
end

local function applySilhouetteLook(model: Model)
	local faceFolder = model:FindFirstChild("FaceDetails")
	if faceFolder then
		faceFolder:Destroy()
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Decal") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			if desc.Name == "HumanoidRootPart" or desc.Transparency >= 0.99 then
				desc.Transparency = 1
			else
				desc.Color = UITheme.Colors.SilhouetteBlack
				desc.Material = Enum.Material.SmoothPlastic
				desc.Transparency = 0
			end
		end
	end
end

-- ============================================================================
-- 5. INSPECTOR PEDESTAL & EVOLVED AURA
-- ============================================================================
local function attachInspectorPedestal(model: Model, scale: number)
	local folder = Instance.new("Folder")
	folder.Name = "InspectorPedestal"
	folder.Parent = model

	local baseY = 0.06
	-- Subtle dark ground shadow disc beneath feet so hero stands open and clean
	makeCylinderY(
		folder,
		"SummonShadowDisc",
		5.0 * scale,
		0.025,
		CFrame.new(0, baseY - 0.03, 0),
		Color3.fromRGB(14, 18, 28),
		Enum.Material.SmoothPlastic,
		0.56
	)

	local function buildFlatRing(
		ringName: string,
		radius: number,
		thicknessW: number,
		height: number,
		yPos: number,
		segments: number,
		color: Color3,
		transparency: number
	)
		local segLen = 2 * radius * math.tan(math.pi / segments) + thicknessW * 0.45
		for i = 0, segments - 1 do
			local angle = (i / segments) * (math.pi * 2)
			local cf = CFrame.Angles(0, angle, 0) * CFrame.new(0, yPos, -radius)
			makePart(
				folder,
				string.format("%s_%d", ringName, i),
				Vector3.new(segLen, height, thicknessW),
				cf,
				color,
				Enum.Material.Neon,
				transparency
			)
		end
	end

	local amberGold = Color3.fromRGB(204, 146, 52)
	local softAmber = Color3.fromRGB(224, 174, 86)
	local warmSparkle = Color3.fromRGB(236, 194, 114)

	local outerR = 2.40 * scale
	local innerR = 1.58 * scale
	local coreR = 0.76 * scale

	-- Refined warm amber-gold rings with soft transparency
	buildFlatRing("OuterMagicRing", outerR, 0.05 * scale, 0.024, baseY + 0.02, 28, amberGold, 0.34)
	buildFlatRing("OuterMagicHalo", outerR + 0.08 * scale, 0.085 * scale, 0.018, baseY + 0.01, 24, softAmber, 0.78)
	buildFlatRing("InnerMagicRing", innerR, 0.038 * scale, 0.022, baseY + 0.025, 24, softAmber, 0.42)
	buildFlatRing("CoreMagicRing", coreR, 0.032 * scale, 0.022, baseY + 0.03, 16, amberGold, 0.48)

	-- 8 symmetrical radial rune spokes flat on floor
	local spokeStart = coreR * 0.85
	local spokeLen = outerR - spokeStart
	local spokeMidR = spokeStart + spokeLen * 0.5
	local nodeR = (outerR + innerR) * 0.5
	for i = 0, 7 do
		local rotY = CFrame.Angles(0, math.rad(i * 45), 0)
		makePart(
			folder,
			string.format("RuneSpoke_%d", i),
			Vector3.new(0.034 * scale, 0.018, spokeLen),
			rotY * CFrame.new(0, baseY + 0.024, -spokeMidR),
			softAmber,
			Enum.Material.Neon,
			0.48
		)
		-- Diamond glyph accents at 45-degree intervals
		makePart(
			folder,
			string.format("RuneNode_%d", i),
			Vector3.new(0.10 * scale, 0.022, 0.10 * scale),
			rotY * CFrame.new(0, baseY + 0.03, -nodeR) * CFrame.Angles(0, math.rad(45), 0),
			amberGold,
			Enum.Material.Neon,
			0.38
		)
	end

	-- Low-hovering subtle warm-gold sparkle motes around boots/feet only
	local sparkles = {
		{ deg = 28, r = 2.00, y = 0.24, s = 0.06, tr = 0.44 },
		{ deg = 95, r = 1.80, y = 0.40, s = 0.05, tr = 0.50 },
		{ deg = 152, r = 2.12, y = 0.18, s = 0.07, tr = 0.42 },
		{ deg = 215, r = 1.88, y = 0.48, s = 0.05, tr = 0.52 },
		{ deg = 278, r = 2.06, y = 0.28, s = 0.06, tr = 0.45 },
		{ deg = 335, r = 1.74, y = 0.36, s = 0.05, tr = 0.48 },
	}
	for idx, sp in ipairs(sparkles) do
		local sz = sp.s * scale
		local cf = CFrame.Angles(0, math.rad(sp.deg), 0)
			* CFrame.new(0, sp.y * scale, -sp.r * scale)
			* CFrame.Angles(math.rad(45), math.rad(45), 0)
		makePart(folder, string.format("MagicSparkle_%d", idx), Vector3.new(sz, sz, sz), cf, warmSparkle, Enum.Material.Neon, sp.tr)
	end
end

local function attachEvolvedAura(model: Model, spec: UnitVisualSpec, scale: number)
	local folder = Instance.new("Folder")
	folder.Name = "EvolvedAura"
	folder.Parent = model

	local auraColor = spec.OutfitAccent
	makeCylinderY(
		folder,
		"EvoGroundRing",
		3.9 * scale,
		0.08,
		CFrame.new(0, 0.14, 0),
		auraColor,
		Enum.Material.Neon,
		0.30
	)
	for i = 1, 4 do
		local angle = math.rad((i - 1) * 90 + 45)
		local r = 1.65 * scale
		makePart(
			folder,
			"EvoShard_" .. tostring(i),
			Vector3.new(0.16, 0.95, 0.16) * scale,
			CFrame.new(math.cos(angle) * r, 0.9 * scale, math.sin(angle) * r) * CFrame.Angles(0, -angle, math.rad(-14)),
			auraColor,
			Enum.Material.Neon,
			0.25
		)
	end
end

-- ============================================================================
-- 6. ALL 21 3D ICON BUILDERS (MATCHING THE 4 REFERENCE MOCKUPS)
-- ============================================================================
local ICON_ALIASES: { [string]: string } = {
	Weapon = "SwordGear",
	Armor = "ArmorGear",
	Boots = "BootsGear",
	Necklace = "NecklaceGear",
	Sword = "SwordGear",
	Gold = "GoldCoin",
	Gems = "BlueDiamond",
	TrialShards = "FlameShard",
	RaidShards = "FlameShard",
	Lock = "Padlock",
	Pickaxe = "GoldPickaxe",
	Egg = "GoldenEgg",
	Trophy = "GoldTrophy",
	Star = "GoldStar",
	Settings = "GearCog",
}

local function buildPotionFlask(parent: Instance, liquidColor: Color3, glintColor: Color3)
	local rot = CFrame.Angles(math.rad(6), math.rad(-10), math.rad(-12))
	local glass = Color3.fromRGB(224, 242, 254)
	local cork = Color3.fromRGB(168, 108, 56)
	-- Dark outline backing
	makeSphereMeshPart(parent, "FlaskOutline", Vector3.new(2.26, 2.16, 1.50), rot * CFrame.new(0, -0.38, 0.14), OUTLINE_DARK)
	-- Outer glass bulb + inner glowing elixir
	makeSphereMeshPart(parent, "FlaskGlass", Vector3.new(2.04, 1.94, 1.84), rot * CFrame.new(0, -0.38, 0), glass, Enum.Material.Glass, 0.35)
	makeSphereMeshPart(parent, "FlaskElixir", Vector3.new(1.76, 1.66, 1.60), rot * CFrame.new(0, -0.44, 0), liquidColor, Enum.Material.Neon)
	-- Neck, lip & cork stopper
	makeCylinderY(parent, "Neck", 0.72, 0.74, rot * CFrame.new(0, 0.76, 0), glass, Enum.Material.Glass, 0.28)
	makeCylinderY(parent, "Lip", 0.94, 0.20, rot * CFrame.new(0, 1.06, 0), glass)
	makeCylinderY(parent, "Cork", 0.62, 0.42, rot * CFrame.new(0, 1.28, 0), cork)
	-- Bright highlight bubble
	makeSphereMeshPart(parent, "Glint", Vector3.new(0.42, 0.62, 0.24), rot * CFrame.new(0.48, -0.14, -0.78), glintColor, Enum.Material.Neon)
end

local function build3DStarGeometry(parent: Instance, radius: number, thickness: number, colors: { Color3 }, isNeon: boolean?)
	local mat = if isNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local centerCol = colors[1] or Color3.fromRGB(254, 240, 138)
	makeCylinderZ(parent, "StarCore", radius * 0.92, thickness * 1.15, CFrame.new(0, 0, 0), centerCol, mat)
	makeCylinderZ(parent, "StarOutline", radius * 1.10, thickness * 0.60, CFrame.new(0, 0, 0.16), OUTLINE_DARK)

	for i = 0, 4 do
		local deg = i * 72
		local col = colors[(i % #colors) + 1]
		local armCF = CFrame.Angles(0, 0, math.rad(deg)) * CFrame.new(0, radius * 0.42, 0)
		addTriangularSpike(parent, armCF, radius * 0.72, radius * 0.98, thickness, col, mat)
		addTriangularSpike(parent, armCF * CFrame.new(0, -0.02, 0.16), radius * 0.88, radius * 1.10, thickness * 0.55, OUTLINE_DARK)
	end
end

local function buildIconModel(canonicalType: string): Model
	if cachedIconTemplates[canonicalType] then
		return cachedIconTemplates[canonicalType]
	end

	local m = Instance.new("Model")
	m.Name = "Icon_" .. canonicalType

	local goldBright = Color3.fromRGB(253, 224, 71)
	local goldWarm = Color3.fromRGB(245, 158, 11)
	local goldDeep = Color3.fromRGB(180, 83, 9)

	if canonicalType == "GoldCoin" then
		local rot = CFrame.Angles(math.rad(6), math.rad(14), 0)
		makeCylinderZ(m, "Outline", 3.35, 0.35, rot * CFrame.new(0, 0, 0.14), OUTLINE_DARK)
		makeCylinderZ(m, "Rim", 3.05, 0.56, rot, goldWarm)
		makeCylinderZ(m, "Face", 2.40, 0.62, rot, goldBright)
		-- Embossed "C" emblem on coin front (+X is screen left, -X is screen right!)
		makePart(m, "C_Left", Vector3.new(0.32, 1.32, 0.14), rot * CFrame.new(0.36, 0, -0.34), goldDeep)
		makePart(m, "C_Top", Vector3.new(0.84, 0.30, 0.14), rot * CFrame.new(-0.04, 0.52, -0.34), goldDeep)
		makePart(m, "C_Bot", Vector3.new(0.84, 0.30, 0.14), rot * CFrame.new(-0.04, -0.52, -0.34), goldDeep)
	elseif canonicalType == "BlueDiamond" then
		local rot = CFrame.Angles(math.rad(6), math.rad(12), 0)
		local ice = Color3.fromRGB(186, 230, 253)
		local sky = Color3.fromRGB(56, 189, 248)
		local blue = Color3.fromRGB(14, 165, 233)
		local deep = Color3.fromRGB(29, 78, 216)
		-- Top crown
		makePart(m, "CrownCenter", Vector3.new(1.55, 0.85, 0.85), rot * CFrame.new(0, 0.72, 0), ice)
		makeWedge(m, "CrownL", Vector3.new(0.85, 0.85, 0.65), rot * CFrame.new(-1.10, 0.72, 0) * CFrame.Angles(0, math.rad(90), 0), sky)
		makeWedge(m, "CrownR", Vector3.new(0.85, 0.85, 0.65), rot * CFrame.new(1.10, 0.72, 0) * CFrame.Angles(0, math.rad(-90), 0), blue)
		-- Bottom pavilion pyramid
		addTriangularSpike(m, rot * CFrame.new(0, 0.30, 0) * CFrame.Angles(0, 0, math.rad(180)), 2.84, 1.92, 0.82, deep)
		addTriangularSpike(m, rot * CFrame.new(0, 0.30, -0.10) * CFrame.Angles(0, 0, math.rad(180)), 1.56, 1.92, 0.72, blue)
		-- Glint at upper-left (+X)
		makePart(m, "Glint", Vector3.new(0.28, 0.28, 0.16), rot * CFrame.new(0.55, 0.88, -0.44) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
	elseif canonicalType == "FlameShard" then
		local red = Color3.fromRGB(220, 38, 38)
		local orange = Color3.fromRGB(249, 115, 22)
		local core = Color3.fromRGB(253, 224, 71)
		makeSphereMeshPart(m, "BaseOuter", Vector3.new(2.2, 2.0, 0.9), CFrame.new(0, -0.55, 0), red)
		addTriangularSpike(m, CFrame.new(0, -0.25, 0) * CFrame.Angles(0, 0, math.rad(-8)), 2.1, 2.35, 0.85, orange)
		addTriangularSpike(m, CFrame.new(-0.48, -0.35, 0.04) * CFrame.Angles(0, 0, math.rad(22)), 1.0, 1.55, 0.65, red)
		addTriangularSpike(m, CFrame.new(0.45, -0.40, 0.04) * CFrame.Angles(0, 0, math.rad(-26)), 0.95, 1.40, 0.65, red)
		makeSphereMeshPart(m, "CoreBall", Vector3.new(1.15, 1.15, 0.65), CFrame.new(0, -0.62, -0.24), core, Enum.Material.Neon)
		addTriangularSpike(m, CFrame.new(0, -0.40, -0.24), 1.05, 1.35, 0.55, core, Enum.Material.Neon)
	elseif canonicalType == "CrossedSwords" then
		local steel = Color3.fromRGB(226, 232, 240)
		local ridge = Color3.fromRGB(100, 116, 139)
		local grip = Color3.fromRGB(68, 42, 28)
		for idx, ang in ipairs({ 42, -42 }) do
			local zOff = if idx == 1 then -0.14 else 0.14
			local sCF = CFrame.new(0, 0, zOff) * CFrame.Angles(0, 0, math.rad(ang))
			makePart(m, "Blade", Vector3.new(0.42, 2.25, 0.12), sCF * CFrame.new(0, 0.48, 0), steel)
			makePart(m, "Fuller", Vector3.new(0.14, 2.0, 0.15), sCF * CFrame.new(0, 0.42, 0), ridge)
			addTriangularSpike(m, sCF * CFrame.new(0, 1.58, 0), 0.42, 0.56, 0.12, steel)
			makePart(m, "Guard", Vector3.new(1.16, 0.20, 0.24), sCF * CFrame.new(0, -0.66, 0), goldBright)
			makePart(m, "Grip", Vector3.new(0.22, 0.72, 0.20), sCF * CFrame.new(0, -1.08, 0), grip)
			makeSphereMeshPart(m, "Pommel", Vector3.new(0.34, 0.34, 0.34), sCF * CFrame.new(0, -1.52, 0), goldWarm)
		end
	elseif canonicalType == "StoreBag" then
		local rot = CFrame.Angles(math.rad(6), math.rad(-10), 0)
		makeSphereMeshPart(m, "PouchBody", Vector3.new(2.55, 2.25, 1.95), rot * CFrame.new(0, -0.38, 0), goldWarm)
		makePart(m, "RopeTie", Vector3.new(1.38, 0.26, 1.24), rot * CFrame.new(0, 0.68, 0), Color3.fromRGB(120, 53, 15))
		for i = -1, 1 do
			addTriangularSpike(m, rot * CFrame.new(i * 0.34, 1.38, 0) * CFrame.Angles(0, 0, math.rad(180 - i * 24)), 0.72, 0.68, 0.56, goldBright)
		end
		-- Faceted emerald gem on center front
		local emeraldBright = Color3.fromRGB(52, 211, 153)
		local emeraldDeep = Color3.fromRGB(5, 150, 105)
		makePart(m, "GemCrown", Vector3.new(0.82, 0.42, 0.38), rot * CFrame.new(0, -0.15, -0.96), emeraldBright, Enum.Material.Neon)
		addTriangularSpike(m, rot * CFrame.new(0, -0.35, -0.96) * CFrame.Angles(0, 0, math.rad(180)), 0.82, 0.65, 0.38, emeraldDeep)
	elseif canonicalType == "MagicBook" then
		local rot = CFrame.Angles(math.rad(22), math.rad(-8), 0)
		local purp = Color3.fromRGB(126, 34, 206)
		local pages = Color3.fromRGB(254, 243, 199)
		makePart(m, "CoverL", Vector3.new(1.48, 2.15, 0.16), rot * CFrame.new(-0.74, -0.15, 0.18) * CFrame.Angles(0, math.rad(18), 0), purp)
		makePart(m, "CoverR", Vector3.new(1.48, 2.15, 0.16), rot * CFrame.new(0.74, -0.15, 0.18) * CFrame.Angles(0, math.rad(-18), 0), purp)
		makePart(m, "PagesL", Vector3.new(1.32, 1.94, 0.24), rot * CFrame.new(-0.68, -0.15, 0.02) * CFrame.Angles(0, math.rad(18), 0), pages)
		makePart(m, "PagesR", Vector3.new(1.32, 1.94, 0.24), rot * CFrame.new(0.68, -0.15, 0.02) * CFrame.Angles(0, math.rad(-18), 0), pages)
		makePart(m, "GoldSpine", Vector3.new(0.28, 2.15, 0.28), rot * CFrame.new(0, -0.15, 0.32), goldBright)
		-- Glowing floating arcane diamond
		makePart(m, "MagicGem", Vector3.new(0.72, 0.72, 0.24), rot * CFrame.new(0, 0.68, -0.35) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(253, 224, 71), Enum.Material.Neon)
		makePart(m, "MagicSpark", Vector3.new(0.26, 0.26, 0.26), rot * CFrame.new(0.55, 1.18, -0.38) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(232, 121, 249), Enum.Material.Neon)
	elseif canonicalType == "GoldTrophy" then
		local rot = CFrame.Angles(math.rad(6), math.rad(8), 0)
		makeCylinderY(m, "CupTop", 2.05, 1.15, rot * CFrame.new(0, 0.68, 0), goldBright)
		makeSphereMeshPart(m, "CupBowl", Vector3.new(1.88, 1.35, 1.88), rot * CFrame.new(0, 0.12, 0), goldWarm)
		makeCylinderY(m, "Stem", 0.52, 0.95, rot * CFrame.new(0, -0.78, 0), goldWarm)
		makeCylinderY(m, "BaseTop", 1.38, 0.34, rot * CFrame.new(0, -1.25, 0), goldBright)
		makeCylinderY(m, "BaseBot", 1.78, 0.36, rot * CFrame.new(0, -1.52, 0), goldDeep)
		-- Two ear handles
		for _, side in ipairs({ -1, 1 }) do
			makePart(m, "HandleTop", Vector3.new(0.58, 0.18, 0.18), rot * CFrame.new(1.16 * side, 0.95, 0), goldWarm)
			makePart(m, "HandleSide", Vector3.new(0.18, 0.88, 0.18), rot * CFrame.new(1.42 * side, 0.54, 0), goldWarm)
			makePart(m, "HandleBot", Vector3.new(0.58, 0.18, 0.18), rot * CFrame.new(1.14 * side, 0.14, 0), goldWarm)
		end
	elseif canonicalType == "GoldStar" then
		build3DStarGeometry(m, 1.45, 0.56, { goldBright, goldWarm, Color3.fromRGB(254, 240, 138) }, false)
	elseif canonicalType == "GoldenEgg" then
		local rot = CFrame.Angles(math.rad(6), math.rad(14), math.rad(6))
		makeSphereMeshPart(m, "EggOutline", Vector3.new(2.26, 2.98, 2.20), rot * CFrame.new(0, 0, 0.12), OUTLINE_DARK)
		makeSphereMeshPart(m, "EggBody", Vector3.new(2.06, 2.74, 2.04), rot, goldWarm)
		makeSphereMeshPart(m, "EggGloss", Vector3.new(0.58, 1.15, 0.30), rot * CFrame.new(0.46, 0.45, -0.84) * CFrame.Angles(0, 0, math.rad(-16)), Color3.fromRGB(254, 249, 195), Enum.Material.Neon, 0.25)
	elseif canonicalType == "RaidCrest" then
		-- Winged golden emblem behind central star!
		for _, side in ipairs({ -1, 1 }) do
			for i = 0, 2 do
				makePart(
					m,
					"WingFeather",
					Vector3.new(1.38 - i * 0.18, 0.36, 0.22),
					CFrame.new((1.05 - i * 0.10) * side, 0.42 - i * 0.46, 0.22) * CFrame.Angles(0, 0, math.rad((22 - i * 16) * side)),
					if i == 0 then goldBright else goldWarm
				)
			end
		end
		build3DStarGeometry(m, 1.15, 0.48, { Color3.fromRGB(254, 240, 138), goldBright }, false)
	elseif canonicalType == "GearCog" then
		local rot = CFrame.Angles(math.rad(8), math.rad(-12), 0)
		local silverLight = Color3.fromRGB(226, 232, 240)
		local silverDark = Color3.fromRGB(100, 116, 139)
		makeCylinderZ(m, "GearOuter", 2.38, 0.48, rot, silverLight)
		makeCylinderZ(m, "GearInnerLip", 1.75, 0.56, rot, silverDark)
		makeCylinderZ(m, "GearBore", 1.15, 0.62, rot, Color3.fromRGB(30, 41, 59))
		for i = 0, 7 do
			local ang = math.rad(i * 45)
			makePart(
				m,
				"Tooth_" .. tostring(i),
				Vector3.new(0.54, 0.70, 0.48),
				rot * CFrame.Angles(0, 0, ang) * CFrame.new(0, 1.32, 0),
				silverLight
			)
		end
	elseif canonicalType == "SquadPlusTwo" then
		-- 3 stylized anime mini-chibis (center black-spiky, left blonde-spiky, right dark-spiky)!
		local trio = {
			{ X = -0.96, Y = 0.08, Z = 0.55, Hair = Color3.fromRGB(250, 204, 72), Suit = Color3.fromRGB(238, 114, 36), Eye = Color3.fromRGB(56, 138, 224) },
			{ X = 0.96, Y = 0.08, Z = 0.55, Hair = Color3.fromRGB(34, 42, 62), Suit = Color3.fromRGB(38, 48, 72), Eye = Color3.fromRGB(38, 42, 54) },
			{ X = 0, Y = -0.14, Z = -0.20, Hair = Color3.fromRGB(24, 26, 36), Suit = Color3.fromRGB(28, 34, 48), Eye = Color3.fromRGB(24, 28, 38) },
		}
		for idx, ch in ipairs(trio) do
			local baseCF = CFrame.new(ch.X, ch.Y, ch.Z)
			makePart(m, "Torso_" .. tostring(idx), Vector3.new(1.15, 1.0, 0.72), baseCF * CFrame.new(0, -0.78, 0), ch.Suit)
			makePart(m, "Head_" .. tostring(idx), Vector3.new(0.96, 0.92, 0.88), baseCF * CFrame.new(0, 0.16, 0), SKIN_DEFAULT)
			makePart(m, "HairCap_" .. tostring(idx), Vector3.new(1.04, 0.36, 0.92), baseCF * CFrame.new(0, 0.58, 0), ch.Hair)
			for s = -1, 1 do
				addTriangularSpike(m, baseCF * CFrame.new(s * 0.28, 0.72, 0) * CFrame.Angles(0, 0, math.rad(-s * 22)), 0.36, 0.56, 0.42, ch.Hair)
			end
			for _, side in ipairs({ -1, 1 }) do
				makePart(m, "Eye", Vector3.new(0.18, 0.16, 0.06), baseCF * CFrame.new(0.20 * side, 0.12, -0.45), ch.Eye)
			end
		end
	elseif canonicalType == "CapsuleSummon" then
		-- Gold tip points top-right (-X, +Y), purple bottom-left (+X, -Y) matching STORE screenshot!
		local rot = CFrame.Angles(0, 0, math.rad(42))
		local capPurple = Color3.fromRGB(168, 85, 247)
		makeSphereMeshPart(m, "TopHalf", Vector3.new(1.48, 1.56, 1.48), rot * CFrame.new(0, 0.48, 0), goldBright)
		makeSphereMeshPart(m, "BotHalf", Vector3.new(1.48, 1.56, 1.48), rot * CFrame.new(0, -0.48, 0), capPurple)
		makeCylinderY(m, "MidBand", 1.54, 0.26, rot, Color3.fromRGB(248, 250, 252))
		-- Radio wave arcs at upper-right (-X, +Y)
		for i = 1, 2 do
			makePart(
				m,
				"WaveArc_" .. tostring(i),
				Vector3.new(0.18, 0.65 + i * 0.42, 0.18),
				CFrame.new(-0.98 - i * 0.30, 0.98 + i * 0.22, -0.1) * CFrame.Angles(0, 0, math.rad(42)),
				Color3.fromRGB(56, 189, 248),
				Enum.Material.Neon
			)
		end
	elseif canonicalType == "VortexPortal" then
		local cyanColors = {
			Color3.fromRGB(30, 58, 138),
			Color3.fromRGB(37, 99, 235),
			Color3.fromRGB(34, 211, 238),
			Color3.fromRGB(224, 242, 254),
		}
		makeCylinderZ(m, "PortalCore", 0.95, 0.35, CFrame.new(0, 0, -0.15), cyanColors[4], Enum.Material.Neon)
		for ring = 1, 3 do
			local r = 0.62 + ring * 0.36
			local col = cyanColors[4 - ring]
			for seg = 0, 7 do
				local ang = math.rad(seg * 45 + ring * 18)
				makePart(
					m,
					"VortexArc",
					Vector3.new(0.58 + ring * 0.18, 0.22, 0.18),
					CFrame.new(math.cos(ang) * r, math.sin(ang) * r, ring * 0.06) * CFrame.Angles(0, 0, ang + math.rad(72)),
					col,
					if ring <= 2 then Enum.Material.Neon else Enum.Material.SmoothPlastic
				)
			end
		end
	elseif canonicalType == "GoldPickaxe" then
		local pickCF = CFrame.new(0.1, 0.35, 0.1) * CFrame.Angles(0, 0, math.rad(36))
		makePart(m, "Handle", Vector3.new(0.24, 2.35, 0.24), pickCF * CFrame.new(0, -0.25, 0), Color3.fromRGB(146, 64, 14))
		makePart(m, "PickHead", Vector3.new(1.45, 0.36, 0.32), pickCF * CFrame.new(0, 0.85, 0), goldBright)
		addTriangularSpike(m, pickCF * CFrame.new(-0.78, 0.72, 0) * CFrame.Angles(0, 0, math.rad(106)), 0.36, 0.76, 0.28, goldWarm)
		addTriangularSpike(m, pickCF * CFrame.new(0.78, 0.72, 0) * CFrame.Angles(0, 0, math.rad(-106)), 0.36, 0.76, 0.28, goldWarm)
		-- Ore crystal cluster at bottom
		makePart(m, "OreGold", Vector3.new(0.76, 0.92, 0.68), CFrame.new(0.45, -0.95, -0.30) * CFrame.Angles(0, 0, math.rad(14)), Color3.fromRGB(251, 146, 60), Enum.Material.Neon)
		makePart(m, "OreCyan", Vector3.new(0.66, 0.84, 0.62), CFrame.new(-0.48, -0.98, -0.34) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(56, 189, 248), Enum.Material.Neon)
	elseif canonicalType == "SwordGear" then
		-- Blade tip points top-right (-X, +Y) matching UNITS equipment slot screenshot
		local sCF = CFrame.Angles(0, 0, math.rad(42))
		makePart(m, "Blade", Vector3.new(0.56, 2.35, 0.14), sCF * CFrame.new(0, 0.48, 0), Color3.fromRGB(241, 245, 249))
		makePart(m, "EdgeGlow", Vector3.new(0.14, 2.15, 0.18), sCF * CFrame.new(0, 0.45, 0), goldBright, Enum.Material.Neon)
		addTriangularSpike(m, sCF * CFrame.new(0, 1.64, 0), 0.56, 0.68, 0.14, Color3.fromRGB(241, 245, 249))
		makePart(m, "Crossguard", Vector3.new(1.38, 0.24, 0.28), sCF * CFrame.new(0, -0.68, 0), goldWarm)
		makePart(m, "Grip", Vector3.new(0.24, 0.78, 0.22), sCF * CFrame.new(0, -1.14, 0), Color3.fromRGB(78, 46, 30))
		makeSphereMeshPart(m, "Pommel", Vector3.new(0.38, 0.38, 0.38), sCF * CFrame.new(0, -1.58, 0), goldBright)
	elseif canonicalType == "ArmorGear" then
		local steel = Color3.fromRGB(51, 65, 85)
		local trim = goldBright
		makePart(m, "Chest", Vector3.new(1.85, 2.05, 0.92), CFrame.new(0, -0.1, 0), steel)
		makePart(m, "ChestTrim", Vector3.new(1.38, 0.22, 0.98), CFrame.new(0, 0.45, 0), trim)
		makePart(m, "WaistTrim", Vector3.new(1.92, 0.26, 0.98), CFrame.new(0, -0.82, 0), trim)
		for _, side in ipairs({ -1, 1 }) do
			makePart(m, "Pauldron", Vector3.new(0.92, 0.72, 1.05), CFrame.new(1.14 * side, 0.76, 0) * CFrame.Angles(0, 0, math.rad(-20 * side)), steel)
			makePart(m, "PauldronRim", Vector3.new(0.96, 0.18, 1.10), CFrame.new(1.16 * side, 0.44, 0) * CFrame.Angles(0, 0, math.rad(-20 * side)), trim)
		end
	elseif canonicalType == "BootsGear" then
		local bootCol = Color3.fromRGB(64, 54, 96)
		for _, side in ipairs({ -1, 1 }) do
			local bCF = CFrame.new(0.68 * side, -0.1, 0) * CFrame.Angles(0, math.rad(14 * side), 0)
			makePart(m, "Shaft", Vector3.new(0.88, 1.56, 0.88), bCF * CFrame.new(0, 0.28, 0), bootCol)
			makePart(m, "Cuff", Vector3.new(0.98, 0.32, 0.98), bCF * CFrame.new(0, 0.96, 0), Color3.fromRGB(148, 163, 184))
			makePart(m, "Toe", Vector3.new(0.92, 0.52, 1.32), bCF * CFrame.new(0, -0.62, -0.22), Color3.fromRGB(30, 32, 46))
		end
	elseif canonicalType == "NecklaceGear" then
		for i = -3, 3 do
			local ang = math.rad(i * 22)
			makeSphereMeshPart(
				m,
				"Link_" .. tostring(i),
				Vector3.new(0.26, 0.26, 0.22),
				CFrame.new(math.sin(ang) * 1.15, 0.92 - math.cos(ang) * 1.05, 0),
				goldBright
			)
		end
		makeCylinderZ(m, "Bezel", 1.10, 0.32, CFrame.new(0, -0.65, 0), goldWarm)
		makePart(m, "Ruby", Vector3.new(0.62, 0.62, 0.38), CFrame.new(0, -0.65, -0.06) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(244, 63, 94), Enum.Material.Neon)
	elseif canonicalType == "SStarBadge" then
		build3DStarGeometry(
			m,
			1.48,
			0.54,
			{
				Color3.fromRGB(103, 232, 249),
				Color3.fromRGB(249, 168, 212),
				Color3.fromRGB(253, 224, 71),
				Color3.fromRGB(196, 181, 253),
				Color3.fromRGB(147, 197, 253),
			},
			true
		)
	elseif canonicalType == "Padlock" then
		local silver = Color3.fromRGB(226, 232, 240)
		-- Shackle arch
		makePart(m, "ShackleL", Vector3.new(0.34, 1.05, 0.34), CFrame.new(-0.62, 0.85, 0), silver)
		makePart(m, "ShackleR", Vector3.new(0.34, 1.05, 0.34), CFrame.new(0.62, 0.85, 0), silver)
		makePart(m, "ShackleTop", Vector3.new(1.58, 0.36, 0.34), CFrame.new(0, 1.32, 0), silver)
		-- Lock body
		makePart(m, "LockOutline", Vector3.new(2.38, 1.98, 0.72), CFrame.new(0, -0.42, 0.16), OUTLINE_DARK)
		makePart(m, "LockBody", Vector3.new(2.16, 1.76, 0.86), CFrame.new(0, -0.42, 0), goldBright)
		-- Keyhole
		makeCylinderZ(m, "KeyTop", 0.44, 0.14, CFrame.new(0, -0.28, -0.45), OUTLINE_DARK)
		makePart(m, "KeySlot", Vector3.new(0.22, 0.56, 0.14), CFrame.new(0, -0.62, -0.45), OUTLINE_DARK)
	elseif canonicalType == "LuckPotion" then
		buildPotionFlask(m, Color3.fromRGB(34, 211, 102), Color3.fromRGB(187, 247, 208))
	elseif canonicalType == "DamagePotion" then
		buildPotionFlask(m, Color3.fromRGB(249, 115, 22), Color3.fromRGB(254, 215, 170))
	elseif canonicalType == "ReviveHeart" then
		local pinkRed = Color3.fromRGB(244, 63, 94)
		local lightGlint = Color3.fromRGB(254, 205, 211)
		-- Two upper heart lobes + downward triangular tip + dark outline
		makeSphereMeshPart(m, "LobeL", Vector3.new(1.48, 1.48, 0.90), CFrame.new(0.58, 0.46, 0), pinkRed)
		makeSphereMeshPart(m, "LobeR", Vector3.new(1.48, 1.48, 0.90), CFrame.new(-0.58, 0.46, 0), pinkRed)
		addTriangularSpike(m, CFrame.new(0, 0.34, 0) * CFrame.Angles(0, 0, math.rad(180)), 2.52, 1.66, 0.84, pinkRed)
		makeSphereMeshPart(m, "HeartGlint", Vector3.new(0.42, 0.42, 0.24), CFrame.new(0.68, 0.68, -0.42), lightGlint, Enum.Material.Neon)
		-- Golden revive plus badge
		makePart(m, "RevCrossV", Vector3.new(0.24, 0.84, 0.16), CFrame.new(0, 0.12, -0.48), goldBright, Enum.Material.Neon)
		makePart(m, "RevCrossH", Vector3.new(0.84, 0.24, 0.16), CFrame.new(0, 0.12, -0.48), goldBright, Enum.Material.Neon)
	elseif canonicalType == "ServerBuff" then
		local purp = Color3.fromRGB(168, 85, 247)
		local cyan = Color3.fromRGB(56, 189, 248)
		makeSphereMeshPart(m, "Globe", Vector3.new(2.05, 2.05, 2.05), CFrame.new(0, -0.1, 0), purp)
		-- Orbiting golden boost ring
		makeCylinderY(m, "OrbitRing", 2.90, 0.16, CFrame.new(0, -0.1, 0) * CFrame.Angles(math.rad(22), 0, math.rad(-18)), goldBright, Enum.Material.Neon)
		-- Upward boost chevron arrow
		addTriangularSpike(m, CFrame.new(0, 0.72, -0.78), 1.05, 0.72, 0.22, cyan, Enum.Material.Neon)
		makePart(m, "ArrowStem", Vector3.new(0.42, 0.68, 0.22), CFrame.new(0, 0.38, -0.78), cyan, Enum.Material.Neon)
	elseif canonicalType == "GoldCoins" then
		-- Stack of 3 gleaming gold coins + gem accent
		local stacks = {
			{ Pos = Vector3.new(0.54, -0.25, 0.28), Rot = CFrame.Angles(math.rad(10), math.rad(18), 0) },
			{ Pos = Vector3.new(-0.56, 0.22, 0.14), Rot = CFrame.Angles(math.rad(8), math.rad(-14), 0) },
			{ Pos = Vector3.new(0.02, -0.32, -0.34), Rot = CFrame.Angles(math.rad(6), math.rad(12), 0) },
		}
		for idx, st in ipairs(stacks) do
			local cf = CFrame.new(st.Pos) * st.Rot
			makeCylinderZ(m, "CoinRim_" .. tostring(idx), 2.15, 0.42, cf, goldWarm)
			makeCylinderZ(m, "CoinFace_" .. tostring(idx), 1.66, 0.48, cf, goldBright)
		end
		makePart(m, "GemTop", Vector3.new(0.64, 0.64, 0.44), CFrame.new(-0.32, 0.62, -0.44) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(56, 189, 248), Enum.Material.Neon)
	elseif canonicalType == "ProtectionHammer" then
		local rot = CFrame.Angles(0, 0, math.rad(34))
		local blueSteel = Color3.fromRGB(59, 130, 246)
		local navySteel = Color3.fromRGB(30, 58, 138)
		makePart(m, "Handle", Vector3.new(0.28, 2.35, 0.28), rot * CFrame.new(0, -0.35, 0), Color3.fromRGB(146, 64, 14))
		makePart(m, "Pommel", Vector3.new(0.44, 0.28, 0.44), rot * CFrame.new(0, -1.52, 0), goldWarm)
		-- Heavy blue-gold hammer head
		makePart(m, "HeadCore", Vector3.new(1.88, 0.96, 1.04), rot * CFrame.new(0, 0.85, 0), navySteel)
		makePart(m, "FaceL", Vector3.new(0.26, 1.06, 1.12), rot * CFrame.new(-0.88, 0.85, 0), goldBright)
		makePart(m, "FaceR", Vector3.new(0.26, 1.06, 1.12), rot * CFrame.new(0.88, 0.85, 0), goldBright)
		makePart(m, "ShieldGlow", Vector3.new(0.68, 0.68, 0.14), rot * CFrame.new(0, 0.85, -0.56) * CFrame.Angles(0, 0, math.rad(45)), blueSteel, Enum.Material.Neon)
	else
		-- Graceful fallback: Gold Star
		build3DStarGeometry(m, 1.40, 0.52, { goldBright, goldWarm }, false)
	end

	cachedIconTemplates[canonicalType] = m
	return m
end

-- ============================================================================
-- 7. PUBLIC API
-- ============================================================================
local EXCLUDED_BUST_PART_NAMES: { [string]: boolean } = {
	HumanoidRootPart = true,
	Torso = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftArm = true,
	RightArm = true,
	["Left Arm"] = true,
	["Right Arm"] = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	LeftLowerArm = true,
	RightLowerArm = true,
	LeftHand = true,
	RightHand = true,
	SleeveL = true,
	SleeveR = true,
	LeftLeg = true,
	RightLeg = true,
	["Left Leg"] = true,
	["Right Leg"] = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
	LeftLowerLeg = true,
	RightLowerLeg = true,
	LeftFoot = true,
	RightFoot = true,
	BootL = true,
	BootR = true,
	Hagoromo = true,
}

local EXCLUDED_ACCESSORY_TYPES: { [Enum.AccessoryType]: boolean } = {
	[Enum.AccessoryType.Back] = true,
	[Enum.AccessoryType.Waist] = true,
	[Enum.AccessoryType.Front] = true,
	[Enum.AccessoryType.Shoulder] = true,
	[Enum.AccessoryType.Neck] = true,
	[Enum.AccessoryType.TShirt] = true,
	[Enum.AccessoryType.Shirt] = true,
	[Enum.AccessoryType.Pants] = true,
	[Enum.AccessoryType.Jacket] = true,
	[Enum.AccessoryType.Sweater] = true,
	[Enum.AccessoryType.Shorts] = true,
	[Enum.AccessoryType.LeftShoe] = true,
	[Enum.AccessoryType.RightShoe] = true,
	[Enum.AccessoryType.DressSkirt] = true,
}

local function getUnitAssetStateTag(unitId: string): string
	local ext = findExternalUnitSource(unitId)
	if not ext then
		return "ProcR15"
	end
	return "Studio_" .. ext.Name
end

function PortraitAndIconRenderer.Init(_controllers: any?)
	if isInitialized then
		return
	end
	isInitialized = true
end

function PortraitAndIconRenderer.Start()
	if isStarted then
		return
	end
	isStarted = true
end

function PortraitAndIconRenderer.AttachUnitBustPortrait(
	targetFrame: GuiObject,
	unitId: string,
	isSilhouette: boolean?
): ViewportFrame
	local sil = isSilhouette == true
	local sourceTag = getUnitAssetStateTag(unitId)
	local renderKey = string.format("Bust|%s|%s|%s", unitId, if sil then "Sil" else "Lit", sourceTag)

	local existing = getExistingManagedViewport(targetFrame, renderKey)
	if existing then
		return existing
	end

	-- Respect optional user AssetOverrides ONLY if explicitly populated
	local override = UITheme.AssetOverrides.Portraits[unitId]
	if not sil and type(override) == "string" and override ~= "" then
		local vfOverride = createViewport(targetFrame, "UnitBustPortrait", 20, renderKey)
		local img = Instance.new("ImageLabel")
		img.Name = "PortraitOverride"
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = override
		img.ZIndex = vfOverride.ZIndex + 1
		img.Parent = vfOverride
		return vfOverride
	end

	local vf = createViewport(targetFrame, "UnitBustPortrait", 20, renderKey)
	local rig, _isExternalAsset = acquireRigModel(unitId, true)
	mountRigInViewport(vf, rig)

	if sil then
		vf.Ambient = Color3.fromRGB(0, 0, 0)
		vf.LightColor = Color3.fromRGB(0, 0, 0)
		applySilhouetteLook(rig)

		local qLabel = Instance.new("TextLabel")
		qLabel.Name = "SilhouetteQuestionMark"
		qLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		qLabel.Position = UDim2.fromScale(0.5, 0.47)
		qLabel.Size = UDim2.fromScale(0.56, 0.56)
		qLabel.BackgroundTransparency = 1
		qLabel.Font = UITheme.Fonts.Primary
		qLabel.Text = "?"
		qLabel.TextScaled = true
		qLabel.TextColor3 = Color3.fromRGB(220, 226, 238)
		qLabel.ZIndex = vf.ZIndex + 3
		qLabel.Parent = vf

		local qStroke = Instance.new("UIStroke")
		qStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		qStroke.LineJoinMode = Enum.LineJoinMode.Round
		qStroke.Color = Color3.fromRGB(10, 12, 18)
		qStroke.Thickness = 3.2
		qStroke.Parent = qLabel
	else
		-- Bright front-lit Studio lighting so PBR SurfaceAppearance & UGC meshes stay vivid in ViewportFrame
		vf.Ambient = Color3.fromRGB(220, 224, 236)
		vf.LightColor = Color3.fromRGB(255, 252, 245)
		vf.LightDirection = Vector3.new(-0.15, -0.25, 0.95)
	end

	local function getPartAabbHalfExtents(part: BasePart, overrideSize: Vector3?): (number, number, number)
		local cf = part.CFrame
		local half = (overrideSize or part.Size) * 0.5
		local rv = cf.RightVector * half.X
		local uv = cf.UpVector * half.Y
		local lv = cf.LookVector * half.Z
		return math.abs(rv.X) + math.abs(uv.X) + math.abs(lv.X),
			math.abs(rv.Y) + math.abs(uv.Y) + math.abs(lv.Y),
			math.abs(rv.Z) + math.abs(uv.Z) + math.abs(lv.Z)
	end

	local function getEffectiveHeadSize(head: BasePart): Vector3
		if not head:IsA("MeshPart") then
			local sm = head:FindFirstChildOfClass("SpecialMesh")
			if sm and sm.MeshType == Enum.MeshType.Head and head.Size.X > head.Size.Y * 1.5 then
				return Vector3.new(head.Size.Y * sm.Scale.X, head.Size.Y * sm.Scale.Y, head.Size.Z * sm.Scale.Z)
			end
		end
		return head.Size
	end

	local bbCF, bbSize = rig:GetBoundingBox()
	local headInst = rig:FindFirstChild("Head", true)
	local headPart: BasePart? = if headInst and headInst:IsA("BasePart") then headInst else nil
	local backFolder = rig:FindFirstChild("BackAccessory")
	local outfitFolder = rig:FindFirstChild("OutfitDetails")
	local graftedFolder = rig:FindFirstChild("GraftedR15Details")

	local function isExcludedFromHeadFraming(desc: BasePart): boolean
		if desc.Transparency >= 0.98 or EXCLUDED_BUST_PART_NAMES[desc.Name] then
			return true
		end
		if backFolder and desc:IsDescendantOf(backFolder) then
			return true
		end
		if outfitFolder and desc:IsDescendantOf(outfitFolder) then
			return true
		end
		if graftedFolder and desc:IsDescendantOf(graftedFolder) then
			local weld = desc:FindFirstChildOfClass("WeldConstraint")
			if weld and weld.Part0 and headPart and weld.Part0 ~= headPart then
				return true
			end
		end
		local acc = desc:FindFirstAncestorOfClass("Accessory")
		if acc then
			if desc:FindFirstChildOfClass("WrapLayer") ~= nil then
				return true
			end
			if EXCLUDED_ACCESSORY_TYPES[acc.AccessoryType] then
				return true
			end
			local att = desc:FindFirstChildOfClass("Attachment")
			if att then
				local attName = att.Name
				if
					string.find(attName, "Back", 1, true) ~= nil
					or string.find(attName, "Waist", 1, true) ~= nil
					or string.find(attName, "Shoulder", 1, true) ~= nil
					or string.find(attName, "Collar", 1, true) ~= nil
					or string.find(attName, "Body", 1, true) ~= nil
					or string.find(attName, "Root", 1, true) ~= nil
					or string.find(attName, "Grip", 1, true) ~= nil
					or string.find(attName, "Neck", 1, true) ~= nil
				then
					return true
				end
			end
		end
		return false
	end

	local lookX = bbCF.Position.X
	local lookY = bbCF.Position.Y
	local lookZ = bbCF.Position.Z
	local headH = bbSize.Y
	local dist = 8.0

	local function computeFallbackBustFraming(): (number, number, number)
		local topY = bbCF.Position.Y + bbSize.Y * 0.5
		local bustH = math.min(bbSize.Y, math.max(bbSize.X * 0.95, bbSize.Y * 0.44))
		local frameTopY = topY + bustH * 0.04
		local frameBottomY = topY - bustH
		local neededSpan = math.max(frameTopY - frameBottomY, bbSize.X * 0.96)
		local fallbackDist = math.max(3.2, (neededSpan * 0.5 / 0.92) / math.tan(math.rad(10)) + bbSize.Z * 0.30)
		return (frameTopY + frameBottomY) * 0.5, bustH, fallbackDist
	end

	if headPart and headPart.Transparency < 0.98 then
		local hEx, hEy, hEz = getPartAabbHalfExtents(headPart, getEffectiveHeadSize(headPart))
		local measuredHeadH = hEy * 2
		local measuredHeadW = hEx * 2
		local measuredHeadD = hEz * 2
		if measuredHeadH >= 0.3 then
			local headPos = headPart.Position
			local headTopY = headPos.Y + hEy
			local headBottomY = headPos.Y - hEy
			local crownTopY = headTopY
			local minX = headPos.X - hEx
			local maxX = headPos.X + hEx
			local frontMinZ = headPos.Z - hEz
			local maxSpanAllowance = math.max(measuredHeadW * 2.4, 3.2)

			for _, desc in ipairs(rig:GetDescendants()) do
				if desc:IsA("BasePart") and not isExcludedFromHeadFraming(desc) then
					local ex, ey, ez = getPartAabbHalfExtents(desc, nil)
					local pPos = desc.Position
					local pTopY = pPos.Y + ey
					if pTopY >= headBottomY - measuredHeadH * 0.25 and math.abs(pPos.X - headPos.X) <= maxSpanAllowance then
						if pTopY > crownTopY then
							crownTopY = pTopY
						end
						if pPos.X - ex < minX then
							minX = pPos.X - ex
						end
						if pPos.X + ex > maxX then
							maxX = pPos.X + ex
						end
						if pPos.Z - ez < frontMinZ then
							frontMinZ = pPos.Z - ez
						end
					end
				end
			end

			local hasWrapSuit = rig:FindFirstChildWhichIsA("WrapLayer", true) ~= nil
			if hasWrapSuit then
				crownTopY = math.max(crownTopY, headTopY + measuredHeadH * 0.58)
				minX = math.min(minX, headPos.X - measuredHeadW * 0.95)
				maxX = math.max(maxX, headPos.X + measuredHeadW * 0.95)
			end

			crownTopY = math.min(crownTopY, headTopY + measuredHeadH * 0.90)
			minX = math.max(minX, headPos.X - measuredHeadW * 1.10)
			maxX = math.min(maxX, headPos.X + measuredHeadW * 1.10)

			local frameTopY = crownTopY + measuredHeadH * 0.08
			local frameBottomY = headBottomY - measuredHeadH * (if hasWrapSuit then 0.44 else 0.34)
			local spanY = math.max(measuredHeadH * 1.42, frameTopY - frameBottomY)
			local spanX = math.max(measuredHeadW * 1.48, (maxX - minX) * 1.04)
			local neededSpan = math.max(spanY, spanX)

			local frontDepthOffset = math.clamp(headPos.Z - frontMinZ, measuredHeadD * 0.35, measuredHeadD * 0.75)
			local tanHalfFov = math.tan(math.rad(10))
			dist = math.clamp((neededSpan * 0.5 / 0.92) / tanHalfFov + frontDepthOffset, 3.2, 9.4)

			local visibleHalfH = math.max(0.5, (dist - frontDepthOffset) * tanHalfFov)
			local minLookY = frameTopY - visibleHalfH
			local maxLookY = math.max(minLookY, frameBottomY + visibleHalfH)
			local midY = (frameTopY + frameBottomY) * 0.5
			local faceCenterY = headPos.Y - measuredHeadH * 0.06
			local desiredLookY = faceCenterY * 0.65 + midY * 0.35

			lookX = headPos.X
			lookY = math.clamp(desiredLookY, minLookY, maxLookY)
			lookZ = headPos.Z
			headH = measuredHeadH
		else
			lookY, headH, dist = computeFallbackBustFraming()
		end
	else
		lookY, headH, dist = computeFallbackBustFraming()
	end

	local cam = vf.CurrentCamera
	if cam then
		cam.FieldOfView = 20
		cam.CFrame = CFrame.lookAt(
			Vector3.new(lookX - 0.14 * headH, lookY + 0.01 * headH, lookZ - dist),
			Vector3.new(lookX, lookY, lookZ)
		)
	end

	return vf
end

local function isGuiVisibleTree(obj: GuiObject): boolean
	local cur: Instance? = obj
	while cur do
		if cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		elseif cur:IsA("ScreenGui") then
			return cur.Enabled
		end
		cur = cur.Parent
	end
	return false
end

function PortraitAndIconRenderer.CloneFullBodyDisplayRig(unitId: string): (Model, boolean)
	return acquireRigModel(unitId, false)
end

function PortraitAndIconRenderer.AttachFullBodyInspectorRig(
	targetFrame: GuiObject,
	unitId: string,
	isEvolved: boolean?,
	potential: string?
): ViewportFrame
	local evolvedFlag = isEvolved == true
	local potStr = potential or "C"
	local sourceTag = getUnitAssetStateTag(unitId)
	local renderKey = string.format("Inspector|%s|%s|%s|%s", unitId, tostring(evolvedFlag), potStr, sourceTag)

	local existing = getExistingManagedViewport(targetFrame, renderKey)
	if existing then
		return existing
	end

	local vf = createViewport(targetFrame, "InspectorFullRigViewport", 28, renderKey)
	vf.Ambient = Color3.fromRGB(220, 224, 236)
	vf.LightColor = Color3.fromRGB(255, 252, 245)
	vf.LightDirection = Vector3.new(-0.15, -0.25, 0.95)

	local rig, isExternalAsset = acquireRigModel(unitId, false)
	local isR15 = rig:GetAttribute("IsCatalogR15") == true or rig:FindFirstChild("UpperTorso") ~= nil
	local spec = getFallbackSpec(unitId)
	local scale = spec.BodyScale or 1.0

	mountRigInViewport(vf, rig)

	local lookY = 3.05 * scale
	local camDist = 14.4 * scale
	local camHeight = lookY + 1.05

	if isExternalAsset and isR15 then
		local rootInst = rig:FindFirstChild("HumanoidRootPart") or rig:FindFirstChild("UpperTorso") or rig:FindFirstChild("Torso")
		local bodyParts: { BasePart } = {}
		for _, partName in ipairs({ "Head", "UpperTorso", "LowerTorso", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "HumanoidRootPart", "Torso" }) do
			local found = rig:FindFirstChild(partName, true)
			if found and found:IsA("BasePart") then
				table.insert(bodyParts, found)
			end
		end
		if #bodyParts > 0 then
			local minX, minY, minZ = math.huge, math.huge, math.huge
			local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
			for _, bp in ipairs(bodyParts) do
				local half = bp.Size * 0.5
				local p = bp.Position
				minX = math.min(minX, p.X - half.X)
				minY = math.min(minY, p.Y - half.Y)
				minZ = math.min(minZ, p.Z - half.Z)
				maxX = math.max(maxX, p.X + half.X)
				maxY = math.max(maxY, p.Y + half.Y)
				maxZ = math.max(maxZ, p.Z + half.Z)
			end
			local center = Vector3.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5)
			local curPivot = rig:GetPivot()
			rig:PivotTo(CFrame.new(curPivot.Position.X - center.X, curPivot.Position.Y + (0.08 - minY), curPivot.Position.Z - center.Z))
			local spanY = (maxY - minY) + 0.8
			local spanX = (maxX - minX) + 0.6
			local halfSpan = math.max(spanY * 0.54, spanX * 0.58)
			lookY = (maxY - minY) * 0.5 + 0.08
			camDist = math.clamp((halfSpan / math.tan(math.rad(14))) * 1.18, 12.2, 18.0 * scale)
			camHeight = lookY - 0.15
		elseif rootInst and rootInst:IsA("BasePart") then
			local bbCF, bbSize = rig:GetBoundingBox()
			local minY = bbCF.Position.Y - bbSize.Y * 0.5
			local curPivot = rig:GetPivot()
			rig:PivotTo(CFrame.new(curPivot.Position.X, curPivot.Position.Y + (0.08 - minY), curPivot.Position.Z))
			lookY = 3.05 * scale
			camDist = 14.4 * scale
			camHeight = lookY + 1.05
		end
	end

	attachInspectorPedestal(rig, scale)

	local def = GameConfig.Units[unitId]
	if evolvedFlag or (def and def.IsEvolvedForm) then
		attachEvolvedAura(rig, spec, scale)
	end

	local cam = vf.CurrentCamera
	if cam then
		cam.FieldOfView = 28
		local baseYaw = math.rad(-22)
		cam.CFrame = CFrame.lookAt(
			Vector3.new(math.sin(baseYaw) * camDist, camHeight, -math.cos(baseYaw) * camDist),
			Vector3.new(0, lookY, 0)
		)
	end

	-- Smooth gentle angle oscillation + guaranteed cleanup on AncestryChanged / Destroying
	local elapsed = 0
	local cleaned = false
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		local conn = activeInspectors[vf]
		if conn then
			conn:Disconnect()
			activeInspectors[vf] = nil
		end
	end

	local conn = RunService.RenderStepped:Connect(function(dt: number)
		if not vf.Parent or not vf:IsDescendantOf(game) then
			cleanup()
			return
		end
		if not isGuiVisibleTree(vf) then
			return
		end
		elapsed += dt
		local c = vf.CurrentCamera
		if c then
			local yaw = math.sin(elapsed * 1.15) * math.rad(20)
			local bobY = math.sin(elapsed * 2.0) * 0.06
			c.CFrame = CFrame.lookAt(
				Vector3.new(math.sin(yaw) * camDist, camHeight + bobY, -math.cos(yaw) * camDist),
				Vector3.new(0, lookY, 0)
			)
		end
	end)
	activeInspectors[vf] = conn

	vf.Destroying:Connect(cleanup)
	vf.AncestryChanged:Connect(function(_, newParent: Instance?)
		if newParent == nil or not vf:IsDescendantOf(game) then
			cleanup()
		end
	end)

	return vf
end

function PortraitAndIconRenderer.Attach3DIcon(targetFrame: GuiObject, iconType: string): Instance
	local override = UITheme.AssetOverrides.Icons[iconType]
	if type(override) == "string" and override ~= "" then
		clearManagedChildren(targetFrame)
		local img = Instance.new("ImageLabel")
		img.Name = "IconOverride_" .. iconType
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = override
		img.ZIndex = targetFrame.ZIndex
		img:SetAttribute(MANAGED_ATTR, true)
		img:SetAttribute(RENDER_KEY_ATTR, "Icon|" .. iconType)
		img.Parent = targetFrame
		return img
	end

	local canonical = ICON_ALIASES[iconType] or iconType
	local renderKey = "Icon|" .. canonical
	local existing = getExistingManagedViewport(targetFrame, renderKey)
	if existing then
		return existing
	end

	local vf = createViewport(targetFrame, "Icon3D_" .. canonical, 30, renderKey)
	vf.Ambient = Color3.fromRGB(186, 194, 214)
	vf.LightColor = Color3.fromRGB(255, 250, 236)
	vf.LightDirection = Vector3.new(-0.34, -0.46, 0.82)

	local iconModel = buildIconModel(canonical):Clone()
	iconModel.Parent = vf

	local bbCF, bbSize = iconModel:GetBoundingBox()
	local centerPos = bbCF.Position
	local maxSpan = math.max(bbSize.X, bbSize.Y, 2.2)
	local halfFovRad = math.rad(15)
	local paddingMult = if canonical == "SquadPlusTwo" then 1.12 else 1.16
	local camDist = (maxSpan * 0.5 / math.tan(halfFovRad)) * paddingMult + (bbSize.Z * 0.5)

	local angleX = if canonical == "SquadPlusTwo" then 0 else -0.08 * camDist
	local angleY = if canonical == "SquadPlusTwo" then 0.04 * camDist else 0.06 * camDist
	local camPos = centerPos + Vector3.new(angleX, angleY, -camDist)

	local cam = vf.CurrentCamera
	if cam then
		cam.FieldOfView = 30
		cam.CFrame = CFrame.lookAt(camPos, centerPos)
	end

	-- Crisp vector overlays matching reference screenshots ("+2" for SquadPlusTwo, "S" for SStarBadge)
	if canonical == "SquadPlusTwo" then
		local plusLbl = Instance.new("TextLabel")
		plusLbl.Name = "PlusTwoBadge"
		plusLbl.AnchorPoint = Vector2.new(1, 1)
		plusLbl.Position = UDim2.fromScale(0.96, 0.98)
		plusLbl.Size = UDim2.fromScale(0.46, 0.42)
		plusLbl.BackgroundTransparency = 1
		plusLbl.Font = UITheme.Fonts.Primary
		plusLbl.Text = "+2"
		plusLbl.TextScaled = true
		plusLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		plusLbl.ZIndex = vf.ZIndex + 3
		plusLbl.Parent = vf

		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Color = Color3.fromRGB(12, 15, 24)
		st.Thickness = 2.6
		st.Parent = plusLbl
	elseif canonical == "SStarBadge" then
		local sLbl = Instance.new("TextLabel")
		sLbl.Name = "SBoldGlyph"
		sLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		sLbl.Position = UDim2.fromScale(0.5, 0.5)
		sLbl.Size = UDim2.fromScale(0.48, 0.48)
		sLbl.BackgroundTransparency = 1
		sLbl.Font = UITheme.Fonts.Primary
		sLbl.Text = "S"
		sLbl.TextScaled = true
		sLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		sLbl.ZIndex = vf.ZIndex + 3
		sLbl.Parent = vf

		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Color = Color3.fromRGB(30, 41, 59)
		st.Thickness = 2.6
		st.Parent = sLbl
	end

	return vf
end

return PortraitAndIconRenderer

