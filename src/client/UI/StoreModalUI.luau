--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer) :: any

type StoreTab = "Gamepasses" | "Boosts"

type GamepassCardSpec = {
	Key: string,
	Title: string,
	IconType: string,
	GradTop: Color3,
	GradBottom: Color3,
	StrokeColor: Color3,
	FallbackRobux: number,
}

type DevProductCardSpec = {
	Key: string,
	ShortTitle: string,
	Subtitle: string,
	IconType: string,
	GradTop: Color3,
	GradBottom: Color3,
	StrokeColor: Color3,
}

local GAMEPASS_CARDS: { GamepassCardSpec } = {
	{
		Key = "GP_ExtraSquadSlots",
		Title = "SQUAD SLOTS",
		IconType = "SquadPlusTwo",
		GradTop = Color3.fromRGB(2, 132, 199),
		GradBottom = Color3.fromRGB(30, 58, 138),
		StrokeColor = Color3.fromRGB(56, 189, 248),
		FallbackRobux = 350,
	},
	{
		Key = "GP_RemoteEggAndMulti",
		Title = "REMOTE\nSUMMON",
		IconType = "CapsuleSummon",
		GradTop = Color3.fromRGB(192, 38, 211),
		GradBottom = Color3.fromRGB(88, 28, 135),
		StrokeColor = Color3.fromRGB(232, 121, 249),
		FallbackRobux = 150,
	},
	{
		Key = "GP_FastTeleportVIP",
		Title = "TELEPORT",
		IconType = "VortexPortal",
		GradTop = Color3.fromRGB(8, 145, 178),
		GradBottom = Color3.fromRGB(22, 78, 99),
		StrokeColor = Color3.fromRGB(34, 211, 238),
		FallbackRobux = 100,
	},
	{
		Key = "GP_LuckyMiner",
		Title = "MINE ORE x2",
		IconType = "GoldPickaxe",
		GradTop = Color3.fromRGB(234, 88, 12),
		GradBottom = Color3.fromRGB(124, 45, 18),
		StrokeColor = Color3.fromRGB(251, 146, 60),
		FallbackRobux = 199,
	},
}

local DEVPRODUCT_CARDS: { DevProductCardSpec } = {
	{
		Key = "DP_ShopMythicUnit",
		ShortTitle = "MYTHIC GOKU",
		Subtitle = "Special Unit Bundle",
		IconType = "GoldStar",
		GradTop = Color3.fromRGB(220, 38, 38),
		GradBottom = Color3.fromRGB(127, 29, 29),
		StrokeColor = Color3.fromRGB(252, 165, 165),
	},
	{
		Key = "DP_LuckPotion30m",
		ShortTitle = "2X LUCK (30M)",
		Subtitle = "+100% Summon Luck",
		IconType = "LuckPotion",
		GradTop = Color3.fromRGB(22, 163, 74),
		GradBottom = Color3.fromRGB(20, 83, 45),
		StrokeColor = Color3.fromRGB(74, 222, 128),
	},
	{
		Key = "DP_DamagePotion30m",
		ShortTitle = "2X DMG (30M)",
		Subtitle = "+100% Squad Damage",
		IconType = "DamagePotion",
		GradTop = Color3.fromRGB(234, 88, 12),
		GradBottom = Color3.fromRGB(124, 45, 18),
		StrokeColor = Color3.fromRGB(251, 146, 60),
	},
	{
		Key = "DP_InstantRevive",
		ShortTitle = "INSTANT REVIVE",
		Subtitle = "Revive Whole Squad",
		IconType = "ReviveHeart",
		GradTop = Color3.fromRGB(8, 145, 178),
		GradBottom = Color3.fromRGB(22, 78, 99),
		StrokeColor = Color3.fromRGB(34, 211, 238),
	},
	{
		Key = "DP_ServerBuff15m",
		ShortTitle = "SERVER BOOST",
		Subtitle = "+50% Luck & DMG (15m)",
		IconType = "ServerBuff",
		GradTop = Color3.fromRGB(147, 51, 234),
		GradBottom = Color3.fromRGB(88, 28, 135),
		StrokeColor = Color3.fromRGB(192, 132, 252),
	},
	{
		Key = "DP_ResourceBundle",
		ShortTitle = "STARTER PACK",
		Subtitle = "100K Gold, 500 Gems",
		IconType = "GoldCoins",
		GradTop = Color3.fromRGB(217, 119, 6),
		GradBottom = Color3.fromRGB(120, 53, 15),
		StrokeColor = Color3.fromRGB(253, 224, 71),
	},
	{
		Key = "DP_ProtectionHammerPack",
		ShortTitle = "3X PROTECT HAMMER",
		Subtitle = "Safe Gear Enhance",
		IconType = "ProtectionHammer",
		GradTop = Color3.fromRGB(37, 99, 235),
		GradBottom = Color3.fromRGB(30, 58, 138),
		StrokeColor = Color3.fromRGB(96, 165, 250),
	},
}

local StoreModalUI = {}

local initialized = false
local started = false
local activeTab: StoreTab = "Gamepasses"
local isRequestBusy = false

local shell: UIComponents.ModalShellHandle? = nil
local tabButtons: { [StoreTab]: UIComponents.GlossyButtonHandle } = {}
local gamepassContainer: Frame? = nil
local boostsContainer: ScrollingFrame? = nil
local gamepassBuyButtons: { [string]: { Handle: UIComponents.GlossyButtonHandle, PriceText: string } } = {}

local dailyResetLabel: TextLabel? = nil
local voucherButtonHandle: UIComponents.GlossyButtonHandle? = nil
local codesTextBox: TextBox? = nil
local codesRowFrame: Frame? = nil

local function invokeRetentionAction(payload: { [string]: any }, onSuccess: ((any) -> ())?)
	if isRequestBusy then
		return
	end
	isRequestBusy = true

	task.spawn(function()
		local fn = Remotes.GetFunction(Remotes.FunctionNames.RetentionAction)
		local ok, res = pcall(function()
			return fn:InvokeServer(payload)
		end)
		isRequestBusy = false

		if not ok then
			UIComponents.ShowToast("Store request failed. Try again.", "error")
			return
		end

		if type(res) == "table" then
			local success = res.Success == true
			local msg = if type(res.Message) == "string" and res.Message ~= ""
				then res.Message
				else (if success then "Success!" else "Action failed.")
			UIComponents.ShowToast(msg, if success then "success" else "error")
			if success and onSuccess then
				onSuccess(res)
			end
		end
	end)
end

local function updateTabVisuals()
	for tabName, handle in pairs(tabButtons) do
		local isSelected = tabName == activeTab
		handle.OuterStroke.Color = if isSelected
			then Color3.fromRGB(255, 255, 255)
			else (UITheme.ButtonPresets[if tabName == "Gamepasses" then "Green" else "Orange"].Stroke)
		handle.OuterStroke.Thickness = if isSelected then 2.8 else 2.0
	end

	if gamepassContainer then
		gamepassContainer.Visible = activeTab == "Gamepasses"
	end
	if boostsContainer then
		boostsContainer.Visible = activeTab == "Boosts"
	end
end

local function setTab(tab: StoreTab)
	activeTab = tab
	updateTabVisuals()
end

local function refreshFromProfile(profile: Types.PlayerProfileData?)
	local owned = if profile and profile.OwnedGamepasses then profile.OwnedGamepasses else {}
	for gpKey, entry in pairs(gamepassBuyButtons) do
		local isOwned = owned[gpKey] == true
		if isOwned then
			entry.Handle.SetText("OWNED")
			entry.Handle.SetEnabled(false)
		else
			entry.Handle.SetText(entry.PriceText)
			entry.Handle.SetEnabled(true)
		end
	end

	local resetCount = 0
	if profile and profile.DailyTracking then
		resetCount = profile.DailyTracking.PotentialResetBPlusCountToday or 0
	end
	local maxDaily = GameConfig.ServerLimits.DailyBPlusResetLimit or 5
	if dailyResetLabel then
		dailyResetLabel.Text = string.format("%d/%d Daily", resetCount, maxDaily)
	end

	local voucherCount = 0
	if profile and profile.Materials then
		voucherCount = profile.Materials.BPlusResetVoucher or 0
	end
	if voucherButtonHandle then
		voucherButtonHandle.Button.Visible = voucherCount >= 1
		if voucherCount >= 1 then
			voucherButtonHandle.SetText(string.format("USE VOUCHER (x%d)", voucherCount))
		end
	end
end

local function buildVerticalCard(
	parent: Instance,
	name: string,
	titleText: string,
	subtitleText: string?,
	iconType: string,
	gradTop: Color3,
	gradBottom: Color3,
	strokeColor: Color3,
	priceText: string,
	zIndex: number,
	onBuy: () -> ()
): (Frame, UIComponents.GlossyButtonHandle)
	local card = Instance.new("Frame")
	card.Name = name
	card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	card.BorderSizePixel = 0
	card.ZIndex = zIndex
	card.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = card

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, gradTop),
		ColorSequenceKeypoint.new(1, gradBottom),
	})
	grad.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = strokeColor
	stroke.Thickness = 2.4
	stroke.Parent = card

	local topGloss = Instance.new("Frame")
	topGloss.Name = "TopGloss"
	topGloss.AnchorPoint = Vector2.new(0.5, 0)
	topGloss.Position = UDim2.new(0.5, 0, 0, 3)
	topGloss.Size = UDim2.new(1, -8, 0.28, 0)
	topGloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topGloss.BackgroundTransparency = 0.88
	topGloss.BorderSizePixel = 0
	topGloss.ZIndex = zIndex + 1
	topGloss.Parent = card

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = UDim.new(0, 10)
	glossCorner.Parent = topGloss

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, 7)
	title.Size = UDim2.new(1, -12, 0, if subtitleText then 24 else 38)
	title.BackgroundTransparency = 1
	title.Font = UITheme.Fonts.Primary
	title.Text = titleText
	title.TextColor3 = UITheme.Colors.TextWhite
	title.TextSize = if subtitleText then 16 else 18
	title.TextWrapped = true
	title.ZIndex = zIndex + 2
	title.Parent = card
	UIComponents.ApplyTextStroke(title, 2.0)

	if subtitleText then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.AnchorPoint = Vector2.new(0.5, 0)
		sub.Position = UDim2.new(0.5, 0, 0, 30)
		sub.Size = UDim2.new(1, -12, 0, 16)
		sub.BackgroundTransparency = 1
		sub.Font = UITheme.Fonts.Secondary
		sub.Text = subtitleText
		sub.TextColor3 = Color3.fromRGB(226, 232, 240)
		sub.TextSize = 11
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		sub.ZIndex = zIndex + 2
		sub.Parent = card
		UIComponents.ApplyTextStroke(sub, 1.4)
	end

	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "IconHolder"
	iconFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	iconFrame.Position = UDim2.new(0.5, 0, 0.52, 0)
	iconFrame.Size = UDim2.fromOffset(92, 92)
	iconFrame.BackgroundTransparency = 1
	iconFrame.ZIndex = zIndex + 2
	iconFrame.Parent = card

	pcall(function()
		PortraitAndIconRenderer.Attach3DIcon(iconFrame, iconType)
	end)

	local buyBtn = UIComponents.CreateGlossyButton({
		Parent = card,
		Name = "BuyButton",
		Text = priceText,
		Size = UDim2.new(1, -18, 0, 36),
		Position = UDim2.new(0.5, 0, 1, -8),
		AnchorPoint = Vector2.new(0.5, 1),
		CornerRadius = UITheme.Corners.Button,
		TextSize = 17,
		Preset = "Green",
		ZIndex = zIndex + 3,
		OnActivated = onBuy,
	})

	return card, buyBtn
end

local function buildStoreUI()
	local modalShell = UIComponents.CreateModalShell({
		ModalId = "Store",
		Title = "STORE",
		GlowTheme = "Store",
		HeaderStyle = "CrimsonGoldBanner",
		Size = UDim2.fromOffset(860, 520),
		OnOpened = function()
			refreshFromProfile(UIComponents.GetProfile())
		end,
	})
	shell = modalShell

	local content = modalShell.ContentArea

	-- 1. Top Row of 2 Pill Tabs
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.AnchorPoint = Vector2.new(0.5, 0)
	tabBar.Position = UDim2.new(0.5, 0, 0, 4)
	tabBar.Size = UDim2.new(0.88, 0, 0, 42)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 54
	tabBar.Parent = content

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 14)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

	local tabDefs: { { Id: StoreTab, Text: string, Preset: UITheme.ButtonPresetName } } = {
		{ Id = "Gamepasses", Text = "GAMEPASSES", Preset = "Green" },
		{ Id = "Boosts", Text = "BOOSTS & ITEMS", Preset = "Orange" },
	}

	for idx, def in ipairs(tabDefs) do
		local btnHandle = UIComponents.CreateGlossyButton({
			Parent = tabBar,
			Name = "Tab_" .. def.Id,
			Text = def.Text,
			Size = UDim2.fromOffset(250, 40),
			LayoutOrder = idx,
			CornerRadius = UITheme.Corners.Pill,
			TextSize = 18,
			Preset = def.Preset,
			ZIndex = 55,
			OnActivated = function()
				setTab(def.Id)
			end,
		})
		tabButtons[def.Id] = btnHandle
	end

	-- 2. Main Recessed Card Panel (Gamepasses / Boosts)
	local cardsPanel = UIComponents.CreateRecessedPanel(
		content,
		UDim2.new(1, 0, 0, 224),
		UDim2.fromOffset(0, 54)
	)
	cardsPanel.Name = "StoreCardsPanel"
	cardsPanel.ZIndex = 53

	-- 2A. Gamepasses 4-Column Row
	local gpFrame = Instance.new("Frame")
	gpFrame.Name = "GamepassesRow"
	gpFrame.Size = UDim2.new(1, -16, 1, -16)
	gpFrame.Position = UDim2.fromOffset(8, 8)
	gpFrame.BackgroundTransparency = 1
	gpFrame.ZIndex = 54
	gpFrame.Parent = cardsPanel
	gamepassContainer = gpFrame

	local gpLayout = Instance.new("UIListLayout")
	gpLayout.FillDirection = Enum.FillDirection.Horizontal
	gpLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gpLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	gpLayout.Padding = UDim.new(0, 12)
	gpLayout.Parent = gpFrame

	local gamepassesConfig = GameConfig.Monetization.Gamepasses :: { [string]: any }
	for idx, spec in ipairs(GAMEPASS_CARDS) do
		local cfg = gamepassesConfig[spec.Key]
		local robuxCost = if cfg and type(cfg.Robux) == "number" then cfg.Robux else spec.FallbackRobux
		local priceText = UIComponents.FormatCommas(robuxCost) .. " R$"

		local card, buyHandle = buildVerticalCard(
			gpFrame,
			spec.Key,
			spec.Title,
			nil,
			spec.IconType,
			spec.GradTop,
			spec.GradBottom,
			spec.StrokeColor,
			priceText,
			55,
			function()
				invokeRetentionAction({
					Action = "PromptRobuxItem",
					ProductKey = spec.Key,
				})
			end
		)
		card.LayoutOrder = idx
		card.Size = UDim2.new(0.25, -9, 1, 0)
		gamepassBuyButtons[spec.Key] = {
			Handle = buyHandle,
			PriceText = priceText,
		}
	end

	-- 2B. Boosts & Items Scrolling Grid
	local boostsScroll = Instance.new("ScrollingFrame")
	boostsScroll.Name = "BoostsGridScroll"
	boostsScroll.Size = UDim2.new(1, -16, 1, -16)
	boostsScroll.Position = UDim2.fromOffset(8, 8)
	boostsScroll.BackgroundTransparency = 1
	boostsScroll.BorderSizePixel = 0
	boostsScroll.ScrollBarThickness = 5
	boostsScroll.ScrollBarImageColor3 = UITheme.Colors.TextGoldWarm
	boostsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	boostsScroll.CanvasSize = UDim2.fromOffset(0, 0)
	boostsScroll.Visible = false
	boostsScroll.ZIndex = 54
	boostsScroll.Parent = cardsPanel
	boostsContainer = boostsScroll

	local boostsGrid = Instance.new("UIGridLayout")
	boostsGrid.CellSize = UDim2.fromOffset(188, 198)
	boostsGrid.CellPadding = UDim2.fromOffset(10, 10)
	boostsGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	boostsGrid.SortOrder = Enum.SortOrder.LayoutOrder
	boostsGrid.Parent = boostsScroll

	local devProductsConfig = GameConfig.Monetization.DevProducts :: { [string]: any }
	for idx, spec in ipairs(DEVPRODUCT_CARDS) do
		local cfg = devProductsConfig[spec.Key]
		local robuxCost = if cfg and type(cfg.Robux) == "number" then cfg.Robux else 99
		local priceText = UIComponents.FormatCommas(robuxCost) .. " R$"

		local card = buildVerticalCard(
			boostsScroll,
			spec.Key,
			spec.ShortTitle,
			spec.Subtitle,
			spec.IconType,
			spec.GradTop,
			spec.GradBottom,
			spec.StrokeColor,
			priceText,
			55,
			function()
				invokeRetentionAction({
					Action = "PromptRobuxItem",
					ProductKey = spec.Key,
				})
			end
		)
		card.LayoutOrder = idx
	end

	-- 3. Middle Special Wide Metallic Gold Banner: POTENTIAL RESET (B+ GUARANTEED)
	local goldBanner = Instance.new("Frame")
	goldBanner.Name = "PotentialResetBanner"
	goldBanner.Position = UDim2.fromOffset(0, 288)
	goldBanner.Size = UDim2.new(1, 0, 0, 118)
	goldBanner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	goldBanner.BorderSizePixel = 0
	goldBanner.ZIndex = 53
	goldBanner.Parent = content

	local bannerCorner = Instance.new("UICorner")
	bannerCorner.CornerRadius = UDim.new(0, 14)
	bannerCorner.Parent = goldBanner

	local bannerGrad = Instance.new("UIGradient")
	bannerGrad.Rotation = 90
	bannerGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(253, 224, 71)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(202, 138, 4)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(133, 77, 14)),
	})
	bannerGrad.Parent = goldBanner

	local bannerStroke = Instance.new("UIStroke")
	bannerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bannerStroke.Color = Color3.fromRGB(254, 240, 138)
	bannerStroke.Thickness = 2.6
	bannerStroke.Parent = goldBanner

	local bannerGloss = Instance.new("Frame")
	bannerGloss.Name = "BannerGloss"
	bannerGloss.AnchorPoint = Vector2.new(0.5, 0)
	bannerGloss.Position = UDim2.new(0.5, 0, 0, 3)
	bannerGloss.Size = UDim2.new(1, -10, 0.36, 0)
	bannerGloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	bannerGloss.BackgroundTransparency = 0.85
	bannerGloss.BorderSizePixel = 0
	bannerGloss.ZIndex = 54
	bannerGloss.Parent = goldBanner

	local bannerGlossCorner = Instance.new("UICorner")
	bannerGlossCorner.CornerRadius = UDim.new(0, 12)
	bannerGlossCorner.Parent = bannerGloss

	-- Left S-Tier Rainbow Star
	local sIconHolder = Instance.new("Frame")
	sIconHolder.Name = "SStarHolder"
	sIconHolder.AnchorPoint = Vector2.new(0, 0.5)
	sIconHolder.Position = UDim2.new(0, 24, 0.44, 0)
	sIconHolder.Size = UDim2.fromOffset(78, 78)
	sIconHolder.BackgroundTransparency = 1
	sIconHolder.ZIndex = 55
	sIconHolder.Parent = goldBanner

	pcall(function()
		PortraitAndIconRenderer.Attach3DIcon(sIconHolder, "SStarBadge")
	end)

	local sTierLabel = Instance.new("TextLabel")
	sTierLabel.Name = "STierLabel"
	sTierLabel.AnchorPoint = Vector2.new(0.5, 1)
	sTierLabel.Position = UDim2.new(0, 63, 1, -6)
	sTierLabel.Size = UDim2.fromOffset(92, 22)
	sTierLabel.BackgroundTransparency = 1
	sTierLabel.Font = UITheme.Fonts.Primary
	sTierLabel.Text = "S Tier"
	sTierLabel.TextColor3 = UITheme.Colors.TextGold
	sTierLabel.TextSize = 18
	sTierLabel.ZIndex = 56
	sTierLabel.Parent = goldBanner
	UIComponents.ApplyTextStroke(sTierLabel, 2.2)

	-- Center Title, Subtitle & Action Buttons
	local resetTitle = Instance.new("TextLabel")
	resetTitle.Name = "ResetTitle"
	resetTitle.AnchorPoint = Vector2.new(0.5, 0)
	resetTitle.Position = UDim2.new(0.5, 0, 0, 8)
	resetTitle.Size = UDim2.new(0.65, 0, 0, 30)
	resetTitle.BackgroundTransparency = 1
	resetTitle.Font = UITheme.Fonts.Primary
	resetTitle.Text = "POTENTIAL RESET"
	resetTitle.TextColor3 = UITheme.Colors.TextWhite
	resetTitle.TextSize = 27
	resetTitle.ZIndex = 56
	resetTitle.Parent = goldBanner
	UIComponents.ApplyTextStroke(resetTitle, 2.6)

	local resetSub = Instance.new("TextLabel")
	resetSub.Name = "ResetSubtitle"
	resetSub.AnchorPoint = Vector2.new(0.5, 0)
	resetSub.Position = UDim2.new(0.5, 0, 0, 38)
	resetSub.Size = UDim2.new(0.65, 0, 0, 20)
	resetSub.BackgroundTransparency = 1
	resetSub.Font = UITheme.Fonts.Primary
	resetSub.Text = "(B+ GUARANTEED)"
	resetSub.TextColor3 = UITheme.Colors.TextWhite
	resetSub.TextSize = 16
	resetSub.ZIndex = 56
	resetSub.Parent = goldBanner
	UIComponents.ApplyTextStroke(resetSub, 2.0)

	local resetActionRow = Instance.new("Frame")
	resetActionRow.Name = "ResetActionRow"
	resetActionRow.AnchorPoint = Vector2.new(0.5, 1)
	resetActionRow.Position = UDim2.new(0.5, 0, 1, -10)
	resetActionRow.Size = UDim2.new(0.62, 0, 0, 40)
	resetActionRow.BackgroundTransparency = 1
	resetActionRow.ZIndex = 56
	resetActionRow.Parent = goldBanner

	local resetRowLayout = Instance.new("UIListLayout")
	resetRowLayout.FillDirection = Enum.FillDirection.Horizontal
	resetRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	resetRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	resetRowLayout.Padding = UDim.new(0, 10)
	resetRowLayout.Parent = resetActionRow

	local resetPrice = (devProductsConfig.DP_ResetPotentialBPlus and devProductsConfig.DP_ResetPotentialBPlus.Robux)
		or GameConfig.ServerLimits.DailyBPlusResetRobux
		or 2000

	local function getTargetUnitGuid(): string?
		local selected = UIComponents.GetSelectedUnitGUID()
		if selected and selected ~= "" then
			return selected
		end
		local profile = UIComponents.GetProfile()
		if profile and profile.ActiveSquad and #profile.ActiveSquad > 0 then
			return profile.ActiveSquad[1]
		end
		return nil
	end

	UIComponents.CreateGlossyButton({
		Parent = resetActionRow,
		Name = "BuyBPlusResetBtn",
		Text = UIComponents.FormatCommas(resetPrice) .. " R$",
		Size = UDim2.fromOffset(175, 38),
		LayoutOrder = 1,
		CornerRadius = UITheme.Corners.Button,
		TextSize = 19,
		Preset = "Green",
		ZIndex = 57,
		OnActivated = function()
			local targetGuid = getTargetUnitGuid()
			if not targetGuid then
				UIComponents.ShowToast("Select a Unit in Units menu first!", "warn")
				return
			end
			invokeRetentionAction({
				Action = "PromptRobuxItem",
				ProductKey = "DP_ResetPotentialBPlus",
				TargetUnitGUID = targetGuid,
			})
		end,
	})

	local voucherBtn = UIComponents.CreateGlossyButton({
		Parent = resetActionRow,
		Name = "UseVoucherBtn",
		Text = "USE VOUCHER (x1)",
		Size = UDim2.fromOffset(175, 38),
		LayoutOrder = 2,
		CornerRadius = UITheme.Corners.Button,
		TextSize = 15,
		Preset = "Purple",
		ZIndex = 57,
		OnActivated = function()
			local targetGuid = getTargetUnitGuid()
			if not targetGuid then
				UIComponents.ShowToast("Select a Unit in Units menu first!", "warn")
				return
			end
			invokeRetentionAction({
				Action = "UseBPlusResetVoucher",
				TargetUnitGUID = targetGuid,
			})
		end,
	})
	voucherBtn.Button.Visible = false
	voucherButtonHandle = voucherBtn

	-- Bottom-Right Daily Counter Pill (X/5 Daily)
	local dailyPill = Instance.new("Frame")
	dailyPill.Name = "DailyLimitPill"
	dailyPill.AnchorPoint = Vector2.new(1, 1)
	dailyPill.Position = UDim2.new(1, -12, 1, -10)
	dailyPill.Size = UDim2.fromOffset(102, 26)
	dailyPill.BackgroundColor3 = Color3.fromRGB(15, 20, 30)
	dailyPill.BackgroundTransparency = 0.2
	dailyPill.BorderSizePixel = 0
	dailyPill.ZIndex = 56
	dailyPill.Parent = goldBanner

	local dailyCorner = Instance.new("UICorner")
	dailyCorner.CornerRadius = UITheme.Corners.Pill
	dailyCorner.Parent = dailyPill

	local dailyLbl = Instance.new("TextLabel")
	dailyLbl.Name = "DailyLabel"
	dailyLbl.Size = UDim2.fromScale(1, 1)
	dailyLbl.BackgroundTransparency = 1
	dailyLbl.Font = UITheme.Fonts.Primary
	dailyLbl.Text = "0/5 Daily"
	dailyLbl.TextColor3 = UITheme.Colors.TextWhite
	dailyLbl.TextSize = 14
	dailyLbl.ZIndex = 57
	dailyLbl.Parent = dailyPill
	UIComponents.ApplyTextStroke(dailyLbl, 1.8)
	dailyResetLabel = dailyLbl

	-- 4. Bottom Giftcode Bar
	local codesBar = Instance.new("Frame")
	codesBar.Name = "BottomCodesBar"
	codesBar.Position = UDim2.fromOffset(0, 416)
	codesBar.Size = UDim2.new(1, 0, 0, 48)
	codesBar.BackgroundTransparency = 1
	codesBar.ZIndex = 54
	codesBar.Parent = content
	codesRowFrame = codesBar

	local codesTitle = Instance.new("TextLabel")
	codesTitle.Name = "CodesLabel"
	codesTitle.AnchorPoint = Vector2.new(0, 0.5)
	codesTitle.Position = UDim2.new(0, 8, 0.5, 0)
	codesTitle.Size = UDim2.fromOffset(96, 40)
	codesTitle.BackgroundTransparency = 1
	codesTitle.Font = UITheme.Fonts.Primary
	codesTitle.Text = "CODES"
	codesTitle.TextColor3 = UITheme.Colors.TextWhite
	codesTitle.TextSize = 24
	codesTitle.TextXAlignment = Enum.TextXAlignment.Left
	codesTitle.ZIndex = 55
	codesTitle.Parent = codesBar
	UIComponents.ApplyTextStroke(codesTitle, 2.4)

	local inputBoxWrap = Instance.new("Frame")
	inputBoxWrap.Name = "CodeInputWrap"
	inputBoxWrap.AnchorPoint = Vector2.new(0, 0.5)
	inputBoxWrap.Position = UDim2.new(0, 112, 0.5, 0)
	inputBoxWrap.Size = UDim2.new(1, -264, 0, 42)
	inputBoxWrap.BackgroundColor3 = UITheme.Colors.RecessedPanel
	inputBoxWrap.BorderSizePixel = 0
	inputBoxWrap.ZIndex = 54
	inputBoxWrap.Parent = codesBar

	local inputCorner = Instance.new("UICorner")
	inputCorner.CornerRadius = UITheme.Corners.Button
	inputCorner.Parent = inputBoxWrap

	local inputStroke = Instance.new("UIStroke")
	inputStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	inputStroke.Color = UITheme.Colors.RecessedBorder
	inputStroke.Thickness = 1.8
	inputStroke.Parent = inputBoxWrap

	local textBox = Instance.new("TextBox")
	textBox.Name = "PromoCodeBox"
	textBox.Size = UDim2.new(1, -24, 1, 0)
	textBox.Position = UDim2.fromOffset(12, 0)
	textBox.BackgroundTransparency = 1
	textBox.Font = UITheme.Fonts.Secondary
	textBox.PlaceholderText = "Enter promo code here..."
	textBox.PlaceholderColor3 = UITheme.Colors.TextMuted
	textBox.Text = ""
	textBox.TextColor3 = UITheme.Colors.TextWhite
	textBox.TextSize = 16
	textBox.TextXAlignment = Enum.TextXAlignment.Left
	textBox.ClearTextOnFocus = false
	textBox.ZIndex = 55
	textBox.Parent = inputBoxWrap
	codesTextBox = textBox

	local function submitPromoCode()
		local raw = textBox.Text
		local trimmed = string.gsub(raw, "^%s*(.-)%s*$", "%1")
		if trimmed == "" then
			UIComponents.ShowToast("Enter a promo code first!", "warn")
			return
		end
		invokeRetentionAction({
			Action = "RedeemCode",
			Code = trimmed,
		}, function()
			textBox.Text = ""
		end)
	end

	textBox.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			submitPromoCode()
		end
	end)

	UIComponents.CreateGlossyButton({
		Parent = codesBar,
		Name = "RedeemBtn",
		Text = "REDEEM",
		Size = UDim2.fromOffset(140, 42),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		CornerRadius = UITheme.Corners.Button,
		TextSize = 19,
		Preset = "Green",
		ZIndex = 55,
		OnActivated = submitPromoCode,
	})

	updateTabVisuals()
	refreshFromProfile(UIComponents.GetProfile())
end

function StoreModalUI.Init(_controllers: any)
	if initialized then
		return
	end
	initialized = true
	buildStoreUI()
end

function StoreModalUI.Start()
	if started then
		return
	end
	started = true
	UIComponents.OnProfileChanged(function(profile)
		refreshFromProfile(profile)
	end)
	refreshFromProfile(UIComponents.GetProfile())
end

return StoreModalUI
