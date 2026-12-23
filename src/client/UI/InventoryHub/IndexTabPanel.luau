--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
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
	{ Series = "DragonBall", DisplayLabel = "Dragon Ball", Accent = Color3.fromHex("#FACC15"), ActiveBg = Color3.fromHex("#261907") },
	{ Series = "OnePiece", DisplayLabel = "One Piece", Accent = Color3.fromHex("#38BDF8"), ActiveBg = Color3.fromHex("#081D2E") },
	{ Series = "JujutsuKaisen", DisplayLabel = "Jujutsu Kaisen", Accent = Color3.fromHex("#C084FC"), ActiveBg = Color3.fromHex("#1E0E32") },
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

local MAX_INDEX_VIEWPORTS = 14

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

local function getBaseUnitsForSeries(series: Types.AnimeSeries): { Types.UnitDefinition }
	local list: { Types.UnitDefinition } = {}
	local seenIds: { [string]: boolean } = {}
	for _, def in pairs(GameConfig.Units) do
		if def.Series == series and def.IsBaseIndexUnit == true and not seenIds[def.Id] then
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

local function countDiscoveredInSeries(series: Types.AnimeSeries, profile: Types.PlayerProfileData?): (number, number)
	local units = getBaseUnitsForSeries(series)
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
	local renderedSeries: Types.AnimeSeries? = nil
	local lastRenderedKey = ""
	local activeCardsByUnitId: { [string]: CachedIndexCard } = {}
	local orderedCards: { CachedIndexCard } = {}
	local tabButtons: { [Types.AnimeSeries]: GlassPrimitives.GlassButtonHandle } = {}

	-- Top Series Filter Bar (14px clean margins)
	local topBar = GlassPrimitives.CreateGlassPanel(root, {
		Name = "IndexSeriesBar",
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 0, 48),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local tabContainer = Instance.new("Frame")
	tabContainer.Position = UDim2.fromOffset(14, 7)
	tabContainer.Size = UDim2.new(1, -28, 1, -14)
	tabContainer.BackgroundTransparency = 1
	tabContainer.ZIndex = 46
	tabContainer.Parent = topBar.Frame

	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 10)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = tabContainer

	-- Center 4-5 Column Vertical Portrait Grid Panel (Anime Vanguards style)
	local gridPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "IndexGridPanel",
		Position = UDim2.fromOffset(14, 64),
		Size = UDim2.new(1, -28, 1, -142),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(14, 14)
	scroll.Size = UDim2.new(1, -28, 1, -28)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 46
	scroll.Parent = gridPanel.Frame
	GlassPrimitives.StyleScrollFrame(scroll)

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(220, 240)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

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
		local availW = (rawW / uiScaleVal) - 18
		local cols = 5
		local padX = 10
		local cellW = math.floor((availW - padX * (cols - 1)) / cols)
		cellW = math.clamp(cellW, 150, 290)
		local cellH = math.floor(cellW * 1.12)
		grid.CellSize = UDim2.fromOffset(cellW, cellH)
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateIndexGridCellSize)
	task.defer(updateIndexGridCellSize)

	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop = UDim.new(0, 4)
	gPad.PaddingBottom = UDim.new(0, 8)
	gPad.PaddingLeft = UDim.new(0, 4)
	gPad.PaddingRight = UDim.new(0, 4)
	gPad.Parent = scroll

	-- Bottom Series Bonus Progress & Claim Footer
	local footerPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "IndexFooterPanel",
		Position = UDim2.new(0, 14, 1, -70),
		Size = UDim2.new(1, -28, 0, 56),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	-- Milestone Series Reward Slot (iridescent rotating border + radial spotlight + tooltip)
	local seriesRewardSlot = GlassPrimitives.CreateGlassPanel(footerPanel.Frame, {
		Name = "SeriesMilestoneRewardSlot",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(38, 38),
		BackgroundColor = Color3.fromHex("#08080D"),
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = Color3.new(1, 1, 1),
		StrokeThickness = 2.0,
		StrokeTransparency = 0,
		ClipsDescendants = true,
		ZIndex = 47,
	})
	LivingUIMotion.AttachRotatingGradient(seriesRewardSlot.Stroke, LivingUIMotion.Palettes.IridescentSlot, 50, 0)
	local seriesRewardSpotlight = GlassPrimitives.CreateRadialSpotlight(seriesRewardSlot.Frame, AnimeTheme.Colors.Index.Neon, 48, 0.90, 0.50)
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
	bonusLabel.Font = Enum.Font.BuilderSansExtraBold
	bonusLabel.TextSize = 17
	bonusLabel.TextXAlignment = Enum.TextXAlignment.Left
	bonusLabel.TextColor3 = AnimeTheme.Colors.TextGold
	bonusLabel.Text = "+15% Total Squad Damage Series Bonus (0/9)"
	bonusLabel.ZIndex = 47
	bonusLabel.Parent = footerPanel.Frame
	GlassPrimitives.ApplyTextConstraint(bonusLabel, 12, 18)
	GlassPrimitives.ApplyTextStroke(bonusLabel, 1.8)

	local progBar = GlassPrimitives.CreateProgressBar(
		footerPanel.Frame,
		UDim2.new(1, -254, 0, 16),
		UDim2.fromOffset(60, 32),
		AnimeTheme.Colors.Index.Neon,
		47
	)

	UIComponents.BindHoverTooltip(seriesRewardSlot.Frame, function(): UIComponents.HoverTooltipSpec?
		local seriesCfg = (GameConfig.SeriesInfo :: { [string]: any })[selectedSeries]
		local disc, tot = countDiscoveredInSeries(selectedSeries, UIComponents.GetProfile())
		local displayName = if seriesCfg then seriesCfg.DisplayName else selectedSeries
		return {
			Owner = seriesRewardSlot.Frame,
			Title = displayName .. " Series Milestone",
			Subtitle = string.format("Codex Completion: %d / %d", disc, math.max(1, tot)),
			SubtitleColor = AnimeTheme.Colors.TextGold,
			AccentColor = AnimeTheme.Colors.Index.Neon,
			IconKey = AnimeIcons.NavigationKeys.Index,
			Description = bonusLabel.Text,
			FooterText = if disc >= math.max(1, tot) then "Milestone Complete — Claim permanent squad buff!" else "Discover all base units in this series to claim.",
		}
	end)

	local claimBtn = GlassPrimitives.CreateGlassButton({
		Parent = footerPanel.Frame,
		Name = "ClaimSeriesBonusBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(184, 40),
		Text = "0/9 Unlocked",
		TextSize = 16,
		Preset = "Green",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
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
	local claimSheen = LivingUIMotion.AttachSpecularSheen(claimBtn.Button, 3.2, 0.28)
	claimSheen.Visible = false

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
		local rPal = GlassPrimitives.GetRarityColors(def.Rarity)
		local isMythicOrCraft = isUnlocked and (def.Rarity == "Mythical" or def.Rarity == "Craft")
		local isSecret = isUnlocked and (def.Rarity == "Secret")
		cached.IsUnlocked = isUnlocked
		cached.CardPanel.Frame.BackgroundColor3 = if isUnlocked then rPal.CardBg else Color3.fromHex("#08080D")
		cached.RarityStroke.Stroke.Enabled = true
		cached.RarityStroke.SetRarity(if isUnlocked then def.Rarity else Color3.fromHex("#2D2D3A"), false, cached.PhaseDeg)
		GlassPrimitives.SetRadialSpotlightColor(cached.Spotlight, if isUnlocked then rPal.Main else Color3.fromHex("#2D2D3A"))

		cached.Attached = false
		clearViewportChildren(cached.PortraitHolder)
		if not isUnlocked then
			AnimeIcons.CreateImage(cached.PortraitHolder, "Icon_IndexLocked", {
				Name = "IndexLockedAI",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.72, 0.72),
				Tint = Color3.fromRGB(58, 66, 88),
				ImageTransparency = 0.16,
				DropShadow = false,
				ZIndex = 50,
			})
		end

		cached.NameLabel.TextColor3 = if isSecret
			then Color3.fromHex("#FFE4E6")
			elseif isUnlocked then AnimeTheme.Colors.TextPrimary
			else AnimeTheme.Colors.TextMuted
		cached.NameLabel.Text = if isUnlocked then def.Name else "???"
		GlassPrimitives.ApplyMythicTitleGradient(cached.NameLabel, isMythicOrCraft, cached.TitlePhaseDeg)

		cached.RarityLabel.TextColor3 = if isUnlocked then rPal.Main else AnimeTheme.Colors.TextMuted
		cached.RarityLabel.Text = if isUnlocked then string.upper(def.Rarity) else "LOCKED"
		cached.StatusPanel.Frame.Visible = false
		cached.StatusPanel.Stroke.Enabled = false
	end

	local function refresh(profile: Types.PlayerProfileData?)
		if not isPanelVisible then
			return
		end

		local units = getBaseUnitsForSeries(selectedSeries)
		local discoveredMap = if profile and profile.DiscoveredIndex then profile.DiscoveredIndex else {}
		local claimedMap = if profile and profile.ClaimedSeriesIndexRewards then profile.ClaimedSeriesIndexRewards else {}
		local alreadyClaimed = (claimedMap :: { [string]: boolean })[selectedSeries] == true

		local tabSigParts: { string } = {}
		local tabDiscCounts: { [Types.AnimeSeries]: number } = {}
		local tabTotCounts: { [Types.AnimeSeries]: number } = {}
		for _, info in ipairs(SERIES_TABS) do
			local disc, tot = countDiscoveredInSeries(info.Series, profile)
			tabDiscCounts[info.Series] = disc
			tabTotCounts[info.Series] = tot
			table.insert(tabSigParts, info.Series .. ":" .. tostring(disc) .. "/" .. tostring(tot))
		end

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
			"%s|%s|%s|%s",
			selectedSeries,
			if alreadyClaimed then "1" else "0",
			table.concat(tabSigParts, ","),
			table.concat(unlockBits, "")
		)

		if renderedSeries == selectedSeries and lastRenderedKey == renderKey then
			return
		end
		lastRenderedKey = renderKey

		local activeSeriesAccent = AnimeTheme.Colors.Index.Neon
		for _, info in ipairs(SERIES_TABS) do
			local btn = tabButtons[info.Series]
			if btn then
				local disc = tabDiscCounts[info.Series] or 0
				local tot = tabTotCounts[info.Series] or 0
				btn.SetText(string.format("%s (%d/%d)", info.DisplayLabel, disc, math.max(9, tot)))
				if info.Series == selectedSeries then
					activeSeriesAccent = info.Accent
					btn.SetAccent(info.ActiveBg, info.Accent, nil, 1.8, 0.06, Color3.new(1, 1, 1), 0.08)
				else
					btn.SetAccent(Color3.fromHex("#0B0B10"), info.Accent:Lerp(Color3.fromHex("#2D2D3A"), 0.55), nil, 1.2, 0.45, info.Accent:Lerp(Color3.fromHex("#CBD5E1"), 0.45), 0.22)
				end
			end
		end
		GlassPrimitives.SetRadialSpotlightColor(seriesRewardSpotlight, activeSeriesAccent)

		if renderedSeries ~= selectedSeries then
			table.clear(activeCardsByUnitId)
			table.clear(orderedCards)
			clearChildren(scroll)
			scroll.CanvasPosition = Vector2.zero
			renderedSeries = selectedSeries

			for idx, def in ipairs(units) do
				local isUnlocked = discoveredMap[def.Id] == true
				local rPal = GlassPrimitives.GetRarityColors(def.Rarity)
				local isMythicOrCraft = isUnlocked and (def.Rarity == "Mythical" or def.Rarity == "Craft")
				local isSecret = isUnlocked and (def.Rarity == "Secret")

				-- Staggered phase: Row 2 runs +175 deg offset from Row 1; Border runs +115 deg ahead of Title
				local row = math.floor((idx - 1) / 4)
				local col = (idx - 1) % 4
				local titlePhase = (row * 175 + col * 37) % 360
				local borderPhase = (titlePhase + 115) % 360

				local cardPanel = GlassPrimitives.CreateGlassPanel(scroll, {
					Name = "IndexCard_" .. def.Id,
					Size = UDim2.fromOffset(170, 195),
					LayoutOrder = idx,
					BackgroundColor = if isUnlocked then rPal.CardBg else Color3.fromHex("#08080D"),
					BackgroundTransparency = 0.08,
					CornerRadius = UDim.new(0, 8),
					StrokeThickness = 0,
					StrokeTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 47,
				})
				cardPanel.Stroke.Enabled = false

				-- Living Mythical/Craft rainbow OR static Blood-Crimson Secret (#DC2626 2px + #450A0A->#120305)
				local rStroke = GlassPrimitives.AttachRarityStroke(
					cardPanel.Frame,
					if isUnlocked then def.Rarity else Color3.fromHex("#2D2D3A"),
					1.8,
					borderPhase
				)
				GlassPrimitives.AttachHoverScale(cardPanel.Frame, rStroke.Stroke, 1.03)

				-- Top 72%: Rarity-tinted portrait well with centered radial spotlight
				local slotFrame = Instance.new("Frame")
				slotFrame.Position = UDim2.fromOffset(8, 8)
				slotFrame.Size = UDim2.new(1, -16, 0.72, -10)
				slotFrame.BackgroundColor3 = Color3.fromHex("#08080D")
				slotFrame.BackgroundTransparency = 0.25
				slotFrame.BorderSizePixel = 0
				slotFrame.ClipsDescendants = true
				slotFrame.ZIndex = 48
				slotFrame.Parent = cardPanel.Frame

				local sCorner = Instance.new("UICorner")
				sCorner.CornerRadius = UDim.new(0, 6)
				sCorner.Parent = slotFrame

				local slotInnerStroke = Instance.new("UIStroke")
				slotInnerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				slotInnerStroke.Color = Color3.fromHex("#2D2D3A")
				slotInnerStroke.Thickness = 1.0
				slotInnerStroke.Transparency = 0.45
				slotInnerStroke.Parent = slotFrame

				local spotlight = GlassPrimitives.CreateRadialSpotlight(
					slotFrame,
					if isUnlocked then rPal.Main else Color3.fromHex("#2D2D3A"),
					49,
					0.88,
					0.48
				)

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
						Tint = Color3.fromRGB(58, 66, 88),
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
				nameLbl.Font = Enum.Font.BuilderSansExtraBold
				nameLbl.TextSize = 15
				nameLbl.TextXAlignment = Enum.TextXAlignment.Center
				nameLbl.TextColor3 = if isSecret
					then Color3.fromHex("#FFE4E6")
					elseif isUnlocked then AnimeTheme.Colors.TextPrimary
					else AnimeTheme.Colors.TextMuted
				nameLbl.Text = if isUnlocked then def.Name else "???"
				nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
				nameLbl.ZIndex = 49
				nameLbl.Parent = cardPanel.Frame
				GlassPrimitives.ApplyTextConstraint(nameLbl, 11, 16)
				GlassPrimitives.ApplyTextStroke(nameLbl, 1.8, Color3.fromHex("#000000"))
				GlassPrimitives.ApplyMythicTitleGradient(nameLbl, isMythicOrCraft, titlePhase)

				local rarLbl = Instance.new("TextLabel")
				rarLbl.Position = UDim2.new(0, 8, 0.74, 24)
				rarLbl.Size = UDim2.new(1, -16, 0, 16)
				rarLbl.BackgroundTransparency = 1
				rarLbl.Font = Enum.Font.BuilderSansBold
				rarLbl.TextSize = 12
				rarLbl.TextXAlignment = Enum.TextXAlignment.Center
				rarLbl.TextColor3 = if isUnlocked then rPal.Main else AnimeTheme.Colors.TextMuted
				rarLbl.Text = if isUnlocked then string.upper(def.Rarity) else "LOCKED"
				rarLbl.ZIndex = 49
				rarLbl.Parent = cardPanel.Frame

				local statusPanel = GlassPrimitives.CreateGlassPanel(cardPanel.Frame, {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -8),
					Size = UDim2.fromOffset(96, 20),
					BackgroundColor = Color3.fromRGB(8, 36, 20),
					BackgroundTransparency = 0.16,
					CornerRadius = UDim.new(0, 4),
					StrokeColor = AnimeTheme.Colors.TextGreen,
					StrokeThickness = 0,
					StrokeTransparency = 1,
					ZIndex = 49,
				})
				statusPanel.Frame.Visible = false
				local statusLbl = Instance.new("TextLabel")
				statusLbl.Size = UDim2.fromScale(1, 1)
				statusLbl.BackgroundTransparency = 1
				statusLbl.Font = Enum.Font.BuilderSansBold
				statusLbl.TextSize = 10
				statusLbl.TextColor3 = AnimeTheme.Colors.TextGreen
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
							SubtitleColor = rPal.Main,
							AccentColor = rPal.Main,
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
								{ Text = string.upper(def.Rarity), Color = rPal.Main },
							},
							Stats = {
								{ Label = "DMG", Value = AnimeTheme.FormatCompact(def.BaseDamage), Color = AnimeTheme.Colors.StatDMG },
								{ Label = "HP", Value = AnimeTheme.FormatCompact(def.BaseHP), Color = AnimeTheme.Colors.StatHP },
								{ Label = "SPD", Value = string.format("%.1f", def.BaseSpeed), Color = AnimeTheme.Colors.StatSPD },
							},
						}
					end
					return {
						Owner = cardPanel.Frame,
						Title = "???",
						Subtitle = string.format("%s  •  UNDISCOVERED", string.upper(def.Rarity)),
						SubtitleColor = rPal.Main,
						AccentColor = Color3.fromHex("#3F3F46"),
						IconKey = "Icon_IndexLocked",
						Description = "Summon or unlock this hero to register them in the Codex and progress the series completion bonus.",
						Tags = {
							{ Text = sName, Color = activeSeriesAccent },
							{ Text = "LOCKED", Color = Color3.fromHex("#9CA3AF") },
						},
						FooterText = "Status: Undiscovered",
					}
				end)
			end
		else
			for _, def in ipairs(units) do
				local isUnlocked = discoveredMap[def.Id] == true
				local cached = activeCardsByUnitId[def.Id]
				if cached and cached.IsUnlocked ~= isUnlocked then
					applyIndexCardState(cached, def, isUnlocked)
				end
			end
		end

		updateVisibleIndexViewports()
		task.defer(updateVisibleIndexViewports)

		local totalCount = math.max(1, #units)
		progBar.SetProgress(discCount / totalCount)
		progBar.SetFillColor(if discCount >= totalCount then AnimeTheme.Colors.TextGreen else activeSeriesAccent)

		local seriesCfg = (GameConfig.SeriesInfo :: { [string]: any })[selectedSeries]
		if seriesCfg and seriesCfg.IndexCompletionBonus then
			local b = seriesCfg.IndexCompletionBonus
			bonusLabel.Text = string.format(
				"%s: +%d%% DMG & +%d%% HP (%d/%d)",
				seriesCfg.DisplayName,
				math.floor(b.DamagePct * 100 + 0.5),
				math.floor(b.HPPct * 100 + 0.5),
				discCount,
				totalCount
			)
		else
			bonusLabel.Text = string.format("+15%% Squad DMG (%d/%d)", discCount, totalCount)
		end

		if alreadyClaimed then
			claimBtn.SetText("ACTIVE")
			claimBtn.SetEnabled(false)
			claimSheen.Visible = false
		elseif discCount >= totalCount then
			claimBtn.SetText("CLAIM BONUS")
			claimBtn.SetPreset("Green")
			claimBtn.SetEnabled(true)
			claimSheen.Visible = true
		else
			claimBtn.SetText(string.format("%d/%d Unlocked", discCount, totalCount))
			claimBtn.SetEnabled(false)
			claimSheen.Visible = false
		end
	end

	for idx, info in ipairs(SERIES_TABS) do
		tabButtons[info.Series] = GlassPrimitives.CreateGlassButton({
			Parent = tabContainer,
			Name = "IndexSeries_" .. info.Series,
			LayoutOrder = idx,
			Size = UDim2.fromOffset(192, 34),
			Text = info.DisplayLabel .. " (0/9)",
			TextSize = 15,
			FillColor = Color3.fromHex("#0B0B10"),
			BackgroundTransparency = 0.22,
			CornerRadius = UDim.new(0, 8),
			StrokeColor = info.Accent,
			StrokeThickness = 1.2,
			StrokeTransparency = 0.45,
			ZIndex = 47,
			OnClick = function()
				playSFX("Button")
				selectedSeries = info.Series
				refresh(UIComponents.GetProfile())
			end,
		})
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
				renderedSeries = nil
				lastRenderedKey = ""
				clearChildren(scroll)
			end
		end,
		SetSeries = function(series: Types.AnimeSeries)
			selectedSeries = series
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

