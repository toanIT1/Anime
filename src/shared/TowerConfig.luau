--!strict

-- Data-Driven Infinite Tower Configuration (v1.0: Floors 1-50, extensible 51+ via FloorBrackets)
-- Core design:
--   * Solo (3-5 units) & Co-op 2P (2-3 units each, enemy HP x2)
--   * 8x6 Tactical Grid with wall obstacles + 4 AI Roles (Tank / Fighter / Ranged / Assassin)
--   * Prep Phase -> 100% Auto Combat (x1 / x2 speed), 60s normal / 90s boss + 15s Sudden Death
--   * Full 100% HP heal after every floor
--   * Fixed milestones: %30 = MegaBoss + SuperChest, %10 = Boss, %15 = Chest
--   * Random floors: 58% Combat / 22% MysteryEvent / 12% Treasure / 8% HiddenBoss
--   * Checkpoints every 10 floors (1, 11, 21, 31, 41) + Compensation Buff Picks
--   * Roguelike Buff pick (1 of 3) every 5 floors (max 8 slots; upgrade or replace when full)

local TowerConfig = {}

export type CombatRole = "Tank" | "Fighter" | "Ranged" | "Assassin"
export type TowerRoomType = "Combat" | "Boss" | "MegaBoss" | "Treasure" | "MysteryEvent" | "HiddenBoss"

export type MonsterDropEntry = {
	ItemId: string,
	Chance: number,
	MinQty: number,
	MaxQty: number,
}

export type TowerMonsterDef = {
	Id: string,
	Name: string,
	Role: CombatRole,
	IsBoss: boolean,
	IsMegaBoss: boolean?,
	RangeCells: number,
	BaseHP: number,
	BaseDamage: number,
	AttackInterval: number,
	MoveSpeedCells: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
	Scale: number,
	Drops: { MonsterDropEntry },
	TowerCoinReward: number,
	ExpEssenceChance: number?,
}

export type FloorBracketDef = {
	BracketIndex: number,
	MinFloor: number,
	MaxFloor: number,
	ThemeName: string,
	FloorColor: Color3,
	WallColor: Color3,
	RegularMonsters: { string },
	BossMonsterId: string,
	IsMegaBossFloor: boolean?,
	FirstClearBossGems: number,
	BossEvoMaterial: string?,
}

export type GridTemplateDef = {
	Id: string,
	Name: string,
	Cols: number,
	Rows: number,
	Walls: { { number } }, -- { {col, row}, ... } 1-indexed
}

export type RoguelikeBuffDef = {
	Id: string,
	Name: string,
	Description: string,
	StatKey: string,
	ValuePerLevel: number,
	MaxLevel: number,
	AccentColor: Color3,
}

export type MysteryEventChoice = {
	ChoiceId: string,
	Label: string,
	Description: string,
	OutcomeType: "RewardAndDebuff" | "BonusBattle" | "TradeCoinForBuff" | "SafeLeave" | "GambleGem" | "HealAndReward",
	TowerCoinCost: number?,
	TowerCoinReward: number?,
	GemReward: number?,
	ItemRewardId: string?,
	ItemRewardQty: number?,
	GrantRandomBuff: boolean?,
	DebuffFloors: number?,
}

export type MysteryEventDef = {
	Id: string,
	Title: string,
	Description: string,
	Choices: { MysteryEventChoice },
}

export type FloorAffixDef = {
	Id: string,
	Name: string,
	Description: string,
	EnemySpeedMult: number?,
	EnemyDamageMult: number?,
	EnemyShieldPct: number?,
	HealReductionPct: number?,
}

TowerConfig.VersionMaxFloor = 50

TowerConfig.Grid = {
	Cols = 8,
	Rows = 6,
	CellSizeStuds = 6,
	PlayerMaxDeployCol = 2, -- Columns 1..2 are player deploy zone
	EnemyMinSpawnCol = 6,   -- Columns 6..8 are enemy spawn zone
}

TowerConfig.Rules = {
	SoloMinSlots = 3,
	SoloMaxSlots = 5,
	CoopMaxPlayers = 2,
	CoopUnitsPerPlayer = 3,
	CoopEnemyHPMult = 2.0,
	CoopPrepTimeoutSec = 20,
	NormalFloorTimeLimitSec = 60,
	BossFloorTimeLimitSec = 90,
	SuddenDeathThresholdSec = 15,
	SuddenDeathDamageMult = 2.25,
	BuffPickEveryFloors = 5,
	MaxRoguelikeBuffSlots = 8,
	RepeatBossGemRatio = 0.05, -- 1/20 of first clear Gems
	RoomWeights = {
		Combat = 58,
		MysteryEvent = 22,
		Treasure = 12,
		HiddenBoss = 8,
	},
	-- Checkpoint buff compensation picks when starting at floor > 1
	CheckpointBuffPicks = {
		[1] = 0,
		[11] = 2,
		[21] = 3,
		[31] = 4,
		[41] = 5,
	} :: { [number]: number },
	-- Squad slot unlocks by highest cleared floor
	SquadSlotsByClearedFloor = {
		{ MinClearedFloor = 0, Slots = 3 },
		{ MinClearedFloor = 10, Slots = 4 },
		{ MinClearedFloor = 25, Slots = 5 },
	},
}

-- 24 Classic RPG Monsters & Bosses (Floors 1-50)
TowerConfig.Monsters = {
	-- ===== BRACKET 1: FLOORS 1-10 =====
	RPG_Slime = {
		Id = "RPG_Slime", Name = "Slime", Role = "Tank", IsBoss = false,
		RangeCells = 1, BaseHP = 240, BaseDamage = 14, AttackInterval = 1.25, MoveSpeedCells = 1.4,
		PrimaryColor = Color3.fromRGB(72, 214, 128), AccentColor = Color3.fromRGB(168, 255, 198), Scale = 0.85,
		TowerCoinReward = 25,
		Drops = { { ItemId = "SlimeGel", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_GoblinScout = {
		Id = "RPG_GoblinScout", Name = "Goblin Scout", Role = "Fighter", IsBoss = false,
		RangeCells = 1, BaseHP = 155, BaseDamage = 22, AttackInterval = 0.95, MoveSpeedCells = 2.2,
		PrimaryColor = Color3.fromRGB(92, 162, 68), AccentColor = Color3.fromRGB(148, 102, 54), Scale = 0.82,
		TowerCoinReward = 30,
		Drops = {
			{ ItemId = "GoblinEar", Chance = 0.80, MinQty = 1, MaxQty = 2 },
			{ ItemId = "BrokenDagger", Chance = 0.35, MinQty = 1, MaxQty = 1 },
		},
	},
	RPG_GoblinArcher = {
		Id = "RPG_GoblinArcher", Name = "Goblin Archer", Role = "Ranged", IsBoss = false,
		RangeCells = 4, BaseHP = 125, BaseDamage = 24, AttackInterval = 1.15, MoveSpeedCells = 1.9,
		PrimaryColor = Color3.fromRGB(84, 152, 64), AccentColor = Color3.fromRGB(214, 168, 82), Scale = 0.82,
		TowerCoinReward = 35,
		Drops = {
			{ ItemId = "GoblinEar", Chance = 0.70, MinQty = 1, MaxQty = 2 },
			{ ItemId = "CrudeArrowhead", Chance = 0.50, MinQty = 1, MaxQty = 2 },
		},
	},
	RPG_SkeletonWarrior = {
		Id = "RPG_SkeletonWarrior", Name = "Skeleton Warrior", Role = "Fighter", IsBoss = false,
		RangeCells = 1, BaseHP = 195, BaseDamage = 26, AttackInterval = 1.05, MoveSpeedCells = 1.8,
		PrimaryColor = Color3.fromRGB(224, 224, 214), AccentColor = Color3.fromRGB(118, 126, 142), Scale = 0.95,
		TowerCoinReward = 40, ExpEssenceChance = 0.25,
		Drops = { { ItemId = "BoneFragment", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_Boss_OrcWarlord = {
		Id = "RPG_Boss_OrcWarlord", Name = "Orc Warlord", Role = "Tank", IsBoss = true,
		RangeCells = 1, BaseHP = 1650, BaseDamage = 64, AttackInterval = 1.20, MoveSpeedCells = 1.6,
		PrimaryColor = Color3.fromRGB(76, 128, 62), AccentColor = Color3.fromRGB(218, 64, 54), Scale = 1.45,
		TowerCoinReward = 260, ExpEssenceChance = 1.0,
		Drops = {
			{ ItemId = "OrcTusk", Chance = 1.0, MinQty = 2, MaxQty = 4 },
			{ ItemId = "SaiyanCore", Chance = 0.85, MinQty = 1, MaxQty = 2 },
			{ ItemId = "IronHammer", Chance = 0.45, MinQty = 1, MaxQty = 1 },
		},
	},

	-- ===== BRACKET 2: FLOORS 11-20 =====
	RPG_OrcRaider = {
		Id = "RPG_OrcRaider", Name = "Orc Raider", Role = "Fighter", IsBoss = false,
		RangeCells = 1, BaseHP = 460, BaseDamage = 58, AttackInterval = 1.05, MoveSpeedCells = 1.9,
		PrimaryColor = Color3.fromRGB(82, 138, 68), AccentColor = Color3.fromRGB(132, 82, 48), Scale = 1.12,
		TowerCoinReward = 65,
		Drops = {
			{ ItemId = "OrcTusk", Chance = 0.80, MinQty = 1, MaxQty = 2 },
			{ ItemId = "CrudeIronScrap", Chance = 0.45, MinQty = 1, MaxQty = 2 },
		},
	},
	RPG_HobgoblinGuard = {
		Id = "RPG_HobgoblinGuard", Name = "Hobgoblin Guard", Role = "Tank", IsBoss = false,
		RangeCells = 1, BaseHP = 640, BaseDamage = 44, AttackInterval = 1.25, MoveSpeedCells = 1.5,
		PrimaryColor = Color3.fromRGB(168, 92, 58), AccentColor = Color3.fromRGB(164, 172, 184), Scale = 1.08,
		TowerCoinReward = 70,
		Drops = {
			{ ItemId = "IronBucklerShard", Chance = 0.75, MinQty = 1, MaxQty = 2 },
			{ ItemId = "IronOre", Chance = 0.40, MinQty = 1, MaxQty = 2 },
		},
	},
	RPG_SkeletonMage = {
		Id = "RPG_SkeletonMage", Name = "Skeleton Mage", Role = "Ranged", IsBoss = false,
		RangeCells = 4, BaseHP = 340, BaseDamage = 68, AttackInterval = 1.20, MoveSpeedCells = 1.7,
		PrimaryColor = Color3.fromRGB(218, 214, 232), AccentColor = Color3.fromRGB(152, 82, 238), Scale = 0.96,
		TowerCoinReward = 75, ExpEssenceChance = 0.35,
		Drops = { { ItemId = "CursedBone", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_GhoulStalker = {
		Id = "RPG_GhoulStalker", Name = "Ghoul Stalker", Role = "Fighter", IsBoss = false,
		RangeCells = 1, BaseHP = 420, BaseDamage = 64, AttackInterval = 0.88, MoveSpeedCells = 2.3,
		PrimaryColor = Color3.fromRGB(112, 128, 108), AccentColor = Color3.fromRGB(186, 54, 72), Scale = 0.95,
		TowerCoinReward = 80,
		Drops = { { ItemId = "GhoulClaw", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_Boss_MinotaurKing = {
		Id = "RPG_Boss_MinotaurKing", Name = "Minotaur King", Role = "Tank", IsBoss = true,
		RangeCells = 1, BaseHP = 5400, BaseDamage = 155, AttackInterval = 1.25, MoveSpeedCells = 1.75,
		PrimaryColor = Color3.fromRGB(118, 66, 44), AccentColor = Color3.fromRGB(245, 192, 68), Scale = 1.55,
		TowerCoinReward = 620, ExpEssenceChance = 1.0,
		Drops = {
			{ ItemId = "MinotaurHorn", Chance = 1.0, MinQty = 2, MaxQty = 4 },
			{ ItemId = "HakiCrystal", Chance = 0.85, MinQty = 1, MaxQty = 2 },
			{ ItemId = "MasterHammer", Chance = 0.35, MinQty = 1, MaxQty = 1 },
		},
	},

	-- ===== BRACKET 3: FLOORS 21-30 =====
	RPG_VampireSpawn = {
		Id = "RPG_VampireSpawn", Name = "Vampire Spawn", Role = "Assassin", IsBoss = false,
		RangeCells = 1, BaseHP = 880, BaseDamage = 148, AttackInterval = 0.85, MoveSpeedCells = 2.6,
		PrimaryColor = Color3.fromRGB(72, 24, 38), AccentColor = Color3.fromRGB(228, 38, 62), Scale = 1.0,
		TowerCoinReward = 135,
		Drops = {
			{ ItemId = "VampireFang", Chance = 0.85, MinQty = 1, MaxQty = 2 },
			{ ItemId = "BloodVial", Chance = 0.45, MinQty = 1, MaxQty = 1 },
		},
	},
	RPG_StoneGargoyle = {
		Id = "RPG_StoneGargoyle", Name = "Stone Gargoyle", Role = "Tank", IsBoss = false,
		RangeCells = 1, BaseHP = 1550, BaseDamage = 102, AttackInterval = 1.30, MoveSpeedCells = 1.5,
		PrimaryColor = Color3.fromRGB(116, 122, 134), AccentColor = Color3.fromRGB(92, 198, 224), Scale = 1.18,
		TowerCoinReward = 140,
		Drops = {
			{ ItemId = "GargoyleWingStone", Chance = 0.80, MinQty = 1, MaxQty = 2 },
			{ ItemId = "MythrilOre", Chance = 0.40, MinQty = 1, MaxQty = 2 },
		},
	},
	RPG_CaveTroll = {
		Id = "RPG_CaveTroll", Name = "Cave Troll", Role = "Tank", IsBoss = false,
		RangeCells = 1, BaseHP = 1720, BaseDamage = 118, AttackInterval = 1.35, MoveSpeedCells = 1.4,
		PrimaryColor = Color3.fromRGB(84, 114, 96), AccentColor = Color3.fromRGB(152, 224, 112), Scale = 1.28,
		TowerCoinReward = 145,
		Drops = { { ItemId = "TrollBlood", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_PhantomWraith = {
		Id = "RPG_PhantomWraith", Name = "Phantom Wraith", Role = "Ranged", IsBoss = false,
		RangeCells = 4, BaseHP = 790, BaseDamage = 156, AttackInterval = 1.10, MoveSpeedCells = 2.2,
		PrimaryColor = Color3.fromRGB(68, 52, 118), AccentColor = Color3.fromRGB(128, 232, 255), Scale = 1.0,
		TowerCoinReward = 150,
		Drops = {
			{ ItemId = "Ectoplasm", Chance = 0.85, MinQty = 1, MaxQty = 2 },
			{ ItemId = "PotentialStone", Chance = 0.12, MinQty = 1, MaxQty = 1 },
		},
	},
	RPG_MegaBoss_VampireLord = {
		Id = "RPG_MegaBoss_VampireLord", Name = "Crimson Vampire Lord", Role = "Assassin", IsBoss = true, IsMegaBoss = true,
		RangeCells = 2, BaseHP = 17500, BaseDamage = 360, AttackInterval = 1.05, MoveSpeedCells = 2.3,
		PrimaryColor = Color3.fromRGB(142, 18, 36), AccentColor = Color3.fromRGB(255, 86, 112), Scale = 1.62,
		TowerCoinReward = 1800, ExpEssenceChance = 1.0,
		Drops = {
			{ ItemId = "LordsBloodGem", Chance = 1.0, MinQty = 2, MaxQty = 4 },
			{ ItemId = "CursedFinger", Chance = 1.0, MinQty = 2, MaxQty = 3 },
			{ ItemId = "MasterHammer", Chance = 0.70, MinQty = 1, MaxQty = 2 },
			{ ItemId = "PotentialStone", Chance = 0.65, MinQty = 1, MaxQty = 2 },
		},
	},

	-- ===== BRACKET 4: FLOORS 31-40 =====
	RPG_DarkKnight = {
		Id = "RPG_DarkKnight", Name = "Dark Knight", Role = "Tank", IsBoss = false,
		RangeCells = 1, BaseHP = 3400, BaseDamage = 265, AttackInterval = 1.15, MoveSpeedCells = 1.75,
		PrimaryColor = Color3.fromRGB(36, 38, 48), AccentColor = Color3.fromRGB(188, 54, 212), Scale = 1.15,
		TowerCoinReward = 260,
		Drops = { { ItemId = "BlackIronPlate", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_ShadowAssassin = {
		Id = "RPG_ShadowAssassin", Name = "Shadow Assassin", Role = "Assassin", IsBoss = false,
		RangeCells = 1, BaseHP = 2150, BaseDamage = 345, AttackInterval = 0.80, MoveSpeedCells = 2.8,
		PrimaryColor = Color3.fromRGB(28, 24, 42), AccentColor = Color3.fromRGB(132, 72, 255), Scale = 0.98,
		TowerCoinReward = 270,
		Drops = { { ItemId = "ShadowEssence", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_SoulLich = {
		Id = "RPG_SoulLich", Name = "Soul Lich", Role = "Ranged", IsBoss = false,
		RangeCells = 5, BaseHP = 1950, BaseDamage = 330, AttackInterval = 1.15, MoveSpeedCells = 1.6,
		PrimaryColor = Color3.fromRGB(64, 34, 96), AccentColor = Color3.fromRGB(98, 255, 192), Scale = 1.05,
		TowerCoinReward = 285, ExpEssenceChance = 0.55,
		Drops = { { ItemId = "LichPhylacteryShard", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_ObsidianGolem = {
		Id = "RPG_ObsidianGolem", Name = "Obsidian Golem", Role = "Tank", IsBoss = false,
		RangeCells = 1, BaseHP = 4400, BaseDamage = 250, AttackInterval = 1.40, MoveSpeedCells = 1.3,
		PrimaryColor = Color3.fromRGB(34, 30, 44), AccentColor = Color3.fromRGB(255, 114, 48), Scale = 1.35,
		TowerCoinReward = 290,
		Drops = {
			{ ItemId = "ObsidianCore", Chance = 0.80, MinQty = 1, MaxQty = 2 },
			{ ItemId = "CelestialOre", Chance = 0.35, MinQty = 1, MaxQty = 2 },
		},
	},
	RPG_Boss_ArchLich = {
		Id = "RPG_Boss_ArchLich", Name = "Arch-Lich Necromancer", Role = "Ranged", IsBoss = true,
		RangeCells = 5, BaseHP = 38500, BaseDamage = 740, AttackInterval = 1.10, MoveSpeedCells = 1.7,
		PrimaryColor = Color3.fromRGB(48, 20, 78), AccentColor = Color3.fromRGB(82, 255, 178), Scale = 1.58,
		TowerCoinReward = 3400, ExpEssenceChance = 1.0,
		Drops = {
			{ ItemId = "AncientGrimoire", Chance = 1.0, MinQty = 2, MaxQty = 4 },
			{ ItemId = "ProtectionHammer", Chance = 0.55, MinQty = 1, MaxQty = 1 },
			{ ItemId = "PotentialStone", Chance = 0.55, MinQty = 1, MaxQty = 2 },
		},
	},

	-- ===== BRACKET 5: FLOORS 41-50 =====
	RPG_Hellhound = {
		Id = "RPG_Hellhound", Name = "Hellhound Cerberus", Role = "Assassin", IsBoss = false,
		RangeCells = 1, BaseHP = 5200, BaseDamage = 690, AttackInterval = 0.78, MoveSpeedCells = 2.9,
		PrimaryColor = Color3.fromRGB(132, 34, 28), AccentColor = Color3.fromRGB(255, 132, 42), Scale = 1.10,
		TowerCoinReward = 480,
		Drops = { { ItemId = "HellfireFang", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_AbyssalDemon = {
		Id = "RPG_AbyssalDemon", Name = "Abyssal Demon", Role = "Fighter", IsBoss = false,
		RangeCells = 1, BaseHP = 7400, BaseDamage = 640, AttackInterval = 1.00, MoveSpeedCells = 2.0,
		PrimaryColor = Color3.fromRGB(98, 22, 34), AccentColor = Color3.fromRGB(255, 62, 86), Scale = 1.25,
		TowerCoinReward = 510,
		Drops = { { ItemId = "DemonHorn", Chance = 0.85, MinQty = 1, MaxQty = 2 } },
	},
	RPG_WyvernRider = {
		Id = "RPG_WyvernRider", Name = "Wyvern Rider", Role = "Ranged", IsBoss = false,
		RangeCells = 5, BaseHP = 6100, BaseDamage = 720, AttackInterval = 1.15, MoveSpeedCells = 2.2,
		PrimaryColor = Color3.fromRGB(152, 46, 38), AccentColor = Color3.fromRGB(255, 198, 72), Scale = 1.22,
		TowerCoinReward = 540,
		Drops = {
			{ ItemId = "WyvernScale", Chance = 0.85, MinQty = 1, MaxQty = 2 },
			{ ItemId = "CelestialOre", Chance = 0.50, MinQty = 1, MaxQty = 2 },
		},
	},
	RPG_Boss_ElderDragon = {
		Id = "RPG_Boss_ElderDragon", Name = "Elder Flame Dragon", Role = "Tank", IsBoss = true, IsMegaBoss = false,
		RangeCells = 3, BaseHP = 95000, BaseDamage = 1480, AttackInterval = 1.15, MoveSpeedCells = 1.8,
		PrimaryColor = Color3.fromRGB(186, 36, 28), AccentColor = Color3.fromRGB(255, 206, 68), Scale = 1.75,
		TowerCoinReward = 7500, ExpEssenceChance = 1.0,
		Drops = {
			{ ItemId = "DragonScale", Chance = 1.0, MinQty = 2, MaxQty = 4 },
			{ ItemId = "DragonHeart", Chance = 1.0, MinQty = 1, MaxQty = 2 },
			{ ItemId = "ProtectionHammer", Chance = 0.80, MinQty = 1, MaxQty = 2 },
			{ ItemId = "PotentialStone", Chance = 0.85, MinQty = 2, MaxQty = 3 },
		},
	},
} :: { [string]: TowerMonsterDef }

-- Data-Driven Floor Brackets (Add 51-60, 61-70... in future updates without touching combat logic)
TowerConfig.FloorBrackets = {
	{
		BracketIndex = 1, MinFloor = 1, MaxFloor = 10,
		ThemeName = "Goblin Catacombs",
		FloorColor = Color3.fromRGB(58, 64, 56), WallColor = Color3.fromRGB(84, 88, 78),
		RegularMonsters = { "RPG_Slime", "RPG_GoblinScout", "RPG_GoblinArcher", "RPG_SkeletonWarrior" },
		BossMonsterId = "RPG_Boss_OrcWarlord",
		FirstClearBossGems = 120,
		BossEvoMaterial = "SaiyanCore",
	},
	{
		BracketIndex = 2, MinFloor = 11, MaxFloor = 20,
		ThemeName = "Orc Fortress & Crypt",
		FloorColor = Color3.fromRGB(72, 58, 52), WallColor = Color3.fromRGB(98, 76, 66),
		RegularMonsters = { "RPG_OrcRaider", "RPG_HobgoblinGuard", "RPG_SkeletonMage", "RPG_GhoulStalker" },
		BossMonsterId = "RPG_Boss_MinotaurKing",
		FirstClearBossGems = 200,
		BossEvoMaterial = "HakiCrystal",
	},
	{
		BracketIndex = 3, MinFloor = 21, MaxFloor = 30,
		ThemeName = "Crimson Vampire Citadel",
		FloorColor = Color3.fromRGB(52, 34, 46), WallColor = Color3.fromRGB(88, 44, 58),
		RegularMonsters = { "RPG_VampireSpawn", "RPG_StoneGargoyle", "RPG_CaveTroll", "RPG_PhantomWraith" },
		BossMonsterId = "RPG_MegaBoss_VampireLord",
		IsMegaBossFloor = true,
		FirstClearBossGems = 450,
		BossEvoMaterial = "CursedFinger",
	},
	{
		BracketIndex = 4, MinFloor = 31, MaxFloor = 40,
		ThemeName = "Necropolis of the Lich",
		FloorColor = Color3.fromRGB(36, 38, 56), WallColor = Color3.fromRGB(58, 54, 86),
		RegularMonsters = { "RPG_DarkKnight", "RPG_ShadowAssassin", "RPG_SoulLich", "RPG_ObsidianGolem" },
		BossMonsterId = "RPG_Boss_ArchLich",
		FirstClearBossGems = 350,
		BossEvoMaterial = "CursedFinger",
	},
	{
		BracketIndex = 5, MinFloor = 41, MaxFloor = 50,
		ThemeName = "Abyssal Dragon Caldera",
		FloorColor = Color3.fromRGB(56, 32, 30), WallColor = Color3.fromRGB(98, 42, 34),
		RegularMonsters = { "RPG_Hellhound", "RPG_AbyssalDemon", "RPG_WyvernRider" },
		BossMonsterId = "RPG_Boss_ElderDragon",
		FirstClearBossGems = 600,
		BossEvoMaterial = "SaiyanCore",
	},
} :: { FloorBracketDef }

-- 8x6 Tactical Grid Templates (Pure Wall Obstacles & Chokepoints)
TowerConfig.GridTemplates = {
	{
		Id = "Chokepoint_Center", Name = "Central Chokepoint", Cols = 8, Rows = 6,
		Walls = { { 4, 1 }, { 4, 2 }, { 4, 5 }, { 4, 6 } },
	},
	{
		Id = "Twin_Lanes", Name = "Twin Corridors", Cols = 8, Rows = 6,
		Walls = { { 4, 3 }, { 4, 4 }, { 5, 3 }, { 5, 4 } },
	},
	{
		Id = "Sniper_Bunker", Name = "Ranger Bastion", Cols = 8, Rows = 6,
		Walls = { { 3, 2 }, { 3, 5 }, { 5, 1 }, { 5, 6 } },
	},
	{
		Id = "Zigzag_Ruins", Name = "Ruined Pillars", Cols = 8, Rows = 6,
		Walls = { { 3, 1 }, { 3, 2 }, { 5, 5 }, { 5, 6 } },
	},
	{
		Id = "Fortress_Gate", Name = "Fortress Gate", Cols = 8, Rows = 6,
		Walls = { { 4, 1 }, { 4, 3 }, { 4, 4 }, { 4, 6 } },
	},
	{
		Id = "Open_Colosseum", Name = "Boss Colosseum", Cols = 8, Rows = 6,
		Walls = { { 3, 1 }, { 3, 6 }, { 6, 1 }, { 6, 6 } },
	},
} :: { GridTemplateDef }

-- Roguelike Buffs (Pick 1 of 3 every 5 floors, max 8 slots)
TowerConfig.RoguelikeBuffs = {
	{ Id = "Buff_AtkPct", Name = "Overwhelming Might", Description = "+18% Squad Attack Damage per stack.", StatKey = "DamagePct", ValuePerLevel = 0.18, MaxLevel = 5, AccentColor = Color3.fromRGB(255, 92, 72) },
	{ Id = "Buff_HpPct", Name = "Iron Bastion", Description = "+22% Squad Max HP per stack.", StatKey = "HPPct", ValuePerLevel = 0.22, MaxLevel = 5, AccentColor = Color3.fromRGB(72, 214, 128) },
	{ Id = "Buff_SpeedPct", Name = "Lightning Tempo", Description = "+15% Attack Speed per stack.", StatKey = "SpeedPct", ValuePerLevel = 0.15, MaxLevel = 5, AccentColor = Color3.fromRGB(82, 198, 255) },
	{ Id = "Buff_CritRate", Name = "Keen Eye", Description = "+12% Crit Rate per stack.", StatKey = "CritRate", ValuePerLevel = 0.12, MaxLevel = 4, AccentColor = Color3.fromRGB(255, 214, 68) },
	{ Id = "Buff_CritDmg", Name = "Executioner Edge", Description = "+30% Crit Damage per stack.", StatKey = "CritDamage", ValuePerLevel = 0.30, MaxLevel = 4, AccentColor = Color3.fromRGB(255, 138, 52) },
	{ Id = "Buff_Lifesteal", Name = "Vampiric Pact", Description = "Heal 8% of damage dealt per stack.", StatKey = "LifestealPct", ValuePerLevel = 0.08, MaxLevel = 4, AccentColor = Color3.fromRGB(224, 48, 86) },
	{ Id = "Buff_StartShield", Name = "Aegis Barrier", Description = "Start each floor with +20% Max HP Shield per stack.", StatKey = "StartShieldPct", ValuePerLevel = 0.20, MaxLevel = 4, AccentColor = Color3.fromRGB(115, 224, 255) },
	{ Id = "Buff_EnergyGain", Name = "Cursed Surge", Description = "+25% Skill Energy charge rate per stack.", StatKey = "EnergyGainPct", ValuePerLevel = 0.25, MaxLevel = 4, AccentColor = Color3.fromRGB(186, 92, 255) },
	{ Id = "Buff_RangedAmp", Name = "Sniper Mastery", Description = "Ranged units deal +25% damage per stack.", StatKey = "RangedDamagePct", ValuePerLevel = 0.25, MaxLevel = 4, AccentColor = Color3.fromRGB(92, 168, 255) },
	{ Id = "Buff_TankThorns", Name = "Spiked Armor", Description = "Tank units reflect 20% damage taken per stack.", StatKey = "TankThornsPct", ValuePerLevel = 0.20, MaxLevel = 4, AccentColor = Color3.fromRGB(168, 178, 192) },
	{ Id = "Buff_AssassinExec", Name = "Shadow Ambush", Description = "Assassin units deal +30% damage to targets below 50% HP.", StatKey = "AssassinExecPct", ValuePerLevel = 0.30, MaxLevel = 4, AccentColor = Color3.fromRGB(142, 68, 224) },
	{ Id = "Buff_BossSlayer", Name = "Giant Slayer", Description = "+25% Damage against Boss & Mega Boss enemies.", StatKey = "BossDamagePct", ValuePerLevel = 0.25, MaxLevel = 4, AccentColor = Color3.fromRGB(255, 192, 56) },
} :: { RoguelikeBuffDef }

TowerConfig.RoguelikeBuffsById = {} :: { [string]: RoguelikeBuffDef }
for _, b in ipairs(TowerConfig.RoguelikeBuffs) do
	TowerConfig.RoguelikeBuffsById[b.Id] = b
end

-- Mystery Events (22% of non-milestone floors)
TowerConfig.MysteryEvents = {
	{
		Id = "Evt_RescueTraveler",
		Title = "Traveler in Danger!",
		Description = "A wounded explorer is cornered by tower monsters. Will you step in to rescue them?",
		Choices = {
			{
				ChoiceId = "RescueFight",
				Label = "Rescue Them (Bonus Battle)",
				Description = "Fight an ambush squad for a guaranteed Roguelike Buff + Gems & TowerCoins.",
				OutcomeType = "BonusBattle",
				TowerCoinReward = 180,
				GemReward = 25,
				GrantRandomBuff = true,
			},
			{
				ChoiceId = "Ignore",
				Label = "Move On Safely",
				Description = "Skip the fight and proceed directly to the next floor.",
				OutcomeType = "SafeLeave",
			},
		},
	},
	{
		Id = "Evt_MysteriousMerchant",
		Title = "Wandering Tower Merchant",
		Description = "A cloaked merchant offers rare relics in exchange for TowerCoins.",
		Choices = {
			{
				ChoiceId = "BuyBuff",
				Label = "Buy Relic Buff (250 TowerCoin)",
				Description = "Spend 250 TowerCoins to gain a random Roguelike Buff immediately.",
				OutcomeType = "TradeCoinForBuff",
				TowerCoinCost = 250,
				GrantRandomBuff = true,
			},
			{
				ChoiceId = "Decline",
				Label = "Leave Politely",
				Description = "Keep your coins and continue climbing.",
				OutcomeType = "SafeLeave",
			},
		},
	},
	{
		Id = "Evt_CursedAltar",
		Title = "Altar of Binding Vow",
		Description = "An ancient altar offers Gems and a Potential Stone in exchange for a temporary curse.",
		Choices = {
			{
				ChoiceId = "AcceptVow",
				Label = "Accept Vow (+30 Gems & PotentialStone)",
				Description = "Enemies gain +15% ATK for the next 2 floors, but you receive 30 Gems + 1 PotentialStone.",
				OutcomeType = "RewardAndDebuff",
				GemReward = 30,
				ItemRewardId = "PotentialStone",
				ItemRewardQty = 1,
				DebuffFloors = 2,
			},
			{
				ChoiceId = "RefuseVow",
				Label = "Walk Away",
				Description = "Avoid the curse and advance to the next floor.",
				OutcomeType = "SafeLeave",
			},
		},
	},
	{
		Id = "Evt_ForgottenAnvil",
		Title = "Abandoned Blacksmith Anvil",
		Description = "You discover a glowing forge tucked inside a hidden chamber.",
		Choices = {
			{
				ChoiceId = "TakeHammer",
				Label = "Claim Forge Hammer",
				Description = "Receive 1 Iron Hammer and 150 TowerCoins.",
				OutcomeType = "HealAndReward",
				TowerCoinReward = 150,
				ItemRewardId = "IronHammer",
				ItemRewardQty = 1,
			},
			{
				ChoiceId = "TakeRoll",
				Label = "Take Buff Reroll Scroll",
				Description = "Receive 1 Buff Reroll Scroll for future 5-floor milestones.",
				OutcomeType = "HealAndReward",
				ItemRewardId = "BuffRerollScroll",
				ItemRewardQty = 1,
			},
		},
	},
} :: { MysteryEventDef }

-- Floor Affixes (Active from Floor 31+)
TowerConfig.FloorAffixes = {
	{ Id = "Affix_Frenzy", Name = "Blood Frenzy", Description = "Enemies attack 15% faster.", EnemySpeedMult = 1.15 },
	{ Id = "Affix_Bulwark", Name = "Stone Bulwark", Description = "Enemies start with a 15% Max HP shield.", EnemyShieldPct = 0.15 },
	{ Id = "Affix_Grievous", Name = "Grievous Curse", Description = "Squad healing & lifesteal reduced by 30%.", HealReductionPct = 0.30 },
	{ Id = "Affix_Brutal", Name = "Brutal Might", Description = "Enemies deal 15% increased damage.", EnemyDamageMult = 1.15 },
} :: { FloorAffixDef }

-- Helper: Get bracket for a given floor (1-50 in v1.0)
function TowerConfig.GetBracketForFloor(floor: number): FloorBracketDef
	local clamped = math.clamp(math.floor(floor), 1, TowerConfig.VersionMaxFloor)
	for _, bracket in ipairs(TowerConfig.FloorBrackets) do
		if clamped >= bracket.MinFloor and clamped <= bracket.MaxFloor then
			return bracket
		end
	end
	return TowerConfig.FloorBrackets[#TowerConfig.FloorBrackets]
end

-- Helper: Determine room type for a floor using milestone priority
function TowerConfig.ResolveRoomType(floor: number, rng: Random): TowerRoomType
	local f = math.max(1, math.floor(floor))
	if f % 30 == 0 then
		return "MegaBoss"
	elseif f % 10 == 0 then
		return "Boss"
	elseif f % 15 == 0 then
		return "Treasure"
	end

	local w = TowerConfig.Rules.RoomWeights
	local total = w.Combat + w.MysteryEvent + w.Treasure + w.HiddenBoss
	local roll = rng:NextNumber(0, total)
	if roll < w.Combat then
		return "Combat"
	elseif roll < w.Combat + w.MysteryEvent then
		return "MysteryEvent"
	elseif roll < w.Combat + w.MysteryEvent + w.Treasure then
		return "Treasure"
	else
		return "HiddenBoss"
	end
end

-- Helper: Smooth floor stat multiplier (gentle early, steeper after floor 30)
function TowerConfig.GetFloorScalingMultipliers(floor: number): (number, number)
	local f = math.max(1, math.floor(floor))
	local bracket = TowerConfig.GetBracketForFloor(f)
	local localStep = f - bracket.MinFloor -- 0..9 within bracket
	local hpScale = 1 + localStep * 0.10 + (if f > 30 then (f - 30) * 0.03 else 0)
	local dmgScale = 1 + localStep * 0.07 + (if f > 30 then (f - 30) * 0.02 else 0)
	return hpScale, dmgScale
end

return TowerConfig
