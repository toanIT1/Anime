# Huong Dan Upload & Auto-Map 52 Anh UI AI vao Roblox Studio

## Vi sao tai tu GitHub ve hay bi mat icon?
- Cac `rbxassetid://` trong `src/client/UI/AnimeArtManifest.luau` nam o tai khoan Roblox da upload goc. Roblox chan tai khoan/Place khac tai anh private (`Asset is not trusted` / trang/trong).
- **Cach 1 (Neu lam chung team):** Tai khoan goc upload anh vao chung **Roblox Group** voi ban be, hoac cap quyen dung Universe cho Place cua ban be -> mo game len la hien du 100% icon, khong can upload lai.
- **Cach 2 (Neu ban tu fork/mo bang tai khoan rieng):** Thuc hien 2 buoc ben duoi voi thu muc `assets/ui_art/processed/` (**52 file PNG**). `AnimeArtManifest.GetImageId()` se **uu tien doc `ReplicatedStorage.UIArt` truoc**, tu dong ghi de toan bo ID cu!

## Buoc 1: Bulk Import 52 Anh PNG vao Roblox Studio
1. Mo du an trong **Roblox Studio** (mo `AutoBattler_v1.rbxlx` hoac sync bang `rojo serve`).
2. Chon tab **View -> Asset Manager** (neu Place chua duoc Save/Publish len Roblox, hay **Publish to Roblox** truoc).
3. Trong **Asset Manager**, bam bieu tuong **Bulk Import** (mui ten upload).
4. Tro den thu muc: `assets/ui_art/processed/`.
5. Nhan **Ctrl + A** chon toan bo **52 file `.png`** -> bam **Open** de import dong loat.

## Buoc 2: Tu Dong Nap Toan Bo 52 Asset Vao `ReplicatedStorage.UIArt` (1 Lenh Command Bar)
Sau khi Asset Manager import xong ca 52 anh:
- Keo hoac Insert cac anh tu **Asset Manager -> Images** vao `ReplicatedStorage.UIArt` (hoac chon chung trong Explorer), roi dan doan script sau vao **View -> Command Bar** va nhan **Enter**:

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
	['hud_teleport'] = 'Teleport',
	['hud_autoclick'] = 'AutoClick',
	['nav_inventory'] = 'Nav_Inventory',
	['nav_profile'] = 'Nav_Profile',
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

local ALIASES = {
	['Store_AutoClick'] = 'AutoClick',
}

local function extractTex(obj: Instance): string
	if obj:IsA('Decal') or obj:IsA('Texture') then return obj.Texture end
	if obj:IsA('ImageLabel') or obj:IsA('ImageButton') then return obj.Image end
	if obj:IsA('StringValue') then return obj.Value end
	return ''
end

local function upsertKey(key: string, tex: string)
	local existing = folder:FindFirstChild(key)
	if existing then
		if existing:IsA('Decal') or existing:IsA('Texture') then existing.Texture = tex return end
		if existing:IsA('ImageLabel') or existing:IsA('ImageButton') then existing.Image = tex return end
		if existing:IsA('StringValue') then existing.Value = tex return end
		existing:Destroy()
	end
	local sv = Instance.new('StringValue')
	sv.Name = key
	sv.Value = tex
	sv.Parent = folder
end

-- Quet Selection (ca con/chau ben trong neu chon Folder) hoac con cua ReplicatedStorage.UIArt
local picked = Selection:Get()
local sources: { Instance } = {}
if #picked == 0 then
	sources = folder:GetDescendants()
else
	for _, root in ipairs(picked) do
		table.insert(sources, root)
		for _, desc in ipairs(root:GetDescendants()) do
			table.insert(sources, desc)
		end
	end
end
local mappedBases: { [string]: boolean } = {}
for _, obj in ipairs(sources) do
	local cleanName = string.lower(obj.Name)
	cleanName = string.gsub(cleanName, '^.*[/\\]', '')
	cleanName = string.gsub(cleanName, '%.png$', '')
	cleanName = string.match(cleanName, '^%s*(.-)%s*$') or cleanName
	for base, key in pairs(EXPECTED_BASE) do
		if cleanName == base or cleanName == string.lower(key) then
			local tex = extractTex(obj)
			if tex ~= '' then
				upsertKey(key, tex)
				mappedBases[base] = true
			end
			break
		end
	end
end
for aliasKey, sourceKey in pairs(ALIASES) do
	local src = folder:FindFirstChild(sourceKey)
	if src then
		local tex = extractTex(src)
		if tex ~= '' then upsertKey(aliasKey, tex) end
	end
end
local mappedCount = 0
for _ in pairs(mappedBases) do mappedCount += 1 end
print(string.format('[UIArt Auto-Map] Da khop thanh cong %d/52 PNG (va alias) vao ReplicatedStorage.UIArt!', mappedCount))
```

Ngay khi `ReplicatedStorage.UIArt` chua du 52 key (hoac ban cap nhat ID moi vao `src/client/UI/AnimeArtManifest.luau`), toan bo icon & khung UI se tu dong ghi de va hien thi ngay lap tuc.
