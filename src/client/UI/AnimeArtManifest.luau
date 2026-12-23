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

-- Khai bao du 48 key tuong ung 48 file trong assets/ui_art/processed/
-- Da nap 48 rbxassetid:// that tu Roblox Asset Server (co the override qua ReplicatedStorage.UIArt).
AnimeArtManifest.Assets = {
	-- Nhom A: 12 HUD & Combat Icons (White Vector Icons)
	Store                = { Id = "rbxassetid://108150169541695", FileName = "hud_store.png" },
	Units                = { Id = "rbxassetid://115696691818188", FileName = "hud_units.png" },
	Index                = { Id = "rbxassetid://99387451066590",  FileName = "hud_index.png" },
	Achievements         = { Id = "rbxassetid://117057413784723", FileName = "hud_achieve.png" },
	Settings             = { Id = "rbxassetid://107186887933757", FileName = "hud_settings.png" },
	Coin                 = { Id = "rbxassetid://139129013404854", FileName = "hud_coin.png" },
	Skill                = { Id = "rbxassetid://93464294749750",  FileName = "hud_skill.png" },
	Sprint               = { Id = "rbxassetid://137595887370641", FileName = "hud_sprint.png" },
	Teleport             = { Id = "rbxassetid://111369880036855", FileName = "hud_teleport.png" },
	AutoClick            = { Id = "rbxassetid://82042731918638",  FileName = "hud_autoclick.png" },
	Nav_Inventory        = { Id = "rbxassetid://86996347720427",  FileName = "nav_inventory.png" },
	Nav_Profile          = { Id = "rbxassetid://78912294022094",  FileName = "nav_profile.png" },

	-- Nhom B: 7 HUD Frames & Controls (9-Slice Ready + White Vector Icons)
	Frame_HudStoreBanner = { Id = "rbxassetid://98740572739242",  FileName = "frame_hud_store_banner.png", SliceCenter = Rect.new(48, 36, 464, 124), SliceScale = 0.5 },
	Frame_HudSquareBtn   = { Id = "rbxassetid://124385537476125", FileName = "frame_hud_square_btn.png",   SliceCenter = Rect.new(42, 42, 204, 204), SliceScale = 0.22, ImageRectOffset = Vector2.new(5, 5), ImageRectSize = Vector2.new(246, 246) },
	Frame_CollapseBtn    = { Id = "rbxassetid://81262767690871",  FileName = "frame_collapse_btn.png",     SliceCenter = Rect.new(28, 28, 100, 100), SliceScale = 0.5 },
	Frame_CoinPill       = { Id = "rbxassetid://80168941633454",  FileName = "frame_coin_pill.png",        SliceCenter = Rect.new(64, 32, 448, 96),  SliceScale = 0.45 },
	Icon_ArrowLeft       = { Id = "rbxassetid://108027960395157", FileName = "icon_arrow_left.png" },
	Icon_ArrowRight      = { Id = "rbxassetid://140372090974004", FileName = "icon_arrow_right.png" },
	Icon_SearchGlass     = { Id = "rbxassetid://82117338984858",  FileName = "icon_search_glass.png" },

	-- Nhom C: 13 Modal & UI Chrome Components (9-Slice Ready)
	Chrome_ModalPanel    = { Id = "rbxassetid://104774593211846", FileName = "chrome_modal_panel_v3.png",  SliceCenter = Rect.new(56, 56, 456, 456), SliceScale = 0.28 },
	Chrome_InnerCard     = { Id = "rbxassetid://115228570618240", FileName = "chrome_inner_card_v3.png",   SliceCenter = Rect.new(44, 44, 212, 212), SliceScale = 0.24 },
	Chrome_RibbonBanner  = { Id = "rbxassetid://112270349547191", FileName = "chrome_ribbon_banner_v3.png" },
	Chrome_FlameClose    = { Id = "rbxassetid://77507690735714",  FileName = "chrome_flame_close_v3.png" },
	Chrome_HudPattern    = { Id = "rbxassetid://92541444096846",  FileName = "chrome_hud_pattern.png" },
	Chrome_UnitPedestal  = { Id = "rbxassetid://122198997089699", FileName = "chrome_unit_pedestal.png" },
	Chrome_BtnJuicy      = { Id = "rbxassetid://124717810559262", FileName = "chrome_btn_juicy.png",       SliceCenter = Rect.new(48, 32, 464, 106), SliceScale = 0.36, ImageRectOffset = Vector2.new(0, 0), ImageRectSize = Vector2.new(512, 138) },
	Chrome_TabPill       = { Id = "rbxassetid://122747666034154", FileName = "chrome_tab_pill_v3.png",     SliceCenter = Rect.new(18, 12, 168, 41),  SliceScale = 0.45 },
	Chrome_SlotFrame     = { Id = "rbxassetid://115228570618240", FileName = "chrome_slot_frame_v3.png",   SliceCenter = Rect.new(44, 44, 212, 212), SliceScale = 0.24 },
	Chrome_ToggleTrack   = { Id = "rbxassetid://134668114574719", FileName = "chrome_toggle_track.png",    SliceCenter = Rect.new(48, 28, 208, 100), SliceScale = 0.45 },
	Chrome_ToggleKnob    = { Id = "rbxassetid://134479456858219", FileName = "chrome_toggle_knob.png" },
	Chrome_ProgressTrack = { Id = "rbxassetid://100130826981915", FileName = "chrome_progress_track.png",  SliceCenter = Rect.new(32, 16, 480, 48),  SliceScale = 0.45 },
	Chrome_ProgressFill  = { Id = "rbxassetid://114882032736395", FileName = "chrome_progress_fill.png",   SliceCenter = Rect.new(28, 14, 484, 50),  SliceScale = 0.45 },

	-- Nhom D: 7 Store Icons (upgraded to full-color painted RPG art where available)
	Store_SquadSlots     = { Id = "rbxassetid://98019280633770", FileName = "summon_shop_squad.png" },
	Store_RemoteSummon   = { Id = "rbxassetid://81344351336712", FileName = "summon_shop_remote.png" },
	Store_Teleport       = { Id = "rbxassetid://111369880036855", FileName = "hud_teleport.png" },
	Store_MineOre        = { Id = "rbxassetid://114866917586192", FileName = "summon_gem_crystal.png" },
	Store_AutoClick      = { Id = "rbxassetid://82042731918638",  FileName = "hud_autoclick.png" },
	Store_PotentialReset = { Id = "rbxassetid://127012379578712", FileName = "store_potential_reset.png" },
	Store_RobuxIcon      = { Id = "rbxassetid://136937515993736", FileName = "summon_robux_badge.png" },

	-- Nhom E: 9 Inspector, Equipment & Stat Icons (Weapons/Necklaces upgraded to full-color painted gear)
	Equip_Weapon         = { Id = "rbxassetid://94256646150217",  FileName = "equip_wep_t1_iron_blade.png" },
	Equip_Armor          = { Id = "rbxassetid://124238276697036", FileName = "equip_armor.png" },
	Equip_Boots          = { Id = "rbxassetid://134203071957086", FileName = "equip_boots.png" },
	Equip_Necklace       = { Id = "rbxassetid://75906190082749",  FileName = "equip_neck_t1_copper_charm.png" },
	Stat_HP              = { Id = "rbxassetid://98984702817682",  FileName = "stat_hp.png" },
	Stat_DMG             = { Id = "rbxassetid://134530594961501", FileName = "stat_dmg.png" },
	Stat_SPD             = { Id = "rbxassetid://121922797366482", FileName = "stat_spd.png" },
	Icon_LockClosed      = { Id = "rbxassetid://85392502063015",  FileName = "icon_lock_closed.png" },
	Icon_IndexLocked     = { Id = "rbxassetid://113041970134419", FileName = "icon_index_locked.png" },

	-- Nhom F: 5 Achievement Icons (White Vector Icons)
	Achieve_Online       = { Id = "rbxassetid://104390012508111", FileName = "achieve_online.png" },
	Achieve_Kills        = { Id = "rbxassetid://139069749854106", FileName = "achieve_kills.png" },
	Achieve_Trial        = { Id = "rbxassetid://137351454284407", FileName = "achieve_trial.png" },
	Achieve_Eggs         = { Id = "rbxassetid://95169828371700",  FileName = "achieve_eggs.png" },
	Achieve_Raids        = { Id = "rbxassetid://106570892394421", FileName = "achieve_raids.png" },

	-- Nhom G: 13 Summon Modal Backgrounds, Tab Art & Full-Color Icons (auto-override via ReplicatedStorage.UIArt)
	Summon_BgGlobal      = { Id = "rbxassetid://119335260066603", FileName = "summon_bg_global.png" },
	Summon_BgSelection   = { Id = "rbxassetid://130114997989581", FileName = "summon_bg_selection.png" },
	Summon_TabGlobal     = { Id = "rbxassetid://116776577970807", FileName = "summon_tab_global.png" },
	Summon_TabSelection  = { Id = "rbxassetid://86275256834026",  FileName = "summon_tab_selection.png" },
	Summon_GemCrystal    = { Id = "rbxassetid://114866917586192", FileName = "summon_gem_crystal.png" },
	Summon_RadialGlow    = { Id = "rbxassetid://87206794251006",  FileName = "summon_radial_glow.png" },
	Summon_ShopPack      = { Id = "rbxassetid://121635745696316", FileName = "summon_shop_pack.png" },
	Summon_ShopLuck      = { Id = "rbxassetid://90799704220325",  FileName = "summon_shop_luck.png" },
	Summon_ShopServer    = { Id = "rbxassetid://114564478256946", FileName = "summon_shop_server.png" },
	Summon_ShopMythic    = { Id = "rbxassetid://89812827152832",  FileName = "summon_shop_mythic.png" },
	Summon_ShopRemote    = { Id = "rbxassetid://81344351336712",  FileName = "summon_shop_remote.png" },
	Summon_ShopSquad     = { Id = "rbxassetid://98019280633770",  FileName = "summon_shop_squad.png" },
	Summon_RobuxBadge    = { Id = "rbxassetid://136937515993736", FileName = "summon_robux_badge.png" },

	-- Nhom H: 6 Full-Color Equipment Gear Icons (Tier 1..3 Weapon & Necklace)
	Equip_Wep_T1_IronBlade     = { Id = "rbxassetid://94256646150217",  FileName = "equip_wep_t1_iron_blade.png" },
	Equip_Neck_T1_CopperCharm  = { Id = "rbxassetid://75906190082749",  FileName = "equip_neck_t1_copper_charm.png" },
	Equip_Wep_T2_MythrilCleaver = { Id = "rbxassetid://106926027495126", FileName = "equip_wep_t2_mythril_cleaver.png" },
	Equip_Neck_T2_MythrilPendant = { Id = "rbxassetid://84456817893128",  FileName = "equip_neck_t2_mythril_pendant.png" },
	Equip_Wep_T3_CelestialEdge = { Id = "rbxassetid://130758993194659", FileName = "equip_wep_t3_celestial_edge.png" },
	Equip_Neck_T3_VoidHeart    = { Id = "rbxassetid://127057091727448", FileName = "equip_neck_t3_void_heart.png" },
} :: { [string]: ArtEntry }

function AnimeArtManifest.GetEquipArtKey(equipId: string?, slot: string?, tier: number?): string
	if equipId and equipId ~= "" then
		local directKey = "Equip_" .. equipId
		if AnimeArtManifest.Assets[directKey] then
			return directKey
		end
	end
	local t = math.clamp(math.floor(tier or 1), 1, 3)
	if slot == "Necklace" then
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

function AnimeArtManifest.GetEntry(key: string): ArtEntry?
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

