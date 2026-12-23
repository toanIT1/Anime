--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local UITheme = require(script.Parent.Parent.UITheme)
local Palette = UITheme.Palette
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.Parent.PortraitAndIconRenderer)
local GlassPrimitives = require(script.Parent.GlassPrimitives)

export type IndexTabPanelHandle = {
	Root: Frame,
	SetVisible: (visible: boolean) -> (),
	SetSeries: (series: Types.AnimeSeries) -> (),
	Refresh: (profile: Types.PlayerProfileData?) -> (),
}

type SeriesTabInfo = {
	Series: Types.AnimeSeries,
	DisplayLabel: string,
	Accent: Color3,
	ActiveBg: Color3,
}

type CachedIndexCard = {
	UnitId: string,
	Card: Frame,
	CardPanel: GlassPrimitives.GlassPanelHandle,
	RarityStroke: GlassPrimitives.RarityStrokeHandle,
	Spotlight: Frame,
	PhaseDeg: number,
	TitlePhaseDeg: number,
	PortraitHolder: Frame,
	NameLabel: TextLabel,
	RarityLabel: TextLabel,
	StatusLabel: TextLabel,
	StatusPanel: GlassPrimitives.GlassPanelHandle,
	IsUnlocked: boolean,
	Attached: boolean,
}

local SERIES_TABS: { SeriesTabInfo } = {
	{ Series = "DragonBall", DisplayLabel = "Dragon Ball", Accent = Palette.Accents.Gold.Base, ActiveBg = UITheme.TintedSurface(Palette.Accents.Gold, 0.45) },
	{ Series = "OnePiece", DisplayLabel = "One Piece", Accent = Palette.Accents.Cyan.Base, ActiveBg = UITheme.TintedSurface(Palette.Accents.Cyan, 0.45) },
	{ Series = "JujutsuKaisen", DisplayLabel = "Jujutsu Kaisen", Accent = Palette.Accents.Purple.Base, ActiveBg = UITheme.TintedSurface(Palette.Accents.Purple, 0.45) },
}

local RARITY_ORDER: { string } = {
	"Common",
	"Uncommon",
	"Rare",
	"Epic",
	"Legendary",
	"Mythical",
	"Secret",
	"Craft",
}

local RARITY_PRIORITY: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythical = 6,
	Secret = 7,
	Craft = 8,
}

local MAX_INDEX_VIEWPORTS = 26

local IndexTabPanel = {}

local function clearChildren(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if not c:IsA("UIGridLayout") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function clearViewportChildren(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		c:Destroy()
	end
end

-- Star Rail rarity accent (docs/UI_STYLE_BIBLE.md §1.4): one accent per rarity,
-- sourced from UITheme.Palette.AccentByRarity.
local function getRarityAccent(rarity: string): Color3
	local accent = Palette.AccentByRarity[rarity]
	return if accent then accent.Base else Palette.Accents.Silver.Base
end

local function getAllBaseIndexUnits(): { Types.UnitDefinition }
	local list: { Types.UnitDefinition } = {}
	local seenIds: { [string]: boolean } = {}
	for _, def in pairs(GameConfig.Units) do
		if def.IsBaseIndexUnit == true and not seenIds[def.Id] then
			seenIds[def.Id] = true
			table.insert(list, def)
		end
	end
	table.sort(list, function(a, b)
		local ra = RARITY_PRIORITY[a.Rarity] or 1
		local rb = RARITY_PRIORITY[b.Rarity] or 1
		if ra ~= rb then
			return ra < rb
		end
		return a.Name < b.Name
	end)
	return list
end

local function formatPassiveSummary(def: Types.UnitDefinition): string
	local anyDef = def :: { Passive: { Name: string?, Description: string? }?, Role: string?, AttackRangeType: string?, AttackRangeStuds: number?, TargetPriority: string? }
	if anyDef.Passive and type(anyDef.Passive.Description) == "string" and anyDef.Passive.Description ~= "" then
		return anyDef.Passive.Description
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

local function countAllDiscovered(profile: Types.PlayerProfileData?): (number, number)
	local units = getAllBaseIndexUnits()
	local total = #units
	local discovered = 0
	local discoveredMap = if profile and profile.DiscoveredIndex then profile.DiscoveredIndex else {}
	for _, def in ipairs(units) do
		if discoveredMap[def.Id] == true then
			discovered += 1
		end
	end
	return discovered, total
end

function IndexTabPanel.Create(parent: Instance, playSFX: (string) -> ()): IndexTabPanelHandle
	local root = Instance.new("Frame")
	root.Name = "IndexTabRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 44
	root.Parent = parent

	local isPanelVisible = false
	local selectedSeries: Types.AnimeSeries = "DragonBall"
	local isClaiming = false
	local renderedUnified = false
	local lastRenderedKey = ""
	local activeCardsByUnitId: { [string]: CachedIndexCard } = {}
	local orderedCards: { CachedIndexCard } = {}
	local sectionGrids: { UIGridLayout } = {}
	local rarityCountLabels: { [string]: TextLabel } = {}
	local currentCellSize = UDim2.fromOffset(142, 164)

	-- Centered Unified Single Grid Panel + Progress Footer
	local gridPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "IndexGridPanel",
		Position = UDim2.new(0.08, 0, 0, 10),
		Size = UDim2.new(0.84, 0, 1, -82),
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0.22,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(12, 12)
	scroll.Size = UDim2.new(1, -24, 1, -24)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 46
	scroll.Parent = gridPanel.Frame
	GlassPrimitives.StyleScrollFrame(scroll)

	local sectionsLayout = Instance.new("UIListLayout")
	sectionsLayout.FillDirection = Enum.FillDirection.Vertical
	sectionsLayout.Padding = UDim.new(0, 14)
	sectionsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sectionsLayout.Parent = scroll

	local function updateIndexGridCellSize()
		local rawW = scroll.AbsoluteSize.X
		if rawW <= 60 then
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
		local availW = (rawW / uiScaleVal) - 16
		local cols = 6
		local padX = 10
		local cellW = math.floor((availW - padX * (cols - 1)) / cols)
		cellW = math.clamp(cellW, 124, 186)
		local cellH = math.floor(cellW * 1.14)
		currentCellSize = UDim2.fromOffset(cellW, cellH)
		for _, g in ipairs(sectionGrids) do
			if g.Parent then
				g.CellSize = currentCellSize
			end
		end
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateIndexGridCellSize)
	task.defer(updateIndexGridCellSize)

	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop = UDim.new(0, 4)
	gPad.PaddingBottom = UDim.new(0, 8)
	gPad.PaddingLeft = UDim.new(0, 4)
	gPad.PaddingRight = UDim.new(0, 4)
	gPad.Parent = scroll

	-- Index completion progress & rewards live in Achievements ("Unit Index" branch)
	local footerPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "IndexFooterPanel",
		Position = UDim2.new(0.08, 0, 1, -62),
		Size = UDim2.new(0.84, 0, 0, 52),
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0.22,
		CornerRadius = UITheme.Radii.Row,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ClipsDescendants = true,
		ZIndex = 45,
	})
	footerPanel.Frame.Visible = true

	-- Milestone Series Reward Slot (radial spotlight + tooltip)
	local seriesRewardSlot = GlassPrimitives.CreateGlassPanel(footerPanel.Frame, {
		Name = "SeriesMilestoneRewardSlot",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(38, 38),
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundTransparency = 0.12,
		CornerRadius = UITheme.Radii.Chip,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ClipsDescendants = true,
		ZIndex = 47,
	})
	local seriesRewardSpotlight = GlassPrimitives.CreateRadialSpotlight(seriesRewardSlot.Frame, Palette.Accents.Gold.Base, 48, 0.90, 0.50)
	AnimeIcons.CreateImage(seriesRewardSlot.Frame, "Summon_ShopSquad", {
		Name = "SeriesRewardIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.80, 0.80),
		DropShadow = false,
		ZIndex = 49,
	})

	local bonusLabel = Instance.new("TextLabel")
	bonusLabel.Position = UDim2.fromOffset(60, 7)
	bonusLabel.Size = UDim2.new(1, -254, 0, 20)
	bonusLabel.BackgroundTransparency = 1
	bonusLabel.Font = UITheme.Fonts.Primary
	bonusLabel.TextSize = UITheme.Typography.Scale.Body.Size
	bonusLabel.TextXAlignment = Enum.TextXAlignment.Left
	-- Text audit: dark-surface footer label = clean Secondary, no black text stroke.
	bonusLabel.TextColor3 = Palette.Text.Secondary
	bonusLabel.TextStrokeTransparency = 1
	bonusLabel.Text = "+15% Total Squad Damage Series Bonus (0/9)"
	bonusLabel.ZIndex = 47
	bonusLabel.Parent = footerPanel.Frame
	GlassPrimitives.ApplyTextConstraint(bonusLabel, 12, 18)

	local progBar = GlassPrimitives.CreateProgressBar(
		footerPanel.Frame,
		UDim2.new(1, -254, 0, 16),
		UDim2.fromOffset(60, 32),
		Palette.Accents.Gold.Base,
		47
	)

	UIComponents.BindHoverTooltip(seriesRewardSlot.Frame, function(): UIComponents.HoverTooltipSpec?
		local disc, tot = countAllDiscovered(UIComponents.GetProfile())
		return {
			Owner = seriesRewardSlot.Frame,
			Title = "Unit Index Milestone",
			Subtitle = string.format("Codex Completion: %d / %d", disc, math.max(1, tot)),
			SubtitleColor = Palette.Text.Gold,
			AccentColor = Palette.Accents.Gold.Base,
			IconKey = AnimeIcons.NavigationKeys.Index,
			Description = bonusLabel.Text,
			FooterText = if disc >= math.max(1, tot) then "All units discovered!" else "Discover all units to complete the Index.",
		}
	end)

	local claimBtn = GlassPrimitives.CreateGlassButton({
		Parent = footerPanel.Frame,
		Name = "ClaimSeriesBonusBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(184, 40),
		Text = "0/9 Unlocked",
		TextSize = UITheme.Typography.Scale.Body.Size,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UITheme.Radii.Button,
		ZIndex = 48,
		OnClick = function()
			if isClaiming then
				return
			end
			isClaiming = true
			task.spawn(function()
				local ok, res = pcall(function()
					return Remotes.GetFunction(Remotes.FunctionNames.ClaimSeriesIndexReward):InvokeServer(selectedSeries)
				end)
				isClaiming = false
				if ok and type(res) == "table" then
					local success = res.Success == true
					UIComponents.ShowToast(
						tostring(res.Message or (if success then "Bonus Unlocked!" else "Cannot claim")),
						if success then "Success" else "Warning"
					)
					playSFX(if success then "LevelUp" else "Error")
				else
					UIComponents.ShowToast("Failed to claim Index bonus.", "Error")
				end
			end)
		end,
	})
	local claimSheen = LivingUIMotion.AttachSpecularSheen(claimBtn.Button, UITheme.Effects.Motion.Sheen, 0.28)
	claimSheen.Visible = false
	-- Text audit: gold primary CTA text = OnAccent ink on the light gold fill,
	-- stroke fully transparent, no contextual UIStroke on text (Bible §1.4/§2.6).
	claimBtn.Button.TextColor3 = Palette.Text.OnAccent
	claimBtn.Button.TextStrokeTransparency = 1

	local function updateVisibleIndexViewports()
		if not isPanelVisible or scroll.AbsoluteSize.Y <= 1 then
			return
		end
		local viewTop = scroll.AbsolutePosition.Y - scroll.AbsoluteSize.Y * 0.15
		local viewBottom = scroll.AbsolutePosition.Y + scroll.AbsoluteSize.Y * 1.15
		local mountedCount = 0

		for _, card in ipairs(orderedCards) do
			if not card.IsUnlocked then
				if card.Attached then
					card.Attached = false
					clearViewportChildren(card.PortraitHolder)
				end
			else
				local h = card.PortraitHolder
				if h.Parent then
					local top = h.AbsolutePosition.Y
					local bot = top + h.AbsoluteSize.Y
					local inWin = (bot >= viewTop) and (top <= viewBottom)
					if not inWin and card.Attached then
						card.Attached = false
						clearViewportChildren(h)
					end
				end
			end
		end

		for _, card in ipairs(orderedCards) do
			if card.IsUnlocked and card.Attached then
				mountedCount += 1
			end
		end

		for _, card in ipairs(orderedCards) do
			if card.IsUnlocked and not card.Attached and mountedCount < MAX_INDEX_VIEWPORTS then
				local h = card.PortraitHolder
				if h.Parent then
					local top = h.AbsolutePosition.Y
					local bot = top + h.AbsoluteSize.Y
					local inWin = (bot >= viewTop) and (top <= viewBottom)
					if inWin then
						card.Attached = true
						mountedCount += 1
						clearViewportChildren(h)
						pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, h, card.UnitId, false)
					end
				end
			end
		end
	end

	local function applyIndexCardState(cached: CachedIndexCard, def: Types.UnitDefinition, isUnlocked: boolean)
		local isMythicOrCraft = isUnlocked and (def.Rarity == "Mythical" or def.Rarity == "Craft")
		cached.IsUnlocked = isUnlocked
		cached.CardPanel.Frame.BackgroundColor3 = if isUnlocked then Palette.Surfaces.Card else Palette.Surfaces.InsetDeep
		cached.RarityStroke.Stroke.Enabled = true
		cached.RarityStroke.SetRarity(if isUnlocked then def.Rarity else Palette.Surfaces.Divider, false, cached.PhaseDeg)
		GlassPrimitives.SetRadialSpotlightColor(cached.Spotlight, if isUnlocked then getRarityAccent(def.Rarity) else Palette.Surfaces.Divider)

		cached.Attached = false
		clearViewportChildren(cached.PortraitHolder)
		if not isUnlocked then
			AnimeIcons.CreateImage(cached.PortraitHolder, "Icon_IndexLocked", {
				Name = "IndexLockedAI",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.72, 0.72),
				Tint = Palette.Surfaces.Edge,
				ImageTransparency = 0.16,
				DropShadow = false,
				ZIndex = 50,
			})
		end

		cached.NameLabel.TextColor3 = if isUnlocked then Palette.Text.Primary else Palette.Text.Muted
		cached.NameLabel.Text = if isUnlocked then def.Name else "???"
		GlassPrimitives.ApplyMythicTitleGradient(cached.NameLabel, isMythicOrCraft, cached.TitlePhaseDeg)

		cached.RarityLabel.TextColor3 = if isUnlocked then getRarityAccent(def.Rarity) else Palette.Text.Muted
		cached.RarityLabel.Text = if isUnlocked then string.upper(def.Rarity) else "LOCKED"
		cached.StatusPanel.Frame.Visible = false
		cached.StatusPanel.Stroke.Enabled = false
	end

	local function refresh(profile: Types.PlayerProfileData?)
		if not isPanelVisible then
			return
		end

		local units = getAllBaseIndexUnits()
		local discoveredMap = if profile and profile.DiscoveredIndex then profile.DiscoveredIndex else {}
		local claimedMap = if profile and profile.ClaimedSeriesIndexRewards then profile.ClaimedSeriesIndexRewards else {}
		local alreadyClaimed = (claimedMap :: { [string]: boolean })[selectedSeries] == true

		local unlockBits: { string } = table.create(#units)
		local discCount = 0
		for idx, def in ipairs(units) do
			local isUnlocked = discoveredMap[def.Id] == true
			if isUnlocked then
				discCount += 1
			end
			unlockBits[idx] = if isUnlocked then "1" else "0"
		end

		local renderKey = string.format(
			"ALL|%s|%s",
			if alreadyClaimed then "1" else "0",
			table.concat(unlockBits, "")
		)

		if renderedUnified and lastRenderedKey == renderKey then
			return
		end
		lastRenderedKey = renderKey

		local activeSeriesAccent = Palette.Accents.Gold.Base
		GlassPrimitives.SetRadialSpotlightColor(seriesRewardSpotlight, activeSeriesAccent)

		if not renderedUnified then
			table.clear(activeCardsByUnitId)
			table.clear(orderedCards)
			table.clear(sectionGrids)
			table.clear(rarityCountLabels)
			clearChildren(scroll)
			scroll.CanvasPosition = Vector2.zero
			renderedUnified = true

			-- Unified rarity-sorted grid (highest rarity first) so every row fills cleanly with zero dead horizontal void
			local sortedUnits: { Types.UnitDefinition } = {}
			for rIdx = #RARITY_ORDER, 1, -1 do
				local rName = RARITY_ORDER[rIdx]
				for _, def in ipairs(units) do
					if def.Rarity == rName then
						table.insert(sortedUnits, def)
					end
				end
			end

			local globalCardIdx = 0
			local sectionWrap = Instance.new("Frame")
			sectionWrap.Name = "UnifiedCodexSection"
			sectionWrap.Size = UDim2.new(1, 0, 0, 0)
			sectionWrap.AutomaticSize = Enum.AutomaticSize.Y
			sectionWrap.BackgroundTransparency = 1
			sectionWrap.LayoutOrder = 1
			sectionWrap.ZIndex = 46
			sectionWrap.Parent = scroll

			local secGrid = Instance.new("UIGridLayout")
			secGrid.CellSize = currentCellSize
			secGrid.CellPadding = UDim2.fromOffset(10, 10)
			secGrid.SortOrder = Enum.SortOrder.LayoutOrder
			secGrid.Parent = sectionWrap
			table.insert(sectionGrids, secGrid)

			local secGridHost = sectionWrap
			if true then
				for localIdx, def in ipairs(sortedUnits) do
					globalCardIdx += 1
					local isUnlocked = discoveredMap[def.Id] == true
					local isMythicOrCraft = isUnlocked and (def.Rarity == "Mythical" or def.Rarity == "Craft")

					local row = math.floor((globalCardIdx - 1) / 4)
					local col = (globalCardIdx - 1) % 4
					local titlePhase = (row * 175 + col * 37) % 360
					local borderPhase = (titlePhase + 115) % 360

					local cardPanel = GlassPrimitives.CreateGlassPanel(secGridHost, {
						Name = "IndexCard_" .. def.Id,
						Size = currentCellSize,
						LayoutOrder = localIdx,
						BackgroundColor = if isUnlocked then Palette.Surfaces.Card else Palette.Surfaces.InsetDeep,
						BackgroundTransparency = 0.34,
						CornerRadius = UITheme.Radii.Slot,
						StrokeThickness = 0,
						StrokeTransparency = 1,
						ClipsDescendants = true,
						ZIndex = 47,
					})
				cardPanel.Stroke.Enabled = false

				-- Star Rail card frame: static thin 1px rarity-colored border, no living gradient sweep
				local rStroke = GlassPrimitives.AttachRarityStroke(
					cardPanel.Frame,
					if isUnlocked then def.Rarity else Palette.Surfaces.Divider,
					UITheme.Metrics.StrokeHairline,
					borderPhase
				)
				rStroke.SetRarity(if isUnlocked then def.Rarity else Palette.Surfaces.Divider, false, borderPhase)
				GlassPrimitives.AttachHoverScale(cardPanel.Frame, rStroke.Stroke, 1.03)

				-- Edge-to-edge portrait well (HSR Data Bank / Solo Leveling Codex style — no inner double-box border)
				local slotFrame = Instance.new("Frame")
				slotFrame.Position = UDim2.fromOffset(0, 0)
				slotFrame.Size = UDim2.new(1, 0, 0.74, 0)
				slotFrame.BackgroundColor3 = Palette.Surfaces.Slot
				slotFrame.BackgroundTransparency = if isUnlocked then 0.18 else 0.42
				slotFrame.BorderSizePixel = 0
				slotFrame.ClipsDescendants = true
				slotFrame.ZIndex = 48
				slotFrame.Parent = cardPanel.Frame

				local spotlight = GlassPrimitives.CreateRadialSpotlight(
					slotFrame,
					if isUnlocked then getRarityAccent(def.Rarity) else Palette.Surfaces.Divider,
					49,
					if isUnlocked then 0.80 else 0.94,
					0.48
				)

				-- Smooth bottom dark vignette blending portrait seamlessly into text zone
				local vignette = Instance.new("Frame")
				vignette.AnchorPoint = Vector2.new(0, 1)
				vignette.Position = UDim2.fromScale(0, 1)
				vignette.Size = UDim2.new(1, 0, 0.40, 0)
				vignette.BackgroundColor3 = Palette.Surfaces.Track
				vignette.BorderSizePixel = 0
				vignette.ZIndex = 51
				vignette.Parent = slotFrame
				local vigGrad = Instance.new("UIGradient")
				vigGrad.Rotation = UITheme.Gradients.ScrimBottom.Rotation
				vigGrad.Color = UITheme.Gradients.ScrimBottom.Color
				vigGrad.Transparency = UITheme.Gradients.ScrimBottom.Transparency
				vigGrad.Parent = vignette

				-- Subtle bottom rarity glow on unlocked cards (Star Rail card treatment)
				if isUnlocked then
					local botGlow = Instance.new("Frame")
					botGlow.Name = "RarityBottomGlow"
					botGlow.AnchorPoint = Vector2.new(0, 1)
					botGlow.Position = UDim2.fromScale(0, 1)
					botGlow.Size = UDim2.new(1, 0, 0, 10)
					botGlow.BackgroundColor3 = getRarityAccent(def.Rarity)
					botGlow.BorderSizePixel = 0
					botGlow.ZIndex = 48
					botGlow.Parent = cardPanel.Frame
					local glowGrad = Instance.new("UIGradient")
					glowGrad.Rotation = 90
					glowGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 1.0),
						NumberSequenceKeypoint.new(1.0, 0.6),
					})
					glowGrad.Parent = botGlow
				end

				local portraitHolder = Instance.new("Frame")
				portraitHolder.Size = UDim2.fromScale(1, 1)
				portraitHolder.BackgroundTransparency = 1
				portraitHolder.ClipsDescendants = true
				portraitHolder.ZIndex = 50
				portraitHolder.Parent = slotFrame

				if not isUnlocked then
					AnimeIcons.CreateImage(portraitHolder, "Icon_IndexLocked", {
						Name = "IndexLockedAI",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(0.72, 0.72),
						Tint = Palette.Surfaces.Edge,
						ImageTransparency = 0.16,
						DropShadow = false,
						ZIndex = 50,
					})
				end

				-- Bottom 28%: Unit Name + Rarity (clean, no redundant UNLOCKED spam)
				local nameLbl = Instance.new("TextLabel")
				nameLbl.Position = UDim2.new(0, 8, 0.74, 0)
				nameLbl.Size = UDim2.new(1, -16, 0, 22)
				nameLbl.BackgroundTransparency = 1
				nameLbl.Font = UITheme.Fonts.Primary
				nameLbl.TextSize = UITheme.Typography.Scale.Body.Size
				nameLbl.TextXAlignment = Enum.TextXAlignment.Center
				nameLbl.TextColor3 = if isUnlocked then Palette.Text.Primary else Palette.Text.Muted
				nameLbl.Text = if isUnlocked then def.Name else "???"
				nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
				nameLbl.ZIndex = 49
				nameLbl.Parent = cardPanel.Frame
				-- Text audit: card names are clean Primary (unlocked) / Muted (locked) on
				-- the dark card surface, no heavy black stroke; Mythical/Craft keep their
				-- rarity name gradient fill (Bible §4.8).
				nameLbl.TextStrokeTransparency = 1
				GlassPrimitives.ApplyTextConstraint(nameLbl, 11, 16)
				GlassPrimitives.ApplyMythicTitleGradient(nameLbl, isMythicOrCraft, titlePhase)

				local rarLbl = Instance.new("TextLabel")
				rarLbl.Position = UDim2.new(0, 8, 0.74, 24)
				rarLbl.Size = UDim2.new(1, -16, 0, 16)
				rarLbl.BackgroundTransparency = 1
				rarLbl.Font = UITheme.Fonts.Secondary
				rarLbl.TextSize = UITheme.Typography.Scale.Caption.Size
				rarLbl.TextXAlignment = Enum.TextXAlignment.Center
				rarLbl.TextColor3 = if isUnlocked then getRarityAccent(def.Rarity) else Palette.Text.Muted
				rarLbl.Text = if isUnlocked then string.upper(def.Rarity) else "LOCKED"
				rarLbl.ZIndex = 49
				rarLbl.Parent = cardPanel.Frame

				local statusPanel = GlassPrimitives.CreateGlassPanel(cardPanel.Frame, {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -8),
					Size = UDim2.fromOffset(96, 20),
					BackgroundColor = UITheme.TintedSurface(Palette.Accents.Green, 0.3),
					BackgroundTransparency = 0.16,
					CornerRadius = UITheme.Radii.Chip,
					StrokeColor = Palette.Text.Green,
					StrokeThickness = 0,
					StrokeTransparency = 1,
					ZIndex = 49,
				})
				statusPanel.Frame.Visible = false
				local statusLbl = Instance.new("TextLabel")
				statusLbl.Size = UDim2.fromScale(1, 1)
				statusLbl.BackgroundTransparency = 1
				statusLbl.Font = UITheme.Fonts.Secondary
				statusLbl.TextSize = UITheme.Typography.Scale.Micro.Size
				statusLbl.TextColor3 = Palette.Text.Green
				statusLbl.Text = "UNLOCKED"
				statusLbl.ZIndex = 50
				statusLbl.Parent = statusPanel.Frame

				local cached: CachedIndexCard = {
					UnitId = def.Id,
					Card = cardPanel.Frame,
					CardPanel = cardPanel,
					RarityStroke = rStroke,
					Spotlight = spotlight,
					PhaseDeg = borderPhase,
					TitlePhaseDeg = titlePhase,
					PortraitHolder = portraitHolder,
					NameLabel = nameLbl,
					RarityLabel = rarLbl,
					StatusLabel = statusLbl,
					StatusPanel = statusPanel,
					IsUnlocked = isUnlocked,
					Attached = false,
				}
				activeCardsByUnitId[def.Id] = cached
				table.insert(orderedCards, cached)

				UIComponents.BindHoverTooltip(cardPanel.Frame, function(): UIComponents.HoverTooltipSpec?
					local sCfg = (GameConfig.SeriesInfo :: { [string]: any })[def.Series]
					local sName = if sCfg then sCfg.DisplayName else def.Series
					if cached.IsUnlocked then
						return {
							Owner = cardPanel.Frame,
							Title = def.Name,
							Subtitle = string.format("%s  |  %s", string.upper(def.Rarity), sName),
							SubtitleColor = getRarityAccent(def.Rarity),
							AccentColor = getRarityAccent(def.Rarity),
							PreviewUnitId = def.Id,
							Description = string.format(
								"Passive: %s (%s)\nSkill: %s (%s %.2fx)",
								def.PassiveName,
								formatPassiveSummary(def),
								def.SkillName,
								def.SkillTarget,
								def.SkillMultiplier
							),
							Tags = {
								{ Text = string.upper(def.Rarity), Color = getRarityAccent(def.Rarity) },
							},
							Stats = {
								{ Label = "DMG", Value = AnimeTheme.FormatCompact(def.BaseDamage), Color = Palette.Text.Red },
								{ Label = "HP", Value = AnimeTheme.FormatCompact(def.BaseHP), Color = Palette.Text.Green },
								{ Label = "SPD", Value = string.format("%.1f", def.BaseSpeed), Color = Palette.Text.Cyan },
							},
						}
					end
					return {
						Owner = cardPanel.Frame,
						Title = "???",
						Subtitle = string.format("%s  •  UNDISCOVERED", string.upper(def.Rarity)),
						SubtitleColor = getRarityAccent(def.Rarity),
						AccentColor = Palette.Text.Muted,
						IconKey = "Icon_IndexLocked",
						Description = "Summon or unlock this hero to register them in the Codex and progress the series completion bonus.",
						Tags = {
							{ Text = sName, Color = activeSeriesAccent },
							{ Text = "LOCKED", Color = Palette.Text.Muted },
						},
						FooterText = "Status: Undiscovered",
					}
				end)
				end
			end
			updateIndexGridCellSize()
		else
			for _, def in ipairs(units) do
				local isUnlocked = discoveredMap[def.Id] == true
				local cached = activeCardsByUnitId[def.Id]
				if cached and cached.IsUnlocked ~= isUnlocked then
					applyIndexCardState(cached, def, isUnlocked)
				end
			end
		end

		-- Update per-rarity section discovery counters
		local rDiscCounts: { [string]: number } = {}
		local rTotCounts: { [string]: number } = {}
		for _, def in ipairs(units) do
			rTotCounts[def.Rarity] = (rTotCounts[def.Rarity] or 0) + 1
			if discoveredMap[def.Id] == true then
				rDiscCounts[def.Rarity] = (rDiscCounts[def.Rarity] or 0) + 1
			end
		end
		for rName, lbl in pairs(rarityCountLabels) do
			if lbl.Parent then
				lbl.Text = string.format("%d/%d", rDiscCounts[rName] or 0, rTotCounts[rName] or 0)
			end
		end

		updateVisibleIndexViewports()
		task.defer(updateVisibleIndexViewports)

		local totalCount = math.max(1, #units)
		progBar.SetProgress(discCount / totalCount)
		progBar.SetFillColor(if discCount >= totalCount then Palette.Text.Green else activeSeriesAccent)
		bonusLabel.Text = string.format("Unit Index Progress (%d / %d Discovered)", discCount, totalCount)

		if alreadyClaimed then
			claimBtn.SetText("ACTIVE")
			claimBtn.SetEnabled(false)
			claimSheen.Visible = false
		elseif discCount >= totalCount then
			claimBtn.SetText("CLAIM BONUS")
			claimBtn.SetPreset("Gold")
			claimBtn.SetEnabled(true)
			claimSheen.Visible = true
		else
			claimBtn.SetText(string.format("%d/%d Unlocked", discCount, totalCount))
			claimBtn.SetEnabled(false)
			claimSheen.Visible = false
		end
	end

	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(updateVisibleIndexViewports)
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateVisibleIndexViewports)

	return {
		Root = root,
		SetVisible = function(visible: boolean)
			isPanelVisible = visible
			root.Visible = visible
			if visible then
				refresh(UIComponents.GetProfile())
			else
				UIComponents.HideHoverTooltip()
				table.clear(activeCardsByUnitId)
				table.clear(orderedCards)
				table.clear(sectionGrids)
				table.clear(rarityCountLabels)
				renderedUnified = false
				lastRenderedKey = ""
				clearChildren(scroll)
			end
		end,
		SetSeries = function(_series: Types.AnimeSeries)
			if isPanelVisible then
				refresh(UIComponents.GetProfile())
			end
		end,
		Refresh = function(profile: Types.PlayerProfileData?)
			if isPanelVisible then
				refresh(profile)
			end
		end,
	}
end

return IndexTabPanel
