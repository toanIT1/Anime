--!strict

local Types = require(script.Parent.Types)
local TacticalRoster = require(script.Parent.TacticalRoster)
local TowerCurves = require(script.Parent.TowerCurves)
local EquipmentCatalog = require(script.Parent.EquipmentCatalog)

local GameConfig = {}

GameConfig.EquipmentCatalog = EquipmentCatalog

GameConfig.ServerLimits = {
	MaxPlayers = 12,
	DefaultUnitBagCapacity = 150,
	DefaultEquipBagCapacity = 100,
	DefaultSquadSlots = 4,
	GamepassExtraSquadSlots = 1, -- 4 base + 1 Gamepass = 5 max
	MaxSquadPresets = 5,
	MaxSoulTowerLevel = 60,
	MaxForgeLevel = 30,
	MaxEnhanceLevel = 7,
	TowerMaxFloor = 60,
	TowerBossInterval = 15,
	TowerCheckpointInterval = 15,
	MineZoneUnlockInterval = 20,
	HourlyBannerSeconds = 3600,
	DailyBPlusResetLimit = 5,
	DailyBPlusResetRobux = 2000,
	LeaderboardSyncIntervalSeconds = 90,
	AutosaveIntervalSeconds = 120,
}

GameConfig.SeriesOrder = { "DragonBall", "OnePiece", "JujutsuKaisen", "Multiverse" } :: { Types.AnimeSeries }
GameConfig.SeriesInfo = {
	DragonBall = {
		Id = "DragonBall" :: Types.AnimeSeries,
		DisplayName = "Dragon Ball",
		Color = Color3.fromRGB(88, 178, 112),
		IndexCompletionBonus = { DamagePct = 0.12, HPPct = 0.10, RewardGems = 250, RewardTowerCoin = 25000 },
	},
	OnePiece = {
		Id = "OnePiece" :: Types.AnimeSeries,
		DisplayName = "One Piece",
		Color = Color3.fromRGB(64, 152, 224),
		IndexCompletionBonus = { DamagePct = 0.18, HPPct = 0.15, RewardGems = 400, RewardTowerCoin = 65000 },
	},
	JujutsuKaisen = {
		Id = "JujutsuKaisen" :: Types.AnimeSeries,
		DisplayName = "Jujutsu Kaisen",
		Color = Color3.fromRGB(168, 85, 247),
		IndexCompletionBonus = { DamagePct = 0.25, HPPct = 0.20, RewardGems = 650, RewardTowerCoin = 150000 },
	},
	Multiverse = {
		Id = "Multiverse" :: Types.AnimeSeries,
		DisplayName = "Anime Multiverse",
		Color = Color3.fromRGB(238, 142, 58),
		IndexCompletionBonus = { DamagePct = 0.22, HPPct = 0.18, RewardGems = 550, RewardTowerCoin = 120000 },
	},
} :: { [Types.AnimeSeries]: {
	Id: Types.AnimeSeries, DisplayName: string, Color: Color3,
	IndexCompletionBonus: { DamagePct: number, HPPct: number, RewardGems: number, RewardTowerCoin: number },
} }

local lobbyAnchors = {
	Summon = Vector3.new(360, 140, -808),
	Tower = Vector3.new(360, 140, 84),
	Forge = Vector3.new(-416, 140, 0),
	Trials = Vector3.new(1101, 140, 0),
	Plaza = Vector3.new(360, 140, 96),
	Upgrade = Vector3.new(360, 140, 771),
}

GameConfig.Lobby = {
	SpawnPosition = lobbyAnchors.Plaza + Vector3.new(0, 5, 0),
	TowerPortalPosition = lobbyAnchors.Tower,
	UpgradePosition = lobbyAnchors.Upgrade,
	BannerAltarPosition = lobbyAnchors.Summon + Vector3.new(0, 4, -33),
}

GameConfig.LobbyTravel = {
	{ Id = "Summon", Name = "Summon Sanctuary", Hint = "Summon units", Icon = "Store_RemoteSummon", Zone = "SummonSanctuary", Point = lobbyAnchors.Summon, Face = -Vector3.zAxis },
	{ Id = "Tower", Name = "Central Tower", Hint = "Floor 1 entrance", Icon = "Achieve_Trial", Zone = "SpawnPlaza", Point = lobbyAnchors.Tower, Face = -Vector3.zAxis },
	{ Id = "Forge", Name = "Forge Island", Hint = "Weapons and equipment", Icon = "Item_MasterHammer", Zone = "ForgeIsland", Point = lobbyAnchors.Forge, Face = -Vector3.xAxis },
	{ Id = "Trials", Name = "Challenge Tower", Hint = "Play Hub: Tower & Raids", Icon = "Profile_BestFloor", Zone = "ChallengeTower", Point = lobbyAnchors.Trials, Face = Vector3.xAxis },
	{ Id = "Upgrade", Name = "Upgrade Island", Hint = "Traits, Soul Tower & Evolution", Icon = "Achieve_Trial", Zone = "UpgradeIsland", Point = lobbyAnchors.Upgrade, Face = Vector3.zAxis },
	{ Id = "Plaza", Name = "Spawn Plaza", Hint = "Return to the plaza", Icon = "Profile_Checkpoint", Zone = "SpawnPlaza", Point = lobbyAnchors.Plaza, Face = -Vector3.zAxis },
}

local function makeUnit(def: Types.UnitDefinition): Types.UnitDefinition
	local tactical = TacticalRoster[def.Id]
	if tactical then
		def.Role = tactical.Role
		def.AttackRangeType = tactical.AttackRangeType
		def.AttackRangeStuds = tactical.AttackRangeStuds
		def.TargetPriority = tactical.TargetPriority
		def.BaseHP = tactical.BaseHP
		def.BaseDamage = tactical.BaseDamage
		def.BaseSpeed = tactical.BaseSpeed
		def.CritRate = tactical.CritRate
		def.CritDamage = tactical.CritDamage
		def.Skill = tactical.Skill
		def.Passive = tactical.Passive
		def.SkillName = tactical.Skill.Name
		def.SkillDuration = tactical.Skill.Duration
		def.SkillTarget = if tactical.Skill.Shape == "Single" then "Single" else "AoE"
		local multSum = 0
		for _, hit in tactical.Skill.Hits do
			multSum += hit.Multiplier
		end
		def.SkillMultiplier = multSum
		def.SkillAoERadius = tactical.Skill.Radius or 0
		def.PassiveName = tactical.Passive.Name
		def.PassiveType = "Tactical"
		def.PassiveValue = 0
	end
	return def
end

-- 26 base units across four series for the hourly banner and Tower floors 1–60.
local unitList: { Types.UnitDefinition } = {
	makeUnit({
		Id = "Gojo", Name = "Gojo", Series = "JujutsuKaisen", CharacterKey = "Gojo",
		Rarity = "Mythical", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 1550, BaseDamage = 355, BaseSpeed = 24, CritRate = 0.18, CritDamage = 1.88,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(56, 189, 248), AccentColor = Color3.fromRGB(168, 85, 247),
	}),
	makeUnit({
		Id = "Sukuna", Name = "Sukuna", Series = "JujutsuKaisen", CharacterKey = "Sukuna",
		Rarity = "Secret", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 2650, BaseDamage = 580, BaseSpeed = 24, CritRate = 0.20, CritDamage = 1.98,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(220, 38, 38), AccentColor = Color3.fromRGB(24, 24, 32),
	}),
	makeUnit({
		Id = "Luffy", Name = "Luffy", Series = "OnePiece", CharacterKey = "Luffy",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 540, BaseDamage = 118, BaseSpeed = 20, CritRate = 0.12, CritDamage = 1.66,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(220, 52, 52), AccentColor = Color3.fromRGB(248, 204, 72),
	}),
	makeUnit({
		Id = "Zoro", Name = "Zoro", Series = "OnePiece", CharacterKey = "Zoro",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 520, BaseDamage = 126, BaseSpeed = 20, CritRate = 0.14, CritDamage = 1.70,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(46, 168, 92), AccentColor = Color3.fromRGB(168, 85, 247),
	}),
	makeUnit({
		Id = "Sanji", Name = "Sanji", Series = "OnePiece", CharacterKey = "Sanji",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 345, BaseDamage = 74, BaseSpeed = 21, CritRate = 0.10, CritDamage = 1.62,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(38, 44, 62), AccentColor = Color3.fromRGB(255, 168, 52),
	}),
	makeUnit({
		Id = "Dio", Name = "Dio", Series = "Multiverse", CharacterKey = "Dio",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 900, BaseDamage = 205, BaseSpeed = 22, CritRate = 0.16, CritDamage = 1.78,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(238, 198, 54), AccentColor = Color3.fromRGB(48, 180, 96),
	}),
	makeUnit({
		Id = "Goku", Name = "Goku", Series = "DragonBall", CharacterKey = "Goku",
		Rarity = "Mythical", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 1540, BaseDamage = 350, BaseSpeed = 24, CritRate = 0.18, CritDamage = 1.86,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(238, 114, 38), AccentColor = Color3.fromRGB(82, 182, 255),
	}),
	makeUnit({
		Id = "Vegeta", Name = "Vegeta", Series = "DragonBall", CharacterKey = "Vegeta",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 890, BaseDamage = 200, BaseSpeed = 22, CritRate = 0.15, CritDamage = 1.76,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(48, 86, 188), AccentColor = Color3.fromRGB(255, 214, 72),
	}),
	makeUnit({
		Id = "Ichigo", Name = "Ichigo", Series = "Multiverse", CharacterKey = "Ichigo",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 530, BaseDamage = 124, BaseSpeed = 21, CritRate = 0.13, CritDamage = 1.68,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(24, 26, 36), AccentColor = Color3.fromRGB(245, 124, 42),
	}),
	makeUnit({
		Id = "Aizen", Name = "Aizen", Series = "Multiverse", CharacterKey = "Aizen",
		Rarity = "Mythical", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 1520, BaseDamage = 345, BaseSpeed = 23, CritRate = 0.17, CritDamage = 1.85,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(236, 240, 248), AccentColor = Color3.fromRGB(138, 72, 220),
	}),
	makeUnit({
		Id = "Bulma", Name = "Bulma", Series = "DragonBall", CharacterKey = "Bulma",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 150, BaseDamage = 28, BaseSpeed = 17, CritRate = 0.06, CritDamage = 1.50,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(72, 188, 214), AccentColor = Color3.fromRGB(242, 132, 176),
	}),
	makeUnit({
		Id = "Chopper", Name = "Chopper", Series = "OnePiece", CharacterKey = "Chopper",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 175, BaseDamage = 25, BaseSpeed = 16, CritRate = 0.05, CritDamage = 1.50,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(238, 124, 166), AccentColor = Color3.fromRGB(110, 198, 255),
	}),
	makeUnit({
		Id = "Sakura", Name = "Sakura", Series = "Multiverse", CharacterKey = "Sakura",
		Rarity = "Uncommon", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 220, BaseDamage = 44, BaseSpeed = 18, CritRate = 0.07, CritDamage = 1.54,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(242, 116, 164), AccentColor = Color3.fromRGB(220, 48, 72),
	}),
	makeUnit({
		Id = "Neji", Name = "Neji", Series = "Multiverse", CharacterKey = "Neji",
		Rarity = "Uncommon", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 215, BaseDamage = 46, BaseSpeed = 19, CritRate = 0.09, CritDamage = 1.56,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(232, 236, 244), AccentColor = Color3.fromRGB(168, 184, 218),
	}),
	makeUnit({
		Id = "Muzan", Name = "Muzan", Series = "Multiverse", CharacterKey = "Muzan",
		Rarity = "Mythical", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 1580, BaseDamage = 348, BaseSpeed = 23, CritRate = 0.17, CritDamage = 1.86,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(34, 26, 42), AccentColor = Color3.fromRGB(220, 38, 78),
	}),
	makeUnit({
		Id = "Akainu", Name = "Akainu", Series = "OnePiece", CharacterKey = "Akainu",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 940, BaseDamage = 210, BaseSpeed = 20, CritRate = 0.14, CritDamage = 1.76,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(198, 38, 38), AccentColor = Color3.fromRGB(255, 116, 32),
	}),
	makeUnit({
		Id = "Garou", Name = "Garou", Series = "Multiverse", CharacterKey = "Garou",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 880, BaseDamage = 212, BaseSpeed = 23, CritRate = 0.16, CritDamage = 1.78,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(36, 38, 52), AccentColor = Color3.fromRGB(96, 182, 255),
	}),
	makeUnit({
		Id = "Saitama", Name = "Saitama", Series = "Multiverse", CharacterKey = "Saitama",
		Rarity = "Secret", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 2700, BaseDamage = 600, BaseSpeed = 25, CritRate = 0.22, CritDamage = 2.05,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(245, 206, 46), AccentColor = Color3.fromRGB(220, 42, 42),
	}),
	makeUnit({
		Id = "ZeroTwo", Name = "Zero Two", Series = "Multiverse", CharacterKey = "ZeroTwo",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 340, BaseDamage = 72, BaseSpeed = 20, CritRate = 0.10, CritDamage = 1.60,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(224, 48, 72), AccentColor = Color3.fromRGB(255, 168, 198),
	}),
	makeUnit({
		Id = "Genos", Name = "Genos", Series = "Multiverse", CharacterKey = "Genos",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 335, BaseDamage = 76, BaseSpeed = 20, CritRate = 0.11, CritDamage = 1.62,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(48, 54, 68), AccentColor = Color3.fromRGB(255, 186, 48),
	}),
	makeUnit({
		Id = "Gon", Name = "Gon", Series = "Multiverse", CharacterKey = "Gon",
		Rarity = "Uncommon", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 225, BaseDamage = 45, BaseSpeed = 19, CritRate = 0.08, CritDamage = 1.55,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(52, 176, 86), AccentColor = Color3.fromRGB(245, 196, 54),
	}),
	makeUnit({
		Id = "Killua", Name = "Killua", Series = "Multiverse", CharacterKey = "Killua",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 505, BaseDamage = 128, BaseSpeed = 23, CritRate = 0.14, CritDamage = 1.70,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(124, 204, 255), AccentColor = Color3.fromRGB(232, 240, 255),
	}),
	makeUnit({
		Id = "MrSatan", Name = "Mr. Satan", Series = "DragonBall", CharacterKey = "MrSatan",
		Rarity = "Common", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 160, BaseDamage = 26, BaseSpeed = 16, CritRate = 0.06, CritDamage = 1.50,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(156, 78, 52), AccentColor = Color3.fromRGB(238, 198, 72),
	}),
	makeUnit({
		Id = "MajinBuu", Name = "Majin Buu", Series = "DragonBall", CharacterKey = "MajinBuu",
		Rarity = "Legendary", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 960, BaseDamage = 198, BaseSpeed = 21, CritRate = 0.14, CritDamage = 1.75,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(245, 148, 192), AccentColor = Color3.fromRGB(242, 244, 250),
	}),
	makeUnit({
		Id = "Choso", Name = "Choso", Series = "JujutsuKaisen", CharacterKey = "Choso",
		Rarity = "Rare", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 355, BaseDamage = 75, BaseSpeed = 19, CritRate = 0.10, CritDamage = 1.62,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(148, 28, 42), AccentColor = Color3.fromRGB(232, 216, 196),
	}),
	makeUnit({
		Id = "KanekiKen", Name = "Kaneki Ken", Series = "Multiverse", CharacterKey = "KanekiKen",
		Rarity = "Epic", IsEvolvedForm = false, IsBaseIndexUnit = true,
		EvolvesTo = nil, EvolutionMaterial = nil, EvolutionMaterialCount = nil, EvolutionCoinCost = nil,
		BaseHP = 525, BaseDamage = 125, BaseSpeed = 21, CritRate = 0.13, CritDamage = 1.68,
		SkillName = "Basic Strike", SkillTarget = "Single", SkillMultiplier = 1.50, SkillAoERadius = 0, SkillDuration = 1.00,
		SkillHealPercent = nil, SkillStunSec = nil, SkillBleedPercent = nil, SkillBleedSec = nil,
		PassiveName = "Battle Spirit", PassiveType = "DamagePct", PassiveValue = 0.05,
		PrimaryColor = Color3.fromRGB(32, 32, 42), AccentColor = Color3.fromRGB(216, 38, 52),
	}),
}

GameConfig.Units = {} :: { [string]: Types.UnitDefinition }
for _, u in ipairs(unitList) do
	GameConfig.Units[u.Id] = u
	GameConfig.Units[u.Name] = u
end

GameConfig.CraftRecipes = {}

GameConfig.SecretExchange = {
	Sukuna = { ResultUnitId = "Sukuna", MaterialId = "CursedFinger", MaterialCount = 55, TowerCoinCost = 950000 },
	Saitama = { ResultUnitId = "Saitama", MaterialId = "SaiyanCore", MaterialCount = 55, TowerCoinCost = 950000 },
}

GameConfig.Gacha = {
	HourlyBannerRarities = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythical" } :: { Types.Rarity },
	GemCostSingle = 50,
	GemCostMulti = 450, -- 10x roll for 9x price
	RarityWeights = {
		{ Rarity = "Common" :: Types.Rarity, Weight = 45.0 },
		{ Rarity = "Uncommon" :: Types.Rarity, Weight = 30.0 },
		{ Rarity = "Rare" :: Types.Rarity, Weight = 15.0 },
		{ Rarity = "Epic" :: Types.Rarity, Weight = 7.0 },
		{ Rarity = "Legendary" :: Types.Rarity, Weight = 2.3 },
		{ Rarity = "Mythical" :: Types.Rarity, Weight = 0.7 },
	},
	PityThresholds = {
		Legendary = 40,
		Mythical = 180,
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
		Common = { TowerCoin = 1500, MaterialId = "CopperOre", MaterialCount = 5 },
		Uncommon = { TowerCoin = 4000, MaterialId = "IronOre", MaterialCount = 8 },
		Rare = { TowerCoin = 12000, MaterialId = "MythrilOre", MaterialCount = 8 },
		Epic = { TowerCoin = 35000, MaterialId = "MythrilOre", MaterialCount = 15 },
		Legendary = { TowerCoin = 95000, MaterialId = "CelestialOre", MaterialCount = 12 },
		Mythical = { TowerCoin = 220000, MaterialId = "CelestialOre", MaterialCount = 24 },
		Secret = { TowerCoin = 450000, MaterialId = "VoidCrystal", MaterialCount = 30 },
		Craft = { TowerCoin = 450000, MaterialId = "VoidCrystal", MaterialCount = 30 },
	},
	UnitSalvageValues = {
		Common = 120,
		Uncommon = 280,
		Rare = 750,
		Epic = 2200,
		Legendary = 7500,
		Mythical = 22000,
		Secret = 60000,
		Craft = 60000,
	} :: { [Types.Rarity]: number },
}

GameConfig.SoulTower = {
	MaxLevel = 60,
	MilestoneMaterials = {
		[15] = { MaterialId = "SaiyanCore", Amount = 2 },
		[30] = { MaterialId = "HakiCrystal", Amount = 3 },
		[45] = { MaterialId = "CursedFinger", Amount = 4 },
	} :: { [number]: { MaterialId: string, Amount: number } },
}

function GameConfig.SoulTower.GetUpgradeCost(currentLevel: number): (number, string?, number)
	local lvl = math.max(1, math.floor(currentLevel))
	local coinCost = TowerCurves.UpgradeCoin(lvl)
	local mat = GameConfig.SoulTower.MilestoneMaterials[lvl]
	if mat then
		return coinCost, mat.MaterialId, mat.Amount
	end
	return coinCost, nil, 0
end

-- 3 Mine Zones unlocking every 20 Tower Floors (Floor 1, Floor 21, Floor 41)
GameConfig.Mining = {
	RaritySpeedMultiplier = {
		Common = 1.00,
		Uncommon = 1.15,
		Rare = 1.35,
		Epic = 1.60,
		Legendary = 1.90,
		Mythical = 2.25,
		Secret = 2.75,
		Craft = 2.75,
	} :: { [string]: number },
	MaxStorageLevel = 10,
	MaxSpeedLevel = 10,
	MaxSlotLevel = 4, -- Starts at 2 slots, upgrades up to 5 worker units per zone
	Zones = {
		[1] = {
			ZoneIndex = 1,
			Name = "Iron Depths (Floor 1+)",
			UnlockFloor = 1,
			UnlockTowerCoin = 0,
			SpawnPosition = Vector3.new(-6000, 5, 1360),
			Ores = {
				{ OreId = "CopperOre", BasePerMinPerUnit = 3.0, Color = Color3.fromRGB(196, 118, 68) },
				{ OreId = "IronOre", BasePerMinPerUnit = 1.8, Color = Color3.fromRGB(158, 168, 182) },
			},
			NodePositions = {
				Vector3.new(-6022, 4, 1385),
				Vector3.new(-6007, 4, 1392),
				Vector3.new(-5992, 4, 1392),
				Vector3.new(-5978, 4, 1385),
				Vector3.new(-6000, 4, 1372),
			},
		},
		[2] = {
			ZoneIndex = 2,
			Name = "Mythril Gorge (Floor 21+)",
			UnlockFloor = 21,
			UnlockTowerCoin = 15000,
			SpawnPosition = Vector3.new(-6000, 5, 1520),
			Ores = {
				{ OreId = "MythrilOre", BasePerMinPerUnit = 2.6, Color = Color3.fromRGB(78, 196, 224) },
				{ OreId = "CobaltOre", BasePerMinPerUnit = 1.4, Color = Color3.fromRGB(88, 128, 255) },
			},
			NodePositions = {
				Vector3.new(-6022, 4, 1545),
				Vector3.new(-6007, 4, 1552),
				Vector3.new(-5992, 4, 1552),
				Vector3.new(-5978, 4, 1545),
				Vector3.new(-6000, 4, 1532),
			},
		},
		[3] = {
			ZoneIndex = 3,
			Name = "Void Abyss (Floor 41+)",
			UnlockFloor = 41,
			UnlockTowerCoin = 110000,
			SpawnPosition = Vector3.new(-6000, 5, 1680),
			Ores = {
				{ OreId = "CelestialOre", BasePerMinPerUnit = 2.2, Color = Color3.fromRGB(224, 138, 255) },
				{ OreId = "VoidCrystal", BasePerMinPerUnit = 1.1, Color = Color3.fromRGB(168, 56, 235) },
			},
			NodePositions = {
				Vector3.new(-6022, 4, 1705),
				Vector3.new(-6007, 4, 1712),
				Vector3.new(-5992, 4, 1712),
				Vector3.new(-5978, 4, 1705),
				Vector3.new(-6000, 4, 1692),
			},
		},
	},
	Ores = {
		CopperOre = { Name = "Copper Ore", Tier = 1, Color = Color3.fromRGB(196, 118, 68) },
		IronOre = { Name = "Iron Ore", Tier = 1, Color = Color3.fromRGB(158, 168, 182) },
		MythrilOre = { Name = "Mythril Ore", Tier = 2, Color = Color3.fromRGB(78, 196, 224) },
		CobaltOre = { Name = "Cobalt Ore", Tier = 2, Color = Color3.fromRGB(88, 128, 255) },
		CelestialOre = { Name = "Celestial Ore", Tier = 3, Color = Color3.fromRGB(224, 138, 255) },
		VoidCrystal = { Name = "Void Crystal", Tier = 3, Color = Color3.fromRGB(168, 56, 235) },
	},
}

function GameConfig.Mining.GetZoneSlotCap(slotLevel: number): number
	return math.clamp(1 + math.max(1, math.floor(slotLevel)), 2, 5)
end

function GameConfig.Mining.GetZoneStorageCap(zoneIndex: number, storageLevel: number): number
	local base = if zoneIndex == 1 then 80 elseif zoneIndex == 2 then 70 else 60
	return base + (math.max(1, math.floor(storageLevel)) - 1) * 45
end

function GameConfig.Mining.GetSpeedMultiplier(speedLevel: number): number
	return 1 + (math.max(1, math.floor(speedLevel)) - 1) * 0.25
end

function GameConfig.Mining.GetUpgradeCost(zoneIndex: number, statType: string, currentLevel: number): number
	local tierMult = if zoneIndex == 1 then 1 elseif zoneIndex == 2 then 4.5 else 16
	local base = if statType == "SlotLevel" then 2500 elseif statType == "StorageLevel" then 1200 else 1500
	return math.floor(base * tierMult * (1.55 ^ (math.max(1, currentLevel) - 1)))
end

GameConfig.Consumables = {
	LuckPotion_30m = { Name = "Fortune Draught", DurationSec = 1800, Target = "Self" },
	DamagePotion_30m = { Name = "Battle Draught", DurationSec = 1800, Target = "Self" },
	CoinPotion_30m = { Name = "Prosperity Draught", DurationSec = 1800, Target = "Self" },
	SwiftnessElixir_30m = { Name = "Swiftness Elixir", DurationSec = 1800, Target = "Self" },
	BossSlayerTonic_30m = { Name = "Boss Slayer Tonic", DurationSec = 1800, Target = "Self" },
	ForgeProtectionScroll = { Name = "Forge Protection Scroll", Target = "Equipment" },
	StatRerollCrystal = { Name = "Stat Reroll Crystal", Target = "Unit" },
	PotentialScroll = { Name = "Potential Scroll", Target = "Unit" },
	BattleDropPack_Fire = { Name = "Inferno Drop Pack (+3)", Target = "BattleSupply" },
	BattleDropPack_Frost = { Name = "Glacier Drop Pack (+3)", Target = "BattleSupply" },
	BattleDropPack_Storm = { Name = "Storm Energy Pack (+3)", Target = "BattleSupply" },
	ChapterSupplyCrate = { Name = "Chapter Supply Crate", Target = "Crate" },
	BossRelicCrate = { Name = "Boss Relic Crate", Target = "Crate" },
} :: Types.Consumables

-- Three craftable slots (Weapon, Necklace, Relic).
GameConfig.Forge = {
	SavedSlots = { "Weapon", "Necklace", "Relic" } :: { Types.EquipmentSlot },
	Slots = { "Weapon", "Necklace", "Relic" } :: { Types.EquipmentSlot },
	MaxForgeLevel = 30,
	ForgeLevelStatBonusPerLevel = 0.05, -- +5% Base Stat per Forge Level
	MaterialTiers = {
		[1] = {
			Tier = 1,
			Name = "Tier 1 (Iron & Copper)",
			RequiredForgeLevel = 1,
			RequiredTowerFloor = 1,
			TowerCoinCost = 1800,
			PrimaryOre = "CopperOre",
			SecondaryOre = "IronOre",
			CraftMaterials = { CopperOre = 10, IronOre = 6 } :: { [string]: number },
			ForgeXP = 25,
			SalvageTowerCoin = 750,
			SalvageOreId = "CopperOre",
			SalvageOreCount = 4,
			Templates = {
				Weapon = { EquipId = "Wep_T1_IronBlade", Name = "Forged Iron Blade", BaseStat = 45 },
				Necklace = { EquipId = "Neck_T1_CopperCharm", Name = "Copper Rune Charm", BaseStat = 35 },
				Relic = { EquipId = "Relic_T1_BloodVial", Name = "Blood Vial", BaseStat = 30 },
			} :: { [Types.EquipmentSlot]: { EquipId: string, Name: string, BaseStat: number } },
		},
		[2] = {
			Tier = 2,
			Name = "Tier 2 (Mythril & Cobalt)",
			RequiredForgeLevel = 3,
			RequiredTowerFloor = 21,
			TowerCoinCost = 14000,
			PrimaryOre = "MythrilOre",
			SecondaryOre = "CobaltOre",
			CraftMaterials = { MythrilOre = 12, CobaltOre = 8 } :: { [string]: number },
			ForgeXP = 65,
			SalvageTowerCoin = 5500,
			SalvageOreId = "MythrilOre",
			SalvageOreCount = 5,
			Templates = {
				Weapon = { EquipId = "Wep_T2_MythrilCleaver", Name = "Mythril Soul Cleaver", BaseStat = 155 },
				Necklace = { EquipId = "Neck_T2_MythrilPendant", Name = "Mythril Spirit Pendant", BaseStat = 120 },
				Relic = { EquipId = "Relic_T2_Bastion", Name = "Bastion Seal", BaseStat = 95 },
			} :: { [Types.EquipmentSlot]: { EquipId: string, Name: string, BaseStat: number } },
		},
		[3] = {
			Tier = 3,
			Name = "Tier 3 (Celestial & Void)",
			RequiredForgeLevel = 6,
			RequiredTowerFloor = 41,
			TowerCoinCost = 85000,
			PrimaryOre = "CelestialOre",
			SecondaryOre = "VoidCrystal",
			CraftMaterials = { CelestialOre = 14, VoidCrystal = 8 } :: { [string]: number },
			ForgeXP = 150,
			SalvageTowerCoin = 32000,
			SalvageOreId = "CelestialOre",
			SalvageOreCount = 6,
			Templates = {
				Weapon = { EquipId = "Wep_T3_CelestialEdge", Name = "Celestial Void Edge", BaseStat = 420 },
				Necklace = { EquipId = "Neck_T3_VoidHeart", Name = "Void Sovereign Heart", BaseStat = 320 },
				Relic = { EquipId = "Relic_T3_StarDial", Name = "Star Dial", BaseStat = 260 },
			} :: { [Types.EquipmentSlot]: { EquipId: string, Name: string, BaseStat: number } },
		},
	},
	NecklaceEffects = {
		{ Id = "Neck_Vampiric", Name = "Lifesteal Edge", DamagePct = 0.08, HPPct = 0.00, CritRateBonus = 0.00 },
		{ Id = "Neck_Precision", Name = "Eagle Precision", DamagePct = 0.04, HPPct = 0.00, CritRateBonus = 0.08 },
		{ Id = "Neck_Vitality", Name = "Titan Heart", DamagePct = 0.00, HPPct = 0.18, CritRateBonus = 0.00 },
		{ Id = "Neck_Berserker", Name = "Berserk Crest", DamagePct = 0.15, HPPct = 0.05, CritRateBonus = 0.04 },
	},
	Hammers = {
		IronHammer = { Id = "IronHammer", Name = "Iron Forge Hammer", SuccessBonus = 10 },
		MasterHammer = { Id = "MasterHammer", Name = "Master Forge Hammer", SuccessBonus = 20 },
		AstralHammer = { Id = "AstralHammer", Name = "Astral Forge Hammer", SuccessBonus = 35 },
	},
	-- +0 -> +7 Base Enhance Costs (multiplied by Tier multiplier & uses item's own Tier Ores)
	EnhanceBaseCosts = {
		[0] = { BaseTowerCoin = 900, PrimaryOreCount = 3, SecondaryOreCount = 1 },
		[1] = { BaseTowerCoin = 1600, PrimaryOreCount = 5, SecondaryOreCount = 2 },
		[2] = { BaseTowerCoin = 2800, PrimaryOreCount = 7, SecondaryOreCount = 3 },
		[3] = { BaseTowerCoin = 5000, PrimaryOreCount = 10, SecondaryOreCount = 5 },
		[4] = { BaseTowerCoin = 8800, PrimaryOreCount = 14, SecondaryOreCount = 7 },
		[5] = { BaseTowerCoin = 15000, PrimaryOreCount = 18, SecondaryOreCount = 10 },
		[6] = { BaseTowerCoin = 26000, PrimaryOreCount = 24, SecondaryOreCount = 14 },
	},
	EnhanceTierCoinMultiplier = {
		[1] = 1.0,
		[2] = 3.5,
		[3] = 10.0,
	},
	-- Strictly 3 outcomes (+0 -> +7): Fail (-1), Maintain (0), Success (+1)
	EnhanceMatrix = {
		[0] = { Fail = 0, Maintain = 10, Success = 90 },
		[1] = { Fail = 0, Maintain = 20, Success = 80 },
		[2] = { Fail = 10, Maintain = 25, Success = 65 },
		[3] = { Fail = 18, Maintain = 30, Success = 52 },
		[4] = { Fail = 26, Maintain = 32, Success = 42 },
		[5] = { Fail = 34, Maintain = 34, Success = 32 },
		[6] = { Fail = 42, Maintain = 36, Success = 22 },
	},
}

function GameConfig.Forge.GetRequiredForgeXP(forgeLevel: number): number
	return math.floor(80 * (1.28 ^ (math.max(1, forgeLevel) - 1)))
end

function GameConfig.Forge.GetEnhanceCost(tier: number, enhanceLevel: number): { TowerCoin: number, PrimaryOreId: string, PrimaryOreCount: number, SecondaryOreId: string, SecondaryOreCount: number }?
	local tierCfg = GameConfig.Forge.MaterialTiers[tier]
	local lvlCfg = GameConfig.Forge.EnhanceBaseCosts[enhanceLevel]
	if not tierCfg or not lvlCfg then
		return nil
	end
	local coinMult = GameConfig.Forge.EnhanceTierCoinMultiplier[tier] or 1.0
	return {
		TowerCoin = math.floor(lvlCfg.BaseTowerCoin * coinMult + 0.5),
		PrimaryOreId = tierCfg.PrimaryOre,
		PrimaryOreCount = lvlCfg.PrimaryOreCount,
		SecondaryOreId = tierCfg.SecondaryOre,
		SecondaryOreCount = lvlCfg.SecondaryOreCount,
	}
end

-- Endless Tactical Tower (v1 Floors 1 -> 60)
GameConfig.Tower = {
	MaxFloor = 60,
	BossInterval = 15,
	Checkpoints = { 1, 16, 31, 46 },
	Grid = {
		Rows = 6,
		Cols = 10,
		PlayerMaxCol = 5,
		TileSize = 6.5,
	},
	RoomWeights = {
		Monster = 62,
		Event = 23,
		TreasureChallenge = 15,
	},
	ObstacleLayouts = {
		{
			Id = "TwinPillars",
			Name = "Twin Obsidian Pillars",
			Cells = { { Row = 2, Col = 4 }, { Row = 5, Col = 4 }, { Row = 2, Col = 7 }, { Row = 5, Col = 7 } },
		},
		{
			Id = "CenterMonolith",
			Name = "Central Monolith",
			Cells = { { Row = 3, Col = 5 }, { Row = 4, Col = 5 }, { Row = 3, Col = 6 }, { Row = 4, Col = 6 } },
		},
		{
			Id = "ChokepointGate",
			Name = "Ancient Chokepoint",
			Cells = { { Row = 1, Col = 5 }, { Row = 2, Col = 5 }, { Row = 5, Col = 5 }, { Row = 6, Col = 5 } },
		},
		{
			Id = "DiagonalCover",
			Name = "Diagonal Ruins",
			Cells = { { Row = 2, Col = 3 }, { Row = 3, Col = 5 }, { Row = 4, Col = 6 }, { Row = 5, Col = 8 } },
		},
		{
			Id = "SplitBarricades",
			Name = "Split Barricades",
			Cells = { { Row = 1, Col = 4 }, { Row = 3, Col = 4 }, { Row = 4, Col = 7 }, { Row = 6, Col = 7 } },
		},
		{
			Id = "FortressCorners",
			Name = "Bastion Corners",
			Cells = { { Row = 1, Col = 5 }, { Row = 6, Col = 5 }, { Row = 2, Col = 8 }, { Row = 5, Col = 8 } },
		},
		{
			Id = "CrossMaze",
			Name = "Shattered Cross",
			Cells = { { Row = 2, Col = 5 }, { Row = 5, Col = 5 }, { Row = 3, Col = 3 }, { Row = 4, Col = 8 } },
		},
		{
			Id = "SideFlanks",
			Name = "Flank Walls",
			Cells = { { Row = 1, Col = 3 }, { Row = 1, Col = 6 }, { Row = 6, Col = 3 }, { Row = 6, Col = 6 } },
		},
	},
	Bosses = {
		[15] = {
			BossId = "Boss_IronComet", Name = "Iron Comet", Series = "DragonBall", Color = GameConfig.SeriesInfo.DragonBall.Color,
			BonusTowerCoin = 2500, BonusGems = 15, EvoMaterial = "SaiyanCore", EvoMaterialCount = 2,
			SecretDropUnitId = "Saitama", SecretDropChance = 0.001,
		},
		[30] = {
			BossId = "Boss_TideMarshal", Name = "Tide Marshal", Series = "OnePiece", Color = GameConfig.SeriesInfo.OnePiece.Color,
			BonusTowerCoin = 7500, BonusGems = 30, EvoMaterial = "HakiCrystal", EvoMaterialCount = 3,
			SecretDropUnitId = "Sukuna", SecretDropChance = 0.002,
		},
		[45] = {
			BossId = "Boss_VeilKeeper", Name = "Veil Keeper", Series = "JujutsuKaisen", Color = GameConfig.SeriesInfo.JujutsuKaisen.Color,
			BonusTowerCoin = 16000, BonusGems = 45, EvoMaterial = "CursedFinger", EvoMaterialCount = 4,
			SecretDropUnitId = "Sukuna", SecretDropChance = 0.0035,
		},
		[60] = {
			BossId = "Boss_StarEater", Name = "Star Eater", Series = "Multiverse", Color = GameConfig.SeriesInfo.Multiverse.Color,
			BonusTowerCoin = 32000, BonusGems = 70, EvoMaterial = "CursedFinger", EvoMaterialCount = 5,
			SecretDropUnitId = "Saitama", SecretDropChance = 0.005,
		},
	} :: { [number]: Types.TowerBoss },
	Events = {
		{ Id = "BlessingShrine", Name = "Ancient Blessing Shrine", Category = "Buff", Description = "Choose 1 of 3 permanent run blessings for this climb." },
		{ Id = "ArcaneGridTiles", Name = "Arcane Grid Tiles", Category = "Tactical", Description = "Next floor spawns 2 empowered Rune Tiles (+60% DMG / +50% HP)." },
		{ Id = "PhantomAlly", Name = "Phantom Reinforcements", Category = "Tactical", Description = "Borrow a temporary Mythical ally (+1 extra slot) for 3 floors." },
		{ Id = "HyperchargeSeal", Name = "Hypercharge Seal", Category = "Tactical", Description = "Ultimates charge 2x faster (4 attacks instead of 8) for 3 floors." },
		{ Id = "SiegeBreaker", Name = "Siege Breaker Sanctuary", Category = "Tactical", Description = "Units strike over obstacles and gain +25% AoE for 5 floors." },
		{ Id = "WanderingMerchant", Name = "Wandering Merchant", Category = "Economy", Description = "Spend TowerCoin on discounted run buffs, ores, or Gems." },
		{ Id = "HiddenCrystalVein", Name = "Hidden Crystal Vein", Category = "Economy", Description = "Harvest a cluster of high-tier Mine ores & TowerCoin." },
		{ Id = "MysteryVault", Name = "3-Chest Mystery Vault", Category = "Economy", Description = "Pick 1 of 3 locked chests (Copper, Silver, or risky Gold)." },
		{ Id = "NomadBlacksmith", Name = "Nomad Blacksmith", Category = "Economy", Description = "Free guaranteed +1 Enhance (max +7) on an equipped item, or gain ores." },
		{ Id = "CoinFountain", Name = "TowerCoin Fountain", Category = "Economy", Description = "Toss TowerCoin for a chance at 2x-3x TowerCoin, Gems, or a buff." },
		{ Id = "CursedAltar", Name = "Cursed Altar", Category = "Risk", Description = "Accept a 3-floor curse (stronger enemies or fewer tiles) for Gems + huge buff." },
		{ Id = "MimicAmbush", Name = "Mimic Ambush", Category = "Risk", Description = "A disguised chest erupts into an Elite Mimic! Defeat it for 2x loot." },
		{ Id = "SuddenDeath", Name = "Sudden Death Arena", Category = "Risk", Description = "20s blitz: both sides deal +100% damage. Win for a large Gem payout." },
		{ Id = "WheelOfFate", Name = "Wheel of Fate", Category = "Risk", Description = "Spin free for Gems, TowerCoin, Ores, or a forced Elite duel." },
		{ Id = "PactOfGreed", Name = "Pact of Greed", Category = "Risk", Description = "Lose 25% Max HP for 3 floors to gain +150% TowerCoin drops." },
		{ Id = "RiftSummonGate", Name = "Rift Summon Gate", Category = "Special", Description = "Pay TowerCoin or Gems for a chance at a Secret or Rare-Mythical Unit." },
		{ Id = "MirrorDuel", Name = "Mirror Illusion Duel", Category = "Special", Description = "Battle shadow clones of your own squad for Gems & Evolution materials." },
		{ Id = "SpeedBlitz", Name = "15s Speed Blitz", Category = "Special", Description = "Clear a swarm in 15 seconds to earn scaling TowerCoin & Gems." },
		{ Id = "SoulEcho", Name = "Soul Echo Pedestal", Category = "Special", Description = "Gain +10 temporary Soul Tower Levels for the rest of this climb." },
		{ Id = "LoneWolfTrial", Name = "Lone Wolf Statue", Category = "Special", Description = "Fight the next floor with max 2 Units for 3x rewards, or take safe coins." },
	},
}

function GameConfig.Tower.BuildEnemyPools(): { [Types.AnimeSeries]: { string } }
	local pools: { [Types.AnimeSeries]: { string } } = {}
	for series in GameConfig.SeriesInfo do
		pools[series] = {}
	end
	for id, def in GameConfig.Units do
		local pool = pools[def.Series]
		if pool and def.Id == id and def.IsBaseIndexUnit and not def.IsEvolvedForm then
			table.insert(pool, id)
		end
	end
	for _, pool in pools do
		table.sort(pool)
	end
	return pools
end

function GameConfig.Tower.GetFloorEnemyStats(floor: number, roomType: Types.TowerRoomType): (number, number, number)
	return TowerCurves.GetFloorEnemyStats(floor, roomType)
end

function GameConfig.Tower.GetFloorClearRewards(floor: number, roomType: Types.TowerRoomType): (number, number)
	return TowerCurves.GetFloorClearRewards(floor, roomType)
end

GameConfig.Achievements = {
	Playtime = {
		Branch = "Playtime" :: Types.AchievementBranch,
		Title = "Veteran Timekeeper",
		RewardStatLabel = "Banner Luck Bonus",
		Tiers = {
			{ Threshold = 600, BonusValue = 0.05, GemsReward = 50 },
			{ Threshold = 3600, BonusValue = 0.12, GemsReward = 150 },
			{ Threshold = 18000, BonusValue = 0.25, GemsReward = 400 },
		},
	},
	Kills = {
		Branch = "Kills" :: Types.AchievementBranch,
		Title = "Tower Slayer",
		RewardStatLabel = "Global Squad Damage",
		Tiers = {
			{ Threshold = 50, BonusValue = 0.05, GemsReward = 50 },
			{ Threshold = 300, BonusValue = 0.12, GemsReward = 150 },
			{ Threshold = 1500, BonusValue = 0.25, GemsReward = 450 },
		},
	},
	TowerFloor = {
		Branch = "TowerFloor" :: Types.AchievementBranch,
		Title = "Tower Conqueror",
		RewardStatLabel = "TowerCoin Drop Bonus",
		Tiers = {
			{ Threshold = 15, BonusValue = 0.10, GemsReward = 120 },
			{ Threshold = 30, BonusValue = 0.22, GemsReward = 260 },
			{ Threshold = 60, BonusValue = 0.40, GemsReward = 650 },
		},
	},
	Summons = {
		Branch = "Summons" :: Types.AchievementBranch,
		Title = "Grand Summoner",
		RewardStatLabel = "Unit Bag Capacity",
		Tiers = {
			{ Threshold = 25, BagBonus = 25, GemsReward = 50 },
			{ Threshold = 150, BagBonus = 75, GemsReward = 150 },
			{ Threshold = 600, BagBonus = 150, GemsReward = 450 },
		},
	},
	TowerBosses = {
		Branch = "TowerBosses" :: Types.AchievementBranch,
		Title = "Boss Vanguard",
		RewardStatLabel = "Squad Max HP %",
		Tiers = {
			{ Threshold = 3, BonusValue = 0.08, GemsReward = 90 },
			{ Threshold = 12, BonusValue = 0.18, GemsReward = 240 },
			{ Threshold = 35, BonusValue = 0.35, GemsReward = 600 },
		},
	},
	UnitIndex = {
		Branch = "UnitIndex" :: Types.AchievementBranch,
		Title = "Unit Collector",
		RewardStatLabel = "Global Squad DMG & HP",
		Tiers = {
			{ Threshold = 5, BonusValue = 0.05, GemsReward = 100 },
			{ Threshold = 12, BonusValue = 0.12, GemsReward = 250 },
			{ Threshold = 20, BonusValue = 0.20, GemsReward = 500 },
			{ Threshold = 26, BonusValue = 0.35, GemsReward = 1000 },
		},
	},
}

GameConfig.Monetization = {
	GroupId = 0,
	Gamepasses = {
		GP_ExtraSquadSlots = { Key = "GP_ExtraSquadSlots", GamepassId = 100001, Name = "+1 Squad Slot", Robux = 399, Description = "Deploy 5 Units instead of 4 on the Tower Tactical Grid." },
		GP_RemoteEggAndMulti = { Key = "GP_RemoteEggAndMulti", GamepassId = 100002, Name = "Remote Summon & Multi", Robux = 449, Description = "Open Hourly Banner anywhere and summon 10x faster." },
		GP_LuckyMiner = { Key = "GP_LuckyMiner", GamepassId = 100003, Name = "Lucky Harvester", Robux = 249, Description = "1.5x Raid Material & AFK Dispatch yield (fair boost)." },
	},
	DevProducts = {
		DP_ShopMythicUnit = { Key = "DP_ShopMythicUnit", ProductId = 200001, Name = "Special Mythic Bundle (Goku)", Robux = 799, GrantUnitId = "Goku" },
		DP_LuckPotion30m = { Key = "DP_LuckPotion30m", ProductId = 200002, Name = "2x Luck Potion (30m)", Robux = 99, BuffKey = "LuckBuff", BonusValue = 1.0, DurationSec = 1800 },
		DP_DamagePotion30m = { Key = "DP_DamagePotion30m", ProductId = 200003, Name = "2x Damage Potion (30m)", Robux = 99, BuffKey = "DamageBuff", BonusValue = 1.0, DurationSec = 1800 },
		DP_ServerBuff15m = { Key = "DP_ServerBuff15m", ProductId = 200005, Name = "Server-Wide +50% Luck & Damage (15m)", Robux = 299, DurationSec = 900 },
		DP_ResourceBundle = { Key = "DP_ResourceBundle", ProductId = 200006, Name = "Starter Tower Pack", Robux = 199, TowerCoin = 50000, Gems = 500 },
		DP_ResetPotentialBPlus = { Key = "DP_ResetPotentialBPlus", ProductId = 200008, Name = "Guaranteed B+ Potential Reset (Max 5/day)", Robux = 2000 },
	},
}

GameConfig.Retention = {
	DailyLoginRewards = {
		[1] = { TowerCoin = 2500, Gems = 60 },
		[2] = { TowerCoin = 5500, Gems = 90, MaterialId = "IronOre", MaterialCount = 12 },
		[3] = { TowerCoin = 10000, Gems = 130, MaterialId = "IronHammer", MaterialCount = 1 },
		[4] = { TowerCoin = 18000, Gems = 175, MaterialId = "MythrilOre", MaterialCount = 10 },
		[5] = { TowerCoin = 32000, Gems = 240, MaterialId = "IronHammer", MaterialCount = 2 },
		[6] = { TowerCoin = 55000, Gems = 320, MaterialId = "CelestialOre", MaterialCount = 8 },
		[7] = { TowerCoin = 120000, Gems = 650, MaterialId = "MasterHammer", MaterialCount = 1 },
	},
	OnlineMilestones = {
		[1] = { Seconds = 300, TowerCoin = 1500, Gems = 40 },
		[2] = { Seconds = 900, TowerCoin = 4000, Gems = 75 },
		[3] = { Seconds = 1800, TowerCoin = 9000, Gems = 120, MaterialId = "CopperOre", MaterialCount = 15 },
		[4] = { Seconds = 2700, TowerCoin = 16000, Gems = 175, MaterialId = "MythrilOre", MaterialCount = 10 },
		[5] = { Seconds = 3600, TowerCoin = 28000, Gems = 250, MaterialId = "IronHammer", MaterialCount = 1 },
		[6] = { Seconds = 5400, TowerCoin = 55000, Gems = 450, MaterialId = "MasterHammer", MaterialCount = 1 },
	},
	Codes = {
		RELEASE2026 = { TowerCoin = 10000, Gems = 200, Description = "Tower v2 Launch" },
		TOWERV2 = { TowerCoin = 25000, Gems = 350, MaterialId = "IronHammer", MaterialCount = 1, Description = "Tower Overhaul Gift" },
		THIENMENH = { TowerCoin = 15000, Gems = 200, MaterialId = "IronHammer", MaterialCount = 1, Description = "Potential S Blessing" },
		ANGUYET = {
			TowerCoin = 999999999,
			Gems = 999999,
			UnlockAllDevTestKit = true,
			Description = "Full Tester Kit (100% Items, All Units, +7 Tier3 Gear & Relics, Forge Lv30, Mine 1-3, Tower 60, Soul Lv60 & Passes)",
		},
	},
	GroupReward = {
		TowerCoin = 12000,
		Gems = 200,
	},
	UpdateLog = {
		{
			Version = "v2.0 Tower Overhaul",
			Date = "2026-11-29",
			Highlights = {
				"New Tactical Tower Core Mode (Floors 1-60): Free 6x10 Grid, Obstacles, Isometric 45-60 deg Camera & Direct View!",
				"20 Randomized Event Floors, Treasure Challenge Rooms & Boss Chests every 15 Floors.",
				"Dual Economy (TowerCoin & Gems), Rarity-less Forge (+0 to +7, 2 Slots), and 3 Idle/3D Mine Zones every 20 Floors.",
				"Hourly Rotating 6-Unit Banner, Soul Tower Global Unit Leveling, and Secret Boss Drops.",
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
	{ Name = "Gojo", UnitId = "Gojo", SkinRGB = { 255, 224, 195 }, AssetIds = { 103636355370328, 128009218102809 } },
	{ Name = "Sukuna", UnitId = "Sukuna", SkinRGB = { 255, 204, 153 }, AssetIds = { 71171803693116, 129919938135436 } },
	{ Name = "Luffy", UnitId = "Luffy", SkinRGB = { 255, 204, 153 }, AssetIds = { 127970573755611, 124033234986279, 71929502200328 } },
	{ Name = "Zoro", UnitId = "Zoro", SkinRGB = { 245, 195, 145 }, AssetIds = { 93867718711908, 110905360203600, 133136035533182 } },
	{ Name = "Sanji", UnitId = "Sanji", SkinRGB = { 255, 204, 153 }, AssetIds = { 136922368797356, 119655471606101 } },
	{ Name = "Dio", UnitId = "Dio", SkinRGB = { 255, 220, 185 }, AssetIds = { 75622042436892, 85154600332207 } },
	{ Name = "Goku", UnitId = "Goku", SkinRGB = { 255, 204, 153 }, AssetIds = { 79204903898153, 97138707442332 } },
	{ Name = "Vegeta", UnitId = "Vegeta", SkinRGB = { 255, 204, 153 }, AssetIds = { 139094692617223, 133345012311528, 112372784549595 } },
	{ Name = "Ichigo", UnitId = "Ichigo", SkinRGB = { 255, 214, 175 }, AssetIds = { 74140902862344, 132131725139971 } },
	{ Name = "Aizen", UnitId = "Aizen", SkinRGB = { 255, 220, 190 }, AssetIds = { 113791945784424, 89473849353109 } },
	{ Name = "Bulma", UnitId = "Bulma", SkinRGB = { 255, 220, 190 }, AssetIds = { 137838352254266, 110770389107587, 15491349257, 15491354673 } },
	{ Name = "Chopper", UnitId = "Chopper", SkinRGB = { 185, 130, 85 }, HeightScale = 0.65, WidthScale = 0.70, DepthScale = 0.70, HeadScale = 1.15, AssetIds = { 200588069368412 } },
	{ Name = "Sakura", UnitId = "Sakura", SkinRGB = { 255, 220, 190 }, AssetIds = { 98981684201612, 11642612890 } },
	{ Name = "Neji", UnitId = "Neji", SkinRGB = { 255, 220, 190 }, AssetIds = { 90934143398739, 113828810858051, 13398420635 } },
	{ Name = "Muzan", UnitId = "Muzan", SkinRGB = { 246, 236, 232 }, AssetIds = { 71789649449151, 81941880489376 } },
	{ Name = "Akainu", UnitId = "Akainu", SkinRGB = { 235, 185, 145 }, AssetIds = { 79882729725972, 110673065756347 } },
	{ Name = "Garou", UnitId = "Garou", SkinRGB = { 255, 214, 175 }, AssetIds = { 130954317197327, 132293106522796 } },
	{ Name = "Saitama", UnitId = "Saitama", SkinRGB = { 255, 214, 175 }, AssetIds = { 122053120925592, 98621610725859 } },
	{ Name = "Zero Two", UnitId = "ZeroTwo", SkinRGB = { 255, 224, 200 }, AssetIds = { 79287771547007, 93206934885023 } },
	{ Name = "Genos", UnitId = "Genos", SkinRGB = { 255, 220, 190 }, AssetIds = { 137140894587604, 134219485113164 } },
	{ Name = "Gon", UnitId = "Gon", SkinRGB = { 255, 214, 175 }, AssetIds = { 115623167476736, 114288646664526 } },
	{ Name = "Killua", UnitId = "Killua", SkinRGB = { 255, 224, 200 }, AssetIds = { 136721084109107, 14936089117 } },
	{ Name = "Mr. Satan", UnitId = "MrSatan", SkinRGB = { 240, 190, 148 }, AssetIds = { 101071210369189, 15972543170, 16781779269 } },
	{ Name = "Majin Buu", UnitId = "MajinBuu", SkinRGB = { 245, 165, 195 }, AssetIds = { 81545138764704, 15560259057 } },
	{ Name = "Choso", UnitId = "Choso", SkinRGB = { 250, 220, 198 }, AssetIds = { 136507081694668, 113761976174910 } },
	{ Name = "Kaneki Ken", UnitId = "KanekiKen", SkinRGB = { 248, 228, 215 }, AssetIds = { 76233156234306, 101281621243056 } },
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

GameConfig.UnitSkillDurations = {} :: { [string]: number }

GameConfig.RANGED_STANDOFF_UNITS = {} :: { [string]: boolean }

local RANGED_STANDOFF_IDS = {
	Bulma = true,
	ZeroTwo = true,
	Genos = true,
	Choso = true,
	Vegeta = true,
	Akainu = true,
	Gojo = true,
	Aizen = true,
}

for id, def in TacticalRoster do
	GameConfig.UnitSkillDurations[id] = def.Skill.Duration
	if RANGED_STANDOFF_IDS[id] then
		GameConfig.RANGED_STANDOFF_UNITS[id] = true
	end
end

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

	local useRangedStandoff = (isCastingSkill == true)
		and (unitId ~= nil)
		and (GameConfig.RANGED_STANDOFF_UNITS[unitId] == true)
	local engageRadius = if useRangedStandoff
		then math.min(18.5, 16.0 + ((slotIndex % 3) * 1.1))
		else (5.0 + ((slotIndex % 2) * 1.1))
	local offset = (dir * math.cos(angle) + right * math.sin(angle)) * engageRadius
	return enemyPos + offset
end

return GameConfig
