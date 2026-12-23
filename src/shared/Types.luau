--!strict

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythical" | "Secret" | "Craft"
export type PityStage = "Legendary" | "Mythical"
export type RankTier = "D" | "C" | "B" | "A" | "S"
export type AnimeSeries = "DragonBall" | "OnePiece" | "JujutsuKaisen" | "Multiverse"
export type WorldId = "Lobby" | "Tower" | "MineZone1" | "MineZone2" | "MineZone3"
export type EquipmentSlot = "Weapon" | "Necklace" | "Relic"
export type Role = "Vanguard" | "Bruiser" | "Assassin" | "Marksman" | "Controller" | "Support"
export type AttackRangeType = "Melee" | "Mid" | "Ranged"
export type TargetPriority = "Nearest" | "LowestHP" | "HighestHP" | "Backline" | "LowestHPAlly"
export type SkillShape = "Single" | "Line" | "Cone" | "CircleAoE" | "Global" | "SelfBuff"
	| "AllyAoE" | "DashThrough" | "MultiHitBarrage" | "Domain"
export type StatusId = "Stun" | "Freeze" | "TimeStop" | "Burn" | "Bleed" | "BloodPoison" | "Slow"
	| "ArmorShred" | "Blind" | "Mark" | "AntiHeal" | "Shield" | "Taunt" | "DamageReduction"
	| "Haste" | "Invulnerable" | "Unstoppable"
export type PassiveHook = "OnBattleStart" | "OnBasicAttack" | "OnHitLanded" | "OnCrit" | "OnDamageTaken"
	| "OnSkillCast" | "OnKill" | "OnFatalDamage" | "OnPeriodicTick" | "OnAllyLowHP" | "OnEnemyStatusApplied"
export type SkillHit = { Multiplier: number, EffectId: string?, TargetCap: number? }
export type SkillSpec = {
	Id: string,
	Name: string,
	Description: string,
	Shape: SkillShape,
	Duration: number,
	HitTimings: { number },
	Hits: { SkillHit },
	Radius: number?,
	Length: number?,
	Width: number?,
	AngleDeg: number?,
}
export type PassiveSpec = { Id: string, Name: string, Description: string, Hooks: { PassiveHook } }
export type TeamSynergy = {
	SeriesCounts: { [AnimeSeries]: number },
	RoleCounts: { [Role]: number },
	ActiveKeys: { string },
}
export type ConsumableId = "LuckPotion_30m" | "DamagePotion_30m" | "CoinPotion_30m"
	| "SwiftnessElixir_30m" | "BossSlayerTonic_30m"
	| "ForgeProtectionScroll" | "StatRerollCrystal" | "PotentialScroll"
	| "BattleDropPack_Fire" | "BattleDropPack_Frost" | "BattleDropPack_Storm"
	| "ChapterSupplyCrate" | "BossRelicCrate"
export type Consumables = {
	[ConsumableId]: { Name: string, DurationSec: number?, Target: "Self" | "Unit" | "Equipment" | "Crate" | "BattleSupply" },
}
export type TraitRarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythical"
export type TraitElement = "Neutral" | "Fire" | "Ice" | "Lightning" | "Venom" | "Void" | "Astral"
export type RaidDifficulty = "Normal" | "Hard" | "Nightmare" | "Extreme"
export type TowerBoss = {
	BossId: string,
	Name: string,
	Series: AnimeSeries,
	Color: Color3,
	BonusTowerCoin: number,
	BonusGems: number,
	EvoMaterial: string,
	EvoMaterialCount: number,
	SecretDropUnitId: string,
	SecretDropChance: number,
}
export type SkillTargetType = "Single" | "AoE"
export type EnhanceOutcome = "Fail" | "Maintain" | "Success"
export type AchievementBranch = "Playtime" | "Kills" | "TowerFloor" | "Summons" | "TowerBosses" | "UnitIndex"
export type ActiveMode = "Lobby" | "Tower" | "MineView" | "Raid"
export type TowerRoomType = "Monster" | "TreasureChallenge" | "Event" | "Boss"

export type StatRanks = {
	Damage: RankTier,
	HP: RankTier,
	Speed: RankTier,
}

export type EquippedGearMap = {
	Weapon: string?,
	Necklace: string?,
	Relic: string?,
}

export type UnitInstance = {
	GUID: string,
	UnitId: string,
	Potential: RankTier,      -- D, C, B, A, S (S enables Thien Menh Chi Tu aura & Evolution)
	StatRanks: StatRanks,
	IsEvolved: boolean,
	IsLocked: boolean,
	EquippedGear: EquippedGearMap,
	Traits: { string }?,      -- Up to 2 TraitCatalog IDs (97% single, 3% double roll)
	ObtainedAt: number,
}

export type EquipmentInstance = {
	GUID: string,
	EquipId: string,
	Slot: EquipmentSlot,
	Tier: number,             -- 1..3 (Mine Zone / Material Tier)
	EnhanceLevel: number,     -- Range 0 -> 7
	BonusStatValue: number,   -- Base stat computed from Material Tier & Forge Level at craft
	SpecialEffectId: string?, -- Used for Necklace
	IsLocked: boolean,
	EquippedByUnitGUID: string?,
}

export type SquadPreset = {
	PresetIndex: number,
	Name: string,
	UnitGUIDs: { string },
}

export type TowerTileCoord = {
	Row: number,
	Col: number,
}

export type TowerObstacle = {
	Row: number,
	Col: number,
	Kind: string,
}

export type TowerArcaneTile = {
	Row: number,
	Col: number,
	BuffType: string,
}

export type TowerRunBuffs = {
	DamagePct: number,
	SpeedPct: number,
	CritRateBonus: number,
	MaxHPPct: number,
	CoinDropPct: number,
	HyperchargeRemainingFloors: number,
	SiegeBreakerRemainingFloors: number,
	TempSoulLevels: number,
	PhantomAllyUnitId: string?,
	PhantomAllyRemainingFloors: number,
	CurseEnemyHPPct: number,
	CurseBlockedTiles: number,
	CurseRemainingFloors: number,
	MaxPlacementOverride: number?,
	ArcaneTiles: { TowerArcaneTile }?,
}

export type MineZoneSaveState = {
	ZoneIndex: number,
	Unlocked: boolean,
	AssignedUnitGUIDs: { string },
	StoredOres: { [string]: number },
	LastTickUnix: number,
	StorageLevel: number,
	SpeedLevel: number,
	SlotLevel: number,
}

export type VFXQuality = "Low" | "Medium" | "High"

export type PlayerSettings = {
	BGMVolume: number,
	SFXVolume: number,
	HideOtherUnits: boolean,
	HideOtherVFX: boolean,
	HideAuras: boolean,
	ShowDamageNumbers: boolean,
	VFXQuality: VFXQuality?,
}

export type AutoGachaConfig = {
	AutoOpenEnabled: boolean,
	AutoDeleteRarities: { [Rarity]: boolean },
	AutoFuseRarities: { [Rarity]: boolean },
	TargetFuseUnitGUID: string?,
}

export type PlayerProfileData = {
	Currencies: {
		TowerCoin: number,
		Gems: number,
	},
	Materials: { [string]: number },
	ActiveConsumableUntil: { [string]: number },
	HighestTowerFloor: number,
	UnlockedCheckpoints: { [number]: boolean }, -- 1, 11, 21 (3 Chapters x 10 floors)
	ClaimedTowerMilestones: { [number]: boolean }?, -- First-Clear Chests: 5, 10, 15, 20, 25, 30
	CompletedTowerChapters: { [number]: boolean }?, -- Completed Chapters: 1, 2, 3
	TraitLockPrefs: { [string]: boolean }?,         -- Protected rarities/trait IDs (default Legendary + Mythical)
	BattleDropStock: { [string]: number }?,         -- Tactical battle drop charges
	SoulTowerLevel: number,                   -- Shared level across all Units (1 -> 60)
	ForgeLevel: number,
	ForgeXP: number,
	MineZones: { [number]: MineZoneSaveState },
	TowerFormation: { [string]: TowerTileCoord },

	Units: { [string]: UnitInstance },
	Equipments: { [string]: EquipmentInstance },
	ActiveSquad: { string },                  -- 4 default slots (+1 with GP_ExtraSquadSlots = 5 max)
	SquadPresets: { [number]: SquadPreset },

	DiscoveredIndex: { [string]: boolean },
	ClaimedSeriesIndexRewards: { [AnimeSeries]: boolean },
	PityCounters: {
		Legendary: number,
		Mythical: number,
		ActiveStage: PityStage?,
	},
	AutoGacha: AutoGachaConfig,

	Achievements: {
		PlaytimeSeconds: number,
		MonstersKilled: number,
		HighestTowerFloor: number,
		TotalSummons: number,
		TotalBossesCleared: number,
		ClaimedTiers: { [AchievementBranch]: number },
	},

	DailyTracking: {
		LastDayKeyUTC: number,
		PotentialResetBPlusCountToday: number,
		DailyRaidRunsToday: number?,
		LoginStreak: number,
		ClaimedDailyLoginToday: boolean,
		OnlineSecondsToday: number,
		ClaimedOnlineRewardsToday: { [number]: boolean },
	},

	ProcessedReceipts: { string },
	RedeemedCodes: { [string]: boolean },
	ClaimedGroupReward: boolean,
	CompletedTutorial: boolean,
	OwnedGamepasses: { [string]: boolean },
	PendingBPlusResetUnitGUID: string?,
	Settings: PlayerSettings,
}

export type UnitCombatRuntimeState = {
	GUID: string,
	UnitId: string,
	CurrentHP: number,
	MaxHP: number,
	ShieldHP: number,
	AttackCounter: number,
	IsKnockedOut: boolean,
	Position: Vector3,
	GridRow: number?,
	GridCol: number?,
	IsMining: boolean?,
}

export type EnemyArchetype = "Bruiser" | "ShieldTank" | "RangedArcher" | "DarkMage" | "ShadowAssassin"

export type EnemySpawnMeta = {
	Archetype: EnemyArchetype?,
	BossFloor: number?,
	SummonerUID: string?,
	RewardEligible: boolean?,
	Armor: number?,
}

export type EnemyRuntimeState = {
	EnemyUID: string,
	EnemyId: string,
	Series: AnimeSeries,
	IsBoss: boolean,
	IsTrainingDummy: boolean?,
	Archetype: EnemyArchetype?,
	BossFloor: number?,
	SummonerUID: string?,
	RewardEligible: boolean?,
	Armor: number?,
	CurrentHP: number,
	MaxHP: number,
	Position: Vector3,
	GridRow: number?,
	GridCol: number?,
	StunUntilClock: number,
	SlowUntilClock: number,
	DamageContributors: { [Player]: number },
}

export type UnitMetrics = {
	Damage: number,
	Basic: number,
	Skill: number,
	DoT: number,
	Proc: number,
	Healing: number,
	ShieldAbsorbed: number,
	Kills: number,
	DPS: number,
}
export type BattleSummary = {
	BattleId: number,
	Duration: number,
	ByGUID: { [string]: UnitMetrics },
	TotalDamage: number,
	TeamDPS: number,
}

export type MatchTicket = {
	TicketId: string,
	Mode: "Tower" | "Raid",
	HostUserId: number,
	ExpectedUserIds: { number },
	Checkpoint: number?,
	IsDaily: boolean?,
	RaidId: string?,
	Difficulty: RaidDifficulty?,
	CreatedAt: number,
}

export type ServiceRegistry = {
	ProfileManager: {
		GetProfileData: (player: Player) -> PlayerProfileData?,
		WaitForProfile: (player: Player, timeoutSec: number?) -> PlayerProfileData?,
		FreezeAndReleaseForTeleport: (player: Player) -> boolean,
		UnfreezeAfterTeleportFailed: (player: Player) -> boolean,
		MutateProfile: (player: Player, mutator: (data: PlayerProfileData) -> boolean, syncCategory: string?) -> boolean,
		SyncProfile: (player: Player, syncCategory: string?) -> (),
		AddCurrency: (player: Player, currency: string, amount: number) -> boolean,
		TrySpendCurrency: (player: Player, currency: string, amount: number) -> boolean,
		AddMaterial: (player: Player, materialId: string, amount: number) -> boolean,
		TrySpendMaterial: (player: Player, materialId: string, amount: number) -> boolean,
	},
	InventoryService: {
		CanAddUnits: (player: Player, count: number) -> boolean,
		CanAddEquipments: (player: Player, count: number) -> boolean,
		GrantUnit: (player: Player, unit: UnitInstance) -> boolean,
		RemoveUnitUnlocked: (player: Player, unitGUID: string) -> boolean,
		GrantEquipment: (player: Player, equip: EquipmentInstance) -> boolean,
		DestroyEquipmentForce: (player: Player, equipGUID: string) -> boolean,
		GetMaxSquadSlots: (player: Player) -> number,
		GetMaxUnitCapacity: (player: Player) -> number,
		GetMaxEquipCapacity: (player: Player) -> number,
		RefreshActiveSquadStats: (player: Player) -> (),
		IsUnitAssignedToMine: (profile: PlayerProfileData, unitGUID: string) -> boolean,
	},
	AchievementService: {
		IncrementProgress: (player: Player, branch: AchievementBranch, delta: number, isHighWaterMark: boolean?) -> (),
		GetPlayerPowerScore: (player: Player) -> number,
	},
	CombatService: {
		GetPlayerMode: (player: Player) -> ActiveMode,
		SetPlayerMode: (player: Player, mode: ActiveMode, arenaId: string?) -> (),
		GetSquadRuntimeStates: (player: Player) -> { [string]: UnitCombatRuntimeState },
		GetActiveBuffMultipliers: (player: Player) -> { [string]: number },
		ApplySquadBuff: (player: Player, buffKey: string, bonusValue: number, durationSec: number) -> (),
		RebuildSquadRuntime: (player: Player, customPlacements: { [string]: Vector3 }?, customSquadUnits: { UnitInstance }?, customObstacles: { TowerObstacle }?, arenaOrigin: Vector3?, tempSoulLevels: number?) -> (),
		SetTowerCombatModifiers: (player: Player, mods: {
			RunDamagePct: number?,
			RunHPPct: number?,
			RunSpeedPct: number?,
			RunCritBonus: number?,
			TempSoulLevels: number?,
			AttacksPerSkill: number?,
			IgnoreObstacles: boolean?,
			RunAoEMult: number?,
			UnitArcaneBonuses: { [string]: { DmgPct: number, HPPct: number } }?,
		}) -> (),
		RestoreSquadFullHP: (player: Player) -> (),
		SetBattleActive: (player: Player, active: boolean) -> (),
		CastUltimate: (player: Player, guid: string, targetUID: string?) -> boolean,
		EnemyAttack: (player: Player, enemyUID: string, guid: string, amount: number) -> (),
		GetBattleSummary: (player: Player) -> BattleSummary?,
		GetFloorRewardModifier: (player: Player) -> number,
		PushDamageNumber: (
			player: Player,
			position: Vector3,
			damage: number,
			isCrit: boolean?,
			isSkill: boolean?,
			targetEnemyUID: string?,
			isBlackFlash: boolean?
		) -> (),
	},
	EnemyAIService: {
		GetEnemiesInRadius: (worldOrArenaId: string, center: Vector3, radius: number) -> { EnemyRuntimeState },
		GetNearestAliveEnemy: (worldOrArenaId: string, center: Vector3, maxRange: number) -> EnemyRuntimeState?,
		ApplyDamageToEnemy: (attacker: Player, enemyUID: string, damage: number) -> boolean,
		SpawnCustomEnemy: (arenaId: string, enemyId: string, position: Vector3, hpValue: number, dmgValue: number, series: AnimeSeries?, isBoss: boolean?, speedOverride: number?, meta: EnemySpawnMeta?) -> string,
		RemoveEnemy: (enemyUID: string) -> (),
		ClearArenaEnemies: (arenaId: string) -> (),
		SetArenaObstacles: (arenaId: string, origin: Vector3, obstacles: { TowerObstacle }) -> (),
		SetArenaBattleActive: (arenaId: string, active: boolean) -> (),
		StunEnemiesInRadius: (worldOrArenaId: string, center: Vector3, radius: number, durationSec: number) -> number,
	},
	SkillAndReviveService: {
		TriggerUnitUltimate: (player: Player, unitGUID: string, targetEnemyUID: string?, targetPos: Vector3?,
			tempSoulLevels: number?, runHPPct: number?, runSpeedPct: number?, runCritBonus: number?, aoeScaleMult: number?) -> (),
		KnockOutUnit: (player: Player, unitGUID: string) -> (),
		InstantReviveAllUnits: (player: Player) -> (),
	},
	GachaService: any?,
	EvolutionService: any?,
	CraftAndMapService: any?,
	MineService: {
		IsPlayerOnMars: (player: Player) -> boolean,
		IsSpawnZoneLocked: () -> boolean,
		GetNearestActiveMeteorite: (pos: Vector3, maxSurfaceDistance: number) -> any,
		ApplyMeteoriteMiningHit: (player: Player, metId: string, damage: number) -> (boolean, Vector3, boolean),
	}?,
	ForgeService: any?,
	TowerService: any?,
	TraitService: any?,
	RaidService: any?,
	MatchTeleportService: {
		IsPlayerTeleporting: (player: Player) -> boolean,
		SendPlayersToMatch: (playersList: { Player }, ticket: MatchTicket) -> (boolean, string),
		ReturnPlayerToLobby: (player: Player, reason: string?) -> boolean,
		ReturnPartyToLobby: (playersList: { Player }, reason: string?) -> boolean,
		MarkCombatMatchFinished: () -> (),
	}?,
	MonetizationService: any?,
	ConsumableService: any?,
	GameplayAnalytics: any?,
}

export type ClientControllerRegistry = {
	CoreAndInventoryUI: any,
	FeaturePanelsUI: any,
	WorldAndVFXController: any,
}

export type UnitDefinition = {
	Id: string,
	Name: string,
	Series: AnimeSeries,
	CharacterKey: string,
	Rarity: Rarity,
	IsEvolvedForm: boolean,
	IsBaseIndexUnit: boolean,
	EvolvesTo: string?,
	EvolutionMaterial: string?,
	EvolutionMaterialCount: number?,
	EvolutionCoinCost: number?,
	BaseHP: number,
	BaseDamage: number,
	BaseSpeed: number,
	CritRate: number,
	CritDamage: number,
	Role: Role?,
	AttackRangeType: AttackRangeType?,
	AttackRangeStuds: number?,
	TargetPriority: TargetPriority?,
	Skill: SkillSpec?,
	Passive: PassiveSpec?,
	SkillName: string,
	SkillTarget: SkillTargetType,
	SkillMultiplier: number,
	SkillAoERadius: number,
	SkillDuration: number?,
	SkillHealPercent: number?,
	SkillStunSec: number?,
	SkillBleedPercent: number?,
	SkillBleedSec: number?,
	PassiveName: string,
	PassiveType: string,
	PassiveValue: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
}

return {}
