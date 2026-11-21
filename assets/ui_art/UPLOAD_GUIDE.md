# Huong Dan Upload & Auto-Map 48 Anh UI AI vao Roblox Studio

## Buoc 1: Bulk Import 48 Anh PNG vao Roblox Studio
1. Mo du an trong **Roblox Studio**.
2. Chon tab **View -> Asset Manager** (neu chua Publish Place len Roblox, hay luu/Publish truoc mot ban Place).
3. Trong **Asset Manager**, bam bieu tuong **Bulk Import** (mui ten upload).
4. Tro den thu muc: `assets/ui_art/processed/`.
5. Nhan **Ctrl + A** chon toan bo **48 file `.png`** -> bam **Open** de import dong loat.

## Buoc 2: Tu Dong Nap Toan Bo 48 Asset Vao `ReplicatedStorage.UIArt` (1 Lenh Command Bar)
Sau khi Asset Manager import xong ca 48 anh:
- Cach A (Chon hoac keo tat ca anh tu **Asset Manager -> Images** vao tam mot ScreenGui/Folder hoac `ReplicatedStorage.UIArt`, roi chay lenh duoi day trong **View -> Command Bar** de tu dong chuan hoa ten va chuyen thanh `Decal`/`StringValue` trong `ReplicatedStorage.UIArt`).
- Hoac Cach B (Neu ban muon dung Asset ID truc tiep): Insert cac Decal tu Asset Manager vao `ReplicatedStorage.UIArt` va chay doan Command Bar nay:

```lua
-- Dan vao Command Bar trong Roblox Studio (View -> Command Bar) va nhan Enter
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local Selection = game:GetService('Selection')
local folder = ReplicatedStorage:FindFirstChild('UIArt') or Instance.new('Folder')
folder.Name = 'UIArt'
folder.Parent = ReplicatedStorage

local EXPECTED_BASE = {
	['hud_store'] = 'Store',
	['hud_units'] = 'Units',
	['hud_index'] = 'Index',
	['hud_achieve'] = 'Achievements',
	['hud_settings'] = 'Settings',
	['hud_coin'] = 'Coin',
	['hud_skill'] = 'Skill',
	['hud_sprint'] = 'Sprint',
	['frame_hud_store_banner'] = 'Frame_HudStoreBanner',
	['frame_hud_square_btn'] = 'Frame_HudSquareBtn',
	['frame_collapse_btn'] = 'Frame_CollapseBtn',
	['frame_coin_pill'] = 'Frame_CoinPill',
	['icon_arrow_left'] = 'Icon_ArrowLeft',
	['icon_arrow_right'] = 'Icon_ArrowRight',
	['icon_search_glass'] = 'Icon_SearchGlass',
	['chrome_modal_panel'] = 'Chrome_ModalPanel',
	['chrome_inner_card'] = 'Chrome_InnerCard',
	['chrome_ribbon_banner'] = 'Chrome_RibbonBanner',
	['chrome_flame_close'] = 'Chrome_FlameClose',
	['chrome_hud_pattern'] = 'Chrome_HudPattern',
	['chrome_unit_pedestal'] = 'Chrome_UnitPedestal',
	['chrome_btn_juicy'] = 'Chrome_BtnJuicy',
	['chrome_tab_pill'] = 'Chrome_TabPill',
	['chrome_slot_frame'] = 'Chrome_SlotFrame',
	['chrome_toggle_track'] = 'Chrome_ToggleTrack',
	['chrome_toggle_knob'] = 'Chrome_ToggleKnob',
	['chrome_progress_track'] = 'Chrome_ProgressTrack',
	['chrome_progress_fill'] = 'Chrome_ProgressFill',
	['store_squad_slots'] = 'Store_SquadSlots',
	['store_remote_summon'] = 'Store_RemoteSummon',
	['store_teleport'] = 'Store_Teleport',
	['store_mine_ore'] = 'Store_MineOre',
	['store_potential_reset'] = 'Store_PotentialReset',
	['store_robux_icon'] = 'Store_RobuxIcon',
	['equip_weapon'] = 'Equip_Weapon',
	['equip_armor'] = 'Equip_Armor',
	['equip_boots'] = 'Equip_Boots',
	['equip_necklace'] = 'Equip_Necklace',
	['stat_hp'] = 'Stat_HP',
	['stat_dmg'] = 'Stat_DMG',
	['stat_spd'] = 'Stat_SPD',
	['icon_lock_closed'] = 'Icon_LockClosed',
	['icon_index_locked'] = 'Icon_IndexLocked',
	['achieve_online'] = 'Achieve_Online',
	['achieve_kills'] = 'Achieve_Kills',
	['achieve_trial'] = 'Achieve_Trial',
	['achieve_eggs'] = 'Achieve_Eggs',
	['achieve_raids'] = 'Achieve_Raids',
}

-- Quet Selection hoac con co san trong ReplicatedStorage.UIArt de chuan hoa ten khop AnimeArtManifest
local sources = Selection:Get()
if #sources == 0 then sources = folder:GetDescendants() end
local mapped = 0
for _, obj in ipairs(sources) do
	local cleanName = string.lower(string.gsub(obj.Name, '%.png$', ''))
	for base, key in pairs(EXPECTED_BASE) do
		if cleanName == base or cleanName == string.lower(key) then
			local tex = ''
			if obj:IsA('Decal') or obj:IsA('Texture') then tex = obj.Texture
			elseif obj:IsA('ImageLabel') or obj:IsA('ImageButton') then tex = obj.Image
			elseif obj:IsA('StringValue') then tex = obj.Value end
			if tex ~= '' then
				local holder = folder:FindFirstChild(key) or Instance.new('StringValue')
				holder.Name = key
				;(holder :: any).Value = tex
				holder.Parent = folder
				mapped += 1
			end
			break
		end
	end
end
print(string.format('[UIArt Auto-Map] Da khop thanh cong %d/48 asset vao ReplicatedStorage.UIArt!', mapped))
```

Ngay khi `ReplicatedStorage.UIArt` chua du 48 key (hoac ban dan ID vao `src/client/UI/AnimeArtManifest.luau`), toan bo 48 icon & khung 9-Slice AI se tu dong hien thi ngay lap tuc khong can sua bat ky file UI nao khac.
