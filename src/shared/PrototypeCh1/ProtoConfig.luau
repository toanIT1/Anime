--!strict
-- Season 1 — Floor 1 ("Tầng 1: Ngôi Làng Bỏ Hoang") Shared Specification
export type ZoneType = "Ally" | "Neutral" | "Enemy"
export type PhaseType = "Prep" | "Combat" | "BuffSelect" | "RaidBurn" | "Victory" | "Defeat"
export type DropTargetMode = "EnemyArea" | "AllySquad"
export type EnemyElementType = "None" | "Ice" | "Fire" | "Lightning"
export type DropElementType = "Fire" | "Lightning" | "Ice" | "Gravity" | "Energy"

export type BattleDropDef = {
	Id: string, Name: string, ShortDesc: string, Tooltip: string, Badge: string,
	Element: DropElementType, Color: Color3, TargetMode: DropTargetMode, AoERadiusCells: number,
	ImpactDamage: number?, BurnDps: number?, BurnDuration: number?, StunDuration: number?,
	FreezeDuration: number?, BonusDamageTakenPct: number?, PullDuration: number?,
	EnergyGrant: number?, HealPct: number?, AtkBonusPct: number?, BuffDuration: number?,
}
export type AllyDef = {
	Id: string, Name: string, Stars: number, RoleLabel: string, MaxHP: number, ATK: number, Range: number,
	AtkInterval: number, MoveSpeed: number, DefaultCol: number, DefaultRow: number, EnergyPerHit: number,
	MaxEnergy: number, UltName: string, UltMult: number, UltShape: "Line3" | "Cleave2" | "AoE3x3" | "AoE2",
	SplashRadius: number?, AccentColor: Color3,
}
export type EnemyDef = {
	Id: string, Name: string, MaxHP: number, ATK: number, Range: number, MoveSpeed: number,
	AtkInterval: number, Scale: number, IsBoss: boolean?, ShockwaveCooldown: number?, AccentColor: Color3,
	StatusCastType: ("Freeze" | "Burn" | "Stun")?, StatusCastInterval: number?,
}
export type EnemySpawn = { EnemyId: string, Col: number, Row: number, CanEvolve: boolean?, Element: EnemyElementType? }
export type RoundDef = {
	Round: number, Title: string, Objective: string, MaxBarricades: number, DropsEnabled: boolean?,
	HasKeyQTE: boolean?, QTEKeyLength: number?, HasSupplyTents: boolean?, HasShockwave: boolean?,
	TriggersBuffSelectAfter: boolean?, Enemies: { EnemySpawn },
}
export type FloorDef = {
	Floor: number, Title: string, Subtitle: string, ClearGoldReward: number, BossName: string,
	HasTorchRaid: boolean?, Rounds: { [number]: RoundDef },
}
export type BuffDef = {
	Id: string, Title: string, EffectText: string, Badge: string, Color: Color3,
	AtkPct: number?, MaxHpPct: number?, FullHeal: boolean?, AtkSpeedPct: number?,
	LifestealPct: number?, CritChance: number?, CritMult: number?, StormInterval: number?, StormDamage: number?,
}
export type BagUnitEntry = {
	GUID: string, UnitId: string, Name: string, Rarity: "UR" | "SSR" | "SR" | "R",
	Role: "Attack" | "Support", Level: number, Stars: number, AccentColor: Color3,
	IsDeployed: boolean, Col: number?, Row: number?, IsImmortal: boolean,
}

local ProtoConfig = {}
ProtoConfig.SEASON_TITLE = "SEASON 1: NEW WORLD — TẦNG 1: NGÔI LÀNG BỎ HOANG"
ProtoConfig.MAX_DEPLOY_UNITS = 2
ProtoConfig.FLOOR1_DEFAULT_SPAWNS = { { Col = 2, Row = 2 }, { Col = 2, Row = 5 } }
ProtoConfig.ENABLE_ELEMENTAL_AFFINITY = false
ProtoConfig.FLOOR1_CLEAR_GOLD_REWARD = 400
ProtoConfig.FLOOR2_CLEAR_GOLD_REWARD = 650
ProtoConfig.FLOOR3_CLEAR_GOLD_REWARD = 1000
ProtoConfig.FLOOR3_BURN_PHASE_SECONDS = 22
ProtoConfig.FLOOR3_BURN_GOLD_REWARD = 75
ProtoConfig.BARRICADE_MAX_COUNT = 1
ProtoConfig.BARRICADE_MAX_HP = 6000
ProtoConfig.BARRICADE_THORNS_PCT = 0.08
ProtoConfig.BARRICADE_SHATTER_STUN_SEC = 1.2
ProtoConfig.BARRICADE_TAUNT_RADIUS_CELLS = 2
ProtoConfig.BARRICADE_ALLOWED_COLS = { 2, 3, 4, 5 }
ProtoConfig.FLOOR2_BETWEEN_WAVE_HEAL_PCT = 0.10
ProtoConfig.WORKSPACE_FOLDER = "PrototypeCh1TestMap"
ProtoConfig.REMOTES_FOLDER = "PrototypeCh1Remotes"

ProtoConfig.Remotes = {
	TeleportToPrototype = "TeleportToPrototype", ReturnToLobby = "ReturnToLobby", StartRound = "StartRound",
	EnterFloor = "EnterFloor", PlaceBarricade = "PlaceBarricade", RepairBarricade = "RepairBarricade", RemoveBarricade = "RemoveBarricade",
	OpenFloorSelector = "OpenFloorSelector", BurnStructure = "BurnStructure", SkipBurnPhase = "SkipBurnPhase",
	ResetPrototype = "ResetPrototype", ToggleAutoMode = "ToggleAutoMode", MoveUnitToCell = "MoveUnitToCell",
	SelectPreBossBuff = "SelectPreBossBuff", TriggerManualBuff = "TriggerManualBuff",
	TransferEnergyTether = "TransferEnergyTether", PlaceTargetFlag = "PlaceTargetFlag",
	SubmitKeyQTEResult = "SubmitKeyQTEResult", ClickEvolutionTarget = "ClickEvolutionTarget",
	ReportShockwaveDodge = "ReportShockwaveDodge", CastHotbarDrop = "CastHotbarDrop", SkipTutorial = "SkipTutorial",
	NotifyTutorialUIEvent = "NotifyTutorialUIEvent",
	DeployBagUnit = "DeployBagUnit", RecallDeployedUnit = "RecallDeployedUnit", RequestUnitBag = "RequestUnitBag",
	StateSync = "StateSync", VFXEvent = "VFXEvent", OfferPreBossBuffs = "OfferPreBossBuffs",
	StartKeyQTE = "StartKeyQTE", UpdateEvolutionBar = "UpdateEvolutionBar", ShowBanner = "ShowBanner",
	UpdateGold = "UpdateGold", SyncHotbar = "SyncHotbar", UpdateComboCounter = "UpdateComboCounter",
	ShowUltiCutIn = "ShowUltiCutIn", SyncTutorial = "SyncTutorial", SyncUnitBag = "SyncUnitBag",
}

ProtoConfig.MAP_ORIGIN = Vector3.new(4500, 0, 0)
ProtoConfig.GRID_COLS = 8; ProtoConfig.GRID_ROWS = 6; ProtoConfig.CELL_PITCH = 6.0; ProtoConfig.CELL_GAP = 0.3
ProtoConfig.TILE_SIZE = Vector3.new(5.7, 0.5, 5.7); ProtoConfig.CORRIDOR_WIDTH = 8.0
ProtoConfig.BOARD_WIDTH = 48; ProtoConfig.BOARD_DEPTH = 36; ProtoConfig.ARENA_WIDTH = 64; ProtoConfig.ARENA_DEPTH = 52
ProtoConfig.PLAYER_SPAWN_POS = ProtoConfig.MAP_ORIGIN + Vector3.new(-26, 3, 21)
ProtoConfig.TORCH_STAND_POS = ProtoConfig.MAP_ORIGIN + Vector3.new(-27, 0, 17)
ProtoConfig.SUPPLY_TENT_POSITIONS = {
	{ Id = "BanditCampTent_1", Name = "Lều Đạo Tặc Đông Bắc", Position = ProtoConfig.MAP_ORIGIN + Vector3.new(28, 0, -19), YawDeg = -135 },
	{ Id = "BanditCampTent_2", Name = "Lều Đạo Tặc Đông Nam", Position = ProtoConfig.MAP_ORIGIN + Vector3.new(28, 0, 19), YawDeg = -45 },
}
ProtoConfig.DROP_CORRIDOR_POINTS = {
	ProtoConfig.MAP_ORIGIN + Vector3.new(-27, 0, -10), ProtoConfig.MAP_ORIGIN + Vector3.new(-27, 0, 2),
	ProtoConfig.MAP_ORIGIN + Vector3.new(-10, 0, -21.5), ProtoConfig.MAP_ORIGIN + Vector3.new(0, 0, -21.5),
	ProtoConfig.MAP_ORIGIN + Vector3.new(10, 0, -21.5), ProtoConfig.MAP_ORIGIN + Vector3.new(-10, 0, 21.5),
	ProtoConfig.MAP_ORIGIN + Vector3.new(0, 0, 21.5), ProtoConfig.MAP_ORIGIN + Vector3.new(10, 0, 21.5),
}
ProtoConfig.ALLY_COLS = { 1, 2, 3 }; ProtoConfig.NEUTRAL_COLS = { 4, 5 }; ProtoConfig.ENEMY_COLS = { 6, 7, 8 }
ProtoConfig.ZONE_COLORS = { Ally = Color3.fromRGB(72, 224, 255), Neutral = Color3.fromRGB(185, 178, 166), Enemy = Color3.fromRGB(255, 76, 76) }

ProtoConfig.MAX_HOTBAR_SLOTS = 3; ProtoConfig.DROP_UNLOCK_WAVE = 2
ProtoConfig.DROP_SPAWN_INTERVAL = 14.0; ProtoConfig.DROP_ENEMY_DEATH_CHANCE = 0.16; ProtoConfig.ENEMY_DEATH_DROP_CHANCE = 0.16
ProtoConfig.DROP_MAX_ON_GROUND = 3; ProtoConfig.MAX_GROUND_DROPS = 3; ProtoConfig.DROP_DESPAWN_SECONDS = 24.0; ProtoConfig.DROP_PICKUP_RADIUS = 4.5
ProtoConfig.FLOOR1_DROP_POOL = { "FireBomb", "FrostBomb", "EnergyOrb" }
ProtoConfig.FLOOR2_DROP_POOL = { "FireBomb", "FrostBomb", "EnergyOrb", "ThunderScroll", "VortexOrb" }
ProtoConfig.FLOOR3_DROP_POOL = { "FireBomb", "FrostBomb", "EnergyOrb", "ThunderScroll", "VortexOrb" }
ProtoConfig.FLOOR3_BURN_STRUCTURES = {
	{ Id = "BanditSupply_NW", Name = "Kho Lương Đạo Tặc (Tây Bắc)", Position = ProtoConfig.MAP_ORIGIN + Vector3.new(-30, 0, -24), YawDeg = 35 },
	{ Id = "BanditBarracks_NE", Name = "Lều Quân Tiếp Viện (Đông Bắc)", Position = ProtoConfig.MAP_ORIGIN + Vector3.new(28, 0, -24), YawDeg = -35 },
	{ Id = "BanditArmory_SW", Name = "Kho Vũ Khí (Tây Nam)", Position = ProtoConfig.MAP_ORIGIN + Vector3.new(-30, 0, 24), YawDeg = 145 },
	{ Id = "BanditWarTent_SE", Name = "Trạm Chỉ Huy Tiền Tuyến (Đông Nam)", Position = ProtoConfig.MAP_ORIGIN + Vector3.new(28, 0, 24), YawDeg = -145 },
}
ProtoConfig.BattleDropOrder = { "FireBomb", "FrostBomb", "EnergyOrb", "ThunderScroll", "VortexOrb" }

ProtoConfig.BattleDrops = {
	FireBomb = {
		Id = "FireBomb", Name = "LỬA", ShortDesc = "Đốt địch | Giải Băng team",
		Tooltip = "🔥 LỬA: Đốt địch 3x3 (320 DMG + Cháy) • Ném phe mình: Giải Băng +15% ATK",
		Badge = "LỬA", Element = "Fire", Color = Color3.fromRGB(255, 118, 36), TargetMode = "EnemyArea",
		AoERadiusCells = 1, ImpactDamage = 320, BurnDps = 60, BurnDuration = 4.0,
	},
	FrostBomb = {
		Id = "FrostBomb", Name = "BĂNG", ShortDesc = "Đóng băng địch | Dập Cháy team",
		Tooltip = "❄ BĂNG: Đóng băng 3x3 (+25% DMG) • Ném phe mình: Dập Cháy +Khiên 15%",
		Badge = "BĂNG", Element = "Ice", Color = Color3.fromRGB(88, 214, 255), TargetMode = "EnemyArea",
		AoERadiusCells = 1, ImpactDamage = 180, FreezeDuration = 2.5, BonusDamageTakenPct = 0.25,
	},
	EnergyOrb = {
		Id = "EnergyOrb", Name = "HỒI MÁU", ShortDesc = "Hồi HP/Mana | Giải Choáng team",
		Tooltip = "💚 HỒI: Hồi +22% HP, +35 Mana, +20% ATK (5s) • Giải Choáng toàn đội",
		Badge = "HỒI", Element = "Energy", Color = Color3.fromRGB(72, 238, 124), TargetMode = "AllySquad",
		AoERadiusCells = 2, EnergyGrant = 35, HealPct = 0.22, AtkBonusPct = 0.20, BuffDuration = 5.0,
	},
	ThunderScroll = {
		Id = "ThunderScroll", Name = "LÔI ẤN", ShortDesc = "Giáng sét + Choáng 1.5s",
		Tooltip = "⚡ SÉT: Giáng sét 3x3 gây 360 DMG + Choáng 1.5s toàn bộ địch trong vùng",
		Badge = "SÉT", Element = "Lightning", Color = Color3.fromRGB(255, 218, 64), TargetMode = "EnemyArea",
		AoERadiusCells = 1, ImpactDamage = 360, StunDuration = 1.5,
	},
	VortexOrb = {
		Id = "VortexOrb", Name = "HÚT LỰC", ShortDesc = "Hút gom quái về 1 ô",
		Tooltip = "🌀 HÚT: Hố đen 5x5 hút gom quái về tâm + gây 160 DMG",
		Badge = "HÚT", Element = "Gravity", Color = Color3.fromRGB(168, 92, 255), TargetMode = "EnemyArea",
		AoERadiusCells = 2, ImpactDamage = 160, PullDuration = 1.2,
	},
} :: { [string]: BattleDropDef }

ProtoConfig.ComboCounter = {
	ResetTimeout = 4.0,
	Tiers = {
		{ MinHits = 50, Label = "OVERDRIVE!", CritBonus = 0.30, AtkBonus = 0.25, BonusText = "+30% CRIT | +25% ATK", Color = Color3.fromRGB(255, 86, 86) },
		{ MinHits = 30, Label = "HYPER COMBO", CritBonus = 0.20, AtkBonus = 0.15, BonusText = "+20% CRIT | +15% ATK", Color = Color3.fromRGB(255, 184, 52) },
		{ MinHits = 15, Label = "COMBO UP", CritBonus = 0.10, AtkBonus = 0.0, BonusText = "+10% CRIT", Color = Color3.fromRGB(88, 214, 255) },
	},
}

ProtoConfig.BOSS_SLAM_WINDUP_SEC = 0.65; ProtoConfig.BOSS_SLAM_IMPACT_SEC = 0.25
ProtoConfig.BOSS_SHOCKWAVE_DURATION = 1.65; ProtoConfig.BOSS_SPECIAL_MIN_GAP_SEC = 8.5
ProtoConfig.BOSS_QTE_TIME_LIMIT = 4.5; ProtoConfig.BOSS_QTE_INITIAL_DELAY = 12.0; ProtoConfig.BOSS_FIRST_SHOCKWAVE_DELAY = 6.0
ProtoConfig.EVENT_1_SEAL_AND_SHOCKWAVE = { ShockwaveMaxRadius = 38, ShockwaveDuration = 1.65, ShockwaveJumpMinY = 3.0, ShockwaveDodgeAtkSpeedBonus = 0.25, ShockwaveDodgeDuration = 5.0 }
ProtoConfig.EVENT_2_TACTICAL_DRAG = { TetherCooldown = 8.0, TargetFlagCooldown = 10.0, TargetFlagDuration = 5.0, TargetFlagBonusDmgPct = 0.15 }
ProtoConfig.EVENT_3_KEY_SEAL_QTE = { KeysPool = { "Q", "E", "R" }, TimeLimit = 4.5, R4R5Length = 3, SlashAoEDamage = 320, BossInterruptDamage = 950, BossInterruptStun = 2.5 }
ProtoConfig.MANUAL_BUFF_COOLDOWN = 14.0; ProtoConfig.MANUAL_BUFF_DURATION = 5.0; ProtoConfig.MANUAL_BUFF_ATK_BONUS = 0.25; ProtoConfig.MANUAL_BUFF_ASPD_BONUS = 0.20

function ProtoConfig.CellKey(col: number, row: number): string return string.format("%d_%d", col, row) end
function ProtoConfig.IsValidCell(col: number, row: number): boolean return col >= 1 and col <= ProtoConfig.GRID_COLS and row >= 1 and row <= ProtoConfig.GRID_ROWS end
function ProtoConfig.GetCellZone(col: number): ZoneType return if col <= 3 then "Ally" elseif col <= 5 then "Neutral" else "Enemy" end
function ProtoConfig.GetZoneColor(zone: ZoneType): Color3 return ProtoConfig.ZONE_COLORS[zone] end
function ProtoConfig.CellToWorld(col: number, row: number): Vector3
	return Vector3.new(ProtoConfig.MAP_ORIGIN.X + (col - 4.5) * ProtoConfig.CELL_PITCH, ProtoConfig.MAP_ORIGIN.Y + 0.25, ProtoConfig.MAP_ORIGIN.Z + (row - 3.5) * ProtoConfig.CELL_PITCH)
end
function ProtoConfig.WorldToCell(pos: Vector3): (number?, number?)
	local col = math.floor((pos.X - ProtoConfig.MAP_ORIGIN.X) / ProtoConfig.CELL_PITCH + 4) + 1
	local row = math.floor((pos.Z - ProtoConfig.MAP_ORIGIN.Z) / ProtoConfig.CELL_PITCH + 3) + 1
	if ProtoConfig.IsValidCell(col, row) then return col, row end
	return nil, nil
end

ProtoConfig.AllyOrder = { "Goku", "Luffy" }
ProtoConfig.Allies = {
	Goku = { Id = "Goku", Name = "Goku", Stars = 2, RoleLabel = "Carry Striker", MaxHP = 2100, ATK = 86, Range = 1, AtkInterval = 0.95, MoveSpeed = 1.15, DefaultCol = 2, DefaultRow = 2, EnergyPerHit = 18, MaxEnergy = 100, UltName = "Kamehameha Beam", UltMult = 2.6, UltShape = "Line3", AccentColor = Color3.fromRGB(255, 140, 36) },
	Luffy = { Id = "Luffy", Name = "Luffy", Stars = 2, RoleLabel = "Frontline Brawler", MaxHP = 2250, ATK = 80, Range = 2, AtkInterval = 1.02, MoveSpeed = 1.08, DefaultCol = 2, DefaultRow = 5, EnergyPerHit = 18, MaxEnergy = 100, UltName = "Gomu Gatling", UltMult = 2.4, UltShape = "Cleave2", AccentColor = Color3.fromRGB(224, 56, 56) },
} :: { [string]: AllyDef }

ProtoConfig.Enemies = {
	BanditScout = { Id = "BanditScout", Name = "Trinh Sát", MaxHP = 1350, ATK = 18, Range = 1, MoveSpeed = 1.0, AtkInterval = 1.2, Scale = 1.0, AccentColor = Color3.fromRGB(205, 84, 64) },
	BanditShield = { Id = "BanditShield", Name = "Khiên Rìu", MaxHP = 2400, ATK = 16, Range = 1, MoveSpeed = 0.75, AtkInterval = 1.35, Scale = 1.08, AccentColor = Color3.fromRGB(165, 92, 68) },
	BanditArcher = { Id = "BanditArcher", Name = "Xạ Thủ", MaxHP = 1150, ATK = 22, Range = 4, MoveSpeed = 0.9, AtkInterval = 1.45, Scale = 0.96, AccentColor = Color3.fromRGB(224, 138, 62) },
	BanditBerserker = { Id = "BanditBerserker", Name = "Cuồng Chiến", MaxHP = 2250, ATK = 28, Range = 1, MoveSpeed = 1.25, AtkInterval = 0.95, Scale = 1.12, AccentColor = Color3.fromRGB(235, 58, 58) },
	BanditIceMage = { Id = "BanditIceMage", Name = "Pháp Sư Băng", MaxHP = 1150, ATK = 18, Range = 4, MoveSpeed = 0.85, AtkInterval = 1.5, Scale = 1.0, AccentColor = Color3.fromRGB(88, 214, 255), StatusCastType = "Freeze", StatusCastInterval = 10.5 },
	BanditFireMage = { Id = "BanditFireMage", Name = "Pháp Sư Lửa", MaxHP = 1150, ATK = 20, Range = 4, MoveSpeed = 0.85, AtkInterval = 1.5, Scale = 1.0, AccentColor = Color3.fromRGB(255, 118, 36), StatusCastType = "Burn", StatusCastInterval = 10.5 },
	BanditStormMage = { Id = "BanditStormMage", Name = "Pháp Sư Sét", MaxHP = 1200, ATK = 22, Range = 4, MoveSpeed = 0.85, AtkInterval = 1.5, Scale = 1.0, AccentColor = Color3.fromRGB(250, 204, 21), StatusCastType = "Stun", StatusCastInterval = 11.5 },
	Boss_BanditKing = { Id = "Boss_BanditKing", Name = "Vua Đạo Tặc", MaxHP = 15500, ATK = 46, Range = 1, MoveSpeed = 0.85, AtkInterval = 1.4, Scale = 1.80, IsBoss = true, ShockwaveCooldown = 8.5, AccentColor = Color3.fromRGB(255, 38, 56) },
	Boss_SiegeCaptain = { Id = "Boss_SiegeCaptain", Name = "Thủ Lĩnh Công Thành", MaxHP = 19500, ATK = 52, Range = 1, MoveSpeed = 0.88, AtkInterval = 1.35, Scale = 1.82, IsBoss = true, ShockwaveCooldown = 8.5, AccentColor = Color3.fromRGB(245, 118, 32) },
	Boss_BanditKing_Ch1Final = { Id = "Boss_BanditKing_Ch1Final", Name = "Vua Đạo Tặc (Trùm Cuối)", MaxHP = 24000, ATK = 56, Range = 1, MoveSpeed = 0.90, AtkInterval = 1.32, Scale = 1.92, IsBoss = true, ShockwaveCooldown = 8.0, AccentColor = Color3.fromRGB(255, 42, 42) },
} :: { [string]: EnemyDef }

ProtoConfig.TOTAL_ROUNDS = 5
ProtoConfig.Floors = {
	[1] = {
		Floor = 1,
		Title = "Tầng 1: Ngôi Làng Bỏ Hoang",
		Subtitle = "Giải Phóng Làng Bỏ Hoang",
		ClearGoldReward = ProtoConfig.FLOOR1_CLEAR_GOLD_REWARD,
		BossName = "VUA ĐẠO TẶC",
		Rounds = {
			[1] = { Round = 1, Title = "Đợt 1: Trinh Sát Cổng Làng", Objective = "Xếp 2 Tướng trên ô Xanh (Cột 1–3), bấm BẮT ĐẦU & kéo dây Energy xả Ulti!", MaxBarricades = 0, DropsEnabled = false, Enemies = { { EnemyId = "BanditScout", Col = 6, Row = 2 }, { EnemyId = "BanditScout", Col = 7, Row = 4 }, { EnemyId = "BanditScout", Col = 6, Row = 5 } } },
			[2] = { Round = 2, Title = "Đợt 2: Đội Tiên Phong & Pháp Sư Băng", Objective = "Dùng Cờ Mục Tiêu | Nhặt [LỬA] Giải Băng cho Tướng! Xong chọn Buff #1!", MaxBarricades = 0, DropsEnabled = true, TriggersBuffSelectAfter = true, Enemies = { { EnemyId = "BanditShield", Col = 6, Row = 2 }, { EnemyId = "BanditShield", Col = 6, Row = 5 }, { EnemyId = "BanditScout", Col = 7, Row = 3 }, { EnemyId = "BanditIceMage", Col = 8, Row = 4 } } },
			[3] = { Round = 3, Title = "Đợt 3: Tiếp Viện Hỏa Băng", Objective = "Nhặt [LỬA] Giải Băng / [BĂNG] Dập Cháy cho team hoặc ném lên nhóm địch!", MaxBarricades = 0, DropsEnabled = true, Enemies = { { EnemyId = "BanditShield", Col = 6, Row = 2 }, { EnemyId = "BanditShield", Col = 6, Row = 5 }, { EnemyId = "BanditScout", Col = 7, Row = 3 }, { EnemyId = "BanditIceMage", Col = 8, Row = 2 }, { EnemyId = "BanditFireMage", Col = 8, Row = 5 } } },
			[4] = { Round = 4, Title = "Đợt 4: Cuồng Chiến & Pháp Sư Sét", Objective = "Dùng [HỒI MÁU] giải Choáng & hồi HP! Hạ Đợt 4 để chọn Buff #2!", MaxBarricades = 0, DropsEnabled = true, TriggersBuffSelectAfter = true, Enemies = { { EnemyId = "BanditBerserker", Col = 6, Row = 2 }, { EnemyId = "BanditBerserker", Col = 6, Row = 5 }, { EnemyId = "BanditShield", Col = 6, Row = 3 }, { EnemyId = "BanditFireMage", Col = 8, Row = 2 }, { EnemyId = "BanditStormMage", Col = 8, Row = 5 } } },
			[5] = { Round = 5, Title = "Đợt 5 — BOSS: VUA ĐẠO TẶC", Objective = "Nhảy [SPACE] né Vòng Sóng Đỏ | Bấm [Q -> E -> R] phá Chiêu Cuối Boss!", MaxBarricades = 0, DropsEnabled = true, HasKeyQTE = true, QTEKeyLength = 3, HasShockwave = true, Enemies = { { EnemyId = "Boss_BanditKing", Col = 7, Row = 3 }, { EnemyId = "BanditShield", Col = 6, Row = 2 }, { EnemyId = "BanditIceMage", Col = 8, Row = 5 } } },
		},
	},
	[2] = {
		Floor = 2,
		Title = "Tầng 2: Phản Công & Bảo Vệ Làng",
		Subtitle = "Rào Tank Tiền Tuyến & Đẩy Lùi Công Thành",
		ClearGoldReward = ProtoConfig.FLOOR2_CLEAR_GOLD_REWARD,
		BossName = "THỦ LĨNH CÔNG THÀNH",
		Rounds = {
			[1] = {
				Round = 1, Title = "Đợt 1: Tiên Phong Trả Thù",
				Objective = "Đặt 1 Rào Tank Tiền Tuyến (6,000 HP, Hút Dame & Phản 8% Sát Thương) trên Cột 2–5, rồi bấm BẮT ĐẦU!",
				MaxBarricades = 1, DropsEnabled = false,
				Enemies = {
					{ EnemyId = "BanditScout", Col = 6, Row = 2 },
					{ EnemyId = "BanditScout", Col = 6, Row = 5 },
					{ EnemyId = "BanditShield", Col = 7, Row = 3 },
					{ EnemyId = "BanditArcher", Col = 8, Row = 4 },
				},
			},
			[2] = {
				Round = 2, Title = "Đợt 2: Phá Rào & Băng Giá",
				Objective = "Rào Tank giữ nguyên HP qua đợt! Nhặt [LÔI ẤN] & [HÚT LỰC] gom địch! Xong chọn Buff #1!",
				MaxBarricades = 1, DropsEnabled = true, TriggersBuffSelectAfter = true,
				Enemies = {
					{ EnemyId = "BanditShield", Col = 6, Row = 2 },
					{ EnemyId = "BanditShield", Col = 6, Row = 5 },
					{ EnemyId = "BanditScout", Col = 7, Row = 3 },
					{ EnemyId = "BanditScout", Col = 7, Row = 4 },
					{ EnemyId = "BanditIceMage", Col = 8, Row = 3 },
				},
			},
			[3] = {
				Round = 3, Title = "Đợt 3: Cuồng Chiến Đột Phá",
				Objective = "Tận dụng Rào Tank tiền tuyến (không sửa được — vỡ sẽ Choáng địch 1.2s & dựng mới ở Đợt sau)! Dùng [HÚT LỰC] + [LÔI ẤN]!",
				MaxBarricades = 1, DropsEnabled = true,
				Enemies = {
					{ EnemyId = "BanditBerserker", Col = 6, Row = 2 },
					{ EnemyId = "BanditBerserker", Col = 6, Row = 5 },
					{ EnemyId = "BanditShield", Col = 6, Row = 3 },
					{ EnemyId = "BanditArcher", Col = 8, Row = 2 },
					{ EnemyId = "BanditArcher", Col = 8, Row = 5 },
					{ EnemyId = "BanditFireMage", Col = 8, Row = 4 },
				},
			},
			[4] = {
				Round = 4, Title = "Đợt 4: Đội Pháp Sư Công Thành",
				Objective = "Dời vị trí Rào Tank hợp lý & giải hiệu ứng kịp thời! Hạ Đợt 4 để chọn Buff #2!",
				MaxBarricades = 1, DropsEnabled = true, TriggersBuffSelectAfter = true,
				Enemies = {
					{ EnemyId = "BanditBerserker", Col = 6, Row = 2 },
					{ EnemyId = "BanditBerserker", Col = 6, Row = 5 },
					{ EnemyId = "BanditShield", Col = 6, Row = 3 },
					{ EnemyId = "BanditShield", Col = 6, Row = 4 },
					{ EnemyId = "BanditIceMage", Col = 8, Row = 2 },
					{ EnemyId = "BanditStormMage", Col = 8, Row = 5 },
				},
			},
			[5] = {
				Round = 5, Title = "Đợt 5 — BOSS: THỦ LĨNH CÔNG THÀNH",
				Objective = "Nhảy [SPACE] né Sóng Công Thành | Bấm [Q -> E -> R] phá Chiêu Cuối Boss!",
				MaxBarricades = 1, DropsEnabled = true, HasKeyQTE = true, QTEKeyLength = 3, HasShockwave = true,
				Enemies = {
					{ EnemyId = "Boss_SiegeCaptain", Col = 7, Row = 3 },
					{ EnemyId = "BanditShield", Col = 6, Row = 2 },
					{ EnemyId = "BanditShield", Col = 6, Row = 5 },
					{ EnemyId = "BanditFireMage", Col = 8, Row = 2 },
					{ EnemyId = "BanditArcher", Col = 8, Row = 5 },
				},
			},
		},
	},
	[3] = {
		Floor = 3,
		Title = "Tầng 3: Đột Kích Doanh Trại Đạo Tặc",
		Subtitle = "Đêm Hỏa Công & Trùm Cuối Chương 1",
		ClearGoldReward = ProtoConfig.FLOOR3_CLEAR_GOLD_REWARD,
		BossName = "VUA ĐẠO TẶC (TRÙM CUỐI)",
		HasTorchRaid = true,
		Rounds = {
			[1] = {
				Round = 1, Title = "Đợt 1: Phá Cổng Doanh Trại",
				Objective = "Tiêu diệt tiền đồn, sau đó cầm Đuốc bấm [E] thiêu rụi Căn Cứ Đạo Tặc!",
				MaxBarricades = 0, DropsEnabled = true, HasSupplyTents = true,
				Enemies = {
					{ EnemyId = "BanditShield", Col = 6, Row = 2 },
					{ EnemyId = "BanditShield", Col = 6, Row = 5 },
					{ EnemyId = "BanditScout", Col = 7, Row = 3 },
					{ EnemyId = "BanditScout", Col = 7, Row = 4 },
					{ EnemyId = "BanditArcher", Col = 8, Row = 3 },
				},
			},
			[2] = {
				Round = 2, Title = "Đợt 2: Vệ Binh Hỏa Ngục",
				Objective = "Dập lửa bằng [BĂNG] & dùng [HÚT LỰC] + [LÔI ẤN]! Xong chọn Buff #1 & Hỏa Công!",
				MaxBarricades = 0, DropsEnabled = true, HasSupplyTents = true, TriggersBuffSelectAfter = true,
				Enemies = {
					{ EnemyId = "BanditBerserker", Col = 6, Row = 2 },
					{ EnemyId = "BanditBerserker", Col = 6, Row = 5 },
					{ EnemyId = "BanditShield", Col = 6, Row = 3 },
					{ EnemyId = "BanditShield", Col = 6, Row = 4 },
					{ EnemyId = "BanditFireMage", Col = 8, Row = 3 },
				},
			},
			[3] = {
				Round = 3, Title = "Đợt 3: Phản Kích Tứ Phía",
				Objective = "Đốt càng nhiều căn cứ địch, quân tiếp viện càng giảm mạnh!",
				MaxBarricades = 0, DropsEnabled = true, HasSupplyTents = true,
				Enemies = {
					{ EnemyId = "BanditBerserker", Col = 6, Row = 2 },
					{ EnemyId = "BanditBerserker", Col = 6, Row = 5 },
					{ EnemyId = "BanditArcher", Col = 8, Row = 1 },
					{ EnemyId = "BanditArcher", Col = 8, Row = 6 },
					{ EnemyId = "BanditIceMage", Col = 8, Row = 3 },
					{ EnemyId = "BanditStormMage", Col = 8, Row = 4 },
				},
			},
			[4] = {
				Round = 4, Title = "Đợt 4: Cận Vệ Vua Đạo Tặc",
				Objective = "Hạ đội Cận Vệ để chọn Buff #2 & đốt nốt Căn Cứ trước trận Trùm Cuối!",
				MaxBarricades = 0, DropsEnabled = true, HasSupplyTents = true, TriggersBuffSelectAfter = true,
				Enemies = {
					{ EnemyId = "BanditShield", Col = 6, Row = 2 },
					{ EnemyId = "BanditShield", Col = 6, Row = 5 },
					{ EnemyId = "BanditBerserker", Col = 6, Row = 3 },
					{ EnemyId = "BanditBerserker", Col = 6, Row = 4 },
					{ EnemyId = "BanditFireMage", Col = 8, Row = 2 },
					{ EnemyId = "BanditIceMage", Col = 8, Row = 4 },
					{ EnemyId = "BanditStormMage", Col = 8, Row = 5 },
				},
			},
			[5] = {
				Round = 5, Title = "Đợt 5 — TRÙM CUỐI CHƯƠNG 1: VUA ĐẠO TẶC",
				Objective = "Nhảy [SPACE] né Sóng Hỏa Ngục | Bấm [Q -> E -> R] phá Chiêu Cuối Trùm Cuối!",
				MaxBarricades = 0, DropsEnabled = true, HasSupplyTents = true, HasKeyQTE = true, QTEKeyLength = 3, HasShockwave = true,
				Enemies = {
					{ EnemyId = "Boss_BanditKing_Ch1Final", Col = 7, Row = 3 },
					{ EnemyId = "BanditShield", Col = 6, Row = 2 },
					{ EnemyId = "BanditShield", Col = 6, Row = 5 },
					{ EnemyId = "BanditFireMage", Col = 8, Row = 2 },
					{ EnemyId = "BanditStormMage", Col = 8, Row = 5 },
				},
			},
		},
	},
} :: { [number]: FloorDef }

ProtoConfig.Rounds = ProtoConfig.Floors[1].Rounds

ProtoConfig.BuffOrder = { "WarlordFury", "AegisBlessing", "ThunderTempo", "BloodSiphon", "ExecutionerEdge", "StormSeal" }
ProtoConfig.Buffs = {
	WarlordFury = { Id = "WarlordFury", Title = "Cuồng Nộ Chiến Thần", EffectText = "+35% ATK cho toàn đội hình", Badge = "ATK+", Color = Color3.fromRGB(239, 68, 68), AtkPct = 0.35 },
	AegisBlessing = { Id = "AegisBlessing", Title = "Khiên Thánh Vệ", EffectText = "+40% Max HP & Hồi 100% HP toàn đội", Badge = "HP+", Color = Color3.fromRGB(56, 189, 248), MaxHpPct = 0.40, FullHeal = true },
	ThunderTempo = { Id = "ThunderTempo", Title = "Tốc Chiến Lôi Ảnh", EffectText = "+35% Tốc Độ Đánh toàn đội", Badge = "SPD+", Color = Color3.fromRGB(250, 204, 21), AtkSpeedPct = 0.35 },
	BloodSiphon = { Id = "BloodSiphon", Title = "Huyết Ấn Hấp Thụ", EffectText = "+22% Lifesteal mỗi đòn đánh", Badge = "LIFE", Color = Color3.fromRGB(225, 29, 72), LifestealPct = 0.22 },
	ExecutionerEdge = { Id = "ExecutionerEdge", Title = "Chí Mạng Đoạt Mệnh", EffectText = "+35% Tỷ lệ Chí Mạng (x2.0 DMG)", Badge = "CRIT", Color = Color3.fromRGB(168, 85, 247), CritChance = 0.35, CritMult = 2.0 },
	StormSeal = { Id = "StormSeal", Title = "Lôi Ấn Hộ Thể", EffectText = "Tự động giáng sét 280 DMG lên địch mỗi 3.0s", Badge = "ZAP", Color = Color3.fromRGB(34, 211, 238), StormInterval = 3.0, StormDamage = 280 },
} :: { [string]: BuffDef }

return ProtoConfig