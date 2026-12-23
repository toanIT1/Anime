--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local UITheme = require(script.Parent.Parent.UITheme)
local Palette = UITheme.Palette
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.Parent.PortraitAndIconRenderer)
local GlassPrimitives = require(script.Parent.GlassPrimitives)
local UnitShowcaseRoom = require(script.Parent.UnitShowcaseRoom)
local UnitView = require(script.Parent.Parent.StationUnitUI)

export type UnitsSubMode = "Units" | "Gear"
export type UnitFilterMode = "All" | "Squad" | "Mythical+" | "DragonBall" | "OnePiece" | "JujutsuKaisen"
export type UnitSortMode = "Power" | "Rarity" | "Level"
export type EquipFilterMode = "All" | "Weapon" | "Necklace" | "Relic"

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
	HoverHandle: GlassPrimitives.HoverScaleHandle,
	SelectionGlow: UIStroke,
	RarityName: string,
	NameLabel: TextLabel,
	NameEffectCleanup: (() -> ())?,
	SelectedStrokeCleanup: (() -> ())?,
	SelectedEmbersCleanup: (() -> ())?,
	SelectedAuraCleanup: (() -> ())?,
	EmberFxLayer: Frame,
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
	NameScrim: Frame,
	EmptyStroke: UIStroke,
	PortraitHolder: Frame,
	SlotNumLabel: TextLabel,
	PotLabel: TextLabel,
	PotStroke: UIStroke,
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

-- Accent names let rarity strokes use UITheme.StrokePresets.ByAccent (bible §1.4).
local RARITY_ACCENT_NAME: { [string]: string } = {
	Common = "Silver", Uncommon = "Green", Rare = "Blue", Epic = "Purple",
	Legendary = "Gold", Mythical = "Magenta", Secret = "Red", Craft = "Bronze",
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
	[1] = { Border = AnimeTheme.Colors.AccentCyan, Bg = UITheme.TintedSurface(Palette.Accents.Cyan, 0.45), Label = "TIER 1 GEAR" },
	[2] = { Border = AnimeTheme.Colors.AccentViolet, Bg = UITheme.TintedSurface(Palette.Accents.Purple, 0.55), Label = "TIER 2 GEAR" },
	[3] = { Border = Palette.Accents.Gold.Base, Bg = UITheme.TintedSurface(Palette.Accents.Gold, 0.45), Label = "TIER 3 GEAR" },
}

local SLOT_ART_KEYS: { [Types.EquipmentSlot]: string } = {
	Weapon = "Equip_Weapon",
	Necklace = "Equip_Necklace",
	-- TODO_ICON: IconRelicSlotStarRail
	Relic = "Item_HakiCrystal",
}

local SLOT_STAT_LABEL: { [Types.EquipmentSlot]: string } = {
	Weapon = "DMG",
	Necklace = "HP",
	Relic = "HP",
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
	local meta = def :: {
		Passive: { Name: string?, Description: string? }?,
		Role: string?,
		AttackRangeType: string?,
		AttackRangeStuds: number?,
		TargetPriority: string?,
	}
	if meta.Passive and type(meta.Passive.Description) == "string" and meta.Passive.Description ~= "" then
		local rolePrefix = if type(meta.Role) == "string" and meta.Role ~= ""
			then string.format("[%s · %s] ", meta.Role, meta.AttackRangeType or "Melee")
			else ""
		return rolePrefix .. meta.Passive.Description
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
	if pct == 0 then
		return def.PassiveName or "Tactical Passive"
	end
	return string.format("+%d%% %s", pct, def.PassiveType)
end

-- Bible §2.5 grade chips: S gold, A purple, B green, C teal, D muted on InsetDeep.
local GRADE_ACCENTS: { [string]: UITheme.AccentSpec } = {
	S = UITheme.Palette.Accents.Gold,
	A = UITheme.Palette.Accents.Purple,
	B = UITheme.Palette.Accents.Green,
	C = UITheme.Palette.Accents.Teal,
}

local function getGradeVisual(rank: string?): (Color3, Color3)
	local letter = string.upper(tostring(rank or "D"))
	local accent = GRADE_ACCENTS[letter]
	if not accent then
		return UITheme.Palette.Text.Muted, UITheme.Palette.Surfaces.InsetDeep
	end
	-- Star Rail dark-slate backing (bible §2.5): colored letter/border on InsetDeep.
	return accent.Base, UITheme.Palette.Surfaces.InsetDeep
end

-- Bible §4.9: Manga Hard Contrast plate behind each main panel. The plate is a
-- sibling of the panel frame under the hub ScreenGui, which uses
-- ZIndexBehavior.Sibling (render is subtree-atomic), so the plate must sit one
-- ZIndex BELOW the panel frame; at an equal ZIndex it would paint over every
-- child of the panel no matter the child's own ZIndex.
local function makeChamferPanel(host: Instance, panel: GlassPrimitives.GlassPanelHandle, accentRuleColor: Color3?): GlassPrimitives.AngledPlateHandle
	local plate = GlassPrimitives.CreateAngledPlate(host, {
		Name = panel.Frame.Name .. "Chamfer",
		Style = "Panel",
		Size = panel.Frame.Size,
		Position = panel.Frame.Position,
		AnchorPoint = panel.Frame.AnchorPoint,
		ZIndex = panel.Frame.ZIndex - 1,
		ShowHardShadow = true,
		BackgroundColor = UITheme.Palette.Surfaces.Panel,
		BackgroundGradient = UITheme.Gradients.Glass.Color,
		BackgroundTransparency = 0.06,
		StrokeColor = UITheme.StrokePresets.CardOutline.Color,
		StrokeThickness = UITheme.StrokePresets.CardOutline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.CardOutline.Transparency,
		AccentRuleColor = accentRuleColor or UITheme.Palette.Accents.Gold.Base,
	})
	local hairline = Instance.new("UIStroke")
	hairline.Name = "InnerHairline"
	hairline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	hairline.LineJoinMode = Enum.LineJoinMode.Round
	hairline.Color = UITheme.StrokePresets.Hairline.Color
	hairline.Thickness = UITheme.StrokePresets.Hairline.Thickness
	hairline.Transparency = UITheme.StrokePresets.Hairline.Transparency
	hairline.Parent = plate.Fill
	panel.Corner.CornerRadius = UITheme.Radii.Sharp
	panel.Frame.BackgroundTransparency = 1
	panel.Stroke.Enabled = false
	return plate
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
	local pickFor: string? = nil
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
	local activePassivePopup: TextButton? = nil
	local currentPassiveDef: Types.UnitDefinition? = nil
	local sellPopupOpen = false

	-- Panel-scope motion registry: every attach helper's cleanup() is stored here
	-- and invoked exactly once before effects are re-attached, so a refresh,
	-- selection change or close can never accumulate gradients or loop entries.
	local effectCleanups: { () -> () } = {}
	local function clearAllEffectCleanups()
		for _, stop in ipairs(effectCleanups) do
			stop()
		end
		table.clear(effectCleanups)
	end
	local function clearAllCardEffectCleanups()
		for _, entry in ipairs(renderedUnitCards) do
			if entry.NameEffectCleanup then
				entry.NameEffectCleanup()
				entry.NameEffectCleanup = nil
			end
			if entry.SelectedStrokeCleanup then
				entry.SelectedStrokeCleanup()
				entry.SelectedStrokeCleanup = nil
			end
			if entry.SelectedEmbersCleanup then
				entry.SelectedEmbersCleanup()
				entry.SelectedEmbersCleanup = nil
			end
			if entry.SelectedAuraCleanup then
				entry.SelectedAuraCleanup()
				entry.SelectedAuraCleanup = nil
			end
		end
	end

	-- Key (GUID|UnitId|rarity) of the unit whose panel effects are currently
	-- attached. Effects re-attach only when this key changes, so a periodic
	-- profile-sync refresh keeps the gradients' phase instead of restarting them.
	local attachedEffectKey: string? = nil

	-- Living-motion color sequences: 5 symmetric stops so the rotating stroke /
	-- flowing text loops seamlessly at any phase. Colors come 100% from the palette.
	local function accentTextSequence(accent: UITheme.AccentSpec): ColorSequence
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, accent.Base),
			ColorSequenceKeypoint.new(0.25, accent.Light),
			ColorSequenceKeypoint.new(0.50, Palette.Text.Primary),
			ColorSequenceKeypoint.new(0.75, accent.Light),
			ColorSequenceKeypoint.new(1.00, accent.Base),
		})
	end
	-- Đợt 2.7 multi-hue rarity names: closed ColorSequence (first color repeated
	-- at 1.00) so AttachFlowingTextGradient's phase-shift loop never snaps. All
	-- colors come from the UITheme palette.
	local function rarityTextSequence(rarity: string): ColorSequence
		if rarity == "Mythical" or rarity == "Craft" then
			return UITheme.RainbowSequence
		end
		local colors: { Color3 }
		if rarity == "Uncommon" then
			colors = { Palette.Accents.Green.Base, Palette.Accents.Teal.Base, Palette.Accents.Green.Light, Palette.Accents.Teal.Light }
		elseif rarity == "Rare" then
			colors = { Palette.Accents.Blue.Base, Palette.Accents.Cyan.Base, Palette.Accents.Blue.Light, Palette.Accents.Cyan.Light }
		elseif rarity == "Epic" then
			colors = { Palette.Accents.Purple.Base, Palette.Accents.Magenta.Base, Palette.Accents.Purple.Light, Palette.Accents.Magenta.Light }
		elseif rarity == "Legendary" then
			colors = { Palette.Accents.Gold.Dark, Palette.Accents.Gold.Base, Palette.Accents.Gold.Light, Palette.Text.Primary }
		elseif rarity == "Secret" then
			colors = { Palette.Accents.Red.Dark, Palette.Accents.Red.Base, Palette.Accents.Magenta.Base, Palette.Accents.Gold.Base }
		else -- Common and any unknown rarity
			colors = { Palette.Accents.Silver.Dark, Palette.Accents.Silver.Base, Palette.Text.Primary, Palette.Accents.Silver.Base }
		end
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, colors[1]),
			ColorSequenceKeypoint.new(0.25, colors[2]),
			ColorSequenceKeypoint.new(0.50, colors[3]),
			ColorSequenceKeypoint.new(0.75, colors[4]),
			ColorSequenceKeypoint.new(1.00, colors[1]),
		})
	end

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
	towerFallbackHolder.BackgroundColor3 = UITheme.Effects.Bevel.Color
	towerFallbackHolder.BackgroundTransparency = 0.08
	towerFallbackHolder.ClipsDescendants = true
	towerFallbackHolder.Visible = false
	towerFallbackHolder.ZIndex = 44
	towerFallbackHolder.Parent = root
	AnimeTheme.AddCorner(towerFallbackHolder, UDim.new(0, 14))
	local fbGalaxyGrad = Instance.new("UIGradient")
	fbGalaxyGrad.Name = "FallbackGalaxyGradient"
	fbGalaxyGrad.Rotation = UITheme.Gradients.Shell.Rotation
	fbGalaxyGrad.Color = UITheme.Gradients.Shell.Color
	fbGalaxyGrad.Parent = towerFallbackHolder

	AnimeIcons.CreateImage(towerFallbackHolder, "Inventory_Galaxy", {
		Name = "FallbackGalaxyArt",
		ScaleType = Enum.ScaleType.Crop,
		KeepAspectRatio = false,
		DropShadow = false,
		ZIndex = 44,
	})

	local dragHintLabel = Instance.new("TextLabel")
	dragHintLabel.Name = "DragHintLabel"
	dragHintLabel.AnchorPoint = Vector2.new(0.5, 1)
	dragHintLabel.Position = UDim2.new(0.51, 0, 1, -152)
	dragHintLabel.Size = UDim2.fromOffset(188, 22)
	dragHintLabel.BackgroundColor3 = Palette.Surfaces.Inset
	dragHintLabel.BackgroundTransparency = 0.42
	dragHintLabel.Font = UITheme.Fonts.Secondary
	dragHintLabel.TextSize = 11
	dragHintLabel.TextColor3 = Palette.Text.Secondary
	dragHintLabel.TextStrokeTransparency = 1
	dragHintLabel.Text = "‹  DRAG TO ROTATE 360°  ›"
	dragHintLabel.ZIndex = 45
	dragHintLabel.Parent = root
	local dhC = Instance.new("UICorner")
	dhC.CornerRadius = UITheme.Radii.Pill
	dhC.Parent = dragHintLabel
	AnimeTheme.AddGlassStroke(dragHintLabel, Palette.Surfaces.Edge, 1.0, 0.55)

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
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0,
		BackgroundGradient = UITheme.Gradients.Glass.Color,
		BackgroundGradientTransparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 0.10),
			NumberSequenceKeypoint.new(0.50, 0.16),
			NumberSequenceKeypoint.new(1.00, 0.12),
		}),
		BackgroundGradientRotation = 125,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.CardOutline.Color,
		StrokeThickness = UITheme.StrokePresets.CardOutline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.CardOutline.Transparency,
		ShowGlow = false,
		ZIndex = 47,
	})
	makeChamferPanel(root, hotbarPanel)

	local hotbarTitle = Instance.new("TextLabel")
	hotbarTitle.Position = UDim2.fromOffset(14, 8)
	hotbarTitle.Size = UDim2.new(1, -28, 0, 18)
	hotbarTitle.BackgroundTransparency = 1
	hotbarTitle.Font = UITheme.Fonts.Primary
	hotbarTitle.TextSize = UITheme.Typography.Scale.Caption.Size
	hotbarTitle.TextXAlignment = Enum.TextXAlignment.Left
	hotbarTitle.TextColor3 = Palette.Text.Secondary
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
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0,
		BackgroundGradient = UITheme.Gradients.Glass.Color,
		BackgroundGradientTransparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 0.10),
			NumberSequenceKeypoint.new(0.50, 0.16),
			NumberSequenceKeypoint.new(1.00, 0.12),
		}),
		BackgroundGradientRotation = 125,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.CardOutline.Color,
		StrokeThickness = UITheme.StrokePresets.CardOutline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.CardOutline.Transparency,
		ShowGlow = false,
		ClipsDescendants = true,
		ZIndex = 46,
	})
	makeChamferPanel(root, leftPanel)

	-- Row 1: Search Box + Sub-mode toggle ("Units" | "Gear")
	local topRow1 = Instance.new("Frame")
	topRow1.Position = UDim2.fromOffset(12, 12)
	topRow1.Size = UDim2.new(1, -24, 0, 32)
	topRow1.BackgroundTransparency = 1
	topRow1.ZIndex = 47
	topRow1.Parent = leftPanel.Frame

	local searchPanel = GlassPrimitives.CreateAngledPlate(topRow1, {
		Name = "SearchPanel",
		Style = "Stat",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 47,
		ShowHardShadow = true,
		BackgroundColor = UITheme.Palette.Surfaces.InsetDeep,
		BackgroundTransparency = 0.04,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
	})
	-- TODO_ICON: IconSearchStarRail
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
	searchInput.Font = UITheme.Fonts.Secondary
	searchInput.TextSize = UITheme.Typography.Scale.Caption.Size
	searchInput.TextXAlignment = Enum.TextXAlignment.Left
	searchInput.TextColor3 = Palette.Text.Primary
	searchInput.PlaceholderColor3 = Palette.Text.Muted
	searchInput.PlaceholderText = "Search..."
	searchInput.Text = ""
	searchInput.ClearTextOnFocus = false
	searchInput.ZIndex = 49
	searchInput.Parent = searchPanel.Frame

	-- Row 2 (Units): Enlarged Filter + Sort dropdown triggers
	local unitsControlsRow = Instance.new("Frame")
	unitsControlsRow.Position = UDim2.fromOffset(12, 50)
	unitsControlsRow.Size = UDim2.new(1, -24, 0, 44)
	unitsControlsRow.BackgroundTransparency = 1
	unitsControlsRow.ZIndex = 47
	unitsControlsRow.Parent = leftPanel.Frame

	local filterBtn: GlassPrimitives.AngledButtonHandle
	local sortBtn: GlassPrimitives.AngledButtonHandle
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

	-- Units Grid Container (strict 12px inner padding + Surfaces.Void obsidian bokeh grid host)
	local unitsViewContainer = Instance.new("Frame")
	unitsViewContainer.Name = "UnitsGridView"
	unitsViewContainer.Position = UDim2.fromOffset(12, 100)
	unitsViewContainer.Size = UDim2.new(1, -24, 1, -112)
	unitsViewContainer.BackgroundTransparency = 1
	unitsViewContainer.ZIndex = 48
	unitsViewContainer.Parent = leftPanel.Frame

	local gridHost = Instance.new("Frame")
	gridHost.Name = "UnitsGridObsidianHost"
	gridHost.Position = UDim2.fromOffset(0, 0)
	gridHost.Size = UDim2.new(1, 0, 1, -104)
	gridHost.BackgroundColor3 = Palette.Surfaces.Void
	gridHost.BackgroundTransparency = 0.08
	gridHost.BorderSizePixel = 0
	gridHost.ClipsDescendants = true
	gridHost.ZIndex = 48
	gridHost.Parent = unitsViewContainer
	local ghCorner = Instance.new("UICorner")
	ghCorner.CornerRadius = UITheme.Radii.Chip
	ghCorner.Parent = gridHost
	local ghStroke = Instance.new("UIStroke")
	ghStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ghStroke.Color = AnimeTheme.Colors.Divider
	ghStroke.Thickness = UITheme.Metrics.StrokeHairline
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
		Size = UDim2.new(1, -118, 0, 34),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ZIndex = 47,
	})
	-- TODO_ICON: IconUnitBagStarRail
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
	capacityLabel.Font = UITheme.Fonts.Secondary
	capacityLabel.TextSize = UITheme.Typography.Scale.Caption.Size
	capacityLabel.TextXAlignment = Enum.TextXAlignment.Left
	capacityLabel.TextColor3 = AnimeTheme.Colors.TextPrimary
	capacityLabel.Text = "Units: 0 / 150"
	capacityLabel.ZIndex = 48
	capacityLabel.Parent = capBox.Frame
	GlassPrimitives.ApplyTextConstraint(capacityLabel, 12, 15)

	-- Gear View Container (Grid + Embedded Gear Inspector, 12px inner padding)
	local gearViewContainer = Instance.new("Frame")
	gearViewContainer.Name = "GearGridView"
	gearViewContainer.Position = UDim2.fromOffset(12, 88)
	gearViewContainer.Size = UDim2.new(1, -24, 1, -100)
	gearViewContainer.BackgroundTransparency = 1
	gearViewContainer.Visible = false
	gearViewContainer.ZIndex = 48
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
		BackgroundColor = Palette.Surfaces.Scrim,
		BackgroundTransparency = 0.42,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = AnimeTheme.Colors.Equipment.Neon,
		StrokeThickness = 1.2,
		StrokeTransparency = 0.35,
		ZIndex = 48,
	})

	local gearIconSlot = GlassPrimitives.CreateGlassPanel(gearInspector.Frame, {
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.14,
		CornerRadius = UITheme.Radii.Chip,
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
	gearDetailName.Font = UITheme.Fonts.Primary
	gearDetailName.TextSize = UITheme.Typography.Scale.Caption.Size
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
	gearDetailStat.Font = UITheme.Fonts.Primary
	gearDetailStat.TextSize = UITheme.Typography.Scale.Caption.Size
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
	gearDetailBonus.Font = UITheme.Fonts.Secondary
	gearDetailBonus.TextSize = UITheme.Typography.Scale.Micro.Size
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
	gearDetailOwner.Font = UITheme.Fonts.Secondary
	gearDetailOwner.TextSize = UITheme.Typography.Scale.Micro.Size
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
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0,
		BackgroundGradient = UITheme.Gradients.Glass.Color,
		BackgroundGradientTransparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 0.10),
			NumberSequenceKeypoint.new(0.50, 0.16),
			NumberSequenceKeypoint.new(1.00, 0.12),
		}),
		BackgroundGradientRotation = 125,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.CardOutline.Color,
		StrokeThickness = UITheme.StrokePresets.CardOutline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.CardOutline.Transparency,
		ShowGlow = false,
		ClipsDescendants = false,
		ZIndex = 46,
	})
	makeChamferPanel(root, rightPanel)

	-- Top Rarity Glow Wash inside StatsPanel (clipped inside cornered header mask)
	local headerWashClip = Instance.new("Frame")
	headerWashClip.Name = "HeaderRarityWashClip"
	headerWashClip.Size = UDim2.new(1, 0, 0, 80)
	headerWashClip.BackgroundTransparency = 1
	headerWashClip.ClipsDescendants = true
	headerWashClip.ZIndex = 47
	headerWashClip.Parent = rightPanel.Frame

	local rarityTopWash = Instance.new("Frame")
	rarityTopWash.Name = "RarityTopWash"
	rarityTopWash.Size = UDim2.fromScale(1, 1)
	rarityTopWash.BackgroundColor3 = AnimeTheme.Colors.Rarity.Common.Main
	rarityTopWash.BackgroundTransparency = 0.82
	rarityTopWash.BorderSizePixel = 0
	rarityTopWash.ZIndex = 47
	rarityTopWash.Parent = headerWashClip
	local washCorner = Instance.new("UICorner")
	washCorner.CornerRadius = UITheme.Radii.Card
	washCorner.Parent = rarityTopWash
	local washGrad = Instance.new("UIGradient")
	washGrad.Rotation = 90
	washGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	washGrad.Parent = rarityTopWash

	-- Đợt 3: manga halftone wash over the rarity header band (nil-safe until the PNG lands).
	local headerHalftone = GlassPrimitives.CreateHalftoneOverlay(headerWashClip, {
		Size = UDim2.fromScale(1, 1),
		ZIndex = headerWashClip.ZIndex + 1,
	})
	headerHalftone.Visible = true

	local statsEmptyLabel = Instance.new("TextLabel")
	statsEmptyLabel.Size = UDim2.fromScale(1, 1)
	statsEmptyLabel.BackgroundTransparency = 1
	statsEmptyLabel.Font = UITheme.Fonts.Primary
	statsEmptyLabel.TextSize = UITheme.Typography.Scale.Body.Size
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

	-- Embedded Passive & Codex Card inside StatsBody (keeps center 3D stage completely clean)
	local codexStrip = GlassPrimitives.CreateGlassPanel(statsBody, {
		Name = "PassiveCodexStrip",
		Position = UDim2.fromOffset(0, 309),
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundGradient = UITheme.Gradients.Inset.Color,
		BackgroundTransparency = 0,
		CornerRadius = UITheme.Radii.Row,
		StrokeColor = UITheme.StrokePresets.Inset.Color,
		StrokeThickness = UITheme.StrokePresets.Inset.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Inset.Transparency,
		ShowGlow = false,
		ClipsDescendants = false,
		ZIndex = 48,
	})
	-- Compact 54px Passive & Codex bar (shows only Passive name; click to open detail popup)
	local codexPad = Instance.new("UIPadding")
	codexPad.PaddingTop = UDim.new(0, 8)
	codexPad.PaddingBottom = UDim.new(0, 8)
	codexPad.PaddingLeft = UDim.new(0, UITheme.Metrics.CardPadding)
	codexPad.PaddingRight = UDim.new(0, UITheme.Metrics.CardPadding)
	codexPad.Parent = codexStrip.Frame
	local passiveIconBox = GlassPrimitives.CreateGlassPanel(codexStrip.Frame, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor = UITheme.TintedSurface(Palette.Accents.Gold, 0.4),
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = AnimeTheme.Colors.TextGold,
		StrokeThickness = 1.2,
		StrokeTransparency = 0.30,
		ZIndex = 49,
	})
	-- TODO_ICON: IconPassiveStarRail
	AnimeIcons.CreateImage(passiveIconBox.Frame, "Skill", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		Tint = AnimeTheme.Colors.TextGold,
		DropShadow = false,
		ZIndex = 50,
	})
	local passiveTextColumn = Instance.new("Frame")
	passiveTextColumn.Name = "PassiveTextColumn"
	passiveTextColumn.AnchorPoint = Vector2.new(0, 0.5)
	passiveTextColumn.Position = UDim2.new(0, 46, 0.5, 0)
	passiveTextColumn.Size = UDim2.new(1, -46 - 92, 0, 24)
	passiveTextColumn.BackgroundTransparency = 1
	passiveTextColumn.ZIndex = 49
	passiveTextColumn.Parent = codexStrip.Frame

	local passiveTitleLbl = Instance.new("TextLabel")
	passiveTitleLbl.Size = UDim2.fromScale(1, 1)
	passiveTitleLbl.BackgroundTransparency = 1
	passiveTitleLbl.Font = UITheme.Typography.Scale.H3.Font
	passiveTitleLbl.TextSize = UITheme.Typography.Scale.H3.Size
	passiveTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	passiveTitleLbl.TextYAlignment = Enum.TextYAlignment.Center
	passiveTitleLbl.TextColor3 = Palette.Text.Primary
	passiveTitleLbl.Text = "Passive"
	passiveTitleLbl.TextWrapped = false
	passiveTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	passiveTitleLbl.ZIndex = 49
	passiveTitleLbl.Parent = passiveTextColumn

	local passiveBonusLbl = Instance.new("TextLabel")
	passiveBonusLbl.Size = UDim2.new(1, 0, 0, 0)
	passiveBonusLbl.Visible = false
	passiveBonusLbl.BackgroundTransparency = 1
	passiveBonusLbl.Font = UITheme.Typography.Scale.Caption.Font
	passiveBonusLbl.TextSize = UITheme.Typography.Scale.Caption.Size
	passiveBonusLbl.TextXAlignment = Enum.TextXAlignment.Left
	passiveBonusLbl.TextColor3 = Palette.Text.Secondary
	passiveBonusLbl.Text = "+0% Bonus"
	passiveBonusLbl.TextWrapped = true
	passiveBonusLbl.TextTruncate = Enum.TextTruncate.None
	passiveBonusLbl.ZIndex = 49
	passiveBonusLbl.Parent = passiveTextColumn

	local passiveHitBtn = Instance.new("TextButton")
	passiveHitBtn.Name = "PassiveDetailHitBtn"
	passiveHitBtn.Position = UDim2.fromOffset(0, 0)
	passiveHitBtn.Size = UDim2.new(1, -90, 1, 0)
	passiveHitBtn.BackgroundTransparency = 1
	passiveHitBtn.Text = ""
	passiveHitBtn.AutoButtonColor = false
	passiveHitBtn.ZIndex = 51
	passiveHitBtn.Parent = codexStrip.Frame

	passiveHitBtn.MouseEnter:Connect(function()
		codexStrip.Stroke.Color = Palette.Accents.Gold.Base
		codexStrip.Stroke.Transparency = 0.2
	end)
	passiveHitBtn.MouseLeave:Connect(function()
		codexStrip.Stroke.Color = UITheme.StrokePresets.Inset.Color
		codexStrip.Stroke.Transparency = UITheme.StrokePresets.Inset.Transparency
	end)

	local codexJumpBtn = GlassPrimitives.CreateAngledButton({
		Parent = codexStrip.Frame,
		Name = "CodexJumpBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(82, 32),
		Text = "Codex",
		TextSize = UITheme.Typography.Scale.Caption.Size,
		-- TODO_ICON: IconCodexStarRail
		IconKey = "Index",
		IconSize = 16,
		ZIndex = 49,
		IsPrimaryCTA = false,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		AccentBarColor = Palette.Accents.Purple.Base,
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

	-- Compact Visual Hero Header (Name + Top-Right Glowing Potential Emblem + Rarity/Level Micro-Pills)
	local unitNameLbl = Instance.new("TextLabel")
	unitNameLbl.Position = UDim2.fromOffset(0, 0)
	unitNameLbl.Size = UDim2.new(1, -50, 0, 32)
	unitNameLbl.BackgroundTransparency = 1
	unitNameLbl.Font = UITheme.Fonts.Primary
	unitNameLbl.TextSize = UITheme.Typography.Scale.H2.Size
	unitNameLbl.TextXAlignment = Enum.TextXAlignment.Left
	unitNameLbl.TextColor3 = Palette.Text.Primary
	unitNameLbl.Text = "Unit Name"
	unitNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	unitNameLbl.ZIndex = 48
	unitNameLbl.Parent = statsBody
	GlassPrimitives.ApplyTextConstraint(unitNameLbl, 20, 32)
	GlassPrimitives.ApplyDropShadow(unitNameLbl, 2, 0.45)
	GlassPrimitives.ApplyTextStroke(unitNameLbl, 3.0, UITheme.StrokePresets.TextOutline.Color)

	-- Đợt 2.7 header FX overlays: decorative absolute-fill layers, out of any
	-- layout. Aura (45) sits behind the name/pill text (48+), embers (46) above
	-- the aura but still below the text; both clip to the header strip.
	local headerAuraLayer = Instance.new("Frame")
	headerAuraLayer.Name = "HeaderAuraLayer"
	headerAuraLayer.Position = UDim2.fromOffset(0, 0)
	headerAuraLayer.Size = UDim2.new(1, 0, 0, 74)
	headerAuraLayer.BackgroundTransparency = 1
	headerAuraLayer.BorderSizePixel = 0
	headerAuraLayer.Active = false
	headerAuraLayer.ClipsDescendants = true
	headerAuraLayer.ZIndex = 45
	headerAuraLayer.Parent = statsBody

	local headerEmberLayer = Instance.new("Frame")
	headerEmberLayer.Name = "HeaderRarityEmbers"
	headerEmberLayer.Position = UDim2.fromOffset(0, 0)
	headerEmberLayer.Size = UDim2.new(1, 0, 0, 74)
	headerEmberLayer.BackgroundTransparency = 1
	headerEmberLayer.BorderSizePixel = 0
	headerEmberLayer.Active = false
	headerEmberLayer.ClipsDescendants = true
	headerEmberLayer.ZIndex = 46
	headerEmberLayer.Parent = statsBody

	-- Top-Right Potential Rank Emblem (compact glowing square instead of verbose "POT C" pill)
	-- Grade colours come from the shared bible §2.5 helper (S = gold).
	local potSeedCol = getGradeVisual("S")
	local potBadgePanel = GlassPrimitives.CreateGlassPanel(statsBody, {
		Name = "PotentialRankEmblem",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 2),
		Size = UDim2.fromOffset(42, 42),
		BackgroundColor = Palette.Surfaces.Panel,
		BackgroundTransparency = 0.20,
		CornerRadius = UITheme.Radii.Row,
		StrokeColor = potSeedCol,
		StrokeThickness = 2.0,
		StrokeTransparency = 0.08,
		ZIndex = 49,
	})
	local potBadgeLbl = Instance.new("TextLabel")
	potBadgeLbl.Size = UDim2.fromScale(1, 1)
	potBadgeLbl.BackgroundTransparency = 1
	potBadgeLbl.Font = UITheme.Fonts.Primary
	potBadgeLbl.TextSize = UITheme.Typography.Scale.Stat.Size
	potBadgeLbl.TextColor3 = Palette.Text.Primary
	potBadgeLbl.Text = "C"
	potBadgeLbl.ZIndex = 50
	potBadgeLbl.Parent = potBadgePanel.Frame
	GlassPrimitives.ApplyTextStroke(potBadgeLbl, UITheme.Metrics.StrokeStrong, Palette.Surfaces.Outline)
	local potTextGrad = Instance.new("UIGradient")
	potTextGrad.Name = "PotTextGlowGrad"
	potTextGrad.Rotation = 90
	potTextGrad.Color = ColorSequence.new(UITheme.Effects.Bevel.Color, potSeedCol)
	potTextGrad.Parent = potBadgeLbl

	local potGlowAura = Instance.new("Frame")
	potGlowAura.Name = "PotBadgeOuterGlow"
	potGlowAura.AnchorPoint = Vector2.new(0.5, 0.5)
	potGlowAura.Position = UDim2.fromScale(0.5, 0.5)
	potGlowAura.Size = UDim2.new(1, 6, 1, 6)
	potGlowAura.BackgroundColor3 = potSeedCol
	potGlowAura.BackgroundTransparency = 0.78
	potGlowAura.BorderSizePixel = 0
	potGlowAura.ZIndex = 47
	potGlowAura.Parent = potBadgePanel.Frame
	AnimeTheme.AddCorner(potGlowAura, UDim.new(0, 11))
	GlassPrimitives.AttachTooltip(potBadgePanel.Frame, "Potential Rank (D -> S): multiplies all base unit stats.")

	local headerBadgesRow = Instance.new("Frame")
	headerBadgesRow.Position = UDim2.fromOffset(0, 34)
	headerBadgesRow.Size = UDim2.new(1, -50, 0, 26)
	headerBadgesRow.BackgroundTransparency = 1
	headerBadgesRow.ZIndex = 48
	headerBadgesRow.Parent = statsBody

	local hbLayout = Instance.new("UIListLayout")
	hbLayout.FillDirection = Enum.FillDirection.Horizontal
	hbLayout.Padding = UDim.new(0, 6)
	hbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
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
			Size = UDim2.fromOffset(width, 26),
			LayoutOrder = order,
			BackgroundColor = bgCol,
			BackgroundTransparency = bgTrans,
			CornerRadius = UITheme.Radii.Chip,
			StrokeColor = strokeCol,
			StrokeThickness = strokeThick,
			StrokeTransparency = strokeTrans,
			ZIndex = 48,
		})
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(4, 0)
		lbl.Size = UDim2.new(1, -8, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.TextSize = UITheme.Typography.Scale.Caption.Size
		lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		lbl.Text = "--"
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.ZIndex = 49
		lbl.Parent = p.Frame
		GlassPrimitives.ApplyTextConstraint(lbl, 12, 15)
		GlassPrimitives.ApplyTextStroke(lbl, UITheme.Metrics.StrokeBody, Palette.Surfaces.Outline)
		return p, lbl
	end

	local neutralBg = Palette.Surfaces.PanelRaised
	local neutralStroke = Palette.Text.Muted
	local rarBadgePanel, rarBadgeLbl = makeHeaderPill(1, 86, Palette.Surfaces.Scrim, 0.72, AnimeTheme.Colors.Units.Neon, 1.5, 0.10)
	local lvBadgePanel, soulLeftLbl = makeHeaderPill(2, 84, neutralBg, 0.35, neutralStroke, 1.2, 0.40)
	local stageBadgePanel, stageBadgeLbl = makeHeaderPill(3, 74, UITheme.TintedSurface(Palette.Accents.Purple, 0.55), 0.25, AnimeTheme.Colors.AccentViolet, 1.2, 0.20)
	stageBadgePanel.Frame.Visible = false

	-- Compact Evo status tag (only visible when unit can evolve or reaches MAX)
	local soulRightLbl = Instance.new("TextLabel")
	soulRightLbl.AnchorPoint = Vector2.new(1, 0)
	soulRightLbl.Position = UDim2.new(1, 0, 0, 46)
	soulRightLbl.Size = UDim2.fromOffset(115, 16)
	soulRightLbl.BackgroundTransparency = 1
	soulRightLbl.Font = UITheme.Fonts.Primary
	soulRightLbl.TextSize = UITheme.Typography.Scale.Caption.Size
	soulRightLbl.TextXAlignment = Enum.TextXAlignment.Right
	soulRightLbl.TextColor3 = AnimeTheme.Colors.TextGold
	soulRightLbl.Text = ""
	soulRightLbl.Visible = false
	soulRightLbl.ZIndex = 48
	soulRightLbl.Parent = statsBody

	local soulProgBar = GlassPrimitives.CreateProgressBar(
		statsBody,
		UDim2.new(1, 0, 0, 7),
		UDim2.fromOffset(0, 66),
		AnimeTheme.Colors.Units.Neon,
		48
	)

	-- 3-Column Visual Primary Stat Tiles (DMG / HP / SPD — Icon + Big Readable Number + Corner Rank)
	local statTilesFrame = Instance.new("Frame")
	statTilesFrame.Name = "PrimaryStatTiles"
	statTilesFrame.Position = UDim2.fromOffset(0, 81)
	statTilesFrame.Size = UDim2.new(1, 0, 0, 96)
	statTilesFrame.BackgroundTransparency = 1
	statTilesFrame.ZIndex = 48
	statTilesFrame.Parent = statsBody

	local tilesLayout = Instance.new("UIGridLayout")
	tilesLayout.CellSize = UDim2.new(0.3333, -6, 1, 0)
	tilesLayout.CellPadding = UDim2.fromOffset(8, 0)
	tilesLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tilesLayout.Parent = statTilesFrame

	type StatTileHandle = {
		Frame: Frame,
		RankBadge: Frame,
		ValueLabel: TextLabel,
		Accent: UITheme.AccentSpec,
		SetStat: (valStr: string, rankStr: string) -> (),
	}

	local function createStatTile(order: number, iconKey: string, shortTag: string, accent: UITheme.AccentSpec): StatTileHandle
		local tile = GlassPrimitives.CreateAngledPlate(statTilesFrame, {
			Name = "Tile_" .. shortTag,
			Style = "Stat",
			LayoutOrder = order,
			ZIndex = 48,
			ShowHardShadow = true,
			BackgroundColor = Palette.Surfaces.InsetDeep,
			BackgroundGradient = UITheme.Gradients.Inset.Color,
			BackgroundTransparency = 0,
			StrokeColor = UITheme.StrokePresets.Hairline.Color,
			StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
			StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
			AccentBarColor = accent.Base,
		})

		local rankBadge = Instance.new("Frame")
		rankBadge.Name = "RankPill"
		rankBadge.AnchorPoint = Vector2.new(1, 0)
		rankBadge.Position = UDim2.new(1, -5, 0, 5)
		rankBadge.Size = UDim2.fromOffset(24, 21)
		rankBadge.BackgroundColor3 = Palette.Surfaces.PanelRaised
		rankBadge.BackgroundTransparency = 0.10
		rankBadge.BorderSizePixel = 0
		rankBadge.ZIndex = 53
		rankBadge.Parent = tile.Frame
		AnimeTheme.AddCorner(rankBadge, UDim.new(0, 5))
		local rbStroke = Instance.new("UIStroke")
		rbStroke.Color = AnimeTheme.Colors.WellBorder
		rbStroke.Thickness = UITheme.Metrics.StrokeBody
		rbStroke.Transparency = 0.20
		rbStroke.Parent = rankBadge

		local rankLbl = Instance.new("TextLabel")
		rankLbl.Size = UDim2.fromScale(1, 1)
		rankLbl.BackgroundTransparency = 1
		rankLbl.Font = UITheme.Fonts.Primary
		rankLbl.TextSize = UITheme.Typography.Scale.Caption.Size
		rankLbl.TextColor3 = Palette.Text.Primary
		rankLbl.Text = "C"
		rankLbl.ZIndex = 54
		rankLbl.Parent = rankBadge

		AnimeIcons.CreateImage(tile.Frame, iconKey, {
			Name = "StatIcon",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 9),
			Size = UDim2.fromOffset(28, 28),
			DropShadow = true,
			ZIndex = 53,
		})

		local valLbl = Instance.new("TextLabel")
		valLbl.Name = "StatValue"
		valLbl.Position = UDim2.fromOffset(4, 40)
		valLbl.Size = UDim2.new(1, -8, 0, 30)
		valLbl.BackgroundTransparency = 1
		valLbl.Font = UITheme.Fonts.Primary
		valLbl.TextSize = UITheme.Typography.Scale.Stat.Size
		valLbl.TextColor3 = accent.Base
		valLbl.Text = "--"
		valLbl.TextTruncate = Enum.TextTruncate.AtEnd
		valLbl.ZIndex = 53
		valLbl.Parent = tile.Frame
		GlassPrimitives.ApplyTextConstraint(valLbl, 16, UITheme.Typography.Scale.Stat.Size)
		GlassPrimitives.ApplyTextStroke(valLbl, UITheme.StrokePresets.TextOutline.Thickness, UITheme.StrokePresets.TextOutline.Color)

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Name = "StatTag"
		tagLbl.Position = UDim2.fromOffset(4, 72)
		tagLbl.Size = UDim2.new(1, -8, 0, 16)
		tagLbl.BackgroundTransparency = 1
		tagLbl.Font = UITheme.Fonts.Primary
		tagLbl.TextSize = UITheme.Typography.Scale.Caption.Size
		tagLbl.TextColor3 = Palette.Text.Secondary
		tagLbl.Text = shortTag
		tagLbl.ZIndex = 53
		tagLbl.Parent = tile.Frame

		return {
			Frame = tile.Frame,
			RankBadge = rankBadge,
			ValueLabel = valLbl,
			Accent = accent,
			SetStat = function(valStr: string, rankStr: string)
				valLbl.Text = valStr
				rankLbl.Text = rankStr
				local gCol, gFill = getGradeVisual(rankStr)
				rankLbl.TextColor3 = gCol
				rbStroke.Color = gCol
				rankBadge.BackgroundColor3 = gFill
			end,
		}
	end

	-- TODO_ICON: StatDmgStarRail
	local dmgTile = createStatTile(1, "Stat_DMG", "DMG", Palette.Accents.Red)
	-- TODO_ICON: StatHpStarRail
	local hpTile = createStatTile(2, "Stat_HP", "HP", Palette.Accents.Green)
	-- TODO_ICON: StatSpdStarRail
	local spdTile = createStatTile(3, "Stat_SPD", "SPD", Palette.Accents.Cyan)

	GlassPrimitives.AttachTooltip(dmgTile.Frame, "Attack Damage (scaled by Potential, Gear & Soul Level).")
	GlassPrimitives.AttachTooltip(hpTile.Frame, "Max Health (scaled by Potential, Necklace & Soul Level).")
	GlassPrimitives.AttachTooltip(spdTile.Frame, "Attack & Movement Speed.")
	GlassPrimitives.AttachTooltip(passiveHitBtn, function()
		return string.format("%s\nClick to view passive details.", passiveTitleLbl.Text)
	end)

	-- 2-Column Combat Metrics Row (DPS + CRIT visual chips)
	local metricsRow = Instance.new("Frame")
	metricsRow.Name = "CombatMetricsRow"
	metricsRow.Position = UDim2.fromOffset(0, 185)
	metricsRow.Size = UDim2.new(1, 0, 0, 58)
	metricsRow.BackgroundTransparency = 1
	metricsRow.ZIndex = 48
	metricsRow.Parent = statsBody

	local function createMetricChip(isRight: boolean, iconKey: string, shortTag: string, accent: UITheme.AccentSpec): TextLabel
		local chip = GlassPrimitives.CreateAngledPlate(metricsRow, {
			Name = "Metric_" .. shortTag,
			AnchorPoint = if isRight then Vector2.new(1, 0) else Vector2.new(0, 0),
			Position = if isRight then UDim2.new(1, 0, 0, 0) else UDim2.fromOffset(0, 0),
			Size = UDim2.new(0.5, -4, 1, 0),
			Style = "Stat",
			ZIndex = 48,
			ShowHardShadow = true,
			BackgroundColor = Palette.Surfaces.InsetDeep,
			BackgroundGradient = UITheme.Gradients.Inset.Color,
			BackgroundTransparency = 0,
			StrokeColor = UITheme.StrokePresets.Hairline.Color,
			StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
			StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
			AccentBarColor = accent.Base,
		})

		AnimeIcons.CreateImage(chip.Frame, iconKey, {
			Name = "MetricIcon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(24, 24),
			DropShadow = false,
			ZIndex = 53,
		})

		local val = Instance.new("TextLabel")
		val.Position = UDim2.fromOffset(44, 6)
		val.Size = UDim2.new(1, -50, 0, 26)
		val.BackgroundTransparency = 1
		val.Font = UITheme.Fonts.Primary
		val.TextSize = UITheme.Typography.Scale.Stat.Size
		val.TextXAlignment = Enum.TextXAlignment.Left
		val.TextColor3 = accent.Base
		val.Text = "--"
		val.TextTruncate = Enum.TextTruncate.AtEnd
		val.ZIndex = 53
		val.Parent = chip.Frame
		GlassPrimitives.ApplyTextConstraint(val, 14, UITheme.Typography.Scale.Stat.Size)
		GlassPrimitives.ApplyTextStroke(val, UITheme.Metrics.StrokeStrong, Palette.Surfaces.Outline)

		local tag = Instance.new("TextLabel")
		tag.Position = UDim2.fromOffset(44, 33)
		tag.Size = UDim2.new(1, -50, 0, 16)
		tag.BackgroundTransparency = 1
		tag.Font = UITheme.Fonts.Primary
		tag.TextSize = UITheme.Typography.Scale.Caption.Size
		tag.TextXAlignment = Enum.TextXAlignment.Left
		tag.TextColor3 = Palette.Text.Secondary
		tag.Text = shortTag
		tag.ZIndex = 53
		tag.Parent = chip.Frame
		return val
	end

	-- TODO_ICON: StatDpsStarRail
	local estDpsValueLbl = createMetricChip(false, "Achieve_Kills", "DPS", Palette.Accents.Gold)
	-- TODO_ICON: StatCritStarRail
	local critValueLbl = createMetricChip(true, "Store_PotentialReset", "CRIT", Palette.Accents.Magenta)

	-- Compact Visual Skill Card (Icon Badge + Skill Name + Target/Multiplier Pill)
	local skillCard = GlassPrimitives.CreateGlassPanel(statsBody, {
		Name = "SkillShowcaseCard",
		Position = UDim2.fromOffset(0, 244),
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundGradient = UITheme.Gradients.Inset.Color,
		BackgroundTransparency = 0,
		CornerRadius = UITheme.Radii.Row,
		StrokeColor = UITheme.StrokePresets.Inset.Color,
		StrokeThickness = UITheme.StrokePresets.Inset.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Inset.Transparency,
		ShowGlow = false,
		ZIndex = 48,
	})

	local skillIconBox = GlassPrimitives.CreateGlassPanel(skillCard.Frame, {
		Name = "SkillIconWell",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(42, 42),
		BackgroundColor = UITheme.TintedSurface(Palette.Accents.Cyan, 0.3),
		BackgroundTransparency = 0.10,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = AnimeTheme.Colors.AccentCyan,
		StrokeThickness = 1.3,
		StrokeTransparency = 0.30,
		ZIndex = 49,
	})
	-- TODO_ICON: IconSkillStarRail
	AnimeIcons.CreateImage(skillIconBox.Frame, "Skill", {
		Name = "SkillIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		DropShadow = false,
		ZIndex = 50,
	})

	local skillValueLbl = Instance.new("TextLabel")
	skillValueLbl.Name = "SkillName"
	skillValueLbl.Position = UDim2.fromOffset(60, 8)
	skillValueLbl.Size = UDim2.new(1, -174, 0, 25)
	skillValueLbl.BackgroundTransparency = 1
	skillValueLbl.Font = UITheme.Fonts.Primary
	skillValueLbl.TextSize = UITheme.Typography.Scale.H3.Size
	skillValueLbl.TextXAlignment = Enum.TextXAlignment.Left
	skillValueLbl.TextColor3 = Palette.Text.Primary
	skillValueLbl.Text = "--"
	skillValueLbl.TextTruncate = Enum.TextTruncate.AtEnd
	skillValueLbl.ZIndex = 49
	skillValueLbl.Parent = skillCard.Frame
	GlassPrimitives.ApplyTextConstraint(skillValueLbl, 14, 20)
	GlassPrimitives.ApplyTextStroke(skillValueLbl, UITheme.Metrics.StrokeBody, Palette.Surfaces.Outline)

	local skillTargetLbl = Instance.new("TextLabel")
	skillTargetLbl.Name = "SkillTargetTag"
	skillTargetLbl.Position = UDim2.fromOffset(60, 34)
	skillTargetLbl.Size = UDim2.new(1, -138, 0, 17)
	skillTargetLbl.BackgroundTransparency = 1
	skillTargetLbl.Font = UITheme.Fonts.Primary
	skillTargetLbl.TextSize = UITheme.Typography.Scale.Caption.Size
	skillTargetLbl.TextXAlignment = Enum.TextXAlignment.Left
	skillTargetLbl.TextColor3 = Palette.Accents.Cyan.Light
	skillTargetLbl.Text = "SINGLE"
	skillTargetLbl.ZIndex = 49
	skillTargetLbl.Parent = skillCard.Frame

	-- Đợt 3: Combat Stat Plate. Static plate only — no UIScale, Size or Position
	-- tween, so the DMG multiplier never moves or pulses.
	local skillStatPlate = GlassPrimitives.CreateAngledPlate(skillCard.Frame, {
		Name = "SkillCombatStatPlate",
		Style = "Stat",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(96, 44),
		ZIndex = 49,
		ShowHardShadow = true,
		BackgroundColor = Palette.Surfaces.InsetDeep,
		BackgroundGradient = UITheme.Gradients.Inset.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		AccentBarColor = Palette.Accents.Gold.Base,
	})
	local skillAccentBar = skillStatPlate.Frame:FindFirstChild("AccentBar") :: Frame?
	local skillPlateContent = Instance.new("Frame")
	skillPlateContent.Name = "SkillPlateContent"
	skillPlateContent.Size = UDim2.fromScale(1, 1)
	skillPlateContent.BackgroundTransparency = 1
	skillPlateContent.ZIndex = 54
	skillPlateContent.Parent = skillStatPlate.Frame
	local skillPlatePad = Instance.new("UIPadding")
	skillPlatePad.PaddingLeft = UDim.new(0, 12)
	skillPlatePad.PaddingRight = UDim.new(0, 6)
	skillPlatePad.PaddingTop = UDim.new(0, 2)
	skillPlatePad.PaddingBottom = UDim.new(0, 2)
	skillPlatePad.Parent = skillPlateContent
	local skillPlateLayout = Instance.new("UIListLayout")
	skillPlateLayout.FillDirection = Enum.FillDirection.Vertical
	skillPlateLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	skillPlateLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	skillPlateLayout.SortOrder = Enum.SortOrder.LayoutOrder
	skillPlateLayout.Padding = UDim.new(0, 0)
	skillPlateLayout.Parent = skillPlateContent
	local skillStatTagLbl = Instance.new("TextLabel")
	skillStatTagLbl.Name = "SkillStatTag"
	skillStatTagLbl.LayoutOrder = 1
	skillStatTagLbl.AutomaticSize = Enum.AutomaticSize.Y
	skillStatTagLbl.Size = UDim2.new(1, 0, 0, 0)
	skillStatTagLbl.BackgroundTransparency = 1
	skillStatTagLbl.Font = UITheme.Fonts.Primary
	skillStatTagLbl.TextSize = UITheme.Typography.Scale.Micro.Size
	skillStatTagLbl.TextXAlignment = Enum.TextXAlignment.Left
	skillStatTagLbl.TextColor3 = Palette.Text.Secondary
	skillStatTagLbl.Text = "DMG"
	skillStatTagLbl.ZIndex = 55
	skillStatTagLbl.Parent = skillPlateContent
	local skillMultLbl = Instance.new("TextLabel")
	skillMultLbl.Name = "SkillMultValue"
	skillMultLbl.LayoutOrder = 2
	skillMultLbl.AutomaticSize = Enum.AutomaticSize.Y
	skillMultLbl.Size = UDim2.new(1, 0, 0, 0)
	skillMultLbl.BackgroundTransparency = 1
	skillMultLbl.Font = UITheme.Fonts.Primary
	skillMultLbl.TextSize = UITheme.Typography.Scale.Price.Size
	skillMultLbl.TextXAlignment = Enum.TextXAlignment.Left
	skillMultLbl.TextColor3 = Palette.Accents.Gold.Light
	skillMultLbl.Text = "1.50x"
	skillMultLbl.TextTruncate = Enum.TextTruncate.AtEnd
	skillMultLbl.ZIndex = 55
	skillMultLbl.Parent = skillPlateContent
	GlassPrimitives.ApplyTextStroke(skillMultLbl, UITheme.StrokePresets.TextOutline.Thickness, UITheme.StrokePresets.TextOutline.Color)
	local skillMultGrad = Instance.new("UIGradient")
	skillMultGrad.Rotation = UITheme.Gradients.MetalGold.Rotation
	skillMultGrad.Color = UITheme.Gradients.MetalGold.Color
	skillMultGrad.Parent = skillMultLbl

	-- Visual Gear Slot Row (2 distinctive arcane-tinted slots below PassiveCard)
	local equippedGearRow = Instance.new("Frame")
	equippedGearRow.Name = "EquippedGearRow"
	equippedGearRow.Position = UDim2.fromOffset(0, 370)
	equippedGearRow.Size = UDim2.new(1, 0, 0, 58)
	equippedGearRow.BackgroundTransparency = 1
	equippedGearRow.ZIndex = 48
	equippedGearRow.Parent = statsBody

	-- Keep the gear row below the auto-height passive strip. AbsoluteSize is in
	-- scaled pixels, so convert with the gear row's own 58px design height.
	local function syncGearRowBelowPassive()
		local pxScale = equippedGearRow.AbsoluteSize.Y / 58
		if pxScale <= 0 then
			return
		end
		local passiveH = math.max(54, math.floor(codexStrip.Frame.AbsoluteSize.Y / pxScale + 0.5))
		equippedGearRow.Position = UDim2.fromOffset(0, 309 + passiveH + 6)
	end
	codexStrip.Frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncGearRowBelowPassive)
	task.defer(syncGearRowBelowPassive)

	-- Bottom-Right Action Dock (Evolve + Presets row, then primary Equip + Lock + Sell with hover-safe gaps)
	local actionGrid = Instance.new("Frame")
	actionGrid.Name = "StatsActionGrid"
	actionGrid.AnchorPoint = Vector2.new(0, 1)
	actionGrid.Position = UDim2.fromScale(0, 1)
	actionGrid.Size = UDim2.new(1, 0, 0, 112)
	actionGrid.BackgroundTransparency = 1
	actionGrid.ZIndex = 48
	actionGrid.Parent = statsBody
	local comparison = Instance.new("Frame")
	comparison.Name = "UnitComparison"
	comparison.AnchorPoint = actionGrid.AnchorPoint
	comparison.Position = actionGrid.Position
	comparison.Size = actionGrid.Size
	comparison.BackgroundTransparency = 1
	comparison.ZIndex = actionGrid.ZIndex
	comparison.Visible = false
	comparison.Parent = statsBody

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
		local potCol = getGradeVisual(unit.Potential)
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
			{ Text = if isEvoStage then "EVOLVED" else "BASE", Color = if isEvoStage then AnimeTheme.Colors.AccentViolet else AnimeTheme.Colors.TextDim },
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

		refresh(UIComponents.GetProfile())
	end

	local isFilterSortOpen = false
	local filterOptionBtns: { [number]: GlassPrimitives.GlassButtonHandle } = {}
	local sortOptionBtns: { [number]: GlassPrimitives.GlassButtonHandle } = {}

	local filterSortBackdrop = Instance.new("TextButton")
	filterSortBackdrop.Name = "FilterSortBackdropCatcher"
	filterSortBackdrop.Size = UDim2.fromScale(1, 1)
	filterSortBackdrop.BackgroundColor3 = Palette.Surfaces.Void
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
		BackgroundColor = Palette.Surfaces.Panel,
		BackgroundTransparency = 0.04,
		CornerRadius = UITheme.Radii.Row,
		StrokeColor = AnimeTheme.Colors.TextCyan,
		StrokeGradient = ColorSequence.new(Palette.Text.Cyan, Palette.Accents.Blue.Base),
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
	drawerHeaderLbl.Font = UITheme.Fonts.Primary
	drawerHeaderLbl.TextSize = UITheme.Typography.Scale.Caption.Size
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
		lbl.Font = UITheme.Fonts.Primary
		lbl.TextSize = UITheme.Typography.Scale.Micro.Size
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

	local filterChevron: TextLabel? = nil
	local sortChevron: TextLabel? = nil

	local function syncFilterSortUI()
		filterBtn.SetText(FILTER_LABELS[FILTER_ORDER[filterIdx]])
		sortBtn.SetText(SORT_LABELS[SORT_ORDER[sortIdx]])
		local rot = if isFilterSortOpen then -90 else 90
		if filterChevron then
			filterChevron.Rotation = rot
		end
		if sortChevron then
			sortChevron.Rotation = rot
		end

		if isFilterSortOpen or filterIdx ~= 1 then
			filterBtn.SetAccent(
				UITheme.TintedSurface(Palette.Accents.Cyan, 0.4),
				AnimeTheme.Colors.TextCyan,
				nil,
				1.6,
				0.08,
				UITheme.Effects.Bevel.Color,
				0.05
			)
		else
			filterBtn.SetAccent(
				Palette.Surfaces.Panel,
				Palette.Surfaces.Edge,
				nil,
				1.5,
				0.18,
				AnimeTheme.Colors.TextPrimary,
				0.06
			)
		end

		if isFilterSortOpen or sortIdx ~= 1 then
			sortBtn.SetAccent(
				UITheme.TintedSurface(Palette.Accents.Gold, 0.4),
				AnimeTheme.Colors.TextGold,
				nil,
				1.6,
				0.08,
				AnimeTheme.Colors.TextGold,
				0.05
			)
		else
			sortBtn.SetAccent(
				Palette.Surfaces.Panel,
				Palette.Surfaces.Edge,
				nil,
				1.5,
				0.18,
				AnimeTheme.Colors.TextPrimary,
				0.06
			)
		end

		for i, btn in ipairs(filterOptionBtns) do
			if i == filterIdx then
				btn.SetAccent(UITheme.TintedSurface(Palette.Accents.Cyan, 0.45), AnimeTheme.Colors.TextCyan, nil, 1.6, 0.05, Palette.Text.Primary, 0.04)
			else
				btn.SetAccent(Palette.Surfaces.Inset, Palette.Surfaces.Edge, nil, 1.1, 0.35, Palette.Text.Secondary, 0.08)
			end
		end

		for i, btn in ipairs(sortOptionBtns) do
			if i == sortIdx then
				btn.SetAccent(UITheme.TintedSurface(Palette.Accents.Gold, 0.5), AnimeTheme.Colors.TextGold, nil, 1.6, 0.05, AnimeTheme.Colors.TextGold, 0.04)
			else
				btn.SetAccent(Palette.Surfaces.Inset, Palette.Surfaces.Edge, nil, 1.1, 0.35, Palette.Text.Secondary, 0.08)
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
		TextSize = UITheme.Typography.Scale.Caption.Size,
		FillColor = Palette.Surfaces.CardHover,
		BackgroundTransparency = 1,
		CornerRadius = UITheme.Radii.Chip,
		StrokeThickness = 0,
		StrokeTransparency = 1,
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
			TextSize = UITheme.Typography.Scale.Caption.Size,
			CornerRadius = UITheme.Radii.Chip,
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
			TextSize = UITheme.Typography.Scale.Caption.Size,
			CornerRadius = UITheme.Radii.Chip,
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

	filterBtn = GlassPrimitives.CreateAngledButton({
		Parent = unitsControlsRow,
		Name = "UnitFilterBtn",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(0.5, -7, 1, 0),
		Text = FILTER_LABELS[FILTER_ORDER[filterIdx]],
		TextSize = UITheme.Typography.Scale.Caption.Size,
		FillGradient = UITheme.Gradients.MetalDark.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 47,
		OnClick = function()
			playSFX("Button")
			if setFilterSortOpen then
				setFilterSortOpen(not isFilterSortOpen)
			end
		end,
	})
	sortBtn = GlassPrimitives.CreateAngledButton({
		Parent = unitsControlsRow,
		Name = "UnitSortBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.5, -7, 1, 0),
		Text = SORT_LABELS[SORT_ORDER[sortIdx]],
		TextSize = UITheme.Typography.Scale.Caption.Size,
		FillGradient = UITheme.Gradients.MetalDark.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 47,
		OnClick = function()
			playSFX("Button")
			if setFilterSortOpen then
				setFilterSortOpen(not isFilterSortOpen)
			end
		end,
	})
	local function addDropdownChevron(btnRoot: GuiObject): TextLabel
		local chev = Instance.new("TextLabel")
		chev.Name = "DropdownChevron"
		chev.AnchorPoint = Vector2.new(1, 0.5)
		chev.Position = UDim2.new(1, -12, 0.5, 0)
		chev.Size = UDim2.fromOffset(14, 14)
		chev.BackgroundTransparency = 1
		chev.Font = UITheme.Fonts.Primary
		chev.TextSize = 14
		chev.TextColor3 = Palette.Text.Secondary
		chev.TextStrokeTransparency = 1
		chev.Text = "›"
		chev.Rotation = 90
		chev.ZIndex = 49
		chev.Parent = btnRoot
		return chev
	end
	filterChevron = addDropdownChevron(filterBtn.Button)
	sortChevron = addDropdownChevron(sortBtn.Button)
	syncFilterSortUI()

	GlassPrimitives.CreateGlassButton({
		Parent = gearControlsRow,
		Name = "GearBackToUnitsBtn",
		LayoutOrder = 0,
		Size = UDim2.new(0.20, -4, 1, 0),
		Text = "‹ Units",
		TextSize = UITheme.Typography.Scale.Micro.Size,
		FillColor = Palette.Surfaces.Card,
		BackgroundTransparency = 0.22,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = Palette.Surfaces.Edge,
		StrokeThickness = 1,
		StrokeTransparency = 0.4,
		TextColor = Palette.Text.Primary,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Units")
		end,
	})

	for idx, mode in ipairs({ "All", "Weapon", "Necklace", "Relic" } :: { EquipFilterMode }) do
		gearFilterButtons[mode] = GlassPrimitives.CreateGlassButton({
			Parent = gearControlsRow,
			Name = "GearFilter_" .. mode,
			LayoutOrder = idx,
			Size = UDim2.new(0.20, -4, 1, 0),
			Text = mode,
			TextSize = UITheme.Typography.Scale.Micro.Size,
			FillColor = Palette.Surfaces.Inset,
			BackgroundTransparency = 0.30,
			CornerRadius = UITheme.Radii.Chip,
			StrokeColor = Palette.Surfaces.Edge,
			StrokeThickness = 1,
			StrokeTransparency = 0.55,
			TextColor = Palette.Text.Secondary,
			ZIndex = 48,
			OnClick = function()
				playSFX("Button")
				equipFilter = mode
				refresh(UIComponents.GetProfile())
			end,
		})
	end

	-- Left Footer Buttons (Spacious 94px footer with 42px Equip Best / Unequip All, hover-only UIStroke)
	GlassPrimitives.CreateAngledButton({
		Parent = unitsFooter,
		Name = "CapInfoPlusBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -74, 0, 1),
		Size = UDim2.fromOffset(UITheme.Metrics.IconButton, UITheme.Metrics.IconButton),
		Text = "",
		FillGradient = UITheme.Gradients.MetalDark.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		IsPrimaryCTA = false,
		-- TODO_ICON: UnitBagExpand
		IconKey = "Profile_UnitBag",
		IconSize = 20,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			UIComponents.ShowToast("Expand Unit Bag (+250 max) via Summons Achievements, or unlock +1 Squad Slot in the Store.", "Info")
		end,
	})

	GlassPrimitives.CreateAngledButton({
		Parent = unitsFooter,
		Name = "BulkSalvageBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 2),
		Size = UDim2.fromOffset(66, 34),
		Text = "Sell",
		TextSize = UITheme.Typography.Scale.Caption.Size,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		TextColor = UITheme.Palette.Text.Primary,
		IsPrimaryCTA = false,
		ZIndex = 48,
		OnClick = function()
			playSFX("Button")
			openSellUnitsPopup(nil)
		end,
	})

	local equipBestBtn = GlassPrimitives.CreateAngledButton({
		Parent = unitsFooter,
		Name = "EquipBestBtn",
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(0.5, -8, 0, 42),
		Text = "Equip Best",
		TextSize = UITheme.Typography.Scale.Body.Size,
		IsPrimaryCTA = true,
		ShowHalftone = true,
		AccentRuleColor = UITheme.Palette.Accents.Gold.Base,
		ZIndex = 48,
		OnClick = function()
			invokeInventory({ Action = "EquipBestUnits" })
		end,
	})
	GlassPrimitives.AttachTooltip(equipBestBtn.Button, "Auto-equip your highest power units to Active Squad.")

	local unequipAllBtn = GlassPrimitives.CreateAngledButton({
		Parent = unitsFooter,
		Name = "UnequipAllBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 50),
		Size = UDim2.new(0.5, -8, 0, 42),
		Text = "Unequip All",
		TextSize = UITheme.Typography.Scale.Body.Size,
		FillGradient = UITheme.Gradients.ButtonRed.Color,
		StrokeColor = UITheme.StrokePresets.CardOutline.Color,
		StrokeThickness = UITheme.StrokePresets.CardOutline.Thickness,
		TextColor = UITheme.Palette.Text.Primary,
		IsPrimaryCTA = false,
		ZIndex = 48,
		OnClick = function()
			invokeInventory({ Action = "UnequipAllUnits" })
		end,
	})
	GlassPrimitives.AttachTooltip(unequipAllBtn.Button, "Remove all units from Active Squad slots.")

	-- Gear Embedded Inspector Buttons (guaranteed 8px gaps between all 3 buttons)
	local gearEquipBtn = GlassPrimitives.CreateAngledButton({
		Parent = gearInspector.Frame,
		Name = "GearEquipBtn",
		Position = UDim2.fromOffset(10, 92),
		Size = UDim2.new(0.44, -14, 0, 32),
		Text = "Equip to Unit",
		TextSize = UITheme.Typography.Scale.Caption.Size,
		IsPrimaryCTA = false,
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

	local gearLockBtn = GlassPrimitives.CreateAngledButton({
		Parent = gearInspector.Frame,
		Name = "GearLockBtn",
		Position = UDim2.new(0.44, 4, 0, 92),
		Size = UDim2.new(0.24, -8, 0, 32),
		Text = "Lock",
		TextSize = UITheme.Typography.Scale.Caption.Size,
		IsPrimaryCTA = false,
		ZIndex = 49,
		OnClick = function()
			if selectedEquipGUID then
				invokeInventory({ Action = "ToggleLockEquip", EquipGUID = selectedEquipGUID })
			end
		end,
	})

	local gearSalvageBtn = GlassPrimitives.CreateAngledButton({
		Parent = gearInspector.Frame,
		Name = "GearSalvageBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 92),
		Size = UDim2.new(0.32, -14, 0, 32),
		Text = "Salvage",
		TextSize = UITheme.Typography.Scale.Micro.Size,
		FillGradient = UITheme.Gradients.ButtonRed.Color,
		StrokeColor = UITheme.StrokePresets.CardOutline.Color,
		StrokeThickness = UITheme.StrokePresets.CardOutline.Thickness,
		TextColor = UITheme.Palette.Text.Primary,
		IsPrimaryCTA = false,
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

	-- Visual Gear Slot Cards (Weapon, Necklace, Relic — 3 equal chamfered buttons)
	local gearRowLayout = Instance.new("UIListLayout")
	gearRowLayout.FillDirection = Enum.FillDirection.Horizontal
	gearRowLayout.Padding = UDim.new(0, 6)
	gearRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gearRowLayout.Parent = equippedGearRow

	local weaponSlotBtn = GlassPrimitives.CreateAngledButton({
		Parent = equippedGearRow,
		Name = "GearBtn_Weapon",
		LayoutOrder = 1,
		Size = UDim2.new(1 / 3, -4, 1, 0),
		Text = "Weapon +",
		TextSize = UITheme.Typography.Scale.Micro.Size,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		IsPrimaryCTA = false,
		-- TODO_ICON: IconWeaponSlotStarRail
		IconKey = "Equip_Weapon",
		IconSize = 22,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Gear", "Weapon")
		end,
	})

	local necklaceSlotBtn = GlassPrimitives.CreateAngledButton({
		Parent = equippedGearRow,
		Name = "GearBtn_Necklace",
		LayoutOrder = 2,
		Size = UDim2.new(1 / 3, -4, 1, 0),
		Text = "Necklace +",
		TextSize = UITheme.Typography.Scale.Micro.Size,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		IsPrimaryCTA = false,
		-- TODO_ICON: IconNecklaceSlotStarRail
		IconKey = "Equip_Necklace",
		IconSize = 22,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Gear", "Necklace")
		end,
	})

	local relicSlotBtn = GlassPrimitives.CreateAngledButton({
		Parent = equippedGearRow,
		Name = "GearBtn_Relic",
		LayoutOrder = 3,
		Size = UDim2.new(1 / 3, -4, 1, 0),
		Text = "Relic +",
		TextSize = UITheme.Typography.Scale.Micro.Size,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		BackgroundTransparency = 0,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		IsPrimaryCTA = false,
		-- TODO_ICON: IconRelicSlotStarRail
		IconKey = "Item_HakiCrystal",
		IconSize = 22,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			setSubModeInternal("Gear", "Relic")
		end,
	})

	GlassPrimitives.CreateAngledButton({
		Parent = actionGrid,
		Name = "SquadPresetsBtn",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 38),
		Text = "Presets",
		TextSize = UITheme.Typography.Scale.Body.Size,
		TextColor = UITheme.Palette.Text.Primary,
		IsPrimaryCTA = false,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 49,
		OnClick = function()
			playSFX("Button")
			openPresetsPopup()
		end,
	})

	local equipToggleBtn = GlassPrimitives.CreateAngledButton({
		Parent = actionGrid,
		Name = "UnitEquipToggleBtn",
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, -112, 0, UITheme.Metrics.ButtonHeightLarge),
		Text = "Equip",
		TextSize = UITheme.Typography.Scale.Price.Size,
		IsPrimaryCTA = true,
		ShowHalftone = true,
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

	local lockUnitBtn = GlassPrimitives.CreateAngledButton({
		Parent = actionGrid,
		Name = "UnitLockBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 54),
		Size = UDim2.fromOffset(UITheme.Metrics.ButtonHeightLarge, UITheme.Metrics.ButtonHeightLarge),
		Text = "",
		-- TODO_ICON: IconLockStarRail
		IconKey = "Icon_LockClosed",
		IconSize = 19,
		IsPrimaryCTA = false,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 49,
		OnClick = function()
			local g = UIComponents.GetSelectedUnitGUID()
			if g then
				invokeInventory({ Action = "ToggleLockUnit", UnitGUID = g })
			end
		end,
	})
	GlassPrimitives.AttachTooltip(lockUnitBtn.Button, "Lock / Unlock unit to prevent accidental selling.")

	local sellUnitBtn = GlassPrimitives.CreateAngledButton({
		Parent = actionGrid,
		Name = "UnitSellBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 54),
		Size = UDim2.fromOffset(UITheme.Metrics.ButtonHeightLarge, UITheme.Metrics.ButtonHeightLarge),
		Text = "",
		-- TODO_ICON: IconSellStarRail
		IconKey = "Coin",
		IconSize = 20,
		TextSize = UITheme.Typography.Scale.Price.Size,
		TextColor = UITheme.Palette.Text.Gold,
		IsPrimaryCTA = false,
		FillGradient = UITheme.Gradients.ButtonSlate.Color,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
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
		overlay.BackgroundColor3 = Palette.Surfaces.Void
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
			CornerRadius = UITheme.Radii.Card,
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
		titleLbl.Font = UITheme.Fonts.Primary
		titleLbl.TextSize = UITheme.Typography.Scale.Price.Size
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
			CornerRadius = UITheme.Radii.Chip,
			StrokeThickness = 0,
			StrokeTransparency = 1,
			ZIndex = 94,
		})

		local infoLbl = Instance.new("TextLabel")
		infoLbl.Position = UDim2.fromOffset(12, 0)
		infoLbl.Size = UDim2.new(0.58, 0, 1, 0)
		infoLbl.BackgroundTransparency = 1
		infoLbl.Font = UITheme.Fonts.Secondary
		infoLbl.TextSize = UITheme.Typography.Scale.Caption.Size
		infoLbl.TextXAlignment = Enum.TextXAlignment.Left
		infoLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		infoLbl.Text = "Click spare unlocked units to sell"
		infoLbl.ZIndex = 95
		infoLbl.Parent = topBar.Frame

		local previewLbl = Instance.new("TextLabel")
		previewLbl.Position = UDim2.new(0, 18, 1, -90)
		previewLbl.Size = UDim2.new(1, -36, 0, 22)
		previewLbl.BackgroundTransparency = 1
		previewLbl.Font = UITheme.Fonts.Primary
		previewLbl.TextSize = UITheme.Typography.Scale.Caption.Size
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
			CornerRadius = UITheme.Radii.Row,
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
			fc.CornerRadius = UITheme.Radii.Chip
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
			coinLbl.Font = UITheme.Fonts.Secondary
			coinLbl.TextSize = UITheme.Typography.Scale.Micro.Size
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
			fName.Font = UITheme.Fonts.Primary
			fName.TextSize = UITheme.Typography.Scale.Micro.Size
			fName.TextColor3 = AnimeTheme.Colors.TextPrimary
			fName.Text = if fDef then fDef.Name else fUnit.UnitId
			fName.TextTruncate = Enum.TextTruncate.AtEnd
			fName.ZIndex = 98
			fName.Parent = fBtn
			GlassPrimitives.ApplyTextConstraint(fName, 12, 14)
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
			TextSize = UITheme.Typography.Scale.Micro.Size,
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
			TextSize = UITheme.Typography.Scale.Body.Size,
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

	local function openPassiveDetailPopup()
		if activePassivePopup and activePassivePopup.Parent then
			activePassivePopup:Destroy()
			activePassivePopup = nil
		end

		local def = currentPassiveDef
		if not def then
			return
		end

		local meta = def :: {
			Passive: { Name: string?, Description: string?, Trigger: string? }?,
			Role: string?,
			AttackRangeType: string?,
			AttackRangeStuds: number?,
			TargetPriority: string?,
		}
		local pName = if meta.Passive and type(meta.Passive.Name) == "string" and meta.Passive.Name ~= ""
			then meta.Passive.Name
			else (def.PassiveName or "Passive")
		local pDesc = if meta.Passive and type(meta.Passive.Description) == "string" and meta.Passive.Description ~= ""
			then meta.Passive.Description
			else formatPassiveBonusText(def)

		local overlay = Instance.new("TextButton")
		overlay.Name = "PassiveDetailPopupOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Palette.Surfaces.Void
		overlay.BackgroundTransparency = 0.42
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.ZIndex = 90
		overlay.Parent = UIComponents.GetPopupLayer()
		activePassivePopup = overlay

		local function closePopup()
			if overlay.Parent then
				overlay:Destroy()
			end
			if activePassivePopup == overlay then
				activePassivePopup = nil
			end
		end
		overlay.Activated:Connect(closePopup)

		local cardPanel = GlassPrimitives.CreateGlassPanel(overlay, {
			Name = "PassiveDetailCard",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(440, 0),
			BackgroundColor = Palette.Surfaces.Panel,
			BackgroundTransparency = 0.06,
			CornerRadius = UITheme.Radii.Card,
			StrokeColor = Palette.Accents.Gold.Base,
			StrokeThickness = 2.0,
			ZIndex = 92,
		})
		cardPanel.Frame.AutomaticSize = Enum.AutomaticSize.Y

		local closeBtn = UIComponents.CreateCloseButton(cardPanel.Frame, closePopup)
		closeBtn.ZIndex = 98

		local contentFrame = Instance.new("Frame")
		contentFrame.Name = "PassiveDetailContent"
		contentFrame.Size = UDim2.new(1, 0, 0, 0)
		contentFrame.AutomaticSize = Enum.AutomaticSize.Y
		contentFrame.BackgroundTransparency = 1
		contentFrame.ZIndex = 93
		contentFrame.Parent = cardPanel.Frame

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 18)
		pad.PaddingBottom = UDim.new(0, 18)
		pad.PaddingLeft = UDim.new(0, 18)
		pad.PaddingRight = UDim.new(0, 18)
		pad.Parent = contentFrame

		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Vertical
		list.Padding = UDim.new(0, 12)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = contentFrame

		-- Header Row
		local headerRow = Instance.new("Frame")
		headerRow.LayoutOrder = 1
		headerRow.Size = UDim2.new(1, -40, 0, 42)
		headerRow.BackgroundTransparency = 1
		headerRow.ZIndex = 94
		headerRow.Parent = contentFrame

		local badge = GlassPrimitives.CreateGlassPanel(headerRow, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(38, 38),
			BackgroundColor = UITheme.TintedSurface(Palette.Accents.Gold, 0.4),
			BackgroundTransparency = 0.1,
			CornerRadius = UITheme.Radii.Chip,
			StrokeColor = AnimeTheme.Colors.TextGold,
			StrokeThickness = 1.2,
			StrokeTransparency = 0.25,
			ZIndex = 95,
		})
		AnimeIcons.CreateImage(badge.Frame, "Skill", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(22, 22),
			Tint = AnimeTheme.Colors.TextGold,
			DropShadow = false,
			ZIndex = 96,
		})

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(48, 0)
		titleLbl.Size = UDim2.new(1, -48, 0, 24)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UITheme.Typography.Scale.H2.Font
		titleLbl.TextSize = UITheme.Typography.Scale.H2.Size
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = Palette.Accents.Gold.Light
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.Text = pName
		titleLbl.ZIndex = 95
		titleLbl.Parent = headerRow

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(48, 23)
		subLbl.Size = UDim2.new(1, -48, 0, 18)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = UITheme.Typography.Scale.Caption.Font
		subLbl.TextSize = UITheme.Typography.Scale.Caption.Size
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextColor3 = Palette.Text.Secondary
		subLbl.Text = string.format("%s · %s", def.Name, def.Series)
		subLbl.ZIndex = 95
		subLbl.Parent = headerRow

		-- Metadata Chips Row
		local chipsRow = Instance.new("Frame")
		chipsRow.LayoutOrder = 2
		chipsRow.Size = UDim2.new(1, 0, 0, 0)
		chipsRow.AutomaticSize = Enum.AutomaticSize.Y
		chipsRow.BackgroundTransparency = 1
		chipsRow.ZIndex = 94
		chipsRow.Parent = contentFrame

		local chipsLayout = Instance.new("UIListLayout")
		chipsLayout.FillDirection = Enum.FillDirection.Horizontal
		chipsLayout.Wraps = true
		chipsLayout.Padding = UDim.new(0, 6)
		chipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
		chipsLayout.Parent = chipsRow

		local function addChip(order: number, labelText: string, accentColor: Color3)
			local chip = Instance.new("Frame")
			chip.LayoutOrder = order
			chip.AutomaticSize = Enum.AutomaticSize.X
			chip.Size = UDim2.fromOffset(0, 22)
			chip.BackgroundColor3 = Palette.Surfaces.InsetDeep
			chip.BorderSizePixel = 0
			chip.ZIndex = 95
			chip.Parent = chipsRow
			AnimeTheme.AddCorner(chip, UITheme.Radii.Chip)
			local st = Instance.new("UIStroke")
			st.Color = accentColor
			st.Thickness = 1
			st.Transparency = 0.45
			st.Parent = chip
			local cp = Instance.new("UIPadding")
			cp.PaddingLeft = UDim.new(0, 8)
			cp.PaddingRight = UDim.new(0, 8)
			cp.Parent = chip
			local cl = Instance.new("TextLabel")
			cl.AutomaticSize = Enum.AutomaticSize.X
			cl.Size = UDim2.fromScale(0, 1)
			cl.BackgroundTransparency = 1
			cl.Font = UITheme.Typography.Scale.Micro.Font
			cl.TextSize = UITheme.Typography.Scale.Micro.Size
			cl.TextColor3 = accentColor
			cl.Text = labelText
			cl.ZIndex = 96
			cl.Parent = chip
		end

		if type(meta.Role) == "string" and meta.Role ~= "" then
			addChip(1, meta.Role, Palette.Accents.Gold.Base)
		end
		if type(meta.AttackRangeType) == "string" and meta.AttackRangeType ~= "" then
			local studsText = if type(meta.AttackRangeStuds) == "number"
				then string.format("%s · %.0f studs", meta.AttackRangeType, meta.AttackRangeStuds)
				else meta.AttackRangeType
			addChip(2, studsText, Palette.Accents.Cyan.Base)
		end
		if type(meta.TargetPriority) == "string" and meta.TargetPriority ~= "" then
			addChip(3, "Target: " .. meta.TargetPriority, Palette.Accents.Purple.Light)
		end
		if meta.Passive and type(meta.Passive.Trigger) == "string" and meta.Passive.Trigger ~= "" then
			addChip(4, "Trigger: " .. meta.Passive.Trigger, Palette.Accents.Green.Base)
		end

		-- Description Inset Card
		local descPanel = GlassPrimitives.CreateGlassPanel(contentFrame, {
			Name = "PassiveDescriptionBox",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundColor = Palette.Surfaces.Inset,
			BackgroundGradient = UITheme.Gradients.Inset.Color,
			BackgroundTransparency = 0,
			CornerRadius = UITheme.Radii.Row,
			StrokeColor = UITheme.StrokePresets.Inset.Color,
			StrokeThickness = UITheme.StrokePresets.Inset.Thickness,
			StrokeTransparency = UITheme.StrokePresets.Inset.Transparency,
			ShowGlow = false,
			ZIndex = 94,
		})
		descPanel.Frame.LayoutOrder = 3
		descPanel.Frame.AutomaticSize = Enum.AutomaticSize.Y
		local descPad = Instance.new("UIPadding")
		descPad.PaddingTop = UDim.new(0, 12)
		descPad.PaddingBottom = UDim.new(0, 12)
		descPad.PaddingLeft = UDim.new(0, 14)
		descPad.PaddingRight = UDim.new(0, 14)
		descPad.Parent = descPanel.Frame

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, 0, 0, 0)
		descLbl.AutomaticSize = Enum.AutomaticSize.Y
		descLbl.BackgroundTransparency = 1
		descLbl.Font = UITheme.Typography.Scale.Body.Font
		descLbl.TextSize = UITheme.Typography.Scale.Body.Size
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.TextWrapped = true
		descLbl.TextColor3 = Palette.Text.Primary
		descLbl.Text = pDesc
		descLbl.ZIndex = 95
		descLbl.Parent = descPanel.Frame
	end

	passiveHitBtn.Activated:Connect(function()
		playSFX("Button")
		openPassiveDetailPopup()
	end)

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
		overlay.BackgroundColor3 = Palette.Surfaces.Void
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
			Size = UDim2.fromOffset(500, 396),
			BackgroundColor = Palette.Surfaces.Glass,
			BackgroundTransparency = 0.16,
			CornerRadius = UITheme.Radii.Panel,
			StrokeColor = UITheme.StrokePresets.Hairline.Color,
			StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
			StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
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
		titleLbl.Font = UITheme.Fonts.Primary
		titleLbl.TextSize = UITheme.Typography.Scale.H3.Size
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = Palette.Text.Primary
		titleLbl.TextStrokeTransparency = 1
		titleLbl.Text = "SQUAD PRESETS (1–5)"
		titleLbl.ZIndex = 95
		titleLbl.Parent = cardPanel.Frame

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
				BackgroundColor = Palette.Surfaces.Inset,
				BackgroundTransparency = 0.25,
				CornerRadius = UITheme.Radii.Row,
				StrokeColor = if preset then Palette.Accents.Gold.Base else UITheme.StrokePresets.Hairline.Color,
				StrokeThickness = 1,
				StrokeTransparency = if preset then 0.35 else 0.55,
				ZIndex = 94,
			})

			local slotLbl = Instance.new("TextLabel")
			slotLbl.Position = UDim2.fromOffset(12, 8)
			slotLbl.Size = UDim2.new(1, -184, 0, 20)
			slotLbl.BackgroundTransparency = 1
			slotLbl.Font = UITheme.Fonts.Primary
			slotLbl.TextSize = UITheme.Typography.Scale.Caption.Size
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
			detailLbl.Font = UITheme.Fonts.Secondary
			detailLbl.TextSize = UITheme.Typography.Scale.Micro.Size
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
				TextSize = UITheme.Typography.Scale.Caption.Size,
				Preset = "Gold",
				CornerRadius = UITheme.Radii.Button,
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
				TextSize = UITheme.Typography.Scale.Caption.Size,
				FillColor = Palette.Surfaces.Card,
				BackgroundTransparency = 0.2,
				CornerRadius = UITheme.Radii.Button,
				StrokeColor = UITheme.StrokePresets.Hairline.Color,
				StrokeThickness = 1,
				StrokeTransparency = 0.35,
				TextColor = Palette.Text.Primary,
				IsPrimaryCTA = false,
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
	-- GUID of the unit currently rendered in the stats body; drives the slide-in
	-- reveal whenever the selection changes (bible §4.7 PanelFade motion).
	local lastShownUnitGUID: string? = nil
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
			-- Empty state: stop every panel effect before parking the body.
			if attachedEffectKey ~= nil then
				clearAllEffectCleanups()
				attachedEffectKey = nil
			end
			lastShownUnitGUID = nil
			statsBody.Visible = false
			statsEmptyLabel.Visible = true
			codexStrip.Frame.Visible = false
			return
		end

		statsBody.Visible = true
		if pickFor then
			UnitView.comparison(comparison, pickFor, unit)
		end
		statsEmptyLabel.Visible = false
		codexStrip.Frame.Visible = true

		-- Smooth unit-switch reveal (bible §4.7): nudge the body right, then tween
		-- it home with the shared PanelFade timing so a new selection slides in.
		if unit.GUID ~= lastShownUnitGUID then
			lastShownUnitGUID = unit.GUID
			statsBody.Position = UDim2.fromOffset(10, 0)
			TweenService:Create(statsBody, TweenInfo.new(UITheme.Effects.Motion.PanelFade, UITheme.Effects.Motion.EasingStyle, UITheme.Effects.Motion.EasingDirection), { Position = UDim2.fromOffset(0, 0) }):Play()
		end

		local def = GameConfig.Units[unit.UnitId]
		local rarity = if def then def.Rarity else "Common"
		local rPal = GlassPrimitives.GetRarityColors(rarity)
		local seriesCfg = if def then (GameConfig.SeriesInfo :: { [string]: any })[def.Series] else nil

		local isMythicOrCraft = (rarity == "Mythical" or rarity == "Craft")
		local isSecret = (rarity == "Secret")
		-- Rarity wash cross-fades instead of snapping (bible §4.7 Select timing);
		-- Secret keeps the stronger red tint, everything else a subtler veil.
		local targetWashColor = if isSecret then UITheme.TintedSurface(Palette.Accents.Red, 0.45) else rPal.Main
		local targetWashTrans = if isSecret then 0.50 else 0.84
		TweenService:Create(rarityTopWash, TweenInfo.new(UITheme.Effects.Motion.Select, UITheme.Effects.Motion.EasingStyle, UITheme.Effects.Motion.EasingDirection), { BackgroundColor3 = targetWashColor, BackgroundTransparency = targetWashTrans }):Play()
		-- Living effects (Bible §4.7): re-attach only when the selected unit/rarity
		-- changed, so a periodic profile-sync refresh keeps gradient phase instead
		-- of rebuilding every UIGradient from 0.
		unitNameLbl.Text = if def then def.Name else unit.UnitId
		GlassPrimitives.ApplyTextStroke(unitNameLbl, 3.0, UITheme.StrokePresets.TextOutline.Color)
		local effectKey = unit.GUID .. "|" .. unit.UnitId .. "|" .. rarity
		local rarityAccent = Palette.AccentByRarity[rarity] or Palette.AccentByRarity.Common
		if attachedEffectKey ~= effectKey then
			clearAllEffectCleanups()
			-- Stat numbers and the rarity pill stay sharp and static (bible §1.3:
			-- accent belongs on values and rarity names, never as flowing noise).
			for _, tile in ipairs({ dmgTile, hpTile, spdTile }) do
				tile.ValueLabel.TextColor3 = tile.Accent.Base
			end
			estDpsValueLbl.TextColor3 = Palette.Accents.Gold.Base
			critValueLbl.TextColor3 = Palette.Accents.Magenta.Base
			rarBadgeLbl.TextColor3 = rarityAccent.Light
			-- Header name: flowing gradient ONLY for Mythical/Craft/Secret; every
			-- other rarity gets the static bible §4.8 rarity name gradient over
			-- crisp Text.Primary glyphs. Swap out any leftover gradient first.
			for _, child in ipairs(unitNameLbl:GetChildren()) do
				if child:IsA("UIGradient") and (child.Name == "LivingFlowingTextGrad" or child.Name == "StaticRarityNameGrad") then
					child:Destroy()
				end
			end
			if isMythicOrCraft or isSecret then
				-- UIGradient on a TextLabel multiplies TextColor3: once the flowing
				-- gradient is attached the helper owns the label color (white), so the
				-- rarity tint is applied only at (re-)attach time.
				unitNameLbl.TextColor3 = rarityAccent.Base
				table.insert(effectCleanups, LivingUIMotion.AttachFlowingTextGradient(unitNameLbl, rarityTextSequence(rarity)))
			else
				local nameGradSpec = UITheme.RarityNameGradient(rarity)
				local staticNameGrad = Instance.new("UIGradient")
				staticNameGrad.Name = "StaticRarityNameGrad"
				staticNameGrad.Rotation = nameGradSpec.Rotation
				staticNameGrad.Color = nameGradSpec.Color
				staticNameGrad.Parent = unitNameLbl
				unitNameLbl.TextColor3 = Palette.Text.Primary
			end
			-- Soft two-tone aura behind the header text + floating rarity embers.
			table.insert(effectCleanups, LivingUIMotion.AttachSubtleAura(headerAuraLayer, rarityAccent.Base, rarityAccent.Light, 12))
			table.insert(effectCleanups, LivingUIMotion.AttachRarityEmbers(headerEmberLayer, { rarityAccent.Base, rarityAccent.Light, Palette.Text.Primary }, 7))
			attachedEffectKey = effectKey
		end

		rarBadgeLbl.Text = string.upper(rarity)
		-- Static crisp pill text (bible §1.3): rarity accent light on a dark tag.
		rarBadgeLbl.TextColor3 = rarityAccent.Light
		-- Star Rail glass tag backing (bible §1.1): deep inset well instead of a
		-- washed-out rarity fill so the EPIC pill reads as crisp glass.
		rarBadgePanel.Frame.BackgroundColor3 = Palette.Surfaces.InsetDeep
		rarBadgePanel.Frame.BackgroundTransparency = 0.15
		rarBadgePanel.Stroke.Enabled = true
		rarBadgePanel.Stroke.Thickness = if isSecret then 2.0 else 1.5
		rarBadgePanel.Stroke.Transparency = 0
		for _, ch in ipairs(rarBadgePanel.Stroke:GetChildren()) do
			if ch:IsA("UIGradient") then
				ch:Destroy()
			end
		end
		if isMythicOrCraft then
			rarBadgePanel.Stroke.Color = UITheme.Effects.Bevel.Color
			local rbGrad = Instance.new("UIGradient")
			rbGrad.Name = "RarityBadgeRainbow"
			rbGrad.Rotation = 45
			rbGrad.Parent = rarBadgePanel.Stroke
			LivingUIMotion.AttachMythicRainbow(rbGrad, 54, 115)
		else
			rarBadgePanel.SetBorderColor(rPal.Main)
		end

		local potRank = tostring(unit.Potential)
		local potCol, potFill = getGradeVisual(potRank)
		local isHighPot = (potRank == "S" or potRank == "A")
		potBadgeLbl.Text = potRank
		potBadgeLbl.TextColor3 = Palette.Text.Primary
		potTextGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, potCol:Lerp(UITheme.Effects.Bevel.Color, 0.35)),
			ColorSequenceKeypoint.new(0.55, potCol),
			ColorSequenceKeypoint.new(1.0, potCol),
		})
		local potTextStroke = potBadgeLbl:FindFirstChildOfClass("UIStroke")
		if potTextStroke then
			potTextStroke.Color = potCol:Lerp(Palette.Surfaces.Outline, 0.78)
		end
		potBadgePanel.Frame.BackgroundColor3 = potFill
		potBadgePanel.Frame.BackgroundTransparency = if isHighPot then 0.14 else 0.24
		potBadgePanel.Stroke.Thickness = if potRank == "S" then 2.0 elseif potRank == "A" then 1.8 else 1.5
		potBadgePanel.Stroke.Transparency = if isHighPot then 0.04 else 0.14
		if isHighPot then
			potBadgePanel.SetBorderGradient(ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, potCol),
				ColorSequenceKeypoint.new(0.5, UITheme.Effects.Bevel.Color),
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
		stageBadgePanel.Frame.Visible = isEvoStage
		stageBadgeLbl.Text = "EVOLVED"
		stageBadgeLbl.TextColor3 = Palette.Accents.Purple.Light

		currentPassiveDef = def
		passiveTitleLbl.Text = if def then def.PassiveName else "Passive"
		passiveBonusLbl.Text = formatPassiveBonusText(def)

		local soulLv = math.max(1, profile.SoulTowerLevel or 1)
		local maxSoulLv = GameConfig.ServerLimits.MaxSoulTowerLevel or 60
		local reqSoulLv = if def and def.IsEvolvedForm then 45 else 30
		soulLeftLbl.Text = string.format("Lv.%d/%d", soulLv, maxSoulLv)
		soulProgBar.SetProgress(math.clamp(soulLv / math.max(1, maxSoulLv), 0, 1))

		if def and def.EvolvesTo then
			soulRightLbl.Visible = true
			if unit.Potential == "S" and soulLv >= reqSoulLv then
				soulRightLbl.Text = "EVO READY"
				soulRightLbl.TextColor3 = AnimeTheme.Colors.TextGreen
			else
				soulRightLbl.Text = string.format("S · Lv.%d", reqSoulLv)
				soulRightLbl.TextColor3 = AnimeTheme.Colors.TextGold
			end
		elseif soulLv >= maxSoulLv then
			soulRightLbl.Visible = true
			soulRightLbl.Text = "MAX"
			soulRightLbl.TextColor3 = AnimeTheme.Colors.TextCyan
		else
			soulRightLbl.Visible = false
		end

		local stats = StatCalculator.CalculateUnitFinalStats(unit, profile)
		dmgTile.SetStat(AnimeTheme.FormatCompact(stats.Damage), unit.StatRanks.Damage)
		hpTile.SetStat(AnimeTheme.FormatCompact(stats.MaxHP), unit.StatRanks.HP)
		spdTile.SetStat(string.format("%.1f", stats.Speed), unit.StatRanks.Speed)

		local estDps = computeEstDPS(stats)
		estDpsValueLbl.Text = AnimeTheme.FormatCompact(estDps)
		critValueLbl.Text = string.format("%d%% · %.2fx", math.floor(stats.CritRate * 100 + 0.5), stats.CritDamage)
		if def then
			skillValueLbl.Text = def.SkillName
			skillTargetLbl.Text = string.upper(tostring(def.SkillTarget or "Single"))
			local mult = def.SkillMultiplier or 0
			local heal = def.SkillHealPercent or 0
			local stun = def.SkillStunSec or 0
			if mult > 0 then
				skillStatTagLbl.Text = "DMG"
				skillMultLbl.Text = string.format("%.2fx", mult)
				if skillAccentBar then
					skillAccentBar.BackgroundColor3 = Palette.Accents.Gold.Base
				end
			elseif heal > 0 then
				skillStatTagLbl.Text = "HEAL"
				skillMultLbl.Text = string.format("%.0f%%", heal)
				if skillAccentBar then
					skillAccentBar.BackgroundColor3 = Palette.Accents.Green.Base
				end
			elseif stun > 0 then
				skillStatTagLbl.Text = "CC"
				skillMultLbl.Text = string.format("%.1fs", stun)
				if skillAccentBar then
					skillAccentBar.BackgroundColor3 = Palette.Accents.Cyan.Base
				end
			else
				skillStatTagLbl.Text = "DMG"
				skillMultLbl.Text = "--"
				if skillAccentBar then
					skillAccentBar.BackgroundColor3 = Palette.Accents.Gold.Base
				end
			end
		else
			skillValueLbl.Text = "--"
			skillTargetLbl.Text = ""
			skillStatTagLbl.Text = "DMG"
			skillMultLbl.Text = "--"
		end

		-- Gear slot button summaries (arcane tinted empty slots, tier-colored when equipped)
		local eqMap = (unit.EquippedGear or {}) :: { [string]: string? }
		local equips = profile.Equipments or {}
		local wEq = if eqMap.Weapon then equips[eqMap.Weapon] else nil
		if wEq then
			local tVis = getEquipTierVisual(wEq)
			weaponSlotBtn.SetText(string.format("%s +%d", findEquipmentName(wEq), wEq.EnhanceLevel))
			weaponSlotBtn.SetAccent(tVis.Bg, tVis.Border, nil, 1.5, 0.18)
		else
			weaponSlotBtn.SetText("Weapon +")
			weaponSlotBtn.SetAccent(Palette.Surfaces.Slot, UITheme.StrokePresets.Hairline.Color, nil, UITheme.StrokePresets.Hairline.Thickness, UITheme.StrokePresets.Hairline.Transparency, Palette.Text.Secondary, 0.15)
		end

		local nEq = if eqMap.Necklace then equips[eqMap.Necklace] else nil
		if nEq then
			local tVis = getEquipTierVisual(nEq)
			necklaceSlotBtn.SetText(string.format("%s +%d", findEquipmentName(nEq), nEq.EnhanceLevel))
			necklaceSlotBtn.SetAccent(tVis.Bg, tVis.Border, nil, 1.5, 0.18)
		else
			necklaceSlotBtn.SetText("Necklace +")
			necklaceSlotBtn.SetAccent(Palette.Surfaces.Slot, UITheme.StrokePresets.Hairline.Color, nil, UITheme.StrokePresets.Hairline.Thickness, UITheme.StrokePresets.Hairline.Transparency, Palette.Text.Secondary, 0.15)
		end

		local rEq = if eqMap.Relic then equips[eqMap.Relic] else nil
		if rEq then
			local tVis = getEquipTierVisual(rEq)
			relicSlotBtn.SetText(string.format("%s +%d", findEquipmentName(rEq), rEq.EnhanceLevel))
			relicSlotBtn.SetAccent(tVis.Bg, tVis.Border, nil, 1.5, 0.18)
		else
			relicSlotBtn.SetText("Relic +")
			relicSlotBtn.SetAccent(Palette.Surfaces.Slot, UITheme.StrokePresets.Hairline.Color, nil, UITheme.StrokePresets.Hairline.Thickness, UITheme.StrokePresets.Hairline.Transparency, Palette.Text.Secondary, 0.15)
		end

		local squadSet = buildSquadSet(profile)
		local isEquipped = squadSet[unit.GUID] == true
		if isEquipped then
			equipToggleBtn.SetText("Unequip")
			equipToggleBtn.SetPreset("Red")
		else
			equipToggleBtn.SetText("Equip")
			equipToggleBtn.SetPreset("Gold")
		end

		if lockUnitBtn.Icon then
			lockUnitBtn.Icon.ImageColor3 = if unit.IsLocked then Palette.Accents.Orange.Base else Palette.Accents.Gold.Base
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
				btn.BackgroundColor3 = AnimeTheme.Colors.ShellBg
				btn.BackgroundTransparency = 0.14
				btn.BorderSizePixel = 0
				btn.ClipsDescendants = true
				btn.AutoButtonColor = false
				btn.Text = ""
				btn.ZIndex = 48
				btn.Parent = hotbarSlotsRow

				local corner = Instance.new("UICorner")
				corner.CornerRadius = UITheme.Radii.Chip
				corner.Parent = btn

				local rStroke = GlassPrimitives.AttachRarityStroke(btn, AnimeTheme.Colors.MutedBorder, 1.6, ((i - 1) * 70) % 360)
				GlassPrimitives.AttachHoverScale(btn, rStroke.Stroke, 1.05)

				local cardGrad = Instance.new("UIGradient")
				cardGrad.Name = "SlotCardGradient"
				cardGrad.Rotation = UITheme.Gradients.Card.Rotation
				cardGrad.Color = UITheme.Gradients.Card.Color
				cardGrad.Parent = btn

				local slotScrim = Instance.new("Frame")
				slotScrim.Name = "SlotNameScrim"
				slotScrim.AnchorPoint = Vector2.new(0, 1)
				slotScrim.Position = UDim2.fromScale(0, 1)
				slotScrim.Size = UDim2.new(1, 0, 0.30, 0)
				slotScrim.BackgroundColor3 = Palette.Surfaces.Scrim
				slotScrim.BorderSizePixel = 0
				slotScrim.Active = false
				slotScrim.Visible = false
				slotScrim.ZIndex = 51
				slotScrim.Parent = btn
				local slotScrimGrad = Instance.new("UIGradient")
				slotScrimGrad.Rotation = UITheme.Gradients.ScrimBottom.Rotation
				slotScrimGrad.Color = UITheme.Gradients.ScrimBottom.Color
				slotScrimGrad.Transparency = UITheme.Gradients.ScrimBottom.Transparency
				slotScrimGrad.Parent = slotScrim

				local emptyStroke = Instance.new("UIStroke")
				emptyStroke.Name = "EmptySlotStroke"
				emptyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				emptyStroke.Color = UITheme.StrokePresets.Hairline.Color
				emptyStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
				emptyStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
				emptyStroke.Enabled = true
				emptyStroke.Parent = btn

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
				slotNumLbl.Font = UITheme.Fonts.Primary
				slotNumLbl.TextSize = UITheme.Typography.Scale.Caption.Size
				slotNumLbl.TextXAlignment = Enum.TextXAlignment.Left
				slotNumLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
				slotNumLbl.Text = tostring(i)
				slotNumLbl.ZIndex = 51
				slotNumLbl.Parent = btn
				GlassPrimitives.ApplyTextStroke(slotNumLbl, 1.4)

				local potLbl = Instance.new("TextLabel")
				potLbl.AnchorPoint = Vector2.new(1, 0)
				potLbl.Position = UDim2.new(1, -5, 0, 3)
				potLbl.Size = UDim2.fromOffset(22, 22)
				potLbl.BackgroundColor3 = Palette.Surfaces.InsetDeep
				potLbl.BackgroundTransparency = 1
				potLbl.Font = UITheme.Fonts.Primary
				potLbl.TextSize = UITheme.Typography.Scale.Caption.Size
				potLbl.TextColor3 = Palette.Text.Primary
				potLbl.TextYAlignment = Enum.TextYAlignment.Center
				potLbl.Text = ""
				potLbl.ZIndex = 51
				potLbl.Parent = btn
				local potC = Instance.new("UICorner")
				potC.CornerRadius = UITheme.Radii.Chip
				potC.Parent = potLbl
				local potS = Instance.new("UIStroke")
				potS.Name = "GradeChipStroke"
				potS.Color = UITheme.StrokePresets.Hairline.Color
				potS.Thickness = UITheme.StrokePresets.Hairline.Thickness
				potS.Transparency = UITheme.StrokePresets.Hairline.Transparency
				potS.Parent = potLbl
				GlassPrimitives.ApplyTextStroke(potLbl, 1.5)

				local lvLbl = Instance.new("TextLabel")
				lvLbl.AnchorPoint = Vector2.new(0, 1)
				lvLbl.Position = UDim2.new(0, 5, 1, -3)
				lvLbl.Size = UDim2.new(1, -10, 0, 14)
				lvLbl.BackgroundTransparency = 1
				lvLbl.Font = UITheme.Fonts.Secondary
				lvLbl.TextSize = UITheme.Typography.Scale.Micro.Size
				lvLbl.TextXAlignment = Enum.TextXAlignment.Right
				lvLbl.TextColor3 = Palette.Text.Primary
				lvLbl.Text = ""
				lvLbl.ZIndex = 51
				lvLbl.Parent = btn
				GlassPrimitives.ApplyTextStroke(lvLbl, 1.4)

				local emptyLbl = Instance.new("TextLabel")
				emptyLbl.Size = UDim2.fromScale(1, 1)
				emptyLbl.BackgroundTransparency = 1
				emptyLbl.Font = UITheme.Fonts.Primary
				emptyLbl.TextSize = UITheme.Typography.Scale.Stat.Size
				emptyLbl.TextColor3 = Palette.Text.Faint
				emptyLbl.Text = "+"
				emptyLbl.ZIndex = 50
				emptyLbl.Parent = btn

				local ref: SquadSlotRef = {
					Index = i,
					Button = btn,
					RarityStroke = rStroke,
					NameScrim = slotScrim,
					EmptyStroke = emptyStroke,
					PortraitHolder = pHolder,
					SlotNumLabel = slotNumLbl,
					PotLabel = potLbl,
					PotStroke = potS,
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
						AccentColor = AnimeTheme.Colors.MutedBorder,
					}
				end)

				btn.Activated:Connect(function()
					playSFX("Button")
					if pickFor == "Dispatch" then
						UIComponents.ShowToast("Choose a spare unit from the bag.")
					elseif ref.CurrentGUID then
						UIComponents.SetSelectedUnitGUID(ref.CurrentGUID)
						refresh(UIComponents.GetProfile())
					elseif not pickFor then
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
				slot.Button.BackgroundColor3 = Palette.Surfaces.Card
				slot.Button.BackgroundTransparency = 0.12
				slot.NameScrim.Visible = true
				slot.EmptyStroke.Enabled = false
				slot.RarityStroke.Stroke.Enabled = true
				slot.RarityStroke.SetRarity(rar, isSel, ((i - 1) * 70) % 360)
				slot.PotLabel.Text = tostring(unit.Potential)
				local gCol = getGradeVisual(unit.Potential)
				slot.PotLabel.TextColor3 = gCol
				slot.PotLabel.BackgroundColor3 = Palette.Surfaces.InsetDeep
				slot.PotLabel.BackgroundTransparency = 0
				slot.PotStroke.Color = gCol
				slot.PotStroke.Thickness = 1.2
				slot.PotStroke.Enabled = true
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
				slot.Button.BackgroundColor3 = Palette.Surfaces.Slot
				slot.Button.BackgroundTransparency = 0.15
				slot.NameScrim.Visible = false
				slot.EmptyStroke.Enabled = true
				slot.RarityStroke.SetRarity(AnimeTheme.Colors.Divider, false)
				slot.RarityStroke.Stroke.Enabled = false
				slot.PotLabel.Text = ""
				slot.PotLabel.BackgroundTransparency = 1
				slot.PotStroke.Enabled = false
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
		-- Bible §4.7: selection tweens share the Motion.Select timing token.
		local selectTweenInfo = TweenInfo.new(
			UITheme.Effects.Motion.Select,
			UITheme.Effects.Motion.EasingStyle,
			UITheme.Effects.Motion.EasingDirection
		)
		for _, entry in ipairs(renderedUnitCards) do
			local isSelected = (selectedGuid ~= nil and entry.GUID == selectedGuid)
			local isHovered = (hoveredUnitGUID ~= nil and entry.GUID == hoveredUnitGUID)
			entry.RarityStroke.SetRarity(entry.RarityName, isSelected, entry.PhaseDeg)
			TweenService:Create(entry.SelectionGlow, selectTweenInfo, {
				Transparency = if isSelected then 0.12 else 1,
			}):Play()
			entry.HoverHandle.SetBaseScale(if isSelected then UITheme.Effects.SelectedScale else 1)
			local targetTrans = if (entry.IsEquipped or isSelected or isHovered) then 1 else 0.40
			TweenService:Create(entry.DimOverlay, selectTweenInfo, {
				BackgroundTransparency = targetTrans,
			}):Play()
			-- B1: only the selected card gets the dual-comet rarity stroke, embers
			-- and aura; switching selection runs the previous card's cleanups once.
			local accent = Palette.AccentByRarity[entry.RarityName] or Palette.AccentByRarity.Common
			if isSelected and not entry.SelectedStrokeCleanup then
				entry.SelectedStrokeCleanup = LivingUIMotion.AttachDualCometStroke(entry.SelectionGlow, accent.Base, accent.Light, 55, true)
				entry.SelectionGlow.Thickness = 2
			elseif not isSelected and entry.SelectedStrokeCleanup then
				entry.SelectedStrokeCleanup()
				entry.SelectedStrokeCleanup = nil
			end
			if isSelected and not entry.SelectedEmbersCleanup and entry.EmberFxLayer then
				entry.SelectedEmbersCleanup = LivingUIMotion.AttachRarityEmbers(entry.EmberFxLayer, { accent.Base, accent.Light, Palette.Text.Primary }, 5)
			elseif not isSelected and entry.SelectedEmbersCleanup then
				entry.SelectedEmbersCleanup()
				entry.SelectedEmbersCleanup = nil
			end
			if isSelected and not entry.SelectedAuraCleanup then
				-- Aura wash behind the portrait: ZIndex 49 < portrait 50, clipped to
				-- the Chip radius; the layer itself dies with the cleanup.
				local auraLayer = Instance.new("Frame")
				auraLayer.Name = "CardSelectedAura"
				auraLayer.Size = UDim2.fromScale(1, 1)
				auraLayer.BackgroundTransparency = 1
				auraLayer.BorderSizePixel = 0
				auraLayer.Active = false
				auraLayer.ClipsDescendants = true
				auraLayer.ZIndex = 49
				auraLayer.Parent = entry.CardButton
				local auraCorner = Instance.new("UICorner")
				auraCorner.CornerRadius = UITheme.Radii.Chip
				auraCorner.Parent = auraLayer
				local auraStop = LivingUIMotion.AttachSubtleAura(auraLayer, accent.Base, accent.Light, 12)
				entry.SelectedAuraCleanup = function()
					auraStop()
					if auraLayer.Parent then
						auraLayer:Destroy()
					end
				end
			elseif not isSelected and entry.SelectedAuraCleanup then
				entry.SelectedAuraCleanup()
				entry.SelectedAuraCleanup = nil
			end
		end
	end

	local function createEmptyPlaceholderSlot(idx: number)
		local slot = Instance.new("Frame")
		slot.Name = "EmptyUnitSlot_" .. tostring(idx)
		slot.LayoutOrder = idx
		slot.BackgroundColor3 = Palette.Surfaces.Panel
		slot.BackgroundTransparency = 0.56
		slot.BorderSizePixel = 0
		slot.ClipsDescendants = true
		slot.ZIndex = 47
		slot.Parent = unitsScroll

		local sAspect = Instance.new("UIAspectRatioConstraint")
		sAspect.AspectRatio = 1.0
		sAspect.DominantAxis = Enum.DominantAxis.Width
		sAspect.Parent = slot

		local sCorner = Instance.new("UICorner")
		sCorner.CornerRadius = UITheme.Radii.Chip
		sCorner.Parent = slot

		local sStroke = Instance.new("UIStroke")
		sStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		sStroke.Color = Palette.Surfaces.Edge
		sStroke.Thickness = UITheme.Metrics.StrokeHairline
		sStroke.Transparency = 0.62
		sStroke.Parent = slot

		local dot = Instance.new("TextLabel")
		dot.Size = UDim2.fromScale(1, 1)
		dot.BackgroundTransparency = 1
		dot.Font = UITheme.Fonts.Secondary
		dot.TextSize = UITheme.Typography.Scale.Price.Size
		dot.TextColor3 = Palette.Text.Faint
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
		local rarityAccent = Palette.AccentByRarity[rarity] or Palette.AccentByRarity.Common
		local rarityEdge = UITheme.StrokePresets.ByAccent[RARITY_ACCENT_NAME[rarity] or "Silver"].Edge

		-- Phase-staggered rainbow for 3-column square grid
		local row = math.floor((idx - 1) / 3)
		local col = (idx - 1) % 3
		local titlePhase = (row * 175 + col * 37) % 360
		local borderPhase = (titlePhase + 115) % 360

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "UnitCard_" .. unit.UnitId
		cardBtn.LayoutOrder = idx
		cardBtn.BackgroundColor3 = Palette.Surfaces.Card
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
		cCorner.CornerRadius = UITheme.Radii.Chip
		cCorner.Parent = cardBtn

		local rStroke = GlassPrimitives.AttachRarityStroke(cardBtn, rarity, 1.8, borderPhase)
		local hoverHandle = GlassPrimitives.AttachHoverScale(cardBtn, rStroke.Stroke, UITheme.Effects.HoverScale, rPal.Main:Lerp(UITheme.Effects.Bevel.Color, 0.55))

		-- Bible §4.3: only the selected card glows.
		local selectionGlow = Instance.new("UIStroke")
		selectionGlow.Name = "SelectionGlow"
		selectionGlow.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		selectionGlow.LineJoinMode = Enum.LineJoinMode.Round
		selectionGlow.Color = rarityAccent.Base
		selectionGlow.Thickness = UITheme.Effects.Glow.Soft.Thickness
		selectionGlow.Transparency = 1
		selectionGlow.Parent = cardBtn
		if isSelected then
			rStroke.SetRarity(rarity, true, borderPhase)
		end

		-- Star Rail bottom-edge rarity glow: a clean vertical fade hugging the
		-- card's bottom edge (ZIndex 49, behind the portrait) instead of a radial
		-- wash that desaturates the bust art.
		local bottomRarityGlow = Instance.new("Frame")
		bottomRarityGlow.Name = "BottomRarityGlow"
		bottomRarityGlow.AnchorPoint = Vector2.new(0, 1)
		bottomRarityGlow.Position = UDim2.fromScale(0, 1)
		bottomRarityGlow.Size = UDim2.fromScale(1, 0.38)
		bottomRarityGlow.BackgroundColor3 = rarityAccent.Base
		bottomRarityGlow.BorderSizePixel = 0
		bottomRarityGlow.Active = false
		bottomRarityGlow.ZIndex = 49
		bottomRarityGlow.Parent = cardBtn
		local brgGrad = Instance.new("UIGradient")
		brgGrad.Rotation = 90
		brgGrad.Transparency = NumberSequence.new(1, 0.65)
		brgGrad.Parent = bottomRarityGlow
		local brgCorner = Instance.new("UICorner")
		brgCorner.CornerRadius = UITheme.Radii.Chip
		brgCorner.Parent = bottomRarityGlow

		-- Full-square Bust Portrait (framed cleanly behind corner tags + bottom name strip)
		local portraitHolder = Instance.new("Frame")
		portraitHolder.Position = UDim2.fromOffset(2, 2)
		portraitHolder.Size = UDim2.new(1, -4, 1, -4)
		portraitHolder.ClipsDescendants = true
		portraitHolder.BackgroundTransparency = 1
		portraitHolder.Active = false
		portraitHolder.ZIndex = 50
		portraitHolder.Parent = cardBtn

		-- Đợt 2.7 FX: clipped embers layer. ZIndex 49 sits below portraitHolder
		-- (50) and above BottomRarityGlow (49, added before it), so embers float
		-- behind the avatar; CardSelectedAura (also 49, created later on
		-- selection) renders above them. One frame per card, emptied by the
		-- ember cleanup — never accumulates.
		local cardEmberFx = Instance.new("Frame")
		cardEmberFx.Name = "CardEmberFx"
		cardEmberFx.Size = UDim2.fromScale(1, 1)
		cardEmberFx.BackgroundTransparency = 1
		cardEmberFx.BorderSizePixel = 0
		cardEmberFx.Active = false
		cardEmberFx.ClipsDescendants = true
		cardEmberFx.ZIndex = 49
		cardEmberFx.Parent = cardBtn
		local cardEmberCorner = Instance.new("UICorner")
		cardEmberCorner.CornerRadius = UITheme.Radii.Chip
		cardEmberCorner.Parent = cardEmberFx

		local dimOverlay = Instance.new("Frame")
		dimOverlay.Name = "DimOverlay"
		dimOverlay.Size = UDim2.fromScale(1, 1)
		dimOverlay.BackgroundColor3 = UITheme.Palette.Surfaces.Scrim
		dimOverlay.BackgroundTransparency = if (isEquipped or isSelected) then 1 else 0.22
		dimOverlay.BorderSizePixel = 0
		dimOverlay.Active = false
		dimOverlay.ZIndex = 51
		dimOverlay.Parent = cardBtn
		local dimC = Instance.new("UICorner")
		dimC.CornerRadius = UITheme.Radii.Chip
		dimC.Parent = dimOverlay

		-- Top-Left: Compact Lv.<SoulTowerLevel> pill + Potential rank
		local lvPill = Instance.new("Frame")
		lvPill.Position = UDim2.fromOffset(4, 4)
		lvPill.Size = UDim2.fromOffset(44, 19)
		lvPill.BackgroundColor3 = Palette.Surfaces.InsetDeep
		lvPill.BackgroundTransparency = 0.25
		lvPill.BorderSizePixel = 0
		lvPill.Active = false
		lvPill.ZIndex = 51
		lvPill.Parent = cardBtn
		local lvC = Instance.new("UICorner")
		lvC.CornerRadius = UITheme.Radii.Chip
		lvC.Parent = lvPill
		local lvS = Instance.new("UIStroke")
		lvS.Color = UITheme.StrokePresets.Hairline.Color
		lvS.Thickness = UITheme.StrokePresets.Hairline.Thickness
		lvS.Transparency = UITheme.StrokePresets.Hairline.Transparency
		lvS.Parent = lvPill

		local lvLbl = Instance.new("TextLabel")
		lvLbl.Size = UDim2.fromScale(1, 1)
		lvLbl.Position = UDim2.fromOffset(0, 0)
		lvLbl.BackgroundTransparency = 1
		lvLbl.Font = UITheme.Fonts.Secondary
		lvLbl.TextSize = UITheme.Typography.Scale.Micro.Size
		lvLbl.TextXAlignment = Enum.TextXAlignment.Center
		lvLbl.TextColor3 = Palette.Text.Primary
		lvLbl.Text = "Lv." .. tostring(soulLv)
		lvLbl.Active = false
		lvLbl.ZIndex = 52
		lvLbl.Parent = lvPill
		GlassPrimitives.ApplyTextConstraint(lvLbl, 12, 13)

		local potBadge = Instance.new("TextLabel")
		potBadge.Name = "GradeChip"
		potBadge.AnchorPoint = Vector2.new(1, 0)
		potBadge.Position = UDim2.new(1, -4, 0, 4)
		potBadge.Size = UDim2.fromOffset(24, 24)
		potBadge.BackgroundColor3 = Palette.Surfaces.InsetDeep
		potBadge.BackgroundTransparency = 0
		potBadge.Font = UITheme.Typography.Scale.Caption.Font
		potBadge.TextSize = UITheme.Typography.Scale.Caption.Size
		potBadge.TextXAlignment = Enum.TextXAlignment.Center
		potBadge.TextYAlignment = Enum.TextYAlignment.Center
		local gCol = getGradeVisual(unit.Potential)
		potBadge.TextColor3 = gCol
		potBadge.Text = tostring(unit.Potential)
		potBadge.Active = false
		potBadge.ZIndex = 52
		potBadge.Parent = cardBtn
		local potC = Instance.new("UICorner")
		potC.CornerRadius = UITheme.Radii.Chip
		potC.Parent = potBadge
		local potS = Instance.new("UIStroke")
		potS.Color = gCol
		potS.Thickness = 1.2
		potS.Transparency = 0.10
		potS.Parent = potBadge

		-- Top-Right: Compact Gacha Rarity badge, stacked above Equipped & Lock badges
		local rarPill = Instance.new("Frame")
		rarPill.Name = "RarityPillTag"
		rarPill.AnchorPoint = Vector2.new(1, 0)
		rarPill.Position = UDim2.new(1, -4, 0, 30)
		rarPill.Size = UDim2.fromOffset(24, 17)
		rarPill.BackgroundColor3 = UITheme.TintedSurface(rarityAccent, 0.45)
		rarPill.BackgroundTransparency = 0.25
		rarPill.BorderSizePixel = 0
		rarPill.Active = false
		rarPill.ZIndex = 52
		rarPill.Parent = cardBtn
		local rarC = Instance.new("UICorner")
		rarC.CornerRadius = UITheme.Radii.Chip
		rarC.Parent = rarPill
		local rarS = Instance.new("UIStroke")
		rarS.Color = rarityEdge.Color
		rarS.Thickness = rarityEdge.Thickness
		rarS.Transparency = rarityEdge.Transparency
		rarS.Parent = rarPill
		local rarTxt = Instance.new("TextLabel")
		rarTxt.Size = UDim2.fromScale(1, 1)
		rarTxt.BackgroundTransparency = 1
		rarTxt.Font = UITheme.Fonts.Primary
		rarTxt.TextSize = UITheme.Typography.Scale.Micro.Size
		rarTxt.TextColor3 = rarityAccent.Light
		rarTxt.Text = RARITY_SHORT_CODE[rarity] or "C"
		rarTxt.Active = false
		rarTxt.ZIndex = 53
		rarTxt.Parent = rarPill
		GlassPrimitives.ApplyTextStroke(rarTxt, UITheme.Metrics.StrokeBody, Palette.Surfaces.Outline)

		-- Stacked teal Equipped pill on a deep inset well (bible §1.1: inset darker)
		local eqBadge = Instance.new("Frame")
		eqBadge.Name = "EquippedCheckPill"
		eqBadge.AnchorPoint = Vector2.new(1, 0)
		eqBadge.Position = UDim2.new(1, -4, 0, 50)
		eqBadge.Size = UDim2.fromOffset(28, 16)
		eqBadge.BackgroundColor3 = Palette.Surfaces.InsetDeep
		eqBadge.BorderSizePixel = 0
		eqBadge.Visible = isEquipped
		eqBadge.Active = false
		eqBadge.ZIndex = 52
		eqBadge.Parent = cardBtn
		local eqC = Instance.new("UICorner")
		eqC.CornerRadius = UITheme.Radii.Chip
		eqC.Parent = eqBadge
		local eqS = Instance.new("UIStroke")
		eqS.Color = Palette.Accents.Teal.Light
		eqS.Thickness = UITheme.Metrics.StrokeHairline
		eqS.Parent = eqBadge
		local eqTxt = Instance.new("TextLabel")
		eqTxt.Size = UDim2.fromScale(1, 1)
		eqTxt.BackgroundTransparency = 1
		eqTxt.Font = UITheme.Fonts.Primary
		eqTxt.TextSize = UITheme.Typography.Scale.Micro.Size
		eqTxt.TextColor3 = Palette.Accents.Teal.Light
		eqTxt.Text = "EQ"
		eqTxt.Active = false
		eqTxt.ZIndex = 53
		eqTxt.Parent = eqBadge

		-- TODO_ICON: IconLockStarRail
		local lockImg = AnimeIcons.CreateImage(cardBtn, "Icon_LockClosed", {
			Name = "LockIconAI",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 69),
			Size = UDim2.fromOffset(14, 14),
			DropShadow = false,
			ZIndex = 52,
		})
		lockImg.Active = false
		lockImg.Visible = (unit.IsLocked == true)

		-- Bottom (~28%): Dark translucent gradient footer scrim + centered bold unit name
		local nameScrim = Instance.new("Frame")
		nameScrim.AnchorPoint = Vector2.new(0, 1)
		nameScrim.Position = UDim2.fromScale(0, 1)
		nameScrim.Size = UDim2.new(1, 0, 0.30, 0)
		nameScrim.BackgroundColor3 = Palette.Surfaces.Scrim
		nameScrim.BackgroundTransparency = 0
		nameScrim.BorderSizePixel = 0
		nameScrim.Active = false
		nameScrim.ZIndex = 52
		nameScrim.Parent = cardBtn
		local nsC = Instance.new("UICorner")
		nsC.CornerRadius = UITheme.Radii.Chip
		nsC.Parent = nameScrim
		local nsGrad = Instance.new("UIGradient")
		nsGrad.Rotation = UITheme.Gradients.ScrimBottom.Rotation
		nsGrad.Color = UITheme.Gradients.ScrimBottom.Color
		nsGrad.Transparency = UITheme.Gradients.ScrimBottom.Transparency
		nsGrad.Parent = nameScrim

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(5, 0)
		nameLbl.Size = UDim2.new(1, -10, 1, -4)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = UITheme.Fonts.Primary
		nameLbl.TextSize = UITheme.Typography.Scale.Caption.Size
		nameLbl.TextXAlignment = Enum.TextXAlignment.Center
		nameLbl.TextYAlignment = Enum.TextYAlignment.Bottom
		nameLbl.TextColor3 = Palette.Text.Primary
		nameLbl.Text = if def then def.Name else unit.UnitId
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Active = false
		nameLbl.ZIndex = 53
		nameLbl.Parent = nameScrim
		GlassPrimitives.ApplyTextConstraint(nameLbl, 12, 15)
		GlassPrimitives.ApplyTextStroke(nameLbl, 1.5, UITheme.StrokePresets.TextOutline.Color)
		local nameEffectCleanup: (() -> ())? = nil

		UIComponents.BindHoverTooltip(cardBtn, function()
			return buildUnitHoverTooltipSpec(cardBtn, unit.GUID)
		end)

		-- Illuminate card on hover; only switch showcase/stats when clicked.
		-- Hover/Leave timings come from UITheme.Effects.Motion (bible §4.7).
		cardBtn.MouseEnter:Connect(function()
			hoveredUnitGUID = unit.GUID
			TweenService:Create(dimOverlay, TweenInfo.new(
				UITheme.Effects.Motion.Hover,
				UITheme.Effects.Motion.EasingStyle,
				UITheme.Effects.Motion.EasingDirection
			), {
				BackgroundTransparency = 1,
			}):Play()
		end)

		cardBtn.MouseLeave:Connect(function()
			local isCurrentlySel = (UIComponents.GetSelectedUnitGUID() == unit.GUID)
			if not isEquipped and not isCurrentlySel then
				TweenService:Create(dimOverlay, TweenInfo.new(
					UITheme.Effects.Motion.Leave,
					UITheme.Effects.Motion.EasingStyle,
					UITheme.Effects.Motion.EasingDirection
				), {
					BackgroundTransparency = 0.40,
				}):Play()
			end
			if hoveredUnitGUID == unit.GUID then
				hoveredUnitGUID = nil
			end
		end)

		table.insert(renderedUnitCards, {
			GUID = unit.GUID,
			UnitId = unit.UnitId,
			CardButton = cardBtn,
			RarityStroke = rStroke,
			HoverHandle = hoverHandle,
			SelectionGlow = selectionGlow,
			NameLabel = nameLbl,
			NameEffectCleanup = nameEffectCleanup,
			SelectedEmbersCleanup = nil,
			SelectedAuraCleanup = nil,
			EmberFxLayer = cardEmberFx,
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
			clearAllCardEffectCleanups()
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

			if pickFor == "Dispatch" and (squadSet[unit.GUID] or isUnitInMine(profile, unit.GUID)) then
				continue
			end
			if passFilter and passSearch then
				table.insert(list, unit)
			end
		end

		table.sort(list, function(a, b)
			if pickFor == "Evolution" then
				local da, db = GameConfig.Units[a.UnitId], GameConfig.Units[b.UnitId]
				local aCan, bCan = da ~= nil and da.EvolvesTo ~= nil, db ~= nil and db.EvolvesTo ~= nil
				if aCan ~= bCan then
					return aCan
				end
			end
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
		local unavailable = pickFor == "Dispatch" and selectedGuid and (squadSet[selectedGuid] or isUnitInMine(profile, selectedGuid))
		if (unavailable or not selectedGuid or not profile.Units[selectedGuid]) and #list > 0 then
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
					entry.PotBadge.Text = tostring(unit.Potential)
					local gCol, gFill = getGradeVisual(unit.Potential)
					entry.PotBadge.TextColor3 = gCol
					entry.PotBadge.BackgroundColor3 = gFill
					entry.EQBadge.Visible = (squadSet[unit.GUID] == true)
					entry.IsEquipped = (squadSet[unit.GUID] == true)
					entry.LockIcon.Visible = (unit.IsLocked == true)
				end
			end
			if allFound then
				unitsScroll.CanvasPosition = savedPos
				-- Card names are static (Bible §4.8): no flowing gradient re-attach,
				-- so a profile-sync refresh never restarts or washes the name text.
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
		clearAllCardEffectCleanups()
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

		-- Full rebuild: re-apply selection so the selected card's rotating stroke
		-- and glow return without waiting for the next click.
		updateUnitCardSelectionVisuals(selectedGuid)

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
				btn.SetAccent(
					Palette.Accents.Gold.Base,
					Palette.Accents.Gold.Dark,
					nil,
					1,
					0.15,
					Palette.Text.OnAccent,
					0.06
				)
			else
				btn.SetAccent(
					Palette.Surfaces.Inset,
					Palette.Surfaces.Edge,
					nil,
					1,
					0.55,
					Palette.Text.Secondary,
					0.28
				)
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
				cardBtn.BackgroundColor3 = Palette.Surfaces.Card
				cardBtn.BackgroundTransparency = 0.22
				cardBtn.BorderSizePixel = 0
				cardBtn.ClipsDescendants = true
				cardBtn.Text = ""
				cardBtn.AutoButtonColor = false
				cardBtn.ZIndex = 48
				cardBtn.Parent = gearScroll

				local cc = Instance.new("UICorner")
				cc.CornerRadius = UITheme.Radii.Chip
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
				enhLbl.Font = UITheme.Fonts.Primary
				enhLbl.TextSize = UITheme.Typography.Scale.Caption.Size
				enhLbl.TextXAlignment = Enum.TextXAlignment.Right
				enhLbl.TextColor3 = AnimeTheme.Colors.TextGold
				enhLbl.Text = "+" .. tostring(eq.EnhanceLevel)
				enhLbl.ZIndex = 51
				enhLbl.Parent = cardBtn
				GlassPrimitives.ApplyTextStroke(enhLbl, 1.4)

				local slotLbl = Instance.new("TextLabel")
				slotLbl.Position = UDim2.new(0, 5, 1, -18)
				slotLbl.Size = UDim2.new(1, -10, 0, 15)
				slotLbl.BackgroundTransparency = 1
				slotLbl.Font = UITheme.Fonts.Secondary
				slotLbl.TextSize = 11
				slotLbl.TextColor3 = Palette.Text.Primary
				slotLbl.TextTruncate = Enum.TextTruncate.AtEnd
				slotLbl.TextStrokeTransparency = 1
				slotLbl.Text = findEquipmentName(eq)
				slotLbl.ZIndex = 51
				slotLbl.Parent = cardBtn

				if eq.EquippedByUnitGUID then
					local eqLbl = Instance.new("TextLabel")
					eqLbl.Position = UDim2.fromOffset(5, 3)
					eqLbl.Size = UDim2.fromOffset(26, 14)
					eqLbl.BackgroundTransparency = 1
					eqLbl.Font = UITheme.Fonts.Primary
					eqLbl.TextSize = UITheme.Typography.Scale.Micro.Size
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
			gearIconSlot.Stroke.Color = UITheme.Effects.Bevel.Color
			gearIconSlot.Stroke.Thickness = UITheme.Metrics.StrokeStrong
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
		local coinRet, oreId, oreAmt = getEquipSalvageReturn(selEq)
		local oreName = string.gsub(oreId, "(%l)(%u)", "%1 %2")
		gearDetailOwner.Text = string.format(
			"%s  •  Salvage: +%s Coins, +%d %s",
			wearerName,
			AnimeTheme.FormatCompact(coinRet),
			oreAmt,
			oreName
		)

		gearEquipBtn.SetEnabled(true)
		gearEquipBtn.SetText(if selEq.EquippedByUnitGUID then "Unequip" else "Equip to Unit")
		gearEquipBtn.SetPreset(if selEq.EquippedByUnitGUID then "Red" else "Green")
		gearLockBtn.SetEnabled(true)
		gearLockBtn.SetText(if selEq.IsLocked then "Unlock" else "Lock")
		gearLockBtn.SetPreset("DarkTab")
		gearSalvageBtn.SetEnabled(not selEq.IsLocked and selEq.EquippedByUnitGUID == nil)
		gearSalvageBtn.SetText("Salvage")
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
		-- Hiding the panel stops every living effect (panel + per-card) exactly once.
		clearAllEffectCleanups()
		clearAllCardEffectCleanups()
		attachedEffectKey = nil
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

		if activePassivePopup and activePassivePopup.Parent then
			activePassivePopup:Destroy()
		end
		activePassivePopup = nil

		-- Keep the units grid parked instead of destroyed: refreshUnitsGrid compares a
		-- structural key (maxCap|filter|sort|query|GUID:UnitId list) and re-attaches
		-- portraits on show, so a reopen with unchanged data allocates nothing.
		for _, entry in ipairs(renderedUnitCards) do
			if entry.Attached then
				entry.Attached = false
				clearViewportChildren(entry.PortraitHolder)
			end
		end
		lastScrollY = -9999
		lastEquipGridKey = ""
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
				pickFor = if type(context) == "table" then context.PickFor else nil
				local picking = pickFor ~= nil
				comparison.Visible = picking
				unitsFooter.Visible = not picking
				actionGrid.Visible = not picking
				equippedGearRow.Visible = not picking
				codexJumpBtn.SetEnabled(not picking)
				gridHost.Size = if picking then UDim2.fromScale(1, 1)
					else UDim2.new(1, 0, 1, -unitsFooter.Size.Y.Offset - UITheme.Metrics.ListGap)
				if context == "Equipment" or context == "Gear" then
					subMode = "Gear"
					equipFilter = "All"
				else
					subMode = "Units"
				end
				if picking then
					searchInput.Text = ""
					searchQuery = ""
					filterIdx = 1
					syncFilterSortUI()
					unitsScroll.CanvasPosition = Vector2.zero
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
