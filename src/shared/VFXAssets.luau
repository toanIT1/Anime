--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VFXAssets = {}

export type VFXTextureMap = {
	Ptc_ShockRingSharp: string,
	Ptc_SoftGlowOrb: string,
	Ptc_PlasmaOrb: string,
	Ptc_ImpactStar4: string,
	Ptc_SparkStreak: string,
	Ptc_DarkWispySmoke: string,
	Beam_LightningJagged: string,
	Beam_BlackLightningCore: string,
	Beam_VoidSmoke: string,
	Ground_LinearTrench: string,
	FX_SpaceShatter: string,
	Canon_VoidCosmos: string,
	Canon_BlackHoleHalo: string,
	Beam_EnergyFlow: string,
	Beam_EnergySpiral: string,
	Beam_SlashRibbon: string,
	Beam_AnimeFlame: string,
	Beam_ChainLink: string,
	Beam_GalaxyStream: string,
	Ptc_ShockRingDust: string,
	Ptc_ImpactStarBurst: string,
	Ptc_CrescentSlash2D: string,
	Ptc_SpeedLines: string,
	Ptc_HakiWaveRing: string,
	Ptc_AnimeSmokeCloud: string,
	Ptc_AnimeFireTongue: string,
	Ptc_CursedAuraFlame: string,
	Ptc_StormCloud: string,
	Ptc_SparkleStar: string,
	Ptc_DebrisRock2D: string,
	Ptc_ElectricArc: string,
	Ptc_BlackFlashBolt: string,
	Ptc_EclipseCore: string,
	Canon_SakuraPetal: string,
	Canon_ScissorCutLine: string,
	Canon_Ratio73Ruler: string,
	Canon_MagicCircleRune: string,
	Canon_RoomHexGrid: string,
	Canon_BloodWaterRipple: string,
	Ground_CraterCrack: string,
	Ground_ScorchMark: string,
	UI_TargetLockRing: string,
	FX_AuraVerticalFlow: string,
	Beam_KameCorePlasma: string,
	Ptc_MuzzleFlareSpikes: string,
	Ptc_WindPressureRing: string,
	FX_MeshEnergyShell: string,
	Ptc_AnimeImpactFlash: string,
	Ground_EnergyFissureGlow: string,
	Canon_KienzanSawDisc: string,
	Canon_MafubaSealTalisman: string,
	Canon_KikohoDiamondSight: string,
	Canon_HakaiDestroyOrb: string,
	Canon_UltraInstinctHeatAura: string,
	Canon_DimensionGlassShatter: string,
	Canon_FirePhoenixWings: string,
	Canon_NikaCloudRibbon: string,
	Canon_ConquerorHakiCross: string,
	Canon_DragonScaleFlame: string,
	Canon_SanjiBlueFlameKick: string,
	Canon_RobinFleurBurst: string,
	Canon_InumakiSnakeFangs: string,
	Canon_NobaraRoseThorns: string,
	Canon_TenShadowsInkPool: string,
	Canon_RikaCursedEye: string,
	Canon_JacobsLadderHalo: string,
	Canon_ShrineCleaveGrid: string,
	Canon_PiccoloHellzoneOrbs: string,
	Canon_GohanSSJ2Sparks: string,
	Canon_BeastSpiralDrill: string,
	Canon_TrunksBurningFlare: string,
	Canon_SwordOfHopeGlyph: string,
	Canon_VegetaFinalFlashArc: string,
	Canon_GokuKameWaveRing: string,
	Canon_BrolyOmegaSphere: string,
	Canon_VegitoSpiritBlade: string,
	Canon_ZeusThunderClaw: string,
	Canon_ZoroThreeBladeCross: string,
	Canon_ZoroHellfireDragon: string,
	Canon_GryphonCrestBurst: string,
	Canon_LuffyRedRocFist: string,
	Canon_KaidoBaguaLightning: string,
	Canon_RogerPirateKingWave: string,
	Canon_MakiPlayfulCloudArc: string,
	Canon_SplitSoulTriangle: string,
	Canon_PandaDrummingWave: string,
	Canon_NobaraResonanceHeart: string,
	Canon_MegumiNueClawBolt: string,
	Canon_YujiDivergentImpact: string,
	Canon_YujiEightfoldStar: string,
	Canon_SukunaFugaThermobaric: string,
	Canon_TojiInvertedSpearStar: string,
	Detail_Krillin_TaiyokenSunburst: string,
	Detail_Krillin_KienzanArcTrail: string,
	Detail_Krillin_CleanSliceCut: string,
	Detail_Roshi_MafubaVortexStream: string,
	Detail_Roshi_ContainmentUrnSigil: string,
	Detail_Roshi_TurtleAuraSteam: string,
	Detail_Tien_SquareCraterStamp: string,
	Detail_Tien_KikohoBlastColumn: string,
	Detail_Tien_ThirdEyeFlash: string,
	Detail_Piccolo_FloatingGrenadeOrb: string,
	Detail_Piccolo_ConvergeLaserWeb: string,
	Detail_Piccolo_DomeDetonationShell: string,
	Detail_Gohan_GokuSpiritSilhouette: string,
	Detail_Gohan_OneHandMuzzleBlast: string,
	Detail_Gohan_GroundSlideShock: string,
	Detail_GohanBeast_ForeheadSparkCore: string,
	Detail_GohanBeast_SonicConeRings: string,
	Detail_GohanBeast_CrimsonSkyPillar: string,
	Detail_Trunks_HandSealFlashRing: string,
	Detail_Trunks_SolarHeatTrail: string,
	Detail_Trunks_FireDomeCinders: string,
	Detail_TrunksEvo_HopeBladeSilhouette: string,
	Detail_TrunksEvo_DualRageAura: string,
	Detail_TrunksEvo_SkyCleaveTrench: string,
	Detail_Vegeta_DualPalmLightningBridge: string,
	Detail_Vegeta_FinalFlashBeamCore: string,
	Detail_Vegeta_SkyHorizonFlare: string,
	Detail_VegetaEvo_DestroyerFlameAura: string,
	Detail_VegetaEvo_ErasureDustVortex: string,
	Detail_VegetaEvo_VoidCollapseImplosion: string,
	Detail_Goku_CuppedPalmCoreStar: string,
	Detail_Goku_BackblastGaleCone: string,
	Detail_Goku_GroundTrenchScorch: string,
	Detail_GokuUI_AirPunchShockRing: string,
	Detail_GokuUI_GalaxyBeamStream: string,
	Detail_GokuUI_NebulaNovaBurst: string,
	Detail_Broly_BerserkStompCrater: string,
	Detail_Broly_MeteorFlareTail: string,
	Detail_Broly_EmeraldVolcanoPlume: string,
	Detail_BrolyEvo_MouthRoarAperture: string,
	Detail_BrolyEvo_PrismaticRiftStream: string,
	Detail_BrolyEvo_SeaOfFireGround: string,
	Detail_Vegito_PotaraFusionStar: string,
	Detail_Vegito_DualHelixFinalStream: string,
	Detail_Vegito_SpiritSwordPierceWave: string,
	Detail_Usopp_KabutoSlingSnap: string,
	Detail_Usopp_PhoenixBirdHead: string,
	Detail_Usopp_FlameFeatherScatter: string,
	Detail_Chopper_RumbleBallGlow: string,
	Detail_Chopper_SakuraVortexFloor: string,
	Detail_Chopper_HealingLightPillar: string,
	Detail_Nami_ZeusCloudSilhouette: string,
	Detail_Nami_ClimaTactWindSwirl: string,
	Detail_Nami_ElectricGroundGrid: string,
	Detail_Sanji_SkyWalkAirRing: string,
	Detail_Sanji_IfritFlameArcRibbon: string,
	Detail_Sanji_BoeufBurstPillar: string,
	Detail_Robin_GiantPalmSilhouette: string,
	Detail_Robin_FleurCrossBurst: string,
	Detail_Robin_ClapCrushShockwave: string,
	Detail_LawEvo_KikokuPunctureBlade: string,
	Detail_LawEvo_SurgicalDomeRim: string,
	Detail_LawEvo_InternalShockGeyser: string,
	Detail_Zoro_SpinningBladeCyclone: string,
	Detail_Zoro_DashWindStreak: string,
	Detail_Zoro_SheatheClickFlash: string,
	Detail_ZoroEvo_EnmaHellfireAura: string,
	Detail_ZoroEvo_DragonTornadoCoil: string,
	Detail_ZoroEvo_GroundCleaveScars: string,
	Detail_Shanks_HakiPressureFloor: string,
	Detail_Shanks_GryphonDrawArc: string,
	Detail_Shanks_BlackRedBoltPillar: string,
	Detail_ShanksEvo_TwinXCrossSlash: string,
	Detail_ShanksEvo_EmperorSkySplit: string,
	Detail_ShanksEvo_GryphonTalonImpact: string,
	Detail_Luffy_RedRocFistSilhouette: string,
	Detail_Luffy_ArmamentHeatSpiral: string,
	Detail_Luffy_MagmaMushroomPlume: string,
	Detail_LuffyG5_BajrangFistSilhouette: string,
	Detail_LuffyG5_DawnSunburstHalo: string,
	Detail_LuffyG5_DrumsOfLiberationRing: string,
	Detail_Kaido_KanaboSwingArc: string,
	Detail_Kaido_PurpleStormAura: string,
	Detail_Kaido_ChainLightningDetonation: string,
	Detail_KaidoEvo_FlameDragonHead: string,
	Detail_KaidoEvo_SpiralDragonBody: string,
	Detail_KaidoEvo_MagmaCraterSea: string,
	Detail_Roger_AceBladeConquerorFlow: string,
	Detail_Roger_OceanSplitTwinWave: string,
	Detail_Roger_PirateKingCrownShock: string,
	Detail_Maki_PlayfulCloudWhip: string,
	Detail_Maki_DashFootSkid: string,
	Detail_Maki_OverheadSlamCross: string,
	Detail_MakiEvo_SplitSoulBlade: string,
	Detail_MakiEvo_SonicGhostAfterimage: string,
	Detail_MakiEvo_SoulShatterBurst: string,
	Detail_Panda_ChestBeatPulse: string,
	Detail_Panda_GorillaFistImpact: string,
	Detail_Panda_InternalVibrationRings: string,
	Detail_Nobara_CursedIronNails: string,
	Detail_Nobara_FingerSnapSpark: string,
	Detail_Nobara_HairpinSpikeEruption: string,
	Detail_NobaraEvo_StrawDollSigil: string,
	Detail_NobaraEvo_SoulLinkVeinBeam: string,
	Detail_NobaraEvo_ThornyBloomFinale: string,
	Detail_Nanami_OvertimeTieFlame: string,
	Detail_Nanami_WeakpointCrosshair: string,
	Detail_Nanami_CollapseShatterWave: string,
	Detail_Inumaki_SonicConeWave: string,
	Detail_Inumaki_GravityCrushSeal: string,
	Detail_Inumaki_AirFlattenBurst: string,
	Detail_Megumi_DivineDogSilhouette: string,
	Detail_Megumi_NueThunderWings: string,
	Detail_Megumi_ShadowInkSplash: string,
	Detail_MegumiEvo_MahoragaWheelHalo: string,
	Detail_MegumiEvo_ShadowTendrilWhip: string,
	Detail_MegumiEvo_GardenSpinePillar: string,
	Detail_Yuji_DivergentFistAura: string,
	Detail_Yuji_BlackFlashCrackSpace: string,
	Detail_Yuji_SparksOfBlackWeb: string,
	Detail_YujiEvo_AwakenedEyeSpiral: string,
	Detail_YujiEvo_SoulBoundarySever: string,
	Detail_YujiEvo_BlackFlashSkyPillar: string,
	Detail_YujiEvo2_DomainBarrierFloor: string,
	Detail_YujiEvo2_BlitzDashLightning: string,
	Detail_YujiEvo2_EightfoldSupernova: string,
	Detail_Yuta_RikaSpectralClaws: string,
	Detail_Yuta_RingCurseFlash: string,
	Detail_Yuta_PureLoveBeamCore: string,
	Detail_YutaEvo_SwordGraveyardRing: string,
	Detail_YutaEvo_ThinIceBreakerCrack: string,
	Detail_YutaEvo_JacobsLadderPillar: string,
	Detail_Gojo_SixEyesGlint: string,
	Detail_Gojo_BlueRedGravitySwirl: string,
	Detail_Gojo_HollowPurpleConicWake: string,
	Detail_GojoEvo_SkyAscentWindColumn: string,
	Detail_GojoEvo_UnlimitedPurpleSun: string,
	Detail_GojoEvo_SkyDropImpactCrown: string,
	Detail_GojoEvo2_InfiniteInfoStreams: string,
	Detail_GojoEvo2_VoidBarrierCrack: string,
	Detail_GojoEvo2_StunLightCage: string,
	Detail_Sukuna_MalevolentShrineSilhouette: string,
	Detail_Sukuna_EnmatenSealFloor: string,
	Detail_Sukuna_InvisibleCleaveArcs: string,
	Detail_SukunaEvo_WorldSlashTear: string,
	Detail_SukunaEvo_FugaFlameBowArrow: string,
	Detail_SukunaEvo_ThermobaricRingWave: string,
	Detail_Toji_InvertedSpearBlade: string,
	Detail_Toji_ThousandMileChainWhip: string,
	Detail_Toji_CursedNullifyVacuum: string,
}

export type VFXMeshMap = {
	Mesh_ShockRing: string,
	Mesh_WindCone: string,
	Mesh_SwirlSphere: string,
	Mesh_DomainSphere_Inverted: string,
	Mesh_DebrisRock: string,
	Mesh_CraterBowl: string,
	Mesh_VortexTornado: string,
	Mesh_EnergyTube: string,
	Mesh_HalfDome: string,
	Mesh_SlashCrescent: string,
	Mesh_SlashWaveWide: string,
	Mesh_RazorDisc: string,
	Mesh_CursedSpike: string,
	Mesh_SpaceTear: string,
	Mesh_GiantFist: string,
	Mesh_GiantPalm: string,
	Mesh_EnergyBlade: string,
	Mesh_DharmaWheel: string,
	Mesh_DragonHead: string,
	Mesh_EnergyWingPair: string,
	Mesh_FlameBow: string,
	Mesh_FlameArrow: string,
	Mesh_ShrineTorii: string,
	Mesh_ThunderCloud: string,
	Mesh_InvertedSpear: string,
	Mesh_StrawDoll: string,
}

VFXAssets.Textures = {
	Ptc_ShockRingSharp = "rbxassetid://132730191393105",
	Ptc_SoftGlowOrb = "rbxassetid://116089156200269",
	Ptc_PlasmaOrb = "rbxassetid://132324821472088",
	Ptc_ImpactStar4 = "rbxassetid://115208172614743",
	Ptc_SparkStreak = "rbxassetid://139406884024769",
	Ptc_DarkWispySmoke = "rbxassetid://77937206320644",
	Beam_LightningJagged = "rbxassetid://131208879028327",
	Beam_BlackLightningCore = "rbxassetid://72229245715285",
	Beam_VoidSmoke = "rbxassetid://137470633598579",
	Ground_LinearTrench = "rbxassetid://103670730507289",
	FX_SpaceShatter = "rbxassetid://108664452324094",
	Canon_VoidCosmos = "rbxassetid://121594632277494",
	Canon_BlackHoleHalo = "rbxassetid://89058442799624",
	Beam_EnergyFlow = "rbxassetid://101673990419724",
	Beam_EnergySpiral = "rbxassetid://78820197667096",
	Beam_SlashRibbon = "rbxassetid://129092299773020",
	Beam_AnimeFlame = "rbxassetid://108274637073391",
	Beam_ChainLink = "rbxassetid://96393951498259",
	Beam_GalaxyStream = "rbxassetid://117612245901812",
	Ptc_ShockRingDust = "rbxassetid://114569605548231",
	Ptc_ImpactStarBurst = "rbxassetid://84115212205791",
	Ptc_CrescentSlash2D = "rbxassetid://121631317164194",
	Ptc_SpeedLines = "rbxassetid://121502510576540",
	Ptc_HakiWaveRing = "rbxassetid://104084015941121",
	Ptc_AnimeSmokeCloud = "rbxassetid://77273478066085",
	Ptc_AnimeFireTongue = "rbxassetid://82937949574139",
	Ptc_CursedAuraFlame = "rbxassetid://119077348410371",
	Ptc_StormCloud = "rbxassetid://136796174329875",
	Ptc_SparkleStar = "rbxassetid://133247998503233",
	Ptc_DebrisRock2D = "rbxassetid://138249292040236",
	Ptc_ElectricArc = "rbxassetid://108639653159118",
	Ptc_BlackFlashBolt = "rbxassetid://72007845844351",
	Ptc_EclipseCore = "rbxassetid://131039733837570",
	Canon_SakuraPetal = "rbxassetid://82112311967499",
	Canon_ScissorCutLine = "rbxassetid://131716018951805",
	Canon_Ratio73Ruler = "rbxassetid://87850267740485",
	Canon_MagicCircleRune = "rbxassetid://111725384492704",
	Canon_RoomHexGrid = "rbxassetid://121851824733101",
	Canon_BloodWaterRipple = "rbxassetid://120483987708656",
	Ground_CraterCrack = "rbxassetid://105459072645668",
	Ground_ScorchMark = "rbxassetid://121816169904955",
	UI_TargetLockRing = "rbxassetid://114537561770859",
	FX_AuraVerticalFlow = "rbxassetid://92048561337753",
	Beam_KameCorePlasma = "rbxassetid://71019374827414",
	Ptc_MuzzleFlareSpikes = "rbxassetid://139281093576595",
	Ptc_WindPressureRing = "rbxassetid://80670747006025",
	FX_MeshEnergyShell = "rbxassetid://119074758113633",
	Ptc_AnimeImpactFlash = "rbxassetid://102181091560997",
	Ground_EnergyFissureGlow = "rbxassetid://127972113875641",
	Canon_KienzanSawDisc = "rbxassetid://89626698860379",
	Canon_MafubaSealTalisman = "rbxassetid://86811662426285",
	Canon_KikohoDiamondSight = "rbxassetid://82617323819782",
	Canon_HakaiDestroyOrb = "rbxassetid://106564424475763",
	Canon_UltraInstinctHeatAura = "rbxassetid://118748149300342",
	Canon_DimensionGlassShatter = "rbxassetid://93911109801324",
	Canon_FirePhoenixWings = "rbxassetid://132325062895545",
	Canon_NikaCloudRibbon = "rbxassetid://122010855079046",
	Canon_ConquerorHakiCross = "rbxassetid://125592012310080",
	Canon_DragonScaleFlame = "rbxassetid://122501784734741",
	Canon_SanjiBlueFlameKick = "rbxassetid://125011451282550",
	Canon_RobinFleurBurst = "rbxassetid://116988860754765",
	Canon_InumakiSnakeFangs = "rbxassetid://105177069995585",
	Canon_NobaraRoseThorns = "rbxassetid://71967560518435",
	Canon_TenShadowsInkPool = "rbxassetid://106320514558713",
	Canon_RikaCursedEye = "rbxassetid://78740617781494",
	Canon_JacobsLadderHalo = "rbxassetid://78641700146248",
	Canon_ShrineCleaveGrid = "rbxassetid://106356209802666",
	Canon_PiccoloHellzoneOrbs = "rbxassetid://130535880404874",
	Canon_GohanSSJ2Sparks = "rbxassetid://110628932633132",
	Canon_BeastSpiralDrill = "rbxassetid://74027271729784",
	Canon_TrunksBurningFlare = "rbxassetid://118428873605793",
	Canon_SwordOfHopeGlyph = "rbxassetid://72652100402126",
	Canon_VegetaFinalFlashArc = "rbxassetid://127598500856730",
	Canon_GokuKameWaveRing = "rbxassetid://122398089111548",
	Canon_BrolyOmegaSphere = "rbxassetid://135959397514138",
	Canon_VegitoSpiritBlade = "rbxassetid://113866544778164",
	Canon_ZeusThunderClaw = "rbxassetid://96248941342303",
	Canon_ZoroThreeBladeCross = "rbxassetid://79333646834434",
	Canon_ZoroHellfireDragon = "rbxassetid://109282064617515",
	Canon_GryphonCrestBurst = "rbxassetid://120642435428526",
	Canon_LuffyRedRocFist = "rbxassetid://72707525809008",
	Canon_KaidoBaguaLightning = "rbxassetid://96727288868801",
	Canon_RogerPirateKingWave = "rbxassetid://115061107009299",
	Canon_MakiPlayfulCloudArc = "rbxassetid://79092728345792",
	Canon_SplitSoulTriangle = "rbxassetid://97456651159174",
	Canon_PandaDrummingWave = "rbxassetid://100868015955939",
	Canon_NobaraResonanceHeart = "rbxassetid://137725041141019",
	Canon_MegumiNueClawBolt = "rbxassetid://127900340740467",
	Canon_YujiDivergentImpact = "rbxassetid://127609691523579",
	Canon_YujiEightfoldStar = "rbxassetid://134519550682223",
	Canon_SukunaFugaThermobaric = "rbxassetid://140104472851453",
	Canon_TojiInvertedSpearStar = "rbxassetid://115829016832671",
	Detail_Krillin_TaiyokenSunburst = "rbxassetid://112110204659991",
	Detail_Krillin_KienzanArcTrail = "rbxassetid://89761424405639",
	Detail_Krillin_CleanSliceCut = "rbxassetid://104613903532383",
	Detail_Roshi_MafubaVortexStream = "rbxassetid://136397941907793",
	Detail_Roshi_ContainmentUrnSigil = "rbxassetid://119656308135043",
	Detail_Roshi_TurtleAuraSteam = "rbxassetid://91713063099678",
	Detail_Tien_SquareCraterStamp = "rbxassetid://134287336311734",
	Detail_Tien_KikohoBlastColumn = "rbxassetid://74562260565389",
	Detail_Tien_ThirdEyeFlash = "rbxassetid://125939408772332",
	Detail_Piccolo_FloatingGrenadeOrb = "rbxassetid://95922216600512",
	Detail_Piccolo_ConvergeLaserWeb = "rbxassetid://118254434368372",
	Detail_Piccolo_DomeDetonationShell = "rbxassetid://131757334257994",
	Detail_Gohan_GokuSpiritSilhouette = "rbxassetid://140349358568721",
	Detail_Gohan_OneHandMuzzleBlast = "rbxassetid://117518582539492",
	Detail_Gohan_GroundSlideShock = "rbxassetid://79141614676134",
	Detail_GohanBeast_ForeheadSparkCore = "rbxassetid://97146748737623",
	Detail_GohanBeast_SonicConeRings = "rbxassetid://107120386192427",
	Detail_GohanBeast_CrimsonSkyPillar = "rbxassetid://134817980919713",
	Detail_Trunks_HandSealFlashRing = "rbxassetid://122814257691367",
	Detail_Trunks_SolarHeatTrail = "rbxassetid://77359397736388",
	Detail_Trunks_FireDomeCinders = "rbxassetid://119925441126488",
	Detail_TrunksEvo_HopeBladeSilhouette = "rbxassetid://75129737169158",
	Detail_TrunksEvo_DualRageAura = "rbxassetid://140095920338581",
	Detail_TrunksEvo_SkyCleaveTrench = "rbxassetid://77183310228193",
	Detail_Vegeta_DualPalmLightningBridge = "rbxassetid://76028730110944",
	Detail_Vegeta_FinalFlashBeamCore = "rbxassetid://74182147580611",
	Detail_Vegeta_SkyHorizonFlare = "rbxassetid://83658286884866",
	Detail_VegetaEvo_DestroyerFlameAura = "rbxassetid://130990260494566",
	Detail_VegetaEvo_ErasureDustVortex = "rbxassetid://84758397223256",
	Detail_VegetaEvo_VoidCollapseImplosion = "rbxassetid://117416539329038",
	Detail_Goku_CuppedPalmCoreStar = "rbxassetid://131344194726969",
	Detail_Goku_BackblastGaleCone = "rbxassetid://85901648226543",
	Detail_Goku_GroundTrenchScorch = "rbxassetid://124488753872572",
	Detail_GokuUI_AirPunchShockRing = "rbxassetid://106086050986431",
	Detail_GokuUI_GalaxyBeamStream = "rbxassetid://115194011231841",
	Detail_GokuUI_NebulaNovaBurst = "rbxassetid://136756451586705",
	Detail_Broly_BerserkStompCrater = "rbxassetid://70722781171712",
	Detail_Broly_MeteorFlareTail = "rbxassetid://97053977038613",
	Detail_Broly_EmeraldVolcanoPlume = "rbxassetid://96956441501966",
	Detail_BrolyEvo_MouthRoarAperture = "rbxassetid://128959297440027",
	Detail_BrolyEvo_PrismaticRiftStream = "rbxassetid://105514813005013",
	Detail_BrolyEvo_SeaOfFireGround = "rbxassetid://121760215217989",
	Detail_Vegito_PotaraFusionStar = "rbxassetid://117568914641696",
	Detail_Vegito_DualHelixFinalStream = "rbxassetid://125759464458759",
	Detail_Vegito_SpiritSwordPierceWave = "rbxassetid://129078587564806",
	Detail_Usopp_KabutoSlingSnap = "rbxassetid://123945964465893",
	Detail_Usopp_PhoenixBirdHead = "rbxassetid://83581282271690",
	Detail_Usopp_FlameFeatherScatter = "rbxassetid://109367164029127",
	Detail_Chopper_RumbleBallGlow = "rbxassetid://85126328423488",
	Detail_Chopper_SakuraVortexFloor = "rbxassetid://126493538940300",
	Detail_Chopper_HealingLightPillar = "rbxassetid://108934846394174",
	Detail_Nami_ZeusCloudSilhouette = "rbxassetid://84619015073737",
	Detail_Nami_ClimaTactWindSwirl = "rbxassetid://78942501276753",
	Detail_Nami_ElectricGroundGrid = "rbxassetid://107534663812952",
	Detail_Sanji_SkyWalkAirRing = "rbxassetid://90359114453362",
	Detail_Sanji_IfritFlameArcRibbon = "rbxassetid://122039378189342",
	Detail_Sanji_BoeufBurstPillar = "rbxassetid://134342449896759",
	Detail_Robin_GiantPalmSilhouette = "rbxassetid://135764024454927",
	Detail_Robin_FleurCrossBurst = "rbxassetid://129686975617309",
	Detail_Robin_ClapCrushShockwave = "rbxassetid://128850579543557",
	Detail_LawEvo_KikokuPunctureBlade = "rbxassetid://133163272483373",
	Detail_LawEvo_SurgicalDomeRim = "rbxassetid://112064366488277",
	Detail_LawEvo_InternalShockGeyser = "rbxassetid://128348342137349",
	Detail_Zoro_SpinningBladeCyclone = "rbxassetid://94309424787491",
	Detail_Zoro_DashWindStreak = "rbxassetid://105289633671841",
	Detail_Zoro_SheatheClickFlash = "rbxassetid://116542503225666",
	Detail_ZoroEvo_EnmaHellfireAura = "rbxassetid://130398833811276",
	Detail_ZoroEvo_DragonTornadoCoil = "rbxassetid://91832298451166",
	Detail_ZoroEvo_GroundCleaveScars = "rbxassetid://119781760333690",
	Detail_Shanks_HakiPressureFloor = "rbxassetid://101293578765721",
	Detail_Shanks_GryphonDrawArc = "rbxassetid://111651458598241",
	Detail_Shanks_BlackRedBoltPillar = "rbxassetid://74338047322222",
	Detail_ShanksEvo_TwinXCrossSlash = "rbxassetid://140404139706624",
	Detail_ShanksEvo_EmperorSkySplit = "rbxassetid://123795373476871",
	Detail_ShanksEvo_GryphonTalonImpact = "rbxassetid://103084506297195",
	Detail_Luffy_RedRocFistSilhouette = "rbxassetid://108213568993495",
	Detail_Luffy_ArmamentHeatSpiral = "rbxassetid://106017282008261",
	Detail_Luffy_MagmaMushroomPlume = "rbxassetid://107604051550353",
	Detail_LuffyG5_BajrangFistSilhouette = "rbxassetid://81635748953504",
	Detail_LuffyG5_DawnSunburstHalo = "rbxassetid://100627525811233",
	Detail_LuffyG5_DrumsOfLiberationRing = "rbxassetid://104948576149326",
	Detail_Kaido_KanaboSwingArc = "rbxassetid://96388023149356",
	Detail_Kaido_PurpleStormAura = "rbxassetid://120986953231608",
	Detail_Kaido_ChainLightningDetonation = "rbxassetid://84515901468591",
	Detail_KaidoEvo_FlameDragonHead = "rbxassetid://123625376112723",
	Detail_KaidoEvo_SpiralDragonBody = "rbxassetid://128913676989373",
	Detail_KaidoEvo_MagmaCraterSea = "rbxassetid://97448531940502",
	Detail_Roger_AceBladeConquerorFlow = "rbxassetid://124039292430181",
	Detail_Roger_OceanSplitTwinWave = "rbxassetid://126923831160766",
	Detail_Roger_PirateKingCrownShock = "rbxassetid://113046707468220",
	Detail_Maki_PlayfulCloudWhip = "rbxassetid://139416738226781",
	Detail_Maki_DashFootSkid = "rbxassetid://108135796773911",
	Detail_Maki_OverheadSlamCross = "rbxassetid://72449416507086",
	Detail_MakiEvo_SplitSoulBlade = "rbxassetid://140709361281825",
	Detail_MakiEvo_SonicGhostAfterimage = "rbxassetid://128347162024277",
	Detail_MakiEvo_SoulShatterBurst = "rbxassetid://138072904411950",
	Detail_Panda_ChestBeatPulse = "rbxassetid://97265466784446",
	Detail_Panda_GorillaFistImpact = "rbxassetid://138443164646500",
	Detail_Panda_InternalVibrationRings = "rbxassetid://101831109237504",
	Detail_Nobara_CursedIronNails = "rbxassetid://95370169366714",
	Detail_Nobara_FingerSnapSpark = "rbxassetid://118493046723591",
	Detail_Nobara_HairpinSpikeEruption = "rbxassetid://140437752958143",
	Detail_NobaraEvo_StrawDollSigil = "rbxassetid://109884440648624",
	Detail_NobaraEvo_SoulLinkVeinBeam = "rbxassetid://122144626561442",
	Detail_NobaraEvo_ThornyBloomFinale = "rbxassetid://119169507718165",
	Detail_Nanami_OvertimeTieFlame = "rbxassetid://128765568065395",
	Detail_Nanami_WeakpointCrosshair = "rbxassetid://112398838435543",
	Detail_Nanami_CollapseShatterWave = "rbxassetid://129599571079147",
	Detail_Inumaki_SonicConeWave = "rbxassetid://120149965724996",
	Detail_Inumaki_GravityCrushSeal = "rbxassetid://102288544383224",
	Detail_Inumaki_AirFlattenBurst = "rbxassetid://122849105180013",
	Detail_Megumi_DivineDogSilhouette = "rbxassetid://122406020940962",
	Detail_Megumi_NueThunderWings = "rbxassetid://81046418712099",
	Detail_Megumi_ShadowInkSplash = "rbxassetid://84957898334492",
	Detail_MegumiEvo_MahoragaWheelHalo = "rbxassetid://107843788320521",
	Detail_MegumiEvo_ShadowTendrilWhip = "rbxassetid://109780430352732",
	Detail_MegumiEvo_GardenSpinePillar = "rbxassetid://106181059587860",
	Detail_Yuji_DivergentFistAura = "rbxassetid://119310580126649",
	Detail_Yuji_BlackFlashCrackSpace = "rbxassetid://106984671174818",
	Detail_Yuji_SparksOfBlackWeb = "rbxassetid://121320352779418",
	Detail_YujiEvo_AwakenedEyeSpiral = "rbxassetid://82698494660251",
	Detail_YujiEvo_SoulBoundarySever = "rbxassetid://135595673376639",
	Detail_YujiEvo_BlackFlashSkyPillar = "rbxassetid://98053984984826",
	Detail_YujiEvo2_DomainBarrierFloor = "rbxassetid://121851484515399",
	Detail_YujiEvo2_BlitzDashLightning = "rbxassetid://114236012264781",
	Detail_YujiEvo2_EightfoldSupernova = "rbxassetid://85623996269658",
	Detail_Yuta_RikaSpectralClaws = "rbxassetid://107178844704652",
	Detail_Yuta_RingCurseFlash = "rbxassetid://138095363131336",
	Detail_Yuta_PureLoveBeamCore = "rbxassetid://84927176004667",
	Detail_YutaEvo_SwordGraveyardRing = "rbxassetid://82286111884623",
	Detail_YutaEvo_ThinIceBreakerCrack = "rbxassetid://71807742512468",
	Detail_YutaEvo_JacobsLadderPillar = "rbxassetid://96728095393865",
	Detail_Gojo_SixEyesGlint = "rbxassetid://86517974022067",
	Detail_Gojo_BlueRedGravitySwirl = "rbxassetid://91430936574628",
	Detail_Gojo_HollowPurpleConicWake = "rbxassetid://136569142091619",
	Detail_GojoEvo_SkyAscentWindColumn = "rbxassetid://137090224316921",
	Detail_GojoEvo_UnlimitedPurpleSun = "rbxassetid://88755738693106",
	Detail_GojoEvo_SkyDropImpactCrown = "rbxassetid://135466077128555",
	Detail_GojoEvo2_InfiniteInfoStreams = "rbxassetid://130413507425366",
	Detail_GojoEvo2_VoidBarrierCrack = "rbxassetid://134626434845813",
	Detail_GojoEvo2_StunLightCage = "rbxassetid://79862965762247",
	Detail_Sukuna_MalevolentShrineSilhouette = "rbxassetid://79205466867274",
	Detail_Sukuna_EnmatenSealFloor = "rbxassetid://124491117202976",
	Detail_Sukuna_InvisibleCleaveArcs = "rbxassetid://98030303813647",
	Detail_SukunaEvo_WorldSlashTear = "rbxassetid://102820097647281",
	Detail_SukunaEvo_FugaFlameBowArrow = "rbxassetid://136726357087893",
	Detail_SukunaEvo_ThermobaricRingWave = "rbxassetid://123629746848968",
	Detail_Toji_InvertedSpearBlade = "rbxassetid://120336269003107",
	Detail_Toji_ThousandMileChainWhip = "rbxassetid://120662962150475",
	Detail_Toji_CursedNullifyVacuum = "rbxassetid://128854982402085",
} :: VFXTextureMap

VFXAssets.Meshes = {
	Mesh_ShockRing = "rbxassetid://95490968546198",
	Mesh_WindCone = "rbxassetid://102508360225900",
	Mesh_SwirlSphere = "rbxassetid://96166108568479",
	Mesh_DomainSphere_Inverted = "rbxassetid://120038205929584",
	Mesh_DebrisRock = "rbxassetid://100486592029876",
	Mesh_CraterBowl = "rbxassetid://100783218624230",
	Mesh_VortexTornado = "rbxassetid://110207332318251",
	Mesh_EnergyTube = "rbxassetid://122790811077416",
	Mesh_HalfDome = "rbxassetid://121186203127096",
	Mesh_SlashCrescent = "rbxassetid://91528899905408",
	Mesh_SlashWaveWide = "rbxassetid://127366514259040",
	Mesh_RazorDisc = "rbxassetid://70817252637047",
	Mesh_CursedSpike = "rbxassetid://98435060744140",
	Mesh_SpaceTear = "rbxassetid://124814411891837",
	Mesh_GiantFist = "rbxassetid://94022096351855",
	Mesh_GiantPalm = "rbxassetid://96097505629372",
	Mesh_EnergyBlade = "rbxassetid://78964105917578",
	Mesh_DharmaWheel = "rbxassetid://137912347968782",
	Mesh_DragonHead = "rbxassetid://82430786725874",
	Mesh_EnergyWingPair = "rbxassetid://91988064497827",
	Mesh_FlameBow = "rbxassetid://130994062956015",
	Mesh_FlameArrow = "rbxassetid://72397007057246",
	Mesh_ShrineTorii = "rbxassetid://85490365136492",
	Mesh_ThunderCloud = "rbxassetid://104953188442521",
	Mesh_InvertedSpear = "rbxassetid://139824774295509",
	Mesh_StrawDoll = "rbxassetid://134412616839286",
} :: VFXMeshMap

export type MeshTemplateMeta = {
	TextureId: string?,
	Material: Enum.Material?,
	Color: Color3?,
}

VFXAssets.MeshMetadata = {
	Mesh_SwirlSphere = { TextureId = "rbxassetid://119074758113633" },
	Mesh_DomainSphere_Inverted = {
		TextureId = "rbxassetid://121594632277494",
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(255, 255, 255),
	},
	Mesh_WindCone = { TextureId = "rbxassetid://119074758113633" },
	Mesh_FlameArrow = { TextureId = "rbxassetid://71562118309758" },
	Mesh_GiantPalm = { TextureId = "rbxassetid://107255043722823" },
	Mesh_HalfDome = { TextureId = "rbxassetid://119074758113633" },
	Mesh_DragonHead = { TextureId = "rbxassetid://92443624110882" },
	Mesh_EnergyTube = { TextureId = "rbxassetid://119074758113633" },
	Mesh_ShrineTorii = { TextureId = "rbxassetid://114201400300937" },
	Mesh_EnergyBlade = { TextureId = "rbxassetid://74002095405288" },
	Mesh_DharmaWheel = { TextureId = "rbxassetid://124879208562151" },
	Mesh_GiantFist = { TextureId = "rbxassetid://117604951554436" },
	Mesh_FlameBow = { TextureId = "rbxassetid://70553533058449" },
	Mesh_VortexTornado = { TextureId = "rbxassetid://119074758113633" },
	Mesh_InvertedSpear = { TextureId = "rbxassetid://134101324343276" },
	Mesh_StrawDoll = { TextureId = "rbxassetid://124511980404157" },
} :: { [string]: MeshTemplateMeta }

local preloadList: { string } = {}
local preloadSeen: { [string]: boolean } = {}
local function addPreloadId(assetId: string?)
	if assetId and assetId ~= "" and not preloadSeen[assetId] then
		preloadSeen[assetId] = true
		table.insert(preloadList, assetId)
	end
end

for _, assetId in pairs(VFXAssets.Textures :: { [string]: string }) do
	addPreloadId(assetId)
end
for _, assetId in pairs(VFXAssets.Meshes :: { [string]: string }) do
	addPreloadId(assetId)
end
for _, meta in pairs(VFXAssets.MeshMetadata) do
	addPreloadId(meta.TextureId)
end
VFXAssets.PreloadList = preloadList

local fallbackMeshCache: { [string]: MeshPart } = {}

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
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	local vfxMeshes = if assetsFolder then assetsFolder:FindFirstChild("VFXMeshes") else nil
	if vfxMeshes then
		local tmpl = isValidMeshTemplate(vfxMeshes:FindFirstChild(meshName))
		if tmpl then
			return tmpl
		end
	end
	return fallbackMeshCache[meshName]
end

local function createMeshFromIdAsync(meshName: string): MeshPart?
	local meshId = VFXAssets.GetMeshId(meshName)
	if not meshId then
		return nil
	end
	local ok, created = pcall(function()
		local contentObj = (Content :: any).fromUri(meshId)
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

	for meshName, _ in pairs(VFXAssets.Meshes :: { [string]: string }) do
		local existing = (vfxMeshes :: Instance):FindFirstChild(meshName)
		if not isValidMeshTemplate(existing) then
			local created = createMeshFromIdAsync(meshName)
			if created then
				local raceCheck = (vfxMeshes :: Instance):FindFirstChild(meshName)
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
	local tmpl = VFXAssets.GetMeshTemplate(meshName)
	if not tmpl then
		if allowYield == true then
			tmpl = createFallbackMeshViaAsync(meshName)
		else
			task.spawn(createFallbackMeshViaAsync, meshName)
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

return VFXAssets
