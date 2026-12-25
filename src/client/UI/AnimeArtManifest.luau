--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimeArtManifest = {}

export type ArtEntry = {
	Id: string,
	FileName: string,
	SliceCenter: Rect?,
	SliceScale: number?,
	ImageRectOffset: Vector2?,
	ImageRectSize: Vector2?,
}

-- Khai bao toan bo UI Art phong cach Cel-Shading + Thick Lineart (94 asset PNG trong assets/ui_art/processed/)
-- Da nap rbxassetid:// that tu Roblox Asset Server (co the override qua ReplicatedStorage.UIArt).
AnimeArtManifest.Assets = {
	-- Nhom A: 12 HUD & Combat Icons (Full-Color Cel-Shaded)
	Store                = { Id = "rbxassetid://90082571812658",  FileName = "hud_store.png" },
	Units                = { Id = "rbxassetid://93910165813143",  FileName = "hud_units.png" },
	Index                = { Id = "rbxassetid://130315360277603", FileName = "hud_index.png" },
	Achievements         = { Id = "rbxassetid://107448111502554", FileName = "hud_achieve.png" },
	Settings             = { Id = "rbxassetid://129286919673882", FileName = "hud_settings.png" },
	Coin                 = { Id = "rbxassetid://84531242278709",  FileName = "hud_coin.png" },
	Skill                = { Id = "rbxassetid://78592180989688",  FileName = "hud_skill.png" },
	Sprint               = { Id = "rbxassetid://129638333232326", FileName = "hud_sprint.png" },
	Teleport             = { Id = "rbxassetid://79934697623960",  FileName = "hud_teleport.png" },
	AutoClick            = { Id = "rbxassetid://80118902390965",  FileName = "hud_autoclick.png" },
	Nav_Inventory        = { Id = "rbxassetid://138724459890843", FileName = "nav_inventory.png" },
	Nav_Profile          = { Id = "rbxassetid://102388124366198", FileName = "nav_profile.png" },

	-- Nhom B: 7 HUD Frames & Controls (9-Slice / 3-Slice Ready + Full-Color Cel-Shaded Icons)
	Frame_HudStoreBanner = { Id = "rbxassetid://95339386404447",  FileName = "frame_hud_store_banner.png", SliceCenter = Rect.new(140, 0, 372, 160),   SliceScale = 0.26 },
	Frame_HudSquareBtn   = { Id = "rbxassetid://127907580646468", FileName = "frame_hud_square_btn.png",   SliceCenter = Rect.new(60, 60, 196, 196),   SliceScale = 0.20 },
	Frame_CollapseBtn    = { Id = "rbxassetid://133006623767216", FileName = "frame_collapse_btn.png",     SliceCenter = Rect.new(34, 34, 94, 94),     SliceScale = 0.22 },
	Frame_CoinPill       = { Id = "rbxassetid://100333248689529", FileName = "frame_coin_pill.png",        SliceCenter = Rect.new(108, 0, 404, 128),   SliceScale = 0.30 },
	Icon_ArrowLeft       = { Id = "rbxassetid://119996797635139", FileName = "icon_arrow_left.png" },
	Icon_ArrowRight      = { Id = "rbxassetid://131381010242378", FileName = "icon_arrow_right.png" },
	Icon_SearchGlass     = { Id = "rbxassetid://87804467208631",  FileName = "icon_search_glass.png" },

	-- Nhom C: 13 Modal & UI Chrome Components (9-Slice / 3-Slice Ready)
	Chrome_ModalPanel    = { Id = "rbxassetid://96997664398552",  FileName = "chrome_modal_panel_v3.png",  SliceCenter = Rect.new(144, 144, 368, 368), SliceScale = 0.20 },
	Chrome_InnerCard     = { Id = "rbxassetid://90017499793814",  FileName = "chrome_inner_card_v3.png",   SliceCenter = Rect.new(56, 56, 200, 200),   SliceScale = 0.16 },
	Chrome_RibbonBanner  = { Id = "rbxassetid://122807837992689", FileName = "m_banner_ribbon_tint.png" },
	Chrome_RibbonEmblem  = { Id = "rbxassetid://97034973264891",  FileName = "m_banner_emblem.png" },
	Chrome_FlameClose    = { Id = "rbxassetid://128695742547730", FileName = "chrome_flame_close_v3.png" },
	Chrome_HudPattern    = { Id = "rbxassetid://73814510178920",  FileName = "chrome_hud_pattern.png" },
	Chrome_UnitPedestal  = { Id = "rbxassetid://132403895992350", FileName = "chrome_unit_pedestal.png" },
	Chrome_BtnJuicy      = { Id = "rbxassetid://120020604136785", FileName = "chrome_btn_juicy.png",       SliceCenter = Rect.new(74, 0, 438, 160),    SliceScale = 0.22 },
	Chrome_TabPill       = { Id = "rbxassetid://101209866463009", FileName = "chrome_tab_pill_v3.png",     SliceCenter = Rect.new(60, 0, 196, 80),     SliceScale = 0.36 },
	Chrome_SlotFrame     = { Id = "rbxassetid://103730756336945", FileName = "chrome_slot_frame_v3.png",   SliceCenter = Rect.new(78, 78, 178, 178),   SliceScale = 0.18 },
	Chrome_ToggleTrack   = { Id = "rbxassetid://117312448371298", FileName = "chrome_toggle_track.png",    SliceCenter = Rect.new(86, 0, 170, 128),    SliceScale = 0.23 },
	Chrome_ToggleKnob    = { Id = "rbxassetid://116298300961313", FileName = "chrome_toggle_knob.png" },
	Chrome_ProgressTrack = { Id = "rbxassetid://71057250960984",  FileName = "chrome_progress_track.png",  SliceCenter = Rect.new(46, 0, 466, 64),     SliceScale = 0.28 },
	Chrome_ProgressFill  = { Id = "rbxassetid://94923557228430",  FileName = "chrome_progress_fill.png",   SliceCenter = Rect.new(72, 0, 440, 64),     SliceScale = 0.22 },

	-- Nhom D: 7 Store Icons (Full-Color Cel-Shaded)
	Store_SquadSlots     = { Id = "rbxassetid://75833134114639",  FileName = "summon_shop_squad.png" },
	Store_RemoteSummon   = { Id = "rbxassetid://75540306519562",  FileName = "summon_shop_remote.png" },
	Store_Teleport       = { Id = "rbxassetid://79934697623960",  FileName = "hud_teleport.png" },
	Store_MineOre        = { Id = "rbxassetid://80655258781913",  FileName = "summon_gem_crystal.png" },
	Store_AutoClick      = { Id = "rbxassetid://80118902390965",  FileName = "hud_autoclick.png" },
	Store_PotentialReset = { Id = "rbxassetid://129872723519589", FileName = "store_potential_reset.png" },
	Store_RobuxIcon      = { Id = "rbxassetid://113402920148480", FileName = "summon_robux_badge.png" },

	-- Nhom E: 9 Inspector, Equipment & Stat Icons (Full-Color Cel-Shaded)
	Equip_Weapon         = { Id = "rbxassetid://70489532395956",  FileName = "equip_wep_t1_iron_blade.png" },
	Equip_Armor          = { Id = "rbxassetid://115558148744640", FileName = "equip_armor.png" },
	Equip_Boots          = { Id = "rbxassetid://104574554717219", FileName = "equip_boots.png" },
	Equip_Necklace       = { Id = "rbxassetid://82159963457837",  FileName = "equip_neck_t1_copper_charm.png" },
	Stat_HP              = { Id = "rbxassetid://133900195192444", FileName = "stat_hp.png" },
	Stat_DMG             = { Id = "rbxassetid://105275812444229", FileName = "stat_dmg.png" },
	Stat_SPD             = { Id = "rbxassetid://113187963424565", FileName = "stat_spd.png" },
	Icon_LockClosed      = { Id = "rbxassetid://96982207642112",  FileName = "icon_lock_closed.png" },
	Icon_IndexLocked     = { Id = "rbxassetid://114281050220302", FileName = "icon_index_locked.png" },

	-- Nhom F: 5 Achievement Icons (Full-Color Cel-Shaded)
	Achieve_Online       = { Id = "rbxassetid://97102461380667",  FileName = "achieve_online.png" },
	Achieve_Kills        = { Id = "rbxassetid://125288562185461", FileName = "achieve_kills.png" },
	Achieve_Trial        = { Id = "rbxassetid://133834816330501", FileName = "achieve_trial.png" },
	Achieve_Eggs         = { Id = "rbxassetid://123905535813518", FileName = "achieve_eggs.png" },
	Achieve_Raids        = { Id = "rbxassetid://126790932671792", FileName = "achieve_raids.png" },

	Inventory_Galaxy     = { Id = "rbxassetid://85684244821034", FileName = "inventory_galaxy.png" },

	-- Nhom G: 13 Summon Modal Backgrounds, Tab Art & Full-Color Icons
	Summon_BgGlobal      = { Id = "rbxassetid://102319348963567", FileName = "summon_bg_global.png" },
	Summon_BgSelection   = { Id = "rbxassetid://122678983312158", FileName = "summon_bg_selection.png" },
	Summon_TabGlobal     = { Id = "rbxassetid://81050080612396",  FileName = "summon_tab_global.png" },
	Summon_TabSelection  = { Id = "rbxassetid://124971545921062", FileName = "summon_tab_selection.png" },
	Summon_GemCrystal    = { Id = "rbxassetid://80655258781913",  FileName = "summon_gem_crystal.png" },
	Summon_RadialGlow    = { Id = "rbxassetid://128172340111730", FileName = "summon_radial_glow.png" },
	Summon_ShopPack      = { Id = "rbxassetid://72016665516441",  FileName = "summon_shop_pack.png" },
	Summon_ShopLuck      = { Id = "rbxassetid://132921784706155", FileName = "summon_shop_luck.png" },
	Summon_ShopServer    = { Id = "rbxassetid://108911275059800", FileName = "summon_shop_server.png" },
	Summon_ShopMythic    = { Id = "rbxassetid://106833608886527", FileName = "summon_shop_mythic.png" },
	Summon_ShopRemote    = { Id = "rbxassetid://75540306519562",  FileName = "summon_shop_remote.png" },
	Summon_ShopSquad     = { Id = "rbxassetid://75833134114639",  FileName = "summon_shop_squad.png" },
	Summon_RobuxBadge    = { Id = "rbxassetid://113402920148480", FileName = "summon_robux_badge.png" },

	-- Nhom H: 6 Full-Color Equipment Gear Icons (Tier 1..3 Weapon & Necklace)
	Equip_Wep_T1_IronBlade       = { Id = "rbxassetid://70489532395956",  FileName = "equip_wep_t1_iron_blade.png" },
	Equip_Neck_T1_CopperCharm    = { Id = "rbxassetid://82159963457837",  FileName = "equip_neck_t1_copper_charm.png" },
	Equip_Wep_T2_MythrilCleaver  = { Id = "rbxassetid://92808827680780",  FileName = "equip_wep_t2_mythril_cleaver.png" },
	Equip_Neck_T2_MythrilPendant = { Id = "rbxassetid://92366206106076",  FileName = "equip_neck_t2_mythril_pendant.png" },
	Equip_Wep_T3_CelestialEdge   = { Id = "rbxassetid://103246921208252", FileName = "equip_wep_t3_celestial_edge.png" },
	Equip_Neck_T3_VoidHeart      = { Id = "rbxassetid://94838575635474",  FileName = "equip_neck_t3_void_heart.png" },

	-- Nhom I: 18 Full-Color Commander Profile RPG Icons
	Profile_CombatPower        = { Id = "rbxassetid://114843439057788", FileName = "profile_combat_power.png" },
	Profile_SquadDmg           = { Id = "rbxassetid://86700336728932",  FileName = "profile_squad_dmg.png" },
	Profile_SquadHp            = { Id = "rbxassetid://116211709363801", FileName = "profile_squad_hp.png" },
	Profile_AvgSpd             = { Id = "rbxassetid://123200886317382", FileName = "profile_avg_spd.png" },
	Profile_BestFloor          = { Id = "rbxassetid://112276375656166", FileName = "profile_best_floor.png" },
	Profile_Playtime           = { Id = "rbxassetid://133046226839797", FileName = "profile_playtime.png" },
	Profile_UnitBag            = { Id = "rbxassetid://115311114055777", FileName = "profile_unit_bag.png" },
	Profile_GearBag            = { Id = "rbxassetid://91285644819951",  FileName = "profile_gear_bag.png" },
	Profile_TowerCoin          = { Id = "rbxassetid://92695030764820",  FileName = "profile_tower_coin.png" },
	Profile_MonstersKilled     = { Id = "rbxassetid://125416651619920", FileName = "profile_monsters_killed.png" },
	Profile_BossesDefeated     = { Id = "rbxassetid://87524169130723",  FileName = "profile_bosses_defeated.png" },
	Profile_TotalSummons       = { Id = "rbxassetid://123143827031327", FileName = "profile_total_summons.png" },
	Profile_Index              = { Id = "rbxassetid://123344226386758", FileName = "profile_index.png" },
	Profile_GlobalDmg          = { Id = "rbxassetid://137143449738926", FileName = "profile_global_dmg.png" },
	Profile_LuckBonus          = { Id = "rbxassetid://85747015939517",  FileName = "profile_luck_bonus.png" },
	Profile_Checkpoint         = { Id = "rbxassetid://114105751343315", FileName = "profile_checkpoint.png" },
	Profile_Lock               = { Id = "rbxassetid://101070652300297", FileName = "profile_lock.png" },
	Profile_Passes             = { Id = "rbxassetid://125917214101450", FileName = "profile_passes.png" },

	-- Nhom J: 12 Dedicated Inventory Item & Material Icons (Full-Color Cel-Shaded)
	Item_CopperOre             = { Id = "rbxassetid://83033975656521",  FileName = "item_copper_ore.png" },
	Item_IronOre               = { Id = "rbxassetid://121676901656960", FileName = "item_iron_ore.png" },
	Item_MythrilOre            = { Id = "rbxassetid://77919842733926",  FileName = "item_mythril_ore.png" },
	Item_CobaltOre             = { Id = "rbxassetid://83570647988274",  FileName = "item_cobalt_ore.png" },
	Item_CelestialOre          = { Id = "rbxassetid://109602753747439", FileName = "item_celestial_ore.png" },
	Item_VoidCrystal           = { Id = "rbxassetid://128254214905207", FileName = "item_void_crystal.png" },
	Item_SaiyanCore            = { Id = "rbxassetid://86864362840807",  FileName = "item_saiyan_core.png" },
	Item_HakiCrystal           = { Id = "rbxassetid://102308647658002", FileName = "item_haki_crystal.png" },
	Item_CursedFinger          = { Id = "rbxassetid://127337364165304", FileName = "item_cursed_finger.png" },
	Item_IronHammer            = { Id = "rbxassetid://135830415405901", FileName = "item_iron_hammer.png" },
	Item_MasterHammer          = { Id = "rbxassetid://121630451141199", FileName = "item_master_hammer.png" },
	Item_BPlusVoucher          = { Id = "rbxassetid://136291711386952", FileName = "item_bplus_voucher.png" },

	-- Nhom K: 14 Wide Banner Backgrounds (1024x384 Cel-Shaded Anime Scenery)
	Banner_CopperFoundry       = { Id = "rbxassetid://130583628699480", FileName = "banner_copper_foundry.png" },
	Banner_GoldenVault         = { Id = "rbxassetid://133187353995241", FileName = "banner_golden_vault.png" },
	Banner_SaiyanCrater        = { Id = "rbxassetid://97523554837199",  FileName = "banner_saiyan_crater.png" },
	Banner_MythrilStorm        = { Id = "rbxassetid://127346325404923", FileName = "banner_mythril_storm.png" },
	Banner_ShibuyaShrine       = { Id = "rbxassetid://108693529393508", FileName = "banner_shibuya_shrine.png" },
	Banner_VoidAbyss           = { Id = "rbxassetid://82182528076100",  FileName = "banner_void_abyss.png" },
	Banner_AstralCitadel       = { Id = "rbxassetid://130007761739943", FileName = "banner_astral_citadel.png" },
	Banner_EclipseNexus        = { Id = "rbxassetid://104163210166725", FileName = "banner_eclipse_nexus.png" },
	Banner_TowerWastes         = { Id = "rbxassetid://125094319737705", FileName = "banner_tower_wastes.png" },
	Banner_TowerHarbor         = { Id = "rbxassetid://105335796103135", FileName = "banner_tower_harbor.png" },
	Banner_MineIronDepths      = { Id = "rbxassetid://103014922583414", FileName = "banner_mine_iron_depths.png" },
	Banner_MineMythrilGorge    = { Id = "rbxassetid://128836215091767", FileName = "banner_mine_mythril_gorge.png" },
	Banner_SkyPlaza            = { Id = "rbxassetid://131447592950582", FileName = "banner_sky_plaza.png" },
	Banner_CrimsonArena        = { Id = "rbxassetid://110086405120314", FileName = "banner_crimson_arena.png" },

	-- Nhom L: 15 Season 1 Tower Arena Cyber-Tactical HUD & Tarot Buff 2D Art Keys
	-- Mac dinh dung art 2D cel-shaded da upload san (CodexIconsAtlas / WindroseIcons / Banners)
	-- va tu dong uu tien override PNG rieng trong ReplicatedStorage.UIArt (assets/ui_art/proto_2d/).
	Proto_Buff_WarlordFury     = { Id = "rbxassetid://97257776647328", FileName = "buff_warlord_fury.png",     ImageRectOffset = Vector2.new(0, 288),   ImageRectSize = Vector2.new(144, 144) },
	Proto_Buff_AegisBlessing   = { Id = "rbxassetid://97257776647328", FileName = "buff_aegis_blessing.png",   ImageRectOffset = Vector2.new(576, 144), ImageRectSize = Vector2.new(144, 144) },
	Proto_Buff_ThunderTempo    = { Id = "rbxassetid://97257776647328", FileName = "buff_thunder_tempo.png",    ImageRectOffset = Vector2.new(144, 144), ImageRectSize = Vector2.new(144, 144) },
	Proto_Buff_BloodSiphon     = { Id = "rbxassetid://97257776647328", FileName = "buff_blood_siphon.png",     ImageRectOffset = Vector2.new(0, 432),   ImageRectSize = Vector2.new(144, 144) },
	Proto_Buff_ExecutionerEdge = { Id = "rbxassetid://97257776647328", FileName = "buff_executioner_edge.png", ImageRectOffset = Vector2.new(864, 144), ImageRectSize = Vector2.new(144, 144) },
	Proto_Buff_StormSeal       = { Id = "rbxassetid://97257776647328", FileName = "buff_storm_seal.png",       ImageRectOffset = Vector2.new(720, 288), ImageRectSize = Vector2.new(144, 144) },
	Proto_Drop_FireBomb        = { Id = "rbxassetid://97257776647328", FileName = "drop_fire_bomb.png",        ImageRectOffset = Vector2.new(864, 0),   ImageRectSize = Vector2.new(144, 144) },
	Proto_Drop_FrostBomb       = { Id = "rbxassetid://97257776647328", FileName = "drop_frost_bomb.png",       ImageRectOffset = Vector2.new(0, 144),   ImageRectSize = Vector2.new(144, 144) },
	Proto_Drop_EnergyOrb       = { Id = "rbxassetid://97257776647328", FileName = "drop_energy_orb.png",       ImageRectOffset = Vector2.new(864, 720), ImageRectSize = Vector2.new(144, 144) },
	Proto_Drop_ThunderScroll   = { Id = "rbxassetid://97257776647328", FileName = "drop_thunder_scroll.png",   ImageRectOffset = Vector2.new(432, 864), ImageRectSize = Vector2.new(144, 144) },
	Proto_Drop_VortexOrb       = { Id = "rbxassetid://97257776647328", FileName = "drop_vortex_orb.png",       ImageRectOffset = Vector2.new(288, 432), ImageRectSize = Vector2.new(144, 144) },
	Proto_Hud_Bag              = { Id = "rbxassetid://108829549285733", FileName = "hud_proto_bag.png",        ImageRectOffset = Vector2.new(0, 100),   ImageRectSize = Vector2.new(100, 100) },
	Proto_Hud_Buff             = { Id = "rbxassetid://97257776647328",  FileName = "hud_proto_buff.png",       ImageRectOffset = Vector2.new(432, 576), ImageRectSize = Vector2.new(144, 144) },
	Proto_Hud_Auto             = { Id = "rbxassetid://108829549285733", FileName = "hud_proto_auto.png",       ImageRectOffset = Vector2.new(300, 200), ImageRectSize = Vector2.new(100, 100) },
	Proto_Hud_Flag             = { Id = "rbxassetid://97257776647328",  FileName = "hud_proto_flag.png",       ImageRectOffset = Vector2.new(144, 288), ImageRectSize = Vector2.new(144, 144) },

	-- Nhom E: 5 khung 9-Slice & Overlay Manga Hard Contrast (Dot 3) - cho Inventory Hub.
	-- Id = "" = chua upload: GlassPrimitives tu dung fallback hinh hoc (goc Sharp, vien 2px,
	-- bong cung lech goc) va tu chuyen sang 9-Slice + Halftone khi dien ID that vao day.
	-- TODO_ICON: FrameChamferPanel
	FrameChamferPanel    = { Id = "", FileName = "frame_chamfer_panel.png", SliceCenter = Rect.new(96, 96, 160, 160), SliceScale = 0.25 },
	-- TODO_ICON: BtnAngledPlate
	BtnAngledPlate       = { Id = "", FileName = "btn_angled_plate.png",    SliceCenter = Rect.new(72, 28, 184, 68),  SliceScale = 0.28 },
	-- TODO_ICON: TabAngledPlate
	TabAngledPlate       = { Id = "", FileName = "tab_angled_plate.png",    SliceCenter = Rect.new(60, 24, 196, 56),  SliceScale = 0.30 },
	-- TODO_ICON: StatPlateCut
	StatPlateCut         = { Id = "", FileName = "stat_plate_cut.png",      SliceCenter = Rect.new(48, 24, 144, 72),  SliceScale = 0.26 },
	-- TODO_ICON: HalftoneDotsPattern
	HalftoneDotsPattern  = { Id = "", FileName = "halftone_dots_pattern.png" },
} :: { [string]: ArtEntry }

function AnimeArtManifest.GetEquipArtKey(equipId: string?, slot: string?, tier: number?): string
	if equipId and equipId ~= "" then
		local directKey = "Equip_" .. equipId
		if AnimeArtManifest.Assets[directKey] then
			return directKey
		end
	end
	local t = math.clamp(math.floor(tier or 1), 1, 3)
	if slot == "Relic" then
		-- TODO_ICON: Equip_Relic
		if t == 3 then
			return "Item_VoidCrystal"
		elseif t == 2 then
			return "Item_MythrilOre"
		else
			return "Item_HakiCrystal"
		end
	elseif slot == "Necklace" then
		if t == 3 then
			return "Equip_Neck_T3_VoidHeart"
		elseif t == 2 then
			return "Equip_Neck_T2_MythrilPendant"
		else
			return "Equip_Neck_T1_CopperCharm"
		end
	elseif slot == "Weapon" then
		if t == 3 then
			return "Equip_Wep_T3_CelestialEdge"
		elseif t == 2 then
			return "Equip_Wep_T2_MythrilCleaver"
		else
			return "Equip_Wep_T1_IronBlade"
		end
	end
	return "Equip_Weapon"
end

-- WindroseIcons.png, 10 columns, 100px cells. Keep standalone UIArt overrides uncropped.
local atlasId = "rbxassetid://108829549285733"
local atlas: { [string]: ArtEntry } = {}
for row, names in {
	"Store Units Index Achievements Settings Coin Skill Sprint Teleport AutoClick",
	"Nav_Inventory Nav_Profile Icon_ArrowLeft Icon_ArrowRight Icon_SearchGlass Chrome_FlameClose Store_SquadSlots Store_RemoteSummon Store_Teleport Store_MineOre",
	"Store_AutoClick Store_PotentialReset Store_RobuxIcon Equip_Weapon Equip_Armor Equip_Boots Equip_Necklace Stat_HP Stat_DMG Stat_SPD",
	"Icon_LockClosed Icon_IndexLocked Achieve_Online Achieve_Kills Achieve_Trial Achieve_Eggs Achieve_Raids Summon_TabGlobal Summon_TabSelection Summon_GemCrystal",
	"Summon_ShopPack Summon_ShopLuck Summon_ShopServer Summon_ShopMythic Summon_ShopRemote Summon_ShopSquad Summon_RobuxBadge Equip_Wep_T1_IronBlade Equip_Neck_T1_CopperCharm Equip_Wep_T2_MythrilCleaver",
	"Equip_Neck_T2_MythrilPendant Equip_Wep_T3_CelestialEdge Equip_Neck_T3_VoidHeart Profile_CombatPower Profile_SquadDmg Profile_SquadHp Profile_AvgSpd Profile_BestFloor Profile_Playtime Profile_UnitBag",
	"Profile_GearBag Profile_TowerCoin Profile_MonstersKilled Profile_BossesDefeated Profile_TotalSummons Profile_Index Profile_GlobalDmg Profile_LuckBonus Profile_Checkpoint Profile_Lock",
	"Profile_Passes Item_CopperOre Item_IronOre Item_MythrilOre Item_CobaltOre Item_CelestialOre Item_VoidCrystal Item_SaiyanCore Item_HakiCrystal Item_CursedFinger",
	"Item_IronHammer Item_MasterHammer Item_BPlusVoucher",
} do
	for col, key in string.split(names, " ") do
		atlas[key] = { Id = atlasId, FileName = "WindroseIcons.png", ImageRectOffset = Vector2.new((col-1)*100, (row-1)*100), ImageRectSize = Vector2.new(100, 100) }
	end
end

-- CodexIconsAtlas.png: 7 columns x 7 rows, 144px cells (25 Trait icons + 24 new Item icons).
local codexAtlasId = "rbxassetid://97257776647328"
local codexRows = {
	"Trait_Ironclad Trait_Quickdraw Trait_VanguardGrit Trait_Sharpshooter Trait_Swiftfoot Trait_Leechfang Trait_Pyromancer",
	"Trait_Frostbite Trait_Voltstep Trait_Venomblade Trait_Sunderer Trait_AegisWeaver Trait_GlassCannon Trait_Executioner",
	"Trait_Berserker Trait_Tactician Trait_Opportunist Trait_ChronoEcho Trait_SoulHarvester Trait_Thunderlord Trait_GlacierFortress",
	"Trait_BloodMonarch Trait_AstralSovereign Trait_DomainBreaker Trait_ImmortalPhoenix Item_SteelIngot Item_MythrilAlloy Item_VoidCoreIngot",
	"Item_AstralHammer Item_AstralFragment Item_SoulEssence Item_GrandSoulCrystal Item_AwakenedCore Item_MultiverseCatalyst Item_BlazeHerb",
	"Item_FrostCrystal Item_AetherDust Item_LuckyClover Item_BossEssence Item_TraitDust Item_TraitShard Item_SwiftnessElixir_30m",
	"Item_BossSlayerTonic_30m Item_BattleDropPack_Fire Item_BattleDropPack_Frost Item_BattleDropPack_Storm Item_RelicBlueprint Item_ChapterSupplyCrate Item_BossRelicCrate",
}
for row, names in codexRows do
	for col, key in string.split(names, " ") do
		local entry: ArtEntry = {
			Id = codexAtlasId,
			FileName = "CodexIconsAtlas.png",
			ImageRectOffset = Vector2.new((col - 1) * 144, (row - 1) * 144),
			ImageRectSize = Vector2.new(144, 144),
		}
		atlas[key] = entry
		AnimeArtManifest.Assets[key] = entry
	end
end

-- Aliases for pre-existing consumables referenced by ItemCatalog IconKeys
-- TODO_ICON: Item_LuckPotion_30m
-- TODO_ICON: Item_DamagePotion_30m
-- TODO_ICON: Item_ForgeProtectionScroll
-- TODO_ICON: Item_PotentialScroll
for aliasKey, targetKey in pairs({
	Item_LuckPotion_30m = "Item_SwiftnessElixir_30m",
	Item_DamagePotion_30m = "Item_BossSlayerTonic_30m",
	Item_CoinPotion_30m = "Coin",
	Item_ForgeProtectionScroll = "Item_RelicBlueprint",
	Item_StatRerollCrystal = "Item_TraitShard",
	Item_PotentialScroll = "Item_RelicBlueprint",
} :: { [string]: string }) do
	local src = atlas[targetKey] or AnimeArtManifest.Assets[targetKey]
	if src then
		atlas[aliasKey] = src
		AnimeArtManifest.Assets[aliasKey] = src
	end
end

function AnimeArtManifest.GetEntry(key: string): ArtEntry?
	local atlasEntry = atlas[key]
	if atlasEntry and AnimeArtManifest.GetImageId(key) == atlasEntry.Id then
		return atlasEntry
	end
	return AnimeArtManifest.Assets[key]
end

local function extractOverrideAssetId(item: Instance?): string?
	if not item then
		return nil
	end
	if item:IsA("Decal") or item:IsA("Texture") then
		return if item.Texture ~= "" then item.Texture else nil
	elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
		return if item.Image ~= "" then item.Image else nil
	elseif item:IsA("StringValue") then
		return if item.Value ~= "" then item.Value else nil
	end
	return nil
end

function AnimeArtManifest.GetImageId(key: string): string?
	local entry = AnimeArtManifest.Assets[key]

	-- Uu tien override tu ReplicatedStorage.UIArt truoc (khop theo Key hoac ten file khong duoi .png).
	-- Cho phep nguoi clone tu GitHub tu import anh PNG trong assets/ui_art/processed/ de tranh loi Roblox Private Asset Permission.
	local folder = ReplicatedStorage:FindFirstChild("UIArt")
	if folder then
		local baseName = if entry then string.gsub(entry.FileName, "%.png$", "") else key
		local item = folder:FindFirstChild(key)
			or folder:FindFirstChild(baseName)
			or folder:FindFirstChild(key, true)
			or folder:FindFirstChild(baseName, true)
		local overrideId = extractOverrideAssetId(item)
		if overrideId then
			return overrideId
		end
	end

	if atlas[key] then return atlas[key].Id end
	if entry and entry.Id ~= "" then
		return entry.Id
	end

	return nil
end

function AnimeArtManifest.CountTotalAndMissing(): (number, number)
	local total = 0
	local missing = 0
	for key in pairs(AnimeArtManifest.Assets) do
		total += 1
		if not AnimeArtManifest.GetImageId(key) then
			missing += 1
		end
	end
	return total, missing
end

return AnimeArtManifest
