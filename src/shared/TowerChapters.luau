--!strict
-- 30-Floor Story Tower specification: 3 Chapters x 10 Floors.
-- Each chapter defines its map theme, story dialogue beats, mini-boss (F5), chapter boss (F10),
-- interactive combat mechanics, chapter event pool, and First-Clear milestone rewards.
-- Pure CLI-compatible (no Roblox service calls).

local Types = require(script.Parent.Types)

export type StoryBeat = {
	Floor: number,
	Speaker: string,
	Title: string,
	Line: string,
	AccentColor: Color3,
}

export type ChapterMechanic = {
	Id: string,
	Name: string,
	ActionLabel: string,
	Description: string,
	CooldownSec: number,
	AccentColor: Color3,
}

export type MilestoneReward = {
	Floor: number,
	Title: string,
	TraitShards: number,
	Gems: number,
	TowerCoin: number,
	Materials: { [string]: number },
	UnlocksRaidTier: number?,
}

export type ChapterBossSpec = {
	Floor: number,
	IsMiniBoss: boolean,
	BossId: string,
	Name: string,
	Series: Types.AnimeSeries,
	EnemyModelId: string,
	PatternFloor: number, -- Maps into BossPatterns.BossSkills (15 / 30 / 45 / 60)
	BonusTowerCoin: number,
	BonusGems: number,
	TraitShardDrop: number,
	EvoMaterial: string,
	EvoMaterialCount: number,
	SecretDropUnitId: string,
	SecretDropChance: number,
}

export type TowerChapterDef = {
	ChapterIndex: number,
	Id: string,
	Name: string,
	Subtitle: string,
	Series: Types.AnimeSeries,
	StartFloor: number,
	EndFloor: number,
	CheckpointFloor: number,
	ArenaThemeId: string,
	PrimaryColor: Color3,
	AccentColor: Color3,
	Description: string,
	Mechanic: ChapterMechanic,
	StoryBeats: { StoryBeat },
	EventPool: { string },
	MiniBoss: ChapterBossSpec,
	ChapterBoss: ChapterBossSpec,
}

local TowerChapters = {}

TowerChapters.STORY_MAX_FLOOR = 30
TowerChapters.FLOORS_PER_CHAPTER = 10
TowerChapters.CHECKPOINTS = { 1, 11, 21 }

TowerChapters.Chapters = {
	[1] = {
		ChapterIndex = 1,
		Id = "Ch1_ShatteredWastes",
		Name = "Chapter 1: Shattered Wastes",
		Subtitle = "Ruined Village & Crater Frontier",
		Series = "DragonBall",
		StartFloor = 1,
		EndFloor = 10,
		CheckpointFloor = 1,
		ArenaThemeId = "Tower_Ch1_Wastes",
		PrimaryColor = Color3.fromRGB(232, 148, 62),
		AccentColor = Color3.fromRGB(255, 212, 102),
		Description = "A fractured wasteland where rogue warriors gather around fallen Saiyan pods. Call in Supply Drops to break enemy formations.",
		Mechanic = {
			Id = "SupplyDropStrike",
			Name = "Orbital Supply Drop",
			ActionLabel = "CALL DROP",
			Description = "Trigger a scorching meteor supply drop dealing AoE damage, Burn, and +2 Skill Charge to allies.",
			CooldownSec = 14,
			AccentColor = Color3.fromRGB(255, 136, 48),
		},
		StoryBeats = {
			{
				Floor = 1,
				Speaker = "Chronicle Scout",
				Title = "Act I — The Ruined Outpost",
				Line = "Rifts tore open above the frontier village. Clear the vanguard and secure the Supply Beacons!",
				AccentColor = Color3.fromRGB(255, 198, 92),
			},
			{
				Floor = 5,
				Speaker = "Crater Warlord",
				Title = "Act II — Mid-Chapter Ambush",
				Line = "You made it past the raiders? Face my elite guard — drop every bomb you have!",
				AccentColor = Color3.fromRGB(255, 118, 62),
			},
			{
				Floor = 10,
				Speaker = "Iron Comet",
				Title = "Act III — Sovereign of the Crater",
				Line = "The crater core obeys only overwhelming power. Defeat Iron Comet to unlock the Crimson Harbor!",
				AccentColor = Color3.fromRGB(255, 84, 56),
			},
		},
		EventPool = {
			"BlessingShrine",
			"ArcaneGridTiles",
			"WanderingMerchant",
			"HiddenCrystalVein",
			"MysteryVault",
			"CoinFountain",
			"SpeedBlitz",
		},
		MiniBoss = {
			Floor = 5,
			IsMiniBoss = true,
			BossId = "Boss_CraterWarlord",
			Name = "Crater Warlord",
			Series = "DragonBall",
			EnemyModelId = "Vegeta",
			PatternFloor = 15,
			BonusTowerCoin = 1600,
			BonusGems = 15,
			TraitShardDrop = 1,
			EvoMaterial = "SaiyanCore",
			EvoMaterialCount = 1,
			SecretDropUnitId = "Saitama",
			SecretDropChance = 0.0005,
		},
		ChapterBoss = {
			Floor = 10,
			IsMiniBoss = false,
			BossId = "Boss_IronComet",
			Name = "Iron Comet",
			Series = "DragonBall",
			EnemyModelId = "Goku",
			PatternFloor = 15,
			BonusTowerCoin = 4200,
			BonusGems = 35,
			TraitShardDrop = 2,
			EvoMaterial = "SaiyanCore",
			EvoMaterialCount = 3,
			SecretDropUnitId = "Saitama",
			SecretDropChance = 0.0015,
		},
	},
	[2] = {
		ChapterIndex = 2,
		Id = "Ch2_CrimsonHarbor",
		Name = "Chapter 2: Crimson Harbor",
		Subtitle = "Grand Line Warships & Tidal Docks",
		Series = "OnePiece",
		StartFloor = 11,
		EndFloor = 20,
		CheckpointFloor = 11,
		ArenaThemeId = "Tower_Ch2_Harbor",
		PrimaryColor = Color3.fromRGB(56, 162, 232),
		AccentColor = Color3.fromRGB(255, 108, 72),
		Description = "Battleships crowd the burning pier. Time the Broadside Cannon QTE to shatter enemy armor and surf the tide.",
		Mechanic = {
			Id = "BroadsideCannonQTE",
			Name = "Broadside Cannon Barrage",
			ActionLabel = "FIRE CANNON",
			Description = "Unleash a naval barrage across the enemy half, inflicting Armor Shred + Stun (1.6s) and heavy AoE damage.",
			CooldownSec = 15,
			AccentColor = Color3.fromRGB(68, 196, 255),
		},
		StoryBeats = {
			{
				Floor = 11,
				Speaker = "Harbor Navigator",
				Title = "Act I — Boarding the Armada",
				Line = "The Crimson Fleet blockaded the Grand Pier. Seize their cannons to turn the tide!",
				AccentColor = Color3.fromRGB(72, 188, 255),
			},
			{
				Floor = 15,
				Speaker = "Fleet Enforcer",
				Title = "Act II — Magma Deck Clash",
				Line = "No intruder crosses the mid-deck alive! Brace for naval artillery!",
				AccentColor = Color3.fromRGB(255, 134, 62),
			},
			{
				Floor = 20,
				Speaker = "Tide Marshal",
				Title = "Act III — Admiral of the Red Tide",
				Line = "Break the Tide Marshal's flagship to breach the Cursed Shibuya Veil!",
				AccentColor = Color3.fromRGB(240, 72, 72),
			},
		},
		EventPool = {
			"BlessingShrine",
			"PhantomAlly",
			"HyperchargeSeal",
			"WanderingMerchant",
			"NomadBlacksmith",
			"MimicAmbush",
			"WheelOfFate",
			"PactOfGreed",
		},
		MiniBoss = {
			Floor = 15,
			IsMiniBoss = true,
			BossId = "Boss_FleetEnforcer",
			Name = "Fleet Enforcer",
			Series = "OnePiece",
			EnemyModelId = "Zoro",
			PatternFloor = 30,
			BonusTowerCoin = 5200,
			BonusGems = 25,
			TraitShardDrop = 1,
			EvoMaterial = "HakiCrystal",
			EvoMaterialCount = 2,
			SecretDropUnitId = "Sukuna",
			SecretDropChance = 0.001,
		},
		ChapterBoss = {
			Floor = 20,
			IsMiniBoss = false,
			BossId = "Boss_TideMarshal",
			Name = "Tide Marshal",
			Series = "OnePiece",
			EnemyModelId = "Akainu",
			PatternFloor = 30,
			BonusTowerCoin = 11500,
			BonusGems = 55,
			TraitShardDrop = 3,
			EvoMaterial = "HakiCrystal",
			EvoMaterialCount = 4,
			SecretDropUnitId = "Sukuna",
			SecretDropChance = 0.0025,
		},
	},
	[3] = {
		ChapterIndex = 3,
		Id = "Ch3_CursedShibuya",
		Name = "Chapter 3: Cursed Shibuya Veil",
		Subtitle = "Eclipse Station & Domain Rift",
		Series = "JujutsuKaisen",
		StartFloor = 21,
		EndFloor = 30,
		CheckpointFloor = 21,
		ArenaThemeId = "Tower_Ch3_Shibuya",
		PrimaryColor = Color3.fromRGB(168, 76, 255),
		AccentColor = Color3.fromRGB(255, 62, 128),
		Description = "A crimson curtain seals the neon district. Shatter Cursed Veil Seals mid-fight to purge boss shields and unleash squad Overdrive.",
		Mechanic = {
			Id = "BreakCursedSeal",
			Name = "Shatter Veil Seal",
			ActionLabel = "BREAK SEAL",
			Description = "Shatter the active Cursed Seal to strip enemy Shields, heal squad 18% HP, and grant +25% Haste for 5s.",
			CooldownSec = 16,
			AccentColor = Color3.fromRGB(204, 92, 255),
		},
		StoryBeats = {
			{
				Floor = 21,
				Speaker = "Veil Exorcist",
				Title = "Act I — Crossing the Curtain",
				Line = "Cursed energy saturates the station. Shatter the Veil Seals whenever they flare to keep your squad alive!",
				AccentColor = Color3.fromRGB(186, 102, 255),
			},
			{
				Floor = 25,
				Speaker = "Veil Arbiter",
				Title = "Act II — Domain Convergence",
				Line = "Your squad's Traits resonate inside the Veil. Endure the convergence and claim the Arbiter's relic!",
				AccentColor = Color3.fromRGB(242, 74, 148),
			},
			{
				Floor = 30,
				Speaker = "Veil Sovereign",
				Title = "Act III — Sovereign of the 30th Floor",
				Line = "Defeat the Veil Sovereign to conquer Season 1 Tower and claim the Grand Astral Milestone!",
				AccentColor = Color3.fromRGB(255, 64, 96),
			},
		},
		EventPool = {
			"BlessingShrine",
			"SiegeBreaker",
			"HyperchargeSeal",
			"CursedAltar",
			"SuddenDeath",
			"MirrorDuel",
			"SoulEcho",
			"LoneWolfTrial",
			"RiftSummonGate",
		},
		MiniBoss = {
			Floor = 25,
			IsMiniBoss = true,
			BossId = "Boss_VeilArbiter",
			Name = "Veil Arbiter",
			Series = "JujutsuKaisen",
			EnemyModelId = "Choso",
			PatternFloor = 45,
			BonusTowerCoin = 14000,
			BonusGems = 40,
			TraitShardDrop = 2,
			EvoMaterial = "CursedFinger",
			EvoMaterialCount = 2,
			SecretDropUnitId = "Sukuna",
			SecretDropChance = 0.002,
		},
		ChapterBoss = {
			Floor = 30,
			IsMiniBoss = false,
			BossId = "Boss_VeilSovereign",
			Name = "Veil Sovereign",
			Series = "JujutsuKaisen",
			EnemyModelId = "Sukuna",
			PatternFloor = 45,
			BonusTowerCoin = 28000,
			BonusGems = 90,
			TraitShardDrop = 4,
			EvoMaterial = "CursedFinger",
			EvoMaterialCount = 5,
			SecretDropUnitId = "Sukuna",
			SecretDropChance = 0.004,
		},
	},
} :: { [number]: TowerChapterDef }

-- First-Clear Milestone Chests (Mini-Boss F5/15/25 & Chapter Boss F10/20/30)
TowerChapters.FirstClearMilestones = {
	[5] = {
		Floor = 5,
		Title = "Ch.1 Vanguard Chest",
		TraitShards = 3,
		Gems = 120,
		TowerCoin = 6000,
		Materials = { SaiyanCore = 2, SteelIngot = 2, ChapterSupplyCrate = 1 },
	},
	[10] = {
		Floor = 10,
		Title = "Chapter 1 Clear Chest",
		TraitShards = 6,
		Gems = 280,
		TowerCoin = 16000,
		Materials = { SaiyanCore = 4, SoulEssence = 4, IronHammer = 1, ChapterSupplyCrate = 2 },
		UnlocksRaidTier = 2,
	},
	[15] = {
		Floor = 15,
		Title = "Ch.2 Armada Chest",
		TraitShards = 4,
		Gems = 200,
		TowerCoin = 22000,
		Materials = { HakiCrystal = 3, MythrilAlloy = 2, TraitDust = 8 },
	},
	[20] = {
		Floor = 20,
		Title = "Chapter 2 Clear Chest",
		TraitShards = 8,
		Gems = 420,
		TowerCoin = 45000,
		Materials = { HakiCrystal = 5, AwakenedCore = 1, MasterHammer = 1, BossRelicCrate = 1 },
		UnlocksRaidTier = 3,
	},
	[25] = {
		Floor = 25,
		Title = "Ch.3 Convergence Chest",
		TraitShards = 6,
		Gems = 320,
		TowerCoin = 55000,
		Materials = { CursedFinger = 3, GrandSoulCrystal = 2, StatRerollCrystal = 1 },
	},
	[30] = {
		Floor = 30,
		Title = "Chapter 3 Sovereign Chest",
		TraitShards = 12,
		Gems = 750,
		TowerCoin = 110000,
		Materials = { CursedFinger = 6, AstralFragment = 3, MultiverseCatalyst = 1, BossRelicCrate = 2 },
		UnlocksRaidTier = 4,
	},
} :: { [number]: MilestoneReward }

TowerChapters.MilestoneFloors = { 5, 10, 15, 20, 25, 30 }

function TowerChapters.GetChapterForFloor(floor: number): TowerChapterDef
	local f = math.clamp(math.floor(floor), 1, TowerChapters.STORY_MAX_FLOOR)
	local idx = math.clamp(math.floor((f - 1) / TowerChapters.FLOORS_PER_CHAPTER) + 1, 1, #TowerChapters.Chapters)
	return TowerChapters.Chapters[idx]
end

function TowerChapters.GetBossSpecForFloor(floor: number): ChapterBossSpec?
	local ch = TowerChapters.GetChapterForFloor(floor)
	if ch.MiniBoss.Floor == floor then
		return ch.MiniBoss
	elseif ch.ChapterBoss.Floor == floor then
		return ch.ChapterBoss
	end
	return nil
end

function TowerChapters.GetStoryBeatForFloor(floor: number): StoryBeat?
	local ch = TowerChapters.GetChapterForFloor(floor)
	for _, beat in ipairs(ch.StoryBeats) do
		if beat.Floor == floor then
			return beat
		end
	end
	return nil
end

function TowerChapters.GetMilestoneForFloor(floor: number): MilestoneReward?
	return TowerChapters.FirstClearMilestones[floor]
end

return TowerChapters
