--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local UITheme = require(script.Parent.Parent.UITheme)
local Palette = UITheme.Palette
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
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
	ActionType: "Gear" | "Units" | "Use",
	Preset: "Gold",
}

type ItemMeta = {
	Key: string,
	Name: string,
	Category: string,
	Tab: InventoryTabMode,
	RarityTag: string,
	AccentColor: Color3,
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

-- Star Rail filter pills: champagne gold fill + OnAccent ink label when active,
-- transparent glass + bright Primary label when idle. Per-tab hue accents are
-- retired; Accent tints the idle label only. Zero text strokes in either state.
local TAB_SPECS: { ItemTabSpec } = {
	{ Id = "All", ShortLabel = "All", Width = 86, Accent = Palette.Text.Primary, ActiveBg = Palette.Accents.Gold.Base },
	{ Id = "Materials", ShortLabel = "Materials", Width = 126, Accent = Palette.Text.Primary, ActiveBg = Palette.Accents.Gold.Base },
	{ Id = "Forge", ShortLabel = "Forge", Width = 110, Accent = Palette.Text.Primary, ActiveBg = Palette.Accents.Gold.Base },
	{ Id = "Buffs", ShortLabel = "Buffs", Width = 104, Accent = Palette.Text.Primary, ActiveBg = Palette.Accents.Gold.Base },
}

local ACTION_GEAR: QuickActionSpec = { Label = "Open Gear", ActionType = "Gear", Preset = "Gold" }
local ACTION_UNITS: QuickActionSpec = { Label = "Open Units", ActionType = "Units", Preset = "Gold" }
local ACTION_USE: QuickActionSpec = { Label = "Use 1", ActionType = "Use", Preset = "Gold" }
local ACTION_OPEN_CRATE: QuickActionSpec = { Label = "Open 1", ActionType = "Use", Preset = "Gold" }

local CATALOG_ORDER: { string } = {
	"DamagePotion_30m",
	"LuckPotion_30m",
	"CoinBooster_30m",
	"TowerTicket",
	"ProtectionScroll",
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
		ArtKey = "Item_CopperOre",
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
		ArtKey = "Item_IronOre",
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
		ArtKey = "Item_MythrilOre",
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
		ArtKey = "Item_CobaltOre",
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
		ArtKey = "Item_CelestialOre",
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
		ArtKey = "Item_VoidCrystal",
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
		AccentColor = Palette.Accents.Gold.Base,
		ArtKey = "Item_SaiyanCore",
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
		AccentColor = Palette.Accents.Magenta.Base,
		ArtKey = "Item_HakiCrystal",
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
		AccentColor = Palette.Accents.Purple.Base,
		ArtKey = "Item_CursedFinger",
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
		AccentColor = Palette.Accents.Cyan.Base,
		ArtKey = "Item_IronHammer",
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
		AccentColor = Palette.Accents.Purple.Base,
		ArtKey = "Item_MasterHammer",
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
		AccentColor = Palette.Accents.Gold.Light,
		ArtKey = "Item_BPlusVoucher",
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
		AccentColor = Palette.Accents.Green.Base,
		ArtKey = "Store_PotentialReset",
		Source = "Buff",
		Description = "Increases Hourly Banner Mythical & rare Unit roll luck while active.",
		ObtainHint = "Store -> Boosts (2x Luck Potion / Server Boost).",
		UsageHint = "Applies automatically whenever you summon on the Hourly Banner.",
		QuickAction = nil,
	},
	DamageBuff = {
		Key = "DamageBuff",
		Name = "Damage Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Palette.Accents.Gold.Base,
		ArtKey = "Stat_DMG",
		Source = "Buff",
		Description = "Amplifies Active Squad damage across all Tower floors.",
		ObtainHint = "Store -> Boosts or Tower Blessing Shrines.",
		UsageHint = "Applies automatically to all Tower combat.",
		QuickAction = nil,
	},
	SpeedBuff = {
		Key = "SpeedBuff",
		Name = "Speed Boost Aura",
		Category = "Active Buff",
		Tab = "Buffs",
		RarityTag = "ACTIVE",
		AccentColor = Palette.Accents.Cyan.Base,
		ArtKey = "Sprint",
		Source = "Buff",
		Description = "Accelerates Active Squad attack cadence and movement speed.",
		ObtainHint = "Timed event boosts or Tower blessings.",
		UsageHint = "Applies automatically during Tower battles.",
		QuickAction = nil,
	},
	DamagePotion_30m = {
		Key = "DamagePotion_30m",
		Name = "Damage Potion (30m)",
		Category = "Consumable",
		Tab = "Buffs",
		RarityTag = "BUFF",
		AccentColor = Palette.Accents.Gold.Base,
		ArtKey = "Item_DamagePotion_30m",
		Source = "Material",
		Description = "Grants +25% Squad Damage for 30 minutes across Tower battles.",
		ObtainHint = "Tower Boss Chests, Events & Daily Rewards.",
		UsageHint = "Click Use 1 to activate the 30-minute Damage Potion timer.",
		QuickAction = ACTION_USE,
	},
	LuckPotion_30m = {
		Key = "LuckPotion_30m",
		Name = "Luck Potion (30m)",
		Category = "Consumable",
		Tab = "Buffs",
		RarityTag = "BUFF",
		AccentColor = Palette.Accents.Green.Base,
		ArtKey = "Item_LuckPotion_30m",
		Source = "Material",
		Description = "Boosts Summon Luck by 1.20x for 30 minutes.",
		ObtainHint = "Tower Boss Chests, Events & Milestones.",
		UsageHint = "Click Use 1 before summoning on the Banner Altar.",
		QuickAction = ACTION_USE,
	},
	CoinBooster_30m = {
		Key = "CoinBooster_30m",
		Name = "Coin Booster (30m)",
		Category = "Consumable",
		Tab = "Buffs",
		RarityTag = "BUFF",
		AccentColor = Palette.Accents.Cyan.Base,
		ArtKey = "Coin",
		Source = "Material",
		Description = "Grants +50% TowerCoin rewards for 30 minutes.",
		ObtainHint = "Tower Boss Chests & Retention Rewards.",
		UsageHint = "Activated automatically from Store or Craft Workshop.",
		QuickAction = nil,
	},
	TowerTicket = {
		Key = "TowerTicket",
		Name = "Tower Ticket",
		Category = "Ticket",
		Tab = "Buffs",
		RarityTag = "TOWER",
		AccentColor = Palette.Accents.Purple.Base,
		ArtKey = "Profile_BestFloor",
		Source = "Material",
		Description = "Grants a bonus Tower entry run charge.",
		ObtainHint = "Boss Drops & Daily Login Rewards.",
		UsageHint = "Consumed when entering bonus Tower runs.",
		QuickAction = ACTION_UNITS,
	},
	ProtectionScroll = {
		Key = "ProtectionScroll",
		Name = "Protection Scroll",
		Category = "Forge Scroll",
		Tab = "Forge",
		RarityTag = "PROTECT",
		AccentColor = Palette.Accents.Cyan.Light,
		ArtKey = "Item_ForgeProtectionScroll",
		Source = "Material",
		Description = "Prevents enhance downgrade on +4, +5, and +6 attempts in Forge.",
		ObtainHint = "Tower Floor 30+ Boss Chests & Events.",
		UsageHint = "Toggle Use Protection inside Blacksmith Forge -> Enhance.",
		QuickAction = ACTION_GEAR,
	},
}

-- Auto-register all 4-chain interconnected items from ItemCatalog so every Raid/Craft/Trait item appears in Inventory.
for _, def in ipairs(ItemCatalog.Items) do
	if not CATALOG[def.Id] then
		local tabMode: InventoryTabMode = if def.Category == "Consumable" or def.Category == "Tactical" or def.Category == "Crate"
			then "Buffs"
			elseif def.Category == "Hammer" or def.Category == "Alloy" then "Forge"
			else "Materials"
		local accent = (Palette.AccentByRarity[def.Rarity] or Palette.Accents.Silver).Base
		local obtain = if #def.Sources > 0 then table.concat(def.Sources, ", ") else "Tower, Raids & Craft Workshop"
		local usage = if #def.UsedIn > 0 then ("Used in: " .. table.concat(def.UsedIn, ", ")) else "Use from Inventory or Craft Workshop."
		local consumableCfg = (GameConfig.Consumables :: any)[def.Id]
		local quickAct: QuickActionSpec? = if consumableCfg and consumableCfg.Target == "Crate"
			then ACTION_OPEN_CRATE
			elseif consumableCfg and (consumableCfg.Target == "Self" or consumableCfg.Target == "BattleSupply") then ACTION_USE
			elseif tabMode == "Forge" then ACTION_GEAR
			elseif def.Id == "StatRerollCrystal" or def.Id == "PotentialScroll" then nil
			else ACTION_UNITS
		CATALOG[def.Id] = {
			Key = def.Id,
			Name = def.Name,
			Category = def.Category,
			Tab = tabMode,
			RarityTag = string.upper(def.Rarity),
			AccentColor = accent,
			ArtKey = def.IconKey,
			Source = "Material",
			Description = def.Description,
			ObtainHint = obtain,
			UsageHint = usage,
			QuickAction = quickAct,
		}
		table.insert(CATALOG_ORDER, def.Id)
	end
end

local USABLE_CONSUMABLES: { [string]: boolean } = {
	DamagePotion_30m = true,
	LuckPotion_30m = true,
	CoinPotion_30m = true,
	SwiftnessElixir_30m = true,
	BossSlayerTonic_30m = true,
	BattleDropPack_Fire = true,
	BattleDropPack_Frost = true,
	BattleDropPack_Storm = true,
	ChapterSupplyCrate = true,
	BossRelicCrate = true,
}

local function _invokeUseConsumable(itemKey: string, onDone: ((boolean, string) -> ())?)
	if not USABLE_CONSUMABLES[itemKey] then
		return
	end
	local reqId = HttpService:GenerateGUID(false)
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.UseConsumable):InvokeServer({
				ItemId = itemKey,
				RequestId = reqId,
			})
		end)
		if ok and type(res) == "table" then
			local success = res.Success == true
			local msg = tostring(res.Message or (if success then "Consumable activated!" else "Cannot use item."))
			UIComponents.ShowToast(msg, if success then "Success" else "Warning")
			if onDone then
				onDone(success, msg)
			end
		else
			UIComponents.ShowToast("Failed to use consumable.", "Error")
			if onDone then
				onDone(false, "Network error")
			end
		end
	end)
end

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
		AccentColor = if isBuff then Palette.Accents.Cyan.Base else Palette.Accents.Silver.Base,
		ArtKey = if isBuff then "Skill" else "Nav_Inventory",
		Source = if isBuff then "Buff" else "Material",
		Description = if isBuff then "Active temporary squad combat/summon blessing." else "Collected adventurer inventory material.",
		ObtainHint = "Earned from World Bosses, Mining, Achievements, or Store.",
		UsageHint = "Used at Lobby Forge, Evolution Altar, or Summoning.",
		QuickAction = if isBuff then nil else ACTION_GEAR,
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

	-- Star Rail shell: cold blue-black glass plate, neutral 1px hairline edge.
	local leftPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "ItemsLeftPanel",
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(0.58, -18, 1, -20),
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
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
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 47,
	})

	AnimeIcons.CreateImage(searchBoxPanel.Frame, "Icon_SearchGlass", {
		Name = "SearchGlassIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Tint = Palette.Text.Muted,
		ZIndex = 49,
	})

	local sb = Instance.new("TextBox")
	sb.Name = "ItemsSearchInput"
	sb.Position = UDim2.fromOffset(34, 0)
	sb.Size = UDim2.new(1, -72, 1, 0)
	sb.BackgroundTransparency = 1
	sb.Font = UITheme.Fonts.Secondary
	sb.TextSize = UITheme.Typography.Scale.Caption.Size
	sb.TextXAlignment = Enum.TextXAlignment.Left
	sb.TextColor3 = Palette.Text.Primary
	-- Bright Secondary placeholder keeps the hint readable on the inset well.
	sb.PlaceholderColor3 = Palette.Text.Secondary
	sb.PlaceholderText = "Search..."
	sb.Text = ""
	sb.ClearTextOnFocus = false
	sb.ZIndex = 49
	sb.Parent = searchBoxPanel.Frame

	local baseSearchStrokeColor = UITheme.StrokePresets.Hairline.Color
	sb.Focused:Connect(function()
		TweenService:Create(searchBoxPanel.Stroke, MOTION_FAST, {
			Color = Palette.Accents.Gold.Base,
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
	-- Secondary control: cold blue-black glass with a thin 1px hairline border.
	searchClearBtn.BackgroundColor3 = Palette.Surfaces.Glass
	searchClearBtn.BackgroundTransparency = 0.2
	searchClearBtn.BorderSizePixel = 0
	searchClearBtn.Font = UITheme.Fonts.Primary
	searchClearBtn.TextSize = UITheme.Typography.Scale.Caption.Size
	searchClearBtn.TextColor3 = Palette.Text.Secondary
	searchClearBtn.Text = "X"
	searchClearBtn.AutoButtonColor = false
	searchClearBtn.Visible = false
	searchClearBtn.ZIndex = 50
	searchClearBtn.Parent = searchBoxPanel.Frame
	local clearCorner = Instance.new("UICorner")
	clearCorner.CornerRadius = UITheme.Radii.Chip
	clearCorner.Parent = searchClearBtn
	local clearStroke = Instance.new("UIStroke")
	clearStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	clearStroke.Color = UITheme.StrokePresets.Hairline.Color
	clearStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
	clearStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
	clearStroke.Parent = searchClearBtn
	-- Was the only interactive control in the hub without hover/press feedback.
	AnimeTheme.AttachInteractiveButton(searchClearBtn, { HoverScale = 1.06 })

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
	gridLayout.CellPadding = UDim2.fromOffset(UITheme.Metrics.GridGap, UITheme.Metrics.GridGap)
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
		local padX = UITheme.Metrics.GridGap
		local cell = math.floor((availW - padX * (cols - 1)) / cols)
		cell = math.clamp(cell, 92, 160)
		gridLayout.CellSize = UDim2.fromOffset(cell, cell)
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateItemGridCellSize)
	task.defer(updateItemGridCellSize)

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, UITheme.Metrics.ListGap)
	gridPad.PaddingBottom = UDim.new(0, UITheme.Metrics.ListGap)
	gridPad.PaddingLeft = UDim.new(0, UITheme.Metrics.ContentInset)
	gridPad.PaddingRight = UDim.new(0, UITheme.Metrics.ContentInset)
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
	emptyTitleLabel.Font = UITheme.Fonts.Primary
	emptyTitleLabel.TextSize = UITheme.Typography.Scale.Price.Size
	emptyTitleLabel.TextColor3 = Palette.Text.Primary
	emptyTitleLabel.Text = "No Items Found"
	emptyTitleLabel.ZIndex = 49
	emptyTitleLabel.Parent = emptyInner

	local emptySubLabel = Instance.new("TextLabel")
	emptySubLabel.LayoutOrder = 2
	emptySubLabel.Size = UDim2.new(1, 0, 0, 0)
	emptySubLabel.AutomaticSize = Enum.AutomaticSize.Y
	emptySubLabel.BackgroundTransparency = 1
	emptySubLabel.Font = UITheme.Fonts.Secondary
	emptySubLabel.TextSize = UITheme.Typography.Scale.Caption.Size
	emptySubLabel.TextWrapped = true
	emptySubLabel.TextColor3 = Palette.Text.Secondary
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
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = baseSearchStrokeColor,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 47,
	})
	local footerSummaryLabel = Instance.new("TextLabel")
	footerSummaryLabel.Position = UDim2.fromOffset(12, 0)
	footerSummaryLabel.Size = UDim2.new(1, -24, 1, 0)
	footerSummaryLabel.BackgroundTransparency = 1
	footerSummaryLabel.Font = UITheme.Fonts.Secondary
	footerSummaryLabel.TextSize = UITheme.Typography.Scale.Caption.Size
	footerSummaryLabel.TextXAlignment = Enum.TextXAlignment.Left
	footerSummaryLabel.TextColor3 = Palette.Text.Secondary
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
		TextSize = UITheme.Typography.Scale.Caption.Size,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UITheme.Radii.Button,
		IconKey = "Equip_Weapon",
		IconSize = 16,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			onOpenGear()
		end,
	})

	-- Star Rail inspector: matching glass plate, neutral hairline edge only.
	local rightPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "ItemsRightInspector",
		Position = UDim2.new(0.58, 6, 0, 8),
		Size = UDim2.new(0.42, -18, 1, -20),
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local inspEmptyLabel = Instance.new("TextLabel")
	inspEmptyLabel.Size = UDim2.new(1, -32, 1, -32)
	inspEmptyLabel.Position = UDim2.fromOffset(16, 16)
	inspEmptyLabel.BackgroundTransparency = 1
	inspEmptyLabel.Font = UITheme.Fonts.Primary
	inspEmptyLabel.TextSize = UITheme.Typography.Scale.Body.Size
	inspEmptyLabel.TextWrapped = true
	inspEmptyLabel.TextColor3 = Palette.Text.Secondary
	inspEmptyLabel.TextStrokeTransparency = 1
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
	header.Size = UDim2.new(1, 0, 0, 102)
	header.BackgroundTransparency = 1
	header.ZIndex = 47
	header.Parent = inspBody

	local inspSlot = GlassPrimitives.CreateGlassPanel(header, {
		Name = "InspectorSlot",
		Size = UDim2.fromOffset(96, 96),
		Position = UDim2.fromOffset(0, 4),
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Slot,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ClipsDescendants = true,
		ZIndex = 48,
	})
	local inspSpotlight = GlassPrimitives.CreateRadialSpotlight(inspSlot.Frame, Palette.Accents.Gold.Base, 49, 0.88, 0.50)
	local inspIconImg = AnimeIcons.CreateImage(inspSlot.Frame, "Nav_Inventory", {
		Name = "InspectorIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(74, 74),
		DropShadow = false,
		ZIndex = 50,
	})
	inspIconImg.ScaleType = Enum.ScaleType.Fit

	local inspNameLabel = Instance.new("TextLabel")
	inspNameLabel.Position = UDim2.fromOffset(108, 2)
	inspNameLabel.Size = UDim2.new(1, -108, 0, 30)
	inspNameLabel.BackgroundTransparency = 1
	inspNameLabel.Font = UITheme.Fonts.Primary
	inspNameLabel.TextSize = UITheme.Typography.Scale.H2.Size
	inspNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	inspNameLabel.TextColor3 = Palette.Text.Primary
	inspNameLabel.TextStrokeTransparency = 1
	inspNameLabel.Text = "Item Name"
	inspNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	inspNameLabel.ZIndex = 48
	inspNameLabel.Parent = header
	GlassPrimitives.ApplyTextConstraint(inspNameLabel, 18, 26)

	local pillRow = Instance.new("Frame")
	pillRow.Name = "InspectorBadgeRow"
	pillRow.Position = UDim2.fromOffset(108, 36)
	pillRow.Size = UDim2.new(1, -108, 0, 28)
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
	catPillFrame.BackgroundColor3 = Palette.Surfaces.Inset
	catPillFrame.BackgroundTransparency = 0.12
	catPillFrame.BorderSizePixel = 0
	catPillFrame.ZIndex = 48
	catPillFrame.Parent = pillRow
	local catCorner = Instance.new("UICorner")
	catCorner.CornerRadius = UITheme.Radii.Chip
	catCorner.Parent = catPillFrame
	local catPad = Instance.new("UIPadding")
	catPad.PaddingLeft = UDim.new(0, 8)
	catPad.PaddingRight = UDim.new(0, 8)
	catPad.Parent = catPillFrame

	local inspCatPill = Instance.new("TextLabel")
	inspCatPill.Size = UDim2.fromScale(0, 1)
	inspCatPill.AutomaticSize = Enum.AutomaticSize.X
	inspCatPill.BackgroundTransparency = 1
	inspCatPill.Font = UITheme.Fonts.Secondary
	inspCatPill.TextSize = UITheme.Typography.Scale.Caption.Size
	inspCatPill.TextColor3 = Palette.Text.Secondary
	inspCatPill.Text = "Category"
	inspCatPill.ZIndex = 49
	inspCatPill.Parent = catPillFrame

	local rarPillFrame = Instance.new("Frame")
	rarPillFrame.Name = "RarityPill"
	rarPillFrame.LayoutOrder = 2
	rarPillFrame.Size = UDim2.fromOffset(0, 24)
	rarPillFrame.AutomaticSize = Enum.AutomaticSize.X
	rarPillFrame.BackgroundColor3 = Palette.Surfaces.Inset
	rarPillFrame.BackgroundTransparency = 0.12
	rarPillFrame.BorderSizePixel = 0
	rarPillFrame.ZIndex = 48
	rarPillFrame.Parent = pillRow
	local rarCorner = Instance.new("UICorner")
	rarCorner.CornerRadius = UITheme.Radii.Chip
	rarCorner.Parent = rarPillFrame
	-- Tier tag: thin 1px tier-colored border (color set per item on refresh).
	local rarStroke = Instance.new("UIStroke")
	rarStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rarStroke.Color = UITheme.StrokePresets.Hairline.Color
	rarStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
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
	inspRarPill.Font = UITheme.Fonts.Primary
	inspRarPill.TextSize = UITheme.Typography.Scale.Caption.Size
	inspRarPill.TextColor3 = Palette.Text.Secondary
	inspRarPill.TextStrokeTransparency = 1
	inspRarPill.Text = "TIER"
	inspRarPill.ZIndex = 49
	inspRarPill.Parent = rarPillFrame

	local inspQtyValueLabel = Instance.new("TextLabel")
	inspQtyValueLabel.Position = UDim2.fromOffset(108, 68)
	inspQtyValueLabel.Size = UDim2.new(1, -108, 0, 26)
	inspQtyValueLabel.BackgroundTransparency = 1
	inspQtyValueLabel.Font = UITheme.Fonts.Primary
	inspQtyValueLabel.TextSize = UITheme.Typography.Scale.H3.Size
	inspQtyValueLabel.TextXAlignment = Enum.TextXAlignment.Left
	inspQtyValueLabel.TextColor3 = Palette.Text.Primary
	inspQtyValueLabel.TextStrokeTransparency = 1
	inspQtyValueLabel.Text = "Owned: 0"
	inspQtyValueLabel.ZIndex = 48
	inspQtyValueLabel.Parent = header

	local detailsScroll = Instance.new("ScrollingFrame")
	detailsScroll.Name = "InspectorDetailsScroll"
	detailsScroll.Position = UDim2.fromOffset(0, 114)
	detailsScroll.Size = UDim2.new(1, 0, 1, -162)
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
		box.BackgroundColor3 = Palette.Surfaces.Inset
		box.BackgroundTransparency = 0.12
		box.BorderSizePixel = 0
		box.ZIndex = 47
		box.Parent = detailsScroll

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UITheme.Radii.Chip
		bCorner.Parent = box

		local bStroke = Instance.new("UIStroke")
		bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bStroke.Color = UITheme.StrokePresets.Hairline.Color
		bStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
		bStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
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
		hdr.Size = UDim2.new(1, 0, 0, 20)
		hdr.BackgroundTransparency = 1
		hdr.Font = UITheme.Fonts.Primary
		hdr.TextSize = UITheme.Typography.Scale.Caption.Size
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
		val.Font = UITheme.Fonts.Secondary
		val.TextSize = UITheme.Typography.Scale.Body.Size
		val.LineHeight = 1.25
		val.TextWrapped = true
		val.TextXAlignment = Enum.TextXAlignment.Left
		val.TextYAlignment = Enum.TextYAlignment.Top
		val.TextColor3 = Palette.Text.Primary
		val.Text = "--"
		val.ZIndex = 49
		val.Parent = box
		return val
	end

	local inspDescLabel = addInfoBox(1, "DESCRIPTION", Palette.Text.Secondary)
	local inspObtainLabel = addInfoBox(2, "HOW TO OBTAIN", Palette.Accents.Cyan.Light)
	local inspUsageLabel = addInfoBox(3, "USAGE", Palette.Accents.Gold.Light)

	local inspQuickActionBtn = GlassPrimitives.CreateGlassButton({
		Parent = inspBody,
		Name = "InspectorQuickActionBtn",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.fromOffset(220, 40),
		Text = "Open Gear",
		TextSize = UITheme.Typography.Scale.Body.Size,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UITheme.Radii.Button,
		ZIndex = 48,
		OnClick = function()
			if not currentQuickAction then
				return
			end
			playSFX("Button")
			if currentQuickAction.ActionType == "Use" and selectedItemKey then
				_invokeUseConsumable(selectedItemKey)
			elseif currentQuickAction.ActionType == "Gear" then
				onOpenGear()
			elseif currentQuickAction.ActionType == "Units" then
				UIComponents.OpenModal("Inventory", "Units")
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
				card.RarityStroke.SetRarity(card.AccentColor, selected, card.PhaseDeg, false)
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
			inspQtyValueLabel.TextColor3 = Palette.Text.Primary
		else
			inspQtyValueLabel.Text = "x" .. AnimeTheme.FormatNumber(entry.Count)
			inspQtyValueLabel.TextColor3 = Palette.Text.Primary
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

		GlassPrimitives.SetRadialSpotlightColor(inspSpotlight, meta.AccentColor)
		-- Star Rail: static thin tier-colored hairline; no rotating gradient
		-- borders, and the inspector panel itself stays neutral.
		for _, ch in ipairs(inspSlot.Stroke:GetChildren()) do
			if ch:IsA("UIGradient") then
				ch:Destroy()
			end
		end
		inspSlot.Stroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
		inspSlot.Stroke.Transparency = 0.1
		inspSlot.SetBorderColor(meta.AccentColor)

		rarStroke.Color = meta.AccentColor
		AnimeIcons.SetImageKey(inspIconImg, meta.ArtKey, false)
		inspIconImg.ImageColor3 = if meta.IconTint then meta.IconTint:Lerp(UITheme.Effects.Bevel.Color, 0.32) else UITheme.Effects.Bevel.Color
		inspNameLabel.Text = meta.Name
		inspCatPill.Text = meta.Category
		inspRarPill.Text = meta.RarityTag
		rarPillFrame.Visible = string.upper(meta.Category) ~= string.upper(meta.RarityTag)
		-- Tier accent stays on the pill border; label text stays bright Secondary.
		inspRarPill.TextColor3 = Palette.Text.Secondary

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
		local cardPhase = ((entry.SortRank - 1) * 45) % 360

		-- Clean cold glass card (no muddy olive tint), thin 1px rarity border.
		local btn = Instance.new("TextButton")
		btn.Name = "ItemCard_" .. entry.Key
		btn.LayoutOrder = entry.SortRank
		btn.BackgroundColor3 = Palette.Surfaces.Card
		btn.BackgroundTransparency = 0.22
		btn.BorderSizePixel = 0
		btn.ClipsDescendants = true
		btn.AutoButtonColor = false
		btn.Selectable = true
		btn.Text = ""
		btn.ZIndex = 47
		btn.Parent = scroll

		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = UITheme.Radii.Slot
		cCorner.Parent = btn

		local rStroke = GlassPrimitives.AttachRarityStroke(btn, meta.AccentColor, UITheme.StrokePresets.Hairline.Thickness, cardPhase, false)
		GlassPrimitives.AttachHoverScale(btn, nil, 1.03)
		GlassPrimitives.CreateRadialSpotlight(btn, meta.AccentColor, 48, 0.84, 0.44)

		local badgeLbl = Instance.new("TextLabel")
		badgeLbl.Name = "BadgeLabel"
		badgeLbl.Position = UDim2.fromOffset(7, 5)
		badgeLbl.Size = UDim2.new(1, -24, 0, 14)
		badgeLbl.BackgroundTransparency = 1
		badgeLbl.Font = UITheme.Fonts.Secondary
		badgeLbl.TextSize = UITheme.Typography.Scale.Micro.Size
		badgeLbl.TextXAlignment = Enum.TextXAlignment.Left
		-- Bright Secondary tag text; the tier accent stays on the card stroke.
		badgeLbl.TextColor3 = Palette.Text.Secondary
		badgeLbl.TextStrokeTransparency = 1
		badgeLbl.Text = meta.RarityTag
		badgeLbl.TextTruncate = Enum.TextTruncate.AtEnd
		badgeLbl.ZIndex = 50
		badgeLbl.Parent = btn

		local selDot = Instance.new("Frame")
		selDot.Name = "SelectedDot"
		selDot.AnchorPoint = Vector2.new(1, 0)
		selDot.Position = UDim2.new(1, -7, 0, 7)
		selDot.Size = UDim2.fromOffset(8, 8)
		selDot.BackgroundColor3 = Palette.Accents.Gold.Base
		selDot.BorderSizePixel = 0
		selDot.Visible = false
		selDot.ZIndex = 52
		selDot.Parent = btn
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UITheme.Radii.Pill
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
			icon.ImageColor3 = meta.IconTint:Lerp(UITheme.Effects.Bevel.Color, 0.32)
		end

		local qtyPill = Instance.new("Frame")
		qtyPill.Name = "QtyPill"
		qtyPill.AnchorPoint = Vector2.new(1, 1)
		qtyPill.Position = UDim2.new(1, -6, 1, -27)
		qtyPill.Size = UDim2.fromOffset(0, 18)
		qtyPill.AutomaticSize = Enum.AutomaticSize.X
		qtyPill.BackgroundColor3 = Palette.Surfaces.InsetDeep
		qtyPill.BackgroundTransparency = 0.15
		qtyPill.BorderSizePixel = 0
		qtyPill.ZIndex = 50
		qtyPill.Parent = btn
		local qCorner = Instance.new("UICorner")
		qCorner.CornerRadius = UITheme.Radii.Chip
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
		qtyLbl.Font = UITheme.Fonts.Primary
		qtyLbl.TextSize = UITheme.Typography.Scale.Caption.Size
		qtyLbl.TextXAlignment = Enum.TextXAlignment.Right
		-- Bright Primary count for materials and buffs alike, zero stroke smudge.
		qtyLbl.TextColor3 = Palette.Text.Primary
		qtyLbl.TextStrokeTransparency = 1
		qtyLbl.Text = "x0"
		qtyLbl.ZIndex = 51
		qtyLbl.Parent = qtyPill

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLabel"
		nameLbl.AnchorPoint = Vector2.new(0, 1)
		nameLbl.Position = UDim2.new(0, 5, 1, -4)
		nameLbl.Size = UDim2.new(1, -10, 0, 20)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = UITheme.Fonts.Primary
		nameLbl.TextSize = UITheme.Typography.Scale.Body.Size
		nameLbl.TextColor3 = Palette.Text.Primary
		nameLbl.Text = meta.Name
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextStrokeTransparency = 1
		nameLbl.ZIndex = 50
		nameLbl.Parent = btn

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
					{ Text = formatCardQuantityText(liveEntry, durs, syncedAt, os.clock()), Color = Palette.Text.Gold },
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
				emptySubLabel.Text = "Use potions from Inventory or Tower blessings to activate buffs."
				emptyActionBtn.SetText("Show All Items")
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
			card.RarityStroke.SetRarity(card.AccentColor, nextSelected, card.PhaseDeg, false)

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
		-- Star Rail pills: champagne gold fill + OnAccent ink label when active
		-- (no text stroke, dark ink stays razor sharp on gold); cold glass +
		-- bright Primary label + 1px neutral edge when idle.
		for _, spec in ipairs(TAB_SPECS) do
			local b = tabButtons[spec.Id]
			if b then
				if spec.Id == tab then
					b.SetAccent(
						spec.ActiveBg,
						Palette.Accents.Gold.Dark,
						nil,
						1,
						0.12,
						Palette.Text.OnAccent,
						0.05
					)
				else
					b.SetAccent(
						Palette.Surfaces.Card,
						Palette.Surfaces.Edge,
						nil,
						1,
						0.45,
						Palette.Text.Primary,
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
		TextSize = UITheme.Typography.Scale.Caption.Size,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UITheme.Radii.Button,
		ZIndex = 50,
		OnClick = function()
			playSFX("Button")
			if searchQuery ~= "" then
				searchQuery = ""
				sb.Text = ""
				refresh(UIComponents.GetProfile())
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
			TextSize = UITheme.Typography.Scale.Caption.Size,
			FillColor = Palette.Surfaces.Glass,
			BackgroundTransparency = 0.3,
			CornerRadius = UITheme.Radii.Chip,
			StrokeColor = Palette.Surfaces.Edge,
			StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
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