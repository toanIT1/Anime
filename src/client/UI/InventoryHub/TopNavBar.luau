--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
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
	Accent: Color3,
	DarkAccent: Color3,
	Palette: ColorSequence,
	Speed: number,
	Width: number,
}

type TabBtnRef = {
	Spec: TabSpec,
	Button: TextButton,
	Label: TextLabel,
	Stroke: UIStroke,
	Gradient: UIGradient,
	WaveA: Frame,
	WaveAGrad: UIGradient,
	WaveB: Frame,
	WaveBGrad: UIGradient,
	HoverHandle: GlassPrimitives.HoverScaleHandle,
	BadgeDot: Frame?,
}

local TopNavBar = {}

local TAB_SPECS: { TabSpec } = {
	{
		Id = "Units",
		Label = "UNITS",
		Subtitle = "Units",
		Accent = Color3.fromHex("#F4FF3E"),
		DarkAccent = Color3.fromHex("#BF000F"),
		Palette = LivingUIMotion.Palettes.UnitsFireGold,
		Speed = 54,
		Width = 118,
	},
	{
		Id = "Items",
		Label = "ITEMS",
		Subtitle = "Items",
		Accent = Color3.fromHex("#4ADE80"),
		DarkAccent = Color3.fromHex("#2DD4BF"),
		Palette = LivingUIMotion.Palettes.EmeraldForge,
		Speed = 54,
		Width = 118,
	},
	{
		Id = "Index",
		Label = "INDEX",
		Subtitle = "Index",
		Accent = Color3.fromHex("#C49BDF"),
		DarkAccent = Color3.fromHex("#521982"),
		Palette = LivingUIMotion.Palettes.VioletOrbit,
		Speed = 75,
		Width = 118,
	},
	{
		Id = "Achievements",
		Label = "ACHIEVEMENTS",
		Subtitle = "Achievements",
		Accent = Color3.fromHex("#FAC14D"),
		DarkAccent = Color3.fromHex("#F59E0B"),
		Palette = LivingUIMotion.Palettes.AnniversaryGold,
		Speed = 48,
		Width = 166,
	},
}

local TAB_SPECS_BY_ID: { [InventoryTabId]: TabSpec } = {}
for _, spec in ipairs(TAB_SPECS) do
	TAB_SPECS_BY_ID[spec.Id] = spec
end

function TopNavBar.GetTabGlowColor(tabId: InventoryTabId): Color3
	local spec = TAB_SPECS_BY_ID[tabId]
	return if spec then spec.Accent else Color3.fromHex("#38BDF8")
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
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.Position = UDim2.new(1, 3, 0, -3)
	dot.Size = UDim2.fromOffset(14, 14)
	dot.BackgroundColor3 = color
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.ZIndex = zIndex
	dot.Parent = parent

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = dot

	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.new(1, 1, 1)
	s.Thickness = 1.4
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
	local BAR_HEIGHT = 50

	local bar = Instance.new("Frame")
	bar.Name = "InventoryTopNavBar"
	bar.Position = UDim2.fromOffset(0, 6)
	bar.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
	bar.BackgroundColor3 = AnimeTheme.Colors.HeaderBg
	bar.BackgroundTransparency = 0.04
	bar.BorderSizePixel = 0
	bar.ClipsDescendants = false
	bar.ZIndex = 50
	bar.Parent = parent

	-- Left Title Block shifted right past Roblox CoreGui top-left pill (x >= 220)
	local titleBlock = Instance.new("Frame")
	titleBlock.Name = "TitleBlock"
	titleBlock.Position = UDim2.fromOffset(220, 0)
	titleBlock.Size = UDim2.fromOffset(170, BAR_HEIGHT)
	titleBlock.BackgroundTransparency = 1
	titleBlock.ZIndex = 52
	titleBlock.Parent = bar

	local currentBarY = 6
	local modalLayerRef = parent.Parent
	local uiScaleRef = if modalLayerRef then modalLayerRef:FindFirstChildOfClass("UIScale") else nil

	local function updateTopBarInset()
		local layerAbsX = if parent:IsA("GuiObject") then parent.AbsolutePosition.X else 0
		local minLeftX = 220
		local okInset, topbarRect = pcall(function()
			return (GuiService :: any).TopbarInset
		end)
		if okInset and typeof(topbarRect) == "Rect" and topbarRect.Min.X > 0 then
			minLeftX = math.max(minLeftX, math.ceil(topbarRect.Min.X) + 12)
		end
		local activeScale = 1
		if uiScaleRef and uiScaleRef.Scale > 0.1 then
			activeScale = uiScaleRef.Scale
		end
		titleBlock.Position = UDim2.fromOffset(math.max(210, math.ceil((minLeftX - layerAbsX) / activeScale)), 0)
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

	AnimeIcons.CreateImage(titleBlock, AnimeIcons.NavigationKeys.Inventory, {
		Name = "HubIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		DropShadow = false,
		ZIndex = 53,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "MainTitle"
	titleLbl.Position = UDim2.fromOffset(36, 5)
	titleLbl.Size = UDim2.fromOffset(150, 26)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 22
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	titleLbl.Text = "INVENTORY"
	titleLbl.ZIndex = 53
	titleLbl.Parent = titleBlock
	GlassPrimitives.ApplyTextStroke(titleLbl, 2.0, Color3.fromHex("#000000"))

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "ActiveSubtitle"
	subLbl.Position = UDim2.fromOffset(36, 31)
	subLbl.Size = UDim2.fromOffset(180, 18)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.BuilderSansExtraBold
	subLbl.TextSize = 12
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = TAB_SPECS[1].Accent
	subLbl.Text = ""
	subLbl.Visible = false
	subLbl.ZIndex = 53
	subLbl.Parent = titleBlock
	GlassPrimitives.ApplyTextStroke(subLbl, 1.4, Color3.fromHex("#000000"))

	-- Center Horizontal Tabs Recessed Dock
	local tabsWrap = Instance.new("Frame")
	tabsWrap.Name = "CenterTabsDock"
	tabsWrap.AnchorPoint = Vector2.new(0.5, 0.5)
	tabsWrap.Position = UDim2.fromScale(0.5, 0.5)
	tabsWrap.Size = UDim2.fromOffset(560, 42)
	tabsWrap.BackgroundColor3 = Color3.fromHex("#08080D")
	tabsWrap.BackgroundTransparency = 0.08
	tabsWrap.BorderSizePixel = 0
	tabsWrap.ZIndex = 52
	tabsWrap.Parent = bar

	local dockCorner = Instance.new("UICorner")
	dockCorner.CornerRadius = UDim.new(0, 8)
	dockCorner.Parent = tabsWrap

	local dockStroke = Instance.new("UIStroke")
	dockStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	dockStroke.Color = Color3.fromHex("#2D2D3A")
	dockStroke.Thickness = 1.2
	dockStroke.Transparency = 0.25
	dockStroke.Parent = tabsWrap

	local dockPad = Instance.new("UIPadding")
	dockPad.PaddingTop = UDim.new(0, 4)
	dockPad.PaddingBottom = UDim.new(0, 4)
	dockPad.PaddingLeft = UDim.new(0, 5)
	dockPad.PaddingRight = UDim.new(0, 5)
	dockPad.Parent = tabsWrap

	local tabsLayout = Instance.new("UIListLayout")
	tabsLayout.FillDirection = Enum.FillDirection.Horizontal
	tabsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabsLayout.Padding = UDim.new(0, 6)
	tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabsLayout.Parent = tabsWrap

	local tabRefs: { [InventoryTabId]: TabBtnRef } = {}

	for idx, spec in ipairs(TAB_SPECS) do
		local btn = Instance.new("TextButton")
		btn.Name = "NavTab_" .. spec.Id
		btn.LayoutOrder = idx
		btn.Size = UDim2.fromOffset(spec.Width, 34)
		btn.BackgroundColor3 = Color3.new(1, 1, 1)
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 53
		btn.Parent = tabsWrap

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = btn

		local grad = Instance.new("UIGradient")
		grad.Rotation = 0
		grad.Color = ColorSequence.new(Color3.fromRGB(24, 29, 42), Color3.fromRGB(16, 20, 29))
		grad.Parent = btn
		LivingUIMotion.AttachHorizontalPingPong(grad, 1.1, 0.25, idx * 0.75)

		-- Soft ocean-wave crest layers clipped cleanly inside tab bounds
		local waveClip = Instance.new("Frame")
		waveClip.Name = "WaveClip"
		waveClip.Size = UDim2.fromScale(1, 1)
		waveClip.BackgroundTransparency = 1
		waveClip.BorderSizePixel = 0
		waveClip.ClipsDescendants = true
		waveClip.Active = false
		waveClip.ZIndex = 53
		waveClip.Parent = btn
		local wcCorner = Instance.new("UICorner")
		wcCorner.CornerRadius = UDim.new(0, 6)
		wcCorner.Parent = waveClip

		local function makeWaveCrest(name: string, speed: number, phase: number): (Frame, UIGradient)
			local w = Instance.new("Frame")
			w.Name = name
			w.AnchorPoint = Vector2.new(0.5, 0.5)
			w.Position = UDim2.fromScale(0.5, 0.72)
			w.Size = UDim2.fromScale(1.65, 1.35)
			w.BackgroundColor3 = spec.Accent
			w.BackgroundTransparency = 0
			w.BorderSizePixel = 0
			w.Active = false
			w.ZIndex = 53
			w.Parent = waveClip
			local wc = Instance.new("UICorner")
			wc.CornerRadius = UDim.new(0.5, 0)
			wc.Parent = w
			local wg = Instance.new("UIGradient")
			wg.Rotation = 90
			wg.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.00, 1.00),
				NumberSequenceKeypoint.new(0.32, 0.92),
				NumberSequenceKeypoint.new(0.65, 0.96),
				NumberSequenceKeypoint.new(1.00, 1.00),
			})
			wg.Parent = w
			LivingUIMotion.AttachOceanWave(w, speed, phase)
			return w, wg
		end

		local waveA, waveAGrad = makeWaveCrest("OceanWaveA", 1.45, idx * 0.85)
		local waveB, waveBGrad = makeWaveCrest("OceanWaveB", -1.10, idx * 0.85 + 2.1)

		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Color = spec.Accent
		stroke.Thickness = 0
		stroke.Transparency = 1
		stroke.Enabled = false
		stroke.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TabLabel"
		lbl.Size = UDim2.new(1, -12, 1, 0)
		lbl.Position = UDim2.fromOffset(6, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansExtraBold
		lbl.TextSize = 15
		lbl.TextColor3 = Color3.fromHex("#9CA3AF")
		lbl.Text = spec.Label
		lbl.ZIndex = 54
		lbl.Parent = btn
		GlassPrimitives.ApplyTextConstraint(lbl, 12, 16)
		GlassPrimitives.ApplyTextStroke(lbl, 1.8, Color3.fromHex("#000000"))

		local badgeDot: Frame? = nil
		if spec.Id == "Index" then
			badgeDot = createBadgeDot(btn, "IndexClaimBadge", AnimeTheme.Colors.TextGreen, 56)
		elseif spec.Id == "Achievements" then
			badgeDot = createBadgeDot(btn, "AchieveClaimBadge", AnimeTheme.Colors.ActionRed.Light, 56)
		end

		local hoverHandle = GlassPrimitives.AttachHoverScale(btn, stroke, 1.04)

		btn.Activated:Connect(function()
			onSelectTab(spec.Id)
		end)

		tabRefs[spec.Id] = {
			Spec = spec,
			Button = btn,
			Label = lbl,
			Stroke = stroke,
			Gradient = grad,
			WaveA = waveA,
			WaveAGrad = waveAGrad,
			WaveB = waveB,
			WaveBGrad = waveBGrad,
			HoverHandle = hoverHandle,
			BadgeDot = badgeDot,
		}
	end

	-- Animated Spirit-Flame [X] Close Button (VFXAssets fire flipbook + glowing orb, synced with active tab theme)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "InventoryCloseBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -12, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(48, 48)
	closeBtn.BackgroundTransparency = 1
	closeBtn.BorderSizePixel = 0
	closeBtn.AutoButtonColor = false
	closeBtn.Text = ""
	closeBtn.ZIndex = 55
	closeBtn.Parent = bar

	local closeScale = Instance.new("UIScale")
	closeScale.Scale = 1.0
	closeScale.Parent = closeBtn

	LivingUIMotion.CreateSpiritFlameButton(closeBtn, TAB_SPECS[1].Palette, TAB_SPECS[1].Accent, 54)

	closeBtn.MouseEnter:Connect(function()
		closeScale.Scale = 1.08
	end)
	closeBtn.MouseLeave:Connect(function()
		closeScale.Scale = 1.0
	end)
	closeBtn.Activated:Connect(onClose)

	return {
		Root = bar,
		GetBottomY = function(): number
			return currentBarY + BAR_HEIGHT
		end,
		SetActiveTab = function(tabId: InventoryTabId)
			local activeSpec = TAB_SPECS_BY_ID[tabId] or TAB_SPECS[1]
			subLbl.Text = activeSpec.Subtitle
			subLbl.TextColor3 = activeSpec.Accent
			LivingUIMotion.SetFlameTheme(closeBtn, activeSpec.Palette, activeSpec.Accent)

			for id, ref in pairs(tabRefs) do
				local isActive = (id == tabId)
				local sp = ref.Spec
				if isActive then
					ref.Button.BackgroundTransparency = 0.06
					local deep = sp.DarkAccent:Lerp(Color3.fromHex("#11121A"), 0.55)
					local mid = sp.DarkAccent:Lerp(sp.Accent, 0.38):Lerp(Color3.fromHex("#161822"), 0.30)
					local light = sp.Accent:Lerp(Color3.fromHex("#222432"), 0.28)
					ref.Gradient.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0.00, deep),
						ColorSequenceKeypoint.new(0.28, mid),
						ColorSequenceKeypoint.new(0.50, light),
						ColorSequenceKeypoint.new(0.72, mid),
						ColorSequenceKeypoint.new(1.00, deep),
					})
					LivingUIMotion.AttachHorizontalPingPong(ref.Gradient, 1.5, 0.28, ref.Button.LayoutOrder * 0.75)
					ref.WaveA.BackgroundColor3 = sp.Accent:Lerp(Color3.new(1, 1, 1), 0.22)
					ref.WaveAGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.00, 1.00),
						NumberSequenceKeypoint.new(0.28, 0.80),
						NumberSequenceKeypoint.new(0.65, 0.88),
						NumberSequenceKeypoint.new(1.00, 1.00),
					})
					ref.WaveB.BackgroundColor3 = sp.DarkAccent:Lerp(sp.Accent, 0.5)
					ref.WaveBGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.00, 1.00),
						NumberSequenceKeypoint.new(0.32, 0.84),
						NumberSequenceKeypoint.new(0.70, 0.92),
						NumberSequenceKeypoint.new(1.00, 1.00),
					})
					ref.HoverHandle.SetBaseStroke(sp.Accent, 1.8, 0.08)
					ref.Label.TextColor3 = Color3.new(1, 1, 1)
				else
					ref.Button.BackgroundTransparency = 0.26
					local deep = Color3.fromHex("#0D0E14")
					local mid = sp.DarkAccent:Lerp(Color3.fromHex("#12141D"), 0.86)
					local light = sp.Accent:Lerp(Color3.fromHex("#181B26"), 0.84)
					ref.Gradient.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0.00, deep),
						ColorSequenceKeypoint.new(0.30, mid),
						ColorSequenceKeypoint.new(0.50, light),
						ColorSequenceKeypoint.new(0.70, mid),
						ColorSequenceKeypoint.new(1.00, deep),
					})
					LivingUIMotion.AttachHorizontalPingPong(ref.Gradient, 1.1, 0.25, ref.Button.LayoutOrder * 0.75)
					ref.WaveA.BackgroundColor3 = sp.Accent:Lerp(Color3.fromHex("#CBD5E1"), 0.25)
					ref.WaveAGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.00, 1.00),
						NumberSequenceKeypoint.new(0.32, 0.92),
						NumberSequenceKeypoint.new(0.68, 0.96),
						NumberSequenceKeypoint.new(1.00, 1.00),
					})
					ref.WaveB.BackgroundColor3 = sp.DarkAccent:Lerp(Color3.fromHex("#94A3B8"), 0.30)
					ref.WaveBGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.00, 1.00),
						NumberSequenceKeypoint.new(0.35, 0.94),
						NumberSequenceKeypoint.new(0.72, 0.97),
						NumberSequenceKeypoint.new(1.00, 1.00),
					})
					ref.HoverHandle.SetBaseStroke(Color3.fromHex("#2D2D3A"), 1.0, 0.55)
					ref.Label.TextColor3 = Color3.fromHex("#9CA3AF")
				end
			end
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

