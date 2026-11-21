--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type TabMode = "Units" | "Equipment" | "Presets"
type UnitFilterMode = "All" | "Party" | "Locked" | "S-Rank" | "DragonBall" | "OnePiece" | "JujutsuKaisen"
type EquipFilterMode = "All" | "Weapon" | "Armor" | "Boots" | "Necklace"
type UnitSortMode = "Power" | "RarityLv" | "Level"

type GearSlotRefs = {
	Slot: Types.EquipmentSlot,
	Button: TextButton,
	Stroke: UIStroke,
	IconHolder: Frame,
	TagLabel: TextLabel,
	EnhLabel: TextLabel,
}

type StatCardRef = {
	Box: Frame,
	SetStat: (valueText: string, rankLetter: string?) -> (),
}

local UnitsModalUI = {}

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

local POTENTIAL_ORDER: { [string]: number } = {
	D = 1,
	C = 2,
	B = 3,
	A = 4,
	S = 5,
}

local UNIT_SELL_BASE_GOLD: { [string]: number } = {
	Common = 60,
	Uncommon = 120,
	Rare = 300,
	Epic = 900,
	Legendary = 3500,
	Mythical = 15000,
	Secret = 50000,
	Craft = 75000,
}

local WORLD_SELL_MULT: { [string]: number } = {
	DragonBall = 1,
	OnePiece = 8,
	JujutsuKaisen = 45,
}

local SLOT_LIST: { Types.EquipmentSlot } = { "Weapon", "Armor", "Boots", "Necklace" }
local SLOT_SHORT_TAGS: { [Types.EquipmentSlot]: string } = {
	Weapon = "WPN",
	Armor = "ARM",
	Boots = "BTS",
	Necklace = "NCK",
}
local SLOT_STAT_LABEL: { [Types.EquipmentSlot]: string } = {
	Weapon = "DMG",
	Armor = "HP",
	Boots = "SPD",
	Necklace = "ALL",
}

local UNIT_FILTER_CYCLE: { UnitFilterMode } = { "All", "Party", "Locked", "S-Rank", "DragonBall", "OnePiece", "JujutsuKaisen" }
local UNIT_FILTER_LABELS: { [UnitFilterMode]: string } = {
	All = "Filter: All",
	Party = "Filter: Party",
	Locked = "Filter: Lock",
	["S-Rank"] = "Filter: S-Rank",
	DragonBall = "Filter: DBZ",
	OnePiece = "Filter: OP",
	JujutsuKaisen = "Filter: JJK",
}

local UNIT_SORT_CYCLE: { UnitSortMode } = { "Power", "RarityLv", "Level" }
local UNIT_SORT_LABELS: { [UnitSortMode]: string } = {
	Power = "Sort: Power",
	RarityLv = "Sort: Rarity",
	Level = "Sort: Level",
}

local controllersRef: any = nil
local isInitialized = false
local isStarted = false
local isActionBusy = false

local activeTab: TabMode = "Units"
local searchQuery = ""
local unitFilterIdx = 1
local unitSortIdx = 1
local equipFilter: EquipFilterMode = "All"

local sellModeActive = false
local selectedSellGUIDs: { [string]: boolean } = {}
local selectedEquipGUID: string? = nil

local modalShell: UIComponents.ModalShellHandle? = nil
local tabHandles: { [TabMode]: AnimeTheme.PillTabHandle } = {}
local searchBox: TextBox? = nil

local unitsTabContainer: Frame? = nil
local equipTabContainer: Frame? = nil
local presetsTabContainer: Frame? = nil

type RenderedUnitCardEntry = {
	PortraitHolder: Frame,
	UnitId: string,
	RowIndex: number,
	Attached: boolean,
}

-- Units Tab Refs
local filterBtnHandle: AnimeTheme.PillTabHandle? = nil
local sortBtnHandle: AnimeTheme.PillTabHandle? = nil
local sellBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local unitsScroll: ScrollingFrame? = nil
local capacityLabel: TextLabel? = nil
local squadCountLabel: TextLabel? = nil
local renderedUnitCards: { RenderedUnitCardEntry } = {}
local lastVisibleTopRow = -1

-- Inspector Refs
local inspectorBody: Frame? = nil
local inspectorEmptyLabel: TextLabel? = nil
local inspectorNameLabel: TextLabel? = nil
local inspectorRarityPill: TextLabel? = nil
local inspectorPotPill: TextLabel? = nil
local inspectorSubLabel: TextLabel? = nil
local inspectorStatusLabel: TextLabel? = nil
local inspectorRigHolder: Frame? = nil
local currentRigRenderKey = ""
local expLeftLabel: TextLabel? = nil
local expRightLabel: TextLabel? = nil
local expBarFill: Frame? = nil
local dmgStatCard: StatCardRef? = nil
local hpStatCard: StatCardRef? = nil
local spdStatCard: StatCardRef? = nil
local gearSlotRefs: { [Types.EquipmentSlot]: GearSlotRefs } = {}

-- Bottom 5 Action Dock
local lockBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local feedBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local evolveBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local unequipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil

-- Equipment Tab Refs
local equipFilterTabs: { [EquipFilterMode]: AnimeTheme.PillTabHandle } = {}
local equipGridScroll: ScrollingFrame? = nil
local equipDetailName: TextLabel? = nil
local equipDetailRarity: TextLabel? = nil
local equipDetailStat: TextLabel? = nil
local equipDetailOwner: TextLabel? = nil
local equipDetailBonus: TextLabel? = nil
local equipEquipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipLockBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipSalvageBtnHandle: AnimeTheme.JuicyBtnHandle? = nil

-- Presets Tab Refs
local presetsScroll: ScrollingFrame? = nil

-- Active Sub-Popup
local activeFeedPopup: TextButton? = nil

local function playSFX(name: string)
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.PlayLocalSFX then
		pcall(controllersRef.WorldAndVFXController.PlayLocalSFX, name)
	end
end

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
	return baseCap + (ach.BagCapacityBonus or 0)
end

local function getMaxSquadSlots(profile: Types.PlayerProfileData): number
	local base = GameConfig.ServerLimits.DefaultSquadSlots or 2
	local extra = 0
	if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_ExtraSquadSlots == true then
		extra += (GameConfig.ServerLimits.GamepassExtraSquadSlots or 2)
	end
	local ach = StatCalculator.GetAchievementBonuses(profile)
	extra += (ach.ExtraSquadSlots or 0)
	return math.min(5, base + extra)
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

local function findEquipmentName(equip: Types.EquipmentInstance): string
	local slotMap = (GameConfig.Forge.EquipmentTemplates :: { [string]: any })[equip.Slot]
	if slotMap then
		local tmpl = slotMap[equip.Rarity]
		if tmpl and tmpl.Name then
			return tmpl.Name
		end
	end
	return string.format("%s %s", equip.Rarity, equip.Slot)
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

local function estimateUnitSellGold(unit: Types.UnitInstance): number
	local def = GameConfig.Units[unit.UnitId]
	local rarity = if def then def.Rarity else "Common"
	local world = if def then def.WorldId else "DragonBall"
	local base = UNIT_SELL_BASE_GOLD[rarity] or 60
	local mult = WORLD_SELL_MULT[world] or 1
	return math.floor(base * mult * (1 + (unit.Level - 1) * 0.04))
end

local function computeUnitPower(unit: Types.UnitInstance, profile: Types.PlayerProfileData): number
	local stats = StatCalculator.CalculateUnitFinalStats(unit, profile)
	return stats.Damage * (1 + stats.Speed / 30) + stats.MaxHP * 0.2
end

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
		UIComponents.ShowToast(tostring(res.Message or (if success then "Done!" else "Failed.")), if success then "Success" else "Warning")
		playSFX(if success then "Button" else "Error")
		if success and onSuccess then
			onSuccess()
		end
	end)
end

-- Forward declarations
local refreshAll: () -> ()

-- ============================================================================
-- 1. FEED EXP SUB-POPUP (ESSENCE + UNLOCKED FODDER UNITS)
-- ============================================================================
local function openFeedEXPPopup(targetUnit: Types.UnitInstance)
	if activeFeedPopup and activeFeedPopup.Parent then
		activeFeedPopup:Destroy()
		activeFeedPopup = nil
	end

	local profile = UIComponents.GetProfile()
	if not profile then
		return
	end
	local def = GameConfig.Units[targetUnit.UnitId]
	local targetName = if def then def.Name else targetUnit.UnitId
	local squadSet = buildSquadSet(profile)

	local overlay = Instance.new("TextButton")
	overlay.Name = "FeedEXPPopupOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromHex("#04060A")
	overlay.BackgroundTransparency = 0.42
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.ZIndex = 90
	overlay.Parent = UIComponents.GetPopupLayer()
	activeFeedPopup = overlay

	local card = Instance.new("Frame")
	card.Name = "FeedCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(490, 400)
	card.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	card.ZIndex = 92
	card.Parent = overlay
	AnimeTheme.AddCorner(card, UDim.new(0, 14))
	AnimeTheme.AddStroke(card, 2.4, AnimeTheme.Colors.Units.Neon, 0)

	local closeBtn = UIComponents.CreateCloseButton(card, function()
		if overlay.Parent then
			overlay:Destroy()
		end
		activeFeedPopup = nil
	end)
	closeBtn.ZIndex = 98

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(18, 12)
	titleLbl.Size = UDim2.new(1, -64, 0, 24)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 18
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextGold
	titleLbl.Text = string.format("FEED EXP -> %s (Lv.%d/%d)", targetName, targetUnit.Level, GameConfig.ServerLimits.MaxUnitLevel)
	titleLbl.ZIndex = 94
	titleLbl.Parent = card
	AnimeTheme.ApplyTextStroke(titleLbl, 1.8)

	local ownedEssence = if profile.Currencies then math.floor(profile.Currencies.ExpEssence or 0) else 0
	local essenceUse = math.min(ownedEssence, 0)
	local selectedFodders: { [string]: boolean } = {}

	-- Essence Strip
	local essBar = Instance.new("Frame")
	essBar.Position = UDim2.fromOffset(16, 44)
	essBar.Size = UDim2.new(1, -32, 0, 44)
	essBar.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	essBar.ZIndex = 93
	essBar.Parent = card
	AnimeTheme.AddCorner(essBar, UDim.new(0, 9))
	AnimeTheme.AddStroke(essBar, 1.4, AnimeTheme.Colors.Divider, 0)

	local essLbl = Instance.new("TextLabel")
	essLbl.Position = UDim2.fromOffset(12, 0)
	essLbl.Size = UDim2.new(0.55, 0, 1, 0)
	essLbl.BackgroundTransparency = 1
	essLbl.Font = Enum.Font.GothamBold
	essLbl.TextSize = 13
	essLbl.TextXAlignment = Enum.TextXAlignment.Left
	essLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	essLbl.Text = string.format("EXP Essence (Owned: %d)", ownedEssence)
	essLbl.ZIndex = 94
	essLbl.Parent = essBar

	local essCountLbl = Instance.new("TextLabel")
	essCountLbl.AnchorPoint = Vector2.new(1, 0.5)
	essCountLbl.Position = UDim2.new(1, -110, 0.5, 0)
	essCountLbl.Size = UDim2.fromOffset(56, 26)
	essCountLbl.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	essCountLbl.Font = Enum.Font.FredokaOne
	essCountLbl.TextSize = 14
	essCountLbl.TextColor3 = AnimeTheme.Colors.TextGold
	essCountLbl.Text = "0"
	essCountLbl.ZIndex = 94
	essCountLbl.Parent = essBar
	AnimeTheme.AddCorner(essCountLbl, UDim.new(0, 6))

	local previewLbl = Instance.new("TextLabel")
	previewLbl.Position = UDim2.new(0, 16, 1, -92)
	previewLbl.Size = UDim2.new(1, -32, 0, 22)
	previewLbl.BackgroundTransparency = 1
	previewLbl.Font = Enum.Font.GothamBold
	previewLbl.TextSize = 13
	previewLbl.TextXAlignment = Enum.TextXAlignment.Center
	previewLbl.TextColor3 = AnimeTheme.Colors.TextGreen
	previewLbl.Text = "Total EXP Gain: +0 XP"
	previewLbl.ZIndex = 94
	previewLbl.Parent = card

	local function updatePreview()
		local totalXP = essenceUse * (GameConfig.Gacha.FeedEssenceValue or 250)
		local fCount = 0
		for guid, picked in pairs(selectedFodders) do
			if picked and profile.Units[guid] then
				totalXP += StatCalculator.GetFeedEXPValue(profile.Units[guid])
				fCount += 1
			end
		end
		essCountLbl.Text = tostring(essenceUse)
		previewLbl.Text = string.format("Total EXP Gain: +%s XP (%d Essence, %d Fodder)", AnimeTheme.FormatNumber(totalXP), essenceUse, fCount)
	end

	AnimeTheme.CreateJuicyButton({
		Parent = essBar,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -172, 0.5, 0),
		Size = UDim2.fromOffset(30, 28),
		Text = "-",
		TextSize = 16,
		LightColor = AnimeTheme.Colors.ActionSlate.Light,
		DarkColor = AnimeTheme.Colors.ActionSlate.Dark,
		ZIndex = 95,
		OnClick = function()
			essenceUse = math.max(0, essenceUse - 1)
			updatePreview()
		end,
	})

	AnimeTheme.CreateJuicyButton({
		Parent = essBar,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -74, 0.5, 0),
		Size = UDim2.fromOffset(30, 28),
		Text = "+",
		TextSize = 16,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 95,
		OnClick = function()
			essenceUse = math.min(ownedEssence, essenceUse + 1)
			updatePreview()
		end,
	})

	AnimeTheme.CreateJuicyButton({
		Parent = essBar,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(56, 28),
		Text = "MAX",
		TextSize = 12,
		LightColor = AnimeTheme.Colors.ActionOrange.Light,
		DarkColor = AnimeTheme.Colors.ActionOrange.Dark,
		ZIndex = 95,
		OnClick = function()
			essenceUse = ownedEssence
			updatePreview()
		end,
	})

	-- Fodder Grid
	local fodderScroll = Instance.new("ScrollingFrame")
	fodderScroll.Position = UDim2.fromOffset(16, 98)
	fodderScroll.Size = UDim2.new(1, -32, 1, -198)
	fodderScroll.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	fodderScroll.BorderSizePixel = 0
	fodderScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	fodderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	fodderScroll.ScrollBarThickness = 5
	fodderScroll.ZIndex = 93
	fodderScroll.Parent = card
	AnimeTheme.AddCorner(fodderScroll, UDim.new(0, 10))
	AnimeTheme.AddStroke(fodderScroll, 1.4, AnimeTheme.Colors.Divider, 0)

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(78, 86)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = fodderScroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = fodderScroll

	local fodderList: { Types.UnitInstance } = {}
	for guid, u in pairs(profile.Units) do
		if guid ~= targetUnit.GUID and not u.IsLocked and not squadSet[guid] then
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
		return a.Level < b.Level
	end)

	for idx, fUnit in ipairs(fodderList) do
		local fDef = GameConfig.Units[fUnit.UnitId]
		local rar = if fDef then fDef.Rarity else "Common"
		local rSpec = AnimeTheme.Colors.Rarity[rar] or AnimeTheme.Colors.Rarity.Common

		local fBtn = Instance.new("TextButton")
		fBtn.LayoutOrder = idx
		fBtn.Text = ""
		fBtn.AutoButtonColor = false
		fBtn.BackgroundColor3 = rSpec.Bg
		fBtn.ZIndex = 94
		fBtn.Parent = fodderScroll
		AnimeTheme.AddCorner(fBtn, UDim.new(0, 8))
		local fStroke = AnimeTheme.AddStroke(fBtn, 1.8, rSpec.Main, 0)

		local pClip = Instance.new("Frame")
		pClip.Position = UDim2.fromOffset(3, 3)
		pClip.Size = UDim2.new(1, -6, 1, -24)
		pClip.ClipsDescendants = true
		pClip.BackgroundTransparency = 1
		pClip.ZIndex = 95
		pClip.Parent = fBtn
		PortraitAndIconRenderer.AttachUnitBustPortrait(pClip, fUnit.UnitId, false)

		local fName = Instance.new("TextLabel")
		fName.Position = UDim2.new(0, 4, 1, -20)
		fName.Size = UDim2.new(1, -8, 0, 16)
		fName.BackgroundTransparency = 1
		fName.Font = Enum.Font.FredokaOne
		fName.TextSize = 10
		fName.TextColor3 = AnimeTheme.Colors.TextPrimary
		fName.Text = if fDef then fDef.Name else fUnit.UnitId
		fName.TextTruncate = Enum.TextTruncate.AtEnd
		fName.ZIndex = 96
		fName.Parent = fBtn
		AnimeTheme.ApplyTextStroke(fName, 1.2)

		fBtn.MouseButton1Click:Connect(function()
			local nextState = not (selectedFodders[fUnit.GUID] == true)
			selectedFodders[fUnit.GUID] = if nextState then true else nil
			fStroke.Color = if nextState then AnimeTheme.Colors.TextCyan else rSpec.Main
			fStroke.Thickness = if nextState then 2.8 else 1.8
			updatePreview()
		end)
	end

	AnimeTheme.CreateJuicyButton({
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(230, 42),
		Text = "FEED EXP NOW",
		TextSize = 16,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 95,
		OnClick = function()
			local fodders: { string } = {}
			for guid, picked in pairs(selectedFodders) do
				if picked then
					table.insert(fodders, guid)
				end
			end
			if #fodders == 0 and essenceUse <= 0 then
				UIComponents.ShowToast("Pick Essence or Fodder first!", "Warning")
				return
			end
			task.spawn(function()
				local ok, res = pcall(function()
					return Remotes.GetFunction(Remotes.FunctionNames.FeedUnitEXP):InvokeServer({
						TargetGUID = targetUnit.GUID,
						FodderGUIDs = fodders,
						EssenceAmount = essenceUse,
					})
				end)
				if ok and type(res) == "table" then
					local success = res.Success == true
					UIComponents.ShowToast(tostring(res.Message or "EXP updated"), if success then "Success" else "Error")
					playSFX(if success then "LevelUp" else "Error")
					if success and overlay.Parent then
						overlay:Destroy()
						activeFeedPopup = nil
					end
				end
			end)
		end,
	})

	updatePreview()
end

-- ============================================================================
-- 2. EQUIP BEST SQUAD AUTOMATION (ANIME SIMULATOR QOL)
-- ============================================================================
local function runEquipBest(profile: Types.PlayerProfileData)
	if isActionBusy then
		return
	end
	local maxSlots = getMaxSquadSlots(profile)
	local candidates: { { Unit: Types.UnitInstance, CharKey: string, Power: number } } = {}
	for _, u in pairs(profile.Units or {}) do
		local def = GameConfig.Units[u.UnitId]
		local key = if def and def.CharacterKey then def.CharacterKey else u.UnitId
		table.insert(candidates, {
			Unit = u,
			CharKey = key,
			Power = computeUnitPower(u, profile),
		})
	end
	table.sort(candidates, function(a, b)
		return a.Power > b.Power
	end)

	local bestGUIDs: { string } = {}
	local usedChars: { [string]: boolean } = {}
	for _, entry in ipairs(candidates) do
		if #bestGUIDs >= maxSlots then
			break
		end
		if not usedChars[entry.CharKey] then
			usedChars[entry.CharKey] = true
			table.insert(bestGUIDs, entry.Unit.GUID)
		end
	end

	if #bestGUIDs == 0 then
		UIComponents.ShowToast("No units available to equip.", "Warning")
		return
	end

	isActionBusy = true
	task.spawn(function()
		local fn = Remotes.GetFunction(Remotes.FunctionNames.InventoryAction)
		for _, oldGuid in ipairs(profile.ActiveSquad or {}) do
			pcall(function()
				fn:InvokeServer({ Action = "UnequipUnit", UnitGUID = oldGuid })
			end)
		end
		local equippedCount = 0
		for _, newGuid in ipairs(bestGUIDs) do
			local ok, res = pcall(function()
				return fn:InvokeServer({ Action = "EquipUnit", UnitGUID = newGuid })
			end)
			if ok and type(res) == "table" and res.Success then
				equippedCount += 1
			end
		end
		isActionBusy = false
		playSFX("Button")
		UIComponents.ShowToast(string.format("Equipped Best Squad (%d/%d)!", equippedCount, maxSlots), "Success")
	end)
end

-- ============================================================================
-- 3. REFRESH TAB: UNITS
-- ============================================================================
local function refreshInspector(profile: Types.PlayerProfileData?)
	local body = inspectorBody
	local emptyLbl = inspectorEmptyLabel
	if not body or not emptyLbl then
		return
	end

	local selectedGuid = UIComponents.GetSelectedUnitGUID()
	local unit = if profile and selectedGuid and profile.Units then profile.Units[selectedGuid] else nil
	if not profile or not unit then
		body.Visible = false
		emptyLbl.Visible = true
		clearViewportChildren(inspectorRigHolder :: Instance)
		currentRigRenderKey = ""
		return
	end

	body.Visible = true
	emptyLbl.Visible = false

	local def = GameConfig.Units[unit.UnitId]
	local rarity = if def then def.Rarity else "Common"
	local rSpec = AnimeTheme.Colors.Rarity[rarity] or AnimeTheme.Colors.Rarity.Common
	local potColor = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold

	if inspectorNameLabel then
		inspectorNameLabel.Text = if def then def.Name else unit.UnitId
	end
	if inspectorRarityPill then
		inspectorRarityPill.Text = string.upper(rarity)
		inspectorRarityPill.TextColor3 = rSpec.Main
		local st = inspectorRarityPill:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = rSpec.Main
		end
	end
	if inspectorPotPill then
		inspectorPotPill.Text = "POT: " .. tostring(unit.Potential)
		inspectorPotPill.TextColor3 = potColor
		local st = inspectorPotPill:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = potColor
		end
	end
	if inspectorSubLabel then
		local passiveName = if def then def.PassiveName else "None"
		local skillName = if def then def.SkillName else "Slash"
		inspectorSubLabel.Text = string.format("Passive: %s | Skill: %s", passiveName, skillName)
	end

	-- 3D Full Body Rig inside Viewport
	if inspectorRigHolder then
		local rigKey = unit.UnitId .. "|" .. tostring(unit.Potential) .. "|" .. (if unit.IsEvolved then "1" else "0")
		if currentRigRenderKey ~= rigKey then
			currentRigRenderKey = rigKey
			clearViewportChildren(inspectorRigHolder)
			PortraitAndIconRenderer.AttachFullBodyInspectorRig(inspectorRigHolder, unit.UnitId, unit.Potential)
		end
	end

	-- 4 Flanking Equipment Slots (Weapon, Armor left; Boots, Necklace right)
	local squadSet = buildSquadSet(profile)
	for _, slotName in ipairs(SLOT_LIST) do
		local refs = gearSlotRefs[slotName]
		if refs then
			local eqGuid = (unit.EquippedGear :: { [string]: string? })[slotName]
			local eq = if eqGuid and profile.Equipments then profile.Equipments[eqGuid] else nil
			clearViewportChildren(refs.IconHolder)
			AnimeIcons.DrawGearSlotIcon(refs.IconHolder, slotName)

			if eq then
				local eqRSpec = AnimeTheme.Colors.Rarity[eq.Rarity] or AnimeTheme.Colors.Rarity.Rare
				refs.Button.BackgroundColor3 = eqRSpec.Bg
				refs.Stroke.Color = eqRSpec.Main
				refs.Stroke.Thickness = 2.0
				refs.TagLabel.Text = SLOT_SHORT_TAGS[slotName]
				refs.TagLabel.TextColor3 = eqRSpec.Main
				refs.EnhLabel.Text = "+" .. tostring(eq.EnhanceLevel)
				refs.EnhLabel.TextColor3 = AnimeTheme.Colors.TextGold
			else
				refs.Button.BackgroundColor3 = AnimeTheme.Colors.SlotBg
				refs.Stroke.Color = AnimeTheme.Colors.MutedBorder
				refs.Stroke.Thickness = 1.5
				refs.TagLabel.Text = SLOT_SHORT_TAGS[slotName]
				refs.TagLabel.TextColor3 = AnimeTheme.Colors.TextMuted
				refs.EnhLabel.Text = "+"
				refs.EnhLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
			end
		end
	end

	-- EXP Bar
	local maxLv = GameConfig.ServerLimits.MaxUnitLevel or 50
	if expLeftLabel then
		expLeftLabel.Text = string.format("Lv. %d / %d", unit.Level, maxLv)
	end
	local reqEXP = StatCalculator.GetRequiredEXP(unit.Level)
	if unit.Level >= maxLv then
		if expRightLabel then
			expRightLabel.Text = "MAX LEVEL"
		end
		if expBarFill then
			expBarFill.Size = UDim2.fromScale(1, 1)
		end
	else
		local left = math.max(0, reqEXP - (unit.EXP or 0))
		if expRightLabel then
			expRightLabel.Text = AnimeTheme.FormatCompact(left) .. " XP Left"
		end
		if expBarFill then
			expBarFill.Size = UDim2.fromScale(math.clamp((unit.EXP or 0) / math.max(1, reqEXP), 0, 1), 1)
		end
	end

	-- 3 Boxed Stat Cards (DMG, HP, SPD)
	local finalStats = StatCalculator.CalculateUnitFinalStats(unit, profile)
	if dmgStatCard then
		dmgStatCard.SetStat(AnimeTheme.FormatCompact(finalStats.Damage), unit.StatRanks.Damage)
	end
	if hpStatCard then
		hpStatCard.SetStat(AnimeTheme.FormatCompact(finalStats.MaxHP), unit.StatRanks.HP)
	end
	if spdStatCard then
		spdStatCard.SetStat(string.format("%.1f", finalStats.Speed), unit.StatRanks.Speed)
	end

	local isEquipped = squadSet[unit.GUID] == true
	if inspectorStatusLabel then
		local evoText: string
		if def and def.EvolvesTo then
			local evoDef = GameConfig.Units[def.EvolvesTo]
			local evoName = if evoDef then evoDef.Name else def.EvolvesTo
			if unit.Potential == "S" and unit.Level >= maxLv then
				evoText = "Evo Ready -> " .. evoName
			else
				evoText = string.format("Evo Needs: S-Rank & Lv.%d", maxLv)
			end
		elseif unit.IsEvolved then
			evoText = "Evolved Form"
		else
			evoText = "Final Stage"
		end
		inspectorStatusLabel.Text = (if isEquipped then "[IN SQUAD]  |  " else "[IN BAG]  |  ") .. evoText
		inspectorStatusLabel.TextColor3 = if isEquipped then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextSecondary
	end

	-- Action Buttons State
	if lockBtnHandle then
		lockBtnHandle.SetText(if unit.IsLocked then "Unlock" else "Lock")
	end
	if equipBtnHandle then
		equipBtnHandle.SetEnabled(not isEquipped)
	end
	if unequipBtnHandle then
		unequipBtnHandle.SetEnabled(isEquipped)
	end
	if feedBtnHandle then
		feedBtnHandle.SetEnabled(unit.Level < maxLv)
	end
	if evolveBtnHandle then
		local canEvolve = def ~= nil and def.EvolvesTo ~= nil and unit.Potential == "S" and unit.Level >= maxLv
		evolveBtnHandle.SetEnabled(def ~= nil and def.EvolvesTo ~= nil)
		evolveBtnHandle.SetText(if canEvolve then "Evolve!" else "Evolve")
	end
end

local function updateVisibleUnitPortraits(force: boolean?)
	local scroll = unitsScroll
	if not scroll or not modalShell or not modalShell.IsOpen() or activeTab ~= "Units" then
		return
	end
	local rowPitch = 104 -- CellSize.Y (96) + CellPadding.Y (8)
	local topRow = math.max(0, math.floor(scroll.CanvasPosition.Y / rowPitch))
	if not force and topRow == lastVisibleTopRow then
		return
	end
	lastVisibleTopRow = topRow
	local bottomRow = topRow + 3 -- 4 visible rows x 4 columns = max 16 grid ViewportFrames

	for _, entry in ipairs(renderedUnitCards) do
		local inWindow = (entry.RowIndex >= topRow) and (entry.RowIndex <= bottomRow)
		if inWindow then
			if not entry.Attached and entry.PortraitHolder.Parent then
				entry.Attached = true
				PortraitAndIconRenderer.AttachUnitBustPortrait(entry.PortraitHolder, entry.UnitId, false)
			end
		elseif entry.Attached then
			entry.Attached = false
			if entry.PortraitHolder.Parent then
				clearViewportChildren(entry.PortraitHolder)
			end
		end
	end
end

local function refreshUnitsTab(profile: Types.PlayerProfileData?)
	local grid = unitsScroll
	if not grid then
		return
	end
	if not modalShell or not modalShell.IsOpen() then
		return
	end
	table.clear(renderedUnitCards)
	lastVisibleTopRow = -1
	clearChildren(grid)

	if not profile then
		if capacityLabel then
			capacityLabel.Text = "[+] 0 / 150"
		end
		if squadCountLabel then
			squadCountLabel.Text = "Squad: 0 / 2"
		end
		refreshInspector(nil)
		return
	end

	local maxCap = getMaxUnitCapacity(profile)
	local totalCount = countDict(profile.Units)
	local maxSquad = getMaxSquadSlots(profile)
	local activeCount = if profile.ActiveSquad then #profile.ActiveSquad else 0

	if capacityLabel then
		capacityLabel.Text = string.format("[+] %d / %d", totalCount, maxCap)
	end
	if squadCountLabel then
		squadCountLabel.Text = string.format("Squad: %d / %d", activeCount, maxSquad)
	end

	local filterMode = UNIT_FILTER_CYCLE[unitFilterIdx]
	local sortMode = UNIT_SORT_CYCLE[unitSortIdx]
	if filterBtnHandle then
		filterBtnHandle.SetText(UNIT_FILTER_LABELS[filterMode])
	end
	if sortBtnHandle then
		sortBtnHandle.SetText(UNIT_SORT_LABELS[sortMode])
	end

	local squadSet = buildSquadSet(profile)
	local lowerQuery = string.lower(searchQuery)
	local list: { Types.UnitInstance } = {}

	for _, unit in pairs(profile.Units or {}) do
		local def = GameConfig.Units[unit.UnitId]
		local name = if def then def.Name else unit.UnitId
		local worldId = if def then def.WorldId else ""

		local passFilter = true
		if filterMode == "Party" then
			passFilter = squadSet[unit.GUID] == true
		elseif filterMode == "Locked" then
			passFilter = unit.IsLocked == true
		elseif filterMode == "S-Rank" then
			passFilter = unit.Potential == "S"
		elseif filterMode == "DragonBall" or filterMode == "OnePiece" or filterMode == "JujutsuKaisen" then
			passFilter = worldId == filterMode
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

		if sortMode == "Level" then
			if a.Level ~= b.Level then
				return a.Level > b.Level
			end
		elseif sortMode == "RarityLv" then
			local da = GameConfig.Units[a.UnitId]
			local db = GameConfig.Units[b.UnitId]
			local ra = if da then (RARITY_ORDER[da.Rarity] or 1) else 1
			local rb = if db then (RARITY_ORDER[db.Rarity] or 1) else 1
			if ra ~= rb then
				return ra > rb
			end
			if a.Level ~= b.Level then
				return a.Level > b.Level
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

	for idx, unit in ipairs(list) do
		local def = GameConfig.Units[unit.UnitId]
		local rarity = if def then def.Rarity else "Common"
		local rSpec = AnimeTheme.Colors.Rarity[rarity] or AnimeTheme.Colors.Rarity.Common
		local isSelected = (unit.GUID == selectedGuid)
		local isSellPicked = (selectedSellGUIDs[unit.GUID] == true)
		local isEquipped = (squadSet[unit.GUID] == true)

		local card = Instance.new("TextButton")
		card.Name = "UnitCard_" .. unit.UnitId
		card.LayoutOrder = idx
		card.Text = ""
		card.AutoButtonColor = false
		card.BackgroundColor3 = rSpec.Bg
		card.ZIndex = 48
		card.Parent = grid
		AnimeTheme.AddCorner(card, UDim.new(0, 10))
		AnimeTheme.AddStroke(
			card,
			if isSellPicked or isSelected then 2.8 else 2.2,
			if isSellPicked then AnimeTheme.Colors.TextRed elseif isSelected then Color3.new(1, 1, 1) else rSpec.Main,
			0
		)

		local portraitHolder = Instance.new("Frame")
		portraitHolder.Position = UDim2.fromOffset(3, 3)
		portraitHolder.Size = UDim2.new(1, -6, 1, -24)
		portraitHolder.ClipsDescendants = true
		portraitHolder.BackgroundTransparency = 1
		portraitHolder.ZIndex = 49
		portraitHolder.Parent = card
		table.insert(renderedUnitCards, {
			PortraitHolder = portraitHolder,
			UnitId = unit.UnitId,
			RowIndex = math.floor((idx - 1) / 4),
			Attached = false,
		})

		local lvLbl = Instance.new("TextLabel")
		lvLbl.Position = UDim2.fromOffset(5, 3)
		lvLbl.Size = UDim2.fromOffset(42, 14)
		lvLbl.BackgroundTransparency = 1
		lvLbl.Font = Enum.Font.GothamBold
		lvLbl.TextSize = 10
		lvLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		lvLbl.Text = "Lv." .. tostring(unit.Level)
		lvLbl.ZIndex = 51
		lvLbl.Parent = card
		AnimeTheme.ApplyTextStroke(lvLbl, 1.5)

		local potBadge = Instance.new("TextLabel")
		potBadge.AnchorPoint = Vector2.new(1, 0)
		potBadge.Position = UDim2.new(1, -4, 0, 4)
		potBadge.Size = UDim2.fromOffset(20, 20)
		potBadge.BackgroundColor3 = AnimeTheme.Colors.ShellBg
		potBadge.Font = Enum.Font.FredokaOne
		potBadge.TextSize = 12
		potBadge.TextColor3 = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
		potBadge.Text = tostring(unit.Potential)
		potBadge.ZIndex = 51
		potBadge.Parent = card
		AnimeTheme.AddCorner(potBadge, UDim.new(1, 0))
		AnimeTheme.AddStroke(
			potBadge,
			if unit.Potential == "S" then 1.8 else 1.3,
			AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.MutedBorder,
			0
		)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.new(0, 4, 1, -20)
		nameLbl.Size = UDim2.new(1, -8, 0, 17)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextSize = 11
		nameLbl.TextXAlignment = Enum.TextXAlignment.Right
		nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		nameLbl.Text = if def then def.Name else unit.UnitId
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 51
		nameLbl.Parent = card
		AnimeTheme.ApplyTextStroke(nameLbl, 1.5)

		if isEquipped or unit.IsLocked or isSellPicked then
			local statusBadge = Instance.new("TextLabel")
			statusBadge.Position = UDim2.fromOffset(4, 58)
			statusBadge.Size = UDim2.fromOffset(30, 15)
			statusBadge.BackgroundColor3 = AnimeTheme.Colors.ShellBg
			statusBadge.Font = Enum.Font.GothamBold
			statusBadge.TextSize = 9
			statusBadge.Text = if isSellPicked then "DEL" elseif isEquipped then "[EQ]" else "[LK]"
			statusBadge.TextColor3 = if isSellPicked
				then AnimeTheme.Colors.TextRed
				elseif isEquipped then AnimeTheme.Colors.TextGreen
				else AnimeTheme.Colors.TextGold
			statusBadge.ZIndex = 52
			statusBadge.Parent = card
			AnimeTheme.AddCorner(statusBadge, UDim.new(0, 4))
			AnimeTheme.AddStroke(statusBadge, 1.2, statusBadge.TextColor3, 0)
		end

		card.MouseButton1Click:Connect(function()
			playSFX("Button")
			if sellModeActive then
				if squadSet[unit.GUID] or unit.IsLocked then
					UIComponents.ShowToast("Unlock and unequip before selling!", "Warning")
					return
				end
				selectedSellGUIDs[unit.GUID] = if selectedSellGUIDs[unit.GUID] then nil else true
				refreshUnitsTab(profile)
			else
				UIComponents.SetSelectedUnitGUID(unit.GUID)
				refreshUnitsTab(profile)
			end
		end)
	end

	if sellBtnHandle then
		if sellModeActive then
			local sc = countDict(selectedSellGUIDs)
			sellBtnHandle.SetText(if sc > 0 then string.format("Sell (%d)", sc) else "Cancel")
			sellBtnHandle.SetColors(AnimeTheme.Colors.ActionRed.Light, AnimeTheme.Colors.ActionRed.Dark)
		else
			sellBtnHandle.SetText("Sell")
			sellBtnHandle.SetColors(AnimeTheme.Colors.ActionOrange.Light, AnimeTheme.Colors.ActionOrange.Dark)
		end
	end

	lastVisibleTopRow = -1
	updateVisibleUnitPortraits(true)
	refreshInspector(profile)
end

-- ============================================================================
-- 4. REFRESH TAB: EQUIPMENT
-- ============================================================================
local function refreshEquipmentTab(profile: Types.PlayerProfileData?)
	for mode, handle in pairs(equipFilterTabs) do
		local count = 0
		if profile and profile.Equipments then
			for _, eq in pairs(profile.Equipments) do
				if mode == "All" or eq.Slot == mode then
					count += 1
				end
			end
		end
		handle.SetText(string.format("%s (%d)", mode, count))
		handle.SetActive(mode == equipFilter)
	end

	local grid = equipGridScroll
	if not grid then
		return
	end
	clearChildren(grid)

	if not profile or not profile.Equipments then
		selectedEquipGUID = nil
		if equipDetailName then equipDetailName.Text = "No Equipment" end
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
		local ra = RARITY_ORDER[a.Rarity] or 1
		local rb = RARITY_ORDER[b.Rarity] or 1
		if ra ~= rb then
			return ra > rb
		end
		if a.EnhanceLevel ~= b.EnhanceLevel then
			return a.EnhanceLevel > b.EnhanceLevel
		end
		return a.GUID < b.GUID
	end)

	if (not selectedEquipGUID or not profile.Equipments[selectedEquipGUID]) and #eqList > 0 then
		selectedEquipGUID = eqList[1].GUID
	end

	for idx, eq in ipairs(eqList) do
		local rSpec = AnimeTheme.Colors.Rarity[eq.Rarity] or AnimeTheme.Colors.Rarity.Rare
		local isSel = (eq.GUID == selectedEquipGUID)
		local card = Instance.new("TextButton")
		card.Name = "EquipCard_" .. eq.Slot
		card.LayoutOrder = idx
		card.Text = ""
		card.AutoButtonColor = false
		card.BackgroundColor3 = rSpec.Bg
		card.ZIndex = 48
		card.Parent = grid
		AnimeTheme.AddCorner(card, UDim.new(0, 10))
		AnimeTheme.AddStroke(card, if isSel then 2.8 else 2.0, if isSel then Color3.new(1, 1, 1) else rSpec.Main, 0)

		local iconHolder = Instance.new("Frame")
		iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		iconHolder.Position = UDim2.fromScale(0.5, 0.44)
		iconHolder.Size = UDim2.fromOffset(44, 44)
		iconHolder.BackgroundTransparency = 1
		iconHolder.ZIndex = 49
		iconHolder.Parent = card
		AnimeIcons.DrawGearSlotIcon(iconHolder, eq.Slot)

		local enhLbl = Instance.new("TextLabel")
		enhLbl.AnchorPoint = Vector2.new(1, 0)
		enhLbl.Position = UDim2.new(1, -5, 0, 4)
		enhLbl.Size = UDim2.fromOffset(34, 16)
		enhLbl.BackgroundTransparency = 1
		enhLbl.Font = Enum.Font.FredokaOne
		enhLbl.TextSize = 12
		enhLbl.TextXAlignment = Enum.TextXAlignment.Right
		enhLbl.TextColor3 = AnimeTheme.Colors.TextGold
		enhLbl.Text = "+" .. tostring(eq.EnhanceLevel)
		enhLbl.ZIndex = 51
		enhLbl.Parent = card
		AnimeTheme.ApplyTextStroke(enhLbl, 1.5)

		local slotLbl = Instance.new("TextLabel")
		slotLbl.Position = UDim2.new(0, 4, 1, -20)
		slotLbl.Size = UDim2.new(1, -8, 0, 16)
		slotLbl.BackgroundTransparency = 1
		slotLbl.Font = Enum.Font.FredokaOne
		slotLbl.TextSize = 11
		slotLbl.TextColor3 = rSpec.Main
		slotLbl.Text = eq.Slot
		slotLbl.ZIndex = 51
		slotLbl.Parent = card
		AnimeTheme.ApplyTextStroke(slotLbl, 1.4)

		if eq.EquippedByUnitGUID or eq.IsLocked then
			local bdg = Instance.new("TextLabel")
			bdg.Position = UDim2.fromOffset(4, 4)
			bdg.Size = UDim2.fromOffset(28, 15)
			bdg.BackgroundColor3 = AnimeTheme.Colors.ShellBg
			bdg.Font = Enum.Font.GothamBold
			bdg.TextSize = 9
			bdg.Text = if eq.EquippedByUnitGUID then "[EQ]" else "[LK]"
			bdg.TextColor3 = if eq.EquippedByUnitGUID then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextGold
			bdg.ZIndex = 52
			bdg.Parent = card
			AnimeTheme.AddCorner(bdg, UDim.new(0, 4))
		end

		card.MouseButton1Click:Connect(function()
			playSFX("Button")
			selectedEquipGUID = eq.GUID
			refreshEquipmentTab(profile)
		end)
	end

	-- Detail Panel
	local selEq = if selectedEquipGUID then profile.Equipments[selectedEquipGUID] else nil
	if not selEq then
		if equipDetailName then equipDetailName.Text = "Select Equipment" end
		if equipDetailRarity then equipDetailRarity.Text = "--" end
		if equipDetailStat then equipDetailStat.Text = "Click any gear on the left to inspect." end
		if equipDetailBonus then equipDetailBonus.Text = "" end
		if equipDetailOwner then equipDetailOwner.Text = "" end
		if equipEquipBtnHandle then equipEquipBtnHandle.SetEnabled(false) end
		if equipLockBtnHandle then equipLockBtnHandle.SetEnabled(false) end
		if equipSalvageBtnHandle then equipSalvageBtnHandle.SetEnabled(false) end
		return
	end

	local rSpec = AnimeTheme.Colors.Rarity[selEq.Rarity] or AnimeTheme.Colors.Rarity.Rare
	local enhancedVal = StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, selEq.EnhanceLevel)
	local statSuffix = SLOT_STAT_LABEL[selEq.Slot] or "STAT"

	if equipDetailName then
		equipDetailName.Text = string.format("%s (+%d)", findEquipmentName(selEq), selEq.EnhanceLevel)
	end
	if equipDetailRarity then
		equipDetailRarity.Text = string.upper(selEq.Rarity) .. " " .. string.upper(selEq.Slot)
		equipDetailRarity.TextColor3 = rSpec.Main
	end
	if equipDetailStat then
		equipDetailStat.Text = string.format("+%s %s", AnimeTheme.FormatNumber(enhancedVal), statSuffix)
	end
	if equipDetailBonus then
		equipDetailBonus.Text = if selEq.Slot == "Necklace" then findNecklaceEffectText(selEq.SpecialEffectId) else "Forged Combat Gear"
	end

	local wearerName = "Unequipped"
	if selEq.EquippedByUnitGUID and profile.Units[selEq.EquippedByUnitGUID] then
		local wu = profile.Units[selEq.EquippedByUnitGUID]
		local wDef = GameConfig.Units[wu.UnitId]
		wearerName = "Worn by: " .. (if wDef then wDef.Name else wu.UnitId)
	end
	if equipDetailOwner then
		equipDetailOwner.Text = wearerName
	end

	if equipEquipBtnHandle then
		equipEquipBtnHandle.SetEnabled(true)
		equipEquipBtnHandle.SetText(if selEq.EquippedByUnitGUID then "Unequip Gear" else "Equip to Unit")
	end
	if equipLockBtnHandle then
		equipLockBtnHandle.SetEnabled(true)
		equipLockBtnHandle.SetText(if selEq.IsLocked then "Unlock" else "Lock")
	end
	if equipSalvageBtnHandle then
		local salvageCfg = (GameConfig.Forge.SalvageReturns :: { [string]: any })[selEq.Rarity]
		local goldRet = if salvageCfg then salvageCfg.Gold else 3500
		equipSalvageBtnHandle.SetEnabled(not selEq.IsLocked and selEq.EquippedByUnitGUID == nil)
		equipSalvageBtnHandle.SetText(string.format("Salvage (+%sG)", AnimeTheme.FormatCompact(goldRet)))
	end
end

-- ============================================================================
-- 5. REFRESH TAB: SQUAD PRESETS
-- ============================================================================
local function refreshPresetsTab(profile: Types.PlayerProfileData?)
	local scroll = presetsScroll
	if not scroll then
		return
	end
	clearChildren(scroll)
	if not profile then
		return
	end

	local maxPresets = GameConfig.ServerLimits.MaxSquadPresets or 5
	for i = 1, maxPresets do
		local preset = if profile.SquadPresets then profile.SquadPresets[i] else nil
		local pName = if preset and #preset.Name > 0 then preset.Name else ("Squad Preset #" .. tostring(i))
		local guids = if preset and preset.UnitGUIDs then preset.UnitGUIDs else {}

		local namesList: { string } = {}
		for _, g in ipairs(guids) do
			local u = profile.Units[g]
			if u then
				local d = GameConfig.Units[u.UnitId]
				table.insert(namesList, if d then d.Name else u.UnitId)
			end
		end

		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -8, 0, 68)
		row.BackgroundColor3 = AnimeTheme.Colors.CardBg
		row.ZIndex = 47
		row.Parent = scroll
		AnimeTheme.AddCorner(row, UDim.new(0, 10))
		AnimeTheme.AddStroke(row, 1.5, AnimeTheme.Colors.Divider, 0)

		local title = Instance.new("TextLabel")
		title.Position = UDim2.fromOffset(14, 8)
		title.Size = UDim2.new(1, -240, 0, 22)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextSize = 16
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = AnimeTheme.Colors.TextGold
		title.Text = pName
		title.ZIndex = 48
		title.Parent = row
		AnimeTheme.ApplyTextStroke(title, 1.6)

		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromOffset(14, 34)
		sub.Size = UDim2.new(1, -240, 0, 22)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamBold
		sub.TextSize = 12
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextColor3 = AnimeTheme.Colors.TextSecondary
		sub.Text = if #namesList > 0 then table.concat(namesList, ", ") else "Empty slot - click Save"
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		sub.ZIndex = 48
		sub.Parent = row

		AnimeTheme.CreateJuicyButton({
			Parent = row,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -112, 0.5, 0),
			Size = UDim2.fromOffset(96, 36),
			Text = "Save",
			TextSize = 14,
			LightColor = AnimeTheme.Colors.ActionGold.Light,
			DarkColor = AnimeTheme.Colors.ActionGold.Dark,
			ZIndex = 49,
			OnClick = function()
				invokeInventory({ Action = "SavePreset", PresetIndex = i, Name = pName })
			end,
		})

		AnimeTheme.CreateJuicyButton({
			Parent = row,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(94, 36),
			Text = "Load",
			TextSize = 14,
			LightColor = AnimeTheme.Colors.ActionGreen.Light,
			DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
			ZIndex = 49,
			OnClick = function()
				invokeInventory({ Action = "LoadPreset", PresetIndex = i })
			end,
		})
	end
end

local function setTab(tab: TabMode)
	activeTab = tab
	for key, handle in pairs(tabHandles) do
		handle.SetActive(key == tab)
	end
	if unitsTabContainer then unitsTabContainer.Visible = (tab == "Units") end
	if equipTabContainer then equipTabContainer.Visible = (tab == "Equipment") end
	if presetsTabContainer then presetsTabContainer.Visible = (tab == "Presets") end
	refreshAll()
end

refreshAll = function()
	local profile = UIComponents.GetProfile()
	if activeTab == "Units" then
		refreshUnitsTab(profile)
	elseif activeTab == "Equipment" then
		refreshEquipmentTab(profile)
	else
		refreshPresetsTab(profile)
	end
end

-- ============================================================================
-- 6. LIFECYCLE & BUILDER
-- ============================================================================
function UnitsModalUI.Init(controllers: any)
	if isInitialized then
		return
	end
	isInitialized = true
	controllersRef = controllers

	local shell = UIComponents.CreateModalShell({
		ModalId = "Units",
		Title = "UNITS",
		GlowTheme = "Units",
		HeaderStyle = "SlantedRedLeft",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			sellModeActive = false
			table.clear(selectedSellGUIDs)
			refreshAll()
		end,
		OnClosed = function()
			table.clear(renderedUnitCards)
			lastVisibleTopRow = -1
			if unitsScroll then
				clearChildren(unitsScroll)
			end
			if inspectorRigHolder then
				clearViewportChildren(inspectorRigHolder)
			end
			currentRigRenderKey = ""
		end,
	})
	modalShell = shell

	-- TopBarSlot: Pill Tabs (Units, Equipment, Presets) + SearchBox
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 8)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	tabHandles.Units = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Units", UDim2.fromOffset(78, 28), AnimeTheme.Colors.Units.Dark, function()
		playSFX("Button")
		setTab("Units")
	end, 1, 56)

	tabHandles.Equipment = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Equipment", UDim2.fromOffset(94, 28), AnimeTheme.Colors.Equipment.Dark, function()
		playSFX("Button")
		setTab("Equipment")
	end, 2, 56)

	tabHandles.Presets = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Presets", UDim2.fromOffset(76, 28), AnimeTheme.Colors.Index.Dark, function()
		playSFX("Button")
		setTab("Presets")
	end, 3, 56)

	local sb = Instance.new("TextBox")
	sb.Name = "SearchBox"
	sb.LayoutOrder = 4
	sb.Size = UDim2.fromOffset(196, 28)
	sb.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	sb.Font = Enum.Font.GothamBold
	sb.TextSize = 12
	sb.TextColor3 = AnimeTheme.Colors.TextPrimary
	sb.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	sb.PlaceholderText = "Search units..."
	sb.Text = ""
	sb.ClearTextOnFocus = false
	sb.ZIndex = 56
	sb.Parent = shell.TopBarSlot
	AnimeTheme.AddCorner(sb, UDim.new(0, 8))
	AnimeTheme.AddStroke(sb, 1.5, AnimeTheme.Colors.MutedBorder, 0)
	local sbPad = Instance.new("UIPadding")
	sbPad.PaddingLeft = UDim.new(0, 10)
	sbPad.PaddingRight = UDim.new(0, 8)
	sbPad.Parent = sb
	sb:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = sb.Text
		refreshAll()
	end)
	searchBox = sb

	-- ==================== TAB 1: UNITS ====================
	local uCont = Instance.new("Frame")
	uCont.Size = UDim2.fromScale(1, 1)
	uCont.BackgroundTransparency = 1
	uCont.ZIndex = 45
	uCont.Parent = shell.ContentArea
	unitsTabContainer = uCont

	-- Left Column (55%): Grid + Toolbar + Counter
	local leftCol = Instance.new("Frame")
	leftCol.Position = UDim2.fromOffset(0, 0)
	leftCol.Size = UDim2.new(0.55, -8, 1, -50)
	leftCol.BackgroundColor3 = Color3.fromHex("#0B0F19")
	leftCol.ZIndex = 46
	leftCol.Parent = uCont
	AnimeTheme.AddCorner(leftCol, UDim.new(0, 12))
	AnimeTheme.AddStroke(leftCol, 1.6, AnimeTheme.Colors.Divider, 0)

	local toolbar = Instance.new("Frame")
	toolbar.Position = UDim2.fromOffset(8, 7)
	toolbar.Size = UDim2.new(1, -16, 0, 26)
	toolbar.BackgroundTransparency = 1
	toolbar.ZIndex = 47
	toolbar.Parent = leftCol

	local tbLayout = Instance.new("UIListLayout")
	tbLayout.FillDirection = Enum.FillDirection.Horizontal
	tbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tbLayout.Padding = UDim.new(0, 6)
	tbLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tbLayout.Parent = toolbar

	filterBtnHandle = AnimeTheme.CreatePillTab(toolbar, "Filter: All", UDim2.fromOffset(94, 26), AnimeTheme.Colors.CardBgHover, function()
		playSFX("Button")
		unitFilterIdx = (unitFilterIdx % #UNIT_FILTER_CYCLE) + 1
		refreshUnitsTab(UIComponents.GetProfile())
	end, 1, 48)

	sortBtnHandle = AnimeTheme.CreatePillTab(toolbar, "Sort: Power", UDim2.fromOffset(94, 26), AnimeTheme.Colors.CardBgHover, function()
		playSFX("Button")
		unitSortIdx = (unitSortIdx % #UNIT_SORT_CYCLE) + 1
		refreshUnitsTab(UIComponents.GetProfile())
	end, 2, 48)

	AnimeTheme.CreateJuicyButton({
		Parent = toolbar,
		Name = "EquipBestBtn",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(114, 26),
		Text = "Equip Best",
		TextSize = 12,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 49,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			if prof then
				runEquipBest(prof)
			end
		end,
	})

	sellBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = toolbar,
		Name = "SellModeBtn",
		LayoutOrder = 4,
		Size = UDim2.fromOffset(76, 26),
		Text = "Sell",
		TextSize = 12,
		LightColor = AnimeTheme.Colors.ActionOrange.Light,
		DarkColor = AnimeTheme.Colors.ActionOrange.Dark,
		ZIndex = 49,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			if not sellModeActive then
				sellModeActive = true
				table.clear(selectedSellGUIDs)
				refreshUnitsTab(prof)
				return
			end
			local toSell: { string } = {}
			local hasHighRarity = false
			local totalGold = 0
			if prof then
				for guid, picked in pairs(selectedSellGUIDs) do
					local u = if picked and prof.Units then prof.Units[guid] else nil
					if u then
						table.insert(toSell, guid)
						totalGold += estimateUnitSellGold(u)
						local d = GameConfig.Units[u.UnitId]
						if d and (RARITY_ORDER[d.Rarity] or 1) >= 5 then
							hasHighRarity = true
						end
					end
				end
			end
			if #toSell == 0 then
				sellModeActive = false
				table.clear(selectedSellGUIDs)
				refreshUnitsTab(prof)
				return
			end
			local function execSell()
				sellModeActive = false
				table.clear(selectedSellGUIDs)
				invokeInventory({ Action = "SellUnits", UnitGUIDs = toSell })
			end
			if hasHighRarity then
				UIComponents.ShowConfirmDialog({
					Title = "SELL RARE UNITS?",
					Message = string.format("Sell %d selected unit(s) including Legendary+ units for +%s Gold?", #toSell, AnimeTheme.FormatCompact(totalGold)),
					ConfirmText = "Sell Now",
					AccentColor = AnimeTheme.Colors.ActionRed.Light,
					OnConfirm = execSell,
				})
			else
				execSell()
			end
		end,
	})

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(8, 38)
	scroll.Size = UDim2.new(1, -16, 1, -72)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 47
	scroll.Parent = leftCol
	unitsScroll = scroll
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		updateVisibleUnitPortraits(false)
	end)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(82, 96)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 4)
	gridPad.PaddingLeft = UDim.new(0, 4)
	gridPad.PaddingBottom = UDim.new(0, 6)
	gridPad.Parent = scroll

	local capPill = Instance.new("TextLabel")
	capPill.Position = UDim2.new(0, 8, 1, -29)
	capPill.Size = UDim2.fromOffset(108, 23)
	capPill.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	capPill.Font = Enum.Font.GothamBold
	capPill.TextSize = 11
	capPill.TextColor3 = AnimeTheme.Colors.TextPrimary
	capPill.Text = "[+] 0 / 150"
	capPill.ZIndex = 48
	capPill.Parent = leftCol
	AnimeTheme.AddCorner(capPill, UDim.new(0, 6))
	AnimeTheme.AddStroke(capPill, 1.3, AnimeTheme.Colors.Divider, 0)
	capacityLabel = capPill

	local sqPill = Instance.new("TextLabel")
	sqPill.AnchorPoint = Vector2.new(1, 0)
	sqPill.Position = UDim2.new(1, -8, 1, -29)
	sqPill.Size = UDim2.fromOffset(106, 23)
	sqPill.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	sqPill.Font = Enum.Font.GothamBold
	sqPill.TextSize = 11
	sqPill.TextColor3 = AnimeTheme.Colors.TextGreen
	sqPill.Text = "Squad: 0 / 2"
	sqPill.ZIndex = 48
	sqPill.Parent = leftCol
	AnimeTheme.AddCorner(sqPill, UDim.new(0, 6))
	AnimeTheme.AddStroke(sqPill, 1.3, AnimeTheme.Colors.Divider, 0)
	squadCountLabel = sqPill

	-- Right Column (45%): Unit Inspector
	local rightCol = Instance.new("Frame")
	rightCol.Position = UDim2.new(0.55, 6, 0, 0)
	rightCol.Size = UDim2.new(0.45, -6, 1, -50)
	rightCol.BackgroundColor3 = Color3.fromHex("#0B0F19")
	rightCol.ZIndex = 46
	rightCol.Parent = uCont
	AnimeTheme.AddCorner(rightCol, UDim.new(0, 12))
	AnimeTheme.AddStroke(rightCol, 1.6, AnimeTheme.Colors.Units.Neon, 0.35)

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.fromScale(1, 1)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Font = Enum.Font.FredokaOne
	emptyLbl.TextSize = 16
	emptyLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	emptyLbl.Text = "Summon a Unit to inspect!"
	emptyLbl.ZIndex = 47
	emptyLbl.Parent = rightCol
	inspectorEmptyLabel = emptyLbl

	local body = Instance.new("Frame")
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.Visible = false
	body.ZIndex = 47
	body.Parent = rightCol
	inspectorBody = body

	-- Y: 0..48 Unit Name + Rarity/Potential + Passive/Skill
	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.fromOffset(12, 8)
	nameLbl.Size = UDim2.new(1, -150, 0, 24)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.FredokaOne
	nameLbl.TextSize = 18
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	nameLbl.Text = "Unit"
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.ZIndex = 48
	nameLbl.Parent = body
	AnimeTheme.ApplyTextStroke(nameLbl, 1.8)
	inspectorNameLabel = nameLbl

	local rarPill = Instance.new("TextLabel")
	rarPill.AnchorPoint = Vector2.new(1, 0)
	rarPill.Position = UDim2.new(1, -68, 0, 9)
	rarPill.Size = UDim2.fromOffset(74, 20)
	rarPill.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	rarPill.Font = Enum.Font.GothamBold
	rarPill.TextSize = 10
	rarPill.Text = "COMMON"
	rarPill.ZIndex = 48
	rarPill.Parent = body
	AnimeTheme.AddCorner(rarPill, UDim.new(1, 0))
	AnimeTheme.AddStroke(rarPill, 1.3, AnimeTheme.Colors.MutedBorder, 0)
	inspectorRarityPill = rarPill

	local potPill = Instance.new("TextLabel")
	potPill.AnchorPoint = Vector2.new(1, 0)
	potPill.Position = UDim2.new(1, -10, 0, 9)
	potPill.Size = UDim2.fromOffset(52, 20)
	potPill.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	potPill.Font = Enum.Font.FredokaOne
	potPill.TextSize = 11
	potPill.Text = "POT: S"
	potPill.ZIndex = 48
	potPill.Parent = body
	AnimeTheme.AddCorner(potPill, UDim.new(1, 0))
	AnimeTheme.AddStroke(potPill, 1.4, AnimeTheme.Colors.TextGold, 0)
	inspectorPotPill = potPill

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(12, 33)
	subLbl.Size = UDim2.new(1, -24, 0, 15)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamBold
	subLbl.TextSize = 10
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	subLbl.Text = "Passive: -- | Skill: --"
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.ZIndex = 48
	subLbl.Parent = body
	inspectorSubLabel = subLbl

	-- Y: 50..226 Center 3D Rig Stage flanked by 4 Equipment Slots (46x46)
	local stageHalo = Instance.new("Frame")
	stageHalo.AnchorPoint = Vector2.new(0.5, 0)
	stageHalo.Position = UDim2.new(0.5, 0, 0, 52)
	stageHalo.Size = UDim2.new(0.58, 0, 0, 174)
	stageHalo.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	stageHalo.ZIndex = 47
	stageHalo.Parent = body
	AnimeTheme.AddCorner(stageHalo, UDim.new(0, 12))
	AnimeTheme.AddStroke(stageHalo, 1.4, AnimeTheme.Colors.Units.Dark, 0.35)

	local rigHolder = Instance.new("Frame")
	rigHolder.Size = UDim2.fromScale(1, 1)
	rigHolder.BackgroundTransparency = 1
	rigHolder.ZIndex = 48
	rigHolder.Parent = stageHalo
	inspectorRigHolder = rigHolder

	local slotPositions: { { Slot: Types.EquipmentSlot, AnchorX: number, Pos: UDim2 } } = {
		{ Slot = "Weapon", AnchorX = 0, Pos = UDim2.fromOffset(10, 72) },
		{ Slot = "Armor", AnchorX = 0, Pos = UDim2.fromOffset(10, 130) },
		{ Slot = "Boots", AnchorX = 1, Pos = UDim2.new(1, -10, 0, 72) },
		{ Slot = "Necklace", AnchorX = 1, Pos = UDim2.new(1, -10, 0, 130) },
	}
	for _, sCfg in ipairs(slotPositions) do
		local gBtn = Instance.new("TextButton")
		gBtn.Name = "GearSlot_" .. sCfg.Slot
		gBtn.AnchorPoint = Vector2.new(sCfg.AnchorX, 0)
		gBtn.Position = sCfg.Pos
		gBtn.Size = UDim2.fromOffset(46, 46)
		gBtn.BackgroundColor3 = AnimeTheme.Colors.SlotBg
		gBtn.AutoButtonColor = false
		gBtn.Text = ""
		gBtn.ZIndex = 49
		gBtn.Parent = body
		AnimeTheme.AddCorner(gBtn, UDim.new(0, 9))
		local gStroke = AnimeTheme.AddStroke(gBtn, 1.5, AnimeTheme.Colors.MutedBorder, 0)

		local iHolder = Instance.new("Frame")
		iHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		iHolder.Position = UDim2.fromScale(0.5, 0.44)
		iHolder.Size = UDim2.fromOffset(26, 26)
		iHolder.BackgroundTransparency = 1
		iHolder.ZIndex = 50
		iHolder.Parent = gBtn

		local tLbl = Instance.new("TextLabel")
		tLbl.AnchorPoint = Vector2.new(0.5, 1)
		tLbl.Position = UDim2.new(0.5, 0, 1, -1)
		tLbl.Size = UDim2.fromOffset(44, 12)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.GothamBold
		tLbl.TextSize = 8
		tLbl.TextColor3 = AnimeTheme.Colors.TextMuted
		tLbl.Text = SLOT_SHORT_TAGS[sCfg.Slot]
		tLbl.ZIndex = 51
		tLbl.Parent = gBtn

		local eLbl = Instance.new("TextLabel")
		eLbl.AnchorPoint = Vector2.new(1, 0)
		eLbl.Position = UDim2.new(1, -3, 0, 1)
		eLbl.Size = UDim2.fromOffset(22, 12)
		eLbl.BackgroundTransparency = 1
		eLbl.Font = Enum.Font.FredokaOne
		eLbl.TextSize = 9
		eLbl.TextXAlignment = Enum.TextXAlignment.Right
		eLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		eLbl.Text = "+"
		eLbl.ZIndex = 51
		eLbl.Parent = gBtn

		gearSlotRefs[sCfg.Slot] = {
			Slot = sCfg.Slot,
			Button = gBtn,
			Stroke = gStroke,
			IconHolder = iHolder,
			TagLabel = tLbl,
			EnhLabel = eLbl,
		}

		-- Clicking any of the 4 gear slots opens the Equipment tab pre-filtered to that slot!
		gBtn.MouseButton1Click:Connect(function()
			playSFX("Button")
			equipFilter = sCfg.Slot :: EquipFilterMode
			setTab("Equipment")
		end)
	end

	-- Y: 232..258 Slim EXP Bar
	local expL = Instance.new("TextLabel")
	expL.Position = UDim2.fromOffset(12, 232)
	expL.Size = UDim2.new(0.5, -12, 0, 15)
	expL.BackgroundTransparency = 1
	expL.Font = Enum.Font.FredokaOne
	expL.TextSize = 12
	expL.TextXAlignment = Enum.TextXAlignment.Left
	expL.TextColor3 = AnimeTheme.Colors.TextPrimary
	expL.Text = "Lv. 1 / 50"
	expL.ZIndex = 48
	expL.Parent = body
	expLeftLabel = expL

	local expR = Instance.new("TextLabel")
	expR.Position = UDim2.new(0.5, 0, 0, 232)
	expR.Size = UDim2.new(0.5, -12, 0, 15)
	expR.BackgroundTransparency = 1
	expR.Font = Enum.Font.GothamBold
	expR.TextSize = 10
	expR.TextXAlignment = Enum.TextXAlignment.Right
	expR.TextColor3 = AnimeTheme.Colors.TextGold
	expR.Text = "0 XP Left"
	expR.ZIndex = 48
	expR.Parent = body
	expRightLabel = expR

	local expTrack = Instance.new("Frame")
	expTrack.Position = UDim2.fromOffset(12, 250)
	expTrack.Size = UDim2.new(1, -24, 0, 6)
	expTrack.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	expTrack.BorderSizePixel = 0
	expTrack.ZIndex = 48
	expTrack.Parent = body
	AnimeTheme.AddCorner(expTrack, UDim.new(1, 0))
	local expFill = Instance.new("Frame")
	expFill.Size = UDim2.fromScale(0, 1)
	expFill.BackgroundColor3 = AnimeTheme.Colors.Units.Neon
	expFill.BorderSizePixel = 0
	expFill.ZIndex = 49
	expFill.Parent = expTrack
	AnimeTheme.AddCorner(expFill, UDim.new(1, 0))
	expBarFill = expFill

	-- Y: 262..310 Three Boxed Stat Cards (DMG, HP, SPD)
	dmgStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.fromOffset(12, 264), UDim2.new(0.31, -4, 0, 46), "DMG", AnimeTheme.Colors.StatDMG, 48)
	hpStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.new(0.345, 0, 0, 264), UDim2.new(0.31, -4, 0, 46), "HP", AnimeTheme.Colors.StatHP, 48)
	spdStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.new(0.69, 0, 0, 264), UDim2.new(0.31, -10, 0, 46), "SPD", AnimeTheme.Colors.StatSPD, 48)

	local stLbl = Instance.new("TextLabel")
	stLbl.Position = UDim2.fromOffset(12, 318)
	stLbl.Size = UDim2.new(1, -24, 0, 20)
	stLbl.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	stLbl.Font = Enum.Font.GothamBold
	stLbl.TextSize = 11
	stLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	stLbl.Text = "[IN BAG] | Evo Stage"
	stLbl.ZIndex = 48
	stLbl.Parent = body
	AnimeTheme.AddCorner(stLbl, UDim.new(0, 6))
	inspectorStatusLabel = stLbl

	-- Full-Width Bottom Action Dock (Lock, Feed EXP, Evolve, Unequip, Equip)
	local dock = Instance.new("Frame")
	dock.Position = UDim2.new(0, 0, 1, -42)
	dock.Size = UDim2.new(1, 0, 0, 40)
	dock.BackgroundTransparency = 1
	dock.ZIndex = 49
	dock.Parent = uCont

	lockBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = dock,
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.new(0.16, -6, 1, 0),
		Text = "Lock",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionOrange.Light,
		DarkColor = AnimeTheme.Colors.ActionOrange.Dark,
		ZIndex = 50,
		OnClick = function()
			local g = UIComponents.GetSelectedUnitGUID()
			if g then
				invokeInventory({ Action = "ToggleLockUnit", UnitGUID = g })
			end
		end,
	})

	feedBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = dock,
		Position = UDim2.fromScale(0.16, 0),
		Size = UDim2.new(0.18, -6, 1, 0),
		Text = "Feed EXP",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 50,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			local g = UIComponents.GetSelectedUnitGUID()
			local u = if prof and g and prof.Units then prof.Units[g] else nil
			if u then
				openFeedEXPPopup(u)
			end
		end,
	})

	evolveBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = dock,
		Position = UDim2.fromScale(0.34, 0),
		Size = UDim2.new(0.18, -6, 1, 0),
		Text = "Evolve",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionPurple.Light,
		DarkColor = AnimeTheme.Colors.ActionPurple.Dark,
		ZIndex = 50,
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
					UIComponents.ShowToast(tostring(res.Message or (if success then "Evolved!" else "Cannot evolve")), if success then "Success" else "Warning")
					playSFX(if success then "LevelUp" else "Error")
				end
			end)
		end,
	})

	unequipBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = dock,
		Position = UDim2.fromScale(0.52, 0),
		Size = UDim2.new(0.18, -6, 1, 0),
		Text = "Unequip",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionRed.Light,
		DarkColor = AnimeTheme.Colors.ActionRed.Dark,
		ZIndex = 50,
		OnClick = function()
			local g = UIComponents.GetSelectedUnitGUID()
			if g then
				invokeInventory({ Action = "UnequipUnit", UnitGUID = g })
			end
		end,
	})

	equipBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = dock,
		Position = UDim2.fromScale(0.70, 0),
		Size = UDim2.new(0.30, 0, 1, 0),
		Text = "Equip",
		TextSize = 16,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 50,
		OnClick = function()
			local g = UIComponents.GetSelectedUnitGUID()
			if g then
				invokeInventory({ Action = "EquipUnit", UnitGUID = g })
			end
		end,
	})

	-- ==================== TAB 2: EQUIPMENT ====================
	local eCont = Instance.new("Frame")
	eCont.Size = UDim2.fromScale(1, 1)
	eCont.BackgroundTransparency = 1
	eCont.Visible = false
	eCont.ZIndex = 45
	eCont.Parent = shell.ContentArea
	equipTabContainer = eCont

	local eqFilterBar = Instance.new("Frame")
	eqFilterBar.Size = UDim2.new(1, 0, 0, 32)
	eqFilterBar.BackgroundTransparency = 1
	eqFilterBar.ZIndex = 46
	eqFilterBar.Parent = eCont
	local eqfLayout = Instance.new("UIListLayout")
	eqfLayout.FillDirection = Enum.FillDirection.Horizontal
	eqfLayout.Padding = UDim.new(0, 8)
	eqfLayout.SortOrder = Enum.SortOrder.LayoutOrder
	eqfLayout.Parent = eqFilterBar

	local eqModes: { EquipFilterMode } = { "All", "Weapon", "Armor", "Boots", "Necklace" }
	for idx, m in ipairs(eqModes) do
		equipFilterTabs[m] = AnimeTheme.CreatePillTab(eqFilterBar, m .. " (0)", UDim2.fromOffset(118, 28), AnimeTheme.Colors.Equipment.Dark, function()
			playSFX("Button")
			equipFilter = m
			refreshEquipmentTab(UIComponents.GetProfile())
		end, idx, 48)
	end

	local eqLeft = Instance.new("Frame")
	eqLeft.Position = UDim2.fromOffset(0, 38)
	eqLeft.Size = UDim2.new(0.62, -6, 1, -38)
	eqLeft.BackgroundColor3 = Color3.fromHex("#0B0F19")
	eqLeft.ZIndex = 46
	eqLeft.Parent = eCont
	AnimeTheme.AddCorner(eqLeft, UDim.new(0, 12))
	AnimeTheme.AddStroke(eqLeft, 1.5, AnimeTheme.Colors.Divider, 0)

	local eqScroll = Instance.new("ScrollingFrame")
	eqScroll.Position = UDim2.fromOffset(8, 8)
	eqScroll.Size = UDim2.new(1, -16, 1, -16)
	eqScroll.BackgroundTransparency = 1
	eqScroll.BorderSizePixel = 0
	eqScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	eqScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	eqScroll.ScrollBarThickness = 5
	eqScroll.ZIndex = 47
	eqScroll.Parent = eqLeft
	equipGridScroll = eqScroll

	local eqGrid = Instance.new("UIGridLayout")
	eqGrid.CellSize = UDim2.fromOffset(84, 92)
	eqGrid.CellPadding = UDim2.fromOffset(8, 8)
	eqGrid.SortOrder = Enum.SortOrder.LayoutOrder
	eqGrid.Parent = eqScroll

	local eqRight = Instance.new("Frame")
	eqRight.Position = UDim2.new(0.62, 6, 0, 38)
	eqRight.Size = UDim2.new(0.38, -6, 1, -38)
	eqRight.BackgroundColor3 = Color3.fromHex("#0B0F19")
	eqRight.ZIndex = 46
	eqRight.Parent = eCont
	AnimeTheme.AddCorner(eqRight, UDim.new(0, 12))
	AnimeTheme.AddStroke(eqRight, 1.6, AnimeTheme.Colors.Equipment.Neon, 0.35)

	equipDetailName = Instance.new("TextLabel")
	equipDetailName.Position = UDim2.fromOffset(16, 16)
	equipDetailName.Size = UDim2.new(1, -32, 0, 28)
	equipDetailName.BackgroundTransparency = 1
	equipDetailName.Font = Enum.Font.FredokaOne
	equipDetailName.TextSize = 18
	equipDetailName.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailName.TextColor3 = AnimeTheme.Colors.TextPrimary
	equipDetailName.Text = "Select Equipment"
	equipDetailName.TextTruncate = Enum.TextTruncate.AtEnd
	equipDetailName.ZIndex = 48
	equipDetailName.Parent = eqRight
	AnimeTheme.ApplyTextStroke(equipDetailName, 1.8)

	equipDetailRarity = Instance.new("TextLabel")
	equipDetailRarity.Position = UDim2.fromOffset(16, 48)
	equipDetailRarity.Size = UDim2.new(1, -32, 0, 20)
	equipDetailRarity.BackgroundTransparency = 1
	equipDetailRarity.Font = Enum.Font.GothamBold
	equipDetailRarity.TextSize = 13
	equipDetailRarity.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailRarity.TextColor3 = AnimeTheme.Colors.Equipment.Neon
	equipDetailRarity.Text = "--"
	equipDetailRarity.ZIndex = 48
	equipDetailRarity.Parent = eqRight

	equipDetailStat = Instance.new("TextLabel")
	equipDetailStat.Position = UDim2.fromOffset(16, 86)
	equipDetailStat.Size = UDim2.new(1, -32, 0, 38)
	equipDetailStat.BackgroundColor3 = AnimeTheme.Colors.CardBg
	equipDetailStat.Font = Enum.Font.FredokaOne
	equipDetailStat.TextSize = 18
	equipDetailStat.TextColor3 = AnimeTheme.Colors.TextGreen
	equipDetailStat.Text = "--"
	equipDetailStat.ZIndex = 48
	equipDetailStat.Parent = eqRight
	AnimeTheme.AddCorner(equipDetailStat, UDim.new(0, 8))
	AnimeTheme.AddStroke(equipDetailStat, 1.4, AnimeTheme.Colors.Divider, 0)

	equipDetailBonus = Instance.new("TextLabel")
	equipDetailBonus.Position = UDim2.fromOffset(16, 136)
	equipDetailBonus.Size = UDim2.new(1, -32, 0, 44)
	equipDetailBonus.BackgroundTransparency = 1
	equipDetailBonus.Font = Enum.Font.Gotham
	equipDetailBonus.TextSize = 12
	equipDetailBonus.TextWrapped = true
	equipDetailBonus.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailBonus.TextYAlignment = Enum.TextYAlignment.Top
	equipDetailBonus.TextColor3 = AnimeTheme.Colors.TextSecondary
	equipDetailBonus.Text = ""
	equipDetailBonus.ZIndex = 48
	equipDetailBonus.Parent = eqRight

	equipDetailOwner = Instance.new("TextLabel")
	equipDetailOwner.Position = UDim2.fromOffset(16, 190)
	equipDetailOwner.Size = UDim2.new(1, -32, 0, 22)
	equipDetailOwner.BackgroundTransparency = 1
	equipDetailOwner.Font = Enum.Font.GothamBold
	equipDetailOwner.TextSize = 12
	equipDetailOwner.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailOwner.TextColor3 = AnimeTheme.Colors.TextGold
	equipDetailOwner.Text = ""
	equipDetailOwner.ZIndex = 48
	equipDetailOwner.Parent = eqRight

	equipEquipBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = eqRight,
		Position = UDim2.new(0, 14, 1, -138),
		Size = UDim2.new(1, -28, 0, 40),
		Text = "Equip to Unit",
		TextSize = 15,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 49,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			local eq = if prof and selectedEquipGUID and prof.Equipments then prof.Equipments[selectedEquipGUID] else nil
			if not eq then return end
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

	equipLockBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = eqRight,
		Position = UDim2.new(0, 14, 1, -92),
		Size = UDim2.new(1, -28, 0, 38),
		Text = "Lock",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 49,
		OnClick = function()
			if selectedEquipGUID then
				invokeInventory({ Action = "ToggleLockEquip", EquipGUID = selectedEquipGUID })
			end
		end,
	})

	equipSalvageBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = eqRight,
		Position = UDim2.new(0, 14, 1, -48),
		Size = UDim2.new(1, -28, 0, 38),
		Text = "Salvage",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionRed.Light,
		DarkColor = AnimeTheme.Colors.ActionRed.Dark,
		ZIndex = 49,
		OnClick = function()
			local prof = UIComponents.GetProfile()
			local eq = if prof and selectedEquipGUID and prof.Equipments then prof.Equipments[selectedEquipGUID] else nil
			if not eq then return end
			local function execSalvage()
				invokeInventory({ Action = "SalvageEquips", EquipGUIDs = { eq.GUID } })
			end
			if eq.Rarity == "Mythical" or eq.EnhanceLevel >= 5 then
				UIComponents.ShowConfirmDialog({
					Title = "SALVAGE RARE GEAR?",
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

	-- ==================== TAB 3: PRESETS ====================
	local pCont = Instance.new("Frame")
	pCont.Size = UDim2.fromScale(1, 1)
	pCont.BackgroundColor3 = Color3.fromHex("#0B0F19")
	pCont.Visible = false
	pCont.ZIndex = 45
	pCont.Parent = shell.ContentArea
	AnimeTheme.AddCorner(pCont, UDim.new(0, 12))
	AnimeTheme.AddStroke(pCont, 1.5, AnimeTheme.Colors.Divider, 0)
	presetsTabContainer = pCont

	local pScroll = Instance.new("ScrollingFrame")
	pScroll.Position = UDim2.fromOffset(10, 10)
	pScroll.Size = UDim2.new(1, -20, 1, -20)
	pScroll.BackgroundTransparency = 1
	pScroll.BorderSizePixel = 0
	pScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	pScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	pScroll.ScrollBarThickness = 5
	pScroll.ZIndex = 46
	pScroll.Parent = pCont
	presetsScroll = pScroll

	local pList = Instance.new("UIListLayout")
	pList.FillDirection = Enum.FillDirection.Vertical
	pList.Padding = UDim.new(0, 10)
	pList.SortOrder = Enum.SortOrder.LayoutOrder
	pList.Parent = pScroll

	setTab("Units")
end

function UnitsModalUI.Start()
	if isStarted then
		return
	end
	isStarted = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function()
		refreshAll()
	end)
end

return UnitsModalUI
