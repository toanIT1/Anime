--!strict

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythical" | "Secret" | "Craft"
export type PityStage = "Legendary" | "Mythical"
export type EquipmentRarity = "Standard" | "Rare" | "Epic" | "Mythical"
export type RankTier = "D" | "C" | "B" | "A" | "S"
export type WorldId = "Lobby" | "DragonBall" | "OnePiece" | "JujutsuKaisen" | "MiningZone"
export type EquipmentSlot = "Weapon" | "Armor"
export type CombatRole = "Tank" | "Fighter" | "Ranged" | "Assassin"
export type SkillTargetType = "Single" | "AoE"
export type EnhanceOutcome = "Success" | "Maintain" | "Fail" | "MinusOne" | "Destroyed" | "RankUp"
export type AchievementBranch = "Playtime" | "Kills" | "Trial" | "Eggs" | "Raids"
export type CommanderSkillId = "HealShield" | "RageBuff" | "ShockwaveStun"
export type ActiveMode = "OpenWorld" | "Trial" | "Raid" | "Tower"

export type StatRanks = {
	Damage: RankTier,
	HP: RankTier,
	Speed: RankTier,
}

export type EquippedGearMap = {
	Weapon: string?,
	Armor: string?,
}

export type UnitInstance = {
	GUID: string,
	UnitId: string,
	Level: number,            -- Range 1 -> 50
	EXP: number,
	Stars: number?,           -- Range 1 -> 5 (dupe merge for combat & Mine power)
	AssignedMineZone: number?,-- Exclusive lock when mining (cannot deploy in Tower)
	Potential: RankTier,      -- D, C, B, A, S (S enables Thien Menh Chi Tu aura & Evolution)
	StatRanks: StatRanks,
	IsEvolved: boolean,
	IsLocked: boolean,
	EquippedGear: EquippedGearMap,
	ObtainedAt: number,
}

export type EquipmentInstance = {
	GUID: string,
	EquipId: string,
	Slot: EquipmentSlot,
	Rarity: EquipmentRarity?,
	EnhanceLevel: number,     -- Range 0 -> 10
	BonusStatValue: number,
	SpecialEffectId: string?,
	IsLocked: boolean,
	EquippedByUnitGUID: string?,
}

export type TowerProgressData = {
	HighestClearedFloor: number,
	UnlockedCheckpoint: number,          -- 1, 11, 21, 31, 41
	FirstClearedBossFloors: { [number]: boolean },
}

export type IdleMineState = {
	MineLevel: number,                   -- Upgrades global mining output
	StorageLevel: number,                -- 1..5 -> 8h..16h AFK storage cap
	LastCollectUnix: number,
	MineBoostExpiresUnix: number,
	AssignedUnits: { [number]: { string } }, -- ZoneIndex -> array of UnitGUIDs
}

export type SquadPreset = {
	PresetIndex: number,
	Name: string,
	UnitGUIDs: { string },
}

export type PlayerSettings = {
	BGMVolume: number,
	SFXVolume: number,
	HideOtherUnits: boolean,
	HideOtherVFX: boolean,
	HideAuras: boolean,
	ShowDamageNumbers: boolean,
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
		Gold: number, -- Legacy mirror kept in sync with TowerCoin for UI compatibility
		Gems: number,
		TrialShards: number,
		RaidShards: number,
		RaidTickets: number,
		ExpEssence: number,
	},
	Materials: { [string]: number },
	UnlockedWorlds: { [WorldId]: boolean },
	UnlockedMineZones: { [number]: boolean },
	PickaxeLevel: number,
	TowerProgress: TowerProgressData?,
	MineState: IdleMineState?,

	Units: { [string]: UnitInstance },            -- Default max 150 slots
	Equipments: { [string]: EquipmentInstance },  -- Default max 100 slots
	ActiveSquad: { string },                      -- Default max 2 slots (+2 with GP_ExtraSquadSlots)
	SquadPresets: { [number]: SquadPreset },
	EquippedCommanderSkill: CommanderSkillId,
	CommanderSkillLevels: { [CommanderSkillId]: number },

	DiscoveredIndex: { [string]: boolean },
	ClaimedWorldIndexRewards: { [WorldId]: boolean },
	PityCounters: {
		Legendary: number,
		Mythical: number,
		ActiveStage: PityStage?,
	},
	AutoGacha: AutoGachaConfig,

	Achievements: {
		PlaytimeSeconds: number,
		MonstersKilled: number,
		HighestTrialWave: number,
		TotalEggsOpened: number,
		TotalRaidsCleared: number,
		ClaimedTiers: { [AchievementBranch]: number },
	},

	DailyTracking: {
		LastDayKeyUTC: number,
		PotentialResetBPlusCountToday: number, -- Hard cap 5/day (2,000 Robux each)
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
	ClickCharge: number,
	IsKnockedOut: boolean,
	ReviveAtClock: number,
	Position: Vector3,
}

export type EnemyRuntimeState = {
	EnemyUID: string,
	EnemyId: string,
	WorldId: WorldId,
	IsBoss: boolean,
	IsTrainingDummy: boolean?,
	CurrentHP: number,
	MaxHP: number,
	Position: Vector3,
	StunUntilClock: number,
	SlowUntilClock: number,
	DamageContributors: { [Player]: number },
}

export type ServiceRegistry = {
	ProfileManager: {
		GetProfileData: (player: Player) -> PlayerProfileData?,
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
		RebuildSquadRuntime: (player: Player) -> (),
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
		SpawnCustomEnemy: (arenaId: string, enemyId: string, position: Vector3, hpMultiplier: number, dmgMultiplier: number) -> string,
		ClearArenaEnemies: (arenaId: string) -> (),
		StunEnemiesInRadius: (worldOrArenaId: string, center: Vector3, radius: number, durationSec: number) -> number,
	},
	SkillAndReviveService: {
		TriggerUnitUltimate: (player: Player, unitGUID: string, targetEnemyUID: string?, targetPos: Vector3?) -> (),
		KnockOutUnit: (player: Player, unitGUID: string) -> (),
		InstantReviveAllUnits: (player: Player) -> (),
	},
	GachaService: any?,
	EvolutionService: any?,
	CraftAndMapService: any?,
	MineService: any?,
	ForgeService: any?,
	DungeonModeService: any?,
	TowerModeService: any?,
	TowerShopService: any?,
	MonetizationService: any?,
}

export type ClientControllerRegistry = {
	CoreAndInventoryUI: any,
	FeaturePanelsUI: any,
	WorldAndVFXController: any,
}

export type UnitDefinition = {
	Id: string,
	Name: string,
	WorldId: WorldId,
	CharacterKey: string,
	Rarity: Rarity,
	CombatRole: CombatRole?,
	AttackRangeCells: number?,
	IsEvolvedForm: boolean,
	IsBaseIndexUnit: boolean,
	EvolvesTo: string?,
	EvolutionMaterial: string?,
	EvolutionMaterialCount: number?,
	EvolutionGoldCost: number?,
	BaseHP: number,
	BaseDamage: number,
	BaseSpeed: number,
	CritRate: number,
	CritDamage: number,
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
