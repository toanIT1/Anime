--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)

type InventoryTabMode = "All" | "Materials" | "Forge" | "Buffs"

type ItemMeta = {
	Key: string,
	Name: string,
	Category: string,
	Tab: InventoryTabMode,
	RarityTag: string,
	AccentColor: Color3,
	BgTint: Color3,
	ArtKey: string,
	IconTint: Color3?,
	Source: "Material" | "Currency" | "Buff",
	Description: string,
	ObtainHint: string,
	UsageHint: string,
}

type DisplayEntry = {
	Key: string,
	Meta: ItemMeta,
	Count: number,
	BuffValue: number,
	RemainingSec: number,
	SortRank: number,
}

type RenderedItemCard = {
	Key: string,
	RootBtn: TextButton,
	SlotCard: AnimeTheme.SlotCardHandle,
	NormalBorder: Color3,
	NormalBg: Color3,
	QtyLabel: TextLabel,
	BadgeLabel: TextLabel,
	Meta: ItemMeta,
}

local TAB_SPECS: { { Id: InventoryTabMode, Label: string, Width: number } } = {
	{ Id = "All", Label = "All", Width = 68 },
	{ Id = "Materials", Label = "Materials & Ores", Width = 132 },
	{ Id = "Forge", Label = "Forge & Tokens", Width = 126 },
	{ Id = "Buffs", Label = "Active Buffs", Width = 104 },
}

local CATALOG_ORDER: { string } = {
	"CopperOre",
	"IronOre",
	"MythrilOre",
	"CelestialOre",
	"SaiyanCore",
	"HakiCrystal",
	"CursedFinger",
	"IronHammer",
	"MasterHammer",
	"ProtectionHammer",
	"BPlusResetVoucher",
	"ExpEssence",
	"RaidTickets",
	"TrialShards",
	"RaidShards",
}

local CATALOG: { [string]: ItemMeta } = {
	CopperOre = {
		Key = "CopperOre",
		Name = "Copper Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "COMMON",
		AccentColor = GameConfig.Mining.Ores.CopperOre.Color,
		BgTint = Color3.fromHex("#1F130B"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.CopperOre.Color,
		Source = "Material",
		Description = "Warm metallic ore mined in Zone 1 veins.",
		ObtainHint = "Crystal Mine (Zone 1) & Equipment Salvage.",
		UsageHint = "Crafting Equipment at Blacksmith Forge and +0 to +2 Enhancing.",
	},
	IronOre = {
		Key = "IronOre",
		Name = "Iron Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "UNCOMMON",
		AccentColor = GameConfig.Mining.Ores.IronOre.Color,
		BgTint = Color3.fromHex("#131822"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.IronOre.Color,
		Source = "Material",
		Description = "Dense refined iron ore mined across Cavern veins.",
		ObtainHint = "Crystal Mine (Zones 1-2) & Epic Equipment Salvage.",
		UsageHint = "Blacksmith Crafting, Potential Transfers, and +3 to +4 Enhancing.",
	},
	MythrilOre = {
		Key = "MythrilOre",
		Name = "Mythril Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "RARE",
		AccentColor = GameConfig.Mining.Ores.MythrilOre.Color,
		BgTint = Color3.fromHex("#091B24"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.MythrilOre.Color,
		Source = "Material",
		Description = "Luminous cerulean ore imbued with arcane conductivity.",
		ObtainHint = "Crystal Mine (Zones 2-3) & Mythical Equipment Salvage.",
		UsageHint = "High-tier Potential Transfers and +5 to +6 Equipment Enhancing.",
	},
	CelestialOre = {
		Key = "CelestialOre",
		Name = "Celestial Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "MYTHICAL",
		AccentColor = GameConfig.Mining.Ores.CelestialOre.Color,
		BgTint = Color3.fromHex("#1B0C24"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.CelestialOre.Color,
		Source = "Material",
		Description = "Transcendent cosmic ore forged in the deepest abyss.",
		ObtainHint = "Crystal Mine (Zones 3-4 Celestial Core Abyss).",
		UsageHint = "Legendary-to-Craft Potential Transfers & +7 to +10 Enhancing.",
	},
	SaiyanCore = {
		Key = "SaiyanCore",
		Name = "Saiyan Core",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "LEGENDARY",
		AccentColor = Color3.fromHex("#FBBF24"),
		BgTint = Color3.fromHex("#1F1608"),
		ArtKey = "Skill",
		IconTint = Color3.fromHex("#FBBF24"),
		Source = "Material",
		Description = "Condensed ki reactor radiating fierce warrior energy.",
		ObtainHint = "Dragon Planet Boss (Frieza Final Form) & Golden Frieza Raid.",
		UsageHint = "Forging Equipment & evolving Dragon Ball / Stage-1 Units.",
	},
	HakiCrystal = {
		Key = "HakiCrystal",
		Name = "Haki Crystal",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "MYTHICAL",
		AccentColor = Color3.fromHex("#F472B6"),
		BgTint = Color3.fromHex("#210B19"),
		ArtKey = "Achieve_Eggs",
		IconTint = Color3.fromHex("#F472B6"),
		Source = "Material",
		Description = "Crystallized conqueror willpower pulsing with crimson aura.",
		ObtainHint = "Grand Seas Boss (Doflamingo Awakened) & Big Mom Soul Raid.",
		UsageHint = "Evolving One Piece Units & high-tier Evolution Altar awakenings.",
	},
	CursedFinger = {
		Key = "CursedFinger",
		Name = "Cursed Finger",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "SECRET",
		AccentColor = Color3.fromHex("#A855F7"),
		BgTint = Color3.fromHex("#170B26"),
		ArtKey = "Index",
		IconTint = Color3.fromHex("#C084FC"),
		Source = "Material",
		Description = "Ancient special-grade relic sealed with cursed energy.",
		ObtainHint = "Cursed Tokyo Boss (Mahoraga) & Kenjaku Merger Raid.",
		UsageHint = "Final awakenings for Jujutsu Kaisen & Evo2 / Craft Units.",
	},
	IronHammer = {
		Key = "IronHammer",
		Name = "Iron Forge Hammer",
		Category = "Forge Hammer",
		Tab = "Forge",
		RarityTag = "RARE",
		AccentColor = Color3.fromHex("#38BDF8"),
		BgTint = Color3.fromHex("#091622"),
		ArtKey = "Equip_Armor",
		Source = "Material",
		Description = "Boosts Equipment Enhancement success rate by +10%.",
		ObtainHint = "Trial Shard Shop (40 Shards) & Daily Login / Promo Codes.",
		UsageHint = "Toggle on inside Blacksmith Forge before enhancing Gear.",
	},
	MasterHammer = {
		Key = "MasterHammer",
		Name = "Master Forge Hammer",
		Category = "Forge Hammer",
		Tab = "Forge",
		RarityTag = "EPIC",
		AccentColor = Color3.fromHex("#C084FC"),
		BgTint = Color3.fromHex("#160D24"),
		ArtKey = "Equip_Weapon",
		Source = "Material",
		Description = "Masterwork smithing hammer granting +22% Enhance success rate.",
		ObtainHint = "Trial Shard Shop (90 Shards) & Challenge Milestones.",
		UsageHint = "Apply inside Blacksmith Forge for difficult +5 to +9 rolls.",
	},
	ProtectionHammer = {
		Key = "ProtectionHammer",
		Name = "Protection Hammer",
		Category = "Forge Hammer",
		Tab = "Forge",
		RarityTag = "MYTHICAL",
		AccentColor = Color3.fromHex("#FBBF24"),
		BgTint = Color3.fromHex("#1F1608"),
		ArtKey = "Equip_Necklace",
		Source = "Material",
		Description = "Prevents Equipment destruction & downgrade on failed Enhance rolls.",
		ObtainHint = "Trial Shop (120 Shards), Daily Day 7, or Store Pack.",
		UsageHint = "Activate inside Forge before attempting risky +5 to +10 upgrades.",
	},
	BPlusResetVoucher = {
		Key = "BPlusResetVoucher",
		Name = "B+ Potential Voucher",
		Category = "Special Ticket",
		Tab = "Forge",
		RarityTag = "SECRET",
		AccentColor = Color3.fromHex("#FDE047"),
		BgTint = Color3.fromHex("#1F1707"),
		ArtKey = "Store_PotentialReset",
		Source = "Material",
		Description = "Guarantees B, A, or S Potential when rerolling a Unit (daily cap 5).",
		ObtainHint = "Store Events & Tester Kits.",
		UsageHint = "Select a Unit in Units, then open Store -> Potential Reset.",
	},
	ExpEssence = {
		Key = "ExpEssence",
		Name = "EXP Essence",
		Category = "Consumable",
		Tab = "Forge",
		RarityTag = "RARE",
		AccentColor = Color3.fromHex("#4ADE80"),
		BgTint = Color3.fromHex("#091D12"),
		ArtKey = "Stat_HP",
		Source = "Currency",
		Description = string.format("Pure training essence worth %d Unit EXP per vial.", GameConfig.Gacha.FeedEssenceValue or 250),
		ObtainHint = "Trial Shop, Daily Login, Online Milestones & Codes.",
		UsageHint = "Open Units -> Select Unit -> Feed EXP to level up rapidly.",
	},
	RaidTickets = {
		Key = "RaidTickets",
		Name = "Raid Entry Ticket",
		Category = "Dungeon Key",
		Tab = "Forge",
		RarityTag = "EPIC",
		AccentColor = Color3.fromHex("#F87171"),
		BgTint = Color3.fromHex("#220B0D"),
		ArtKey = "Achieve_Raids",
		Source = "Currency",
		Description = "Grants 1 entry into any World Boss Co-op Raid.",
		ObtainHint = "Trial Shop (25 Shards) & Retention Rewards.",
		UsageHint = "Present at Lobby Raid Portal to battle Nightmare/Normal bosses.",
	},
	TrialShards = {
		Key = "TrialShards",
		Name = "Trial Shards",
		Category = "Arena Token",
		Tab = "Forge",
		RarityTag = "LEGENDARY",
		AccentColor = Color3.fromHex("#FB923C"),
		BgTint = Color3.fromHex("#1E1007"),
		ArtKey = "Achieve_Trial",
		Source = "Currency",
		Description = "Fiery shards forged from Infinite Trial Tower waves.",
		ObtainHint = "Clear waves inside Infinite Trial Tower.",
		UsageHint = "Spend in the Trial Portal Shop for Hammers, Tickets & EXP Essence.",
	},
	RaidShards = {
		Key = "RaidShards",
		Name = "Raid Shards",
		Category = "Arena Token",
		Tab = "Forge",
		RarityTag = "MYTHICAL",
		AccentColor = Color3.fromHex("#EC4899"),
		BgTint = Color3.fromHex("#210A18"),
		ArtKey = "Stat_DMG",
		Source = "Currency",
		Description = "Precious shards dropped by defeated World Raid Bosses.",
		ObtainHint = "Defeat Golden Frieza, Big Mom Soul, or Kenjaku Merger in Raids.",
		UsageHint = "Exchange in Raid Shop & Secret Craft Unit recipes.",
	},
	LuckBuff = {
		Key = "LuckBuff",
		Name = "Luck Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Color3.fromHex("#4ADE80"),
		BgTint = Color3.fromHex("#091D12"),
		ArtKey = "Store_PotentialReset",
		Source = "Buff",
		Description = "Increases Gacha Mythical & Secret hatch luck while active.",
		ObtainHint = "Store -> Boosts (2x Luck Potion / Server Boost).",
		UsageHint = "Applies automatically whenever you hatch Egg Pedestals.",
	},
	DamageBuff = {
		Key = "DamageBuff",
		Name = "Damage Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Color3.fromHex("#F97316"),
		BgTint = Color3.fromHex("#1E1007"),
		ArtKey = "Stat_DMG",
		Source = "Buff",
		Description = "Amplifies Active Squad & Commander click damage in battle.",
		ObtainHint = "Commander Overdrive (Rage Buff) or Store -> Boosts.",
		UsageHint = "Applies automatically to all world, Trial, and Raid combat.",
	},
	SpeedBuff = {
		Key = "SpeedBuff",
		Name = "Speed Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Color3.fromHex("#38BDF8"),
		BgTint = Color3.fromHex("#081B2B"),
		ArtKey = "Sprint",
		Source = "Buff",
		Description = "Accelerates Active Squad attack cadence and movement speed.",
		ObtainHint = "Commander Overdrive (Rage Buff skill) or timed event boosts.",
		UsageHint = "Applies automatically during world farming, Trial, and Raids.",
	},
}

local InventoryModalUI = {}

local controllersRef: any = nil
local initialized = false
local started = false

local modalShell: UIComponents.ModalShellHandle? = nil
local tabHandles: { [InventoryTabMode]: AnimeTheme.PillTabHandle } = {}
local activeTab: InventoryTabMode = "All"
local searchQuery = ""
local selectedItemKey: string? = nil

local gridScroll: ScrollingFrame? = nil
local emptyGridLabel: TextLabel? = nil
local footerSummaryLabel: TextLabel? = nil
local renderedCards: { RenderedItemCard } = {}
local lastStructKey = ""
local currentEntriesByKey: { [string]: DisplayEntry } = {}

-- Right Inspector Refs
local inspEmptyLabel: TextLabel? = nil
local inspBody: Frame? = nil
local inspSlotCard: AnimeTheme.SlotCardHandle? = nil
local inspIconImg: ImageLabel? = nil
local inspNameLabel: TextLabel? = nil
local inspCatPill: TextLabel? = nil
local inspRarPill: TextLabel? = nil
local inspQtyValueLabel: TextLabel? = nil
local inspDescLabel: TextLabel? = nil
local inspObtainLabel: TextLabel? = nil
local inspUsageLabel: TextLabel? = nil

local function playSFX(name: string)
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.PlayLocalSFX then
		pcall(controllersRef.WorldAndVFXController.PlayLocalSFX, name)
	end
end

local function formatMMSS(totalSec: number): string
	local sec = math.max(0, math.floor(totalSec + 0.5))
	local mins = math.floor(sec / 60)
	local rem = sec % 60
	return string.format("%02d:%02d", mins, rem)
end

local function prettifyUnknownKey(key: string): string
	local spaced = string.gsub(key, "(%l)(%u)", "%1 %2")
	return string.gsub(spaced, "_", " ")
end

local function makeFallbackMeta(key: string, isBuff: boolean): ItemMeta
	return {
		Key = key,
		Name = prettifyUnknownKey(key),
		Category = if isBuff then "Active Buff" else "Material",
		Tab = if isBuff then "Buffs" else "Materials",
		RarityTag = if isBuff then "ACTIVE" else "ITEM",
		AccentColor = if isBuff then AnimeTheme.Colors.Settings.Neon else AnimeTheme.Colors.Inventory.Neon,
		BgTint = if isBuff then AnimeTheme.Colors.Settings.TintBg else AnimeTheme.Colors.Inventory.TintBg,
		ArtKey = if isBuff then "Skill" else "Nav_Inventory",
		Source = if isBuff then "Buff" else "Material",
		Description = if isBuff then "Active temporary squad combat/summon blessing." else "Collected adventurer inventory material.",
		ObtainHint = "Earned from World Bosses, Mining, Achievements, or Store.",
		UsageHint = "Used at Lobby Forge, Evolution Altar, or Summoning.",
	}
end

local function computeBuffRemainingSec(buffKey: string): number
	local _, durs, syncedAt = UIComponents.GetActiveBuffs()
	local base = durs[buffKey]
	if type(base) ~= "number" or base <= 0 then
		return 0
	end
	local elapsed = math.max(0, os.clock() - syncedAt)
	return math.max(0, base - elapsed)
end

local function buildFilteredEntries(profile: Types.PlayerProfileData?): { DisplayEntry }
	local out: { DisplayEntry } = {}
	local lowerQuery = string.lower(searchQuery)
	local rank = 0

	local function tryPush(meta: ItemMeta, count: number, buffValue: number, remSec: number)
		if activeTab ~= "All" and meta.Tab ~= activeTab then
			return
		end
		if lowerQuery ~= "" then
			local nMatch = string.find(string.lower(meta.Name), lowerQuery, 1, true) ~= nil
			local kMatch = string.find(string.lower(meta.Key), lowerQuery, 1, true) ~= nil
			local cMatch = string.find(string.lower(meta.Category), lowerQuery, 1, true) ~= nil
			if not (nMatch or kMatch or cMatch) then
				return
			end
		end
		rank += 1
		table.insert(out, {
			Key = meta.Key,
			Meta = meta,
			Count = count,
			BuffValue = buffValue,
			RemainingSec = remSec,
			SortRank = rank,
		})
	end

	if profile then
		local seenMatKeys: { [string]: boolean } = {}
		local mats = profile.Materials or {}
		local currs = (profile.Currencies or {}) :: { [string]: number }

		for _, key in ipairs(CATALOG_ORDER) do
			local meta = CATALOG[key]
			if meta then
				seenMatKeys[key] = true
				local count = 0
				if meta.Source == "Material" then
					count = math.max(0, math.floor(tonumber(mats[key]) or 0))
				elseif meta.Source == "Currency" then
					count = math.max(0, math.floor(tonumber(currs[key]) or 0))
				end
				if count > 0 then
					tryPush(meta, count, 0, 0)
				end
			end
		end

		local extraMatKeys: { string } = {}
		for matKey, rawCount in pairs(mats) do
			if not seenMatKeys[matKey] and type(rawCount) == "number" and rawCount > 0 then
				table.insert(extraMatKeys, matKey)
			end
		end
		table.sort(extraMatKeys)
		for _, matKey in ipairs(extraMatKeys) do
			tryPush(makeFallbackMeta(matKey, false), math.floor(mats[matKey]), 0, 0)
		end
	end

	local buffs = UIComponents.GetActiveBuffs()
	local buffKeys: { string } = {}
	for k, v in pairs(buffs) do
		if type(v) == "number" and v > 0 then
			table.insert(buffKeys, k)
		end
	end
	table.sort(buffKeys)
	for _, bKey in ipairs(buffKeys) do
		local val = buffs[bKey]
		local remSec = computeBuffRemainingSec(bKey)
		local meta = CATALOG[bKey] or makeFallbackMeta(bKey, true)
		tryPush(meta, math.floor(val * 100 + 0.5), val, remSec)
	end

	return out
end

local function updateSelectionHighlights()
	for _, card in ipairs(renderedCards) do
		local selected = (selectedItemKey ~= nil and card.Key == selectedItemKey)
		card.SlotCard.SetRarityColor(if selected then Color3.new(1, 1, 1) else card.NormalBorder, card.NormalBg)
	end
end

local function refreshInspector()
	local entry = if selectedItemKey then currentEntriesByKey[selectedItemKey] else nil
	if not entry then
		if inspEmptyLabel then inspEmptyLabel.Visible = true end
		if inspBody then inspBody.Visible = false end
		return
	end

	if inspEmptyLabel then inspEmptyLabel.Visible = false end
	if inspBody then inspBody.Visible = true end

	local meta = entry.Meta
	if inspSlotCard then
		inspSlotCard.SetRarityColor(meta.AccentColor, meta.BgTint)
	end
	if inspIconImg then
		AnimeIcons.SetImageKey(inspIconImg, meta.ArtKey, false)
		inspIconImg.ImageColor3 = meta.IconTint or Color3.new(1, 1, 1)
	end
	if inspNameLabel then
		inspNameLabel.Text = meta.Name
	end
	if inspCatPill then
		inspCatPill.Text = meta.Category
	end
	if inspRarPill then
		inspRarPill.Text = meta.RarityTag
		inspRarPill.TextColor3 = meta.AccentColor
	end
	if inspQtyValueLabel then
		if meta.Source == "Buff" then
			local pct = math.floor(entry.BuffValue * 100 + 0.5)
			local rem = computeBuffRemainingSec(entry.Key)
			if rem > 0 then
				inspQtyValueLabel.Text = string.format("+%d%% Active  (%s left)", pct, formatMMSS(rem))
			else
				inspQtyValueLabel.Text = string.format("+%d%% Active Buff", pct)
			end
			inspQtyValueLabel.TextColor3 = AnimeTheme.Colors.TextGreen
		else
			inspQtyValueLabel.Text = "Owned: " .. AnimeTheme.FormatNumber(entry.Count)
			inspQtyValueLabel.TextColor3 = AnimeTheme.Colors.TextGold
		end
	end
	if inspDescLabel then
		inspDescLabel.Text = meta.Description
	end
	if inspObtainLabel then
		inspObtainLabel.Text = meta.ObtainHint
	end
	if inspUsageLabel then
		inspUsageLabel.Text = meta.UsageHint
	end
end

local function formatCardQuantityText(entry: DisplayEntry): string
	if entry.Meta.Source == "Buff" then
		local rem = computeBuffRemainingSec(entry.Key)
		if rem > 0 then
			return formatMMSS(rem)
		end
		return "+" .. tostring(entry.Count) .. "%"
	end
	return "x" .. AnimeTheme.FormatCompact(entry.Count)
end

local function refreshInventory()
	local profile = UIComponents.GetProfile()

	if footerSummaryLabel then
		local matCount = 0
		if profile then
			for _, v in pairs(profile.Materials or {}) do
				if v > 0 then matCount += 1 end
			end
			for _, k in ipairs({ "ExpEssence", "RaidTickets", "TrialShards", "RaidShards" }) do
				if profile.Currencies and (profile.Currencies :: { [string]: number })[k] > 0 then
					matCount += 1
				end
			end
		end
		local eqCount = 0
		if profile and profile.Equipments then
			for _ in pairs(profile.Equipments) do eqCount += 1 end
		end
		footerSummaryLabel.Text = string.format("Owned Stacks: %d  |  Gear: %d/100", matCount, eqCount)
	end

	local grid = gridScroll
	if not grid or not modalShell or not modalShell.IsOpen() then
		return
	end

	local entries = buildFilteredEntries(profile)
	local newMap: { [string]: DisplayEntry } = {}
	local keyList: { string } = {}
	for _, e in ipairs(entries) do
		newMap[e.Key] = e
		table.insert(keyList, e.Key)
	end
	currentEntriesByKey = newMap

	if (not selectedItemKey or not newMap[selectedItemKey]) and #entries > 0 then
		selectedItemKey = entries[1].Key
	elseif #entries == 0 then
		selectedItemKey = nil
	end

	if emptyGridLabel then
		emptyGridLabel.Visible = (#entries == 0)
		if #entries == 0 then
			emptyGridLabel.Text = if activeTab == "Buffs"
				then "No active timed buffs.\nActivate Potions or Server Boosts in Store!"
				else "No items found in this category."
		end
	end

	local structKey = activeTab .. "|" .. string.lower(searchQuery) .. "|" .. table.concat(keyList, ";")
	local savedPos = grid.CanvasPosition

	-- In-place patch if the exact item set is already displayed (zero DOM churn / flicker)
	if lastStructKey == structKey and #renderedCards == #entries then
		local byKey: { [string]: RenderedItemCard } = {}
		local valid = true
		for _, card in ipairs(renderedCards) do
			if card.RootBtn.Parent == grid then
				byKey[card.Key] = card
			else
				valid = false
				break
			end
		end
		if valid then
			for _, e in ipairs(entries) do
				local card = byKey[e.Key]
				if not card then
					valid = false
					break
				end
				card.RootBtn.LayoutOrder = e.SortRank
				card.QtyLabel.Text = formatCardQuantityText(e)
				card.BadgeLabel.Text = e.Meta.RarityTag
			end
		end
		if valid then
			grid.CanvasPosition = savedPos
			updateSelectionHighlights()
			refreshInspector()
			return
		end
	end

	lastStructKey = structKey
	table.clear(renderedCards)
	for _, child in ipairs(grid:GetChildren()) do
		if not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end

	for _, entry in ipairs(entries) do
		local meta = entry.Meta
		local isSelected = (entry.Key == selectedItemKey)

		local btn = Instance.new("TextButton")
		btn.Name = "ItemCard_" .. entry.Key
		btn.LayoutOrder = entry.SortRank
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.BackgroundTransparency = 1
		btn.ZIndex = 48
		btn.Parent = grid

		local slotCard = AnimeTheme.CreateSlotCard(
			btn,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			if isSelected then Color3.new(1, 1, 1) else meta.AccentColor,
			48,
			meta.BgTint
		)

		local icon = AnimeIcons.CreateImage(slotCard.Inner, meta.ArtKey, {
			Name = "ItemIconAI",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.43, 0),
			Size = UDim2.fromOffset(48, 48),
			Tint = meta.IconTint or Color3.new(1, 1, 1),
			DropShadow = false,
			ZIndex = 50,
		})
		icon.ScaleType = Enum.ScaleType.Fit
		AnimeTheme.AttachCardHover(btn, slotCard.Root:FindFirstChildOfClass("UIStroke"), icon, 1.02)

		local badgeLbl = Instance.new("TextLabel")
		badgeLbl.Name = "BadgeLabel"
		badgeLbl.Position = UDim2.fromOffset(5, 3)
		badgeLbl.Size = UDim2.new(1, -10, 0, 13)
		badgeLbl.BackgroundTransparency = 1
		badgeLbl.Font = Enum.Font.GothamBold
		badgeLbl.TextSize = 9
		badgeLbl.TextXAlignment = Enum.TextXAlignment.Left
		badgeLbl.TextColor3 = meta.AccentColor
		badgeLbl.Text = meta.RarityTag
		badgeLbl.TextTruncate = Enum.TextTruncate.AtEnd
		badgeLbl.ZIndex = 53
		badgeLbl.Parent = btn
		AnimeTheme.ApplyTextStroke(badgeLbl, 1.3)

		local qtyLbl = Instance.new("TextLabel")
		qtyLbl.Name = "QtyLabel"
		qtyLbl.AnchorPoint = Vector2.new(1, 1)
		qtyLbl.Position = UDim2.new(1, -5, 1, -20)
		qtyLbl.Size = UDim2.new(1, -10, 0, 15)
		qtyLbl.BackgroundTransparency = 1
		qtyLbl.Font = Enum.Font.FredokaOne
		qtyLbl.TextSize = 12
		qtyLbl.TextXAlignment = Enum.TextXAlignment.Right
		qtyLbl.TextColor3 = AnimeTheme.Colors.TextGold
		qtyLbl.Text = formatCardQuantityText(entry)
		qtyLbl.ZIndex = 53
		qtyLbl.Parent = btn
		AnimeTheme.ApplyTextStroke(qtyLbl, 1.5)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLabel"
		nameLbl.Position = UDim2.new(0, 4, 1, -18)
		nameLbl.Size = UDim2.new(1, -8, 0, 15)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextSize = 11
		nameLbl.TextXAlignment = Enum.TextXAlignment.Center
		nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		nameLbl.Text = meta.Name
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 53
		nameLbl.Parent = btn
		AnimeTheme.ApplyTextStroke(nameLbl, 1.4)

		table.insert(renderedCards, {
			Key = entry.Key,
			RootBtn = btn,
			SlotCard = slotCard,
			NormalBorder = meta.AccentColor,
			NormalBg = meta.BgTint,
			QtyLabel = qtyLbl,
			BadgeLabel = badgeLbl,
			Meta = meta,
		})

		btn.MouseButton1Click:Connect(function()
			playSFX("Button")
			selectedItemKey = entry.Key
			updateSelectionHighlights()
			refreshInspector()
		end)
	end

	grid.CanvasPosition = savedPos
	refreshInspector()
end

local function setTab(tab: InventoryTabMode)
	activeTab = tab
	for key, handle in pairs(tabHandles) do
		handle.SetActive(key == tab)
	end
	refreshInventory()
end

local function addInfoBox(parent: Instance, layoutOrder: number, title: string, accent: Color3, heightPx: number): TextLabel
	local card = AnimeTheme.CreateInnerCard(parent, UDim2.new(1, 0, 0, heightPx), UDim2.fromOffset(0, 0), accent, 48)
	card.LayoutOrder = layoutOrder

	local hdr = Instance.new("TextLabel")
	hdr.Position = UDim2.fromOffset(12, 10)
	hdr.Size = UDim2.new(1, -24, 0, 16)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.FredokaOne
	hdr.TextSize = 12
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.TextColor3 = accent
	hdr.Text = title
	hdr.ZIndex = 50
	hdr.Parent = card
	AnimeTheme.ApplyTextStroke(hdr, 1.4)

	local val = Instance.new("TextLabel")
	val.Position = UDim2.fromOffset(12, 27)
	val.Size = UDim2.new(1, -24, 1, -34)
	val.BackgroundTransparency = 1
	val.Font = Enum.Font.GothamBold
	val.TextSize = 11
	val.TextWrapped = true
	val.TextXAlignment = Enum.TextXAlignment.Left
	val.TextYAlignment = Enum.TextYAlignment.Top
	val.TextColor3 = AnimeTheme.Colors.TextPrimary
	val.Text = "--"
	val.ZIndex = 50
	val.Parent = card
	AnimeTheme.ApplyTextConstraint(val, 8, 12)

	return val
end

function InventoryModalUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	local shell = UIComponents.CreateModalShell({
		ModalId = "Inventory",
		Title = "INVENTORY",
		GlowTheme = "Inventory",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshInventory()
		end,
		OnClosed = function()
			lastStructKey = ""
			table.clear(renderedCards)
		end,
	})
	modalShell = shell

	-- TopBar Category Tabs
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 6)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	for idx, spec in ipairs(TAB_SPECS) do
		local handle = AnimeTheme.CreatePillTab(
			shell.TopBarSlot,
			spec.Label,
			UDim2.fromOffset(spec.Width, 28),
			AnimeTheme.Colors.Inventory.Neon,
			function()
				playSFX("Button")
				setTab(spec.Id)
			end
		)
		handle.Button.LayoutOrder = idx
		handle.Label.TextScaled = true
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MinTextSize = 8
		constraint.MaxTextSize = 12
		constraint.Parent = handle.Label
		tabHandles[spec.Id] = handle
	end

	-- Left Column (58%): Search + Grid + Footer Summary / Open Equipment Bag
	local leftCol = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(0.58, -8, 1, 0),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		46
	)

	local searchCard = AnimeTheme.CreateInnerCard(
		leftCol,
		UDim2.new(1, -16, 0, 30),
		UDim2.fromOffset(8, 8),
		AnimeTheme.Colors.Divider,
		48
	)
	local searchChrome = searchCard:FindFirstChild("ChromeFrame")
	if searchChrome and searchChrome:IsA("ImageLabel") then
		searchChrome.SliceScale = 0.24
	end
	AnimeIcons.CreateImage(searchCard, "Icon_SearchGlass", {
		Name = "SearchGlassAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		ZIndex = 50,
	})
	local sb = Instance.new("TextBox")
	sb.Name = "InventorySearchBox"
	sb.Position = UDim2.fromOffset(30, 0)
	sb.Size = UDim2.new(1, -38, 1, 0)
	sb.BackgroundTransparency = 1
	sb.Font = Enum.Font.GothamBold
	sb.TextSize = 12
	sb.TextXAlignment = Enum.TextXAlignment.Left
	sb.TextColor3 = AnimeTheme.Colors.TextPrimary
	sb.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	sb.PlaceholderText = "Search ores, cores, hammers, tokens..."
	sb.Text = ""
	sb.ClearTextOnFocus = false
	sb.ZIndex = 50
	sb.Parent = searchCard
	sb:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = sb.Text
		refreshInventory()
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "InventoryGrid"
	scroll.Position = UDim2.fromOffset(8, 44)
	scroll.Size = UDim2.new(1, -16, 1, -84)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 47
	scroll.Parent = leftCol
	AnimeTheme.StyleScrollingFrame(scroll)
	gridScroll = scroll

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(90, 98)
	gridLayout.CellPadding = UDim2.fromOffset(10, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 10)
	gridPad.PaddingLeft = UDim.new(0, 10)
	gridPad.PaddingRight = UDim.new(0, 10)
	gridPad.PaddingBottom = UDim.new(0, 10)
	gridPad.Parent = scroll

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.fromScale(1, 1)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Font = Enum.Font.FredokaOne
	emptyLbl.TextSize = 14
	emptyLbl.TextWrapped = true
	emptyLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	emptyLbl.Text = "No items found."
	emptyLbl.Visible = false
	emptyLbl.ZIndex = 48
	emptyLbl.Parent = leftCol
	emptyGridLabel = emptyLbl

	local footer = Instance.new("Frame")
	footer.Name = "InventoryFooter"
	footer.Position = UDim2.new(0, 8, 1, -34)
	footer.Size = UDim2.new(1, -16, 0, 28)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 48
	footer.Parent = leftCol

	local sumCard = AnimeTheme.CreateInnerCard(
		footer,
		UDim2.new(1, -184, 1, 0),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		48
	)
	local sumChrome = sumCard:FindFirstChild("ChromeFrame")
	if sumChrome and sumChrome:IsA("ImageLabel") then
		sumChrome.SliceScale = 0.22
	end
	local sumLbl = Instance.new("TextLabel")
	sumLbl.Position = UDim2.fromOffset(8, 0)
	sumLbl.Size = UDim2.new(1, -16, 1, 0)
	sumLbl.BackgroundTransparency = 1
	sumLbl.Font = Enum.Font.GothamBold
	sumLbl.TextSize = 11
	sumLbl.TextScaled = true
	sumLbl.TextXAlignment = Enum.TextXAlignment.Left
	sumLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	sumLbl.Text = "Owned Stacks: 0  |  Gear: 0/100"
	sumLbl.ZIndex = 50
	sumLbl.Parent = sumCard
	local sumConstraint = Instance.new("UITextSizeConstraint")
	sumConstraint.MinTextSize = 8
	sumConstraint.MaxTextSize = 11
	sumConstraint.Parent = sumLbl
	footerSummaryLabel = sumLbl

	local eqBagBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = footer,
		Name = "OpenEquipmentBagBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(176, 28),
		Text = "Open Equipment Bag",
		TextSize = 12,
		LightColor = AnimeTheme.Colors.ActionCyan.Light,
		DarkColor = AnimeTheme.Colors.ActionCyan.Dark,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			UIComponents.OpenModal("Units", "Equipment")
		end,
	})
	eqBagBtn.Label.TextScaled = true
	local eqConstraint = Instance.new("UITextSizeConstraint")
	eqConstraint.MinTextSize = 9
	eqConstraint.MaxTextSize = 12
	eqConstraint.Parent = eqBagBtn.Label

	-- Right Column (42%): Item Detail Inspector
	local rightCol = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(0.42, -6, 1, 0),
		UDim2.new(0.58, 6, 0, 0),
		AnimeTheme.Colors.Inventory.Neon,
		46
	)

	local iEmpty = Instance.new("TextLabel")
	iEmpty.Size = UDim2.fromScale(1, 1)
	iEmpty.BackgroundTransparency = 1
	iEmpty.Font = Enum.Font.FredokaOne
	iEmpty.TextSize = 15
	iEmpty.TextColor3 = AnimeTheme.Colors.TextSecondary
	iEmpty.Text = "Select an item to inspect!"
	iEmpty.ZIndex = 48
	iEmpty.Parent = rightCol
	inspEmptyLabel = iEmpty

	local body = Instance.new("Frame")
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.Visible = false
	body.ZIndex = 47
	body.Parent = rightCol
	inspBody = body

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = body

	-- Inspector Header (Icon Slot + Title + Category/Rarity Pills + Quantity)
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 86)
	header.BackgroundTransparency = 1
	header.ZIndex = 48
	header.Parent = body

	local slotCard = AnimeTheme.CreateSlotCard(
		header,
		UDim2.fromOffset(78, 78),
		UDim2.fromOffset(0, 2),
		AnimeTheme.Colors.Inventory.Neon,
		48,
		AnimeTheme.Colors.Inventory.TintBg
	)
	inspSlotCard = slotCard
	inspIconImg = AnimeIcons.CreateImage(slotCard.Inner, "Nav_Inventory", {
		Name = "InspectorItemIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.80, 0.80),
		DropShadow = false,
		ZIndex = 50,
	})

	local iName = Instance.new("TextLabel")
	iName.Position = UDim2.fromOffset(88, 2)
	iName.Size = UDim2.new(1, -88, 0, 24)
	iName.BackgroundTransparency = 1
	iName.Font = Enum.Font.FredokaOne
	iName.TextSize = 18
	iName.TextScaled = true
	iName.TextXAlignment = Enum.TextXAlignment.Left
	iName.TextColor3 = AnimeTheme.Colors.TextPrimary
	iName.Text = "Item Name"
	iName.ZIndex = 49
	iName.Parent = header
	local iNameConst = Instance.new("UITextSizeConstraint")
	iNameConst.MinTextSize = 12
	iNameConst.MaxTextSize = 18
	iNameConst.Parent = iName
	AnimeTheme.ApplyTextStroke(iName, 1.8)
	inspNameLabel = iName

	local pillRow = Instance.new("Frame")
	pillRow.Position = UDim2.fromOffset(88, 28)
	pillRow.Size = UDim2.new(1, -88, 0, 22)
	pillRow.BackgroundTransparency = 1
	pillRow.ZIndex = 49
	pillRow.Parent = header

	local pillLayout = Instance.new("UIListLayout")
	pillLayout.FillDirection = Enum.FillDirection.Horizontal
	pillLayout.Padding = UDim.new(0, 6)
	pillLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pillLayout.Parent = pillRow

	local catBox = AnimeTheme.CreateInnerCard(pillRow, UDim2.fromOffset(104, 22), UDim2.fromOffset(0, 0), AnimeTheme.Colors.MutedBorder, 49)
	catBox.LayoutOrder = 1
	local catLbl = Instance.new("TextLabel")
	catLbl.Position = UDim2.fromOffset(4, 0)
	catLbl.Size = UDim2.new(1, -8, 1, 0)
	catLbl.BackgroundTransparency = 1
	catLbl.Font = Enum.Font.GothamBold
	catLbl.TextSize = 10
	catLbl.TextScaled = true
	catLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	catLbl.Text = "Category"
	catLbl.ZIndex = 50
	catLbl.Parent = catBox
	local catConst = Instance.new("UITextSizeConstraint")
	catConst.MinTextSize = 7
	catConst.MaxTextSize = 10
	catConst.Parent = catLbl
	inspCatPill = catLbl

	local rarBox = AnimeTheme.CreateInnerCard(pillRow, UDim2.fromOffset(88, 22), UDim2.fromOffset(0, 0), AnimeTheme.Colors.Inventory.Neon, 49)
	rarBox.LayoutOrder = 2
	local rarLbl = Instance.new("TextLabel")
	rarLbl.Position = UDim2.fromOffset(4, 0)
	rarLbl.Size = UDim2.new(1, -8, 1, 0)
	rarLbl.BackgroundTransparency = 1
	rarLbl.Font = Enum.Font.FredokaOne
	rarLbl.TextSize = 10
	rarLbl.TextScaled = true
	rarLbl.TextColor3 = AnimeTheme.Colors.TextGold
	rarLbl.Text = "RARITY"
	rarLbl.ZIndex = 50
	rarLbl.Parent = rarBox
	local rarConst = Instance.new("UITextSizeConstraint")
	rarConst.MinTextSize = 7
	rarConst.MaxTextSize = 10
	rarConst.Parent = rarLbl
	inspRarPill = rarLbl

	local qtyVal = Instance.new("TextLabel")
	qtyVal.Position = UDim2.fromOffset(88, 56)
	qtyVal.Size = UDim2.new(1, -88, 0, 22)
	qtyVal.BackgroundTransparency = 1
	qtyVal.Font = Enum.Font.FredokaOne
	qtyVal.TextSize = 15
	qtyVal.TextXAlignment = Enum.TextXAlignment.Left
	qtyVal.TextColor3 = AnimeTheme.Colors.TextGold
	qtyVal.Text = "Owned: 0"
	qtyVal.ZIndex = 49
	qtyVal.Parent = header
	AnimeTheme.ApplyTextStroke(qtyVal, 1.6)
	inspQtyValueLabel = qtyVal

	-- Inspector Detail Cards
	local detailsList = Instance.new("Frame")
	detailsList.Position = UDim2.fromOffset(0, 94)
	detailsList.Size = UDim2.new(1, 0, 1, -94)
	detailsList.BackgroundTransparency = 1
	detailsList.ZIndex = 48
	detailsList.Parent = body

	local dLayout = Instance.new("UIListLayout")
	dLayout.FillDirection = Enum.FillDirection.Vertical
	dLayout.Padding = UDim.new(0, 6)
	dLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dLayout.Parent = detailsList

	inspDescLabel = addInfoBox(detailsList, 1, "DESCRIPTION", AnimeTheme.Colors.Divider, 74)
	inspObtainLabel = addInfoBox(detailsList, 2, "WHERE TO OBTAIN", AnimeTheme.Colors.Settings.Neon, 74)
	inspUsageLabel = addInfoBox(detailsList, 3, "USAGE HINT", AnimeTheme.Colors.Equipment.Neon, 74)

	setTab("All")
end

function InventoryModalUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function()
		if modalShell and modalShell.IsOpen() then
			refreshInventory()
		end
	end)
	UIComponents.OnBuffsChanged(function()
		if modalShell and modalShell.IsOpen() then
			refreshInventory()
		end
	end)

	-- Update active buff countdown labels cleanly once per second in-place
	task.spawn(function()
		while true do
			task.wait(1.0)
			if modalShell and modalShell.IsOpen() and #renderedCards > 0 then
				local expiredAny = false
				for _, card in ipairs(renderedCards) do
					if card.Meta.Source == "Buff" then
						local rem = computeBuffRemainingSec(card.Key)
						card.QtyLabel.Text = if rem > 0 then formatMMSS(rem) else "00:00"
						if rem <= 0 then
							expiredAny = true
						end
					end
				end
				if selectedItemKey and currentEntriesByKey[selectedItemKey] and currentEntriesByKey[selectedItemKey].Meta.Source == "Buff" then
					refreshInspector()
				end
				if expiredAny then
					refreshInventory()
				end
			end
		end
	end)
end

return InventoryModalUI
