--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)

type StoreTab = "Gamepasses" | "Boosts" | "Codes"

type GamepassCardSpec = {
	Key: string,
	Title: string,
	TagPill: string,
	ArtType: string,
	NeonColor: Color3,
	TintBg: Color3,
	FallbackRobux: number,
}

type BoostCardSpec = {
	Key: string,
	Title: string,
	TagPill: string,
	NeonColor: Color3,
	TintBg: Color3,
}

local GAMEPASS_CARDS: { GamepassCardSpec } = {
	{
		Key = "GP_ExtraSquadSlots",
		Title = "+2 Squad Slots",
		TagPill = "Permanent",
		ArtType = "SquadSlots",
		NeonColor = Color3.fromHex("#38BDF8"),
		TintBg = Color3.fromHex("#081722"),
		FallbackRobux = 350,
	},
	{
		Key = "GP_RemoteEggAndMulti",
		Title = "Remote Summon",
		TagPill = "Roll Anywhere",
		ArtType = "RemoteSummon",
		NeonColor = Color3.fromHex("#A855F7"),
		TintBg = Color3.fromHex("#160B24"),
		FallbackRobux = 150,
	},
	{
		Key = "GP_FastTeleportVIP",
		Title = "Teleport",
		TagPill = "Fast Travel",
		ArtType = "Teleport",
		NeonColor = Color3.fromHex("#2DD4BF"),
		TintBg = Color3.fromHex("#071C1B"),
		FallbackRobux = 100,
	},
	{
		Key = "GP_LuckyMiner",
		Title = "Mine Ore x2",
		TagPill = "Rare Ore Boost",
		ArtType = "MineOre",
		NeonColor = Color3.fromHex("#F97316"),
		TintBg = Color3.fromHex("#1E1007"),
		FallbackRobux = 199,
	},
}

local BOOST_CARDS: { BoostCardSpec } = {
	{
		Key = "DP_ShopMythicUnit",
		Title = "Mythic Goku",
		TagPill = "Special Unit",
		NeonColor = Color3.fromHex("#F87171"),
		TintBg = Color3.fromHex("#220B0D"),
	},
	{
		Key = "DP_LuckPotion30m",
		Title = "2x Luck (30m)",
		TagPill = "+100% Luck",
		NeonColor = Color3.fromHex("#4ADE80"),
		TintBg = Color3.fromHex("#081D11"),
	},
	{
		Key = "DP_DamagePotion30m",
		Title = "2x DMG (30m)",
		TagPill = "+100% Damage",
		NeonColor = Color3.fromHex("#F97316"),
		TintBg = Color3.fromHex("#1E1007"),
	},
	{
		Key = "DP_InstantRevive",
		Title = "Instant Revive",
		TagPill = "Revive Squad",
		NeonColor = Color3.fromHex("#38BDF8"),
		TintBg = Color3.fromHex("#081722"),
	},
	{
		Key = "DP_ServerBuff15m",
		Title = "Server Boost",
		TagPill = "+50% Luck & DMG",
		NeonColor = Color3.fromHex("#C084FC"),
		TintBg = Color3.fromHex("#160D24"),
	},
	{
		Key = "DP_ResourceBundle",
		Title = "Starter Pack",
		TagPill = "100K G + 500 Gem",
		NeonColor = Color3.fromHex("#FBBF24"),
		TintBg = Color3.fromHex("#1C1507"),
	},
	{
		Key = "DP_ProtectionHammerPack",
		Title = "3x Protect Hammer",
		TagPill = "Safe Enhance",
		NeonColor = Color3.fromHex("#60A5FA"),
		TintBg = Color3.fromHex("#091622"),
	},
}

local StoreModalUI = {}

local initialized = false
local started = false
local activeTab: StoreTab = "Gamepasses"
local isBusy = false

local tabHandles: { [StoreTab]: AnimeTheme.PillTabHandle } = {}
local gamepassPage: Frame? = nil
local boostsPage: ScrollingFrame? = nil
local codesPage: Frame? = nil

local gamepassButtons: { [string]: { Handle: AnimeTheme.JuicyBtnHandle, PriceText: string } } = {}
local resetDailyLabel: TextLabel? = nil
local resetTargetLabel: TextLabel? = nil
local voucherBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local groupBtnHandle: AnimeTheme.JuicyBtnHandle? = nil
local inlineCodeBox: TextBox? = nil
local codesTabBox: TextBox? = nil

local function invokeRetention(payload: { [string]: any }, onSuccess: (() -> ())?)
	if isBusy then
		return
	end
	isBusy = true
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RetentionAction):InvokeServer(payload)
		end)
		isBusy = false
		if not ok or type(res) ~= "table" then
			UIComponents.ShowToast("Store request failed.", "Error")
			return
		end
		local success = res.Success == true
		UIComponents.ShowToast(tostring(res.Message or (if success then "Success!" else "Failed.")), if success then "Success" else "Error")
		if success and onSuccess then
			onSuccess()
		end
	end)
end

local function setTab(tab: StoreTab)
	activeTab = tab
	for key, handle in pairs(tabHandles) do
		handle.SetActive(key == tab)
	end
	if gamepassPage then gamepassPage.Visible = (tab == "Gamepasses") end
	if boostsPage then boostsPage.Visible = (tab == "Boosts") end
	if codesPage then codesPage.Visible = (tab == "Codes") end
end

local function refreshFromProfile(profile: Types.PlayerProfileData?)
	local owned = if profile and profile.OwnedGamepasses then profile.OwnedGamepasses else {}
	for gpKey, entry in pairs(gamepassButtons) do
		if owned[gpKey] == true then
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
	if resetDailyLabel then
		resetDailyLabel.Text = string.format("Daily Limit: %d/%d", resetCount, maxDaily)
	end

	local selGuid = UIComponents.GetSelectedUnitGUID()
	local selUnit = if profile and selGuid and profile.Units then profile.Units[selGuid] else nil
	local selDef = if selUnit then GameConfig.Units[selUnit.UnitId] else nil
	if resetTargetLabel then
		resetTargetLabel.Text = if selUnit
			then string.format("Selected Unit: %s [%s]", if selDef then selDef.Name else selUnit.UnitId, selUnit.Potential)
			else "Select a unit in Units first!"
	end

	local vouchers = if profile and profile.Materials then (profile.Materials.BPlusResetVoucher or 0) else 0
	if voucherBtnHandle then
		voucherBtnHandle.Button.Visible = vouchers >= 1
		if vouchers >= 1 then
			voucherBtnHandle.SetText(string.format("VOUCHER (x%d)", vouchers))
		end
	end

	if groupBtnHandle and profile then
		if profile.ClaimedGroupReward then
			groupBtnHandle.SetText("CLAIMED")
			groupBtnHandle.SetEnabled(false)
		else
			groupBtnHandle.SetText("CLAIM GROUP REWARD")
			groupBtnHandle.SetEnabled(true)
		end
	end
end

local function submitCode(rawCode: string)
	local trimmed = string.match(rawCode, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		UIComponents.ShowToast("Enter a promo code first!", "Warning")
		return
	end
	invokeRetention({ Action = "RedeemCode", Code = trimmed }, function()
		if inlineCodeBox then inlineCodeBox.Text = "" end
		if codesTabBox then codesTabBox.Text = "" end
	end)
end

local function buildStoreCard(
	parent: Instance,
	name: string,
	layoutOrder: number,
	pos: UDim2?,
	size: UDim2,
	title: string,
	pillText: string,
	neonColor: Color3,
	tintBg: Color3,
	priceText: string,
	iconDrawer: (Frame) -> (),
	onBuy: () -> ()
): (Frame, AnimeTheme.JuicyBtnHandle)
	local card = Instance.new("Frame")
	card.Name = name
	card.LayoutOrder = layoutOrder
	if pos then
		card.Position = pos
	end
	card.Size = size
	card.BackgroundColor3 = AnimeTheme.Colors.CardBg
	card.ZIndex = 47
	card.Parent = parent
	AnimeTheme.AddCorner(card, UDim.new(0, 12))
	AnimeTheme.AddStroke(card, 1.8, neonColor, 0)

	-- Double-neon 78x78 glowing icon box at top
	local _, iconInner = AnimeTheme.CreateDoubleNeonFrame(
		card,
		UDim2.fromOffset(78, 78),
		UDim2.new(0.5, -39, 0, 14),
		neonColor,
		tintBg,
		12,
		48
	)
	local artHolder = Instance.new("Frame")
	artHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	artHolder.Position = UDim2.fromScale(0.5, 0.5)
	artHolder.Size = UDim2.fromScale(0.84, 0.84)
	artHolder.BackgroundTransparency = 1
	artHolder.ZIndex = 50
	artHolder.Parent = iconInner
	iconDrawer(artHolder)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(8, 100)
	titleLbl.Size = UDim2.new(1, -16, 0, 26)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 16
	titleLbl.TextColor3 = neonColor
	titleLbl.Text = title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 48
	titleLbl.Parent = card
	AnimeTheme.ApplyTextStroke(titleLbl, 1.6)

	local pill = Instance.new("TextLabel")
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 134)
	pill.Size = UDim2.new(1, -26, 0, 24)
	pill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	pill.Font = Enum.Font.GothamBold
	pill.TextSize = 11
	pill.TextColor3 = AnimeTheme.Colors.TextPrimary
	pill.Text = pillText
	pill.ZIndex = 48
	pill.Parent = card
	AnimeTheme.AddCorner(pill, UDim.new(1, 0))
	AnimeTheme.AddStroke(pill, 1.3, AnimeTheme.Colors.MutedBorder, 0)

	local buyBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -20, 0, 38),
		Text = "Buy  " .. priceText,
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 49,
		OnClick = onBuy,
	})

	return card, buyBtn
end

function StoreModalUI.Init(_controllers: any)
	if initialized then
		return
	end
	initialized = true

	local shell = UIComponents.CreateModalShell({
		ModalId = "Store",
		Title = "STORE",
		GlowTheme = "Store",
		HeaderStyle = "FloatingGold3D",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshFromProfile(UIComponents.GetProfile())
		end,
	})

	-- TopBarSlot: 3 Pill Tabs
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 10)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	tabHandles.Gamepasses = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Gamepasses", UDim2.fromOffset(118, 28), AnimeTheme.Colors.Store.Dark, function()
		setTab("Gamepasses")
	end, 1, 56)

	tabHandles.Boosts = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Boosts & Items", UDim2.fromOffset(132, 28), AnimeTheme.Colors.ActionOrange.Dark, function()
		setTab("Boosts")
	end, 2, 56)

	tabHandles.Codes = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Codes", UDim2.fromOffset(92, 28), AnimeTheme.Colors.Equipment.Dark, function()
		setTab("Codes")
	end, 3, 56)

	-- Slim Intro Banner (Y: 0..40)
	local intro = Instance.new("Frame")
	intro.Position = UDim2.fromOffset(0, 0)
	intro.Size = UDim2.new(1, 0, 0, 40)
	intro.BackgroundColor3 = Color3.fromHex("#101420")
	intro.ZIndex = 46
	intro.Parent = shell.ContentArea
	AnimeTheme.AddCorner(intro, UDim.new(0, 10))
	AnimeTheme.AddStroke(intro, 1.5, AnimeTheme.Colors.Store.Neon, 0.35)

	local introIcon = Instance.new("Frame")
	introIcon.AnchorPoint = Vector2.new(0, 0.5)
	introIcon.Position = UDim2.new(0, 10, 0.5, 0)
	introIcon.Size = UDim2.fromOffset(24, 24)
	introIcon.BackgroundTransparency = 1
	introIcon.ZIndex = 47
	introIcon.Parent = intro
	AnimeIcons.DrawStoreBasket(introIcon)

	local introTitle = Instance.new("TextLabel")
	introTitle.Position = UDim2.fromOffset(44, 3)
	introTitle.Size = UDim2.new(1, -56, 0, 18)
	introTitle.BackgroundTransparency = 1
	introTitle.Font = Enum.Font.FredokaOne
	introTitle.TextSize = 15
	introTitle.TextXAlignment = Enum.TextXAlignment.Left
	introTitle.TextColor3 = AnimeTheme.Colors.TextPink
	introTitle.Text = "Exclusive Multiverse Store"
	introTitle.ZIndex = 47
	introTitle.Parent = intro
	AnimeTheme.ApplyTextStroke(introTitle, 1.5)

	local introSub = Instance.new("TextLabel")
	introSub.Position = UDim2.fromOffset(44, 21)
	introSub.Size = UDim2.new(1, -56, 0, 15)
	introSub.BackgroundTransparency = 1
	introSub.Font = Enum.Font.Gotham
	introSub.TextSize = 11
	introSub.TextXAlignment = Enum.TextXAlignment.Left
	introSub.TextColor3 = AnimeTheme.Colors.TextSecondary
	introSub.Text = "Permanent upgrades & boosts for your squad"
	introSub.ZIndex = 47
	introSub.Parent = intro

	-- ==================== TAB 1: GAMEPASSES ====================
	local gpPage = Instance.new("Frame")
	gpPage.Position = UDim2.fromOffset(0, 48)
	gpPage.Size = UDim2.new(1, 0, 1, -48)
	gpPage.BackgroundTransparency = 1
	gpPage.ZIndex = 46
	gpPage.Parent = shell.ContentArea
	gamepassPage = gpPage

	local rowFrame = Instance.new("Frame")
	rowFrame.Position = UDim2.fromOffset(0, 0)
	rowFrame.Size = UDim2.new(1, 0, 0, 232)
	rowFrame.BackgroundTransparency = 1
	rowFrame.ZIndex = 46
	rowFrame.Parent = gpPage

	local gapScale = 0.016
	local cardScaleW = (1 - gapScale * 3) / 4
	for idx, spec in ipairs(GAMEPASS_CARDS) do
		local gpCfg = (GameConfig.Monetization.Gamepasses :: { [string]: any })[spec.Key]
		local robux = if gpCfg and gpCfg.Robux then gpCfg.Robux else spec.FallbackRobux
		local priceText = AnimeTheme.FormatNumber(robux) .. " R$"
		local xScale = (idx - 1) * (cardScaleW + gapScale)

		local _, buyHandle = buildStoreCard(
			rowFrame,
			spec.Key,
			idx,
			UDim2.fromScale(xScale, 0),
			UDim2.new(cardScaleW, 0, 1, 0),
			spec.Title,
			spec.TagPill,
			spec.NeonColor,
			spec.TintBg,
			priceText,
			function(holder)
				AnimeIcons.DrawStoreCardArt(holder, spec.ArtType)
			end,
			function()
				invokeRetention({ Action = "PromptRobuxItem", Key = spec.Key })
			end
		)
		gamepassButtons[spec.Key] = { Handle = buyHandle, PriceText = "Buy  " .. priceText }
	end

	-- Horizontal Gold POTENTIAL RESET Card (Y: 242..314)
	local goldBanner = Instance.new("Frame")
	goldBanner.Position = UDim2.fromOffset(0, 242)
	goldBanner.Size = UDim2.new(1, 0, 0, 74)
	goldBanner.BackgroundColor3 = AnimeTheme.Colors.Units.TintBg
	goldBanner.ZIndex = 47
	goldBanner.Parent = gpPage
	AnimeTheme.AddCorner(goldBanner, UDim.new(0, 12))
	AnimeTheme.AddStroke(goldBanner, 2.2, AnimeTheme.Colors.Units.Neon, 0)

	local rTitle = Instance.new("TextLabel")
	rTitle.Position = UDim2.fromOffset(16, 7)
	rTitle.Size = UDim2.new(0.62, 0, 0, 22)
	rTitle.BackgroundTransparency = 1
	rTitle.Font = Enum.Font.FredokaOne
	rTitle.TextSize = 17
	rTitle.TextXAlignment = Enum.TextXAlignment.Left
	rTitle.TextColor3 = AnimeTheme.Colors.TextGold
	rTitle.Text = "POTENTIAL RESET (B+ GUARANTEED)"
	rTitle.ZIndex = 48
	rTitle.Parent = goldBanner
	AnimeTheme.ApplyTextStroke(rTitle, 1.8)

	local rDesc = Instance.new("TextLabel")
	rDesc.Position = UDim2.fromOffset(16, 29)
	rDesc.Size = UDim2.new(0.62, 0, 0, 16)
	rDesc.BackgroundTransparency = 1
	rDesc.Font = Enum.Font.Gotham
	rDesc.TextSize = 11
	rDesc.TextXAlignment = Enum.TextXAlignment.Left
	rDesc.TextColor3 = AnimeTheme.Colors.TextPrimary
	rDesc.Text = "Reroll selected unit potential (Guaranteed B, A, or S)"
	rDesc.ZIndex = 48
	rDesc.Parent = goldBanner

	local rTarget = Instance.new("TextLabel")
	rTarget.Position = UDim2.fromOffset(16, 48)
	rTarget.Size = UDim2.new(0.42, 0, 0, 18)
	rTarget.BackgroundTransparency = 1
	rTarget.Font = Enum.Font.GothamBold
	rTarget.TextSize = 11
	rTarget.TextXAlignment = Enum.TextXAlignment.Left
	rTarget.TextColor3 = AnimeTheme.Colors.TextCyan
	rTarget.Text = "Selected Unit: --"
	rTarget.ZIndex = 48
	rTarget.Parent = goldBanner
	resetTargetLabel = rTarget

	local rDaily = Instance.new("TextLabel")
	rDaily.Position = UDim2.new(0.42, 0, 0, 48)
	rDaily.Size = UDim2.fromOffset(140, 18)
	rDaily.BackgroundTransparency = 1
	rDaily.Font = Enum.Font.GothamBold
	rDaily.TextSize = 11
	rDaily.TextXAlignment = Enum.TextXAlignment.Left
	rDaily.TextColor3 = AnimeTheme.Colors.TextGold
	rDaily.Text = "Daily Limit: 0/5"
	rDaily.ZIndex = 48
	rDaily.Parent = goldBanner
	resetDailyLabel = rDaily

	AnimeTheme.CreateJuicyButton({
		Parent = goldBanner,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(138, 42),
		Text = "2,000 R$",
		TextSize = 16,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 49,
		OnClick = function()
			local guid = UIComponents.GetSelectedUnitGUID()
			if not guid then
				UIComponents.ShowToast("Select a Unit in Units first!", "Warning")
				return
			end
			invokeRetention({
				Action = "PromptRobuxItem",
				ProductKey = "DP_ResetPotentialBPlus",
				TargetUnitGUID = guid,
			})
		end,
	})

	voucherBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = goldBanner,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -160, 0.5, 0),
		Size = UDim2.fromOffset(122, 38),
		Text = "VOUCHER (x1)",
		TextSize = 12,
		LightColor = AnimeTheme.Colors.ActionPurple.Light,
		DarkColor = AnimeTheme.Colors.ActionPurple.Dark,
		ZIndex = 49,
		OnClick = function()
			local guid = UIComponents.GetSelectedUnitGUID()
			if not guid then
				UIComponents.ShowToast("Select a Unit first!", "Warning")
				return
			end
			invokeRetention({ Action = "UseBPlusResetVoucher", TargetUnitGUID = guid })
		end,
	})
	voucherBtnHandle.Button.Visible = false

	-- Fixed Bottom PROMO CODE Strip (Y: 326..370)
	local promoBar = Instance.new("Frame")
	promoBar.Position = UDim2.fromOffset(0, 326)
	promoBar.Size = UDim2.new(1, 0, 0, 44)
	promoBar.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	promoBar.ZIndex = 47
	promoBar.Parent = gpPage
	AnimeTheme.AddCorner(promoBar, UDim.new(0, 10))
	AnimeTheme.AddStroke(promoBar, 1.4, AnimeTheme.Colors.Divider, 0)

	local pLbl = Instance.new("TextLabel")
	pLbl.Position = UDim2.fromOffset(14, 0)
	pLbl.Size = UDim2.fromOffset(114, 44)
	pLbl.BackgroundTransparency = 1
	pLbl.Font = Enum.Font.FredokaOne
	pLbl.TextSize = 15
	pLbl.TextXAlignment = Enum.TextXAlignment.Left
	pLbl.TextColor3 = AnimeTheme.Colors.TextCyan
	pLbl.Text = "PROMO CODE"
	pLbl.ZIndex = 48
	pLbl.Parent = promoBar
	AnimeTheme.ApplyTextStroke(pLbl, 1.5)

	local pInput = Instance.new("TextBox")
	pInput.Position = UDim2.fromOffset(132, 6)
	pInput.Size = UDim2.new(1, -278, 0, 32)
	pInput.BackgroundColor3 = Color3.fromHex("#080B12")
	pInput.Font = Enum.Font.GothamBold
	pInput.TextSize = 13
	pInput.TextColor3 = AnimeTheme.Colors.TextPrimary
	pInput.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	pInput.PlaceholderText = "Enter code (e.g., RELEASE2026, MULTIVERSE, ANIMEV1)..."
	pInput.Text = ""
	pInput.ClearTextOnFocus = false
	pInput.ZIndex = 48
	pInput.Parent = promoBar
	AnimeTheme.AddCorner(pInput, UDim.new(0, 8))
	AnimeTheme.AddStroke(pInput, 1.4, AnimeTheme.Colors.MutedBorder, 0)
	local piPad = Instance.new("UIPadding")
	piPad.PaddingLeft = UDim.new(0, 10)
	piPad.Parent = pInput
	inlineCodeBox = pInput

	AnimeTheme.CreateJuicyButton({
		Parent = promoBar,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(124, 32),
		Text = "REDEEM",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 49,
		OnClick = function()
			submitCode(pInput.Text)
		end,
	})

	-- ==================== TAB 2: BOOSTS & ITEMS ====================
	local bPage = Instance.new("ScrollingFrame")
	bPage.Position = UDim2.fromOffset(0, 48)
	bPage.Size = UDim2.new(1, 0, 1, -48)
	bPage.BackgroundTransparency = 1
	bPage.BorderSizePixel = 0
	bPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bPage.CanvasSize = UDim2.new(0, 0, 0, 0)
	bPage.ScrollBarThickness = 5
	bPage.Visible = false
	bPage.ZIndex = 46
	bPage.Parent = shell.ContentArea
	boostsPage = bPage

	local bGrid = Instance.new("UIGridLayout")
	bGrid.CellSize = UDim2.fromOffset(186, 218)
	bGrid.CellPadding = UDim2.fromOffset(12, 12)
	bGrid.SortOrder = Enum.SortOrder.LayoutOrder
	bGrid.Parent = bPage

	local bPad = Instance.new("UIPadding")
	bPad.PaddingTop = UDim.new(0, 4)
	bPad.PaddingLeft = UDim.new(0, 4)
	bPad.PaddingBottom = UDim.new(0, 8)
	bPad.Parent = bPage

	for idx, bSpec in ipairs(BOOST_CARDS) do
		local dp = (GameConfig.Monetization.DevProducts :: { [string]: any })[bSpec.Key]
		local robux = if dp and dp.Robux then dp.Robux else 99
		buildStoreCard(
			bPage,
			bSpec.Key,
			idx,
			nil,
			UDim2.fromOffset(186, 218),
			bSpec.Title,
			bSpec.TagPill,
			bSpec.NeonColor,
			bSpec.TintBg,
			AnimeTheme.FormatNumber(robux) .. " R$",
			function(holder)
				AnimeIcons.DrawBoostCardArt(holder, bSpec.Key)
			end,
			function()
				invokeRetention({ Action = "PromptRobuxItem", ProductKey = bSpec.Key })
			end
		)
	end

	-- ==================== TAB 3: CODES & GROUP REWARD ====================
	local cPage = Instance.new("Frame")
	cPage.Position = UDim2.fromOffset(0, 48)
	cPage.Size = UDim2.new(1, 0, 1, -48)
	cPage.BackgroundTransparency = 1
	cPage.Visible = false
	cPage.ZIndex = 46
	cPage.Parent = shell.ContentArea
	codesPage = cPage

	local cCard = Instance.new("Frame")
	cCard.Size = UDim2.new(1, 0, 0, 190)
	cCard.BackgroundColor3 = AnimeTheme.Colors.CardBg
	cCard.ZIndex = 47
	cCard.Parent = cPage
	AnimeTheme.AddCorner(cCard, UDim.new(0, 12))
	AnimeTheme.AddStroke(cCard, 1.8, AnimeTheme.Colors.Equipment.Neon, 0)

	local cTitle = Instance.new("TextLabel")
	cTitle.Position = UDim2.fromOffset(20, 18)
	cTitle.Size = UDim2.new(1, -40, 0, 28)
	cTitle.BackgroundTransparency = 1
	cTitle.Font = Enum.Font.FredokaOne
	cTitle.TextSize = 20
	cTitle.TextXAlignment = Enum.TextXAlignment.Left
	cTitle.TextColor3 = AnimeTheme.Colors.TextCyan
	cTitle.Text = "REDEEM PROMO CODES"
	cTitle.ZIndex = 48
	cTitle.Parent = cCard
	AnimeTheme.ApplyTextStroke(cTitle, 1.8)

	local cHint = Instance.new("TextLabel")
	cHint.Position = UDim2.fromOffset(20, 50)
	cHint.Size = UDim2.new(1, -40, 0, 20)
	cHint.BackgroundTransparency = 1
	cHint.Font = Enum.Font.GothamBold
	cHint.TextSize = 12
	cHint.TextXAlignment = Enum.TextXAlignment.Left
	cHint.TextColor3 = AnimeTheme.Colors.TextSecondary
	cHint.Text = "Try active launch codes: RELEASE2026, MULTIVERSE, THIENMENH, ANIMEV1"
	cHint.ZIndex = 48
	cHint.Parent = cCard

	local cBox = Instance.new("TextBox")
	cBox.Position = UDim2.fromOffset(20, 86)
	cBox.Size = UDim2.new(1, -210, 0, 46)
	cBox.BackgroundColor3 = Color3.fromHex("#080B12")
	cBox.Font = Enum.Font.GothamBold
	cBox.TextSize = 15
	cBox.TextColor3 = AnimeTheme.Colors.TextPrimary
	cBox.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	cBox.PlaceholderText = "Type promo code here..."
	cBox.Text = ""
	cBox.ClearTextOnFocus = false
	cBox.ZIndex = 48
	cBox.Parent = cCard
	AnimeTheme.AddCorner(cBox, UDim.new(0, 10))
	AnimeTheme.AddStroke(cBox, 1.6, AnimeTheme.Colors.Equipment.Neon, 0.35)
	local cPad = Instance.new("UIPadding")
	cPad.PaddingLeft = UDim.new(0, 14)
	cPad.Parent = cBox
	codesTabBox = cBox

	AnimeTheme.CreateJuicyButton({
		Parent = cCard,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 86),
		Size = UDim2.fromOffset(156, 46),
		Text = "REDEEM",
		TextSize = 17,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 49,
		OnClick = function()
			submitCode(cBox.Text)
		end,
	})

	-- Group Member Bonus Card
	local grpCard = Instance.new("Frame")
	grpCard.Position = UDim2.fromOffset(0, 204)
	grpCard.Size = UDim2.new(1, 0, 0, 118)
	grpCard.BackgroundColor3 = AnimeTheme.Colors.Store.TintBg
	grpCard.ZIndex = 47
	grpCard.Parent = cPage
	AnimeTheme.AddCorner(grpCard, UDim.new(0, 12))
	AnimeTheme.AddStroke(grpCard, 1.8, AnimeTheme.Colors.Store.Neon, 0)

	local gTitle = Instance.new("TextLabel")
	gTitle.Position = UDim2.fromOffset(20, 16)
	gTitle.Size = UDim2.new(0.6, 0, 0, 24)
	gTitle.BackgroundTransparency = 1
	gTitle.Font = Enum.Font.FredokaOne
	gTitle.TextSize = 18
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.TextColor3 = AnimeTheme.Colors.TextPink
	gTitle.Text = "COMMUNITY GROUP BONUS"
	gTitle.ZIndex = 48
	gTitle.Parent = grpCard
	AnimeTheme.ApplyTextStroke(gTitle, 1.6)

	local gr = GameConfig.Retention.GroupReward
	local gDesc = Instance.new("TextLabel")
	gDesc.Position = UDim2.fromOffset(20, 46)
	gDesc.Size = UDim2.new(0.62, 0, 0, 40)
	gDesc.BackgroundTransparency = 1
	gDesc.Font = Enum.Font.GothamBold
	gDesc.TextSize = 13
	gDesc.TextWrapped = true
	gDesc.TextXAlignment = Enum.TextXAlignment.Left
	gDesc.TextColor3 = AnimeTheme.Colors.TextPrimary
	gDesc.Text = string.format("Reward: %s Gold + %d Gems + %d EXP Essence", AnimeTheme.FormatNumber(gr.Gold), gr.Gems, gr.ExpEssence)
	gDesc.ZIndex = 48
	gDesc.Parent = grpCard

	groupBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = grpCard,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -20, 0.5, 0),
		Size = UDim2.fromOffset(210, 46),
		Text = "CLAIM GROUP REWARD",
		TextSize = 15,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 49,
		OnClick = function()
			invokeRetention({ Action = "ClaimGroupReward" })
		end,
	})

	setTab("Gamepasses")
end

function StoreModalUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(refreshFromProfile)
end

return StoreModalUI
