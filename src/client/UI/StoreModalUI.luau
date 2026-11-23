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
	ArtKey: string,
	NeonColor: Color3,
	TintBg: Color3,
	FallbackRobux: number,
}

type BoostCardSpec = {
	Key: string,
	Title: string,
	TagPill: string,
	ArtKey: string,
	NeonColor: Color3,
	TintBg: Color3,
}

local GAMEPASS_CARDS: { GamepassCardSpec } = {
	{
		Key = "GP_ExtraSquadSlots",
		Title = "+2 Squad Slots",
		TagPill = "Permanent",
		ArtKey = "Store_SquadSlots",
		NeonColor = Color3.fromHex("#38BDF8"),
		TintBg = Color3.fromHex("#081722"),
		FallbackRobux = 350,
	},
	{
		Key = "GP_RemoteEggAndMulti",
		Title = "Remote Summon",
		TagPill = "Roll Anywhere",
		ArtKey = "Store_RemoteSummon",
		NeonColor = Color3.fromHex("#A855F7"),
		TintBg = Color3.fromHex("#160B24"),
		FallbackRobux = 150,
	},
	{
		Key = "GP_FastTeleportVIP",
		Title = "Teleport",
		TagPill = "Fast Travel",
		ArtKey = "Store_Teleport",
		NeonColor = Color3.fromHex("#2DD4BF"),
		TintBg = Color3.fromHex("#071C1B"),
		FallbackRobux = 100,
	},
	{
		Key = "GP_LuckyMiner",
		Title = "Mine Ore x2",
		TagPill = "Rare Ore Boost",
		ArtKey = "Store_MineOre",
		NeonColor = Color3.fromHex("#F97316"),
		TintBg = Color3.fromHex("#1E1007"),
		FallbackRobux = 249,
	},
	{
		Key = "GP_AutoClick",
		Title = "Auto-Click",
		TagPill = "Auto Combat Click",
		ArtKey = "Store_AutoClick",
		NeonColor = Color3.fromHex("#38BDF8"),
		TintBg = Color3.fromHex("#081722"),
		FallbackRobux = 199,
	},
}

local BOOST_CARDS: { BoostCardSpec } = {
	{
		Key = "DP_ShopMythicUnit",
		Title = "Mythic Goku",
		TagPill = "Special Unit",
		ArtKey = "Units",
		NeonColor = Color3.fromHex("#F87171"),
		TintBg = Color3.fromHex("#220B0D"),
	},
	{
		Key = "DP_LuckPotion30m",
		Title = "2x Luck (30m)",
		TagPill = "+100% Luck",
		ArtKey = "Store_PotentialReset",
		NeonColor = Color3.fromHex("#4ADE80"),
		TintBg = Color3.fromHex("#081D11"),
	},
	{
		Key = "DP_DamagePotion30m",
		Title = "2x DMG (30m)",
		TagPill = "+100% Damage",
		ArtKey = "Stat_DMG",
		NeonColor = Color3.fromHex("#F97316"),
		TintBg = Color3.fromHex("#1E1007"),
	},
	{
		Key = "DP_InstantRevive",
		Title = "Instant Revive",
		TagPill = "Revive Squad",
		ArtKey = "Stat_HP",
		NeonColor = Color3.fromHex("#38BDF8"),
		TintBg = Color3.fromHex("#081722"),
	},
	{
		Key = "DP_ServerBuff15m",
		Title = "Server Boost",
		TagPill = "+50% Luck & DMG",
		ArtKey = "Skill",
		NeonColor = Color3.fromHex("#C084FC"),
		TintBg = Color3.fromHex("#160D24"),
	},
	{
		Key = "DP_ResourceBundle",
		Title = "Starter Pack",
		TagPill = "100K G + 500 Gem",
		ArtKey = "Coin",
		NeonColor = Color3.fromHex("#FBBF24"),
		TintBg = Color3.fromHex("#1C1507"),
	},
	{
		Key = "DP_ProtectionHammerPack",
		Title = "3x Protect Hammer",
		TagPill = "Safe Enhance",
		ArtKey = "Store_MineOre",
		NeonColor = Color3.fromHex("#60A5FA"),
		TintBg = Color3.fromHex("#091622"),
	},
}

local StoreModalUI = {}

local initialized = false
local started = false
local activeTab: StoreTab = "Gamepasses"
local isBusy = false
local modalShell: UIComponents.ModalShellHandle? = nil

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
		resetDailyLabel.Text = string.format("%d/%d Daily", resetCount, maxDaily)
	end

	local selGuid = UIComponents.GetSelectedUnitGUID()
	local selUnit = if profile and selGuid and profile.Units then profile.Units[selGuid] else nil
	local selDef = if selUnit then GameConfig.Units[selUnit.UnitId] else nil
	if resetTargetLabel then
		resetTargetLabel.Text = if selUnit
			then string.format("Target: %s [%s]", if selDef then selDef.Name else selUnit.UnitId, selUnit.Potential)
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
	artKey: string,
	neonColor: Color3,
	tintBg: Color3,
	priceText: string,
	onBuy: () -> ()
): (Frame, AnimeTheme.JuicyBtnHandle)
	local card = AnimeTheme.CreateInnerCard(
		parent,
		size,
		pos or UDim2.fromOffset(0, 0),
		neonColor,
		47
	)
	card.Name = name
	card.LayoutOrder = layoutOrder

	-- AI Chrome_SlotFrame 78x78 icon box
	local iconSlot = AnimeTheme.CreateSlotCard(
		card,
		UDim2.fromOffset(78, 78),
		UDim2.new(0.5, -39, 0, 14),
		neonColor,
		48,
		tintBg
	)
	local storeIcon = AnimeIcons.CreateImage(iconSlot.Inner, artKey, {
		Name = "StoreCardIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.84, 0.84),
		DropShadow = true,
		ZIndex = 50,
	})
	AnimeTheme.AttachCardHover(card, card:FindFirstChildOfClass("UIStroke"), storeIcon, 1.02)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(8, 100)
	titleLbl.Size = UDim2.new(1, -16, 0, 26)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 16
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = neonColor
	titleLbl.Text = title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 49
	titleLbl.Parent = card
	local titleConstraint = Instance.new("UITextSizeConstraint")
	titleConstraint.MinTextSize = 11
	titleConstraint.MaxTextSize = 16
	titleConstraint.Parent = titleLbl
	AnimeTheme.ApplyTextStroke(titleLbl, 1.6)

	local pillBox = AnimeTheme.CreateInnerCard(
		card,
		UDim2.new(1, -20, 0, 24),
		UDim2.new(0.5, 0, 0, 134),
		AnimeTheme.Colors.MutedBorder,
		48,
		Vector2.new(0.5, 0)
	)
	local pillLbl = Instance.new("TextLabel")
	pillLbl.Position = UDim2.fromOffset(4, 0)
	pillLbl.Size = UDim2.new(1, -8, 1, 0)
	pillLbl.BackgroundTransparency = 1
	pillLbl.Font = Enum.Font.GothamBold
	pillLbl.TextSize = 11
	pillLbl.TextScaled = true
	pillLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	pillLbl.Text = pillText
	pillLbl.ZIndex = 50
	pillLbl.Parent = pillBox
	local pillConstraint = Instance.new("UITextSizeConstraint")
	pillConstraint.MinTextSize = 8
	pillConstraint.MaxTextSize = 11
	pillConstraint.Parent = pillLbl

	local buyBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -20, 0, 38),
		Text = priceText,
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		IconKey = "Store_RobuxIcon",
		SparkOnClick = true,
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
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshFromProfile(UIComponents.GetProfile())
		end,
	})
	modalShell = shell

	-- TopBarSlot: 3 Pill Tabs (Gamepasses, Boosts & Items, Codes)
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 10)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	tabHandles.Gamepasses = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Gamepasses", UDim2.fromOffset(118, 28), AnimeTheme.Colors.Store.Neon, function()
		setTab("Gamepasses")
	end, 1, 56)

	tabHandles.Boosts = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Boosts & Items", UDim2.fromOffset(132, 28), AnimeTheme.Colors.Achievements.Neon, function()
		setTab("Boosts")
	end, 2, 56)

	tabHandles.Codes = AnimeTheme.CreatePillTab(shell.TopBarSlot, "Codes", UDim2.fromOffset(92, 28), AnimeTheme.Colors.Inventory.Neon, function()
		setTab("Codes")
	end, 3, 56)

	-- Slim AI Intro Banner (Y: 0..40)
	local intro = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(1, 0, 0, 40),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Store.Neon,
		46
	)

	AnimeIcons.CreateImage(intro, "Store", {
		Name = "IntroStoreIconAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		DropShadow = true,
		ZIndex = 48,
	})

	local introTitle = Instance.new("TextLabel")
	introTitle.Position = UDim2.fromOffset(44, 5)
	introTitle.Size = UDim2.new(1, -56, 0, 16)
	introTitle.BackgroundTransparency = 1
	introTitle.Font = Enum.Font.FredokaOne
	introTitle.TextSize = 14
	introTitle.TextXAlignment = Enum.TextXAlignment.Left
	introTitle.TextColor3 = AnimeTheme.Colors.TextPink
	introTitle.Text = "Exclusive Multiverse Store"
	introTitle.ZIndex = 48
	introTitle.Parent = intro
	AnimeTheme.ApplyTextStroke(introTitle, 1.5)

	local introSub = Instance.new("TextLabel")
	introSub.Position = UDim2.fromOffset(44, 21)
	introSub.Size = UDim2.new(1, -56, 0, 14)
	introSub.BackgroundTransparency = 1
	introSub.Font = Enum.Font.GothamBold
	introSub.TextSize = 11
	introSub.TextXAlignment = Enum.TextXAlignment.Left
	introSub.TextColor3 = AnimeTheme.Colors.TextSecondary
	introSub.Text = "Permanent upgrades & boosts for your squad"
	introSub.ZIndex = 48
	introSub.Parent = intro
	AnimeTheme.ApplyTextConstraint(introSub, 8, 11)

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

	local gapScale = 0.012
	local cardCount = math.max(1, #GAMEPASS_CARDS)
	local cardScaleW = (1 - gapScale * (cardCount - 1)) / cardCount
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
			spec.ArtKey,
			spec.NeonColor,
			spec.TintBg,
			priceText,
			function()
				invokeRetention({ Action = "PromptRobuxItem", Key = spec.Key })
			end
		)
		gamepassButtons[spec.Key] = { Handle = buyHandle, PriceText = priceText }
	end

	-- Horizontal Gold POTENTIAL RESET (B+ GUARANTEED) Banner (Y: 242..316)
	local goldBanner = AnimeTheme.CreateInnerCard(
		gpPage,
		UDim2.new(1, 0, 0, 74),
		UDim2.fromOffset(0, 242),
		AnimeTheme.Colors.Units.Neon,
		47
	)

	local resetSlot = AnimeTheme.CreateSlotCard(
		goldBanner,
		UDim2.fromOffset(56, 56),
		UDim2.new(0, 12, 0.5, -28),
		AnimeTheme.Colors.Units.Neon,
		48,
		AnimeTheme.Colors.Units.TintBg
	)
	AnimeIcons.CreateImage(resetSlot.Inner, "Store_PotentialReset", {
		Name = "PotentialResetIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.86),
		DropShadow = true,
		ZIndex = 50,
	})

	local rTitle = Instance.new("TextLabel")
	rTitle.Position = UDim2.fromOffset(80, 7)
	rTitle.Size = UDim2.new(0.56, 0, 0, 22)
	rTitle.BackgroundTransparency = 1
	rTitle.Font = Enum.Font.FredokaOne
	rTitle.TextSize = 17
	rTitle.TextXAlignment = Enum.TextXAlignment.Left
	rTitle.TextColor3 = AnimeTheme.Colors.TextGold
	rTitle.Text = "POTENTIAL RESET (B+ GUARANTEED)"
	rTitle.ZIndex = 49
	rTitle.Parent = goldBanner
	AnimeTheme.ApplyTextStroke(rTitle, 1.8)

	local rDesc = Instance.new("TextLabel")
	rDesc.Position = UDim2.fromOffset(80, 29)
	rDesc.Size = UDim2.new(0.56, 0, 0, 16)
	rDesc.BackgroundTransparency = 1
	rDesc.Font = Enum.Font.GothamBold
	rDesc.TextSize = 11
	rDesc.TextXAlignment = Enum.TextXAlignment.Left
	rDesc.TextColor3 = AnimeTheme.Colors.TextPrimary
	rDesc.Text = "Reroll selected unit potential (Guaranteed B, A, or S)"
	rDesc.ZIndex = 49
	rDesc.Parent = goldBanner
	AnimeTheme.ApplyTextConstraint(rDesc, 8, 11)

	local rTarget = Instance.new("TextLabel")
	rTarget.Position = UDim2.fromOffset(80, 48)
	rTarget.Size = UDim2.fromOffset(220, 18)
	rTarget.BackgroundTransparency = 1
	rTarget.Font = Enum.Font.GothamBold
	rTarget.TextSize = 11
	rTarget.TextXAlignment = Enum.TextXAlignment.Left
	rTarget.TextColor3 = AnimeTheme.Colors.TextCyan
	rTarget.Text = "Target: --"
	rTarget.ZIndex = 49
	rTarget.Parent = goldBanner
	resetTargetLabel = rTarget

	local rDaily = Instance.new("TextLabel")
	rDaily.Position = UDim2.fromOffset(308, 48)
	rDaily.Size = UDim2.fromOffset(120, 18)
	rDaily.BackgroundTransparency = 1
	rDaily.Font = Enum.Font.GothamBold
	rDaily.TextSize = 11
	rDaily.TextXAlignment = Enum.TextXAlignment.Left
	rDaily.TextColor3 = AnimeTheme.Colors.TextGold
	rDaily.Text = "0/5 Daily"
	rDaily.ZIndex = 49
	rDaily.Parent = goldBanner
	resetDailyLabel = rDaily

	AnimeTheme.CreateJuicyButton({
		Parent = goldBanner,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(146, 42),
		Text = "2,000 R$",
		TextSize = 15,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		IconKey = "Store_RobuxIcon",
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
		Position = UDim2.new(1, -168, 0.5, 0),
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

	-- Bottom CODES Strip (Y: 326..370)
	local promoBar = AnimeTheme.CreateInnerCard(
		gpPage,
		UDim2.new(1, 0, 0, 44),
		UDim2.fromOffset(0, 326),
		AnimeTheme.Colors.Divider,
		47
	)

	local pLbl = Instance.new("TextLabel")
	pLbl.Position = UDim2.fromOffset(14, 0)
	pLbl.Size = UDim2.fromOffset(96, 44)
	pLbl.BackgroundTransparency = 1
	pLbl.Font = Enum.Font.FredokaOne
	pLbl.TextSize = 15
	pLbl.TextXAlignment = Enum.TextXAlignment.Left
	pLbl.TextColor3 = AnimeTheme.Colors.TextCyan
	pLbl.Text = "CODES"
	pLbl.ZIndex = 49
	pLbl.Parent = promoBar
	AnimeTheme.ApplyTextStroke(pLbl, 1.5)

	local inputCard = AnimeTheme.CreateInnerCard(
		promoBar,
		UDim2.new(1, -258, 0, 32),
		UDim2.fromOffset(112, 6),
		AnimeTheme.Colors.MutedBorder,
		48
	)
	local pInput = Instance.new("TextBox")
	pInput.Position = UDim2.fromOffset(10, 0)
	pInput.Size = UDim2.new(1, -20, 1, 0)
	pInput.BackgroundTransparency = 1
	pInput.Font = Enum.Font.GothamBold
	pInput.TextSize = 13
	pInput.TextXAlignment = Enum.TextXAlignment.Left
	pInput.TextColor3 = AnimeTheme.Colors.TextPrimary
	pInput.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	pInput.PlaceholderText = "Enter promo code (RELEASE2026, MULTIVERSE, ANIMEV1)..."
	pInput.Text = ""
	pInput.ClearTextOnFocus = false
	pInput.ZIndex = 50
	pInput.Parent = inputCard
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
		SparkOnClick = true,
		ZIndex = 49,
		OnClick = function()
			submitCode(pInput.Text)
		end,
	})

	-- ==================== TAB 2: BOOSTS & ITEMS ====================
	local bPage = Instance.new("ScrollingFrame")
	bPage.Position = UDim2.fromOffset(0, 48)
	bPage.Size = UDim2.new(1, 0, 1, -48)
	bPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bPage.CanvasSize = UDim2.new(0, 0, 0, 0)
	bPage.Visible = false
	bPage.ZIndex = 46
	bPage.Parent = shell.ContentArea
	AnimeTheme.StyleScrollingFrame(bPage)
	boostsPage = bPage

	local bGrid = Instance.new("UIGridLayout")
	bGrid.CellSize = UDim2.fromOffset(180, 218)
	bGrid.CellPadding = UDim2.fromOffset(10, 12)
	bGrid.SortOrder = Enum.SortOrder.LayoutOrder
	bGrid.Parent = bPage

	local bPad = Instance.new("UIPadding")
	bPad.PaddingTop = UDim.new(0, 10)
	bPad.PaddingLeft = UDim.new(0, 10)
	bPad.PaddingRight = UDim.new(0, 10)
	bPad.PaddingBottom = UDim.new(0, 10)
	bPad.Parent = bPage

	for idx, bSpec in ipairs(BOOST_CARDS) do
		local dp = (GameConfig.Monetization.DevProducts :: { [string]: any })[bSpec.Key]
		local robux = if dp and dp.Robux then dp.Robux else 99
		buildStoreCard(
			bPage,
			bSpec.Key,
			idx,
			nil,
			UDim2.fromOffset(180, 218),
			bSpec.Title,
			bSpec.TagPill,
			bSpec.ArtKey,
			bSpec.NeonColor,
			bSpec.TintBg,
			AnimeTheme.FormatNumber(robux) .. " R$",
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

	local cCard = AnimeTheme.CreateInnerCard(
		cPage,
		UDim2.new(1, 0, 0, 190),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Equipment.Neon,
		47
	)

	local cTitle = Instance.new("TextLabel")
	cTitle.Position = UDim2.fromOffset(20, 18)
	cTitle.Size = UDim2.new(1, -40, 0, 28)
	cTitle.BackgroundTransparency = 1
	cTitle.Font = Enum.Font.FredokaOne
	cTitle.TextSize = 20
	cTitle.TextXAlignment = Enum.TextXAlignment.Left
	cTitle.TextColor3 = AnimeTheme.Colors.TextCyan
	cTitle.Text = "REDEEM PROMO CODES"
	cTitle.ZIndex = 49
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
	cHint.ZIndex = 49
	cHint.Parent = cCard

	local cInputCard = AnimeTheme.CreateInnerCard(
		cCard,
		UDim2.new(1, -210, 0, 46),
		UDim2.fromOffset(20, 86),
		AnimeTheme.Colors.Equipment.Neon,
		48
	)
	local cBox = Instance.new("TextBox")
	cBox.Position = UDim2.fromOffset(14, 0)
	cBox.Size = UDim2.new(1, -28, 1, 0)
	cBox.BackgroundTransparency = 1
	cBox.Font = Enum.Font.GothamBold
	cBox.TextSize = 15
	cBox.TextXAlignment = Enum.TextXAlignment.Left
	cBox.TextColor3 = AnimeTheme.Colors.TextPrimary
	cBox.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	cBox.PlaceholderText = "Type promo code here..."
	cBox.Text = ""
	cBox.ClearTextOnFocus = false
	cBox.ZIndex = 50
	cBox.Parent = cInputCard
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
		SparkOnClick = true,
		ZIndex = 49,
		OnClick = function()
			submitCode(cBox.Text)
		end,
	})

	local grpCard = AnimeTheme.CreateInnerCard(
		cPage,
		UDim2.new(1, 0, 0, 118),
		UDim2.fromOffset(0, 204),
		AnimeTheme.Colors.Store.Neon,
		47
	)

	local gTitle = Instance.new("TextLabel")
	gTitle.Position = UDim2.fromOffset(20, 16)
	gTitle.Size = UDim2.new(0.6, 0, 0, 24)
	gTitle.BackgroundTransparency = 1
	gTitle.Font = Enum.Font.FredokaOne
	gTitle.TextSize = 18
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.TextColor3 = AnimeTheme.Colors.TextPink
	gTitle.Text = "COMMUNITY GROUP BONUS"
	gTitle.ZIndex = 49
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
	gDesc.ZIndex = 49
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
		SparkOnClick = true,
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
	UIComponents.OnProfileChanged(function(profile: Types.PlayerProfileData)
		if not modalShell or not modalShell.IsOpen() then
			return
		end
		refreshFromProfile(profile)
	end)
end

return StoreModalUI
