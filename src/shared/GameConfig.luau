--!strict

local Types = require(script.Parent.Types)

local GameConfig = {}

GameConfig.ServerLimits = {
	MaxPlayers = 12,
	MaxClicksPerSecond = 5,
	DefaultUnitBagCapacity = 150,
	DefaultEquipBagCapacity = 100,
	DefaultSquadSlots = 3,
	MaxTowerSquadSlots = 5,
	GamepassExtraSquadSlots = 2,
	MaxSquadPresets = 5,
	MaxUnitLevel = 50,
	MaxUnitStars = 5,
	MaxEnhanceLevel = 10,
	BossRespawnSeconds = 10,
	OreRespawnSeconds = 10,
	OpenWorldReviveSeconds = 15,
	DungeonReviveSeconds = 30,
	TrialDurationSeconds = 1500, -- 25 minutes
	RaidDurationSeconds = 600,   -- 10 minutes
	DailyBPlusResetLimit = 5,
	DailyBPlusResetRobux = 2000,
	LeaderboardSyncIntervalSeconds = 90,
	AutosaveIntervalSeconds = 120,
}

GameConfig.Worlds = {
	Lobby = {
		Id = "Lobby" :: Types.WorldId,
		DisplayName = "Multiverse Lobby",
		UnlockGold = 0,
		Order = 0,
		SpawnPosition = Vector3.new(0, 5, 126),
		Color = Color3.fromRGB(48, 56, 78),
	},
	DragonBall = {
		Id = "DragonBall" :: Types.WorldId,
		DisplayName = "Dragon Planet",
		UnlockGold = 0,
		Order = 1,
		SpawnPosition = Vector3.new(1580, 5, 0),
		EggPosition = Vector3.new(1625, 5, -52),
		BossPosition = Vector3.new(2480, 61, 0),
		MobZones = {
			Vector3.new(1860, 21, 195),
			Vector3.new(1960, 21, -210),
			Vector3.new(2190, 39, 135),
		},
		RegularEnemy = {
			EnemyId = "DB_FriezaSoldier",
			Name = "Frieza Scout",
			MaxHP = 180,
			Damage = 14,
			GoldReward = 45,
			ExpReward = 35,
			RespawnSeconds = 4,
			CountPerZone = 4,
			Color = Color3.fromRGB(162, 114, 214),
		},
		Boss = {
			EnemyId = "Boss_Frieza_Final",
			Name = "Frieza Final Form",
			MaxHP = 5500,
			Damage = 65,
			GoldReward = 1400,
			ExpReward = 450,
			RespawnSeconds = 10,
			DropMaterial = "SaiyanCore",
			DropChance = 0.65,
			DropMin = 1,
			DropMax = 2,
			Color = Color3.fromRGB(190, 120, 255),
		},
		IndexCompletionBonus = {
			DamagePct = 0.12,
			HPPct = 0.10,
			RewardGems = 250,
			RewardGold = 25000,
		},
		Color = Color3.fromRGB(88, 178, 112),
	},
	OnePiece = {
		Id = "OnePiece" :: Types.WorldId,
		DisplayName = "Grand Seas",
		UnlockGold = 250000,
		Order = 2,
		SpawnPosition = Vector3.new(4200, 5, 0),
		EggPosition = Vector3.new(4218, 5, -18),
		BossPosition = Vector3.new(4345, 5, 0),
		MobZones = {
			Vector3.new(4255, 5, -28),
			Vector3.new(4285, 5, 24),
			Vector3.new(4312, 5, -18),
		},
		RegularEnemy = {
			EnemyId = "OP_PirateOfficer",
			Name = "Donquixote Officer",
			MaxHP = 4200,
			Damage = 95,
			GoldReward = 850,
			ExpReward = 260,
			RespawnSeconds = 4,
			CountPerZone = 4,
			Color = Color3.fromRGB(230, 118, 86),
		},
		Boss = {
			EnemyId = "Boss_Doflamingo_Awakened",
			Name = "Doflamingo Awakened",
			MaxHP = 125000,
			Damage = 320,
			GoldReward = 26000,
			ExpReward = 4200,
			RespawnSeconds = 10,
			DropMaterial = "HakiCrystal",
			DropChance = 0.65,
			DropMin = 1,
			DropMax = 2,
			Color = Color3.fromRGB(255, 102, 168),
		},
		IndexCompletionBonus = {
			DamagePct = 0.18,
			HPPct = 0.15,
			RewardGems = 500,
			RewardGold = 180000,
		},
		Color = Color3.fromRGB(64, 152, 224),
	},
	JujutsuKaisen = {
		Id = "JujutsuKaisen" :: Types.WorldId,
		DisplayName = "Cursed Tokyo",
		UnlockGold = 5000000,
		Order = 3,
		SpawnPosition = Vector3.new(5100, 5, 0),
		EggPosition = Vector3.new(5118, 5, -18),
		BossPosition = Vector3.new(5245, 5, 0),
		MobZones = {
			Vector3.new(5155, 5, -28),
			Vector3.new(5185, 5, 24),
			Vector3.new(5212, 5, -18),
		},
		RegularEnemy = {
			EnemyId = "JJK_CursedSpirit",
			Name = "Grade-1 Curse",
			MaxHP = 65000,
			Damage = 480,
			GoldReward = 14500,
			ExpReward = 1900,
			RespawnSeconds = 4,
			CountPerZone = 4,
			Color = Color3.fromRGB(115, 76, 156),
		},
		Boss = {
			EnemyId = "Boss_Mahoraga_General",
			Name = "Eight-Handled Mahoraga",
			MaxHP = 1950000,
			Damage = 1450,
			GoldReward = 420000,
			ExpReward = 28000,
			RespawnSeconds = 10,
			DropMaterial = "CursedFinger",
			DropChance = 0.65,
			DropMin = 1,
			DropMax = 2,
			Color = Color3.fromRGB(232, 222, 178),
		},
		IndexCompletionBonus = {
			DamagePct = 0.25,
			HPPct = 0.20,
			RewardGems = 1000,
			RewardGold = 1200000,
		},
		Color = Color3.fromRGB(116, 62, 128),
	},
	MiningZone = {
		Id = "MiningZone" :: Types.WorldId,
		DisplayName = "Crystal Mine",
		UnlockGold = 0,
		Order = 4,
		SpawnPosition = Vector3.new(0, 5, 1350),
		Color = Color3.fromRGB(110, 96, 82),
	},
}

GameConfig.WorldOrder = { "Lobby", "DragonBall", "OnePiece", "JujutsuKaisen", "MiningZone" } :: { Types.WorldId }

GameConfig.DungeonArenas = {
	Trial = Vector3.new(-1400, 5, 0),
	Raid = Vector3.new(-1400, 5, 1400),
}

local function makeUnit(def: Types.UnitDefinition): Types.UnitDefinition
	return def
end

-- 27 Base Units + 15 Evolved Units + 3 World Craft Units = 45 Definitions
local unitList: { Types.UnitDefinition } = {
	-- ================= MAP 1: DRAGON BALL =================
	makeUnit({
		Id = "DB_Krillin", Name = "Krillin", WorldId = "DragonBall", CharacterKey = "DB_Krillin",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 140, BaseDamage = 24, BaseSpeed = 16, CritRate = 0.05, CritDamage = 1.5,
		SkillName = "Destructo Disc", SkillTarget = "Single", SkillMultiplier = 2.20, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Focused Ki", PassiveType = "CritRate", PassiveValue = 0.03,
		PrimaryColor = Color3.fromRGB(235, 118, 42), AccentColor = Color3.fromRGB(255, 224, 120),
	}),
	makeUnit({
		Id = "DB_Yamcha", Name = "Master Roshi", WorldId = "DragonBall", CharacterKey = "DB_Yamcha",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 135, BaseDamage = 26, BaseSpeed = 17, CritRate = 0.06, CritDamage = 1.5,
		SkillName = "Evil Containment Wave", SkillTarget = "Single", SkillMultiplier = 2.30, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Desert Agility", PassiveType = "SpeedPct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(224, 102, 52), AccentColor = Color3.fromRGB(64, 98, 178),
	}),
	makeUnit({
		Id = "DB_Tien", Name = "Tien Shinhan", WorldId = "DragonBall", CharacterKey = "DB_Tien",
		Rarity = "Uncommon", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 185, BaseDamage = 34, BaseSpeed = 16, CritRate = 0.06, CritDamage = 1.5,
		SkillName = "Tri-Beam", SkillTarget = "AoE", SkillMultiplier = 1.90, SkillAoERadius = 22,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Third Eye", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(64, 152, 92), AccentColor = Color3.fromRGB(240, 212, 110),
	}),
	makeUnit({
		Id = "DB_Piccolo", Name = "Piccolo", WorldId = "DragonBall", CharacterKey = "DB_Piccolo",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 260, BaseDamage = 52, BaseSpeed = 17, CritRate = 0.08, CritDamage = 1.55,
		SkillName = "Special Beam Cannon", SkillTarget = "Single", SkillMultiplier = 3.10, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Namekian Regen", PassiveType = "HPPct", PassiveValue = 0.08,
		PrimaryColor = Color3.fromRGB(92, 186, 98), AccentColor = Color3.fromRGB(142, 82, 188),
	}),
	makeUnit({
		Id = "DB_Gohan", Name = "Son Gohan", WorldId = "DragonBall", CharacterKey = "DB_Gohan",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "DB_Gohan_Evo", EvolutionMaterial = "SaiyanCore", EvolutionMaterialCount = 5, EvolutionGoldCost = 35000,
		BaseHP = 360, BaseDamage = 78, BaseSpeed = 18, CritRate = 0.10, CritDamage = 1.60,
		SkillName = "Father-Son Kamehameha", SkillTarget = "AoE", SkillMultiplier = 2.80, SkillAoERadius = 26,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Hidden Potential", PassiveType = "DamagePct", PassiveValue = 0.08,
		PrimaryColor = Color3.fromRGB(122, 74, 190), AccentColor = Color3.fromRGB(255, 224, 96),
	}),
	makeUnit({
		Id = "DB_Gohan_Evo", Name = "Gohan (Beast)", WorldId = "DragonBall", CharacterKey = "DB_Gohan",
		Rarity = "Epic", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 620, BaseDamage = 142, BaseSpeed = 20, CritRate = 0.14, CritDamage = 1.75,
		SkillName = "Special Beast Cannon", SkillTarget = "AoE", SkillMultiplier = 4.20, SkillAoERadius = 30,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Awakened Wrath", PassiveType = "DamagePct", PassiveValue = 0.14,
		PrimaryColor = Color3.fromRGB(220, 226, 238), AccentColor = Color3.fromRGB(225, 58, 92),
	}),
	makeUnit({
		Id = "DB_Trunks", Name = "Trunks", WorldId = "DragonBall", CharacterKey = "DB_Trunks",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "DB_Trunks_Evo", EvolutionMaterial = "SaiyanCore", EvolutionMaterialCount = 5, EvolutionGoldCost = 35000,
		BaseHP = 340, BaseDamage = 86, BaseSpeed = 19, CritRate = 0.12, CritDamage = 1.65,
		SkillName = "Burning Attack", SkillTarget = "Single", SkillMultiplier = 3.60, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Sword Mastery", PassiveType = "CritRate", PassiveValue = 0.06,
		PrimaryColor = Color3.fromRGB(78, 128, 214), AccentColor = Color3.fromRGB(186, 152, 238),
	}),
	makeUnit({
		Id = "DB_Trunks_Evo", Name = "Trunks (SSJ Rage)", WorldId = "DragonBall", CharacterKey = "DB_Trunks",
		Rarity = "Epic", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 590, BaseDamage = 158, BaseSpeed = 21, CritRate = 0.16, CritDamage = 1.80,
		SkillName = "Sword of Hope", SkillTarget = "Single", SkillMultiplier = 5.40, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Hope Edge", PassiveType = "CritRate", PassiveValue = 0.10,
		PrimaryColor = Color3.fromRGB(98, 162, 245), AccentColor = Color3.fromRGB(255, 232, 92),
	}),
	makeUnit({
		Id = "DB_Vegeta", Name = "Vegeta", WorldId = "DragonBall", CharacterKey = "DB_Vegeta",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "DB_Vegeta_Evo", EvolutionMaterial = "SaiyanCore", EvolutionMaterialCount = 10, EvolutionGoldCost = 90000,
		BaseHP = 620, BaseDamage = 155, BaseSpeed = 20, CritRate = 0.14, CritDamage = 1.70,
		SkillName = "Final Flash", SkillTarget = "AoE", SkillMultiplier = 3.80, SkillAoERadius = 28,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Saiyan Pride", PassiveType = "DamagePct", PassiveValue = 0.12,
		PrimaryColor = Color3.fromRGB(48, 86, 188), AccentColor = Color3.fromRGB(255, 214, 72),
	}),
	makeUnit({
		Id = "DB_Vegeta_Evo", Name = "Vegeta (Ultra Ego)", WorldId = "DragonBall", CharacterKey = "DB_Vegeta",
		Rarity = "Legendary", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 1100, BaseDamage = 290, BaseSpeed = 22, CritRate = 0.18, CritDamage = 1.85,
		SkillName = "Hakai Final Flash", SkillTarget = "AoE", SkillMultiplier = 5.70, SkillAoERadius = 34,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "God of Destruction Aura", PassiveType = "DamagePct", PassiveValue = 0.20,
		PrimaryColor = Color3.fromRGB(142, 62, 206), AccentColor = Color3.fromRGB(255, 198, 72),
	}),
	makeUnit({
		Id = "DB_Goku", Name = "Son Goku", WorldId = "DragonBall", CharacterKey = "DB_Goku",
		Rarity = "Mythical", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "DB_Goku_Evo", EvolutionMaterial = "SaiyanCore", EvolutionMaterialCount = 18, EvolutionGoldCost = 220000,
		BaseHP = 1150, BaseDamage = 320, BaseSpeed = 22, CritRate = 0.16, CritDamage = 1.80,
		SkillName = "Kamehameha", SkillTarget = "AoE", SkillMultiplier = 5.20, SkillAoERadius = 34, SkillDuration = 4.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Limit Breaker", PassiveType = "DamagePct", PassiveValue = 0.16,
		PrimaryColor = Color3.fromRGB(238, 114, 38), AccentColor = Color3.fromRGB(82, 182, 255),
	}),
	makeUnit({
		Id = "DB_Goku_Evo", Name = "Goku (True Ultra Instinct)", WorldId = "DragonBall", CharacterKey = "DB_Goku",
		Rarity = "Mythical", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 2150, BaseDamage = 610, BaseSpeed = 25, CritRate = 0.22, CritDamage = 2.00,
		SkillName = "Divine Kamehameha", SkillTarget = "AoE", SkillMultiplier = 7.60, SkillAoERadius = 40,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Autonomous Reflex", PassiveType = "DamagePct", PassiveValue = 0.26,
		PrimaryColor = Color3.fromRGB(218, 228, 245), AccentColor = Color3.fromRGB(115, 206, 255),
	}),
	makeUnit({
		Id = "DB_Broly", Name = "Broly", WorldId = "DragonBall", CharacterKey = "DB_Broly",
		Rarity = "Secret", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "DB_Broly_Evo", EvolutionMaterial = "SaiyanCore", EvolutionMaterialCount = 30, EvolutionGoldCost = 550000,
		BaseHP = 2200, BaseDamage = 590, BaseSpeed = 21, CritRate = 0.18, CritDamage = 1.90,
		SkillName = "Omega Blaster", SkillTarget = "AoE", SkillMultiplier = 7.50, SkillAoERadius = 38,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Legendary Berserker", PassiveType = "DamagePct", PassiveValue = 0.22,
		PrimaryColor = Color3.fromRGB(68, 212, 92), AccentColor = Color3.fromRGB(180, 255, 118),
	}),
	makeUnit({
		Id = "DB_Broly_Evo", Name = "Broly (Full Power LSSJ)", WorldId = "DragonBall", CharacterKey = "DB_Broly",
		Rarity = "Secret", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 4200, BaseDamage = 1140, BaseSpeed = 24, CritRate = 0.24, CritDamage = 2.15,
		SkillName = "Gigantic Roar", SkillTarget = "AoE", SkillMultiplier = 10.80, SkillAoERadius = 44,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Infinite Rage", PassiveType = "DamagePct", PassiveValue = 0.34,
		PrimaryColor = Color3.fromRGB(52, 238, 108), AccentColor = Color3.fromRGB(245, 255, 138),
	}),

	-- ================= MAP 2: ONE PIECE =================
	makeUnit({
		Id = "OP_Usopp", Name = "Usopp", WorldId = "OnePiece", CharacterKey = "OP_Usopp",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 320, BaseDamage = 62, BaseSpeed = 17, CritRate = 0.08, CritDamage = 1.55,
		SkillName = "Fire Bird Star", SkillTarget = "Single", SkillMultiplier = 2.30, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Sniper Sight", PassiveType = "CritRate", PassiveValue = 0.04,
		PrimaryColor = Color3.fromRGB(146, 118, 72), AccentColor = Color3.fromRGB(255, 168, 52),
	}),
	makeUnit({
		Id = "OP_Chopper", Name = "Tony Tony Chopper", WorldId = "OnePiece", CharacterKey = "OP_Chopper",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 380, BaseDamage = 55, BaseSpeed = 17, CritRate = 0.05, CritDamage = 1.50,
		SkillName = "Rumble Guard Heal", SkillTarget = "AoE", SkillMultiplier = 1.60, SkillAoERadius = 24,
		SkillHealPercent = 0.08, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Ship Doctor", PassiveType = "HPPct", PassiveValue = 0.08,
		PrimaryColor = Color3.fromRGB(238, 124, 166), AccentColor = Color3.fromRGB(110, 198, 255),
	}),
	makeUnit({
		Id = "OP_Nami", Name = "Nami", WorldId = "OnePiece", CharacterKey = "OP_Nami",
		Rarity = "Uncommon", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 450, BaseDamage = 88, BaseSpeed = 18, CritRate = 0.08, CritDamage = 1.55,
		SkillName = "Zeus Thunder Tempo", SkillTarget = "AoE", SkillMultiplier = 2.10, SkillAoERadius = 25,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Navigator Gold", PassiveType = "GoldPct", PassiveValue = 0.08,
		PrimaryColor = Color3.fromRGB(245, 138, 56), AccentColor = Color3.fromRGB(255, 232, 92),
	}),
	makeUnit({
		Id = "OP_Sanji", Name = "Vinsmoke Sanji", WorldId = "OnePiece", CharacterKey = "OP_Sanji",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 640, BaseDamage = 138, BaseSpeed = 20, CritRate = 0.10, CritDamage = 1.65,
		SkillName = "Ifrit Jambe", SkillTarget = "Single", SkillMultiplier = 3.30, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Sky Walk", PassiveType = "SpeedPct", PassiveValue = 0.08,
		PrimaryColor = Color3.fromRGB(38, 44, 62), AccentColor = Color3.fromRGB(82, 186, 255),
	}),
	makeUnit({
		Id = "OP_Law", Name = "Trafalgar Law", WorldId = "OnePiece", CharacterKey = "OP_Law",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "OP_Law_Evo", EvolutionMaterial = "HakiCrystal", EvolutionMaterialCount = 5, EvolutionGoldCost = 140000,
		BaseHP = 880, BaseDamage = 195, BaseSpeed = 19, CritRate = 0.12, CritDamage = 1.70,
		SkillName = "Room: Gamma Knife", SkillTarget = "AoE", SkillMultiplier = 3.10, SkillAoERadius = 28,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Ope-Ope Precision", PassiveType = "CritDamage", PassiveValue = 0.12,
		PrimaryColor = Color3.fromRGB(228, 198, 64), AccentColor = Color3.fromRGB(92, 224, 245),
	}),
	makeUnit({
		Id = "OP_Law_Evo", Name = "Law (K-Room Awakened)", WorldId = "OnePiece", CharacterKey = "OP_Law",
		Rarity = "Epic", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 1580, BaseDamage = 365, BaseSpeed = 21, CritRate = 0.16, CritDamage = 1.85,
		SkillName = "Puncture Wille", SkillTarget = "AoE", SkillMultiplier = 4.65, SkillAoERadius = 32,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Surgical Rupture", PassiveType = "CritDamage", PassiveValue = 0.20,
		PrimaryColor = Color3.fromRGB(240, 212, 72), AccentColor = Color3.fromRGB(115, 245, 255),
	}),
	makeUnit({
		Id = "OP_Zoro", Name = "Roronoa Zoro", WorldId = "OnePiece", CharacterKey = "OP_Zoro",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "OP_Zoro_Evo", EvolutionMaterial = "HakiCrystal", EvolutionMaterialCount = 5, EvolutionGoldCost = 140000,
		BaseHP = 920, BaseDamage = 215, BaseSpeed = 20, CritRate = 0.14, CritDamage = 1.75,
		SkillName = "Three Thousand Worlds", SkillTarget = "AoE", SkillMultiplier = 3.40, SkillAoERadius = 27,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Enma Slash", PassiveType = "DamagePct", PassiveValue = 0.10,
		PrimaryColor = Color3.fromRGB(54, 178, 86), AccentColor = Color3.fromRGB(154, 72, 212),
	}),
	makeUnit({
		Id = "OP_Zoro_Evo", Name = "Zoro (King of Hell)", WorldId = "OnePiece", CharacterKey = "OP_Zoro",
		Rarity = "Epic", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 1660, BaseDamage = 410, BaseSpeed = 22, CritRate = 0.18, CritDamage = 1.90,
		SkillName = "Dragon Damnation", SkillTarget = "AoE", SkillMultiplier = 5.10, SkillAoERadius = 32,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Conqueror Coating", PassiveType = "DamagePct", PassiveValue = 0.18,
		PrimaryColor = Color3.fromRGB(48, 218, 98), AccentColor = Color3.fromRGB(186, 82, 245),
	}),
	makeUnit({
		Id = "OP_Shanks", Name = "Shanks", WorldId = "OnePiece", CharacterKey = "OP_Shanks",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "OP_Shanks_Evo", EvolutionMaterial = "HakiCrystal", EvolutionMaterialCount = 10, EvolutionGoldCost = 360000,
		BaseHP = 1520, BaseDamage = 410, BaseSpeed = 22, CritRate = 0.16, CritDamage = 1.80,
		SkillName = "Divine Departure", SkillTarget = "AoE", SkillMultiplier = 4.40, SkillAoERadius = 32,
		SkillHealPercent = nil, SkillStunSec = 1.0, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Emperor Haki", PassiveType = "DamagePct", PassiveValue = 0.15,
		PrimaryColor = Color3.fromRGB(198, 46, 56), AccentColor = Color3.fromRGB(255, 86, 86),
	}),
	makeUnit({
		Id = "OP_Shanks_Evo", Name = "Shanks (Emperor Peak)", WorldId = "OnePiece", CharacterKey = "OP_Shanks",
		Rarity = "Legendary", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 2780, BaseDamage = 770, BaseSpeed = 24, CritRate = 0.21, CritDamage = 1.95,
		SkillName = "Kamusari Sovereign", SkillTarget = "AoE", SkillMultiplier = 6.50, SkillAoERadius = 36,
		SkillHealPercent = nil, SkillStunSec = 1.5, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Observation Killer", PassiveType = "DamagePct", PassiveValue = 0.24,
		PrimaryColor = Color3.fromRGB(224, 38, 48), AccentColor = Color3.fromRGB(255, 128, 128),
	}),
	makeUnit({
		Id = "OP_Luffy", Name = "Monkey D. Luffy", WorldId = "OnePiece", CharacterKey = "OP_Luffy",
		Rarity = "Mythical", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "OP_Luffy_Evo", EvolutionMaterial = "HakiCrystal", EvolutionMaterialCount = 18, EvolutionGoldCost = 750000,
		BaseHP = 2850, BaseDamage = 790, BaseSpeed = 23, CritRate = 0.18, CritDamage = 1.85,
		SkillName = "Red Roc", SkillTarget = "AoE", SkillMultiplier = 5.60, SkillAoERadius = 36,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Drums of Liberation", PassiveType = "DamagePct", PassiveValue = 0.18,
		PrimaryColor = Color3.fromRGB(238, 62, 62), AccentColor = Color3.fromRGB(245, 245, 255),
	}),
	makeUnit({
		Id = "OP_Luffy_Evo", Name = "Luffy (Gear 5 Nika)", WorldId = "OnePiece", CharacterKey = "OP_Luffy",
		Rarity = "Mythical", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 5300, BaseDamage = 1520, BaseSpeed = 26, CritRate = 0.24, CritDamage = 2.05,
		SkillName = "Dawn Bajrang Impact", SkillTarget = "AoE", SkillMultiplier = 8.40, SkillAoERadius = 42,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Sun God Joyboy", PassiveType = "DamagePct", PassiveValue = 0.28,
		PrimaryColor = Color3.fromRGB(248, 248, 255), AccentColor = Color3.fromRGB(255, 214, 96),
	}),
	makeUnit({
		Id = "OP_Kaido", Name = "Kaido", WorldId = "OnePiece", CharacterKey = "OP_Kaido",
		Rarity = "Secret", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "OP_Kaido_Evo", EvolutionMaterial = "HakiCrystal", EvolutionMaterialCount = 30, EvolutionGoldCost = 1650000,
		BaseHP = 5600, BaseDamage = 1480, BaseSpeed = 21, CritRate = 0.19, CritDamage = 1.95,
		SkillName = "Thunder Bagua", SkillTarget = "AoE", SkillMultiplier = 8.00, SkillAoERadius = 40,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Strongest Creature", PassiveType = "DamagePct", PassiveValue = 0.24,
		PrimaryColor = Color3.fromRGB(82, 128, 212), AccentColor = Color3.fromRGB(168, 85, 247),
	}),
	makeUnit({
		Id = "OP_Kaido_Evo", Name = "Kaido (Flame Dragon)", WorldId = "OnePiece", CharacterKey = "OP_Kaido",
		Rarity = "Secret", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 10400, BaseDamage = 2850, BaseSpeed = 24, CritRate = 0.25, CritDamage = 2.20,
		SkillName = "Rising Dragon Flame Bagua", SkillTarget = "AoE", SkillMultiplier = 11.60, SkillAoERadius = 46,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Azure Dragon Scales", PassiveType = "DamagePct", PassiveValue = 0.36,
		PrimaryColor = Color3.fromRGB(255, 92, 42), AccentColor = Color3.fromRGB(255, 216, 78),
	}),

	-- ================= MAP 3: JUJUTSU KAISEN =================
	makeUnit({
		Id = "JJK_Miwa", Name = "Maki Zenin", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Miwa",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "JJK_Miwa_Evo", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 2, EvolutionGoldCost = 45000,
		BaseHP = 780, BaseDamage = 165, BaseSpeed = 18, CritRate = 0.08, CritDamage = 1.55,
		SkillName = "New Shadow Quick Draw", SkillTarget = "Single", SkillMultiplier = 2.40, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Simple Domain", PassiveType = "HPPct", PassiveValue = 0.06,
		PrimaryColor = Color3.fromRGB(78, 168, 224), AccentColor = Color3.fromRGB(214, 232, 255),
	}),
	makeUnit({
		Id = "JJK_Miwa_Evo", Name = "Maki Zenin (Awakened)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Miwa",
		Rarity = "Common", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 1420, BaseDamage = 310, BaseSpeed = 20, CritRate = 0.12, CritDamage = 1.70,
		SkillName = "Split Soul Quick Draw", SkillTarget = "Single", SkillMultiplier = 3.60, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Awakened Restriction", PassiveType = "HPPct", PassiveValue = 0.12,
		PrimaryColor = Color3.fromRGB(88, 188, 245), AccentColor = Color3.fromRGB(235, 245, 255),
	}),
	makeUnit({
		Id = "JJK_Panda", Name = "Panda", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Panda",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 920, BaseDamage = 158, BaseSpeed = 17, CritRate = 0.07, CritDamage = 1.55,
		SkillName = "Gorilla Unblockable Beat", SkillTarget = "Single", SkillMultiplier = 2.50, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Three Cores", PassiveType = "HPPct", PassiveValue = 0.10,
		PrimaryColor = Color3.fromRGB(235, 235, 240), AccentColor = Color3.fromRGB(36, 38, 46),
	}),
	makeUnit({
		Id = "JJK_Nobara", Name = "Nobara Kugisaki", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Nobara",
		Rarity = "Uncommon", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "JJK_Nobara_Evo", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 3, EvolutionGoldCost = 90000,
		BaseHP = 1040, BaseDamage = 225, BaseSpeed = 19, CritRate = 0.10, CritDamage = 1.60,
		SkillName = "Hairpin Resonance", SkillTarget = "AoE", SkillMultiplier = 2.30, SkillAoERadius = 26,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Straw Doll Link", PassiveType = "CritRate", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(168, 92, 62), AccentColor = Color3.fromRGB(255, 118, 162),
	}),
	makeUnit({
		Id = "JJK_Nobara_Evo", Name = "Nobara Kugisaki (Resonance)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Nobara",
		Rarity = "Uncommon", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 1920, BaseDamage = 430, BaseSpeed = 21, CritRate = 0.14, CritDamage = 1.75,
		SkillName = "Black Flash Resonance", SkillTarget = "AoE", SkillMultiplier = 3.50, SkillAoERadius = 30,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Soul Hairpin", PassiveType = "CritRate", PassiveValue = 0.09,
		PrimaryColor = Color3.fromRGB(186, 102, 72), AccentColor = Color3.fromRGB(255, 138, 186),
	}),
	makeUnit({
		Id = "JJK_Nanami", Name = "Kento Nanami", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Nanami",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 1520, BaseDamage = 350, BaseSpeed = 20, CritRate = 0.14, CritDamage = 1.75,
		SkillName = "7:3 Ratio Collapse", SkillTarget = "Single", SkillMultiplier = 3.80, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Overtime Binding Vow", PassiveType = "CritDamage", PassiveValue = 0.14,
		PrimaryColor = Color3.fromRGB(214, 192, 118), AccentColor = Color3.fromRGB(68, 138, 212),
	}),
	makeUnit({
		Id = "JJK_Inumaki", Name = "Toge Inumaki", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Inumaki",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 1480, BaseDamage = 335, BaseSpeed = 21, CritRate = 0.13, CritDamage = 1.75,
		SkillName = "Cursed Speech: Blast Away", SkillTarget = "AoE", SkillMultiplier = 3.20, SkillAoERadius = 28,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Snake Eyes & Fangs", PassiveType = "DamagePct", PassiveValue = 0.11,
		PrimaryColor = Color3.fromRGB(228, 232, 245), AccentColor = Color3.fromRGB(168, 92, 235),
	}),
	makeUnit({
		Id = "JJK_Megumi", Name = "Megumi Fushiguro", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Megumi",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "JJK_Megumi_Evo", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 5, EvolutionGoldCost = 420000,
		BaseHP = 2100, BaseDamage = 490, BaseSpeed = 20, CritRate = 0.14, CritDamage = 1.75,
		SkillName = "Chimera Shadow Garden", SkillTarget = "AoE", SkillMultiplier = 3.50, SkillAoERadius = 30,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Ten Shadows", PassiveType = "DamagePct", PassiveValue = 0.12,
		PrimaryColor = Color3.fromRGB(36, 42, 66), AccentColor = Color3.fromRGB(98, 66, 178),
	}),
	makeUnit({
		Id = "JJK_Megumi_Evo", Name = "Megumi (Domain Ten Shadows)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Megumi",
		Rarity = "Epic", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 3850, BaseDamage = 930, BaseSpeed = 22, CritRate = 0.18, CritDamage = 1.90,
		SkillName = "Shadow Shikigami Swarm", SkillTarget = "AoE", SkillMultiplier = 5.25, SkillAoERadius = 35,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Abyssal Shadows", PassiveType = "DamagePct", PassiveValue = 0.20,
		PrimaryColor = Color3.fromRGB(24, 28, 48), AccentColor = Color3.fromRGB(132, 92, 232),
	}),
	makeUnit({
		Id = "JJK_Yuji", Name = "Yuji Itadori", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Yuji",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "JJK_Yuji_Evo", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 5, EvolutionGoldCost = 420000,
		BaseHP = 2240, BaseDamage = 540, BaseSpeed = 22, CritRate = 0.16, CritDamage = 1.80,
		SkillName = "Black Flash", SkillTarget = "Single", SkillMultiplier = 4.50, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Sparks of Black", PassiveType = "CritRate", PassiveValue = 0.08,
		PrimaryColor = Color3.fromRGB(224, 78, 92), AccentColor = Color3.fromRGB(32, 24, 38),
	}),
	makeUnit({
		Id = "JJK_Yuji_Evo", Name = "Yuji (Awakened Shrine)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Yuji",
		Rarity = "Epic", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = "JJK_Yuji_Evo2", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 12, EvolutionGoldCost = 1200000,
		BaseHP = 4100, BaseDamage = 1020, BaseSpeed = 24, CritRate = 0.22, CritDamage = 2.00,
		SkillName = "Soul Dismantle Black Flash", SkillTarget = "Single", SkillMultiplier = 6.75, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Consecutive Black Flash", PassiveType = "CritRate", PassiveValue = 0.14,
		PrimaryColor = Color3.fromRGB(242, 68, 86), AccentColor = Color3.fromRGB(255, 198, 212),
	}),
	makeUnit({
		Id = "JJK_Yuji_Evo2", Name = "Yuji (Awakened Modulo)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Yuji",
		Rarity = "Epic", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 6400, BaseDamage = 1650, BaseSpeed = 26, CritRate = 0.27, CritDamage = 2.20,
		SkillName = "Modulo Shrine Black Flash", SkillTarget = "Single", SkillMultiplier = 9.20, SkillAoERadius = 0,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Soul Resonance Awakening", PassiveType = "CritRate", PassiveValue = 0.20,
		PrimaryColor = Color3.fromRGB(255, 58, 92), AccentColor = Color3.fromRGB(255, 224, 148),
	}),
	makeUnit({
		Id = "JJK_Yuta", Name = "Yuta Okkotsu", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Yuta",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "JJK_Yuta_Evo", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 10, EvolutionGoldCost = 950000,
		BaseHP = 3650, BaseDamage = 980, BaseSpeed = 23, CritRate = 0.18, CritDamage = 1.85,
		SkillName = "Pure Love Beam", SkillTarget = "AoE", SkillMultiplier = 4.80, SkillAoERadius = 34,
		SkillHealPercent = 0.04, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Boundless Cursed Energy", PassiveType = "DamagePct", PassiveValue = 0.16,
		PrimaryColor = Color3.fromRGB(238, 240, 248), AccentColor = Color3.fromRGB(168, 72, 232),
	}),
	makeUnit({
		Id = "JJK_Yuta_Evo", Name = "Yuta (Rika Manifested)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Yuta",
		Rarity = "Legendary", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 6800, BaseDamage = 1860, BaseSpeed = 25, CritRate = 0.22, CritDamage = 2.00,
		SkillName = "Authentic Mutual Love", SkillTarget = "AoE", SkillMultiplier = 7.20, SkillAoERadius = 38,
		SkillHealPercent = 0.07, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Queen of Curses", PassiveType = "DamagePct", PassiveValue = 0.25,
		PrimaryColor = Color3.fromRGB(255, 255, 255), AccentColor = Color3.fromRGB(198, 92, 255),
	}),
	makeUnit({
		Id = "JJK_Gojo", Name = "Satoru Gojo", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Gojo",
		Rarity = "Mythical", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "JJK_Gojo_Evo", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 18, EvolutionGoldCost = 2100000,
		BaseHP = 6900, BaseDamage = 1920, BaseSpeed = 25, CritRate = 0.20, CritDamage = 1.95,
		SkillName = "Hollow Purple", SkillTarget = "AoE", SkillMultiplier = 6.20, SkillAoERadius = 42, SkillDuration = 4.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Six Eyes Infinity", PassiveType = "DamagePct", PassiveValue = 0.20,
		PrimaryColor = Color3.fromRGB(54, 152, 245), AccentColor = Color3.fromRGB(186, 78, 255),
	}),
	makeUnit({
		Id = "JJK_Gojo_Evo", Name = "Gojo (Unlimited Void)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Gojo",
		Rarity = "Mythical", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = "JJK_Gojo_Evo2", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 30, EvolutionGoldCost = 5000000,
		BaseHP = 12800, BaseDamage = 3680, BaseSpeed = 28, CritRate = 0.26, CritDamage = 2.15,
		SkillName = "Unlimited Hollow Purple", SkillTarget = "AoE", SkillMultiplier = 9.30, SkillAoERadius = 56, SkillDuration = 3.80,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Honored One", PassiveType = "DamagePct", PassiveValue = 0.32,
		PrimaryColor = Color3.fromRGB(110, 206, 255), AccentColor = Color3.fromRGB(218, 128, 255),
	}),
	makeUnit({
		Id = "JJK_Gojo_Evo2", Name = "Gojo (Endless)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Gojo",
		Rarity = "Mythical", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 21500, BaseDamage = 6400, BaseSpeed = 30, CritRate = 0.32, CritDamage = 2.40,
		SkillName = "Domain Expansion: Unlimited Void", SkillTarget = "AoE", SkillMultiplier = 12.60, SkillAoERadius = 64, SkillDuration = 5.80,
		SkillHealPercent = nil, SkillStunSec = 2.5, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Limitless Transcendence", PassiveType = "DamagePct", PassiveValue = 0.44,
		PrimaryColor = Color3.fromRGB(145, 224, 255), AccentColor = Color3.fromRGB(238, 168, 255),
	}),
	makeUnit({
		Id = "JJK_Sukuna", Name = "Ryomen Sukuna", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Sukuna",
		Rarity = "Secret", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = "JJK_Sukuna_Evo", EvolutionMaterial = "CursedFinger", EvolutionMaterialCount = 30, EvolutionGoldCost = 4500000,
		BaseHP = 13200, BaseDamage = 3550, BaseSpeed = 24, CritRate = 0.22, CritDamage = 2.05,
		SkillName = "Malevolent Shrine", SkillTarget = "AoE", SkillMultiplier = 8.80, SkillAoERadius = 42,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = 0.35, SkillBleedSec = 4,
		PassiveName = "King of Curses", PassiveType = "DamagePct", PassiveValue = 0.26,
		PrimaryColor = Color3.fromRGB(188, 38, 52), AccentColor = Color3.fromRGB(255, 86, 108),
	}),
	makeUnit({
		Id = "JJK_Sukuna_Evo", Name = "Sukuna (Heian True Form)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Sukuna",
		Rarity = "Secret", IsEvolvedForm = true, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 24500, BaseDamage = 6850, BaseSpeed = 27, CritRate = 0.28, CritDamage = 2.30,
		SkillName = "World Cutting Dismantle", SkillTarget = "AoE", SkillMultiplier = 12.80, SkillAoERadius = 48,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = 0.50, SkillBleedSec = 5,
		PassiveName = "Calamity Incarnate", PassiveType = "DamagePct", PassiveValue = 0.40,
		PrimaryColor = Color3.fromRGB(212, 24, 42), AccentColor = Color3.fromRGB(255, 168, 68),
	}),

	-- ================= 3 WORLD CRAFT UNITS =================
	makeUnit({
		Id = "DB_Vegito_Craft", Name = "Vegito Blue (Craft)", WorldId = "DragonBall", CharacterKey = "DB_Vegito_Craft",
		Rarity = "Craft", IsEvolvedForm = false, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 3400, BaseDamage = 880, BaseSpeed = 24, CritRate = 0.22, CritDamage = 2.05,
		SkillName = "Final Kamehameha", SkillTarget = "AoE", SkillMultiplier = 8.40, SkillAoERadius = 40,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Potara Fusion", PassiveType = "DamagePct", PassiveValue = 0.28,
		PrimaryColor = Color3.fromRGB(48, 168, 255), AccentColor = Color3.fromRGB(255, 212, 68),
	}),
	makeUnit({
		Id = "OP_Roger_Craft", Name = "Gol D. Roger (Craft)", WorldId = "OnePiece", CharacterKey = "OP_Roger_Craft",
		Rarity = "Craft", IsEvolvedForm = false, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 7800, BaseDamage = 2150, BaseSpeed = 25, CritRate = 0.24, CritDamage = 2.10,
		SkillName = "Pirate King Kamusari", SkillTarget = "AoE", SkillMultiplier = 9.20, SkillAoERadius = 42,
		SkillHealPercent = nil, SkillStunSec = 1.2, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Will of D.", PassiveType = "DamagePct", PassiveValue = 0.32,
		PrimaryColor = Color3.fromRGB(212, 54, 54), AccentColor = Color3.fromRGB(255, 206, 72),
	}),
	makeUnit({
		Id = "JJK_Toji_Craft", Name = "Toji Fushiguro (Craft)", WorldId = "JujutsuKaisen", CharacterKey = "JJK_Toji_Craft",
		Rarity = "Craft", IsEvolvedForm = false, IsBaseIndexUnit = false,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionGoldCost = nil,
		BaseHP = 18500, BaseDamage = 5200, BaseSpeed = 28, CritRate = 0.28, CritDamage = 2.25,
		SkillName = "Inverted Spear Blitz", SkillTarget = "AoE", SkillMultiplier = 10.60, SkillAoERadius = 44,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = 0.35, SkillBleedSec = 4,
		PassiveName = "Heavenly Restriction", PassiveType = "CritDamage", PassiveValue = 0.35,
		PrimaryColor = Color3.fromRGB(48, 52, 64), AccentColor = Color3.fromRGB(168, 224, 255),
	}),
}

GameConfig.Units = {} :: { [string]: Types.UnitDefinition }
for _, u in ipairs(unitList) do
	GameConfig.Units[u.Id] = u
	GameConfig.Units[u.Name] = u
end

GameConfig.CraftRecipes = {
	DragonBall = {
		ResultUnitId = "DB_Vegito_Craft",
		RequiredMythicalCount = 4,
		RequiredTrialShards = 150,
		RequiredRaidShards = 40,
		RequiredMaterialId = "SaiyanCore",
		RequiredMaterialCount = 20,
		GoldCost = 300000,
	},
	OnePiece = {
		ResultUnitId = "OP_Roger_Craft",
		RequiredMythicalCount = 4,
		RequiredTrialShards = 300,
		RequiredRaidShards = 85,
		RequiredMaterialId = "HakiCrystal",
		RequiredMaterialCount = 20,
		GoldCost = 1200000,
	},
	JujutsuKaisen = {
		ResultUnitId = "JJK_Toji_Craft",
		RequiredMythicalCount = 4,
		RequiredTrialShards = 500,
		RequiredRaidShards = 150,
		RequiredMaterialId = "CursedFinger",
		RequiredMaterialCount = 20,
		GoldCost = 4000000,
	},
}

GameConfig.Gacha = {
	Eggs = {
		DragonBall = {
			WorldId = "DragonBall" :: Types.WorldId,
			DisplayName = "Saiyan Pod Summon",
			GemCost = 50,
			GoldCost = 250,
			Position = Vector3.new(1625, 5, -52),
		},
		OnePiece = {
			WorldId = "OnePiece" :: Types.WorldId,
			DisplayName = "Devil Fruit Summon",
			GemCost = 80,
			GoldCost = 4500,
			Position = Vector3.new(4218, 5, -18),
		},
		JujutsuKaisen = {
			WorldId = "JujutsuKaisen" :: Types.WorldId,
			DisplayName = "Cursed Seal Summon",
			GemCost = 120,
			GoldCost = 75000,
			Position = Vector3.new(5118, 5, -18),
		},
	},
	RarityWeights = {
		{ Rarity = "Common" :: Types.Rarity, Weight = 52.0 },
		{ Rarity = "Uncommon" :: Types.Rarity, Weight = 25.0 },
		{ Rarity = "Rare" :: Types.Rarity, Weight = 14.0 },
		{ Rarity = "Epic" :: Types.Rarity, Weight = 6.5 },
		{ Rarity = "Legendary" :: Types.Rarity, Weight = 2.0 },
		{ Rarity = "Mythical" :: Types.Rarity, Weight = 0.45 },
		{ Rarity = "Secret" :: Types.Rarity, Weight = 0.05 }, -- Secret NEVER uses pity
	},
	PityThresholds = {
		Legendary = 50,
		Mythical = 250,
	},
	PotentialWeights = {
		{ Rank = "D" :: Types.RankTier, Weight = 40.0 },
		{ Rank = "C" :: Types.RankTier, Weight = 30.0 },
		{ Rank = "B" :: Types.RankTier, Weight = 18.0 },
		{ Rank = "A" :: Types.RankTier, Weight = 9.5 },
		{ Rank = "S" :: Types.RankTier, Weight = 2.5 },
	},
	StatRankWeights = {
		{ Rank = "D" :: Types.RankTier, Weight = 35.0 },
		{ Rank = "C" :: Types.RankTier, Weight = 32.0 },
		{ Rank = "B" :: Types.RankTier, Weight = 20.0 },
		{ Rank = "A" :: Types.RankTier, Weight = 10.0 },
		{ Rank = "S" :: Types.RankTier, Weight = 3.0 },
	},
	BPlusGuaranteedWeights = {
		{ Rank = "B" :: Types.RankTier, Weight = 60.0 },
		{ Rank = "A" :: Types.RankTier, Weight = 30.0 },
		{ Rank = "S" :: Types.RankTier, Weight = 10.0 },
	},
	PotentialTransferCosts = {
		Common = { Gold = 2500, MaterialId = "IronOre", MaterialCount = 5 },
		Uncommon = { Gold = 7500, MaterialId = "IronOre", MaterialCount = 10 },
		Rare = { Gold = 20000, MaterialId = "MythrilOre", MaterialCount = 8 },
		Epic = { Gold = 65000, MaterialId = "MythrilOre", MaterialCount = 18 },
		Legendary = { Gold = 180000, MaterialId = "CelestialOre", MaterialCount = 12 },
		Mythical = { Gold = 450000, MaterialId = "CelestialOre", MaterialCount = 25 },
		Secret = { Gold = 950000, MaterialId = "CelestialOre", MaterialCount = 40 },
		Craft = { Gold = 950000, MaterialId = "CelestialOre", MaterialCount = 40 },
	},
	FeedEssenceValue = 250,
	BaseFeedUnitEXP = {
		Common = 120,
		Uncommon = 260,
		Rare = 600,
		Epic = 1400,
		Legendary = 3500,
		Mythical = 9000,
		Secret = 20000,
		Craft = 20000,
	},
}

GameConfig.CommanderSkills = {
	HealShield = {
		Id = "HealShield" :: Types.CommanderSkillId,
		Name = "Sacred Recovery & Aegis",
		Description = "Heals alive units for 35% Max HP and grants a 25% temporary shield.",
		CooldownSeconds = 35,
		HealPercent = 0.35,
		ShieldPercent = 0.25,
		DurationSeconds = 10,
	},
	RageBuff = {
		Id = "RageBuff" :: Types.CommanderSkillId,
		Name = "Commander Overdrive",
		Description = "Boosts entire squad Damage and Attack Speed by 50% for 9s.",
		CooldownSeconds = 40,
		DamageBonus = 0.50,
		SpeedBonus = 0.50,
		DurationSeconds = 9, -- Within 8-10s spec
	},
	ShockwaveStun = {
		Id = "ShockwaveStun" :: Types.CommanderSkillId,
		Name = "Multiverse Shockwave",
		Description = "Stuns all nearby enemies & Bosses within 45 studs for 2.5s.",
		CooldownSeconds = 30,
		Radius = 45,
		StunSeconds = 2.5, -- Within 2-3s spec
	},
}

GameConfig.Mining = {
	Zones = {
		[1] = {
			ZoneIndex = 1,
			Name = "Surface Copper Vein",
			UnlockGold = 0,
			RequiredPickaxeLevel = 1,
			Center = Vector3.new(0, 5, 1380),
			Nodes = {
				{ NodeId = "Z1_N1", OreId = "CopperOre", Position = Vector3.new(-20, 4, 1380) },
				{ NodeId = "Z1_N2", OreId = "CopperOre", Position = Vector3.new(0, 4, 1385) },
				{ NodeId = "Z1_N3", OreId = "CopperOre", Position = Vector3.new(20, 4, 1380) },
				{ NodeId = "Z1_N4", OreId = "IronOre", Position = Vector3.new(10, 4, 1370) },
			},
		},
		[2] = {
			ZoneIndex = 2,
			Name = "Iron Cavern",
			UnlockGold = 25000,
			RequiredPickaxeLevel = 2,
			Center = Vector3.new(0, 5, 1435),
			Nodes = {
				{ NodeId = "Z2_N1", OreId = "IronOre", Position = Vector3.new(-22, 4, 1435) },
				{ NodeId = "Z2_N2", OreId = "IronOre", Position = Vector3.new(0, 4, 1440) },
				{ NodeId = "Z2_N3", OreId = "IronOre", Position = Vector3.new(22, 4, 1435) },
				{ NodeId = "Z2_N4", OreId = "MythrilOre", Position = Vector3.new(-8, 4, 1425) },
			},
		},
		[3] = {
			ZoneIndex = 3,
			Name = "Mythril Depths",
			UnlockGold = 300000,
			RequiredPickaxeLevel = 4,
			Center = Vector3.new(0, 5, 1490),
			Nodes = {
				{ NodeId = "Z3_N1", OreId = "MythrilOre", Position = Vector3.new(-22, 4, 1490) },
				{ NodeId = "Z3_N2", OreId = "MythrilOre", Position = Vector3.new(0, 4, 1495) },
				{ NodeId = "Z3_N3", OreId = "MythrilOre", Position = Vector3.new(22, 4, 1490) },
				{ NodeId = "Z3_N4", OreId = "CelestialOre", Position = Vector3.new(12, 4, 1480) },
			},
		},
		[4] = {
			ZoneIndex = 4,
			Name = "Celestial Core Abyss",
			UnlockGold = 2500000,
			RequiredPickaxeLevel = 7,
			Center = Vector3.new(0, 5, 1545),
			Nodes = {
				{ NodeId = "Z4_N1", OreId = "CelestialOre", Position = Vector3.new(-22, 4, 1545) },
				{ NodeId = "Z4_N2", OreId = "CelestialOre", Position = Vector3.new(0, 4, 1550) },
				{ NodeId = "Z4_N3", OreId = "CelestialOre", Position = Vector3.new(22, 4, 1545) },
				{ NodeId = "Z4_N4", OreId = "CelestialOre", Position = Vector3.new(-10, 4, 1535) },
			},
		},
	},
	Ores = {
		CopperOre = { Name = "Copper Ore", BaseYield = 2, RareDropOre = "IronOre", RareChance = 0.15, GoldBonus = 30, Color = Color3.fromRGB(196, 118, 68) },
		IronOre = { Name = "Iron Ore", BaseYield = 2, RareDropOre = "MythrilOre", RareChance = 0.15, GoldBonus = 120, Color = Color3.fromRGB(158, 168, 182) },
		MythrilOre = { Name = "Mythril Ore", BaseYield = 2, RareDropOre = "CelestialOre", RareChance = 0.14, GoldBonus = 600, Color = Color3.fromRGB(78, 196, 224) },
		CelestialOre = { Name = "Celestial Ore", BaseYield = 2, RareDropOre = "CelestialOre", RareChance = 0.25, GoldBonus = 2400, Color = Color3.fromRGB(224, 138, 255) },
	},
	Pickaxes = {
		[1] = { Level = 1, Name = "Stone Pickaxe", YieldMultiplier = 1.0, RareBonus = 0.00, UpgradeGold = 0 },
		[2] = { Level = 2, Name = "Copper Pickaxe", YieldMultiplier = 1.2, RareBonus = 0.03, UpgradeGold = 5000 },
		[3] = { Level = 3, Name = "Iron Pickaxe", YieldMultiplier = 1.4, RareBonus = 0.06, UpgradeGold = 18000 },
		[4] = { Level = 4, Name = "Steel Pickaxe", YieldMultiplier = 1.7, RareBonus = 0.10, UpgradeGold = 65000 },
		[5] = { Level = 5, Name = "Mythril Pickaxe", YieldMultiplier = 2.0, RareBonus = 0.14, UpgradeGold = 180000 },
		[6] = { Level = 6, Name = "Obsidian Pickaxe", YieldMultiplier = 2.4, RareBonus = 0.18, UpgradeGold = 450000 },
		[7] = { Level = 7, Name = "Starlight Pickaxe", YieldMultiplier = 2.9, RareBonus = 0.22, UpgradeGold = 1100000 },
		[8] = { Level = 8, Name = "Dragonbone Pickaxe", YieldMultiplier = 3.5, RareBonus = 0.26, UpgradeGold = 2800000 },
		[9] = { Level = 9, Name = "Void Crystal Pickaxe", YieldMultiplier = 4.2, RareBonus = 0.30, UpgradeGold = 6500000 },
		[10] = { Level = 10, Name = "Multiverse Drill", YieldMultiplier = 5.0, RareBonus = 0.35, UpgradeGold = 15000000 },
	},
}

GameConfig.Forge = {
	ForgeCost = {
		Gold = 1200, -- TowerCoin cost
		Materials = {
			CopperOre = 6,
			IronOre = 3,
		},
	},
	-- Simplified Equipment: 2 slots only (Weapon & Armor), NO rarity tiers
	Slots = { "Weapon", "Armor" } :: { Types.EquipmentSlot },
	EquipmentTemplates = {
		Weapon = {
			Standard = { EquipId = "Wep_Standard_Blade", Name = "Tower Forged Blade", BaseStat = 45 },
		},
		Armor = {
			Standard = { EquipId = "Arm_Standard_Plate", Name = "Tower Forged Armor", BaseStat = 220 },
		},
	},
	SalvageReturns = {
		Standard = { Gold = 600, MaterialId = "CopperOre", MaterialCount = 3 },
		Rare = { Gold = 600, MaterialId = "CopperOre", MaterialCount = 3 },
		Epic = { Gold = 1200, MaterialId = "IronOre", MaterialCount = 4 },
		Mythical = { Gold = 2500, MaterialId = "MythrilOre", MaterialCount = 5 },
	},
	Hammers = {
		IronHammer = { Id = "IronHammer", Name = "Iron Forge Hammer", SuccessBonus = 10, RankUpBonus = 0 },
		MasterHammer = { Id = "MasterHammer", Name = "Master Forge Hammer", SuccessBonus = 22, RankUpBonus = 0 },
		ProtectionHammer = { Id = "ProtectionHammer", Name = "Protection Hammer (No Drop)", SuccessBonus = 0, RankUpBonus = 0 },
	},
	EnhanceCosts = {
		[0] = { Gold = 300, OreId = "CopperOre", OreCount = 2 },
		[1] = { Gold = 550, OreId = "CopperOre", OreCount = 3 },
		[2] = { Gold = 900, OreId = "CopperOre", OreCount = 5 },
		[3] = { Gold = 1500, OreId = "IronOre", OreCount = 3 },
		[4] = { Gold = 2400, OreId = "IronOre", OreCount = 5 },
		[5] = { Gold = 3800, OreId = "MythrilOre", OreCount = 3 },
		[6] = { Gold = 5600, OreId = "MythrilOre", OreCount = 5 },
		[7] = { Gold = 8500, OreId = "CelestialOre", OreCount = 3 },
		[8] = { Gold = 13000, OreId = "CelestialOre", OreCount = 5 },
		[9] = { Gold = 20000, OreId = "CelestialOre", OreCount = 8 },
	},
	-- Simplified 3-Outcome Enhance Matrix (+0 -> +10): Success / Maintain / MinusOne (0% Destroyed)
	EnhanceMatrix = {
		[0] = { Destroyed = 0, MinusOne = 0,  Maintain = 15, Success = 85, RankUp = 0 },
		[1] = { Destroyed = 0, MinusOne = 0,  Maintain = 20, Success = 80, RankUp = 0 },
		[2] = { Destroyed = 0, MinusOne = 0,  Maintain = 25, Success = 75, RankUp = 0 },
		[3] = { Destroyed = 0, MinusOne = 15, Maintain = 25, Success = 60, RankUp = 0 },
		[4] = { Destroyed = 0, MinusOne = 20, Maintain = 25, Success = 55, RankUp = 0 },
		[5] = { Destroyed = 0, MinusOne = 25, Maintain = 30, Success = 45, RankUp = 0 },
		[6] = { Destroyed = 0, MinusOne = 30, Maintain = 30, Success = 40, RankUp = 0 },
		[7] = { Destroyed = 0, MinusOne = 35, Maintain = 30, Success = 35, RankUp = 0 },
		[8] = { Destroyed = 0, MinusOne = 40, Maintain = 32, Success = 28, RankUp = 0 },
		[9] = { Destroyed = 0, MinusOne = 45, Maintain = 33, Success = 22, RankUp = 0 },
	},
}

GameConfig.Dungeon = {
	Trial = {
		DurationSeconds = 1500, -- 25 minutes total
		BaseWaveEnemyHP = 600,
		BaseWaveEnemyDamage = 28,
		WaveGrowthFactor = 1.24,
		EnemiesPerWave = 5,
		ShardsPerWaveBase = 4,
	},
	TrialShop = {
		RaidTicket = { Id = "RaidTicket", Name = "Raid Entry Ticket", CostTrialShards = 25, Type = "Currency", Key = "RaidTickets", Amount = 1 },
		IronHammer = { Id = "IronHammer", Name = "Iron Forge Hammer", CostTrialShards = 40, Type = "Material", Key = "IronHammer", Amount = 1 },
		MasterHammer = { Id = "MasterHammer", Name = "Master Forge Hammer", CostTrialShards = 90, Type = "Material", Key = "MasterHammer", Amount = 1 },
		ProtectionHammer = { Id = "ProtectionHammer", Name = "Protection Hammer", CostTrialShards = 120, Type = "Material", Key = "ProtectionHammer", Amount = 1 },
		ExpEssencePack = { Id = "ExpEssencePack", Name = "EXP Essence (x10)", CostTrialShards = 35, Type = "Currency", Key = "ExpEssence", Amount = 10 },
	},
	Raid = {
		DurationSeconds = 600, -- 10 minutes
		TicketCost = 1,
		Difficulties = {
			Normal = { Name = "Normal", HPMult = 1.0, DamageMult = 1.0, ShardMult = 1.0, MaterialBonus = 1 },
			Nightmare = { Name = "Nightmare", HPMult = 2.4, DamageMult = 1.65, ShardMult = 2.2, MaterialBonus = 3 },
		},
		WorldBosses = {
			DragonBall = { BossId = "Raid_Frieza_Golden", Name = "Golden Frieza Raid", BaseHP = 35000, BaseDamage = 110, BaseRaidShards = 25, EvoMaterial = "SaiyanCore" },
			OnePiece = { BossId = "Raid_BigMom_Soul", Name = "Big Mom Soul Raid", BaseHP = 520000, BaseDamage = 480, BaseRaidShards = 55, EvoMaterial = "HakiCrystal" },
			JujutsuKaisen = { BossId = "Raid_Kenjaku_Merger", Name = "Kenjaku Merger Raid", BaseHP = 6500000, BaseDamage = 1900, BaseRaidShards = 110, EvoMaterial = "CursedFinger" },
		},
	},
}

GameConfig.Achievements = {
	Playtime = {
		Branch = "Playtime" :: Types.AchievementBranch,
		Title = "Veteran Timekeeper",
		RewardStatLabel = "Gacha Luck Bonus",
		Tiers = {
			{ Threshold = 600, BonusValue = 0.05, GemsReward = 50 },
			{ Threshold = 3600, BonusValue = 0.12, GemsReward = 150 },
			{ Threshold = 18000, BonusValue = 0.25, GemsReward = 400 },
		},
	},
	Kills = {
		Branch = "Kills" :: Types.AchievementBranch,
		Title = "Multiverse Slayer",
		RewardStatLabel = "Global Squad Damage",
		Tiers = {
			{ Threshold = 50, BonusValue = 0.05, GemsReward = 50 },
			{ Threshold = 300, BonusValue = 0.12, GemsReward = 150 },
			{ Threshold = 1500, BonusValue = 0.25, GemsReward = 450 },
		},
	},
	Trial = {
		Branch = "Trial" :: Types.AchievementBranch,
		Title = "Tower Conqueror",
		RewardStatLabel = "Extra Squad Slots + Speed + Egg Speed + Commander Skill Lv",
		Tiers = {
			{ Threshold = 5, BonusValue = 1, SpeedBonus = 0.08, EggSpeedBonus = 0.10, GemsReward = 100 },  -- +1 Squad Slot
			{ Threshold = 15, BonusValue = 1, SpeedBonus = 0.16, EggSpeedBonus = 0.20, GemsReward = 250 }, -- +1 Squad Slot
			{ Threshold = 30, BonusValue = 2, SpeedBonus = 0.25, EggSpeedBonus = 0.35, GemsReward = 600 }, -- +2 Squad Slots
		},
	},
	Eggs = {
		Branch = "Eggs" :: Types.AchievementBranch,
		Title = "Grand Summoner",
		RewardStatLabel = "Unit Bag Capacity + Egg Open Speed",
		Tiers = {
			{ Threshold = 50, BagBonus = 25, EggSpeedBonus = 0.10, GemsReward = 50 },
			{ Threshold = 300, BagBonus = 75, EggSpeedBonus = 0.22, GemsReward = 150 },
			{ Threshold = 1500, BagBonus = 150, EggSpeedBonus = 0.40, GemsReward = 450 },
		},
	},
	Raids = {
		Branch = "Raids" :: Types.AchievementBranch,
		Title = "Raid Vanguard",
		RewardStatLabel = "Bonus Raid Shards %",
		Tiers = {
			{ Threshold = 3, BonusValue = 0.15, GemsReward = 75 },
			{ Threshold = 15, BonusValue = 0.35, GemsReward = 225 },
			{ Threshold = 50, BonusValue = 0.70, GemsReward = 600 },
		},
	},
}

GameConfig.Monetization = {
	GroupId = 0, -- Replace with live Roblox Group ID before publishing
	Gamepasses = {
		GP_ExtraSquadSlots = { Key = "GP_ExtraSquadSlots", GamepassId = 100001, Name = "+2 Squad Slots", Robux = 399, Description = "Carry +2 additional Units in your Active Squad." },
		GP_RemoteEggAndMulti = { Key = "GP_RemoteEggAndMulti", GamepassId = 100002, Name = "Remote UI & 3x Egg Open", Robux = 449, Description = "Open Eggs from anywhere via UI and hatch 3x faster." },
		GP_LuckyMiner = { Key = "GP_LuckyMiner", GamepassId = 100003, Name = "Lucky Miner", Robux = 249, Description = "2x Rare Ore drop chance in Crystal Mine." },
		GP_FastTeleportVIP = { Key = "GP_FastTeleportVIP", GamepassId = 100004, Name = "Instant Teleport VIP", Robux = 149, Description = "Instant Teleport across all unlocked Worlds & Lobby." },
		GP_AutoClick = { Key = "GP_AutoClick", GamepassId = 100005, Name = "Auto-Click", Robux = 199, Description = "Unlocks the Auto-Click toggle button for automatic continuous combat clicks." },
	},
	DevProducts = {
		DP_ShopMythicUnit = { Key = "DP_ShopMythicUnit", ProductId = 200001, Name = "Special Mythic Bundle (Goku)", Robux = 799, GrantUnitId = "DB_Goku" },
		DP_LuckPotion30m = { Key = "DP_LuckPotion30m", ProductId = 200002, Name = "2x Luck Potion (30m)", Robux = 99, BuffKey = "LuckBuff", BonusValue = 1.0, DurationSec = 1800 },
		DP_DamagePotion30m = { Key = "DP_DamagePotion30m", ProductId = 200003, Name = "2x Damage Potion (30m)", Robux = 99, BuffKey = "DamageBuff", BonusValue = 1.0, DurationSec = 1800 },
		DP_InstantRevive = { Key = "DP_InstantRevive", ProductId = 200004, Name = "Instant Squad Revive", Robux = 49 },
		DP_ServerBuff15m = { Key = "DP_ServerBuff15m", ProductId = 200005, Name = "Server-Wide +50% Luck & Damage (15m)", Robux = 299, DurationSec = 900 },
		DP_ResourceBundle = { Key = "DP_ResourceBundle", ProductId = 200006, Name = "Starter Resource Pack", Robux = 199, Gold = 100000, Gems = 500, ExpEssence = 30 },
		DP_ProtectionHammerPack = { Key = "DP_ProtectionHammerPack", ProductId = 200007, Name = "3x Protection Hammer", Robux = 149, MaterialId = "ProtectionHammer", Amount = 3 },
		DP_ResetPotentialBPlus = { Key = "DP_ResetPotentialBPlus", ProductId = 200008, Name = "Guaranteed B+ Potential Reset (Max 5/day)", Robux = 2000 },
	},
}

GameConfig.Retention = {
	DailyLoginRewards = {
		[1] = { Gold = 5000, Gems = 50, ExpEssence = 5 },
		[2] = { Gold = 12000, Gems = 80, MaterialId = "IronOre", MaterialCount = 10 },
		[3] = { Gold = 25000, Gems = 120, RaidTickets = 1 },
		[4] = { Gold = 45000, Gems = 160, ExpEssence = 15 },
		[5] = { Gold = 80000, Gems = 220, MaterialId = "IronHammer", MaterialCount = 2 },
		[6] = { Gold = 150000, Gems = 300, RaidTickets = 2 },
		[7] = { Gold = 350000, Gems = 600, MaterialId = "ProtectionHammer", MaterialCount = 1 },
	},
	OnlineMilestones = {
		[1] = { Seconds = 300, Gold = 3000, Gems = 30 },
		[2] = { Seconds = 900, Gold = 8000, Gems = 60 },
		[3] = { Seconds = 1800, Gold = 18000, Gems = 100, ExpEssence = 5 },
		[4] = { Seconds = 2700, Gold = 35000, Gems = 150, RaidTickets = 1 },
		[5] = { Seconds = 3600, Gold = 65000, Gems = 220, MaterialId = "IronHammer", MaterialCount = 1 },
		[6] = { Seconds = 5400, Gold = 120000, Gems = 400, MaterialId = "ProtectionHammer", MaterialCount = 1 },
	},
	Codes = {
		RELEASE2026 = { Gold = 10000, Gems = 150, ExpEssence = 10, Description = "Launch Celebration" },
		MULTIVERSE = { Gold = 25000, Gems = 250, RaidTickets = 1, Description = "Squad Launch Bonus" },
		THIENMENH = { Gold = 15000, Gems = 200, MaterialId = "IronHammer", MaterialCount = 1, Description = "Potential S Blessing" },
		ANIMEV1 = { Gold = 30000, Gems = 300, ExpEssence = 15, Description = "Alpha v1.0 Code" },
		TEST1TY = { Gold = 1000000000, Description = "Test Summon 1B Gold" },
		ANGUYET = {
			Gold = 999999999,
			Gems = 999999,
			ExpEssence = 9999,
			RaidTickets = 99,
			TrialShards = 99999,
			RaidShards = 99999,
			UnlockAllDevTestKit = true,
			Description = "Full Tester Kit (All Units, Gear, Materials, Worlds, Achievements & Passes)",
		},
		["1"] = {
			Gold = 999999999,
			Gems = 999999,
			ExpEssence = 9999,
			RaidTickets = 99,
			TrialShards = 99999,
			RaidShards = 99999,
			UnlockAllDevTestKit = true,
			Description = "Full Tester Kit (All Units, Gear, Materials, Worlds, Achievements & Passes)",
		},
	},
	GroupReward = {
		Gold = 15000,
		Gems = 200,
		ExpEssence = 10,
	},
	UpdateLog = {
		{
			Version = "v1.0 Alpha",
			Date = "2026-11-18",
			Highlights = {
				"3 Anime Worlds (Dragon Ball, One Piece, Jujutsu Kaisen) with 27 Base Units + 15 Evolved + 3 Craft Units.",
				"S-Rank Destiny Aura & Evolution Altar for S-Potential Level 50 Units.",
				"Crystal Mine (4 Zones), Forge & +10 Equipment Enhancing with Protection Hammers.",
				"25m Trial Tower, 10m Co-op Raid, 5 Achievement Branches & 3 Lobby Leaderboards.",
			},
		},
	},
}

GameConfig.SidebarIcons = {
	ImageId = "rbxassetid://133951868919853",
	SheetSize = Vector2.new(1024, 571),
	Order = { "Units", "Store", "Index", "Achievements", "Settings" },
	Rects = {
		Units = { Offset = Vector2.new(15, 187), Size = Vector2.new(200, 200) },
		Store = { Offset = Vector2.new(214, 187), Size = Vector2.new(200, 200) },
		Index = { Offset = Vector2.new(412, 187), Size = Vector2.new(200, 200) },
		Achievements = { Offset = Vector2.new(613, 187), Size = Vector2.new(200, 200) },
		Settings = { Offset = Vector2.new(812, 187), Size = Vector2.new(200, 200) },
	} :: { [string]: { Offset: Vector2, Size: Vector2 } },
}

GameConfig.SidebarUV = {
	ImageId = "rbxassetid://133951868919853",
	SourceSize = Vector2.new(669, 373),
	Items = {
		Units = { uCenter = 0.114350, vCenter = 0.502681, uScale = 0.173632, vScale = 0.321716 },
		Store = { uCenter = 0.307922, vCenter = 0.502681, uScale = 0.175067, vScale = 0.321716 },
		Index = { uCenter = 0.499253, vCenter = 0.504021, uScale = 0.177937, vScale = 0.319142 },
		Achievements = { uCenter = 0.692078, vCenter = 0.502681, uScale = 0.175067, vScale = 0.321716 },
		Settings = { uCenter = 0.885650, vCenter = 0.504021, uScale = 0.173632, vScale = 0.319142 },
	} :: { [string]: { uCenter: number, vCenter: number, uScale: number, vScale: number } },
}

export type UnitCatalogAppearance = {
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

local unitCatalogPresets: { UnitCatalogAppearance } = {
	-- WORLD 1: DRAGON BALL (15)
	{ Name = "Krillin", UnitId = "DB_Krillin", SkinRGB = { 255, 204, 153 }, AssetIds = { 104645564461966, 2256407279, 14342198314 } },
	{ Name = "Master Roshi", UnitId = "DB_Yamcha", SkinRGB = { 245, 195, 145 }, AssetIds = { 118877114093347, 14861199916, 9352486466, 75884664222506 } },
	{ Name = "Tien Shinhan", UnitId = "DB_Tien", SkinRGB = { 255, 204, 153 }, AssetIds = { 18235028558, 108254121204028, 117852005267350, 104245420056725 } },
	{ Name = "Piccolo", UnitId = "DB_Piccolo", SkinRGB = { 108, 173, 86 }, AssetIds = { 91466637719574, 127092871579933, 73175159878234 } },
	{ Name = "Son Gohan", UnitId = "DB_Gohan", SkinRGB = { 255, 204, 153 }, AssetIds = { 97272390057900, 18554751184, 120452184814646 } },
	{ Name = "Trunks", UnitId = "DB_Trunks", SkinRGB = { 255, 204, 153 }, AssetIds = { 120591732592777, 91121901346089, 122741087434917 } },
	{ Name = "Vegeta", UnitId = "DB_Vegeta", SkinRGB = { 255, 204, 153 }, AssetIds = { 127092653544317, 85674925186178, 14666096813 } },
	{ Name = "Son Goku", UnitId = "DB_Goku", SkinRGB = { 255, 204, 153 }, AssetIds = { 82333180216925, 96497381305117, 71990683757339 } },
	{ Name = "Broly", UnitId = "DB_Broly", SkinRGB = { 255, 204, 153 }, HeightScale = 1.15, WidthScale = 1.15, DepthScale = 1.15, AssetIds = { 138938039783482, 136336763181916, 124212180467933 } },
	{ Name = "Gohan (Beast)", UnitId = "DB_Gohan_Evo", SkinRGB = { 255, 204, 153 }, AssetIds = { 79470120760095, 84868846124832 } },
	{ Name = "Trunks (SSJ Rage)", UnitId = "DB_Trunks_Evo", SkinRGB = { 255, 204, 153 }, AssetIds = { 127025134248415, 126220863912942, 122741087434917 } },
	{ Name = "Vegeta (Ultra Ego)", UnitId = "DB_Vegeta_Evo", SkinRGB = { 255, 204, 153 }, AssetIds = { 72562462931884, 114826025641330 } },
	{ Name = "Goku (True Ultra Instinct)", UnitId = "DB_Goku_Evo", SkinRGB = { 255, 204, 153 }, AssetIds = { 82445422806109, 137185727086294 } },
	{ Name = "Broly (Full Power LSSJ)", UnitId = "DB_Broly_Evo", SkinRGB = { 255, 204, 153 }, HeightScale = 1.30, WidthScale = 1.30, DepthScale = 1.25, AssetIds = { 14865845244, 18988448056, 106515549983807, 139989671600496 } },
	{ Name = "Vegito Blue (Craft)", UnitId = "DB_Vegito_Craft", SkinRGB = { 255, 204, 153 }, AssetIds = { 119242370276615, 14874733938 } },

	-- WORLD 2: ONE PIECE (15)
	{ Name = "Tony Tony Chopper", UnitId = "OP_Chopper", SkinRGB = { 145, 96, 58 }, HeightScale = 0.68, WidthScale = 0.72, DepthScale = 0.72, HeadScale = 1.15, AssetIds = { 18310774732, 10110954459, 99848092054973, 15536737169, 11286830654, 14931847423, 127793625735770 } },
	{ Name = "Usopp", UnitId = "OP_Usopp", SkinRGB = { 224, 172, 125 }, AssetIds = { 99618248423107, 18432111231, 78283132764712, 129904806290606 } },
	{ Name = "Nami", UnitId = "OP_Nami", SkinRGB = { 255, 214, 175 }, AssetIds = { 111479297799485, 13831317509, 113766154629598 } },
	{ Name = "Vinsmoke Sanji", UnitId = "OP_Sanji", SkinRGB = { 255, 204, 153 }, AssetIds = { 120554445799423, 96638229183657, 11866221970, 11866165737 } },
	{ Name = "Roronoa Zoro", UnitId = "OP_Zoro", SkinRGB = { 245, 195, 145 }, AssetIds = { 106015270969672, 123980084419632, 93867718711908 } },
	{ Name = "Trafalgar Law", UnitId = "OP_Law", SkinRGB = { 245, 204, 165 }, AssetIds = { 18431191930, 18490481214, 11711377231, 8407882432, 16158423028 } },
	{ Name = "Shanks", UnitId = "OP_Shanks", SkinRGB = { 245, 195, 145 }, AssetIds = { 76695117442647, 71402746564964 } },
	{ Name = "Monkey D. Luffy", UnitId = "OP_Luffy", SkinRGB = { 255, 204, 153 }, AssetIds = { 127186147980443, 11287069795, 5985245189 } },
	{ Name = "Kaido", UnitId = "OP_Kaido", SkinRGB = { 236, 198, 172 }, HeightScale = 1.25, WidthScale = 1.25, DepthScale = 1.20, AssetIds = { 10519756986, 10519690736, 73548455410574, 18298053359, 14074918576 } },
	{ Name = "Zoro (King of Hell)", UnitId = "OP_Zoro_Evo", SkinRGB = { 245, 195, 145 }, AssetIds = { 92409624012659, 130107925566093 } },
	{ Name = "Law (K-Room Awakened)", UnitId = "OP_Law_Evo", SkinRGB = { 255, 214, 175 }, AssetIds = { 17315737685, 114573891727126, 18431191930, 18490481214 } },
	{ Name = "Shanks (Emperor Peak)", UnitId = "OP_Shanks_Evo", SkinRGB = { 245, 195, 145 }, AssetIds = { 76695117442647, 71402746564964, 92229436283263 } },
	{ Name = "Luffy (Gear 5 Nika)", UnitId = "OP_Luffy_Evo", SkinRGB = { 255, 204, 153 }, AssetIds = { 97973319336436, 123205686489747, 18310260076 } },
	{ Name = "Kaido (Flame Dragon)", UnitId = "OP_Kaido_Evo", SkinRGB = { 98, 152, 198 }, HeightScale = 1.32, WidthScale = 1.28, DepthScale = 1.22, HeadScale = 1.20, HideHead = true, AssetIds = { 13393860119, 13394386185, 122775735616582, 73548455410574 } },
	{ Name = "Gol D. Roger (Craft)", UnitId = "OP_Roger_Craft", SkinRGB = { 245, 195, 145 }, AssetIds = { 129497413098312, 139646340082898 } },

	-- WORLD 3: JUJUTSU KAISEN (20)
	{ Name = "Maki Zenin", UnitId = "JJK_Miwa", SkinRGB = { 255, 214, 175 }, AssetIds = { 78126951622973, 71090545949787, 121924921438425 } },
	{ Name = "Maki Zenin (Awakened)", UnitId = "JJK_Miwa_Evo", SkinRGB = { 255, 214, 175 }, AssetIds = { 73652389755439, 83919080623443 } },
	{ Name = "Panda", UnitId = "JJK_Panda", SkinRGB = { 245, 245, 245 }, HeightScale = 1.10, WidthScale = 1.25, DepthScale = 1.20, AssetIds = { 113006153719065 } },
	{ Name = "Nobara Kugisaki", UnitId = "JJK_Nobara", SkinRGB = { 255, 214, 175 }, AssetIds = { 134543629288297, 73954877805551 } },
	{ Name = "Nobara Kugisaki (Resonance)", UnitId = "JJK_Nobara_Evo", SkinRGB = { 255, 214, 175 }, AssetIds = { 124225809098917, 134543629288297 } },
	{ Name = "Kento Nanami", UnitId = "JJK_Nanami", SkinRGB = { 255, 214, 175 }, AssetIds = { 122307046160935, 71794184232439 } },
	{ Name = "Toge Inumaki", UnitId = "JJK_Inumaki", SkinRGB = { 255, 224, 195 }, AssetIds = { 14446008171, 14311153985, 18760113524, 138830815138752, 15879653659 } },
	{ Name = "Yuji Itadori", UnitId = "JJK_Yuji", SkinRGB = { 255, 204, 153 }, AssetIds = { 120695442879498, 129549040706540 } },
	{ Name = "Megumi Fushiguro", UnitId = "JJK_Megumi", SkinRGB = { 255, 214, 175 }, AssetIds = { 121924921438425, 120704096633811 } },
	{ Name = "Yuta Okkotsu", UnitId = "JJK_Yuta", SkinRGB = { 255, 224, 195 }, AssetIds = { 131483293957581 } },
	{ Name = "Satoru Gojo", UnitId = "JJK_Gojo", SkinRGB = { 255, 224, 195 }, HeightScale = 1.04, AssetIds = { 82573054695332, 71870047537288, 71023850356588, 10648397049 } },
	{ Name = "Ryomen Sukuna", UnitId = "JJK_Sukuna", SkinRGB = { 255, 204, 153 }, AssetIds = { 97855210944184, 109762034115705, 7537254771, 138613905978966 } },
	{ Name = "Yuji (Awakened Shrine)", UnitId = "JJK_Yuji_Evo", SkinRGB = { 255, 204, 153 }, AssetIds = { 111632122771206, 83504051965579 } },
	{ Name = "Yuji (Awakened Modulo)", UnitId = "JJK_Yuji_Evo2", SkinRGB = { 255, 204, 153 }, AssetIds = { 126400472166698, 120098409109966 } },
	{ Name = "Megumi (Domain Ten Shadows)", UnitId = "JJK_Megumi_Evo", SkinRGB = { 255, 214, 175 }, AssetIds = { 137194209870396, 92678610755954 } },
	{ Name = "Yuta (Rika Manifested)", UnitId = "JJK_Yuta_Evo", SkinRGB = { 255, 224, 195 }, AssetIds = { 131483293957581, 81556242454626 } },
	{ Name = "Gojo (Unlimited Void)", UnitId = "JJK_Gojo_Evo", SkinRGB = { 255, 224, 195 }, HeightScale = 1.04, AssetIds = { 98032645218655, 91604975341591, 5962476931, 136851027199889 } },
	{ Name = "Gojo (Endless)", UnitId = "JJK_Gojo_Evo2", SkinRGB = { 255, 224, 195 }, HeightScale = 1.06, AssetIds = { 13832915407, 89102709242660, 17198503985, 5962476931, 10648397049 } },
	{ Name = "Sukuna (Heian True Form)", UnitId = "JJK_Sukuna_Evo", SkinRGB = { 255, 204, 153 }, HeightScale = 1.20, WidthScale = 1.15, DepthScale = 1.15, AssetIds = { 93854185966457, 127365554084349, 108589174485398, 89050371388807 } },
	{ Name = "Toji Fushiguro (Craft)", UnitId = "JJK_Toji_Craft", SkinRGB = { 255, 204, 153 }, AssetIds = { 129930609392095, 90428659106422 } },
}

local unitCatalogByKey: { [string]: UnitCatalogAppearance } = {}
for _, preset in ipairs(unitCatalogPresets) do
	unitCatalogByKey[preset.Name] = preset
	if preset.UnitId then
		unitCatalogByKey[preset.UnitId] = preset
	end
end

GameConfig.UnitCatalogAppearances = {
	Presets = unitCatalogPresets,
	ByKey = unitCatalogByKey,
}

GameConfig.UnitSkillDurations = {
	-- World 1: Dragon Ball
	DB_Krillin = 2.40,
	DB_Yamcha = 2.60,
	DB_Tien = 2.70,
	DB_Piccolo = 2.90,
	DB_Gohan = 3.10,
	DB_Gohan_Evo = 3.50,
	DB_Trunks = 3.00,
	DB_Trunks_Evo = 3.50,
	DB_Vegeta = 3.40,
	DB_Vegeta_Evo = 3.60,
	DB_Goku = 4.00,
	DB_Goku_Evo = 3.80,
	DB_Broly = 3.50,
	DB_Broly_Evo = 3.80,
	DB_Vegito_Craft = 3.80,

	-- World 2: One Piece
	OP_Usopp = 2.40,
	OP_Chopper = 2.50,
	OP_Nami = 2.70,
	OP_Sanji = 3.00,
	OP_Law = 3.10,
	OP_Law_Evo = 3.50,
	OP_Zoro = 3.10,
	OP_Zoro_Evo = 3.60,
	OP_Shanks = 3.40,
	OP_Shanks_Evo = 3.70,
	OP_Luffy = 3.40,
	OP_Luffy_Evo = 3.80,
	OP_Kaido = 3.50,
	OP_Kaido_Evo = 3.80,
	OP_Roger_Craft = 3.80,

	-- World 3: Jujutsu Kaisen
	JJK_Miwa = 2.40,
	JJK_Miwa_Evo = 2.90,
	JJK_Panda = 2.50,
	JJK_Nobara = 2.70,
	JJK_Nobara_Evo = 3.20,
	JJK_Nanami = 3.00,
	JJK_Inumaki = 3.00,
	JJK_Megumi = 3.20,
	JJK_Megumi_Evo = 3.60,
	JJK_Yuji = 3.10,
	JJK_Yuji_Evo = 3.50,
	JJK_Yuji_Evo2 = 3.80,
	JJK_Yuta = 3.50,
	JJK_Yuta_Evo = 3.80,
	JJK_Gojo = 4.00,
	JJK_Gojo_Evo = 3.80,
	JJK_Gojo_Evo2 = 5.80,
	JJK_Sukuna = 3.70,
	JJK_Sukuna_Evo = 3.90,
	JJK_Toji_Craft = 3.80,
} :: { [string]: number }

GameConfig.RANGED_STANDOFF_UNITS = {
	DB_Tien = true,
	DB_Piccolo = true,
	DB_Gohan = true,
	DB_Gohan_Evo = true,
	DB_Vegeta = true,
	DB_Vegeta_Evo = true,
	DB_Goku = true,
	DB_Goku_Evo = true,
	DB_Broly = true,
	DB_Broly_Evo = true,
	DB_Vegito_Craft = true,
	OP_Usopp = true,
	OP_Nami = true,
	OP_Law = true,
	OP_Law_Evo = true,
	JJK_Nobara = true,
	JJK_Nobara_Evo = true,
	JJK_Inumaki = true,
	JJK_Megumi = true,
	JJK_Megumi_Evo = true,
	JJK_Yuta = true,
	JJK_Yuta_Evo = true,
	JJK_Gojo = true,
	JJK_Gojo_Evo = true,
	JJK_Gojo_Evo2 = true,
	JJK_Sukuna = true,
	JJK_Sukuna_Evo = true,
} :: { [string]: boolean }

function GameConfig.GetUnitSkillDuration(unitId: string): number
	local mapped = GameConfig.UnitSkillDurations[unitId]
	if mapped and mapped > 0 then
		return mapped
	end
	local def = GameConfig.Units[unitId]
	if def and def.SkillDuration and def.SkillDuration > 0 then
		return def.SkillDuration
	end
	return 1.35
end

function GameConfig.ComputeCombatEngagePos(
	enemyPos: Vector3,
	approachOrigin: Vector3,
	slotIndex: number,
	totalSlots: number,
	unitId: string?,
	isCastingSkill: boolean?
): Vector3
	local toOrigin = Vector3.new(approachOrigin.X - enemyPos.X, 0, approachOrigin.Z - enemyPos.Z)
	local dir = if toOrigin.Magnitude > 0.05 then toOrigin.Unit else Vector3.new(0, 0, 1)
	local right = Vector3.new(-dir.Z, 0, dir.X)

	local angle = 0
	if totalSlots > 1 then
		local halfSpread = math.rad(math.min(130, 34 * (totalSlots - 1)))
		local t = (slotIndex - 1) / (totalSlots - 1)
		angle = -halfSpread + (2 * halfSpread * t)
	end

	-- Ranged units fight up close (5.0-6.1 studs) for basic attacks and backstep to 16.0-18.5 studs only during skills
	local useRangedStandoff = (isCastingSkill == true)
		and (unitId ~= nil)
		and (GameConfig.RANGED_STANDOFF_UNITS[unitId] == true)
	local engageRadius = if useRangedStandoff
		then math.min(18.5, 16.0 + ((slotIndex % 3) * 1.1))
		else (5.0 + ((slotIndex % 2) * 1.1))
	local offset = (dir * math.cos(angle) + right * math.sin(angle)) * engageRadius
	return enemyPos + offset
end

-- ============================================================================
-- IDLE AFK UNIT MINE, TOWER SHOP, SELL VALUES & UNIT TACTICAL ROLES
-- ============================================================================
GameConfig.IdleMine = {
	Zones = {
		[1] = {
			ZoneIndex = 1, Name = "Saiyan Crater", RequiredClearedFloor = 0,
			MaxSlotsInZone = 4, BonusWorldId = "DragonBall", WorldBonusMult = 1.50,
			PrimaryOreId = "CopperOre", BaseTowerCoinPerPowerHr = 12, BaseOrePerPowerHr = 0.65, BaseExpPerPowerHr = 0.25,
			Center = Vector3.new(0, 5, 1380),
		},
		[2] = {
			ZoneIndex = 2, Name = "Grand Sea Reef", RequiredClearedFloor = 10,
			MaxSlotsInZone = 4, BonusWorldId = "OnePiece", WorldBonusMult = 1.50,
			PrimaryOreId = "IronOre", BaseTowerCoinPerPowerHr = 24, BaseOrePerPowerHr = 0.60, BaseExpPerPowerHr = 0.45,
			Center = Vector3.new(0, 5, 1435),
		},
		[3] = {
			ZoneIndex = 3, Name = "Cursed Cavern", RequiredClearedFloor = 20,
			MaxSlotsInZone = 4, BonusWorldId = "JujutsuKaisen", WorldBonusMult = 1.50,
			PrimaryOreId = "MythrilOre", BaseTowerCoinPerPowerHr = 45, BaseOrePerPowerHr = 0.55, BaseExpPerPowerHr = 0.75,
			Center = Vector3.new(0, 5, 1490),
		},
		[4] = {
			ZoneIndex = 4, Name = "Multiverse Core", RequiredClearedFloor = 30,
			MaxSlotsInZone = 4, BonusWorldId = "ALL", WorldBonusMult = 1.25,
			PrimaryOreId = "CelestialOre", BaseTowerCoinPerPowerHr = 85, BaseOrePerPowerHr = 0.50, BaseExpPerPowerHr = 1.20,
			Center = Vector3.new(0, 5, 1545),
		},
	},
	RarityBasePower = {
		Common = 10,
		Uncommon = 14,
		Rare = 20,
		Epic = 30,
		Legendary = 45,
		Mythical = 65,
		Secret = 85,
		Craft = 80,
	} :: { [Types.Rarity]: number },
	StarMultipliers = {
		[1] = 1.0,
		[2] = 1.5,
		[3] = 2.2,
		[4] = 3.2,
		[5] = 4.5,
	} :: { [number]: number },
	StarMergeCosts = {
		-- Dupes required to reach next star (1->2: 1 dupe, 2->3: 2 dupes, 3->4: 3 dupes, 4->5: 4 dupes)
		[1] = { DupesRequired = 1, TowerCoinCost = 200 },
		[2] = { DupesRequired = 2, TowerCoinCost = 500 },
		[3] = { DupesRequired = 3, TowerCoinCost = 1200 },
		[4] = { DupesRequired = 4, TowerCoinCost = 2500 },
	} :: { [number]: { DupesRequired: number, TowerCoinCost: number } },
	MineLevelUpgrades = {
		[1] = { Level = 1, YieldMult = 1.00, TowerCoinCost = 0, OreId = "CopperOre", OreCount = 0 },
		[2] = { Level = 2, YieldMult = 1.25, TowerCoinCost = 1200, OreId = "CopperOre", OreCount = 15 },
		[3] = { Level = 3, YieldMult = 1.55, TowerCoinCost = 3200, OreId = "IronOre", OreCount = 20 },
		[4] = { Level = 4, YieldMult = 1.95, TowerCoinCost = 7500, OreId = "MythrilOre", OreCount = 25 },
		[5] = { Level = 5, YieldMult = 2.50, TowerCoinCost = 16000, OreId = "CelestialOre", OreCount = 30 },
	},
	StorageLevelUpgrades = {
		[1] = { Level = 1, CapHours = 8,  TowerCoinCost = 0, OreId = "CopperOre", OreCount = 0 },
		[2] = { Level = 2, CapHours = 10, TowerCoinCost = 1000, OreId = "CopperOre", OreCount = 12 },
		[3] = { Level = 3, CapHours = 12, TowerCoinCost = 2800, OreId = "IronOre", OreCount = 18 },
		[4] = { Level = 4, CapHours = 14, TowerCoinCost = 6500, OreId = "MythrilOre", OreCount = 22 },
		[5] = { Level = 5, CapHours = 16, TowerCoinCost = 14000, OreId = "CelestialOre", OreCount = 25 },
	},
}

-- TowerCoin Shop (Basic Items, Consumables, PotentialStone, Hammers)
GameConfig.TowerShop = {
	DamagePotion = { Id = "DamagePotion", Name = "Damage Potion (+20% Run DMG)", CostTowerCoin = 450, ItemType = "Material", Key = "DamagePotion", Amount = 1 },
	DropPotion = { Id = "DropPotion", Name = "Drop Potion (+30% Drop Rate)", CostTowerCoin = 400, ItemType = "Material", Key = "DropPotion", Amount = 1 },
	MineBoostPotion = { Id = "MineBoostPotion", Name = "Mine Boost Potion (2x 30m)", CostTowerCoin = 650, ItemType = "Material", Key = "MineBoostPotion", Amount = 1 },
	BuffRerollScroll = { Id = "BuffRerollScroll", Name = "Buff Reroll Scroll", CostTowerCoin = 350, ItemType = "Material", Key = "BuffRerollScroll", Amount = 1 },
	PotentialStone = { Id = "PotentialStone", Name = "Potential Stone (Reroll D-S)", CostTowerCoin = 1200, ItemType = "Material", Key = "PotentialStone", Amount = 1 },
	IronHammer = { Id = "IronHammer", Name = "Iron Forge Hammer", CostTowerCoin = 500, ItemType = "Material", Key = "IronHammer", Amount = 1 },
	MasterHammer = { Id = "MasterHammer", Name = "Master Forge Hammer", CostTowerCoin = 1400, ItemType = "Material", Key = "MasterHammer", Amount = 1 },
	ProtectionHammer = { Id = "ProtectionHammer", Name = "Protection Hammer (No Drop)", CostTowerCoin = 1800, ItemType = "Material", Key = "ProtectionHammer", Amount = 1 },
	ExpEssencePack = { Id = "ExpEssencePack", Name = "EXP Essence (x5)", CostTowerCoin = 600, ItemType = "Currency", Key = "ExpEssence", Amount = 5 },
}

-- Sell values (TowerCoin per unit) for Quick-Sell of Monster Drops & Surplus Ores
GameConfig.MaterialSellValues = {
	-- Ores
	CopperOre = 18, IronOre = 42, MythrilOre = 95, CelestialOre = 220,
	-- Bracket 1 Drops (Floors 1-10)
	SlimeGel = 22, GoblinEar = 28, BrokenDagger = 45, CrudeArrowhead = 35, BoneFragment = 40,
	-- Bracket 2 Drops (Floors 11-20)
	OrcTusk = 75, CrudeIronScrap = 65, IronBucklerShard = 85, CursedBone = 90, GhoulClaw = 95, MinotaurHorn = 220,
	-- Bracket 3 Drops (Floors 21-30)
	VampireFang = 145, BloodVial = 175, GargoyleWingStone = 155, TrollBlood = 165, Ectoplasm = 180, LordsBloodGem = 480,
	-- Bracket 4 Drops (Floors 31-40)
	BlackIronPlate = 260, ShadowEssence = 285, LichPhylacteryShard = 310, ObsidianCore = 320, AncientGrimoire = 680,
	-- Bracket 5 Drops (Floors 41-50)
	HellfireFang = 440, DemonHorn = 490, WyvernScale = 540, DragonScale = 950, DragonHeart = 1450,
} :: { [string]: number }

GameConfig.UnitSellValues = {
	Common = 60, Uncommon = 140, Rare = 320, Epic = 750, Legendary = 1800, Mythical = 4500, Secret = 10000, Craft = 10000,
} :: { [Types.Rarity]: number }

-- Assign Tactical Grid CombatRole & AttackRangeCells to all Anime Units
local TANK_UNIT_KEYS: { [string]: boolean } = {
	DB_Piccolo = true, DB_Broly = true, OP_Chopper = true, OP_Kaido = true, JJK_Panda = true,
}
local ASSASSIN_UNIT_KEYS: { [string]: boolean } = {
	DB_Trunks = true, OP_Sanji = true, OP_Zoro = true, OP_Shanks = true, JJK_Miwa = true, JJK_Toji_Craft = true,
}
for _, u in ipairs(unitList) do
	if GameConfig.RANGED_STANDOFF_UNITS[u.Id] then
		u.CombatRole = "Ranged"
		u.AttackRangeCells = 4
	elseif TANK_UNIT_KEYS[u.CharacterKey] then
		u.CombatRole = "Tank"
		u.AttackRangeCells = 1
	elseif ASSASSIN_UNIT_KEYS[u.CharacterKey] then
		u.CombatRole = "Assassin"
		u.AttackRangeCells = 1
	else
		u.CombatRole = "Fighter"
		u.AttackRangeCells = 1
	end
end

return GameConfig
