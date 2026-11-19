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
type UnitFilterMode = "All" | "Party" | "Locked" | "S-Rank" | "DragonBall" | "OnePiece" | "JujutsuKaisen"
type EquipFilterMode = "All" | "Weapon" | "Armor" | "Boots" | "Necklace"
type UnitSortMode = "RarityLv" | "Level" | "Potential"
type EquipSortMode = "RarityEnh" | "Slot"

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
	DimSlotKey: string,
	PlusLabel: TextLabel,
	EnhanceLabel: TextLabel,
	BottomLabel: TextLabel,
	CurrentEquipKey: string,
}

type PartySlotRefs = {
	Index: number,
	Button: TextButton,
	Gradient: UIGradient,
	Stroke: UIStroke,
	PortraitClip: Frame,
	PlusLabel: TextLabel,
	LockIconFrame: Frame,
	BottomLabel: TextLabel,
	CurrentRenderKey: string,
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

local SLOT_ICON_MAP: { [Types.EquipmentSlot]: string } = {
	Weapon = "SwordGear",
	Armor = "ArmorGear",
	Boots = "BootsGear",
	Necklace = "NecklaceGear",
}

local SLOT_DISPLAY_NAMES: { [Types.EquipmentSlot]: string } = {
	Weapon = "Weapons",
	Armor = "Armor",
	Boots = "Boots",
	Necklace = "Necklace",
}

local SLOT_STAT_SUFFIX: { [Types.EquipmentSlot]: string } = {
	Weapon = "DMG",
	Armor = "HP",
	Boots = "SPD",
	Necklace = "ALL",
}

local UNIT_FILTER_CYCLE: { UnitFilterMode } = { "All", "Party", "Locked", "S-Rank", "DragonBall", "OnePiece", "JujutsuKaisen" }
local UNIT_FILTER_LABELS: { [UnitFilterMode]: string } = {
	All = "All",
	Party = "Party",
	Locked = "Locked",
	["S-Rank"] = "S-Rank",
	DragonBall = "DBall",
	OnePiece = "OnePiece",
	JujutsuKaisen = "JJK",
}

local EQUIP_FILTER_CYCLE: { EquipFilterMode } = { "All", "Weapon", "Armor", "Boots", "Necklace" }
local UNIT_SORT_CYCLE: { UnitSortMode } = { "RarityLv", "Level", "Potential" }
local UNIT_SORT_LABELS: { [UnitSortMode]: string } = {
	RarityLv = "Rarity, Lv",
	Level = "Level",
	Potential = "Potential",
}
local EQUIP_SORT_CYCLE: { EquipSortMode } = { "RarityEnh", "Slot" }
local EQUIP_SORT_LABELS: { [EquipSortMode]: string } = {
	RarityEnh = "Rarity, +Lv",
	Slot = "Slot",
}

local controllersRef: any = nil
local isInitialized = false
local isStarted = false
local activeTab: TabMode = "Units"
local isActionBusy = false

local unitFilterIdx = 1
local equipFilterIdx = 1
local unitSortIdx = 1
local equipSortIdx = 1
local sortDescending = true
local pendingResetScroll = false

local modalShell: UIComponents.ModalShellHandle? = nil
local heroesTabBtn: TextButton? = nil
local heroesTabGrad: UIGradient? = nil
local heroesTabStroke: UIStroke? = nil
local heroesTabLabel: TextLabel? = nil
local equipTabBtn: TextButton? = nil
local equipTabGrad: UIGradient? = nil
local equipTabStroke: UIStroke? = nil
local equipTabLabel: TextLabel? = nil
local presetsBtn: UIComponents.GlossyButtonHandle? = nil
local filterCycleLabel: TextLabel? = nil
local sortModeLabel: TextLabel? = nil
local sortDirLabel: TextLabel? = nil
local gridScroll: ScrollingFrame? = nil

local unitCards: { [string]: UnitCardHandle } = {}
local equipCards: { [string]: EquipCardHandle } = {}
local placeholderCells: { Frame } = {}

-- Center 3D Stage & Party Tray refs
local centerEmptyState: Frame? = nil
local inspectorRigHolder: Frame? = nil
local currentRigRenderKey: string = ""
local partySlotRefs: { PartySlotRefs } = {}

-- Right-side Hero Detail Inspector refs
local inspectorBody: Frame? = nil
local inspectorEmptyState: Frame? = nil
local inspectorNameLabel: TextLabel? = nil
local inspectorRarityLabel: TextLabel? = nil
local inspectorRarityGrad: UIGradient? = nil
local inspectorLevelLabel: TextLabel? = nil
local inspectorSubInfoLabel: TextLabel? = nil
local statBarRefs: { HP: StatBarRefs, ATK: StatBarRefs, SPD: StatBarRefs }? = nil
local traitTitleLabel: TextLabel? = nil
local traitSubLabel: TextLabel? = nil
local skillTitleLabel: TextLabel? = nil
local skillSubLabel: TextLabel? = nil
local gearSlotRefs: { GearSlotRefs } = {}

local btnEquipUnit: UIComponents.GlossyButtonHandle? = nil
local btnEvolve: UIComponents.GlossyButtonHandle? = nil
local btnFeedEXP: UIComponents.GlossyButtonHandle? = nil
local btnSellUnit: UIComponents.GlossyButtonHandle? = nil
local btnLockUnit: UIComponents.GlossyButtonHandle? = nil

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

local function computeUnitSellGoldClient(unit: Types.UnitInstance): number
	local def = GameConfig.Units[unit.UnitId]
	local rarity = if def then def.Rarity else "Common"
	local worldId: string = if def then def.WorldId else "DragonBall"
	local baseGold = UNIT_SELL_BASE_GOLD[rarity] or 60
	local worldMult = WORLD_SELL_MULT[worldId] or 1
	local level = math.max(1, unit.Level or 1)
	local levelMult = 1 + 0.08 * (level - 1)
	return math.max(10, math.floor(baseGold * worldMult * levelMult + 0.5))
end

local function formatPassiveBonus(passiveType: string?, passiveValue: number?): string
	local val = passiveValue or 0
	local pct = math.floor(val * 100 + 0.5)
	if passiveType == "CritRate" then
		return string.format("+%d%% Crit Rate", pct)
	elseif passiveType == "CritDamage" then
		return string.format("+%d%% Crit DMG", pct)
	elseif passiveType == "DamagePct" then
		return string.format("+%d%% ATK", pct)
	elseif passiveType == "HPPct" then
		return string.format("+%d%% HP", pct)
	elseif passiveType == "SpeedPct" then
		return string.format("+%d%% SPD", pct)
	end
	return string.format("+%d%% Bonus", pct)
end

local function applyIconOpacity(iconContainer: Instance, alphaTransparency: number)
	for _, child in ipairs(iconContainer:GetChildren()) do
		if child:IsA("ViewportFrame") or child:IsA("ImageLabel") then
			child.ImageTransparency = alphaTransparency
		end
	end
end

local function getSortedUnits(profile: Types.PlayerProfileData): { Types.UnitInstance }
	local squadIdx = getActiveSquadIndexMap(profile)
	local sortMode: UnitSortMode = UNIT_SORT_CYCLE[unitSortIdx] or "RarityLv"
	local desc = sortDescending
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
		local potA = POTENTIAL_ORDER[a.Potential] or 0
		local potB = POTENTIAL_ORDER[b.Potential] or 0

		if sortMode == "Level" then
			if a.Level ~= b.Level then
				return if desc then (a.Level > b.Level) else (a.Level < b.Level)
			end
			if rarA ~= rarB then
				return if desc then (rarA > rarB) else (rarA < rarB)
			end
		elseif sortMode == "Potential" then
			if potA ~= potB then
				return if desc then (potA > potB) else (potA < potB)
			end
			if rarA ~= rarB then
				return if desc then (rarA > rarB) else (rarA < rarB)
			end
		else
			if rarA ~= rarB then
				return if desc then (rarA > rarB) else (rarA < rarB)
			end
			if a.Level ~= b.Level then
				return if desc then (a.Level > b.Level) else (a.Level < b.Level)
			end
		end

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

local function getFilteredSortedUnits(profile: Types.PlayerProfileData): { Types.UnitInstance }
	local sorted = getSortedUnits(profile)
	local filterMode: UnitFilterMode = UNIT_FILTER_CYCLE[unitFilterIdx] or "All"
	if filterMode == "All" then
		return sorted
	end

	local squadIdx = getActiveSquadIndexMap(profile)
	local out: { Types.UnitInstance } = {}
	for _, unit in ipairs(sorted) do
		local def = GameConfig.Units[unit.UnitId]
		if filterMode == "Party" then
			if squadIdx[unit.GUID] ~= nil then
				table.insert(out, unit)
			end
		elseif filterMode == "Locked" then
			if unit.IsLocked == true then
				table.insert(out, unit)
			end
		elseif filterMode == "S-Rank" then
			if unit.Potential == "S" then
				table.insert(out, unit)
			end
		elseif def and def.WorldId == filterMode then
			table.insert(out, unit)
		end
	end
	return out
end

local function getSortedEquipments(profile: Types.PlayerProfileData, selectedGUID: string?): { Types.EquipmentInstance }
	local slotOrder: { [Types.EquipmentSlot]: number } = {
		Weapon = 1,
		Armor = 2,
		Boots = 3,
		Necklace = 4,
	}
	local sortMode: EquipSortMode = EQUIP_SORT_CYCLE[equipSortIdx] or "RarityEnh"
	local desc = sortDescending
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
		local sA = slotOrder[a.Slot] or 9
		local sB = slotOrder[b.Slot] or 9

		if sortMode == "Slot" then
			if sA ~= sB then
				return if desc then (sA < sB) else (sA > sB)
			end
			if rarA ~= rarB then
				return rarA > rarB
			end
		else
			if rarA ~= rarB then
				return if desc then (rarA > rarB) else (rarA < rarB)
			end
			if a.EnhanceLevel ~= b.EnhanceLevel then
				return if desc then (a.EnhanceLevel > b.EnhanceLevel) else (a.EnhanceLevel < b.EnhanceLevel)
			end
		end

		if sA ~= sB then
			return sA < sB
		end

		return a.GUID < b.GUID
	end)

	return list
end

local function getFilteredSortedEquipments(profile: Types.PlayerProfileData, selectedGUID: string?): { Types.EquipmentInstance }
	local sorted = getSortedEquipments(profile, selectedGUID)
	local filterMode: EquipFilterMode = EQUIP_FILTER_CYCLE[equipFilterIdx] or "All"
	if filterMode == "All" then
		return sorted
	end

	local out: { Types.EquipmentInstance } = {}
	for _, equip in ipairs(sorted) do
		if equip.Slot == filterMode then
			table.insert(out, equip)
		end
	end
	return out
end

local function invokeRemoteFunction(fnName: string, arg: any): (boolean, any)
	if isActionBusy then
		return false, { Success = false, Message = "Previous action is still processing..." }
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
		btnLayout.SortOrder = Enum.SortOrder.LayoutOrder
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
					UIComponents.ShowToast("Select a Hero in the Heroes tab first!", "Warning")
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
		eLayout.SortOrder = Enum.SortOrder.LayoutOrder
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
		qLayout.SortOrder = Enum.SortOrder.LayoutOrder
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
					UIComponents.ShowToast("Select at least 1 fodder unit or EXP Essence!", "Warning")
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

local function openSellOrSalvagePopup(initialMode: TabMode?)
	local popupMode: TabMode = initialMode or activeTab
	local selectedUnitRarities: { [string]: boolean } = {
		Common = true,
		Uncommon = true,
	}
	local selectedEquipRarities: { [string]: boolean } = {
		Rare = true,
		Epic = true,
	}

	local function render()
		local profile = UIComponents.GetProfile()
		if not profile then
			closeActivePopup()
			return
		end

		local _, content = createPopupShell("SellOrSalvage", "SELL HEROES / SALVAGE", 470, 420, Color3.fromRGB(239, 68, 68))
		activePopupRefreshFn = render

		-- Mode Switcher (Sell Heroes vs Salvage Gear)
		local modeRow = Instance.new("Frame")
		modeRow.Size = UDim2.new(1, 0, 0, 32)
		modeRow.BackgroundTransparency = 1
		modeRow.ZIndex = 94
		modeRow.Parent = content

		local modeLayout = Instance.new("UIListLayout")
		modeLayout.FillDirection = Enum.FillDirection.Horizontal
		modeLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		modeLayout.SortOrder = Enum.SortOrder.LayoutOrder
		modeLayout.Padding = UDim.new(0, 10)
		modeLayout.Parent = modeRow

		UIComponents.CreateGlossyButton({
			Parent = modeRow,
			Text = "Sell Heroes",
			Preset = if popupMode == "Units" then "Red" else "Blue",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(180, 30),
			TextSize = 13,
			ZIndex = 95,
			OnActivated = function()
				popupMode = "Units"
				render()
			end,
		})

		UIComponents.CreateGlossyButton({
			Parent = modeRow,
			Text = "Salvage Gear",
			Preset = if popupMode == "Equipment" then "Orange" else "Blue",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(180, 30),
			TextSize = 13,
			ZIndex = 95,
			OnActivated = function()
				popupMode = "Equipment"
				render()
			end,
		})

		if popupMode == "Units" then
			local squadMap = getActiveSquadIndexMap(profile)
			local selectedGUID = UIComponents.GetSelectedUnitGUID()
			local selectedUnit = if selectedGUID and profile.Units then profile.Units[selectedGUID] else nil

			-- Top Card: Sell Currently Selected Hero
			local singlePanel = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 82), UDim2.fromOffset(0, 40))
			singlePanel.ZIndex = 94

			local singleTitle = Instance.new("TextLabel")
			singleTitle.Position = UDim2.fromOffset(12, 8)
			singleTitle.Size = UDim2.new(1, -172, 0, 22)
			singleTitle.BackgroundTransparency = 1
			singleTitle.Font = UITheme.Fonts.Primary
			singleTitle.TextXAlignment = Enum.TextXAlignment.Left
			singleTitle.TextSize = 15
			singleTitle.TextTruncate = Enum.TextTruncate.AtEnd
			singleTitle.ZIndex = 95
			singleTitle.Parent = singlePanel

			local singleSub = Instance.new("TextLabel")
			singleSub.Position = UDim2.fromOffset(12, 32)
			singleSub.Size = UDim2.new(1, -172, 0, 40)
			singleSub.BackgroundTransparency = 1
			singleSub.Font = UITheme.Fonts.Secondary
			singleSub.TextXAlignment = Enum.TextXAlignment.Left
			singleSub.TextYAlignment = Enum.TextYAlignment.Top
			singleSub.TextColor3 = UITheme.Colors.TextMuted
			singleSub.TextSize = 11
			singleSub.TextWrapped = true
			singleSub.ZIndex = 95
			singleSub.Parent = singlePanel

			local canSellSelected = false
			local singleGold = 0
			if selectedUnit then
				local def = GameConfig.Units[selectedUnit.UnitId]
				local name = if def then def.Name else selectedUnit.UnitId
				local rarity = if def then def.Rarity else "Common"
				singleGold = computeUnitSellGoldClient(selectedUnit)
				singleTitle.Text = string.format("%s (Lv.%d %s)", name, selectedUnit.Level, rarity)
				singleTitle.TextColor3 = UITheme.GetRarityVisual(rarity).TextColor

				if selectedUnit.IsLocked then
					singleSub.Text = "Hero is Locked. Unlock first before selling."
				elseif squadMap[selectedUnit.GUID] ~= nil then
					singleSub.Text = "Hero is currently in Party. Unequip from Party first."
				else
					canSellSelected = true
					singleSub.Text = string.format("Unequips gear safely & grants +%s Gold", UIComponents.FormatCommas(singleGold))
					singleSub.TextColor3 = UITheme.Colors.TextGold
				end
			else
				singleTitle.Text = "No Hero Selected"
				singleTitle.TextColor3 = UITheme.Colors.TextMuted
				singleSub.Text = "Select an unlocked Hero outside Party to sell individually."
			end

			local sellSingleBtn = UIComponents.CreateGlossyButton({
				Parent = singlePanel,
				Text = if canSellSelected then string.format("Sell (+%s)", UIComponents.FormatCompact(singleGold)) else "Sell Hero",
				Preset = "Red",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(142, 46),
				TextSize = 13,
				ZIndex = 96,
				OnActivated = function()
					if not selectedUnit or not canSellSelected then
						return
					end
					runInventoryAction({
						Action = "SellUnits",
						GUIDs = { selectedUnit.GUID },
					}, function()
						closeActivePopup()
					end)
				end,
			})
			sellSingleBtn.SetEnabled(canSellSelected)

			-- Bottom Card: Quick Batch Sell (Common..Epic)
			local batchHint = Instance.new("TextLabel")
			batchHint.Position = UDim2.fromOffset(0, 128)
			batchHint.Size = UDim2.new(1, 0, 0, 20)
			batchHint.BackgroundTransparency = 1
			batchHint.Font = UITheme.Fonts.Secondary
			batchHint.Text = "Batch Sell Unlocked & Unequipped Heroes (Party & Locked safe):"
			batchHint.TextXAlignment = Enum.TextXAlignment.Left
			batchHint.TextColor3 = UITheme.Colors.TextMuted
			batchHint.TextSize = 11
			batchHint.ZIndex = 94
			batchHint.Parent = content

			local togglePanel = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 134), UDim2.fromOffset(0, 150))
			togglePanel.ZIndex = 94

			local tGrid = Instance.new("UIGridLayout")
			tGrid.CellSize = UDim2.fromOffset(198, 50)
			tGrid.CellPadding = UDim2.fromOffset(10, 10)
			tGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
			tGrid.VerticalAlignment = Enum.VerticalAlignment.Center
			tGrid.SortOrder = Enum.SortOrder.LayoutOrder
			tGrid.Parent = togglePanel

			local summaryLbl = Instance.new("TextLabel")
			summaryLbl.Position = UDim2.fromOffset(0, 290)
			summaryLbl.Size = UDim2.new(1, 0, 0, 26)
			summaryLbl.BackgroundTransparency = 1
			summaryLbl.Font = UITheme.Fonts.Primary
			summaryLbl.TextColor3 = UITheme.Colors.TextGold
			summaryLbl.TextSize = 14
			summaryLbl.ZIndex = 95
			summaryLbl.Parent = content
			UIComponents.ApplyTextStroke(summaryLbl, 1.8)

			local executeBtn: UIComponents.GlossyButtonHandle? = nil

			local function collectBatchUnits(): ({ string }, number)
				local guids: { string } = {}
				local estGold = 0
				for guid, unit in pairs(profile.Units) do
					if not unit.IsLocked and squadMap[guid] == nil then
						local def = GameConfig.Units[unit.UnitId]
						if def and selectedUnitRarities[def.Rarity] then
							table.insert(guids, guid)
							estGold += computeUnitSellGoldClient(unit)
						end
					end
				end
				return guids, estGold
			end

			local function updateSummary()
				local guids, estGold = collectBatchUnits()
				summaryLbl.Text = string.format("Batch Sell: %d Heroes (+%s Gold)", #guids, UIComponents.FormatCommas(estGold))
				if executeBtn then
					executeBtn.SetText(string.format("Batch Sell %d (+%sG)", #guids, UIComponents.FormatCompact(estGold)))
					executeBtn.SetEnabled(#guids > 0)
				end
			end

			for i, rar in ipairs({ "Common", "Uncommon", "Rare", "Epic" }) do
				local vis = UITheme.GetRarityVisual(rar)
				local count = 0
				for guid, unit in pairs(profile.Units) do
					if not unit.IsLocked and squadMap[guid] == nil then
						local def = GameConfig.Units[unit.UnitId]
						if def and def.Rarity == rar then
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
				chStroke.Color = if selectedUnitRarities[rar] then vis.Stroke else UITheme.Colors.RecessedBorder
				chStroke.Thickness = if selectedUnitRarities[rar] then 2.6 else 1.5
				chStroke.Parent = chip

				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.fromOffset(10, 0)
				lbl.Size = UDim2.new(1, -42, 1, 0)
				lbl.BackgroundTransparency = 1
				lbl.Font = UITheme.Fonts.Primary
				lbl.Text = string.format("%s (%d)", rar, count)
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = vis.TextColor
				lbl.TextSize = 14
				lbl.ZIndex = 96
				lbl.Parent = chip
				UIComponents.ApplyTextStroke(lbl, 1.8)

				local checkBox = Instance.new("TextLabel")
				checkBox.AnchorPoint = Vector2.new(1, 0.5)
				checkBox.Position = UDim2.new(1, -10, 0.5, 0)
				checkBox.Size = UDim2.fromOffset(22, 22)
				checkBox.BackgroundColor3 = if selectedUnitRarities[rar] then Color3.fromRGB(34, 197, 94) else UITheme.Colors.EmptySlot
				checkBox.Font = UITheme.Fonts.Primary
				checkBox.Text = if selectedUnitRarities[rar] then "✓" else ""
				checkBox.TextColor3 = UITheme.Colors.TextWhite
				checkBox.TextSize = 14
				checkBox.ZIndex = 96
				checkBox.Parent = chip
				local cbCorner = Instance.new("UICorner")
				cbCorner.CornerRadius = UDim.new(0, 6)
				cbCorner.Parent = checkBox

				chip.Activated:Connect(function()
					selectedUnitRarities[rar] = not selectedUnitRarities[rar]
					chStroke.Color = if selectedUnitRarities[rar] then vis.Stroke else UITheme.Colors.RecessedBorder
					chStroke.Thickness = if selectedUnitRarities[rar] then 2.6 else 1.5
					checkBox.BackgroundColor3 = if selectedUnitRarities[rar] then Color3.fromRGB(34, 197, 94) else UITheme.Colors.EmptySlot
					checkBox.Text = if selectedUnitRarities[rar] then "✓" else ""
					updateSummary()
				end)
			end

			executeBtn = UIComponents.CreateGlossyButton({
				Parent = content,
				Text = "Batch Sell",
				Preset = "Red",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, 0),
				Size = UDim2.fromOffset(240, 42),
				TextSize = 15,
				ZIndex = 96,
				OnActivated = function()
					local guids = collectBatchUnits()
					if #guids == 0 then
						return
					end
					runInventoryAction({
						Action = "SellUnits",
						GUIDs = guids,
					}, function()
						closeActivePopup()
					end)
				end,
			})
			updateSummary()
		else
			local descLbl = Instance.new("TextLabel")
			descLbl.Position = UDim2.fromOffset(0, 42)
			descLbl.Size = UDim2.new(1, 0, 0, 32)
			descLbl.BackgroundTransparency = 1
			descLbl.Font = UITheme.Fonts.Secondary
			descLbl.Text = "Select equipment rarities to mass-salvage for Gold & Ores.\nLocked and equipped gear are safely skipped."
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextColor3 = UITheme.Colors.TextMuted
			descLbl.TextSize = 12
			descLbl.TextWrapped = true
			descLbl.ZIndex = 94
			descLbl.Parent = content

			local togglePanel = UIComponents.CreateRecessedPanel(content, UDim2.new(1, 0, 0, 198), UDim2.fromOffset(0, 80))
			togglePanel.ZIndex = 94

			local tGrid = Instance.new("UIGridLayout")
			tGrid.CellSize = UDim2.fromOffset(198, 54)
			tGrid.CellPadding = UDim2.fromOffset(10, 10)
			tGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
			tGrid.VerticalAlignment = Enum.VerticalAlignment.Center
			tGrid.SortOrder = Enum.SortOrder.LayoutOrder
			tGrid.Parent = togglePanel

			local summaryLbl = Instance.new("TextLabel")
			summaryLbl.Position = UDim2.fromOffset(0, 286)
			summaryLbl.Size = UDim2.new(1, 0, 0, 30)
			summaryLbl.BackgroundTransparency = 1
			summaryLbl.Font = UITheme.Fonts.Primary
			summaryLbl.TextColor3 = UITheme.Colors.TextGold
			summaryLbl.TextSize = 15
			summaryLbl.ZIndex = 95
			summaryLbl.Parent = content
			UIComponents.ApplyTextStroke(summaryLbl, 1.8)

			local executeBtn: UIComponents.GlossyButtonHandle? = nil

			local function collectMatchingEquips(): ({ string }, number)
				local guids: { string } = {}
				local estGold = 0
				for guid, equip in pairs(profile.Equipments) do
					if not equip.IsLocked and equip.EquippedByUnitGUID == nil and selectedEquipRarities[equip.Rarity] then
						table.insert(guids, guid)
						local ret = GameConfig.Forge.SalvageReturns[equip.Rarity]
						if ret then
							estGold += ret.Gold
						end
					end
				end
				return guids, estGold
			end

			local function updateSummary()
				local guids, estGold = collectMatchingEquips()
				summaryLbl.Text = string.format("Ready to Salvage: %d Gear (+%s Gold + Ores)", #guids, UIComponents.FormatCommas(estGold))
				if executeBtn then
					executeBtn.SetText(string.format("Salvage %d Gear", #guids))
					executeBtn.SetEnabled(#guids > 0)
				end
			end

			for i, rar in ipairs({ "Rare", "Epic", "Mythical" }) do
				local vis = UITheme.GetRarityVisual(rar)
				local count = 0
				for _, equip in pairs(profile.Equipments) do
					if not equip.IsLocked and equip.EquippedByUnitGUID == nil and equip.Rarity == rar then
						count += 1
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
				chStroke.Color = if selectedEquipRarities[rar] then vis.Stroke else UITheme.Colors.RecessedBorder
				chStroke.Thickness = if selectedEquipRarities[rar] then 2.6 else 1.5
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
				checkBox.Size = UDim2.fromOffset(22, 22)
				checkBox.BackgroundColor3 = if selectedEquipRarities[rar] then Color3.fromRGB(34, 197, 94) else UITheme.Colors.EmptySlot
				checkBox.Font = UITheme.Fonts.Primary
				checkBox.Text = if selectedEquipRarities[rar] then "✓" else ""
				checkBox.TextColor3 = UITheme.Colors.TextWhite
				checkBox.TextSize = 14
				checkBox.ZIndex = 96
				checkBox.Parent = chip
				local cbCorner = Instance.new("UICorner")
				cbCorner.CornerRadius = UDim.new(0, 6)
				cbCorner.Parent = checkBox

				chip.Activated:Connect(function()
					selectedEquipRarities[rar] = not selectedEquipRarities[rar]
					chStroke.Color = if selectedEquipRarities[rar] then vis.Stroke else UITheme.Colors.RecessedBorder
					chStroke.Thickness = if selectedEquipRarities[rar] then 2.6 else 1.5
					checkBox.BackgroundColor3 = if selectedEquipRarities[rar] then Color3.fromRGB(34, 197, 94) else UITheme.Colors.EmptySlot
					checkBox.Text = if selectedEquipRarities[rar] then "✓" else ""
					updateSummary()
				end)
			end

			executeBtn = UIComponents.CreateGlossyButton({
				Parent = content,
				Text = "Salvage Gear",
				Preset = "Orange",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, 0),
				Size = UDim2.fromOffset(240, 42),
				TextSize = 15,
				ZIndex = 96,
				OnActivated = function()
					local guids = collectMatchingEquips()
					if #guids == 0 then
						return
					end
					runInventoryAction({
						Action = "SalvageEquips",
						GUIDs = guids,
					}, function()
						closeActivePopup()
					end)
				end,
			})
			updateSummary()
		end
	end

	render()
end

-- ============================================================================
-- CENTER PARTY TRAY & RIGHT INSPECTOR REFRESH
-- ============================================================================
local function refreshPartyTray(profile: Types.PlayerProfileData?)
	local maxSlots = if profile then getMaxSquadSlots(profile) else GameConfig.ServerLimits.DefaultSquadSlots
	local squadList = if profile and profile.ActiveSquad then profile.ActiveSquad else {}
	local selectedGUID = UIComponents.GetSelectedUnitGUID()

	for _, slotRef in ipairs(partySlotRefs) do
		local idx = slotRef.Index
		if idx > maxSlots then
			-- Locked milestone slot
			slotRef.Button.BackgroundColor3 = Color3.fromRGB(20, 25, 38)
			slotRef.Gradient.Enabled = false
			slotRef.Stroke.Color = Color3.fromRGB(45, 56, 78)
			slotRef.Stroke.Thickness = 1.6
			slotRef.PortraitClip.Visible = false
			slotRef.PlusLabel.Visible = false
			slotRef.LockIconFrame.Visible = true
			slotRef.BottomLabel.Text = "LOCKED"
			slotRef.BottomLabel.TextColor3 = Color3.fromRGB(186, 198, 218)
			slotRef.BottomLabel.TextTransparency = 0.15
			if slotRef.CurrentRenderKey ~= "" then
				slotRef.CurrentRenderKey = ""
				clearChildren(slotRef.PortraitClip)
			end
		else
			local unitGUID = squadList[idx]
			local unit = if profile and unitGUID and profile.Units then profile.Units[unitGUID] else nil
			if unit then
				local def = GameConfig.Units[unit.UnitId]
				local rarity = if def then def.Rarity else "Common"
				local vis = UITheme.GetRarityVisual(rarity)
				local isSel = (unit.GUID == selectedGUID)

				slotRef.Button.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				slotRef.Gradient.Enabled = true
				slotRef.Gradient.Color = ColorSequence.new(vis.BgTop, vis.BgBottom)
				slotRef.Stroke.Color = if isSel then Color3.fromRGB(255, 255, 255) else vis.Stroke
				slotRef.Stroke.Thickness = if isSel then 2.8 else 2.2
				slotRef.PortraitClip.Visible = true
				slotRef.PlusLabel.Visible = false
				slotRef.LockIconFrame.Visible = false
				slotRef.BottomLabel.Text = "PARTY"
				slotRef.BottomLabel.TextColor3 = Color3.fromRGB(254, 240, 138)
				slotRef.BottomLabel.TextTransparency = 0

				local renderKey = unit.UnitId .. "|" .. tostring(unit.IsEvolved)
				if slotRef.CurrentRenderKey ~= renderKey then
					slotRef.CurrentRenderKey = renderKey
					clearChildren(slotRef.PortraitClip)
					PortraitAndIconRenderer.AttachUnitBustPortrait(slotRef.PortraitClip, unit.UnitId, false)
				end
			else
				slotRef.Button.BackgroundColor3 = Color3.fromRGB(26, 33, 48)
				slotRef.Gradient.Enabled = false
				slotRef.Stroke.Color = Color3.fromRGB(71, 85, 105)
				slotRef.Stroke.Thickness = 1.6
				slotRef.PortraitClip.Visible = false
				slotRef.PlusLabel.Visible = true
				slotRef.LockIconFrame.Visible = false
				slotRef.BottomLabel.Text = "PARTY"
				slotRef.BottomLabel.TextColor3 = Color3.fromRGB(203, 213, 225)
				slotRef.BottomLabel.TextTransparency = 0.2
				if slotRef.CurrentRenderKey ~= "" then
					slotRef.CurrentRenderKey = ""
					clearChildren(slotRef.PortraitClip)
				end
			end
		end
	end
end

local function refreshInspector()
	local profile = UIComponents.GetProfile()
	local body = inspectorBody
	local empty = inspectorEmptyState
	if not body or not empty then
		return
	end

	local selectedGUID = UIComponents.GetSelectedUnitGUID()
	local unit = if profile and selectedGUID and profile.Units then profile.Units[selectedGUID] else nil
	if profile and not unit and profile.Units then
		local sortedFallback = getSortedUnits(profile)
		if #sortedFallback > 0 then
			unit = sortedFallback[1]
			UIComponents.SetSelectedUnitGUID(unit.GUID)
		end
	end

	refreshPartyTray(profile)

	if not profile or not unit then
		body.Visible = false
		empty.Visible = true
		if centerEmptyState then
			centerEmptyState.Visible = true
		end
		currentRigRenderKey = ""
		if inspectorRigHolder then
			clearChildren(inspectorRigHolder)
		end
		return
	end

	body.Visible = true
	empty.Visible = false
	if centerEmptyState then
		centerEmptyState.Visible = false
	end
	UIComponents.SetSelectedUnitGUID(unit.GUID)

	local def = GameConfig.Units[unit.UnitId]
	local rarity = if def then def.Rarity else "Common"
	local vis = UITheme.GetRarityVisual(rarity)

	local rigHolder = inspectorRigHolder
	if rigHolder then
		local stageFrameParent = rigHolder.Parent
		local auraBackdrop = if stageFrameParent then stageFrameParent:FindFirstChild("RarityAuraBackdrop") else nil
		if auraBackdrop and auraBackdrop:IsA("Frame") then
			auraBackdrop.BackgroundColor3 = vis.BorderColor or UITheme.Colors.TextGold
		end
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
		local worldName = if def then tostring(def.WorldId) else "Lobby"
		local evoTag = if unit.IsEvolved then " • Evolved" else ""
		inspectorSubInfoLabel.Text = worldName .. evoTag
		inspectorSubInfoLabel.TextColor3 = if unit.IsEvolved then UITheme.Colors.TextGold else Color3.fromRGB(216, 224, 238)
	end

	-- 3 Stat Bars (HP, ATK, SPD)
	local stats = StatCalculator.CalculateUnitFinalStats(unit, profile)
	if statBarRefs then
		local hpRatio = math.clamp(math.log10(math.max(10, stats.MaxHP)) / 5.4, 0.18, 1.0)
		local atkRatio = math.clamp(math.log10(math.max(5, stats.Damage)) / 4.8, 0.18, 1.0)
		local spdRatio = math.clamp(stats.Speed / 42, 0.20, 1.0)

		local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(statBarRefs.HP.Fill, tweenInfo, { Size = UDim2.fromScale(hpRatio, 1) }):Play()
		TweenService:Create(statBarRefs.ATK.Fill, tweenInfo, { Size = UDim2.fromScale(atkRatio, 1) }):Play()
		TweenService:Create(statBarRefs.SPD.Fill, tweenInfo, { Size = UDim2.fromScale(spdRatio, 1) }):Play()

		statBarRefs.HP.ValueLabel.Text = UIComponents.FormatCompact(stats.MaxHP)
		statBarRefs.ATK.ValueLabel.Text = UIComponents.FormatCompact(stats.Damage)
		statBarRefs.SPD.ValueLabel.Text = string.format("%.1f", stats.Speed)
	end

	-- Trait & Skill Panel
	if traitTitleLabel and traitSubLabel then
		local passiveName = if def then def.PassiveName else "None"
		local bonusStr = if def then formatPassiveBonus(def.PassiveType, def.PassiveValue) else "+0%"
		traitTitleLabel.Text = string.format("TRAIT: %s (%s)", passiveName, bonusStr)
		traitSubLabel.Text = string.format(
			"Pot: %s • DMG:%s  HP:%s  SPD:%s",
			unit.Potential,
			unit.StatRanks.Damage,
			unit.StatRanks.HP,
			unit.StatRanks.Speed
		)
	end
	if skillTitleLabel and skillSubLabel then
		local skillName = if def then def.SkillName else "Basic Strike"
		local multPct = math.floor(((if def then def.SkillMultiplier else 1) * 100) + 0.5)
		local clicksReq = if def then def.SkillClicksRequired else 15
		local targetKind = if def then def.SkillTarget else "Single"
		skillTitleLabel.Text = string.format("SKILL: %s", skillName)
		skillSubLabel.Text = string.format("%d%% %s DMG  •  %d Clicks", multPct, targetKind, clicksReq)
	end

	-- 4 Labeled Equipment Slots
	for _, slotRef in ipairs(gearSlotRefs) do
		local equipGUID = getUnitGearGUID(unit, slotRef.Slot)
		local equip = if equipGUID and profile.Equipments then profile.Equipments[equipGUID] else nil
		local iconType = SLOT_ICON_MAP[slotRef.Slot]
		if equip then
			local eVis = UITheme.GetRarityVisual(equip.Rarity)
			slotRef.Button.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			slotRef.Gradient.Enabled = true
			slotRef.Gradient.Color = ColorSequence.new(eVis.BgTop, eVis.BgBottom)
			slotRef.Stroke.Color = eVis.Stroke
			slotRef.PlusLabel.Visible = false
			slotRef.EnhanceLabel.Visible = true
			slotRef.EnhanceLabel.Text = string.format("+%d", equip.EnhanceLevel)
			slotRef.BottomLabel.TextColor3 = UITheme.Colors.TextWhite

			local renderKey = equip.Slot .. "|" .. equip.Rarity .. "|equipped"
			if slotRef.CurrentEquipKey ~= renderKey then
				slotRef.CurrentEquipKey = renderKey
				clearChildren(slotRef.IconHolder)
				PortraitAndIconRenderer.Attach3DIcon(slotRef.IconHolder, iconType)
			end
			applyIconOpacity(slotRef.IconHolder, 0)
		else
			slotRef.Button.BackgroundColor3 = Color3.fromRGB(22, 29, 43)
			slotRef.Gradient.Enabled = false
			slotRef.Stroke.Color = Color3.fromRGB(66, 82, 112)
			slotRef.PlusLabel.Visible = true
			slotRef.EnhanceLabel.Visible = false
			slotRef.BottomLabel.TextColor3 = Color3.fromRGB(226, 232, 240)

			local emptyKey = slotRef.Slot .. "|empty"
			if slotRef.CurrentEquipKey ~= emptyKey then
				slotRef.CurrentEquipKey = emptyKey
				clearChildren(slotRef.IconHolder)
				PortraitAndIconRenderer.Attach3DIcon(slotRef.IconHolder, iconType)
			end
			applyIconOpacity(slotRef.IconHolder, 0.64)
		end
	end

	-- 5 Bottom Action Buttons
	local squadMap = getActiveSquadIndexMap(profile)
	local isEquipped = squadMap[unit.GUID] ~= nil
	if btnEquipUnit then
		btnEquipUnit.SetText(if isEquipped then "UNEQUIP" else "EQUIP")
		btnEquipUnit.Label.TextSize = if isEquipped then 13 else 14
		btnEquipUnit.SetPreset("Green")
	end

	if btnEvolve then
		local canEverEvolve = (def ~= nil and def.EvolvesTo ~= nil and not unit.IsEvolved)
		if not canEverEvolve then
			btnEvolve.SetText(if unit.IsEvolved then "MAX\nEVO" else "UPGRADE\nEVOLVE")
			btnEvolve.SetEnabled(false)
		else
			btnEvolve.SetText("UPGRADE\nEVOLVE")
			btnEvolve.SetEnabled(true)
			btnEvolve.SetPreset("Orange")
		end
	end

	if btnFeedEXP then
		btnFeedEXP.SetEnabled(unit.Level < GameConfig.ServerLimits.MaxUnitLevel)
		btnFeedEXP.SetPreset("Purple")
	end

	if btnSellUnit then
		btnSellUnit.SetPreset("Red")
		btnSellUnit.SetEnabled(true)
	end

	if btnLockUnit then
		btnLockUnit.SetText(if unit.IsLocked then "UNLOCK" else "LOCK")
		btnLockUnit.Label.TextSize = if unit.IsLocked then 13 else 14
		btnLockUnit.SetPreset("Gold")
	end
end

local function updateSelectionHighlight()
	local selectedGUID = UIComponents.GetSelectedUnitGUID()
	for guid, card in pairs(unitCards) do
		card.SelectionRing.Visible = (guid == selectedGUID)
	end
end

-- ============================================================================
-- LEFT INVENTORY GRID RENDERER (4 COLUMNS)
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

	local borderFrame = Instance.new("Frame")
	borderFrame.Name = "CardBorderFrame"
	borderFrame.Size = UDim2.fromScale(1, 1)
	borderFrame.BackgroundTransparency = 1
	borderFrame.ZIndex = 59
	borderFrame.Parent = card

	local borderCorner = Instance.new("UICorner")
	borderCorner.CornerRadius = UITheme.Corners.UnitCard
	borderCorner.Parent = borderFrame

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 2.6
	if vis.IsRainbow then
		stroke.Color = Color3.fromRGB(255, 255, 255)
		UIComponents.AttachRainbowGradient(stroke)
	else
		stroke.Color = vis.Stroke
	end
	stroke.Parent = borderFrame

	-- Clipped portrait container inset 2px without UICorner so ViewportFrame renders at 1:1 native sharpness
	local portraitClip = Instance.new("Frame")
	portraitClip.Name = "PortraitClip"
	portraitClip.Position = UDim2.fromOffset(2, 2)
	portraitClip.Size = UDim2.new(1, -4, 1, -4)
	portraitClip.BackgroundTransparency = 1
	portraitClip.ClipsDescendants = true
	portraitClip.ZIndex = 57
	portraitClip.Parent = card

	PortraitAndIconRenderer.AttachUnitBustPortrait(portraitClip, unit.UnitId, false)

	-- Inner highlight ring for selected card
	local selRing = Instance.new("Frame")
	selRing.Name = "SelectionRing"
	selRing.AnchorPoint = Vector2.new(0.5, 0.5)
	selRing.Position = UDim2.fromScale(0.5, 0.5)
	selRing.Size = UDim2.new(1, -3, 1, -3)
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

	-- Top-Left: Lv. X (Dark Pill Badge)
	local lvLabel = Instance.new("TextLabel")
	lvLabel.Name = "LevelLabel"
	lvLabel.Position = UDim2.fromOffset(4, 3)
	lvLabel.Size = UDim2.fromOffset(44, 15)
	lvLabel.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
	lvLabel.BackgroundTransparency = 0.28
	lvLabel.BorderSizePixel = 0
	lvLabel.Font = UITheme.Fonts.Primary
	lvLabel.Text = string.format("Lv.%d", unit.Level)
	lvLabel.TextXAlignment = Enum.TextXAlignment.Center
	lvLabel.TextColor3 = UITheme.Colors.TextWhite
	lvLabel.TextSize = 11
	lvLabel.ZIndex = 62
	lvLabel.Parent = card
	local lvCorner = Instance.new("UICorner")
	lvCorner.CornerRadius = UITheme.Corners.Pill
	lvCorner.Parent = lvLabel
	UIComponents.ApplyTextStroke(lvLabel, 1.6)

	-- Top-Right: Potential S/A/B/C/D (Dark Pill Badge)
	local potLabel = Instance.new("TextLabel")
	potLabel.Name = "PotentialLabel"
	potLabel.AnchorPoint = Vector2.new(1, 0)
	potLabel.Position = UDim2.new(1, -3, 0, 2)
	potLabel.Size = UDim2.fromOffset(20, 20)
	potLabel.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
	potLabel.BackgroundTransparency = 0.25
	potLabel.BorderSizePixel = 0
	potLabel.Font = UITheme.Fonts.Primary
	potLabel.Text = unit.Potential
	potLabel.TextXAlignment = Enum.TextXAlignment.Center
	potLabel.TextSize = 16
	potLabel.ZIndex = 62
	potLabel.Parent = card
	local potCorner = Instance.new("UICorner")
	potCorner.CornerRadius = UITheme.Corners.Pill
	potCorner.Parent = potLabel
	UIComponents.ApplyTextStroke(potLabel, 1.8)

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

	-- Compact PARTY pill badge tucked cleanly at top-left below Lv. X
	local eqBadge = Instance.new("Frame")
	eqBadge.Name = "EquippedBadge"
	eqBadge.Position = UDim2.fromOffset(4, 18)
	eqBadge.Size = UDim2.fromOffset(40, 13)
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
	eqStroke.Thickness = 1.3
	eqStroke.Parent = eqBadge

	local eqText = Instance.new("TextLabel")
	eqText.Size = UDim2.fromScale(1, 1)
	eqText.BackgroundTransparency = 1
	eqText.Font = UITheme.Fonts.Primary
	eqText.Text = "PARTY"
	eqText.TextColor3 = UITheme.Colors.TextWhite
	eqText.TextSize = 9
	eqText.ZIndex = 63
	eqText.Parent = eqBadge
	UIComponents.ApplyTextStroke(eqText, 1.3)

	-- Bottom-Left (above stars): Small Padlock icon
	local lockFrame = Instance.new("Frame")
	lockFrame.Name = "LockIcon"
	lockFrame.AnchorPoint = Vector2.new(0, 1)
	lockFrame.Position = UDim2.new(0, 4, 1, -15)
	lockFrame.Size = UDim2.fromOffset(14, 14)
	lockFrame.BackgroundTransparency = 1
	lockFrame.Visible = false
	lockFrame.ZIndex = 62
	lockFrame.Parent = card
	PortraitAndIconRenderer.Attach3DIcon(lockFrame, "Padlock")

	-- Bottom-Center: 5 Stars row
	local starRow = Instance.new("Frame")
	starRow.Name = "StarsRow"
	starRow.AnchorPoint = Vector2.new(0.5, 1)
	starRow.Position = UDim2.new(0.5, 0, 1, -2)
	starRow.Size = UDim2.new(1, -6, 0, 12)
	starRow.BackgroundTransparency = 1
	starRow.ZIndex = 62
	starRow.Parent = card

	local starLayout = Instance.new("UIListLayout")
	starLayout.FillDirection = Enum.FillDirection.Horizontal
	starLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	starLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	starLayout.SortOrder = Enum.SortOrder.LayoutOrder
	starLayout.Padding = UDim.new(0, 0)
	starLayout.Parent = starRow

	for s = 1, 5 do
		local starLbl = Instance.new("TextLabel")
		starLbl.LayoutOrder = s
		starLbl.Size = UDim2.fromOffset(11, 12)
		starLbl.BackgroundTransparency = 1
		starLbl.Font = UITheme.Fonts.Secondary
		starLbl.Text = "★"
		starLbl.TextColor3 = if s <= vis.Stars then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(55, 65, 81)
		starLbl.TextSize = 11
		starLbl.ZIndex = 63
		starLbl.Parent = starRow
		UIComponents.ApplyTextStroke(starLbl, 1.2)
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
	stroke.Thickness = 2.6
	stroke.Parent = card

	local iconHolder = Instance.new("Frame")
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.Position = UDim2.fromScale(0.5, 0.44)
	iconHolder.Size = UDim2.fromOffset(40, 40)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 58
	iconHolder.Parent = card
	PortraitAndIconRenderer.Attach3DIcon(iconHolder, SLOT_ICON_MAP[equip.Slot])

	local enhLabel = Instance.new("TextLabel")
	enhLabel.Position = UDim2.fromOffset(4, 2)
	enhLabel.Size = UDim2.fromOffset(36, 15)
	enhLabel.BackgroundTransparency = 1
	enhLabel.Font = UITheme.Fonts.Primary
	enhLabel.Text = string.format("+%d", equip.EnhanceLevel)
	enhLabel.TextXAlignment = Enum.TextXAlignment.Left
	enhLabel.TextColor3 = UITheme.Colors.TextGold
	enhLabel.TextSize = 12
	enhLabel.ZIndex = 61
	enhLabel.Parent = card
	UIComponents.ApplyTextStroke(enhLabel, 1.8)

	local lockFrame = Instance.new("Frame")
	lockFrame.AnchorPoint = Vector2.new(1, 0)
	lockFrame.Position = UDim2.new(1, -3, 0, 3)
	lockFrame.Size = UDim2.fromOffset(14, 14)
	lockFrame.BackgroundTransparency = 1
	lockFrame.Visible = equip.IsLocked == true
	lockFrame.ZIndex = 61
	lockFrame.Parent = card
	PortraitAndIconRenderer.Attach3DIcon(lockFrame, "Padlock")

	local eqBadge = Instance.new("Frame")
	eqBadge.Position = UDim2.fromOffset(3, 18)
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
	eqStroke.Thickness = 1.2
	eqStroke.Parent = eqBadge
	local eqTxt = Instance.new("TextLabel")
	eqTxt.Size = UDim2.fromScale(1, 1)
	eqTxt.BackgroundTransparency = 1
	eqTxt.Font = UITheme.Fonts.Primary
	eqTxt.Text = "EQUIPPED"
	eqTxt.TextColor3 = UITheme.Colors.TextWhite
	eqTxt.TextSize = 8
	eqTxt.ZIndex = 62
	eqTxt.Parent = eqBadge
	UIComponents.ApplyTextStroke(eqTxt, 1.2)

	local statLabel = Instance.new("TextLabel")
	statLabel.AnchorPoint = Vector2.new(0.5, 1)
	statLabel.Position = UDim2.new(0.5, 0, 1, -2)
	statLabel.Size = UDim2.new(1, -6, 0, 15)
	statLabel.BackgroundTransparency = 1
	statLabel.Font = UITheme.Fonts.Primary
	statLabel.Text = getEquipmentStatLine(equip)
	statLabel.TextColor3 = UITheme.Colors.TextWhite
	statLabel.TextSize = 11
	statLabel.TextTruncate = Enum.TextTruncate.AtEnd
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

local function createLockedPlaceholderCell(layoutOrder: number): Frame
	local cell = Instance.new("Frame")
	cell.Name = "EmptySlotPlaceholder"
	cell.LayoutOrder = layoutOrder
	cell.BackgroundColor3 = Color3.fromRGB(24, 31, 45)
	cell.BorderSizePixel = 0
	cell.ZIndex = 55
	cell.Parent = gridScroll

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.UnitCard
	corner.Parent = cell

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(45, 56, 78)
	stroke.Thickness = 1.6
	stroke.Parent = cell

	local lockHolder = Instance.new("Frame")
	lockHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	lockHolder.Position = UDim2.fromScale(0.5, 0.5)
	lockHolder.Size = UDim2.fromOffset(24, 24)
	lockHolder.BackgroundTransparency = 1
	lockHolder.ZIndex = 56
	lockHolder.Parent = cell
	PortraitAndIconRenderer.Attach3DIcon(lockHolder, "Padlock")
	applyIconOpacity(lockHolder, 0.72)

	return cell
end

local function syncPlaceholderCells(visibleCount: number)
	if not gridScroll then
		return
	end
	local targetTotal = math.max(16, math.ceil(math.max(1, visibleCount) / 4) * 4)
	local needed = math.max(0, targetTotal - visibleCount)

	while #placeholderCells > needed do
		local removed = table.remove(placeholderCells)
		if removed then
			removed:Destroy()
		end
	end

	for i = 1, needed do
		local cell = placeholderCells[i]
		if not cell then
			cell = createLockedPlaceholderCell(visibleCount + i)
			placeholderCells[i] = cell
		else
			cell.LayoutOrder = visibleCount + i
		end
	end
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

local function styleTopTabButton(
	grad: UIGradient?,
	stroke: UIStroke?,
	label: TextLabel?,
	isActive: boolean
)
	if grad then
		if isActive then
			grad.Color = ColorSequence.new(Color3.fromRGB(120, 71, 30), Color3.fromRGB(74, 43, 17))
		else
			grad.Color = ColorSequence.new(Color3.fromRGB(32, 39, 54), Color3.fromRGB(24, 30, 42))
		end
	end
	if stroke then
		stroke.Color = if isActive then Color3.fromRGB(245, 178, 56) else Color3.fromRGB(71, 85, 105)
		stroke.Thickness = if isActive then 2.2 else 1.6
	end
	if label then
		label.TextColor3 = if isActive then Color3.fromRGB(254, 240, 138) else Color3.fromRGB(216, 224, 238)
	end
end

local function refreshTabHeaders(profile: Types.PlayerProfileData?)
	local unitCount = if profile then countDict(profile.Units) else 0
	local maxUnits = if profile then getMaxUnitCapacity(profile) else GameConfig.ServerLimits.DefaultUnitBagCapacity
	local equipCount = if profile then countDict(profile.Equipments) else 0
	local maxEquips = GameConfig.ServerLimits.DefaultEquipBagCapacity

	if heroesTabLabel then
		heroesTabLabel.Text = string.format("HEROES (%d/%d)", unitCount, maxUnits)
	end
	styleTopTabButton(heroesTabGrad, heroesTabStroke, heroesTabLabel, activeTab == "Units")

	if equipTabLabel then
		equipTabLabel.Text = string.format("EQUIPMENT (%d/%d)", equipCount, maxEquips)
	end
	styleTopTabButton(equipTabGrad, equipTabStroke, equipTabLabel, activeTab == "Equipment")

	if presetsBtn and profile then
		local squadCount = if profile.ActiveSquad then #profile.ActiveSquad else 0
		presetsBtn.SetText(string.format("TEAM PRESETS (%d/%d)", squadCount, getMaxSquadSlots(profile)))
	end

	if filterCycleLabel then
		if activeTab == "Units" then
			local fMode: UnitFilterMode = UNIT_FILTER_CYCLE[unitFilterIdx] or "All"
			filterCycleLabel.Text = "Filters: " .. (UNIT_FILTER_LABELS[fMode] or fMode)
		else
			local eMode: EquipFilterMode = EQUIP_FILTER_CYCLE[equipFilterIdx] or "All"
			filterCycleLabel.Text = "Filters: " .. eMode
		end
	end

	if sortModeLabel then
		if activeTab == "Units" then
			local sMode: UnitSortMode = UNIT_SORT_CYCLE[unitSortIdx] or "RarityLv"
			sortModeLabel.Text = "Sort by: " .. (UNIT_SORT_LABELS[sMode] or sMode)
		else
			local sMode: EquipSortMode = EQUIP_SORT_CYCLE[equipSortIdx] or "RarityEnh"
			sortModeLabel.Text = "Sort by: " .. (EQUIP_SORT_LABELS[sMode] or sMode)
		end
	end

	if sortDirLabel then
		sortDirLabel.Text = if sortDescending then "↓" else "↑"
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
		syncPlaceholderCells(0)
		return
	end

	local savedCanvasPos = scroll.CanvasPosition
	local visibleCount = 0

	if activeTab == "Units" then
		clearEquipCards()
		local filtered = getFilteredSortedUnits(profile)
		local squadMap = getActiveSquadIndexMap(profile)
		local seen: { [string]: boolean } = {}
		local selectedGUID = UIComponents.GetSelectedUnitGUID()
		visibleCount = #filtered

		for idx, unit in ipairs(filtered) do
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
		local filteredEquips = getFilteredSortedEquipments(profile, UIComponents.GetSelectedUnitGUID())
		local seen: { [string]: boolean } = {}
		visibleCount = #filteredEquips

		for idx, equip in ipairs(filteredEquips) do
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

	syncPlaceholderCells(visibleCount)

	if pendingResetScroll then
		pendingResetScroll = false
		scroll.CanvasPosition = Vector2.zero
	else
		scroll.CanvasPosition = savedCanvasPos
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
	pendingResetScroll = true
	playSFX("Click")
	refreshGrid()
end

-- ============================================================================
-- UI CONSTRUCTION
-- ============================================================================
local function buildUI()
	local shell = UIComponents.CreateModalShell({
		ModalId = "Units",
		Title = "HERO INVENTORY & SQUAD",
		GlowTheme = "Units",
		HeaderStyle = "CrimsonGoldBanner",
		Size = UDim2.fromOffset(980, 560),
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
			pendingResetScroll = true
			refreshAll()
		end,
		OnClosed = function()
			closeActivePopup()
		end,
	})
	modalShell = shell

	local content = shell.ContentArea

	-- ------------------------------------------------------------------------
	-- TOP CENTERED TAB BAR + TEAM PRESETS (Y = 0..38)
	-- ------------------------------------------------------------------------
	local topTabBar = Instance.new("Frame")
	topTabBar.Name = "TopTabsBar"
	topTabBar.Position = UDim2.fromOffset(0, 0)
	topTabBar.Size = UDim2.new(1, 0, 0, 38)
	topTabBar.BackgroundTransparency = 1
	topTabBar.ZIndex = 54
	topTabBar.Parent = content

	local topTabLayout = Instance.new("UIListLayout")
	topTabLayout.FillDirection = Enum.FillDirection.Horizontal
	topTabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	topTabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topTabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topTabLayout.Padding = UDim.new(0, 10)
	topTabLayout.Parent = topTabBar

	local function createPillTabButton(
		name: string,
		initialText: string,
		widthPx: number,
		layoutOrder: number,
		targetTab: TabMode
	): (TextButton, UIGradient, UIStroke, TextLabel)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.LayoutOrder = layoutOrder
		btn.Size = UDim2.fromOffset(widthPx, 34)
		btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 55
		btn.Parent = topTabBar

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = btn

		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(32, 39, 54), Color3.fromRGB(24, 30, 42))
		grad.Parent = btn

		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromRGB(71, 85, 105)
		stroke.Thickness = 1.6
		stroke.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = initialText
		lbl.TextColor3 = UITheme.Colors.TextWhite
		lbl.TextSize = 15
		lbl.ZIndex = 56
		lbl.Parent = btn
		UIComponents.ApplyTextStroke(lbl, 2.2)

		btn.Activated:Connect(function()
			switchTab(targetTab)
		end)

		return btn, grad, stroke, lbl
	end

	heroesTabBtn, heroesTabGrad, heroesTabStroke, heroesTabLabel =
		createPillTabButton("HeroesTab", "HEROES (0/150)", 204, 1, "Units")
	equipTabBtn, equipTabGrad, equipTabStroke, equipTabLabel =
		createPillTabButton("EquipmentTab", "EQUIPMENT (0/100)", 226, 2, "Equipment")

	presetsBtn = UIComponents.CreateGlossyButton({
		Parent = topTabBar,
		Name = "TeamPresetsButton",
		Text = "TEAM PRESETS (0/2)",
		Preset = "Blue",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(224, 34),
		TextSize = 14,
		CornerRadius = UDim.new(0, 8),
		ZIndex = 56,
		OnActivated = function()
			playSFX("Click")
			openSquadPresetsPopup()
		end,
	})

	-- ------------------------------------------------------------------------
	-- LEFT REGION: FILTER/SORT BAR + 4-COLUMN GRID (Position (0, 44), 324x464)
	-- ------------------------------------------------------------------------
	local leftPanel = UIComponents.CreateRecessedPanel(
		content,
		UDim2.fromOffset(324, 464),
		UDim2.fromOffset(0, 44)
	)
	leftPanel.Name = "InventoryLeftPanel"
	leftPanel.ZIndex = 53

	local toolbar = Instance.new("Frame")
	toolbar.Name = "FilterSortToolbar"
	toolbar.Position = UDim2.fromOffset(5, 5)
	toolbar.Size = UDim2.new(1, -10, 0, 34)
	toolbar.BackgroundTransparency = 1
	toolbar.ZIndex = 54
	toolbar.Parent = leftPanel

	local function createToolbarChip(name: string, parent: Instance, size: UDim2, pos: UDim2, layoutOrder: number?): (TextButton, TextLabel)
		local btn = Instance.new("TextButton")
		btn.Name = name
		if layoutOrder then
			btn.LayoutOrder = layoutOrder
		else
			btn.Position = pos
		end
		btn.Size = size
		btn.BackgroundColor3 = Color3.fromRGB(24, 31, 46)
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 55
		btn.Parent = parent

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 7)
		c.Parent = btn

		local s = Instance.new("UIStroke")
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Color = Color3.fromRGB(86, 106, 142)
		s.Thickness = 1.6
		s.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(4, 0)
		lbl.Size = UDim2.new(1, -8, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.Text = ""
		lbl.TextColor3 = UITheme.Colors.TextWhite
		lbl.TextSize = 13
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.ZIndex = 56
		lbl.Parent = btn
		UIComponents.ApplyTextStroke(lbl, 1.8)

		return btn, lbl
	end

	local filterBtn, filterLbl = createToolbarChip("FilterCycleButton", toolbar, UDim2.fromOffset(126, 30), UDim2.fromOffset(0, 2), nil)
	filterCycleLabel = filterLbl
	filterBtn.Activated:Connect(function()
		playSFX("Click")
		if activeTab == "Units" then
			unitFilterIdx = (unitFilterIdx % #UNIT_FILTER_CYCLE) + 1
		else
			equipFilterIdx = (equipFilterIdx % #EQUIP_FILTER_CYCLE) + 1
		end
		pendingResetScroll = true
		refreshGrid()
	end)

	local sortCluster = Instance.new("Frame")
	sortCluster.Name = "SortCluster"
	sortCluster.AnchorPoint = Vector2.new(1, 0)
	sortCluster.Position = UDim2.new(1, 0, 0, 2)
	sortCluster.Size = UDim2.fromOffset(186, 30)
	sortCluster.BackgroundTransparency = 1
	sortCluster.ZIndex = 54
	sortCluster.Parent = toolbar

	local sortLayout = Instance.new("UIListLayout")
	sortLayout.FillDirection = Enum.FillDirection.Horizontal
	sortLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	sortLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	sortLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sortLayout.Padding = UDim.new(0, 3)
	sortLayout.Parent = sortCluster

	local sortBtn, sortLbl = createToolbarChip("SortModeButton", sortCluster, UDim2.fromOffset(153, 30), UDim2.fromOffset(0, 0), 1)
	sortLbl.TextColor3 = Color3.fromRGB(254, 249, 195)
	sortModeLabel = sortLbl
	sortBtn.Activated:Connect(function()
		playSFX("Click")
		if activeTab == "Units" then
			unitSortIdx = (unitSortIdx % #UNIT_SORT_CYCLE) + 1
		else
			equipSortIdx = (equipSortIdx % #EQUIP_SORT_CYCLE) + 1
		end
		pendingResetScroll = true
		refreshGrid()
	end)

	local dirBtn, dirLbl = createToolbarChip("SortDirButton", sortCluster, UDim2.fromOffset(30, 30), UDim2.fromOffset(0, 0), 2)
	dirLbl.Position = UDim2.fromOffset(0, 0)
	dirLbl.Size = UDim2.fromScale(1, 1)
	dirLbl.TextSize = 16
	dirLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
	sortDirLabel = dirLbl
	dirBtn.Activated:Connect(function()
		playSFX("Click")
		sortDescending = not sortDescending
		pendingResetScroll = true
		refreshGrid()
	end)

	-- 4-Column Scrolling Grid (72x72 cards cleanly inside 320px scroll container)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "InventoryGridScroll"
	scroll.Position = UDim2.fromOffset(2, 42)
	scroll.Size = UDim2.new(1, -4, 1, -46)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Color3.fromRGB(71, 85, 105)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ZIndex = 55
	scroll.Parent = leftPanel
	gridScroll = scroll

	local scrollPad = Instance.new("UIPadding")
	scrollPad.PaddingTop = UDim.new(0, 4)
	scrollPad.PaddingBottom = UDim.new(0, 6)
	scrollPad.PaddingLeft = UDim.new(0, 4)
	scrollPad.PaddingRight = UDim.new(0, 7)
	scrollPad.Parent = scroll

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(72, 72)
	gridLayout.CellPadding = UDim2.fromOffset(5, 5)
	gridLayout.FillDirection = Enum.FillDirection.Horizontal
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	-- ------------------------------------------------------------------------
	-- CENTER REGION: OPEN 3D HERO STAGE + PARTY 5-SLOT TRAY (330, 44, 282x464)
	-- ------------------------------------------------------------------------
	local centerColumn = Instance.new("Frame")
	centerColumn.Name = "CenterStageColumn"
	centerColumn.Position = UDim2.fromOffset(330, 44)
	centerColumn.Size = UDim2.fromOffset(282, 464)
	centerColumn.BackgroundTransparency = 1
	centerColumn.ZIndex = 53
	centerColumn.Parent = content

	local stageFrame = Instance.new("Frame")
	stageFrame.Name = "Open3DStage"
	stageFrame.Position = UDim2.fromOffset(0, 0)
	stageFrame.Size = UDim2.fromOffset(282, 380)
	stageFrame.BackgroundTransparency = 1
	stageFrame.ZIndex = 54
	stageFrame.Parent = centerColumn

	local stageGlow = Instance.new("Frame")
	stageGlow.Name = "RarityAuraBackdrop"
	stageGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	stageGlow.Position = UDim2.fromScale(0.5, 0.48)
	stageGlow.Size = UDim2.fromOffset(230, 230)
	stageGlow.BackgroundColor3 = Color3.fromRGB(168, 85, 247)
	stageGlow.BackgroundTransparency = 0.72
	stageGlow.BorderSizePixel = 0
	stageGlow.ZIndex = 55
	stageGlow.Parent = stageFrame

	local sgCorner = Instance.new("UICorner")
	sgCorner.CornerRadius = UDim.new(1, 0)
	sgCorner.Parent = stageGlow

	local sgGrad = Instance.new("UIGradient")
	sgGrad.Rotation = 90
	sgGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.65),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	sgGrad.Parent = stageGlow

	local rigHolder = Instance.new("Frame")
	rigHolder.Name = "FullBodyRigHolder"
	rigHolder.Position = UDim2.fromOffset(0, 0)
	rigHolder.Size = UDim2.fromOffset(282, 376)
	rigHolder.BackgroundTransparency = 1
	rigHolder.ZIndex = 56
	rigHolder.Parent = stageFrame
	inspectorRigHolder = rigHolder

	local cEmpty = Instance.new("Frame")
	cEmpty.Name = "CenterEmptyState"
	cEmpty.Size = UDim2.fromScale(1, 1)
	cEmpty.BackgroundTransparency = 1
	cEmpty.Visible = true
	cEmpty.ZIndex = 57
	cEmpty.Parent = stageFrame
	centerEmptyState = cEmpty

	local cEmptyLbl = Instance.new("TextLabel")
	cEmptyLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	cEmptyLbl.Position = UDim2.fromScale(0.5, 0.5)
	cEmptyLbl.Size = UDim2.fromOffset(250, 120)
	cEmptyLbl.BackgroundTransparency = 1
	cEmptyLbl.Font = UITheme.Fonts.Primary
	cEmptyLbl.Text = "No Heroes Owned Yet.\n\nVisit an Egg Pedestal to summon your first Hero!"
	cEmptyLbl.TextColor3 = UITheme.Colors.TextMuted
	cEmptyLbl.TextSize = 15
	cEmptyLbl.TextWrapped = true
	cEmptyLbl.ZIndex = 58
	cEmptyLbl.Parent = cEmpty
	UIComponents.ApplyTextStroke(cEmptyLbl, 1.8)

	-- Bottom PARTY 5-Slot Tray
	local partyTray = UIComponents.CreateRecessedPanel(
		centerColumn,
		UDim2.fromOffset(282, 78),
		UDim2.fromOffset(0, 386)
	)
	partyTray.Name = "PartySlotsTray"
	partyTray.ZIndex = 54

	local partyLayout = Instance.new("UIListLayout")
	partyLayout.FillDirection = Enum.FillDirection.Horizontal
	partyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	partyLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	partyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	partyLayout.Padding = UDim.new(0, 4)
	partyLayout.Parent = partyTray

	table.clear(partySlotRefs)
	for slotIdx = 1, 5 do
		local pBtn = Instance.new("TextButton")
		pBtn.Name = "PartySlot_" .. tostring(slotIdx)
		pBtn.LayoutOrder = slotIdx
		pBtn.Size = UDim2.fromOffset(51, 64)
		pBtn.BackgroundColor3 = Color3.fromRGB(26, 33, 48)
		pBtn.BorderSizePixel = 0
		pBtn.AutoButtonColor = false
		pBtn.Text = ""
		pBtn.ZIndex = 56
		pBtn.Parent = partyTray

		local pCorner = Instance.new("UICorner")
		pCorner.CornerRadius = UDim.new(0, 9)
		pCorner.Parent = pBtn

		local pGrad = Instance.new("UIGradient")
		pGrad.Rotation = 90
		pGrad.Enabled = false
		pGrad.Parent = pBtn

		local pBorderFrame = Instance.new("Frame")
		pBorderFrame.Name = "PartyBorderFrame"
		pBorderFrame.Size = UDim2.fromScale(1, 1)
		pBorderFrame.BackgroundTransparency = 1
		pBorderFrame.ZIndex = 59
		pBorderFrame.Parent = pBtn

		local pbCorner = Instance.new("UICorner")
		pbCorner.CornerRadius = UDim.new(0, 9)
		pbCorner.Parent = pBorderFrame

		local pStroke = Instance.new("UIStroke")
		pStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pStroke.Color = Color3.fromRGB(71, 85, 105)
		pStroke.Thickness = 1.6
		pStroke.Parent = pBorderFrame

		local pClip = Instance.new("Frame")
		pClip.Name = "PartyPortraitClip"
		pClip.Position = UDim2.fromOffset(2, 2)
		pClip.Size = UDim2.new(1, -4, 1, -17)
		pClip.BackgroundTransparency = 1
		pClip.ClipsDescendants = true
		pClip.Visible = false
		pClip.ZIndex = 57
		pClip.Parent = pBtn

		local pPlus = Instance.new("TextLabel")
		pPlus.Position = UDim2.fromOffset(0, 3)
		pPlus.Size = UDim2.new(1, 0, 1, -18)
		pPlus.BackgroundTransparency = 1
		pPlus.Font = UITheme.Fonts.Primary
		pPlus.Text = "+"
		pPlus.TextColor3 = Color3.fromRGB(168, 184, 208)
		pPlus.TextSize = 24
		pPlus.ZIndex = 57
		pPlus.Parent = pBtn

		local pLock = Instance.new("Frame")
		pLock.AnchorPoint = Vector2.new(0.5, 0.5)
		pLock.Position = UDim2.new(0.5, 0, 0.40, 0)
		pLock.Size = UDim2.fromOffset(22, 22)
		pLock.BackgroundTransparency = 1
		pLock.Visible = false
		pLock.ZIndex = 57
		pLock.Parent = pBtn
		PortraitAndIconRenderer.Attach3DIcon(pLock, "Padlock")
		applyIconOpacity(pLock, 0.55)

		local pTag = Instance.new("TextLabel")
		pTag.AnchorPoint = Vector2.new(0.5, 1)
		pTag.Position = UDim2.new(0.5, 0, 1, -1)
		pTag.Size = UDim2.new(1, -2, 0, 14)
		pTag.BackgroundTransparency = 1
		pTag.Font = UITheme.Fonts.Primary
		pTag.Text = "PARTY"
		pTag.TextColor3 = Color3.fromRGB(254, 240, 138)
		pTag.TextSize = 11
		pTag.ZIndex = 58
		pTag.Parent = pBtn
		UIComponents.ApplyTextStroke(pTag, 1.6)

		pBtn.Activated:Connect(function()
			local profile = UIComponents.GetProfile()
			if not profile then
				return
			end
			playSFX("Click")
			local maxSlots = getMaxSquadSlots(profile)
			if slotIdx > maxSlots then
				UIComponents.ShowToast(
					string.format("Clear Trial Tower or unlock Extra Squad Slots GamePass to open Slot %d!", slotIdx),
					"Info"
				)
				return
			end

			local squadList = profile.ActiveSquad or {}
			local slotGUID = squadList[slotIdx]
			local selectedGUID = UIComponents.GetSelectedUnitGUID()

			if slotGUID and profile.Units and profile.Units[slotGUID] then
				if slotGUID == selectedGUID then
					runInventoryAction({
						Action = "UnequipUnit",
						UnitGUID = slotGUID,
					})
				else
					UIComponents.SetSelectedUnitGUID(slotGUID)
					updateSelectionHighlight()
					refreshInspector()
				end
			else
				if not selectedGUID or not profile.Units or not profile.Units[selectedGUID] then
					UIComponents.ShowToast("Select a Hero from the left inventory to add to Party!", "Info")
					return
				end
				local squadMap = getActiveSquadIndexMap(profile)
				if squadMap[selectedGUID] ~= nil then
					UIComponents.ShowToast("Selected Hero is already in your Party!", "Info")
					return
				end
				runInventoryAction({
					Action = "EquipUnit",
					UnitGUID = selectedGUID,
				})
			end
		end)

		table.insert(partySlotRefs, {
			Index = slotIdx,
			Button = pBtn,
			Gradient = pGrad,
			Stroke = pStroke,
			PortraitClip = pClip,
			PlusLabel = pPlus,
			LockIconFrame = pLock,
			BottomLabel = pTag,
			CurrentRenderKey = "",
		})
	end

	-- ------------------------------------------------------------------------
	-- RIGHT REGION: HERO INSPECTOR (Position (618, 44), Size 326x464)
	-- ------------------------------------------------------------------------
	local rightPanel = UIComponents.CreateRecessedPanel(
		content,
		UDim2.fromOffset(326, 464),
		UDim2.fromOffset(618, 44)
	)
	rightPanel.Name = "HeroDetailPanel"
	rightPanel.ZIndex = 53

	local emptyFrame = Instance.new("Frame")
	emptyFrame.Name = "InspectorEmptyState"
	emptyFrame.Position = UDim2.fromOffset(16, 20)
	emptyFrame.Size = UDim2.new(1, -32, 1, -40)
	emptyFrame.BackgroundTransparency = 1
	emptyFrame.Visible = true
	emptyFrame.ZIndex = 55
	emptyFrame.Parent = rightPanel
	inspectorEmptyState = emptyFrame

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.fromScale(1, 1)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Font = UITheme.Fonts.Primary
	emptyLbl.Text = "Select any Hero on the left to view Stats, Trait, Skill & Gear."
	emptyLbl.TextColor3 = UITheme.Colors.TextMuted
	emptyLbl.TextSize = 15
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

	local function styleRpgSubPanel(panel: Frame, accentColor: Color3, cornerRadiusPx: number)
		panel.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
		panel.BorderSizePixel = 0

		local pCorner = Instance.new("UICorner")
		pCorner.CornerRadius = UDim.new(0, cornerRadiusPx)
		pCorner.Parent = panel

		local pGrad = Instance.new("UIGradient")
		pGrad.Rotation = 90
		pGrad.Color = ColorSequence.new(Color3.fromRGB(22, 30, 46), Color3.fromRGB(13, 18, 29))
		pGrad.Parent = panel

		local pStroke = Instance.new("UIStroke")
		pStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pStroke.Color = accentColor
		pStroke.Thickness = 1.7
		pStroke.Transparency = 0.18
		pStroke.Parent = panel

		local topHighlight = Instance.new("Frame")
		topHighlight.Name = "TopInnerHighlight"
		topHighlight.Position = UDim2.fromOffset(10, 1)
		topHighlight.Size = UDim2.new(1, -20, 0, 1)
		topHighlight.BackgroundColor3 = Color3.fromRGB(253, 224, 71)
		topHighlight.BackgroundTransparency = 0.72
		topHighlight.BorderSizePixel = 0
		topHighlight.ZIndex = panel.ZIndex + 1
		topHighlight.Parent = panel
	end

	-- 1) Top Hero Header
	local infoBlock = Instance.new("Frame")
	infoBlock.Name = "HeroNameBlock"
	infoBlock.Position = UDim2.fromOffset(12, 8)
	infoBlock.Size = UDim2.new(1, -24, 0, 54)
	infoBlock.BackgroundTransparency = 1
	infoBlock.ZIndex = 55
	infoBlock.Parent = body

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "HeroName"
	nameLbl.Position = UDim2.fromOffset(0, 0)
	nameLbl.Size = UDim2.new(0.70, 0, 0, 32)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = UITheme.Fonts.Primary
	nameLbl.Text = "SON GOKU"
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = UITheme.Colors.TextWhite
	nameLbl.TextScaled = true
	nameLbl.TextWrapped = true
	nameLbl.ZIndex = 56
	nameLbl.Parent = infoBlock
	local nameConstraint = Instance.new("UITextSizeConstraint")
	nameConstraint.MinTextSize = 12
	nameConstraint.MaxTextSize = 26
	nameConstraint.Parent = nameLbl
	UIComponents.ApplyTextStroke(nameLbl, 2.5)
	inspectorNameLabel = nameLbl

	local lvLbl = Instance.new("TextLabel")
	lvLbl.Name = "HeroLevel"
	lvLbl.Position = UDim2.new(0.70, 0, 0, 3)
	lvLbl.Size = UDim2.new(0.30, 0, 0, 26)
	lvLbl.BackgroundTransparency = 1
	lvLbl.Font = UITheme.Fonts.Primary
	lvLbl.Text = "Lv. 50"
	lvLbl.TextXAlignment = Enum.TextXAlignment.Right
	lvLbl.TextColor3 = UITheme.Colors.TextWhite
	lvLbl.TextSize = 21
	lvLbl.ZIndex = 56
	lvLbl.Parent = infoBlock
	UIComponents.ApplyTextStroke(lvLbl, 2.3)
	inspectorLevelLabel = lvLbl

	local rarityLbl = Instance.new("TextLabel")
	rarityLbl.Name = "HeroRarity"
	rarityLbl.Position = UDim2.fromOffset(0, 32)
	rarityLbl.Size = UDim2.new(0.46, 0, 0, 20)
	rarityLbl.BackgroundTransparency = 1
	rarityLbl.Font = UITheme.Fonts.Primary
	rarityLbl.Text = "Legendary"
	rarityLbl.TextXAlignment = Enum.TextXAlignment.Left
	rarityLbl.TextColor3 = UITheme.Colors.TextGold
	rarityLbl.TextSize = 16
	rarityLbl.ZIndex = 56
	rarityLbl.Parent = infoBlock
	UIComponents.ApplyTextStroke(rarityLbl, 2.1)
	inspectorRarityLabel = rarityLbl

	local subInfoLbl = Instance.new("TextLabel")
	subInfoLbl.Name = "HeroWorldEvo"
	subInfoLbl.Position = UDim2.new(0.46, 0, 0, 33)
	subInfoLbl.Size = UDim2.new(0.54, 0, 0, 18)
	subInfoLbl.BackgroundTransparency = 1
	subInfoLbl.Font = UITheme.Fonts.Secondary
	subInfoLbl.Text = "DragonBall"
	subInfoLbl.TextXAlignment = Enum.TextXAlignment.Right
	subInfoLbl.TextColor3 = Color3.fromRGB(216, 224, 238)
	subInfoLbl.TextSize = 12
	subInfoLbl.ZIndex = 56
	subInfoLbl.Parent = infoBlock
	UIComponents.ApplyTextStroke(subInfoLbl, 1.4)
	inspectorSubInfoLabel = subInfoLbl

	-- 2) 3 Horizontal Sleek Minimalist-Sharp Stat Bars (HP, ATK, SPD)
	local statsContainer = Instance.new("Frame")
	statsContainer.Name = "StatBars"
	statsContainer.Position = UDim2.fromOffset(12, 65)
	statsContainer.Size = UDim2.new(1, -24, 0, 73)
	statsContainer.BackgroundTransparency = 1
	statsContainer.ZIndex = 55
	statsContainer.Parent = body

	local function createStatBarRow(statName: string, rowIndex: number, startColor: Color3, endColor: Color3): StatBarRefs
		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(0, (rowIndex - 1) * 24)
		row.Size = UDim2.new(1, 0, 0, 22)
		row.BackgroundTransparency = 1
		row.ZIndex = 55
		row.Parent = statsContainer

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(42, 22)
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
		track.Position = UDim2.fromOffset(44, 1)
		track.Size = UDim2.new(1, -44, 0, 19)
		track.BackgroundColor3 = Color3.fromRGB(11, 15, 24)
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.ZIndex = 56
		track.Parent = row

		local tCorner = Instance.new("UICorner")
		tCorner.CornerRadius = UDim.new(0, 6)
		tCorner.Parent = track

		local tStroke = Instance.new("UIStroke")
		tStroke.Color = Color3.fromRGB(58, 72, 98)
		tStroke.Thickness = 1.3
		tStroke.Parent = track

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0.5, 1)
		fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		fill.BorderSizePixel = 0
		fill.ZIndex = 57
		fill.Parent = track

		local fCorner = Instance.new("UICorner")
		fCorner.CornerRadius = UDim.new(0, 5)
		fCorner.Parent = fill

		local fGrad = Instance.new("UIGradient")
		fGrad.Color = ColorSequence.new(startColor, endColor)
		fGrad.Parent = fill

		local gloss = Instance.new("Frame")
		gloss.Position = UDim2.fromOffset(2, 1)
		gloss.Size = UDim2.new(1, -4, 0.34, 0)
		gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		gloss.BackgroundTransparency = 0.82
		gloss.BorderSizePixel = 0
		gloss.ZIndex = 58
		gloss.Parent = fill
		local gCorner = Instance.new("UICorner")
		gCorner.CornerRadius = UDim.new(0, 4)
		gCorner.Parent = gloss

		local valLbl = Instance.new("TextLabel")
		valLbl.Position = UDim2.fromOffset(8, 0)
		valLbl.Size = UDim2.new(1, -18, 1, 0)
		valLbl.BackgroundTransparency = 1
		valLbl.Font = UITheme.Fonts.Primary
		valLbl.Text = "0"
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.TextColor3 = UITheme.Colors.TextWhite
		valLbl.TextSize = 13
		valLbl.ZIndex = 59
		valLbl.Parent = track
		UIComponents.ApplyTextStroke(valLbl, 1.9)

		return {
			Fill = fill,
			ValueLabel = valLbl,
		}
	end

	statBarRefs = {
		HP = createStatBarRow("HP", 1, UITheme.Colors.StatHPStart, UITheme.Colors.StatHPEnd),
		ATK = createStatBarRow("ATK", 2, UITheme.Colors.StatDMGStart, UITheme.Colors.StatDMGEnd),
		SPD = createStatBarRow("SPD", 3, UITheme.Colors.StatSPDStart, UITheme.Colors.StatSPDEnd),
	}

	-- 3) 2-Row TRAIT & SKILL Box
	local traitSkillBox = Instance.new("Frame")
	traitSkillBox.Name = "TraitAndSkillBox"
	traitSkillBox.Position = UDim2.fromOffset(10, 142)
	traitSkillBox.Size = UDim2.new(1, -20, 0, 102)
	traitSkillBox.ZIndex = 55
	traitSkillBox.Parent = body
	styleRpgSubPanel(traitSkillBox, Color3.fromRGB(168, 126, 56), 10)

	local tsDivider = Instance.new("Frame")
	tsDivider.Position = UDim2.new(0, 10, 0, 50)
	tsDivider.Size = UDim2.new(1, -20, 0, 1)
	tsDivider.BackgroundColor3 = Color3.fromRGB(54, 68, 94)
	tsDivider.BorderSizePixel = 0
	tsDivider.ZIndex = 56
	tsDivider.Parent = traitSkillBox

	local function createTraitSkillRow(
		rowName: string,
		posY: number,
		iconType: string,
		badgeBg: Color3,
		badgeBorder: Color3,
		titleColor: Color3
	): (TextLabel, TextLabel)
		local row = Instance.new("Frame")
		row.Name = rowName
		row.Position = UDim2.fromOffset(6, posY)
		row.Size = UDim2.new(1, -12, 0, 44)
		row.BackgroundTransparency = 1
		row.ZIndex = 56
		row.Parent = traitSkillBox

		local badge = Instance.new("Frame")
		badge.Position = UDim2.fromOffset(0, 5)
		badge.Size = UDim2.fromOffset(34, 34)
		badge.BackgroundColor3 = badgeBg
		badge.BorderSizePixel = 0
		badge.ZIndex = 57
		badge.Parent = row
		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 8)
		bCorner.Parent = badge
		local bStroke = Instance.new("UIStroke")
		bStroke.Color = badgeBorder
		bStroke.Thickness = 1.5
		bStroke.Parent = badge
		PortraitAndIconRenderer.Attach3DIcon(badge, iconType)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(40, 2)
		titleLbl.Size = UDim2.new(1, -42, 0, 20)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UITheme.Fonts.Primary
		titleLbl.Text = ""
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = titleColor
		titleLbl.TextSize = 14
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.ZIndex = 57
		titleLbl.Parent = row
		UIComponents.ApplyTextStroke(titleLbl, 1.7)

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(40, 23)
		subLbl.Size = UDim2.new(1, -42, 0, 18)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = UITheme.Fonts.Secondary
		subLbl.Text = ""
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
		subLbl.TextSize = 12
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd
		subLbl.ZIndex = 57
		subLbl.Parent = row
		UIComponents.ApplyTextStroke(subLbl, 1.2)

		return titleLbl, subLbl
	end

	traitTitleLabel, traitSubLabel = createTraitSkillRow(
		"TraitRow",
		4,
		"GoldStar",
		Color3.fromRGB(48, 36, 18),
		Color3.fromRGB(245, 190, 66),
		Color3.fromRGB(254, 240, 138)
	)
	skillTitleLabel, skillSubLabel = createTraitSkillRow(
		"SkillRow",
		54,
		"FlameShard",
		Color3.fromRGB(20, 38, 56),
		Color3.fromRGB(56, 189, 248),
		Color3.fromRGB(165, 243, 252)
	)

	-- 4) Sleek Framed EQUIPMENT Section & 4 Labeled Gear Slots (Weapons, Armor, Boots, Necklace)
	local equipSectionBox = Instance.new("Frame")
	equipSectionBox.Name = "EquipmentSectionBox"
	equipSectionBox.Position = UDim2.fromOffset(10, 250)
	equipSectionBox.Size = UDim2.new(1, -20, 0, 126)
	equipSectionBox.ZIndex = 55
	equipSectionBox.Parent = body
	styleRpgSubPanel(equipSectionBox, Color3.fromRGB(168, 126, 56), 10)

	local gearHeaderLbl = Instance.new("TextLabel")
	gearHeaderLbl.Name = "GearHeaderLabel"
	gearHeaderLbl.Position = UDim2.fromOffset(10, 5)
	gearHeaderLbl.Size = UDim2.new(1, -20, 0, 18)
	gearHeaderLbl.BackgroundTransparency = 1
	gearHeaderLbl.Font = UITheme.Fonts.Primary
	gearHeaderLbl.Text = "EQUIPMENT"
	gearHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
	gearHeaderLbl.TextColor3 = UITheme.Colors.TextGold
	gearHeaderLbl.TextSize = 13
	gearHeaderLbl.ZIndex = 56
	gearHeaderLbl.Parent = equipSectionBox
	UIComponents.ApplyTextStroke(gearHeaderLbl, 1.6)

	local gearRow = Instance.new("Frame")
	gearRow.Name = "GearSlotsRow"
	gearRow.Position = UDim2.fromOffset(6, 25)
	gearRow.Size = UDim2.new(1, -12, 0, 94)
	gearRow.BackgroundTransparency = 1
	gearRow.ZIndex = 56
	gearRow.Parent = equipSectionBox

	local gearLayout = Instance.new("UIListLayout")
	gearLayout.FillDirection = Enum.FillDirection.Horizontal
	gearLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gearLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	gearLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gearLayout.Padding = UDim.new(0, 5)
	gearLayout.Parent = gearRow

	table.clear(gearSlotRefs)
	for i, slot in ipairs(SLOT_LIST) do
		local slotBtn = Instance.new("TextButton")
		slotBtn.Name = "GearSlot_" .. slot
		slotBtn.LayoutOrder = i
		slotBtn.Size = UDim2.fromOffset(68, 88)
		slotBtn.BackgroundColor3 = Color3.fromRGB(22, 29, 43)
		slotBtn.BorderSizePixel = 0
		slotBtn.AutoButtonColor = false
		slotBtn.Text = ""
		slotBtn.ZIndex = 57
		slotBtn.Parent = gearRow

		local sCorner = Instance.new("UICorner")
		sCorner.CornerRadius = UDim.new(0, 8)
		sCorner.Parent = slotBtn

		local sGrad = Instance.new("UIGradient")
		sGrad.Rotation = 90
		sGrad.Enabled = false
		sGrad.Parent = slotBtn

		local sStroke = Instance.new("UIStroke")
		sStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		sStroke.Color = Color3.fromRGB(66, 82, 112)
		sStroke.Thickness = 1.6
		sStroke.Parent = slotBtn

		local iconHolder = Instance.new("Frame")
		iconHolder.AnchorPoint = Vector2.new(0.5, 0)
		iconHolder.Position = UDim2.new(0.5, 0, 0, 6)
		iconHolder.Size = UDim2.fromOffset(44, 44)
		iconHolder.BackgroundTransparency = 1
		iconHolder.Visible = true
		iconHolder.ZIndex = 58
		iconHolder.Parent = slotBtn

		local plusLbl = Instance.new("TextLabel")
		plusLbl.AnchorPoint = Vector2.new(1, 0)
		plusLbl.Position = UDim2.new(1, -4, 0, 2)
		plusLbl.Size = UDim2.fromOffset(18, 18)
		plusLbl.BackgroundTransparency = 1
		plusLbl.Font = UITheme.Fonts.Primary
		plusLbl.Text = "+"
		plusLbl.TextColor3 = Color3.fromRGB(178, 192, 216)
		plusLbl.TextSize = 16
		plusLbl.ZIndex = 60
		plusLbl.Parent = slotBtn
		UIComponents.ApplyTextStroke(plusLbl, 1.5)

		local enhLbl = Instance.new("TextLabel")
		enhLbl.AnchorPoint = Vector2.new(1, 0)
		enhLbl.Position = UDim2.new(1, -4, 0, 2)
		enhLbl.Size = UDim2.fromOffset(34, 16)
		enhLbl.BackgroundTransparency = 1
		enhLbl.Font = UITheme.Fonts.Primary
		enhLbl.Text = "+0"
		enhLbl.TextXAlignment = Enum.TextXAlignment.Right
		enhLbl.TextColor3 = UITheme.Colors.TextGold
		enhLbl.TextSize = 12
		enhLbl.Visible = false
		enhLbl.ZIndex = 60
		enhLbl.Parent = slotBtn
		UIComponents.ApplyTextStroke(enhLbl, 1.7)

		local bottomLbl = Instance.new("TextLabel")
		bottomLbl.AnchorPoint = Vector2.new(0.5, 1)
		bottomLbl.Position = UDim2.new(0.5, 0, 1, -4)
		bottomLbl.Size = UDim2.new(1, -4, 0, 18)
		bottomLbl.BackgroundTransparency = 1
		bottomLbl.Font = UITheme.Fonts.Primary
		bottomLbl.Text = SLOT_DISPLAY_NAMES[slot] or slot
		bottomLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
		bottomLbl.TextSize = 12
		bottomLbl.ZIndex = 60
		bottomLbl.Parent = slotBtn
		UIComponents.ApplyTextStroke(bottomLbl, 1.7)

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
			DimSlotKey = slot .. "|empty",
			PlusLabel = plusLbl,
			EnhanceLabel = enhLbl,
			BottomLabel = bottomLbl,
			CurrentEquipKey = "",
		})
	end

	-- 5) Premium RPG Action Command Dock + 5 Tactile 3D Bevel Buttons
	local actionDock = Instance.new("Frame")
	actionDock.Name = "ActionDockFrame"
	actionDock.Position = UDim2.fromOffset(6, 382)
	actionDock.Size = UDim2.new(1, -12, 0, 74)
	actionDock.BackgroundColor3 = Color3.fromRGB(18, 23, 35)
	actionDock.BorderSizePixel = 0
	actionDock.ZIndex = 55
	actionDock.Parent = body

	local dockCorner = Instance.new("UICorner")
	dockCorner.CornerRadius = UDim.new(0, 12)
	dockCorner.Parent = actionDock

	local dockStroke = Instance.new("UIStroke")
	dockStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	dockStroke.Color = Color3.fromRGB(196, 138, 52)
	dockStroke.Thickness = 2
	dockStroke.Parent = actionDock

	local dockTopLine = Instance.new("Frame")
	dockTopLine.Name = "TopInnerHighlight"
	dockTopLine.Position = UDim2.fromOffset(12, 1)
	dockTopLine.Size = UDim2.new(1, -24, 0, 1)
	dockTopLine.BackgroundColor3 = Color3.fromRGB(253, 224, 71)
	dockTopLine.BackgroundTransparency = 0.58
	dockTopLine.BorderSizePixel = 0
	dockTopLine.ZIndex = 56
	dockTopLine.Parent = actionDock

	local actionRow = Instance.new("Frame")
	actionRow.Name = "ActionButtonsRow"
	actionRow.Position = UDim2.fromOffset(4, 5)
	actionRow.Size = UDim2.new(1, -8, 1, -10)
	actionRow.BackgroundTransparency = 1
	actionRow.ZIndex = 56
	actionRow.Parent = actionDock

	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	actionLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actionLayout.SortOrder = Enum.SortOrder.LayoutOrder
	actionLayout.Padding = UDim.new(0, 4)
	actionLayout.Parent = actionRow

	local function createRpgDockButton(cfg: {
		Name: string,
		Text: string,
		Preset: UITheme.ButtonPresetName,
		LayoutOrder: number,
		Width: number,
		TextSize: number,
		EmblemIcon: string,
		IsTwoLine: boolean?,
		OnActivated: () -> (),
	}): UIComponents.GlossyButtonHandle
		local btnHeight = 60
		local handle = UIComponents.CreateGlossyButton({
			Parent = actionRow,
			Name = cfg.Name,
			Text = cfg.Text,
			Preset = cfg.Preset,
			LayoutOrder = cfg.LayoutOrder,
			Size = UDim2.fromOffset(cfg.Width, btnHeight),
			TextSize = cfg.TextSize,
			CornerRadius = UDim.new(0, 10),
			ZIndex = 57,
			OnActivated = cfg.OnActivated,
		})

		handle.OuterStroke.Thickness = 2.2

		local glossBand = handle.Button:FindFirstChild("GlossHighlight")
		if glossBand and glossBand:IsA("Frame") then
			glossBand.Position = UDim2.new(0.5, 0, 0, 2)
			glossBand.Size = UDim2.new(1, -6, 0.36, 0)
			glossBand.BackgroundTransparency = 0.76
		end

		local bottomBevel = Instance.new("Frame")
		bottomBevel.Name = "BottomBevel"
		bottomBevel.AnchorPoint = Vector2.new(0.5, 1)
		bottomBevel.Position = UDim2.new(0.5, 0, 1, -1)
		bottomBevel.Size = UDim2.new(1, -2, 0, 7)
		bottomBevel.BackgroundColor3 = Color3.fromRGB(6, 10, 18)
		bottomBevel.BackgroundTransparency = 0.44
		bottomBevel.BorderSizePixel = 0
		bottomBevel.ZIndex = handle.Button.ZIndex + 1
		bottomBevel.Parent = handle.Button

		local bevelCorner = Instance.new("UICorner")
		bevelCorner.CornerRadius = UDim.new(0, 8)
		bevelCorner.Parent = bottomBevel

		local innerRim = Instance.new("Frame")
		innerRim.Name = "InnerRim"
		innerRim.AnchorPoint = Vector2.new(0.5, 0.5)
		innerRim.Position = UDim2.fromScale(0.5, 0.5)
		innerRim.Size = UDim2.new(1, -4, 1, -4)
		innerRim.BackgroundTransparency = 1
		innerRim.ZIndex = handle.Button.ZIndex + 2
		innerRim.Parent = handle.Button

		local rimCorner = Instance.new("UICorner")
		rimCorner.CornerRadius = UDim.new(0, 8)
		rimCorner.Parent = innerRim

		local rimStroke = Instance.new("UIStroke")
		rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rimStroke.Color = Color3.fromRGB(255, 245, 210)
		rimStroke.Thickness = 1.3
		rimStroke.Transparency = 0.55
		rimStroke.Parent = innerRim

		local emblemBadge = Instance.new("Frame")
		emblemBadge.Name = "EmblemBadge"
		emblemBadge.AnchorPoint = Vector2.new(0.5, 0)
		emblemBadge.Position = UDim2.new(0.5, 0, 0, 3)
		emblemBadge.Size = UDim2.fromOffset(18, 18)
		emblemBadge.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
		emblemBadge.BackgroundTransparency = 0.42
		emblemBadge.BorderSizePixel = 0
		emblemBadge.ZIndex = handle.Button.ZIndex + 3
		emblemBadge.Parent = handle.Button

		local emblemCorner = Instance.new("UICorner")
		emblemCorner.CornerRadius = UITheme.Corners.Pill
		emblemCorner.Parent = emblemBadge

		local emblemStroke = Instance.new("UIStroke")
		emblemStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		emblemStroke.Color = Color3.fromRGB(255, 240, 200)
		emblemStroke.Thickness = 1.0
		emblemStroke.Transparency = 0.58
		emblemStroke.Parent = emblemBadge

		local emblemIcon = Instance.new("Frame")
		emblemIcon.Name = "EmblemIcon"
		emblemIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		emblemIcon.Position = UDim2.fromScale(0.5, 0.5)
		emblemIcon.Size = UDim2.fromOffset(14, 14)
		emblemIcon.BackgroundTransparency = 1
		emblemIcon.ZIndex = handle.Button.ZIndex + 4
		emblemIcon.Parent = emblemBadge
		PortraitAndIconRenderer.Attach3DIcon(emblemIcon, cfg.EmblemIcon)

		handle.Label.Font = UITheme.Fonts.Primary
		handle.Label.ZIndex = handle.Button.ZIndex + 4
		handle.Label.TextWrapped = false
		if cfg.IsTwoLine then
			handle.Label.Position = UDim2.new(0, 1, 0, 21)
			handle.Label.Size = UDim2.new(1, -2, 0, 32)
			handle.Label.LineHeight = 0.90
		else
			handle.Label.Position = UDim2.new(0, 1, 0, 22)
			handle.Label.Size = UDim2.new(1, -2, 0, 30)
		end
		UIComponents.ApplyTextStroke(handle.Label, 2.2)

		return handle
	end

	btnEquipUnit = createRpgDockButton({
		Name = "EquipUnitButton",
		Text = "EQUIP",
		Preset = "Green",
		LayoutOrder = 1,
		Width = 60,
		TextSize = 14,
		EmblemIcon = "CrossedSwords",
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

	btnEvolve = createRpgDockButton({
		Name = "UpgradeEvolveButton",
		Text = "UPGRADE\nEVOLVE",
		Preset = "Orange",
		LayoutOrder = 2,
		Width = 68,
		TextSize = 13,
		EmblemIcon = "FlameShard",
		IsTwoLine = true,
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
				UIComponents.ShowToast("This Hero is already at max evolution or cannot evolve.", "Info")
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
				UIComponents.ShowToast("Requires S Potential and Level 50 to evolve!", "Warning")
				UIComponents.OpenModal("WorldStation", {
					Station = "Evolution",
					UnitGUID = unit.GUID,
				})
			end
		end,
	})

	btnFeedEXP = createRpgDockButton({
		Name = "FeedEXPButton",
		Text = "FEED\nEXP",
		Preset = "Purple",
		LayoutOrder = 3,
		Width = 56,
		TextSize = 14,
		EmblemIcon = "MagicBook",
		IsTwoLine = true,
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
				UIComponents.ShowToast("Hero is already at max Level 50!", "Info")
				return
			end
			playSFX("Click")
			openFeedExpPopup(guid)
		end,
	})

	btnSellUnit = createRpgDockButton({
		Name = "SellHeroButton",
		Text = "SELL",
		Preset = "Red",
		LayoutOrder = 4,
		Width = 50,
		TextSize = 14,
		EmblemIcon = "GoldCoin",
		OnActivated = function()
			playSFX("Click")
			openSellOrSalvagePopup(activeTab)
		end,
	})

	btnLockUnit = createRpgDockButton({
		Name = "LockUnitButton",
		Text = "LOCK",
		Preset = "Gold",
		LayoutOrder = 5,
		Width = 56,
		TextSize = 14,
		EmblemIcon = "Padlock",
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
