--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type TabMode = "Units" | "Equipment"
type EquipFilterMode = "All" | "Weapon" | "Armor" | "Boots" | "Necklace"

type GearSlotRefs = {
	Slot: Types.EquipmentSlot,
	SlotCard: AnimeTheme.SlotCardHandle,
	Button: TextButton,
	IconImage: ImageLabel,
	TagLabel: TextLabel,
	EnhLabel: TextLabel,
}

type StatCardRef = {
	Box: Frame,
	SetStat: (valueText: string, rankLetter: string?) -> (),
}

type RenderedUnitCardEntry = {
	PortraitHolder: Frame,
	UnitId: string,
	RowIndex: number,
	Attached: boolean,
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

local SLOT_LIST: { Types.EquipmentSlot } = { "Weapon", "Armor", "Boots", "Necklace" }
local SLOT_ART_KEYS: { [Types.EquipmentSlot]: string } = {
	Weapon = "Equip_Weapon",
	Armor = "Equip_Armor",
	Boots = "Equip_Boots",
	Necklace = "Equip_Necklace",
}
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

local controllersRef: any = nil
local isInitialized = false
local isStarted = false
local isActionBusy = false

local activeTab: TabMode = "Units"
local searchQuery = ""
local equipFilter: EquipFilterMode = "All"
local selectedEquipGUID: string? = nil

local modalShell: UIComponents.ModalShellHandle? = nil
local tabHandles: { [TabMode]: AnimeTheme.PillTabHandle } = {}

local unitsTabContainer: Frame? = nil
local equipTabContainer: Frame? = nil

-- Units Tab Refs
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
local expProgBar: AnimeTheme.ProgressBarHandle? = nil
local dmgStatCard: StatCardRef? = nil
local hpStatCard: StatCardRef? = nil
local spdStatCard: StatCardRef? = nil
local gearSlotRefs: { [Types.EquipmentSlot]: GearSlotRefs } = {}

-- Bottom 5 Juicy Action Buttons
local lockBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local feedBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local evolveBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local unequipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil

-- Equipment Tab Refs
local equipFilterTabs: { [EquipFilterMode]: AnimeTheme.PillTabHandle } = {}
local equipGridScroll: ScrollingFrame? = nil
local equipDetailIconImg: ImageLabel? = nil
local equipDetailName: TextLabel? = nil
local equipDetailRarity: TextLabel? = nil
local equipDetailStat: TextLabel? = nil
local equipDetailOwner: TextLabel? = nil
local equipDetailBonus: TextLabel? = nil
local equipEquipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipLockBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipSalvageBtnHandle: AnimeTheme.JuicyBtnHandle? = nil

-- Active Feed EXP Popup
local activeFeedPopup: TextButton? = nil

local function playSFX(name: string)
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.PlayLocalSFX then
		pcall(controllersRef.WorldAndVFXController.PlayLocalSFX, name)
	end
end

local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") and child.Name ~= "ChromeFrame" then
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

local refreshAll: () -> ()

-- ============================================================================
-- 1. FEED EXP SUB-POPUP (9-SLICE AI CHROME)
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

	local card = AnimeTheme.CreateInnerCard(
		overlay,
		UDim2.fromOffset(490, 400),
		UDim2.fromScale(0.5, 0.5),
		AnimeTheme.Colors.Units.Neon,
		92,
		Vector2.new(0.5, 0.5)
	)
	card.Name = "FeedCard"

	AnimeIcons.CreateImage(card, "Chrome_ModalPanel", {
		Name = "FeedModalFrameAI",
		Size = UDim2.fromScale(1, 1),
		Tint = AnimeTheme.Colors.Units.Neon,
		UseSlice = true,
		ZIndex = 92,
		ShowPlaceholderTag = false,
	})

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
	titleLbl.ZIndex = 95
	titleLbl.Parent = card
	AnimeTheme.ApplyTextStroke(titleLbl, 1.8)

	local ownedEssence = if profile.Currencies then math.floor(profile.Currencies.ExpEssence or 0) else 0
	local essenceUse = 0
	local selectedFodders: { [string]: boolean } = {}

	local essBar = AnimeTheme.CreateInnerCard(
		card,
		UDim2.new(1, -32, 0, 44),
		UDim2.fromOffset(16, 44),
		AnimeTheme.Colors.Divider,
		94
	)

	local essLbl = Instance.new("TextLabel")
	essLbl.Position = UDim2.fromOffset(12, 0)
	essLbl.Size = UDim2.new(0.52, 0, 1, 0)
	essLbl.BackgroundTransparency = 1
	essLbl.Font = Enum.Font.GothamBold
	essLbl.TextSize = 13
	essLbl.TextXAlignment = Enum.TextXAlignment.Left
	essLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	essLbl.Text = string.format("EXP Essence (Owned: %d)", ownedEssence)
	essLbl.ZIndex = 96
	essLbl.Parent = essBar

	local essCountBox = AnimeTheme.CreateInnerCard(
		essBar,
		UDim2.fromOffset(56, 26),
		UDim2.new(1, -110, 0.5, 0),
		AnimeTheme.Colors.MutedBorder,
		95,
		Vector2.new(1, 0.5)
	)
	local essCountLbl = Instance.new("TextLabel")
	essCountLbl.Size = UDim2.fromScale(1, 1)
	essCountLbl.BackgroundTransparency = 1
	essCountLbl.Font = Enum.Font.FredokaOne
	essCountLbl.TextSize = 14
	essCountLbl.TextColor3 = AnimeTheme.Colors.TextGold
	essCountLbl.Text = "0"
	essCountLbl.ZIndex = 97
	essCountLbl.Parent = essCountBox

	local previewLbl = Instance.new("TextLabel")
	previewLbl.Position = UDim2.new(0, 16, 1, -92)
	previewLbl.Size = UDim2.new(1, -32, 0, 22)
	previewLbl.BackgroundTransparency = 1
	previewLbl.Font = Enum.Font.GothamBold
	previewLbl.TextSize = 13
	previewLbl.TextXAlignment = Enum.TextXAlignment.Center
	previewLbl.TextColor3 = AnimeTheme.Colors.TextGreen
	previewLbl.Text = "Total EXP Gain: +0 XP"
	previewLbl.ZIndex = 95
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
		ZIndex = 96,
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
		ZIndex = 96,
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
		ZIndex = 96,
		OnClick = function()
			essenceUse = ownedEssence
			updatePreview()
		end,
	})

	local fodderHost = AnimeTheme.CreateInnerCard(
		card,
		UDim2.new(1, -32, 1, -198),
		UDim2.fromOffset(16, 98),
		AnimeTheme.Colors.Divider,
		94
	)

	local fodderScroll = Instance.new("ScrollingFrame")
	fodderScroll.Position = UDim2.fromOffset(4, 4)
	fodderScroll.Size = UDim2.new(1, -8, 1, -8)
	fodderScroll.BackgroundTransparency = 1
	fodderScroll.BorderSizePixel = 0
	fodderScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	fodderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	fodderScroll.ScrollBarThickness = 5
	fodderScroll.ZIndex = 95
	fodderScroll.Parent = fodderHost

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(78, 86)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = fodderScroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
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
		fBtn.BackgroundTransparency = 1
		fBtn.ZIndex = 95
		fBtn.Parent = fodderScroll

		local fSlot = AnimeTheme.CreateSlotCard(
			fBtn,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			rSpec.Main,
			95,
			rSpec.Bg
		)
		PortraitAndIconRenderer.AttachUnitBustPortrait(fSlot.Inner, fUnit.UnitId, false)

		local fName = Instance.new("TextLabel")
		fName.Position = UDim2.new(0, 4, 1, -18)
		fName.Size = UDim2.new(1, -8, 0, 15)
		fName.BackgroundTransparency = 1
		fName.Font = Enum.Font.FredokaOne
		fName.TextSize = 10
		fName.TextColor3 = AnimeTheme.Colors.TextPrimary
		fName.Text = if fDef then fDef.Name else fUnit.UnitId
		fName.TextTruncate = Enum.TextTruncate.AtEnd
		fName.ZIndex = 99
		fName.Parent = fBtn
		AnimeTheme.ApplyTextStroke(fName, 1.2)

		fBtn.MouseButton1Click:Connect(function()
			local nextState = not (selectedFodders[fUnit.GUID] == true)
			selectedFodders[fUnit.GUID] = if nextState then true else nil
			fSlot.SetRarityColor(if nextState then AnimeTheme.Colors.TextCyan else rSpec.Main)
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
		ZIndex = 96,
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
-- 2. UNIT INSPECTOR REFRESH (Pedestal + 4 Gear AI Slots + EXP + 3 Stat Boxes)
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
		if inspectorRigHolder then
			clearViewportChildren(inspectorRigHolder)
		end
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
	end
	if inspectorPotPill then
		inspectorPotPill.Text = "POT: " .. tostring(unit.Potential)
		inspectorPotPill.TextColor3 = potColor
	end
	if inspectorSubLabel then
		local passiveName = if def then def.PassiveName else "None"
		local skillName = if def then def.SkillName else "Slash"
		inspectorSubLabel.Text = string.format("Passive: %s | Skill: %s", passiveName, skillName)
	end

	if inspectorRigHolder then
		local rigKey = unit.UnitId .. "|" .. tostring(unit.Potential) .. "|" .. (if unit.IsEvolved then "1" else "0")
		if currentRigRenderKey ~= rigKey then
			currentRigRenderKey = rigKey
			clearViewportChildren(inspectorRigHolder)
			PortraitAndIconRenderer.AttachFullBodyInspectorRig(inspectorRigHolder, unit.UnitId, unit.Potential)
		end
	end

	-- 4 Flanking Equipment Slots with exact 4 AI Icons (Equip_Weapon, Equip_Armor, Equip_Boots, Equip_Necklace)
	local squadSet = buildSquadSet(profile)
	for _, slotName in ipairs(SLOT_LIST) do
		local refs = gearSlotRefs[slotName]
		if refs then
			local eqGuid = (unit.EquippedGear :: { [string]: string? })[slotName]
			local eq = if eqGuid and profile.Equipments then profile.Equipments[eqGuid] else nil
			if eq then
				local eqRSpec = AnimeTheme.Colors.Rarity[eq.Rarity] or AnimeTheme.Colors.Rarity.Rare
				refs.SlotCard.SetRarityColor(eqRSpec.Main, eqRSpec.Bg)
				refs.TagLabel.Text = SLOT_SHORT_TAGS[slotName]
				refs.TagLabel.TextColor3 = eqRSpec.Main
				refs.EnhLabel.Text = "+" .. tostring(eq.EnhanceLevel)
				refs.EnhLabel.TextColor3 = AnimeTheme.Colors.TextGold
				refs.IconImage.ImageTransparency = 0
			else
				refs.SlotCard.SetRarityColor(AnimeTheme.Colors.MutedBorder, AnimeTheme.Colors.SlotBg)
				refs.TagLabel.Text = SLOT_SHORT_TAGS[slotName]
				refs.TagLabel.TextColor3 = AnimeTheme.Colors.TextMuted
				refs.EnhLabel.Text = "+"
				refs.EnhLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
				refs.IconImage.ImageTransparency = 0.25
			end
		end
	end

	-- EXP Bar (Chrome_ProgressTrack + Chrome_ProgressFill)
	local maxLv = GameConfig.ServerLimits.MaxUnitLevel or 50
	if expLeftLabel then
		expLeftLabel.Text = string.format("Lv. %d / %d", unit.Level, maxLv)
	end
	local reqEXP = StatCalculator.GetRequiredEXP(unit.Level)
	if unit.Level >= maxLv then
		if expRightLabel then
			expRightLabel.Text = "MAX LEVEL"
		end
		if expProgBar then
			expProgBar.SetProgress(1)
		end
	else
		local left = math.max(0, reqEXP - (unit.EXP or 0))
		if expRightLabel then
			expRightLabel.Text = AnimeTheme.FormatCompact(left) .. " XP Left"
		end
		if expProgBar then
			expProgBar.SetProgress(math.clamp((unit.EXP or 0) / math.max(1, reqEXP), 0, 1))
		end
	end

	-- 3 Horizontal Stat Boxes (Stat_DMG, Stat_HP, Stat_SPD + Rank Letter)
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

	-- Bottom 5 Action Buttons State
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

-- ============================================================================
-- 3. SCROLL-VIRTUALIZED UNITS GRID (MAX 16 GRID VIEWPORTS CONCURRENTLY)
-- ============================================================================
local function updateVisibleUnitPortraits(force: boolean?)
	local scroll = unitsScroll
	if not scroll or not modalShell or not modalShell.IsOpen() or activeTab ~= "Units" then
		return
	end
	local rowPitch = 104
	local topRow = math.max(0, math.floor(scroll.CanvasPosition.Y / rowPitch))
	if not force and topRow == lastVisibleTopRow then
		return
	end
	lastVisibleTopRow = topRow
	local bottomRow = topRow + 3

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

local function updateTopTabCounts(profile: Types.PlayerProfileData?)
	local unitCount = if profile then countDict(profile.Units) else 0
	local unitMax = if profile then getMaxUnitCapacity(profile) else 150
	local eqCount = if profile then countDict(profile.Equipments) else 0
	if tabHandles.Units then
		tabHandles.Units.SetText(string.format("Units (%d/%d)", unitCount, unitMax))
	end
	if tabHandles.Equipment then
		tabHandles.Equipment.SetText(string.format("Equipment (%d/100)", eqCount))
	end
end

local function refreshUnitsTab(profile: Types.PlayerProfileData?)
	updateTopTabCounts(profile)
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
		if capacityLabel then capacityLabel.Text = "0 / 150" end
		if squadCountLabel then squadCountLabel.Text = "Squad: 0 / 2" end
		refreshInspector(nil)
		return
	end

	local maxCap = getMaxUnitCapacity(profile)
	local totalCount = countDict(profile.Units)
	local maxSquad = getMaxSquadSlots(profile)
	local activeCount = if profile.ActiveSquad then #profile.ActiveSquad else 0

	if capacityLabel then
		capacityLabel.Text = string.format("%d / %d Units", totalCount, maxCap)
	end
	if squadCountLabel then
		squadCountLabel.Text = string.format("Squad: %d / %d", activeCount, maxSquad)
	end

	local squadSet = buildSquadSet(profile)
	local lowerQuery = string.lower(searchQuery)
	local list: { Types.UnitInstance } = {}

	for _, unit in pairs(profile.Units or {}) do
		local def = GameConfig.Units[unit.UnitId]
		local name = if def then def.Name else unit.UnitId
		local passSearch = (lowerQuery == "")
			or (string.find(string.lower(name), lowerQuery, 1, true) ~= nil)
			or (string.find(string.lower(unit.UnitId), lowerQuery, 1, true) ~= nil)
		if passSearch then
			table.insert(list, unit)
		end
	end

	table.sort(list, function(a, b)
		local eqA = if squadSet[a.GUID] then 1 else 0
		local eqB = if squadSet[b.GUID] then 1 else 0
		if eqA ~= eqB then
			return eqA > eqB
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
		local isEquipped = (squadSet[unit.GUID] == true)

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "UnitCard_" .. unit.UnitId
		cardBtn.LayoutOrder = idx
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = false
		cardBtn.BackgroundTransparency = 1
		cardBtn.ZIndex = 48
		cardBtn.Parent = grid

		local slotCard = AnimeTheme.CreateSlotCard(
			cardBtn,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			if isSelected then Color3.new(1, 1, 1) else rSpec.Main,
			48,
			rSpec.Bg
		)

		local portraitHolder = Instance.new("Frame")
		portraitHolder.Position = UDim2.fromOffset(2, 2)
		portraitHolder.Size = UDim2.new(1, -4, 1, -20)
		portraitHolder.ClipsDescendants = true
		portraitHolder.BackgroundTransparency = 1
		portraitHolder.ZIndex = 49
		portraitHolder.Parent = slotCard.Inner

		table.insert(renderedUnitCards, {
			PortraitHolder = portraitHolder,
			UnitId = unit.UnitId,
			RowIndex = math.floor((idx - 1) / 4),
			Attached = false,
		})

		local lvLbl = Instance.new("TextLabel")
		lvLbl.Position = UDim2.fromOffset(5, 3)
		lvLbl.Size = UDim2.fromOffset(44, 14)
		lvLbl.BackgroundTransparency = 1
		lvLbl.Font = Enum.Font.GothamBold
		lvLbl.TextSize = 10
		lvLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		lvLbl.Text = "Lv." .. tostring(unit.Level)
		lvLbl.ZIndex = 53
		lvLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(lvLbl, 1.5)

		local potBadge = Instance.new("TextLabel")
		potBadge.AnchorPoint = Vector2.new(1, 0)
		potBadge.Position = UDim2.new(1, -5, 0, 3)
		potBadge.Size = UDim2.fromOffset(18, 18)
		potBadge.BackgroundTransparency = 1
		potBadge.Font = Enum.Font.FredokaOne
		potBadge.TextSize = 13
		potBadge.TextColor3 = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
		potBadge.Text = tostring(unit.Potential)
		potBadge.ZIndex = 53
		potBadge.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(potBadge, 1.8)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.new(0, 4, 1, -19)
		nameLbl.Size = UDim2.new(1, -8, 0, 16)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextSize = 11
		nameLbl.TextXAlignment = Enum.TextXAlignment.Right
		nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		nameLbl.Text = if def then def.Name else unit.UnitId
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 53
		nameLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(nameLbl, 1.5)

		if isEquipped then
			local eqLbl = Instance.new("TextLabel")
			eqLbl.Position = UDim2.fromOffset(5, 58)
			eqLbl.Size = UDim2.fromOffset(28, 14)
			eqLbl.BackgroundTransparency = 1
			eqLbl.Font = Enum.Font.GothamBold
			eqLbl.TextSize = 9
			eqLbl.TextXAlignment = Enum.TextXAlignment.Left
			eqLbl.TextColor3 = AnimeTheme.Colors.TextGreen
			eqLbl.Text = "EQ"
			eqLbl.ZIndex = 53
			eqLbl.Parent = cardBtn
			AnimeTheme.ApplyTextStroke(eqLbl, 1.4)
		end

		if unit.IsLocked then
			AnimeIcons.CreateImage(cardBtn, "Icon_LockClosed", {
				Name = "LockIconAI",
				Position = UDim2.fromOffset(5, 19),
				Size = UDim2.fromOffset(16, 16),
				DropShadow = true,
				ZIndex = 54,
			})
		end

		cardBtn.MouseButton1Click:Connect(function()
			playSFX("Button")
			UIComponents.SetSelectedUnitGUID(unit.GUID)
			refreshUnitsTab(profile)
		end)
	end

	lastVisibleTopRow = -1
	updateVisibleUnitPortraits(true)
	refreshInspector(profile)
end

-- ============================================================================
-- 4. REFRESH TAB: EQUIPMENT (100 SLOTS + 4 AI GEAR ICONS)
-- ============================================================================
local function refreshEquipmentTab(profile: Types.PlayerProfileData?)
	updateTopTabCounts(profile)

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

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "EquipCard_" .. eq.Slot
		cardBtn.LayoutOrder = idx
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = false
		cardBtn.BackgroundTransparency = 1
		cardBtn.ZIndex = 48
		cardBtn.Parent = grid

		local slotCard = AnimeTheme.CreateSlotCard(
			cardBtn,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			if isSel then Color3.new(1, 1, 1) else rSpec.Main,
			48,
			rSpec.Bg
		)

		local gearArtKey = SLOT_ART_KEYS[eq.Slot] or "Equip_Weapon"
		AnimeIcons.CreateImage(slotCard.Inner, gearArtKey, {
			Name = "GearCardIconAI",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.44),
			Size = UDim2.fromOffset(48, 48),
			DropShadow = true,
			ZIndex = 50,
		})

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
		enhLbl.ZIndex = 53
		enhLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(enhLbl, 1.5)

		local slotLbl = Instance.new("TextLabel")
		slotLbl.Position = UDim2.new(0, 4, 1, -20)
		slotLbl.Size = UDim2.new(1, -8, 0, 16)
		slotLbl.BackgroundTransparency = 1
		slotLbl.Font = Enum.Font.FredokaOne
		slotLbl.TextSize = 11
		slotLbl.TextColor3 = rSpec.Main
		slotLbl.Text = eq.Slot
		slotLbl.ZIndex = 53
		slotLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(slotLbl, 1.4)

		if eq.EquippedByUnitGUID then
			local eqLbl = Instance.new("TextLabel")
			eqLbl.Position = UDim2.fromOffset(5, 4)
			eqLbl.Size = UDim2.fromOffset(26, 14)
			eqLbl.BackgroundTransparency = 1
			eqLbl.Font = Enum.Font.GothamBold
			eqLbl.TextSize = 9
			eqLbl.TextXAlignment = Enum.TextXAlignment.Left
			eqLbl.TextColor3 = AnimeTheme.Colors.TextGreen
			eqLbl.Text = "EQ"
			eqLbl.ZIndex = 53
			eqLbl.Parent = cardBtn
			AnimeTheme.ApplyTextStroke(eqLbl, 1.4)
		end

		if eq.IsLocked then
			AnimeIcons.CreateImage(cardBtn, "Icon_LockClosed", {
				Name = "EquipLockAI",
				Position = UDim2.fromOffset(5, 20),
				Size = UDim2.fromOffset(15, 15),
				DropShadow = true,
				ZIndex = 54,
			})
		end

		cardBtn.MouseButton1Click:Connect(function()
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

	if equipDetailIconImg then
		AnimeIcons.SetImageKey(equipDetailIconImg, SLOT_ART_KEYS[selEq.Slot] or "Equip_Weapon", false)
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

local function setTab(tab: TabMode)
	activeTab = tab
	for key, handle in pairs(tabHandles) do
		handle.SetActive(key == tab)
	end
	if unitsTabContainer then unitsTabContainer.Visible = (tab == "Units") end
	if equipTabContainer then equipTabContainer.Visible = (tab == "Equipment") end
	refreshAll()
end

refreshAll = function()
	local profile = UIComponents.GetProfile()
	updateTopTabCounts(profile)
	if activeTab == "Units" then
		refreshUnitsTab(profile)
	else
		refreshEquipmentTab(profile)
	end
end

-- ============================================================================
-- 5. LIFECYCLE & BUILDER
-- ============================================================================
function UnitsModalUI.Init(controllers: any)
	if isInitialized then
		return
	end
	isInitialized = true
	controllersRef = controllers

	-- Proactive Remote Sync with 3x Retry on Init() so starter Units never show 0/150
	UIComponents.EnsureProfileSyncStarted()
	if UIComponents.GetProfile() == nil then
		task.spawn(function()
			local reqFn = Remotes.GetFunction(Remotes.FunctionNames.RequestProfileSync)
			for _ = 1, 3 do
				if UIComponents.GetProfile() ~= nil then
					break
				end
				local ok, initial = pcall(function()
					return reqFn:InvokeServer()
				end)
				if ok and type(initial) == "table" then
					UIComponents.SetProfile(initial :: Types.PlayerProfileData)
					break
				end
				task.wait(0.35)
			end
		end)
	end

	local shell = UIComponents.CreateModalShell({
		ModalId = "Units",
		Title = "UNITS",
		GlowTheme = "Units",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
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

	-- TopBarSlot: Strictly 2 Pill Tabs (`Units (curr/150)` & `Equipment (curr/100)`) + Search Box w/ Icon_SearchGlass
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 8)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	tabHandles.Units = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Units (0/150)", UDim2.fromOffset(124, 28), AnimeTheme.Colors.Units.Neon, function()
		playSFX("Button")
		setTab("Units")
	end, 1, 56)

	tabHandles.Equipment = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Equipment (0/100)", UDim2.fromOffset(146, 28), AnimeTheme.Colors.Equipment.Neon, function()
		playSFX("Button")
		setTab("Equipment")
	end, 2, 56)

	local searchCard = AnimeTheme.CreateInnerCard(
		shell.TopBarSlot,
		UDim2.fromOffset(192, 28),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.MutedBorder,
		56
	)
	searchCard.LayoutOrder = 3

	AnimeIcons.CreateImage(searchCard, "Icon_SearchGlass", {
		Name = "SearchGlassAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		ZIndex = 58,
	})

	local sb = Instance.new("TextBox")
	sb.Name = "SearchBox"
	sb.Position = UDim2.fromOffset(28, 0)
	sb.Size = UDim2.new(1, -34, 1, 0)
	sb.BackgroundTransparency = 1
	sb.Font = Enum.Font.GothamBold
	sb.TextSize = 12
	sb.TextXAlignment = Enum.TextXAlignment.Left
	sb.TextColor3 = AnimeTheme.Colors.TextPrimary
	sb.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	sb.PlaceholderText = "Search..."
	sb.Text = ""
	sb.ClearTextOnFocus = false
	sb.ZIndex = 58
	sb.Parent = searchCard
	sb:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = sb.Text
		refreshAll()
	end)

	-- ==================== TAB 1: UNITS ====================
	local uCont = Instance.new("Frame")
	uCont.Size = UDim2.fromScale(1, 1)
	uCont.BackgroundTransparency = 1
	uCont.ZIndex = 45
	uCont.Parent = shell.ContentArea
	unitsTabContainer = uCont

	-- Left Column (55%): Grid of Chrome_SlotFrame cards + capacity footer
	local leftCol = AnimeTheme.CreateInnerCard(
		uCont,
		UDim2.new(0.55, -8, 1, -50),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		46
	)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(8, 8)
	scroll.Size = UDim2.new(1, -16, 1, -40)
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
	gridLayout.CellSize = UDim2.fromOffset(88, 96)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 4)
	gridPad.PaddingLeft = UDim.new(0, 4)
	gridPad.PaddingBottom = UDim.new(0, 6)
	gridPad.Parent = scroll

	local capBox = AnimeTheme.CreateInnerCard(
		leftCol,
		UDim2.fromOffset(118, 22),
		UDim2.new(0, 8, 1, -28),
		AnimeTheme.Colors.Divider,
		48
	)
	local capPill = Instance.new("TextLabel")
	capPill.Size = UDim2.fromScale(1, 1)
	capPill.BackgroundTransparency = 1
	capPill.Font = Enum.Font.GothamBold
	capPill.TextSize = 11
	capPill.TextColor3 = AnimeTheme.Colors.TextPrimary
	capPill.Text = "0 / 150 Units"
	capPill.ZIndex = 50
	capPill.Parent = capBox
	capacityLabel = capPill

	local sqBox = AnimeTheme.CreateInnerCard(
		leftCol,
		UDim2.fromOffset(112, 22),
		UDim2.new(1, -8, 1, -28),
		AnimeTheme.Colors.TextGreen,
		48,
		Vector2.new(1, 0)
	)
	local sqPill = Instance.new("TextLabel")
	sqPill.Size = UDim2.fromScale(1, 1)
	sqPill.BackgroundTransparency = 1
	sqPill.Font = Enum.Font.GothamBold
	sqPill.TextSize = 11
	sqPill.TextColor3 = AnimeTheme.Colors.TextGreen
	sqPill.Text = "Squad: 0 / 2"
	sqPill.ZIndex = 50
	sqPill.Parent = sqBox
	squadCountLabel = sqPill

	-- Right Column (45%): Unit Inspector (Pedestal + 4 Gear AI Slots + EXP Bar + 3 Stat Boxes)
	local rightCol = AnimeTheme.CreateInnerCard(
		uCont,
		UDim2.new(0.45, -6, 1, -50),
		UDim2.new(0.55, 6, 0, 0),
		AnimeTheme.Colors.Units.Neon,
		46
	)

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.fromScale(1, 1)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Font = Enum.Font.FredokaOne
	emptyLbl.TextSize = 16
	emptyLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	emptyLbl.Text = "Summon a Unit to inspect!"
	emptyLbl.ZIndex = 48
	emptyLbl.Parent = rightCol
	inspectorEmptyLabel = emptyLbl

	local body = Instance.new("Frame")
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.Visible = false
	body.ZIndex = 47
	body.Parent = rightCol
	inspectorBody = body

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
	nameLbl.ZIndex = 49
	nameLbl.Parent = body
	AnimeTheme.ApplyTextStroke(nameLbl, 1.8)
	inspectorNameLabel = nameLbl

	local rarBox = AnimeTheme.CreateInnerCard(
		body,
		UDim2.fromOffset(72, 20),
		UDim2.new(1, -68, 0, 9),
		AnimeTheme.Colors.MutedBorder,
		48,
		Vector2.new(1, 0)
	)
	local rarPill = Instance.new("TextLabel")
	rarPill.Size = UDim2.fromScale(1, 1)
	rarPill.BackgroundTransparency = 1
	rarPill.Font = Enum.Font.GothamBold
	rarPill.TextSize = 10
	rarPill.Text = "COMMON"
	rarPill.ZIndex = 50
	rarPill.Parent = rarBox
	inspectorRarityPill = rarPill

	local potBox = AnimeTheme.CreateInnerCard(
		body,
		UDim2.fromOffset(52, 20),
		UDim2.new(1, -10, 0, 9),
		AnimeTheme.Colors.Units.Neon,
		48,
		Vector2.new(1, 0)
	)
	local potPill = Instance.new("TextLabel")
	potPill.Size = UDim2.fromScale(1, 1)
	potPill.BackgroundTransparency = 1
	potPill.Font = Enum.Font.FredokaOne
	potPill.TextSize = 11
	potPill.Text = "POT: S"
	potPill.ZIndex = 50
	potPill.Parent = potBox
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
	subLbl.ZIndex = 49
	subLbl.Parent = body
	inspectorSubLabel = subLbl

	-- Center Stage + AI Chrome_UnitPedestal + 3D R15 Viewport
	local stageHalo = AnimeTheme.CreateInnerCard(
		body,
		UDim2.new(0.56, 0, 0, 174),
		UDim2.new(0.5, 0, 0, 52),
		AnimeTheme.Colors.Units.Dark,
		47,
		Vector2.new(0.5, 0)
	)

	AnimeIcons.CreateImage(stageHalo, "Chrome_UnitPedestal", {
		Name = "UnitPedestalAI",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.fromOffset(170, 58),
		ZIndex = 48,
	})

	local rigHolder = Instance.new("Frame")
	rigHolder.Position = UDim2.fromOffset(0, 0)
	rigHolder.Size = UDim2.new(1, 0, 1, -18)
	rigHolder.BackgroundTransparency = 1
	rigHolder.ZIndex = 49
	rigHolder.Parent = stageHalo
	inspectorRigHolder = rigHolder

	-- 4 Flanking Chrome_SlotFrame Equipment Slots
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
		gBtn.Size = UDim2.fromOffset(50, 50)
		gBtn.BackgroundTransparency = 1
		gBtn.AutoButtonColor = false
		gBtn.Text = ""
		gBtn.ZIndex = 49
		gBtn.Parent = body

		local sCard = AnimeTheme.CreateSlotCard(
			gBtn,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			AnimeTheme.Colors.MutedBorder,
			49,
			AnimeTheme.Colors.SlotBg
		)

		local iconImg = AnimeIcons.CreateImage(sCard.Inner, SLOT_ART_KEYS[sCfg.Slot], {
			Name = "GearSlotIconAI",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.44),
			Size = UDim2.fromOffset(28, 28),
			DropShadow = true,
			ZIndex = 51,
		})

		local tLbl = Instance.new("TextLabel")
		tLbl.AnchorPoint = Vector2.new(0.5, 1)
		tLbl.Position = UDim2.new(0.5, 0, 1, -2)
		tLbl.Size = UDim2.fromOffset(46, 12)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.GothamBold
		tLbl.TextSize = 8
		tLbl.TextColor3 = AnimeTheme.Colors.TextMuted
		tLbl.Text = SLOT_SHORT_TAGS[sCfg.Slot]
		tLbl.ZIndex = 53
		tLbl.Parent = gBtn

		local eLbl = Instance.new("TextLabel")
		eLbl.AnchorPoint = Vector2.new(1, 0)
		eLbl.Position = UDim2.new(1, -3, 0, 2)
		eLbl.Size = UDim2.fromOffset(22, 12)
		eLbl.BackgroundTransparency = 1
		eLbl.Font = Enum.Font.FredokaOne
		eLbl.TextSize = 9
		eLbl.TextXAlignment = Enum.TextXAlignment.Right
		eLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		eLbl.Text = "+"
		eLbl.ZIndex = 53
		eLbl.Parent = gBtn

		gearSlotRefs[sCfg.Slot] = {
			Slot = sCfg.Slot,
			SlotCard = sCard,
			Button = gBtn,
			IconImage = iconImg,
			TagLabel = tLbl,
			EnhLabel = eLbl,
		}

		gBtn.MouseButton1Click:Connect(function()
			playSFX("Button")
			equipFilter = sCfg.Slot :: EquipFilterMode
			setTab("Equipment")
		end)
	end

	-- EXP Bar (Chrome_ProgressTrack + Chrome_ProgressFill)
	local expL = Instance.new("TextLabel")
	expL.Position = UDim2.fromOffset(12, 232)
	expL.Size = UDim2.new(0.5, -12, 0, 15)
	expL.BackgroundTransparency = 1
	expL.Font = Enum.Font.FredokaOne
	expL.TextSize = 12
	expL.TextXAlignment = Enum.TextXAlignment.Left
	expL.TextColor3 = AnimeTheme.Colors.TextPrimary
	expL.Text = "Lv. 1 / 50"
	expL.ZIndex = 49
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
	expR.ZIndex = 49
	expR.Parent = body
	expRightLabel = expR

	expProgBar = AnimeTheme.CreateProgressBar(
		body,
		UDim2.fromOffset(12, 249),
		UDim2.new(1, -24, 0, 12),
		AnimeTheme.Colors.Units.Neon,
		49
	)

	-- 3 Horizontal Boxed Stat Cards with AI Icons (Stat_DMG, Stat_HP, Stat_SPD)
	dmgStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.fromOffset(12, 265), UDim2.new(0.31, -4, 0, 48), "DMG", "Stat_DMG", AnimeTheme.Colors.StatDMG, 49)
	hpStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.new(0.345, 0, 0, 265), UDim2.new(0.31, -4, 0, 48), "HP", "Stat_HP", AnimeTheme.Colors.StatHP, 49)
	spdStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.new(0.69, 0, 0, 265), UDim2.new(0.31, -10, 0, 48), "SPD", "Stat_SPD", AnimeTheme.Colors.StatSPD, 49)

	local stBox = AnimeTheme.CreateInnerCard(
		body,
		UDim2.new(1, -24, 0, 22),
		UDim2.fromOffset(12, 319),
		AnimeTheme.Colors.Divider,
		49
	)
	local stLbl = Instance.new("TextLabel")
	stLbl.Size = UDim2.fromScale(1, 1)
	stLbl.BackgroundTransparency = 1
	stLbl.Font = Enum.Font.GothamBold
	stLbl.TextSize = 11
	stLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	stLbl.Text = "[IN BAG] | Evo Stage"
	stLbl.ZIndex = 51
	stLbl.Parent = stBox
	inspectorStatusLabel = stLbl

	-- Bottom 5 Chrome_BtnJuicy Action Buttons (Lock, Feed EXP, Evolve, Unequip, Equip)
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
		equipFilterTabs[m] = AnimeTheme.CreatePillTab(eqFilterBar, m .. " (0)", UDim2.fromOffset(118, 28), AnimeTheme.Colors.Equipment.Neon, function()
			playSFX("Button")
			equipFilter = m
			refreshEquipmentTab(UIComponents.GetProfile())
		end, idx, 48)
	end

	local eqLeft = AnimeTheme.CreateInnerCard(
		eCont,
		UDim2.new(0.62, -6, 1, -38),
		UDim2.fromOffset(0, 38),
		AnimeTheme.Colors.Divider,
		46
	)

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

	local eqRight = AnimeTheme.CreateInnerCard(
		eCont,
		UDim2.new(0.38, -6, 1, -38),
		UDim2.new(0.62, 6, 0, 38),
		AnimeTheme.Colors.Equipment.Neon,
		46
	)

	local detIconSlot = AnimeTheme.CreateSlotCard(
		eqRight,
		UDim2.fromOffset(64, 64),
		UDim2.fromOffset(16, 16),
		AnimeTheme.Colors.Equipment.Neon,
		48,
		AnimeTheme.Colors.SlotBg
	)
	equipDetailIconImg = AnimeIcons.CreateImage(detIconSlot.Inner, "Equip_Weapon", {
		Name = "EquipDetailIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.84, 0.84),
		DropShadow = true,
		ZIndex = 50,
	})

	equipDetailName = Instance.new("TextLabel")
	equipDetailName.Position = UDim2.fromOffset(90, 16)
	equipDetailName.Size = UDim2.new(1, -102, 0, 32)
	equipDetailName.BackgroundTransparency = 1
	equipDetailName.Font = Enum.Font.FredokaOne
	equipDetailName.TextSize = 17
	equipDetailName.TextWrapped = true
	equipDetailName.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailName.TextColor3 = AnimeTheme.Colors.TextPrimary
	equipDetailName.Text = "Select Equipment"
	equipDetailName.ZIndex = 49
	equipDetailName.Parent = eqRight
	AnimeTheme.ApplyTextStroke(equipDetailName, 1.8)

	equipDetailRarity = Instance.new("TextLabel")
	equipDetailRarity.Position = UDim2.fromOffset(90, 52)
	equipDetailRarity.Size = UDim2.new(1, -102, 0, 20)
	equipDetailRarity.BackgroundTransparency = 1
	equipDetailRarity.Font = Enum.Font.GothamBold
	equipDetailRarity.TextSize = 12
	equipDetailRarity.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailRarity.TextColor3 = AnimeTheme.Colors.Equipment.Neon
	equipDetailRarity.Text = "--"
	equipDetailRarity.ZIndex = 49
	equipDetailRarity.Parent = eqRight

	local statBox = AnimeTheme.CreateInnerCard(
		eqRight,
		UDim2.new(1, -32, 0, 40),
		UDim2.fromOffset(16, 92),
		AnimeTheme.Colors.TextGreen,
		48
	)
	equipDetailStat = Instance.new("TextLabel")
	equipDetailStat.Size = UDim2.fromScale(1, 1)
	equipDetailStat.BackgroundTransparency = 1
	equipDetailStat.Font = Enum.Font.FredokaOne
	equipDetailStat.TextSize = 18
	equipDetailStat.TextColor3 = AnimeTheme.Colors.TextGreen
	equipDetailStat.Text = "--"
	equipDetailStat.ZIndex = 50
	equipDetailStat.Parent = statBox

	equipDetailBonus = Instance.new("TextLabel")
	equipDetailBonus.Position = UDim2.fromOffset(16, 142)
	equipDetailBonus.Size = UDim2.new(1, -32, 0, 42)
	equipDetailBonus.BackgroundTransparency = 1
	equipDetailBonus.Font = Enum.Font.Gotham
	equipDetailBonus.TextSize = 12
	equipDetailBonus.TextWrapped = true
	equipDetailBonus.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailBonus.TextYAlignment = Enum.TextYAlignment.Top
	equipDetailBonus.TextColor3 = AnimeTheme.Colors.TextSecondary
	equipDetailBonus.Text = ""
	equipDetailBonus.ZIndex = 49
	equipDetailBonus.Parent = eqRight

	equipDetailOwner = Instance.new("TextLabel")
	equipDetailOwner.Position = UDim2.fromOffset(16, 188)
	equipDetailOwner.Size = UDim2.new(1, -32, 0, 22)
	equipDetailOwner.BackgroundTransparency = 1
	equipDetailOwner.Font = Enum.Font.GothamBold
	equipDetailOwner.TextSize = 12
	equipDetailOwner.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailOwner.TextColor3 = AnimeTheme.Colors.TextGold
	equipDetailOwner.Text = ""
	equipDetailOwner.ZIndex = 49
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
