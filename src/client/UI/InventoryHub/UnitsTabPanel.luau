--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.Parent.PortraitAndIconRenderer)
local GlassPrimitives = require(script.Parent.GlassPrimitives)
local UnitShowcaseRoom = require(script.Parent.UnitShowcaseRoom)

export type UnitsSubMode = "Units" | "Gear"
export type UnitFilterMode = "All" | "Squad" | "Mythical+" | "DragonBall" | "OnePiece" | "JujutsuKaisen"
export type UnitSortMode = "Power" | "Rarity" | "Level"
export type EquipFilterMode = "All" | "Weapon" | "Necklace"

export type UnitsTabPanelHandle = {
	Root: Frame,
	SetVisible: (visible: boolean, context: any?) -> (),
	SetSubMode: (mode: UnitsSubMode, gearSlotFilter: EquipFilterMode?) -> (),
	Refresh: (profile: Types.PlayerProfileData?) -> (),
	OnClosed: () -> (),
}

type RenderedUnitCardEntry = {
	GUID: string,
	UnitId: string,
	CardButton: TextButton,
	RarityStroke: GlassPrimitives.RarityStrokeHandle,
	RarityName: string,
	PhaseDeg: number,
	PortraitHolder: Frame,
	LVLabel: TextLabel,
	PotBadge: TextLabel,
	EQBadge: Frame,
	LockIcon: ImageLabel,
	DimOverlay: Frame,
	IsEquipped: boolean,
	Attached: boolean,
}

type SquadSlotRef = {
	Index: number,
	Button: TextButton,
	RarityStroke: GlassPrimitives.RarityStrokeHandle,
	Spotlight: Frame,
	PortraitHolder: Frame,
	SlotNumLabel: TextLabel,
	PotLabel: TextLabel,
	LevelLabel: TextLabel,
	EmptyLabel: TextLabel,
	CurrentGUID: string?,
	CurrentUnitId: string?,
	Attached: boolean,
}

local MAX_TOTAL_VIEWPORTS = 17

local RARITY_ORDER: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythical = 6,
	Secret = 7,
	Craft = 8,
}

local RARITY_SHORT_CODE: { [string]: string } = {
	Common = "C",
	Uncommon = "U",
	Rare = "R",
	Epic = "E",
	Legendary = "L",
	Mythical = "M",
	Secret = "S",
	Craft = "CR",
}

local FILTER_ORDER: { UnitFilterMode } = { "All", "Squad", "Mythical+", "DragonBall", "OnePiece", "JujutsuKaisen" }
local FILTER_LABELS: { [UnitFilterMode]: string } = {
	All = "Filter: All",
	Squad = "Filter: Squad",
	["Mythical+"] = "Filter: Myth+",
	DragonBall = "Filter: DBZ",
	OnePiece = "Filter: OP",
	JujutsuKaisen = "Filter: JJK",
}
local FILTER_OPTION_LABELS: { [UnitFilterMode]: string } = {
	All = "All Units",
	Squad = "In Squad",
	["Mythical+"] = "Mythical+",
	DragonBall = "Dragon Ball",
	OnePiece = "One Piece",
	JujutsuKaisen = "Jujutsu Kaisen",
}

local SORT_ORDER: { UnitSortMode } = { "Power", "Rarity", "Level" }
local SORT_LABELS: { [UnitSortMode]: string } = {
	Power = "Sort: Power",
	Rarity = "Sort: Rarity",
	Level = "Sort: Rank",
}
local SORT_OPTION_LABELS: { [UnitSortMode]: string } = {
	Power = "Power",
	Rarity = "Rarity",
	Level = "Rank",
}

local TIER_COLORS: { [number]: { Border: Color3, Bg: Color3, Label: string } } = {
	[1] = { Border = Color3.fromHex("#38BDF8"), Bg = Color3.fromHex("#091926"), Label = "TIER 1 GEAR" },
	[2] = { Border = Color3.fromHex("#C084FC"), Bg = Color3.fromHex("#180C29"), Label = "TIER 2 GEAR" },
	[3] = { Border = Color3.fromHex("#FBBF24"), Bg = Color3.fromHex("#211607"), Label = "TIER 3 GEAR" },
}

local SLOT_ART_KEYS: { [Types.EquipmentSlot]: string } = {
	Weapon = "Equip_Weapon",
	Necklace = "Equip_Necklace",
}

local SLOT_STAT_LABEL: { [Types.EquipmentSlot]: string } = {
	Weapon = "DMG",
	Necklace = "HP",
}

local RANK_SCORE: { [string]: number } = {
	D = 1,
	C = 2,
	B = 3,
	A = 4,
	S = 5,
}

local UnitsTabPanel = {}

local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function clearViewportChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		child:Destroy()
	end
end

local function countDict<V>(tbl: { [string]: V }?): number
	if not tbl then
		return 0
	end
	local count = 0
	for _ in pairs(tbl) do
		count += 1
	end
	return count
end

local function getMaxUnitCapacity(profile: Types.PlayerProfileData): number
	local baseCap = GameConfig.ServerLimits.DefaultUnitBagCapacity or 150
	local ach = StatCalculator.GetAchievementBonuses(profile)
	return baseCap + (ach.ExtraUnitBagSlots or 0)
end

local function getMaxSquadSlots(profile: Types.PlayerProfileData): number
	local base = GameConfig.ServerLimits.DefaultSquadSlots or 4
	local extra = 0
	if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_ExtraSquadSlots == true then
		extra += (GameConfig.ServerLimits.GamepassExtraSquadSlots or 1)
	end
	return base + extra
end

local function buildSquadSet(profile: Types.PlayerProfileData?): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if profile and profile.ActiveSquad then
		for _, guid in ipairs(profile.ActiveSquad) do
			set[guid] = true
		end
	end
	return set
end

local function isUnitInMine(profile: Types.PlayerProfileData?, unitGUID: string): boolean
	if not profile or not profile.MineZones then
		return false
	end
	for _, zone in pairs(profile.MineZones) do
		if zone.AssignedUnitGUIDs then
			for _, assigned in ipairs(zone.AssignedUnitGUIDs) do
				if assigned == unitGUID then
					return true
				end
			end
		end
	end
	return false
end

local function getEquipTierVisual(equip: Types.EquipmentInstance): { Border: Color3, Bg: Color3, Label: string }
	local tier = math.clamp(math.floor(equip.Tier or 1), 1, 3)
	return TIER_COLORS[tier] or TIER_COLORS[1]
end

local function findEquipmentName(equip: Types.EquipmentInstance): string
	local tier = math.clamp(math.floor(equip.Tier or 1), 1, 3)
	local tierCfg = GameConfig.Forge.MaterialTiers[tier]
	if tierCfg and tierCfg.Templates and tierCfg.Templates[equip.Slot] and tierCfg.Templates[equip.Slot].Name then
		return tierCfg.Templates[equip.Slot].Name
	end
	return string.format("Tier %d %s", tier, equip.Slot)
end

local function getEquipSalvageReturn(equip: Types.EquipmentInstance): (number, string, number)
	local tier = math.clamp(math.floor(equip.Tier or 1), 1, 3)
	local tierCfg = GameConfig.Forge.MaterialTiers[tier] or GameConfig.Forge.MaterialTiers[1]
	local enhanceBonus = 1 + 0.35 * math.clamp(equip.EnhanceLevel or 0, 0, GameConfig.ServerLimits.MaxEnhanceLevel)
	local coinReturn = math.floor(tierCfg.SalvageTowerCoin * enhanceBonus + 0.5)
	local oreReturn = math.floor(tierCfg.SalvageOreCount + (equip.EnhanceLevel or 0) * 1.5)
	return coinReturn, tierCfg.SalvageOreId, math.max(1, oreReturn)
end

local function computeUnitSalvageTowerCoin(unit: Types.UnitInstance, soulTowerLevel: number): number
	local def = GameConfig.Units[unit.UnitId]
	local rarity: Types.Rarity = if def then def.Rarity else "Common"
	local baseVal = GameConfig.Gacha.UnitSalvageValues[rarity] or 120
	local levelMult = 1 + 0.04 * math.max(0, (soulTowerLevel or 1) - 1)
	return math.max(50, math.floor(baseVal * levelMult + 0.5))
end

local function findNecklaceEffectText(effectId: string?): string
	if not effectId then
		return "Passive: None"
	end
	for _, eff in ipairs(GameConfig.Forge.NecklaceEffects) do
		if eff.Id == effectId then
			local parts: { string } = {}
			if eff.DamagePct > 0 then
				table.insert(parts, string.format("+%d%% DMG", math.floor(eff.DamagePct * 100)))
			end
			if eff.HPPct > 0 then
				table.insert(parts, string.format("+%d%% HP", math.floor(eff.HPPct * 100)))
			end
			if eff.CritRateBonus > 0 then
				table.insert(parts, string.format("+%d%% Crit", math.floor(eff.CritRateBonus * 100)))
			end
			return string.format("%s (%s)", eff.Name, table.concat(parts, ", "))
		end
	end
	return effectId
end

local function formatPassiveBonusText(def: Types.UnitDefinition?): string
	if not def then
		return "--"
	end
	local pct = math.floor((def.PassiveValue or 0) * 100 + 0.5)
	if def.PassiveType == "DamagePct" then
		return string.format("+%d%% Damage", pct)
	elseif def.PassiveType == "HPPct" then
		return string.format("+%d%% Max HP", pct)
	elseif def.PassiveType == "SpeedPct" then
		return string.format("+%d%% Speed", pct)
	elseif def.PassiveType == "CritRate" then
		return string.format("+%d%% Crit Rate", pct)
	elseif def.PassiveType == "CritDamage" then
		return string.format("+%d%% Crit DMG", pct)
	elseif def.PassiveType == "TowerCoinPct" then
		return string.format("+%d%% TowerCoin", pct)
	end
	return string.format("+%d%% %s", pct, def.PassiveType)
end

local function computeUnitPower(unit: Types.UnitInstance, profile: Types.PlayerProfileData): number
	local stats = StatCalculator.CalculateUnitFinalStats(unit, profile)
	local critFactor = 1 + stats.CritRate * (stats.CritDamage - 1)
	return (stats.Damage * critFactor * 4.0) + (stats.MaxHP * 0.45) + (stats.Speed * 8.0)
end

local function computeEstDPS(stats: StatCalculator.CalculatedUnitStats): number
	local interval = math.clamp(20 / math.max(1, stats.Speed), 0.55, 1.15)
	local critFactor = 1 + stats.CritRate * (stats.CritDamage - 1)
	return math.floor((stats.Damage * critFactor / interval) + 0.5)
end

function UnitsTabPanel.Create(
	parent: Instance,
	playSFX: (string) -> (),
	onOpenCodexSeries: (series: Types.AnimeSeries) -> ()
): UnitsTabPanelHandle
	local root = Instance.new("Frame")
	root.Name = "UnitsTabRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 44
	root.Parent = parent

	local isPanelVisible = false
	local isActionBusy = false
	local subMode: UnitsSubMode = "Units"
	local filterIdx = 1
	local sortIdx = 1
	local searchQuery = ""
	local equipFilter: EquipFilterMode = "All"
	local selectedEquipGUID: string? = nil

	local lastUnitsGridKey = ""
	local lastEquipGridKey = ""
	local lastScrollY = -9999
	local renderedUnitCards: { RenderedUnitCardEntry } = {}
	local hoveredUnitGUID: string? = nil
	local hoverPreviewToken = 0
	local squadSlots: { SquadSlotRef } = {}
	local activeSellPopup: TextButton? = nil
	local activePresetsPopup: TextButton? = nil
	local sellPopupOpen = false

	-- ========================================================================
	-- CENTER STAGE: DRAG-TO-ROTATE HIT AREA + TOWER FALLBACK VIEWPORT + HOTBAR
	-- ========================================================================
	local dragHitArea = Instance.new("TextButton")
	dragHitArea.Name = "CenterDragRotateZone"
	dragHitArea.Position = UDim2.fromScale(0.29, 0)
	dragHitArea.Size = UDim2.fromScale(0.44, 1)
	dragHitArea.BackgroundTransparency = 1
	dragHitArea.Text = ""
	dragHitArea.AutoButtonColor = false
	dragHitArea.ZIndex = 43
	dragHitArea.Parent = root

	local towerFallbackHolder = Instance.new("Frame")
	towerFallbackHolder.Name = "TowerFallbackRigHolder"
	towerFallbackHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	towerFallbackHolder.Position = UDim2.fromScale(0.505, 0.43)
	towerFallbackHolder.Size = UDim2.new(0.36, 0, 0.64, 0)
	towerFallbackHolder.BackgroundTransparency = 1
	towerFallbackHolder.Visible = false
	towerFallbackHolder.ZIndex = 44
	towerFallbackHolder.Parent = root

	local dragHintLabel = Instance.new("TextLabel")
	dragHintLabel.Name = "DragHintLabel"
	dragHintLabel.AnchorPoint = Vector2.new(0.5, 1)
	dragHintLabel.Position = UDim2.new(0.51, 0, 1, -136)
	dragHintLabel.Size = UDim2.fromOffset(146, 20)
	dragHintLabel.BackgroundColor3 = Color3.fromRGB(13, 15, 26)
	dragHintLabel.BackgroundTransparency = 0.55
	dragHintLabel.Font = Enum.Font.BuilderSansBold
	dragHintLabel.TextSize = 12
	dragHintLabel.TextColor3 = Color3.fromRGB(214, 220, 236)
	dragHintLabel.TextTransparency = 0.15
	dragHintLabel.Text = "Drag 360"
	dragHintLabel.ZIndex = 45
	dragHintLabel.Parent = root
	local dhC = Instance.new("UICorner")
	dhC.CornerRadius = UDim.new(0.5, 0)
	dhC.Parent = dragHintLabel
	GlassPrimitives.ApplyTextStroke(dragHintLabel, 1.2, Color3.fromRGB(5, 4, 10))
	dragHintLabel.Parent = root

	-- Pointer drag logic for 3D unit showcase
	local isPointerDragging = false
	local lastPointerX = 0
	dragHitArea.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if UnitShowcaseRoom.IsCameraStageAvailable() then
				isPointerDragging = true
				lastPointerX = input.Position.X
				UnitShowcaseRoom.BeginDrag()
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not isPointerDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local dx = input.Position.X - lastPointerX
			lastPointerX = input.Position.X
			UnitShowcaseRoom.UpdateDrag(dx)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isPointerDragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			isPointerDragging = false
			UnitShowcaseRoom.EndDrag()
		end
	end)

	-- Bottom-Center Squad Hotbar
	local hotbarPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "SquadHotbarPanel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.51, 0, 1, -12),
		Size = UDim2.fromOffset(370, 118),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ZIndex = 47,
	})

	local hotbarTitle = Instance.new("TextLabel")
	hotbarTitle.Position = UDim2.fromOffset(14, 8)
	hotbarTitle.Size = UDim2.new(1, -28, 0, 18)
	hotbarTitle.BackgroundTransparency = 1
	hotbarTitle.Font = Enum.Font.BuilderSansExtraBold
	hotbarTitle.TextSize = 13
	hotbarTitle.TextXAlignment = Enum.TextXAlignment.Left
	hotbarTitle.TextColor3 = AnimeTheme.Colors.TextSecondary
	hotbarTitle.Text = "SQUAD (0/4)"
	hotbarTitle.ZIndex = 48
	hotbarTitle.Parent = hotbarPanel.Frame
	GlassPrimitives.ApplyTextStroke(hotbarTitle, 1.2, AnimeTheme.Colors.StrokeBlack)

	local hotbarSlotsRow = Instance.new("Frame")
	hotbarSlotsRow.AnchorPoint = Vector2.new(0.5, 0)
	hotbarSlotsRow.Position = UDim2.new(0.5, 0, 0, 30)
	hotbarSlotsRow.Size = UDim2.new(1, -24, 0, 78)
	hotbarSlotsRow.BackgroundTransparency = 1
	hotbarSlotsRow.ZIndex = 48
	hotbarSlotsRow.Parent = hotbarPanel.Frame

	local hotbarLayout = Instance.new("UIListLayout")
	hotbarLayout.FillDirection = Enum.FillDirection.Horizontal
	hotbarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	hotbarLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	hotbarLayout.Padding = UDim.new(0, 10)
	hotbarLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hotbarLayout.Parent = hotbarSlotsRow

	-- ========================================================================
	-- LEFT COLUMN (29%): SEARCH, SUB-MODE, FILTER/SORT, GRID / GEAR, FOOTER
	-- ========================================================================
	local leftPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "UnitsLeftColumn",
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(0.29, -12, 1, -18),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 46,
	})

	-- Row 1: Search Box + Sub-mode toggle ("Units" | "Gear")
	local topRow1 = Instance.new("Frame")
	topRow1.Position = UDim2.fromOffset(12, 12)
	topRow1.Size = UDim2.new(1, -24, 0, 32)
	topRow1.BackgroundTransparency = 1
	topRow1.ZIndex = 47
	topRow1.Parent = leftPanel.Frame

	local searchPanel = GlassPrimitives.CreateGlassPanel(topRow1, {
		Name = "SearchPanel",
		Size = UDim2.new(1, -126, 1, 0),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 6),
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ZIndex = 47,
	})
	AnimeIcons.CreateImage(searchPanel.Frame, "Icon_SearchGlass", {
		Name = "SearchIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(15, 15),
		ZIndex = 49,
	})
	local searchInput = Instance.new("TextBox")
	searchInput.Name = "UnitsSearchInput"
	searchInput.Position = UDim2.fromOffset(30, 0)
	searchInput.Size = UDim2.new(1, -38, 1, 0)
	searchInput.BackgroundTransparency = 1
	searchInput.Font = Enum.Font.BuilderSansBold
	searchInput.TextSize = 14
	searchInput.TextXAlignment = Enum.TextXAlignment.Left
	searchInput.TextColor3 = AnimeTheme.Colors.TextPrimary
	searchInput.PlaceholderColor3 = Color3.fromRGB(148, 156, 174)
	searchInput.PlaceholderText = "Search..."
	searchInput.Text = ""
	searchInput.ClearTextOnFocus = false
	searchInput.ZIndex = 49
	searchInput.Parent = searchPanel.Frame

	local subUnitsBtn: GlassPrimitives.GlassButtonHandle
	local subGearBtn: GlassPrimitives.GlassButtonHandle

	-- Row 2 (Units): Enlarged Filter + Sort dropdown triggers
	local unitsControlsRow = Instance.new("Frame")
	unitsControlsRow.Position = UDim2.fromOffset(12, 50)
	unitsControlsRow.Size = UDim2.new(1, -24, 0, 44)
	unitsControlsRow.BackgroundTransparency = 1
	unitsControlsRow.ZIndex = 47
	unitsControlsRow.Parent = leftPanel.Frame

	local filterBtn: GlassPrimitives.GlassButtonHandle
	local sortBtn: GlassPrimitives.GlassButtonHandle
	local setFilterSortOpen: ((open: boolean) -> ())? = nil

	-- Row 2 (Gear): Slot filter pills
	local gearControlsRow = Instance.new("Frame")
	gearControlsRow.Position = UDim2.fromOffset(12, 50)
	gearControlsRow.Size = UDim2.new(1, -24, 0, 28)
	gearControlsRow.BackgroundTransparency = 1
	gearControlsRow.Visible = false
	gearControlsRow.ZIndex = 47
	gearControlsRow.Parent = leftPanel.Frame

	local gearCtrlLayout = Instance.new("UIListLayout")
	gearCtrlLayout.FillDirection = Enum.FillDirection.Horizontal
	gearCtrlLayout.Padding = UDim.new(0, 6)
	gearCtrlLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gearCtrlLayout.Parent = gearControlsRow

	local gearFilterButtons: { [EquipFilterMode]: GlassPrimitives.GlassButtonHandle } = {}

	-- Units Grid Container (strict 12px inner padding + #060608 obsidian bokeh grid host)
	local unitsViewContainer = Instance.new("Frame")
	unitsViewContainer.Name = "UnitsGridView"
	unitsViewContainer.Position = UDim2.fromOffset(12, 100)
	unitsViewContainer.Size = UDim2.new(1, -24, 1, -112)
	unitsViewContainer.BackgroundTransparency = 1
	unitsViewContainer.ZIndex = 46
	unitsViewContainer.Parent = leftPanel.Frame

	local gridHost = Instance.new("Frame")
	gridHost.Name = "UnitsGridObsidianHost"
	gridHost.Position = UDim2.fromOffset(0, 0)
	gridHost.Size = UDim2.new(1, 0, 1, -104)
	gridHost.BackgroundColor3 = Color3.fromHex("#060608")
	gridHost.BackgroundTransparency = 0.08
	gridHost.BorderSizePixel = 0
	gridHost.ClipsDescendants = true
	gridHost.ZIndex = 46
	gridHost.Parent = unitsViewContainer
	local ghCorner = Instance.new("UICorner")
	ghCorner.CornerRadius = UDim.new(0, 8)
	ghCorner.Parent = gridHost
	local ghStroke = Instance.new("UIStroke")
	ghStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ghStroke.Color = Color3.fromHex("#2D2D3A")
	ghStroke.Thickness = 1.0
	ghStroke.Transparency = 0.35
	ghStroke.Parent = gridHost

	local unitsScroll = Instance.new("ScrollingFrame")
	unitsScroll.Name = "UnitsGridScroll"
	unitsScroll.Position = UDim2.fromScale(0, 0)
	unitsScroll.Size = UDim2.fromScale(1, 1)
	unitsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	unitsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	unitsScroll.ZIndex = 48
	unitsScroll.Parent = gridHost
	GlassPrimitives.StyleScrollFrame(unitsScroll)

	-- Large crisp 3-column 1:1 square unit grid (divides by ModalLayer UIScale for exact pixel-tight 6px gaps)
	local uGridLayout = Instance.new("UIGridLayout")
	uGridLayout.CellSize = UDim2.fromOffset(132, 132)
	uGridLayout.CellPadding = UDim2.fromOffset(6, 6)
	uGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	uGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	uGridLayout.Parent = unitsScroll

	local function syncVerticalUnitCellHeight()
		if unitsScroll.AbsoluteSize.X > 40 then
			local modalLayer = UIComponents.GetModalLayer()
			local scObj = modalLayer:FindFirstChildOfClass("UIScale")
			local sc = if scObj and scObj.Scale > 0.1 then scObj.Scale else 1
			local logicalW = unitsScroll.AbsoluteSize.X / sc
			local innerW = logicalW - 14
			local cellPx = math.max(96, math.floor((innerW - 12) / 3))
			uGridLayout.CellSize = UDim2.fromOffset(cellPx, cellPx)
		end
	end

	local uGridPad = Instance.new("UIPadding")
	uGridPad.PaddingTop = UDim.new(0, 6)
	uGridPad.PaddingBottom = UDim.new(0, 10)
	uGridPad.PaddingLeft = UDim.new(0, 5)
	uGridPad.PaddingRight = UDim.new(0, 5)
	uGridPad.Parent = unitsScroll

	-- Units Left Footer (96px footer with generous hover-safe spacing)
	local unitsFooter = Instance.new("Frame")
	unitsFooter.Name = "UnitsLeftFooter"
	unitsFooter.AnchorPoint = Vector2.new(0, 1)
	unitsFooter.Position = UDim2.new(0, 0, 1, 0)
	unitsFooter.Size = UDim2.new(1, 0, 0, 96)
	unitsFooter.BackgroundTransparency = 1
	unitsFooter.ZIndex = 47
	unitsFooter.Parent = unitsViewContainer

	local capBox = GlassPrimitives.CreateGlassPanel(unitsFooter, {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, -122, 0, 34),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 6),
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ZIndex = 47,
	})
	AnimeIcons.CreateImage(capBox.Frame, AnimeIcons.NavigationKeys.Inventory, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 48,
	})
	local capacityLabel = Instance.new("TextLabel")
	capacityLabel.Position = UDim2.fromOffset(34, 0)
	capacityLabel.Size = UDim2.new(1, -42, 1, 0)
	capacityLabel.BackgroundTransparency = 1
	capacityLabel.Font = Enum.Font.BuilderSansBold
	capacityLabel.TextSize = 14
	capacityLabel.TextXAlignment = Enum.TextXAlignment.Left
	capacityLabel.TextColor3 = AnimeTheme.Colors.TextPrimary
	capacityLabel.Text = "Units: 0 / 150"
	capacityLabel.ZIndex = 48
	capacityLabel.Parent = capBox.Frame
	GlassPrimitives.ApplyTextConstraint(capacityLabel, 11, 14)

	-- Gear View Container (Grid + Embedded Gear Inspector, 12px inner padding)
	local gearViewContainer = Instance.new("Frame")
	gearViewContainer.Name = "GearGridView"
	gearViewContainer.Position = UDim2.fromOffset(12, 88)
	gearViewContainer.Size = UDim2.new(1, -24, 1, -100)
	gearViewContainer.BackgroundTransparency = 1
	gearViewContainer.Visible = false
	gearViewContainer.ZIndex = 46
	gearViewContainer.Parent = leftPanel.Frame

	local gearScroll = Instance.new("ScrollingFrame")
	gearScroll.Name = "GearGridScroll"
	gearScroll.Position = UDim2.fromOffset(0, 0)
	gearScroll.Size = UDim2.new(1, 0, 1, -142)
	gearScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gearScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	gearScroll.ZIndex = 47
	gearScroll.Parent = gearViewContainer
	GlassPrimitives.StyleScrollFrame(gearScroll)

	local gGridLayout = Instance.new("UIGridLayout")
	gGridLayout.CellSize = UDim2.new(0.308, 0, 0, 96)
	gGridLayout.CellPadding = UDim2.new(0.032, 0, 0, 8)
	gGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gGridLayout.Parent = gearScroll

	local gGridPad = Instance.new("UIPadding")
	gGridPad.PaddingTop = UDim.new(0, 6)
	gGridPad.PaddingBottom = UDim.new(0, 8)
	gGridPad.PaddingLeft = UDim.new(0, 6)
	gGridPad.PaddingRight = UDim.new(0, 6)
	gGridPad.Parent = gearScroll

	local gearInspector = GlassPrimitives.CreateGlassPanel(gearViewContainer, {
		Name = "GearEmbeddedInspector",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 2, 1, -2),
		Size = UDim2.new(1, -4, 0, 134),
		BackgroundColor = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.42,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Equipment.Neon,
		StrokeThickness = 1.2,
		StrokeTransparency = 0.35,
		ZIndex = 48,
	})

	local gearIconSlot = GlassPrimitives.CreateGlassPanel(gearInspector.Frame, {
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor = Color3.fromHex("#08080D"),
		BackgroundTransparency = 0.14,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Equipment.Neon,
		StrokeThickness = 1.6,
		StrokeTransparency = 0.12,
		ClipsDescendants = true,
		ZIndex = 49,
	})
	local gearInspectorSpotlight = GlassPrimitives.CreateRadialSpotlight(gearIconSlot.Frame, AnimeTheme.Colors.Equipment.Neon, 49, 0.88, 0.50)
	local gearDetailIconImg = AnimeIcons.CreateImage(gearIconSlot.Frame, "Equip_Weapon", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.80, 0.80),
		ZIndex = 50,
	})

	local gearDetailName = Instance.new("TextLabel")
	gearDetailName.Position = UDim2.fromOffset(74, 8)
	gearDetailName.Size = UDim2.new(1, -84, 0, 18)
	gearDetailName.BackgroundTransparency = 1
	gearDetailName.Font = Enum.Font.BuilderSansExtraBold
	gearDetailName.TextSize = 14
	gearDetailName.TextXAlignment = Enum.TextXAlignment.Left
	gearDetailName.TextColor3 = AnimeTheme.Colors.TextPrimary
	gearDetailName.Text = "Select Equipment"
	gearDetailName.TextTruncate = Enum.TextTruncate.AtEnd
	gearDetailName.ZIndex = 49
	gearDetailName.Parent = gearInspector.Frame
	GlassPrimitives.ApplyTextConstraint(gearDetailName, 9, 14)

	local gearDetailStat = Instance.new("TextLabel")
	gearDetailStat.Position = UDim2.fromOffset(74, 27)
	gearDetailStat.Size = UDim2.new(1, -84, 0, 16)
	gearDetailStat.BackgroundTransparency = 1
	gearDetailStat.Font = Enum.Font.BuilderSansExtraBold
	gearDetailStat.TextSize = 12
	gearDetailStat.TextXAlignment = Enum.TextXAlignment.Left
	gearDetailStat.TextColor3 = AnimeTheme.Colors.TextGreen
	gearDetailStat.Text = "--"
	gearDetailStat.TextTruncate = Enum.TextTruncate.AtEnd
	gearDetailStat.ZIndex = 49
	gearDetailStat.Parent = gearInspector.Frame

	local gearDetailBonus = Instance.new("TextLabel")
	gearDetailBonus.Position = UDim2.fromOffset(74, 44)
	gearDetailBonus.Size = UDim2.new(1, -84, 0, 15)
	gearDetailBonus.BackgroundTransparency = 1
	gearDetailBonus.Font = Enum.Font.BuilderSansBold
	gearDetailBonus.TextSize = 10
	gearDetailBonus.TextXAlignment = Enum.TextXAlignment.Left
	gearDetailBonus.TextColor3 = AnimeTheme.Colors.TextSecondary
	gearDetailBonus.Text = ""
	gearDetailBonus.TextTruncate = Enum.TextTruncate.AtEnd
	gearDetailBonus.ZIndex = 49
	gearDetailBonus.Parent = gearInspector.Frame

	local gearDetailOwner = Instance.new("TextLabel")
	gearDetailOwner.Position = UDim2.fromOffset(10, 70)
	gearDetailOwner.Size = UDim2.new(1, -20, 0, 15)
	gearDetailOwner.BackgroundTransparency = 1
	gearDetailOwner.Font = Enum.Font.BuilderSansBold
	gearDetailOwner.TextSize = 11
	gearDetailOwner.TextXAlignment = Enum.TextXAlignment.Left
	gearDetailOwner.TextColor3 = AnimeTheme.Colors.TextGold
	gearDetailOwner.Text = ""
	gearDetailOwner.TextTruncate = Enum.TextTruncate.AtEnd
	gearDetailOwner.ZIndex = 49
	gearDetailOwner.Parent = gearInspector.Frame

	-- ========================================================================
	-- RIGHT COLUMN (27%): FLOATING PASSIVE/CODEX STRIP + STATS PANEL + ACTIONS
	-- ========================================================================
	local rightPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "UnitsStatsPanel",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 6),
		Size = UDim2.new(0.27, -12, 1, -18),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = false,
		ZIndex = 46,
	})

	-- Top Rarity Glow Wash inside StatsPanel (clipped inside cornered header mask)
	local headerWashClip = Instance.new("Frame")
	headerWashClip.Name = "HeaderRarityWashClip"
	headerWashClip.Size = UDim2.new(1, 0, 0, 80)
	headerWashClip.BackgroundTransparency = 1
	headerWashClip.ClipsDescendants = true
	headerWashClip.ZIndex = 46
	headerWashClip.Parent = rightPanel.Frame

	local rarityTopWash = Instance.new("Frame")
	rarityTopWash.Name = "RarityTopWash"
	rarityTopWash.Size = UDim2.fromScale(1, 1)
	rarityTopWash.BackgroundColor3 = AnimeTheme.Colors.Rarity.Common.Main
	rarityTopWash.BackgroundTransparency = 0.82
	rarityTopWash.BorderSizePixel = 0
	rarityTopWash.ZIndex = 46
	rarityTopWash.Parent = headerWashClip
	local washCorner = Instance.new("UICorner")
	washCorner.CornerRadius = UDim.new(0, 12)
	washCorner.Parent = rarityTopWash
	local washGrad = Instance.new("UIGradient")
	washGrad.Rotation = 90
	washGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	washGrad.Parent = rarityTopWash

	-- Floating Passive & Codex Strip directly left-adjacent to top of StatsPanel
	local codexStrip = GlassPrimitives.CreateGlassPanel(rightPanel.Frame, {
		Name = "PassiveCodexStrip",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(-12, 6),
		Size = UDim2.fromOffset(244, 100),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 47,
	})
	AnimeIcons.CreateImage(codexStrip.Frame, "Skill", {
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.fromOffset(19, 19),
		Tint = Color3.fromRGB(226, 232, 240),
		DropShadow = false,
		ZIndex = 48,
	})
	local passiveTitleLbl = Instance.new("TextLabel")
	passiveTitleLbl.Position = UDim2.fromOffset(36, 9)
	passiveTitleLbl.Size = UDim2.new(1, -72, 0, 22)
	passiveTitleLbl.BackgroundTransparency = 1
	passiveTitleLbl.Font = Enum.Font.BuilderSansExtraBold
	passiveTitleLbl.TextSize = 16
	passiveTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	passiveTitleLbl.TextColor3 = AnimeTheme.Colors.TextGold
	passiveTitleLbl.Text = "Passive"
	passiveTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	passiveTitleLbl.ZIndex = 48
	passiveTitleLbl.Parent = codexStrip.Frame
	GlassPrimitives.ApplyTextConstraint(passiveTitleLbl, 10, 16)
	GlassPrimitives.ApplyDropShadow(passiveTitleLbl, 2, 0.45)

	local passiveBonusLbl = Instance.new("TextLabel")
	passiveBonusLbl.Position = UDim2.fromOffset(12, 36)
	passiveBonusLbl.Size = UDim2.new(1, -24, 0, 18)
	passiveBonusLbl.BackgroundTransparency = 1
	passiveBonusLbl.Font = Enum.Font.BuilderSansBold
	passiveBonusLbl.TextSize = 13
	passiveBonusLbl.TextXAlignment = Enum.TextXAlignment.Left
	passiveBonusLbl.TextColor3 = AnimeTheme.Colors.TextCyan
	passiveBonusLbl.Text = "+0% Bonus"
	passiveBonusLbl.TextTruncate = Enum.TextTruncate.AtEnd
	passiveBonusLbl.ZIndex = 48
	passiveBonusLbl.Parent = codexStrip.Frame

	local codexJumpBtn = GlassPrimitives.CreateGlassButton({
		Parent = codexStrip.Frame,
		Name = "CodexJumpBtn",
		Position = UDim2.fromOffset(12, 60),
		Size = UDim2.new(1, -24, 0, 28),
		Text = "Codex",
		TextSize = 13,
		FillColor = Color3.fromRGB(28, 16, 52),
		BackgroundTransparency = 0.14,
		StrokeColor = AnimeTheme.Colors.Units.Neon,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.40,
		IconKey = "Index",
		IconSize = 16,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			local prof = UIComponents.GetProfile()
			local g = UIComponents.GetSelectedUnitGUID()
			local u = if prof and g and prof.Units then prof.Units[g] else nil
			local def = if u then GameConfig.Units[u.UnitId] else nil
			local targetSeries: Types.AnimeSeries = if def then def.Series else "DragonBall"
			onOpenCodexSeries(targetSeries)
		end,
	})

	local isCodexCollapsed = false
	local codexToggleBtn = Instance.new("TextButton")
	codexToggleBtn.Name = "CodexToggleBtn"
	codexToggleBtn.AnchorPoint = Vector2.new(1, 0)
	codexToggleBtn.Position = UDim2.new(1, -8, 0, 8)
	codexToggleBtn.Size = UDim2.fromOffset(22, 22)
	codexToggleBtn.BackgroundColor3 = Color3.fromHex("#0B0B10")
	codexToggleBtn.BackgroundTransparency = 0.08
	codexToggleBtn.BorderSizePixel = 0
	codexToggleBtn.AutoButtonColor = false
	codexToggleBtn.Font = Enum.Font.BuilderSansExtraBold
	codexToggleBtn.TextSize = 14
	codexToggleBtn.TextColor3 = AnimeTheme.Colors.TextGold
	codexToggleBtn.Text = "-"
	codexToggleBtn.ZIndex = 50
	codexToggleBtn.Parent = codexStrip.Frame
	AnimeTheme.AddCorner(codexToggleBtn, UDim.new(0, 6))
	local ctStroke = AnimeTheme.AddGlassStroke(codexToggleBtn, AnimeTheme.Colors.Divider, 1.2, 0.25)
	AnimeTheme.AttachCardHoverSnap(codexToggleBtn, ctStroke)

	local activeCodexTween: Tween? = nil
	codexToggleBtn.Activated:Connect(function()
		playSFX("Button")
		isCodexCollapsed = not isCodexCollapsed
		codexToggleBtn.Text = if isCodexCollapsed then "+" else "-"
		passiveBonusLbl.Visible = not isCodexCollapsed
		codexJumpBtn.Button.Visible = not isCodexCollapsed
		local targetSize = if isCodexCollapsed then UDim2.fromOffset(186, 38) else UDim2.fromOffset(244, 100)
		if activeCodexTween then
			activeCodexTween:Cancel()
		end
		local tween = TweenService:Create(
			codexStrip.Frame,
			TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
			{ Size = targetSize }
		)
		activeCodexTween = tween
		tween:Play()
	end)

	local statsEmptyLabel = Instance.new("TextLabel")
	statsEmptyLabel.Size = UDim2.fromScale(1, 1)
	statsEmptyLabel.BackgroundTransparency = 1
	statsEmptyLabel.Font = Enum.Font.BuilderSansExtraBold
	statsEmptyLabel.TextSize = 17
	statsEmptyLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	statsEmptyLabel.Text = "Summon a Unit to inspect!"
	statsEmptyLabel.ZIndex = 48
	statsEmptyLabel.Parent = rightPanel.Frame

	local statsBody = Instance.new("Frame")
	statsBody.Size = UDim2.fromScale(1, 1)
	statsBody.BackgroundTransparency = 1
	statsBody.Visible = false
	statsBody.ZIndex = 47
	statsBody.Parent = rightPanel.Frame

	local statsPad = Instance.new("UIPadding")
	statsPad.PaddingTop = UDim.new(0, 12)
	statsPad.PaddingBottom = UDim.new(0, 12)
	statsPad.PaddingLeft = UDim.new(0, 14)
	statsPad.PaddingRight = UDim.new(0, 14)
	statsPad.Parent = statsBody

	-- Header inside StatsPanel
	local unitNameLbl = Instance.new("TextLabel")
	unitNameLbl.Position = UDim2.fromOffset(0, 0)
	unitNameLbl.Size = UDim2.new(1, 0, 0, 32)
	unitNameLbl.BackgroundTransparency = 1
	unitNameLbl.Font = Enum.Font.BuilderSansExtraBold
	unitNameLbl.TextSize = 28
	unitNameLbl.TextXAlignment = Enum.TextXAlignment.Left
	unitNameLbl.TextColor3 = Color3.new(1, 1, 1)
	unitNameLbl.Text = "Unit Name"
	unitNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	unitNameLbl.ZIndex = 48
	unitNameLbl.Parent = statsBody
	GlassPrimitives.ApplyTextConstraint(unitNameLbl, 18, 30)
	GlassPrimitives.ApplyDropShadow(unitNameLbl, 2, 0.45)

	local headerBadgesRow = Instance.new("Frame")
	headerBadgesRow.Position = UDim2.fromOffset(0, 34)
	headerBadgesRow.Size = UDim2.new(1, 0, 0, 24)
	headerBadgesRow.BackgroundTransparency = 1
	headerBadgesRow.ZIndex = 48
	headerBadgesRow.Parent = statsBody

	local hbLayout = Instance.new("UIListLayout")
	hbLayout.FillDirection = Enum.FillDirection.Horizontal
	hbLayout.Padding = UDim.new(0, 5)
	hbLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hbLayout.Parent = headerBadgesRow

	local function makeHeaderPill(
		order: number,
		width: number,
		bgCol: Color3,
		bgTrans: number,
		strokeCol: Color3,
		strokeThick: number,
		strokeTrans: number
	): (GlassPrimitives.GlassPanelHandle, TextLabel)
		local p = GlassPrimitives.CreateGlassPanel(headerBadgesRow, {
			Size = UDim2.fromOffset(width, 24),
			LayoutOrder = order,
			BackgroundColor = bgCol,
			BackgroundTransparency = bgTrans,
			CornerRadius = UDim.new(0, 5),
			StrokeColor = strokeCol,
			StrokeThickness = strokeThick,
			StrokeTransparency = strokeTrans,
			ZIndex = 48,
		})
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(4, 0)
		lbl.Size = UDim2.new(1, -8, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansExtraBold
		lbl.TextSize = 13
		lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		lbl.Text = "--"
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.ZIndex = 49
		lbl.Parent = p.Frame
		GlassPrimitives.ApplyTextConstraint(lbl, 9, 13)
		GlassPrimitives.ApplyTextStroke(lbl, 1.4, Color3.fromRGB(5, 4, 10))
		return p, lbl
	end

	local neutralBg = Color3.fromRGB(40, 42, 52)
	local neutralStroke = Color3.fromRGB(160, 168, 182)
	local rarBadgePanel, rarBadgeLbl = makeHeaderPill(1, 80, Color3.fromRGB(0, 0, 0), 0.72, AnimeTheme.Colors.Units.Neon, 1.4, 0.10)
	local seriesBadgePanel, seriesBadgeLbl = makeHeaderPill(2, 92, neutralBg, 0.60, neutralStroke, 1.0, 0.55)
	local potBadgePanel, potBadgeLbl = makeHeaderPill(3, 58, neutralBg, 0.35, AnimeTheme.Colors.Potential.S, 1.5, 0.08)
	local potTextGrad = Instance.new("UIGradient")
	potTextGrad.Name = "PotTextGlowGrad"
	potTextGrad.Rotation = 90
	potTextGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), AnimeTheme.Colors.Potential.S)
	potTextGrad.Parent = potBadgeLbl

	local potGlowAura = Instance.new("Frame")
	potGlowAura.Name = "PotBadgeOuterGlow"
	potGlowAura.AnchorPoint = Vector2.new(0.5, 0.5)
	potGlowAura.Position = UDim2.fromScale(0.5, 0.5)
	potGlowAura.Size = UDim2.new(1, 6, 1, 6)
	potGlowAura.BackgroundColor3 = AnimeTheme.Colors.Potential.S
	potGlowAura.BackgroundTransparency = 0.78
	potGlowAura.BorderSizePixel = 0
	potGlowAura.ZIndex = 47
	potGlowAura.Parent = potBadgePanel.Frame
	AnimeTheme.AddCorner(potGlowAura, UDim.new(0, 7))
	local stageBadgePanel, stageBadgeLbl = makeHeaderPill(4, 58, neutralBg, 0.60, neutralStroke, 1.0, 0.55)

	-- Soul Level Bar
	local soulLeftLbl = Instance.new("TextLabel")
	soulLeftLbl.Position = UDim2.fromOffset(0, 63)
	soulLeftLbl.Size = UDim2.new(0.48, 0, 0, 17)
	soulLeftLbl.BackgroundTransparency = 1
	soulLeftLbl.Font = Enum.Font.BuilderSansExtraBold
	soulLeftLbl.TextSize = 15
	soulLeftLbl.TextXAlignment = Enum.TextXAlignment.Left
	soulLeftLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	soulLeftLbl.Text = "Lv. 1 / 60"
	soulLeftLbl.ZIndex = 48
	soulLeftLbl.Parent = statsBody
	GlassPrimitives.ApplyTextStroke(soulLeftLbl, 1.4, Color3.fromRGB(5, 4, 10))

	local soulRightLbl = Instance.new("TextLabel")
	soulRightLbl.Position = UDim2.new(0.48, 0, 0, 63)
	soulRightLbl.Size = UDim2.new(0.52, 0, 0, 17)
	soulRightLbl.BackgroundTransparency = 1
	soulRightLbl.Font = Enum.Font.BuilderSansBold
	soulRightLbl.TextSize = 13
	soulRightLbl.TextXAlignment = Enum.TextXAlignment.Right
	soulRightLbl.TextColor3 = AnimeTheme.Colors.TextGold
	soulRightLbl.Text = "Evo Ready"
	soulRightLbl.TextTruncate = Enum.TextTruncate.AtEnd
	soulRightLbl.ZIndex = 48
	soulRightLbl.Parent = statsBody
	GlassPrimitives.ApplyTextConstraint(soulRightLbl, 10, 14)

	local soulProgBar = GlassPrimitives.CreateProgressBar(
		statsBody,
		UDim2.new(1, 0, 0, 9),
		UDim2.fromOffset(0, 83),
		AnimeTheme.Colors.Units.Neon,
		48
	)

	-- Primary Ranked Stats (UIListLayout vertical)
	local rankedListFrame = Instance.new("Frame")
	rankedListFrame.Position = UDim2.fromOffset(0, 98)
	rankedListFrame.Size = UDim2.new(1, 0, 0, 136)
	rankedListFrame.BackgroundTransparency = 1
	rankedListFrame.ZIndex = 48
	rankedListFrame.Parent = statsBody

	local rankedLayout = Instance.new("UIListLayout")
	rankedLayout.FillDirection = Enum.FillDirection.Vertical
	rankedLayout.Padding = UDim.new(0, 5)
	rankedLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rankedLayout.Parent = rankedListFrame

	local dmgRow = GlassPrimitives.CreateRankedStatRow(rankedListFrame, "Stat_DMG", "Damage", Color3.fromRGB(248, 113, 113), 48)
	dmgRow.Row.LayoutOrder = 1
	local hpRow = GlassPrimitives.CreateRankedStatRow(rankedListFrame, "Stat_HP", "Max HP", Color3.fromRGB(74, 222, 128), 48)
	hpRow.Row.LayoutOrder = 2
	local spdRow = GlassPrimitives.CreateRankedStatRow(rankedListFrame, "Stat_SPD", "Speed", Color3.fromRGB(56, 189, 248), 48)
	spdRow.Row.LayoutOrder = 3

	GlassPrimitives.AttachTooltip(dmgRow.Row, "Base Attack Damage scaled by Potential, Gear & Soul Level.")
	GlassPrimitives.AttachTooltip(hpRow.Row, "Max Health scaled by Potential, Necklace Gear & Soul Level.")
	GlassPrimitives.AttachTooltip(spdRow.Row, "Movement & Attack Cadence speed.")
	GlassPrimitives.AttachTooltip(dmgRow.RankBadge, "Potential Rank (C -> S): scales unit Damage growth.")
	GlassPrimitives.AttachTooltip(hpRow.RankBadge, "Potential Rank (C -> S): scales unit Max HP growth.")
	GlassPrimitives.AttachTooltip(spdRow.RankBadge, "Potential Rank (C -> S): scales unit Speed growth.")
	GlassPrimitives.AttachTooltip(codexStrip.Frame, function()
		return string.format("%s\n%s", passiveTitleLbl.Text, passiveBonusLbl.Text)
	end)

	-- Derived Stats Box (Recessed well with hairline row dividers; height < 96 keeps recessed border instead of Chrome_InnerCard)
	local derivedBox = GlassPrimitives.CreateGlassPanel(statsBody, {
		Name = "DerivedStatsBox",
		Position = UDim2.fromOffset(0, 240),
		Size = UDim2.new(1, 0, 0, 94),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ClipsDescendants = true,
		ZIndex = 48,
	})

	GlassPrimitives.CreateSectionDivider(derivedBox.Frame, UDim2.fromOffset(0, 29), 49)
	GlassPrimitives.CreateSectionDivider(derivedBox.Frame, UDim2.fromOffset(0, 58), 49)

	local derivedPad = Instance.new("UIPadding")
	derivedPad.PaddingTop = UDim.new(0, 4)
	derivedPad.PaddingBottom = UDim.new(0, 4)
	derivedPad.PaddingLeft = UDim.new(0, 12)
	derivedPad.PaddingRight = UDim.new(0, 12)
	derivedPad.Parent = derivedBox.Frame

	local function createDerivedRow(yPos: number, iconArtKey: string, labelTxt: string, valCol: Color3, isSkillRow: boolean?): TextLabel
		AnimeIcons.CreateImage(derivedBox.Frame, iconArtKey, {
			Name = "DerivedIcon_" .. labelTxt,
			Position = UDim2.fromOffset(0, yPos + 6),
			Size = UDim2.fromOffset(16, 16),
			Tint = Color3.fromRGB(226, 232, 240),
			DropShadow = false,
			ZIndex = 49,
		})

		local lblWidth = if isSkillRow then 58 else 82
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(23, yPos)
		lbl.Size = UDim2.fromOffset(lblWidth, 28)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansMedium
		lbl.TextSize = 16
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(185, 190, 200)
		lbl.Text = labelTxt
		lbl.ZIndex = 49
		lbl.Parent = derivedBox.Frame

		local valWrap = Instance.new("Frame")
		valWrap.Name = "ValueAlignWrap_" .. labelTxt
		valWrap.AnchorPoint = Vector2.new(1, 0)
		valWrap.Position = UDim2.new(1, 0, 0, yPos)
		valWrap.Size = UDim2.new(1, -(28 + lblWidth), 0, 28)
		valWrap.BackgroundTransparency = 1
		valWrap.ZIndex = 49
		valWrap.Parent = derivedBox.Frame

		local valLayout = Instance.new("UIListLayout")
		valLayout.FillDirection = Enum.FillDirection.Horizontal
		valLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		valLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		valLayout.Parent = valWrap

		local val = Instance.new("TextLabel")
		val.Size = UDim2.fromScale(1, 1)
		val.BackgroundTransparency = 1
		val.Font = if isSkillRow then Enum.Font.BuilderSansBold else Enum.Font.BuilderSansExtraBold
		val.TextSize = if isSkillRow then 17 else 18
		val.TextXAlignment = Enum.TextXAlignment.Right
		val.TextColor3 = if isSkillRow then Color3.fromHex("#BAE6FD") else valCol
		val.Text = "--"
		val.TextTruncate = Enum.TextTruncate.AtEnd
		val.ZIndex = 49
		val.Parent = valWrap
		GlassPrimitives.ApplyTextConstraint(val, 13, if isSkillRow then 17 else 18)
		GlassPrimitives.ApplyTextStroke(val, if isSkillRow then 1.3 else 1.5, Color3.fromRGB(0, 0, 0))
		return val
	end

	local estDpsValueLbl = createDerivedRow(0, "Achieve_Kills", "DPS", Color3.fromRGB(250, 204, 21), false)
	local critValueLbl = createDerivedRow(29, "Store_PotentialReset", "Crit", Color3.fromRGB(244, 114, 182), false)
	local skillValueLbl = createDerivedRow(58, "Skill", "Skill", Color3.fromRGB(125, 249, 255), true)

	-- Equipped Gear Section (directly below DerivedStatsBox, eliminating dead space)
	local gearSectionLbl = Instance.new("TextLabel")
	gearSectionLbl.Name = "EquippedGearTitle"
	gearSectionLbl.Position = UDim2.fromOffset(0, 342)
	gearSectionLbl.Size = UDim2.new(1, 0, 0, 16)
	gearSectionLbl.BackgroundTransparency = 1
	gearSectionLbl.Font = Enum.Font.BuilderSansExtraBold
	gearSectionLbl.TextSize = 13
	gearSectionLbl.TextXAlignment = Enum.TextXAlignment.Left
	gearSectionLbl.TextColor3 = AnimeTheme.Colors.TextMuted
	gearSectionLbl.Text = "GEAR"
	gearSectionLbl.ZIndex = 48
	gearSectionLbl.Parent = statsBody

	local equippedGearRow = Instance.new("Frame")
	equippedGearRow.Name = "EquippedGearRow"
	equippedGearRow.Position = UDim2.fromOffset(0, 361)
	equippedGearRow.Size = UDim2.new(1, 0, 0, 44)
	equippedGearRow.BackgroundTransparency = 1
	equippedGearRow.ZIndex = 48
	equippedGearRow.Parent = statsBody

	-- Bottom-Right Action Dock (Evolve + Presets row, then primary Equip + Lock + Sell with hover-safe gaps)
	local actionGrid = Instance.new("Frame")
	actionGrid.Name = "StatsActionGrid"
	actionGrid.AnchorPoint = Vector2.new(0, 1)
	actionGrid.Position = UDim2.fromScale(0, 1)
	actionGrid.Size = UDim2.new(1, 0, 0, 96)
	actionGrid.BackgroundTransparency = 1
	actionGrid.ZIndex = 48
	actionGrid.Parent = statsBody

	-- Forward declared button handles + helper functions
	local refresh: (profile: Types.PlayerProfileData?) -> ()
	local openSellUnitsPopup: (initialTargetUnit: Types.UnitInstance?) -> ()
	local openPresetsPopup: () -> ()

	local function invokeInventory(payload: { [string]: any }, onSuccess: (() -> ())?)
		if isActionBusy then
			return
		end
		isActionBusy = true
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.GetFunction(Remotes.FunctionNames.InventoryAction):InvokeServer(payload)
			end)
			isActionBusy = false
			if not ok or type(res) ~= "table" then
				UIComponents.ShowToast("Inventory request failed.", "Error")
				return
			end
			local success = res.Success == true
			UIComponents.ShowToast(
				tostring(res.Message or (if success then "Done!" else "Failed.")),
				if success then "Success" else "Warning"
			)
			playSFX(if success then "Button" else "Error")
			if success and onSuccess then
				onSuccess()
			end
		end)
	end

	local function buildUnitHoverTooltipSpec(owner: GuiObject, unitGUID: string): UIComponents.HoverTooltipSpec?
		local prof = UIComponents.GetProfile()
		if not prof or not prof.Units then
			return nil
		end
		local unit = prof.Units[unitGUID]
		if not unit then
			return nil
		end
		local def = GameConfig.Units[unit.UnitId]
		local rarity = if def then def.Rarity else "Common"
		local rPal = GlassPrimitives.GetRarityColors(rarity)
		local potCol = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
		local seriesCfg = if def then (GameConfig.SeriesInfo :: { [string]: any })[def.Series] else nil
		local seriesName = if seriesCfg then seriesCfg.DisplayName else (if def then def.Series else "Multiverse")
		local soulLv = math.max(1, prof.SoulTowerLevel or 1)
		local stats = StatCalculator.CalculateUnitFinalStats(unit, prof)
		local squadSet = buildSquadSet(prof)
		local isEquipped = squadSet[unit.GUID] == true
		local inMine = isUnitInMine(prof, unit.GUID)
		local isEvoStage = unit.IsEvolved == true or (def ~= nil and def.IsEvolvedForm == true)

		local tags: { UIComponents.TooltipTag } = {
			{ Text = seriesName, Color = AnimeTheme.Colors.TextCyan },
			{ Text = "POT " .. tostring(unit.Potential), Color = potCol },
			{ Text = if isEvoStage then "EVOLVED" else "BASE", Color = if isEvoStage then Color3.fromHex("#C084FC") else Color3.fromHex("#94A3B8") },
		}
		if unit.IsLocked then
			table.insert(tags, { Text = "LOCKED", Color = AnimeTheme.Colors.TextGold })
		end

		local footerTxt = if isEquipped
			then "Equipped in Squad"
			elseif inMine then "In Mine Zone"
			else "Click to select"

		return {
			Owner = owner,
			Title = if def then def.Name else unit.UnitId,
			Subtitle = string.format("%s  •  Soul Lv.%d  •  POT %s", string.upper(rarity), soulLv, tostring(unit.Potential)),
			SubtitleColor = rPal.Main,
			AccentColor = rPal.Main,
			PreviewUnitId = unit.UnitId,
			IconKey = AnimeIcons.NavigationKeys.Units,
			IconTint = rPal.Main,
			Description = if def
				then string.format("%s (%s)", def.PassiveName, formatPassiveBonusText(def))
				else nil,
			Tags = tags,
			Stats = {
				{ Label = "DMG", Value = AnimeTheme.FormatCompact(stats.Damage), Grade = unit.StatRanks.Damage, Color = AnimeTheme.Colors.StatDMG },
				{ Label = "HP", Value = AnimeTheme.FormatCompact(stats.MaxHP), Grade = unit.StatRanks.HP, Color = AnimeTheme.Colors.StatHP },
				{ Label = "SPD", Value = string.format("%.1f", stats.Speed), Grade = unit.StatRanks.Speed, Color = AnimeTheme.Colors.StatSPD },
			},
			FooterText = footerTxt,
		}
	end

	local function buildGearHoverTooltipSpec(owner: GuiObject, equipGUID: string): UIComponents.HoverTooltipSpec?
		local prof = UIComponents.GetProfile()
		if not prof or not prof.Equipments then
			return nil
		end
		local eq = prof.Equipments[equipGUID]
		if not eq then
			return nil
		end
		local tVis = getEquipTierVisual(eq)
		local enhancedVal = StatCalculator.GetEnhancedGearStat(eq.BonusStatValue, eq.EnhanceLevel)
		local statSuffix = SLOT_STAT_LABEL[eq.Slot] or "STAT"
		local wearerText = "Unequipped — Click to inspect"
		if eq.EquippedByUnitGUID and prof.Units[eq.EquippedByUnitGUID] then
			local wu = prof.Units[eq.EquippedByUnitGUID]
			local wDef = GameConfig.Units[wu.UnitId]
			wearerText = "Equipped by: " .. (if wDef then wDef.Name else wu.UnitId)
		end
		local tags: { UIComponents.TooltipTag } = {
			{ Text = eq.Slot, Color = tVis.Border },
			{ Text = "+" .. tostring(eq.EnhanceLevel), Color = AnimeTheme.Colors.TextGold },
		}
		if eq.IsLocked then
			table.insert(tags, { Text = "LOCKED", Color = AnimeTheme.Colors.ActionOrange.Light })
		end
		return {
			Owner = owner,
			Title = string.format("%s (+%d)", findEquipmentName(eq), eq.EnhanceLevel),
			Subtitle = tVis.Label,
			SubtitleColor = tVis.Border,
			AccentColor = tVis.Border,
			IconKey = AnimeIcons.GetEquipArtKey(eq.EquipId, eq.Slot, eq.Tier),
			Description = if eq.Slot == "Necklace" then findNecklaceEffectText(eq.SpecialEffectId) else "Forged combat equipment.",
			Tags = tags,
			Stats = {
				{
					Label = statSuffix,
					Value = "+" .. AnimeTheme.FormatNumber(enhancedVal),
					Color = if eq.Slot == "Weapon" then AnimeTheme.Colors.StatDMG else AnimeTheme.Colors.StatHP,
				},
				{ Label = "ENHANCE", Value = "+" .. tostring(eq.EnhanceLevel), Color = AnimeTheme.Colors.TextGold },
			},
			FooterText = wearerText,
		}
	end

	local function setSubModeInternal(nextMode: UnitsSubMode, nextGearFilter: EquipFilterMode?)
		subMode = nextMode
		if nextGearFilter then
			equipFilter = nextGearFilter
		end
		if setFilterSortOpen then
			setFilterSortOpen(false)
		end
		local isUnits = (subMode == "Units")
		unitsControlsRow.Visible = isUnits
		unitsViewContainer.Visible = isUnits
		gearControlsRow.Visible = not isUnits
		gearViewContainer.Visible = not isUnits

		if isUnits then
			subUnitsBtn.SetPreset("Gold")
			subGearBtn.SetAccent(Color3.fromHex("#111118"), Color3.fromHex("#2D2D3A"), nil, 1.0, 0.45, Color3.fromHex("#9CA3AF"), 0.16)
		else
			subUnitsBtn.SetAccent(Color3.fromHex("#111118"), Color3.fromHex("#2D2D3A"), nil, 1.0, 0.45, Color3.fromHex("#9CA3AF"), 0.16)
			subGearBtn.SetPreset("Purple")
		end

		refresh(UIComponents.GetProfile())
	end

	-- Create Left Controls & Footer Buttons
	subUnitsBtn = GlassPrimitives.CreateGlassButton({
		Parent = topRow1,
		Name = "SubModeUnitsBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -64, 0, 0),
		Size = UDim2.fromOffset(54, 32),
		Text = "Units",
		TextSize = 13,
		Preset = "Gold",
		CornerRadius = UDim.new(0, 8),
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Units", nil)
		end,
	})
	subGearBtn = GlassPrimitives.CreateGlassButton({
		Parent = topRow1,
		Name = "SubModeGearBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(52, 32),
		Text = "Gear",
		TextSize = 13,
		FillColor = Color3.fromHex("#111118"),
		BackgroundTransparency = 0.16,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = Color3.fromHex("#2D2D3A"),
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Gear", nil)
		end,
	})

	local isFilterSortOpen = false
	local filterOptionBtns: { [number]: GlassPrimitives.GlassButtonHandle } = {}
	local sortOptionBtns: { [number]: GlassPrimitives.GlassButtonHandle } = {}

	local filterSortBackdrop = Instance.new("TextButton")
	filterSortBackdrop.Name = "FilterSortBackdropCatcher"
	filterSortBackdrop.Size = UDim2.fromScale(1, 1)
	filterSortBackdrop.BackgroundColor3 = Color3.fromHex("#04060A")
	filterSortBackdrop.BackgroundTransparency = 0.72
	filterSortBackdrop.Text = ""
	filterSortBackdrop.AutoButtonColor = false
	filterSortBackdrop.Visible = false
	filterSortBackdrop.ZIndex = 70
	filterSortBackdrop.Parent = root

	local filterSortDrawer = GlassPrimitives.CreateGlassPanel(root, {
		Name = "FilterSortDropdownPanel",
		Position = UDim2.fromOffset(24, 102),
		Size = UDim2.new(0.29, -36, 0, 262),
		BackgroundColor = Color3.fromHex("#0C0F1A"),
		BackgroundTransparency = 0.04,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = AnimeTheme.Colors.TextCyan,
		StrokeGradient = ColorSequence.new(AnimeTheme.Colors.TextCyan, Color3.fromHex("#3B82F6")),
		StrokeThickness = 1.6,
		StrokeTransparency = 0.15,
		ClipsDescendants = true,
		ZIndex = 72,
	})
	filterSortDrawer.Frame.Active = true
	filterSortDrawer.Frame.Visible = false

	local drawerHeaderLbl = Instance.new("TextLabel")
	drawerHeaderLbl.Name = "DrawerHeaderTitle"
	drawerHeaderLbl.Position = UDim2.fromOffset(12, 10)
	drawerHeaderLbl.Size = UDim2.new(1, -50, 0, 18)
	drawerHeaderLbl.BackgroundTransparency = 1
	drawerHeaderLbl.Font = Enum.Font.BuilderSansExtraBold
	drawerHeaderLbl.TextSize = 12
	drawerHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
	drawerHeaderLbl.TextColor3 = AnimeTheme.Colors.TextCyan
	drawerHeaderLbl.Text = "FILTER & SORT UNITS"
	drawerHeaderLbl.ZIndex = 75
	drawerHeaderLbl.Parent = filterSortDrawer.Frame
	GlassPrimitives.ApplyTextStroke(drawerHeaderLbl, 1.4, AnimeTheme.Colors.StrokeBlack)

	local function createDrawerSectionLabel(name: string, text: string, yPos: number)
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.Position = UDim2.fromOffset(12, yPos)
		lbl.Size = UDim2.new(1, -24, 0, 14)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansExtraBold
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		lbl.Text = text
		lbl.ZIndex = 75
		lbl.Parent = filterSortDrawer.Frame
		GlassPrimitives.ApplyTextStroke(lbl, 1.2, AnimeTheme.Colors.StrokeBlack)
	end
	createDrawerSectionLabel("FilterSectionTitle", "FILTER", 38)
	createDrawerSectionLabel("SortSectionTitle", "SORT BY", 192)

	local drawerDivider = Instance.new("Frame")
	drawerDivider.Name = "DrawerDivider"
	drawerDivider.Position = UDim2.fromOffset(12, 184)
	drawerDivider.Size = UDim2.new(1, -24, 0, 1)
	drawerDivider.BackgroundColor3 = AnimeTheme.Colors.Divider
	drawerDivider.BackgroundTransparency = 0.25
	drawerDivider.BorderSizePixel = 0
	drawerDivider.ZIndex = 74
	drawerDivider.Parent = filterSortDrawer.Frame

	local filterGridHolder = Instance.new("Frame")
	filterGridHolder.Name = "FilterOptionsGrid"
	filterGridHolder.Position = UDim2.fromOffset(12, 56)
	filterGridHolder.Size = UDim2.new(1, -24, 0, 120)
	filterGridHolder.BackgroundTransparency = 1
	filterGridHolder.ZIndex = 74
	filterGridHolder.Parent = filterSortDrawer.Frame

	local filterGridLayout = Instance.new("UIGridLayout")
	filterGridLayout.CellSize = UDim2.new(0.5, -4, 0, 36)
	filterGridLayout.CellPadding = UDim2.fromOffset(8, 6)
	filterGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	filterGridLayout.Parent = filterGridHolder

	local sortGridHolder = Instance.new("Frame")
	sortGridHolder.Name = "SortOptionsGrid"
	sortGridHolder.Position = UDim2.fromOffset(12, 210)
	sortGridHolder.Size = UDim2.new(1, -24, 0, 38)
	sortGridHolder.BackgroundTransparency = 1
	sortGridHolder.ZIndex = 74
	sortGridHolder.Parent = filterSortDrawer.Frame

	local sortGridLayout = Instance.new("UIGridLayout")
	sortGridLayout.CellSize = UDim2.new(0.3333, -5, 0, 38)
	sortGridLayout.CellPadding = UDim2.fromOffset(7, 0)
	sortGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sortGridLayout.Parent = sortGridHolder

	local function syncFilterSortUI()
		local arrow = if isFilterSortOpen then "  ^" else "  v"
		filterBtn.SetText(FILTER_LABELS[FILTER_ORDER[filterIdx]] .. arrow)
		sortBtn.SetText(SORT_LABELS[SORT_ORDER[sortIdx]] .. arrow)

		if isFilterSortOpen or filterIdx ~= 1 then
			filterBtn.SetAccent(
				Color3.fromHex("#0E293A"),
				AnimeTheme.Colors.TextCyan,
				nil,
				1.6,
				0.08,
				Color3.new(1, 1, 1),
				0.05
			)
		else
			filterBtn.SetAccent(
				Color3.fromHex("#121624"),
				Color3.fromHex("#364262"),
				nil,
				1.5,
				0.18,
				AnimeTheme.Colors.TextPrimary,
				0.06
			)
		end

		if isFilterSortOpen or sortIdx ~= 1 then
			sortBtn.SetAccent(
				Color3.fromHex("#281E0B"),
				AnimeTheme.Colors.TextGold,
				nil,
				1.6,
				0.08,
				AnimeTheme.Colors.TextGold,
				0.05
			)
		else
			sortBtn.SetAccent(
				Color3.fromHex("#121624"),
				Color3.fromHex("#364262"),
				nil,
				1.5,
				0.18,
				AnimeTheme.Colors.TextPrimary,
				0.06
			)
		end

		for i, btn in ipairs(filterOptionBtns) do
			if i == filterIdx then
				btn.SetAccent(Color3.fromHex("#0E3548"), AnimeTheme.Colors.TextCyan, nil, 1.6, 0.05, Color3.new(1, 1, 1), 0.04)
			else
				btn.SetAccent(Color3.fromHex("#131623"), Color3.fromHex("#2B3249"), nil, 1.1, 0.35, Color3.fromRGB(205, 212, 226), 0.08)
			end
		end

		for i, btn in ipairs(sortOptionBtns) do
			if i == sortIdx then
				btn.SetAccent(Color3.fromHex("#362609"), AnimeTheme.Colors.TextGold, nil, 1.6, 0.05, AnimeTheme.Colors.TextGold, 0.04)
			else
				btn.SetAccent(Color3.fromHex("#131623"), Color3.fromHex("#2B3249"), nil, 1.1, 0.35, Color3.fromRGB(205, 212, 226), 0.08)
			end
		end
	end

	setFilterSortOpen = function(open: boolean)
		if isFilterSortOpen == open then
			return
		end
		isFilterSortOpen = open
		filterSortBackdrop.Visible = open
		filterSortDrawer.Frame.Visible = open
		syncFilterSortUI()
	end

	filterSortBackdrop.Activated:Connect(function()
		playSFX("Button")
		if setFilterSortOpen then
			setFilterSortOpen(false)
		end
	end)

	GlassPrimitives.CreateGlassButton({
		Parent = filterSortDrawer.Frame,
		Name = "DrawerCloseBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(24, 24),
		Text = "✕",
		TextSize = 12,
		FillColor = Color3.fromHex("#1A1E2E"),
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 6),
		StrokeColor = Color3.fromHex("#364262"),
		StrokeThickness = 1.1,
		StrokeTransparency = 0.25,
		HoverStrokeColor = AnimeTheme.Colors.TextCyan,
		ZIndex = 76,
		OnClick = function()
			playSFX("Button")
			if setFilterSortOpen then
				setFilterSortOpen(false)
			end
		end,
	})

	for idx, mode in ipairs(FILTER_ORDER) do
		filterOptionBtns[idx] = GlassPrimitives.CreateGlassButton({
			Parent = filterGridHolder,
			Name = "DrawerFilter_" .. mode,
			LayoutOrder = idx,
			Size = UDim2.fromScale(1, 1),
			Text = FILTER_OPTION_LABELS[mode] or mode,
			TextSize = 13,
			CornerRadius = UDim.new(0, 8),
			HoverStrokeColor = AnimeTheme.Colors.TextCyan,
			ZIndex = 75,
			OnClick = function()
				playSFX("Button")
				filterIdx = idx
				syncFilterSortUI()
				refresh(UIComponents.GetProfile())
			end,
		})
	end

	for idx, mode in ipairs(SORT_ORDER) do
		sortOptionBtns[idx] = GlassPrimitives.CreateGlassButton({
			Parent = sortGridHolder,
			Name = "DrawerSort_" .. mode,
			LayoutOrder = idx,
			Size = UDim2.fromScale(1, 1),
			Text = SORT_OPTION_LABELS[mode] or mode,
			TextSize = 13,
			CornerRadius = UDim.new(0, 8),
			HoverStrokeColor = AnimeTheme.Colors.TextGold,
			ZIndex = 75,
			OnClick = function()
				playSFX("Button")
				sortIdx = idx
				syncFilterSortUI()
				refresh(UIComponents.GetProfile())
			end,
		})
	end

	filterBtn = GlassPrimitives.CreateGlassButton({
		Parent = unitsControlsRow,
		Name = "UnitFilterBtn",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(0.5, -7, 1, 0),
		Text = FILTER_LABELS[FILTER_ORDER[filterIdx]] .. "  v",
		TextSize = 15,
		FillColor = Color3.fromHex("#121624"),
		BackgroundTransparency = 0.06,
		CornerRadius = UDim.new(0, 9),
		StrokeColor = Color3.fromHex("#364262"),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.18,
		HoverStrokeColor = AnimeTheme.Colors.TextCyan,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			if setFilterSortOpen then
				setFilterSortOpen(not isFilterSortOpen)
			end
		end,
	})
	sortBtn = GlassPrimitives.CreateGlassButton({
		Parent = unitsControlsRow,
		Name = "UnitSortBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.5, -7, 1, 0),
		Text = SORT_LABELS[SORT_ORDER[sortIdx]] .. "  v",
		TextSize = 15,
		FillColor = Color3.fromHex("#121624"),
		BackgroundTransparency = 0.06,
		CornerRadius = UDim.new(0, 9),
		StrokeColor = Color3.fromHex("#364262"),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.18,
		HoverStrokeColor = AnimeTheme.Colors.TextGold,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			if setFilterSortOpen then
				setFilterSortOpen(not isFilterSortOpen)
			end
		end,
	})
	syncFilterSortUI()

	for idx, mode in ipairs({ "All", "Weapon", "Necklace" } :: { EquipFilterMode }) do
		gearFilterButtons[mode] = GlassPrimitives.CreateGlassButton({
			Parent = gearControlsRow,
			Name = "GearFilter_" .. mode,
			LayoutOrder = idx,
			Size = UDim2.new(0.333, -4, 1, 0),
			Text = mode,
			TextSize = 11,
			FillColor = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.45,
			StrokeThickness = 0,
			StrokeTransparency = 1,
			ZIndex = 48,
			OnClick = function()
				playSFX("Button")
				equipFilter = mode
				refresh(UIComponents.GetProfile())
			end,
		})
	end

	-- Left Footer Buttons (Spacious 94px footer with 42px Equip Best / Unequip All, hover-only UIStroke)
	GlassPrimitives.CreateGlassButton({
		Parent = unitsFooter,
		Name = "CapInfoPlusBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -78, 0, 2),
		Size = UDim2.fromOffset(34, 34),
		Text = "+",
		TextSize = 17,
		FillColor = Color3.fromRGB(16, 32, 52),
		BackgroundTransparency = 0.25,
		HoverOnlyStroke = true,
		HoverStrokeColor = AnimeTheme.Colors.TextCyan,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			UIComponents.ShowConfirmDialog({
				Title = "UNIT BAG CAPACITY",
				Message = "Expand Unit Bag (+250 max) via Summons Achievements, or unlock +1 Squad Slot in the Store!",
				ConfirmText = "Open Store",
				CancelText = "Close",
				AccentColor = AnimeTheme.Colors.Inventory.Neon,
				OnConfirm = function()
					UIComponents.OpenModal("Store")
				end,
			})
		end,
	})

	GlassPrimitives.CreateGlassButton({
		Parent = unitsFooter,
		Name = "BulkSalvageBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 2),
		Size = UDim2.fromOffset(66, 34),
		Text = "Sell",
		TextSize = 14,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			openSellUnitsPopup(nil)
		end,
	})

	local equipBestBtn = GlassPrimitives.CreateGlassButton({
		Parent = unitsFooter,
		Name = "EquipBestBtn",
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(0.5, -8, 0, 42),
		Text = "Equip Best",
		TextSize = 15,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 48,
		OnClick = function()
			invokeInventory({ Action = "EquipBestUnits" })
		end,
	})
	GlassPrimitives.AttachTooltip(equipBestBtn.Button, "Auto-equip your highest power units to Active Squad.")

	local unequipAllBtn = GlassPrimitives.CreateGlassButton({
		Parent = unitsFooter,
		Name = "UnequipAllBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 50),
		Size = UDim2.new(0.5, -8, 0, 42),
		Text = "Unequip All",
		TextSize = 15,
		Preset = "Red",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 48,
		OnClick = function()
			invokeInventory({ Action = "UnequipAllUnits" })
		end,
	})
	GlassPrimitives.AttachTooltip(unequipAllBtn.Button, "Remove all units from Active Squad slots.")

	-- Gear Embedded Inspector Buttons
	local gearEquipBtn = GlassPrimitives.CreateGlassButton({
		Parent = gearInspector.Frame,
		Name = "GearEquipBtn",
		Position = UDim2.fromOffset(10, 92),
		Size = UDim2.new(0.46, -10, 0, 32),
		Text = "Equip to Unit",
		TextSize = 12,
		Preset = "Green",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 49,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			local eq = if prof and selectedEquipGUID and prof.Equipments then prof.Equipments[selectedEquipGUID] else nil
			if not eq then
				return
			end
			if eq.EquippedByUnitGUID then
				invokeInventory({ Action = "UnequipGear", UnitGUID = eq.EquippedByUnitGUID, Slot = eq.Slot })
			else
				local uGuid = UIComponents.GetSelectedUnitGUID()
				if not uGuid then
					UIComponents.ShowToast("Select a Unit first!", "Warning")
					return
				end
				invokeInventory({ Action = "EquipGear", UnitGUID = uGuid, EquipGUID = eq.GUID })
			end
		end,
	})

	local gearLockBtn = GlassPrimitives.CreateGlassButton({
		Parent = gearInspector.Frame,
		Name = "GearLockBtn",
		Position = UDim2.new(0.46, 4, 0, 92),
		Size = UDim2.new(0.24, -4, 0, 32),
		Text = "Lock",
		TextSize = 12,
		Preset = "Orange",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 49,
		OnClick = function()
			if selectedEquipGUID then
				invokeInventory({ Action = "ToggleLockEquip", EquipGUID = selectedEquipGUID })
			end
		end,
	})

	local gearSalvageBtn = GlassPrimitives.CreateGlassButton({
		Parent = gearInspector.Frame,
		Name = "GearSalvageBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 92),
		Size = UDim2.new(0.30, -6, 0, 32),
		Text = "Salvage",
		TextSize = 11,
		Preset = "Red",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 49,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			local eq = if prof and selectedEquipGUID and prof.Equipments then prof.Equipments[selectedEquipGUID] else nil
			if not eq then
				return
			end
			local function execSalvage()
				invokeInventory({ Action = "SalvageEquips", EquipGUIDs = { eq.GUID } })
			end
			if (eq.Tier or 1) >= 3 or eq.EnhanceLevel >= 5 then
				UIComponents.ShowConfirmDialog({
					Title = "SALVAGE GEAR?",
					Message = string.format("Destroy %s (+%d) for salvage rewards?", findEquipmentName(eq), eq.EnhanceLevel),
					ConfirmText = "Salvage",
					AccentColor = AnimeTheme.Colors.ActionRed.Light,
					OnConfirm = execSalvage,
				})
			else
				execSalvage()
			end
		end,
	})

	-- Equipped Gear Slot Cards (Weapon + Necklace)
	local weaponSlotBtn = GlassPrimitives.CreateGlassButton({
		Parent = equippedGearRow,
		Name = "GearBtn_Weapon",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(0.5, -7, 0, 44),
		Text = "Weapon: Empty",
		TextSize = 14,
		FillColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.2,
		StrokeTransparency = 0.40,
		HoverStrokeColor = AnimeTheme.Colors.Equipment.Neon,
		IconKey = "Equip_Weapon",
		IconSize = 18,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Gear", "Weapon")
		end,
	})

	local necklaceSlotBtn = GlassPrimitives.CreateGlassButton({
		Parent = equippedGearRow,
		Name = "GearBtn_Necklace",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.5, -7, 0, 44),
		Text = "Necklace: Empty",
		TextSize = 14,
		FillColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.2,
		StrokeTransparency = 0.40,
		HoverStrokeColor = AnimeTheme.Colors.Equipment.Neon,
		IconKey = "Equip_Necklace",
		IconSize = 18,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Gear", "Necklace")
		end,
	})

	local evolveBtn = GlassPrimitives.CreateGlassButton({
		Parent = actionGrid,
		Name = "UnitEvolveBtn",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(0.5, -7, 0, 38),
		Text = "Evolve",
		TextSize = 16,
		Preset = "Purple",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 49,
		OnClick = function()
			local g = UIComponents.GetSelectedUnitGUID()
			if not g then
				return
			end
			task.spawn(function()
				local ok, res = pcall(function()
					return Remotes.GetFunction(Remotes.FunctionNames.EvolveUnit):InvokeServer(g)
				end)
				if ok and type(res) == "table" then
					local success = res.Success == true
					UIComponents.ShowToast(
						tostring(res.Message or (if success then "Evolved!" else "Cannot evolve")),
						if success then "Success" else "Warning"
					)
					playSFX(if success then "LevelUp" else "Error")
				end
			end)
		end,
	})
	local evolveSheen = LivingUIMotion.AttachSpecularSheen(evolveBtn.Button, 3.2, 0.28)
	evolveSheen.Visible = false

	GlassPrimitives.CreateGlassButton({
		Parent = actionGrid,
		Name = "SquadPresetsBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.5, -7, 0, 38),
		Text = "Presets",
		TextSize = 16,
		Preset = "Purple",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			openPresetsPopup()
		end,
	})

	local equipToggleBtn = GlassPrimitives.CreateGlassButton({
		Parent = actionGrid,
		Name = "UnitEquipToggleBtn",
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, -112, 0, 42),
		Text = "Equip",
		TextSize = 18,
		Preset = "Green",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 49,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			local g = UIComponents.GetSelectedUnitGUID()
			if not prof or not g then
				return
			end
			local squadSet = buildSquadSet(prof)
			if squadSet[g] then
				invokeInventory({ Action = "UnequipUnit", UnitGUID = g })
			else
				invokeInventory({ Action = "EquipUnit", UnitGUID = g })
			end
		end,
	})

	local lockUnitBtn = GlassPrimitives.CreateGlassButton({
		Parent = actionGrid,
		Name = "UnitLockBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 52),
		Size = UDim2.fromOffset(42, 42),
		Text = "",
		Preset = "Orange",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		IconKey = "Icon_LockClosed",
		IconSize = 19,
		ZIndex = 49,
		OnClick = function()
			local g = UIComponents.GetSelectedUnitGUID()
			if g then
				invokeInventory({ Action = "ToggleLockUnit", UnitGUID = g })
			end
		end,
	})
	GlassPrimitives.AttachTooltip(lockUnitBtn.Button, "Lock / Unlock unit to prevent accidental selling.")

	local sellUnitBtn = GlassPrimitives.CreateGlassButton({
		Parent = actionGrid,
		Name = "UnitSellBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 52),
		Size = UDim2.fromOffset(42, 42),
		Text = "$",
		TextSize = 20,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			local prof = UIComponents.GetProfile()
			local g = UIComponents.GetSelectedUnitGUID()
			local u = if prof and g and prof.Units then prof.Units[g] else nil
			openSellUnitsPopup(u)
		end,
	})
	GlassPrimitives.AttachTooltip(sellUnitBtn.Button, "Sell / Salvage selected unit for Gold & materials.")
	local _unusedSellBtn = sellUnitBtn

	-- ========================================================================
	-- GPU-BUDGETED PORTRAIT VIRTUALIZATION (TOTAL ACTIVE VIEWPORTFRAMES <= 17)
	-- ========================================================================
	local function countActiveNonGridViewports(): number
		local total = 0
		for _, slot in ipairs(squadSlots) do
			if slot.Attached then
				total += 1
			end
		end
		if not UnitShowcaseRoom.IsCameraStageAvailable() then
			for _, ch in ipairs(towerFallbackHolder:GetChildren()) do
				if ch:IsA("ViewportFrame") then
					total += 1
				end
			end
		end
		return total
	end

	local function unmountAllGridPortraits()
		for _, entry in ipairs(renderedUnitCards) do
			if entry.Attached then
				entry.Attached = false
				clearViewportChildren(entry.PortraitHolder)
			end
		end
	end

	local function updateVisibleUnitPortraits(force: boolean?)
		if not isPanelVisible or subMode ~= "Units" or sellPopupOpen then
			return
		end
		if unitsScroll.AbsoluteSize.Y <= 1 then
			return
		end
		local curY = unitsScroll.CanvasPosition.Y
		if not force and math.abs(curY - lastScrollY) < 12 then
			return
		end
		lastScrollY = curY

		local viewTop = unitsScroll.AbsolutePosition.Y - unitsScroll.AbsoluteSize.Y * 0.10
		local viewBottom = unitsScroll.AbsolutePosition.Y + unitsScroll.AbsoluteSize.Y * 1.10

		for _, entry in ipairs(renderedUnitCards) do
			local holder = entry.PortraitHolder
			if holder.Parent then
				local cardTop = holder.AbsolutePosition.Y
				local cardBottom = cardTop + holder.AbsoluteSize.Y
				local inWindow = (cardBottom >= viewTop) and (cardTop <= viewBottom)
				if not inWindow and entry.Attached then
					entry.Attached = false
					clearViewportChildren(holder)
				end
			elseif entry.Attached then
				entry.Attached = false
			end
		end

		local mountedGridCount = 0
		for _, entry in ipairs(renderedUnitCards) do
			if entry.Attached then
				mountedGridCount += 1
			end
		end

		local budget = math.max(0, MAX_TOTAL_VIEWPORTS - countActiveNonGridViewports())
		for _, entry in ipairs(renderedUnitCards) do
			if mountedGridCount >= budget then
				break
			end
			if not entry.Attached then
				local holder = entry.PortraitHolder
				if holder.Parent then
					local cardTop = holder.AbsolutePosition.Y
					local cardBottom = cardTop + holder.AbsoluteSize.Y
					local inWindow = (cardBottom >= viewTop) and (cardTop <= viewBottom)
					if inWindow then
						entry.Attached = true
						mountedGridCount += 1
						pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, holder, entry.UnitId, false)
					end
				end
			end
		end
	end

	unitsScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		updateVisibleUnitPortraits(false)
	end)
	unitsScroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		syncVerticalUnitCellHeight()
		updateVisibleUnitPortraits(true)
	end)

	-- ========================================================================
	-- POPUPS: BULK SELL / SALVAGE UNITS & SQUAD PRESETS
	-- ========================================================================
	openSellUnitsPopup = function(initialTargetUnit: Types.UnitInstance?)
		if activeSellPopup and activeSellPopup.Parent then
			activeSellPopup:Destroy()
			activeSellPopup = nil
		end

		local profile = UIComponents.GetProfile()
		if not profile then
			return
		end
		sellPopupOpen = true
		unmountAllGridPortraits()

		local soulLv = math.max(1, profile.SoulTowerLevel or 1)
		local squadSet = buildSquadSet(profile)

		local overlay = Instance.new("TextButton")
		overlay.Name = "SellUnitsPopupOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Color3.fromHex("#04060A")
		overlay.BackgroundTransparency = 0.42
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.ZIndex = 90
		overlay.Parent = UIComponents.GetPopupLayer()
		activeSellPopup = overlay

		local cardPanel = GlassPrimitives.CreateGlassPanel(overlay, {
			Name = "SellPopupGlassCard",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(580, 460),
			BackgroundTransparency = 0.14,
			CornerRadius = UDim.new(0, 12),
			StrokeColor = AnimeTheme.Colors.ActionGold.Light,
			StrokeThickness = 2.0,
			ZIndex = 92,
		})

		local closeBtn = UIComponents.CreateCloseButton(cardPanel.Frame, function()
			if overlay.Parent then
				overlay:Destroy()
			end
			activeSellPopup = nil
			sellPopupOpen = false
			lastScrollY = -9999
			updateVisibleUnitPortraits(true)
		end)
		closeBtn.ZIndex = 98

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(22, 16)
		titleLbl.Size = UDim2.new(1, -72, 0, 24)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.BuilderSansExtraBold
		titleLbl.TextSize = 18
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = AnimeTheme.Colors.TextGold
		titleLbl.Text = "SALVAGE SPARE HEROES -> TOWERCOIN"
		titleLbl.ZIndex = 95
		titleLbl.Parent = cardPanel.Frame
		GlassPrimitives.ApplyTextStroke(titleLbl, 1.6)

		local selectedForSell: { [string]: boolean } = {}
		if initialTargetUnit and not initialTargetUnit.IsLocked and not squadSet[initialTargetUnit.GUID] and not isUnitInMine(profile, initialTargetUnit.GUID) then
			selectedForSell[initialTargetUnit.GUID] = true
		end

		local topBar = GlassPrimitives.CreateGlassPanel(cardPanel.Frame, {
			Position = UDim2.fromOffset(18, 48),
			Size = UDim2.new(1, -36, 0, 42),
			BackgroundTransparency = 0.45,
			CornerRadius = UDim.new(0, 8),
			StrokeThickness = 0,
			StrokeTransparency = 1,
			ZIndex = 94,
		})

		local infoLbl = Instance.new("TextLabel")
		infoLbl.Position = UDim2.fromOffset(12, 0)
		infoLbl.Size = UDim2.new(0.58, 0, 1, 0)
		infoLbl.BackgroundTransparency = 1
		infoLbl.Font = Enum.Font.BuilderSansBold
		infoLbl.TextSize = 12
		infoLbl.TextXAlignment = Enum.TextXAlignment.Left
		infoLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		infoLbl.Text = "Click spare unlocked units to sell"
		infoLbl.ZIndex = 95
		infoLbl.Parent = topBar.Frame

		local previewLbl = Instance.new("TextLabel")
		previewLbl.Position = UDim2.new(0, 18, 1, -90)
		previewLbl.Size = UDim2.new(1, -36, 0, 22)
		previewLbl.BackgroundTransparency = 1
		previewLbl.Font = Enum.Font.BuilderSansExtraBold
		previewLbl.TextSize = 14
		previewLbl.TextXAlignment = Enum.TextXAlignment.Center
		previewLbl.TextColor3 = AnimeTheme.Colors.TextGold
		previewLbl.Text = "Total Gain: +0 TowerCoin"
		previewLbl.ZIndex = 95
		previewLbl.Parent = cardPanel.Frame

		type SellCardRef = {
			GUID: string,
			UnitId: string,
			Rarity: string,
			Stroke: GlassPrimitives.RarityStrokeHandle,
			Holder: Frame,
			Attached: boolean,
		}
		local sellRefs: { SellCardRef } = {}

		local function updatePreview()
			local totalCoin = 0
			local fCount = 0
			for guid, picked in pairs(selectedForSell) do
				if picked and profile.Units[guid] then
					totalCoin += computeUnitSalvageTowerCoin(profile.Units[guid], soulLv)
					fCount += 1
				end
			end
			previewLbl.Text = string.format("Total Gain: +%s TowerCoin (%d Units selected)", AnimeTheme.FormatNumber(totalCoin), fCount)
		end

		local fodderHost = GlassPrimitives.CreateGlassPanel(cardPanel.Frame, {
			Position = UDim2.fromOffset(18, 98),
			Size = UDim2.new(1, -36, 1, -196),
			BackgroundTransparency = 0.46,
			CornerRadius = UDim.new(0, 9),
			StrokeThickness = 0,
			StrokeTransparency = 1,
			ZIndex = 94,
		})

		local fodderScroll = Instance.new("ScrollingFrame")
		fodderScroll.Position = UDim2.fromOffset(6, 6)
		fodderScroll.Size = UDim2.new(1, -12, 1, -12)
		fodderScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		fodderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
		fodderScroll.ZIndex = 95
		fodderScroll.Parent = fodderHost.Frame
		GlassPrimitives.StyleScrollFrame(fodderScroll)

		local fGrid = Instance.new("UIGridLayout")
		fGrid.CellSize = UDim2.fromOffset(96, 102)
		fGrid.CellPadding = UDim2.fromOffset(8, 8)
		fGrid.SortOrder = Enum.SortOrder.LayoutOrder
		fGrid.Parent = fodderScroll

		local fPad = Instance.new("UIPadding")
		fPad.PaddingTop = UDim.new(0, 8)
		fPad.PaddingLeft = UDim.new(0, 10)
		fPad.PaddingRight = UDim.new(0, 10)
		fPad.PaddingBottom = UDim.new(0, 8)
		fPad.Parent = fodderScroll

		local fodderList: { Types.UnitInstance } = {}
		for guid, u in pairs(profile.Units) do
			if not u.IsLocked and not squadSet[guid] and not isUnitInMine(profile, guid) then
				table.insert(fodderList, u)
			end
		end
		table.sort(fodderList, function(a, b)
			local da = GameConfig.Units[a.UnitId]
			local db = GameConfig.Units[b.UnitId]
			local ra = if da then (RARITY_ORDER[da.Rarity] or 1) else 1
			local rb = if db then (RARITY_ORDER[db.Rarity] or 1) else 1
			if ra ~= rb then
				return ra < rb
			end
			return a.GUID < b.GUID
		end)

		local function updateSellPopupViewports()
			if not overlay.Parent or fodderScroll.AbsoluteSize.Y <= 1 then
				return
			end
			local viewTop = fodderScroll.AbsolutePosition.Y - fodderScroll.AbsoluteSize.Y * 0.1
			local viewBottom = fodderScroll.AbsolutePosition.Y + fodderScroll.AbsoluteSize.Y * 1.1
			local budget = math.max(0, MAX_TOTAL_VIEWPORTS - countActiveNonGridViewports())

			for _, ref in ipairs(sellRefs) do
				local h = ref.Holder
				local inWin = (h.AbsolutePosition.Y + h.AbsoluteSize.Y >= viewTop) and (h.AbsolutePosition.Y <= viewBottom)
				if not inWin and ref.Attached then
					ref.Attached = false
					clearViewportChildren(h)
				end
			end
			local mounted = 0
			for _, ref in ipairs(sellRefs) do
				if ref.Attached then
					mounted += 1
				end
			end
			for _, ref in ipairs(sellRefs) do
				if mounted >= budget then
					break
				end
				if not ref.Attached then
					local h = ref.Holder
					local inWin = (h.AbsolutePosition.Y + h.AbsoluteSize.Y >= viewTop) and (h.AbsolutePosition.Y <= viewBottom)
					if inWin then
						ref.Attached = true
						mounted += 1
						pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, h, ref.UnitId, false)
					end
				end
			end
		end

		for idx, fUnit in ipairs(fodderList) do
			local fDef = GameConfig.Units[fUnit.UnitId]
			local rar = if fDef then fDef.Rarity else "Common"
			local rPal = GlassPrimitives.GetRarityColors(rar)
			local fRow = math.floor((idx - 1) / 5)
			local fCol = (idx - 1) % 5
			local fTitlePhase = (fRow * 175 + fCol * 37) % 360
			local fBorderPhase = (fTitlePhase + 115) % 360

			local fBtn = Instance.new("TextButton")
			fBtn.LayoutOrder = idx
			fBtn.BackgroundColor3 = rPal.CardBg
			fBtn.BackgroundTransparency = 0.14
			fBtn.BorderSizePixel = 0
			fBtn.ClipsDescendants = true
			fBtn.Text = ""
			fBtn.AutoButtonColor = false
			fBtn.ZIndex = 95
			fBtn.Parent = fodderScroll

			local fc = Instance.new("UICorner")
			fc.CornerRadius = UDim.new(0, 8)
			fc.Parent = fBtn

			local fStroke = GlassPrimitives.AttachRarityStroke(fBtn, rar, 1.6, fBorderPhase)
			GlassPrimitives.AttachHoverScale(fBtn, fStroke.Stroke, 1.04)
			if selectedForSell[fUnit.GUID] then
				fStroke.SetRarity(rar, true, fBorderPhase)
			end

			GlassPrimitives.CreateRadialSpotlight(fBtn, rPal.Main, 96, 0.84, 0.42)

			local pHolder = Instance.new("Frame")
			pHolder.Position = UDim2.fromOffset(3, 3)
			pHolder.Size = UDim2.new(1, -6, 1, -24)
			pHolder.BackgroundTransparency = 1
			pHolder.ClipsDescendants = true
			pHolder.ZIndex = 97
			pHolder.Parent = fBtn

			local fVal = computeUnitSalvageTowerCoin(fUnit, soulLv)
			local coinLbl = Instance.new("TextLabel")
			coinLbl.Position = UDim2.fromOffset(5, 3)
			coinLbl.Size = UDim2.new(1, -10, 0, 14)
			coinLbl.BackgroundTransparency = 1
			coinLbl.Font = Enum.Font.BuilderSansBold
			coinLbl.TextSize = 10
			coinLbl.TextXAlignment = Enum.TextXAlignment.Left
			coinLbl.TextColor3 = AnimeTheme.Colors.TextGold
			coinLbl.Text = "+" .. AnimeTheme.FormatCompact(fVal)
			coinLbl.ZIndex = 98
			coinLbl.Parent = fBtn
			GlassPrimitives.ApplyTextStroke(coinLbl, 1.4)

			local fName = Instance.new("TextLabel")
			fName.Position = UDim2.new(0, 4, 1, -18)
			fName.Size = UDim2.new(1, -8, 0, 15)
			fName.BackgroundTransparency = 1
			fName.Font = Enum.Font.BuilderSansExtraBold
			fName.TextSize = 11
			fName.TextColor3 = AnimeTheme.Colors.TextPrimary
			fName.Text = if fDef then fDef.Name else fUnit.UnitId
			fName.TextTruncate = Enum.TextTruncate.AtEnd
			fName.ZIndex = 98
			fName.Parent = fBtn
			GlassPrimitives.ApplyTextConstraint(fName, 8, 11)
			GlassPrimitives.ApplyTextStroke(fName, 1.4)
			GlassPrimitives.ApplyMythicTitleGradient(fName, rar == "Mythical" or rar == "Craft", fTitlePhase)

			UIComponents.BindHoverTooltip(fBtn, function()
				return buildUnitHoverTooltipSpec(fBtn, fUnit.GUID)
			end)

			table.insert(sellRefs, {
				GUID = fUnit.GUID,
				UnitId = fUnit.UnitId,
				Rarity = rar,
				Stroke = fStroke,
				Holder = pHolder,
				Attached = false,
			})

			fBtn.Activated:Connect(function()
				local nextState = not (selectedForSell[fUnit.GUID] == true)
				selectedForSell[fUnit.GUID] = if nextState then true else nil
				fStroke.SetRarity(rar, nextState)
				updatePreview()
			end)
		end

		fodderScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(updateSellPopupViewports)
		task.defer(updateSellPopupViewports)

		GlassPrimitives.CreateGlassButton({
			Parent = topBar.Frame,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(168, 28),
			Text = "SELECT ALL SPARE",
			TextSize = 11,
			Preset = "Orange",
			IsPrimaryCTA = true,
			ZIndex = 96,
			OnClick = function()
				for _, ref in ipairs(sellRefs) do
					selectedForSell[ref.GUID] = true
					ref.Stroke.SetRarity(ref.Rarity, true)
				end
				updatePreview()
			end,
		})

		GlassPrimitives.CreateGlassButton({
			Parent = cardPanel.Frame,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -14),
			Size = UDim2.fromOffset(250, 42),
			Text = "SALVAGE SELECTED",
			TextSize = 15,
			Preset = "Gold",
			IsPrimaryCTA = true,
			ZIndex = 96,
			OnClick = function()
				local guids: { string } = {}
				for guid, picked in pairs(selectedForSell) do
					if picked then
						table.insert(guids, guid)
					end
				end
				if #guids == 0 then
					UIComponents.ShowToast("Select at least 1 unit to salvage!", "Warning")
					return
				end
				task.spawn(function()
					local ok, res = pcall(function()
						return Remotes.GetFunction(Remotes.FunctionNames.InventoryAction):InvokeServer({
							Action = "SellUnits",
							GUIDs = guids,
						})
					end)
					if ok and type(res) == "table" then
						local success = res.Success == true
						UIComponents.ShowToast(tostring(res.Message or "Sold units"), if success then "Success" else "Error")
						playSFX(if success then "Button" else "Error")
						if success then
							if overlay.Parent then
								overlay:Destroy()
							end
							activeSellPopup = nil
							sellPopupOpen = false
							lastScrollY = -9999
							updateVisibleUnitPortraits(true)
						end
					end
				end)
			end,
		})

		updatePreview()
	end

	openPresetsPopup = function()
		if activePresetsPopup and activePresetsPopup.Parent then
			activePresetsPopup:Destroy()
			activePresetsPopup = nil
		end

		local profile = UIComponents.GetProfile()
		if not profile then
			return
		end

		local overlay = Instance.new("TextButton")
		overlay.Name = "SquadPresetsPopupOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Color3.fromHex("#04060A")
		overlay.BackgroundTransparency = 0.42
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.ZIndex = 90
		overlay.Parent = UIComponents.GetPopupLayer()
		activePresetsPopup = overlay

		local cardPanel = GlassPrimitives.CreateGlassPanel(overlay, {
			Name = "PresetsGlassCard",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(490, 390),
			BackgroundTransparency = 0.14,
			CornerRadius = UDim.new(0, 12),
			StrokeColor = AnimeTheme.Colors.Profile.Light,
			StrokeThickness = 2.0,
			ZIndex = 92,
		})

		local closeBtn = UIComponents.CreateCloseButton(cardPanel.Frame, function()
			if overlay.Parent then
				overlay:Destroy()
			end
			activePresetsPopup = nil
		end)
		closeBtn.ZIndex = 98

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(22, 16)
		titleLbl.Size = UDim2.new(1, -72, 0, 24)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.BuilderSansExtraBold
		titleLbl.TextSize = 18
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = AnimeTheme.Colors.Profile.Light
		titleLbl.Text = "SQUAD PRESETS (1 - 5)"
		titleLbl.ZIndex = 95
		titleLbl.Parent = cardPanel.Frame
		GlassPrimitives.ApplyTextStroke(titleLbl, 1.6)

		local rowsList = Instance.new("Frame")
		rowsList.Position = UDim2.fromOffset(18, 54)
		rowsList.Size = UDim2.new(1, -36, 1, -72)
		rowsList.BackgroundTransparency = 1
		rowsList.ZIndex = 94
		rowsList.Parent = cardPanel.Frame

		local rLayout = Instance.new("UIListLayout")
		rLayout.FillDirection = Enum.FillDirection.Vertical
		rLayout.Padding = UDim.new(0, 8)
		rLayout.SortOrder = Enum.SortOrder.LayoutOrder
		rLayout.Parent = rowsList

		local maxPresets = GameConfig.ServerLimits.MaxSquadPresets or 5
		local presets = profile.SquadPresets or {}

		for i = 1, maxPresets do
			local preset = presets[i]
			local rowPanel = GlassPrimitives.CreateGlassPanel(rowsList, {
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, 56),
				BackgroundColor = Color3.fromRGB(0, 0, 0),
				BackgroundTransparency = 0.44,
				CornerRadius = UDim.new(0, 9),
				StrokeColor = if preset then AnimeTheme.Colors.Profile.Light else Color3.fromRGB(14, 10, 24),
				StrokeThickness = if preset then 1.2 else 0,
				StrokeTransparency = if preset then 0.30 else 1,
				ZIndex = 94,
			})

			local slotLbl = Instance.new("TextLabel")
			slotLbl.Position = UDim2.fromOffset(12, 8)
			slotLbl.Size = UDim2.new(1, -184, 0, 20)
			slotLbl.BackgroundTransparency = 1
			slotLbl.Font = Enum.Font.BuilderSansExtraBold
			slotLbl.TextSize = 14
			slotLbl.TextXAlignment = Enum.TextXAlignment.Left
			slotLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
			slotLbl.Text = if preset then preset.Name else string.format("Preset #%d (Empty)", i)
			slotLbl.TextTruncate = Enum.TextTruncate.AtEnd
			slotLbl.ZIndex = 95
			slotLbl.Parent = rowPanel.Frame

			local detailLbl = Instance.new("TextLabel")
			detailLbl.Position = UDim2.fromOffset(12, 30)
			detailLbl.Size = UDim2.new(1, -184, 0, 16)
			detailLbl.BackgroundTransparency = 1
			detailLbl.Font = Enum.Font.BuilderSansBold
			detailLbl.TextSize = 11
			detailLbl.TextXAlignment = Enum.TextXAlignment.Left
			detailLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
			detailLbl.Text = if preset then string.format("%d Units saved", #preset.UnitGUIDs) else "No units saved yet"
			detailLbl.ZIndex = 95
			detailLbl.Parent = rowPanel.Frame

			GlassPrimitives.CreateGlassButton({
				Parent = rowPanel.Frame,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -92, 0.5, 0),
				Size = UDim2.fromOffset(76, 32),
				Text = "Save",
				TextSize = 12,
				Preset = "Purple",
				IsPrimaryCTA = true,
				ZIndex = 96,
				OnClick = function()
					invokeInventory({
						Action = "SavePreset",
						PresetIndex = i,
						PresetName = string.format("Squad %d", i),
					}, function()
						if overlay.Parent then
							overlay:Destroy()
						end
						activePresetsPopup = nil
						openPresetsPopup()
					end)
				end,
			})

			local loadBtn = GlassPrimitives.CreateGlassButton({
				Parent = rowPanel.Frame,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(74, 32),
				Text = "Load",
				TextSize = 12,
				Preset = "Green",
				IsPrimaryCTA = true,
				ZIndex = 96,
				OnClick = function()
					invokeInventory({
						Action = "LoadPreset",
						PresetIndex = i,
					}, function()
						if overlay.Parent then
							overlay:Destroy()
						end
						activePresetsPopup = nil
					end)
				end,
			})
			loadBtn.SetEnabled(preset ~= nil)
		end
	end

	-- ========================================================================
	-- REFRESH: STATS PANEL, HOTBAR, UNITS GRID, GEAR GRID
	-- ========================================================================
	local function refreshStatsAndShowcase(profile: Types.PlayerProfileData?, overrideGuid: string?)
		local selectedGuid = overrideGuid or UIComponents.GetSelectedUnitGUID()
		local unit = if profile and selectedGuid and profile.Units then profile.Units[selectedGuid] else nil

		if isPanelVisible then
			local useCameraStage = UnitShowcaseRoom.IsCameraStageAvailable()
			towerFallbackHolder.Visible = (not useCameraStage)
			dragHitArea.Visible = useCameraStage
			dragHintLabel.Visible = useCameraStage and (unit ~= nil)
			UnitShowcaseRoom.ShowUnit(unit)
		end

		if not profile or not unit then
			statsBody.Visible = false
			statsEmptyLabel.Visible = true
			codexStrip.Frame.Visible = false
			return
		end

		statsBody.Visible = true
		statsEmptyLabel.Visible = false
		codexStrip.Frame.Visible = true

		local def = GameConfig.Units[unit.UnitId]
		local rarity = if def then def.Rarity else "Common"
		local rPal = GlassPrimitives.GetRarityColors(rarity)
		local potCol = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
		local seriesCfg = if def then (GameConfig.SeriesInfo :: { [string]: any })[def.Series] else nil

		local isMythicOrCraft = (rarity == "Mythical" or rarity == "Craft")
		local isSecret = (rarity == "Secret")
		rarityTopWash.BackgroundColor3 = if isSecret then Color3.fromHex("#450A0A") else rPal.Main
		rarityTopWash.BackgroundTransparency = if isSecret then 0.35 else 0.78
		unitNameLbl.Text = if def then def.Name else unit.UnitId
		unitNameLbl.TextColor3 = if isSecret then Color3.fromHex("#FFE4E6") else Color3.new(1, 1, 1)
		GlassPrimitives.ApplyMythicTitleGradient(unitNameLbl, isMythicOrCraft, 0)

		rarBadgeLbl.Text = string.upper(rarity)
		rarBadgeLbl.TextColor3 = rPal.Main:Lerp(Color3.new(1, 1, 1), 0.25)
		rarBadgePanel.Frame.BackgroundColor3 = if isSecret then Color3.fromHex("#450A0A") else rPal.Main
		rarBadgePanel.Frame.BackgroundTransparency = if isSecret then 0.18 else 0.72
		rarBadgePanel.Stroke.Enabled = true
		rarBadgePanel.Stroke.Thickness = if isSecret then 2.0 else 1.5
		rarBadgePanel.Stroke.Transparency = 0
		for _, ch in ipairs(rarBadgePanel.Stroke:GetChildren()) do
			if ch:IsA("UIGradient") then
				ch:Destroy()
			end
		end
		if isMythicOrCraft then
			rarBadgePanel.Stroke.Color = Color3.new(1, 1, 1)
			local rbGrad = Instance.new("UIGradient")
			rbGrad.Name = "RarityBadgeRainbow"
			rbGrad.Rotation = 45
			rbGrad.Parent = rarBadgePanel.Stroke
			LivingUIMotion.AttachMythicRainbow(rbGrad, 54, 115)
		else
			rarBadgePanel.SetBorderColor(rPal.Main)
		end

		seriesBadgeLbl.Text = if seriesCfg then seriesCfg.DisplayName else (if def then def.Series else "--")
		seriesBadgeLbl.TextColor3 = Color3.fromRGB(220, 224, 234)

		local potRank = tostring(unit.Potential)
		local potCol = AnimeTheme.Colors.Potential[potRank] or AnimeTheme.Colors.TextGold
		local isHighPot = (potRank == "S" or potRank == "A")
		potBadgeLbl.Text = "POT " .. potRank
		potBadgeLbl.TextColor3 = Color3.new(1, 1, 1)
		potTextGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.55, potCol:Lerp(Color3.new(1, 1, 1), 0.25)),
			ColorSequenceKeypoint.new(1.0, potCol),
		})
		local potTextStroke = potBadgeLbl:FindFirstChildOfClass("UIStroke")
		if potTextStroke then
			potTextStroke.Color = potCol:Lerp(Color3.fromRGB(8, 6, 12), 0.78)
		end
		potBadgePanel.Frame.BackgroundColor3 = potCol:Lerp(Color3.fromHex("#090B12"), 0.80)
		potBadgePanel.Frame.BackgroundTransparency = if isHighPot then 0.14 else 0.24
		potBadgePanel.Stroke.Thickness = if potRank == "S" then 1.8 elseif potRank == "A" then 1.6 else 1.3
		potBadgePanel.Stroke.Transparency = if isHighPot then 0.04 else 0.14
		if isHighPot then
			potBadgePanel.SetBorderGradient(ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, potCol),
				ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1.0, potCol),
			}))
		else
			potBadgePanel.SetBorderGradient(nil)
			potBadgePanel.SetBorderColor(potCol)
		end
		potGlowAura.BackgroundColor3 = potCol
		potGlowAura.BackgroundTransparency = if potRank == "S" then 0.68 elseif potRank == "A" then 0.76 else 0.86
		potGlowAura.Visible = (potRank ~= "D")

		local isEvoStage = unit.IsEvolved == true or (def ~= nil and def.IsEvolvedForm == true)
		stageBadgeLbl.Text = if isEvoStage then "EVOLVED" else "BASE"
		stageBadgeLbl.TextColor3 = Color3.fromRGB(190, 196, 208)

		passiveTitleLbl.Text = if def then def.PassiveName else "Passive"
		passiveBonusLbl.Text = formatPassiveBonusText(def)

		local soulLv = math.max(1, profile.SoulTowerLevel or 1)
		local maxSoulLv = GameConfig.ServerLimits.MaxSoulTowerLevel or 60
		local reqSoulLv = if def and def.IsEvolvedForm then 45 else 30
		soulLeftLbl.Text = string.format("Lv. %d / %d", soulLv, maxSoulLv)
		soulProgBar.SetProgress(math.clamp(soulLv / math.max(1, maxSoulLv), 0, 1))

		if def and def.EvolvesTo then
			if unit.Potential == "S" and soulLv >= reqSoulLv then
				soulRightLbl.Text = "Evo Ready!"
				soulRightLbl.TextColor3 = AnimeTheme.Colors.TextGreen
			else
				soulRightLbl.Text = string.format("Evo: S & Lv.%d", reqSoulLv)
				soulRightLbl.TextColor3 = AnimeTheme.Colors.TextGold
			end
		elseif soulLv >= maxSoulLv then
			soulRightLbl.Text = "MAX"
			soulRightLbl.TextColor3 = AnimeTheme.Colors.TextCyan
		else
			soulRightLbl.Text = if isEvoStage then "Evolved Form" else "Final Stage"
			soulRightLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		end

		local stats = StatCalculator.CalculateUnitFinalStats(unit, profile)
		dmgRow.SetStat(AnimeTheme.FormatCompact(stats.Damage), unit.StatRanks.Damage)
		hpRow.SetStat(AnimeTheme.FormatCompact(stats.MaxHP), unit.StatRanks.HP)
		spdRow.SetStat(string.format("%.1f", stats.Speed), unit.StatRanks.Speed)

		local estDps = computeEstDPS(stats)
		estDpsValueLbl.Text = AnimeTheme.FormatCompact(estDps)
		critValueLbl.Text = string.format("%d%%  |  %.2fx", math.floor(stats.CritRate * 100 + 0.5), stats.CritDamage)
		if def then
			skillValueLbl.Text = string.format("%s (%s %.2fx)", def.SkillName, def.SkillTarget, def.SkillMultiplier)
		else
			skillValueLbl.Text = "--"
		end

		-- Gear slot button summaries
		local eqMap = (unit.EquippedGear or {}) :: { [string]: string? }
		local equips = profile.Equipments or {}
		local wEq = if eqMap.Weapon then equips[eqMap.Weapon] else nil
		if wEq then
			local tVis = getEquipTierVisual(wEq)
			weaponSlotBtn.SetText(string.format("%s +%d", findEquipmentName(wEq), wEq.EnhanceLevel))
			weaponSlotBtn.SetAccent(tVis.Bg, tVis.Border, nil, 1.3, 0.25)
		else
			weaponSlotBtn.SetText("Weapon: Empty")
			weaponSlotBtn.SetAccent(Color3.fromRGB(0, 0, 0), Color3.fromRGB(14, 10, 24), nil, 0, 1)
		end

		local nEq = if eqMap.Necklace then equips[eqMap.Necklace] else nil
		if nEq then
			local tVis = getEquipTierVisual(nEq)
			necklaceSlotBtn.SetText(string.format("%s +%d", findEquipmentName(nEq), nEq.EnhanceLevel))
			necklaceSlotBtn.SetAccent(tVis.Bg, tVis.Border, nil, 1.3, 0.25)
		else
			necklaceSlotBtn.SetText("Necklace: Empty")
			necklaceSlotBtn.SetAccent(Color3.fromRGB(0, 0, 0), Color3.fromRGB(14, 10, 24), nil, 0, 1)
		end

		local squadSet = buildSquadSet(profile)
		local isEquipped = squadSet[unit.GUID] == true
		if isEquipped then
			equipToggleBtn.SetText("Unequip")
			equipToggleBtn.SetPreset("Red")
		else
			equipToggleBtn.SetText("Equip")
			equipToggleBtn.SetPreset("Green")
		end

		local hasEvo = def ~= nil and def.EvolvesTo ~= nil
		local canEvolve = hasEvo and unit.Potential == "S" and soulLv >= reqSoulLv
		evolveBtn.SetEnabled(hasEvo)
		evolveBtn.SetText(if canEvolve then "Evolve!" else "Evolve")
		evolveBtn.SetPreset(if canEvolve then "HoloEvolve" else "Purple")
		evolveSheen.Visible = canEvolve

		if unit.IsLocked then
			lockUnitBtn.SetPreset("Orange")
		else
			lockUnitBtn.SetAccent(Color3.fromHex("#2B1A0E"), Color3.fromHex("#B36023"), nil, 1.8, 0.15, Color3.new(1, 1, 1), 0.10)
		end
	end

	local function refreshSquadHotbar(profile: Types.PlayerProfileData?)
		local maxSlots = if profile then getMaxSquadSlots(profile) else 4
		local activeSquad = if profile and profile.ActiveSquad then profile.ActiveSquad else {}
		local unitsMap = if profile and profile.Units then profile.Units else {}
		local soulLv = if profile then math.max(1, profile.SoulTowerLevel or 1) else 1
		local selectedGuid = UIComponents.GetSelectedUnitGUID()

		hotbarTitle.Text = string.format("SQUAD (%d/%d)", #activeSquad, maxSlots)
		local slotSize = 78
		local slotGap = 10
		local targetWidth = math.max(360, maxSlots * slotSize + (maxSlots - 1) * slotGap + 28)
		hotbarPanel.Frame.Size = UDim2.fromOffset(targetWidth, 118)

		-- Rebuild slots only if maxSlots changed
		if #squadSlots ~= maxSlots then
			for _, slot in ipairs(squadSlots) do
				if slot.Button.Parent then
					slot.Button:Destroy()
				end
			end
			table.clear(squadSlots)

			for i = 1, maxSlots do
				local btn = Instance.new("TextButton")
				btn.Name = "HotbarSlot_" .. tostring(i)
				btn.LayoutOrder = i
				btn.Size = UDim2.fromOffset(slotSize, slotSize)
				btn.BackgroundColor3 = Color3.fromHex("#0B0B10")
				btn.BackgroundTransparency = 0.14
				btn.BorderSizePixel = 0
				btn.ClipsDescendants = true
				btn.AutoButtonColor = false
				btn.Text = ""
				btn.ZIndex = 48
				btn.Parent = hotbarSlotsRow

				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 8)
				corner.Parent = btn

				local rStroke = GlassPrimitives.AttachRarityStroke(btn, Color3.fromHex("#3F3F46"), 1.6, ((i - 1) * 70) % 360)
				GlassPrimitives.AttachHoverScale(btn, rStroke.Stroke, 1.05)

				local spot = GlassPrimitives.CreateRadialSpotlight(btn, Color3.fromHex("#3F3F46"), 49, 0.88, 0.50)
				spot.Visible = false

				local pHolder = Instance.new("Frame")
				pHolder.Position = UDim2.fromOffset(2, 2)
				pHolder.Size = UDim2.new(1, -4, 1, -4)
				pHolder.BackgroundTransparency = 1
				pHolder.ClipsDescendants = true
				pHolder.ZIndex = 50
				pHolder.Parent = btn

				local slotNumLbl = Instance.new("TextLabel")
				slotNumLbl.Position = UDim2.fromOffset(5, 3)
				slotNumLbl.Size = UDim2.fromOffset(18, 14)
				slotNumLbl.BackgroundTransparency = 1
				slotNumLbl.Font = Enum.Font.BuilderSansExtraBold
				slotNumLbl.TextSize = 12
				slotNumLbl.TextXAlignment = Enum.TextXAlignment.Left
				slotNumLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
				slotNumLbl.Text = tostring(i)
				slotNumLbl.ZIndex = 51
				slotNumLbl.Parent = btn
				GlassPrimitives.ApplyTextStroke(slotNumLbl, 1.4)

				local potLbl = Instance.new("TextLabel")
				potLbl.AnchorPoint = Vector2.new(1, 0)
				potLbl.Position = UDim2.new(1, -5, 0, 2)
				potLbl.Size = UDim2.fromOffset(22, 16)
				potLbl.BackgroundTransparency = 1
				potLbl.Font = Enum.Font.BuilderSansExtraBold
				potLbl.TextSize = 14
				potLbl.TextColor3 = AnimeTheme.Colors.TextGold
				potLbl.Text = ""
				potLbl.ZIndex = 51
				potLbl.Parent = btn
				GlassPrimitives.ApplyTextStroke(potLbl, 1.5)

				local lvLbl = Instance.new("TextLabel")
				lvLbl.AnchorPoint = Vector2.new(0, 1)
				lvLbl.Position = UDim2.new(0, 5, 1, -3)
				lvLbl.Size = UDim2.new(1, -10, 0, 14)
				lvLbl.BackgroundTransparency = 1
				lvLbl.Font = Enum.Font.BuilderSansBold
				lvLbl.TextSize = 12
				lvLbl.TextXAlignment = Enum.TextXAlignment.Right
				lvLbl.TextColor3 = Color3.new(1, 1, 1)
				lvLbl.Text = ""
				lvLbl.ZIndex = 51
				lvLbl.Parent = btn
				GlassPrimitives.ApplyTextStroke(lvLbl, 1.4)

				local emptyLbl = Instance.new("TextLabel")
				emptyLbl.Size = UDim2.fromScale(1, 1)
				emptyLbl.BackgroundTransparency = 1
				emptyLbl.Font = Enum.Font.BuilderSansExtraBold
				emptyLbl.TextSize = 24
				emptyLbl.TextColor3 = Color3.fromHex("#52525B")
				emptyLbl.Text = "+"
				emptyLbl.ZIndex = 50
				emptyLbl.Parent = btn

				local ref: SquadSlotRef = {
					Index = i,
					Button = btn,
					RarityStroke = rStroke,
					Spotlight = spot,
					PortraitHolder = pHolder,
					SlotNumLabel = slotNumLbl,
					PotLabel = potLbl,
					LevelLabel = lvLbl,
					EmptyLabel = emptyLbl,
					CurrentGUID = nil,
					CurrentUnitId = nil,
					Attached = false,
				}
				table.insert(squadSlots, ref)

				UIComponents.BindHoverTooltip(btn, function()
					if ref.CurrentGUID then
						return buildUnitHoverTooltipSpec(btn, ref.CurrentGUID)
					end
					return {
						Owner = btn,
						Title = "EMPTY SQUAD SLOT #" .. tostring(i),
						Description = "Select a unit from the bag and click Equip to deploy it here.",
						AccentColor = Color3.fromHex("#3F3F46"),
					}
				end)

				btn.Activated:Connect(function()
					playSFX("Button")
					if ref.CurrentGUID then
						UIComponents.SetSelectedUnitGUID(ref.CurrentGUID)
						refresh(UIComponents.GetProfile())
					else
						UIComponents.ShowToast("Select a unit on the left and click Equip!", "Info")
					end
				end)
			end
		end

		for i, slot in ipairs(squadSlots) do
			local guid = activeSquad[i]
			local unit = if guid then unitsMap[guid] else nil
			if unit then
				local def = GameConfig.Units[unit.UnitId]
				local rar = if def then def.Rarity else "Common"
				local rPal = GlassPrimitives.GetRarityColors(rar)
				local isSel = (selectedGuid == unit.GUID)

				slot.CurrentGUID = unit.GUID
				slot.Button.BackgroundColor3 = rPal.CardBg
				slot.Button.BackgroundTransparency = 0.12
				slot.Spotlight.Visible = true
				GlassPrimitives.SetRadialSpotlightColor(slot.Spotlight, rPal.Main)
				slot.RarityStroke.Stroke.Enabled = true
				slot.RarityStroke.SetRarity(rar, isSel, ((i - 1) * 70) % 360)
				slot.PotLabel.Text = tostring(unit.Potential)
				slot.PotLabel.TextColor3 = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
				slot.LevelLabel.Text = "Lv." .. tostring(soulLv)
				slot.EmptyLabel.Visible = false

				if slot.CurrentUnitId ~= unit.UnitId or not slot.Attached then
					slot.CurrentUnitId = unit.UnitId
					slot.Attached = true
					clearViewportChildren(slot.PortraitHolder)
					pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, slot.PortraitHolder, unit.UnitId, false)
				end
			else
				slot.CurrentGUID = nil
				slot.CurrentUnitId = nil
				slot.Button.BackgroundColor3 = Color3.fromHex("#08080D")
				slot.Button.BackgroundTransparency = 0.22
				slot.Spotlight.Visible = false
				slot.RarityStroke.SetRarity(Color3.fromHex("#2D2D3A"), false)
				slot.RarityStroke.Stroke.Enabled = false
				slot.PotLabel.Text = ""
				slot.LevelLabel.Text = ""
				slot.EmptyLabel.Visible = true
				if slot.Attached then
					slot.Attached = false
					clearViewportChildren(slot.PortraitHolder)
				end
			end
		end
	end

	local function updateUnitCardSelectionVisuals(selectedGuid: string?)
		for _, entry in ipairs(renderedUnitCards) do
			local isSelected = (selectedGuid ~= nil and entry.GUID == selectedGuid)
			local isHovered = (hoveredUnitGUID ~= nil and entry.GUID == hoveredUnitGUID)
			entry.RarityStroke.SetRarity(entry.RarityName, isSelected, entry.PhaseDeg)
			local targetTrans = if (entry.IsEquipped or isSelected or isHovered) then 1 else 0.40
			TweenService:Create(entry.DimOverlay, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = targetTrans,
			}):Play()
		end
	end

	local function createEmptyPlaceholderSlot(idx: number)
		local slot = Instance.new("Frame")
		slot.Name = "EmptyUnitSlot_" .. tostring(idx)
		slot.LayoutOrder = idx
		slot.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		slot.BackgroundTransparency = 0.68
		slot.BorderSizePixel = 0
		slot.ClipsDescendants = true
		slot.ZIndex = 47
		slot.Parent = unitsScroll

		local sAspect = Instance.new("UIAspectRatioConstraint")
		sAspect.AspectRatio = 1.0
		sAspect.DominantAxis = Enum.DominantAxis.Width
		sAspect.Parent = slot

		local sCorner = Instance.new("UICorner")
		sCorner.CornerRadius = UDim.new(0, 8)
		sCorner.Parent = slot

		local sStroke = Instance.new("UIStroke")
		sStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		sStroke.Color = Color3.fromRGB(45, 48, 62)
		sStroke.Thickness = 1
		sStroke.Transparency = 0.62
		sStroke.Parent = slot

		local dot = Instance.new("TextLabel")
		dot.Size = UDim2.fromScale(1, 1)
		dot.BackgroundTransparency = 1
		dot.Font = Enum.Font.BuilderSansMedium
		dot.TextSize = 18
		dot.TextColor3 = Color3.fromRGB(72, 78, 96)
		dot.TextTransparency = 0.45
		dot.Text = "+"
		dot.ZIndex = 48
		dot.Parent = slot
	end

	local function createUnitCard(
		unit: Types.UnitInstance,
		idx: number,
		soulLv: number,
		isSelected: boolean,
		isEquipped: boolean,
		profile: Types.PlayerProfileData
	)
		local def = GameConfig.Units[unit.UnitId]
		local rarity = if def then def.Rarity else "Common"
		local rPal = GlassPrimitives.GetRarityColors(rarity)

		-- Phase-staggered rainbow for 3-column square grid
		local row = math.floor((idx - 1) / 3)
		local col = (idx - 1) % 3
		local titlePhase = (row * 175 + col * 37) % 360
		local borderPhase = (titlePhase + 115) % 360

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "UnitCard_" .. unit.UnitId
		cardBtn.LayoutOrder = idx
		cardBtn.BackgroundColor3 = rPal.CardBg
		cardBtn.BackgroundTransparency = 0.12
		cardBtn.BorderSizePixel = 0
		cardBtn.ClipsDescendants = true
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = false
		cardBtn.ZIndex = 48
		cardBtn.Parent = unitsScroll

		local cAspect = Instance.new("UIAspectRatioConstraint")
		cAspect.AspectRatio = 1.0
		cAspect.DominantAxis = Enum.DominantAxis.Width
		cAspect.Parent = cardBtn

		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = UDim.new(0, 8)
		cCorner.Parent = cardBtn

		local rStroke = GlassPrimitives.AttachRarityStroke(cardBtn, rarity, 1.8, borderPhase)
		GlassPrimitives.AttachHoverScale(cardBtn, rStroke.Stroke, 1.05, rPal.Main:Lerp(Color3.new(1, 1, 1), 0.55))
		if isSelected then
			rStroke.SetRarity(rarity, true, borderPhase)
		end

		-- Subtle rarity spotlight behind bust portrait
		GlassPrimitives.CreateRadialSpotlight(cardBtn, rPal.Main, 49, 0.90, 0.44)

		-- Full-square Bust Portrait (framed cleanly behind corner tags + bottom name strip)
		local portraitHolder = Instance.new("Frame")
		portraitHolder.Position = UDim2.fromOffset(2, 2)
		portraitHolder.Size = UDim2.new(1, -4, 1, -4)
		portraitHolder.ClipsDescendants = true
		portraitHolder.BackgroundTransparency = 1
		portraitHolder.Active = false
		portraitHolder.ZIndex = 50
		portraitHolder.Parent = cardBtn

		local dimOverlay = Instance.new("Frame")
		dimOverlay.Name = "DimOverlay"
		dimOverlay.Size = UDim2.fromScale(1, 1)
		dimOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
		dimOverlay.BackgroundTransparency = if (isEquipped or isSelected) then 1 else 0.40
		dimOverlay.BorderSizePixel = 0
		dimOverlay.Active = false
		dimOverlay.ZIndex = 51
		dimOverlay.Parent = cardBtn
		local dimC = Instance.new("UICorner")
		dimC.CornerRadius = UDim.new(0, 8)
		dimC.Parent = dimOverlay

		-- Top-Left: Compact Lv.<SoulTowerLevel> pill + Potential rank
		local lvPill = Instance.new("Frame")
		lvPill.Position = UDim2.fromOffset(4, 4)
		lvPill.Size = UDim2.fromOffset(34, 14)
		lvPill.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		lvPill.BackgroundTransparency = 0.42
		lvPill.BorderSizePixel = 0
		lvPill.Active = false
		lvPill.ZIndex = 51
		lvPill.Parent = cardBtn
		local lvC = Instance.new("UICorner")
		lvC.CornerRadius = UDim.new(0, 4)
		lvC.Parent = lvPill

		local lvLbl = Instance.new("TextLabel")
		lvLbl.Position = UDim2.fromOffset(3, 0)
		lvLbl.Size = UDim2.new(1, -4, 1, 0)
		lvLbl.BackgroundTransparency = 1
		lvLbl.Font = Enum.Font.BuilderSansBold
		lvLbl.TextSize = 9
		lvLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvLbl.TextColor3 = Color3.new(1, 1, 1)
		lvLbl.Text = "Lv." .. tostring(soulLv)
		lvLbl.Active = false
		lvLbl.ZIndex = 52
		lvLbl.Parent = lvPill
		GlassPrimitives.ApplyDropShadow(lvLbl, 1, 0.45)

		local potBadge = Instance.new("TextLabel")
		potBadge.Position = UDim2.fromOffset(5, 19)
		potBadge.Size = UDim2.fromOffset(28, 14)
		potBadge.BackgroundTransparency = 1
		potBadge.Font = Enum.Font.BuilderSansExtraBold
		potBadge.TextSize = 10
		potBadge.TextXAlignment = Enum.TextXAlignment.Left
		potBadge.TextColor3 = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
		potBadge.Text = tostring(unit.Potential)
		potBadge.Active = false
		potBadge.ZIndex = 52
		potBadge.Parent = cardBtn
		GlassPrimitives.ApplyDropShadow(potBadge, 1, 0.45)

		-- Top-Right: Compact Gacha Rarity badge, stacked above Equipped & Lock badges
		local rarPill = Instance.new("Frame")
		rarPill.Name = "RarityPillTag"
		rarPill.AnchorPoint = Vector2.new(1, 0)
		rarPill.Position = UDim2.new(1, -4, 0, 4)
		rarPill.Size = UDim2.fromOffset(20, 14)
		rarPill.BackgroundColor3 = rPal.Main
		rarPill.BackgroundTransparency = 0.65
		rarPill.BorderSizePixel = 0
		rarPill.Active = false
		rarPill.ZIndex = 52
		rarPill.Parent = cardBtn
		local rarC = Instance.new("UICorner")
		rarC.CornerRadius = UDim.new(0, 4)
		rarC.Parent = rarPill
		local rarS = Instance.new("UIStroke")
		rarS.Color = rPal.Main
		rarS.Thickness = 1.1
		rarS.Transparency = 0.12
		rarS.Parent = rarPill
		local rarTxt = Instance.new("TextLabel")
		rarTxt.Size = UDim2.fromScale(1, 1)
		rarTxt.BackgroundTransparency = 1
		rarTxt.Font = Enum.Font.BuilderSansExtraBold
		rarTxt.TextSize = 9
		rarTxt.TextColor3 = rPal.Main:Lerp(Color3.new(1, 1, 1), 0.30)
		rarTxt.Text = RARITY_SHORT_CODE[rarity] or "C"
		rarTxt.Active = false
		rarTxt.ZIndex = 53
		rarTxt.Parent = rarPill
		GlassPrimitives.ApplyTextStroke(rarTxt, 1.2, Color3.fromRGB(5, 4, 10))

		-- Stacked green Equipped pill
		local eqBadge = Instance.new("Frame")
		eqBadge.Name = "EquippedCheckPill"
		eqBadge.AnchorPoint = Vector2.new(1, 0)
		eqBadge.Position = UDim2.new(1, -4, 0, 20)
		eqBadge.Size = UDim2.fromOffset(22, 13)
		eqBadge.BackgroundColor3 = Color3.fromHex("#16A34A")
		eqBadge.BorderSizePixel = 0
		eqBadge.Visible = isEquipped
		eqBadge.Active = false
		eqBadge.ZIndex = 52
		eqBadge.Parent = cardBtn
		local eqC = Instance.new("UICorner")
		eqC.CornerRadius = UDim.new(0, 4)
		eqC.Parent = eqBadge
		local eqS = Instance.new("UIStroke")
		eqS.Color = Color3.fromHex("#86EFAC")
		eqS.Thickness = 1.0
		eqS.Parent = eqBadge
		local eqTxt = Instance.new("TextLabel")
		eqTxt.Size = UDim2.fromScale(1, 1)
		eqTxt.BackgroundTransparency = 1
		eqTxt.Font = Enum.Font.BuilderSansExtraBold
		eqTxt.TextSize = 8
		eqTxt.TextColor3 = Color3.new(1, 1, 1)
		eqTxt.Text = "EQ"
		eqTxt.Active = false
		eqTxt.ZIndex = 53
		eqTxt.Parent = eqBadge

		local lockImg = AnimeIcons.CreateImage(cardBtn, "Icon_LockClosed", {
			Name = "LockIconAI",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 35),
			Size = UDim2.fromOffset(12, 12),
			DropShadow = false,
			ZIndex = 52,
		})
		lockImg.Active = false
		lockImg.Visible = (unit.IsLocked == true)

		-- Bottom (~28%): Dark translucent gradient footer scrim + centered bold unit name
		local nameScrim = Instance.new("Frame")
		nameScrim.AnchorPoint = Vector2.new(0, 1)
		nameScrim.Position = UDim2.fromScale(0, 1)
		nameScrim.Size = UDim2.new(1, 0, 0.28, 2)
		nameScrim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		nameScrim.BackgroundTransparency = 0
		nameScrim.BorderSizePixel = 0
		nameScrim.Active = false
		nameScrim.ZIndex = 50
		nameScrim.Parent = cardBtn
		local nsC = Instance.new("UICorner")
		nsC.CornerRadius = UDim.new(0, 8)
		nsC.Parent = nameScrim
		local nsGrad = Instance.new("UIGradient")
		nsGrad.Rotation = 90
		nsGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.52),
			NumberSequenceKeypoint.new(1.0, 0.08),
		})
		nsGrad.Parent = nameScrim

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(5, 2)
		nameLbl.Size = UDim2.new(1, -10, 1, -3)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.BuilderSansExtraBold
		nameLbl.TextSize = 13
		nameLbl.TextXAlignment = Enum.TextXAlignment.Center
		nameLbl.TextColor3 = if rarity == "Secret" then Color3.fromHex("#FFE4E6") else Color3.new(1, 1, 1)
		nameLbl.Text = if def then def.Name else unit.UnitId
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Active = false
		nameLbl.ZIndex = 52
		nameLbl.Parent = nameScrim
		GlassPrimitives.ApplyTextConstraint(nameLbl, 10, 13)
		GlassPrimitives.ApplyTextStroke(nameLbl, 1.6, Color3.fromHex("#000000"))
		GlassPrimitives.ApplyMythicTitleGradient(nameLbl, rarity == "Mythical" or rarity == "Craft", titlePhase)

		UIComponents.BindHoverTooltip(cardBtn, function()
			return buildUnitHoverTooltipSpec(cardBtn, unit.GUID)
		end)

		-- Live Hover Preview: smoothly illuminates card + immediately previews 3D model & stats without clicking
		cardBtn.MouseEnter:Connect(function()
			hoveredUnitGUID = unit.GUID
			hoverPreviewToken += 1
			TweenService:Create(dimOverlay, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
			if isPanelVisible then
				refreshStatsAndShowcase(UIComponents.GetProfile() or profile, unit.GUID)
			end
		end)

		cardBtn.MouseLeave:Connect(function()
			local isCurrentlySel = (UIComponents.GetSelectedUnitGUID() == unit.GUID)
			if not isEquipped and not isCurrentlySel then
				TweenService:Create(dimOverlay, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 0.40,
				}):Play()
			end
			if hoveredUnitGUID == unit.GUID then
				hoveredUnitGUID = nil
				hoverPreviewToken += 1
				local myToken = hoverPreviewToken
				task.delay(0.11, function()
					if hoverPreviewToken == myToken and isPanelVisible and hoveredUnitGUID == nil then
						refreshStatsAndShowcase(UIComponents.GetProfile() or profile, nil)
					end
				end)
			end
		end)

		table.insert(renderedUnitCards, {
			GUID = unit.GUID,
			UnitId = unit.UnitId,
			CardButton = cardBtn,
			RarityStroke = rStroke,
			RarityName = rarity,
			PhaseDeg = borderPhase,
			PortraitHolder = portraitHolder,
			LVLabel = lvLbl,
			PotBadge = potBadge,
			EQBadge = eqBadge,
			LockIcon = lockImg,
			DimOverlay = dimOverlay,
			IsEquipped = isEquipped,
			Attached = false,
		})

		cardBtn.Activated:Connect(function()
			playSFX("Button")
			hoverPreviewToken += 1
			UIComponents.SetSelectedUnitGUID(unit.GUID)
			updateUnitCardSelectionVisuals(unit.GUID)
			refreshSquadHotbar(UIComponents.GetProfile() or profile)
			refreshStatsAndShowcase(UIComponents.GetProfile() or profile, unit.GUID)
		end)
	end

	local function refreshUnitsGrid(profile: Types.PlayerProfileData?)
		if not profile then
			table.clear(renderedUnitCards)
			lastScrollY = -9999
			lastUnitsGridKey = ""
			clearChildren(unitsScroll)
			capacityLabel.Text = "Units: 0 / 150"
			equipBestBtn.SetEnabled(false)
			unequipAllBtn.SetEnabled(false)
			refreshSquadHotbar(nil)
			refreshStatsAndShowcase(nil)
			return
		end

		local maxCap = getMaxUnitCapacity(profile)
		local totalCount = countDict(profile.Units)
		local activeCount = if profile.ActiveSquad then #profile.ActiveSquad else 0
		capacityLabel.Text = string.format("Units: %d / %d", totalCount, maxCap)
		equipBestBtn.SetEnabled(totalCount > 0)
		unequipAllBtn.SetEnabled(activeCount > 0)

		local squadSet = buildSquadSet(profile)
		local activeFilter = FILTER_ORDER[filterIdx]
		local activeSort = SORT_ORDER[sortIdx]
		local lowerQuery = string.lower(searchQuery)

		local list: { Types.UnitInstance } = {}
		for _, unit in pairs(profile.Units or {}) do
			local def = GameConfig.Units[unit.UnitId]
			local name = if def then def.Name else unit.UnitId
			local rar = if def then def.Rarity else "Common"
			local series = if def then def.Series else "DragonBall"

			local passFilter = true
			if activeFilter == "Squad" then
				passFilter = (squadSet[unit.GUID] == true)
			elseif activeFilter == "Mythical+" then
				passFilter = (RARITY_ORDER[rar] or 1) >= RARITY_ORDER.Mythical
			elseif activeFilter == "DragonBall" or activeFilter == "OnePiece" or activeFilter == "JujutsuKaisen" then
				passFilter = (series == activeFilter)
			end

			local passSearch = (lowerQuery == "")
				or (string.find(string.lower(name), lowerQuery, 1, true) ~= nil)
				or (string.find(string.lower(unit.UnitId), lowerQuery, 1, true) ~= nil)

			if passFilter and passSearch then
				table.insert(list, unit)
			end
		end

		table.sort(list, function(a, b)
			local eqA = if squadSet[a.GUID] then 1 else 0
			local eqB = if squadSet[b.GUID] then 1 else 0
			if eqA ~= eqB then
				return eqA > eqB
			end

			if activeSort == "Rarity" then
				local da = GameConfig.Units[a.UnitId]
				local db = GameConfig.Units[b.UnitId]
				local ra = if da then (RARITY_ORDER[da.Rarity] or 1) else 1
				local rb = if db then (RARITY_ORDER[db.Rarity] or 1) else 1
				if ra ~= rb then
					return ra > rb
				end
			elseif activeSort == "Level" then
				local pa = RANK_SCORE[a.Potential] or 1
				local pb = RANK_SCORE[b.Potential] or 1
				if pa ~= pb then
					return pa > pb
				end
				if a.IsEvolved ~= b.IsEvolved then
					return a.IsEvolved
				end
			end

			local pA = computeUnitPower(a, profile)
			local pB = computeUnitPower(b, profile)
			if math.abs(pA - pB) > 0.5 then
				return pA > pB
			end
			return a.GUID < b.GUID
		end)

		local selectedGuid = UIComponents.GetSelectedUnitGUID()
		if (not selectedGuid or not profile.Units[selectedGuid]) and #list > 0 then
			selectedGuid = list[1].GUID
			UIComponents.SetSelectedUnitGUID(selectedGuid)
		end

		refreshSquadHotbar(profile)

		-- Structural membership key including filter/sort order
		local orderedStructPairs: { string } = table.create(#list)
		for i, u in ipairs(list) do
			orderedStructPairs[i] = u.GUID .. ":" .. u.UnitId
		end
		local structKey = tostring(maxCap)
			.. "|" .. activeFilter
			.. "|" .. activeSort
			.. "|" .. lowerQuery
			.. "|" .. table.concat(orderedStructPairs, ";")

		local savedPos = unitsScroll.CanvasPosition
		local soulLv = math.max(1, profile.SoulTowerLevel or 1)

		if lastUnitsGridKey == structKey and #renderedUnitCards == #list then
			local cardByGuid: { [string]: RenderedUnitCardEntry } = {}
			local allFound = true
			for _, entry in ipairs(renderedUnitCards) do
				if entry.CardButton.Parent == unitsScroll then
					cardByGuid[entry.GUID] = entry
				else
					allFound = false
					break
				end
			end
			if allFound then
				for idx, unit in ipairs(list) do
					local entry = cardByGuid[unit.GUID]
					if not entry or entry.UnitId ~= unit.UnitId then
						allFound = false
						break
					end
					entry.CardButton.LayoutOrder = idx
					entry.LVLabel.Text = "Lv." .. tostring(soulLv)
					entry.PotBadge.Text = "P:" .. tostring(unit.Potential)
					entry.PotBadge.TextColor3 = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
					entry.EQBadge.Visible = (squadSet[unit.GUID] == true)
					entry.IsEquipped = (squadSet[unit.GUID] == true)
					entry.LockIcon.Visible = (unit.IsLocked == true)
				end
			end
			if allFound then
				unitsScroll.CanvasPosition = savedPos
				updateUnitCardSelectionVisuals(selectedGuid)
				refreshStatsAndShowcase(profile)
				lastScrollY = -9999
				updateVisibleUnitPortraits(true)
				task.defer(function()
					updateVisibleUnitPortraits(true)
				end)
				return
			end
		end

		lastUnitsGridKey = structKey
		table.clear(renderedUnitCards)
		lastScrollY = -9999
		clearChildren(unitsScroll)

		syncVerticalUnitCellHeight()

		for idx, unit in ipairs(list) do
			local isSelected = (unit.GUID == selectedGuid)
			local isEquipped = (squadSet[unit.GUID] == true)
			createUnitCard(unit, idx, soulLv, isSelected, isEquipped, profile)
		end

		if #list < 12 then
			for slotIdx = #list + 1, 12 do
				createEmptyPlaceholderSlot(slotIdx)
			end
		end

		unitsScroll.CanvasPosition = savedPos
		lastScrollY = -9999
		updateVisibleUnitPortraits(true)
		task.defer(function()
			updateVisibleUnitPortraits(true)
		end)
		refreshStatsAndShowcase(profile)
	end

	local function refreshGearView(profile: Types.PlayerProfileData?)
		for mode, btn in pairs(gearFilterButtons) do
			local count = 0
			if profile and profile.Equipments then
				for _, eq in pairs(profile.Equipments) do
					if mode == "All" or eq.Slot == mode then
						count += 1
					end
				end
			end
			btn.SetText(string.format("%s (%d)", mode, count))
			if mode == equipFilter then
				btn.SetAccent(Color3.fromRGB(14, 48, 66), AnimeTheme.Colors.Equipment.Neon, nil, 1.2, 0.28)
			else
				btn.SetAccent(Color3.fromRGB(0, 0, 0), Color3.fromRGB(14, 10, 24), nil, 0, 1)
			end
		end

		if not profile or not profile.Equipments then
			lastEquipGridKey = ""
			clearChildren(gearScroll)
			selectedEquipGUID = nil
			gearDetailName.Text = "No Equipment"
			gearDetailStat.Text = "--"
			gearDetailBonus.Text = ""
			gearDetailOwner.Text = ""
			gearEquipBtn.SetEnabled(false)
			gearLockBtn.SetEnabled(false)
			gearSalvageBtn.SetEnabled(false)
			return
		end

		local lowerQuery = string.lower(searchQuery)
		local eqList: { Types.EquipmentInstance } = {}
		for _, eq in pairs(profile.Equipments) do
			local passSlot = (equipFilter == "All") or (eq.Slot == equipFilter)
			local name = findEquipmentName(eq)
			local passSearch = (lowerQuery == "") or (string.find(string.lower(name), lowerQuery, 1, true) ~= nil)
			if passSlot and passSearch then
				table.insert(eqList, eq)
			end
		end

		table.sort(eqList, function(a, b)
			local ta = a.Tier or 1
			local tb = b.Tier or 1
			if ta ~= tb then
				return ta > tb
			end
			if a.EnhanceLevel ~= b.EnhanceLevel then
				return a.EnhanceLevel > b.EnhanceLevel
			end
			return a.GUID < b.GUID
		end)

		if (not selectedEquipGUID or not profile.Equipments[selectedEquipGUID]) and #eqList > 0 then
			selectedEquipGUID = eqList[1].GUID
		end

		local eqSigParts: { string } = { equipFilter, lowerQuery, selectedEquipGUID or "" }
		for _, eq in ipairs(eqList) do
			table.insert(
				eqSigParts,
				string.format(
					"%s:%s:T%d:%d:%s:%s",
					eq.GUID,
					eq.Slot,
					eq.Tier or 1,
					eq.EnhanceLevel,
					if eq.IsLocked then "L" else "U",
					eq.EquippedByUnitGUID or ""
				)
			)
		end
		local eqGridKey = table.concat(eqSigParts, "|")
		if lastEquipGridKey ~= eqGridKey then
			lastEquipGridKey = eqGridKey
			local savedEqPos = gearScroll.CanvasPosition
			clearChildren(gearScroll)

			for idx, eq in ipairs(eqList) do
				local tVis = getEquipTierVisual(eq)
				local isSel = (eq.GUID == selectedEquipGUID)
				local isHighTier = ((eq.Tier or 1) >= 3) or ((eq.EnhanceLevel or 0) >= 5)
				local gearPhase = ((idx - 1) * 53) % 360

				local cardBtn = Instance.new("TextButton")
				cardBtn.Name = "EquipCard_" .. eq.Slot
				cardBtn.LayoutOrder = idx
				cardBtn.BackgroundColor3 = tVis.Bg
				cardBtn.BackgroundTransparency = 0.14
				cardBtn.BorderSizePixel = 0
				cardBtn.ClipsDescendants = true
				cardBtn.Text = ""
				cardBtn.AutoButtonColor = false
				cardBtn.ZIndex = 48
				cardBtn.Parent = gearScroll

				local cc = Instance.new("UICorner")
				cc.CornerRadius = UDim.new(0, 8)
				cc.Parent = cardBtn

				local rStroke = GlassPrimitives.AttachRarityStroke(cardBtn, tVis.Border, 1.8, gearPhase, isHighTier)
				GlassPrimitives.AttachHoverScale(cardBtn, rStroke.Stroke, 1.04)
				if isSel then
					rStroke.SetRarity(tVis.Border, true, gearPhase, isHighTier)
				end

				GlassPrimitives.CreateRadialSpotlight(cardBtn, tVis.Border, 49, 0.84, 0.44)

				AnimeIcons.CreateImage(cardBtn, AnimeIcons.GetEquipArtKey(eq.EquipId, eq.Slot, eq.Tier), {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.44),
					Size = UDim2.fromOffset(58, 58),
					DropShadow = false,
					ZIndex = 50,
				})

				UIComponents.BindHoverTooltip(cardBtn, function()
					return buildGearHoverTooltipSpec(cardBtn, eq.GUID)
				end)

				local enhLbl = Instance.new("TextLabel")
				enhLbl.AnchorPoint = Vector2.new(1, 0)
				enhLbl.Position = UDim2.new(1, -5, 0, 3)
				enhLbl.Size = UDim2.fromOffset(34, 16)
				enhLbl.BackgroundTransparency = 1
				enhLbl.Font = Enum.Font.BuilderSansExtraBold
				enhLbl.TextSize = 12
				enhLbl.TextXAlignment = Enum.TextXAlignment.Right
				enhLbl.TextColor3 = AnimeTheme.Colors.TextGold
				enhLbl.Text = "+" .. tostring(eq.EnhanceLevel)
				enhLbl.ZIndex = 51
				enhLbl.Parent = cardBtn
				GlassPrimitives.ApplyTextStroke(enhLbl, 1.4)

				local slotLbl = Instance.new("TextLabel")
				slotLbl.Position = UDim2.new(0, 4, 1, -18)
				slotLbl.Size = UDim2.new(1, -8, 0, 15)
				slotLbl.BackgroundTransparency = 1
				slotLbl.Font = Enum.Font.BuilderSansExtraBold
				slotLbl.TextSize = 11
				slotLbl.TextColor3 = tVis.Border
				slotLbl.Text = eq.Slot
				slotLbl.ZIndex = 51
				slotLbl.Parent = cardBtn
				GlassPrimitives.ApplyTextStroke(slotLbl, 1.3)

				if eq.EquippedByUnitGUID then
					local eqLbl = Instance.new("TextLabel")
					eqLbl.Position = UDim2.fromOffset(5, 3)
					eqLbl.Size = UDim2.fromOffset(26, 14)
					eqLbl.BackgroundTransparency = 1
					eqLbl.Font = Enum.Font.BuilderSansExtraBold
					eqLbl.TextSize = 10
					eqLbl.TextXAlignment = Enum.TextXAlignment.Left
					eqLbl.TextColor3 = AnimeTheme.Colors.TextGreen
					eqLbl.Text = "EQ"
					eqLbl.ZIndex = 51
					eqLbl.Parent = cardBtn
					GlassPrimitives.ApplyTextStroke(eqLbl, 1.3)
				end

				if eq.IsLocked then
					AnimeIcons.CreateImage(cardBtn, "Icon_LockClosed", {
						Position = UDim2.fromOffset(5, 20),
						Size = UDim2.fromOffset(15, 15),
						ZIndex = 51,
					})
				end

				cardBtn.Activated:Connect(function()
					playSFX("Button")
					selectedEquipGUID = eq.GUID
					refreshGearView(UIComponents.GetProfile() or profile)
				end)
			end
			gearScroll.CanvasPosition = savedEqPos
		end

		local selEq = if selectedEquipGUID then profile.Equipments[selectedEquipGUID] else nil
		if not selEq then
			gearDetailName.Text = "Select Equipment"
			gearDetailStat.Text = "--"
			gearDetailBonus.Text = "Click gear above to inspect."
			gearDetailOwner.Text = ""
			gearEquipBtn.SetEnabled(false)
			gearLockBtn.SetEnabled(false)
			gearSalvageBtn.SetEnabled(false)
			return
		end

		local tVis = getEquipTierVisual(selEq)
		local isHighTierGear = ((selEq.Tier or 1) >= 3) or ((selEq.EnhanceLevel or 0) >= 5)
		local enhancedVal = StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, selEq.EnhanceLevel)
		local statSuffix = SLOT_STAT_LABEL[selEq.Slot] or "STAT"
		gearInspector.SetBorderColor(tVis.Border)
		GlassPrimitives.SetRadialSpotlightColor(gearInspectorSpotlight, tVis.Border)
		for _, ch in ipairs(gearIconSlot.Stroke:GetChildren()) do
			if ch:IsA("UIGradient") then
				ch:Destroy()
			end
		end
		if isHighTierGear then
			gearIconSlot.Stroke.Color = Color3.new(1, 1, 1)
			gearIconSlot.Stroke.Thickness = 2.0
			gearIconSlot.Stroke.Transparency = 0
			LivingUIMotion.AttachRotatingGradient(gearIconSlot.Stroke, LivingUIMotion.Palettes.IridescentSlot, 50, 0)
		else
			gearIconSlot.SetBorderColor(tVis.Border)
		end
		AnimeIcons.SetImageKey(gearDetailIconImg, AnimeIcons.GetEquipArtKey(selEq.EquipId, selEq.Slot, selEq.Tier), false)

		gearDetailName.Text = string.format("%s (+%d)", findEquipmentName(selEq), selEq.EnhanceLevel)
		gearDetailStat.Text = string.format("+%s %s  |  %s", AnimeTheme.FormatNumber(enhancedVal), statSuffix, tVis.Label)
		gearDetailBonus.Text = if selEq.Slot == "Necklace" then findNecklaceEffectText(selEq.SpecialEffectId) else "Forged Combat Gear"

		local wearerName = "Unequipped"
		if selEq.EquippedByUnitGUID and profile.Units[selEq.EquippedByUnitGUID] then
			local wu = profile.Units[selEq.EquippedByUnitGUID]
			local wDef = GameConfig.Units[wu.UnitId]
			wearerName = "Worn by: " .. (if wDef then wDef.Name else wu.UnitId)
		end
		gearDetailOwner.Text = wearerName

		gearEquipBtn.SetEnabled(true)
		gearEquipBtn.SetText(if selEq.EquippedByUnitGUID then "Unequip" else "Equip to Unit")
		gearEquipBtn.SetPreset(if selEq.EquippedByUnitGUID then "Red" else "Green")
		gearLockBtn.SetEnabled(true)
		gearLockBtn.SetText(if selEq.IsLocked then "Unlock" else "Lock")
		gearLockBtn.SetPreset("Orange")
		local coinRet, oreId, oreAmt = getEquipSalvageReturn(selEq)
		gearSalvageBtn.SetEnabled(not selEq.IsLocked and selEq.EquippedByUnitGUID == nil)
		gearSalvageBtn.SetText(string.format("+%sC/%d%s", AnimeTheme.FormatCompact(coinRet), oreAmt, string.sub(oreId, 1, 2)))
	end

	refresh = function(profile: Types.PlayerProfileData?)
		if not isPanelVisible then
			return
		end
		if subMode == "Units" then
			refreshUnitsGrid(profile)
		else
			refreshSquadHotbar(profile)
			refreshStatsAndShowcase(profile)
			refreshGearView(profile)
		end
	end

	searchInput:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = searchInput.Text
		refresh(UIComponents.GetProfile())
	end)

	local function onClosedInternal()
		isPointerDragging = false
		if setFilterSortOpen then
			setFilterSortOpen(false)
		end
		UIComponents.HideHoverTooltip()
		UnitShowcaseRoom.EndDrag()
		UnitShowcaseRoom.Exit()

		if activeSellPopup and activeSellPopup.Parent then
			activeSellPopup:Destroy()
		end
		activeSellPopup = nil
		sellPopupOpen = false

		if activePresetsPopup and activePresetsPopup.Parent then
			activePresetsPopup:Destroy()
		end
		activePresetsPopup = nil

		table.clear(renderedUnitCards)
		lastScrollY = -9999
		lastUnitsGridKey = ""
		lastEquipGridKey = ""
		clearChildren(unitsScroll)
		clearChildren(gearScroll)
		clearViewportChildren(towerFallbackHolder)

		for _, slot in ipairs(squadSlots) do
			slot.CurrentGUID = nil
			slot.CurrentUnitId = nil
			if slot.Attached then
				slot.Attached = false
				clearViewportChildren(slot.PortraitHolder)
			end
		end
	end

	return {
		Root = root,
		SetVisible = function(visible: boolean, context: any?)
			isPanelVisible = visible
			root.Visible = visible
			if visible then
				if context == "Equipment" or context == "Gear" then
					subMode = "Gear"
					equipFilter = "All"
				elseif context == "Units" then
					subMode = "Units"
				end

				local profile = UIComponents.GetProfile()
				local selectedGuid = UIComponents.GetSelectedUnitGUID()
				local unit = if profile and selectedGuid and profile.Units then profile.Units[selectedGuid] else nil
				UnitShowcaseRoom.Enter(towerFallbackHolder, unit)
				setSubModeInternal(subMode, nil)
				task.defer(function()
					updateVisibleUnitPortraits(true)
				end)
			else
				onClosedInternal()
			end
		end,
		SetSubMode = function(mode: UnitsSubMode, gearSlotFilter: EquipFilterMode?)
			setSubModeInternal(mode, gearSlotFilter)
		end,
		Refresh = function(profile: Types.PlayerProfileData?)
			if isPanelVisible then
				refresh(profile)
			end
		end,
		OnClosed = onClosedInternal,
	}
end

return UnitsTabPanel

