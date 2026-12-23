--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.Parent.UIComponents)
local GlassPrimitives = require(script.Parent.GlassPrimitives)

export type ItemsTabPanelHandle = {
	Root: Frame,
	SetVisible: (visible: boolean, subContext: any?) -> (),
	Refresh: (profile: Types.PlayerProfileData?) -> (),
}

type InventoryTabMode = "All" | "Materials" | "Forge" | "Buffs"

type QuickActionSpec = {
	Label: string,
	ActionType: "Gear" | "Units" | "Store",
	Preset: "Cyan" | "Green" | "Gold",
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
	RarityStroke: GlassPrimitives.RarityStrokeHandle,
	SelectedDot: Frame,
	AccentColor: Color3,
	PhaseDeg: number,
	IsHighTier: boolean,
	QtyLabel: TextLabel,
	BadgeLabel: TextLabel,
	Meta: ItemMeta,
	IsSelected: boolean,
}

type ItemTabSpec = {
	Id: InventoryTabMode,
	ShortLabel: string,
	Width: number,
	Accent: Color3,
	ActiveBg: Color3,
}

local MOTION_FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local TAB_SPECS: { ItemTabSpec } = {
	{ Id = "All", ShortLabel = "All", Width = 86, Accent = Color3.fromHex("#FAC14D"), ActiveBg = Color3.fromHex("#261B08") },
	{ Id = "Materials", ShortLabel = "Materials", Width = 126, Accent = Color3.fromHex("#4ADE80"), ActiveBg = Color3.fromHex("#0B2416") },
	{ Id = "Forge", ShortLabel = "Forge", Width = 110, Accent = Color3.fromHex("#C084FC"), ActiveBg = Color3.fromHex("#1C0E2E") },
	{ Id = "Buffs", ShortLabel = "Buffs", Width = 104, Accent = Color3.fromHex("#38BDF8"), ActiveBg = Color3.fromHex("#081E2E") },
}

local ACTION_GEAR: QuickActionSpec = { Label = "Open Forge", ActionType = "Gear", Preset = "Cyan" }
local ACTION_UNITS: QuickActionSpec = { Label = "Open Units", ActionType = "Units", Preset = "Gold" }
local ACTION_STORE: QuickActionSpec = { Label = "Open Store", ActionType = "Store", Preset = "Green" }

local function isHighTierItem(meta: ItemMeta): boolean
	return meta.RarityTag == "TIER 3"
		or meta.RarityTag == "BOSS CORE"
		or meta.RarityTag == "SPECIAL"
		or meta.Key == "MasterHammer"
end

local CATALOG_ORDER: { string } = {
	"CopperOre",
	"IronOre",
	"MythrilOre",
	"CobaltOre",
	"CelestialOre",
	"VoidCrystal",
	"SaiyanCore",
	"HakiCrystal",
	"CursedFinger",
	"IronHammer",
	"MasterHammer",
	"BPlusResetVoucher",
}

local CATALOG: { [string]: ItemMeta } = {
	CopperOre = {
		Key = "CopperOre",
		Name = "Copper Ore",
		Category = "Ore Material (Tier 1)",
		Tab = "Materials",
		RarityTag = "TIER 1",
		AccentColor = GameConfig.Mining.Ores.CopperOre.Color,
		BgTint = Color3.fromHex("#1F130B"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.CopperOre.Color,
		Source = "Material",
		Description = "Warm metallic ore mined automatically in Mine Zone 1.",
		ObtainHint = "Mine Zone 1 (Floor 1+) & Tier 1 Gear Salvage.",
		UsageHint = "Forging Tier 1 Gear & +0 to +7 Tier 1 Enhancing.",
		QuickAction = ACTION_GEAR,
	},
	IronOre = {
		Key = "IronOre",
		Name = "Iron Ore",
		Category = "Ore Material (Tier 1)",
		Tab = "Materials",
		RarityTag = "TIER 1",
		AccentColor = GameConfig.Mining.Ores.IronOre.Color,
		BgTint = Color3.fromHex("#131822"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.IronOre.Color,
		Source = "Material",
		Description = "Dense refined iron ore mined in Mine Zone 1.",
		ObtainHint = "Mine Zone 1 (Floor 1+) & Tower Floors.",
		UsageHint = "Blacksmith Crafting, Potential Transfers & Tier 1 Enhancing.",
		QuickAction = ACTION_GEAR,
	},
	MythrilOre = {
		Key = "MythrilOre",
		Name = "Mythril Ore",
		Category = "Ore Material (Tier 2)",
		Tab = "Materials",
		RarityTag = "TIER 2",
		AccentColor = GameConfig.Mining.Ores.MythrilOre.Color,
		BgTint = Color3.fromHex("#091B24"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.MythrilOre.Color,
		Source = "Material",
		Description = "Luminous cerulean ore imbued with arcane conductivity.",
		ObtainHint = "Mine Zone 2 (Floor 21+) & Tier 2 Gear Salvage.",
		UsageHint = "Tier 2 Forging, Potential Transfers & Tier 2 Enhancing.",
		QuickAction = ACTION_GEAR,
	},
	CobaltOre = {
		Key = "CobaltOre",
		Name = "Cobalt Ore",
		Category = "Ore Material (Tier 2)",
		Tab = "Materials",
		RarityTag = "TIER 2",
		AccentColor = GameConfig.Mining.Ores.CobaltOre.Color,
		BgTint = Color3.fromHex("#0B162C"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.CobaltOre.Color,
		Source = "Material",
		Description = "Deep sapphire alloy crystal from Mythril Gorge.",
		ObtainHint = "Mine Zone 2 (Floor 21+) & Tower Event Veins.",
		UsageHint = "Forging Tier 2 Gear & +0 to +7 Tier 2 Enhancing.",
		QuickAction = ACTION_GEAR,
	},
	CelestialOre = {
		Key = "CelestialOre",
		Name = "Celestial Ore",
		Category = "Ore Material (Tier 3)",
		Tab = "Materials",
		RarityTag = "TIER 3",
		AccentColor = GameConfig.Mining.Ores.CelestialOre.Color,
		BgTint = Color3.fromHex("#1B0C24"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.CelestialOre.Color,
		Source = "Material",
		Description = "Transcendent cosmic ore forged in the deepest abyss.",
		ObtainHint = "Mine Zone 3 (Floor 41+) & Tier 3 Gear Salvage.",
		UsageHint = "Endgame Tier 3 Gear Forging & +0 to +7 Enhancing.",
		QuickAction = ACTION_GEAR,
	},
	VoidCrystal = {
		Key = "VoidCrystal",
		Name = "Void Crystal",
		Category = "Ore Material (Tier 3)",
		Tab = "Materials",
		RarityTag = "TIER 3",
		AccentColor = GameConfig.Mining.Ores.VoidCrystal.Color,
		BgTint = Color3.fromHex("#1A0826"),
		ArtKey = "Store_MineOre",
		IconTint = GameConfig.Mining.Ores.VoidCrystal.Color,
		Source = "Material",
		Description = "Compressed rift crystal harvested in the Void Abyss.",
		ObtainHint = "Mine Zone 3 (Floor 41+) & High Tower Events.",
		UsageHint = "Endgame Tier 3 Gear Forging & Tier 3 Enhancing.",
		QuickAction = ACTION_GEAR,
	},
	SaiyanCore = {
		Key = "SaiyanCore",
		Name = "Saiyan Core",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "BOSS CORE",
		AccentColor = Color3.fromHex("#FBBF24"),
		BgTint = Color3.fromHex("#1F1608"),
		ArtKey = "Summon_ShopMythic",
		Source = "Material",
		Description = "Condensed ki reactor radiating fierce warrior energy.",
		ObtainHint = "Tower Floor 15 Boss (Frieza Final Form).",
		UsageHint = "Soul Tower milestones & Dragon Ball Unit Evolutions.",
		QuickAction = ACTION_UNITS,
	},
	HakiCrystal = {
		Key = "HakiCrystal",
		Name = "Haki Crystal",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "BOSS CORE",
		AccentColor = Color3.fromHex("#F472B6"),
		BgTint = Color3.fromHex("#210B19"),
		ArtKey = "Summon_ShopServer",
		Source = "Material",
		Description = "Crystallized conqueror willpower pulsing with crimson aura.",
		ObtainHint = "Tower Floor 30 Boss (Doflamingo Awakened).",
		UsageHint = "Soul Tower milestones & One Piece Unit Evolutions.",
		QuickAction = ACTION_UNITS,
	},
	CursedFinger = {
		Key = "CursedFinger",
		Name = "Cursed Finger",
		Category = "Evolution Core",
		Tab = "Materials",
		RarityTag = "BOSS CORE",
		AccentColor = Color3.fromHex("#A855F7"),
		BgTint = Color3.fromHex("#170B26"),
		ArtKey = "Store_RemoteSummon",
		Source = "Material",
		Description = "Ancient special-grade relic sealed with cursed energy.",
		ObtainHint = "Tower Floor 45 (Mahoraga) & Floor 60 (Void Overlord).",
		UsageHint = "Secret Exchange & Endgame JJK / Evo2 Awakenings.",
		QuickAction = ACTION_UNITS,
	},
	IronHammer = {
		Key = "IronHammer",
		Name = "Iron Hammer",
		Category = "Hammer",
		Tab = "Forge",
		RarityTag = "HAMMER",
		AccentColor = Color3.fromHex("#38BDF8"),
		BgTint = Color3.fromHex("#091622"),
		ArtKey = "Equip_Weapon",
		IconTint = Color3.fromHex("#BAE6FD"),
		Source = "Material",
		Description = "Boosts Equipment Enhancement success rate by +10%.",
		ObtainHint = "Tower Boss Chests, Events, Daily Login & Codes.",
		UsageHint = "Select inside Blacksmith Forge before enhancing Gear (+0 -> +7).",
		QuickAction = ACTION_GEAR,
	},
	MasterHammer = {
		Key = "MasterHammer",
		Name = "Master Hammer",
		Category = "Hammer",
		Tab = "Forge",
		RarityTag = "HAMMER",
		AccentColor = Color3.fromHex("#C084FC"),
		BgTint = Color3.fromHex("#160D24"),
		ArtKey = "Equip_Weapon",
		IconTint = Color3.fromHex("#E9D5FF"),
		Source = "Material",
		Description = "Masterwork smithing hammer granting +20% Enhance success rate.",
		ObtainHint = "Tower Floor 30+ Bosses, Online Milestones & Events.",
		UsageHint = "Apply inside Forge for risky +5 to +7 enhancement rolls.",
		QuickAction = ACTION_GEAR,
	},
	BPlusResetVoucher = {
		Key = "BPlusResetVoucher",
		Name = "B+ Voucher",
		Category = "Ticket",
		Tab = "Forge",
		RarityTag = "SPECIAL",
		AccentColor = Color3.fromHex("#FDE047"),
		BgTint = Color3.fromHex("#1F1707"),
		ArtKey = "Summon_ShopPack",
		Source = "Material",
		Description = "Guarantees B, A, or S Potential when rerolling a Unit (daily cap 5).",
		ObtainHint = "Store Events & Retention Rewards.",
		UsageHint = "Select a Unit in Units, then open Store -> Potential Reset.",
		QuickAction = ACTION_UNITS,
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
		Description = "Increases Hourly Banner Mythical & rare Unit roll luck while active.",
		ObtainHint = "Store -> Boosts (2x Luck Potion / Server Boost).",
		UsageHint = "Applies automatically whenever you summon on the Hourly Banner.",
		QuickAction = ACTION_STORE,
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
		Description = "Amplifies Active Squad damage across all Tower floors.",
		ObtainHint = "Store -> Boosts or Tower Blessing Shrines.",
		UsageHint = "Applies automatically to all Tower combat.",
		QuickAction = ACTION_STORE,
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
		ObtainHint = "Timed event boosts or Tower blessings.",
		UsageHint = "Applies automatically during Tower battles.",
		QuickAction = ACTION_STORE,
	},
}

local ItemsTabPanel = {}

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
		QuickAction = if isBuff then ACTION_STORE else ACTION_GEAR,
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

function ItemsTabPanel.Create(
	parent: Instance,
	playSFX: (string) -> (),
	onOpenGear: () -> ()
): ItemsTabPanelHandle
	local root = Instance.new("Frame")
	root.Name = "ItemsTabRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 44
	root.Parent = parent

	local isPanelVisible = false
	local activeTab: InventoryTabMode = "All"
	local searchQuery = ""
	local selectedItemKey: string? = nil

	local cardPoolByKey: { [string]: PooledItemCard } = {}
	local visibleCards: { PooledItemCard } = {}
	local currentEntriesByKey: { [string]: DisplayEntry } = {}
	local tabButtons: { [InventoryTabMode]: GlassPrimitives.GlassButtonHandle } = {}

	local lastInspectedKey: string? = nil
	local currentQuickAction: QuickActionSpec? = nil
	local buffTickerThread: thread? = nil

	local leftPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "ItemsLeftPanel",
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(0.58, -18, 1, -20),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.4,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local tabRow = Instance.new("Frame")
	tabRow.Name = "CategoryTabRow"
	tabRow.Position = UDim2.fromOffset(12, 12)
	tabRow.Size = UDim2.new(1, -24, 0, 34)
	tabRow.BackgroundTransparency = 1
	tabRow.ZIndex = 47
	tabRow.Parent = leftPanel.Frame

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow

	local searchBoxPanel = GlassPrimitives.CreateGlassPanel(leftPanel.Frame, {
		Name = "ItemsSearchBox",
		Position = UDim2.fromOffset(12, 54),
		Size = UDim2.new(1, -24, 0, 36),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.10,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.WellBorder or AnimeTheme.Colors.Divider,
		StrokeThickness = 1.2,
		StrokeTransparency = 0.38,
		ZIndex = 47,
	})

	AnimeIcons.CreateImage(searchBoxPanel.Frame, "Icon_SearchGlass", {
		Name = "SearchGlassIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Tint = AnimeTheme.Colors.TextMuted,
		ZIndex = 49,
	})

	local sb = Instance.new("TextBox")
	sb.Name = "ItemsSearchInput"
	sb.Position = UDim2.fromOffset(34, 0)
	sb.Size = UDim2.new(1, -72, 1, 0)
	sb.BackgroundTransparency = 1
	sb.Font = Enum.Font.BuilderSansBold
	sb.TextSize = 14
	sb.TextXAlignment = Enum.TextXAlignment.Left
	sb.TextColor3 = AnimeTheme.Colors.TextPrimary
	sb.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	sb.PlaceholderText = "Search..."
	sb.Text = ""
	sb.ClearTextOnFocus = false
	sb.ZIndex = 49
	sb.Parent = searchBoxPanel.Frame

	local baseSearchStrokeColor = AnimeTheme.Colors.WellBorder or AnimeTheme.Colors.Divider
	sb.Focused:Connect(function()
		TweenService:Create(searchBoxPanel.Stroke, MOTION_FAST, {
			Color = AnimeTheme.Colors.Inventory.Neon,
			Transparency = 0.10,
		}):Play()
	end)
	sb.FocusLost:Connect(function()
		TweenService:Create(searchBoxPanel.Stroke, MOTION_FAST, {
			Color = baseSearchStrokeColor,
			Transparency = 0.38,
		}):Play()
	end)

	local searchClearBtn = Instance.new("TextButton")
	searchClearBtn.Name = "ClearSearchBtn"
	searchClearBtn.AnchorPoint = Vector2.new(1, 0.5)
	searchClearBtn.Position = UDim2.new(1, -6, 0.5, 0)
	searchClearBtn.Size = UDim2.fromOffset(26, 26)
	searchClearBtn.BackgroundColor3 = AnimeTheme.Colors.CardBg
	searchClearBtn.BackgroundTransparency = 0.15
	searchClearBtn.BorderSizePixel = 0
	searchClearBtn.Font = Enum.Font.BuilderSansExtraBold
	searchClearBtn.TextSize = 13
	searchClearBtn.TextColor3 = AnimeTheme.Colors.TextSecondary
	searchClearBtn.Text = "X"
	searchClearBtn.AutoButtonColor = false
	searchClearBtn.Visible = false
	searchClearBtn.ZIndex = 50
	searchClearBtn.Parent = searchBoxPanel.Frame
	local clearCorner = Instance.new("UICorner")
	clearCorner.CornerRadius = UDim.new(0, 6)
	clearCorner.Parent = searchClearBtn

	local gridViewport = Instance.new("Frame")
	gridViewport.Name = "ItemsGridViewport"
	gridViewport.Position = UDim2.fromOffset(12, 98)
	gridViewport.Size = UDim2.new(1, -24, 1, -154)
	gridViewport.BackgroundTransparency = 1
	gridViewport.ClipsDescendants = true
	gridViewport.ZIndex = 46
	gridViewport.Parent = leftPanel.Frame

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ItemsGridScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 46
	scroll.Parent = gridViewport
	GlassPrimitives.StyleScrollFrame(scroll)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(118, 118)
	gridLayout.CellPadding = UDim2.fromOffset(6, 6)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	local function updateItemGridCellSize()
		local rawW = scroll.AbsoluteSize.X
		if rawW <= 40 then
			return
		end
		local uiScaleVal = 1
		local anc: Instance? = scroll.Parent
		while anc do
			if anc.Name == "ModalLayer" then
				local sc = anc:FindFirstChildOfClass("UIScale")
				if sc and sc.Scale > 0.05 then
					uiScaleVal = sc.Scale
				end
				break
			end
			anc = anc.Parent
		end
		local availW = (rawW / uiScaleVal) - 20
		local cols = 5
		local padX = 6
		local cell = math.floor((availW - padX * (cols - 1)) / cols)
		cell = math.clamp(cell, 92, 160)
		gridLayout.CellSize = UDim2.fromOffset(cell, cell)
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateItemGridCellSize)
	task.defer(updateItemGridCellSize)

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 6)
	gridPad.PaddingBottom = UDim.new(0, 8)
	gridPad.PaddingLeft = UDim.new(0, 6)
	gridPad.PaddingRight = UDim.new(0, 8)
	gridPad.Parent = scroll

	local emptyStateFrame = Instance.new("Frame")
	emptyStateFrame.Name = "ItemsEmptyState"
	emptyStateFrame.Size = UDim2.fromScale(1, 1)
	emptyStateFrame.BackgroundTransparency = 1
	emptyStateFrame.Visible = false
	emptyStateFrame.ZIndex = 48
	emptyStateFrame.Parent = gridViewport

	local emptyInner = Instance.new("Frame")
	emptyInner.AnchorPoint = Vector2.new(0.5, 0.5)
	emptyInner.Position = UDim2.fromScale(0.5, 0.5)
	emptyInner.Size = UDim2.new(0.84, 0, 0, 0)
	emptyInner.AutomaticSize = Enum.AutomaticSize.Y
	emptyInner.BackgroundTransparency = 1
	emptyInner.ZIndex = 49
	emptyInner.Parent = emptyStateFrame

	local emptyList = Instance.new("UIListLayout")
	emptyList.FillDirection = Enum.FillDirection.Vertical
	emptyList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	emptyList.Padding = UDim.new(0, 8)
	emptyList.SortOrder = Enum.SortOrder.LayoutOrder
	emptyList.Parent = emptyInner

	local emptyTitleLabel = Instance.new("TextLabel")
	emptyTitleLabel.LayoutOrder = 1
	emptyTitleLabel.Size = UDim2.new(1, 0, 0, 24)
	emptyTitleLabel.BackgroundTransparency = 1
	emptyTitleLabel.Font = Enum.Font.BuilderSansExtraBold
	emptyTitleLabel.TextSize = 18
	emptyTitleLabel.TextColor3 = AnimeTheme.Colors.TextPrimary
	emptyTitleLabel.Text = "No Items Found"
	emptyTitleLabel.ZIndex = 49
	emptyTitleLabel.Parent = emptyInner

	local emptySubLabel = Instance.new("TextLabel")
	emptySubLabel.LayoutOrder = 2
	emptySubLabel.Size = UDim2.new(1, 0, 0, 0)
	emptySubLabel.AutomaticSize = Enum.AutomaticSize.Y
	emptySubLabel.BackgroundTransparency = 1
	emptySubLabel.Font = Enum.Font.BuilderSansBold
	emptySubLabel.TextSize = 13
	emptySubLabel.TextWrapped = true
	emptySubLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	emptySubLabel.Text = ""
	emptySubLabel.ZIndex = 49
	emptySubLabel.Parent = emptyInner

	local emptyActionBtn: GlassPrimitives.GlassButtonHandle? = nil

	local footer = Instance.new("Frame")
	footer.Name = "ItemsFooter"
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 12, 1, -12)
	footer.Size = UDim2.new(1, -24, 0, 36)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 47
	footer.Parent = leftPanel.Frame

	local sumPanel = GlassPrimitives.CreateGlassPanel(footer, {
		Size = UDim2.new(1, -176, 1, 0),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = baseSearchStrokeColor,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ZIndex = 47,
	})
	local footerSummaryLabel = Instance.new("TextLabel")
	footerSummaryLabel.Position = UDim2.fromOffset(12, 0)
	footerSummaryLabel.Size = UDim2.new(1, -24, 1, 0)
	footerSummaryLabel.BackgroundTransparency = 1
	footerSummaryLabel.Font = Enum.Font.BuilderSansBold
	footerSummaryLabel.TextSize = 14
	footerSummaryLabel.TextXAlignment = Enum.TextXAlignment.Left
	footerSummaryLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	footerSummaryLabel.Text = "Items: 0  |  Gear: 0/100"
	footerSummaryLabel.ZIndex = 48
	footerSummaryLabel.Parent = sumPanel.Frame
	GlassPrimitives.ApplyTextConstraint(footerSummaryLabel, 12, 15)

	GlassPrimitives.CreateGlassButton({
		Parent = footer,
		Name = "OpenGearBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(168, 36),
		Text = "Open Gear",
		TextSize = 14,
		Preset = "Cyan",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 8),
		IconKey = "Equip_Weapon",
		IconSize = 16,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			onOpenGear()
		end,
	})

	local rightPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "ItemsRightInspector",
		Position = UDim2.new(0.58, 6, 0, 8),
		Size = UDim2.new(0.42, -18, 1, -20),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.4,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local inspEmptyLabel = Instance.new("TextLabel")
	inspEmptyLabel.Size = UDim2.new(1, -32, 1, -32)
	inspEmptyLabel.Position = UDim2.fromOffset(16, 16)
	inspEmptyLabel.BackgroundTransparency = 1
	inspEmptyLabel.Font = Enum.Font.BuilderSansExtraBold
	inspEmptyLabel.TextSize = 17
	inspEmptyLabel.TextWrapped = true
	inspEmptyLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	inspEmptyLabel.Text = "Select an item"
	inspEmptyLabel.ZIndex = 47
	inspEmptyLabel.Parent = rightPanel.Frame

	local inspBody = Instance.new("Frame")
	inspBody.Name = "InspectorBody"
	inspBody.Size = UDim2.fromScale(1, 1)
	inspBody.BackgroundTransparency = 1
	inspBody.Visible = false
	inspBody.ZIndex = 46
	inspBody.Parent = rightPanel.Frame

	local bodyPad = Instance.new("UIPadding")
	bodyPad.PaddingTop = UDim.new(0, 14)
	bodyPad.PaddingBottom = UDim.new(0, 14)
	bodyPad.PaddingLeft = UDim.new(0, 14)
	bodyPad.PaddingRight = UDim.new(0, 14)
	bodyPad.Parent = inspBody

	local header = Instance.new("Frame")
	header.Name = "InspectorHeader"
	header.Size = UDim2.new(1, 0, 0, 90)
	header.BackgroundTransparency = 1
	header.ZIndex = 47
	header.Parent = inspBody

	local inspSlot = GlassPrimitives.CreateGlassPanel(header, {
		Name = "InspectorSlot",
		Size = UDim2.fromOffset(82, 82),
		Position = UDim2.fromOffset(0, 4),
		BackgroundColor = Color3.fromHex("#08080D"),
		BackgroundTransparency = 0.14,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = AnimeTheme.Colors.Inventory.Neon,
		StrokeThickness = 1.8,
		StrokeTransparency = 0.08,
		ClipsDescendants = true,
		ZIndex = 48,
	})
	local inspSpotlight = GlassPrimitives.CreateRadialSpotlight(inspSlot.Frame, AnimeTheme.Colors.Inventory.Neon, 49, 0.88, 0.50)
	local inspIconImg = AnimeIcons.CreateImage(inspSlot.Frame, "Nav_Inventory", {
		Name = "InspectorIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(58, 58),
		DropShadow = false,
		ZIndex = 50,
	})
	inspIconImg.ScaleType = Enum.ScaleType.Fit

	local inspNameLabel = Instance.new("TextLabel")
	inspNameLabel.Position = UDim2.fromOffset(94, 2)
	inspNameLabel.Size = UDim2.new(1, -94, 0, 26)
	inspNameLabel.BackgroundTransparency = 1
	inspNameLabel.Font = Enum.Font.BuilderSansExtraBold
	inspNameLabel.TextSize = 22
	inspNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	inspNameLabel.TextColor3 = AnimeTheme.Colors.TextPrimary
	inspNameLabel.Text = "Item Name"
	inspNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	inspNameLabel.ZIndex = 48
	inspNameLabel.Parent = header
	GlassPrimitives.ApplyTextConstraint(inspNameLabel, 15, 22)
	GlassPrimitives.ApplyTextStroke(inspNameLabel, 1.5)

	local pillRow = Instance.new("Frame")
	pillRow.Name = "InspectorBadgeRow"
	pillRow.Position = UDim2.fromOffset(94, 32)
	pillRow.Size = UDim2.new(1, -94, 0, 26)
	pillRow.BackgroundTransparency = 1
	pillRow.ZIndex = 48
	pillRow.Parent = header

	local pillLayout = Instance.new("UIListLayout")
	pillLayout.FillDirection = Enum.FillDirection.Horizontal
	pillLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pillLayout.Padding = UDim.new(0, 6)
	pillLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pillLayout.Parent = pillRow

	local catPillFrame = Instance.new("Frame")
	catPillFrame.Name = "CategoryPill"
	catPillFrame.LayoutOrder = 1
	catPillFrame.Size = UDim2.fromOffset(0, 24)
	catPillFrame.AutomaticSize = Enum.AutomaticSize.X
	catPillFrame.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	catPillFrame.BackgroundTransparency = 0.15
	catPillFrame.BorderSizePixel = 0
	catPillFrame.ZIndex = 48
	catPillFrame.Parent = pillRow
	local catCorner = Instance.new("UICorner")
	catCorner.CornerRadius = UDim.new(0, 6)
	catCorner.Parent = catPillFrame
	local catPad = Instance.new("UIPadding")
	catPad.PaddingLeft = UDim.new(0, 8)
	catPad.PaddingRight = UDim.new(0, 8)
	catPad.Parent = catPillFrame

	local inspCatPill = Instance.new("TextLabel")
	inspCatPill.Size = UDim2.fromScale(0, 1)
	inspCatPill.AutomaticSize = Enum.AutomaticSize.X
	inspCatPill.BackgroundTransparency = 1
	inspCatPill.Font = Enum.Font.BuilderSansBold
	inspCatPill.TextSize = 12
	inspCatPill.TextColor3 = AnimeTheme.Colors.TextSecondary
	inspCatPill.Text = "Category"
	inspCatPill.ZIndex = 49
	inspCatPill.Parent = catPillFrame

	local rarPillFrame = Instance.new("Frame")
	rarPillFrame.Name = "RarityPill"
	rarPillFrame.LayoutOrder = 2
	rarPillFrame.Size = UDim2.fromOffset(0, 24)
	rarPillFrame.AutomaticSize = Enum.AutomaticSize.X
	rarPillFrame.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	rarPillFrame.BackgroundTransparency = 0.22
	rarPillFrame.BorderSizePixel = 0
	rarPillFrame.ZIndex = 48
	rarPillFrame.Parent = pillRow
	local rarCorner = Instance.new("UICorner")
	rarCorner.CornerRadius = UDim.new(0, 6)
	rarCorner.Parent = rarPillFrame
	local rarStroke = Instance.new("UIStroke")
	rarStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rarStroke.Color = AnimeTheme.Colors.Inventory.Neon
	rarStroke.Thickness = 1.2
	rarStroke.Transparency = 0.2
	rarStroke.Parent = rarPillFrame
	local rarPad = Instance.new("UIPadding")
	rarPad.PaddingLeft = UDim.new(0, 8)
	rarPad.PaddingRight = UDim.new(0, 8)
	rarPad.Parent = rarPillFrame

	local inspRarPill = Instance.new("TextLabel")
	inspRarPill.Size = UDim2.fromScale(0, 1)
	inspRarPill.AutomaticSize = Enum.AutomaticSize.X
	inspRarPill.BackgroundTransparency = 1
	inspRarPill.Font = Enum.Font.BuilderSansExtraBold
	inspRarPill.TextSize = 12
	inspRarPill.TextColor3 = AnimeTheme.Colors.TextGold
	inspRarPill.Text = "TIER"
	inspRarPill.ZIndex = 49
	inspRarPill.Parent = rarPillFrame

	local inspQtyValueLabel = Instance.new("TextLabel")
	inspQtyValueLabel.Position = UDim2.fromOffset(94, 62)
	inspQtyValueLabel.Size = UDim2.new(1, -94, 0, 24)
	inspQtyValueLabel.BackgroundTransparency = 1
	inspQtyValueLabel.Font = Enum.Font.BuilderSansExtraBold
	inspQtyValueLabel.TextSize = 16
	inspQtyValueLabel.TextXAlignment = Enum.TextXAlignment.Left
	inspQtyValueLabel.TextColor3 = AnimeTheme.Colors.TextGold
	inspQtyValueLabel.Text = "Owned: 0"
	inspQtyValueLabel.ZIndex = 48
	inspQtyValueLabel.Parent = header
	GlassPrimitives.ApplyTextStroke(inspQtyValueLabel, 1.4)

	local detailsScroll = Instance.new("ScrollingFrame")
	detailsScroll.Name = "InspectorDetailsScroll"
	detailsScroll.Position = UDim2.fromOffset(0, 100)
	detailsScroll.Size = UDim2.new(1, 0, 1, -148)
	detailsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	detailsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	detailsScroll.ZIndex = 47
	detailsScroll.Parent = inspBody
	GlassPrimitives.StyleScrollFrame(detailsScroll)

	local dLayout = Instance.new("UIListLayout")
	dLayout.FillDirection = Enum.FillDirection.Vertical
	dLayout.Padding = UDim.new(0, 8)
	dLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dLayout.Parent = detailsScroll

	local dPad = Instance.new("UIPadding")
	dPad.PaddingRight = UDim.new(0, 4)
	dPad.PaddingBottom = UDim.new(0, 4)
	dPad.Parent = detailsScroll

	local function addInfoBox(order: number, title: string, accent: Color3): TextLabel
		local box = Instance.new("Frame")
		box.Name = "InfoSection_" .. tostring(order)
		box.LayoutOrder = order
		box.Size = UDim2.new(1, 0, 0, 0)
		box.AutomaticSize = Enum.AutomaticSize.Y
		box.BackgroundColor3 = AnimeTheme.Colors.SlotBg
		box.BackgroundTransparency = 0.22
		box.BorderSizePixel = 0
		box.ZIndex = 47
		box.Parent = detailsScroll

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 8)
		bCorner.Parent = box

		local bStroke = Instance.new("UIStroke")
		bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bStroke.Color = AnimeTheme.Colors.Divider
		bStroke.Thickness = 1.0
		bStroke.Transparency = 0.45
		bStroke.Parent = box

		local bPad = Instance.new("UIPadding")
		bPad.PaddingTop = UDim.new(0, 10)
		bPad.PaddingBottom = UDim.new(0, 10)
		bPad.PaddingLeft = UDim.new(0, 12)
		bPad.PaddingRight = UDim.new(0, 12)
		bPad.Parent = box

		local bList = Instance.new("UIListLayout")
		bList.FillDirection = Enum.FillDirection.Vertical
		bList.Padding = UDim.new(0, 4)
		bList.SortOrder = Enum.SortOrder.LayoutOrder
		bList.Parent = box

		local hdr = Instance.new("TextLabel")
		hdr.LayoutOrder = 1
		hdr.Size = UDim2.new(1, 0, 0, 16)
		hdr.BackgroundTransparency = 1
		hdr.Font = Enum.Font.BuilderSansExtraBold
		hdr.TextSize = 12
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.TextColor3 = accent
		hdr.Text = title
		hdr.ZIndex = 49
		hdr.Parent = box

		local val = Instance.new("TextLabel")
		val.LayoutOrder = 2
		val.Size = UDim2.new(1, 0, 0, 0)
		val.AutomaticSize = Enum.AutomaticSize.Y
		val.BackgroundTransparency = 1
		val.Font = Enum.Font.BuilderSansBold
		val.TextSize = 14
		val.LineHeight = 1.15
		val.TextWrapped = true
		val.TextXAlignment = Enum.TextXAlignment.Left
		val.TextYAlignment = Enum.TextYAlignment.Top
		val.TextColor3 = AnimeTheme.Colors.TextPrimary
		val.Text = "--"
		val.ZIndex = 49
		val.Parent = box
		return val
	end

	local inspDescLabel = addInfoBox(1, "INFO", AnimeTheme.Colors.TextSecondary)
	local inspObtainLabel = addInfoBox(2, "SOURCE", AnimeTheme.Colors.Settings.Neon)
	local inspUsageLabel = addInfoBox(3, "USE", AnimeTheme.Colors.Equipment.Neon)

	local inspQuickActionBtn = GlassPrimitives.CreateGlassButton({
		Parent = inspBody,
		Name = "InspectorQuickActionBtn",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 38),
		Text = "Open Gear & Forge",
		TextSize = 14,
		Preset = "Cyan",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 8),
		ZIndex = 48,
		OnClick = function()
			if not currentQuickAction then
				return
			end
			playSFX("Button")
			if currentQuickAction.ActionType == "Gear" then
				onOpenGear()
			elseif currentQuickAction.ActionType == "Units" then
				UIComponents.OpenModal("Inventory", "Units")
			elseif currentQuickAction.ActionType == "Store" then
				UIComponents.OpenModal("Store")
			end
		end,
	})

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
		local matCount = 0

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
						matCount += 1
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
				matCount += 1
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

		return allEntries, tabCounts, matCount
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

	local function formatCardQuantityText(
		entry: DisplayEntry,
		durs: { [string]: number },
		syncedAt: number,
		nowClock: number
	): string
		if entry.Meta.Source == "Buff" then
			local rem = computeRemainingFromSnapshot(entry.Key, durs, syncedAt, nowClock)
			if rem > 0 then
				return formatMMSS(rem)
			end
			return "+" .. tostring(entry.Count) .. "%"
		end
		return "x" .. AnimeTheme.FormatCompact(entry.Count)
	end

	local function updateSelectionHighlights()
		for _, card in ipairs(visibleCards) do
			local selected = (selectedItemKey ~= nil and card.Key == selectedItemKey)
			if card.IsSelected ~= selected then
				card.IsSelected = selected
				card.SelectedDot.Visible = selected
				card.RarityStroke.SetRarity(card.AccentColor, selected, card.PhaseDeg, card.IsHighTier)
			end
		end
	end

	local function updateInspectorQuantityOnly(entry: DisplayEntry, durs: { [string]: number }, syncedAt: number, nowClock: number)
		if entry.Meta.Source == "Buff" then
			local pct = math.floor(entry.BuffValue * 100 + 0.5)
			local rem = computeRemainingFromSnapshot(entry.Key, durs, syncedAt, nowClock)
			if rem > 0 then
				inspQtyValueLabel.Text = string.format("+%d%% Active  (%s left)", pct, formatMMSS(rem))
			else
				inspQtyValueLabel.Text = string.format("+%d%% Active Buff", pct)
			end
			inspQtyValueLabel.TextColor3 = AnimeTheme.Colors.TextGreen
		else
			inspQtyValueLabel.Text = "x" .. AnimeTheme.FormatNumber(entry.Count)
			inspQtyValueLabel.TextColor3 = AnimeTheme.Colors.TextGold
		end
	end

	local function refreshInspector()
		local entry = if selectedItemKey then currentEntriesByKey[selectedItemKey] else nil
		if not entry then
			lastInspectedKey = nil
			inspEmptyLabel.Visible = true
			inspBody.Visible = false
			return
		end

		inspEmptyLabel.Visible = false
		inspBody.Visible = true

		local meta = entry.Meta
		local _, durs, syncedAt = UIComponents.GetActiveBuffs()
		updateInspectorQuantityOnly(entry, durs, syncedAt, os.clock())

		if lastInspectedKey == entry.Key then
			return
		end
		lastInspectedKey = entry.Key

		local highTier = isHighTierItem(meta)
		GlassPrimitives.SetRadialSpotlightColor(inspSpotlight, meta.AccentColor)
		for _, ch in ipairs(inspSlot.Stroke:GetChildren()) do
			if ch:IsA("UIGradient") then
				ch:Destroy()
			end
		end
		if highTier then
			inspSlot.Stroke.Color = Color3.new(1, 1, 1)
			inspSlot.Stroke.Thickness = 2.0
			inspSlot.Stroke.Transparency = 0
			LivingUIMotion.AttachRotatingGradient(inspSlot.Stroke, LivingUIMotion.Palettes.IridescentSlot, 50, 0)
		else
			inspSlot.Stroke.Thickness = 1.8
			inspSlot.Stroke.Transparency = 0.08
			inspSlot.SetBorderColor(meta.AccentColor)
		end

		rarStroke.Color = meta.AccentColor
		rightPanel.SetBorderColor(meta.AccentColor)
		AnimeIcons.SetImageKey(inspIconImg, meta.ArtKey, false)
		inspIconImg.ImageColor3 = if meta.IconTint then meta.IconTint:Lerp(Color3.new(1, 1, 1), 0.32) else Color3.new(1, 1, 1)
		inspNameLabel.Text = meta.Name
		inspCatPill.Text = meta.Category
		inspRarPill.Text = meta.RarityTag
		inspRarPill.TextColor3 = meta.AccentColor

		inspDescLabel.Text = meta.Description
		inspObtainLabel.Text = meta.ObtainHint
		inspUsageLabel.Text = meta.UsageHint

		currentQuickAction = meta.QuickAction
		if meta.QuickAction then
			inspQuickActionBtn.Button.Visible = true
			inspQuickActionBtn.SetText(meta.QuickAction.Label)
			inspQuickActionBtn.SetPreset(meta.QuickAction.Preset)
		else
			inspQuickActionBtn.Button.Visible = false
		end
	end

	local function getOrCreateCard(entry: DisplayEntry): PooledItemCard
		local existing = cardPoolByKey[entry.Key]
		if existing and existing.RootBtn.Parent == scroll then
			return existing
		end

		local meta = entry.Meta
		local highTier = isHighTierItem(meta)
		local cardPhase = ((entry.SortRank - 1) * 45) % 360

		local btn = Instance.new("TextButton")
		btn.Name = "ItemCard_" .. entry.Key
		btn.LayoutOrder = entry.SortRank
		btn.BackgroundColor3 = meta.BgTint
		btn.BackgroundTransparency = 0.12
		btn.BorderSizePixel = 0
		btn.ClipsDescendants = true
		btn.AutoButtonColor = false
		btn.Selectable = true
		btn.Text = ""
		btn.ZIndex = 47
		btn.Parent = scroll

		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = UDim.new(0, 8)
		cCorner.Parent = btn

		local rStroke = GlassPrimitives.AttachRarityStroke(btn, meta.AccentColor, 1.6, cardPhase, highTier)
		GlassPrimitives.AttachHoverScale(btn, nil, 1.03)
		GlassPrimitives.CreateRadialSpotlight(btn, meta.AccentColor, 48, 0.84, 0.44)

		local badgeLbl = Instance.new("TextLabel")
		badgeLbl.Name = "BadgeLabel"
		badgeLbl.Position = UDim2.fromOffset(7, 5)
		badgeLbl.Size = UDim2.new(1, -24, 0, 14)
		badgeLbl.BackgroundTransparency = 1
		badgeLbl.Font = Enum.Font.BuilderSansBold
		badgeLbl.TextSize = 11
		badgeLbl.TextXAlignment = Enum.TextXAlignment.Left
		badgeLbl.TextColor3 = meta.AccentColor
		badgeLbl.Text = meta.RarityTag
		badgeLbl.TextTruncate = Enum.TextTruncate.AtEnd
		badgeLbl.ZIndex = 50
		badgeLbl.Parent = btn
		GlassPrimitives.ApplyTextStroke(badgeLbl, 1.3)

		local selDot = Instance.new("Frame")
		selDot.Name = "SelectedDot"
		selDot.AnchorPoint = Vector2.new(1, 0)
		selDot.Position = UDim2.new(1, -7, 0, 7)
		selDot.Size = UDim2.fromOffset(8, 8)
		selDot.BackgroundColor3 = Color3.new(1, 1, 1)
		selDot.BorderSizePixel = 0
		selDot.Visible = false
		selDot.ZIndex = 52
		selDot.Parent = btn
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = selDot

		local icon = AnimeIcons.CreateImage(btn, meta.ArtKey, {
			Name = "ItemIcon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.44, 0),
			Size = UDim2.fromScale(0.46, 0.46),
			DropShadow = false,
			ZIndex = 49,
		})
		icon.ScaleType = Enum.ScaleType.Fit
		if meta.IconTint then
			icon.ImageColor3 = meta.IconTint:Lerp(Color3.new(1, 1, 1), 0.32)
		end

		local qtyPill = Instance.new("Frame")
		qtyPill.Name = "QtyPill"
		qtyPill.AnchorPoint = Vector2.new(1, 1)
		qtyPill.Position = UDim2.new(1, -6, 1, -24)
		qtyPill.Size = UDim2.fromOffset(0, 18)
		qtyPill.AutomaticSize = Enum.AutomaticSize.X
		qtyPill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
		qtyPill.BackgroundTransparency = 0.22
		qtyPill.BorderSizePixel = 0
		qtyPill.ZIndex = 50
		qtyPill.Parent = btn
		local qCorner = Instance.new("UICorner")
		qCorner.CornerRadius = UDim.new(0, 5)
		qCorner.Parent = qtyPill
		local qPad = Instance.new("UIPadding")
		qPad.PaddingLeft = UDim.new(0, 6)
		qPad.PaddingRight = UDim.new(0, 6)
		qPad.Parent = qtyPill

		local qtyLbl = Instance.new("TextLabel")
		qtyLbl.Name = "QtyLabel"
		qtyLbl.Size = UDim2.fromScale(0, 1)
		qtyLbl.AutomaticSize = Enum.AutomaticSize.X
		qtyLbl.BackgroundTransparency = 1
		qtyLbl.Font = Enum.Font.BuilderSansExtraBold
		qtyLbl.TextSize = 12
		qtyLbl.TextXAlignment = Enum.TextXAlignment.Right
		qtyLbl.TextColor3 = if meta.Source == "Buff" then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextGold
		qtyLbl.Text = "x0"
		qtyLbl.ZIndex = 51
		qtyLbl.Parent = qtyPill

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLabel"
		nameLbl.AnchorPoint = Vector2.new(0, 1)
		nameLbl.Position = UDim2.new(0, 6, 1, -5)
		nameLbl.Size = UDim2.new(1, -12, 0, 16)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.BuilderSansExtraBold
		nameLbl.TextSize = 12
		nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		nameLbl.Text = meta.Name
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 50
		nameLbl.Parent = btn
		GlassPrimitives.ApplyTextStroke(nameLbl, 1.3)

		local itemKey = entry.Key
		UIComponents.BindHoverTooltip(btn, function(): UIComponents.HoverTooltipSpec?
			local liveEntry = currentEntriesByKey[itemKey]
			if not liveEntry then
				return nil
			end
			local liveMeta = liveEntry.Meta
			local _, durs, syncedAt = UIComponents.GetActiveBuffs()
			return {
				Owner = btn,
				Title = liveMeta.Name,
				Subtitle = liveMeta.Category .. "  |  " .. liveMeta.RarityTag,
				SubtitleColor = liveMeta.AccentColor,
				AccentColor = liveMeta.AccentColor,
				IconKey = liveMeta.ArtKey,
				IconTint = liveMeta.IconTint,
				Description = liveMeta.Description,
				Tags = {
					{ Text = liveMeta.RarityTag, Color = liveMeta.AccentColor },
					{ Text = formatCardQuantityText(liveEntry, durs, syncedAt, os.clock()), Color = AnimeTheme.Colors.TextGold },
				},
				FooterText = "Obtain: " .. liveMeta.ObtainHint,
			}
		end)

		local handle: PooledItemCard = {
			Key = entry.Key,
			RootBtn = btn,
			RarityStroke = rStroke,
			SelectedDot = selDot,
			AccentColor = meta.AccentColor,
			PhaseDeg = cardPhase,
			IsHighTier = highTier,
			QtyLabel = qtyLbl,
			BadgeLabel = badgeLbl,
			Meta = meta,
			IsSelected = false,
		}

		btn.Activated:Connect(function()
			playSFX("Button")
			selectedItemKey = entry.Key
			updateSelectionHighlights()
			refreshInspector()
		end)

		cardPoolByKey[entry.Key] = handle
		return handle
	end

	local refresh: (profile: Types.PlayerProfileData?) -> ()

	local function stopBuffTicker()
		if buffTickerThread then
			task.cancel(buffTickerThread)
			buffTickerThread = nil
		end
	end

	local function ensureBuffTicker(hasActiveBuffs: boolean)
		if not hasActiveBuffs or not isPanelVisible then
			stopBuffTicker()
			return
		end
		if buffTickerThread then
			return
		end
		buffTickerThread = task.spawn(function()
			while isPanelVisible do
				task.wait(1.0)
				local allBuffs, durs, syncedAt = UIComponents.GetActiveBuffs()
				local nowClock = os.clock()
				local expiredAny = false
				local anyActive = false

				for _, v in pairs(allBuffs) do
					if type(v) == "number" and v > 0 then
						anyActive = true
						break
					end
				end

				for _, card in ipairs(visibleCards) do
					if card.Meta.Source == "Buff" then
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
					updateInspectorQuantityOnly(currentEntriesByKey[selectedItemKey], durs, syncedAt, nowClock)
				end

				if expiredAny then
					refresh(UIComponents.GetProfile())
				elseif not anyActive then
					buffTickerThread = nil
					return
				end
			end
			buffTickerThread = nil
		end)
	end

	refresh = function(profile: Types.PlayerProfileData?)
		local allEntries, tabCounts, matCount = collectAllOwnedEntries(profile)

		for _, spec in ipairs(TAB_SPECS) do
			local b = tabButtons[spec.Id]
			if b then
				b.SetText(string.format("%s (%d)", spec.ShortLabel, tabCounts[spec.Id] or 0))
			end
		end

		local eqCount = 0
		if profile and profile.Equipments then
			for _ in pairs(profile.Equipments) do
				eqCount += 1
			end
		end
		footerSummaryLabel.Text = string.format("Items: %d  |  Gear: %d/100", matCount, eqCount)

		if not isPanelVisible then
			stopBuffTicker()
			return
		end

		searchClearBtn.Visible = (searchQuery ~= "")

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

		local isEmpty = (#entries == 0)
		emptyStateFrame.Visible = isEmpty
		if isEmpty and emptyActionBtn then
			if searchQuery ~= "" then
				emptyTitleLabel.Text = "No matching items"
				emptySubLabel.Text = string.format('No items match "%s" in %s.', searchQuery, activeTab)
				emptyActionBtn.SetText("Clear Search")
				emptyActionBtn.Button.Visible = true
			elseif activeTab == "Buffs" then
				emptyTitleLabel.Text = "No Active Buffs"
				emptySubLabel.Text = "Activate Luck, Damage, or Speed boosts from Store or Tower blessings."
				emptyActionBtn.SetText("Open Store Boosts")
				emptyActionBtn.Button.Visible = true
			else
				emptyTitleLabel.Text = "No Items Yet"
				emptySubLabel.Text = "Mine ores, defeat Tower Bosses, or open chests to collect materials."
				emptyActionBtn.SetText("Show All Items")
				emptyActionBtn.Button.Visible = (activeTab ~= "All")
			end
		end

		local _, durs, syncedAt = UIComponents.GetActiveBuffs()
		local nowClock = os.clock()
		local visibleSet: { [string]: boolean } = {}
		table.clear(visibleCards)

		for idx, entry in ipairs(entries) do
			local card = getOrCreateCard(entry)
			card.Meta = entry.Meta
			card.RootBtn.Visible = true
			card.RootBtn.LayoutOrder = idx
			card.QtyLabel.Text = formatCardQuantityText(entry, durs, syncedAt, nowClock)
			card.BadgeLabel.Text = entry.Meta.RarityTag

			local nextSelected = (entry.Key == selectedItemKey)
			card.IsSelected = nextSelected
			card.SelectedDot.Visible = nextSelected
			card.RarityStroke.SetRarity(card.AccentColor, nextSelected, card.PhaseDeg, card.IsHighTier)

			visibleSet[entry.Key] = true
			table.insert(visibleCards, card)
		end

		for key, card in pairs(cardPoolByKey) do
			if not visibleSet[key] then
				card.RootBtn.Visible = false
				card.IsSelected = false
				card.SelectedDot.Visible = false
			end
		end

		refreshInspector()
		ensureBuffTicker((tabCounts.Buffs or 0) > 0)
	end

	local function setTab(tab: InventoryTabMode)
		activeTab = tab
		for _, spec in ipairs(TAB_SPECS) do
			local b = tabButtons[spec.Id]
			if b then
				if spec.Id == tab then
					b.SetAccent(spec.ActiveBg, spec.Accent, nil, 1.8, 0.06, Color3.new(1, 1, 1), 0.08)
				else
					b.SetAccent(
						Color3.fromHex("#0B0B10"),
						spec.Accent:Lerp(Color3.fromHex("#2D2D3A"), 0.55),
						nil,
						1.2,
						0.45,
						spec.Accent:Lerp(Color3.fromHex("#CBD5E1"), 0.45),
						0.22
					)
				end
			end
		end
		refresh(UIComponents.GetProfile())
	end

	emptyActionBtn = GlassPrimitives.CreateGlassButton({
		Parent = emptyInner,
		Name = "EmptyStateCTA",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(172, 36),
		Text = "Clear Search",
		TextSize = 14,
		Preset = "Cyan",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 8),
		ZIndex = 50,
		OnClick = function()
			playSFX("Button")
			if searchQuery ~= "" then
				searchQuery = ""
				sb.Text = ""
				refresh(UIComponents.GetProfile())
			elseif activeTab == "Buffs" then
				UIComponents.OpenModal("Store")
			else
				setTab("All")
			end
		end,
	})

	for idx, spec in ipairs(TAB_SPECS) do
		tabButtons[spec.Id] = GlassPrimitives.CreateGlassButton({
			Parent = tabRow,
			Name = "ItemCat_" .. spec.Id,
			LayoutOrder = idx,
			Size = UDim2.fromOffset(spec.Width, 34),
			Text = spec.ShortLabel,
			TextSize = 13,
			FillColor = Color3.fromHex("#0B0B10"),
			BackgroundTransparency = 0.22,
			CornerRadius = UDim.new(0, 8),
			StrokeColor = spec.Accent,
			StrokeThickness = 1.2,
			StrokeTransparency = 0.45,
			ZIndex = 48,
			OnClick = function()
				playSFX("Button")
				setTab(spec.Id)
			end,
		})
	end

	searchClearBtn.Activated:Connect(function()
		playSFX("Button")
		searchQuery = ""
		sb.Text = ""
		refresh(UIComponents.GetProfile())
	end)

	sb:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = sb.Text
		refresh(UIComponents.GetProfile())
	end)

	setTab("All")

	return {
		Root = root,
		SetVisible = function(visible: boolean, subContext: any?)
			isPanelVisible = visible
			root.Visible = visible
			if visible then
				if subContext == "Materials" or subContext == "Forge" or subContext == "Buffs" or subContext == "All" then
					setTab(subContext :: InventoryTabMode)
				else
					refresh(UIComponents.GetProfile())
				end
			else
				UIComponents.HideHoverTooltip()
				stopBuffTicker()
			end
		end,
		Refresh = function(profile: Types.PlayerProfileData?)
			if isPanelVisible then
				refresh(profile)
			end
		end,
	}
end

return ItemsTabPanel

