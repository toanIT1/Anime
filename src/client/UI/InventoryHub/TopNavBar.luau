--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local UITheme = require(script.Parent.Parent.UITheme)
local Palette = UITheme.Palette
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local GlassPrimitives = require(script.Parent.GlassPrimitives)

export type InventoryTabId = "Units" | "Items" | "Index" | "Achievements"

export type TopNavBarHandle = {
	Root: Frame,
	SetActiveTab: (tabId: InventoryTabId) -> (),
	UpdateBadges: (profile: Types.PlayerProfileData?) -> (),
	GetBottomY: () -> number,
}

type TabSpec = {
	Id: InventoryTabId,
	Label: string,
	Subtitle: string,
	ArtKey: string,
	Accent: UITheme.AccentSpec,
	Width: number,
}

type TabBtnRef = {
	Spec: TabSpec,
	Button: TextButton,
	Icon: ImageLabel,
	Label: TextLabel,
	BadgeDot: Frame?,
}

local TopNavBar = {}

-- Shared motion recipes (Bible §4.7): tab switches, hovers and the close button
-- reuse the theme's Quint Out timings instead of inventing new numbers.
local TAB_SWITCH_INFO = TweenInfo.new(
	UITheme.Effects.Motion.TabSwitch,
	UITheme.Effects.Motion.EasingStyle,
	UITheme.Effects.Motion.EasingDirection
)
local HOVER_INFO = TweenInfo.new(
	UITheme.Effects.Motion.Hover,
	UITheme.Effects.Motion.EasingStyle,
	UITheme.Effects.Motion.EasingDirection
)
local LEAVE_INFO = TweenInfo.new(
	UITheme.Effects.Motion.Leave,
	UITheme.Effects.Motion.EasingStyle,
	UITheme.Effects.Motion.EasingDirection
)

-- Minimal Star Rail tab states (task spec): idle tabs are fully transparent,
-- hover lays a faint Surfaces.CardHover wash, and the active tab reads through
-- champagne gold text/icon plus the sliding 2px underline. No plate fills.
local TAB_IDLE_ICON_TRANSPARENCY = 0.25
local TAB_HOVER_FILL_TRANSPARENCY = 0.78
local UNDERLINE_THICKNESS = 2

local TAB_SPECS: { TabSpec } = {
	{
		Id = "Units",
		Label = "UNITS",
		Subtitle = "Units",
		-- TODO_ICON: TabUnitsStarRail
		ArtKey = "Units",
		Accent = Palette.Accents.Gold,
		Width = 134,
	},
	{
		Id = "Items",
		Label = "ITEMS",
		Subtitle = "Items",
		-- TODO_ICON: TabItemsStarRail
		ArtKey = "Nav_Inventory",
		Accent = Palette.Accents.Green,
		Width = 134,
	},
	{
		Id = "Index",
		Label = "INDEX",
		Subtitle = "Index",
		-- TODO_ICON: TabIndexStarRail
		ArtKey = "Index",
		Accent = Palette.Accents.Purple,
		Width = 134,
	},
	{
		Id = "Achievements",
		Label = if game:GetService("UserInputService").TouchEnabled then "AWARDS" else "ACHIEVEMENTS",
		Subtitle = "Achievements",
		-- TODO_ICON: TabAchieveStarRail
		ArtKey = "Achievements",
		Accent = Palette.Accents.Bronze,
		Width = 190,
	},
}

local TAB_SPECS_BY_ID: { [InventoryTabId]: TabSpec } = {}
for _, spec in ipairs(TAB_SPECS) do
	TAB_SPECS_BY_ID[spec.Id] = spec
end

function TopNavBar.GetTabGlowColor(tabId: InventoryTabId): Color3
	local spec = TAB_SPECS_BY_ID[tabId]
	return if spec then spec.Accent.Glow else Palette.Accents.Cyan.Glow
end

local ACHIEVEMENT_BRANCH_FIELDS: { { Branch: Types.AchievementBranch, Field: string } } = {
	{ Branch = "Playtime", Field = "PlaytimeSeconds" },
	{ Branch = "Kills", Field = "MonstersKilled" },
	{ Branch = "TowerFloor", Field = "HighestTowerFloor" },
	{ Branch = "Summons", Field = "TotalSummons" },
	{ Branch = "TowerBosses", Field = "TotalBossesCleared" },
}

local function hasClaimableAchievement(profile: Types.PlayerProfileData?): boolean
	if not profile or not profile.Achievements then
		return false
	end
	local ach = profile.Achievements
	local claimedTiers = ach.ClaimedTiers
	for _, entry in ipairs(ACHIEVEMENT_BRANCH_FIELDS) do
		local branchCfg = (GameConfig.Achievements :: { [string]: any })[entry.Branch]
		if branchCfg and branchCfg.Tiers then
			local claimed = if claimedTiers then (claimedTiers[entry.Branch] or 0) else 0
			local nextTier = branchCfg.Tiers[claimed + 1]
			local progress = (ach :: { [string]: any })[entry.Field]
			if nextTier and type(progress) == "number" and progress >= nextTier.Threshold then
				return true
			end
		end
	end
	return false
end

local function hasClaimableSeriesIndex(profile: Types.PlayerProfileData?): boolean
	if not profile then
		return false
	end
	local discoveredMap = profile.DiscoveredIndex or {}
	local claimedMap = (profile.ClaimedSeriesIndexRewards or {}) :: { [string]: boolean }
	for _, seriesId in ipairs(GameConfig.SeriesOrder) do
		if not claimedMap[seriesId] then
			local total = 0
			local unlocked = 0
			local seen: { [string]: boolean } = {}
			for _, def in pairs(GameConfig.Units) do
				if def.Series == seriesId and def.IsBaseIndexUnit == true and not seen[def.Id] then
					seen[def.Id] = true
					total += 1
					if discoveredMap[def.Id] == true then
						unlocked += 1
					end
				end
			end
			if total > 0 and unlocked >= total then
				return true
			end
		end
	end
	return false
end

local function createBadgeDot(parent: Instance, name: string, color: Color3, zIndex: number): Frame
	local dot = Instance.new("Frame")
	dot.Name = name
	-- Pinned to the tab icon's top-right corner so it stays attached now that the
	-- tab plates are gone and the buttons are fully transparent.
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -10, 0, 9)
	dot.Size = UDim2.fromOffset(9, 9)
	dot.BackgroundColor3 = color
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.ZIndex = zIndex
	dot.Parent = parent

	local c = Instance.new("UICorner")
	c.CornerRadius = UITheme.Radii.Pill
	c.Parent = dot

	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = UITheme.Effects.Bevel.Color
	s.Thickness = UITheme.Metrics.StrokeHairline
	s.Transparency = 0.2
	s.Parent = dot

	return dot
end

function TopNavBar.Create(
	parent: Instance,
	onSelectTab: (tabId: InventoryTabId) -> (),
	onClose: () -> (),
	onLayoutChanged: ((bottomY: number) -> ())?
): TopNavBarHandle
	local BAR_HEIGHT = 54

	local bar = Instance.new("Frame")
	bar.Name = "InventoryTopNavBar"
	bar.Position = UDim2.fromOffset(0, 6)
	bar.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
	bar.BackgroundColor3 = Palette.Surfaces.Glass
	bar.BackgroundTransparency = 0.1
	bar.BorderSizePixel = 0
	bar.ClipsDescendants = false
	bar.ZIndex = 50
	bar.Parent = parent
	local barGrad = Instance.new("UIGradient")
	barGrad.Rotation = UITheme.Gradients.Glass.Rotation
	barGrad.Color = UITheme.Gradients.Glass.Color
	barGrad.Parent = bar

	-- Bible §2.4: minimal header strip — the only bottom rule is a 1px
	-- Surfaces.Divider hairline. No gold bevel, no left accent bars (task spec).
	local headerDivider = Instance.new("Frame")
	headerDivider.Name = "HeaderHairline"
	headerDivider.AnchorPoint = Vector2.new(0, 1)
	headerDivider.Position = UDim2.fromScale(0, 1)
	headerDivider.Size = UDim2.new(1, 0, 0, UITheme.Metrics.StrokeHairline)
	headerDivider.BackgroundColor3 = Palette.Surfaces.Divider
	headerDivider.BorderSizePixel = 0
	headerDivider.ZIndex = 51
	headerDivider.Parent = bar

	-- Left ribbon title, shifted right past the Roblox CoreGui top-left pill (x >= 210).
	-- Restored M emblem + gold ribbon banner (AnimeTheme ribbon recipe): the banner
	-- art is tinted via a UIGradient (RibbonGold), the M emblem layers above it, and
	-- the INVENTORY label sits between them inside the ribbon. 200x48 keeps the
	-- ribbon inside BAR_HEIGHT (3 + 48 < 54) and clear of CenterTabsDock, which
	-- re-flows from titleBlock's right edge in layoutTopBarSlot.
	local titleBlock = Instance.new("Frame")
	titleBlock.Name = "TitleBlock"
	titleBlock.Position = UDim2.fromOffset(210, 3)
	titleBlock.Size = UDim2.fromOffset(246, 48)
	titleBlock.BackgroundTransparency = 1
	titleBlock.ZIndex = 52
	titleBlock.Parent = bar

	-- Gold ribbon banner: manifest art tinted with the RibbonGold gradient — no
	-- hardcoded colors, no drop shadow, Fit keeps the notched tails unclipped.
	local ribbonBanner = AnimeIcons.CreateImage(titleBlock, "Chrome_RibbonBanner", {
		Name = "RibbonBanner",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		DropShadow = false,
		ZIndex = 52,
	})
	local ribbonGrad = Instance.new("UIGradient")
	ribbonGrad.Rotation = UITheme.Gradients.RibbonGold.Rotation
	ribbonGrad.Color = UITheme.Gradients.RibbonGold.Color
	ribbonGrad.Parent = ribbonBanner

	-- M emblem layered on top of the banner (higher ZIndex), left of the title.
	local ribbonEmblem = AnimeIcons.CreateImage(titleBlock, "Chrome_RibbonEmblem", {
		Name = "RibbonEmblem",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		DropShadow = false,
		ZIndex = 56,
	})

	local currentBarY = 6
	local modalLayerRef = parent.Parent
	local uiScaleRef = if modalLayerRef then modalLayerRef:FindFirstChildOfClass("UIScale") else nil

	local layoutTopBarSlot: (() -> ())? = nil

	local function updateTopBarInset()
		local layerAbsX = if parent:IsA("GuiObject") then parent.AbsolutePosition.X else 0
		local minLeftX = 222
		local okInset, topbarRect = pcall(function()
			return (GuiService :: any).TopbarInset
		end)
		if okInset and typeof(topbarRect) == "Rect" and topbarRect.Min.X > 0 then
			minLeftX = math.max(minLeftX, math.ceil(topbarRect.Min.X) + 10)
		end
		local activeScale = 1
		if uiScaleRef and uiScaleRef.Scale > 0.1 then
			activeScale = uiScaleRef.Scale
		end
		titleBlock.Position = UDim2.fromOffset(math.max(216, math.ceil((minLeftX - layerAbsX) / activeScale)), 3)
		if layoutTopBarSlot then
			layoutTopBarSlot()
		end
		bar.Position = UDim2.fromOffset(0, currentBarY)
		if onLayoutChanged then
			onLayoutChanged(currentBarY + BAR_HEIGHT)
		end
	end

	updateTopBarInset()
	if uiScaleRef then
		uiScaleRef:GetPropertyChangedSignal("Scale"):Connect(updateTopBarInset)
	end
	if modalLayerRef and modalLayerRef:IsA("GuiObject") then
		modalLayerRef:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateTopBarInset)
	end
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateTopBarInset)
	end)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "MainTitle"
	-- Sits inside the ribbon art, right of the M emblem (AnimeTheme ribbon recipe).
	titleLbl.Position = UDim2.new(0.285, 0, 0.20, 0)
	titleLbl.Size = UDim2.new(0.64, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = UITheme.Fonts.Primary
	titleLbl.TextSize = UITheme.Typography.Scale.Price.Size
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextYAlignment = Enum.TextYAlignment.Center
	titleLbl.TextColor3 = Palette.Text.Primary
	-- Audit: legacy TextStroke stays off (crisp); on the bright gold ribbon a clean
	-- themed dark outline keeps the white title readable without hardcoded colors.
	titleLbl.TextStrokeTransparency = 1
	titleLbl.Text = "INVENTORY"
	titleLbl.ZIndex = 54
	titleLbl.Parent = titleBlock
	GlassPrimitives.ApplyTextConstraint(titleLbl, 12, 19)
	local titleOutline = Instance.new("UIStroke")
	titleOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	titleOutline.Color = UITheme.Stroke.TextDark
	titleOutline.Thickness = UITheme.Stroke.SmallThickness
	titleOutline.Transparency = 0.2
	titleOutline.Parent = titleLbl

	-- Minimal Star Rail tab lane (task spec): a fully transparent host — no plate,
	-- no stroke, no pill frame. It only carries the responsive lane logic between
	-- the title and the close button, plus the sliding underline.
	local TAB_GAP = UITheme.Metrics.ListGap
	local DOCK_BASE_WIDTH = 0
	for _, spec in ipairs(TAB_SPECS) do
		DOCK_BASE_WIDTH += math.max(spec.Width, UITheme.Metrics.TabMinWidth)
	end
	DOCK_BASE_WIDTH += TAB_GAP * math.max(0, #TAB_SPECS - 1)

	local tabsWrap = Instance.new("Frame")
	tabsWrap.Name = "CenterTabsDock"
	tabsWrap.AnchorPoint = Vector2.new(0, 0)
	tabsWrap.Size = UDim2.fromOffset(DOCK_BASE_WIDTH, BAR_HEIGHT)
	tabsWrap.BackgroundTransparency = 1
	tabsWrap.BorderSizePixel = 0
	tabsWrap.ZIndex = 52
	tabsWrap.Parent = bar

	local tabsRow = Instance.new("Frame")
	tabsRow.Name = "TabsRow"
	tabsRow.Size = UDim2.fromScale(1, 1)
	tabsRow.BackgroundTransparency = 1
	tabsRow.ZIndex = 53
	tabsRow.Parent = tabsWrap

	local tabsLayout = Instance.new("UIListLayout")
	tabsLayout.FillDirection = Enum.FillDirection.Horizontal
	tabsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabsLayout.Padding = UDim.new(0, TAB_GAP)
	tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabsLayout.Parent = tabsRow

	local dockScale = Instance.new("UIScale")
	dockScale.Name = "DockResponsiveScale"
	dockScale.Parent = tabsWrap

	-- Keep the tab lane in the free lane between the title and the close button at
	-- any viewport width, so the two never collide (§2.4 header rule).
	layoutTopBarSlot = function()
		local activeScale = 1
		if uiScaleRef and uiScaleRef.Scale > 0.1 then
			activeScale = uiScaleRef.Scale
		end
		local barW = if bar.AbsoluteSize.X > 1 then bar.AbsoluteSize.X / activeScale else 1088
		local titleRight = titleBlock.Position.X.Offset + titleBlock.Size.X.Offset
		local closeReserve = UITheme.Metrics.CloseButton + 28
		local available = barW - closeReserve - (titleRight + 14)
		local scale = math.clamp(available / DOCK_BASE_WIDTH, 0.6, 1)
		dockScale.Scale = scale
		-- Center the lane between the title and the close X; the lane spans the full
		-- bar height so the underline can hug the tab bottoms.
		local dockWidth = DOCK_BASE_WIDTH * scale
		local dockGap = math.max(0, math.floor((available - dockWidth) / 2))
		tabsWrap.Position = UDim2.fromOffset(titleRight + 14 + dockGap, 0)
	end
	layoutTopBarSlot()

	local tabRefs: { [InventoryTabId]: TabBtnRef } = {}
	local activeTabId: InventoryTabId = TAB_SPECS[1].Id

	for idx, spec in ipairs(TAB_SPECS) do
		local btn = Instance.new("TextButton")
		btn.Name = "NavTab_" .. spec.Id
		btn.LayoutOrder = idx
		btn.Size = UDim2.fromOffset(math.max(spec.Width, UITheme.Metrics.TabMinWidth), UITheme.Metrics.TabHeight)
		-- Idle tabs are completely transparent (task spec); CardHover only fades in
		-- as a subtle light wash on hover.
		btn.BackgroundColor3 = Palette.Surfaces.CardHover
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 53
		btn.Parent = tabsRow

		local tabIcon = AnimeIcons.CreateImage(btn, spec.ArtKey, {
			Name = "TabIconAI",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
			DropShadow = false,
			ZIndex = 55,
		})
		tabIcon.ImageColor3 = Palette.Text.Secondary
		tabIcon.ImageTransparency = TAB_IDLE_ICON_TRANSPARENCY

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TabLabel"
		lbl.Size = UDim2.new(1, -50, 1, 0)
		lbl.Position = UDim2.fromOffset(42, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Primary
		lbl.TextSize = UITheme.Typography.Scale.Caption.Size
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		-- Audit: readable Secondary text, TextStrokeTransparency = 1 (no black stroke).
		lbl.TextStrokeTransparency = 1
		lbl.TextColor3 = Palette.Text.Secondary
		lbl.Text = spec.Label
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.ZIndex = 55
		lbl.Parent = btn
		GlassPrimitives.ApplyTextConstraint(lbl, 12, 16)

		local badgeDot: Frame? = nil
		if spec.Id == "Index" then
			badgeDot = createBadgeDot(btn, "IndexClaimBadge", Palette.Text.Green, 57)
		elseif spec.Id == "Achievements" then
			badgeDot = createBadgeDot(btn, "AchieveClaimBadge", Palette.Text.Red, 57)
		end

		-- Subtle light hover (task spec): faint CardHover wash + brighter label/icon.
		-- Skipped on the active tab so champagne gold stays the only selected cue.
		btn.MouseEnter:Connect(function()
			if spec.Id == activeTabId then
				return
			end
			TweenService:Create(btn, HOVER_INFO, { BackgroundTransparency = TAB_HOVER_FILL_TRANSPARENCY }):Play()
			-- Audit: hover brightens to Text.Bright (#FFFFFF), never a stroke.
			TweenService:Create(lbl, HOVER_INFO, { TextColor3 = Palette.Text.Bright }):Play()
			TweenService:Create(tabIcon, HOVER_INFO, {
				ImageColor3 = Palette.Text.Bright,
				ImageTransparency = 0,
			}):Play()
		end)
		btn.MouseLeave:Connect(function()
			if spec.Id == activeTabId then
				return
			end
			TweenService:Create(btn, LEAVE_INFO, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(lbl, LEAVE_INFO, { TextColor3 = Palette.Text.Secondary }):Play()
			TweenService:Create(tabIcon, LEAVE_INFO, {
				ImageColor3 = Palette.Text.Secondary,
				ImageTransparency = TAB_IDLE_ICON_TRANSPARENCY,
			}):Play()
		end)

		btn.Activated:Connect(function()
			onSelectTab(spec.Id)
		end)

		tabRefs[spec.Id] = {
			Spec = spec,
			Button = btn,
			Icon = tabIcon,
			Label = lbl,
			BadgeDot = badgeDot,
		}
	end

	-- Thin 2px champagne underline (task spec): hosted in tabsWrap because tabsRow's
	-- UIListLayout would override its Position. Fill runs the TabActiveStarRail ramp
	-- and it slides on the theme's Quint Out TabSwitch tween.
	local tabBottomY = math.floor((BAR_HEIGHT + UITheme.Metrics.TabHeight) / 2)
	local underlineY = tabBottomY - UNDERLINE_THICKNESS
	local underline = Instance.new("Frame")
	underline.Name = "ActiveTabUnderline"
	underline.BackgroundColor3 = UITheme.Effects.Bevel.Color
	underline.BorderSizePixel = 0
	underline.Size = UDim2.fromOffset(UITheme.Metrics.TabMinWidth, UNDERLINE_THICKNESS)
	underline.Position = UDim2.fromOffset(0, underlineY)
	underline.Visible = false
	underline.ZIndex = 56
	underline.Parent = tabsWrap
	local underlineGrad = Instance.new("UIGradient")
	underlineGrad.Rotation = UITheme.Gradients.TabActiveStarRail.Rotation
	underlineGrad.Color = UITheme.Gradients.TabActiveStarRail.Color
	underlineGrad.Parent = underline
	local underlineCorner = Instance.new("UICorner")
	underlineCorner.CornerRadius = UITheme.Radii.Pill
	underlineCorner.Parent = underline

	local underlineRetries = 0

	-- Reads the active tab's laid-out geometry back from the engine so UIListLayout
	-- centering + DockResponsiveScale stay exact, then snaps or tweens the rule.
	local function syncUnderline(animate: boolean)
		local ref = tabRefs[activeTabId]
		if not ref then
			return
		end
		local btn = ref.Button
		local btnSize = btn.AbsoluteSize
		local wrapW = tabsWrap.AbsoluteSize.X
		-- Early frames can run before the first layout pass resolves AbsoluteSize.
		if btnSize.X <= 1 or wrapW <= 1 then
			if underlineRetries < 12 then
				underlineRetries += 1
				task.defer(syncUnderline, false)
			end
			return
		end
		underlineRetries = 0
		-- AbsoluteSize is post-scale (dock UIScale + every ancestor layer such as the
		-- ModalLayer UIScale) while offsets are pre-scale, so fold ALL scale layers
		-- into one ratio against the dock's base width instead of one UIScale value.
		local ratio = DOCK_BASE_WIDTH / wrapW
		local relX = (btn.AbsolutePosition.X - tabsWrap.AbsolutePosition.X) * ratio
		local widthPx = btnSize.X * ratio
		-- Hugs the bottom edge of the 36px tab, never overlapping the tab text.
		local goalPos = UDim2.fromOffset(math.floor(relX + 0.5), underlineY)
		local goalSize = UDim2.fromOffset(math.floor(widthPx + 0.5), UNDERLINE_THICKNESS)
		if animate and underline.Visible then
			TweenService:Create(underline, TAB_SWITCH_INFO, {
				Position = goalPos,
				Size = goalSize,
			}):Play()
		else
			underline.Position = goalPos
			underline.Size = goalSize
			underline.Visible = true
		end
	end

	syncUnderline(false)
	-- Responsive dock rescales and viewport resizes both land here; keep the rule glued.
	tabsWrap:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		syncUnderline(false)
	end)
	local function hookVisibilitySync()
		local anc: Instance? = bar
		while anc do
			if anc:IsA("GuiObject") then
				local node: GuiObject = anc
				node:GetPropertyChangedSignal("Visible"):Connect(function()
					if node.Visible then
						underlineRetries = 0
						task.defer(syncUnderline, false)
					end
				end)
			end
			anc = anc.Parent
		end
	end
	hookVisibilitySync()

	-- Minimal ghost close (task spec): quiet X on a transparent pill, subtle hover
	-- wash + lift. Bible §4.5 position; no red plate, no gloss, no heavy stroke.
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "InventoryCloseBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -14, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(UITheme.Metrics.CloseButton, UITheme.Metrics.CloseButton)
	closeBtn.BackgroundColor3 = Palette.Surfaces.CardHover
	closeBtn.BackgroundTransparency = 1
	closeBtn.BorderSizePixel = 0
	closeBtn.AutoButtonColor = false
	closeBtn.Text = ""
	closeBtn.ZIndex = 55
	closeBtn.Parent = bar
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UITheme.Radii.Pill
	closeCorner.Parent = closeBtn

	local closeScale = Instance.new("UIScale")
	closeScale.Scale = 1.0
	closeScale.Parent = closeBtn

	local closeXLbl = Instance.new("TextLabel")
	closeXLbl.Name = "CloseXLabel"
	closeXLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	closeXLbl.Position = UDim2.fromScale(0.5, 0.5)
	closeXLbl.Size = UDim2.fromOffset(26, 26)
	closeXLbl.BackgroundTransparency = 1
	closeXLbl.Font = UITheme.Fonts.Primary
	closeXLbl.TextSize = UITheme.Typography.Scale.H3.Size
	closeXLbl.TextColor3 = Palette.Text.Primary
	-- Audit: crisp high-contrast X — TextStrokeTransparency = 1, no black UIStroke.
	closeXLbl.TextStrokeTransparency = 1
	closeXLbl.Text = "X"
	closeXLbl.ZIndex = 57
	closeXLbl.Parent = closeBtn

	closeBtn.MouseEnter:Connect(function()
		-- 0.16s Quint Out: faint wash, brighter X, slight lift.
		TweenService:Create(closeBtn, HOVER_INFO, { BackgroundTransparency = 0.55 }):Play()
		TweenService:Create(closeXLbl, HOVER_INFO, { TextColor3 = Palette.Text.Bright }):Play()
		TweenService:Create(closeScale, HOVER_INFO, { Scale = 1.06 }):Play()
	end)
	closeBtn.MouseLeave:Connect(function()
		-- 0.18s Quint Out back to the resting ghost state.
		TweenService:Create(closeBtn, LEAVE_INFO, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(closeXLbl, LEAVE_INFO, { TextColor3 = Palette.Text.Primary }):Play()
		TweenService:Create(closeScale, LEAVE_INFO, { Scale = 1.0 }):Play()
	end)
	local close = closeBtn.Activated:Connect(function() onClose() end)
	closeBtn.Destroying:Once(function() close:Disconnect() end)

	return {
		Root = bar,
		GetBottomY = function(): number
			return currentBarY + BAR_HEIGHT
		end,
		SetActiveTab = function(tabId: InventoryTabId)
			-- Minimal Star Rail states (task spec): the active tab turns champagne
			-- gold (text + icon) while every other tab falls back to fully
			-- transparent with muted text. The 2px underline slides to the active
			-- tab on the shared Quint Out TabSwitch tween; no plate fills anywhere.
			local activeSpec = TAB_SPECS_BY_ID[tabId] or TAB_SPECS[1]
			activeTabId = activeSpec.Id

			for id, ref in pairs(tabRefs) do
				local isActive = (id == activeSpec.Id)
				if isActive then
					-- Audit: bright champagne gold text/icon, TextStrokeTransparency = 1.
					TweenService:Create(ref.Label, TAB_SWITCH_INFO, {
						TextColor3 = Palette.Text.Gold,
					}):Play()
					TweenService:Create(ref.Icon, TAB_SWITCH_INFO, {
						ImageColor3 = Palette.Text.Gold,
						ImageTransparency = 0,
					}):Play()
				else
					TweenService:Create(ref.Label, TAB_SWITCH_INFO, {
						TextColor3 = Palette.Text.Secondary,
					}):Play()
					TweenService:Create(ref.Icon, TAB_SWITCH_INFO, {
						ImageColor3 = Palette.Text.Secondary,
						ImageTransparency = TAB_IDLE_ICON_TRANSPARENCY,
					}):Play()
				end
				-- Both states rest on a fully transparent button; this also clears any
				-- hover wash left behind when the pointer stays on a deactivated tab.
				TweenService:Create(ref.Button, TAB_SWITCH_INFO, {
					BackgroundTransparency = 1,
				}):Play()
			end

			syncUnderline(true)
		end,
		UpdateBadges = function(profile: Types.PlayerProfileData?)
			local idxRef = tabRefs.Index
			if idxRef and idxRef.BadgeDot then
				idxRef.BadgeDot.Visible = hasClaimableSeriesIndex(profile)
			end
			local achRef = tabRefs.Achievements
			if achRef and achRef.BadgeDot then
				achRef.BadgeDot.Visible = hasClaimableAchievement(profile)
			end
		end,
	}
end

return TopNavBar
