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
	GUID: string,
	UnitId: string,
	CardButton: TextButton,
	SlotCard: AnimeTheme.SlotCardHandle,
	NormalBorderColor: Color3,
	NormalBgColor: Color3,
	PortraitHolder: Frame,
	LVLabel: TextLabel,
	PotBadge: TextLabel,
	EQLabel: TextLabel,
	LockIcon: ImageLabel,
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
local lastScrollY = -9999
local lastUnitsGridKey: string = ""
local lastEquipGridKey: string = ""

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

-- Bottom 5 Juicy Action Buttons & Squad Footer Buttons
local lockBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local feedBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local evolveBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local unequipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local equipBestBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local unequipAllBtnHandle: AnimeTheme.JuicyBtnHandle? = nil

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
	return baseCap + (ach.ExtraUnitBagSlots or 0)
end

local function getMaxSquadSlots(profile: Types.PlayerProfileData): number
	local base = GameConfig.ServerLimits.DefaultSquadSlots or 2
	local extra = 0
	if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_ExtraSquadSlots == true then
		extra += (GameConfig.ServerLimits.GamepassExtraSquadSlots or 2)
	end
	local ach = StatCalculator.GetAchievementBonuses(profile)
	extra += (ach.ExtraSquadSlots or 0)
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

	local card = Instance.new("Frame")
	card.Name = "FeedCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(560, 450)
	card.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.ZIndex = 92
	card.Parent = overlay
	AnimeTheme.AddCorner(card, UDim.new(0.03, 0))
	AnimeTheme.AddGradient(card, AnimeTheme.Colors.DeepSlate, AnimeTheme.Colors.ShellBg, 90)
	AnimeTheme.AddNeonStroke(card, AnimeTheme.Colors.Units.Light, AnimeTheme.Colors.Units.Dark, 2.4)

	local closeBtn = UIComponents.CreateCloseButton(card, function()
		if overlay.Parent then
			overlay:Destroy()
		end
		activeFeedPopup = nil
	end)
	closeBtn.ZIndex = 98

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(22, 16)
	titleLbl.Size = UDim2.new(1, -72, 0, 22)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 17
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextGold
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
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
		UDim2.fromOffset(16, 48),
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
		UDim2.new(1, -32, 1, -200),
		UDim2.fromOffset(16, 100),
		AnimeTheme.Colors.Divider,
		94
	)

	local fodderScroll = Instance.new("ScrollingFrame")
	fodderScroll.Position = UDim2.fromOffset(4, 4)
	fodderScroll.Size = UDim2.new(1, -8, 1, -8)
	fodderScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	fodderScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	fodderScroll.ZIndex = 95
	fodderScroll.Parent = fodderHost
	AnimeTheme.StyleScrollingFrame(fodderScroll)

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(92, 100)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = fodderScroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 8)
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
		fName.TextSize = 11
		fName.TextColor3 = AnimeTheme.Colors.TextPrimary
		fName.Text = if fDef then fDef.Name else fUnit.UnitId
		fName.TextTruncate = Enum.TextTruncate.AtEnd
		fName.ZIndex = 99
		fName.Parent = fBtn
		AnimeTheme.ApplyTextConstraint(fName, 8, 11)
		AnimeTheme.ApplyTextStroke(fName, 1.2)

		AnimeTheme.AttachCardHover(fBtn, fSlot.Root:FindFirstChildOfClass("UIStroke"), fSlot.Inner, 1.02)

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
		SparkOnClick = true,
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
			local isEvo = def ~= nil and def.IsEvolvedForm == true
			local okRig, errRig = pcall(PortraitAndIconRenderer.AttachFullBodyInspectorRig, inspectorRigHolder, unit.UnitId, isEvo, unit.Potential)
			if not okRig then
				warn("[UnitsModalUI] Failed inspector rig:", unit.UnitId, errRig)
			end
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
		AnimeTheme.AttachBreathingCTA(evolveBtnHandle.Button, canEvolve)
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
	if scroll.AbsoluteSize.Y <= 1 then
		return
	end
	local curY = scroll.CanvasPosition.Y
	if not force and math.abs(curY - lastScrollY) < 12 then
		return
	end
	lastScrollY = curY

	local viewTop = scroll.AbsolutePosition.Y - scroll.AbsoluteSize.Y * 0.12
	local viewBottom = scroll.AbsolutePosition.Y + scroll.AbsoluteSize.Y * 1.12

	for _, entry in ipairs(renderedUnitCards) do
		local holder = entry.PortraitHolder
		if holder.Parent then
			local cardTop = holder.AbsolutePosition.Y
			local cardBottom = cardTop + holder.AbsoluteSize.Y
			local inWindow = (cardBottom >= viewTop) and (cardTop <= viewBottom)
			if inWindow then
				if not entry.Attached then
					entry.Attached = true
					local okPort, errPort = pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, holder, entry.UnitId, false)
					if not okPort then
						warn("[UnitsModalUI] Failed bust portrait:", entry.UnitId, errPort)
					end
				end
			elseif entry.Attached then
				entry.Attached = false
				clearViewportChildren(holder)
			end
		elseif entry.Attached then
			entry.Attached = false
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

local function updateUnitCardSelectionVisuals(selectedGuid: string?)
	for _, entry in ipairs(renderedUnitCards) do
		local isSelected = (selectedGuid ~= nil and entry.GUID == selectedGuid)
		entry.SlotCard.SetRarityColor(
			if isSelected then Color3.new(1, 1, 1) else entry.NormalBorderColor,
			entry.NormalBgColor
		)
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

	if not profile then
		table.clear(renderedUnitCards)
		lastScrollY = -9999
		lastUnitsGridKey = ""
		clearChildren(grid)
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
		capacityLabel.Text = string.format("%d / %d", totalCount, maxCap)
	end
	if squadCountLabel then
		squadCountLabel.Text = string.format("Squad: %d / %d", activeCount, maxSquad)
	end

	if equipBestBtnHandle then
		equipBestBtnHandle.SetEnabled(totalCount > 0)
	end
	if unequipAllBtnHandle then
		unequipAllBtnHandle.SetEnabled(activeCount > 0)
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

	-- Structural membership key ONLY (GUID -> UnitId set + search filter + bag cap).
	-- State mutations (Lock, Equip, Unequip, Feed EXP, Equip Best, Unequip All) patch existing cards in-place!
	local sortedStructPairs: { string } = {}
	for _, u in ipairs(list) do
		table.insert(sortedStructPairs, u.GUID .. ":" .. u.UnitId)
	end
	table.sort(sortedStructPairs)
	local structKey = tostring(maxCap) .. "|" .. lowerQuery .. "|" .. table.concat(sortedStructPairs, ";")

	local savedPos = grid.CanvasPosition

	if lastUnitsGridKey == structKey and #renderedUnitCards == #list then
		local cardByGuid: { [string]: RenderedUnitCardEntry } = {}
		local allFound = true
		for _, entry in ipairs(renderedUnitCards) do
			if entry.CardButton.Parent == grid then
				cardByGuid[entry.GUID] = entry
			else
				allFound = false
				break
			end
		end
		if allFound then
			for _, u in ipairs(list) do
				if not cardByGuid[u.GUID] or cardByGuid[u.GUID].UnitId ~= u.UnitId then
					allFound = false
					break
				end
			end
		end

		if allFound then
			local reordered: { RenderedUnitCardEntry } = table.create(#list)
			for idx, unit in ipairs(list) do
				local entry = cardByGuid[unit.GUID]
				entry.CardButton.LayoutOrder = idx
				entry.RowIndex = math.floor((idx - 1) / 4)
				entry.LVLabel.Text = "Lv." .. tostring(unit.Level)
				entry.PotBadge.Text = tostring(unit.Potential)
				entry.PotBadge.TextColor3 = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
				entry.EQLabel.Visible = (squadSet[unit.GUID] == true)
				entry.LockIcon.Visible = (unit.IsLocked == true)
				table.insert(reordered, entry)
			end
			renderedUnitCards = reordered
			grid.CanvasPosition = savedPos
			updateUnitCardSelectionVisuals(selectedGuid)
			refreshInspector(profile)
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
	clearChildren(grid)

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
		portraitHolder.Size = UDim2.new(1, -4, 1, -24)
		portraitHolder.ClipsDescendants = true
		portraitHolder.BackgroundTransparency = 1
		portraitHolder.ZIndex = 49
		portraitHolder.Parent = slotCard.Inner

		local lvLbl = Instance.new("TextLabel")
		lvLbl.Position = UDim2.fromOffset(6, 4)
		lvLbl.Size = UDim2.fromOffset(52, 16)
		lvLbl.BackgroundTransparency = 1
		lvLbl.Font = Enum.Font.GothamBold
		lvLbl.TextSize = 12
		lvLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		lvLbl.Text = "Lv." .. tostring(unit.Level)
		lvLbl.ZIndex = 53
		lvLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(lvLbl, 1.6)

		local potBadge = Instance.new("TextLabel")
		potBadge.AnchorPoint = Vector2.new(1, 0)
		potBadge.Position = UDim2.new(1, -6, 0, 3)
		potBadge.Size = UDim2.fromOffset(22, 22)
		potBadge.BackgroundTransparency = 1
		potBadge.Font = Enum.Font.FredokaOne
		potBadge.TextSize = 15
		potBadge.TextColor3 = AnimeTheme.Colors.Potential[unit.Potential] or AnimeTheme.Colors.TextGold
		potBadge.Text = tostring(unit.Potential)
		potBadge.ZIndex = 53
		potBadge.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(potBadge, 1.9)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.new(0, 5, 1, -22)
		nameLbl.Size = UDim2.new(1, -10, 0, 19)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextSize = 13
		nameLbl.TextXAlignment = Enum.TextXAlignment.Right
		nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		nameLbl.Text = if def then def.Name else unit.UnitId
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 53
		nameLbl.Parent = cardBtn
		AnimeTheme.ApplyTextConstraint(nameLbl, 9, 13)
		AnimeTheme.ApplyTextStroke(nameLbl, 1.6)

		local eqLbl = Instance.new("TextLabel")
		eqLbl.Name = "EquippedBadge"
		eqLbl.AnchorPoint = Vector2.new(0, 1)
		eqLbl.Position = UDim2.new(0, 6, 1, -24)
		eqLbl.Size = UDim2.fromOffset(32, 15)
		eqLbl.BackgroundTransparency = 1
		eqLbl.Font = Enum.Font.GothamBold
		eqLbl.TextSize = 11
		eqLbl.TextXAlignment = Enum.TextXAlignment.Left
		eqLbl.TextColor3 = AnimeTheme.Colors.TextGreen
		eqLbl.Text = "EQ"
		eqLbl.Visible = isEquipped
		eqLbl.ZIndex = 53
		eqLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(eqLbl, 1.5)

		local lockImg = AnimeIcons.CreateImage(cardBtn, "Icon_LockClosed", {
			Name = "LockIconAI",
			Position = UDim2.fromOffset(6, 22),
			Size = UDim2.fromOffset(18, 18),
			DropShadow = false,
			ZIndex = 54,
		})
		lockImg.Visible = (unit.IsLocked == true)

		AnimeTheme.AttachCardHover(cardBtn, slotCard.Root:FindFirstChildOfClass("UIStroke"), slotCard.Inner, 1.02)

		table.insert(renderedUnitCards, {
			GUID = unit.GUID,
			UnitId = unit.UnitId,
			CardButton = cardBtn,
			SlotCard = slotCard,
			NormalBorderColor = rSpec.Main,
			NormalBgColor = rSpec.Bg,
			PortraitHolder = portraitHolder,
			LVLabel = lvLbl,
			PotBadge = potBadge,
			EQLabel = eqLbl,
			LockIcon = lockImg,
			RowIndex = math.floor((idx - 1) / 4),
			Attached = false,
		})

		cardBtn.MouseButton1Click:Connect(function()
			playSFX("Button")
			UIComponents.SetSelectedUnitGUID(unit.GUID)
			updateUnitCardSelectionVisuals(unit.GUID)
			refreshInspector(UIComponents.GetProfile() or profile)
		end)
	end

	grid.CanvasPosition = savedPos
	lastScrollY = -9999
	updateVisibleUnitPortraits(true)
	task.defer(function()
		updateVisibleUnitPortraits(true)
	end)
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
	if not grid or not modalShell or not modalShell.IsOpen() then
		return
	end

	if not profile or not profile.Equipments then
		lastEquipGridKey = ""
		clearChildren(grid)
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

	local eqSigParts: { string } = { equipFilter, lowerQuery, selectedEquipGUID or "" }
	for _, eq in ipairs(eqList) do
		table.insert(
			eqSigParts,
			string.format(
				"%s:%s:%s:%d:%s:%s",
				eq.GUID,
				eq.Slot,
				eq.Rarity,
				eq.EnhanceLevel,
				if eq.IsLocked then "L" else "U",
				eq.EquippedByUnitGUID or ""
			)
		)
	end
	local eqGridKey = table.concat(eqSigParts, "|")
	if lastEquipGridKey == eqGridKey and (#grid:GetChildren() > 2 or #eqList == 0) then
		return
	end
	lastEquipGridKey = eqGridKey

	local savedEqPos = grid.CanvasPosition
	clearChildren(grid)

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
		local gearIcon = AnimeIcons.CreateImage(slotCard.Inner, gearArtKey, {
			Name = "GearCardIconAI",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.44),
			Size = UDim2.fromOffset(56, 56),
			DropShadow = true,
			ZIndex = 50,
		})
		AnimeTheme.AttachCardHover(cardBtn, slotCard.Root:FindFirstChildOfClass("UIStroke"), gearIcon, 1.02)

		local enhLbl = Instance.new("TextLabel")
		enhLbl.AnchorPoint = Vector2.new(1, 0)
		enhLbl.Position = UDim2.new(1, -6, 0, 4)
		enhLbl.Size = UDim2.fromOffset(40, 18)
		enhLbl.BackgroundTransparency = 1
		enhLbl.Font = Enum.Font.FredokaOne
		enhLbl.TextSize = 14
		enhLbl.TextXAlignment = Enum.TextXAlignment.Right
		enhLbl.TextColor3 = AnimeTheme.Colors.TextGold
		enhLbl.Text = "+" .. tostring(eq.EnhanceLevel)
		enhLbl.ZIndex = 53
		enhLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(enhLbl, 1.6)

		local slotLbl = Instance.new("TextLabel")
		slotLbl.Position = UDim2.new(0, 5, 1, -22)
		slotLbl.Size = UDim2.new(1, -10, 0, 18)
		slotLbl.BackgroundTransparency = 1
		slotLbl.Font = Enum.Font.FredokaOne
		slotLbl.TextSize = 13
		slotLbl.TextColor3 = rSpec.Main
		slotLbl.Text = eq.Slot
		slotLbl.ZIndex = 53
		slotLbl.Parent = cardBtn
		AnimeTheme.ApplyTextStroke(slotLbl, 1.5)

		if eq.EquippedByUnitGUID then
			local eqLbl = Instance.new("TextLabel")
			eqLbl.Position = UDim2.fromOffset(6, 4)
			eqLbl.Size = UDim2.fromOffset(30, 15)
			eqLbl.BackgroundTransparency = 1
			eqLbl.Font = Enum.Font.GothamBold
			eqLbl.TextSize = 11
			eqLbl.TextXAlignment = Enum.TextXAlignment.Left
			eqLbl.TextColor3 = AnimeTheme.Colors.TextGreen
			eqLbl.Text = "EQ"
			eqLbl.ZIndex = 53
			eqLbl.Parent = cardBtn
			AnimeTheme.ApplyTextStroke(eqLbl, 1.5)
		end

		if eq.IsLocked then
			AnimeIcons.CreateImage(cardBtn, "Icon_LockClosed", {
				Name = "EquipLockAI",
				Position = UDim2.fromOffset(6, 22),
				Size = UDim2.fromOffset(17, 17),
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
	grid.CanvasPosition = savedEqPos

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
		Size = UDim2.fromOffset(1040, 610),
		OnOpened = function(context: any?)
			if context == "Equipment" then
				setTab("Equipment")
			elseif context == "Units" then
				setTab("Units")
			else
				refreshAll()
			end
			task.defer(function()
				updateVisibleUnitPortraits(true)
			end)
		end,
		OnClosed = function()
			table.clear(renderedUnitCards)
			lastScrollY = -9999
			lastUnitsGridKey = ""
			lastEquipGridKey = ""
			if unitsScroll then
				clearChildren(unitsScroll)
			end
			if equipGridScroll then
				clearChildren(equipGridScroll)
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
	topLayout.Padding = UDim.new(0, 10)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	tabHandles.Units = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Units (0/150)", UDim2.fromOffset(156, 30), AnimeTheme.Colors.Units.Neon, function()
		playSFX("Button")
		setTab("Units")
	end, 1, 56)

	tabHandles.Equipment = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Equipment (0/100)", UDim2.fromOffset(178, 30), AnimeTheme.Colors.Equipment.Neon, function()
		playSFX("Button")
		setTab("Equipment")
	end, 2, 56)

	local searchCard = AnimeTheme.CreateInnerCard(
		shell.TopBarSlot,
		UDim2.new(1, -356, 0, 30),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.MutedBorder,
		56
	)
	searchCard.LayoutOrder = 3

	AnimeIcons.CreateImage(searchCard, "Icon_SearchGlass", {
		Name = "SearchGlassAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 58,
	})

	local sb = Instance.new("TextBox")
	sb.Name = "SearchBox"
	sb.Position = UDim2.fromOffset(34, 0)
	sb.Size = UDim2.new(1, -42, 1, 0)
	sb.BackgroundTransparency = 1
	sb.Font = Enum.Font.GothamBold
	sb.TextSize = 14
	sb.TextXAlignment = Enum.TextXAlignment.Left
	sb.TextColor3 = AnimeTheme.Colors.TextPrimary
	sb.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	sb.PlaceholderText = "Search units or gear..."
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
		UDim2.new(0.55, -8, 1, -58),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		46
	)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(8, 8)
	scroll.Size = UDim2.new(1, -16, 1, -54)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 47
	scroll.Parent = leftCol
	AnimeTheme.StyleScrollingFrame(scroll)
	unitsScroll = scroll
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		updateVisibleUnitPortraits(false)
	end)
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		updateVisibleUnitPortraits(true)
	end)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(116, 126)
	gridLayout.CellPadding = UDim2.fromOffset(12, 12)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 8)
	gridPad.PaddingLeft = UDim.new(0, 10)
	gridPad.PaddingRight = UDim.new(0, 10)
	gridPad.PaddingBottom = UDim.new(0, 8)
	gridPad.Parent = scroll

	local footerBar = Instance.new("Frame")
	footerBar.Name = "UnitsFooterBar"
	footerBar.Position = UDim2.new(0, 8, 1, -42)
	footerBar.Size = UDim2.new(1, -16, 0, 36)
	footerBar.BackgroundTransparency = 1
	footerBar.ZIndex = 48
	footerBar.Parent = leftCol

	local footerLayout = Instance.new("UIListLayout")
	footerLayout.FillDirection = Enum.FillDirection.Horizontal
	footerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	footerLayout.Padding = UDim.new(0, 6)
	footerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	footerLayout.Parent = footerBar

	local capBox = AnimeTheme.CreateInnerCard(
		footerBar,
		UDim2.new(0.22, -5, 1, 0),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		48
	)
	capBox.LayoutOrder = 1
	local capChrome = capBox:FindFirstChild("ChromeFrame")
	if capChrome and capChrome:IsA("ImageLabel") then
		capChrome.SliceScale = 0.22
	end
	local capPill = Instance.new("TextLabel")
	capPill.Position = UDim2.fromOffset(4, 0)
	capPill.Size = UDim2.new(1, -8, 1, 0)
	capPill.BackgroundTransparency = 1
	capPill.Font = Enum.Font.GothamBold
	capPill.TextSize = 14
	capPill.TextScaled = true
	capPill.TextColor3 = AnimeTheme.Colors.TextPrimary
	capPill.Text = "0 / 150"
	capPill.ZIndex = 50
	capPill.Parent = capBox
	local capConstraint = Instance.new("UITextSizeConstraint")
	capConstraint.MinTextSize = 9
	capConstraint.MaxTextSize = 14
	capConstraint.Parent = capPill
	capacityLabel = capPill

	local ebHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = footerBar,
		Name = "EquipBestBtn",
		LayoutOrder = 2,
		Size = UDim2.new(0.28, -5, 1, 0),
		Text = "Equip Best",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 49,
		OnClick = function()
			invokeInventory({ Action = "EquipBestUnits" })
		end,
	})
	ebHandle.Label.TextScaled = true
	local ebConstraint = Instance.new("UITextSizeConstraint")
	ebConstraint.MinTextSize = 9
	ebConstraint.MaxTextSize = 14
	ebConstraint.Parent = ebHandle.Label
	equipBestBtnHandle = ebHandle

	local uaHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = footerBar,
		Name = "UnequipAllBtn",
		LayoutOrder = 3,
		Size = UDim2.new(0.28, -5, 1, 0),
		Text = "Unequip All",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionRed.Light,
		DarkColor = AnimeTheme.Colors.ActionRed.Dark,
		ZIndex = 49,
		OnClick = function()
			invokeInventory({ Action = "UnequipAllUnits" })
		end,
	})
	uaHandle.Label.TextScaled = true
	local uaConstraint = Instance.new("UITextSizeConstraint")
	uaConstraint.MinTextSize = 9
	uaConstraint.MaxTextSize = 14
	uaConstraint.Parent = uaHandle.Label
	unequipAllBtnHandle = uaHandle

	local sqBox = AnimeTheme.CreateInnerCard(
		footerBar,
		UDim2.new(0.22, -3, 1, 0),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.TextGreen,
		48
	)
	sqBox.LayoutOrder = 4
	local sqChrome = sqBox:FindFirstChild("ChromeFrame")
	if sqChrome and sqChrome:IsA("ImageLabel") then
		sqChrome.SliceScale = 0.22
	end
	local sqPill = Instance.new("TextLabel")
	sqPill.Position = UDim2.fromOffset(4, 0)
	sqPill.Size = UDim2.new(1, -8, 1, 0)
	sqPill.BackgroundTransparency = 1
	sqPill.Font = Enum.Font.GothamBold
	sqPill.TextSize = 14
	sqPill.TextScaled = true
	sqPill.TextColor3 = AnimeTheme.Colors.TextGreen
	sqPill.Text = "Squad: 0 / 2"
	sqPill.ZIndex = 50
	sqPill.Parent = sqBox
	local sqConstraint = Instance.new("UITextSizeConstraint")
	sqConstraint.MinTextSize = 9
	sqConstraint.MaxTextSize = 14
	sqConstraint.Parent = sqPill
	squadCountLabel = sqPill

	-- Right Column (45%): Unit Inspector (Pedestal + 4 Gear AI Slots + EXP Bar + 3 Stat Boxes)
	local rightCol = AnimeTheme.CreateInnerCard(
		uCont,
		UDim2.new(0.45, -6, 1, -58),
		UDim2.new(0.55, 6, 0, 0),
		AnimeTheme.Colors.Units.Neon,
		46
	)

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.fromScale(1, 1)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Font = Enum.Font.FredokaOne
	emptyLbl.TextSize = 20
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
	nameLbl.Position = UDim2.fromOffset(14, 10)
	nameLbl.Size = UDim2.new(1, -194, 0, 28)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.FredokaOne
	nameLbl.TextSize = 22
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	nameLbl.Text = "Unit"
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.ZIndex = 49
	nameLbl.Parent = body
	AnimeTheme.ApplyTextConstraint(nameLbl, 14, 22)
	AnimeTheme.ApplyTextStroke(nameLbl, 1.9)
	inspectorNameLabel = nameLbl

	local rarBox = AnimeTheme.CreateInnerCard(
		body,
		UDim2.fromOffset(90, 26),
		UDim2.new(1, -86, 0, 11),
		AnimeTheme.Colors.MutedBorder,
		48,
		Vector2.new(1, 0)
	)
	local rarPill = Instance.new("TextLabel")
	rarPill.Size = UDim2.new(1, -8, 1, 0)
	rarPill.Position = UDim2.fromOffset(4, 0)
	rarPill.BackgroundTransparency = 1
	rarPill.Font = Enum.Font.GothamBold
	rarPill.TextSize = 12
	rarPill.Text = "COMMON"
	rarPill.ZIndex = 50
	rarPill.Parent = rarBox
	AnimeTheme.ApplyTextConstraint(rarPill, 9, 12)
	inspectorRarityPill = rarPill

	local potBox = AnimeTheme.CreateInnerCard(
		body,
		UDim2.fromOffset(68, 26),
		UDim2.new(1, -12, 0, 11),
		AnimeTheme.Colors.Units.Neon,
		48,
		Vector2.new(1, 0)
	)
	local potPill = Instance.new("TextLabel")
	potPill.Size = UDim2.new(1, -8, 1, 0)
	potPill.Position = UDim2.fromOffset(4, 0)
	potPill.BackgroundTransparency = 1
	potPill.Font = Enum.Font.FredokaOne
	potPill.TextSize = 13
	potPill.Text = "POT: S"
	potPill.ZIndex = 50
	potPill.Parent = potBox
	AnimeTheme.ApplyTextConstraint(potPill, 9, 13)
	inspectorPotPill = potPill

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(14, 41)
	subLbl.Size = UDim2.new(1, -28, 0, 18)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamBold
	subLbl.TextSize = 12
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	subLbl.Text = "Passive: -- | Skill: --"
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.ZIndex = 49
	subLbl.Parent = body
	AnimeTheme.ApplyTextConstraint(subLbl, 9, 12)
	inspectorSubLabel = subLbl

	-- Center Stage + AI Chrome_UnitPedestal + 3D R15 Viewport
	local stageHalo = AnimeTheme.CreateInnerCard(
		body,
		UDim2.new(0.62, 0, 0, 240),
		UDim2.new(0.5, 0, 0, 65),
		AnimeTheme.Colors.Units.Dark,
		47,
		Vector2.new(0.5, 0)
	)

	AnimeIcons.CreateImage(stageHalo, "Chrome_UnitPedestal", {
		Name = "UnitPedestalAI",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.fromOffset(224, 74),
		ZIndex = 48,
	})

	local rigHolder = Instance.new("Frame")
	rigHolder.Position = UDim2.fromOffset(0, 0)
	rigHolder.Size = UDim2.new(1, 0, 1, -22)
	rigHolder.BackgroundTransparency = 1
	rigHolder.ZIndex = 49
	rigHolder.Parent = stageHalo
	inspectorRigHolder = rigHolder

	-- 4 Flanking Chrome_SlotFrame Equipment Slots
	local slotPositions: { { Slot: Types.EquipmentSlot, AnchorX: number, Pos: UDim2 } } = {
		{ Slot = "Weapon", AnchorX = 0, Pos = UDim2.fromOffset(14, 102) },
		{ Slot = "Armor", AnchorX = 0, Pos = UDim2.fromOffset(14, 178) },
		{ Slot = "Boots", AnchorX = 1, Pos = UDim2.new(1, -14, 0, 102) },
		{ Slot = "Necklace", AnchorX = 1, Pos = UDim2.new(1, -14, 0, 178) },
	}
	for _, sCfg in ipairs(slotPositions) do
		local gBtn = Instance.new("TextButton")
		gBtn.Name = "GearSlot_" .. sCfg.Slot
		gBtn.AnchorPoint = Vector2.new(sCfg.AnchorX, 0)
		gBtn.Position = sCfg.Pos
		gBtn.Size = UDim2.fromOffset(60, 60)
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
			Size = UDim2.fromOffset(36, 36),
			DropShadow = true,
			ZIndex = 51,
		})
		AnimeTheme.AttachCardHover(gBtn, sCard.Root:FindFirstChildOfClass("UIStroke"), iconImg, 1.03)

		local tLbl = Instance.new("TextLabel")
		tLbl.AnchorPoint = Vector2.new(0.5, 1)
		tLbl.Position = UDim2.new(0.5, 0, 1, -2)
		tLbl.Size = UDim2.fromOffset(54, 14)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.GothamBold
		tLbl.TextSize = 10
		tLbl.TextColor3 = AnimeTheme.Colors.TextMuted
		tLbl.Text = SLOT_SHORT_TAGS[sCfg.Slot]
		tLbl.ZIndex = 53
		tLbl.Parent = gBtn

		local eLbl = Instance.new("TextLabel")
		eLbl.AnchorPoint = Vector2.new(1, 0)
		eLbl.Position = UDim2.new(1, -4, 0, 2)
		eLbl.Size = UDim2.fromOffset(26, 14)
		eLbl.BackgroundTransparency = 1
		eLbl.Font = Enum.Font.FredokaOne
		eLbl.TextSize = 11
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
	expL.Position = UDim2.fromOffset(14, 314)
	expL.Size = UDim2.new(0.5, -14, 0, 18)
	expL.BackgroundTransparency = 1
	expL.Font = Enum.Font.FredokaOne
	expL.TextSize = 14
	expL.TextXAlignment = Enum.TextXAlignment.Left
	expL.TextColor3 = AnimeTheme.Colors.TextPrimary
	expL.Text = "Lv. 1 / 50"
	expL.ZIndex = 49
	expL.Parent = body
	expLeftLabel = expL

	local expR = Instance.new("TextLabel")
	expR.Position = UDim2.new(0.5, 0, 0, 314)
	expR.Size = UDim2.new(0.5, -14, 0, 18)
	expR.BackgroundTransparency = 1
	expR.Font = Enum.Font.GothamBold
	expR.TextSize = 12
	expR.TextXAlignment = Enum.TextXAlignment.Right
	expR.TextColor3 = AnimeTheme.Colors.TextGold
	expR.Text = "0 XP Left"
	expR.ZIndex = 49
	expR.Parent = body
	expRightLabel = expR

	expProgBar = AnimeTheme.CreateProgressBar(
		body,
		UDim2.fromOffset(14, 334),
		UDim2.new(1, -28, 0, 15),
		AnimeTheme.Colors.Units.Neon,
		49
	)

	-- 3 Horizontal Boxed Stat Cards with AI Icons (Stat_DMG, Stat_HP, Stat_SPD)
	dmgStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.fromOffset(14, 358), UDim2.new(0.31, -6, 0, 66), "DMG", "Stat_DMG", AnimeTheme.Colors.StatDMG, 49)
	hpStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.new(0.345, 0, 0, 358), UDim2.new(0.31, -6, 0, 66), "HP", "Stat_HP", AnimeTheme.Colors.StatHP, 49)
	spdStatCard = AnimeTheme.CreateBoxedStatCard(body, UDim2.new(0.69, 0, 0, 358), UDim2.new(0.31, -12, 0, 66), "SPD", "Stat_SPD", AnimeTheme.Colors.StatSPD, 49)

	local stBox = AnimeTheme.CreateInnerCard(
		body,
		UDim2.new(1, -28, 0, 34),
		UDim2.fromOffset(14, 434),
		AnimeTheme.Colors.Divider,
		49
	)
	local stLbl = Instance.new("TextLabel")
	stLbl.Position = UDim2.fromOffset(8, 0)
	stLbl.Size = UDim2.new(1, -16, 1, 0)
	stLbl.BackgroundTransparency = 1
	stLbl.Font = Enum.Font.GothamBold
	stLbl.TextSize = 13
	stLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	stLbl.Text = "[IN BAG] | Evo Stage"
	stLbl.ZIndex = 51
	stLbl.Parent = stBox
	AnimeTheme.ApplyTextConstraint(stLbl, 9, 13)
	inspectorStatusLabel = stLbl

	-- Bottom 5 Chrome_BtnJuicy Action Buttons (Lock, Feed EXP, Evolve, Unequip, Equip)
	local dock = Instance.new("Frame")
	dock.Position = UDim2.new(0, 0, 1, -48)
	dock.Size = UDim2.new(1, 0, 0, 48)
	dock.BackgroundTransparency = 1
	dock.ZIndex = 49
	dock.Parent = uCont

	lockBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = dock,
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.new(0.16, -8, 1, 0),
		Text = "Lock",
		TextSize = 17,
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
		Size = UDim2.new(0.18, -8, 1, 0),
		Text = "Feed EXP",
		TextSize = 17,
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
		Size = UDim2.new(0.18, -8, 1, 0),
		Text = "Evolve",
		TextSize = 17,
		LightColor = AnimeTheme.Colors.ActionPurple.Light,
		DarkColor = AnimeTheme.Colors.ActionPurple.Dark,
		SparkOnClick = true,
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
		Size = UDim2.new(0.18, -8, 1, 0),
		Text = "Unequip",
		TextSize = 17,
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
		TextSize = 19,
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
	eqFilterBar.Size = UDim2.new(1, 0, 0, 36)
	eqFilterBar.BackgroundTransparency = 1
	eqFilterBar.ZIndex = 46
	eqFilterBar.Parent = eCont
	local eqfLayout = Instance.new("UIListLayout")
	eqfLayout.FillDirection = Enum.FillDirection.Horizontal
	eqfLayout.Padding = UDim.new(0, 10)
	eqfLayout.SortOrder = Enum.SortOrder.LayoutOrder
	eqfLayout.Parent = eqFilterBar

	local eqModes: { EquipFilterMode } = { "All", "Weapon", "Armor", "Boots", "Necklace" }
	for idx, m in ipairs(eqModes) do
		equipFilterTabs[m] = AnimeTheme.CreatePillTab(eqFilterBar, m .. " (0)", UDim2.fromOffset(148, 32), AnimeTheme.Colors.Equipment.Neon, function()
			playSFX("Button")
			equipFilter = m
			refreshEquipmentTab(UIComponents.GetProfile())
		end, idx, 48)
	end

	local eqLeft = AnimeTheme.CreateInnerCard(
		eCont,
		UDim2.new(0.62, -6, 1, -44),
		UDim2.fromOffset(0, 44),
		AnimeTheme.Colors.Divider,
		46
	)

	local eqScroll = Instance.new("ScrollingFrame")
	eqScroll.Position = UDim2.fromOffset(8, 8)
	eqScroll.Size = UDim2.new(1, -16, 1, -16)
	eqScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	eqScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	eqScroll.ZIndex = 47
	eqScroll.Parent = eqLeft
	AnimeTheme.StyleScrollingFrame(eqScroll)
	equipGridScroll = eqScroll

	local eqGrid = Instance.new("UIGridLayout")
	eqGrid.CellSize = UDim2.fromOffset(104, 114)
	eqGrid.CellPadding = UDim2.fromOffset(12, 12)
	eqGrid.SortOrder = Enum.SortOrder.LayoutOrder
	eqGrid.Parent = eqScroll

	local eqPad = Instance.new("UIPadding")
	eqPad.PaddingTop = UDim.new(0, 8)
	eqPad.PaddingLeft = UDim.new(0, 10)
	eqPad.PaddingRight = UDim.new(0, 10)
	eqPad.PaddingBottom = UDim.new(0, 10)
	eqPad.Parent = eqScroll

	local eqRight = AnimeTheme.CreateInnerCard(
		eCont,
		UDim2.new(0.38, -6, 1, -44),
		UDim2.new(0.62, 6, 0, 44),
		AnimeTheme.Colors.Equipment.Neon,
		46
	)

	local detIconSlot = AnimeTheme.CreateSlotCard(
		eqRight,
		UDim2.fromOffset(84, 84),
		UDim2.fromOffset(18, 18),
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
	equipDetailName.Position = UDim2.fromOffset(114, 18)
	equipDetailName.Size = UDim2.new(1, -128, 0, 40)
	equipDetailName.BackgroundTransparency = 1
	equipDetailName.Font = Enum.Font.FredokaOne
	equipDetailName.TextSize = 20
	equipDetailName.TextWrapped = true
	equipDetailName.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailName.TextColor3 = AnimeTheme.Colors.TextPrimary
	equipDetailName.Text = "Select Equipment"
	equipDetailName.ZIndex = 49
	equipDetailName.Parent = eqRight
	AnimeTheme.ApplyTextConstraint(equipDetailName, 13, 20)
	AnimeTheme.ApplyTextStroke(equipDetailName, 1.8)

	equipDetailRarity = Instance.new("TextLabel")
	equipDetailRarity.Position = UDim2.fromOffset(114, 62)
	equipDetailRarity.Size = UDim2.new(1, -128, 0, 22)
	equipDetailRarity.BackgroundTransparency = 1
	equipDetailRarity.Font = Enum.Font.GothamBold
	equipDetailRarity.TextSize = 14
	equipDetailRarity.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailRarity.TextColor3 = AnimeTheme.Colors.Equipment.Neon
	equipDetailRarity.Text = "--"
	equipDetailRarity.ZIndex = 49
	equipDetailRarity.Parent = eqRight
	AnimeTheme.ApplyTextConstraint(equipDetailRarity, 10, 14)

	local statBox = AnimeTheme.CreateInnerCard(
		eqRight,
		UDim2.new(1, -36, 0, 48),
		UDim2.fromOffset(18, 116),
		AnimeTheme.Colors.TextGreen,
		48
	)
	equipDetailStat = Instance.new("TextLabel")
	equipDetailStat.Position = UDim2.fromOffset(8, 0)
	equipDetailStat.Size = UDim2.new(1, -16, 1, 0)
	equipDetailStat.BackgroundTransparency = 1
	equipDetailStat.Font = Enum.Font.FredokaOne
	equipDetailStat.TextSize = 21
	equipDetailStat.TextColor3 = AnimeTheme.Colors.TextGreen
	equipDetailStat.Text = "--"
	equipDetailStat.ZIndex = 50
	equipDetailStat.Parent = statBox
	AnimeTheme.ApplyTextConstraint(equipDetailStat, 12, 21)

	equipDetailBonus = Instance.new("TextLabel")
	equipDetailBonus.Position = UDim2.fromOffset(18, 176)
	equipDetailBonus.Size = UDim2.new(1, -36, 0, 56)
	equipDetailBonus.BackgroundTransparency = 1
	equipDetailBonus.Font = Enum.Font.GothamBold
	equipDetailBonus.TextSize = 14
	equipDetailBonus.TextWrapped = true
	equipDetailBonus.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailBonus.TextYAlignment = Enum.TextYAlignment.Top
	equipDetailBonus.TextColor3 = AnimeTheme.Colors.TextSecondary
	equipDetailBonus.Text = ""
	equipDetailBonus.ZIndex = 49
	equipDetailBonus.Parent = eqRight
	AnimeTheme.ApplyTextConstraint(equipDetailBonus, 10, 14)

	equipDetailOwner = Instance.new("TextLabel")
	equipDetailOwner.Position = UDim2.fromOffset(18, 240)
	equipDetailOwner.Size = UDim2.new(1, -36, 0, 24)
	equipDetailOwner.BackgroundTransparency = 1
	equipDetailOwner.Font = Enum.Font.GothamBold
	equipDetailOwner.TextSize = 14
	equipDetailOwner.TextXAlignment = Enum.TextXAlignment.Left
	equipDetailOwner.TextColor3 = AnimeTheme.Colors.TextGold
	equipDetailOwner.Text = ""
	equipDetailOwner.ZIndex = 49
	equipDetailOwner.Parent = eqRight
	AnimeTheme.ApplyTextConstraint(equipDetailOwner, 10, 14)

	equipEquipBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = eqRight,
		Position = UDim2.new(0, 18, 1, -166),
		Size = UDim2.new(1, -36, 0, 46),
		Text = "Equip to Unit",
		TextSize = 17,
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
		Position = UDim2.new(0, 18, 1, -112),
		Size = UDim2.new(1, -36, 0, 44),
		Text = "Lock",
		TextSize = 16,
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
		Position = UDim2.new(0, 18, 1, -60),
		Size = UDim2.new(1, -36, 0, 44),
		Text = "Salvage",
		TextSize = 16,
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
		if not modalShell or not modalShell.IsOpen() then
			return
		end
		refreshAll()
	end)
end

return UnitsModalUI
