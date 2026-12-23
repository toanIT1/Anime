--!strict
-- Master Flipdeck 422-Asset VFX Library (260 Static Images + 162 Animated Flipbooks)
-- All legacy custom Ptc_*/Beam_*/Ground_* textures and legacy Mesh_* entries purged.
-- Dynamic 3D meshes are resolved live from ReplicatedStorage.Assets.VFXMeshes (VFX Studio plugin).

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local CastArt = require(script.Parent.CastArt)

local VFXAssets = {}

-- Open index types with safe "" fallback so legacy un-rebuilt skills skip removed keys without crashing
export type VFXTextureMap = { [string]: string }
export type VFXMeshMap = { [string]: string }

export type FlipbookDef = {
	Id: string,
	Category: string,
	Layout: Enum.ParticleFlipbookLayout,
	Mode: Enum.ParticleFlipbookMode,
	Framerate: number,
	LightEmission: number?,
	Brightness: number?,
	Orientation: Enum.ParticleOrientation?,
}

export type MeshTemplateMeta = {
	TextureId: string?,
	Material: Enum.Material?,
	Color: Color3?,
}

export type SkillVFXMeshInfo = {
	Template: MeshPart,
	Name: string,
	UnitId: string,
	EffectRole: string,
	GeometryFamily: string,
	MeshAssetId: string,
	PackAssetId: string,
	Axis: string,
	MeshSize: Vector3,
}

-- ============================================================================
-- 1. Flipdeck Static Textures (260 verified assets across 12 categories)
-- ============================================================================
local textures: { [string]: string } = {
	-- Category: Crosshairs (32)
	Crosshair_1 = "rbxassetid://9563588001",
	Crosshair_2 = "rbxassetid://9563728434",
	Crosshair_3 = "rbxassetid://9563785251",
	Crosshair_4 = "rbxassetid://9563800758",
	Crosshair_5 = "rbxassetid://9563789443",
	Crosshair_6 = "rbxassetid://9563816638",
	Crosshair_7 = "rbxassetid://9563796105",
	Crosshair_8 = "rbxassetid://9563594300",
	Crosshair_9 = "rbxassetid://9563595028",
	Crosshair_10 = "rbxassetid://9563796583",
	Crosshair_11 = "rbxassetid://9563592015",
	Crosshair_12 = "rbxassetid://9563589412",
	Crosshair_13 = "rbxassetid://9563793878",
	Crosshair_14 = "rbxassetid://9563793649",
	Crosshair_15 = "rbxassetid://9563783938",
	Crosshair_16 = "rbxassetid://9563810958",
	Crosshair_17 = "rbxassetid://9563810811",
	Crosshair_18 = "rbxassetid://9563788818",
	Crosshair_19 = "rbxassetid://9563783751",
	Crosshair_20 = "rbxassetid://9563784467",
	Crosshair_21 = "rbxassetid://9563784745",
	Crosshair_22 = "rbxassetid://9563795422",
	Crosshair_23 = "rbxassetid://9563783367",
	Crosshair_24 = "rbxassetid://9563782855",
	Crosshair_25 = "rbxassetid://9563782085",
	Crosshair_26 = "rbxassetid://9563781236",
	Crosshair_27 = "rbxassetid://9563780895",
	Crosshair_28 = "rbxassetid://9563792512",
	Crosshair_29 = "rbxassetid://9563790939",
	Crosshair_30 = "rbxassetid://9563783593",
	Crosshair_31 = "rbxassetid://9563790132",
	Crosshair_32 = "rbxassetid://9563725311",

	-- Category: Debris (7)
	Debris_1 = "rbxassetid://7250560778",
	Debris_2 = "rbxassetid://425665059",
	Debris_3 = "rbxassetid://394323831",
	Debris_4 = "rbxassetid://394144370",
	Debris_5 = "rbxassetid://1851669703",
	Debris_6 = "rbxassetid://426579110",
	Debris_7 = "rbxassetid://392758851",

	-- Category: Explosions (13)
	Blast_1 = "rbxassetid://7948615545",
	Blast_2 = "rbxassetid://122434532",
	Blast_3 = "rbxassetid://1084987899",
	Blast_4 = "rbxassetid://8187307788",
	Blast_5 = "rbxassetid://9533207066",
	Blast_6 = "rbxassetid://8210105100",
	Blast_7 = "rbxassetid://8210105223",
	Blast_8 = "rbxassetid://1021559161",
	Blast_9 = "rbxassetid://991687067",
	Blast_10 = "rbxassetid://531628477",
	Blast_11 = "rbxassetid://1463840694",
	Blast_12 = "rbxassetid://10365550281",
	Blast_13 = "rbxassetid://10365552059",

	-- Category: Impacts (15)
	Impact_1 = "rbxassetid://7216980374",
	Impact_2 = "rbxassetid://7216980646",
	Impact_3 = "rbxassetid://7216980203",
	Impact_4 = "rbxassetid://7216980507",
	Impact_5 = "rbxassetid://7216853231",
	Impact_6 = "rbxassetid://7216853466",
	Impact_7 = "rbxassetid://7216853342",
	Impact_8 = "rbxassetid://7216853129",
	Impact_9 = "rbxassetid://7216853032",
	Impact_10 = "rbxassetid://2083452767",
	Impact_11 = "rbxassetid://7216854681",
	Impact_12 = "rbxassetid://7216854783",
	Impact_13 = "rbxassetid://10365551141",
	Impact_14 = "rbxassetid://10365553156",
	Impact_15 = "rbxassetid://8708744804",

	-- Category: Lines (18)
	Line_1 = "rbxassetid://7216979420",
	Line_2 = "rbxassetid://7216979305",
	Line_3 = "rbxassetid://7216979807",
	Line_4 = "rbxassetid://7216979191",
	Line_5 = "rbxassetid://7216979701",
	Line_6 = "rbxassetid://7216979522",
	Line_7 = "rbxassetid://7216979617",
	Line_8 = "rbxassetid://7994629137",
	Line_9 = "rbxassetid://7216847852",
	Line_10 = "rbxassetid://7216848219",
	Line_11 = "rbxassetid://7216848401",
	Line_12 = "rbxassetid://7216848149",
	Line_13 = "rbxassetid://7216848307",
	Line_14 = "rbxassetid://7216847958",
	Line_15 = "rbxassetid://1315202524",
	Line_16 = "rbxassetid://1084969783",
	Line_17 = "rbxassetid://1269254614",
	Line_18 = "rbxassetid://6893847210",

	-- Category: Screens (19)
	Screen_1 = "rbxassetid://1467433436",
	Screen_2 = "rbxassetid://281763734",
	Screen_3 = "rbxassetid://384954302",
	Screen_4 = "rbxassetid://388415152",
	Screen_5 = "rbxassetid://398139001",
	Screen_6 = "rbxassetid://410786214",
	Screen_7 = "rbxassetid://255160946",
	Screen_8 = "rbxassetid://1467654679",
	Screen_9 = "rbxassetid://76990331",
	Screen_10 = "rbxassetid://225666521",
	Screen_11 = "rbxassetid://1470871817",
	Screen_12 = "rbxassetid://255187041",
	Screen_13 = "rbxassetid://414284775",
	Screen_14 = "rbxassetid://1078637959",
	Screen_15 = "rbxassetid://414284607",
	Screen_16 = "rbxassetid://255161091",
	Screen_17 = "rbxassetid://255188888",
	Screen_18 = "rbxassetid://6277012948",
	Screen_19 = "rbxassetid://7994628963",

	-- Category: Shapes (36)
	Square_1 = "rbxassetid://1512913149",
	Square_2 = "rbxassetid://1861106267",
	Square_3 = "rbxassetid://389222402",
	Square_4 = "rbxassetid://516660287",
	Square_5 = "rbxassetid://515986879",
	Circle_1 = "rbxassetid://7216854379",
	Circle_2 = "rbxassetid://7216854285",
	Circle_3 = "rbxassetid://7216854486",
	Circle_4 = "rbxassetid://7216856158",
	Circle_5 = "rbxassetid://7216856276",
	Circle_6 = "rbxassetid://7216853898",
	Circle_7 = "rbxassetid://7216853770",
	Circle_8 = "rbxassetid://7216856402",
	Circle_9 = "rbxassetid://7216856024",
	Circle_10 = "rbxassetid://7216849471",
	Circle_11 = "rbxassetid://7216855914",
	Circle_12 = "rbxassetid://7216849215",
	Circle_13 = "rbxassetid://7216854161",
	Circle_14 = "rbxassetid://7216854028",
	Circle_15 = "rbxassetid://1266170131",
	Circle_16 = "rbxassetid://1084952073",
	Circle_17 = "rbxassetid://1084982817",
	Circle_18 = "rbxassetid://1463903184",
	Circle_19 = "rbxassetid://867619398",
	Circle_20 = "rbxassetid://1084974286",
	Circle_21 = "rbxassetid://2048097307",
	Circle_22 = "rbxassetid://1244829143",
	Circle_23 = "rbxassetid://1380079888",
	Circle_24 = "rbxassetid://6654271542",
	Circle_25 = "rbxassetid://8187305477",
	Circle_26 = "rbxassetid://8187306950",
	Circle_27 = "rbxassetid://1164713030",
	Circle_28 = "rbxassetid://1075864321",
	Circle_29 = "rbxassetid://2512988643",
	Circle_30 = "rbxassetid://10365553921",
	Circle_31 = "rbxassetid://10365549270",

	-- Category: Smokes (32)
	Smoke_1 = "rbxassetid://7216850580",
	Smoke_2 = "rbxassetid://7216855238",
	Smoke_3 = "rbxassetid://7216855136",
	Smoke_4 = "rbxassetid://7216850429",
	Smoke_5 = "rbxassetid://7216850212",
	Smoke_6 = "rbxassetid://7216854921",
	Smoke_7 = "rbxassetid://7216855030",
	Smoke_8 = "rbxassetid://836060185",
	Smoke_9 = "rbxassetid://7216855595",
	Smoke_10 = "rbxassetid://7216855695",
	Smoke_11 = "rbxassetid://7216855813",
	Smoke_12 = "rbxassetid://7216851723",
	Smoke_13 = "rbxassetid://7216855489",
	Smoke_14 = "rbxassetid://7216855364",
	Smoke_15 = "rbxassetid://7216852679",
	Smoke_16 = "rbxassetid://7216852934",
	Smoke_17 = "rbxassetid://7216851474",
	Smoke_18 = "rbxassetid://7216850983",
	Smoke_19 = "rbxassetid://511303414",
	Smoke_20 = "rbxassetid://8511527728",
	Smoke_21 = "rbxassetid://6928325971",
	Smoke_22 = "rbxassetid://3318493505",
	Smoke_23 = "rbxassetid://7216852799",
	Smoke_24 = "rbxassetid://1525327413",
	Smoke_25 = "rbxassetid://413569800",
	Smoke_26 = "rbxassetid://8187308066",
	Smoke_27 = "rbxassetid://7216851225",
	Smoke_28 = "rbxassetid://7216851093",
	Smoke_29 = "rbxassetid://7216851326",
	Smoke_30 = "rbxassetid://7216851605",
	Smoke_31 = "rbxassetid://7216851879",
	Smoke_32 = "rbxassetid://7216852031",

	-- Category: Stars (14)
	Star_1 = "rbxassetid://7216848699",
	Star_2 = "rbxassetid://7216849594",
	Star_3 = "rbxassetid://7216853637",
	Star_4 = "rbxassetid://7216849075",
	Star_5 = "rbxassetid://7216848832",
	Star_6 = "rbxassetid://7216848960",
	Star_7 = "rbxassetid://7216849703",
	Star_8 = "rbxassetid://7216849325",
	Star_9 = "rbxassetid://7216854591",
	Star_10 = "rbxassetid://8180428772",
	Star_11 = "rbxassetid://8187306832",
	Star_12 = "rbxassetid://9563725604",
	Star_13 = "rbxassetid://9563725822",
	Star_14 = "rbxassetid://9563726020",

	-- Category: Symbols (35)
	Symbol_1 = "rbxassetid://7948615765",
	Symbol_2 = "rbxassetid://7948622386",
	Symbol_3 = "rbxassetid://7216848586",
	Symbol_4 = "rbxassetid://7216848493",
	Symbol_5 = "rbxassetid://7994629407",
	Symbol_6 = "rbxassetid://1084966670",
	Symbol_7 = "rbxassetid://1053551368",
	Symbol_8 = "rbxassetid://9563585363",
	Symbol_9 = "rbxassetid://9563798159",
	Symbol_10 = "rbxassetid://9563733154",
	Symbol_11 = "rbxassetid://9563944066",
	Symbol_12 = "rbxassetid://9563929150",
	Symbol_13 = "rbxassetid://9563791878",
	Symbol_14 = "rbxassetid://9563792119",
	Symbol_15 = "rbxassetid://9563792303",
	Symbol_16 = "rbxassetid://9563933258",
	Symbol_17 = "rbxassetid://9563932795",
	Symbol_18 = "rbxassetid://9563932531",
	Symbol_19 = "rbxassetid://9563931685",
	Symbol_20 = "rbxassetid://9563933005",
	Symbol_21 = "rbxassetid://9563732504",
	Symbol_22 = "rbxassetid://9563732807",
	Symbol_23 = "rbxassetid://9563784935",
	Symbol_24 = "rbxassetid://9563819936",
	Symbol_25 = "rbxassetid://9563818849",
	Symbol_26 = "rbxassetid://9563795060",
	Symbol_27 = "rbxassetid://9563943869",
	Symbol_28 = "rbxassetid://9563941846",
	Symbol_29 = "rbxassetid://9563941378",
	Symbol_30 = "rbxassetid://9563941122",
	Symbol_31 = "rbxassetid://9563940860",
	Symbol_32 = "rbxassetid://9563940572",
	Symbol_33 = "rbxassetid://9563928814",
	Symbol_34 = "rbxassetid://9563944227",
	Symbol_35 = "rbxassetid://9563945564",

	-- Category: Trails_Beams (26)
	Trail_1 = "rbxassetid://1177196540",
	Trail_2 = "rbxassetid://623219622",
	Trail_3 = "rbxassetid://1858602290",
	Trail_4 = "rbxassetid://1277447946",
	Trail_5 = "rbxassetid://1277456789",
	Trail_6 = "rbxassetid://1803393098",
	Trail_7 = "rbxassetid://2316283203",
	Trail_8 = "rbxassetid://1314109432",
	Trail_9 = "rbxassetid://1263079249",
	Trail_10 = "rbxassetid://1379899761",
	Trail_11 = "rbxassetid://1503030545",
	Trail_12 = "rbxassetid://1849531275",
	Trail_13 = "rbxassetid://2443461141",
	Trail_14 = "rbxassetid://5155825850",
	Trail_15 = "rbxassetid://7953178806",
	Trail_16 = "rbxassetid://5699911427",
	Trail_17 = "rbxassetid://6671348341",
	Trail_18 = "rbxassetid://4480871448",
	Trail_19 = "rbxassetid://7332661633",
	Trail_20 = "rbxassetid://6091329339",
	Trail_21 = "rbxassetid://6091341618",
	Trail_22 = "rbxassetid://6091474388",
	Trail_23 = "rbxassetid://6203493685",
	Trail_24 = "rbxassetid://8187305308",
	Trail_25 = "rbxassetid://8187307611",
	Trail_26 = "rbxassetid://3029306948",

	-- Category: Waves (13)
	Wave_1 = "rbxassetid://7216847765",
	Wave_2 = "rbxassetid://7216847514",
	Wave_3 = "rbxassetid://7216847656",
	Wave_4 = "rbxassetid://7216852206",
	Wave_5 = "rbxassetid://7216852121",
	Wave_6 = "rbxassetid://7216852306",
	Wave_7 = "rbxassetid://1084963972",
	Wave_8 = "rbxassetid://1266209745",
	Wave_9 = "rbxassetid://1266209618",
	Wave_10 = "rbxassetid://1266209505",
	Wave_11 = "rbxassetid://8187307109",
	Wave_12 = "rbxassetid://8047533775",
	Wave_13 = "rbxassetid://10365549704",

	-- Category: CustomAAA (4 Open Cloud verified bespoke anime VFX textures)
	AnimeMagicCircle = "rbxassetid://71200414523042",
	BaguaMandala = "rbxassetid://105126153196190",
	DioClockFace = "rbxassetid://113730826487298",
	SakuraPetal = "rbxassetid://71433019962232",
}

-- Safe metatable fallback: legacy removed Ptc_*/Beam_*/Ground_*/Detail_* keys resolve to "" without crashing
setmetatable(textures, {
	__index = function(_self: any, _key: string): string
		return ""
	end,
})

VFXAssets.Textures = textures :: VFXTextureMap

VFXAssets.TexturesByCategory = {
	Crosshairs = { "Crosshair_1", "Crosshair_2", "Crosshair_3", "Crosshair_4", "Crosshair_5", "Crosshair_6", "Crosshair_7", "Crosshair_8", "Crosshair_9", "Crosshair_10", "Crosshair_11", "Crosshair_12", "Crosshair_13", "Crosshair_14", "Crosshair_15", "Crosshair_16", "Crosshair_17", "Crosshair_18", "Crosshair_19", "Crosshair_20", "Crosshair_21", "Crosshair_22", "Crosshair_23", "Crosshair_24", "Crosshair_25", "Crosshair_26", "Crosshair_27", "Crosshair_28", "Crosshair_29", "Crosshair_30", "Crosshair_31", "Crosshair_32" },
	Debris = { "Debris_1", "Debris_2", "Debris_3", "Debris_4", "Debris_5", "Debris_6", "Debris_7" },
	Explosions = { "Blast_1", "Blast_2", "Blast_3", "Blast_4", "Blast_5", "Blast_6", "Blast_7", "Blast_8", "Blast_9", "Blast_10", "Blast_11", "Blast_12", "Blast_13" },
	Impacts = { "Impact_1", "Impact_2", "Impact_3", "Impact_4", "Impact_5", "Impact_6", "Impact_7", "Impact_8", "Impact_9", "Impact_10", "Impact_11", "Impact_12", "Impact_13", "Impact_14", "Impact_15" },
	Lines = { "Line_1", "Line_2", "Line_3", "Line_4", "Line_5", "Line_6", "Line_7", "Line_8", "Line_9", "Line_10", "Line_11", "Line_12", "Line_13", "Line_14", "Line_15", "Line_16", "Line_17", "Line_18" },
	Screens = { "Screen_1", "Screen_2", "Screen_3", "Screen_4", "Screen_5", "Screen_6", "Screen_7", "Screen_8", "Screen_9", "Screen_10", "Screen_11", "Screen_12", "Screen_13", "Screen_14", "Screen_15", "Screen_16", "Screen_17", "Screen_18", "Screen_19" },
	Shapes = { "Square_1", "Square_2", "Square_3", "Square_4", "Square_5", "Circle_1", "Circle_2", "Circle_3", "Circle_4", "Circle_5", "Circle_6", "Circle_7", "Circle_8", "Circle_9", "Circle_10", "Circle_11", "Circle_12", "Circle_13", "Circle_14", "Circle_15", "Circle_16", "Circle_17", "Circle_18", "Circle_19", "Circle_20", "Circle_21", "Circle_22", "Circle_23", "Circle_24", "Circle_25", "Circle_26", "Circle_27", "Circle_28", "Circle_29", "Circle_30", "Circle_31" },
	Smokes = { "Smoke_1", "Smoke_2", "Smoke_3", "Smoke_4", "Smoke_5", "Smoke_6", "Smoke_7", "Smoke_8", "Smoke_9", "Smoke_10", "Smoke_11", "Smoke_12", "Smoke_13", "Smoke_14", "Smoke_15", "Smoke_16", "Smoke_17", "Smoke_18", "Smoke_19", "Smoke_20", "Smoke_21", "Smoke_22", "Smoke_23", "Smoke_24", "Smoke_25", "Smoke_26", "Smoke_27", "Smoke_28", "Smoke_29", "Smoke_30", "Smoke_31", "Smoke_32" },
	Stars = { "Star_1", "Star_2", "Star_3", "Star_4", "Star_5", "Star_6", "Star_7", "Star_8", "Star_9", "Star_10", "Star_11", "Star_12", "Star_13", "Star_14" },
	Symbols = { "Symbol_1", "Symbol_2", "Symbol_3", "Symbol_4", "Symbol_5", "Symbol_6", "Symbol_7", "Symbol_8", "Symbol_9", "Symbol_10", "Symbol_11", "Symbol_12", "Symbol_13", "Symbol_14", "Symbol_15", "Symbol_16", "Symbol_17", "Symbol_18", "Symbol_19", "Symbol_20", "Symbol_21", "Symbol_22", "Symbol_23", "Symbol_24", "Symbol_25", "Symbol_26", "Symbol_27", "Symbol_28", "Symbol_29", "Symbol_30", "Symbol_31", "Symbol_32", "Symbol_33", "Symbol_34", "Symbol_35" },
	Trails_Beams = { "Trail_1", "Trail_2", "Trail_3", "Trail_4", "Trail_5", "Trail_6", "Trail_7", "Trail_8", "Trail_9", "Trail_10", "Trail_11", "Trail_12", "Trail_13", "Trail_14", "Trail_15", "Trail_16", "Trail_17", "Trail_18", "Trail_19", "Trail_20", "Trail_21", "Trail_22", "Trail_23", "Trail_24", "Trail_25", "Trail_26" },
	Waves = { "Wave_1", "Wave_2", "Wave_3", "Wave_4", "Wave_5", "Wave_6", "Wave_7", "Wave_8", "Wave_9", "Wave_10", "Wave_11", "Wave_12", "Wave_13" },
	CustomAAA = { "AnimeMagicCircle", "BaguaMandala", "DioClockFace", "SakuraPetal" },
} :: { [string]: { string } }

-- ============================================================================
-- 2. Flipdeck Animated Flipbooks (162 verified sheets across 9 categories)
-- ============================================================================
local flipbooks: { [string]: FlipbookDef } = {
	-- Category: Bursts (7)
	FB_Bursts_1 = { Id = "rbxassetid://13736993818", Category = "Bursts", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.45, Brightness = 1.865 },
	FB_Bursts_2 = { Id = "rbxassetid://13736805356", Category = "Bursts", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Bursts_3 = { Id = "rbxassetid://13795445083", Category = "Bursts", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.6, Brightness = 4.705 },
	FB_Bursts_4 = { Id = "rbxassetid://13795988483", Category = "Bursts", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35, Brightness = 4.705 },
	FB_Bursts_5 = { Id = "rbxassetid://13799700420", Category = "Bursts", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35, Brightness = 4.705 },
	FB_Bursts_6 = { Id = "rbxassetid://13799487197", Category = "Bursts", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35, Brightness = 4.705 },
	FB_Bursts_7 = { Id = "rbxassetid://13800461961", Category = "Bursts", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35, Brightness = 4.705 },

	-- Category: Cracks (7)
	FB_Cracks_1 = { Id = "rbxassetid://13781849388", Category = "Cracks", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, Brightness = 6.275, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Cracks_2 = { Id = "rbxassetid://13782458713", Category = "Cracks", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, Brightness = 6.275, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Cracks_3 = { Id = "rbxassetid://13782885260", Category = "Cracks", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4, Brightness = 10.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Cracks_4 = { Id = "rbxassetid://13784241004", Category = "Cracks", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Cracks_5 = { Id = "rbxassetid://13783882492", Category = "Cracks", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4, Brightness = 10.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Cracks_6 = { Id = "rbxassetid://13791494193", Category = "Cracks", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Cracks_7 = { Id = "rbxassetid://13791531657", Category = "Cracks", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.3, Brightness = 10.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },

	-- Category: Fire (39)
	FB_Fire_1 = { Id = "rbxassetid://13743936715", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 7.45 },
	FB_Fire_2 = { Id = "rbxassetid://13765167337", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 7.45 },
	FB_Fire_3 = { Id = "rbxassetid://13743820968", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 7.45 },
	FB_Fire_4 = { Id = "rbxassetid://13765047699", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.2, Brightness = 10.0 },
	FB_Fire_5 = { Id = "rbxassetid://13745021655", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_6 = { Id = "rbxassetid://13745032239", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.2, Brightness = 10.0 },
	FB_Fire_7 = { Id = "rbxassetid://13762974205", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_8 = { Id = "rbxassetid://13763005781", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_9 = { Id = "rbxassetid://13762623803", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_10 = { Id = "rbxassetid://13764075574", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_11 = { Id = "rbxassetid://13764308620", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_12 = { Id = "rbxassetid://13764992917", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_13 = { Id = "rbxassetid://13764868184", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 10.0 },
	FB_Fire_14 = { Id = "rbxassetid://13765238618", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 7.45 },
	FB_Fire_1_2 = { Id = "rbxassetid://11843276133", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_2_2 = { Id = "rbxassetid://11844402871", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_3_2 = { Id = "rbxassetid://11843575561", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.3, Brightness = 5.0 },
	FB_Fire_4_2 = { Id = "rbxassetid://11844017484", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_5_2 = { Id = "rbxassetid://11846336638", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_6_2 = { Id = "rbxassetid://11847035494", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_7_2 = { Id = "rbxassetid://11846119288", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_8_2 = { Id = "rbxassetid://11852978685", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_9_2 = { Id = "rbxassetid://11854297993", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_10_2 = { Id = "rbxassetid://11854613172", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_11_2 = { Id = "rbxassetid://11853980698", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_12_2 = { Id = "rbxassetid://11858203067", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_13_2 = { Id = "rbxassetid://11858773923", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_14_2 = { Id = "rbxassetid://11855544753", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.55, Brightness = 5.0 },
	FB_Fire_15 = { Id = "rbxassetid://11857153748", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35, Brightness = 7.0 },
	FB_Fire_Burst_1 = { Id = "rbxassetid://14163162698", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_Burst_2 = { Id = "rbxassetid://14162711722", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_Burst_3 = { Id = "rbxassetid://14162708907", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_Burst_4 = { Id = "rbxassetid://14162701953", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_Burst_5 = { Id = "rbxassetid://14162698198", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_Burst_6 = { Id = "rbxassetid://14162694001", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_Burst_7 = { Id = "rbxassetid://14162683221", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_Burst_8 = { Id = "rbxassetid://14162686582", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_16 = { Id = "rbxassetid://12414215754", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Fire_17 = { Id = "rbxassetid://14166133842", Category = "Fire", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },

	-- Category: Lightning (20)
	FB_Lightning_1 = { Id = "rbxassetid://13771290435", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 5.0 },
	FB_Lightning_2 = { Id = "rbxassetid://13771592635", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 7.94 },
	FB_Lightning_3 = { Id = "rbxassetid://13771935078", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 5.0 },
	FB_Lightning_4 = { Id = "rbxassetid://13773336783", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 10.0 },
	FB_Lightning_5 = { Id = "rbxassetid://13778464872", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 10.0 },
	FB_Lightning_6 = { Id = "rbxassetid://13778471930", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 10.0 },
	FB_Lightning_7 = { Id = "rbxassetid://13780092154", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5, Brightness = 10.0 },
	FB_Lightning_1_2 = { Id = "rbxassetid://11864126734", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_2_2 = { Id = "rbxassetid://11861733639", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_3_2 = { Id = "rbxassetid://11861743946", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.6, Brightness = 5.0 },
	FB_Lightning_4_2 = { Id = "rbxassetid://11861841517", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.6, Brightness = 5.0 },
	FB_Lightning_5_2 = { Id = "rbxassetid://11861802341", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.Loop, Framerate = 16, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_6_2 = { Id = "rbxassetid://11864126449", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.Loop, Framerate = 16, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_7_2 = { Id = "rbxassetid://11861802341", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.Loop, Framerate = 16, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_8 = { Id = "rbxassetid://11862051043", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.6, Brightness = 5.0 },
	FB_Lightning_9 = { Id = "rbxassetid://11864126298", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_10 = { Id = "rbxassetid://11862032588", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_11 = { Id = "rbxassetid://11862186106", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.6, Brightness = 5.0 },
	FB_Lightning_12 = { Id = "rbxassetid://11864126141", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.8, Brightness = 5.0 },
	FB_Lightning_13 = { Id = "rbxassetid://11862160354", Category = "Lightning", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.8, Brightness = 5.0 },

	-- Category: Slashes (15)
	FB_Slashes_1 = { Id = "rbxassetid://13780281187", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.45, Brightness = 2.255 },
	FB_Slashes_2 = { Id = "rbxassetid://13780268621", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35, Brightness = 5.88 },
	FB_Slashes_3 = { Id = "rbxassetid://12817881196", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.45, Brightness = 5.685 },
	FB_Slashes_4 = { Id = "rbxassetid://13804726357", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.45, Brightness = 5.685 },
	FB_Slashes_5 = { Id = "rbxassetid://13804657607", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.45, Brightness = 3.235 },
	FB_Slashes_6 = { Id = "rbxassetid://13805828128", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4, Brightness = 3.04 },
	FB_Slashes_7 = { Id = "rbxassetid://13805841956", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.1, Brightness = 10.0 },
	FB_Slashes_8 = { Id = "rbxassetid://13806175054", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.1, Brightness = 10.0 },
	FB_Slashes_9 = { Id = "rbxassetid://13806159635", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.1, Brightness = 10.0 },
	FB_Slashes_10 = { Id = "rbxassetid://14083067299", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Slashes_11 = { Id = "rbxassetid://14028720860", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = -15.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Slashes_12 = { Id = "rbxassetid://14004722845", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Slashes_13 = { Id = "rbxassetid://14117827133", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Slashes_14 = { Id = "rbxassetid://14117822736", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = -1.0, Brightness = 3.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Slashes_15 = { Id = "rbxassetid://14106674607", Category = "Slashes", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },

	-- Category: Smoke (22)
	FB_Smoke_Dissolve_1 = { Id = "rbxassetid://13718060871", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 0.0 },
	FB_Smoke_Dissolve_2 = { Id = "rbxassetid://13717823765", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_Dissolve_3 = { Id = "rbxassetid://13722228396", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.1, Brightness = 0.49 },
	FB_Smoke_Dissolve_4 = { Id = "rbxassetid://13722306832", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.1, Brightness = 0.49 },
	FB_Smoke_Dissolve_5 = { Id = "rbxassetid://13724252630", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.25, Brightness = 1.96 },
	FB_Smoke_Dissolve_6 = { Id = "rbxassetid://13724238656", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_Dissolve_7 = { Id = "rbxassetid://13726321388", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_Dissolve_8 = { Id = "rbxassetid://13726311040", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_Dissolve_9 = { Id = "rbxassetid://13743483729", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_Dissolve_10 = { Id = "rbxassetid://13727078625", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_Ambience_1 = { Id = "rbxassetid://11866632577", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_Ambience_2 = { Id = "rbxassetid://11866744589", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5 },
	FB_Smoke_Ambience_3 = { Id = "rbxassetid://11866794293", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.2 },
	FB_Smoke_Ambience_4 = { Id = "rbxassetid://11867375448", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5 },
	FB_Smoke_Ambience_5 = { Id = "rbxassetid://11867465395", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.5 },
	FB_Smoke_Ambience_6 = { Id = "rbxassetid://11871320339", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.65, Brightness = 2.46 },
	FB_Smoke_1 = { Id = "rbxassetid://11823051025", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.4 },
	FB_Smoke_2 = { Id = "rbxassetid://11773081059", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_3 = { Id = "rbxassetid://11822996479", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Smoke_4 = { Id = "rbxassetid://11827618350", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.1, Brightness = 2.0 },
	FB_Smoke_5 = { Id = "rbxassetid://11827778171", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.1, Brightness = 2.0 },
	FB_Smoke_6 = { Id = "rbxassetid://11841348746", Category = "Smoke", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.3 },

	-- Category: Trails (3)
	FB_Trails_3 = { Id = "rbxassetid://13803462600", Category = "Trails", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.35, Brightness = 10.0 },
	FB_Trails_2 = { Id = "rbxassetid://13803008213", Category = "Trails", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.35, Brightness = 9.215 },
	FB_Trails_1 = { Id = "rbxassetid://13803331652", Category = "Trails", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.35, Brightness = 10.0 },

	-- Category: Misc (31)
	FB_Misc_Effect_4 = { Id = "rbxassetid://13802408466", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 16, LightEmission = 0.35, Brightness = 2.94 },
	FB_Misc_Effect_5 = { Id = "rbxassetid://13800702582", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.Loop, Framerate = 32, LightEmission = 0.4 },
	FB_Misc_Effect_6 = { Id = "rbxassetid://13801373992", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid2x2, Mode = Enum.ParticleFlipbookMode.Loop, Framerate = 16, LightEmission = 0.35, Brightness = 2.94 },
	FB_Misc_Effect_7 = { Id = "rbxassetid://13801456121", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid2x2, Mode = Enum.ParticleFlipbookMode.Loop, Framerate = 16, LightEmission = 0.85, Brightness = 10.0 },
	FB_Misc_Arrow = { Id = "rbxassetid://14164156363", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_Bread = { Id = "rbxassetid://14004727601", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 40 },
	FB_Misc_1 = { Id = "rbxassetid://14162037963", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_2 = { Id = "rbxassetid://14162656592", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_3 = { Id = "rbxassetid://14006737380", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid2x2, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_4 = { Id = "rbxassetid://14006773822", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_5 = { Id = "rbxassetid://11372606236", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_6 = { Id = "rbxassetid://13180760354", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_7 = { Id = "rbxassetid://11627083142", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_8 = { Id = "rbxassetid://14006234837", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_9 = { Id = "rbxassetid://14152768329", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_10 = { Id = "rbxassetid://14004739953", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_11 = { Id = "rbxassetid://12757089364", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_12 = { Id = "rbxassetid://13712007292", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_13 = { Id = "rbxassetid://14039691837", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_14 = { Id = "rbxassetid://14150560623", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 3.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_15 = { Id = "rbxassetid://14141676861", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_16 = { Id = "rbxassetid://14004161351", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_17 = { Id = "rbxassetid://14004151283", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_18 = { Id = "rbxassetid://14004145197", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_19 = { Id = "rbxassetid://13992214801", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_20 = { Id = "rbxassetid://13992220545", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_21 = { Id = "rbxassetid://13992224965", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_22 = { Id = "rbxassetid://13992197350", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_23 = { Id = "rbxassetid://13992190852", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_24 = { Id = "rbxassetid://13992202083", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, LightEmission = 1.0, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Misc_25 = { Id = "rbxassetid://14106669939", Category = "Misc", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 1, Brightness = 5.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },

	-- Category: Water (18)
	FB_Water_Wave_1 = { Id = "rbxassetid://13793478538", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_Wave_2 = { Id = "rbxassetid://13793551259", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_Wave_3 = { Id = "rbxassetid://13793926944", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_Wave_4 = { Id = "rbxassetid://13794002023", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.45, Brightness = 7.645, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_Wave_5 = { Id = "rbxassetid://13793976664", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.45, Brightness = 7.645, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_Wave_6 = { Id = "rbxassetid://13794844031", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Water_Wave_7 = { Id = "rbxassetid://13795304468", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.3 },
	FB_Water_Wave_8 = { Id = "rbxassetid://13795304468", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.3 },
	FB_Water_1 = { Id = "rbxassetid://11866455263", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35 },
	FB_Water_2 = { Id = "rbxassetid://11866495294", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35 },
	FB_Water_3 = { Id = "rbxassetid://11845281419", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.35 },
	FB_Water_4 = { Id = "rbxassetid://11845644255", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.05, Brightness = 2.0 },
	FB_Water_5 = { Id = "rbxassetid://11865130475", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 15, LightEmission = 1.0, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_6 = { Id = "rbxassetid://11865207797", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 15, LightEmission = 1.0, Brightness = 6.615, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_7 = { Id = "rbxassetid://11864614229", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 15, LightEmission = 0.35, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_8 = { Id = "rbxassetid://11865187518", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid8x8, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 15, LightEmission = 0.35, Orientation = Enum.ParticleOrientation.VelocityPerpendicular },
	FB_Water_9 = { Id = "rbxassetid://11868043658", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
	FB_Water_10 = { Id = "rbxassetid://11868250246", Category = "Water", Layout = Enum.ParticleFlipbookLayout.Grid4x4, Mode = Enum.ParticleFlipbookMode.OneShot, Framerate = 32, LightEmission = 0.4 },
}

VFXAssets.Flipbooks = flipbooks

VFXAssets.FlipbooksByCategory = {
	Bursts = { "FB_Bursts_1", "FB_Bursts_2", "FB_Bursts_3", "FB_Bursts_4", "FB_Bursts_5", "FB_Bursts_6", "FB_Bursts_7" },
	Cracks = { "FB_Cracks_1", "FB_Cracks_2", "FB_Cracks_3", "FB_Cracks_4", "FB_Cracks_5", "FB_Cracks_6", "FB_Cracks_7" },
	Fire = { "FB_Fire_1", "FB_Fire_2", "FB_Fire_3", "FB_Fire_4", "FB_Fire_5", "FB_Fire_6", "FB_Fire_7", "FB_Fire_8", "FB_Fire_9", "FB_Fire_10", "FB_Fire_11", "FB_Fire_12", "FB_Fire_13", "FB_Fire_14", "FB_Fire_1_2", "FB_Fire_2_2", "FB_Fire_3_2", "FB_Fire_4_2", "FB_Fire_5_2", "FB_Fire_6_2", "FB_Fire_7_2", "FB_Fire_8_2", "FB_Fire_9_2", "FB_Fire_10_2", "FB_Fire_11_2", "FB_Fire_12_2", "FB_Fire_13_2", "FB_Fire_14_2", "FB_Fire_15", "FB_Fire_Burst_1", "FB_Fire_Burst_2", "FB_Fire_Burst_3", "FB_Fire_Burst_4", "FB_Fire_Burst_5", "FB_Fire_Burst_6", "FB_Fire_Burst_7", "FB_Fire_Burst_8", "FB_Fire_16", "FB_Fire_17" },
	Lightning = { "FB_Lightning_1", "FB_Lightning_2", "FB_Lightning_3", "FB_Lightning_4", "FB_Lightning_5", "FB_Lightning_6", "FB_Lightning_7", "FB_Lightning_1_2", "FB_Lightning_2_2", "FB_Lightning_3_2", "FB_Lightning_4_2", "FB_Lightning_5_2", "FB_Lightning_6_2", "FB_Lightning_7_2", "FB_Lightning_8", "FB_Lightning_9", "FB_Lightning_10", "FB_Lightning_11", "FB_Lightning_12", "FB_Lightning_13" },
	Slashes = { "FB_Slashes_1", "FB_Slashes_2", "FB_Slashes_3", "FB_Slashes_4", "FB_Slashes_5", "FB_Slashes_6", "FB_Slashes_7", "FB_Slashes_8", "FB_Slashes_9", "FB_Slashes_10", "FB_Slashes_11", "FB_Slashes_12", "FB_Slashes_13", "FB_Slashes_14", "FB_Slashes_15" },
	Smoke = { "FB_Smoke_Dissolve_1", "FB_Smoke_Dissolve_2", "FB_Smoke_Dissolve_3", "FB_Smoke_Dissolve_4", "FB_Smoke_Dissolve_5", "FB_Smoke_Dissolve_6", "FB_Smoke_Dissolve_7", "FB_Smoke_Dissolve_8", "FB_Smoke_Dissolve_9", "FB_Smoke_Dissolve_10", "FB_Smoke_Ambience_1", "FB_Smoke_Ambience_2", "FB_Smoke_Ambience_3", "FB_Smoke_Ambience_4", "FB_Smoke_Ambience_5", "FB_Smoke_Ambience_6", "FB_Smoke_1", "FB_Smoke_2", "FB_Smoke_3", "FB_Smoke_4", "FB_Smoke_5", "FB_Smoke_6" },
	Trails = { "FB_Trails_3", "FB_Trails_2", "FB_Trails_1" },
	Misc = { "FB_Misc_Effect_4", "FB_Misc_Effect_5", "FB_Misc_Effect_6", "FB_Misc_Effect_7", "FB_Misc_Arrow", "FB_Misc_Bread", "FB_Misc_1", "FB_Misc_2", "FB_Misc_3", "FB_Misc_4", "FB_Misc_5", "FB_Misc_6", "FB_Misc_7", "FB_Misc_8", "FB_Misc_9", "FB_Misc_10", "FB_Misc_11", "FB_Misc_12", "FB_Misc_13", "FB_Misc_14", "FB_Misc_15", "FB_Misc_16", "FB_Misc_17", "FB_Misc_18", "FB_Misc_19", "FB_Misc_20", "FB_Misc_21", "FB_Misc_22", "FB_Misc_23", "FB_Misc_24", "FB_Misc_25" },
	Water = { "FB_Water_Wave_1", "FB_Water_Wave_2", "FB_Water_Wave_3", "FB_Water_Wave_4", "FB_Water_Wave_5", "FB_Water_Wave_6", "FB_Water_Wave_7", "FB_Water_Wave_8", "FB_Water_1", "FB_Water_2", "FB_Water_3", "FB_Water_4", "FB_Water_5", "FB_Water_6", "FB_Water_7", "FB_Water_8", "FB_Water_9", "FB_Water_10" },
} :: { [string]: { string } }

-- ============================================================================
-- 3. 3D VFX Meshes (Normalized VFX Studio templates in ReplicatedStorage.Assets.VFXMeshes)
-- ============================================================================
VFXAssets.Meshes = {
	sphere = "rbxassetid://5703278366",
	HalfSphere = "rbxassetid://5926605936",
	Explosion = "rbxassetid://13643722934",
	Rock5 = "rbxassetid://137706463927900",
	MiniRock1 = "rbxassetid://18997255615",
	MiniRock2 = "rbxassetid://18997269097",
	InwardShockwave = "rbxassetid://6220386565",

	-- Bespoke Blender 5.3.0 AAA v3 3D VFX Mesh Kit (Open Cloud verified + normalized in ReplicatedStorage.Assets.VFXMeshes)
	AAA_SlashCrescent = "rbxassetid://130653287267853",
	AAA_AuraCrown = "rbxassetid://74606282970584",
	AAA_MachRing = "rbxassetid://117108123628071",
	AAA_ImpactCrown = "rbxassetid://121846462117372",
	AAA_HelixVortex = "rbxassetid://91248053891637",
	AAA_CraterRim = "rbxassetid://112097496327634",
	AAA_MalevolentShrine = "rbxassetid://98486756674026",
	AAA_KurohitsugiBox = "rbxassetid://81959098047854",
	AAA_KaguneWhip = "rbxassetid://80386013145973",
	AAA_TitanFist = "rbxassetid://127567155644914",
	AAA_AnimeLance = "rbxassetid://104971677517712",
	AAA_ThrowingKnife = "rbxassetid://132913804079555",
} :: VFXMeshMap

-- Semantic mesh aliases mapped to verified bespoke AAA meshes and Studio templates.
VFXAssets.MeshFallbacks = {
	SlashCrescent = "AAA_SlashCrescent",
	SpiralBeamCore = "AAA_HelixVortex",
	ShockwaveTorus = "AAA_MachRing",
	GroundCraterRing = "AAA_CraterRim",
	ImpactSpikeCrown = "AAA_ImpactCrown",
	DomainShrineProp = "AAA_MalevolentShrine",
	TimeClockGear = "AAA_MachRing",
	MagmaFist = "AAA_TitanFist",
	VoidVortexSphere = "sphere",
	LightningRibbon = "AAA_HelixVortex",
	AuraCylinder = "AAA_AuraCrown",
	KaguneTentacle = "AAA_KaguneWhip",
	EnergyOrbShell = "sphere",
	ShieldHexDome = "HalfSphere",
	SpeedCone = "AAA_MachRing",
} :: { [string]: string }

VFXAssets.CustomMaskFallbacks = {
	OrbitFilament = "Circle_28",
	BeamLattice = "Trail_20",
	MirrorShard = "Star_10",
	ThornVein = "Trail_17",
	CutSeal = "AnimeMagicCircle",
	PressureRidge = "Wave_11",
} :: { [string]: string }

function VFXAssets.GetMaskTexture(maskKey: string): string
	local direct = rawget(textures, maskKey)
	if type(direct) == "string" and direct ~= "" then
		return direct
	end
	local fbKey = VFXAssets.CustomMaskFallbacks[maskKey]
	if fbKey then
		local fbTex = rawget(textures, fbKey)
		if type(fbTex) == "string" and fbTex ~= "" then
			return fbTex
		end
	end
	return rawget(textures, "Circle_1") or ""
end

function VFXAssets.ResolveMeshKey(meshName: string): string
	if (VFXAssets.Meshes :: { [string]: string })[meshName] ~= nil then
		return meshName
	end
	local fb = VFXAssets.MeshFallbacks[meshName]
	if fb and (VFXAssets.Meshes :: { [string]: string })[fb] ~= nil then
		return fb
	end
	return meshName
end

function VFXAssets.ListCombatKitMeshes(): { string }
	local out: { string } = {}
	for key in pairs(VFXAssets.MeshFallbacks) do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

VFXAssets.MeshMetadata = {} :: { [string]: MeshTemplateMeta }

-- Keep the handoff templates intact. These are additional roles imported from the cast packs.
for unitId, score in CastArt do
	for _, mesh in score.Meshes do
		VFXAssets.Meshes[mesh.Key] = mesh.Id
		VFXAssets.MeshMetadata[mesh.Key] = { TextureId = mesh.Surface, Material = Enum.Material.SmoothPlastic }
	end
	for role, id in score.Images do
		textures[unitId .. "__" .. role] = id
	end
	for role, sheet in score.Sheets do
		flipbooks[unitId .. "__" .. role] = {
			Id = sheet.Id,
			Category = "CastArt",
			Layout = Enum.ParticleFlipbookLayout.Grid4x4,
			Mode = if sheet.Loop then Enum.ParticleFlipbookMode.Loop else Enum.ParticleFlipbookMode.OneShot,
			Framerate = sheet.Fps,
			LightEmission = 0.24,
			Brightness = 1.15,
		}
	end
end

-- Only image content goes through Decal. Mesh templates preload as MeshParts.
local preloadList: { string } = {}
local preloadSeen: { [string]: boolean } = {}
local function addPreloadId(assetId: string?)
	if assetId and assetId ~= "" and not preloadSeen[assetId] then
		preloadSeen[assetId] = true
		table.insert(preloadList, assetId)
	end
end

local corePreloadTextureKeys: { string } = {
	"Crosshair_1", "Debris_1", "Blast_1", "Impact_1", "Line_1", "Screen_1", "Circle_1", "Smoke_1", "Star_1", "Symbol_1", "Trail_1", "Wave_1",
}
local corePreloadFlipbookKeys: { string } = {
	"FB_Bursts_1", "FB_Cracks_1", "FB_Fire_1", "FB_Fire_Burst_1", "FB_Lightning_1", "FB_Lightning_2", "FB_Slashes_1", "FB_Slashes_2", "FB_Smoke_1", "FB_Smoke_Dissolve_1", "FB_Trails_1", "FB_Water_1", "FB_Water_Wave_1", "FB_Misc_1",
}

for _, texKey in ipairs(corePreloadTextureKeys) do
	addPreloadId(rawget(textures, texKey))
end
for _, fbKey in ipairs(corePreloadFlipbookKeys) do
	local def = flipbooks[fbKey]
	if def then
		addPreloadId(def.Id)
	end
end
for _, meta in pairs(VFXAssets.MeshMetadata) do
	addPreloadId(meta.TextureId)
end
for _, score in CastArt do
	for _, assetId in score.Images do
		addPreloadId(assetId)
	end
	for _, sheet in score.Sheets do
		addPreloadId(sheet.Id)
	end
end
VFXAssets.PreloadList = preloadList

local fallbackMeshCache: { [string]: MeshPart } = {}

local SKILL_HANDOFF_FOLDER = "SkillVFXMeshHandoff"
local SKILL_MESH_TAG = "SkillVFXMesh"
local UNIT_ID_ALIASES: { [string]: string } = {
	["Kaneki Ken"] = "KanekiKen",
	["Majin Buu"] = "MajinBuu",
	["Mr. Satan"] = "MrSatan",
	["Zero Two"] = "ZeroTwo",
}

local skillMeshIndexByUnit: { [string]: { [string]: SkillVFXMeshInfo } } = {}
local skillMeshIndexByName: { [string]: SkillVFXMeshInfo } = {}
local skillModelIndexByUnit: { [string]: { [string]: Model } } = {}
local skillModelIndexByName: { [string]: Model } = {}
local skillMeshIndexedCount = 0

function VFXAssets.NormalizeSkillUnitId(unitId: string): string
	return UNIT_ID_ALIASES[unitId] or unitId
end

local function readSkillMeshInfo(inst: Instance?): SkillVFXMeshInfo?
	if not inst or not inst:IsA("MeshPart") then
		return nil
	end
	if inst.MeshId == "" or inst.MeshSize.Magnitude <= 0.001 then
		return nil
	end
	local unitIdAttr = inst:GetAttribute("UnitId")
	local roleAttr = inst:GetAttribute("EffectRole")
	local familyAttr = inst:GetAttribute("GeometryFamily")
	local meshAssetAttr = inst:GetAttribute("MeshAssetId")
	local packAssetAttr = inst:GetAttribute("PackAssetId")
	local axisAttr = inst:GetAttribute("Axis")
	if type(unitIdAttr) ~= "string" or unitIdAttr == "" then
		return nil
	end
	if type(roleAttr) ~= "string" or roleAttr == "" then
		return nil
	end
	if type(familyAttr) ~= "string" or familyAttr == "" then
		return nil
	end
	if type(meshAssetAttr) ~= "string" or meshAssetAttr == "" then
		return nil
	end
	if packAssetAttr == nil then
		return nil
	end
	local packAssetStr = tostring(packAssetAttr)
	if packAssetStr == "" then
		return nil
	end
	if inst.MeshId ~= meshAssetAttr then
		return nil
	end
	return {
		Template = inst,
		Name = inst.Name,
		UnitId = VFXAssets.NormalizeSkillUnitId(unitIdAttr),
		EffectRole = roleAttr,
		GeometryFamily = familyAttr,
		MeshAssetId = meshAssetAttr,
		PackAssetId = packAssetStr,
		Axis = if type(axisAttr) == "string" and axisAttr ~= "" then axisAttr else "Y up, -Z forward",
		MeshSize = inst.MeshSize,
	}
end

local function getOrCreateVFXMeshesFolder(): Folder
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	if not assetsFolder then
		local createdAssets = Instance.new("Folder")
		createdAssets.Name = "Assets"
		createdAssets.Parent = ReplicatedStorage
		assetsFolder = createdAssets
	end
	local vfxMeshes = (assetsFolder :: Instance):FindFirstChild("VFXMeshes")
	if not vfxMeshes then
		local createdMeshes = Instance.new("Folder")
		createdMeshes.Name = "VFXMeshes"
		createdMeshes.Parent = assetsFolder
		vfxMeshes = createdMeshes
	end
	return vfxMeshes :: Folder
end

local function getReplicatedSkillHandoffRoot(): Folder?
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local vfxMeshes = if assetsFolder then assetsFolder:FindFirstChild("VFXMeshes") else nil
	local handoff = if vfxMeshes then vfxMeshes:FindFirstChild(SKILL_HANDOFF_FOLDER) else nil
	return if handoff and handoff:IsA("Folder") then handoff else nil
end

local function readSkillModelMeta(inst: Instance?): (string?, string?, string?, string?, string?)
	if not inst or not inst:IsA("Model") then
		return nil, nil, nil, nil, nil
	end
	local unitIdAttr = inst:GetAttribute("UnitId")
	local roleAttr = inst:GetAttribute("EffectRole")
	local familyAttr = inst:GetAttribute("GeometryFamily")
	local packAssetAttr = inst:GetAttribute("PackAssetId")
	local axisAttr = inst:GetAttribute("Axis")
	if type(unitIdAttr) ~= "string" or unitIdAttr == "" then
		return nil, nil, nil, nil, nil
	end
	if type(roleAttr) ~= "string" or roleAttr == "" then
		return nil, nil, nil, nil, nil
	end
	if type(familyAttr) ~= "string" or familyAttr == "" then
		return nil, nil, nil, nil, nil
	end
	if packAssetAttr == nil or tostring(packAssetAttr) == "" then
		return nil, nil, nil, nil, nil
	end
	return VFXAssets.NormalizeSkillUnitId(unitIdAttr), roleAttr, familyAttr, tostring(packAssetAttr), if type(axisAttr) == "string" and axisAttr ~= "" then axisAttr else "Y up, -Z forward"
end

local function indexSkillMeshesFromRoot(root: Instance): number
	table.clear(skillMeshIndexByUnit)
	table.clear(skillMeshIndexByName)
	table.clear(skillModelIndexByUnit)
	table.clear(skillModelIndexByName)
	local count = 0
	for _, unitFolder in ipairs(root:GetChildren()) do
		for _, child in ipairs(unitFolder:GetChildren()) do
			local info = readSkillMeshInfo(child)
			if info then
				local byRole = skillMeshIndexByUnit[info.UnitId]
				if not byRole then
					byRole = {}
					skillMeshIndexByUnit[info.UnitId] = byRole
				end
				byRole[info.EffectRole] = info
				skillMeshIndexByName[info.UnitId .. "__" .. info.EffectRole] = info
				if info.Name ~= info.UnitId .. "__" .. info.EffectRole then
					skillMeshIndexByName[info.Name] = info
				end
				count += 1
			elseif child:IsA("Model") then
				local uid, role = readSkillModelMeta(child)
				if uid and role then
					local byRoleM = skillModelIndexByUnit[uid]
					if not byRoleM then
						byRoleM = {}
						skillModelIndexByUnit[uid] = byRoleM
					end
					byRoleM[role] = child
					skillModelIndexByName[uid .. "__" .. role] = child
					if child.Name ~= uid .. "__" .. role then
						skillModelIndexByName[child.Name] = child
					end
					count += 1
				end
			end
		end
	end
	skillMeshIndexedCount = count
	return count
end

local function ensureSkillMeshIndex(forceRefresh: boolean?)
	if not forceRefresh and skillMeshIndexedCount > 0 then
		return
	end
	local replicatedRoot = getReplicatedSkillHandoffRoot()
	if replicatedRoot then
		indexSkillMeshesFromRoot(replicatedRoot)
		if skillMeshIndexedCount > 0 then
			return
		end
	end
	-- Client never reads ServerStorage; server or non-running Edit-mode QA may read source folder directly.
	if RunService:IsServer() or not RunService:IsRunning() then
		local serverRoot = ServerStorage:FindFirstChild(SKILL_HANDOFF_FOLDER)
		if serverRoot then
			indexSkillMeshesFromRoot(serverRoot)
		end
	end
end

function VFXAssets.ReplicateSkillHandoffTemplates(): number
	if not RunService:IsServer() then
		return 0
	end
	local sourceRoot = ServerStorage:FindFirstChild(SKILL_HANDOFF_FOLDER)
	if not sourceRoot then
		return 0
	end

	local vfxMeshes = getOrCreateVFXMeshesFolder()
	local targetRootInst = vfxMeshes:FindFirstChild(SKILL_HANDOFF_FOLDER)
	local targetRoot: Folder
	if targetRootInst and targetRootInst:IsA("Folder") then
		targetRoot = targetRootInst
	else
		local created = Instance.new("Folder")
		created.Name = SKILL_HANDOFF_FOLDER
		created.Parent = vfxMeshes
		targetRoot = created
	end

	local candidates: { Instance } = {}
	local seen: { [Instance]: boolean } = {}
	for _, tagged in ipairs(CollectionService:GetTagged(SKILL_MESH_TAG)) do
		if (tagged:IsA("MeshPart") or tagged:IsA("Model")) and tagged:IsDescendantOf(sourceRoot) and not seen[tagged] then
			seen[tagged] = true
			table.insert(candidates, tagged)
		end
	end
	-- Safety sweep in case any top-level unit child under sourceRoot was missed by tag index
	for _, unitFolder in ipairs(sourceRoot:GetChildren()) do
		for _, child in ipairs(unitFolder:GetChildren()) do
			if (child:IsA("MeshPart") or child:IsA("Model")) and not seen[child] then
				seen[child] = true
				table.insert(candidates, child)
			end
		end
	end

	local validPerUnit: { [string]: { [string]: boolean } } = {}
	local replicated = 0
	for _, srcInst in ipairs(candidates) do
		if srcInst:IsA("MeshPart") then
			local info = readSkillMeshInfo(srcInst)
			if info then
				local unitTag = SKILL_MESH_TAG .. "_" .. info.UnitId
				local hasTags = CollectionService:HasTag(srcInst, SKILL_MESH_TAG) and CollectionService:HasTag(srcInst, unitTag)
				if not hasTags then
					continue
				end

				local unitFolderInst = targetRoot:FindFirstChild(info.UnitId)
				local unitFolder: Folder
				if unitFolderInst and unitFolderInst:IsA("Folder") then
					unitFolder = unitFolderInst
				else
					local uf = Instance.new("Folder")
					uf.Name = info.UnitId
					uf.Parent = targetRoot
					unitFolder = uf
				end

				local templateName = info.UnitId .. "__" .. info.EffectRole
				local vmap = validPerUnit[info.UnitId]
				if not vmap then
					vmap = {}
					validPerUnit[info.UnitId] = vmap
				end
				vmap[templateName] = true

				local existing = unitFolder:FindFirstChild(templateName)
				local existingInfo = readSkillMeshInfo(existing)
				if existingInfo and existingInfo.MeshAssetId == info.MeshAssetId and existingInfo.PackAssetId == info.PackAssetId then
					replicated += 1
					continue
				end
				if existing then
					existing:Destroy()
				end

				local clone = srcInst:Clone()
				clone.Name = templateName
				clone.Anchored = true
				clone.CanCollide = false
				clone.CanTouch = false
				clone.CanQuery = false
				clone.CastShadow = false
				clone.Massless = true
				clone.DoubleSided = true
				clone:SetAttribute("UnitId", info.UnitId)
				clone:SetAttribute("EffectRole", info.EffectRole)
				clone:SetAttribute("GeometryFamily", info.GeometryFamily)
				clone:SetAttribute("MeshAssetId", info.MeshAssetId)
				clone:SetAttribute("PackAssetId", info.PackAssetId)
				clone:SetAttribute("Axis", info.Axis)
				clone.Parent = unitFolder
				replicated += 1
			end
		elseif srcInst:IsA("Model") then
			local uid, role, family, packId, axis = readSkillModelMeta(srcInst)
			if uid and role and family and packId and axis then
				local unitTag = SKILL_MESH_TAG .. "_" .. uid
				local hasTags = CollectionService:HasTag(srcInst, SKILL_MESH_TAG) and CollectionService:HasTag(srcInst, unitTag)
				if not hasTags then
					continue
				end

				local unitFolderInst = targetRoot:FindFirstChild(uid)
				local unitFolder: Folder
				if unitFolderInst and unitFolderInst:IsA("Folder") then
					unitFolder = unitFolderInst
				else
					local uf = Instance.new("Folder")
					uf.Name = uid
					uf.Parent = targetRoot
					unitFolder = uf
				end

				local templateName = uid .. "__" .. role
				local vmap = validPerUnit[uid]
				if not vmap then
					vmap = {}
					validPerUnit[uid] = vmap
				end
				vmap[templateName] = true

				local existing = unitFolder:FindFirstChild(templateName)
				local _, _, _, existingPack = readSkillModelMeta(existing)
				if existing and existing:IsA("Model") and existingPack == packId then
					replicated += 1
					continue
				end
				if existing then
					existing:Destroy()
				end

				local clone = srcInst:Clone()
				clone.Name = templateName
				for _, desc in ipairs(clone:GetDescendants()) do
					if desc:IsA("BasePart") then
						desc.Anchored = true
						desc.CanCollide = false
						desc.CanTouch = false
						desc.CanQuery = false
						desc.Massless = true
						if desc:IsA("MeshPart") then
							desc.DoubleSided = true
						end
					end
				end
				clone:SetAttribute("UnitId", uid)
				clone:SetAttribute("EffectRole", role)
				clone:SetAttribute("GeometryFamily", family)
				clone:SetAttribute("PackAssetId", packId)
				clone:SetAttribute("Axis", axis)
				clone.Parent = unitFolder
				replicated += 1
			end
		end
	end

	-- Remove stale templates that were deleted from ServerStorage source
	for _, uf in ipairs(targetRoot:GetChildren()) do
		local vmap = validPerUnit[uf.Name]
		if vmap then
			for _, ch in ipairs(uf:GetChildren()) do
				if not vmap[ch.Name] then
					ch:Destroy()
				end
			end
		end
	end

	indexSkillMeshesFromRoot(targetRoot)
	return replicated
end

function VFXAssets.GetSkillMeshInfo(unitId: string, effectRole: string): SkillVFXMeshInfo?
	ensureSkillMeshIndex(false)
	local canonical = VFXAssets.NormalizeSkillUnitId(unitId)
	local byRole = skillMeshIndexByUnit[canonical]
	local info = if byRole then byRole[effectRole] else nil
	if info and info.Template.Parent ~= nil then
		return info
	end
	ensureSkillMeshIndex(true)
	byRole = skillMeshIndexByUnit[canonical]
	return if byRole then byRole[effectRole] else nil
end

function VFXAssets.GetSkillMeshInfoByName(meshName: string): SkillVFXMeshInfo?
	ensureSkillMeshIndex(false)
	local info = skillMeshIndexByName[meshName]
	if info and info.Template.Parent ~= nil then
		return info
	end
	ensureSkillMeshIndex(true)
	return skillMeshIndexByName[meshName]
end

function VFXAssets.GetSkillMeshTemplate(unitId: string, effectRole: string): MeshPart?
	local info = VFXAssets.GetSkillMeshInfo(unitId, effectRole)
	return if info then info.Template else nil
end

function VFXAssets.GetSkillModelTemplate(unitId: string, effectRole: string): Model?
	ensureSkillMeshIndex(false)
	local canonical = VFXAssets.NormalizeSkillUnitId(unitId)
	local byRole = skillModelIndexByUnit[canonical]
	local tpl = if byRole then byRole[effectRole] else nil
	if tpl and tpl.Parent ~= nil then
		return tpl
	end
	ensureSkillMeshIndex(true)
	byRole = skillModelIndexByUnit[canonical]
	return if byRole then byRole[effectRole] else nil
end

function VFXAssets.CreateSkillModel(
	unitId: string,
	effectRole: string,
	parent: Instance?,
	pivotCF: CFrame?,
	scaleFactor: number?
): Model?
	local tpl = VFXAssets.GetSkillModelTemplate(unitId, effectRole)
	if not tpl then
		return nil
	end
	local clone = tpl:Clone()
	clone.Name = VFXAssets.NormalizeSkillUnitId(unitId) .. "__" .. effectRole
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = true
			if desc:IsA("MeshPart") then
				desc.DoubleSided = true
			end
		end
	end
	if scaleFactor and scaleFactor > 0.01 then
		clone:ScaleTo(scaleFactor)
	end
	if pivotCF then
		clone:PivotTo(pivotCF)
	end
	if parent then
		clone.Parent = parent
	end
	return clone
end

function VFXAssets.ListUnitSkillMeshes(unitId: string): { SkillVFXMeshInfo }
	ensureSkillMeshIndex(false)
	local canonical = VFXAssets.NormalizeSkillUnitId(unitId)
	local byRole = skillMeshIndexByUnit[canonical]
	if not byRole then
		ensureSkillMeshIndex(true)
		byRole = skillMeshIndexByUnit[canonical]
	end
	local out: { SkillVFXMeshInfo } = {}
	if byRole then
		for _, info in pairs(byRole) do
			table.insert(out, info)
		end
		table.sort(out, function(a: SkillVFXMeshInfo, b: SkillVFXMeshInfo): boolean
			return a.EffectRole < b.EffectRole
		end)
	end
	return out
end

function VFXAssets.ListAllSkillMeshTemplates(): { MeshPart }
	ensureSkillMeshIndex(true)
	local out: { MeshPart } = {}
	for _, info in pairs(skillMeshIndexByName) do
		if info.Template.Parent ~= nil then
			table.insert(out, info.Template)
		end
	end
	for _, mdl in pairs(skillModelIndexByName) do
		if mdl.Parent ~= nil then
			for _, desc in ipairs(mdl:GetDescendants()) do
				if desc:IsA("MeshPart") then
					table.insert(out, desc)
				end
			end
		end
	end
	return out
end

function VFXAssets.CreateSkillMeshPart(
	unitId: string,
	effectRole: string,
	parent: Instance?,
	size: Vector3?,
	cf: CFrame?,
	color: Color3?,
	material: Enum.Material?,
	transparency: number?
): MeshPart?
	local info = VFXAssets.GetSkillMeshInfo(unitId, effectRole)
	if not info then
		return nil
	end
	local clone = info.Template:Clone()
	local hasSurfaceAppearance = clone:FindFirstChildWhichIsA("SurfaceAppearance") ~= nil
	clone.Name = info.UnitId .. "__" .. info.EffectRole
	clone.Anchored = true
	clone.CanCollide = false
	clone.CanTouch = false
	clone.CanQuery = false
	clone.CastShadow = false
	clone.Massless = true
	clone.DoubleSided = true
	clone:SetAttribute("UnitId", info.UnitId)
	clone:SetAttribute("EffectRole", info.EffectRole)
	clone:SetAttribute("GeometryFamily", info.GeometryFamily)
	clone:SetAttribute("MeshAssetId", info.MeshAssetId)
	clone:SetAttribute("PackAssetId", info.PackAssetId)
	clone:SetAttribute("Axis", info.Axis)
	if size then
		clone.Size = size
	end
	if cf then
		clone.CFrame = cf
	end
	if not hasSurfaceAppearance then
		if color then
			clone.Color = color
		end
		if material then
			clone.Material = material
		end
	end
	if transparency ~= nil then
		clone.Transparency = transparency
	end
	if parent then
		clone.Parent = parent
	end
	return clone
end

function VFXAssets.GetFlipbook(key: string): FlipbookDef?
	return flipbooks[key]
end

function VFXAssets.ListStudioMeshes(): { string }
	local result: { string } = {}
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local vfxMeshes = if assetsFolder then assetsFolder:FindFirstChild("VFXMeshes") else nil
	if vfxMeshes then
		for _, child in ipairs(vfxMeshes:GetChildren()) do
			if child:IsA("MeshPart") and child.MeshId ~= "" then
				table.insert(result, child.Name)
			end
		end
		table.sort(result)
	end
	return result
end

local function normalizeMeshTemplate(meshPart: MeshPart, meshName: string)
	meshPart.Name = meshName
	meshPart.Anchored = true
	meshPart.CanCollide = false
	meshPart.CanTouch = false
	meshPart.CanQuery = false
	meshPart.CastShadow = false
	meshPart.Massless = true

	local meta = VFXAssets.MeshMetadata[meshName]
	if meta then
		if meta.TextureId and meta.TextureId ~= "" then
			pcall(function()
				meshPart.TextureID = meta.TextureId :: string
			end)
		end
		if meta.Material then
			meshPart.Material = meta.Material
		end
		if meta.Color then
			meshPart.Color = meta.Color
		end
	end
end

function VFXAssets.GetMeshId(meshName: string): string?
	return (VFXAssets.Meshes :: { [string]: string })[meshName]
end

local function isValidMeshTemplate(inst: Instance?): MeshPart?
	if inst and inst:IsA("MeshPart") and inst.MeshId ~= "" and inst.MeshSize.Magnitude > 0.01 then
		return inst
	end
	return nil
end

function VFXAssets.GetMeshTemplate(meshName: string): MeshPart?
	if string.find(meshName, "__", 1, true) then
		local skillInfo = VFXAssets.GetSkillMeshInfoByName(meshName)
		if skillInfo then
			return skillInfo.Template
		end
	end
	local resolvedName = VFXAssets.ResolveMeshKey(meshName)
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local vfxMeshes = if assetsFolder then assetsFolder:FindFirstChild("VFXMeshes") else nil
	if vfxMeshes then
		local tmpl = isValidMeshTemplate(vfxMeshes:FindFirstChild(resolvedName))
		if tmpl then
			return tmpl
		end
	end
	return fallbackMeshCache[resolvedName]
end

local function createMeshFromIdAsync(meshName: string): MeshPart?
	local meshId = VFXAssets.GetMeshId(meshName)
	if not meshId then
		return nil
	end
	local ok, created = pcall(function()
		local contentObj = Content.fromUri(meshId)
		return AssetService:CreateMeshPartAsync(contentObj)
	end)
	if ok and created and created:IsA("MeshPart") then
		normalizeMeshTemplate(created, meshName)
		return created
	end
	return nil
end

local function createFallbackMeshViaAsync(meshName: string): MeshPart?
	if fallbackMeshCache[meshName] then
		return fallbackMeshCache[meshName]
	end
	local created = createMeshFromIdAsync(meshName)
	if created then
		fallbackMeshCache[meshName] = created
		return created
	end
	return nil
end

function VFXAssets.EnsureReplicatedTemplatesAsync()
	VFXAssets.ReplicateSkillHandoffTemplates()
	local vfxMeshes = getOrCreateVFXMeshesFolder()

	for meshName, _ in pairs(VFXAssets.Meshes :: { [string]: string }) do
		local existing = vfxMeshes:FindFirstChild(meshName)
		if not isValidMeshTemplate(existing) then
			local created = createMeshFromIdAsync(meshName)
			if created then
				local raceCheck = vfxMeshes:FindFirstChild(meshName)
				if not isValidMeshTemplate(raceCheck) then
					if raceCheck then
						raceCheck:Destroy()
					end
					created.Parent = vfxMeshes
				else
					created:Destroy()
				end
			end
		end
	end
end

function VFXAssets.WarmupMeshesAsync()
	if RunService:IsClient() and RunService:IsRunning() then
		local assetsFolder = ReplicatedStorage:WaitForChild("Assets", 3)
		local vfxMeshes = if assetsFolder then assetsFolder:WaitForChild("VFXMeshes", 3) else nil
		if vfxMeshes then
			vfxMeshes:WaitForChild(SKILL_HANDOFF_FOLDER, 3)
		end
	end
	ensureSkillMeshIndex(true)
	for meshName, _ in pairs(VFXAssets.Meshes :: { [string]: string }) do
		if not VFXAssets.GetMeshTemplate(meshName) then
			createFallbackMeshViaAsync(meshName)
		end
	end
end

function VFXAssets.CreateMeshPart(
	meshName: string,
	parent: Instance?,
	size: Vector3?,
	cf: CFrame?,
	color: Color3?,
	material: Enum.Material?,
	transparency: number?,
	allowYield: boolean?
): MeshPart?
	local resolvedName = VFXAssets.ResolveMeshKey(meshName)
	local tmpl = VFXAssets.GetMeshTemplate(resolvedName)
	if not tmpl then
		if allowYield == true then
			tmpl = createFallbackMeshViaAsync(resolvedName)
		else
			task.spawn(createFallbackMeshViaAsync, resolvedName)
			return nil
		end
	end
	if not tmpl then
		return nil
	end
	local clone = tmpl:Clone()
	clone.Name = meshName
	clone.Anchored = true
	clone.CanCollide = false
	clone.CanTouch = false
	clone.CanQuery = false
	clone.CastShadow = false
	clone.Massless = true
	if size then
		clone.Size = size
	end
	if cf then
		clone.CFrame = cf
	end
	if color then
		clone.Color = color
	end
	if material then
		clone.Material = material
	end
	if transparency ~= nil then
		clone.Transparency = transparency
	end
	if parent then
		clone.Parent = parent
	end
	return clone
end

VFXAssets.AnvilClinkSoundIds = {
	"rbxassetid://9113133643",
	"rbxassetid://9125361455",
	"rbxassetid://94770719520666",
}

return VFXAssets
