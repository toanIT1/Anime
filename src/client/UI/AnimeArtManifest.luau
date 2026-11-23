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
	-- Nhom A: 8 HUD & Combat Icons
	Store                = { Id = "rbxassetid://129562156260489", FileName = "hud_store.png" },
	Units                = { Id = "rbxassetid://136650632426094", FileName = "hud_units.png" },
	Index                = { Id = "rbxassetid://97487042164455",  FileName = "hud_index.png" },
	Achievements         = { Id = "rbxassetid://108878495574636", FileName = "hud_achieve.png" },
	Settings             = { Id = "rbxassetid://129870540607838", FileName = "hud_settings.png" },
	Coin                 = { Id = "rbxassetid://84700202310106",  FileName = "hud_coin.png" },
	Skill                = { Id = "rbxassetid://124957823477499", FileName = "hud_skill.png" },
	Sprint               = { Id = "rbxassetid://127736263346650", FileName = "hud_sprint.png" },
	Teleport             = { Id = "rbxassetid://115230452736036", FileName = "hud_teleport.png" },
	AutoClick            = { Id = "rbxassetid://84139006062640",  FileName = "hud_autoclick.png" },
	Nav_Inventory        = { Id = "rbxassetid://94864459149497",  FileName = "nav_inventory.png" },
	Nav_Profile          = { Id = "rbxassetid://112041351136205", FileName = "nav_profile.png" },

	-- Nhom B: 7 HUD Frames & Controls (9-Slice Ready)
	Frame_HudStoreBanner = { Id = "rbxassetid://138915852407206", FileName = "frame_hud_store_banner.png", SliceCenter = Rect.new(48, 36, 464, 124), SliceScale = 0.5 },
	Frame_HudSquareBtn   = { Id = "rbxassetid://103989327571558", FileName = "frame_hud_square_btn.png",   SliceCenter = Rect.new(42, 42, 204, 204), SliceScale = 0.22, ImageRectOffset = Vector2.new(5, 5), ImageRectSize = Vector2.new(246, 246) },
	Frame_CollapseBtn    = { Id = "rbxassetid://136684844760281", FileName = "frame_collapse_btn.png",     SliceCenter = Rect.new(28, 28, 100, 100), SliceScale = 0.5 },
	Frame_CoinPill       = { Id = "rbxassetid://107509279231419", FileName = "frame_coin_pill.png",        SliceCenter = Rect.new(64, 32, 448, 96),  SliceScale = 0.45 },
	Icon_ArrowLeft       = { Id = "rbxassetid://108680380255494", FileName = "icon_arrow_left.png" },
	Icon_ArrowRight      = { Id = "rbxassetid://139953262471295", FileName = "icon_arrow_right.png" },
	Icon_SearchGlass     = { Id = "rbxassetid://114786501866028", FileName = "icon_search_glass.png" },

	-- Nhom C: 13 Modal & UI Chrome Components (9-Slice Ready)
	Chrome_ModalPanel    = { Id = "rbxassetid://84921366160975",  FileName = "chrome_modal_panel.png",     SliceCenter = Rect.new(72, 72, 440, 440), SliceScale = 0.45 },
	Chrome_InnerCard     = { Id = "rbxassetid://127286453862527", FileName = "chrome_inner_card.png",      SliceCenter = Rect.new(36, 36, 220, 220), SliceScale = 0.45 },
	Chrome_RibbonBanner  = { Id = "rbxassetid://98505790527019",  FileName = "chrome_ribbon_banner.png" },
	Chrome_FlameClose    = { Id = "rbxassetid://130053425338766", FileName = "chrome_flame_close.png" },
	Chrome_HudPattern    = { Id = "rbxassetid://76905499602696",  FileName = "chrome_hud_pattern.png" },
	Chrome_UnitPedestal  = { Id = "rbxassetid://135036263366729", FileName = "chrome_unit_pedestal.png" },
	Chrome_BtnJuicy      = { Id = "rbxassetid://113559925765691", FileName = "chrome_btn_juicy.png",       SliceCenter = Rect.new(48, 32, 464, 106), SliceScale = 0.36, ImageRectOffset = Vector2.new(0, 0), ImageRectSize = Vector2.new(512, 138) },
	Chrome_TabPill       = { Id = "rbxassetid://123535752957396", FileName = "chrome_tab_pill.png",        SliceCenter = Rect.new(40, 24, 216, 72),  SliceScale = 0.45 },
	Chrome_SlotFrame     = { Id = "rbxassetid://88465868644977",  FileName = "chrome_slot_frame.png",      SliceCenter = Rect.new(40, 40, 216, 216), SliceScale = 0.4 },
	Chrome_ToggleTrack   = { Id = "rbxassetid://107576176291385", FileName = "chrome_toggle_track.png",    SliceCenter = Rect.new(48, 28, 208, 100), SliceScale = 0.45 },
	Chrome_ToggleKnob    = { Id = "rbxassetid://97728602374347",  FileName = "chrome_toggle_knob.png" },
	Chrome_ProgressTrack = { Id = "rbxassetid://126562090720128", FileName = "chrome_progress_track.png",  SliceCenter = Rect.new(32, 16, 480, 48),  SliceScale = 0.45 },
	Chrome_ProgressFill  = { Id = "rbxassetid://85933018952521",  FileName = "chrome_progress_fill.png",   SliceCenter = Rect.new(28, 14, 484, 50),  SliceScale = 0.45 },

	-- Nhom D: 6 Store Icons
	Store_SquadSlots     = { Id = "rbxassetid://86254886047891",  FileName = "store_squad_slots.png" },
	Store_RemoteSummon   = { Id = "rbxassetid://100661535433557", FileName = "store_remote_summon.png" },
	Store_Teleport       = { Id = "rbxassetid://115230452736036", FileName = "store_teleport.png" },
	Store_MineOre        = { Id = "rbxassetid://123580800378107", FileName = "store_mine_ore.png" },
	Store_AutoClick      = { Id = "rbxassetid://84139006062640",  FileName = "hud_autoclick.png" },
	Store_PotentialReset = { Id = "rbxassetid://72054055944488",  FileName = "store_potential_reset.png" },
	Store_RobuxIcon      = { Id = "rbxassetid://139506982595499", FileName = "store_robux_icon.png" },

	-- Nhom E: 9 Inspector, Equipment & Stat Icons
	Equip_Weapon         = { Id = "rbxassetid://116074797786866", FileName = "equip_weapon.png" },
	Equip_Armor          = { Id = "rbxassetid://129646663470968", FileName = "equip_armor.png" },
	Equip_Boots          = { Id = "rbxassetid://129157542152223", FileName = "equip_boots.png" },
	Equip_Necklace       = { Id = "rbxassetid://138394554200950", FileName = "equip_necklace.png" },
	Stat_HP              = { Id = "rbxassetid://86781435988547",  FileName = "stat_hp.png" },
	Stat_DMG             = { Id = "rbxassetid://118036998745761", FileName = "stat_dmg.png" },
	Stat_SPD             = { Id = "rbxassetid://94166822710432",  FileName = "stat_spd.png" },
	Icon_LockClosed      = { Id = "rbxassetid://76826861812282",  FileName = "icon_lock_closed.png" },
	Icon_IndexLocked     = { Id = "rbxassetid://90557564305394",  FileName = "icon_index_locked.png" },

	-- Nhom F: 5 Achievement Icons
	Achieve_Online       = { Id = "rbxassetid://106723998117556", FileName = "achieve_online.png" },
	Achieve_Kills        = { Id = "rbxassetid://91731541817932",  FileName = "achieve_kills.png" },
	Achieve_Trial        = { Id = "rbxassetid://137648637022430", FileName = "achieve_trial.png" },
	Achieve_Eggs         = { Id = "rbxassetid://106065921022152", FileName = "achieve_eggs.png" },
	Achieve_Raids        = { Id = "rbxassetid://70569798423171",  FileName = "achieve_raids.png" },
} :: { [string]: ArtEntry }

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
