--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.LivingUIMotion)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)
local UIComponents = require(script.Parent.UIComponents)
local UITheme = require(script.Parent.UITheme)
local GlassPrimitives = require(script.Parent.InventoryHub.GlassPrimitives)

type StoreTab = "Gamepasses" | "Boosts" | "Codes"

type FlatTabHandle = {
	SetActive: (active: boolean) -> (),
	Button: TextButton,
}

type CardSpec = {
	Key: string,
	Title: string,
	BadgeText: string,
	ArtKey: string,
	NeonColor: Color3,
	TopHue: Color3,
	BottomHue: Color3,
	TintBg: Color3,
	FallbackRobux: number?,
	Featured: boolean?,
	IsMythic: boolean?,
	UnitPreviewId: string?,
	Subtitle: string,
	Perks: { string },
	Description: string,
	Tags: { UIComponents.TooltipTag },
	ActionPayloadKey: "Key" | "ProductKey",
}

local GAMEPASS_CARDS: { CardSpec } = {
	{
		Key = "GP_ExtraSquadSlots",
		Title = "+1 Squad Slot",
		BadgeText = "BEST SELLER",
		ArtKey = "Store_SquadSlots",
		NeonColor = AnimeTheme.Colors.AccentCyan,
		TopHue = UITheme.Palette.Accents.Cyan.Base,
		BottomHue = UITheme.Palette.Accents.Cyan.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		FallbackRobux = 399,
		Featured = true,
		Subtitle = "PERMANENT PASS",
		Perks = { "Deploy 5 Units instead of 4", "Major Tower DPS & wave surge" },
		Description = "Deploy 5 Units instead of 4 on the Tower Tactical Grid for higher squad DPS and survivability.",
		Tags = {
			{ Text = "PERMANENT", Color = AnimeTheme.Colors.AccentCyan },
			{ Text = "5-UNIT SQUAD", Color = AnimeTheme.Colors.TextGreen },
		},
		ActionPayloadKey = "Key",
	},
	{
		Key = "GP_RemoteEggAndMulti",
		Title = "Remote Banner",
		BadgeText = "MOST POPULAR",
		ArtKey = "Store_RemoteSummon",
		NeonColor = AnimeTheme.Colors.AccentViolet,
		TopHue = UITheme.Palette.Accents.Purple.Base,
		BottomHue = UITheme.Palette.Accents.Purple.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		FallbackRobux = 449,
		Featured = true,
		Subtitle = "PERMANENT PASS",
		Perks = { "Summon from anywhere in world", "10x instant pull animation speed" },
		Description = "Open the Hourly Rotating Banner anywhere and summon 10x faster without visiting the Altar.",
		Tags = {
			{ Text = "PERMANENT", Color = AnimeTheme.Colors.AccentViolet },
			{ Text = "REMOTE 10X", Color = AnimeTheme.Colors.AccentGold },
		},
		ActionPayloadKey = "Key",
	},
	{
		Key = "GP_LuckyMiner",
		Title = "Lucky Miner",
		BadgeText = "1.5x YIELD",
		ArtKey = "Store_MineOre",
		NeonColor = UITheme.Palette.Accents.Bronze.Base,
		TopHue = UITheme.Palette.Accents.Bronze.Base,
		BottomHue = UITheme.Palette.Accents.Bronze.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		FallbackRobux = 249,
		Featured = false,
		Subtitle = "PERMANENT PASS",
		Perks = { "+50% Ore yield across 3 Mines", "Faster Forge +7 progression" },
		Description = "Permanently boosts ore and crystal production yield by +50% across all 3 Mine Zones.",
		Tags = {
			{ Text = "PERMANENT", Color = UITheme.Palette.Accents.Bronze.Base },
			{ Text = "1.5X MINE ORE", Color = AnimeTheme.Colors.TextGreen },
		},
		ActionPayloadKey = "Key",
	},
}

local BOOST_CARDS: { CardSpec } = {
	{
		Key = "DP_ShopMythicUnit",
		Title = "Mythic Son Goku",
		BadgeText = "MYTHICAL",
		ArtKey = "Units",
		NeonColor = AnimeTheme.Colors.TextRed,
		TopHue = AnimeTheme.Colors.Rarity.Mythical.Main,
		BottomHue = UITheme.Palette.Accents.Red.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		Featured = true,
		IsMythic = true,
		UnitPreviewId = "Goku",
		Subtitle = "INSTANT MYTHIC RECRUIT",
		Perks = { "AoE Kamehameha Burst", "+17% Limit Breaker Passive" },
		Description = "Instantly recruits Mythical Son Goku (AoE Kamehameha, +17% Limit Breaker passive) into your Unit Bag.",
		Tags = {
			{ Text = "MYTHICAL", Color = AnimeTheme.Colors.Rarity.Mythical.Main },
			{ Text = "INSTANT UNIT", Color = AnimeTheme.Colors.AccentGold },
		},
		ActionPayloadKey = "ProductKey",
	},
	{
		Key = "DP_ResourceBundle",
		Title = "Starter Tower Pack",
		BadgeText = "BEST VALUE",
		ArtKey = "Summon_ShopPack",
		NeonColor = UITheme.Palette.Accents.Gold.Base,
		TopHue = AnimeTheme.Colors.AccentGold,
		BottomHue = UITheme.Palette.Accents.Gold.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		Featured = true,
		Subtitle = "ECONOMY BUNDLE",
		Perks = { "50,000 TowerCoin", "500 Summon Gems" },
		Description = "Instantly grants 50,000 TowerCoin and 500 Gems to upgrade Soul Tower, Forge gear, and summon heroes.",
		Tags = {
			{ Text = "50K COIN", Color = AnimeTheme.Colors.AccentGold },
			{ Text = "500 GEMS", Color = AnimeTheme.Colors.AccentCyan },
		},
		ActionPayloadKey = "ProductKey",
	},
	{
		Key = "DP_LuckPotion30m",
		Title = "2x Luck Potion",
		BadgeText = "+100% LUCK",
		ArtKey = "Item_LuckPotion_30m",
		NeonColor = AnimeTheme.Colors.TextGreen,
		TopHue = UITheme.Palette.Accents.Green.Base,
		BottomHue = UITheme.Palette.Accents.Green.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		Subtitle = "30 MIN BUFF",
		Perks = { "+100% Summon & Drop Luck", "Stacks with Server Boosts" },
		Description = "Grants +100% Summon & Drop Luck for 30 minutes. Stacks with Achievements and Server Boosts.",
		Tags = {
			{ Text = "+100% LUCK", Color = AnimeTheme.Colors.TextGreen },
			{ Text = "30 MIN", Color = AnimeTheme.Colors.AccentCyan },
		},
		ActionPayloadKey = "ProductKey",
	},
	{
		Key = "DP_DamagePotion30m",
		Title = "2x Damage Potion",
		BadgeText = "+100% DMG",
		ArtKey = "Item_DamagePotion_30m",
		NeonColor = UITheme.Palette.Accents.Bronze.Base,
		TopHue = UITheme.Palette.Accents.Bronze.Base,
		BottomHue = UITheme.Palette.Accents.Bronze.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		Subtitle = "30 MIN BUFF",
		Perks = { "+100% Squad Damage", "Applies in Tower & Bosses" },
		Description = "Doubles your entire squad's Damage (+100% DMG) across Tower Floors and Boss Raids for 30 minutes.",
		Tags = {
			{ Text = "+100% DMG", Color = UITheme.Palette.Accents.Bronze.Base },
			{ Text = "30 MIN", Color = AnimeTheme.Colors.AccentCyan },
		},
		ActionPayloadKey = "ProductKey",
	},
	{
		Key = "DP_ServerBuff15m",
		Title = "Server-Wide Boost",
		BadgeText = "+50% SERVER",
		ArtKey = "Profile_GlobalDmg",
		NeonColor = AnimeTheme.Colors.AccentViolet,
		TopHue = UITheme.Palette.Accents.Purple.Base,
		BottomHue = UITheme.Palette.Accents.Purple.Dark,
		TintBg = UITheme.Palette.Surfaces.Inset,
		Subtitle = "15 MIN GLOBAL",
		Perks = { "+50% Luck & DMG for all", "Server announcement banner" },
		Description = "Activates +50% Luck and +50% Damage for EVERY player in your server for 15 minutes.",
		Tags = {
			{ Text = "SERVER-WIDE", Color = AnimeTheme.Colors.AccentViolet },
			{ Text = "15 MIN", Color = AnimeTheme.Colors.AccentCyan },
		},
		ActionPayloadKey = "ProductKey",
	},
}

local PUBLIC_PROMO_CODES = {
	{ Code = "RELEASE2026", Reward = "10K Coin + 200 Gems" },
	{ Code = "TOWERV2", Reward = "25K Coin + 350 Gems + Hammer" },
	{ Code = "THIENMENH", Reward = "15K Coin + 200 Gems + Hammer" },
}

local StoreModalUI = {}

local initialized = false
local started = false
local activeTab: StoreTab = "Gamepasses"
local isBusy = false
local modalShell: UIComponents.ModalShellHandle? = nil

local tabHandles: { [StoreTab]: FlatTabHandle } = {}
local tabUnderline: Frame? = nil
local underlineTween: Tween? = nil
local underlineInitialized = false
local gamepassPage: Frame? = nil
local boostsPage: Frame? = nil
local codesPage: Frame? = nil

type GamepassBtnEntry = {
	Handle: AnimeTheme.JuicyBtnHandle,
	PriceText: string,
	SetPriceDisplay: (text: string, isOwned: boolean) -> (),
}

local gamepassButtons: { [string]: GamepassBtnEntry } = {}
local ownedSummaryLbl: TextLabel? = nil
local ownedSummaryChip: Frame? = nil
local resetDailyLabel: TextLabel? = nil
local resetTargetLabel: TextLabel? = nil
local resetProgressFill: Frame? = nil
local voucherBtnHandle: GlassPrimitives.GlassButtonHandle? = nil
local groupBtnHandle: any = nil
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

local STORE_TAB_BOUNDS: { [StoreTab]: { X: number, Width: number } } = {
	Gamepasses = { X = 0, Width = 96 },
	Boosts = { X = 106, Width = 116 },
	Codes = { X = 232, Width = 68 },
}

local function setTab(tab: StoreTab)
	activeTab = tab
	for key, handle in pairs(tabHandles) do
		handle.SetActive(key == tab)
	end
	if gamepassPage then gamepassPage.Visible = (tab == "Gamepasses") end
	if boostsPage then boostsPage.Visible = (tab == "Boosts") end
	if codesPage then codesPage.Visible = (tab == "Codes") end
	if ownedSummaryChip then ownedSummaryChip.Visible = (tab == "Gamepasses") end

	local bounds = STORE_TAB_BOUNDS[tab]
	if bounds and tabUnderline then
		local targetPos = UDim2.fromOffset(bounds.X, 34)
		local targetSize = UDim2.fromOffset(bounds.Width, 2)
		if not underlineInitialized then
			tabUnderline.Position = targetPos
			tabUnderline.Size = targetSize
			underlineInitialized = true
		else
			if underlineTween then
				underlineTween:Cancel()
			end
			underlineTween = TweenService:Create(tabUnderline, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Position = targetPos,
				Size = targetSize,
			})
			underlineTween:Play()
		end
	end
end

local function applyHairlineStroke(parent: GuiObject): UIStroke
	local preset = UITheme.StrokePresets.Hairline
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	if type(preset) == "table" then
		stroke.Thickness = preset.Thickness or 1
		stroke.Color = preset.Color or UITheme.Palette.Surfaces.Edge
		stroke.Transparency = preset.Transparency or 0.55
	else
		stroke.Thickness = 1
		stroke.Color = UITheme.Palette.Surfaces.Edge
		stroke.Transparency = 0.55
	end
	stroke.Parent = parent
	return stroke
end

local function createFlatTab(
	parent: Instance,
	text: string,
	width: number,
	layoutOrder: number,
	onClick: () -> ()
): FlatTabHandle
	local button = Instance.new("TextButton")
	button.Name = text .. "Tab"
	button.Size = UDim2.fromOffset(width, 34)
	button.BackgroundColor3 = UITheme.Palette.Text.Bright
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Font = Enum.Font.BuilderSansBold
	button.TextSize = 14
	button.TextColor3 = UITheme.Palette.Text.Muted
	button.Text = text
	button.TextStrokeTransparency = 1
	button.LayoutOrder = layoutOrder
	button.ZIndex = 56
	button.Parent = parent

	local tweenInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local active = false

	local function setActive(isActive: boolean)
		active = isActive
		local targetColor = if isActive then UITheme.Palette.Accents.Gold.Base else UITheme.Palette.Text.Muted
		TweenService:Create(button, tweenInfo, { TextColor3 = targetColor }):Play()
		if isActive then
			TweenService:Create(button, tweenInfo, { BackgroundTransparency = 1 }):Play()
		end
	end

	button.MouseEnter:Connect(function()
		if not active then
			TweenService:Create(button, tweenInfo, { BackgroundTransparency = 0.92 }):Play()
		end
	end)
	button.MouseLeave:Connect(function()
		if not active then
			TweenService:Create(button, tweenInfo, { BackgroundTransparency = 1 }):Play()
		end
	end)

	button.Activated:Connect(onClick)
	return { SetActive = setActive, Button = button }
end

local function refreshFromProfile(profile: Types.PlayerProfileData?)
	local owned = if profile and profile.OwnedGamepasses then profile.OwnedGamepasses else {}
	local ownedCount = 0
	local totalPasses = #GAMEPASS_CARDS
	for gpKey, entry in pairs(gamepassButtons) do
		if owned[gpKey] == true then
			ownedCount += 1
			entry.SetPriceDisplay("OWNED", true)
			entry.Handle.SetEnabled(false)
		else
			entry.SetPriceDisplay(entry.PriceText, false)
			entry.Handle.SetEnabled(true)
		end
	end
	if ownedSummaryLbl then
		ownedSummaryLbl.Text = string.format("PASSES %d/%d", ownedCount, totalPasses)
	end

	local resetCount = 0
	if profile and profile.DailyTracking then
		resetCount = profile.DailyTracking.PotentialResetBPlusCountToday or 0
	end
	local maxDaily = math.max(1, GameConfig.ServerLimits.DailyBPlusResetLimit or 5)
	if resetDailyLabel then
		resetDailyLabel.Text = string.format("DAILY %d/%d", resetCount, maxDaily)
	end
	if resetProgressFill then
		resetProgressFill.Size = UDim2.fromScale(math.clamp(resetCount / maxDaily, 0, 1), 1)
	end

	local selGuid = UIComponents.GetSelectedUnitGUID()
	local selUnit = if profile and selGuid and profile.Units then profile.Units[selGuid] else nil
	local selDef = if selUnit then GameConfig.Units[selUnit.UnitId] else nil
	if resetTargetLabel then
		resetTargetLabel.Text = if selUnit
			then string.format("Target: %s [%s]", if selDef then selDef.Name else selUnit.UnitId, selUnit.Potential)
			else "Select a Unit in Units [B]"
	end

	local vouchers = if profile and profile.Materials then (profile.Materials.BPlusResetVoucher or 0) else 0
	if voucherBtnHandle then
		voucherBtnHandle.Button.Visible = vouchers >= 1
		if vouchers >= 1 then
			voucherBtnHandle.SetText(string.format("VOUCHER x%d", vouchers))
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

local function attachInsetRobuxPill(
	handle: AnimeTheme.JuicyBtnHandle,
	initialText: string,
	zIndex: number,
	maxTextSize: number
): (string, boolean) -> ()
	handle.Label.Visible = false
	handle.Button.BackgroundTransparency = 1
	for _, child in ipairs(handle.Button:GetChildren()) do
		if child:IsA("UIStroke") then
			child.Enabled = false
		elseif child:IsA("GuiObject") and child ~= handle.Face then
			child.Visible = false
		end
	end
	handle.Face.BackgroundTransparency = 1
	for _, child in ipairs(handle.Face:GetChildren()) do
		if child:IsA("UIStroke") then
			child.Enabled = false
		elseif child:IsA("GuiObject") and child ~= handle.Label then
			child.Visible = false
		end
	end

	local pill = Instance.new("Frame")
	pill.Name = "InsetRobuxPill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = UITheme.Palette.Accents.Gold.Base
	pill.BackgroundTransparency = 0
	pill.BorderSizePixel = 0
	pill.Active = false
	pill.ZIndex = zIndex
	pill.Parent = handle.Face
	AnimeTheme.AddCorner(pill, UDim.new(0, 8))
	local pillStroke = AnimeTheme.AddGlassStroke(pill, UITheme.Palette.Accents.Gold.Dark, 1, 0.25)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = pill

	local robuxIcon = AnimeIcons.CreateImage(pill, "Store_RobuxIcon", {
		Name = "InsetRobuxIconAI",
		Size = UDim2.fromOffset(15, 15),
		DropShadow = false,
		ZIndex = zIndex + 1,
	})
	robuxIcon.LayoutOrder = 1
	robuxIcon.ImageColor3 = UITheme.Palette.Text.OnAccent

	local priceLbl = Instance.new("TextLabel")
	priceLbl.LayoutOrder = 2
	priceLbl.Size = UDim2.fromOffset(0, 20)
	priceLbl.AutomaticSize = Enum.AutomaticSize.X
	priceLbl.BackgroundTransparency = 1
	priceLbl.Font = Enum.Font.BuilderSansExtraBold
	priceLbl.TextSize = maxTextSize
	priceLbl.TextColor3 = UITheme.Palette.Text.OnAccent
	priceLbl.Text = string.upper(initialText)
	priceLbl.TextStrokeTransparency = 1
	priceLbl.ZIndex = zIndex + 1
	priceLbl.Parent = pill

	return function(nextText: string, isOwned: boolean)
		priceLbl.Text = string.upper(nextText)
		robuxIcon.Visible = not isOwned
		if isOwned then
			pill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
			pillStroke.Color = UITheme.StrokePresets.Hairline.Color
			priceLbl.TextColor3 = UITheme.Palette.Accents.Gold.Base
			robuxIcon.ImageColor3 = UITheme.Palette.Accents.Gold.Base
		else
			pill.BackgroundColor3 = UITheme.Palette.Accents.Gold.Base
			pillStroke.Color = UITheme.Palette.Accents.Gold.Dark
			priceLbl.TextColor3 = UITheme.Palette.Text.OnAccent
			robuxIcon.ImageColor3 = UITheme.Palette.Text.OnAccent
		end
	end
end

local function createCardShell(parent: Instance, spec: CardSpec, position: UDim2, size: UDim2, zBase: number): (Frame, Frame, UIStroke)
	local card = Instance.new("Frame")
	card.Name = spec.Key
	card.Position = position
	card.Size = size
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.ClipsDescendants = false
	card.ZIndex = zBase
	card.Parent = parent

	local surface = Instance.new("Frame")
	surface.Name = "CardSurface"
	surface.Size = UDim2.fromScale(1, 1)
	surface.BackgroundColor3 = UITheme.Palette.Surfaces.Glass
	surface.BackgroundTransparency = 0.08
	surface.BorderSizePixel = 0
	surface.ClipsDescendants = true
	surface.ZIndex = zBase
	surface.Parent = card
	AnimeTheme.AddCorner(surface, UDim.new(0, 12))

	local stroke = applyHairlineStroke(surface)

	if spec.Featured or spec.IsMythic then
		local bottomGlow = Instance.new("Frame")
		bottomGlow.Name = "BottomGlow"
		bottomGlow.AnchorPoint = Vector2.new(0, 1)
		bottomGlow.Position = UDim2.fromScale(0, 1)
		bottomGlow.Size = UDim2.new(1, 0, 0, 64)
		bottomGlow.BackgroundColor3 = UITheme.Palette.Accents.Gold.Base
		bottomGlow.BackgroundTransparency = 0.86
		bottomGlow.BorderSizePixel = 0
		bottomGlow.ZIndex = zBase + 1
		bottomGlow.Parent = surface
		local glowGrad = Instance.new("UIGradient")
		glowGrad.Rotation = 90
		glowGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 1.00),
			NumberSequenceKeypoint.new(1.00, 0.55),
		})
		glowGrad.Parent = bottomGlow
	end

	local badge = Instance.new("Frame")
	badge.Name = "CornerValueBadge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 5, 0, -6)
	badge.Size = UDim2.fromOffset(0, 21)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	badge.BackgroundTransparency = 0.05
	badge.BorderSizePixel = 0
	badge.ZIndex = zBase + 7
	badge.Parent = card
	AnimeTheme.AddCorner(badge, UDim.new(0, 5))
	applyHairlineStroke(badge)
	local bPad = Instance.new("UIPadding")
	bPad.PaddingLeft = UDim.new(0, 8)
	bPad.PaddingRight = UDim.new(0, 8)
	bPad.Parent = badge
	local bLbl = Instance.new("TextLabel")
	bLbl.Size = UDim2.fromScale(0, 1)
	bLbl.AutomaticSize = Enum.AutomaticSize.X
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.BuilderSansExtraBold
	bLbl.TextSize = 10
	bLbl.TextColor3 = UITheme.Palette.Accents.Gold.Base
	bLbl.Text = string.upper(spec.BadgeText)
	bLbl.ZIndex = zBase + 8
	bLbl.Parent = badge

	return card, surface, stroke
end

local function attachPerksList(parent: Frame, perks: { string }, xOffset: number, yStart: number, accent: Color3, zBase: number)
	for i, line in ipairs(perks) do
		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(xOffset, yStart + (i - 1) * 20)
		row.Size = UDim2.new(1, -(xOffset + 12), 0, 18)
		row.BackgroundTransparency = 1
		row.ZIndex = zBase
		row.Parent = parent

		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.new(0, 0, 0.5, 0)
		dot.Size = UDim2.fromOffset(6, 6)
		dot.BackgroundColor3 = accent
		dot.BorderSizePixel = 0
		dot.ZIndex = zBase
		dot.Parent = row
		AnimeTheme.AddCorner(dot, UDim.new(0.5, 0))

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.Size = UDim2.new(1, -12, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansBold
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Text = line
		lbl.ZIndex = zBase
		lbl.Parent = row
		AnimeTheme.ApplyTextConstraint(lbl, 9, 12)
	end
end

-- Wide split card for Featured Hero Gamepasses / Mythic Unit / Starter Pack
local function buildWideHeroCard(
	parent: Instance,
	spec: CardSpec,
	priceText: string,
	position: UDim2,
	size: UDim2,
	onBuy: () -> (),
	buildTooltip: (owner: GuiObject) -> UIComponents.HoverTooltipSpec
): (AnimeTheme.JuicyBtnHandle, (string, boolean) -> ())
	local card, surface, stroke = createCardShell(parent, spec, position, size, 47)

	-- Left glowing showcase tile
	local stage = Instance.new("Frame")
	stage.Position = UDim2.fromOffset(14, 14)
	stage.Size = UDim2.fromOffset(102, 102)
	stage.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	stage.BackgroundTransparency = 0.1
	stage.BorderSizePixel = 0
	stage.ZIndex = 49
	stage.Parent = surface
	AnimeTheme.AddCorner(stage, UDim.new(0, 12))
	applyHairlineStroke(stage)

	if spec.UnitPreviewId then
		PortraitAndIconRenderer.AttachUnitBustPortrait(stage, spec.UnitPreviewId, false)
	else
		AnimeIcons.CreateImage(stage, spec.ArtKey, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(82, 82),
			Tint = spec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.52),
			DropShadow = true,
			ZIndex = 51,
		})
	end

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(128, 12)
	subLbl.Size = UDim2.new(1, -180, 0, 15)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.BuilderSansExtraBold
	subLbl.TextSize = 10
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = UITheme.Palette.Accents.Gold.Base
	subLbl.Text = spec.Subtitle
	subLbl.ZIndex = 50
	subLbl.Parent = surface

	AnimeTheme.AddHeaderAccent(surface, UITheme.Palette.Accents.Gold.Base, {
		X = 118,
		Offset = 26,
		Height = 30,
		ZIndex = 50,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(128, 28)
	titleLbl.Size = UDim2.new(1, -140, 0, 26)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 20
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.Text = spec.Title
	titleLbl.TextStrokeTransparency = 1
	titleLbl.ZIndex = 50
	titleLbl.Parent = surface
	AnimeTheme.ApplyTextConstraint(titleLbl, 13, 20)

	attachPerksList(surface, spec.Perks, 128, 60, UITheme.Palette.Accents.Gold.Base, 50)

	local btnPalette = AnimeTheme.Colors.ActionGold
	local buyBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -24, 0, 40),
		Text = "",
		TextSize = 14,
		LightColor = btnPalette.Light,
		DarkColor = btnPalette.Dark,
		SparkOnClick = true,
		ZIndex = 50,
		OnClick = onBuy,
	})
	local setPriceDisplay = attachInsetRobuxPill(buyBtn, priceText, 54, 14)

	AnimeTheme.AttachCardHover(card, stroke)
	UIComponents.BindHoverTooltip(card, function()
		return buildTooltip(card)
	end)

	return buyBtn, setPriceDisplay
end

-- Vertical compact card for Consumables & Secondary Gamepasses
local function buildVerticalCard(
	parent: Instance,
	spec: CardSpec,
	priceText: string,
	position: UDim2,
	size: UDim2,
	onBuy: () -> (),
	buildTooltip: (owner: GuiObject) -> UIComponents.HoverTooltipSpec
): (AnimeTheme.JuicyBtnHandle, (string, boolean) -> ())
	local card, surface, stroke = createCardShell(parent, spec, position, size, 47)

	AnimeIcons.CreateImage(card, spec.ArtKey, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(62, 62),
		Tint = spec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.52),
		DropShadow = true,
		ZIndex = 51,
	})

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(10, 68)
	titleLbl.Size = UDim2.new(1, -20, 0, 22)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 16
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.Text = spec.Title
	titleLbl.TextStrokeTransparency = 1
	titleLbl.ZIndex = 50
	titleLbl.Parent = surface
	AnimeTheme.ApplyTextConstraint(titleLbl, 11, 16)

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(10, 90)
	subLbl.Size = UDim2.new(1, -20, 0, 14)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.BuilderSansExtraBold
	subLbl.TextSize = 10
	subLbl.TextColor3 = spec.NeonColor
	subLbl.Text = spec.Subtitle
	subLbl.ZIndex = 50
	subLbl.Parent = surface

	attachPerksList(surface, spec.Perks, 14, 108, UITheme.Palette.Accents.Gold.Base, 50)

	local buyBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(1, -20, 0, 38),
		Text = "",
		TextSize = 13,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		SparkOnClick = true,
		ZIndex = 50,
		OnClick = onBuy,
	})
	local setPriceDisplay = attachInsetRobuxPill(buyBtn, priceText, 54, 13)

	AnimeTheme.AttachCardHover(card, stroke)
	UIComponents.BindHoverTooltip(card, function()
		return buildTooltip(card)
	end)

	return buyBtn, setPriceDisplay
end

local function makeTooltip(owner: GuiObject, spec: CardSpec, subtitle: string, subColor: Color3, footer: string, descOverride: string?): UIComponents.HoverTooltipSpec
	return {
		Owner = owner,
		Title = spec.Title,
		Subtitle = subtitle,
		SubtitleColor = subColor,
		Description = descOverride or spec.Description,
		IconKey = spec.ArtKey,
		IconTint = spec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.45),
		AccentColor = spec.NeonColor,
		Tags = spec.Tags,
		FooterText = footer,
	}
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
		TransitionMode = "ScalePop",
		Size = UDim2.fromOffset(920, 514),
		OnOpened = function()
			refreshFromProfile(UIComponents.GetProfile())
		end,
	})
	modalShell = shell

	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 10)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	local tabStrip = Instance.new("Frame")
	tabStrip.Name = "TabStrip"
	tabStrip.Size = UDim2.fromOffset(310, 34)
	tabStrip.BackgroundTransparency = 1
	tabStrip.LayoutOrder = 0
	tabStrip.ZIndex = 56
	tabStrip.Parent = shell.TopBarSlot

	local tabsContainer = Instance.new("Frame")
	tabsContainer.Name = "Tabs"
	tabsContainer.Size = UDim2.fromScale(1, 1)
	tabsContainer.BackgroundTransparency = 1
	tabsContainer.ZIndex = 56
	tabsContainer.Parent = tabStrip

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabsContainer

	local activeUnderline = Instance.new("Frame")
	activeUnderline.Name = "ActiveUnderline"
	activeUnderline.AnchorPoint = Vector2.new(0, 1)
	activeUnderline.Position = UDim2.fromOffset(0, 34)
	activeUnderline.Size = UDim2.fromOffset(96, 2)
	activeUnderline.BackgroundColor3 = UITheme.Palette.Accents.Gold.Base
	activeUnderline.BorderSizePixel = 0
	activeUnderline.ZIndex = 57
	activeUnderline.Parent = tabStrip
	tabUnderline = activeUnderline

	tabHandles.Gamepasses = createFlatTab(tabsContainer, "Gamepasses", 96, 1, function()
		setTab("Gamepasses")
	end)

	tabHandles.Boosts = createFlatTab(tabsContainer, "Boosts & Items", 116, 2, function()
		setTab("Boosts")
	end)

	tabHandles.Codes = createFlatTab(tabsContainer, "Codes", 68, 3, function()
		setTab("Codes")
	end)

	local summaryChip = Instance.new("Frame")
	summaryChip.Name = "PassesBadge"
	summaryChip.Size = UDim2.fromOffset(118, 30)
	summaryChip.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	summaryChip.BackgroundTransparency = 0.1
	summaryChip.BorderSizePixel = 0
	summaryChip.LayoutOrder = 9
	summaryChip.ZIndex = 56
	summaryChip.Parent = shell.TopBarSlot
	AnimeTheme.AddCorner(summaryChip, UDim.new(0, 6))

	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.Thickness = 1
	badgeStroke.Color = UITheme.Palette.Surfaces.Edge
	badgeStroke.Transparency = 0.5
	badgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	badgeStroke.Parent = summaryChip

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.fromScale(1, 1)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.BuilderSansExtraBold
	sLbl.TextSize = 12
	sLbl.TextColor3 = UITheme.Palette.Text.Secondary
	sLbl.Text = "PASSES 0/3"
	sLbl.ZIndex = 57
	sLbl.Parent = summaryChip
	ownedSummaryLbl = sLbl
	ownedSummaryChip = summaryChip

	-- ==================== TAB 1: GAMEPASSES ====================
	local gpPage = Instance.new("Frame")
	gpPage.Size = UDim2.fromScale(1, 1)
	gpPage.BackgroundTransparency = 1
	gpPage.ZIndex = 46
	gpPage.Parent = shell.ContentArea
	gamepassPage = gpPage

	local heroRow = Instance.new("Frame")
	heroRow.Position = UDim2.fromOffset(0, 4)
	heroRow.Size = UDim2.new(1, 0, 0, 174)
	heroRow.BackgroundTransparency = 1
	heroRow.ClipsDescendants = false
	heroRow.ZIndex = 46
	heroRow.Parent = gpPage

	for idx = 1, 2 do
		local spec = GAMEPASS_CARDS[idx]
		local gpCfg = (GameConfig.Monetization.Gamepasses :: { [string]: any })[spec.Key]
		local robux = if gpCfg and gpCfg.Robux then gpCfg.Robux else (spec.FallbackRobux or 299)
		local priceText = AnimeTheme.FormatNumber(robux) .. " R$"
		local descText = if gpCfg and gpCfg.Description then tostring(gpCfg.Description) else spec.Description
		local xScale = (idx - 1) * 0.508

		local buyHandle, setPriceDisplay = buildWideHeroCard(
			heroRow,
			spec,
			priceText,
			UDim2.fromScale(xScale, 0),
			UDim2.new(0.492, 0, 1, 0),
			function()
				invokeRetention({ Action = "PromptRobuxItem", Key = spec.Key })
			end,
			function(owner)
				local prof = UIComponents.GetProfile()
				local isOwned = prof ~= nil and prof.OwnedGamepasses ~= nil and prof.OwnedGamepasses[spec.Key] == true
				return makeTooltip(
					owner,
					spec,
					if isOwned then "OWNED GAMEPASS" else "Permanent Gamepass",
					if isOwned then AnimeTheme.Colors.TextGreen else spec.NeonColor,
					if isOwned then "Active on your account permanently" else string.format("Permanent Upgrade • %s • Click to Purchase", priceText),
					descText
				)
			end
		)
		gamepassButtons[spec.Key] = {
			Handle = buyHandle,
			PriceText = priceText,
			SetPriceDisplay = setPriceDisplay,
		}
	end

	-- Mid Row: Left Lucky Miner (36%) + Right Potential Reset Premium Reroll Card (62.4%)
	local midRow = Instance.new("Frame")
	midRow.Position = UDim2.fromOffset(0, 190)
	midRow.Size = UDim2.new(1, 0, 0, 196)
	midRow.BackgroundTransparency = 1
	midRow.ClipsDescendants = false
	midRow.ZIndex = 46
	midRow.Parent = gpPage

	do
		local minerSpec = GAMEPASS_CARDS[3]
		local gpCfg = (GameConfig.Monetization.Gamepasses :: { [string]: any })[minerSpec.Key]
		local robux = if gpCfg and gpCfg.Robux then gpCfg.Robux else (minerSpec.FallbackRobux or 249)
		local priceText = AnimeTheme.FormatNumber(robux) .. " R$"
		local descText = if gpCfg and gpCfg.Description then tostring(gpCfg.Description) else minerSpec.Description
		local buyHandle, setPriceDisplay = buildVerticalCard(
			midRow,
			minerSpec,
			priceText,
			UDim2.fromScale(0, 0),
			UDim2.new(0.35, 0, 1, 0),
			function()
				invokeRetention({ Action = "PromptRobuxItem", Key = minerSpec.Key })
			end,
			function(owner)
				local prof = UIComponents.GetProfile()
				local isOwned = prof ~= nil and prof.OwnedGamepasses ~= nil and prof.OwnedGamepasses[minerSpec.Key] == true
				return makeTooltip(
					owner,
					minerSpec,
					if isOwned then "OWNED GAMEPASS" else "Permanent Gamepass",
					if isOwned then AnimeTheme.Colors.TextGreen else minerSpec.NeonColor,
					if isOwned then "Active on your account permanently" else string.format("Permanent Upgrade • %s • Click to Purchase", priceText),
					descText
				)
			end
		)
		gamepassButtons[minerSpec.Key] = {
			Handle = buyHandle,
			PriceText = priceText,
			SetPriceDisplay = setPriceDisplay,
		}
	end

	-- Right Potential Reset Premium Card (Guaranteed B, A, or S)
	local resetCard = AnimeTheme.CreateInnerCard(
		midRow,
		UDim2.new(0.634, 0, 1, 0),
		UDim2.fromScale(0.366, 0),
		AnimeTheme.Colors.Store.Neon,
		47,
		nil,
		{ EnableHoverSnap = true }
	)
	UIComponents.BindHoverTooltip(resetCard, function(): UIComponents.HoverTooltipSpec
		local prof = UIComponents.GetProfile()
		local usedToday = if prof and prof.DailyTracking then (prof.DailyTracking.PotentialResetBPlusCountToday or 0) else 0
		local maxDaily = GameConfig.ServerLimits.DailyBPlusResetLimit or 5
		return {
			Owner = resetCard,
			Title = "Potential Reset (B+ Guaranteed)",
			Subtitle = "Premium Unit Reroll",
			SubtitleColor = AnimeTheme.Colors.AccentGold,
			Description = "Rerolls your currently selected unit's Potential grade with guaranteed Rank B, A, or S.",
			IconKey = "Store_PotentialReset",
			AccentColor = AnimeTheme.Colors.AccentGold,
			Tags = {
				{ Text = "GUARANTEED B/A/S", Color = AnimeTheme.Colors.AccentGold },
				{ Text = string.format("%d/%d DAILY", usedToday, maxDaily), Color = AnimeTheme.Colors.AccentCyan },
			},
			FooterText = "2,000 R$ per reroll • Select target unit in Inventory",
		}
	end)

	local resetSlot = AnimeTheme.CreateSlotCard(
		resetCard,
		UDim2.fromOffset(78, 78),
		UDim2.fromOffset(16, 18),
		AnimeTheme.Colors.Units.Neon,
		48,
		AnimeTheme.Colors.Units.TintBg
	)
	AnimeIcons.CreateImage(resetSlot.Inner, "Store_PotentialReset", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.86),
		DropShadow = true,
		ZIndex = 50,
	})

	local rBadge = Instance.new("TextLabel")
	rBadge.Position = UDim2.fromOffset(108, 16)
	rBadge.Size = UDim2.fromOffset(220, 14)
	rBadge.BackgroundTransparency = 1
	rBadge.Font = Enum.Font.BuilderSansExtraBold
	rBadge.TextSize = 10
	rBadge.TextXAlignment = Enum.TextXAlignment.Left
	rBadge.TextColor3 = AnimeTheme.Colors.TextGold
	rBadge.Text = "PREMIUM POTENTIAL REROLL"
	rBadge.ZIndex = 49
	rBadge.Parent = resetCard

	local rTitle = Instance.new("TextLabel")
	rTitle.Position = UDim2.fromOffset(108, 32)
	rTitle.Size = UDim2.new(1, -124, 0, 26)
	rTitle.BackgroundTransparency = 1
	rTitle.Font = Enum.Font.BuilderSansExtraBold
	rTitle.TextSize = 20
	rTitle.TextXAlignment = Enum.TextXAlignment.Left
	rTitle.TextColor3 = Color3.new(1, 1, 1)
	rTitle.Text = "POTENTIAL RESET (B+)"
	rTitle.ZIndex = 49
	rTitle.Parent = resetCard
	AnimeTheme.ApplyTextStroke(rTitle, 1.8)

	local rDesc = Instance.new("TextLabel")
	rDesc.Position = UDim2.fromOffset(108, 60)
	rDesc.Size = UDim2.new(1, -124, 0, 18)
	rDesc.BackgroundTransparency = 1
	rDesc.Font = Enum.Font.BuilderSansBold
	rDesc.TextSize = 13
	rDesc.TextXAlignment = Enum.TextXAlignment.Left
	rDesc.TextColor3 = AnimeTheme.Colors.TextSecondary
	rDesc.Text = "Guaranteed Rank B, A, or S roll • Never downgrades"
	rDesc.ZIndex = 49
	rDesc.Parent = resetCard

	local rTarget = Instance.new("TextLabel")
	rTarget.Position = UDim2.fromOffset(108, 84)
	rTarget.Size = UDim2.new(0.55, 0, 0, 18)
	rTarget.BackgroundTransparency = 1
	rTarget.Font = Enum.Font.BuilderSansBold
	rTarget.TextSize = 13
	rTarget.TextXAlignment = Enum.TextXAlignment.Left
	rTarget.TextColor3 = AnimeTheme.Colors.TextCyan
	rTarget.Text = "Target: --"
	rTarget.ZIndex = 49
	rTarget.Parent = resetCard
	resetTargetLabel = rTarget

	local rDaily = Instance.new("TextLabel")
	rDaily.AnchorPoint = Vector2.new(1, 0)
	rDaily.Position = UDim2.new(1, -16, 0, 84)
	rDaily.Size = UDim2.fromOffset(100, 18)
	rDaily.BackgroundTransparency = 1
	rDaily.Font = Enum.Font.BuilderSansExtraBold
	rDaily.TextSize = 12
	rDaily.TextXAlignment = Enum.TextXAlignment.Right
	rDaily.TextColor3 = AnimeTheme.Colors.TextGold
	rDaily.Text = "DAILY 0/5"
	rDaily.ZIndex = 49
	rDaily.Parent = resetCard
	resetDailyLabel = rDaily

	local barTrack = Instance.new("Frame")
	barTrack.Position = UDim2.fromOffset(16, 114)
	barTrack.Size = UDim2.new(1, -32, 0, 8)
	barTrack.BackgroundColor3 = AnimeTheme.Colors.InkDeep
	barTrack.BorderSizePixel = 0
	barTrack.ZIndex = 49
	barTrack.Parent = resetCard
	AnimeTheme.AddCorner(barTrack, UDim.new(0.5, 0))
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = AnimeTheme.Colors.Store.Neon
	barFill.BorderSizePixel = 0
	barFill.ZIndex = 50
	barFill.Parent = barTrack
	AnimeTheme.AddCorner(barFill, UDim.new(0.5, 0))
	resetProgressFill = barFill

	local resetBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = resetCard,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -12),
		Size = UDim2.fromOffset(176, 44),
		Text = "",
		TextSize = 15,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		SparkOnClick = true,
		ZIndex = 49,
		OnClick = function()
			local guid = UIComponents.GetSelectedUnitGUID()
			if not guid then
				UIComponents.ShowToast("Select a Unit in Inventory first!", "Warning")
				return
			end
			invokeRetention({
				Action = "PromptRobuxItem",
				ProductKey = "DP_ResetPotentialBPlus",
				TargetUnitGUID = guid,
			})
		end,
	})
	attachInsetRobuxPill(resetBtnHandle, "2,000 R$", 53, 14)
	LivingUIMotion.AttachSpecularSheen(resetBtnHandle.Face, 3.5, 0.28)

	voucherBtnHandle = GlassPrimitives.CreateGlassButton({
		Parent = resetCard,
		Name = "VoucherUseBtn",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -12),
		Size = UDim2.fromOffset(172, 44),
		Text = "VOUCHER x1",
		TextSize = 14,
		FillColor = UITheme.Palette.Surfaces.Card,
		BackgroundTransparency = 0.14,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = UITheme.Palette.Accents.Gold.Base,
		StrokeThickness = 1.2,
		StrokeTransparency = 0.25,
		TextColor = UITheme.Palette.Accents.Gold.Light,
		IsPrimaryCTA = false,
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

	-- Bottom Promo Code Strip (Y: 398..444)
	local promoBar = Instance.new("Frame")
	promoBar.Name = "QuickCodeBar"
	promoBar.Position = UDim2.fromOffset(0, 398)
	promoBar.Size = UDim2.new(1, 0, 0, 46)
	promoBar.BackgroundColor3 = UITheme.Palette.Surfaces.Glass
	promoBar.BackgroundTransparency = 0.08
	promoBar.BorderSizePixel = 0
	promoBar.ZIndex = 47
	promoBar.Parent = gpPage
	AnimeTheme.AddCorner(promoBar, UDim.new(0, 10))
	applyHairlineStroke(promoBar)

	local pLbl = Instance.new("TextLabel")
	pLbl.Position = UDim2.fromOffset(14, 0)
	pLbl.Size = UDim2.fromOffset(118, 46)
	pLbl.BackgroundTransparency = 1
	pLbl.Font = Enum.Font.BuilderSansExtraBold
	pLbl.TextSize = 15
	pLbl.TextXAlignment = Enum.TextXAlignment.Left
	pLbl.TextColor3 = UITheme.Palette.Accents.Gold.Base
	pLbl.Text = "QUICK CODE"
	pLbl.ZIndex = 49
	pLbl.Parent = promoBar

	local inputCard = Instance.new("Frame")
	inputCard.Name = "QuickCodeInput"
	inputCard.Position = UDim2.fromOffset(136, 6)
	inputCard.Size = UDim2.new(1, -292, 0, 34)
	inputCard.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	inputCard.BackgroundTransparency = 0.1
	inputCard.BorderSizePixel = 0
	inputCard.ZIndex = 48
	inputCard.Parent = promoBar
	AnimeTheme.AddCorner(inputCard, UDim.new(0, 7))
	applyHairlineStroke(inputCard)

	local pInput = Instance.new("TextBox")
	pInput.Position = UDim2.fromOffset(12, 0)
	pInput.Size = UDim2.new(1, -24, 1, 0)
	pInput.BackgroundTransparency = 1
	pInput.Font = Enum.Font.BuilderSansBold
	pInput.TextSize = 14
	pInput.TextXAlignment = Enum.TextXAlignment.Left
	pInput.TextColor3 = UITheme.Palette.Text.Primary
	pInput.PlaceholderColor3 = UITheme.Palette.Text.Muted
	pInput.PlaceholderText = "Enter promo code (e.g. RELEASE2026)..."
	pInput.Text = ""
	pInput.ClearTextOnFocus = false
	pInput.ZIndex = 50
	pInput.Parent = inputCard
	pInput.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			submitCode(pInput.Text)
		end
	end)
	inlineCodeBox = pInput

	local redeemBtn = Instance.new("TextButton")
	redeemBtn.Name = "RedeemButton"
	redeemBtn.AnchorPoint = Vector2.new(1, 0.5)
	redeemBtn.Position = UDim2.new(1, -10, 0.5, 0)
	redeemBtn.Size = UDim2.fromOffset(136, 36)
	redeemBtn.BackgroundColor3 = UITheme.Palette.Accents.Gold.Base
	redeemBtn.BackgroundTransparency = 0
	redeemBtn.BorderSizePixel = 0
	redeemBtn.AutoButtonColor = false
	redeemBtn.Font = Enum.Font.BuilderSansExtraBold
	redeemBtn.TextSize = 15
	redeemBtn.TextColor3 = UITheme.Palette.Text.OnAccent
	redeemBtn.TextStrokeTransparency = 1
	redeemBtn.Text = "REDEEM"
	redeemBtn.ZIndex = 49
	redeemBtn.Parent = promoBar
	AnimeTheme.AddCorner(redeemBtn, UDim.new(0, 6))
	redeemBtn.Activated:Connect(function()
		submitCode(pInput.Text)
	end)

	-- ==================== TAB 2: BOOSTS & ITEMS ====================
	local bPage = Instance.new("Frame")
	bPage.Size = UDim2.fromScale(1, 1)
	bPage.BackgroundTransparency = 1
	bPage.Visible = false
	bPage.ZIndex = 46
	bPage.Parent = shell.ContentArea
	boostsPage = bPage

	-- Top Featured Row (Mythic Son Goku + Starter Tower Pack)
	local bFeatured = Instance.new("Frame")
	bFeatured.Position = UDim2.fromOffset(0, 4)
	bFeatured.Size = UDim2.new(1, 0, 0, 182)
	bFeatured.BackgroundTransparency = 1
	bFeatured.ClipsDescendants = false
	bFeatured.ZIndex = 46
	bFeatured.Parent = bPage

	for idx = 1, 2 do
		local spec = BOOST_CARDS[idx]
		local dp = (GameConfig.Monetization.DevProducts :: { [string]: any })[spec.Key]
		local robux = if dp and dp.Robux then dp.Robux else 199
		local priceText = AnimeTheme.FormatNumber(robux) .. " R$"
		buildWideHeroCard(
			bFeatured,
			spec,
			priceText,
			UDim2.fromScale((idx - 1) * 0.508, 0),
			UDim2.new(0.492, 0, 1, 0),
			function()
				invokeRetention({ Action = "PromptRobuxItem", ProductKey = spec.Key })
			end,
			function(owner)
				return makeTooltip(
					owner,
					spec,
					spec.Subtitle,
					spec.NeonColor,
					string.format("Repeatable Store Item • %s • Click to Purchase", priceText)
				)
			end
		)
	end

	-- Bottom Consumables Row (3 Equal Cards)
	local bConsumables = Instance.new("Frame")
	bConsumables.Position = UDim2.fromOffset(0, 200)
	bConsumables.Size = UDim2.new(1, 0, 0, 232)
	bConsumables.BackgroundTransparency = 1
	bConsumables.ClipsDescendants = false
	bConsumables.ZIndex = 46
	bConsumables.Parent = bPage

	for offsetIdx = 0, 2 do
		local spec = BOOST_CARDS[3 + offsetIdx]
		local dp = (GameConfig.Monetization.DevProducts :: { [string]: any })[spec.Key]
		local robux = if dp and dp.Robux then dp.Robux else 99
		local priceText = AnimeTheme.FormatNumber(robux) .. " R$"
		buildVerticalCard(
			bConsumables,
			spec,
			priceText,
			UDim2.fromScale(offsetIdx * 0.34, 0),
			UDim2.new(0.32, 0, 1, 0),
			function()
				invokeRetention({ Action = "PromptRobuxItem", ProductKey = spec.Key })
			end,
			function(owner)
				return makeTooltip(
					owner,
					spec,
					spec.Subtitle,
					spec.NeonColor,
					string.format("Repeatable Boost • %s • Click to Purchase", priceText)
				)
			end
		)
	end

	-- ==================== TAB 3: CODES & GROUP BONUS ====================
	local cPage = Instance.new("Frame")
	cPage.Size = UDim2.fromScale(1, 1)
	cPage.BackgroundTransparency = 1
	cPage.Visible = false
	cPage.ZIndex = 46
	cPage.Parent = shell.ContentArea
	codesPage = cPage

	local cCard = GlassPrimitives.CreateGlassPanel(cPage, {
		Name = "PromoCodesCard",
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 212),
		BackgroundColor = UITheme.Palette.Surfaces.Glass,
		BackgroundTransparency = 0.14,
		CornerRadius = UDim.new(0, 12),
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = 1,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ShowGlow = false,
		ZIndex = 47,
	}).Frame

	local cTitle = Instance.new("TextLabel")
	cTitle.Position = UDim2.fromOffset(22, 16)
	cTitle.Size = UDim2.new(1, -44, 0, 28)
	cTitle.BackgroundTransparency = 1
	cTitle.Font = Enum.Font.BuilderSansExtraBold
	cTitle.TextSize = 20
	cTitle.TextXAlignment = Enum.TextXAlignment.Left
	cTitle.TextColor3 = UITheme.Palette.Text.Primary
	cTitle.TextStrokeTransparency = 1
	cTitle.Text = "REDEEM PROMO CODES"
	cTitle.ZIndex = 49
	cTitle.Parent = cCard

	local cSub = Instance.new("TextLabel")
	cSub.Position = UDim2.fromOffset(22, 46)
	cSub.Size = UDim2.new(1, -44, 0, 18)
	cSub.BackgroundTransparency = 1
	cSub.Font = Enum.Font.BuilderSansBold
	cSub.TextSize = 13
	cSub.TextXAlignment = Enum.TextXAlignment.Left
	cSub.TextColor3 = AnimeTheme.Colors.TextSecondary
	cSub.Text = "Click any active launch code below to auto-fill, or type your own:"
	cSub.ZIndex = 49
	cSub.Parent = cCard

	local cInputCard = GlassPrimitives.CreateGlassPanel(cCard, {
		Name = "CodeInputCard",
		Position = UDim2.fromOffset(22, 76),
		Size = UDim2.new(1, -220, 0, 48),
		BackgroundColor = UITheme.Palette.Surfaces.Inset,
		BackgroundTransparency = 0.05,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = 1,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ShowGlow = false,
		ZIndex = 48,
	}).Frame
	local cBox = Instance.new("TextBox")
	cBox.Position = UDim2.fromOffset(14, 0)
	cBox.Size = UDim2.new(1, -28, 1, 0)
	cBox.BackgroundTransparency = 1
	cBox.Font = Enum.Font.BuilderSansBold
	cBox.TextSize = 16
	cBox.TextXAlignment = Enum.TextXAlignment.Left
	cBox.TextColor3 = AnimeTheme.Colors.TextPrimary
	cBox.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	cBox.PlaceholderText = "Type promo code here..."
	cBox.Text = ""
	cBox.ClearTextOnFocus = false
	cBox.ZIndex = 50
	cBox.Parent = cInputCard
	cBox.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			submitCode(cBox.Text)
		end
	end)
	codesTabBox = cBox

	GlassPrimitives.CreateGlassButton({
		Parent = cCard,
		Name = "CodesRedeemBtn",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -22, 0, 76),
		Size = UDim2.fromOffset(164, 48),
		Text = "REDEEM",
		TextSize = 16,
		Preset = "Gold",
		IsPrimaryCTA = true,
		ZIndex = 49,
		OnClick = function()
			submitCode(cBox.Text)
		end,
	})

	local chipsRow = Instance.new("Frame")
	chipsRow.Name = "ActiveLaunchCodeChips"
	chipsRow.Position = UDim2.fromOffset(22, 138)
	chipsRow.Size = UDim2.new(1, -44, 0, 56)
	chipsRow.BackgroundTransparency = 1
	chipsRow.ZIndex = 49
	chipsRow.Parent = cCard

	local chipsLayout = Instance.new("UIListLayout")
	chipsLayout.FillDirection = Enum.FillDirection.Horizontal
	chipsLayout.Padding = UDim.new(0, 10)
	chipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	chipsLayout.Parent = chipsRow

	for idx, entry in ipairs(PUBLIC_PROMO_CODES) do
		local chipBtn = Instance.new("TextButton")
		chipBtn.Name = "CodeChip_" .. entry.Code
		chipBtn.LayoutOrder = idx
		chipBtn.Size = UDim2.new(0.333, -7, 1, 0)
		chipBtn.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		chipBtn.BackgroundTransparency = 0.18
		chipBtn.BorderSizePixel = 0
		chipBtn.AutoButtonColor = false
		chipBtn.Text = ""
		chipBtn.ZIndex = 49
		chipBtn.Parent = chipsRow
		AnimeTheme.AddCorner(chipBtn, UDim.new(0, 8))
		local chipStroke = applyHairlineStroke(chipBtn)

		local codeLbl = Instance.new("TextLabel")
		codeLbl.Position = UDim2.fromOffset(12, 8)
		codeLbl.Size = UDim2.new(1, -24, 0, 20)
		codeLbl.BackgroundTransparency = 1
		codeLbl.Font = Enum.Font.BuilderSansExtraBold
		codeLbl.TextSize = 14
		codeLbl.TextXAlignment = Enum.TextXAlignment.Left
		codeLbl.TextColor3 = UITheme.Palette.Accents.Gold.Light
		codeLbl.Text = entry.Code
		codeLbl.ZIndex = 50
		codeLbl.Parent = chipBtn

		local rewLbl = Instance.new("TextLabel")
		rewLbl.Position = UDim2.fromOffset(12, 30)
		rewLbl.Size = UDim2.new(1, -24, 0, 16)
		rewLbl.BackgroundTransparency = 1
		rewLbl.Font = Enum.Font.BuilderSansBold
		rewLbl.TextSize = 11
		rewLbl.TextXAlignment = Enum.TextXAlignment.Left
		rewLbl.TextColor3 = UITheme.Palette.Text.Secondary
		rewLbl.TextTruncate = Enum.TextTruncate.AtEnd
		rewLbl.Text = entry.Reward
		rewLbl.ZIndex = 50
		rewLbl.Parent = chipBtn

		chipBtn.MouseEnter:Connect(function()
			chipStroke.Color = UITheme.Palette.Accents.Gold.Base
			chipStroke.Transparency = 0.25
		end)
		chipBtn.MouseLeave:Connect(function()
			chipStroke.Color = UITheme.StrokePresets.Hairline.Color
			chipStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
		end)
		chipBtn.Activated:Connect(function()
			cBox.Text = entry.Code
		end)
	end

	local grpCard = GlassPrimitives.CreateGlassPanel(cPage, {
		Name = "GroupBonusCard",
		Position = UDim2.fromOffset(0, 230),
		Size = UDim2.new(1, 0, 0, 174),
		BackgroundColor = UITheme.Palette.Surfaces.Glass,
		BackgroundTransparency = 0.14,
		CornerRadius = UDim.new(0, 12),
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = 1,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ShowGlow = false,
		ZIndex = 47,
	}).Frame
	local gTitle = Instance.new("TextLabel")
	gTitle.Position = UDim2.fromOffset(22, 18)
	gTitle.Size = UDim2.new(0.6, 0, 0, 26)
	gTitle.BackgroundTransparency = 1
	gTitle.Font = Enum.Font.BuilderSansExtraBold
	gTitle.TextSize = 19
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.TextColor3 = UITheme.Palette.Accents.Gold.Base
	gTitle.TextStrokeTransparency = 1
	gTitle.Text = "COMMUNITY GROUP BONUS"
	gTitle.ZIndex = 49
	gTitle.Parent = grpCard

	local gr = GameConfig.Retention.GroupReward
	local gSub = Instance.new("TextLabel")
	gSub.Position = UDim2.fromOffset(22, 46)
	gSub.Size = UDim2.new(0.62, 0, 0, 18)
	gSub.BackgroundTransparency = 1
	gSub.Font = Enum.Font.BuilderSansBold
	gSub.TextSize = 13
	gSub.TextXAlignment = Enum.TextXAlignment.Left
	gSub.TextColor3 = AnimeTheme.Colors.TextSecondary
	gSub.Text = "Join the official Multiverse Squad group for a free one-time starter gift:"
	gSub.ZIndex = 49
	gSub.Parent = grpCard

	-- Visual Coin + Gem Reward Tiles
	local coinTile = GlassPrimitives.CreateGlassPanel(grpCard, {
		Name = "CoinRewardTile",
		Position = UDim2.fromOffset(22, 80),
		Size = UDim2.fromOffset(176, 58),
		BackgroundColor = UITheme.Palette.Surfaces.Inset,
		BackgroundTransparency = 0.05,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = 1,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ShowGlow = false,
		ZIndex = 48,
	}).Frame
	AnimeIcons.CreateImage(coinTile, "Profile_TowerCoin", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		DropShadow = true,
		ZIndex = 50,
	})
	local coinVal = Instance.new("TextLabel")
	coinVal.Position = UDim2.fromOffset(48, 8)
	coinVal.Size = UDim2.new(1, -56, 0, 22)
	coinVal.BackgroundTransparency = 1
	coinVal.Font = Enum.Font.BuilderSansExtraBold
	coinVal.TextSize = 17
	coinVal.TextXAlignment = Enum.TextXAlignment.Left
	coinVal.TextColor3 = AnimeTheme.Colors.TextGold
	coinVal.Text = AnimeTheme.FormatNumber(gr.TowerCoin or 0)
	coinVal.ZIndex = 50
	coinVal.Parent = coinTile
	local coinCap = Instance.new("TextLabel")
	coinCap.Position = UDim2.fromOffset(48, 32)
	coinCap.Size = UDim2.new(1, -56, 0, 16)
	coinCap.BackgroundTransparency = 1
	coinCap.Font = Enum.Font.BuilderSansBold
	coinCap.TextSize = 11
	coinCap.TextXAlignment = Enum.TextXAlignment.Left
	coinCap.TextColor3 = AnimeTheme.Colors.TextSecondary
	coinCap.Text = "TOWER COIN"
	coinCap.ZIndex = 50
	coinCap.Parent = coinTile

	local gemTile = GlassPrimitives.CreateGlassPanel(grpCard, {
		Name = "GemRewardTile",
		Position = UDim2.fromOffset(210, 80),
		Size = UDim2.fromOffset(164, 58),
		BackgroundColor = UITheme.Palette.Surfaces.Inset,
		BackgroundTransparency = 0.05,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = 1,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ShowGlow = false,
		ZIndex = 48,
	}).Frame
	AnimeIcons.CreateImage(gemTile, "Summon_GemCrystal", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		DropShadow = true,
		ZIndex = 50,
	})
	local gemVal = Instance.new("TextLabel")
	gemVal.Position = UDim2.fromOffset(48, 8)
	gemVal.Size = UDim2.new(1, -56, 0, 22)
	gemVal.BackgroundTransparency = 1
	gemVal.Font = Enum.Font.BuilderSansExtraBold
	gemVal.TextSize = 17
	gemVal.TextXAlignment = Enum.TextXAlignment.Left
	gemVal.TextColor3 = AnimeTheme.Colors.TextCyan
	gemVal.Text = AnimeTheme.FormatNumber(gr.Gems or 0)
	gemVal.ZIndex = 50
	gemVal.Parent = gemTile
	local gemCap = Instance.new("TextLabel")
	gemCap.Position = UDim2.fromOffset(48, 32)
	gemCap.Size = UDim2.new(1, -56, 0, 16)
	gemCap.BackgroundTransparency = 1
	gemCap.Font = Enum.Font.BuilderSansBold
	gemCap.TextSize = 11
	gemCap.TextXAlignment = Enum.TextXAlignment.Left
	gemCap.TextColor3 = AnimeTheme.Colors.TextSecondary
	gemCap.Text = "SUMMON GEMS"
	gemCap.ZIndex = 50
	gemCap.Parent = gemTile

	groupBtnHandle = GlassPrimitives.CreateGlassButton({
		Parent = grpCard,
		Name = "ClaimGroupRewardBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -22, 0.5, 8),
		Size = UDim2.fromOffset(224, 52),
		Text = "CLAIM GROUP REWARD",
		TextSize = 15,
		Preset = "Gold",
		IsPrimaryCTA = true,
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
