--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type TabMode = "Units" | "Equipment"

type UnitCardHandle = {
	Root: TextButton,
	UnitId: string,
	Rarity: string,
	Potential: string,
	LevelLabel: TextLabel,
	PotentialLabel: TextLabel,
	PotentialGrad: UIGradient?,
	LockFrame: Frame,
	EquippedBadge: Frame,
	SelectionRing: Frame,
}

type EquipCardHandle = {
	Root: TextButton,
	EquipId: string,
	Slot: Types.EquipmentSlot,
	Rarity: Types.EquipmentRarity,
	EnhanceLabel: TextLabel,
	StatLabel: TextLabel,
	LockFrame: Frame,
	EquippedBadge: Frame,
}

type GearSlotRefs = {
	Slot: Types.EquipmentSlot,
	Button: TextButton,
	Gradient: UIGradient,
	Stroke: UIStroke,
	IconHolder: Frame,
	PlusLabel: TextLabel,
	EnhanceLabel: TextLabel,
	CurrentEquipKey: string,
}

type StatBarRefs = {
	Fill: Frame,
	ValueLabel: TextLabel,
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

local SLOT_LIST: { Types.EquipmentSlot } = { "Weapon", "Armor", "Boots", "Necklace" }

local SLOT_ICON_MAP: { [Types.EquipmentSlot]: string } = {
	Weapon = "SwordGear",
	Armor = "ArmorGear",
	Boots = "BootsGear",
	Necklace = "NecklaceGear",
}

local SLOT_STAT_SUFFIX: { [Types.EquipmentSlot]: string } = {
	Weapon = "DMG",
	Armor = "HP",
	Boots = "SPD",
	Necklace = "ALL",
}

local controllersRef: any = nil
local isInitialized = false
local isStarted = false
local activeTab: TabMode = "Units"
local isActionBusy = false

local modalShell: UIComponents.ModalShellHandle? = nil
local unitsTabBtn: TextButton? = nil
local unitsTabLabel: TextLabel? = nil
local unitsTabUnderline: Frame? = nil
local equipTabBtn: TextButton? = nil
local equipTabLabel: TextLabel? = nil
local equipTabUnderline: Frame? = nil
local presetsBtn: UIComponents.GlossyButtonHandle? = nil
local quickActionBtn: UIComponents.GlossyButtonHandle? = nil
local gridScroll: ScrollingFrame? = nil

local unitCards: { [string]: UnitCardHandle } = {}
local equipCards: { [string]: EquipCardHandle } = {}

-- Right-side Inspector refs
local inspectorBody: Frame? = nil
local inspectorEmptyState: Frame? = nil
local inspectorRigHolder: Frame? = nil
local currentRigRenderKey: string = ""
local inspectorNameLabel: TextLabel? = nil
local inspectorRarityLabel: TextLabel? = nil
local inspectorRarityGrad: UIGradient? = nil
local inspectorLevelLabel: TextLabel? = nil
local inspectorSubInfoLabel: TextLabel? = nil
local statBarRefs: { HP: StatBarRefs, DMG: StatBarRefs, SPD: StatBarRefs }? = nil
local gearSlotRefs: { GearSlotRefs } = {}

local btnEquipUnit: UIComponents.GlossyButtonHandle? = nil
local btnLockUnit: UIComponents.GlossyButtonHandle? = nil
local btnFeedEXP: UIComponents.GlossyButtonHandle? = nil
local btnEvolve: UIComponents.GlossyButtonHandle? = nil

-- Active Popup Tracking
local activePopupOverlay: TextButton? = nil
local activePopupRefreshFn: (() -> ())? = nil

local function playSFX(sfxName: string)
	if controllersRef and type(controllersRef) == "table" then
		local vfx = controllersRef.WorldAndVFXController
		if vfx and type(vfx.PlayLocalSFX) == "function" then
			pcall(vfx.PlayLocalSFX, sfxName)
		end
	end
end

local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UILayout") and not child:IsA("UIPadding") and not child:IsA("UICorner") and not child:IsA("UIStroke") and not child:IsA("UIGradient") then
			child:Destroy()
		end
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
	local ach = StatCalculator.GetAchievementBonuses(profile)
	return GameConfig.ServerLimits.DefaultUnitBagCapacity + ach.ExtraUnitBagSlots
end

local function getMaxSquadSlots(profile: Types.PlayerProfileData): number
	local slots = GameConfig.ServerLimits.DefaultSquadSlots
	if profile.OwnedGamepasses and profile.OwnedGamepasses["GP_ExtraSquadSlots"] == true then
		slots += GameConfig.ServerLimits.GamepassExtraSquadSlots
	end
	local ach = StatCalculator.GetAchievementBonuses(profile)
	slots += ach.ExtraSquadSlots
	return slots
end

local function getActiveSquadIndexMap(profile: Types.PlayerProfileData): { [string]: number }
	local map: { [string]: number } = {}
	if profile.ActiveSquad then
		for idx, guid in ipairs(profile.ActiveSquad) do
			map[guid] = idx
		end
	end
	return map
end

local function getEquipmentDisplayName(equip: Types.EquipmentInstance): string
	local slotTemplates = GameConfig.Forge.EquipmentTemplates[equip.Slot]
	if slotTemplates then
		local tpl = slotTemplates[equip.Rarity]
		if tpl then
			return tpl.Name
		end
	end
	return equip.EquipId
end

local function getEquipmentStatLine(equip: Types.EquipmentInstance): string
	local val = StatCalculator.GetEnhancedGearStat(equip.BonusStatValue, equip.EnhanceLevel)
	local rounded = math.floor(val + 0.5)
	local suffix = SLOT_STAT_SUFFIX[equip.Slot] or "STAT"
	return string.format("+%s %s", UIComponents.FormatCompact(rounded), suffix)
end

local function getNecklaceEffectDescription(equip: Types.EquipmentInstance): string?
	if equip.Slot ~= "Necklace" or not equip.SpecialEffectId then
		return nil
	end
	local scale = 1 + 0.05 * math.clamp(equip.EnhanceLevel, 0, GameConfig.ServerLimits.MaxEnhanceLevel)
	for _, eff in ipairs(GameConfig.Forge.NecklaceEffects) do
		if eff.Id == equip.SpecialEffectId then
			local parts: { string } = {}
			if eff.DamagePct > 0 then
				table.insert(parts, string.format("+%.1f%% DMG", eff.DamagePct * scale * 100))
			end
			if eff.HPPct > 0 then
				table.insert(parts, string.format("+%.1f%% HP", eff.HPPct * scale * 100))
			end
			if eff.CritRateBonus > 0 then
				table.insert(parts, string.format("+%.1f%% Crit", eff.CritRateBonus * scale * 100))
			end
			return string.format("%s (%s)", eff.Name, table.concat(parts, ", "))
		end
	end
	return nil
end

local function getUnitGearGUID(unit: Types.UnitInstance, slot: Types.EquipmentSlot): string?
	if not unit.EquippedGear then
		return nil
	end
	if slot == "Weapon" then
		return unit.EquippedGear.Weapon
	elseif slot == "Armor" then
		return unit.EquippedGear.Armor
	elseif slot == "Boots" then
		return unit.EquippedGear.Boots
	elseif slot == "Necklace" then
		return unit.EquippedGear.Necklace
	end
	return nil
end

local function getSortedUnits(profile: Types.PlayerProfileData): { Types.UnitInstance }
	local squadIdx = getActiveSquadIndexMap(profile)
	local list: { Types.UnitInstance } = {}
	if profile.Units then
		for _, unit in pairs(profile.Units) do
			table.insert(list, unit)
		end
	end

	table.sort(list, function(a: Types.UnitInstance, b: Types.UnitInstance): boolean
		local sqA = squadIdx[a.GUID]
		local sqB = squadIdx[b.GUID]
		if sqA ~= nil and sqB == nil then
			return true
		elseif sqA == nil and sqB ~= nil then
			return false
		elseif sqA ~= nil and sqB ~= nil and sqA ~= sqB then
			return sqA < sqB
		end

		local defA = GameConfig.Units[a.UnitId]
		local defB = GameConfig.Units[b.UnitId]
		local rarA = if defA then (RARITY_ORDER[defA.Rarity] or 0) else 0
		local rarB = if defB then (RARITY_ORDER[defB.Rarity] or 0) else 0
		if rarA ~= rarB then
			return rarA > rarB
		end

		if a.Level ~= b.Level then
			return a.Level > b.Level
		end

		local potA = POTENTIAL_ORDER[a.Potential] or 0
		local potB = POTENTIAL_ORDER[b.Potential] or 0
		if potA ~= potB then
			return potA > potB
		end

		if a.IsEvolved ~= b.IsEvolved then
			return a.IsEvolved
		end

		return a.GUID < b.GUID
	end)

	return list
end

local function getSortedEquipments(profile: Types.PlayerProfileData, selectedGUID: string?): { Types.EquipmentInstance }
	local slotOrder: { [Types.EquipmentSlot]: number } = {
		Weapon = 1,
		Armor = 2,
		Boots = 3,
		Necklace = 4,
	}
	local list: { Types.EquipmentInstance } = {}
	if profile.Equipments then
		for _, equip in pairs(profile.Equipments) do
			table.insert(list, equip)
		end
	end

	table.sort(list, function(a: Types.EquipmentInstance, b: Types.EquipmentInstance): boolean
		local wornBySelA = selectedGUID ~= nil and a.EquippedByUnitGUID == selectedGUID
		local wornBySelB = selectedGUID ~= nil and b.EquippedByUnitGUID == selectedGUID
		if wornBySelA ~= wornBySelB then
			return wornBySelA
		end

		local wornA = a.EquippedByUnitGUID ~= nil
		local wornB = b.EquippedByUnitGUID ~= nil
		if wornA ~= wornB then
			return wornA
		end

		local rarA = RARITY_ORDER[a.Rarity] or 0
		local rarB = RARITY_ORDER[b.Rarity] or 0
		if rarA ~= rarB then
			return rarA > rarB
		end

		if a.EnhanceLevel ~= b.EnhanceLevel then
			return a.EnhanceLevel > b.EnhanceLevel
		end

		local sA = slotOrder[a.Slot] or 9
		local sB = slotOrder[b.Slot] or 9
		if sA ~= sB then
			return sA < sB
		end

		return a.GUID < b.GUID
	end)

	return list
end

local function invokeRemoteFunction(fnName: string, arg: any): (boolean, any)
	if isActionBusy then
		return false, { Success = false, Message = "Đang xử lý thao tác trước..." }
	end
	isActionBusy = true
	local ok, result = pcall(function()
		return Remotes.GetFunction(fnName):InvokeServer(arg)
	end)
	isActionBusy = false

	if not ok then
		return false, { Success = false, Message = tostring(result) }
	end
	return true, result
end

local function runInventoryAction(payload: { [string]: any }, onSuccess: (() -> ())?)
	task.spawn(function()
		local ok, res = invokeRemoteFunction(Remotes.FunctionNames.InventoryAction, payload)
		if ok and type(res) == "table" then
			local success = res.Success == true
			local msg = if type(res.Message) == "string" then res.Message else (if success then "Done!" else "Action failed.")
			UIComponents.ShowToast(msg, if success then "Success" else "Error")
			playSFX(if success then "Button" else "Error")
			if success and onSuccess then
				onSuccess()
			end
		else
			local errText = if type(res) == "table" and type(res.Message) == "string" then res.Message else "Request failed."
			UIComponents.ShowToast(errText, "Error")
			playSFX("Error")
		end
	end)
end

-- ============================================================================
-- POPUP FACTORY & SUB-MODALS (GEAR SELECTOR, FEED EXP, PRESETS, MASS CLEAR)
-- ============================================================================
local function closeActivePopup()
	if activePopupOverlay and activePopupOverlay.Parent then
		activePopupOverlay:Destroy()
	end
	activePopupOverlay = nil
	activePopupRefreshFn = nil
end

local function createPopupShell(_kind: string, title: string, width: number, height: number, accentColor: Color3?): (Frame, Frame)
	closeActivePopup()

	local popupLayer = UIComponents.GetPopupLayer()
	local overlay = Instance.new("TextButton")
	overlay.Name = "UnitsSubPopupOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(4, 7, 14)
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.AutoButtonColor = false
	overlay.Text = ""
	overlay.ZIndex = 90
	overlay.Parent = popupLayer
	overlay.Activated:Connect(function()
		closeActivePopup()
	end)

	local panel = Instance.new("Frame")
	panel.Name = "PopupBody"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(width, height)
	panel.BackgroundColor3 = UITheme.Colors.ModalBody
	panel.BorderSizePixel = 0
	panel.Active = true
	panel.ZIndex = 92
	panel.Parent = overlay

	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius = UDim.new(0, 16)
	pCorner.Parent = panel

	local pStroke = Instance.new("UIStroke")
	pStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pStroke.Color = accentColor or UITheme.WindowGlows.Units
	pStroke.Thickness = 3.2
	pStroke.Parent = panel

	local popScale = Instance.new("UIScale")
	popScale.Scale = 0.88
	popScale.Parent = panel
	TweenService:Create(popScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "PopupTitle"
	titleLbl.Position = UDim2.fromOffset(18, 10)
	titleLbl.Size = UDim2.new(1, -68, 0, 32)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = UITheme.Fonts.Primary
	titleLbl.Text = title
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = UITheme.Colors.TextWhite
	titleLbl.TextSize = 22
	titleLbl.ZIndex = 94
	titleLbl.Parent = panel
	UIComponents.ApplyTextStroke(titleLbl, 2.4)

	local closeBtn = UIComponents.CreateCloseButton(panel, closeActivePopup)
	closeBtn.ZIndex = 98
	for _, child in ipairs(closeBtn:GetChildren()) do
		if child:IsA("GuiObject") then
			child.ZIndex = 99
		end
	end

	local body = Instance.new("Frame")
	body.Name = "PopupContent"
	body.Position = UDim2.fromOffset(16, 48)
	body.Size = UDim2.new(1, -32, 1, -62)
	body.BackgroundTransparency = 1
	body.ZIndex = 93
	body.Parent = panel

	activePopupOverlay = overlay
	return panel, body
end

local function createSmallCardIcon(parent: Instance, slot: Types.EquipmentSlot, rarity: Types.EquipmentRarity, enhanceLv: number, sizePx: number)
	local vis = UITheme.GetRarityVisual(rarity)
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(sizePx, sizePx)
	box.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	box.BorderSizePixel = 0
	box.ZIndex = 95
	box.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.UnitCard
	corner.Parent = box

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(vis.BgTop, vis.BgBottom)
	grad.Parent = box

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = vis.Stroke
	stroke.Thickness = 2.4
	stroke.Parent = box

	local iconHolder = Instance.new("Frame")
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.Position = UDim2.fromScale(0.5, 0.5)
	iconHolder.Size = UDim2.new(0.84, 0, 0.84, 0)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 96
	iconHolder.Parent = box
	PortraitAndIconRenderer.Attach3DIcon(iconHolder, SLOT_ICON_MAP[slot])

	local enh = Instance.new("TextLabel")
	enh.AnchorPoint = Vector2.new(1, 1)
	enh.Position = UDim2.new(1, -3, 1, -2)
	enh.Size = UDim2.fromOffset(30, 16)
	enh.BackgroundTransparency = 1
	enh.Font = UITheme.Fonts.Primary
	enh.Text = string.format("+%d", enhanceLv)
	enh.TextXAlignment = Enum.TextXAlignment.Right
	enh.TextColor3 = UITheme.Colors.TextGold
	enh.TextSize = 12
	enh.ZIndex = 97
	enh.Parent = box
	UIComponents.ApplyTextStroke(enh, 1.8)
end

local function openGearSelectorPopup(unitGUID: string, slot: Types.EquipmentSlot)
	local function render()
		local profile = UIComponents.GetProfile()
		local unit = if profile and profile.Units then profile.Units[unitGUID] else nil
		if not profile or not unit then
			closeActivePopup()
			return
		end

		local unitDef = GameConfig.Units[unit.UnitId]
		local unitTitle = if unitDef then unitDef.Name else unit.UnitId
		local _, content = createPopupShell(
			"GearSelect",
			string.format("%s — %s Slot", unitTitle, slot),
			480,
			440,
			UITheme.WindowGlows.Units
		)
		activePopupRefreshFn = render

		local wornGUID = getUnitGearGUID(unit, slot)
		local wornEquip = if wornGUID and profile.Equipments then profile.Equipments[wornGUID] else nil

		local topOffset = 0
		if wornEquip then
			local currentCard = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 74), UDim2.fromOffset(0, 0))
			currentCard.ZIndex = 94

			local iconWrap = Instance.new("Frame")
			iconWrap.Position = UDim2.fromOffset(10, 9)
			iconWrap.Size = UDim2.fromOffset(56, 56)
			iconWrap.BackgroundTransparency = 1
			iconWrap.ZIndex = 95
			iconWrap.Parent = currentCard
			createSmallCardIcon(iconWrap, wornEquip.Slot, wornEquip.Rarity, wornEquip.EnhanceLevel, 56)

			local vis = UITheme.GetRarityVisual(wornEquip.Rarity)
			local nameLbl = Instance.new("TextLabel")
			nameLbl.Position = UDim2.fromOffset(76, 8)
			nameLbl.Size = UDim2.new(1, -186, 0, 22)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = UITheme.Fonts.Primary
			nameLbl.Text = string.format("%s (+%d)", getEquipmentDisplayName(wornEquip), wornEquip.EnhanceLevel)
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextColor3 = vis.TextColor
			nameLbl.TextSize = 16
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.ZIndex = 95
			nameLbl.Parent = currentCard
			UIComponents.ApplyTextStroke(nameLbl, 1.9)

			local statLbl = Instance.new("TextLabel")
			statLbl.Position = UDim2.fromOffset(76, 30)
			statLbl.Size = UDim2.new(1, -186, 0, 18)
			statLbl.BackgroundTransparency = 1
			statLbl.Font = UITheme.Fonts.Secondary
			statLbl.Text = string.format("Equipped • %s", getEquipmentStatLine(wornEquip))
			statLbl.TextXAlignment = Enum.TextXAlignment.Left
			statLbl.TextColor3 = Color3.fromRGB(74, 222, 128)
			statLbl.TextSize = 13
			statLbl.ZIndex = 95
			statLbl.Parent = currentCard

			local effDesc = getNecklaceEffectDescription(wornEquip)
			if effDesc then
				local effLbl = Instance.new("TextLabel")
				effLbl.Position = UDim2.fromOffset(76, 48)
				effLbl.Size = UDim2.new(1, -186, 0, 18)
				effLbl.BackgroundTransparency = 1
				effLbl.Font = UITheme.Fonts.Secondary
				effLbl.Text = effDesc
				effLbl.TextXAlignment = Enum.TextXAlignment.Left
				effLbl.TextColor3 = UITheme.Colors.TextGold
				effLbl.TextSize = 11
				effLbl.TextTruncate = Enum.TextTruncate.AtEnd
				effLbl.ZIndex = 95
				effLbl.Parent = currentCard
			end

			UIComponents.CreateGlossyButton({
				Parent = currentCard,
				Text = "Unequip",
				Preset = "Red",
				Size = UDim2.fromOffset(96, 40),
				Position = UDim2.new(1, -10, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				TextSize = 15,
				ZIndex = 96,
				OnActivated = function()
					runInventoryAction({
						Action = "UnequipGear",
						UnitGUID = unit.GUID,
						Slot = slot,
					})
				end,
			})

			topOffset = 84
		end

		local listHeader = Instance.new("TextLabel")
		listHeader.Position = UDim2.fromOffset(2, topOffset)
		listHeader.Size = UDim2.new(1, -4, 0, 20)
		listHeader.BackgroundTransparency = 1
		listHeader.Font = UITheme.Fonts.Secondary
		listHeader.Text = string.format("Available %s Equipment in Inventory:", slot)
		listHeader.TextXAlignment = Enum.TextXAlignment.Left
		listHeader.TextColor3 = UITheme.Colors.TextMuted
		listHeader.TextSize = 13
		listHeader.ZIndex = 94
		listHeader.Parent = content

		local listPanel = UIComponents.CreateRecessedPanel(
			content,
			UDim2.new(1, 0, 1, -(topOffset + 24)),
			UDim2.fromOffset(0, topOffset + 24)
		)
		listPanel.ZIndex = 94

		local scroll = Instance.new("ScrollingFrame")
		scroll.Size = UDim2.new(1, -10, 1, -10)
		scroll.Position = UDim2.fromOffset(5, 5)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 5
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.fromOffset(0, 0)
		scroll.ZIndex = 95
		scroll.Parent = listPanel

		local listLayout = Instance.new("UIListLayout")
		listLayout.Padding = UDim.new(0, 6)
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Parent = scroll

		local candidates: { Types.EquipmentInstance } = {}
		if profile.Equipments then
			for _, equip in pairs(profile.Equipments) do
				if equip.Slot == slot and equip.GUID ~= wornGUID then
					table.insert(candidates, equip)
				end
			end
		end

		table.sort(candidates, function(a: Types.EquipmentInstance, b: Types.EquipmentInstance): boolean
			local freeA = a.EquippedByUnitGUID == nil
			local freeB = b.EquippedByUnitGUID == nil
			if freeA ~= freeB then
				return freeA
			end
			local rarA = RARITY_ORDER[a.Rarity] or 0
			local rarB = RARITY_ORDER[b.Rarity] or 0
			if rarA ~= rarB then
				return rarA > rarB
			end
			if a.EnhanceLevel ~= b.EnhanceLevel then
				return a.EnhanceLevel > b.EnhanceLevel
			end
			return a.GUID < b.GUID
		end)

		if #candidates == 0 then
			local emptyLbl = Instance.new("TextLabel")
			emptyLbl.Size = UDim2.new(1, 0, 0, 120)
			emptyLbl.BackgroundTransparency = 1
			emptyLbl.Font = UITheme.Fonts.Primary
			emptyLbl.Text = string.format("No other %s gear in inventory.\nVisit the Forge station to craft!", slot)
			emptyLbl.TextColor3 = UITheme.Colors.TextMuted
			emptyLbl.TextSize = 16
			emptyLbl.TextWrapped = true
			emptyLbl.ZIndex = 96
			emptyLbl.Parent = scroll
			return
		end

		for i, equip in ipairs(candidates) do
			local row = Instance.new("Frame")
			row.LayoutOrder = i
			row.Size = UDim2.new(1, -6, 0, 66)
			row.BackgroundColor3 = UITheme.Colors.CardSurface
			row.BorderSizePixel = 0
			row.ZIndex = 95
			row.Parent = scroll

			local rCorner = Instance.new("UICorner")
			rCorner.CornerRadius = UITheme.Corners.RowCard
			rCorner.Parent = row

			local vis = UITheme.GetRarityVisual(equip.Rarity)
			local rStroke = Instance.new("UIStroke")
			rStroke.Color = vis.Stroke
			rStroke.Thickness = 1.8
			rStroke.Parent = row

			local iconWrap = Instance.new("Frame")
			iconWrap.Position = UDim2.fromOffset(8, 7)
			iconWrap.Size = UDim2.fromOffset(52, 52)
			iconWrap.BackgroundTransparency = 1
			iconWrap.ZIndex = 96
			iconWrap.Parent = row
			createSmallCardIcon(iconWrap, equip.Slot, equip.Rarity, equip.EnhanceLevel, 52)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Position = UDim2.fromOffset(68, 6)
			nameLbl.Size = UDim2.new(1, -172, 0, 20)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = UITheme.Fonts.Primary
			nameLbl.Text = string.format("%s (+%d)", getEquipmentDisplayName(equip), equip.EnhanceLevel)
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextColor3 = vis.TextColor
			nameLbl.TextSize = 15
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.ZIndex = 96
			nameLbl.Parent = row
			UIComponents.ApplyTextStroke(nameLbl, 1.8)

			local subText = getEquipmentStatLine(equip)
			if equip.EquippedByUnitGUID and profile.Units[equip.EquippedByUnitGUID] then
				local holderUnit = profile.Units[equip.EquippedByUnitGUID]
				local holderDef = GameConfig.Units[holderUnit.UnitId]
				subText = string.format("%s • On %s", subText, if holderDef then holderDef.Name else holderUnit.UnitId)
			end
			local subLbl = Instance.new("TextLabel")
			subLbl.Position = UDim2.fromOffset(68, 27)
			subLbl.Size = UDim2.new(1, -172, 0, 16)
			subLbl.BackgroundTransparency = 1
			subLbl.Font = UITheme.Fonts.Secondary
			subLbl.Text = subText
			subLbl.TextXAlignment = Enum.TextXAlignment.Left
			subLbl.TextColor3 = if equip.EquippedByUnitGUID then UITheme.Colors.TextGoldWarm else UITheme.Colors.TextWhite
			subLbl.TextSize = 12
			subLbl.TextTruncate = Enum.TextTruncate.AtEnd
			subLbl.ZIndex = 96
			subLbl.Parent = row

			local effDesc = getNecklaceEffectDescription(equip)
			if effDesc then
				local effLbl = Instance.new("TextLabel")
				effLbl.Position = UDim2.fromOffset(68, 44)
				effLbl.Size = UDim2.new(1, -172, 0, 16)
				effLbl.BackgroundTransparency = 1
				effLbl.Font = UITheme.Fonts.Secondary
				effLbl.Text = effDesc
				effLbl.TextXAlignment = Enum.TextXAlignment.Left
				effLbl.TextColor3 = UITheme.Colors.TextMuted
				effLbl.TextSize = 11
				effLbl.TextTruncate = Enum.TextTruncate.AtEnd
				effLbl.ZIndex = 96
				effLbl.Parent = row
			end

			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = "Equip",
				Preset = "Green",
				Size = UDim2.fromOffset(88, 38),
				Position = UDim2.new(1, -8, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				TextSize = 15,
				ZIndex = 97,
				OnActivated = function()
					runInventoryAction({
						Action = "EquipGear",
						UnitGUID = unit.GUID,
						EquipGUID = equip.GUID,
						Slot = slot,
					}, function()
						closeActivePopup()
					end)
				end,
			})
		end
	end

	render()
end

local function openEquipmentDetailPopup(equipGUID: string)
	local function render()
		local profile = UIComponents.GetProfile()
		local equip = if profile and profile.Equipments then profile.Equipments[equipGUID] else nil
		if not profile or not equip then
			closeActivePopup()
			return
		end

		local vis = UITheme.GetRarityVisual(equip.Rarity)
		local _, content = createPopupShell(
			"EquipDetail",
			"EQUIPMENT INSPECTOR",
			410,
			330,
			vis.Stroke
		)
		activePopupRefreshFn = render

		local topCard = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 118), UDim2.fromOffset(0, 0))
		topCard.ZIndex = 94

		local iconWrap = Instance.new("Frame")
		iconWrap.Position = UDim2.fromOffset(12, 16)
		iconWrap.Size = UDim2.fromOffset(84, 84)
		iconWrap.BackgroundTransparency = 1
		iconWrap.ZIndex = 95
		iconWrap.Parent = topCard
		createSmallCardIcon(iconWrap, equip.Slot, equip.Rarity, equip.EnhanceLevel, 84)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(108, 12)
		nameLbl.Size = UDim2.new(1, -118, 0, 26)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = UITheme.Fonts.Primary
		nameLbl.Text = string.format("%s (+%d)", getEquipmentDisplayName(equip), equip.EnhanceLevel)
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextColor3 = vis.TextColor
		nameLbl.TextSize = 19
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 95
		nameLbl.Parent = topCard
		UIComponents.ApplyTextStroke(nameLbl, 2.0)

		local slotInfoLbl = Instance.new("TextLabel")
		slotInfoLbl.Position = UDim2.fromOffset(108, 38)
		slotInfoLbl.Size = UDim2.new(1, -118, 0, 20)
		slotInfoLbl.BackgroundTransparency = 1
		slotInfoLbl.Font = UITheme.Fonts.Secondary
		slotInfoLbl.Text = string.format("%s • %s • %s", equip.Rarity, equip.Slot, getEquipmentStatLine(equip))
		slotInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
		slotInfoLbl.TextColor3 = UITheme.Colors.TextWhite
		slotInfoLbl.TextSize = 13
		slotInfoLbl.ZIndex = 95
		slotInfoLbl.Parent = topCard

		local ownerText = "Status: In Inventory"
		local ownerColor = UITheme.Colors.TextMuted
		if equip.EquippedByUnitGUID and profile.Units[equip.EquippedByUnitGUID] then
			local holder = profile.Units[equip.EquippedByUnitGUID]
			local holderDef = GameConfig.Units[holder.UnitId]
			ownerText = "Equipped by: " .. (if holderDef then holderDef.Name else holder.UnitId)
			ownerColor = Color3.fromRGB(74, 222, 128)
		end
		local ownerLbl = Instance.new("TextLabel")
		ownerLbl.Position = UDim2.fromOffset(108, 60)
		ownerLbl.Size = UDim2.new(1, -118, 0, 18)
		ownerLbl.BackgroundTransparency = 1
		ownerLbl.Font = UITheme.Fonts.Secondary
		ownerLbl.Text = ownerText
		ownerLbl.TextXAlignment = Enum.TextXAlignment.Left
		ownerLbl.TextColor3 = ownerColor
		ownerLbl.TextSize = 12
		ownerLbl.TextTruncate = Enum.TextTruncate.AtEnd
		ownerLbl.ZIndex = 95
		ownerLbl.Parent = topCard

		local effDesc = getNecklaceEffectDescription(equip)
		if effDesc then
			local effLbl = Instance.new("TextLabel")
			effLbl.Position = UDim2.fromOffset(108, 82)
			effLbl.Size = UDim2.new(1, -118, 0, 26)
			effLbl.BackgroundTransparency = 1
			effLbl.Font = UITheme.Fonts.Secondary
			effLbl.Text = effDesc
			effLbl.TextXAlignment = Enum.TextXAlignment.Left
			effLbl.TextColor3 = UITheme.Colors.TextGold
			effLbl.TextSize = 11
			effLbl.TextWrapped = true
			effLbl.ZIndex = 95
			effLbl.Parent = topCard
		end

		local salvageInfo = GameConfig.Forge.SalvageReturns[equip.Rarity]
		local salvageCard = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 62), UDim2.fromOffset(0, 128))
		salvageCard.ZIndex = 94

		local salvageLbl = Instance.new("TextLabel")
		salvageLbl.Position = UDim2.fromOffset(12, 8)
		salvageLbl.Size = UDim2.new(1, -24, 1, -16)
		salvageLbl.BackgroundTransparency = 1
		salvageLbl.Font = UITheme.Fonts.Secondary
		if salvageInfo then
			salvageLbl.Text = string.format(
				"Salvage Return: +%s Gold & +%d %s\n(Unlock & Unequip before salvaging)",
				UIComponents.FormatCommas(salvageInfo.Gold),
				salvageInfo.MaterialCount,
				salvageInfo.MaterialId
			)
		else
			salvageLbl.Text = "Cannot salvage this item."
		end
		salvageLbl.TextColor3 = UITheme.Colors.TextMuted
		salvageLbl.TextSize = 13
		salvageLbl.TextWrapped = true
		salvageLbl.ZIndex = 95
		salvageLbl.Parent = salvageCard

		local btnRow = Instance.new("Frame")
		btnRow.Position = UDim2.fromOffset(0, 206)
		btnRow.Size = UDim2.new(1, 0, 0, 50)
		btnRow.BackgroundTransparency = 1
		btnRow.ZIndex = 95
		btnRow.Parent = content

		local btnLayout = Instance.new("UIListLayout")
		btnLayout.FillDirection = Enum.FillDirection.Horizontal
		btnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		btnLayout.Padding = UDim.new(0, 10)
		btnLayout.Parent = btnRow

		local selectedGUID = UIComponents.GetSelectedUnitGUID()
		local selectedUnit = if selectedGUID and profile.Units then profile.Units[selectedGUID] else nil
		local selectedUnitName = if selectedUnit and GameConfig.Units[selectedUnit.UnitId] then GameConfig.Units[selectedUnit.UnitId].Name else "Unit"

		local isWorn = equip.EquippedByUnitGUID ~= nil
		UIComponents.CreateGlossyButton({
			Parent = btnRow,
			Text = if isWorn then "Unequip" else ("Equip (" .. string.sub(selectedUnitName, 1, 7) .. ")"),
			Preset = if isWorn then "Orange" else "Green",
			Size = UDim2.fromOffset(122, 46),
			TextSize = 14,
			ZIndex = 96,
			OnActivated = function()
				if isWorn then
					runInventoryAction({
						Action = "UnequipGear",
						EquipGUID = equip.GUID,
					})
				elseif selectedGUID then
					runInventoryAction({
						Action = "EquipGear",
						UnitGUID = selectedGUID,
						EquipGUID = equip.GUID,
						Slot = equip.Slot,
					})
				else
					UIComponents.ShowToast("Hãy chọn một Unit ở tab Units trước!", "Warning")
				end
			end,
		})

		UIComponents.CreateGlossyButton({
			Parent = btnRow,
			Text = if equip.IsLocked then "Unlock" else "Lock",
			Preset = "Gold",
			Size = UDim2.fromOffset(112, 46),
			TextSize = 15,
			ZIndex = 96,
			OnActivated = function()
				runInventoryAction({
					Action = "ToggleLockEquip",
					EquipGUID = equip.GUID,
				})
			end,
		})

		local canSalvage = (not equip.IsLocked) and (not isWorn)
		local salvBtn = UIComponents.CreateGlossyButton({
			Parent = btnRow,
			Text = "Salvage",
			Preset = "Red",
			Size = UDim2.fromOffset(112, 46),
			TextSize = 15,
			ZIndex = 96,
			OnActivated = function()
				runInventoryAction({
					Action = "SalvageEquips",
					EquipGUID = equip.GUID,
				}, function()
					closeActivePopup()
				end)
			end,
		})
		salvBtn.SetEnabled(canSalvage)
	end

	render()
end

local function simulateLevelGain(currentLevel: number, currentEXP: number, addedEXP: number): (number, number)
	local maxLv = GameConfig.ServerLimits.MaxUnitLevel
	local lv = math.clamp(math.floor(currentLevel), 1, maxLv)
	local exp = math.max(0, currentEXP) + math.max(0, addedEXP)
	while lv < maxLv do
		local req = StatCalculator.GetRequiredEXP(lv)
		if exp >= req then
			exp -= req
			lv += 1
		else
			break
		end
	end
	if lv >= maxLv then
		lv = maxLv
		exp = 0
	end
	return lv, exp
end

local function computeEXPToMaxLevel(currentLevel: number, currentEXP: number): number
	local maxLv = GameConfig.ServerLimits.MaxUnitLevel
	if currentLevel >= maxLv then
		return 0
	end
	local needed = math.max(0, StatCalculator.GetRequiredEXP(currentLevel) - math.max(0, currentEXP))
	for lv = currentLevel + 1, maxLv - 1 do
		needed += StatCalculator.GetRequiredEXP(lv)
	end
	return needed
end

local function openFeedExpPopup(unitGUID: string)
	local selectedFodders: { [string]: boolean } = {}
	local essenceToUse = 0

	local function render()
		local profile = UIComponents.GetProfile()
		local unit = if profile and profile.Units then profile.Units[unitGUID] else nil
		local maxLv = GameConfig.ServerLimits.MaxUnitLevel
		if not profile or not unit or unit.Level >= maxLv then
			closeActivePopup()
			return
		end

		local unitDef = GameConfig.Units[unit.UnitId]
		local ownedEssence = math.floor(profile.Currencies.ExpEssence or 0)
		essenceToUse = math.clamp(essenceToUse, 0, ownedEssence)

		-- Prune any fodder GUIDs that no longer exist or became locked/squad
		local squadMap = getActiveSquadIndexMap(profile)
		local validFodderList: { Types.UnitInstance } = {}
		for guid, candidate in pairs(profile.Units) do
			if guid ~= unit.GUID and not candidate.IsLocked and squadMap[guid] == nil then
				table.insert(validFodderList, candidate)
			else
				selectedFodders[guid] = nil
			end
		end
		table.sort(validFodderList, function(a: Types.UnitInstance, b: Types.UnitInstance): boolean
			local dA = GameConfig.Units[a.UnitId]
			local dB = GameConfig.Units[b.UnitId]
			local rA = if dA then (RARITY_ORDER[dA.Rarity] or 0) else 0
			local rB = if dB then (RARITY_ORDER[dB.Rarity] or 0) else 0
			if rA ~= rB then
				return rA < rB
			end
			if a.Level ~= b.Level then
				return a.Level < b.Level
			end
			return a.GUID < b.GUID
		end)

		local _, content = createPopupShell(
			"FeedEXP",
			string.format("FEED EXP — %s", if unitDef then string.upper(unitDef.Name) else unit.UnitId),
			560,
			475,
			Color3.fromRGB(168, 85, 247)
		)
		activePopupRefreshFn = render

		-- Top summary card
		local summaryCard = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 78), UDim2.fromOffset(0, 0))
		summaryCard.ZIndex = 94

		local lvLabel = Instance.new("TextLabel")
		lvLabel.Position = UDim2.fromOffset(12, 6)
		lvLabel.Size = UDim2.new(0.55, 0, 0, 24)
		lvLabel.BackgroundTransparency = 1
		lvLabel.Font = UITheme.Fonts.Primary
		lvLabel.TextXAlignment = Enum.TextXAlignment.Left
		lvLabel.TextColor3 = UITheme.Colors.TextWhite
		lvLabel.TextSize = 18
		lvLabel.ZIndex = 95
		lvLabel.Parent = summaryCard
		UIComponents.ApplyTextStroke(lvLabel, 2.0)

		local gainLabel = Instance.new("TextLabel")
		gainLabel.Position = UDim2.new(0.55, 0, 0, 6)
		gainLabel.Size = UDim2.new(0.45, -12, 0, 24)
		gainLabel.BackgroundTransparency = 1
		gainLabel.Font = UITheme.Fonts.Primary
		gainLabel.TextXAlignment = Enum.TextXAlignment.Right
		gainLabel.TextColor3 = Color3.fromRGB(192, 132, 252)
		gainLabel.TextSize = 16
		gainLabel.ZIndex = 95
		gainLabel.Parent = summaryCard
		UIComponents.ApplyTextStroke(gainLabel, 1.8)

		local barTrack = Instance.new("Frame")
		barTrack.Position = UDim2.fromOffset(12, 36)
		barTrack.Size = UDim2.new(1, -24, 0, 20)
		barTrack.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
		barTrack.BorderSizePixel = 0
		barTrack.ZIndex = 95
		barTrack.Parent = summaryCard

		local trackCorner = Instance.new("UICorner")
		trackCorner.CornerRadius = UITheme.Corners.Pill
		trackCorner.Parent = barTrack

		local trackStroke = Instance.new("UIStroke")
		trackStroke.Color = UITheme.Colors.RecessedBorder
		trackStroke.Thickness = 1.5
		trackStroke.Parent = barTrack

		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.fromScale(0, 1)
		barFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		barFill.BorderSizePixel = 0
		barFill.ZIndex = 96
		barFill.Parent = barTrack

		local fillCorner = Instance.new("UICorner")
		fillCorner.CornerRadius = UITheme.Corners.Pill
		fillCorner.Parent = barFill

		local fillGrad = Instance.new("UIGradient")
		fillGrad.Color = ColorSequence.new(Color3.fromRGB(168, 85, 247), Color3.fromRGB(56, 189, 248))
		fillGrad.Parent = barFill

		local barText = Instance.new("TextLabel")
		barText.Size = UDim2.fromScale(1, 1)
		barText.BackgroundTransparency = 1
		barText.Font = UITheme.Fonts.Primary
		barText.TextColor3 = UITheme.Colors.TextWhite
		barText.TextSize = 12
		barText.ZIndex = 97
		barText.Parent = barTrack
		UIComponents.ApplyTextStroke(barText, 1.6)

		-- Essence row
		local essenceCard = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 56), UDim2.fromOffset(0, 86))
		essenceCard.ZIndex = 94

		local essenceInfo = Instance.new("TextLabel")
		essenceInfo.Position = UDim2.fromOffset(12, 6)
		essenceInfo.Size = UDim2.new(0.46, 0, 1, -12)
		essenceInfo.BackgroundTransparency = 1
		essenceInfo.Font = UITheme.Fonts.Primary
		essenceInfo.Text = string.format("EXP Essence: %s\n(+%d EXP each)", UIComponents.FormatCommas(ownedEssence), GameConfig.Gacha.FeedEssenceValue)
		essenceInfo.TextXAlignment = Enum.TextXAlignment.Left
		essenceInfo.TextColor3 = UITheme.Colors.TextWhite
		essenceInfo.TextSize = 13
		essenceInfo.ZIndex = 95
		essenceInfo.Parent = essenceCard
		UIComponents.ApplyTextStroke(essenceInfo, 1.6)

		local essenceControls = Instance.new("Frame")
		essenceControls.Position = UDim2.new(0.46, 0, 0, 8)
		essenceControls.Size = UDim2.new(0.54, -10, 0, 40)
		essenceControls.BackgroundTransparency = 1
		essenceControls.ZIndex = 95
		essenceControls.Parent = essenceCard

		local eLayout = Instance.new("UIListLayout")
		eLayout.FillDirection = Enum.FillDirection.Horizontal
		eLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		eLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		eLayout.Padding = UDim.new(0, 5)
		eLayout.Parent = essenceControls

		local essenceCountLbl = Instance.new("TextLabel")
		essenceCountLbl.LayoutOrder = 3
		essenceCountLbl.Size = UDim2.fromOffset(44, 34)
		essenceCountLbl.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
		essenceCountLbl.Font = UITheme.Fonts.Primary
		essenceCountLbl.TextColor3 = UITheme.Colors.TextGold
		essenceCountLbl.TextSize = 15
		essenceCountLbl.ZIndex = 96
		essenceCountLbl.Parent = essenceControls
		local ecCorner = Instance.new("UICorner")
		ecCorner.CornerRadius = UDim.new(0, 8)
		ecCorner.Parent = essenceCountLbl
		UIComponents.ApplyTextStroke(essenceCountLbl, 1.6)

		local confirmBtn: UIComponents.GlossyButtonHandle? = nil
		local fodderCheckFrames: { [string]: Frame } = {}

		local function updateFeedPreview()
			local fodderEXP = 0
			local selectedCount = 0
			for _, f in ipairs(validFodderList) do
				if selectedFodders[f.GUID] then
					selectedCount += 1
					fodderEXP += StatCalculator.GetFeedEXPValue(f)
				end
			end
			local totalAdd = fodderEXP + (essenceToUse * GameConfig.Gacha.FeedEssenceValue)
			local nextLv, nextEXP = simulateLevelGain(unit.Level, unit.EXP, totalAdd)

			essenceCountLbl.Text = tostring(essenceToUse)
			if nextLv > unit.Level then
				lvLabel.Text = string.format("Lv. %d -> Lv. %d", unit.Level, nextLv)
				lvLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
			else
				lvLabel.Text = string.format("Lv. %d / %d", unit.Level, maxLv)
				lvLabel.TextColor3 = UITheme.Colors.TextWhite
			end
			gainLabel.Text = string.format("+%s EXP", UIComponents.FormatCommas(totalAdd))

			if nextLv >= maxLv then
				barFill.Size = UDim2.fromScale(1, 1)
				barText.Text = "MAX LEVEL (50)"
			else
				local req = StatCalculator.GetRequiredEXP(nextLv)
				local pct = math.clamp(nextEXP / math.max(1, req), 0, 1)
				barFill.Size = UDim2.fromScale(pct, 1)
				barText.Text = string.format("%s / %s EXP", UIComponents.FormatCommas(nextEXP), UIComponents.FormatCommas(req))
			end

			local hasInput = (selectedCount > 0 or essenceToUse > 0) and unit.Level < maxLv
			if confirmBtn then
				confirmBtn.SetEnabled(hasInput)
				confirmBtn.SetText(string.format("Feed EXP (+%s)", UIComponents.FormatCompact(totalAdd)))
			end
		end

		local function makeDeltaBtn(order: number, txt: string, preset: UITheme.ButtonPresetName, widthPx: number, cb: () -> ())
			local b = UIComponents.CreateGlossyButton({
				Parent = essenceControls,
				Text = txt,
				Preset = preset,
				LayoutOrder = order,
				Size = UDim2.fromOffset(widthPx, 32),
				TextSize = 13,
				CornerRadius = UDim.new(0, 8),
				ZIndex = 96,
				OnActivated = cb,
			})
			b.SetEnabled(ownedEssence > 0 and unit.Level < maxLv)
		end

		makeDeltaBtn(1, "-10", "DarkTab", 38, function()
			essenceToUse = math.max(0, essenceToUse - 10)
			updateFeedPreview()
		end)
		makeDeltaBtn(2, "-1", "DarkTab", 34, function()
			essenceToUse = math.max(0, essenceToUse - 1)
			updateFeedPreview()
		end)
		makeDeltaBtn(4, "+1", "Blue", 34, function()
			essenceToUse = math.min(ownedEssence, essenceToUse + 1)
			updateFeedPreview()
		end)
		makeDeltaBtn(5, "+10", "Blue", 40, function()
			essenceToUse = math.min(ownedEssence, essenceToUse + 10)
			updateFeedPreview()
		end)
		makeDeltaBtn(6, "Max", "Gold", 44, function()
			local neededEXP = computeEXPToMaxLevel(unit.Level, unit.EXP)
			local maxNeededEssence = math.ceil(neededEXP / GameConfig.Gacha.FeedEssenceValue)
			essenceToUse = math.min(ownedEssence, maxNeededEssence)
			updateFeedPreview()
		end)

		-- Quick select bar for Fodder Units
		local quickBar = Instance.new("Frame")
		quickBar.Position = UDim2.fromOffset(0, 150)
		quickBar.Size = UDim2.new(1, 0, 0, 30)
		quickBar.BackgroundTransparency = 1
		quickBar.ZIndex = 94
		quickBar.Parent = content

		local qLayout = Instance.new("UIListLayout")
		qLayout.FillDirection = Enum.FillDirection.Horizontal
		qLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		qLayout.Padding = UDim.new(0, 6)
		qLayout.Parent = quickBar

		local fodderTitle = Instance.new("TextLabel")
		fodderTitle.LayoutOrder = 1
		fodderTitle.Size = UDim2.fromOffset(175, 28)
		fodderTitle.BackgroundTransparency = 1
		fodderTitle.Font = UITheme.Fonts.Secondary
		fodderTitle.Text = string.format("Fodder Units (%d unlocked):", #validFodderList)
		fodderTitle.TextXAlignment = Enum.TextXAlignment.Left
		fodderTitle.TextColor3 = UITheme.Colors.TextMuted
		fodderTitle.TextSize = 12
		fodderTitle.ZIndex = 95
		fodderTitle.Parent = quickBar

		local function selectByRarities(allowed: { [string]: boolean })
			for _, f in ipairs(validFodderList) do
				local d = GameConfig.Units[f.UnitId]
				if d and allowed[d.Rarity] then
					selectedFodders[f.GUID] = true
					if fodderCheckFrames[f.GUID] then
						fodderCheckFrames[f.GUID].Visible = true
					end
				end
			end
			updateFeedPreview()
		end

		UIComponents.CreateGlossyButton({
			Parent = quickBar,
			Text = "+ Common/Unc",
			Preset = "Green",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(118, 28),
			TextSize = 12,
			CornerRadius = UDim.new(0, 8),
			ZIndex = 95,
			OnActivated = function()
				selectByRarities({ Common = true, Uncommon = true })
			end,
		})

		UIComponents.CreateGlossyButton({
			Parent = quickBar,
			Text = "+ Rare",
			Preset = "Blue",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(74, 28),
			TextSize = 12,
			CornerRadius = UDim.new(0, 8),
			ZIndex = 95,
			OnActivated = function()
				selectByRarities({ Rare = true })
			end,
		})

		UIComponents.CreateGlossyButton({
			Parent = quickBar,
			Text = "Clear",
			Preset = "DarkTab",
			LayoutOrder = 4,
			Size = UDim2.fromOffset(66, 28),
			TextSize = 12,
			CornerRadius = UDim.new(0, 8),
			ZIndex = 95,
			OnActivated = function()
				table.clear(selectedFodders)
				for _, frame in pairs(fodderCheckFrames) do
					frame.Visible = false
				end
				updateFeedPreview()
			end,
		})

		-- Fodder scrolling grid
		local fodderPanel = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 1, -242), UDim2.fromOffset(0, 186))
		fodderPanel.ZIndex = 94

		local fScroll = Instance.new("ScrollingFrame")
		fScroll.Position = UDim2.fromOffset(6, 6)
		fScroll.Size = UDim2.new(1, -12, 1, -12)
		fScroll.BackgroundTransparency = 1
		fScroll.BorderSizePixel = 0
		fScroll.ScrollBarThickness = 5
		fScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		fScroll.CanvasSize = UDim2.fromOffset(0, 0)
		fScroll.ZIndex = 95
		fScroll.Parent = fodderPanel

		local fPad = Instance.new("UIPadding")
		fPad.PaddingTop = UDim.new(0, 4)
		fPad.PaddingLeft = UDim.new(0, 4)
		fPad.PaddingRight = UDim.new(0, 6)
		fPad.PaddingBottom = UDim.new(0, 4)
		fPad.Parent = fScroll

		if #validFodderList == 0 then
			local noFodderLbl = Instance.new("TextLabel")
			noFodderLbl.Size = UDim2.new(1, 0, 0, 110)
			noFodderLbl.BackgroundTransparency = 1
			noFodderLbl.Font = UITheme.Fonts.Primary
			noFodderLbl.Text = "No unlocked non-squad fodder units available.\nYou can still feed using EXP Essence above!"
			noFodderLbl.TextColor3 = UITheme.Colors.TextMuted
			noFodderLbl.TextSize = 14
			noFodderLbl.TextWrapped = true
			noFodderLbl.ZIndex = 96
			noFodderLbl.Parent = fScroll
		else
			local fGrid = Instance.new("UIGridLayout")
			fGrid.CellSize = UDim2.fromOffset(78, 78)
			fGrid.CellPadding = UDim2.fromOffset(7, 7)
			fGrid.SortOrder = Enum.SortOrder.LayoutOrder
			fGrid.Parent = fScroll

			for idx, fodder in ipairs(validFodderList) do
				local d = GameConfig.Units[fodder.UnitId]
				local vis = UITheme.GetRarityVisual(if d then d.Rarity else "Common")
				local card = Instance.new("TextButton")
				card.LayoutOrder = idx
				card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				card.AutoButtonColor = false
				card.Text = ""
				card.ZIndex = 96
				card.Parent = fScroll

				local cCorner = Instance.new("UICorner")
				cCorner.CornerRadius = UDim.new(0, 8)
				cCorner.Parent = card

				local cGrad = Instance.new("UIGradient")
				cGrad.Rotation = 90
				cGrad.Color = ColorSequence.new(vis.BgTop, vis.BgBottom)
				cGrad.Parent = card

				local cStroke = Instance.new("UIStroke")
				cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				cStroke.Color = vis.Stroke
				cStroke.Thickness = 2.2
				cStroke.Parent = card

				local pClip = Instance.new("Frame")
				pClip.Size = UDim2.fromScale(1, 1)
				pClip.BackgroundTransparency = 1
				pClip.ClipsDescendants = true
				pClip.ZIndex = 96
				pClip.Parent = card
				local pCorner = Instance.new("UICorner")
				pCorner.CornerRadius = UDim.new(0, 8)
				pCorner.Parent = pClip
				PortraitAndIconRenderer.AttachUnitBustPortrait(pClip, fodder.UnitId, false)

				local lvTag = Instance.new("TextLabel")
				lvTag.Position = UDim2.fromOffset(4, 2)
				lvTag.Size = UDim2.fromOffset(44, 14)
				lvTag.BackgroundTransparency = 1
				lvTag.Font = UITheme.Fonts.Primary
				lvTag.Text = string.format("Lv.%d", fodder.Level)
				lvTag.TextXAlignment = Enum.TextXAlignment.Left
				lvTag.TextColor3 = UITheme.Colors.TextWhite
				lvTag.TextSize = 11
				lvTag.ZIndex = 98
				lvTag.Parent = card
				UIComponents.ApplyTextStroke(lvTag, 1.6)

				local expTag = Instance.new("TextLabel")
				expTag.AnchorPoint = Vector2.new(0.5, 1)
				expTag.Position = UDim2.new(0.5, 0, 1, -2)
				expTag.Size = UDim2.new(1, -6, 0, 15)
				expTag.BackgroundTransparency = 1
				expTag.Font = UITheme.Fonts.Primary
				expTag.Text = "+" .. UIComponents.FormatCompact(StatCalculator.GetFeedEXPValue(fodder))
				expTag.TextColor3 = UITheme.Colors.TextGold
				expTag.TextSize = 11
				expTag.ZIndex = 98
				expTag.Parent = card
				UIComponents.ApplyTextStroke(expTag, 1.6)

				local checkRing = Instance.new("Frame")
				checkRing.Size = UDim2.fromScale(1, 1)
				checkRing.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
				checkRing.BackgroundTransparency = 0.72
				checkRing.Visible = selectedFodders[fodder.GUID] == true
				checkRing.ZIndex = 99
				checkRing.Parent = card
				local chCorner = Instance.new("UICorner")
				chCorner.CornerRadius = UDim.new(0, 8)
				chCorner.Parent = checkRing

				local checkBadge = Instance.new("TextLabel")
				checkBadge.AnchorPoint = Vector2.new(1, 0)
				checkBadge.Position = UDim2.new(1, -4, 0, 2)
				checkBadge.Size = UDim2.fromOffset(20, 20)
				checkBadge.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
				checkBadge.Font = UITheme.Fonts.Primary
				checkBadge.Text = "✓"
				checkBadge.TextColor3 = UITheme.Colors.TextWhite
				checkBadge.TextSize = 14
				checkBadge.ZIndex = 100
				checkBadge.Parent = checkRing
				local cbCorner = Instance.new("UICorner")
				cbCorner.CornerRadius = UITheme.Corners.Pill
				cbCorner.Parent = checkBadge
				UIComponents.ApplyTextStroke(checkBadge, 1.5)

				fodderCheckFrames[fodder.GUID] = checkRing

				card.Activated:Connect(function()
					if selectedFodders[fodder.GUID] then
						selectedFodders[fodder.GUID] = nil
						checkRing.Visible = false
					else
						selectedFodders[fodder.GUID] = true
						checkRing.Visible = true
					end
					updateFeedPreview()
				end)
			end
		end

		confirmBtn = UIComponents.CreateGlossyButton({
			Parent = content,
			Text = "Feed EXP",
			Preset = "Purple",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.fromOffset(240, 44),
			TextSize = 17,
			ZIndex = 96,
			OnActivated = function()
				local fodderGUIDs: { string } = {}
				for guid, picked in pairs(selectedFodders) do
					if picked then
						table.insert(fodderGUIDs, guid)
					end
				end
				if #fodderGUIDs == 0 and essenceToUse <= 0 then
					UIComponents.ShowToast("Chọn ít nhất 1 phôi hoặc EXP Essence!", "Warning")
					return
				end

				task.spawn(function()
					local ok, res = invokeRemoteFunction(Remotes.FunctionNames.FeedUnitEXP, {
						TargetGUID = unit.GUID,
						FodderGUIDs = fodderGUIDs,
						EssenceAmount = essenceToUse,
					})
					if ok and type(res) == "table" then
						local success = res.Success == true
						UIComponents.ShowToast(tostring(res.Message or "Updated EXP"), if success then "Success" else "Error")
						playSFX(if success then "LevelUp" else "Error")
						if success then
							table.clear(selectedFodders)
							essenceToUse = 0
							closeActivePopup()
						end
					else
						UIComponents.ShowToast("Feed EXP request failed.", "Error")
					end
				end)
			end,
		})

		updateFeedPreview()
	end

	render()
end

local function openSquadPresetsPopup()
	local function render()
		local profile = UIComponents.GetProfile()
		if not profile then
			closeActivePopup()
			return
		end

		local maxSlots = getMaxSquadSlots(profile)
		local activeCount = if profile.ActiveSquad then #profile.ActiveSquad else 0
		local _, content = createPopupShell(
			"Presets",
			string.format("SQUAD PRESETS (%d/%d Active)", activeCount, maxSlots),
			470,
			400,
			UITheme.WindowGlows.Units
		)
		activePopupRefreshFn = render

		local hint = Instance.new("TextLabel")
		hint.Size = UDim2.new(1, 0, 0, 20)
		hint.BackgroundTransparency = 1
		hint.Font = UITheme.Fonts.Secondary
		hint.Text = "Save your current squad or load a saved team setup (1-5):"
		hint.TextXAlignment = Enum.TextXAlignment.Left
		hint.TextColor3 = UITheme.Colors.TextMuted
		hint.TextSize = 12
		hint.ZIndex = 94
		hint.Parent = content

		local listHolder = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 1, -26), UDim2.fromOffset(0, 26))
		listHolder.ZIndex = 94

		local listLayout = Instance.new("UIListLayout")
		listLayout.Padding = UDim.new(0, 8)
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Parent = listHolder

		local lPad = Instance.new("UIPadding")
		lPad.PaddingTop = UDim.new(0, 8)
		lPad.PaddingBottom = UDim.new(0, 8)
		lPad.PaddingLeft = UDim.new(0, 8)
		lPad.PaddingRight = UDim.new(0, 8)
		lPad.Parent = listHolder

		for idx = 1, GameConfig.ServerLimits.MaxSquadPresets do
			local preset = if profile.SquadPresets then profile.SquadPresets[idx] else nil
			local row = Instance.new("Frame")
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, 0, 0, 52)
			row.BackgroundColor3 = UITheme.Colors.CardSurface
			row.BorderSizePixel = 0
			row.ZIndex = 95
			row.Parent = listHolder

			local rCorner = Instance.new("UICorner")
			rCorner.CornerRadius = UITheme.Corners.RowCard
			rCorner.Parent = row

			local rStroke = Instance.new("UIStroke")
			rStroke.Color = UITheme.Colors.RecessedBorder
			rStroke.Thickness = 1.5
			rStroke.Parent = row

			local idxBadge = Instance.new("TextLabel")
			idxBadge.Position = UDim2.fromOffset(8, 8)
			idxBadge.Size = UDim2.fromOffset(36, 36)
			idxBadge.BackgroundColor3 = UITheme.Colors.EmptySlot
			idxBadge.Font = UITheme.Fonts.Primary
			idxBadge.Text = "#" .. tostring(idx)
			idxBadge.TextColor3 = UITheme.Colors.ActiveCyanUnderline
			idxBadge.TextSize = 16
			idxBadge.ZIndex = 96
			idxBadge.Parent = row
			local bCorner = Instance.new("UICorner")
			bCorner.CornerRadius = UDim.new(0, 8)
			bCorner.Parent = idxBadge
			UIComponents.ApplyTextStroke(idxBadge, 1.6)

			local nameBox = Instance.new("TextBox")
			nameBox.Position = UDim2.fromOffset(52, 6)
			nameBox.Size = UDim2.new(1, -216, 0, 22)
			nameBox.BackgroundColor3 = Color3.fromRGB(16, 21, 32)
			nameBox.BorderSizePixel = 0
			nameBox.Font = UITheme.Fonts.Primary
			nameBox.Text = if preset then preset.Name else string.format("Squad %d", idx)
			nameBox.PlaceholderText = string.format("Squad %d", idx)
			nameBox.TextXAlignment = Enum.TextXAlignment.Left
			nameBox.TextColor3 = UITheme.Colors.TextWhite
			nameBox.TextSize = 14
			nameBox.ClearTextOnFocus = false
			nameBox.ZIndex = 96
			nameBox.Parent = row
			local nbCorner = Instance.new("UICorner")
			nbCorner.CornerRadius = UDim.new(0, 6)
			nbCorner.Parent = nameBox
			local nbPad = Instance.new("UIPadding")
			nbPad.PaddingLeft = UDim.new(0, 6)
			nbPad.Parent = nameBox

			local countInfo = Instance.new("TextLabel")
			countInfo.Position = UDim2.fromOffset(52, 30)
			countInfo.Size = UDim2.new(1, -216, 0, 16)
			countInfo.BackgroundTransparency = 1
			countInfo.Font = UITheme.Fonts.Secondary
			if preset then
				countInfo.Text = string.format("Saved Units: %d", #preset.UnitGUIDs)
				countInfo.TextColor3 = Color3.fromRGB(74, 222, 128)
			else
				countInfo.Text = "Not saved yet"
				countInfo.TextColor3 = UITheme.Colors.TextMuted
			end
			countInfo.TextXAlignment = Enum.TextXAlignment.Left
			countInfo.TextSize = 11
			countInfo.ZIndex = 96
			countInfo.Parent = row

			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = "Save",
				Preset = "Blue",
				Size = UDim2.fromOffset(72, 36),
				Position = UDim2.new(1, -86, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				TextSize = 14,
				CornerRadius = UDim.new(0, 8),
				ZIndex = 97,
				OnActivated = function()
					runInventoryAction({
						Action = "SavePreset",
						PresetIndex = idx,
						PresetName = nameBox.Text,
					})
				end,
			})

			local loadBtn = UIComponents.CreateGlossyButton({
				Parent = row,
				Text = "Load",
				Preset = "Green",
				Size = UDim2.fromOffset(72, 36),
				Position = UDim2.new(1, -8, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				TextSize = 14,
				CornerRadius = UDim.new(0, 8),
				ZIndex = 97,
				OnActivated = function()
					runInventoryAction({
						Action = "LoadPreset",
						PresetIndex = idx,
					})
				end,
			})
			loadBtn.SetEnabled(preset ~= nil)
		end
	end

	render()
end

local function openQuickClearPopup()
	local selectedRarities: { [string]: boolean } = {
		Common = true,
		Uncommon = true,
	}

	local function render()
		local profile = UIComponents.GetProfile()
		if not profile then
			closeActivePopup()
			return
		end

		local isUnitsMode = (activeTab == "Units")
		local title = if isUnitsMode then "QUICK DELETE UNITS" else "QUICK SALVAGE GEAR"
		local _, content = createPopupShell("QuickClear", title, 450, 350, Color3.fromRGB(239, 68, 68))
		activePopupRefreshFn = render

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, 0, 0, 34)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = UITheme.Fonts.Secondary
		descLbl.Text = if isUnitsMode
			then "Select rarities to mass-delete.\nLocked units and Active Squad members are safely skipped."
			else "Select rarities to mass-salvage for Gold & Ores.\nLocked items and equipped gear are safely skipped."
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = UITheme.Colors.TextMuted
		descLbl.TextSize = 12
		descLbl.TextWrapped = true
		descLbl.ZIndex = 94
		descLbl.Parent = content

		local raritiesToShow: { string } = if isUnitsMode
			then { "Common", "Uncommon", "Rare", "Epic" }
			else { "Rare", "Epic", "Mythical" }

		local togglePanel = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 146), UDim2.fromOffset(0, 42))
		togglePanel.ZIndex = 94

		local tGrid = Instance.new("UIGridLayout")
		tGrid.CellSize = UDim2.fromOffset(192, 54)
		tGrid.CellPadding = UDim2.fromOffset(10, 10)
		tGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		tGrid.VerticalAlignment = Enum.VerticalAlignment.Center
		tGrid.Parent = togglePanel

		local summaryLbl = Instance.new("TextLabel")
		summaryLbl.Position = UDim2.fromOffset(0, 196)
		summaryLbl.Size = UDim2.new(1, 0, 0, 34)
		summaryLbl.BackgroundTransparency = 1
		summaryLbl.Font = UITheme.Fonts.Primary
		summaryLbl.TextColor3 = UITheme.Colors.TextGold
		summaryLbl.TextSize = 15
		summaryLbl.ZIndex = 95
		summaryLbl.Parent = content
		UIComponents.ApplyTextStroke(summaryLbl, 1.8)

		local executeBtn: UIComponents.GlossyButtonHandle? = nil

		local function collectMatchingGUIDs(): ({ string }, number)
			local guids: { string } = {}
			local estGold = 0
			if isUnitsMode then
				local squadMap = getActiveSquadIndexMap(profile)
				for guid, unit in pairs(profile.Units) do
					if not unit.IsLocked and squadMap[guid] == nil then
						local def = GameConfig.Units[unit.UnitId]
						if def and selectedRarities[def.Rarity] then
							table.insert(guids, guid)
						end
					end
				end
			else
				for guid, equip in pairs(profile.Equipments) do
					if not equip.IsLocked and equip.EquippedByUnitGUID == nil and selectedRarities[equip.Rarity] then
						table.insert(guids, guid)
						local ret = GameConfig.Forge.SalvageReturns[equip.Rarity]
						if ret then
							estGold += ret.Gold
						end
					end
				end
			end
			return guids, estGold
		end

		local function updateSummary()
			local guids, estGold = collectMatchingGUIDs()
			if isUnitsMode then
				summaryLbl.Text = string.format("Ready to Delete: %d unlocked Units", #guids)
				if executeBtn then
					executeBtn.SetText(string.format("Delete %d Units", #guids))
				end
			else
				summaryLbl.Text = string.format("Ready to Salvage: %d Items (+%s Gold + Ores)", #guids, UIComponents.FormatCommas(estGold))
				if executeBtn then
					executeBtn.SetText(string.format("Salvage %d Gear", #guids))
				end
			end
			if executeBtn then
				executeBtn.SetEnabled(#guids > 0)
			end
		end

		for i, rar in ipairs(raritiesToShow) do
			local vis = UITheme.GetRarityVisual(rar)
			local count = 0
			if isUnitsMode then
				local squadMap = getActiveSquadIndexMap(profile)
				for guid, unit in pairs(profile.Units) do
					if not unit.IsLocked and squadMap[guid] == nil then
						local def = GameConfig.Units[unit.UnitId]
						if def and def.Rarity == rar then
							count += 1
						end
					end
				end
			else
				for _, equip in pairs(profile.Equipments) do
					if not equip.IsLocked and equip.EquippedByUnitGUID == nil and equip.Rarity == rar then
						count += 1
					end
				end
			end

			local chip = Instance.new("TextButton")
			chip.LayoutOrder = i
			chip.BackgroundColor3 = UITheme.Colors.CardSurface
			chip.AutoButtonColor = false
			chip.Text = ""
			chip.ZIndex = 95
			chip.Parent = togglePanel

			local chCorner = Instance.new("UICorner")
			chCorner.CornerRadius = UDim.new(0, 10)
			chCorner.Parent = chip

			local chStroke = Instance.new("UIStroke")
			chStroke.Color = if selectedRarities[rar] then vis.Stroke else UITheme.Colors.RecessedBorder
			chStroke.Thickness = if selectedRarities[rar] then 2.6 else 1.5
			chStroke.Parent = chip

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(1, -42, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.Fonts.Primary
			lbl.Text = string.format("%s (%d)", rar, count)
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = vis.TextColor
			lbl.TextSize = 15
			lbl.ZIndex = 96
			lbl.Parent = chip
			UIComponents.ApplyTextStroke(lbl, 1.8)

			local checkBox = Instance.new("TextLabel")
			checkBox.AnchorPoint = Vector2.new(1, 0.5)
			checkBox.Position = UDim2.new(1, -10, 0.5, 0)
			checkBox.Size = UDim2.fromOffset(24, 24)
			checkBox.BackgroundColor3 = if selectedRarities[rar] then Color3.fromRGB(34, 197, 94) else UITheme.Colors.EmptySlot
			checkBox.Font = UITheme.Fonts.Primary
			checkBox.Text = if selectedRarities[rar] then "✓" else ""
			checkBox.TextColor3 = UITheme.Colors.TextWhite
			checkBox.TextSize = 15
			checkBox.ZIndex = 96
			checkBox.Parent = chip
			local cbCorner = Instance.new("UICorner")
			cbCorner.CornerRadius = UDim.new(0, 6)
			cbCorner.Parent = checkBox

			chip.Activated:Connect(function()
				selectedRarities[rar] = not selectedRarities[rar]
				chStroke.Color = if selectedRarities[rar] then vis.Stroke else UITheme.Colors.RecessedBorder
				chStroke.Thickness = if selectedRarities[rar] then 2.6 else 1.5
				checkBox.BackgroundColor3 = if selectedRarities[rar] then Color3.fromRGB(34, 197, 94) else UITheme.Colors.EmptySlot
				checkBox.Text = if selectedRarities[rar] then "✓" else ""
				updateSummary()
			end)
		end

		executeBtn = UIComponents.CreateGlossyButton({
			Parent = content,
			Text = if isUnitsMode then "Delete Units" else "Salvage Gear",
			Preset = if isUnitsMode then "Red" else "Orange",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.fromOffset(220, 44),
			TextSize = 16,
			ZIndex = 96,
			OnActivated = function()
				local guids = collectMatchingGUIDs()
				if #guids == 0 then
					return
				end
				runInventoryAction({
					Action = if isUnitsMode then "DeleteUnits" else "SalvageEquips",
					GUIDs = guids,
				}, function()
					closeActivePopup()
				end)
			end,
		})

		updateSummary()
	end

	render()
end

-- ============================================================================
-- RIGHT INSPECTOR REFRESH
-- ============================================================================
local function refreshInspector()
	local profile = UIComponents.GetProfile()
	local body = inspectorBody
	local empty = inspectorEmptyState
	if not body or not empty then
		return
	end

	local selectedGUID = UIComponents.GetSelectedUnitGUID()
	local unit = if profile and selectedGUID and profile.Units then profile.Units[selectedGUID] else nil
	if not profile or not unit then
		body.Visible = false
		empty.Visible = true
		currentRigRenderKey = ""
		if inspectorRigHolder then
			clearChildren(inspectorRigHolder)
		end
		return
	end

	body.Visible = true
	empty.Visible = false
	UIComponents.SetSelectedUnitGUID(unit.GUID)

	local def = GameConfig.Units[unit.UnitId]
	local rarity = if def then def.Rarity else "Common"
	local vis = UITheme.GetRarityVisual(rarity)

	local rigHolder = inspectorRigHolder
	if rigHolder then
		local rigKey = string.format("%s|%s|%s", unit.UnitId, tostring(unit.IsEvolved), unit.Potential)
		if rigKey ~= currentRigRenderKey then
			currentRigRenderKey = rigKey
			clearChildren(rigHolder)
			PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigHolder, unit.UnitId, unit.IsEvolved, unit.Potential)
		end
	end

	if inspectorNameLabel then
		inspectorNameLabel.Text = if def then string.upper(def.Name) else string.upper(unit.UnitId)
	end
	if inspectorRarityLabel then
		inspectorRarityLabel.Text = rarity
		if vis.IsRainbow then
			inspectorRarityLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			if not inspectorRarityGrad then
				inspectorRarityGrad = UIComponents.AttachRainbowGradient(inspectorRarityLabel)
			end
		else
			if inspectorRarityGrad then
				inspectorRarityGrad:Destroy()
				inspectorRarityGrad = nil
			end
			inspectorRarityLabel.TextColor3 = vis.TextColor
		end
	end
	if inspectorLevelLabel then
		inspectorLevelLabel.Text = string.format("Lv. %d", unit.Level)
	end
	if inspectorSubInfoLabel then
		inspectorSubInfoLabel.Text = string.format(
			"Pot: %s  •  DMG:%s  HP:%s  SPD:%s",
			unit.Potential,
			unit.StatRanks.Damage,
			unit.StatRanks.HP,
			unit.StatRanks.Speed
		)
	end

	-- 3 Stat Bars (HP, DMG, SPD)
	local stats = StatCalculator.CalculateUnitFinalStats(unit, profile)
	if statBarRefs then
		local hpRatio = math.clamp(math.log10(math.max(10, stats.MaxHP)) / 5.4, 0.18, 1.0)
		local dmgRatio = math.clamp(math.log10(math.max(5, stats.Damage)) / 4.8, 0.18, 1.0)
		local spdRatio = math.clamp(stats.Speed / 42, 0.20, 1.0)

		local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(statBarRefs.HP.Fill, tweenInfo, { Size = UDim2.fromScale(hpRatio, 1) }):Play()
		TweenService:Create(statBarRefs.DMG.Fill, tweenInfo, { Size = UDim2.fromScale(dmgRatio, 1) }):Play()
		TweenService:Create(statBarRefs.SPD.Fill, tweenInfo, { Size = UDim2.fromScale(spdRatio, 1) }):Play()

		statBarRefs.HP.ValueLabel.Text = UIComponents.FormatCompact(stats.MaxHP)
		statBarRefs.DMG.ValueLabel.Text = UIComponents.FormatCompact(stats.Damage)
		statBarRefs.SPD.ValueLabel.Text = string.format("%.1f", stats.Speed)
	end

	-- 4 Equipment Slots
	for _, slotRef in ipairs(gearSlotRefs) do
		local equipGUID = getUnitGearGUID(unit, slotRef.Slot)
		local equip = if equipGUID and profile.Equipments then profile.Equipments[equipGUID] else nil
		if equip then
			local eVis = UITheme.GetRarityVisual(equip.Rarity)
			slotRef.Button.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			slotRef.Gradient.Enabled = true
			slotRef.Gradient.Color = ColorSequence.new(eVis.BgTop, eVis.BgBottom)
			slotRef.Stroke.Color = eVis.Stroke
			slotRef.PlusLabel.Visible = false
			slotRef.EnhanceLabel.Visible = true
			slotRef.EnhanceLabel.Text = string.format("+%d", equip.EnhanceLevel)
			slotRef.IconHolder.Visible = true

			local renderKey = equip.Slot .. "|" .. equip.Rarity
			if slotRef.CurrentEquipKey ~= renderKey then
				slotRef.CurrentEquipKey = renderKey
				clearChildren(slotRef.IconHolder)
				PortraitAndIconRenderer.Attach3DIcon(slotRef.IconHolder, SLOT_ICON_MAP[equip.Slot])
			end
		else
			slotRef.Button.BackgroundColor3 = UITheme.Colors.EmptySlot
			slotRef.Gradient.Enabled = false
			slotRef.Stroke.Color = UITheme.Colors.LockedBorder
			slotRef.PlusLabel.Visible = true
			slotRef.EnhanceLabel.Visible = false
			slotRef.IconHolder.Visible = false
			if slotRef.CurrentEquipKey ~= "" then
				slotRef.CurrentEquipKey = ""
				clearChildren(slotRef.IconHolder)
			end
		end
	end

	-- 4 Bottom Action Buttons
	local squadMap = getActiveSquadIndexMap(profile)
	local isEquipped = squadMap[unit.GUID] ~= nil
	if btnEquipUnit then
		btnEquipUnit.SetText(if isEquipped then "Unequip" else "Equip")
		btnEquipUnit.SetPreset("Green")
	end

	if btnLockUnit then
		btnLockUnit.SetText(if unit.IsLocked then "Unlock" else "Lock")
		btnLockUnit.SetPreset("Gold")
	end

	if btnFeedEXP then
		btnFeedEXP.SetEnabled(unit.Level < GameConfig.ServerLimits.MaxUnitLevel)
		btnFeedEXP.SetPreset("Purple")
	end

	if btnEvolve then
		local canEverEvolve = (def ~= nil and def.EvolvesTo ~= nil and not unit.IsEvolved)
		if not canEverEvolve then
			btnEvolve.SetText(if unit.IsEvolved then "Max Evo" else "Evolve")
			btnEvolve.SetEnabled(false)
		else
			btnEvolve.SetText("Evolve")
			btnEvolve.SetEnabled(true)
			btnEvolve.SetPreset("HoloEvolve")
		end
	end
end

local function updateSelectionHighlight()
	local selectedGUID = UIComponents.GetSelectedUnitGUID()
	for guid, card in pairs(unitCards) do
		card.SelectionRing.Visible = (guid == selectedGUID)
	end
end

-- ============================================================================
-- LEFT INVENTORY GRID RENDERER (5 COLUMNS)
-- ============================================================================
local function createUnitCard(unit: Types.UnitInstance, layoutOrder: number): UnitCardHandle
	local def = GameConfig.Units[unit.UnitId]
	local rarity = if def then def.Rarity else "Common"
	local vis = UITheme.GetRarityVisual(rarity)

	local card = Instance.new("TextButton")
	card.Name = "UnitCard_" .. unit.GUID
	card.LayoutOrder = layoutOrder
	card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	card.BorderSizePixel = 0
	card.AutoButtonColor = false
	card.Text = ""
	card.ZIndex = 56
	card.Parent = gridScroll

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.UnitCard
	corner.Parent = card

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new(vis.BgTop, vis.BgBottom)
	bgGrad.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3.0
	if vis.IsRainbow then
		stroke.Color = Color3.fromRGB(255, 255, 255)
		UIComponents.AttachRainbowGradient(stroke)
	else
		stroke.Color = vis.Stroke
	end
	stroke.Parent = card

	-- Clipped portrait container
	local portraitClip = Instance.new("Frame")
	portraitClip.Name = "PortraitClip"
	portraitClip.Size = UDim2.fromScale(1, 1)
	portraitClip.BackgroundTransparency = 1
	portraitClip.ClipsDescendants = true
	portraitClip.ZIndex = 57
	portraitClip.Parent = card

	local clipCorner = Instance.new("UICorner")
	clipCorner.CornerRadius = UITheme.Corners.UnitCard
	clipCorner.Parent = portraitClip

	PortraitAndIconRenderer.AttachUnitBustPortrait(portraitClip, unit.UnitId, false)

	-- Inner highlight ring for selected card
	local selRing = Instance.new("Frame")
	selRing.Name = "SelectionRing"
	selRing.AnchorPoint = Vector2.new(0.5, 0.5)
	selRing.Position = UDim2.fromScale(0.5, 0.5)
	selRing.Size = UDim2.new(1, -4, 1, -4)
	selRing.BackgroundTransparency = 1
	selRing.Visible = false
	selRing.ZIndex = 60
	selRing.Parent = card

	local selCorner = Instance.new("UICorner")
	selCorner.CornerRadius = UDim.new(0, 8)
	selCorner.Parent = selRing

	local selStroke = Instance.new("UIStroke")
	selStroke.Color = Color3.fromRGB(255, 255, 255)
	selStroke.Thickness = 2.0
	selStroke.Parent = selRing

	-- Top-Left: Lv. X
	local lvLabel = Instance.new("TextLabel")
	lvLabel.Name = "LevelLabel"
	lvLabel.Position = UDim2.fromOffset(5, 3)
	lvLabel.Size = UDim2.fromOffset(52, 16)
	lvLabel.BackgroundTransparency = 1
	lvLabel.Font = UITheme.Fonts.Primary
	lvLabel.Text = string.format("Lv. %d", unit.Level)
	lvLabel.TextXAlignment = Enum.TextXAlignment.Left
	lvLabel.TextColor3 = UITheme.Colors.TextWhite
	lvLabel.TextSize = 13
	lvLabel.ZIndex = 62
	lvLabel.Parent = card
	UIComponents.ApplyTextStroke(lvLabel, 2.0)

	-- Top-Right: Potential S/A/B/C/D
	local potLabel = Instance.new("TextLabel")
	potLabel.Name = "PotentialLabel"
	potLabel.AnchorPoint = Vector2.new(1, 0)
	potLabel.Position = UDim2.new(1, -4, 0, -1)
	potLabel.Size = UDim2.fromOffset(26, 26)
	potLabel.BackgroundTransparency = 1
	potLabel.Font = UITheme.Fonts.Primary
	potLabel.Text = unit.Potential
	potLabel.TextXAlignment = Enum.TextXAlignment.Right
	potLabel.TextSize = 23
	potLabel.ZIndex = 62
	potLabel.Parent = card
	UIComponents.ApplyTextStroke(potLabel, 2.5)

	local potGrad: UIGradient? = nil
	if unit.Potential == "S" then
		potLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		local grad = Instance.new("UIGradient")
		grad.Rotation = 105
		grad.Color = UITheme.HoloSSequence
		grad.Parent = potLabel
		potGrad = grad
	else
		potLabel.TextColor3 = UITheme.PotentialColors[unit.Potential] or UITheme.Colors.TextWhite
	end

	-- Equipped bright green pill badge below Lv. X
	local eqBadge = Instance.new("Frame")
	eqBadge.Name = "EquippedBadge"
	eqBadge.Position = UDim2.fromOffset(4, 20)
	eqBadge.Size = UDim2.fromOffset(52, 13)
	eqBadge.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	eqBadge.BorderSizePixel = 0
	eqBadge.Visible = false
	eqBadge.ZIndex = 62
	eqBadge.Parent = card

	local eqCorner = Instance.new("UICorner")
	eqCorner.CornerRadius = UITheme.Corners.Pill
	eqCorner.Parent = eqBadge

	local eqStroke = Instance.new("UIStroke")
	eqStroke.Color = UITheme.Stroke.TextDark
	eqStroke.Thickness = 1.5
	eqStroke.Parent = eqBadge

	local eqText = Instance.new("TextLabel")
	eqText.Size = UDim2.fromScale(1, 1)
	eqText.BackgroundTransparency = 1
	eqText.Font = UITheme.Fonts.Primary
	eqText.Text = "EQUIPPED"
	eqText.TextColor3 = UITheme.Colors.TextWhite
	eqText.TextSize = 8
	eqText.ZIndex = 63
	eqText.Parent = eqBadge
	UIComponents.ApplyTextStroke(eqText, 1.2)

	-- Bottom-Left (above stars): Small Padlock icon
	local lockFrame = Instance.new("Frame")
	lockFrame.Name = "LockIcon"
	lockFrame.AnchorPoint = Vector2.new(0, 1)
	lockFrame.Position = UDim2.new(0, 4, 1, -18)
	lockFrame.Size = UDim2.fromOffset(18, 18)
	lockFrame.BackgroundTransparency = 1
	lockFrame.Visible = false
	lockFrame.ZIndex = 62
	lockFrame.Parent = card
	PortraitAndIconRenderer.Attach3DIcon(lockFrame, "Padlock")

	-- Bottom-Center: 5 Stars row
	local starRow = Instance.new("Frame")
	starRow.Name = "StarsRow"
	starRow.AnchorPoint = Vector2.new(0.5, 1)
	starRow.Position = UDim2.new(0.5, 0, 1, -3)
	starRow.Size = UDim2.new(1, -8, 0, 15)
	starRow.BackgroundTransparency = 1
	starRow.ZIndex = 62
	starRow.Parent = card

	local starLayout = Instance.new("UIListLayout")
	starLayout.FillDirection = Enum.FillDirection.Horizontal
	starLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	starLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	starLayout.Padding = UDim.new(0, 1)
	starLayout.Parent = starRow

	for s = 1, 5 do
		local starLbl = Instance.new("TextLabel")
		starLbl.LayoutOrder = s
		starLbl.Size = UDim2.fromOffset(14, 15)
		starLbl.BackgroundTransparency = 1
		starLbl.Font = UITheme.Fonts.Secondary
		starLbl.Text = "★"
		starLbl.TextColor3 = if s <= vis.Stars then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(55, 65, 81)
		starLbl.TextSize = 14
		starLbl.ZIndex = 63
		starLbl.Parent = starRow
		UIComponents.ApplyTextStroke(starLbl, 1.4)
	end

	card.Activated:Connect(function()
		playSFX("Click")
		UIComponents.SetSelectedUnitGUID(unit.GUID)
		updateSelectionHighlight()
		refreshInspector()
	end)

	return {
		Root = card,
		UnitId = unit.UnitId,
		Rarity = rarity,
		Potential = unit.Potential,
		LevelLabel = lvLabel,
		PotentialLabel = potLabel,
		PotentialGrad = potGrad,
		LockFrame = lockFrame,
		EquippedBadge = eqBadge,
		SelectionRing = selRing,
	}
end

local function createEquipCard(equip: Types.EquipmentInstance, layoutOrder: number): EquipCardHandle
	local vis = UITheme.GetRarityVisual(equip.Rarity)

	local card = Instance.new("TextButton")
	card.Name = "EquipCard_" .. equip.GUID
	card.LayoutOrder = layoutOrder
	card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	card.BorderSizePixel = 0
	card.AutoButtonColor = false
	card.Text = ""
	card.ZIndex = 56
	card.Parent = gridScroll

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.UnitCard
	corner.Parent = card

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(vis.BgTop, vis.BgBottom)
	grad.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = vis.Stroke
	stroke.Thickness = 3.0
	stroke.Parent = card

	local iconHolder = Instance.new("Frame")
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.Position = UDim2.fromScale(0.5, 0.47)
	iconHolder.Size = UDim2.fromOffset(58, 58)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 58
	iconHolder.Parent = card
	PortraitAndIconRenderer.Attach3DIcon(iconHolder, SLOT_ICON_MAP[equip.Slot])

	local enhLabel = Instance.new("TextLabel")
	enhLabel.Position = UDim2.fromOffset(5, 3)
	enhLabel.Size = UDim2.fromOffset(42, 16)
	enhLabel.BackgroundTransparency = 1
	enhLabel.Font = UITheme.Fonts.Primary
	enhLabel.Text = string.format("+%d", equip.EnhanceLevel)
	enhLabel.TextXAlignment = Enum.TextXAlignment.Left
	enhLabel.TextColor3 = UITheme.Colors.TextGold
	enhLabel.TextSize = 14
	enhLabel.ZIndex = 61
	enhLabel.Parent = card
	UIComponents.ApplyTextStroke(enhLabel, 2.0)

	local lockFrame = Instance.new("Frame")
	lockFrame.AnchorPoint = Vector2.new(1, 0)
	lockFrame.Position = UDim2.new(1, -4, 0, 4)
	lockFrame.Size = UDim2.fromOffset(18, 18)
	lockFrame.BackgroundTransparency = 1
	lockFrame.Visible = equip.IsLocked == true
	lockFrame.ZIndex = 61
	lockFrame.Parent = card
	PortraitAndIconRenderer.Attach3DIcon(lockFrame, "Padlock")

	local eqBadge = Instance.new("Frame")
	eqBadge.Position = UDim2.fromOffset(4, 21)
	eqBadge.Size = UDim2.fromOffset(48, 12)
	eqBadge.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	eqBadge.Visible = equip.EquippedByUnitGUID ~= nil
	eqBadge.ZIndex = 61
	eqBadge.Parent = card
	local eqCorner = Instance.new("UICorner")
	eqCorner.CornerRadius = UITheme.Corners.Pill
	eqCorner.Parent = eqBadge
	local eqStroke = Instance.new("UIStroke")
	eqStroke.Color = UITheme.Stroke.TextDark
	eqStroke.Thickness = 1.4
	eqStroke.Parent = eqBadge
	local eqTxt = Instance.new("TextLabel")
	eqTxt.Size = UDim2.fromScale(1, 1)
	eqTxt.BackgroundTransparency = 1
	eqTxt.Font = UITheme.Fonts.Primary
	eqTxt.Text = "EQUIPPED"
	eqTxt.TextColor3 = UITheme.Colors.TextWhite
	eqTxt.TextSize = 7
	eqTxt.ZIndex = 62
	eqTxt.Parent = eqBadge
	UIComponents.ApplyTextStroke(eqTxt, 1.1)

	local statLabel = Instance.new("TextLabel")
	statLabel.AnchorPoint = Vector2.new(0.5, 1)
	statLabel.Position = UDim2.new(0.5, 0, 1, -4)
	statLabel.Size = UDim2.new(1, -8, 0, 15)
	statLabel.BackgroundTransparency = 1
	statLabel.Font = UITheme.Fonts.Primary
	statLabel.Text = getEquipmentStatLine(equip)
	statLabel.TextColor3 = UITheme.Colors.TextWhite
	statLabel.TextSize = 11
	statLabel.ZIndex = 61
	statLabel.Parent = card
	UIComponents.ApplyTextStroke(statLabel, 1.7)

	card.Activated:Connect(function()
		playSFX("Click")
		openEquipmentDetailPopup(equip.GUID)
	end)

	return {
		Root = card,
		EquipId = equip.EquipId,
		Slot = equip.Slot,
		Rarity = equip.Rarity,
		EnhanceLabel = enhLabel,
		StatLabel = statLabel,
		LockFrame = lockFrame,
		EquippedBadge = eqBadge,
	}
end

local function clearUnitCards()
	for _, handle in pairs(unitCards) do
		handle.Root:Destroy()
	end
	table.clear(unitCards)
end

local function clearEquipCards()
	for _, handle in pairs(equipCards) do
		handle.Root:Destroy()
	end
	table.clear(equipCards)
end

local function refreshTabHeaders(profile: Types.PlayerProfileData?)
	local unitCount = if profile then countDict(profile.Units) else 0
	local maxUnits = if profile then getMaxUnitCapacity(profile) else GameConfig.ServerLimits.DefaultUnitBagCapacity
	local equipCount = if profile then countDict(profile.Equipments) else 0
	local maxEquips = GameConfig.ServerLimits.DefaultEquipBagCapacity

	if unitsTabLabel then
		unitsTabLabel.Text = string.format("Units (%d/%d)", unitCount, maxUnits)
		unitsTabLabel.TextColor3 = if activeTab == "Units" then UITheme.Colors.TextWhite else UITheme.Colors.TextMuted
	end
	if unitsTabUnderline then
		unitsTabUnderline.Visible = (activeTab == "Units")
	end

	if equipTabLabel then
		equipTabLabel.Text = string.format("Equipment (%d/%d)", equipCount, maxEquips)
		equipTabLabel.TextColor3 = if activeTab == "Equipment" then UITheme.Colors.TextWhite else UITheme.Colors.TextMuted
	end
	if equipTabUnderline then
		equipTabUnderline.Visible = (activeTab == "Equipment")
	end

	if quickActionBtn then
		if activeTab == "Units" then
			quickActionBtn.SetText("Delete")
			quickActionBtn.SetPreset("Red")
		else
			quickActionBtn.SetText("Salvage")
			quickActionBtn.SetPreset("Orange")
		end
	end

	if presetsBtn and profile then
		local squadCount = if profile.ActiveSquad then #profile.ActiveSquad else 0
		presetsBtn.SetText(string.format("Presets (%d/%d)", squadCount, getMaxSquadSlots(profile)))
	end
end

local function refreshGrid()
	local scroll = gridScroll
	if not scroll then
		return
	end

	local profile = UIComponents.GetProfile()
	refreshTabHeaders(profile)

	if not profile then
		clearUnitCards()
		clearEquipCards()
		return
	end

	if activeTab == "Units" then
		clearEquipCards()
		local sorted = getSortedUnits(profile)
		local squadMap = getActiveSquadIndexMap(profile)
		local seen: { [string]: boolean } = {}
		local selectedGUID = UIComponents.GetSelectedUnitGUID()

		for idx, unit in ipairs(sorted) do
			seen[unit.GUID] = true
			local def = GameConfig.Units[unit.UnitId]
			local rarity = if def then def.Rarity else "Common"
			local existing: UnitCardHandle? = unitCards[unit.GUID]

			if existing and (existing.UnitId ~= unit.UnitId or existing.Rarity ~= rarity) then
				existing.Root:Destroy()
				existing = nil
				unitCards[unit.GUID] = nil
			end

			local cardHandle: UnitCardHandle
			if existing then
				cardHandle = existing
			else
				cardHandle = createUnitCard(unit, idx)
				unitCards[unit.GUID] = cardHandle
			end

			cardHandle.Root.LayoutOrder = idx
			cardHandle.LevelLabel.Text = string.format("Lv. %d", unit.Level)
			cardHandle.LockFrame.Visible = (unit.IsLocked == true)
			cardHandle.EquippedBadge.Visible = (squadMap[unit.GUID] ~= nil)
			cardHandle.SelectionRing.Visible = (unit.GUID == selectedGUID)

			if cardHandle.Potential ~= unit.Potential then
				cardHandle.Potential = unit.Potential
				cardHandle.PotentialLabel.Text = unit.Potential
				if unit.Potential == "S" then
					cardHandle.PotentialLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
					if not cardHandle.PotentialGrad then
						local grad = Instance.new("UIGradient")
						grad.Rotation = 105
						grad.Color = UITheme.HoloSSequence
						grad.Parent = cardHandle.PotentialLabel
						cardHandle.PotentialGrad = grad
					end
				else
					if cardHandle.PotentialGrad then
						cardHandle.PotentialGrad:Destroy()
						cardHandle.PotentialGrad = nil
					end
					cardHandle.PotentialLabel.TextColor3 = UITheme.PotentialColors[unit.Potential] or UITheme.Colors.TextWhite
				end
			end
		end

		for guid, handle in pairs(unitCards) do
			if not seen[guid] then
				handle.Root:Destroy()
				unitCards[guid] = nil
			end
		end
	else
		clearUnitCards()
		local sortedEquips = getSortedEquipments(profile, UIComponents.GetSelectedUnitGUID())
		local seen: { [string]: boolean } = {}

		for idx, equip in ipairs(sortedEquips) do
			seen[equip.GUID] = true
			local existing: EquipCardHandle? = equipCards[equip.GUID]

			if existing and (existing.Slot ~= equip.Slot or existing.Rarity ~= equip.Rarity) then
				existing.Root:Destroy()
				existing = nil
				equipCards[equip.GUID] = nil
			end

			local cardHandle: EquipCardHandle
			if existing then
				cardHandle = existing
			else
				cardHandle = createEquipCard(equip, idx)
				equipCards[equip.GUID] = cardHandle
			end

			cardHandle.Root.LayoutOrder = idx
			cardHandle.EnhanceLabel.Text = string.format("+%d", equip.EnhanceLevel)
			cardHandle.StatLabel.Text = getEquipmentStatLine(equip)
			cardHandle.LockFrame.Visible = (equip.IsLocked == true)
			cardHandle.EquippedBadge.Visible = (equip.EquippedByUnitGUID ~= nil)
		end

		for guid, handle in pairs(equipCards) do
			if not seen[guid] then
				handle.Root:Destroy()
				equipCards[guid] = nil
			end
		end
	end
end

local function refreshAll()
	refreshGrid()
	refreshInspector()
	if activePopupOverlay and activePopupOverlay.Parent and activePopupRefreshFn then
		activePopupRefreshFn()
	end
end

local function switchTab(tab: TabMode)
	if activeTab == tab then
		return
	end
	activeTab = tab
	playSFX("Click")
	refreshGrid()
end

-- ============================================================================
-- UI CONSTRUCTION
-- ============================================================================
local function buildUI()
	local shell = UIComponents.CreateModalShell({
		ModalId = "Units",
		Title = "UNITS",
		GlowTheme = "Units",
		HeaderStyle = "SlantedRedLeft",
		Size = UDim2.fromOffset(920, 540),
		OnOpened = function(context: any?)
			if type(context) == "table" then
				if context.Tab == "Equipment" then
					activeTab = "Equipment"
				elseif context.Tab == "Units" then
					activeTab = "Units"
				end
				if type(context.UnitGUID) == "string" then
					UIComponents.SetSelectedUnitGUID(context.UnitGUID)
				end
			end
			refreshAll()
		end,
		OnClosed = function()
			closeActivePopup()
		end,
	})
	modalShell = shell

	local content = shell.ContentArea

	-- ------------------------------------------------------------------------
	-- LEFT COLUMN (62% Width RecessedPanel)
	-- ------------------------------------------------------------------------
	local leftPanel = UIComponents.CreateRecessedPanel(
		content,
		UDim2.new(0.62, 0, 1, 0),
		UDim2.fromScale(0, 0)
	)
	leftPanel.Name = "InventoryLeftPanel"
	leftPanel.ZIndex = 53

	local tabHeader = Instance.new("Frame")
	tabHeader.Name = "TabHeaderRow"
	tabHeader.Size = UDim2.new(1, 0, 0, 46)
	tabHeader.BackgroundTransparency = 1
	tabHeader.ZIndex = 54
	tabHeader.Parent = leftPanel

	local dividerLine = Instance.new("Frame")
	dividerLine.Name = "TabDivider"
	dividerLine.Position = UDim2.new(0, 12, 1, -2)
	dividerLine.Size = UDim2.new(1, -24, 0, 2)
	dividerLine.BackgroundColor3 = UITheme.Colors.RecessedBorder
	dividerLine.BorderSizePixel = 0
	dividerLine.ZIndex = 54
	dividerLine.Parent = tabHeader

	local function createUnderlineTab(name: string, text: string, posX: number, widthPx: number, targetTab: TabMode): (TextButton, TextLabel, Frame)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Position = UDim2.fromOffset(posX, 4)
		btn.Size = UDim2.fromOffset(widthPx, 40)
		btn.BackgroundTransparency = 1
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 55
		btn.Parent = tabHeader

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 1, -4)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = text
		lbl.TextColor3 = UITheme.Colors.TextWhite
		lbl.TextSize = 15
		lbl.ZIndex = 56
		lbl.Parent = btn
		UIComponents.ApplyTextStroke(lbl, 2.0)

		local underline = Instance.new("Frame")
		underline.Name = "CyanUnderline"
		underline.AnchorPoint = Vector2.new(0.5, 1)
		underline.Position = UDim2.new(0.5, 0, 1, 0)
		underline.Size = UDim2.new(1, -4, 0, 3)
		underline.BackgroundColor3 = UITheme.Colors.ActiveCyanUnderline
		underline.BorderSizePixel = 0
		underline.ZIndex = 57
		underline.Parent = btn

		local uCorner = Instance.new("UICorner")
		uCorner.CornerRadius = UITheme.Corners.Pill
		uCorner.Parent = underline

		local glowBar = Instance.new("Frame")
		glowBar.AnchorPoint = Vector2.new(0.5, 0.5)
		glowBar.Position = UDim2.fromScale(0.5, 0.5)
		glowBar.Size = UDim2.new(1, 6, 1, 4)
		glowBar.BackgroundColor3 = UITheme.Colors.ActiveCyanUnderline
		glowBar.BackgroundTransparency = 0.72
		glowBar.BorderSizePixel = 0
		glowBar.ZIndex = 56
		glowBar.Parent = underline
		local gCorner = Instance.new("UICorner")
		gCorner.CornerRadius = UITheme.Corners.Pill
		gCorner.Parent = glowBar

		btn.Activated:Connect(function()
			switchTab(targetTab)
		end)

		return btn, lbl, underline
	end

	unitsTabBtn, unitsTabLabel, unitsTabUnderline = createUnderlineTab("UnitsTab", "Units (0/150)", 10, 136, "Units")
	equipTabBtn, equipTabLabel, equipTabUnderline = createUnderlineTab("EquipmentTab", "Equipment (0/100)", 150, 176, "Equipment")

	local topRightActions = Instance.new("Frame")
	topRightActions.Name = "TabQuickActions"
	topRightActions.AnchorPoint = Vector2.new(1, 0.5)
	topRightActions.Position = UDim2.new(1, -12, 0.5, -1)
	topRightActions.Size = UDim2.fromOffset(180, 30)
	topRightActions.BackgroundTransparency = 1
	topRightActions.ZIndex = 55
	topRightActions.Parent = tabHeader

	local trLayout = Instance.new("UIListLayout")
	trLayout.FillDirection = Enum.FillDirection.Horizontal
	trLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	trLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	trLayout.Padding = UDim.new(0, 6)
	trLayout.Parent = topRightActions

	presetsBtn = UIComponents.CreateGlossyButton({
		Parent = topRightActions,
		Name = "PresetsButton",
		Text = "Presets (0/2)",
		Preset = "Blue",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(98, 28),
		TextSize = 11,
		CornerRadius = UDim.new(0, 8),
		ZIndex = 56,
		OnActivated = function()
			playSFX("Click")
			openSquadPresetsPopup()
		end,
	})

	quickActionBtn = UIComponents.CreateGlossyButton({
		Parent = topRightActions,
		Name = "QuickClearButton",
		Text = "Delete",
		Preset = "Red",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(72, 28),
		TextSize = 11,
		CornerRadius = UDim.new(0, 8),
		ZIndex = 56,
		OnActivated = function()
			playSFX("Click")
			openQuickClearPopup()
		end,
	})

	-- 5-Column Scrolling Grid
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "InventoryGridScroll"
	scroll.Position = UDim2.fromOffset(8, 50)
	scroll.Size = UDim2.new(1, -16, 1, -58)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Color3.fromRGB(71, 85, 105)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ZIndex = 55
	scroll.Parent = leftPanel
	gridScroll = scroll

	local scrollPad = Instance.new("UIPadding")
	scrollPad.PaddingTop = UDim.new(0, 6)
	scrollPad.PaddingBottom = UDim.new(0, 8)
	scrollPad.PaddingLeft = UDim.new(0, 6)
	scrollPad.PaddingRight = UDim.new(0, 12)
	scrollPad.Parent = scroll

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(94, 94)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.FillDirection = Enum.FillDirection.Horizontal
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	-- ------------------------------------------------------------------------
	-- RIGHT COLUMN (36% Width RecessedPanel — Unit Inspector)
	-- ------------------------------------------------------------------------
	local rightPanel = UIComponents.CreateRecessedPanel(
		content,
		UDim2.new(0.36, 0, 1, 0),
		UDim2.new(0.64, 0, 0, 0)
	)
	rightPanel.Name = "UnitInspectorPanel"
	rightPanel.ZIndex = 53

	local inspectorHeader = Instance.new("TextLabel")
	inspectorHeader.Name = "InspectorTitle"
	inspectorHeader.Position = UDim2.fromOffset(0, 8)
	inspectorHeader.Size = UDim2.new(1, 0, 0, 26)
	inspectorHeader.BackgroundTransparency = 1
	inspectorHeader.Font = UITheme.Fonts.Primary
	inspectorHeader.Text = "Unit Inspector"
	inspectorHeader.TextColor3 = UITheme.Colors.TextWhite
	inspectorHeader.TextSize = 21
	inspectorHeader.ZIndex = 55
	inspectorHeader.Parent = rightPanel
	UIComponents.ApplyTextStroke(inspectorHeader, 2.4)

	local emptyFrame = Instance.new("Frame")
	emptyFrame.Name = "InspectorEmptyState"
	emptyFrame.Position = UDim2.fromOffset(16, 48)
	emptyFrame.Size = UDim2.new(1, -32, 1, -64)
	emptyFrame.BackgroundTransparency = 1
	emptyFrame.Visible = true
	emptyFrame.ZIndex = 55
	emptyFrame.Parent = rightPanel
	inspectorEmptyState = emptyFrame

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.fromScale(1, 1)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Font = UITheme.Fonts.Primary
	emptyLbl.Text = "No Units Owned Yet.\n\nVisit an Egg Pedestal to summon your first Anime Hero!"
	emptyLbl.TextColor3 = UITheme.Colors.TextMuted
	emptyLbl.TextSize = 17
	emptyLbl.TextWrapped = true
	emptyLbl.ZIndex = 56
	emptyLbl.Parent = emptyFrame

	local body = Instance.new("Frame")
	body.Name = "InspectorBody"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.Visible = false
	body.ZIndex = 54
	body.Parent = rightPanel
	inspectorBody = body

	-- Full-Body 3D Rig Pedestal
	local rigHolder = Instance.new("Frame")
	rigHolder.Name = "FullBodyRigHolder"
	rigHolder.Position = UDim2.fromOffset(10, 34)
	rigHolder.Size = UDim2.new(1, -20, 0, 178)
	rigHolder.BackgroundTransparency = 1
	rigHolder.ZIndex = 55
	rigHolder.Parent = body
	inspectorRigHolder = rigHolder

	-- Name / Rarity / Level Block
	local infoBlock = Instance.new("Frame")
	infoBlock.Name = "UnitNameBlock"
	infoBlock.Position = UDim2.fromOffset(14, 214)
	infoBlock.Size = UDim2.new(1, -28, 0, 48)
	infoBlock.BackgroundTransparency = 1
	infoBlock.ZIndex = 55
	infoBlock.Parent = body

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "UnitName"
	nameLbl.Position = UDim2.fromOffset(0, 0)
	nameLbl.Size = UDim2.new(0.70, 0, 0, 26)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = UITheme.Fonts.Primary
	nameLbl.Text = "SON GOKU"
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = UITheme.Colors.TextWhite
	nameLbl.TextSize = 21
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.ZIndex = 56
	nameLbl.Parent = infoBlock
	UIComponents.ApplyTextStroke(nameLbl, 2.4)
	inspectorNameLabel = nameLbl

	local rarityLbl = Instance.new("TextLabel")
	rarityLbl.Name = "UnitRarity"
	rarityLbl.Position = UDim2.fromOffset(0, 24)
	rarityLbl.Size = UDim2.new(0.45, 0, 0, 18)
	rarityLbl.BackgroundTransparency = 1
	rarityLbl.Font = UITheme.Fonts.Primary
	rarityLbl.Text = "Legendary"
	rarityLbl.TextXAlignment = Enum.TextXAlignment.Left
	rarityLbl.TextColor3 = UITheme.Colors.TextGold
	rarityLbl.TextSize = 14
	rarityLbl.ZIndex = 56
	rarityLbl.Parent = infoBlock
	UIComponents.ApplyTextStroke(rarityLbl, 2.0)
	inspectorRarityLabel = rarityLbl

	local lvLbl = Instance.new("TextLabel")
	lvLbl.Name = "UnitLevel"
	lvLbl.Position = UDim2.new(0.68, 0, 0, 2)
	lvLbl.Size = UDim2.new(0.32, 0, 0, 24)
	lvLbl.BackgroundTransparency = 1
	lvLbl.Font = UITheme.Fonts.Primary
	lvLbl.Text = "Lv. 50"
	lvLbl.TextXAlignment = Enum.TextXAlignment.Right
	lvLbl.TextColor3 = UITheme.Colors.TextWhite
	lvLbl.TextSize = 19
	lvLbl.ZIndex = 56
	lvLbl.Parent = infoBlock
	UIComponents.ApplyTextStroke(lvLbl, 2.2)
	inspectorLevelLabel = lvLbl

	local subInfoLbl = Instance.new("TextLabel")
	subInfoLbl.Name = "UnitSubInfo"
	subInfoLbl.Position = UDim2.new(0.42, 0, 0, 25)
	subInfoLbl.Size = UDim2.new(0.58, 0, 0, 16)
	subInfoLbl.BackgroundTransparency = 1
	subInfoLbl.Font = UITheme.Fonts.Secondary
	subInfoLbl.Text = "Pot: S"
	subInfoLbl.TextXAlignment = Enum.TextXAlignment.Right
	subInfoLbl.TextColor3 = UITheme.Colors.TextMuted
	subInfoLbl.TextSize = 10
	subInfoLbl.ZIndex = 56
	subInfoLbl.Parent = infoBlock
	inspectorSubInfoLabel = subInfoLbl

	-- 3 Horizontal Glossy Stat Bars (HP, DMG, SPD)
	local statsContainer = Instance.new("Frame")
	statsContainer.Name = "StatBars"
	statsContainer.Position = UDim2.fromOffset(14, 266)
	statsContainer.Size = UDim2.new(1, -28, 0, 68)
	statsContainer.BackgroundTransparency = 1
	statsContainer.ZIndex = 55
	statsContainer.Parent = body

	local function createStatBarRow(statName: string, rowIndex: number, startColor: Color3, endColor: Color3): StatBarRefs
		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(0, (rowIndex - 1) * 24)
		row.Size = UDim2.new(1, 0, 0, 20)
		row.BackgroundTransparency = 1
		row.ZIndex = 55
		row.Parent = statsContainer

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(44, 20)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = statName
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = UITheme.Colors.TextWhite
		lbl.TextSize = 15
		lbl.ZIndex = 56
		lbl.Parent = row
		UIComponents.ApplyTextStroke(lbl, 2.0)

		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(46, 2)
		track.Size = UDim2.new(1, -46, 0, 16)
		track.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.ZIndex = 56
		track.Parent = row

		local tCorner = Instance.new("UICorner")
		tCorner.CornerRadius = UITheme.Corners.Pill
		tCorner.Parent = track

		local tStroke = Instance.new("UIStroke")
		tStroke.Color = Color3.fromRGB(45, 55, 76)
		tStroke.Thickness = 1.6
		tStroke.Parent = track

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0.5, 1)
		fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		fill.BorderSizePixel = 0
		fill.ZIndex = 57
		fill.Parent = track

		local fCorner = Instance.new("UICorner")
		fCorner.CornerRadius = UITheme.Corners.Pill
		fCorner.Parent = fill

		local fGrad = Instance.new("UIGradient")
		fGrad.Color = ColorSequence.new(startColor, endColor)
		fGrad.Parent = fill

		local gloss = Instance.new("Frame")
		gloss.Position = UDim2.fromOffset(2, 1)
		gloss.Size = UDim2.new(1, -4, 0.45, 0)
		gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		gloss.BackgroundTransparency = 0.78
		gloss.BorderSizePixel = 0
		gloss.ZIndex = 58
		gloss.Parent = fill
		local gCorner = Instance.new("UICorner")
		gCorner.CornerRadius = UITheme.Corners.Pill
		gCorner.Parent = gloss

		local valLbl = Instance.new("TextLabel")
		valLbl.Position = UDim2.fromOffset(6, 0)
		valLbl.Size = UDim2.new(1, -14, 1, 0)
		valLbl.BackgroundTransparency = 1
		valLbl.Font = UITheme.Fonts.Primary
		valLbl.Text = "0"
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.TextColor3 = UITheme.Colors.TextWhite
		valLbl.TextSize = 11
		valLbl.ZIndex = 59
		valLbl.Parent = track
		UIComponents.ApplyTextStroke(valLbl, 1.5)

		return {
			Fill = fill,
			ValueLabel = valLbl,
		}
	end

	statBarRefs = {
		HP = createStatBarRow("HP", 1, UITheme.Colors.StatHPStart, UITheme.Colors.StatHPEnd),
		DMG = createStatBarRow("DMG", 2, UITheme.Colors.StatDMGStart, UITheme.Colors.StatDMGEnd),
		SPD = createStatBarRow("SPD", 3, UITheme.Colors.StatSPDStart, UITheme.Colors.StatSPDEnd),
	}

	-- 4 Equipment Slots Row (Weapon, Armor, Boots, Necklace)
	local gearRow = Instance.new("Frame")
	gearRow.Name = "GearSlotsRow"
	gearRow.Position = UDim2.fromOffset(14, 342)
	gearRow.Size = UDim2.new(1, -28, 0, 64)
	gearRow.BackgroundTransparency = 1
	gearRow.ZIndex = 55
	gearRow.Parent = body

	local gearLayout = Instance.new("UIListLayout")
	gearLayout.FillDirection = Enum.FillDirection.Horizontal
	gearLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gearLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	gearLayout.Padding = UDim.new(0, 10)
	gearLayout.Parent = gearRow

	table.clear(gearSlotRefs)
	for i, slot in ipairs(SLOT_LIST) do
		local slotBtn = Instance.new("TextButton")
		slotBtn.Name = "GearSlot_" .. slot
		slotBtn.LayoutOrder = i
		slotBtn.Size = UDim2.fromOffset(64, 64)
		slotBtn.BackgroundColor3 = UITheme.Colors.EmptySlot
		slotBtn.BorderSizePixel = 0
		slotBtn.AutoButtonColor = false
		slotBtn.Text = ""
		slotBtn.ZIndex = 56
		slotBtn.Parent = gearRow

		local sCorner = Instance.new("UICorner")
		sCorner.CornerRadius = UITheme.Corners.UnitCard
		sCorner.Parent = slotBtn

		local sGrad = Instance.new("UIGradient")
		sGrad.Rotation = 90
		sGrad.Enabled = false
		sGrad.Parent = slotBtn

		local sStroke = Instance.new("UIStroke")
		sStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		sStroke.Color = UITheme.Colors.LockedBorder
		sStroke.Thickness = 2.2
		sStroke.Parent = slotBtn

		local iconHolder = Instance.new("Frame")
		iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		iconHolder.Position = UDim2.fromScale(0.5, 0.5)
		iconHolder.Size = UDim2.fromOffset(48, 48)
		iconHolder.BackgroundTransparency = 1
		iconHolder.Visible = false
		iconHolder.ZIndex = 57
		iconHolder.Parent = slotBtn

		local plusLbl = Instance.new("TextLabel")
		plusLbl.Size = UDim2.fromScale(1, 1)
		plusLbl.BackgroundTransparency = 1
		plusLbl.Font = UITheme.Fonts.Primary
		plusLbl.Text = "+"
		plusLbl.TextColor3 = Color3.fromRGB(100, 116, 139)
		plusLbl.TextSize = 28
		plusLbl.ZIndex = 57
		plusLbl.Parent = slotBtn

		local enhLbl = Instance.new("TextLabel")
		enhLbl.AnchorPoint = Vector2.new(1, 1)
		enhLbl.Position = UDim2.new(1, -4, 1, -2)
		enhLbl.Size = UDim2.fromOffset(30, 16)
		enhLbl.BackgroundTransparency = 1
		enhLbl.Font = UITheme.Fonts.Primary
		enhLbl.Text = "+0"
		enhLbl.TextXAlignment = Enum.TextXAlignment.Right
		enhLbl.TextColor3 = UITheme.Colors.TextGold
		enhLbl.TextSize = 12
		enhLbl.Visible = false
		enhLbl.ZIndex = 59
		enhLbl.Parent = slotBtn
		UIComponents.ApplyTextStroke(enhLbl, 1.8)

		slotBtn.Activated:Connect(function()
			local selectedGUID = UIComponents.GetSelectedUnitGUID()
			if selectedGUID then
				playSFX("Click")
				openGearSelectorPopup(selectedGUID, slot)
			end
		end)

		table.insert(gearSlotRefs, {
			Slot = slot,
			Button = slotBtn,
			Gradient = sGrad,
			Stroke = sStroke,
			IconHolder = iconHolder,
			PlusLabel = plusLbl,
			EnhanceLabel = enhLbl,
			CurrentEquipKey = "",
		})
	end

	-- 4 Bottom Glossy Action Buttons (Equip, Lock, Feed EXP, Evolve)
	local actionRow = Instance.new("Frame")
	actionRow.Name = "ActionButtonsRow"
	actionRow.Position = UDim2.fromOffset(12, 418)
	actionRow.Size = UDim2.new(1, -24, 0, 54)
	actionRow.BackgroundTransparency = 1
	actionRow.ZIndex = 55
	actionRow.Parent = body

	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	actionLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actionLayout.Padding = UDim.new(0, 7)
	actionLayout.Parent = actionRow

	btnEquipUnit = UIComponents.CreateGlossyButton({
		Parent = actionRow,
		Name = "EquipUnitButton",
		Text = "Equip",
		Preset = "Green",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(68, 52),
		TextSize = 14,
		ZIndex = 56,
		OnActivated = function()
			local profile = UIComponents.GetProfile()
			local guid = UIComponents.GetSelectedUnitGUID()
			if not profile or not guid then
				return
			end
			local squadMap = getActiveSquadIndexMap(profile)
			local isEq = squadMap[guid] ~= nil
			runInventoryAction({
				Action = if isEq then "UnequipUnit" else "EquipUnit",
				UnitGUID = guid,
			})
		end,
	})

	local lockHandle = UIComponents.CreateGlossyButton({
		Parent = actionRow,
		Name = "LockUnitButton",
		Text = "Lock",
		Preset = "Gold",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(68, 52),
		TextSize = 13,
		ZIndex = 56,
		OnActivated = function()
			local guid = UIComponents.GetSelectedUnitGUID()
			if not guid then
				return
			end
			runInventoryAction({
				Action = "ToggleLockUnit",
				UnitGUID = guid,
			})
		end,
	})
	-- Position small padlock icon above the "Lock" label to match reference mockup
	lockHandle.Label.Position = UDim2.new(0, 4, 0.44, 0)
	lockHandle.Label.Size = UDim2.new(1, -8, 0.52, 0)
	local lockIcon = Instance.new("Frame")
	lockIcon.Name = "ButtonPadlockIcon"
	lockIcon.AnchorPoint = Vector2.new(0.5, 0)
	lockIcon.Position = UDim2.new(0.5, 0, 0, 4)
	lockIcon.Size = UDim2.fromOffset(18, 18)
	lockIcon.BackgroundTransparency = 1
	lockIcon.ZIndex = lockHandle.Button.ZIndex + 3
	lockIcon.Parent = lockHandle.Button
	PortraitAndIconRenderer.Attach3DIcon(lockIcon, "Padlock")
	btnLockUnit = lockHandle

	local feedHandle = UIComponents.CreateGlossyButton({
		Parent = actionRow,
		Name = "FeedEXPButton",
		Text = "Feed\nEXP",
		Preset = "Purple",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(68, 52),
		TextSize = 13,
		ZIndex = 56,
		OnActivated = function()
			local profile = UIComponents.GetProfile()
			local guid = UIComponents.GetSelectedUnitGUID()
			if not profile or not guid then
				return
			end
			local unit = profile.Units[guid]
			if not unit then
				return
			end
			if unit.Level >= GameConfig.ServerLimits.MaxUnitLevel then
				UIComponents.ShowToast("Unit đã đạt cấp tối đa Lv. 50!", "Info")
				return
			end
			playSFX("Click")
			openFeedExpPopup(guid)
		end,
	})
	feedHandle.Label.TextWrapped = true
	btnFeedEXP = feedHandle

	btnEvolve = UIComponents.CreateGlossyButton({
		Parent = actionRow,
		Name = "EvolveButton",
		Text = "Evolve",
		Preset = "HoloEvolve",
		LayoutOrder = 4,
		Size = UDim2.fromOffset(68, 52),
		TextSize = 14,
		ZIndex = 56,
		OnActivated = function()
			local profile = UIComponents.GetProfile()
			local guid = UIComponents.GetSelectedUnitGUID()
			if not profile or not guid then
				return
			end
			local unit = profile.Units[guid]
			if not unit then
				return
			end
			UIComponents.SetSelectedUnitGUID(unit.GUID)

			local def = GameConfig.Units[unit.UnitId]
			if not def or not def.EvolvesTo or unit.IsEvolved then
				UIComponents.ShowToast("Unit này đã tiến hóa tối đa hoặc không thể tiến hóa.", "Info")
				return
			end

			if unit.Potential == "S" and unit.Level == GameConfig.ServerLimits.MaxUnitLevel then
				task.spawn(function()
					local ok, res = invokeRemoteFunction(Remotes.FunctionNames.EvolveUnit, unit.GUID)
					if ok and type(res) == "table" then
						local success = res.Success == true
						UIComponents.ShowToast(tostring(res.Message or "Evolution"), if success then "Success" else "Error")
						playSFX(if success then "Evolve" else "Error")
						if not success then
							UIComponents.OpenModal("WorldStation", {
								Station = "Evolution",
								UnitGUID = unit.GUID,
							})
						end
					else
						UIComponents.ShowToast("Evolution request failed.", "Error")
					end
				end)
			else
				UIComponents.ShowToast("Cần Potential S và Level 50 để tiến hóa!", "Warning")
				UIComponents.OpenModal("WorldStation", {
					Station = "Evolution",
					UnitGUID = unit.GUID,
				})
			end
		end,
	})
end

function UnitsModalUI.Init(controllers: any)
	if isInitialized then
		return
	end
	isInitialized = true
	controllersRef = controllers
end

function UnitsModalUI.Start()
	if isStarted then
		return
	end
	isStarted = true

	UIComponents.EnsureProfileSyncStarted()
	buildUI()

	UIComponents.OnProfileChanged(function(_profile: Types.PlayerProfileData)
		refreshAll()
	end)
end

return UnitsModalUI
