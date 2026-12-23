--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)

type InventoryTabMode = "All" | "Materials" | "Forge" | "Buffs"

type QuickActionSpec = {
	Label: string,
	ModalId: string,
	Context: any?,
}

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
	QuickAction: QuickActionSpec?,
}

type DisplayEntry = {
	Key: string,
	Meta: ItemMeta,
	Count: number,
	BuffValue: number,
	RemainingSec: number,
	SortRank: number,
}

type PooledItemCard = {
	Key: string,
	RootBtn: TextButton,
	CardBg: Frame,
	CardStroke: UIStroke,
	SelectedOverlay: Frame,
	SelectedDot: Frame,
	IconImg: ImageLabel,
	BadgeLabel: TextLabel,
	QtyPill: Frame,
	QtyLabel: TextLabel,
	NameLabel: TextLabel,
	Meta: ItemMeta,
	IsSelected: boolean,
	IsHovered: boolean,
}

-- ============================================================================
-- DESIGN TOKENS (Aligned with roblox-ui: 4px spacing scale, 2 corner tiers,
-- >= 12pt readable type scale, restrained dark-surface hierarchy)
-- ============================================================================
local RADIUS_SM = UDim.new(0, 6)
local RADIUS_MD = UDim.new(0, 8)
local RADIUS_LG = UDim.new(0, 12)

local MOTION_FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local SURFACE_BASE = AnimeTheme.Colors.PanelBg
local SURFACE_ELEVATED = AnimeTheme.Colors.SlotBg
local SURFACE_INPUT = AnimeTheme.Colors.InputBg
local BORDER_SUBTLE = AnimeTheme.Colors.Divider
local ACCENT_INV = AnimeTheme.Colors.Inventory.Neon

local TAB_SPECS: { { Id: InventoryTabMode, ShortLabel: string, Width: number } } = {
	{ Id = "All", ShortLabel = "All", Width = 88 },
	{ Id = "Materials", ShortLabel = "Materials", Width = 128 },
	{ Id = "Forge", ShortLabel = "Forge", Width = 112 },
	{ Id = "Buffs", ShortLabel = "Buffs", Width = 104 },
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

local TRACKED_CURRENCY_KEYS: { string } = {
	"ExpEssence",
	"RaidTickets",
	"TrialShards",
	"RaidShards",
}

local ACTION_EQUIP: QuickActionSpec = { Label = "Open Equipment Bag", ModalId = "Units", Context = "Equipment" }
local ACTION_UNITS: QuickActionSpec = { Label = "Open Units", ModalId = "Units", Context = nil }
local ACTION_STORE: QuickActionSpec = { Label = "Open Store Boosts", ModalId = "Store", Context = nil }
local ACTION_TELEPORT: QuickActionSpec = { Label = "Open World Teleport", ModalId = "Teleport", Context = nil }

local CATALOG: { [string]: ItemMeta } = {
	CopperOre = {
		Key = "CopperOre",
		Name = "Copper Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "COMMON",
		AccentColor = GameConfig.Mining.Ores.CopperOre.Color,
		BgTint = Color3.fromHex("#1E1510"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.CopperOre.Color,
		Source = "Material",
		Description = "Warm metallic ore mined in Zone 1 veins.",
		ObtainHint = "Crystal Mine (Zone 1) & Equipment Salvage.",
		UsageHint = "Crafting Equipment at Blacksmith Forge and +0 to +2 Enhancing.",
		QuickAction = ACTION_EQUIP,
	},
	IronOre = {
		Key = "IronOre",
		Name = "Iron Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "UNCOMMON",
		AccentColor = GameConfig.Mining.Ores.IronOre.Color,
		BgTint = Color3.fromHex("#141922"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.IronOre.Color,
		Source = "Material",
		Description = "Dense refined iron ore mined across Cavern veins.",
		ObtainHint = "Crystal Mine (Zones 1-2) & Epic Equipment Salvage.",
		UsageHint = "Blacksmith Crafting, Potential Transfers, and +3 to +4 Enhancing.",
		QuickAction = ACTION_EQUIP,
	},
	MythrilOre = {
		Key = "MythrilOre",
		Name = "Mythril Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "RARE",
		AccentColor = GameConfig.Mining.Ores.MythrilOre.Color,
		BgTint = Color3.fromHex("#0D1B24"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.MythrilOre.Color,
		Source = "Material",
		Description = "Luminous cerulean ore imbued with arcane conductivity.",
		ObtainHint = "Crystal Mine (Zones 2-3) & Mythical Equipment Salvage.",
		UsageHint = "High-tier Potential Transfers and +5 to +6 Equipment Enhancing.",
		QuickAction = ACTION_EQUIP,
	},
	CelestialOre = {
		Key = "CelestialOre",
		Name = "Celestial Ore",
		Category = "Ore Material",
		Tab = "Materials",
		RarityTag = "MYTHICAL",
		AccentColor = GameConfig.Mining.Ores.CelestialOre.Color,
		BgTint = Color3.fromHex("#1B1024"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.CelestialOre.Color,
		Source = "Material",
		Description = "Transcendent cosmic ore forged in the deepest abyss.",
		ObtainHint = "Crystal Mine (Zones 3-4 Celestial Core Abyss).",
		UsageHint = "Legendary-to-Craft Potential Transfers & +7 to +10 Enhancing.",
		QuickAction = ACTION_EQUIP,
	},
	SaiyanCore = {
		Key = "SaiyanCore",
		Name = "Saiyan Core",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "LEGENDARY",
		AccentColor = Color3.fromHex("#FBBF24"),
		BgTint = Color3.fromHex("#1E170C"),
		ArtKey = "Skill",
		IconTint = Color3.fromHex("#FBBF24"),
		Source = "Material",
		Description = "Condensed ki reactor radiating fierce warrior energy.",
		ObtainHint = "Dragon Planet Boss (Frieza Final Form) & Golden Frieza Raid.",
		UsageHint = "Forging Equipment & evolving Dragon Ball / Stage-1 Units.",
		QuickAction = ACTION_UNITS,
	},
	HakiCrystal = {
		Key = "HakiCrystal",
		Name = "Haki Crystal",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "MYTHICAL",
		AccentColor = Color3.fromHex("#F472B6"),
		BgTint = Color3.fromHex("#20101B"),
		ArtKey = "Achieve_Eggs",
		IconTint = Color3.fromHex("#F472B6"),
		Source = "Material",
		Description = "Crystallized conqueror willpower pulsing with crimson aura.",
		ObtainHint = "Grand Seas Boss (Doflamingo Awakened) & Big Mom Soul Raid.",
		UsageHint = "Evolving One Piece Units & high-tier Evolution Altar awakenings.",
		QuickAction = ACTION_UNITS,
	},
	CursedFinger = {
		Key = "CursedFinger",
		Name = "Cursed Finger",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "SECRET",
		AccentColor = Color3.fromHex("#A855F7"),
		BgTint = Color3.fromHex("#181026"),
		ArtKey = "Index",
		IconTint = Color3.fromHex("#C084FC"),
		Source = "Material",
		Description = "Ancient special-grade relic sealed with cursed energy.",
		ObtainHint = "Cursed Tokyo Boss (Mahoraga) & Kenjaku Merger Raid.",
		UsageHint = "Final awakenings for Jujutsu Kaisen & Evo2 / Craft Units.",
		QuickAction = ACTION_UNITS,
	},
	IronHammer = {
		Key = "IronHammer",
		Name = "Iron Forge Hammer",
		Category = "Forge Hammer",
		Tab = "Forge",
		RarityTag = "RARE",
		AccentColor = Color3.fromHex("#38BDF8"),
		BgTint = Color3.fromHex("#0D1824"),
		ArtKey = "Equip_Armor",
		Source = "Material",
		Description = "Boosts Equipment Enhancement success rate by +10%.",
		ObtainHint = "Trial Shard Shop (40 Shards) & Daily Login / Promo Codes.",
		UsageHint = "Toggle on inside Blacksmith Forge before enhancing Gear.",
		QuickAction = ACTION_EQUIP,
	},
	MasterHammer = {
		Key = "MasterHammer",
		Name = "Master Forge Hammer",
		Category = "Forge Hammer",
		Tab = "Forge",
		RarityTag = "EPIC",
		AccentColor = Color3.fromHex("#C084FC"),
		BgTint = Color3.fromHex("#171124"),
		ArtKey = "Equip_Weapon",
		Source = "Material",
		Description = "Masterwork smithing hammer granting +22% Enhance success rate.",
		ObtainHint = "Trial Shard Shop (90 Shards) & Challenge Milestones.",
		UsageHint = "Apply inside Blacksmith Forge for difficult +5 to +9 rolls.",
		QuickAction = ACTION_EQUIP,
	},
	ProtectionHammer = {
		Key = "ProtectionHammer",
		Name = "Protection Hammer",
		Category = "Forge Hammer",
		Tab = "Forge",
		RarityTag = "MYTHICAL",
		AccentColor = Color3.fromHex("#FBBF24"),
		BgTint = Color3.fromHex("#1E170C"),
		ArtKey = "Equip_Necklace",
		Source = "Material",
		Description = "Prevents Equipment destruction & downgrade on failed Enhance rolls.",
		ObtainHint = "Trial Shop (120 Shards), Daily Day 7, or Store Pack.",
		UsageHint = "Activate inside Forge before attempting risky +5 to +10 upgrades.",
		QuickAction = ACTION_EQUIP,
	},
	BPlusResetVoucher = {
		Key = "BPlusResetVoucher",
		Name = "B+ Potential Voucher",
		Category = "Special Ticket",
		Tab = "Forge",
		RarityTag = "SECRET",
		AccentColor = Color3.fromHex("#FDE047"),
		BgTint = Color3.fromHex("#1E180B"),
		ArtKey = "Store_PotentialReset",
		Source = "Material",
		Description = "Guarantees B, A, or S Potential when rerolling a Unit (daily cap 5).",
		ObtainHint = "Store Events & Tester Kits.",
		UsageHint = "Select a Unit in Units, then open Store -> Potential Reset.",
		QuickAction = ACTION_UNITS,
	},
	ExpEssence = {
		Key = "ExpEssence",
		Name = "EXP Essence",
		Category = "Consumable",
		Tab = "Forge",
		RarityTag = "RARE",
		AccentColor = Color3.fromHex("#4ADE80"),
		BgTint = Color3.fromHex("#0D1D14"),
		ArtKey = "Stat_HP",
		Source = "Currency",
		Description = string.format(
			"Pure training essence worth %d Unit EXP per vial.",
			GameConfig.Gacha.FeedEssenceValue or 250
		),
		ObtainHint = "Trial Shop, Daily Login, Online Milestones & Codes.",
		UsageHint = "Open Units -> Select Unit -> Feed EXP to level up rapidly.",
		QuickAction = ACTION_UNITS,
	},
	RaidTickets = {
		Key = "RaidTickets",
		Name = "Raid Entry Ticket",
		Category = "Dungeon Key",
		Tab = "Forge",
		RarityTag = "EPIC",
		AccentColor = Color3.fromHex("#F87171"),
		BgTint = Color3.fromHex("#221012"),
		ArtKey = "Achieve_Raids",
		Source = "Currency",
		Description = "Grants 1 entry into any World Boss Co-op Raid.",
		ObtainHint = "Trial Shop (25 Shards) & Retention Rewards.",
		UsageHint = "Present at Lobby Raid Portal to battle Nightmare/Normal bosses.",
		QuickAction = ACTION_TELEPORT,
	},
	TrialShards = {
		Key = "TrialShards",
		Name = "Trial Shards",
		Category = "Arena Token",
		Tab = "Forge",
		RarityTag = "LEGENDARY",
		AccentColor = Color3.fromHex("#FB923C"),
		BgTint = Color3.fromHex("#1F130B"),
		ArtKey = "Achieve_Trial",
		Source = "Currency",
		Description = "Fiery shards forged from Infinite Trial Tower waves.",
		ObtainHint = "Clear waves inside Infinite Trial Tower.",
		UsageHint = "Spend in the Trial Portal Shop for Hammers, Tickets & EXP Essence.",
		QuickAction = ACTION_TELEPORT,
	},
	RaidShards = {
		Key = "RaidShards",
		Name = "Raid Shards",
		Category = "Arena Token",
		Tab = "Forge",
		RarityTag = "MYTHICAL",
		AccentColor = Color3.fromHex("#EC4899"),
		BgTint = Color3.fromHex("#210E1A"),
		ArtKey = "Stat_DMG",
		Source = "Currency",
		Description = "Precious shards dropped by defeated World Raid Bosses.",
		ObtainHint = "Defeat Golden Frieza, Big Mom Soul, or Kenjaku Merger in Raids.",
		UsageHint = "Exchange in Raid Shop & Secret Craft Unit recipes.",
		QuickAction = ACTION_TELEPORT,
	},
	LuckBuff = {
		Key = "LuckBuff",
		Name = "Luck Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Color3.fromHex("#4ADE80"),
		BgTint = Color3.fromHex("#0D1D14"),
		ArtKey = "Store_PotentialReset",
		Source = "Buff",
		Description = "Increases Gacha Mythical & Secret hatch luck while active.",
		ObtainHint = "Store -> Boosts (2x Luck Potion / Server Boost).",
		UsageHint = "Applies automatically whenever you hatch Egg Pedestals.",
		QuickAction = ACTION_STORE,
	},
	DamageBuff = {
		Key = "DamageBuff",
		Name = "Damage Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Color3.fromHex("#F97316"),
		BgTint = Color3.fromHex("#1F130B"),
		ArtKey = "Stat_DMG",
		Source = "Buff",
		Description = "Amplifies Active Squad & Commander click damage in battle.",
		ObtainHint = "Commander Overdrive (Rage Buff) or Store -> Boosts.",
		UsageHint = "Applies automatically to all world, Trial, and Raid combat.",
		QuickAction = ACTION_STORE,
	},
	SpeedBuff = {
		Key = "SpeedBuff",
		Name = "Speed Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Color3.fromHex("#38BDF8"),
		BgTint = Color3.fromHex("#0C1B28"),
		ArtKey = "Sprint",
		Source = "Buff",
		Description = "Accelerates Active Squad attack cadence and movement speed.",
		ObtainHint = "Commander Overdrive (Rage Buff skill) or timed event boosts.",
		UsageHint = "Applies automatically during world farming, Trial, and Raids.",
		QuickAction = ACTION_STORE,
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

local searchBoxRef: TextBox? = nil
local searchClearBtn: TextButton? = nil
local gridScroll: ScrollingFrame? = nil
local emptyStateFrame: Frame? = nil
local emptyTitleLabel: TextLabel? = nil
local emptySubLabel: TextLabel? = nil
local emptyActionBtn: AnimeTheme.JuicyBtnHandle? = nil
local footerSummaryLabel: TextLabel? = nil

-- Persistent card pool by item key (zero DOM churn across search/tab/reopen)
local cardPoolByKey: { [string]: PooledItemCard } = {}
local visibleCards: { PooledItemCard } = {}
local currentEntriesByKey: { [string]: DisplayEntry } = {}

-- Right Inspector Refs
local inspEmptyLabel: TextLabel? = nil
local inspBody: Frame? = nil
local inspIconBox: Frame? = nil
local inspIconStroke: UIStroke? = nil
local inspIconImg: ImageLabel? = nil
local inspNameLabel: TextLabel? = nil
local inspCatPill: TextLabel? = nil
local inspRarBox: Frame? = nil
local inspRarStroke: UIStroke? = nil
local inspRarPill: TextLabel? = nil
local inspQtyValueLabel: TextLabel? = nil
local inspDescLabel: TextLabel? = nil
local inspObtainLabel: TextLabel? = nil
local inspUsageLabel: TextLabel? = nil
local inspQuickActionBtn: AnimeTheme.JuicyBtnHandle? = nil
local currentQuickAction: QuickActionSpec? = nil

-- On-demand buff ticker (only active while modal is open AND buffs > 0)
local buffTickerThread: thread? = nil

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
		AccentColor = if isBuff then AnimeTheme.Colors.Settings.Neon else ACCENT_INV,
		BgTint = if isBuff then AnimeTheme.Colors.Settings.TintBg else AnimeTheme.Colors.Inventory.TintBg,
		ArtKey = if isBuff then "Skill" else "Nav_Inventory",
		Source = if isBuff then "Buff" else "Material",
		Description = if isBuff
			then "Active temporary squad combat or summon blessing."
			else "Collected adventurer inventory material.",
		ObtainHint = "Earned from World Bosses, Mining, Achievements, or Store.",
		UsageHint = "Used at Lobby Forge, Evolution Altar, or Summoning.",
		QuickAction = if isBuff then ACTION_STORE else ACTION_EQUIP,
	}
end

local function computeRemainingFromSnapshot(
	buffKey: string,
	durs: { [string]: number },
	syncedAt: number,
	nowClock: number
): number
	local base = durs[buffKey]
	if type(base) ~= "number" or base <= 0 then
		return 0
	end
	local elapsed = math.max(0, nowClock - syncedAt)
	return math.max(0, base - elapsed)
end

local function collectAllOwnedEntries(
	profile: Types.PlayerProfileData?
): ({ DisplayEntry }, { [InventoryTabMode]: number }, number)
	local allEntries: { DisplayEntry } = {}
	local tabCounts: { [InventoryTabMode]: number } = {
		All = 0,
		Materials = 0,
		Forge = 0,
		Buffs = 0,
	}
	local rank = 0

	local function pushEntry(meta: ItemMeta, count: number, buffValue: number, remSec: number)
		rank += 1
		tabCounts.All += 1
		tabCounts[meta.Tab] += 1
		table.insert(allEntries, {
			Key = meta.Key,
			Meta = meta,
			Count = count,
			BuffValue = buffValue,
			RemainingSec = remSec,
			SortRank = rank,
		})
	end

	local nonBuffStacks = 0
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
					nonBuffStacks += 1
					pushEntry(meta, count, 0, 0)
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
			nonBuffStacks += 1
			pushEntry(makeFallbackMeta(matKey, false), math.floor(mats[matKey]), 0, 0)
		end
	end

	local buffs, durs, syncedAt = UIComponents.GetActiveBuffs()
	local nowClock = os.clock()
	local buffKeys: { string } = {}
	for k, v in pairs(buffs) do
		if type(v) == "number" and v > 0 then
			table.insert(buffKeys, k)
		end
	end
	table.sort(buffKeys)
	for _, bKey in ipairs(buffKeys) do
		local val = buffs[bKey]
		local remSec = computeRemainingFromSnapshot(bKey, durs, syncedAt, nowClock)
		local meta = CATALOG[bKey] or makeFallbackMeta(bKey, true)
		pushEntry(meta, math.floor(val * 100 + 0.5), val, remSec)
	end

	return allEntries, tabCounts, nonBuffStacks
end

local function filterEntries(allEntries: { DisplayEntry }): { DisplayEntry }
	local out: { DisplayEntry } = {}
	local lowerQuery = string.lower(string.gsub(searchQuery, "^%s*(.-)%s*$", "%1"))

	for _, entry in ipairs(allEntries) do
		local meta = entry.Meta
		if activeTab ~= "All" and meta.Tab ~= activeTab then
			continue
		end
		if lowerQuery ~= "" then
			local nMatch = string.find(string.lower(meta.Name), lowerQuery, 1, true) ~= nil
			local kMatch = string.find(string.lower(meta.Key), lowerQuery, 1, true) ~= nil
			local cMatch = string.find(string.lower(meta.Category), lowerQuery, 1, true) ~= nil
			local rMatch = string.find(string.lower(meta.RarityTag), lowerQuery, 1, true) ~= nil
			if not (nMatch or kMatch or cMatch or rMatch) then
				continue
			end
		end
		table.insert(out, entry)
	end

	return out
end

local function applyCardVisualState(card: PooledItemCard)
	local targetColor: Color3
	local targetThickness: number
	local targetTransparency: number

	if card.IsSelected then
		targetColor = Color3.new(1, 1, 1)
		targetThickness = 2.2
		targetTransparency = 0
	elseif card.IsHovered then
		targetColor = card.Meta.AccentColor:Lerp(Color3.new(1, 1, 1), 0.35)
		targetThickness = 1.8
		targetTransparency = 0.05
	else
		targetColor = card.Meta.AccentColor
		targetThickness = 1.4
		targetTransparency = 0.28
	end

	card.SelectedOverlay.Visible = card.IsSelected
	card.SelectedDot.Visible = card.IsSelected
	TweenService:Create(card.CardStroke, MOTION_FAST, {
		Color = targetColor,
		Thickness = targetThickness,
		Transparency = targetTransparency,
	}):Play()
end

local function updateSelectionHighlights()
	for _, card in ipairs(visibleCards) do
		local nextSelected = (selectedItemKey ~= nil and card.Key == selectedItemKey)
		if card.IsSelected ~= nextSelected then
			card.IsSelected = nextSelected
			applyCardVisualState(card)
		end
	end
end

local function formatCardQuantityText(entry: DisplayEntry, durs: { [string]: number }, syncedAt: number, nowClock: number): string
	if entry.Meta.Source == "Buff" then
		local rem = computeRemainingFromSnapshot(entry.Key, durs, syncedAt, nowClock)
		if rem > 0 then
			return formatMMSS(rem)
		end
		return "+" .. tostring(entry.Count) .. "%"
	end
	return "x" .. AnimeTheme.FormatCompact(entry.Count)
end

local function refreshInspector()
	local entry = if selectedItemKey then currentEntriesByKey[selectedItemKey] else nil
	if not entry then
		if inspEmptyLabel then
			inspEmptyLabel.Visible = true
		end
		if inspBody then
			inspBody.Visible = false
		end
		return
	end

	if inspEmptyLabel then
		inspEmptyLabel.Visible = false
	end
	if inspBody then
		inspBody.Visible = true
	end

	local meta = entry.Meta
	if inspIconBox then
		inspIconBox.BackgroundColor3 = meta.BgTint
	end
	if inspIconStroke then
		inspIconStroke.Color = meta.AccentColor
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
	if inspRarBox then
		inspRarBox.BackgroundColor3 = meta.BgTint
	end
	if inspRarStroke then
		inspRarStroke.Color = meta.AccentColor
	end
	if inspQtyValueLabel then
		if meta.Source == "Buff" then
			local _, durs, syncedAt = UIComponents.GetActiveBuffs()
			local pct = math.floor(entry.BuffValue * 100 + 0.5)
			local rem = computeRemainingFromSnapshot(entry.Key, durs, syncedAt, os.clock())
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

	currentQuickAction = meta.QuickAction
	if inspQuickActionBtn then
		if meta.QuickAction then
			inspQuickActionBtn.Button.Visible = true
			inspQuickActionBtn.Label.Text = meta.QuickAction.Label
		else
			inspQuickActionBtn.Button.Visible = false
		end
	end
end

local function getOrCreateCard(grid: ScrollingFrame, entry: DisplayEntry): PooledItemCard
	local existing = cardPoolByKey[entry.Key]
	if existing and existing.RootBtn.Parent == grid then
		return existing
	end

	local meta = entry.Meta

	local btn = Instance.new("TextButton")
	btn.Name = "ItemCard_" .. entry.Key
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.Selectable = true
	btn.ZIndex = 48
	btn.Parent = grid

	local cardBg = Instance.new("Frame")
	cardBg.Name = "CardSurface"
	cardBg.Size = UDim2.fromScale(1, 1)
	cardBg.BackgroundColor3 = meta.BgTint
	cardBg.BackgroundTransparency = 0.08
	cardBg.BorderSizePixel = 0
	cardBg.ClipsDescendants = true
	cardBg.ZIndex = 48
	cardBg.Parent = btn
	AnimeTheme.AddCorner(cardBg, RADIUS_MD)

	local stroke = Instance.new("UIStroke")
	stroke.Name = "RarityStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = meta.AccentColor
	stroke.Thickness = 1.4
	stroke.Transparency = 0.28
	stroke.Parent = cardBg

	local selectedOverlay = Instance.new("Frame")
	selectedOverlay.Name = "SelectedTint"
	selectedOverlay.Size = UDim2.fromScale(1, 1)
	selectedOverlay.BackgroundColor3 = Color3.new(1, 1, 1)
	selectedOverlay.BackgroundTransparency = 0.92
	selectedOverlay.BorderSizePixel = 0
	selectedOverlay.Visible = false
	selectedOverlay.ZIndex = 49
	selectedOverlay.Parent = cardBg

	-- Top Rarity Label (left) + Selected Dot (right)
	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Name = "BadgeLabel"
	badgeLbl.Position = UDim2.fromOffset(8, 6)
	badgeLbl.Size = UDim2.new(1, -24, 0, 14)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = Enum.Font.GothamBold
	badgeLbl.TextSize = 10
	badgeLbl.TextScaled = true
	badgeLbl.TextXAlignment = Enum.TextXAlignment.Left
	badgeLbl.TextColor3 = meta.AccentColor
	badgeLbl.Text = meta.RarityTag
	badgeLbl.TextTruncate = Enum.TextTruncate.AtEnd
	badgeLbl.ZIndex = 52
	badgeLbl.Parent = cardBg
	AnimeTheme.ApplyTextConstraint(badgeLbl, 9, 11)

	local selDot = Instance.new("Frame")
	selDot.Name = "SelectedDot"
	selDot.AnchorPoint = Vector2.new(1, 0)
	selDot.Position = UDim2.new(1, -7, 0, 7)
	selDot.Size = UDim2.fromOffset(8, 8)
	selDot.BackgroundColor3 = Color3.new(1, 1, 1)
	selDot.BorderSizePixel = 0
	selDot.Visible = false
	selDot.ZIndex = 53
	selDot.Parent = cardBg
	AnimeTheme.AddCorner(selDot, UDim.new(1, 0))

	-- Centered Item Art (non-overlapping middle zone)
	local icon = AnimeIcons.CreateImage(cardBg, meta.ArtKey, {
		Name = "ItemIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.44, 0),
		Size = UDim2.fromOffset(44, 44),
		Tint = meta.IconTint or Color3.new(1, 1, 1),
		DropShadow = false,
		ZIndex = 50,
	})
	icon.ScaleType = Enum.ScaleType.Fit

	-- Bottom Quantity Pill (clean contrast over dark surface, never colliding with art)
	local qtyPill = Instance.new("Frame")
	qtyPill.Name = "QtyPill"
	qtyPill.AnchorPoint = Vector2.new(1, 1)
	qtyPill.Position = UDim2.new(1, -6, 1, -24)
	qtyPill.Size = UDim2.fromOffset(52, 18)
	qtyPill.AutomaticSize = Enum.AutomaticSize.X
	qtyPill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	qtyPill.BackgroundTransparency = 0.22
	qtyPill.BorderSizePixel = 0
	qtyPill.ZIndex = 52
	qtyPill.Parent = cardBg
	AnimeTheme.AddCorner(qtyPill, RADIUS_SM)

	local qtyPad = Instance.new("UIPadding")
	qtyPad.PaddingLeft = UDim.new(0, 6)
	qtyPad.PaddingRight = UDim.new(0, 6)
	qtyPad.Parent = qtyPill

	local qtyLbl = Instance.new("TextLabel")
	qtyLbl.Name = "QtyLabel"
	qtyLbl.Size = UDim2.fromScale(0, 1)
	qtyLbl.AutomaticSize = Enum.AutomaticSize.X
	qtyLbl.BackgroundTransparency = 1
	qtyLbl.Font = Enum.Font.FredokaOne
	qtyLbl.TextSize = 12
	qtyLbl.TextXAlignment = Enum.TextXAlignment.Right
	qtyLbl.TextColor3 = if meta.Source == "Buff" then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextGold
	qtyLbl.Text = "x0"
	qtyLbl.ZIndex = 53
	qtyLbl.Parent = qtyPill

	-- Bottom Name Bar (clean 12pt readable label)
	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.AnchorPoint = Vector2.new(0, 1)
	nameLbl.Position = UDim2.new(0, 6, 1, -5)
	nameLbl.Size = UDim2.new(1, -12, 0, 16)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 12
	nameLbl.TextXAlignment = Enum.TextXAlignment.Center
	nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	nameLbl.Text = meta.Name
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.ZIndex = 52
	nameLbl.Parent = cardBg

	local cardScale = Instance.new("UIScale")
	cardScale.Name = "HoverScale"
	cardScale.Scale = 1
	cardScale.Parent = cardBg

	local handle: PooledItemCard = {
		Key = entry.Key,
		RootBtn = btn,
		CardBg = cardBg,
		CardStroke = stroke,
		SelectedOverlay = selectedOverlay,
		SelectedDot = selDot,
		IconImg = icon,
		BadgeLabel = badgeLbl,
		QtyPill = qtyPill,
		QtyLabel = qtyLbl,
		NameLabel = nameLbl,
		Meta = meta,
		IsSelected = false,
		IsHovered = false,
	}

	btn.MouseEnter:Connect(function()
		handle.IsHovered = true
		applyCardVisualState(handle)
		TweenService:Create(cardScale, MOTION_FAST, { Scale = 1.03 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		handle.IsHovered = false
		applyCardVisualState(handle)
		TweenService:Create(cardScale, MOTION_FAST, { Scale = 1.0 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(cardScale, MOTION_FAST, { Scale = 0.96 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(cardScale, MOTION_FAST, { Scale = if handle.IsHovered then 1.03 else 1.0 }):Play()
	end)
	btn.SelectionGained:Connect(function()
		handle.IsHovered = true
		applyCardVisualState(handle)
	end)
	btn.SelectionLost:Connect(function()
		handle.IsHovered = false
		applyCardVisualState(handle)
	end)

	-- Activated supports mouse click, touch tap, and gamepad A uniformly
	btn.Activated:Connect(function()
		playSFX("Button")
		selectedItemKey = entry.Key
		updateSelectionHighlights()
		refreshInspector()
	end)

	cardPoolByKey[entry.Key] = handle
	return handle
end

local refreshInventory: () -> ()

local function stopBuffTicker()
	if buffTickerThread then
		task.cancel(buffTickerThread)
		buffTickerThread = nil
	end
end

local function ensureBuffTicker(hasActiveBuffs: boolean)
	if not hasActiveBuffs or not modalShell or not modalShell.IsOpen() then
		stopBuffTicker()
		return
	end
	if buffTickerThread then
		return
	end
	buffTickerThread = task.spawn(function()
		while modalShell and modalShell.IsOpen() do
			task.wait(1.0)
			local _, durs, syncedAt = UIComponents.GetActiveBuffs()
			local nowClock = os.clock()
			local expiredAny = false
			local buffCount = 0

			for _, card in ipairs(visibleCards) do
				if card.Meta.Source == "Buff" then
					buffCount += 1
					local rem = computeRemainingFromSnapshot(card.Key, durs, syncedAt, nowClock)
					card.QtyLabel.Text = if rem > 0 then formatMMSS(rem) else "00:00"
					if rem <= 0 then
						expiredAny = true
					end
				end
			end

			if
				selectedItemKey
				and currentEntriesByKey[selectedItemKey]
				and currentEntriesByKey[selectedItemKey].Meta.Source == "Buff"
			then
				refreshInspector()
			end

			if expiredAny then
				refreshInventory()
			elseif buffCount == 0 then
				-- Check if any buff exists in another tab before shutting down ticker
				local allBuffs = UIComponents.GetActiveBuffs()
				local anyActive = false
				for _, v in pairs(allBuffs) do
					if type(v) == "number" and v > 0 then
						anyActive = true
						break
					end
				end
				if not anyActive then
					buffTickerThread = nil
					return
				end
			end
		end
		buffTickerThread = nil
	end)
end

refreshInventory = function()
	local profile = UIComponents.GetProfile()
	local allEntries, tabCounts, nonBuffStacks = collectAllOwnedEntries(profile)

	-- Update Tab labels with live item counts
	for _, spec in ipairs(TAB_SPECS) do
		local handle = tabHandles[spec.Id]
		if handle then
			local count = tabCounts[spec.Id] or 0
			handle.Label.Text = string.format("%s (%d)", spec.ShortLabel, count)
		end
	end

	-- Update Footer Summary
	if footerSummaryLabel then
		local eqCount = 0
		if profile and profile.Equipments then
			for _ in pairs(profile.Equipments) do
				eqCount += 1
			end
		end
		footerSummaryLabel.Text = string.format("Owned Stacks: %d  |  Gear: %d/100", nonBuffStacks, eqCount)
	end

	local grid = gridScroll
	if not grid or not modalShell or not modalShell.IsOpen() then
		stopBuffTicker()
		return
	end

	local entries = filterEntries(allEntries)
	local newMap: { [string]: DisplayEntry } = {}
	for _, e in ipairs(entries) do
		newMap[e.Key] = e
	end
	currentEntriesByKey = newMap

	if (not selectedItemKey or not newMap[selectedItemKey]) and #entries > 0 then
		selectedItemKey = entries[1].Key
	elseif #entries == 0 then
		selectedItemKey = nil
	end

	-- Update Clear Search button visibility
	if searchClearBtn then
		searchClearBtn.Visible = (searchQuery ~= "")
	end

	-- Update Empty State (cleanly bounded inside grid area, with contextual CTA)
	local isEmpty = (#entries == 0)
	if emptyStateFrame then
		emptyStateFrame.Visible = isEmpty
	end
	if isEmpty and emptyTitleLabel and emptySubLabel and emptyActionBtn then
		if searchQuery ~= "" then
			emptyTitleLabel.Text = "No matching items"
			emptySubLabel.Text = string.format('No items match "%s" in %s.', searchQuery, activeTab)
			emptyActionBtn.Label.Text = "Clear Search"
			emptyActionBtn.Button.Visible = true
		elseif activeTab == "Buffs" then
			emptyTitleLabel.Text = "No Active Buffs"
			emptySubLabel.Text = "Activate Luck, Damage, or Speed boosts from the Store or Commander Overdrive."
			emptyActionBtn.Label.Text = "Open Store Boosts"
			emptyActionBtn.Button.Visible = true
		else
			emptyTitleLabel.Text = "No Items Yet"
			emptySubLabel.Text = "Mine ores, defeat World Bosses, or clear Infinite Trial waves to collect materials."
			emptyActionBtn.Button.Visible = (activeTab ~= "All")
			emptyActionBtn.Label.Text = "Show All Items"
		end
	end

	-- Pool-based update: zero Destroy()/Instance.new() churn when switching tabs or typing search!
	local _, durs, syncedAt = UIComponents.GetActiveBuffs()
	local nowClock = os.clock()
	local visibleSet: { [string]: boolean } = {}
	table.clear(visibleCards)

	for i, entry in ipairs(entries) do
		local card = getOrCreateCard(grid, entry)
		card.Meta = entry.Meta
		card.RootBtn.Visible = true
		card.RootBtn.LayoutOrder = i
		card.QtyLabel.Text = formatCardQuantityText(entry, durs, syncedAt, nowClock)
		card.BadgeLabel.Text = entry.Meta.RarityTag
		card.IsSelected = (entry.Key == selectedItemKey)
		applyCardVisualState(card)

		visibleSet[entry.Key] = true
		table.insert(visibleCards, card)
	end

	-- Hide pooled cards not in current filter
	for key, card in pairs(cardPoolByKey) do
		if not visibleSet[key] then
			card.RootBtn.Visible = false
			card.IsSelected = false
			card.IsHovered = false
		end
	end

	refreshInspector()
	ensureBuffTicker((tabCounts.Buffs or 0) > 0)
end

local function setTab(tab: InventoryTabMode)
	activeTab = tab
	for key, handle in pairs(tabHandles) do
		handle.SetActive(key == tab)
	end
	refreshInventory()
end

local function addInspectorSection(parent: Instance, layoutOrder: number, title: string, accent: Color3): TextLabel
	local section = Instance.new("Frame")
	section.Name = "Section_" .. tostring(layoutOrder)
	section.LayoutOrder = layoutOrder
	section.Size = UDim2.new(1, 0, 0, 0)
	section.AutomaticSize = Enum.AutomaticSize.Y
	section.BackgroundColor3 = SURFACE_ELEVATED
	section.BackgroundTransparency = 0.12
	section.BorderSizePixel = 0
	section.ZIndex = 48
	section.Parent = parent
	AnimeTheme.AddCorner(section, RADIUS_MD)

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = BORDER_SUBTLE
	stroke.Thickness = 1
	stroke.Transparency = 0.2
	stroke.Parent = section

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = section

	local vList = Instance.new("UIListLayout")
	vList.FillDirection = Enum.FillDirection.Vertical
	vList.Padding = UDim.new(0, 4)
	vList.SortOrder = Enum.SortOrder.LayoutOrder
	vList.Parent = section

	local hdr = Instance.new("TextLabel")
	hdr.Name = "Header"
	hdr.LayoutOrder = 1
	hdr.Size = UDim2.new(1, 0, 0, 14)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.GothamBold
	hdr.TextSize = 11
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.TextColor3 = accent
	hdr.Text = title
	hdr.ZIndex = 50
	hdr.Parent = section

	local val = Instance.new("TextLabel")
	val.Name = "Body"
	val.LayoutOrder = 2
	val.Size = UDim2.new(1, 0, 0, 0)
	val.AutomaticSize = Enum.AutomaticSize.Y
	val.BackgroundTransparency = 1
	val.Font = Enum.Font.GothamMedium
	val.TextSize = 13
	val.LineHeight = 1.15
	val.TextWrapped = true
	val.TextXAlignment = Enum.TextXAlignment.Left
	val.TextYAlignment = Enum.TextYAlignment.Top
	val.TextColor3 = AnimeTheme.Colors.TextPrimary
	val.Text = "--"
	val.ZIndex = 50
	val.Parent = section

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
		Size = UDim2.fromOffset(880, 520),
		OnOpened = function()
			refreshInventory()
		end,
		OnClosed = function()
			-- Keep card pool cached for instant 0-allocation reopen; stop background ticker cleanly
			stopBuffTicker()
		end,
	})
	modalShell = shell

	-- TopBar Category Tabs (32px height, 8px spacing scale, live counts)
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 8)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	for idx, spec in ipairs(TAB_SPECS) do
		local handle = AnimeTheme.CreatePillTab(
			shell.TopBarSlot,
			spec.ShortLabel,
			UDim2.fromOffset(spec.Width, 32),
			ACCENT_INV,
			function()
				playSFX("Button")
				setTab(spec.Id)
			end
		)
		handle.Button.LayoutOrder = idx
		handle.Button.Selectable = true
		handle.Label.TextScaled = true
		AnimeTheme.ApplyTextConstraint(handle.Label, 10, 13)
		tabHandles[spec.Id] = handle
	end

	-- Left Column (58%): Search Bar + Pooled Item Grid + Footer
	local leftCol = Instance.new("Frame")
	leftCol.Name = "LeftGridPanel"
	leftCol.Size = UDim2.new(0.58, -6, 1, 0)
	leftCol.Position = UDim2.fromOffset(0, 0)
	leftCol.BackgroundColor3 = SURFACE_BASE
	leftCol.BackgroundTransparency = 0.12
	leftCol.BorderSizePixel = 0
	leftCol.ZIndex = 46
	leftCol.Parent = shell.ContentArea
	AnimeTheme.AddCorner(leftCol, RADIUS_LG)
	AnimeTheme.AddGlassStroke(leftCol, BORDER_SUBTLE, 1.2, 0.25)

	-- Search Input Row (36px touch-friendly height + Clear Button)
	local searchRow = Instance.new("Frame")
	searchRow.Name = "SearchBar"
	searchRow.Position = UDim2.fromOffset(12, 12)
	searchRow.Size = UDim2.new(1, -24, 0, 36)
	searchRow.BackgroundColor3 = SURFACE_INPUT
	searchRow.BackgroundTransparency = 0.06
	searchRow.BorderSizePixel = 0
	searchRow.ZIndex = 48
	searchRow.Parent = leftCol
	AnimeTheme.AddCorner(searchRow, RADIUS_MD)
	local searchStroke = AnimeTheme.AddGlassStroke(searchRow, BORDER_SUBTLE, 1.2, 0.25)

	AnimeIcons.CreateImage(searchRow, "Icon_SearchGlass", {
		Name = "SearchGlassAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Tint = AnimeTheme.Colors.TextMuted,
		ZIndex = 50,
	})

	local sb = Instance.new("TextBox")
	sb.Name = "InventorySearchBox"
	sb.Position = UDim2.fromOffset(34, 0)
	sb.Size = UDim2.new(1, -72, 1, 0)
	sb.BackgroundTransparency = 1
	sb.Font = Enum.Font.GothamMedium
	sb.TextSize = 13
	sb.TextXAlignment = Enum.TextXAlignment.Left
	sb.TextColor3 = AnimeTheme.Colors.TextPrimary
	sb.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	sb.PlaceholderText = "Search ores, cores, hammers, tokens..."
	sb.Text = ""
	sb.ClearTextOnFocus = false
	sb.ZIndex = 50
	sb.Parent = searchRow
	searchBoxRef = sb

	sb.Focused:Connect(function()
		TweenService:Create(searchStroke, MOTION_FAST, { Color = ACCENT_INV, Transparency = 0.1 }):Play()
	end)
	sb.FocusLost:Connect(function()
		TweenService:Create(searchStroke, MOTION_FAST, { Color = BORDER_SUBTLE, Transparency = 0.25 }):Play()
	end)
	sb:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = sb.Text
		refreshInventory()
	end)

	local clearBtn = Instance.new("TextButton")
	clearBtn.Name = "ClearSearchBtn"
	clearBtn.AnchorPoint = Vector2.new(1, 0.5)
	clearBtn.Position = UDim2.new(1, -6, 0.5, 0)
	clearBtn.Size = UDim2.fromOffset(26, 26)
	clearBtn.BackgroundColor3 = SURFACE_ELEVATED
	clearBtn.BackgroundTransparency = 0.1
	clearBtn.BorderSizePixel = 0
	clearBtn.Font = Enum.Font.GothamBold
	clearBtn.TextSize = 13
	clearBtn.TextColor3 = AnimeTheme.Colors.TextSecondary
	clearBtn.Text = "X"
	clearBtn.AutoButtonColor = false
	clearBtn.Visible = false
	clearBtn.ZIndex = 52
	clearBtn.Parent = searchRow
	AnimeTheme.AddCorner(clearBtn, RADIUS_SM)
	searchClearBtn = clearBtn

	clearBtn.Activated:Connect(function()
		playSFX("Button")
		searchQuery = ""
		if searchBoxRef then
			searchBoxRef.Text = ""
		end
		refreshInventory()
	end)

	-- Grid Viewport Container (bounds both ScrollingFrame and EmptyState cleanly)
	local gridViewport = Instance.new("Frame")
	gridViewport.Name = "GridViewport"
	gridViewport.Position = UDim2.fromOffset(12, 56)
	gridViewport.Size = UDim2.new(1, -24, 1, -112)
	gridViewport.BackgroundTransparency = 1
	gridViewport.ClipsDescendants = true
	gridViewport.ZIndex = 47
	gridViewport.Parent = leftCol

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "InventoryGrid"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 47
	scroll.Parent = gridViewport
	AnimeTheme.StyleScrollingFrame(scroll)
	scroll.ScrollBarImageColor3 = AnimeTheme.Colors.TextMuted
	scroll.ScrollBarImageTransparency = 0.55
	scroll.ScrollBarThickness = 4
	gridScroll = scroll

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(104, 112)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 4)
	gridPad.PaddingLeft = UDim.new(0, 4)
	gridPad.PaddingRight = UDim.new(0, 8)
	gridPad.PaddingBottom = UDim.new(0, 8)
	gridPad.Parent = scroll

	-- Guided Empty State (bounded strictly inside gridViewport — never overlaps search/footer)
	local emptyFrame = Instance.new("Frame")
	emptyFrame.Name = "EmptyState"
	emptyFrame.Size = UDim2.fromScale(1, 1)
	emptyFrame.BackgroundTransparency = 1
	emptyFrame.Visible = false
	emptyFrame.ZIndex = 49
	emptyFrame.Parent = gridViewport
	emptyStateFrame = emptyFrame

	local emptyInner = Instance.new("Frame")
	emptyInner.AnchorPoint = Vector2.new(0.5, 0.5)
	emptyInner.Position = UDim2.fromScale(0.5, 0.5)
	emptyInner.Size = UDim2.new(0.84, 0, 0, 0)
	emptyInner.AutomaticSize = Enum.AutomaticSize.Y
	emptyInner.BackgroundTransparency = 1
	emptyInner.ZIndex = 50
	emptyInner.Parent = emptyFrame

	local emptyList = Instance.new("UIListLayout")
	emptyList.FillDirection = Enum.FillDirection.Vertical
	emptyList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	emptyList.Padding = UDim.new(0, 8)
	emptyList.SortOrder = Enum.SortOrder.LayoutOrder
	emptyList.Parent = emptyInner

	local eTitle = Instance.new("TextLabel")
	eTitle.LayoutOrder = 1
	eTitle.Size = UDim2.new(1, 0, 0, 22)
	eTitle.BackgroundTransparency = 1
	eTitle.Font = Enum.Font.FredokaOne
	eTitle.TextSize = 18
	eTitle.TextColor3 = AnimeTheme.Colors.TextPrimary
	eTitle.Text = "No Items Found"
	eTitle.ZIndex = 50
	eTitle.Parent = emptyInner
	emptyTitleLabel = eTitle

	local eSub = Instance.new("TextLabel")
	eSub.LayoutOrder = 2
	eSub.Size = UDim2.new(1, 0, 0, 0)
	eSub.AutomaticSize = Enum.AutomaticSize.Y
	eSub.BackgroundTransparency = 1
	eSub.Font = Enum.Font.GothamMedium
	eSub.TextSize = 13
	eSub.TextWrapped = true
	eSub.TextColor3 = AnimeTheme.Colors.TextSecondary
	eSub.Text = ""
	eSub.ZIndex = 50
	eSub.Parent = emptyInner
	emptySubLabel = eSub

	local eAction = AnimeTheme.CreateJuicyButtonHandle({
		Parent = emptyInner,
		Name = "EmptyStateCTA",
		Size = UDim2.fromOffset(168, 36),
		Text = "Clear Search",
		TextSize = 13,
		LightColor = AnimeTheme.Colors.ActionCyan.Light,
		DarkColor = AnimeTheme.Colors.ActionCyan.Dark,
		ZIndex = 51,
		OnClick = function()
			playSFX("Button")
			if searchQuery ~= "" then
				searchQuery = ""
				if searchBoxRef then
					searchBoxRef.Text = ""
				end
				refreshInventory()
			elseif activeTab == "Buffs" then
				UIComponents.OpenModal("Store")
			else
				setTab("All")
			end
		end,
	})
	eAction.Button.LayoutOrder = 3
	emptyActionBtn = eAction

	-- Footer Bar (36px touch-friendly height, strict 12px outer padding)
	local footer = Instance.new("Frame")
	footer.Name = "InventoryFooter"
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 12, 1, -12)
	footer.Size = UDim2.new(1, -24, 0, 36)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 48
	footer.Parent = leftCol

	local sumCard = Instance.new("Frame")
	sumCard.Name = "SummaryBar"
	sumCard.Size = UDim2.new(1, -184, 1, 0)
	sumCard.BackgroundColor3 = SURFACE_ELEVATED
	sumCard.BackgroundTransparency = 0.12
	sumCard.BorderSizePixel = 0
	sumCard.ZIndex = 48
	sumCard.Parent = footer
	AnimeTheme.AddCorner(sumCard, RADIUS_MD)
	AnimeTheme.AddGlassStroke(sumCard, BORDER_SUBTLE, 1, 0.25)

	local sumLbl = Instance.new("TextLabel")
	sumLbl.Position = UDim2.fromOffset(12, 0)
	sumLbl.Size = UDim2.new(1, -24, 1, 0)
	sumLbl.BackgroundTransparency = 1
	sumLbl.Font = Enum.Font.GothamBold
	sumLbl.TextSize = 12
	sumLbl.TextScaled = true
	sumLbl.TextXAlignment = Enum.TextXAlignment.Left
	sumLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	sumLbl.Text = "Owned Stacks: 0  |  Gear: 0/100"
	sumLbl.ZIndex = 50
	sumLbl.Parent = sumCard
	AnimeTheme.ApplyTextConstraint(sumLbl, 10, 13)
	footerSummaryLabel = sumLbl

	local eqBagBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = footer,
		Name = "OpenEquipmentBagBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(176, 36),
		Text = "Equipment Bag",
		TextSize = 13,
		LightColor = AnimeTheme.Colors.ActionCyan.Light,
		DarkColor = AnimeTheme.Colors.ActionCyan.Dark,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			UIComponents.OpenModal("Units", "Equipment")
		end,
	})
	eqBagBtn.Label.TextScaled = true
	AnimeTheme.ApplyTextConstraint(eqBagBtn.Label, 11, 14)

	-- Right Column (42%): Clean Layered Item Detail Inspector
	local rightCol = Instance.new("Frame")
	rightCol.Name = "RightInspectorPanel"
	rightCol.Size = UDim2.new(0.42, -6, 1, 0)
	rightCol.Position = UDim2.new(0.58, 6, 0, 0)
	rightCol.BackgroundColor3 = SURFACE_BASE
	rightCol.BackgroundTransparency = 0.12
	rightCol.BorderSizePixel = 0
	rightCol.ZIndex = 46
	rightCol.Parent = shell.ContentArea
	AnimeTheme.AddCorner(rightCol, RADIUS_LG)
	AnimeTheme.AddGlassStroke(rightCol, ACCENT_INV, 1.4, 0.35)

	local iEmpty = Instance.new("TextLabel")
	iEmpty.Size = UDim2.new(1, -32, 1, -32)
	iEmpty.Position = UDim2.fromOffset(16, 16)
	iEmpty.BackgroundTransparency = 1
	iEmpty.Font = Enum.Font.FredokaOne
	iEmpty.TextSize = 16
	iEmpty.TextWrapped = true
	iEmpty.TextColor3 = AnimeTheme.Colors.TextSecondary
	iEmpty.Text = "Select an item from the grid to inspect details."
	iEmpty.ZIndex = 48
	iEmpty.Parent = rightCol
	inspEmptyLabel = iEmpty

	local body = Instance.new("Frame")
	body.Name = "InspectorBody"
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

	-- Inspector Header (Icon Preview + Title + Category/Rarity Badges + Quantity)
	local header = Instance.new("Frame")
	header.Name = "InspectorHeader"
	header.Size = UDim2.new(1, 0, 0, 88)
	header.BackgroundTransparency = 1
	header.ZIndex = 48
	header.Parent = body

	local iconBox = Instance.new("Frame")
	iconBox.Name = "InspectorIconBox"
	iconBox.Size = UDim2.fromOffset(80, 80)
	iconBox.Position = UDim2.fromOffset(0, 4)
	iconBox.BackgroundColor3 = SURFACE_ELEVATED
	iconBox.BackgroundTransparency = 0.08
	iconBox.BorderSizePixel = 0
	iconBox.ZIndex = 48
	iconBox.Parent = header
	AnimeTheme.AddCorner(iconBox, RADIUS_MD)
	local iconStroke = AnimeTheme.AddGlassStroke(iconBox, ACCENT_INV, 1.8, 0.15)
	inspIconBox = iconBox
	inspIconStroke = iconStroke

	inspIconImg = AnimeIcons.CreateImage(iconBox, "Nav_Inventory", {
		Name = "InspectorItemIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(58, 58),
		DropShadow = false,
		ZIndex = 50,
	})
	if inspIconImg then
		inspIconImg.ScaleType = Enum.ScaleType.Fit
	end

	local iName = Instance.new("TextLabel")
	iName.Name = "ItemName"
	iName.Position = UDim2.fromOffset(92, 2)
	iName.Size = UDim2.new(1, -92, 0, 26)
	iName.BackgroundTransparency = 1
	iName.Font = Enum.Font.FredokaOne
	iName.TextSize = 18
	iName.TextScaled = true
	iName.TextXAlignment = Enum.TextXAlignment.Left
	iName.TextColor3 = AnimeTheme.Colors.TextPrimary
	iName.Text = "Item Name"
	iName.ZIndex = 49
	iName.Parent = header
	AnimeTheme.ApplyTextConstraint(iName, 14, 20)
	inspNameLabel = iName

	local pillRow = Instance.new("Frame")
	pillRow.Name = "BadgeRow"
	pillRow.Position = UDim2.fromOffset(92, 32)
	pillRow.Size = UDim2.new(1, -92, 0, 22)
	pillRow.BackgroundTransparency = 1
	pillRow.ZIndex = 49
	pillRow.Parent = header

	local pillLayout = Instance.new("UIListLayout")
	pillLayout.FillDirection = Enum.FillDirection.Horizontal
	pillLayout.Padding = UDim.new(0, 6)
	pillLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pillLayout.Parent = pillRow

	local catBox = Instance.new("Frame")
	catBox.Name = "CategoryBadge"
	catBox.LayoutOrder = 1
	catBox.Size = UDim2.fromOffset(0, 22)
	catBox.AutomaticSize = Enum.AutomaticSize.X
	catBox.BackgroundColor3 = SURFACE_ELEVATED
	catBox.BorderSizePixel = 0
	catBox.ZIndex = 49
	catBox.Parent = pillRow
	AnimeTheme.AddCorner(catBox, RADIUS_SM)
	AnimeTheme.AddGlassStroke(catBox, BORDER_SUBTLE, 1, 0.25)

	local catPad = Instance.new("UIPadding")
	catPad.PaddingLeft = UDim.new(0, 8)
	catPad.PaddingRight = UDim.new(0, 8)
	catPad.Parent = catBox

	local catLbl = Instance.new("TextLabel")
	catLbl.Size = UDim2.fromScale(0, 1)
	catLbl.AutomaticSize = Enum.AutomaticSize.X
	catLbl.BackgroundTransparency = 1
	catLbl.Font = Enum.Font.GothamBold
	catLbl.TextSize = 11
	catLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	catLbl.Text = "Category"
	catLbl.ZIndex = 50
	catLbl.Parent = catBox
	inspCatPill = catLbl

	local rarBox = Instance.new("Frame")
	rarBox.Name = "RarityBadge"
	rarBox.LayoutOrder = 2
	rarBox.Size = UDim2.fromOffset(0, 22)
	rarBox.AutomaticSize = Enum.AutomaticSize.X
	rarBox.BackgroundColor3 = SURFACE_ELEVATED
	rarBox.BorderSizePixel = 0
	rarBox.ZIndex = 49
	rarBox.Parent = pillRow
	AnimeTheme.AddCorner(rarBox, RADIUS_SM)
	local rarStroke = AnimeTheme.AddGlassStroke(rarBox, ACCENT_INV, 1, 0.25)
	inspRarBox = rarBox
	inspRarStroke = rarStroke

	local rarPad = Instance.new("UIPadding")
	rarPad.PaddingLeft = UDim.new(0, 8)
	rarPad.PaddingRight = UDim.new(0, 8)
	rarPad.Parent = rarBox

	local rarLbl = Instance.new("TextLabel")
	rarLbl.Size = UDim2.fromScale(0, 1)
	rarLbl.AutomaticSize = Enum.AutomaticSize.X
	rarLbl.BackgroundTransparency = 1
	rarLbl.Font = Enum.Font.GothamBold
	rarLbl.TextSize = 11
	rarLbl.TextColor3 = AnimeTheme.Colors.TextGold
	rarLbl.Text = "RARITY"
	rarLbl.ZIndex = 50
	rarLbl.Parent = rarBox
	inspRarPill = rarLbl

	local qtyVal = Instance.new("TextLabel")
	qtyVal.Name = "QuantityValue"
	qtyVal.Position = UDim2.fromOffset(92, 60)
	qtyVal.Size = UDim2.new(1, -92, 0, 22)
	qtyVal.BackgroundTransparency = 1
	qtyVal.Font = Enum.Font.FredokaOne
	qtyVal.TextSize = 16
	qtyVal.TextXAlignment = Enum.TextXAlignment.Left
	qtyVal.TextColor3 = AnimeTheme.Colors.TextGold
	qtyVal.Text = "Owned: 0"
	qtyVal.ZIndex = 49
	qtyVal.Parent = header
	inspQtyValueLabel = qtyVal

	-- Scrollable Details List (auto-sized sections — zero clipping on any text length)
	local detailsScroll = Instance.new("ScrollingFrame")
	detailsScroll.Name = "InspectorDetailsScroll"
	detailsScroll.Position = UDim2.fromOffset(0, 96)
	detailsScroll.Size = UDim2.new(1, 0, 1, -144)
	detailsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	detailsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	detailsScroll.ZIndex = 48
	detailsScroll.Parent = body
	AnimeTheme.StyleScrollingFrame(detailsScroll)
	detailsScroll.ScrollBarImageColor3 = AnimeTheme.Colors.TextMuted
	detailsScroll.ScrollBarImageTransparency = 0.6
	detailsScroll.ScrollBarThickness = 3

	local dLayout = Instance.new("UIListLayout")
	dLayout.FillDirection = Enum.FillDirection.Vertical
	dLayout.Padding = UDim.new(0, 8)
	dLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dLayout.Parent = detailsScroll

	local dPad = Instance.new("UIPadding")
	dPad.PaddingRight = UDim.new(0, 4)
	dPad.PaddingBottom = UDim.new(0, 4)
	dPad.Parent = detailsScroll

	inspDescLabel = addInspectorSection(detailsScroll, 1, "DESCRIPTION", AnimeTheme.Colors.TextSecondary)
	inspObtainLabel = addInspectorSection(detailsScroll, 2, "WHERE TO OBTAIN", AnimeTheme.Colors.Settings.Neon)
	inspUsageLabel = addInspectorSection(detailsScroll, 3, "HOW TO USE", ACCENT_INV)

	-- Contextual Quick Action CTA at bottom of Inspector
	local quickBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = body,
		Name = "InspectorQuickActionBtn",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 38),
		Text = "Open Units",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 49,
		OnClick = function()
			if currentQuickAction then
				playSFX("Button")
				UIComponents.OpenModal(currentQuickAction.ModalId, currentQuickAction.Context)
			end
		end,
	})
	quickBtn.Label.TextScaled = true
	AnimeTheme.ApplyTextConstraint(quickBtn.Label, 12, 15)
	inspQuickActionBtn = quickBtn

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
end

return InventoryModalUI
