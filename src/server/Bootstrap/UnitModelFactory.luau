--!strict

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Types = require(ReplicatedStorage.Shared.Types)

export type CatalogUnitPreset = {
	Name: string,
	UnitId: string?,
	SkinRGB: { number },
	AssetIds: { number },
	HeightScale: number?,
	WidthScale: number?,
	DepthScale: number?,
	HeadScale: number?,
	HideHead: boolean?,
}

type R15UnitPalette = {
	Skin: Color3,
	Torso: Color3,
	LowerTorso: Color3,
	UpperArm: Color3,
	LowerArm: Color3,
	Hand: Color3,
	UpperLeg: Color3,
	LowerLeg: Color3,
	Foot: Color3,
	Collar: Color3?,
	Wristband: Color3?,
	BootCuff: Color3?,
	Belt: Color3?,
	Hair: Color3?,
	HairNeon: boolean?,
	HeightScale: number?,
	WidthScale: number?,
	DepthScale: number?,
}

type GraftOptions = {
	SkipFaceAndHairIfCatalog: boolean,
}

type SculptAppearanceOptions = {
	ApplyUpper: boolean?,
	ApplyLower: boolean?,
	PreserveHeadColor: boolean?,
}

local UnitModelFactory = {}

local R15_VERSION = 2
local PROCEDURAL_BUILD_WORKERS = 4
local MAX_BUILD_WORKERS = 6

local CHARACTER_CATALOG_DATA: { CatalogUnitPreset } = {}

local DISABLED_HUMANOID_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Dead,
}

local R6_CORE_PART_NAMES: { [string]: boolean } = {
	HumanoidRootPart = true,
	Torso = true,
	Head = true,
	LeftArm = true,
	RightArm = true,
	LeftLeg = true,
	RightLeg = true,
}

local WEAPON_DETAIL_PREFIXES: { string } = {
	"Weapon",
	"Kanabo",
	"Clima",
	"Hammer",
	"Cleaver",
	"InvertedSpear",
	"Kabuto",
	"EnergyOrb",
}

local TORSO_DETAIL_PREFIXES: { string } = {
	"Back",
	"Cape",
	"Hagoromo",
	"AuraSpike",
}

local HIP_DETAIL_PREFIXES: { string } = {
	"HipKatana",
}

local BLOCKY_HAIR_PREFIXES: { string } = {
	"HairOrCrown",
	"HairSpike",
	"TallSpike",
	"HairBack",
	"HairBang",
}

local SKIN_ANIME = Color3.fromRGB(255, 214, 178)
local SKIN_WARM = Color3.fromRGB(245, 200, 162)
local SKIN_TAN = Color3.fromRGB(224, 174, 130)
local SKIN_NAMEK = Color3.fromRGB(102, 187, 106)
local SKIN_PANDA = Color3.fromRGB(242, 242, 248)
local SKIN_CHOPPER = Color3.fromRGB(212, 162, 114)
local SKIN_KAIDO = Color3.fromRGB(236, 198, 172)
local SKIN_KAIDO_FLAME = Color3.fromRGB(255, 148, 78)

local GLOVE_WHITE = Color3.fromRGB(242, 244, 250)
local BOOT_DARK = Color3.fromRGB(28, 32, 44)
local SANDAL_WOOD = Color3.fromRGB(168, 128, 86)

local function makePalette(cfg: {
	Skin: Color3?,
	Torso: Color3,
	LowerTorso: Color3?,
	UpperArm: Color3?,
	LowerArm: Color3?,
	Hand: Color3?,
	Leg: Color3,
	LowerLeg: Color3?,
	Foot: Color3?,
	Collar: Color3?,
	Wristband: Color3?,
	BootCuff: Color3?,
	Belt: Color3?,
	Hair: Color3?,
	HairNeon: boolean?,
	HeightScale: number?,
	WidthScale: number?,
	DepthScale: number?,
}): R15UnitPalette
	local skin = cfg.Skin or SKIN_ANIME
	return {
		Skin = skin,
		Torso = cfg.Torso,
		LowerTorso = cfg.LowerTorso or cfg.Leg,
		UpperArm = cfg.UpperArm or cfg.Torso,
		LowerArm = cfg.LowerArm or skin,
		Hand = cfg.Hand or skin,
		UpperLeg = cfg.Leg,
		LowerLeg = cfg.LowerLeg or cfg.Leg,
		Foot = cfg.Foot or BOOT_DARK,
		Collar = cfg.Collar,
		Wristband = cfg.Wristband,
		BootCuff = cfg.BootCuff,
		Belt = cfg.Belt,
		Hair = cfg.Hair,
		HairNeon = cfg.HairNeon,
		HeightScale = cfg.HeightScale,
		WidthScale = cfg.WidthScale,
		DepthScale = cfg.DepthScale,
	}
end

local UNIT_PALETTES: { [string]: R15UnitPalette } = {
	-- Dragon Ball (15)
	DB_Krillin = makePalette({
		Torso = Color3.fromRGB(238, 114, 38),
		LowerTorso = Color3.fromRGB(238, 114, 38),
		UpperArm = Color3.fromRGB(36, 78, 178),
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(238, 114, 38),
		Foot = Color3.fromRGB(34, 42, 62),
		Collar = Color3.fromRGB(36, 78, 178),
		Wristband = Color3.fromRGB(36, 78, 178),
		BootCuff = Color3.fromRGB(238, 240, 248),
		Belt = Color3.fromRGB(36, 78, 178),
	}),
	DB_Yamcha = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(232, 108, 44),
		LowerTorso = Color3.fromRGB(232, 108, 44),
		UpperArm = SKIN_WARM,
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(232, 108, 44),
		Foot = Color3.fromRGB(32, 36, 48),
		Collar = Color3.fromRGB(48, 88, 184),
		Wristband = Color3.fromRGB(48, 88, 184),
		BootCuff = Color3.fromRGB(236, 238, 244),
		Belt = Color3.fromRGB(48, 88, 184),
		Hair = Color3.fromRGB(28, 28, 36),
	}),
	DB_Tien = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(64, 152, 92),
		LowerTorso = Color3.fromRGB(52, 128, 78),
		UpperArm = SKIN_WARM,
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(52, 128, 78),
		Foot = Color3.fromRGB(36, 40, 52),
		Wristband = Color3.fromRGB(224, 68, 68),
		BootCuff = Color3.fromRGB(240, 240, 246),
		Belt = Color3.fromRGB(238, 206, 92),
	}),
	DB_Piccolo = makePalette({
		Skin = SKIN_NAMEK,
		Torso = Color3.fromRGB(116, 62, 168),
		LowerTorso = Color3.fromRGB(116, 62, 168),
		UpperArm = SKIN_NAMEK,
		LowerArm = SKIN_NAMEK,
		Leg = Color3.fromRGB(116, 62, 168),
		Foot = Color3.fromRGB(132, 82, 56),
		Collar = Color3.fromRGB(238, 240, 248),
		Belt = Color3.fromRGB(214, 64, 72),
		HeightScale = 1.08,
		WidthScale = 1.04,
	}),
	DB_Gohan = makePalette({
		Torso = Color3.fromRGB(112, 66, 178),
		LowerTorso = Color3.fromRGB(112, 66, 178),
		UpperArm = SKIN_ANIME,
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(112, 66, 178),
		Foot = Color3.fromRGB(34, 42, 64),
		Wristband = Color3.fromRGB(218, 62, 68),
		BootCuff = Color3.fromRGB(238, 240, 246),
		Belt = Color3.fromRGB(218, 62, 68),
		Hair = Color3.fromRGB(26, 28, 36),
	}),
	DB_Gohan_Evo = makePalette({
		Torso = Color3.fromRGB(108, 62, 172),
		LowerTorso = Color3.fromRGB(92, 52, 148),
		UpperArm = SKIN_ANIME,
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(92, 52, 148),
		Foot = Color3.fromRGB(36, 40, 56),
		Wristband = Color3.fromRGB(228, 56, 78),
		BootCuff = Color3.fromRGB(235, 240, 248),
		Belt = Color3.fromRGB(228, 56, 78),
		Hair = Color3.fromRGB(232, 238, 248),
		HairNeon = true,
	}),
	DB_Trunks = makePalette({
		Torso = Color3.fromRGB(68, 118, 212),
		LowerTorso = Color3.fromRGB(42, 46, 58),
		UpperArm = Color3.fromRGB(68, 118, 212),
		LowerArm = Color3.fromRGB(68, 118, 212),
		Leg = Color3.fromRGB(42, 46, 58),
		Foot = Color3.fromRGB(212, 176, 72),
		Collar = Color3.fromRGB(54, 96, 182),
		BootCuff = Color3.fromRGB(212, 176, 72),
		Belt = Color3.fromRGB(212, 176, 72),
		Hair = Color3.fromRGB(186, 152, 238),
	}),
	DB_Trunks_Evo = makePalette({
		Torso = Color3.fromRGB(72, 132, 228),
		LowerTorso = Color3.fromRGB(42, 46, 58),
		UpperArm = Color3.fromRGB(72, 132, 228),
		LowerArm = Color3.fromRGB(72, 132, 228),
		Leg = Color3.fromRGB(42, 46, 58),
		Foot = Color3.fromRGB(255, 214, 72),
		Collar = Color3.fromRGB(72, 218, 255),
		BootCuff = Color3.fromRGB(255, 214, 72),
		Belt = Color3.fromRGB(255, 214, 72),
		Hair = Color3.fromRGB(255, 224, 72),
		HairNeon = true,
	}),
	DB_Vegeta = makePalette({
		Torso = Color3.fromRGB(238, 242, 248),
		LowerTorso = Color3.fromRGB(42, 78, 178),
		UpperArm = Color3.fromRGB(42, 78, 178),
		LowerArm = Color3.fromRGB(42, 78, 178),
		Hand = GLOVE_WHITE,
		Leg = Color3.fromRGB(42, 78, 178),
		Foot = GLOVE_WHITE,
		Collar = Color3.fromRGB(245, 198, 62),
		Wristband = GLOVE_WHITE,
		BootCuff = Color3.fromRGB(245, 198, 62),
		Belt = Color3.fromRGB(245, 198, 62),
		Hair = Color3.fromRGB(24, 26, 34),
	}),
	DB_Vegeta_Evo = makePalette({
		Torso = Color3.fromRGB(58, 52, 98),
		LowerTorso = Color3.fromRGB(46, 42, 82),
		UpperArm = SKIN_ANIME,
		LowerArm = SKIN_ANIME,
		Hand = GLOVE_WHITE,
		Leg = Color3.fromRGB(46, 42, 82),
		Foot = GLOVE_WHITE,
		Wristband = Color3.fromRGB(178, 68, 245),
		BootCuff = Color3.fromRGB(255, 198, 72),
		Belt = Color3.fromRGB(255, 198, 72),
		Hair = Color3.fromRGB(168, 74, 242),
		HairNeon = true,
	}),
	DB_Goku = makePalette({
		Torso = Color3.fromRGB(238, 114, 38),
		LowerTorso = Color3.fromRGB(238, 114, 38),
		UpperArm = Color3.fromRGB(32, 82, 198),
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(238, 114, 38),
		Foot = Color3.fromRGB(32, 48, 112),
		Collar = Color3.fromRGB(32, 82, 198),
		Wristband = Color3.fromRGB(32, 82, 198),
		BootCuff = Color3.fromRGB(238, 62, 62),
		Belt = Color3.fromRGB(32, 82, 198),
		Hair = Color3.fromRGB(24, 24, 30),
	}),
	DB_Goku_Evo = makePalette({
		Torso = Color3.fromRGB(36, 72, 168),
		LowerTorso = Color3.fromRGB(36, 72, 168),
		UpperArm = SKIN_ANIME,
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(36, 72, 168),
		Foot = Color3.fromRGB(30, 42, 92),
		Wristband = Color3.fromRGB(108, 206, 255),
		BootCuff = Color3.fromRGB(115, 206, 255),
		Belt = Color3.fromRGB(108, 206, 255),
		Hair = Color3.fromRGB(224, 238, 255),
		HairNeon = true,
	}),
	DB_Broly = makePalette({
		Torso = SKIN_ANIME,
		LowerTorso = Color3.fromRGB(68, 212, 92),
		UpperArm = SKIN_ANIME,
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(122, 56, 152),
		Foot = Color3.fromRGB(36, 42, 48),
		Collar = Color3.fromRGB(58, 62, 74),
		Wristband = Color3.fromRGB(68, 212, 92),
		BootCuff = Color3.fromRGB(240, 212, 82),
		Belt = Color3.fromRGB(68, 212, 92),
		Hair = Color3.fromRGB(28, 36, 32),
		HeightScale = 1.12,
		WidthScale = 1.16,
		DepthScale = 1.12,
	}),
	DB_Broly_Evo = makePalette({
		Torso = SKIN_ANIME,
		LowerTorso = Color3.fromRGB(52, 238, 108),
		UpperArm = SKIN_ANIME,
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(98, 42, 138),
		Foot = Color3.fromRGB(32, 38, 44),
		Wristband = Color3.fromRGB(92, 255, 112),
		BootCuff = Color3.fromRGB(245, 255, 138),
		Belt = Color3.fromRGB(52, 238, 108),
		Hair = Color3.fromRGB(108, 255, 86),
		HairNeon = true,
		HeightScale = 1.16,
		WidthScale = 1.20,
		DepthScale = 1.16,
	}),
	DB_Vegito_Craft = makePalette({
		Torso = Color3.fromRGB(36, 86, 198),
		LowerTorso = Color3.fromRGB(36, 86, 198),
		UpperArm = Color3.fromRGB(238, 114, 38),
		LowerArm = GLOVE_WHITE,
		Hand = GLOVE_WHITE,
		Leg = Color3.fromRGB(36, 86, 198),
		Foot = GLOVE_WHITE,
		Collar = Color3.fromRGB(238, 114, 38),
		Wristband = Color3.fromRGB(255, 212, 68),
		BootCuff = Color3.fromRGB(255, 212, 68),
		Belt = Color3.fromRGB(255, 212, 68),
		Hair = Color3.fromRGB(48, 188, 255),
		HairNeon = true,
		HeightScale = 1.06,
		WidthScale = 1.06,
	}),

	-- One Piece (15)
	OP_Usopp = makePalette({
		Skin = SKIN_TAN,
		Torso = Color3.fromRGB(146, 118, 72),
		LowerTorso = Color3.fromRGB(108, 86, 56),
		UpperArm = SKIN_TAN,
		LowerArm = SKIN_TAN,
		Leg = Color3.fromRGB(108, 86, 56),
		Foot = Color3.fromRGB(72, 56, 42),
		Wristband = Color3.fromRGB(238, 240, 248),
		Belt = Color3.fromRGB(255, 168, 52),
		Hair = Color3.fromRGB(28, 28, 34),
	}),
	OP_Chopper = makePalette({
		Skin = SKIN_CHOPPER,
		Torso = Color3.fromRGB(110, 198, 255),
		LowerTorso = Color3.fromRGB(162, 68, 78),
		UpperArm = SKIN_CHOPPER,
		LowerArm = SKIN_CHOPPER,
		Hand = Color3.fromRGB(78, 52, 34),
		Leg = Color3.fromRGB(162, 68, 78),
		LowerLeg = SKIN_CHOPPER,
		Foot = Color3.fromRGB(64, 42, 28),
		Belt = Color3.fromRGB(240, 224, 120),
		HeightScale = 0.88,
		WidthScale = 0.94,
	}),
	OP_Nami = makePalette({
		Torso = Color3.fromRGB(72, 168, 232),
		LowerTorso = Color3.fromRGB(48, 82, 152),
		UpperArm = SKIN_ANIME,
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(48, 82, 152),
		LowerLeg = SKIN_ANIME,
		Foot = Color3.fromRGB(196, 118, 68),
		Wristband = Color3.fromRGB(255, 216, 72),
		Belt = Color3.fromRGB(255, 216, 72),
		Hair = Color3.fromRGB(245, 138, 56),
	}),
	OP_Sanji = makePalette({
		Torso = Color3.fromRGB(34, 38, 52),
		LowerTorso = Color3.fromRGB(30, 34, 46),
		UpperArm = Color3.fromRGB(34, 38, 52),
		LowerArm = Color3.fromRGB(34, 38, 52),
		Leg = Color3.fromRGB(30, 34, 46),
		Foot = Color3.fromRGB(24, 26, 36),
		Collar = Color3.fromRGB(68, 124, 212),
		Belt = Color3.fromRGB(232, 192, 56),
		Hair = Color3.fromRGB(248, 218, 78),
	}),
	OP_Law = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(228, 198, 64),
		LowerTorso = Color3.fromRGB(36, 38, 48),
		UpperArm = Color3.fromRGB(36, 38, 48),
		LowerArm = Color3.fromRGB(36, 38, 48),
		Hand = SKIN_WARM,
		Leg = Color3.fromRGB(48, 62, 108),
		Foot = Color3.fromRGB(28, 30, 38),
		Collar = Color3.fromRGB(36, 38, 48),
		Wristband = Color3.fromRGB(92, 224, 245),
		Belt = Color3.fromRGB(92, 224, 245),
		Hair = Color3.fromRGB(28, 30, 38),
	}),
	OP_Law_Evo = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(240, 212, 72),
		LowerTorso = Color3.fromRGB(32, 34, 44),
		UpperArm = Color3.fromRGB(32, 34, 44),
		LowerArm = Color3.fromRGB(32, 34, 44),
		Hand = SKIN_WARM,
		Leg = Color3.fromRGB(42, 54, 96),
		Foot = Color3.fromRGB(24, 26, 36),
		Collar = Color3.fromRGB(32, 34, 44),
		Wristband = Color3.fromRGB(115, 245, 255),
		Belt = Color3.fromRGB(115, 245, 255),
		Hair = Color3.fromRGB(28, 30, 38),
	}),
	OP_Zoro = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(36, 98, 56),
		LowerTorso = Color3.fromRGB(198, 52, 62),
		UpperArm = Color3.fromRGB(36, 98, 56),
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(32, 36, 44),
		Foot = Color3.fromRGB(26, 28, 34),
		Collar = Color3.fromRGB(48, 128, 72),
		BootCuff = Color3.fromRGB(36, 98, 56),
		Belt = Color3.fromRGB(198, 52, 62),
		Hair = Color3.fromRGB(54, 178, 86),
	}),
	OP_Zoro_Evo = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(28, 72, 46),
		LowerTorso = Color3.fromRGB(186, 82, 245),
		UpperArm = Color3.fromRGB(28, 72, 46),
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(28, 30, 38),
		Foot = Color3.fromRGB(22, 24, 30),
		Collar = Color3.fromRGB(186, 82, 245),
		Wristband = Color3.fromRGB(186, 82, 245),
		Belt = Color3.fromRGB(186, 82, 245),
		Hair = Color3.fromRGB(48, 218, 98),
	}),
	OP_Shanks = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(238, 240, 248),
		LowerTorso = Color3.fromRGB(198, 46, 56),
		UpperArm = Color3.fromRGB(238, 240, 248),
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(68, 56, 48),
		Foot = SANDAL_WOOD,
		Collar = Color3.fromRGB(32, 34, 44),
		Belt = Color3.fromRGB(198, 46, 56),
		Hair = Color3.fromRGB(204, 42, 52),
	}),
	OP_Shanks_Evo = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(238, 240, 248),
		LowerTorso = Color3.fromRGB(148, 28, 38),
		UpperArm = Color3.fromRGB(238, 240, 248),
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(48, 38, 34),
		Foot = SANDAL_WOOD,
		Collar = Color3.fromRGB(168, 28, 42),
		Wristband = Color3.fromRGB(255, 86, 86),
		Belt = Color3.fromRGB(255, 86, 86),
		Hair = Color3.fromRGB(232, 38, 48),
	}),
	OP_Luffy = makePalette({
		Torso = Color3.fromRGB(224, 52, 56),
		LowerTorso = Color3.fromRGB(248, 212, 72),
		UpperArm = Color3.fromRGB(224, 52, 56),
		LowerArm = SKIN_ANIME,
		Leg = Color3.fromRGB(52, 92, 178),
		LowerLeg = SKIN_ANIME,
		Foot = SANDAL_WOOD,
		Belt = Color3.fromRGB(248, 212, 72),
		Hair = Color3.fromRGB(24, 24, 30),
	}),
	OP_Luffy_Evo = makePalette({
		Torso = Color3.fromRGB(242, 244, 252),
		LowerTorso = Color3.fromRGB(168, 86, 232),
		UpperArm = Color3.fromRGB(248, 248, 255),
		LowerArm = Color3.fromRGB(248, 248, 255),
		Hand = Color3.fromRGB(248, 248, 255),
		Leg = Color3.fromRGB(238, 240, 250),
		LowerLeg = Color3.fromRGB(248, 248, 255),
		Foot = Color3.fromRGB(248, 248, 255),
		Wristband = Color3.fromRGB(255, 214, 96),
		Belt = Color3.fromRGB(168, 86, 232),
		Hair = Color3.fromRGB(248, 248, 255),
		HairNeon = true,
	}),
	OP_Kaido = makePalette({
		Skin = SKIN_KAIDO,
		Torso = SKIN_KAIDO,
		LowerTorso = Color3.fromRGB(240, 186, 72),
		UpperArm = SKIN_KAIDO,
		LowerArm = SKIN_KAIDO,
		Leg = Color3.fromRGB(48, 52, 78),
		Foot = Color3.fromRGB(34, 36, 48),
		Wristband = Color3.fromRGB(72, 76, 92),
		BootCuff = Color3.fromRGB(240, 186, 72),
		Belt = Color3.fromRGB(240, 186, 72),
		Hair = Color3.fromRGB(24, 26, 36),
		HeightScale = 1.15,
		WidthScale = 1.18,
		DepthScale = 1.14,
	}),
	OP_Kaido_Evo = makePalette({
		Skin = SKIN_KAIDO_FLAME,
		Torso = Color3.fromRGB(255, 128, 56),
		LowerTorso = Color3.fromRGB(255, 216, 78),
		UpperArm = Color3.fromRGB(255, 148, 72),
		LowerArm = Color3.fromRGB(255, 148, 72),
		Leg = Color3.fromRGB(58, 38, 42),
		Foot = Color3.fromRGB(42, 26, 30),
		Wristband = Color3.fromRGB(255, 216, 78),
		BootCuff = Color3.fromRGB(255, 118, 42),
		Belt = Color3.fromRGB(255, 216, 78),
		Hair = Color3.fromRGB(255, 112, 42),
		HairNeon = true,
		HeightScale = 1.18,
		WidthScale = 1.22,
		DepthScale = 1.16,
	}),
	OP_Roger_Craft = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(204, 48, 54),
		LowerTorso = Color3.fromRGB(255, 206, 72),
		UpperArm = Color3.fromRGB(212, 46, 52),
		LowerArm = Color3.fromRGB(212, 46, 52),
		Hand = SKIN_WARM,
		Leg = Color3.fromRGB(36, 38, 48),
		Foot = Color3.fromRGB(24, 26, 34),
		Collar = Color3.fromRGB(255, 206, 72),
		Wristband = Color3.fromRGB(255, 206, 72),
		BootCuff = Color3.fromRGB(255, 206, 72),
		Belt = Color3.fromRGB(255, 206, 72),
		Hair = Color3.fromRGB(26, 28, 34),
		HeightScale = 1.08,
		WidthScale = 1.08,
	}),

	-- Jujutsu Kaisen (15)
	JJK_Miwa = makePalette({
		Torso = Color3.fromRGB(32, 44, 72),
		LowerTorso = Color3.fromRGB(28, 38, 62),
		UpperArm = Color3.fromRGB(32, 44, 72),
		LowerArm = Color3.fromRGB(32, 44, 72),
		Leg = Color3.fromRGB(28, 38, 62),
		LowerLeg = SKIN_ANIME,
		Foot = Color3.fromRGB(48, 38, 34),
		Collar = Color3.fromRGB(238, 240, 248),
		Belt = Color3.fromRGB(214, 232, 255),
		Hair = Color3.fromRGB(118, 196, 245),
	}),
	JJK_Miwa_Evo = makePalette({
		Torso = Color3.fromRGB(26, 36, 62),
		LowerTorso = Color3.fromRGB(22, 30, 52),
		UpperArm = Color3.fromRGB(26, 36, 62),
		LowerArm = Color3.fromRGB(26, 36, 62),
		Leg = Color3.fromRGB(22, 30, 52),
		LowerLeg = SKIN_ANIME,
		Foot = Color3.fromRGB(42, 34, 30),
		Collar = Color3.fromRGB(118, 212, 255),
		Belt = Color3.fromRGB(235, 245, 255),
		Hair = Color3.fromRGB(98, 186, 245),
	}),
	JJK_Panda = makePalette({
		Skin = SKIN_PANDA,
		Torso = SKIN_PANDA,
		LowerTorso = Color3.fromRGB(32, 34, 42),
		UpperArm = Color3.fromRGB(32, 34, 42),
		LowerArm = Color3.fromRGB(32, 34, 42),
		Hand = Color3.fromRGB(28, 30, 38),
		Leg = Color3.fromRGB(32, 34, 42),
		Foot = Color3.fromRGB(24, 26, 32),
		Wristband = Color3.fromRGB(212, 62, 72),
		Belt = Color3.fromRGB(212, 62, 72),
		HeightScale = 1.06,
		WidthScale = 1.16,
		DepthScale = 1.12,
	}),
	JJK_Nobara = makePalette({
		Torso = Color3.fromRGB(34, 38, 62),
		LowerTorso = Color3.fromRGB(34, 38, 62),
		UpperArm = Color3.fromRGB(34, 38, 62),
		LowerArm = Color3.fromRGB(34, 38, 62),
		Leg = Color3.fromRGB(34, 38, 62),
		LowerLeg = Color3.fromRGB(28, 30, 42),
		Foot = Color3.fromRGB(92, 56, 38),
		Collar = Color3.fromRGB(218, 178, 86),
		Belt = Color3.fromRGB(142, 92, 56),
		Hair = Color3.fromRGB(168, 92, 62),
	}),
	JJK_Nobara_Evo = makePalette({
		Torso = Color3.fromRGB(42, 32, 58),
		LowerTorso = Color3.fromRGB(36, 28, 52),
		UpperArm = Color3.fromRGB(42, 32, 58),
		LowerArm = Color3.fromRGB(42, 32, 58),
		Leg = Color3.fromRGB(36, 28, 52),
		LowerLeg = Color3.fromRGB(28, 24, 38),
		Foot = Color3.fromRGB(92, 56, 38),
		Collar = Color3.fromRGB(255, 138, 186),
		Belt = Color3.fromRGB(186, 102, 72),
		Hair = Color3.fromRGB(186, 102, 72),
	}),
	JJK_Nanami = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(214, 192, 118),
		LowerTorso = Color3.fromRGB(186, 166, 102),
		UpperArm = Color3.fromRGB(214, 192, 118),
		LowerArm = Color3.fromRGB(214, 192, 118),
		Leg = Color3.fromRGB(186, 166, 102),
		Foot = Color3.fromRGB(58, 42, 32),
		Collar = Color3.fromRGB(68, 138, 212),
		Wristband = Color3.fromRGB(238, 240, 246),
		Belt = Color3.fromRGB(68, 138, 212),
		Hair = Color3.fromRGB(232, 206, 108),
		HeightScale = 1.04,
	}),
	JJK_Inumaki = makePalette({
		Torso = Color3.fromRGB(32, 38, 60),
		LowerTorso = Color3.fromRGB(28, 32, 50),
		UpperArm = Color3.fromRGB(32, 38, 60),
		LowerArm = Color3.fromRGB(32, 38, 60),
		Leg = Color3.fromRGB(28, 32, 50),
		Foot = Color3.fromRGB(24, 26, 36),
		Collar = Color3.fromRGB(228, 232, 245),
		Wristband = Color3.fromRGB(168, 92, 235),
		Belt = Color3.fromRGB(168, 92, 235),
		Hair = Color3.fromRGB(228, 232, 245),
	}),
	JJK_Megumi = makePalette({
		Torso = Color3.fromRGB(34, 40, 64),
		LowerTorso = Color3.fromRGB(28, 32, 52),
		UpperArm = Color3.fromRGB(34, 40, 64),
		LowerArm = Color3.fromRGB(34, 40, 64),
		Leg = Color3.fromRGB(28, 32, 52),
		Foot = Color3.fromRGB(22, 24, 34),
		Collar = Color3.fromRGB(98, 66, 178),
		Wristband = Color3.fromRGB(98, 66, 178),
		Belt = Color3.fromRGB(98, 66, 178),
		Hair = Color3.fromRGB(26, 30, 48),
	}),
	JJK_Megumi_Evo = makePalette({
		Torso = Color3.fromRGB(24, 28, 48),
		LowerTorso = Color3.fromRGB(20, 22, 38),
		UpperArm = Color3.fromRGB(24, 28, 48),
		LowerArm = Color3.fromRGB(24, 28, 48),
		Leg = Color3.fromRGB(20, 22, 38),
		Foot = Color3.fromRGB(18, 20, 30),
		Collar = Color3.fromRGB(132, 92, 232),
		Wristband = Color3.fromRGB(132, 92, 232),
		Belt = Color3.fromRGB(132, 92, 232),
		Hair = Color3.fromRGB(22, 24, 42),
	}),
	JJK_Yuji = makePalette({
		Torso = Color3.fromRGB(32, 36, 52),
		LowerTorso = Color3.fromRGB(30, 32, 46),
		UpperArm = Color3.fromRGB(32, 36, 52),
		LowerArm = Color3.fromRGB(32, 36, 52),
		Leg = Color3.fromRGB(30, 32, 46),
		Foot = Color3.fromRGB(214, 58, 68),
		Collar = Color3.fromRGB(224, 68, 82),
		Wristband = Color3.fromRGB(224, 68, 82),
		Belt = Color3.fromRGB(224, 68, 82),
		Hair = Color3.fromRGB(242, 132, 148),
	}),
	JJK_Yuji_Evo = makePalette({
		Torso = Color3.fromRGB(36, 28, 44),
		LowerTorso = Color3.fromRGB(28, 24, 38),
		UpperArm = Color3.fromRGB(36, 28, 44),
		LowerArm = Color3.fromRGB(224, 62, 82),
		Leg = Color3.fromRGB(28, 24, 38),
		Foot = Color3.fromRGB(242, 68, 86),
		Collar = Color3.fromRGB(255, 86, 118),
		Wristband = Color3.fromRGB(255, 86, 118),
		Belt = Color3.fromRGB(255, 86, 118),
		Hair = Color3.fromRGB(248, 148, 168),
		HairNeon = true,
	}),
	JJK_Yuji_Evo2 = makePalette({
		Torso = Color3.fromRGB(30, 22, 42),
		LowerTorso = Color3.fromRGB(24, 18, 34),
		UpperArm = Color3.fromRGB(30, 22, 42),
		LowerArm = Color3.fromRGB(255, 58, 92),
		Leg = Color3.fromRGB(24, 18, 34),
		Foot = Color3.fromRGB(255, 224, 148),
		Collar = Color3.fromRGB(255, 224, 148),
		Wristband = Color3.fromRGB(255, 58, 92),
		Belt = Color3.fromRGB(255, 224, 148),
		Hair = Color3.fromRGB(255, 168, 188),
		HairNeon = true,
	}),
	JJK_Yuta = makePalette({
		Torso = Color3.fromRGB(238, 240, 248),
		LowerTorso = Color3.fromRGB(28, 32, 46),
		UpperArm = Color3.fromRGB(238, 240, 248),
		LowerArm = Color3.fromRGB(238, 240, 248),
		Leg = Color3.fromRGB(28, 32, 46),
		Foot = Color3.fromRGB(22, 24, 34),
		Collar = Color3.fromRGB(28, 32, 46),
		Wristband = Color3.fromRGB(168, 72, 232),
		Belt = Color3.fromRGB(168, 72, 232),
		Hair = Color3.fromRGB(32, 36, 52),
	}),
	JJK_Yuta_Evo = makePalette({
		Torso = Color3.fromRGB(250, 250, 255),
		LowerTorso = Color3.fromRGB(28, 30, 44),
		UpperArm = Color3.fromRGB(250, 250, 255),
		LowerArm = Color3.fromRGB(250, 250, 255),
		Leg = Color3.fromRGB(28, 30, 44),
		Foot = Color3.fromRGB(22, 24, 34),
		Collar = Color3.fromRGB(198, 92, 255),
		Wristband = Color3.fromRGB(198, 92, 255),
		Belt = Color3.fromRGB(198, 92, 255),
		Hair = Color3.fromRGB(24, 28, 44),
	}),
	JJK_Gojo = makePalette({
		Torso = Color3.fromRGB(26, 32, 48),
		LowerTorso = Color3.fromRGB(22, 26, 40),
		UpperArm = Color3.fromRGB(26, 32, 48),
		LowerArm = Color3.fromRGB(26, 32, 48),
		Leg = Color3.fromRGB(22, 26, 40),
		Foot = Color3.fromRGB(18, 20, 30),
		Collar = Color3.fromRGB(38, 46, 68),
		Wristband = Color3.fromRGB(82, 182, 255),
		Belt = Color3.fromRGB(82, 182, 255),
		Hair = Color3.fromRGB(238, 244, 255),
		HeightScale = 1.04,
	}),
	JJK_Gojo_Evo = makePalette({
		Torso = Color3.fromRGB(28, 36, 56),
		LowerTorso = Color3.fromRGB(24, 28, 44),
		UpperArm = Color3.fromRGB(28, 36, 56),
		LowerArm = Color3.fromRGB(28, 36, 56),
		Leg = Color3.fromRGB(24, 28, 44),
		Foot = Color3.fromRGB(18, 22, 34),
		Collar = Color3.fromRGB(192, 92, 255),
		Wristband = Color3.fromRGB(192, 92, 255),
		Belt = Color3.fromRGB(192, 92, 255),
		Hair = Color3.fromRGB(245, 248, 255),
		HairNeon = true,
		HeightScale = 1.06,
	}),
	JJK_Gojo_Evo2 = makePalette({
		Torso = Color3.fromRGB(32, 42, 72),
		LowerTorso = Color3.fromRGB(24, 30, 52),
		UpperArm = Color3.fromRGB(32, 42, 72),
		LowerArm = Color3.fromRGB(32, 42, 72),
		Leg = Color3.fromRGB(24, 30, 52),
		Foot = Color3.fromRGB(18, 24, 42),
		Collar = Color3.fromRGB(145, 224, 255),
		Wristband = Color3.fromRGB(238, 168, 255),
		Belt = Color3.fromRGB(145, 224, 255),
		Hair = Color3.fromRGB(250, 252, 255),
		HairNeon = true,
		HeightScale = 1.08,
	}),
	JJK_Sukuna = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(238, 234, 236),
		LowerTorso = Color3.fromRGB(188, 38, 52),
		UpperArm = SKIN_WARM,
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(32, 28, 38),
		Foot = SANDAL_WOOD,
		Collar = Color3.fromRGB(28, 24, 34),
		Wristband = Color3.fromRGB(28, 24, 34),
		Belt = Color3.fromRGB(188, 38, 52),
		Hair = Color3.fromRGB(238, 124, 142),
	}),
	JJK_Sukuna_Evo = makePalette({
		Skin = Color3.fromRGB(238, 206, 184),
		Torso = Color3.fromRGB(178, 32, 48),
		LowerTorso = Color3.fromRGB(255, 168, 68),
		UpperArm = Color3.fromRGB(238, 206, 184),
		LowerArm = Color3.fromRGB(238, 206, 184),
		Leg = Color3.fromRGB(28, 24, 32),
		Foot = SANDAL_WOOD,
		Collar = Color3.fromRGB(32, 24, 36),
		Wristband = Color3.fromRGB(32, 24, 36),
		Belt = Color3.fromRGB(255, 168, 68),
		Hair = Color3.fromRGB(245, 132, 152),
		HeightScale = 1.10,
		WidthScale = 1.10,
		DepthScale = 1.08,
	}),
	JJK_Toji_Craft = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(36, 38, 46),
		LowerTorso = Color3.fromRGB(218, 220, 228),
		UpperArm = Color3.fromRGB(36, 38, 46),
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(218, 220, 228),
		Foot = Color3.fromRGB(32, 34, 42),
		Wristband = Color3.fromRGB(168, 224, 255),
		Belt = Color3.fromRGB(168, 224, 255),
		Hair = Color3.fromRGB(26, 28, 36),
		HeightScale = 1.06,
		WidthScale = 1.08,
	}),

	-- Extra non-GameConfig Catalog presets fallback palettes
	["Master Roshi"] = makePalette({
		Skin = SKIN_WARM,
		Torso = Color3.fromRGB(238, 128, 42),
		LowerTorso = Color3.fromRGB(44, 48, 62),
		UpperArm = Color3.fromRGB(238, 128, 42),
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(44, 48, 62),
		LowerLeg = SKIN_WARM,
		Foot = SANDAL_WOOD,
		Collar = Color3.fromRGB(245, 240, 220),
		Belt = Color3.fromRGB(245, 240, 220),
	}),
	["Portgas D. Ace"] = makePalette({
		Skin = SKIN_WARM,
		Torso = SKIN_WARM,
		LowerTorso = Color3.fromRGB(34, 36, 46),
		UpperArm = SKIN_WARM,
		LowerArm = SKIN_WARM,
		Leg = Color3.fromRGB(34, 36, 46),
		LowerLeg = SKIN_WARM,
		Foot = Color3.fromRGB(28, 30, 38),
		Collar = Color3.fromRGB(214, 48, 56),
		Wristband = Color3.fromRGB(238, 124, 38),
		Belt = Color3.fromRGB(238, 124, 38),
	}),
}

local assetTypeCache: { [number]: number } = {}
local knownNonAssetCache: { [number]: boolean } = {}
local bundleItemsCache: { [number]: { number } } = {}
local catalogUpgradedKeys: { [string]: boolean } = {}
local buildStarted = false

local function ensureUnitsAssetFolder(): Folder
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		local folder = Instance.new("Folder")
		folder.Name = "Assets"
		folder.Parent = ReplicatedStorage
		assets = folder
	end

	local realAssets = assets :: Instance
	local units = realAssets:FindFirstChild("Units")
	if not units then
		local folder = Instance.new("Folder")
		folder.Name = "Units"
		folder.Parent = realAssets
		units = folder
	end

	return units :: Folder
end

local function appendCsvId(existingCsv: string, idStr: string): string
	if existingCsv == "" then
		return idStr
	end
	return existingCsv .. "," .. idStr
end

local function fetchAssetTypeId(assetId: number): number?
	local cached = assetTypeCache[assetId]
	if cached then
		return cached
	end
	if knownNonAssetCache[assetId] then
		return nil
	end

	for attempt = 1, 3 do
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(assetId, Enum.InfoType.Asset)
		end)
		if ok and type(info) == "table" and type(info.AssetTypeId) == "number" then
			assetTypeCache[assetId] = info.AssetTypeId
			return info.AssetTypeId
		end

		local errText = string.lower(tostring(info))
		if string.find(errText, "404") or string.find(errText, "bad request") or string.find(errText, "invalid") then
			knownNonAssetCache[assetId] = true
			return nil
		end
		if attempt < 3 then
			task.wait(0.35 * attempt)
		end
	end

	return nil
end

type BundleDetailsResult = {
	AssetIds: { number },
	OutfitId: number?,
}

local bundleDetailsCache: { [number]: BundleDetailsResult } = {}

local function fetchBundleDetails(bundleId: number): BundleDetailsResult?
	local cached = bundleDetailsCache[bundleId]
	if cached then
		return cached
	end

	for attempt = 1, 2 do
		local ok, details = pcall(function()
			return AssetService:GetBundleDetailsAsync(bundleId)
		end)
		if ok and type(details) == "table" and type(details.Items) == "table" then
			local extracted: { number } = {}
			local outfitId: number? = nil
			for _, item in ipairs(details.Items) do
				if type(item) == "table" and type(item.Id) == "number" then
					if item.Type == "Asset" then
						table.insert(extracted, item.Id)
					elseif item.Type == "UserOutfit" and not outfitId then
						outfitId = item.Id
					end
				end
			end
			local res: BundleDetailsResult = { AssetIds = extracted, OutfitId = outfitId }
			bundleDetailsCache[bundleId] = res
			return res
		end
		if attempt < 2 then
			task.wait(0.35)
		end
	end

	return nil
end

type CatalogAssetSlot = {
	Slot: string,
	AssetId: number,
}

local function tryLoadAssetContainer(assetId: number): Instance?
	local ok, res = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if ok and typeof(res) == "Instance" then
		return res
	end
	return nil
end

local function resolveAccessoryFallbackLimb(model: Model, acc: Accessory): (BasePart?, Attachment?)
	local aType = acc.AccessoryType
	local targetLimbName: string
	local preferredAttNames: { string }

	if
		aType == Enum.AccessoryType.Hair
		or aType == Enum.AccessoryType.Hat
		or aType == Enum.AccessoryType.Face
		or aType == Enum.AccessoryType.Eyebrow
		or aType == Enum.AccessoryType.Eyelash
	then
		targetLimbName = "Head"
		preferredAttNames = if aType == Enum.AccessoryType.Face
			then { "FaceFrontAttachment", "FaceCenterAttachment", "HatAttachment", "HairAttachment" }
			elseif aType == Enum.AccessoryType.Hair then { "HairAttachment", "HatAttachment" }
			else { "HatAttachment", "HairAttachment" }
	elseif aType == Enum.AccessoryType.Waist then
		targetLimbName = if model:FindFirstChild("LowerTorso") then "LowerTorso" else "Torso"
		preferredAttNames = { "WaistCenterAttachment", "WaistBackAttachment", "WaistFrontAttachment" }
	else
		targetLimbName = if model:FindFirstChild("UpperTorso") then "UpperTorso" else "Torso"
		preferredAttNames = { "BodyBackAttachment", "BodyFrontAttachment", "NeckAttachment", "LeftCollarAttachment" }
	end

	local limb = model:FindFirstChild(targetLimbName) or model:FindFirstChild("Head") or model.PrimaryPart
	if not limb or not limb:IsA("BasePart") then
		return nil, nil
	end

	for _, attName in ipairs(preferredAttNames) do
		local att = limb:FindFirstChild(attName)
		if att and att:IsA("Attachment") then
			return limb, att
		end
	end
	return limb, limb:FindFirstChildOfClass("Attachment")
end

local function weldAccessoryToCharacter(model: Model, acc: Accessory)
	local handle = acc:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	-- Layered clothing / 3D full-body suits skin via WrapLayer + WrapTarget on Humanoid;
	-- snap Handle near UpperTorso (avoiding stray creator coordinates) and never force a rigid AccessoryWeld.
	if acc:FindFirstChildWhichIsA("WrapLayer", true) ~= nil then
		handle.Anchored = false
		handle.CanCollide = false
		handle.CanTouch = false
		handle.CanQuery = false
		handle.Massless = true
		local torsoPart = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model.PrimaryPart
		if torsoPart and torsoPart:IsA("BasePart") then
			handle.CFrame = torsoPart.CFrame
		end
		return
	end

	-- Weld any secondary BaseParts inside multi-part UGC accessories cleanly to Handle
	for _, desc in ipairs(acc:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= handle then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = true
			local linked = false
			for _, jc in ipairs(desc:GetChildren()) do
				if (jc:IsA("Weld") or jc:IsA("WeldConstraint") or jc:IsA("Motor6D")) and (jc.Part0 == handle or jc.Part1 == handle) then
					linked = true
					break
				end
			end
			if not linked then
				local wc = Instance.new("WeldConstraint")
				wc.Name = "SubPartWeld"
				wc.Part0 = handle
				wc.Part1 = desc
				wc.Parent = handle
			end
		end
	end

	-- Check if Handle already has a valid weld attached to a limb inside model
	for _, child in ipairs(handle:GetChildren()) do
		if (child:IsA("Weld") or child:IsA("Motor6D") or child:IsA("WeldConstraint")) and child.Part0 and child.Part1 then
			if child.Part1:IsDescendantOf(model) and not child.Part1:IsDescendantOf(acc) then
				return
			end
			if child.Part0:IsDescendantOf(model) and not child.Part0:IsDescendantOf(acc) then
				return
			end
		end
	end

	-- Search ALL Attachment descendants on Handle for an exact match on the character body
	local matchedAccAtt: Attachment? = nil
	local matchedPart: BasePart? = nil
	local matchedTargetAtt: Attachment? = nil
	for _, hDesc in ipairs(handle:GetDescendants()) do
		if hDesc:IsA("Attachment") then
			for _, mDesc in ipairs(model:GetDescendants()) do
				if mDesc:IsA("Attachment") and mDesc.Name == hDesc.Name and not mDesc:IsDescendantOf(acc) then
					local p = mDesc.Parent
					if p and p:IsA("BasePart") then
						matchedAccAtt = hDesc
						matchedPart = p
						matchedTargetAtt = mDesc
						break
					end
				end
			end
			if matchedPart then
				break
			end
		end
	end

	if not matchedPart then
		matchedPart, matchedTargetAtt = resolveAccessoryFallbackLimb(model, acc)
		matchedAccAtt = handle:FindFirstChildOfClass("Attachment")
	end

	if matchedPart then
		if matchedTargetAtt and matchedAccAtt then
			handle.CFrame = matchedPart.CFrame * matchedTargetAtt.CFrame * matchedAccAtt.CFrame:Inverse()
			local w = Instance.new("Weld")
			w.Name = "AccessoryWeld"
			w.Part0 = handle
			w.Part1 = matchedPart
			w.C0 = matchedAccAtt.CFrame
			w.C1 = matchedTargetAtt.CFrame
			w.Parent = handle
		elseif matchedTargetAtt then
			handle.CFrame = matchedPart.CFrame * matchedTargetAtt.CFrame
			local w = Instance.new("Weld")
			w.Name = "AccessoryWeld"
			w.Part0 = handle
			w.Part1 = matchedPart
			w.C1 = matchedTargetAtt.CFrame
			w.Parent = handle
		else
			handle.CFrame = matchedPart.CFrame
			local w = Instance.new("Weld")
			w.Name = "AccessoryWeld"
			w.Part0 = handle
			w.Part1 = matchedPart
			w.Parent = handle
		end
	end
end

local function attachLoadedItem(model: Model, humanoid: Humanoid, item: Instance)
	if item:IsA("Accessory") then
		local clonedAcc = item:Clone()
		for _, desc in ipairs(clonedAcc:GetDescendants()) do
			if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Sound") then
				desc:Destroy()
			elseif desc:IsA("BasePart") then
				desc.Anchored = false
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
				desc.Massless = true
			end
		end
		humanoid:AddAccessory(clonedAcc)
		weldAccessoryToCharacter(model, clonedAcc)
	elseif item:IsA("Shirt") then
		local oldShirt = model:FindFirstChildOfClass("Shirt")
		if oldShirt then
			oldShirt:Destroy()
		end
		item:Clone().Parent = model
	elseif item:IsA("Pants") then
		local oldPants = model:FindFirstChildOfClass("Pants")
		if oldPants then
			oldPants:Destroy()
		end
		item:Clone().Parent = model
	elseif item:IsA("ShirtGraphic") then
		local oldGraphic = model:FindFirstChildOfClass("ShirtGraphic")
		if oldGraphic then
			oldGraphic:Destroy()
		end
		item:Clone().Parent = model
	elseif item:IsA("Decal") then
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local face = head:FindFirstChild("face")
			if face and face:IsA("Decal") then
				face.Texture = item.Texture
				face.Transparency = 0
			else
				local cloned = item:Clone()
				cloned.Name = "face"
				cloned.Parent = head
			end
		end
	end
end

local function loadAndAttachAccessoriesAsync(model: Model, slotAssets: { CatalogAssetSlot }): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end

	local appliedFullBodyBundle = false
	for _, entry in ipairs(slotAssets) do
		local container = tryLoadAssetContainer(entry.AssetId)
		if container then
			for _, item in ipairs(container:GetChildren()) do
				attachLoadedItem(model, humanoid, item)
			end
			container:Destroy()
		else
			-- Fallback when ID points to a Roblox Bundle instead of a single Asset
			local bundleInfo = fetchBundleDetails(entry.AssetId)
			if bundleInfo then
				if bundleInfo.OutfitId then
					local okOut, outDesc = pcall(function()
						return Players:GetHumanoidDescriptionFromOutfitIdAsync(bundleInfo.OutfitId :: number)
					end)
					if okOut and outDesc then
						local curDescOk, curDesc = pcall(function()
							return humanoid:GetAppliedDescription()
						end)
						local applyTarget = if curDescOk and curDesc then curDesc else Instance.new("HumanoidDescription")
						if outDesc.Head ~= 0 then applyTarget.Head = outDesc.Head end
						if outDesc.Torso ~= 0 then applyTarget.Torso = outDesc.Torso end
						if outDesc.LeftArm ~= 0 then applyTarget.LeftArm = outDesc.LeftArm end
						if outDesc.RightArm ~= 0 then applyTarget.RightArm = outDesc.RightArm end
						if outDesc.LeftLeg ~= 0 then applyTarget.LeftLeg = outDesc.LeftLeg end
						if outDesc.RightLeg ~= 0 then applyTarget.RightLeg = outDesc.RightLeg end
						local isFullBodyBundle = (outDesc.Torso ~= 0) or (outDesc.Shirt ~= 0) or (outDesc.Pants ~= 0)
						if isFullBodyBundle then
							appliedFullBodyBundle = true
							applyTarget.HeadColor = outDesc.HeadColor
							applyTarget.TorsoColor = outDesc.TorsoColor
							applyTarget.LeftArmColor = outDesc.LeftArmColor
							applyTarget.RightArmColor = outDesc.RightArmColor
							applyTarget.LeftLegColor = outDesc.LeftLegColor
							applyTarget.RightLegColor = outDesc.RightLegColor
							if outDesc.Shirt ~= 0 then applyTarget.Shirt = outDesc.Shirt end
							if outDesc.Pants ~= 0 then applyTarget.Pants = outDesc.Pants end
							if outDesc.GraphicTShirt ~= 0 then applyTarget.GraphicTShirt = outDesc.GraphicTShirt end
						end
						local okBundleAcc, bundleAccs = pcall(function()
							return outDesc:GetAccessories(true)
						end)
						if okBundleAcc and type(bundleAccs) == "table" and #bundleAccs > 0 then
							pcall(function()
								applyTarget:SetAccessories(bundleAccs, true)
							end)
						end
						pcall(function()
							humanoid:ApplyDescription(applyTarget)
						end)
						applyTarget:Destroy()
						outDesc:Destroy()
					end
				else
					for _, subAssetId in ipairs(bundleInfo.AssetIds) do
						local subContainer = tryLoadAssetContainer(subAssetId)
						if subContainer then
							for _, item in ipairs(subContainer:GetChildren()) do
								if item:IsA("Accessory") or item:IsA("Shirt") or item:IsA("Pants") or item:IsA("ShirtGraphic") or item:IsA("Decal") then
									attachLoadedItem(model, humanoid, item)
								end
							end
							subContainer:Destroy()
						end
					end
				end
			end
		end
	end
	return appliedFullBodyBundle
end

local function buildDescriptionForCatalogPreset(
	preset: CatalogUnitPreset,
	_modelKey: string?
): (HumanoidDescription, { CatalogAssetSlot })
	local desc = Instance.new("HumanoidDescription")

	-- Bước A: Tạo khung thân R15 chuẩn (Blocky R15, giữ các bộ phận thân = 0)
	desc.Head = 0
	desc.Torso = 0
	desc.LeftArm = 0
	desc.RightArm = 0
	desc.LeftLeg = 0
	desc.RightLeg = 0
	desc.BodyTypeScale = 0
	desc.ProportionScale = 0
	desc.HeadScale = preset.HeadScale or 1.0
	if preset.HeightScale then
		desc.HeightScale = preset.HeightScale
	end
	if preset.WidthScale then
		desc.WidthScale = preset.WidthScale
	end
	if preset.DepthScale then
		desc.DepthScale = preset.DepthScale
	end

	local r = preset.SkinRGB[1] or 255
	local g = preset.SkinRGB[2] or 204
	local b = preset.SkinRGB[3] or 153
	local skinColor = Color3.fromRGB(r, g, b)

	-- Tô màu da cho cả 6 vùng
	desc.HeadColor = skinColor
	desc.TorsoColor = skinColor
	desc.LeftArmColor = skinColor
	desc.RightArmColor = skinColor
	desc.LeftLegColor = skinColor
	desc.RightLegColor = skinColor

	local slotAssets: { CatalogAssetSlot } = {}
	for _, assetId in ipairs(preset.AssetIds) do
		table.insert(slotAssets, { Slot = "Accessory", AssetId = assetId })
	end

	return desc, slotAssets
end

local function extractNativeR15Animations(model: Model)
	local animateScript = model:FindFirstChild("Animate")
	if not animateScript then
		-- Preserve already-extracted R15Anims on cloned models (e.g. _Evo Catalog clones)
		if not model:FindFirstChild("R15Anims") then
			local animFolder = Instance.new("Folder")
			animFolder.Name = "R15Anims"
			animFolder.Parent = model
		end
		return
	end

	local existingFolder = model:FindFirstChild("R15Anims")
	if existingFolder then
		existingFolder:Destroy()
	end

	local animFolder = Instance.new("Folder")
	animFolder.Name = "R15Anims"
	animFolder.Parent = model

	local function captureAnim(groupNames: { string }, outName: string)
		for _, gName in ipairs(groupNames) do
			local group = animateScript:FindFirstChild(gName)
			if group then
				local anim = group:FindFirstChildOfClass("Animation")
				if anim and anim.AnimationId ~= "" then
					local cloned = anim:Clone()
					cloned.Name = outName
					cloned.Parent = animFolder
					return
				end
			end
		end
	end

	captureAnim({ "idle", "Idle" }, "Idle")
	captureAnim({ "run", "Run" }, "Run")
	captureAnim({ "walk", "Walk" }, "Walk")
	captureAnim({ "toolslash", "ToolSlash", "cheer", "Cheer", "toolnone" }, "Attack")

	animateScript:Destroy()
end

local function sanitizeAccessoryNames(model: Model)
	local accessories: { Accessory } = {}
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("Accessory") then
			table.insert(accessories, child)
		end
	end
	table.sort(accessories, function(a: Accessory, b: Accessory)
		if a.AccessoryType.Value ~= b.AccessoryType.Value then
			return a.AccessoryType.Value < b.AccessoryType.Value
		end
		local ha = a:FindFirstChild("Handle")
		local hb = b:FindFirstChild("Handle")
		local ma = if ha and ha:IsA("MeshPart") then ha.MeshId else ""
		local mb = if hb and hb:IsA("MeshPart") then hb.MeshId else ""
		if ma ~= mb then
			return ma < mb
		end
		return a.Name < b.Name
	end)
	for i, acc in ipairs(accessories) do
		acc.Name = string.format("Acc_%02d", i)
	end
end

local function configureR15Model(model: Model, modelKey: string, displayName: string, isCatalog: boolean)
	model.Name = modelKey

	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		model.PrimaryPart = hrp
		hrp.Transparency = 1
	end

	extractNativeR15Animations(model)
	sanitizeAccessoryNames(model)

	local accessoryCount = 0
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Accessory") then
			accessoryCount += 1
		elseif desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = true
		elseif desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Sound") or desc:IsA("BillboardGui") or desc:IsA("SurfaceGui") then
			desc:Destroy()
		end
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		if not hum:FindFirstChildOfClass("Animator") then
			local animator = Instance.new("Animator")
			animator.Parent = hum
		end
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutoRotate = false
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		for _, stateType in ipairs(DISABLED_HUMANOID_STATES) do
			pcall(function()
				hum:SetStateEnabled(stateType, false)
			end)
		end
	end

	local unitDef = GameConfig.Units[modelKey]
	local hasShirt = model:FindFirstChildOfClass("Shirt") ~= nil
	local hasPants = model:FindFirstChildOfClass("Pants") ~= nil
	model:SetAttribute("IsCatalogR15", true)
	model:SetAttribute("R15Version", R15_VERSION)
	model:SetAttribute("IsArtistModel", isCatalog)
	if isCatalog then
		model:SetAttribute("UseStudioPortraitModel", true)
	end
	model:SetAttribute("HasClassicShirt", hasShirt)
	model:SetAttribute("HasClassicPants", hasPants)
	model:SetAttribute("CatalogName", displayName)
	model:SetAttribute("UnitId", modelKey)
	model:SetAttribute("AccessoryCount", accessoryCount)
	if unitDef then
		model:SetAttribute("IsEvolvedForm", unitDef.IsEvolvedForm == true)
		model:SetAttribute("Rarity", unitDef.Rarity)
		model:SetAttribute("WorldId", unitDef.WorldId)
	end
end

local function attachZoroSantoryuKatanas(model: Model, unitId: string)
	if unitId ~= "OP_Zoro" and unitId ~= "OP_Zoro_Evo" then
		return
	end
	if model:FindFirstChild("SantoryuWeapons") ~= nil then
		return
	end

	local isEvo = (unitId == "OP_Zoro_Evo")
	local rightHandInst = model:FindFirstChild("RightHand")
		or model:FindFirstChild("RightLowerArm")
		or model:FindFirstChild("Right Arm")
	local leftHandInst = model:FindFirstChild("LeftHand")
		or model:FindFirstChild("LeftLowerArm")
		or model:FindFirstChild("Left Arm")
	local headInst = model:FindFirstChild("Head")
	local upperTorsoInst = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")

	local weaponsFolder = Instance.new("Folder")
	weaponsFolder.Name = "SantoryuWeapons"
	weaponsFolder.Parent = model

	local handScale = 1.0
	if upperTorsoInst and upperTorsoInst:IsA("BasePart") and upperTorsoInst.Size.Y > 0.2 then
		handScale = math.clamp(upperTorsoInst.Size.Y / 1.6, 0.85, 1.30)
	end

	local function makeKatanaPart(
		name: string,
		isWedge: boolean,
		shape: Enum.PartType?,
		size: Vector3,
		worldCF: CFrame,
		color: Color3,
		material: Enum.Material,
		targetLimb: BasePart,
		transparency: number?
	): BasePart
		local p: BasePart
		if isWedge then
			local w = Instance.new("WedgePart")
			p = w
		else
			local part = Instance.new("Part")
			if shape then
				part.Shape = shape
			end
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			p = part
		end
		p.Name = name
		p.Size = size
		p.CFrame = worldCF
		p.Color = color
		p.Material = material
		p.Transparency = transparency or 0
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Anchored = false
		p.CastShadow = false
		p.Parent = weaponsFolder

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = targetLimb
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	type KatanaSpec = {
		RootName: string,
		Scale: number,
		HiltColor: Color3,
		TsubaColor: Color3,
		HabakiColor: Color3,
		BladeColor: Color3,
		EdgeColor: Color3,
		EdgeTrans: number,
		BladeWidth: number,
		BladeHeight: number,
		BladeLength: number,
	}

	local function buildKatanaOnLimb(targetLimb: BasePart, baseLocalCF: CFrame, spec: KatanaSpec)
		local s = spec.Scale
		local rootCF = targetLimb.CFrame * baseLocalCF
		local bladeHalfLen = spec.BladeLength * 0.5
		local bladeStartZ = -0.58 * s
		local bladeCenterZ = bladeStartZ - bladeHalfLen * s
		local bladeEndZ = bladeStartZ - spec.BladeLength * s

		-- Tsuka (hilt gripped inside palm / mouth)
		makeKatanaPart(
			spec.RootName .. "_Hilt",
			false,
			Enum.PartType.Block,
			Vector3.new(0.11, 0.14, 0.86) * s,
			rootCF * CFrame.new(0, 0, 0.02 * s),
			spec.HiltColor,
			Enum.Material.SmoothPlastic,
			targetLimb,
			0
		)
		-- Kashira (pommel cap)
		makeKatanaPart(
			spec.RootName .. "_Pommel",
			false,
			Enum.PartType.Block,
			Vector3.new(0.13, 0.16, 0.12) * s,
			rootCF * CFrame.new(0, 0, 0.48 * s),
			spec.TsubaColor,
			Enum.Material.Metal,
			targetLimb,
			0
		)
		-- Tsuba (circular disc handguard)
		makeKatanaPart(
			spec.RootName .. "_Tsuba",
			false,
			Enum.PartType.Cylinder,
			Vector3.new(0.065, 0.34, 0.34) * s,
			rootCF * CFrame.new(0, 0, -0.43 * s) * CFrame.Angles(0, math.pi * 0.5, 0),
			spec.TsubaColor,
			Enum.Material.Metal,
			targetLimb,
			0
		)
		-- Habaki (blade collar)
		makeKatanaPart(
			spec.RootName .. "_Habaki",
			false,
			Enum.PartType.Block,
			Vector3.new(0.105, 0.18, 0.14) * s,
			rootCF * CFrame.new(0, 0, -0.52 * s),
			spec.HabakiColor,
			Enum.Material.Metal,
			targetLimb,
			0
		)
		-- Main Katana Blade
		makeKatanaPart(
			spec.RootName,
			false,
			Enum.PartType.Block,
			Vector3.new(spec.BladeWidth, spec.BladeHeight, spec.BladeLength) * s,
			rootCF * CFrame.new(0, 0, bladeCenterZ),
			spec.BladeColor,
			Enum.Material.Metal,
			targetLimb,
			0
		)
		-- Tapered Kissaki Tip
		makeKatanaPart(
			spec.RootName .. "_Tip",
			true,
			nil,
			Vector3.new(spec.BladeWidth, spec.BladeHeight, 0.36) * s,
			rootCF * CFrame.new(0, 0, bladeEndZ - 0.18 * s),
			spec.BladeColor,
			Enum.Material.Metal,
			targetLimb,
			0
		)
		-- Thin glowing Neon cutting edge strip
		makeKatanaPart(
			spec.RootName .. "_Edge",
			false,
			Enum.PartType.Block,
			Vector3.new(0.032, 0.045, spec.BladeLength * 0.99) * s,
			rootCF * CFrame.new(0, -spec.BladeHeight * 0.48 * s, bladeCenterZ),
			spec.EdgeColor,
			Enum.Material.Neon,
			targetLimb,
			spec.EdgeTrans
		)
	end

	local handEdgeColor = if isEvo then Color3.fromRGB(186, 82, 245) else Color3.fromRGB(48, 218, 98)

	-- 1. Right Hand Katana (Enma / Shusui)
	if rightHandInst and rightHandInst:IsA("BasePart") then
		local rLocalCF = CFrame.new(0, -rightHandInst.Size.Y * 0.22, 0) * CFrame.Angles(math.rad(-14), 0, 0)
		buildKatanaOnLimb(rightHandInst, rLocalCF, {
			RootName = "WeaponKatanaR",
			Scale = handScale,
			HiltColor = Color3.fromRGB(28, 22, 38),
			TsubaColor = Color3.fromRGB(238, 192, 72),
			HabakiColor = if isEvo then Color3.fromRGB(152, 62, 222) else Color3.fromRGB(238, 192, 72),
			BladeColor = Color3.fromRGB(26, 28, 36),
			EdgeColor = handEdgeColor,
			EdgeTrans = 0.08,
			BladeWidth = 0.08,
			BladeHeight = 0.16,
			BladeLength = 3.2,
		})
	end

	-- 2. Left Hand Katana (Sandai Kitetsu)
	if leftHandInst and leftHandInst:IsA("BasePart") then
		local lLocalCF = CFrame.new(0, -leftHandInst.Size.Y * 0.22, 0) * CFrame.Angles(math.rad(-14), 0, 0)
		buildKatanaOnLimb(leftHandInst, lLocalCF, {
			RootName = "WeaponKatanaL",
			Scale = handScale,
			HiltColor = Color3.fromRGB(48, 18, 26),
			TsubaColor = Color3.fromRGB(196, 36, 52),
			HabakiColor = Color3.fromRGB(238, 192, 72),
			BladeColor = Color3.fromRGB(26, 28, 36),
			EdgeColor = handEdgeColor,
			EdgeTrans = 0.08,
			BladeWidth = 0.08,
			BladeHeight = 0.16,
			BladeLength = 3.2,
		})
	end

	-- 3. Mouth Katana (Wado Ichimonji)
	if headInst and headInst:IsA("BasePart") then
		local headScaleY = math.clamp(headInst.Size.Y / 1.2, 0.75, 1.50)
		local headScaleZ = math.clamp(headInst.Size.Z / 1.2, 0.75, 1.50)
		local mouthScale = math.clamp(headScaleY, 0.85, 1.30)
		local mouthLocalCF = CFrame.new(0, -0.22 * headScaleY, -0.58 * headScaleZ)
			* CFrame.Angles(0, math.rad(90), 0)
		buildKatanaOnLimb(headInst, mouthLocalCF, {
			RootName = "WeaponKatanaMouth",
			Scale = mouthScale,
			HiltColor = Color3.fromRGB(238, 240, 246),
			TsubaColor = Color3.fromRGB(238, 240, 246),
			HabakiColor = Color3.fromRGB(224, 206, 152),
			BladeColor = Color3.fromRGB(205, 216, 228),
			EdgeColor = if isEvo then Color3.fromRGB(215, 168, 255) else Color3.fromRGB(228, 252, 238),
			EdgeTrans = 0.18,
			BladeWidth = 0.075,
			BladeHeight = 0.15,
			BladeLength = 3.15,
		})
	end
end

local function attachShanksGryphonSaber(model: Model, unitId: string)
	if unitId ~= "OP_Shanks" and unitId ~= "OP_Shanks_Evo" then
		return
	end
	if model:FindFirstChild("GryphonWeapon") ~= nil then
		return
	end

	local rightHandInst = model:FindFirstChild("RightHand")
		or model:FindFirstChild("RightLowerArm")
		or model:FindFirstChild("Right Arm")
	if not rightHandInst or not rightHandInst:IsA("BasePart") then
		return
	end

	local isEvo = (unitId == "OP_Shanks_Evo")
	local upperTorsoInst = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	local s = 1.0
	if upperTorsoInst and upperTorsoInst:IsA("BasePart") and upperTorsoInst.Size.Y > 0.2 then
		s = math.clamp(upperTorsoInst.Size.Y / 1.6, 0.85, 1.30)
	end

	local weaponFolder = Instance.new("Folder")
	weaponFolder.Name = "GryphonWeapon"
	weaponFolder.Parent = model

	local function makeSaberPart(
		name: string,
		isWedge: boolean,
		shape: Enum.PartType?,
		size: Vector3,
		worldCF: CFrame,
		color: Color3,
		material: Enum.Material,
		transparency: number?
	): BasePart
		local p: BasePart
		if isWedge then
			p = Instance.new("WedgePart")
		else
			local part = Instance.new("Part")
			if shape then
				part.Shape = shape
			end
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			p = part
		end
		p.Name = name
		p.Size = size
		p.CFrame = worldCF
		p.Color = color
		p.Material = material
		p.Transparency = transparency or 0
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Anchored = false
		p.CastShadow = false
		p.Parent = weaponFolder

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = rightHandInst
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	local goldMetal = Color3.fromRGB(238, 192, 72)
	local darkWrap = Color3.fromRGB(36, 28, 32)
	local steelBlade = Color3.fromRGB(224, 232, 244)
	local hakiEdge = if isEvo then Color3.fromRGB(255, 78, 96) else Color3.fromRGB(255, 42, 68)

	-- Grip seated cleanly inside RightHand palm, saber extending forward along swing axis (-Z)
	local rootCF = rightHandInst.CFrame
		* CFrame.new(0, -rightHandInst.Size.Y * 0.22, 0)
		* CFrame.Angles(math.rad(-14), 0, 0)

	local bladeLength = 3.4
	local bladeStartZ = -0.60 * s
	local bladeCenterZ = bladeStartZ - (bladeLength * 0.5) * s
	local bladeEndZ = bladeStartZ - bladeLength * s

	-- 1. Dark wrapped grip + metallic gold pommel
	makeSaberPart(
		"GryphonGrip",
		false,
		Enum.PartType.Block,
		Vector3.new(0.11, 0.145, 0.90) * s,
		rootCF * CFrame.new(0, 0, 0.02 * s),
		darkWrap,
		Enum.Material.SmoothPlastic,
		0
	)
	makeSaberPart(
		"GryphonPommel",
		false,
		Enum.PartType.Ball,
		Vector3.new(0.18, 0.18, 0.18) * s,
		rootCF * CFrame.new(0, 0, 0.50 * s),
		goldMetal,
		Enum.Material.Metal,
		0
	)

	-- 2. Circular Gold Tsuba Guard + Blade Collar
	makeSaberPart(
		"GryphonTsuba",
		false,
		Enum.PartType.Cylinder,
		Vector3.new(0.075, 0.44, 0.44) * s,
		rootCF * CFrame.new(0, 0, -0.44 * s) * CFrame.Angles(0, math.pi * 0.5, 0),
		goldMetal,
		Enum.Material.Metal,
		0
	)
	makeSaberPart(
		"GryphonHabaki",
		false,
		Enum.PartType.Block,
		Vector3.new(0.11, 0.22, 0.15) * s,
		rootCF * CFrame.new(0, 0, -0.53 * s),
		goldMetal,
		Enum.Material.Metal,
		0
	)

	-- 3. Curved Metallic Gold Saber D-Guard (knuckle-bow arcing from tsuba over grip to pommel)
	makeSaberPart(
		"GryphonDGuard",
		false,
		Enum.PartType.Block,
		Vector3.new(0.065, 0.065, 0.86) * s,
		rootCF * CFrame.new(0, -0.30 * s, 0.03 * s),
		goldMetal,
		Enum.Material.Metal,
		0
	)
	makeSaberPart(
		"GryphonDGuard_Front",
		false,
		Enum.PartType.Block,
		Vector3.new(0.065, 0.22, 0.07) * s,
		rootCF * CFrame.new(0, -0.21 * s, -0.41 * s) * CFrame.Angles(math.rad(-20), 0, 0),
		goldMetal,
		Enum.Material.Metal,
		0
	)
	makeSaberPart(
		"GryphonDGuard_Rear",
		false,
		Enum.PartType.Block,
		Vector3.new(0.065, 0.24, 0.07) * s,
		rootCF * CFrame.new(0, -0.17 * s, 0.45 * s) * CFrame.Angles(math.rad(26), 0, 0),
		goldMetal,
		Enum.Material.Metal,
		0
	)

	-- 4. Long Sleek Saber Blade + Tapered Tip + Razor-Thin Crimson Haki Edge Strip
	makeSaberPart(
		"GryphonBlade",
		false,
		Enum.PartType.Block,
		Vector3.new(0.09, 0.20, bladeLength) * s,
		rootCF * CFrame.new(0, 0, bladeCenterZ),
		steelBlade,
		Enum.Material.Metal,
		0
	)
	makeSaberPart(
		"GryphonBlade_Tip",
		true,
		nil,
		Vector3.new(0.09, 0.20, 0.42) * s,
		rootCF * CFrame.new(0, 0, bladeEndZ - 0.21 * s),
		steelBlade,
		Enum.Material.Metal,
		0
	)
	makeSaberPart(
		"GryphonBlade_Edge",
		false,
		Enum.PartType.Block,
		Vector3.new(0.032, 0.048, bladeLength * 0.99) * s,
		rootCF * CFrame.new(0, -0.105 * s, bladeCenterZ),
		hakiEdge,
		Enum.Material.Neon,
		0.06
	)
end

local function startsWithAny(name: string, prefixes: { string }): boolean
	for _, prefix in ipairs(prefixes) do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function resolveUnitPalette(unitDef: Types.UnitDefinition): R15UnitPalette
	local presetPalette = UNIT_PALETTES[unitDef.Id]
	if presetPalette then
		return presetPalette
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local unitModels = if assets then assets:FindFirstChild("UnitModels") else nil
	local blockySource = if unitModels then unitModels:FindFirstChild(unitDef.Id) else nil
	if blockySource and blockySource:IsA("Model") then
		local headPart = blockySource:FindFirstChild("Head")
		local torsoPart = blockySource:FindFirstChild("Torso")
		local armPart = blockySource:FindFirstChild("RightArm")
		local legPart = blockySource:FindFirstChild("RightLeg")
		return makePalette({
			Skin = if headPart and headPart:IsA("BasePart") then headPart.Color else SKIN_ANIME,
			Torso = if torsoPart and torsoPart:IsA("BasePart") then torsoPart.Color else unitDef.PrimaryColor,
			UpperArm = if armPart and armPart:IsA("BasePart") then armPart.Color else unitDef.AccentColor,
			Leg = if legPart and legPart:IsA("BasePart") then legPart.Color else Color3.fromRGB(36, 40, 52),
			Belt = unitDef.AccentColor,
		})
	end

	return makePalette({
		Torso = unitDef.PrimaryColor,
		UpperArm = unitDef.AccentColor,
		Leg = Color3.fromRGB(36, 40, 52),
		Belt = unitDef.AccentColor,
	})
end

local function weldDecorativePart(parentFolder: Instance, targetLimb: BasePart, name: string, size: Vector3, localCF: CFrame, color: Color3, material: Enum.Material?)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CFrame = targetLimb.CFrame * localCF
	part.Parent = parentFolder

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = targetLimb
	weld.Part1 = part
	weld.Parent = part
end

local function resolvePaletteByKey(modelKey: string): R15UnitPalette?
	if UNIT_PALETTES[modelKey] then
		return UNIT_PALETTES[modelKey]
	end
	local unitDef = GameConfig.Units[modelKey]
	if unitDef then
		return resolveUnitPalette(unitDef)
	end
	return nil
end

local function applySculptedR15Appearance(model: Model, palette: R15UnitPalette, options: SculptAppearanceOptions?)
	local applyUpper = if options and options.ApplyUpper ~= nil then options.ApplyUpper else true
	local applyLower = if options and options.ApplyLower ~= nil then options.ApplyLower else true
	local preserveHeadColor = if options and options.PreserveHeadColor ~= nil then options.PreserveHeadColor else false

	local oldAccents = model:FindFirstChild("SculptedR15Accents")
	if oldAccents then
		oldAccents:Destroy()
	end

	local limbColors: { [string]: Color3 } = {}
	if not preserveHeadColor then
		limbColors.Head = palette.Skin
	end
	if applyUpper then
		limbColors.UpperTorso = palette.Torso
		limbColors.LeftUpperArm = palette.UpperArm
		limbColors.RightUpperArm = palette.UpperArm
		limbColors.LeftLowerArm = palette.LowerArm
		limbColors.RightLowerArm = palette.LowerArm
		limbColors.LeftHand = palette.Hand
		limbColors.RightHand = palette.Hand
	end
	if applyLower then
		limbColors.LowerTorso = palette.LowerTorso
		limbColors.LeftUpperLeg = palette.UpperLeg
		limbColors.RightUpperLeg = palette.UpperLeg
		limbColors.LeftLowerLeg = palette.LowerLeg
		limbColors.RightLowerLeg = palette.LowerLeg
		limbColors.LeftFoot = palette.Foot
		limbColors.RightFoot = palette.Foot
	end

	if applyUpper or applyLower then
		local existingBodyColors = model:FindFirstChildOfClass("BodyColors")
		if existingBodyColors then
			if preserveHeadColor then
				local headPart = model:FindFirstChild("Head")
				if headPart and headPart:IsA("BasePart") then
					headPart.Color = existingBodyColors.HeadColor3
				end
			end
			existingBodyColors:Destroy()
		end
	end

	for limbName, color in pairs(limbColors) do
		local limb = model:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			limb.Color = color
			limb.Material = Enum.Material.SmoothPlastic
			limb.TopSurface = Enum.SurfaceType.Smooth
			limb.BottomSurface = Enum.SurfaceType.Smooth
		end
	end

	local accentsFolder = Instance.new("Folder")
	accentsFolder.Name = "SculptedR15Accents"
	accentsFolder.Parent = model

	if applyUpper then
		local upperTorso = model:FindFirstChild("UpperTorso")
		if upperTorso and upperTorso:IsA("BasePart") and palette.Collar then
			local sz = upperTorso.Size
			weldDecorativePart(
				accentsFolder,
				upperTorso,
				"CollarTrim",
				Vector3.new(sz.X * 0.62, sz.Y * 0.16, sz.Z * 1.06),
				CFrame.new(0, sz.Y * 0.44, 0),
				palette.Collar
			)
		end

		if palette.Wristband then
			for _, armName in ipairs({ "LeftLowerArm", "RightLowerArm" }) do
				local arm = model:FindFirstChild(armName)
				if arm and arm:IsA("BasePart") then
					local sz = arm.Size
					weldDecorativePart(
						accentsFolder,
						arm,
						armName .. "_Wristband",
						Vector3.new(sz.X * 1.07, math.max(0.14, sz.Y * 0.24), sz.Z * 1.07),
						CFrame.new(0, -sz.Y * 0.32, 0),
						palette.Wristband
					)
				end
			end
		end
	end

	if applyLower then
		if palette.BootCuff then
			for _, legName in ipairs({ "LeftLowerLeg", "RightLowerLeg" }) do
				local leg = model:FindFirstChild(legName)
				if leg and leg:IsA("BasePart") then
					local sz = leg.Size
					weldDecorativePart(
						accentsFolder,
						leg,
						legName .. "_BootCuff",
						Vector3.new(sz.X * 1.07, math.max(0.14, sz.Y * 0.22), sz.Z * 1.07),
						CFrame.new(0, -sz.Y * 0.34, 0),
						palette.BootCuff
					)
				end
			end
		end

		local lowerTorso = model:FindFirstChild("LowerTorso")
		if lowerTorso and lowerTorso:IsA("BasePart") and palette.Belt and not model:FindFirstChild("WaistSash", true) then
			local sz = lowerTorso.Size
			weldDecorativePart(
				accentsFolder,
				lowerTorso,
				"SculptedBelt",
				Vector3.new(sz.X * 1.05, math.max(0.18, sz.Y * 0.42), sz.Z * 1.07),
				CFrame.new(0, sz.Y * 0.18, 0),
				palette.Belt
			)
		end
	end

	if #accentsFolder:GetChildren() == 0 then
		accentsFolder:Destroy()
	end
end

local function buildArticulatedR15Fallback(unitDef: Types.UnitDefinition, palette: R15UnitPalette): Model
	local model = Instance.new("Model")
	model.Name = unitDef.Id

	local hScale = palette.HeightScale or 1.0
	local wScale = palette.WidthScale or 1.0
	local dScale = palette.DepthScale or 1.0

	local function makeSegment(name: string, size: Vector3, pos: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(size.X * wScale, size.Y * hScale, size.Z * dScale)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = CFrame.new(pos.X * wScale, pos.Y * hScale, pos.Z * dScale)
		p.Parent = model
		return p
	end

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.86 * wScale, 1.90 * hScale, 0.96 * dScale)
	root.Transparency = 1
	root.Anchored = false
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Massless = true
	root.CFrame = CFrame.new(0, 3.00 * hScale, 0)
	root.Parent = model

	-- BodyTypeScale = 0.30, HeadScale = 0.98 sculpted R15 proportions
	local lowerTorso = makeSegment("LowerTorso", Vector3.new(1.74, 0.56, 0.92), Vector3.new(0, 2.28, 0), palette.LowerTorso)
	local upperTorso = makeSegment("UpperTorso", Vector3.new(1.88, 1.34, 0.98), Vector3.new(0, 3.23, 0), palette.Torso)
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.18, 1.18, 1.18)
	head.Color = palette.Skin
	head.Material = Enum.Material.SmoothPlastic
	head.TopSurface = Enum.SurfaceType.Smooth
	head.BottomSurface = Enum.SurfaceType.Smooth
	head.Anchored = false
	head.CanCollide = false
	head.CanTouch = false
	head.CanQuery = false
	head.Massless = true
	head.CFrame = CFrame.new(0, 4.49 * hScale, 0)
	head.Parent = model

	local leftUpperArm = makeSegment("LeftUpperArm", Vector3.new(0.78, 0.90, 0.78), Vector3.new(-1.35, 3.40, 0), palette.UpperArm)
	local leftLowerArm = makeSegment("LeftLowerArm", Vector3.new(0.72, 0.78, 0.72), Vector3.new(-1.35, 2.56, 0), palette.LowerArm)
	local leftHand = makeSegment("LeftHand", Vector3.new(0.70, 0.32, 0.70), Vector3.new(-1.35, 2.01, 0), palette.Hand)

	local rightUpperArm = makeSegment("RightUpperArm", Vector3.new(0.78, 0.90, 0.78), Vector3.new(1.35, 3.40, 0), palette.UpperArm)
	local rightLowerArm = makeSegment("RightLowerArm", Vector3.new(0.72, 0.78, 0.72), Vector3.new(1.35, 2.56, 0), palette.LowerArm)
	local rightHand = makeSegment("RightHand", Vector3.new(0.70, 0.32, 0.70), Vector3.new(1.35, 2.01, 0), palette.Hand)

	local leftUpperLeg = makeSegment("LeftUpperLeg", Vector3.new(0.84, 0.85, 0.84), Vector3.new(-0.46, 1.575, 0), palette.UpperLeg)
	local leftLowerLeg = makeSegment("LeftLowerLeg", Vector3.new(0.78, 0.85, 0.78), Vector3.new(-0.46, 0.725, 0), palette.LowerLeg)
	local leftFoot = makeSegment("LeftFoot", Vector3.new(0.80, 0.30, 0.92), Vector3.new(-0.46, 0.15, 0), palette.Foot)

	local rightUpperLeg = makeSegment("RightUpperLeg", Vector3.new(0.84, 0.85, 0.84), Vector3.new(0.46, 1.575, 0), palette.UpperLeg)
	local rightLowerLeg = makeSegment("RightLowerLeg", Vector3.new(0.78, 0.85, 0.78), Vector3.new(0.46, 0.725, 0), palette.LowerLeg)
	local rightFoot = makeSegment("RightFoot", Vector3.new(0.80, 0.30, 0.92), Vector3.new(0.46, 0.15, 0), palette.Foot)

	local function connectMotor(motorName: string, part0: BasePart, part1: BasePart, worldPivot: Vector3)
		local scaledPivot = Vector3.new(worldPivot.X * wScale, worldPivot.Y * hScale, worldPivot.Z * dScale)
		local pivotCF = CFrame.new(scaledPivot)
		local motor = Instance.new("Motor6D")
		motor.Name = motorName
		motor.Part0 = part0
		motor.Part1 = part1
		motor.C0 = part0.CFrame:ToObjectSpace(pivotCF)
		motor.C1 = part1.CFrame:ToObjectSpace(pivotCF)
		motor.Parent = part1
	end

	connectMotor("Root", root, lowerTorso, Vector3.new(0, 2.28, 0))
	connectMotor("Waist", lowerTorso, upperTorso, Vector3.new(0, 2.56, 0))
	connectMotor("Neck", upperTorso, head, Vector3.new(0, 3.90, 0))

	connectMotor("LeftShoulder", upperTorso, leftUpperArm, Vector3.new(-1.35, 3.65, 0))
	connectMotor("LeftElbow", leftUpperArm, leftLowerArm, Vector3.new(-1.35, 2.95, 0))
	connectMotor("LeftWrist", leftLowerArm, leftHand, Vector3.new(-1.35, 2.17, 0))

	connectMotor("RightShoulder", upperTorso, rightUpperArm, Vector3.new(1.35, 3.65, 0))
	connectMotor("RightElbow", rightUpperArm, rightLowerArm, Vector3.new(1.35, 2.95, 0))
	connectMotor("RightWrist", rightLowerArm, rightHand, Vector3.new(1.35, 2.17, 0))

	connectMotor("LeftHip", lowerTorso, leftUpperLeg, Vector3.new(-0.46, 2.00, 0))
	connectMotor("LeftKnee", leftUpperLeg, leftLowerLeg, Vector3.new(-0.46, 1.15, 0))
	connectMotor("LeftAnkle", leftLowerLeg, leftFoot, Vector3.new(-0.46, 0.30, 0))

	connectMotor("RightHip", lowerTorso, rightUpperLeg, Vector3.new(0.46, 2.00, 0))
	connectMotor("RightKnee", rightUpperLeg, rightLowerLeg, Vector3.new(0.46, 1.15, 0))
	connectMotor("RightAnkle", rightLowerLeg, rightFoot, Vector3.new(0.46, 0.30, 0))

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.AutoRotate = false
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = hum

	model.PrimaryPart = root
	return model
end

local function hasCatalogHairAccessory(model: Model): boolean
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("Accessory") then
			if child.AccessoryType == Enum.AccessoryType.Hair then
				return true
			end
			local lower = string.lower(child.Name)
			if string.find(lower, "hair") or string.find(lower, "wig") then
				return true
			end
		end
	end
	return false
end

local function clearDefaultFaceDecal(headPart: BasePart)
	for _, child in ipairs(headPart:GetChildren()) do
		if child:IsA("Decal") and string.lower(child.Name) == "face" then
			child:Destroy()
		end
	end
end

local function graftProceduralDetailsOntoR15(r15Model: Model, unitId: string, options: GraftOptions?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local unitModels = if assets then assets:FindFirstChild("UnitModels") else nil
	local blockySource = if unitModels then unitModels:FindFirstChild(unitId) else nil
	if not blockySource or not blockySource:IsA("Model") then
		return
	end

	local oldHead = blockySource:FindFirstChild("Head")
	local oldTorso = blockySource:FindFirstChild("Torso")
	local oldRightArm = blockySource:FindFirstChild("RightArm")
	local oldRightLeg = blockySource:FindFirstChild("RightLeg")

	local r15Head = r15Model:FindFirstChild("Head")
	local r15UpperTorso = r15Model:FindFirstChild("UpperTorso")
	local r15LowerTorso = r15Model:FindFirstChild("LowerTorso") or r15UpperTorso
	local r15RightHand = r15Model:FindFirstChild("RightHand") or r15Model:FindFirstChild("RightLowerArm")
	local r15RightFoot = r15Model:FindFirstChild("RightFoot") or r15Model:FindFirstChild("RightLowerLeg")

	if not (r15Head and r15Head:IsA("BasePart") and r15UpperTorso and r15UpperTorso:IsA("BasePart")) then
		return
	end

	local skipCatalogFaceAndHair = if options then options.SkipFaceAndHairIfCatalog else false
	local catalogHasHair = skipCatalogFaceAndHair and hasCatalogHairAccessory(r15Model)

	local existingDetails = r15Model:FindFirstChild("GraftedR15Details")
	if existingDetails then
		existingDetails:Destroy()
	end

	local detailsFolder = Instance.new("Folder")
	detailsFolder.Name = "GraftedR15Details"
	detailsFolder.Parent = r15Model

	local headScaleUniform = if oldHead and oldHead:IsA("BasePart") and oldHead.Size.Y > 0.01
		then (r15Head :: BasePart).Size.Y / oldHead.Size.Y
		else 0.85
	local torsoScaleUniform = if oldTorso and oldTorso:IsA("BasePart") and oldTorso.Size.X > 0.01
		then (r15UpperTorso :: BasePart).Size.X / oldTorso.Size.X
		else 0.94

	local function cloneAndWeldPart(
		srcPart: BasePart,
		refOriginCF: CFrame,
		targetLimb: BasePart,
		posScale: Vector3,
		sizeScale: number
	): Part
		local cloned = srcPart:Clone()
		for _, child in ipairs(cloned:GetChildren()) do
			if child:IsA("WeldConstraint") or child:IsA("Weld") or child:IsA("Motor6D") then
				child:Destroy()
			end
		end
		local relCF = refOriginCF:ToObjectSpace(srcPart.CFrame)
		local scaledPos = Vector3.new(
			relCF.Position.X * posScale.X,
			relCF.Position.Y * posScale.Y,
			relCF.Position.Z * posScale.Z
		)
		local rotOnly = relCF - relCF.Position
		cloned.Size = srcPart.Size * sizeScale
		cloned.CFrame = targetLimb.CFrame * CFrame.new(scaledPos) * rotOnly
		cloned.Anchored = false
		cloned.CanCollide = false
		cloned.CanTouch = false
		cloned.CanQuery = false
		cloned.Massless = true
		cloned.Parent = detailsFolder

		local w = Instance.new("WeldConstraint")
		w.Part0 = targetLimb
		w.Part1 = cloned
		w.Parent = cloned
		return cloned
	end

	local hasFaceDetails = blockySource:FindFirstChild("FaceDetails") ~= nil
	local hasBlindfold = blockySource:FindFirstChild("GojoBlindfold") ~= nil
	if not skipCatalogFaceAndHair and (hasFaceDetails or hasBlindfold) then
		clearDefaultFaceDecal(r15Head :: BasePart)
	end

	for _, desc in ipairs(blockySource:GetDescendants()) do
		if desc:IsA("BasePart") and not R6_CORE_PART_NAMES[desc.Name] then
			local parentFolder = desc.Parent
			if parentFolder and parentFolder.Name == "FaceDetails" then
				if not skipCatalogFaceAndHair and oldHead and oldHead:IsA("BasePart") then
					local headPosScale = Vector3.new(
						(r15Head :: BasePart).Size.X / oldHead.Size.X,
						(r15Head :: BasePart).Size.Y / oldHead.Size.Y,
						(r15Head :: BasePart).Size.Z / oldHead.Size.Z
					)
					cloneAndWeldPart(desc, oldHead.CFrame, r15Head :: BasePart, headPosScale, headScaleUniform)
				end
			elseif parentFolder and parentFolder.Name == "OutfitDetails" then
				if desc.Name == "WaistSash" and r15LowerTorso and r15LowerTorso:IsA("BasePart") then
					-- Fit waist sash snugly around R15 LowerTorso so it articulates cleanly with the Waist joint
					local sash = desc:Clone()
					for _, child in ipairs(sash:GetChildren()) do
						if child:IsA("WeldConstraint") or child:IsA("Weld") or child:IsA("Motor6D") then
							child:Destroy()
						end
					end
					local ltSize = r15LowerTorso.Size
					sash.Size = Vector3.new(ltSize.X * 1.06, math.clamp(ltSize.Y * 0.56, 0.18, 0.34), ltSize.Z * 1.08)
					sash.CFrame = r15LowerTorso.CFrame * CFrame.new(0, ltSize.Y * 0.14, 0)
					sash.Anchored = false
					sash.CanCollide = false
					sash.CanTouch = false
					sash.CanQuery = false
					sash.Massless = true
					sash.Parent = detailsFolder

					local w = Instance.new("WeldConstraint")
					w.Part0 = r15LowerTorso
					w.Part1 = sash
					w.Parent = sash
				elseif oldTorso and oldTorso:IsA("BasePart") then
					local torsoPosScale = Vector3.new(
						(r15UpperTorso :: BasePart).Size.X / oldTorso.Size.X,
						(r15UpperTorso :: BasePart).Size.Y / oldTorso.Size.Y,
						(r15UpperTorso :: BasePart).Size.Z / oldTorso.Size.Z
					)
					cloneAndWeldPart(desc, oldTorso.CFrame, r15UpperTorso :: BasePart, torsoPosScale, torsoScaleUniform)
				end
			elseif desc.Name == "IfritGlow" then
				if oldRightLeg and oldRightLeg:IsA("BasePart") and r15RightFoot and r15RightFoot:IsA("BasePart") then
					local footRefCF = oldRightLeg.CFrame * CFrame.new(0, -oldRightLeg.Size.Y * 0.35, 0)
					cloneAndWeldPart(desc, footRefCF, r15RightFoot, Vector3.one * torsoScaleUniform, torsoScaleUniform)
				end
			elseif startsWithAny(desc.Name, WEAPON_DETAIL_PREFIXES) then
				if oldRightArm and oldRightArm:IsA("BasePart") and r15RightHand and r15RightHand:IsA("BasePart") then
					local handRefCF = oldRightArm.CFrame * CFrame.new(0, -oldRightArm.Size.Y * 0.42, 0)
					cloneAndWeldPart(desc, handRefCF, r15RightHand, Vector3.one * torsoScaleUniform, torsoScaleUniform)
				end
			elseif startsWithAny(desc.Name, HIP_DETAIL_PREFIXES) then
				if oldTorso and oldTorso:IsA("BasePart") and r15LowerTorso and r15LowerTorso:IsA("BasePart") then
					local hipRefCF = oldTorso.CFrame * CFrame.new(0, -oldTorso.Size.Y * 0.34, 0)
					cloneAndWeldPart(desc, hipRefCF, r15LowerTorso, Vector3.one * torsoScaleUniform, torsoScaleUniform)
				end
			elseif startsWithAny(desc.Name, TORSO_DETAIL_PREFIXES) then
				if oldTorso and oldTorso:IsA("BasePart") then
					local torsoPosScale = Vector3.new(
						(r15UpperTorso :: BasePart).Size.X / oldTorso.Size.X,
						(r15UpperTorso :: BasePart).Size.Y / oldTorso.Size.Y,
						(r15UpperTorso :: BasePart).Size.Z / oldTorso.Size.Z
					)
					cloneAndWeldPart(desc, oldTorso.CFrame, r15UpperTorso :: BasePart, torsoPosScale, torsoScaleUniform)
				end
			else
				-- Hair, hats, horns, blindfolds, glasses, ears -> weld to R15 Head
				local isBlockyHair = startsWithAny(desc.Name, BLOCKY_HAIR_PREFIXES)
				if not (catalogHasHair and isBlockyHair) and oldHead and oldHead:IsA("BasePart") then
					cloneAndWeldPart(desc, oldHead.CFrame, r15Head :: BasePart, Vector3.one * headScaleUniform, headScaleUniform)
				end
			end
		end
	end

	if #detailsFolder:GetChildren() == 0 then
		detailsFolder:Destroy()
	end
end

local function attachEvolvedAuraAccent(model: Model, unitDef: Types.UnitDefinition)
	local existingAura = model:FindFirstChild("EvolvedAuraAttachment", true)
	if existingAura then
		existingAura:Destroy()
	end

	local upperTorso = model:FindFirstChild("UpperTorso") or model.PrimaryPart
	if not upperTorso or not upperTorso:IsA("BasePart") then
		return
	end

	local attach = Instance.new("Attachment")
	attach.Name = "EvolvedAuraAttachment"
	attach.Parent = upperTorso

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "EvolvedEnergyParticles"
	emitter.Color = ColorSequence.new(unitDef.PrimaryColor, unitDef.AccentColor)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.65, 1.15)
	emitter.Rate = 8
	emitter.Speed = NumberRange.new(1.2, 2.8)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.LightEmission = 0.85
	emitter.Parent = attach
end

local function buildProceduralR15Unit(unitDef: Types.UnitDefinition, targetFolder: Folder): Model?
	if catalogUpgradedKeys[unitDef.Id] then
		return nil
	end
	local preExisting = targetFolder:FindFirstChild(unitDef.Id)
	if preExisting then
		return nil
	end

	local palette = resolveUnitPalette(unitDef)

	local desc = Instance.new("HumanoidDescription")
	desc.Head = 0
	desc.Torso = 0
	desc.LeftArm = 0
	desc.RightArm = 0
	desc.LeftLeg = 0
	desc.RightLeg = 0
	desc.BodyTypeScale = 0.30
	desc.HeadScale = 0.98
	desc.ProportionScale = 0.25
	if palette.HeightScale then
		desc.HeightScale = palette.HeightScale
	end
	if palette.WidthScale then
		desc.WidthScale = palette.WidthScale
	end
	if palette.DepthScale then
		desc.DepthScale = palette.DepthScale
	end

	desc.HeadColor = palette.Skin
	desc.TorsoColor = palette.Torso
	desc.LeftArmColor = palette.UpperArm
	desc.RightArmColor = palette.UpperArm
	desc.LeftLegColor = palette.UpperLeg
	desc.RightLegColor = palette.UpperLeg

	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()

	local model: Model
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		model = result :: Model
	else
		-- Offline/headless safety fallback: build genuine 15-part articulated R15 rig directly
		model = buildArticulatedR15Fallback(unitDef, palette)
	end

	if catalogUpgradedKeys[unitDef.Id] or targetFolder:FindFirstChild(unitDef.Id) then
		model:Destroy()
		return nil
	end

	graftProceduralDetailsOntoR15(model, unitDef.Id, { SkipFaceAndHairIfCatalog = false })
	applySculptedR15Appearance(model, palette)
	if unitDef.IsEvolvedForm or unitDef.Rarity == "Craft" then
		attachEvolvedAuraAccent(model, unitDef)
	end
	configureR15Model(model, unitDef.Id, unitDef.Name, false)
	attachZoroSantoryuKatanas(model, unitDef.Id)
	attachShanksGryphonSaber(model, unitDef.Id)
	model:SetAttribute("CatalogSignature", "")
	model.Parent = targetFolder
	return model
end

local function buildEvolvedCatalogClone(baseCatalogModel: Model, evoUnitDef: Types.UnitDefinition, targetFolder: Folder): Model
	local existing = targetFolder:FindFirstChild(evoUnitDef.Id)
	if existing and existing:IsA("Model") and existing:GetAttribute("IsArtistModel") == true then
		return existing
	end

	local evoClone = baseCatalogModel:Clone()
	local oldSculpted = evoClone:FindFirstChild("SculptedR15Accents")
	if oldSculpted then
		oldSculpted:Destroy()
	end
	local oldDetails = evoClone:FindFirstChild("GraftedR15Details")
	if oldDetails then
		oldDetails:Destroy()
	end
	local oldSantoryu = evoClone:FindFirstChild("SantoryuWeapons")
	if oldSantoryu then
		oldSantoryu:Destroy()
	end
	local oldGryphon = evoClone:FindFirstChild("GryphonWeapon")
	if oldGryphon then
		oldGryphon:Destroy()
	end

	local palette = resolveUnitPalette(evoUnitDef)
	local evoHairColor = palette.Hair or evoUnitDef.AccentColor

	-- Shift base Catalog hair accessories toward evolved hair form (e.g. TUI Silver, Beast White, Rage Gold, Ultra Ego Purple, LSSJ Green, Gear 5 White)
	for _, child in ipairs(evoClone:GetChildren()) do
		if child:IsA("Accessory") then
			local lowerName = string.lower(child.Name)
			local isHair = child.AccessoryType == Enum.AccessoryType.Hair
				or string.find(lowerName, "hair") ~= nil
				or string.find(lowerName, "wig") ~= nil
			if isHair then
				local handle = child:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					handle.Color = evoHairColor
					local mesh = handle:FindFirstChildOfClass("SpecialMesh")
					if mesh then
						if palette.HairNeon then
							mesh.VertexColor = Vector3.new(
								0.6 + evoHairColor.R * 1.4,
								0.6 + evoHairColor.G * 1.4,
								0.6 + evoHairColor.B * 1.4
							)
						else
							mesh.VertexColor = Vector3.new(evoHairColor.R, evoHairColor.G, evoHairColor.B)
						end
					end
				end
			end
		end
	end

	-- Graft evolved weapons, back gear (HagoromoScarf, Cape), belt sashes, and headgear without overwriting Catalog face/hair
	graftProceduralDetailsOntoR15(evoClone, evoUnitDef.Id, { SkipFaceAndHairIfCatalog = true })

	-- Ensure evolved Catalog clones never stay naked skin-colored when base Shirt/Pants are absent
	local hasShirt = baseCatalogModel:GetAttribute("HasClassicShirt") == true
	local hasPants = baseCatalogModel:GetAttribute("HasClassicPants") == true
	if (not hasShirt) or (not hasPants) then
		applySculptedR15Appearance(evoClone, palette, {
			ApplyUpper = not hasShirt,
			ApplyLower = not hasPants,
			PreserveHeadColor = true,
		})
	end

	attachEvolvedAuraAccent(evoClone, evoUnitDef)
	configureR15Model(evoClone, evoUnitDef.Id, evoUnitDef.Name, true)
	attachZoroSantoryuKatanas(evoClone, evoUnitDef.Id)
	attachShanksGryphonSaber(evoClone, evoUnitDef.Id)
	evoClone:SetAttribute("HasClassicShirt", hasShirt)
	evoClone:SetAttribute("HasClassicPants", hasPants)
	evoClone:SetAttribute("BaseCharacterKey", evoUnitDef.CharacterKey)
	evoClone:SetAttribute("IsEvolvedForm", true)

	if existing then
		existing:Destroy()
	end
	evoClone.Parent = targetFolder
	catalogUpgradedKeys[evoUnitDef.Id] = true
	return evoClone
end

local function resolveModelKey(preset: CatalogUnitPreset): string
	if preset.UnitId and GameConfig.Units[preset.UnitId] then
		return preset.UnitId
	end
	for unitId, def in pairs(GameConfig.Units) do
		if def.Name == preset.Name then
			return unitId
		end
	end
	return preset.Name
end

local function computeCatalogSignature(assetIds: { number }?): string
	if not assetIds or #assetIds == 0 then
		return ""
	end
	local copy: { number } = table.clone(assetIds)
	table.sort(copy)
	local parts: { string } = table.create(#copy)
	for i, id in ipairs(copy) do
		parts[i] = tostring(id)
	end
	return "v8:" .. table.concat(parts, ",")
end

local function isMatchingCatalogModel(inst: Instance?, expectedSig: string): boolean
	if not inst or not inst:IsA("Model") then
		return false
	end
	if inst:FindFirstChild("UpperTorso") == nil then
		return false
	end
	if inst:GetAttribute("CustomModel") == true then
		return true
	end
	return inst:GetAttribute("CatalogSignature") == expectedSig
end

local function buildCatalogPresetIntoFolder(
	preset: CatalogUnitPreset,
	targetFolder: Folder,
	presetKeySet: { [string]: boolean },
	stagingFolder: Folder?,
	stageSlot: number?
): (Model?, number)
	local modelKey = resolveModelKey(preset)
	local displayName = preset.Name
	local expectedSig = computeCatalogSignature(preset.AssetIds)
	local existing = targetFolder:FindFirstChild(modelKey)
		or (if displayName ~= modelKey then targetFolder:FindFirstChild(displayName) else nil)
	local baseModel: Model? = nil

	if isMatchingCatalogModel(existing, expectedSig) then
		local existingModel = existing :: Model
		configureR15Model(existingModel, modelKey, displayName, true)
		attachZoroSantoryuKatanas(existingModel, modelKey)
		attachShanksGryphonSaber(existingModel, modelKey)
		baseModel = existingModel
		catalogUpgradedKeys[modelKey] = true
		if displayName ~= modelKey then
			catalogUpgradedKeys[displayName] = true
		end
	else
		-- Bước A: Tạo khung thân R15 chuẩn
		local desc, slotAssets = buildDescriptionForCatalogPreset(preset, modelKey)
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		desc:Destroy()

		local model: Model
		if ok and typeof(result) == "Instance" and result:IsA("Model") then
			model = result :: Model
		else
			local palette = resolvePaletteByKey(modelKey) or resolvePaletteByKey(displayName)
			if not palette then
				local r = preset.SkinRGB[1] or 255
				local g = preset.SkinRGB[2] or 204
				local b = preset.SkinRGB[3] or 153
				local skin = Color3.fromRGB(r, g, b)
				palette = makePalette({ Skin = skin, Torso = skin, Leg = skin })
			end
			local def = GameConfig.Units[modelKey] or GameConfig.Units[displayName] or {
				Id = modelKey,
				Name = displayName,
				PrimaryColor = Color3.fromRGB(200, 200, 200),
				AccentColor = Color3.fromRGB(100, 100, 100),
			} :: any
			model = buildArticulatedR15Fallback(def, palette)
		end

		-- Bước B: Đưa tạm vào Workspace staging tại CFrame.identity (tắt CanCollide)
		-- để Roblox Engine skin WrapLayer / ApplyDescription (Panda) trực tiếp trước khi lưu vào ReplicatedStorage
		if stagingFolder then
			local stgRoot = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
			if stgRoot and stgRoot:IsA("BasePart") then
				model.PrimaryPart = stgRoot
				stgRoot.Anchored = true
			end
			for _, descPart in ipairs(model:GetDescendants()) do
				if descPart:IsA("BasePart") then
					descPart.CanCollide = false
				end
			end
			model:PivotTo(CFrame.identity)
			model.Parent = stagingFolder
		end

		local hasFullBodyBundle = loadAndAttachAccessoriesAsync(model, slotAssets)
		if stagingFolder then
			task.wait(0.15)
			local stgRoot = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
			if stgRoot and stgRoot:IsA("BasePart") then
				local drifted = false
				for _, childPart in ipairs(model:GetChildren()) do
					if childPart:IsA("BasePart") and (childPart.Position - stgRoot.Position).Magnitude > 10 then
						drifted = true
						break
					end
				end
				if drifted then
					local stgHum = model:FindFirstChildOfClass("Humanoid")
					if stgHum then
						pcall(function()
							stgHum:BuildRigFromAttachments()
						end)
					end
					task.wait(0.10)
				end
			end
		end
		model:PivotTo(CFrame.identity)

		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("Accessory") then
				weldAccessoryToCharacter(model, child)
			end
		end

		local hasShirt = model:FindFirstChildOfClass("Shirt") ~= nil
		local hasPants = model:FindFirstChildOfClass("Pants") ~= nil
		local hasWrap = model:FindFirstChildWhichIsA("WrapLayer", true) ~= nil
		local upperTorso = model:FindFirstChild("UpperTorso")
		local hasCustomBodyMesh = hasFullBodyBundle
			or (
				upperTorso ~= nil
				and upperTorso:IsA("MeshPart")
				and upperTorso.MeshId ~= ""
				and string.find(upperTorso.MeshId, "7430071038", 1, true) == nil
			)
		if (not hasShirt or not hasPants) and not hasWrap and not hasCustomBodyMesh then
			local palette = resolvePaletteByKey(modelKey) or resolvePaletteByKey(displayName)
			if palette then
				applySculptedR15Appearance(model, palette, {
					ApplyUpper = not hasShirt,
					ApplyLower = not hasPants,
					PreserveHeadColor = true,
				})
			end
		end

		-- Bước C: Tối ưu vật lý & Lưu trữ theo đúng UnitId (modelKey)
		if preset.HideHead then
			model:SetAttribute("HideBaseHead", true)
			local headPart = model:FindFirstChild("Head")
			if headPart and headPart:IsA("BasePart") then
				headPart.Transparency = 1
				for _, hd in ipairs(headPart:GetDescendants()) do
					if hd:IsA("Decal") or hd:IsA("Texture") then
						hd.Transparency = 1
					end
				end
			end
		end
		configureR15Model(model, modelKey, displayName, true)
		attachZoroSantoryuKatanas(model, modelKey)
		attachShanksGryphonSaber(model, modelKey)
		model:SetAttribute("CatalogSignature", expectedSig)
		local prevByKey = targetFolder:FindFirstChild(modelKey)
		if prevByKey and prevByKey ~= model then
			prevByKey:Destroy()
		end
		model.Parent = targetFolder
		baseModel = model

		catalogUpgradedKeys[modelKey] = true
		if displayName ~= modelKey then
			catalogUpgradedKeys[displayName] = true
		end
	end

	-- Only synthesize _Evo clones if the evolved variant has no preset entry
	local evoCount = 0
	if baseModel then
		for unitId, unitDef in pairs(GameConfig.Units) do
			if
				unitId == unitDef.Id
				and unitId ~= modelKey
				and unitDef.CharacterKey == modelKey
				and unitDef.IsEvolvedForm
				and not presetKeySet[unitId]
				and not isMatchingCatalogModel(targetFolder:FindFirstChild(unitId), expectedSig)
			then
				local evoClone = buildEvolvedCatalogClone(baseModel, unitDef, targetFolder)
				evoClone:SetAttribute("CatalogSignature", expectedSig)
				evoCount += 1
			end
		end
	end

	return baseModel, evoCount
end

function UnitModelFactory.GetCatalogData(): { CatalogUnitPreset }
	local linked = GameConfig.UnitCatalogAppearances
	if linked and linked.Presets then
		return linked.Presets
	end
	return CHARACTER_CATALOG_DATA
end

function UnitModelFactory.BuildAll()
	if buildStarted then
		return
	end
	buildStarted = true

	local unitsFolder = ensureUnitsAssetFolder()
	local presets = UnitModelFactory.GetCatalogData()
	local presetKeySet: { [string]: boolean } = {}
	local expectedSigByUnitId: { [string]: string } = {}
	for _, preset in ipairs(presets) do
		local mKey = resolveModelKey(preset)
		presetKeySet[mKey] = true
		expectedSigByUnitId[mKey] = computeCatalogSignature(preset.AssetIds)
	end

	-- Purge any stale/old prebuilt models in Studio ReplicatedStorage.Assets.Units whose CatalogSignature doesn't match
	local purgedCount = 0
	for _, child in ipairs(unitsFolder:GetChildren()) do
		if child:IsA("Model") then
			if child:GetAttribute("CustomModel") ~= true then
				local expectedSig = expectedSigByUnitId[child.Name] or ""
				if child:GetAttribute("CatalogSignature") ~= expectedSig then
					child:Destroy()
					purgedCount += 1
				end
			end
		end
	end
	if purgedCount > 0 then
		print(string.format("[UnitModelFactory] Purged %d stale/old Catalog models from ReplicatedStorage.Assets.Units.", purgedCount))
	end

	-- Phase 1: Build sculpted, articulated R15 models immediately for any unit without an existing model
	local allUnitDefs: { Types.UnitDefinition } = {}
	for _, unitDef in pairs(GameConfig.Units) do
		table.insert(allUnitDefs, unitDef)
	end
	table.sort(allUnitDefs, function(a: Types.UnitDefinition, b: Types.UnitDefinition)
		return a.Id < b.Id
	end)

	local procNextIndex = 1
	local procBuiltCount = 0
	local procFinishedWorkers = 0

	for _ = 1, PROCEDURAL_BUILD_WORKERS do
		task.spawn(function()
			while true do
				local idx = procNextIndex
				if idx > #allUnitDefs then
					break
				end
				procNextIndex += 1

				local unitDef = allUnitDefs[idx]
				local okProc, built = pcall(buildProceduralR15Unit, unitDef, unitsFolder)
				if not okProc then
					warn(string.format("[UnitModelFactory] Procedural build failed for %s: %s", unitDef.Id, tostring(built)))
				elseif built then
					procBuiltCount += 1
				end
			end
			procFinishedWorkers += 1
			if procFinishedWorkers == PROCEDURAL_BUILD_WORKERS then
				print(string.format("[UnitModelFactory] Procedural R15 pass ready: %d/%d units in ReplicatedStorage.Assets.Units.", procBuiltCount, #allUnitDefs))
			end
		end)
	end

	-- Phase 2: Stream/upgrade Catalog R15 models for presets that have non-empty AssetIds
	local existingStaging = Workspace:FindFirstChild("_UnitRigStaging")
	if existingStaging then
		existingStaging:Destroy()
	end
	local stagingFolder = Instance.new("Folder")
	stagingFolder.Name = "_UnitRigStaging"
	stagingFolder.Parent = Workspace

	local nextIndex = 1
	local builtCount = 0
	local evoBuiltCount = 0
	local finishedWorkers = 0

	for _ = 1, MAX_BUILD_WORKERS do
		task.spawn(function()
			while true do
				local idx = nextIndex
				if idx > #presets then
					break
				end
				nextIndex += 1

				local preset = presets[idx]
				if preset.AssetIds and #preset.AssetIds > 0 then
					local okCat, built, evoAdded = pcall(buildCatalogPresetIntoFolder, preset, unitsFolder, presetKeySet, stagingFolder, idx)
					if not okCat then
						warn(string.format("[UnitModelFactory] Catalog build failed for %s: %s", tostring(preset.UnitId or preset.Name), tostring(built)))
					elseif built then
						builtCount += 1
						evoBuiltCount += evoAdded
					end
				end
			end
			finishedWorkers += 1
			if finishedWorkers == MAX_BUILD_WORKERS then
				if stagingFolder and stagingFolder.Parent then
					stagingFolder:Destroy()
				end
				print(string.format("[UnitModelFactory] Built %d/%d Catalog R15 + %d Evolved Catalog clones into ReplicatedStorage.Assets.Units.", builtCount, #presets, evoBuiltCount))
			end
		end)
	end
end

return UnitModelFactory
